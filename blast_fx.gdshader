shader_type spatial;
// One shader for every piece of an explosion (blast_fx.gd). Premultiplied alpha, so a part can glow
// (colour with little alpha: added light) or hide what is behind it (smoke: alpha) in the same pass.
//   kind 0 flash   a white-hot burst, gone in a tenth of a second
//   kind 1 fire    a turbulent ball that cools from white through orange to a smoky dark red
//   kind 2 smoke   rolling grey, lit orange by the fire while it burns
//   kind 3 ring    dust thrown out along the ground (lies flat)
//   kind 4 scorch  a black blotch left on the ground (lies flat)
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;

uniform int kind = 1;
uniform float age = 0.0;        // 0 at the bang, 1 at the end of this part's life
uniform float seed = 0.0;
uniform float opacity = 1.0;
uniform float glow = 1.0;       // how much the fire still lights its smoke
uniform bool billboard = true;
uniform float lift = 0.0;       // pulls a sprite toward the camera, so the ground does not cut it

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float total = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 4; i++) {
		total += noise(p) * amp;
		p = p * 2.03 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return total;
}

void vertex() {
	if (billboard) {
		float scale = length(MODEL_MATRIX[0].xyz);
		vec3 centre = MODEL_MATRIX[3].xyz;
		vec3 to_eye = normalize(INV_VIEW_MATRIX[3].xyz - centre);
		vec3 world = centre + to_eye * lift * scale
			+ INV_VIEW_MATRIX[0].xyz * VERTEX.x * scale + INV_VIEW_MATRIX[1].xyz * VERTEX.y * scale;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	}
}

vec3 heat_ramp(float h) {
	vec3 col = mix(vec3(0.22, 0.03, 0.01), vec3(0.95, 0.25, 0.03), smoothstep(0.0, 0.35, h));
	col = mix(col, vec3(1.0, 0.62, 0.16), smoothstep(0.3, 0.65, h));
	col = mix(col, vec3(1.0, 0.95, 0.75), smoothstep(0.7, 1.0, h));
	return col;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 sp = vec2(seed * 13.7, seed * 5.3);
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (kind == 0) {
		float core = exp(-r * r * 10.0);
		col = vec3(1.0, 0.8, 0.5) * core * 2.2 * (1.0 - age) * (1.0 - age);
		a = 0.0;
	} else if (kind == 1) {
		// Billows that churn outward as it grows, eaten away from the edge as it cools.
		float n = fbm(p * 2.6 + sp + vec2(0.0, -age * 1.6) + p * age * 0.8);
		float n2 = fbm(p * 5.5 - sp + vec2(age * 0.7, 0.0));
		float body = 1.0 - smoothstep(0.2, 1.0, r + (n - 0.5) * 1.1 + (n2 - 0.5) * 0.35);
		float d = clamp(body * (0.6 + n * 0.8) - age * 0.8, 0.0, 1.0);
		d = smoothstep(0.0, 0.4, d);
		// White only in the heart of a fresh lump; orange through most of it, dark red as it goes.
		float heat = clamp(d * (0.95 - age * 1.05) + (1.0 - r) * 0.2 * (1.0 - age) + (n2 - 0.5) * 0.25, 0.0, 1.0);
		col = heat_ramp(heat) * d * (1.15 - age * 0.55);
		// Mostly covering, a little added: lumps over each other stay fire-coloured instead of summing to white.
		a = d * mix(0.55, 0.85, smoothstep(0.3, 0.9, age));
		col = mix(col, vec3(0.05, 0.035, 0.03) * a, smoothstep(0.55, 1.0, age) * 0.65);
	} else if (kind == 2) {
		float n = fbm(p * 1.8 + sp + vec2(age * 0.4, -age * 0.9));
		float body = 1.0 - smoothstep(0.2, 1.0, r + (n - 0.5) * 0.8);
		float d = smoothstep(0.05, 0.6, body * (0.55 + n * 0.8));
		a = d * opacity * (1.0 - smoothstep(0.45, 1.0, age)) * smoothstep(0.0, 0.08, age);
		vec3 grey = mix(vec3(0.10, 0.095, 0.09), vec3(0.26, 0.25, 0.24), n);
		vec3 lit = vec3(0.9, 0.38, 0.1) * glow * (1.0 - r) * 0.8;
		col = (grey + lit) * a;
	} else if (kind == 3) {
		float band = 1.0 - smoothstep(0.0, 0.22, abs(r - 0.78));
		float n = fbm(p * 3.0 + sp);
		a = band * (0.35 + n * 0.65) * opacity * (1.0 - age) * step(r, 1.0);
		col = vec3(0.32, 0.28, 0.23) * a;
	} else {
		float n = fbm(p * 2.6 + sp);
		float blot = 1.0 - smoothstep(0.35, 1.0, r + (n - 0.5) * 0.7);
		a = blot * (0.55 + 0.35 * n) * opacity * (1.0 - age);
		col = vec3(0.025, 0.02, 0.018) * a;
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
