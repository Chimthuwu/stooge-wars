extends SceneTree
# Renders one saved character (the "fighter" array in a settings file) close up, in a real window
# (diagnostic, no pass/fail). Front, side and rear, framed on the torso and hips:
#   godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/look_shot.gd -- <settings.cfg> <output folder>
# Files: <output folder>/saved_<view>.png. It reads the look exactly as the game does (Fighter.clean).

const Fighter = preload("res://fighter.gd")

const VIEWS := {"front": 0.0, "side": PI * 0.5, "rear": PI}
const SETTLE_FRAMES := 6

var view: SubViewport
var camera: Camera3D
var stage: Node3D
var jobs: Array = []
var settle := 0
var folder := "user://lookshots"
var adult := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var look := Fighter.default_look()
	if args.size() >= 1:
		var cfg := ConfigFile.new()
		if cfg.load(args[0]) == OK:
			adult = cfg.get_value("display", "adult_detail", false) == true
			var saved = cfg.get_value("look", "fighter", null)
			if saved is Array and saved.size() > 0:
				look = Array(saved)
	look = Fighter.clean(look)
	folder = ProjectSettings.globalize_path(args[1] if args.size() >= 2 else folder)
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
	for name in VIEWS.keys():
		jobs.append([name, look])

func _build(turn: float, look: Array) -> void:
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	var at := Node3D.new()
	at.rotation.y = turn
	stage.add_child(at)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Fighter.glow_of(look)
	paint.emission_enabled = true
	paint.emission = paint.albedo_color
	paint.emission_energy_multiplier = 1.0
	Fighter.build(at, look, paint, adult)
	# Framed on the chest and hips, the height of the bust and the waistband.
	camera.position = Vector3(0, 1.2, -2.0)
	camera.rotation = Vector3(-0.08, PI, 0)
	camera.fov = 30.0

func _process(_delta: float) -> bool:
	if jobs.is_empty():
		quit()
		return true
	if settle == 0:
		var job: Array = jobs[0]
		_build(VIEWS[job[0]], job[1])
	settle += 1
	if settle < SETTLE_FRAMES:
		return false
	RenderingServer.force_draw(false)
	var job: Array = jobs.pop_front()
	var path := folder.path_join("saved_%s.png" % job[0])
	view.get_texture().get_image().save_png(path)
	print(path)
	settle = 0
	return false
