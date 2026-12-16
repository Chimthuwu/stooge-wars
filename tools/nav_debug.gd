extends SceneTree
# Diagnostic: one bot and the arena_play target on one map (MAP=<index>), positions each game second.
const Navigation := preload("res://arena_navigation.gd")
var game: Node
var frame := 0
var built := false
var target := Vector3.ZERO
var map := 3

func _initialize() -> void:
	map = int(OS.get_environment("MAP")) if not OS.get_environment("MAP").is_empty() else 3
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	Engine.time_scale = 4.0

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if game.game_state != "title":
		game.game_state = "playing"
	if not built:
		game.arena_choice = map
		game.mp.bot_count = 1
		game.mp.skill = 1
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		game.game_state = "playing"
		var spawns: Array = game.arena_info.get("spawns", [])
		for id in game.mp.bots:
			var f = game.mp.bots[id]
			if is_instance_valid(f) and is_instance_valid(f.bot) and not spawns.is_empty():
				var s = spawns[0]
				f.bot.global_position = (s.position if s is Node3D else s) + Vector3(0, 0.6, 0)
		built = true
		return false
	frame += 1
	var park := _park()
	game.health = 100.0
	game.player.global_position = park
	game.player.velocity = Vector3.ZERO
	if frame % 60 == 0:
		for id in game.mp.bots:
			var f = game.mp.bots[id]
			if is_instance_valid(f) and is_instance_valid(f.bot):
				var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
				var route: Array = Navigation.route(nodes, game.arena_info.get("nav_edges", []), Navigation.nearest_node(nodes, f.bot.global_position), Navigation.nearest_node(nodes, park))
				print("T%d bot %s vel %s route %s" % [frame / 60, f.bot.global_position.round(), f.bot.velocity.round(), str(route)])
	if frame >= 60 * 25:
		quit(0)
		return true
	return false

func _park() -> Vector3:
	match map:
		MapCatalog.YARD:
			return Vector3(-26.0, 11.4, -46.0)
		MapCatalog.PSYCHOSIS_BASIN:
			return Vector3(0.0, 6.3, -63.0)
		MapCatalog.BRIDGEWORKS:
			return Vector3(-30.0, 1.3, -30.0)
	return Vector3(0, 1.3, 0)
