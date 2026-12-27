shader_type spatial;
render_mode unshaded, shadows_disabled;

// The unit cylinder runs from the muzzle (-Y) to the anchor (+Y).
// Measure from the hook so the bright bands reel in as the line shortens.
varying float metres;

void vertex() {
	metres = (0.5 - VERTEX.y) * length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	float band = fract(metres / 4.0 - TIME * 2.5);
	float pulse = 1.0 - smoothstep(0.03, 0.2, abs(band - 0.5));
	float facing = max(0.0, dot(NORMAL, VIEW));
	vec3 jacket = mix(vec3(0.01, 0.24, 0.34), vec3(0.08, 0.87, 1.0), facing);
	ALBEDO = mix(jacket, vec3(0.85, 1.0, 1.0), pulse);
	EMISSION = vec3(0.1, 0.55, 0.7) * (0.25 + pulse);
}
