shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_mix, depth_draw_never;
// A column of smoke or steam that turns to face the camera about its own upright axis and leans downwind.
// The texture is noise scrolled up the column, so it rises without any particles.

uniform vec3 tint = vec3(0.6, 0.6, 0.62);
uniform vec3 lit = vec3(1.0, 0.95, 0.9);
uniform vec3 haze = vec3(0.6, 0.62, 0.66);
uniform vec3 sun_dir = vec3(0.3, 0.6, 0.2);
uniform vec3 base_glow = vec3(0.0);       // fire under it
uniform float density = 0.8;
uniform float rise = 0.05;
uniform vec2 lean = vec2(0.35, 0.1);
uniform float haze_near = 300.0;
uniform float haze_scale = 1600.0;
uniform float night = 0.0;
uniform float streaks = 0.0;    // rain falling from a cloud base rather than smoke rising

varying vec3 world;
varying float dist;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 3.3) * 0.28 + noise(p * 4.3 + 7.1) * 0.17;
}

void vertex() {
	// Quad from x -0.5..0.5, y 0..1: widen with height, lean downwind, face the camera round Y.
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = VERTEX.y;
	float width = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
	vec3 bend = vec3(lean.x, 0.0, lean.y) * h * h * tall;
	float grow = streaks > 0.5 ? 1.0 : (0.35 + 1.6 * h);
	world = origin + side * VERTEX.x * width * grow + vec3(0.0, h * tall, 0.0) + bend;
	dist = length(world - CAMERA_POSITION_WORLD);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 uv = UV;
	float h = 1.0 - uv.y;
	float x = (uv.x - 0.5) * 2.0;
	float puff = fbm(vec2(uv.x * 3.0, uv.y * 4.0 + TIME * rise * 4.0));
	float body = smoothstep(1.0, 0.25, abs(x) + (puff - 0.5) * 0.9) * smoothstep(0.0, 0.08, h) * (1.0 - smoothstep(0.55, 1.0, h));
	if (streaks > 0.5) {
		puff = fbm(vec2(uv.x * 14.0, uv.y * 0.8 - TIME * 0.6));
		body = smoothstep(1.0, 0.4, abs(x)) * smoothstep(0.0, 0.35, h) * smoothstep(1.0, 0.85, h) * (0.5 + 0.5 * puff);
	}
	float a = clamp(body * density * (0.55 + 0.6 * puff), 0.0, 1.0);
	vec3 col = mix(tint * (0.45 + 0.4 * (1.0 - night)), lit * tint * 1.25, smoothstep(0.3, 0.8, puff) * (1.0 - night * 0.8));
	col += base_glow * pow(1.0 - h, 3.0) * 1.5;
	float f = 1.0 - exp(-max(dist - haze_near, 0.0) / haze_scale);
	col = mix(col, haze, f * 0.85);
	ALBEDO = col;
	ALPHA = a * (1.0 - f * 0.6);
}
