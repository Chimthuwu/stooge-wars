shader_type spatial;
// Every plain glowing thing in the city in one material: its colour is painted on, how strongly it
// glows is UV2.x and how much of that colour it keeps unlit is UV2.y. The weather turns lamp_level.
render_mode cull_disabled;
uniform float lamp_level = 1.0;
uniform float dead = 0.0;      // how many of them no longer burn, when the city has fallen
varying vec2 how;
varying vec3 at;
void vertex() { how = UV2; at = VERTEX; }
void fragment() {
	ALBEDO = COLOR.rgb * how.y;
	ROUGHNESS = 0.7;
	EMISSION = COLOR.rgb * how.x * mix(0.35, 0.9, clamp(lamp_level / 1.6, 0.0, 1.0));
	if (dead > 0.0) {
		vec3 lot = floor(at / vec3(5.0, 4.0, 5.0));
		float luck = fract(sin(dot(lot, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		EMISSION *= step(dead, luck) * (luck > 0.95 ? step(0.3, fract(sin(floor(TIME * 8.0) * luck * 91.7) * 4375.5)) : 1.0);
		ALBEDO *= 0.5;
	}
}
