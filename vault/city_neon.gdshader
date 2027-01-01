shader_type spatial;
render_mode cull_back;
// Tubes, lamps and signs of every colour in one batch: COLOR.rgb is the colour, COLOR.a how strong.
// `level` follows the dark (set by the map's live script). `flicker` parts stutter: UV2.x is a seed.
uniform float level = 1.0;
uniform float dead = 0.0;       // as in metro/glow.gdshader
varying vec3 stood;
varying flat float seed;
uniform float seam_lift = 0.0;           // metres this stands proud of what lies in the same plane (seams.gd)
void vertex() {
 seed = UV2.x; stood = VERTEX;
	VERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));
}
void fragment() {
	float beat = 1.0;
	if (seed > 0.5) beat = step(0.12, fract(sin(floor(TIME * 9.0 + seed * 13.0) * 12.9898) * 43758.5453));
	ALBEDO = COLOR.rgb * 0.32;
	EMISSION = COLOR.rgb * COLOR.a * 3.2 * level * beat;
	if (dead > 0.0) EMISSION *= step(dead, fract(sin(dot(floor(stood / vec3(5.0, 4.0, 5.0)), vec3(12.9898, 78.233, 37.719))) * 43758.5453));
	ROUGHNESS = 0.5;
}
