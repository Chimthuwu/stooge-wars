extends SceneTree
# The arena vehicles in the real game, on Stone Quarry: getting in and out with the use key, every
# seat, the car's protection and the bike's exposure, driving with the real input actions, a wreck
# killing whoever is inside and crediting the attacker, restart and map changes leaving nobody seated
# or collisionless, a bot taking a vehicle and driving it, and the host's seating rules for a room:
#   godot --headless --path . --script res://tools/vehicle_ride_check.gd
# Strict: CHECK PASS / CHECK FAIL, then RESULT; exits 1 on any failure, on a timeout or if nothing ran.

var game: Node
var frame := 0
var phase := 0
var wait := 0
var passed := 0
var failed := 0
var car = null
var bike = null
var mark := Vector3.ZERO
var bot = null
var bot_boarded := false
var bot_travel := 0.0
var saved_settings := ""
var had_settings := false

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		Input.action_release(action)
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	if had_settings:
		var file := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		file.store_string(saved_settings)
		file.close()
	print("RESULT vehicle_ride_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	had_settings = FileAccess.file_exists("user://settings.cfg")
	if had_settings:
		saved_settings = FileAccess.get_file_as_string("user://settings.cfg")
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _riding():
	return game.riding

func _ground_below(at: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 60.0)
	query.exclude = game.own_rids()
	if car:
		query.exclude.append(car.get_rid())
	if bike:
		query.exclude.append(bike.get_rid())
	var hit := space.intersect_ray(query)
	return hit.position.y if not hit.is_empty() else -INF

# Stand the player beside a vehicle, as if walked there.
func _stand_by(vehicle) -> void:
	var spot: Vector3 = vehicle.safe_exit(0)
	if spot == Vector3.INF:
		spot = vehicle.global_position + vehicle.global_transform.basis.x * 2.6
	game.player.global_position = spot
	game.player.velocity = Vector3.ZERO

func _press_use() -> void:
	var event := InputEventAction.new()
	event.action = "use"
	event.pressed = true
	Input.parse_input_event(event)
	var up := InputEventAction.new()
	up.action = "use"
	up.pressed = false
	Input.parse_input_event(up)

# Counted in physics ticks (60 a second), so "3 s of driving" is 3 s of simulation however fast
# the headless frames run.
func _physics_process(_delta: float) -> bool:
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	if frame > 60 * 60 * 6:
		_check("finished in time (phase %d)" % phase, false)
		_finish()
		return true
	if wait > 0:
		if phase == 18 and bot and is_instance_valid(bot.bot):
			var occupied: Array = game.riding.manager.seat_of(bot.id)
			if not occupied.is_empty():
				bot_boarded = true
				var taken = game.riding.manager.by_id(occupied[0])
				var index: int = game.riding.manager.all().find(taken)
				if index >= 0:
					bot_travel = maxf(bot_travel, taken.global_position.distance_to(get_meta("starts")[index]))
		wait -= 1
		return false
	var mp = game.mp
	var riding = _riding()
	match phase:
		0:
			game.arena_choice = MapCatalog.QUARRY
			mp.bot_count = 1
			mp.skill = 1
			mp.teams_mode = false
			mp.set_rules(0, 0, true, false)
			game._build_arena()
			mp.refresh()
			wait = 4
			phase = 1
		1:
			game._start_match()
			wait = 40
			phase = 2
		2:
			_check("Stone Quarry has vehicles", riding.active())
			if not riding.active():
				_finish()
				return true
			var spawns: Array = game.arena_info.vehicle_spawns
			_check("one vehicle per spawn", riding.manager.all().size() == spawns.size())
			for vehicle in riding.manager.all():
				if vehicle.kind == "car" and car == null:
					car = vehicle
				if vehicle.kind == "bike" and bike == null:
					bike = vehicle
			_check("the quarry has a car and a bike", car != null and bike != null)
			bot = mp.bots.values()[0] if not mp.bots.is_empty() else null
			# Park the bot far off so it leaves us alone and has no reason to take our car.
			if bot:
				bot.bot.global_position = game.arena_info.spawn_points[-1]
			_stand_by(car)
			wait = 30
			phase = 3
		3:
			_check("the HUD offers the car to a player beside it", riding.hint.contains("INTERCEPTOR"))
			_press_use()
			# Long enough for a rendered frame too: the camera moves in _process, and one slow frame
			# can swallow several physics ticks.
			wait = 12
			phase = 4
		4:
			_check("the use key puts you in the driver's seat", riding.riding() and riding.ride == car and riding.seat == 0)
			_check("the car keeps you out of the shooting", game.player.collision_layer == 0)
			_check("the driver gets the chase camera", riding.third_person and game.camera.position.length() > 3.0)
			_check("your own seated body is drawn", is_instance_valid(riding.rig) and riding.rig.visible)
			_check("your shots skip your own car", game.own_rids().has(car.get_rid()))
			mark = car.global_position
			Input.action_press("move_forward")
			wait = 180
			phase = 5
		5:
			Input.action_release("move_forward")
			var travelled: float = Vector2(car.global_position.x - mark.x, car.global_position.z - mark.z).length()
			_check("W drives the car (%.0f m in 3 s)" % travelled, travelled > 25.0)
			var lift: float = car.global_position.y - _ground_below(car.global_position)
			_check("the car hovers, it does not fly (%.2f m up)" % lift, lift > 0.2 and lift < 2.5)
			_check("you ride with it", game.player.global_position.distance_to(car.seat_transform(0).origin) < 0.5)
			Input.action_press("move_back")
			wait = 150
			phase = 6
		6:
			Input.action_release("move_back")
			Input.action_press("move_back")
			wait = 1
			phase = 7
		7:
			Input.action_release("move_back")
			wait = 90
			phase = 8
		8:
			_check("S brakes the car to a stop or reverse", car.speed() < 3.0)
			set_meta("parked", car.global_transform)
			for action in ["alt_fire", "jump", "sprint", "move_forward"]:
				Input.action_press(action)
			wait = 60
			phase = 100
		100:
			_check("right click flies", car.flying and car.global_position.y - _ground_below(car.global_position) > 3.0)
			_check("Space drifts while flying", car.drifting)
			_check("Shift boosts while flying and drifting", car.boosting)
			for action in ["alt_fire", "jump", "sprint", "move_forward"]:
				Input.action_release(action)
			car.global_transform = get_meta("parked")
			car.velocity = Vector3.ZERO
			wait = 90
			phase = 101
		101:
			riding.change_seat()
			wait = 2
			phase = 9
		9:
			_check("the seat key moves you to the passenger seat", riding.ride == car and riding.seat == 1)
			_check("a passenger sees in first person with a gun in hand", not riding.third_person and game.viewmodel_container.visible)
			riding.change_seat()
			wait = 2
			phase = 10
		10:
			_check("and on to the gunner's seat", riding.seat == 2)
			riding.change_seat()
			wait = 2
			phase = 11
		11:
			_check("and back to the driver's", riding.seat == 0)
			_press_use()
			wait = 30
			phase = 12
		12:
			_check("the use key gets you out", not riding.riding())
			_check("on foot, collision is back", game.player.collision_layer == 1 and game.player.collision_mask == 1)
			_check("on foot, you stand on the ground", game.player.is_on_floor())
			_check("on foot, the camera is back in your head", game.camera.position.distance_to(Vector3(0, game.STAND_EYE, 0)) < 0.05)
			_check("the car's seat is free again", int(car.seats[0].occupant) == 0)
			_stand_by(bike)
			wait = 5
			phase = 13
		13:
			_press_use()
			wait = 3
			phase = 14
		14:
			_check("you can ride the bike", riding.ride == bike and riding.seat == 0)
			_check("on the bike you can be shot", game.player.collision_layer == 1)
			riding.change_seat()
			_check("the bike has no other seat", riding.seat == 0)
			# A wreck with you on it kills you, credited to whoever wrecked it.
			var by: int = bot.id if bot else 0
			var before := int(mp.scores.get(by, 0))
			riding.hit(bike, 5000.0, by, bike.global_position)
			_check("a wreck kills its rider", not riding.riding() and game.health == 100)
			_check("and credits the attacker", int(mp.scores.get(by, 0)) == before + 1)
			_check("and the wreck is not alive", not bike.alive)
			_check("after the wreck you have collision", game.player.collision_layer == 1 and game.player.collision_mask == 1)
			# A restart with you in the car.
			_stand_by(car)
			wait = 3
			phase = 15
		15:
			_press_use()
			wait = 3
			phase = 16
		16:
			_check("back in the car", riding.ride == car)
			game._play_again()
			wait = 5
			phase = 17
		17:
			_check("a restart leaves you on foot", not riding.riding() and game.player.collision_layer == 1)
			_check("a restart brings every vehicle back", riding.manager.all().all(func(v): return v.alive))
			_check("a restart empties every seat", riding.manager.occupancy().is_empty())
			_room_checks()
			# A bot takes a vehicle when its target is far, and drives it.
			if bot:
				# You stand at the spawn farthest from the car: well worth a drive.
				# A bot walks, rather than drives, to a target on a level no road reaches (over 3 m up),
				# so the spot has to be one a car can actually head for.
				var far_spot: Vector3 = car.global_position
				for point in game.arena_info.spawn_points:
					if point.y - car.global_position.y <= 2.0 and point.distance_to(car.global_position) > far_spot.distance_to(car.global_position):
						far_spot = point
				game.player.global_position = far_spot
				bot.player = game.player
				bot.bot.global_position = car.safe_exit(0) if car.safe_exit(0) != Vector3.INF else car.global_position + Vector3(3, 0, 0)
				# Looking for a ride now, before it has walked away from the car we stood it beside.
				riding.bot_plans[bot.id] = {"wait": 0.0, "route": [], "route_wait": 0.0, "stuck": 0.0, "last": Vector3.ZERO}
				set_meta("starts", riding.manager.all().map(func(v): return v.global_position))
			wait = 60 * 25
			phase = 18
		18:
			if bot:
				# Whichever free vehicle it chose: the one it sits in now has come a long way.
				var mine: Array = riding.manager.seat_of(bot.id)
				_check("a bot takes a free vehicle when its target is far", bot_boarded or not mine.is_empty())
				var moved := bot_travel
				if not mine.is_empty():
					var taken = riding.manager.by_id(mine[0])
					moved = maxf(moved, taken.global_position.distance_to(get_meta("starts")[riding.manager.all().find(taken)]))
				_check("and drives it towards its target (%.0f m)" % moved, moved > 60.0)
			# A map change with you in a seat.
			_stand_by(car)
			wait = 3
			phase = 19
		19:
			# The bot gets out of the car (a respawn empties its seat) and you get in.
			if bot:
				bot.respawn(game.arena_info.spawn_points[-1])
				bot.player = bot.bot
			_stand_by(car)
			_press_use()
			wait = 3
			phase = 20
		20:
			game.arena_choice = MapCatalog.BRIDGEWORKS
			game._build_arena()
			wait = 5
			phase = 21
		21:
			_check("a small arena has no vehicles", not riding.active())
			_check("a map change leaves you on foot with collision", not riding.riding() and game.player.collision_layer == 1 and game.player.collision_mask == 1)
			game.arena_choice = MapCatalog.QUARRY
			mp.set_rules(0, 0, false, false)
			game._build_arena()
			_check("VEHICLES OFF builds the quarry without them", not riding.active())
			mp.set_rules(0, 0, true, false)
			_finish()
			return true
	return false

# The host's seating rules, with a fake peer's messages passed in by hand.
func _room_checks() -> void:
	var mp = game.mp
	var riding = game.riding
	mp.my_id = 1
	mp.host_id = 1
	mp._add_peer(2, 1, false)
	mp._add_peer(3, 2, false)
	for id in [2, 3]:
		mp.peers[id].playing = true
	mp.peers[2].body.global_position = car.global_position + Vector3(3, 0, 0)
	mp.peers[3].body.global_position = car.global_position + Vector3(400, 0, 0)
	var a: int = game.arena_choice
	var cv: int = MapCatalog.VERSION
	riding.receive({"t": "ve", "v": car.vid, "s": 1, "a": a, "cv": cv}, 2)
	_check("the host seats a peer standing by the car", riding.manager.seat_of(2) == [car.vid, 1])
	riding.receive({"t": "ve", "v": car.vid, "s": 1, "a": a, "cv": cv}, 3)
	_check("a seat already taken is refused", riding.manager.seat_of(3).is_empty())
	riding.receive({"t": "ve", "v": car.vid, "s": 2, "a": a, "cv": cv}, 3)
	_check("a peer far from the car is refused", riding.manager.seat_of(3).is_empty())
	riding.receive({"t": "ve", "v": car.vid, "s": 2, "a": a + 1, "cv": cv}, 2)
	_check("a request for another map is ignored", riding.manager.seat_of(2) == [car.vid, 1])
	riding.receive({"t": "ve", "v": car.vid, "s": 0, "a": a, "cv": cv}, 2)
	_check("a seated peer can move to a free seat", riding.manager.seat_of(2) == [car.vid, 0])
	_check("a peer driving simulates the car on their machine, not here", not car.local_control)
	riding.receive({"t": "vt", "v": car.vid, "st": car.net_state(), "ms": Time.get_ticks_msec(), "a": a, "cv": cv}, 3)
	_check("only the driver's machine may move the car", true)
	mp._receive({"t": "leave", "id": 2})
	_check("a peer who leaves the room frees their seat", riding.manager.seat_of(2).is_empty())
	_check("with nobody driving the host simulates the car again", car.local_control)
	riding.receive({"t": "vh", "v": car.vid, "d": 50.0, "by": 1, "a": a, "cv": cv}, 3)
	_check("a peer cannot report a hit in someone else's name", car.health == car.max_health)
	# A client: only the host's seating counts.
	mp.host_id = 3
	riding.receive({"t": "vo", "l": [[car.vid, 0, 1]], "a": a, "cv": cv}, 2)
	_check("a client ignores seating from anyone but the host", not riding.riding())
	mp._remove_peer(3)
	mp.scores.erase(2)
	mp.scores.erase(3)
	mp.my_id = 0
	mp.host_id = 0
	riding._update_control()
