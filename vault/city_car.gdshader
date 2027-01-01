shader_type spatial;
render_mode cull_disabled;
// A parked car: the picture's own bodywork colour is swapped for the paint in COLOR; glass, tyres,
// chrome and lamps keep theirs. COLOR.a 0 leaves the picture alone (taxis, vans with a livery).
uniform sampler2D skin : source_color, filter_nearest_mipmap;
uniform vec3 body : source_color;
varying vec4 paint;

uniform float seam_lift = 0.0;           // metres this stands proud of what lies in the same plane (seams.gd)
void vertex() {
 paint = COLOR;
	VERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));
}

void fragment() {
	vec3 t = texture(skin, UV).rgb;
	vec3 c = t - vec3(dot(t, vec3(0.3333)));
	vec3 b = body - vec3(dot(body, vec3(0.3333)));
	float same = dot(c, b) / max(length(c) * length(b), 0.0001);
	float is_body = smoothstep(0.80, 0.93, same) * smoothstep(0.10, 0.28, length(c) / max(dot(t, vec3(0.3333)), 0.002)) * paint.a;
	float shade = dot(t, vec3(0.3333)) / max(dot(body, vec3(0.3333)), 0.01);
	ALBEDO = mix(t, paint.rgb * clamp(shade, 0.0, 1.7), is_body);
	ROUGHNESS = mix(0.55, 0.30, is_body);
	METALLIC = 0.18 * is_body;
	SPECULAR = 0.5;
}
