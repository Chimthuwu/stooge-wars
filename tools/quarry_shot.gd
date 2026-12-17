extends SceneTree
# Pictures of the expanded STONE QUARRY, in a real window:
#   godot --path . --script res://tools/quarry_shot.gd -- <folder>
# Frames go to <folder> (default user://quarryshots). After the views it turns on the spot at the
# two base spawns and every vehicle spawn and prints the most draw calls it saw, so the budget can
# be read rather than assumed.
#
# Diagnostic, not a test: nothing here passes or fails. It is how the map is looked at.

# [name, eye position, look at, what it shows]
const VIEWS := [
	["01_overview_nw", Vector3(-190, 44, -152), Vector3(20, -16, 24), "the whole quarry from above the north-west base"],
	["02_overview_se", Vector3(190, 44, 152), Vector3(-20, -16, -24), "the whole quarry from above the south-east base"],
	["03_rim_circuit", Vector3(-36, 1.6, -109), Vector3(60, 3.5, -111), "the north rim road at driver height, into the workshop"],
	["04_haul_spiral", Vector3(-62, 1.6, -96), Vector3(-10, -9, -72), "the H1 haul road dropping onto bench 1"],
	["05_pit_floor_circuit", Vector3(-44, -12.4, -28), Vector3(30, -19, -24), "bench 2 down the H3 haul road to the flooded floor"],
	["06_bridge_drive", Vector3(0, 1.6, -96), Vector3(0, -2, 60), "the vehicle bridge over the pit, gantry overhead"],
	["07_pit_from_rim", Vector3(-104, 3.2, -84), Vector3(20, -20, 16), "the terraced pit from the north-west rim"],
	["08_eye", Vector3(10, 1.6, 40), Vector3(0, 17, -158), "the carved eye in the north highwall"],
	["09_plant_interior", Vector3(117, 1.6, 13), Vector3(136, 5.5, -12), "inside the crusher plant: crusher, ramps, upper floor"],
	["10_plant_upper", Vector3(137, 8.6, 14), Vector3(116, 8, -4), "the crusher plant upper floor and the gantry door"],
	["11_gantry", Vector3(100, 8.6, 0.6), Vector3(-40, 6, 0.6), "walking the conveyor gantry across the pit"],
	["12_tunnel", Vector3(-150, 1.6, -103), Vector3(-150, 1.2, -60), "the motor pool and the south tunnel out"],
	["13_tunnel_east", Vector3(-140, 1.6, -110), Vector3(-90, 1.0, -110), "the east tunnel from the motor pool"],
	["14_ledge_overlook", Vector3(52, 7.6, -73.5), Vector3(10, -8, -60), "the workshop overlook cage over the north lanes"],
	["15_workshop", Vector3(24, 1.6, -110), Vector3(84, 4, -110), "through the workshop hall"],
	["16_loadout", Vector3(-6, 1.6, 112), Vector3(-90, 4, 108), "under the silo loadout on the south road"],
	["17_base", Vector3(-120, 11.6, -98), Vector3(-160, 10, -140), "the north-west base plateau"],
	["18_knuckle", Vector3(4, -19.4, -12), Vector3(30, -19, -12), "the gated adit through the floor knuckle"],
]

var game: Node
var frame := 0
var shot := 0
var wait := 0
var path := "user://quarryshots"
var built := false
var sweep: Array = []
var sweep_index := 0
var most_calls := 0
var most_at := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		path = args[0]
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if not built:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path) if path.begins_with("user://") else path)
		_build()
		built = true
		return false
	if wait > 0:
		wait -= 1
		return false
	if shot < VIEWS.size():
		var view: Array = VIEWS[shot]
		_place(view[1], view[2])
		if frame % 3 == 0:
			var image: Image = root.get_viewport().get_texture().get_image()
			image.save_png("%s/%s.png" % [path, view[0]])
			var calls := _draw_calls()
			print("SHOT %s (%d draw calls, camera at %s) - %s" % [view[0], calls, game.camera.global_position.snappedf(0.1), view[3]])
			shot += 1
			wait = 6
		return false
	# The draw-call sweep: turn on the spot at each spawn.
	if sweep.is_empty():
		var info: Dictionary = game.arena_info
		var spots: Array = info.get("spawn_points", []).duplicate()
		for v in info.get("vehicle_spawns", []):
			spots.append(v.pos + Vector3.UP * 1.0)
		for at in spots:
			for k in 8:
				sweep.append([at, k * TAU / 8.0])
	if sweep_index < sweep.size():
		var item: Array = sweep[sweep_index]
		var at: Vector3 = item[0]
		var eye := at + Vector3.UP * 0.6
		_place(eye, eye + Vector3(sin(item[1]), -0.05, cos(item[1])) * 10.0)
		if frame % 3 == 0:
			var calls := _draw_calls()
			if calls > most_calls:
				most_calls = calls
				most_at = "%s yaw %d" % [at, int(rad_to_deg(item[1]))]
			sweep_index += 1
			wait = 2
		return false
	var counts := {"nodes": 0, "meshes": 0, "shapes": 0, "lights": 0}
	_count(game.arena_root, counts)
	print("DRAW CALLS most %d at %s over %d spawn views" % [most_calls, most_at, sweep.size()])
	print("ARENA nodes %d, mesh instances %d, collision shapes %d, lights %d" % [counts.nodes, counts.meshes, counts.shapes, counts.lights])
	quit(0)
	return true

func _draw_calls() -> int:
	return root.get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)

func _count(node: Node, counts: Dictionary) -> void:
	counts.nodes += 1
	if node is MeshInstance3D:
		counts.meshes += 1
	elif node is CollisionShape3D:
		counts.shapes += 1
	elif node is Light3D:
		counts.lights += 1
	for child in node.get_children():
		_count(child, counts)

func _place(eye: Vector3, target: Vector3) -> void:
	game.player.global_position = eye - Vector3.UP * 1.55
	game.player.velocity = Vector3.ZERO
	game.health = 100.0
	game.camera.position.y = 1.55
	game.camera.look_at(target, Vector3.UP)
	# The view model is not the map.
	game.camera.cull_mask = game.camera.cull_mask & ~2

func _build() -> void:
	game.arena_choice = MapCatalog.QUARRY
	game.mp.bot_count = 0
	game.game_state = "title"
	game._build_arena()
	game.game_state = "playing"
	# The menu's rainy city flight renders over everything until it is switched off.
	if game.get("flyover") != null:
		game.flyover.set_active(false)
	if is_instance_valid(game.screen):
		game.screen.visible = false
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false
	wait = 40
