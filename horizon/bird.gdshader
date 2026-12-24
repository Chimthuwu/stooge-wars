shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// A far bird: a flat V whose wings beat. The mesh's wing vertices carry their side in UV.x.
uniform vec3 colour = vec3(0.08, 0.08, 0.09);
uniform vec3 haze = vec3(0.6);
uniform float beat = 7.0;
uniform float haze_scale = 1500.0;
varying vec3 world;
void vertex() {
	float wing = abs(UV.x);
	float phase = INSTANCE_CUSTOM.x * 6.28 + TIME * beat * (0.8 + 0.4 * INSTANCE_CUSTOM.y);
	VERTEX.y += sin(phase) * wing * 0.6;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float dist = length(world - CAMERA_POSITION_WORLD);
	ALBEDO = mix(colour, haze, 1.0 - exp(-dist / haze_scale));
}
