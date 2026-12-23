extends SceneTree
# Natural input across Lowline's built-up routes: every roof bridge, a street door into a block and on
# into one of its rooms, the viaduct's street stair, and a car driven up one ramp and down the other.
# Each leg puts the player at its start; from there the real controller does the walking.
#   godot --headless --path . --script res://tools/lowline_walk_check.gd
const Works := preload("res://lowline_works.gd")

class Driver extends Node:
	var target = null
	func _ready() -> void:
		process_physics_priority = -10
	func _physics_process(delta: float) -> void:
		if target != null and is_instance_valid(target) and target.alive:
			target.drive(delta, Vector2(0, -1), false, false, false, 1.0)

var game: Node
var passed := 0
var failed := 0

func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok:
		passed += 1
	else:
		failed += 1

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

# Walk through each point in turn, holding forward. True if every one was reached.
func _walk(points: Array, seconds: float = 20.0) -> bool:
	game.player.global_position = points[0]
	game.player.velocity = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	for i in 20:
		await physics_frame
	for k in range(1, points.size()):
		var goal: Vector3 = points[k]
		var ticks := 0
		Input.action_press("move_forward")
		while ticks < int(seconds * 60.0):
			var to: Vector3 = goal - game.player.global_position
			if Vector2(to.x, to.z).length() < 1.0 and absf(to.y) < 1.6:
				break
			game.player.rotation.y = atan2(-to.x, -to.z)
			ticks += 1
			await physics_frame
		Input.action_release("move_forward")
		if ticks >= int(seconds * 60.0):
			print("  stopped at ", game.player.global_position, " short of ", goal)
			return false
	return true

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	game.arena_choice = MapCatalog.LOWLINE
	game.mp.bot_count = 0
	game._build_arena()
	game._start_match()
	game.game_state = "playing"
	for i in 5:
		await physics_frame

	for b: Array in Works.BRIDGES:
		var mid := Vector2((b[0] + b[1]) * 0.5, (b[2] + b[3]) * 0.5)
		var along_x: bool = b[3] - b[2] < 3.5
		var a := Vector3(b[0] - 1.0, 14.2, mid.y) if along_x else Vector3(mid.x, 14.2, b[2] - 1.0)
		var z := Vector3(b[1] + 1.0, 14.2, mid.y) if along_x else Vector3(mid.x, 14.2, b[3] + 1.0)
		_check(await _walk([a, z]), "walks the roof bridge %s to %s" % [a, z])
		_check(await _walk([z, a]), "and back")

	# The west block with a corridor: in at the south door, up the corridor, into the lowest west room.
	var block := [-138.0, -100.0, -30.0, 10.0]
	var cx: float = (block[0] + block[1]) * 0.5
	var depth: float = (block[3] - block[2] - 1.2) / 4.0
	var mid_z: float = block[3] - 0.6 - depth * 0.5
	_check(await _walk([Vector3(cx, 0.2, 12.5), Vector3(cx, 0.2, mid_z), Vector3(cx - 6.0, 0.2, mid_z)]),
		"walks in from the street, up the corridor and into a room")
	_check(await _walk([Vector3(cx - 6.0, 0.2, mid_z), Vector3(cx, 0.2, mid_z), Vector3(cx, 0.2, mid_z - depth), Vector3(cx + 6.0, 0.2, mid_z - depth)]),
		"and across the corridor into the next room up")

	_check(await _walk([Vector3(18, 0.2, -67), Vector3(46, 10.2, -67), Vector3(46, 10.2, -60)]), "climbs the viaduct stair onto the deck")
	_check(await _walk([Vector3(-4, 10.2, -60), Vector3(-4, 10.2, -65), Vector3(-4, 14.2, -78)]), "goes on from the deck to the north roof")

	var manager = game.arena_root.find_child("Vehicles", true, false)
	if manager == null:
		manager = game.find_child("Vehicles", true, false)
	_check(manager != null and not manager.vehicles.is_empty(), "the district has vehicles")
	if manager != null and not manager.vehicles.is_empty():
		var car = manager.vehicles[0]
		for v in manager.vehicles:
			if v.kind == "car":
				car = v
				break
		game.player.global_position = Vector3(0, 0.2, 100)
		car.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-154, 1.0, Works.DECK_Z))
		car.velocity = Vector3.ZERO
		var driver := Driver.new()
		root.add_child(driver)
		driver.target = car
		var top := 0.0
		var ticks := 0
		while ticks < 1200 and car.global_position.x < 152.0:
			top = maxf(top, car.global_position.y)
			ticks += 1
			await physics_frame
		driver.target = null
		_check(top > Works.DECK_Y, "a car climbs the west ramp onto the viaduct (reached %.1f m)" % top)
		_check(car.global_position.x > 150.0 and car.global_position.y < 3.0 and car.alive,
			"and comes down the east ramp in one piece (%s after %.1f s)" % [car.global_position, ticks / 60.0])

	print("RESULT lowline_walk passed=", passed, " failed=", failed)
	quit(1 if failed else 0)
