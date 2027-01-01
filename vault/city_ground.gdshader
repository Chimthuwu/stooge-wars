shader_type spatial;
// Every kind of ground between the roads. UV2.y picks it: 0 worn asphalt, 1 paving, 2 grass,
// 3 cast concrete with joints, 4 gravel, 5 tiles. COLOR is its tint. (lamp_level is read by the
// weather, which wets any surface whose shader names it.)
uniform float lamp_level = 1.0;
uniform vec3 steep = vec3(1.0);       // the open world soaks a piece in the colours of its city
uniform sampler2D concrete_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D walk_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
// The photographed sets for asphalt, paving and cast concrete, once surface/surface.gd has bound them;
// until then (and without that pass) the ground is drawn exactly as before.
uniform bool sets_bound = false;
uniform sampler2D asph_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // worn asphalt
uniform sampler2D asph_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asph_r : repeat_enable, filter_linear_mipmap;
uniform vec3 asph_mean = vec3(0.5);
uniform float asph_ao = 1.0;
uniform float asph_size = 2.0;
uniform bool asph_organic = true;
uniform sampler2D pave_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // paving
uniform sampler2D pave_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pave_r : repeat_enable, filter_linear_mipmap;
uniform vec3 pave_mean = vec3(0.5);
uniform float pave_ao = 1.0;
uniform float pave_size = 2.0;
uniform bool pave_organic = true;
uniform sampler2D cast_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;   // cast concrete
uniform sampler2D cast_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cast_r : repeat_enable, filter_linear_mipmap;
uniform vec3 cast_mean = vec3(0.5);
uniform float cast_ao = 1.0;
uniform float cast_size = 2.0;
uniform bool cast_organic = true;
varying vec3 place;
varying vec3 facing;
varying flat float style;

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
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	style = UV2.y;
	VERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));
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
	vec2 bend = vec2(0.0);
	vec2 ar = vec2(1.0, 0.9);
	if (st == 0) {
		if (sets_bound) {
			// The old asphalt averaged 0.94 here; the set keeps that, a little of its own colour and its relief.
			vec3 a = sample_set(asph_a, asph_n, asph_r, asph_mean, asph_ao, g / asph_size, asph_organic, bend, ar);
			c *= mix(vec3(lum3(a)), a, 0.4) * 0.94 * mix(1.0, ar.x, 0.6);
			ROUGHNESS = clamp(ar.y * 1.05, 0.5, 0.97);
		} else {
			c *= texture(road_tex, g / 6.0).r * 2.0;
		}
		// Patches and old repairs.
		vec2 k = floor(g / vec2(9.0, 7.0));
		float patch_ = fract(sin(dot(k, vec2(12.98, 78.23))) * 43758.5);
		vec2 f = fract(g / vec2(9.0, 7.0));
		if (patch_ > 0.80 && f.x > 0.12 && f.x < 0.7 && f.y > 0.2 && f.y < 0.75) c *= 0.78;
		c *= mix(0.72, 1.18, smoothstep(0.5, 0.85, broad)) * mix(0.86, 1.08, fine);
	} else if (st == 1) {
		if (sets_bound) {
			vec3 a = sample_set(pave_a, pave_n, pave_r, pave_mean, pave_ao, g / pave_size, pave_organic, bend, ar);
			c *= mix(vec3(lum3(a)), a, 0.5) * 0.97 * mix(1.0, ar.x, 0.7) * mix(0.84, 1.06, smoothstep(0.5, 0.85, broad));
			ROUGHNESS = clamp(ar.y, 0.5, 0.97);
		} else {
			c *= texture(walk_tex, g / 4.0).r * mix(0.78, 1.08, smoothstep(0.5, 0.85, broad)) * mix(0.8, 1.1, fine);
		}
	} else if (st == 2) {
		float blades = texture(road_tex, g / 1.7).r;
		c *= mix(0.55, 1.45, blades) * mix(0.72, 1.22, smoothstep(0.55, 0.85, broad));
		c = mix(c, vec3(0.36, 0.29, 0.20), smoothstep(0.60, 0.50, fine) * 0.35);
		ROUGHNESS = 1.0;
	} else if (st == 3) {
		vec2 j = abs(fract(g / 4.0) - 0.5) * 4.0;
		float seam = smoothstep(2.0 - 0.03 - soft.x, 2.0 - 0.015, max(j.x, j.y)) * near;
		if (sets_bound) {
			vec3 a = sample_set(cast_a, cast_n, cast_r, cast_mean, cast_ao, g / cast_size, cast_organic, bend, ar);
			c *= mix(vec3(lum3(a)), a, 0.4) * 0.98 * mix(1.0, ar.x, 0.6) * mix(0.8, 1.08, smoothstep(0.5, 0.85, broad)) * (1.0 - 0.55 * seam);
			ROUGHNESS = clamp(ar.y, 0.5, 0.97);
		} else {
			c *= texture(concrete_tex, g / 5.0).r * 1.35 * mix(0.75, 1.1, smoothstep(0.5, 0.85, broad)) * (1.0 - 0.55 * seam);
		}
	} else if (st == 4) {
		c *= mix(0.6, 1.35, texture(road_tex, g / 2.3).r) * mix(0.8, 1.1, broad);
		ROUGHNESS = 1.0;
	} else {
		vec2 k = floor(g / 0.6);
		vec2 j = abs(fract(g / 0.6) - 0.5);
		c *= mix(0.92, 1.0, mod(k.x + k.y, 2.0)) * (1.0 - 0.4 * near * smoothstep(0.46, 0.49, max(j.x, j.y))) * mix(0.85, 1.05, fine);
		ROUGHNESS = 0.45;
	}
	ALBEDO = c * steep;
	SPECULAR = 0.3;
	if (sets_bound && facing.y > 0.7) {
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(facing + vec3(bend.x, 0.0, -bend.y) * 0.8), 0.0)).xyz);
	}
}
