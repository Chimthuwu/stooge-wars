extends SceneTree
# The long belts, the trains, the portals that move, what fills the sky, the way out from the moon and the
# crowds (dream/haul.gd, more.gd, far.gd, foes.gd). PART: haul, more, fly, far, cross (WAY=0..2),
# crowd, or all.
#   godot --headless --fixed-fps 60 --path . --script res://tools/dream_haul_check.gd
const Weave := preload("res://dream/weave.gd")
const Gates := preload("res://dream/gates.gd")
const Haul := preload("res://dream/haul.gd")
var game
var w
var p: CharacterBody3D
var passed := 0
var failed := 0
var going := false
func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok: passed += 1
	else: failed += 1
func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
func _physics_process(_d: float) -> bool:
	if Weave.held >= 0.0: Weave.held += 1.0 / 60.0
	return false
func _process(_d: float) -> bool:
	if not going and not game.warming and game.game_state == "title":
		going = true
		_run()
	return false
func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	while game.game_state != "playing" or game.warming: await process_frame
	w = game.sky_world
	p = game.player
	Weave.held = 480.0
	var part := OS.get_environment("PART")
	if part != "crowd": w.foes.tick = 1e9
	if part in ["", "haul"]: await _haul()
	if part in ["", "more"]: await _more()
	if part in ["", "fly"]: await _fly()
	if part in ["", "far"]: await _far()
	if part in ["", "cross"]: await _crossings()
	if part in ["", "crowd"]: await _crowd()
	print("RESULT dream_haul passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
func _put(at: Vector3, ticks := 1) -> void:
	w.gates.forget()
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100
	for i in ticks:
		game.health = 100
		await physics_frame
func _where(i: int) -> Vector3: return w.haul.lines[i].frame.affine_inverse() * p.global_position

func _haul() -> void:
	var h = w.haul
	_check(h.lines.size() == 5, "%d long lines, %d m of belt in one piece each" % [h.lines.size(), int(Haul.LONG)])
	# The little ones on the plazas move you too.
	var b: Dictionary = w.play.belts[0]
	await _put(b.frame * Vector3(0, b.top + 0.1, 0), 20)
	var from := p.global_position
	for i in 30: await physics_frame
	_check(from.distance_to(p.global_position) > 1.0, "a plaza's belt carries you: %.1f m in half a second" % from.distance_to(p.global_position))
	# Stand still on the long one, on the left: up through every line in turn.
	await _put(h.lines[0].frame * Vector3(-2.7, 0.1, 100.0), 15)
	var z := _where(0).z
	for i in 60: await physics_frame
	_check(absf(_where(0).z - z - Haul.UP_SPEED) < 1.5, "the long belt goes at %.1f m/s" % (_where(0).z - z))
	for i in lines_():
		await _put(h.lines[i].frame * Vector3(-2.9, 0.1, 196.0), 5)
		var through := false
		for t in 240:
			await physics_frame
			game.health = 100
			var at := _where((i + 1) % 5)
			if absf(at.y) < 1.5 and at.z > -209.0 and at.z < -170.0 and absf(at.x + 2.9) < 0.8:
				through = true
				break
		_check(through, "line %d's belt goes on as line %d's" % [i, (i + 1) % 5])
		if through:
			for t in 30: await physics_frame
			_check(p.is_on_floor() and _where((i + 1) % 5).y > -0.3, "and you are still standing on it")
	# The broken one goes the other way.
	await _put(h.lines[2].frame * Vector3(Haul.DOWN_X, 0.15, -200.0), 5)
	var down := false
	for t in 200:
		await physics_frame
		if _where(1).length() < 212.0 and _where(1).z > 150.0: down = true
	_check(down, "the broken belt takes you down a line")
	# The train: ride a flat wagon out of one line and into the next.
	var spot := []
	for t in range(0, 3000):
		var held := 500.0 + t * 0.1
		var at: float = h._along(1, 1, held)
		if at > 60.0 and at < 64.0:
			spot = [held, at]
			break
	Weave.held = spot[0]
	await _put(h.lines[1].frame * Vector3(Haul.RAIL_X, 0.4, spot[1] - 0.5), 1)
	for i in 3: await physics_frame
	at_wagon(1, 1)
	for i in 20: await physics_frame
	_check(h.aboard != null, "a wagon takes you with it")
	z = _where(1).z
	for i in 60: await physics_frame
	_check(absf(_where(1).z - z - Haul.TRAIN_SPEED) < 1.5, "at %.1f m/s" % (_where(1).z - z))
	var over := false
	for t in 900:
		await physics_frame
		game.health = 100
		if h.aboard != null and h.aboard[0] == 2 and _where(2).z > -150.0:
			over = true
			break
	_check(over, "through the portal, and still on the train")
	# The portals that move: walked into, and swept up by.
	for i in [0, 3]:
		var line: Dictionary = h.lines[i]
		var passed_: int = w.gates.passed
		var hit := false
		await _put(line.frame * Vector3(-0.9, 0.1, -135.0), 1)
		for t in 260:
			var g: Gates.Gate = line.slide[0]
			var local: Vector3 = line.frame.affine_inverse() * g.frame.origin
			var me := _where(i)
			if me.z < -118.2: p.global_position += line.frame.basis.x * clampf(local.x - me.x, -0.12, 0.12)
			await physics_frame
			if w.gates.passed > passed_ and absf(_where(i).z - 44.0) < 12.0:
				hit = true
				break
		_check(hit, "a door sliding over the belt sends you 160 m on")
		passed_ = w.gates.passed
		hit = false
		for t in 2400:
			var run: Vector3 = line.frame.affine_inverse() * line.runner.frame.origin
			if run.z > -60.0 and run.z < 60.0 and (t % 2 == 0): break
			Weave.held += 1.0
			await physics_frame
		var ahead: Vector3 = line.runner.frame.origin + line.frame.basis.z * 3.0
		w.gates.forget()
		for t in 90:
			# Held still in the air in front of it: it comes to you.
			p.global_position = Vector3(line.runner.frame.origin.x, line.runner.frame.origin.y - 0.9, line.runner.frame.origin.z) * Vector3(1, 1, 1) if false else ahead - Vector3(0, 0.9, 0)
			p.velocity = Vector3.ZERO
			await physics_frame
			if w.gates.passed > passed_:
				hit = true
				break
		_check(hit, "one that comes at you takes you")
	# Both ways by the docks.
	var good := 0
	for line in h.lines:
		for dock in line.docks:
			for g: Gates.Gate in [dock.gate, dock.city]:
				await _put(g.frame * Vector3(0, -g.half.y + 0.35, 1.6), 3)
				for t in 60:
					p.velocity = -g.frame.basis.z * 5.0 + Vector3(0, p.velocity.y, 0)
					p.global_position -= g.frame.basis.z * 0.08
					await physics_frame
					if p.global_position.distance_to(g.goal().frame.origin) < 5.0: break
				for t in 20: await physics_frame
				if p.global_position.distance_to(g.goal().frame.origin) < 12.0: good += 1
				else: print("dock ", line.i, " ", g == dock.city, " ended ", p.global_position.distance_to(g.goal().frame.origin))
	_check(good >= 19, "the docks' doors go to the cities and back: %d of 20" % good)
	var empty := 0
	for g: Gates.Gate in w.gates.gates: if g.on and g.goal() == null and absf(g.half.x - 2.7) > 0.01: empty += 1     # those at the tops of the loops are set as you go
	_check(empty == 0, "every door here leads somewhere (%d do not)" % empty)
func lines_() -> Array: return range(w.haul.lines.size())
func at_wagon(_i: int, _k: int) -> void: pass

func _stand(at: Vector3) -> bool:
	await _put(at + Vector3(0, 0.8, 0), 45)
	return p.is_on_floor() and absf(p.global_position.y - at.y) < 1.6

func _fly() -> void:
	var m = w.more
	# Walk into the first door of a flight, let go, and see where you come down.
	var landed := 0
	# Nobody about: this is where the doors send you, not who knocks you off on the way.
	for camp in w.foes.camps: camp.wait = 1e9
	for horde in w.foes.hordes: horde.wait = 1e9
	for e in w.critters.alive.duplicate(): e.node.queue_free()
	w.critters.alive.clear()
	for i in m.saved.flights.size():
		var f: Dictionary = m.saved.flights[i]
		await _put(f.base + Vector3(0, 0.5, 0), 10)
		for t in 900:
			if t < 30: p.global_position += f.way * 0.1
			await physics_frame
			game.health = 100
			if t > 40 and w.orbit.flight.is_empty() and p.is_on_floor(): break
			if p.global_position.y < f.base.y - 6.0: break
		if p.global_position.distance_to(f.goal) < 6.5: landed += 1
		else: print("flight ", i, " ", f.base.round(), " ended ", (p.global_position - f.goal).round(), " doors ", w.gates.passed)
	_check(landed == m.saved.flights.size() and landed >= 8, "four doors throw you a hundred metres up: %d of %d" % [landed, m.saved.flights.size()])

func _more() -> void:
	var m = w.more
	print("have ", m.saved.routes.size(), " ways, ", m.saved.belts.size(), " belts, ", m.saved.fields.size(), " fields, ", m.saved.mills.size(), " mills, ", m.saved.beams.size(), " beams")
	_check(m.saved.routes.size() >= 12, "%d more ways up" % m.saved.routes.size())
	_check(m.saved.belts.size() >= 24 and m.saved.fields.size() >= 20, "%d belts between ways, %d fields of trampolines" % [m.saved.belts.size(), m.saved.fields.size()])
	var rode := 0
	var tried := 0
	for k in range(int(OS.get_environment("WAY")), m.saved.belts.size(), 22):
		tried += 1
		var b: Array = m.saved.belts[k]
		await _put(b[0].move_toward(b[1], 2.0) + Vector3(0, 0.5, 0), 5)
		for t in 1300:
			await physics_frame
			game.health = 100
			if p.global_position.distance_to(b[1]) < 4.0 or p.global_position.y < minf(b[0].y, b[1].y) - 4.0: break
		if p.global_position.distance_to(b[1]) < 4.5: rode += 1
		else: print("belt ", k, " ", b[0].round(), " ended ", p.global_position.distance_to(b[1]))
	_check(rode == tried, "standing still, a belt takes you to its other end: %d of %d" % [rode, tried])
	if OS.has_environment("WAY") and OS.get_environment("WAY") != "0": return
	var bounced := 0
	tried = 0
	for k in range(0, m.saved.fields.size(), 8):
		tried += 1
		var at: Vector3 = m.saved.fields[k]
		await _put(at + Vector3(0, 1.5, 0), 1)
		var top := at.y
		for t in 160:
			await physics_frame
			top = maxf(top, p.global_position.y)
		if top > at.y + 8.0: bounced += 1
		else: print("field ", k, " ", at.round(), " top ", top - at.y)
	_check(bounced == tried, "a trampoline throws you: %d of %d" % [bounced, tried])
	# How empty it is: from places in the air round the cities, how far to something you can stand on.
	var stand: Array = w.steps_at.map(func(s): return s[0])
	var gaps := []
	for city in w.plan.islands.filter(func(i): return i.piece == "#lotus" and not i.flip):
		var near := 0
		for k in 24:
			var at: Vector3 = city.at + Vector3(sin(TAU * k / 24.0) * 215.0, 45.0, cos(TAU * k / 24.0) * 215.0)
			if stand.any(func(s): return s.distance_to(at) < 45.0): near += 1
		gaps.append(near)
	print("round each city, how many of 24 places have a step within 45 m: ", gaps)

func _far() -> void:
	var f = w.outer
	_check(f.places.size() == 9, "%d places out there, the last %d m off" % [f.places.size(), int(f.places[-1].at.distance_to(w.moon))])
	var stood := 0
	for place in f.places:
		if await _stand(place.spots[0]): stood += 1
		else: print("no footing on ", place.name, " ", p.global_position - place.spots[0])
	_check(stood == f.places.size(), "you can stand on all of them: %d" % stood)
	_check(f.reached == 8 and f.home_gate.on, "the last one opens the door home")
	# Fall off, and be fetched.
	var way: Array = f.ways[3]
	await _put(f.places[2].spots[0] + Vector3(0, 0.5, 0), 40)
	var safe: Vector3 = f.safe
	await _put((way[0] as Vector3).lerp(way[1], 0.5) - Vector3(0, 40, 0), 1)
	for t in 600:
		await physics_frame
		if p.global_position.distance_to(safe) < 3.0 and p.is_on_floor(): break
	_check(p.global_position.distance_to(safe) < 4.0, "miss, and you are put back where you last stood")
	_check(w.waking(game.mp.me()).distance_to(safe) < 4.0, "die out there, and you wake there")
	_check(w.pull.is_empty(), "the moon does not drag you back")
	await _hops()
func _crossings() -> void:
	var f = w.outer
	# Nobody blocked, nothing too far: on foot, every stretch, in jumps a person can make.
	for i in f.ways.size():
		if f.ways[i][2] == "doors" or (OS.has_environment("WAY") and int(OS.get_environment("WAY")) != i % 3): continue
		if f.ways[i][2] in ["rocks", "tramps", "ghosts"]:
			# The runner here cannot steer a big bounce, nor wait for a stone to come back: these are measured against what a jump covers instead.
			var g: float = game.arena_gravity * game.gravity_scale(f.ways[i][0])
			var reach: float = 2.0 * game.arena_jump / g * 12.0
			var widest := 0.0
			var last := [f.ways[i][0], 0.0]
			for s in f.stones.filter(func(q): return q[2] == i) + [[f.ways[i][1], 0.0, i]]:
				widest = maxf(widest, Vector2(s[0].x - last[0].x, s[0].z - last[0].z).length() - s[1] - last[1])
				last = s
			_check(widest < reach * 0.75, "%s: the widest gap is %.1f m, and one jump goes %.1f" % [f.ways[i][2], widest, reach])
			continue
		var got: float = await _cross(f.ways[i][0], f.ways[i][1], f.ways[i][3], 11.0 if f.ways[i][2] in ["movers", "ghosts"] else 17.0)
		_check(got < 9.0, "%s is crossed on foot (%.0f m short)" % [f.ways[i][2], got])
func _hops() -> void:
	var f = w.outer
	# And the doors.
	var hops := 0
	for k in range(0, f.sliding.size(), 2):
		var a: Gates.Gate = f.sliding[k][0]
		var b: Gates.Gate = f.sliding[k + 1][0]
		await _put(a.frame * Vector3(0, -1.6, 1.0), 2)
		for t in 50:
			p.global_position += (a.frame * Vector3(0, -2.0, -0.6) - p.global_position).limit_length(0.12) * Vector3(1, 0, 1)
			await physics_frame
			if p.global_position.distance_to(b.frame.origin) < 6.0: break
		for t in 40: await physics_frame
		if p.global_position.distance_to(b.frame.origin) < 12.0 and p.is_on_floor(): hops += 1
	_check(hops == 3, "doors over the gaps too wide to jump: %d of 3" % hops)

# Runs at the far edge, and jumps when there is no floor ahead, twice if it must.
func _cross(from: Vector3, to: Vector3, way: Vector3, far := 17.0) -> float:
	var best := INF
	for go in 3:
		await _put(from - way * 2.0 + Vector3(0, 0.8, 0), 20)
		var space := p.get_world_3d().direct_space_state
		var aim := to
		var jumps := 2
		var since := 1.0
		for t in 3600:
			game.health = 100
			since += 1.0 / 60.0
			var here := p.global_position
			var left := (to - here).dot(way)
			best = minf(best, maxf(0.0, left) if absf(here.y - to.y) < 9.0 or left > 9.0 else best)
			if left < 2.0 and p.is_on_floor():
				Input.action_release("move_forward")
				return 0.0
			if here.y < minf(from.y, to.y) - 14.0: break
			# The next thing to stand on that is further on.
			if p.is_on_floor() or t % 6 == 0:
				var pick := Vector3.INF
				var level := lerpf(to.y, from.y, clampf(left / from.distance_to(to), 0.0, 1.0))
				var most := -INF
				for d in range(3, int(far) + 6):
					for s in range(-8, 9):
						var q := here + way * d + way.cross(Vector3.UP) * s
						var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, level + 4.5, q.z), Vector3(q.x, level - 7.0, q.z), 3, [p.get_rid()]))
						if hit.is_empty() or hit.normal.y < 0.7: continue
						var score := d * 1.0 - absf(s) * 0.35 - maxf(0.0, d - far) * 4.0
						if score > most:
							most = score
							pick = hit.position
				aim = pick if pick.is_finite() and left > 5.0 else (to if left < 12.0 else aim)
			var flat := Vector3(aim.x - here.x, 0, aim.z - here.z)
			var push := flat.normalized()
			if p.is_on_floor():
				jumps = 2
				var edge := space.intersect_ray(PhysicsRayQueryParameters3D.create(here + push * 1.0 + Vector3(0, 1.2, 0), here + push * 1.0 - Vector3(0, 1.6, 0), 3, [p.get_rid()]))
				if edge.is_empty() or p.is_on_wall():
					_tap()
					jumps = 1
					since = 0.0
			elif p.velocity.y < 0.0 and jumps > 0 and flat.length() > 2.0 and since > 0.35 and here.y < aim.y + 2.5:
				_tap()
				jumps -= 1
			p.rotation.y = atan2(-push.x, -push.z)
			if flat.length() > 0.7: Input.action_press("move_forward")
			else: Input.action_release("move_forward")
			await physics_frame
	return best

func _tap() -> void:
	Input.action_press("jump")
	for i in 2: await physics_frame
	Input.action_release("jump")

func _crowd() -> void:
	var foes = w.foes
	print("camps ", foes.camps.size(), " places for a crowd of the dead ", foes.hordes.size())
	_check(foes.camps.size() > 150 and foes.hordes.size() >= 12, "%d camps and %d hordes" % [foes.camps.size(), foes.hordes.size()])
	var counts := []
	for island in w.plan.islands.filter(func(i): return i.piece == "#lotus" and not i.flip):
		for e in w.critters.alive.duplicate(): e.node.queue_free()
		w.critters.alive.clear()
		for c in foes.camps: c.wait = 0.0
		for t in 150:
			p.global_position = island.spots[4] + Vector3(0, 1.2, 0)
			p.velocity = Vector3.ZERO
			game.health = 100
			await physics_frame
		counts.append(w.critters.alive.size())
	print("alive round you in a street, city by city: ", counts)
	_check(counts.min() >= 8, "every city's streets are full of them")
	var began := Time.get_ticks_usec()
	for t in 120: w.critters.step(1.0 / 60.0, w.biome)
	print("they cost %.2f ms a frame (%d of them)" % [(Time.get_ticks_usec() - began) / 120000.0, w.critters.alive.size()])
	var horde: Dictionary = foes.hordes[1]
	for q in foes.hordes: q.wait = 0.0
	p.global_position = Vector3(400, 700, 400)
	await physics_frame
	for q in 20: foes._dead(p.global_position, p)
	for q in foes.hordes: q.wait = 0.0
	for t in 420:
		p.global_position = horde.spots[0] + Vector3(0, 1.0, 0)
		p.velocity = Vector3.ZERO
		game.health = 100
		await physics_frame
	var up: Array = foes.dead.filter(func(d): return d.alive and d.visible)
	_check(foes.walking != null and up.size() >= 16, "%d of the dead walking at once" % up.size())
	var near: int = up.filter(func(d): return d.global_position.distance_to(p.global_position) < 12.0).size()
	_check(near >= 3, "and they come for you: %d close" % near)
	for d in up: d.civilian_hurt(9999, p.global_position)
	for t in 40: await physics_frame
	_check(foes.walking == null, "kill them all and it is over")
