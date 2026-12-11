extends SceneTree
# Renders each UT arena from a few places so the layout can actually be looked at.
#   godot --path . --script res://tools/ut_shot.gd -- <output folder>
# Not headless: it needs a real renderer to make the pictures.

const UTLevels := preload("res://ut_levels.gd")
const TextureFactory := preload("res://texture_factory.gd")

var shots: Array = []      # [choice, camera position, look-at, name]
var index := 0
var settle := 0
var arena: Node3D
var camera: Camera3D
var environment: Environment
var key_light: DirectionalLight3D
var sky_material: PanoramaSkyMaterial
var folder := "."

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else "user://shots"
	DirAccess.make_dir_recursive_absolute(folder)

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_material = PanoramaSkyMaterial.new()
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 1.05
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.2
	environment.fog_enabled = true
	environment.fog_sky_affect = 0.15
	environment.glow_enabled = true
	environment.glow_intensity = 0.24
	environment.glow_hdr_threshold = 1.25

	var world := WorldEnvironment.new()
	world.environment = environment
	root.add_child(world)

	key_light = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-52, -28, 0)
	key_light.light_energy = 1.3
	root.add_child(key_light)

	camera = Camera3D.new()
	camera.fov = 74.0
	camera.near = 0.06
	camera.far = 480.0
	root.add_child(camera)

	shots = ([
		[UTLevels.FACE, Vector3(0, 3.0, 8), Vector3(0, 11, 50), "face_low"],
		[UTLevels.FACE, Vector3(0, 16.5, -2), Vector3(0, 16, 48), "face_bridge"],
		[UTLevels.FACE, Vector3(-6, 21.6, 30), Vector3(4, 20, 44), "face_balcony"],
		[UTLevels.FACE, Vector3(0, 3.0, 58), Vector3(0, 2, 82), "face_flag"],
		[UTLevels.FACE, Vector3(0, 22.0, 92), Vector3(0, 18, 60), "face_roof"],
		[UTLevels.FACE, Vector3(46, 34, -52), Vector3(0, 12, 0), "face_wide"],
		[UTLevels.DECK, Vector3(-36, 2.6, -18), Vector3(2, -2.5, 0), "deck_sump"],
		[UTLevels.DECK, Vector3(0, 8.4, 16), Vector3(0, 7, -22), "deck_bridge"],
		[UTLevels.DECK, Vector3(0, 15.2, -14), Vector3(-6, 0, 2), "deck_gantry"],
		[UTLevels.DECK, Vector3(-37, 2.5, 7), Vector3(-36, 1.2, 3), "deck_rocket"],
		[UTLevels.DECK, Vector3(24, 3.0, 12), Vector3(33, -2, 20), "deck_pool"],
		[UTLevels.DECK, Vector3(52, 26, -46), Vector3(0, 6, 0), "deck_wide"],
		[UTLevels.PHOBOS, Vector3(0, 8.5, 12), Vector3(0, -2, 0), "phobos_well"],
		[UTLevels.PHOBOS, Vector3(10, 4.0, 10), Vector3(-8, 0, -8), "phobos_core"],
		[UTLevels.PHOBOS, Vector3(-27, 9.4, 12), Vector3(4, 3, -4), "phobos_ring"],
		[UTLevels.PHOBOS, Vector3(-25, 14.0, 25), Vector3(-37, 9, 25), "phobos_tower"],
		[UTLevels.PHOBOS, Vector3(0, 16.0, 30), Vector3(0, 10, 0), "phobos_roof"],
		[UTLevels.PHOBOS, Vector3(40, 24, -40), Vector3(0, 3, 0), "phobos_wide"],
	])

func _process(_delta: float) -> bool:
	if index >= shots.size():
		quit()
		return true
	var shot: Array = shots[index]
	var choice: int = shot[0]
	if arena == null:
		_grade(choice)
		arena = Node3D.new()
		root.add_child(arena)
		UTLevels.build(choice, arena)
		settle = 0
	if settle < 3:
		settle += 1
		return false
	camera.look_at_from_position(shot[1], shot[2], Vector3.UP)
	if settle < 8:
		settle += 1
		return false
	var image := root.get_texture().get_image()
	var path: String = folder.path_join("%s.png" % shot[3])
	image.save_png(path)
	print("%s  %s" % [shot[3], path])
	index += 1
	settle = 0
	if index < shots.size() and int(shots[index][0]) != choice:
		arena.queue_free()
		arena = null
	return false

func _grade(choice: int) -> void:
	var grade: Dictionary = UTLevels.grade(choice)
	sky_material.panorama = TextureFactory.sky(choice)
	environment.ambient_light_color = grade.ambient
	environment.ambient_light_energy = 1.15 * (1.0 if choice == UTLevels.DECK else 1.3)
	environment.tonemap_exposure = grade.exposure * (1.15 if choice == UTLevels.DECK else 1.0)
	environment.fog_light_color = grade.fog
	environment.fog_density = grade.fog_density
	key_light.light_color = grade.light_a
	key_light.light_energy = grade.light_energy
