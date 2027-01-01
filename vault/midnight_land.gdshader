shader_type spatial;
// The mountain. COLOR.rgb is the tint of ground somebody made (paving, beaten earth) and COLOR.a how
// much of it there is; the rest is forest floor, with bare rock wherever it is steep.
// (lamp_level is read by the weather, which wets any surface whose shader names it.)
uniform float lamp_level = 1.0;
uniform sampler2D concrete_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// The photographed forest floor and rock face, once surface/surface.gd has bound them (else as before).
uniform bool sets_bound = false;
uniform sampler2D litter_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // forest floor
uniform sampler2D litter_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter_r : repeat_enable, filter_linear_mipmap;
uniform vec3 litter_mean = vec3(0.5);
uniform float litter_ao = 1.0;
uniform float litter_size = 2.0;
uniform bool litter_organic = true;
uniform sampler2D rock_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // rock face
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_r : repeat_enable, filter_linear_mipmap;
uniform vec3 rock_mean = vec3(0.5);
uniform float rock_ao = 1.0;
uniform float rock_size = 2.0;
uniform bool rock_organic = true;
varying vec3 place;
varying vec3 up;

// A photographed set (art/surface/, bound by surface/surface.gd): its colour over its own mean, the
// normal as a bend in the plane, AO and roughness; organic sets take a second, turned sample.
float sv_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float sv_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sv_hash(i), sv_hash(i + vec2(1, 0)), f.x), mix(sv_hash(i + vec2(0, 1)), sv_hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 sample_set(sampler2D sa, sampler2D sn, sampler2D sr, vec3 mean, float ao, vec2 uv, bool organic, out vec2 bend, out vec2 ar) {
	vec3 c = texture(sa, uv).rgb;
	vec3 nm = texture(sn, uv).rgb;
	vec3 r = texture(sr, uv).rgb;
	if (organic) {
		float w = smoothstep(0.38, 0.62, sv_noise(uv * 0.37 + 1.7));
		if (w > 0.002) {
			mat2 turn = mat2(vec2(0.799, -0.602), vec2(0.602, 0.799));
			vec2 uv2 = turn * uv * 0.87 + vec2(0.31, 0.57);
			vec3 n2 = texture(sn, uv2).rgb;
			vec2 b2 = transpose(turn) * (n2.xy * 2.0 - 1.0);
			c = mix(c, texture(sa, uv2).rgb, w);
			nm = mix(nm, vec3(b2 * 0.5 + 0.5, n2.z), w);
			r = mix(r, texture(sr, uv2).rgb, w);
		}
	}
	bend = nm.xy * 2.0 - 1.0;
	ar = vec2(clamp(r.r / max(ao, 0.2), 0.0, 1.4), r.g);   // AO over its own mean, so it shades without darkening
	return clamp(c / max(mean, vec3(0.02)), vec3(0.0), vec3(3.0));
}
float lum3(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

uniform float seam_lift = 0.0;           // metres this stands proud of what lies in the same plane (seams.gd)
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
	VERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));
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
	vec2 fb = vec2(0.0); vec2 far_ = vec2(1.0, 0.95);
	if (sets_bound) {
		// The litter's own light and dark and a little of its colour, at the old floor's brightness.
		vec3 l = sample_set(litter_a, litter_n, litter_r, litter_mean, litter_ao, g / litter_size, litter_organic, fb, far_);
		floor_ *= mix(vec3(lum3(l)), l, 0.35) * mix(1.0, far_.x, 0.6) * mix(0.75, 1.15, clamp(fine, 0.0, 1.4) / 1.4);
	} else {
		floor_ *= mix(0.55, 1.35, clamp(fine, 0.0, 1.4) / 1.4);
	}
	// Rock: beds lying nearly flat, seen on the faces, and wet streaks down them.
	vec3 w = abs(normalize(up));
	vec3 side = w.x > w.z ? vec3(place.z, place.y, 0.0) : vec3(place.x, place.y, 0.0);
	float face = texture(concrete_tex, side.xy / vec2(9.0, 5.0)).r;
	float grain = texture(road_tex, side.xy / 3.1).r * 2.0;
	float bed = place.y * 0.55 + broad * 5.0 + face * 1.6;
	float lay = abs(fract(bed) - 0.5) * 2.0;
	vec3 rock = mix(vec3(0.125, 0.120, 0.110), vec3(0.215, 0.205, 0.185), face);
	vec2 rb = vec2(0.0); vec2 rar = vec2(1.0, 0.9);
	if (sets_bound) {
		vec3 r = sample_set(rock_a, rock_n, rock_r, rock_mean, rock_ao, vec2(side.x, -side.y) / rock_size, rock_organic, rb, rar);
		rock *= mix(0.86, 1.04, smoothstep(0.0, 0.55, lay)) * mix(vec3(lum3(r)), r, 0.3) * mix(1.0, rar.x, 0.6) * mix(0.8, 1.08, mid);
	} else {
		rock *= mix(0.86, 1.04, smoothstep(0.0, 0.55, lay)) * mix(0.62, 1.2, grain) * mix(0.75, 1.1, mid);
	}
	rock = mix(rock, moss * 1.2, smoothstep(0.35, 0.80, up.y + (broad - 0.7) * 0.6) * 0.75);
	float steep = 1.0 - smoothstep(0.70, 0.84, up.y + (mid - 0.7) * 0.25);
	vec3 made = COLOR.rgb * mix(0.62, 1.2, clamp(fine, 0.0, 1.3) / 1.3) * mix(0.8, 1.1, mid);
	ALBEDO = mix(mix(floor_, made, COLOR.a), rock, steep);
	if (sets_bound) {
		vec3 n0 = normalize(up);
		vec3 side_t = w.x > w.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 flat_b = vec3(fb.x, 0.0, -fb.y) * (1.0 - COLOR.a);
		vec3 face_b = side_t * rb.x + vec3(0.0, 1.0, 0.0) * rb.y;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n0 + mix(flat_b, face_b, steep) * 0.7), 0.0)).xyz);
	}
	ROUGHNESS = mix(0.98, 0.86, steep);
	SPECULAR = 0.25;
}
