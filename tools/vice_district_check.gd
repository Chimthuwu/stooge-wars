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
	game.mp.configure(false, 0, 0, false)
	game.mp.vehicles_on = true
	game._build_arena()
	game._start_match()
	while game.warming:
		await process_frame
	game.game_state = "playing"
	Engine.time_scale = 2.0
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 0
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
	var dancers: Array = life.crowd.people.filter(func(actor): return actor.role == "dance" and actor.has_meta("nightlife"))
	_check("dance floor population (%d)" % dancers.size(), dancers.size() >= 60)
	_check("locals include asynchronous smokers and phone users",
		life.crowd.people.any(func(actor): return actor.role == "smoke" and is_instance_valid(actor.breath)) and
		life.crowd.people.any(func(actor): return actor.role == "phone" and is_instance_valid(actor.pocket_prop)))
	for index in 8:
		var nodes: Dictionary = game.arena_info.nav_nodes
		_place(nodes["v%d_f" % index])
		await _ticks(15)
		_check("walk through both doors of venue %d" % index, await _route([nodes["v%d_i" % index], nodes["v%d_b" % index]]))
	var bars: Array = arena.get_meta("vice_midnight_bars", [])
	_check("late bars feed the covered market (%d built)" % bars.size(), bars.has(Vector2(-81,68)))
	_check("market and Afterlife both have late bars", bars.any(func(p): return p.x>115 and p.y>12) and bars.any(func(p): return p.x< -40 and p.y>40))
	var rows: int = arena.get_meta("vice_shopping_rows", 0)
	_check("commercial rows occupy reserved lots (%d built)" % rows, rows >= 12)
	_check("both banks of Ruby Row", arena.get_meta("vice_cabaret_count", 0) == 8)
	_place(Vector3(27, 0, -16))
	await _ticks(15)
	var nearby := dancers.filter(func(actor): return actor.visible and actor.home.distance_to(Vector3(27, 0, -16)) < 20)
	var arms := nearby.map(func(actor): return actor.parts.l_shoulder.rotation)
	await _ticks(9)
	var moving := 0
	for i in nearby.size():
		if not arms[i].is_equal_approx(nearby[i].parts.l_shoulder.rotation):
			moving += 1
	_check("visible Ruby Row dancers move (%d active)" % moving, moving >= 8)
	_check("walk Ruby Row into Club Vice", await _route([Vector3(27, 0, -48), Vector3(30, 0, -51), Vector3(30, 0, -58)]))
	for entry in [[60, -161, "Neon Kitten"], [30, -53, "Club Vice"]]:
		var door := Vector3(entry[0], 0, entry[1])
		_place(door + Vector3.BACK * 5)
		await _ticks(15)
		_check("walk through %s entrance and back" % entry[2],
			await _route([door + Vector3.FORWARD * 5, door + Vector3.BACK * 5]))
	_place(Vector3(116, 0, -18))
	await _ticks(15)
	_check("walk past the repair counters", await _route([Vector3(148, 0, -21)]))
	_place(Vector3(-93, 0, -179))
	await _ticks(15)
	_check("walk up Vice Central west stairs", await _route([Vector3(-58, 8, -179)]))
	life.t = 10.5
	await _ticks(3)
	_check("Vice Central train stops and publishes departure time", absf(life.train.position.x) < 0.01 and "DEPARTS" in life.departures.text)
	life.t = 12.0
	await _ticks(3)
	_check("express doors slide open at the stop", life.leaves.size() == 20 and life.leaves.all(
		func(leaf): return absf(leaf.position.x - leaf.get_meta("closed")) > 0.6))
	life.t = 19.8
	await _ticks(3)
	_check("express doors close before departure", life.leaves.all(
		func(leaf): return is_equal_approx(leaf.position.x, leaf.get_meta("closed"))))
	life.t = 25.0
	await _ticks(3)
	_check("Vice Central train leaves on existing tracks", life.train.position.x > 120.0)
	await _casino_crossing()
	await _exploration(arena)
	await _metro_loop(metro)
	await _bypass()
	await _vehicle_routes()
	print("RESULT vice_district_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _route(points: Array) -> bool:
	for point: Vector3 in points:
		var reached := await _walk(point, 420)
		if not reached or absf(game.player.global_position.y - point.y) > 0.65:
			print("ROUTE expected ", point, " reached ", game.player.global_position.snappedf(0.01))
			return false
		for tick in 25:
			var planar: Vector3 = game.player.velocity
			planar.y = 0.0
			if planar.length_squared() < 0.25:
				break
			await physics_frame
	return true

func _exploration(arena: Node3D) -> void:
	var market: Array = arena.get_meta("vice_market_walk", [])
	_check("Lantern Row has two street thresholds and a central lane", market.size() == 3)
	if market.size() == 3:
		_place(game.arena_info.nav_nodes.mh_w)
		await _ticks(15)
		_check("walk from Orbit Street through the entire Lantern Row lane", await _route([market[0], market[1], market[2]]))
	var side: Array = arena.get_meta("vice_market_side_walk", [])
	_check("Lantern Row side entrance has a street connection", side.size() == 2)
	if side.size() == 2:
		_place(side[0])
		await _ticks(15)
		_check("walk into Lantern Row through the side passage", await _route([side[1]]))
		_check("walk back out through the side passage", await _route([side[0]]))
	var bar: Array = arena.get_meta("vice_listening_route", [])
	_check("404 Listening Bar has two thresholds and a through aisle", bar.size() == 3)
	if bar.size() == 3:
		_place(bar[0])
		await _ticks(15)
		_check("walk into 404 from Lantern Row and out the service door", await _route([bar[1], bar[2]]))
		_check("walk back through 404 to Lantern Row", await _route([bar[1], bar[0]]))
	var nodes: Dictionary = game.arena_info.nav_nodes
	_place(nodes.cable_foot)
	await _ticks(20)
	_check("walk up Cable Steps and onto the central skywalk",
		await _route([nodes.cable_landing, nodes.cable_turn, nodes.cable_skywalk]))
	_check("walk back down Cable Steps to street level",
		await _route([nodes.cable_turn, nodes.cable_landing, nodes.cable_foot]))
	_place(nodes.roof_service_w)
	await _ticks(20)
	_check("walk across the Afterlife service deck between the stair gates",
		await _route([nodes.roof_service_s, nodes.roof_service_e, nodes.roof_service_n, nodes.roof_service_out]))
	for chamber in [["Orbit Return", nodes.sw_1_1], ["Harbour Pump", nodes.sw_2_2]]:
		var at: Vector3 = chamber[1]
		_place(at - Vector3(12, 0, 0))
		await _ticks(14)
		_check("walk through the %s sewer junction and turn into its service route" % chamber[0],
			await _route([at, at + Vector3(0, 0, 12)]))

func _wait_for_open(metro: Node3D, station: int) -> bool:
	for tick in 1600:
		var now: Dictionary = metro.state(metro.clock())
		if now.station == station and now.open >= 0.99 and now.waited <= 6.0:
			return true
		await physics_frame
	return false

func _metro_loop(metro: Node3D) -> void:
	var nodes: Dictionary = game.arena_info.nav_nodes
	_place(nodes.mh_w)
	await _ticks(20)
	_check("walk from Orbit Street down both flights to the platform", await _route([
		nodes.mf_w, nodes.mc_w, nodes.mt_w, nodes.mb_w, nodes.mp_w, Vector3(-105.0, -16.0, -8.3)]))
	for leg in 4:
		var from := leg % 2
		var to := 1 - from
		var origin: String = "Orbit Street" if from == 0 else "Harbour Gate"
		var destination: String = "Harbour Gate" if from == 0 else "Orbit Street"
		var door_x: float = metro.stops[from] - 5.0
		var berth: float = metro.stops[to] - 5.0
		var ready := await _wait_for_open(metro, from)
		_check("%s boarding window opens on leg %d" % [origin, leg + 1], ready)
		if not ready:
			return
		_check("player boards at %s on leg %d" % [origin, leg + 1], await _route([Vector3(door_x, -16.0, -13.0)]))
		# Let the normal movement controller finish braking after crossing the threshold.
		await _ticks(15)
		var aboard_x: float = game.player.global_position.x - metro.carriage.position.x
		var secured := true
		var rode := false
		var on_board := {}
		var kept_riders := true
		for tick in 950:
			var now: Dictionary = metro.state(metro.clock())
			var car_x: float = metro.carriage.position.x
			if car_x > metro.stops[0] + 0.1 and car_x < metro.stops[1] - 0.1:
				rode = true
				for actor in metro.crowd.people:
					if actor.role != "commute":
						continue
					var local: Vector3 = actor.global_position - metro.carriage.global_position
					if absf(local.x)<10 and absf(local.z)<2.9:
						on_board[actor.number] = true
					if on_board.has(actor.number):
						kept_riders = kept_riders and actor.visible and absf(local.x-(actor.b.x-metro.stops[int(actor.offset)]))<0.9 and absf(local.z)<2.9
				secured = secured and metro.doors.all(func(door): return is_equal_approx(door.shape.position.x, door.x))
			if now.station == to and now.open >= 0.99:
				break
			await physics_frame
		_check("riders visible throughout leg %d (%d passengers)" % [leg+1,on_board.size()], kept_riders and on_board.size()>=6)
		var expected: float = metro.stops[to] + aboard_x
		_check("doors stay shut in motion and shuttle carries player to %s on leg %d (x %.2f / %.2f)" % [
			destination, leg + 1, game.player.global_position.x, expected],
			rode and secured and absf(game.player.global_position.x - expected) < 0.8 and game.player.global_position.y > -16.65)
		_check("player exits onto %s platform on leg %d" % [destination, leg + 1],
			await _route([Vector3(berth, -16.0, -8.3)]))
		if leg == 0:
			_check("walk from Harbour Gate platform to its street exit", await _route([
				nodes.mp_e, Vector3(114.0, -16.0, -4.0), nodes.mt_e, nodes.mc_e, nodes.mf_e, nodes.mh_e]))
			_check("walk back from Harbour Gate street to the boarding line", await _route([
				nodes.mf_e, nodes.mc_e, nodes.mt_e, nodes.mb_e, nodes.mp_e, Vector3(berth, -16.0, -8.3)]))
	await _check_closing_threshold(metro)
	_check("walk from Orbit Street platform back to the casino side", await _route([
		nodes.mp_w, Vector3(-114.0, -16.0, -4.0), nodes.mt_w, nodes.mc_w, nodes.mf_w, nodes.mh_w]))

func _check_closing_threshold(metro: Node3D) -> void:
	if not await _wait_for_open(metro, 0):
		_check("Orbit Street doors reopen for the threshold check", false)
		return
	for tick in 330:
		var now: Dictionary = metro.state(metro.clock())
		if now.station == 0 and now.waited >= 8.5:
			break
		await physics_frame
	var plane: float = metro.carriage.global_position.z + metro.WIDTH * 0.5
	game.player.global_position = Vector3(-105, -15.98, plane + 0.15)
	game.player.velocity = Vector3.ZERO
	await _ticks(60)
	_check("closing leaves move a rider on the seam to the platform", game.player.global_position.z > plane + 0.45
		and game.player.global_position.y > -16.5 and absf(game.player.global_position.x + 105.0) < 0.7)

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


func _casino_crossing() -> void:
	var nodes: Dictionary = game.arena_info.nav_nodes
	_place(Vector3(-113, 0, -23))
	await _ticks(20)
	var lower := await _route([nodes.cr_w_land])
	# Brake on the narrow switchback. Full-speed coasting takes 2.4 m.
	Input.action_press("crouch")
	var turn := await _route([Vector3(-113, 8, -57), Vector3(-109, 8, -57)])
	Input.action_release("crouch")
	var upper := await _route([nodes.cr_w_roof])
	_check("walk both west flights onto the casino roof", lower and turn and upper)
	_check("reach the sniper perch and cross under Orbit Suites", await _route([
		Vector3(-102, 16, -30), nodes.cr_perch, Vector3(-27, 16, -66), nodes.cr_e_roof]))

func _bypass() -> void:
	var car = game.riding.manager.all().filter(func(v): return v.kind == "car")[0]
	car.global_position = Vector3(-154, 0.85, 85)
	car.velocity = Vector3.ZERO
	car.rotation = Vector3(0, -PI * 0.5, 0)
	game.riding.manager.occupy(car.vid, 0, game.mp.me())
	game.riding._board(car, 0)
	Input.action_press("move_forward")
	var bottom := 0.0
	for tick in 540:
		await physics_frame
		bottom = minf(bottom, car.global_position.y)
		if car.global_position.x >= 152:
			break
	Input.action_release("move_forward")
	_check("drive through the bypass and up the far ramp (%s)" % car.global_position.snappedf(0.1),
		bottom < -5 and car.global_position.x >= 152 and car.global_position.y > -0.5 and game.riding.ride == car)
	game.riding.leave_now()
