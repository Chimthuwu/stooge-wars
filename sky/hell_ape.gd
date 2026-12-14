extends RefCounted
# What Hell did to the jungle's monkey. The same animal in the same stance as sky/creature.gd builds
# (hunched, knuckles down, heavy brow, muzzle, round ears, curling tail, all at the same points), but
# burnt black, with the face peeled to wet muscle, a mouth too big for it, horns and long claws.
# Only looks: sky/creature.gd moves it. Three meshes (body, two arms) on the Hell creatures' material.

const Beasts = preload("res://sky/hell_beasts.gd")
const Sculpt = preload("res://sky/sculpt.gd")

const FUR := Color(0.055, 0.032, 0.03, 1.0)
const FUR_TIP := Color(0.115, 0.05, 0.036, 1.0)
const FACE := Color(0.3, 0.105, 0.085, 0.7)
const HIDE := Color(0.15, 0.075, 0.06, 1.0)
const GUM := Color(0.2, 0.018, 0.022, 0.7)
const COAL := Color(0.9, 0.2, 0.03, 0.0)

static var meshes := {}

static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

# Matted tufts over an ellipsoid, lying back along the body: what makes it a furred thing and not a doll.
static func _pelt(sc, centre: Vector3, radii: Vector3, count: int, length: float, lie: Vector3) -> void:
	for i in count:
		var u := (i + 0.5) / count
		var a := i * 2.39996
		var y := 1.0 - 2.0 * u
		var r := sqrt(1.0 - y * y)
		var n := Vector3(cos(a) * r, y, sin(a) * r)
		if n.z < -0.55 and n.y < 0.5:
			continue           # the chest and the face are bare
		var wild: float = 0.6 + 0.9 * sc._hash(i, 4.0)
		sc.spike(centre + n * radii * 0.9, (n * 0.45 + lie).normalized() * length * wild, 0.042, FUR if i % 3 else FUR_TIP, Vector3(0, -length * 0.3, 0), 3)

static func _body(alpha: bool):
	var sc = Sculpt.new(8.0 if alpha else 5.0)
	var wide := 1.22 if alpha else 1.0
	sc.tube([[_v(0, 0.36, 0.16), 0.1, 0.1], [_v(0, 0.46, 0.06), 0.19 * wide, 0.17], [_v(0, 0.66, 0.02), 0.2 * wide, 0.16], [_v(0, 0.86, -0.02), 0.29 * wide, 0.22], [_v(0, 1.0, -0.03), 0.3 * wide, 0.19], [_v(0, 1.1, -0.1), 0.13, 0.13]], FUR, 9, 0.1)
	# Starved through: breastbone and ribs standing out of a chest with no fur on it.
	sc.blob(_v(0, 0.84, -0.17), _v(0.17 * wide, 0.19, 0.07), HIDE, 0.1, 4, 8)
	for s in [-1.0, 1.0]:
		for k in 4:
			var y := 0.94 - k * 0.075
			sc.tube([[_v(s * 0.02, y, -0.245), 0.013, 0.013], [_v(s * 0.11 * wide, y + 0.02, -0.235), 0.016, 0.016], [_v(s * 0.21 * wide, y - 0.02, -0.13), 0.0, 0.0]], Beasts.BONE if alpha else HIDE.lightened(0.12), 4, 0.05)
	_pelt(sc, _v(0, 0.98, 0.02), _v(0.34 * wide, 0.2, 0.22), 46 if alpha else 34, 0.24 if alpha else 0.19, _v(0, -0.25, 0.8))
	_pelt(sc, _v(0, 0.6, 0.05), _v(0.22 * wide, 0.26, 0.2), 26, 0.16, _v(0, -0.7, 0.45))
	# The head, set low and forward. Brow like a shelf.
	sc.blob(_v(0, 1.14, -0.14), _v(0.185, 0.18, 0.185), FUR, 0.08, 5, 9)
	_pelt(sc, _v(0, 1.16, -0.1), _v(0.19, 0.17, 0.17), 20, 0.13, _v(0, 0.25, 0.8))
	sc.blob(_v(0, 1.11, -0.28), _v(0.14, 0.13, 0.075), FACE, 0.08, 4, 8)
	sc.tube([[_v(-0.17, 1.19, -0.26), 0.03, 0.03], [_v(-0.08, 1.235, -0.345), 0.045, 0.045], [_v(0, 1.2, -0.355), 0.035, 0.035], [_v(0.08, 1.235, -0.345), 0.045, 0.045], [_v(0.17, 1.19, -0.26), 0.03, 0.03]], HIDE, 6, 0.1)
	# The muzzle, split: lips gone, gums and every tooth showing, jaw hung open on strings.
	sc.blob(_v(0, 1.055, -0.385), _v(0.1, 0.06, 0.09), FACE, 0.08, 4, 8)
	sc.blob(_v(0, 0.995, -0.37), _v(0.085, 0.06, 0.07), Beasts.VOID, 0.05, 3, 8)
	sc.tube([[_v(-0.12, 1.02, -0.24), 0.03, 0.025], [_v(-0.085, 0.94, -0.37), 0.03, 0.025], [_v(0, 0.915, -0.44), 0.035, 0.025], [_v(0.085, 0.94, -0.37), 0.03, 0.025], [_v(0.12, 1.02, -0.24), 0.03, 0.025]], GUM, 5, 0.08)
	for k in 7:
		var a := (k - 3) * 0.34
		var fang := absf(k - 3) == 2
		sc.spike(_v(sin(a) * 0.092, 1.03, -0.37 - cos(a) * 0.09), _v(0, -0.115 if fang else -0.05, -0.008), 0.017 if fang else 0.012, Beasts.TOOTH, Vector3.ZERO, 4)
		sc.spike(_v(sin(a) * 0.085, 0.93, -0.36 - cos(a) * 0.08), _v(0, 0.085 if fang else 0.042, -0.006), 0.015 if fang else 0.011, Beasts.TOOTH, Vector3.ZERO, 4)
	for k in 3:
		Beasts._drip(sc, _v(-0.05 + k * 0.05, 0.91, -0.43), 0.07 + 0.04 * (k % 2))
	for s in [-1.0, 1.0]:
		sc.blob(_v(s * 0.034, 1.085, -0.468), _v(0.014, 0.018, 0.012), Beasts.VOID, 0.0, 2, 5)
		# Eyes: pits, with a coal at the bottom of each.
		sc.blob(_v(s * 0.078, 1.165, -0.335), _v(0.042, 0.036, 0.026), Beasts.VOID, 0.05, 3, 7)
		sc.blob(_v(s * 0.078, 1.162, -0.356), _v(0.017, 0.014, 0.012), COAL, 0.0, 3, 6)
		# The ears are still a monkey's; one is torn.
		sc.blob(_v(s * 0.215, 1.15, -0.1), _v(0.035, 0.095 if s < 0.0 else 0.06, 0.07), HIDE, 0.12, 4, 7)
		sc.blob(_v(s * 0.235, 1.15, -0.115), _v(0.02, 0.06 if s < 0.0 else 0.035, 0.045), FACE, 0.1, 3, 6)
		if alpha:         # a ram's horns: out, round and forward
			sc.tube([[_v(s * 0.1, 1.27, -0.14), 0.075, 0.075], [_v(s * 0.27, 1.43, -0.02), 0.07, 0.07], [_v(s * 0.46, 1.38, 0.06), 0.055, 0.055], [_v(s * 0.53, 1.18, -0.02), 0.042, 0.042], [_v(s * 0.49, 1.05, -0.2), 0.026, 0.026], [_v(s * 0.4, 1.04, -0.36), 0.0, 0.0]], Beasts.BONE, 7, 0.14)
		else:             # small ones, newly through the skin
			sc.spike(_v(s * 0.09, 1.28, -0.21), _v(s * 0.05, 0.16, -0.02), 0.034, Beasts.BONE, _v(0, 0.02, 0.07), 5)
			sc.blob(_v(s * 0.09, 1.28, -0.21), _v(0.042, 0.02, 0.042), GUM, 0.1, 2, 6)
		# Legs bent, feet flat, long toes.
		var hip := _v(s * 0.16 * wide, 0.47, 0.06)
		var knee := _v(s * 0.28 * wide, 0.29, -0.12)
		var foot := _v(s * 0.24 * wide, 0.05, -0.04)
		sc.tube([[hip, 0.12, 0.12], [hip.lerp(knee, 0.55), 0.11, 0.11], [knee, 0.065, 0.065], [knee.lerp(foot, 0.5), 0.06, 0.06], [foot, 0.05, 0.05], [foot + _v(0, -0.01, -0.13), 0.055, 0.03]], FUR, 7, 0.12)
		for k in 3:
			sc.spike(foot + _v((k - 1) * 0.045, -0.01, -0.12), _v((k - 1) * 0.03, -0.02, -0.16), 0.02, Beasts.BONE, Vector3.ZERO, 4)
	# Vertebrae through the back. On the big one they are spines, with the heat showing at their roots.
	for k in 7:
		var u := k / 6.0
		var p := _v(0, lerpf(1.1, 0.5, u), lerpf(0.11, 0.24, sin(u * PI * 0.8)))
		sc.spike(p, _v(0, 0.06, 0.1) * (2.3 - u if alpha else 0.75), 0.045 if alpha else 0.026, Beasts.BONE, _v(0, 0.03, 0.03), 4)
		if alpha and k % 2 == 0:
			sc.blob(p + _v(0.05, 0, -0.01), _v(0.03, 0.045, 0.02), COAL * Color(0.5, 0.5, 0.5, 1), 0.2, 2, 5)
	# The wound that did not close.
	sc.blob(_v(0.16 * wide, 0.68, -0.1), _v(0.055, 0.1, 0.05), Beasts.WET, 0.25, 3, 7)
	for k in 3:
		sc.spike(_v(0.14 * wide, 0.74 - k * 0.055, -0.13), _v(0.1, 0.0, -0.03), 0.011, Beasts.BONE, Vector3.ZERO, 3)
	# The tail, bald and jointed, curling over as it always did.
	var tail: Array = []
	for i in 9:
		var t := i / 8.0
		tail.append([_v(0.03 * sin(i), 0.42 + 0.68 * t * t, 0.18 + 0.52 * sin(t * 2.3)), 0.058 - 0.042 * t, 0.058 - 0.042 * t, FUR if i < 4 else HIDE])
	sc.tube(tail, FUR, 6, 0.14)
	sc.spike(tail[-1][0], _v(0, 0.02, -0.14), 0.026, Beasts.BONE, _v(0, 0.05, 0), 4)
	if alpha:
		# Someone chained it once. The collar stayed.
		sc.tube([[_v(-0.2, 1.06, 0.02), 0.03, 0.04], [_v(-0.15, 1.0, -0.2), 0.03, 0.04], [_v(0, 0.98, -0.26), 0.03, 0.04], [_v(0.15, 1.0, -0.2), 0.03, 0.04], [_v(0.2, 1.06, 0.02), 0.03, 0.04]], Beasts.METAL, 5, 0.0)
		for k in 5:
			sc.blob(_v(0.02 * (k % 2), 0.93 - k * 0.055, -0.28), _v(0.022, 0.034, 0.014) if k % 2 else _v(0.012, 0.034, 0.024), Beasts.METAL, 0.0, 2, 5)
	return sc

static func _arm(s: float, alpha: bool):
	var sc = Sculpt.new(12.0 + s)
	var thick := 1.3 if alpha else 1.0
	var shoulder := _v(s * (0.36 if alpha else 0.3), 0.98, -0.02)
	var elbow := _v(s * (0.62 if alpha else 0.52), 0.62, -0.06)
	var hand := _v(s * (0.56 if alpha else 0.48), 0.24, -0.3)
	sc.tube([[shoulder, 0.1 * thick, 0.1 * thick], [shoulder.lerp(elbow, 0.5), 0.085 * thick, 0.085 * thick], [elbow, 0.055 * thick, 0.055 * thick], [elbow.lerp(hand, 0.4), 0.07 * thick, 0.07 * thick], [hand, 0.045 * thick, 0.045 * thick]], FUR, 7, 0.12)
	_pelt(sc, shoulder, _v(0.12, 0.12, 0.12) * thick, 14, 0.17, _v(s * 0.2, -0.6, 0.4))
	for k in 9:
		var u := k / 8.0
		sc.spike(shoulder.lerp(elbow, u) + _v(s * 0.05, 0, 0.03), _v(s * 0.05, -0.13, 0.1), 0.034, FUR if k % 2 else FUR_TIP, Vector3.ZERO, 3)
		sc.spike(elbow.lerp(hand, u * 0.8) + _v(s * 0.03, 0, 0.04), _v(0, -0.12, 0.09), 0.03, FUR, Vector3.ZERO, 3)
	sc.spike(elbow + _v(0, 0, 0.03), _v(s * 0.05, 0.06, 0.13) * thick, 0.03, Beasts.BONE, Vector3.ZERO, 4)
	sc.blob(hand + _v(0, -0.03, -0.03), _v(0.075, 0.055, 0.08) * thick, HIDE, 0.1, 3, 7)
	# The claws are most of the hand.
	for k in 4:
		var x := (k - 1.5) * 0.042 * thick
		sc.tube([[hand + _v(x, -0.03, -0.08), 0.02, 0.02], [hand + _v(x * 1.3, -0.04, -0.17), 0.017, 0.017]], HIDE, 5, 0.05)
		sc.spike(hand + _v(x * 1.3, -0.04, -0.16), _v(x * 0.5, -0.05, -0.2 if alpha else -0.16), 0.017, Beasts.BONE, _v(0, -0.09, 0.02), 4)
	return sc

static func _mesh(part: String, alpha: bool) -> ArrayMesh:
	var key := part + ("!" if alpha else "")
	if not meshes.has(key):
		var s := -1.0 if part == "left" else 1.0
		meshes[key] = _body(alpha).to_mesh() if part == "body" else _arm(s, alpha).to_mesh(_pivot(s, alpha))
	return meshes[key]

static func _pivot(s: float, alpha: bool) -> Vector3:
	return _v(s * (0.36 if alpha else 0.3), 0.98, -0.02)

# Puts the meshes under `rig` and returns {body, left, right}.
static func build(rig: Node3D, alpha: bool) -> Dictionary:
	var parts := {}
	for part in ["body", "left", "right"]:
		var node := MeshInstance3D.new()
		node.mesh = _mesh(part, alpha)
		node.material_override = Beasts.material()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part == "body":
			rig.add_child(node)
		else:
			node.position = _pivot(-1.0 if part == "left" else 1.0, alpha)
			parts.body.add_child(node)
		parts[part] = node
	return parts

# `wind` 0 to 1 rears it up with both arms over its head; `rush` 0 to 1 throws it forward, claws out.
static func pose(parts: Dictionary, age: float, moving: float, wind: float, rush: float, flashed: bool) -> void:
	var body: Node3D = parts.body
	var stride := sin(age * 13.0) * moving
	body.rotation.x = 0.1 * stride + 0.42 * wind - 0.62 * rush
	body.rotation.z = 0.07 * sin(age * 6.5) * moving + 0.09 * sin(age * 55.0) * wind
	body.position.y = absf(sin(age * 13.0)) * 0.16 * moving + 0.06 * wind + 0.1 * rush
	for side in ["left", "right"]:
		var s := -1.0 if side == "left" else 1.0
		var arm: Node3D = parts[side]
		arm.rotation.x = s * 0.75 * stride + 2.5 * wind + 1.5 * rush
		arm.rotation.z = s * (0.55 * wind + 0.25 * rush)
	var skin := Beasts.material(flashed)
	for part in parts.values():
		part.material_override = skin
