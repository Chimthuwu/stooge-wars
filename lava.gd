extends RefCounted
# Molten rock: how it looks, where it is, and what it costs to stand in it.

const DeadhallLevel = preload("res://deadhall_level.gd")
const Builder = preload("res://arena_builder.gd")

const DAMAGE := 12
const TICK := 0.4
const FIRST_DELAY := 0.08  # short, so even a quick dash through singes you
const FOUNDRY_LINES := 32.0  # the channels run at plus and minus this
const FOUNDRY_HALF_WIDTH := 1.6  # of the trough, at floor level
const FOUNDRY_HALF_LENGTH := 48.0
const FOUNDRY_HALF_FLOOR := 52.0
const TROUGH_DEPTH := 0.5
const TROUGH_SLOPE := 0.65  # run of the sloping sides: shallow enough to walk out of
const TROUGH_SURFACE := -0.3
# Feet this low, this near the centre line, are in the molten part (the sides above it are safe).
const BURN_Y := -0.17
const BURN_HALF_WIDTH := 1.35

# What a piece of geometry is, passed to the shader in UV2.x.
const MOLTEN := 0.0
const BANK := 1.0
const COPING := 2.0

const CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled;

// R: distance to the nearest crack between plates, G: which plate, B and A: soft noise.
uniform sampler2D plates : filter_linear_mipmap, repeat_enable;

varying vec3 at;
varying float kind;
varying vec2 flow;  // x: 0 runs along x, 1 along z. y: how fast.

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// One slow bubble per cell: swells, then bursts into a spreading ring.
vec3 bubble(vec2 p, float t) {
	vec2 cell = floor(p / 1.3);
	float r = hash(cell);
	float age = fract(t * (0.16 + 0.22 * r) + r * 7.0);
	vec2 centre = (cell + 0.32 + 0.36 * vec2(hash(cell + 3.1), hash(cell + 8.7))) * 1.3;
	float d = length(p - centre);
	if (r < 0.45) return vec3(0.0);
	if (age < 0.8) {
		float size = 0.32 * smoothstep(0.0, 0.8, age);
		float dome = max(0.0, 1.0 - d * d / max(size * size, 0.0001));
		float rim = smoothstep(0.35, 0.0, abs(d - size * 0.85) / max(size, 0.01)) * step(0.02, size);
		return vec3(dome * size * 0.6, rim * smoothstep(0.2, 0.7, age), dome * age);
	}
	float burst = (age - 0.8) / 0.2;
	float ring = smoothstep(0.09, 0.0, abs(d - mix(0.27, 0.46, burst))) * (1.0 - burst);
	float splash = smoothstep(0.3, 0.0, d) * (1.0 - smoothstep(0.0, 0.5, burst));
	return vec3(0.0, ring, splash);
}

vec3 ramp(float h) {
	vec3 c = mix(vec3(0.04, 0.03, 0.032), vec3(0.24, 0.01, 0.005), smoothstep(0.08, 0.34, h));
	c = mix(c, vec3(0.78, 0.045, 0.0), smoothstep(0.34, 0.56, h));
	c = mix(c, vec3(1.15, 0.3, 0.008), smoothstep(0.56, 0.78, h));
	c = mix(c, vec3(1.45, 0.78, 0.17), smoothstep(0.78, 0.93, h));
	return mix(c, vec3(1.8, 1.5, 0.9), smoothstep(0.93, 1.08, h));
}

// How hot the surface is at p (metres), drifting by `drift`.
float surface(vec2 p, vec2 drift, float t) {
	vec2 q = (p - drift) / 7.5;
	vec4 soft = texture(plates, q * 0.43 + vec2(t * 0.004, -t * 0.003));
	vec2 warped = q + (soft.ba - 0.5) * 0.2;
	vec4 plate = texture(plates, warped, -0.8);
	float grain = texture(plates, q * 3.3 + soft.ab, -0.5).b;
	float edge = plate.r + (grain - 0.5) * 0.09;
	// Slow convection: patches where the crust has broken up into open melt.
	float open_melt = smoothstep(0.41, 0.6, texture(plates, p * 0.019 + vec2(-t * 0.006, t * 0.004)).a * 0.6 + soft.b * 0.4);
	float width = 0.1 + 0.22 * open_melt + 0.06 * soft.a;
	float fissure = 1.0 - smoothstep(0.0, width, edge);
	float halo = exp(-max(edge, 0.0) * 4.0);
	float heat = fissure * (0.7 + 0.38 * soft.a) + halo * 0.4;
	// Each plate has cooled by a different amount.
	heat += smoothstep(0.62, 1.0, plate.g) * 0.2 * grain + (grain - 0.5) * 0.1;
	float churn = texture(plates, warped * 2.1 + vec2(t * 0.02, t * 0.013)).a;
	return mix(heat, max(heat, 0.42 + churn * 0.75 - plate.g * 0.2), open_melt);
}

void vertex() {
	kind = UV2.x;
	flow = COLOR.rg;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind < 0.5 && NORMAL.y > 0.5) {
		float swell = sin(at.x * 2.1 + TIME * 0.9) * sin(at.z * 1.7 - TIME * 0.7) * 0.025;
		VERTEX.y += swell + bubble(at.xz, TIME).x;
	}
}

void fragment() {
	float t = TIME;
	float pulse = 0.9 + 0.1 * sin(t * 1.3 + at.x * 0.31 + at.z * 0.23);
	if (kind < 0.5) {
		vec2 p = at.xz + vec2(at.y * 0.7);
		float speed = 0.32 * flow.y;
		float heat = 0.0;
		if (flow.x < 0.999) heat = surface(p, vec2(sign(at.z) * -speed * t, 0.0), t);
		if (flow.x > 0.001) heat = mix(heat, surface(p, vec2(0.0, sign(at.x) * speed * t), t), flow.x);
		vec3 b = bubble(at.xz, t);
		heat += b.y * 0.5 + b.z * 0.6;
		// Ash and ridges on the cooled skin, so the dark parts are rock and not just black.
		vec2 carried = p - mix(vec2(-sign(at.z), 0.0), vec2(0.0, sign(at.x)), step(0.5, flow.x)) * speed * t;
		float ash = texture(plates, carried * 0.55).b;
		float ridge = texture(plates, carried * 0.31 + ash * 0.12).r;
		vec3 skin = vec3(0.07, 0.058, 0.06) * smoothstep(0.35, 0.75, ash) * (0.4 + ridge);
		ALBEDO = ramp(heat * pulse) + skin * (1.0 - smoothstep(0.1, 0.4, heat));
	} else {
		// Rock. UV: metres along the edge, and 0 (hot side) to 1 (far side).
		vec4 coarse = texture(plates, vec2(UV.x / 5.0, (at.y + UV.y * 0.5) / 3.0));
		float grain = texture(plates, vec2(at.x + at.y, at.z - at.y) / 2.3).b;
		vec3 rock = vec3(0.075, 0.062, 0.058) * (0.45 + 1.1 * grain) * (0.75 + 0.5 * coarse.g);
		float glow;
		if (kind < 1.5) {
			float above = UV.y;  // metres above the melt
			glow = exp(-max(above, 0.0) * 5.5) * 0.75 + exp(-max(above, 0.0) * 1.1) * 0.19;
			float broken = texture(plates, vec2(UV.x / 2.3 + grain * 0.3, at.y / 1.1 + grain * 0.2)).r;
			float vein = (1.0 - smoothstep(0.0, 0.06, broken)) * smoothstep(0.45, 0.7, coarse.a) * exp(-max(above, 0.0) * 2.0);
			rock *= smoothstep(0.0, 0.1, broken) * 0.5 + 0.5;
			ALBEDO = rock + ramp(0.3 + glow * 0.45) * glow * pulse + ramp(0.72) * vein * 0.7 * pulse;
		} else {
			// Cut blocks along the rim, scorched and lit from the melt side.
			float block = fract(UV.x / 1.1 + hash(vec2(floor(at.y * 3.0), 1.0)) * 0.1);
			float joint = smoothstep(0.0, 0.025, block) * smoothstep(1.0, 0.975, block);
			rock *= (0.9 + 0.7 * hash(vec2(floor(UV.x / 1.1), floor((at.x + at.z) / 9.0)))) * (0.35 + 0.65 * joint);
			glow = exp(-UV.y * 5.0) * (0.55 + 0.45 * coarse.a);
			ALBEDO = rock * 1.25 + vec3(0.62, 0.09, 0.008) * glow * pulse * (1.6 - joint * 0.9);
		}
	}
}
"""

static func contains(arena: int, pos: Vector3) -> bool:
	if arena == 4:
		return DeadhallLevel.in_lava(pos)
	# Deck 16: the main slime pool, the northwest flak pool and the southeast pool.
	if arena == 8:
		if pos.y >= -1.0:
			return false
		if absf(pos.x) < 12.0 and absf(pos.z) < 7.0:
			return true
		if pos.x > 28.0 and pos.x < 36.0 and pos.z > 16.0 and pos.z < 24.0:
			return true
		return pos.x < -30.0 and pos.x > -36.0 and pos.z < -22.0 and pos.z > -26.0
	# Phobos has no hazard floor: falling off the station is handled by the void kill.
	if arena != 1 or pos.y > BURN_Y:
		return false
	var across_x := absf(absf(pos.x) - FOUNDRY_LINES) < BURN_HALF_WIDTH and absf(pos.z) < FOUNDRY_HALF_LENGTH
	var across_z := absf(absf(pos.z) - FOUNDRY_LINES) < BURN_HALF_WIDTH and absf(pos.x) < FOUNDRY_HALF_LENGTH
	return across_x or across_z

static var molten_material: ShaderMaterial

# One for the whole game, so its shader is only ever built once.
static func material() -> ShaderMaterial:
	if not molten_material:
		var shader := Shader.new()
		shader.code = CODE
		molten_material = ShaderMaterial.new()
		molten_material.shader = shader
		molten_material.set_shader_parameter("plates", _plate_texture())
	return molten_material

# A tiling picture of cracked plates, so the shader only has to look things up.
static func _plate_texture() -> ImageTexture:
	const SIZE := 256
	const CELLS := 5
	var points: Array[Vector2] = []
	var shades: Array[float] = []
	var random := RandomNumberGenerator.new()
	random.seed = 661
	for y in CELLS:
		for x in CELLS:
			points.append(Vector2(x, y) + Vector2(random.randf_range(0.08, 0.92), random.randf_range(0.08, 0.92)))
			shades.append(random.randf())
	var soft: Array[Image] = []
	for seed_value in [7, 91]:
		var noise := FastNoiseLite.new()
		noise.seed = seed_value
		noise.frequency = 0.022
		noise.fractal_octaves = 4
		soft.append(noise.get_seamless_image(SIZE, SIZE))
	var data := PackedByteArray()
	data.resize(SIZE * SIZE * 4)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x, y) * float(CELLS) / SIZE
			var home := Vector2i(p)
			var first := 9.0
			var second := 9.0
			var shade := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var cx := home.x + dx
					var cy := home.y + dy
					var index := posmod(cy, CELLS) * CELLS + posmod(cx, CELLS)
					var point := points[index] + Vector2(cx - posmod(cx, CELLS), cy - posmod(cy, CELLS))
					var d := p.distance_to(point)
					if d < first:
						second = first
						first = d
						shade = shades[index]
					elif d < second:
						second = d
			var at := (y * SIZE + x) * 4
			data[at] = int(clampf(second - first, 0.0, 1.0) * 255.0)
			data[at + 1] = int(shade * 255.0)
			data[at + 2] = int(soft[0].get_pixel(x, y).r * 255.0)
			data[at + 3] = int(soft[1].get_pixel(x, y).r * 255.0)
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, data)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# Replaces the flat lava in a freshly built arena, and cuts the foundry's troughs.
static func dress(root: Node3D, arena: int, flat: Material) -> void:
	if arena != 1 and arena != 4:
		return
	var molten := material()
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override == flat:
			mesh.material_override = molten
	if arena == 1:
		_foundry(root)
	else:
		_pit(root)

# --- Reactor Foundry: troughs cut into the floor ---

# How far below the floor the trough running along one line is: 0 to 1.
static func _cut(across: float, along: float) -> float:
	var side := clampf((FOUNDRY_HALF_WIDTH - absf(absf(across) - FOUNDRY_LINES)) / TROUGH_SLOPE, 0.0, 1.0)
	return minf(side, clampf((FOUNDRY_HALF_LENGTH - absf(along)) / TROUGH_SLOPE, 0.0, 1.0))

static func _height(x: float, z: float) -> float:
	return -TROUGH_DEPTH * maxf(_cut(x, z), _cut(z, x))

static func _foundry(root: Node3D) -> void:
	var marks: Array[float] = [-FOUNDRY_HALF_FLOOR, -26.0, 0.0, 26.0, FOUNDRY_HALF_FLOOR]
	for sign_x in [-1.0, 1.0]:
		for offset in [-FOUNDRY_HALF_WIDTH, -FOUNDRY_HALF_WIDTH + TROUGH_SLOPE, FOUNDRY_HALF_WIDTH - TROUGH_SLOPE, FOUNDRY_HALF_WIDTH]:
			marks.append(sign_x * FOUNDRY_LINES + offset)
		marks.append(sign_x * FOUNDRY_HALF_LENGTH)
		marks.append(sign_x * (FOUNDRY_HALF_LENGTH - TROUGH_SLOPE))
	marks.sort()
	# The floor is in tiles, so each only has to be lit by the lamps near it.
	var tiles: Dictionary = {}
	var banks := _surface_tool()
	var faces := PackedVector3Array()
	for i in marks.size() - 1:
		for j in marks.size() - 1:
			var x0 := marks[i]
			var x1 := marks[i + 1]
			var z0 := marks[j]
			var z1 := marks[j + 1]
			var corners: Array[Vector3] = []
			for c in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]:
				corners.append(Vector3(c.x, _height(c.x, c.y), c.y))
			# Split each square along whichever diagonal follows the crease.
			var middle := _height((x0 + x1) * 0.5, (z0 + z1) * 0.5)
			var order := [0, 1, 2, 0, 2, 3]
			if absf((corners[1].y + corners[3].y) * 0.5 - middle) < absf((corners[0].y + corners[2].y) * 0.5 - middle):
				order = [0, 1, 3, 1, 2, 3]
			var sunk := corners.any(func(c: Vector3) -> bool: return c.y < -0.001)
			var tool: SurfaceTool = banks
			if not sunk:
				var key := Vector2i(floori((x0 + 52.0) / 26.0), floori((z0 + 52.0) / 26.0))
				if not tiles.has(key):
					tiles[key] = _surface_tool()
				tool = tiles[key]
			for k in range(0, 6, 3):
				var a := corners[order[k]]
				var b := corners[order[k + 1]]
				var c := corners[order[k + 2]]
				var normal := (c - a).cross(b - a).normalized()
				for v: Vector3 in [a, b, c]:
					faces.append(v)
					tool.set_normal(normal)
					tool.set_uv(Vector2(v.x + v.z, v.y - TROUGH_SURFACE))
					tool.set_uv2(Vector2(BANK, 0))
					tool.add_vertex(v)
	var body := StaticBody3D.new()
	body.name = "FoundryFloor"
	var skin := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	skin.shape = shape
	body.add_child(skin)
	# Solid underneath, so nothing fast slips through the skin.
	var under := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(104, 0.6, 104)
	under.shape = slab
	under.position.y = -TROUGH_DEPTH - 0.31
	body.add_child(under)
	root.add_child(body)
	var deck := Builder.palette_material("carbon")
	for key in tiles:
		_add_mesh(body, tiles[key], deck)
	_add_mesh(body, banks, material())

	var melt := _surface_tool()
	var coping := _surface_tool()
	var reach := FOUNDRY_HALF_LENGTH - 0.25
	var inner := FOUNDRY_LINES - FOUNDRY_HALF_WIDTH
	var outer := FOUNDRY_LINES + FOUNDRY_HALF_WIDTH
	# Stretches of a line between the other two, for what must not overlap at the crossings.
	var between := [Vector2(-FOUNDRY_HALF_LENGTH, -outer), Vector2(-inner, inner), Vector2(outer, FOUNDRY_HALF_LENGTH)]
	for side in [-1.0, 1.0]:
		var line: float = side * FOUNDRY_LINES
		# Channels along z take the crossings; those along x fill the gaps.
		_sheet(melt, Rect2(line - 1.35, -reach, 2.7, reach * 2.0), TROUGH_SURFACE, func(p: Vector2) -> Color:
			return Color(1.0 - smoothstep(0.3, 3.2, absf(absf(p.y) - FOUNDRY_LINES)), 1, 0))
		for span: Vector2 in [Vector2(-reach, -FOUNDRY_LINES - 1.35), Vector2(-FOUNDRY_LINES + 1.35, FOUNDRY_LINES - 1.35), Vector2(FOUNDRY_LINES + 1.35, reach)]:
			_sheet(melt, Rect2(span.x, line - 1.35, span.y - span.x, 2.7), TROUGH_SURFACE, func(p: Vector2) -> Color:
				return Color(1.0 - smoothstep(0.3, 3.2, absf(absf(p.x) - FOUNDRY_LINES)), 1, 0))
		for span: Vector2 in between:
			for edge in [-1.0, 1.0]:
				var lip: float = line + edge * FOUNDRY_HALF_WIDTH
				_rim(coping, Vector3(lip, 0, span.x), Vector3(lip, 0, span.y), Vector3(edge, 0, 0))
				_rim(coping, Vector3(span.x, 0, lip), Vector3(span.y, 0, lip), Vector3(0, 0, edge))
		for end in [-1.0, 1.0]:
			var far: float = end * FOUNDRY_HALF_LENGTH
			_rim(coping, Vector3(line - 1.6, 0, far), Vector3(line + 1.6, 0, far), Vector3(0, 0, end))
			_rim(coping, Vector3(far, 0, line - 1.6), Vector3(far, 0, line + 1.6), Vector3(end, 0, 0))
	_add_mesh(root, melt, material())
	_add_mesh(root, coping, material())

	for side in [-FOUNDRY_LINES, FOUNDRY_LINES]:
		_embers(root, Vector3(side, TROUGH_SURFACE, 0), Vector3(1.0, 0.05, 47), 130)
		_embers(root, Vector3(0, TROUGH_SURFACE, side), Vector3(47, 0.05, 1.0), 130)
		for along in [-15.0, 15.0]:
			_lamp(root, Vector3(side, 0.7, along), 10.0, 2.2)
			_lamp(root, Vector3(along, 0.7, side), 10.0, 2.2)

# --- Deadhall: the pit ---

static func _pit(root: Node3D) -> void:
	var rect: Rect2 = DeadhallLevel.LAVA_RECT
	var surface: float = DeadhallLevel.LAVA_SURFACE_Y
	var melt := _surface_tool()
	_sheet(melt, rect, surface, func(_p: Vector2) -> Color: return Color(0.5, 0, 0))
	_add_mesh(root, melt, material())
	var rock := _surface_tool()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var out := (a + b) * 0.5 - rect.get_center()
		var out3 := Vector3(signf(out.x) if absf(a.x - b.x) < 0.1 else 0.0, 0, signf(out.y) if absf(a.y - b.y) < 0.1 else 0.0)
		var from := Vector3(a.x, 0, a.y) - out3 * 0.02
		var to := Vector3(b.x, 0, b.y) - out3 * 0.02
		var length := from.distance_to(to)
		var low := Vector3(0, surface - 0.15, 0)
		_quad(rock, [from + low, to + low, to, from], [Vector2(0, -0.15), Vector2(length, -0.15), Vector2(length, -surface), Vector2(0, -surface)], BANK)
		_rim(rock, Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), out3)
	_add_mesh(root, rock, material())
	var middle := rect.get_center()
	_embers(root, Vector3(middle.x, surface, middle.y), Vector3(rect.size.x * 0.46, 0.05, rect.size.y * 0.46), 90)
	for offset in [-3.5, 3.5]:
		_lamp(root, Vector3(middle.x, surface + 1.1, middle.y + offset), 9.0, 1.8)

# --- Shared pieces ---

static func _surface_tool() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool

static func _add_mesh(parent: Node3D, tool: SurfaceTool, mat: Material) -> void:
	tool.generate_tangents()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

static func _quad(tool: SurfaceTool, points: Array, uvs: Array, what: float) -> void:
	var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	for i in [0, 1, 2, 0, 2, 3]:
		tool.set_color(Color.BLACK)
		tool.set_normal(normal)
		tool.set_uv(uvs[i])
		tool.set_uv2(Vector2(what, 0))
		tool.add_vertex(points[i])

# A flat stretch of melt, finely divided so it can heave and bubble.
static func _sheet(tool: SurfaceTool, rect: Rect2, y: float, flow: Callable) -> void:
	var nx := maxi(1, ceili(rect.size.x / 0.4))
	var nz := maxi(1, ceili(rect.size.y / 0.4))
	for i in nx:
		for j in nz:
			for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var p := rect.position + rect.size * Vector2(float(i + corner.x) / nx, float(j + corner.y) / nz)
				tool.set_color(flow.call(p))
				tool.set_normal(Vector3.UP)
				tool.set_uv(p)
				tool.set_uv2(Vector2(MOLTEN, 0))
				tool.add_vertex(Vector3(p.x, y, p.y))

# A low course of stone along an edge. `out` points away from the melt. Only looks: nothing trips on it.
static func _rim(tool: SurfaceTool, from: Vector3, to: Vector3, out: Vector3) -> void:
	const WIDE := 0.45
	const HIGH := 0.07
	var up := Vector3(0, HIGH, 0)
	var along := from.x + from.z
	var far := along + from.distance_to(to)
	var back := out * WIDE
	_quad(tool, [from + up, to + up, to + back + up, from + back + up], [Vector2(along, 0.05), Vector2(far, 0.05), Vector2(far, 0.5), Vector2(along, 0.5)], COPING)
	_quad(tool, [from, to, to + up, from + up], [Vector2(along, 0), Vector2(far, 0), Vector2(far, 0.05), Vector2(along, 0.05)], COPING)
	_quad(tool, [from + back + up, to + back + up, to + back, from + back], [Vector2(along, 0.5), Vector2(far, 0.5), Vector2(far, 0.6), Vector2(along, 0.6)], COPING)

static func _lamp(root: Node3D, at: Vector3, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.name = "LavaGlow"
	light.position = at
	light.light_color = Color(1.0, 0.27, 0.06)
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.2
	root.add_child(light)

static var ember_mesh: QuadMesh
static var smoke_mesh: QuadMesh

static func _particle_mesh(size: float, additive: bool) -> QuadMesh:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.35 if additive else 0.1, 1.0])
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 1.0 if additive else 0.6), Color(1, 1, 1, 0)])
	var dot := GradientTexture2D.new()
	dot.gradient = fade
	dot.width = 64
	dot.height = 64
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	mat.albedo_texture = dot
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	return quad

static func _emitter(root: Node3D, mesh: QuadMesh, at: Vector3, extents: Vector3, amount: int, life: float, colors: Array) -> CPUParticles3D:
	var cloud := CPUParticles3D.new()
	cloud.mesh = mesh
	cloud.position = at
	cloud.amount = maxi(1, amount)
	cloud.lifetime = life
	cloud.preprocess = life
	cloud.randomness = 1.0
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = extents
	cloud.direction = Vector3.UP
	var shades := Gradient.new()
	shades.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	shades.colors = PackedColorArray(colors)
	cloud.color_ramp = shades
	root.add_child(cloud)
	return cloud

# Sparks lifting off the melt, with a thin smoke hanging over it.
static func _embers(root: Node3D, at: Vector3, extents: Vector3, amount: int) -> void:
	if not ember_mesh:
		ember_mesh = _particle_mesh(0.065, true)
		smoke_mesh = _particle_mesh(1.6, false)
	var sparks := _emitter(root, ember_mesh, at, extents, amount, 2.8,
		[Color(1.0, 0.85, 0.45), Color(1.0, 0.42, 0.06), Color(0.7, 0.07, 0.01, 0.8), Color(0.2, 0.0, 0.0, 0.0)])
	sparks.spread = 28.0
	sparks.initial_velocity_min = 0.35
	sparks.initial_velocity_max = 1.5
	sparks.gravity = Vector3(0.12, 0.2, 0.08)
	sparks.scale_amount_min = 0.3
	sparks.scale_amount_max = 1.0
	var smoke := _emitter(root, smoke_mesh, at + Vector3(0, 0.5, 0), extents, amount / 4, 5.0,
		[Color(0.16, 0.04, 0.02, 0.0), Color(0.1, 0.045, 0.035, 0.22), Color(0.05, 0.045, 0.045, 0.16), Color(0.04, 0.04, 0.04, 0.0)])
	smoke.spread = 14.0
	smoke.initial_velocity_min = 0.2
	smoke.initial_velocity_max = 0.6
	smoke.gravity = Vector3(0.05, 0.05, 0.0)
	smoke.scale_amount_min = 0.5
	smoke.scale_amount_max = 1.3
