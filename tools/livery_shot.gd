extends SceneTree
# Every livery on the real hover vehicles, in a window (diagnostic, no pass/fail). ALWAYS add --screen 1:
#   godot --path . --screen 1 --resolution 960x540 --script res://tools/livery_shot.gd -- <output folder>
# Environment: KINDS=car,bike  SET=FACTORY,STREET,FUTURE,STOOGE  IDS=a,b  VIEWS=front,side,rear  SKY=noon|sunset|night|rain
# One picture per livery and view, named <kind>_<index>_<id>_<view>.png. Contact sheets are made from them.

const Vehicles := preload("res://arena_vehicles.gd")
const Livery := preload("res://livery/livery.gd")
const Builder := preload("res://arena_builder.gd")

# [name, camera offset from the vehicle, look-at offset]
const CAR_VIEWS := {
	"front": [Vector3(-4.6, 1.9, -5.4), Vector3(0, 0.85, 0)],
	"side": [Vector3(-7.4, 1.4, 0.2), Vector3(0, 0.8, 0.2)],
	"right": [Vector3(7.4, 1.4, 0.2), Vector3(0, 0.8, 0.2)],
	"rear": [Vector3(4.0, 2.2, 6.2), Vector3(0, 0.9, 0.2)],
}
const BIKE_VIEWS := {
	"front": [Vector3(-3.2, 1.6, -3.8), Vector3(0, 0.75, 0)],
	"side": [Vector3(-5.0, 1.1, 0.0), Vector3(0, 0.6, 0)],
	"right": [Vector3(5.0, 1.1, 0.0), Vector3(0, 0.6, 0)],
	"rear": [Vector3(2.8, 1.7, 4.0), Vector3(0, 0.75, 0.2)],
}

var folder := "user://liveryshots"
var world: Node3D
var manager
var camera: Camera3D
var jobs: Array = []
var job := -1
var settle := 0
var sky_mode := "noon"
var weather_stub: Node

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	DirAccess.make_dir_recursive_absolute(folder)
	sky_mode = OS.get_environment("SKY") if OS.get_environment("SKY") != "" else "noon"
	world = Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	var night := sky_mode == "night"
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	match sky_mode:
		"night":
			sky_mat.sky_top_color = Color(0.02, 0.03, 0.08)
			sky_mat.sky_horizon_color = Color(0.08, 0.07, 0.16)
			sky_mat.ground_horizon_color = Color(0.05, 0.05, 0.09)
		"sunset":
			sky_mat.sky_top_color = Color(0.25, 0.22, 0.5)
			sky_mat.sky_horizon_color = Color(1.0, 0.55, 0.3)
			sky_mat.ground_horizon_color = Color(0.5, 0.3, 0.25)
		"rain":
			sky_mat.sky_top_color = Color(0.3, 0.33, 0.38)
			sky_mat.sky_horizon_color = Color(0.5, 0.53, 0.58)
			sky_mat.ground_horizon_color = Color(0.3, 0.32, 0.36)
		_:
			sky_mat.sky_top_color = Color(0.32, 0.45, 0.68)
			sky_mat.sky_horizon_color = Color(0.72, 0.74, 0.76)
			sky_mat.ground_horizon_color = Color(0.4, 0.38, 0.35)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35 if night else 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, -2.4, 0)
	sun.light_energy = 0.25 if night else (0.9 if sky_mode in ["rain", "sunset"] else 1.4)
	sun.light_color = Color(1.0, 0.7, 0.5) if sky_mode == "sunset" else Color.WHITE
	sun.shadow_enabled = true
	world.add_child(sun)
	if night:
		for p in [Vector3(-5, 4, -4), Vector3(5, 4, 3)]:
			var lamp := OmniLight3D.new()
			lamp.position = p
			lamp.light_color = Color(1.0, 0.75, 0.5)
			lamp.light_energy = 3.0
			lamp.omni_range = 16.0
			world.add_child(lamp)
	var ground := Builder.quake_material("floor")
	Builder.add_box(world, "Ground", Vector3(0, -0.5, 0), Vector3(200, 1, 200), ground)
	manager = Vehicles.new()
	world.add_child(manager)
	if sky_mode == "rain":
		var stub := GDScript.new()
		stub.source_code = "extends Node3D\nvar wet := 1.0\n"
		stub.reload()
		weather_stub = Node3D.new()
		weather_stub.name = "DistrictWeather"
		weather_stub.set_script(stub)
		world.add_child(weather_stub)
	camera = Camera3D.new()
	camera.fov = 40.0
	world.add_child(camera)
	camera.current = true
	var kinds := (OS.get_environment("KINDS") if OS.get_environment("KINDS") != "" else "car,bike").split(",")
	var views := (OS.get_environment("VIEWS") if OS.get_environment("VIEWS") != "" else "front,side").split(",")
	var groups := (OS.get_environment("SET") if OS.get_environment("SET") != "" else "").split(",", false)
	var ids := (OS.get_environment("IDS") if OS.get_environment("IDS") != "" else "").split(",", false)
	for kind in kinds:
		var n := 0
		for e in Livery.LIVERIES:
			n += 1
			if not groups.is_empty() and not groups.has(String(e.group)):
				continue
			if not ids.is_empty() and not ids.has(String(e.id)):
				continue
			for v in views:
				jobs.append([kind, e.id, v, n - 1])

func _vehicle_for(kind: String):
	for v in manager.vehicles:
		if v.kind == kind:
			return v
	return null

func _process(_delta: float) -> bool:
	if job < 0:
		if manager.vehicles.is_empty():
			manager.setup(null, {"vehicle_spawns": [
				{"kind": "car", "pos": Vector3.ZERO, "yaw": 0.0},
				{"kind": "bike", "pos": Vector3(0, 0, 40), "yaw": 0.0},
			], "vehicle_respawn": 1000.0})
			return false
		job = 0
		settle = 0
	if job >= jobs.size():
		print("SHOTS ", jobs.size(), " in ", folder)
		quit(0)
		return true
	var j: Array = jobs[job]
	var vehicle = _vehicle_for(j[0])
	if settle == 0:
		var look := Livery.default_look()
		look[0] = j[1]
		vehicle.set_look(look)
		var table: Dictionary = CAR_VIEWS if j[0] == "car" else BIKE_VIEWS
		var spec: Array = table[j[2]]
		var at: Vector3 = vehicle.global_position
		camera.global_position = at + spec[0]
		camera.look_at(at + spec[1], Vector3.UP)
	settle += 1
	if settle >= 4:
		var image := root.get_texture().get_image()
		image.save_png("%s/%s_%02d_%s_%s.png" % [folder, j[0], j[3], j[1], j[2]])
		job += 1
		settle = 0
	return false
