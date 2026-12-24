extends SceneTree
# Frames of what leaves each gun, a few steps after the trigger, in a real window:
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/shot_art_shot.gd -- <folder> [gun numbers...]
var game: Node
var folder := "user://shotart"
var guns: Array = [17, 16, 2, 10, 12, 8, 11, 9, 5, 6, 15, 1, 3, 7, 18, 13]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	if args.size() > 1:
		guns = Array(args.slice(1)).map(func(a): return int(a))
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _resume() -> void:
	# Losing window focus pauses the match; this runs on a second screen while someone works.
	if game.game_state == "paused":
		game._overlay_primary()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _steps(count: int) -> void:
	for i in count:
		_resume()
		await physics_frame

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	game.arena_choice = 0
	game.mp.bot_count = 0
	game._build_arena()
	game.mp.refresh()
	game._start_match()
	game.game_state = "playing"
	await _steps(40)
	game.player.global_position = Vector3(34, 0.06, 30)
	game.player.rotation = Vector3.ZERO
	for kind in guns:
		game.camera.rotation = Vector3(-0.06, 0, 0)
		game.owned[kind] = true
		game.ammo[kind] = -1
		game.selected_weapon = kind
		game.target_weapon = kind
		game.switch_state = game.SwitchState.NONE
		game._switch_weapon_model(kind)
		await _steps(40)
		var frames := [3, 9, 18]
		var shown := 0
		for i in frames.size():
			var until: int = frames[i] - shown
			for s in until:
				_resume()
				# The held weapons keep their fuel coming; the rest fire once.
				if (shown == 0 and s == 0) or kind in [17, 5, 6]:
					game.extras.waits.fill(0.0)
					game.flak_wait = 0.0
					game.rocket_wait = 0.0
					game.sniper_wait = 0.0
					game._fire_selected()
				await physics_frame
			shown = frames[i]
			await RenderingServer.frame_post_draw
			var path := folder.path_join("shot_%02d_%d.png" % [kind, i])
			root.get_texture().get_image().save_png(path)
		# From beside the shooter as well: a jet and a spray read very differently side on.
		if kind in [17, 16, 1]:
			var side := Camera3D.new()
			root.add_child(side)
			var from: Vector3 = game.camera.global_position
			side.position = from + Vector3(8.0, 0.8, -3.0)
			side.look_at(from + Vector3(0, -0.2, -3.5))
			side.make_current()
			for s in 22:
				_resume()
				if s == 0 or kind == 17:
					game.extras.waits.fill(0.0)
					game.rocket_wait = 0.0
					game._fire_selected()
				await physics_frame
				if s == (20 if kind == 17 else 5):
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(folder.path_join("side_%02d.png" % kind))
			side.queue_free()
			game.camera.make_current()
		print("SHOT ", kind)
		await _steps(120)
	quit(0)
