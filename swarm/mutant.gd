extends RefCounted
# The family: who each of HOGPOCALYPSE's swamp folk is, and what is wrong with them. A face is built
# once and shared; bodies are the dead's, bleached, stained and caked in the bayou's mud.

const Flesh := preload("res://swarm/flesh.gd")

const ART := "res://zombie_art/zombie_%s.scn"
const BONE := "mixamorig_"

# Faces. skin, hair colour; grin (how far the corners climb), wide; lump (skull), swell (jaw);
# eyes [left, right] radius; blind (which eye is milky: -1, 0, 1); hair strands and length; extras.
const FACES := {
	"grinner": {"skin": "b39a86", "hair": "2a2018", "grin": 0.62, "wide": 0.92, "lump": 0.3, "swell": 0.45, "eyes": [0.026, 0.024], "blind": -1, "sunk": 0.036, "strands": 70, "long": 0.12, "teeth": 13},
	"cletus": {"skin": "a98f74", "hair": "3b2a17", "grin": 0.18, "wide": 0.6, "lump": 1.0, "swell": 0.2, "eyes": [0.034, 0.019], "blind": 1, "sunk": 0.026, "strands": 130, "long": 0.24, "teeth": 8, "tilt": 0.34},
	"brood": {"skin": "97917c", "hair": "23201a", "grin": -0.12, "wide": 0.72, "lump": 0.65, "swell": 1.0, "eyes": [0.019, 0.022], "blind": -1, "sunk": 0.03, "strands": 26, "long": 0.07, "teeth": 9, "boils": 16},
	"crawler": {"skin": "8d8a78", "hair": "17130e", "grin": 0.34, "wide": 0.8, "lump": 0.4, "swell": 0.15, "eyes": [0.033, 0.033], "blind": 0, "sunk": 0.04, "strands": 190, "long": 0.34, "teeth": 14},
	"hogfather": {"skin": "a9776a", "hair": "1c140f", "grin": 0.2, "wide": 0.82, "lump": 0.5, "swell": 0.75, "eyes": [0.018, 0.02], "blind": 1, "sunk": 0.032, "strands": 40, "long": 0.1, "teeth": 10, "snout": true, "boils": 6},
	"ma": {"skin": "b59f92", "hair": "55504a", "grin": 0.45, "wide": 0.7, "lump": 0.35, "swell": 0.3, "eyes": [0.024, 0.03], "blind": 0, "sunk": 0.028, "strands": 210, "long": 0.3, "teeth": 7},
	"uncle": {"skin": "b08a72", "hair": "4a3118", "grin": 0.05, "wide": 0.66, "lump": 0.6, "swell": 0.6, "eyes": [0.02, 0.027], "blind": -1, "sunk": 0.03, "strands": 20, "long": 0.09, "teeth": 9, "hat": "cap"},
	"gramps": {"skin": "a7a093", "hair": "a39c8d", "grin": 0.3, "wide": 0.56, "lump": 0.55, "swell": 0.1, "eyes": [0.022, 0.022], "blind": 0, "sunk": 0.042, "strands": 90, "long": 0.2, "teeth": 4, "beard": 90},
	"junior": {"skin": "bb9c84", "hair": "8a6a2c", "grin": 0.55, "wide": 0.74, "lump": 0.8, "swell": 0.25, "eyes": [0.031, 0.023], "blind": -1, "sunk": 0.022, "strands": 60, "long": 0.08, "teeth": 11, "hat": "straw"},
	"sis": {"skin": "aa9a8c", "hair": "5a2a14", "grin": 0.72, "wide": 0.86, "lump": 0.25, "swell": 0.2, "eyes": [0.029, 0.03], "blind": 1, "sunk": 0.034, "strands": 170, "long": 0.32, "teeth": 15},
}

# Bodies and how they carry themselves. Turns are radians about the body's own axes (x leans forward).
const CAST := {
	"grinner": {"body": "overalls", "face": "grinner", "size": 1.06, "tint": "7d776a", "drain": 0.72, "walk": "walk",
		"pose": {"turn": {"Spine": Vector3(0.14, 0, 0), "Neck": Vector3(-0.1, 0, 0.2)}, "size": {"LeftHand": 1.15, "RightHand": 1.15}, "twitch": 1.0, "lean": 0.12}},
	"cletus": {"body": "ragged", "face": "cletus", "size": 1.04, "tint": "8a7a62", "drain": 0.55, "walk": "lurch",
		"pose": {"turn": {"Spine1": Vector3(0.34, 0, 0.14), "Neck": Vector3(-0.25, 0, -0.3), "LeftShoulder": Vector3(0, 0, 0.34), "RightShoulder": Vector3(0, 0, 0.3)},
			"stretch": {"LeftForeArm": 1.3, "LeftHand": 1.3, "RightForeArm": 1.16, "RightHand": 1.16}, "size": {"LeftHand": 1.3}, "erratic": 1.0, "twitch": 0.6, "limp": 0.16}},
	"brood": {"body": "bloater", "face": "brood", "size": 1.28, "tint": "7a7d68", "drain": 0.5, "walk": "walk",
		"pose": {"turn": {"Spine": Vector3(-0.06, 0, 0), "Neck": Vector3(0.2, 0, -0.08)}, "size": {"Neck": 1.3, "RightHand": 1.4, "LeftForeArm": 1.12}, "spasm": 1.0, "limp": 0.1}},
	"crawler": {"body": "green_sweater", "face": "crawler", "size": 1.02, "tint": "57584a", "drain": 0.6, "walk": "walk", "mud": 1.0,
		"pose": {"turn": {"Spine": Vector3(0.5, 0, 0), "Spine1": Vector3(0.42, 0, 0), "Neck": Vector3(-0.72, 0, 0.1), "LeftArm": Vector3(-0.55, 0, 0), "RightArm": Vector3(-0.55, 0, 0)},
			"stretch": {"LeftForeArm": 1.38, "LeftHand": 1.45, "RightForeArm": 1.38, "RightHand": 1.45}, "size": {"LeftHand": 1.35, "RightHand": 1.35}, "rear_up": 1.0, "twitch": 0.8, "lean": 0.25}},
	"hogfather": {"body": "butcher", "face": "hogfather", "size": 1.16, "tint": "8e7a68", "drain": 0.45, "walk": "walk",
		"pose": {"turn": {"Spine1": Vector3(0.16, 0, 0), "Neck": Vector3(0.06, 0, 0)}, "size": {"Neck": 1.2, "LeftHand": 1.2, "RightHand": 1.2}, "scan": 1.0, "lean": 0.08}},
	"ma": {"body": "bathrobe", "face": "ma", "size": 1.0, "tint": "8b8272", "drain": 0.6, "walk": "lurch_b",
		"pose": {"turn": {"Spine1": Vector3(0.3, 0, -0.08), "Neck": Vector3(-0.2, 0, 0.24)}, "stretch": {"RightForeArm": 1.15, "RightHand": 1.15}, "twitch": 0.7}},
	"uncle": {"body": "red_hoodie", "face": "uncle", "size": 1.05, "tint": "6e5c48", "drain": 0.65, "walk": "walk",
		"pose": {"turn": {"Spine": Vector3(0.2, 0, 0), "LeftShoulder": Vector3(0, 0, -0.2), "RightShoulder": Vector3(0, 0, -0.28)}, "size": {"Neck": 1.15, "RightHand": 1.25}, "breathe": 1.8}},
	"gramps": {"body": "rotten_suit", "face": "gramps", "size": 1.0, "tint": "77746a", "drain": 0.75, "walk": "lurch",
		"pose": {"turn": {"Spine": Vector3(0.3, 0, 0), "Spine1": Vector3(0.28, 0, 0.1), "Neck": Vector3(-0.42, 0, -0.14)}, "twitch": 1.0, "limp": 0.2}},
	"junior": {"body": "yellow_hoodie", "face": "junior", "size": 1.02, "tint": "6d6a48", "drain": 0.7, "walk": "walk",
		"pose": {"turn": {"Spine1": Vector3(0.18, 0, -0.16), "Neck": Vector3(0, 0, 0.34)}, "stretch": {"LeftForeArm": 1.2, "LeftHand": 1.2}, "erratic": 0.7, "twitch": 0.8}},
	"sis": {"body": "red_dress", "face": "sis", "size": 1.02, "tint": "73655a", "drain": 0.6, "walk": "walk",
		"pose": {"turn": {"Spine1": Vector3(0.22, 0.1, 0), "Neck": Vector3(-0.14, -0.2, -0.3)}, "stretch": {"LeftForeArm": 1.18, "LeftHand": 1.18, "RightForeArm": 1.18, "RightHand": 1.18}, "twitch": 1.0, "lean": 0.14}},
}

const WALKERS := ["grinner", "cletus", "brood", "ma", "uncle", "gramps", "junior", "sis"]

## Which of the family one of the roster is. `look` is any number, the same on every machine.
static func who(kind_id: String, look: int) -> String:
	match kind_id:
		"hog_squealer": return "crawler"
		"hog_butcher": return "brood" if look % 4 == 3 else "hogfather"
		"hog_boss_rider": return "hogfather"
		"hog_raider": return ["grinner", "cletus", "uncle", "junior"][look % 4]
		"hog_lantern": return ["grinner", "sis", "gramps"][look % 3]
	return WALKERS[look % WALKERS.size()]

# ---------------------------------------------------------------- the body

static var _shader: Shader
static var _skins := {}

const BODY := """
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D painted : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.6);
uniform float drain = 0.6;
uniform float caked = 0.55;
varying vec3 spot;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { spot = VERTEX; }

void fragment() {
	vec3 c = texture(painted, UV).rgb;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(grey), drain) * tint * 1.45;
	float blot = noise(spot * 7.0);
	c = mix(c, vec3(0.07, 0.03, 0.03), smoothstep(0.72, 0.86, blot));             // old stains
	c *= 0.72 + 0.5 * noise(spot * 31.0);                                          // grime
	float mud = smoothstep(caked, caked - 0.34, spot.y + (noise(spot * 9.0) - 0.5) * 0.42);
	c = mix(c, vec3(0.15, 0.105, 0.055) * (0.55 + 0.9 * noise(spot * 22.0)), mud * 0.85);
	ALBEDO = c;
	ROUGHNESS = mix(0.78, 0.34, smoothstep(0.5, 0.8, noise(spot * 5.0 + 9.0)));    // sweat and swamp
}
"""

static func _skin(paint: BaseMaterial3D, cast: Dictionary) -> ShaderMaterial:
	var key := "%d/%s/%s" % [paint.get_instance_id(), cast.tint, str(cast.get("mud", 0.0))]
	if not _skins.has(key):
		if _shader == null:
			_shader = Shader.new()
			_shader.code = BODY
		var made := ShaderMaterial.new()
		made.shader = _shader
		made.set_shader_parameter("painted", paint.albedo_texture)
		made.set_shader_parameter("tint", Color(cast.tint))
		made.set_shader_parameter("drain", float(cast.drain))
		made.set_shader_parameter("caked", 1.15 if cast.get("mud", 0.0) > 0.0 else 0.4)
		_skins[key] = made
	return _skins[key]

## Turns an imported body into one of the family: its skin, its head, and the bones that are wrong.
static func dress(model: Node3D, who_name: String) -> void:
	var cast: Dictionary = CAST[who_name]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.get_active_material(i) as BaseMaterial3D
			if paint != null and paint.albedo_texture != null:
				mesh.set_surface_override_material(i, _skin(paint, cast))
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	var skeleton: Skeleton3D = found[0]
	var head := skeleton.find_bone(BONE + "Head")
	var neck := skeleton.find_bone(BONE + "Neck")
	if head < 0 or neck < 0:
		return
	var pose: Dictionary = cast.pose
	for bone: String in pose.get("size", {}):
		var at := skeleton.find_bone(BONE + bone)
		if at >= 0:
			skeleton.set_bone_pose_scale(at, Vector3.ONE * float(pose.size[bone]))
	# The body's own face goes; a worse one rides the neck.
	var grown := float(pose.get("size", {}).get("Neck", 1.0))
	skeleton.set_bone_pose_scale(head, Vector3.ONE * 0.02)
	var hold := BoneAttachment3D.new()
	hold.name = "Face"
	hold.bone_name = BONE + "Neck"
	skeleton.add_child(hold)
	var rest := skeleton.get_bone_global_rest(neck)
	var centre := skeleton.get_bone_global_rest(head).origin + Vector3(0, 0.105, 0.025)
	var size := float(cast.size)
	var seat := Node3D.new()
	var want := Transform3D(Basis.from_scale(Vector3.ONE * size), rest.origin + (centre - rest.origin) * lerpf(1.0, grown, 0.6))
	seat.transform = Transform3D(rest.basis.orthonormalized(), rest.origin).affine_inverse() * want
	seat.scale = seat.scale / grown
	seat.position /= grown
	hold.add_child(seat)
	var face: Array = _face(cast.face)
	var skull := MeshInstance3D.new()
	skull.name = "Skull"
	skull.mesh = face[0]
	skull.rotation.z = float(FACES[cast.face].get("tilt", 0.0))
	seat.add_child(skull)
	var jaw := MeshInstance3D.new()
	jaw.name = "Jaw"
	jaw.mesh = face[1]
	jaw.position = Vector3(0, -0.03, 0.0)
	skull.add_child(jaw)
	for part in [skull, jaw]:
		part.visibility_range_end = 120.0
	model.set_meta("jaw", jaw)
	model.set_meta("hips", skeleton.get_bone_global_rest(maxi(0, skeleton.find_bone(BONE + "Hips"))).origin.y)

# ---------------------------------------------------------------- the face

static var _faces := {}

## [the skull, the lower jaw] for one of the faces, built once.
static func _face(name: String) -> Array:
	if not _faces.has(name):
		_faces[name] = _build(name)
	return _faces[name]

static func _bump(d: Vector3, towards: Vector3, tight: float) -> float:
	return exp(-d.distance_squared_to(towards.normalized()) * tight)

static func _build(name: String) -> Array:
	var f: Dictionary = FACES[name]
	var rng := RandomNumberGenerator.new()
	rng.seed = name.hash()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() % 9999
	noise.frequency = 1.0
	var skin := Color(f.skin).darkened(0.24)
	var odd := 1.0 if rng.randf() < 0.5 else -1.0      # the side that grew wrong
	var lump: float = f.lump
	var swell: float = f.swell
	var wide: float = f.wide
	var grin: float = f.grin
	var sunk: float = f.sunk
	var eyes: Array = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		eyes.append(Vector3(side * (0.36 + rng.randf_range(-0.04, 0.08)), 0.14 + rng.randf_range(-0.09, 0.07), 0.9).normalized())
	# Where the mouth runs: y for a given x across the face.
	var mouth := func(x: float) -> float: return -0.46 + grin * pow(absf(x) / wide, 2.4) * 0.55
	var surface := func(d: Vector3) -> Array:
		var r := 1.0
		r += noise.get_noise_3dv(d * 2.4) * 0.13 * (0.4 + lump)
		r += _bump(d, Vector3(odd * 0.75, 0.7, -0.1), 4.0) * 0.34 * lump          # the skull
		r -= _bump(d, Vector3(-odd * 0.8, 0.6, 0.1), 6.0) * 0.14 * lump
		r += _bump(d, Vector3(odd * 0.72, -0.56, 0.45), 6.0) * 0.36 * swell       # the jaw
		r += _bump(d, Vector3(0.0, 0.36, 0.93), 9.0) * 0.1                        # brow
		r -= _bump(d, Vector3(odd * 0.6, -0.14, 0.75), 14.0) * 0.1                # one cheek sunk
		var socket := 0.0
		for e: Vector3 in eyes:
			socket = maxf(socket, _bump(d, e, 34.0))
		r -= socket * sunk * 6.0
		var lip := 0.0
		var hole := 0.0
		if d.z > 0.15 and absf(d.x) < wide:
			var gap: float = d.y - mouth.call(d.x)
			var thick := 0.085 * sqrt(1.0 - pow(absf(d.x) / wide, 4.0))
			hole = 1.0 - smoothstep(thick * 0.6, thick, absf(gap))
			lip = (1.0 - smoothstep(thick, thick * 2.0, absf(gap))) * (1.0 - hole)
			r -= hole * 0.2
			r += lip * 0.04
		var p := Vector3(d.x * 0.112, d.y * 0.142, d.z * 0.122) * r
		p.x *= 1.0 - 0.2 * clampf(-d.y - 0.2, 0.0, 1.0)     # the chin narrows
		var c := skin
		var blot := noise.get_noise_3dv(d * 4.2 + Vector3(7, 3, 1))
		c = c.lerp(Color(0.42, 0.24, 0.3), clampf(blot * 2.4 - 0.25, 0.0, 0.75))           # bruising
		c = c.lerp(Color(0.34, 0.38, 0.24), clampf(noise.get_noise_3dv(d * 3.0 - Vector3(5, 5, 5)) * 2.6 - 0.4, 0.0, 0.7))
		c = c.darkened(clampf(noise.get_noise_3dv(d * 13.0) * 0.55, 0.0, 0.3))
		if absf(noise.get_noise_3dv(d * 5.5 + Vector3(2, 9, 4))) < 0.035:
			c = c.lerp(Color(0.24, 0.2, 0.34), 0.45)                                       # veins
		c = c.lerp(Color(0.16, 0.06, 0.07), clampf(socket * 1.25, 0.0, 0.92))
		c = c.lerp(Color(0.33, 0.07, 0.07), lip * 0.8)
		c = c.lerp(Color(0.07, 0.006, 0.008), hole)
		return [p, c]
	var at := func(d: Vector3) -> Vector3: return surface.call(d.normalized())[0]
	var head := Flesh.new()
	head.grid(Flesh.SKIN, 41, 48, func(i: int, j: int) -> Array:
		var lat := PI * i / 40.0 - PI / 2
		var lon := TAU * j / 48.0
		return surface.call(Vector3(sin(lon) * cos(lat), sin(lat), -cos(lon) * cos(lat))))
	# Eyes, not looking the same way.
	for i in 2:
		var e: Vector3 = eyes[i]
		var size: float = f.eyes[i] * 0.82
		var seat: Vector3 = at.call(e) - e * size * 0.05
		var milky: bool = f.blind >= 0 and (f.blind == 0 or i == 1)
		head.ball(Flesh.EYE, seat, size, Color(0.52, 0.52, 0.42) if milky else Color(0.56, 0.42, 0.28), 10)
		var look := (e + Vector3(rng.randf_range(-0.34, 0.34), rng.randf_range(-0.22, 0.28), 0.5)).normalized()
		head.ball(Flesh.EYE, seat + look * size * 0.9, size * (0.42 if milky else 0.26), Color(0.34, 0.38, 0.32) if milky else Color(0.02, 0.008, 0.004), 7)
		# A heavy, wet lid half over it.
		var lid: Array = []
		for k in 5:
			var x := lerpf(-1.2, 1.2, k / 4.0)
			lid.append(seat + Vector3(x * size, size * (0.8 - 0.34 * x * x) - (0.4 * size if i == 0 else 0.0), size * (0.66 - 0.36 * x * x)))
		head.tube(Flesh.SKIN, lid, [0.001, size * 0.24, size * 0.3, size * 0.24, 0.001], skin.lerp(Color(0.3, 0.1, 0.12), 0.45), 6)
	# Nose, or a hog's snout grown where one was.
	if f.get("snout", false):
		var root: Vector3 = at.call(Vector3(0, -0.06, 1))
		head.tube(Flesh.SKIN, [root + Vector3(0, 0, -0.03), root + Vector3(0, -0.004, 0.018), root + Vector3(0, -0.008, 0.04), root + Vector3(0, -0.008, 0.045)],
			[0.038, 0.03, 0.031, 0.004], [skin, skin.darkened(0.1), Color(0.45, 0.2, 0.2), Color(0.45, 0.2, 0.2)], 12, Vector2(1.15, 0.9))
		for side in [-1.0, 1.0]:
			head.ball(Flesh.WET, root + Vector3(side * 0.013, -0.008, 0.042), 0.008, Color(0.05, 0.0, 0.0), 7)
	else:
		var bridge: Vector3 = at.call(Vector3(0, 0.14, 1))
		var tip: Vector3 = at.call(Vector3(0.04 * odd, -0.16, 1)) + Vector3(0.012 * odd, -0.004, 0.022)
		head.tube(Flesh.SKIN, [bridge - Vector3(0, 0, 0.012), bridge.lerp(tip, 0.55) + Vector3(-0.008 * odd, 0, 0.006), tip, tip + Vector3(0, -0.012, -0.022)],
			[0.01, 0.015, 0.022, 0.004], [skin, skin, skin.lerp(Color(0.5, 0.18, 0.18), 0.5), skin], 8)
		for side in [-1.0, 1.0]:
			head.ball(Flesh.WET, tip + Vector3(side * 0.011, -0.012, -0.004), 0.0065, Color(0.06, 0.0, 0.0), 6)
	# Ears that do not match.
	for side in [-1.0, 1.0]:
		var big: float = 1.55 if side == odd else 0.85
		var base: Vector3 = at.call(Vector3(side, -0.02, -0.12))
		if f.get("snout", false):
			head.tube(Flesh.SKIN, [base + Vector3(-side * 0.02, 0.05, 0), base + Vector3(side * 0.04, 0.1, 0.0), base + Vector3(side * 0.07, 0.13 * big, 0.03), base + Vector3(side * 0.08, 0.14 * big, 0.06)],
				[0.02, 0.038 * big, 0.02, 0.002], [skin, Color(0.5, 0.24, 0.24), skin, skin.darkened(0.4)], 8, Vector2(1.0, 0.3))
		else:
			var flap := base + Vector3(side * 0.008, 0, -0.004)
			head.ball(Flesh.SKIN, flap, 0.027 * big, skin.lerp(Color(0.45, 0.16, 0.16), 0.25), 10, Vector3(0.36, 1.12, 0.78))
			head.ball(Flesh.SKIN, flap + Vector3(side * 0.008 * big, -0.002, 0.003), 0.015 * big, skin.darkened(0.55), 8, Vector3(0.3, 1.1, 0.75))
	# Upper teeth: crooked, stained, some gone.
	var teeth: int = f.teeth
	var jaw := Flesh.new()
	var gum_top: Array = []
	var gum_low: Array = []
	for i in 15:
		var x := lerpf(-wide * 0.9, wide * 0.9, i / 14.0)
		var d := Vector3(x, mouth.call(x), sqrt(maxf(0.05, 1.0 - x * x)))
		var p: Vector3 = at.call(d)
		gum_top.append(p + Vector3(0, 0.011, 0.0))
		gum_low.append(p + Vector3(0, -0.011, 0.0) - Vector3(0, -0.03, 0.0))
	head.tube(Flesh.WET, gum_top, _taper(15, 0.0065), Color(0.3, 0.035, 0.045), 6)
	jaw.tube(Flesh.WET, gum_low, _taper(15, 0.0065), Color(0.27, 0.03, 0.04), 6)
	for row in 2:
		for i in teeth:
			if teeth > 4 and rng.randf() < 0.14:
				continue
			var x := lerpf(-wide * 0.84, wide * 0.84, (i + 0.5 + rng.randf_range(-0.25, 0.25)) / teeth)
			var d := Vector3(x, mouth.call(x), sqrt(maxf(0.05, 1.0 - x * x)))
			var p: Vector3 = at.call(d)
			var long := rng.randf_range(0.011, 0.028)
			var lean := Vector3(rng.randf_range(-0.006, 0.006), 0, rng.randf_range(0.0, 0.008))
			var tooth := Color(0.72, 0.64, 0.4).darkened(rng.randf_range(0.0, 0.45))
			if row == 0:
				var top := p + Vector3(0, 0.012, 0.004)
				head.tube(Flesh.WET, [top, top + Vector3(0, -long * 0.7, 0.006) + lean * 0.6, top + Vector3(0, -long, 0.006) + lean], [0.0052, 0.0042, 0.001], tooth, 5)
			else:
				var low := p + Vector3(0, -0.012 + 0.03, 0.003)
				jaw.tube(Flesh.WET, [low, low + Vector3(0, long * 0.7, 0.006) + lean * 0.6, low + Vector3(0, long * 0.95, 0.006) + lean], [0.0052, 0.0042, 0.001], tooth.darkened(0.15), 5)
	# The lower jaw: the chin, hung under the mouth.
	var chin: Array = []
	for i in 9:
		var x := lerpf(-0.78, 0.78, i / 8.0)
		var d := Vector3(x, mouth.call(x * wide) - 0.24 + x * x * 0.3, sqrt(maxf(0.05, 1.0 - x * x)))
		chin.append((at.call(d) as Vector3) * 0.985 + Vector3(odd * 0.006 * swell, 0.03, -0.004))
	jaw.tube(Flesh.SKIN, chin, [0.004, 0.022, 0.03, 0.034 + 0.01 * swell, 0.036 + 0.012 * swell, 0.034 + 0.01 * swell, 0.03, 0.022, 0.004], skin.darkened(0.16), 9)
	# A rope of slaver.
	jaw.tube(Flesh.WET, [chin[5], chin[5] + Vector3(0.004, -0.05, 0.012), chin[5] + Vector3(0.006, -0.1, 0.008)], [0.004, 0.0016, 0.0045], Color(0.55, 0.52, 0.4), 5)
	for i in int(f.get("boils", 0)):
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-0.3, 1)).normalized()
		var r := rng.randf_range(0.007, 0.02)
		head.ball(Flesh.SKIN, at.call(d), r, skin.lerp(Color(0.55, 0.16, 0.14), 0.55), 7)
		if rng.randf() < 0.5:
			head.ball(Flesh.WET, at.call(d) + d * r * 0.8, r * 0.4, Color(0.62, 0.58, 0.24), 5)
	# Matted hanks lying against the skull and hanging off it, the bad side gone bald.
	var hair := Color(f.hair).darkened(0.25)
	for i in int(f.strands):
		var lon := rng.randf_range(-PI, PI)
		var lat := rng.randf_range(0.35, 1.45)
		var d := Vector3(sin(lon) * cos(lat), sin(lat), -cos(lon) * cos(lat))
		if (d.z > 0.4 and d.y < 0.88) or (d.x * odd > 0.3 and d.y > 0.7 and rng.randf() < 0.85):
			continue
		var long: float = f.long * rng.randf_range(0.35, 1.25)
		var drop := Vector3(sin(lon) * cos(lat - 0.5), sin(lat - 0.5), -cos(lon) * cos(lat - 0.5))
		if drop.z > 0.45:
			drop.z = 0.3
			drop = drop.normalized()
		var root: Vector3 = at.call(d) * 0.985
		var mid: Vector3 = (at.call(drop) as Vector3) * 1.045
		var end := mid + Vector3(mid.x * 0.12 + rng.randf_range(-0.012, 0.012), -long * 0.75, mid.z * 0.1 + rng.randf_range(-0.012, 0.012))
		var shade := hair.darkened(rng.randf() * 0.45)
		head.tube(Flesh.MATTE, [root, mid, mid.lerp(end, 0.55) + Vector3(0, 0, 0.004), end], [0.0022, 0.0062, 0.0042, 0.0006], shade, 4, Vector2(1.0, 0.32))
	for i in int(f.get("beard", 0)):
		var x := rng.randf_range(-0.6, 0.6)
		var root: Vector3 = (chin[4] as Vector3) + Vector3(x * 0.09, x * x * 0.05 - 0.02, -x * x * 0.03)
		jaw.tube(Flesh.MATTE, [root, root + Vector3(x * 0.02, -rng.randf_range(0.05, 0.16), rng.randf_range(-0.01, 0.02))], [0.0035, 0.0006], hair.darkened(rng.randf() * 0.3), 3)
	_hat(head, f.get("hat", ""))
	return [head.mesh(), jaw.mesh()]

static func _taper(n: int, r: float) -> Array:
	var out: Array = []
	for i in n:
		out.append(r * (0.25 + 0.75 * sin(PI * i / (n - 1))))
	return out

static func _hat(head, kind: String) -> void:
	if kind == "cap":
		var cloth := Color(0.2, 0.07, 0.04)
		head.ball(Flesh.MATTE, Vector3(0, 0.1, -0.012), 0.118, cloth, 12, Vector3(1.05, 0.66, 1.12))
		head.tube(Flesh.MATTE, [Vector3(0, 0.128, 0.08), Vector3(0, 0.122, 0.16), Vector3(0, 0.104, 0.21)], [0.07, 0.066, 0.002], cloth.darkened(0.3), 10, Vector2(1.0, 0.16))
	elif kind == "straw":
		var straw := Color(0.46, 0.36, 0.17)
		head.grid(Flesh.MATTE, 7, 20, func(i: int, j: int) -> Array:
			var a := TAU * j / 20.0
			var shape: Array = [[0.001, 0.215], [0.08, 0.205], [0.108, 0.175], [0.112, 0.128], [0.2, 0.118], [0.232, 0.128], [0.001, 0.104]]
			var r: float = shape[i][0]
			if i == 5:
				r *= 1.0 + 0.12 * sin(a * 7.0) * sin(a * 3.0)     # a ragged brim
			return [Vector3(sin(a) * r, shape[i][1], -cos(a) * r), straw.darkened(0.25 * absf(sin(a * 9.0 + i)))])
