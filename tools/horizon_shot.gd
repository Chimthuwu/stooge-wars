extends SceneTree
# Sky and horizon pictures of one or more arenas, from the same cameras every time: the four compass
# points at eye height, straight up, the highest walkable place looking out, the farthest place looking
# out, and the map from high above looking over its edge. Diagnostic, not a test.
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/horizon_shot.gd -- <out dir> <maps> [tag] [time] [weather]
# maps: map indices joined by commas (MapCatalog numbers). time: 0 dynamic .. 4 night. weather: 0 dynamic .. 5 fog.
# Always run it on the right-hand screen.

var game
var path := "user://horizon_shots"
var maps: Array = []
var tag := "shot"
var poses := []
var step := 0
var wait := 0
var held := 0
var phase := "build"
var map_at := 0
var env_time := 0
var env_weather := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: path = args[0]
	if args.size() > 1:
		for part in args[1].split(","):
			maps.append(int(part))
	if args.size() > 2: tag = args[2]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)
	if args.size() > 3: env_time = int(args[3])
	if args.size() > 4: env_weather = int(args[4])

func _hide_ui() -> void:
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false
	game.viewmodel_container.visible = false
	game.camera.cull_mask &= ~game.VIEWMODEL_LAYER
	if is_instance_valid(game.screen):
		game.screen.visible = false

func _plan() -> void:
	poses.clear()
	var info: Dictionary = game.arena_info
	var nodes: Dictionary = info.get("nav_nodes", {})
	var points: Array = nodes.values()
	if points.is_empty():
		points = info.get("spawn_points", [info.get("player_spawn", Vector3.ZERO)])
	var centre := Vector3.ZERO
	for p in points: centre += p
	centre /= points.size()
	var spawns: Array = info.get("spawn_points", [info.get("player_spawn", centre)])
	var eye: Vector3 = spawns[0] + Vector3.UP * 1.7
	var tilt := 0.1
	for i in 4:
		var way := Vector3(0, 0, -1).rotated(Vector3.UP, i * TAU / 4.0)
		poses.append(["ground_%s" % ["n", "w", "s", "e"][i], eye, eye + way * 10.0 + Vector3.UP * 10.0 * tilt])
	var sun: Vector3 = -game.arena_key_light.global_transform.basis.z
	var flat := Vector3(sun.x, 0, sun.z)
	if flat.length() < 0.01: flat = Vector3.FORWARD
	poses.append(["up", eye, eye + flat.normalized() * 6.0 + Vector3.UP * 8.0])
	var high: Vector3 = points[0]
	var far: Vector3 = points[0]
	var span := 10.0
	for p in points:
		if p.y > high.y: high = p
		var d := Vector2(p.x - centre.x, p.z - centre.z).length()
		span = maxf(span, d)
		if d > Vector2(far.x - centre.x, far.z - centre.z).length(): far = p
	for pair in [["high", high], ["edge", far]]:
		var at: Vector3 = pair[1] + Vector3.UP * 1.7
		var out := Vector3(at.x - centre.x, 0, at.z - centre.z)
		if out.length() < 1.0: out = Vector3.RIGHT
		poses.append([pair[0], at, at + out.normalized() * 10.0 + Vector3.UP * 0.4])
	# From well above the middle, level, to each compass point: the horizon without the walls in the way.
	var lift := centre + Vector3.UP * (maxf(high.y - centre.y, 0.0) + 55.0)
	for i in 4:
		var way := Vector3(0, 0, -1).rotated(Vector3.UP, i * TAU / 4.0)
		poses.append(["far_%s" % ["n", "w", "s", "e"][i], lift, lift + way * 10.0 + Vector3.UP * 0.25])
	var over := centre + Vector3(span * 0.35, span * 0.45 + 20.0, span * 0.35)
	poses.append(["over", over, over + Vector3(1, -0.22, 1).normalized() * 10.0])

func _process(_d: float) -> bool:
	if game.warming: return false
	if wait > 0:
		wait -= 1
		return false
	match phase:
		"build":
			if map_at >= maps.size():
				quit(0)
				return true
			game.arena_choice = maps[map_at]
			game.mp.bot_count = 0
			game.mp.env_time = env_time
			game.mp.env_weather = env_weather
			game.mp.vehicles_on = false
			game.game_state = "title"
			game._build_arena()
			game.game_state = "playing"
			_hide_ui()
			wait = 90
			phase = "plan"
		"plan":
			_plan()
			step = 0
			phase = "shoot"
		"shoot":
			if step >= poses.size():
				map_at += 1
				phase = "build"
				return false
			var pose: Array = poses[step]
			game.player.global_position = pose[1] - Vector3.UP * 1.6
			game.player.velocity = Vector3.ZERO
			game.camera.global_position = pose[1]
			game.camera.look_at(pose[2], Vector3.UP)
			game.health = 100
			game.viewmodel_container.visible = false
			held += 1
			if held >= 8:
				var image: Image = root.get_viewport().get_texture().get_image()
				var slug := "%s_%02d_%s" % [tag, maps[map_at], pose[0]]
				image.save_png("%s/%s.png" % [path, slug])
				print("SHOT ", slug)
				step += 1
				held = 0
	return false
