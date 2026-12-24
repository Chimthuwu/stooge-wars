shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_opaque;
// The open sea from where an arena's own water ends out to the horizon. It takes the sky's colours by
// angle (Fresnel), throws back a road of light under the sun or moon, and fades into the horizon haze
// so the sea never stops short of the sky.

uniform vec3 deep = vec3(0.04, 0.16, 0.2);
uniform vec3 shallow = vec3(0.1, 0.32, 0.34);
uniform vec3 haze = vec3(0.6, 0.62, 0.66);
uniform vec3 zenith = vec3(0.2, 0.3, 0.5);
uniform vec3 sun_dir = vec3(0.3, 0.3, -0.8);
uniform vec3 sun_colour = vec3(1.0, 0.85, 0.65);
uniform vec3 glints = vec3(1.0, 0.9, 0.7);
uniform float night = 0.0;
uniform float haze_near = 300.0;
uniform float haze_scale = 1800.0;
uniform float haze_max = 0.9;
uniform float rough = 0.5;
uniform vec3 inner_tint = vec3(0.0);   // the arena's own water colour, matched at the seam
uniform float inner_r = 200.0;
uniform vec2 centre = vec2(0.0);

varying vec3 world;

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

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 to = world - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 dir = to / max(dist, 0.01);
	// Ripples: two scrolling noises tilt the normal; they fade with range so the far sea is calm and stable.
	vec2 p = world.xz * 0.035;
	float fade = 1.0 - smoothstep(200.0, 1400.0, dist);
	float a = noise(p + vec2(TIME * 0.05, TIME * 0.03)) - noise(p * 1.9 - vec2(TIME * 0.04, 0.0));
	float b = noise(p.yx * 1.3 + vec2(0.0, TIME * 0.06)) - noise(p * 2.7 + 3.0);
	vec3 n = normalize(vec3(a * rough * 0.35 * fade, 1.0, b * rough * 0.35 * fade));
	float fres = pow(1.0 - max(dot(-dir, n), 0.0), 4.0);
	vec3 r = reflect(dir, n);
	vec3 sky = mix(haze, zenith, smoothstep(0.0, 0.5, r.y));
	vec3 body = mix(shallow, deep, smoothstep(0.0, 0.6, -dir.y + 0.1));
	body *= mix(1.0, 0.35, night);
	vec3 col = mix(body, sky, clamp(fres * 0.85 + 0.12, 0.0, 1.0));
	vec3 s = normalize(sun_dir);
	float spec = pow(max(dot(r, s), 0.0), mix(60.0, 260.0, fade));
	float sparkle = mix(1.0, smoothstep(0.55, 0.95, noise(world.xz * 0.4 + TIME * 0.5)), fade);
	col += glints * sun_colour * spec * sparkle * smoothstep(-0.05, 0.05, s.y + 0.04) * 1.6;
	float f = haze_max * (1.0 - exp(-max(dist - haze_near, 0.0) / haze_scale));
	col = mix(col, haze, f);
	float seam = 1.0 - smoothstep(inner_r, inner_r + 120.0, length(world.xz - centre));
	col = mix(col, inner_tint, seam * step(0.001, dot(inner_tint, vec3(1.0))) * 0.6);
	ALBEDO = col;
}
