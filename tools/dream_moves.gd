extends SceneTree
# Ground pound, wall climb and the tunnel that lets you out behind yourself (dream/moves.gd), with real key presses.
#   godot --headless --path . --script res://tools/dream_moves.gd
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

func _put(at: Vector3) -> void:
	w.stop_ride()
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100

func _slab(at: Vector3, size: Vector3, slick := false) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	if slick: body.set_meta("slick", true)
	w.add_child(body)
	return body

# Runs at a wall holding jump; the most height gained.
func _climb_at(at: Vector3) -> float:
	_put(at)
	p.rotation.y = 0.0
	await _ticks(20)
	var from := p.global_position.y
	var best := 0.0
	Input.action_press("move_forward")
	await _ticks(25)
	Input.action_press("jump")
	for i in 150:
		await physics_frame
		best = maxf(best, p.global_position.y - from)
	Input.action_release("jump")
	Input.action_release("move_forward")
	await _ticks(90)
	return best

func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	w = game.sky_world
	p = game.player
	# A bare floor well outside the world, with a wall you can climb and one you cannot.
	var base := Vector3(0, 300, 760)
	_slab(base, Vector3(60, 1, 60))
	_slab(base + Vector3(-12, 20, -8), Vector3(16, 40, 1))
	_slab(base + Vector3(12, 20, -8), Vector3(16, 40, 1), true)
	await _ticks(30)
	var plain: float = await _climb_at(base + Vector3(-12, 1.2, -4))
	var slick: float = await _climb_at(base + Vector3(12, 1.2, -4))
	_check(plain > slick + 2.5 and plain < 16.0, "you climb a wall until your arms give out (%.1f m, %.1f m on a slick one)" % [plain, slick])
	# Ground pound.
	_put(base + Vector3(0, 14, 12))
	await _ticks(14)
	Input.action_press("crouch")
	await _ticks(3)
	_check(p.velocity.y < -40.0, "crouch in the air drives you down (%.0f m/s)" % p.velocity.y)
	Input.action_press("jump")
	var top := 0.0
	for i in 90:
		await physics_frame
		top = maxf(top, p.velocity.y)
	Input.action_release("jump")
	Input.action_release("crouch")
	_check(top > 11.0 and top < 17.0, "holding jump bounces you off the landing (%.1f m/s)" % top)
	await _ticks(120)
	# The tunnel: twice round, then out.
	w.line.set_physics_process(false)
	var middle: float = (w.plan.rail.tunnels[0][0] + w.plan.rail.tunnels[0][1]) * 0.5
	var there: Transform3D = w.plan.rail_frame(middle + 17.0)
	_put(there * Vector3(0, 0.5, 0))
	await _ticks(20)
	Input.action_press("move_forward")
	var back := 0
	var out := false
	var last := p.global_position
	for i in 60 * 30:
		var local: Vector3 = p.global_position
		var s := middle - 30.0
		var best := INF
		var here := middle
		while s < middle + 40.0:
			var d := local.distance_squared_to(w.plan.rail_frame(s).origin)
			if d < best:
				best = d
				here = s
			s += 1.0
		var ahead: Vector3 = w.plan.rail_frame(here + 5.0).origin - local
		p.rotation.y = atan2(-ahead.x, -ahead.z)
		await physics_frame
		if p.global_position.distance_to(last) > 20.0: back += 1
		last = p.global_position
		if here > middle + 32.0:
			out = true
			break
	Input.action_release("move_forward")
	_check(back == 2 and out, "the tunnel puts you behind yourself twice, then lets you out (%d, %s)" % [back, out])
	print("RESULT dream_moves passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
