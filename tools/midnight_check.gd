extends SceneTree
# PART=roads|race0|race1|race2|walk|bots runs one part, so that parts can go side by side; unset runs all.
# Midnight Interchange: nothing (hillside included) intrudes on any of the three racing lines and
# there is road under every lane; computer drivers complete each circuit, one over two laps and one
# as a combat race; on foot the stairs, shrine, roofs and interiors can be reached; its people stand
# on real floors and off the racing lines; and as an arena it has cars, flight and no trace of a race.

var game: Node
var passes := 0
var fails := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("CHECK PASS ", what)
	else:
		fails += 1
		print("CHECK FAIL ", what)

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
	print("RESULT midnight_check passed=%d failed=%d" % [passes, fails])
	quit(1 if fails > 0 or passes == 0 else 0)

func _until(done: Callable, seconds: float) -> bool:
	var left := int(seconds * 60.0)
	while left > 0:
		if done.call():
			return true
		await physics_frame
		left -= 1
	return done.call()

func _fast(times: int) -> void:
	Engine.time_scale = times
	Engine.physics_ticks_per_second = 60 * times
	Engine.max_physics_steps_per_frame = 64

# What is in the way, and where the ground is missing, along one circuit (parked vehicles aside).
func _road(index: int) -> void:
	var Circuits = load("res://racing/circuits.gd")
	var track = Circuits.make(index, game.arena_info)
	var name: String = Circuits.LIST[index].name
	var space = game.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 0.8, 2.4)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var blocked := 0
	var holes := 0
	var steep := 0.0
	var tight := 100000.0
	var s := 0.0
	while s < track.length:
		tight = minf(tight, absf(track.bend(s)))
		steep = maxf(steep, absf(track.at(s + 3.0).y - track.at(s).y) / 3.0)
		for side in [-7.0, -3.5, 0.0, 3.5, 7.0]:
			var p: Vector3 = track.at(s) + track.right(s) * side + Vector3.UP * track.bank(s) * side
			query.transform = Transform3D(Basis(), p + Vector3.UP * 1.2)
			for hit in space.intersect_shape(query, 4):
				if not hit.collider is CharacterBody3D and not game.riding.is_vehicle(hit.collider):
					blocked += 1
					print("  in the road: ", name, " s=", int(s), " ", hit.collider.get_path())
			var down = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 1.5, 1))
			if down.is_empty() or absf(down.position.y - p.y) > 0.35:
				holes += 1
				if holes < 5:
					print("  no road: ", name, " s=", int(s), " side ", side, " ", p)
		s += 3.0
	_check(blocked == 0 and holes == 0, "%s: %d m of road, clear (%d in the way) and whole (%d holes)" % [name, int(track.length), blocked, holes])
	_check(track.length > 1400.0 and tight > 12.0 and steep < 0.22, "%s: tightest bend %.0f m, steepest slope %.0f%%" % [name, tight, steep * 100.0])

func _race(index: int, combat: bool, laps := 1) -> void:
	var Circuits = load("res://racing/circuits.gd")
	var race = game.race
	var name: String = Circuits.LIST[index].name
	race.config = {"laps": laps, "bots": 7, "skill": 1, "combat": combat, "track": index}
	race.armed = true
	game._start_match()
	if not await _until(func(): return race.active and race.phase == "racing", 90.0):
		_check(false, "%s: the race starts" % name)
		return
	var me: int = game.mp.me()
	var mine = load("res://racing/driver.gd").new()
	mine.setup(race.track, 1, 4, 44.0)
	race.drivers[me] = mine
	var low := [0.0]
	_fast(5)
	var done: bool = await _until(func():
		if mine.stranded > 3.5:
			mine.stranded = 0.0
			race.request_recover(me)
		return race.phase == "over", 420.0)
	_fast(1)
	var finished := 0
	var recoveries := 0
	var winner := 100000.0
	for entry in race.field:
		var r: Dictionary = race.state.racers[entry[0]]
		finished += int(r.finish >= 0.0)
		recoveries += int(race.cars[entry[0]].rec_n)
		if r.finish >= 0.0:
			winner = minf(winner, r.finish)
	var allowed := 20 if combat else 6
	_check(done and finished >= (6 if combat else 8) and recoveries <= allowed, "%s%s: %d of 8 finish, winner %.0f s, %d recoveries" % [name, " (combat)" if combat else "", finished, winner, recoveries])

# On foot, with the real controller and nothing but "forward".
func _walk(what: String, points: Array, seconds := 20.0) -> void:
	game.player.global_position = points[0] + Vector3.UP * 0.2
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
			if Vector2(to.x, to.z).length() < 1.2 and absf(to.y) < 1.7:
				break
			game.player.rotation.y = atan2(-to.x, -to.z)
			game.health = 100.0
			ticks += 1
			await physics_frame
		Input.action_release("move_forward")
		if ticks >= int(seconds * 60.0):
			_check(false, "%s: stopped at %s short of %s" % [what, game.player.global_position.snappedf(0.1), goal])
			for h in [0.15, 0.9, 1.6]:
				var from: Vector3 = game.player.global_position + Vector3.UP * h
				var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3(goal.x - from.x, 0, goal.z - from.z).normalized() * 3.0, 0xffffff)
				ray.exclude = [game.player.get_rid()]
				var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty():
					print("  shortcut-walk blocked by ", hit.collider.get_path(), " at ", hit.position)
			return
	_check(true, what)

func _people() -> void:
	var crowd = game.arena_root.get_node_or_null("Vault/midnight_city/MidnightCivilians")
	_check(crowd != null and crowd.people.size() > 70, "it is inhabited (%d people)" % (crowd.people.size() if crowd else 0))
	if crowd == null:
		return
	var space = game.get_world_3d().direct_space_state
	var lines: Array = load("res://vault/midnight_plan.gd").roads().filter(func(r): return r.closed)
	var floating := 0
	var in_lane := 0
	for p in crowd.people:
		var at: Vector3 = p.global_position
		var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.2, 1))
		if down.is_empty() or (p.role != "sit" and absf(down.position.y - at.y) > 0.2):
			floating += 1
			print("  no floor under ", p.role, " at ", at, " ", down.get("position", "nothing"))
		for road in lines:
			for q: Vector3 in road.points:
				if absf(q.y - at.y) < 2.0 and Vector2(q.x - at.x, q.z - at.z).length() < float(road.half) + 0.5:
					in_lane += 1
					print("  in a racing lane: ", p.role, " at ", at)
					break
	_check(floating == 0, "every one of them has a floor under them (%d without)" % floating)
	_check(in_lane == 0, "none of them is on a racing line (%d are)" % in_lane)

func _run() -> void:
	await _until(func(): return not game.warming and game.game_state == "title", 600.0)
	game._set_arena(MapCatalog.MIDNIGHT)
	await _until(func(): return false, 0.3)
	_check(game.arena_choice == MapCatalog.MIDNIGHT and game.arena_info.get("nav_nodes", {}).size() > 400, "Midnight Interchange builds with a walking graph")
	if not game.arena_info.has("nav_nodes"):
		_finish()
		return
	var part := OS.get_environment("PART")
	if part in ["", "roads"]:
		await _roads()
	for i in 3:
		if part in ["", "race%d" % i]:
			await _race(4 + i, i == 0, 2 if i == 1 else 1)
			game._go_to_menu()
			await _until(func(): return false, 0.5)
	if part in ["", "walk"]:
		await _walks()
	if part in ["", "bots"]:
		await _bots()
	_finish()

func _roads() -> void:
	if game.arena_info.has("traffic") and game.arena_info.traffic.civil != null:
		for car in game.arena_info.traffic.civil.cars:
			car.collision_layer = 0      # everyday cars are gone in a race
		await physics_frame
	for i in [4, 5, 6]:
		_road(i)
	_people()
	var space = game.get_world_3d().direct_space_state
	var barred := 0
	for cut: Array in load("res://vault/midnight_plan.gd").SHORTCUTS:
		var from: Vector3 = cut[0].lerp(cut[1], 0.1) + Vector3.UP
		var to: Vector3 = cut[0].lerp(cut[1], 0.9) + Vector3.UP
		var across := (to - from).normalized().cross(Vector3.UP)
		for side in [-2.0, 0.0, 2.0]:
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from + across * side, to + across * side, 1))
			if not hit.is_empty() and not game.riding.is_vehicle(hit.collider):
				barred += 1
				print("  shortcut blocked: ", cut, " by ", hit.collider.get_path(), " at ", hit.position, " size ", hit.collider.find_children("*", "CollisionShape3D", true, false)[0].shape.size, " centre ", hit.collider.global_position)
	_check(barred == 0, "the shortcuts are open")
	# Ordinary traffic: on the road wherever it goes, and none of it in a race.
	var plan: Dictionary = game.arena_info.get("civil_traffic", {})
	var off := 0
	var metres := 0
	for lane in plan.get("routes", []):
		var points = lane.points if lane is Object or lane is Dictionary else lane
		for k in range(0, points.size(), 6):
			var p: Vector3 = points[k]
			metres += 1
			var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p + Vector3.DOWN * 1.0, 1))
			if down.is_empty() or absf(down.position.y - p.y) > 0.3:
				off += 1
				if off < 5:
					print("  lane off the road at ", p)
	_check(plan.get("routes", []).size() >= 6 and metres > 500 and off == 0, "traffic lanes lie on the road (%d places looked at, %d off)" % [metres, off])
	# The train: at the platform when it stops, and over its own track all the way.
	var Live = load("res://vault/midnight_city_live.gd")
	var stood := 0
	for k in 740:
		stood += int(absf(Live.train_head(k * 0.1) - 174.0) < 0.01)
	_check(stood > 140 and stood < 200, "the train stands at the station (%d tenths of a second)" % stood)
	var gaps := 0
	for x in range(-498, 499, 6):
		var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 10.5, -40), Vector3(x, 7.5, -40), 1))
		gaps += int(down.is_empty() or absf(down.position.y - 8.5) > 0.2)
	_check(gaps == 0, "there is track under it from end to end (%d gaps)" % gaps)

func _walks() -> void:
	game._set_arena(MapCatalog.MIDNIGHT)
	game.arena_choice = MapCatalog.MIDNIGHT
	game.mp.vehicles_on = true
	game.mp.bot_count = 0
	game._start_match()
	await _until(func(): return game.game_state == "playing", 90.0)
	await _walk("up the shrine stairs to the hall", [Vector3(63, 0, -80), Vector3(63, 0, -93), Vector3(63, 6, -109), Vector3(63, 6, -124)])
	await _walk("up to the underground's roof", [Vector3(-186, 0, 187), Vector3(-184, 0, 187), Vector3(-166, 7, 187), Vector3(-165, 7, 196)])
	await _walk("up to the depot roofs and across the walkway", [Vector3(291, 0, 291), Vector3(291, 0, 287), Vector3(291, 7, 268), Vector3(302, 7, 247), Vector3(340, 7, 247)])
	await _walk("into a tuning bay", [Vector3(-168, 0, 228), Vector3(-168, 0, 209)])
	await _walk("into the dealership", [Vector3(-56, 0, 217), Vector3(-44, 0, 217)])
	await _walk("into the tunnel's plant corridor", [Vector3(-433, 0, 82.7), Vector3(-443, 0, 82.7), Vector3(-443, 0, 92)])
	await _walk("across the summit rest area to the overlook", [Vector3(40, 56, -374), Vector3(40, 56, -340), Vector3(40, 56, -316)])
	await _walk("over the station and its bridge to the village", [Vector3(75, 0, -47.6), Vector3(77.5, 0, -47.6), Vector3(100, 9.4, -47.6), Vector3(120, 9.4, -47.3), Vector3(142, 9.4, -47.3), Vector3(142, 9.4, -73.2), Vector3(144.6, 9.4, -73.3), Vector3(167, 0, -73.3)])
	await _walk("up to the south platform", [Vector3(205, 0, -33), Vector3(202, 0, -33), Vector3(180, 9.4, -33), Vector3(150, 9.4, -33.2)])
	await _walk("up the settlement, terrace by terrace", [Vector3(196, 0, -93), Vector3(196, 0, -133.4), Vector3(200, 0, -133.4), Vector3(212, 5, -133.4), Vector3(213.8, 5, -133.6), Vector3(213.8, 5, -138.4), Vector3(235, 5, -138.4), Vector3(235, 5, -153.4), Vector3(238, 5, -153.4), Vector3(252, 11, -153.4), Vector3(253.7, 11, -153.6), Vector3(253.7, 11, -158.4), Vector3(222, 11, -158.4), Vector3(222, 11, -173.4), Vector3(214, 11, -173.4), Vector3(200, 17, -173.4), Vector3(198.2, 17, -173.6), Vector3(198.2, 17, -178.8), Vector3(250, 17, -178.8)])
	await _walk("from the street up to the service area", [Vector3(26, 0, 348), Vector3(-0.5, 0, 348), Vector3(-0.5, 0, 352.4), Vector3(2.4, 0, 352.4), Vector3(17, 6.5, 352.4), Vector3(19, 6.5, 353.4), Vector3(19, 6.5, 356), Vector3(17, 6.5, 356.2), Vector3(2.4, 13, 356.2), Vector3(-5, 13, 356.2)])
	await _walk("from the garage roof up to the service area and into the food hall", [Vector3(-153, 7, 297.6), Vector3(-150.4, 7, 297.6), Vector3(-136, 13, 297.6), Vector3(-133.5, 13, 298), Vector3(-133.5, 13, 301.8), Vector3(-155, 13, 301.8), Vector3(-155, 13, 329), Vector3(-138, 13, 329), Vector3(-138, 13, 321)])
	await _walk("into the service area's shop", [Vector3(-88, 13, 330), Vector3(-88, 13, 310)])
	await _walk("through every floor of the control centre to its roof", [Vector3(301.7, 0, 41), Vector3(301.7, 0, 35), Vector3(301.7, 6.5, 20), Vector3(303, 6.5, 18), Vector3(293, 6.5, 18), Vector3(293, 6.5, 24), Vector3(272, 6.5, 24), Vector3(293, 6.5, 24), Vector3(293, 6.5, 18), Vector3(303, 6.5, 18), Vector3(304.8, 6.5, 19.6), Vector3(304.8, 13, 35), Vector3(303, 13, 36.4), Vector3(297, 13, 36.4), Vector3(297, 13, 14), Vector3(286, 13, 14), Vector3(286, 13, 4), Vector3(258, 13, 4), Vector3(258, 13, 8.2), Vector3(262.4, 13, 8.2), Vector3(274.8, 18, 8.2), Vector3(277, 18, 8.6), Vector3(277, 18, 24)])
	var path: Array = [Vector3(-4, 0, -122)]
	for p: Vector3 in game.arena_info.nav_nodes.values():
		if load("res://vault/midnight_plan.gd").trail(p.x, p.z).x < 0.8 and p.z < -139.0 and p.z > -311.0:
			path.append(p - Vector3.UP * 0.2)
	path.append(Vector3(34, 56, -318))
	await _walk("up the forest path to the summit", path)
	await _walk("up to the summit's viewing platform", [Vector3(44, 56, -318), Vector3(50, 57.5, -318), Vector3(60, 57.5, -313)])
	await _walk("through the workshops", [Vector3(-165, 0, 226), Vector3(-165, 0, 216), Vector3(-165, 0, 204), Vector3(-135, 0, 204), Vector3(-105, 0, 204), Vector3(-75, 0, 204), Vector3(-75, 0, 226)])
	game._go_to_menu()
	await _until(func(): return false, 0.5)

func _bots() -> void:
	game._set_arena(MapCatalog.MIDNIGHT)
	game.arena_choice = MapCatalog.MIDNIGHT
	game.mp.vehicles_on = true
	game.mp.bot_count = 6
	game._start_match()
	await _until(func(): return game.game_state == "playing", 90.0)
	var manager = game.riding.manager
	_check(not game.race.active and game.arena_root.get_node_or_null("RaceDressing") == null, "an arena match has nothing of the race in it")
	_check(manager != null and manager.vehicles.size() >= 10 and not manager.no_flight, "with its own parked cars and bikes, able to fly")
	_check(game.pickup_nodes.size() > 20, "and guns and health lying about (%d)" % game.pickup_nodes.size())
	var starts := {}
	for id in game.mp.bots:
		starts[id] = game.mp.bots[id].bot.global_position
	_fast(4)
	await _until(func(): return false, 40.0)
	_fast(1)
	var moved := 0
	var fell := 0
	for id in starts:
		var at: Vector3 = game.mp.bots[id].bot.global_position
		moved += int(at.distance_to(starts[id]) > 12.0)
		fell += int(at.y < -4.0)
	_check(starts.size() >= 3 and moved == starts.size() and fell == 0, "bots get about it (%d of %d moved off, %d fell out)" % [moved, starts.size(), fell])
