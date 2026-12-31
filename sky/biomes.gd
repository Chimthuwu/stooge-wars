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
const SNOW := 5
const PSYCH := 6
const ARCADE := 7
const HORROR := 8

# jump and gravity are multipliers on the sky's usual values.
# The rest is the whole world's look while you are in it; a missing key keeps the world's own.
# sky: the sky shader's base colours. trip: the two colours of its moving shapes.
# sun/sun_energy: the key light. tint: multiplies every platform material.
# grade: [saturation, contrast, brightness]. energy: how strong the ambient breathes.
const DATA := [
	{"name": "", "rule": "", "jump": 1.0, "gravity": 1.0, "fog": null, "ambient": null,
		"grade": [1.0, 1.02, 1.04]},
	{"name": "JUNGLE", "rule": "heavy air: weaker jumps", "jump": 0.82, "gravity": 1.0,
		# The air of a forest under its own canopy: green, but not a green filter over the buildings.
		# Most of the colour in a jungle city has to come from the leaves themselves.
		"fog": Color(0.185, 0.215, 0.185), "ambient": Color(0.55, 0.60, 0.51),
		"sky": {"zenith": Color(0.05, 0.12, 0.13), "band": Color(0.34, 0.42, 0.24), "cloud": Color(0.22, 0.28, 0.21),
			"haze": Color(0.185, 0.215, 0.185), "ribbon": Color(0.18, 0.30, 0.06)},
		"trip": [Color(0.18, 0.34, 0.04), Color(0.22, 0.2, 0.05)],
		"sun": Color(0.9, 0.92, 0.62), "sun_energy": 1.4, "tint": Color(0.96, 1.03, 0.9),
		"energy": 1.65, "grade": [1.0, 1.08, 1.02]},
	{"name": "RAVE", "rule": "floaty: low gravity", "jump": 0.9, "gravity": 0.6,
		"fog": Color(0.1, 0.045, 0.1), "ambient": Color(0.55, 0.38, 0.54),
		"sky": {"zenith": Color(0.032, 0.012, 0.045), "band": Color(0.3, 0.05, 0.22), "cloud": Color(0.11, 0.035, 0.11),
			"haze": Color(0.1, 0.045, 0.1), "ribbon": Color(0.5, 0.08, 0.38)},
		"trip": [Color(0.46, 0.04, 0.32), Color(0.2, 0.04, 0.24)],
		"sun": Color(0.92, 0.55, 0.84), "sun_energy": 1.05, "tint": Color(1.02, 0.82, 1.04),
		"energy": 1.4, "grade": [1.04, 1.08, 1.02]},
	{"name": "GLITCH", "rule": "your jumps misfire", "jump": 1.0, "gravity": 1.0,
		"fog": Color(0.045, 0.095, 0.115), "ambient": Color(0.46, 0.58, 0.64),
		"sky": {"zenith": Color(0.012, 0.028, 0.045), "band": Color(0.05, 0.27, 0.31), "cloud": Color(0.035, 0.085, 0.11),
			"haze": Color(0.045, 0.095, 0.115), "ribbon": Color(0.10, 0.66, 0.62)},
		"trip": [Color(0.28, 0.46, 0.42), Color(0.45, 0.48, 0.45)],
		"sun": Color(0.82, 0.94, 0.9), "sun_energy": 1.05, "tint": Color(0.9, 1.0, 0.98),
		"energy": 1.4, "grade": [1.05, 1.1, 1.02]},
	{"name": "RAIN", "jump": 1.0, "gravity": 1.0, "fog": Color(0.17, 0.21, 0.24),
		"ambient": Color(0.39, 0.45, 0.51), "sun_energy": 0.6, "grade": [0.72, 1.08, 0.98],
		"sky": {"zenith": Color(0.06, 0.08, 0.1), "band": Color(0.21, 0.25, 0.28),
			"cloud": Color(0.12, 0.15, 0.18), "haze": Color(0.21, 0.24, 0.27), "ribbon": Color(0.15, 0.19, 0.22)}},
	{"name": "SNOW", "rule": "ice: you slide", "jump": 0.95, "gravity": 1.0,
		"fog": Color(0.5, 0.58, 0.66), "ambient": Color(0.6, 0.68, 0.78),
		"sky": {"zenith": Color(0.1, 0.16, 0.26), "band": Color(0.55, 0.65, 0.78), "cloud": Color(0.4, 0.48, 0.58),
			"haze": Color(0.5, 0.58, 0.66), "ribbon": Color(0.5, 0.8, 0.9)},
		"trip": [Color(0.4, 0.7, 0.9), Color(0.7, 0.85, 0.95)],
		"sun": Color(0.85, 0.92, 1.0), "sun_energy": 1.0, "tint": Color(0.95, 1.0, 1.1),
		"energy": 1.5, "grade": [0.8, 1.05, 1.08]},
	# PSYCHOSIS: the city as a bad trip, not a nightclub. Bruised violet and ash with a sick green
	# in the seams and the occasional cold teal; desaturated, contrasty and darker than the plain city,
	# so it reads as the same place with something wrong with it. Movement is left alone.
	{"name": "PSYCHOSIS", "rule": "the air lies", "jump": 1.0, "gravity": 1.0,
		# Lit enough to see the wrongness: the first pass was darker than a night, so the distorted
		# buildings read as black cut-outs. Dimmer and colder than the plain city, not black.
		"fog": Color(0.105, 0.092, 0.145), "ambient": Color(0.47, 0.45, 0.58),
		"sky": {"zenith": Color(0.032, 0.026, 0.058), "band": Color(0.36, 0.32, 0.31), "cloud": Color(0.13, 0.125, 0.155),
			"haze": Color(0.105, 0.09, 0.145), "ribbon": Color(0.22, 0.42, 0.36)},
		"trip": [Color(0.30, 0.10, 0.42), Color(0.14, 0.42, 0.36)],
		"sun": Color(0.66, 0.74, 0.70), "sun_energy": 1.0, "tint": Color(0.94, 0.98, 1.0),
		"energy": 1.35, "grade": [0.92, 1.12, 1.02]},
	{"name": "ARCADE", "rule": "snappy: punchy jumps, fast falls", "jump": 1.12, "gravity": 1.3,
		"fog": Color(0.02, 0.02, 0.1), "ambient": Color(0.4, 0.5, 0.8),
		"sky": {"zenith": Color(0.0, 0.0, 0.06), "band": Color(0.05, 0.3, 0.8), "cloud": Color(0.02, 0.05, 0.2),
			"haze": Color(0.02, 0.03, 0.12), "ribbon": Color(0.1, 1.0, 0.4)},
		"trip": [Color(0.1, 1.0, 0.4), Color(1.0, 0.9, 0.1)],
		"sun": Color(0.7, 0.85, 1.0), "sun_energy": 1.0, "tint": Color(0.95, 1.05, 1.25),
		"energy": 1.45, "grade": [1.2, 1.15, 1.0]},
	# HELLSCAPE: the city as an enormous burnt ruin. Charcoal stone with embers in the cracks, a
	# deep crimson in the sky and a low orange key light; almost all of it unlit, with the heat
	# pushed into a few seams. Movement is left alone.
	{"name": "HELLSCAPE", "rule": "burnt air", "jump": 0.94, "gravity": 1.0,
		# The burnt city has to be visible to be imposing: ash-grey light on the charred stone, with
		# the heat kept in the seams and the sky.
		"fog": Color(0.115, 0.082, 0.068), "ambient": Color(0.42, 0.31, 0.25),
		"sky": {"zenith": Color(0.065, 0.03, 0.022), "band": Color(0.46, 0.17, 0.075), "cloud": Color(0.105, 0.075, 0.065),
			"haze": Color(0.13, 0.078, 0.058), "ribbon": Color(0.60, 0.26, 0.08)},
		"trip": [Color(0.70, 0.25, 0.05), Color(0.20, 0.12, 0.10)],
		"sun": Color(1.0, 0.64, 0.36), "sun_energy": 1.05, "tint": Color(1.0, 0.92, 0.88),
		"energy": 1.30, "grade": [0.90, 1.12, 1.0]},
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
	} else if (biome == 5) {
		float drift = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
		VERTEX.y = 0.03 + drift * 0.09;
	} else if (biome == 7) {
		vec2 px = floor(UV * 6.0);
		VERTEX.y = 0.03 + step(0.6, hash(px)) * 0.05;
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
	} else if (biome == 5) {
		// Snow, ragged at the edge and glittering a little.
		if (distance(ground_uv, vec2(0.5)) > 0.47 + 0.05 * grit) discard;
		paint = vec3(0.72, 0.78, 0.86) * (0.9 + 0.2 * blot);
		lit = vec3(0.5, 0.6, 0.7) * step(0.985, grit);
	} else if (biome == 6) {
		// Psychosis: pale cracked ash with dark joints and a violet seeping up through them.
		if (distance(ground_uv, vec2(0.5)) > 0.47 + 0.04 * grit) discard;
		float joint = 1.0 - smoothstep(0.0, 0.03, min(min(fract(ground_uv.x * 3.0), 1.0 - fract(ground_uv.x * 3.0)), min(fract(ground_uv.y * 3.0), 1.0 - fract(ground_uv.y * 3.0))));
		paint = mix(vec3(0.16, 0.155, 0.18), vec3(0.10, 0.10, 0.13), joint);
		lit = vec3(0.14, 0.06, 0.20) * joint * (0.5 + 0.5 * sin(TIME * 0.5 + blot * 5.0));
	} else if (biome == 7) {
		// Big pixels in a lit grid.
		vec2 px = fract(ground_uv * 6.0);
		float line = min(min(px.x, 1.0 - px.x), min(px.y, 1.0 - px.y));
		vec2 cell = floor(ground_uv * 6.0);
		float pick = hash(cell);
		paint = pick < 0.34 ? vec3(0.03, 0.06, 0.28) : (pick < 0.67 ? vec3(0.02, 0.02, 0.1) : vec3(0.16, 0.03, 0.2));
		if (line < 0.06) {
			lit = vec3(0.1, 0.9, 0.9);
		}
	} else if (biome == 8) {
		// Hellscape: charred slab, split, the heat still in the cracks.
		if (distance(ground_uv, vec2(0.5)) > 0.48 + 0.03 * grit) discard;
		float split = 1.0 - smoothstep(0.0, 0.025, abs(fract(ground_uv.x * 6.0 + sin(ground_uv.y * 7.0) * 0.5) - 0.5) - 0.47);
		paint = mix(vec3(0.075, 0.06, 0.055), vec3(0.12, 0.10, 0.095), blot);
		lit = vec3(1.0, 0.30, 0.05) * split * (0.55 + 0.45 * sin(TIME * 0.9 + blot * 6.0)) * 1.4;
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
	# Rolled by position, so every machine agrees. Out of 63: plain 16, jungle 5 (rare: a forest is
	# a landmark, not the weather), rave 8, glitch 12, arcade 12, rain 10. Snow stays off.
	# PSYCHOSIS and HELLSCAPE are never rolled: they belong to the special platforms built on purpose
	# in sky/city_world.gd, which set their deck's `fate` themselves (see BIOME_TRANSFORMATIONS.md).
	var roll := posmod(hash(Vector3i(pos.round())), 63)
	for entry in [[16, PLAIN], [21, JUNGLE], [29, RAVE], [41, GLITCH], [53, ARCADE]]:
		if roll < entry[0]:
			return entry[1]
	return RAIN

# The path theme (sky/paths.gd: VINE, RAVE, GLITCH, FROST, RUINS, PSYCHE, FLESH) a region's descent platforms use.
static func theme_of(region: int) -> int:
	return [-1, 0, 1, 2, 3, 3, 5, 4, 6][region]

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
				# A crown of rounded leaf masses, a big one on top and smaller ones round it.
				var spread := clampf(tall * 0.3, 2.2, 4.4)
				world.decoration(deck, foot + Vector3(0, tall + spread * 0.3, 0), blob(world, spread, spread * 1.5), leaf)
				for k in 5:
					var angle := k * TAU / 5.0 + rng.randf() * 0.7
					var size := spread * rng.randf_range(0.55, 0.8)
					world.decoration(deck, foot + Vector3(cos(angle) * spread * 0.75, tall - size * 0.2 + rng.randf_range(-0.5, 0.6), sin(angle) * spread * 0.75),
						blob(world, size, size * 1.4), dead if k % 3 == 0 else leaf)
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
		SNOW:
			var pine := _matte(Color(0.1, 0.22, 0.16))
			var frost := _matte(Color(0.82, 0.88, 0.95))
			var ice := glow(Color(0.55, 0.78, 0.95))
			# A few snowy pines: a trunk and three cones, each paler towards the top.
			for i in clampi(roundi(half.x * half.y / 22.0), 1, 3):
				var foot: Vector3 = spot.call(0.7)
				var tall := rng.randf_range(4.0, 7.0)
				world.decoration(deck, foot + Vector3(0, tall * 0.2, 0), world.box_mesh(Vector3(0.4, tall * 0.4, 0.4)), _matte(Journey.BARK))
				for k in 3:
					var r := (1.9 - k * 0.5) * tall * 0.2
					world.decoration(deck, foot + Vector3(0, tall * (0.35 + k * 0.25), 0), cone(world, r, tall * 0.34), frost if k == 2 else pine)
			# Drifts and a blue crystal or two.
			for i in rng.randi_range(2, 3):
				var r := rng.randf_range(0.9, 1.7)
				world.decoration(deck, spot.call(0.9) + Vector3(0, r * 0.1, 0), blob(world, r, r * 0.7), frost)
			for i in rng.randi_range(1, 2):
				var spire: MeshInstance3D = world.decoration(deck, spot.call(0.85) + Vector3(0, 1.2, 0), world.box_mesh(Vector3(0.35, 2.4, 0.35)), ice, rng.randf() * TAU)
				spire.rotation.z = rng.randf_range(-0.2, 0.2)
		PSYCH:
			# A tower of turning discs, one hue each, and a few orbs hanging in the air.
			var base: Vector3 = spot.call(0.6)
			for k in 7:
				var hue := Color.from_hsv(fposmod(k / 7.0 + rng.randf() * 0.1, 1.0), 0.75, 1.0)
				world.decoration(deck, base + Vector3(0, 0.3 + k * 0.45, 0), cone(world, 1.2 - k * 0.12, 0.32, 1.2 - k * 0.12), glow(hue * 0.8), k * 0.4)
			for i in rng.randi_range(2, 3):
				var hue := Color.from_hsv(rng.randf(), 0.65, 1.0)
				world.decoration(deck, spot.call(0.9) + Vector3(0, rng.randf_range(2.5, 5.0), 0), blob(world, 0.6, 1.2), glow(hue))
		ARCADE:
			# A pixel sprite standing on the deck: five by five, mirrored, new every time.
			var colour := Color.from_hsv(rng.randf(), 0.9, 1.0)
			var lit := glow(colour)
			var origin: Vector3 = spot.call(0.6)
			var cell := 0.55
			for row in 5:
				for column in 3:
					if rng.randf() < 0.62 or (row == 2 and column == 0):
						for mirror in [-1, 1]:
							if column == 0 and mirror == 1:
								continue
							world.decoration(deck, origin + Vector3(column * mirror * cell, 0.5 + row * cell, 0), world.box_mesh(Vector3.ONE * cell * 0.92), lit)
			# And a short stair of bright blocks.
			var step_at: Vector3 = spot.call(0.85)
			for k in 3:
				world.decoration(deck, step_at + Vector3(k * 0.9, 0.45 + k * 0.9, 0), world.box_mesh(Vector3.ONE * 0.9), glow(Color.from_hsv(fposmod(colour.h + 0.3 + k * 0.1, 1.0), 0.8, 0.9)))
		HORROR:
			var wood := _matte(Color(0.09, 0.07, 0.07))
			var stone := _matte(Color(0.28, 0.27, 0.27))
			# One dead tree.
			var root_at: Vector3 = spot.call(0.7)
			var tall := rng.randf_range(4.0, 6.5)
			world.decoration(deck, root_at + Vector3(0, tall * 0.5, 0), world.box_mesh(Vector3(0.35, tall, 0.35)), wood)
			for b in 4:
				var bough: MeshInstance3D = world.decoration(deck, root_at + Vector3(cos(b * 1.7) * 0.7, tall * (0.55 + b * 0.1), sin(b * 1.7) * 0.7), world.box_mesh(Vector3(0.12, 2.0, 0.12)), wood, b * 1.7)
				bough.rotation.z = 0.9 if b % 2 == 0 else -0.9
			# Headstones, leaning.
			for i in rng.randi_range(2, 4):
				var slab: MeshInstance3D = world.decoration(deck, spot.call(0.9) + Vector3(0, 0.55, 0), world.box_mesh(Vector3(0.7, 1.1, 0.2)), stone, rng.randf() * TAU)
				slab.rotation.z = rng.randf_range(-0.2, 0.2)
			# A lamp on a chain, low and red.
			if rng.randf() < 0.35:
				var lamp_at: Vector3 = spot.call(0.9) + Vector3(0, 3.2, 0)
				world.decoration(deck, lamp_at + Vector3(0, 1.4, 0), world.box_mesh(Vector3(0.04, 2.8, 0.04)), wood)
				world.decoration(deck, lamp_at, blob(world, 0.28, 0.5), glow(Color(1.0, 0.1, 0.05)))
# A low, rounded leaf mass: few facets, shared between every tree of its size.
static func blob(world, radius: float, height: float) -> SphereMesh:
	return world._shared(["blob", snappedf(radius, 0.25), snappedf(height, 0.25)], func():
		var mesh := SphereMesh.new()
		mesh.radius = snappedf(radius, 0.25)
		mesh.height = snappedf(height, 0.25)
		mesh.radial_segments = 9
		mesh.rings = 5
		return mesh)

# A cone (or a flat disc when the top is as wide as the bottom), shared between everything the same size.
static func cone(world, bottom: float, height: float, top: float = 0.0) -> CylinderMesh:
	return world._shared(["cone", snappedf(bottom, 0.1), snappedf(height, 0.1), snappedf(top, 0.1)], func():
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = snappedf(bottom, 0.1)
		mesh.top_radius = snappedf(top, 0.1)
		mesh.height = snappedf(height, 0.1)
		mesh.radial_segments = 8
		mesh.rings = 1
		return mesh)

static func _matte(color: Color) -> StandardMaterial3D:
	var key := ["matte", color]
	if not materials.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.roughness = 1.0
		materials[key] = made
	return materials[key]
