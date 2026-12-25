extends SceneTree
# Measures every registered arena from what is actually built, and (in a real window) photographs it.
# Diagnostic, not a test.
#   godot --headless --path . --script res://tools/arena_survey.gd -- <folder>
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/arena_survey.gd -- <folder>
# MAPS=0,13 keeps some arenas. Writes <folder>/survey.json (merged with what is there) and, windowed,
# <folder>/<map>_<n>.png.
# "Walkable" is flood-filled on foot from the spawns and the navigation nodes over the collision:
# steps and ramps up, drops of a few metres down. Scenery you cannot reach is not counted.

const CELL := 2.5
const STEP_UP := 1.3
const DROP := 5.0
const LIMIT := 400000

var game: Node
var folder := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else "res://.godot/survey"
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)
	_run.call_deferred()

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	var maps: Array = []
	for text in OS.get_environment("MAPS").split(",", false):
		maps.append(int(text))
	if maps.is_empty():
		maps = MapCatalog.arenas()
	var file := folder + "/survey.json"
	var all := {}
	if FileAccess.file_exists(file):
		all = JSON.parse_string(FileAccess.get_file_as_string(file))
	for map: int in maps:
		var started := Time.get_ticks_msec()
		game.arena_choice = map
		game.mp.vehicles_on = true
		game.mp.configure(false, 0, 0, false)
		game.mp.env_time = 2
		game.mp.env_weather = 1
		game._build_arena()
		var built := Time.get_ticks_msec() - started
		game._start_match()
		game.screen.visible = false
		game.hud.visible = false
		for i in 30:
			game.health = 100000
			await physics_frame
		var got := _measure()
		got["name"] = MapCatalog.name_of(map)
		got["build_ms"] = built
		all[str(map)] = got
		FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(all, "  "))
		print("SURVEY ", map, " ", got.name, " ", JSON.stringify(got))
		if DisplayServer.get_name() != "headless":
			await _photograph(map)
	quit()

func _exclusions() -> Array[RID]:
	var out: Array[RID] = []
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is CharacterBody3D or node is RigidBody3D:
			out.append((node as CollisionObject3D).get_rid())
		stack.append_array(node.get_children())
	return out

# The walking graph as [positions, pairs of indices]: maps name their nodes by number or by key.
func _graph(info: Dictionary) -> Array:
	var raw_nodes = info.get("nav_nodes", [])
	var raw_edges = info.get("nav_edges", [])
	var nodes: Array = []
	var index := {}
	if raw_nodes is Dictionary:
		for key in raw_nodes:
			index[key] = nodes.size()
			nodes.append(raw_nodes[key])
	else:
		nodes = Array(raw_nodes)
	var id := func(value) -> int:
		return int(index.get(value, -1)) if not index.is_empty() else int(value)
	var edges: Array = []
	if raw_edges is Dictionary:
		for a in raw_edges:
			for b in raw_edges[a]:
				edges.append([id.call(a), id.call(b)])
	else:
		for e in raw_edges:
			if e is Dictionary:
				edges.append([id.call(e.from), id.call(e.to)])
			else:
				edges.append([id.call(e[0]), id.call(e[1])])
	return [nodes, edges]

func _measure() -> Dictionary:
	var info: Dictionary = game.arena_info
	var out := {}
	var graph := _graph(info)
	var nav: Array = graph[0]
	var edges: Array = graph[1]
	out["nav_nodes"] = nav.size()
	out["spawns"] = (info.get("spawn_points", []) as Array).size()
	# Connected pieces of the walking graph.
	var parent: Array = []
	for i in nav.size():
		parent.append(i)
	var find := func(i: int) -> int:
		while parent[i] != i:
			parent[i] = parent[parent[i]]
			i = parent[i]
		return i
	var length := 0.0
	for edge in edges:
		var a: int = edge[0]
		var b: int = edge[1]
		if a < 0 or b < 0 or a >= nav.size() or b >= nav.size():
			continue
		length += (nav[a] as Vector3).distance_to(nav[b])
		parent[find.call(a)] = find.call(b)
	var groups := {}
	for i in nav.size():
		groups[find.call(i)] = true
	out["nav_parts"] = groups.size()
	out["nav_metres"] = roundi(length)

	var other := {}
	for node: Dictionary in game.pickups:
		var kind := String(node.get("kind", "?"))
		other[kind] = int(other.get(kind, 0)) + 1
	out["weapon_spots"] = (info.get("weapon_spots", []) as Array).size()
	out["pickups"] = other
	out["vehicles"] = (info.get("vehicle_spawns", []) as Array).size()
	out["civil_traffic"] = info.has("civil_traffic")
	out["jump_pads"] = (info.get("jump_pads", []) as Array).size()

	var people := 0
	var walkers := 0
	for crowd in get_nodes_in_group("civilians"):
		people += crowd.people.size()
	out["civilians"] = people
	out["breakable"] = game.destruction.records.size() if game.destruction != null else 0
	var rails: Array = []
	for node in game.arena_root.find_children("Railway*", "Node3D", true, false):
		rails.append(String(node.name))
	out["railways"] = rails
	out.merge(_walk(info, nav))
	return out

func _walk(info: Dictionary, nav: Array) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = game.player.get_world_3d().direct_space_state
	var exclude := _exclusions()
	var void_y := float(info.get("void_y", -5.0))
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	ray.exclude = exclude
	var cast := func(from: Vector3, to: Vector3) -> Dictionary:
		ray.from = from
		ray.to = to
		return space.intersect_ray(ray)
	var seen := {}
	var queue: Array = []
	var seeds: Array = []
	seeds.append_array(info.get("spawn_points", []))
	seeds.append_array(nav)
	for at: Vector3 in seeds:
		var hit: Dictionary = cast.call(at + Vector3.UP * 0.8, at + Vector3.DOWN * 4.0)
		if hit.is_empty():
			continue
		var p: Vector3 = hit.position
		var key := Vector3i(roundi(p.x / CELL), roundi(p.y / 2.5), roundi(p.z / CELL))
		if not seen.has(key):
			seen[key] = p
			queue.append(key)
	var head := 0
	while head < queue.size() and queue.size() < LIMIT:
		var here: Vector3i = queue[head]
		head += 1
		var at: Vector3 = seen[here]
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var x := (here.x + way.x) * CELL
			var z := (here.z + way.y) * CELL
			var hit: Dictionary = cast.call(Vector3(x, at.y + STEP_UP, z), Vector3(x, at.y - DROP, z))
			if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
				continue
			var p: Vector3 = hit.position
			if p.y <= void_y:
				continue
			var key := Vector3i(here.x + way.x, roundi(p.y / 2.5), here.z + way.y)
			if seen.has(key):
				continue
			var chest := maxf(at.y, p.y) + 1.0
			if not cast.call(Vector3(at.x, chest, at.z), Vector3(p.x, chest, p.z)).is_empty():
				continue
			if not cast.call(p + Vector3.UP * 0.15, p + Vector3.UP * 1.75).is_empty():
				continue
			seen[key] = p
			queue.append(key)
	var low := Vector3.INF
	var high := -Vector3.INF
	var covered := 0
	var floors := {}
	var blocks := {}
	for key: Vector3i in seen:
		var p: Vector3 = seen[key]
		low = low.min(p)
		high = high.max(p)
		if not cast.call(p + Vector3.UP * 1.8, p + Vector3.UP * 30.0).is_empty():
			covered += 1
		var band := roundi(p.y / 4.0)
		floors[band] = int(floors.get(band, 0)) + 1
		blocks[Vector2i(floori(p.x / 60.0), floori(p.z / 60.0))] = true
	var cells := maxi(seen.size(), 1)
	var real_floors := 0
	for band in floors:
		if floors[band] > maxi(12, cells / 25):
			real_floors += 1
	return {
		"walk_area": roundi(seen.size() * CELL * CELL),
		"walk_cut_short": queue.size() >= LIMIT,
		"walk_span": [roundi(high.x - low.x), roundi(high.y - low.y), roundi(high.z - low.z)],
		"covered_share": snappedf(covered / float(cells), 0.01),
		"floors": real_floors,
		"zones_60m": blocks.size(),
	}

# Six standing views spread over the walking graph, each looking the way there is most to see, and
# one from high up.
func _photograph(map: int) -> void:
	var nav: Array = _graph(game.arena_info)[0]
	if nav.is_empty():
		nav = game.arena_info.get("spawn_points", [])
	if nav.is_empty():
		return
	var camera := Camera3D.new()
	camera.fov = 80.0
	camera.far = 6000.0
	root.add_child(camera)
	camera.make_current()
	var picked: Array = [nav[0]]
	while picked.size() < 6:
		var best: Vector3 = nav[0]
		var far := -1.0
		for p: Vector3 in nav:
			var near := 1e9
			for q: Vector3 in picked:
				near = minf(near, p.distance_to(q))
			if near > far:
				far = near
				best = p
		picked.append(best)
	var centre := Vector3.ZERO
	var reach := 20.0
	for p: Vector3 in nav:
		centre += p / nav.size()
	for p: Vector3 in nav:
		reach = maxf(reach, Vector2(p.x - centre.x, p.z - centre.z).length())
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var shots: Array = []
	for p: Vector3 in picked:
		var eye := p + Vector3.UP * 1.7
		var best := Vector3.FORWARD
		var most := -1.0
		for turn in 8:
			var way := Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 8.0)
			var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * 120.0, 1)
			var hit := space.intersect_ray(ray)
			var open := 120.0 if hit.is_empty() else eye.distance_to(hit.position)
			# A little favour to looking inwards, where the map is.
			open *= 1.0 + 0.3 * maxf(0.0, way.dot((centre - eye).normalized()))
			if open > most:
				most = open
				best = way
		shots.append([eye, eye + best * 10.0 + Vector3.UP * 0.9])
	shots.append([centre + Vector3(reach * 0.65, reach * 0.55 + 18.0, reach * 0.9), centre])
	for n in shots.size():
		camera.global_position = shots[n][0]
		camera.look_at(shots[n][1], Vector3.UP)
		for i in 20:
			game.player.global_position = (shots[n][0] as Vector3) + Vector3.UP * 300.0
			game.player.velocity = Vector3.ZERO
			game.health = 100000
			for part in game.viewmodel_container.find_children("*", "VisualInstance3D", true, false):
				part.layers = 0
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("%s/%d_%d.png" % [folder, map, n])
	camera.queue_free()
