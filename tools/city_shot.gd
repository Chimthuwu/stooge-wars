extends SceneTree
# Renders the City-to-Moon world from a set of inspection cameras.
#   godot --path . --resolution 1280x720 --script res://tools/city_shot.gd -- <output folder>
# Not headless: it needs a real renderer to make the pictures.

var game: Node
var camera: Camera3D
var folder := "user://cityshots"
var built := false
var settle := 0
var index := 0
var shots: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	DirAccess.make_dir_recursive_absolute(folder)
	var scene: PackedScene = load("res://Main.tscn")
	game = scene.instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if not built:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		game.arena_choice = 10
		game._build_arena()
		game._start_match()
		built = true
		settle = 0
		return false
	if settle < 30:
		settle += 1
		return false
	if camera == null:
		camera = Camera3D.new()
		camera.fov = 74.0
		camera.near = 0.06
		camera.far = 4000.0
		root.add_child(camera)
		camera.current = true
		shots = [
			{"pos": Vector3(0, 900, 300), "look": Vector3(0, 700, 0), "name": "city_wide"},
			{"pos": Vector3(0, 603, 40), "look": Vector3(0, 610, -40), "name": "city_street"},
			{"pos": Vector3(-112, 602, 0), "look": Vector3(-112, 602, 12), "name": "interior_shop"},
			{"pos": Vector3(0, 602, -112), "look": Vector3(0, 602, -100), "name": "interior_club"},
			{"pos": Vector3(-112, 602, 112), "look": Vector3(-112, 602, 124), "name": "interior_office"},
			{"pos": Vector3(112, 602, 0), "look": Vector3(112, 602, 12), "name": "interior_apartment"},
			{"pos": Vector3(0, 900, 0), "look": Vector3(0, 600, 0), "name": "city_top"},
			{"pos": Vector3(0, 800, 40), "look": Vector3(0, 1200, 0), "name": "ascent_below"},
			{"pos": Vector3(0, 1200, 40), "look": Vector3(0, 800, 0), "name": "ascent_down"},
			{"pos": Vector3(118, 1465, 20), "look": Vector3(118, 1460, 0), "name": "moon_arrival"},
			{"pos": Vector3(20, 603, 38), "look": Vector3(20, 601, 30), "name": "car"},
			{"pos": Vector3(-20, 603, 38), "look": Vector3(-20, 601, 30), "name": "truck"},
			{"pos": Vector3(-150, 722, 30), "look": Vector3(-140, 721, 30), "name": "train"},
			{"pos": Vector3(56, 604, 12), "look": Vector3(56, 600, 0), "name": "depths_well"},
			{"pos": Vector3(160, 606, -24), "look": Vector3(100, 596, -28), "name": "tunnel_mouth"},
			{"pos": Vector3(60, 594.5, -26), "look": Vector3(-40, 593, -30), "name": "tunnel_inside"},
			{"pos": Vector3(40, 612, 60), "look": Vector3(0, 602, 0), "name": "plaza_traffic"},
			{"pos": Vector3(26.97, 4, -14.31), "look": Vector3(26.97, 0, -42.31), "name": "depths_platform"},
			{"pos": Vector3(0, -790, 0), "look": Vector3(0, -850, 0), "name": "hell"},
		]
		return false
	if index >= shots.size():
		quit()
		return true
	# The game's own camera is current and follows the player; take that over.
	game.camera.current = false
	camera.make_current()
	var shot: Dictionary = shots[index]
	camera.look_at_from_position(shot.pos, shot.look, Vector3.UP)
	if settle < 8:
		settle += 1
		return false
	var image := root.get_texture().get_image()
	var path: String = folder.path_join("%s.png" % shot.name)
	image.save_png(path)
	print("%s  %s" % [shot.name, path])
	index += 1
	settle = 0
	return false
