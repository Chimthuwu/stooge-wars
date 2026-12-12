extends RefCounted
# The ruined civilisation on the horizon of Crawling Out of Hell: six distinct structures, hand-composed
# from faceted towers, walls, arches, spires and buttresses (sculpt.gd), each streaked with old blood,
# fused with growths and lit by a few embered windows. They stand in the fire far out round the level, at
# the scale of mountains, so that in a flash of lightning the player sees how big the place is.
# Each design is one mesh, built once and shared by every instance of it; the whole ring is a dozen draws.
#   Citadel      keep, four towers, curtain walls and a gate   (the Black Citadel: west)
#   Cathedral    a nave with buttresses, twin spires, a burning rose window   (the Cathedral of the Damned: north)
#   Gate         two colossal towers, an arch, chains and a portcullis of teeth   (south-west)
#   Bloodworks   a block of foundries, chimneys, pipes and drains   (the Bloodworks: east)
#   Ribs         a fortress of bone: ribcage arches, a skull gate   (the Carrion Fields: north-west)
#   Bridge       two broken piers and the arches between them   (anywhere)

const Sculpt = preload("res://sky/sculpt.gd")
const Beasts = preload("res://sky/hell_beasts.gd")

const STONE := Color(0.13, 0.11, 0.13, 1.0)
const STONE_LIGHT := Color(0.2, 0.16, 0.17, 1.0)
const STONE_BLACK := Color(0.06, 0.055, 0.07, 1.0)
const DRIED := Color(0.2, 0.035, 0.035, 1.0)      # old blood: dark, matte
const FRESH := Color(0.5, 0.05, 0.06, 0.7)        # fresh: wet and red
const BONE := Color(0.4, 0.34, 0.26, 1.0)
const METAL := Color(0.14, 0.13, 0.15, 0.8)
const WINDOW := Color(1.0, 0.36, 0.08, 0.0)
const SICK := Color(0.45, 0.6, 0.2, 0.0)
const GROWTH := Color(0.4, 0.14, 0.13, 0.7)

static var meshes: Dictionary = {}

static func mesh_for(design: String) -> ArrayMesh:
	if not meshes.has(design):
		var sc = Sculpt.new(float(hash(design) % 97))
		match design:
			"citadel": _citadel(sc)
			"cathedral": _cathedral(sc)
			"gate": _gate(sc)
			"bloodworks": _bloodworks(sc)
			"ribs": _ribs(sc)
			"bridge": _bridge(sc)
		meshes[design] = sc.to_mesh()
	return meshes[design]

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func _rand(sc, a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233 + sc.salt * 3.1) * 43758.5453, 1.0)

# ---------------------------------------------------------------- parts

# A tower: a many-sided shaft, battlements, a spire or a broken top, windows, old blood down its face.
static func _tower(sc, at: Vector3, radius: float, height: float, spire: float, colour: Color = STONE, ruin: float = 0.0) -> void:
	var path: Array = []
	for i in 7:
		var u := i / 6.0
		var flare := 1.0 + 0.35 * pow(1.0 - u, 3.0)
		path.append([at + v(0, u * height, 0), radius * flare * (1.0 - 0.1 * u), radius * flare * (1.0 - 0.1 * u)])
	sc.tube(path, colour, 8, 0.03)
	var top := at + v(0, height, 0)
	# Battlements: a ring of teeth, some knocked out.
	for i in 12:
		if _rand(sc, at.x + i, at.z) < 0.25 + ruin:
			continue
		var a := i * TAU / 12.0
		sc.plate(top + v(cos(a) * radius * 0.92, radius * 0.18, sin(a) * radius * 0.92), v(radius * 0.3, radius * 0.4, radius * 0.3), colour, 0.2, v(0, a, 0))
	if spire > 0.0:
		# A pointed roof, a banner pole, a broken tooth near the foot of the spire.
		sc.spike(top + v(0, radius * 0.2, 0), v(radius * 0.05, spire, 0), radius * 0.95, STONE_BLACK, v(0, 0, 0), 8)
		sc.spike(top + v(0, spire * 0.98, 0), v(0, radius * 0.9, 0), radius * 0.05, METAL, Vector3.ZERO, 3)
	# Windows: tall slits with a light in some of them.
	var windows := int(height / (radius * 1.6))
	for i in windows:
		var a := _rand(sc, at.x, i + at.z) * TAU
		var y := height * (0.25 + 0.7 * (i + 0.5) / maxf(1.0, windows))
		var lit := _rand(sc, i, at.x) < 0.45
		sc.plate(at + v(cos(a) * radius * 1.0, y, sin(a) * radius * 1.0), v(radius * 0.11, radius * 0.5, radius * 0.11), WINDOW if lit else STONE_BLACK, 0.08, v(0, -a, 0))
	_blood(sc, at, radius, height)

# Blood down a face: long, thin runs hanging from the top, dark and old, a few fresh.
static func _blood(sc, at: Vector3, radius: float, height: float) -> void:
	for i in 9:
		var a := _rand(sc, at.x + i, at.z + 3.0) * TAU
		var length := height * (0.12 + 0.5 * _rand(sc, i, at.z))
		var start := height * (0.55 + 0.45 * _rand(sc, i, 5.0 + at.x))
		var colour := FRESH if _rand(sc, i, at.x + at.z) < 0.18 else DRIED
		var out := radius * 1.03
		var width := radius * (0.05 + 0.1 * _rand(sc, i, 8.0))
		sc.tube([[at + v(cos(a) * out, start, sin(a) * out), width, 0.02], [at + v(cos(a) * out, start - length * 0.5, sin(a) * out), width * 0.7, 0.02], [at + v(cos(a) * out, start - length, sin(a) * out), 0.0, 0.0]], colour, 3, 0.1)

static func _wall(sc, a: Vector3, b: Vector3, height: float, thickness: float, colour: Color = STONE) -> void:
	var middle := (a + b) * 0.5
	var along := b - a
	var length := along.length()
	var yaw := atan2(-along.z, along.x)
	sc.plate(middle + v(0, height * 0.5, 0), v(length, height, thickness), colour, 0.015, v(0, yaw, 0))
	var teeth := int(length / (thickness * 1.8))
	for i in teeth:
		if _rand(sc, a.x + i, a.z) < 0.3:
			continue
		var p := a + along * ((i + 0.5) / teeth)
		sc.plate(p + v(0, height + thickness * 0.4, 0), v(thickness * 0.9, thickness * 0.9, thickness * 0.7), colour, 0.15, v(0, yaw, 0))

static func _arch(sc, at: Vector3, width: float, height: float, depth: float) -> void:
	# A pointed gothic opening: two dark leaning slabs and a black fill, a lit keystone.
	sc.plate(at + v(0, height * 0.4, 0), v(width, height * 0.8, depth * 0.3), STONE_BLACK, 0.02)
	sc.spike(at + v(-width * 0.5, height * 0.8, 0), v(width * 0.5, height * 0.4, 0), width * 0.12, STONE_BLACK, Vector3.ZERO, 4, 2.0)
	sc.spike(at + v(width * 0.5, height * 0.8, 0), v(-width * 0.5, height * 0.4, 0), width * 0.12, STONE_BLACK, Vector3.ZERO, 4, 2.0)
	sc.blob(at + v(0, height * 1.1, depth * 0.2), v(width * 0.05, width * 0.08, width * 0.05), WINDOW, 0.0, 2, 5)

# Growths: lumps of flesh pushing out through masonry, veined with sick light.
static func _growth(sc, at: Vector3, size: float) -> void:
	sc.blob(at, v(size, size * 0.8, size * 0.9), GROWTH, 0.25, 3, 7)
	sc.blob(at + v(size * 0.5, size * 0.3, size * 0.4), v(size * 0.5, size * 0.4, size * 0.5), GROWTH, 0.25, 3, 6)
	sc.blob(at + v(0, size * 0.1, size * 0.8), v(size * 0.15, size * 0.12, size * 0.15), SICK, 0.0, 2, 5)

# ---------------------------------------------------------------- designs

static func _citadel(sc) -> void:
	# A keep on a crag, four towers at the corners, walls between, a gate with a chained portcullis.
	sc.tube([[v(0, -40, 0), 150, 130], [v(0, 0, 0), 130, 112], [v(0, 30, 0), 80, 70]], STONE_BLACK, 9, 0.12)    # the crag
	var corners := [v(-90, 30, -70), v(90, 30, -70), v(90, 30, 70), v(-90, 30, 70)]
	for i in 4:
		_tower(sc, corners[i], 17.0 + 3.0 * (i % 2), 150.0 + 40.0 * (i % 3), 70.0, STONE, 0.1 * i)
		_wall(sc, corners[i] + v(0, 0, 0), corners[(i + 1) % 4], 52.0, 9.0)
	_tower(sc, v(0, 30, 0), 40.0, 270.0, 120.0, STONE_LIGHT)
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		sc.spike(v(cos(a) * 40.0, 250.0, sin(a) * 40.0), v(cos(a) * 12.0, 80.0, sin(a) * 12.0), 5.0, STONE_BLACK, Vector3.ZERO, 5)
	_arch(sc, v(0, 30, 72), 32.0, 60.0, 12.0)
	for i in 6:
		sc.spike(v(-14.0 + i * 5.6, 70.0, 73.0), v(0, -34.0, 0), 1.6, METAL, Vector3.ZERO, 4)
	_growth(sc, v(60, 60, 72), 14.0)
	_growth(sc, v(-70, 40, -75), 11.0)

static func _cathedral(sc) -> void:
	# A nave 140 m long, a steep roof, flying buttresses, two west spires, a rose window of fire.
	sc.plate(v(0, 55, 0), v(60, 110, 150), STONE, 0.01)
	sc.plate(v(-22, 125, 0), v(8, 4, 150), STONE_BLACK, 0.01, v(0, 0, 0.9))
	sc.plate(v(22, 125, 0), v(8, 4, 150), STONE_BLACK, 0.01, v(0, 0, -0.9))
	sc.plate(v(0, 140, 0), v(6, 6, 150), STONE_BLACK, 0.01)
	for i in 8:
		var z := -62.0 + i * 17.5
		for s in [-1.0, 1.0]:
			sc.plate(v(s * 46.0, 40.0, z), v(10.0, 80.0, 8.0), STONE, 0.04)
			sc.spike(v(s * 50.0, 75.0, z), v(-s * 36.0, 30.0, 0), 4.0, STONE, v(0, 12.0, 0), 5)
			sc.spike(v(s * 46.0, 82.0, z), v(0, 26.0, 0), 4.5, STONE_BLACK, Vector3.ZERO, 5)
			if i % 2 == 0:
				sc.plate(v(s * 30.5, 58.0, z), v(1.0, 34.0, 7.0), WINDOW if (i + int(s)) % 3 == 0 else STONE_BLACK, 0.05)
	for s in [-1.0, 1.0]:
		_tower(sc, v(s * 28.0, 0, 88.0), 15.0, 230.0, 110.0, STONE_LIGHT, 0.0)
	sc.blob(v(0, 80.0, 77.0), v(17.0, 17.0, 3.0), WINDOW, 0.05, 4, 10, v(PI / 2, 0, 0))
	sc.tube([[v(0, 80.0, 77.0), 20.0, 20.0], [v(0, 80.0, 79.0), 17.0, 17.0]], STONE_BLACK, 12, 0.0)
	_arch(sc, v(0, 0, 80), 20.0, 54.0, 10.0)
	_growth(sc, v(-36, 70, 80), 12.0)
	_growth(sc, v(40, 30, -50), 16.0)
	_blood(sc, v(0, 0, 76), 32.0, 110.0)

static func _gate(sc) -> void:
	_tower(sc, v(-70, 0, 0), 30.0, 280.0, 90.0, STONE, 0.1)
	_tower(sc, v(70, 0, 0), 34.0, 320.0, 0.0, STONE, 0.4)
	sc.plate(v(0, 190, 0), v(110, 40, 26), STONE, 0.02)
	_arch(sc, v(0, 0, 14), 70.0, 160.0, 24.0)
	for i in 12:
		sc.spike(v(-32.0 + i * 6.0, 150.0, 15.0), v(0, -(40.0 + 30.0 * _rand(sc, i, 2.0)), 0), 2.2, METAL, Vector3.ZERO, 4)
	for i in 5:
		var x := -50.0 + i * 25.0
		sc.tube([[v(x, 170, 18), 1.4, 1.4], [v(x + 3, 110, 18), 1.4, 1.4], [v(x - 2, 40, 18), 1.4, 1.4], [v(x, 20, 18), 0.0, 0.0]], METAL, 4, 0.2)
	sc.blob(v(0, 175, 16), v(8, 12, 4), WINDOW, 0.1, 3, 6)
	_growth(sc, v(-36, 90, 30), 16.0)
	_blood(sc, v(70, 0, 0), 34.0, 320.0)
	_blood(sc, v(-70, 0, 0), 30.0, 280.0)

static func _bloodworks(sc) -> void:
	sc.plate(v(0, 40, 0), v(220, 80, 110), STONE_BLACK, 0.01)
	sc.plate(v(-40, 100, 10), v(110, 40, 80), STONE, 0.02)
	for i in 6:
		var x := -90.0 + i * 36.0
		var h := 170.0 + 70.0 * _rand(sc, i, 9.0)
		sc.tube([[v(x, 70, -30), 9.0, 9.0], [v(x, h * 0.6, -30), 7.5, 7.5], [v(x, h, -30), 8.0, 8.0]], STONE, 8, 0.04)
		sc.blob(v(x, h + 3, -30), v(8.5, 4, 8.5), WINDOW, 0.1, 2, 8)
		_blood(sc, v(x, 70, -30), 9.0, h - 70.0)
	for i in 8:
		var x := -100.0 + i * 28.0
		sc.tube([[v(x, 70, 56), 3.0, 3.0], [v(x, 40, 62), 3.0, 3.0], [v(x + 6, 6, 70), 4.5, 4.5], [v(x + 8, -10, 74), 0.0, 0.0]], METAL, 6, 0.1)   # drains into the fire
		sc.blob(v(x + 8, -4, 74), v(10, 3, 10), FRESH, 0.1, 2, 8)
	for i in 5:
		sc.plate(v(-95.0 + i * 46.0, 82, 56), v(14, 20, 2), WINDOW if i % 2 == 0 else STONE_BLACK, 0.05)
	_growth(sc, v(100, 50, 40), 18.0)
	_growth(sc, v(-100, 95, 20), 14.0)

static func _ribs(sc) -> void:
	# A fortress made of the bones of something the size of a hill: ribs for arches, a spine for a wall.
	for i in 9:
		var z := -80.0 + i * 20.0
		var span := 70.0 - 14.0 * absf(i - 4.0) * 0.6
		for s in [-1.0, 1.0]:
			sc.tube([[v(s * 6.0, 0, z), 5.0, 4.5], [v(s * span * 0.85, span * 0.9, z - 4.0), 4.0, 3.6], [v(s * span * 0.45, span * 1.7, z), 3.0, 2.8], [v(s * 4.0, span * 1.95, z + 2.0), 2.0, 2.0]], BONE, 6, 0.14)
	for i in 14:
		sc.blob(v(0, 6.0, -90.0 + i * 13.5), v(8.0, 8.0, 7.0), BONE, 0.2, 3, 6)
		sc.spike(v(0, 12.0, -90.0 + i * 13.5), v(0, 30.0 + 14.0 * _rand(sc, i, 4.0), 5.0), 3.0, BONE, Vector3.ZERO, 4)
	sc.blob(v(0, 40.0, -118.0), v(42.0, 36.0, 40.0), BONE, 0.16, 4, 9)
	sc.blob(v(-14, 48.0, -152.0), v(8.0, 9.0, 4.0), WINDOW, 0.1, 2, 6)
	sc.blob(v(14, 48.0, -152.0), v(8.0, 9.0, 4.0), WINDOW, 0.1, 2, 6)
	sc.tube([[v(0, 10, -150), 30.0, 12.0], [v(0, 6, -166), 24.0, 8.0], [v(0, 2, -184), 10.0, 4.0]], BONE, 8, 0.1)
	for i in 8:
		sc.spike(v(-20.0 + i * 5.5, 14.0, -165.0), v(0, 10.0, -6.0), 2.2, BONE, Vector3.ZERO, 3)
	_growth(sc, v(40, 20, -60), 14.0)
	_blood(sc, v(0, 0, -118), 40.0, 90.0)

static func _bridge(sc) -> void:
	_tower(sc, v(-150, 0, 0), 26.0, 240.0, 60.0, STONE, 0.2)
	_tower(sc, v(150, 0, 0), 26.0, 210.0, 0.0, STONE, 0.5)
	for i in 3:
		var x := -120.0 + i * 38.0
		sc.tube([[v(x - 16, 120, 0), 7.0, 14.0], [v(x, 150, 0), 7.0, 14.0], [v(x + 16, 120, 0), 7.0, 14.0]], STONE, 6, 0.05)
		sc.plate(v(x, 124, 0), v(40, 5, 24), STONE, 0.02)
	for i in 3:
		var x := 120.0 - i * 38.0
		sc.plate(v(x, 118, 0), v(34, 5, 24), STONE, 0.02, v(0, 0, 0.1 * (i + 1)))
	sc.tube([[v(0, 0, 0), 10.0, 10.0], [v(0, 70, 0), 8.0, 8.0], [v(0, 110, 0), 9.0, 9.0]], STONE_BLACK, 6, 0.12)
	for i in 6:
		sc.tube([[v(-20.0 + i * 8.0, 128, 12), 0.9, 0.9], [v(-20.0 + i * 8.0 + 2, 90, 12), 0.9, 0.9], [v(-20.0 + i * 8.0, 60, 12), 0.0, 0.0]], METAL, 4, 0.15)
	_blood(sc, v(-150, 0, 0), 26.0, 240.0)
	_growth(sc, v(40, 120, 10), 10.0)

# ---------------------------------------------------------------- placing them

# Where each stands, as [design, angle (rad, 0 = east, clockwise to south), distance, height scale, yaw].
const RING := [
	["citadel", 3.14, 520.0, 1.0, 0.3], ["citadel", 3.7, 900.0, 1.5, 1.2],
	["cathedral", 4.71, 480.0, 1.0, 0.0], ["cathedral", 5.4, 840.0, 1.4, 0.8],
	["gate", 2.4, 560.0, 1.0, 1.0], ["gate", 5.9, 780.0, 1.2, 2.4],
	["cathedral", -0.25, 490.0, 1.18, -1.57], ["bloodworks", 0.55, 880.0, 1.3, 0.3],
	["ribs", 3.95, 640.0, 1.0, 0.5], ["ribs", 4.3, 980.0, 1.5, 2.0],
	["bridge", 1.2, 600.0, 1.0, 0.0], ["bridge", 2.9, 940.0, 1.4, 1.9],
	["citadel", 1.9, 1020.0, 1.7, 3.0], ["cathedral", 0.9, 980.0, 1.6, 0.6],
]

# Builds the ring round `centre` on the fire (`floor_y`). Returns the node, for the world to own.
static func build(centre: Vector3, floor_y: float) -> Node3D:
	var root := Node3D.new()
	root.name = "HellHorizon"
	var material := Beasts.material()
	for entry in RING:
		var node := MeshInstance3D.new()
		node.mesh = mesh_for(entry[0])
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var scale_by: float = entry[3]
		node.scale = Vector3.ONE * scale_by
		node.rotation.y = entry[4]
		node.position = Vector3(centre.x + cos(entry[1]) * entry[2], floor_y - 6.0, centre.z + sin(entry[1]) * entry[2])
		root.add_child(node)
	return root
