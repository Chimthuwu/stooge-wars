extends RefCounted
# Journey's one motif: something is watching. Shared, code-drawn surfaces for it:
#   eye()     an eye that always faces the camera (so it is always looking at you), with lids that open
#   sigil()   a flat ritual circle with an open eye at its heart, for floors and walls
#   mire()    the black water under everything, with eyes opening in it
# No textures and no real religious symbols: rings, ticks and lids.

# The eye itself, drawn in a -1..1 square. `open` 0 shut .. 1 wide; `gaze` shifts the pupil.
const EYE_CODE := """
float eye_hash(vec2 q) { return fract(sin(dot(q, vec2(41.3, 289.1))) * 43758.5453); }
float eye_noise(vec2 q) {
	vec2 i = floor(q); vec2 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(eye_hash(i), eye_hash(i + vec2(1, 0)), f.x), mix(eye_hash(i + vec2(0, 1)), eye_hash(i + vec2(1, 1)), f.x), f.y);
}
vec4 draw_eye(vec2 p, float lids, vec2 look, float wider, vec3 tone, vec3 skin_tone, float time) {
	// The almond: two lids that meet at the corners.
	float arch = max(0.0, 1.0 - p.x * p.x * 1.08);
	float top = arch * 0.56 * lids;
	float bottom = -arch * 0.44 * lids;
	float inside = smoothstep(-0.012, 0.012, min(top - p.y, p.y - bottom)) * step(0.001, arch);
	// The skin round it, fading out, with creases.
	float ring = length(p * vec2(0.92, 1.45));
	float skin = smoothstep(1.12, 0.72, ring);
	float crease = smoothstep(0.035, 0.0, abs(p.y - arch * 0.72)) + smoothstep(0.03, 0.0, abs(p.y + arch * 0.6));
	vec3 colour = skin_tone * (0.55 + 0.5 * eye_noise(p * 9.0)) * (1.0 - 0.55 * crease);
	float rim = smoothstep(0.075, 0.0, min(abs(p.y - top), abs(p.y - bottom))) * step(0.001, arch);
	colour = mix(colour, tone * 0.5, rim * 0.8);
	// The ball: yellowed, shadowed under the lids, veined toward the corners.
	vec3 ball = vec3(0.72, 0.7, 0.62) * (1.0 - 0.62 * dot(p, p));
	float vein = smoothstep(0.07, 0.0, abs(eye_noise(vec2(atan(p.y, p.x) * 6.0, length(p) * 3.0)) - 0.5)) * smoothstep(0.28, 0.85, abs(p.x));
	ball = mix(ball, vec3(0.3, 0.02, 0.09), vein * 0.75);
	ball *= 0.4 + 0.6 * smoothstep(0.0, 0.2, min(top - p.y, p.y - bottom));
	vec2 at = p - look;
	float r = length(at);
	float a = atan(at.y, at.x);
	vec3 ring_colour = tone * (0.55 + 0.75 * eye_noise(vec2(a * 9.0, r * 7.0 - time * 0.12))) * (1.25 - r * 1.7);
	ball = mix(ball, ring_colour + tone * 0.12, smoothstep(0.37, 0.34, r));
	ball = mix(ball, vec3(0.02, 0.0, 0.03), smoothstep(0.37, 0.355, r) * smoothstep(0.31, 0.345, r));
	// A slit that breathes.
	float slit = length(vec2(at.x / (0.045 + 0.11 * wider), at.y / (0.25 + 0.02 * wider)));
	ball = mix(ball, vec3(0.0), smoothstep(1.08, 0.9, slit));
	ball += vec3(0.9, 0.92, 1.0) * smoothstep(0.05, 0.02, length(at - vec2(-0.11, 0.13)));
	colour = mix(colour, ball, inside);
	return vec4(colour, max(skin, inside));
}
"""

const BILLBOARD := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_mix;
uniform float open = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform float dilate = 0.4;
uniform vec3 iris : source_color = vec3(0.55, 0.9, 0.75);
uniform vec3 lid : source_color = vec3(0.07, 0.035, 0.1);
uniform float glow = 1.0;
%s
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec4 made = draw_eye(p, open, gaze, dilate, iris, lid, TIME);
	ALBEDO = made.rgb * glow;
	ALPHA = made.a;
}
"""

# The same eye set into a figure's face: the same fragment, with no billboard vertex, so it keeps the
# rotation it was given. Its own constant rather than a slice of BILLBOARD: a fresh checkout has CRLF
# line endings (`core.autocrlf`), so a slice cut on a "\n" needle found nothing there, the shader was
# left without a fragment, and every published build drew a white plate where the face should be.
const MOUNTED_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_mix;
uniform float open = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform float dilate = 0.4;
uniform vec3 iris : source_color = vec3(0.55, 0.9, 0.75);
uniform vec3 lid : source_color = vec3(0.07, 0.035, 0.1);
uniform float glow = 1.0;
%s
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec4 made = draw_eye(p, open, gaze, dilate, iris, lid, TIME);
	ALBEDO = made.rgb * glow;
	ALPHA = made.a;
}
"""

const SIGIL := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.45, 0.3, 0.9);
uniform float strength = 1.0;
float hash(float n) { return fract(sin(n * 91.73) * 4375.53); }
float line(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float light = line(r - 0.95, 0.012) + line(r - 0.86, 0.006) + line(r - 0.6, 0.008);
	// A band of made-up strokes between the rings, turning slowly.
	float turned = (a + TIME * 0.05) / 6.28318 * 36.0;
	float cell = floor(turned);
	vec2 q = vec2(fract(turned) - 0.5, (r - 0.73) / 0.09);
	if (abs(q.y) < 0.8 && abs(q.x) < 0.36) {
		float stroke = line(q.x - (hash(cell) - 0.5) * 0.5, 0.09) + line(q.y - (hash(cell + 3.0) - 0.5) * q.x * 3.0, 0.14) * step(0.4, hash(cell + 7.0));
		stroke += line(length(q * vec2(1.0, 0.45)) - 0.22, 0.07) * step(0.7, hash(cell + 11.0));
		light += min(stroke, 1.0) * 0.8;
	}
	// Spokes, and the eye at the middle.
	float spoke = abs(fract((a - TIME * 0.02) / 6.28318 * 9.0) - 0.5);
	light += line(spoke, 0.02 / max(r, 0.2)) * step(0.6, r) * step(r, 0.95) * 0.25;
	float arch = max(0.0, 1.0 - pow(p.x / 0.52, 2.0));
	light += (line(p.y - arch * 0.24, 0.014) + line(p.y + arch * 0.24, 0.014)) * step(abs(p.x), 0.52);
	light += line(r - 0.15, 0.012) + smoothstep(0.07, 0.04, length(p * vec2(2.2, 1.0)));
	for (int i = 0; i < 7; i++) {
		float k = -0.9 + float(i) * 0.3;
		vec2 from = vec2(sin(k) * 0.42, cos(k) * 0.3);
		vec2 way = vec2(sin(k), cos(k));
		float along = clamp(dot(p - from, way), 0.0, 0.13);
		light += line(length(p - from - way * along), 0.01) * 0.7;
	}
	ALBEDO = tint * (0.75 + 0.25 * sin(TIME * 1.4 + r * 9.0));
	ALPHA = clamp(light, 0.0, 1.0) * strength;
}
"""

# Black water: slow rings, a violet sheen at grazing angles, and eyes that open in it and shut again.
const MIRE := """
shader_type spatial;
render_mode unshaded;
// How strongly the water reads violet. Journey's lake is near-black; the Psychosis Basin arena
// turns this up so the colour survives the distance and the fog.
uniform float violet = 1.0;
varying vec3 spot;
%s
void vertex() { spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = spot.xz;
	float swell = eye_noise(q * 0.035 + vec2(TIME * 0.04, 0.0)) + 0.5 * eye_noise(q * 0.11 - vec2(0.0, TIME * 0.07));
	vec3 colour = mix(vec3(0.004, 0.003, 0.012), vec3(0.048, 0.02, 0.115) * violet, smoothstep(0.55, 1.25, swell));
	colour += vec3(0.075, 0.14, 0.13) * violet * smoothstep(0.035, 0.0, abs(fract(swell * 3.0 - TIME * 0.06) - 0.5)) * 0.35;
	vec2 cell = floor(q / 21.0);
	float pick = eye_hash(cell);
	if (pick > 0.62) {
		vec2 centre = (cell + 0.5 + (vec2(eye_hash(cell + 3.1), eye_hash(cell + 7.7)) - 0.5) * 0.45) * 21.0;
		float turn = eye_hash(cell + 1.9) * 6.28318;
		vec2 p = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * (q - centre) / (2.5 + 3.5 * eye_hash(cell + 5.0));
		float life = fract(TIME * (0.025 + 0.03 * eye_hash(cell + 9.0)) + pick * 7.0);
		float open = smoothstep(0.0, 0.07, life) * smoothstep(0.62, 0.55, life) * (1.0 - smoothstep(0.012, 0.0, abs(life - 0.34)));
		if (open > 0.02 && dot(p, p) < 1.4) {
			// Every one of them turns toward whoever is above.
			vec2 toward = normalize(CAMERA_POSITION_WORLD.xz - centre + vec2(0.001)) * 0.17;
			toward = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * toward;
			vec3 iris = mix(vec3(0.35, 0.95, 0.7), vec3(0.75, 0.45, 1.0), step(0.5, eye_hash(cell + 13.0)));
			vec4 made = draw_eye(p, open, toward, 0.35, iris, colour * 3.0, TIME);
			colour = mix(colour, made.rgb * 0.62, made.a);
		}
	}
	float far = clamp(length(spot - CAMERA_POSITION_WORLD) / 900.0, 0.0, 1.0);
	ALBEDO = mix(colour, vec3(0.035, 0.02, 0.06), far * far);
}
"""

static var shaders: Dictionary = {}

static func _shader(key: String, code: String) -> Shader:
	if not shaders.has(key):
		var made := Shader.new()
		made.code = code
		shaders[key] = made
	return shaders[key]

# An eye `wide` metres across. Set "open", "gaze", "dilate", "iris" on its material_override.
static func eye(wide: float, iris: Color = Color(0.55, 0.9, 0.75), open: float = 1.0) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = _shader("eye", BILLBOARD % EYE_CODE)
	material.set_shader_parameter("iris", iris)
	material.set_shader_parameter("open", open)
	# Every colour is set here rather than left to the shader's defaults: a mounted eye gets its shader
	# swapped on an existing material, and an unset `lid` came through white, so the hooded ones wore a
	# blank white plate where the face should be.
	material.set_shader_parameter("lid", Color(0.055, 0.03, 0.07))
	material.set_shader_parameter("glow", 1.0)
	material.set_shader_parameter("dilate", 0.4)
	material.set_shader_parameter("gaze", Vector2.ZERO)
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	node.mesh = quad
	node.scale = Vector3.ONE * wide
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -0.75, Vector3.ONE * 1.5)
	return node

# An eye set into a surface: faces its own +z, does not turn. Set its transform, then scale by `wide`.
static func mounted(wide: float, iris: Color = Color(0.55, 0.9, 0.75), open: float = 1.0) -> MeshInstance3D:
	# A material of its own, built with this shader from the start: swapping the shader on an eye already
	# made came through as a blank white plate in exported builds, whatever the material said it held.
	var material := ShaderMaterial.new()
	material.shader = _shader("mounted", MOUNTED_CODE % EYE_CODE)
	material.set_shader_parameter("iris", iris)
	material.set_shader_parameter("open", open)
	material.set_shader_parameter("lid", Color(0.055, 0.03, 0.07))
	material.set_shader_parameter("glow", 1.0)
	material.set_shader_parameter("dilate", 0.4)
	material.set_shader_parameter("gaze", Vector2.ZERO)
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	node.mesh = quad
	node.scale = Vector3.ONE * wide
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -0.75, Vector3.ONE * 1.5)
	return node

# The eye of something in the sky: a luminous almond with a galaxy for an iris and a slit of true black,
# haloed by turning rings, rays and the lines of its brow. Two passes on one quad: the eye itself (mixed),
# and the light round it (added), so there is no dark plate behind it to read as a sticker. The uniforms
# are the same names as the plain eye's (open, gaze, dilate, iris, glow): the sky watcher drives both.
const SKY_LIB := """
uniform float open = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform float dilate = 0.4;
uniform vec3 iris : source_color = vec3(0.55, 0.95, 0.8);
uniform float glow = 1.0;
%s
float se_fbm(vec2 q) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * eye_noise(q); q = q * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}
float se_arch(float x) { return pow(max(0.0, 1.0 - x * x), 0.9); }
float se_ring(float d, float ang, float radius, float width, float count, float spin) {
	float line = smoothstep(width, 0.0, abs(d - radius));
	float dash = 0.3 + 0.7 * step(0.5, fract(ang / 6.28318 * count + spin * TIME));
	return line * dash;
}
"""

const SKY_BODY := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_mix;
%s
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec2 q = p * 2.0;
	float arch = se_arch(q.x);
	float top = arch * 0.6 * open;
	float bottom = -arch * 0.5 * open;
	float dist = min(top - q.y, q.y - bottom);
	float inside = smoothstep(-0.015, 0.015, dist) * step(0.0005, arch);
	// The white of the eye: lit from within, with gold drifting through it and threads of the iris colour
	// running in from the corners, darker where the lids close over it.
	vec3 ball = vec3(0.93, 0.95, 1.0);
	float cloud = se_fbm(q * 2.6 + vec2(TIME * 0.02, 0.0));
	ball = mix(ball, vec3(1.0, 0.86, 0.55), smoothstep(0.35, 0.85, cloud) * 0.55);
	float th = se_fbm(vec2(atan(q.y, q.x) * 5.0, length(q) * 2.5 - TIME * 0.03));
	float thread = smoothstep(0.05, 0.0, abs(th - 0.5)) * smoothstep(0.35, 0.95, abs(q.x));
	ball = mix(ball, iris * 1.3, thread * 0.7);
	vec2 cell = floor(q * 70.0);
	float sh = eye_hash(cell);
	vec2 cf = fract(q * 70.0) - 0.5;
	ball += vec3(1.0) * step(0.985, sh) * smoothstep(0.35, 0.0, length(cf)) * (0.5 + 0.5 * sin(TIME * (1.0 + sh * 3.0) + sh * 40.0)) * 0.6;
	ball *= 0.28 + 0.72 * smoothstep(0.0, 0.34, dist);
	// The iris: a galaxy, arms turning slowly round a gold ring, a dark limbus at its edge.
	vec2 at = (q - gaze * 2.0) * 0.78;
	float r = length(at);
	float a = atan(at.y, at.x);
	float arms = 0.5 + 0.5 * sin(a * 3.0 + log(r + 0.03) * 6.5 - TIME * 0.12);
	float fib = eye_noise(vec2(a * 16.0, r * 10.0));
	vec3 ic = mix(iris * 0.35, iris * 1.55, arms) * (0.55 + 0.9 * fib);
	ic *= 1.35 - r * 1.9;
	ic += vec3(1.0, 0.8, 0.4) * smoothstep(0.035, 0.0, abs(r - 0.17)) * 0.9;
	ic = mix(ic, vec3(0.01, 0.02, 0.04), smoothstep(0.37, 0.43, r));
	ball = mix(ball, ic, smoothstep(0.445, 0.425, r));
	// The slit, with a thin bright rim, and a soft window of light on the glass.
	float slit = length(vec2(at.x / (0.03 + 0.085 * dilate), at.y / 0.30));
	ball = mix(ball, vec3(0.0), smoothstep(1.0, 0.82, slit));
	ball += iris * 1.4 * (smoothstep(1.25, 1.0, slit) - smoothstep(1.02, 0.9, slit));
	ball += vec3(1.0) * smoothstep(0.07, 0.0, length(at - vec2(-0.16, 0.2))) * 0.9;
	// The lids meet in a line of gold.
	ball += vec3(1.0, 0.82, 0.5) * smoothstep(0.05, 0.0, dist) * 0.6;
	ALBEDO = ball * glow;
	ALPHA = inside;
}
"""

const SKY_HALO := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_add;
%s
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec2 q = p * 2.0;
	vec3 gold = vec3(1.0, 0.82, 0.5);
	float arch = se_arch(q.x);
	float top = arch * 0.6 * open;
	float bottom = -arch * 0.5 * open;
	float inside = smoothstep(-0.015, 0.015, min(top - q.y, q.y - bottom)) * step(0.0005, arch);
	float d = length(q * vec2(1.0, 1.55));
	float ang = atan(q.y * 1.55, q.x);
	float halo = exp(-max(d - 0.9, 0.0) * 2.0) * 0.38 * (0.9 + 0.1 * sin(TIME * 0.6));
	float rn = eye_noise(vec2(ang * 3.0, 3.0));
	float rays = pow(abs(sin(ang * 9.0 + rn * 4.0 + TIME * 0.03)), 44.0) * exp(-max(d - 1.0, 0.0) * 1.3) * smoothstep(0.9, 1.4, d) * 0.7;
	float fine = pow(abs(sin(ang * 23.0 - TIME * 0.02 + rn * 6.0)), 40.0) * exp(-max(d - 1.0, 0.0) * 1.9) * smoothstep(1.0, 1.3, d) * 0.6;
	float rings = se_ring(d, ang, 1.3, 0.012, 48.0, 0.01) * 0.7 + se_ring(d, ang, 1.62, 0.01, 72.0, -0.012) * 0.5 + se_ring(d, ang, 1.9, 0.016, 24.0, 0.006) * 0.6;
	float brow = (smoothstep(0.022, 0.0, abs(q.y - arch * 0.8)) + smoothstep(0.022, 0.0, abs(q.y + arch * 0.68))) * smoothstep(1.0, 0.15, abs(q.x)) * (0.35 + 0.65 * open);
	float fade = smoothstep(1.0, 0.72, length(p));
	vec3 light = gold * (halo + rays + fine + brow) + mix(gold, iris, 0.45) * rings;
	ALBEDO = light * fade * glow * (1.0 - inside * 0.9);
	ALPHA = 1.0;
}
"""

# An eye `wide` metres across for the sky: the almond takes about a quarter of that and the light round it
# the rest. Drive "open", "gaze", "dilate" on the node's material_override and on its next_pass.
static func celestial(wide: float, iris: Color = Color(0.55, 0.95, 0.8), open: float = 1.0) -> MeshInstance3D:
	var body := ShaderMaterial.new()
	body.shader = _shader("celestial_body", SKY_BODY % (SKY_LIB % EYE_CODE))
	var halo := ShaderMaterial.new()
	halo.shader = _shader("celestial_halo", SKY_HALO % (SKY_LIB % EYE_CODE))
	for material in [body, halo]:
		material.set_shader_parameter("iris", iris)
		material.set_shader_parameter("open", open)
		material.set_shader_parameter("glow", 1.0)
		material.set_shader_parameter("dilate", 0.4)
		material.set_shader_parameter("gaze", Vector2.ZERO)
	body.next_pass = halo
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	node.mesh = quad
	node.scale = Vector3.ONE * wide
	node.material_override = body
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -0.75, Vector3.ONE * 1.5)
	return node

# A ritual circle lying flat (facing up), `wide` metres across.
static func sigil(wide: float, tint: Color = Color(0.45, 0.3, 0.9), strength: float = 0.9) -> MeshInstance3D:
	var key := "sigil:%s:%s" % [tint, strength]
	if not shaders.has(key):
		var material := ShaderMaterial.new()
		material.shader = _shader("sigil", SIGIL)
		material.set_shader_parameter("tint", tint)
		material.set_shader_parameter("strength", strength)
		shaders[key] = material
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * wide
	node.mesh = plane
	node.material_override = shaders[key]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func mire(violet: float = 1.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _shader("mire", MIRE % EYE_CODE)
	material.set_shader_parameter("violet", violet)
	return material
