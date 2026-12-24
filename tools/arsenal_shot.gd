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
	# Losing window focus pauses the match; this runs on a second screen while someone works.
	if game.game_state == "paused":
		game._overlay_primary()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
		if kind == 21:
			game.arms.forced = true
			for i in 10:
				await physics_frame
		game._fire_selected()
		if kind == 4:
			for i in 2:
				await physics_frame
		await _snap("fire", kind)
		game.arms.forced = false
		for i in 6:
			await physics_frame
		if kind in [0,1,2,4,6,7,8,9,10,11,12,13,14,21]:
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
			if kind == 21:
				for i in 8:
					await physics_frame
			await _snap("alt", kind)
	# Shrunk, then trodden on.
	game.arms.reset()
	game.mp.bot_count = 1
	game.mp.refresh()
	for i in 20:
		await physics_frame
	var victim = game.mp.bots.values()[0]
	game.selected_weapon = 0
	game._switch_weapon_model(0)
	game.camera.rotation = Vector3(-0.35, 0, 0)
	for stage in ["normal", "shrunk", "squashed"]:
		victim.bot.global_position = game.player.global_position + Vector3(0, 0, -3.2)
		victim.bot.velocity = Vector3.ZERO
		victim.bot_fire_wait = 99.0
		if stage == "shrunk":
			game.shrinking.apply(victim.id, 8.0)
		if stage == "squashed":
			game.shrinking.crush(game.mp.me(), victim.id, victim.bot)
		for i in 6:
			victim.bot_fire_wait = 99.0
			await physics_frame
		print(stage, " bot ", victim.bot.global_position, " player ", game.player.global_position, " visible ", victim.bot.is_visible_in_tree(), " scale ", victim.bot_rig.scale.x, " yaw ", game.player.rotation.y, " cam ", game.camera.rotation)
		await _snap(stage, 19)
	quit(0)
