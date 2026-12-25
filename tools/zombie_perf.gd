extends SceneTree
# Frame time in the thick of a late wave, in a real window (no pass or fail).
#   ID=vice_district WAVE=8 godot_console --path . --screen 1 --resolution 1280x720 --script res://tools/zombie_perf.gd
var g

func _initialize() -> void:
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func run() -> void:
	while g.warming: await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var z = g.zombie
	var id := OS.get_environment("ID")
	await z.start(id)
	while g.loading_match: await process_frame
	z.lives_total = 999
	for part in ["empty", "horde"]:
		if part == "horde":
			z.wave = int(OS.get_environment("WAVE")) - 1 if OS.get_environment("WAVE") != "" else 7
			z.phase = "prep"
			z.phase_left = 0.5
			var until := Time.get_ticks_msec() + 14000
			while Time.get_ticks_msec() < until:
				g.health = 100
				g.game_state = "playing"
				await process_frame
		else:
			z.phase = "prep"
			z.phase_left = 99.0
			for i in 120: await process_frame
		var times := []
		var phys := 0.0
		var last := Time.get_ticks_usec()
		var end := Time.get_ticks_msec() + 9000
		while Time.get_ticks_msec() < end:
			g.health = 100
			g.game_state = "playing"
			g.player.rotate_y(0.01)
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
			phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		var sum := 0.0
		for v in times: sum += v
		phys /= times.size()
		times.sort()
		print("PERF %s %s alive %d  %.0f fps  average %.1f ms  95th %.1f  worst %.1f  physics step %.1f ms  draws %d" % [id, part, z.actors.values().filter(func(a): return a.alive).size(), 1000.0 * times.size() / sum, sum / times.size(), times[int(times.size() * 0.95)], times[-1], phys, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
