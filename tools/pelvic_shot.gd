extends SceneTree
# Studio close-ups of the optional adult pelvic and glute detail, in a real window:
#   godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/pelvic_shot.gd -- <output folder>
# Files: front.png and rear.png. The model and materials are the ones built by the game.

const Fighter = preload("res://fighter.gd")
const SETTLE_FRAMES := 12

var view: SubViewport
var camera: Camera3D
var stage: Node3D
var folder := "user://pelvicshots"
var jobs := [["front", 0.0], ["rear", PI]]
var settle := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = ProjectSettings.globalize_path(args[0] if not args.is_empty() else folder)
	DirAccess.make_dir_recursive_absolute(folder)
	view = SubViewport.new()
	view.size = Vector2i(1000, 1000)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.075, 0.08, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.60, 0.64)
	env.ambient_light_energy = 1.1
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	stage = Node3D.new()
	view.add_child(stage)
	camera = Camera3D.new()
	view.add_child(camera)
	for spec in [
		[Vector3(-0.65, -0.35, -0.2), 1.0, Color(1.0, 0.91, 0.84)],
		[Vector3(0.55, 1.8, 0.35), 0.8, Color(0.78, 0.84, 1.0)],
		[Vector3(0.4, -0.25, 2.2), 0.3, Color(0.82, 0.86, 1.0)]]:
		var light := DirectionalLight3D.new()
		light.rotation = spec[0]
		light.light_energy = spec[1]
		light.light_color = spec[2]
		view.add_child(light)

func _build(turn: float) -> void:
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	var look := Fighter.default_look()
	look[0] = 9
	look[1] = 13
	look[6] = 4
	look[16] = 11
	look[17] = 8
	look[18] = 5
	look[19] = 0
	look[22] = 5
	look[50] = 1
	look[51] = 0
	look[52] = 0
	look[32] = 0
	look = Fighter.clean(look)
	var at := Node3D.new()
	at.rotation.y = turn
	stage.add_child(at)
	var parts := Fighter.build(at, look, null, true)
	for mesh in at.find_children("*", "MeshInstance3D", true, false):
		mesh.visible = mesh == parts.anatomy
	camera.position = Vector3(0, 0.75, -0.75)
	camera.rotation = Vector3(-0.035, PI, 0)
	camera.fov = 30.0

func _process(_delta: float) -> bool:
	if jobs.is_empty():
		quit()
		return true
	if settle == 0:
		_build(jobs[0][1])
	settle += 1
	if settle < SETTLE_FRAMES:
		return false
	RenderingServer.force_draw(false)
	var job: Array = jobs.pop_front()
	var path := folder.path_join(job[0] + ".png")
	var error := view.get_texture().get_image().save_png(path)
	print(path, " save=", error)
	settle = 0
	return false
