extends RefCounted
# The worship in Journey: what was done here, and to whom. Static builders that write into a sculpt
# (sky/sculpt.gd) drawn with the gore's own material (sky/hell_gore.gd), so all of it is one mesh per room:
#   seal         an inverted pentagram in its double ring, cut or painted on a floor
#   man          a flayed body from a handful of joints; every other piece with a person in it uses it
#   crucified    an inverted cross with a man nailed to it head down
#   hanged       a man hung by the ankles on a chain, opened
#   idol         the goat: enthroned, winged, one hand up and one down, a bowl in its lap
#   sacrifice    an altar with someone on it, ribs spread
#   words        writing in blood, in strokes, for walls

const Gore = preload("res://sky/hell_gore.gd")

const SKIN := Color(0.34, 0.2, 0.16, 0.95)
const RAW := Color(0.36, 0.055, 0.05, 0.62)
const DARK := Color(0.012, 0.008, 0.008, 1.0)
const WOOD := Color(0.07, 0.05, 0.04, 1.0)
const BLACK_STONE := Color(0.06, 0.052, 0.055, 0.8)
const FRESH := Color(0.3, 0.018, 0.02, 0.6)
const SETTLED := Color(0.16, 0.016, 0.018, 0.8)
const OLD := Color(0.075, 0.016, 0.014, 0.95)
const EMBER := Color(1.0, 0.2, 0.03, 0.0)

# Blood down a wall: many thin threads of unlike length, close together, a few still wet.
static func runs(sc, top: Vector3, along: Vector3, out: Vector3, wide: float, length: float, count: int) -> void:
	for i in count:
		var u: float = (i + 0.8 * Gore._r(sc, i, 2.0)) / count - 0.5
		var l: float = length * pow(Gore._r(sc, i, 5.0), 1.6) + length * 0.08
		var w: float = 0.012 + 0.03 * Gore._r(sc, i, 8.0)
		var a: Vector3 = top + along * u * wide + out * 0.02
		var b: Vector3 = a + Vector3.DOWN * l + along * 0.03 * (Gore._r(sc, i, 9.0) - 0.5)
		_line(sc, a, b, along, w * 2.0, FRESH if i % 4 == 0 else SETTLED)
		sc.blob(b, Vector3(w * 1.3, w * 2.2, w * 0.5), FRESH if i % 4 == 0 else SETTLED, 0.0, 2, 5)

# Something wet dragged along `points`: streaks, breaks, and hand-marks beside it, never a ribbon.
static func smear(sc, points: Array, width: float) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var side := (b - a).cross(Vector3.UP).normalized()
		var count := int(a.distance_to(b) * 7.0)
		for k in count:
			var u: float = (k + Gore._r(sc, k, i)) / count
			var off: float = (Gore._r(sc, k, i + 3.0) - 0.5) * 2.0
			var p := a.lerp(b, u) + side * off * width + Vector3.UP * (0.012 + 0.003 * (k % 3))
			var l := (b - a).normalized() * (0.25 + 0.7 * Gore._r(sc, k, i + 6.0))
			_line(sc, p - l, p + l + side * 0.05 * off, side, width * (0.1 + 0.3 * Gore._r(sc, k, i + 9.0)) * (1.1 - absf(off)), FRESH if k % 5 == 0 else (SETTLED if k % 2 else OLD))

static func _line(sc, a: Vector3, b: Vector3, across: Vector3, width: float, colour: Color) -> void:
	var w := across.normalized() * width * 0.5
	sc.sheet(a - w, [a + w, b + w * 0.8, b - w * 0.8], colour, 0.002)

# `point` is where the single (lower) point of the star lies: the side it is read from.
static func seal(sc, at: Vector3, radius: float, point: Vector3, colour: Color, width := 0.16) -> void:
	var start := atan2(point.z, point.x)
	var tips: Array = []
	for i in 5:
		var a := start + i * TAU / 5.0
		tips.append(at + Vector3(cos(a), 0, sin(a)) * radius)
	for i in 5:
		var a: Vector3 = tips[i]
		var b: Vector3 = tips[(i + 2) % 5]
		_line(sc, a, b, (b - a).cross(Vector3.UP), width, colour)
	for ring in [1.0, 1.2]:
		for k in 40:
			var a := k * TAU / 40.0
			var b := (k + 1) * TAU / 40.0
			var p: Vector3 = at + Vector3(cos(a), 0, sin(a)) * radius * ring
			var q: Vector3 = at + Vector3(cos(b), 0, sin(b)) * radius * ring
			_line(sc, p, q, p - at, width * 0.8, colour)
	# Between the rings: marks that look like letters and are not.
	for k in 15:
		var a := start + (k + 0.5) * TAU / 15.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP)
		var p := at + out * radius * 1.1
		var r := radius * 0.06
		match k % 5:
			0:
				_line(sc, p - out * r, p + out * r, side, width * 0.4, colour)
				_line(sc, p - side * r + out * r * 0.4, p + side * r + out * r * 0.4, out, width * 0.4, colour)
			1:
				_line(sc, p - out * r - side * r, p + out * r, side, width * 0.4, colour)
				_line(sc, p - out * r + side * r, p + out * r, side, width * 0.4, colour)
			2:
				_line(sc, p - out * r, p + out * r, side, width * 0.4, colour)
				_line(sc, p + out * r, p + side * r, side, width * 0.4, colour)
			3:
				_line(sc, p - side * r, p + side * r, out, width * 0.4, colour)
				_line(sc, p - side * r + out * r, p + side * r - out * r, out, width * 0.4, colour)
			_:
				_line(sc, p - out * r - side * r, p + out * r + side * r, side, width * 0.4, colour)

# Joints in the body's own space (y up the spine, +z its front): head, neck, hip, hands, elbows, feet, knees.
static func man(sc, frame: Transform3D, pose: Dictionary, opened := true, salt := 1.0) -> void:
	var f := func(p: Vector3) -> Vector3: return frame * p
	var neck: Vector3 = pose.get("neck", Vector3(0, 1.45, 0))
	var hip: Vector3 = pose.get("hip", Vector3(0, 0.92, 0))
	var head: Vector3 = pose.get("head", Vector3(0, 1.64, 0.04))
	var chest := neck.lerp(hip, 0.34) + Vector3(0, 0, 0.03)
	var waist := neck.lerp(hip, 0.72)
	sc.tube([[f.call(neck), 0.07, 0.07, SKIN], [f.call(neck.lerp(chest, 0.45)), 0.2, 0.12, SKIN], [f.call(chest), 0.19, 0.14, RAW], [f.call(waist), 0.13, 0.095, RAW], [f.call(hip), 0.17, 0.12, SKIN], [f.call(hip + (hip - waist) * 0.5), 0.1, 0.08, SKIN]], SKIN, 8, 0.12)
	sc.tube([[f.call(neck), 0.055, 0.055], [f.call(head - (head - neck) * 0.4), 0.05, 0.05]], RAW, 6, 0.1)
	sc.blob(f.call(head), Vector3(0.095, 0.125, 0.11), SKIN, 0.1, 5, 8, frame.basis.get_euler())
	# A mouth open further than it goes, and no eyes.
	sc.blob(f.call(head + Vector3(0, -0.06, 0.095)), Vector3(0.045, 0.065, 0.03), DARK, 0.05, 3, 6, frame.basis.get_euler())
	for s in [-1.0, 1.0]:
		sc.blob(f.call(head + Vector3(s * 0.04, 0.03, 0.09)), Vector3(0.026, 0.026, 0.025), DARK, 0.0, 2, 5)
		sc.tube([[f.call(head + Vector3(s * 0.04, 0.02, 0.112)), 0.01, 0.006], [f.call(head + Vector3(s * 0.045, -0.06, 0.115)), 0.008, 0.005], [f.call(head + Vector3(s * 0.04, -0.12, 0.09)), 0.0, 0.0]], FRESH, 3, 0.0)
		var tag := "l" if s < 0.0 else "r"
		var shoulder := neck + Vector3(s * 0.19, -0.05, 0)
		var elbow: Vector3 = pose.get("elbow_" + tag, shoulder + Vector3(s * 0.08, -0.3, 0))
		var hand: Vector3 = pose.get("hand_" + tag, elbow + Vector3(s * 0.02, -0.28, 0.04))
		sc.tube([[f.call(shoulder), 0.065, 0.065, SKIN], [f.call(shoulder.lerp(elbow, 0.5)), 0.052, 0.052, RAW], [f.call(elbow), 0.04, 0.04, SKIN], [f.call(elbow.lerp(hand, 0.4)), 0.04, 0.04, RAW], [f.call(hand), 0.025, 0.025, SKIN]], SKIN, 6, 0.12)
		for k in 4:
			var reach := (hand - elbow).normalized() * 0.11 + Vector3((k - 1.5) * 0.022, 0, 0.03)
			sc.spike(f.call(hand), frame.basis * reach, 0.013, SKIN, Vector3.ZERO, 3)
		var root := hip + Vector3(s * 0.09, -0.04, 0)
		var knee: Vector3 = pose.get("knee_" + tag, root + Vector3(s * 0.02, -0.42, 0.03))
		var foot: Vector3 = pose.get("foot_" + tag, knee + Vector3(0, -0.42, -0.02))
		sc.tube([[f.call(root), 0.09, 0.09, SKIN], [f.call(root.lerp(knee, 0.5)), 0.075, 0.075, RAW], [f.call(knee), 0.05, 0.05, SKIN], [f.call(knee.lerp(foot, 0.4)), 0.052, 0.052, RAW], [f.call(foot), 0.032, 0.032, SKIN]], SKIN, 6, 0.12)
		sc.tube([[f.call(foot), 0.035, 0.035], [f.call(foot + Vector3(0, -0.04, 0.13)), 0.03, 0.02], [f.call(foot + Vector3(0, -0.05, 0.19)), 0.0, 0.0]], SKIN, 5, 0.05)
		if opened:     # ribs, prised out from the breastbone
			for k in 5:
				var at := neck.lerp(hip, 0.2 + k * 0.085) + Vector3(s * 0.05, 0, 0.12)
				sc.tube([[f.call(at + Vector3(s * 0.07, 0, -0.03)), 0.014, 0.014], [f.call(at + Vector3(s * 0.13, 0.01, 0.07)), 0.012, 0.012], [f.call(at + Vector3(s * (0.1 + 0.02 * k), 0.02, 0.17)), 0.0, 0.0]], Gore.BONE, 4, 0.05)
	if opened:
		sc.blob(f.call(neck.lerp(hip, 0.42) + Vector3(0, 0, 0.11)), Vector3(0.085, 0.2, 0.05), DARK, 0.1, 4, 7, frame.basis.get_euler())
		# What was in there hangs out of it, down, whichever way down is.
		var from: Vector3 = f.call(neck.lerp(hip, 0.62) + Vector3(0, 0, 0.14))
		for k in 3:
			var swing := Vector3(sin(salt + k * 2.1), 0, cos(salt + k * 1.7)) * 0.09
			var l := 0.32 + 0.24 * k
			sc.tube([[from, 0.035, 0.035], [from + swing + Vector3.DOWN * l * 0.3, 0.04, 0.04], [from - swing + Vector3.DOWN * l * 0.6, 0.034, 0.034], [from + swing * 1.4 + Vector3.DOWN * l, 0.028, 0.028], [from + swing * 0.5 + Vector3.DOWN * l * 0.85, 0.0, 0.0]], FRESH, 5, 0.18)

# `at` the foot of the cross, `out` the way the man on it faces.
static func crucified(sc, at: Vector3, out: Vector3, tall := 2.9, salt := 1.0, pooled := true) -> void:
	var side := Vector3.UP.cross(out).normalized()
	var turn := atan2(out.x, out.z)
	sc.plate(at + Vector3.UP * tall * 0.5, Vector3(0.2, tall, 0.16), WOOD, 0.05, Vector3(0, turn, 0))
	sc.plate(at + Vector3.UP * tall * 0.33, Vector3(1.85, 0.2, 0.15), WOOD, 0.05, Vector3(0, turn, 0))
	# Head down: the body's up is the world's down.
	var frame := Transform3D(Basis(-side, Vector3.DOWN, out), at + out * 0.2 + Vector3.UP * (tall + 0.02 - 0.12))
	man(sc, frame, {"neck": Vector3(0, 1.5, 0), "hip": Vector3(0.02, 0.96, 0.0), "head": Vector3(0.05, 1.7, 0.09),
		"elbow_l": Vector3(-0.46, 1.62, 0), "hand_l": Vector3(-0.8, 1.79, -0.03), "elbow_r": Vector3(0.46, 1.64, 0), "hand_r": Vector3(0.8, 1.79, -0.03),
		"knee_l": Vector3(-0.07, 0.52, 0.09), "foot_l": Vector3(-0.03, 0.12, 0.0), "knee_r": Vector3(0.09, 0.54, 0.07), "foot_r": Vector3(0.04, 0.1, 0.02)}, true, salt)
	for p in [Vector3(-0.8, tall * 0.33, 0.1), Vector3(0.8, tall * 0.33, 0.1), Vector3(0, tall - 0.25, 0.14)]:
		sc.spike(at + side * p.x + Vector3.UP * p.y + out * (p.z + 0.22), -out * 0.3, 0.035, Gore.IRON, Vector3.ZERO, 5)
	for i in 5:
		var x := (i - 2) * 0.17
		var y: float = tall * (0.3 - 0.05 * absf(i - 2))
		sc.tube([[at + side * x + Vector3.UP * y + out * 0.1, 0.03, 0.01], [at + side * x + Vector3.UP * y * 0.4 + out * 0.1, 0.02, 0.01], [at + side * x + Vector3.UP * 0.02 + out * 0.1, 0.035, 0.01]], SETTLED, 4, 0.2)
	if pooled:
		Gore.pool(sc, at + out * 0.45 + Vector3.UP * 0.01, 0.75)

# Hung by the ankles at `hook`, `drop` of chain above the feet.
static func hanged(sc, hook: Vector3, drop: float, turn: float, salt := 1.0) -> void:
	var feet := hook + Vector3.DOWN * drop
	var links := int(drop / 0.2)
	for k in links:
		var p := hook + Vector3.DOWN * (k + 0.5) * drop / links
		var w := (Vector3.RIGHT if k % 2 else Vector3.BACK) * 0.06
		sc.tube([[p + Vector3.UP * 0.12, 0.018, 0.018], [p + w, 0.018, 0.018], [p + Vector3.DOWN * 0.12, 0.018, 0.018], [p - w, 0.018, 0.018], [p + Vector3.UP * 0.12, 0.018, 0.018]], Gore.IRON, 3, 0.0)
	var frame := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, PI), feet + Vector3.UP * 0.08)
	man(sc, frame, {"elbow_l": Vector3(-0.27, 1.72, 0.05), "hand_l": Vector3(-0.2, 2.02, 0.12), "elbow_r": Vector3(0.25, 1.75, 0.08), "hand_r": Vector3(0.24, 2.06, 0.02),
		"head": Vector3(0.03, 1.66, 0.07), "knee_l": Vector3(-0.07, 0.48, 0.02), "foot_l": Vector3(-0.03, 0.08, 0), "knee_r": Vector3(0.14, 0.5, 0.1), "foot_r": Vector3(0.04, 0.08, 0)}, true, salt)

# The goat. `at` the middle of its plinth, `out` the way it faces. About 4.4 m to the horn tips.
static func idol(sc, at: Vector3, out: Vector3) -> void:
	var turn := atan2(out.x, out.z)
	var basis := Basis(Vector3.UP, turn)
	var f := func(x: float, y: float, z: float) -> Vector3: return at + basis * Vector3(x, y, z)
	var face := Vector3(0, turn, 0)
	var s1 := BLACK_STONE
	var s2 := Color(0.095, 0.08, 0.082, 0.8)
	sc.plate(f.call(0, 0.22, 0.1), Vector3(2.6, 0.45, 2.4), s1, 0.02, face)
	sc.plate(f.call(0, 0.85, -0.35), Vector3(1.9, 0.9, 1.2), s1, 0.02, face)
	sc.plate(f.call(0, 2.0, -0.95), Vector3(1.8, 2.7, 0.25), s1, 0.03, face)
	# Torso, breast of a woman and belly of a man, as it is always drawn; here only a ribbed trunk.
	sc.tube([[f.call(0, 1.25, -0.25), 0.5, 0.42], [f.call(0, 1.7, -0.3), 0.4, 0.3], [f.call(0, 2.2, -0.28), 0.5, 0.34], [f.call(0, 2.5, -0.3), 0.6, 0.3], [f.call(0, 2.72, -0.28), 0.24, 0.22], [f.call(0, 2.9, -0.2), 0.2, 0.22]], s2, 9, 0.04)
	for s in [-1.0, 1.0]:
		for k in 4:
			sc.tube([[f.call(s * 0.05, 2.3 - k * 0.13, 0.07), 0.03, 0.03], [f.call(s * 0.3, 2.34 - k * 0.13, -0.02), 0.035, 0.035], [f.call(s * 0.46, 2.3 - k * 0.13, -0.25), 0.02, 0.02]], s2, 4, 0.0)
		# Goat's legs, crossed at the hoof.
		sc.tube([[f.call(s * 0.3, 1.25, -0.1), 0.27, 0.25], [f.call(s * 0.62, 1.42, 0.6), 0.2, 0.2], [f.call(s * 0.42, 0.95, 0.82), 0.14, 0.14], [f.call(-s * 0.12, 0.66, 0.98), 0.1, 0.1]], s2, 7, 0.1)
		sc.spike(f.call(-s * 0.12, 0.68, 0.96), basis * Vector3(-s * 0.1, -0.22, 0.22), 0.15, DARK, Vector3.ZERO, 5)
		# Wings, half shut, up behind the throne.
		for k in 5:
			var tip := Vector3(s * (1.0 + 0.28 * k), 4.1 - 0.62 * k, -0.95)
			sc.sheet(f.call(s * 0.45, 2.5, -0.75), [f.call(tip.x, tip.y, tip.z), f.call(tip.x + s * 0.12, tip.y - 0.66, tip.z + 0.06)], s1, 0.05)
			sc.tube([[f.call(s * 0.45, 2.5, -0.72), 0.07, 0.07], [f.call(tip.x * 0.7, lerpf(2.6, tip.y, 0.7), -0.86), 0.05, 0.05], [f.call(tip.x, tip.y, tip.z), 0.0, 0.0]], s2, 4, 0.0)
		# The long face: ears out flat, horns that go up and back and out.
		sc.tube([[f.call(s * 0.16, 3.28, -0.1), 0.06, 0.05], [f.call(s * 0.42, 3.2, -0.08), 0.1, 0.03], [f.call(s * 0.66, 3.08, -0.02), 0.0, 0.0]], s2, 5, 0.05)
		sc.tube([[f.call(s * 0.1, 3.38, -0.12), 0.1, 0.1], [f.call(s * 0.26, 3.72, -0.26), 0.09, 0.09], [f.call(s * 0.5, 4.0, -0.34), 0.07, 0.07], [f.call(s * 0.76, 4.2, -0.26), 0.045, 0.045], [f.call(s * 0.9, 4.42, -0.1), 0.0, 0.0]], Gore.BONE, 7, 0.1)
		sc.blob(f.call(s * 0.115, 3.2, 0.1), Vector3(0.05, 0.035, 0.04), EMBER, 0.0, 3, 6)
	sc.tube([[f.call(0, 3.42, -0.22), 0.12, 0.12], [f.call(0, 3.3, -0.04), 0.2, 0.19], [f.call(0, 3.08, 0.16), 0.15, 0.15], [f.call(0, 2.84, 0.32), 0.1, 0.1], [f.call(0, 2.76, 0.36), 0.05, 0.04]], s2, 8, 0.05)
	sc.tube([[f.call(0, 2.8, 0.26), 0.07, 0.05], [f.call(0, 2.5, 0.24), 0.04, 0.03], [f.call(0, 2.36, 0.2), 0.0, 0.0]], s2, 5, 0.1)   # the beard
	# One arm up, one arm down; two fingers each.
	for s in [-1.0, 1.0]:
		var hand: Vector3 = Vector3(0.86, 3.25, 0.1) if s > 0.0 else Vector3(-0.98, 1.55, 0.62)
		var elbow: Vector3 = Vector3(0.95, 2.45, 0.02) if s > 0.0 else Vector3(-0.85, 2.02, 0.0)
		sc.tube([[f.call(s * 0.52, 2.52, -0.28), 0.17, 0.17], [f.call(elbow.x, elbow.y, elbow.z), 0.11, 0.11], [f.call(hand.x, hand.y, hand.z), 0.07, 0.07]], s2, 7, 0.06)
		for k in 2:
			sc.spike(f.call(hand.x + (k - 0.5) * 0.07, hand.y, hand.z), basis * Vector3((k - 0.5) * 0.05, 0.34 * s, 0.06), 0.035, s2, Vector3.ZERO, 4)
	# The star on its brow, and the bowl: full, and it has run down its shins for years.
	sc.blob(f.call(0, 3.42, 0.04), Vector3(0.045, 0.045, 0.02), EMBER, 0.0, 2, 5)
	sc.tube([[f.call(0, 1.28, 0.42), 0.14, 0.14], [f.call(0, 1.44, 0.42), 0.36, 0.36], [f.call(0, 1.56, 0.42), 0.42, 0.42]], Gore.IRON, 10, 0.02)
	sc.blob(f.call(0, 1.56, 0.42), Vector3(0.38, 0.03, 0.38), FRESH, 0.05, 2, 10)
	for k in 7:
		var x := (k - 3) * 0.13
		sc.tube([[f.call(x, 1.55, 0.83 - absf(x) * 0.3), 0.035, 0.012], [f.call(x * 1.05, 1.1, 0.9), 0.028, 0.012], [f.call(x * 1.1, 0.46, 1.2), 0.04, 0.012]], FRESH if k % 2 else SETTLED, 4, 0.15)
	Gore.pool(sc, f.call(0, 0.02, 1.7), 1.0)

# An altar with someone on it. `along` is the way they lie; their head is at its far end.
static func sacrifice(sc, at: Vector3, along: Vector3) -> void:
	var turn := atan2(-along.z, along.x)
	var face := Vector3(0, turn, 0)
	var side := along.cross(Vector3.UP).normalized()
	sc.plate(at + Vector3.UP * 0.45, Vector3(1.9, 0.9, 0.85), BLACK_STONE, 0.03, face)
	sc.plate(at + Vector3.UP * 0.97, Vector3(2.5, 0.16, 1.2), BLACK_STONE, 0.02, face)
	var frame := Transform3D(Basis(side, along, Vector3.UP), at + Vector3.UP * 1.17 - along * 0.95)
	man(sc, frame, {"hand_l": Vector3(-0.78, 1.6, -0.05), "elbow_l": Vector3(-0.5, 1.45, -0.05), "hand_r": Vector3(0.78, 1.6, -0.05), "elbow_r": Vector3(0.5, 1.45, -0.05), "head": Vector3(0.0, 1.66, -0.07),
		"foot_l": Vector3(-0.3, 0.08, -0.03), "knee_l": Vector3(-0.24, 0.5, 0.06), "foot_r": Vector3(0.3, 0.08, -0.03), "knee_r": Vector3(0.24, 0.5, 0.08)}, true, 3.0)
	# The knife is still in.
	sc.spike(at + along * 0.2 + Vector3.UP * 1.62, Vector3.DOWN * 0.42, 0.035, Gore.IRON, Vector3.ZERO, 4, 0.4)
	sc.tube([[at + along * 0.2 + Vector3.UP * 1.62, 0.025, 0.025], [at + along * 0.2 + Vector3.UP * 1.82, 0.03, 0.03]], Gore.BONE, 5, 0.0)
	sc.plate(at + along * 0.2 + Vector3.UP * 1.63, Vector3(0.2, 0.03, 0.05), Gore.IRON, 0.0, face)
	for s in [-1.0, 1.0]:
		runs(sc, at + Vector3.UP * 1.04 + side * s * 0.61, along, side * s, 2.2, 1.0, 34)
	sc.blob(at + Vector3.UP * 1.06, Vector3(0.95, 0.02, 0.5), FRESH, 0.25, 2, 10, face)
	Gore.pool(sc, at + side * 0.9 + Vector3.UP * 0.01, 1.1)

# ---------------------------------------------------------------- writing

const LETTERS := {
	"A": [[0, 0, 0.45, 1], [0.45, 1, 0.9, 0], [0.18, 0.4, 0.74, 0.38]], "B": [[0, 0, 0, 1], [0, 1, 0.6, 0.78], [0.6, 0.78, 0, 0.52], [0, 0.52, 0.7, 0.26], [0.7, 0.26, 0, 0]],
	"C": [[0.75, 0.85, 0.2, 1], [0.2, 1, 0, 0.5], [0, 0.5, 0.2, 0], [0.2, 0, 0.75, 0.12]], "D": [[0, 0, 0, 1], [0, 1, 0.7, 0.6], [0.7, 0.6, 0.6, 0.2], [0.6, 0.2, 0, 0]],
	"E": [[0, 0, 0, 1], [0, 1, 0.7, 0.97], [0, 0.52, 0.55, 0.5], [0, 0, 0.72, 0.03]], "F": [[0, 0, 0, 1], [0, 1, 0.7, 0.97], [0, 0.52, 0.5, 0.5]],
	"G": [[0.75, 0.85, 0.2, 1], [0.2, 1, 0, 0.45], [0, 0.45, 0.25, 0], [0.25, 0, 0.75, 0.15], [0.75, 0.15, 0.72, 0.45], [0.72, 0.45, 0.42, 0.45]],
	"H": [[0, 0, 0, 1], [0.7, 0, 0.7, 1], [0, 0.5, 0.7, 0.52]], "I": [[0.15, 0, 0.15, 1]], "K": [[0, 0, 0, 1], [0.7, 1, 0, 0.45], [0.2, 0.58, 0.72, 0]],
	"L": [[0, 1, 0, 0], [0, 0, 0.68, 0.03]], "M": [[0, 0, 0.1, 1], [0.1, 1, 0.45, 0.35], [0.45, 0.35, 0.8, 1], [0.8, 1, 0.9, 0]], "N": [[0, 0, 0, 1], [0, 1, 0.7, 0], [0.7, 0, 0.7, 1]],
	"O": [[0.35, 1, 0, 0.55], [0, 0.55, 0.3, 0], [0.3, 0, 0.75, 0.45], [0.75, 0.45, 0.35, 1]], "R": [[0, 0, 0, 1], [0, 1, 0.65, 0.76], [0.65, 0.76, 0, 0.5], [0.15, 0.48, 0.72, 0]],
	"S": [[0.7, 0.88, 0.25, 1], [0.25, 1, 0.05, 0.72], [0.05, 0.72, 0.68, 0.32], [0.68, 0.32, 0.4, 0], [0.4, 0, 0, 0.12]], "T": [[0.4, 0, 0.4, 1], [0, 0.97, 0.82, 1]],
	"U": [[0, 1, 0.05, 0.2], [0.05, 0.2, 0.4, 0], [0.4, 0, 0.7, 0.25], [0.7, 0.25, 0.72, 1]], "V": [[0, 1, 0.38, 0], [0.38, 0, 0.78, 1]], "W": [[0, 1, 0.22, 0], [0.22, 0, 0.45, 0.65], [0.45, 0.65, 0.7, 0], [0.7, 0, 0.92, 1]],
	"X": [[0, 0, 0.75, 1], [0, 1, 0.75, 0]], "Y": [[0, 1, 0.36, 0.5], [0.75, 1, 0.36, 0.5], [0.36, 0.5, 0.33, 0]]}

# `centre` is the middle of the line of writing, `right` the way it runs, `out` away from the wall.
static func words(sc, text: String, centre: Vector3, right: Vector3, out: Vector3, tall: float, colour: Color) -> void:
	var step := tall * 0.72
	var from := centre - right * step * text.length() * 0.5 - Vector3.UP * tall * 0.5 + out * 0.03
	for i in text.length():
		var strokes: Array = LETTERS.get(text[i], [])
		var lean := (Gore._r(sc, i, 3.0) - 0.5) * 0.16
		var drop := (Gore._r(sc, i, 4.0) - 0.5) * tall * 0.2
		for k in strokes.size():
			var s: Array = strokes[k]
			var p := func(x: float, y: float) -> Vector3: return from + right * (i * step + (x + lean * y) * tall * 0.62) + Vector3.UP * (y * tall + drop)
			var a: Vector3 = p.call(s[0], s[1])
			var b: Vector3 = p.call(s[2], s[3])
			var across := (b - a).cross(out).normalized()
			_line(sc, a - (b - a) * 0.04, b + (b - a) * 0.04, across, tall * (0.1 + 0.05 * Gore._r(sc, i, k)), colour)
			if Gore._r(sc, i + 7.0, k) > 0.45:     # and it ran
				var low := a if a.y < b.y else b
				var l := tall * (0.25 + 0.9 * Gore._r(sc, k, i))
				_line(sc, low, low + Vector3.DOWN * l, right, tall * 0.035, colour)
