extends RefCounted
# One shader for everything that glows and moves in a biome: bands of two colours crawl
# over it and it sways from its foot. Materials are kept for the life of the game.

const CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 one;
uniform vec3 two;
uniform float sway = 0.0;
uniform float jitter = 0.0;
varying vec3 at;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float phase = root.x * 0.7 + root.z * 0.9;
	VERTEX.x += sin(TIME * 1.7 + phase + VERTEX.y) * sway * (VERTEX.y + 1.0);
	VERTEX.z += cos(TIME * 1.3 + phase) * sway * (VERTEX.y + 1.0) * 0.6;
	VERTEX.x += step(0.82, fract(sin(floor(TIME * 9.0) + phase) * 43.7)) * jitter;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float wave = sin(at.y * 3.0 + at.x * 1.3 + at.z * 1.7 - TIME * 3.0);
	ALBEDO = mix(one, two, smoothstep(-0.6, 0.6, wave)) * (0.75 + 0.35 * sin(TIME * 2.0 + at.x + at.z));
}
"""

static var shader: Shader
static var made: Dictionary = {}

static func material(one: Color, two: Color, sway: float = 0.0, jitter: float = 0.0) -> ShaderMaterial:
	var key := [one, two, sway, jitter]
	if not made.has(key):
		if not shader:
			shader = Shader.new()
			shader.code = CODE
		var fresh := ShaderMaterial.new()
		fresh.shader = shader
		fresh.set_shader_parameter("one", Vector3(one.r, one.g, one.b))
		fresh.set_shader_parameter("two", Vector3(two.r, two.g, two.b))
		fresh.set_shader_parameter("sway", sway)
		fresh.set_shader_parameter("jitter", jitter)
		made[key] = fresh
	return made[key]
