extends SceneTree
# Natural input across Kickflip District: the player walks every bowl, deck, stair, roof and shop with
# the real controller, then a car is driven down the through routes. Each leg puts the body at its
# start; from there the controls do the work.
#   godot --headless --path . --script res://tools/kickflip_walk_check.gd

class Driver extends Node:
	var target = null
	var goal := Vector3.ZERO
	func _ready() -> void:
		process_physics_priority = -10
	func _physics_process(delta: float) -> void:
		if target == null or not is_instance_valid(target) or not target.alive:
			return
		var to: Vector3 = goal - target.global_position
		var basis: Basis = target.global_transform.basis.orthonormalized()
		var angle := atan2(to.dot(basis.x), to.dot(-basis.z))
		var throttle := 1.0 if absf(angle) < 0.5 and target.velocity.length() < 24.0 else (0.35 if target.velocity.length() < 12.0 else 0.0)
		target.drive(delta, Vector2(clampf(angle * 1.8, -1.0, 1.0), -throttle), false, false, false, 1.0)

var game: Node
var car = null
var driver: Driver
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

func _walk(what: String, points: Array, seconds: float = 25.0) -> void:
	if OS.get_environment("LEG") != "" and not what.contains(OS.get_environment("LEG")):
		return
	var hurt := 100
	game.player.global_position = points[0]
	game.player.velocity = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	game.health = 100
	for i in 20:
		await physics_frame
	for k in range(1, points.size()):
		var goal: Vector3 = points[k]
		var ticks := 0
		var before: Vector3 = game.player.global_position
		Input.action_press("move_forward")
		while ticks < int(seconds * 60.0):
			var to: Vector3 = goal - game.player.global_position
			if Vector2(to.x, to.z).length() < 1.2 and absf(to.y) < 1.7:
				break
			game.player.rotation.y = atan2(-to.x, -to.z)
			ticks += 1
			await physics_frame
			if game.health < hurt:
				hurt = game.health
				print("  hurt to ", hurt, " at ", game.player.global_position.snappedf(0.1))
			if game.player.global_position.distance_to(before) > 4.0:
				print("  jumped from ", before.snappedf(0.1), " to ", game.player.global_position.snappedf(0.1), " health ", game.health, " state ", game.game_state)
			before = game.player.global_position
		Input.action_release("move_forward")
		for i in 8:
			await physics_frame
		if ticks >= int(seconds * 60.0):
			_check(false, "%s: stopped at %s short of %s" % [what, game.player.global_position.snappedf(0.1), goal])
			for h in [0.2, 0.9, 1.6]:
				var from: Vector3 = game.player.global_position + Vector3.UP * h
				var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3(goal.x - from.x, 0, goal.z - from.z).normalized() * 3.0)
				ray.exclude = [game.player.get_rid()]
				var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty():
					print("  at ", h, " up: ", hit.collider.name, " (", hit.collider.get_class(), ") at ", hit.position.snappedf(0.1), " parent ", hit.collider.get_parent().name)
			return
	_check(true, what)

# Drive through the points after the first. `near` is how close counts as reached.
func _drive(what: String, points: Array, near := 6.0) -> void:
	game.player.global_position = Vector3(0, 0.2, -130)
	var way: Vector3 = points[1] - points[0]
	car.alive = true
	car.health = car.spec.get("health", car.health)
	car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), points[0] + Vector3.UP)
	car.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
	driver.target = car
	var reached := true
	for k in range(1, points.size()):
		driver.goal = points[k]
		var ticks := 0
		if absf(points[k].y - car.global_position.y) > 8.0:
			near = 16.0
		while ticks < 1800:
			var to: Vector3 = points[k] - car.global_position
			if Vector2(to.x, to.z).length() < near:
				break
			ticks += 1
			await physics_frame
		# A jump is only over once the car is down.
		var falling := 0
		while car.global_position.y > points[k].y + 3.0 and falling < 360 and points[k].y < 1.0:
			falling += 1
			await physics_frame
		if ticks >= 1800 or not car.alive or absf(car.global_position.y - points[k].y) > 3.5:
			_check(false, "%s: at %s short of %s (alive %s)" % [what, car.global_position.snappedf(0.1), points[k], car.alive])
			reached = false
			break
	driver.target = null
	if reached:
		_check(true, what)

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	game.arena_choice = MapCatalog.KICKFLIP_DISTRICT
	game.mp.bot_count = 0
	game._build_arena()
	game._start_match()
	game.game_state = "playing"
	# No bots: they shoot the walker off the route.
	game.mp.configure(false, 0, 1)
	# Ambient traffic is held too: this is a check of the ground and the walls, not of who is in the way.
	var traffic = game.arena_info.get("traffic")
	if traffic != null:
		for d: Dictionary in traffic.drivers:
			# Every road the drivers may take is the ring road, clear of the interiors.
			for key: String in traffic.roads:
				var at: Vector3 = traffic.roads[key]
				if absf(at.x) <= 149.0 and absf(at.z) <= 115.0:
					_check(false, "ambient traffic is kept to the ring road (%s)" % at)
			traffic.abandon(d.id)
			d.vehicle.global_position = Vector3(-188.0 + 6.0 * traffic.drivers.find(d), 1.0, -150.0)
			d.vehicle.velocity = Vector3.ZERO
	_check(traffic != null and traffic.drivers.size() == 2 and not traffic.roads.is_empty(), "two ambient drivers, with a road to follow")
	for i in 5:
		await physics_frame
	var park: GDScript = load("res://vault/kickflip_places.gd")

	# Bowls: down to the floor and out the far side, both ways across.
	for b: Array in park.BOWLS:
		var mid := Vector3(b[0], -b[5] + 0.2, b[1])
		var reach_x: float = b[2] + 7.0
		var reach_z: float = b[3] + 7.0
		await _walk("bowl at %d,%d west to east" % [b[0], b[1]], [Vector3(b[0] - reach_x, 0.2, b[1]), mid, Vector3(b[0] + reach_x, 0.2, b[1])])
		await _walk("bowl at %d,%d south to north" % [b[0], b[1]], [Vector3(b[0], 0.2, b[1] + reach_z), mid, Vector3(b[0], 0.2, b[1] - reach_z)])
	await _walk("over the park pyramid", [Vector3(-55, 0.2, -82), Vector3(-45, 1.8, -82), Vector3(-35, 0.2, -82)])
	for side in [-1.0, 1.0]:
		var x: float = -45.0 + side * (6.0 + 2.6 / (1.0 - cos(PI / 4)) * sin(PI / 4) + 1.6)
		await _walk("half pipe deck stairs, side %d" % side, [Vector3(x, 0.2, -30), Vector3(x, 2.8, -40), Vector3(x, 2.8, -50)])
	await _walk("park stair set", [Vector3(-78.4, 0.2, -84), Vector3(-78.4, 1.4, -93)])

	# Plaza and hall.
	await _walk("terrace stairs", [Vector3(55, 0.2, 65), Vector3(55, 2.2, 79)])
	await _walk("west bank up and east bank down", [Vector3(32, 0.2, 86), Vector3(46, 2.2, 86), Vector3(65, 2.2, 83), Vector3(80, 0.2, 83)])
	await _walk("plaza through the hall to the ring road", [Vector3(32, 0.2, 63), Vector3(111, 0.2, 63), Vector3(144, 0.2, 63)])
	await _walk("onto the stage", [Vector3(92, 0.2, 58), Vector3(92, 0.2, 50), Vector3(94.3, 1.4, 45), Vector3(94.3, 1.4, 41.5), Vector3(104, 1.4, 41.5)])
	await _walk("hall roof stairs to the roof", [Vector3(91, 0.2, 101.6), Vector3(116, 10.7, 101.6), Vector3(118, 10.7, 96), Vector3(111, 10.7, 70)])

	# The commuter line's stations: the pavement, the long flight, the landing and the platform, then back down.
	for x: float in [-140.0, 0.0]:
		var top := x - 6.0
		var foot := x + 46.0
		await _walk("station stairs up to the viaduct platform (%d)" % x, [Vector3(foot + 2.0, 0.2, 128), Vector3(foot, 0.2, 141.2), Vector3(x + 14.0, 14.2, 141.2), Vector3(top + 1.0, 23.2, 141.2), Vector3(top - 2.0, 23.2, 140.4), Vector3(top - 1.5, 23.2, 136.7), Vector3(x + 40.0, 23.2, 136.7)])
		await _walk("station stairs back down (%d)" % x, [Vector3(x + 30.0, 23.2, 136.7), Vector3(top - 1.5, 23.2, 136.7), Vector3(top - 2.0, 23.2, 141.0), Vector3(x + 14.0, 14.2, 141.2), Vector3(foot, 0.2, 141.2), Vector3(foot + 2.0, 0.2, 124)])

	# The warehouse.
	await _walk("through the warehouse, over the pyramid", [Vector3(-24, 0.2, 63), Vector3(-80, 1.9, 63), Vector3(-142, 0.2, 63)])
	await _walk("mezzanine stairs", [Vector3(-89, 0.2, 34), Vector3(-71, 6.2, 34), Vector3(-44, 6.2, 34)])

	# The strip: every shop's door, every roof stair, the roof line end to end, the garage walkway.
	for side in [-1.0, 1.0]:
		for block in [[-100.0, -74.0], [-58.0, -28.0], [28.0, 56.0], [70.0, 100.0]]:
			var half: float = (block[0] + block[1]) * 0.5
			for part in [[block[0], half], [half, block[1]]]:
				var mid: float = (part[0] + part[1]) * 0.5
				await _walk("into the shop at %d,%d" % [side * 17, mid], [Vector3(side * 8.6, 0.2, mid), Vector3(side * 12.4, 0.2, mid), Vector3(side * 14.4, 0.2, mid)], 10.0)
		for dir in [-1.0, 1.0]:
			await _walk("roof stair %d,%d" % [side, dir], [Vector3(side * 25.6, 0.2, dir * 27), Vector3(side * 25.6, 5.2, dir * 43.5), Vector3(side * 14, 5.2, dir * 43.5)])
		await _walk("the whole roof line, side %d" % side, [Vector3(side * 14, 5.2, -92), Vector3(side * 14, 5.2, 92)], 40.0)
	await _walk("garage first floor over the walkway to the roofs", [Vector3(40, 5.2, -67), Vector3(14, 5.2, -67)])
	await _walk("up the garage's three ramps on foot", [Vector3(56, 0.2, -39), Vector3(81, 5.2, -39), Vector3(88, 5.2, -66), Vector3(88, 5.2, -93), Vector3(81, 5.2, -93), Vector3(59, 10.2, -93), Vector3(50, 10.2, -66), Vector3(50, 10.2, -39), Vector3(59, 10.2, -39), Vector3(81, 15.2, -39), Vector3(88, 15.2, -66)])

	# The canal: down and up the banks, and along the bed.
	for x in [-30.0, -20.0, 30.0, 110.0]:
		await _walk("down the canal bank and up the other at x %d" % x, [Vector3(x, 0.2, -24), Vector3(x, -5.8, 0), Vector3(x, 0.2, 24)])
	await _walk("along the canal from end to end", [Vector3(-146, 0.2, 0), Vector3(-116, -5.8, 0), Vector3(0, -5.8, 0), Vector3(116, -5.8, 0), Vector3(146, 0.2, 0)], 30.0)
	for bx in [-66.0, 58.0]:
		await _walk("footbridge at x %d" % bx, [Vector3(bx, 0.2, -24), Vector3(bx, 0.2, 24)])

	if OS.get_environment("LEG") != "":
		quit()
		return
	var manager = game.arena_root.find_child("Vehicles", true, false)
	if manager == null:
		manager = game.find_child("Vehicles", true, false)
	_check(manager != null and not manager.vehicles.is_empty(), "the district has vehicles")
	if manager != null and not manager.vehicles.is_empty():
		car = manager.vehicles[0]
		for v in manager.vehicles:
			if v.kind == "car":
				car = v
				break
		driver = Driver.new()
		root.add_child(driver)
		await _drive("a lap of the ring road", [Vector3(-10, 0, 116), Vector3(132, 0, 116), Vector3(150, 0, 96), Vector3(150, 0, -96), Vector3(132, 0, -116),
			Vector3(-132, 0, -116), Vector3(-150, 0, -96), Vector3(-150, 0, 96), Vector3(-132, 0, 116), Vector3(-40, 0, 116)], 12.0)
		await _drive("down the strip", [Vector3(3, 0, -108), Vector3(3, 0, -30), Vector3(3, 0, 30), Vector3(3, 0, 108)])
		await _drive("the canal from end to end", [Vector3(-152, 0, 0), Vector3(-116, -6, 0), Vector3(0, -6, 0), Vector3(116, -6, 0), Vector3(150, 0, 0)])
		await _drive("through the warehouse", [Vector3(-6, 0, 63), Vector3(-40, 0, 63), Vector3(-100, 0, 63), Vector3(-146, 0, 63)])
		await _drive("through the music hall", [Vector3(58, 0, 63), Vector3(90, 0, 63), Vector3(146, 0, 63)])
		await _drive("up the garage to the roof", [Vector3(40, 0, -39), Vector3(60, 0, -39), Vector3(82, 5, -39), Vector3(90, 5, -55), Vector3(90, 5, -82), Vector3(82, 5, -93),
			Vector3(58, 10, -93), Vector3(50, 10, -80), Vector3(50, 10, -50), Vector3(58, 10, -39), Vector3(82, 15, -39), Vector3(90, 15, -52)], 4.5)
		await _drive("off the east roof jump and land", [Vector3(78, 15, -66), Vector3(106, 15, -66), Vector3(140, 0, -66)], 10.0)
		await _drive("off the west roof jump and land", [Vector3(76, 15, -66), Vector3(46, 15, -66), Vector3(2, 0, -66)], 12.0)

	print("RESULT kickflip_walk passed=", passed, " failed=", failed)
	quit(1 if failed else 0)
