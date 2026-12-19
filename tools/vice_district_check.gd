extends SceneTree
# Focused Vice District checks using the arena's real movement and transit.
const MapCatalog := preload("res://map_catalog.gd")
var game: Node
var passed := 0
var failed := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _check(what: String, condition: bool) -> void:
	print("CHECK %s %s" % ["PASS" if condition else "FAIL", what])
	passed += int(condition)
	failed += int(not condition)

func _ticks(count: int) -> void:
	for tick in count:
		await physics_frame

func _walk(to: Vector3, ticks: int) -> bool:
	Input.action_press("move_forward")
	var reached := false
	for tick in ticks:
		await physics_frame
		var direction: Vector3 = to - game.player.global_position
		direction.y = 0.0
		if direction.length() < 0.38:
			reached = true
			break
		game.player.rotation.y = atan2(-direction.x, -direction.z)
	Input.action_release("move_forward")
	return reached

func _place(at: Vector3) -> void:
	game.player.velocity = Vector3.ZERO
	game.player.global_position = at + Vector3.UP

func _run() -> void:
	while game.warming:
		await process_frame
	game.arena_choice = MapCatalog.VICE_DISTRICT
	game.mp.bot_count = 0
	game.mp.vehicles_on = true
	game._build_arena()
	game.game_state = "playing"
	Engine.time_scale = 2.0
	await _ticks(25)
	var arena: Node3D = game.arena_root
	var life: Node3D = arena.get_node("ViceLife")
	var metro: Node3D = arena.get_node("Metro")
	var route: Array = arena.get_meta("vice_izakaya_route", [])
	_check("Golden Crane and all original venue nav routes build",
		route.size() == 2 and ["v0_i", "v1_i", "v2_i", "v3_i", "v4_i", "v5_i", "v6_i", "v7_i", "v20_i"].all(
			func(id): return game.arena_info.nav_nodes.has(id)))
	if route.size() == 2:
		_place(route[0])
		await _ticks(15)
		_check("player walks into Golden Crane from market lane", await _walk(route[1], 110))
		_check("player walks back into the market", await _walk(route[0], 110))
	_check("locals include asynchronous smokers and phone users",
		life.crowd.people.any(func(actor): return actor.role == "smoke" and is_instance_valid(actor.breath)) and
		life.crowd.people.any(func(actor): return actor.role == "phone" and is_instance_valid(actor.pocket_prop)))
	life.t = 10.5
	await _ticks(3)
	_check("Vice Central train stops and publishes departure time", absf(life.train.position.x) < 0.01 and "DEPARTS" in life.departures.text)
	life.t = 25.0
	await _ticks(3)
	_check("Vice Central train leaves on existing tracks", life.train.position.x > 120.0)
	life.crowd._own_clock = 2.0
	_place(Vector3(-105.0, -16.0, -8.3))
	await _ticks(15)
	var aboard := await _walk(Vector3(-105.0, -16.0, -13.0), 110)
	_check("player boards open metro at Orbit Street", aboard)
	for tick in 900:
		if metro.state(metro.clock()).station == 1:
			break
		await physics_frame
	_check("metro carries player to Harbour Gate", game.player.global_position.x > 91.0 and game.player.global_position.y > -16.7)
	await _ticks(35)
	_check("player exits open metro at Harbour Gate", await _walk(Vector3(95.0, -16.0, -8.25), 110))
	await _vehicle_routes()
	print("RESULT vice_district_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _vehicle_routes() -> void:
	var vehicles: Array = game.riding.manager.all()
	var cars := vehicles.filter(func(vehicle): return vehicle.kind == "car")
	var car = cars[0]
	var bike = vehicles.filter(func(vehicle): return vehicle.kind == "bike")[0]
	for direction in [-1.0, 1.0]:
		car = cars[0 if direction < 0 else 1]
		car.global_position = Vector3(-180, 0.9, -direction * 55)
		car.velocity = Vector3.ZERO
		car.rotation = Vector3(0, 0 if direction < 0 else PI, 0)
		game.riding.manager.occupy(car.vid, 0, game.mp.me())
		game.riding._board(car, 0)
		Input.action_press("move_forward")
		await _ticks(75)
		Input.action_release("move_forward")
		var travelled: float = direction * car.global_position.z + 55
		_check("boulevard car travel towards %s (%.1f m, x %.1f)" % [
			"north" if direction < 0 else "south", travelled, car.global_position.x],
			travelled > 20.0 and absf(car.global_position.x + 180) < 7.0)
		Input.action_press("jump")
		Input.action_press("move_right")
		await _ticks(6)
		_check("boulevard handbrake enters drift", car.drifting)
		Input.action_release("move_right")
		Input.action_release("jump")
		game.riding.leave_now()
	for vehicle in [car, bike]:
		vehicle.global_position = Vector3(100, 1.1, 0) if vehicle == car else Vector3(-180, 0.8, 30)
		vehicle.rotation = Vector3(0, -PI * 0.5, 0)
		vehicle.velocity = Vector3.ZERO
		game.riding.manager.occupy(vehicle.vid, 0, game.mp.me())
		game.riding._board(vehicle, 0)
		await _ticks(12)
		Input.action_press("alt_fire")
		await _ticks(52)
		_check("%s climbs above the strip with flight controls (%.1f m, lift %.1f s, seated %s)" % [
			vehicle.kind, vehicle.global_position.y, vehicle.fly_meter, str(game.riding.ride == vehicle)],
			vehicle.flying and vehicle.global_position.y > 3.0)
		Input.action_release("alt_fire")
		game.riding.leave_now()
