extends RefCounted
# Leaves for the city's trees and shrubs: many small cards, each a picture of a leafy spray, growing out of
# the middle of a clump every way. The same place always grows the same clump.
static var _look: ShaderMaterial

static func look() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = load("res://vault/city_leaf.gdshader")
		_look.set_shader_parameter("spray", load("res://art/tex/leaf_spray.png"))
	return _look

# Adds one clump to `sheet` (v, n, c, uv, uv2): `cards` sprays round `middle`, in a crown centred on `heart`.
static func clump(sheet, middle: Vector3, r: float, col: Color, heart: Vector3, crown: float, cards := 26, rises := false) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([snappedf(middle.x, 0.01), snappedf(middle.y, 0.01), snappedf(middle.z, 0.01)])
	var spin := dice.randf() * TAU
	for i in cards:
		var y := 1.0 - 2.0 * (i + 0.5) / cards
		var a := i * 2.399963 + spin
		var n := Vector3(cos(a) * sqrt(1.0 - y * y), y * 0.85, sin(a) * sqrt(1.0 - y * y))
		var out := (n + Vector3(dice.randf_range(-0.7, 0.7), dice.randf_range(-0.35, 0.75), dice.randf_range(-0.7, 0.7))).normalized()
		if rises: out = (Vector3(n.x, 0.0, n.z) * dice.randf_range(0.15, 1.0) + Vector3.UP * dice.randf_range(0.5, 1.1)).normalized()      # a shrub, out of the soil
		var across := out.cross(Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1))).normalized()
		if across.length() < 0.5: across = out.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var size := r * dice.randf_range(0.78, 1.08)
		var root := middle + n * r * dice.randf_range(0.18, 0.42) if not rises else middle + Vector3(n.x, 0.0, n.z) * r * dice.randf_range(0.0, 0.35)
		var tint := col * dice.randf_range(0.85, 1.18)
		for c: Array in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			var p := root + across * size * 0.55 * float(c[0]) + out * size * float(c[1])
			var from := (p - heart) / crown
			# Deep in the crown and underneath it is dark.
			var shade := lerpf(0.5, 1.1, float(c[1])) if rises else clampf(0.42 + 0.42 * from.length() + 0.30 * from.y, 0.28, 1.15)
			sheet.v.append(p)
			sheet.n.append((from.normalized() + Vector3.UP * 0.35).normalized())
			sheet.c.append(Color(tint.r * shade, tint.g * shade, tint.b * shade))
			sheet.uv.append(Vector2(0.5 + 0.5 * float(c[0]), 1.0 - float(c[1])))
			sheet.uv2.append(Vector2.ZERO)

# A crown of its own, for maps that are not built with a kit: `clumps` is [[where, radius, colour], ...].
static func crown(clumps: Array, heart: Vector3, size: float) -> MeshInstance3D:
	var sheet := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array()}
	for one: Array in clumps: clump(sheet, one[0], one[1], one[2], heart, size)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = sheet.v
	arrays[Mesh.ARRAY_NORMAL] = sheet.n
	arrays[Mesh.ARRAY_COLOR] = sheet.c
	arrays[Mesh.ARRAY_TEX_UV] = sheet.uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look()
	return node
