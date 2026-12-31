extends SceneTree
# The way down in the open world (dream/down.gd): platform 0 in the dark, a few steps at a time, each one
# holding you, and a run of them done with real key presses.
#   godot --headless --path . --script res://tools/dream_down.gd
#   PART=foot, PART=hold0 and PART=hold1 are its thirds, to run side by side; with none it does it all.
var game
var w
var d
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

func _put(at: Vector3) -> void:
	w.stop_ride()
	d.below = true
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100

func _on() -> int:
	if not p.is_on_floor(): return -1
	for i in p.get_slide_collision_count():
		var hit = p.get_slide_collision(i).get_collider()
		if hit is Node and hit.has_meta("down"): return int(hit.get_meta("down"))
	return -1

# Where on it to stand, wherever it has got to by now.
func _middle(i: int) -> Vector3:
	var body: Node3D = d.batches[i].steps[0].get_child(0)
	var out := Vector3.ZERO
	if d.route[i].kind == "ring": out = body.global_basis * Vector3(0, 0, float(d.route[i].a) - 1.3)
	return body.global_position + out

func _go(i: int) -> bool:
	Input.action_press("move_forward")
	var jumped := false
	for t in 60 * 4:
		game.health = 100
		var to := _middle(i) - p.global_position
		var flat := Vector2(to.x, to.z)
		p.rotation.y = atan2(-to.x, -to.z)
		if flat.length() < 1.2 and not p.is_on_floor(): Input.action_release("move_forward")
		else: Input.action_press("move_forward")
		if p.is_on_floor() and _on() >= i: break
		if p.is_on_floor():
			# Jump where the floor stops.
			var ahead := p.global_position + p.velocity.normalized() * 0.9
			var ray := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.5, ahead + Vector3.DOWN * 1.6, 1)
			ray.exclude = [p.get_rid()]
			if not p.get_world_3d().direct_space_state.intersect_ray(ray):
				Input.action_press("jump")
				jumped = true
		else: Input.action_release("jump")
		if p.global_position.y < d.route[i].at.y + d.shift.y - 14.0: break
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("jump")
	return p.is_on_floor() and _on() >= i

func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	w = game.sky_world
	d = w.depths
	p = game.player
	w.critters.set_physics_process(false)
	var kinds := {}
	var same := 0
	for i in d.route.size():
		kinds[d.route[i].kind] = kinds.get(d.route[i].kind, 0) + 1
		if i > 0 and d.route[i].kind == d.route[i - 1].kind: same += 1
	Engine.max_fps = 0
	print("INFO ", d.route.size(), " steps ", kinds, " sets ", w.deep_sets.size())
	_check(kinds.size() >= 18 and same == 0, "%d sorts of step, never the same twice running (%d)" % [kinds.size(), same])
	_check(w.number_at(d.zero.y) == 0 and d.zero.y < -100.0 and w.number_at(d.route[-1].at.y) == -1000, "0 is at %d m, the last is -1000" % d.zero.y)
	_check(w.deep_sets.size() == w.DEEP_SETS.size(), "every set piece has a way out to it (%d)" % w.deep_sets.size())
	# How well it winds: a stair turns the same way every time.
	var turns := [0, 0]
	for i in range(2, d.route.size()):
		var a: Vector3 = d.route[i - 1].at - d.route[i - 2].at
		var b: Vector3 = d.route[i].at - d.route[i - 1].at
		turns[0 if a.x * b.z - a.z * b.x > 0.0 else 1] += 1
	_check(mini(turns[0], turns[1]) > d.route.size() / 4, "it turns both ways %s" % [turns])
	_put(d.zeros[7] + Vector3.UP)
	await _ticks(30)
	_check(p.is_on_floor() and d.unlocked == 0, "platform 0 looks like the end")
	await _ticks(190)
	_check(d.unlocked == 2, "then two turn up (%d)" % d.unlocked)
	var part := OS.get_environment("PART")
	# On foot.
	var made := 0
	var missed: Array = []
	var most := 0
	var run := 12
	for i in (run if part in ["", "foot"] else 0):
		await _ticks(12)
		var ok := false
		for attempt in 3:
			if attempt > 0 or (_on() < i - 1):
				_put((_middle(i - 1) if i > 0 else d.zero) + Vector3.UP * 0.6)
				await _ticks(25)
			if _on() >= i: ok = true
			else: ok = await _go(i)
			if ok: break
		if ok: made += 1
		else:
			missed.append([i, d.route[i - 1].kind if i else "0", d.route[i].kind, (d.route[i].at - (d.route[i - 1].at if i else d.zero_base)).snapped(Vector3.ONE * 0.1)])
			_put(_middle(i) + Vector3.UP)
		await _ticks(50)
		if _on() < 0: _put(_middle(i) + Vector3.UP * 0.6)
		await _ticks(75)
		most = maxi(most, d.unlocked - 1 - maxi(d.under, i))
	if part in ["", "foot"]: _check(made >= run - 3, "%d of %d on foot, missed %s" % [made, run, missed])
	if part in ["", "foot"]: _check(most <= 3, "never more than %d ahead of you" % most)
	# The rest by hand.
	var bad: Array = []
	for i in range(run, d.route.size()):
		while d.unlocked <= i: d._unlock()
	await _ticks(75)
	var half: int = (run + d.route.size()) / 2
	var span: Array = range(run, d.route.size())
	if part == "foot": span = []
	elif part == "hold0": span = range(run, half)
	elif part == "hold1": span = range(half, d.route.size())
	for i in span:
		if d.route[i].kind == "phase" or i % 3 == 1: continue      # a third left out, for time
		_put(_middle(i) + Vector3.UP * 0.5)
		await _ticks(17)
		if _on() != i:
			# Some move, and one at rest does not always report what it rests on: put back and watched for a while.
			_put(_middle(i) + Vector3.UP * 0.5)
			for k in 40:
				await _ticks(1)
				if _on() == i: break
		if _on() != i: bad.append([i, d.route[i].kind, p.is_on_floor(), (p.global_position - _middle(i)).snapped(Vector3.ONE * 0.1)])
	if part != "foot": _check(bad.is_empty(), "all the others hold you %s" % [bad])
	print("RESULT dream_down passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
