extends RefCounted
# Arena navigation: the shared node-graph helpers bots use, and the movement numbers that used to
# live inside the Deadhall map. Kept apart from any one arena so removing a map cannot take the
# bot navigation with it.

const BOT_SPEED := 5.6
const BOT_STRAFE_SPEED := 6.4
const NAV_REACH := 1.0
const NAV_REPLAN := 0.5
const NAV_STUCK_TIME := 1.2
const NAV_BLOCK_TIME := 6.0
const NAV_UNSTICK_TIME := 6.0

# The closest node to a point, weighting height double so a node on the floor below is not
# mistaken for one on this floor.
static func nearest_node(nodes: Dictionary, pos: Vector3) -> String:
	var best := ""
	var best_distance := INF
	for id in nodes:
		var point: Vector3 = nodes[id]
		var delta := point - pos
		var distance := Vector3(delta.x, delta.y * 2.0, delta.z).length()
		if distance < best_distance:
			best = str(id)
			best_distance = distance
	return best

# Who is joined to whom, in the order of the edges. A big map has hundreds of edges, and walking them all
# for every node of every search was a 40 ms hitch with a few bots about. The last few lists are kept:
# foot and vehicle graphs of one map take turns.
static var _known: Array = []
static func _links(edges: Array) -> Dictionary:
	for entry: Array in _known:
		if is_same(entry[0], edges) and entry[1] == edges.size():
			return entry[2]
	var links := {}
	for edge in edges:
		var a := str(edge[0])
		var b := str(edge[1])
		if not links.has(a): links[a] = []
		links[a].append(b)
		if a != b:
			if not links.has(b): links[b] = []
			links[b].append(a)
	_known.push_front([edges, edges.size(), links])
	if _known.size() > 4:
		_known.pop_back()
	return links

# Dijkstra over the map's edges. Returns the node ids from `from_id` to `to_id`, inclusive.
static func route(nodes: Dictionary, edges: Array, from_id: String, to_id: String, blocked: Array = []) -> Array:
	if not nodes.has(from_id) or not nodes.has(to_id):
		return []
	var links := _links(edges)
	var costs := {from_id: 0.0}
	var previous := {}
	var pending: Array = [from_id]
	while not pending.is_empty():
		var best_index := 0
		for index in range(1, pending.size()):
			if float(costs[pending[index]]) < float(costs[pending[best_index]]):
				best_index = index
		var current: String = pending.pop_at(best_index)
		if current == to_id:
			break
		for next: String in links.get(current, []):
			if next.is_empty() or (blocked.has(next) and next != to_id):
				continue
			var current_pos: Vector3 = nodes[current]
			var next_pos: Vector3 = nodes[next]
			var cost: float = float(costs[current]) + current_pos.distance_to(next_pos)
			if not costs.has(next) or cost < float(costs[next]):
				costs[next] = cost
				previous[next] = current
				if not pending.has(next): pending.append(next)
	if not costs.has(to_id):
		return []
	var result: Array = [to_id]
	var cursor := to_id
	while cursor != from_id:
		cursor = str(previous.get(cursor, ""))
		if cursor.is_empty(): return []
		result.push_front(cursor)
	return result

# Every node reachable from a start, for a test that has to prove connectivity rather than
# trusting that a list of edges looks complete.
static func reachable(nodes: Dictionary, edges: Array, from_id: String) -> Dictionary:
	var seen := {from_id: true}
	var pending: Array = [from_id]
	while not pending.is_empty():
		var current: String = pending.pop_back()
		for edge in edges:
			var next := ""
			if edge[0] == current: next = str(edge[1])
			elif edge[1] == current: next = str(edge[0])
			if next.is_empty() or seen.has(next) or not nodes.has(next):
				continue
			seen[next] = true
			pending.append(next)
	return seen

# Directed Dijkstra over edges `[{"from": a, "to": b, ...}]`. Respects one-way drop-downs,
# teleporters and jump links without allowing bots to try climbing backwards up a sheer wall.
static func route_directed(nodes: Dictionary, directed_edges: Array, from_id: String, to_id: String) -> Array:
	if not nodes.has(from_id) or not nodes.has(to_id):
		return []
	if from_id == to_id:
		return [from_id]
	var adj := {}
	for edge in directed_edges:
		var a := str(edge.get("from", ""))
		var b := str(edge.get("to", ""))
		if a.is_empty() or b.is_empty():
			continue
		if not adj.has(a):
			adj[a] = []
		adj[a].append(edge)
	var costs := {from_id: 0.0}
	var previous := {}
	var pending: Array = [from_id]
	while not pending.is_empty():
		var best_index := 0
		for index in range(1, pending.size()):
			if float(costs[pending[index]]) < float(costs[pending[best_index]]):
				best_index = index
		var current: String = pending.pop_at(best_index)
		if current == to_id:
			break
		for edge in adj.get(current, []):
			var next := str(edge["to"])
			if not nodes.has(next):
				continue
			var current_pos: Vector3 = nodes[current]
			var next_pos: Vector3 = nodes[next]
			var step_cost: float = 2.0 if bool(edge.get("special", false)) else current_pos.distance_to(next_pos)
			var cost: float = float(costs[current]) + step_cost
			if not costs.has(next) or cost < float(costs[next]):
				costs[next] = cost
				previous[next] = current
				if not pending.has(next):
					pending.append(next)
	if not costs.has(to_id):
		return []
	var result: Array = [to_id]
	var cursor := to_id
	while cursor != from_id:
		cursor = str(previous.get(cursor, ""))
		if cursor.is_empty():
			return []
		result.push_front(cursor)
	return result
