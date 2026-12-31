extends RefCounted
# The bestiary of Crawling Out of Hell: seven creatures, each a hand-built set of connected parts
# (see sculpt.gd) with its own skeleton, gait and attack animation. Nothing here is shared with the
# creatures of the open worlds. Meshes are built once per kind and shared by every one alive; one lit
# material covers them all, so a fight of ten is ten small trees of meshes on one material.
#
# Every model faces -z, stands with its feet at -size (the collision sphere's bottom) and is built in
# metres. A part is [name, parent, pivot (model space), Sculpt]; the first is the root.

const Sculpt = preload("res://sky/sculpt.gd")
const Bugs = preload("res://sky/hell_bugs.gd")

const HIDE := Color(0.19, 0.17, 0.27, 1.0)       # bruised flesh
const HIDE_DARK := Color(0.105, 0.095, 0.17, 1.0)  # cracked hide
const HIDE_PALE := Color(0.48, 0.47, 0.56, 1.0)  # necrotic, bruised, stretched skin
const BONE := Color(0.52, 0.52, 0.48, 1.0)       # aged bone
const TOOTH := Color(0.64, 0.64, 0.56, 1.0)
const WET := Color(0.17, 0.04, 0.28, 0.7)        # exposed tissue, glistening
const BLOOD := Color(0.11, 0.02, 0.2, 0.7)      # ink, dripping
const VOID := Color(0.015, 0.008, 0.012, 0.95)  # a mouth, a socket
const SINEW := Color(0.2, 0.08, 0.3, 0.7)
const METAL := Color(0.17, 0.16, 0.19, 0.8)      # dark metallic growth
const EMBER := Color(0.34, 0.85, 0.66, 0.0)     # cold light from inside
const SICK := Color(0.55, 0.3, 0.9, 0.0)        # violet light

const LOOKS := ["hell_imp", "hell_crawler", "flayed", "abomination", "spitter", "stalker", "archfiend", "hound", "mourner", "priest", "skitter", "harvestman", "mantis", "centipede", "deathmoth", "cultist"]

static var rigs: Dictionary = {}
static var materials: Dictionary = {}

const FLESH_CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform float flash = 0.0;
uniform vec3 rim_colour = vec3(0.22, 0.15, 0.6);
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float id = COLOR.a;
	vec3 base = COLOR.rgb;
	// Two scales of grain: the mottle you read across a room, and the pores you read up close.
	float grain = fract(sin(dot(floor(spot * 16.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float pore = fract(sin(dot(floor(spot * 74.0), vec3(4.71, 9.13, 2.37))) * 21937.71);
	// Bruising and mottle: slow patches of violet and jaundice across anything that is not wound or bone.
	float patch = sin(spot.x * 5.3 + spot.y * 3.1) * sin(spot.z * 4.7 - spot.y * 2.3);
	if (id > 0.5) {
		base = mix(base, base * vec3(0.8, 0.62, 0.95) + vec3(0.02, 0.0, 0.05), clamp(patch * 1.6, 0.0, 1.0));
		base = mix(base, base * vec3(1.1, 1.05, 0.7), clamp(-patch * 1.4, 0.0, 0.6));
		// Hair-thin vessels under the hide, running the way the thing grew.
		float vein = smoothstep(0.06, 0.0, abs(fract(spot.y * 9.0 + sin(spot.x * 7.0 + spot.z * 5.0) * 0.8) - 0.5));
		base = mix(base, base * vec3(0.55, 0.3, 0.7), vein * 0.3 * smoothstep(0.5, 0.9, id));
	}
	base *= 0.86 + 0.22 * grain;
	base *= 0.93 + 0.15 * pore;
	ALBEDO = base;
	// Wound tissue (alpha 0.7) is wet and glassy; bone and hide are dry and dull.
	bool wet = id > 0.6 && id < 0.8;
	ROUGHNESS = wet ? 0.1 : (id > 0.9 ? 0.92 : 0.58);
	SPECULAR = wet ? 0.95 : (id > 0.9 ? 0.15 : 0.45);
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.6);
	// It breathes even when it is still: the rim swells and falls, out of step with its neighbours.
	float breath = 0.82 + 0.18 * sin(TIME * 1.7 + spot.y * 2.4 + spot.x * 1.3);
	vec3 light = rim_colour * edge * 0.6 * breath + vec3(0.25, 0.3, 0.38) * edge * 0.25 + base * 0.34;   // a little of its own, or it is a hole in the dark
	if (wet) {
		light += vec3(0.24, 0.1, 0.5) * edge * 0.5;
		// A wet glint where the surface turns away, so a wound reads as wet and not only as dark.
		vec3 half_way = normalize(VIEW + vec3(0.0, 0.9, 0.35));
		light += vec3(1.0, 0.55, 0.7) * pow(max(0.0, dot(NORMAL, half_way)), 26.0) * 0.5;
	}
	if (id < 0.5) {
		float pulse = 0.7 + 0.3 * sin(TIME * 2.3 + spot.x * 5.0 + spot.y * 3.0);
		light += base * (2.1 * pulse);
		ALBEDO = base * 0.15;
	}
	light += vec3(1.0, 0.9, 0.8) * flash * 1.4;
	EMISSION = light;
}
"""

# In the open world (dream/) a creature wears the biome it is in: the same body, another animal. By biome:
# the dark of a shell, the shell, what is pale on it, its eyes and lights, and the light on its edges.
const COATS := [
	[Color(0.035, 0.025, 0.015), Color(0.15, 0.085, 0.035), Color(0.42, 0.35, 0.24), Color(0.75, 0.38, 0.06), Color(0.30, 0.24, 0.15)],
	[Color(0.020, 0.045, 0.010), Color(0.075, 0.16, 0.022), Color(0.30, 0.34, 0.12), Color(0.80, 0.42, 0.03), Color(0.16, 0.26, 0.07)],
	[Color(0.010, 0.008, 0.016), Color(0.035, 0.030, 0.055), Color(0.70, 0.05, 0.38), Color(0.05, 0.75, 1.00), Color(0.55, 0.05, 0.40)],
	[Color(0.10, 0.11, 0.11), Color(0.42, 0.45, 0.44), Color(0.72, 0.76, 0.75), Color(0.95, 0.03, 0.12), Color(0.25, 0.30, 0.30)],
	[Color(0.014, 0.026, 0.034), Color(0.055, 0.085, 0.105), Color(0.26, 0.33, 0.35), Color(0.55, 0.75, 0.35), Color(0.16, 0.24, 0.30)],
	[Color(0.24, 0.32, 0.42), Color(0.58, 0.66, 0.74), Color(0.82, 0.87, 0.92), Color(0.10, 0.45, 0.95), Color(0.35, 0.50, 0.70)],
	[Color(0.12, 0.02, 0.14), Color(0.34, 0.12, 0.26), Color(0.55, 0.50, 0.18), Color(0.20, 1.00, 0.55), Color(0.30, 0.30, 0.35)],
	[Color(0.02, 0.05, 0.16), Color(0.05, 0.14, 0.46), Color(0.75, 0.55, 0.05), Color(1.00, 0.08, 0.08), Color(0.12, 0.25, 0.60)],
	[Color(0.022, 0.008, 0.007), Color(0.105, 0.016, 0.012), Color(0.40, 0.31, 0.24), Color(1.00, 0.10, 0.02), Color(0.32, 0.06, 0.03)],
]
const COAT_CODE := """
	{
		float l = dot(COLOR.rgb, vec3(0.333));
		float grown = sin(spot.x * 2.3 + sin(spot.y * 3.7) * 1.4) * sin(spot.z * 2.9 + spot.y * 1.7);
		vec3 worn = mix(coat_dark, coat_mid, clamp(smoothstep(0.05, 0.24, l) * 0.75 + 0.35 * smoothstep(-0.2, 0.8, grown), 0.0, 1.0));
		worn = mix(worn, coat_pale, smoothstep(0.30, 0.55, l));
		if (coat == 1) {        // a leaf: a midrib, veins off it, brown where it has begun to die
			float vein = abs(fract(spot.y * 2.6 + abs(spot.x) * 3.4 + spot.z * 1.2) - 0.5);
			worn = mix(worn, coat_pale * 0.55, smoothstep(0.045, 0.0, vein) * 0.6);
			worn = mix(worn, vec3(0.15, 0.075, 0.02), smoothstep(0.35, 0.8, -grown) * 0.8);
		} else if (coat == 3) { // pieces of it have not arrived
			float r = fract(sin(dot(floor(spot * vec3(5.0, 9.0, 5.0)) + floor(TIME * 3.0) * 0.13, vec3(12.9, 78.2, 37.7))) * 43758.5);
			worn = r > 0.95 ? coat_eye : (r > 0.82 ? vec3(0.02) : worn);
		} else if (coat == 5) { // rime on whatever faces up
			worn = mix(worn, coat_pale, smoothstep(0.1, 0.7, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y) * 0.7);
		} else if (coat == 6) { // the colours of oil, always on their way somewhere else
			worn *= 0.55 + 0.9 * (0.5 + 0.5 * cos(6.283 * (grown * 0.6 + spot.y * 0.35 - TIME * 0.12 + vec3(0.0, 0.33, 0.67))));
		} else if (coat == 7) { // drawn with too few dots
			float r = fract(sin(dot(floor(spot * 7.0), vec3(12.9, 78.2, 37.7))) * 43758.5);
			worn *= 0.7 + 0.6 * r;
		} else if (coat == 8) { // wet with what it has been at
			worn = mix(worn, vec3(0.16, 0.004, 0.003), smoothstep(0.25, 0.7, grown) * 0.75);
		}
		base = id < 0.5 ? coat_eye * clamp(l * 2.2, 0.12, 1.0) : worn;
	}
"""
# The one for that biome, shared by everything that wears it.
static func coat(kind: int, flashed: bool = false) -> ShaderMaterial:
	if kind < 0 or kind >= COATS.size(): return material(flashed)
	var key := "coat %d %s" % [kind, flashed]
	if not materials.has(key):
		if not materials.has("coat code"):
			var shader := Shader.new()
			shader.code = FLESH_CODE.replace("varying vec3 spot;", "uniform int coat = 0;\nuniform vec3 coat_dark;\nuniform vec3 coat_mid;\nuniform vec3 coat_pale;\nuniform vec3 coat_eye;\nvarying vec3 spot;") \
				.replace("	base *= 0.86 + 0.22 * grain;", COAT_CODE + "	base *= 0.86 + 0.22 * grain;") \
				.replace("vec3(0.24, 0.1, 0.5) * edge", "rim_colour * edge").replace("vec3(1.0, 0.55, 0.7) * pow", "mix(vec3(0.8), rim_colour, 0.4) * pow")
			materials["coat code"] = shader
		var made := ShaderMaterial.new()
		made.shader = materials["coat code"]
		made.set_shader_parameter("flash", 1.0 if flashed else 0.0)
		made.set_shader_parameter("coat", kind)
		var names := ["coat_dark", "coat_mid", "coat_pale", "coat_eye", "rim_colour"]
		for i in 5:
			var c: Color = COATS[kind][i]
			made.set_shader_parameter(names[i], Vector3(c.r, c.g, c.b))
		materials[key] = made
	return materials[key]

static func dress(parts: Dictionary, kind: int) -> void:
	if not parts.has("body") or int(parts.body.get_meta("coat", -1)) == kind: return
	parts.body.set_meta("coat", kind)
	paint(parts, false)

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

# ---------------------------------------------------------------- the faces and the meat
# Each creature is one idea, with a face you can read at fighting distance: eyes that catch the light,
# teeth in the dark under them, and a body pale where the face is dark or dark where it is pale.

const MEAT := Color(0.34, 0.04, 0.04, 0.7)
const MEAT_DARK := Color(0.15, 0.016, 0.02, 0.7)
const FAT := Color(0.5, 0.36, 0.2, 0.7)
const PALLID := Color(0.47, 0.41, 0.35, 1.0)
const CHAR := Color(0.05, 0.033, 0.032, 1.0)
const ENAMEL := Color(0.78, 0.71, 0.54, 0.75)
const PUPIL := Color(0.01, 0.004, 0.004, 1.0)
const COAL := Color(1.0, 0.13, 0.015, 0.0)

# A mouth with its lips gone: gum along an arc, teeth meeting (or not: `gap`). `w` half the width, `deep`
# how far it comes forward, `lift` how far the corners are dragged up. rows: 1 upper, 2 lower, 3 both.
static func _grin(sc, c: Vector3, w: float, deep: float, lift: float, count: int, length: float, gap := 0.0, rows := 3) -> void:
	for row in [1, 2]:
		if not rows & row:
			continue
		var s := 1.0 if row == 1 else -1.0
		var gum: Array = []
		for i in count:
			var a := (float(i) / (count - 1) - 0.5) * PI * 0.92
			var p := c + v(sin(a) * w, lift * (1.0 - cos(a)) + s * (length * 0.95 + gap * 0.5) * (0.45 + 0.55 * cos(a)), -cos(a) * deep)
			gum.append([p, length * 0.3, length * 0.24])
			var wild: float = 0.8 + 0.45 * sc._hash(i, row)
			var fang := 1.55 if absi(i * 2 - count + 1) in [count / 3, count / 3 + 1] else 1.0
			sc.spike(p + v(0, -s * length * 0.08, -0.12 * length), v(0, -s * length * wild * fang, -length * 0.12), w * 1.5 / count, ENAMEL, v((sc._hash(i, 9.0) - 0.5) * length * 0.3, 0, 0), 4)
		sc.tube(gum, MEAT_DARK, 5, 0.12)

# An eyeball with no lid to it: raw socket, ball, pinprick.
static func _stare(sc, at: Vector3, r: float, ball: Color, look := Vector3(0, 0, -1)) -> void:
	sc.blob(at - look * r * 0.35, v(r * 1.45, r * 1.35, r * 0.9), MEAT_DARK, 0.1, 3, 8)
	sc.blob(at, v(r, r, r), ball, 0.0, 4, 8)
	sc.blob(at + look * r * 0.9, v(r * 0.3, r * 0.34, r * 0.3), PUPIL, 0.0, 2, 6)

# A limb with the skin off: a core, and cords of muscle over it from joint to joint.
static func _meat(sc, path: Array, core: Color, cords: Color, sides := 7, strands := 4) -> void:
	sc.tube(path, core, sides, 0.06)
	for k in strands:
		var a := k * TAU / strands + 0.4
		for i in path.size() - 1:
			var p: Vector3 = path[i][0]
			var q: Vector3 = path[i + 1][0]
			var d := (q - p).normalized()
			var side := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
			var out := side * cos(a) + d.cross(side) * sin(a)
			var r0: float = path[i][1]
			var r1: float = path[i + 1][1]
			sc.tube([[p + out * r0 * 0.7, r0 * 0.12, r0 * 0.12], [p.lerp(q, 0.35) + out * (r0 * 0.95 + r1 * 0.12), r0 * 0.4, r0 * 0.34], [q + out * r1 * 0.75, r1 * 0.12, r1 * 0.12]], cords, 5, 0.1)

# Ribs that really go round: spine, flank, breastbone. `skip` leaves some of them broken off short.
static func _cage(sc, at: Vector3, wide: float, deep: float, count: int, step: float, thick: float, colour: Color, skip := 0) -> void:
	for k in count:
		var y := -k * step
		var w := wide * (1.0 - 0.07 * absf(k - count * 0.4))
		for s in [-1.0, 1.0]:
			var path: Array = [[at + v(s * 0.02, y, deep * 0.9), thick, thick], [at + v(s * w * 0.8, y + step * 0.1, deep * 0.55), thick, thick], [at + v(s * w, y - step * 0.25, -deep * 0.1), thick * 0.95, thick * 0.95], [at + v(s * w * 0.66, y - step * 0.6, -deep * 0.85), thick * 0.8, thick * 0.8], [at + v(s * w * 0.1, y - step * 0.5, -deep), thick * 0.5, thick * 0.5]]
			if skip > 0 and (k * 2 + (1 if s > 0.0 else 0)) % skip == 1:
				path = path.slice(0, 3)
				path.append([at + v(s * w * 1.25, y - step * 0.5, -deep * 0.4), 0.0, 0.0])
			sc.tube(path, colour, 5, 0.08)

static func _vertebrae(sc, from: Vector3, to: Vector3, count: int, size: float, colour: Color, back := Vector3(0, 0.25, 1)) -> void:
	for i in count:
		var p := from.lerp(to, i / maxf(1.0, count - 1.0))
		sc.blob(p, Vector3.ONE * size * 0.7, colour, 0.15, 2, 6)
		sc.spike(p, back.normalized() * size * 2.1, size * 0.45, colour, v(0, -size * 0.5, 0), 4)

# What comes out when it is opened: one long wet rope, looped back on itself.
static func _guts(sc, at: Vector3, wide: float, drop: float, loops: int, thick: float) -> void:
	var path: Array = []
	for i in loops * 4 + 1:
		var t := float(i) / (loops * 4)
		path.append([at + v(sin(i * PI * 0.5) * wide * (1.0 - t * 0.5), -t * drop - absf(sin(i * PI * 0.5)) * thick, -thick * (0.6 + 0.5 * sin(i * 1.3))), thick, thick])
	sc.tube(path, Color(0.4, 0.11, 0.1, 0.7), 6, 0.14)

# A whole small face, pushed out through the skin of something else: sockets and a mouth, all open.
static func _face_in(sc, at: Vector3, out: Vector3, size: float, skin: Color) -> void:
	var side := Vector3.UP.cross(out).normalized()
	var turn := v(0, atan2(-out.x, -out.z), 0)
	sc.blob(at, v(0.42, 0.56, 0.26) * size, skin, 0.08, 5, 9, turn)
	sc.spike(at + out * size * 0.2 + v(0, 0.05 * size, 0), out * size * 0.15 + v(0, -0.08 * size, 0), 0.07 * size, skin, Vector3.ZERO, 4)
	for s in [-1.0, 1.0]:
		sc.blob(at + side * s * 0.16 * size + v(0, 0.14 * size, 0) + out * size * 0.18, v(0.095, 0.085, 0.07) * size, PUPIL, 0.05, 3, 7, turn)
		sc.tube([[at + side * s * 0.16 * size + v(0, 0.08 * size, 0) + out * size * 0.25, 0.02 * size, 0.01 * size], [at + side * s * 0.2 * size + v(0, -0.25 * size, 0) + out * size * 0.22, 0.012 * size, 0.01 * size]], BLOOD, 4, 0.1)
	sc.blob(at + v(0, -0.25 * size, 0) + out * size * 0.14, v(0.13, 0.2, 0.1) * size, PUPIL, 0.05, 4, 8, turn)
	for k in 6:
		var a := (k + 0.5) * TAU / 6.0
		sc.spike(at + v(0, -0.25 * size, 0) + out * size * 0.23 + (side * cos(a) * 0.11 + v(0, sin(a) * 0.17, 0)) * size, (-side * cos(a) * 0.05 + v(0, -sin(a) * 0.07, 0)) * size, 0.02 * size, ENAMEL, Vector3.ZERO, 3)

# Five points and a ring, burning, flat on a surface whose axes are `right` and `up`; one point down `up`.
static func _sigil(sc, at: Vector3, right: Vector3, up: Vector3, r: float, thick: float, bulge: Callable) -> void:
	var fire := Color(1.0, 0.07, 0.01, 0.0)
	for i in 5:
		var a := -PI / 2.0 + i * TAU / 5.0
		var b := a + 2.0 * TAU / 5.0
		var path: Array = []
		for k in 7:
			var q := Vector2(cos(a), sin(a)).lerp(Vector2(cos(b), sin(b)), k / 6.0) * r
			path.append([at + right * q.x + up * q.y + bulge.call(q), thick, thick])
		sc.tube(path, fire, 4, 0.0)
	var ring: Array = []
	for k in 21:
		var q := Vector2(cos(k * TAU / 20.0), sin(k * TAU / 20.0)) * r * 1.08
		ring.append([at + right * q.x + up * q.y + bulge.call(q), thick, thick])
	sc.tube(ring, fire, 4, 0.0)

# ---------------------------------------------------------------- the imp
# A starved child's body under a head twice too big for it, and most of the head is mouth.

static func _imp() -> Array:
	var body = Sculpt.new(1.0)
	body.tube([[v(0, -0.28, 0.32), 0.13, 0.12], [v(0, -0.05, 0.25), 0.15, 0.12], [v(0, 0.14, 0.14), 0.13, 0.1], [v(0, 0.4, -0.04), 0.23, 0.17], [v(0, 0.6, -0.2), 0.25, 0.16], [v(0, 0.74, -0.36), 0.09, 0.09]], CHAR, 9, 0.07)
	_cage(body, v(0, 0.6, -0.1), 0.26, 0.17, 6, 0.085, 0.017, HIDE)
	_vertebrae(body, v(0, 0.72, -0.18), v(0, -0.2, 0.42), 9, 0.05, BONE)
	body.blob(v(0, -0.02, 0.12), v(0.17, 0.15, 0.13), HIDE, 0.06, 4, 9)       # the swollen belly of the starved
	_stitches(body, v(0, 0.1, 0.0), v(0.02, -0.14, 0.02), 6, v(0.07, 0.01, 0))
	for s in [-1.0, 1.0]:
		body.blob(v(s * 0.29, 0.6, -0.12), v(0.1, 0.1, 0.11), CHAR, 0.12, 3, 8)
		body.spike(v(s * 0.3, 0.66, -0.06), v(s * 0.12, 0.2, 0.14), 0.035, BONE, v(0, 0.05, 0.08), 5)
	body.tube([[v(0, -0.2, 0.36), 0.07, 0.07], [v(0, -0.36, 0.8), 0.05, 0.05], [v(0.1, -0.64, 1.3), 0.035, 0.035], [v(0.0, -0.56, 1.8), 0.022, 0.022], [v(-0.06, -0.3, 2.05), 0.012, 0.012]], CHAR, 6, 0.08)
	for s in [-1.0, 1.0]:
		body.spike(v(-0.05, -0.36, 2.0), v(s * 0.13, 0.1, 0.1), 0.035, HIDE, v(-s * 0.06, 0.12, 0.05), 4)
	var head = Sculpt.new(2.0)
	head.blob(v(0, 1.0, -0.5), v(0.31, 0.29, 0.3), CHAR, 0.05, 6, 12)
	head.blob(v(0, 1.0, -0.63), v(0.25, 0.22, 0.2), HIDE, 0.05, 5, 11)
	head.tube([[v(-0.25, 1.1, -0.64), 0.03, 0.03], [v(-0.12, 1.1, -0.84), 0.055, 0.045], [v(0, 1.03, -0.87), 0.035, 0.035], [v(0.12, 1.1, -0.84), 0.055, 0.045], [v(0.25, 1.1, -0.64), 0.03, 0.03]], CHAR, 6, 0.06)   # a brow drawn down to the nose
	for s in [-1.0, 1.0]:
		_stare(head, v(s * 0.115, 1.02, -0.81), 0.055, COAL)
		head.blob(v(s * 0.028, 0.955, -0.86), v(0.014, 0.025, 0.014), PUPIL, 0.0, 2, 5)
		head.sheet(v(s * 0.24, 1.0, -0.46), [v(s * 0.27, 1.24, -0.5), v(s * 0.58, 1.36, -0.36), v(s * 0.46, 1.16, -0.34), v(s * 0.56, 1.06, -0.3), v(s * 0.3, 0.88, -0.42)], HIDE, 0.02)   # a bat's ears, notched
		head.spike(v(s * 0.14, 1.23, -0.55), v(s * 0.1, 0.26, 0.04), 0.045, BONE, v(s * 0.06, 0.06, 0.24), 6)
	_grin(head, v(0, 0.83, -0.56), 0.25, 0.27, 0.2, 13, 0.085, 0.05, 1)
	for k in 5:
		head.spike(v(0, 1.28 - k * 0.05, -0.42 + k * 0.06), v(0, 0.08, 0.09), 0.022, BONE, Vector3.ZERO, 4)
	var jaw = Sculpt.new(3.0)
	jaw.tube([[v(-0.25, 0.86, -0.5), 0.03, 0.035], [v(-0.18, 0.74, -0.72), 0.05, 0.045], [v(0, 0.7, -0.83), 0.06, 0.045], [v(0.18, 0.74, -0.72), 0.05, 0.045], [v(0.25, 0.86, -0.5), 0.03, 0.035]], CHAR, 6, 0.06)
	_grin(jaw, v(0, 0.83, -0.55), 0.235, 0.255, 0.19, 12, 0.08, 0.05, 2)
	jaw.tube([[v(0, 0.78, -0.55), 0.06, 0.02], [v(0.02, 0.76, -0.8), 0.05, 0.016], [v(0.06, 0.62, -0.93), 0.035, 0.012], [v(0.08, 0.45, -0.9), 0.0, 0.0]], MEAT, 6, 0.05)
	_drip(jaw, v(-0.1, 0.7, -0.8), 0.22)
	_drip(jaw, v(0.05, 0.5, -0.91), 0.16)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 0.76, -0.40), head], ["jaw", "head", v(0, 0.76, -0.46), jaw],
		["arm_l", "body", v(-0.33, 0.62, -0.12), _imp_arm(-1.0, 0.62, 3.0)], ["arm_r", "body", v(0.30, 0.56, -0.10), _imp_arm(1.0, 0.72, 4.0)],
		["leg_l", "body", v(-0.17, -0.22, 0.26), _imp_leg(-1.0, 5.0)], ["leg_r", "body", v(0.17, -0.22, 0.26), _imp_leg(1.0, 6.0)]]

static func _imp_arm(side: float, length: float, salt: float):
	var arm = Sculpt.new(salt)
	var s := side
	var hand := v(s * 0.44, -0.2 - length * 0.5, -0.74)
	arm.tube([[v(s * 0.32, 0.6, -0.12), 0.075, 0.07], [v(s * 0.4, 0.4, -0.16), 0.065, 0.06], [v(s * 0.47, 0.16, -0.18), 0.045, 0.045], [v(s * 0.45, -0.1, -0.4), 0.06, 0.055], [hand, 0.035, 0.035]], CHAR, 8, 0.07)
	arm.spike(v(s * 0.47, 0.16, -0.18), v(s * 0.06, 0.04, 0.2), 0.032, BONE, v(0, 0.06, 0.04), 5)
	arm.blob(hand + v(0, 0, -0.04), v(0.085, 0.05, 0.09), HIDE, 0.1, 3, 8)
	for i in 4:
		var x := (i - 1.5) * 0.05
		arm.tube([[hand + v(x, 0, -0.09), 0.02, 0.02], [hand + v(x * 1.5, 0.02, -0.17), 0.019, 0.019], [hand + v(x * 1.8, -0.09, -0.27), 0.014, 0.014]], HIDE, 6, 0.04)
		arm.spike(hand + v(x * 1.8, -0.08, -0.26), v(x * 0.3, -0.14, -0.17), 0.018, BONE, v(0, -0.07, 0.05), 5)
	return arm

static func _imp_leg(side: float, salt: float):
	var leg = Sculpt.new(salt)
	var s := side
	leg.tube([[v(s * 0.15, -0.22, 0.28), 0.1, 0.1], [v(s * 0.22, -0.38, 0.14), 0.1, 0.095], [v(s * 0.23, -0.54, 0.0), 0.055, 0.055], [v(s * 0.2, -0.7, 0.2), 0.055, 0.055], [v(s * 0.17, -0.86, 0.32), 0.032, 0.032], [v(s * 0.17, -0.99, 0.1), 0.035, 0.035], [v(s * 0.17, -1.02, -0.12), 0.05, 0.028]], CHAR, 8, 0.08)
	for i in 3:
		leg.spike(v(s * 0.17 + (i - 1) * 0.045, -1.0, -0.1), v((i - 1) * 0.04, 0.01, -0.19), 0.024, BONE, v(0, -0.04, 0), 5)
	return leg

# ---------------------------------------------------------------- the crawler: a tarantula out of Hell
# Eight legs, eight eyes and two fangs as long as your forearm, over a mouth that is a man's. What burns
# on its back was put there by somebody. Rears right up before it jumps.

static func _bristles(sc, from: Vector3, to: Vector3, thick: float, count: int, length: float, colour: Color) -> void:
	var d := (to - from).normalized()
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var over := side.cross(d)
	for i in count:
		var a := i * 2.39996
		var out := side * cos(a) + over * sin(a)
		sc.spike(from.lerp(to, (i + 0.5) / count) + out * thick * 0.8, (out + d * 0.45) * length * (0.7 + 0.6 * _r(i)), 0.011, colour, Vector3.ZERO, 3)

static func _crawler() -> Array:
	var hair := Color(0.15, 0.045, 0.03, 1.0)
	var body = Sculpt.new(11.0)
	# The fore part: a low shield, grooved from the middle out, with a crown of thorns at the front of it.
	body.blob(v(0, 0.06, -0.18), v(0.42, 0.2, 0.5), CHAR, 0.05, 6, 14)
	for k in 8:
		var a := k * TAU / 8.0 + 0.39
		body.tube([[v(cos(a) * 0.07, 0.26, -0.18 + sin(a) * 0.08), 0.02, 0.02], [v(cos(a) * 0.27, 0.22, -0.18 + sin(a) * 0.32), 0.035, 0.03], [v(cos(a) * 0.42, 0.06, -0.18 + sin(a) * 0.5), 0.015, 0.015]], MEAT_DARK, 5, 0.08)
	for k in 7:
		var x := (k - 3) * 0.1
		body.spike(v(x, 0.22 - absf(x) * 0.2, -0.5 + absf(x) * 0.5), v(x * 0.9, 0.28 - absf(x) * 0.3, -0.04), 0.035, BONE, v(0, 0.04, 0.14), 6)
	body.tube([[v(0, 0.04, 0.22), 0.14, 0.12], [v(0, 0.1, 0.4), 0.1, 0.09], [v(0, 0.14, 0.52), 0.16, 0.14]], MEAT_DARK, 9, 0.06)
	# The sac behind: fat, furred, with its sign on top and the spinners at the end.
	body.blob(v(0, 0.24, 0.98), v(0.5, 0.42, 0.6), hair, 0.05, 8, 16)
	var dome := func(q: Vector2) -> Vector3: return v(0, 0.43 * sqrt(maxf(0.0, 1.0 - pow(q.x / 0.5, 2.0) - pow(q.y / 0.6, 2.0))) + 0.015, 0)
	_sigil(body, v(0, 0.24, 0.96), Vector3.RIGHT, Vector3.BACK, 0.31, 0.015, dome)
	for k in 70:
		var y := 1.0 - 2.0 * (k + 0.5) / 70.0
		var a := k * 2.39996
		var r := sqrt(1.0 - y * y)
		var n := v(cos(a) * r, y, sin(a) * r)
		if n.y > 0.72 or n.z < -0.75:
			continue
		body.spike(v(0, 0.24, 0.98) + n * v(0.49, 0.41, 0.59), (n + v(0, 0.1, 0.7)).normalized() * (0.13 + 0.12 * _r(k)), 0.013, hair if k % 4 else FAT, v(0, -0.05, 0), 3)
	for s in [-1.0, 1.0]:
		body.spike(v(s * 0.07, 0.14, 1.52), v(s * 0.07, 0.04, 0.26), 0.045, MEAT, v(0, 0.12, 0), 5)
	var head = Sculpt.new(12.0)
	head.blob(v(0, 0.06, -0.68), v(0.25, 0.19, 0.18), CHAR, 0.04, 5, 12)
	# Four big, four small. None of them agree where to look.
	for e in [[0.075, 0.12, -0.83, 0.06], [0.18, 0.15, -0.75, 0.042], [0.055, 0.235, -0.76, 0.032], [0.15, 0.25, -0.68, 0.026]]:
		for s in [-1.0, 1.0]:
			_stare(head, v(s * e[0], e[1], e[2]), e[3], COAL, v(s * e[0] * 1.6, (e[1] - 0.1) * 1.5, -1).normalized())
	_grin(head, v(0, -0.09, -0.66), 0.14, 0.15, 0.04, 10, 0.05, 0.03, 3)     # somebody's teeth
	for s in [-1.0, 1.0]:
		# The feelers, short and thick, always working.
		head.tube([[v(s * 0.2, 0.0, -0.66), 0.05, 0.05], [v(s * 0.36, 0.12, -0.9), 0.045, 0.045], [v(s * 0.34, -0.1, -1.14), 0.04, 0.04], [v(s * 0.28, -0.4, -1.2), 0.045, 0.045], [v(s * 0.27, -0.48, -1.21), 0.0, 0.0]], hair, 8, 0.08)
		_bristles(head, v(s * 0.36, 0.12, -0.9), v(s * 0.28, -0.4, -1.2), 0.04, 10, 0.1, FAT)
	var jaw = Sculpt.new(13.0)
	for s in [-1.0, 1.0]:
		jaw.blob(v(s * 0.11, -0.02, -0.92), v(0.1, 0.12, 0.17), hair, 0.05, 5, 10)
		_bristles(jaw, v(s * 0.12, 0.05, -0.8), v(s * 0.12, 0.0, -1.06), 0.09, 8, 0.08, FAT)
		jaw.spike(v(s * 0.12, -0.04, -1.05), v(s * 0.01, -0.46, -0.1), 0.055, Color(0.07, 0.012, 0.012, 0.7), v(-s * 0.05, -0.05, 0.24), 7)
		_drip(jaw, v(s * 0.1, -0.5, -0.98), 0.2 if s > 0.0 else 0.32)
	var parts: Array = [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 0.04, -0.55), head], ["jaw", "head", v(0, 0.02, -0.74), jaw]]
	# Legs in pairs, front to back: up to a high knee, out, and down to a single hooked toe.
	var lay := [[-0.46, -0.95], [-0.24, -0.3], [0.0, 0.35], [0.2, 1.0]]
	for i in 8:
		var s := -1.0 if i % 2 == 0 else 1.0
		var row: Array = lay[i / 2]
		var leg = Sculpt.new(21.0 + i)
		var hip := v(s * 0.34, 0.02, row[0])
		var knee := v(s * 0.82, 0.74 + 0.06 * (i % 3), row[0] + row[1] * 0.45)
		var shin := v(s * 1.2, 0.3, row[0] + row[1] * 0.78)
		var toe := v(s * 1.42, -0.79, row[0] + row[1] * 1.05)
		leg.tube([[hip, 0.08, 0.08], [hip.lerp(knee, 0.3), 0.1, 0.1], [knee, 0.06, 0.06]], CHAR, 9, 0.05)
		leg.blob(knee, Vector3.ONE * 0.075, MEAT, 0.08, 3, 8)
		leg.tube([[knee, 0.06, 0.06], [shin, 0.066, 0.066], [shin.lerp(toe, 0.55), 0.035, 0.035], [toe, 0.014, 0.014]], CHAR, 8, 0.05)
		leg.tube([[shin + v(0, 0.03, 0), 0.074, 0.074], [shin + v(s * 0.02, -0.06, 0), 0.07, 0.07]], Color(0.42, 0.06, 0.02, 1.0), 8, 0.04)        # the red band
		leg.spike(toe + v(0, 0.02, 0), v(s * 0.05, -0.07, -0.05), 0.018, BONE, Vector3.ZERO, 4)
		leg.spike(knee, v(s * 0.02, 0.17, 0.05), 0.03, BONE, v(s * 0.06, 0, 0), 5)
		_bristles(leg, hip, knee, 0.085, 14, 0.12, hair)
		_bristles(leg, knee, shin, 0.06, 12, 0.14, FAT)
		_bristles(leg, shin, toe, 0.04, 18, 0.12, hair)
		parts.append(["leg%d" % i, "body", hip, leg])
	return parts

# ---------------------------------------------------------------- the flayed
# A man with his skin off. It still hangs from his waist and wrists, like clothes he was too tired to
# finish taking off. No lids, no lips.

static func _flayed() -> Array:
	var body = Sculpt.new(31.0)
	body.tube([[v(0, -0.66, 0.12), 0.17, 0.12], [v(0, -0.42, 0.08), 0.16, 0.11], [v(0, 0.0, 0.03), 0.12, 0.09], [v(0, 0.4, -0.02), 0.2, 0.13], [v(0, 0.85, -0.08), 0.26, 0.16], [v(0, 1.1, -0.12), 0.24, 0.13], [v(0, 1.22, -0.14), 0.08, 0.08], [v(0, 1.42, -0.2), 0.07, 0.07]], MEAT_DARK, 11, 0.05)
	for s in [-1.0, 1.0]:
		# Breast, belly, flank and neck, strand by strand.
		for k in 5:
			body.tube([[v(s * 0.03, 1.02 - k * 0.075, -0.22), 0.012, 0.012], [v(s * 0.13, 1.03 - k * 0.06, -0.25), 0.038, 0.026], [v(s * 0.25, 1.08 - k * 0.025, -0.1), 0.012, 0.012]], MEAT, 5, 0.1)
			body.blob(v(s * 0.05, 0.52 - k * 0.15, -0.115 + 0.012 * k), v(0.045, 0.066, 0.03), MEAT, 0.08, 3, 7)
			body.tube([[v(s * 0.23, 0.66 - k * 0.12, -0.06), 0.01, 0.01], [v(s * 0.17, 0.55 - k * 0.12, -0.11), 0.026, 0.02], [v(s * 0.09, 0.42 - k * 0.12, -0.1), 0.01, 0.01]], MEAT, 5, 0.08)
		for k in 3:
			body.tube([[v(s * (0.04 + k * 0.05), 1.14, -0.14), 0.014, 0.014], [v(s * (0.045 + k * 0.012), 1.3, -0.2 + k * 0.04), 0.022, 0.02], [v(s * 0.05, 1.46, -0.22 + k * 0.04), 0.012, 0.012]], MEAT, 5, 0.06)
		body.tube([[v(s * 0.03, 1.13, -0.23), 0.018, 0.018], [v(s * 0.26, 1.18, -0.12), 0.018, 0.018]], BONE, 5, 0.05)
		body.blob(v(s * 0.26, 1.1, -0.07), v(0.095, 0.095, 0.095), MEAT, 0.1, 4, 8)
	_cage(body, v(0, 0.82, -0.04), 0.245, 0.165, 5, 0.085, 0.014, BONE, 4)
	_vertebrae(body, v(0, 1.3, -0.1), v(0, -0.5, 0.2), 13, 0.04, BONE)
	# Opened down the middle, and a light left on inside.
	body.blob(v(0.01, 0.34, -0.12), v(0.055, 0.24, 0.04), VOID, 0.1, 4, 8)
	body.blob(v(0.01, 0.4, -0.13), v(0.03, 0.1, 0.03), EMBER, 0.1, 3, 6)
	_guts(body, v(0.02, 0.18, -0.12), 0.07, 0.72, 5, 0.03)
	for k in 14:          # his skin, round the hips
		var a := k * TAU / 14.0
		var r := v(cos(a) * 0.18, -0.48, 0.09 + sin(a) * 0.14)
		var l := 0.5 + 0.35 * _r(k)
		body.tube([[r, 0.055, 0.014], [r + v(cos(a) * 0.08, -l * 0.4, sin(a) * 0.08), 0.07, 0.012], [r + v(cos(a) * 0.05, -l * 0.8, sin(a) * 0.1), 0.045, 0.01], [r + v(cos(a) * 0.1, -l, sin(a) * 0.1), 0.0, 0.0]], PALLID, 5, 0.12)
	var head = Sculpt.new(32.0)
	_meat(head, [[v(0, 1.3, -0.16), 0.07, 0.07], [v(0, 1.45, -0.22), 0.055, 0.055], [v(0, 1.6, -0.27), 0.08, 0.08]], MEAT_DARK, MEAT, 8, 5)
	head.blob(v(0, 1.68, -0.28), v(0.155, 0.185, 0.17), MEAT_DARK, 0.04, 6, 12)
	head.blob(v(0, 1.78, -0.25), v(0.14, 0.11, 0.15), BONE, 0.05, 4, 10)          # the skull where the scalp was
	for s in [-1.0, 1.0]:
		_stare(head, v(s * 0.065, 1.69, -0.41), 0.042, ENAMEL)
		for k in 3:
			head.tube([[v(s * 0.15, 1.7 - k * 0.04, -0.26), 0.01, 0.01], [v(s * 0.125, 1.64 - k * 0.04, -0.36), 0.022, 0.018], [v(s * 0.06, 1.585 - k * 0.012, -0.43), 0.01, 0.01]], MEAT, 5, 0.08)
		head.tube([[v(s * 0.13, 1.75, -0.36), 0.01, 0.01], [v(s * 0.065, 1.755, -0.435), 0.02, 0.014], [v(s * 0.01, 1.73, -0.44), 0.01, 0.01]], MEAT, 5, 0.06)
		head.blob(v(s * 0.016, 1.63, -0.447), v(0.012, 0.024, 0.014), PUPIL, 0.0, 2, 5)
		_drip(head, v(s * 0.065, 1.65, -0.45), 0.16)
	_grin(head, v(0, 1.53, -0.29), 0.1, 0.165, 0.05, 11, 0.042, 0.012, 1)
	for k in 9:          # nailed on: what he was made to wear
		var a := k * TAU / 9.0
		head.spike(v(cos(a) * 0.15, 1.83, -0.26 + sin(a) * 0.16), v(cos(a) * 0.09, 0.07 + 0.05 * (k % 2), sin(a) * 0.09), 0.012, METAL, Vector3.ZERO, 4)
	var jaw = Sculpt.new(33.0)
	jaw.tube([[v(-0.11, 1.56, -0.24), 0.022, 0.03], [v(-0.09, 1.45, -0.38), 0.026, 0.026], [v(0, 1.42, -0.45), 0.03, 0.026], [v(0.09, 1.45, -0.38), 0.026, 0.026], [v(0.11, 1.56, -0.24), 0.022, 0.03]], BONE, 6, 0.06)
	_grin(jaw, v(0, 1.53, -0.285), 0.095, 0.16, 0.05, 10, 0.04, 0.012, 2)
	_drip(jaw, v(0.02, 1.42, -0.46), 0.3)
	_drip(jaw, v(-0.05, 1.43, -0.43), 0.18)
	var arms: Array = []
	var legs: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(34.0 + s)
		var long: float = 1.0 if s < 0 else 1.18
		var wrist := v(s * 0.3, -0.72 * long, -0.33)
		_meat(arm, [[v(s * 0.26, 1.08, -0.07), 0.07, 0.065], [v(s * 0.34, 0.45, -0.08), 0.045, 0.045], [v(s * 0.32, 0.1, -0.14), 0.055, 0.05], [wrist, 0.028, 0.028]], MEAT_DARK, MEAT, 8, 4)
		arm.blob(wrist + v(0, -0.06, -0.02), v(0.045, 0.07, 0.03), MEAT, 0.08, 3, 8)
		for i in 5:
			var x := (i - 2) * 0.024
			var f := wrist + v(x, -0.12, -0.02)
			arm.tube([[f, 0.013, 0.013], [f + v(x * 0.8, -0.16, -0.05), 0.013, 0.013], [f + v(x, -0.34 - 0.03 * (i % 3), -0.02), 0.009, 0.009]], BONE, 5, 0.06)
			arm.spike(f + v(x, -0.33 - 0.03 * (i % 3), -0.02), v(0, -0.13, 0.02), 0.011, CHAR, v(0, 0, 0.03), 4)
		_shreds(arm, wrist + v(0, 0.05, 0.02), 5, 0.62, 0.12, PALLID, 34.0 + s)      # the sleeve of himself, inside out
		arms.append(arm)
		var leg = Sculpt.new(36.0 + s)
		_meat(leg, [[v(s * 0.11, -0.62, 0.1), 0.095, 0.095], [v(s * 0.15, -1.02, 0.0), 0.05, 0.05], [v(s * 0.14, -1.18, 0.07), 0.055, 0.055], [v(s * 0.13, -1.45, 0.06), 0.03, 0.03]], MEAT_DARK, MEAT, 8, 4)
		leg.tube([[v(s * 0.13, -1.45, 0.08), 0.035, 0.03], [v(s * 0.14, -1.49, -0.1), 0.045, 0.024], [v(s * 0.15, -1.5, -0.24), 0.04, 0.014]], MEAT, 7, 0.06)
		for i in 5:
			leg.spike(v(s * 0.15 + (i - 2) * 0.017, -1.5, -0.22), v(0, -0.005, -0.07), 0.01, BONE, Vector3.ZERO, 4)
		legs.append(leg)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 1.4, -0.14), head], ["jaw", "head", v(0, 1.5, -0.2), jaw],
		["arm_l", "body", v(-0.22, 1.1, -0.06), arms[0]], ["arm_r", "body", v(0.22, 1.1, -0.06), arms[1]],
		["leg_l", "body", v(-0.12, -0.6, 0.1), legs[0]], ["leg_r", "body", v(0.12, -0.6, 0.1), legs[1]]]

# ---------------------------------------------------------------- the abomination
# A congregation. Everyone in it is still awake. The belly is the mouth they share.

static func _abomination() -> Array:
	var flesh := Color(0.24, 0.1, 0.075, 1.0)
	var body = Sculpt.new(41.0)
	body.tube([[v(0, -1.0, 0.3), 0.6, 0.5], [v(0, -0.6, 0.2), 0.9, 0.75], [v(0, 0.0, 0.1), 1.02, 0.82], [v(0.05, 0.6, 0.0), 0.98, 0.74], [v(0.1, 1.1, -0.15), 0.85, 0.62], [v(0.1, 1.5, -0.4), 0.4, 0.36]], flesh, 13, 0.07)
	body.blob(v(0.85, 1.05, -0.1), v(0.56, 0.5, 0.52), flesh, 0.08, 5, 11)
	body.blob(v(-0.72, 0.88, 0.0), v(0.34, 0.34, 0.34), MEAT_DARK, 0.12, 4, 9)
	# The belly, split from breastbone to groin. The edges are teeth.
	body.blob(v(0, -0.1, -0.66), v(0.34, 0.66, 0.14), VOID, 0.04, 6, 12)
	body.blob(v(0, -0.15, -0.68), v(0.15, 0.36, 0.13), EMBER, 0.1, 4, 8)
	for s in [-1.0, 1.0]:
		var lip: Array = []
		for k in 10:
			var u := k / 9.0
			var bow := sin(u * PI)
			var p := v(s * (0.04 + 0.36 * bow), 0.58 - u * 1.36, -0.6 - 0.2 * bow)
			lip.append([p, 0.05 + 0.03 * bow, 0.05 + 0.03 * bow])
			if k > 0 and k < 9:
				body.spike(p + v(0, 0, -0.03), v(-s * (0.2 + 0.1 * (k % 2)), 0.03, -0.08), 0.05, ENAMEL, v(0, -0.03, 0.05), 5)
		body.tube(lip, MEAT, 7, 0.12)
	_guts(body, v(0.05, -0.72, -0.62), 0.2, 0.95, 4, 0.07)
	# The others.
	for f in [[-0.62, 0.42, -0.5, -0.5, 0.1, -0.86, 0.8], [0.68, 0.36, -0.52, 0.55, 0.0, -0.83, 0.72], [0.98, 1.22, -0.5, 0.3, 0.15, -0.94, 0.85], [-0.86, -0.35, -0.22, -0.92, 0.0, -0.39, 0.75], [0.9, -0.35, -0.3, 0.9, 0.0, -0.44, 0.65], [0.2, 0.9, 0.62, 0.1, 0.2, 0.97, 0.9]]:
		_face_in(body, v(f[0], f[1], f[2]), v(f[3], f[4], f[5]).normalized(), f[6], PALLID)
	# Arms of people who have not finished coming out, all reaching.
	for a in [[v(-0.5, 1.2, 0.2), v(-0.5, 0.6, -0.1)], [v(0.35, 1.45, 0.1), v(0.2, 0.75, -0.15)], [v(-0.1, 1.35, 0.3), v(-0.15, 0.7, 0.35)], [v(0.75, 0.2, 0.55), v(0.45, 0.3, 0.5)]]:
		var wrist: Vector3 = a[0] + a[1]
		body.tube([[a[0], 0.085, 0.085], [a[0] + a[1] * 0.55 + v(0.1, 0.05, 0.1), 0.055, 0.055], [wrist, 0.035, 0.035]], PALLID, 7, 0.08)
		for f in 5:
			var u := (f - 2) * 0.35
			body.tube([[wrist, 0.02, 0.02], [wrist + v(sin(u) * 0.1, 0.1, -cos(u) * 0.04), 0.017, 0.017], [wrist + v(sin(u) * 0.16, 0.15, -0.1), 0.0, 0.0]], PALLID, 5, 0.06)
	_vertebrae(body, v(0.05, 1.45, 0.15), v(0, -0.7, 0.75), 9, 0.13, BONE)
	var head = Sculpt.new(42.0)
	head.blob(v(0.1, 1.66, -0.78), v(0.36, 0.36, 0.36), flesh * Color(1.15, 1.1, 1.1, 1), 0.05, 6, 12)
	head.tube([[v(-0.2, 1.8, -1.0), 0.06, 0.05], [v(0.0, 1.78, -1.14), 0.085, 0.06], [v(0.1, 1.72, -1.16), 0.06, 0.05], [v(0.22, 1.78, -1.14), 0.085, 0.06], [v(0.4, 1.8, -1.0), 0.06, 0.05]], flesh * Color(0.75, 0.7, 0.7, 1), 7, 0.08)
	_stare(head, v(-0.04, 1.66, -1.1), 0.07, COAL)
	_stare(head, v(0.25, 1.69, -1.09), 0.1, COAL)
	_stare(head, v(0.36, 1.5, -0.99), 0.05, COAL)
	_grin(head, v(0.1, 1.42, -0.8), 0.3, 0.34, 0.1, 11, 0.12, 0.05, 1)
	for s in [-1.0, 1.0]:
		head.tube([[v(0.1 + s * 0.22, 1.92, -0.78), 0.1, 0.1], [v(0.1 + s * 0.52, 2.16, -0.72), 0.085, 0.085], [v(0.1 + s * 0.72, 2.1, -0.98), 0.06, 0.06], [v(0.1 + s * 0.66, 1.95, -1.26), 0.0, 0.0]], BONE, 8, 0.1)
	for k in 5:
		head.spike(v(-0.14 + k * 0.12, 1.96 + 0.03 * (k % 2), -0.82), v(0, 0.16, 0.0), 0.02, METAL, Vector3.ZERO, 4)
	var jaw = Sculpt.new(43.0)
	jaw.tube([[v(-0.2, 1.46, -0.72), 0.08, 0.08], [v(-0.14, 1.26, -1.0), 0.1, 0.09], [v(0.1, 1.2, -1.14), 0.12, 0.09], [v(0.34, 1.26, -1.0), 0.1, 0.09], [v(0.4, 1.46, -0.72), 0.08, 0.08]], flesh, 7, 0.08)
	_grin(jaw, v(0.1, 1.42, -0.78), 0.28, 0.33, 0.1, 10, 0.12, 0.05, 2)
	_drip(jaw, v(0.0, 1.16, -1.14), 0.4)
	_drip(jaw, v(0.24, 1.18, -1.08), 0.28)
	# The great arm, ending in a fist made of other people's.
	var big = Sculpt.new(44.0)
	var fist := v(1.05, -1.35, -0.92)
	_meat(big, [[v(0.9, 1.0, -0.1), 0.34, 0.32], [v(1.2, 0.2, -0.28), 0.25, 0.25], [v(1.15, -0.5, -0.6), 0.32, 0.3], [v(1.05, -1.05, -0.82), 0.26, 0.26]], flesh, MEAT, 10, 5)
	big.blob(fist, v(0.5, 0.46, 0.5), MEAT_DARK, 0.1, 5, 10)
	for k in 9:
		var a := k * 2.39996
		var p := fist + v(cos(a) * 0.4, 0.35 - k * 0.085, sin(a) * 0.4)
		var out := (p - fist).normalized()
		var side := out.cross(Vector3.UP).normalized()
		big.blob(p, v(0.17, 0.15, 0.17), PALLID, 0.1, 3, 8)
		for f in 4:
			var x := side * (f - 1.5) * 0.07
			big.tube([[p + out * 0.1 + x + v(0, 0.07, 0), 0.035, 0.035], [p + out * 0.2 + x, 0.04, 0.04], [p + out * 0.12 + x - v(0, 0.1, 0), 0.03, 0.03]], PALLID, 5, 0.08)
	for k in 4:
		big.spike(v(1.0 + k * 0.1, -0.9 - k * 0.15, -1.1), v(0.1 * (k - 1.5), 0.2, -0.45), 0.06, BONE, v(0, 0.1, 0), 6)
	_face_in(big, v(1.32, -0.18, -0.62), v(0.4, 0.1, -0.91).normalized(), 0.6, PALLID)
	var small = Sculpt.new(45.0)
	_meat(small, [[v(-0.75, 0.8, 0.0), 0.12, 0.11], [v(-1.0, 0.12, -0.1), 0.07, 0.07], [v(-0.98, -0.2, -0.28), 0.085, 0.08], [v(-0.9, -0.95, -0.62), 0.045, 0.045]], MEAT_DARK, MEAT, 8, 4)
	small.blob(v(-0.9, -1.02, -0.66), v(0.09, 0.07, 0.1), MEAT, 0.1, 3, 8)
	for f in 5:
		var u := (f - 2) * 0.35
		small.tube([[v(-0.9 + sin(u) * 0.08, -1.04, -0.72), 0.026, 0.026], [v(-0.9 + sin(u) * 0.2, -1.0, -0.95), 0.022, 0.022], [v(-0.9 + sin(u) * 0.28, -1.2, -1.12), 0.015, 0.015]], BONE, 5, 0.06)
		small.spike(v(-0.9 + sin(u) * 0.28, -1.19, -1.11), v(0, -0.2, -0.04), 0.018, CHAR, v(0, 0, 0.07), 4)
	var legs: Array = []
	for s in [-1.0, 1.0]:
		var leg = Sculpt.new(46.0 + s)
		var thick: float = 1.0 if s < 0 else 1.12
		leg.tube([[v(s * 0.45, -0.7, 0.3), 0.42 * thick, 0.4 * thick], [v(s * 0.55, -1.2, 0.12), 0.36 * thick, 0.34 * thick], [v(s * 0.53, -1.5, 0.12), 0.24, 0.24], [v(s * 0.5, -1.85, 0.2), 0.25, 0.25], [v(s * 0.5, -2.2, 0.1), 0.17, 0.17], [v(s * 0.5, -2.26, -0.25), 0.24, 0.1], [v(s * 0.5, -2.28, -0.46), 0.2, 0.06]], flesh, 10, 0.09)
		for k in 4:
			leg.tube([[v(s * 0.5 + (k - 1.5) * 0.1, -1.0, -0.2), 0.02, 0.02], [v(s * 0.53 + (k - 1.5) * 0.08, -1.4, -0.13), 0.04, 0.03], [v(s * 0.5 + (k - 1.5) * 0.06, -1.95, -0.04), 0.015, 0.015]], MEAT, 5, 0.1)
		for i in 5:
			leg.blob(v(s * 0.5 + (i - 2) * 0.085, -2.28, -0.5), v(0.045, 0.04, 0.07), PALLID, 0.08, 3, 7)
			leg.spike(v(s * 0.5 + (i - 2) * 0.085, -2.27, -0.54), v(0, 0.0, -0.1), 0.03, CHAR, v(0, -0.03, 0), 4)
		leg.tube([[v(s * 0.5 - 0.22, -1.98, 0.1), 0.035, 0.05], [v(s * 0.5, -1.99, -0.14), 0.035, 0.05], [v(s * 0.5 + 0.22, -1.98, 0.1), 0.035, 0.05]], METAL, 6, 0.0)      # a shackle
		legs.append(leg)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0.1, 1.5, -0.45), head], ["jaw", "head", v(0.1, 1.45, -0.7), jaw],
		["arm_r", "body", v(0.9, 1.0, -0.1), big], ["arm_l", "body", v(-0.75, 0.8, 0.1), small],
		["leg_l", "body", v(-0.45, -0.7, 0.3), legs[0]], ["leg_r", "body", v(0.45, -0.7, 0.3), legs[1]]]

# ---------------------------------------------------------------- the spitter
# A tick the size of a horse, so full it has gone to glass, and on the front of it the face of an infant.
# What it took it gives back. (legs: three on a side, moving as one part.)

static func _spitter() -> Array:
	var shell := Color(0.13, 0.03, 0.018, 0.78)
	var shell_dark := Color(0.05, 0.016, 0.012, 0.78)
	var baby := Color(0.52, 0.4, 0.31, 1.0)
	var glass := Color(0.36, 0.04, 0.022, 0.72)
	var body = Sculpt.new(51.0)
	# The bag: tight, red and shining, veined, with the light of what is in it coming through at the belly.
	body.blob(v(0, 0.28, 0.72), v(0.95, 0.88, 1.05), glass, 0.025, 10, 20)
	body.blob(v(0, -0.12, 0.55), v(0.62, 0.52, 0.7), Color(0.9, 0.11, 0.02, 0.0), 0.04, 6, 12)
	for k in 16:
		var a := k * TAU / 16.0
		var path: Array = []
		for i in 8:
			var th := 0.25 + i * 0.36
			var n := v(cos(a + 0.22 * sin(i * 2.1 + k)) * sin(th), sin(a + 0.22 * sin(i * 2.1 + k)) * sin(th), -cos(th))
			path.append([v(0, 0.28, 0.72) + n * v(0.955, 0.885, 1.055), 0.03 * (1.0 - i * 0.1), 0.022 * (1.0 - i * 0.1)])
		body.tube(path, shell_dark if k % 2 else MEAT, 5, 0.08)
	for k in 34:          # wet black bristles
		var y := 1.0 - 1.5 * (k + 0.5) / 34.0
		var a := k * 2.39996
		var r := sqrt(1.0 - y * y)
		var n := v(cos(a) * r, y, sin(a) * r)
		body.spike(v(0, 0.28, 0.72) + n * v(0.94, 0.87, 1.04), (n + v(0, 0, 0.5)).normalized() * (0.16 + 0.12 * _r(k)), 0.016, CHAR, Vector3.ZERO, 4)
	# The plate on its back, with a goat's sign worn into it, and the fore part the legs come out of.
	body.blob(v(0, 0.72, -0.02), v(0.56, 0.34, 0.5), shell, 0.04, 7, 16)
	_sigil(body, v(0, 0.72, 0.02), Vector3.RIGHT, Vector3.BACK, 0.3, 0.014, func(q: Vector2) -> Vector3: return v(0, 0.345 * sqrt(maxf(0.0, 1.0 - pow(q.x / 0.56, 2.0) - pow((q.y + 0.04) / 0.5, 2.0))) + 0.014, 0))
	body.blob(v(0, 0.0, -0.3), v(0.48, 0.4, 0.42), shell_dark, 0.05, 6, 14)
	for s in [-1.0, 1.0]:
		for k in 3:
			body.spike(v(s * (0.3 + 0.08 * k), 0.85 - k * 0.1, -0.3 + k * 0.2), v(s * 0.2, 0.34 - 0.05 * k, -0.12), 0.055, BONE, v(s * 0.05, 0.05, -0.12), 6)
	var neck = Sculpt.new(52.0)
	neck.tube([[v(0, 0.2, -0.45), 0.27, 0.25], [v(0, 0.28, -0.72), 0.2, 0.19], [v(0, 0.38, -0.95), 0.16, 0.16]], MEAT_DARK, 10, 0.07)
	for k in 5:
		var z := -0.55 - k * 0.09
		var y := 0.22 + k * 0.035
		neck.tube([[v(-0.25 + k * 0.02, y, z), 0.02, 0.03], [v(-0.15, y + 0.2 - k * 0.01, z), 0.028, 0.034], [v(0.15, y + 0.2 - k * 0.01, z), 0.028, 0.034], [v(0.25 - k * 0.02, y, z), 0.02, 0.03]], shell, 6, 0.05)
	var sac = Sculpt.new(53.0)          # the crop, under the throat: it fills before it spits
	sac.blob(v(0, 0.1, -0.78), v(0.22, 0.2, 0.22), Color(0.62, 0.5, 0.06, 0.0), 0.05, 6, 11)
	for k in 7:
		var a := k * PI / 6.0
		sac.tube([[v(cos(a) * 0.2, 0.18, -0.72 - sin(a) * 0.1), 0.014, 0.014], [v(cos(a) * 0.2, 0.02, -0.8 - sin(a) * 0.17), 0.02, 0.02], [v(cos(a) * 0.08, -0.1, -0.8), 0.012, 0.012]], MEAT_DARK, 5, 0.1)
	var head = Sculpt.new(54.0)
	# Round, soft, bald: it would be a baby's, if the mouth stopped where it should.
	var c := v(0, 0.56, -1.1)
	head.blob(c, v(0.36, 0.37, 0.34), baby, 0.025, 9, 17)
	for s in [-1.0, 1.0]:
		head.blob(c + v(s * 0.19, -0.12, -0.2), v(0.11, 0.1, 0.1), baby * Color(1.05, 0.82, 0.78, 1), 0.04, 5, 10)
		_stare(head, c + v(s * 0.13, 0.05, -0.28), 0.068, PUPIL.lightened(0.02))
		head.blob(c + v(s * 0.13, 0.05, -0.345), v(0.02, 0.02, 0.012), COAL, 0.0, 3, 6)
		head.tube([[c + v(s * 0.13, -0.02, -0.34), 0.016, 0.01], [c + v(s * 0.15, -0.13, -0.32), 0.013, 0.008], [c + v(s * 0.14, -0.28, -0.24), 0.0, 0.0]], PUPIL, 4, 0.05)
		head.tube([[c + v(s * 0.04, 0.2, -0.3), 0.018, 0.014], [c + v(s * 0.2, 0.14, -0.27), 0.024, 0.016]], baby * Color(0.7, 0.55, 0.5, 1), 6, 0.05)      # worried brows
		head.blob(c + v(s * 0.35, -0.02, 0.02), v(0.035, 0.08, 0.055), baby, 0.06, 4, 8)
		head.tube([[c + v(s * 0.2, 0.29, -0.06), 0.05, 0.05], [c + v(s * 0.3, 0.44, -0.12), 0.036, 0.036], [c + v(s * 0.29, 0.56, -0.24), 0.0, 0.0]], BONE, 7, 0.06)
		# Shears, where a tick has them, folded in under the cheeks.
		head.tube([[c + v(s * 0.26, -0.22, -0.1), 0.05, 0.045], [c + v(s * 0.36, -0.32, -0.34), 0.042, 0.036], [c + v(s * 0.2, -0.36, -0.58), 0.0, 0.0]], shell_dark, 7, 0.05)
	head.blob(c + v(0, -0.04, -0.35), v(0.036, 0.03, 0.028), baby, 0.04, 4, 8)
	_grin(head, c + v(0, -0.23, -0.07), 0.22, 0.32, 0.07, 13, 0.07, 0.07, 1)
	var jaw = Sculpt.new(55.0)
	jaw.tube([[c + v(-0.25, -0.18, 0.02), 0.05, 0.06], [c + v(-0.2, -0.36, -0.2), 0.06, 0.055], [c + v(0, -0.41, -0.3), 0.07, 0.055], [c + v(0.2, -0.36, -0.2), 0.06, 0.055], [c + v(0.25, -0.18, 0.02), 0.05, 0.06]], baby, 8, 0.04)
	_grin(jaw, c + v(0, -0.23, -0.06), 0.21, 0.31, 0.07, 12, 0.065, 0.07, 2)
	for k in 5:          # it does not stop running
		var l := 0.2 + 0.25 * _r(k + 3)
		var p := c + v(-0.12 + k * 0.06, -0.39, -0.32)
		jaw.tube([[p, 0.018, 0.014], [p + v(0, -l * 0.7, 0), 0.011, 0.011], [p + v(0, -l, 0), 0.022, 0.022], [p + v(0, -l - 0.04, 0), 0.0, 0.0]], Color(0.62, 0.5, 0.06, 0.0), 5, 0.0)
	var legs: Array = []
	for s in [-1.0, 1.0]:
		var leg = Sculpt.new(56.0 + s)
		for k in 3:
			var hip := v(s * 0.36, -0.05, -0.5 + k * 0.28)
			var reach: float = [-0.75, 0.05, 0.75][k]
			var knee := v(s * 1.02, 0.42 + 0.08 * k, hip.z + reach * 0.5)
			var shin := v(s * 1.26, -0.25, hip.z + reach * 0.8)
			var toe := v(s * 1.4, -1.16, hip.z + reach * 1.05)
			leg.tube([[hip, 0.13, 0.12], [hip.lerp(knee, 0.5), 0.14, 0.12], [knee, 0.075, 0.075]], shell, 9, 0.05)
			leg.tube([[knee, 0.085, 0.085], [shin, 0.075, 0.075], [toe, 0.02, 0.02]], shell_dark, 8, 0.05)
			leg.spike(knee, v(s * 0.05, 0.2, 0.02), 0.04, BONE, v(s * 0.06, 0, 0), 5)
			for i in 5:
				leg.spike(knee.lerp(shin, 0.2 + i * 0.18), v(s * 0.14, -0.02, 0.06 * (i % 3 - 1)), 0.016, BONE, Vector3.ZERO, 4)
			for e in [-1.0, 1.0]:
				leg.spike(toe, v(s * 0.07, -0.03, e * 0.08), 0.02, BONE, v(0, -0.02, 0), 4)
		legs.append(leg)
	return [["body", "", Vector3.ZERO, body], ["neck", "body", v(0, 0.2, -0.45), neck], ["sac", "neck", v(0, 0.14, -0.74), sac],
		["head", "neck", v(0, 0.45, -0.88), head], ["jaw", "head", v(0, 0.4, -1.06), jaw],
		["leg_l", "body", v(-0.35, 0.0, -0.2), legs[0]], ["leg_r", "body", v(0.35, 0.0, -0.2), legs[1]]]

# ---------------------------------------------------------------- the stalker
# Black against black, and then a white face in it with nothing above the mouth.

static func _stalker() -> Array:
	var dark := Color(0.035, 0.03, 0.034, 1.0)
	var white := Color(0.66, 0.62, 0.56, 1.0)
	var body = Sculpt.new(61.0)
	body.tube([[v(0, -0.55, 0.38), 0.11, 0.1], [v(0, -0.3, 0.26), 0.075, 0.07], [v(0, 0.0, 0.08), 0.07, 0.065], [v(0, 0.35, -0.16), 0.14, 0.11], [v(0, 0.66, -0.4), 0.17, 0.11], [v(0, 0.8, -0.5), 0.05, 0.05], [v(0, 0.94, -0.62), 0.04, 0.04], [v(0, 1.04, -0.7), 0.045, 0.045]], dark, 9, 0.06)
	_cage(body, v(0, 0.64, -0.3), 0.17, 0.13, 7, 0.075, 0.011, dark.lightened(0.12))
	_vertebrae(body, v(0, 0.95, -0.55), v(0, -0.5, 0.45), 15, 0.032, dark.lightened(0.18), v(0, 0.5, 1))
	_shreds(body, v(0.0, 0.5, -0.05), 9, 1.0, 0.34, dark, 61.0)
	var head = Sculpt.new(62.0)
	head.tube([[v(0, 0.82, -0.5), 0.05, 0.05], [v(0, 0.95, -0.64), 0.04, 0.04], [v(0, 1.14, -0.8), 0.085, 0.085]], dark, 8, 0.06)
	head.blob(v(0, 1.16, -0.82), v(0.115, 0.19, 0.14), dark, 0.04, 6, 11, v(0.2, 0, 0))
	head.blob(v(0, 1.15, -0.88), v(0.102, 0.18, 0.105), white, 0.03, 7, 12, v(0.16, 0, 0))
	for s in [-1.0, 1.0]:
		# Where the eyes were: two dents, and they still run. The mouth is cut up to the ears.
		head.blob(v(s * 0.045, 1.21, -0.975), v(0.026, 0.032, 0.012), MEAT_DARK, 0.1, 3, 7)
		head.tube([[v(s * 0.045, 1.19, -0.99), 0.008, 0.006], [v(s * 0.05, 1.1, -0.99), 0.006, 0.006], [v(s * 0.054, 1.02, -0.965), 0.0, 0.0]], BLOOD, 4, 0.1)
		head.tube([[v(s * 0.07, 1.06, -0.95), 0.007, 0.006], [v(s * 0.105, 1.12, -0.89), 0.007, 0.006], [v(s * 0.115, 1.18, -0.83), 0.0, 0.0]], MEAT, 4, 0.1)
	_grin(head, v(0, 1.04, -0.87), 0.092, 0.105, 0.075, 14, 0.04, 0.012, 1)
	var jaw = Sculpt.new(63.0)
	jaw.tube([[v(-0.09, 1.06, -0.82), 0.018, 0.022], [v(-0.065, 0.97, -0.92), 0.022, 0.02], [v(0, 0.945, -0.97), 0.026, 0.02], [v(0.065, 0.97, -0.92), 0.022, 0.02], [v(0.09, 1.06, -0.82), 0.018, 0.022]], white, 6, 0.04)
	_grin(jaw, v(0, 1.04, -0.865), 0.088, 0.1, 0.07, 13, 0.038, 0.012, 2)
	jaw.tube([[v(0, 1.0, -0.85), 0.026, 0.01], [v(0.01, 0.97, -1.0), 0.024, 0.009], [v(0.03, 0.82, -1.08), 0.018, 0.007], [v(0.01, 0.62, -1.05), 0.012, 0.005], [v(0.03, 0.5, -1.0), 0.0, 0.0]], MEAT, 5, 0.05)
	var arms: Array = []
	var legs: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(64.0 + s)
		var span := 1.0 if s < 0 else 1.25
		var wrist := v(s * 0.72, -0.6, -1.2 * span)
		arm.tube([[v(s * 0.16, 0.7, -0.42), 0.045, 0.045], [v(s * 0.5, 0.56, -0.55), 0.034, 0.034], [v(s * 0.82, 0.36, -0.66), 0.03, 0.03], [v(s * 0.82, -0.1, -0.9 * span), 0.034, 0.034], [wrist, 0.02, 0.02]], dark, 8, 0.07)
		arm.spike(v(s * 0.82, 0.36, -0.66), v(s * 0.05, 0.1, 0.16), 0.022, dark.lightened(0.2), Vector3.ZERO, 5)
		arm.blob(wrist + v(0, -0.05, -0.02), v(0.04, 0.06, 0.03), dark, 0.08, 3, 7)
		for i in 5:
			var x := (i - 2) * 0.035
			var tip := wrist + v(x * 2.0, -0.42 - 0.04 * (i % 2), -0.1)
			arm.tube([[wrist + v(x * 0.6, -0.08, -0.03), 0.012, 0.012], [wrist + v(x * 1.6, -0.24, -0.14), 0.013, 0.013], [tip, 0.009, 0.009]], dark.lightened(0.06), 5, 0.06)
			arm.spike(tip, v(x * 0.4, -0.18, -0.02), 0.011, BONE, v(0, 0, 0.09), 4)
		arms.append(arm)
		var leg = Sculpt.new(66.0 + s)
		leg.tube([[v(s * 0.1, -0.52, 0.36), 0.065, 0.065], [v(s * 0.24, -0.28, 0.16), 0.045, 0.045], [v(s * 0.32, -0.08, -0.04), 0.036, 0.036], [v(s * 0.27, -0.42, 0.28), 0.04, 0.04], [v(s * 0.22, -0.85, 0.58), 0.022, 0.022], [v(s * 0.2, -1.17, 0.22), 0.022, 0.022], [v(s * 0.2, -1.2, -0.05), 0.03, 0.016]], dark, 8, 0.07)
		for i in 3:
			leg.spike(v(s * 0.2 + (i - 1) * 0.025, -1.2, -0.04), v((i - 1) * 0.04, 0, -0.18), 0.012, BONE, Vector3.ZERO, 4)
		legs.append(leg)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 0.8, -0.5), head], ["jaw", "head", v(0, 0.98, -0.66), jaw],
		["arm_l", "body", v(-0.15, 0.7, -0.4), arms[0]], ["arm_r", "body", v(0.15, 0.7, -0.4), arms[1]],
		["leg_l", "body", v(-0.12, -0.5, 0.35), legs[0]], ["leg_r", "body", v(0.12, -0.5, 0.35), legs[1]]]

# ---------------------------------------------------------------- the hound: what hunts for Hell is a roach
# As long as a cow. The shield over its neck has grown a dead man's face, the way the real ones do, and
# horns. The wing cases part when it is about to run you down, and it is not empty in there.

static func _hound() -> Array:
	var shell := Color(0.085, 0.022, 0.012, 0.78)      # lacquer, nearly black
	var shell_red := Color(0.2, 0.045, 0.018, 0.78)
	var body = Sculpt.new(81.0)
	# The belly, plate over plate, and the meat that shows when it opens up.
	for k in 9:
		var u := k / 8.0
		var w := 0.5 * sin(0.5 + u * 2.15)
		var at := v(0, -0.3 - 0.05 * sin(u * PI), -0.45 + u * 1.75)
		body.blob(at, v(w, 0.2 * (1.0 - 0.4 * u), 0.17), shell if k % 2 else shell_red, 0.03, 5, 14)
		for s in [-1.0, 1.0]:
			body.spike(at + v(s * w * 0.95, 0.0, 0.05), v(s * 0.1, 0.0, 0.16), 0.04, shell_red, Vector3.ZERO, 4)
	body.blob(v(0, -0.13, 0.45), v(0.36, 0.12, 0.72), MEAT, 0.06, 6, 12)
	for k in 7:
		for s in [-1.0, 1.0]:
			body.tube([[v(s * 0.02, 0.0, 0.0 + k * 0.17), 0.016, 0.016], [v(s * 0.2, 0.03, 0.03 + k * 0.17), 0.018, 0.018], [v(s * 0.36, -0.1, 0.06 + k * 0.17), 0.01, 0.01]], BONE, 5, 0.06)
	body.blob(v(0, -0.02, 0.35), v(0.1, 0.07, 0.24), EMBER, 0.08, 4, 8)
	# The shield: a wide lacquered hood, and the face on it.
	body.blob(v(0, -0.04, -0.62), v(0.56, 0.2, 0.42), shell, 0.02, 7, 18)
	var ivory := Color(0.6, 0.52, 0.38, 1.0)
	body.blob(v(0, 0.1, -0.67), v(0.3, 0.085, 0.31), ivory, 0.03, 6, 14)
	for s in [-1.0, 1.0]:
		body.blob(v(s * 0.115, 0.172, -0.72), v(0.075, 0.03, 0.085), PUPIL, 0.05, 4, 9)
		body.blob(v(s * 0.115, 0.196, -0.73), v(0.022, 0.014, 0.022), COAL, 0.0, 3, 6)
		body.spike(v(s * 0.02, 0.185, -0.6), v(s * 0.02, 0.0, 0.07), 0.022, PUPIL, Vector3.ZERO, 4)
		# Horns off the corners of it, swept out and forward.
		body.tube([[v(s * 0.36, 0.08, -0.78), 0.08, 0.08], [v(s * 0.62, 0.26, -0.86), 0.068, 0.068], [v(s * 0.72, 0.36, -1.12), 0.045, 0.045], [v(s * 0.6, 0.38, -1.38), 0.0, 0.0]], BONE, 8, 0.08)
	for k in 8:          # its teeth are painted on; the others are not
		body.plate(v((k - 3.5) * 0.045, 0.165 - 0.012 * absf(k - 3.5), -0.455), v(0.034, 0.03, 0.07), PUPIL, 0.05)
	for s in [-1.0, 1.0]:          # the prongs behind
		body.tube([[v(s * 0.1, -0.28, 1.28), 0.04, 0.035], [v(s * 0.2, -0.2, 1.5), 0.03, 0.026], [v(s * 0.34, -0.1, 1.72), 0.0, 0.0]], shell_red, 6, 0.06)
	var head = Sculpt.new(82.0)
	head.blob(v(0, -0.14, -1.02), v(0.25, 0.22, 0.17), shell, 0.03, 6, 13)
	for s in [-1.0, 1.0]:
		_stare(head, v(s * 0.16, -0.06, -1.12), 0.085, COAL, v(s * 0.45, 0.1, -0.88).normalized())
		_stare(head, v(s * 0.055, 0.02, -1.15), 0.03, COAL)
		# Feelers, twice as long as they need to be.
		head.tube([[v(s * 0.08, 0.04, -1.12), 0.022, 0.022], [v(s * 0.3, 0.42, -1.45), 0.015, 0.015], [v(s * 0.7, 0.62, -1.75), 0.011, 0.011], [v(s * 1.15, 0.5, -1.9), 0.008, 0.008], [v(s * 1.5, 0.15, -1.85), 0.0, 0.0]], shell_red, 5, 0.04)
		for k in 2:          # palps
			head.tube([[v(s * (0.12 + k * 0.06), -0.26, -1.06), 0.024, 0.024], [v(s * (0.16 + k * 0.07), -0.4, -1.2), 0.02, 0.02], [v(s * (0.1 + k * 0.05), -0.52, -1.22), 0.022, 0.022], [v(s * (0.09 + k * 0.05), -0.56, -1.21), 0.0, 0.0]], shell_red, 6, 0.06)
	_grin(head, v(0, -0.24, -1.0), 0.15, 0.19, 0.05, 10, 0.055, 0.03, 1)
	var jaw = Sculpt.new(83.0)
	_grin(jaw, v(0, -0.24, -0.99), 0.14, 0.18, 0.05, 9, 0.05, 0.03, 2)
	for s in [-1.0, 1.0]:          # the shears
		jaw.tube([[v(s * 0.17, -0.26, -1.04), 0.06, 0.05], [v(s * 0.24, -0.36, -1.24), 0.05, 0.04], [v(s * 0.13, -0.42, -1.42), 0.03, 0.025], [v(s * 0.0, -0.43, -1.47), 0.0, 0.0]], PUPIL.lightened(0.06), 7, 0.05)
		for k in 3:
			jaw.spike(v(s * (0.21 - k * 0.04), -0.37 - k * 0.02, -1.22 - k * 0.07), v(-s * 0.07, 0.0, -0.02), 0.018, ENAMEL, Vector3.ZERO, 4)
	_drip(jaw, v(0.02, -0.36, -1.16), 0.28)
	_drip(jaw, v(-0.08, -0.36, -1.12), 0.18)
	var parts: Array = [["body", "", Vector3.ZERO, body], ["head", "body", v(0, -0.08, -0.88), head], ["jaw", "head", v(0, -0.22, -0.98), jaw]]
	for s in [-1.0, 1.0]:
		# A wing case, hinged at the shoulder: domed, ribbed, with a rag of wing under it.
		var wing = Sculpt.new(88.0 + s)
		for k in 9:
			var u := k / 8.0
			var w := 0.5 * sin(0.65 + u * 2.1)
			if k < 8:
				var u2 := (k + 1) / 8.0
				var w2 := 0.5 * sin(0.65 + u2 * 2.1)
				var rows: Array = []
				for q in [[u, w], [u2, w2]]:
					var row: Array = []
					for j in 5:
						var a := j / 4.0 * PI * 0.5
						row.append(v(s * (0.008 + sin(a) * q[1]), -0.22 + cos(a) * (0.36 - 0.12 * q[0]), -0.32 + q[0] * 1.72))
					rows.append(row)
				for j in 4:
					var tint := shell if (j + k) % 3 else shell_red
					var under := v(0, -0.6, 0.5)
					wing._tri(rows[0][j], rows[0][j + 1], rows[1][j + 1], tint, tint, tint, under)
					wing._tri(rows[0][j], rows[1][j + 1], rows[1][j], tint, tint, tint, under)
			wing.tube([[v(s * 0.16 * (1.0 - u * 0.4), 0.135 - 0.11 * u, -0.3 + u * 0.9), 0.012, 0.012], [v(s * 0.16 * (1.0 - u * 0.4), 0.12 - 0.11 * u, -0.2 + u * 0.9), 0.012, 0.012]], shell_red, 4, 0.0)
		wing.sheet(v(s * 0.12, -0.02, -0.2), [v(s * 0.1, -0.06, 1.5), v(s * 0.3, -0.08, 1.66), v(s * 0.46, -0.14, 1.3), v(s * 0.46, -0.16, 0.7)], Color(0.32, 0.13, 0.06, 0.75), 0.01)
		parts.append(["wing_l" if s < 0.0 else "wing_r", "body", v(s * 0.05, 0.1, -0.3), wing])
	# Six legs, barbed all down the shin. The back pair does the work.
	var lay := [[-0.55, -0.75, 0.9, -0.15], [-0.15, 0.1, 1.05, -0.05], [0.25, 0.95, 1.0, 0.12]]
	for i in 6:
		var s := -1.0 if i % 2 == 0 else 1.0
		var row: Array = lay[i / 2]
		var leg = Sculpt.new(84.0 + i)
		var hip := v(s * 0.3, -0.34, row[0])
		var knee := v(s * row[2] * 0.82, 0.02 + row[3], row[0] + row[1] * 0.45)
		var ankle := v(s * row[2] * 1.08, -0.82, row[0] + row[1] * 0.95)
		var toe := v(s * row[2] * 1.2, -1.06, row[0] + row[1] * 1.15)
		leg.tube([[hip, 0.1, 0.09], [hip.lerp(knee, 0.4), 0.115, 0.09], [knee, 0.05, 0.05]], shell_red, 9, 0.04)
		leg.tube([[knee, 0.055, 0.055], [knee.lerp(ankle, 0.4), 0.05, 0.05], [ankle, 0.028, 0.028], [toe, 0.016, 0.016]], shell, 7, 0.05)
		for k in 9:
			var p := knee.lerp(ankle, 0.1 + k * 0.1)
			leg.spike(p, v(s * (0.12 if k % 2 else 0.02), -0.08, -0.12 if k % 3 else 0.13), 0.02, BONE, Vector3.ZERO, 4)
		for k in 2:
			leg.spike(toe, v(s * 0.06, -0.02, (k - 0.5) * 0.14), 0.014, BONE, v(0, -0.02, 0), 4)
		parts.append(["leg%d" % i, "body", hip, leg])
	return parts

# ---------------------------------------------------------------- the mourner
# A veiled saint in black, with a china face that has been crying for a long time.

static func _mourner() -> Array:
	var robe := Color(0.045, 0.036, 0.046, 1.0)
	var china := Color(0.72, 0.68, 0.62, 1.0)
	var body = Sculpt.new(91.0)
	body.tube([[v(0, -1.3, 0.05), 0.62, 0.55], [v(0, -0.9, 0.05), 0.46, 0.42], [v(0, -0.3, 0.04), 0.3, 0.26], [v(0, 0.3, 0.0), 0.2, 0.17], [v(0, 0.8, -0.06), 0.25, 0.18], [v(0, 1.14, -0.14), 0.27, 0.17], [v(0, 1.3, -0.24), 0.1, 0.1], [v(0, 1.52, -0.42), 0.075, 0.075]], robe, 14, 0.05)
	for k in 18:         # the skirt's folds, torn at the hem
		var a := k * TAU / 18.0
		var l := 0.18 + 0.4 * _r(k)
		body.tube([[v(cos(a) * 0.19, 0.2, sin(a) * 0.16), 0.02, 0.02], [v(cos(a) * 0.33, -0.5, 0.04 + sin(a) * 0.29), 0.05, 0.035], [v(cos(a) * 0.6, -1.25, 0.05 + sin(a) * 0.53), 0.07, 0.04], [v(cos(a) * 0.68, -1.3 - l, 0.05 + sin(a) * 0.6), 0.0, 0.0]], robe.lightened(0.025 * (k % 3)), 5, 0.1)
	for k in 7:          # seven swords, as the pictures have it
		var a := -0.95 + k * 0.32
		var hilt := v(sin(a) * 0.62, 0.72 + cos(a) * 0.28, -0.62)
		var heart := v(sin(a) * 0.06, 0.72, -0.2)
		var across := (hilt - heart).normalized().cross(Vector3.FORWARD).normalized() * 0.07
		body.tube([[heart, 0.014, 0.006], [hilt, 0.02, 0.008]], METAL, 4, 0.0)
		body.tube([[hilt - across, 0.012, 0.012], [hilt + across, 0.012, 0.012]], BONE, 5, 0.0)
		body.tube([[hilt, 0.013, 0.013], [hilt + (hilt - heart).normalized() * 0.12, 0.017, 0.017]], CHAR, 5, 0.0)
	body.blob(v(0, 0.72, -0.2), v(0.085, 0.1, 0.06), MEAT, 0.1, 4, 9)
	for k in 5:
		_drip(body, v(-0.06 + k * 0.03, 0.66, -0.24), 0.3 + 0.35 * _r(k))
	var head = Sculpt.new(92.0)
	head.tube([[v(0, 1.3, -0.22), 0.1, 0.1], [v(0, 1.45, -0.4), 0.075, 0.075], [v(0, 1.6, -0.56), 0.09, 0.09]], robe, 8, 0.04)
	for k in 9:          # the veil behind, one fall of cloth down the back
		var x := (k - 4) * 0.06
		head.tube([[v(x * 0.7, 1.95 - absf(x) * 0.3, -0.44), 0.05, 0.025], [v(x * 1.3, 1.6, -0.3), 0.07, 0.025], [v(x * 1.7, 1.1, -0.1), 0.075, 0.025], [v(x * 2.0, 0.4 - 0.15 * (k % 3), 0.16), 0.0, 0.0]], robe.lightened(0.02 * (k % 2)), 5, 0.06)
	head.blob(v(0, 1.74, -0.54), v(0.21, 0.26, 0.22), robe, 0.04, 6, 12)
	head.blob(v(0, 1.7, -0.63), v(0.145, 0.2, 0.15), china, 0.02, 7, 13)
	for s in [-1.0, 1.0]:
		for k in 5:          # the veil, falling from the crown past the shoulders
			var x := 0.1 + k * 0.035
			head.tube([[v(s * x * 0.6, 1.98 - k * 0.02, -0.56 + k * 0.05), 0.05, 0.03], [v(s * (x + 0.1), 1.66, -0.56 + k * 0.08), 0.055, 0.03], [v(s * (x + 0.16), 1.2, -0.4 + k * 0.09), 0.05, 0.025], [v(s * (x + 0.14), 0.75 - 0.1 * (k % 2), -0.3 + k * 0.1), 0.0, 0.0]], robe, 5, 0.08)
		head.blob(v(s * 0.058, 1.735, -0.755), v(0.034, 0.028, 0.025), PUPIL, 0.02, 4, 9)
		head.blob(v(s * 0.058, 1.733, -0.773), v(0.009, 0.009, 0.007), Color(1.0, 0.09, 0.02, 0.0), 0.0, 2, 6)
		head.tube([[v(s * 0.02, 1.8, -0.772), 0.006, 0.005], [v(s * 0.07, 1.8, -0.762), 0.009, 0.006], [v(s * 0.105, 1.765, -0.735), 0.004, 0.004]], CHAR, 4, 0.0)
		for k in 3:          # tears, in ink
			head.tube([[v(s * (0.04 + k * 0.016), 1.71, -0.776), 0.007, 0.004], [v(s * (0.045 + k * 0.018), 1.62, -0.775), 0.006, 0.004], [v(s * (0.04 + k * 0.018), 1.5 - 0.03 * (k % 2), -0.735), 0.0, 0.0]], PUPIL if k != 1 else BLOOD, 4, 0.05)
	head.spike(v(0, 1.7, -0.775), v(0, -0.055, -0.03), 0.018, china, Vector3.ZERO, 5)
	head.blob(v(0, 1.565, -0.755), v(0.05, 0.045, 0.03), PUPIL, 0.02, 4, 9)
	head.tube([[v(0.03, 1.9, -0.72), 0.004, 0.003], [v(0.07, 1.84, -0.755), 0.005, 0.003], [v(0.05, 1.79, -0.775), 0.004, 0.003], [v(0.11, 1.7, -0.745), 0.0, 0.0]], PUPIL, 3, 0.0)     # the crack
	for k in 15:          # a halo of nails
		var a := PI * (0.04 + 0.92 * k / 14.0)
		var d := v(cos(a), sin(a), 0.1)
		head.tube([[v(0, 1.76, -0.46) + d * 0.3, 0.012, 0.012], [v(0, 1.76, -0.46) + d * (0.5 + 0.12 * (k % 2)), 0.0, 0.0]], METAL, 4, 0.0)
	var jaw = Sculpt.new(93.0)
	jaw.tube([[v(-0.095, 1.58, -0.67), 0.018, 0.022], [v(-0.06, 1.52, -0.75), 0.024, 0.02], [v(0, 1.505, -0.775), 0.026, 0.02], [v(0.06, 1.52, -0.75), 0.024, 0.02], [v(0.095, 1.58, -0.67), 0.018, 0.022]], china, 7, 0.02)
	_grin(jaw, v(0, 1.57, -0.66), 0.065, 0.1, 0.02, 9, 0.03, 0.02, 2)
	var arms: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(94.0 + s)
		var long := 1.0 if s < 0 else 1.15
		var wrist := v(s * 0.34, -0.5 * long, -0.46)
		arm.tube([[v(s * 0.26, 1.16, -0.12), 0.08, 0.075], [v(s * 0.4, 0.5, -0.14), 0.075, 0.07], [v(s * 0.38, 0.05, -0.28), 0.12, 0.1], [v(s * 0.36, -0.22, -0.36), 0.15, 0.12]], robe, 9, 0.06)
		_shreds(arm, v(s * 0.37, -0.16, -0.36), 6, 0.6, 0.26, robe, 94.0 + s)
		arm.tube([[v(s * 0.37, -0.1, -0.34), 0.035, 0.035], [wrist, 0.024, 0.024]], china, 7, 0.04)
		arm.blob(wrist + v(0, -0.07, -0.01), v(0.042, 0.075, 0.026), china, 0.04, 4, 8)
		for i in 5:
			var x := (i - 2) * 0.021
			arm.tube([[wrist + v(x, -0.13, -0.01), 0.011, 0.011], [wrist + v(x * 2.0, -0.36, -0.06), 0.012, 0.012], [wrist + v(x * 2.4, -0.62, -0.02), 0.009, 0.009], [wrist + v(x * 2.4, -0.82 - 0.04 * (i % 2), 0.03), 0.0, 0.0]], china if i != 2 else BONE, 5, 0.04)
		arms.append(arm)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 1.5, -0.3), head], ["jaw", "head", v(0, 1.42, -0.6), jaw],
		["arm_l", "body", v(-0.26, 1.2, -0.1), arms[0]], ["arm_r", "body", v(0.26, 1.2, -0.1), arms[1]]]

# ---------------------------------------------------------------- the cultist
# The hooded figure of the visions (sky/hell_tricks._hooded), given a body: the same robe, the same hood
# and the same dark where a face should be, with a living eye in it (critters.spawn mounts it on the
# head). The visions stay untouchable; this is the one that walks. Taller than you, and slow, and it does
# not stop. Under the sleeves are hands that are too long, and it raises them before it uses them.
# Origin: the middle of its body (critters' sphere); its feet are at -1.1.
static func _cultist() -> Array:
	var cloth := Color(0.082, 0.067, 0.125, 1.0)
	var fold := Color(0.16, 0.145, 0.21, 1.0)
	var skin := Color(0.5, 0.48, 0.52, 0.7)
	var body = Sculpt.new(131.0)
	var f := -1.1
	body.tube([[v(0, f, 0), 0.58, 0.48], [v(0, f + 0.6, 0), 0.38, 0.31], [v(0, f + 1.35, 0), 0.33, 0.24], [v(0, f + 1.75, 0), 0.36, 0.24], [v(0, f + 1.95, 0), 0.11, 0.11]], cloth, 12, 0.1)
	for k in 14:          # the hem, dragged and torn
		var a := k * TAU / 14.0
		var l := 0.1 + 0.25 * _r(k + 40)
		body.tube([[v(cos(a) * 0.3, f + 0.8, sin(a) * 0.24), 0.02, 0.02], [v(cos(a) * 0.5, f + 0.15, sin(a) * 0.42), 0.06, 0.03], [v(cos(a) * 0.6, f - l * 0.2, sin(a) * 0.5), 0.0, 0.0]], fold if k % 2 else cloth, 4, 0.08)
	# A cord at the waist, and something hung from it that clicks when it walks.
	var waist: Array = []
	for k in 13:
		var a := k * TAU / 12.0
		waist.append([v(cos(a) * 0.36, f + 1.05 + sin(a * 2.0) * 0.02, sin(a) * 0.28), 0.025, 0.025])
	body.tube(waist, BONE, 4, 0.0)
	for k in 3:
		var x := -0.1 + k * 0.1
		body.tube([[v(x, f + 1.05, -0.28), 0.01, 0.01], [v(x * 1.2, f + 0.7 - 0.08 * k, -0.33), 0.008, 0.008]], BONE, 3, 0.0)
		body.blob(v(x * 1.2, f + 0.66 - 0.08 * k, -0.34), v(0.035, 0.045, 0.035), BONE, 0.1, 3, 6)
	var head = Sculpt.new(132.0)
	preload("res://sky/hell_build.gd").vestments(body, head, Transform3D(Basis.IDENTITY, Vector3.UP * f), cloth, BONE)
	var arms: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(133.0 + s)
		arm.tube([[v(s * 0.3, f + 1.7, 0), 0.12, 0.12], [v(s * 0.42, f + 1.2, -0.05), 0.11, 0.1], [v(s * 0.36, f + 0.85, -0.18), 0.16, 0.14]], cloth, 7, 0.1)
		_shreds(arm, v(s * 0.36, f + 0.88, -0.18), 5, 0.4, 0.2, fold, 133.0 + s)
		var wrist := v(s * 0.36, f + 0.82, -0.2)
		arm.tube([[wrist, 0.03, 0.03], [wrist + v(0, -0.18, -0.03), 0.026, 0.024]], skin, 6, 0.03)
		for i in 4:
			var x := (i - 1.5) * 0.022
			arm.tube([[wrist + v(x, -0.2, -0.03), 0.01, 0.01], [wrist + v(x * 1.6, -0.42, -0.06), 0.009, 0.009], [wrist + v(x * 1.8, -0.62 - 0.04 * (i % 2), -0.02), 0.0, 0.0]], skin, 4, 0.02)
		arms.append(arm)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, f + 1.95, 0), head],
		["arm_l", "body", v(-0.3, f + 1.72, 0), arms[0]], ["arm_r", "body", v(0.3, f + 1.72, 0), arms[1]]]

static func _r(i: int) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)

# ---------------------------------------------------------------- the blood priest
# A bishop of the other church: a goat's skull under the mitre, the cross the wrong way up.

# The goat's head: long bone, the sockets deep, coals at the bottom of them, horns back and round.
# Built at the priest's size round `at` (the middle of the skull) and used again, ten times over, on the Archfiend.
static func _goat(sc, at: Vector3, k: float, horn_colour: Color) -> void:
	sc.blob(at, v(0.17, 0.16, 0.18) * k, BONE, 0.04, 6, 12)
	sc.tube([[at + v(0, 0, -0.06) * k, 0.14 * k, 0.12 * k], [at + v(0, -0.12, -0.24) * k, 0.09 * k, 0.085 * k], [at + v(0, -0.24, -0.39) * k, 0.065 * k, 0.06 * k], [at + v(0, -0.29, -0.45) * k, 0.045 * k, 0.035 * k]], BONE, 10, 0.04)
	for s in [-1.0, 1.0]:
		sc.blob(at + v(s * 0.105, 0, -0.15) * k, v(0.055, 0.05, 0.05) * k, PUPIL, 0.04, 4, 9)
		sc.blob(at + v(s * 0.11, 0, -0.18) * k, v(0.024, 0.024, 0.024) * k, COAL, 0.0, 3, 7)
		sc.tube([[at + v(s * 0.16, 0.05, -0.1) * k, 0.02 * k, 0.02 * k], [at + v(s * 0.1, 0.065, -0.19) * k, 0.03 * k, 0.022 * k], [at + v(s * 0.02, 0.01, -0.2) * k, 0.014 * k, 0.014 * k]], BONE, 6, 0.05)
		sc.blob(at + v(s * 0.025, -0.24, -0.445) * k, v(0.014, 0.03, 0.02) * k, PUPIL, 0.0, 3, 6)
		for i in 6:
			sc.spike(at + v(s * (0.07 - i * 0.006), -0.22 - i * 0.012, -0.2 - i * 0.04) * k, v(0, -0.05, 0) * k, 0.014 * k, ENAMEL, Vector3.ZERO, 4)
		var horn: Array = []
		for i in 11:
			var t := i / 10.0
			horn.append([at + v(s * (0.11 + 0.42 * sin(t * 2.6)), 0.12 + 0.34 * sin(t * 3.4) - 0.1 * t, 0.06 + 0.36 * sin(t * 2.2) - 0.42 * t * t) * k, (0.062 * (1.0 - t) + 0.003) * k * (1.0 + 0.1 * (i % 2)), (0.062 * (1.0 - t) + 0.003) * k * (1.0 + 0.1 * (i % 2))])
		sc.tube(horn, horn_colour, 8, 0.06)

static func _priest() -> Array:
	var cloth := Color(0.2, 0.012, 0.018, 1.0)
	var black := Color(0.035, 0.026, 0.03, 1.0)
	var gold := Color(0.42, 0.28, 0.08, 0.75)
	var body = Sculpt.new(101.0)
	body.tube([[v(0, -1.05, 0.04), 0.56, 0.48], [v(0, -0.6, 0.02), 0.42, 0.35], [v(0, 0.0, 0.0), 0.31, 0.25], [v(0, 0.5, -0.04), 0.34, 0.24], [v(0, 0.82, -0.08), 0.33, 0.22], [v(0, 1.0, -0.1), 0.14, 0.13], [v(0, 1.2, -0.12), 0.1, 0.1]], cloth, 14, 0.04)
	for k in 16:
		var a := k * TAU / 16.0
		body.tube([[v(cos(a) * 0.28, 0.0, sin(a) * 0.23), 0.02, 0.02], [v(cos(a) * 0.42, -0.6, 0.02 + sin(a) * 0.35), 0.05, 0.035], [v(cos(a) * 0.56, -1.2, 0.04 + sin(a) * 0.48), 0.06, 0.035]], cloth if k % 2 else black, 5, 0.06)
	for s in [-1.0, 1.0]:
		# The stole: black, gold at the edge, and the sign on each end.
		for k in 5:
			body.plate(v(s * 0.15, 0.66 - k * 0.3, -0.25 - 0.03 * k), v(0.15, 0.31, 0.03), black, 0.03, v(0.1, 0, 0))
			for e in [-1.0, 1.0]:
				body.plate(v(s * 0.15 + e * 0.075, 0.66 - k * 0.3, -0.265 - 0.03 * k), v(0.014, 0.31, 0.02), gold, 0.0, v(0.1, 0, 0))
		body.plate(v(s * 0.15, -0.5, -0.4), v(0.025, 0.2, 0.015), gold, 0.0, v(0.1, 0, 0))
		body.plate(v(s * 0.15, -0.55, -0.405), v(0.1, 0.025, 0.015), gold, 0.0, v(0.1, 0, 0))
		# Shoulders: a cope stiff with old blood, and candles burning on it.
		body.tube([[v(s * 0.1, 0.98, -0.08), 0.1, 0.1], [v(s * 0.38, 0.93, -0.06), 0.18, 0.17], [v(s * 0.6, 0.76, -0.05), 0.17, 0.19], [v(s * 0.68, 0.5, -0.05), 0.1, 0.14]], black, 9, 0.06)
		for k in 3:
			var p := v(s * (0.3 + k * 0.12), 1.09 - k * 0.06, -0.06 + 0.06 * (k % 2))
			var h := 0.1 + 0.05 * (k % 2)
			body.tube([[p, 0.028, 0.028], [p + v(0, h, 0), 0.024, 0.024]], Color(0.6, 0.52, 0.36, 1), 6, 0.1)
			body.spike(p + v(0, h, 0), v(0, 0.11, 0), 0.02, COAL, Vector3.ZERO, 5)
	body.plate(v(0, 0.46, -0.33), v(0.055, 0.5, 0.04), gold, 0.02)      # the cross on the breast
	body.plate(v(0, 0.34, -0.335), v(0.28, 0.055, 0.04), gold, 0.02)
	_drip(body, v(0, 0.22, -0.35), 0.34)
	_drip(body, v(0.11, 0.32, -0.35), 0.2)
	var head = Sculpt.new(102.0)
	_goat(head, v(0, 1.4, -0.16), 1.15, CHAR.lightened(0.06))
	for s in [-1.0, 1.0]:          # the mitre, split down the front
		head.sheet(v(s * 0.02, 1.54, -0.27), [v(s * 0.18, 1.54, -0.14), v(s * 0.21, 1.82, -0.1), v(s * 0.1, 2.1, -0.1), v(s * 0.03, 2.25, -0.14)], cloth, 0.03)
		head.sheet(v(s * 0.01, 1.54, 0.06), [v(s * 0.18, 1.54, -0.1), v(s * 0.21, 1.82, -0.06), v(s * 0.1, 2.1, -0.06), v(0, 2.23, -0.04)], cloth, 0.03)
		head.tube([[v(s * 0.02, 1.54, -0.29), 0.012, 0.012], [v(s * 0.035, 1.88, -0.23), 0.012, 0.012], [v(s * 0.03, 2.25, -0.15), 0.008, 0.008]], gold, 5, 0.0)
		head.tube([[v(s * 0.02, 1.56, -0.3), 0.018, 0.018], [v(s * 0.2, 1.56, -0.14), 0.018, 0.018], [v(0, 1.56, 0.08), 0.018, 0.018]], gold, 5, 0.0)
	var jaw = Sculpt.new(103.0)
	for s in [-1.0, 1.0]:
		jaw.tube([[v(s * 0.12, 1.26, -0.2), 0.024, 0.032], [v(s * 0.07, 1.1, -0.38), 0.024, 0.028], [v(s * 0.02, 0.99, -0.58), 0.022, 0.022]], BONE, 6, 0.05)
		for k in 5:
			jaw.spike(v(s * (0.066 - k * 0.008), 1.1 - k * 0.02, -0.38 - k * 0.038), v(0, 0.05, 0), 0.013, ENAMEL, Vector3.ZERO, 4)
	for k in 5:        # the beard, matted
		jaw.tube([[v((k - 2) * 0.016, 0.99, -0.54), 0.02, 0.016], [v((k - 2) * 0.026, 0.85, -0.54), 0.016, 0.012], [v((k - 2) * 0.02, 0.71 - 0.05 * (k % 2), -0.5), 0.0, 0.0]], CHAR if k % 2 else MEAT_DARK, 5, 0.1)
	var arms: Array = []
	for s in [-1.0, 1.0]:
		var arm = Sculpt.new(104.5 + s * 0.5)
		arm.tube([[v(s * 0.52, 0.84, -0.05), 0.12, 0.12], [v(s * 0.69, 0.44, -0.16), 0.12, 0.11], [v(s * 0.58, 0.28, -0.43), 0.17, 0.15]], cloth, 10, 0.05)
		_shreds(arm, v(s * 0.58, 0.18, -0.41), 5, 0.45, 0.26, black, 104.0 + s)
		arm.tube([[v(s * 0.59, 0.3, -0.39), 0.04, 0.04], [v(s * 0.55, 0.28, -0.6), 0.03, 0.03]], MEAT, 7, 0.06)
		arm.blob(v(s * 0.55, 0.28, -0.64), v(0.06, 0.05, 0.06), MEAT, 0.08, 3, 8)
		arms.append(arm)
	for f in 5:        # a blessing: two fingers up
		var u := (f - 2) * 0.028
		var up := f == 2 or f == 3
		arms[0].tube([[v(-0.55 + u, 0.3, -0.69), 0.015, 0.015], [v(-0.55 + u * 1.5, 0.4 if up else 0.28, -0.76), 0.014, 0.014], [v(-0.55 + u * 1.6, 0.54 if up else 0.2, -0.76 if up else -0.72), 0.005, 0.005]], BONE, 5, 0.04)
	# The crozier: a spine, and the cross head down at the top of it, burning.
	for k in 15:
		arms[1].blob(v(0.55 + 0.012 * (k % 2), -0.92 + k * 0.155, -0.64), v(0.036, 0.07, 0.036), BONE, 0.1, 3, 7)
	arms[1].plate(v(0.55, 1.72, -0.64), v(0.06, 0.66, 0.05), METAL, 0.03)
	arms[1].plate(v(0.55, 1.56, -0.64), v(0.38, 0.06, 0.05), METAL, 0.03)
	for p in [v(0.38, 1.6, -0.64), v(0.72, 1.6, -0.64), v(0.55, 2.04, -0.64)]:
		arms[1].spike(p, v(0, 0.2, 0.03), 0.045, COAL, v(0.02, 0.04, 0), 6)
	return [["body", "", Vector3.ZERO, body], ["head", "body", v(0, 1.05, -0.1), head], ["jaw", "head", v(0, 1.2, -0.06), jaw],
		["arm_l", "body", v(-0.55, 0.9, -0.05), arms[0]], ["arm_r", "body", v(0.55, 0.9, -0.05), arms[1]]]

# ---------------------------------------------------------------- building and moving

static func _spec(look: String) -> Array:
	match look:
		"hell_imp": return _imp()
		"hell_crawler": return _crawler()
		"flayed": return _flayed()
		"abomination": return _abomination()
		"spitter": return _spitter()
		"stalker": return _stalker()
		"hound": return _hound()
		"mourner": return _mourner()
		"priest": return _priest()
		"cultist": return _cultist()
	return Bugs.spec(look)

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
	var made := coat(int(parts.body.get_meta("coat", -1)) if parts.has("body") else -1, flashed)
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
	if Bugs.LOOKS.has(look):
		Bugs.animate(look, parts, gait, speed, wind, strike, t)
		return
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
			# Four and four, as they do; and before it jumps it stands up and shows you what is underneath.
			for i in 8:
				var s := -1.0 if i % 2 == 0 else 1.0
				var phase := gait * 1.4 + PI * float((i / 2 + i) % 2) + (i / 2) * 0.35
				var front := maxf(0.0, 1.0 - (i / 2) * 0.5)
				var idle := maxf(0.0, sin(t * 1.7 + i * 2.1) - 0.9) * 2.0 * (1.0 - speed)
				_swing(parts["leg%d" % i], 0.0, s * (cos(phase) * 0.42 * speed + front * (wind * 0.35 - strike * 0.3)), s * (maxf(0.0, sin(phase)) * 0.3 * speed + front * (wind * 0.75 + strike * 0.2) + idle * 0.2))
			body.rotation = Vector3(wind * 0.6 - strike * 0.2, sin(gait * 0.7) * 0.06 * speed, sin(gait * 1.4) * 0.03 * speed)
			body.position.y = wind * 0.2 + sin(gait * 2.8) * 0.02 * speed + breath * 0.5
			_swing(parts.head, 0.05 + twitch * 0.05, twitch * 0.12, 0)
			_swing(parts.jaw, 0.05 + wind * 0.75 - strike * 0.35 + absf(sin(t * 5.0)) * 0.06)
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
			# It wallows: the legs row, the bag follows. Full, it tips its face up; then it lets go.
			var s := sin(gait)
			_swing(parts.leg_l, 0, s * 0.22 * speed, -maxf(0.0, cos(gait)) * 0.16 * speed)
			_swing(parts.leg_r, 0, s * 0.22 * speed, maxf(0.0, -cos(gait)) * 0.16 * speed)
			_swing(parts.neck, breath + wind * 0.35 - strike * 0.4, sin(t * 0.9) * 0.1, 0)
			(parts.sac as Node3D).scale = Vector3.ONE * (1.0 + wind * 0.8 + breath * 4.0 - strike * 0.3)
			body.rotation = Vector3(wind * 0.12 - strike * 0.14, 0, s * 0.04 * speed)
			body.position.y = breath * 1.5 - wind * 0.08
			_swing(parts.head, wind * 0.3 - strike * 0.3, sin(t * 1.4) * 0.12, sin(t * 0.8) * 0.15)
			_swing(parts.jaw, 0.1 + wind * 0.5 + strike * 0.6)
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
			# Three and three, far too quick. The wing cases lift off what it is when it means to run you down.
			for i in 6:
				var s := -1.0 if i % 2 == 0 else 1.0
				var phase := gait * 1.9 + PI * float((i / 2 + i) % 2)
				_swing(parts["leg%d" % i], 0.0, s * (cos(phase) * 0.4 * speed - wind * 0.15), s * (maxf(0.0, sin(phase)) * 0.26 * speed + (strike * 0.5 if i < 2 else 0.0)))
			var open := clampf(wind + strike * 0.7 + twitch * 0.12, 0.0, 1.0)
			var buzz := sin(t * 70.0) * 0.05 * open
			_swing(parts.wing_l, -open * 0.45 + buzz, -open * 0.7, open * 0.25)
			_swing(parts.wing_r, -open * 0.45 - buzz, open * 0.7, -open * 0.25)
			body.rotation = Vector3(wind * 0.16 - strike * 0.16, sin(gait * 0.95) * 0.05 * speed, sin(gait * 1.9) * 0.03 * speed)
			body.position.y = breath + wind * 0.06
			_swing(parts.head, 0.05 + sin(t * 1.9) * 0.04 + twitch * 0.1, sin(t * 1.6) * 0.1 + twitch * 0.15, 0)
			_swing(parts.jaw, 0.06 + wind * 0.5 + strike * 0.5 + absf(sin(t * 6.0)) * 0.08)
		"mourner":
			_swing(parts.arm_l, 0.05 - wind * 1.4 + strike * 1.0 + sin(t * 0.9) * 0.04, 0, 0.08 + wind * 0.9)
			_swing(parts.arm_r, 0.05 - wind * 1.6 + strike * 1.1 + sin(t * 0.9 + 1.0) * 0.04, 0, -0.08 - wind * 0.9)
			body.rotation = Vector3(-0.15 - wind * 0.1 + strike * 0.3, sin(t * 0.35) * 0.05, sin(gait * 0.5) * 0.04 * speed)
			body.position.y = breath * 2.0 - sin(gait) * 0.03 * speed
			_swing(parts.head, 0.3 + twitch * 0.1, sin(t * 0.4) * 0.35, 0.1 * sin(t * 0.3))
			_swing(parts.jaw, 0.06 + wind * 0.9 + strike * 0.5 + breath * 4.0)
		"cultist":
			# It does not hurry. Its arms come up out of the sleeves, and then they come down.
			var s := sin(gait * 0.6)
			_swing(parts.arm_l, -wind * 2.4 + strike * 2.9 + s * 0.08 * speed, 0, 0.06 + wind * 0.35)
			_swing(parts.arm_r, -wind * 2.4 + strike * 2.9 - s * 0.08 * speed, 0, -0.06 - wind * 0.35)
			body.rotation = Vector3(-wind * 0.12 + strike * 0.22, 0, s * 0.03 * speed)
			body.position.y = breath * 1.2 - absf(s) * 0.03 * speed
			_swing(parts.head, 0.08 - wind * 0.2 + twitch * 0.04, sin(t * 0.3) * 0.08, sin(t * 0.21) * 0.05)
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
	if Bugs.LOOKS.has(look):
		Bugs.collapse(look, parts, done)
		return
	var body: Node3D = parts.body
	var fall := minf(1.0, done * 1.8)
	body.rotation = Vector3(-fall * 0.5, 0, fall * 0.9)
	body.position.y = -fall * 0.45
	for key in parts:
		if key == "body":
			continue
		var node: Node3D = parts[key]
		node.rotation = Vector3(node.rotation.x + (0.8 - node.rotation.x) * fall * 0.3, node.rotation.y, node.rotation.z)
