extends SceneTree
# Close-ups of the female undergarments, in a real window (diagnostic, no pass/fail):
#   godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/undergarment_shot.gd -- <output folder>
# One body (feminine, bare outer top and bottom, so only the undergarment shows), framed on the hips,
# for every UNDER_BOTTOMS style from front, side and rear, then every UNDER_TOPS style (t<top index>_<view>.png).

const Fighter = preload("res://fighter.gd")

const STYLES := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
const TOPS := [1, 2, 3, 4]   # undergarment tops, bottom left bare
const VIEWS := {"front": 0.0, "side": PI * 0.5, "rear": PI}
const SETTLE_FRAMES := 6

var view: SubViewport
var camera: Camera3D
var stage: Node3D
var folder := "user://undergarments"
var jobs: Array = []
var settle := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = ProjectSettings.globalize_path(args[0] if not args.is_empty() else folder)
	DirAccess.make_dir_recursive_absolute(folder)
	view = SubViewport.new()
	view.size = Vector2i(900, 900)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.105, 0.11, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.ambient_light_energy = 1.0
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	stage = Node3D.new()
	view.add_child(stage)
	camera = Camera3D.new()
	view.add_child(camera)
	for spec in [[Vector3(-0.7, -0.5, 0), 1.5, Color(1.0, 0.95, 0.88)],
		[Vector3(-0.2, 2.6, 0), 1.0, Color(0.8, 0.82, 0.95)],
		[Vector3(0.1, -0.4, 2.4), 0.8, Color(1.0, 0.35, 0.6)]]:
		var light := DirectionalLight3D.new()
		light.rotation = spec[0]
		light.light_energy = spec[1]
		light.light_color = spec[2]
		view.add_child(light)
	for style in STYLES:
		for name in VIEWS.keys():
			jobs.append([style, name, 0])
	for top in TOPS:
		for name in VIEWS.keys():
			jobs.append([0, name, top])

func _build(style: int, turn: float, top_style := 0) -> void:
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	var look := Fighter.default_look()
	look[0] = 9        # the feminine body
	look[6] = 4        # a curvy figure, so the hips have a shape to fit
	look[1] = 13       # the bare face
	look[16] = 11      # outer top: BARE
	look[17] = 8       # outer bottom: BARE
	look[51] = top_style # the undergarment top under test (0 for none)
	look[52] = style   # the undergarment bottom under test
	look = Fighter.clean(look)
	var at := Node3D.new()
	at.rotation.y = turn
	stage.add_child(at)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Fighter.glow_of(look)
	paint.emission_enabled = true
	paint.emission = paint.albedo_color
	paint.emission_energy_multiplier = 1.0
	Fighter.build(at, look, paint, false)
	# Framed on the hips and the top of the thighs, a little above the middle.
	camera.position = Vector3(0, 0.95, -1.9)
	camera.rotation = Vector3(-0.12, PI, 0)
	camera.fov = 30.0

func _process(_delta: float) -> bool:
	if jobs.is_empty():
		quit()
		return true
	if settle == 0:
		var job: Array = jobs[0]
		_build(job[0], VIEWS[job[1]], job[2])
	settle += 1
	if settle < SETTLE_FRAMES:
		return false
	RenderingServer.force_draw(false)
	var job: Array = jobs.pop_front()
	var path := folder.path_join(("t%d_%s.png" % [job[2], job[1]]) if job[2] > 0 else ("%d_%s.png" % [job[0], job[1]]))
	view.get_texture().get_image().save_png(path)
	print(path)
	settle = 0
	return false
