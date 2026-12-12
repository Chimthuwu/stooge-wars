extends SceneTree
# Builds each UT arena headlessly and checks the things a screenshot cannot: that every
# spawn, pickup, pad and nav node has floor under it and headroom above it, and that the
# ramps actually connect two decks.
#   godot --headless --path . --script res://tools/ut_check.gd

const UTLevels := preload("res://ut_levels.gd")

var boxes: Array = []      # [transform, half_extents]
var arena: Node3D
var problems := 0
var arenas := 0

func _initialize() -> void:
	for choice in [UTLevels.FACE, UTLevels.DECK, UTLevels.PHOBOS]:
		_check(choice)
		arenas += 1
	if OS.get_environment("FORCE_FAIL") == "1":
		_fail("FORCE_FAIL: deliberate failure to prove the exit code")
	print("")
	print("PROBLEMS: %d" % problems)
	print("RESULT ut_check arenas=%d problems=%d" % [arenas, problems])
	quit(1 if problems > 0 or arenas == 0 else 0)

func _collect(node: Node) -> void:
	for body in node.find_children("*", "StaticBody3D", true, false):
		for shape in body.get_children():
			if not shape is CollisionShape3D or not shape.shape is BoxShape3D:
				continue
			var size: Vector3 = (shape.shape as BoxShape3D).size
			boxes.append([_world(shape), size * 0.5, (shape.get_parent() as Node).name])

# Headless, the arena is not inside the tree yet, so compose the path by hand.
func _world(node: Node) -> Transform3D:
	var at := Transform3D()
	var walk := node
	while walk and walk != arena:
		at = (walk as Node3D).transform * at
		walk = walk.get_parent()
	return at

# Where is this point inside the box? Returns the local offset, or null.
func _local(box: Array, at: Vector3) -> Variant:
	var xform: Transform3D = box[0]
	var half: Vector3 = box[1]
	var local: Vector3 = xform.affine_inverse() * at
	if absf(local.x) <= half.x + 0.001 and absf(local.y) <= half.y + 0.001 and absf(local.z) <= half.z + 0.001:
		return local
	return null

func _floor_under(at: Vector3, reach := 1.2) -> bool:
	for box in boxes:
		var local = _local(box, at)
		var half: Vector3 = box[1]
		var top: float = box[0].origin.y + half.y
		if top <= at.y + 0.2 and top >= at.y - reach:
			# Footprint test in world space: use the box's own axes.
			var xform: Transform3D = box[0]
			var rel: Vector3 = xform.affine_inverse() * at
			if absf(rel.x) <= half.x and absf(rel.z) <= half.z:
				return true
	return false

func _clear(at: Vector3, low := 0.05, high := 1.5) -> bool:
	for box in boxes:
		var xform: Transform3D = box[0]
		var half: Vector3 = box[1]
		var rel: Vector3 = xform.affine_inverse() * at
		if absf(rel.x) >= half.x + 0.05 or absf(rel.z) >= half.z + 0.05:
			continue
		if rel.y + high > -half.y and rel.y + low < half.y:
			return false
	return true

func _check(choice: int) -> void:
	print("")
	print("=== %s (choice %d) ===" % [["", "", "", "", "", "", "", "FACING WORLDS", "DECK 16", "PHOBOS"][choice], choice])
	arena = Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	var info: Dictionary = UTLevels.build(choice, arena)
	boxes = []
	_collect(arena)

	var triangles := 0
	for mesh in arena.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh:
			triangles += mesh.mesh.get_faces().size() / 3
	print("bodies %d  boxes %d  meshes %d  triangles %d" % [
		arena.find_children("*", "StaticBody3D", true, false).size(), boxes.size(),
		arena.find_children("*", "MeshInstance3D", true, false).size(), triangles])
	print("lights %d  labels %d  pads %d  ramps %d  spawns %d  pickups %d  spots %d  nav %d" % [
		arena.find_children("*", "OmniLight3D", true, false).size(),
		arena.find_children("*", "Label3D", true, false).size(),
		info.jump_pads.size(), info.ramps.size(), info.spawn_points.size(),
		info.pickups.size(), info.weapon_spots.size(), info.nav_nodes.size()])
	var fence := arena.get_node_or_null("Fence")
	print("fence top %s" % (str(fence.get("top")) if fence else "MISSING"))

	for point in info.spawn_points:
		_report("spawn", point, point)
	for spot in info.weapon_spots:
		_report("weapon spot", spot, spot)
	for item in info.pickups:
		_report("pickup %s" % item.kind, item.pos, item.pos)
	for node_name in info.nav_nodes:
		_report("nav %s" % node_name, info.nav_nodes[node_name], info.nav_nodes[node_name])
	# Every nav node must be reachable from the first one, or bots idle where the graph ends.
	var nodes_d: Dictionary = info.nav_nodes
	var edges: Array = info.nav_edges
	var seen: Dictionary = {}
	if not nodes_d.is_empty():
		var queue: Array = [nodes_d.keys()[0]]
		seen[queue[0]] = true
		while not queue.is_empty():
			var cur: String = queue.pop_back()
			for edge in edges:
				for pair in [[edge[0], edge[1]], [edge[1], edge[0]]]:
					if pair[0] == cur and not seen.has(pair[1]) and nodes_d.has(pair[1]):
						seen[pair[1]] = true
						queue.append(pair[1])
		for node_name in nodes_d:
			if not seen.has(node_name):
				_fail("nav node %s is not connected to the rest of the graph" % node_name)
	for ramp in info.ramps:
		# Only the floor: where a ramp meets a deck the two surfaces are flush by design.
		if not _floor_under(ramp.entry):
			_fail("ramp entry at %s has no floor under it" % _fmt(ramp.entry))
		if not _floor_under(ramp.landing, 0.8):
			_fail("ramp landing at %s has no floor under it" % _fmt(ramp.landing))
	for pad in info.jump_pads:
		if pad.is_empty():
			continue
		_report("pad", pad.pos, pad.pos)
		_report("pad target", pad.target_deck, pad.target_deck, 0.8)
	_report("portal", info.portal_spot, info.portal_spot)
	_report("player spawn", info.player_spawn, info.player_spawn)
	_report("bot spawn", info.bot_spawn, info.bot_spawn)

	# Two spawns on top of each other is a bad start for everybody.
	for i in info.spawn_points.size():
		for j in range(i + 1, info.spawn_points.size()):
			var a: Vector3 = info.spawn_points[i]
			var b: Vector3 = info.spawn_points[j]
			if Vector2(a.x - b.x, a.z - b.z).length() < 5.0 and absf(a.y - b.y) < 3.0:
				_fail("spawns %d and %d are %.1fm apart" % [i, j, Vector2(a.x - b.x, a.z - b.z).length()])
	if info.pickups.size() < 12:
		_fail("only %d pickups" % info.pickups.size())
	arena.free()

func _report(what: String, at: Vector3, fallback: Vector3, reach := 1.2) -> void:
	if not _floor_under(fallback, reach):
		_fail("%s at %s has no floor under it" % [what, _fmt(at)])
		return
	var blocker := _blocker(at)
	if not blocker.is_empty():
		_fail("%s at %s is inside geometry (%s)" % [what, _fmt(at), blocker])

func _probe(at: Vector3, radius: float) -> void:
	print("  probe around ", _fmt(at))
	for box in boxes:
		var xform: Transform3D = box[0]
		if xform.origin.distance_to(at) > radius:
			continue
		print("    ", box[2], " @ ", _fmt(xform.origin), " size ", _fmt(box[1] * 2.0))

func _blocker(at: Vector3) -> String:
	for box in boxes:
		var xform: Transform3D = box[0]
		var half: Vector3 = box[1]
		var rel: Vector3 = xform.affine_inverse() * at
		if absf(rel.x) >= half.x + 0.05 or absf(rel.z) >= half.z + 0.05:
			continue
		if rel.y + 1.5 > -half.y and rel.y + 0.05 < half.y:
			return "%s @ %s size %s" % [box[2] if box.size() > 2 else "?", _fmt(xform.origin), _fmt(half * 2.0)]
	return ""

func _fmt(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]

func _fail(message: String) -> void:
	problems += 1
	print("  ! " + message)
