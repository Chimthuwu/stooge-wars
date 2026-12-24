extends SceneTree
# Diagnostic (no pass/fail): what guns each arena puts out, and how well they are spread.
#   godot --headless --path . --script res://tools/arsenal_audit.gd
var game

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	for map in MapCatalog.ARENA_COUNT:
		if not MapCatalog.is_arena(map):
			continue
		game.arena_choice = map
		game.mp.configure(false, 0, 1, false)
		game._build_arena()
		game._start_match()
		for i in 20:
			await physics_frame
		var space = game.get_world_3d().direct_space_state
		var kinds := {}
		var guns: Array = []
		var indoor := 0
		var high := 0
		for p in game.pickups:
			if not is_instance_valid(p.node) or not game.WEAPON_KINDS.has(p.kind):
				continue
			var at: Vector3 = p.node.global_position
			guns.append(at)
			kinds[p.kind] = int(kinds.get(p.kind, 0)) + 1
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.UP * 14.0, 1)).is_empty():
				indoor += 1
			if at.y > 3.5:
				high += 1
		var lo := Vector2(INF, INF)
		var hi := -lo
		for a in guns + game.arena_info.get("spawn_points", []):
			lo = lo.min(Vector2(a.x, a.z))
			hi = hi.max(Vector2(a.x, a.z))
		# The farthest any spawn is from a gun, and the mean nearest-neighbour gap between guns.
		var worst := 0.0
		for s in game.arena_info.get("spawn_points", []):
			var near := INF
			for a in guns:
				near = minf(near, s.distance_to(a))
			worst = maxf(worst, near)
		var close := 0
		for i in guns.size():
			for j in range(i + 1, guns.size()):
				if guns[i].distance_to(guns[j]) < 6.0:
					close += 1
		# Share of a 45 m grid over the played area that has a gun within 60 m.
		var cells := 0
		var served := 0
		var x := lo.x
		while x <= hi.x:
			var z := lo.y
			while z <= hi.y:
				cells += 1
				for a in guns:
					if Vector2(a.x - x, a.z - z).length() < 60.0:
						served += 1
						break
				z += 45.0
			x += 45.0
		print("AUDIT %2d %-18s guns=%2d kinds=%2d area=%dx%d served=%d%% spawn_to_gun_max=%.0f roofed=%d high=%d crowded=%d spots=%d %s" % [map, MapCatalog.NAMES[map], guns.size(), kinds.size(), hi.x - lo.x, hi.y - lo.y, 100 * served / maxi(cells, 1), worst, indoor, high, close, game.arena_info.get("weapon_spots", []).size(), kinds])
	quit()
