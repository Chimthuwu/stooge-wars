extends RefCounted
# The edge every portal in the game has: the gun's (portals.gd) and the open world's (dream/gates.gd). A clean
# hard line, white in the middle, with colours running round it, a second thinner line inside chasing the other
# way, and a halo thrown on the air. `d` is metres outside the opening, `turn` 0..1 round it.

# Three colours to a set: they run into each other round the rim. The two ends of a pair wear two sets.
const SETS := [
	[Color(0.00, 0.85, 1.00), Color(0.35, 0.20, 1.00), Color(0.10, 1.00, 0.70)],     # ice: cyan, violet, mint
	[Color(1.00, 0.45, 0.05), Color(1.00, 0.05, 0.45), Color(1.00, 0.85, 0.20)],     # fire: orange, rose, gold
	[Color(0.75, 0.10, 1.00), Color(0.10, 0.45, 1.00), Color(1.00, 0.30, 0.85)],     # ultraviolet
	[Color(0.45, 1.00, 0.10), Color(0.00, 0.75, 0.55), Color(0.95, 1.00, 0.25)],     # acid
	[Color(1.00, 0.10, 0.12), Color(0.75, 0.00, 0.55), Color(1.00, 0.50, 0.15)],     # blood
	[Color(0.30, 0.65, 1.00), Color(0.95, 0.97, 1.00), Color(0.10, 0.25, 1.00)],     # lightning
]

const CODE := """
uniform vec3 hue_a : source_color = vec3(0.0, 0.85, 1.0);
uniform vec3 hue_b : source_color = vec3(0.35, 0.2, 1.0);
uniform vec3 hue_c : source_color = vec3(0.1, 1.0, 0.7);
vec3 rim_hue(float turn) {
	float u = fract(turn) * 3.0;
	vec3 c = u < 1.0 ? mix(hue_a, hue_b, smoothstep(0.0, 1.0, u)) : (u < 2.0 ? mix(hue_b, hue_c, smoothstep(0.0, 1.0, u - 1.0)) : mix(hue_c, hue_a, smoothstep(0.0, 1.0, u - 2.0)));
	return c;
}
// What lies over the view near the edge. rgb to add, a how much of the view it hides.
vec4 rim_light(float d, float turn, float t) {
	float f = fwidth(d) + 0.002;
	vec3 hue = rim_hue(turn + t * 0.10);
	vec3 other = rim_hue(turn * 2.0 - t * 0.16 + 0.4);
	float band = 1.0 - smoothstep(0.050, 0.050 + f, abs(d));
	float core = 1.0 - smoothstep(0.014, 0.014 + f, abs(d));
	// Bright runners going round in the line.
	float run = pow(0.5 + 0.5 * sin(6.28318 * (turn * 3.0 - t * 0.55)), 10.0);
	float thin = (1.0 - smoothstep(0.010, 0.010 + f, abs(d + 0.17))) * smoothstep(0.30, 0.34, fract(turn * 18.0 + t * 0.25));
	float sheen = exp(-max(0.0, -d) * 7.0) * step(d, 0.0);
	vec3 c = hue * band * 1.25 + vec3(1.0) * core * (0.75 + 0.6 * run) + hue * band * run * 1.2;
	c += other * thin * 0.95 + hue * sheen * 0.38;
	return vec4(c, clamp(band + thin * 0.7 + sheen * 0.35, 0.0, 1.0));
}
"""
# The light it throws outside itself, on a second sheet in front.
const HALO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
"""

static func dress(material: ShaderMaterial, set_: int) -> void:
	var hues: Array = SETS[posmod(set_, SETS.size())]
	for i in 3: material.set_shader_parameter(["hue_a", "hue_b", "hue_c"][i], hues[i])
