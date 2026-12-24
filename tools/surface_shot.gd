extends SceneTree
# Matched pictures of the ground and walls of every arena, in a real window (always --screen 1):
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/surface_shot.gd -- <folder>
#   MAPS=0,5 ...   only those arenas      WET=1  rain on (rooms that have weather)      NIGHT=1  night
# Per arena and per spawn (up to SPOTS, default 2): "ground" (standing height, looking a few metres ahead and
# down), "oblique" (low look along the ground to the horizon), "wall" (the nearest vertical face within 14 m,
# from 2.5 m away). The views come from the map's own spawns, so a before and an after picture match.
# Diagnostic, not a test: it is how surfaces are looked at.

var game: Node
var folder := ""
var maps: Array = []
var map_at := -1
var views: Array = []
var view_at := 0
var wait := 0
var spots := 2

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else "user://surfaceshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	spots = int(OS.get_environment("SPOTS")) if OS.get_environment("SPOTS") != "" else 2
	if OS.get_environment("MAPS") != "":
		for s in OS.get_environment("MAPS").split(",", false):
			maps.append(int(s))
	else:
		for m in MapCatalog.ARENA_COUNT:
			if MapCatalog.is_arena(m):
				maps.append(m)
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if wait > 0:
		wait -= 1
		return false
	if view_at >= views.size():
		map_at += 1
		if map_at >= maps.size():
			print("DONE ", maps)
			quit()
			return true
		_build(maps[map_at])
		return false
	var v: Array = views[view_at]
	game.mp.match_clock = 8.5
	game.player.global_position = v[1] - Vector3.UP * (game.camera.global_position.y - game.player.global_position.y)
	game.player.velocity = Vector3.ZERO
	game.camera.look_at(v[2], Vector3.UP)
	game.health = 100
	if v[3] > 0:
		v[3] -= 1
		return false
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [ProjectSettings.globalize_path(folder), v[0]])
	var weather: Node = game.arena_root.find_child("DistrictWeather", true, false) if is_instance_valid(game.arena_root) else null
	print("SHOT ", v[0], (" wet=%.2f" % weather.wet) if weather else "")
	view_at += 1
	return false

func _build(map: int) -> void:
	print("BUILD ", map)
	game.arena_choice = map
	game.viewmodel_container.visible = false
	game.mp.bot_count = 0
	if OS.get_environment("WET") == "1":
		game.mp.env_weather = 3
	if OS.get_environment("NIGHT") == "1":
		game.mp.env_time = 4
	game.game_state = "title"
	game._build_arena()
	game.game_state = "playing"
	if is_instance_valid(game.screen):
		game.screen.visible = false
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false
	var spawns: Array = game.arena_info.get("spawn_points", [])
	if spawns.is_empty():
		spawns = [game.arena_info.get("player_spawn", Vector3.ZERO)]
	views = []
	view_at = 0
	var chosen: Array = []
	if not spawns.is_empty():
		for k in mini(spots, spawns.size()):
			chosen.append(spawns[(k * spawns.size()) / mini(spots, spawns.size())])
	for k in chosen.size():
		var s: Vector3 = chosen[k] if chosen[k] is Vector3 else chosen[k].pos
		_views_for(map, k, s)
	wait = 90

func _views_for(map: int, k: int, s: Vector3) -> void:
	var eye := s + Vector3(0, 1.7, 0)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var heading := Vector3.ZERO
	var near := INF
	var wall_at := Vector3.ZERO
	var wall_n := Vector3.ZERO
	for i in 16:
		var dir := Vector3(sin(i * TAU / 16.0), 0, cos(i * TAU / 16.0))
		var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 14.0, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			if heading == Vector3.ZERO:
				heading = dir
			continue
		var d: float = eye.distance_to(hit.position)
		if absf(hit.normal.y) < 0.3 and d < near and d > 1.0:
			near = d
			wall_at = hit.position
			wall_n = hit.normal
	if heading == Vector3.ZERO:
		heading = Vector3.FORWARD
	var tag := "m%02d_%d" % [map, k]
	views.append([tag + "_ground", eye, eye + heading * 5.0 + Vector3(0, -1.55, 0), 2])
	views.append([tag + "_oblique", s + Vector3(0, 0.55, 0), s + heading * 40.0 + Vector3(0, 0.1, 0), 2])
	if near < INF:
		views.append([tag + "_wall", wall_at + wall_n * 2.5 + Vector3(0, 0.2, 0), wall_at + Vector3(0, 0.4, 0), 2])
	# From a storey up, looking across: facades, roofs and the ground between them.
	views.append([tag + "_high", eye + Vector3(0, 7.0, 0) - heading * 6.0, eye + heading * 30.0 + Vector3(0, -2.0, 0), 2])
