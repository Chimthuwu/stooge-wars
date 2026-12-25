shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

// Still, brown-green swamp water: slow ripples, scum in the slack places, never clear enough to see far.
uniform vec3 deep : source_color = vec3(0.045, 0.055, 0.032);
uniform vec3 scum : source_color = vec3(0.13, 0.17, 0.055);

varying vec3 spot;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = spot.xz;
	float a = noise(p * 0.7 + vec2(TIME * 0.11, TIME * 0.07));
	float b = noise(p * 1.9 - vec2(TIME * 0.09, TIME * 0.13));
	float patches = smoothstep(0.55, 0.78, noise(p * 0.12) * 0.65 + noise(p * 0.55) * 0.35);
	float flecks = step(0.52, noise(p * 7.0)) * patches;
	ALBEDO = mix(deep, scum, flecks);
	ALPHA = mix(0.90, 0.98, flecks);
	ROUGHNESS = mix(0.07, 0.95, flecks);
	METALLIC = 0.25 * (1.0 - flecks);
	vec3 bump = vec3((a - 0.5) * 0.22, 0.0, (b - 0.5) * 0.22) * (1.0 - flecks);
	NORMAL = normalize((VIEW_MATRIX * vec4(vec3(0.0, 1.0, 0.0) + bump, 0.0)).xyz);
}
