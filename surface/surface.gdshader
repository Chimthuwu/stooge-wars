shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// One material for the built world (surface/library.gd). A builder's surface keeps its colour and gains a
// real texture set underneath it (art/surface/, Poly Haven), projected in world space at the set's own
// size: floors take the floor set, walls the wall set. Organic sets (asphalt, concrete, sand, rock) are
// sampled twice, the second turned and shifted, and blended by a slow noise, so no tile repeats in
// sight; regular sets (brick, tiles, planks, sheet) keep their courses. Over that: colour that drifts
// at the scale of a building, grime in the cavities, rain streaks down walls, a damp foot, and the
// place's own moss, dust and wet. The modes add their own through two uniforms the pass sets: decay (the
// Zombie Apocalypse: soot, blood, neglect) and alien (the Invasion: veins of something growing).

// Named so the weather (weather/district_weather.gd _gather) counts these as solid ground and wets them.
uniform float lamp_level = 1.0;
uniform float decay = 0.0;               // set on every surface material while a Zombie Apocalypse runs
uniform float alien = 0.0;               // and while an Invasion runs
instance uniform float foot_y = -10000.0; // the bottom of this piece, where its walls meet their floor

uniform vec3 tint = vec3(0.5);
uniform float tint_mix = 1.0;            // 1: the builder's colour, the texture only light and dark; 0: the texture's own colour
uniform float contrast = 1.0;            // how far the texture's light and dark reach under the tint
uniform float detail_sat = 0.45;         // how much of the set's own hue rides on the builder's colour
uniform float floor_scale = 1.0;         // a floor set drawn larger than life (fine plate on a big deck)
uniform bool use_vertex = false;         // the tint is in the vertex colour (batched or painted meshes)
uniform bool vertex_srgb = false;
uniform bool keep_tex = false;           // the builder's own texture stays the colour; the set adds relief and grain
uniform sampler2D keep_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool keep_world = false;         // the builder's texture was world-triplanar
uniform vec3 keep_scale = vec3(1.0);
uniform vec3 keep_offset = vec3(0.0);
uniform float keep_detail = 0.55;        // how much of the set's light and dark shows through the builder's texture

uniform sampler2D floor_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_r : filter_linear_mipmap, repeat_enable;
uniform vec3 floor_mean = vec3(0.5);
uniform float floor_size = 2.0;
uniform bool floor_organic = true;
uniform sampler2D wall_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_r : filter_linear_mipmap, repeat_enable;
uniform vec3 wall_mean = vec3(0.5);
uniform float wall_size = 2.0;
uniform bool wall_organic = true;

uniform float metal = 0.0;
uniform float rough_mul = 1.0;
uniform float rough_add = 0.0;
uniform float depth = 1.0;               // normal map strength
uniform float macro = 0.14;              // colour drift across a building or a square
uniform float grime = 0.45;              // cavities, the foot of walls, under ledges
uniform float streaks = 0.35;            // rain runs down walls
uniform float moss = 0.0;
uniform vec3 moss_colour = vec3(0.23, 0.29, 0.14);
uniform float dust = 0.0;
uniform vec3 dust_colour = vec3(0.62, 0.54, 0.43);
uniform float wet = 0.0;                 // standing damp: darker porous ground, a sheen, puddles in the low places
uniform float panels = 0.0;              // seams and lit strips (stations, ships)
uniform vec3 strip_colour = vec3(0.25, 0.75, 1.0);
uniform float seed = 0.0;

varying vec3 wp;
varying vec3 wn;
varying vec3 vtint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p * 2.03 + 11.7;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vtint = COLOR.rgb;
}

// One plane of a set: colour, the normal in the plane's own terms (x along u, y up the image) and the
// packed AO / roughness / metal. Organic sets blend a second, turned sample by a slow noise.
void sample_plane(sampler2D sa, sampler2D sn, sampler2D sr, vec2 uv, bool organic, out vec3 col, out vec2 bump, out vec3 arm) {
	vec3 c1 = texture(sa, uv).rgb;
	vec3 n1 = texture(sn, uv).rgb;
	vec3 r1 = texture(sr, uv).rgb;
	if (organic) {
		float w = smoothstep(0.38, 0.62, vnoise(uv * 0.37 + seed * 3.1));
		if (w > 0.002) {
			mat2 turn = mat2(vec2(0.799, -0.602), vec2(0.602, 0.799));
			vec2 uv2 = turn * uv * 0.87 + vec2(0.31, 0.57) + seed;
			vec3 c2 = texture(sa, uv2).rgb;
			vec3 n2 = texture(sn, uv2).rgb;
			vec3 r2 = texture(sr, uv2).rgb;
			// Turn the second normal back into the plane's terms.
			vec2 b2 = transpose(turn) * (n2.xy * 2.0 - 1.0);
			n2 = vec3(b2 * 0.5 + 0.5, n2.z);
			// A plain mix greys the middle of a blend: push it back out a little.
			float keep = 1.0 + 0.5 * w * (1.0 - w);
			vec3 m = mix(c1, c2, w);
			vec3 mid = (c1 + c2) * 0.5;
			c1 = mid + (m - mid) * keep;
			n1 = mix(n1, n2, w);
			r1 = mix(r1, r2, w);
		}
	}
	col = c1;
	bump = n1.xy * 2.0 - 1.0;
	arm = r1;
}

void fragment() {
	vec3 n = normalize(wn);
	float up = smoothstep(0.55, 0.8, n.y);
	float down = smoothstep(-0.55, -0.8, n.y);
	vec3 base = use_vertex ? vtint * tint : tint;

	// Floors: the plane seen from above.
	vec3 fc = vec3(0.0); vec2 fb = vec2(0.0); vec3 fr = vec3(1.0, 0.8, 0.0);
	float level = max(up, down);           // undersides are seen in plan as well: on the wall planes they smear
	if (level > 0.001) {
		sample_plane(floor_a, floor_n, floor_r, wp.xz / (floor_size * floor_scale), floor_organic, fc, fb, fr);
	}
	// Walls: the plane each face looks out of, unmirrored, taking the stronger axis or both at a corner.
	vec3 wc = vec3(0.0); vec2 wb = vec2(0.0); vec3 wr = vec3(1.0, 0.8, 0.0);
	vec3 wtan = vec3(1.0, 0.0, 0.0);
	float ax = abs(n.x), az = abs(n.z);
	float u_coord = 0.0;
	if (level < 0.999) {
		float bx = pow(ax, 4.0), bz = pow(az, 4.0);
		float tx = bx / max(bx + bz, 0.0001);
		vec3 cx = vec3(0.0), cz = vec3(0.0); vec2 bxn = vec2(0.0), bzn = vec2(0.0); vec3 rx = vec3(0.0), rz = vec3(0.0);
		float ux = -wp.z * sign(n.x + 0.0001);
		float uz = wp.x * sign(n.z + 0.0001);
		if (tx > 0.02) sample_plane(wall_a, wall_n, wall_r, vec2(ux, -wp.y) / wall_size, wall_organic, cx, bxn, rx);
		if (tx < 0.98) sample_plane(wall_a, wall_n, wall_r, vec2(uz, -wp.y) / wall_size, wall_organic, cz, bzn, rz);
		wc = mix(cz, cx, tx);
		wr = mix(rz, rx, tx);
		// Each plane's bump in world terms, blended: u runs along the wall, the image's up is world up.
		vec3 tanx = vec3(0.0, 0.0, -sign(n.x + 0.0001));
		vec3 tanz = vec3(sign(n.z + 0.0001), 0.0, 0.0);
		vec3 bend_x = tanx * bxn.x + vec3(0.0, 1.0, 0.0) * bxn.y;
		vec3 bend_z = tanz * bzn.x + vec3(0.0, 1.0, 0.0) * bzn.y;
		wb = vec2(0.0);
		wtan = mix(bend_z, bend_x, tx);
		u_coord = mix(uz, ux, tx);
	}
	vec3 lib = mix(wc, fc, level);
	vec3 arm = mix(wr, fr, level);
	vec3 mean = mix(wall_mean, floor_mean, level);
	vec3 bend = mix(wtan, vec3(fb.x, 0.0, -fb.y), level);
	float lum_mean = max(dot(mean, vec3(0.299, 0.587, 0.114)), 0.02);

	// Colour: the builder's tint carrying the set's own light and dark, or the set's colour itself.
	vec3 detail = lib / max(mean, vec3(0.02));
	detail = mix(vec3(dot(detail, vec3(0.299, 0.587, 0.114))), detail, detail_sat);
	detail = clamp(vec3(1.0) + (detail - vec3(1.0)) * contrast, vec3(0.2), vec3(2.4));
	vec3 col = mix(lib, base * detail, tint_mix);
	if (keep_tex) {
		vec3 own;
		if (keep_world) {
			vec3 p = wp * keep_scale + keep_offset;
			vec3 bl = pow(abs(n), vec3(4.0));
			bl /= (bl.x + bl.y + bl.z);
			own = texture(keep_albedo, p.zy).rgb * bl.x + texture(keep_albedo, p.xz).rgb * bl.y + texture(keep_albedo, p.xy).rgb * bl.z;
		} else {
			own = texture(keep_albedo, UV * keep_scale.xy + keep_offset.xy).rgb;
		}
		float l = dot(lib, vec3(0.299, 0.587, 0.114)) / lum_mean;
		col = own * base * mix(1.0, clamp(l, 0.35, 1.8), keep_detail);
	}

	// Drift at the scale of a building or a square, so one wall is not the same grey as the next.
	vec2 dp = wp.xz * 0.021 + vec2(wp.y * 0.013, seed);
	float drift = vnoise(dp) * 0.65 + vnoise(dp * 3.1 + 5.0) * 0.35;
	col *= 1.0 + macro * (drift - 0.5) * 2.0;
	col = mix(col, col * vec3(1.04, 1.0, 0.94), macro * smoothstep(0.55, 0.8, vnoise(wp.zx * 0.011 + 7.0)));

	float ao = arm.r;
	float rough = clamp(arm.g * rough_mul + rough_add, 0.04, 1.0);
	float metallic = metal * mix(1.0, arm.b + 0.5, 0.5);
	float h = wp.y - foot_y;
	float wall = 1.0 - up - down;

	// Grime: deeper in the cavities, a dark damp foot to the walls, runs from the ledges down.
	col *= mix(1.0, ao, clamp(0.55 + grime * 0.6, 0.0, 1.0));
	float foot = wall > 0.01 ? (1.0 - smoothstep(0.0, 1.4 + 1.2 * vnoise(vec2(u_coord * 0.3, seed)), h)) * step(-0.2, h) : 0.0;
	col *= 1.0 - grime * 0.42 * foot * wall;
	if (wall > 0.01 && streaks > 0.0) {
		float run = vnoise(vec2(u_coord * 1.3, wp.y * 0.045 + seed)) * vnoise(vec2(u_coord * 4.7, wp.y * 0.11));
		float runs = smoothstep(0.32, 0.7, run) * smoothstep(-0.5, 4.0, h);
		col *= 1.0 - streaks * 0.34 * runs * wall;
		rough = mix(rough, rough * 0.86, runs * streaks * wall);
	}
	// Moss: in the seams of the ground and up the damp foot of walls.
	if (moss > 0.0) {
		vec2 mp = wp.xz * 0.19 + wp.y * 0.07 + seed;
		float m = smoothstep(0.55, 0.8, vnoise(mp) * 0.6 + vnoise(mp * 2.7) * 0.4 + (1.0 - ao) * 0.6);
		float where = max(up * 0.8, foot * wall) * moss;
		col = mix(col, moss_colour * (0.6 + 0.8 * dot(lib, vec3(0.333)) / lum_mean * 0.5), m * where);
		rough = mix(rough, 0.92, m * where);
	}
	// Dust: dry places gather it on every top and against the foot of every wall.
	if (dust > 0.0) {
		vec2 dq = wp.xz * 0.31 + seed * 2.0;
		float d = smoothstep(0.35, 0.75, vnoise(dq) * 0.6 + vnoise(dq * 2.9) * 0.4 + (1.0 - ao) * 0.4);
		float where = (up * 0.75 + foot * wall * 0.9) * dust;
		col = mix(col, dust_colour * (0.85 + 0.3 * vnoise(wp.xz * 3.0)), clamp(d * where, 0.0, 0.85));
		rough = mix(rough, 0.97, d * where);
	}
	// Wet: porous ground darkens and takes a sheen; the low places hold water.
	vec3 nb = normalize(n + bend * depth);
	if (wet > 0.0) {
		float porous = clamp(rough * 1.2 - metallic, 0.0, 1.0);
		col *= 1.0 - 0.38 * wet * porous;
		rough = mix(rough, rough * 0.42, wet);
		float pool = smoothstep(0.6, 0.68, vnoise(wp.xz * 0.09 + seed) * 0.7 + vnoise(wp.xz * 0.31) * 0.3 + (1.0 - ao) * 0.25) * up * wet;
		col *= 1.0 - 0.3 * pool;
		rough = mix(rough, 0.04, pool);
		nb = normalize(mix(nb, n, pool));
	}
	// Panels: seams cut on a grid, a strip that lights some of them.
	vec3 glow = vec3(0.0);
	if (panels > 0.0) {
		vec2 g = up > 0.5 ? wp.xz / 2.0 : vec2(u_coord / 1.5, wp.y / 3.0);
		vec2 f = abs(fract(g) - 0.5);
		float seam = smoothstep(0.47, 0.49, max(f.x, f.y));
		col *= 1.0 - (up > 0.5 ? 0.3 : 0.5) * seam * panels;
		// Now and then a thin lit strip along the foot of a wall panel.
		vec2 cellf = fract(g);
		float lit = step(0.9, hash(floor(g) + seed)) * (1.0 - smoothstep(0.035, 0.05, abs(cellf.y - 0.93))) * smoothstep(0.08, 0.12, cellf.x) * smoothstep(0.92, 0.88, cellf.x) * (1.0 - up);
		glow += strip_colour * lit * panels * 0.6;
	}

	// The Zombie Apocalypse: soot climbing the walls from the ground, blood dried on the floors, neglect.
		if (decay > 0.0) {
		float soot = smoothstep(0.55, 0.85, fbm(vec2(u_coord * 0.12, wp.y * 0.05) + seed + 3.0)) * (1.0 - smoothstep(0.0, 7.0, h)) * wall;
		col *= 1.0 - decay * 0.6 * soot;
		col *= 1.0 - decay * 0.18;
		float spot = smoothstep(0.74, 0.8, fbm(wp.xz * 0.33 + 17.0)) * smoothstep(0.45, 0.6, vnoise(wp.xz * 0.05 + 3.0)) * up;
		col = mix(col, vec3(0.16, 0.02, 0.015), spot * decay * 0.85);
		rough = mix(rough, 0.35, spot * decay);
	}
	// The Invasion: veins of something alive across the floors and up the walls, softly lit.
		if (alien > 0.0) {
		vec2 q = up > 0.5 ? wp.xz : vec2(u_coord, wp.y * 1.4);
		float vein = 1.0 - abs(fbm(q * 0.21 + 5.0) * 2.0 - 1.0);
		vein = smoothstep(0.86, 0.97, vein) * smoothstep(0.35, 0.6, vnoise(q * 0.03 + 9.0));
		vein *= max(up, (1.0 - smoothstep(0.0, 5.0, h)) * wall);
		col = mix(col, vec3(0.08, 0.05, 0.09), vein * alien * 0.8);
		rough = mix(rough, 0.2, vein * alien);
		glow += vec3(0.35, 0.9, 0.55) * vein * alien * (0.18 + 0.12 * sin(TIME * 1.3 + wp.x * 0.2));
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = clamp(metallic, 0.0, 1.0);
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = glow;
	NORMAL = normalize((VIEW_MATRIX * vec4(nb, 0.0)).xyz);
}
