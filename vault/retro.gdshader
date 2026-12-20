shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform int flags;
uniform int profile;
uniform float strength;

// Ordered 4x4 pattern locked to the emulated pixels, never to the camera.
float bayer(vec2 pixel) {
	vec2 a = mod(pixel, 2.0);
	vec2 b = mod(floor(pixel * 0.5), 2.0);
	float lo = 2.0 * abs(a.x-a.y) + a.y;
	float hi = 2.0 * abs(b.x-b.y) + b.y;
	return (4.0 * lo + hi + 0.5) / 16.0 - 0.5;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 base = textureLod(screen, uv, 0.0).rgb;
	bool solo = strength > 0.5;
	bool tube = (flags & 16) != 0;
	bool soft = profile == 1 && (flags & 1) != 0;
	float rows = profile == 3 ? 224.0 : 288.0;
	vec2 step_uv = px * max(1.0, 1.0 / (rows * px.y));
	vec2 sample_uv = uv;
	if (solo && (flags & 2) != 0) {
		sample_uv = (floor(uv / step_uv) + 0.5) * step_uv;
	}
	vec3 col = textureLod(screen, sample_uv, 0.0).rgb;
	if (soft && solo) {
		// A broad bilinear reconstruction, low colour precision and warm midtones.
		vec2 dx = vec2(step_uv.x * 0.74, 0.0);
		vec2 dy = vec2(0.0, step_uv.y * 0.74);
		col = 0.28 * col + 0.18 * (textureLod(screen,sample_uv-dx,0.0).rgb +
			textureLod(screen,sample_uv+dx,0.0).rgb + textureLod(screen,sample_uv-dy,0.0).rgb +
			textureLod(screen,sample_uv+dy,0.0).rgb);
		col = pow(max(col, vec3(0.0)), vec3(0.89)) * vec3(1.07,1.01,0.91);
	}
	vec2 dot_px = floor(sample_uv / (((flags & 2) != 0 && solo) ? step_uv : px));
	float levels = profile == 3 ? 12.0 : (soft ? 23.0 : 31.0);
	if ((flags & 4) != 0) col += bayer(dot_px) * 0.95 / levels;
	if ((flags & 8) != 0) col = round(col * levels) / levels;
	if (tube) {
		vec2 p = uv * 2.0 - 1.0;
		float radius = dot(p,p);
		if (solo) {
			vec2 fringe = vec2(px.x * (0.65 + 1.6 * radius),0.0);
			col.r = mix(col.r,textureLod(screen,sample_uv+fringe,0.0).r,0.80);
			col.b = mix(col.b,textureLod(screen,sample_uv-fringe,0.0).b,0.80);
			col *= 1.0 - 0.23 * radius;
		}
		float scan = cos(6.2831853 * uv.y * min(360.0, 0.3333 / px.y));
		vec3 phosphor = cos(vec3(0.0,2.0944,4.1888) + floor(FRAGCOORD.x)*2.0944);
		col *= (1.06 + 0.28 * scan) * (vec3(1.0,1.06,1.04) + 0.11 * phosphor);
	}
	COLOR = vec4(mix(base,clamp(col,vec3(0.0),vec3(1.0)),strength),1.0);
}
