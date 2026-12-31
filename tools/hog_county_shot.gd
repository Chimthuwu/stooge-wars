extends SceneTree
# Pictures of the Hogpocalypse county, with the frame rate at each.
#   godot --screen 1 --path . --script res://tools/hog_county_shot.gd -- <folder> [name,name]
const VIEWS := {
	"above": [Vector3(0, 620, 330), Vector3(0, 0, -230)],
	"spawn": [Vector3(0, 1.8, -230), Vector3(40, 6, -230)],
	"spawn_n": [Vector3(0, 1.8, -226), Vector3(-6, 8, -177)],
	"central": [Vector3(-20, 11.8, -171), Vector3(-60, 11, -176)],
	"west_ave": [Vector3(-152, 1.8, 0), Vector3(-222, 8, 0)],
	"west_block": [Vector3(-262, 1.8, -108), Vector3(-262, 8, -170)],
	"mercy": [Vector3(262, 1.8, -150), Vector3(230, 9, -182)],
	"mill": [Vector3(-262, 1.8, -440), Vector3(-310, 6, -505)],
	"eastgate": [Vector3(362, 1.8, -280), Vector3(400, 10, -200)],
	"salt": [Vector3(20, 1.8, -610), Vector3(160, 6, -612)],
	"lake": [Vector3(60, 1.8, 186), Vector3(90, 5, 236)],
	"skyline": [Vector3(258, 37, -198), Vector3(346, 12, -234)],
}
var extra := {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var only: Array = Array(args[1].split(",")) if args.size() > 1 else []
	var g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	current_scene = g
	await process_frame
	while g.warming: await process_frame
	g.screen._open_outbreak("hogpocalypse")
	var began := Time.get_ticks_msec()
	g.screen.find_child("enter_outbreak", true, false).pressed.emit()
	while g.loading_match or not g.zombie.active: await physics_frame
	print("BUILD ms=", Time.get_ticks_msec() - began)
	for i in 60: await physics_frame
	var cam := Camera3D.new()
	cam.fov = 78
	cam.far = 2400
	root.add_child(cam)
	cam.make_current()
	for child in g.get_children():
		if child is CanvasLayer: child.visible = false
	g.hud_ui.visible = false
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var views := VIEWS.duplicate()
	var plan = load("res://vault/hog_blocks.gd").get_script_constant_map().get("LOOKS", {})
	views.merge(plan)
	for name in views:
		if not only.is_empty() and not only.any(func(o): return name.begins_with(o)): continue
		var at: Vector3 = views[name][0]
		g.health = 100
		g.player.global_position = Vector3(at.x, minf(at.y, 30.0) + 0.2, at.z)
		g.player.velocity = Vector3.ZERO
		cam.position = at
		cam.look_at(views[name][1])
		for i in 20: await process_frame
		var t0 := Time.get_ticks_usec()
		for i in 25: await process_frame
		var fps := 25.0e6 / (Time.get_ticks_usec() - t0)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(args[0].path_join(name + ".jpg"), 0.9)
		print("SHOT %s fps %.0f draws %d" % [name, fps, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
