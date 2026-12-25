extends RefCounted
# Where a swarm match makes its stand: the players start and come back there and the waves close on it.
# Worked out from the map (many ways in and out, guns near, off the edge), unless the map names its own.
# Every machine gets the same answer from the map alone, so a room agrees without being told.

const Nav := preload("res://arena_navigation.gd")
const Population := preload("res://swarm/population.gd")
const OVERRIDE := {}   # map index -> Vector3, where the reckoning picks badly

static func point(game) -> Vector3:
	var map: int = game.arena_choice
	if OVERRIDE.has(map):
		return OVERRIDE[map]
	var spawns: Array = game.arena_info.get("spawn_points", [])
	if spawns.is_empty():
		return game.player.global_position
	var guns: Array = game.arena_info.get("weapon_spots", [])
	var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
	var ways := {}
	for edge in game.arena_info.get("nav_edges", []):
		for end in [edge[0], edge[1]]:
			ways[end] = int(ways.get(end, 0)) + 1
	var best: Vector3 = spawns[0]
	var cost := -INF
	for s: Vector3 in spawns:
		var score := 0.0
		if not nodes.is_empty():
			score += int(ways.get(Nav.nearest_node(nodes, s), 0)) * 3.0
			# Ways out: graph nodes within 30 m on distinct bearings.
			var bearings := {}
			for id in nodes:
				var d: Vector3 = nodes[id] - s
				if d.length() < 30.0 and d.length() > 6.0 and absf(d.y) < 4.0:
					bearings[int(round(atan2(d.z, d.x) / (PI / 4)))] = true
			score += bearings.size() * 4.0
		for g: Vector3 in guns:
			if g.distance_to(s) < 22.0:
				score += 3.0
		score -= s.length() * 0.02   # not out on the very edge of the map
		if score > cost:
			cost = score
			best = s
	return best

# The ground under a spot, or the spot itself.
static func floor_at(game, at: Vector3, fallback: Vector3) -> Vector3:
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 4.0, 1))
	return fallback if hit.is_empty() else hit.position + Vector3.UP * 0.1

# A room stands close together: the first on the spot, the others a step or two round it.
static func slot_spot(game, rally: Vector3, slot: int) -> Vector3:
	var offset := Vector3(1.6, 0, 0).rotated(Vector3.UP, slot * 1.3) * (0.0 if slot == 0 else 1.0)
	return floor_at(game, rally + offset, rally)

# The breather between waves: longer where there is further to go for supplies.
static func rest_time(game, usual: float) -> float:
	return clampf(usual * Population.size(game.arena_choice), 18.0, 45.0)

# In a room: how many have said they are ready, out of how many are playing.
static func tally(game, mine: bool) -> Vector2i:
	var ready := int(mine)
	var playing := 1
	for id in game.mp.peers:
		var p: Dictionary = game.mp.peers[id]
		if int(id) != game.mp.me() and p.get("playing", false) and not p.get("bot", false):
			playing += 1
			ready += int(p.get("ready", false))
	return Vector2i(ready, playing)

## Puts this machine's player on the stand, looking down the longest way out.
static func place(game, rally: Vector3) -> void:
	if game.player == null:
		return
	var at := slot_spot(game, rally, maxi(0, game.mp.fighters().find(game.mp.me())))
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var longest := 0.0
	for k in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 16.0)
		var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.3, at + Vector3.UP * 1.3 + way * 60.0, 1))
		var open: float = 60.0 if ray.is_empty() else ray.position.distance_to(at)
		if open > longest + 1.0:
			longest = open
			game.player.rotation = Vector3(0, TAU * k / 16.0, 0)
	game.camera.rotation = Vector3.ZERO
