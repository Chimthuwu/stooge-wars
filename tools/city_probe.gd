extends SceneTree
# Loads the City-to-Moon world and exercises the lift, car, train, moon and depths hand-off.
#   godot --headless --path . --script res://tools/city_probe.gd

var game: Node
var frame := 0
var started := false
var train_from := Vector3.ZERO

func _initialize() -> void:
	var scene: PackedScene = load("res://Main.tscn")
	game = scene.instantiate()
	root.add_child(game)
	game.arena_choice = 10

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		game.mp.bot_count = 0
		game.arena_choice = 10
		game._build_arena()
		return false
	if frame == 4:
		game._start_match()
		started = true
		return false
	if frame == 60 and started:
		var w = game.sky_world
		print("world=", w.get_script().resource_path, " player=", game.player.global_position)
		print("lifts=", w.lifts.size(), " traffic=", w.traffic.size(), " vehicles=", w.vehicles.drivable.size())
		print("train=", w.train != null, " crowd=", w.crowd.people.size())
		print("critters=", w.critters, " paths=", w.paths, " space=", w.space)
		print("climb steps=", w.climb.steps.size(), " first=", w.climb.steps[0].at, " last=", w.climb.steps[-1].at)
		print("pickups=", game.arena_info.get("pickups", []).size(), " children=", w.get_child_count())
		return false
	if frame == 120 and started:
		var w = game.sky_world
		var car = w.vehicles.drivable[0]
		game.player.global_position = car.global_position + Vector3(3, 1, 0)
		game._toggle_vehicle()
		print("car enter driving=", game.driving != null, " player=", game.player.global_position)
		for i in 90:
			car.drive(1.0 / 120.0, Vector2(0, -1))
		print("car after drive=", car.global_position, " speed=", car.velocity.length())
		game._toggle_vehicle()
		print("car exit at speed refused=", game.driving != null)
		for i in 240:
			car.drive(1.0 / 60.0, Vector2.ZERO)
		game._toggle_vehicle()
		print("car exit driving=", game.driving, " player=", game.player.global_position)
		# Stop the train mid-track, board it, then let it depart.
		w.train.x = -80.0
		w.train.state = "wait"
		w.train.timer = 100.0
		w.train.door_open = 1.0
		return false
	if frame == 124 and started:
		var w = game.sky_world
		var c = w.train.carriage
		game.player.global_position = c.global_position + Vector3(0, 0.3, 0)
		game.player.velocity = Vector3.ZERO
		return false
	if frame == 130 and started:
		var w = game.sky_world
		w.train.timer = 0.0
		train_from = w.train.carriage.global_position
		return false
	if frame >= 180 and frame <= 720 and frame % 60 == 0 and started:
		var w = game.sky_world
		var c = w.train.carriage
		print("t", frame, " player=", game.player.global_position, " floor=", game.player.is_on_floor(), " pvel=", game.player.get_platform_velocity(), " pfl=", game.player.platform_floor_layers, " mask=", game.player.collision_mask, " car=", c.global_position, " layer=", c.collision_layer)
	if frame == 720 and started:
		var w = game.sky_world
		var c = w.train.carriage
		print("train carriage=", c.global_position, " player=", game.player.global_position, " dx=", game.player.global_position.x - c.global_position.x)
		print("train moved=", c.global_position.x - train_from.x, " state=", w.train.state)
		# Moon arrival.
		game.player.global_position = w.moon + Vector3(0, 2.0, 0)
		game.player.velocity = Vector3.ZERO
		return false
	if frame == 760 and started:
		var w = game.sky_world
		print("moon on_moon=", w.on_moon, " player=", game.player.global_position, " moon=", w.moon)
		# Depths connection.
		game.player.global_position = Vector3(56, 600, 0)
		game.player.velocity = Vector3.ZERO
		return false
	if frame == 1960 and started:
		var w = game.sky_world
		print("depths player=", game.player.global_position, " layer=", w.layer_at(game.player.global_position), " depths=", w.depths)
		quit()
		return true
	return false
