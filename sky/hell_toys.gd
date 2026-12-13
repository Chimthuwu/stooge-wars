extends RefCounted
# The monkeys that are not there (sky/hell_visions.gd shows them; nothing here is solid or does harm).
#   cymbal   a wind-up toy ape the size of a child, sitting, with a brass plate in each fist. The plush has
#            rotted off half its face, the key in its back still turns, and its chest hangs open on the works.
#   stick    a monkey drawn out until it is nearly all limb: three and a half metres of it, joints and a
#            grin, moving a frame at a time.
# Each is a few meshes on the Hell creatures' material, posed by the functions below.

const Beasts = preload("res://sky/hell_beasts.gd")
const Sculpt = preload("res://sky/sculpt.gd")

const PLUSH := Color(0.17, 0.095, 0.055, 1.0)
const BALD := Color(0.36, 0.24, 0.17, 1.0)
const CLOTH := Color(0.3, 0.02, 0.025, 1.0)
const BRASS := Color(0.62, 0.42, 0.13, 0.75)
const WHITE := Color(0.82, 0.77, 0.62, 0.75)
const LIT := Color(1.0, 0.34, 0.04, 0.0)
const PALE := Color(0.5, 0.42, 0.37, 1.0)
const SOOT := Color(0.02, 0.014, 0.014, 1.0)

static var meshes := {}

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func _mesh(name: String, pivot: Vector3, make: Callable) -> ArrayMesh:
	if not meshes.has(name):
		var sc = Sculpt.new(hash(name) % 97)
		make.call(sc)
		meshes[name] = sc.to_mesh(pivot)
	return meshes[name]

static func _part(parent: Node3D, parts: Dictionary, name: String, mesh: ArrayMesh, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.material_override = Beasts.material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	parts[name] = node

# A round plate facing along x, dished, with a dome in the middle.
static func _plate(sc, at: Vector3, side: float) -> void:
	sc.tube([[at + _v(side * 0.005, 0, 0), 0.0, 0.0], [at, 0.23, 0.23], [at + _v(side * 0.02, 0, 0), 0.2, 0.2], [at + _v(side * 0.035, 0, 0), 0.075, 0.075], [at + _v(side * 0.08, 0, 0), 0.05, 0.05], [at + _v(side * 0.09, 0, 0), 0.0, 0.0]], BRASS, 16, 0.02)

# ---------------------------------------------------------------- the toy

static func cymbal(parent: Node3D) -> Dictionary:
	var parts := {}
	_part(parent, parts, "body", _mesh("toy body", Vector3.ZERO, func(sc):
		sc.tube([[_v(0, 0.02, 0), 0.2, 0.2], [_v(0, 0.16, 0), 0.25, 0.22], [_v(0, 0.36, 0), 0.22, 0.18], [_v(0, 0.5, 0), 0.16, 0.13], [_v(0, 0.56, 0), 0.07, 0.07]], PLUSH, 10, 0.08)
		# The waistcoat, open. Behind it: the works, and something wet among them.
		for s in [-1.0, 1.0]:
			sc.tube([[_v(s * 0.13, 0.5, -0.1), 0.06, 0.03], [_v(s * 0.2, 0.34, -0.13), 0.07, 0.035], [_v(s * 0.2, 0.16, -0.17), 0.06, 0.03]], CLOTH, 5, 0.1)
			sc.blob(_v(s * 0.15, 0.37, -0.17), _v(0.018, 0.018, 0.012), BRASS, 0.0, 2, 6)
			# Legs straight out in front, as they are sewn.
			sc.tube([[_v(s * 0.13, 0.1, -0.1), 0.085, 0.085], [_v(s * 0.2, 0.085, -0.36), 0.07, 0.07], [_v(s * 0.22, 0.07, -0.5), 0.05, 0.05]], CLOTH, 7, 0.06)
			sc.blob(_v(s * 0.225, 0.1, -0.55), _v(0.07, 0.11, 0.05), BALD if s < 0.0 else PLUSH, 0.1, 3, 8)
			for k in 4:
				sc.spike(_v(s * 0.225 + (k - 1.5) * 0.03, 0.18, -0.56), _v(0, 0.06, -0.02), 0.013, Beasts.BONE, Vector3.ZERO, 4)
		sc.blob(_v(0, 0.31, -0.165), _v(0.085, 0.12, 0.05), Beasts.VOID, 0.05, 4, 9)
		sc.blob(_v(0.02, 0.33, -0.2), _v(0.045, 0.055, 0.03), Beasts.WET, 0.2, 3, 7)
		for k in 8:
			var a := k * TAU / 8.0
			sc.spike(_v(-0.035 + cos(a) * 0.035, 0.26 + sin(a) * 0.035, -0.21), _v(cos(a) * 0.02, sin(a) * 0.02, 0), 0.01, BRASS, Vector3.ZERO, 4)
		Beasts._drip(sc, _v(0.03, 0.28, -0.22), 0.16)
		Beasts._drip(sc, _v(-0.04, 0.22, -0.22), 0.1)
		# Tail, all wire by now.
		sc.tube([[_v(0, 0.06, 0.2), 0.035, 0.035], [_v(0.12, 0.05, 0.36), 0.025, 0.025], [_v(0.28, 0.14, 0.4), 0.012, 0.012], [_v(0.3, 0.3, 0.34), 0.01, 0.01]], Beasts.METAL, 5, 0.05)), Vector3.ZERO)
	_part(parts.body, parts, "head", _mesh("toy head", _v(0, 0.55, 0), func(sc):
		sc.blob(_v(0, 0.74, 0), _v(0.2, 0.19, 0.18), PLUSH, 0.06, 6, 11)
		sc.blob(_v(0, 0.72, -0.12), _v(0.165, 0.15, 0.09), BALD, 0.05, 5, 10)
		sc.blob(_v(0, 0.665, -0.19), _v(0.135, 0.085, 0.08), BALD, 0.05, 4, 10)
		# The grin goes most of the way round. It was not cut that wide at the factory.
		sc.tube([[_v(-0.165, 0.72, -0.13), 0.012, 0.012], [_v(-0.11, 0.655, -0.225), 0.032, 0.02], [_v(0, 0.63, -0.265), 0.04, 0.02], [_v(0.11, 0.655, -0.225), 0.032, 0.02], [_v(0.165, 0.72, -0.13), 0.012, 0.012]], Color(0.1, 0.0, 0.0, 1), 6, 0.0)
		for k in 11:
			var a := (k - 5) * 0.27
			var p := _v(sin(a) * 0.15, 0.632 + a * a * 0.04, -0.14 - cos(a) * 0.14)
			sc.spike(p + _v(0, 0.026, 0), _v(0, -0.04, 0), 0.014, WHITE, Vector3.ZERO, 4)
			sc.spike(p + _v(0, -0.028, 0), _v(0, 0.036, 0), 0.013, WHITE, Vector3.ZERO, 4)
		for s in [-1.0, 1.0]:
			# Eyes out on stalks of themselves, lit from behind, pinprick pupils.
			sc.blob(_v(s * 0.075, 0.79, -0.19), _v(0.066, 0.07, 0.04), Color(0.2, 0.01, 0.01, 1), 0.05, 3, 9)
			sc.blob(_v(s * 0.075, 0.79, -0.215), _v(0.052, 0.056, 0.045), LIT * Color(1.0, 1.5, 3.0, 1.0), 0.0, 4, 10)
			sc.blob(_v(s * 0.075, 0.79, -0.258), _v(0.013, 0.016, 0.008), SOOT, 0.0, 2, 6)
			sc.tube([[_v(s * 0.02, 0.85, -0.2), 0.012, 0.012], [_v(s * 0.14, 0.89, -0.17), 0.02, 0.016]], SOOT, 4, 0.0)
			sc.blob(_v(s * 0.215, 0.75, 0.0), _v(0.035, 0.085, 0.07), PLUSH, 0.08, 4, 8)
			sc.blob(_v(s * 0.235, 0.75, -0.015), _v(0.02, 0.06, 0.05), BALD, 0.05, 3, 8)
		# Half the plush has gone on the left: skull, not stuffing.
		sc.blob(_v(-0.11, 0.86, -0.07), _v(0.1, 0.07, 0.1), Beasts.BONE, 0.06, 4, 8)
		sc.blob(_v(-0.15, 0.7, -0.14), _v(0.04, 0.05, 0.04), Beasts.WET, 0.2, 3, 7)
		# Two small horns, pushed up through the seam.
		for s in [-1.0, 1.0]:
			sc.spike(_v(s * 0.09, 0.9, -0.03), _v(s * 0.05, 0.13, 0.0), 0.028, Beasts.BONE, _v(0, 0.02, -0.05), 6)), _v(0, 0.55, 0))
	for s in [-1.0, 1.0]:
		_part(parts.body, parts, "left" if s < 0.0 else "right", _mesh("toy arm %d" % s, _v(s * 0.17, 0.47, 0), func(sc):
			sc.tube([[_v(s * 0.17, 0.47, 0), 0.065, 0.065], [_v(s * 0.36, 0.4, -0.1), 0.05, 0.05], [_v(s * 0.34, 0.42, -0.3), 0.045, 0.045]], PLUSH, 7, 0.08)
			sc.blob(_v(s * 0.33, 0.42, -0.33), _v(0.05, 0.05, 0.05), BALD, 0.08, 3, 7)
			_plate(sc, _v(s * 0.27, 0.42, -0.36), s)), _v(s * 0.17, 0.47, 0))
	_part(parts.body, parts, "key", _mesh("toy key", Vector3.ZERO, func(sc):
		sc.tube([[_v(0, 0, 0), 0.018, 0.018], [_v(0, 0, 0.16), 0.018, 0.018]], BRASS, 6, 0.0)
		for s in [-1.0, 1.0]:
			sc.blob(_v(s * 0.075, 0, 0.19), _v(0.07, 0.055, 0.014), BRASS, 0.0, 3, 9)), _v(0, 0.32, 0.17))
	return parts

# `clap` 0 plates apart, 1 together. `turn` is how far its head has come round.
static func pose_cymbal(parts: Dictionary, age: float, clap: float, turn: float, nod: float) -> void:
	parts.left.rotation.y = lerpf(0.75, -0.62, clap)
	parts.right.rotation.y = lerpf(-0.75, 0.62, clap)
	parts.head.rotation = Vector3(nod - 0.12 * clap, turn, 0.1 * sin(age * 31.0) * clap)
	parts.body.position.y = 0.03 * clap
	parts.body.rotation.z = 0.05 * sin(age * 17.0) * clap
	parts.key.rotation.z = -age * 5.0

# ---------------------------------------------------------------- the stick

const HIP := 1.9
const ARM := 1.25
static func _limb(sc, length: float, thick: float) -> void:
	sc.tube([[_v(0, 0, 0), thick, thick], [_v(0.012, -length * 0.5, 0.01), thick * 0.62, thick * 0.62], [_v(0, -length, 0), thick * 0.95, thick * 0.95]], PALE, 6, 0.12)
	sc.blob(_v(0, -length, 0), Vector3.ONE * thick * 1.5, Beasts.BONE, 0.15, 3, 6)

static func stick(parent: Node3D) -> Dictionary:
	var parts := {}
	_part(parent, parts, "body", _mesh("stick body", _v(0, 0, 0), func(sc):
		sc.tube([[_v(0, 0, 0), 0.09, 0.07], [_v(0.02, 0.35, 0.03), 0.05, 0.05], [_v(0, 0.72, 0), 0.13, 0.08], [_v(0, 0.95, -0.03), 0.04, 0.04]], PALE, 7, 0.14)
		for k in 5:
			for s in [-1.0, 1.0]:
				sc.tube([[_v(0, 0.8 - k * 0.09, 0.05), 0.012, 0.012], [_v(s * 0.16, 0.78 - k * 0.09, 0), 0.013, 0.013], [_v(s * 0.05, 0.72 - k * 0.09, -0.12), 0.008, 0.008]], Beasts.BONE, 4, 0.06)
		# The tail: longer than the rest of it.
		var tail: Array = []
		for i in 12:
			var t := i / 11.0
			tail.append([_v(sin(t * 5.0) * 0.35 * t, 0.05 + 1.5 * t * t, 0.1 + sin(t * 3.0) * 0.8), 0.035 - 0.028 * t, 0.035 - 0.028 * t])
		sc.tube(tail, PALE, 5, 0.1)), _v(0, 0, 0))
	parts.body.position.y = HIP
	_part(parts.body, parts, "head", _mesh("stick head", Vector3.ZERO, func(sc):
		sc.blob(_v(0, 0.17, 0), _v(0.21, 0.22, 0.18), PALE * Color(0.5, 0.45, 0.45, 1), 0.08, 6, 11)
		sc.blob(_v(0, 0.14, -0.11), _v(0.18, 0.18, 0.09), WHITE * Color(0.8, 0.75, 0.75, 1.0), 0.05, 5, 11)
		for s in [-1.0, 1.0]:
			sc.blob(_v(s * 0.27, 0.2, 0.02), _v(0.04, 0.13, 0.11), PALE, 0.08, 4, 9)
			sc.blob(_v(s * 0.29, 0.2, 0.0), _v(0.02, 0.085, 0.07), Beasts.WET, 0.08, 3, 8)
			sc.blob(_v(s * 0.075, 0.22, -0.18), _v(0.058, 0.07, 0.035), SOOT, 0.04, 3, 8)
			sc.blob(_v(s * 0.075, 0.21, -0.208), _v(0.012, 0.012, 0.01), Color(1, 1, 0.9, 0.0), 0.0, 2, 6)
		sc.tube([[_v(-0.17, 0.15, -0.13), 0.01, 0.01], [_v(-0.1, 0.055, -0.2), 0.04, 0.02], [_v(0, 0.025, -0.22), 0.055, 0.02], [_v(0.1, 0.055, -0.2), 0.04, 0.02], [_v(0.17, 0.15, -0.13), 0.01, 0.01]], Color(0.07, 0.0, 0.0, 1), 6, 0.0)
		for k in 13:
			var a := (k - 6) * 0.22
			var p := _v(sin(a) * 0.15, 0.03 + a * a * 0.05, -0.09 - cos(a) * 0.145)
			sc.spike(p + _v(0, 0.045, 0), _v(0, -0.045, 0), 0.011, WHITE, Vector3.ZERO, 4)
			sc.spike(p + _v(0, -0.04, 0), _v(0, 0.04, 0), 0.01, WHITE, Vector3.ZERO, 4)), _v(0, 0, 0))
	parts.head.position = _v(0, 0.98, -0.02)
	for s in [-1.0, 1.0]:
		var side := "l" if s < 0.0 else "r"
		for limb in [["arm", _v(s * 0.15, 0.82, 0), ARM, 0.034], ["leg", _v(s * 0.09, 0.02, 0), HIP * 0.5, 0.042]]:
			_part(parts.body, parts, limb[0] + side, _mesh("stick " + limb[0], Vector3.ZERO, _limb.bind(limb[2] if limb[0] == "leg" else limb[2] * 0.72, limb[3])), limb[1])
			_part(parts[limb[0] + side], parts, limb[0] + side + "2", _mesh("stick low " + limb[0], Vector3.ZERO, func(sc):
				var l: float = limb[2]
				_limb(sc, l, limb[3] * 0.8)
				for k in 4:
					var way := _v((k - 1.5) * 0.09, -0.3 if limb[0] == "arm" else -0.02, -0.02 if limb[0] == "arm" else -0.3)
					sc.spike(_v(0, -l, 0), way, 0.016, Beasts.BONE, _v(0, 0, -0.05), 4)), _v(0, -(limb[2] if limb[0] == "leg" else limb[2] * 0.72), 0))
	return parts

# One held frame after another: `frame` picks the pose, so it never glides. `run` 0 dancing, 1 coming.
static func pose_stick(parts: Dictionary, frame: int, run: float) -> void:
	var h := func(k: float) -> float: return fposmod(sin(frame * 12.9898 + k * 78.233) * 43758.5453, 1.0) * 2.0 - 1.0
	var beat := 1.0 if frame % 2 else -1.0
	for side in ["l", "r"]:
		var s := -1.0 if side == "l" else 1.0
		var swing := beat * s
		# Dancing: knees out, arms anywhere. Coming: long scissors of legs, both arms reaching.
		parts["leg" + side].rotation = Vector3(lerpf(0.35 * swing, 0.95 * swing, run), 0, s * lerpf(0.45 + 0.3 * h.call(s), 0.05, run))
		parts["leg" + side + "2"].rotation = Vector3(lerpf(-0.5, -0.45 + 0.45 * swing, run), 0, -s * lerpf(0.75, 0.0, run))
		parts["arm" + side].rotation = Vector3(lerpf(0.6 * h.call(s + 3.0), 1.7 + 0.25 * swing, run), 0, s * lerpf(1.3 + 1.1 * h.call(s + 7.0), 0.35, run))
		parts["arm" + side + "2"].rotation = Vector3(lerpf(0.5, 0.2, run), 0, s * lerpf(1.2 * h.call(s + 11.0), 0.0, run))
	parts.body.position.y = HIP - 0.22 - 0.1 * absf(h.call(1.0)) * (1.0 - run)
	parts.body.rotation = Vector3(-0.5 * run, 0, 0.16 * beat * (1.0 - run))
	parts.head.rotation = Vector3(0.45 * run, 0, lerpf(0.55 * beat, 0.9 * h.call(2.0), run * 0.5))
