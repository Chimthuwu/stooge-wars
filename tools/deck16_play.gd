extends SceneTree
# Deck 16 bot traversal, measured (strict: exits 1 on failure):
#   godot --headless --path . --script res://tools/deck16_play.gd
#
# Graph level: for every spawn, a directed ReachSpec route must exist to the sniper ledge, the
# teleporter inlet and outlet, the lift top and the arena centre.
# Gameplay level: one bot per scenario, placed deterministically at a spawn the random matcher
# has stranded before (west ground floor, the drop-only PlayerStart5 ledge, PlayerStart17, the
# southern high spawn), the player parked at a goal spawn, 45 s of game time at 4x per scenario.
# The bot has to leave its start, cross elevations (stairs, the twin lifts, the teleporter) and
# close on the target. A connected graph is not proof of a route, so the gameplay gates are
# measured from where the bot's body actually went.

const Navigation := preload("res://arena_navigation.gd")
const SECONDS := 45.0

var game: Node
var frame := 0
var scenario := 0
var state := "build"
var start_at := Vector3.ZERO
var bot_at := Vector3.ZERO
var best_gap := INF
var travelled := 0.0
var last_pos := Vector3.ZERO
var max_y := -INF
var below_void := false
var player_grounded := false
var passed := 0
var failed := 0
var scenarios: Array = []  # {"name": String, "bot_spawn": int, "goal_spawn": int, "min_high": float}

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s%s" % ["PASS" if ok else "FAIL", name, (" (" + detail + ")") if not detail.is_empty() else ""])

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	Engine.time_scale = 4.0

func _bot_body():
	for id in game.mp.bots:
		var fighter = game.mp.bots[id]
		if is_instance_valid(fighter) and is_instance_valid(fighter.bot):
			return fighter.bot
	return null

func _graph_checks(spawns: Array) -> void:
	var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
	var directed: Array = game.arena_info.get("nav_directed_edges", [])
	var teleports: Array = game.arena_info.get("teleports", [])
	var goals := {"sniper ledge": spawns[0]}
	if not teleports.is_empty():
		goals["teleporter inlet"] = teleports[0].pos
		goals["teleporter outlet"] = teleports[0].target
	goals["arena centre"] = Vector3(0, 12, 20)
	# Lift top: the highest LiftExit node.
	var lift_top := Vector3.INF
	for nid in nodes:
		if str(game.arena_info.get("nav_classes", {}).get(nid, "")).begins_with("LiftExit"):
			var p: Vector3 = nodes[nid]
			if lift_top == Vector3.INF or p.y > lift_top.y:
				lift_top = p
	if lift_top != Vector3.INF:
		goals["lift top"] = lift_top
	for goal_name in goals:
		var goal_id: String = Navigation.nearest_node(nodes, goals[goal_name])
		var stranded: Array = []
		for i in spawns.size():
			var from_id: String = Navigation.nearest_node(nodes, spawns[i])
			if Navigation.route_directed(nodes, directed, from_id, goal_id).is_empty():
				stranded.append(i)
		_check("every spawn has a directed route to the %s (%s)" % [goal_name, goal_id], stranded.is_empty(),
			"stranded spawns: %s" % str(stranded) if not stranded.is_empty() else "")

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if game.game_state != "title":
		game.game_state = "playing"
	frame += 1
	if state == "build":
		if scenario > 0 and scenarios.is_empty():
			_finish()
			return true
		game.arena_choice = MapCatalog.DECK16
		game.mp.bot_count = 1
		game.mp.skill = 1
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		game.game_state = "playing"
		var spawns: Array = game.arena_info.get("spawn_points", [])
		if spawns.size() < 9:
			_check("DECK 16 publishes spawn points", false, "has %d" % spawns.size())
			_finish()
			return true
		if scenarios.is_empty():
			_graph_checks(spawns)
			var south := 0
			for i in spawns.size():
				if spawns[i].z > spawns[south].z:
					south = i
			scenarios = [
				{"name": "south high spawn to the ledge", "bot_spawn": south, "goal_spawn": 0, "min_high": 20.0},
				{"name": "PlayerStart5 drop ledge to the ledge", "bot_spawn": 1, "goal_spawn": 0, "min_high": 20.0},
				{"name": "PlayerStart17 to the ledge", "bot_spawn": 2, "goal_spawn": 0, "min_high": 20.0},
				{"name": "west spawn to the east teleporter floor", "bot_spawn": 8, "goal_spawn": 4, "min_high": 8.0},
			]
		var sc: Dictionary = scenarios[scenario]
		start_at = spawns[int(sc.goal_spawn)]
		bot_at = spawns[int(sc.bot_spawn)]
		game.player.global_position = start_at + Vector3(0, 0.05, 0)
		game.player.velocity = Vector3.ZERO
		var bot_body = _bot_body()
		if bot_body != null:
			bot_body.global_position = bot_at + Vector3(0, 0.4, 0)
			bot_body.velocity = Vector3.ZERO
		best_gap = INF
		travelled = 0.0
		max_y = -INF
		below_void = false
		player_grounded = false
		last_pos = Vector3.INF
		frame = 0
		state = "run"
		return false
	game.health = 100.0
	if game.player.global_position.distance_to(start_at) > 1.0:
		game.player.global_position = start_at + Vector3(0, 0.05, 0)
		game.player.velocity = Vector3.ZERO
	if frame >= 60 and frame <= 240 and game.player.is_on_floor():
		player_grounded = true
	var body = _bot_body()
	if body == null:
		return false
	var here: Vector3 = body.global_position
	if last_pos != Vector3.INF:
		travelled += here.distance_to(last_pos)
	last_pos = here
	max_y = maxf(max_y, here.y)
	best_gap = minf(best_gap, here.distance_to(start_at))
	if here.y < game.void_y + 0.5:
		below_void = true
	if frame >= int(SECONDS * 60.0):
		_judge(body)
		scenario += 1
		state = "build"
		if scenario >= scenarios.size():
			_finish()
			return true
	return false

func _judge(body) -> void:
	var sc: Dictionary = scenarios[scenario]
	var label: String = "DECK 16 [%s]" % sc.name
	print("INFO ", label, " bot ended at ", body.global_position.round(), " goal at ", start_at.round())
	_check(label + " player stands on the goal spawn", player_grounded, str(start_at.round()))
	_check(label + " the bot moves (%.0f m)" % travelled, travelled >= 20.0)
	_check(label + " the bot closes in (%.1f m away)" % best_gap, best_gap <= 12.0)
	_check(label + " the bot reaches elevation (highest %.1f m)" % max_y, max_y >= float(sc.min_high))
	_check(label + " the bot never fell below the map", not below_void)

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT deck16_play passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
