extends RefCounted
# Working-yard pieces for the industrial maps (Stone Quarry, Dustbowl Divide, Blackwater Lock):
# plant, stores, huts, vessels. Everything is placed in the current `frame` (origin on the ground,
# x and z along the yard), drawn in one batch per material and 90 m patch, and solid where it looks it.
const Props := preload("res://destruction/props.gd")
const Builder := preload("res://arena_builder.gd")
const Dust := preload("res://dustbowl_divide.gd")
const Civilians := preload("res://civilians.gd")
const Life := preload("res://vice_life.gd")
const PATCH := 90.0

const STEEL := Color(0.40, 0.43, 0.45)
const DARK := Color(0.16, 0.17, 0.18)
const RUST := Color(0.52, 0.27, 0.15)
const YELLOW := Color(0.88, 0.62, 0.16)
const CONC := Color(0.66, 0.65, 0.62)
const WOOD := Color(0.50, 0.36, 0.23)
const TYRE := Color(0.09, 0.09, 0.10)
const SAND := Color(1.0, 0.86, 0.64)
const CANVAS := Color(0.55, 0.52, 0.38)

class Bag:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var node: MeshInstance3D

var root: Node3D
var frame := Transform3D()
var tone := 1.0                 # darker maps take the same paint darker
var bags := {}
var mats := {}
var body: StaticBody3D
var crowd
var rng := RandomNumberGenerator.new()
var ramps: Array = []

func _init(parent: Node3D, seed_value: int, shade := 1.0) -> void:
	root = parent
	tone = shade
	rng.seed = seed_value
	body = StaticBody3D.new()
	body.name = "Yard"
	root.add_child(body)
	crowd = Civilians.new()
	crowd.name = "YardCrew"
	root.add_child(crowd)
	var base: Dictionary = Dust.materials()
	mats = {"metal": base.metal, "concrete": base.concrete, "rock": base.concrete}
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats.glow = glow
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.62
	paint.metallic = 0.15
	mats.paint = paint
	# Painted plate: the builder's panel picture under the vertex colour, for steel seen close up.
	mats.plate = _plate("panel")
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.05, 0.085, 0.09)
	water.roughness = 0.06
	water.metallic = 0.55
	mats.water = water

static func _plate(kind: String) -> StandardMaterial3D:
	var plate: StandardMaterial3D = Builder._textured(Builder.create_material(Color.WHITE, 0.25, 0.6), kind)
	plate.vertex_color_use_as_albedo = true
	plate.uv1_scale = Vector3.ONE * 0.22
	return plate

func at(x: float, y: float, z: float, yaw := 0.0) -> void:
	frame = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

# ------------------------------------------------------------------ geometry

func _bag(mat: String, near: Vector3) -> Bag:
	var key := [mat, floori(near.x / PATCH), floori(near.z / PATCH)]
	if not bags.has(key):
		bags[key] = Bag.new()
	if Props.recording():
		Props.touch(bags[key])
	return bags[key]

func _tri(b: Bag, p: Vector3, q: Vector3, r: Vector3, col: Color, inside: Vector3) -> void:
	var normal := (r - p).cross(q - p)
	if normal.dot((p + q + r) / 3.0 - inside) < 0.0:
		var t := q
		q = r
		r = t
		normal = -normal
	normal = normal.normalized()
	b.v.append(p)
	b.v.append(q)
	b.v.append(r)
	for i in 3:
		b.n.append(normal)
		b.c.append(col)

func _shade(mat: String, col: Color) -> Color:
	return col if mat == "glow" else Color(col.r * tone, col.g * tone, col.b * tone)

func _collide(shape: Shape3D, xf: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = xf
	(Props.solid() if Props.recording() else body).add_child(c)

# `turn` is a local rotation (Euler, YXZ order) about the piece's own middle.
func box(mat: String, centre: Vector3, size: Vector3, col: Color, solid := true, turn := Vector3.ZERO) -> void:
	var xf := frame * Transform3D(Basis.from_euler(turn), centre)
	var bag := _bag(mat, xf.origin)
	var shade := _shade(mat, col)
	var h := size * 0.5
	var x := xf.basis.x * h.x
	var y := xf.basis.y * h.y
	var z := xf.basis.z * h.z
	for f: Array in [[x, y, z], [-x, y, z], [y, x, z], [-y, x, z], [z, x, y], [-z, x, y]]:
		var m: Vector3 = xf.origin + f[0]
		var u: Vector3 = f[1]
		var w: Vector3 = f[2]
		_tri(bag, m - u - w, m + u - w, m + u + w, shade, xf.origin)
		_tri(bag, m - u - w, m + u + w, m - u + w, shade, xf.origin)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		_collide(shape, xf)

# A round thing standing on `foot`.
func drum(mat: String, foot: Vector3, r0: float, r1: float, height: float, col: Color, solid := true, sides := 14, lid := Color(-1, 0, 0)) -> void:
	_round(mat, foot, foot + Vector3.UP * height, r0, r1, col, sides, lid)
	if solid:
		var shape := CylinderShape3D.new()
		shape.radius = maxf(r0, r1)
		shape.height = height
		_collide(shape, frame * Transform3D(Basis(), foot + Vector3.UP * height * 0.5))

func tube(mat: String, a: Vector3, b: Vector3, r: float, col: Color, solid := false, sides := 8) -> void:
	_round(mat, a, b, r, r, col, sides, Color(-1, 0, 0))
	if solid:
		var up := (b - a).normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
		var shape := CylinderShape3D.new()
		shape.radius = r
		shape.height = a.distance_to(b)
		_collide(shape, frame * Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5))

func _round(mat: String, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, sides: int, lid: Color) -> void:
	a = frame * a
	b = frame * b
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var over := side.cross(up)
	var bag := _bag(mat, a)
	var shade := _shade(mat, col)
	var top := shade if lid.r < 0.0 else _shade(mat, lid)
	var mid := (a + b) * 0.5
	for k in sides:
		var d0 := side * cos(TAU * k / sides) + over * sin(TAU * k / sides)
		var d1 := side * cos(TAU * (k + 1) / sides) + over * sin(TAU * (k + 1) / sides)
		_tri(bag, a + d0 * r0, b + d0 * r1, b + d1 * r1, shade, mid)
		_tri(bag, a + d0 * r0, b + d1 * r1, a + d1 * r0, shade, mid)
		_tri(bag, b, b + d0 * r1, b + d1 * r1, top, mid)
		_tri(bag, a, a + d0 * r0, a + d1 * r0, shade, mid)

# A solid wedge you walk up: `foot` and `top` are the middles of its two ends.
func ramp(mat: String, foot: Vector3, top: Vector3, width: float, col: Color, base := NAN) -> void:
	var way := Vector3(top.x - foot.x, 0, top.z - foot.z).normalized()
	var across := way.cross(Vector3.UP) * width * 0.5
	var low := foot.y if is_nan(base) else base
	var under := Vector3(top.x, low - 0.3, top.z)
	var toe := Vector3(foot.x, low - 0.3, foot.z)
	var p := PackedVector3Array()
	for q: Vector3 in [foot - across, foot + across, top - across, top + across, under - across, under + across, toe - across, toe + across]:
		p.append(frame * q)
	var mid := Vector3.ZERO
	for q in p:
		mid += q / 8.0
	var bag := _bag(mat, mid)
	var shade := _shade(mat, col)
	for f: Array in [[0, 1, 3, 2], [2, 3, 5, 4], [0, 2, 4, 6], [1, 3, 5, 7]]:
		_tri(bag, p[f[0]], p[f[1]], p[f[2]], shade, mid)
		_tri(bag, p[f[0]], p[f[2]], p[f[3]], shade, mid)
	var shape := ConvexPolygonShape3D.new()
	shape.points = p
	_collide(shape, Transform3D())
	ramps.append({"entry": frame * foot, "landing": frame * top})

# Loose material tipped in a heap: uneven skirt, a slope too steep to stroll but not a wall.
func heap(centre: Vector3, r: float, h: float, col: Color, stretch := 1.0) -> void:
	var sides := 18
	var peak := frame * (centre + Vector3.UP * h)
	var rings: Array = []
	for k in 3:
		var ring := PackedVector3Array()
		var share: float = [1.0, 0.62, 0.24][k]
		for i in sides:
			var a := TAU * i / sides
			var wob := 1.0 + 0.09 * sin(a * 3.0 + centre.x) + 0.06 * sin(a * 7.0 + centre.z + k)
			ring.append(frame * (centre + Vector3(cos(a) * r * share * wob * stretch, h * (1.0 - share) * 0.98 - (0.25 if k == 0 else 0.0), sin(a) * r * share * wob)))
		rings.append(ring)
	var bag := _bag("rock", peak)
	var inside := frame * (centre - Vector3.UP * h)
	var points := PackedVector3Array([peak])
	for ring: PackedVector3Array in rings:
		points.append_array(ring)
	for i in sides:
		var j := (i + 1) % sides
		for k in 2:
			var shade := _shade("rock", col * (0.92 + 0.12 * float((i * 5 + k * 3) % 4) / 3.0))
			_tri(bag, rings[k][i], rings[k][j], rings[k + 1][j], shade, inside)
			_tri(bag, rings[k][i], rings[k + 1][j], rings[k + 1][i], shade, inside)
		_tri(bag, rings[2][i], rings[2][j], peak, _shade("rock", col), inside)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_collide(shape, Transform3D())

func commit() -> void:
	for key: Array in bags:
		var bag: Bag = bags[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = bag.v
		arrays[Mesh.ARRAY_NORMAL] = bag.n
		arrays[Mesh.ARRAY_COLOR] = bag.c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.name = "Yard_" + key[0]
		node.mesh = mesh
		node.material_override = mats[key[0]]
		if key[0] in ["glow", "water"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		bag.node = node
	bags.clear()

# ------------------------------------------------------------------ light, words, people

func light(where: Vector3, aim: Vector3, reach := 18.0, energy := 5.0, col := Color(1.0, 0.76, 0.48), angle := 52.0) -> void:
	var lamp := SpotLight3D.new()
	lamp.light_color = col
	lamp.light_energy = energy
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.spot_attenuation = 0.8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	lamp.distance_fade_length = 20.0
	root.add_child(lamp)
	var from := frame * where
	var to := frame * aim
	lamp.look_at_from_position(from, to, Vector3.FORWARD if absf((to - from).normalized().y) > 0.95 else Vector3.UP)

# Lettering on its own board; `back` hangs the board, otherwise it goes straight on what is behind.
func sign_board(text: String, where: Vector3, yaw := 0.0, height := 0.5, col := Color(0.95, 0.9, 0.78), back := DARK) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var wide := text.length() * height * 0.62 + height
	box("paint", where - turn.z * 0.05, Vector3(wide, height * 1.7, 0.08), back, false, Vector3(0, yaw, 0))
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.pixel_size = height / 72.0
	label.modulate = col
	label.outline_size = 0
	label.double_sided = false
	label.shaded = true
	label.visibility_range_end = 90.0 + 90.0 * height
	root.add_child(label)
	label.transform = frame * Transform3D(turn, where + turn.z * 0.012)

func person(role: String, where: Vector3, yaw := 0.0, to = null, speed := 1.1) -> void:
	var facing := frame.basis.get_euler().y + yaw
	var more := {}
	if to != null:
		more = {"b": frame * (to as Vector3), "speed": speed}
	crowd.add(role, Life._look(rng, rng.randf() < 0.45, false), frame * where, facing, more)

# `high` is the seat's height over the floor the feet rest on.
func sitter(seat: Vector3, yaw := 0.0, high := 0.475, edge := 0.22) -> void:
	crowd.sit(Life._look(rng, rng.randf() < 0.45, false), frame * seat, frame.basis.get_euler().y + yaw, false, high, edge)

# ------------------------------------------------------------------ stores

func pallet(where: Vector3, load_kind := 0, yaw := 0.0) -> void:
	var mark := Props.begin(self)
	var t := Vector3(0, yaw, 0)
	box("paint", where + Vector3(0, 0.07, 0), Vector3(1.25, 0.14, 1.25), WOOD, false, t)
	var y := where.y + 0.14
	match load_kind % 4:
		0:
			for i in 3:
				box("paint", Vector3(where.x, y + 0.17 + i * 0.32, where.z), Vector3(1.1, 0.28, 1.1), CANVAS * (0.95 + 0.08 * (i % 2)), false, t)
			box("paint", Vector3(where.x, y + 0.5, where.z), Vector3(1.1, 1.0, 1.1), CANVAS * 0.8, true, t)
		1:
			for i in 4:
				drum("metal", Vector3(where.x + (0.31 if i % 2 else -0.31), y, where.z + (0.31 if i > 1 else -0.31)), 0.29, 0.29, 0.9, [Color(0.25, 0.42, 0.55), RUST][i % 2], false, 12)
			_solid_box(Vector3(where.x, y + 0.45, where.z), Vector3(1.2, 0.9, 1.2), t)
		2:
			box("paint", Vector3(where.x, y + 0.45, where.z), Vector3(1.1, 0.9, 1.1), WOOD * 1.15, true, t)
			for i in 3:
				box("paint", Vector3(where.x, y + 0.12 + i * 0.33, where.z), Vector3(1.16, 0.09, 1.16), WOOD * 0.8, false, t)
		3:
			for i in 5:
				box("paint", Vector3(where.x, y + 0.08 + i * 0.16, where.z), Vector3(1.2, 0.1, 1.0 - 0.04 * i), WOOD * (1.0 + 0.1 * (i % 2)), false, t)
			_solid_box(Vector3(where.x, y + 0.42, where.z), Vector3(1.2, 0.84, 1.0), t)
	Props.end(mark, "crate")

func _solid_box(centre: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_collide(shape, frame * Transform3D(Basis.from_euler(turn), centre))

func drums(where: Vector3, count := 5) -> void:
	for i in count:
		var mark := Props.begin(self)
		var a := i * 2.4
		var p := where + Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else 0.72 + 0.1 * (i % 3))
		drum("metal", p, 0.3, 0.3, 0.92, [RUST, Color(0.24, 0.40, 0.52), YELLOW * 0.9][i % 3], true, 12)
		for y in [0.3, 0.62]:
			drum("metal", p + Vector3.UP * y, 0.315, 0.315, 0.04, DARK, false, 12)
		Props.end(mark, "drum")

func reel(where: Vector3, r := 1.0, yaw := 0.0) -> void:
	var mark := Props.begin(self)
	var out := Vector3(cos(yaw), 0, -sin(yaw))
	var mid := where + Vector3.UP * r
	tube("paint", mid - out * 0.55, mid - out * 0.45, r, WOOD, false, 16)
	tube("paint", mid + out * 0.45, mid + out * 0.55, r, WOOD, false, 16)
	tube("paint", mid - out * 0.45, mid + out * 0.45, r * 0.72, DARK, false, 14)
	_solid_box(mid, Vector3(1.1, r * 1.9, r * 1.7), Vector3(0, yaw, 0))
	Props.end(mark, "crate")

func tyres(where: Vector3, high := 4) -> void:
	var mark := Props.begin(self)
	for i in high:
		drum("paint", where + Vector3(0.05 * sin(i * 2.0), i * 0.27, 0.05 * cos(i * 3.0)), 0.52, 0.52, 0.24, TYRE * (1.0 + 0.4 * (i % 2)), false, 14, TYRE * 0.4)
	_solid_box(where + Vector3.UP * high * 0.135, Vector3(0.9, high * 0.27, 0.9))
	Props.end(mark, "tyres")

func barrier(a: Vector3, b: Vector3, col := CONC) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 3.1))
	var way := (b - a).normalized()
	var yaw := atan2(-way.z, way.x)
	for i in n:
		var mark := Props.begin(self)
		var p := a.lerp(b, (i + 0.5) / n)
		box("concrete", p + Vector3.UP * 0.2, Vector3(2.9, 0.4, 0.62), col, false, Vector3(0, yaw, 0))
		box("concrete", p + Vector3.UP * 0.62, Vector3(2.9, 0.5, 0.26), col * 0.95, false, Vector3(0, yaw, 0))
		_solid_box(p + Vector3.UP * 0.44, Vector3(2.9, 0.88, 0.5), Vector3(0, yaw, 0))
		Props.end(mark, "barrier")

func rail(a: Vector3, b: Vector3, col := YELLOW) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / 2.0))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		tube("metal", p, p + Vector3.UP * 1.05, 0.035, col, false, 5)
	tube("metal", a + Vector3.UP * 1.05, b + Vector3.UP * 1.05, 0.035, col, false, 5)
	tube("metal", a + Vector3.UP * 0.55, b + Vector3.UP * 0.55, 0.025, col, false, 5)
	var way := (b - a).normalized()
	_solid_box((a + b) * 0.5 + Vector3.UP * 0.52, Vector3(a.distance_to(b), 1.05, 0.08), Vector3(0, atan2(-way.z, way.x), asin(clampf(way.y, -1, 1))))

func bench(where: Vector3, yaw := 0.0, people := 0) -> void:
	var mark := Props.begin(self) if people == 0 else {}
	var t := Vector3(0, yaw, 0)
	var b := Basis(Vector3.UP, yaw)
	box("paint", where + Vector3.UP * 0.44, Vector3(2.0, 0.07, 0.42), WOOD, false, t)
	for sx in [-0.8, 0.8]:
		box("metal", where + b * Vector3(sx, 0.2, 0), Vector3(0.08, 0.4, 0.36), DARK, false, t)
	_solid_box(where + Vector3.UP * 0.24, Vector3(2.0, 0.46, 0.42), t)
	for i in people:
		sitter(where + b * Vector3(-0.5 + i * 1.0, 0.475, 0), yaw, 0.475, 0.21)
	if people == 0:
		Props.end(mark, "bench")

func table(where: Vector3, size := Vector2(1.8, 0.8), yaw := 0.0, col := WOOD) -> void:
	var mark := Props.begin(self)
	var t := Vector3(0, yaw, 0)
	var b := Basis(Vector3.UP, yaw)
	box("paint", where + Vector3.UP * 0.76, Vector3(size.x, 0.06, size.y), col, false, t)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box("metal", where + b * Vector3(sx * (size.x * 0.5 - 0.08), 0.37, sz * (size.y * 0.5 - 0.08)), Vector3(0.06, 0.74, 0.06), DARK, false, t)
	_solid_box(where + Vector3.UP * 0.4, Vector3(size.x, 0.78, size.y), t)
	Props.end(mark, "furniture")

func workbench(where: Vector3, yaw := 0.0) -> void:
	var mark := Props.begin(self)
	table(where, Vector2(2.6, 0.8), yaw)
	var b := Basis(Vector3.UP, yaw)
	box("metal", where + b * Vector3(-0.9, 0.93, 0.1), Vector3(0.3, 0.28, 0.24), Color(0.25, 0.4, 0.5), false, Vector3(0, yaw, 0))
	box("paint", where + b * Vector3(0.2, 0.86, -0.05), Vector3(0.6, 0.14, 0.3), Color(0.65, 0.15, 0.12), false, Vector3(0, yaw + 0.2, 0))
	for i in 4:
		tube("metal", where + b * Vector3(0.65 + i * 0.13, 0.81, -0.2), where + b * Vector3(0.7 + i * 0.13, 0.81, 0.2), 0.02, STEEL, false, 5)
	box("paint", where + b * Vector3(0, 1.45, -0.42), Vector3(2.6, 1.1, 0.06), WOOD * 0.7, false, Vector3(0, yaw, 0))
	for i in 7:
		box("metal", where + b * Vector3(-1.1 + i * 0.36, 1.45 + 0.1 * (i % 2), -0.36), Vector3(0.06, 0.4 + 0.1 * (i % 3), 0.04), STEEL, false, Vector3(0, yaw, 0))
	Props.end(mark, "furniture")

func brazier(where: Vector3) -> void:
	var mark := Props.begin(self)
	drum("metal", where, 0.3, 0.3, 0.85, RUST * 0.6, true, 12, Color(0.1, 0.04, 0.02))
	for i in 5:
		var a := i * 1.3
		box("glow", where + Vector3(cos(a) * 0.13, 0.9, sin(a) * 0.13), Vector3(0.09, 0.16 + 0.05 * (i % 3), 0.09), Color(1.0, 0.42 + 0.08 * (i % 3), 0.08), false, Vector3(0.3, a, 0.2))
	light(where + Vector3(0, 2.6, 0), where, 7.0, 3.0, Color(1.0, 0.5, 0.2), 70.0)
	Props.end(mark, "drum")

# Floodlight tower on a trailer.
func flood(where: Vector3, yaw := 0.0, lit := true) -> void:
	var mark := Props.begin(self)
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	box("metal", where + Vector3(0, 0.75, 0), Vector3(1.6, 0.9, 1.0), YELLOW, true, t)
	for s in [-0.6, 0.6]:
		tube("paint", where + b * Vector3(-0.1, 0.3, s - 0.1 * signf(s)), where + b * Vector3(-0.1, 0.3, s + 0.1 * signf(s)), 0.3, TYRE)
		box("metal", where + b * Vector3(0, 0.12, s * 2.0), Vector3(0.3, 0.08, 1.0), DARK, false, t)
	tube("metal", where + Vector3.UP * 1.1, where + Vector3.UP * 7.2, 0.09, STEEL)
	for i in 4:
		var p := where + b * Vector3(-0.9 + i * 0.6, 7.2, -0.1)
		box("metal", p, Vector3(0.5, 0.4, 0.2), DARK, false, Vector3(-0.5, yaw, 0))
		box("glow", p + b * Vector3(0, -0.06, -0.11), Vector3(0.42, 0.32, 0.03), Color(1.0, 0.93, 0.78), false, Vector3(-0.5, yaw, 0))
	if lit:
		light(where + Vector3(0, 7.0, 0) + b * Vector3(0, 0, -0.5), where + b * Vector3(0, 0, -11), 26.0, 7.0, Color(1.0, 0.86, 0.66), 50.0)
	Props.end(mark, "flood")

# ------------------------------------------------------------------ buildings

# A 12 m shipping container, long side on x. Open ones can be walked through.
func container(where: Vector3, yaw: float, col: Color, open := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	var length := 12.2 if not open else 9.0
	for sz in [-1.0, 1.0]:
		box("metal", where + b * Vector3(0, 1.3, sz * 1.19), Vector3(length, 2.6, 0.08), col, open, t)
		for i in int(length / 0.62):
			box("metal", where + b * Vector3(-length * 0.5 + 0.4 + i * 0.62, 1.3, sz * 1.24), Vector3(0.24, 2.3, 0.06), col * 0.86, false, t)
	box("metal", where + Vector3(0, 2.57, 0), Vector3(length, 0.08, 2.44), col * 0.92, open, t)
	box("metal", where + Vector3(0, 0.04, 0), Vector3(length, 0.1, 2.44), DARK, false, t)
	if open:
		for i in 2:
			box("metal", where + b * Vector3(length * 0.5 + 0.55, 1.3, (i * 2 - 1) * 1.5), Vector3(1.2, 2.4, 0.06), col * 0.8, false, Vector3(0, yaw + (i * 2 - 1) * 0.5, 0))
	else:
		for sx in [-1.0, 1.0]:
			box("metal", where + b * Vector3(sx * length * 0.5, 1.3, 0), Vector3(0.1, 2.6, 2.44), col * 0.9, false, t)
			for k in [-0.7, -0.35, 0.35, 0.7]:
				box("metal", where + b * Vector3(sx * (length * 0.5 + 0.07), 1.3, k), Vector3(0.05, 2.4, 0.05), STEEL, false, t)
		_solid_box(where + Vector3.UP * 1.3, Vector3(length, 2.62, 2.5), t)

# A site hut 8 x 3.4 m with a door in its front (+z) and an office inside.
func cabin(where: Vector3, yaw: float, col: Color, title := "", staffed := true) -> void:
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	var inside := Color(0.72, 0.70, 0.64)
	box("paint", Vector3(0, 0.06, 0), Vector3(8, 0.16, 3.4), DARK)
	box("metal", Vector3(0, 2.95, 0), Vector3(8.3, 0.14, 3.7), col * 0.75)
	box("paint", Vector3(0, 1.5, -1.66), Vector3(8, 2.76, 0.1), col)
	for sx in [-1.0, 1.0]:
		box("paint", Vector3(sx * 3.96, 1.5, 0), Vector3(0.1, 2.76, 3.4), col)
	# Front: door at x 2.2, a long window at x -1.2.
	box("paint", Vector3(3.35, 1.5, 1.66), Vector3(1.2, 2.76, 0.1), col)
	box("paint", Vector3(0.95, 1.5, 1.66), Vector3(1.3, 2.76, 0.1), col)
	box("paint", Vector3(2.17, 2.62, 1.66), Vector3(1.2, 0.52, 0.1), col)
	box("paint", Vector3(-3.4, 1.5, 1.66), Vector3(1.1, 2.76, 0.1), col)
	box("paint", Vector3(-1.25, 0.6, 1.66), Vector3(3.2, 0.96, 0.1), col)
	box("paint", Vector3(-1.25, 2.5, 1.66), Vector3(3.2, 0.76, 0.1), col)
	for i in 3:
		box("paint", Vector3(-2.8 + i * 1.55, 1.6, 1.66), Vector3(0.07, 1.1, 0.12), DARK, false)
	box("paint", Vector3(2.75, 1.15, 2.15), Vector3(0.06, 2.1, 1.05), col * 0.6, false)
	box("paint", Vector3(0, 0.15, 0), Vector3(7.8, 0.03, 3.2), Color(0.35, 0.31, 0.27), false)
	# Desk, chair, plans, cabinets, kettle.
	table(Vector3(-1.9, 0.14, 0.95), Vector2(2.2, 0.8), 0.0)
	box("glow", Vector3(-2.2, 1.17, 1.0), Vector3(0.5, 0.34, 0.03), Color(0.35, 0.62, 0.60), false, Vector3(0, PI - 0.1, 0))
	box("paint", Vector3(-1.3, 0.95, 1.0), Vector3(0.45, 0.02, 0.32), Color(0.85, 0.82, 0.72), false, Vector3(0, 0.2, 0))
	for i in 3:
		box("metal", Vector3(-3.5 + i * 0.55, 0.8, -1.35), Vector3(0.5, 1.3, 0.5), STEEL * (0.9 + 0.1 * i))
	for i in 2:
		box("paint", Vector3(-1.3 + i * 1.7, 1.75, -1.59), Vector3(1.4, 0.95, 0.03), [Color(0.55, 0.68, 0.75), Color(0.80, 0.74, 0.58)][i], false)
		for k in 4:
			box("paint", Vector3(-1.3 + i * 1.7, 1.45 + k * 0.18, -1.57), Vector3(1.1 - 0.2 * (k % 3), 0.025, 0.02), DARK, false)
	table(Vector3(1.0, 0.14, -1.25), Vector2(1.5, 0.55), 0.0, inside)
	drum("metal", Vector3(0.7, 0.93, -1.25), 0.1, 0.08, 0.22, STEEL, false, 10)
	for i in 3:
		drum("paint", Vector3(1.05 + i * 0.14, 0.93, -1.2), 0.04, 0.045, 0.1, [Color(0.7, 0.2, 0.15), CONC, Color(0.2, 0.35, 0.5)][i], false, 8)
	box("glow", Vector3(-0.4, 2.84, 0), Vector3(2.4, 0.06, 0.2), Color(1.0, 0.9, 0.72), false)
	light(Vector3(-0.3, 2.75, 0), Vector3(-0.3, 0, 0), 6.0, 3.2, Color(1.0, 0.84, 0.62), 74.0)
	box("metal", Vector3(-3.2, 1.9, -1.95), Vector3(0.9, 0.6, 0.45), CONC, false)
	if title != "":
		sign_board(title, Vector3(-1.25, 2.55, 1.76), 0.0, 0.3)
	if staffed:
		# In the chair behind the desk, looking out of the window.
		box("paint", Vector3(-1.9, 0.60, 0.1), Vector3(0.46, 0.06, 0.46), DARK, false)
		box("paint", Vector3(-1.9, 0.9, -0.16), Vector3(0.44, 0.5, 0.05), DARK, false)
		tube("metal", Vector3(-1.9, 0.15, 0.1), Vector3(-1.9, 0.6, 0.1), 0.04, STEEL)
		sitter(Vector3(-1.9, 0.63, 0.1), PI, 0.465, 0.23)
	frame = keep

# A steel barn open on its long sides: w along x, d along z.
func shed(where: Vector3, w: float, d: float, h: float, col := STEEL, title := "") -> void:
	var bays := maxi(1, roundi(w / 7.0))
	for i in bays + 1:
		var x := where.x - w * 0.5 + w * i / bays
		for sz in [-1.0, 1.0]:
			box("metal", Vector3(x, where.y + h * 0.5, where.z + sz * d * 0.5), Vector3(0.3, h, 0.3), DARK * 1.6)
			box("concrete", Vector3(x, where.y + 0.15, where.z + sz * d * 0.5), Vector3(0.7, 0.3, 0.7), CONC)
			tube("metal", Vector3(x, where.y + h - 1.3, where.z + sz * d * 0.5), Vector3(x, where.y + h + 0.1, where.z + sz * (d * 0.5 - 1.5)), 0.07, DARK * 1.6)
		box("metal", Vector3(x, where.y + h + 0.1, where.z), Vector3(0.25, 0.4, d), DARK * 1.6, false)
	var slope := 0.14
	for sz in [-1.0, 1.0]:
		var run := d * 0.5 + 0.7
		box("metal", Vector3(where.x, where.y + h + 0.35 + sin(slope) * run * 0.5, where.z + sz * run * 0.5), Vector3(w + 1.4, 0.12, run / cos(slope)), col, true, Vector3(sz * slope, 0, 0))
		for i in int(w / 1.4):
			box("metal", Vector3(where.x - w * 0.5 + 0.7 + i * 1.4, where.y + h + 0.44 + sin(slope) * run * 0.5, where.z + sz * run * 0.5), Vector3(0.14, 0.08, run / cos(slope)), col * 0.85, false, Vector3(sz * slope, 0, 0))
		if title != "":
			sign_board(title, where + Vector3(0, h - 0.35, sz * (d * 0.5 + 0.22)), 0.0 if sz > 0 else PI, 0.55)
	for i in bays:
		var x := where.x - w * 0.5 + w * (i + 0.5) / bays
		box("glow", Vector3(x, where.y + h - 0.1, where.z), Vector3(0.3, 0.08, 2.2), Color(1.0, 0.9, 0.7), false)
		if i % 2 == 0:
			light(Vector3(x, where.y + h - 0.2, where.z), Vector3(x, where.y, where.z), h + 7.0, 4.5, Color(1.0, 0.82, 0.58), 68.0)

# A lookout deck on steel legs with a wedge of a ramp up its -x side.
func deck(where: Vector3, w: float, d: float, h: float, col := STEEL) -> void:
	box("metal", where + Vector3(0, h - 0.1, 0), Vector3(w, 0.2, d), col)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box("metal", where + Vector3(sx * (w * 0.5 - 0.2), h * 0.5 - 0.1, sz * (d * 0.5 - 0.2)), Vector3(0.25, h - 0.2, 0.25), DARK * 1.5)
		tube("metal", where + Vector3(sx * (w * 0.5 - 0.2), 0.2, -d * 0.5 + 0.2), where + Vector3(sx * (w * 0.5 - 0.2), h - 0.3, d * 0.5 - 0.2), 0.05, DARK * 1.5)
	rail(where + Vector3(-w * 0.5, h, -d * 0.5), where + Vector3(w * 0.5, h, -d * 0.5))
	rail(where + Vector3(w * 0.5, h, -d * 0.5), where + Vector3(w * 0.5, h, d * 0.5))
	rail(where + Vector3(w * 0.5, h, d * 0.5), where + Vector3(-w * 0.5, h, d * 0.5))
	ramp("concrete", where + Vector3(-w * 0.5 - h * 2.55, 0, 0), where + Vector3(-w * 0.5, h, 0), minf(d, 3.0), CONC * 0.9)

# Four braced steel legs under a platform whose walking surface is `top`. Slim enough to fight round.
func stand(top: Vector3, size: Vector2, foot := 0.0, col := STEEL, inset := 0.5) -> void:
	var hx := size.x * 0.5 - inset
	var hz := size.y * 0.5 - inset
	var high := top.y - 0.6 - foot
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box("metal", Vector3(top.x + sx * hx, foot + high * 0.5, top.z + sz * hz), Vector3(0.42, high, 0.42), col)
			box("concrete", Vector3(top.x + sx * hx, foot + 0.18, top.z + sz * hz), Vector3(1.1, 0.36, 1.1), CONC * 0.8, false)
	var bays := maxi(1, roundi((high - 3.2) / 4.5))
	for i in bays:
		var y0 := foot + 3.2 + (high - 3.2) * i / bays
		var y1 := foot + 3.2 + (high - 3.2) * (i + 1) / bays
		for s in [-1.0, 1.0]:
			for pair: Array in [[Vector3(-hx, 0, s * hz), Vector3(hx, 0, s * hz)], [Vector3(s * hx, 0, -hz), Vector3(s * hx, 0, hz)]]:
				var a: Vector3 = Vector3(top.x, 0, top.z) + pair[0]
				var b: Vector3 = Vector3(top.x, 0, top.z) + pair[1]
				tube("metal", a + Vector3.UP * y0, b + Vector3.UP * y1, 0.07, col * 0.85, false, 5)
				tube("metal", b + Vector3.UP * y0, a + Vector3.UP * y1, 0.07, col * 0.85, false, 5)
				tube("metal", a + Vector3.UP * y0, b + Vector3.UP * y0, 0.09, col * 0.85, false, 5)

# A cable hanging between two points.
func sling(a: Vector3, b: Vector3, sag: float, r := 0.05, col := DARK) -> void:
	var last := a
	for i in range(1, 9):
		var t := i / 8.0
		var next := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		tube("metal", last, next, r, col, false, 5)
		last = next

# Light with no shadow and no place, for a map whose one lamp leaves half of everything black.
static func bounce(parent: Node3D, degrees: Vector3, col: Color, energy: float) -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Bounce"
	sun.rotation_degrees = degrees
	sun.light_color = col
	sun.light_energy = energy
	sun.light_specular = 0.1
	sun.shadow_enabled = false
	parent.add_child(sun)

func tank(where: Vector3, r: float, h: float, col := CONC, title := "") -> void:
	drum("concrete", where, r + 0.35, r + 0.35, 0.35, CONC * 0.8, true, 20)
	drum("metal", where + Vector3.UP * 0.35, r, r, h, col, true, 20)
	drum("metal", where + Vector3.UP * (h + 0.35), r, r * 0.2, r * 0.22, col * 0.85, false, 20)
	for i in 3:
		drum("metal", where + Vector3.UP * (0.35 + h * (i + 0.6) / 3.2), r + 0.05, r + 0.05, 0.1, col * 0.75, false, 20)
	for s in [-0.22, 0.22]:
		tube("metal", where + Vector3(s, 0.4, r + 0.14), where + Vector3(s, h + 0.9, r + 0.14), 0.03, DARK, false, 5)
	for i in int(h / 0.4):
		tube("metal", where + Vector3(-0.22, 0.7 + i * 0.4, r + 0.14), where + Vector3(0.22, 0.7 + i * 0.4, r + 0.14), 0.02, DARK, false, 4)
	if title != "":
		sign_board(title, where + Vector3(0, h * 0.62, r + 0.24), 0.0, 0.42)

# A concrete culvert ring lying along x: 3 m clear inside, open both ends.
func culvert(where: Vector3, yaw: float, length := 5.0, r := 1.65, col := CONC) -> void:
	var xf := frame * Transform3D(Basis(Vector3.UP, yaw), where + Vector3.UP * r)
	var bag := _bag("concrete", xf.origin)
	var faces := PackedVector3Array()
	var sides := 18
	var shade := _shade("concrete", col)
	for k in sides:
		var a := TAU * k / sides
		var b := TAU * (k + 1) / sides
		var pts: Array = []
		for q: Array in [[a, r + 0.22], [b, r + 0.22], [a, r], [b, r]]:
			for end in [-0.5, 0.5]:
				pts.append(xf * Vector3(end * length, sin(q[0]) * q[1], cos(q[0]) * q[1]))
		var mid := xf * Vector3(0, sin((a + b) * 0.5) * (r + 0.11), cos((a + b) * 0.5) * (r + 0.11))
		for f: Array in [[0, 1, 3, 2, 1.0], [4, 5, 7, 6, 0.72], [0, 2, 6, 4, 0.92], [1, 3, 7, 5, 0.92]]:
			_tri(bag, pts[f[0]], pts[f[1]], pts[f[2]], shade * f[4], mid)
			_tri(bag, pts[f[0]], pts[f[2]], pts[f[3]], shade * f[4], mid)
			for i in [0, 1, 2, 0, 2, 3]:
				faces.append(pts[f[i]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	_collide(shape, Transform3D())
	for s in [-1.0, 1.0]:
		box("paint", where + Basis(Vector3.UP, yaw) * Vector3(length * 0.3, 0.12, s * 1.2), Vector3(0.25, 0.3, 0.4), WOOD, false, Vector3(0, yaw, 0))

# ------------------------------------------------------------------ plant

func _wheel(centre: Vector3, across: Vector3, r: float, w: float) -> void:
	tube("paint", centre - across * w * 0.5, centre + across * w * 0.5, r, TYRE, false, 14)
	tube("metal", centre - across * (w * 0.5 + 0.03), centre + across * (w * 0.5 + 0.03), r * 0.5, STEEL, false, 10)

# Articulated dump truck, nose on -x, with a load.
func dumper(where: Vector3, yaw: float, col := YELLOW, load_col := Color(0.62, 0.52, 0.42)) -> void:
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	for x in [-3.1, 1.4, 3.1]:
		for s in [-1.25, 1.25]:
			_wheel(Vector3(x, 0.85, s), Vector3.BACK, 0.85, 0.6)
	box("metal", Vector3(0, 1.1, 0), Vector3(8.0, 0.5, 1.3), DARK, false)
	box("metal", Vector3(-3.5, 1.9, 0), Vector3(2.0, 1.2, 2.2), col, false)
	box("metal", Vector3(-4.55, 1.8, 0), Vector3(0.12, 0.8, 1.6), DARK, false)
	box("metal", Vector3(-2.1, 2.5, 0.0), Vector3(1.5, 1.8, 2.0), col * 0.95, false)
	box("paint", Vector3(-2.88, 2.85, 0), Vector3(0.06, 0.85, 1.7), Color(0.12, 0.17, 0.2), false)
	for s in [-1.02, 1.02]:
		box("paint", Vector3(-2.1, 2.85, s), Vector3(1.1, 0.75, 0.05), Color(0.12, 0.17, 0.2), false)
		box("glow", Vector3(-4.62, 1.75, s * 0.8), Vector3(0.05, 0.22, 0.32), Color(1.0, 0.92, 0.72), false)
	box("metal", Vector3(1.9, 1.75, 0), Vector3(5.4, 0.3, 2.7), col * 0.8, false, Vector3(0, 0, 0.05))
	for s in [-1.4, 1.4]:
		box("metal", Vector3(1.9, 2.35, s), Vector3(5.4, 1.2, 0.14), col, false, Vector3(-0.12 * signf(s), 0, 0.05))
	box("metal", Vector3(-0.8, 2.5, 0), Vector3(0.14, 1.5, 2.8), col, false)
	if load_col.a > 0.0:
		box("rock", Vector3(1.8, 2.6, 0), Vector3(4.6, 1.0, 2.4), load_col, false, Vector3(0.1, 0.1, 0.05))
		box("rock", Vector3(1.6, 3.0, 0.1), Vector3(2.8, 0.8, 1.5), load_col * 0.94, false, Vector3(0.3, 0.5, 0.2))
	_solid_box(Vector3(-0.1, 1.7, 0), Vector3(9.0, 3.0, 2.9))
	frame = keep

# Tracked excavator, arm out over -x.
func digger(where: Vector3, yaw: float, col := YELLOW) -> void:
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	for s in [-1.1, 1.1]:
		box("paint", Vector3(0, 0.48, s), Vector3(4.0, 0.8, 0.6), TYRE, false)
		for x in [-1.9, 1.9]:
			tube("paint", Vector3(x, 0.48, s - 0.3), Vector3(x, 0.48, s + 0.3), 0.47, TYRE, false, 12)
		for i in 4:
			tube("metal", Vector3(-1.2 + i * 0.8, 0.42, s - 0.33), Vector3(-1.2 + i * 0.8, 0.42, s + 0.33), 0.2, STEEL, false, 8)
	drum("metal", Vector3(0, 0.85, 0), 0.9, 0.9, 0.3, DARK, false)
	box("metal", Vector3(0.6, 1.75, 0), Vector3(3.2, 1.2, 2.5), col, false)
	box("metal", Vector3(1.9, 1.75, 0), Vector3(0.7, 1.0, 2.3), DARK, false)
	box("metal", Vector3(-1.0, 2.4, 0.75), Vector3(1.5, 1.7, 1.0), col * 0.95, false)
	for p: Array in [[Vector3(-1.77, 2.6, 0.75), Vector3(0.04, 1.1, 0.85)], [Vector3(-1.0, 2.6, 1.27), Vector3(1.2, 1.0, 0.04)], [Vector3(-1.0, 2.6, 0.23), Vector3(1.2, 1.0, 0.04)]]:
		box("paint", p[0], p[1], Color(0.12, 0.17, 0.2), false)
	box("metal", Vector3(-2.7, 3.5, -0.35), Vector3(3.8, 0.5, 0.4), col, false, Vector3(0, 0, -0.72))
	box("metal", Vector3(-5.0, 3.6, -0.35), Vector3(3.0, 0.4, 0.34), col, false, Vector3(0, 0, 0.78))
	tube("metal", Vector3(-1.4, 2.0, -0.35), Vector3(-2.9, 3.3, -0.35), 0.08, STEEL)
	tube("metal", Vector3(-3.6, 4.7, -0.35), Vector3(-4.5, 4.45, -0.35), 0.08, STEEL)
	box("metal", Vector3(-6.1, 2.05, -0.35), Vector3(1.1, 1.0, 1.3), DARK, false, Vector3(0, 0, 0.3))
	for i in 4:
		box("metal", Vector3(-6.55, 1.45, -0.85 + i * 0.33), Vector3(0.12, 0.35, 0.12), STEEL, false, Vector3(0, 0, 0.4))
	_solid_box(Vector3(0.3, 1.4, 0), Vector3(4.2, 2.6, 2.8))
	_solid_box(Vector3(-6.0, 1.9, -0.35), Vector3(1.1, 1.2, 1.3))
	frame = keep

func forklift(where: Vector3, yaw: float, laden := true) -> void:
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	for x in [-0.65, 0.75]:
		for s in [-0.5, 0.5]:
			_wheel(Vector3(x, 0.32, s), Vector3.BACK, 0.32, 0.22)
	box("metal", Vector3(0.3, 0.75, 0), Vector3(1.9, 0.7, 1.05), YELLOW, false)
	box("paint", Vector3(0.15, 1.15, 0), Vector3(0.5, 0.15, 0.5), TYRE, false)
	box("paint", Vector3(0.42, 1.4, 0), Vector3(0.1, 0.5, 0.5), TYRE, false)
	for x in [-0.5, 1.0]:
		for s in [-0.48, 0.48]:
			tube("metal", Vector3(x, 1.0, s), Vector3(x * 0.8, 2.15, s), 0.035, DARK, false, 5)
	box("metal", Vector3(0.2, 2.17, 0), Vector3(1.5, 0.06, 1.05), DARK, false)
	for s in [-0.3, 0.3]:
		box("metal", Vector3(-0.95, 1.2, s), Vector3(0.1, 2.3, 0.1), DARK, false)
		box("metal", Vector3(-1.5, 0.16, s), Vector3(1.1, 0.05, 0.12), STEEL, false)
	_solid_box(Vector3(0.1, 1.1, 0), Vector3(2.2, 2.2, 1.1))
	if laden:
		pallet(Vector3(-1.65, 0.18, 0), 2)
	frame = keep

func generator(where: Vector3, yaw := 0.0, col := Color(0.30, 0.42, 0.36)) -> void:
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	box("concrete", where + Vector3.UP * 0.1, Vector3(4.4, 0.2, 2.2), CONC * 0.8, false, t)
	box("metal", where + Vector3.UP * 1.05, Vector3(3.8, 1.7, 1.6), col, true, t)
	for s in [-0.82, 0.82]:
		for i in 6:
			box("metal", where + b * Vector3(-1.4 + i * 0.26, 1.1, s), Vector3(0.16, 1.1, 0.05), DARK, false, t)
		box("metal", where + b * Vector3(1.0, 1.2, s), Vector3(0.9, 0.8, 0.05), col * 0.7, false, t)
		box("glow", where + b * Vector3(1.2, 1.4, s * 1.04), Vector3(0.16, 0.1, 0.03), Color(0.35, 0.95, 0.5), false, t)
	tube("metal", where + b * Vector3(-1.2, 1.9, 0), where + b * Vector3(-1.2, 2.7, 0), 0.1, RUST)

# An inclined belt from `a` (low) to `b` (high) on trestles, with stone on it.
func conveyor(a: Vector3, b: Vector3, col := RUST, load_col := Color(0.62, 0.52, 0.42)) -> void:
	var way := b - a
	var flat := Vector3(way.x, 0, way.z).normalized()
	var length := way.length()
	var turn := Vector3(0, atan2(-flat.z, flat.x), asin(way.y / length))
	var mid := (a + b) * 0.5
	var across := flat.cross(Vector3.UP)
	box("paint", mid, Vector3(length, 0.1, 0.95), DARK, true, turn)
	for s in [-0.6, 0.6]:
		box("metal", mid + across * s, Vector3(length, 0.42, 0.1), col, false, turn)
		for i in int(length / 1.5):
			var p: Vector3 = a.lerp(b, (i + 0.5) * 1.5 / length) + across * s
			tube("metal", p + Vector3(0, -0.2, 0), p + flat * 0.7 + Vector3(0, -0.75, 0), 0.03, col * 0.8, false, 4)
		tube("metal", a + across * s + Vector3.DOWN * 0.1, b + across * s + Vector3.DOWN * 0.8, 0.05, col, false, 5)
	for i in int(length / 0.8):
		var p := a.lerp(b, (i + 0.4) * 0.8 / length)
		box("rock", p + Vector3.UP * 0.12, Vector3(0.4, 0.2, 0.3) * (0.8 + 0.4 * float(i % 3) / 2.0), load_col * (0.9 + 0.1 * (i % 2)), false, Vector3(i, i * 1.7, 0))
	var legs := maxi(1, int(length / 7.0))
	for i in legs:
		var p := a.lerp(b, (i + 1.0) / (legs + 0.35))
		var foot: float = a.y - 0.6
		if p.y - foot < 1.2:
			continue
		for s in [-1.0, 1.0]:
			tube("metal", Vector3(p.x, foot, p.z) + across * s * 1.1, p + across * s * 0.55, 0.1, col, true, 6)
		tube("metal", Vector3(p.x, lerpf(foot, p.y, 0.45), p.z) - across * 0.85, Vector3(p.x, lerpf(foot, p.y, 0.45), p.z) + across * 0.85, 0.06, col, false, 5)
	tube("metal", b - across * 0.6, b + across * 0.6, 0.3, STEEL, false, 10)
	box("metal", a + Vector3(0, 0.55, 0), Vector3(1.8, 0.9, 1.8), col * 0.9, true, Vector3(0, turn.y, 0))

# Travelling gantry crane: two A-frames `span` apart along z, a beam at `h`, a block on its hook.
func gantry(where: Vector3, span: float, h: float, hung := true, col := YELLOW) -> void:
	for s in [-1.0, 1.0]:
		var z: float = where.z + s * span * 0.5
		for x in [-2.4, 2.4]:
			tube("metal", Vector3(where.x + x, where.y + 0.5, z), Vector3(where.x + x * 0.3, where.y + h, z), 0.24, col, true, 8)
			_wheel(Vector3(where.x + x, where.y + 0.32, z), Vector3.BACK, 0.32, 0.3)
		box("metal", Vector3(where.x, where.y + 0.65, z), Vector3(5.6, 0.4, 0.5), col * 0.85, true)
		box("metal", Vector3(where.x, where.y + h * 0.55, z), Vector3(2.8, 0.2, 0.2), col, false)
	box("metal", where + Vector3(0, h + 0.4, 0), Vector3(1.0, 0.9, span + 3.0), col)
	for i in int(span / 3.0):
		box("metal", where + Vector3(0.52, h + 0.4, -span * 0.5 + 1.5 + i * 3.0), Vector3(0.05, 0.7, 0.12), DARK, false)
	var hook := where + Vector3(0, 0, span * 0.14)
	box("metal", hook + Vector3(0, h - 0.4, 0), Vector3(1.5, 0.8, 1.3), DARK, false)
	var low := 4.0 if hung else h - 3.0
	for s in [-0.2, 0.2]:
		tube("metal", hook + Vector3(s, h - 0.7, 0), hook + Vector3(s, low + 0.6, 0), 0.035, DARK, false, 4)
	box("metal", hook + Vector3(0, low + 0.4, 0), Vector3(0.6, 0.5, 0.4), YELLOW, false)
	if hung:
		box("concrete", hook + Vector3(0, low - 1.1, 0), Vector3(2.4, 1.7, 1.6), Color(0.78, 0.72, 0.62), true, Vector3(0, 0.2, 0))
		for s in [-0.7, 0.7]:
			tube("metal", hook + Vector3(s, low - 0.25, 0), hook + Vector3(0, low + 0.3, 0), 0.03, DARK, false, 4)

# Sawn blocks in rows with the drill marks down their faces.
func blocks(where: Vector3, columns: int, rows: int, high := 2, col := Color(0.80, 0.74, 0.64)) -> void:
	for i in columns:
		for j in rows:
			for k in high - ((i + j) % 2):
				var turn := 0.05 * sin(i * 3.0 + j * 5.0 + k)
				var p := where + Vector3(i * 3.1, 0.12 + k * 1.52 + 0.7, j * 2.5)
				var s := Vector3(2.5, 1.38, 1.6)
				box("concrete", p, s, col * (0.92 + 0.05 * float((i * 2 + j + k) % 4)), true, Vector3(0, turn, 0))
				for d in 6:
					box("concrete", p + Vector3(-1.0 + d * 0.4, 0, 0.8), Vector3(0.06, 1.38, 0.04), col * 0.6, false, Vector3(0, turn, 0))
			for s in [-0.8, 0.8]:
				box("paint", where + Vector3(i * 3.1 + s, 0.06, j * 2.5), Vector3(0.18, 0.12, 1.7), WOOD * 0.8, false)

# A stand of long pipe on bearers, along x.
func pipes(where: Vector3, length: float, count: int, r: float, col: Color) -> void:
	var row := count
	var y := where.y + 0.15 + r
	while row > 0:
		for i in row:
			var z := where.z + (i - (row - 1) * 0.5) * r * 2.02
			tube("metal", Vector3(where.x - length * 0.5, y, z), Vector3(where.x + length * 0.5, y, z), r, col * (0.92 + 0.08 * ((i + row) % 2)), false, 12)
			for e in [-1.0, 1.0]:
				tube("paint", Vector3(where.x + e * length * 0.5, y, z), Vector3(where.x + e * (length * 0.5 + 0.01), y, z), r * 0.82, DARK * 0.4, false, 12)
		_solid_box(Vector3(where.x, y, where.z), Vector3(length, r * 1.8, row * r * 2.0))
		row -= 1
		y += r * 1.75
	for e in [-0.32, 0.32]:
		box("paint", where + Vector3(e * length, 0.08, 0), Vector3(0.25, 0.16, count * r * 2.0 + 0.6), WOOD, false)
		for s in [-1.0, 1.0]:
			box("metal", where + Vector3(e * length, r, s * (count * r + 0.2)), Vector3(0.12, r * 2.2, 0.12), DARK, false)

# A round settling tank with a bridge arm over dark water.
func settler(where: Vector3, r: float) -> void:
	var sides := 22
	for k in sides:
		var a := TAU * (k + 0.5) / sides
		var w := TAU * (r + 0.2) / sides + 0.12
		box("concrete", where + Vector3(cos(a) * r, 0.65, sin(a) * r), Vector3(0.4, 1.3, w), CONC, true, Vector3(0, -a, 0))
		box("concrete", where + Vector3(cos(a) * r, 1.33, sin(a) * r), Vector3(0.62, 0.1, w), CONC * 1.1, false, Vector3(0, -a, 0))
	drum("water", where, r - 0.1, r - 0.1, 0.92, Color.WHITE, true, 22)
	drum("concrete", where, 0.9, 0.9, 1.9, CONC, true, 12)
	box("metal", where + Vector3(r * 0.5, 1.75, 0), Vector3(r + 1.0, 0.16, 1.1), STEEL)
	for s in [-0.5, 0.5]:
		tube("metal", where + Vector3(0, 2.7, s), where + Vector3(r + 0.8, 2.7, s), 0.03, YELLOW, false, 5)
		for i in 6:
			var x := (r + 0.8) * i / 5.0
			tube("metal", where + Vector3(x, 1.8, s), where + Vector3(x, 2.7, s), 0.025, YELLOW, false, 4)
	for i in 5:
		box("metal", where + Vector3(1.6 + i * (r - 2.2) / 4.0, 1.15, 0), Vector3(0.06, 1.1, 0.9), RUST, false, Vector3(0, 0.6, 0))
	drum("metal", where + Vector3.UP * 1.9, 0.5, 0.35, 0.8, Color(0.2, 0.38, 0.45), false, 10)

# A working barge sitting on its keel blocks, long on x, 40 x 10 m: deck at 2.6 m, a gangway each
# end, cargo hatches for cover and a wheelhouse to go into.
func barge(where: Vector3, title: String, hull := Color(0.22, 0.30, 0.34)) -> void:
	var keep := frame
	frame = frame * Transform3D(Basis(), where)
	for i in 9:
		box("paint", Vector3(-16 + i * 4.0, 0.25, 0), Vector3(0.6, 0.5, 9.4), WOOD * 0.7, false)
	box("metal", Vector3(0, 1.5, 0), Vector3(36, 2.1, 10), hull)
	box("metal", Vector3(0, 0.95, 0), Vector3(36.06, 0.9, 10.06), RUST * 0.85, false)
	box("metal", Vector3(0, 1.9, 0), Vector3(36.05, 0.1, 10.05), Color(0.8, 0.76, 0.66), false)
	for s in [-1.0, 1.0]:
		ramp("metal", Vector3(s * 24.6, 0, 0), Vector3(s * 17.9, 2.55, 0), 3.4, STEEL * 0.8)
		for z in [-1.0, 1.0]:
			box("metal", Vector3(s * 18.0, 1.7, z * 3.4), Vector3(2.4, 1.7, 3.1), hull, true, Vector3(0, 0, -s * 0.5))
			rail(Vector3(s * 24.4, 0.1, z * 1.7), Vector3(s * 18, 2.55, z * 1.7), STEEL)
			for i in 3:
				tube("metal", Vector3(s * (15.5 - i * 0.7), 2.55, z * 4.4), Vector3(s * (15.5 - i * 0.7), 3.0, z * 4.4), 0.14, DARK, false, 8)
	for z in [-1.0, 1.0]:
		rail(Vector3(-17.8, 2.55, z * 4.9), Vector3(17.8, 2.55, z * 4.9), STEEL)
		for i in 7:
			tube("paint", Vector3(-15 + i * 5.0, 1.5, z * 5.25), Vector3(-15 + i * 5.0, 1.51, z * 5.0), 0.55, TYRE, false, 14)
	# Hatches: a coaming, and a cover half off the second.
	for i in 2:
		var x := -9.5 + i * 9.0
		box("metal", Vector3(x, 2.95, 0), Vector3(6.6, 0.8, 5.0), hull * 1.2)
		for k in 5:
			box("metal", Vector3(x - 2.6 + k * 1.3 + (0.5 if i == 1 and k > 2 else 0.0), 3.4, 0.0 if i == 0 or k < 3 else 0.9), Vector3(1.2, 0.12, 5.2), RUST * (0.9 + 0.1 * (k % 2)), false)
	pallet(Vector3(4.6, 2.55, 3.4), 1, 0.2)
	reel(Vector3(-14.2, 2.55, -2.9), 0.8, 0.4)
	drums(Vector3(-4.9, 2.55, -3.6), 4)
	# Wheelhouse, open aft (towards the hatches).
	var wh := Color(0.74, 0.72, 0.64)
	box("paint", Vector3(13.2, 4.0, 0), Vector3(0.14, 2.9, 5.0), wh * 0.95, false)
	_solid_box(Vector3(13.2, 4.0, 0), Vector3(0.2, 2.9, 5.0))
	for z in [-1.0, 1.0]:
		box("paint", Vector3(11.0, 3.15, z * 2.5), Vector3(4.5, 1.2, 0.14), wh)
		box("paint", Vector3(11.0, 5.2, z * 2.5), Vector3(4.5, 0.5, 0.14), wh)
		for x in [8.85, 11.0, 13.1]:
			box("paint", Vector3(x, 4.35, z * 2.5), Vector3(0.18, 1.3, 0.16), wh)
		box("paint", Vector3(8.8, 4.0, z * 1.75), Vector3(0.14, 2.9, 1.5), wh)
	box("metal", Vector3(11.0, 5.5, 0), Vector3(5.2, 0.14, 5.8), RUST * 0.8)
	box("paint", Vector3(13.1, 4.5, 0), Vector3(0.08, 1.0, 4.2), Color(0.10, 0.15, 0.17), false)
	box("paint", Vector3(12.6, 3.05, 0), Vector3(0.8, 1.0, 3.6), WOOD * 0.8)
	tube("paint", Vector3(12.1, 3.75, 0), Vector3(12.16, 3.75, 0), 0.42, WOOD * 0.6, false, 14)
	for i in 4:
		box("glow", Vector3(12.45, 3.6, -1.2 + i * 0.35), Vector3(0.12, 0.05, 0.12), [Color(0.3, 0.9, 0.5), Color(1.0, 0.5, 0.2)][i % 2], false)
	light(Vector3(10.6, 5.3, 0), Vector3(10.6, 2.5, 0), 6.0, 3.0, Color(1.0, 0.76, 0.5), 72.0)
	tube("metal", Vector3(14.6, 2.55, 1.6), Vector3(14.6, 6.6, 1.6), 0.35, RUST, true, 10)
	tube("metal", Vector3(9.5, 5.5, 0), Vector3(9.5, 9.5, 0), 0.07, STEEL)
	box("metal", Vector3(9.5, 8.3, 0), Vector3(0.06, 0.06, 2.4), STEEL, false)
	for z in [-1.0, 1.0]:
		sign_board(title, Vector3(13.0, 2.35 - 0.6, z * 5.09), 0.0 if z > 0 else PI, 0.5, Color(0.9, 0.86, 0.74), hull * 0.8)
	frame = keep

# ------------------------------------------------------------------ out on the road

# A level slab for buildings on open ground; its skirt goes down past the lowest corner. Gives back
# the height of its top.
func pad(x: float, z: float, w: float, d: float, ground: Callable, col := CONC * 0.9) -> float:
	var hi := -INF
	var lo := INF
	for i in 7:
		for j in 7:
			var h: float = ground.call(x - w * 0.5 + w * i / 6.0, z - d * 0.5 + d * j / 6.0)
			hi = maxf(hi, h)
			lo = minf(lo, h)
	if hi - lo > 1.1:
		push_warning("Yard pad at (%.0f, %.0f) steps %.2f m" % [x, z, hi - lo])
	at(x, hi + 0.05, z)
	box("concrete", Vector3(0, -0.1, 0), Vector3(w, 0.2, d), col, false)
	# The earth it was levelled on, banked up all round so it can be walked or driven onto.
	var drop := hi - lo + 0.45
	var out := drop * 2.7
	var p := PackedVector3Array()
	for y in [-0.012, -drop]:
		var more := 0.0 if y > -0.1 else out
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(frame * Vector3(c.x * (w * 0.5 + more), y, c.y * (d * 0.5 + more)))
	var bag := _bag("rock", frame.origin)
	for i in 4:
		var j := (i + 1) % 4
		_tri(bag, p[i], p[j], p[j + 4], _shade("rock", SAND), frame.origin + Vector3.DOWN * drop)
		_tri(bag, p[i], p[j + 4], p[i + 4], _shade("rock", SAND), frame.origin + Vector3.DOWN * drop)
	var shape := ConvexPolygonShape3D.new()
	for i in 4:
		p[i].y += 0.012
	shape.points = p
	_collide(shape, Transform3D())
	return hi + 0.05

# An ore wagon on the rails, long on x.
func wagon(where: Vector3, col := RUST, load_col := Color(0.75, 0.62, 0.48)) -> void:
	for x in [-2.2, -1.2, 1.2, 2.2]:
		for s in [-0.72, 0.72]:
			tube("metal", where + Vector3(x, 0.42, s - 0.06), where + Vector3(x, 0.42, s + 0.06), 0.4, DARK * 1.3, false, 12)
	box("metal", where + Vector3(0, 0.95, 0), Vector3(6.4, 0.25, 1.9), DARK, false)
	for s in [-1.0, 1.0]:
		box("metal", where + Vector3(0, 1.75, s * 1.15), Vector3(6.0, 1.5, 0.1), col, false, Vector3(-0.2 * s * -1.0, 0, 0))
		box("metal", where + Vector3(s * 3.0, 1.7, 0), Vector3(0.1, 1.4, 2.2), col * 0.9, false)
		for i in 5:
			box("metal", where + Vector3(-2.4 + i * 1.2, 1.75, s * 1.21), Vector3(0.12, 1.5, 0.08), col * 0.75, false, Vector3(0.2 * s, 0, 0))
		tube("metal", where + Vector3(s * 3.1, 1.0, 0), where + Vector3(s * 3.6, 1.0, 0), 0.12, DARK)
	for i in 5:
		box("rock", where + Vector3(-2.2 + i * 1.1, 2.35 + 0.12 * (i % 2), 0), Vector3(1.4, 0.7, 1.7), load_col * (0.9 + 0.1 * (i % 3)), false, Vector3(0.2 * (i % 2), i * 0.7, 0.15))
	_solid_box(where + Vector3(0, 1.4, 0), Vector3(6.3, 2.6, 2.4))

func track(length: float, z := 0.0) -> void:
	for i in int(length / 0.75):
		box("paint", Vector3(-length * 0.5 + 0.4 + i * 0.75, 0.05, z), Vector3(0.26, 0.12, 2.5), WOOD * (0.62 + 0.08 * (i % 3)), false)
	for s in [-0.72, 0.72]:
		box("metal", Vector3(0, 0.16, z + s), Vector3(length, 0.14, 0.09), STEEL, false)

func trailer(where: Vector3, yaw: float, col: Color, awning := true) -> void:
	var keep := frame
	frame = frame * Transform3D(Basis(Vector3.UP, yaw), where)
	box("metal", Vector3(0, 1.75, 0), Vector3(6.4, 2.3, 2.4), col)
	box("metal", Vector3(0, 1.45, 0), Vector3(6.44, 0.5, 2.44), CANVAS * 1.5, false)
	box("metal", Vector3(0, 2.95, 0), Vector3(6.0, 0.14, 2.1), col * 0.9, false)
	_wheel(Vector3(-0.3, 0.4, 1.0), Vector3.BACK, 0.4, 0.3)
	_wheel(Vector3(-0.3, 0.4, -1.0), Vector3.BACK, 0.4, 0.3)
	box("metal", Vector3(3.9, 0.55, 0), Vector3(1.6, 0.12, 0.2), DARK, false)
	for x in [-2.6, 2.7]:
		box("concrete", Vector3(x, 0.3, 0), Vector3(0.4, 0.6, 1.6), CONC, false)
	box("paint", Vector3(1.5, 1.65, 1.22), Vector3(0.8, 1.95, 0.05), col * 0.6, false)
	box("paint", Vector3(1.5, 0.3, 1.6), Vector3(1.0, 0.25, 0.6), WOOD)
	box("glow", Vector3(-1.0, 2.05, 1.22), Vector3(1.6, 0.7, 0.05), Color(0.85, 0.62, 0.34), false)
	for i in 3:
		box("paint", Vector3(-1.8 + i * 0.8, 2.05, 1.25), Vector3(0.06, 0.8, 0.04), CONC, false)
	if awning:
		box("paint", Vector3(-0.6, 2.62, 2.4), Vector3(4.6, 0.05, 2.5), col.lerp(CANVAS, 0.6), false, Vector3(0.12, 0, 0))
		for x in [-2.7, 1.5]:
			tube("metal", Vector3(x, 0, 3.5), Vector3(x, 2.45, 3.5), 0.035, STEEL, false, 5)
		table(Vector3(-1.2, 0, 2.6), Vector2(1.2, 0.7), 0.0, CONC)
	frame = keep

# An open-fronted roadside diner, 15 x 8 m, its front on +z: booths, counter and stools, kitchen.
func diner(where: Vector3, title: String) -> void:
	var keep := frame
	frame = frame * Transform3D(Basis(), where)
	var wall := Color(0.78, 0.66, 0.50)
	var teal := Color(0.20, 0.46, 0.46)
	var red := Color(0.62, 0.17, 0.12)
	for i in 15:
		for j in 8:
			box("paint", Vector3(-7 + i, 0.012, -3.5 + j), Vector3(0.98, 0.03, 0.98), CONC * 1.2 if (i + j) % 2 else red * 0.8, false)
	box("concrete", Vector3(0, 1.75, -4.0), Vector3(15, 3.5, 0.2), wall)
	for sx in [-1.0, 1.0]:
		box("concrete", Vector3(sx * 7.5, 0.5, 0), Vector3(0.2, 1.0, 8), wall)
		box("concrete", Vector3(sx * 7.5, 3.1, 0), Vector3(0.2, 0.8, 8), wall)
		for z in [-3.9, -1.3, 1.3, 3.9]:
			box("concrete", Vector3(sx * 7.5, 1.85, z), Vector3(0.22, 1.7, 0.25), wall)
		box("concrete", Vector3(sx * 5.2, 0.5, 4.0), Vector3(4.6, 1.0, 0.2), wall)
		for x in [2.9, 5.2, 7.4]:
			box("concrete", Vector3(sx * x, 1.85, 4.0), Vector3(0.22, 1.7, 0.25), wall)
	box("concrete", Vector3(0, 3.1, 4.0), Vector3(15, 0.8, 0.2), wall)
	box("concrete", Vector3(0, 3.6, 0), Vector3(16.4, 0.25, 9.6), teal)
	box("metal", Vector3(0, 3.55, 4.85), Vector3(16.5, 0.35, 0.12), red, false)
	box("glow", Vector3(0, 3.38, 4.8), Vector3(16.0, 0.06, 0.06), Color(1.0, 0.45, 0.28), false)
	sign_board(title, Vector3(0, 4.35, 4.6), 0.0, 0.85, Color(1.0, 0.86, 0.6), red)
	for x in [-3.0, 3.0]:
		tube("metal", Vector3(x, 3.7, 4.4), Vector3(x, 4.4, 4.5), 0.06, DARK)
	# Counter with stools and pies; range, hood, fridge and shelves behind.
	box("paint", Vector3(-1.0, 0.52, -1.4), Vector3(8.6, 1.04, 0.6), teal)
	box("metal", Vector3(-1.0, 1.07, -1.4), Vector3(8.8, 0.06, 0.8), STEEL * 1.3, false)
	for i in 6:
		var x := -4.6 + i * 1.4
		drum("metal", Vector3(x, 0, -0.55), 0.05, 0.05, 0.70, STEEL, false, 8)
		drum("paint", Vector3(x, 0.68, -0.55), 0.2, 0.2, 0.08, red, false, 12)
		if i in [1, 2, 4]:
			sitter(Vector3(x, 0.76, -0.55), 0.0, 0.76, 0.2)
			drum("paint", Vector3(x, 1.1, -1.25), 0.15, 0.15, 0.03, CONC * 1.3, false, 12)
			drum("paint", Vector3(x + 0.25, 1.1, -1.3), 0.045, 0.05, 0.11, red, false, 8)
	box("metal", Vector3(-3.4, 0.46, -3.5), Vector3(2.4, 0.92, 0.75), DARK)
	for i in 4:
		drum("metal", Vector3(-4.2 + i * 0.55, 0.92, -3.45), 0.19, 0.19, 0.05 + 0.18 * (i % 2), STEEL, false, 12)
	box("metal", Vector3(-3.4, 2.5, -3.5), Vector3(2.8, 0.6, 1.0), STEEL, false)
	box("metal", Vector3(-0.9, 0.95, -3.5), Vector3(1.0, 1.9, 0.8), CONC * 1.25)
	for y in [1.5, 2.1]:
		box("paint", Vector3(1.6, y, -3.72), Vector3(3.4, 0.05, 0.35), WOOD, false)
		for i in 11:
			drum("paint", Vector3(0.05 + i * 0.31, y + 0.03, -3.72), 0.07, 0.05, 0.18 + 0.08 * (i % 3), [teal, red, CANVAS, YELLOW * 0.8][i % 4], false, 7)
	box("metal", Vector3(1.6, 0.45, -3.55), Vector3(3.4, 0.9, 0.6), STEEL)
	person("work", Vector3(-3.4, 0.03, -2.5), 0.0)
	person("idle", Vector3(0.6, 0.03, -2.4), PI)
	# Booths down both ends and the front.
	for b: Array in [[-5.6, 2.35], [5.6, 2.35], [5.6, -0.6]]:
		table(Vector3(b[0], 0.0, b[1]), Vector2(1.1, 1.5), 0.0, CONC * 1.2)
		for s in [-1.0, 1.0]:
			box("paint", Vector3(b[0] + s * 0.98, 0.24, b[1]), Vector3(0.5, 0.48, 1.6), red)
			box("paint", Vector3(b[0] + s * 1.28, 0.72, b[1]), Vector3(0.14, 1.1, 1.6), red * 0.85)
		sitter(Vector3(b[0] - 0.98, 0.48, b[1] - 0.3), -PI * 0.5, 0.48, 0.24)
		if b[1] > 0.0:
			sitter(Vector3(b[0] + 0.98, 0.48, b[1] + 0.3), PI * 0.5, 0.48, 0.24)
		drum("paint", Vector3(b[0], 0.79, b[1]), 0.13, 0.13, 0.03, CONC * 1.35, false, 12)
	box("glow", Vector3(6.6, 1.0, -3.4), Vector3(0.9, 0.5, 0.05), Color(1.0, 0.55, 0.3), false)
	box("paint", Vector3(6.6, 0.85, -3.7), Vector3(1.1, 1.7, 0.5), Color(0.38, 0.18, 0.34))
	for x in [-4.5, 0.0, 4.5]:
		drum("metal", Vector3(x, 2.75, 0.6), 0.34, 0.08, 0.3, teal, false, 12)
		drum("glow", Vector3(x, 2.68, 0.6), 0.14, 0.14, 0.09, Color(1.0, 0.85, 0.6), false, 10)
		tube("metal", Vector3(x, 3.05, 0.6), Vector3(x, 3.5, 0.6), 0.015, DARK, false, 4)
		light(Vector3(x, 3.3, 0.4), Vector3(x, 0, 0.4), 7.0, 3.4, Color(1.0, 0.76, 0.5), 74.0)
	frame = keep

func fuel_pump(where: Vector3, yaw := 0.0) -> void:
	var t := Vector3(0, yaw, 0)
	var b := Basis(Vector3.UP, yaw)
	box("metal", where + Vector3.UP * 0.85, Vector3(0.75, 1.7, 0.5), Color(0.66, 0.20, 0.13), true, t)
	box("metal", where + Vector3.UP * 1.78, Vector3(0.85, 0.2, 0.58), CONC * 1.2, false, t)
	for s in [-1.0, 1.0]:
		box("glow", where + b * Vector3(0, 1.35, s * 0.26), Vector3(0.5, 0.26, 0.02), Color(0.95, 0.85, 0.6), false, t)
	tube("paint", where + b * Vector3(0.42, 1.2, 0), where + b * Vector3(0.52, 0.5, 0.1), 0.03, TYRE, false, 5)
