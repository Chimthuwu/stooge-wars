shader_type spatial;
// Every kind of ground between the roads. UV2.y picks it: 0 worn asphalt, 1 paving, 2 grass,
// 3 cast concrete with joints, 4 gravel, 5 tiles. COLOR is its tint. (lamp_level is read by the
// weather, which wets any surface whose shader names it.)
uniform float lamp_level = 1.0;
uniform sampler2D concrete_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D walk_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 place;
varying flat float style;
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	style = UV2.y;
}
void fragment() {
	int st = int(style + 0.5);
	vec2 g = place.xz;
	float broad = texture(concrete_tex, g / 61.0).r;
	float fine = texture(concrete_tex, g / 7.3).r;
	vec3 c = COLOR.rgb;
	vec2 soft = max(fwidth(g), vec2(0.004));
	float near = 1.0 - clamp(max(soft.x, soft.y) * 3.0, 0.0, 1.0);
	ROUGHNESS = 0.92;
	if (st == 0) {
		c *= texture(road_tex, g / 6.0).r * 2.0;
		// Patches and old repairs.
		vec2 k = floor(g / vec2(9.0, 7.0));
		float patch_ = fract(sin(dot(k, vec2(12.98, 78.23))) * 43758.5);
		vec2 f = fract(g / vec2(9.0, 7.0));
		if (patch_ > 0.80 && f.x > 0.12 && f.x < 0.7 && f.y > 0.2 && f.y < 0.75) c *= 0.78;
		c *= mix(0.72, 1.18, smoothstep(0.5, 0.85, broad)) * mix(0.86, 1.08, fine);
	} else if (st == 1) {
		c *= texture(walk_tex, g / 4.0).r * mix(0.78, 1.08, smoothstep(0.5, 0.85, broad)) * mix(0.8, 1.1, fine);
	} else if (st == 2) {
		float blades = texture(road_tex, g / 1.7).r;
		c *= mix(0.55, 1.45, blades) * mix(0.72, 1.22, smoothstep(0.55, 0.85, broad));
		c = mix(c, vec3(0.36, 0.29, 0.20), smoothstep(0.60, 0.50, fine) * 0.35);
		ROUGHNESS = 1.0;
	} else if (st == 3) {
		vec2 j = abs(fract(g / 4.0) - 0.5) * 4.0;
		float seam = smoothstep(2.0 - 0.03 - soft.x, 2.0 - 0.015, max(j.x, j.y)) * near;
		c *= texture(concrete_tex, g / 5.0).r * 1.35 * mix(0.75, 1.1, smoothstep(0.5, 0.85, broad)) * (1.0 - 0.55 * seam);
	} else if (st == 4) {
		c *= mix(0.6, 1.35, texture(road_tex, g / 2.3).r) * mix(0.8, 1.1, broad);
		ROUGHNESS = 1.0;
	} else {
		vec2 k = floor(g / 0.6);
		vec2 j = abs(fract(g / 0.6) - 0.5);
		c *= mix(0.92, 1.0, mod(k.x + k.y, 2.0)) * (1.0 - 0.4 * near * smoothstep(0.46, 0.49, max(j.x, j.y))) * mix(0.85, 1.05, fine);
		ROUGHNESS = 0.45;
	}
	ALBEDO = c;
	SPECULAR = 0.3;
}
