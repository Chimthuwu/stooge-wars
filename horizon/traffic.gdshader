shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never;
// Traffic on a far road: headlights one way, tail lights the other, as dots that run along the ribbon.
// UV.x is metres along the road, UV.y 0..1 across it. Dots never shrink below a pixel.
uniform vec3 head = vec3(1.0, 0.92, 0.78);
uniform vec3 tail = vec3(1.0, 0.12, 0.08);
uniform float speed = 26.0;
uniform float spacing = 38.0;
uniform float night = 1.0;
uniform vec3 haze = vec3(0.5);
uniform float haze_near = 300.0;
uniform float haze_scale = 2000.0;
varying vec3 world;
float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float lane(float u, float v, float centre, float dir, float shift) {
	float s = (u - dir * TIME * speed + shift) / spacing;
	float slot = floor(s);
	float keep = step(0.35, hash11(slot * 1.7 + shift));
	float du = fract(s) * spacing - spacing * 0.5;
	float pix = max(fwidth(u), 0.0001);
	float r = max(1.4, pix * 1.2);
	float across = abs(v - centre) / max(fwidth(v), 0.0001);
	return keep * smoothstep(r, 0.0, abs(du)) * smoothstep(1.6, 0.0, across * 0.5);
}
void fragment() {
	float u = UV.x;
	float v = UV.y;
	float a = lane(u, v, 0.3, 1.0, 0.0) + lane(u, v, 0.4, 1.0, 13.0) * 0.8;
	float b = lane(u, v, 0.6, -1.0, 7.0) + lane(u, v, 0.7, -1.0, 21.0) * 0.8;
	float dist = length(world - CAMERA_POSITION_WORLD);
	float f = 1.0 - exp(-max(dist - haze_near, 0.0) / haze_scale);
	float vis = mix(0.25, 1.0, smoothstep(0.1, 0.6, night)) * (1.0 - f * 0.6);
	ALBEDO = (head * a + tail * b) * vis * 1.6;
}
