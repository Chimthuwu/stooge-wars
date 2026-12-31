extends SceneTree
# Pictures of the fallen city, started from the menu as a player would.
#   godot --screen 1 --path . --script res://tools/ruin_shot.gd -- <folder> name:x,y,z:x,y,z ...   ("play" = the player's own view, "map" = the map)
var g
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	current_scene = g
	await process_frame
	while g.warming: await process_frame
	g.screen._open_outbreak("stooge_city")
	var t0 := Time.get_ticks_msec()
	g.zombie.start("stooge_city")
	var built := false
	var warm := false
	while g.loading_match or not g.zombie.active:
		if not built and g.built_ruined:
			built = true
			print("INFO built at ", Time.get_ticks_msec() - t0)
		if warm != g.warming:
			warm = g.warming
			print("INFO warming ", warm, " at ", Time.get_ticks_msec() - t0)
		await process_frame
	print("INFO start ms=", Time.get_ticks_msec() - t0, " residents ", g.zombie.county.residents.size(), " dressing ", g.zombie.provider.dressing.stats)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("INFO warm ms=", Time.get_ticks_msec())
	var city = g.arena_root.get_node("Metro")
	var cam := Camera3D.new()
	cam.far = 3000
	cam.fov = 75
	root.add_child(cam)
	for i in 200: await process_frame
	for arg in args.slice(1):
		g.health = 100
		var p := arg.split(":")
		if p.size() > 1:
			var a := p[1].split_floats(",")
			var b := p[2].split_floats(",")
			cam.position = Vector3(a[0], a[1], a[2])
			cam.look_at(Vector3(b[0], b[1], b[2]))
			city.eye_override = cam.position
			g.player.global_position = Vector3(a[0], maxf(a[1] - 1.6, 0.2) if a[1] < 5.0 else 0.3, a[2]) 
			g.hud_ui.visible = false
			cam.make_current()
		else:
			city.eye_override = null
			g.hud_ui.visible = true
			g.camera.make_current()
			if p[0] == "map": g.zombie.chart.open = true
		var busy := true
		for i in 260:
			g.health = 100
			await process_frame
			busy = city.tiles.any(func(t): return t.state == 1 or (t.state == 0 and city._off(t, city.eye()) < 170.0))
			if i > 150 and not busy: break
		var from := Time.get_ticks_usec()
		var frames := 0
		while Time.get_ticks_usec() - from < 1200000:
			await process_frame
			frames += 1
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args[0], p[0]], 0.9)
		print("FPS %s %.0f actors %d draws %d" % [p[0], frames / ((Time.get_ticks_usec() - from) / 1e6), g.zombie.actors.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		g.zombie.chart.open = false
		if OS.get_environment("COST") != "":
			var parts := {"actors": [g.zombie.scene], "ruin": city.tiles.filter(func(t): return t.node and t.id.begins_with("ruin")).map(func(t): return t.node), "dressing": [g.zombie.provider.dressing],
				"city": city.tiles.filter(func(t): return t.node and not t.id.begins_with("ruin")).map(func(t): return t.node), "horizon": [g.arena_root.get_node_or_null("Horizon")], "thinking": []}
			for what in parts:
				if what == "thinking": g.set_physics_process(false)
				for node in parts[what]: if node: node.visible = false
				for i in 6: await process_frame
				var began := Time.get_ticks_usec()
				var n := 0
				while Time.get_ticks_usec() - began < 900000:
					await process_frame
					n += 1
				print("FPS   without %s %.0f draws %d cpu %.1f physics %.1f" % [what, n / ((Time.get_ticks_usec() - began) / 1e6), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000])
				for node in parts[what]: if node: node.visible = true
				g.set_physics_process(true)
	quit()
