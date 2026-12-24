shader_type spatial;
// The decals of surface/decals.gd: one atlas, laid a hair over the ground and walls.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float strength = 1.0;   // the modes' layers fade in with the mode
varying vec4 tint;

void vertex() {
	tint = COLOR;
	// Pulled toward the eye a little so they never flicker against the surface far away.
	vec3 view = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(view * (1.0 - 0.0012), 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(atlas, UV);
	ALBEDO = c.rgb * tint.rgb;
	ALPHA = c.a * strength;
	ROUGHNESS = mix(0.92, 0.18, tint.a * c.a);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
