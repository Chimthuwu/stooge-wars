extends SceneTree
# Run with a disposable APPDATA. Exercises the keyboard binding via the viewport.
var g
var failures := 0
func _initialize():
	run.call_deferred()

func check(value: bool, label: String):
	if not value: failures += 1
	print("PASS " if value else "FAIL ",label)

func press(echo := false):
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F8
	key.keycode = KEY_F8
	key.pressed = true
	key.echo = echo
	root.push_input(key)
	key = key.duplicate()
	key.echo = false
	key.pressed = false
	root.push_input(key)

func run():
	g = load("res://Main.tscn").instantiate()
	root.add_child(g)
	while g.warming or g.game_state!="title": await process_frame
	await process_frame
	g.menu_city = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/storm"))
	g.mp.bot_count = 0
	g.set_retro_profile(0)
	for id in [MapCatalog.FOGBOUND,MapCatalog.FOUNDRY]:
		g._choose_arena(id)
		await g._start_match()
		for n in 5: await physics_frame
		var fog: float = g.world_environment.environment.fog_density
		var build: int = g.arena_builds
		if id == MapCatalog.FOGBOUND:
			g.player.position = Vector3(7,0.2,1)
			g.player.rotation.y = 0.785
		for i in 5:
			if i>0:
				press()
				press(true)
			for n in 6: await process_frame
			check(g.settings.retro_preset==i%4 and is_instance_valid(g.retro_layer)==(i%4!=0),"%s profile %d" % [id,i])
			if i>0:
				var cfg := ConfigFile.new()
				check(cfg.load("user://settings.cfg")==OK and cfg.get_value("graphics","retro_preset",-1)==i%4 and cfg.get_value("graphics","retro",-1)==g.Retro.MASKS[i%4],"preset and flags saved")
			if DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.save_png("res://.godot/storm/retro%d_%d.png"%[id,i])
		check(g.arena_builds==build and is_equal_approx(fog,g.world_environment.environment.fog_density) and is_equal_approx(root.scaling_3d_scale,g.settings.render_scale),"round trip restores render state in place")
		g._go_to_menu()
	print("RESULT retro_cycle failed=",failures)
	quit(1 if failures else 0)
