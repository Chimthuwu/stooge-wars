extends SceneTree
# Loads City to Moon (sky/city_world.gd, on the Tower City generator) and checks its pieces
# under real physics:
#   godot --headless --path . --script res://tools/city_probe.gd
# composition, the bounded grid, the climb's line, landmarks, highways, the bay car, a highway
# hijack, a full train ride between both stations, the descent gate and the moon.
# A SYSTEM PROBE: it places the player by teleport (beside the car, on the carriage, on the pad,
# at the moon). It proves each system works, not that a player can reach it; the natural-input
# tests (tools/park_climb.gd and the like) do that. Exits 1 if any check fails.

var game: Node
var w
var frame := 0
var phase := ""
var wait := 0
var car
var ride_from := 0.0
var aboard_worst := 0.0
var passed := 0
var failed := 0

func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok:
		passed += 1
	else:
		failed += 1

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
	print("RESULT city_probe passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

# Steering input toward the inner lane a few stations ahead of the nearest one on loop 0.
func _steer_to_lane(car) -> float:
	var loop: Dictionary = w.Highways.loops[0]
	var at := Vector2(car.global_position.x, car.global_position.z)
	var best := 0
	var best_d := INF
	for k in w.Highways.STATIONS:
		var d: float = at.distance_to(loop.pts[k])
		if d < best_d:
			best = k
			best_d = d
	var k2: int = (best + 1) % w.Highways.STATIONS
	var target: Vector2 = loop.pts[k2] + (loop.norms[k2] as Vector2) * 4.0
	var to := (target - at).normalized()
	var right: Vector3 = car.global_transform.basis.x
	return clampf(Vector2(right.x, right.z).dot(to) * 5.0, -1.0, 1.0)

func _tick() -> float:
	return 1.0 / Engine.physics_ticks_per_second

func _physics_process(_delta: float) -> bool:   # physics step: move_and_slide() then uses the fixed physics delta
	frame += 1
	if frame == 2:
		game.mp.bot_count = 0
		game.arena_choice = game.CITY
		game._build_arena()
		return false
	if frame == 4:
		game._start_match()
		return false
	if frame == 60:
		w = game.sky_world
		print("INFO world=", w.get_script().resource_path, " extends=", w.get_script().get_base_script().resource_path)
		print("INFO critters=", w.critters, " space=", w.space, " paths=", w.paths != null, " path_chance=", w.path_chance(), " hostile=", w.hostile())
		_check(w.get_script().resource_path == "res://sky/city_world.gd" and w.get_script().get_base_script().resource_path == "res://sky/tower_city.gd", "the world is city_world.gd on tower_city.gd")
		_check(w.critters == null and not w.hostile() and w.space == null and w.paths != null, "calm city: no critters, no space, paths on")
		# The bounded grid: towers by ring.
		var rings := {}
		for x in range(-12, 13):
			for z in range(-12, 13):
				var here: Dictionary = w.tower(x, z)
				if here.top > 0.0:
					var r: int = maxi(absi(x), absi(z))
					rings[r] = rings.get(r, 0) + 1
		print("INFO towers by ring (0..12)=", rings)
		var halls := 0
		var core := 0
		for x in range(-3, 4):
			for z in range(-3, 4):
				var here: Dictionary = w.tower(x, z)
				if here.top > 0.0:
					core += 1
					if here.has("hall"):
						halls += 1
		print("INFO core towers=", core, " of them halls=", halls)
		_check(core >= 30 and halls >= 10, "the core is dense (%d towers, %d enterable halls)" % [core, halls])
		# Past the transition ring only the railway corridor keeps its towers.
		var beyond := 0
		for x in range(-12, 13):
			for z in range(-12, 13):
				if maxi(absi(x), absi(z)) > w.EDGE and w.tower(x, z).top > 0.0 and not w._rail_block(x, z):
					beyond += 1
		_check(beyond == 0, "no towers past the transition ring except along the railway (%d)" % beyond)
		# The climb: how far from the moon's axis it strays below the last approach.
		var axis := Vector2(w.moon.x, w.moon.z)
		var worst := 0.0
		for step in w.climb.steps:
			if step.at.y < 1280.0:
				worst = maxf(worst, Vector2(step.at.x, step.at.z).distance_to(axis))
		print("INFO climb steps=", w.climb.steps.size(), " start=", w.climb.steps[0].at, " moon=", w.moon, " widest from axis below 1280 m=", snappedf(worst, 0.1))
		_check(w.climb.steps.size() > 100 and worst < 40.0, "the moon climb has its steps and stays near the moon's axis (%.1f m)" % worst)
		_check(w.Landmarks.SITES.size() == 5, "five landmarks")
		for key in w.Landmarks.SITES:
			print("INFO landmark ", key, " at ", w.Landmarks.SITES[key].at, " from home ", snappedf(Vector2(w.home.x, w.home.z).distance_to(w.Landmarks.SITES[key].at), 1.0))
		print("INFO highway reach=", w.Highways.reach, " loops=", w.Highways.loops.size(), " traffic=", w.highways.cars[0].size() + w.highways.cars[1].size())
		print("INFO pickups at start=", game.arena_info.pickups.size(), " drivable=", w.vehicles.drivable.size())
		_check(w.Highways.loops.size() == 2 and w.highways.cars[0].size() + w.highways.cars[1].size() > 50, "two highway loops with traffic")
		_check(game.arena_info.pickups.size() > 10 and w.vehicles.drivable.size() >= 1, "starting pickups and a drivable car")
		# Drive the bay car out onto the loop and along it.
		car = w.vehicles.drivable[0]
		game.player.global_position = car.global_position + Vector3(0, 1.0, 3.0)
		game._toggle_vehicle()
		print("INFO bay car: driving=", game.driving != null, " at ", car.global_position)
		_check(game.driving != null, "got into the bay car")
		var y0: float = car.global_position.y
		# Turn out of the bay toward the road, then along it.
		var steer: float = signf(car.global_transform.basis.x.dot(w.bay_to_road()))
		# Out of the bay and along the inner lane for 15 s, steering at a point a few stations
		# ahead on the lane, the way a player would: a real drive, not a straight push.
		var bay_at: Vector3 = car.global_position
		var travelled := 0.0
		var last: Vector3 = car.global_position
		var lowest := INF
		for i in int(15.0 / _tick()):
			car.drive(_tick(), Vector2(_steer_to_lane(car), -1.0 if i * _tick() > 0.4 else -0.5))
			travelled += car.global_position.distance_to(last)
			last = car.global_position
			lowest = minf(lowest, car.global_position.y)
		print("INFO bay car drove the loop 15 s: travelled ", snappedf(travelled, 1.0), " m, now ", snappedf(car.global_position.distance_to(bay_at), 1.0), " m from the bay, speed ", snappedf(car.speed(), 0.1), ", lowest y ", snappedf(lowest, 0.1), " (deck ", w.Highways.loops[0].y + 0.7, ")")
		_check(travelled > 300.0 and lowest > w.Highways.loops[0].y, "the bay car drove onto the loop and along it (%d m in 15 s, never below the deck)" % travelled)
		for i in int(4.0 / _tick()):
			car.drive(_tick(), Vector2.ZERO)
		game._toggle_vehicle()
		print("INFO bay car exit: driving=", game.driving, " player=", game.player.global_position, " layer=", game.player.collision_layer)
		_check(game.driving == null, "got out of the bay car")
		phase = "hijack"
		wait = 10
		return false
	if phase == "hijack":
		wait -= 1
		if wait > 0:
			return false
		# Stand on the deck right by a highway car and take it.
		var target: Dictionary = w.highways.cars[0][3]
		game.player.global_position = target.pos + Vector3(0, 1.0, 0) + Vector3(target.dir.z, 0, -target.dir.x) * 2.5
		game.player.velocity = Vector3.ZERO
		game._toggle_vehicle()
		var taken = game.driving
		print("INFO hijack: driving=", taken != null, " truck=", taken.truck if taken else null, " starting speed=", snappedf(taken.speed(), 0.1) if taken else 0.0)
		_check(taken != null, "hijacked a highway car")
		if taken == null:
			_finish()
			return true
		for i in int(5.0 / _tick()):
			taken.drive(_tick(), Vector2(0, 1))
		for i in int(2.0 / _tick()):
			taken.drive(_tick(), Vector2.ZERO)
		game._toggle_vehicle()
		print("INFO hijack exit: driving=", game.driving, " speed when out=", snappedf(taken.speed(), 0.1), " player=", game.player.global_position)
		_check(game.driving == null, "got out of the hijacked car")
		# The train: stop it at the west station with doors open and step aboard.
		var t = w.train
		t.x = float(t.line.stations[0])
		t.dir = 1
		t.state = "wait"
		t.timer = 3.0
		t.door_open = 1.0
		phase = "board"
		wait = 20
		return false
	if phase == "board":
		wait -= 1
		if wait == 19:
			var c = w.train.carriage
			game.player.global_position = c.global_position + Vector3(0, 0.4, 0)
			game.player.velocity = Vector3.ZERO
		if wait > 0:
			return false
		ride_from = Engine.get_physics_frames()
		print("INFO boarded at west: player=", game.player.global_position, " floor=", game.player.is_on_floor(), " carriage=", w.train.carriage.global_position)
		_check(game.player.is_on_floor(), "standing in the carriage at the west station (placed there)")
		phase = "ride"
		wait = 0
		return false
	if phase == "ride":
		wait += 1
		var c = w.train.carriage
		var off: Vector3 = game.player.global_position - c.global_position
		aboard_worst = maxf(aboard_worst, Vector2(off.x, off.z).length())
		if wait % 60 == 1 and wait < 900:
			var p = game.player
			var under = null
			for k in p.get_slide_collision_count():
				var hit = p.get_slide_collision(k)
				if hit.get_normal().y > 0.7:
					under = hit.get_collider()
		if w.train.state == "wait" and w.train.x >= float(w.train.line.stations[-1]) - 0.01:
			print("INFO rode to east station in ", snappedf((Engine.get_physics_frames() - ride_from) * _tick(), 0.1), " s of physics: carriage=", c.global_position, " player=", game.player.global_position, " worst offset from carriage middle=", snappedf(aboard_worst, 0.01), " doors open=", snappedf(w.train.door_open, 0.01))
			_check(aboard_worst < 4.0, "rode to the east station aboard (worst %.2f m from the carriage middle)" % aboard_worst)
			# Step off through the south door onto the platform.
			game.player.global_position = c.global_position + Vector3(4.0, 0.4, 4.5)
			game.player.velocity = Vector3.ZERO
			phase = "off"
			wait = 30
		elif Engine.get_physics_frames() - ride_from > 90 * Engine.physics_ticks_per_second:
			print("INFO train ride TIMED OUT: state=", w.train.state, " x=", w.train.x, " player=", game.player.global_position)
			_check(false, "the train ride timed out")
			phase = "off"
			wait = 30
		return false
	if phase == "off":
		wait -= 1
		if wait > 0:
			return false
		print("INFO disembarked: player=", game.player.global_position, " on floor=", game.player.is_on_floor())
		_check(game.player.is_on_floor(), "stands on the east platform (placed there)")
		# The way down.
		var pad := Vector3((w.DESCENT_BLOCK.x + 0.5) * w.BLOCK, w.HOME_HEIGHT + 1.0, (w.DESCENT_BLOCK.y + 0.5) * w.BLOCK)
		game.player.global_position = pad
		game.player.velocity = Vector3.ZERO
		phase = "depths"
		wait = 20
		return false
	if phase == "depths":
		wait -= 1
		if wait > 0:
			return false
		print("INFO descent gate: player=", game.player.global_position, " platform 0=", w.depths.zeros[0], " in depths layer=", w.layer_at(game.player.global_position) == w.depths)
		_check(w.layer_at(game.player.global_position) == w.depths, "the descent pad takes you to the Depths")
		game.player.global_position = w.moon + Vector3(0, 2.0, 0)
		game.player.velocity = Vector3.ZERO
		phase = "moon"
		wait = 40
		return false
	if phase == "moon":
		wait -= 1
		if wait > 0:
			return false
		print("INFO moon: on_moon=", w.on_moon, " region=", w.region_name())
		_check(w.on_moon, "standing on the moon")
		_finish()
		return true
	return false
