extends RefCounted
# Molten rock: how it looks, where it is, and what it costs to stand in it.

const DeadhallLevel = preload("res://deadhall_level.gd")

const DAMAGE := 12
const TICK := 0.4
const FIRST_DELAY := 0.08  # short, so even a quick dash through singes you
const FOUNDRY_LINES := 32.0  # the channels run at plus and minus this
const FOUNDRY_HALF_WIDTH := 1.6
const FOUNDRY_HALF_LENGTH := 48.0

const CODE := """
shader_type spatial;
render_mode unshaded;

varying vec3 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.3 + noise(p * 4.3 + 19.0) * 0.15;
}

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	// Chunky pixels, to sit with the rest of the textures.
	vec2 p = floor(at.xz * 14.0) / 14.0;
	float t = TIME * 0.22;
	vec2 warp = vec2(fbm(p * 0.45 + vec2(t, 0.0)), fbm(p * 0.45 + vec2(5.2, -t))) - 0.5;
	float flow = fbm(p * 0.9 + warp * 2.6 + vec2(0.0, t * 0.6));
	// Cracks glow where the noise crosses its middle; plates of crust sit between.
	float crack = 1.0 - smoothstep(0.0, 0.11, abs(flow - 0.5));
	float pool = smoothstep(0.56, 0.74, fbm(p * 0.28 - vec2(t * 0.7, t * 0.3)));
	float heat = clamp(crack + pool * 0.8, 0.0, 1.0);
	heat *= 0.85 + 0.15 * sin(TIME * 2.3 + flow * 18.0);
	vec3 crust = mix(vec3(0.035, 0.012, 0.01), vec3(0.14, 0.035, 0.018), fbm(p * 3.0));
	vec3 color = mix(crust, vec3(0.62, 0.045, 0.0), smoothstep(0.05, 0.4, heat));
	color = mix(color, vec3(1.0, 0.34, 0.0), smoothstep(0.4, 0.75, heat));
	color = mix(color, vec3(1.0, 0.82, 0.3), smoothstep(0.82, 1.0, heat));
	ALBEDO = color;
}
"""

static func contains(arena: int, pos: Vector3) -> bool:
	if arena == 4:
		return DeadhallLevel.in_lava(pos)
	if arena != 1 or pos.y > 0.35:
		return false
	var across_x := absf(absf(pos.x) - FOUNDRY_LINES) < FOUNDRY_HALF_WIDTH and absf(pos.z) < FOUNDRY_HALF_LENGTH
	var across_z := absf(absf(pos.z) - FOUNDRY_LINES) < FOUNDRY_HALF_WIDTH and absf(pos.x) < FOUNDRY_HALF_LENGTH
	return across_x or across_z

static var molten_material: ShaderMaterial

# One for the whole game, so its shader is only ever built once.
static func material() -> ShaderMaterial:
	if not molten_material:
		var shader := Shader.new()
		shader.code = CODE
		molten_material = ShaderMaterial.new()
		molten_material.shader = shader
	return molten_material

# Swaps the flat lava texture in a freshly built arena for the moving kind.
static func dress(root: Node3D, arena: int, flat: Material) -> void:
	if arena != 1 and arena != 4:
		return
	var molten := material()
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override == flat:
			mesh.material_override = molten
	if arena == 1:
		for side in [-FOUNDRY_LINES, FOUNDRY_LINES]:
			_embers(root, Vector3(side, 0.1, 0), Vector3(1.4, 0.05, 47), 110)
			_embers(root, Vector3(0, 0.1, side), Vector3(47, 0.05, 1.4), 110)
	else:
		var rect: Rect2 = DeadhallLevel.LAVA_RECT
		var middle := rect.get_center()
		_embers(root, Vector3(middle.x, DeadhallLevel.LAVA_SURFACE_Y + 0.1, middle.y), Vector3(rect.size.x * 0.5, 0.05, rect.size.y * 0.5), 60)

static func _embers(root: Node3D, at: Vector3, extents: Vector3, amount: int) -> void:
	var spark := QuadMesh.new()
	spark.size = Vector2(0.07, 0.07)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	glow.albedo_color = Color(1.0, 0.5, 0.08)
	spark.material = glow
	var embers := CPUParticles3D.new()
	embers.mesh = spark
	embers.position = at
	embers.amount = amount
	embers.lifetime = 2.2
	embers.preprocess = 2.2
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = extents
	embers.direction = Vector3.UP
	embers.spread = 18.0
	embers.initial_velocity_min = 0.3
	embers.initial_velocity_max = 1.2
	embers.gravity = Vector3(0, 0.25, 0)
	embers.scale_amount_min = 0.4
	embers.scale_amount_max = 1.2
	root.add_child(embers)
