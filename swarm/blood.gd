extends RefCounted
# Blood on a wounded body: a wet splotched coat laid over its own materials, heavier the worse it is hurt.
# Three levels, shared by everyone; a body is only ever given more.

const COVER := [0.0, 0.38, 0.47, 0.56]

static var _coats := {}

static func wet(model: Node3D, level: int) -> void:
	if level <= int(model.get_meta("blood", 0)):
		return
	model.set_meta("blood", level)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _coat(level, mesh.skin != null)

# A skinned body moves under the noise, so it is painted by its unwrapping; everything else by its shape.
static func _coat(level: int, skinned: bool) -> ShaderMaterial:
	var key := "%d%s" % [level, skinned]
	if not _coats.has(key):
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform float cover;
uniform bool by_uv;
varying vec3 spot;
void vertex() {
	spot = by_uv ? vec3(UV * 11.0, 0.0) : VERTEX * 5.5;
	VERTEX += NORMAL * 0.004;
}
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	// Stretched downwards, so it runs rather than dots.
	float n = noise(spot * vec3(1.0, 0.55, 1.0)) * 0.68 + noise(spot * 2.9) * 0.32;
	float a = smoothstep(1.0 - cover, 1.0 - cover + 0.07, n);
	if (a < 0.03) discard;
	ALBEDO = mix(vec3(0.30, 0.0, 0.008), vec3(0.07, 0.0, 0.002), smoothstep(1.0 - cover + 0.08, 1.0, n));
	ROUGHNESS = 0.16;
	ALPHA = a * 0.96;
}
"""
		var coat := ShaderMaterial.new()
		coat.shader = shader
		coat.set_shader_parameter("cover", COVER[level])
		coat.set_shader_parameter("by_uv", skinned)
		_coats[key] = coat
	return _coats[key]
