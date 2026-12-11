extends SceneTree
# Plays each UT arena with bots for a few hundred frames and reports what they did:
#   godot --headless --path . --script res://tools/ut_play.gd
# Proves the arenas work under the game's own spawn, navigation and combat code.

var game: Node
var started := false
var frame := 0
var sample_from := 240
var samples := {}      # bot id -> {moved, min_y, max_y, stuck_frames, last}
var arenas: Array = []
var current := 0
var report: Array = []
var max_proj := 0
var high := false          # keep the player on the highest nav node so bots must climb
var probe_target := Vector3.INF

func _initialize() -> void:
	high = OS.get_cmdline_user_args().has("high")
	arenas = [7, 8, 9]
	var scene: PackedScene = load("res://Main.tscn")
	game = scene.instantiate()
	root.add_child(game)
	game.arena_choice = arenas[0]

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		# mp only exists once the scene's _ready has run, so set it here, not in _initialize.
		game.mp.bot_count = 3
		game.mp.skill = 2
		game._build_arena()
		return false
	if frame == 4:
		game._start_match()
		started = true
		return false
	# Teleport pads: stand on the first one and check the destination is reached.
	if frame == 6 and not game.teleports.is_empty():
		probe_target = game.teleports[0].target
		game.player.global_position = game.teleports[0].pos + Vector3.UP * 0.2
		game.player.velocity = Vector3.ZERO
	if frame == 9 and probe_target != Vector3.INF:
		var reached: bool = game.player.global_position.distance_to(probe_target) < 3.0
		print("teleport probe: %s (at %s)" % ["ok" if reached else "FAILED", _fmt(game.player.global_position)])
		game.player.global_position = game.get_player_spawn()
		probe_target = Vector3.INF
	if high and frame > 10 and frame % 30 == 0:
		var best := Vector3.INF
		for node_name in game.arena_info.get("nav_nodes", {}):
			var at: Vector3 = game.arena_info.nav_nodes[node_name]
			if best == Vector3.INF or at.y > best.y:
				best = at
		if best != Vector3.INF:
			game.player.global_position = best + Vector3.UP * 0.3
			game.player.velocity = Vector3.ZERO
	_collect()
	if frame >= sample_from + 3600:
		_finish_arena()
		if current + 1 >= arenas.size():
			for line in report:
				print(line)
			quit()
			return true
		current += 1
		frame = 0
		sample_from = 200
		samples.clear()
		game.arena_choice = arenas[current]
		game._build_arena()
		game.mp.refresh()
		game.mp.respawn_bots.call_deferred()
	return false

func _collect() -> void:
	if not started or frame < sample_from:
		return
	max_proj = maxi(max_proj, game.projectiles.size() + game.bot_projectiles.size())
	for id in game.mp.bots:
		var fighter = game.mp.bots[id]
		if not is_instance_valid(fighter) or not is_instance_valid(fighter.bot):
			continue
		var bot = fighter
		var state: Dictionary = samples.get(id, {"moved": 0.0, "min_y": bot.bot.global_position.y, "max_y": bot.bot.global_position.y, "stuck": 0, "last": bot.bot.global_position})
		var pos: Vector3 = bot.bot.global_position
		var moved: float = (pos - state.last).length()
		state.moved += minf(moved, 1.0)
		if moved < 0.02:
			state.stuck += 1
			if state.stuck > float(state.get("max_stuck", 0)):
				state.still_at = pos
				state.still_near_player = pos.distance_to(game.player.global_position)
				state.still_mode = fighter.bot_route_mode
				state.still_entry = fighter.bot_route_entry
				state.still_target = fighter.pursuit_target if "pursuit_target" in fighter else Vector3.ZERO
		else:
			state.stuck = 0
		state.max_stuck = maxf(float(state.get("max_stuck", 0)), float(state.stuck))
		state.min_y = minf(state.min_y, pos.y)
		state.max_y = maxf(state.max_y, pos.y)
		state.last = pos
		state.weapon = fighter.gun
		state.final = pos
		samples[id] = state

func _fmt(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]

func _finish_arena() -> void:
	var name: String = game._arena_name()
	var lines: Array = ["", "=== %s (choice %d) — bots %d ===" % [name, game.arena_choice, game.mp.bots.size()]]
	lines.append("player spawn %s   state %s" % [game.get_player_spawn(), game.game_state])
	var total_moved := 0.0
	var worst_stuck := 0.0
	var low := 999.0
	var high := -999.0
	for id in samples:
		var s: Dictionary = samples[id]
		total_moved += s.moved
		worst_stuck = maxf(worst_stuck, float(s.get("max_stuck", 0)))
		low = minf(low, s.min_y)
		high = maxf(high, s.max_y)
	lines.append("bot travel total %.0fm   longest still %.2fs   y range %.1f..%.1f   peak shots in flight %d" % [total_moved, worst_stuck / 60.0, low, high, max_proj])
	lines.append("kills %s   projectiles %d   player health %d (started 100)" % [str(game.mp.scores), game.projectiles.size(), int(game.player.get_meta("health", 100))])
	max_proj = maxi(max_proj, game.projectiles.size() + game.bot_projectiles.size())
	for id in samples:
		var s: Dictionary = samples[id]
		lines.append("  bot %s gun %d at %s  still %.1fs at %s (%.1fm from player) mode %s entry %s" % [id, int(s.get("weapon", 0)), _fmt(s.get("final", Vector3.ZERO)), float(s.get("max_stuck", 0)) / 60.0, _fmt(s.get("still_at", Vector3.ZERO)), float(s.get("still_near_player", 99.0)), str(s.get("still_mode", "")), _fmt(s.get("still_entry", Vector3.ZERO))])
	report.append("\n".join(lines))
