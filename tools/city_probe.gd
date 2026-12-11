extends SceneTree
# Loads City to Moon (sky/city_world.gd, on the Tower City generator) and checks its pieces
# under real physics:
#   godot --headless --path . --script res://tools/city_probe.gd
# composition, the bounded grid, the climb's line, landmarks, highways, the bay car, a highway
# hijack, a full train ride between both stations, the descent gate and the moon.

var game: Node
var w
var frame := 0
var phase := ""
var wait := 0
var car
var ride_from := 0.0
var aboard_worst := 0.0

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

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		game.mp.bot_count = 0
		game.arena_choice = 10
		game._build_arena()
		return false
	if frame == 4:
		game._start_match()
		return false
	if frame == 60:
		w = game.sky_world
		print("CHECK world=", w.get_script().resource_path, " extends=", w.get_script().get_base_script().resource_path)
		print("CHECK critters=", w.critters, " space=", w.space, " paths=", w.paths != null, " path_chance=", w.path_chance(), " hostile=", w.hostile())
		# The bounded grid: towers by ring.
		var rings := {}
		for x in range(-12, 13):
			for z in range(-12, 13):
				var here: Dictionary = w.tower(x, z)
				if here.top > 0.0:
					var r: int = maxi(absi(x), absi(z))
					rings[r] = rings.get(r, 0) + 1
		print("CHECK towers by ring (0..12)=", rings)
		var halls := 0
		var core := 0
		for x in range(-3, 4):
			for z in range(-3, 4):
				var here: Dictionary = w.tower(x, z)
				if here.top > 0.0:
					core += 1
					if here.has("hall"):
						halls += 1
		print("CHECK core towers=", core, " of them halls=", halls)
		# The climb: how far from the moon's axis it strays below the last approach.
		var axis := Vector2(w.moon.x, w.moon.z)
		var worst := 0.0
		for step in w.climb.steps:
			if step.at.y < 1280.0:
				worst = maxf(worst, Vector2(step.at.x, step.at.z).distance_to(axis))
		print("CHECK climb steps=", w.climb.steps.size(), " start=", w.climb.steps[0].at, " moon=", w.moon, " widest from axis below 1280 m=", snappedf(worst, 0.1))
		for key in w.Landmarks.SITES:
			print("CHECK landmark ", key, " at ", w.Landmarks.SITES[key].at, " from home ", snappedf(Vector2(w.home.x, w.home.z).distance_to(w.Landmarks.SITES[key].at), 1.0))
		print("CHECK highway reach=", w.Highways.reach, " loops=", w.Highways.loops.size(), " traffic=", w.highways.cars[0].size() + w.highways.cars[1].size())
		print("CHECK pickups at start=", game.arena_info.pickups.size(), " drivable=", w.vehicles.drivable.size(), " crowd=", w.crowd.people.size())
		# Drive the bay car out onto the loop and along it.
		car = w.vehicles.drivable[0]
		game.player.global_position = car.global_position + Vector3(0, 1.0, 3.0)
		game._toggle_vehicle()
		print("CHECK bay car: driving=", game.driving != null, " at ", car.global_position)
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
		print("CHECK bay car drove the loop 15 s: travelled ", snappedf(travelled, 1.0), " m, now ", snappedf(car.global_position.distance_to(bay_at), 1.0), " m from the bay, speed ", snappedf(car.speed(), 0.1), ", lowest y ", snappedf(lowest, 0.1), " (deck ", w.Highways.loops[0].y + 0.7, ")")
		for i in int(4.0 / _tick()):
			car.drive(_tick(), Vector2.ZERO)
		game._toggle_vehicle()
		print("CHECK bay car exit: driving=", game.driving, " player=", game.player.global_position, " layer=", game.player.collision_layer)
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
		print("CHECK hijack: driving=", taken != null, " truck=", taken.truck if taken else null, " starting speed=", snappedf(taken.speed(), 0.1) if taken else 0.0)
		for i in int(5.0 / _tick()):
			taken.drive(_tick(), Vector2(0, 1))
		for i in int(2.0 / _tick()):
			taken.drive(_tick(), Vector2.ZERO)
		game._toggle_vehicle()
		print("CHECK hijack exit: driving=", game.driving, " speed when out=", snappedf(taken.speed(), 0.1), " player=", game.player.global_position)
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
		print("CHECK boarded at west: player=", game.player.global_position, " floor=", game.player.is_on_floor(), " carriage=", w.train.carriage.global_position)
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
			print("CHECK rode to east station in ", snappedf((Engine.get_physics_frames() - ride_from) * _tick(), 0.1), " s of physics: carriage=", c.global_position, " player=", game.player.global_position, " worst offset from carriage middle=", snappedf(aboard_worst, 0.01), " doors open=", snappedf(w.train.door_open, 0.01))
			# Step off through the south door onto the platform.
			game.player.global_position = c.global_position + Vector3(4.0, 0.4, 4.5)
			game.player.velocity = Vector3.ZERO
			phase = "off"
			wait = 30
		elif Engine.get_physics_frames() - ride_from > 90 * Engine.physics_ticks_per_second:
			print("CHECK train ride TIMED OUT: state=", w.train.state, " x=", w.train.x, " player=", game.player.global_position)
			phase = "off"
			wait = 30
		return false
	if phase == "off":
		wait -= 1
		if wait > 0:
			return false
		print("CHECK disembarked: player=", game.player.global_position, " on floor=", game.player.is_on_floor())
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
		print("CHECK descent gate: player=", game.player.global_position, " platform 0=", w.depths.zeros[0], " in depths layer=", w.layer_at(game.player.global_position) == w.depths)
		game.player.global_position = w.moon + Vector3(0, 2.0, 0)
		game.player.velocity = Vector3.ZERO
		phase = "moon"
		wait = 40
		return false
	if phase == "moon":
		wait -= 1
		if wait > 0:
			return false
		print("CHECK moon: on_moon=", w.on_moon, " region=", w.region_name())
		quit()
		return true
	return false
