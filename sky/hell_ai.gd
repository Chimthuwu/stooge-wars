extends RefCounted
# How the creatures of Crawling Out of Hell move and fight (bodies are in hell_beasts.gd). They walk:
# gravity, no stepping off an edge unless they leap. Each has a short state machine whose wind-up is
# visible (entry.wind is read by the animation) and whose recovery leaves it open:
#   imp         runs a zig-zag; stops and aims a burst at range; crouches and leaps when you are close
#   crawler     creeps and circles while you look at it; rushes in a burst when you look away; bites; backs off
#   flayed      slow, swaying pursuit; freezes, arms rising, then lurches at you and slashes
#   abomination plods; winds up a charge or, up close, a ground slam; recovers slowly
#   spitter     keeps its distance, swells its throat and spits heavy globs; backs away if you close in
#   stalker     frozen while you watch it; creeps when you do not; crouches, strikes, then melts away
#   skitter     stops dead and shivers under your eye, pours in behind you, then goes for your face;
#               a wall between you and it is a floor, and it comes across the wall at you
#   harvestman  hangs over you on a thread and drops when you look elsewhere; climbs back up
#   mantis      does not move at all while watched; runs when you look away; lowers its head sideways
#   centipede   spirals round you, rears, lunges and goes back to circling; climbs like the skitter
#   moth        jerks about in the air, comes when your back is turned, dives at the light of your eyes
#   cultist     walks at you and does not stop; the group spreads round you as it closes. Up close it
#               raises both hands (0.85 s, plain to see) and brings them down; then it stands open for a
#               second. At a distance it sometimes stops and chants, and what it chants pulls you to it
# entry.state / entry.timer / entry.cool carry the machine; entry.vy the fall. entry.grip is the normal
# of the wall the thing is holding (zero when it is on its feet), entry.let_go a pause before it takes
# another one.

const SIGHT := 44.0
const LEASH := 70.0
const CLIMBERS := ["skitter", "coil"]   # the acts that can hold a wall

static func _ground(node: CharacterBody3D) -> bool:
	return node.test_move(node.global_transform, Vector3.DOWN * 0.14)

# Moves on the ground. `want` is a horizontal velocity; `leap` lets it cross gaps (in the air).
static func _walk(entry: Dictionary, delta: float, want: Vector3, leap: bool = false) -> void:
	var node: CharacterBody3D = entry.node
	var size: float = entry.kind.size
	var grounded := _ground(node)
	var vy: float = entry.vy
	if grounded and vy <= 0.0:
		vy = 0.0
	else:
		vy -= 30.0 * delta
	var step := want * delta
	if grounded and not leap and step.length_squared() > 0.0:
		# No walking off an edge: there has to be floor where the next step lands.
		var ahead := node.global_transform.translated(step.normalized() * (size * 0.7 + step.length()))
		if not node.test_move(ahead, Vector3.DOWN * (size * 0.6 + 1.2)):
			step = Vector3.ZERO
	var contact := node.move_and_collide(Vector3(step.x, vy * delta, step.z))
	if contact:
		node.move_and_collide(contact.get_remainder().slide(contact.get_normal()))
		if contact.get_normal().y > 0.5 and vy < 0.0:
			vy = 0.0
	entry.vy = vy

static func _enter(entry: Dictionary, state: String, seconds: float) -> void:
	entry.state = state
	entry.timer = seconds

# A steep face in `way` from `from`: {} when there is none within reach, or it is a floor.
static func _wall(node: CharacterBody3D, from: Vector3, way: Vector3, reach: float) -> Dictionary:
	var space := node.get_world_3d().direct_space_state
	if space == null or way.length_squared() < 0.0001:
		return {}
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way.normalized() * reach, 1, [node.get_rid()]))
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.55:
		return {}
	return hit

static func _let_go(entry: Dictionary) -> void:
	entry.grip = Vector3.ZERO
	entry.let_go = 1.4

# Crawling over a surface: the wall is its floor and its back is to you. It keeps its hold, presses into
# the surface and goes along it after `goal`. False when it has let go (the lip, or you are straight out
# from the wall, which is where it drops off and comes at you on its feet).
static func _crawl(entry: Dictionary, delta: float, goal: Vector3, size: float, awake: bool) -> bool:
	var node: CharacterBody3D = entry.node
	var normal: Vector3 = entry.grip
	var at := node.position
	if _wall(node, at, -normal, size + 0.9).is_empty():
		_let_go(entry)        # nothing left behind it to hold
		return false
	var to := goal - at
	var along := to - normal * to.dot(normal)
	# Level with you, or higher up the wall than it is worth going: it lets go and falls on you.
	if along.length() < 1.3:
		if to.dot(normal) < -0.2:
			along = Vector3.UP      # you are on the far side of it: up and over
		else:
			_let_go(entry)          # you are straight out from the wall: it drops off and comes on its feet
			return false
	elif at.y > float(entry.home.y) + 6.0:
		_let_go(entry)
		return false
	along = along.normalized()
	# Along the surface first, then a press into it: a single step that both slides and presses is stopped by
	# the wall and goes nowhere.
	var step := along * (5.4 if awake else 0.0) * delta
	if awake:
		step += Vector3.UP * 0.4 * delta
	var contact := node.move_and_collide(step)
	if contact:
		if contact.get_normal().y > 0.45:
			_let_go(entry)    # over the lip: it is standing on top of the wall now
			return false
		var slide := contact.get_remainder().slide(contact.get_normal())
		if slide.length_squared() > 0.000001:
			node.move_and_collide(slide)
	if awake:
		node.move_and_collide(-normal * 0.8 * delta)
	node.basis = Basis.looking_at(along, normal)
	entry.vy = 0.0
	return true

static func step(c, entry: Dictionary, delta: float, chest: Vector3) -> void:
	var node: CharacterBody3D = entry.node
	var kind: Dictionary = entry.kind
	var at := node.position
	var flat := Vector3(chest.x - at.x, 0.0, chest.z - at.z)
	var far_h := flat.length()
	var toward := flat / maxf(far_h, 0.001)
	var far := (chest - at).length()
	var size: float = kind.size
	var t: float = c.age + entry.phase
	var safe: bool = chest.distance_to(c.world.home) < c.CALM * 0.6
	var awake: bool = far < SIGHT and not safe
	entry.timer = maxf(0.0, entry.timer - delta)
	entry.cool = maxf(0.0, entry.cool - delta)
	entry.strike = maxf(0.0, entry.strike - delta * 3.0)
	entry.let_go = maxf(0.0, float(entry.get("let_go", 0.0)) - delta)
	var wind := 0.0
	var want := Vector3.ZERO
	var face := toward
	var state: String = entry.state
	var up := Vector3.UP
	var gaze: float = _gaze(c, at)    # how directly you are looking at it
	# Dropped far below its ground (a fall, a knock): back to where it belongs.
	if at.y < entry.home.y - 60.0:
		node.position = entry.home
		entry.vy = 0.0
		entry.grip = Vector3.ZERO
	# Holding a wall: it goes across the surface after you, and bites when it is level with your head.
	if entry.get("grip", Vector3.ZERO) != Vector3.ZERO:
		if _crawl(entry, delta, chest, size, awake):
			entry.wind = lerpf(entry.wind, clampf(1.0 - (far - 3.0) / 6.0, 0.0, 1.0) * 0.5, minf(1.0, delta * 6.0))
			if far < size + 1.3 and entry.cool <= 0.0:
				entry.strike = 1.0
				entry.cool = 2.2
				c._hurt(entry.hurt, at, "IT CAME DOWN THE WALL")
			return
		entry.wind = 0.0
	match kind.act:
		"imp":
			if not awake:
				face = toward
			elif state == "aim":
				wind = 1.0 - entry.timer / 0.7
				face = toward
				if entry.timer <= 0.0:
					var mouth := at + toward * (size + 0.3) + up * 0.5
					c._fan(mouth, (chest - mouth).normalized(), entry.hurt, kind.get("burst", 2), 17.0, 1.1)
					entry.strike = 0.6
					entry.cool = randf_range(2.0, 3.2)
					_enter(entry, "hunt", 0.0)
			elif state == "crouch":
				wind = 1.0 - entry.timer / 0.5
				if entry.timer <= 0.0:
					entry.vy = 9.0
					entry.air = 0.7
					entry.dir = toward
					entry.strike = 1.0
					c._cue("mantle", at)
					_enter(entry, "leap", 0.7)
			elif state == "leap":
				want = (entry.dir as Vector3) * 13.0
				if far < size + 1.1 and not entry.get("hit", false):
					entry.hit = true
					c._hurt(entry.hurt, at, "MAULED")
					c._shove(toward, 3.5)
				if entry.timer <= 0.0 or (_ground(node) and entry.timer < 0.5):
					entry.hit = false
					entry.cool = randf_range(1.6, 2.4)
					_enter(entry, "recover", 0.7)
			elif state == "recover":
				if entry.timer <= 0.0:
					_enter(entry, "hunt", 0.0)
			else:
				if far_h > 5.0:
					var weave: Vector3 = toward.rotated(up, sin(t * 2.4) * 0.7)
					want = weave * (6.4 if far_h > 12.0 else 3.4)
				elif entry.cool <= 0.0:
					_enter(entry, "crouch", 0.5)
				else:
					want = -toward.rotated(up, 0.9) * 3.0
				if entry.cool <= 0.0 and far_h > 7.0 and far_h < 24.0 and far < 28.0:
					_enter(entry, "aim", 0.7)
		"crawl":
			var seen: bool = gaze > 0.55
			if not awake:
				pass
			elif state == "gather":
				wind = 1.0 - entry.timer / 0.5
				if entry.timer <= 0.0:
					entry.dir = toward
					entry.strike = 0.8
					_enter(entry, "rush", clampf(far_h / 14.0 + 0.25, 0.4, 1.2))
			elif state == "rush":
				want = (entry.dir as Vector3) * 14.0
				if far < size + 1.0:
					c._hurt(entry.hurt, at, "TORN")
					entry.strike = 1.0
					entry.cool = 2.2
					_enter(entry, "back", 0.8)
				elif entry.timer <= 0.0:
					entry.cool = 1.4
					_enter(entry, "creep", 0.0)
			elif state == "back":
				want = -toward * 5.0
				if entry.timer <= 0.0:
					_enter(entry, "creep", 0.0)
			else:
				# Under your eye it keeps low and circles; looking away, it closes.
				if seen and far_h > 6.0:
					want = toward.rotated(up, 1.45 * (1.0 if sin(entry.phase) > 0.0 else -1.0)) * 2.6
				else:
					want = toward * 3.4
				if entry.cool <= 0.0 and not seen and far_h < 20.0 and far_h > 3.0:
					_enter(entry, "gather", 0.5)
				elif entry.cool <= 0.0 and seen and far_h < 9.0:
					_enter(entry, "gather", 0.5)
		"flay":
			if not awake:
				pass
			elif state == "lurch":
				wind = 1.0 - entry.timer / 0.6
				if entry.timer <= 0.0:
					entry.dir = toward
					entry.strike = 0.7
					c._cue("growl", at)
					_enter(entry, "dash", 0.75)
			elif state == "dash":
				want = (entry.dir as Vector3) * 12.0
				if far < size + 1.6:
					c._hurt(entry.hurt, at, "SLASHED")
					entry.strike = 1.0
					entry.cool = 2.4
					_enter(entry, "recover", 1.1)
				elif entry.timer <= 0.0:
					entry.cool = 1.6
					_enter(entry, "recover", 0.9)
			elif state == "recover":
				if entry.timer <= 0.0:
					_enter(entry, "walk", 0.0)
			else:
				want = toward.rotated(up, sin(t * 0.9) * 0.25) * 2.5
				if entry.cool <= 0.0 and far_h < 12.0:
					_enter(entry, "lurch", 0.6)
		"stomp":
			if not awake:
				pass
			elif state == "windup":
				wind = 1.0 - entry.timer / 0.95
				face = toward
				if entry.timer <= 0.0:
					entry.strike = 1.0
					if entry.mode == "slam":
						c._burst(at + toward * size)
						c._cue("blast", at)
						for i in 10:
							var a := i * TAU / 10.0
							c._burst(at + Vector3(cos(a), -size + 0.2, sin(a)) * (size + 4.0))
						for victim in c._victims(chest):
							if (victim[1] as Vector3).distance_to(at) < size + 8.0:
								c.net.target = victim[0]
								c._shove(((victim[1] as Vector3) - at).normalized(), 8.0)
								c._hurt(entry.hurt, at, "CRUSHED")
						c.net.target = 0
						entry.cool = 3.0
						_enter(entry, "recover", 1.5)
					else:
						entry.dir = toward
						c._cue("mantle", at)
						_enter(entry, "charge", 1.1)
			elif state == "charge":
				want = (entry.dir as Vector3) * 11.0
				if far < size + 0.9:
					c._shove(toward, kind.get("shove", 6.0))
					c._hurt(entry.hurt, at, "TRAMPLED")
					entry.cool = 3.0
					_enter(entry, "recover", 1.5)
				elif entry.timer <= 0.0:
					entry.cool = 2.0
					_enter(entry, "recover", 1.3)
			elif state == "recover":
				if entry.timer <= 0.0:
					_enter(entry, "walk", 0.0)
			else:
				want = toward * 3.2
				if entry.cool <= 0.0 and far_h < 16.0:
					entry.mode = "slam" if far_h < 7.0 else "charge"
					_enter(entry, "windup", 0.95)
		"gob":
			var home_flat := Vector3(entry.home.x - at.x, 0.0, entry.home.z - at.z)
			if not awake:
				pass
			elif state == "gather":
				wind = 1.0 - entry.timer / 1.0
				face = toward
				if entry.timer <= 0.0:
					var mouth := at + toward * (size + 0.4) + up * size * 1.0
					c._spit(mouth, (chest - mouth).normalized(), entry.hurt, 13.0, 1.6)
					for i in int(kind.get("burst", 1)) - 1:
						c._spit(mouth, (chest - mouth).normalized().rotated(up, (i + 1) * 0.18), entry.hurt, 13.0, 1.3, true)
					entry.strike = 1.0
					entry.cool = randf_range(2.6, 3.6)
					_enter(entry, "recover", 0.6)
			elif state == "recover":
				if entry.timer <= 0.0:
					_enter(entry, "hold", 0.0)
			else:
				# Keeps its distance, and its perch: it comes back to where it was put.
				if far_h < 9.0:
					want = -toward * 3.6
				elif far_h > 28.0 or home_flat.length() > 9.0:
					want = (toward if far_h > 28.0 and home_flat.length() < 9.0 else home_flat.normalized()) * 2.2
				if entry.cool <= 0.0 and far_h > 6.0 and far < 36.0:
					_enter(entry, "gather", 1.0)
		"cult":
			if not awake:
				face = toward
			elif state == "raise":
				wind = 1.0 - entry.timer / 0.85
				want = toward * 0.6
				if entry.timer <= 0.0:
					entry.strike = 1.0
					_enter(entry, "rend", 0.3)
			elif state == "rend":
				wind = 0.0
				if not entry.get("hit", false) and far < size + 2.1 and absf(chest.y - at.y) < 2.6:
					entry.hit = true
					c._hurt(entry.hurt, at, "TAKEN IN HAND")
					c._shove(toward, 9.0)
				if entry.timer <= 0.0:
					entry.hit = false
					entry.cool = randf_range(1.6, 2.4)
					_enter(entry, "open", 1.0)
			elif state == "open":
				# Spent: it stands with its hands down, and this is when to hit it or get past it.
				if entry.timer <= 0.0:
					_enter(entry, "hunt", 0.0)
			elif state == "chant":
				wind = 0.45 + 0.1 * sin(t * 9.0)
				if entry.timer <= 0.0:
					# A pull toward it, along the ground: on a bridge, along the bridge.
					if far < 22.0:
						c._shove(-toward, 7.5)
						c._cue("mantle", chest)
					entry.cool = randf_range(2.0, 3.0)
					entry.chant_cool = 9.0
					_enter(entry, "hunt", 0.0)
			else:
				entry.chant_cool = maxf(0.0, float(entry.get("chant_cool", randf_range(3.0, 7.0))) - delta)
				# Where to stand: round you, each a little to the side of the last, never on top of another.
				var mates: Array = c.alive.filter(func(o): return o != entry and o.name == entry.name and o.node.position.distance_to(at) < 14.0)
				var slot := 0
				for o in mates:
					if o.id < entry.id:
						slot += 1
				var spread: float = (slot - mates.size() * 0.5) * 0.55
				var goal: Vector3 = toward.rotated(Vector3.UP, spread if far_h > 5.0 else 0.0)
				for o in mates:
					var away: Vector3 = at - (o.node.position as Vector3)
					away.y = 0.0
					if away.length() < 2.6:
						goal += away.normalized() * (2.6 - away.length()) * 0.8
				want = goal.normalized() * 2.3 * float(kind.get("speed", 1.0))
				if far_h < size + 2.2 and entry.cool <= 0.0:
					c._cue("mantle", at)
					_enter(entry, "raise", 0.85)
				elif far_h > 9.0 and far_h < 20.0 and entry.cool <= 0.0 and float(entry.chant_cool) <= 0.0 and gaze > 0.3:
					if c.world.get("weather") != null:
						c.world.weather.sound_at("whisper", at + Vector3.UP, -4.0)
					_enter(entry, "chant", 1.3)
		"lurk":
			var seen: bool = gaze > 0.5 and far < 48.0
			if not awake:
				pass
			elif state == "crouch":
				wind = 1.0 - entry.timer / 0.7
				if entry.timer <= 0.0 or (far_h < 4.5):
					entry.dir = toward
					entry.strike = 0.8
					_enter(entry, "strike", 0.45)
			elif state == "strike":
				want = (entry.dir as Vector3) * 15.0
				if far < size + 1.7:
					c._hurt(entry.hurt, at, "SLASHED")
					entry.strike = 1.0
					entry.cool = 3.2
					_enter(entry, "melt", 1.2)
				elif entry.timer <= 0.0:
					entry.cool = 2.0
					_enter(entry, "melt", 0.9)
			elif state == "melt":
				want = -toward * 9.0
				if entry.timer <= 0.0:
					_enter(entry, "wait", 0.0)
			else:
				if seen and far_h > 6.0:
					wind = 0.35        # under your eye it barely moves, low, but it does come
					want = toward * 1.6
				elif entry.cool <= 0.0:
					want = toward * 8.5
					if far_h < 9.0:
						_enter(entry, "crouch", 0.7)
				else:
					want = Vector3.ZERO
		"skitter":
			var watched: bool = gaze > 0.8 and far > 2.6
			entry.stare = minf(3.0, float(entry.get("stare", 0.0)) + delta) if watched else 0.0
			if not awake:
				pass
			elif state == "crouch":
				wind = 1.0 - entry.timer / 0.35
				if entry.timer <= 0.0:
					entry.vy = 7.5
					entry.dir = toward
					entry.strike = 1.0
					c._cue("impact", at)
					_enter(entry, "leap", 0.55)
			elif state == "leap":
				want = (entry.dir as Vector3) * 9.0
				if (chest - at).length() < size + 1.0 and not entry.get("hit", false):
					entry.hit = true
					c._hurt(entry.hurt, at, "ON YOUR FACE")
					c.world.on_your_face()
				if entry.timer <= 0.0:
					entry.hit = false
					entry.cool = randf_range(1.4, 2.6)
					_enter(entry, "scatter", 0.7)
			elif state == "scatter":
				want = -toward.rotated(up, 0.8 * signf(sin(entry.phase * 7.0))) * 6.5
				if entry.timer <= 0.0:
					_enter(entry, "hunt", 0.0)
			elif watched and entry.stare < 2.2:
				wind = 0.12 + 0.1 * sin(t * 37.0)   # it only shivers
			elif far_h < 3.6 and entry.cool <= 0.0:
				_enter(entry, "crouch", 0.35)
			else:
				# Dash, stop, dash: and round to the side you are not looking at.
				if fposmod(t * 1.7 + entry.phase, 1.0) < 0.62:
					var side := 1.0 if sin(entry.phase * 3.0) > 0.0 else -1.0
					want = toward.rotated(up, side * (1.15 if far_h > 5.0 and gaze > 0.3 else 0.25)) * 6.8
				if far_h < 1.6:
					want = -toward * 3.0
				if want.length_squared() > 0.1:
					face = want.normalized()
		"hang":
			var watched: bool = gaze > 0.72
			var high: float = entry.home.y + 5.5
			if state == "drop":
				wind = 1.0
				if (chest - at).length() < size + 1.4 and not entry.get("hit", false):
					entry.hit = true
					c._hurt(entry.hurt, at, "IT WAS ABOVE YOU")
				if _ground(node) and entry.vy <= 0.0:
					entry.hit = false
					entry.strike = 1.0
					entry.cool = 0.8
					_enter(entry, "ground", 7.0)
			elif state == "ground":
				if entry.cool > 0.0 and entry.cool < 0.55 and far_h < 3.4:
					wind = 1.0 - entry.cool / 0.55
				if awake and far_h > 2.2:
					want = toward * (2.0 if watched else 5.2)
				if awake and far < size + 1.9 and entry.cool <= 0.0:
					c._hurt(entry.hurt, at, "PIERCED")
					entry.strike = 1.0
					entry.cool = 2.0
				if entry.timer <= 0.0 and not watched:
					_enter(entry, "rise", 2.0)
			else:
				# Up on its thread. "rise" climbs; "hunt" hangs and drifts to be over you.
				var up_speed := clampf((high - at.y) * 2.0, -2.0, 6.0)
				if state == "rise" and (entry.timer <= 0.0 or at.y >= high - 0.3):
					_enter(entry, "hunt", 0.0)
				var drift := Vector3.ZERO
				if awake and not watched and far_h > 0.8:
					drift = toward * 4.0
				node.move_and_collide(Vector3(drift.x, up_speed + sin(t * 1.3) * 0.4, drift.z) * delta)
				entry.vy = 0.0
				if awake and state == "hunt" and entry.cool <= 0.0 and far_h < 3.2 and (not watched or far < 5.0):
					c._cue("mantle", at)
					entry.vy = -6.0
					_enter(entry, "drop", 0.0)
				_face(node, toward, delta)
				entry.wind = lerpf(entry.wind, 0.0, minf(1.0, delta * 14.0))
				return
		"still":
			var watched: bool = gaze > 0.62 and far < 46.0
			entry.near = float(entry.get("near", 0.0)) + delta if watched and far_h < 4.0 else 0.0
			if not awake:
				face = Vector3.ZERO
			elif state == "rear":
				wind = 1.0 - entry.timer / 0.5
				if entry.timer <= 0.0:
					entry.dir = toward
					entry.strike = 1.0
					c._cue("growl", at)
					_enter(entry, "lash", 0.3)
			elif state == "lash":
				want = (entry.dir as Vector3) * 13.0
				if far < size + 1.8:
					c._hurt(entry.hurt, at, "CUT")
					entry.cool = 2.6
					_enter(entry, "back", 0.7)
				elif entry.timer <= 0.0:
					entry.cool = 1.8
					_enter(entry, "back", 0.4)
			elif state == "back":
				want = -toward * 7.0
				if entry.timer <= 0.0:
					_enter(entry, "hunt", 0.0)
			elif watched:
				face = Vector3.ZERO   # not a muscle
				if entry.cool <= 0.0 and entry.near > 0.9:
					face = toward
					_enter(entry, "rear", 0.5)
			elif far_h < 3.6 and entry.cool <= 0.0:
				_enter(entry, "rear", 0.5)
			elif far_h > 2.4:
				want = toward * 9.5
		"coil":
			var turn := 1.0 if sin(entry.phase * 5.0) > 0.0 else -1.0
			if not awake:
				pass
			elif state == "rear":
				wind = 1.0 - entry.timer / 0.6
				if entry.timer <= 0.0:
					entry.dir = toward
					entry.strike = 0.9
					c._cue("growl", at)
					_enter(entry, "lunge", 0.6)
			elif state == "lunge":
				want = (entry.dir as Vector3) * 12.0
				face = entry.dir
				if far < size + 1.3:
					c._hurt(entry.hurt, at, "COILED")
					entry.strike = 1.0
					entry.cool = 3.0
					_enter(entry, "off", 1.0)
				elif entry.timer <= 0.0:
					entry.cool = 2.0
					_enter(entry, "off", 0.5)
			elif state == "off":
				want = toward.rotated(up, turn * 2.3) * 6.5
				face = want.normalized()
				if entry.timer <= 0.0:
					_enter(entry, "hunt", 0.0)
			else:
				# Round and round, each lap closer.
				var ring := 8.0 + 2.0 * sin(t * 0.5)
				var inward := clampf((far_h - ring) / 4.0, -0.8, 1.0)
				want = (toward.rotated(up, turn * 1.5) + toward * inward).normalized() * 6.0
				want = want.rotated(up, sin(t * 6.0) * 0.35)
				face = want.normalized()
				if entry.cool <= 0.0 and far_h < 10.0:
					face = toward
					_enter(entry, "rear", 0.6)
		"flit":
			if not awake:
				return
			var goal: Vector3
			if state == "dive":
				goal = entry.to
				if (chest - at).length() < size + 0.9:
					c._hurt(entry.hurt, at, "SMOTHERED")
					c.world.on_your_face()
					entry.cool = 3.0
					_enter(entry, "flee", 1.0)
				elif entry.timer <= 0.0:
					entry.cool = 1.8
					_enter(entry, "flee", 0.8)
			elif state == "flee":
				goal = at - toward * 6.0 + Vector3.UP * 4.0
				if entry.timer <= 0.0:
					_enter(entry, "hunt", 0.0)
			else:
				# Never where it just was: a new place to hang every so often.
				var k := floorf(t * 1.6)
				goal = chest + Vector3(sin(k * 2.7 + entry.phase) * 6.0, 1.6 + sin(k * 1.3) * 1.4, cos(k * 2.7 + entry.phase) * 6.0)
				if entry.cool <= 0.0 and far < 14.0 and gaze < 0.75:
					entry.to = chest + toward * 1.2
					entry.strike = 0.8
					_enter(entry, "dive", 0.9)
				elif entry.cool <= -0.0 and far < 9.0 and entry.timer <= 0.0 and fposmod(t * 0.23, 1.0) < 0.04:
					entry.to = chest + toward * 1.2
					_enter(entry, "dive", 0.9)
			var go := (goal - at).limit_length(1.0) * (12.0 if state == "dive" else 7.0)
			go += Vector3(sin(t * 23.0), sin(t * 17.0), sin(t * 29.0)) * 1.4
			node.move_and_collide(go * delta)
			_face(node, toward, delta)
			return
		_:
			pass
	# A wall between you and it: it goes over the wall rather than standing at the foot of it.
	if awake and far_h > 2.2 and (state == "hunt" or state == "creep") and kind.act in CLIMBERS and want.length_squared() > 1.0 and entry.get("grip", Vector3.ZERO) == Vector3.ZERO and float(entry.get("let_go", 0.0)) <= 0.0 and _ground(node):
		var face_wall := _wall(node, at, toward, size + 1.3)
		if not face_wall.is_empty():
			entry.grip = (face_wall.normal as Vector3).normalized()
			entry.vy = 0.0
			entry.wind = 0.0
			return
	_walk(entry, delta, want, state == "leap")
	if absf(face.y) < 0.98 and face.length_squared() > 0.01:
		_face(node, face, delta)
	entry.wind = lerpf(entry.wind, wind, minf(1.0, delta * 14.0))

static func _face(node: Node3D, way: Vector3, delta: float) -> void:
	var flat := Vector3(way.x, 0, way.z)
	if flat.length_squared() > 0.0001:
		node.basis = node.basis.orthonormalized().slerp(Basis.looking_at(flat.normalized()), minf(1.0, delta * 9.0))

# 1 when the player's view points straight at the creature, falling away to 0 at the edge of view.
static func _gaze(c, at: Vector3) -> float:
	var eye: Camera3D = c.game.camera
	if eye == null:
		return 0.0
	var to := (at - eye.global_position).normalized()
	return (-eye.global_transform.basis.z).dot(to)
