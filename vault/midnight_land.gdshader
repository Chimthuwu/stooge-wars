shader_type spatial;
// The mountain. COLOR.rgb is the tint of ground somebody made (paving, beaten earth) and COLOR.a how
// much of it there is; the rest is forest floor, with bare rock wherever it is steep.
// (lamp_level is read by the weather, which wets any surface whose shader names it.)
uniform float lamp_level = 1.0;
uniform sampler2D concrete_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 place;
varying vec3 up;
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}
void fragment() {
	vec2 g = place.xz;
	float broad = texture(concrete_tex, g / 73.0).r;
	float mid = texture(concrete_tex, g / 17.0).r;
	float fine = texture(road_tex, g / 2.1).r * 2.0;
	vec3 moss = vec3(0.115, 0.165, 0.060);
	vec3 needles = vec3(0.175, 0.125, 0.075);
	vec3 grass = vec3(0.175, 0.215, 0.075);
	vec3 floor_ = mix(needles, moss, smoothstep(0.55, 0.80, mid));
	floor_ = mix(floor_, grass, smoothstep(0.66, 0.84, broad) * 0.8);
	floor_ *= mix(0.55, 1.35, clamp(fine, 0.0, 1.4) / 1.4);
	// Rock: beds lying nearly flat, seen on the faces, and wet streaks down them.
	vec3 w = abs(normalize(up));
	vec3 side = w.x > w.z ? vec3(place.z, place.y, 0.0) : vec3(place.x, place.y, 0.0);
	float face = texture(concrete_tex, side.xy / vec2(9.0, 5.0)).r;
	float grain = texture(road_tex, side.xy / 3.1).r * 2.0;
	float bed = place.y * 0.55 + broad * 5.0 + face * 1.6;
	float lay = abs(fract(bed) - 0.5) * 2.0;
	vec3 rock = mix(vec3(0.125, 0.120, 0.110), vec3(0.215, 0.205, 0.185), face);
	rock *= mix(0.86, 1.04, smoothstep(0.0, 0.55, lay)) * mix(0.62, 1.2, grain) * mix(0.75, 1.1, mid);
	rock = mix(rock, moss * 1.2, smoothstep(0.35, 0.80, up.y + (broad - 0.7) * 0.6) * 0.75);
	float steep = 1.0 - smoothstep(0.70, 0.84, up.y + (mid - 0.7) * 0.25);
	vec3 made = COLOR.rgb * mix(0.62, 1.2, clamp(fine, 0.0, 1.3) / 1.3) * mix(0.8, 1.1, mid);
	ALBEDO = mix(mix(floor_, made, COLOR.a), rock, steep);
	ROUGHNESS = mix(0.98, 0.86, steep);
	SPECULAR = 0.25;
}
