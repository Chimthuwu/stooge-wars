shader_type sky;
// The sky over every arena (docs/horizon/README.md). A gradient with scattering round the sun, three
// layers of cloud at three heights on winds of their own, cumulus towers standing on the horizon, a far
// storm that lights up from inside, stars and a milky band, a moon in its phase, the odd shooting star
// and satellite, crepuscular rays, a lit city's glow on its own cloud, desert dust, and for Orbital Siege
// a planet. Whoever owns the day (district weather, Dustbowl's clock, or the profile) drives the first
// block; horizon/profiles.gd sets the rest once per map.

// The day: the same names weather/district_weather.gd already sends.
uniform vec3 zenith = vec3(0.12, 0.22, 0.42);
uniform vec3 horizon = vec3(0.62, 0.62, 0.66);
uniform vec3 sun_colour = vec3(1.0, 0.86, 0.66);
uniform vec3 sun_dir = vec3(0.3, 0.45, -0.6);
uniform float use_light0 = 0.0;     // take the sun from the scene's key light (Dustbowl)
uniform float night = 0.0;
uniform float cloud = 0.4;          // how much of the sky is cloud
uniform float flash = 0.0;          // lightning overhead
uniform float drift = 0.0;          // the weather's own wind clock
uniform float skyline = 0.0;        // the old painted skyline band: 0 none, 1 all round, 2 inland only

// The place.
uniform vec3 ground = vec3(0.16, 0.16, 0.17);   // below the horizon: the haze floor
uniform vec3 glow = vec3(0.0);                   // a lit city's light on cloud bases and the low sky
uniform vec3 cloud_tint = vec3(1.0);
uniform vec3 shade_tint = vec3(0.62, 0.64, 0.72);
uniform float cloud_scale = 1.0;
uniform vec2 wind = vec2(1.0, 0.35);
uniform float speed = 1.0;
uniform float cumulus = 1.0;
uniform float alto = 0.5;
uniform float cirrus = 0.5;
uniform float towers = 0.0;
uniform vec3 storm_dir = vec3(1.0, 0.0, 0.0);
uniform float storm = 0.0;
uniform float stars = 1.0;
uniform float milky = 0.5;
uniform vec3 moon_dir = vec3(-0.4, 0.5, 0.6);
uniform float moon_phase = 0.7;     // 0 new, 1 full
uniform float moon_size = 0.018;
uniform vec3 moon_tint = vec3(0.92, 0.94, 1.0);
uniform float moon_day = 0.25;      // how much of the moon shows in daylight
uniform float rays = 0.5;
uniform float dust = 0.0;
uniform vec3 dust_colour = vec3(0.7, 0.5, 0.35);
uniform vec3 planet_dir = vec3(0.0, 0.3, -1.0);
uniform float planet_size = 0.0;
uniform vec3 planet_a = vec3(0.3, 0.5, 0.8);
uniform vec3 planet_b = vec3(0.9, 0.8, 0.6);
uniform float planet_rings = 0.0;
uniform float meteors = 0.3;
uniform float satellites = 0.0;
uniform float seed = 0.0;
uniform float sky_gain = 1.0;
uniform float ground_auto = 1.0;   // below the horizon: the horizon's own colour, darkened, rather than `ground`
uniform float space = 0.0;         // no horizon at all: stars all round, nothing below
uniform sampler2D panorama : source_color, filter_linear, hint_default_black;
uniform float panorama_mix = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}
float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p, int octaves) {
	float v = 0.0;
	float a = 0.5;
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < octaves; i++) {
		v += a * noise(p);
		p = turn * p * 2.03 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}

// A billowing layer: warped noise cut at the coverage, soft at the edge.
float billow(vec2 p, float cover, int octaves) {
	vec2 warp = vec2(fbm(p * 0.45 + vec2(5.2, 1.3), 3), fbm(p * 0.45 + vec2(1.7, 9.2), 3));
	float n = fbm(p + warp * 1.4, octaves);
	float cut = mix(0.74, 0.30, cover);
	return smoothstep(cut, cut + 0.18, n);
}

vec3 night_cloud() {
	return glow * 1.3 + zenith * 0.7 + moon_tint * 0.05 * moon_phase;
}

vec3 moon_disc(vec3 d, vec3 md, float size, vec3 sun_side, out float cover) {
	cover = 0.0;
	vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
	vec3 upv = cross(right, md);
	vec2 q = vec2(dot(d, right), dot(d, upv)) / size;
	float r2 = dot(q, q);
	if (dot(d, md) < 0.0 || r2 > 1.0) {
		return vec3(0.0);
	}
	cover = smoothstep(1.0, 0.92, r2);
	float z = sqrt(max(1.0 - r2, 0.0));
	vec3 n = q.x * right + q.y * upv - z * md;
	float lit = smoothstep(-0.04, 0.12, dot(n, sun_side));
	float maria = 0.72 + 0.28 * smoothstep(0.35, 0.65, fbm(q * 2.3 + vec2(seed, 3.0), 4));
	return moon_tint * (0.035 + lit * maria) * (0.85 + 0.15 * z);
}

float star_field(vec3 d, float scale, float density) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	float pick = hash13(cell + seed);
	if (pick > density) {
		return 0.0;
	}
	vec3 centre = cell + 0.5 + (vec3(hash13(cell + 1.3), hash13(cell + 2.7), hash13(cell + 4.1)) - 0.5) * 0.6;
	float dist = length(p - centre);
	float size = 0.10 + 0.22 * hash13(cell + 7.7);
	float twinkle = 0.7 + 0.3 * sin(TIME * (1.5 + 3.0 * hash13(cell + 9.1)) + pick * 60.0);
	return smoothstep(size, 0.0, dist) * twinkle * (0.25 + 0.75 * pow(hash13(cell + 5.5), 3.0));
}

// One streak along a great circle every few seconds, somewhere.
float meteor(vec3 d) {
	float period = 5.5;
	float clock = TIME / period + seed * 3.7;
	float k = floor(clock);
	float t = fract(clock);
	if (hash11(k * 1.37) > meteors || t > 0.14) {
		return 0.0;
	}
	vec3 a = normalize(vec3(hash11(k * 2.1) - 0.5, 0.45 + 0.35 * hash11(k * 3.3), hash11(k * 4.7) - 0.5));
	vec3 b = normalize(a + normalize(vec3(hash11(k * 5.9) - 0.5, -0.35, hash11(k * 6.1) - 0.5)) * 0.32);
	vec3 n = normalize(cross(a, b));
	float off = abs(dot(d, n));
	vec3 side = cross(n, a);
	float span = acos(clamp(dot(a, b), -1.0, 1.0));
	float s = atan(dot(d, side), dot(d, a)) / span;
	float u = t / 0.14;
	float tail = smoothstep(u - 0.35, u, s) * step(s, u) * step(0.0, s);
	return tail * smoothstep(0.0022, 0.0, off) * sin(u * 3.14159) * 1.6;
}

float satellite(vec3 d, float which) {
	vec3 axis = normalize(vec3(hash11(which + seed) - 0.5, 0.3, hash11(which * 7.1 + seed) - 0.5));
	vec3 a = normalize(cross(axis, vec3(0.0, 1.0, 0.0)));
	vec3 b = cross(axis, a);
	float ang = TIME * (0.008 + 0.006 * hash11(which * 3.3)) + which * 2.0;
	vec3 at = a * cos(ang) + b * sin(ang);
	if (at.y < 0.12) {
		return 0.0;
	}
	return smoothstep(0.0018, 0.0, length(d - at)) * (0.6 + 0.4 * step(0.5, fract(TIME * 0.7 + which)));
}

void sky() {
	vec3 d = EYEDIR;
	vec3 sun = normalize(use_light0 > 0.5 && LIGHT0_ENABLED ? LIGHT0_DIRECTION : sun_dir);
	float up = d.y;
	float high = clamp(up, 0.0, 1.0);
	float around = atan(d.x, d.z);
	float cos_sun = dot(d, sun);
	float day = 1.0 - night;
	float low_sun = 1.0 - smoothstep(0.0, 0.35, sun.y);
	float t = TIME * speed;
	bool cheap = AT_CUBEMAP_PASS;

	// The gradient, then the light scattered round the sun and the warm band it leaves on the horizon.
	vec3 col = mix(horizon, zenith, pow(high, 0.48));
	if (panorama_mix > 0.0) {
		col = mix(col, texture(panorama, SKY_COORDS).rgb, panorama_mix);
	}
	float clear = 1.0 - smoothstep(0.5, 0.98, cloud);
	float glow_sun = max(cos_sun, 0.0);
	col += sun_colour * (pow(glow_sun, 5.0) * 0.22 + pow(glow_sun, 40.0) * 0.35) * (0.35 + 0.65 * clear) * (0.3 + 0.7 * day);
	col += sun_colour * exp(-abs(up) * 9.0) * low_sun * (0.25 + 0.55 * pow(glow_sun, 2.0)) * day * 0.55;
	// The pink belt opposite the setting sun.
	col += vec3(0.30, 0.16, 0.22) * low_sun * day * exp(-abs(up - 0.08) * 12.0) * pow(max(-cos_sun, 0.0), 2.0) * 0.6;
	// A lit city's light pollution, low on the sky.
	col += glow * exp(-high * 5.5) * night;

	// Night: stars, a milky band, satellites and shooting stars.
	float dark = smoothstep(0.35, 0.95, night) * clear;
	if (space > 0.5) {
		dark = 1.0;
	}
	if (!cheap && dark > 0.01 && (up > 0.0 || space > 0.5)) {
		vec3 band_n = normalize(vec3(0.35, 0.55, 0.76));
		float g = dot(d, band_n);
		float band = exp(-g * g * 26.0) * milky;
		float dust_lane = fbm(vec2(around * 6.0, g * 30.0) + seed, 4);
		col += vec3(0.42, 0.44, 0.56) * band * smoothstep(0.3, 0.8, dust_lane) * 0.12 * dark;
		float s = star_field(d, 220.0, 0.10 + band * 0.25) + star_field(d, 520.0, 0.045 + band * 0.2) * 0.7;
		col += vec3(0.85, 0.9, 1.0) * s * stars * dark * (space > 0.5 ? 1.0 : smoothstep(0.02, 0.2, up)) * 1.4;
		col += vec3(1.0, 0.95, 0.85) * (satellite(d, 1.0) + satellite(d, 2.0)) * satellites * dark;
		col += vec3(0.9, 0.95, 1.0) * meteor(d) * dark;
	}

	// The moon, in its phase, lit from where the sun is.
	vec3 md = normalize(moon_dir);
	vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
	float th = (1.0 - moon_phase) * 3.14159;
	vec3 sun_side = normalize(-md * cos(th) + right * sin(th));
	float moon_cover;
	vec3 moon = moon_disc(d, md, moon_size, sun_side, moon_cover);
	float moon_vis = mix(moon_day, 1.0, smoothstep(0.2, 0.8, night)) * (0.4 + 0.6 * clear);
	col = mix(col, col * 0.4 + moon * 1.6, moon_cover * moon_vis);
	float halo = max(dot(d, md), 0.0);
	col += moon_tint * pow(halo, 900.0) * 0.18 * night * moon_phase + moon_tint * pow(halo, 60.0) * 0.04 * night * moon_phase;

	// A planet hanging in the sky, banded, with a terminator and rings.
	if (planet_size > 0.0) {
		vec3 pd = normalize(planet_dir);
		vec3 pr = normalize(cross(pd, vec3(0.0, 1.0, 0.0)));
		vec3 pu = cross(pr, pd);
		vec2 q = vec2(dot(d, pr), dot(d, pu)) / planet_size;
		float r2 = dot(q, q);
		vec2 rq = vec2(q.x, (q.y + q.x * 0.25) * 4.2);
		float rr = length(rq);
		float ring = planet_rings * smoothstep(1.35, 1.4, rr) * smoothstep(2.3, 2.2, rr) * (0.55 + 0.45 * sin(rr * 40.0)) * step(0.0, dot(d, pd));
		bool behind = r2 < 1.0 && q.y + q.x * 0.25 > 0.0;
		if (r2 < 1.0 && dot(d, pd) > 0.0) {
			float z = sqrt(1.0 - r2);
			vec3 n = q.x * pr + q.y * pu - z * pd;
			float lit = smoothstep(-0.15, 0.35, dot(n, sun));
			float bands = fbm(vec2(q.y * 7.0 + fbm(q * 3.0, 3) * 0.8, q.x * 0.6) + seed, 4);
			vec3 surface = mix(planet_a, planet_b, bands);
			vec3 planet = surface * (0.04 + lit * 1.1) + vec3(0.25, 0.4, 0.8) * pow(1.0 - z, 3.0) * 0.5 * lit;
			col = mix(col, planet, smoothstep(1.0, 0.97, r2));
		}
		if (!(behind)) {
			col += mix(planet_b, vec3(1.0), 0.4) * ring * 0.35;
		}
	}

	// Cloud, in three layers, each projected onto its own height and moving on its own wind.
	vec2 w = normalize(wind);
	vec2 wp = vec2(-w.y, w.x);
	if (up > -0.02) {
		float fade = smoothstep(-0.02, 0.09, up);
		float haze_k = 1.0 - smoothstep(0.0, 0.32, up);
		vec2 sun2 = normalize(sun.xz + vec2(0.0001));
		vec3 lit_c = mix(vec3(1.0), sun_colour, 0.55 + 0.35 * low_sun) * cloud_tint;
		vec3 shade = mix(horizon, zenith, 0.45) * shade_tint;
		vec3 night_c = night_cloud();
		float stormy = smoothstep(0.55, 1.0, cloud);

		// High cirrus, drawn out along the wind.
		if (cirrus > 0.0) {
			vec2 uv = d.xz / (up + 0.22) * 0.55 * cloud_scale;
			vec2 s = vec2(dot(uv, w), dot(uv, wp) * 4.5) + vec2(t * 0.004 + drift * 0.3, seed);
			float c = smoothstep(0.52, 0.86, fbm(s * vec2(1.0, 1.0) + vec2(fbm(s * 0.7, 3), 0.0), cheap ? 3 : 5)) * cirrus * (0.6 + 0.4 * (1.0 - stormy));
			vec3 cc = mix(lit_c * 1.05 + sun_colour * low_sun * 0.35, night_c * 0.6, night);
			col = mix(col, cc, c * fade * 0.55 * (1.0 - haze_k * 0.6));
		}
		// Mid-level altocumulus: small cells in rows.
		if (alto > 0.0) {
			vec2 uv = d.xz / (up + 0.13) * 1.9 * cloud_scale + (wp * 0.4 + w) * (t * 0.007 + drift * 0.6) + vec2(seed * 1.7, 0.0);
			float rows = 0.75 + 0.25 * sin(dot(uv, wp) * 3.0 + fbm(uv * 0.5, 2) * 4.0);
			float c = billow(uv * 2.2, clamp(cloud * 0.8 + 0.1, 0.0, 1.0) * rows, cheap ? 3 : 4) * alto;
			float l = 1.0 - billow(uv * 2.2 + sun2 * 0.08, clamp(cloud * 0.8 + 0.1, 0.0, 1.0) * rows, 3) * 0.5;
			vec3 cc = mix(mix(shade, lit_c, l), night_c * 0.8, night);
			col = mix(col, cc, c * fade * 0.75 * (1.0 - haze_k * 0.5));
		}
		// The low cumulus deck: big, lit on the sun side, dark underneath, with a bright lip into the sun.
		if (cumulus > 0.0) {
			vec2 uv = d.xz / (up + 0.065) * 0.75 * cloud_scale + w * (t * 0.011 + drift) + vec2(0.0, seed * 2.3);
			float c = billow(uv, cloud, cheap ? 3 : 6) * cumulus;
			if (c > 0.001) {
				float toward = billow(uv + sun2 * 0.12, cloud, cheap ? 2 : 4);
				float l = clamp(1.0 - toward * 0.75 + (1.0 - c) * 0.35, 0.0, 1.0);
				vec3 cc = mix(shade * (1.0 - stormy * 0.55), lit_c * (1.0 - stormy * 0.45), l);
				cc += sun_colour * pow(glow_sun, 6.0) * (1.0 - c) * 1.4 * day;
				cc = mix(cc, night_c * (0.7 + 0.5 * (1.0 - l)), night);
				cc += vec3(0.75, 0.8, 1.0) * flash * (0.4 + c * 1.2);
				cc = mix(cc, horizon * (1.0 - stormy * 0.3), haze_k * 0.55);
				col = mix(col, cc, c * fade * (0.8 + 0.2 * stormy));
			}
		}
		// Crepuscular rays, out of the gaps round a low sun.
		if (rays > 0.0 && sun.y > -0.05 && !cheap) {
			vec3 b1 = normalize(cross(sun, vec3(0.0, 1.0, 0.0)));
			vec3 b2 = cross(b1, sun);
			vec3 v = d - sun * cos_sun;
			float ang = atan(dot(v, b1), dot(v, b2));
			float beam = smoothstep(0.45, 0.8, noise(vec2(ang * 9.0 + seed, t * 0.03))) * smoothstep(0.3, 0.9, noise(vec2(ang * 23.0, 4.0)));
			float broken = 1.0 - abs(cloud - 0.55) * 1.6;
			col += sun_colour * beam * pow(glow_sun, 3.0) * rays * clamp(broken, 0.0, 1.0) * day * 0.22 * smoothstep(0.98, 0.6, cos_sun);
		}
	}

	// Cumulus towers standing on the horizon, sun-lit at the top.
	if (towers > 0.0 && up > -0.03) {
		float sector = smoothstep(0.42, 0.72, noise(vec2(around * 1.3 + seed * 5.0, 0.5)));
		float profile = (0.035 + 0.17 * pow(fbm(vec2(around * 4.0 + seed, 0.0), 4), 1.8)) * towers * sector;
		float edge = fbm(vec2(around * 26.0, up * 38.0) + seed + t * 0.003, cheap ? 2 : 4);
		float inside = smoothstep(profile, profile - 0.03, up + (edge - 0.5) * 0.035);
		if (inside > 0.0) {
			float shade_t = smoothstep(0.0, profile + 0.01, up);
			float lit = 0.5 + 0.5 * dot(normalize(vec2(sin(around), cos(around))), normalize(sun.xz + vec2(0.0001)));
			vec3 body = mix(mix(horizon, zenith, 0.3) * 0.75, mix(vec3(1.0), sun_colour, 0.4 + 0.5 * low_sun), shade_t * (0.35 + 0.65 * lit) * day);
			body = mix(body, night_cloud(), night);
			body = mix(body, horizon, 0.35);
			col = mix(col, body, inside * 0.92);
		}
	}

	// A far storm: a dark wall of cloud on one bearing, lit from inside now and then.
	if (storm > 0.0 && up > -0.03) {
		vec2 sd = normalize(storm_dir.xz + vec2(0.0001));
		float bearing = dot(normalize(d.xz + vec2(0.0001)), sd);
		float mass = smoothstep(0.55, 0.95, bearing) * (1.0 - smoothstep(0.0, 0.22 + 0.06 * fbm(vec2(around * 9.0, 1.0), 3), up));
		mass *= 0.6 + 0.4 * fbm(vec2(around * 14.0, up * 20.0) + t * 0.01, 3);
		vec3 body = mix(zenith * 0.4, horizon * 0.55, 0.4);
		col = mix(col, body, mass * storm * 0.85);
		float beat = floor(TIME * 7.0 + seed * 11.0);
		float strike = step(0.9, hash11(beat * 0.37)) * step(0.4, hash11(beat * 0.91 + 3.0));
		float place = smoothstep(0.35, 0.0, abs(around - atan(sd.x, sd.y) - (hash11(beat) - 0.5) * 0.8));
		col += vec3(0.62, 0.66, 0.95) * strike * mass * storm * (0.35 + place * 1.4) * fbm(vec2(around * 30.0, up * 40.0), 3);
	}

	// Dust raised off a dry land, thickest low down and moving.
	if (dust > 0.0) {
		float k = exp(-max(up, 0.0) * 7.0) * (0.55 + 0.45 * fbm(vec2(around * 3.0 - t * 0.01, up * 6.0) + seed, 4));
		vec3 dc = dust_colour * (0.45 + 0.55 * day) * (0.6 + 0.6 * pow(glow_sun, 2.0));
		col = mix(col, dc, clamp(k * dust, 0.0, 0.85));
	}

	// The weather's old painted skyline, for any map still asking for it.
	if (skyline > 0.5) {
		float round_ = around / 6.28318 + 0.5;
		float inland = skyline > 1.5 ? smoothstep(0.25, -0.15, d.z) : 1.0;
		float block = floor(round_ * 140.0);
		float tall = (0.018 + 0.075 * pow(hash12(vec2(block, 3.0)), 2.2)) * inland * (0.7 + 0.3 * step(0.15, fract(round_ * 140.0)));
		if (up < tall && up > -0.02 && inland > 0.02) {
			vec3 body = mix(horizon * 0.55, zenith * 0.6, 0.35) * (1.0 - night * 0.55);
			vec2 win = vec2(floor(round_ * 1100.0), floor(up * 240.0));
			float on = step(1.0 - 0.28 * night, hash12(win)) * step(0.35, fract(round_ * 1100.0)) * step(0.4, fract(up * 240.0));
			col = mix(body, vec3(1.0, 0.72, 0.4), on * 0.8);
		}
	}

	// The sun's own disc, last so cloud does not paint over a clear sun.
	col += sun_colour * smoothstep(0.99935, 0.99968, cos_sun) * 3.0 * clear * smoothstep(-0.02, 0.02, sun.y);

	// Below the horizon: the haze floor, never black.
	if (space < 0.5) {
		vec3 floor_c = ground_auto > 0.5 ? horizon * 0.62 + glow * night * 0.3 : ground;
		col = mix(col, floor_c, smoothstep(0.0, -0.12, up));
	}
	COLOR = col * sky_gain;
}
