extends RefCounted
# Notes down what each prop is made of while a map is being built, so it can be broken later.
#
#   var mark := Props.begin(k)          # a root Node3D, or a builder (yard kit, city kit, site)
#   ... build one prop as usual ...
#   Props.end(mark, "lamp")             # a kind from destruction/catalog.gd
#
# What a record holds: the collision shapes added in between (no shape, no record: it can't be hit;
# unless `ghost` is set, which gives a drawn-only thing a box that hulls, shots and blasts find but
# nobody walks into), the mesh nodes, the ranges of vertices inside merged meshes, and lights,
# lettering and lamp pools. Nested calls fold into the outer one. The list is kept on the builder's
# root ("props" metadata), so a map prepared ahead of time carries its own;
# destruction/destruction.gd reads it once it is up.
#
# A builder that pours into shared things has two duties while recording() is true:
#   meshes  before adding vertices to a bag, call touch(bag): a Geo array [verts, ...], or an object
#           with `v`, or with `count` and `icount`. Its .node (or [4]) is the mesh once made.
#   shapes  put them in solid() instead of its own shared body, so they never have to be moved.

static var _depth := 0
static var _root: Node
static var _solid: StaticBody3D
static var _touched := {}     # instance or array slot -> [holder, vertex count, index count]

static func recording() -> bool:
	return _depth > 0

static func touch(holder, key: Variant = null) -> void:
	var id: Variant = key if key != null else holder
	if not _touched.has(id):
		var size := _size(holder)
		_touched[id] = [holder, size.x, size.y]

static func _size(holder) -> Vector2i:
	if holder is Array:
		return Vector2i(holder[0].size(), 0)
	if "v" in holder:
		return Vector2i(holder.v.size(), 0)
	return Vector2i(holder.count, holder.icount)

# The body the prop being built keeps its shapes in.
static func solid() -> StaticBody3D:
	if _solid == null:
		_solid = StaticBody3D.new()
		_solid.name = "PropSolid"
		_solid.set_meta("prop_solid", true)
		_root.add_child(_solid)
	return _solid

static func begin(owner) -> Dictionary:
	_depth += 1
	if _depth > 1:
		return {}
	var root: Node = owner if owner is Node else owner.root
	_root = root
	_solid = null
	_touched = {}
	var mark := {"owner": owner, "root": root, "nodes": root.get_child_count(), "pools": 0}
	if not owner is Node and "pools" in owner:
		mark.pools = owner.pools.size()
	return mark

static func end(mark: Dictionary, kind: String, pool_points: Array = [], ghost := false) -> void:
	_depth -= 1
	if mark.is_empty():
		return
	var owner = mark.owner
	var root: Node = mark.root
	var rec := {"kind": kind, "shapes": [], "pieces": [], "spans": [], "extras": [], "pools": pool_points.duplicate()}
	for i in range(mark.nodes, root.get_child_count()):
		_take(root.get_child(i), rec)
	for entry: Array in _touched.values():
		var holder = entry[0]
		var size := _size(holder)
		if size.x > entry[1]:
			rec.spans.append([holder, entry[1], size.x - entry[1], entry[2] if size.y > 0 else -1, size.y - entry[2]])
	_touched = {}
	_solid = null
	_root = null
	if not owner is Node and "pools" in owner:
		for i in range(mark.pools, owner.pools.size()):
			rec.pools.append(owner.pools[i][0])
	if rec.shapes.is_empty():
		if not ghost or (rec.pieces.is_empty() and rec.spans.is_empty()):
			return
		rec.ghost = true
	for piece: Node in rec.pieces:
		piece.set_meta("prop_record", rec)
	var list: Array = root.get_meta("props", [])
	list.append(rec)
	root.set_meta("props", list)

static func _take(node: Node, rec: Dictionary) -> void:
	if node is CollisionShape3D:
		rec.shapes.append(node)
		return
	if node is MeshInstance3D:
		rec.pieces.append(node)
	elif node is Light3D or node is Label3D or node is GPUParticles3D or node is CPUParticles3D:
		rec.extras.append(node)
		return
	for child in node.get_children():
		_take(child, rec)
