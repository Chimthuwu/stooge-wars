shader_type spatial;
// Water coming off the edges of decks, roofs and balconies for as long as they are still wet.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
uniform float clock;
uniform float amount;
uniform vec3 tint : source_color;
varying float fade;
float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 top = MODEL_MATRIX[3].xyz;
	float drop = INSTANCE_CUSTOM.r;
	float t = fract(clock * (0.45 + hash(id) * 0.5) + hash(id + 0.4));
	vec3 p = top - vec3(0.0, drop * t * t, 0.0);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - p));
	bool show = hash(id + 0.13) < amount && distance(CAMERA_POSITION_WORLD, p) < 45.0;
	VERTEX = show ? p + side * (UV.x - 0.5) * 0.022 + vec3(0.0, (0.5 - UV.y) * (0.05 + t * 0.3), 0.0) : vec3(0.0, -500.0, 0.0);
	fade = 1.0 - t * 0.4;
}
void fragment() {
	ALBEDO = tint;
	ALPHA = 0.55 * fade;
}
