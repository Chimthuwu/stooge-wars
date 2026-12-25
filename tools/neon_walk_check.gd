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

# `PART=0/4` runs every fourth leg, so four runs side by side cover them all.
var leg := -1
func _skip(what: String) -> bool:
	leg += 1
	var part := OS.get_environment("PART").split("/", false)
	if part.size() == 2 and leg % int(part[1]) != int(part[0]):
		return true
	return OS.get_environment("LEG") != "" and not what.contains(OS.get_environment("LEG"))

func check(ok: bool, what: String):
	print(("CHECK PASS " if ok else "CHECK FAIL ") + what)
	if ok: passed += 1
	else: failed += 1

func _initialize():
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	call_deferred("_run")

func _walk(what: String, points: Array, seconds := 25.0):
	if _skip(what):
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

# The map's own route nodes by name, as somewhere to put a foot.
func _nodes(names: Array) -> Array:
	var out: Array = []
	for id: String in names:
		if not game.arena_info.nav_nodes.has(id):
			check(false, "no route node " + id)
			continue
		out.append(game.arena_info.nav_nodes[id] - Vector3.UP * 0.2)
	return out

# Drive through the points after the first. `near` is how close counts as reached.
func _drive(what: String, points: Array, near := 6.0):
	if _skip(what):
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
	# Civilian traffic has its own check (civil_traffic_check). Here it is there, and then off the road.
	var traffic = game.arena_info.get("traffic")
	check(traffic != null and traffic.drivers.is_empty() and traffic.civil != null and traffic.civil.cars.size() >= 20, "civilian cars, and nobody ambient in the playable ones")
	if traffic != null and traffic.civil != null:
		traffic.civil.queue_free()
		traffic.civil = null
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
	await _walk("beach: boardwalk into the water and back", [Vector3(-200, 0, 122), Vector3(-204, -0.9, 150), Vector3(-204, -1.6, 160), Vector3(-210, -0.5, 141), Vector3(-210, 0, 128)])
	await _walk("marina docks", [Vector3(75, 0, 122), Vector3(84, 0, 142), Vector3(84, 0, 211), Vector3(149, 0, 211), Vector3(149, 0, 142), Vector3(212, 0, 142), Vector3(212, 0, 213)])
	await _walk("harbour restaurant", [Vector3(149, 0, 160), Vector3(159, 0, 159.5), Vector3(179, 0, 159.5), Vector3(179, 0, 180)])
	await _walk("harbour lookout", [Vector3(134, 0, 136), Vector3(132, 0, 136), Vector3(116, 5.2, 136), Vector3(104, 5.2, 136)])
	await _walk("ferry: pier to the deck", [Vector3(-102, 0, 122), Vector3(-102, 0, 187), Vector3(-94, 0, 187), Vector3(-72, 2, 187), Vector3(-55, 2, 195)])
	await _walk("ferry terminal", [Vector3(-102, 0, 156), Vector3(-116, 0, 156), Vector3(-126, 0, 156)])
	await _walk("club foyer to the wash rooms", [Vector3(-174, 0, 100), Vector3(-174, 0, 80), Vector3(-174, 0, 71.6), Vector3(-159.3, 0, 71.6), Vector3(-159.3, 0, 74.2), Vector3(-159.3, 0, 79), Vector3(-159.3, 0, 74.2), Vector3(-159.3, 0, 71.6), Vector3(-151.3, 0, 71.6), Vector3(-151.3, 0, 74.2), Vector3(-151.3, 0, 79)])
	await _walk("club backstage: passage, dressing room, store", [Vector3(-146.2, 0, 33), Vector3(-146.2, 0, 24.7), Vector3(-141, 0, 24.2), Vector3(-146.2, 0, 24.2), Vector3(-146.2, 0, 18.8), Vector3(-150, 0, 18.8)])
	for x in [-104.0, -78.0]:
		await _walk("Mirage guest corridor from %d" % x, [Vector3(x, 5, -50), Vector3(x, 5, -63), Vector3(-91, 5, -63)])
	await _walk("Palm Court end to end", _nodes(["k-125_0_-166", "k-139_0_-166", "k-168_0_-166", "k-206_0_-166", "k-240_0_-166"]))
	await _walk("Palm Court stage", _nodes(["k-206_0_-166", "k-206_0_-155", "k-199_0_-155", "k-187_2_-155", "k-175_0_-155", "k-168_0_-166"]))
	await _walk("the gardens round the water", _nodes(["k-125_0_-166", "k-111_0_-166", "k-96_0_-171", "k-78_0_-174", "k-60_0_-171", "k-60_0_-165", "k-51_0_-165", "k-30_0_-165", "k-9_0_-166", "k0_0_-166"]))
	# The two further monorail stations: the street, four flights, the platform.
	for row: Array in [["Coral Gardens", -149.0, -213.4], ["Starlite", 232.0, 167.6]]:
		var a: float = row[1] + 2.2
		var b: float = row[1] + 5.4
		await _walk("%s station, ground to platform" % row[0], [Vector3(a, 0, -166), Vector3(a, 0.2, -169.2), Vector3(a, 6.45, -186.4), Vector3(b, 6.45, -186.4), Vector3(b, 12.7, -169.6), Vector3(a, 12.7, -169.6), Vector3(a, 18.95, -186.4), Vector3(b, 18.95, -186.4), Vector3(b, 25.2, -169.6), Vector3(b, 25.2, -164.4), Vector3(row[2] + 14.0, 25.2, -164.4)])
	await _walk("the lookout, ground to top", _nodes(["k-37_0_-169", "k-37_3_-178", "k-37_6_-186", "k-34_6_-186", "k-34_13_-170", "k-37_13_-170", "k-37_19_-186", "k-34_19_-186", "k-34_25_-170", "k-34_25_-164", "k-62_25_-164", "k-90_25_-164"]))
	await _walk("the interchange, stands and platform", _nodes(["k0_0_-166", "k14_0_-165", "k21_0_-172", "k57_0_-172", "k93_0_-172", "k104_0_-174", "k105_0_-175", "k105_5_-189", "k98_5_-184", "k51_5_-183", "k20_5_-183"]))
	await _walk("the drive-in", _nodes(["k125_0_-166", "k133_0_-161", "k154_0_-160", "k170_0_-150", "k190_0_-148", "k230_0_-148", "k232_0_-160", "k250_0_-160"]))
	await _walk("the drive-in's back row and booth stairs", _nodes(["k143_0_-174", "k154_0_-178", "k190_0_-184", "k230_0_-181"]))
	await _walk("projection booth", _nodes(["k150_0_-162", "k150_4_-175", "k145_4_-175"]))
	await _walk("west side courts", _nodes(["k-252_0_16", "k-252_0_0", "k-255_0_-30", "k-255_0_-52", "k-252_0_-80", "k-259_0_-88", "k-259_0_-104", "k-252_0_-114"]))
	await _walk("filling station and the wash", _nodes(["k252_0_48"]) + [Vector3(248, 0, 38), Vector3(244.2, 0, 27), Vector3(244.2, 0, 16)] + _nodes(["k252_0_12", "k252_0_0", "k252_0_-40"]))
	for z in [-66, -90, -114]:
		await _walk("bungalow at %d" % z, _nodes(["k268_0_%d" % z, "k258_0_%d" % z, "k252_0_%d" % z]))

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
	await _drive("Coral Drive, right round the north", [Vector3(268, 0, 60), Vector3(268, 0, 0), Vector3(268, 0, -185), Vector3(250, 0, -198), Vector3(0, 0, -198), Vector3(-250, 0, -198), Vector3(-268, 0, -182), Vector3(-268, 0, 0), Vector3(-268, 0, 90)], 9.0)
	for x in [-125.0, 0.0, 125.0]:
		await _drive("on north from the ring at %d" % x, [Vector3(x, 0, -96), Vector3(x, 0, -150), Vector3(x, 0, -194)])
	await _drive("ferry ramp aboard", [Vector3(-108, 0, 187), Vector3(-92, 0, 187), Vector3(-66, 2, 187)], 4.0)

	print("RESULT neon_walk passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
