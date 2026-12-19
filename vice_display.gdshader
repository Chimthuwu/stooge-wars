shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform vec4 accent : source_color;
uniform int brand = 0;

float ring(vec2 p, float r, float w) {
	return 1.0 - smoothstep(w, w + 0.013, abs(length(p) - r));
}

void fragment() {
	vec2 uv = UV;
	vec2 q = (uv - vec2(0.5, 0.37)) * vec2(1.7, 1.2);
	float clock = TIME * 0.65;
	float r = length(q);
	float sweep = 0.5 + 0.5 * cos(atan(q.y, q.x) * 8.0 - clock * 2.3);
	float mark = 0.0;
	if (brand == 0) {
		vec2 star = abs(q);
		mark = ring(q, 0.29, 0.008) * (0.35 + sweep * 0.65);
		mark += ring(q, 0.245, 0.012);
		mark += 1.0 - smoothstep(0.155, 0.17, star.x + star.y);
		mark -= 0.85 * (1.0 - smoothstep(0.108, 0.122, star.x + star.y));
	} else if (brand == 1) {
		float wave = sin(q.x * 32.0 + clock * 2.0) * exp(-7.0 * abs(q.x)) * 0.28;
		mark = (1.0 - smoothstep(0.012, 0.032, abs(q.y - wave))) * (1.0 - smoothstep(0.34, 0.76, abs(q.x)));
		mark += ring(q, 0.25, 0.004) * sweep;
	} else if (brand == 2) {
		vec2 eye = vec2(q.x, q.y * 1.8);
		mark = ring(eye, 0.29, 0.014) + ring(q, 0.105, 0.028);
		mark += ring(q, 0.256, 0.006) * sweep;
	} else {
		vec2 h = q;
		h.y *= -1.0;
		h.x = abs(h.x);
		float lobes = length(h - vec2(0.125, 0.105)) - 0.145;
		float wedge = max(h.x + 0.82 * abs(h.y + 0.04) - 0.25, h.y - 0.105);
		mark = (1.0 - smoothstep(0.004, 0.025, min(lobes, wedge))) * (0.66 + 0.14 * sin(clock));
	}
	float circuit = pow(0.5 + 0.5 * sin(uv.x * 84.0), 15.0) * pow(0.5 + 0.5 * cos(uv.y * 58.0), 5.0);
	float edge = max(1.0 - smoothstep(0.012, 0.023, uv.x), smoothstep(0.977, 0.988, uv.x));
	float bar = (1.0 - smoothstep(0.007, 0.018, abs(uv.y - 0.945))) * (0.36 + 0.6 * smoothstep(0.3, 0.75, fract(uv.x * 8.0 - clock)));
	float haze = max(0.0, 0.24 - r * 0.28);
	vec3 art = vec3(0.016, 0.012, 0.026) + accent.rgb * (haze + mark * 0.96 + circuit * 0.16 + bar + edge * 0.42);
	vec2 cell = fract(uv * vec2(155.0, 96.0));
	float grid = mix(0.82, 1.0, smoothstep(0.08, 0.22, min(cell.x, cell.y)));
	ALBEDO = art * grid;
}
