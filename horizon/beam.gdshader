shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never;
// A searchlight's beam in hazy air: brightest at the lamp, fading along its length and at its edges.
uniform vec3 colour = vec3(0.9, 0.92, 1.0);
uniform float power = 0.35;
uniform float night = 1.0;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	// The cone mesh stands on its own Y, the lamp at -0.5 and the far end at +0.5.
	float along = clamp(local.y + 0.5, 0.0, 1.0);
	float edge = pow(clamp(dot(normalize(NORMAL), normalize(-VERTEX)), 0.0, 1.0), 1.5);
	float a = (1.0 - along) * (1.0 - along) * edge * power * smoothstep(0.2, 0.8, night);
	ALBEDO = colour * a;
}
