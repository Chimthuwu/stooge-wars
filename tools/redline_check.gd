extends SceneTree
# Redline City: nothing stands on any of the three racing lines and there is road under every lane;
# computer drivers complete each circuit (one of them as a combat race); and as an ordinary arena it
# has its cars, flight, pickups and no trace of the race.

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
	print("RESULT redline_check passed=%d failed=%d" % [passes, fails])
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
			var p: Vector3 = track.at(s) + track.right(s) * side
			query.transform = Transform3D(Basis(), p + Vector3.UP * 1.2)
			for hit in space.intersect_shape(query, 4):
				if not hit.collider is CharacterBody3D and not hit.collider is AnimatableBody3D and not game.riding.is_vehicle(hit.collider):
					blocked += 1
					print("  in the road: ", name, " s=", int(s), " ", hit.collider.get_path())
			var down = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 1.5, 1))
			if down.is_empty() or absf(down.position.y - p.y) > 0.35:
				holes += 1
				if holes < 5:
					print("  no road: ", name, " s=", int(s), " side ", side, " ", p)
		s += 3.0
	_check(blocked == 0 and holes == 0, "%s: %d m of road, clear (%d in the way) and whole (%d holes)" % [name, int(track.length), blocked, holes])
	_check(track.length > 1400.0 and tight > 12.0 and steep < 0.2, "%s: tightest bend %.0f m, steepest slope %.0f%%" % [name, tight, steep * 100.0])

func _race(index: int, combat: bool) -> void:
	var Circuits = load("res://racing/circuits.gd")
	var race = game.race
	var name: String = Circuits.LIST[index].name
	race.config = {"laps": 1, "bots": 7, "skill": 1, "combat": combat, "track": index}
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
		return race.phase == "over", 330.0)
	_fast(1)
	var finished := 0
	var recoveries := 0
	var winner := 100000.0
	for entry in race.field:
		var r: Dictionary = race.state.racers[entry[0]]
		finished += int(r.finish >= 0.0)
		if r.finish < 0.0:
			print("  not home: racer ", entry[0], " at ", race.cars[entry[0]].global_position if race.cars[entry[0]] is Node3D else race.cars[entry[0]], " ", r)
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
			return
	_check(true, what)

func _part(name: String) -> bool:
	var only := OS.get_environment("PART")
	return only == "" or only == name

func _walks() -> void:
	await _walk("into AFTERBURN and up to its balcony", [Vector3(-332, 0, 114), Vector3(-348, 0, 114), Vector3(-352, 0, 89), Vector3(-352, 5, 59)])
	await _walk("into the tuning bay", [Vector3(-37, 0, 218), Vector3(-37, 0, 243)])
	await _walk("into the dealership", [Vector3(-150, 0, 212), Vector3(-150, 0, 240)])
	await _walk("up the car park to its roof", [Vector3(268, 0, 8), Vector3(268, 5, -56), Vector3(214, 5, -62), Vector3(196, 5, -46), Vector3(196, 10, 18)])
	await _walk("up the tower plinth", [Vector3(15, 0, 120), Vector3(15, 3, 106)])
	_check(game.arena_root.find_children("Civilian*", "", true, false).size() > 40, "people are about")

func _run() -> void:
	await _until(func(): return not game.warming and game.game_state == "title", 600.0)
	game._set_arena(MapCatalog.REDLINE_CITY)
	await _until(func(): return false, 0.2)
	_check(game.arena_choice == MapCatalog.REDLINE_CITY and game.arena_info.get("nav_nodes", {}).size() > 300, "Redline City builds with a walking graph")
	if not game.arena_info.has("nav_nodes"):
		_finish()
		return
	# PART=roads|race0|race1|race2|walk|bots runs that much of it, so parts can go side by side.
	if game.arena_info.has("traffic") and game.arena_info.traffic.civil != null:
		for car in game.arena_info.traffic.civil.cars:
			car.collision_layer = 0      # everyday cars are gone in a race
		await physics_frame
	for i in 3 if _part("roads") else 0:
		_road(i)
	var space = game.get_world_3d().direct_space_state
	var barred := 0
	for cut: Array in load("res://vault/redline_plan.gd").SHORTCUTS:
		var from: Vector3 = cut[0].lerp(cut[1], 0.1) + Vector3.UP
		var to: Vector3 = cut[0].lerp(cut[1], 0.9) + Vector3.UP
		var across := (to - from).normalized().cross(Vector3.UP)
		for side in [-2.0, 0.0, 2.0]:
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from + across * side, to + across * side, 1))
			if not hit.is_empty() and not game.riding.is_vehicle(hit.collider):
				barred += 1
				print("  shortcut blocked: ", cut, " by ", hit.collider.get_path())
	_check(barred == 0, "the three shortcuts are open")
	for i in 3:
		if not _part("race%d" % i):
			continue
		await _race(i, i == 0)
		game._go_to_menu()
		await _until(func(): return false, 0.5)

	if not _part("walk") and not _part("bots"):
		_finish()
		return
	# The same district as an ordinary arena.
	game._set_arena(MapCatalog.REDLINE_CITY)
	game.arena_choice = MapCatalog.REDLINE_CITY
	game.mp.vehicles_on = true
	game.mp.bot_count = 0
	game._start_match()
	await _until(func(): return game.game_state == "playing", 90.0)
	if _part("walk"):
		await _walks()
	if not _part("bots"):
		_finish()
		return
	game._go_to_menu()
	await _until(func(): return false, 0.5)
	game._set_arena(MapCatalog.REDLINE_CITY)
	game.arena_choice = MapCatalog.REDLINE_CITY
	game.mp.vehicles_on = true
	game.mp.bot_count = 5
	game._start_match()
	await _until(func(): return game.game_state == "playing", 90.0)
	var manager = game.riding.manager
	_check(not game.race.active and game.arena_root.get_node_or_null("RaceDressing") == null, "an arena match has nothing of the race in it")
	_check(manager != null and manager.vehicles.size() >= 8 and not manager.no_flight, "with its own parked cars and bikes, able to fly")
	_check(game.pickup_nodes.size() > 15, "and guns and health lying about (%d)" % game.pickup_nodes.size())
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
		fell += int(at.y < -3.0)
	_check(moved >= 3 and fell == 0, "bots get about it (%d of %d moved off, %d fell out)" % [moved, starts.size(), fell])
	_finish()
