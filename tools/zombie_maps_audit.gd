extends SceneTree
# Which arenas can host the Zombie Apocalypse: builds each one and reports its walking graph (nodes,
# edges, how much of it is one connected piece), spawns, weapon spots, civilians and size. Diagnostic.
#   godot --headless --path . --script res://tools/zombie_maps_audit.gd [-- 3 8 12]
const Nav := preload("res://arena_navigation.gd")
var g
func _initialize():
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	var only := OS.get_cmdline_user_args()
	for i in MapCatalog.SKY:
		if not only.is_empty() and not str(i) in only: continue
		if i == MapCatalog.JURASSIC: continue
		g.arena_choice = i
		g.mp.vehicles_on = false
		g.game_state = "title"
		g._build_arena()
		await physics_frame
		await physics_frame
		var info: Dictionary = g.arena_info
		var nodes: Dictionary = info.get("nav_nodes", {})
		var edges: Array = info.get("nav_edges", [])
		var graph := {}
		for id in nodes: graph[id] = []
		for e in edges:
			if graph.has(e[0]) and graph.has(e[1]):
				graph[e[0]].append(e[1]); graph[e[1]].append(e[0])
		var best := 0
		var seen := {}
		for id in graph:
			if seen.has(id): continue
			var q := [id]; seen[id] = true; var n := 0
			while not q.is_empty():
				var c = q.pop_back(); n += 1
				for m in graph[c]:
					if not seen.has(m): seen[m] = true; q.append(m)
			best = maxi(best, n)
		var box := AABB()
		var first := true
		for id in nodes:
			var p: Vector3 = nodes[id]
			if first: box = AABB(p, Vector3.ZERO); first = false
			else: box = box.expand(p)
		var people := 0
		for crowd in g.get_tree().get_nodes_in_group("civilians"):
			if crowd.is_inside_tree() and g.arena_root.is_ancestor_of(crowd): people += crowd.people.size()
		print("MAP %d %s nodes=%d edges=%d biggest=%d spawns=%d weapons=%d civilians=%d size=%s void=%s" % [i, MapCatalog.NAMES[i], nodes.size(), edges.size(), best, info.get("spawn_points", info.get("spawns", [])).size(), info.get("weapon_spots", []).size(), people, box.size.round(), info.get("void_y", -5)])
	quit()
