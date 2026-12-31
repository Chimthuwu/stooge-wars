shader_type spatial;
render_mode cull_back;
// Still town water: canals, lakes and pools. Dark to look into, bright only along the ripples and far off.
uniform float dead = 0.0;
varying vec3 at;
float hash12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}
float swell(vec2 p) {
	return noise(p * 0.9 + vec2(TIME * 0.22, TIME * 0.13)) + 0.55 * noise(p * 2.3 - vec2(TIME * 0.31, TIME * 0.18)) + 0.25 * noise(p * 5.7 + vec2(-TIME * 0.4, TIME * 0.5));
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float calm = 1.0 - smoothstep(20.0, 160.0, length(VERTEX));
	float h = swell(at.xz);
	vec2 tilt = vec2(swell(at.xz + vec2(0.12, 0.0)) - h, swell(at.xz + vec2(0.0, 0.12)) - h) * 0.6 * (0.25 + 0.75 * calm);
	vec3 up = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	vec3 body = COLOR.rgb * (0.55 + 0.35 * h);
	ALBEDO = mix(body, vec3(0.05, 0.035, 0.02), dead);
	ROUGHNESS = 0.16;
	METALLIC = 0.0;
	SPECULAR = 0.55;
}
