extends SceneTree
# Walks Neon Shores on foot with the real controller, then drives its through routes by car.
# `LEG=text` runs only the legs whose name contains the text.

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

var game
var driver: Driver
var car = null
var passed := 0
var failed := 0

func check(ok: bool, what: String):
	print(("CHECK PASS " if ok else "CHECK FAIL ") + what)
	if ok: passed += 1
	else: failed += 1

func _initialize():
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	call_deferred("_run")

func _walk(what: String, points: Array, seconds := 25.0):
	if OS.get_environment("LEG") != "" and not what.contains(OS.get_environment("LEG")):
		return
	game.player.global_position = points[0] + Vector3.UP * 0.2
	game.player.velocity = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	game.health = 100
	for i in 20:
		await physics_frame
	for k in range(1, points.size()):
		var goal: Vector3 = points[k]
		var ticks := 0
		Input.action_press("move_forward")
		while ticks < int(seconds * 60.0):
			var to: Vector3 = goal - game.player.global_position
			if Vector2(to.x, to.z).length() < 1.2 and absf(to.y) < 1.7:
				break
			game.player.rotation.y = atan2(-to.x, -to.z)
			ticks += 1
			await physics_frame
		Input.action_release("move_forward")
		for i in 8:
			await physics_frame
		if ticks >= int(seconds * 60.0):
			check(false, "%s: stopped at %s short of %s" % [what, game.player.global_position.snappedf(0.1), goal])
			for h in [0.2, 0.9, 1.6]:
				var from: Vector3 = game.player.global_position + Vector3.UP * h
				var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3(goal.x - from.x, 0, goal.z - from.z).normalized() * 3.0)
				ray.exclude = [game.player.get_rid()]
				var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty():
					print("  at ", h, " up: ", hit.collider.name, " at ", hit.position.snappedf(0.1), " parent ", hit.collider.get_parent().name)
			return
	check(true, what)

# Drive through the points after the first. `near` is how close counts as reached.
func _drive(what: String, points: Array, near := 6.0):
	if OS.get_environment("LEG") != "" and not what.contains(OS.get_environment("LEG")):
		return
	game.player.global_position = Vector3(0, 0.2, -60)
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
		while ticks < 1800:
			var to: Vector3 = points[k] - car.global_position
			if Vector2(to.x, to.z).length() < near:
				break
			ticks += 1
			await physics_frame
		if ticks >= 1800 or not car.alive or absf(car.global_position.y - points[k].y) > 3.5:
			check(false, "%s: at %s short of %s (alive %s)" % [what, car.global_position.snappedf(0.1), points[k], car.alive])
			reached = false
			break
	driver.target = null
	if reached:
		check(true, what)

func _run():
	while game.warming or game.game_state != "title":
		await process_frame
	game.arena_choice = load("res://map_catalog.gd").NEON_SHORES
	game.mp.bot_count = 0
	game._build_arena()
	game._start_match()
	game.game_state = "playing"
	# No bots: they shoot the walker off the route.
	game.mp.configure(false, 0, 1)
	# Ambient traffic keeps to the ring road; it is held aside while the ground is checked.
	var traffic = game.arena_info.get("traffic")
	var stray := 0
	if traffic != null:
		for key: String in traffic.roads:
			var at: Vector3 = traffic.roads[key]
			if absf(at.x) < 229.0 and absf(at.z) < 103.0:
				stray += 1
		for d: Dictionary in traffic.drivers:
			traffic.abandon(d.id)
			d.vehicle.global_position = Vector3(-260.0 + 6.0 * traffic.drivers.find(d), 1.0, -180.0)
			d.vehicle.velocity = Vector3.ZERO
	check(traffic != null and traffic.drivers.size() == 2 and not traffic.roads.is_empty() and stray == 0, "two ambient drivers, kept to the ring road")
	for i in 5:
		await physics_frame

	await _walk("the hotels, lobby to lobby by the side doors", [Vector3(-125, 0, -37), Vector3(-91, 0, -37), Vector3(-36, 0, -37), Vector3(36, 0, -37), Vector3(91, 0, -37), Vector3(125, 0, -37)])
	for x in [-91.0, -36.0, 36.0, 91.0]:
		await _walk("hotel front door and lobby at %d" % x, [Vector3(x, 0, -6), Vector3(x, 0, -30), Vector3(x, 0, -66)])
	for x in [-117.5, -9.5, 9.5, 117.5]:
		await _walk("terrace stairs at %.1f" % x, [Vector3(x, 0, -10), Vector3(x, 0, -16), Vector3(x, 5, -34), Vector3(x, 5, -42)])
	await _walk("roof route: clinic catwalk to the multistorey", [Vector3(-154, 0, -20), Vector3(-154, 5, -41), Vector3(-134, 5, -42), Vector3(-91, 5, -42), Vector3(-63, 5, -42), Vector3(-36, 5, -28), Vector3(-9.5, 5, -42), Vector3(9.5, 5, -42), Vector3(36, 5, -28), Vector3(63, 5, -42), Vector3(91, 5, -42), Vector3(140, 5, -42)])
	await _walk("multistorey from street to roof", [Vector3(125, 0, -19), Vector3(159, 0, -19), Vector3(182, 5, -19), Vector3(186, 5, -50), Vector3(186, 5, -83), Vector3(181, 5, -83), Vector3(158, 10, -83), Vector3(152, 10, -60)])
	await _walk("quarantine gate to the clinic wards", [Vector3(-172, 0, 2), Vector3(-172, 0, -30), Vector3(-160, 0, -52), Vector3(-181, 0, -64), Vector3(-198, 0, -64), Vector3(-198, 0, -80)])
	await _walk("club front to back, under the balcony", [Vector3(-174, 0, 100), Vector3(-174, 0, 80), Vector3(-174, 0, 40), Vector3(-200, 0, 51), Vector3(-224, 0, 51)])
	await _walk("club VIP balcony", [Vector3(-206, 0, 87), Vector3(-206, 5, 70), Vector3(-205, 5, 30)])
	await _walk("restaurant lane end to end", [Vector3(-125, 0, 47), Vector3(-108, 0, 47), Vector3(-19, 0, 47), Vector3(0, 0, 51)])
	for i in 12:
		var x := -108.1 + (i % 6) * 17.8
		var run: Array = [Vector3(x, 0, 47), Vector3(x, 0, 34), Vector3(x, 0, 16), Vector3(x, 0, 10)] if i < 6 else [Vector3(x, 0, 55), Vector3(x, 0, 68), Vector3(x, 0, 86), Vector3(x, 0, 92)]
		await _walk("shop %d, front door to back" % i, run)
	await _walk("aquarium through the deep passage", [Vector3(0, 0, 51), Vector3(20, 0, 51), Vector3(30, 0, 52), Vector3(88, 0, 52), Vector3(90, 0, 68), Vector3(76, 0, 68), Vector3(76, 0, 84), Vector3(64, 0, 84), Vector3(64, 0, 96)])
	await _walk("aquarium exhibition hall", [Vector3(20, 0, 51), Vector3(22, 0, 37), Vector3(60, 0, 37), Vector3(88, 0, 37), Vector3(90, 0, 68)])
	await _walk("aquarium roof", [Vector3(125, 0, 86), Vector3(115.4, 0, 85), Vector3(115.4, 12.6, 50), Vector3(104, 12.6, 49), Vector3(80, 12.6, 70), Vector3(40, 12.6, 70)])
	await _walk("pool park: into the pool and out", [Vector3(125, 0, 68), Vector3(148, 0, 48), Vector3(173, -1.4, 48), Vector3(198, 0, 48), Vector3(206, 0, 68)])
	for x in [-222.0, -160.0, 14.0, 252.0]:
		await _walk("lifeguard tower at %d" % x, [Vector3(x, 0, 122), Vector3(x, 0, 131), Vector3(x, 2.9, 139.8)])
	await _walk("beach: boardwalk into the water and back", [Vector3(-200, 0, 122), Vector3(-204, -0.9, 150), Vector3(-204, -1.6, 160), Vector3(-204, 0, 128)])
	await _walk("marina docks", [Vector3(75, 0, 122), Vector3(84, 0, 142), Vector3(84, 0, 211), Vector3(149, 0, 211), Vector3(149, 0, 142), Vector3(212, 0, 142), Vector3(212, 0, 213)])
	await _walk("harbour restaurant", [Vector3(149, 0, 160), Vector3(159, 0, 159.5), Vector3(179, 0, 159.5), Vector3(179, 0, 180)])
	await _walk("harbour lookout", [Vector3(134, 0, 136), Vector3(132, 0, 136), Vector3(116, 5.2, 136), Vector3(104, 5.2, 136)])
	await _walk("ferry: pier to the deck", [Vector3(-102, 0, 122), Vector3(-102, 0, 187), Vector3(-94, 0, 187), Vector3(-72, 2, 187), Vector3(-55, 2, 195)])
	await _walk("ferry terminal", [Vector3(-102, 0, 156), Vector3(-116, 0, 156), Vector3(-126, 0, 156)])

	var manager = game.arena_root.find_child("Vehicles", true, false)
	if manager == null:
		manager = game.find_child("Vehicles", true, false)
	check(manager != null and not manager.vehicles.is_empty(), "the district has vehicles")
	if manager != null:
		for v in manager.vehicles:
			if car == null or v.kind == "car" and car.kind != "car":
				car = v
	driver = Driver.new()
	root.add_child(driver)
	await _drive("the ring road, a full lap", [Vector3(-60, 0, 104), Vector3(0, 0, 104), Vector3(218, 0, 104), Vector3(230, 0, 92), Vector3(230, 0, -92), Vector3(218, 0, -104), Vector3(-218, 0, -104), Vector3(-230, 0, -92), Vector3(-230, 0, 92), Vector3(-218, 0, 104), Vector3(-60, 0, 104)], 9.0)
	await _drive("Flamingo Way end to end", [Vector3(-222, 0, 0), Vector3(-125, 0, 0), Vector3(0, 0, 0), Vector3(125, 0, 0), Vector3(222, 0, 0)])
	for x in [-125.0, 0.0, 125.0]:
		await _drive("cross street at %d" % x, [Vector3(x, 0, -96), Vector3(x, 0, 0), Vector3(x, 0, 96)])
	await _drive("up the multistorey", [Vector3(128, 0, -19), Vector3(158, 0, -19), Vector3(184, 5, -19), Vector3(194, 5, -50), Vector3(188, 5, -83), Vector3(178, 5, -83), Vector3(154, 10, -83), Vector3(150, 10, -60)], 5.0)
	await _drive("ferry ramp aboard", [Vector3(-108, 0, 187), Vector3(-92, 0, 187), Vector3(-66, 2, 187)], 4.0)

	print("RESULT neon_walk passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
