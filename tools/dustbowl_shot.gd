extends SceneTree
# Pictures of Dustbowl Divide, in a real window:
#   godot --path . --script res://tools/dustbowl_shot.gd -- <folder>
# Frames go to <folder> (default user://dustbowlshots). Also prints the draw calls seen from every
# spawn point, looking four ways, and the map's node, mesh and collision-shape counts.
#
# Diagnostic, not a test: nothing here passes or fails. It is how the map is looked at.
#
# The map's own look (Dustbowl.grade(), Dustbowl.sky(), the low western sun) is put on the way
# game._apply_arena_grade would put it for this map, so the pictures show the intended light even
# before the game reads it.

const Dust := preload("res://dustbowl_divide.gd")

# [file, where the feet are, what the camera looks at, what it shows]. A y of NAN stands on the ground.
var views := [
	["dust_night_eye", Vector3(-62, NAN, -82), Vector3(-88, 17, -130), "the eye at night", 250.0],
	["dust_night_town", Vector3(-104, NAN, 40), Vector3(-138, 3, 66), "a cluster of houses at night", 250.0],
	["dust_dusk_town", Vector3(-104, NAN, 40), Vector3(-138, 3, 66), "a cluster of houses at sunset", 125.0],
	["dust_late_wide", Vector3(20, NAN, 118), Vector3(100, 12, 40), "the rig in late afternoon", 10.0],
	["dust_cliff_eye", Vector3(-62, NAN, -82), Vector3(-88, 17, -130), "the eye in the mesa cliff"],
	["dust_west_overview", Vector3(-246, 62, 70), Vector3(-60, 0, -20), "the west base and the divide beyond, from high over the west"],
	["dust_east_overview", Vector3(246, 62, -70), Vector3(60, 0, 20), "the east base and the divide beyond, from high over the east"],
	["dust_riverbed", Vector3(-6, NAN, -150), Vector3(12, -7.5, -96), "the riverbed lane at a driver's eye, heading south"],
	["dust_mesa_road", Vector3(-124, NAN, -178), Vector3(-10, 15, -174), "the mesa road and the rock arch at a driver's eye"],
	["dust_badlands", Vector3(-150, NAN, 108), Vector3(-60, 2, 176), "the badlands track through the hoodoos"],
	["dust_crossing", Vector3(-40, 3.1, 5), Vector3(20, 2.0, -2), "the dam crest, the kicker and the breach jump"],
	["dust_jump_side", Vector3(6, -7.6, 40), Vector3(5, 2, 0), "the breach from the spillway below: the bypass under the jump"],
	["dust_monolith", Vector3(4, NAN, 52), Vector3(2, 9, 95), "the stone head and its eye, from the spillway"],
	["dust_base_hall", Vector3(-240, NAN, -28), Vector3(-200, 1.4, -34), "inside the west base hall"],
	["dust_rim_ledge", Vector3(-31, NAN, -30), Vector3(12, -8, -64), "from the rim walk, down into the riverbed"],
	["dust_arch_below", Vector3(-6, NAN, -138), Vector3(-6, 8, -172), "the arch from the riverbed"],
	["dust_roost", Vector3(-194, 15.2, -37), Vector3(0, 0, 0), "from the west sniper roost toward the dam"],
]

var game: Node
var frame := 0
var held := 0             # frames the current view has been held; it is captured once settled
var path := "user://dustbowlshots"
var info: Dictionary
var jobs: Array = []      # views, then the draw-call sweep: [kind, feet, look-at or yaw, ...]
var job := 0
var worst := {}           # pass -> [draw calls, where]

const SETTLE := 6

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		path = args[0]
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if frame < 2:
		return false
	if frame == 2:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
		_build()
		for view in views:
			jobs.append(["view"] + view)
		# The draw calls from every spawn, four ways round: as the game builds it, then with the
		# pickups' small parts given a draw distance and no shadow (see the report).
		for pass_name in ["as built", "pickups trimmed"]:
			for p in info.spawn_points:
				for k in 4:
					jobs.append(["sweep", p, k * PI * 0.5, pass_name])
		held = -40
		return false
	if job >= jobs.size():
		_finish()
		return true
	var item: Array = jobs[job]
	if item[0] == "sweep" and item[3] == "pickups trimmed" and not worst.has("pickups trimmed"):
		_trim_pickups()
		worst["pickups trimmed"] = [0, ""]
	var feet: Vector3 = item[1] if item[0] == "sweep" else item[2]
	if is_nan(feet.y):
		feet.y = Dust.ground(feet.x, feet.z) + 0.05
	_place(feet)
	if root.get_viewport().get_camera_3d() != game.camera:
		game.camera.make_current()
	if item[0] == "view":
		game.camera.look_at(item[3], Vector3.UP)
		var day: Node = game.arena_root.get_node_or_null("DustbowlSky")
		if day:
			day.frozen = true
			day.clock = (item[5] if item.size() > 5 else 20.0) * day.cycle_seconds / day.LOOK_PERIOD
	else:
		game.camera.global_rotation = Vector3(0, item[2], 0)
	held += 1
	if held < SETTLE:
		return false
	held = 0
	job += 1
	var calls := _draws()
	if item[0] == "view":
		var image: Image = root.get_viewport().get_texture().get_image()
		image.save_png("%s/%s.png" % [path, item[1]])
		print("SHOT %s/%s.png - %s (%d draw calls)" % [path, item[1], item[4], calls])
		held = -6
	else:
		var best: Array = worst.get(item[3], [0, ""])
		if calls > best[0]:
			worst[item[3]] = [calls, "%s yaw %d" % [Vector3(item[1]).snappedf(0.1), roundi(rad_to_deg(item[2]))]]
	return false

func _finish() -> void:
	var root3d: Node = game.arena_root
	for pass_name in worst:
		print("DRAW CALLS %s: worst from a spawn %d (%s), %d spawns x 4 directions" % [pass_name, worst[pass_name][0], worst[pass_name][1], info.spawn_points.size()])
	print("COUNTS arena nodes %d, mesh instances %d, collision shapes %d (the map's own: %d nodes)" % [
		root3d.find_children("*", "", true, false).size(),
		root3d.find_children("*", "MeshInstance3D", true, false).size(),
		root3d.find_children("*", "CollisionShape3D", true, false).size(),
		int(root3d.get_meta("dust_nodes", 0))])
	quit(0)

# What the open worlds already do to pickups (game._beacon): small parts are not drawn from far off.
func _trim_pickups() -> void:
	# The map's own meshes hang straight off the arena root (or its life node); the game's pickups
	# are each a small node tree of their own.
	for item in game.arena_root.get_children():
		if item is GeometryInstance3D or item.name in ["DustbowlLife", "Watchers"]:
			continue
		for part in item.find_children("*", "GeometryInstance3D", true, false):
			part.visibility_range_end = 90.0
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _place(feet: Vector3) -> void:
	game.player.global_position = feet
	game.player.velocity = Vector3.ZERO
	game.health = 100.0

func _draws() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func _build() -> void:
	# The title menu rebuilds the city behind it whenever it is shown; this is not the menu.
	game.menu_city = false
	game.arena_choice = MapCatalog.DUSTBOWL
	game.mp.bot_count = 0
	game.game_state = "title"
	game._build_arena()
	info = game.arena_info
	_grade()
	game.game_state = "playing"
	# The title's fly-over has its own camera and rain; this wants the player's eyes.
	if is_instance_valid(game.flyover):
		game.flyover.set_active(false)
	game.camera.make_current()
	# The gun in hand is not the map.
	game.camera.cull_mask &= ~game.VIEWMODEL_LAYER
	if is_instance_valid(game.screen):
		game.screen.visible = false
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false

# game._apply_arena_grade's arena branch, fed with the map's own grade, sky and sun.
func _grade() -> void:
	var grade: Dictionary = Dust.grade()
	var environment: Environment = game.world_environment.environment
	var sky_material: PanoramaSkyMaterial = game.arena_sky_material
	var sun: DirectionalLight3D = game.arena_key_light
	sky_material.panorama = Dust.sky()
	sky_material.energy_multiplier = grade.get("sky_energy", 0.7)
	environment.ambient_light_color = grade.get("ambient", Color(0.424, 0.408, 0.379))
	environment.fog_light_color = grade.get("fog", Color(0.037, 0.036, 0.033))
	environment.fog_density = grade.get("fog_density", 0.004)
	environment.ambient_light_energy = 1.15
	environment.tonemap_exposure = grade.get("exposure", 1.2)
	environment.glow_intensity = grade.get("glow", 0.48)
	sun.rotation_degrees = grade.get("light_rotation", Vector3(-52, -28, 0))
	sun.light_energy = grade.get("light_energy", 1.2)
	sun.light_color = grade.get("light_a", Color(0.8, 0.8, 0.8))
	# The game's shared finishing for outdoor arenas.
	environment.ambient_light_energy *= 1.3
	environment.tonemap_exposure *= 0.95
	environment.glow_intensity *= 0.5
	environment.glow_hdr_threshold = 1.25
	sun.light_energy *= 0.78
	sky_material.energy_multiplier *= 0.5
	environment.ambient_light_energy *= 0.66
	environment.tonemap_exposure *= 0.86
	sun.light_energy *= 0.7
	environment.fog_light_color = environment.fog_light_color.darkened(0.3)
	environment.ambient_light_color = environment.ambient_light_color.lerp(Color(0.47, 0.49, 0.48), 0.85)
	sun.light_color = sun.light_color.lerp(Color(0.84, 0.85, 0.83), 0.8)
	var haze := environment.fog_light_color.get_luminance()
	environment.fog_light_color = environment.fog_light_color.lerp(Color(haze, haze, haze * 0.95), 0.8)
