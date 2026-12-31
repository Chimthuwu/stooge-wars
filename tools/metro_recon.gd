extends SceneTree
# Looks straight down on a map and says what is in it: godot --path . --screen 1 --script res://tools/metro_recon.gd -- <out dir> <map index,...>
var game
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)
	await process_frame
	while game.warming: await process_frame
	for id in args[1].split(","):
		var map := int(id)
		game.mp.bot_count = 0
		game.arena_choice = map
		var t0 := Time.get_ticks_msec()
		game._build_arena()
		var ms := Time.get_ticks_msec() - t0
		for i in 6: await process_frame
		var tag := MapCatalog.name_of(map).replace(" ", "_").to_lower()
		var info: Dictionary = game.arena_info
		print("INFO == %d %s build=%d keys=%s" % [map, tag, ms, info.keys()])
		var box := AABB()
		var got := false
		for c: CollisionShape3D in game.arena_root.find_children("*", "CollisionShape3D", true, false):
			if not c.shape or not c.get_parent() is CollisionObject3D: continue
			var b: AABB = c.global_transform * c.shape.get_debug_mesh().get_aabb() if not c.shape is ConcavePolygonShape3D else c.global_transform * AABB(c.shape.get_faces()[0], Vector3.ZERO)
			box = box.merge(b) if got else b
			got = true
		print("INFO solid ", box)
		for child in game.arena_root.get_children():
			var meshes: Array = child.find_children("*", "GeometryInstance3D", true, false)
			var size := AABB()
			var first := true
			if child is VisualInstance3D: size = child.global_transform * child.get_aabb(); first = false
			for m: GeometryInstance3D in meshes:
				var b2: AABB = m.global_transform * m.get_aabb()
				size = b2 if first else size.merge(b2)
				first = false
			if size.size.length() > 260.0 or meshes.size() > 60: print("INFO node %s %s script=%s n=%d box=%s" % [child.name, child.get_class(), child.get_script().resource_path if child.get_script() else "", meshes.size(), size.abs()])
		game.game_state = "watching"
		game.screen.visible = false
		game.hud_ui.visible = false
		var env: Environment = game.world_environment.environment
		env.fog_enabled = false
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 1000.0 if map in [16, 17] else 620.0
		cam.far = 900
		cam.near = 1
		root.add_child(cam)
		cam.make_current()
		cam.global_position = Vector3(0, 400, 0)
		cam.rotation = Vector3(-PI * 0.5, 0, 0)
		var sun := DirectionalLight3D.new()
		root.add_child(sun)
		sun.rotation = Vector3(-1.2, 0.5, 0)
		sun.light_energy = 1.6
		for i in 14:
			cam.make_current()
			env.fog_enabled = false
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(args[0].path_join(tag + ".jpg"), 0.9)
		print("SHOT ", tag)
		cam.queue_free()
		sun.queue_free()
		game.game_state = "title"
	quit()
