shader_type spatial;
render_mode cull_disabled;
// A spray of leaves on a card (tools/leaf_art.py), lit as part of the whole crown it grows from
// (vault/leaves.gd gives it that normal). `dead` strips and browns it for the fallen city.
uniform sampler2D spray : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float dead = 0.0;
varying vec3 at;
varying vec3 whole;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = 1.0 - UV.y;
	VERTEX += vec3(sin(TIME * 1.3 + at.x * 0.7 + at.y), 0.4 * sin(TIME * 1.9 + at.z), cos(TIME * 1.1 + at.z * 0.7)) * 0.02 * loose;
	whole = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(spray, UV);
	// Far away the picture blurs, and would thin the tree out.
	if (t.a < mix(0.5, 0.2, smoothstep(12.0, 70.0, length(VERTEX)))) discard;
	if (dead > 0.0 && fract(sin(dot(floor(at * 1.7), vec3(12.9, 78.2, 37.7))) * 4375.5) < dead * 0.85) discard;
	float drift = 0.5 + 0.5 * sin(at.x * 0.9 + sin(at.z * 1.1) + at.y * 0.6);
	// The kits' colours were chosen for painted lumps. Real leaves are greyer, and greens lean to yellow.
	vec3 own = mix(vec3(dot(COLOR.rgb, vec3(0.3, 0.55, 0.15))), COLOR.rgb, 0.60) * mix(vec3(1.05, 1.0, 1.0), vec3(1.06, 1.0, 0.80), smoothstep(0.0, 0.06, COLOR.g - COLOR.b));
	vec3 c = own * t.rgb * 1.25 * mix(vec3(1.0), vec3(1.14, 1.0, 0.76), drift * 0.5);
	c = mix(c, vec3(0.20, 0.13, 0.075) * (0.5 + dot(t.rgb, vec3(0.4))), dead);
	ALBEDO = c;
	NORMAL = whole;
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
	BACKLIGHT = c * 0.25;
}
