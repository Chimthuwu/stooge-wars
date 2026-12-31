extends RefCounted
# The vehicles of the platformer worlds: the city's own civilian cars (art/traffic), and trucks and
# buses built to stand beside them. One mesh each, nose along +x, wheels at y 0, so a whole road of
# them is a few instanced batches (sky/highways.gd) and one alone is a MeshInstance (city_vehicles.gd).
# The paint is the instance's custom data in a batch, or `coat` on a single one.

const SCALE := 0.74
# kind (0 car, 1 truck, 2 bus), model, picture, the picture's own bodywork colour (null: a livery, left alone), how often
const LIST := [
	[0, "sedan", "car5_green", Color8(44, 76, 72), 5], [0, "hatchback", "car", Color8(68, 92, 52), 4], [0, "minivan", "car4", Color8(36, 76, 132), 3],
	[0, "compact", "car3", Color8(36, 68, 60), 4], [0, "coupe", "car2", Color8(44, 44, 76), 4], [0, "van", "car8", null, 2],
	[0, "taxi", "car5_taxi", null, 3], [0, "van", "car8_mail", null, 2],
	[1, "box", "", null, 3], [1, "tank", "", null, 2], [1, "open", "", null, 2],
	[2, "single", "", null, 3], [2, "double", "", null, 2]]
const HALF := [2.6, 3.7, 5.4]       # half the length of each kind
const PAINTS := [Color(0.62, 0.07, 0.08), Color(0.05, 0.20, 0.52), Color(0.80, 0.78, 0.72), Color(0.06, 0.065, 0.08), Color(0.05, 0.42, 0.44), Color(0.78, 0.36, 0.06),
	Color(0.40, 0.12, 0.44), Color(0.72, 0.58, 0.12), Color(0.12, 0.36, 0.20), Color(0.66, 0.24, 0.38), Color(0.42, 0.45, 0.50), Color(0.32, 0.56, 0.72)]

const BODY := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin : source_color, filter_nearest_mipmap;
uniform bool pictured = false;
uniform bool repaint = false;
uniform vec3 body : source_color;
uniform vec3 coat = vec3(0.0);
varying vec3 paint;
void vertex() { paint = INSTANCE_CUSTOM.rgb + coat; }
void fragment() {
	float shiny = 0.0;
	if (pictured) {
		vec3 t = texture(skin, UV).rgb;
		vec3 c = t - vec3(dot(t, vec3(0.3333)));
		vec3 b = body - vec3(dot(body, vec3(0.3333)));
		float same = dot(c, b) / max(length(c) * length(b), 0.0001);
		float is_body = repaint ? smoothstep(0.80, 0.93, same) * smoothstep(0.10, 0.28, length(c) / max(dot(t, vec3(0.3333)), 0.002)) : 0.0;
		float shade = dot(t, vec3(0.3333)) / max(dot(body, vec3(0.3333)), 0.01);
		ALBEDO = mix(t, paint * clamp(shade, 0.0, 1.7), is_body);
		shiny = 0.6;
	} else {
		ALBEDO = mix(COLOR.rgb, COLOR.rgb * paint, COLOR.a);
		EMISSION = COLOR.rgb * UV2.x;
		shiny = 0.4 + 0.5 * UV2.y;
	}
	// The sky along the edges of it: a car is the shiniest thing on a road at dusk.
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	EMISSION += (ALBEDO * 0.7 + vec3(0.12, 0.11, 0.14)) * edge * shiny * 0.8;
	ROUGHNESS = mix(0.8, 0.28, shiny);
	SPECULAR = 0.5;
}
"""
const LIGHT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
void fragment() {
	float a;
	if (UV2.x > 0.5) a = pow(1.0 - UV.x, 1.6) * smoothstep(0.0, 0.08, UV.x) * (1.0 - UV.y * UV.y) * 0.32;
	else a = pow(max(0.0, 1.0 - length(UV)), 2.2) * (FRONT_FACING ? 1.0 : 0.0);
	ALBEDO = COLOR.rgb * a * smoothstep(420.0, 160.0, length(VERTEX));
}
"""

static var _made := {}

static func _shader(key: String, code: String) -> Shader:
	if not _made.has(key):
		var shader := Shader.new()
		shader.code = code
		_made[key] = shader
	return _made[key]

static func pick(rng: RandomNumberGenerator, kind: int) -> int:
	var all := 0
	for v in LIST: all += int(v[4]) if v[0] == kind else 0
	var roll := rng.randi() % all
	for i in LIST.size():
		if LIST[i][0] != kind: continue
		roll -= int(LIST[i][4])
		if roll < 0: return i
	return 0

static func first(kind: int) -> int:
	for i in LIST.size():
		if LIST[i][0] == kind: return i
	return 0

static func custom(colour: Color) -> Color:
	var c := colour.srgb_to_linear()
	return Color(c.r, c.g, c.b, 0.0)

static func size(which: int) -> Vector3:
	var box: AABB = (mesh(which).get_meta("box"))
	return box.size

# One by itself, its nose along -z.
static func single(which: int, colour: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(which)
	node.rotation.y = PI * 0.5
	var coat: ShaderMaterial = node.mesh.surface_get_material(0).duplicate()
	var c := custom(colour)
	coat.set_shader_parameter("coat", Vector3(c.r, c.g, c.b))
	node.set_surface_override_material(0, coat)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# `lit`: with its lamps on. A parked one has them off.
static func mesh(which: int, lit := true) -> ArrayMesh:
	var key := [which, lit]
	if _made.has(key): return _made[key]
	var spec: Array = LIST[which]
	var made := ArrayMesh.new()
	var skin := ShaderMaterial.new()
	skin.shader = _shader("body", BODY)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box: AABB
	if spec[0] == 0:
		var source: Mesh = load("res://art/traffic/%s.obj" % spec[1])
		var bounds := source.get_aabb()
		var mid := bounds.get_center()
		var place := Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3.ONE * SCALE), Vector3.ZERO) * Transform3D(Basis(), -Vector3(mid.x, bounds.position.y, mid.z))
		for s in source.get_surface_count(): tool.append_from(source, s, place)
		box = place * bounds
		skin.set_shader_parameter("pictured", true)
		skin.set_shader_parameter("skin", load("res://art/traffic/%s.png" % spec[2]))
		if spec[3] != null:
			skin.set_shader_parameter("repaint", true)
			skin.set_shader_parameter("body", spec[3])
	else:
		if spec[0] == 1: _truck(tool, spec[1])
		else: _bus(tool, spec[1] == "double")
		var tall: float = {"box": 3.3, "tank": 2.9, "open": 2.5, "single": 3.1, "double": 4.35}[spec[1]]
		box = AABB(Vector3(-HALF[spec[0]], 0, -1.25), Vector3(HALF[spec[0]] * 2.0, tall, 2.5))
	tool.commit(made)
	made.surface_set_material(0, skin)
	if lit:
		var lamps := SurfaceTool.new()
		lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
		var high: float = 0.62 if spec[0] == 0 else 0.85
		var wide := box.size.z * 0.5 - 0.36
		for side in [-1.0, 1.0]:
			_halo(lamps, Vector3(box.end.x + 0.04, high, side * wide), 1.0, 0.16, Color(1.0, 0.97, 0.88) * 2.0)
			_halo(lamps, Vector3(box.end.x + 0.07, high, side * wide), 1.0, 0.85, Color(1.0, 0.82, 0.55))
			_halo(lamps, Vector3(box.position.x - 0.04, high + 0.08, side * wide), -1.0, 0.17, Color(1.0, 0.25, 0.14) * 1.8)
			_halo(lamps, Vector3(box.position.x - 0.07, high + 0.08, side * wide), -1.0, 0.7, Color(1.0, 0.07, 0.05))
		var from := box.end.x - 0.2
		var corners := [Vector3(from, 0.05, -1.0), Vector3(from + 13.0, 0.05, -2.6), Vector3(from + 13.0, 0.05, 2.6), Vector3(from, 0.05, 1.0)]
		var uvs := [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1)]
		for i in [0, 1, 2, 0, 2, 3]:
			lamps.set_color(Color(1.0, 0.86, 0.62))
			lamps.set_uv(uvs[i])
			lamps.set_uv2(Vector2(1, 0))
			lamps.add_vertex(corners[i])
		lamps.commit(made)
		var glow := ShaderMaterial.new()
		glow.shader = _shader("light", LIGHT)
		made.surface_set_material(1, glow)
	made.set_meta("box", box)
	_made[key] = made
	return made

static func _halo(tool: SurfaceTool, at: Vector3, way: float, r: float, colour: Color) -> void:
	var c := [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]
	for i in ([0, 1, 2, 0, 2, 3] if way < 0.0 else [0, 2, 1, 0, 3, 2]):
		tool.set_color(colour)
		tool.set_uv(c[i])
		tool.set_uv2(Vector2.ZERO)
		tool.add_vertex(at + Vector3(0, c[i].y * r, c[i].x * r))

# paint: how much of it is the vehicle's own colour. lit: how brightly it shines. top: how far the top is drawn in, (x, z).
static func _box(tool: SurfaceTool, at: Vector3, size_: Vector3, colour: Color, paint := 0.0, lit := 0.0, gloss := 0.4, top := Vector2.ZERO, lean := 0.0) -> void:
	var h := size_ * 0.5
	var c := colour.srgb_to_linear()
	c.a = paint
	var v: Array[Vector3] = []
	for i in 8:
		var up := 1.0 if i & 2 else 0.0
		v.append(at + Vector3((h.x - top.x * up) * (1.0 if i & 1 else -1.0) + lean * up, h.y * (1.0 if i & 2 else -1.0), (h.z - top.y * up) * (1.0 if i & 4 else -1.0)))
	for f in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [4, 5, 1, 0], [2, 3, 7, 6]]:
		var n := (v[f[2]] - v[f[0]]).cross(v[f[1]] - v[f[0]]).normalized()
		if n.dot((v[f[0]] + v[f[2]]) * 0.5 - at) < 0.0: n = -n
		for i in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(n)
			tool.set_color(c)
			tool.set_uv2(Vector2(lit, gloss))
			tool.add_vertex(v[f[i]])

# A drum lying across (axis z) or along (axis x).
static func _drum(tool: SurfaceTool, at: Vector3, r: float, long: float, colour: Color, along := false, sides := 14, paint := 0.0, gloss := 0.2) -> void:
	var c := colour.srgb_to_linear()
	c.a = paint
	var axis := Vector3.RIGHT if along else Vector3.BACK
	var x := Vector3.UP
	var y := axis.cross(x)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var pa := x * cos(a) + y * sin(a)
		var pb := x * cos(b) + y * sin(b)
		var e := axis * long * 0.5
		for p in [[pa * r - e, pa], [pb * r - e, pb], [pb * r + e, pb], [pa * r - e, pa], [pb * r + e, pb], [pa * r + e, pa],
				[e, axis], [pa * r + e, axis], [pb * r + e, axis], [-e, -axis], [pb * r - e, -axis], [pa * r - e, -axis]]:
			tool.set_normal(p[1])
			tool.set_color(c)
			tool.set_uv2(Vector2(0, gloss))
			tool.add_vertex(at + p[0])

const BLACK := Color(0.10, 0.10, 0.11)
const STEEL := Color(0.55, 0.56, 0.60)
const CREAM := Color(0.93, 0.90, 0.82)
const PANE := Color(0.10, 0.14, 0.19)

static func _wheels(tool: SurfaceTool, list: Array, r: float, wide: float) -> void:
	for x: float in list:
		for z in [-wide, wide]:
			_drum(tool, Vector3(x, r, z), r, 0.32, BLACK)
			_drum(tool, Vector3(x, r, z * 1.02), r * 0.56, 0.34, STEEL, false, 10, 0.0, 0.7)
			_drum(tool, Vector3(x, r, z * 1.03), r * 0.18, 0.38, BLACK, false, 6)

static func _face(tool: SurfaceTool, x: float, way: float, z: float, y: float) -> void:
	var front := way > 0.0
	for side in [-1.0, 1.0]:
		_box(tool, Vector3(x, y, side * z), Vector3(0.08, 0.24, 0.42), Color(1.0, 0.95, 0.82) if front else Color(1.0, 0.16, 0.1), 0.0, 1.0)
		_box(tool, Vector3(x, y - 0.02, side * (z - 0.38)), Vector3(0.07, 0.16, 0.2), Color(1.0, 0.6, 0.12), 0.0, 0.5)

static func _truck(tool: SurfaceTool, body: String) -> void:
	# The cab: a sloped screen, a grille, mirrors, a visor and a stack.
	_box(tool, Vector3(2.55, 1.25, 0), Vector3(2.0, 1.35, 2.34), Color.WHITE, 1.0, 0.0, 0.8)
	_box(tool, Vector3(2.42, 2.28, 0), Vector3(1.72, 0.86, 2.3), PANE, 0.0, 0.0, 1.0, Vector2(0.14, 0.12), -0.08)
	_box(tool, Vector3(2.3, 2.76, 0), Vector3(1.6, 0.16, 2.2), Color.WHITE, 1.0, 0.0, 0.8, Vector2(0.1, 0.1))
	for side in [-1.0, 1.0]:
		_box(tool, Vector3(1.62, 2.28, side * 1.12), Vector3(0.28, 0.86, 0.08), Color.WHITE, 1.0)
		_box(tool, Vector3(2.42, 2.28, side * 1.12), Vector3(0.09, 0.84, 0.09), Color.WHITE, 1.0)
		_box(tool, Vector3(3.2, 2.2, side * 1.36), Vector3(0.1, 0.5, 0.26), BLACK)
		_box(tool, Vector3(2.5, 0.52, side * 1.12), Vector3(0.9, 0.2, 0.16), STEEL, 0.0, 0.0, 0.8)
		_drum(tool, Vector3(0.95, 0.75, side * 0.98), 0.3, 1.0, STEEL, true, 10, 0.0, 0.8)
	_box(tool, Vector3(3.3, 2.82, 0), Vector3(0.36, 0.1, 2.1), BLACK)
	for i in 5: _box(tool, Vector3(3.57, 1.18 + i * 0.13, 0), Vector3(0.06, 0.06, 1.3), STEEL, 0.0, 0.0, 0.9)
	_box(tool, Vector3(3.6, 0.52, 0), Vector3(0.22, 0.34, 2.42), STEEL, 0.0, 0.0, 0.9)
	for i in 5: _box(tool, Vector3(2.9, 2.9, -0.8 + i * 0.4), Vector3(0.1, 0.08, 0.14), Color(1.0, 0.66, 0.2), 0.0, 1.0)
	_face(tool, 3.6, 1.0, 0.9, 0.95)
	_box(tool, Vector3(-0.2, 0.72, 0), Vector3(6.8, 0.26, 1.2), BLACK)
	match body:
		"box":
			_box(tool, Vector3(-1.1, 2.08, 0), Vector3(5.0, 2.36, 2.46), CREAM)
			_box(tool, Vector3(-1.1, 1.45, 0), Vector3(5.03, 0.42, 2.49), Color.WHITE, 1.0)
			_box(tool, Vector3(-1.1, 2.0, 0), Vector3(5.03, 0.14, 2.49), Color.WHITE, 1.0)
			for i in 6:
				for side in [-1.0, 1.0]: _box(tool, Vector3(-3.55 + i * 0.98, 2.08, side * 1.25), Vector3(0.07, 2.36, 0.06), STEEL)
			for y in [0.92, 3.26]: _box(tool, Vector3(-1.1, y, 0), Vector3(5.06, 0.1, 2.52), STEEL)
			for z in [-0.6, 0.6]: _box(tool, Vector3(-3.63, 2.05, z), Vector3(0.05, 2.1, 1.08), CREAM * 0.85)
			for z in [-0.16, 0.16]: _box(tool, Vector3(-3.68, 1.9, z), Vector3(0.05, 1.8, 0.05), STEEL)
		"tank":
			_drum(tool, Vector3(-1.1, 1.95, 0), 1.02, 4.9, Color(0.86, 0.87, 0.9), true, 20, 0.0, 1.0)
			for x in [-3.3, -1.9, -0.4, 1.0]: _drum(tool, Vector3(x, 1.95, 0), 1.06, 0.12, Color.WHITE, true, 20, 1.0)
			_box(tool, Vector3(-1.1, 2.98, 0), Vector3(4.4, 0.06, 0.5), STEEL)
			for x in [-2.2, 0.0]: _drum(tool, Vector3(x, 3.0, 0), 0.24, 0.3, STEEL, false, 10)
			_box(tool, Vector3(-1.1, 1.0, 0), Vector3(4.9, 0.14, 2.3), BLACK)
		_:
			_box(tool, Vector3(-1.1, 1.0, 0), Vector3(5.0, 0.18, 2.46), Color(0.4, 0.27, 0.16))
			for side in [-1.0, 1.0]:
				for y in [1.25, 1.55]: _box(tool, Vector3(-1.1, y, side * 1.2), Vector3(5.0, 0.18, 0.07), Color.WHITE, 1.0)
				for i in 5: _box(tool, Vector3(-3.5 + i * 1.2, 1.38, side * 1.2), Vector3(0.1, 0.7, 0.12), BLACK)
			var goods := [Color(0.62, 0.36, 0.16), Color(0.72, 0.50, 0.26), Color(0.30, 0.42, 0.36), Color(0.66, 0.28, 0.16)]
			for i in 7:
				var high := 0.7 + 0.32 * float((i * 5) % 3)
				_box(tool, Vector3(-3.0 + (i % 4) * 1.18, 1.1 + high * 0.5, -0.55 + 1.1 * float(i / 4)), Vector3(1.05, high, 0.98), goods[i % 4])
				_box(tool, Vector3(-3.0 + (i % 4) * 1.18, 1.1 + high * 0.5, -0.55 + 1.1 * float(i / 4)), Vector3(1.08, 0.09, 1.0), goods[i % 4] * 0.6)
	_wheels(tool, [2.45, -1.5, -2.65], 0.5, 1.02)
	_box(tool, Vector3(-3.6, 0.6, 0), Vector3(0.14, 0.2, 2.3), BLACK)
	_face(tool, -3.68, -1.0, 0.9, 0.93)

static func _bus(tool: SurfaceTool, double: bool) -> void:
	var glass := Color(0.98, 0.80, 0.50)
	_box(tool, Vector3(0, 0.92, 0), Vector3(10.7, 1.16, 2.46), Color.WHITE, 1.0, 0.0, 0.8)
	_box(tool, Vector3(0, 0.42, 0), Vector3(10.5, 0.2, 2.36), BLACK)
	_box(tool, Vector3(0, 1.42, 0), Vector3(10.74, 0.1, 2.5), CREAM)
	for level in (2 if double else 1):
		var y := 2.0 + level * 1.42
		_box(tool, Vector3(0, y, 0), Vector3(10.56, 1.02, 2.36), glass, 0.0, 0.34, 0.6)
		# Heads and seat backs against the light.
		for i in 7:
			for side in [-1.0, 1.0]:
				_box(tool, Vector3(-4.35 + i * 1.32, y - 0.34, side * 1.19), Vector3(0.62, 0.34, 0.02), Color(0.32, 0.12, 0.10), 0.0, 0.05)
				if (i * 7 + level * 3 + int(side)) % 3 != 0: _box(tool, Vector3(-4.3 + i * 1.32, y - 0.06, side * 1.19), Vector3(0.26, 0.32, 0.02), Color(0.14, 0.09, 0.08))
		for i in 9:
			for side in [-1.0, 1.0]: _box(tool, Vector3(-5.27 + i * 1.318, y, side * 1.2), Vector3(0.12, 1.04, 0.09), Color.WHITE if level == 0 or i % 2 else CREAM, 1.0 if level == 0 or i % 2 else 0.0)
		_box(tool, Vector3(5.3, y, 0), Vector3(0.08, 0.98, 2.3), PANE, 0.0, 0.04, 1.0)
		_box(tool, Vector3(-5.3, y, 0), Vector3(0.08, 0.98, 2.3), PANE, 0.0, 0.04, 1.0)
		_box(tool, Vector3(0, y + 0.66, 0), Vector3(10.7, 0.3, 2.46), Color.WHITE, 1.0, 0.0, 0.8)
	var top := 2.86 + (1.42 if double else 0.0)
	_box(tool, Vector3(0, top + 0.03, 0), Vector3(10.4, 0.12, 2.2), CREAM, 0.0, 0.0, 0.5, Vector2(0.2, 0.2))
	_box(tool, Vector3(-3.2, top + 0.14, 0), Vector3(1.8, 0.2, 1.5), STEEL)
	# Where it says it is going.
	_box(tool, Vector3(5.37, 2.68, 0), Vector3(0.06, 0.26, 1.6), Color(0.06, 0.05, 0.04))
	for i in 9: _box(tool, Vector3(5.41, 2.68, -0.62 + i * 0.155), Vector3(0.02, 0.15 if i % 4 else 0.05, 0.09), Color(1.0, 0.62, 0.12), 0.0, 1.1)
	for x in [3.9, -0.7]: _box(tool, Vector3(x, 1.42, 1.225), Vector3(1.1, 2.0, 0.06), PANE, 0.0, 0.1, 1.0)
	for x in [3.9, -0.7]: _box(tool, Vector3(x, 1.42, 1.25), Vector3(0.06, 2.0, 0.04), STEEL)
	for side in [-1.0, 1.0]: _box(tool, Vector3(5.5, 2.3, side * 1.36), Vector3(0.12, 0.46, 0.2), BLACK)
	_box(tool, Vector3(5.38, 0.55, 0), Vector3(0.14, 0.3, 2.44), BLACK)
	_box(tool, Vector3(-5.38, 0.55, 0), Vector3(0.14, 0.3, 2.44), BLACK)
	_wheels(tool, [3.0, -3.1], 0.5, 1.1)
	_face(tool, 5.38, 1.0, 0.95, 0.88)
	_face(tool, -5.38, -1.0, 0.95, 0.95)
