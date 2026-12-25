shader_type spatial;
// Wet blood lying over a zombie's own skin and clothes. `level` is how much of the map is cut away.
render_mode depth_draw_never, cull_back;
uniform sampler2D map : source_color, repeat_enable, filter_linear_mipmap;
uniform float level = 0.6;
void fragment() {
	vec4 g = texture(map, UV * 2.3);
	float a = smoothstep(level, level + 0.12, g.a);
	ALBEDO = g.rgb * 0.7;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	ALPHA = a * 0.9;
}
