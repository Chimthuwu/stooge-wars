extends RefCounted
# Real facades for Lowline, from the CC0 modular city kit in art/lowline/kit (see art/lowline/CREDITS.txt).
# Modules are 2 m or 4 m wide and 3 m high, front on +Z. They are merged by material and 120 m cell, so a
# whole district of windows costs a few dozen draw calls. Nothing here collides except the rooftop rooms
# and jutting extensions, which are plain boxes placed alongside their fronts.
const Props := preload("res://destruction/props.gd")
const Builder := preload("res://arena_builder.gd")

const DIR := "res://art/lowline/kit/%s.gltf"
const CELL := 120.0
const WIDE := {"Brick_Inset_Window": 4.0, "Brick_RedWhite_DoubleWindow": 4.0, "Metal_Window": 4.0}

# Material families, so a block reads as one building and its neighbour as another.
const STYLES := [
	{"window": ["Brick_Window_Square_Single", "Brick_Window_Trim_Single"], "plain": "Brick_Plain_3", "cornice": "Cornice_Brick_Center", "tint": Color(1.25, 0.9, 0.78), "post": Color("5d3b2f")},
	{"window": ["Trim_Window"], "plain": "Trim_Plain_3", "cornice": "Cornice_Brick_Center", "tint": Color(1.35, 1.1, 0.72), "post": Color("8a7350")},
	{"window": ["Metal_Window"], "plain": "Metal_Plain_3", "cornice": "Cornice_Metal_Center", "tint": Color(0.7, 1.0, 0.96), "post": Color("3f5456")},
	{"window": ["Brick_RedWhite_DoubleWindow", "Brick_Inset_Window"], "plain": "Brick_Plain_3", "cornice": "Cornice_Metal_Center", "tint": Color(1.2, 1.18, 1.12), "post": Color("77726a")},
	{"window": ["Brick_Window_Square_Single", "Trim_Window"], "plain": "Metal_Plain_3", "cornice": "Cornice_Metal_Center", "tint": Color(0.95, 0.82, 0.72), "post": Color("5a4a40")},
]

var root: Node3D
# How much colours are written down for the map's art pass; a map without that pass sets these to 1.
var shade := 0.62
var prop_shade := Vector3(0.66, 0.64, 0.62)
var rng := RandomNumberGenerator.new()
var _meshes := {}
var _mats := {}
var _tools := {}
var _holders := {}     # tool key -> how much has been appended, for destruction/props.gd
var _n := 0

class Holder:
	var node: MeshInstance3D
	var count := 0
	var icount := 0

func _append(key: Array, mesh: Mesh, surface: int, at: Transform3D) -> void:
	(_tools[key] as SurfaceTool).append_from(mesh, surface, at)
	if not _holders.has(key):
		_holders[key] = Holder.new()
	var holder: Holder = _holders[key]
	if Props.recording():
		Props.touch(holder)
	holder.count += (mesh as ArrayMesh).surface_get_array_len(surface)
	holder.icount += (mesh as ArrayMesh).surface_get_array_index_len(surface)

func _init(parent: Node3D) -> void:
	root = parent
	rng.seed = 90217

func _mesh(piece: String) -> Mesh:
	if not _meshes.has(piece):
		var scene: Node = (load(DIR % piece) as PackedScene).instantiate()
		var found := scene.find_children("*", "MeshInstance3D", true, false)
		_meshes[piece] = (found[0] as MeshInstance3D).mesh
		scene.free()
	return _meshes[piece]

# The kit's window interiors and glass are swapped for flat lit or dark rooms; its inner walls face the
# solid block behind and are dropped.
func _material(source: Material, style: int, lit: int) -> Material:
	var name := source.resource_name if source != null else ""
	if name.begins_with("MI_InteriorWall") or name.begins_with("MI_Glass") or name.begins_with("MI_InteriorFloor"):
		return null
	if name.begins_with("MI_FakeInterior"):
		var key := ["window", lit]
		if not _mats.has(key):
			var m := StandardMaterial3D.new()
			if lit > 0:
				var tex: Texture2D = load("res://art/lowline/kit/T_lit_interior_%d.png" % (1 + lit % 2))
				m.albedo_texture = tex
				m.emission_enabled = true
				m.emission_texture = tex
				m.emission = Color.BLACK
				m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
				m.emission_energy_multiplier = 1.5
				m.albedo_color = [Color(1.0, 0.72, 0.42), Color(0.95, 0.85, 0.62)][lit % 2]
				m.emission = m.albedo_color * 0.12
			else:
				m.albedo_color = Color(0.07, 0.09, 0.11)
				m.metallic = 0.5
				m.roughness = 0.12
			_mats[key] = m
		return _mats[key]
	var tint: Color = STYLES[style].tint if style >= 0 else Color(1.15, 1.1, 1.05)
	var key2 := [name, tint]
	if not _mats.has(key2):
		var m2 := (source as BaseMaterial3D).duplicate() as BaseMaterial3D
		if name.begins_with("MI_RedBrick") or name.begins_with("MI_Trim") and not name.contains("Dark"):
			m2.albedo_color = m2.albedo_color * tint
		_mats[key2] = m2
	return _mats[key2]

func put(piece: String, at: Transform3D, style: int, lit: int = 0) -> void:
	var mesh := _mesh(piece)
	var cell := Vector2i(floori(at.origin.x / CELL), floori(at.origin.z / CELL))
	for s in mesh.get_surface_count():
		var mat := _material(mesh.surface_get_material(s), style, lit)
		if mat == null:
			continue
		var key := [mat, cell]
		if not _tools.has(key):
			var st := SurfaceTool.new()
			st.set_material(mat)
			_tools[key] = st
		_append(key, mesh, s, at)

# One wall of modules from `a` to `b` (left to right seen from outside), `storeys` high from a.y.
func wall(a: Vector3, b: Vector3, storeys: int, style: int, detail := true) -> void:
	var along := b - a
	var length := along.length()
	if length < 1.5:
		return
	var right := along / length
	var out := right.cross(Vector3.UP)
	var basis := Basis(right, Vector3.UP, out)
	var spec: Dictionary = STYLES[style]
	var windows: Array = spec.window
	var wide: float = WIDE.get(windows[0], 2.0)
	var count := maxi(1, int(round(length / wide)))
	var stretch := length / (count * wide)
	for level in storeys:
		for k in count:
			var at := a + right * ((k + 0.5) * length / count) + out * 0.25 + Vector3.UP * (level * 3.0)
			# Blank and bricked-up bays break the grid.
			if rng.randf() < 0.16:
				var halves := int(round(wide / 2.0))
				for h in halves:
					put(spec.plain, Transform3D(basis.scaled_local(Vector3(stretch, 1, 1)), at + right * ((h - (halves - 1) * 0.5) * 2.0 * stretch)), style)
				continue
			var piece: String = windows[rng.randi() % windows.size()]
			var lit := 1 + rng.randi() % 4 if rng.randf() < 0.36 else 0
			put(piece, Transform3D(basis.scaled_local(Vector3(stretch * wide / float(WIDE.get(piece, 2.0)), 1, 1)), at), style, lit)
			if detail and rng.randf() < 0.14:
				put("Prop_ACUnit", Transform3D(basis, at + out * 0.05 + right * rng.randf_range(-0.4, 0.4) + Vector3.UP * 0.15), -1)
	var top := a.y + storeys * 3.0 - 0.3
	var caps := maxi(1, int(round(length / 2.0)))
	for k in caps:
		var at2 := a + right * ((k + 0.5) * length / caps) + out * 0.25
		at2.y = top
		put(spec.cornice, Transform3D(basis.scaled_local(Vector3(length / (caps * 2.0), 0.5, 1)), at2), style)

# All four faces of a box, and corner posts to close the joins. `skip` lists faces left bare.
func shell(x0: float, x1: float, z0: float, z1: float, y0: float, storeys: int, style: int, skip: String = "") -> void:
	if not "s" in skip:
		wall(Vector3(x0, y0, z1), Vector3(x1, y0, z1), storeys, style)
	if not "n" in skip:
		wall(Vector3(x1, y0, z0), Vector3(x0, y0, z0), storeys, style)
	if not "e" in skip:
		wall(Vector3(x1, y0, z1), Vector3(x1, y0, z0), storeys, style)
	if not "w" in skip:
		wall(Vector3(x0, y0, z0), Vector3(x0, y0, z1), storeys, style)
	var post := _flat(STYLES[style].post)
	for x in [x0, x1]:
		for z in [z0, z1]:
			_trim(Vector3(x, y0 + storeys * 1.5, z), Vector3(0.62, storeys * 3.0, 0.62), post)

func _flat(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		# The map's art pass brightens every box, so the colour is written darker.
		_mats[c] = Builder.create_material(Color(c.r * shade, c.g * shade, c.b * shade), 0.15, 0.85)
	return _mats[c]

func _box(at: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	_n += 1
	Builder.add_box(root, "Kit%d" % _n, at, size, mat)

func _trim(at: Vector3, size: Vector3, mat: StandardMaterial3D, rot := Vector3.ZERO) -> void:
	_n += 1
	Builder.add_detail(root, "KitTrim%d" % _n, at, size, mat, rot)

# Rooms added over the years: stacked on the roof behind the parapet line, and jutting out of the sides.
# `b` is a block [x0, x1, z0, z1, h]. The south roof edge and the north ten metres stay free for the
# bridges, stairs and water tanks.
func accretions(b: Array, style: int, extensions := true) -> void:
	var x0: float = b[0]
	var x1: float = b[1]
	var z0: float = b[2]
	var z1: float = b[3]
	var narrow := x1 - x0 < 20.0
	var inset := 1.0 if narrow else 4.5
	var ax0 := x0 + inset
	var ax1 := x1 - inset
	var az0 := z0 + 9.5
	var az1 := z1 - 5.0
	if az1 - az0 >= 6.0 and ax1 - ax0 >= 6.0:
		var cursor := ax0
		while ax1 - cursor >= 6.0:
			var w := float(rng.randi_range(3, 6) * 2)
			w = minf(w, ax1 - cursor)
			var d := minf(float(rng.randi_range(3, 7) * 2), az1 - az0)
			var zs := rng.randf_range(az0, az1 - d)
			var storeys := rng.randi_range(0, 2)
			if storeys > 0:
				var s := (style + rng.randi_range(0, 2)) % STYLES.size()
				var tall := storeys * 3.0
				_box(Vector3(cursor + w * 0.5, 14.0 + tall * 0.5, zs + d * 0.5), Vector3(w, tall, d), _flat(STYLES[s].post))
				shell(cursor, cursor + w, zs, zs + d, 14.0, storeys, s)
				# A corrugated lean-to roof, pitched, with a lip over the front.
				var tilt := rng.randf_range(0.06, 0.16) * (1.0 if rng.randf() < 0.5 else -1.0)
				_trim(Vector3(cursor + w * 0.5, 14.0 + tall + 0.45, zs + d * 0.5), Vector3(w + 0.9, 0.12, d + 1.0), _flat(Color("6b4a35") if rng.randf() < 0.5 else Color("555d60")), Vector3(tilt, 0, 0))
			cursor += w + rng.randf_range(0.6, 3.5)
	if not extensions:
		return
	# Jutting rooms on the west, east and north faces, above head height.
	for side in ["w", "e", "n"]:
		var length := (z1 - z0) if side != "n" else (x1 - x0)
		var t := 3.0
		while t + 4.0 <= length - 3.0:
			if rng.randf() < 0.45:
				var y := 7.8 if rng.randf() < 0.5 else 10.8
				var deep := rng.randf_range(1.0, 1.7)
				var s2 := rng.randi() % STYLES.size()
				var lo: Vector3
				var hi: Vector3
				if side == "w":
					lo = Vector3(x0 - deep, y, z0 + t)
					hi = Vector3(x0, y + 3.0, z0 + t + 4.0)
				elif side == "e":
					lo = Vector3(x1, y, z0 + t)
					hi = Vector3(x1 + deep, y + 3.0, z0 + t + 4.0)
				else:
					lo = Vector3(x0 + t, y, z0 - deep)
					hi = Vector3(x0 + t + 4.0, y + 3.0, z0)
				_box((lo + hi) * 0.5, hi - lo, _flat(STYLES[s2].post))
				shell(lo.x, hi.x, lo.z, hi.z, y, 1, s2, {"w": "e", "e": "w", "n": "s"}[side])
				_trim(Vector3((lo.x + hi.x) * 0.5, y - 0.1, (lo.z + hi.z) * 0.5), Vector3(hi.x - lo.x + 0.2, 0.2, hi.z - lo.z + 0.2), _flat(Color("34383a")))
			t += rng.randf_range(5.0, 9.0)

# ---------------------------------------------------------------- furniture and food
# Kenney CC0 models. They face -Z as made, so a yaw of 0 here faces +Z (back to a wall on the -z side).
const FURNITURE := "res://art/lowline/furniture/%s.obj"
const FOOD := "res://art/lowline/food/%s.glb"
const FURNITURE_SCALE := 0.22
var _props := {}

func _parts(path: String) -> Array:
	if not _props.has(path):
		var parts: Array = []
		var res: Resource = load(path)
		if res is Mesh:
			parts.append([res, Transform3D.IDENTITY])
		else:
			var scene: Node = (res as PackedScene).instantiate()
			for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				var xf := found.transform
				var up := found.get_parent()
				while up != null and up != scene and up is Node3D:
					xf = (up as Node3D).transform * xf
					up = up.get_parent()
				parts.append([found.mesh, xf])
			scene.free()
		var bounds := AABB()
		for i in parts.size():
			var box: AABB = parts[i][1] * (parts[i][0] as Mesh).get_aabb()
			bounds = box if i == 0 else bounds.merge(box)
		var pivot := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
		for part: Array in parts:
			part[1] = Transform3D(Basis.IDENTITY, -pivot) * (part[1] as Transform3D)
		_props[path] = parts
	return _props[path]

func _paint(source: BaseMaterial3D) -> StandardMaterial3D:
	var c := source.albedo_color
	var key := ["prop", source.albedo_texture, c]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = source.albedo_texture
		m.albedo_color = Color(c.r * prop_shade.x, c.g * prop_shade.y, c.b * prop_shade.z)
		m.roughness = 0.8
		_mats[key] = m
	return _mats[key]

func _place(path: String, at: Vector3, yaw: float, size: float) -> void:
	var base := Transform3D(Basis(Vector3.UP, yaw + PI).scaled(Vector3.ONE * size), at)
	var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for part: Array in _parts(path):
		var mesh: Mesh = part[0]
		for s in mesh.get_surface_count():
			var source := mesh.surface_get_material(s) as BaseMaterial3D
			if source and source.albedo_color.a < 0.02: continue      # a model's own collision box
			var mat := _paint(source)
			var uv := mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FORMAT_TEX_UV != 0
			var key := [mat, cell, uv]
			if not _tools.has(key):
				var st := SurfaceTool.new()
				st.set_material(mat)
				_tools[key] = st
			_append(key, mesh, s, base * (part[1] as Transform3D))

func prop(piece: String, at: Vector3, yaw: float = 0.0, size: float = 1.0) -> void:
	_place(FURNITURE % piece, at, yaw, FURNITURE_SCALE * size)

func food(piece: String, at: Vector3, yaw: float = 0.0, size: float = 0.55) -> void:
	_place(FOOD % piece, at, yaw, size)

# Something to bump into, with nothing drawn: the model is its own picture.
func solid(at: Vector3, size: Vector3) -> void:
	_n += 1
	var body := StaticBody3D.new()
	body.name = "KitSolid%d" % _n
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)

func commit() -> void:
	for key in _tools:
		var mi := MeshInstance3D.new()
		mi.name = "LowlineFacade"
		mi.mesh = (_tools[key] as SurfaceTool).commit()
		root.add_child(mi)
		if _holders.has(key):
			_holders[key].node = mi
	_tools.clear()
	_holders.clear()
