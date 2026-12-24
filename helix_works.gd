extends RefCounted
# Helix Station's inside: the helix itself (a double stair of stone and candles turning round the axis
# of the pit, from the hall to the vault), and one use and one light for each storey, so you can tell
# which one you are on. Hall: ember. Ring: a gallery of the dead. Gallery: the engine that turns the
# helix. Balcony: cold. Pit: sick green. extra_levels.build_station calls build().

const Yard := preload("res://yard_kit.gd")

const STONE := Color(0.50, 0.47, 0.54)
const BONE := Color(0.78, 0.72, 0.60)
const BRONZE := Color(0.46, 0.31, 0.15)
const FLAME := Color(1.0, 0.62, 0.26)
const RING := 6.0
const GALLERY := 10.0
const BALCONY := 14.0
const PIT := -9.4

static func build(root: Node3D) -> void:
	var k := Yard.new(root, 837, 0.9)
	# Warm from below, cold from above: the undersides of a storey belong to the one beneath it.
	Yard.bounce(root, Vector3(62, 25, 0), Color(1.0, 0.62, 0.36), 0.75)
	Yard.bounce(root, Vector3(-58, -140, 0), Color(0.62, 0.66, 1.0), 0.85)
	Yard.bounce(root, Vector3(-20, 40, 0), Color(0.80, 0.66, 0.95), 0.35)
	_helix(k)
	_pit(k)
	for out in 4:
		k.frame = Transform3D(Basis(Vector3.UP, out * PI * 0.5), Vector3.ZERO)   # +z towards one wall
		_tombs(k, out)
		_engine(k, out)
		_balcony(k, out)
	k.frame = Transform3D()
	_hall(k)
	k.commit()
	var turn := Turning.new()
	turn.name = "HelixEngine"
	root.add_child(turn)

static func _helix(k) -> void:
	# Two strands with treads between them, above the top deck and again between hall and deck.
	for part: Array in [[4.6, 12.9, 5.2, 0.55], [17.6, 29.6, 7.0, 1.2]]:
		var steps := int((part[1] - part[0]) / 0.42)
		for strand in 2:
			var last := Vector3.INF
			for i in steps + 1:
				var a := i * 0.21 + strand * PI
				var at := Vector3(cos(a) * part[2], lerpf(part[0], part[1], float(i) / steps), sin(a) * part[2])
				if last != Vector3.INF:
					k.tube("concrete", last, at, part[3] * 0.5, STONE, false, 8)
				k.box("concrete", at + Vector3.UP * 0.34, Vector3(1.5, 0.2, 0.8), STONE * 0.8, false, Vector3(0, -a, 0))
				if i % 3 == 0:
					k.drum("paint", at + Vector3.UP * 0.44, 0.09, 0.08, 0.34, BONE, false, 6)
					k.box("glow", at + Vector3.UP * 0.88, Vector3(0.09, 0.2, 0.09), FLAME, false, Vector3(0, a, 0))
				if i % 6 == 3 and strand == 0:
					k.tube("metal", at, Vector3(-at.x, at.y, -at.z), 0.07, BRONZE, false, 6)
				last = at

static func _pit(k) -> void:
	k.light(Vector3(-6, -1.5, 6), Vector3(-3, PIT, 2), 14.0, 7.0, Color(0.45, 1.0, 0.55), 62.0)
	k.light(Vector3(-6, -1.5, -3), Vector3(-2, PIT, -1), 14.0, 5.0, Color(0.45, 1.0, 0.55), 62.0)
	# Ossuary shelves in the west wall, and the plinth the prize stands on.
	for row in 3:
		k.box("concrete", Vector3(-8.35, PIT + 1.0 + row * 1.5, 2.5), Vector3(0.6, 0.16, 11.0), STONE * 0.8, false)
		for i in 14:
			k.drum("paint", Vector3(-8.3, PIT + 1.1 + row * 1.5, -2.4 + i * 0.75 + 0.1 * (row % 2)), 0.17, 0.2, 0.34, BONE * (0.8 + 0.06 * (i % 4)), false, 8)
			k.box("paint", Vector3(-8.1, PIT + 1.28 + row * 1.5, -2.4 + i * 0.75 + 0.1 * (row % 2)), Vector3(0.05, 0.08, 0.22), Yard.DARK * 0.3, false)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		k.drum("paint", Vector3(cos(a) * 1.7, PIT + 1.8, sin(a) * 1.7), 0.09, 0.07, 0.4, BONE, false, 6)
		k.box("glow", Vector3(cos(a) * 1.7, PIT + 2.3, sin(a) * 1.7), Vector3(0.09, 0.2, 0.09), Color(0.5, 1.0, 0.6), false)

# The ring: tombs stand against the outer wall, clear of the flights and of the pads' landings.
static func _tombs(k, out: int) -> void:
	for u: float in [-43.0, -32.0, -9.0, 9.0, 32.0, 43.0]:
		k.box("concrete", Vector3(u, RING + 1.9, 59.35), Vector3(3.4, 3.8, 0.5), STONE * 0.62, false)
		for s in [-1.0, 1.0]:
			k.box("concrete", Vector3(u + s * 1.75, RING + 2.0, 59.1), Vector3(0.45, 4.0, 1.0), STONE, false)
		k.box("concrete", Vector3(u, RING + 4.15, 59.0), Vector3(4.6, 0.4, 1.3), STONE)
		k.box("concrete", Vector3(u, RING + 0.5, 58.75), Vector3(2.7, 1.0, 1.1), STONE * 0.85)
		if (int(absf(u)) + out) % 3 == 0:
			# This one has been opened.
			k.box("concrete", Vector3(u + 0.5, RING + 1.12, 58.45), Vector3(2.6, 0.2, 1.1), STONE * 0.9, false, Vector3(0.25, 0.2, 0.0))
			k.box("paint", Vector3(u, RING + 1.01, 58.8), Vector3(2.3, 0.03, 0.8), Color(0.02, 0.02, 0.02), false)
		else:
			k.box("concrete", Vector3(u, RING + 1.1, 58.75), Vector3(2.9, 0.2, 1.25), STONE * 0.95, false)
			k.box("concrete", Vector3(u, RING + 1.3, 58.8), Vector3(1.9, 0.26, 0.45), BONE * 0.7, false)
			k.drum("paint", Vector3(u - 1.1, RING + 1.2, 58.8), 0.2, 0.18, 0.3, BONE * 0.8, false, 8)
		for s in [-1.0, 1.0]:
			k.box("glow", Vector3(u + s * 1.75, RING + 2.5, 58.5), Vector3(0.1, 0.24, 0.1), FLAME, false)
			k.box("metal", Vector3(u + s * 1.75, RING + 2.3, 58.52), Vector3(0.26, 0.12, 0.26), BRONZE, false)
	for u: float in [-37.5, 37.5]:
		k.light(Vector3(u, RING + 3.6, 53.5), Vector3(u, RING + 0.5, 59), 11.0, 5.0, FLAME, 66.0)

# The gallery: the shafting that turns the helix runs all the way round, driven from two engines.
static func _engine(k, out: int) -> void:
	for u: float in [-33.0, -23.0, 23.0, 33.0]:
		k.box("plate", Vector3(u, GALLERY + 0.9, 46.9), Vector3(0.6, 1.8, 0.9), BRONZE * 0.8)
	k.tube("metal", Vector3(-46.9, GALLERY + 1.6, 46.9), Vector3(46.9, GALLERY + 1.6, 46.9), 0.16, Yard.STEEL, false, 10)
	if out % 2 == 0:
		k.box("plate", Vector3(28, GALLERY + 0.8, 46.4), Vector3(5.0, 1.6, 1.8), Color(0.26, 0.28, 0.27))
		for i in 3:
			k.drum("metal", Vector3(26.4 + i * 1.6, GALLERY + 1.6, 46.4), 0.5, 0.5, 1.1, BRONZE, false, 14)
			k.tube("metal", Vector3(26.4 + i * 1.6, GALLERY + 2.7, 46.4), Vector3(26.4 + i * 1.6, GALLERY + 3.9, 46.4), 0.12, Yard.STEEL, false, 8)
		k.sign_board("DO NOT STOP", Vector3(28, GALLERY + 0.9, 45.46), PI, 0.36, BONE, Yard.DARK)
	else:
		# The long bench of drawers: every name that was ever brought down here.
		k.box("paint", Vector3(28, GALLERY + 1.2, 47.2), Vector3(8.0, 2.4, 0.9), Color(0.24, 0.15, 0.09))
		for i in 16:
			for j in 5:
				k.box("paint", Vector3(24.25 + i * 0.5, GALLERY + 0.3 + j * 0.45, 46.72), Vector3(0.42, 0.36, 0.04), Color(0.36, 0.23, 0.13) * (0.85 + 0.05 * ((i * 3 + j) % 5)), false)
	k.light(Vector3(28, GALLERY + 3.3, 42), Vector3(28, GALLERY + 0.5, 47), 10.0, 5.0, Color(1.0, 0.78, 0.50), 66.0)

static func _balcony(k, out: int) -> void:
	# Cold lancets of light on the wall above, and a parapet broken where the bridges land.
	for s in [-1.0, 1.0]:
		for i in 3:
			var u: float = s * (10.0 + i * 5.5)
			k.box("concrete", Vector3(u, BALCONY + 0.45, 33.7), Vector3(3.6, 0.9, 0.35), STONE * 0.85)
		for i in 4:
			var u: float = s * (14.0 + i * 9.0)
			k.box("concrete", Vector3(u, 21.5, 59.3), Vector3(3.6, 9.0, 0.3), STONE * 0.7, false)
			for w in [-0.75, 0.75]:
				k.box("glow", Vector3(u + w, 21.3, 59.1), Vector3(0.5, 7.0, 0.1), Color(0.34, 0.42, 0.80), false)
			k.box("concrete", Vector3(u, 17.0, 58.9), Vector3(4.2, 0.4, 0.9), STONE, false)
	if out % 2 == 1:
		k.box("plate", Vector3(20.0, BALCONY + 0.55, 32.6), Vector3(1.8, 1.1, 1.0), BRONZE)

static func _hall(k) -> void:
	# Pews turned over round the circle, a font, and the bell that came down.
	for i in 5:
		var a := 2.3 + i * 1.02
		k.at(cos(a) * 17.0, 0, -28.0 + sin(a) * 9.0, a)
		k.box("paint", Vector3(0, 0.45, 0), Vector3(3.6, 0.1, 0.6), Color(0.25, 0.15, 0.09))
		k.box("paint", Vector3(0, 0.8, -0.3), Vector3(3.6, 0.9, 0.08), Color(0.22, 0.13, 0.08))
		for s in [-1.7, 1.7]:
			k.box("paint", Vector3(s, 0.45, -0.05), Vector3(0.1, 0.9, 0.7), Color(0.18, 0.11, 0.07), false)
	k.at(-24, 0, -34, 0.0)
	k.drum("concrete", Vector3.ZERO, 1.1, 0.5, 0.7, STONE, true, 12)
	k.drum("concrete", Vector3(0, 0.7, 0), 0.6, 1.4, 0.6, STONE, true, 12, Color(0.02, 0.02, 0.03))
	k.at(27, 0, 31, 0.4)
	k.drum("metal", Vector3.ZERO, 2.4, 2.1, 0.5, BRONZE, true, 20)
	k.drum("metal", Vector3(0, 0.5, 0), 2.1, 1.3, 2.2, BRONZE * 0.95, true, 20)
	k.drum("metal", Vector3(0, 2.7, 0), 1.3, 0.3, 0.5, BRONZE * 0.8, false, 20)
	for i in 3:
		k.box("concrete", Vector3(-3.0 + i * 0.9, 0.2, 2.4 - i * 0.5), Vector3(0.9, 0.4, 0.6), STONE * 0.8, false, Vector3(0.1, i * 1.3, 0.2))
	k.at(0, 0, 0)

# Two great wheels on the gallery, and the low sound of them.
class Turning extends Node3D:
	var wheels: Array[Node3D] = []

	func _ready() -> void:
		var kit = load("res://yard_kit.gd")
		for s in [-1.0, 1.0]:
			var wheel := Node3D.new()
			add_child(wheel)
			wheel.position = Vector3(s * 47.0, 13.4, 0)
			var w = kit.new(wheel, 5, 0.9)
			for i in 20:
				var a := TAU * i / 20.0
				var b := TAU * (i + 1) / 20.0
				w.tube("metal", Vector3(0, cos(a), sin(a)) * 3.0, Vector3(0, cos(b), sin(b)) * 3.0, 0.2, BRONZE, false, 6)
				w.box("metal", Vector3(0, cos(a), sin(a)) * 3.3, Vector3(0.5, 0.4, 0.3), BRONZE * 0.8, false, Vector3(a, 0, 0))
				if i % 4 == 0:
					w.tube("metal", Vector3.ZERO, Vector3(0, cos(a), sin(a)) * 3.0, 0.12, BRONZE * 0.7, false, 6)
			w.tube("metal", Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), 0.5, Yard.STEEL, false, 12)
			w.commit()
			wheels.append(wheel)

	func _process(delta: float) -> void:
		for wheel in wheels:
			wheel.rotate_x(delta * 0.35)
