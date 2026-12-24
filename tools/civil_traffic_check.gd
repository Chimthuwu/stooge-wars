extends SceneTree
# MAP=16 looks at Redline City and MAP=17 at Midnight Interchange instead of Neon Shores.
# Civilian traffic on Neon Shores with the real game: the cars drive, keep to tar, keep apart, are not
# vehicles anyone can take, stop for somebody standing in the lane and get going again, follow the
# host's word in a room, and are gone in a race and an apocalypse. Says nothing about how it looks.
const MapCatalog := preload("res://map_catalog.gd")
const CivilTraffic := preload("res://civil_traffic.gd")
var game
var passed := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	print(("CHECK PASS " if ok else "CHECK FAIL ") + what)
	if ok: passed += 1
	else: failed += 1

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	call_deferred("_run")

# Neon Shores' tar, as built.
const Plan := preload("res://vault/redline_plan.gd")
const Midnight := preload("res://vault/midnight_plan.gd")
var map := int(OS.get_environment("MAP")) if OS.get_environment("MAP") != "" else 13
var redline := map == 16
var midnight := map == 17
var stand: Vector3 = {16: Vector3(15, 3.2, 100), 17: Vector3(150, 0.3, 60)}.get(map, Vector3(-240, 0.3, 122))
var plan_index := {}

func on_tar(at: Vector3) -> bool:
	if midnight:
		if plan_index.is_empty():
			plan_index = Midnight.Line.index(Midnight.roads())
		return Midnight.Line.clearance(plan_index, at.x, at.z) < -0.5
	if redline:
		if plan_index.is_empty():
			plan_index = Plan.index(Plan.roads())
		return Plan.clearance(plan_index, at.x, at.z) < -0.5
	var x := absf(at.x)
	var z := absf(at.z)
	if absf(x - 230.0) < 12.0 and z < 116.0 or absf(z - 104.0) < 12.0 and x < 242.0:
		return true
	if absf(at.z) < 9.0 and x < 230.0 or absf(x - 268.0) < 6.5 and at.z < 111.0 or absf(at.z + 198.0) < 6.5:
		return true
	if x > 230.0 and at.z > 97.0 and at.z < 111.0:
		return true
	return (absf(x - 125.0) < 6.5 or x < 8.5) and z < 104.0

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	game.arena_choice = map
	game.mp.vehicles_on = true
	game.mp.configure(false, 0, 0, false)
	game._build_arena()
	game._start_match()
	for i in 30: await physics_frame
	game.health = 100000
	var traffic = game.arena_info.traffic.civil
	check(traffic != null and traffic.cars.size() >= 20, "%s has civilian traffic" % MapCatalog.NAMES[map])
	if traffic == null:
		return _done()
	check(game.arena_info.traffic.drivers.is_empty(), "and no driver has taken a player's vehicle")
	var kinds := {}
	for car in traffic.cars: kinds[car.get_child(1).mesh.resource_path] = true
	check(kinds.size() >= 5, "%d different bodies" % kinds.size())
	game.player.global_position = stand
	var lane_ok := true
	for l: Dictionary in traffic.lanes:
		for p: Vector3 in l.points:
			if not on_tar(p):
				lane_ok = false
				print("  off the tar: ", p)
				break
	check(lane_ok, "every lane lies on tar")
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var blocked := 0
	for l: Dictionary in traffic.lanes:
		for i in range(0, l.points.size(), 3):
			var shape := BoxShape3D.new()
			shape.size = Vector3(2.3, 1.6, 2.3)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.collision_mask = 1
			q.transform.origin = l.points[i] + Vector3.UP * 1.15
			for hit in space.intersect_shape(q, 8):
				if hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D:
					blocked += 1
					if blocked < 8: print("  in the lane: ", l.points[i], " ", hit.collider.name)
	check(blocked == 0, "nothing solid stands in a lane")
	# A minute of driving.
	var trip := {}
	var last := {}
	var off := 0
	var touching := 0
	var still := {}
	for car in traffic.cars:
		trip[car] = 0.0
		last[car] = car.global_position
		still[car] = 0.0
	for tick in 3600:
		await physics_frame
		if tick % 15: continue
		var out: Array = traffic.cars.filter(func(c): return c.out)
		for car in out:
			var went: float = car.global_position.distance_to(last[car])
			trip[car] += went
			still[car] = 0.0 if went > 0.1 else still[car] + 0.25
			last[car] = car.global_position
			if not on_tar(car.global_position): off += 1
			for other in out:
				if other.number > car.number and other.global_position.distance_to(car.global_position) < 2.3: touching += 1
	var least := INF
	var held := 0
	for car in trip:
		if car.out:
			least = minf(least, trip[car])
			if still[car] > 20.0: held += 1
	check(off == 0, "no car left the road")
	check(touching == 0, "no two cars ran into each other (%d)" % touching)
	check(least > 100.0 and held == 0, "all of them got somewhere (least %.0f m in 60 s, %d stuck)" % [least, held])
	# Nobody can get in.
	var car = traffic.cars.filter(func(c): return c.out)[0]
	check(not game.riding.is_vehicle(car) and not game.riding.manager.vehicles.has(car), "a civilian car is not a vehicle to the game")
	var seat: Dictionary = game.riding.manager.nearest_seat(car.global_position, 4.0)
	check(seat.is_empty() or seat.get("vehicle") != car, "and offers no seat")
	check(not game._is_enemy(car), "nor is it a target")
	# Standing in front of one.
	var ahead: Vector3 = traffic.spot(car.route, car.s + 24.0)
	game.player.velocity = Vector3.ZERO
	var closest := INF
	for i in 600:
		game.player.global_position = ahead + Vector3.UP * 0.1
		await physics_frame
		var from_car: Vector3 = car.to_local(ahead)
		closest = minf(closest, maxf(absf(from_car.x) - 0.95, absf(from_car.z) - car.half))
	check(closest > 0.6, "it stops for someone in the lane or goes round them (never nearer than %.1f m)" % closest)
	game.player.global_position = stand
	var from: Vector3 = car.global_position
	for i in 480: await physics_frame
	check(car.global_position.distance_to(from) > 12.0, "and drives on when they have gone")
	# A shot frightens, and does no more.
	var before: int = traffic.cars.size()
	car.civilian_hurt(50, Vector3.ZERO)
	check(car.flee > 0.0 and traffic.cars.size() == before, "a shot only frightens the driver")
	# The host's word.
	var word: Array = traffic.cars.map(func(c): return [int(fposmod(c.s + 60.0, traffic.lanes[c.route].length) * 10.0), 80, 0])
	traffic.receive({"mid": game.mp.match_id, "tc": word}, game.mp.host_id)
	traffic._follow(0.016)
	check(absf(wrapf(car.s - float(word[car.number][0]) * 0.1, -20, 20)) < 1.0, "a guest's cars go where the host says")
	traffic.receive({"mid": game.mp.match_id, "tc": [["x"], 4, null]}, game.mp.host_id)
	check(true, "and a broken message is let go")
	# Other modes.
	game.race.active = true      # only the flag: no race is being run here
	traffic._physics_process(0.016)
	check(not traffic.cars.any(func(c): return c.visible or c.collision_layer != 0), "no civilian traffic in a race")
	game.race.active = false
	traffic._physics_process(0.016)
	check(traffic.cars.any(func(c): return c.visible), "and back after it")
	game.zombie.active = true
	check(not traffic.wanted(), "nor in an apocalypse")
	game.zombie.active = false
	_done()

func _done() -> void:
	print("RESULT civil_traffic passed=%d failed=%d" % [passed, failed])
	quit(1 if failed or passed == 0 else 0)
