extends RefCounted
# Journey's insects, and the Mother of Eyes. Same part format as hell_beasts.gd (which builds and caches
# them): [name, parent, pivot, Sculpt], facing -z, feet at -size. All of them have too many eyes.
# Their minds are in hell_ai.gd.

const Sculpt = preload("res://sky/sculpt.gd")

# Alpha is what a surface is (see sculpt.gd): 1 dry, ~0.7 wet. Chitin is always wet: a carapace should
# catch the lamp the way a beetle's does, and the eyes are glassy enough to be read from across a room.
const SHELL := Color(0.075, 0.06, 0.12, 0.72)
const SHELL_LIT := Color(0.19, 0.13, 0.3, 0.72)
const PALE := Color(0.58, 0.55, 0.66, 0.72)
const SCLERA := Color(0.7, 0.67, 0.59, 0.74)
const IRIS := Color(0.045, 0.11, 0.08, 0.0)   # lit, but only just: a dead wet eye, not a lamp
const VIOLET := Color(0.42, 0.2, 0.75, 0.0)
const PUPIL := Color(0.008, 0.0, 0.015, 0.95)
const BONE := Color(0.55, 0.53, 0.46, 1.0)
const INK := Color(0.12, 0.025, 0.22, 0.7)
const WEB := Color(0.5, 0.52, 0.62, 0.0)
const HAIR := Color(0.52, 0.49, 0.45, 1.0)     # dry bristles, pale against the shell
const DROOL := Color(0.6, 0.68, 0.6, 0.7)

const LOOKS := ["skitter", "harvestman", "mantis", "centipede", "deathmoth"]
const SEGMENTS := 12
const SEGMENT_GAP := 0.45

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

# A ball, an iris that shines and a slit, looking along `facing`.
static func _eye(sc, centre: Vector3, radius: float, facing: Vector3, iris: Color = IRIS) -> void:
	var out := facing.normalized()
	var side := out.cross(Vector3.UP).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	var up := side.cross(out)
	sc.blob(centre, Vector3.ONE * radius, SCLERA, 0.02, 5, 9)
	_disc(sc, centre + out * radius * 0.9, side * radius * 0.6, up * radius * 0.6, out * radius * 0.16, iris)
	_disc(sc, centre + out * radius * 1.04, side * radius * 0.13, up * radius * 0.5, out * radius * 0.08, PUPIL)

# A shallow cone facing `out`: flat enough to read as painted on the ball from any angle.
static func _disc(sc, centre: Vector3, a: Vector3, b: Vector3, out: Vector3, colour: Color) -> void:
	for i in 10:
		var t0 := i * TAU / 10.0
		var t1 := (i + 1) * TAU / 10.0
		sc._tri(centre + out, centre + a * cos(t0) + b * sin(t0), centre + a * cos(t1) + b * sin(t1), colour, colour, colour, centre - out * 8.0)

# One jointed leg: up to a high knee, down to a needle foot.
static func _leg(sc, hip: Vector3, knee: Vector3, foot: Vector3, thick: float, colour: Color) -> void:
	sc.tube([[hip, thick, thick], [hip.lerp(knee, 0.55), thick * 0.75, thick * 0.75], [knee, thick * 1.05, thick * 1.05]], colour, 5, 0.1)
	sc.tube([[knee, thick * 0.85, thick * 0.85], [knee.lerp(foot, 0.6), thick * 0.55, thick * 0.55], [foot, 0.0, 0.0]], colour, 5, 0.1)
	sc.spike(knee, (knee - hip).normalized().lerp(Vector3.UP, 0.7) * thick * 3.5, thick * 0.6, BONE, Vector3.ZERO, 3)

# A fringe of fine hairs along a line, standing along `out`. It is the fur on a spider's legs and back:
# the thing that makes a shell read as an animal and not a model.
static func _bristle(sc, from: Vector3, to: Vector3, count: int, out: Vector3, length: float, colour: Color) -> void:
	var side := out.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = out.cross(Vector3.RIGHT)
	side = side.normalized()
	for i in count:
		var u := (i + 0.5) / count
		var at: Vector3 = from.lerp(to, u)
		var wild := fposmod(sin(i * 7.7 + length * 31.0) * 437.5, 1.0)
		var reach: Vector3 = (out * (0.65 + 0.7 * wild) + side * (wild - 0.5) * 0.5 + Vector3.DOWN * 0.18) * length
		sc.spike(at, reach, 0.011, colour, Vector3.ZERO, 3)

# What hangs off a mouth that is never quite closed.
static func _drool(sc, at: Vector3, count: int, length: float) -> void:
	for i in count:
		var side := (i - (count - 1) * 0.5) * 0.03
		var l := length * (0.55 + 0.55 * fposmod(sin(i * 5.3) * 91.7, 1.0))
		sc.tube([[at + v(side, 0, 0), 0.009, 0.009], [at + v(side * 1.5, -l * 0.6, 0.01), 0.006, 0.006], [at + v(side * 0.8, -l, 0.02), 0.0, 0.0]], DROOL, 3)

static func spec(look: String) -> Array:
	match look:
		"skitter": return _skitter()
		"harvestman": return _harvestman()
		"mantis": return _mantis()
		"centipede": return _centipede()
		"deathmoth": return _deathmoth()
		"archfiend": return _mother()
	return []

# A palm-sized spider grown to knee height, carrying one great eye where a face should be.
static func _skitter() -> Array:
	var body = Sculpt.new(201.0)
	body.blob(v(0, -0.06, 0.24), v(0.2, 0.17, 0.26), SHELL, 0.16, 5, 9)
	body.blob(v(0, -0.04, -0.06), v(0.16, 0.13, 0.17), SHELL_LIT, 0.1, 4, 8)
	_eye(body, v(0, 0.0, -0.2), 0.105, v(0, 0.12, -1))
	for side in [-1.0, 1.0]:
		_eye(body, v(side * 0.11, 0.07, -0.13), 0.035, v(side * 0.6, 0.3, -1), VIOLET)
		body.spike(v(side * 0.06, -0.09, -0.2), v(-side * 0.03, -0.14, -0.1), 0.025, BONE, v(0, 0, 0.04), 4)
	for i in 3:
		_eye(body, v((i - 1) * 0.09, 0.1, 0.22 + i % 2 * 0.09), 0.028, v((i - 1) * 0.4, 1, 0), VIOLET)
	# Fur over the abdomen and down the flanks; palps under the eye, feeling the air; and it drools.
	_bristle(body, v(-0.15, 0.09, 0.12), v(0.15, 0.09, 0.12), 9, v(0, 1, 0), 0.1, HAIR)
	for side2 in [-1.0, 1.0]:
		_bristle(body, v(side2 * 0.19, -0.02, 0.05), v(side2 * 0.15, 0.02, 0.4), 6, v(side2, 0.45, 0), 0.08, HAIR)
		_leg(body, v(side2 * 0.1, -0.07, -0.16), v(side2 * 0.21, -0.16, -0.34), v(side2 * 0.08, -0.11, -0.47), 0.024, SHELL_LIT)
	_drool(body, v(0, -0.14, -0.28), 3, 0.17)
	var parts: Array = [["body", "", Vector3.ZERO, body]]
	for group in 4:
		var side := -1.0 if group < 2 else 1.0
		var legs = Sculpt.new(202.0 + group)
		for k in 2:
			var i := k * 2 + group % 2   # legs 0 and 2, then 1 and 3, so the pairs alternate
			var z := -0.18 + i * 0.12
			var spread := -0.55 + i * 0.37
			var hip := v(side * 0.12, -0.04, z * 0.6)
			var knee := v(side * 0.42, 0.25 + 0.03 * (i % 2), z + spread * 0.35)
			var foot := v(side * 0.64, -0.37, z + spread * 0.75)
			_leg(legs, hip, knee, foot, 0.033, SHELL)
			_bristle(legs, hip.lerp(knee, 0.2), knee, 5, (knee - hip).normalized().lerp(Vector3.UP, 0.5), 0.085, HAIR)
			_bristle(legs, knee, foot, 4, (foot - knee).normalized(), 0.06, HAIR)
		parts.append(["leg%d" % group, "body", v(side * 0.12, -0.04, 0.0), legs])
	return parts

# A lidded eyeball slung among six legs taller than you are.
static func _harvestman() -> Array:
	var body = Sculpt.new(221.0)
	# The pod that holds it, open toward the front.
	body.blob(v(0, 0.05, 0.16), v(0.36, 0.34, 0.3), SHELL, 0.14, 6, 10)
	for i in 7:
		var a := -1.35 + i * 0.45
		body.tube([[v(sin(a) * 0.12, cos(a) * 0.36, 0.2), 0.05, 0.05], [v(sin(a) * 0.38, cos(a) * 0.3, -0.05), 0.035, 0.035], [v(sin(a) * 0.34, cos(a) * 0.16, -0.3), 0.0, 0.0]], SHELL_LIT, 5)
	_eye(body, v(0, 0.0, -0.1), 0.27, v(0, -0.08, -1))
	for i in 5:
		body.tube([[v((i - 2) * 0.11, -0.25, 0.05), 0.03, 0.03], [v((i - 2) * 0.14, -0.55 - 0.09 * (i % 2), 0.0), 0.012, 0.012], [v((i - 2) * 0.13, -0.72, 0.02), 0.0, 0.0]], INK, 4)
	# Lids: they blink, and they open wide before it strikes.
	var upper = Sculpt.new(222.0)
	var lower = Sculpt.new(223.0)
	for i in 7:
		var a := -1.2 + i * 0.4
		upper.sheet(v(0, 0.31, -0.06), [v(sin(a) * 0.31, 0.15 + 0.05 * absf(a), -0.1 - cos(a) * 0.27), v(sin(a + 0.4) * 0.31, 0.15 + 0.05 * absf(a + 0.4), -0.1 - cos(a + 0.4) * 0.27)], SHELL_LIT, 0.012)
		lower.sheet(v(0, -0.31, -0.06), [v(sin(a) * 0.3, -0.17 - 0.04 * absf(a), -0.1 - cos(a) * 0.26), v(sin(a + 0.4) * 0.3, -0.17 - 0.04 * absf(a + 0.4), -0.1 - cos(a + 0.4) * 0.26)], SHELL_LIT, 0.012)
	# Lashes on both lids, and it weeps: the eye is the whole animal, and it is wet.
	for i in 7:
		var a := -1.15 + i * 0.38
		upper.spike(v(sin(a) * 0.3, 0.16 + 0.05 * absf(a), -0.1 - cos(a) * 0.26), v(sin(a) * 0.09, 0.13, -cos(a) * 0.09), 0.01, HAIR, v(0, 0.04, 0), 3)
		lower.spike(v(sin(a) * 0.29, -0.16 - 0.04 * absf(a), -0.1 - cos(a) * 0.25), v(sin(a) * 0.07, -0.12, -cos(a) * 0.08), 0.009, HAIR, v(0, -0.03, 0), 3)
	_drool(body, v(0, -0.3, -0.16), 4, 0.34)
	var thread = Sculpt.new(224.0)
	thread.tube([[v(0, 0.35, 0.16), 0.014, 0.014], [v(0, 14.0, 0.16), 0.006, 0.006]], WEB, 3)
	var parts: Array = [["body", "", Vector3.ZERO, body], ["lid_u", "body", v(0, 0.02, -0.1), upper], ["lid_d", "body", v(0, -0.02, -0.1), lower], ["thread", "body", Vector3.ZERO, thread]]
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := i / 2
		var leg = Sculpt.new(225.0 + i)
		var hip := v(side * 0.28, 0.08, -0.08 + row * 0.16)
		var knee := v(side * (0.95 + 0.1 * row), 1.15 - 0.12 * absi(row - 1), (row - 1) * 0.75)
		var foot := v(side * (1.35 + 0.08 * row), -0.9, (row - 1) * 1.35 - 0.15)
		_leg(leg, hip, knee, foot, 0.05, SHELL)
		leg.spike(knee.lerp(foot, 0.4), v(side * 0.14, 0.08, 0), 0.02, BONE)
		_bristle(leg, hip.lerp(knee, 0.3), knee, 7, (knee - hip).normalized().lerp(Vector3.UP, 0.3), 0.09, HAIR)
		_bristle(leg, knee, foot, 6, (foot - knee).normalized(), 0.07, HAIR)
		parts.append(["leg%d" % i, "body", hip, leg])
	return parts

# Tall, patient, praying. Its neck is a column of eyes.
static func _mantis() -> Array:
	var body = Sculpt.new(241.0)
	body.tube([[v(0, -0.28, 0.16), 0.12, 0.11], [v(0, 0.12, 0.02), 0.09, 0.085], [v(0, 0.58, -0.16), 0.1, 0.09], [v(0, 0.92, -0.3), 0.055, 0.055]], SHELL_LIT, 7, 0.08)
	# The abdomen drags behind, swollen and segmented.
	body.tube([[v(0, -0.28, 0.16), 0.14, 0.12], [v(0, -0.36, 0.62), 0.26, 0.2], [v(0, -0.3, 1.12), 0.2, 0.15], [v(0, -0.12, 1.56), 0.0, 0.0]], SHELL, 8, 0.1)
	for i in 5:
		body.sheet(v(0, -0.14, 0.3 + i * 0.22), [v(-0.24 - 0.02 * i, -0.3, 0.55 + i * 0.22), v(0.0, -0.16, 0.7 + i * 0.22), v(0.24 + 0.02 * i, -0.3, 0.55 + i * 0.22)], SHELL_LIT, 0.01)
	# A downward fringe on the hanging abdomen, and a mouth of needle teeth where a mantis has mandibles.
	for i in 6:
		_bristle(body, v(-0.11, -0.11, 0.34 + i * 0.2), v(0.11, -0.11, 0.34 + i * 0.2), 5, v(0, -1, 0.2), 0.075, HAIR)
	for i in 4:
		_eye(body, v(0, 0.1 + i * 0.2, -0.085 - i * 0.075), 0.045, v(0.25 * (i % 2 * 2 - 1), 0.1, -1), VIOLET)
	var head = Sculpt.new(242.0)
	# A wide wedge of a head with an eye at each corner.
	head.tube([[v(0, 1.2, -0.33), 0.05, 0.04], [v(0, 1.08, -0.38), 0.19, 0.075], [v(0, 0.9, -0.44), 0.045, 0.04]], SHELL_LIT, 8, 0.06)
	for side in [-1.0, 1.0]:
		_eye(head, v(side * 0.19, 1.11, -0.4), 0.1, v(side * 0.45, -0.05, -1))
		head.tube([[v(side * 0.06, 1.2, -0.34), 0.012, 0.012], [v(side * 0.28, 1.6, -0.26), 0.008, 0.008], [v(side * 0.52, 1.72, -0.02), 0.0, 0.0]], SHELL, 4)
		head.spike(v(side * 0.04, 0.9, -0.45), v(-side * 0.02, -0.15, -0.05), 0.02, BONE, v(-side * 0.04, 0, 0), 4)
	_eye(head, v(0, 1.17, -0.43), 0.042, v(0, 0.35, -1), VIOLET)
	# The mouth under the head: a ring of needle teeth, and something wet behind them.
	var jaw = Sculpt.new(244.0)
	for i in 10:
		var a := i * TAU / 10.0
		jaw.spike(v(cos(a) * 0.075, 0.0, sin(a) * 0.05), v(cos(a) * 0.02, -0.1 - 0.035 * absf(sin(a * 2.0)), sin(a) * 0.016), 0.013, BONE)
	jaw.tube([[v(0, 0.01, 0.03), 0.06, 0.05], [v(0, -0.05, 0.04), 0.028, 0.024]], INK, 6)
	var parts: Array = [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 0.93, -0.3), head], ["jaw", "head", v(0, 0.86, -0.44), jaw]]
	for side in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		var arm = Sculpt.new(243.0 + side)
		_leg(arm, v(side * 0.1, 0.64, -0.18), v(side * 0.34, 0.5, -0.08), v(side * 0.3, 0.14, -0.55), 0.045, SHELL_LIT)
		var scythe = Sculpt.new(245.0 + side)
		scythe.tube([[v(side * 0.3, 0.14, -0.55), 0.05, 0.05], [v(side * 0.25, 0.55, -0.82), 0.04, 0.06], [v(side * 0.2, 0.86, -0.78), 0.0, 0.0]], SHELL, 6)
		for i in 6:
			var from := v(side * 0.3, 0.14, -0.55).lerp(v(side * 0.23, 0.66, -0.83), i / 6.0 + 0.1)
			scythe.spike(from, v(-side * 0.03, 0.02, 0.13), 0.018, BONE)
		parts.append(["arm_" + key, "body", v(side * 0.1, 0.64, -0.18), arm])
		parts.append(["fore_" + key, "arm_" + key, v(side * 0.3, 0.14, -0.55), scythe])
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var front := i < 2
		var leg = Sculpt.new(250.0 + i)
		var hip := v(side * 0.1, -0.26, 0.05 if front else 0.34)
		var knee := v(side * 0.62, 0.02 if front else 0.12, -0.18 if front else 0.66)
		var foot := v(side * 0.68, -1.1, -0.42 if front else 0.98)
		_leg(leg, hip, knee, foot, 0.042, SHELL)
		parts.append(["leg%d" % i, "body", hip, leg])
	return parts

# A long low chain of plates and legs; every plate has an eye on its back.
static func _centipede() -> Array:
	var head = Sculpt.new(261.0)
	head.blob(v(0, -0.12, -0.12), v(0.25, 0.17, 0.28), SHELL_LIT, 0.08, 5, 10)
	for side in [-1.0, 1.0]:
		_eye(head, v(side * 0.14, -0.02, -0.3), 0.09, v(side * 0.45, 0.25, -1))
		_eye(head, v(side * 0.2, 0.01, -0.14), 0.045, v(side, 0.5, -0.3), VIOLET)
		head.tube([[v(side * 0.1, 0.0, -0.34), 0.016, 0.016], [v(side * 0.45, 0.3, -0.62), 0.008, 0.008], [v(side * 0.8, 0.1, -0.7), 0.0, 0.0]], SHELL, 4)
	_eye(head, v(0, 0.06, -0.24), 0.06, v(0, 0.6, -1), VIOLET)
	var parts: Array = [["body", "", Vector3.ZERO, head]]
	for side in [-1.0, 1.0]:
		var fang = Sculpt.new(262.0 + side)
		fang.tube([[v(side * 0.15, -0.2, -0.32), 0.055, 0.055], [v(side * 0.3, -0.24, -0.54), 0.038, 0.038], [v(side * 0.06, -0.3, -0.72), 0.0, 0.0]], BONE, 6)
		parts.append(["fang_" + ("l" if side < 0.0 else "r"), "body", v(side * 0.15, -0.2, -0.32), fang])
	for i in SEGMENTS:
		var seg = Sculpt.new(270.0 + i)
		var fat := 1.0 - 0.045 * maxi(0, i - 3)
		var z := 0.3 + i * SEGMENT_GAP
		seg.blob(v(0, -0.18, z), v(0.23 * fat, 0.13 * fat, 0.27), SHELL if i % 2 else SHELL_LIT, 0.08, 4, 9)
		seg.sheet(v(0, -0.03, z - 0.2), [v(-0.3 * fat, -0.2, z + 0.12), v(0, -0.04, z + 0.2), v(0.3 * fat, -0.2, z + 0.12)], SHELL_LIT, 0.012)
		_eye(seg, v(0, -0.05, z), 0.055 * fat, v(0.2 * (i % 3 - 1), 1, -0.25), IRIS if i % 2 else VIOLET)
		for side in [-1.0, 1.0]:
			var hip := v(side * 0.18 * fat, -0.2, z)
			var knee := v(side * 0.46 * fat, -0.02, z + 0.06)
			var foot := v(side * 0.6 * fat, -0.55, z + 0.16)
			_leg(seg, hip, knee, foot, 0.027, SHELL)
			# Bristles proud of each flank, so the whole length reads as crawling even when it is still.
			_bristle(seg, hip, knee, 3, v(side * 0.5, 0.6, 0), 0.07, HAIR)
			_bristle(seg, knee, foot, 3, v(side * 0.3, -0.8, 0), 0.055, HAIR)
		if i == SEGMENTS - 1:
			for side in [-1.0, 1.0]:
				seg.tube([[v(side * 0.07, -0.18, z + 0.2), 0.03, 0.03], [v(side * 0.3, -0.05, z + 0.7), 0.0, 0.0]], SHELL, 4)
		parts.append(["seg%d" % i, "body", v(0, -0.18, z), seg])
	return parts

static func _wing(sc, root: Vector3, side: float, edge: Array, eye_at: Vector3, eye_size: float) -> void:
	sc.sheet(root, edge, SHELL_LIT, 0.01)
	for tip in edge:
		sc.tube([[root, 0.014, 0.014], [tip, 0.004, 0.004]], PALE, 3)
	# The eyespot: rings that read as a stare from across a room.
	var a := Vector3(eye_size, 0, 0)
	var b := Vector3(0, eye_size, 0)
	for face in [-1.0, 1.0]:
		_disc(sc, eye_at + v(0, 0, face * 0.02), a, b * 0.82, v(0, 0, face * 0.004), SCLERA)
		_disc(sc, eye_at + v(0, 0, face * 0.028), a * 0.64, b * 0.6, v(0, 0, face * 0.004), IRIS)
		_disc(sc, eye_at + v(0, 0, face * 0.036), a * 0.18, b * 0.5, v(0, 0, face * 0.004), PUPIL)

# The moth at the window, grown large.
static func _deathmoth() -> Array:
	var body = Sculpt.new(281.0)
	body.blob(v(0, 0, -0.08), v(0.13, 0.13, 0.19), PALE, 0.35, 5, 10)
	body.tube([[v(0, -0.03, 0.08), 0.13, 0.12], [v(0, -0.14, 0.38), 0.1, 0.09], [v(0, -0.3, 0.6), 0.0, 0.0]], SHELL, 8, 0.1)
	# Fur, thicker than a moth's should be; and the proboscis, curled under it and dripping.
	for i in 14:
		var a := i * TAU / 14.0
		body.spike(v(cos(a) * 0.1, 0.03 + sin(a * 2.0) * 0.012, -0.14), v(cos(a) * 0.05, 0.07, sin(a) * 0.03), 0.012, PALE, v(0, 0.02, 0), 3)
	body.tube([[v(0, -0.04, -0.24), 0.012, 0.012], [v(0, -0.24, -0.4), 0.01, 0.01], [v(0.02, -0.42, -0.34), 0.008, 0.008], [v(0, -0.46, -0.2), 0.0, 0.0]], BONE, 4)
	_drool(body, v(0, -0.46, -0.2), 2, 0.1)
	for side in [-1.0, 1.0]:
		_eye(body, v(side * 0.09, 0.03, -0.25), 0.085, v(side * 0.35, 0, -1))
		body.tube([[v(side * 0.04, 0.1, -0.22), 0.014, 0.014], [v(side * 0.2, 0.34, -0.36), 0.03, 0.006], [v(side * 0.36, 0.42, -0.3), 0.0, 0.0]], BONE, 4)
		for i in 3:
			_leg(body, v(side * 0.08, -0.08, -0.1 + i * 0.09), v(side * 0.28, -0.14, -0.14 + i * 0.12), v(side * 0.2, -0.5, -0.2 + i * 0.16), 0.018, SHELL)
	var parts: Array = [["body", "", Vector3.ZERO, body]]
	for side in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		var fore = Sculpt.new(283.0 + side)
		var root := v(side * 0.09, 0.07, -0.06)
		_wing(fore, root, side, [v(side * 0.32, 0.5, -0.16), v(side * 1.05, 0.72, 0.0), v(side * 1.16, 0.34, 0.06), v(side * 0.86, -0.02, 0.06), v(side * 0.4, -0.06, 0.04)], v(side * 0.68, 0.34, -0.01), 0.2)
		var hind = Sculpt.new(286.0 + side)
		var low := v(side * 0.08, -0.02, 0.08)
		_wing(hind, low, side, [v(side * 0.66, 0.0, 0.14), v(side * 0.72, -0.34, 0.18), v(side * 0.42, -0.62, 0.18), v(side * 0.12, -0.34, 0.12)], v(side * 0.44, -0.26, 0.14), 0.13)
		parts.append(["wing_" + key, "body", root, fore])
		parts.append(["hind_" + key, "body", low, hind])
	return parts

# THE MOTHER OF EYES: hung in the air over her own brood. Part names match the pose code in hell_beasts.gd.
static func _mother() -> Array:
	var body = Sculpt.new(301.0)
	# A swollen abdomen trailing to a sting, ringed, with eyes budding out of it.
	body.tube([[v(0, -10.5, 4.6), 0.0, 0.0], [v(0, -8.2, 3.4), 1.3, 1.2], [v(0, -5.4, 2.2), 2.6, 2.2], [v(0, -2.6, 0.8), 2.1, 1.8], [v(0, -1.0, 0.3), 1.2, 1.1], [v(0, 1.2, -0.2), 2.6, 1.9], [v(0, 3.4, -0.7), 1.4, 1.1]], SHELL, 11, 0.08)
	for ring in [[-7.0, 2.8, 2.1], [-5.2, 2.1, 2.62], [-3.6, 1.35, 2.4], [1.1, -0.2, 2.6]]:
		var around: Array = []
		for i in 19:
			var a := i * TAU / 18.0
			around.append([v(cos(a) * ring[2], ring[0] + sin(a * 3.0) * 0.14, ring[1] + sin(a) * ring[2] * 0.86), 0.16, 0.16])
		body.tube(around, SHELL_LIT, 5)
	for i in 16:
		var y := -7.4 + i * 0.62
		var a := -PI / 2 + sin(i * 2.4) * 1.15
		var fat := 2.5 if y < -2.0 and y > -7.0 else 2.0
		var at := v(cos(a) * fat * 0.98, y, 1.2 - y * 0.16 + sin(a) * fat * 0.8)
		_eye(body, at, 0.24 + 0.2 * fposmod(sin(i * 7.7), 1.0), v(cos(a), 0.1, sin(a) - 0.4), IRIS if i % 3 else VIOLET)
	for i in 12:
		var a := -PI + i * PI / 11.0
		body.spike(v(cos(a) * 2.4, 1.6 + sin(i * 1.9) * 0.5, -0.2 + sin(a) * 1.7), v(cos(a) * 1.4, 1.1, sin(a) * 0.8), 0.2, BONE, v(0, 0.8, 0), 5)
	var head = Sculpt.new(302.0)
	head.blob(v(0, 4.9, -1.2), v(1.9, 1.75, 1.4), SHELL_LIT, 0.06, 6, 12)
	_eye(head, v(0, 4.95, -1.9), 1.15, v(0, -0.12, -1))
	for i in 13:
		var a := -2.0 + i * (4.0 / 12.0)
		var at := v(sin(a) * 1.72, 4.95 + cos(a) * 1.55, -1.85 + absf(a) * 0.14)
		_eye(head, at, 0.3 - 0.06 * (i % 2), v(sin(a) * 0.5, cos(a) * 0.35, -1), VIOLET if i % 2 else IRIS)
		head.tube([[at + v(0, 0, 0.35), 0.12, 0.12], [at * Vector3(1.0, 1.0, 1.0) + v(sin(a) * 1.0, cos(a) * 0.9, 0.3), 0.06, 0.06], [at + v(sin(a) * 1.9, cos(a) * 1.7, 0.0), 0.0, 0.0]], SHELL, 5)
	var jaw = Sculpt.new(303.0)
	for side in [-1.0, 1.0]:
		jaw.tube([[v(side * 0.8, 3.9, -1.7), 0.34, 0.34], [v(side * 1.5, 3.1, -2.7), 0.24, 0.24], [v(side * 0.25, 2.5, -3.2), 0.0, 0.0]], BONE, 7, 0.08)
		for i in 4:
			jaw.spike(v(side * (1.25 - i * 0.2), 3.2 - i * 0.17, -2.65 - i * 0.12), v(-side * 0.5, 0.12, 0.0), 0.1, BONE)
	var arms: Array = []
	var small: Array = []
	var wings: Array = []
	for side in [-1.0, 1.0]:
		var arm = Sculpt.new(304.0 + side)
		arm.tube([[v(side * 2.2, 1.8, -0.4), 0.55, 0.55], [v(side * 5.6, 3.2, -1.2), 0.42, 0.42], [v(side * 5.2, -1.4, -3.4), 0.3, 0.3]], SHELL_LIT, 8, 0.08)
		arm.tube([[v(side * 5.2, -1.4, -3.4), 0.55, 0.3], [v(side * 4.6, -4.4, -4.6), 0.34, 0.2], [v(side * 2.8, -6.2, -4.0), 0.0, 0.0]], SHELL, 7, 0.06)
		for i in 7:
			arm.spike(v(side * (5.05 - i * 0.28), -2.0 - i * 0.56, -3.75 - 0.1 * i), v(-side * 0.9, -0.1, -0.1), 0.12, BONE)
		_eye(arm, v(side * 5.6, 3.25, -1.55), 0.5, v(side * 0.3, 0.2, -1), VIOLET)
		arms.append(arm)
		var limb = Sculpt.new(306.0 + side)
		_leg(limb, v(side * 1.6, -0.2, -0.8), v(side * 4.0, 0.2, -1.8), v(side * 2.2, -3.8, -3.2), 0.26, SHELL_LIT)
		_leg(limb, v(side * 1.7, -2.2, 0.2), v(side * 4.6, -2.0, 0.0), v(side * 3.6, -7.4, -0.8), 0.24, SHELL)
		small.append(limb)
		var wing = Sculpt.new(308.0 + side)
		var root := v(side * 1.8, 2.4, 0.9)
		var edge: Array = [v(side * 4.5, 8.4, 2.4), v(side * 10.5, 9.0, 3.0), v(side * 13.5, 4.8, 3.4), v(side * 11.0, 1.4, 3.2), v(side * 12.0, -2.4, 3.4), v(side * 7.0, -4.6, 2.6), v(side * 3.2, -1.2, 1.6)]
		_wing(wing, root, side, edge, v(side * 8.6, 4.9, 2.5), 2.1)
		_wing(wing, root, side, [], v(side * 8.2, -1.6, 2.3), 1.15)
		wings.append(wing)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 4.3, -0.8), head], ["jaw", "head", v(0, 3.9, -1.6), jaw],
		["arm_l", "body", v(-2.2, 1.8, -0.4), arms[0]], ["arm_r", "body", v(2.2, 1.8, -0.4), arms[1]],
		["small_l", "body", v(-1.6, -0.2, -0.8), small[0]], ["small_r", "body", v(1.6, -0.2, -0.8), small[1]],
		["wing_l", "body", v(-1.8, 2.4, 0.9), wings[0]], ["wing_r", "body", v(1.8, 2.4, 0.9), wings[1]]]

# ---------------------------------------------------------------- moving

# Posed from the same inputs as the other creatures (hell_beasts.animate). Theirs is never a smooth
# motion: time is chopped into frames so they tick, and heads snap.
static func animate(look: String, parts: Dictionary, gait: float, speed: float, wind: float, strike: float, t: float) -> void:
	var tick := floorf(t * 14.0) / 14.0
	var body: Node3D = parts.body
	var snap := signf(sin(tick * 2.3)) * step_at(sin(tick * 5.1 + sin(tick * 1.7) * 3.0), 0.86)
	match look:
		"skitter":
			for i in 4:
				var phase := gait * 3.4 + (PI if i % 2 else 0.0) + (PI if i >= 2 else 0.0)
				parts["leg%d" % i].rotation = Vector3(sin(phase) * 0.5 * speed + sin(tick * 31.0 + i) * 0.025, cos(phase) * 0.2 * speed, maxf(0.0, cos(phase)) * 0.3 * speed * (-1.0 if i < 2 else 1.0))
			body.rotation = Vector3(wind * 0.5 - strike * 0.6, snap * 0.3, sin(tick * 23.0) * 0.04)
			body.position.y = sin(tick * 19.0) * 0.012 - wind * 0.09
		"harvestman":
			for i in 6:
				var phase := gait * 0.9 + i * 2.1
				var lift := maxf(0.0, sin(phase)) * speed
				parts["leg%d" % i].rotation = Vector3(cos(phase) * 0.28 * speed, sin(tick * 1.3 + i) * 0.05, lift * 0.3 * (-1.0 if i % 2 == 0 else 1.0))
			var blink := 1.0 if fposmod(tick * 0.31, 1.0) < 0.035 else 0.0
			var shut := clampf(blink - wind - strike, 0.0, 1.0)
			parts.lid_u.rotation.x = -shut * 0.85 + wind * 0.45
			parts.lid_d.rotation.x = shut * 0.55 - wind * 0.35
			body.rotation = Vector3(-wind * 0.25 + strike * 0.35, snap * 0.2, sin(tick * 0.9) * 0.1)
			body.position.y = sin(tick * 1.7) * 0.05 - strike * 0.3
		"mantis":
			var sway := sin(tick * 1.6) * 0.03
			for i in 4:
				var phase := gait * 1.5 + (PI if (i == 1 or i == 2) else 0.0)
				parts["leg%d" % i].rotation = Vector3(sin(phase) * 0.45 * speed, 0, 0)
			for side in ["l", "r"]:
				var s := -1.0 if side == "l" else 1.0
				parts["arm_" + side].rotation = Vector3(-wind * 0.5 + strike * 0.9, 0, s * wind * 0.7)
				parts["fore_" + side].rotation = Vector3(wind * 0.6 - strike * 1.9, 0, s * wind * 0.3)
			body.rotation = Vector3(sway - wind * 0.15 + strike * 0.35 - speed * 0.25, 0, sway)
			parts.head.rotation = Vector3(0.12 * snap, sin(tick * 0.7) * 0.15, snap * 0.85)   # the head goes over sideways, and stays
			if parts.has("jaw"):
				parts.jaw.rotation = Vector3(wind * 0.8 - strike * 0.5, 0, sin(tick * 2.0) * 0.06)   # it opens as the scythes come down
		"centipede":
			for side in ["l", "r"]:
				var s := -1.0 if side == "l" else 1.0
				parts["fang_" + side].rotation.y = s * (wind * 0.65 - strike * 0.3 + maxf(0.0, sin(tick * 9.0)) * 0.12)
			body.position.y = wind * 0.4
		"deathmoth":
			var beat := sin(t * 21.0)
			parts.wing_l.rotation.y = beat * 0.75
			parts.wing_r.rotation.y = -beat * 0.75
			parts.hind_l.rotation.y = sin(t * 21.0 - 0.8) * 0.6
			parts.hind_r.rotation.y = -sin(t * 21.0 - 0.8) * 0.6
			body.rotation = Vector3(-0.2 * speed + strike * 0.7 - wind * 0.4, 0, sin(tick * 7.0) * 0.12)
			body.position.y = -beat * 0.04

static func step_at(value: float, edge: float) -> float:
	return 1.0 if value > edge else 0.0

# Limbs go slack and curl under, as a dead insect's do.
static func collapse(look: String, parts: Dictionary, done: float) -> void:
	var fall := minf(1.0, done * 1.8)
	var body: Node3D = parts.body
	body.rotation = Vector3(body.rotation.x, body.rotation.y, fall * PI * 0.85)
	body.position.y = -fall * 0.15
	for key in parts:
		var node: Node3D = parts[key]
		if key.begins_with("leg") or key.begins_with("arm") or key.begins_with("wing") or key.begins_with("hind"):
			var side := signf(node.position.x) if node.position.x != 0.0 else (1.0 if key.ends_with("r") else -1.0)
			if look == "skitter":
				side = -1.0 if (key.ends_with("0") or key.ends_with("1")) else 1.0
			node.rotation = Vector3(node.rotation.x, node.rotation.y, -side * fall * 1.1 + sin(done * 40.0 + node.position.z) * 0.2 * (1.0 - done))
		elif key == "thread":
			node.visible = false
