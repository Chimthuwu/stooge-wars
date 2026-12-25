extends SceneTree
# The great eye in the sky, as a player sees it: looking up at it from the floor, zoomed in, looking
# aside, half shut and shut. Windowed: run with --screen 1.
#   godot_console --path . --screen 1 --script res://tools/sky_eye_shot.gd -- <folder> [map index]
func _initialize() -> void:
	var g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	go.call_deferred(g)
func go(g) -> void:
	var args := OS.get_cmdline_user_args()
	while g.warming: await process_frame
	for i in 5: await process_frame
	g.arena_choice = int(args[1]) if args.size() > 1 else MapCatalog.BRIDGEWORKS
	g._build_arena()
	g.game_state = "playing"
	g.screen.visible = false
	g.hud.visible = false
	var cam := Camera3D.new()
	cam.far = 4000.0
	root.add_child(cam)
	cam.make_current()
	cam.global_position = g.get_player_spawn() + Vector3.UP * 1.6
	for i in 60: await process_frame
	var watchers
	for node in g.arena_root.find_children("Watchers*", "Node3D", true, false):
		if not node.is_queued_for_deletion(): watchers = node
	if watchers == null: watchers = g.find_children("*Watchers*", "Node3D", true, false).back()
	watchers.set_physics_process(false)
	var m: ShaderMaterial = watchers.sky.material_override
	var way: Vector3 = watchers.sky_way
	for row in [["wide", 90.0, 1.0, Vector2(0.06, -0.05), -0.16], ["near", 34.0, 1.0, Vector2(0.0, 0.0), 0.0], ["aside", 34.0, 1.0, Vector2(0.22, -0.08), 0.0], ["half", 34.0, 0.45, Vector2(-0.1, -0.05), 0.0], ["shut", 34.0, 0.0, Vector2.ZERO, 0.0]]:
		cam.fov = row[1]
		cam.look_at(cam.global_position + way + Vector3.UP * float(row[4]))
		watchers.sky.global_position = cam.global_position + way * 620.0
		m.set_shader_parameter("open", row[2])
		m.set_shader_parameter("gaze", row[3])
		m.set_shader_parameter("dilate", 0.1)
		for i in 4: await process_frame
		root.get_texture().get_image().save_png("%s/eye_%s.png" % [args[0], row[0]])
	quit()
