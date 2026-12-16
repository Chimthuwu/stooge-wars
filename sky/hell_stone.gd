extends RefCounted
# The stone of Crawling Out of Hell: one masonry shader for every worked surface of the Undercrypt and the
# Expanse (sky/hell_build.gd), with the madness the visions push into it (sky/hell_visions.gd). It was kept
# in the crypt room's file while that room stood; the room is gone, its stone is not.
#
# Everything is one lit stone, told apart by vertex colour; alpha says how it is worked (coursed, dressed,
# paving). Tinted copies are made for the plain boxes of the passages, which carry no colour of their own.

# ---------------------------------------------------------------- materials

static var stone: ShaderMaterial
static var fire_material: ShaderMaterial
static var beam_material: ShaderMaterial

# Everything in the room is one lit stone, told apart by vertex colour; alpha says how it is worked.
static func masonry() -> ShaderMaterial:
	if stone == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
uniform vec3 tint = vec3(1.0);
uniform float madness = 0.0;      // sky/hell_visions.gd: how far gone you are
uniform float floor_y = 0.0;
varying vec3 p;
varying vec3 wn;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The room breathes. One field for every stone, so nothing comes apart; the floor lies still.
	float free = smoothstep(0.4, 3.0, p.y - floor_y) * madness;
	float lung = sin(TIME * 1.15 + p.z * 0.16);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(sin(p.y * 0.9 + TIME * 0.6) * 0.05, -0.1 * lung, cos(p.y * 0.8 + p.x * 0.3 + TIME * 0.5) * 0.05)) * free;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float h3(vec3 q) { q = fract(q * vec3(0.1031, 0.1130, 0.0973)); q += dot(q, q.yzx + 19.19); return fract((q.x + q.y) * q.z); }
float noise(vec3 q) {
	vec3 i = floor(q); vec3 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void fragment() {
	vec3 a = abs(wn);
	float big = noise(p * 0.45);
	float mid = noise(p * 2.1);
	float fine = noise(p * 9.0);
	float joint = 1.0;
	float away = length(VERTEX);
	float block = 0.5;
	float eye = 0.0; vec3 eye_tone = vec3(0.0); float eye_glow = 0.0;
	bool flat_up = a.y > 0.7;
	if (COLOR.a > 0.9) {                         // walls and drums: courses, broken joint
		vec2 q = vec2(a.x > a.z ? p.z : p.x, p.y) * vec2(0.85, 1.9);
		float row = floor(q.y);
		q.x = q.x + 0.5 * mod(row, 2.0) + 0.23 * h3(vec3(row, 3.0, 1.0));
		vec2 e = min(fract(q), 1.0 - fract(q)) / vec2(0.85, 1.9);
		joint = smoothstep(0.004, 0.034, min(e.x, e.y) - 0.014 * mid);
		block = h3(vec3(floor(q.x), row, 7.0));
		// Some of the blocks are looking at you.
		float odd = h3(vec3(floor(q.x), row, 23.0));
		if (odd > 0.9 && madness > 0.25) {
			float wake = smoothstep(0.25 + (odd - 0.9) * 5.0, 0.4 + (odd - 0.9) * 5.0, madness);
			float blink = smoothstep(0.0, 0.08, abs(fract(TIME * (0.07 + odd * 0.09) + odd * 37.0) - 0.5) - 0.02);
			vec2 l = (fract(q) - 0.5) / vec2(0.85, 1.9);
			vec3 to = CAMERA_POSITION_WORLD - p;
			vec2 look = normalize(vec3(a.x > a.z ? to.z : to.x, to.y, 2.0 + 0.0 * odd)).xy;
			float lid = 0.15 * (1.0 - pow(min(abs(l.x) / 0.3, 1.0), 2.0)) * wake * blink;
			eye = smoothstep(0.0, 0.012, lid - abs(l.y)) * step(abs(l.x), 0.3);
			float r = length(l - look * vec2(0.13, 0.06));
			float veins2 = smoothstep(0.42, 0.5, noise(vec3(l * 34.0, odd * 9.0))) * smoothstep(0.08, 0.3, r);
			eye_tone = mix(vec3(0.46, 0.4, 0.3), vec3(0.4, 0.02, 0.01), veins2 * 0.8);
			eye_tone = mix(eye_tone, vec3(0.5, 0.17, 0.01), smoothstep(0.098, 0.088, r));
			eye_tone = mix(eye_tone, vec3(0.002), smoothstep(0.018, 0.01, abs((l - look * vec2(0.13, 0.06)).x)) * smoothstep(0.085, 0.075, r));   // a goat would have it lying down
			eye_glow = smoothstep(0.1, 0.06, r) * 0.5 + 0.07;
			joint = mix(joint, 0.0, smoothstep(0.05, 0.0, abs(abs(l.y) - lid)) * wake * step(abs(l.x), 0.32) * 0.8);
		}
	} else if (COLOR.a > 0.7 && flat_up) {       // paving: long flags, laid across
		vec2 q = p.xz * vec2(0.62, 1.05);
		float row = floor(q.y);
		q.x = q.x + 0.37 * h3(vec3(row, 5.0, 2.0)) + 0.5 * mod(row, 2.0);
		vec2 e = min(fract(q), 1.0 - fract(q)) / vec2(0.62, 1.05);
		joint = smoothstep(0.004, 0.032, min(e.x, e.y) - 0.015 * mid);
		block = h3(vec3(floor(q.x), row, 11.0));
	}
	joint = mix(joint, 0.82, smoothstep(45.0, 130.0, away));      // too far to see a joint: no shimmer
	vec3 tone = COLOR.rgb * tint * (0.66 + 0.32 * block + 0.3 * mid + 0.16 * (fine - 0.5));
	tone = mix(tone, tone * vec3(0.72, 0.8, 0.7), smoothstep(0.5, 0.8, big) * 0.6);
	// Water has been coming down these walls for a long time.
	float run = noise(vec3(p.x * 2.6, p.y * 0.16, p.z * 2.6)) * (1.0 - a.y);
	float damp = smoothstep(0.52, 0.78, run) + (flat_up ? smoothstep(0.55, 0.75, big) : 0.0);
	tone *= 1.0 - 0.42 * clamp(damp, 0.0, 1.0);
	tone *= mix(0.5, 1.0, joint);
	float wet = clamp(damp, 0.0, 1.0) * joint;
	if (madness > 0.02) {
		// Veins under the face of the stone, filling on the beat; and blood out of the joints, coming down.
		float ridge = 1.0 - abs(noise(p * 1.35 + vec3(0.0, 3.0, 0.0)) * 2.0 - 1.0);
		float fork = 1.0 - abs(noise(p * 3.1) * 2.0 - 1.0);
		float beat = 0.55 + 0.45 * pow(max(0.0, sin(TIME * 3.3)), 3.0);
		float vein = smoothstep(0.9, 0.985, max(ridge, fork * 0.97)) * smoothstep(0.2, 0.75, madness);
		tone = mix(tone, vec3(0.16, 0.012, 0.018) * (0.6 + beat), vein * 0.8);
		float fall = noise(vec3(p.x * 5.5, p.y * 0.42 + TIME * 0.16, p.z * 5.5)) * (1.0 - a.y) + 0.12 * noise(p * vec3(14.0, 1.0, 14.0));
		float seep = smoothstep(1.02 - madness * 0.5, 1.1 - madness * 0.5, fall);
		tone = mix(tone, vec3(0.13, 0.006, 0.008), seep);
		wet = max(wet, seep);
	}
	tone = mix(tone, eye_tone, eye);
	ALBEDO = tone;
	ROUGHNESS = mix(mix(0.94, 0.5, wet), 0.12, eye);
	SPECULAR = 0.35;
	if (COLOR.a < 0.1) EMISSION = COLOR.rgb;
	EMISSION += eye_tone * eye * eye_glow;
	// Chisel marks and joints as relief, taken from the picture itself.
	float height = joint * 0.035 + fine * 0.014 + mid * 0.022 + block * 0.012;
	vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL); vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	float far = 1.0 - smoothstep(9.0, 24.0, length(VERTEX));
	vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2) * far;
	if (abs(det) > 1e-9) NORMAL = normalize(abs(det) * NORMAL - grad);
}
"""
		stone = ShaderMaterial.new()
		stone.shader = shader
	return stone

# The same stone for the plain boxes of the passages beyond, which carry no colours of their own.
static var tinted := {}
static func stone_of(tint: Vector3) -> ShaderMaterial:
	if not tinted.has(tint):
		var made: ShaderMaterial = masonry().duplicate()
		made.set_shader_parameter("tint", tint)
		tinted[tint] = made
	return tinted[tint]

# How mad the stones are: 0 as built, 1 all eyes.
static func set_madness(amount: float, floor_height: float) -> void:
	for made in [masonry()] + tinted.values():
		made.set_shader_parameter("madness", amount)
		made.set_shader_parameter("floor_y", floor_height)
