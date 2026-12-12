extends RefCounted
# The bestiary of Crawling Out of Hell: seven creatures, each a hand-built set of connected parts
# (see sculpt.gd) with its own skeleton, gait and attack animation. Nothing here is shared with the
# creatures of the open worlds. Meshes are built once per kind and shared by every one alive; one lit
# material covers them all, so a fight of ten is ten small trees of meshes on one material.
#
# Every model faces -z, stands with its feet at -size (the collision sphere's bottom) and is built in
# metres. A part is [name, parent, pivot (model space), Sculpt]; the first is the root.

const Sculpt = preload("res://sky/sculpt.gd")

const HIDE := Color(0.32, 0.14, 0.11, 1.0)       # burnt flesh
const HIDE_DARK := Color(0.19, 0.10, 0.10, 1.0)  # cracked hide
const HIDE_PALE := Color(0.50, 0.40, 0.36, 1.0)  # necrotic, bruised, stretched skin
const BONE := Color(0.46, 0.38, 0.28, 1.0)       # aged bone
const TOOTH := Color(0.62, 0.54, 0.38, 1.0)
const WET := Color(0.46, 0.05, 0.07, 0.7)        # exposed tissue, glistening
const BLOOD := Color(0.42, 0.02, 0.035, 0.7)     # fresh, dripping
const VOID := Color(0.015, 0.008, 0.012, 0.95)  # a mouth, a socket
const SINEW := Color(0.36, 0.10, 0.10, 0.7)
const METAL := Color(0.17, 0.16, 0.19, 0.8)      # dark metallic growth
const EMBER := Color(1.0, 0.30, 0.05, 0.0)       # internal light
const SICK := Color(0.55, 0.62, 0.18, 0.0)       # diseased light

const LOOKS := ["hell_imp", "hell_crawler", "flayed", "abomination", "spitter", "stalker", "archfiend", "hound", "mourner", "priest"]

static var rigs: Dictionary = {}
static var materials: Dictionary = {}

const FLESH_CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform float flash = 0.0;
uniform vec3 rim_colour = vec3(0.55, 0.12, 0.05);
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float id = COLOR.a;
	vec3 base = COLOR.rgb;
	float grain = fract(sin(dot(floor(spot * 16.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	// Bruising and mottle: slow patches of violet and jaundice across anything that is not wound or bone.
	float patch = sin(spot.x * 5.3 + spot.y * 3.1) * sin(spot.z * 4.7 - spot.y * 2.3);
	if (id > 0.5) {
		base = mix(base, base * vec3(0.8, 0.62, 0.95) + vec3(0.02, 0.0, 0.05), clamp(patch * 1.6, 0.0, 1.0));
		base = mix(base, base * vec3(1.1, 1.05, 0.7), clamp(-patch * 1.4, 0.0, 0.6));
	}
	base *= 0.88 + 0.2 * grain;
	ALBEDO = base;
	// Wound tissue (alpha 0.7) is wet and glassy; bone and hide are dry and dull.
	bool wet = id > 0.6 && id < 0.8;
	ROUGHNESS = wet ? 0.12 : (id > 0.9 ? 0.9 : 0.55);
	SPECULAR = wet ? 0.95 : (id > 0.9 ? 0.15 : 0.45);
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	vec3 light = rim_colour * edge * 0.6 + vec3(0.25, 0.3, 0.38) * edge * 0.25 + base * 0.34;   // a little of its own, or it is a hole in the dark
	if (wet) {
		light += vec3(0.5, 0.1, 0.1) * edge * 0.5;
	}
	if (id < 0.5) {
		float pulse = 0.75 + 0.25 * sin(TIME * 2.3 + spot.x * 5.0 + spot.y * 3.0);
		light += base * (1.9 * pulse);
		ALBEDO = base * 0.15;
	}
	light += vec3(1.0, 0.9, 0.8) * flash * 1.4;
	EMISSION = light;
}
"""

static func material(flashed: bool = false) -> ShaderMaterial:
	var key := "flash" if flashed else "flesh"
	if not materials.has(key):
		var shader := Shader.new()
		shader.code = FLESH_CODE
		var made := ShaderMaterial.new()
		made.shader = shader
		made.set_shader_parameter("flash", 1.0 if flashed else 0.0)
		materials[key] = made
	return materials[key]

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

# A claw/finger fan: n spikes from a hand, spread by `fan`.
static func _claws(sc, at: Vector3, count: int, length: float, radius: float, spread: float, point: Vector3, colour: Color) -> void:
	for i in count:
		var u := (i - (count - 1) * 0.5) / maxf(1.0, count - 1.0)
		sc.spike(at + v(u * spread, 0, 0), point * length + v(u * 0.12, 0, 0), radius, colour, v(0, -length * 0.25, -length * 0.15), 3)

static func _row_of_teeth(sc, from: Vector3, to: Vector3, count: int, length: float, down: Vector3, colour: Color) -> void:
	for i in count:
		var u := i / maxf(1.0, count - 1.0)
		var jitter := 0.65 + 0.7 * fposmod(sin(i * 12.9 + length * 7.0) * 437.5, 1.0)
		sc.spike(from.lerp(to, u), down * length * jitter, 0.022 + 0.01 * jitter, colour, v(0, 0, -0.02), 3)


# ---- shared horror anatomy: torn strips, drips, seams and open mouths ----------------------------

# Strips of skin or shroud hanging from `root`: each a twisting, thin triangular tube, torn to a point.
static func _shreds(sc, root: Vector3, count: int, length: float, wide: float, colour: Color, salt: float) -> void:
	for i in count:
		var u := (i + 0.5) / count
		var r1 := fposmod(sin(i * 12.9 + salt) * 437.5, 1.0)
		var r2 := fposmod(sin(i * 7.3 + salt * 2.0) * 951.1, 1.0)
		var base := root + v((u - 0.5) * wide, 0.0, (r2 - 0.5) * 0.1)
		var l := length * (0.45 + 0.8 * r1)
		var sway := (r2 - 0.5) * 0.3
		sc.tube([[base, 0.045, 0.012], [base + v(sway * 0.5, -l * 0.35, 0.05), 0.05, 0.01], [base + v(-sway, -l * 0.7, -0.03), 0.03, 0.008], [base + v(sway * 1.4, -l, 0.04), 0.0, 0.0]], colour, 3, 0.2)

static func _drip(sc, at: Vector3, length: float) -> void:
	sc.tube([[at, 0.012, 0.012], [at + v(0, -length * 0.8, 0), 0.01, 0.01], [at + v(0, -length, 0), 0.022, 0.022], [at + v(0, -length - 0.04, 0), 0.0, 0.0]], BLOOD, 4, 0.0)

# A seam sewn shut with crossing thread, from `a` to `b`.
static func _stitches(sc, a: Vector3, b: Vector3, count: int, across: Vector3) -> void:
	sc.tube([[a, 0.008, 0.008], [b, 0.008, 0.008]], VOID, 3, 0.0)
	for i in count:
		var p := a.lerp(b, (i + 0.5) / count)
		sc.spike(p - across * 0.5, across, 0.007, BONE, Vector3.ZERO, 3)

# No face: an open maw ringed with teeth pointing in, `facing` its outward direction.
static func _maw(sc, centre: Vector3, wide: float, tall: float, facing: Vector3) -> void:
	sc.blob(centre, v(wide, tall, wide * 0.5), VOID, 0.05, 3, 8, v(PI / 2, 0, 0) if absf(facing.y) < 0.5 else Vector3.ZERO)
	for i in 10:
		var a := i * TAU / 10.0
		var rim := centre + v(cos(a) * wide * 0.9, sin(a) * tall * 0.9, 0.0) + facing * 0.02
		var inward := v(-cos(a) * wide, -sin(a) * tall, 0.0) * 0.55 + facing * 0.03
		sc.spike(rim, inward, 0.012 + 0.008 * fposmod(sin(i * 5.1), 1.0), TOOTH, Vector3.ZERO, 3)

# ---------------------------------------------------------------- the imp

static func _imp() -> Array:
	var body = Sculpt.new(1.0)
	# A long, hunched spine, narrow chest and the vertebrae standing out of the back.
	body.tube([[v(0, -0.22, 0.30), 0.20, 0.16], [v(0, 0.02, 0.22), 0.25, 0.18], [v(0, 0.30, 0.04), 0.30, 0.20], [v(0.03, 0.56, -0.18), 0.26, 0.18], [v(0.05, 0.74, -0.36), 0.11, 0.10]], HIDE, 6, 0.08)
	for i in 6:
		var u := i / 5.0
		body.spike(v(0, -0.12 + u * 0.8, 0.28 - u * 0.5), v(0, 0.16 + 0.1 * sin(i * 2.3), 0.22 + 0.08 * u), 0.04, BONE, v(0, 0, 0.1), 3)
	for i in 4:
		var y := 0.08 + i * 0.14
		body.spike(v(0.20, y, -0.02 - i * 0.04), v(0.20, -0.12, -0.16), 0.032, BONE, v(0.0, -0.12, 0.0), 3)
		body.spike(v(-0.22, y + 0.03, -0.04 - i * 0.04), v(-0.16, -0.1, -0.2), 0.03, BONE, v(0.0, -0.1, 0.0), 3)
	body.blob(v(0.20, 0.24, -0.02), v(0.10, 0.15, 0.10), WET, 0.2, 3, 6)       # a wound in the flank
	body.blob(v(-0.34, 0.64, -0.12), v(0.19, 0.15, 0.17), HIDE_DARK, 0.2, 3, 6)  # shoulders: not level
	body.blob(v(0.30, 0.54, -0.10), v(0.14, 0.12, 0.13), HIDE, 0.2, 3, 6)
	body.spike(v(0.30, 0.62, -0.1), v(-0.14, 0.2, 0.18), 0.05, BONE, v(0, 0.1, 0.08), 3)
	body.blob(v(0, -0.2, 0.3), v(0.22, 0.16, 0.2), HIDE_DARK, 0.15, 3, 6)
	# The spine runs on as a tail with a barb.
	body.tube([[v(0, -0.2, 0.34), 0.11, 0.10], [v(0, -0.32, 0.8), 0.08, 0.075], [v(0.08, -0.62, 1.3), 0.055, 0.05], [v(0.0, -0.58, 1.8), 0.035, 0.035], [v(-0.06, -0.38, 2.1), 0.0, 0.0]], HIDE_DARK, 5, 0.05)
	body.spike(v(0.0, -0.58, 1.78), v(0.18, 0.1, 0.1), 0.04, BONE, Vector3.ZERO, 3)
	body.spike(v(0.0, -0.58, 1.78), v(-0.2, 0.12, 0.1), 0.035, BONE, Vector3.ZERO, 3)
	var head = Sculpt.new(2.0)
	head.blob(v(0, 0.88, -0.56), v(0.15, 0.30, 0.15), HIDE_DARK, 0.12, 4, 6, v(PI / 2 + 0.12, 0, 0))
	head.blob(v(0, 0.80, -0.46), v(0.12, 0.14, 0.13), HIDE, 0.12, 3, 6)
	head.blob(v(0.10, 0.96, -0.68), v(0.045, 0.04, 0.05), EMBER, 0.0, 2, 5)
	head.blob(v(-0.10, 0.96, -0.68), v(0.04, 0.035, 0.04), EMBER, 0.0, 2, 5)
	head.spike(v(0.07, 1.00, -0.50), v(0.12, 0.26, 0.42), 0.055, BONE, v(0, 0.18, 0.35), 4)
	head.spike(v(-0.07, 1.00, -0.50), v(-0.10, 0.12, 0.30), 0.06, BONE, v(0, 0.08, 0.22), 4)   # a broken one
	head.spike(v(0.0, 0.98, -0.40), v(0, 0.05, 0.36), 0.03, BONE, v(0, 0.1, 0.2), 3)
	_row_of_teeth(head, v(-0.09, 0.78, -0.76), v(0.09, 0.78, -0.76), 5, 0.12, v(0, -1, 0), TOOTH)
	var jaw = Sculpt.new(3.0)
	jaw.tube([[v(0, 0.76, -0.46), 0.07, 0.05], [v(0.01, 0.70, -0.66), 0.085, 0.045], [v(0.0, 0.62, -0.9), 0.05, 0.035]], HIDE_DARK, 5, 0.05)
	_row_of_teeth(jaw, v(-0.05, 0.69, -0.72), v(0.05, 0.62, -0.88), 4, 0.09, v(0, 1, 0), TOOTH)
	jaw.spike(v(0.07, 0.68, -0.8), v(0.02, 0.16, -0.1), 0.03, BONE, Vector3.ZERO, 3)
	var arm_l = _imp_arm(-1.0, 0.62, 3.0)
	var arm_r = _imp_arm(1.0, 0.72, 4.0)
	var leg_l = _imp_leg(-1.0, 5.0)
	var leg_r = _imp_leg(1.0, 6.0)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 0.76, -0.40), head], ["jaw", "head", v(0, 0.76, -0.46), jaw],
		["arm_l", "body", v(-0.33, 0.62, -0.12), arm_l], ["arm_r", "body", v(0.30, 0.56, -0.10), arm_r],
		["leg_l", "body", v(-0.17, -0.22, 0.26), leg_l], ["leg_r", "body", v(0.17, -0.22, 0.26), leg_r]]

static func _imp_arm(side: float, length: float, salt: float):
	var arm = Sculpt.new(salt)
	var s := side
	arm.tube([[v(s * 0.33, 0.62, -0.12), 0.09, 0.08], [v(s * 0.46, 0.18, -0.2), 0.07, 0.06], [v(s * 0.44, -0.2, -0.46), 0.06, 0.055], [v(s * 0.44, -0.2 - length * 0.5, -0.7), 0.06, 0.05]], HIDE_DARK, 5, 0.08)
	arm.spike(v(s * 0.46, 0.18, -0.2), v(s * 0.12, 0.02, 0.22), 0.04, BONE, v(0, 0.1, 0.1), 3)   # elbow spur
	arm.blob(v(s * 0.44, -0.2 - length * 0.5, -0.74), v(0.15, 0.1, 0.15), HIDE, 0.18, 3, 6)
	_claws(arm, v(s * 0.44, -0.2 - length * 0.5, -0.82), 4, 0.5, 0.032, 0.19, v(0, -0.45, -0.9), BONE)
	return arm

static func _imp_leg(side: float, salt: float):
	var leg = Sculpt.new(salt)
	var s := side
	leg.tube([[v(s * 0.17, -0.22, 0.26), 0.13, 0.12], [v(s * 0.21, -0.52, 0.04), 0.09, 0.09], [v(s * 0.17, -0.82, 0.32), 0.05, 0.05], [v(s * 0.17, -1.0, 0.1), 0.045, 0.045], [v(s * 0.17, -1.02, -0.18), 0.04, 0.03]], HIDE_DARK, 5, 0.1)
	for i in 3:
		leg.spike(v(s * (0.17 + (i - 1) * 0.045), -1.0, -0.14), v(0, -0.02, -0.2), 0.026, BONE, Vector3.ZERO, 3)
	return leg

# ---------------------------------------------------------------- the crawler

static func _crawler() -> Array:
	var body = Sculpt.new(11.0)
	# A long ribcage, low and heavy, the vertebrae bare along the top.
	body.tube([[v(0.0, -0.1, 0.95), 0.10, 0.10], [v(0.0, 0.0, 0.62), 0.28, 0.24], [v(0.02, 0.06, 0.2), 0.40, 0.30], [v(0.0, 0.06, -0.2), 0.38, 0.30], [v(-0.02, 0.0, -0.55), 0.25, 0.22], [v(0.0, -0.06, -0.7), 0.12, 0.12]], HIDE_DARK, 7, 0.1)
	for i in 8:
		var z := 0.78 - i * 0.2
		body.spike(v(0.0, 0.2 - 0.05 * absf(sin(i)), z), v(0.0, 0.2 + 0.1 * fposmod(sin(i * 9.1), 1.0), 0.12), 0.045, BONE, v(0, 0.02, 0.1), 3)
		if i > 0 and i < 7:
			# Ribs that have burst through the hide, the left side more than the right.
			body.spike(v(0.30, 0.02, z), v(0.22, -0.28, -0.04), 0.035, BONE, v(0.1, -0.1, 0.0), 3)
			if i % 2 == 0:
				body.spike(v(-0.30, 0.02, z - 0.04), v(-0.2, -0.3, 0.0), 0.035, BONE, v(-0.1, -0.1, 0.0), 3)
	body.blob(v(-0.22, 0.02, 0.1), v(0.16, 0.16, 0.20), WET, 0.2, 3, 6)
	body.blob(v(-0.25, 0.02, 0.1), v(0.07, 0.08, 0.11), EMBER, 0.1, 3, 5)     # something burning inside the wound
	_shreds(body, v(0.0, 0.2, 0.2), 6, 0.5, 0.5, HIDE_PALE, 11.0)             # skin hanging off the back, torn
	_shreds(body, v(0.28, 0.0, 0.5), 3, 0.4, 0.3, SINEW, 12.0)
	_drip(body, v(-0.3, -0.12, 0.12), 0.5)
	_drip(body, v(0.3, -0.2, -0.2), 0.35)
	body.blob(v(0.18, 0.12, 0.45), v(0.13, 0.1, 0.16), SINEW, 0.2, 3, 6)
	body.tube([[v(0, -0.1, 0.95), 0.07, 0.07], [v(0.0, -0.2, 1.4), 0.05, 0.05], [v(0.1, -0.1, 1.9), 0.0, 0.0]], HIDE_DARK, 4, 0.05)
	var head = Sculpt.new(12.0)
	# A head that hangs low and forward, mostly jaw.
	head.blob(v(0, -0.12, -0.92), v(0.17, 0.26, 0.17), HIDE, 0.14, 3, 6, v(PI / 2 + 0.3, 0, 0))
	# No face: the front of the skull is a split, a cluster of milky blind pits and one trapped light.
	_maw(head, v(0, -0.2, -1.07), 0.12, 0.05, v(0, 0, -1))
	head.blob(v(0.09, 0.0, -1.0), v(0.03, 0.025, 0.03), VOID, 0.0, 2, 5)
	head.blob(v(-0.1, -0.02, -0.98), v(0.022, 0.018, 0.022), VOID, 0.0, 2, 5)
	head.blob(v(0.0, 0.04, -0.98), v(0.012, 0.01, 0.012), EMBER, 0.0, 2, 4)
	_drip(head, v(0.06, -0.24, -1.1), 0.3)
	_drip(head, v(-0.05, -0.25, -1.12), 0.18)
	head.spike(v(0.1, 0.02, -0.84), v(0.12, 0.2, 0.3), 0.045, BONE, v(0, 0.1, 0.2), 3)
	head.spike(v(-0.1, 0.02, -0.84), v(-0.2, 0.14, 0.22), 0.04, BONE, v(0, 0.08, 0.1), 3)
	var jaw = Sculpt.new(13.0)
	jaw.tube([[v(0, -0.2, -0.82), 0.08, 0.05], [v(0.0, -0.3, -1.05), 0.1, 0.045], [v(0.0, -0.34, -1.32), 0.05, 0.03]], HIDE_DARK, 5, 0.06)
	_row_of_teeth(jaw, v(-0.07, -0.28, -1.12), v(0.07, -0.33, -1.28), 5, 0.12, v(0, 1, 0), TOOTH)
	_row_of_teeth(head, v(-0.09, -0.16, -1.04), v(0.09, -0.2, -1.2), 5, 0.1, v(0, -1, 0), TOOTH)
	var parts: Array = [["body", "", Vector3.ZERO, body], ["head", "body", v(0, -0.05, -0.7), head], ["jaw", "head", v(0, -0.2, -0.84), jaw]]
	# Six limbs: the front pair long and clawed, the rest folded like an insect's, no two the same.
	var hips := [[-1.0, -0.4, 0.34, 21.0], [1.0, -0.4, 0.36, 22.0], [-1.0, 0.12, 0.36, 23.0], [1.0, 0.1, 0.34, 24.0], [-1.0, 0.62, 0.3, 25.0], [1.0, 0.64, 0.28, 26.0]]
	for i in hips.size():
		var h: Array = hips[i]
		var leg = Sculpt.new(h[3])
		var s: float = h[0]
		var z: float = h[1]
		var front := i < 2
		var reach := 0.62 if front else 0.4
		var knee := v(s * (h[2] + 0.3), 0.14 if not front else 0.1, z + (-0.2 if front else 0.1))
		var foot := v(s * (h[2] + 0.42 + 0.05 * i), -0.78, z + (-0.55 if front else 0.18 * (i - 3)))
		leg.tube([[v(s * h[2], 0.0, z), 0.17, 0.16], [knee, 0.12, 0.11], [knee.lerp(foot, 0.5) + v(s * 0.04, 0.0, 0), 0.085, 0.075], [foot, 0.05, 0.04]], HIDE_DARK, 6, 0.14)
		leg.spike(knee, v(s * 0.0, 0.2, 0.12), 0.04, BONE, Vector3.ZERO, 3)
		if i % 2 == 0:
			_drip(leg, foot + v(0, 0.0, -0.1), 0.35)
		_claws(leg, foot, 3 if not front else 4, reach * 0.55, 0.028, 0.12, v(s * 0.1, -0.4, -0.7 if front else -0.3), BONE)
		parts.append(["leg%d" % i, "body", v(s * h[2], 0.0, z), leg])
	return parts

# ---------------------------------------------------------------- the flayed

static func _flayed() -> Array:
	var body = Sculpt.new(31.0)
	# Tall and stretched; the ribs and spine show where the skin has come away.
	body.tube([[v(0, -0.6, 0.12), 0.15, 0.12], [v(0, -0.1, 0.06), 0.17, 0.13], [v(0, 0.4, -0.02), 0.2, 0.14], [v(0.02, 0.95, -0.08), 0.22, 0.15], [v(0.02, 1.35, -0.2), 0.1, 0.09]], HIDE_PALE, 6, 0.1)
	for i in 8:
		var y := 0.1 + i * 0.13
		var out := 0.22 + 0.04 * sin(i * 0.8)
		body.spike(v(out * 0.4, y, -0.06 - 0.01 * i), v(0.2, -0.12, -0.14), 0.026, BONE, v(0.06, -0.1, 0), 3)
		if i != 3 and i != 6:
			body.spike(v(-out * 0.4, y + 0.02, -0.06 - 0.01 * i), v(-0.22, -0.1, -0.12), 0.026, BONE, v(-0.06, -0.1, 0), 3)
	for i in 7:
		body.spike(v(0.0, -0.4 + i * 0.22, 0.1 - 0.02 * i), v(0, 0.1, 0.12), 0.03, BONE, Vector3.ZERO, 3)
	body.blob(v(0.0, 0.5, -0.14), v(0.12, 0.28, 0.07), WET, 0.2, 3, 6)   # the chest laid open
	body.blob(v(-0.26, 1.1, -0.1), v(0.12, 0.1, 0.12), SINEW, 0.2, 3, 6)
	body.blob(v(0.0, 0.52, -0.2), v(0.06, 0.12, 0.04), EMBER, 0.1, 3, 5)      # a burning thing inside the open chest
	# The spine twists out of the back, vertebrae off-line, and a rib stands through the skin on one side only.
	for i in 6:
		body.spike(v(0.04 * sin(i * 1.7), -0.3 + i * 0.24, 0.12), v(0.05 * sin(i), 0.16, 0.26), 0.035, BONE, v(0.0, 0.05, 0.1), 3)
	body.spike(v(0.18, 0.3, -0.14), v(0.5, 0.22, -0.2), 0.03, BONE, v(0.1, 0.1, 0.0), 3)
	_shreds(body, v(0.0, -0.45, -0.05), 7, 0.55, 0.4, HIDE_PALE, 31.0)        # skin that did not come all the way off
	_drip(body, v(0.0, 0.25, -0.16), 0.6)
	_drip(body, v(0.12, 0.0, -0.14), 0.4)
	# Tissue hanging from the ribs and hips, in strips.
	for i in 6:
		var x := -0.24 + i * 0.1
		var drop := 0.5 + 0.45 * fposmod(sin(i * 5.7), 1.0)
		body.tube([[v(x, 0.2 - 0.02 * i, -0.14), 0.035, 0.012], [v(x + 0.02, 0.2 - drop * 0.5, -0.17), 0.03, 0.01], [v(x - 0.02, 0.2 - drop, -0.15), 0.0, 0.0]], SINEW, 3, 0.1)
	var head = Sculpt.new(32.0)
	head.blob(v(0.02, 1.62, -0.28), v(0.13, 0.19, 0.15), HIDE_PALE, 0.12, 3, 6, v(0.45, 0, 0.25))
	# Sewn shut: no eyes, a seam across where they were, thread through the lids, one pinprick showing through.
	_stitches(head, v(-0.1, 1.66, -0.41), v(0.12, 1.62, -0.41), 7, v(0, 0.05, 0.0))
	head.blob(v(0.07, 1.62, -0.42), v(0.012, 0.01, 0.01), EMBER, 0.0, 2, 4)
	_maw(head, v(0.0, 1.5, -0.36), 0.07, 0.05, v(0, 0, -1))
	head.spike(v(0.06, 1.78, -0.26), v(0.04, 0.34, 0.22), 0.035, BONE, v(0, 0.1, 0.2), 3)
	head.spike(v(-0.16, 1.7, -0.24), v(-0.1, 0.14, 0.08), 0.03, BONE, Vector3.ZERO, 3)
	head.blob(v(0.0, 1.6, -0.26), v(0.08, 0.09, 0.06), BONE, 0.2, 2, 5)   # skull showing through the cheek
	var jaw = Sculpt.new(33.0)
	# Unhinged: the jaw has come off one side and hangs long.
	jaw.tube([[v(0.0, 1.5, -0.2), 0.06, 0.04], [v(0.04, 1.3, -0.34), 0.07, 0.04], [v(0.1, 1.05, -0.38), 0.045, 0.03], [v(0.14, 0.9, -0.36), 0.025, 0.02]], BONE, 5, 0.06)
	_drip(jaw, v(0.12, 0.95, -0.38), 0.45)
	_drip(jaw, v(0.02, 1.25, -0.4), 0.3)
	_row_of_teeth(jaw, v(-0.04, 1.4, -0.34), v(0.04, 1.25, -0.4), 6, 0.1, v(0, 1, 0.1), TOOTH)
	# Arms to the knees: fingers like blades.
	var arms: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(34.0 + s)
		var long: float = 1.0 if s < 0 else 1.18
		arm.tube([[v(s * 0.22, 1.1, -0.06), 0.07, 0.06], [v(s * 0.34, 0.45, -0.1), 0.05, 0.045], [v(s * 0.3, -0.1 * long, -0.2), 0.04, 0.04], [v(s * 0.3, -0.85 * long, -0.35), 0.035, 0.035]], HIDE_PALE, 5, 0.12)
		for i in 4:
			arm.spike(v(s * (0.27 + i * 0.025), -0.85 * long, -0.36), v(0.0, -0.6 - 0.1 * i, -0.18), 0.018, BONE, v(0, 0, -0.1), 3)
		_shreds(arm, v(s * 0.3, 0.1, -0.12), 3, 0.5, 0.1, HIDE_PALE, 34.0 + s)
		_drip(arm, v(s * 0.28, -0.85 * long - 0.5, -0.5), 0.4)
		arms.append(arm)
	var legs: Array = []
	for s in [-1.0, 1.0]:
		var leg = Sculpt.new(36.0 + s)
		leg.tube([[v(s * 0.12, -0.6, 0.1), 0.09, 0.09], [v(s * 0.15, -1.0, 0.0), 0.06, 0.06], [v(s * 0.13, -1.38, 0.1), 0.04, 0.04], [v(s * 0.14, -1.5, -0.1), 0.04, 0.03], [v(s * 0.14, -1.5, -0.36), 0.03, 0.02]], HIDE_PALE, 5, 0.1)
		legs.append(leg)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 1.4, -0.14), head], ["jaw", "head", v(0, 1.5, -0.2), jaw],
		["arm_l", "body", v(-0.22, 1.1, -0.06), arms[0]], ["arm_r", "body", v(0.22, 1.1, -0.06), arms[1]],
		["leg_l", "body", v(-0.12, -0.6, 0.1), legs[0]], ["leg_r", "body", v(0.12, -0.6, 0.1), legs[1]]]

# ---------------------------------------------------------------- the abomination

static func _abomination() -> Array:
	var body = Sculpt.new(41.0)
	# A great hunched mass, one shoulder swollen and plated, the other withered.
	body.tube([[v(0, -0.9, 0.3), 0.55, 0.45], [v(0, -0.2, 0.2), 0.8, 0.6], [v(0.1, 0.5, 0.0), 0.95, 0.7], [v(0.15, 1.1, -0.2), 0.8, 0.6], [v(0.1, 1.5, -0.45), 0.35, 0.3]], HIDE_DARK, 7, 0.14)
	body.blob(v(0.85, 1.05, -0.1), v(0.5, 0.45, 0.5), HIDE, 0.18, 3, 7)     # the swollen shoulder
	body.plate(v(0.95, 1.5, -0.1), v(0.9, 0.22, 0.75), BONE, 0.18, v(0.0, 0.0, -0.35))
	body.plate(v(1.15, 1.2, -0.2), v(0.55, 0.2, 0.6), BONE, 0.2, v(0.1, 0.2, -0.9))
	body.plate(v(0.7, 0.75, -0.55), v(0.75, 0.7, 0.14), BONE, 0.14, v(0.1, 0.1, 0.2))      # chest plate
	body.plate(v(-0.2, 0.45, -0.6), v(0.55, 0.5, 0.13), BONE, 0.14, v(-0.1, -0.1, -0.15))
	body.plate(v(-0.9, 1.0, -0.15), v(0.5, 0.15, 0.4), METAL, 0.2, v(0, 0, 0.3))
	for i in 7:
		body.spike(v(-0.35 + i * 0.12, 0.7 + 0.08 * sin(i), 0.58), v(0.0, 0.5 + 0.3 * fposmod(sin(i * 7.3), 1.0), 0.45), 0.09, BONE, v(0, 0.2, 0.3), 4)
	for i in 4:
		body.spike(v(-0.35, -0.2 + i * 0.35, -0.5), v(-0.3, -0.1, -0.1), 0.06, BONE, v(0, -0.1, 0), 3)
	body.blob(v(-0.3, 0.1, -0.62), v(0.35, 0.4, 0.15), WET, 0.2, 3, 7)       # torn open
	body.blob(v(-0.28, 0.1, -0.66), v(0.12, 0.2, 0.1), EMBER, 0.0, 2, 5)     # molten inside
	body.blob(v(0.4, -0.4, -0.7), v(0.08, 0.2, 0.06), EMBER, 0.0, 2, 5)
	body.blob(v(-0.75, 0.8, 0.1), v(0.3, 0.3, 0.3), HIDE, 0.2, 3, 6)         # withered shoulder
	var head = Sculpt.new(42.0)
	head.blob(v(0.12, 1.6, -0.85), v(0.34, 0.3, 0.38), HIDE_DARK, 0.15, 3, 7, v(0.2, 0, 0.1))
	head.plate(v(0.12, 1.88, -0.8), v(0.7, 0.12, 0.6), BONE, 0.14, v(0.15, 0, 0.1))
	head.blob(v(0.32, 1.66, -1.15), v(0.07, 0.05, 0.06), EMBER, 0.0, 2, 5)
	head.blob(v(-0.1, 1.68, -1.12), v(0.05, 0.04, 0.05), EMBER, 0.0, 2, 5)
	head.spike(v(0.45, 1.8, -0.8), v(0.5, 0.5, 0.0), 0.12, BONE, v(0, 0.5, -0.4), 5)
	head.spike(v(-0.2, 1.8, -0.8), v(-0.35, 0.3, 0.1), 0.1, BONE, v(0, 0.3, 0.1), 4)
	head.spike(v(0.1, 1.85, -0.6), v(0.0, 0.6, 0.5), 0.07, BONE, v(0, 0.2, 0.4), 4)
	var jaw = Sculpt.new(43.0)
	jaw.tube([[v(0.1, 1.45, -0.7), 0.2, 0.1], [v(0.12, 1.3, -0.95), 0.26, 0.12], [v(0.1, 1.18, -1.2), 0.16, 0.08]], HIDE_DARK, 5, 0.1)
	jaw.spike(v(0.3, 1.3, -1.1), v(0.12, 0.5, -0.1), 0.07, TOOTH, Vector3.ZERO, 4)
	jaw.spike(v(-0.1, 1.3, -1.1), v(-0.05, 0.4, -0.1), 0.06, TOOTH, Vector3.ZERO, 4)
	_row_of_teeth(jaw, v(-0.05, 1.28, -1.0), v(0.28, 1.22, -1.14), 5, 0.2, v(0, 1, 0), TOOTH)
	# Forelimbs: one massive, a club of fused bone; one thin and wrong.
	var big = Sculpt.new(44.0)
	big.tube([[v(0.9, 1.0, -0.1), 0.34, 0.3], [v(1.15, 0.2, -0.3), 0.3, 0.28], [v(1.1, -0.6, -0.65), 0.34, 0.3], [v(1.05, -1.15, -0.85), 0.5, 0.45]], HIDE, 6, 0.16)
	big.blob(v(1.05, -1.3, -0.9), v(0.62, 0.55, 0.6), BONE, 0.22, 3, 7)
	for i in 5:
		big.spike(v(1.05 + (i - 2) * 0.22, -1.15, -1.2), v(0.0, -0.25, -0.5), 0.08, BONE, v(0, -0.1, -0.1), 3)
	big.spike(v(1.2, 0.1, -0.3), v(0.5, 0.2, 0.3), 0.1, BONE, v(0, 0.2, 0.1), 4)
	big.plate(v(1.0, -0.2, -0.45), v(0.5, 0.8, 0.12), BONE, 0.14, v(0.2, 0.2, 0.0))
	var small = Sculpt.new(45.0)
	small.tube([[v(-0.75, 0.8, 0.1), 0.12, 0.1], [v(-0.95, 0.1, -0.15), 0.09, 0.08], [v(-0.9, -0.6, -0.5), 0.07, 0.07], [v(-0.9, -1.0, -0.65), 0.06, 0.05]], HIDE_PALE, 5, 0.12)
	_claws(small, v(-0.9, -1.0, -0.66), 4, 0.5, 0.035, 0.2, v(0, -0.5, -0.5), BONE)
	var legs: Array = []
	for s in [-1.0, 1.0]:
		var leg = Sculpt.new(46.0 + s)
		var thick: float = 1.0 if s < 0 else 1.15
		leg.tube([[v(s * 0.45, -0.7, 0.3), 0.36 * thick, 0.34 * thick], [v(s * 0.55, -1.3, 0.1), 0.3 * thick, 0.28 * thick], [v(s * 0.5, -1.9, 0.3), 0.18, 0.17], [v(s * 0.5, -2.25, 0.0), 0.2, 0.15], [v(s * 0.5, -2.3, -0.5), 0.26, 0.1]], HIDE_DARK, 6, 0.14)
		leg.plate(v(s * 0.62, -1.2, 0.0), v(0.18, 0.7, 0.5), BONE, 0.14)
		for i in 3:
			leg.spike(v(s * (0.38 + i * 0.12), -2.28, -0.5), v(0, -0.02, -0.34), 0.05, BONE, Vector3.ZERO, 3)
		legs.append(leg)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0.1, 1.5, -0.45), head], ["jaw", "head", v(0.1, 1.45, -0.7), jaw],
		["arm_r", "body", v(0.9, 1.0, -0.1), big], ["arm_l", "body", v(-0.75, 0.8, 0.1), small],
		["leg_l", "body", v(-0.45, -0.7, 0.3), legs[0]], ["leg_r", "body", v(0.45, -0.7, 0.3), legs[1]]]

# ---------------------------------------------------------------- the spitter

static func _spitter() -> Array:
	var body = Sculpt.new(51.0)
	# A squat, heavy body on two bent legs; the long throat rises from it.
	body.tube([[v(0, -0.2, 0.7), 0.2, 0.2], [v(0, -0.15, 0.3), 0.55, 0.45], [v(0, 0.0, -0.1), 0.6, 0.5], [v(0, 0.2, -0.4), 0.4, 0.35]], HIDE_DARK, 7, 0.14)
	for i in 6:
		body.spike(v(-0.3 + i * 0.12, 0.4, 0.3 - i * 0.12), v(0, 0.3 + 0.2 * fposmod(sin(i * 5.0), 1.0), 0.12), 0.06, BONE, v(0, 0.1, 0.1), 3)
	body.blob(v(0.35, -0.05, -0.1), v(0.28, 0.3, 0.3), WET, 0.2, 3, 6)       # a pustulent sac
	body.blob(v(0.35, -0.05, -0.1), v(0.1, 0.12, 0.1), SICK, 0.0, 2, 5)
	body.blob(v(-0.38, 0.1, 0.1), v(0.2, 0.22, 0.22), SINEW, 0.2, 3, 6)
	body.tube([[v(0, -0.2, 0.7), 0.14, 0.12], [v(0.1, -0.5, 1.2), 0.08, 0.07], [v(-0.1, -0.7, 1.7), 0.0, 0.0]], HIDE_DARK, 5, 0.08)
	var neck = Sculpt.new(52.0)
	# The throat: long, ribbed, swollen in the middle, the head hanging off the end of it.
	neck.tube([[v(0, 0.2, -0.3), 0.26, 0.24], [v(0.0, 0.7, -0.45), 0.2, 0.2], [v(0.05, 1.2, -0.5), 0.3, 0.3, SINEW], [v(0.0, 1.6, -0.62), 0.22, 0.2], [v(-0.03, 1.8, -0.85), 0.18, 0.17]], HIDE, 7, 0.1)
	for i in 5:
		neck.plate(v(0.0, 0.5 + i * 0.28, -0.45 - 0.04 * i), v(0.5, 0.05, 0.1), BONE, 0.2, v(0, 0, 0.1 * i))
	var sac = Sculpt.new(53.0)
	sac.blob(v(0.05, 1.22, -0.52), v(0.42, 0.45, 0.4), WET, 0.18, 4, 7)
	sac.blob(v(0.05, 1.22, -0.52), v(0.22, 0.25, 0.22), SICK, 0.0, 2, 5)
	var head = Sculpt.new(54.0)
	head.blob(v(-0.03, 1.9, -1.0), v(0.17, 0.3, 0.17), HIDE_DARK, 0.12, 3, 6, v(PI / 2 + 0.2, 0, 0))
	head.blob(v(0.12, 1.98, -1.1), v(0.035, 0.03, 0.035), SICK, 0.0, 2, 5)
	head.spike(v(0.1, 2.05, -0.9), v(0.1, 0.4, 0.3), 0.05, BONE, v(0, 0.1, 0.3), 3)
	var jaw = Sculpt.new(55.0)
	jaw.tube([[v(-0.02, 1.8, -0.88), 0.09, 0.05], [v(-0.02, 1.62, -1.1), 0.12, 0.05], [v(-0.02, 1.5, -1.36), 0.06, 0.04]], BONE, 5, 0.08)
	_row_of_teeth(jaw, v(-0.07, 1.62, -1.12), v(0.05, 1.52, -1.32), 6, 0.13, v(0, 1, 0.1), TOOTH)
	_row_of_teeth(head, v(-0.1, 1.82, -1.12), v(0.08, 1.8, -1.3), 5, 0.12, v(0, -1, 0), TOOTH)
	var legs: Array = []
	for s in [-1.0, 1.0]:
		var leg = Sculpt.new(56.0 + s)
		leg.tube([[v(s * 0.35, -0.2, 0.3), 0.2, 0.19], [v(s * 0.55, -0.55, 0.1), 0.15, 0.14], [v(s * 0.45, -0.9, 0.5), 0.09, 0.09], [v(s * 0.45, -1.15, 0.0), 0.09, 0.07], [v(s * 0.45, -1.2, -0.3), 0.07, 0.04]], HIDE_DARK, 5, 0.12)
		for i in 3:
			leg.spike(v(s * (0.38 + i * 0.07), -1.18, -0.28), v(0, -0.02, -0.25), 0.03, BONE, Vector3.ZERO, 3)
		legs.append(leg)
	return [["body", "", Vector3.ZERO, body], ["neck", "body", v(0, 0.2, -0.3), neck], ["sac", "neck", v(0.05, 1.22, -0.52), sac],
		["head", "neck", v(-0.03, 1.8, -0.85), head], ["jaw", "head", v(-0.02, 1.8, -0.88), jaw],
		["leg_l", "body", v(-0.35, -0.2, 0.3), legs[0]], ["leg_r", "body", v(0.35, -0.2, 0.3), legs[1]]]

# ---------------------------------------------------------------- the stalker

static func _stalker() -> Array:
	var body = Sculpt.new(61.0)
	var dark := Color(0.07, 0.06, 0.07, 1.0)
	# Skeletal, folded, almost all limb. Dark enough to lose against the stone.
	body.tube([[v(0, -0.5, 0.35), 0.1, 0.09], [v(0, -0.1, 0.1), 0.14, 0.11], [v(0.02, 0.4, -0.2), 0.16, 0.12], [v(0.04, 0.8, -0.5), 0.13, 0.11]], dark, 5, 0.1)
	for i in 8:
		body.spike(v(0.0, -0.3 + i * 0.16, 0.2 - i * 0.1), v(0, 0.06, 0.14), 0.026, BONE, Vector3.ZERO, 3)
		body.spike(v(0.12, -0.05 + i * 0.1, 0.0 - i * 0.06), v(0.2, -0.1, -0.06), 0.02, BONE, v(0.05, -0.1, 0), 3)
		body.spike(v(-0.12, -0.05 + i * 0.1, 0.0 - i * 0.06), v(-0.2, -0.1, -0.06), 0.02, BONE, v(-0.05, -0.1, 0), 3)
	body.blob(v(0.0, -0.5, 0.35), v(0.17, 0.14, 0.16), dark, 0.15, 3, 6)
	# A neck far too long and thin, and the ribs bare on one side only.
	body.tube([[v(0.04, 0.8, -0.5), 0.06, 0.06], [v(0.02, 0.95, -0.62), 0.035, 0.035], [v(0.0, 1.02, -0.72), 0.03, 0.03]], dark, 4, 0.08)
	for i in 6:
		body.spike(v(0.14, -0.05 + i * 0.11, -0.02 - i * 0.05), v(0.3, -0.06, -0.12), 0.022, BONE, v(0.1, -0.1, 0), 3)
	body.blob(v(0.1, 0.2, -0.12), v(0.07, 0.14, 0.05), WET, 0.2, 3, 5)
	_shreds(body, v(0.0, 0.55, -0.1), 6, 0.9, 0.35, Color(0.1, 0.08, 0.09, 1.0), 61.0)   # a ragged rag of skin
	_drip(body, v(0.0, 0.0, 0.0), 0.45)
	var head = Sculpt.new(62.0)
	head.blob(v(0.0, 1.05, -0.76), v(0.1, 0.24, 0.11), dark, 0.1, 3, 6, v(PI / 2 + 0.5, 0, 0))
	# An eyeless skull: nothing to see with, a mouth that runs to the ears.
	_maw(head, v(0.0, 0.96, -0.92), 0.075, 0.05, v(0, 0, -1))
	head.blob(v(0.0, 1.1, -0.9), v(0.07, 0.025, 0.02), VOID, 0.0, 2, 5)
	_drip(head, v(0.03, 0.92, -0.95), 0.4)
	head.spike(v(0.0, 1.14, -0.7), v(0.0, 0.24, 0.5), 0.03, BONE, v(0, 0.05, 0.3), 3)
	head.spike(v(0.06, 1.1, -0.72), v(0.14, 0.14, 0.3), 0.022, BONE, Vector3.ZERO, 3)
	var jaw = Sculpt.new(63.0)
	jaw.tube([[v(0, 0.98, -0.66), 0.05, 0.03], [v(0, 0.84, -0.84), 0.06, 0.03], [v(0, 0.72, -1.0), 0.03, 0.02]], BONE, 4, 0.05)
	_row_of_teeth(jaw, v(-0.03, 0.88, -0.86), v(0.03, 0.76, -0.98), 6, 0.08, v(0, 1, 0), TOOTH)
	var arms: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(64.0 + s)
		var span := 1.0 if s < 0 else 1.25
		arm.tube([[v(s * 0.15, 0.7, -0.4), 0.04, 0.04], [v(s * 0.55, 0.45, -0.6), 0.032, 0.032], [v(s * 0.8, -0.2, -0.95 * span), 0.03, 0.03], [v(s * 0.7, -0.95, -1.3 * span), 0.026, 0.026]], dark, 4, 0.08)
		for i in 3:
			arm.spike(v(s * (0.7 + i * 0.03), -0.95, -1.3 * span), v(0, -0.5, -0.3), 0.016, BONE, v(0, 0, -0.1), 3)
		_shreds(arm, v(s * 0.45, 0.4, -0.55), 3, 0.7, 0.3, Color(0.1, 0.08, 0.09, 1.0), 64.0 + s)
		_drip(arm, v(s * 0.7, -1.45, -1.6 * span), 0.5)
		arms.append(arm)
	var legs: Array = []
	for s in [-1.0, 1.0]:
		var leg = Sculpt.new(66.0 + s)
		leg.tube([[v(s * 0.12, -0.5, 0.35), 0.06, 0.06], [v(s * 0.3, -0.1, 0.0), 0.04, 0.04], [v(s * 0.22, -0.8, 0.6), 0.032, 0.032], [v(s * 0.2, -1.3, 0.2), 0.03, 0.03], [v(s * 0.2, -1.32, -0.2), 0.025, 0.02]], dark, 4, 0.08)
		legs.append(leg)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 0.8, -0.5), head], ["jaw", "head", v(0, 0.98, -0.66), jaw],
		["arm_l", "body", v(-0.15, 0.7, -0.4), arms[0]], ["arm_r", "body", v(0.15, 0.7, -0.4), arms[1]],
		["leg_l", "body", v(-0.12, -0.5, 0.35), legs[0]], ["leg_r", "body", v(0.12, -0.5, 0.35), legs[1]]]


# ---------------------------------------------------------------- the hound

static func _hound() -> Array:
	var body = Sculpt.new(81.0)
	# Deep-chested, slab-shouldered, the hindquarters coiled to spring; plates of bone grown over the spine.
	body.tube([[v(0, -0.05, 0.95), 0.2, 0.22], [v(0, 0.0, 0.5), 0.36, 0.34], [v(0, 0.08, 0.0), 0.4, 0.38], [v(0, 0.12, -0.5), 0.36, 0.34], [v(0, 0.02, -0.85), 0.2, 0.2]], HIDE_DARK, 7, 0.1)
	body.blob(v(0, 0.28, -0.35), v(0.34, 0.26, 0.4), HIDE, 0.2, 3, 7)    # the hump of the shoulders
	body.blob(v(0.2, 0.0, 0.6), v(0.2, 0.28, 0.3), HIDE, 0.2, 3, 6)       # haunch
	body.blob(v(-0.2, 0.0, 0.64), v(0.22, 0.3, 0.32), HIDE, 0.2, 3, 6)
	for i in 6:
		body.plate(v(0.0, 0.42 - 0.02 * i, 0.7 - i * 0.28), v(0.3, 0.1, 0.22), BONE, 0.2, v(0.0, 0.0, 0.1 * (i % 2 - 0.5)))
	for i in 5:
		body.spike(v(0.0, 0.46, 0.65 - i * 0.3), v(0, 0.2, 0.12), 0.05, BONE, Vector3.ZERO, 3)
	body.blob(v(-0.28, 0.1, -0.1), v(0.1, 0.14, 0.24), WET, 0.2, 3, 6)   # an open flank
	body.tube([[v(0, 0.0, 0.95), 0.1, 0.1], [v(0, 0.1, 1.4), 0.07, 0.07], [v(0.1, 0.35, 1.75), 0.0, 0.0]], HIDE_DARK, 4, 0.08)
	var head = Sculpt.new(82.0)
	head.blob(v(0, 0.22, -1.1), v(0.22, 0.34, 0.2), HIDE_DARK, 0.12, 3, 7, v(PI / 2 + 0.1, 0, 0))
	head.tube([[v(0, 0.22, -0.95), 0.18, 0.2], [v(0, 0.14, -1.2), 0.13, 0.12], [v(0.02, 0.08, -1.5), 0.08, 0.08]], HIDE, 6, 0.12)   # the muzzle, long and crooked
	head.blob(v(0.1, 0.34, -1.12), v(0.04, 0.035, 0.04), EMBER, 0.0, 2, 5)
	head.blob(v(-0.1, 0.34, -1.12), v(0.035, 0.03, 0.035), EMBER, 0.0, 2, 5)
	head.spike(v(0.1, 0.46, -0.95), v(0.1, 0.22, 0.3), 0.045, BONE, v(0, 0.1, 0.2), 4)
	head.spike(v(-0.1, 0.46, -0.95), v(-0.16, 0.16, 0.22), 0.05, BONE, v(0, 0.06, 0.1), 4)
	head.plate(v(0, 0.4, -1.15), v(0.22, 0.05, 0.5), BONE, 0.2)
	_row_of_teeth(head, v(-0.07, 0.07, -1.28), v(0.07, 0.04, -1.5), 5, 0.1, v(0, -1, 0), TOOTH)
	var jaw = Sculpt.new(83.0)
	jaw.tube([[v(0, 0.08, -0.98), 0.08, 0.05], [v(-0.02, -0.04, -1.25), 0.09, 0.045], [v(0.03, -0.1, -1.55), 0.05, 0.03]], HIDE_DARK, 5, 0.08)   # hangs crooked
	_row_of_teeth(jaw, v(-0.05, -0.02, -1.28), v(0.05, -0.08, -1.5), 5, 0.1, v(0, 1, 0), TOOTH)
	var parts: Array = [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 0.2, -0.85), head], ["jaw", "head", v(0, 0.08, -1.0), jaw]]
	for k in 4:
		var side := -1.0 if k % 2 == 0 else 1.0
		var front := k < 2
		var leg = Sculpt.new(84.0 + k)
		var z := -0.45 if front else 0.65
		var hip := v(side * 0.3, -0.05, z)
		if front:
			leg.tube([[hip, 0.15, 0.15], [v(side * 0.3, -0.45, z - 0.05), 0.11, 0.1], [v(side * 0.28, -0.8, z - 0.12), 0.06, 0.06], [v(side * 0.28, -1.0, z - 0.3), 0.05, 0.04]], HIDE_DARK, 6, 0.1)
		else:
			leg.tube([[hip, 0.2, 0.18], [v(side * 0.34, -0.45, z - 0.2), 0.14, 0.12], [v(side * 0.3, -0.78, z + 0.18), 0.06, 0.06], [v(side * 0.3, -1.0, z - 0.05), 0.05, 0.04]], HIDE_DARK, 6, 0.1)
		_claws(leg, v(side * 0.28, -1.0, z - 0.3 if front else z - 0.1), 3, 0.28, 0.022, 0.12, v(0, -0.2, -0.9), BONE)
		parts.append(["leg%d" % k, "body", hip, leg])
	return parts

# ---------------------------------------------------------------- the mourner

static func _mourner() -> Array:
	var body = Sculpt.new(91.0)
	var robe := Color(0.1, 0.07, 0.09, 1.0)
	# A long stooped shape in a ragged shroud, hands too long, the face never seen.
	body.tube([[v(0, -1.2, 0.0), 0.5, 0.45], [v(0, -0.4, 0.05), 0.36, 0.3], [v(0, 0.5, -0.05), 0.28, 0.24], [v(0, 1.1, -0.2), 0.3, 0.26], [v(0, 1.5, -0.45), 0.2, 0.18]], robe, 8, 0.12)
	for i in 8:
		var a := i * TAU / 8.0
		body.spike(v(cos(a) * 0.42, -1.1, sin(a) * 0.4), v(cos(a) * 0.1, -0.35 - 0.3 * _r(i), sin(a) * 0.1), 0.07, robe, Vector3.ZERO, 3, 0.3)   # torn hem
	body.blob(v(0, 0.55, -0.22), v(0.12, 0.3, 0.06), WET, 0.2, 3, 5)     # a wound the cloth does not cover
	for i in 5:
		body.spike(v(0.0, 0.2 + i * 0.28, 0.2), v(0, 0.08, 0.18), 0.035, BONE, Vector3.ZERO, 3)
	var head = Sculpt.new(92.0)
	head.blob(v(0, 1.72, -0.55), v(0.28, 0.4, 0.3), robe, 0.12, 3, 7, v(0.7, 0, 0))   # the hood, hung forward over nothing
	head.blob(v(0.0, 1.52, -0.76), v(0.19, 0.2, 0.08), Color(0.02, 0.015, 0.02, 1.0), 0.05, 3, 6)
	head.blob(v(0.06, 1.55, -0.8), v(0.02, 0.016, 0.016), Color(0.8, 0.12, 0.05, 0.0), 0.0, 2, 4)
	head.blob(v(-0.07, 1.54, -0.8), v(0.014, 0.012, 0.012), Color(0.8, 0.12, 0.05, 0.0), 0.0, 2, 4)
	head.spike(v(0.1, 1.95, -0.5), v(0.1, 0.3, 0.4), 0.03, BONE, v(0, 0.05, 0.3), 3)
	var jaw = Sculpt.new(93.0)
	jaw.tube([[v(0, 1.42, -0.6), 0.05, 0.03], [v(0, 1.2, -0.7), 0.05, 0.03], [v(0, 1.0, -0.78), 0.02, 0.02]], BONE, 4, 0.05)   # a long jaw hanging below the hood
	_row_of_teeth(jaw, v(-0.03, 1.2, -0.7), v(0.03, 1.02, -0.78), 5, 0.06, v(0, 1, 0), TOOTH)
	var arms: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(94.0 + s)
		var long := 1.0 if s < 0 else 1.15
		arm.tube([[v(s * 0.26, 1.2, -0.1), 0.07, 0.06], [v(s * 0.4, 0.4, -0.2), 0.05, 0.05], [v(s * 0.34, -0.6 * long, -0.35), 0.04, 0.04], [v(s * 0.3, -1.4 * long, -0.5), 0.03, 0.03]], robe, 5, 0.12)
		for i in 5:
			arm.tube([[v(s * (0.28 + i * 0.022), -1.4 * long, -0.5), 0.016, 0.016], [v(s * (0.28 + i * 0.03), -1.75 * long, -0.55), 0.012, 0.012], [v(s * (0.27 + i * 0.03), -2.1 * long, -0.5), 0.0, 0.0]], BONE, 3, 0.1)   # fingers as long as the forearm
		arms.append(arm)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 1.5, -0.3), head], ["jaw", "head", v(0, 1.42, -0.6), jaw],
		["arm_l", "body", v(-0.26, 1.2, -0.1), arms[0]], ["arm_r", "body", v(0.26, 1.2, -0.1), arms[1]]]

static func _r(i: int) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)

# ---------------------------------------------------------------- the blood priest

static func _priest() -> Array:
	var body = Sculpt.new(101.0)
	var cloth := Color(0.30, 0.04, 0.05, 1.0)
	var gold := Color(0.36, 0.26, 0.1, 0.85)
	# A man gone wrong in ceremonial armour: a cracked breastplate, a high collar of bone, a robe stained to the knee.
	body.tube([[v(0, -1.0, 0), 0.5, 0.4], [v(0, -0.3, 0.0), 0.36, 0.28], [v(0, 0.4, -0.05), 0.34, 0.26], [v(0, 0.85, -0.1), 0.3, 0.24], [v(0, 1.05, -0.12), 0.14, 0.13]], cloth, 8, 0.1)
	body.plate(v(0, 0.45, -0.3), v(0.6, 0.7, 0.14), METAL, 0.1)
	body.plate(v(0.0, 0.1, -0.31), v(0.5, 0.3, 0.12), gold, 0.08)
	body.plate(v(0.0, 0.75, -0.2), v(0.8, 0.16, 0.5), METAL, 0.1, v(0.0, 0.0, 0.12))   # a pauldron-shelf
	for s in [-1.0, 1.0]:
		body.plate(v(s * 0.5, 0.88, -0.05), v(0.5, 0.2, 0.45), METAL, 0.16, v(0, 0, s * -0.4))
		body.spike(v(s * 0.6, 0.95, -0.05), v(s * 0.2, 0.5, 0), 0.07, BONE, v(0, 0.1, 0), 4)
	for i in 6:
		var a := -0.6 + i * 0.24
		body.spike(v(sin(a) * 0.3, 1.0, 0.1 + cos(a) * 0.05), v(sin(a) * 0.35, 0.55, 0.2), 0.045, BONE, Vector3.ZERO, 3)   # the collar
	body.blob(v(0.0, 0.5, -0.4), v(0.12, 0.2, 0.06), EMBER, 0.0, 2, 5)    # a ritual mark burning through the plate
	body.tube([[v(0, -0.2, 0.2), 0.1, 0.1], [v(0.05, -0.8, 0.55), 0.06, 0.06], [v(0.0, -1.5, 0.8), 0.0, 0.0]], cloth, 4, 0.1)
	var head = Sculpt.new(102.0)
	head.blob(v(0, 1.28, -0.1), v(0.2, 0.26, 0.22), HIDE_PALE, 0.15, 3, 7)
	head.plate(v(0, 1.35, -0.3), v(0.3, 0.26, 0.05), BONE, 0.1)   # a half-mask of bone over the face
	head.blob(v(0.07, 1.33, -0.35), v(0.03, 0.025, 0.02), EMBER, 0.0, 2, 4)
	head.blob(v(-0.08, 1.31, -0.35), v(0.025, 0.02, 0.02), EMBER, 0.0, 2, 4)
	head.spike(v(0, 1.5, -0.05), v(0.0, 0.95, 0.1), 0.2, gold, v(0, 0.1, 0.1), 5, 0.6)     # a tall mitre, split
	head.spike(v(0.18, 1.45, -0.05), v(0.24, 0.7, 0.2), 0.05, BONE, v(0.1, 0.1, 0.0), 4)
	var jaw = Sculpt.new(103.0)
	jaw.tube([[v(0, 1.2, -0.06), 0.1, 0.05], [v(0, 1.08, -0.2), 0.12, 0.05], [v(0.01, 1.0, -0.3), 0.04, 0.03]], BONE, 5, 0.08)
	_row_of_teeth(jaw, v(-0.05, 1.08, -0.22), v(0.05, 1.0, -0.3), 5, 0.07, v(0, 1, 0), TOOTH)
	var arm_l = Sculpt.new(104.0)
	arm_l.tube([[v(-0.55, 0.9, -0.05), 0.1, 0.09], [v(-0.65, 0.4, -0.2), 0.08, 0.07], [v(-0.5, 0.1, -0.55), 0.06, 0.06]], cloth, 5, 0.1)
	_claws(arm_l, v(-0.5, 0.1, -0.6), 4, 0.35, 0.02, 0.14, v(0, -0.2, -0.9), BONE)
	var arm_r = Sculpt.new(105.0)
	arm_r.tube([[v(0.55, 0.9, -0.05), 0.1, 0.09], [v(0.7, 0.4, -0.2), 0.08, 0.07], [v(0.55, 0.3, -0.6), 0.06, 0.06]], cloth, 5, 0.1)
	# The staff: bone, a tangle of wire, a flame the colour of an old wound.
	arm_r.tube([[v(0.55, -0.9, -0.62), 0.04, 0.04], [v(0.55, 0.3, -0.62), 0.04, 0.04], [v(0.55, 1.5, -0.62), 0.05, 0.05]], BONE, 4, 0.1)
	arm_r.blob(v(0.55, 1.7, -0.62), v(0.16, 0.2, 0.16), EMBER, 0.1, 3, 6)
	for i in 4:
		arm_r.spike(v(0.55, 1.5, -0.62), v(cos(i * 1.57) * 0.3, 0.3, sin(i * 1.57) * 0.3), 0.025, BONE, Vector3.ZERO, 3)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 1.05, -0.1), head], ["jaw", "head", v(0, 1.2, -0.06), jaw],
		["arm_l", "body", v(-0.55, 0.9, -0.05), arm_l], ["arm_r", "body", v(0.55, 0.9, -0.05), arm_r]]

# ---------------------------------------------------------------- the archfiend

static func _archfiend() -> Array:
	var body = Sculpt.new(71.0)
	# It hangs, huge and armoured, over a ribcage that is a furnace; no legs, only a spine that goes on.
	body.tube([[v(0, -5.0, 1.4), 0.5, 0.45], [v(0, -3.6, 0.9), 1.1, 0.9], [v(0, -2.0, 0.4), 2.2, 1.7], [v(0, 0.0, 0.0), 3.4, 2.3], [v(0, 2.0, -0.3), 3.6, 2.2], [v(0, 3.2, -0.6), 2.0, 1.5]], HIDE_DARK, 8, 0.1)
	for i in 6:
		var y := -1.6 + i * 0.8
		var w := 3.0 - 0.15 * i
		body.spike(v(w * 0.85, y, -1.4), v(0.9, -0.35, -1.5), 0.2, BONE, v(0.3, -0.9, -0.2), 5)
		body.spike(v(-w * 0.85, y, -1.4), v(-0.9, -0.35, -1.5), 0.2, BONE, v(-0.3, -0.9, -0.2), 5)
	body.blob(v(0, 0.3, -1.5), v(1.7, 1.9, 0.5), EMBER, 0.0, 3, 7)     # the furnace behind the ribs
	body.blob(v(-0.9, 0.8, -1.8), v(0.5, 0.7, 0.3), WET, 0.2, 3, 6)
	for i in 8:
		body.spike(v(-2.4 + i * 0.7, 3.3, 0.7), v(0, 1.3 + 1.2 * fposmod(sin(i * 4.1), 1.0), 0.9), 0.24, BONE, v(0, 0.2, 0.9), 5)
	for s in [-1.0, 1.0]:
		body.blob(v(s * 4.0, 2.2, -0.1), v(1.7, 1.2, 1.5), HIDE, 0.18, 3, 7)
		body.plate(v(s * 4.3, 3.2, -0.1), v(3.0, 0.5, 2.2), METAL, 0.18, v(0, 0, s * -0.4))
		body.plate(v(s * 5.3, 2.3, -0.3), v(1.6, 0.4, 1.8), METAL, 0.2, v(0, 0.2 * s, s * -0.9))
		for i in 3:
			body.spike(v(s * (3.4 + i * 1.1), 3.5 + 0.1 * i, -0.2), v(s * 0.6, 1.5 + i * 0.6, -0.3), 0.3, BONE, v(0, 0.5, 0.5), 5)
	body.blob(v(0, -0.6, -1.9), v(1.0, 1.4, 0.3), EMBER, 0.0, 3, 6)     # the heart, bare
	body.tube([[v(0, -5.0, 1.4), 0.35, 0.3], [v(0.5, -7.0, 2.4), 0.25, 0.22], [v(-0.5, -9.0, 3.6), 0.15, 0.14], [v(0.8, -11.0, 4.0), 0.0, 0.0]], HIDE_DARK, 6, 0.1)
	for i in 5:
		body.spike(v(0.2 * i, -5.5 - i * 0.9, 1.6 + 0.3 * i), v(0.0, -0.2, 0.8), 0.14, BONE, v(0, 0, 0.3), 4)
	var head = Sculpt.new(72.0)
	# A crowned skull, long in the jaw, three eyes of ember on each side of a ridge.
	head.blob(v(0, 5.3, -1.4), v(1.5, 1.7, 1.4), HIDE_DARK, 0.1, 4, 8, v(0.3, 0, 0))
	head.plate(v(0, 6.6, -0.9), v(2.4, 0.4, 2.0), BONE, 0.16, v(0.3, 0, 0))
	for s in [-1.0, 1.0]:
		head.blob(v(s * 0.75, 5.5, -2.55), v(0.34, 0.2, 0.2), EMBER, 0.0, 2, 6)
		head.blob(v(s * 0.55, 5.0, -2.7), v(0.2, 0.14, 0.14), EMBER, 0.0, 2, 5)
		head.blob(v(s * 1.05, 5.0, -2.35), v(0.16, 0.12, 0.12), EMBER, 0.0, 2, 5)
		head.spike(v(s * 1.1, 6.4, -0.9), v(s * 1.4, 2.4, 0.6), 0.34, BONE, v(s * 1.2, 1.5, 0.4), 5)
		head.spike(v(s * 1.3, 6.1, -1.0), v(s * 2.6, 0.8, 0.3), 0.26, BONE, v(s * 0.8, -1.0, 0.0), 5)
		head.spike(v(s * 0.5, 6.7, -1.0), v(s * 0.3, 2.8, 1.2), 0.22, BONE, v(0, 1.0, 1.0), 5)
		head.spike(v(s * 1.4, 5.4, -1.6), v(s * 0.8, -0.2, 1.4), 0.24, BONE, v(s * 0.5, -0.4, 0.4), 4)
	head.spike(v(0.0, 6.7, -1.1), v(0, 3.4, 0.8), 0.3, BONE, v(0, 1.2, 1.2), 5)
	head.spike(v(0.0, 5.0, -2.5), v(0, -0.6, -1.6), 0.18, BONE, Vector3.ZERO, 4)   # the snout ridge
	var jaw = Sculpt.new(73.0)
	jaw.tube([[v(0, 4.5, -1.0), 1.0, 0.4], [v(0, 3.7, -2.0), 1.3, 0.5], [v(0, 3.1, -3.4), 0.8, 0.35]], HIDE_DARK, 6, 0.1)
	_row_of_teeth(jaw, v(-0.9, 3.7, -2.4), v(0.9, 3.4, -3.2), 8, 0.9, v(0, 1, 0), TOOTH)
	jaw.spike(v(1.0, 3.5, -2.8), v(0.5, 1.8, -0.3), 0.2, TOOTH, v(0, 0.5, 0), 4)
	jaw.spike(v(-1.0, 3.5, -2.8), v(-0.5, 1.8, -0.3), 0.2, TOOTH, v(0, 0.5, 0), 4)
	_row_of_teeth(head, v(-0.9, 4.4, -2.6), v(0.9, 4.3, -3.0), 7, 0.8, v(0, -1, 0), TOOTH)
	# The arms: a vast pair, forearms like towers, and a lesser pair folded at the chest.
	var arms: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(74.0 + s)
		arm.tube([[v(s * 4.3, 2.0, -0.1), 1.1, 1.0], [v(s * 6.4, -0.8, -0.8), 0.95, 0.9], [v(s * 6.0, -3.6, -2.2), 1.2, 1.1], [v(s * 5.2, -5.2, -3.0), 1.6, 1.4]], HIDE, 7, 0.14)
		arm.plate(v(s * 6.9, -0.3, -0.6), v(0.6, 2.4, 1.6), METAL, 0.16, v(0, 0, s * 0.2))
		arm.plate(v(s * 6.6, -3.4, -1.9), v(0.6, 2.2, 1.8), METAL, 0.16)
		arm.blob(v(s * 5.0, -5.6, -3.2), v(1.8, 1.5, 1.7), BONE, 0.2, 3, 7)
		for i in 5:
			arm.spike(v(s * (4.0 + i * 0.6), -6.3, -3.8), v(s * 0.1, -2.0 - 0.2 * i, -1.4), 0.26, BONE, v(0, -0.4, -0.5), 4)
		arm.spike(v(s * 6.6, -1.6, -1.2), v(s * 1.4, 0.2, -0.4), 0.3, BONE, v(0, 0.5, 0), 5)
		arms.append(arm)
	var small: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(76.0 + s)
		arm.tube([[v(s * 1.8, 1.0, -1.4), 0.5, 0.45], [v(s * 2.4, -0.4, -2.3), 0.4, 0.38], [v(s * 1.0, -1.4, -3.0), 0.32, 0.3]], HIDE_PALE, 6, 0.12)
		for i in 4:
			arm.spike(v(s * (0.6 + i * 0.28), -1.5, -3.1), v(0, -0.5, -0.8), 0.1, BONE, Vector3.ZERO, 3)
		small.append(arm)
	var wings: Array = []
	for s in [-1.0, 1.0]:
		var wing = Sculpt.new(78.0 + s)
		var root := v(s * 2.0, 2.4, 1.6)
		var tips: Array = [v(s * 7.0, 7.5, 3.4), v(s * 11.0, 6.0, 4.4), v(s * 13.0, 3.0, 4.8), v(s * 12.0, -1.0, 4.2), v(s * 8.0, -3.0, 3.0)]
		for i in tips.size():
			wing.tube([[root, 0.36, 0.3], [root.lerp(tips[i], 0.5) + v(0, 0.8, 0.4), 0.28, 0.24], [tips[i], 0.0, 0.0]], BONE, 5, 0.08)
		for i in tips.size() - 1:
			wing.sheet(root + v(0, 0, 0.2), [tips[i].lerp(root, 0.12), tips[i + 1].lerp(root, 0.12)], HIDE_DARK, 0.05)
			wing.sheet(root + v(0, 0, 0.2), [tips[i].lerp(root, 0.45), tips[i + 1].lerp(root, 0.45)], HIDE_DARK, 0.05)
		wings.append(wing)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 4.3, -0.8), head], ["jaw", "head", v(0, 4.5, -1.0), jaw],
		["arm_l", "body", v(-4.3, 2.0, -0.1), arms[0]], ["arm_r", "body", v(4.3, 2.0, -0.1), arms[1]],
		["small_l", "body", v(-1.8, 1.0, -1.4), small[0]], ["small_r", "body", v(1.8, 1.0, -1.4), small[1]],
		["wing_l", "body", v(-2.0, 2.4, 1.6), wings[0]], ["wing_r", "body", v(2.0, 2.4, 1.6), wings[1]]]

# ---------------------------------------------------------------- building and moving

static func _spec(look: String) -> Array:
	match look:
		"hell_imp": return _imp()
		"hell_crawler": return _crawler()
		"flayed": return _flayed()
		"abomination": return _abomination()
		"spitter": return _spitter()
		"stalker": return _stalker()
		"archfiend": return _archfiend()
		"hound": return _hound()
		"mourner": return _mourner()
		"priest": return _priest()
	return []

# The part list for a look, built once: [name, parent, local pivot, mesh].
static func rig(look: String) -> Array:
	if not rigs.has(look):
		var spec := _spec(look)
		var pivots := {}
		for part in spec:
			pivots[part[0]] = part[2]
		var made: Array = []
		for part in spec:
			var parent: String = part[1]
			var local: Vector3 = part[2] - (pivots[parent] if parent != "" else Vector3.ZERO)
			made.append([part[0], parent, local, part[3].to_mesh(part[2])])
		rigs[look] = made
	return rigs[look]

# One living creature's meshes: the root MeshInstance3D, and a name -> node map in `parts`.
static func build(look: String, parts: Dictionary) -> MeshInstance3D:
	var root: MeshInstance3D = null
	for part in rig(look):
		var node := MeshInstance3D.new()
		node.mesh = part[3]
		node.material_override = material()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.name = part[0]
		node.position = part[2]
		parts[part[0]] = node
		if root == null:
			root = node
		else:
			(parts[part[1]] as Node3D).add_child(node)
	return root

static func paint(parts: Dictionary, flashed: bool) -> void:
	var made := material(flashed)
	for node in parts.values():
		(node as MeshInstance3D).material_override = made

static func _swing(node: Node3D, x: float, y: float = 0.0, z: float = 0.0) -> void:
	if node:
		node.rotation = Vector3(x, y, z)

# Poses a creature from its state: gait (distance walked, in radians), speed (0..1), wind (an attack
# gathering, 0..1), strike (an attack going off, 0..1), and its own time. Cheap: rotations only.
static func animate(look: String, parts: Dictionary, gait: float, speed: float, wind: float, strike: float, t: float, hit: float) -> void:
	var body: Node3D = parts.body
	var breath := sin(t * 2.2) * 0.02
	var twitch := maxf(0.0, sin(t * 3.1 + sin(t * 0.7) * 4.0) - 0.82) * 5.0
	match look:
		"hell_imp":
			var s := sin(gait)
			_swing(parts.leg_l, s * 0.9 * speed, 0, 0)
			_swing(parts.leg_r, -s * 0.7 * speed, 0, 0)
			_swing(parts.arm_l, -s * 0.8 * speed - wind * 1.5 + strike * 1.8, 0, 0.1 * speed)
			_swing(parts.arm_r, s * 0.9 * speed - wind * 1.8 + strike * 2.0, 0, -0.1)
			body.rotation = Vector3(-0.12 * speed - wind * 0.35 + strike * 0.5, sin(gait * 0.5) * 0.08, sin(gait) * 0.05)
			body.position.y = -absf(s) * 0.05 * speed - wind * 0.25
			_swing(parts.head, 0.05 + twitch * 0.12 - wind * 0.2, sin(t * 1.3) * 0.15 + twitch * 0.2, 0)
			_swing(parts.jaw, 0.12 + wind * 0.7 + strike * 0.5 + breath * 4.0)
		"hell_crawler":
			for i in 6:
				var phase := gait * 1.3 + (0.0 if i % 2 == 0 else PI) + (i / 2) * 0.9
				_swing(parts["leg%d" % i], sin(phase) * 0.6 * speed - wind * 0.5, 0, 0.0 if i % 2 == 0 else 0.0)
				if i < 2:
					parts["leg%d" % i].rotation.x -= strike * 1.6
			body.rotation = Vector3(wind * 0.18 - strike * 0.25, sin(gait * 0.65) * 0.1 * speed, sin(gait * 1.3) * 0.04)
			body.position.y = -wind * 0.16 + sin(gait * 2.6) * 0.02 * speed
			_swing(parts.head, 0.12 + sin(t * 2.0) * 0.05 + twitch * 0.1, twitch * 0.25, 0)
			_swing(parts.jaw, 0.1 + wind * 0.5 + strike * 0.7)
		"flayed":
			var s := sin(gait * 0.8)
			_swing(parts.leg_l, s * 0.45 * speed, 0, 0)
			_swing(parts.leg_r, -s * 0.45 * speed, 0, 0)
			_swing(parts.arm_l, -s * 0.2 * speed - wind * 1.9 + strike * 1.6, 0, 0.1 + wind * 0.5)
			_swing(parts.arm_r, s * 0.2 * speed - wind * 2.2 + strike * 2.0, 0, -0.1 - wind * 0.5)
			body.rotation = Vector3(-0.08 * speed - wind * 0.1 + strike * 0.45, sin(gait * 0.4) * 0.1, sin(t * 0.9) * 0.05)
			_swing(parts.head, 0.2 + wind * 0.2 + sin(t * 0.8) * 0.05, sin(t * 0.6) * 0.3 + twitch * 0.3, 0.3 * sin(t * 0.5))
			_swing(parts.jaw, 0.15 + wind * 0.9 + strike * 0.4)
		"abomination":
			var s := sin(gait * 0.7)
			_swing(parts.leg_l, s * 0.5 * speed, 0, 0)
			_swing(parts.leg_r, -s * 0.5 * speed, 0, 0)
			_swing(parts.arm_r, -wind * 2.3 + strike * 2.4 + s * 0.15 * speed, 0, -wind * 0.3)
			_swing(parts.arm_l, s * 0.5 * speed - wind * 0.8, 0, 0.12)
			body.rotation = Vector3(wind * -0.25 + strike * 0.3, sin(gait * 0.35) * 0.08, s * 0.05 * speed)
			body.position.y = -absf(s) * 0.12 * speed + breath * 2.0
			_swing(parts.head, -0.05 + wind * 0.15, sin(t * 0.7) * 0.1, 0)
			_swing(parts.jaw, 0.1 + wind * 0.4 + strike * 0.6 + breath * 5.0)
		"spitter":
			var s := sin(gait)
			_swing(parts.leg_l, s * 0.5 * speed, 0, 0)
			_swing(parts.leg_r, -s * 0.5 * speed, 0, 0)
			_swing(parts.neck, -0.1 + wind * 0.5 - strike * 0.7 + breath, sin(t * 0.9) * 0.1, 0)
			var swell := 1.0 + wind * 0.5 + breath * 4.0 - strike * 0.3
			(parts.sac as Node3D).scale = Vector3.ONE * swell
			_swing(parts.head, -0.2 - wind * 0.4 + strike * 0.3, sin(t * 1.4) * 0.12, 0)
			_swing(parts.jaw, 0.2 + wind * 0.5 + strike * 0.6)
		"stalker":
			var s := sin(gait * 1.1)
			_swing(parts.leg_l, s * 0.7 * speed, 0, 0)
			_swing(parts.leg_r, -s * 0.7 * speed, 0, 0)
			_swing(parts.arm_l, -s * 0.5 * speed - wind * 0.9 + strike * 1.6, 0, 0.15 + wind * 0.3)
			_swing(parts.arm_r, s * 0.5 * speed - wind * 1.2 + strike * 1.8, 0, -0.15 - wind * 0.3)
			body.rotation = Vector3(-0.25 - wind * 0.2 + strike * 0.5, sin(gait * 0.5) * 0.15, 0)
			body.position.y = -wind * 0.3
			_swing(parts.head, 0.25 + twitch * 0.2, sin(t * 0.7) * 0.3 + twitch * 0.5, 0.15)
			_swing(parts.jaw, 0.1 + wind * 0.7 + strike * 0.5)
		"hound":
			var s := sin(gait * 1.2)
			for k in 4:
				var lead := 1.0 if (k == 0 or k == 3) else -1.0
				_swing(parts["leg%d" % k], s * lead * 0.9 * speed - (strike * 1.2 if k > 1 else 0.0) + wind * (0.5 if k > 1 else -0.4))
			body.rotation = Vector3(-0.1 * speed + wind * 0.25 - strike * 0.3, sin(gait * 0.6) * 0.06, 0)
			body.position.y = -wind * 0.18 - absf(s) * 0.07 * speed
			_swing(parts.head, 0.1 - wind * 0.15 + twitch * 0.15, sin(t * 1.6) * 0.1 + twitch * 0.2, 0)
			_swing(parts.jaw, 0.1 + wind * 0.6 + strike * 0.8 + breath * 3.0)
		"mourner":
			_swing(parts.arm_l, 0.05 - wind * 1.4 + strike * 1.0 + sin(t * 0.9) * 0.04, 0, 0.08 + wind * 0.9)
			_swing(parts.arm_r, 0.05 - wind * 1.6 + strike * 1.1 + sin(t * 0.9 + 1.0) * 0.04, 0, -0.08 - wind * 0.9)
			body.rotation = Vector3(-0.15 - wind * 0.1 + strike * 0.3, sin(t * 0.35) * 0.05, sin(gait * 0.5) * 0.04 * speed)
			body.position.y = breath * 2.0 - sin(gait) * 0.03 * speed
			_swing(parts.head, 0.3 + twitch * 0.1, sin(t * 0.4) * 0.35, 0.1 * sin(t * 0.3))
			_swing(parts.jaw, 0.06 + wind * 0.9 + strike * 0.5 + breath * 4.0)
		"priest":
			var s := sin(gait * 0.9)
			_swing(parts.arm_l, 0.1 - wind * 1.3 + s * 0.15 * speed, 0, 0.1 + wind * 0.4)
			_swing(parts.arm_r, -wind * 0.5 + strike * 0.9 + s * 0.1 * speed, 0, -0.05)
			body.rotation = Vector3(-wind * 0.2 + strike * 0.2, sin(t * 0.5) * 0.06, 0)
			body.position.y = breath * 1.5 - absf(s) * 0.04 * speed
			_swing(parts.head, -0.1 - wind * 0.35, sin(t * 0.7) * 0.18, 0)
			_swing(parts.jaw, 0.08 + wind * 1.0 + strike * 0.4 + breath * 3.0)
		"archfiend":
			var flap := sin(t * 1.3) * 0.18 - wind * 0.5 + strike * 0.3
			_swing(parts.wing_l, 0, 0, flap)
			_swing(parts.wing_r, 0, 0, -flap)
			_swing(parts.arm_l, 0.1 + sin(t * 0.8) * 0.06 - wind * 1.6 + strike * 1.7, 0, 0.1 + wind * 0.3)
			_swing(parts.arm_r, 0.1 + sin(t * 0.8 + 1.0) * 0.06 - wind * 1.6 + strike * 1.7, 0, -0.1 - wind * 0.3)
			_swing(parts.small_l, sin(t * 1.9) * 0.1 - wind * 0.6, 0, 0)
			_swing(parts.small_r, sin(t * 1.9 + 2.0) * 0.1 - wind * 0.6, 0, 0)
			body.rotation = Vector3(wind * -0.12 + strike * 0.18, sin(t * 0.4) * 0.05, 0)
			_swing(parts.head, -wind * 0.25 + strike * 0.2, sin(t * 0.5) * 0.12 + twitch * 0.05, 0)
			_swing(parts.jaw, 0.1 + wind * 0.8 + strike * 0.5 + breath * 4.0)

# Death: the creature drops, folds and goes dark over `done` (0..1); the limbs go slack.
static func collapse(look: String, parts: Dictionary, done: float) -> void:
	var body: Node3D = parts.body
	var fall := minf(1.0, done * 1.8)
	body.rotation = Vector3(-fall * 0.5, 0, fall * 0.9)
	body.position.y = -fall * 0.45
	for key in parts:
		if key == "body":
			continue
		var node: Node3D = parts[key]
		node.rotation = Vector3(node.rotation.x + (0.8 - node.rotation.x) * fall * 0.3, node.rotation.y, node.rotation.z)
