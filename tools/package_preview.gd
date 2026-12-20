extends SceneTree
const Package = preload("res://vault/package.gd")

func _initialize():
	run.call_deferred()

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[1].get_extension()!="png" or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var data := Package.read_package(args[0])
	if data.is_empty():
		quit(1)
		return
	var room := Node3D.new()
	root.add_child(room)
	Package.build(room,data)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55,-30,0)
	light.shadow_enabled = true
	room.add_child(light)
	var camera := Camera3D.new()
	room.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 90
	camera.position = Vector3(36,70,64)
	camera.look_at(Vector3.ZERO)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	quit(root.get_texture().get_image().save_png(args[1]))
