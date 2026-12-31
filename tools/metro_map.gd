extends SceneTree
# Looks at the baked city. From above, straight down with a grid:
#   godot --screen 1 --path . --script res://tools/metro_map.gd -- <folder> map x,z,size[,name] ...
# or from a place towards another, with the frame rate:   -- <folder> view name:x,y,z:x,y,z[:hour] ...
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
	g.mp.bot_count = 0
	g.mp.env_time = int(OS.get_environment("TIME"))
	g.arena_choice = 20
	g._apply_arena_grade(20)
	var t0 := Time.get_ticks_msec()
	g._build_arena()
	print("BUILD ms=", Time.get_ticks_msec() - t0)
	var city = g.arena_root.get_node("Metro")
	for child in g.get_children():
		if child is CanvasLayer: child.visible = false
	g.hud_ui.visible = false
	var cam := Camera3D.new()
	cam.far = 5000
	root.add_child(cam)
	cam.make_current()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var from_above: bool = args[1] == "map"
	g.game_state = "watching"
	g.screen.visible = false
	if from_above:
		await process_frame
		await process_frame
		for far in ["Horizon", "Watchers"]:
			var node = g.arena_root.get_node_or_null(far)
			print("INFO ", far, " ", node)
			if node: node.queue_free()
	for i in range(2, args.size()):
		var name := ""
		if from_above:
			var p := args[i].split(",")
			var at := Vector3(float(p[0]), 0, float(p[1]))
			name = p[3] if p.size() > 3 else "map%d" % i
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = float(p[2])
			cam.position = at + Vector3.UP * 500
			cam.rotation = Vector3(-PI / 2, 0, 0)
			city.eye_override = Vector3(-99999, 0, 0)
			for t in 30:
				cam.make_current()
				await process_frame
			g.world_environment.environment.fog_enabled = false
		else:
			var p := args[i].split(":")
			name = p[0]
			var a := p[1].split_floats(",")
			var b := p[2].split_floats(",")
			var at := Vector3(a[0], a[1], a[2])
			if p.size() > 3: g.mp.match_clock = float(p[3])
			cam.fov = 78
			cam.position = at
			cam.look_at(Vector3(b[0], b[1], b[2]))
			g.player.global_position = at + Vector3(0, 0.1 - minf(at.y, 1.6), 0)
			g.player.velocity = Vector3.ZERO
			city.eye_override = at
			for t in 400:
				cam.make_current()
				await process_frame
				if t > 25 and not city.tiles.any(func(k): return k.state == 1 or k.state == 0 and city._off(k, at) < city.NEAR): break
			for t in 60: await process_frame
			var t1 := Time.get_ticks_usec()
			for t in 25: await process_frame
			print("FPS %s %.0f draws %d tris %d" % [name, 25.0e6 / (Time.get_ticks_usec() - t1), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		if OS.get_environment("COST") != "" and not from_above:
			var stages := {"no shadow": func(): g.arena_key_light.shadow_enabled = false,
				"no trains": func():
					for t in city.trains: t.visible = false,
				"no people": func():
					for t in city.tiles:
						if t.crowd: t.crowd.visible = false,
				"no cars": func():
					for q in ["CivilTraffic", "Vehicles"]:
						var node = g.arena_root.get_node_or_null(q)
						if node: node.visible = false,
				"no near": func():
					for t in city.tiles:
						if t.node: t.node.visible = false,
				"no far": func():
					for t in city.tiles:
						if t.far: t.far.visible = false}
			for what in stages:
				stages[what].call()
				for t in 8: await process_frame
				var t2 := Time.get_ticks_usec()
				for t in 25: await process_frame
				print("FPS   %s: %.0f draws %d cpu %.1f phys %.1f" % [what, 25.0e6 / (Time.get_ticks_usec() - t2), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000])
			g.arena_key_light.shadow_enabled = true
			for t in city.tiles:
				for part in [t.node, t.far, t.crowd]:
					if part: part.visible = true
		cam.make_current()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(args[0].path_join(name + ".jpg"), 0.9)
		print("SHOT ", name)
	quit()
