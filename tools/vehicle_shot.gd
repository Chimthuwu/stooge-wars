extends SceneTree
# The arena hover vehicles with seated fighters, in a real window (diagnostic, no pass/fail):
#   godot --path . --resolution 1280x720 --script res://tools/vehicle_shot.gd -- <output folder>
# The INTERCEPTOR with three people aboard (driver, passenger, rear gunner) and the WRAITH with its
# rider, each from three-quarters front, the side and behind, plus the car from above (are they
# inside it?), a damaged car smoking, and the bike leaning through a turn.

const Vehicles := preload("res://arena_vehicles.gd")
const Fighter := preload("res://fighter.gd")
const Builder := preload("res://arena_builder.gd")

const CAR_AT := Vector3(0, 0, 0)
const BIKE_AT := Vector3(30, 0, 0)
const HURT_AT := Vector3(-30, 0, 0)
const TURN_AT := Vector3(0, 0, 60)

# [name, camera, target]
const VIEWS := [
	["car_front34", Vector3(-4.6, 2.0, -5.6), Vector3(0, 0.9, 0)],
	["car_side", Vector3(-7.8, 1.5, 0.2), Vector3(0, 0.95, 0.2)],
	["car_rear34", Vector3(3.8, 2.6, 6.6), Vector3(0, 1.0, 0.4)],
	["car_above", Vector3(-2.6, 5.6, 2.2), Vector3(0, 0.8, 0.3)],
	["car_cabin", Vector3(-2.2, 1.9, -1.0), Vector3(0, 1.0, 0.4)],
	["bike_front34", Vector3(26.9, 1.7, -3.6), Vector3(30, 0.95, 0)],
	["bike_side", Vector3(25.0, 1.3, 0.1), Vector3(30, 0.95, 0.1)],
	["bike_rear34", Vector3(32.4, 1.9, 4.0), Vector3(30, 1.0, 0)],
	["car_damaged", Vector3(-34.5, 2.4, -5.0), Vector3(-30, 1.0, 0)],
	["bike_turning", Vector3(0, 0, 0), Vector3(0, 0, 0)],
]

var folder := "user://vehicleshots"
var world: Node3D
var manager
var camera: Camera3D
var riders: Array = []      # [holder, parts, state, vehicle, seat]
var view := -1
var settle := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	DirAccess.make_dir_recursive_absolute(folder)
	world = Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.42, 0.6)
	sky_mat.sky_horizon_color = Color(0.72, 0.66, 0.6)
	sky_mat.ground_horizon_color = Color(0.4, 0.36, 0.32)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, -2.4, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	world.add_child(sun)
	Builder.add_box(world, "Ground", Vector3(0, -0.5, 30), Vector3(200, 1, 200), Builder.quake_material("floor"))
	manager = Vehicles.new()
	world.add_child(manager)
	manager.setup(null, {"vehicle_spawns": [
		{"kind": "car", "pos": CAR_AT, "yaw": 0.0},
		{"kind": "bike", "pos": BIKE_AT, "yaw": 0.0},
		{"kind": "car", "pos": HURT_AT, "yaw": 0.0},
		{"kind": "bike", "pos": TURN_AT, "yaw": -PI * 0.5},
	], "vehicle_respawn": 20.0})
	var looks := [Fighter.default_look(), Fighter.bot_look(2), Fighter.bot_look(5), Fighter.bot_look(7), Fighter.bot_look(3)]
	var car = manager.by_id(0)
	for i in 3:
		_seat(car, i, looks[i])
	_seat(manager.by_id(1), 0, looks[3])
	_seat(manager.by_id(3), 0, looks[4])
	manager.by_id(2).health = 70.0
	camera = Camera3D.new()
	camera.fov = 50.0
	world.add_child(camera)
	camera.make_current()

func _seat(v, seat: int, look: Array) -> void:
	var holder := Node3D.new()
	world.add_child(holder)
	var rig := Node3D.new()
	holder.add_child(rig)
	var glow: Color = Fighter.glow_of(look)
	var parts: Dictionary = Fighter.build(rig, look, Builder.create_material(glow, 0.2, 0.5, glow, 1.0))
	riders.append([holder, parts, {}, v, seat])
	manager.occupy(v.vid, seat, 100 + riders.size())

# The turning bike is driven on the fixed step, round and round.
func _physics_process(delta: float) -> bool:
	if manager:
		manager.by_id(3).drive(delta, Vector2(-0.8, -0.55), false, false)
	return false

func _process(delta: float) -> bool:
	for r in riders:
		var holder: Node3D = r[0]
		holder.global_transform = r[3].seat_transform(r[4])
		Vehicles.HoverVehicle.pose_seated(r[1], r[3].kind == "bike")
		Fighter.secondary(r[1], r[2], r[3].velocity, delta)
	if view < 0:
		view = 0
		settle = 0
	var spec: Array = VIEWS[view]
	if spec[0] == "bike_turning":
		var bike = manager.by_id(3)
		var at: Vector3 = bike.global_position
		var back: Vector3 = bike.global_transform.basis.z
		var side: Vector3 = bike.global_transform.basis.x
		camera.global_position = at + back * 4.5 + side * 1.5 + Vector3.UP * 1.6
		camera.look_at(at + Vector3.UP * 0.9, Vector3.UP)
	else:
		camera.global_position = spec[1]
		camera.look_at(spec[2], Vector3.UP)
	settle += 1
	if settle < (150 if view == 0 else 30):
		return false
	var path := folder.path_join(String(spec[0]) + ".png")
	root.get_texture().get_image().save_png(path)
	print(path)
	view += 1
	settle = 0
	if view >= VIEWS.size():
		quit()
		return true
	return false
