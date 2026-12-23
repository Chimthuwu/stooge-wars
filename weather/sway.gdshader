shader_type spatial;
render_mode cull_disabled;
uniform vec3 albedo : source_color;
uniform float clock;
uniform float wind;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float high = max(w.y - 2.5, 0.0);
	float push = min(high * 0.06, 0.45) * wind * wind;
	float beat = sin(clock * (1.6 + wind) + w.x * 0.21 + w.z * 0.17) + 0.35 * sin(clock * 5.1 + w.x * 1.3 + w.z * 0.9);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(beat * push + push * 0.7, -abs(beat) * push * 0.25, beat * push * 0.4, 0.0)).xyz;
}
void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = 0.85;
}
