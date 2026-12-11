extends SceneTree
# Exercises the City-to-Moon road vehicles under real physics:
#   godot --headless --path . --script res://tools/city_drive_check.gd
# hijacking a lane car, car vs truck acceleration, driving down through the tunnel,
# refusing to get out at speed, getting out safely, and ambient traffic spacing.

var game: Node
var frame := 0
var w
var closest := INF
var tunnel_low := INF

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

# move_and_slide steps by the physics tick, so the test does too.
func _tick() -> float:
	return 1.0 / Engine.physics_ticks_per_second

func _run(car, seconds: float, input: Vector2) -> void:
	for i in int(seconds / _tick()):
		car.drive(_tick(), input)

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		game.mp.bot_count = 0
		game.arena_choice = 10
		game._build_arena()
	elif frame == 4:
		game._start_match()
	elif frame > 30 and frame < 1230:
		w = game.sky_world
		# Ambient traffic: closest pair of visible lane cars, and how low the tunnel lane goes.
		var cars: Array = w.vehicles.ambient
		for i in cars.size():
			if cars[i].gone > 0.0:
				continue
			var a: Vector3 = cars[i].node.position
			if a.z < -22.0 and a.z > -34.0:
				tunnel_low = minf(tunnel_low, a.y)
			for j in range(i + 1, cars.size()):
				if cars[j].gone <= 0.0:
					closest = minf(closest, a.distance_to(cars[j].node.position))
	if frame == 1230:
		print("CHECK ambient=", w.vehicles.ambient.size(), " closest pair over 20 s=", snappedf(closest, 0.01), " tunnel lane lowest y=", tunnel_low)
		# Hijack: stand beside a lane car; it stops for you, E takes it.
		var npc: Dictionary = w.vehicles.ambient[0]
		game.player.global_position = npc.node.position + Vector3(0, 1.0, 0) + npc.node.global_transform.basis.x * 3.0
		game.player.velocity = Vector3.ZERO
	elif frame == 1240:
		game._toggle_vehicle()
		var car = game.driving
		print("CHECK hijack driving=", car != null, " truck=", car.truck if car else null, " lane car hidden=", not w.vehicles.ambient[0].node.visible, " player layer=", game.player.collision_layer)
		_run(car, 2.0, Vector2(0, -1))
		print("CHECK hijacked car speed after 2 s=", snappedf(car.speed(), 0.1), " moved to ", car.global_position)
		game._toggle_vehicle()
		print("CHECK exit at speed refused: still driving=", game.driving != null)
		_run(car, 3.0, Vector2(0, 1))
		_run(car, 1.0, Vector2.ZERO)
		game._toggle_vehicle()
		var p: Vector3 = game.player.global_position
		print("CHECK exit stopped: driving=", game.driving, " player=", p, " car=", car.global_position, " layer=", game.player.collision_layer, " gap=", snappedf(Vector2(p.x - car.global_position.x, p.z - car.global_position.z).length(), 0.01))
		# Car versus truck from rest, three seconds of full throttle on the flat.
		var test_car = w.vehicles._make_drive(Vector3(-60, 600.4, 140.0), PI * 0.5, false, Color.RED)
		var test_truck = w.vehicles._make_drive(Vector3(-60, 600.4, 84.0), PI * 0.5, true, Color.BLUE)
	elif frame == 1250:
		var test_car = w.vehicles.drivable[-2]
		var test_truck = w.vehicles.drivable[-1]
		_run(test_car, 3.0, Vector2(0, -1))
		_run(test_truck, 3.0, Vector2(0, -1))
		print("CHECK 3 s full throttle: car=", snappedf(test_car.speed(), 0.1), " m/s, truck=", snappedf(test_truck.speed(), 0.1), " m/s")
		# The tunnel: start on the east street, face west, drive down the ramp and through.
		var tunnel_car = w.vehicles._make_drive(Vector3(150, 600.4, -31.0), PI * 0.5, false, Color.GREEN)
	elif frame == 1260:
		var car = w.vehicles.drivable[-1]
		var lowest := INF
		var farthest := INF
		# Called outside the physics step, move_and_slide may cover less per call than the
		# tick suggests, so drive until the car is out (or plainly stuck), not for a set time.
		var last_x: float = car.global_position.x
		for i in 8000:
			car.drive(_tick(), Vector2(0, -0.6))
			if car.global_position.x < -150.0:
				break
			if i % 600 == 599:
				if absf(car.global_position.x - last_x) < 1.0:
					print("CHECK tunnel car STUCK at ", car.global_position)
					break
				last_x = car.global_position.x
			lowest = minf(lowest, car.global_position.y)
			farthest = minf(farthest, car.global_position.x)
		print("CHECK tunnel drive: lowest y=", snappedf(lowest, 0.01), " (deck ", 600.0 - 8.0, ") reached x=", snappedf(farthest, 0.1), " end=", car.global_position, " out on the west street=", car.global_position.y > 599.0 and car.global_position.x < -132.0)
		quit()
	return false
