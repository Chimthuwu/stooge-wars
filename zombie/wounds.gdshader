shader_type spatial;
// Wet blood lying over a zombie's own skin and clothes. `level` is how much of the map is cut away.
render_mode depth_draw_never, cull_back;
uniform sampler2D map : source_color, repeat_enable, filter_linear_mipmap;
uniform float level = 0.6;
varying vec3 rest;
void vertex() { rest = CUSTOM0.xyz; }
void fragment() {
	// Two slanted slices through the body at rest, so a patch runs on over every seam in the texture.
	vec2 u = rest.xy * 1.35 + rest.z * vec2(0.83, 0.57);
	vec2 w = rest.zy * 1.15 + rest.x * vec2(-0.61, 0.79) + 0.41;
	vec4 g = mix(texture(map, u), texture(map, w), 0.5);
	float fine = texture(map, u * 4.3 + 0.37).a;
	float h = clamp((g.a - 0.5) * 1.45 + 0.5, 0.0, 1.0) * 0.8 + fine * 0.2;
	float a = smoothstep(level, level + 0.16, h);
	// Fresh in the thick of it, dried brown and dull toward the edges.
	float wet = smoothstep(level + 0.12, level + 0.3, h);
	ALBEDO = mix(vec3(0.085, 0.012, 0.010), g.rgb * vec3(0.55, 0.5, 0.5), wet);
	ROUGHNESS = mix(0.85, 0.38, wet);
	SPECULAR = mix(0.2, 0.5, wet);
	ALPHA = a * 0.88;
}
