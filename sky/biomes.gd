extends RefCounted
# Biomes: regions of the sky that change how things look and one rule of movement.
# Both worlds have all of them. Which region is which comes from its coordinates, so
# everyone in a room agrees.

const PLAIN := 0
const JUNGLE := 1
const RAVE := 2
const GLITCH := 3
const Journey = preload("res://sky/journey.gd")
const RAIN := 4

# jump and gravity are multipliers on the sky's usual values.
# The rest is the whole world's look while you are in it; a missing key keeps the world's own.
# sky: the sky shader's base colours. trip: the two colours of its moving shapes.
# sun/sun_energy: the key light. tint: multiplies every platform material.
# grade: [saturation, contrast, brightness]. energy: how strong the ambient breathes.
const DATA := [
	{"name": "", "rule": "", "jump": 1.0, "gravity": 1.0, "fog": null, "ambient": null,
		"grade": [1.0, 1.02, 1.04]},
	{"name": "JUNGLE", "rule": "heavy air: weaker jumps", "jump": 0.82, "gravity": 1.0,
		"fog": Color(0.07, 0.11, 0.055), "ambient": Color(0.46, 0.55, 0.36),
		"sky": {"zenith": Color(0.02, 0.045, 0.025), "band": Color(0.14, 0.2, 0.07), "cloud": Color(0.07, 0.11, 0.06),
			"haze": Color(0.07, 0.11, 0.055), "ribbon": Color(0.2, 0.34, 0.06)},
		"trip": [Color(0.18, 0.34, 0.04), Color(0.22, 0.2, 0.05)],
		"sun": Color(0.82, 0.88, 0.58), "sun_energy": 1.1, "tint": Color(0.82, 1.04, 0.74),
		"energy": 1.4, "grade": [1.0, 1.08, 1.02]},
	{"name": "RAVE", "rule": "floaty: low gravity", "jump": 0.9, "gravity": 0.6,
		"fog": Color(0.1, 0.045, 0.1), "ambient": Color(0.55, 0.38, 0.54),
		"sky": {"zenith": Color(0.032, 0.012, 0.045), "band": Color(0.3, 0.05, 0.22), "cloud": Color(0.11, 0.035, 0.11),
			"haze": Color(0.1, 0.045, 0.1), "ribbon": Color(0.5, 0.08, 0.38)},
		"trip": [Color(0.46, 0.04, 0.32), Color(0.2, 0.04, 0.24)],
		"sun": Color(0.92, 0.55, 0.84), "sun_energy": 1.05, "tint": Color(1.02, 0.82, 1.04),
		"energy": 1.4, "grade": [1.04, 1.08, 1.02]},
	{"name": "GLITCH", "rule": "your jumps misfire", "jump": 1.0, "gravity": 1.0,
		"fog": Color(0.13, 0.16, 0.155), "ambient": Color(0.5, 0.58, 0.56),
		"sky": {"zenith": Color(0.03, 0.045, 0.045), "band": Color(0.26, 0.34, 0.32), "cloud": Color(0.13, 0.16, 0.155),
			"haze": Color(0.12, 0.15, 0.145), "ribbon": Color(0.4, 0.66, 0.6)},
		"trip": [Color(0.28, 0.46, 0.42), Color(0.45, 0.48, 0.45)],
		"sun": Color(0.82, 0.94, 0.9), "sun_energy": 1.05, "tint": Color(0.9, 1.0, 0.98),
		"energy": 1.4, "grade": [0.86, 1.1, 1.02]},
	{"name": "RAIN", "jump": 1.0, "gravity": 1.0, "fog": Color(0.17, 0.21, 0.24),
		"ambient": Color(0.39, 0.45, 0.51), "sun_energy": 0.6, "grade": [0.72, 1.08, 0.98],
		"sky": {"zenith": Color(0.06, 0.08, 0.1), "band": Color(0.21, 0.25, 0.28),
			"cloud": Color(0.12, 0.15, 0.18), "haze": Color(0.21, 0.24, 0.27), "ribbon": Color(0.15, 0.19, 0.22)}},
]

static var materials: Dictionary = {}
static var ground_mesh: PlaneMesh
# One subdivided plane is instanced across all nearby decks. A shader changes its shape,
# seams and palette by biome, so the transformation adds one batched draw instead of one node
# per platform. The original static deck collision remains intact below it.
const SKIN_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform int biome = 0;
uniform vec3 tint = vec3(1.0);
varying vec2 ground_uv;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	ground_uv = UV;
	if (biome == 1) {
		float leaf = max(0.0, 1.0 - abs(UV.x * 2.0 - 1.0));
		VERTEX.y = 0.025 + leaf * 0.035;
	} else if (biome == 2) {
		float panel = step(0.5, fract(UV.x * 2.0)) + step(0.5, fract(UV.y * 2.0));
		VERTEX.y = 0.03 + mod(panel, 2.0) * 0.025;
	} else if (biome == 3) {
		vec2 tile = floor(UV * 5.0);
		VERTEX.y = 0.02 + hash(tile) * 0.06;
	}
}
void fragment() {
	// Grounded surfaces: soil and moss, wet slate, split concrete. Grit does the work.
	vec2 g = ground_uv * 24.0;
	float grit = mix(hash(floor(g)), hash(floor(g * 4.0)), 0.5);
	float blot = hash(floor(ground_uv * 5.0));
	vec3 paint = vec3(0.0);
	vec3 lit = vec3(0.0);
	if (biome == 1) {
		if (distance(ground_uv, vec2(0.5)) > 0.46 + 0.04 * grit) discard;
		paint = mix(vec3(0.11, 0.075, 0.045), vec3(0.12, 0.18, 0.055), step(0.45, blot + grit * 0.4));
	} else if (biome == 2) {
		vec2 panel = fract(ground_uv * 2.0);
		float seam = min(min(panel.x, 1.0 - panel.x), min(panel.y, 1.0 - panel.y));
		if (seam < 0.02) discard;
		paint = vec3(0.09, 0.075, 0.095);
		if (seam < 0.035) lit = vec3(0.2, 0.025, 0.14);
	} else if (biome == 3) {
		vec2 cell = fract(ground_uv * 5.0);
		if (min(cell.x, cell.y) < 0.04) discard;
		paint = mix(vec3(0.2, 0.2, 0.19), vec3(0.32, 0.33, 0.31), step(0.7, blot));
	} else {
		discard;
	}
	ALBEDO = paint * tint * (0.6 + 0.8 * grit);
	EMISSION = lit * tint;
	ROUGHNESS = 0.78;
}
"""

static func skin_mesh() -> PlaneMesh:
	if ground_mesh:
		return ground_mesh
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	mesh.subdivide_width = 8
	mesh.subdivide_depth = 8
	ground_mesh = mesh
	return ground_mesh

static var ground_shader: Shader

static func skin_material() -> ShaderMaterial:
	# Kept: a new shader for each world is built again by the browser.
	if not ground_shader:
		ground_shader = Shader.new()
		ground_shader.code = SKIN_SHADER
	var material := ShaderMaterial.new()
	material.shader = ground_shader
	return material

static func at(pos: Vector3, home: Vector3) -> int:
	# The moon and the way up to it keep their own rules.
	if pos.distance_to(home) < 55.0 or pos.y > 860.0:
		return PLAIN
	return posmod(hash(Vector3i(pos.round())), DATA.size())

static func glow(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		materials[color] = material
	return materials[color]

# Props on one platform. `half` is how far its top reaches from the middle. Few, solid
# looking things; colour only where it is the biome's one signature.
static func dress(world, deck: Node3D, biome: int, top: float, half: Vector2, rng: RandomNumberGenerator) -> void:
	var spot := func(inset: float) -> Vector3:
		return Vector3(rng.randf_range(-half.x, half.x) * inset, top, rng.randf_range(-half.y, half.y) * inset)
	match biome:
		JUNGLE:
			var bark := _matte(Journey.BARK)
			var leaf := _matte(Journey.MOSS)
			var dead := _matte(Journey.MOSS.lerp(Journey.RUST, 0.45) * 0.8)
			# Trees, tall enough to read from another platform.
			# A platform grows as many as it has room for: a grove on a big one.
			var trees := clampi(roundi(half.x * half.y / 14.0), 1, 6)
			for i in trees:
				var tall := rng.randf_range(7.0, 16.0)
				var thick := clampf(tall * 0.075, 0.6, 1.2)
				var foot: Vector3 = spot.call(0.75)
				world.block(deck, foot + Vector3(0, tall * 0.5, 0), Vector3(thick, tall, thick), bark, -1, rng.randf() * TAU, true)
				# Two boughs, then a crown of layered leaves.
				for b in 2:
					var bough: MeshInstance3D = world.decoration(deck, foot + Vector3(0, tall * (0.55 + 0.15 * b), 0) + Vector3(cos(b * PI + i), 0.5, sin(b * PI + i)) * thick * 1.6,
						world.box_mesh(Vector3(0.28, tall * 0.28, 0.28)), bark, rng.randf() * TAU)
					bough.rotation.z = 0.8 * (1.0 if b == 0 else -1.0)
				var spread := clampf(tall * 0.32, 2.5, 5.0)
				for k in 6:
					var crown: MeshInstance3D = world.decoration(deck, foot + Vector3(rng.randf_range(-spread, spread) * 0.5, tall + rng.randf_range(-1.2, 1.2) + k * 0.25, rng.randf_range(-spread, spread) * 0.5),
						world.box_mesh(Vector3(spread * 1.1, 0.7, spread * 0.8)), leaf if k % 2 else dead, rng.randf() * TAU)
					crown.rotation.z = rng.randf_range(-0.3, 0.3)
			for i in rng.randi_range(2, 4):
				var tall: float = [0.8, 1.4, 2.2][rng.randi_range(0, 2)]
				var frond: MeshInstance3D = world.decoration(deck, spot.call(0.95) + Vector3(0, tall * 0.5, 0), world.box_mesh(Vector3(0.08, tall, 0.35)), leaf, rng.randf() * TAU)
				frond.rotation.z = rng.randf_range(-0.5, 0.5)
			# Vines trailing off the edge.
			for i in 2:
				var long: float = [3.0, 5.0, 8.0][rng.randi_range(0, 2)]
				world.decoration(deck, Vector3(half.x * [-1.0, 1.0][i], top - long * 0.5, rng.randf_range(-half.y, half.y)), world.box_mesh(Vector3(0.1, long, 0.1)), dead)
			# Something wrapped up and hung out on a thread.
			if rng.randf() < 0.2:
				var sac: Vector3 = spot.call(1.2) + Vector3(0, rng.randf_range(3.0, 6.0), 0)
				world.decoration(deck, sac + Vector3(0, 2.0, 0), world.box_mesh(Vector3(0.05, 4.0, 0.05)), bark)
				world.decoration(deck, sac, world.box_mesh(Vector3(0.6, 1.4, 0.5)), _matte(Journey.BONE * 0.6), 0.6)
static func _matte(color: Color) -> StandardMaterial3D:
	var key := ["matte", color]
	if not materials.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.roughness = 1.0
		materials[key] = made
	return materials[key]
