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

# The eye of something in the sky. Not a drawing of an eye: a wet ball seen through a gap in the storm.
# The ball is worked out as a sphere, so the iris turns on it and foreshortens as it looks about; the iris
# sits behind a clear dome (its floor shifts against its rim) and always fits inside the opening; the lids
# are the clouds themselves, folded and lit by what is under them, and they thin away into the sky with no
# edge. One premultiplied pass: it can darken the sky and light it. The uniforms are the plain eye's.
const SKY_EYE := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_premul_alpha;
uniform float open = 1.0;
uniform vec2 gaze = vec2(0.0);
uniform float dilate = 0.4;
uniform vec3 iris : source_color = vec3(0.55, 0.95, 0.8);
uniform float glow = 1.0;
uniform bool set_in = false;     // held in something built: it keeps its own turn, and has no lids of cloud
uniform bool fleshed = false;    // on a bare wall: it brings its own lids of flesh
uniform float fill = 2.5;        // how much of the quad the eye leaves round itself
uniform float day = 0.0;         // 1 in a bright sky: the cloud about it is paler and thinner, not a hole
uniform vec3 lid : source_color = vec3(0.07, 0.035, 0.1);   // the flesh of a wall eye's lids
%s
float fbm(vec2 q) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * eye_noise(q); q = mat2(vec2(1.62, 1.18), vec2(-1.18, 1.62)) * q + 3.7; a *= 0.5; }
	return v;
}
// Thin branching lines where a warped field crosses its middle.
float veins(vec2 q, float w) {
	q += (vec2(fbm(q * 1.7), fbm(q * 1.7 + 8.3)) - 0.5) * 1.1;
	return smoothstep(w, 0.0, abs(fbm(q) - 0.48));
}
float upper(float x) { float k = clamp(1.0 - pow(abs(x + 0.05 * (1.0 - x * x)), 2.1), 0.0, 1.0); return 0.60 * pow(k, 0.72); }
float lower(float x) { float k = clamp(1.0 - pow(abs(x - 0.08 * (1.0 - x * x)), 2.3), 0.0, 1.0); return -0.50 * pow(k, 0.8); }
void vertex() {
	if (!set_in) {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec2 q = p * fill;
	float t = TIME;
	// The lids' edges, made a little ragged so nothing is a clean curve.
	float rag = (fbm(vec2(q.x * 5.0, 2.0)) - 0.5) * 0.045;
	float seam = -0.10 * (1.0 - q.x * q.x);
	float top = mix(seam, upper(q.x), open) + rag * open;
	float low = mix(seam, lower(q.x), open) + rag * 0.6 * open;
	float in_x = 1.0 - abs(q.x);
	float dist = min(top - q.y, q.y - low);
	if (in_x < 0.0) dist = -length(vec2(in_x, q.y));
	float inside = smoothstep(-0.004, 0.012, dist) * step(0.02, open);

	// ---- the ball
	float R = 1.18;
	vec3 n = vec3(q / R, 0.0);
	n.z = sqrt(max(0.0, 1.0 - dot(n.xy, n.xy)));
	vec3 g = normalize(vec3(gaze.x * 0.9, clamp(gaze.y, -0.07, 0.05) * 0.8, 1.0));
	vec3 gx = normalize(cross(vec3(0.0, 1.0, 0.0), g));
	vec3 gy = cross(g, gx);
	vec2 at = vec2(dot(n, gx), dot(n, gy)) / 0.385;
	float r = length(at);
	vec2 dir = at / max(r, 0.001);
	// The white: never white. Old ivory going to raw at the corners, bruised under the lids.
	float edge = smoothstep(0.25, 1.0, abs(q.x));
	vec3 ball = mix(vec3(0.50, 0.49, 0.45), vec3(0.42, 0.27, 0.25), edge * 0.85);
	ball *= 0.78 + 0.4 * fbm(q * 3.1);
	float v = veins(q * 2.4, 0.022) * 0.9 + veins(q * 5.1 + 4.0, 0.03) * 0.55;
	ball = mix(ball, vec3(0.34, 0.035, 0.04), clamp(v * smoothstep(1.15, 2.3, r + edge * 0.6), 0.0, 0.85));
	// ---- the iris
	vec2 floor_at = at + g.xy * 0.45 * (1.0 - r * r) - q * 0.05;           // its floor lies behind its rim
	float fr = length(floor_at);
	vec2 fd = floor_at / max(fr, 0.001);
	float strand = eye_noise(fd * 19.0 + fr * fd * 3.0) * 0.55 + eye_noise(fd * 43.0 + fr * fd * 5.0 + 7.0) * 0.45;
	float weave = fbm(fd * 6.0 + fr * fd * 7.0);
	float crypt = smoothstep(0.56, 0.72, eye_noise(fd * 8.0 + fr * fd * 6.5 + 3.0)) * smoothstep(0.3, 0.5, fr) * smoothstep(0.95, 0.7, fr);
	float frill = 0.47 + 0.07 * (eye_noise(fd * 12.0) - 0.5);
	vec3 deep = iris * vec3(0.10, 0.26, 0.30);
	vec3 bright = iris * vec3(0.72, 0.98, 0.92);
	vec3 ic = mix(deep, bright, smoothstep(0.28, 0.80, strand * 0.75 + weave * 0.35));
	ic = mix(ic, vec3(0.86, 0.55, 0.17) * (0.45 + strand), smoothstep(frill + 0.1, frill - 0.12, fr) * 0.85);
	ic += bright * 0.5 * smoothstep(0.05, 0.0, abs(fr - frill)) * strand;
	ic *= 1.0 - 0.65 * crypt;
	ic *= mix(1.25, 0.55, smoothstep(0.35, 1.0, r));
	// Light pools on the far side of the dome from where it falls.
	ic *= 0.72 + 0.75 * smoothstep(-0.7, 0.9, dot(dir, normalize(vec2(0.45, -0.9))) * r);
	// The pupil: a slit that swells and narrows, deep black with the strands running into it.
	float tall = 0.80;
	float wide = (0.085 + 0.2 * dilate) * (1.0 + 0.10 * sin(t * 0.7) + 0.05 * sin(t * 2.3));
	float along = clamp(1.0 - pow(abs(floor_at.y) / tall, 1.8), 0.0, 1.0);
	float slit = abs(floor_at.x) - wide * along + (strand - 0.5) * 0.035;
	float hole = smoothstep(0.03, -0.02, slit) * step(abs(floor_at.y), tall);
	ic *= 0.45 + 0.55 * smoothstep(0.0, 0.16, slit);
	ic = mix(ic, vec3(0.0), hole);
	ic = mix(ic, vec3(0.006, 0.014, 0.018), smoothstep(0.80, 1.0, r) * 0.92);
	ball = mix(ball, ic, smoothstep(1.06, 0.93, r));
	ball *= mix(1.0, 0.62, smoothstep(1.35, 1.02, r) * smoothstep(0.94, 1.02, r));
	// Round: it falls away at the sides, and the upper lid's shadow lies across it.
	ball *= 0.30 + 0.78 * pow(n.z, 1.3);
	ball *= 0.16 + 0.84 * smoothstep(0.0, 0.30, top - q.y + (fbm(q * 4.0) - 0.5) * 0.05);
	ball *= 0.45 + 0.55 * smoothstep(0.0, 0.14, q.y - low);
	// Wet: a broken window of light on the dome, its faint echo below, and a line of tears on the lid.
	vec2 w = n.xy - g.xy * 0.35 - vec2(-0.135, 0.17);
	w.x += w.y * 0.35;
	float lamp = smoothstep(0.062, 0.024, length(w * vec2(1.0, 0.72))) * (0.55 + 0.45 * smoothstep(0.35, 0.6, fbm(w * 30.0 + 2.0)));
	ball += vec3(0.80, 0.90, 1.0) * lamp * 0.62;
	ball += bright * smoothstep(0.30, 0.0, length(n.xy - g.xy * 0.35 - vec2(0.11, -0.15))) * 0.10 * step(r, 1.1);
	ball += vec3(0.75, 0.72, 0.74) * smoothstep(0.022, 0.004, abs(q.y - low - 0.022)) * (0.25 + 0.75 * eye_noise(vec2(q.x * 26.0, 1.0))) * 0.34;

	// ---- the lids: cloud, folded round the ball
	float off = max(0.0, -dist);
	vec2 drift = vec2(t * 0.006, t * 0.002);
	float side = q.y > (top + low) * 0.5 ? 1.0 : -1.0;
	vec2 swirl = vec2(atan(q.y * 1.35, q.x), length(q * vec2(0.85, 1.25)));
	// Drawn round the eye like weather round a storm's own.
	float turn = 0.9 / (0.6 + swirl.y) + t * 0.004;
	vec2 cq = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (q * vec2(1.0, 1.35)) * 1.15 + drift;
	cq += (vec2(fbm(cq * 1.3 + 2.0), fbm(cq * 1.3 + 9.0)) - 0.5) * 0.8;
	float cloud = fbm(cq);
	float cloud_up = fbm(cq + vec2(-0.07, 0.11));
	float lit = clamp(0.5 + (cloud - cloud_up) * 2.6, 0.0, 1.0);
	// Folds that follow the lid, deepest over the top one, breaking up as they leave it.
	float wob = (fbm(q * 2.6 + 5.0) - 0.5) * 0.13;
	float crease1 = smoothstep(0.05, 0.0, abs(off - (side > 0.0 ? 0.15 : 0.12) - wob * 0.6)) * smoothstep(1.05, 0.5, abs(q.x));
	float crease2 = smoothstep(0.075, 0.0, abs(off - (side > 0.0 ? 0.33 : 0.24) - wob)) * smoothstep(1.1, 0.3, abs(q.x)) * 0.6;
	float bulge = smoothstep(0.0, 0.07, off) * smoothstep(0.17, 0.07, off);
	vec3 flesh = mix(vec3(0.020, 0.012, 0.026), vec3(0.135, 0.085, 0.125), lit * 0.8 + cloud * 0.2);
	flesh += vec3(0.085, 0.05, 0.075) * bulge * (side > 0.0 ? 1.0 : 0.7);
	flesh *= 1.0 - 0.78 * max(crease1, crease2);
	// The raw rim, and the eye's own light on the cloud about it.
	flesh = mix(flesh, vec3(0.20, 0.055, 0.065) * (0.6 + 0.8 * fbm(q * 14.0)), smoothstep(0.045, 0.004, off) * open);
	flesh += iris * vec3(0.55, 0.85, 0.80) * exp(-off * 6.0) * 0.06 * open * (0.4 + lit);
	flesh += iris * vec3(0.40, 0.70, 0.95) * exp(-off * 1.7) * 0.045 * open * cloud * 2.0;
	float reach = length(q * vec2(0.74, 1.12));
	float torn = smoothstep(1.75, 0.70, reach + (0.5 - cloud) * 1.7);
	torn *= smoothstep(1.0, 0.62, length(p));                          // never as far as the quad's edge
	float cover = max(torn * (0.62 + 0.38 * smoothstep(0.62, 0.0, off)), smoothstep(0.30, 0.05, off));

	// By day the folds are lit from the whole sky and fade into it sooner; the ball stays as it is.
	flesh = mix(flesh, vec3(0.36, 0.40, 0.52) * (0.55 + 0.7 * lit) * (1.0 - 0.45 * max(crease1, crease2)), day * smoothstep(0.02, 0.22, off));
	cover *= mix(1.0, 0.35 + 0.65 * smoothstep(0.30, 0.05, off), day);
	vec3 colour = mix(flesh * cover, ball, inside);
	ALBEDO = colour * glow;
	ALPHA = mix(cover, 1.0, inside);
	if (set_in && fleshed) {
		// Skin, not storm: two lids in the eye's own almond, with lashes, readable open or shut.
		float across = clamp(abs(q.x) / 1.22, 0.0, 1.0);
		float tall = (q.y > seam ? 0.80 : 0.68) * pow(max(0.0, 1.0 - across * across), 0.8) + 0.04;
		float hide = smoothstep(0.05, -0.05, abs(q.y - seam * 0.5) - tall + (0.5 - cloud) * 0.06) * step(across, 0.999);
		vec3 lids = mix(vec3(0.15, 0.11, 0.15), vec3(0.50, 0.40, 0.42), clamp(lit * 0.6 + cloud * 0.4, 0.0, 1.0)) + lid * 0.2;
		lids *= 0.55 + 0.65 * sqrt(max(0.0, 1.0 - across * across - pow((q.y - seam * 0.5) / 0.95, 2.0)));   // the ball under them
		lids *= 1.0 + 0.22 * smoothstep(-0.2, 0.45, q.y);                                             // lit from above
		float fold = seam + 0.56 * (1.0 - across * across) + max(0.0, top - seam) * 0.35;
		lids *= 1.0 - 0.55 * smoothstep(0.05, 0.005, abs(q.y - fold)) * step(across, 0.9);
		lids = mix(lids, vec3(0.45, 0.14, 0.14), smoothstep(0.045, 0.008, off) * open);                // the wet rim
		lids *= 1.0 - 0.75 * smoothstep(0.035, 0.008, abs(q.y - top)) * (1.0 - open) * step(abs(q.x), 1.0);
		// Lashes: down over the lower lid when shut, up and out from the upper when open.
		float away = (q.y - top) * mix(-1.0, 1.0, open);
		float reach_to = 0.21 * (1.0 - across) * (0.55 + 0.9 * eye_noise(vec2(q.x * 17.0, 3.0))) + 0.02;
		float along = away / reach_to;
		float strand_at = abs(fract((q.x + sign(q.x) * away * 0.55) * 11.0) - 0.5);
		float lash = step(0.0, along) * step(along, 1.0) * step(abs(q.x), 0.98) * smoothstep(0.24 * (1.0 - along) + 0.02, 0.0, strand_at);
		ALBEDO = mix(lids * hide, ball, inside) * glow;
		ALBEDO = mix(ALBEDO, vec3(0.015, 0.008, 0.012), lash * 0.95);
		ALPHA = max(max(hide, inside), lash);
	} else if (set_in) {
		// Shut, the lid is the dark of the socket.
		float hollow = smoothstep(1.06, 1.0, length(q * vec2(1.0, 1.55)));
		ALBEDO = mix(vec3(0.012, 0.008, 0.016) * hollow, ball, inside) * glow;
		ALPHA = max(hollow, inside);
	}
}
"""

# An eye `wide` metres across for the sky: the ball takes two fifths of that and the cloud round it the
# rest. Drive "open", "gaze" and "dilate" on the node's material_override.
static func celestial(wide: float, iris: Color = Color(0.55, 0.95, 0.8), open: float = 1.0) -> MeshInstance3D:
	var body := ShaderMaterial.new()
	body.shader = _shader("celestial", SKY_EYE % EYE_CODE)
	body.set_shader_parameter("iris", iris)
	body.set_shader_parameter("open", open)
	body.set_shader_parameter("glow", 1.0)
	body.set_shader_parameter("dilate", 0.4)
	body.set_shader_parameter("gaze", Vector2.ZERO)
	# Every uniform is set here: one left to the shader's default has come through white in an export.
	body.set_shader_parameter("set_in", false)
	body.set_shader_parameter("fleshed", false)
	body.set_shader_parameter("fill", 2.5)
	body.set_shader_parameter("day", 0.0)
	body.set_shader_parameter("lid", Color(0.055, 0.03, 0.07))
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	node.mesh = quad
	node.scale = Vector3.ONE * wide
	node.material_override = body
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -0.75, Vector3.ONE * 1.5)
	return node

# An eye set into a surface: faces its own +z, does not turn. Set its transform, then scale by `wide`.
# It is the sky's eye at wall size, in lids of its own flesh. The quad is the eye and its lids, `wide` across.
static func mounted(wide: float, iris: Color = Color(0.55, 0.9, 0.75), open: float = 1.0) -> MeshInstance3D:
	var node := celestial(wide, iris, open)
	var material: ShaderMaterial = node.material_override
	material.set_shader_parameter("set_in", true)
	material.set_shader_parameter("fleshed", true)
	material.set_shader_parameter("fill", 1.25)
	return node

# The same eye held in something built: `wide` is the eye itself, corner to corner. It looks out along its
# own +z and needs lids of stone or iron round it (psychosis_works.gd `lids`).
static func socketed(wide: float, iris: Color = Color(0.55, 0.95, 0.8)) -> MeshInstance3D:
	var node := celestial(wide * 2.5, iris)
	(node.material_override as ShaderMaterial).set_shader_parameter("set_in", true)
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
