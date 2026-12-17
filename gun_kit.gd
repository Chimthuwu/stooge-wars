extends RefCounted
# The first-person weapons: worn hardware made from two shapes (a chamfered side profile
# and a turned part). A few shared surfaces carry the texture; each part is tinted by its
# vertex colour, and chamfers are tinted brighter, which reads as wear on the edges.

const TEXTURE := 256
const ALONG := Vector3(0, 0, -1)

# Tints. Each is multiplied into its surface's own many tones.
const BLUED := Color(0.46, 0.48, 0.52)
const PARKER := Color(0.55, 0.53, 0.47)
const BARE := Color(0.82, 0.79, 0.73)
const SOOT := Color(0.24, 0.23, 0.23)
const OLIVE := Color(0.50, 0.50, 0.37)
const TAN := Color(0.68, 0.56, 0.40)
const OXIDE := Color(0.58, 0.40, 0.30)
const WALNUT := Color(0.86, 0.76, 0.66)
const RUBBER := Color(0.40, 0.38, 0.35)
const BRASS := Color(0.74, 0.60, 0.38)
const COPPER := Color(0.68, 0.43, 0.30)

static var surfaces: Dictionary = {}

# "metal" painted or blued, "steel" bare, "wood", "grip" stippled, "lamp" unlit.
static func surface(kind: String) -> StandardMaterial3D:
	if surfaces.has(kind):
		return surfaces[kind]
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	if kind == "lamp":
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		var maps := _maps(kind)
		material.albedo_texture = maps[0]
		material.normal_enabled = true
		material.normal_texture = maps[1]
		material.normal_scale = 0.6
		material.uv1_triplanar = true
		material.uv1_scale = Vector3.ONE * (4.5 if kind == "grip" else 2.6)
		material.metallic = {"metal": 0.3, "steel": 0.5, "wood": 0.0, "grip": 0.05}[kind]
		material.metallic_specular = 0.3
		material.albedo_color = Color(0.74, 0.74, 0.74) if kind != "wood" else Color(0.85, 0.85, 0.85)
		material.roughness = {"metal": 0.58, "steel": 0.42, "wood": 0.55, "grip": 0.8}[kind]
		# Never quite black, however dark the room.
		material.emission_enabled = true
		material.emission = Color(0.022, 0.021, 0.02)
	surfaces[kind] = material
	return material

# Untextured, for hardware that should look new: the colour is all in the vertices.
static func clean(metallic: float, roughness: float) -> StandardMaterial3D:
	var key := "clean %.2f %.2f" % [metallic, roughness]
	if surfaces.has(key):
		return surfaces[key]
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic = metallic
	material.metallic_specular = 0.6 if roughness < 0.9 else 0.08
	material.roughness = roughness
	material.emission_enabled = true
	material.emission = Color(0.03, 0.032, 0.036) if roughness < 0.9 else Color.BLACK
	surfaces[key] = material
	return material

# A barrel that can glow when hot: the same shader as bare steel, with its own glow.
static func heat() -> StandardMaterial3D:
	var material: StandardMaterial3D = surface("steel").duplicate()
	material.emission = Color.BLACK
	return material

static func _noise(frequency: float, seed_value: int, octaves: int = 4) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var image := noise.get_seamless_image(TEXTURE, TEXTURE)
	image.convert(Image.FORMAT_L8)
	return image.get_data()

static func _maps(kind: String) -> Array:
	var n := TEXTURE
	var random := RandomNumberGenerator.new()
	random.seed = kind.hash()
	var broad := _noise(0.012, random.randi())
	var middle := _noise(0.04, random.randi())
	var fine := _noise(0.22, random.randi(), 2)
	var colours := PackedColorArray()
	var height := PackedFloat32Array()
	colours.resize(n * n)
	height.resize(n * n)
	for y in n:
		for x in n:
			var i := y * n + x
			var a := broad[i] / 255.0
			var b := middle[i] / 255.0
			var c := fine[i] / 255.0
			var colour: Color
			if kind == "wood":
				var ring := fposmod(y * 11.0 / n + (a - 0.5) * 1.3 + (b - 0.5) * 0.2, 1.0)
				colour = Color(0.19, 0.11, 0.065).lerp(Color(0.52, 0.33, 0.18), smoothstep(0.0, 0.7, ring) * (1.0 - smoothstep(0.85, 1.0, ring)))
				colour = colour.lerp(Color(0.34, 0.17, 0.09), smoothstep(0.45, 0.7, a))
				colour = colour * (0.94 + 0.12 * c)
				height[i] = ring * 0.08 + c * 0.04
			elif kind == "grip":
				colour = Color(0.30, 0.29, 0.26).lerp(Color(0.46, 0.42, 0.34), a) * (0.7 + 0.6 * c)
				height[i] = c
			else:
				# Blue-grey, brown and olive drift over each other, then grime and speckle.
				var base := 0.5 if kind == "metal" else 0.7
				colour = Color(base * 0.9, base * 0.96, base * 1.05)
				colour = colour.lerp(Color(base * 1.12, base * 0.94, base * 0.76), smoothstep(0.42, 0.68, a))
				colour = colour.lerp(Color(base * 0.9, base * 0.98, base * 0.82), smoothstep(0.5, 0.75, b))
				colour = colour * (0.72 + 0.34 * b + 0.22 * c)
				colour = colour.lerp(Color(0.12, 0.09, 0.065), smoothstep(0.56, 0.78, 1.0 - a * 0.5 - b * 0.5) * 0.7)
				if c > 0.74 and b > 0.5:
					colour = colour.lerp(Color(0.46, 0.24, 0.12), 0.55)
				height[i] = c * 0.18 + b * 0.2
			colour.a = 1.0
			colours[i] = colour
	# Scratches: mostly bright and fine, a few dark gouges.
	var scratches: int = {"metal": 150, "steel": 220, "wood": 45, "grip": 20}[kind]
	for s in scratches:
		var at := Vector2(random.randf() * n, random.randf() * n)
		var angle := random.randfn(0.0, 0.5) if s % 3 else random.randf() * TAU
		var step := Vector2.from_angle(angle)
		var length := int(random.randf_range(4.0, 26.0 if s % 9 else 80.0))
		var bright := random.randf() < 0.75
		var strength := random.randf_range(0.15, 0.7)
		for k in length:
			var p := at + step * k
			var i := posmod(int(p.y), n) * n + posmod(int(p.x), n)
			var to := Color(0.86, 0.82, 0.74) if bright else Color(0.07, 0.055, 0.045)
			colours[i] = colours[i].lerp(to, strength * sin(PI * (k + 0.5) / length))
			height[i] -= 0.12 * strength
	var albedo := Image.create(n, n, false, Image.FORMAT_RGB8)
	var normal := Image.create(n, n, false, Image.FORMAT_RGB8)
	var deep := 2.2 if kind == "grip" else 1.4
	for y in n:
		for x in n:
			var i := y * n + x
			albedo.set_pixel(x, y, colours[i])
			var dx := (height[y * n + (x + 1) % n] - height[i]) * deep
			var dy := (height[((y + 1) % n) * n + x] - height[i]) * deep
			var up := Vector3(-dx, dy, 1.0).normalized()
			normal.set_pixel(x, y, Color(up.x * 0.5 + 0.5, up.y * 0.5 + 0.5, up.z * 0.5 + 0.5))
	albedo.generate_mipmaps()
	normal.generate_mipmaps(true)
	return [ImageTexture.create_from_image(albedo), ImageTexture.create_from_image(normal)]

# ---------------------------------------------------------------- shapes

var tools: Dictionary = {}    # material -> SurfaceTool
var random := RandomNumberGenerator.new()

func _tool(material: Material) -> SurfaceTool:
	if not tools.has(material):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[material] = made
	return tools[material]

func _triangle(material: Material, points: Array, normals: Array, colours: Array) -> void:
	var out: Vector3 = normals[0] + normals[1] + normals[2]
	var order := [0, 1, 2]
	if (points[1] - points[0]).cross(points[2] - points[0]).dot(out) > 0.0:
		order = [0, 2, 1]
	var tool := _tool(material)
	for i in order:
		tool.set_color(colours[i])
		tool.set_normal(normals[i])
		tool.add_vertex(points[i])

# Lower parts hold more grime.
func _grime(colour: Color, at: Vector3) -> Color:
	var shade := clampf(1.0 + (at.y + 0.01) * 1.3, 0.76, 1.08)
	return Color(colour.r * shade, colour.g * shade, colour.b * shade)

func _quad(material: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, tint: Color, wear: float = 0.0) -> void:
	var points := [a, b, c, d]
	var colours := []
	for p in points:
		var colour := _grime(tint, p)
		if wear > 0.0:
			colour = colour.lerp(Color(0.95, 0.9, 0.8), wear * random.randf_range(0.15, 1.0))
		colours.append(colour)
	_triangle(material, [a, b, c], [normal, normal, normal], [colours[0], colours[1], colours[2]])
	_triangle(material, [a, c, d], [normal, normal, normal], [colours[0], colours[2], colours[3]])

# A side profile, points as (z, y), made `width` across x about `x`, every edge chamfered.
func plate(material: Material, outline: Array, width: float, tint: Color, x: float = 0.0, bevel: float = 0.007) -> void:
	var points := PackedVector2Array(outline)
	var area := 0.0
	for i in points.size():
		area += points[i].cross(points[(i + 1) % points.size()])
	if area < 0.0:
		points.reverse()
	var count := points.size()
	bevel = minf(bevel, width * 0.3)
	var inner := PackedVector2Array()
	var outs := []
	for i in count:
		var e := (points[(i + 1) % count] - points[i]).normalized()
		outs.append(Vector2(e.y, -e.x))
	for i in count:
		var m: Vector2 = outs[i] + outs[(i + count - 1) % count]
		var along: float = maxf(0.35, 1.0 + outs[i].dot(outs[(i + count - 1) % count]))
		inner.append(points[i] - m / along * bevel)
	var half := width * 0.5
	var at := func(p: Vector2, side: float) -> Vector3: return Vector3(x + side, p.y, p.x)
	for i in count:
		var j := (i + 1) % count
		var o: Vector2 = outs[i]
		var across := Vector3(0, o.y, o.x)
		_quad(material, at.call(points[i], -half + bevel), at.call(points[j], -half + bevel), at.call(points[j], half - bevel), at.call(points[i], half - bevel), across, tint)
		for side in [-1.0, 1.0]:
			var normal := (across + Vector3(side, 0, 0)).normalized()
			_quad(material, at.call(points[i], side * (half - bevel)), at.call(points[j], side * (half - bevel)), at.call(inner[j], side * half), at.call(inner[i], side * half), normal, tint.lightened(0.12), 0.34 if o.y > -0.5 else 0.12)
	var faces := Geometry2D.triangulate_polygon(inner)
	if faces.is_empty():
		faces = Geometry2D.triangulate_polygon(points)
		inner = points
	for side in [-1.0, 1.0]:
		var normal := Vector3(side, 0, 0)
		for f in range(0, faces.size(), 3):
			var tri := [at.call(inner[faces[f]], side * half), at.call(inner[faces[f + 1]], side * half), at.call(inner[faces[f + 2]], side * half)]
			_triangle(material, tri, [normal, normal, normal], [_grime(tint, tri[0]), _grime(tint, tri[1]), _grime(tint, tri[2])])

# A chamfered block.
func block(material: Material, pos: Vector3, size: Vector3, tint: Color, bevel: float = 0.006) -> void:
	var h := Vector2(size.z, size.y) * 0.5
	var c := Vector2(pos.z, pos.y)
	plate(material, [c + Vector2(-h.x, -h.y), c + Vector2(h.x, -h.y), c + h, c + Vector2(-h.x, h.y)], size.x, tint, pos.x, minf(bevel, minf(size.y, size.z) * 0.3))

# A turned part from `from`, running along `axis`; the profile is (distance, radius) pairs.
func lathe(material: Material, from: Vector3, profile: Array, tint: Color, axis: Vector3 = ALONG, sides: int = 18) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var rings: Array = [Vector2(profile[0].x, 0.0)] + profile + [Vector2(profile[-1].x, 0.0)]
	for r in rings.size() - 1:
		var a: Vector2 = rings[r]
		var b: Vector2 = rings[r + 1]
		var run := b - a
		if run.length() < 0.0001:
			continue
		# Short slanted bands are the chamfers: worn bright.
		var chamfer := run.length() < 0.012 and absf(run.x) > 0.001 and absf(run.y) > 0.001
		for s in sides:
			var points := []
			var normals := []
			var colours := []
			for corner in [[a, s], [b, s], [b, s + 1], [a, s + 1]]:
				var angle: float = TAU * corner[1] / sides
				var radial := u * cos(angle) + v * sin(angle)
				var p: Vector3 = from + axis * corner[0].x + radial * corner[0].y
				points.append(p)
				normals.append((radial * run.x - axis * run.y).normalized())
				var colour := _grime(tint, p)
				if chamfer:
					colour = colour.lerp(Color(0.95, 0.9, 0.8), 0.3 + 0.2 * sin(angle * 5.0 + a.x * 90.0))
				colours.append(colour)
			_triangle(material, [points[0], points[1], points[2]], [normals[0], normals[1], normals[2]], [colours[0], colours[1], colours[2]])
			_triangle(material, [points[0], points[2], points[3]], [normals[0], normals[2], normals[3]], [colours[0], colours[2], colours[3]])

func rod(material: Material, from: Vector3, to: Vector3, radius: float, tint: Color, sides: int = 12) -> void:
	var length := from.distance_to(to)
	var edge := minf(radius * 0.3, 0.004)
	lathe(material, from, [Vector2(0, radius - edge), Vector2(edge, radius), Vector2(length - edge, radius), Vector2(length, radius - edge)], tint, (to - from) / length, sides)

# A tube along the barrel line between two z values (front is the smaller).
func tube(material: Material, y: float, back: float, front: float, radius: float, tint: Color, x: float = 0.0) -> void:
	rod(material, Vector3(x, y, back), Vector3(x, y, front), radius, tint, 18)

# A muzzle with a dark bore.
func muzzle(y: float, back: float, front: float, radius: float, bore: float, tint: Color = BLUED) -> void:
	lathe(surface("steel"), Vector3(0, y, back), [Vector2(0, radius * 0.86), Vector2(0.006, radius), Vector2(back - front - 0.006, radius), Vector2(back - front, radius * 0.84), Vector2(back - front, bore), Vector2(back - front - 0.02, bore * 0.9)], tint)
	tube(surface("grip"), y, front + 0.024, front + 0.004, bore * 0.9, Color(0.05, 0.05, 0.05))

# Slotted top rail.
func rail(y: float, back: float, front: float, tint: Color = BLUED) -> void:
	var metal := surface("metal")
	block(metal, Vector3(0, y, (back + front) * 0.5), Vector3(0.026, 0.01, back - front), tint, 0.003)
	var z := back - 0.014
	while z > front + 0.012:
		block(metal, Vector3(0, y + 0.008, z), Vector3(0.034, 0.008, 0.012), tint, 0.0025)
		z -= 0.023

func screw(at: Vector3, radius: float = 0.008) -> void:
	var out := Vector3(signf(at.x), 0, 0)
	rod(surface("steel"), at - out * 0.006, at + out * 0.004, radius, BARE, 10)
	block(surface("grip"), at + out * 0.0042, Vector3(0.001, 0.0022, radius * 1.4), SOOT, 0.0002)

func lamp(at: Vector3, size: Vector3, colour: Color) -> void:
	block(surface("metal"), at, size + Vector3(0.004, -size.y * 0.3, 0.004), SOOT, 0.001)
	block(surface("lamp"), at + Vector3(0, size.y * 0.25, 0), size * Vector3(0.7, 0.8, 0.7), colour, 0.001)

# Pistol grip raked back, with its guard and trigger. `top` is where it meets the body.
func grip(top: float, z: float, furniture: Material, tint: Color) -> void:
	plate(furniture, [Vector2(z - 0.032, top), Vector2(z + 0.035, top), Vector2(z + 0.05, top - 0.03), Vector2(z + 0.082, top - 0.125), Vector2(z + 0.028, top - 0.137), Vector2(z + 0.004, top - 0.07), Vector2(z - 0.022, top - 0.03)], 0.046, tint, 0.0, 0.012)
	var metal := surface("metal")
	var guard := [Vector3(0, top - 0.004, z - 0.082), Vector3(0, top - 0.036, z - 0.072), Vector3(0, top - 0.044, z - 0.03), Vector3(0, top - 0.036, z + 0.004)]
	for i in guard.size() - 1:
		rod(metal, guard[i], guard[i + 1], 0.0045, BLUED, 8)
	rod(surface("steel"), Vector3(0, top, z - 0.04), Vector3(0, top - 0.026, z - 0.032), 0.004, BARE, 8)

# Turns what has been added into one mesh per material under `parent`.
func build(parent: Node3D) -> void:
	for material in tools:
		var node := MeshInstance3D.new()
		node.mesh = tools[material].commit()
		node.material_override = material
		parent.add_child(node)
	tools.clear()

# ---------------------------------------------------------------- the five

func rifle(parent: Node3D, hot: Material) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var wood := surface("wood")
	var rubber := surface("grip")
	# Upper receiver and the lower with the magazine well.
	plate(metal, [Vector2(0.19, -0.012), Vector2(0.19, 0.04), Vector2(0.155, 0.058), Vector2(-0.13, 0.058), Vector2(-0.17, 0.04), Vector2(-0.17, -0.012)], 0.078, PARKER)
	plate(metal, [Vector2(0.17, -0.01), Vector2(-0.12, -0.01), Vector2(-0.12, -0.062), Vector2(-0.04, -0.066), Vector2(0.03, -0.052), Vector2(0.17, -0.048)], 0.064, BLUED)
	plate(metal, [Vector2(-0.105, -0.05), Vector2(-0.048, -0.05), Vector2(-0.062, -0.13), Vector2(-0.082, -0.178), Vector2(-0.142, -0.165), Vector2(-0.12, -0.11)], 0.044, SOOT.lightened(0.15))
	for y in [-0.09, -0.115, -0.14]:
		block(metal, Vector3(0, y, -0.093 + (y + 0.09) * 0.4), Vector3(0.049, 0.006, 0.04), SOOT, 0.002)
	grip(-0.05, 0.095, rubber, RUBBER)
	# Stock.
	tube(metal, 0.012, 0.19, 0.25, 0.022, SOOT)
	plate(wood, [Vector2(0.215, 0.04), Vector2(0.33, 0.034), Vector2(0.345, -0.095), Vector2(0.3, -0.095), Vector2(0.215, -0.022)], 0.05, WALNUT, 0.0, 0.014)
	# Wooden handguard with vents, over the barrel.
	plate(wood, [Vector2(-0.17, 0.036), Vector2(-0.36, 0.036), Vector2(-0.375, 0.018), Vector2(-0.36, -0.032), Vector2(-0.17, -0.04)], 0.066, WALNUT, 0.0, 0.016)
	for z in [-0.21, -0.255, -0.3]:
		for x in [-0.0335, 0.0335]:
			block(rubber, Vector3(x, 0.008, z), Vector3(0.003, 0.014, 0.028), SOOT, 0.001)
	lathe(metal, Vector3(0, 0.014, -0.168), [Vector2(0, 0.04), Vector2(0.004, 0.044), Vector2(0.016, 0.044), Vector2(0.02, 0.04)], BLUED)
	lathe(metal, Vector3(0, 0.012, -0.355), [Vector2(0, 0.034), Vector2(0.004, 0.039), Vector2(0.018, 0.039), Vector2(0.022, 0.032)], BLUED)
	# Barrel, gas tube, front sight and brake.
	tube(hot, 0.02, -0.37, -0.47, 0.017, BLUED)
	tube(steel, 0.05, -0.17, -0.44, 0.009, PARKER)
	block(metal, Vector3(0, 0.038, -0.43), Vector3(0.026, 0.044, 0.03), BLUED)
	plate(metal, [Vector2(-0.418, 0.055), Vector2(-0.442, 0.055), Vector2(-0.438, 0.106), Vector2(-0.43, 0.106)], 0.008, BLUED)
	for x in [-0.014, 0.014]:
		block(metal, Vector3(x, 0.078, -0.43), Vector3(0.005, 0.046, 0.016), BLUED, 0.0015)
	muzzle(0.02, -0.465, -0.52, 0.027, 0.011)
	for z in [-0.482, -0.498]:
		block(rubber, Vector3(0, 0.02, z), Vector3(0.056, 0.012, 0.006), SOOT, 0.001)
	# Rail and a low rear aperture.
	rail(0.062, 0.16, -0.15)
	block(metal, Vector3(0, 0.08, 0.12), Vector3(0.036, 0.014, 0.034), BLUED)
	for x in [-0.014, 0.014]:
		block(metal, Vector3(x, 0.096, 0.12), Vector3(0.008, 0.024, 0.014), BLUED, 0.002)
	# Ejection port, charging handle, selector, screws and one small charge lamp.
	block(rubber, Vector3(0.039, 0.02, -0.02), Vector3(0.003, 0.028, 0.09), SOOT, 0.001)
	block(steel, Vector3(0.0405, 0.018, -0.02), Vector3(0.003, 0.016, 0.07), BARE, 0.001)
	block(metal, Vector3(-0.041, 0.018, 0.04), Vector3(0.006, 0.03, 0.15), BLUED, 0.002)
	rod(steel, Vector3(-0.04, 0.035, 0.12), Vector3(-0.07, 0.035, 0.12), 0.007, BARE)
	rod(steel, Vector3(-0.032, -0.028, 0.09), Vector3(-0.04, -0.028, 0.09), 0.012, PARKER)
	block(metal, Vector3(-0.042, -0.03, 0.074), Vector3(0.004, 0.008, 0.03), BARE, 0.0015)
	for z in [-0.105, 0.0, 0.15]:
		screw(Vector3(-0.033, -0.03, z), 0.0065)
	for z in [-0.13, 0.16]:
		screw(Vector3(-0.04, 0.028, z))
	lamp(Vector3(-0.027, 0.06, 0.172), Vector3(0.008, 0.007, 0.008), Color(0.22, 0.5, 0.48))

# The default sidearm: a heavy, scavenged ion blaster. A long finned barrel out of a squared
# receiver, a squat scope offset on top, the ion cell glowing in the left flank, brass fittings and
# a wooden grip. Its muzzle is at z -0.345, where game.gd puts the marker and the flash.
func pistol(parent: Node3D, hot: Material) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var wood := surface("wood")
	var glow := surface("lamp")
	var green := Color(0.5, 1.0, 0.2)
	var gun := Color(0.34, 0.35, 0.37)
	var bore_y := 0.032
	# Receiver: squared, with a dropped nose where the barrel leaves it.
	plate(metal, [Vector2(0.092, -0.004), Vector2(0.092, 0.046), Vector2(0.070, 0.060), Vector2(-0.075, 0.060), Vector2(-0.112, 0.048), Vector2(-0.120, 0.004), Vector2(-0.088, -0.018), Vector2(0.040, -0.018)], 0.042, gun, 0.0, 0.007)
	plate(metal, [Vector2(0.060, 0.059), Vector2(0.060, 0.066), Vector2(-0.066, 0.066), Vector2(-0.076, 0.059)], 0.020, SOOT, 0.0, 0.002)
	# Barrel: hot core, cooling fins that step down toward the front, a flared emitter.
	tube(hot, bore_y, -0.110, -0.318, 0.0105, BLUED)
	for i in 7:
		var z := -0.130 - i * 0.022
		var r := 0.026 - i * 0.0014
		lathe(metal, Vector3(0, bore_y, z), [Vector2(0, r - 0.003), Vector2(0.002, r), Vector2(0.008, r), Vector2(0.010, r - 0.003)], gun if i % 2 == 0 else SOOT, ALONG, 20)
	lathe(steel, Vector3(0, bore_y, -0.286), [Vector2(0, 0.017), Vector2(0.006, 0.020), Vector2(0.026, 0.020), Vector2(0.046, 0.027), Vector2(0.059, 0.027), Vector2(0.059, 0.014), Vector2(0.030, 0.010)], BARE, ALONG, 20)
	rod(glow, Vector3(0, bore_y, -0.300), Vector3(0, bore_y, -0.306), 0.0208, green, 20)
	# Under the barrel: a lug back to the frame and a brass feed line.
	plate(metal, [Vector2(-0.100, -0.014), Vector2(-0.100, 0.012), Vector2(-0.236, 0.014), Vector2(-0.248, 0.000)], 0.022, SOOT, 0.0, 0.003)
	var feed := [Vector3(-0.026, 0.006, -0.040), Vector3(-0.031, -0.004, -0.110), Vector3(-0.026, 0.004, -0.185), Vector3(-0.014, 0.022, -0.230)]
	for i in feed.size() - 1:
		rod(steel, feed[i], feed[i + 1], 0.0045, BRASS, 10)
	# The ion cell: a caged glass cylinder let into the left flank.
	rod(glow, Vector3(-0.026, 0.026, 0.040), Vector3(-0.026, 0.026, -0.050), 0.0140, green.darkened(0.12), 16)
	for z in [0.044, 0.012, -0.022, -0.052]:
		lathe(steel, Vector3(-0.026, 0.026, z), [Vector2(0, 0.016), Vector2(0.002, 0.0175), Vector2(0.007, 0.0175), Vector2(0.009, 0.016)], BRASS, ALONG, 16)
	# Scope: short and fat, on two posts, offset to the left.
	for z in [0.028, -0.040]:
		block(metal, Vector3(-0.006, 0.072, z), Vector3(0.012, 0.022, 0.014), SOOT, 0.002)
	lathe(metal, Vector3(-0.006, 0.096, 0.064), [Vector2(0, 0.017), Vector2(0.005, 0.021), Vector2(0.028, 0.021), Vector2(0.036, 0.015), Vector2(0.098, 0.015), Vector2(0.108, 0.023), Vector2(0.140, 0.023), Vector2(0.144, 0.019)], SOOT, ALONG, 20)
	rod(glow, Vector3(-0.006, 0.096, 0.066), Vector3(-0.006, 0.096, 0.063), 0.0135, green, 20)
	lathe(steel, Vector3(-0.006, 0.096, -0.010), [Vector2(0, 0.0165), Vector2(0.002, 0.018), Vector2(0.010, 0.018), Vector2(0.012, 0.0165)], BRASS, ALONG, 20)
	for at in [Vector3(-0.022, 0.050, 0.078), Vector3(-0.022, -0.004, 0.072), Vector3(-0.022, 0.046, -0.094)]:
		screw(at, 0.006)
	# Hammer.
	plate(steel, [Vector2(0.090, 0.030), Vector2(0.110, 0.052), Vector2(0.118, 0.045), Vector2(0.100, 0.016)], 0.012, BARE, 0.0, 0.002)
	# Grip: raked wood with a brass butt cap.
	plate(wood, [Vector2(0.006, -0.012), Vector2(0.082, -0.012), Vector2(0.098, -0.040), Vector2(0.130, -0.126), Vector2(0.064, -0.142), Vector2(0.038, -0.062), Vector2(0.014, -0.038)], 0.038, WALNUT, 0.0, 0.011)
	plate(steel, [Vector2(0.062, -0.140), Vector2(0.131, -0.124), Vector2(0.135, -0.138), Vector2(0.066, -0.155)], 0.041, BRASS, 0.0, 0.004)
	for side in [-1.0, 1.0]:
		screw(Vector3(side * 0.0195, -0.075, 0.072), 0.007)
	# Trigger guard and trigger.
	var guard := [Vector3(0, -0.016, -0.070), Vector3(0, -0.053, -0.058), Vector3(0, -0.059, -0.008), Vector3(0, -0.046, 0.030)]
	for i in guard.size() - 1:
		rod(metal, guard[i], guard[i + 1], 0.0046, SOOT, 8)
	rod(steel, Vector3(0, -0.016, -0.018), Vector3(0, -0.042, -0.006), 0.0040, BRASS, 8)
	_pistol_hand()

# The gloved right hand: tan leather, so it reads as a hand against both the dark gun and the night,
# with knuckles, a strap at the wrist and a dust-coloured sleeve running off the screen.
func _pistol_hand() -> void:
	var leather := clean(0.0, 0.88)
	var glove := Color(0.155, 0.098, 0.055)
	var joint := Color(0.095, 0.060, 0.035)
	var strap := Color(0.12, 0.10, 0.085)
	var sleeve := Color(0.30, 0.27, 0.21)
	var fold := Color(0.23, 0.205, 0.16)
	plate(leather, [Vector2(0.030, -0.022), Vector2(0.098, -0.010), Vector2(0.134, -0.046), Vector2(0.150, -0.110), Vector2(0.102, -0.138), Vector2(0.058, -0.116)], 0.028, glove, 0.032, 0.012)
	plate(leather, [Vector2(0.082, -0.014), Vector2(0.112, -0.018), Vector2(0.148, -0.104), Vector2(0.116, -0.118)], 0.050, glove, 0.010, 0.013)
	for i in 3:
		var y := -0.060 - i * 0.026
		var z := 0.026 + i * 0.013
		var r := 0.0118 - i * 0.0009
		var path := [Vector3(0.038, y - 0.006, z + 0.040), Vector3(0.033, y, z + 0.004), Vector3(0.014, y + 0.002, z - 0.014), Vector3(-0.015, y + 0.003, z - 0.014), Vector3(-0.029, y + 0.003, z + 0.008), Vector3(-0.026, y + 0.003, z + 0.030)]
		for k in path.size() - 1:
			var along: Vector3 = (path[k + 1] - path[k]).normalized() * r * 0.5
			rod(leather, path[k] - along, path[k + 1] + along, r, glove, 10)
			if k > 0:
				var d: Vector3 = (path[k + 1] - path[k]).normalized()
				rod(leather, path[k] - d * 0.0025, path[k] + d * 0.0025, r + 0.0012, joint, 10)
	var index := [Vector3(0.036, -0.030, 0.056), Vector3(0.031, -0.031, 0.008), Vector3(0.019, -0.034, -0.024), Vector3(-0.002, -0.036, -0.026)]
	var thumb := [Vector3(0.014, -0.014, 0.102), Vector3(-0.022, -0.012, 0.078), Vector3(-0.029, -0.008, 0.032), Vector3(-0.027, -0.008, -0.010)]
	for path in [index, thumb]:
		for k in path.size() - 1:
			var along: Vector3 = (path[k + 1] - path[k]).normalized() * 0.005
			rod(leather, path[k] - along, path[k + 1] + along, 0.0122 - k * 0.0009, glove, 10)
	var wrist := Vector3(0.028, -0.096, 0.128)
	var arm := Vector3(0.30, -0.56, 0.78).normalized()
	lathe(leather, wrist - arm * 0.022, [Vector2(0, 0.029), Vector2(0.050, 0.031), Vector2(0.074, 0.035)], glove, arm, 16)
	lathe(leather, wrist + arm * 0.024, [Vector2(0, 0.0335), Vector2(0.016, 0.0348)], strap, arm, 16)
	var profile := [Vector2(0, 0.039), Vector2(0.010, 0.046), Vector2(0.050, 0.047)]
	lathe(leather, wrist + arm * 0.052, profile, fold, arm, 16)
	for i in 5:
		lathe(leather, wrist + arm * (0.098 + i * 0.07), [Vector2(0, 0.043 + i * 0.002), Vector2(0.035, 0.049 + i * 0.002), Vector2(0.072, 0.044 + i * 0.002)], sleeve if i % 2 == 0 else fold, arm, 16)

func launcher(parent: Node3D, hot: Material) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var rubber := surface("grip")
	# The tube: stepped, banded, with a flared mouth.
	lathe(metal, Vector3(0, 0.005, 0.02), [Vector2(0, 0.06), Vector2(0.012, 0.07), Vector2(0.09, 0.07), Vector2(0.1, 0.062), Vector2(0.42, 0.062)], OLIVE)
	for z in [-0.085, -0.25, -0.385]:
		lathe(steel, Vector3(0, 0.005, z), [Vector2(0, 0.065), Vector2(0.004, 0.073), Vector2(0.022, 0.073), Vector2(0.026, 0.065)], PARKER)
	tube(hot, 0.005, -0.4, -0.47, 0.067, BLUED)
	muzzle(0.005, -0.465, -0.52, 0.082, 0.052, PARKER)
	# Stepped breech cap with its locking cross and hinge.
	lathe(steel, Vector3(0, 0.005, 0.02), [Vector2(0, 0.062), Vector2(-0.006, 0.066), Vector2(-0.02, 0.066), Vector2(-0.024, 0.052), Vector2(-0.032, 0.05), Vector2(-0.036, 0.03), Vector2(-0.046, 0.027)], BLUED)
	for turn in [Vector3(0.042, 0.018, 0), Vector3(-0.018, 0.042, 0)]:
		rod(steel, Vector3(0, 0.005, 0.064) - turn, Vector3(0, 0.005, 0.064) + turn, 0.006, PARKER, 8)
	rod(steel, Vector3(0, 0.005, 0.064), Vector3(0, 0.005, 0.076), 0.012, BARE, 12)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		rod(steel, Vector3(cos(a) * 0.058, 0.005 + sin(a) * 0.058, 0.04), Vector3(cos(a) * 0.058, 0.005 + sin(a) * 0.058, 0.047), 0.006, BARE, 8)
	rod(steel, Vector3(-0.045, 0.06, 0.035), Vector3(0.045, 0.06, 0.035), 0.009, PARKER)
	# Frame under the tube.
	plate(metal, [Vector2(0.2, -0.035), Vector2(0.2, -0.085), Vector2(0.14, -0.11), Vector2(-0.06, -0.105), Vector2(-0.2, -0.075), Vector2(-0.2, -0.045)], 0.07, BLUED)
	grip(-0.1, 0.12, rubber, RUBBER)
	plate(rubber, [Vector2(-0.135, -0.08), Vector2(-0.19, -0.075), Vector2(-0.2, -0.175), Vector2(-0.16, -0.18)], 0.046, RUBBER, 0.0, 0.012)
	plate(metal, [Vector2(0.2, -0.03), Vector2(0.31, -0.035), Vector2(0.33, -0.13), Vector2(0.29, -0.135), Vector2(0.2, -0.085)], 0.045, OLIVE, 0.0, 0.01)
	# Folded ladder sight and side box with a range dial.
	rail(0.075, 0.02, -0.17)
	for x in [-0.022, 0.022]:
		rod(steel, Vector3(x, 0.082, -0.15), Vector3(x, 0.13, -0.145), 0.0035, PARKER, 8)
	for y in [0.1, 0.128]:
		rod(steel, Vector3(-0.022, y, -0.147), Vector3(0.022, y, -0.147), 0.0025, BARE, 8)
	plate(metal, [Vector2(0.05, 0.04), Vector2(-0.07, 0.04), Vector2(-0.085, 0.005), Vector2(-0.07, -0.035), Vector2(0.05, -0.035)], 0.024, TAN, -0.078)
	rod(steel, Vector3(-0.088, 0.002, -0.02), Vector3(-0.102, 0.002, -0.02), 0.026, PARKER, 18)
	rod(rubber, Vector3(-0.102, 0.002, -0.02), Vector3(-0.108, 0.002, -0.02), 0.017, SOOT, 14)
	block(surface("lamp"), Vector3(-0.1085, 0.011, -0.02), Vector3(0.001, 0.008, 0.002), Color(0.65, 0.6, 0.48), 0.0002)
	for z in [-0.062, 0.038]:
		for y in [-0.025, 0.029]:
			screw(Vector3(-0.09, y, z), 0.005)
	# Worn paint band, hose and loaded lamp.
	lathe(metal, Vector3(0, 0.005, -0.31), [Vector2(0, 0.0645), Vector2(0.002, 0.066), Vector2(0.03, 0.066), Vector2(0.032, 0.0645)], OXIDE)
	var hose := [Vector3(-0.05, -0.06, 0.15), Vector3(-0.07, -0.07, 0.03), Vector3(-0.062, -0.06, -0.12), Vector3(-0.045, -0.045, -0.22)]
	for i in 3:
		rod(rubber, hose[i], hose[i + 1], 0.01, SOOT, 8)
	lamp(Vector3(-0.03, 0.074, 0.045), Vector3(0.01, 0.008, 0.01), Color(0.62, 0.38, 0.12))

func flak(parent: Node3D, hot: Material) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var wood := surface("wood")
	var rubber := surface("grip")
	# Heavy receiver with a sloped nose.
	plate(metal, [Vector2(0.17, -0.07), Vector2(0.17, 0.045), Vector2(0.13, 0.075), Vector2(-0.07, 0.075), Vector2(-0.13, 0.045), Vector2(-0.13, -0.07), Vector2(-0.08, -0.09), Vector2(0.12, -0.09)], 0.115, BLUED.lightened(0.08), 0.0, 0.016)
	# Bolted top cover, loading gate and cocking slot, so the broad top is not one slab.
	plate(metal, [Vector2(0.115, 0.072), Vector2(0.105, 0.083), Vector2(-0.05, 0.083), Vector2(-0.065, 0.072)], 0.062, PARKER, 0.0, 0.006)
	block(rubber, Vector3(-0.012, 0.0835, 0.005), Vector3(0.01, 0.002, 0.075), SOOT, 0.0006)
	rod(steel, Vector3(-0.012, 0.082, 0.025), Vector3(-0.012, 0.098, 0.025), 0.006, BARE, 10)
	for z in [-0.045, 0.095]:
		rod(steel, Vector3(0.018, 0.081, z), Vector3(0.018, 0.086, z), 0.0065, BARE, 10)
	# Fat barrel over a magazine tube.
	tube(hot, 0.022, -0.12, -0.49, 0.046, PARKER)
	muzzle(0.022, -0.475, -0.54, 0.064, 0.044)
	tube(steel, -0.048, -0.12, -0.45, 0.027, BLUED)
	lathe(steel, Vector3(0, -0.048, -0.45), [Vector2(0, 0.03), Vector2(0.006, 0.033), Vector2(0.02, 0.033), Vector2(0.03, 0.018)], PARKER)
	block(metal, Vector3(0, -0.012, -0.43), Vector3(0.05, 0.05, 0.026), BLUED)
	# Ribbed wooden pump.
	lathe(wood, Vector3(0, -0.05, -0.19), [Vector2(0, 0.036), Vector2(0.01, 0.047), Vector2(0.15, 0.047), Vector2(0.165, 0.036)], WALNUT)
	for z in [-0.22, -0.245, -0.27, -0.295, -0.32]:
		lathe(wood, Vector3(0, -0.05, z), [Vector2(0, 0.0475), Vector2(0.003, 0.05), Vector2(0.011, 0.05), Vector2(0.014, 0.0475)], WALNUT.darkened(0.25))
	# Perforated heat shield.
	plate(metal, [Vector2(-0.13, 0.062), Vector2(-0.13, 0.08), Vector2(-0.42, 0.078), Vector2(-0.43, 0.062)], 0.052, SOOT.lightened(0.2))
	for i in 7:
		rod(rubber, Vector3(0, 0.074, -0.16 - i * 0.038), Vector3(0, 0.0805, -0.16 - i * 0.038), 0.01, Color(0.07, 0.06, 0.05), 10)
	block(steel, Vector3(0, 0.088, -0.405), Vector3(0.007, 0.018, 0.007), BRASS, 0.002)
	for x in [-0.018, 0.018]:
		block(metal, Vector3(x, 0.085, 0.06), Vector3(0.012, 0.022, 0.022), BLUED, 0.003)
	# Shell carrier on the left side.
	block(metal, Vector3(-0.062, -0.012, 0.02), Vector3(0.014, 0.05, 0.19), TAN, 0.004)
	for i in 5:
		var z := -0.05 + i * 0.035
		rod(rubber, Vector3(-0.078, -0.045, z), Vector3(-0.078, 0.022, z), 0.0135, OXIDE, 12)
		rod(steel, Vector3(-0.078, -0.047, z), Vector3(-0.078, -0.028, z), 0.0145, BRASS, 12)
	block(rubber, Vector3(-0.087, -0.008, 0.02), Vector3(0.008, 0.016, 0.19), RUBBER, 0.003)
	for z in [-0.1, 0.145]:
		screw(Vector3(-0.058, 0.025, z), 0.01)
		screw(Vector3(-0.058, -0.05, z), 0.01)
	grip(-0.085, 0.11, wood, WALNUT)
	plate(wood, [Vector2(0.17, 0.028), Vector2(0.33, 0.012), Vector2(0.345, -0.12), Vector2(0.3, -0.125), Vector2(0.17, -0.055)], 0.066, WALNUT, 0.0, 0.018)
	lamp(Vector3(-0.036, 0.078, 0.12), Vector3(0.01, 0.007, 0.01), Color(0.6, 0.22, 0.1))

func sniper(parent: Node3D) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var wood := surface("wood")
	var rubber := surface("grip")
	# One long stock with a thumb cut, and the action on top.
	plate(wood, [Vector2(-0.3, -0.012), Vector2(0.16, -0.012), Vector2(0.21, 0.022), Vector2(0.34, 0.026), Vector2(0.355, -0.11), Vector2(0.315, -0.115), Vector2(0.2, -0.062), Vector2(0.05, -0.068), Vector2(-0.12, -0.055), Vector2(-0.29, -0.035)], 0.058, WALNUT, 0.0, 0.017)
	block(rubber, Vector3(0, -0.044, 0.356), Vector3(0.05, 0.14, 0.014), SOOT)
	plate(metal, [Vector2(0.17, -0.012), Vector2(0.15, 0.04), Vector2(-0.15, 0.04), Vector2(-0.17, -0.012)], 0.052, BLUED)
	grip(-0.06, 0.12, rubber, RUBBER)
	plate(metal, [Vector2(-0.09, -0.06), Vector2(-0.01, -0.062), Vector2(-0.02, -0.125), Vector2(-0.08, -0.12)], 0.04, SOOT.lightened(0.2))
	# Long tapered, fluted barrel and brake.
	lathe(steel, Vector3(0, 0.015, -0.16), [Vector2(0, 0.027), Vector2(0.09, 0.027), Vector2(0.1, 0.021), Vector2(0.57, 0.016)], PARKER)
	for angle in [0.5, 1.57, 2.64]:
		var off := Vector3(cos(angle), sin(angle), 0) * 0.019
		rod(rubber, Vector3(0, 0.015, -0.3) + off, Vector3(0, 0.015, -0.66) + off * 0.88, 0.0035, SOOT, 6)
	muzzle(0.015, -0.72, -0.82, 0.027, 0.009)
	for z in [-0.745, -0.77, -0.795]:
		block(rubber, Vector3(0, 0.015, z), Vector3(0.056, 0.014, 0.01), SOOT, 0.001)
	# Scope: one turned body, rings, turrets and a dim coated lens.
	lathe(metal, Vector3(0, 0.1, 0.12), [Vector2(0, 0.027), Vector2(0.004, 0.032), Vector2(0.055, 0.032), Vector2(0.075, 0.023), Vector2(0.235, 0.023), Vector2(0.28, 0.04), Vector2(0.335, 0.04), Vector2(0.34, 0.035), Vector2(0.32, 0.032)], SOOT.lightened(0.25))
	tube(steel, 0.1, -0.196, -0.202, 0.031, Color(0.2, 0.17, 0.3))
	tube(steel, 0.1, 0.124, 0.116, 0.025, Color(0.12, 0.2, 0.22))
	for z in [0.045, -0.085]:
		lathe(steel, Vector3(0, 0.1, z), [Vector2(0, 0.025), Vector2(0.003, 0.029), Vector2(0.017, 0.029), Vector2(0.02, 0.025)], BARE)
		block(metal, Vector3(0, 0.058, z - 0.01), Vector3(0.028, 0.04, 0.024), BLUED)
		screw(Vector3(-0.016, 0.062, z - 0.01), 0.006)
	rod(steel, Vector3(0, 0.11, -0.025), Vector3(0, 0.148, -0.025), 0.015, PARKER, 16)
	rod(steel, Vector3(-0.015, 0.1, -0.025), Vector3(-0.05, 0.1, -0.025), 0.015, PARKER, 16)
	# Bolt, folded bipod, wrapped cheek rest.
	rod(steel, Vector3(0.02, 0.02, 0.09), Vector3(0.075, 0.0, 0.1), 0.008, BARE)
	rod(rubber, Vector3(0.072, 0.001, 0.099), Vector3(0.095, -0.008, 0.103), 0.016, SOOT)
	for x in [-0.024, 0.024]:
		rod(steel, Vector3(x, -0.032, -0.28), Vector3(x * 1.5, -0.052, -0.52), 0.007, PARKER, 8)
		rod(rubber, Vector3(x * 1.5, -0.052, -0.52), Vector3(x * 1.6, -0.055, -0.555), 0.01, SOOT, 8)
		screw(Vector3(x * 1.25, -0.025, -0.06), 0.007)
		screw(Vector3(x * 1.25, -0.025, 0.14), 0.007)
	block(metal, Vector3(0, -0.028, -0.28), Vector3(0.062, 0.022, 0.03), BLUED)
	block(rubber, Vector3(0, 0.026, 0.27), Vector3(0.062, 0.03, 0.1), TAN, 0.012)
	lamp(Vector3(-0.018, 0.045, 0.14), Vector3(0.008, 0.006, 0.008), Color(0.42, 0.26, 0.55))

func laser(parent: Node3D) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var rubber := surface("grip")
	# Field-built emitter: a boxy power unit, exposed optics, cooling fins.
	plate(metal, [Vector2(0.18, -0.065), Vector2(0.18, 0.035), Vector2(0.14, 0.065), Vector2(-0.07, 0.065), Vector2(-0.11, 0.035), Vector2(-0.13, -0.065)], 0.095, TAN.darkened(0.15), 0.0, 0.014)
	plate(metal, [Vector2(0.15, -0.06), Vector2(-0.12, -0.06), Vector2(-0.12, -0.085), Vector2(0.12, -0.092)], 0.07, SOOT.lightened(0.2))
	grip(-0.085, 0.1, rubber, RUBBER)
	for x in [-0.028, 0.028]:
		rod(steel, Vector3(x, 0.015, 0.17), Vector3(x, -0.01, 0.31), 0.008, PARKER, 10)
	plate(rubber, [Vector2(0.3, 0.015), Vector2(0.34, 0.012), Vector2(0.345, -0.095), Vector2(0.31, -0.095)], 0.075, SOOT)
	# Replaceable cell, clamped under the front.
	rod(metal, Vector3(0, -0.105, -0.005), Vector3(0, -0.105, -0.14), 0.034, OXIDE.darkened(0.15), 16)
	for z in [-0.03, -0.115]:
		block(steel, Vector3(0, -0.093, z), Vector3(0.078, 0.07, 0.014), PARKER)
	# Optic train: core, finned heat sink, three rods and the lens.
	tube(steel, 0.012, -0.1, -0.5, 0.017, PARKER)
	for i in 11:
		lathe(steel, Vector3(0, 0.012, -0.13 - i * 0.015), [Vector2(0, 0.032), Vector2(0.002, 0.045), Vector2(0.006, 0.045), Vector2(0.008, 0.032)], BLUED.lightened(0.15))
	for angle in [PI * 0.5, PI * 1.17, PI * 1.83]:
		var off := Vector3(cos(angle), sin(angle), 0) * 0.052
		rod(steel, Vector3(0, 0.012, -0.095) + off, Vector3(0, 0.012, -0.47) + off, 0.006, BARE, 8)
	for z in [-0.3, -0.45]:
		lathe(metal, Vector3(0, 0.012, z), [Vector2(0, 0.054), Vector2(0.005, 0.062), Vector2(0.022, 0.062), Vector2(0.027, 0.054)], BLUED)
	for z in [-0.34, -0.375, -0.41]:
		lathe(steel, Vector3(0, 0.012, z), [Vector2(0, 0.019), Vector2(0.003, 0.028), Vector2(0.014, 0.028), Vector2(0.017, 0.019)], COPPER)
	muzzle(0.012, -0.47, -0.52, 0.042, 0.025, PARKER)
	tube(steel, 0.012, -0.505, -0.512, 0.022, Color(0.16, 0.34, 0.2))
	# Cables, side louvres, rail and two small lamps.
	var cable := [Vector3(-0.045, 0.02, 0.15), Vector3(-0.075, -0.01, 0.07), Vector3(-0.07, -0.065, -0.04), Vector3(-0.025, -0.1, -0.12)]
	for i in 3:
		rod(rubber, cable[i], cable[i + 1], 0.0095, SOOT, 8)
	for i in 4:
		block(rubber, Vector3(-0.048, 0.008, -0.07 + i * 0.022), Vector3(0.004, 0.05, 0.009), SOOT, 0.0015)
	block(metal, Vector3(-0.048, 0.01, 0.09), Vector3(0.008, 0.055, 0.075), BLUED, 0.003)
	for z in [0.062, 0.118]:
		for y in [-0.01, 0.03]:
			screw(Vector3(-0.052, y, z), 0.005)
	rail(0.07, 0.12, -0.06)
	block(surface("lamp"), Vector3(-0.053, 0.022, 0.09), Vector3(0.001, 0.006, 0.032), Color(0.2, 0.45, 0.22), 0.0003)
	lamp(Vector3(-0.03, 0.064, 0.155), Vector3(0.009, 0.007, 0.009), Color(0.24, 0.52, 0.24))
