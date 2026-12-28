extends RefCounted
# The bayou's shared materials and pieces, and what the builders hand back: walks and weapon spots.

const B := preload("res://arena_builder.gd")
const D := preload("res://vault/kickflip_district.gd")
const Props := preload("res://destruction/props.gd")
const LETTERING := preload("res://art/bayou/lettering.res")
const SURFACE := "res://art/surface/"

var walks: Array = []
var spots: Array = []

func mud(s) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "brown_mud_02_a.jpg", Color(0.50, 0.46, 0.40), 5.0)

func moss_ground(s) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "forest_leaves_02_a.jpg", Color(0.46, 0.52, 0.36), 5.0)

func gravel(s) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "gravel_floor_a.jpg", Color(0.36, 0.34, 0.30), 4.0)

func planks(s, tint := Color(0.60, 0.53, 0.44)) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "weathered_planks_a.jpg", tint, 2.5)

func tin(s, tint := Color(0.66, 0.58, 0.52)) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "rusty_corrugated_iron_a.jpg", tint, 3.0)

func plaster(s, tint: Color) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "painted_plaster_wall_a.jpg", tint, 3.5)

func tiles(s, tint := Color(0.66, 0.66, 0.60)) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "interior_tiles_a.jpg", tint, 2.0)

func concrete(s, tint := Color(0.55, 0.54, 0.50)) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "concrete_floor_worn_001_a.jpg", tint, 4.0)

func rust(s) -> StandardMaterial3D:
	return D.tex(s, SURFACE + "rusty_metal_02_a.jpg", Color(0.62, 0.52, 0.46), 2.0)

func steel(s) -> StandardMaterial3D:
	return s.m(Color("8b918f"), 0.75, 0.35)

func dark(s) -> StandardMaterial3D:
	return s.m(Color("14120f"), 0.1, 0.8)

func blood(s) -> StandardMaterial3D:
	return s.m(Color("2c0303"), 0.3, 0.25)

func glow(s, colour: Color, energy := 1.6) -> StandardMaterial3D:
	return s.m(colour, 0.0, 0.5, energy)

# A shared atlas keeps the whole frontage batchable. Sizes are surveyed
# in metres, independent of the typeface or number of lines on the board.
static func say(s, text: String, at: Vector3, yaw: float) -> void:
	var index: Dictionary = LETTERING.get_meta("boards")
	if not index.has(text):
		push_error("Missing Bayou lettering: " + text)
		return
	var row: Array = index[text]
	var wide := float(row[2])
	var high := float(row[3])
	if text == "POOPIES" and high > 2.0 and at.y < 12.0:
		wide = 15.7
		high = 1.62
	elif text == "LOUISIANA KITCHEN" and at.y < 12.0:
		wide = 14.8
		high = 0.64
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, high)
	var arrays := quad.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in uv.size():
		uv[i] = (Vector2(row[0]+3.0, row[1]+3.0) + uv[i] * Vector2(634, 186)) / LETTERING.get_size()
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var lit := text in ["POOPIES", "SOUTHERN DISCOMFORT", "CAJUN DINER\nTODAYS SPECIAL: TOURIST"]
	var key := ["sign_paint", lit]
	if not s.mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = LETTERING
		mat.roughness_texture = preload("res://art/surface/weathered_planks_r.jpg")
		mat.roughness = 0.87
		mat.normal_enabled = true
		mat.normal_texture = preload("res://art/surface/weathered_planks_n.jpg")
		mat.normal_scale = 0.34
		mat.emission_enabled = true
		mat.emission_texture = LETTERING
		mat.emission_energy_multiplier = 0.78 if lit else 0.19
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		s.mats[key] = mat
	var board := MeshInstance3D.new()
	board.name = "PaintedSign"
	board.mesh = mesh
	board.material_override = s.mats[key]
	board.rotation.y = yaw
	board.position = at + board.basis.z * 0.012
	s.root.add_child(board)

# A picture from art/bayou on a flat quad facing `yaw`.
func picture(s, name: String, at: Vector3, yaw: float, wide: float, high: float) -> void:
	var key := ["bayou", name]
	if not s.mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load("res://art/bayou/%s.png" % name)
		mat.roughness = 0.9
		s.mats[key] = mat
	var drawn := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, high)
	drawn.mesh = quad
	drawn.material_override = s.mats[key]
	drawn.position = at
	drawn.rotation.y = yaw
	s.root.add_child(drawn)

# A wall from y0 to y1 along x (axis "z") or along z (axis "x") at `at`, with doorways [lo, hi] and
# windows [lo, hi] that have a sill you can shoot over and boards you can shoot between.
func wall(s, axis: String, at: float, from: float, to: float, y0: float, y1: float, mat: StandardMaterial3D, doors: Array = [], windows: Array = [], thick := 0.3) -> void:
	var openings := []
	for d: Array in doors:
		openings.append({"lo": d[0], "hi": d[1], "top": y0 + 3.0})
	for w: Array in windows:
		openings.append({"lo": w[0], "hi": w[1], "top": y0 + 2.9})
	B.add_wall(s.root, "Wall", axis, at - thick * 0.5, at + thick * 0.5, from, to, y0, y1, openings, mat)
	var board := planks(s, Color(0.48, 0.40, 0.30))
	for w: Array in windows:
		var middle: float = (w[0] + w[1]) * 0.5
		var wide: float = w[1] - w[0]
		if axis == "z":
			s.box(w[0], w[1], at - thick * 0.5, at + thick * 0.5, y0, y0 + 1.05, mat)
		else:
			s.box(at - thick * 0.5, at + thick * 0.5, w[0], w[1], y0, y0 + 1.05, mat)
		for i in 2:
			var h := y0 + 1.6 + i * 0.75
			var lean := 0.09 if i == 0 else -0.07
			var size := Vector3(wide + 0.3, 0.2, 0.08) if axis == "z" else Vector3(0.08, 0.2, wide + 0.3)
			var spot := Vector3(middle, h, at + thick * 0.55) if axis == "z" else Vector3(at + thick * 0.55, h, middle)
			B.add_detail(s.root, "Board", spot, size, board, Vector3(0, 0, lean) if axis == "z" else Vector3(lean, 0, 0))

# Two slopes of roofing over a rectangle, ridge along x.
func gable(s, x0: float, x1: float, z0: float, z1: float, y: float, rise: float, mat: StandardMaterial3D) -> void:
	var half := (z1 - z0) * 0.5
	var long := Vector2(half + 0.6, rise).length()
	var tilt := atan2(rise, half)
	for side in [-1.0, 1.0]:
		B.add_box(s.root, "Roof", Vector3((x0 + x1) * 0.5, y + rise * 0.5, (z0 + z1) * 0.5 + side * half * 0.5), Vector3(x1 - x0 + 0.8, 0.14, long), mat, Vector3(side * tilt, 0, 0))
	for x in [x0 + 0.1, x1 - 0.1]:
		for i in 6:
			var t := (i + 0.5) / 6.0
			s.trim(x - 0.08, x + 0.08, (z0 + z1) * 0.5 - half * (1.0 - t), (z0 + z1) * 0.5 + half * (1.0 - t), y + rise * i / 6.0, y + rise * (i + 1) / 6.0, mat)

# The same, ridge along z, for the chapel.
func gable_z(s, x0: float, x1: float, z0: float, z1: float, y: float, rise: float, mat: StandardMaterial3D) -> void:
	var half := (x1 - x0) * 0.5
	var long := Vector2(half + 0.6, rise).length()
	var tilt := atan2(rise, half)
	for side in [-1.0, 1.0]:
		B.add_box(s.root, "Roof", Vector3((x0 + x1) * 0.5 + side * half * 0.5, y + rise * 0.5, (z0 + z1) * 0.5), Vector3(long, 0.14, z1 - z0 + 0.8), mat, Vector3(0, 0, -side * tilt))
	for z in [z0 + 0.1, z1 - 0.1]:
		for i in 6:
			var t := (i + 0.5) / 6.0
			s.trim((x0 + x1) * 0.5 - half * (1.0 - t), (x0 + x1) * 0.5 + half * (1.0 - t), z - 0.08, z + 0.08, y + rise * i / 6.0, y + rise * (i + 1) / 6.0, mat)

# A run of rail fence that a truck goes through.
func fence(s, a: Vector3, b: Vector3, tint := Color(0.50, 0.42, 0.33)) -> void:
	var wood := planks(s, tint)
	var long := a.distance_to(b)
	var bays := maxi(1, ceili(long / 3.0))
	for i in bays:
		var p := a.lerp(b, float(i) / bays)
		var q := a.lerp(b, float(i + 1) / bays)
		var mark := Props.begin(s)
		var yaw := atan2(q.x - p.x, q.z - p.z)
		var mid := (p + q) * 0.5
		B.add_box(s.root, "Post", p + Vector3.UP * 0.6, Vector3(0.2, 1.2, 0.2), wood, Vector3(0, yaw, 0))
		for h in [0.45, 0.95]:
			B.add_box(s.root, "Bar", mid + Vector3.UP * h, Vector3(0.09, 0.16, p.distance_to(q)), wood, Vector3(0, yaw, 0))
		Props.end(mark, "fence")

func barrel(s, at: Vector3, tint := Color("5a3a22")) -> void:
	var mark := Props.begin(s)
	var body := StaticBody3D.new()
	body.position = at + Vector3.UP * 0.55
	s.root.add_child(body)
	var shape := CollisionShape3D.new()
	var round_shape := CylinderShape3D.new()
	round_shape.radius = 0.42
	round_shape.height = 1.1
	shape.shape = round_shape
	body.add_child(shape)
	B.add_detail_cylinder(s.root, "Drum", at + Vector3.UP * 0.55, 0.42, 0.42, 1.1, s.m(tint, 0.4, 0.55))
	Props.end(mark, "drum")

func crate(s, at: Vector3, size := 0.9, yaw := 0.0) -> void:
	var mark := Props.begin(s)
	B.add_box(s.root, "Crate", at + Vector3.UP * size * 0.5, Vector3.ONE * size, planks(s, Color(0.66, 0.55, 0.38)), Vector3(0, yaw, 0))
	Props.end(mark, "crate")

# A table with a top you can jump on, or tipped on its side for cover.
func table(s, at: Vector3, wide := 1.6, deep := 0.9, tipped := false, mat: StandardMaterial3D = null) -> void:
	var wood := mat if mat != null else planks(s, Color(0.55, 0.40, 0.28))
	var mark := Props.begin(s)
	if tipped:
		B.add_box(s.root, "Top", at + Vector3(0, deep * 0.5, 0), Vector3(wide, deep, 0.09), wood, Vector3(0.12, 0.25, 0))
		for dx in [-0.4, 0.4]:
			B.add_detail(s.root, "Leg", at + Vector3(dx * wide, deep * 0.55, -0.35), Vector3(0.09, 0.09, 0.7), wood)
	else:
		B.add_box(s.root, "Top", at + Vector3(0, 0.8, 0), Vector3(wide, 0.09, deep), wood)
		for dx in [-0.42, 0.42]:
			for dz in [-0.38, 0.38]:
				B.add_detail(s.root, "Leg", at + Vector3(dx * wide, 0.38, dz * deep), Vector3(0.09, 0.76, 0.09), wood)
	Props.end(mark, "furniture")

static func _lump(s, at: Vector3, size: Vector3, mat: StandardMaterial3D, tilt := Vector3.ZERO) -> void:
	var drawn := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 10
	ball.rings = 6
	drawn.mesh = ball
	drawn.material_override = mat
	drawn.transform = Transform3D(Basis.from_euler(tilt) * Basis.from_scale(size), at)
	s.root.add_child(drawn)

# A hog side hung by the hind trotters, head down: `at` is the hook it hangs from.
func carcass(s, at: Vector3, size := 1.0) -> void:
	var hide: StandardMaterial3D = s.m(Color("9c675a"), 0.05, 0.42)
	var raw: StandardMaterial3D = s.m(Color("5e1a14"), 0.15, 0.3)
	var bone: StandardMaterial3D = s.m(Color("c9c0a6"), 0.0, 0.7)
	for d in [-1.0, 1.0]:
		B.add_detail_cylinder(s.root, "Leg", at + Vector3(d * 0.14, -0.28, 0) * size, 0.04 * size, 0.1 * size, 0.6 * size, hide, Vector3(0, 0, d * 0.35))
	_lump(s, at + Vector3(0, -0.66, 0) * size, Vector3(0.62, 0.6, 0.46) * size, hide)
	_lump(s, at + Vector3(0, -1.12, 0) * size, Vector3(0.54, 0.86, 0.42) * size, hide)
	_lump(s, at + Vector3(0, -1.05, 0.14) * size, Vector3(0.3, 0.92, 0.2) * size, raw)
	for i in 4:
		for d in [-1.0, 1.0]:
			B.add_detail(s.root, "Rib", at + Vector3(d * 0.09, -0.86 - i * 0.14, 0.23) * size, Vector3(0.15, 0.028, 0.03) * size, bone, Vector3(0, 0, d * 0.45))
	_lump(s, at + Vector3(0, -1.72, 0.02) * size, Vector3(0.34, 0.44, 0.32) * size, hide)
	B.add_detail_cylinder(s.root, "Snout", at + Vector3(0, -1.98, 0.02) * size, 0.08 * size, 0.09 * size, 0.14 * size, raw)
	for d in [-1.0, 1.0]:
		B.add_detail(s.root, "Ear", at + Vector3(d * 0.18, -1.56, 0) * size, Vector3(0.12, 0.2, 0.04) * size, hide, Vector3(0, 0, -d * 0.7))
		B.add_detail_cylinder(s.root, "Foreleg", at + Vector3(d * 0.26, -1.56, 0.06) * size, 0.07 * size, 0.035 * size, 0.56 * size, hide, Vector3(0, 0, -d * 0.2))

# A dried or fresh stain on a floor.
func stain(s, at: Vector3, wide: float, seed_value := 0) -> void:
	var red := blood(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + int(at.x * 31.0 + at.z * 7.0)
	for i in 5:
		var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf() * wide * 0.55
		var size := wide * rng.randf_range(0.22, 0.6)
		B.add_detail_cylinder(s.root, "Stain", at + Vector3(off.x, 0.012 + i * 0.001, off.y), size * 0.5, size * 0.5, 0.006, red)
