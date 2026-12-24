extends SceneTree
# Bots, alone with one target, walked across every Arena Match map:
#   godot --headless --path . --script res://tools/arena_play.gd
#
# One bot and the player parked somewhere awkward - across the map, on a floating deck, down in
# Helix's pit - so the only thing pulling the bot anywhere is the route it has to find. It has to
# close the distance, and where the target is up or down it has to change height to get there.
#
# A connected graph is not proof of a route, so nothing here trusts one: every gate is measured
# from where the bot's body actually went.

const Navigation := preload("res://arena_navigation.gd")
var MAPS_ALL := [MapCatalog.BRIDGEWORKS, MapCatalog.FOUNDRY, MapCatalog.HELIX,
	MapCatalog.YARD, MapCatalog.PSYCHOSIS_BASIN, MapCatalog.QUARRY, MapCatalog.DUSTBOWL, MapCatalog.LOWLINE, MapCatalog.BLACKWATER_LOCK, MapCatalog.VICE_DISTRICT] + MapCatalog.VAULT.keys()
var MAPS := MAPS_ALL.duplicate()
const SECONDS := 60.0

var game: Node
var frame := 0
var began := 0            # physics tick the current run started on
var index := 0
var state := "build"
var start_at := Vector3.ZERO
var best_gap := INF
var travelled := 0.0
var last_pos := Vector3.ZERO
var start_y := 0.0
var max_y := -INF
var min_y := INF
var still := 0
var notes: Array = []
var passed := 0
var failed := 0

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s%s" % ["PASS" if ok else "FAIL", name, (" (" + detail + ")") if not detail.is_empty() else ""])

func _initialize() -> void:
	# ONLY=6,8 limits the sweep to those map indices, for running the suite in pieces.
	var only := OS.get_environment("ONLY")
	if only != "":
		var ids := only.split(",", false)
		MAPS = MAPS.filter(func(m): return str(m) in ids)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	Engine.time_scale = 4.0

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if game.game_state != "title":
		game.game_state = "playing"
	frame += 1
	if state == "build":
		if index >= MAPS.size():
			_finish()
			return true
		seed(8128 + MAPS[index])
		game.arena_choice = MAPS[index]
		game.mp.bot_count = 1
		game.mp.skill = 1
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		game.game_state = "playing"
		_place_bot()
		start_at = _park()
		start_y = start_at.y
		best_gap = INF
		travelled = 0.0
		max_y = -INF
		min_y = INF
		still = 0
		last_pos = Vector3.INF
		frame = 0
		began = Engine.get_physics_frames()
		state = "run"
		return false
	# Hold the player still where the test put them; a bot that kills them is not the subject.
	game.health = 100.0
	game.player.global_position = start_at
	game.player.velocity = Vector3.ZERO
	var body = _bot_body()
	if body == null:
		return false
	var here: Vector3 = body.global_position
	if last_pos != Vector3.INF:
		var step := here.distance_to(last_pos)
		travelled += step
		if step < 0.02:
			still += 1
			if still > int(10.0 * 60.0):
				notes.append("stood still at %.1f m" % here.y)
				still = 0
		else:
			still = 0
	last_pos = here
	max_y = maxf(max_y, here.y)
	min_y = minf(min_y, here.y)
	var gap := here.distance_to(start_at)
	best_gap = minf(best_gap, maxf(0.0, gap))
	if here.y < game.void_y + 0.5:
		notes.append("fell below the map")
	if Engine.get_physics_frames() - began >= int(SECONDS * 60.0):
		_judge(body)
		index += 1
		state = "build"
	return false

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT arena_play passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _bot_body():
	for id in game.mp.bots:
		var fighter = game.mp.bots[id]
		if is_instance_valid(fighter) and is_instance_valid(fighter.bot):
			return fighter.bot
	return null

# The bot is put where the map's first spawn is rather than left to the spawn shuffle: a random
# corner can be 150 m from the target on the two big maps, which the clock, not the route, decides.
func _place_bot() -> void:
	var body = _bot_body()
	var spawns: Array = game.arena_info.get("spawn_points", [])
	if body == null or spawns.is_empty():
		return
	var spot: Vector3 = spawns[0].position if spawns[0] is Node3D else spawns[0]
	body.global_position = spot + Vector3(0, 0.6, 0)
	body.velocity = Vector3.ZERO

# Somewhere the bot has to work to reach, per map.
func _park() -> Vector3:
	match game.arena_choice:
		MapCatalog.ORBITAL_SIEGE: return Vector3(0,8.2,-35)
		MapCatalog.KICKFLIP_DISTRICT: return Vector3(0,0.2,116)
		MapCatalog.NEON_SHORES: return Vector3(0,0.2,121)
		MapCatalog.FOGBOUND: return Vector3(0,0.2,0)
		MapCatalog.REDLINE_CITY: return Vector3(-30,0.2,-60)     # the origin is inside an office block
		MapCatalog.BRIDGEWORKS:
			return Vector3(-30.0, 1.3, -30.0)
		MapCatalog.FOUNDRY:
			return Vector3(-26.0, 1.3, -26.0)
		MapCatalog.HELIX:
			# Down in the lower chamber: the route in is a hole, the route out is the ramp chain.
			return Vector3(-4.0, -7.6, -4.0)
		MapCatalog.YARD:
			# Up on the south-west deck over the lanes (the flight lands on its edge at x -26),
			# which is only reachable by the ramps.
			return Vector3(-26.0, 11.4, -46.0)
		MapCatalog.PSYCHOSIS_BASIN:
			# Out on the north platform, over the water.
			return Vector3(0.0, 6.3, -63.0)
		MapCatalog.QUARRY:
			# Up on the stone plateau, which only the four ramps reach.
			return Vector3(0.0, 4.4, 0.0)
		MapCatalog.DUSTBOWL:
			# The west base's sniper roost: stairs, a roof and a ramp up from the hall.
			return Vector3(-194.0, 15.2, -37.0)
		MapCatalog.LOWLINE:
			# The radio roof at 14 m: the walkway, then one of two stairs.
			return Vector3(77.0, 14.2, -13.0)
		MapCatalog.BLACKWATER_LOCK:
			# The gantry's middle, at 6 m: stairs from either bank.
			return Vector3(0.0, 6.2, 0.0)
		MapCatalog.VICE_DISTRICT:
			# The casino mezzanine at 8 m, up a lobby stair.
			return Vector3(-31.0, 8.2, -48.0)
	return Vector3.ZERO

func _judge(body) -> void:
	var name: String = MapCatalog.name_of(game.arena_choice)
	var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
	var edges: Array = game.arena_info.get("nav_edges", [])
	var route: Array = Navigation.route(nodes, edges, Navigation.nearest_node(nodes, body.global_position), Navigation.nearest_node(nodes, start_at))
	print("INFO ", name, " route ", route, " bot at ", body.global_position.round())
	_check("%s the bot moves (%.0f m)" % [name, travelled], travelled >= 20.0)
	_check("%s the bot closes in on the target (%.1f m away)" % [name, best_gap], best_gap <= 12.0)
	var climb := max_y - start_y
	var drop := start_y - min_y
	match game.arena_choice:
		MapCatalog.HELIX:
			# The target is already 7.6 m down; the bot has to get down there with it.
			_check("%s the bot goes down into the pit (lowest %.1f m)" % [name, min_y], min_y <= -7.0)
		MapCatalog.YARD:
			# The deck over the lanes is at 11 m: the bot has to be up there, not under it.
			_check("%s the bot climbs to the deck over the lanes (highest %.1f m)" % [name, max_y], max_y >= 10.5)
		MapCatalog.PSYCHOSIS_BASIN:
			_check("%s the bot gets off the main deck (highest %.1f m)" % [name, max_y], max_y >= 5.0)
		_:
			_check("%s the bot reaches the far corner (%.1f m away)" % [name, best_gap], best_gap <= 9.0)
	_check("%s no bot was stuck (notes: %s)" % [name, str(notes)], notes.is_empty())
	notes.clear()
