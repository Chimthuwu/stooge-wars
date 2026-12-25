shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_opaque;
// Everything built beyond an arena (horizon/scenery.gd): ridges, mesas, towers, stacks, cranes. It is lit by
// hand from the map's own key light, and washes into the sky's horizon colour with distance and with
// nearness to the ground, so the far world and the sky meet without a seam. Towers carry windows that
// come on after dark, lights stay two pixels wide at any range, and advertising panels cycle.
// COLOR.a says what a vertex is: 0 ground or rock, 0.2 a wall with windows, 0.4 a steady lamp,
// 0.6 a slow red beacon, 0.8 a white strobe, 1.0 an advertising panel. Lamps carry their corner in UV2
// and their phase in UV.x.

uniform vec3 sun_dir = vec3(0.3, 0.6, 0.2);
uniform vec3 sun_colour = vec3(1.0, 0.9, 0.8);
uniform vec3 ambient = vec3(0.35, 0.37, 0.42);
uniform vec3 haze = vec3(0.6, 0.62, 0.66);          // the sky at the horizon
uniform vec3 haze_high = vec3(0.4, 0.5, 0.62);      // the sky a little higher
uniform float haze_near = 250.0;
uniform float haze_scale = 1500.0;
uniform float haze_max = 0.94;
uniform float ground_y = 0.0;
uniform float ground_haze = 0.35;                   // extra haze low down, so feet sink into the air
uniform float ground_reach = 60.0;
uniform float night = 0.0;
uniform vec3 window_colour = vec3(1.0, 0.76, 0.45);
uniform vec3 window_cool = vec3(0.62, 0.78, 1.0);
uniform float window_share = 0.35;                  // windows lit at night
uniform float window_day = 0.06;
uniform float light_size = 0.0026;                  // a lamp's radius per metre of distance
uniform float lamp_gain = 1.0;
uniform float flash = 0.0;

varying vec3 world;
varying vec3 wnormal;
varying float kind;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	kind = COLOR.a;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Writing POSITION anywhere means writing it everywhere: Godot then skips its own transform.
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (kind > 0.3 && kind < 0.9) {
		float size = max(-view.z * light_size, 0.6);
		view.xy += UV2 * size;
	}
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	vec3 to = world - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 dir = to / max(dist, 0.001);
	float f = haze_max * (1.0 - exp(-max(dist - haze_near, 0.0) / haze_scale));
	float low = exp(-max(world.y - ground_y, 0.0) / ground_reach) * ground_haze * smoothstep(haze_near, haze_near + 600.0, dist);
	f = clamp(f + low * (1.0 - f), 0.0, haze_max);
	vec3 air = mix(haze, haze_high, smoothstep(-0.02, 0.3, dir.y));
	vec3 base = COLOR.rgb;
	vec3 lit = vec3(0.0);
	vec3 glow = vec3(0.0);
	if (kind > 0.3 && kind < 0.9) {
		// A lamp: round, bright, and some of it blinks.
		float r = length(UV2);
		if (r > 1.0) {
			discard;
		}
		float on = 1.0;
		if (kind > 0.5 && kind < 0.7) {
			on = smoothstep(0.0, 0.15, sin((TIME * 0.9 + UV.x * 7.0) * 3.14159)) * 0.9 + 0.1;
		} else if (kind > 0.7) {
			on = step(0.92, fract(TIME * 0.75 + UV.x));
		}
		float vis = (kind > 0.5) ? 1.0 : mix(0.15, 1.0, smoothstep(0.15, 0.7, night));
		glow = base * on * vis * (1.0 - r * r * 0.6) * lamp_gain * 2.2;
		ALBEDO = air * f * 0.5 + glow * (1.0 - f * 0.55);
	} else {
		vec3 n = normalize(wnormal);
		if (dot(n, dir) > 0.0) {
			n = -n;    // both sides are drawn: light the one we see
		}
		float sun_up = smoothstep(-0.08, 0.12, normalize(sun_dir).y);
		float diffuse = max(dot(n, normalize(sun_dir)), 0.0);
		lit = base * (ambient + sun_colour * diffuse * (0.35 + 0.65 * sun_up));
		lit += vec3(0.75, 0.8, 1.0) * flash * 0.35 * base;
		if (kind > 0.1 && kind < 0.3) {
			// Windows: a grid in metres on the wall, lit at random after dark, faded to their average
			// where a floor is smaller than a pixel so nothing shimmers.
			// The building's style (bag.style in UV2.x): ribbon offices, punched flats, curtain glass, the old grid.
			float st = UV2.x;
			vec2 cellm = vec2(3.1, 3.5);
			vec4 box = vec4(0.2, 0.8, 0.28, 0.82);         // pane: x from, x to, y from, y to
			float glass = 0.0;
			if (st < 0.3) { cellm = vec2(3.0, 3.7); box = vec4(0.04, 0.96, 0.34, 0.86); }
			else if (st < 0.6) { cellm = vec2(2.7, 3.0); box = vec4(0.3, 0.72, 0.22, 0.8); }
			else if (st < 0.8) { cellm = vec2(1.6, 3.9); box = vec4(0.04, 0.96, 0.06, 0.94); glass = 1.0; }
			vec2 g = UV / cellm;
			vec2 id = floor(g);
			vec2 c = fract(g);
			float pane = step(box.x, c.x) * step(c.x, box.y) * step(box.z, c.y) * step(c.y, box.w);
			// Offices light whole floors together, flats a room at a time.
			float pick = st < 0.3 || glass > 0.5 ? mix(hash12(vec2(id.y, floor(st * 977.0))), hash12(id), 0.25) : hash12(id);
			float share = mix(window_day, window_share, night);
			float on = step(pick, share) * pane;
			float detail = 1.0 - smoothstep(0.35, 0.9, max(fwidth(g.x), fwidth(g.y)));
			float lamp = mix(share * 0.36 * (box.y - box.x) * (box.w - box.z) * 2.6, on, detail);
			vec3 tint = mix(window_colour, window_cool, step(0.7, hash12(id + 17.0)));
			if (glass > 0.5) tint = mix(tint, window_cool, 0.4);
			lit = mix(lit, lit * 0.55 + air * 0.12, pane * detail * (1.0 - night) * 0.6);
			// Curtain glass gives back the sky above the horizon by day, more at a glancing angle.
			float graze = pow(1.0 - abs(dot(n, dir)), 2.0);
			lit = mix(lit, haze_high * 0.9 + sun_colour * 0.08, glass * (0.25 + 0.45 * graze) * (1.0 - night * 0.8));
			glow = tint * lamp * (0.25 + 0.95 * night) * 1.1;
		} else if (kind > 0.9) {
			// An advertising panel: two colours chasing each other, slower stripes behind.
			float t = TIME * 0.3 + UV.x * 0.05;
			vec3 a = 0.5 + 0.5 * cos(6.28318 * (vec3(0.0, 0.33, 0.67) + floor(t) * 0.37 + base));
			vec3 b = 0.5 + 0.5 * cos(6.28318 * (vec3(0.0, 0.33, 0.67) + floor(t + 0.5) * 0.53 + base.gbr));
			float bars = step(0.5, fract(UV.y * 0.08 - TIME * 0.4 + UV.x * 0.01));
			glow = mix(a, b, bars * 0.6) * (0.7 + 0.8 * night);
			lit *= 0.3;
		}
		ALBEDO = mix(lit, air, f) + glow * (1.0 - f * 0.72);
	}
}
