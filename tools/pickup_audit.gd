extends SceneTree
# Diagnostic (no pass/fail): for every arena, how well health, power and guns cover the places a player
# actually goes (its navigation nodes), which kinds are missing, and which far-flung spots have nothing.
#   godot --headless --path . --script res://tools/pickup_audit.gd
#   ONLY=8 ...  one arena
var game

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _nearest(p: Vector3, list: Array) -> float:
	var best := INF
	for q in list:
		best = minf(best, p.distance_to(q))
	return best

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	var only := OS.get_environment("ONLY")
	for map in MapCatalog.ARENA_COUNT:
		if not MapCatalog.is_arena(map) or (only != "" and int(only) != map):
			continue
		game.arena_choice = map
		game.mp.configure(false, 0, 1, false)
		game._build_arena()
		game._start_match()
		for i in 20:
			await physics_frame
		var guns: Array = []
		var health: Array = []
		var power: Array = []
		var other := {}
		for p in game.pickups:
			if not is_instance_valid(p.node):
				continue
			var at: Vector3 = p.node.global_position
			if game.WEAPON_KINDS.has(p.kind):
				guns.append(at)
			elif p.kind == "health":
				health.append(at)
			elif p.kind == "flak" or p.kind == "energy":
				power.append(at)
			else:
				other[p.kind] = int(other.get(p.kind, 0)) + 1
		var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
		var void_y: float = float(game.arena_info.get("void_y", -5.0))
		var seen := 0
		var far_gun := 0
		var far_health := 0
		var worst_gun := 0.0
		var worst_gun_at := Vector3.ZERO
		var worst_health := 0.0
		var worst_health_at := Vector3.ZERO
		var degree := {}
		for e in game.arena_info.get("nav_edges", []):
			degree[e[0]] = int(degree.get(e[0], 0)) + 1
			degree[e[1]] = int(degree.get(e[1], 0)) + 1
		var dead_ends: Array = []
		var all: Array = guns + health + power
		for key in nodes:
			var n: Vector3 = nodes[key]
			if n.y < void_y + 1.0:
				continue
			seen += 1
			var g := _nearest(n, guns)
			var h := _nearest(n, health)
			if g > 60.0:
				far_gun += 1
			if h > 80.0:
				far_health += 1
			if g > worst_gun:
				worst_gun = g
				worst_gun_at = n
			if h > worst_health:
				worst_health = h
				worst_health_at = n
			if int(degree.get(key, 0)) == 1 and _nearest(n, all) > 25.0:
				dead_ends.append(n)
		# Pickups no bot can walk to: nothing in the navigation graph within 10 m.
		var lonely: Array = []
		for at in all:
			if _nearest(at, nodes.values()) > 10.0:
				lonely.append(at.snappedf(1.0))
		var spawn_h := 0.0
		for s in game.arena_info.get("spawn_points", []):
			spawn_h = maxf(spawn_h, _nearest(s, health))
		print("PICKUPS %2d %-20s guns=%2d health=%2d power=%2d other=%s nodes=%d farGun>60=%d%% farHealth>80=%d%% worstGun=%.0f@%s worstHealth=%.0f@%s spawnToHealth=%.0f deadEndsBare=%d %s unreachableByBots=%d %s" % [
			map, MapCatalog.NAMES[map], guns.size(), health.size(), power.size(), other, seen,
			100 * far_gun / maxi(seen, 1), 100 * far_health / maxi(seen, 1),
			worst_gun, worst_gun_at.snappedf(1.0), worst_health, worst_health_at.snappedf(1.0), spawn_h, dead_ends.size(),
			str(dead_ends.slice(0, 3).map(func(v): return v.snappedf(1.0))), lonely.size(), str(lonely.slice(0, 3))])
	quit()
