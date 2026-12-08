extends RefCounted
# Biomes: regions of the sky that change how things look and one rule of movement.
# Both worlds have all of them. Which region is which comes from its coordinates, so
# everyone in a room agrees.

const PLAIN := 0
const JUNGLE := 1
const RAVE := 2
const GLITCH := 3
const Trip = preload("res://sky/trip.gd")
const REGION := Vector3(180, 70, 180)

# jump and gravity are multipliers on the sky's usual values.
# The rest is the whole world's look while you are in it; a missing key keeps the world's own.
# sky: the sky shader's base colours. trip: the two colours of its moving shapes.
# sun/sun_energy: the key light. tint: multiplies every platform material.
# grade: [saturation, contrast, brightness]. energy: how strong the ambient breathes.
const DATA := [
	{"name": "", "rule": "", "jump": 1.0, "gravity": 1.0, "fog": null, "ambient": null,
		"grade": [0.9, 1.02, 1.04]},
	{"name": "JUNGLE", "rule": "heavy air: weaker jumps", "jump": 0.82, "gravity": 1.0,
		"fog": Color(0.03, 0.2, 0.09), "ambient": Color(0.5, 0.75, 0.45),
		"sky": {"zenith": Color(0.015, 0.13, 0.05), "band": Color(0.1, 0.52, 0.16), "cloud": Color(0.06, 0.3, 0.14),
			"haze": Color(0.03, 0.18, 0.08), "ribbon": Color(0.6, 0.08, 0.62)},
		"trip": [Color(0.2, 0.85, 0.03), Color(0.9, 0.03, 0.6)],
		"sun": Color(0.95, 0.9, 0.55), "sun_energy": 1.1, "tint": Color(0.85, 1.05, 0.85),
		"energy": 1.6, "grade": [1.3, 1.06, 1.05]},
	{"name": "RAVE", "rule": "floaty: low gravity", "jump": 0.9, "gravity": 0.6,
		"fog": Color(0.1, 0.0, 0.18), "ambient": Color(0.7, 0.35, 0.85),
		"sky": {"zenith": Color(0.03, 0.0, 0.09), "band": Color(0.35, 0.04, 0.5), "cloud": Color(0.2, 0.03, 0.35),
			"haze": Color(0.12, 0.0, 0.2), "ribbon": Color(0.1, 0.9, 0.2)},
		"trip": [Color(0.95, 0.03, 0.65), Color(0.1, 0.9, 0.8)],
		"sun": Color(1.0, 0.2, 0.8), "sun_energy": 1.2, "tint": Color(1.05, 0.85, 1.1),
		"energy": 1.7, "grade": [1.45, 1.08, 1.05]},
	{"name": "GLITCH", "rule": "your jumps misfire", "jump": 1.0, "gravity": 1.0,
		"fog": Color(0.0, 0.09, 0.05), "ambient": Color(0.5, 0.7, 0.65),
		"sky": {"zenith": Color(0.0, 0.03, 0.02), "band": Color(0.0, 0.25, 0.1), "cloud": Color(0.02, 0.15, 0.07),
			"haze": Color(0.0, 0.1, 0.06), "ribbon": Color(0.95, 0.02, 0.2)},
		"trip": [Color(0.9, 0.95, 0.9), Color(0.95, 0.02, 0.25)],
		"sun": Color(0.85, 1.0, 0.9), "sun_energy": 1.0, "tint": Color(0.95, 1.0, 1.0),
		"energy": 1.5, "grade": [1.2, 1.1, 1.02]},
]

static var materials: Dictionary = {}

static func at(pos: Vector3, home: Vector3) -> int:
	# The moon and the way up to it keep their own rules.
	if pos.distance_to(home) < 55.0 or pos.y > 860.0:
		return PLAIN
	var region := Vector3i(((pos + Vector3(90, -565, 90)) / REGION).floor())
	return posmod(hash([7123, region.x, region.y, region.z]), 4)

static func glow(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		materials[color] = material
	return materials[color]

static func edge_colour(biome: int, rng: RandomNumberGenerator) -> Color:
	match biome:
		JUNGLE: return [Color(0.4, 1.0, 0.05), Color(1.0, 0.05, 0.6), Color(0.6, 0.1, 1.0)][rng.randi_range(0, 2)]
		RAVE: return [Color(0.95, 0.05, 0.7), Color(0.05, 0.85, 0.95), Color(0.95, 0.9, 0.05)][rng.randi_range(0, 2)]
	return [Color(0.85, 0.9, 0.9), Color(0.1, 0.95, 0.7), Color(0.95, 0.05, 0.25)][rng.randi_range(0, 2)]

# Props on one platform. `half` is how far its top reaches from the middle.
static func dress(world, deck: Node3D, biome: int, top: float, half: Vector2, rng: RandomNumberGenerator) -> void:
	var spot := func(inset: float) -> Vector3:
		return Vector3(rng.randf_range(-half.x, half.x) * inset, top, rng.randf_range(-half.y, half.y) * inset)
	match biome:
		JUNGLE:
			var acid := Trip.material(Color(0.35, 1.0, 0.05), Color(0.55, 0.0, 0.8), 0.18)
			var hot := Trip.material(Color(1.0, 0.03, 0.55), Color(0.25, 0.0, 0.45), 0.12)
			var spore := Trip.material(Color(0.05, 1.0, 0.75), Color(1.0, 0.9, 0.1), 0.6)
			# Trees, tall enough to read from another platform.
			for i in rng.randi_range(1, 2):
				var tall := rng.randf_range(3.5, 8.0)
				var foot: Vector3 = spot.call(0.8)
				world.decoration(deck, foot + Vector3(0, tall * 0.5, 0), world.box_mesh(Vector3(0.55, tall, 0.55)), hot)
				for k in 3:
					world.decoration(deck, foot + Vector3(rng.randf_range(-1.4, 1.4), tall + rng.randf_range(-0.5, 1.2), rng.randf_range(-1.4, 1.4)),
						world.box_mesh(Vector3.ONE * rng.randf_range(1.6, 3.0)), acid, rng.randf() * TAU)
			for i in rng.randi_range(3, 5):
				var tall: float = [1.2, 2.2, 3.6][rng.randi_range(0, 2)]
				var frond: MeshInstance3D = world.decoration(deck, spot.call(0.95) + Vector3(0, tall * 0.5, 0), world.box_mesh(Vector3(0.14, tall, 0.6)), acid if i % 2 else hot, rng.randf() * TAU)
				frond.rotation.z = rng.randf_range(-0.5, 0.5)
			# A glowing toadstool, taller than you.
			if rng.randf() < 0.6:
				var stem: float = [1.8, 3.2, 5.0][rng.randi_range(0, 2)]
				var foot: Vector3 = spot.call(0.8)
				world.decoration(deck, foot + Vector3(0, stem * 0.5, 0), world.box_mesh(Vector3(0.3, stem, 0.3)), acid)
				world.decoration(deck, foot + Vector3(0, stem, 0), _cap(world, stem * 0.45), hot)
			for i in 3:
				world.decoration(deck, spot.call(1.3) + Vector3(0, rng.randf_range(1.0, 6.0), 0), world.box_mesh(Vector3.ONE * 0.16), spore)
			# Vines trailing off the edge.
			for i in 2:
				var long: float = [3.0, 5.0, 8.0][rng.randi_range(0, 2)]
				world.decoration(deck, Vector3(half.x * [-1.0, 1.0][i], top - long * 0.5, rng.randf_range(-half.y, half.y)), world.box_mesh(Vector3(0.14, long, 0.14)), spore if i else hot)
			# Seed sacs hung on threads, breathing.
			if rng.randf() < 0.35:
				var sac: Vector3 = spot.call(1.2) + Vector3(0, rng.randf_range(3.0, 6.0), 0)
				world.decoration(deck, sac + Vector3(0, 2.0, 0), world.box_mesh(Vector3(0.05, 4.0, 0.05)), acid)
				world.decoration(deck, sac, _cap(world, 0.6), spore)
				world.decoration(deck, sac + Vector3(0, -0.4, 0), _cap(world, 0.6), spore).rotation.x = PI
		RAVE:
			var strobe := Trip.material(Color(1.0, 0.05, 0.75), Color(0.2, 1.0, 0.15), 0.1)
			for i in rng.randi_range(3, 6):
				var stick: MeshInstance3D = world.decoration(deck, spot.call(0.95) + Vector3(0, 0.45, 0), world.box_mesh(Vector3(0.09, 0.9, 0.09)), strobe, rng.randf() * TAU)
				stick.rotation.z = rng.randf_range(-0.5, 0.5)
			if rng.randf() < 0.3:
				var beam: MeshInstance3D = world.decoration(deck, spot.call(0.8) + Vector3(0, 14, 0), world.box_mesh(Vector3(0.07, 28, 0.07)), Trip.material(Color(0.7, 0.1, 1.0), Color(0.2, 1.0, 0.15)))
				beam.rotation = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
			# A speaker stack, thumping.
			if rng.randf() < 0.3:
				var foot: Vector3 = spot.call(0.85)
				var turn := rng.randf() * TAU
				for i in 3:
					var at := foot + Vector3(0, 0.45 + i * 0.9, 0)
					world.decoration(deck, at, world.box_mesh(Vector3(1.1, 0.85, 0.7)), world.dark, turn)
					world.decoration(deck, at + Vector3(0, 0, 0.37).rotated(Vector3.UP, turn), world.box_mesh(Vector3(0.5, 0.5, 0.05)), strobe, turn)
		GLITCH:
			var tear := Trip.material(Color(0.9, 0.95, 0.95), Color(0.95, 0.02, 0.3), 0.0, 0.7)
			for i in rng.randi_range(3, 7):
				var size: float = [0.2, 0.45, 0.9][rng.randi_range(0, 2)]
				world.decoration(deck, spot.call(1.4) + Vector3(0, rng.randf_range(0.3, 4.0), 0), world.box_mesh(Vector3(size, size * 0.4, size)), tear)
			# A doorway to nowhere, stuttering.
			if rng.randf() < 0.25:
				var foot: Vector3 = spot.call(0.7)
				for side in [-0.9, 0.9]:
					world.decoration(deck, foot + Vector3(side, 1.5, 0), world.box_mesh(Vector3(0.12, 3.0, 0.12)), tear)
				world.decoration(deck, foot + Vector3(0, 3.0, 0), world.box_mesh(Vector3(1.92, 0.12, 0.12)), tear)

static func _cap(world, radius: float) -> Mesh:
	return world._shared(["cap", radius], func():
		var made := CylinderMesh.new()
		made.top_radius = 0.1
		made.bottom_radius = radius
		made.height = radius * 0.7
		made.radial_segments = 9
		made.rings = 1
		return made)
