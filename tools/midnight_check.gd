extends SceneTree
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
			var p: Vector3 = track.at(s) + track.right(s) * side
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
	await _race(4, true)
	game._go_to_menu()
	await _until(func(): return false, 0.5)
	await _race(5, false, 2)
	game._go_to_menu()
	await _until(func(): return false, 0.5)
	await _race(6, false)
	game._go_to_menu()
	await _until(func(): return false, 0.5)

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
	await _walk("into the dealership", [Vector3(-56, 0, 217), Vector3(-42, 0, 217)])
	await _walk("into the tunnel's plant corridor", [Vector3(-433, 0, 82.7), Vector3(-443, 0, 82.7), Vector3(-443, 0, 92)])
	await _walk("across the summit rest area to the overlook", [Vector3(40, 56, -374), Vector3(40, 56, -340), Vector3(40, 56, -316)])
	game._go_to_menu()
	await _until(func(): return false, 0.5)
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
	_check(moved >= 4 and fell == 0, "bots get about it (%d of %d moved off, %d fell out)" % [moved, starts.size(), fell])
	_finish()
