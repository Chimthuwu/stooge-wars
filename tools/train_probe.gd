extends SceneTree
# Temporary: board the stopped train, depart, and check the player rides it.

var game: Node
var frame := 0
var started := false

func _initialize() -> void:
	var scene: PackedScene = load("res://Main.tscn")
	game = scene.instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		game.mp.bot_count = 0
		game.arena_choice = game.CITY
		game._build_arena()
		return false
	if frame == 4:
		game._start_match()
		started = true
		return false
	if frame == 60 and started:
		var w = game.sky_world
		w.train.x = -80.0
		w.train.state = "wait"
		w.train.timer = 100.0
		w.train.door_open = 1.0
		return false
	if frame == 64 and started:
		var w = game.sky_world
		var c = w.train.carriage
		game.player.global_position = c.global_position + Vector3(0, 0.3, 0)
		game.player.velocity = Vector3.ZERO
		print("boarded player=", game.player.global_position, " car=", c.global_position)
		return false
	if frame == 80 and started:
		var w = game.sky_world
		w.train.timer = 0.0
		print("depart player=", game.player.global_position, " car=", w.train.carriage.global_position, " floor=", game.player.is_on_floor())
		return false
	if frame >= 90 and frame <= 300 and frame % 30 == 0 and started:
		var w = game.sky_world
		var c = w.train.carriage
		print("f", frame, " player=", game.player.global_position, " car=", c.global_position, " dx=", game.player.global_position.x - c.global_position.x, " floor=", game.player.is_on_floor(), " pvel=", game.player.get_platform_velocity())
		return false
	if frame == 300 and started:
		var w = game.sky_world
		var c = w.train.carriage
		print("end player=", game.player.global_position, " car=", c.global_position, " dx=", game.player.global_position.x - c.global_position.x, " floor=", game.player.is_on_floor())
		quit()
		return true
	return false
