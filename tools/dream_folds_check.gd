extends SceneTree
# Walks, falls and climbs through the places dream/folds.gd makes, with real keys and real physics.
#   PART=box | stair | desk | skips   godot --headless --path . --script res://tools/dream_folds_check.gd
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
func _process(_d: float) -> bool:
	if not going and not game.warming and game.game_state == "title":
		going = true
		_run()
	return false
func _ticks(n: int) -> void:
	for i in n: await physics_frame
func _let_go() -> void:
	for key in ["move_forward", "move_back", "move_left", "move_right", "jump"]: Input.action_release(key)
func _put(at: Vector3) -> void:
	_let_go()
	w.gates.forget()
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100
	await _ticks(3)
func _turn_to(at: Vector3) -> void:
	var to := at - p.global_position
	if Vector2(to.x, to.z).length() > 0.05: p.rotation.y = atan2(-to.x, -to.z)
# On foot towards a place, jumping if told to, until there or through a portal.
func _go(to: Vector3, most := 200, jump := false, near := 1.1) -> bool:
	var was: int = w.gates.passed
	var wait := 0
	for i in most:
		_turn_to(to)
		var flat := Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length()
		if flat > 0.6: Input.action_press("move_forward")
		else: Input.action_release("move_forward")
		wait = maxi(0, wait - 1)
		if jump and wait == 0 and ((p.is_on_floor() and (i > 3)) or (not p.is_on_floor() and game.jumps_used == 1 and p.velocity.y < 0.8 and (flat > 1.5 or p.global_position.y < to.y))):
			Input.action_press("jump")
			wait = 18
		await physics_frame
		game.health = 100
		if wait < 15: Input.action_release("jump")
		if w.gates.passed > was: break
		if flat < near and p.is_on_floor() and absf(p.global_position.y - to.y) < 0.9: break
	_let_go()
	return w.gates.passed > was or Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < near + 0.4
func _city_of(at: Vector3) -> int:
	var cities: Array = w.plan.islands.filter(func(i): return i.piece == "#lotus")
	for i in cities.size():
		if absf(at.y - cities[i].at.y - 20.0) < 45.0 and Vector2(at.x - cities[i].at.x, at.z - cities[i].at.z).length() < 176.0: return i
	return -1
func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	var t := Time.get_ticks_msec()
	game._build_arena()
	print("INFO built ", Time.get_ticks_msec() - t)
	game._start_match()
	w = game.sky_world
	w.foes.tick = 1e9                 # nobody knocks you about while this is measured: tools/dream_foes_check.gd has them
	p = game.player
	await _ticks(20)
	var part := OS.get_environment("PART")
	for name_ in ["box", "stair", "desk", "skips"]:
		if part == "" or part == name_: await call("_" + name_)
	print("RESULT dream_folds passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func _porch(name_: String) -> Dictionary:
	var all: Array = w.folds.porches.filter(func(q): return q.name == name_)
	_check(all.size() == 1, name_ + ": there is a way to it")
	return all[0]

# From the resting step, over the two stones.
func _reach(porch: Dictionary) -> void:
	await _put(porch.step.at + Vector3.UP * 0.2)
	var from: Vector3 = porch.step.at + porch.out * float(porch.step.half)
	var to: Vector3 = porch.at - porch.out * 7.0
	for q in [0.28, 0.72]: await _go(from.lerp(to, q), 120, true)
	_check(await _go(porch.at - porch.out * 5.0, 140, true, 1.6) and p.global_position.y > porch.at.y - 0.5, porch.name + ": reached on foot from the way up")

func _clear(at: Vector3, half: float, what: String) -> void:
	var least := INF
	for s in w.plan.shafts: least = minf(least, Vector2(s.x - at.x, s.y - at.z).length() - half)
	for route in w.plan.routes:
		for s in route.steps:
			if absf(s.at.y - at.y) < 40.0: least = minf(least, Vector2(s.at.x - at.x, s.at.z - at.z).length() - half)
	_check(least > 4.0, "%s hangs clear of the ways and the shafts (%.0f m)" % [what, least])

func _box() -> void:
	var porch := _porch("box")
	await _reach(porch)
	for k in 4:
		var g: Dictionary = w.folds.gardens[k]
		await _clear(g.at, 17.0, "garden %d" % k)
		var n: Vector3 = g.gate.to.frame.basis.z
		await _put(porch.at + n * 4.6 + Vector3.UP * 0.2)
		await _go(porch.at, 90)
		await _ticks(40)
		_check(p.global_position.distance_to(g.at) < 16.0 and p.is_on_floor() and w.biome == g.kind, "box side %d puts you down in its garden, and it is biome %d (%d)" % [k, g.kind, w.biome])
		if k == 0:
			await _go(g.gate.frame.origin, 160)
			_check(p.global_position.distance_to(porch.at) < 9.0 and w.biome == 0, "and the arch lets you back out")
			await _put(g.frame * Vector3(0, 0.3, 8))
		# Up its stones.
		var got := 0
		for i in w.folds.WAY.size():
			var q := Vector3(w.folds.WAY[i].x * g.side, 2.0 + i * 2.15, w.folds.WAY[i].y)
			var on := false
			for turn in 6:
				if await _go(g.frame * q, 110, true, 1.3) and absf(p.global_position.y - (g.frame * q).y) < 1.0:
					on = true
					break
				var back := Vector3(w.folds.WAY[i - 1].x * g.side, 2.2 + (i - 1) * 2.15, w.folds.WAY[i - 1].y) if i > 0 else Vector3(0, 0.3, 8)
				await _put(g.frame * back)
			if on: got += 1
		await _go(g.top.frame.origin - Vector3(0, 2.3, 0) - g.top.frame.basis.z, 160, true, 0.2)
		await _ticks(30)
		_check(got == 9 and _city_of(p.global_position) == 1, "garden %d can be climbed (%d of 9), and flies you over the next city (%d)" % [k, got, _city_of(p.global_position)])

func _stair() -> void:
	var porch := _porch("stair")
	await _reach(porch)
	var s: Dictionary = w.folds.stair
	_clear(s.frame.origin, 20.0, "the stair")
	await _go(porch.frame * Vector3(0, 0, -6), 160)
	await _ticks(20)
	_check(p.global_position.distance_to(s.frame * Vector3(15, 3, 0)) < 5.0, "the arch leads on to it")
	var seen := {}
	for lap in 3:
		for k in ([2, 3, 4] if lap == 0 else [1, 2, 3, 4]):
			var c: Vector3 = w.folds._corner(k) + Vector3(0, 3.0 * k, 0)
			await _go(s.frame * c, 220)
		# Straight on through the arch at the top.
		await _go(s.frame * Vector3(0, 0, -1.0), 60, false, 0.6)
		seen[w.biome] = true
	_check(s.laps == 3 and seen.size() == 3, "three times up and round: %d laps, %d worlds, at %.1f m" % [s.laps, seen.size(), (s.frame.affine_inverse() * p.global_position).y])
	await _put(s.frame * Vector3(0, 0.2, 0))
	await _go(s.frame * Vector3(0, 0, 4.0), 90)
	await _ticks(60)
	_check(_city_of(p.global_position) == 2, "turn round, and it is another city (%d)" % _city_of(p.global_position))

func _desk() -> void:
	var porch := _porch("desk")
	await _reach(porch)
	var d: Dictionary = w.folds.desk
	_clear(d.frame.origin, 45.0, "the desk")
	await _go(porch.frame * Vector3(0, 0, -6), 160)
	await _ticks(40)
	_check(p.is_on_floor() and (d.frame.affine_inverse() * p.global_position).distance_to(Vector3(-28, 0, 14)) < 9.0, "through the keyhole and on to the desk %s" % (d.frame.affine_inverse() * p.global_position))
	await _put(d.frame * Vector3(-10, 0.2, 3))
	var ok := true
	for q in [Vector3(-10, 2.5, -1.4), Vector3(-9, 4.9, -3.6), Vector3(-9, 7.4, -5.0), Vector3(-10, 9.7, -8.5)]:
		ok = await _go(d.frame * q, 130, true, 1.0) and ok
	_check(ok and (d.frame.affine_inverse() * p.global_position).y > 9.3, "up the books (%.1f)" % (d.frame.affine_inverse() * p.global_position).y)
	await _go(d.frame * Vector3(-7, 11, -9.4), 60, true)
	await _go(d.frame * Vector3(d.mug.x - 4.7, d.rim + 0.6, d.mug.z), 260)
	_check((d.frame.affine_inverse() * p.global_position).y > d.rim - 0.3, "along the pencil to the mug %s" % (d.frame.affine_inverse() * p.global_position))
	await _go(d.frame * (d.mug + Vector3(2, d.rim - 1.3, -1)), 90)
	await _go(d.frame * (d.bottle + Vector3(0, 11.8, 0)), 150, true)
	_check((d.frame.affine_inverse() * p.global_position).y > 11.4, "out of the coffee and on to the bottle (%.1f)" % (d.frame.affine_inverse() * p.global_position).y)
	await _go(w.folds.desk_clock.top, 160, true)
	_check(absf(p.global_position.y - w.folds.desk_clock.top.y) < 0.8, "up on the clock (%.1f)" % (p.global_position.y - w.folds.desk_clock.top.y))
	var g = w.folds.desk_clock.gate
	await _put(w.folds.desk_clock.top + Vector3(0, 0.3, 0))
	await _go(g.frame.origin - g.frame.basis.z * 2.0, 100, false, 0.3)
	await _ticks(20)
	print("INFO bells: at ", (g.frame.affine_inverse() * p.global_position).snapped(Vector3.ONE * 0.1), " world ", p.global_position.round(), " leads to ", g.to.frame.origin.round() if g.to else null, " passed ", w.gates.passed, " flight ", w.orbit.flight, " wall ", p.get_slide_collision(0).get_collider().get_path() if p.get_slide_collision_count() else "")
	_check(_city_of(p.global_position) == 3, "between the bells is the next city (%d)" % _city_of(p.global_position))

func _skips() -> void:
	var porch := _porch("skips")
	await _reach(porch)
	for q in w.folds.pools: _clear(q.at, 9.0, "a pool")
	# No car of theirs goes through what you stand on: into a pool, or on its wheels.
	for i in w.folds.pools.size() - 1:
		var arc: Dictionary = w.folds.arc_of(i, 15.0)
		var ground: Dictionary = w.folds.pools[i + 1]
		var deep := 0.0
		for c in 2:
			var box := AABB(Vector3(-2.8, 0.0, -1.1), Vector3(5.5, 1.5, 2.2))     # less the beams of its lamps
			for s in 900:
				var at_: Dictionary = w.folds.car_at(i, c, arc, 5000.0 + s * 0.03)
				if not at_.there: continue
				for k in 8:
					var q: Vector3 = at_.frame * box.get_endpoint(k) - ground.at
					var r := Vector2(q.x, q.z).length()
					if r < 8.0 and r > (0.0 if i == w.folds.pools.size() - 2 else 3.4) and q.y < 0.0 and q.y > -6.0: deep = maxf(deep, -q.y)
		_check(deep < 0.35, "the cars of throw %d keep out of the ground (%.2f m in at worst)" % [i, deep])
	await _go(porch.frame * Vector3(0, 0, -6), 160)
	await _ticks(30)
	_check(p.global_position.distance_to(w.folds.pools[0].at) < 9.0, "the door leads to the first pool")
	var was: int = w.gates.passed
	await _go(w.folds.pools[0].at, 120)
	_let_go()
	var worlds := {}
	for i in 1500:
		await physics_frame
		game.health = 100
		worlds[w.biome] = true
		if p.is_on_floor() and w.gates.passed - was >= 4: break
	_check(w.gates.passed - was == 4 and p.global_position.distance_to(w.folds.pools[-1].at) < 9.0, "hands off, it skips you to the last (%d throws, %.0f m off)" % [w.gates.passed - was, p.global_position.distance_to(w.folds.pools[-1].at)])
	_check(worlds.size() >= 3, "through %d worlds" % worlds.size())
	var a = w.folds.pools[-1].arch
	await _go(a.frame.origin - a.frame.basis.z * 2.0, 200, false, 0.3)
	await _ticks(20)
	_check(_city_of(p.global_position) == 4, "and the door there is the next city (%d)" % _city_of(p.global_position))
