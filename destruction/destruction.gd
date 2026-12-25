extends Node3D
# The breakable world of one arena. destruction/props.gd notes what each prop is made of while the
# map is built; this takes that list and gives every prop a body of its own, so a vehicle, a bullet
# or a blast can break it:
#
#   vehicles  sweep() looks ahead of a hull each tick. A prop it has the momentum for is gone before
#             the hull moves into it, so it costs some speed and never bounces. One it has not is solid.
#   weapons   its body answers civilian_hurt(), which every gun and bolt already calls.
#   blasts    splash(), from the same place vehicles take blast damage.
#
# Nothing is rebuilt: the prop's vertices are collapsed where they lie (and written back on a new
# match), its shapes switched off, and its own geometry thrown about by destruction/debris.gd.
# The host decides what gun damage breaks; a driver breaks what their own hull hits and tells the
# host. Ids are the build order, which is the same on every machine.

const Catalog := preload("res://destruction/catalog.gd")
const Debris := preload("res://destruction/debris.gd")

const LAYER := 1 << 10      # prop bodies are on this as well as layer 1, so a hull can look for them alone
const CELL := 8.0
const RESHARE := 3.0

class PropBody extends StaticBody3D:
	var manager
	var id := 0
	var alive: bool:
		get:
			return manager.records[id].alive

	func civilian_hurt(amount, origin, _head := false) -> void:
		manager.hit(id, float(amount), origin)

var game = null
var records: Array = []
var debris: Node3D
var broken := 0
var _grid := {}
var _arrays := {}           # mesh rid -> surface arrays, read before anything was collapsed
var _boxes := {}            # hull kind -> query shape
var _query := PhysicsShapeQueryParameters3D.new()
var _pool_nodes: Array = []
var _pool_scanned := false
var _share_wait := RESHARE

# Takes what was noted while `root` was built. Call once, when the map is up.
func adopt(game_ref, root: Node3D) -> void:
	game = game_ref
	debris = Debris.new()
	debris.name = "Debris"
	add_child(debris)
	gather(root)

# Picks up what was noted on `root` and below it: the arena once, then anything that places itself later.
func gather(root: Node3D) -> void:
	# Where the static join put the pieces it merged.
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for part: Array in node.get_meta("joined_props", []):
			part[0].spans.append([node, part[1], part[2], part[3], part[4]])
		node.remove_meta("joined_props")
	var holders: Array = [root] + root.find_children("*", "Node3D", true, false)
	for holder: Node in holders:
		if not holder.has_meta("props"):
			continue
		for rec: Dictionary in holder.get_meta("props"):
			_adopt(rec, root)
		holder.remove_meta("props")

func _place_of(node: Node, root: Node) -> Transform3D:
	var at := Transform3D.IDENTITY
	while node != null and node != root:
		if node is Node3D:
			at = node.transform * at
		node = node.get_parent()
	return at

static func _extent(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		return AABB(-shape.size * 0.5, shape.size)
	if shape is CylinderShape3D or shape is CapsuleShape3D:
		return AABB(Vector3(-shape.radius, -shape.height * 0.5, -shape.radius), Vector3(shape.radius * 2.0, shape.height, shape.radius * 2.0))
	if shape is SphereShape3D:
		return AABB(Vector3.ONE * -shape.radius, Vector3.ONE * shape.radius * 2.0)
	var box := AABB()
	if shape is ConvexPolygonShape3D:
		for i in shape.points.size():
			box = AABB(shape.points[i], Vector3.ZERO) if i == 0 else box.expand(shape.points[i])
	return box

func _adopt(rec: Dictionary, root: Node3D) -> void:
	var shapes: Array = []
	var bounds := AABB()
	rec.layer = 1 | LAYER
	if rec.get("ghost", false):
		# Drawn only: a box round what is drawn, on the props' own layer and not the walls'.
		rec.layer = LAYER
		var box := _drawn(rec, root)
		if box.size == Vector3.ZERO:
			return
		var made := BoxShape3D.new()
		made.size = box.size
		var shape := CollisionShape3D.new()
		shape.shape = made
		shape.position = box.get_center()
		root.add_child(shape)
		rec.shapes = [shape]
	for shape in rec.shapes:
		if not is_instance_valid(shape) or shape.shape == null:
			continue
		var xf := _place_of(shape, root)
		var box := xf * _extent(shape.shape)
		bounds = box if shapes.is_empty() else bounds.merge(box)
		shapes.append([shape, xf])
	if shapes.is_empty():
		return
	# A kit's prop arrives with a body of its own, which only needs our script.
	var own: Node = shapes[0][0].get_parent()
	if not own.has_meta("prop_solid") or own.get_child_count() != shapes.size():
		own = null
	rec.pieces = rec.pieces.filter(func(p): return is_instance_valid(p))
	rec.extras = rec.extras.filter(func(p): return is_instance_valid(p))
	rec.id = records.size()
	rec.alive = true
	rec.kind_of = Catalog.of(rec.kind)
	rec.health = rec.kind_of.health
	rec.center = bounds.get_center()
	rec.base = Vector3(rec.center.x, bounds.position.y, rec.center.z)
	rec.high = bounds.size.y
	rec.radius = Vector2(bounds.size.x, bounds.size.z).length() * 0.5
	var body: StaticBody3D
	if own != null:
		own.set_script(PropBody)
		body = own
	else:
		body = PropBody.new()
		add_child(body)
		body.position = rec.base
	body.name = "Prop%d_%s" % [rec.id, rec.kind]
	body.manager = self
	body.id = rec.id
	body.collision_layer = rec.layer
	body.collision_mask = 0
	body.set_meta("prop", rec.id)
	rec.body = body
	rec.shapes = []
	for entry: Array in shapes:
		var shape: CollisionShape3D = entry[0]
		if own == null:
			shape.get_parent().remove_child(shape)
			shape.transform = Transform3D(entry[1].basis, entry[1].origin - rec.base)
			body.add_child(shape)
		rec.shapes.append(shape)
	for piece: Node in rec.pieces:
		piece.remove_meta("prop_record")
	rec.home = {}          # node -> [transform in the root, visible]
	for node: Node3D in rec.pieces + rec.extras:
		rec.home[node] = [_place_of(node, root), node.visible]
	records.append(rec)
	for x in range(floori(bounds.position.x / CELL), floori(bounds.end.x / CELL) + 1):
		for z in range(floori(bounds.position.z / CELL), floori(bounds.end.z / CELL) + 1):
			var key := Vector2i(x, z)
			if not _grid.has(key):
				_grid[key] = []
			_grid[key].append(rec.id)

# The space a record's drawn geometry fills, in the arena's.
func _drawn(rec: Dictionary, root: Node3D) -> AABB:
	var box := AABB()
	var any := false
	for piece in rec.pieces:
		if is_instance_valid(piece) and piece.mesh != null:
			var one: AABB = _place_of(piece, root) * piece.mesh.get_aabb()
			box = box.merge(one) if any else one
			any = true
	for span: Array in rec.spans:
		var node := _mesh_of(span[0])
		if node == null:
			continue
		var verts: PackedVector3Array = _read(node.mesh)[Mesh.ARRAY_VERTEX]
		for i in range(span[1], span[1] + span[2]):
			if not any:
				box = AABB(verts[i], Vector3.ZERO)
				any = true
			box = box.expand(verts[i])
	return box

func ids_near(at: Vector3, reach: float) -> Array:
	var out: Array = []
	for x in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
		for z in range(floori((at.z - reach) / CELL), floori((at.z + reach) / CELL) + 1):
			for id: int in _grid.get(Vector2i(x, z), []):
				if records[id].alive and not id in out:
					out.append(id)
	return out

# ---------------------------------------------------------------- who breaks things

func _remote() -> bool:
	return game != null and game.mp != null and game.mp.connected() and not game.mp.authority()

# Gun and blast damage. Only the host keeps a prop's health.
func hit(id: int, amount: float, origin: Vector3 = Vector3.INF) -> void:
	if id < 0 or id >= records.size() or not records[id].alive or amount <= 0.0:
		return
	if _remote():
		_send({"t": "ih", "dx": id, "n": amount, "o": _list(origin if origin.is_finite() else records[id].center)})
		return
	var rec: Dictionary = records[id]
	rec.health -= amount
	if rec.health > 0.0:
		return
	var away: Vector3 = rec.center - origin if origin.is_finite() else Vector3.FORWARD
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
	var power := clampf(amount * 0.08, 4.0, 16.0)
	destroy(id, away, power)
	_announce(id, away, power)

func splash(at: Vector3, radius: float, damage: float) -> void:
	for id: int in ids_near(at, radius + 3.0):
		var rec: Dictionary = records[id]
		var d := maxf(0.0, at.distance_to(rec.center) - rec.radius)
		if d < radius:
			hit(id, damage * 1.6 * (1.0 - 0.6 * d / radius), at)

# Looks where a hull is about to be and breaks what it has the momentum for. Called by the machine
# that drives it, before it moves.
func sweep(vehicle, dt: float) -> void:
	var motion: Vector3 = vehicle.velocity
	var speed := Vector2(motion.x, motion.z).length()
	if speed < 0.8 or records.is_empty():
		return
	var half: Vector3 = vehicle.spec["half"]
	if ids_near(vehicle.global_position, half.z + 1.0 + speed * dt * 2.0).is_empty():
		return
	# From just over the ground to the roof: what a hover skirt passes over still gets flattened.
	var top: float = (vehicle.spec["box_at"] as Vector3).y + (vehicle.spec["box"] as Vector3).y * 0.5
	var bottom := -float(vehicle.spec["ride"]) + 0.12
	if not _boxes.has(vehicle.kind):
		var box := BoxShape3D.new()
		box.size = Vector3(half.x * 2.0 + 0.1, top - bottom, half.z * 2.0 + 0.1)
		_boxes[vehicle.kind] = box
	_query.shape = _boxes[vehicle.kind]
	_query.collision_mask = LAYER
	var space := get_world_3d().direct_space_state
	var base: Transform3D = vehicle.global_transform * Transform3D(Basis(), Vector3(0, (top + bottom) * 0.5, 0))
	for ahead: float in [0.5, 1.6]:
		_query.transform = Transform3D(base.basis, base.origin + motion * dt * ahead)
		for found: Dictionary in space.intersect_shape(_query, 24):
			var body = found.collider
			if body is PropBody and body.manager == self and records[body.id].alive:
				_ram(vehicle, records[body.id])

func _ram(vehicle, rec: Dictionary) -> void:
	var flat := Vector3(vehicle.velocity.x, 0, vehicle.velocity.z)
	var speed := flat.length()
	var to: Vector3 = rec.center - vehicle.global_position
	to.y = 0.0
	var closing := speed
	if to.length() > 0.3:
		closing = maxf(flat.dot(to.normalized()), speed * 0.6)
		if flat.dot(to) < 0.0 and to.length() > vehicle.spec["half"].x + rec.radius:
			return    # it is behind and being left, not struck
	var mass: float = vehicle.spec["mass"]
	var need: float = rec.kind_of.ram
	if mass * closing < need:
		return
	var way := flat / maxf(speed, 0.001)
	var push := (way + to.normalized() * 0.35).normalized()
	destroy(rec.id, push, closing)
	vehicle.velocity -= way * minf(need * 0.3 / mass, speed * 0.6)
	var harm := maxf(0.0, need - 8.0) * 1.6
	if game != null and game.race != null and game.race.active:
		harm *= 0.5
	if _remote():
		_send({"t": "ih", "dx": rec.id, "d": _list(push), "p": closing, "v": vehicle.vid, "h": harm})
	else:
		if harm > 0.0:
			_wound(vehicle, harm)
		_announce(rec.id, push, closing)
	if game != null and game.riding != null and game.riding.ride == vehicle:
		game.settings.rumble(clampf(need * 0.03, 0.1, 0.7), clampf(closing / 50.0, 0.1, 0.8), 0.18)

func _wound(vehicle, harm: float) -> void:
	if game != null and game.race != null and game.race.active and game.race.shielded(vehicle):
		return
	vehicle.damage(harm, int(vehicle.seats[0].occupant), vehicle.global_position)
	if game != null and game.mp != null and game.mp.connected():
		game.riding._send({"t": "vd", "v": vehicle.vid, "h": snappedf(vehicle.health, 0.1)})

# ---------------------------------------------------------------- breaking and mending

func destroy(id: int, dir: Vector3, power: float, quiet := false) -> void:
	if id < 0 or id >= records.size() or not records[id].alive:
		return
	var rec: Dictionary = records[id]
	rec.alive = false
	broken += 1
	rec.body.collision_layer = 0
	for shape: CollisionShape3D in rec.shapes:
		shape.disabled = true
	# Read the geometry before it is collapsed.
	var parts: Array = [] if quiet else _parts(rec)
	for node: Node3D in rec.home:
		if is_instance_valid(node):
			node.visible = false
	for span: Array in rec.spans:
		_collapse(span, true)
	for at: Vector3 in rec.pools:
		_collapse_pool(at, true)
	if not quiet:
		_throw(rec, parts, dir, power)

# Everything whole again, for a new match.
func restore() -> void:
	for rec: Dictionary in records:
		rec.health = rec.kind_of.health
		if rec.alive:
			continue
		rec.alive = true
		rec.body.collision_layer = rec.layer
		for shape: CollisionShape3D in rec.shapes:
			shape.disabled = false
		for node: Node3D in rec.home:
			if is_instance_valid(node):
				node.visible = rec.home[node][1]
		for span: Array in rec.spans:
			_collapse(span, false)
		for at: Vector3 in rec.pools:
			_collapse_pool(at, false)
	broken = 0
	if debris != null:
		debris.clear()

# ---------------------------------------------------------------- the geometry

static func _mesh_of(holder) -> MeshInstance3D:
	var node = holder if holder is MeshInstance3D else (holder[4] if holder is Array else holder.node)
	return node if node != null and is_instance_valid(node) else null

func _read(mesh: ArrayMesh) -> Array:
	var key := mesh.get_rid()
	if not _arrays.has(key):
		_arrays[key] = mesh.surface_get_arrays(0)
	return _arrays[key]

func _collapse(span: Array, gone: bool) -> void:
	var node := _mesh_of(span[0])
	if node == null or not node.mesh is ArrayMesh:
		return
	var verts: PackedVector3Array = _read(node.mesh)[Mesh.ARRAY_VERTEX]
	_write(node.mesh, span[1], verts.slice(span[1], span[1] + span[2]), gone)

func _write(mesh: ArrayMesh, start: int, original: PackedVector3Array, gone: bool) -> void:
	var bytes := original.to_byte_array()
	if gone:
		bytes.fill(0)
	RenderingServer.mesh_surface_update_vertex_region(mesh.get_rid(), 0, start * 12, bytes)

# The patch of light under a lamp is one square in a map-wide mesh: find it by where it lies.
func _collapse_pool(at: Vector3, gone: bool) -> void:
	if not _pool_scanned:
		_pool_scanned = true
		_pool_nodes = get_parent().find_children("LampLight*", "MeshInstance3D", true, false)
	for node: MeshInstance3D in _pool_nodes:
		if not is_instance_valid(node) or not node.mesh is ArrayMesh:
			continue
		var verts: PackedVector3Array = _read(node.mesh)[Mesh.ARRAY_VERTEX]
		for i in range(0, verts.size() - 5, 6):
			var mid := (verts[i] + verts[i + 4]) * 0.5
			if absf(mid.x - at.x) < 0.2 and absf(mid.z - at.z) < 0.2 and absf(mid.y - 0.09 - at.y) < 0.2:
				_write(node.mesh, i, verts.slice(i, i + 6), gone)
				return

# The prop's own geometry, in the arena's space: [{mat, over, v, n, c, uv, uv2}] as loose triangles.
func _parts(rec: Dictionary) -> Array:
	var out: Array = []
	for span: Array in rec.spans:
		var node := _mesh_of(span[0])
		if node == null or not node.mesh is ArrayMesh:
			continue
		var arrays := _read(node.mesh)
		var picks := PackedInt32Array()
		var index = arrays[Mesh.ARRAY_INDEX]
		var from: int = span[1]
		var to: int = span[1] + span[2]
		if index == null or index.is_empty():
			for i in range(from, to):
				picks.append(i)
		elif span[3] >= 0:
			picks = (index as PackedInt32Array).slice(span[3], span[3] + span[4])
		else:
			for i in index:
				if i >= from and i < to:
					picks.append(i)
		var part := _pick(arrays, picks, Transform3D.IDENTITY)
		part.mat = node.material_override if node.material_override != null else node.get_active_material(0)
		part.over = node.material_overlay
		out.append(part)
	for node: Node3D in rec.pieces:
		if not is_instance_valid(node) or not node is MeshInstance3D or node.mesh == null or not node.visible:
			continue
		for s in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(s)
			var index = arrays[Mesh.ARRAY_INDEX]
			var picks := PackedInt32Array()
			if index == null or index.is_empty():
				for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
					picks.append(i)
			else:
				picks = index
			var part := _pick(arrays, picks, rec.home[node][0])
			part.mat = node.material_override if node.material_override != null else node.get_active_material(s)
			part.over = node.material_overlay
			out.append(part)
	return out

func _pick(arrays: Array, picks: PackedInt32Array, xf: Transform3D) -> Dictionary:
	var part := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array()}
	var slots := {"v": Mesh.ARRAY_VERTEX, "n": Mesh.ARRAY_NORMAL, "c": Mesh.ARRAY_COLOR, "uv": Mesh.ARRAY_TEX_UV, "uv2": Mesh.ARRAY_TEX_UV2}
	for key: String in slots:
		var source = arrays[slots[key]]
		if source == null or source.is_empty():
			continue
		var into = part[key]
		into.resize(picks.size())
		for i in picks.size():
			into[i] = source[picks[i]]
		part[key] = into
	if not xf.is_equal_approx(Transform3D.IDENTITY):
		part.v = xf * (part.v as PackedVector3Array)
		var turn := xf.basis.orthonormalized()
		var normals: PackedVector3Array = part.n
		for i in normals.size():
			normals[i] = turn * normals[i]
		part.n = normals
	return part

# A loose thing made of those parts, its origin at `pivot`; only the triangles `keep` accepts.
func _chunk(parts: Array, pivot: Vector3, octant := -1, split := Vector3.ZERO) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	var mats: Array = []
	var over: Material = null
	for part: Dictionary in parts:
		var verts: PackedVector3Array = part.v
		var keep := PackedInt32Array()
		for i in range(0, verts.size() - 2, 3):
			if octant >= 0:
				var mid := (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0 - split
				if (int(mid.x > 0.0) | int(mid.y > 0.0) << 1 | int(mid.z > 0.0) << 2) != octant:
					continue
			keep.append(i)
			keep.append(i + 1)
			keep.append(i + 2)
		if keep.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		var moved := PackedVector3Array()
		moved.resize(keep.size())
		for i in keep.size():
			moved[i] = verts[keep[i]] - pivot
		arrays[Mesh.ARRAY_VERTEX] = moved
		var slots := {"n": Mesh.ARRAY_NORMAL, "c": Mesh.ARRAY_COLOR, "uv": Mesh.ARRAY_TEX_UV, "uv2": Mesh.ARRAY_TEX_UV2}
		for key: String in slots:
			var source = part[key]
			if source.size() != verts.size():
				continue
			var into = source.duplicate()
			into.resize(keep.size())
			for i in keep.size():
				into[i] = source[keep[i]]
			arrays[slots[key]] = into
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mats.append(part.mat)
		over = part.over
	if mesh.get_surface_count() == 0:
		return null
	var node := MeshInstance3D.new()
	node.mesh = mesh
	for s in mats.size():
		node.set_surface_override_material(s, mats[s])
	node.material_overlay = over
	node.position = pivot
	debris.add_child(node)
	return node

func _throw(rec: Dictionary, parts: Array, dir: Vector3, power: float) -> void:
	var kind: Dictionary = rec.kind_of
	var base: Vector3 = rec.base
	var mid: Vector3 = rec.center
	var strength := clampf(power / 22.0, 0.4, 1.6)
	var random := RandomNumberGenerator.new()
	random.seed = rec.id * 977 + 13
	match String(kind.fall):
		"topple":
			var node := _chunk(parts, base)
			if node != null:
				debris.topple(node, dir, power, rec.high)
		"fling":
			var node := _chunk(parts, mid)
			if node != null:
				var vel := dir * clampf(power * 0.75, 3.0, 26.0) + Vector3.UP * clampf(2.0 + power * 0.22, 2.0, 9.0)
				debris.fling(node, vel, base.y, maxf(0.06, minf(rec.high, rec.radius * 1.4) * 0.4))
		"shatter":
			for octant in 8:
				var at := mid + Vector3((1 if octant & 1 else -1), (1 if octant & 2 else -1), (1 if octant & 4 else -1)) * Vector3(rec.radius, rec.high * 0.5, rec.radius) * 0.4
				var node := _chunk(parts, at, octant, mid)
				if node == null:
					continue
				var vel := dir * clampf(power * random.randf_range(0.3, 0.85), 2.0, 22.0) + Vector3(random.randf_range(-3, 3), random.randf_range(1.0, 6.0), random.randf_range(-3, 3))
				debris.fling(node, vel, base.y, 0.12)
	var top: Vector3 = base + Vector3.UP * float(rec.high) * 0.85
	for fx: String in kind.fx:
		var where := mid
		if fx == "spark" or fx == "glass" or fx == "leaves":
			where = top if rec.high > 2.0 else mid
		if fx == "dust":
			where = base + Vector3.UP * 0.3
		debris.burst(fx, where, dir, strength)
	if kind.get("powered", false):
		debris.sparking(base + Vector3.UP * 0.3)
	debris.sound(kind.sound, mid, power)

# ---------------------------------------------------------------- rooms

static func _list(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

static func _vector(v) -> Vector3:
	if not v is Array or v.size() != 3:
		return Vector3.ZERO
	var out := Vector3(float(v[0]), float(v[1]), float(v[2]))
	return out if out.is_finite() else Vector3.ZERO

func _send(message: Dictionary) -> void:
	if game == null or game.mp == null or not game.mp.connected():
		return
	message.mid = game.mp.match_id
	message.a = game.arena_choice
	if message.t == "ih":
		message.to = game.mp.host_id
	game.mp.send(message)

func _announce(id: int, dir: Vector3, power: float) -> void:
	if game != null and game.mp != null and game.mp.connected() and game.mp.authority():
		_send({"t": "ia", "dx": id, "d": _list(dir), "p": snappedf(power, 0.1)})

# A newcomer is told what already lies broken.
func share(to := 0) -> void:
	if broken == 0 or game == null or game.mp == null or not game.mp.connected() or not game.mp.authority():
		return
	var message := {"t": "ia", "dx": -1, "l": records.filter(func(r): return not r.alive).map(func(r): return r.id)}
	if to != 0:
		message.to = to
	_send(message)

func receive(m: Dictionary, from: int) -> void:
	if int(m.get("mid", -1)) != game.mp.match_id or int(m.get("a", -1)) != game.arena_choice:
		return
	var id := int(m.get("dx", -1))
	if game.mp.authority():
		if m.t != "ih" or not game.mp.peers.has(from) or id < 0 or id >= records.size():
			return
		if m.has("n"):
			hit(id, clampf(float(m.n), 0.0, 600.0), _vector(m.get("o")))
			return
		if not records[id].alive:
			return
		var dir := _vector(m.get("d")).normalized()
		var power := clampf(float(m.get("p", 8.0)), 0.0, 90.0)
		destroy(id, dir, power)
		_announce(id, dir, power)
		var vehicle = game.riding.manager.by_id(int(m.get("v", -1))) if game.riding != null and game.riding.active() else null
		if vehicle != null and int(vehicle.seats[0].occupant) == from and float(m.get("h", 0.0)) > 0.0:
			_wound(vehicle, clampf(float(m.h), 0.0, 70.0))
	elif from == game.mp.host_id and m.t == "ia":
		if id >= 0:
			destroy(id, _vector(m.get("d")).normalized(), clampf(float(m.get("p", 8.0)), 0.0, 90.0))
		else:
			for other in m.get("l", []):
				destroy(int(other), Vector3.FORWARD, 0.0, true)

func _physics_process(delta: float) -> void:
	if broken == 0:
		return
	_share_wait -= delta
	if _share_wait <= 0.0:
		_share_wait = RESHARE
		share()
