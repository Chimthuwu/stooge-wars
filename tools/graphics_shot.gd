extends SceneTree
# Windowed comparison run. Pass an output folder, then optional catalog indices.
const Views := preload("res://tools/arena_shot.gd")
var game: Node
var folder: String
var maps: Array
var eye: Camera3D

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	maps = MapCatalog.arenas()
	if args.size() > 1:
		maps = []
		for arg in args.slice(1):
			maps.append(int(arg))
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	game.settings.set_preset(2)
	game.settings.apply_graphics()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	eye = Camera3D.new()
	root.add_child(eye)
	eye.fov = 78
	eye.far = 1600
	for index in maps:
		game.game_state = "title"
		game.arena_choice = index
		game.mp.bot_count = 0
		var start := Time.get_ticks_usec()
		game._build_arena()
		var build_ms := (Time.get_ticks_usec() - start) * 0.001
		game.game_state = "playing"
		for layer in game.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		game.process_mode = Node.PROCESS_MODE_DISABLED
		eye.make_current()
		var shots: Array = Views.SHOTS.get(index, [])
		if index == MapCatalog.DECK16:
			shots = [["deck_vat",Vector3(30,9,-14),Vector3(30,7,-30)],["deck_gallery",Vector3(41,15,-8),Vector3(25,10,-16)]]
		elif index == MapCatalog.DUSTBOWL:
			shots = [["dust_crossing",Vector3(-40,5,5),Vector3(20,2,-2)],["dust_west",Vector3(-246,62,70),Vector3(-60,0,-20)]]
		for view in shots:
			eye.position = view[1] + Vector3.UP * 1.45
			eye.look_at(view[2])
			game.arena_root.get_node('Watchers')._physics_process(0.016)
			var primary: bool = view == shots[0]
			for i in (36 if primary else 5):
				await RenderingServer.frame_post_draw
			if primary:
				var times: Array[float] = []
				var t := Time.get_ticks_usec()
				for i in 120:
					await RenderingServer.frame_post_draw
					var now := Time.get_ticks_usec()
					times.append((now - t) * 0.001)
					t = now
				times.sort()
				print("BENCH %s high %s build=%.1f median=%.2f p95=%.2f draws=%d videoMiB=%.1f" % [view[0],root.size,build_ms,times[60],times[113],Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
			var image := root.get_texture().get_image()
			if image.save_png(folder.path_join(view[0] + ".png")) != OK:
				quit(1)
				return
			print("SHOT ", view[0])
		game.process_mode = Node.PROCESS_MODE_INHERIT
	quit(0)
