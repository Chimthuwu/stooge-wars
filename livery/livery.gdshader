shader_type spatial;
// Vehicle paint. The hulls are one mesh each with a flat colour per face; this shader reads those colours
// as zones (main panels, secondary panels, everything else) and repaints only the panels, so the same mesh
// serves every livery and nothing about the geometry changes. All of it is cosmetic.
//
// Zones come from the face colours arena_vehicles.gd already gives the body surface:
//   primary    STEEL (the car's body), GRAPHITE (the bike's body)
//   secondary  STEEL_LOW (intakes, louvres, lower panels), SPINE (the bike's spine and fins)
//   untouched  black strips, interior, seats, trim, anything else

uniform vec3 primary : source_color = vec3(0.68, 0.73, 0.79);
uniform vec3 secondary : source_color = vec3(0.42, 0.47, 0.53);
uniform vec3 accent : source_color = vec3(0.3, 0.95, 1.0);
uniform int finish = 0;          // 0 gloss, 1 matte, 2 satin, 3 metallic, 4 pearlescent, 5 carbon-fibre secondary panels
uniform int graphic = 0;         // which pattern (see pattern())
uniform float glow = 0.0;        // emissive share of the accent graphics
uniform float shimmer = 0.0;     // holographic / iridescent colour travel
uniform float wet = 0.0;         // the weather's wetness, 0..1
uniform float stock = 0.0;       // 1: keep the face colours exactly as the mesh has them
uniform float bike = 0.0;
uniform float plain = 0.0;      // 1 on the hull's black trim: never repainted, but the stickers run across it

uniform vec3 centre = vec3(0.0, 0.7, 0.0);
uniform vec3 half_ext = vec3(1.05, 0.7, 2.3);
uniform sampler2D decals : source_color, filter_linear_mipmap, repeat_disable;
uniform int decal = -1;          // cell in the 4 x 4 atlas, -1 for none
uniform vec4 decal_box = vec4(0.0, 0.5, 1.1, 0.55);   // centre z, centre y, length, height (metres)

varying vec3 lpos;
varying vec3 lnorm;
varying vec4 vcol;

uniform float seam_lift = 0.0;           // metres this stands proud of what lies in the same plane (seams.gd)
void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
	vcol = COLOR;
	VERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));
}

float near(vec3 a, vec3 b) {
	return 1.0 - smoothstep(0.009, 0.016, distance(a, b));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float band(float x, float a, float b, float soft) {
	return smoothstep(a - soft, a, x) * (1.0 - smoothstep(b, b + soft, x));
}

vec3 hue_shift(vec3 c, float a) {
	const mat3 to_yiq = mat3(vec3(0.299, 0.596, 0.211), vec3(0.587, -0.274, -0.523), vec3(0.114, -0.322, 0.312));
	const mat3 to_rgb = mat3(vec3(1.0, 1.0, 1.0), vec3(0.956, -0.272, -1.106), vec3(0.621, -0.647, 1.703));
	vec3 y = to_yiq * c;
	float cs = cos(a);
	float sn = sin(a);
	y.yz = vec2(y.y * cs - y.z * sn, y.y * sn + y.z * cs);
	return clamp(to_rgb * y, 0.0, 1.5);
}

// One flame tongue field: x runs 0 at the nose to 1 at the tail, returns how far up it licks.
float flame_edge(float x, float seed, float lift) {
	float tongue = abs(fract(x * 4.2 + seed) - 0.5) * 2.0;
	float spike = pow(1.0 - tongue, 2.2);
	return lift + (0.62 - 0.55 * x) * (0.55 + 0.45 * spike) + 0.12 * (1.0 - x) * sin(x * 23.0 + seed * 6.0);
}

// q: the hull in unit space (x -1..1 across, y -1..1 up, z -1 nose .. +1 tail). n: the face normal.
// Returns a colour and how much of it covers the paint; emit is the share that glows.
vec4 pattern(int id, vec3 q, vec3 n, vec3 P, vec3 S, vec3 A, out float emit) {
	emit = 0.0;
	float s = q.x;
	float h = q.y;
	float u = q.z;
	float t = u * 0.5 + 0.5;                       // 0 nose .. 1 tail
	float side = smoothstep(0.35, 0.7, abs(n.x));
	float top = smoothstep(0.3, 0.7, n.y);
	float nose = smoothstep(0.4, 0.8, -n.z);
	float tail = smoothstep(0.4, 0.8, n.z);
	float flat_s = 1.0 - side;
	vec3 dark = vec3(0.02, 0.02, 0.025);
	vec3 col = A;
	float a = 0.0;

	if (id == 1) {                                  // twin racing stripes over the top
		float w = band(abs(s), 0.10, 0.20, 0.012) + band(abs(s), 0.27, 0.32, 0.012) * 0.0;
		col = A;
		a = w * flat_s;
		float thin = band(abs(s), 0.27, 0.31, 0.01) * flat_s;
		if (thin > a) { col = S; a = thin; }
	} else if (id == 2) {                           // belt stripe tapering to the tail, with a pin line
		float lo = -0.34 + 0.10 * t;
		float w = band(h, lo, lo + 0.17 - 0.07 * t, 0.012);
		float pin = band(h, lo + 0.23 - 0.07 * t, lo + 0.255 - 0.07 * t, 0.008);
		a = max(w, pin * 0.9) * (side + nose * 0.6);
		col = pin > w ? S : A;
	} else if (id == 3) {                           // two-tone: the lower body in the second colour
		float low = 1.0 - smoothstep(-0.18, -0.165, h);
		a = low * (1.0 - top);
		col = S;
		float pin = band(h, -0.17, -0.145, 0.006) * (1.0 - top);
		if (pin > a) { col = A; a = pin; }
	} else if (id == 4) {                           // tuner sweep: a rising wave and speed lines
		float c0 = -0.62 + 0.9 * pow(t, 1.25);
		float th = 0.03 + 0.12 * t;
		float w = band(h, c0 - th, c0 + th, 0.012);
		float l1 = band(h, c0 - th - 0.09, c0 - th - 0.065, 0.008) * (0.9 - 0.4 * t);
		float l2 = band(h, c0 - th - 0.15, c0 - th - 0.13, 0.008) * (0.7 - 0.4 * t);
		a = max(w, max(l1, l2)) * (side + nose * 0.5);
		col = w > 0.5 ? A : S;
		float ring = band(length(vec2(s, u + 0.05)), 0.30, 0.38, 0.012) * top * smoothstep(0.55, 0.9, h);
		if (ring > a) { col = A; a = ring; }
	} else if (id == 5) {                           // drift team: slashes down the flank and across the bonnet
		float d = u * 1.1 + h * 1.25;
		float sl = band(fract(d * 1.6), 0.0, 0.2, 0.01) * step(0.05, t) * step(t, 0.9);
		float slx = band(fract((u - s * 0.7) * 3.2), 0.0, 0.22, 0.012) * step(u, -0.2) * step(-0.95, u);
		a = max(sl * side, slx * top * 1.0);
		col = A;
		float edge = band(h, -0.80, -0.72, 0.008) * (side + nose);
		if (edge > a) { col = S; a = edge; }
	} else if (id == 6) {                           // sponsor car: pin lines, a chequered front wing
		float w = band(h, -0.45, -0.38, 0.008) * (side + nose * 0.5);
		vec2 cell = floor(vec2(u * 11.0, h * 8.0));
		float chk = mod(cell.x + cell.y, 2.0);
		float flag = band(t, 0.04, 0.2, 0.01) * band(h, -0.34, -0.1, 0.01) * side;
		a = max(w, flag);
		col = flag > w ? mix(vec3(0.02), vec3(0.97), chk) : A;
		float pin = band(h, -0.54, -0.5, 0.008) * (side + nose * 0.5);
		if (pin > a) { col = S; a = pin; }
	} else if (id == 7) {                           // retro: wide bands over the roof line and down the flanks
		float w = band(abs(s), 0.09, 0.26, 0.012);
		float pin = band(abs(s), 0.30, 0.325, 0.008) + band(abs(s), 0.35, 0.365, 0.008);
		float sw = band(h, -0.44, -0.26, 0.012);
		float spin = band(h, -0.22, -0.195, 0.008) + band(h, -0.15, -0.135, 0.008);
		a = max(max(w, pin) * flat_s, max(sw, spin) * (side + nose * 0.5));
		col = (pin > w && flat_s > 0.5) || (spin > sw && side > 0.5) ? S : A;
	} else if (id == 8) {                           // asymmetric geometry: different shapes on each flank
		float sg = n.x > 0.0 ? 1.0 : -1.0;
		float d = (u * 1.5 + h * 1.3 * sg) * 3.0;
		float k = floor(d);
		float f = fract(d);
		float m = mod(k, 3.0);
		float zone = sg > 0.0 ? smoothstep(-0.7, -0.2, u) : 1.0 - smoothstep(0.0, 0.5, u);
		float cut = band(f, 0.0, 0.55, 0.01);
		a = cut * (m < 1.0 || m > 1.5 ? 1.0 : 0.0) * zone * side;
		col = m < 1.0 ? A : S;
		float topband = band(s + u * 0.5, 0.15, 0.4, 0.012) * top;
		if (topband > a) { col = A; a = topband; }
	} else if (id == 9) {                           // flames licking back from the nose
		float edge = flame_edge(t, 0.0, -0.78);
		float inner = flame_edge(t, 0.13, -0.78) * 0.62 - 0.3;
		float o = (1.0 - smoothstep(edge, edge + 0.014, h)) * step(-0.95, h);
		float i = (1.0 - smoothstep(inner, inner + 0.014, h)) * step(-0.95, h);
		a = o * (side + nose * 0.5);
		col = i > 0.5 ? S : A;
		float rim = band(h, edge - 0.02, edge + 0.004, 0.004) * side;
		if (rim > 0.5 && i < 0.5) { col = dark; a = max(a, 0.85); }
	} else if (id == 10) {                          // dripped paint: the lower body dipped, drips and a splat
		float drip = hash(vec2(floor(u * 13.0), 3.0));
		float edge = -0.22 - 0.42 * step(0.55, drip) * smoothstep(0.0, 1.0, drip);
		float dip = (1.0 - smoothstep(edge, edge + 0.012, h)) * (side + nose * 0.7 + tail * 0.7);
		float rim = band(h, edge, edge + 0.025, 0.006) * (side + nose + tail);
		a = max(dip, rim);
		col = rim > dip * 0.99 && rim > 0.5 ? dark : A;
		float splat = band(length(vec2(u - 0.55, h - 0.22)), 0.0, 0.2, 0.012) * side;
		float splat_edge = band(length(vec2(u - 0.55, h - 0.22)), 0.2, 0.235, 0.008) * side;
		if (splat > a) { col = S; a = splat; }
		if (splat_edge > a) { col = dark; a = splat_edge; }
	} else if (id == 11) {                          // neon seams along the creases
		float l1 = band(h, -0.36, -0.335, 0.006) * (side + nose * 0.5);
		float l2 = band(h, -0.09, -0.07, 0.006) * band(t, 0.1, 0.7, 0.02) * side;
		float l3 = band(abs(s), 0.52, 0.545, 0.006) * top * band(t, 0.08, 0.5, 0.02);
		float chev = band(abs(s) + (u + 0.95) * 0.9, 0.0, 0.03, 0.006) * nose;
		a = max(max(l1, l2), max(l3, chev));
		col = A;
		emit = 1.0;
	} else if (id == 12) {                          // circuit traces
		vec2 g = vec2(u * 9.0, h * 5.5 + s * 1.5);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		float r1 = hash(cell);
		float r2 = hash(cell + 17.0);
		float horizontal = band(f.y, 0.46, 0.54, 0.04);
		float vertical = band(f.x, 0.46, 0.54, 0.04);
		float line = r1 < 0.5 ? horizontal : vertical;
		float elbow = (r2 < 0.3) ? max(horizontal, vertical) : line;
		float live = step(0.35, hash(cell + 41.0));
		float node = band(abs(f.x - 0.5), 0.0, 0.1, 0.02) * band(abs(f.y - 0.5), 0.0, 0.1, 0.02) * step(0.82, r2);
		a = max(elbow * live, node) * (side + top * 0.8 + nose * 0.6 + tail * 0.6) * step(-0.85, h);
		col = A;
		emit = 1.0;
	} else if (id == 13) {                          // synthwave: a sunset gradient and fine grid
		float k = smoothstep(-0.9, 0.5, h);
		col = mix(A, S, k);
		a = (1.0 - smoothstep(0.35, 1.0, h)) * (side + nose * 0.8 + tail * 0.8 + top * 0.3);
		float slit = band(fract(h * 13.0), 0.0, 0.18 + 0.4 * (1.0 - k), 0.02) * step(h, -0.15) * side;
		col = mix(col, P * 0.35, slit);
		float grid = band(fract(u * 7.0), 0.0, 0.03, 0.01) * step(0.2, h) * top;
		if (grid > a) { col = A; a = grid; }
		emit = 0.35;
	} else if (id == 14) {                          // hazard: striped lower body, nose lip and tail
		float zone = max(step(h, -0.45), max(step(0.78, t) * tail, step(t, 0.05) * nose)) * (side + nose + tail);
		float d = fract((u * 2.6 + h * 1.9 + s * 0.4) * 1.0);
		float yellow = step(0.5, d);
		a = clamp(zone, 0.0, 1.0);
		col = mix(dark, A, yellow);
	} else if (id == 15) {                          // team future: a diagonal split and chevrons
		float edge = -0.78 + 0.62 * t;
		float low = 1.0 - smoothstep(edge, edge + 0.012, h);
		a = low * (side + nose * 0.5);
		col = S;
		float line = band(h, edge + 0.02, edge + 0.05, 0.006) * side;
		if (line > a) { col = A; a = line; }
		float cv = band(fract((u + abs(h + 0.2) * 0.9) * 2.4), 0.0, 0.12, 0.01) * step(0.55, t) * side * step(-0.7, h) * step(h, 0.0);
		if (cv > a) { col = A; a = cv; }
		float roof = band(abs(s), 0.0, 0.12, 0.01) * top * step(0.8, h);
		if (roof > a) { col = A; a = roof; }
	} else if (id == 17) {                          // stealth: panel lines only
		float l1 = band(h, -0.36, -0.345, 0.005) * (side + nose * 0.5);
		float l2 = band(abs(s), 0.36, 0.372, 0.005) * top;
		a = max(l1, l2) * 0.75;
		col = A;
		emit = 0.5;
	} else if (id == 20) {                          // bike: tank stripes and a coloured nose cone
		float w = band(abs(s), 0.0, 0.17, 0.012) + 0.0;
		float pin = band(abs(s), 0.27, 0.32, 0.01);
		a = max(w, pin) * (1.0 - side) * step(-0.9, u);
		col = pin > w ? S : A;
		float cone = (1.0 - smoothstep(-0.70, -0.68, u)) * 1.0;
		if (cone > a) { col = A; a = cone; }
	} else if (id == 21) {                          // bike: a fairing flash with its own pin line
		float d = u * 1.0 + h * 1.5;
		float fl = band(d, -0.25, 0.05, 0.012);
		float pin = band(d, 0.1, 0.13, 0.008);
		a = max(fl, pin) * (side + nose * 0.4) * step(-0.8, u) * step(u, 0.7);
		col = fl > pin ? A : S;
	} else if (id == 22) {                          // bike: two tone, the front half in the second colour
		float split = 1.0 - smoothstep(-0.12, -0.1, u);
		a = split;
		col = S;
		float pin = band(u, -0.09, -0.06, 0.006);
		if (pin > a) { col = A; a = pin; }
	} else if (id == 23) {                          // bike: hazard on the flanks and tail
		float zone = max(side * band(h, -0.55, 0.0, 0.01), tail * step(0.7, t));
		float d = fract((u * 2.2 + h * 1.8) * 1.0);
		a = zone;
		col = mix(dark, A, step(0.5, d));
	} else if (id == 24) {                          // bike: flames up the flank
		float edge = flame_edge(t * 0.9, 0.0, -0.55) * 0.9 - 0.12;
		float inner = edge * 0.6 - 0.25;
		float o = (1.0 - smoothstep(edge, edge + 0.015, h)) * step(-0.8, h);
		float i = (1.0 - smoothstep(inner, inner + 0.015, h)) * step(-0.8, h);
		a = o * (side + nose * 0.5);
		col = i > 0.5 ? S : A;
	}
	return vec4(col, clamp(a, 0.0, 1.0));
}

void fragment() {
	vec3 c = vcol.rgb;
	float zp = max(near(c, vec3(0.68, 0.73, 0.79)), near(c, vec3(0.15, 0.16, 0.19)));
	float zs = max(near(c, vec3(0.42, 0.47, 0.53)), near(c, vec3(0.70, 0.71, 0.74)));
	float painted = plain > 0.5 ? 0.0 : max(zp, zs);
	float kind_stock = stock;

	vec3 base = c;
	float metallic = 0.38;
	float rough = 0.56;
	float emit_amount = 0.0;
	vec3 emit_col = vec3(0.0);

	if (kind_stock < 0.5) {
		vec3 q = (lpos - centre) / half_ext;
		vec3 n = normalize(lnorm);
		vec3 P = primary;
		vec3 S = secondary;
		vec3 A = accent;
		float em = 0.0;
		vec4 g = pattern(graphic, q, n, P, S, A, em);
		vec3 paint = zp > zs ? P : S;
		paint = mix(S, P, zp / max(zp + zs, 0.001));
		paint = mix(paint, g.rgb, g.a);
		// Fine metallic flake, so metallic and pearl read as flake rather than a flat colour.
		float flake = hash(floor(lpos.xz * 90.0) + floor(lpos.y * 90.0));
		vec3 view_dir = normalize(VIEW);
		float fres = pow(1.0 - clamp(dot(normalize(NORMAL), view_dir), 0.0, 1.0), 1.6);

		float m_ = 0.15;
		float r_ = 0.2;
		if (finish == 1) { m_ = 0.0; r_ = 0.9; }
		else if (finish == 2) { m_ = 0.1; r_ = 0.45; }
		else if (finish == 3) { m_ = 0.85; r_ = 0.3 + 0.12 * flake; paint *= 0.92 + 0.16 * flake; }
		else if (finish == 4) { m_ = 0.45; r_ = 0.22; paint = mix(paint, hue_shift(paint, 2.2 + shimmer), fres * 1.2); }
		else if (finish == 5) { m_ = 0.15; r_ = 0.2; }
		if (shimmer > 0.0) {
			float tint = lpos.x * 0.8 + lpos.z * 0.35 + fres * 3.0;
			paint = mix(paint, hue_shift(paint, tint * 2.4), clamp(shimmer * (0.35 + fres), 0.0, 0.9));
			m_ = max(m_, 0.55);
			r_ = min(r_, 0.2);
		}
		// Carbon fibre weave on the secondary panels.
		if (finish == 5 && zs > 0.5) {
			vec3 an = abs(normalize(lnorm));
			vec2 uv2 = an.y > an.x && an.y > an.z ? lpos.xz : (an.x > an.z ? lpos.zy : lpos.xy);
			vec2 cell = floor(uv2 * 26.0);
			vec2 f = fract(uv2 * 26.0) - 0.5;
			float chk = mod(cell.x + cell.y, 2.0);
			float fibre = chk > 0.5 ? 1.0 - abs(f.x) * 1.6 : 1.0 - abs(f.y) * 1.6;
			float fade = 1.0 - smoothstep(6.0, 22.0, length(VERTEX));
			vec3 weave = vec3(0.025) + vec3(0.10) * fibre;
			paint = mix(vec3(0.05), weave, fade);
			m_ = 0.35;
			r_ = 0.22;
		}
		base = mix(c, paint, painted);
		metallic = mix(0.38, m_, painted);
		rough = mix(0.56, r_, painted);
		if (g.a > 0.02 && painted > 0.5 && em > 0.0) {
			emit_amount = glow * em * g.a * painted;
			emit_col = g.rgb;
		}
		if (plain > 0.5) {
			metallic = 0.0;
			rough = 0.86;
		}
		// The decal is stuck over the body, whatever the panel colour underneath.
		if (decal >= 0) {
			float sg = n.x > 0.0 ? 1.0 : -1.0;
			float sidew = smoothstep(0.4, 0.7, abs(n.x));
			float uu = 0.5 + sg * -1.0 * (lpos.z - decal_box.x) / decal_box.z;
			float vv = 0.5 - (lpos.y - decal_box.y) / decal_box.w;
			if (sidew > 0.0 && uu > 0.0 && uu < 1.0 && vv > 0.0 && vv < 1.0) {
				vec2 cell_uv = vec2(float(decal % 4), float(decal / 4));
				vec4 tx = texture(decals, (cell_uv + vec2(uu, vv)) / 4.0);
				base = mix(base, tx.rgb, tx.a * sidew);
				metallic = mix(metallic, 0.0, tx.a * sidew);
				rough = mix(rough, 0.5, tx.a * sidew);
				emit_amount = emit_amount * (1.0 - tx.a * sidew);
			}
		}
	}

	// Rain: a wetter paint is darker and glossier.
	base *= 1.0 - 0.14 * wet;
	rough = mix(rough, rough * 0.45, wet);
	ALBEDO = base;
	METALLIC = metallic;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = 0.55;
	EMISSION = emit_col * emit_amount;
}
