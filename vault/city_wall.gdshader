shader_type spatial;
render_mode cull_back;
// Whole building fronts on one quad: the wall, its windows set back into it, and the rooms behind
// the glass, which shift as you walk past. UV is metres along the wall and up it from its first
// floor; UV2 is (seed, style); COLOR is the wall's paint. Styles and their bay widths are listed
// in city_kit.gd (BAYS). lamp_level comes from the weather and rises as the daylight goes.

uniform float lamp_level = 1.0;
uniform sampler2D concrete_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brick_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D metal_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 place;
varying vec3 facing;
varying flat float seed;
varying flat float style;

float h1(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Stock keeps to a shop's own few colours, with the odd bright packet.
vec3 shelf_colour(float pick, float shop) {
	vec3 own = 0.5 + 0.5 * cos(6.28 * (shop * 5.0 + vec3(0.0, 0.18, 0.36)));
	vec3 any = 0.5 + 0.5 * cos(6.28 * (pick * 3.0 + vec3(0.0, 0.33, 0.67)));
	vec3 c = mix(own, any, 0.3 + 0.35 * step(0.8, fract(pick * 7.0)));
	return mix(vec3(dot(c, vec3(0.33))), c, 0.62) * (0.30 + 0.45 * fract(pick * 13.0));
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	seed = UV2.x;
	style = UV2.y;
}

void fragment() {
	int st = int(style + 0.5);
	bool lobby = st == 9;      // an office's street floor: glass, a desk and nothing for sale
	if (lobby) st = 5;
	// bay, floor height, window width, window height, sill
	float W = 3.2; float H = 3.4; vec2 win = vec2(1.9, 1.75); float sill = 0.95; float deep = 0.22;
	float mull = 2.0; float bar = 0.05;
	if (st == 1) { W = 2.6; H = 3.2; win = vec2(1.15, 1.85); sill = 0.75; deep = 0.26; mull = 1.0; bar = 0.06; }
	else if (st == 2) { W = 4.0; win = vec2(3.96, 1.65); sill = 1.05; mull = 3.0; }
	else if (st == 3) { W = 1.8; H = 3.6; win = vec2(1.74, 2.7); sill = 0.75; deep = 0.05; mull = 1.0; }
	else if (st == 4) { W = 5.0; H = 6.0; win = vec2(3.4, 0.9); sill = 4.2; deep = 0.1; mull = 4.0; }
	else if (st == 5) { W = 3.4; H = 3.6; win = vec2(3.1, 2.75); sill = 0.35; deep = 0.16; mull = 1.0; bar = 0.07; }
	else if (st == 6) { W = 3.6; H = 3.2; win = vec2(2.3, 2.25); sill = 0.08; deep = 0.3; mull = 2.0; }
	else if (st == 7) { W = 100.0; H = 100.0; win = vec2(0.0); }
	else if (st == 8) { W = 100.0; H = 100.0; win = vec2(0.0); }

	vec2 m = UV;
	vec2 cell = floor(m / vec2(W, H));
	vec2 p = m - cell * vec2(W, H);
	vec3 key = vec3(cell, seed * 97.0);
	vec3 away = normalize(place - CAMERA_POSITION_WORLD);
	vec3 along = normalize(cross(vec3(0.0, 1.0, 0.0), facing));
	vec3 d = vec3(dot(away, along), away.y, max(-dot(away, facing), 0.04));
	vec2 soft = max(fwidth(m), vec2(0.004));
	float far = clamp(max(soft.x, soft.y) * 1.6 - 0.15, 0.0, 1.0);

	// ---- the wall itself
	vec3 paint = COLOR.rgb;
	vec3 grain = texture(concrete_tex, m / 5.0).rgb * 1.32;
	float rough = 0.88;
	if (st == 1 || st == 8) grain = texture(brick_tex, m / 3.0).rgb * 1.7;
	else if (st == 4) grain = texture(metal_tex, m / 3.0).rgb * 1.75;
	vec3 wall = paint * mix(grain, vec3(0.92), far * 0.5);
	// Rain streaks and soot, heavier near the pavement.
	float stain = texture(concrete_tex, vec2(m.x / 3.1, m.y / 23.0) + seed).r;
	wall *= mix(0.68, 1.05, smoothstep(0.45, 0.85, stain));
	wall *= mix(0.62, 1.0, smoothstep(-0.2, 2.6, place.y));
	if (st == 0 || st == 2 || st == 6) {
		float joint = min(abs(p.y - 0.12), abs(p.y - 0.32));
		wall *= 1.0 - 0.35 * (1.0 - smoothstep(0.012, 0.012 + soft.y, joint));
	}
	if (st == 1) wall = mix(wall, vec3(0.42, 0.39, 0.36) * grain.g, (1.0 - smoothstep(0.24, 0.26, p.y)) * step(0.06, p.y));

	float metal = 0.0;
	vec3 glow = vec3(0.0);
	vec2 lo = vec2((W - win.x) * 0.5, sill);
	vec2 hi = lo + win;
	float blank = h1(key + 7.7);
	bool has = win.x > 0.0 && m.y >= 0.0 && (st == 3 || st == 5 || blank > 0.07) && (st != 4 || blank > 0.35);
	bool door = st == 5 && blank < 0.24;
	if (door) { lo.y = 0.0; }
	if (has) {
		vec2 edge = smoothstep(lo - soft * 0.5, lo + soft * 0.5, p) * (1.0 - smoothstep(hi - soft * 0.5, hi + soft * 0.5, p));
		float inside = edge.x * edge.y;
		// A pale surround and a sill that catches the light.
		if (st == 1 || st == 0) {
			vec2 o = max(lo - p, p - hi);
			float rim = 1.0 - smoothstep(0.10, 0.10 + soft.x, max(o.x, o.y));
			wall = mix(wall, paint * 0.5 + vec3(0.26, 0.25, 0.24), rim * 0.8);
		}
		if (inside > 0.001) {
			vec2 q = p + d.xy / d.z * deep;
			vec3 shade;
			float gloss = 0.0;
			if (q.x < lo.x || q.x > hi.x || q.y < lo.y || q.y > hi.y) {
				shade = wall * (q.y > hi.y ? 0.35 : (q.y < lo.y ? 1.05 : 0.6));
			} else {
				vec2 r = min(q - lo, hi - q);
				float frame = 1.0 - smoothstep(0.06, 0.06 + soft.x, min(r.x, r.y));
				float unit = win.x / mull;
				float mx = abs(fract((q.x - lo.x) / unit + 0.5) - 0.5) * unit;
				frame = max(frame, 1.0 - smoothstep(bar * 0.5, bar * 0.5 + soft.x, mx));
				if (st == 1) frame = max(frame, 1.0 - smoothstep(0.035, 0.035 + soft.y, abs(q.y - (lo.y + hi.y) * 0.5)));
				if (st == 5) frame = max(frame, 1.0 - smoothstep(0.03, 0.03 + soft.y, abs(q.y - (door ? 2.25 : hi.y - 0.5))));
				frame *= 1.0 - far * 0.7;

				// The room: a box behind the bay.
				float D = st == 5 ? 6.0 : 4.2;
				vec3 at = vec3(q, 0.0);
				float tx = (d.x > 0.0 ? W - at.x : -at.x) / (abs(d.x) < 1e-4 ? 1e-4 : d.x);
				float ty = (d.y > 0.0 ? H - 0.35 - at.y : -at.y) / (abs(d.y) < 1e-4 ? 1e-4 : d.y);
				float tz = D / d.z;
				float t = min(min(tx, ty), tz);
				vec3 hit = at + d * t;
				float k1 = h1(key + 1.3);
				float k2 = h1(key + 2.9);
				float k3 = h1(key + 5.1);
				vec3 tint = mix(vec3(0.95, 0.80, 0.62), vec3(0.72, 0.80, 0.86), k2);
				if (k3 > 0.85) tint = vec3(0.85, 0.55, 0.52);
				vec3 room;
				if (t == tz) {
					room = tint * 0.75;
					if (st == 5) {
						// Shelves of goods, or a counter and a lit menu.
						vec2 g = vec2(hit.x * 5.0, hit.y * 2.4);
						float item = h1(vec3(floor(g), seed * 31.0 + cell.x));
						vec3 goods = shelf_colour(item, seed);
						bool stock = hit.y > 0.3 && hit.y < 2.4 && fract(g.y) > 0.14 && fract(g.y) < 0.86 * (0.6 + 0.4 * item) && fract(g.x) > 0.1;
						room = stock ? goods * 0.9 : tint * 0.55;
						if (k1 > 0.6 || lobby) room = hit.y < 1.1 ? vec3(0.22, 0.15, 0.13) : (hit.y > 1.9 && hit.y < 2.6 && fract(hit.x * 0.9) > 0.12 ? vec3(1.3, 1.0, 0.62) : tint * 0.6);
					} else {
						vec2 pic = abs(hit.xy - vec2(W * (0.3 + 0.4 * k1), 1.8));
						if (pic.x < 0.45 && pic.y < 0.3) room = mix(vec3(0.2, 0.3, 0.42), vec3(0.6, 0.3, 0.22), k2);
						if (hit.y < 0.9 && hit.x > W * 0.25 * k1) room = vec3(0.25, 0.17, 0.14);
						if (hit.y < 2.1 && hit.x < 0.8 * k3) room = vec3(0.35, 0.26, 0.2);
					}
				} else if (t == ty) {
					room = d.y > 0.0 ? tint : vec3(0.34, 0.26, 0.22);
					if (d.y > 0.0 && abs(hit.x - W * 0.5) < 0.5 && abs(fract(hit.z / 2.0) - 0.5) < 0.3) room = vec3(3.0, 2.8, 2.4);
				} else {
					room = tint * 0.62;
					if (st == 5) {
						vec2 g = vec2(hit.z * 4.0, hit.y * 2.4);
						float item = h1(vec3(floor(g), seed * 17.0));
						if (!lobby && hit.y > 0.3 && hit.y < 2.2 && fract(g.y) > 0.16 && fract(g.x) > 0.12) room = shelf_colour(item, seed) * 0.8;
					}
				}
				room *= 1.0 - 0.35 * clamp(t / 9.0, 0.0, 1.0);
				// Things standing just behind the glass: goods on show, a plant, somebody.
				vec3 near = at + d * (0.7 / d.z);
				float who = h1(vec3(floor(near.x * 1.6), cell.y, seed * 41.0 + cell.x));
				if (lobby) {
					if (near.y < 0.5 + 0.5 * who && who > 0.6) room = vec3(0.10, 0.24, 0.11) * (0.7 + who);
				} else if (st == 5 && !door) {
					float top = 0.45 + who * 0.95;
					if (near.y < top && who > 0.35 && fract(near.x * 1.6) > 0.16) room = shelf_colour(who * 3.0, seed) * 0.9;
				} else if (k1 > 0.82) {
					vec2 body = near.xy - vec2(W * (0.35 + 0.3 * k2), 0.0);
					if ((abs(body.x) < 0.24 && body.y < 1.45) || length(body - vec2(0.0, 1.62)) < 0.14) room = vec3(0.05, 0.04, 0.05);
				}
				// Blinds and curtains.
				if (st != 5 && st != 4) {
					float drop = h1(key + 9.4);
					if (drop < 0.42 && q.y > hi.y - win.y * (0.25 + drop * 1.7)) room = mix(vec3(0.80, 0.72, 0.60), vec3(0.42, 0.50, 0.56), k3) * (0.62 + 0.18 * step(0.5, fract(q.y * 9.0)) * (1.0 - far));
					else if (drop > 0.72 && min(q.x - lo.x, hi.x - q.x) < 0.3) room = mix(vec3(0.72, 0.52, 0.42), vec3(0.45, 0.42, 0.55), k2) * (0.7 + 0.3 * sin(q.x * 40.0) * (1.0 - far));
				}
				float share = st == 5 ? 0.88 : (st == 3 ? mix(0.10, 0.46, smoothstep(0.5, 1.4, lamp_level)) : mix(0.08, 0.52, smoothstep(0.5, 1.4, lamp_level)));
				// Offices are lit a floor at a time.
				float on = step(st == 3 ? mix(k3, h1(vec3(cell.y, seed * 13.0, 4.0)), 0.7) : k3, share);
				vec3 lampc = mix(vec3(1.0, 0.74, 0.46), vec3(0.86, 0.93, 1.0), step(0.72, k2));
				float hue = h1(key + 12.0);
				if (hue > 0.93) lampc = vec3(1.0, 0.30, 0.62); else if (hue > 0.89) lampc = vec3(0.28, 0.80, 1.0);
				glow = room * lampc * on * (1.0 - frame) * (st == 5 ? 0.95 : 0.70) * mix(0.55, 1.0, clamp(lamp_level, 0.0, 1.3));
				vec3 glass = st == 3 ? mix(vec3(0.10, 0.17, 0.22), paint, 0.25) : vec3(0.05, 0.065, 0.08);
				shade = glass + room * (on > 0.5 ? 0.05 : 0.16);
				shade = mix(shade, st == 5 ? vec3(0.07, 0.07, 0.09) : (st == 3 ? vec3(0.16, 0.18, 0.21) : vec3(0.52, 0.50, 0.47) * (0.4 + 0.6 * h1(vec3(seed, 3.0, 1.0)))), frame);
				gloss = 1.0 - frame;
			}
			wall = mix(wall, shade, inside);
			glow *= inside;
			rough = mix(rough, 0.09, gloss * inside);
			metal = 0.25 * gloss * inside;
		}
	}
	if (st == 3 && !has) metal = 0.2;
	ALBEDO = wall;
	EMISSION = glow;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
}
