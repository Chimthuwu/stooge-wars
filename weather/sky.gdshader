shader_type sky;
// Gradient, sun, moon, stars, moving cloud and a far skyline whose windows come on at night.
uniform vec3 zenith;
uniform vec3 horizon;
uniform vec3 sun_colour;
uniform vec3 sun_dir;
uniform float night;
uniform float cloud;
uniform float flash;
uniform float drift;
uniform float skyline;      // 0 none, 1 all round, 2 inland only (the sea is to the south)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += noise(p) * a; p = p * 2.03 + vec2(11.7, 5.3); a *= 0.5; }
	return v;
}
void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon, zenith, pow(up, 0.55));
	float d = max(dot(EYEDIR, sun_dir), 0.0);
	float clear_sky = 1.0 - smoothstep(0.45, 0.95, cloud);
	col += sun_colour * (pow(d, 6.0) * 0.28 * (1.0 - night * 0.7) + pow(d, 90.0) * 0.35) * (0.35 + 0.65 * clear_sky);
	col += sun_colour * smoothstep(0.99928, 0.99965, d) * 3.0 * clear_sky;
	vec3 cell = floor(EYEDIR * 320.0);
	float pick = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float star = step(0.9975, pick) * smoothstep(0.08, 0.3, EYEDIR.y) * smoothstep(0.6, 1.0, night);
	col += vec3(0.75, 0.82, 1.0) * star * clear_sky * (0.3 + 0.7 * fract(pick * 977.0));
	if (EYEDIR.y > 0.0) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.16) * 1.15 + vec2(drift, drift * 0.35);
		float n = fbm(uv);
		float cover = smoothstep(0.78 - cloud * 0.72, 1.02 - cloud * 0.5, n) * smoothstep(0.0, 0.12, EYEDIR.y);
		vec3 lit = mix(horizon, vec3(1.0), 0.5 * (1.0 - night)) * (1.0 - 0.45 * smoothstep(0.55, 0.95, cloud));
		lit += sun_colour * pow(d, 4.0) * 0.45 * (1.0 - night);
		lit = mix(lit, zenith * 0.9 + horizon * 0.25, night * 0.75);
		lit *= 0.72 + 0.45 * fbm(uv * 2.6 + 4.0);
		col = mix(col, lit, cover * (0.55 + 0.45 * cloud));
		col += vec3(0.75, 0.8, 1.0) * flash * (0.25 + cover * fbm(uv * 0.8 + 9.0) * 1.3);
	}
	if (skyline > 0.5) {
		float round_ = atan(EYEDIR.x, EYEDIR.z) / TAU + 0.5;
		float inland = skyline > 1.5 ? smoothstep(0.25, -0.15, EYEDIR.z) : 1.0;
		float block = floor(round_ * 140.0);
		float tall = (0.018 + 0.075 * pow(hash(vec2(block, 3.0)), 2.2)) * inland * (0.7 + 0.3 * step(0.15, fract(round_ * 140.0)));
		if (EYEDIR.y < tall && EYEDIR.y > -0.02 && inland > 0.02) {
			vec3 body = mix(horizon * 0.55, zenith * 0.6, 0.35) * (1.0 - night * 0.55);
			vec2 win = vec2(floor(round_ * 1100.0), floor(EYEDIR.y * 240.0));
			float on = step(1.0 - 0.28 * night, hash(win)) * step(0.35, fract(round_ * 1100.0)) * step(0.4, fract(EYEDIR.y * 240.0));
			col = mix(body, vec3(1.0, 0.72, 0.4), on * 0.8);
		}
	}
	col = mix(col, horizon * 0.45, clamp(-EYEDIR.y * 5.0, 0.0, 1.0));
	COLOR = col;
}
