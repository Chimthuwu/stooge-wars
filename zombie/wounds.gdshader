shader_type spatial;
// Wet blood lying over a zombie's own skin and clothes. `level` is how much of the map is cut away.
render_mode depth_draw_never, cull_back;
uniform sampler2D map : source_color, repeat_enable, filter_linear_mipmap;
uniform float level = 0.6;
void fragment() {
	vec4 g = texture(map, UV * 3.1);
	vec4 fine = texture(map, UV * 11.0 + 0.37);
	float h = g.a * 0.78 + fine.a * 0.22;
	float a = smoothstep(level, level + 0.16, h);
	// Fresh in the thick of it, dried brown and dull toward the edges.
	float wet = smoothstep(level + 0.12, level + 0.3, h);
	ALBEDO = mix(vec3(0.085, 0.012, 0.010), g.rgb * vec3(0.55, 0.5, 0.5), wet);
	ROUGHNESS = mix(0.85, 0.38, wet);
	SPECULAR = mix(0.2, 0.5, wet);
	ALPHA = a * 0.88;
}
