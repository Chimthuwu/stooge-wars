extends "res://sky/base.gd"
# One tree the size of a mountain. Boughs wind up round the trunk, leaves wide as
# courtyards hang off them, the crown closes over the top, and glowing seed pods drift
# beyond its reach. Travel is round and round, climbing or dropping through the branches.

const TRUNK := 24.0          # radius
const BOUGH_EVERY := 7.0     # metres of height between boughs
const TWIST := 2.39996       # the golden angle, so boughs never stack up
const REACH := 100.0
const CROWN := 690.0

var bark: StandardMaterial3D
var leaf: StandardMaterial3D
var sap: StandardMaterial3D

func build_home() -> void:
	bark = matte(Color(0.36, 0.21, 0.12))
	leaf = matte(Color(0.11, 0.3, 0.14))
	sap = glow(Color(0.12, 0.85, 0.55) * 0.8)
	home = Vector3(0, HOME_HEIGHT, TRUNK + 26.0)
	look_index = 1
	moon = Vector3(-440, 1500, 760)
	var root := Node3D.new()
	add_child(root)
	var great_leaf := disc(root, home + Vector3(0, -0.75, 0), 13.0, 1.5, leaf, 0)
	number(great_leaf, 0.75, NEON[0], Vector3(0, 0, 8))
	block(root, Vector3(0, HOME_HEIGHT - 3.0, TRUNK + 8.0), Vector3(7.0, 3.0, 22.0), bark)

# Everything about bough number k, the same for everyone.
func bough(k: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "bough", k])
	var angle := k * TWIST + rng.randf_range(-0.25, 0.25)
	return {
		"height": k * BOUGH_EVERY + rng.randf_range(-1.5, 1.5),
		"out": Vector3(sin(angle), 0, cos(angle)),
		"angle": angle,
		"length": rng.randf_range(18.0, 54.0),
		"width": rng.randf_range(2.6, 6.0),
		"leaf": rng.randf_range(4.0, 10.0),
		"rim": rng.randi_range(0, 3),
		"roll": rng.randf(),
	}

func _inside(point: Vector3, corner: Vector3) -> bool:
	return point.x >= corner.x and point.x < corner.x + CHUNK.x and point.z >= corner.z and point.z < corner.z + CHUNK.z

func fill_chunk(root: Node3D, corner: Vector3, _key: Vector3i, rng: RandomNumberGenerator) -> void:
	var middle := corner + CHUNK * 0.5
	var from_trunk := Vector2(middle.x, middle.z).length()
	if from_trunk < REACH + 32.0:
		for k in range(ceili(corner.y / BOUGH_EVERY), ceili((corner.y + CHUNK.y) / BOUGH_EVERY)):
			_bough(root, corner, bough(k), k)
	if corner.y >= CROWN and from_trunk < 120.0:
		for found in crown_leaves(corner, rng):
			disc(root, found.at, found.radius, 1.0, leaf, found.rim)
	elif from_trunk > REACH:
		var found := pod(corner, rng)
		if not found.is_empty():
			var seed_pod := disc(root, found.at, 3.0, 2.0, bark, found.rim)
			number(seed_pod, 1.0, NEON[1])
			decoration(seed_pod, Vector3(0, -2.6, 0), box_mesh(Vector3(0.5, 3.2, 0.5)), sap)

# Seed pods, drifting out past the branches: the one in this chunk, if any.
func pod(corner: Vector3, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() >= 0.3:
		return {}
	var at := corner + Vector3(rng.randf_range(8, CHUNK.x - 8), rng.randf_range(2, CHUNK.y - 2), rng.randf_range(8, CHUNK.z - 8))
	return {"at": at, "rim": rng.randi_range(0, 3)}

# The crown's leaves in this chunk.
func crown_leaves(corner: Vector3, rng: RandomNumberGenerator) -> Array:
	var found: Array = []
	for i in 3:
		var at := corner + Vector3(rng.randf_range(4, CHUNK.x - 4), rng.randf_range(0, CHUNK.y), rng.randf_range(4, CHUNK.z - 4))
		if Vector2(at.x, at.z).length() > TRUNK + 9.0:
			found.append({"at": at, "radius": [6.0, 8.0, 11.0][rng.randi_range(0, 2)], "rim": -1 if rng.randf() < 0.6 else 0})
	return found

# A bough is drawn in three lengths so it lands in whichever chunks it crosses.
func _bough(root: Node3D, corner: Vector3, b: Dictionary, k: int) -> void:
	var out: Vector3 = b.out
	var height: float = b.height
	# Leave the way clear above the home leaf.
	if absf(height - HOME_HEIGHT) < 11.0 and out.z > 0.8:
		return
	var piece: float = b.length / 3.0
	for i in 3:
		var at: Vector3 = out * (TRUNK - 1.5 + piece * (i + 0.5)) + Vector3(0, height - 0.9 + i * 0.7, 0)
		if not _inside(at, corner):
			continue
		var wide: float = snappedf(b.width * (1.0 - i * 0.22), 0.5)
		var limb := block(root, at, Vector3(wide, 1.8, snappedf(piece + 0.8, 0.5)), bark, -1, b.angle)
		if i == 1 and b.roll < 0.35:
			number(limb, 0.9, NEON[b.rim])
		if i == 0 and b.roll > 0.9:
			pad(limb, Vector3(0, 0.9, 0), b.rim)
		if i == 1 and b.roll > 0.35 and b.roll < 0.6:
			# A hanging vine with a lamp on the end.
			decoration(limb, Vector3(wide * 0.5, -5.0, 0), box_mesh(Vector3(0.15, 9.0, 0.15)), leaf)
			block(root, at + Vector3(0, -10.0, 0) + out.rotated(Vector3.UP, PI * 0.5) * wide * 0.5, Vector3(1.4, 1.4, 1.4), sap, -1, b.angle)
	var tip: Vector3 = out * (TRUNK - 1.5 + b.length + b.leaf * 0.7) + Vector3(0, height + 0.7, 0)
	if _inside(tip, corner):
		var radius := snappedf(b.leaf, 1.0)
		var blade := disc(root, tip, radius, 0.8, leaf, b.rim if k % 3 == 0 else -1)
		if k % 5 == 0:
			pad(blade, Vector3(0, 0.4, 0), b.rim)

# The trunk: always there, with veins of light running up it.
func build_landmark() -> void:
	var root := Node3D.new()
	add_child(root)
	disc(root, Vector3(0, TOP * 0.5, 0), TRUNK, TOP, bark)
	var vein := box_mesh(Vector3(0.7, TOP, 0.7))
	for i in 7:
		var angle := i * TAU / 7.0
		decoration(root, Vector3(sin(angle), 0, cos(angle)) * (TRUNK - 0.1) + Vector3(0, TOP * 0.5, 0), vein, sap)
	# The crown's heart, a landing right on top.
	var heart := disc(root, Vector3(0, TOP + 1.0, 0), 40.0, 2.0, leaf, 1)
	number(heart, 1.0, NEON[1])

# ---------------------------------------------------------------- the distance

const FAR_PODS := 11         # chunks each way that crown and pods are drawn from afar

# The whole tree in two batches, and the other giants of this forest.
func build_far() -> void:
	var limbs: Array = []
	var leaves: Array = []
	var pods: Array = []
	var stalks: Array = []
	var wood := Color(0.36, 0.21, 0.12)
	var green := Color(0.11, 0.3, 0.14)
	var none := Color(0, 0, 0, 0)
	for k in range(ceili(CHUNK.y / BOUGH_EVERY), int(TOP / BOUGH_EVERY) + 2):
		var b := bough(k)
		var out: Vector3 = b.out
		if absf(b.height - HOME_HEIGHT) < 11.0 and out.z > 0.8:
			continue
		var piece: float = b.length / 3.0
		for i in 3:
			var at: Vector3 = out * (TRUNK - 1.5 + piece * (i + 0.5)) + Vector3(0, b.height - 0.9 + i * 0.7, 0)
			var wide: float = snappedf(b.width * (1.0 - i * 0.22), 0.5)
			limbs.append(Far.item(at, Vector3(wide - 0.1, 1.7, snappedf(piece + 0.8, 0.5)), wood, b.angle))
		var tip: Vector3 = out * (TRUNK - 1.5 + b.length + b.leaf * 0.7) + Vector3(0, b.height + 0.7, 0)
		var radius := snappedf(b.leaf, 1.0)
		var rim: Color = NEON[b.rim] * 0.75 if k % 3 == 0 else none
		leaves.append(Far.item(tip, Vector3(radius * 1.97, 0.75, radius * 1.97), green, 0.0, rim))
	var rng := RandomNumberGenerator.new()
	for x in range(-FAR_PODS, FAR_PODS):
		for z in range(-FAR_PODS, FAR_PODS):
			var from_trunk := Vector2((x + 0.5) * CHUNK.x, (z + 0.5) * CHUNK.z).length()
			for y in range(1, int(TOP / CHUNK.y) + 1):
				var corner := Vector3(x, y, z) * CHUNK
				# The same seed and order as build_chunk and fill_chunk.
				if corner.y >= CROWN and from_trunk < 120.0:
					rng.seed = hash([SEED, x, y, z])
					for found in crown_leaves(corner, rng):
						var rim: Color = NEON[0] * 0.75 if found.rim >= 0 else none
						leaves.append(Far.item(found.at, Vector3(found.radius * 1.97, 0.95, found.radius * 1.97), green, 0.0, rim))
				elif from_trunk > REACH:
					rng.seed = hash([SEED, x, y, z])
					var found := pod(corner, rng)
					if not found.is_empty():
						pods.append(Far.item(found.at, Vector3(5.8, 1.9, 5.8), wood * 0.7, 0.0, NEON[found.rim] * 0.45))
						stalks.append(Far.lamp(found.at + Vector3(0, -2.6, 0), Vector3(0.5, 3.2, 0.5), Color(0.06, 0.4, 0.27)))
	Far.fill(Far.batch(self, Far.box(), far_material), limbs)
	Far.fill(Far.batch(self, Far.drum(), far_material), leaves)
	# Fewer sides: there are thousands of these.
	Far.fill(Far.batch(self, Far.drum(6), far_material), pods)
	Far.fill(Far.batch(self, Far.box(), far_material), stalks)
	_build_forest()
	_build_roots()

func _ball(radius: float, height: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 7
	return mesh

func _taper(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 9
	mesh.rings = 1
	return mesh

# Other trees as big as this one, standing out of the cloud on the horizon.
func _build_forest() -> void:
	var skin := matte(Color(0.14, 0.12, 0.11))
	var canopy := matte(Color(0.07, 0.2, 0.11))
	# angle, distance, height, trunk radius.
	var trees := [[0.4, 1150.0, 1060.0, 34.0], [1.5, 1500.0, 1300.0, 46.0], [2.55, 900.0, 800.0, 24.0],
		[3.4, 1700.0, 1450.0, 55.0], [4.55, 1050.0, 940.0, 30.0], [5.6, 1400.0, 700.0, 36.0]]
	for i in trees.size():
		var angle: float = trees[i][0]
		var foot: Vector3 = Vector3(sin(angle), 0, cos(angle)) * trees[i][1]
		var height: float = trees[i][2]
		var thick: float = trees[i][3]
		decoration(self, foot + Vector3(0, height * 0.5, 0), _taper(thick * 0.55, thick, height), skin)
		for tier in 3:
			var wide: float = thick * [6.5, 5.0, 3.0][tier]
			var at := foot + Vector3(sin(tier * 2.4 + i) * thick, height * [0.8, 0.9, 1.0][tier], cos(tier * 2.4 + i) * thick)
			decoration(self, at, _ball(wide, wide * 0.42), canopy)
			# Lamps hanging under the canopy.
			for j in 7:
				var turn := j * TAU / 7.0 + tier + i
				var long: float = 25.0 + (j * 37 + i * 13) % 50
				var hang := at + Vector3(sin(turn), 0, cos(turn)) * wide * 0.75
				decoration(self, hang + Vector3(0, -wide * 0.1 - long * 0.5, 0), box_mesh(Vector3(1.0, long, 1.0)), skin)
				decoration(self, hang + Vector3(0, -wide * 0.1 - long, 0), box_mesh(Vector3(5, 8, 5)), rims[1] if j % 2 else sap)
		for j in 3:
			decoration(self, foot + Vector3(sin(j * 2.1), 0, cos(j * 2.1)) * thick * 0.8 + Vector3(0, height * 0.35, 0), box_mesh(Vector3(2.0, height * 0.7, 2.0)), sap)

# This tree's own roots, arching out into the cloud far below.
func _build_roots() -> void:
	for i in 7:
		var angle := i * TAU / 7.0 + 0.35
		var out := Vector3(sin(angle), 0, cos(angle))
		var reach := 260.0 + (i * 71) % 190
		var from := out * TRUNK * 0.8 + Vector3(0, 470, 0)
		var last := from
		for step in range(1, 8):
			var s := step / 7.0
			var at := from + out * reach * s + Vector3(0, sin(s * PI) * (45.0 + (i * 29) % 60) - 300.0 * s * s, 0)
			var span := at - last
			var length := span.length()
			var root := decoration(self, (at + last) * 0.5, _taper(11.0 * (1.0 - s * 0.7), 11.0 * (1.1 - s * 0.7), length + 4.0), bark)
			root.basis = Basis(Quaternion(Vector3.UP, span / length))
			if step % 2 == 0:
				decoration(self, at + Vector3(0, 12.0 * (1.0 - s * 0.7), 0), box_mesh(Vector3.ONE * 4.0), sap)
			last = at

# ---------------------------------------------------------------- the way to the moon

# Up the sap to the crown, then on the winds the tree breathes out.
func build_route() -> void:
	var heart := Vector3(0, TOP + 2.0, 0)
	var seeds := [Vector3(-120, 1050, 150), Vector3(-260, 1270, 430)]
	for i in seeds.size():
		var at: Vector3 = seeds[i]
		var seed_deck := disc(self, at + Vector3(0, -1.0, 0), 15.0, 2.0, bark, 1 + i * 2)
		number(seed_deck, 1.0, NEON[1], Vector3(0, 0, 8))
		# Wings of the seed.
		for side in [-1.0, 1.0]:
			var wing := block(self, at + Vector3(side * 24, 1.5, side * 6), Vector3(22, 0.6, 8), leaf, 0, side * 0.3)
			wing.rotation.z = side * 0.12
		decoration(self, at + Vector3(0, -16, 0), box_mesh(Vector3(1.2, 28, 1.2)), sap)
		decoration(self, at + Vector3(0, -31, 0), _ball(3.5, 7.0), rims[1])
		block(self, at + Vector3(6, 1.5, 9), Vector3(5, 3, 2), bark)
	var jade := Color(0.1, 0.95, 0.6)
	var violet := Color(0.7, 0.2, 1.0)
	route.add("SAP CURRENT", home + Vector3(-8, 0, 3), Vector3(-10, TOP + 2.0, 33), jade, 45.0, 0.0, 2.0)
	route.add("SPORE WIND I", heart + Vector3(-20, 0, 18), seeds[0] + Vector3(8, 0, -4), violet, 52.0, 25.0, 7.0)
	route.add("SPORE WIND II", seeds[0] + Vector3(-8, 0, 4), seeds[1] + Vector3(8, 0, -4), violet, 52.0, 25.0, 7.0)
	route.add("SPORE WIND III", seeds[1] + Vector3(-8, 0, 4), Moon.on(moon, 55, -70), violet, 52.0, 45.0, 7.0)
	route.add("ROOT CURRENT HOME", Moon.on(moon, 40, -84), home + Vector3(6, 0, 4), jade, 120.0, 90.0, 4.0)

# The tree's own seedling, already taller than a church.
func build_moon_landmark() -> void:
	var foot := Moon.on(moon, -10, 8)
	var pale := matte(Color(0.55, 0.5, 0.42))
	disc(self, foot + Vector3(0, 26, 0), 4.0, 58.0, pale)
	for i in 6:
		var angle := i * TWIST
		var out := Vector3(sin(angle), 0, cos(angle))
		var height := 18.0 + i * 7.0
		block(self, foot + out * 11.0 + Vector3(0, height, 0), Vector3(1.6, 2.2, 18.0), pale, -1, angle)
		disc(self, foot + out * 23.0 + Vector3(0, height + 0.6, 0), 6.0, 0.8, leaf, i % 4)
	decoration(self, foot + Vector3(0, 62, 0), _ball(7.0, 14.0), rims[1])
	decoration(self, foot + Vector3(0, 62, 0), _ball(3.0, 36.0), sap)
