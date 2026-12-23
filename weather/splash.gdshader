shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
#include "cover.gdshaderinc"
uniform float clock;
uniform float rain;
uniform vec3 tint : source_color;
varying float age;
float hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
void vertex() {
	float id = float(INSTANCE_ID);
	float beat = clock * 3.2 + hash(id);
	float turn = floor(beat);
	age = fract(beat);
	vec2 box = vec2(34.0);
	vec2 centre = CAMERA_POSITION_WORLD.xz - INV_VIEW_MATRIX[2].xz * 9.0;
	vec2 xz = mod(vec2(hash(id + turn * 0.017), hash(id + 0.5 + turn * 0.031)) * box - centre, box) + centre - box * 0.5;
	float ground = cover_at(xz);
	bool show = hash(id + 0.13) < rain && ground < CAMERA_POSITION_WORLD.y + 6.0;
	float size = 0.04 + age * 0.1;
	VERTEX = show ? vec3(xz.x + VERTEX.x * size, ground + 0.05 + abs(VERTEX.y) * sin(age * PI) * 0.12, xz.y + VERTEX.y * size) : vec3(0.0, -500.0, 0.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint;
	ALPHA = smoothstep(0.35, 0.0, abs(r - 0.7)) * (1.0 - age) * 0.55;
}
