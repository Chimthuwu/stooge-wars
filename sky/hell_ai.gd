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
# entry.state / entry.timer / entry.cool carry the machine; entry.vy the fall.

const SIGHT := 44.0
const LEASH := 70.0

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
		_:
			pass
	_walk(entry, delta, want, state == "leap")
	if absf(face.y) < 0.98 and face.length_squared() > 0.01:
		var flat_face := Vector3(face.x, 0, face.z)
		if flat_face.length_squared() > 0.0001:
			node.basis = node.basis.slerp(Basis.looking_at(flat_face.normalized()), minf(1.0, delta * 9.0))
	entry.wind = lerpf(entry.wind, wind, minf(1.0, delta * 14.0))

# 1 when the player's view points straight at the creature, falling away to 0 at the edge of view.
static func _gaze(c, at: Vector3) -> float:
	var eye: Camera3D = c.game.camera
	if eye == null:
		return 0.0
	var to := (at - eye.global_position).normalized()
	return (-eye.global_transform.basis.z).dot(to)
