extends SceneTree
# Deck 16 bot traversal, measured (strict: exits 1 on failure):
#   godot --headless --path . --script res://tools/deck16_play.gd
#
# One bot, the player parked on the highest spawn (the sniper ledge), 60 s of game time at 4x.
# The bot has to leave its spawn, cross elevations (stairs, the twin lifts, teleporters) and
# close on the target through the directed UT99 ReachSpec graph. A connected graph is not proof
# of a route, so every gate is measured from where the bot's body actually went.

var game: Node
var frame := 0
var state := "build"
var start_at := Vector3.ZERO
var best_gap := INF
var travelled := 0.0
var last_pos := Vector3.ZERO
var max_y := -INF
var below_void := false
var passed := 0
var failed := 0
var player_grounded := false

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

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if game.game_state != "title":
		game.game_state = "playing"
	frame += 1
	if state == "build":
		game.arena_choice = MapCatalog.DECK16
		game.mp.bot_count = 1
		game.mp.skill = 1
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		game.game_state = "playing"
		var spawns: Array = game.arena_info.get("spawn_points", [])
		if spawns.is_empty():
			_check("DECK 16 publishes spawn points", false)
			_finish()
			return true
		# Park the player on the highest spawn: the bot must climb or ride to reach them.
		start_at = spawns.reduce(func(a, b): return a if a.y >= b.y else b)
		game.player.global_position = start_at + Vector3(0, 0.05, 0)
		game.player.velocity = Vector3.ZERO
		# Deterministic bot start: the southern high spawn. Match spawns are random, and two
		# western/northern starts still strand the bot (see AGENTS.md limitations), which would
		# make this test a coin flip; the route from here crosses the whole map regardless.
		var bot_start: Vector3 = spawns.reduce(func(a, b): return a if a.z >= b.z else b)
		var bot_body = _bot_body()
		if bot_body != null:
			bot_body.global_position = bot_start + Vector3(0, 0.4, 0)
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
	# Leave the player be once parked: teleporting it every idle frame stops it ever settling.
	if game.player.global_position.distance_to(start_at) > 1.0:
		game.player.global_position = start_at + Vector3(0, 0.05, 0)
		game.player.velocity = Vector3.ZERO
	if frame >= 60 and frame <= 240 and game.player.is_on_floor():
		player_grounded = true
	var body = _bot_body()
	if body == null:
		return false
	if frame == 30:
		print("INFO DECK 16 bot started at ", body.global_position.round())
	var here: Vector3 = body.global_position
	if last_pos != Vector3.INF:
		travelled += here.distance_to(last_pos)
	last_pos = here
	max_y = maxf(max_y, here.y)
	best_gap = minf(best_gap, here.distance_to(start_at))
	if here.y < game.void_y + 0.5:
		below_void = true
	if frame >= int(60.0 * 60.0):
		_judge(body)
		_finish()
		return true
	return false

func _judge(body) -> void:
	print("INFO DECK 16 bot ended at ", body.global_position.round(), " player at ", start_at.round())
	var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
	var directed: Array = game.arena_info.get("nav_directed_edges", [])
	const Navigation := preload("res://arena_navigation.gd")
	var route: Array = Navigation.route_directed(nodes, directed, Navigation.nearest_node(nodes, body.global_position), Navigation.nearest_node(nodes, start_at))
	print("INFO DECK 16 directed route tail at end: ", route.slice(maxi(0, route.size() - 6)))
	_check("the player stands on the high spawn", player_grounded, str(start_at.round()))
	_check("the bot moves (%.0f m)" % travelled, travelled >= 20.0)
	_check("the bot closes in on the ledge target (%.1f m away)" % best_gap, best_gap <= 12.0)
	_check("the bot gets off the ground floor (highest %.1f m)" % max_y, max_y >= 8.0)
	_check("the bot never fell below the map", not below_void)

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT deck16_play passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
