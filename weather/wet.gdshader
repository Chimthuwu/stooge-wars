shader_type spatial;
// Laid over the map's own surfaces while it is wet, so no shared material is ever changed.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
#include "cover.gdshaderinc"
uniform float wet;
uniform float rain;
uniform float clock;
uniform vec3 sky_tint : source_color;
uniform vec3 lamp_tint : source_color;
uniform float lamp_glow;
varying vec3 world;
varying vec3 facing;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Rings spreading where drops land in standing water.
float rings(vec2 p, float offset) {
	vec2 cell = floor(p);
	float age = fract(clock * 1.3 + hash(cell + offset));
	vec2 middle = cell + 0.25 + 0.5 * vec2(hash(cell + offset + floor(clock * 1.3 + hash(cell + offset))), hash(cell.yx + offset));
	float r = length(p - middle);
	return smoothstep(0.035, 0.0, abs(r - age * 0.28)) * (1.0 - age);
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX += NORMAL * (0.007 / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));      // over any surface seams.gd has raised
}
void fragment() {
	float level = smoothstep(0.75, 0.97, facing.y);
	vec2 look_at = world.xz + facing.xz * 1.8;
	if (world.y < cover_at(look_at) - 0.45) discard;
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	float grazing = pow(1.0 - clamp(dot(view, facing), 0.0, 1.0), 3.0);
	float puddle = level * smoothstep(0.60 - wet * 0.16, 0.72 - wet * 0.10, noise(world.xz * 0.16) * 0.7 + noise(world.xz * 0.55) * 0.3) * smoothstep(0.25, 0.8, wet);
	float ripple = 0.0;
	if (rain > 0.02 && level > 0.5) ripple = (rings(world.xz * 1.9, 0.0) + rings(world.xz * 2.7 + 17.3, 5.0)) * rain * (0.25 + puddle);
	float film = wet * mix(0.45, 1.0, level);
	ALBEDO = sky_tint * (grazing * (0.10 + puddle * 0.30) + ripple * 0.35);
	ALPHA = clamp(film * (0.22 + grazing * 0.30) + puddle * 0.34 + ripple * 0.4, 0.0, 0.82);
	ROUGHNESS = mix(mix(0.42, 0.24, level), 0.04, puddle);
	METALLIC = 0.1 + puddle * 0.45;
	SPECULAR = 0.7;
	// Lamp light broken into long smears that run toward whoever is looking.
	vec2 ahead = normalize(-view.xz + vec2(0.0001));
	vec2 across = vec2(-ahead.y, ahead.x);
	vec2 smear = vec2(dot(world.xz, across) * 0.9, dot(world.xz, ahead) * 0.07);
	float streak = smoothstep(0.62, 0.85, noise(smear + vec2(noise(world.xz * 1.6 + clock * 0.7) * 0.25, 0.0)));
	EMISSION = lamp_tint * streak * grazing * level * wet * lamp_glow * (0.3 + puddle);
}
