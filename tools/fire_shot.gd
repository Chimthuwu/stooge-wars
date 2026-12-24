extends SceneTree
# Pictures of bots burning, and of your own fire in first person:
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/fire_shot.gd -- <folder>
var game: Node
var folder := "user://fire"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _steps(count: int, bots: Array = [], at: Array = []) -> void:
	for i in count:
		if game.game_state == "paused":   # another window has the focus
			game._overlay_primary()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		for k in bots.size():
			bots[k].bot.global_position = at[k]
			bots[k].bot.velocity = Vector3.ZERO
			bots[k].bot_fire_wait = 99.0
			bots[k].bot.set_meta("health", 100)
		await physics_frame

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name + ".png"))

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	game.arena_choice = 0
	game.mp.bot_count = 2
	game._build_arena()
	game.mp.refresh()
	game._start_match()
	game.game_state = "playing"
	await _steps(40)
	game.player.global_position = Vector3(34, 0.06, 30)
	game.player.rotation = Vector3.ZERO
	game.camera.rotation = Vector3(-0.15, 0, 0)
	var bots: Array = game.mp.bots.values()
	var at := [Vector3(33.4, 0.06, 26.0), Vector3(34.5, 0.06, 26.0)]
	await _steps(30, bots, at)
	game.burning.ignite(bots[0].bot, game.mp.me())
	await _steps(45, bots, at)
	await _snap("burning_bots")
	game.burning.reset()
	game.burning.ignite(game.player, game.mp.me())
	await _steps(30, bots, at)
	await _snap("you_alight")
	quit(0)
