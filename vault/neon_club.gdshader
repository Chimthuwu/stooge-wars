shader_type spatial;
render_mode unshaded, shadows_disabled;
// Club Undertow's dance floor (wall = 0) and the screen behind its stage (wall = 1). Everything comes
// from the beat number, so every machine in a room sees the same light.
uniform int wall;
uniform vec2 span;
uniform float beat;

float pick(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 hue(float h) {
	vec3 pink = vec3(1.0, 0.22, 0.6);
	vec3 cyan = vec3(0.2, 0.85, 1.0);
	vec3 violet = vec3(0.5, 0.3, 1.0);
	h = fract(h) * 3.0;
	return h < 1.0 ? mix(pink, violet, h) : h < 2.0 ? mix(violet, cyan, h - 1.0) : mix(cyan, pink, h - 2.0);
}

void fragment() {
	float pulse = pow(1.0 - fract(beat), 2.0);
	vec3 light;
	if (wall == 0) {
		vec2 at = UV * span / 1.16;
		vec2 cell = floor(at);
		vec2 in_cell = abs(fract(at) - 0.5);
		vec2 mid = cell - span / 1.16 * 0.5;
		float step_now = floor(beat);
		float mode = mod(floor(beat / 16.0), 3.0);
		float on;
		if (mode < 1.0) {
			on = step(0.62, pick(cell + step_now * 3.7));                         // scattered tiles
		} else if (mode < 2.0) {
			on = smoothstep(1.6, 0.0, abs(length(mid) - fract(beat * 0.5) * 16.0)); // rings going out
		} else {
			on = mod(cell.x + cell.y + step_now, 2.0);                            // chequers that swap
		}
		light = hue(pick(cell) * 0.35 + beat * 0.03) * (0.10 + on * (0.35 + 0.65 * pulse));
		light *= smoothstep(0.5, 0.45, max(in_cell.x, in_cell.y));
	} else {
		vec2 at = UV * vec2(36.0, 16.0);
		float column = floor(at.x);
		float from_middle = abs(column - 17.5) / 18.0;
		float high = (0.25 + 0.75 * pick(vec2(column, floor(beat * 2.0)))) * (0.45 + 0.55 * pulse) * (1.1 - from_middle * 0.6);
		float row = 1.0 - (floor(at.y) + 0.5) / 16.0;
		float on = step(row, high);
		vec2 dot_at = abs(fract(at) - 0.5);
		light = hue(row * 0.6 + beat * 0.02) * (0.05 + on * 0.95) * step(max(dot_at.x, dot_at.y), 0.38);
	}
	ALBEDO = light;
}
