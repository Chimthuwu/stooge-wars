extends RefCounted
# Clouds you would like to lie on, and planets that look like places. Used by dream_world.gd, dress.gd and
# orbit.gd.

const CLOUD := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
varying vec3 at;
varying vec3 up_;
float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 q = at * 0.55 + vec3(TIME * 0.05, 0.0, TIME * 0.03);
	float rag = n(q) * 0.55 + n(q * 2.3) * 0.3 + n(q * 5.0) * 0.15;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float body = smoothstep(0.12, 0.72, face + (rag - 0.5) * 0.9);
	vec3 low = vec3(0.36, 0.29, 0.44);
	vec3 high = vec3(0.86, 0.76, 0.70);
	vec3 c = mix(low, high, smoothstep(-0.65, 0.75, up_.y + (rag - 0.5) * 0.7));
	// The light comes through where it is thin.
	c += vec3(0.16, 0.09, 0.05) * (1.0 - body);
	ALBEDO = c * 0.92;
	ALPHA = body * 0.93 * smoothstep(0.6, 3.5, length(VERTEX));
}
"""
static var _cloud: ArrayMesh
static var _cloud_look: ShaderMaterial

# One bank of it: a dozen heads grown into each other, flat underneath.
static func cloud() -> ArrayMesh:
	if _cloud: return _cloud
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heads := [[Vector3(0, 0.1, 0), 0.62], [Vector3(0.55, 0, 0.15), 0.46], [Vector3(-0.52, 0.02, -0.12), 0.48], [Vector3(0.1, 0, 0.55), 0.44], [Vector3(-0.15, 0, -0.55), 0.43], [Vector3(0.35, 0.3, -0.2), 0.38], [Vector3(-0.28, 0.34, 0.2), 0.36], [Vector3(0.86, -0.08, -0.12), 0.28], [Vector3(-0.85, -0.07, 0.14), 0.27]]
	var lump := FastNoiseLite.new()
	lump.seed = 5
	lump.frequency = 1.3
	lump.fractal_octaves = 3
	for head in heads:
		var rows := 12
		var cols := 22
		var p := func(i: int, j: int) -> Vector3:
			var b := PI * i / rows
			var a := TAU * (j % cols) / cols
			return Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
		for i in rows:
			for j in cols:
				for v in [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]:
					var d: Vector3 = p.call(v[0], v[1])
					var at: Vector3 = head[0] + d * head[1]
					at += d * lump.get_noise_3dv(at * 1.6) * 0.30
					at.y = maxf(at.y, -0.22 + 0.3 * (at.y + 0.22))
					tool.set_normal((d + at * 0.5).normalized())
					tool.add_vertex(at)
	_cloud = tool.commit()
	return _cloud

static func cloud_look() -> ShaderMaterial:
	if _cloud_look: return _cloud_look
	_cloud_look = ShaderMaterial.new()
	_cloud_look.shader = Shader.new()
	_cloud_look.shader.code = CLOUD
	return _cloud_look

# kind 0: dead and cratered. 1: weather all the way down. 2: seas and land. 3: a crust with fire under it.
const PLANET := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform vec3 mid;
uniform float radius = 24.0;
uniform int kind = 0;
uniform float seed = 0.0;
uniform vec3 a : source_color;
uniform vec3 b : source_color;
uniform vec3 c : source_color;
uniform sampler2D dust : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
varying vec3 out_;
float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return n(p) * 0.5 + n(p * 2.1 + 3.1) * 0.27 + n(p * 4.3 + 7.7) * 0.15 + n(p * 8.9) * 0.08; }
// Craters, at one size: how far down (below 0) or up the rim (above) you are.
float pits(vec3 p) {
	vec3 i = floor(p);
	float deep = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = i + vec3(float(x), float(y), float(z));
		if (h(g + 9.0) < 0.55) continue;
		float r = 0.22 + 0.24 * h(g + 5.0);
		float d = length(p - g - vec3(h(g), h(g + 1.7), h(g + 3.3))) / r;
		deep += (smoothstep(0.75, 1.0, d) - 1.0) * step(d, 1.0) + exp(-pow((d - 1.0) * 6.0, 2.0)) * 0.6;
	}
	return deep;
}
vec3 tri(sampler2D t, vec3 p, vec3 m) { vec3 w = pow(abs(m), vec3(4.0)); w /= w.x + w.y + w.z; return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z; }
void vertex() {
	at = VERTEX;
	out_ = NORMAL;
}
float high(vec3 p) {
	if (kind == 0) return pits(p * 3.0) * 0.5 + pits(p * 7.0 + 2.0) * 0.25 + fbm(p * 5.0) * 0.6;
	if (kind == 2) return max(fbm(p * 2.6) - 0.47, 0.0) * 4.0;
	if (kind == 3) return fbm(p * 5.0) * 0.8;
	return 0.0;
}
void fragment() {
	vec3 local = at - mid;
	vec3 p = local / radius + seed;
	vec3 up = normalize(local);
	vec3 face = normalize(out_);
	float near = 1.0 - smoothstep(12.0, 70.0, length(VERTEX));
	vec3 fine = tri(dust, local * 0.22, up);
	vec3 coarse = tri(rock, local * 0.055, up);
	float g = 0.45 + 1.1 * mix(coarse.g, fine.g, 0.35 + 0.4 * near);
	vec3 col;
	vec3 glow = vec3(0.0);
	float gloss = 0.1;
	float e = 0.012;
	float h0 = high(p);
	vec3 slope = vec3(high(p + vec3(e, 0, 0)), high(p + vec3(0, e, 0)), high(p + vec3(0, 0, e))) - h0;
	if (kind == 0) {
		col = mix(a, b, smoothstep(0.35, 0.62, fbm(p * 1.7))) * g;
		col = mix(col, c * g, smoothstep(0.15, 0.6, h0 - 0.25) * 0.6);
	} else if (kind == 1) {
		float swirl = fbm(p * 3.0 + vec3(TIME * 0.012, 0.0, 0.0));
		float band = p.y * 7.0 + (swirl - 0.5) * 2.4 + n(p * vec3(9.0, 2.0, 9.0)) * 0.5;
		col = mix(a, b, 0.5 + 0.5 * sin(band * 2.6));
		col = mix(col, c, smoothstep(0.55, 0.95, sin(band * 6.1 + 1.0)) * 0.55);
		float eye = length((p - seed - normalize(vec3(0.7, -0.25, 0.6))) * vec3(1.0, 1.9, 1.0));
		col = mix(col, c * 1.15, smoothstep(0.34, 0.2, eye) * (0.55 + 0.45 * sin(eye * 60.0 - TIME * 0.2 + swirl * 6.0)));
		col *= 0.75 + 0.35 * g;
		gloss = 0.25;
	} else if (kind == 2) {
		float land = smoothstep(0.0, 0.05, h0);
		vec3 sea = mix(a * 0.6, a, smoothstep(0.34, 0.47, fbm(p * 2.6)));
		vec3 ground_ = mix(b, c, smoothstep(0.25, 0.9, h0 + (g - 0.8) * 0.5)) * g;
		col = mix(sea, ground_, land);
		col = mix(col, vec3(0.92, 0.95, 1.0) * g, smoothstep(0.72, 0.86, abs(up.y) + (fbm(p * 6.0) - 0.5) * 0.3) * 0.85);
		float cloud = smoothstep(0.52, 0.72, fbm(p * 3.4 + vec3(TIME * 0.006, 4.0, TIME * 0.004)));
		col = mix(col, vec3(0.95), cloud * 0.75 * smoothstep(8.0, 40.0, length(VERTEX)));
		gloss = mix(0.75, 0.1, max(land, cloud));
	} else {
		float crack = 1.0 - smoothstep(0.0, 0.055, abs(fbm(p * 3.2) - 0.5));
		crack = max(crack, 0.7 * (1.0 - smoothstep(0.0, 0.03, abs(fbm(p * 7.0 + 4.0) - 0.48))));
		col = mix(a, b, fbm(p * 4.0)) * g * 0.8;
		glow = c * crack * (0.9 + 0.35 * sin(TIME * 0.8 + p.x * 9.0));
	}
	vec3 bent = normalize(face - slope * (kind == 1 ? 0.0 : 9.0));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	ALBEDO = col;
	EMISSION = glow + col * 0.10;
	ROUGHNESS = 1.0 - gloss;
	SPECULAR = 0.4;
}
"""
const AIR := """
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
void fragment() {
	float f = clamp(dot(-NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint * pow(f, 2.4) * 1.5 * smoothstep(20.0, 60.0, length(VERTEX));
}
"""
const RINGS := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 one : source_color;
uniform vec3 two : source_color;
uniform float seed;
float h(float x) { return fract(sin(x * 127.1 + seed) * 43758.5453); }
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float t = (r - 0.62) / 0.38;
	if (t < 0.0 || t > 1.0) discard;
	float a = 0.0;
	for (int i = 0; i < 4; i++) { float s = 14.0 * pow(2.1, float(i)); float k = floor(t * s); a += mix(h(k), h(k + 1.0), smoothstep(0.0, 1.0, fract(t * s))) * 0.27; }
	a *= smoothstep(0.0, 0.06, t) * smoothstep(1.0, 0.9, t) * smoothstep(0.015, 0.03, abs(t - 0.61));
	ALBEDO = mix(one, two, smoothstep(0.2, 0.8, h(floor(t * 9.0)) * 0.5 + t * 0.5));
	ALPHA = clamp(pow(a, 1.6) * 1.35, 0.0, 0.92);
}
"""
const LOOKS := [
	[0, Color(0.42, 0.38, 0.36), Color(0.24, 0.21, 0.22), Color(0.66, 0.60, 0.54), Color(0.55, 0.50, 0.48)],
	[2, Color(0.05, 0.16, 0.26), Color(0.26, 0.30, 0.14), Color(0.52, 0.44, 0.30), Color(0.35, 0.62, 1.0)],
	[1, Color(0.62, 0.44, 0.28), Color(0.80, 0.68, 0.50), Color(0.46, 0.22, 0.14), Color(1.0, 0.72, 0.42)],
	[3, Color(0.13, 0.11, 0.11), Color(0.26, 0.17, 0.14), Color(1.0, 0.34, 0.06), Color(1.0, 0.36, 0.14)],
	[1, Color(0.22, 0.38, 0.50), Color(0.52, 0.66, 0.72), Color(0.82, 0.86, 0.84), Color(0.45, 0.75, 1.0)],
	[0, Color(0.52, 0.27, 0.16), Color(0.33, 0.15, 0.10), Color(0.72, 0.46, 0.30), Color(1.0, 0.52, 0.30)],
]
static var _code := {}
static func _made(key: String, code: String) -> ShaderMaterial:
	if not _code.has(key):
		_code[key] = Shader.new()
		_code[key].code = code
	var made := ShaderMaterial.new()
	made.shader = _code[key]
	return made

static func planet_look(id: int, r: float, mid: Vector3) -> ShaderMaterial:
	var look: Array = LOOKS[posmod(id, LOOKS.size())]
	var made := _made("planet", PLANET)
	made.set_shader_parameter("mid", mid)
	made.set_shader_parameter("radius", r)
	made.set_shader_parameter("kind", look[0])
	made.set_shader_parameter("seed", float(posmod(id * 7, 23)))
	for pair in [["a", 1], ["b", 2], ["c", 3]]: made.set_shader_parameter(pair[0], look[pair[1]])
	made.set_shader_parameter("dust", load("res://art/surface/moon_dusted_02_a.jpg"))
	made.set_shader_parameter("rock", load("res://art/surface/rock_face_a.jpg"))
	return made

# A globe built by sky/moon.gd, given a face, air round it, and sometimes rings.
static func planet(world, globe: Node3D, apex: Vector3, id: int) -> void:
	var mid := apex - Vector3(0, 20, 0)
	_round(globe)
	var look := planet_look(id, 24.0, Vector3(0, -20, 0))
	for part in globe.get_children():
		if part is MeshInstance3D: part.material_override = look
	var tint: Color = LOOKS[posmod(id, LOOKS.size())][4]
	var shell := SphereMesh.new()
	shell.radius = 33.0
	shell.height = 49.0
	shell.radial_segments = 48
	shell.rings = 24
	var air := _made("air", AIR)
	air.set_shader_parameter("tint", tint * 0.55)
	world.decoration(world.solids, mid, shell, air).set_meta("whole", true)
	if id % 2 == 0: return
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 108.0
	var rings := _made("rings", RINGS)
	rings.set_shader_parameter("one", tint.lerp(Color(0.8, 0.74, 0.66), 0.6) * 0.75)
	rings.set_shader_parameter("two", tint.lerp(Color(0.35, 0.3, 0.3), 0.5) * 0.6)
	rings.set_shader_parameter("seed", float(id))
	var disc: MeshInstance3D = world.decoration(world.solids, mid, sheet, rings)
	disc.rotation = Vector3(0.24 + 0.05 * (id % 3), 0, 0.16)
	disc.set_meta("whole", true)

# sky/moon.gd leaves a bowl under the ground you walk on; a planet goes on round.
static func _round(globe: Node3D) -> void:
	globe.get_child(3).free()
	globe.get_child(2).free()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := asin(13.06 / 21.77)
	for i in 23:
		var t := lerpf(from, -PI * 0.5, i / 22.0)
		for j in 73:
			var a := TAU * j / 72.0
			tool.set_normal(Vector3(sin(a) * cos(t) / 30.0, sin(t) / 21.77, cos(a) * cos(t) / 30.0).normalized())
			tool.add_vertex(Vector3(sin(a) * cos(t) * 30.0, -20.0 + sin(t) * 21.77, cos(a) * cos(t) * 30.0))
	for i in 22:
		for j in 72:
			var k := i * 73 + j
			for v in [k, k + 73, k + 1, k + 1, k + 73, k + 74]: tool.add_index(v)
	var visual := MeshInstance3D.new()
	visual.mesh = tool.commit()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	globe.add_child(visual)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(visual.mesh.get_faces())
	shape.backface_collision = true
	var held := CollisionShape3D.new()
	held.shape = shape
	globe.add_child(held)
