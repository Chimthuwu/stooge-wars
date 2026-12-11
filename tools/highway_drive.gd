extends SceneTree
# Drives a full lap of each highway loop in City to Moon, with the traffic and against it,
# steering at the lane a few stations ahead the way a driver would:
#   godot --headless --path . --script res://tools/highway_drive.gd
var game: Node
var w
var frame := 0

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _tick() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.mp.bot_count = 0
		game.arena_choice = 10
		game._build_arena()
		game._start_match()
	elif frame == 40:
		w = game.sky_world
		game.game_state = "playing"
		var car = w.vehicles.drivable[0]
		game.player.global_position = car.global_position + Vector3(0, 1.0, 3.0)
		game._toggle_vehicle()
		for l in w.Highways.loops.size():
			for way in [1, -1]:
				_lap(car, l, way)
		quit()
		return true
	return false

func _lap(car, l: int, way: int) -> void:
	var loop: Dictionary = w.Highways.loops[l]
	var n: int = w.Highways.STATIONS
	var lane: float = w.Highways.LANES[2] if way > 0 else w.Highways.LANES[1]   # the middle lanes: the outer ones hold the car bay
	var k := 0
	var p: Vector2 = loop.pts[k] + (loop.norms[k] as Vector2) * lane
	var q: Vector2 = loop.pts[posmod(k + way, n)] + (loop.norms[posmod(k + way, n)] as Vector2) * lane
	var ahead := (q - p).normalized()
	car.global_position = Vector3(p.x, float(loop.y) + w.Highways.THICK * 0.5 + 0.4, p.y)
	car.rotation = Vector3(0, atan2(-ahead.x, -ahead.y), 0)
	car.velocity = Vector3.ZERO
	var travelled := 0.0
	var last: Vector3 = car.global_position
	var lowest := INF
	var slow := 0.0
	var time := 0.0
	var walls := 0
	var top := 0.0
	while travelled < float(loop.total) and time < 150.0:
		car.drive(_tick(), Vector2(_steer(car, loop, lane, way), -1.0))
		time += _tick()
		travelled += car.global_position.distance_to(last)
		last = car.global_position
		lowest = minf(lowest, car.global_position.y)
		top = maxf(top, car.speed())
		for i in car.get_slide_collision_count():
			if absf(car.get_slide_collision(i).get_normal().y) < 0.5:
				walls += 1
		slow = slow + _tick() if car.speed() < 2.0 and time > 2.0 else 0.0
		if slow > 3.0:
			break
	var done := travelled >= float(loop.total)
	print("CHECK loop %d (y %d, %d m) %s: %s, %d m in %.1f s, top %.1f m/s, wall contacts %d, lowest y %.1f (deck %.1f)" % [l + 1, loop.y, loop.total, "with the traffic" if way > 0 else "against the traffic", "FULL LAP" if done else "STOPPED at " + str(car.global_position.snappedf(0.1)), travelled, time, top, walls, lowest, float(loop.y) + w.Highways.THICK * 0.5])

func _steer(car, loop: Dictionary, lane: float, way: int) -> float:
	var at := Vector2(car.global_position.x, car.global_position.z)
	var best := 0
	var best_d := INF
	for k in w.Highways.STATIONS:
		var d: float = at.distance_to(loop.pts[k])
		if d < best_d:
			best = k
			best_d = d
	var k2: int = posmod(best + 2 * way, w.Highways.STATIONS)
	var target: Vector2 = loop.pts[k2] + (loop.norms[k2] as Vector2) * lane
	var to := (target - at).normalized()
	var right: Vector3 = car.global_transform.basis.x
	return clampf(Vector2(right.x, right.z).dot(to) * 5.0, -1.0, 1.0)
