extends SceneTree
# Stage the actual bot and pickup builders together, then exercise both triggers.
var game: Node
var folder: String

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _snap(label: String, kind: int) -> void:
	await RenderingServer.frame_post_draw
	var path := folder.path_join("%s_%02d.png" % [label, kind])
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
	print("SHOT ", path)

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	game.arena_choice = 0
	game.mp.bot_count = 1
	game._build_arena()
	game.mp.refresh()
	game._start_match()
	game.game_state = "playing"
	for i in 40:
		await physics_frame
	var bot = game.mp.bots.values()[0]
	var eye := Camera3D.new()
	root.add_child(eye)
	var at := Vector3(34, 0.06, 30)
	eye.position = at + Vector3(2.3, 1.4, -1.3)
	eye.look_at(at + Vector3(0, 1.07, -0.55))
	eye.make_current()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	bot.bot.global_position = at
	bot.bot.rotation = Vector3.ZERO
	game.hud.visible = false
	for kind in game.WEAPON_NAMES.size():
		bot._hold(kind)
		var item := Node3D.new()
		root.add_child(item)
		item.position = at + Vector3(0, 1.02, -1.58)
		if kind > 0:
			game._weapon_art(item, kind)
		await _snap("held", kind)
		item.queue_free()
	eye.queue_free()
	game.camera.make_current()
	game.hud.visible = true
	game.process_mode = Node.PROCESS_MODE_INHERIT
	game.mp.bot_count = 0
	game.mp.refresh()
	game.player.global_position = at
	game.player.rotation = Vector3.ZERO
	game.camera.rotation = Vector3.ZERO
	for kind in game.WEAPON_NAMES.size():
		game.owned[kind] = true
		game.ammo[kind] = -1
		game.selected_weapon = kind
		game._switch_weapon_model(kind)
		for i in 18:
			await physics_frame
		game._fire_selected()
		await _snap("fire", kind)
		for i in 6:
			await physics_frame
		if kind in [0,1,2,4,6,7,8,9,10,11,12,13,14]:
			game.fire_wait = 0
			game.rocket_wait = 0
			game.flak_wait = 0
			game.laser_wait = 0
			game.extras.waits.fill(0.0)
			if kind == 4:
				game.laser_charge = 1.0
				game._laser_alt_release()
			else:
				game._fire_alt_selected()
			await _snap("alt", kind)
	quit(0)
