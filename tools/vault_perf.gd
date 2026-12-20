extends SceneTree

func _initialize():
	run.call_deferred()

func stats(samples):
	samples.sort()
	var result := []
	for p in [0.5, 0.95, 0.99, 1.0]:
		result.append(samples[ceili(samples.size() * p) - 1])
	return result

func run():
	var path := "user://settings.cfg"
	var existed := FileAccess.file_exists(path)
	var previous := FileAccess.get_file_as_bytes(path) if existed else PackedByteArray()
	var g = load("res://Main.tscn").instantiate()
	root.add_child(g)
	while g.warming: await process_frame
	print("WARMED")
	var times := []
	var builds: int = g.arena_builds
	for i in 30:
		await process_frame
		var start := Time.get_ticks_usec()
		g._choose_arena(MapCatalog.VAULT.keys()[i % MapCatalog.VAULT.size()] if "vault" in OS.get_cmdline_user_args() else [MapCatalog.VICE_DISTRICT,MapCatalog.BRIDGEWORKS][i % 2])
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec() - start) / 1000.0)
	print("BROWSE ", stats(times), " builds ", g.arena_builds - builds, " size ", root.size)
	g.mp.configure(false, 3, g.mp.skill)
	g.mp.vehicles_on = true
	for id in (MapCatalog.VAULT.keys()+[MapCatalog.ORBITAL_SIEGE,MapCatalog.VICE_DISTRICT] if "vault" in OS.get_cmdline_user_args() else [10,0,10,0]):
		seed(8128)
		g._choose_arena(id)
		await process_frame
		builds = g.arena_builds
		var start := Time.get_ticks_msec()
		await g._start_match()
		var ready := Time.get_ticks_msec()
		await RenderingServer.frame_post_draw
		print("PLAY ", id, " ready ", ready-start, " draw ", Time.get_ticks_msec()-ready, " builds ", g.arena_builds-builds)
		times.clear()
		var last := Time.get_ticks_usec()
		var lights := []
		Input.action_press("move_forward")
		for i in 180:
			g.player.rotation.y += 0.012
			if i in [10,40,70,100]: g.flashlight.visible = not g.flashlight.visible
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now-last)/1000.0)
			if i in [10,70]: lights.append(times.back())
			last = now
		Input.action_release("move_forward")
		print("FRAMES ", id, " ", stats(times), " light ", lights, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " MB ", OS.get_static_memory_usage()/1048576)
		g._go_to_menu()
		await process_frame
	if existed:
		var out := FileAccess.open(path,FileAccess.WRITE)
		out.store_buffer(previous)
		out.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()
