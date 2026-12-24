extends SceneTree
# (MAP=midnight does Midnight Interchange instead, into vault/midnight_walkways.gd.)
# Finds the way on foot from every spawn, gun and pickup of Redline City to the nearest street, over the
# real collision, and writes them to vault/redline_walkways.gd for the bots' route graph. Run it after
# moving a building, a spawn or a gun:  godot --headless --path . --script res://tools/redline_walkways.gd

const CELL := 1.5
const STEP := 1.0           # up or down in one cell: a 30 degree ramp
var midnight := OS.get_environment("MAP") == "midnight"
var out_file := "res://vault/%s_walkways.gd" % ("midnight" if midnight else "redline")
const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var game
var corners := {}          # every corner written, by its place in tenths of a metre
var space: PhysicsDirectSpaceState3D
var ray := PhysicsRayQueryParameters3D.new()
var body := PhysicsShapeQueryParameters3D.new()

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)
	_run.call_deferred()

# The floor under `at`, looked for from a little above it; NAN where a body does not fit.
func _stand(at: Vector3, reach := STEP) -> float:
	ray.from = at + Vector3.UP * (reach + 0.1)
	ray.to = at + Vector3.DOWN * (reach + 0.1)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.75:
		return NAN
	body.transform = Transform3D(Basis(), hit.position + Vector3.UP * 1.2)
	return hit.position.y if space.intersect_shape(body, 1).is_empty() else NAN

# Can it be walked in a straight line?
func _straight(a: Vector3, b: Vector3) -> bool:
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	var y := a.y
	for i in range(1, int(flat / 0.5) + 1):
		var p := a.lerp(b, minf(1.0, i * 0.5 / flat))
		y = _stand(Vector3(p.x, y, p.z), 0.5)
		if is_nan(y):
			return false
	return absf(y - b.y) < 0.6

func _way(from: Vector3, streets: Array) -> Array:
	var y := _stand(from, 1.6)
	if is_nan(y):
		return []
	var start := Vector3i(0, 0, 0)
	var spot := {start: Vector3(from.x, y, from.z)}
	var cost := {start: 0.0}
	var back := {}
	var closed := {}
	var open := {0: [start]}      # by whole metres walked
	var shelf := 0
	var looked := 0
	while looked < 40000:
		while shelf < 400 and open.get(shelf, []).is_empty():
			shelf += 1
		if shelf >= 400:
			break
		var here: Vector3i = open[shelf].pop_back()
		if closed.has(here):
			continue
		closed[here] = true
		looked += 1
		var p: Vector3 = spot[here]
		for street: Vector3 in streets:
			if absf(street.y - p.y) < 0.8 and Vector2(street.x - p.x, street.z - p.z).length() < 14.0 and _straight(p, street):
				var out: Array = [street]
				var at := here
				while true:
					out.append(spot[at])
					if not back.has(at):
						break
					at = back[at]
				out.reverse()
				return out
		for side: Vector2i in SIDES:
			var q := Vector3(from.x + (here.x + side.x) * CELL, p.y, from.z + (here.z + side.y) * CELL)
			var floor_y := _stand(q)
			if is_nan(floor_y):
				continue
			var key := Vector3i(here.x + side.x, roundi(floor_y / 2.0), here.z + side.y)
			if closed.has(key):
				continue
			q.y = floor_y
			var middle := _stand(p.lerp(q, 0.5), 0.6)
			if is_nan(middle):
				continue
			var spent: float = cost[here] + p.distance_to(q)
			if spent < cost.get(key, INF):
				cost[key] = spent
				spot[key] = q
				back[key] = here
				if not open.has(int(spent)):
					open[int(spent)] = []
				open[int(spent)].append(key)
	return []

# As few corners as will do, none further apart than the bots like.
func _pull(way: Array) -> Array:
	var out: Array = [way[0]]
	var i := 0
	while i < way.size() - 1:
		var far := i + 1
		for j in range(i + 2, way.size()):
			if way[i].distance_to(way[j]) > 18.0:
				break
			if _straight(way[i], way[j]):
				far = j
		out.append(way[far])
		i = far
	return out

func first_door(info: Dictionary) -> int:
	for id: String in info.nav_nodes:
		if id.begins_with("d"):
			return int(id.substr(1))
	return 0

func _key(at: Vector3) -> Vector3i:
	return Vector3i((at * 10.0).round())

func _line(way: Array) -> String:
	var words := PackedStringArray()
	for q: Vector3 in _pull(way):
		if q != way[-1]:
			corners[_key(q)] = q
		words.append("Vector3(%.1f, %.1f, %.1f)" % [q.x, q.y, q.z])
	return "\t[%s]," % ", ".join(words)

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	game._set_arena(MapCatalog.MIDNIGHT if midnight else MapCatalog.REDLINE_CITY)
	for i in 5:
		await physics_frame
	space = game.get_world_3d().direct_space_state
	var movers: Array[RID] = []
	for node in game.find_children("*", "PhysicsBody3D", true, false):
		if node is CharacterBody3D or node.has_method("civilian_hurt"):
			movers.append(node.get_rid())
	ray.collision_mask = 1
	ray.exclude = movers
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.48
	capsule.height = 1.6
	body.shape = capsule
	body.collision_mask = 1
	body.exclude = movers
	var info: Dictionary = game.arena_info
	var streets: Array = []
	for id: String in info.nav_nodes:
		if id.begins_with("r"):
			streets.append(info.nav_nodes[id] - Vector3.UP * 0.2)
	var points: Array = []
	for list: Array in [info.spawn_points, info.weapon_spots, info.pickups]:
		for entry in list:
			points.append(entry.position if entry is Node3D else (entry.pos if entry is Dictionary else entry))
	var lines := PackedStringArray()
	var lost := 0
	for p: Vector3 in points:
		var way := _way(p, streets)
		if way.is_empty():
			lost += 1
			var better := ""
			for ring in [2.0, 4.0, 6.0, 9.0, 12.0]:
				for i in 12:
					var q: Vector3 = p + Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) * ring
					if better == "" and not is_nan(_stand(q, 0.6)) and not _way(q, streets).is_empty():
						better = str(q.snappedf(0.5))
			print("NO WAY from ", p.snappedf(0.1), ", but there is one from ", better)
		elif midnight or absf(p.y - 6.5) > 0.01:
			# A walk-in unit's roof is only checked: with nodes up there, a bot indoors would take the
			# one overhead for its nearest and walk into a wall under it.
			lines.append(_line(way))
	# Round the inside of every walk-in unit, from its doorway.
	for id: String in info.nav_nodes:
		if not id.begins_with("d") or int(id.substr(1)) % 2 != first_door(info) % 2:
			continue
		var outside: Vector3 = info.nav_nodes[id] - Vector3.UP * 0.2
		var inside: Vector3 = info.nav_nodes["d%d" % (int(id.substr(1)) + 1)] - Vector3.UP * 0.2
		var ahead := (inside - outside).normalized()
		var across := ahead.cross(Vector3.UP)
		for deep in [4.0, 10.0, 16.0]:
			for side in [-4.6, 4.6]:
				var p: Vector3 = inside + ahead * deep + across * side
				if is_nan(_stand(p, 0.4)):
					continue
				var way := _way(p, [inside])
				# One that goes out and round the building is no way about the inside.
				if not way.is_empty() and way.size() * CELL < deep + 14.0:
					lines.append(_line(way))
	# Neighbours with a clear walk between them are joined, or a bot half way between two nodes turns
	# back and forth as first one and then the other is its nearest.
	for id: String in info.nav_nodes:
		if not id.begins_with("w"):
			corners[_key(info.nav_nodes[id] - Vector3.UP * 0.2)] = info.nav_nodes[id] - Vector3.UP * 0.2
	var links := PackedStringArray()
	var keys: Array = corners.keys()
	for i in keys.size():
		var a: Vector3 = corners[keys[i]]
		for j in range(i + 1, keys.size()):
			var b: Vector3 = corners[keys[j]]
			if absf(a.x - b.x) < 20.0 and absf(a.z - b.z) < 20.0 and absf(a.y - b.y) < 1.5 and a.distance_to(b) < 20.0 and _straight(a, b):
				links.append("\t[Vector3i%s, Vector3i%s]," % [keys[i], keys[j]])
	var file := FileAccess.open(out_file, FileAccess.WRITE)
	file.store_string("extends RefCounted\n# Written by tools/redline_walkways.gd: from each spawn, gun and pickup to the street, on foot.\nconst WAYS := [\n%s\n]\n# Neighbours to join, in tenths of a metre.\nconst LINKS := [\n%s\n]\n" % ["\n".join(lines), "\n".join(links)])
	file.close()
	print("WAYS ", lines.size(), " links ", links.size(), " lost ", lost)
	quit(1 if lost > 0 else 0)
