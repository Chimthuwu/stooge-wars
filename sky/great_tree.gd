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
		for i in 3:
			var at := corner + Vector3(rng.randf_range(4, CHUNK.x - 4), rng.randf_range(0, CHUNK.y), rng.randf_range(4, CHUNK.z - 4))
			if Vector2(at.x, at.z).length() > TRUNK + 9.0:
				disc(root, at, [6.0, 8.0, 11.0][rng.randi_range(0, 2)], 1.0, leaf, -1 if rng.randf() < 0.6 else 0)
	elif from_trunk > REACH and rng.randf() < 0.3:
		# Seed pods, drifting out past the branches.
		var at := corner + Vector3(rng.randf_range(8, CHUNK.x - 8), rng.randf_range(2, CHUNK.y - 2), rng.randf_range(8, CHUNK.z - 8))
		var pod := disc(root, at, 3.0, 2.0, bark, rng.randi_range(0, 3))
		number(pod, 1.0, NEON[1])
		decoration(pod, Vector3(0, -2.6, 0), box_mesh(Vector3(0.5, 3.2, 0.5)), sap)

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
