extends SceneTree
# The city under the city (dream/undercity.gd): nothing in it can meet, it carries whoever is on it through a
# whole turn of the clocks, and there is a way up the middle on foot. PART=0..5 one town, or all.
#   godot --headless --fixed-fps 60 --path . --script res://tools/dream_undercity_check.gd
const Under := preload("res://dream/undercity.gd")
const Weave := preload("res://dream/weave.gd")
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
	# On paper: two blocks of a column are never within a house of each other, and 7200 s joins up.
	var least := 99.0
	for ring in 3:
		for column in 6:
			for i in 4 * int(Under.CYCLE) * 10:
				least = minf(least, Under.pose(ring, column, 0, i * 0.1)[1] - Under.pose(ring, column, 1, i * 0.1)[1])
	_check(least > 7.9, "a block over a block keeps %.1f m" % least)
	var a := Under.pose(1, 2, 0, 0.0)
	var b := Under.pose(1, 2, 0, 7199.999)
	_check(absf(a[1] - b[1]) < 0.01 and absf(angle_difference(a[0], b[0])) < 0.01, "the clock's own midnight does not show")
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	while game.game_state != "playing" or game.warming: await process_frame
	w = game.sky_world
	Weave.held = 480.0
	w.foes.tick = 1e9        # the blocks, not who shoves you off them
	p = game.player
	var part := OS.get_environment("PART")
	for i in w.weave.town.towns.size():
		if part != "" and int(part) != i: continue
		await _town(w.weave.town.towns[i], i)
	print("RESULT dream_undercity passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
func _put(at: Vector3) -> void:
	w.gates.forget()
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100
	await physics_frame
func _town(town: Dictionary, index: int) -> void:
	# Up the middle, walking.
	await _put(town.frame * Vector3(0, Weave.CRYPT + 0.3, 5.0))
	var k := 0.0
	for i in 1500:
		game.health = 100
		var here: Vector3 = town.back * p.global_position
		var along := atan2(here.x, here.z) + 0.35
		var goal: Vector3 = town.frame * Vector3(sin(along) * 4.6, here.y, cos(along) * 4.6)
		var d := goal - p.global_position
		p.rotation.y = atan2(-d.x, -d.z)
		Input.action_press("move_forward")
		await physics_frame
		k = here.y
		if k > Weave.HALL - 0.3: break
	Input.action_release("move_forward")
	_check(k > Weave.HALL - 0.3, "town %d: the ramp takes you from the crypt to the top storey (%.1f)" % [index, k])
	# Stand on a block and let the clocks turn.
	var kept := 0
	var tried := 0
	for pick in [[0, 1, 0], [1, 3, 1], [2, 0, 0], [2, 4, 1]]:
		var block: Dictionary = town.blocks.filter(func(q): return [q.ring, q.column, q.which] == pick)[0]
		Weave.held = Under.CYCLE * (20 + tried) + Under.STILL - 1.0
		await physics_frame
		await physics_frame
		var ring: Array = Under.RINGS[pick[0]]
		var spot := Vector3(0, 0.15, ring[0] + 1.6)
		await _put(block.body.global_transform * spot)
		for i in 20: await physics_frame
		var from: Vector3 = block.body.global_transform.affine_inverse() * p.global_position
		var turned: float = block.body.rotation.y
		var fell := 0
		for i in int(Under.TURN + 1.5) * 60:
			game.health = 100
			await physics_frame
			if not p.is_on_floor(): fell += 1
		var to: Vector3 = block.body.global_transform.affine_inverse() * p.global_position
		tried += 1
		if to.distance_to(from) < 2.5 and absf(angle_difference(turned, block.body.rotation.y)) > 0.5: kept += 1
		else: print("INFO town %d block %s: you slid %s, in the air %d ticks" % [index, pick, to - from, fell])
	_check(kept == tried, "town %d: %d of %d blocks carry you through a turn" % [index, kept, tried])
