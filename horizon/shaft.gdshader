shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
// Sunlight through the arena's own air (horizon/shafts.gd): soft additive blades along the sun's line,
// brightest looking toward the sun, gone close to the eye and far off. Never solid.
uniform vec3 colour = vec3(1.0, 0.9, 0.75);
uniform vec3 sun_dir = vec3(0.3, 0.7, 0.2);   // toward the sun
uniform float power = 0.0;
varying vec3 world;
varying vec3 wn;
varying float phase;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	phase = INSTANCE_CUSTOM.x;
}
void fragment() {
	vec3 to = world - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 v = to / max(dist, 0.01);
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	across = pow(across * across * (3.0 - 2.0 * across), 1.6);   // soft both sides: haze, not a beam
	float ends = smoothstep(0.0, 0.15, UV.y) * pow(1.0 - UV.y, 2.0);   // thickest low down, where the haze is
	float face = smoothstep(0.15, 0.7, abs(dot(normalize(wn), v)));
	float toward = 0.5 + 2.4 * pow(max(dot(v, normalize(sun_dir)), 0.0), 3.0);   // forward scattering
	float reach = smoothstep(6.0, 40.0, dist) * (1.0 - smoothstep(500.0, 1100.0, dist));
	float breathe = 0.65 + 0.35 * sin(TIME * 0.11 + phase * 6.283);
	// Seen against open sky a blade only looks like a streak: keep them to what stands in front of the ground.
	float low = 1.0 - smoothstep(0.02, 0.3, v.y);
	ALBEDO = colour * across * ends * face * toward * reach * breathe * low * power * 0.9;
}
