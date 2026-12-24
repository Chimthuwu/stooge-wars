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

const EXTRA_COLOURS := [Color(0.55, 0.95, 1.0), Color(1.0, 0.6, 0.15), Color(0.72, 0.35, 1.0), Color(0.45, 0.95, 0.3), Color(0.6, 1.0, 0.2),
	Color(1.0, 0.32, 0.18), Color(1.0, 0.85, 0.15), Color(0.95, 0.92, 0.85), Color(0.35, 0.55, 1.0), Color(0.62, 0.74, 0.66), Color(0.75, 1.0, 0.55),
	Color(0.9, 0.62, 0.3), Color(1.0, 0.5, 0.1), Color(0.7, 1.0, 1.0), Color(0.5, 1.0, 0.75), Color(0.6, 0.85, 1.0), ]

# Local to each viewmodel. Used only for drawing, never for queries or projectiles.
const MUZZLES := [
	Vector3(0, 0.02, -0.52), Vector3(0, 0.005, -0.52), Vector3(0, 0.022, -0.54),
	Vector3(0, 0.015, -0.82), Vector3(0, 0.012, -0.52), Vector3(0, 0.008, -0.52),
	Vector3(0, 0, -0.48), Vector3(0, 0.02, -0.58), Vector3(0, 0.02, -0.52),
	Vector3(0, 0.02, -0.55), Vector3(0, 0.03, -0.4), Vector3(0, 0.02, -0.42),
	Vector3(0, 0.03, -0.37), Vector3(0, 0.02, -0.32), Vector3(0, 0, -0.322),
	Vector3(0, 0.02, -0.62), Vector3(0, 0.03, -0.6), Vector3(0, 0.02, -0.575),
	Vector3(0, 0.02, -0.52), Vector3(0, 0.02, -0.24), Vector3(0, 0, -0.42),
	Vector3(0, 0.015, -0.67),
]
const CANNON_KIND := 21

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
		material.roughness_texture = maps[2]
		material.normal_enabled = true
		material.normal_texture = maps[1]
		material.normal_scale = 0.28 if kind == "steel" else 0.42
		material.uv1_triplanar = true
		material.uv1_scale = Vector3.ONE * (4.5 if kind == "grip" else 2.6)
		material.metallic = {"metal": 0.3, "steel": 0.5, "wood": 0.0, "grip": 0.05}[kind]
		material.metallic_specular = 0.3
		material.albedo_color = Color(0.98, 0.98, 0.98) if kind != "wood" else Color(0.85, 0.85, 0.85)
		material.roughness = {"metal": 0.53, "steel": 0.34, "wood": 0.55, "grip": 0.8}[kind]
		# Never quite black, however dark the room.
		material.emission_enabled = true
		material.emission = Color(0.015, 0.016, 0.019)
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
				var base := 0.69 if kind == "metal" else 0.79
				colour = Color(base * 0.9, base * 0.96, base * 1.05)
				colour = colour.lerp(Color(base * 1.12, base * 0.94, base * 0.76), smoothstep(0.42, 0.68, a))
				colour = colour.lerp(Color(base * 0.9, base * 0.98, base * 0.82), smoothstep(0.5, 0.75, b))
				colour = colour * (0.72 + 0.34 * b + 0.22 * c)
				colour = colour.lerp(Color(0.12, 0.09, 0.065), smoothstep(0.56, 0.78, 1.0 - a * 0.5 - b * 0.5) * 0.32)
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
		var strength := random.randf_range(0.1, 0.42)
		for k in length:
			var p := at + step * k
			var i := posmod(int(p.y), n) * n + posmod(int(p.x), n)
			var to := Color(0.86, 0.82, 0.74) if bright else Color(0.07, 0.055, 0.045)
			colours[i] = colours[i].lerp(to, strength * sin(PI * (k + 0.5) / length))
			height[i] -= 0.12 * strength
	var albedo := Image.create(n, n, false, Image.FORMAT_RGB8)
	var normal := Image.create(n, n, false, Image.FORMAT_RGB8)
	var finish := Image.create(n, n, false, Image.FORMAT_L8)
	var deep := 2.2 if kind == "grip" else 1.4
	for y in n:
		for x in n:
			var i := y * n + x
			albedo.set_pixel(x, y, colours[i])
			var polish := clampf(0.96 - 0.22 * (middle[i] / 255.0) - maxf(0.0, -height[i]), 0.5, 1.0)
			finish.set_pixel(x, y, Color(polish, polish, polish))
			var dx := (height[y * n + (x + 1) % n] - height[i]) * deep
			var dy := (height[((y + 1) % n) * n + x] - height[i]) * deep
			var up := Vector3(-dx, dy, 1.0).normalized()
			normal.set_pixel(x, y, Color(up.x * 0.5 + 0.5, up.y * 0.5 + 0.5, up.z * 0.5 + 0.5))
	albedo.generate_mipmaps()
	finish.generate_mipmaps()
	normal.generate_mipmaps(true)
	return [ImageTexture.create_from_image(albedo), ImageTexture.create_from_image(normal), ImageTexture.create_from_image(finish)]

# ---------------------------------------------------------------- shapes

var tools: Dictionary = {}    # material -> SurfaceTool
var random := RandomNumberGenerator.new()
var world := false
var world_finish: Material

func _init() -> void:
	random.seed = 73

func _tool(material: Material) -> SurfaceTool:
	if world and material != surfaces.get("lamp"):
		material = world_finish
	if not tools.has(material):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[material] = made
	return tools[material]

func _triangle(material: Material, points: Array, normals: Array, colours: Array) -> void:
	var out: Vector3 = normals[0] + normals[1] + normals[2]
	var face: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
	if face.length_squared() < 1e-18:
		return
	var order := [0, 1, 2]
	if face.dot(out) > 0.0:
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
	if world:
		bevel = 0.0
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
	var hard: bool = material is StandardMaterial3D and material.roughness < 0.75
	var half := width * 0.5
	var at := func(p: Vector2, side: float) -> Vector3: return Vector3(x + side, p.y, p.x)
	for i in count:
		var j := (i + 1) % count
		var o: Vector2 = outs[i]
		var across := Vector3(0, o.y, o.x)
		_quad(material, at.call(points[i], -half + bevel), at.call(points[j], -half + bevel), at.call(points[j], half - bevel), at.call(points[i], half - bevel), across, tint)
		if world:
			continue
		for side in [-1.0, 1.0]:
			var normal := (across + Vector3(side, 0, 0)).normalized()
			_quad(material, at.call(points[i], side * (half - bevel)), at.call(points[j], side * (half - bevel)), at.call(inner[j], side * half), at.call(inner[i], side * half), normal, tint.lightened(0.12) if hard else tint, (0.34 if o.y > -0.5 else 0.12) if hard else 0.0)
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
	if world:
		sides = mini(sides, 8)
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
	var edge := minf(length * 0.4, minf(radius * 0.3, 0.004))
	if world:
		lathe(material, from, [Vector2(0, radius), Vector2(length, radius)], tint, (to - from) / length, sides)
		return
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

# The starter: the ion combat rifle. A deep stepped receiver under a spine that bridges out over an
# accelerator barrel (two rails with copper coils round the core), a slanted power cell, a skeleton
# stock and a charging shuttle that snaps back with every shot. Cyan is the only light on it.
const ION := Color(0.16, 0.85, 1.0)

func rifle(parent: Node3D, hot: Material) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var rubber := surface("grip")
	var light := surface("lamp")
	var frame := Color(0.17, 0.19, 0.22)
	var armour := Color(0.30, 0.33, 0.37)
	# The moving part is built first: the shuttle on the left flank and over the top.
	block(steel, Vector3(-0.047, 0.03, 0.012), Vector3(0.012, 0.022, 0.07), BARE, 0.003)
	rod(steel, Vector3(-0.05, 0.03, 0.03), Vector3(-0.078, 0.036, 0.034), 0.007, BARE)
	block(steel, Vector3(0, 0.07, 0.045), Vector3(0.022, 0.012, 0.05), BARE, 0.002)
	_action(parent, Vector3(0, 0, 0.042), 0.12)
	# Receiver: a dark core with armour bolted proud of each flank.
	plate(metal, [Vector2(0.2, -0.05), Vector2(0.2, 0.038), Vector2(0.15, 0.062), Vector2(-0.12, 0.062), Vector2(-0.185, 0.032), Vector2(-0.185, -0.038), Vector2(-0.12, -0.058)], 0.072, frame)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.04
		plate(steel, [Vector2(0.182, -0.036), Vector2(0.182, 0.012), Vector2(0.13, 0.012), Vector2(0.108, -0.008), Vector2(-0.02, -0.008), Vector2(-0.05, 0.022), Vector2(-0.165, 0.022), Vector2(-0.165, -0.026), Vector2(-0.11, -0.046), Vector2(0.14, -0.046)], 0.01, armour, x, 0.003)
		block(light, Vector3(side * 0.047, -0.022, 0.045), Vector3(0.003, 0.006, 0.1), ION, 0.001)
		if not world:
			for j in 4:
				block(rubber, Vector3(side * 0.046, 0.001, -0.075 - j * 0.02), Vector3(0.003, 0.02, 0.008), SOOT, 0.001)
			for z in [-0.14, 0.08, 0.16]:
				screw(Vector3(side * 0.045, -0.03, z), 0.006)
	# Spine: from the stock over the receiver and out above the barrel, then down to the muzzle.
	plate(metal, [Vector2(0.19, 0.052), Vector2(0.15, 0.092), Vector2(0.09, 0.092), Vector2(0.075, 0.076), Vector2(-0.3, 0.076), Vector2(-0.43, 0.052), Vector2(-0.43, 0.038), Vector2(-0.3, 0.056), Vector2(-0.12, 0.056), Vector2(0.15, 0.056)], 0.028, armour)
	rail(0.082, 0.07, -0.2)
	# Accelerator: the core barrel between two rails, ringed with coils that glow with heat.
	tube(hot, 0.02, -0.17, -0.47, 0.014, BLUED)
	for y in [0.047, -0.012]:
		block(metal, Vector3(0, y, -0.32), Vector3(0.018, 0.012, 0.3), frame, 0.003)
	for i in 5:
		var z := -0.205 - i * 0.05
		lathe(steel, Vector3(0, 0.02, z), [Vector2(0, 0.026), Vector2(0.004, 0.037), Vector2(0.016, 0.037), Vector2(0.02, 0.026)], COPPER)
		if i < 4:
			tube(light, 0.02, z - 0.027, z - 0.033, 0.0185, ION)
	# Fore grip shroud under the coils.
	plate(rubber, [Vector2(-0.16, -0.022), Vector2(-0.34, -0.022), Vector2(-0.35, -0.038), Vector2(-0.3, -0.062), Vector2(-0.18, -0.058)], 0.052, RUBBER, 0.0, 0.01)
	# Forked muzzle.
	for y in [0.046, -0.006]:
		plate(metal, [Vector2(-0.452, y - 0.011), Vector2(-0.452, y + 0.011), Vector2(-0.52, y + 0.005), Vector2(-0.52, y - 0.005)], 0.044, armour, 0.0, 0.003)
	muzzle(0.02, -0.448, -0.505, 0.022, 0.012)
	# Power cell, slanted into the well, with a window that shows the charge.
	plate(metal, [Vector2(-0.112, -0.052), Vector2(-0.038, -0.052), Vector2(-0.062, -0.152), Vector2(-0.136, -0.138)], 0.056, armour.darkened(0.15))
	plate(metal, [Vector2(-0.058, -0.146), Vector2(-0.142, -0.13), Vector2(-0.148, -0.16), Vector2(-0.066, -0.176)], 0.064, frame)
	for i in 3:
		var y := -0.072 - i * 0.022
		block(light, Vector3(-0.029, y, -0.078 + (y + 0.072) * 0.24), Vector3(0.003, 0.012, 0.038), ION, 0.001)
	grip(-0.052, 0.095, rubber, RUBBER)
	# Skeleton stock.
	rod(metal, Vector3(0, 0.03, 0.2), Vector3(0, 0.038, 0.32), 0.012, frame)
	rod(metal, Vector3(0, -0.04, 0.19), Vector3(0, -0.075, 0.31), 0.009, frame)
	plate(rubber, [Vector2(0.305, 0.058), Vector2(0.34, 0.052), Vector2(0.346, -0.092), Vector2(0.308, -0.088), Vector2(0.318, -0.02)], 0.052, SOOT, 0.0, 0.012)
	lamp(Vector3(-0.022, 0.066, 0.17), Vector3(0.008, 0.007, 0.01), ION)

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
	# Sliding hammer and its guide.
	plate(steel, [Vector2(0.090, 0.030), Vector2(0.110, 0.052), Vector2(0.118, 0.045), Vector2(0.100, 0.016)], 0.012, BARE, 0.0, 0.002)
	_action(parent, Vector3(0, -0.009, 0.014), 0.12)
	for x in [-0.014, 0.014]:
		block(metal, Vector3(x, 0.032, 0.089), Vector3(0.012, 0.038, 0.018), BLUED, 0.003)
	for i in 3:
		block(glow, Vector3(0, 0.023+i * 0.008, 0.093), Vector3(0.011, 0.004, 0.004), green, 0.001)
	tube(steel, 0.096, 0.068, 0.057, 0.022, BRASS, -0.006)
	tube(metal, 0.096, 0.07, 0.065, 0.017, SOOT, -0.006)
	tube(glow, 0.096, 0.071, 0.069, 0.009, green, -0.006)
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
	# Quarter-turn breech lock with a painted witness mark.
	for i in 4:
		var a := PI * 0.5 * i + 0.36
		var off := Vector3(cos(a), sin(a), 0)
		rod(steel, Vector3(0, 0.005, 0.069)+off * 0.018, Vector3(0, 0.005, 0.069)+off * 0.046, 0.006, BRASS)
		rod(surface("lamp"), Vector3(0, 0.005, 0.071)+off * 0.04, Vector3(0, 0.005, 0.076)+off * 0.04, 0.004, Color.ORANGE)
	_action(parent, Vector3.ZERO, 0.38, Vector3.BACK * PI * 0.5, Vector3(0, 0.005, 0))
	parent.position.z = -0.07
	# The tube: stepped, banded, with a flared mouth.
	lathe(metal, Vector3(0, 0.005, 0.02), [Vector2(0, 0.06), Vector2(0.012, 0.07), Vector2(0.09, 0.07), Vector2(0.1, 0.062), Vector2(0.42, 0.062)], OLIVE)
	for z in [-0.085, -0.25, -0.385]:
		lathe(steel, Vector3(0, 0.005, z), [Vector2(0, 0.065), Vector2(0.004, 0.073), Vector2(0.022, 0.073), Vector2(0.026, 0.065)], PARKER)
	tube(hot, 0.005, -0.4, -0.47, 0.067, BLUED)
	muzzle(0.005, -0.465, -0.52, 0.082, 0.052, PARKER)
	# Stepped breech cap with its locking cross and hinge.
	lathe(steel, Vector3(0, 0.005, 0.02), [Vector2(0, 0.062), Vector2(0.006, 0.066), Vector2(0.02, 0.066), Vector2(0.024, 0.052), Vector2(0.032, 0.05), Vector2(0.036, 0.03), Vector2(0.046, 0.027)], BLUED, Vector3.BACK)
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
	# Ribbed wooden pump.
	lathe(wood, Vector3(0, -0.05, -0.19), [Vector2(0, 0.036), Vector2(0.01, 0.047), Vector2(0.15, 0.047), Vector2(0.165, 0.036)], WALNUT)
	for z in [-0.22, -0.245, -0.27, -0.295, -0.32]:
		lathe(wood, Vector3(0, -0.05, z), [Vector2(0, 0.0475), Vector2(0.003, 0.05), Vector2(0.011, 0.05), Vector2(0.014, 0.0475)], WALNUT.darkened(0.25))
	plate(steel, [Vector2(0.102, 0.07), Vector2(0.103, 0.09), Vector2(0.16, 0.081),
		Vector2(0.183, 0.036), Vector2(0.16, 0.026)], 0.047, BRASS, 0, 0.005)
	_action(parent, Vector3.BACK * 0.053, 0.39)
	parent.position.z = -0.088
	for x in [-0.036, 0.036]:
		lamp(Vector3(x, 0.077, 0.112), Vector3(0.014, 0.008, 0.022), Color.ORANGE_RED)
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

func sniper(parent: Node3D) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var wood := surface("wood")
	var rubber := surface("grip")
	rod(steel, Vector3(0.02, 0.02, 0.09), Vector3(0.075, 0.0, 0.1), 0.008, BARE)
	rod(rubber, Vector3(0.072, 0.001, 0.099), Vector3(0.095, -0.008, 0.103), 0.016, SOOT)
	tube(steel, 0.014, 0.184, 0.144, 0.017, BARE)
	_action(parent, Vector3.BACK * 0.083, 0.54)
	parent.position.z = -0.12
	tube(steel, 0.1, 0.132, 0.101, 0.035, BRASS)
	tube(rubber, 0.1, 0.138, 0.13, 0.03, SOOT)
	tube(clean(0.55, 0.14), 0.1, 0.14, 0.136, 0.024, Color(0.29, 0.14, 0.45))
	for i in 10:
		var a := TAU * i/10
		tube(steel, 0.1+0.033 * cos(a), 0.125, 0.104, 0.004, BLUED, 0.033 * sin(a))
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
	for x in [-0.024, 0.024]:
		rod(steel, Vector3(x, -0.032, -0.28), Vector3(x * 1.5, -0.052, -0.52), 0.007, PARKER, 8)
		rod(rubber, Vector3(x * 1.5, -0.052, -0.52), Vector3(x * 1.6, -0.055, -0.555), 0.01, SOOT, 8)
		screw(Vector3(x * 1.25, -0.025, -0.06), 0.007)
		screw(Vector3(x * 1.25, -0.025, 0.14), 0.007)
	block(metal, Vector3(0, -0.028, -0.28), Vector3(0.062, 0.022, 0.03), BLUED)
	block(rubber, Vector3(0, 0.026, 0.27), Vector3(0.062, 0.03, 0.1), TAN, 0.012)
	lamp(Vector3(-0.018, 0.045, 0.14), Vector3(0.008, 0.006, 0.008), Color(0.42, 0.26, 0.55))

# The pulse rifle (the registry still calls the slot "laser"): a squat amber energy gun. Three
# capacitor cells ride its back, a forked emitter holds the charge rings, and the rings kick back
# with every pulse. `glow` is the material game.gd brightens as it fires and charges.
const AMBER_ENERGY := Color(1.0, 0.58, 0.08)

func laser(parent: Node3D, glow: Material = null) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var rubber := surface("grip")
	var light := surface("lamp")
	var hot: Material = glow if glow != null and not world else light
	var frame := Color(0.19, 0.17, 0.15)
	var armour := Color(0.42, 0.34, 0.24)
	for z in [-0.3, -0.36, -0.42]:
		lathe(steel, Vector3(0, 0.012, z), [Vector2(0, 0.03), Vector2(0.004, 0.044), Vector2(0.018, 0.044), Vector2(0.022, 0.03)], COPPER)
		tube(hot, 0.012, z - 0.022, z - 0.03, 0.033, AMBER_ENERGY)
	_action(parent, Vector3(0, 0, 0.035), 0.09)
	if not world:
		parent.position.z = -0.066
	plate(metal, [Vector2(0.21, -0.06), Vector2(0.21, 0.03), Vector2(0.165, 0.055), Vector2(-0.1, 0.055), Vector2(-0.175, 0.02), Vector2(-0.16, -0.06), Vector2(-0.06, -0.08), Vector2(0.14, -0.08)], 0.094, armour, 0.0, 0.016)
	grip(-0.075, 0.11, rubber, RUBBER)
	# Capacitor cells across its back, each a window of light in a steel cage.
	for i in 3:
		var z := 0.13 - i * 0.072
		rod(metal, Vector3(-0.04, 0.072, z), Vector3(0.04, 0.072, z), 0.026, frame, 14)
		rod(hot, Vector3(-0.047, 0.072, z), Vector3(-0.04, 0.072, z), 0.017, AMBER_ENERGY, 14)
		rod(hot, Vector3(0.04, 0.072, z), Vector3(0.047, 0.072, z), 0.017, AMBER_ENERGY, 14)
		lathe(hot, Vector3(-0.012, 0.072, z), [Vector2(0, 0.028), Vector2(0.024, 0.028)], AMBER_ENERGY, Vector3.RIGHT, 14)
	# Emitter fork: a heavy jaw above and below the core.
	tube(steel, 0.012, -0.15, -0.49, 0.016, BLUED)
	for up in [1.0, -1.0]:
		var y: float = 0.012 + up * 0.055
		plate(metal, [Vector2(-0.14, y - 0.016), Vector2(-0.14, y + 0.016), Vector2(-0.4, y + 0.014), Vector2(-0.52, y - up * 0.026), Vector2(-0.5, y - up * 0.034), Vector2(-0.39, y - 0.008)], 0.038, frame, 0.0, 0.006)
		block(light, Vector3(0, y + up * 0.017, -0.27), Vector3(0.01, 0.003, 0.19), AMBER_ENERGY, 0.001)
	tube(hot, 0.012, -0.47, -0.515, 0.011, AMBER_ENERGY)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.052
		plate(steel, [Vector2(0.17, -0.045), Vector2(0.13, 0.02), Vector2(-0.09, 0.02), Vector2(-0.13, -0.02), Vector2(-0.07, -0.05)], 0.01, frame.lightened(0.25), x, 0.003)
		block(light, Vector3(side * 0.059, -0.014, 0.03), Vector3(0.003, 0.008, 0.12), AMBER_ENERGY, 0.001)
		if not world:
			for j in 5:
				block(rubber, Vector3(side * 0.049, 0.034, 0.175 - j * 0.014), Vector3(0.005, 0.03, 0.006), SOOT, 0.001)
			for z in [-0.075, 0.12]:
				screw(Vector3(side * 0.058, -0.035, z), 0.006)
	# Short shoulder pad.
	for x in [-0.026, 0.026]:
		rod(steel, Vector3(x, -0.01, 0.2), Vector3(x, -0.018, 0.3), 0.008, BARE, 10)
	plate(rubber, [Vector2(0.29, 0.025), Vector2(0.325, 0.02), Vector2(0.33, -0.08), Vector2(0.295, -0.08)], 0.08, SOOT)

# The Hellion beam cannon: a heavy tube with two containment tanks, a finned throat and three claws
# that close on the beam. The "Rotor" node inside the claws spins while it fires.
const HELLION := Color(1.0, 0.08, 0.38)

func cannon(parent: Node3D, glow: Material = null) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var rubber := surface("grip")
	var light := surface("lamp")
	var hot: Material = glow if glow != null and not world else light
	var frame := Color(0.15, 0.13, 0.15)
	var armour := Color(0.36, 0.16, 0.17)
	var y := 0.015
	# Rotor: a ring of focusing vanes round the throat of the emitter.
	for i in 6:
		var a := TAU * i / 6.0
		var out := Vector3(cos(a), sin(a), 0)
		rod(steel, out * 0.036 + Vector3(0, 0, -0.022), out * 0.052 + Vector3(0, 0, 0.022), 0.008, COPPER, 8)
		rod(hot, out * 0.038 + Vector3(0, 0, -0.026), out * 0.038 + Vector3(0, 0, -0.012), 0.006, HELLION, 8)
	if world:
		pass
	else:
		var rotor := Node3D.new()
		rotor.name = "Rotor"
		parent.add_child(rotor)
		build(rotor)
		rotor.position = Vector3(0, y, -0.55)
	# Main housing.
	plate(metal, [Vector2(0.23, -0.085), Vector2(0.23, 0.05), Vector2(0.17, 0.092), Vector2(-0.1, 0.092), Vector2(-0.19, 0.06), Vector2(-0.19, -0.06), Vector2(-0.1, -0.095), Vector2(0.15, -0.1)], 0.13, armour, 0.0, 0.022)
	grip(-0.095, 0.13, rubber, RUBBER)
	rod(metal, Vector3(0, -0.085, -0.12), Vector3(0, -0.16, -0.13), 0.022, RUBBER, 12)
	# Containment tanks slung on the flanks, lit from inside.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.088
		rod(steel, Vector3(x, -0.012, 0.14), Vector3(x, -0.012, 0.1), 0.046, frame, 16)
		rod(hot, Vector3(x, -0.012, 0.1), Vector3(x, -0.012, -0.05), 0.037, HELLION, 16)
		rod(steel, Vector3(x, -0.012, -0.05), Vector3(x, -0.012, -0.095), 0.046, frame, 16)
		for z in [0.062, 0.016, -0.028]:
			rod(steel, Vector3(x, -0.012, z), Vector3(x, -0.012, z - 0.008), 0.042, BARE, 16)
		rod(rubber, Vector3(x, -0.012, -0.095), Vector3(x * 0.45, y, -0.23), 0.012, SOOT, 8)
	# Spine handle and vents.
	rod(steel, Vector3(0, 0.094, 0.1), Vector3(0, 0.135, 0.07), 0.01, BARE)
	rod(rubber, Vector3(0, 0.135, 0.07), Vector3(0, 0.135, -0.07), 0.013, RUBBER)
	rod(steel, Vector3(0, 0.135, -0.07), Vector3(0, 0.094, -0.1), 0.01, BARE)
	if not world:
		for side in [-1.0, 1.0]:
			for j in 5:
				block(rubber, Vector3(side * 0.066, 0.05, 0.14 - j * 0.028), Vector3(0.006, 0.028, 0.012), SOOT, 0.001)
	# Throat: cooling fins over the core.
	tube(metal, y, -0.19, -0.5, 0.032, frame)
	for i in 7:
		var z := -0.21 - i * 0.034
		lathe(steel, Vector3(0, y, z), [Vector2(0, 0.04), Vector2(0.003, 0.068), Vector2(0.011, 0.068), Vector2(0.014, 0.04)], Color(0.22, 0.2, 0.22))
		if i % 2 == 0:
			tube(hot, y, z - 0.02, z - 0.027, 0.036, HELLION)
	lathe(metal, Vector3(0, y, -0.46), [Vector2(0, 0.06), Vector2(0.008, 0.082), Vector2(0.04, 0.082), Vector2(0.048, 0.06)], armour)
	# Three claws.
	for i in 3:
		var a := PI * 0.5 + TAU * i / 3.0
		var out := Vector3(cos(a), sin(a), 0)
		var root := Vector3(0, y, -0.5) + out * 0.074
		var knee := Vector3(0, y, -0.6) + out * 0.094
		rod(metal, root, knee, 0.018, frame, 10)
		rod(steel, knee, Vector3(0, y, -0.67) + out * 0.034, 0.012, BARE, 10)
		rod(light, knee + out * 0.016 + Vector3(0, 0, 0.012), knee + out * 0.016 - Vector3(0, 0, 0.012), 0.005, HELLION, 6)
	tube(hot, y, -0.5, -0.56, 0.02, HELLION)

# Motion lives entirely on the visible hardware. Stop ticking at rest.
class Action extends Node3D:
	var pivot: Vector3
	var travel: Vector3
	var spin: Vector3
	var duration: float
	var phase := 1.0
	var alternate := false

	func start(alt: bool) -> void:
		phase = 0.0
		alternate = alt
		set_process(true)

	func _process(delta: float) -> void:
		phase = minf(1.0, phase + delta / duration)
		var stroke := sin(PI * sqrt(phase))
		position = pivot + travel * stroke * (1.2 if alternate else 1.0)
		rotation = spin * (phase * (2.0 - phase)) * (-1.0 if alternate else 1.0)
		if phase >= 1.0:
			transform = Transform3D(Basis.IDENTITY, pivot)
			set_process(false)

static func cycle(model: Node3D, alt := false) -> void:
	if is_instance_valid(model):
		var action := model.get_node_or_null("Action") as Action
		if action:
			action.start(alt)

# Build moving components first. A world model folds them into its single static mesh.
func _action(parent: Node3D, travel: Vector3, duration: float, spin := Vector3.ZERO, pivot := Vector3.ZERO) -> void:
	if world:
		return
	var base := Action.new()
	base.name = "Action"
	base.travel = travel
	base.spin = spin
	base.duration = duration
	parent.add_child(base)
	base.set_process(false)
	build(base)
	for part in base.get_children():
		part.position -= pivot
	base.pivot = pivot
	base.position = pivot

# Chamfered load-bearing spine, inset side hatch and inspection window.
func _chassis(paint: Color, light: Color, width := 0.106, height := 0.058) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var black := surface("grip")
	plate(metal, [Vector2(0.252, -0.034), Vector2(0.252, height-0.027), Vector2(0.212, height),
		Vector2(-0.041, height), Vector2(-0.098, 0.024), Vector2(-0.082, -0.036),
		Vector2(-0.014, -0.066), Vector2(0.197, -0.066)], width, paint, 0, 0.014)
	grip(-0.058, 0.164, black, RUBBER)
	for side in [-1, 1]:
		var x: float = side * width * 0.5
		plate(steel, [Vector2(0.222, -0.023), Vector2(0.194, 0.026), Vector2(0.028, 0.026),
			Vector2(0.002, -0.006), Vector2(0.024, -0.03)], 0.009, BLUED, x, 0.002)
		block(surface("lamp"), Vector3(x * 1.1, 0.004, 0.131), Vector3(0.004, 0.009, 0.078), light, 0.001)
		if world:
			continue
		for z in [0.042, 0.194]:
			screw(Vector3(x * 1.08, -0.008, z), 0.007)
		for j in 4:
			var z := -0.008 - j * 0.016
			plate(black, [Vector2(z, -0.008), Vector2(z+0.012, 0.026), Vector2(z+0.004, 0.026),
				Vector2(z-0.008, -0.008)], 0.004, SOOT, x, 0.001)
	if not world:
		plate(black, [Vector2(0.25, -0.032), Vector2(0.25, 0.022), Vector2(0.27, 0.01), Vector2(0.27, -0.03)], width * 0.72, SOOT)
		for j in 3:
			block(surface("lamp"), Vector3((j-1)*0.014, -0.004, 0.271), Vector3(0.008, 0.012, 0.003), light, 0.001)

func nailgun(parent: Node3D, light: Color) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var rust := Color(0.83, 0.41, 0.19)
	# Reciprocating feed shuttle under the open clip.
	plate(steel, [Vector2(0.219, 0.055), Vector2(0.2, 0.094), Vector2(0.174, 0.094),
		Vector2(0.163, 0.055)], 0.076, BARE)
	_action(parent, Vector3(0, 0, 0.027), 0.11)
	_chassis(rust, light)
	tube(steel, 0.008, -0.049, -0.482, 0.026, BLUED)
	muzzle(0.008, -0.45, -0.52, 0.041, 0.015)
	for z in [-0.12, -0.29, -0.42]:
		tube(metal, 0.008, z, z-0.028, 0.043, rust)
	for x in [-0.033, 0.033]:
		tube(steel, 0.008, -0.068, -0.444, 0.007, BARE, x)
		plate(metal, [Vector2(0.17, 0.048), Vector2(0.15, 0.089), Vector2(-0.032, 0.089),
			Vector2(-0.075, 0.034)], 0.013, SOOT, x, 0.003)
		if not world:
			block(surface("lamp"), Vector3(x * 1.21, 0.072, 0.048), Vector3(0.003, 0.005, 0.16), light, 0.001)
	for i in 7:
		var z := 0.149-i * 0.027
		rod(steel, Vector3(-0.027, 0.071, z), Vector3(0.027, 0.071, z), 0.012, BRASS, 10)

# One immutable two-surface mesh per registry slot. The parent is the hand socket.
static var world_meshes := {}
static var disc_meshes := {}

# Puts this gun in a fighter's hand (the node Fighter.build calls "gun"), in place of the carbine.
static func hold(socket: Node3D, kind: int) -> void:
	if socket == null or socket.get_meta("holding", -1) == kind or kind < 0 or kind >= MUZZLES.size():
		return
	socket.set_meta("holding", kind)
	for child in socket.get_children():
		if child.name == "Weapon":
			socket.remove_child(child)
			child.queue_free()
		elif child is GeometryInstance3D:
			child.visible = false
	build_world(socket, kind)

# The blade alone, about its own centre: what the disc guns throw.
static func disc_mesh(kind: int) -> ArrayMesh:
	if not disc_meshes.has(kind):
		var kit = new()
		kit.world = true
		kit.world_finish = clean(0.22, 0.52)
		kit._disc(kind, EXTRA_COLOURS[kind - 5], Vector3.ZERO)
		disc_meshes[kind] = kit._commit()
	return disc_meshes[kind]

func _commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for material in tools:
		var tool: SurfaceTool = tools[material]
		tool.index()
		tool.set_material(material)
		tool.commit(mesh)
	return mesh

static func build_world(parent: Node3D, kind: int) -> Marker3D:
	assert(kind >= 0 and kind < MUZZLES.size())
	if not world_meshes.has(kind):
		var kit = new()
		kit.world = true
		kit.world_finish = clean(0.22, 0.52)
		if kind == 0:
			kit.rifle(null, surface("steel"))
		elif kind == 4:
			kit.laser(null)
		elif kind == CANNON_KIND:
			kit.cannon(null)
		elif kind < 5 or kind == 14:
			kit._compact(kind)
		else:
			kit.extra(null, kind)
		world_meshes[kind] = kit._commit()
	var body := MeshInstance3D.new()
	body.name = "Weapon"
	body.mesh = world_meshes[kind]
	body.position = Vector3(0, 0.124, -0.194)
	parent.add_child(body)
	var marker := Marker3D.new()
	marker.name = "Muzzle"
	marker.position = MUZZLES[kind]
	body.add_child(marker)
	return marker

func _compact(kind: int) -> void:
	var steel := surface("steel")
	var metal := surface("metal")
	var light := surface("lamp")
	var y: float = MUZZLES[kind].y
	grip(-0.058, 0.164, surface("grip"), RUBBER)
	match kind:
		1:
			tube(metal, y, 0.074, -0.51, 0.07, OLIVE)
			for z in [-0.08, -0.25, -0.47]:
				tube(steel, y, z, z-0.05, 0.084, BLUED)
			block(metal, Vector3(0, -0.057, 0.082), Vector3(0.09, 0.086, 0.45), SOOT)
			block(metal, Vector3(0, 0.093, -0.05), Vector3(0.044, 0.048, 0.2), PARKER)
			tube(light, y, -0.424, -0.445, 0.073, Color.ORANGE)
		2, 3, 4:
			var paint: Color = [BLUED, OXIDE, TAN][kind-2]
			plate(metal, [Vector2(0.33, -0.1), Vector2(0.33, 0.015), Vector2(0.15, 0.065),
				Vector2(-0.11, 0.065), Vector2(-0.15, -0.06), Vector2(0.19, -0.065)], 0.095, paint)
			tube(steel, y, -0.1, MUZZLES[kind].z, 0.02 if kind == 3 else 0.045, BLUED)
			if kind == 2:
				tube(metal, -0.043, -0.11, -0.46, 0.033, OXIDE)
				for i in 5:
					var z := 0.12-i * 0.044
					rod(steel, Vector3(-0.055, -0.04, z), Vector3(-0.055, 0.04, z), 0.018, BRASS)
				tube(light, y, -0.46, -0.48, 0.05, Color.ORANGE_RED)
			elif kind == 3:
				tube(metal, 0.103, 0.13, -0.21, 0.042, SOOT)
				tube(light, 0.103, -0.19, -0.22, 0.048, Color.MEDIUM_PURPLE)
				tube(metal, y, -0.72, -0.82, 0.033, SOOT)
				block(metal, Vector3(0, -0.09, -0.065), Vector3(0.055, 0.08, 0.09), SOOT)
			else:
				for i in 5:
					var z := -0.17-i * 0.073
					tube(metal, y, z, z-0.03, 0.066, SOOT)
					tube(light, y, z-0.03, z-0.042, 0.058, Color.LIME_GREEN)
				tube(metal, -0.093, 0.01, -0.13, 0.036, OXIDE)
		14:
			lathe(metal, Vector3(0, 0, 0.26), [Vector2(0, 0.047), Vector2(0.08, 0.078), Vector2(0.36, 0.055)], Color.WHITE)
			tube(metal, 0, 0.1, 0.05, 0.079, SOOT)
			tube(light, 0, -0.095, -0.25, 0.042, Color.DEEP_SKY_BLUE)
			for i in 3:
				var out := Vector3(sin(TAU * i/3), cos(TAU * i/3), 0)
				var knee := out * 0.08 + ALONG * 0.22
				rod(steel, out * 0.045+ALONG * 0.085, knee, 0.014, BLUED)
				rod(steel, knee, out * 0.036+ALONG * 0.322, 0.012, BARE)

func extra(parent: Node3D, kind: int) -> void:
	if not world:
		parent.position = Vector3(-0.026, 0, -0.076)
	var light: Color = EXTRA_COLOURS[kind-5]
	match kind:
		5: nailgun(parent, light)
		6, 15: _drivers(parent, kind, light)
		7, 9, 18, 19, 20: _projector(parent, kind, light)
		8, 11, 13: _ordnance(parent, kind, light)
		10, 12: _blade(parent, kind, light)
		16: _pump(parent, light)
		17: _torch(parent, light)

func _drivers(parent: Node3D, kind: int, light: Color) -> void:
	var steel := surface("steel")
	var metal := surface("metal")
	if kind == 6:
		# Four rotating barrels locked together by three spiders.
		for x in [-0.029, 0.029]:
			for y in [-0.029, 0.029]:
				tube(steel, y, -0.05, -0.48, 0.016, BLUED, x)
				tube(metal, y, -0.44, -0.47, 0.021, BARE, x)
		for z in [-0.114, -0.25, -0.402]:
			tube(metal, 0, z, z-0.028, 0.062, SOOT)
			tube(steel, 0, z-0.006, z-0.012, 0.064, BRASS)
		_action(parent, Vector3.ZERO, 0.11, Vector3.BACK * PI * 0.5)
		_chassis(OLIVE, light)
		plate(metal, [Vector2(0.15, 0.05), Vector2(0.12, 0.107), Vector2(-0.021, 0.107),
			Vector2(-0.061, 0.044)], 0.074, TAN)
		rail(0.11, 0.12, -0.02, SOOT)
	else:
		for x in [-0.043, 0.043]:
			tube(steel, 0.02, -0.06, -0.62, 0.022, BARE, x)
			tube(metal, 0.02, -0.54, -0.608, 0.033, BLUED, x)
			for i in 4:
				var z := -0.13-i * 0.085
				tube(metal, 0.02, z, z-0.05, 0.035, SOOT, x)
				tube(steel, 0.02, z, z-0.009, 0.036, BRASS, x)
		# The carriage bridges the tubes behind their fixed muzzle brakes.
		block(metal, Vector3(0, 0.02, -0.474), Vector3(0.157, 0.072, 0.055), BLUED)
		_action(parent, Vector3.BACK * 0.047, 0.32)
		_chassis(Color(0.31, 0.36, 0.43), light, 0.15, 0.069)
		for x in [-0.042, 0.042]:
			tube(steel, 0.067, 0.19, -0.08, 0.028, BLUED, x)
			tube(surface("lamp"), 0.067, 0.193, 0.187, 0.018, light, x)
		rail(0.072, 0.16, -0.04)

func _projector(parent: Node3D, kind: int, light: Color) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	var glow := surface("lamp")
	var ceramic := Color(0.82, 0.89, 0.92)
	var y: float = MUZZLES[kind].y
	var paint := BLUED
	match kind:
		7: # Violet arc chamber under an open cage.
			for i in 4:
				var z := -0.146-i * 0.08
				tube(steel, y, z, z-0.016, 0.041, COPPER)
			_action(parent, Vector3.BACK * 0.04, 0.26)
			tube(glow, y, -0.06, -0.432, 0.024, light)
			for x in [-0.048, 0.048]:
				tube(steel, y, -0.046, -0.47, 0.01, BARE, x)
				rod(steel, Vector3(x, y, -0.47), Vector3(x * 0.44, y, -0.58), 0.009, BARE)
				tube(metal, y, -0.44, -0.48, 0.017, SOOT, x)
			tube(metal, y, -0.41, -0.45, 0.053, BLUED)
		9: # Sliding shroud over a large plasma bottle.
			for i in 4:
				var z := -0.145-i * 0.089
				tube(metal, y, z, z-0.055, 0.087, OLIVE)
				tube(steel, y, z, z-0.012, 0.09, BARE)
			_action(parent, Vector3.BACK * 0.044, 0.65)
			tube(glow, y, -0.054, -0.55, 0.058, light.darkened(0.18))
			tube(steel, y, -0.463, -0.54, 0.078, BLUED)
			for x in [-0.071, 0.071]:
				tube(steel, y, -0.038, -0.508, 0.012, BLUED, x)
			paint = OLIVE
		18: # Alternating insulators and copper windings.
			for i in 3:
				var z := -0.14-i * 0.111
				tube(metal, y, z, z-0.052, 0.061, ceramic)
				for j in 3:
					tube(steel, y, z-j * 0.016, z-j * 0.016-0.012, 0.066, COPPER)
			_action(parent, Vector3.BACK * 0.031, 0.17)
			for x in [-0.049, 0.049]:
				var tip := Vector3(x * 1.34, y, -0.5)
				rod(steel, Vector3(x, y, -0.036), tip, 0.012, BARE)
				rod(glow, tip+Vector3.BACK * 0.02, tip+ALONG * 0.02, 0.019, light)
			tube(steel, y, -0.064, -0.415, 0.027, BLUED)
			paint = PARKER
		19: # A dished collector with a small lens on its axis.
			lathe(steel, Vector3(0, y, -0.14), [Vector2(0, 0.045), Vector2(0.04, 0.104),
				Vector2(0.065, 0.121), Vector2(0.072, 0.112), Vector2(0.06, 0.072)], BARE)
			tube(metal, y, -0.19, -0.203, 0.122, OLIVE)
			_action(parent, Vector3.BACK * 0.042, 0.44)
			tube(steel, y, -0.045, -0.23, 0.041, BRASS)
			for x in [-0.048, 0.048]:
				tube(metal, 0.052, 0.147, -0.092, 0.016, SOOT, x)
				tube(glow, 0.052, 0.151, 0.145, 0.01, light, x)
			tube(glow, y, -0.226, -0.24, 0.032, light)
			paint = Color(0.27, 0.61, 0.5)
		20: # Frost jacket and swept heat exchanger vanes.
			for x in [-0.064, 0.064]:
				for i in 5:
					var z := -0.12-i * 0.031
					plate(metal, [Vector2(z, -0.04), Vector2(z+0.018, 0.07),
						Vector2(z+0.003, 0.07), Vector2(z-0.013, -0.04)], 0.071, ceramic, x, 0.003)
			_action(parent, Vector3.BACK * 0.036, 0.38)
			tube(steel, y, -0.053, -0.36, 0.047, BLUED)
			tube(glow, y, -0.34, -0.42, 0.023, light)
			tube(metal, y, -0.374, -0.404, 0.038, ceramic)
			paint = ceramic
	var heavy := kind == 9 or kind == 20
	_chassis(paint, light, 0.158 if heavy else 0.116)
	# Replaceable cell. The jacket leaves a strip of the core exposed.
	var r := 0.044 if heavy else 0.03
	tube(glow, 0.056, 0.184, -0.028, r * 0.88, light)
	for z in [0.144, 0.061, -0.021]:
		tube(steel, 0.056, z+0.029, z-0.016, r, BLUED)
	tube(metal, 0.056, 0.204, 0.175, r * 1.06, paint)
	tube(steel, 0.056, 0.211, 0.201, r * 0.71, BARE)
	tube(glow, 0.056, 0.214, 0.21, r * 0.43, light)
	if not world:
		for x in [-r, r]:
			tube(steel, 0.062, 0.18, -0.04, 0.005, BARE, x)

func _ordnance(parent: Node3D, kind: int, light: Color) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	match kind:
		8:
			var pivot := Vector3(0, -0.032, -0.176)
			tube(metal, -0.032, -0.09, -0.254, 0.074, OXIDE)
			for i in 6:
				var offset := Vector3(sin(TAU * i/6), cos(TAU * i/6), 0)*0.071
				tube(steel, offset.y-0.032, -0.096, -0.25, 0.031, BLUED, offset.x)
				tube(metal, offset.y-0.032, -0.115, -0.142, 0.0325, BRASS, offset.x)
			_action(parent, Vector3.ZERO, 0.38, Vector3.BACK * TAU/6, pivot)
			_chassis(OLIVE, light)
			tube(metal, 0.02, -0.244, -0.484, 0.049, OLIVE)
			muzzle(0.02, -0.454, -0.52, 0.061, 0.042)
			block(steel, Vector3(0, 0.077, -0.112), Vector3(0.033, 0.021, 0.39), BLUED)
			for z in [0.064, -0.288]:
				block(steel, Vector3(0, 0.054, z), Vector3(0.041, 0.04, 0.024), BLUED)
			lamp(Vector3(0, 0.092, 0.066), Vector3(0.021, 0.01, 0.018), light)
		11:
			for i in 3:
				var z := 0.127-i * 0.12
				tube(metal, 0.076, z+0.039, z-0.039, 0.038, SOOT)
				tube(steel, 0.076, z+0.018, z-0.018, 0.04, BRASS)
				lamp(Vector3(0, 0.116, z), Vector3(0.023, 0.009, 0.023), light)
			_action(parent, ALONG * 0.037, 0.31)
			_chassis(TAN, light)
			tube(metal, 0.02, -0.046, -0.37, 0.043, TAN)
			muzzle(0.02, -0.34, -0.42, 0.063, 0.04)
			for x in [-0.032, 0.032]:
				tube(steel, 0.058, 0.188, -0.222, 0.008, BARE, x)
		13:
			lathe(steel, Vector3(0, 0.02, -0.122), [Vector2(0, 0.056), Vector2(0.072, 0.067),
				Vector2(0.13, 0.109), Vector2(0.17, 0.118), Vector2(0.19, 0.108), Vector2(0.16, 0.093)], BLUED)
			tube(metal, 0.02, -0.264, -0.282, 0.118, BRASS)
			for i in 8:
				var radial := Vector3(sin(TAU * i/8), cos(TAU * i/8), 0)
				rod(steel, Vector3(0, 0.02, -0.155)+radial * 0.056,
					Vector3(0, 0.02, -0.267)+radial * 0.113, 0.007, BRASS, 8)
			_action(parent, Vector3.BACK * 0.055, 0.46)
			_chassis(OLIVE, light, 0.147)
			tube(metal, 0.02, -0.048, -0.191, 0.056, SOOT)
			tube(surface("lamp"), 0.02, -0.272, -0.32, 0.078, light)
			for x in [-0.064, 0.064]:
				tube(steel, 0.045, 0.172, -0.159, 0.015, BARE, x)
				tube(metal, 0.045, 0.136, 0.007, 0.022, BLUED, x)
			rail(0.062, 0.192, -0.017)

func _disc(kind: int, light: Color, hub: Vector3) -> void:
	var steel := surface("steel")
	var metal := surface("metal")
	var saw := kind == 10
	var count := 16 if saw else 4
	var radius := 0.147 if saw else 0.047
	rod(metal, hub-Vector3.UP * 0.006, hub+Vector3.UP * 0.006, radius, BLUED, 24)
	# Swept teeth with an exposed cutting bevel.
	for i in count:
		var a := TAU * i/count
		var out := Vector3(cos(a), 0, sin(a))
		var tangent := out.cross(Vector3.UP)
		var heel := hub+out * radius * 0.86
		var tip := hub+out*(0.174 if saw else 0.15)+tangent * 0.038
		var left := heel-tangent * 0.026
		var right := heel+tangent * 0.025
		var edge := tip-tangent * 0.022-out * 0.035
		var up := Vector3.UP * 0.005
		_quad(steel, left+up, right+up, tip, edge, Vector3.UP, BARE)
		_quad(steel, left-up, right-up, tip, edge, Vector3.DOWN, BARE)
		_quad(steel, right-up, right+up, tip, tip, tangent, PARKER)
		_quad(steel, left-up, left+up, edge, edge, -tangent, BARE)
	for i in 4:
		var a := TAU * i/4
		var key := hub+Vector3(sin(a)*0.031, 0.017, cos(a)*0.031)
		rod(metal, key, key+Vector3.UP * 0.004, 0.005, SOOT, 6)
	rod(steel, hub, hub+Vector3.UP * 0.017, 0.037, BRASS)
	rod(surface("lamp"), hub+Vector3.UP * 0.016, hub+Vector3.UP * 0.02, 0.025, light)

func _blade(parent: Node3D, kind: int, light: Color) -> void:
	var steel := surface("steel")
	var metal := surface("metal")
	var saw := kind == 10
	var hub := Vector3(0, 0.03, -0.219)
	_disc(kind, light, hub)
	_action(parent, Vector3.ZERO, 0.5 if saw else 0.29, Vector3.UP * TAU, hub)
	_chassis(OXIDE if saw else BLUED, light)
	plate(metal, [Vector2(-0.045, -0.045), Vector2(-0.32, -0.019), Vector2(-0.32, 0.01),
		Vector2(-0.06, 0.01)], 0.154 if saw else 0.07, SOOT)
	rod(steel, hub-Vector3.UP * 0.04, hub, 0.027, BLUED)
	if saw:
		for x in [-0.092, 0.092]:
			plate(metal, [Vector2(-0.053, 0.059), Vector2(-0.058, 0.075),
				Vector2(-0.34, 0.069), Vector2(-0.373, 0.049), Vector2(-0.11, 0.049)], 0.042, OXIDE, x)
			rod(steel, Vector3(x * 0.42, 0.03, 0), Vector3(x, 0.065, -0.082), 0.016, BLUED)
	else:
		rail(0.062, 0.18, 0.0)

func _pump(parent: Node3D, light: Color) -> void:
	var wood := surface("wood")
	var steel := surface("steel")
	tube(wood, -0.039, -0.224, -0.425, 0.036, WALNUT)
	for i in 7:
		var z := -0.24-i * 0.027
		tube(wood, -0.039, z, z-0.015, 0.041, WALNUT.darkened(0.25))
	_action(parent, Vector3.BACK * 0.111, 0.57)
	_chassis(BLUED, light, 0.087)
	tube(steel, 0.03, -0.053, -0.558, 0.024, BLUED)
	tube(steel, -0.039, -0.05, -0.47, 0.018, BARE)
	muzzle(0.03, -0.546, -0.6, 0.029, 0.016)
	block(steel, Vector3(0, -0.013, -0.448), Vector3(0.034, 0.097, 0.023), BLUED)
	plate(wood, [Vector2(0.195, -0.01), Vector2(0.216, 0.056), Vector2(0.329, 0.027),
		Vector2(0.342, -0.084), Vector2(0.28, -0.065)], 0.063, WALNUT)
	for x in [-0.014, 0.014]:
		block(steel, Vector3(x, 0.064, 0.104), Vector3(0.013, 0.024, 0.037), SOOT)
		lamp(Vector3(x, 0.074, 0.116), Vector3(0.007, 0.006, 0.008), light)
	for x in [-0.044, 0.044]:
		plate(wood, [Vector2(0.145, -0.034), Vector2(0.193, 0.03), Vector2(0.019, 0.03),
			Vector2(-0.024, -0.034)], 0.012, WALNUT, x, 0.003)
	lamp(Vector3(0, 0.057, -0.532), Vector3(0.011, 0.008, 0.017), light)

func _torch(parent: Node3D, light: Color) -> void:
	var metal := surface("metal")
	var steel := surface("steel")
	tube(steel, 0.02, -0.365, -0.442, 0.036, BRASS)
	_action(parent, Vector3.BACK * 0.027, 0.1)
	_chassis(SOOT, light)
	lathe(metal, Vector3(0, 0.049, 0.22), [Vector2(0, 0.033), Vector2(0.025, 0.058),
		Vector2(0.216, 0.058), Vector2(0.253, 0.032)], Color(0.82, 0.28, 0.13))
	for z in [0.162, 0.049]:
		tube(steel, 0.049, z, z-0.019, 0.061, BLUED)
	tube(steel, 0.049, 0.238, 0.21, 0.024, BRASS)
	tube(steel, 0.02, -0.045, -0.488, 0.023, BLUED)
	muzzle(0.02, -0.468, -0.56, 0.042, 0.023, OXIDE)
	tube(surface("lamp"), 0.02, -0.544, -0.575, 0.019, light)
	var hose := [Vector3(-0.03, 0.053, 0.172), Vector3(-0.083, 0.035, 0.1),
		Vector3(-0.073, -0.016, -0.087), Vector3(-0.021, 0.006, -0.393)]
	for i in 3:
		rod(steel, hose[i], hose[i+1], 0.01, COPPER)

func portal(parent: Node3D) -> void:
	var steel := surface("steel")
	for i in 6:
		var a := TAU * i/6
		tube(steel, 0.061 * cos(a), -0.085, -0.126, 0.009, BRASS, 0.061 * sin(a))
	_action(parent, Vector3.ZERO, 0.36, Vector3.BACK * TAU/6)
	parent.position.z = -0.072
	for z in [0.202, 0.115, -0.038]:
		var r := 0.071 if z > 0 else 0.062
		tube(steel, 0, z, z-0.013, r+0.004, BLUED)
	tube(steel, 0, 0.275, 0.253, 0.04, BARE)
	tube(surface("grip"), 0, 0.279, 0.274, 0.029, SOOT)
