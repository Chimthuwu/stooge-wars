shader_type spatial;
render_mode unshaded, depth_draw_never, blend_mix;

// One small patch per work light. The reflected bulb is a virtual point
// below the road, so its streak follows the eye without a second camera.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float alarm = 0.0;
varying vec3 offset;
varying vec3 world;

void vertex() {
	offset = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	vec3 eye = CAMERA_POSITION_WORLD - world;
	float far_fade = 1.0 - smoothstep(30.0, 58.0, length(eye));
	float edge = 1.0 - smoothstep(0.55, 0.99, length(UV * 2.0 - 1.0));
	float pool = texture(grain, p * 0.075).r;
	float grit = texture(grain, p * 0.46).r;
	float wave = texture(grain, p * vec2(0.18, 0.8) + vec2(0.0, TIME * 0.037)).r;
	float wet = smoothstep(0.40, 0.56, 0.62 * pool + 0.38 * grit);
	vec3 view = normalize(eye);
	vec3 bulb = normalize(vec3(-offset.x, 5.14, -offset.z));
	vec3 h = normalize(view + bulb);
	vec2 slope = h.xz + vec2(grit - 0.5, wave - 0.5) * 0.24;
	float shine = 1.0 / (1.0 + dot(slope, slope) * 240.0);
	float streak = shine * (0.4 + wave) * (1.0 + 0.75 * alarm);
	float sky = (1.0 - abs(view.y)) * (0.32 + grit * 0.8);
	ALBEDO = vec3(0.22, 0.36, 0.42) * sky + vec3(1.7, 0.22, 0.055) * streak;
	ALPHA = edge * far_fade * wet * (0.56 + 0.39 * shine) * step(0.0, eye.y);
}
