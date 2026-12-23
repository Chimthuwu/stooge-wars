shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
#include "cover.gdshaderinc"
uniform float clock;
uniform float rain;
uniform vec2 wind;
uniform vec3 tint : source_color;
varying float fade;
float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 box = vec3(36.0, 26.0, 36.0);
	vec3 seed = vec3(hash(id), hash(id + 0.31), hash(id + 0.67));
	float speed = 17.0 + hash(id + 0.9) * 7.0;
	vec3 centre = CAMERA_POSITION_WORLD - INV_VIEW_MATRIX[2].xyz * 9.0;
	vec3 p;
	p.xz = mod(seed.xz * box.xz + wind * clock - centre.xz, box.xz) + centre.xz - box.xz * 0.5;
	p.y = mod(seed.y * box.y - clock * speed - centre.y, box.y) + centre.y - box.y * 0.5;
	vec3 along = normalize(vec3(wind.x, -speed, wind.y));
	vec3 side = normalize(cross(along, CAMERA_POSITION_WORLD - p));
	float away = length(CAMERA_POSITION_WORLD - p);
	bool show = hash(id + 0.13) < rain && p.y > cover_at(p.xz) + 0.1 && away > 1.2;
	VERTEX = show ? p + side * VERTEX.x * 0.014 - along * VERTEX.y * (0.45 + rain * 0.35) : vec3(0.0, -500.0, 0.0);
	fade = clamp(1.0 - away / 22.0, 0.15, 1.0);
}
void fragment() {
	ALBEDO = tint;
	ALPHA = 0.36 * fade;
}
