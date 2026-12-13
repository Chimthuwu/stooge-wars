extends RefCounted
# The body of every fighter that is not the first-person view: bots, other people and the preview in
# the menu. A "look" is six small numbers [body, head, back, suit, trim, glow]; nothing about it changes
# how anyone plays, and everyone's hit capsule stays the same.
#
# Each joint carries at most two meshes: "suit" (vertex colours on one shared material) and "glow" (the
# team or chosen colour, on a material the owner can swap). Meshes are built once per look and shared.
# It faces -z and stands with its feet at 0.

const Sculpt = preload("res://sky/sculpt.gd")

const KEYS := ["body", "head", "back", "suit", "trim", "glow"]
const BODIES := ["TROOPER", "HEAVY", "SCOUT", "COVEN COAT", "BONES"]
const HEADS := ["VISOR HELM", "GAS MASK", "HOOD", "SKULL", "HORNED HELM", "MOHAWK", "LANTERN", "BUCKET", "WATCHER"]
const BACKS := ["POWER PACK", "NOTHING", "CAPE", "MOTH WINGS", "BLADES", "ANTENNA", "CANDLE FRAME"]
const COLOURS := [["GRAPHITE", Color(0.19, 0.2, 0.24)], ["BONE", Color(0.74, 0.7, 0.6)], ["SOOT", Color(0.07, 0.065, 0.08)],
	["OLIVE", Color(0.29, 0.34, 0.16)], ["RUST", Color(0.46, 0.19, 0.09)], ["NAVY", Color(0.1, 0.17, 0.42)],
	["PLUM", Color(0.3, 0.1, 0.38)], ["CRIMSON", Color(0.5, 0.06, 0.1)], ["TEAL", Color(0.06, 0.33, 0.35)],
	["MUSTARD", Color(0.66, 0.5, 0.08)], ["ROSE", Color(0.75, 0.28, 0.48)], ["SNOW", Color(0.86, 0.88, 0.92)],
	["STEEL", Color(0.46, 0.5, 0.56)]]
const GLOWS := [["LIME", Color(0.45, 1.0, 0.12)], ["CYAN", Color(0.1, 0.85, 1.0)], ["MAGENTA", Color(1.0, 0.15, 0.75)],
	["AMBER", Color(1.0, 0.6, 0.05)], ["RED", Color(1.0, 0.1, 0.08)], ["VIOLET", Color(0.6, 0.25, 1.0)],
	["WHITE", Color(0.92, 0.96, 1.0)], ["SEAFOAM", Color(0.25, 1.0, 0.7)]]
const SKIN := Color(0.56, 0.38, 0.28)
const BLACK := Color(0.035, 0.032, 0.04)
const IVORY := Color(0.78, 0.73, 0.6)

static var cache: Dictionary = {}
static var suit_material_shared: StandardMaterial3D

static func suit_material() -> StandardMaterial3D:
	if not suit_material_shared:
		var made := StandardMaterial3D.new()
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.roughness = 0.62
		made.metallic = 0.18
		made.rim_enabled = true
		made.rim = 0.55
		made.rim_tint = 0.35
		# A little of its own light, so a dark suit is still a person in a dark room.
		made.emission_enabled = true
		made.emission = Color(0.035, 0.037, 0.045)
		suit_material_shared = made
	return suit_material_shared

static func counts() -> Array:
	return [BODIES.size(), HEADS.size(), BACKS.size(), COLOURS.size(), COLOURS.size(), GLOWS.size()]

static func option_name(slot: int, value: int) -> String:
	match slot:
		0: return BODIES[value]
		1: return HEADS[value]
		2: return BACKS[value]
		3, 4: return COLOURS[value][0]
	return GLOWS[value][0]

static func glow_of(look: Array) -> Color:
	return GLOWS[clean(look)[5]][1]

static func default_look() -> Array:
	return [0, 0, 0, 0, 12, 0]

# Anything from a file or another machine is brought into range.
static func clean(look) -> Array:
	var out := default_look()
	if look is Array and look.size() == out.size():
		var limits := counts()
		for i in out.size():
			if look[i] is int or look[i] is float:
				out[i] = posmod(int(look[i]), limits[i])
	return out

static func random_look(rng: RandomNumberGenerator) -> Array:
	var limits := counts()
	var look := []
	for limit in limits:
		look.append(rng.randi() % limit)
	if look[4] == look[3]:
		look[4] = (look[4] + 5) % COLOURS.size()
	return look

# A bot's look comes from its place in the list, so every machine in a room sees the same one.
static func bot_look(index: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([index, 4177])
	var look := random_look(rng)
	look[0] = [0, 1, 2, 3, 4, 2, 1, 0, 3, 4][posmod(index, 10)]
	look[1] = [1, 0, 2, 3, 4, 5, 6, 7, 2, 3][posmod(index, 10)]
	return look

# ---------------------------------------------------------------- assembly

static func _joint(parent: Node3D, label: String, at: Vector3, turn: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = at
	node.rotation = turn
	parent.add_child(node)
	return node

# Hangs the two meshes a joint has under it. Returns the suit mesh (or null).
static func _dress(parent: Node3D, key: String, look: Array, paint: Material, build: Callable) -> MeshInstance3D:
	var id := "%s:%s" % [key, look]
	if not cache.has(id):
		var suit = Sculpt.new(float(hash(key) % 997))
		var glow = Sculpt.new(float(hash(key) % 991) + 1.0)
		build.call(suit, glow)
		cache[id] = [suit.to_mesh() if suit.points.size() else null, glow.to_mesh() if glow.points.size() else null]
	var made: MeshInstance3D = null
	for i in 2:
		if cache[id][i] == null:
			continue
		var node := MeshInstance3D.new()
		node.name = key + ("Suit" if i == 0 else "Glow")
		node.mesh = cache[id][i]
		node.material_override = suit_material() if i == 0 else paint
		if i == 1:
			node.set_meta("team_colour", true)
		else:
			made = node
		parent.add_child(node)
	return made

# Builds the whole fighter under `rig` and returns its joints by name.
static func build(rig: Node3D, look_in: Array, paint: Material) -> Dictionary:
	var look := clean(look_in)
	var body: int = look[0]
	var suit: Color = COLOURS[look[3]][1]
	var trim: Color = COLOURS[look[4]][1]
	var thick: float = [1.0, 1.38, 0.8, 0.95, 0.55][body]
	var wide: float = [1.0, 1.22, 0.86, 0.95, 0.9][body]
	var parts := {}

	var torso := _joint(rig, "TorsoPivot", Vector3(0, 0.88, 0))
	parts.torso = torso
	parts.torso_mesh = _dress(torso, "torso", look, paint, func(s, g): _torso(s, g, body, suit, trim, wide))
	_dress(torso, "back", look, paint, func(s, g): _back(s, g, look[2], suit, trim))
	var head := _joint(torso, "HeadPivot", Vector3(0, 0.46, 0))
	parts.head = head
	_dress(head, "head", look, paint, func(s, g): _head(s, g, look[1], suit, trim))
	_dress(rig, "hips", look, paint, func(s, g): _hips(s, g, body, suit, trim, wide))

	for side in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		var shoulder := _joint(torso, ("Left" if side < 0.0 else "Right") + "ShoulderPivot", Vector3(side * 0.33 * wide, 0.34, 0))
		parts[key + "_shoulder"] = shoulder
		# A fixed bend under the joint the animation turns: the gun arm carries, the other hangs loose.
		var hold := _joint(shoulder, "Hold", Vector3.ZERO, Vector3(0.14, 0, -0.13) if side < 0.0 else Vector3(0.3, 0, 0.02))
		_dress(hold, key + "_upper", look, paint, func(s, g): _upper_arm(s, g, body, side, suit, trim, thick))
		var elbow := _joint(hold, "ElbowPivot", Vector3(0, -0.24, 0), Vector3(0.45, 0, 0.05) if side < 0.0 else Vector3(1.25, 0, 0))
		parts[key + "_elbow"] = elbow
		_dress(elbow, key + "_fore", look, paint, func(s, g): _forearm(s, g, body, suit, trim, thick))

		var hip := _joint(rig, ("Left" if side < 0.0 else "Right") + "HipPivot", Vector3(side * 0.17 * wide, 0.72, 0))
		parts[key + "_hip"] = hip
		_dress(hip, key + "_thigh", look, paint, func(s, g): _thigh(s, g, body, suit, trim, thick))
		var knee := _joint(hip, "KneePivot", Vector3(0, -0.32, 0))
		parts[key + "_knee"] = knee
		_dress(knee, key + "_shin", look, paint, func(s, g): _shin(s, g, body, side, suit, trim, thick))
		var foot := _joint(knee, "FootPivot", Vector3(0, -0.32, 0))
		parts[key + "_foot"] = foot
		_dress(foot, key + "_boot", look, paint, func(s, g): _boot(s, g, body, trim, thick))

	# The gun, held level: it undoes the bend of the arm it hangs from.
	var gun := _joint(parts.r_elbow, "BotIonCarbine", Vector3(-0.04, -0.24, 0.0), Vector3(-1.55, 0, 0))
	parts.gun = gun
	_dress(gun, "gun", [0], paint, func(s, g): _gun(s, g))
	var muzzle := Marker3D.new()
	muzzle.name = "CarbineMuzzle"
	muzzle.position = Vector3(0, 0.01, -0.42)
	gun.add_child(muzzle)
	parts.muzzle = muzzle
	return parts

# A simple walk for people driven by the network (bots have their own, in bot.gd).
static func animate(parts: Dictionary, state: Dictionary, velocity: Vector3, delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var air := 1.0 if absf(velocity.y) > 2.5 else 0.0
	state.air = move_toward(state.get("air", 0.0), air, delta * 6.0)
	state.phase = state.get("phase", 0.0) + delta * speed * 2.2
	var swing: float = sin(state.phase) * 0.52 * clampf(speed / 6.0, 0.0, 1.0)
	for side in ["l", "r"]:
		var s := swing if side == "l" else -swing
		parts[side + "_hip"].rotation.x = lerpf(s, -0.4, state.air)
		parts[side + "_knee"].rotation.x = lerpf(maxf(0.0, -s), 0.8, state.air)
		parts[side + "_foot"].rotation.x = lerpf(-s * 0.25, 0.3, state.air)
		parts[side + "_shoulder"].rotation.x = -s * 0.2

# ---------------------------------------------------------------- the pieces

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func _limb(s, from: Vector3, to: Vector3, a: float, b: float, colour: Color) -> void:
	s.tube([[from, a, a], [from.lerp(to, 0.45), (a + b) * 0.55, (a + b) * 0.55], [to, b, b]], colour, 7)

static func _torso(s, g, body: int, suit: Color, trim: Color, w: float) -> void:
	var dark := suit.darkened(0.45)
	if body == 4:   # bones: a spine, ribs and a heart that shines
		s.tube([[v(0, -0.14, 0.04), 0.05, 0.05], [v(0, 0.2, 0.08), 0.045, 0.045], [v(0, 0.48, 0.02), 0.04, 0.04]], IVORY, 6)
		for i in 5:
			var y := 0.05 + i * 0.075
			var r := 0.21 + 0.025 * sin(i * 0.9)
			for side in [-1.0, 1.0]:
				s.tube([[v(0, y + 0.02, 0.09), 0.022, 0.022], [v(side * r, y, 0.02), 0.022, 0.022], [v(side * r * 0.7, y - 0.03, -0.13), 0.018, 0.018], [v(side * 0.03, y - 0.04, -0.15), 0.012, 0.012]], IVORY, 5)
		s.plate(v(0, 0.2, -0.155), v(0.05, 0.34, 0.03), IVORY, 0.05)
		for side in [-1.0, 1.0]:
			s.tube([[v(0, 0.42, -0.04), 0.025, 0.025], [v(side * 0.3, 0.36, 0), 0.03, 0.03]], IVORY, 5)
		g.blob(v(-0.04, 0.2, -0.03), v(0.07, 0.085, 0.06), Color.WHITE, 0.15, 3, 6)
		return
	# Waist to shoulders: a proper taper, broad at the top.
	s.tube([[v(0, -0.14, 0.01), 0.17 * w, 0.12 * w], [v(0, 0.08, 0.0), 0.19 * w, 0.13 * w], [v(0, 0.27, -0.01), 0.27 * w, 0.165 * w], [v(0, 0.4, 0.0), 0.28 * w, 0.15 * w], [v(0, 0.48, 0.0), 0.11, 0.09]], suit, 10)
	s.tube([[v(0, -0.1, 0.01), 0.182 * w, 0.132 * w], [v(0, -0.03, 0.01), 0.185 * w, 0.135 * w]], dark, 10)   # belt
	g.plate(v(0, -0.065, -0.135 * w), v(0.075, 0.045, 0.02), Color.WHITE, 0.0)
	match body:
		0:
			s.plate(v(0, 0.29, -0.15), v(0.4, 0.2, 0.08), trim, 0.06, v(-0.14, 0, 0))
			s.plate(v(0, 0.13, -0.135), v(0.24, 0.1, 0.05), trim.darkened(0.2), 0.06)
			g.plate(v(0, 0.29, -0.197), v(0.05, 0.11, 0.015), Color.WHITE, 0.0, v(-0.14, 0, 0))
			for side in [-1.0, 1.0]:
				g.plate(v(side * 0.135, 0.34, -0.19), v(0.09, 0.022, 0.015), Color.WHITE, 0.0, v(-0.14, 0, side * 0.35))
		1:
			s.plate(v(0, 0.28, -0.19), v(0.52, 0.28, 0.12), trim, 0.08, v(-0.1, 0, 0))
			s.plate(v(0, 0.06, -0.16), v(0.34, 0.14, 0.09), trim.darkened(0.3), 0.08)
			s.tube([[v(0, 0.44, 0), 0.2, 0.16], [v(0, 0.53, 0.01), 0.17, 0.14]], trim.darkened(0.15), 9)   # gorget
			for i in 3:
				g.plate(v(-0.08 + i * 0.08, 0.27, -0.258), v(0.03, 0.14, 0.012), Color.WHITE, 0.0)
		2:
			for side in [-1.0, 1.0]:
				s.plate(v(side * 0.02, 0.21, -0.17 * w), v(0.055, 0.5, 0.03), trim, 0.03, v(-0.08, 0, side * 0.62))
			for i in 4:
				s.plate(v(-0.11 + i * 0.075, 0.12 + i * 0.055, -0.18), v(0.05, 0.075, 0.035), trim.darkened(0.35), 0.05, v(0, 0, -0.62))
			g.blob(v(0.0, 0.23, -0.175), v(0.035, 0.035, 0.02), Color.WHITE, 0.0, 3, 6)
		3:
			for side in [-1.0, 1.0]:
				s.plate(v(side * 0.1, 0.27, -0.16), v(0.09, 0.4, 0.025), trim, 0.04, v(-0.05, 0, side * -0.2))   # lapels
				s.spike(v(side * 0.12, 0.42, 0.04), v(side * 0.13, 0.2, 0.1), 0.06, suit.darkened(0.2), v(0, 0, 0.04), 4, 0.35)   # collar
			for i in 4:
				g.blob(v(0, 0.3 - i * 0.085, -0.17 + i * 0.008), v(0.018, 0.018, 0.012), Color.WHITE, 0.0, 2, 6)

static func _hips(s, g, body: int, suit: Color, trim: Color, w: float) -> void:
	var dark := suit.darkened(0.45)
	if body == 4:
		s.tube([[v(0, 0.68, 0.02), 0.11, 0.06], [v(0, 0.76, 0.02), 0.19, 0.08], [v(0, 0.82, 0.03), 0.07, 0.05]], IVORY, 8)
		return
	s.tube([[v(0, 0.66, 0.01), 0.13 * w, 0.1 * w], [v(0, 0.74, 0.01), 0.18 * w, 0.125 * w], [v(0, 0.8, 0.01), 0.17 * w, 0.12 * w]], dark, 10)
	if body == 3:   # the coat's skirt, open at the front
		for i in 9:
			var a := 0.55 + i * (TAU - 1.1) / 8.0
			var out := v(sin(a), 0, -cos(a))
			var top := v(out.x * 0.18, 0.8, out.z * 0.13)
			var hem := v(out.x * 0.33, 0.2 + 0.07 * fposmod(sin(i * 7.7), 1.0), out.z * 0.29)
			s.tube([[top, 0.075, 0.02], [top.lerp(hem, 0.55), 0.1, 0.018], [hem, 0.085, 0.012]], suit.darkened(0.08 * (i % 3)), 4)
			g.blob(hem + out * 0.02 + v(0, 0.03, 0), v(0.012, 0.012, 0.012), Color.WHITE, 0.0, 2, 5)
	elif body == 0 or body == 1:
		for side in [-1.0, 1.0]:
			s.plate(v(side * 0.18 * w, 0.71, -0.02), v(0.08, 0.15, 0.17), trim.darkened(0.2), 0.08, v(0, 0, side * 0.2))
	elif body == 2:
		s.plate(v(0.2, 0.7, 0.02), v(0.07, 0.12, 0.13), trim.darkened(0.3), 0.08)

static func _upper_arm(s, g, body: int, side: float, suit: Color, trim: Color, t: float) -> void:
	if body == 4:
		_limb(s, v(0, 0, 0), v(0, -0.24, 0), 0.035, 0.028, IVORY)
		s.blob(v(0, 0, 0), v(0.055, 0.055, 0.055), IVORY, 0.1, 3, 6)
		return
	_limb(s, v(0, 0.02, 0), v(0, -0.25, 0), 0.075 * t, 0.055 * t, suit)
	if body == 0 or body == 1:
		var big := 1.0 if body == 0 else 1.55
		s.blob(v(side * 0.025, 0.02, 0), v(0.115 * big, 0.09 * big, 0.125 * big), trim, 0.08, 3, 8)
		g.plate(v(side * 0.025, 0.02 + 0.09 * big, 0), v(0.05 * big, 0.015, 0.16 * big), Color.WHITE, 0.0, v(0, 0, side * -0.25))
		if body == 1:
			for i in 3:
				s.spike(v(side * 0.1, 0.11, -0.09 + i * 0.09), v(side * 0.1, 0.11, 0), 0.028, IVORY)
	else:
		s.blob(v(0, 0.01, 0), v(0.085, 0.085, 0.085), suit.lightened(0.08), 0.06, 3, 8)
		g.tube([[v(0, -0.1, 0), 0.068 * t, 0.068 * t], [v(0, -0.13, 0), 0.067 * t, 0.067 * t]], Color.WHITE, 8)

static func _forearm(s, g, body: int, suit: Color, trim: Color, t: float) -> void:
	if body == 4:
		_limb(s, v(0.02, 0, 0), v(0.01, -0.22, 0), 0.02, 0.018, IVORY)
		_limb(s, v(-0.02, 0, 0), v(-0.01, -0.22, 0), 0.018, 0.016, IVORY)
		s.blob(v(0, -0.25, 0), v(0.04, 0.045, 0.035), IVORY, 0.2, 3, 6)
		return
	_limb(s, v(0, 0.01, 0), v(0, -0.2, 0), 0.056 * t, 0.042 * t, suit.darkened(0.2))
	if body == 3:
		s.tube([[v(0, -0.02, 0), 0.06, 0.06], [v(0, -0.19, 0), 0.095, 0.095]], suit, 8)   # wide sleeve
	else:
		s.tube([[v(0, -0.07, 0), 0.066 * t, 0.066 * t], [v(0, -0.18, 0), 0.058 * t, 0.058 * t]], trim, 8)
		g.plate(v(0, -0.12, -0.064 * t), v(0.025, 0.07, 0.012), Color.WHITE, 0.0)
	s.blob(v(0, -0.245, 0), v(0.047, 0.058, 0.047), BLACK, 0.1, 3, 7)   # glove

static func _thigh(s, _g, body: int, suit: Color, trim: Color, t: float) -> void:
	if body == 4:
		_limb(s, v(0, 0, 0), v(0, -0.32, 0), 0.042, 0.032, IVORY)
		return
	_limb(s, v(0, 0.03, 0), v(0, -0.33, 0), 0.105 * t, 0.07 * t, suit.darkened(0.12))
	if body == 1:
		s.plate(v(0, -0.14, -0.095), v(0.15, 0.2, 0.06), trim, 0.08)
	elif body == 2:
		s.tube([[v(0, -0.17, 0), 0.09 * t, 0.09 * t], [v(0, -0.21, 0), 0.088 * t, 0.088 * t]], trim.darkened(0.3), 8)

static func _shin(s, g, body: int, side: float, suit: Color, trim: Color, t: float) -> void:
	if body == 4:
		_limb(s, v(0, 0, 0), v(0, -0.32, 0), 0.034, 0.024, IVORY)
		s.blob(v(0, 0, -0.01), v(0.05, 0.05, 0.05), IVORY, 0.15, 3, 6)
		return
	_limb(s, v(0, 0.01, 0), v(0, -0.31, 0), 0.072 * t, 0.052 * t, suit.darkened(0.25))
	if body == 0 or body == 1:
		s.tube([[v(0, -0.06, -0.008), 0.08 * t, 0.084 * t], [v(0, -0.2, -0.006), 0.082 * t, 0.09 * t], [v(0, -0.31, 0), 0.062 * t, 0.064 * t]], trim, 8)
		s.blob(v(0, -0.005, -0.055 * t), v(0.058, 0.062, 0.042), trim.darkened(0.3), 0.08, 3, 7)
		g.plate(v(side * 0.02, -0.17, -0.094 * t), v(0.02, 0.11, 0.012), Color.WHITE, 0.0, v(0, 0, side * 0.18))
	else:
		for i in 3:
			s.tube([[v(0, -0.12 - i * 0.065, 0), 0.066 * t + 0.008, 0.066 * t + 0.008], [v(0, -0.14 - i * 0.065, 0), 0.064 * t + 0.008, 0.064 * t + 0.008]], trim, 8)

static func _boot(s, g, body: int, trim: Color, t: float) -> void:
	if body == 4:
		for i in 3:
			s.tube([[v(0, -0.01, 0.02), 0.022, 0.022], [v((i - 1) * 0.05, -0.06, -0.16), 0.012, 0.012]], IVORY, 5)
		return
	s.tube([[v(0, -0.035, 0.07), 0.062 * t, 0.042], [v(0, -0.025, -0.01), 0.074 * t, 0.056], [v(0, -0.043, -0.12), 0.07 * t, 0.038], [v(0, -0.055, -0.175), 0.035, 0.022]], BLACK, 8)
	s.plate(v(0, -0.078, -0.045), v(0.14 * t, 0.022, 0.26), trim.darkened(0.55), 0.03)
	g.plate(v(0, -0.02, 0.078), v(0.05, 0.018, 0.012), Color.WHITE, 0.0)

static func _head(s, g, kind: int, suit: Color, trim: Color) -> void:
	s.tube([[v(0, -0.02, 0), 0.062, 0.062], [v(0, 0.07, 0), 0.056, 0.056]], BLACK, 8)   # neck
	match kind:
		0:   # visor helm
			s.blob(v(0, 0.17, 0.005), v(0.15, 0.16, 0.165), trim, 0.03, 5, 11)
			s.plate(v(0, 0.165, -0.135), v(0.21, 0.085, 0.07), BLACK, 0.04)
			g.plate(v(0, 0.175, -0.172), v(0.17, 0.028, 0.012), Color.WHITE, 0.0)
			s.plate(v(0, 0.085, -0.12), v(0.13, 0.06, 0.08), suit.darkened(0.2), 0.08)
			s.plate(v(0, 0.33, 0.02), v(0.03, 0.035, 0.2), suit, 0.05)
		1:   # gas mask
			s.blob(v(0, 0.17, 0.015), v(0.14, 0.16, 0.15), suit.darkened(0.3), 0.04, 5, 10)
			s.blob(v(0, 0.14, -0.09), v(0.105, 0.115, 0.08), BLACK, 0.03, 4, 9)
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.058, 0.18, -0.15), v(0.045, 0.045, 0.022), trim.darkened(0.2), 0.0, 3, 8)
				g.blob(v(side * 0.058, 0.18, -0.168), v(0.028, 0.028, 0.012), Color.WHITE, 0.0, 3, 8)
				s.tube([[v(side * 0.06, 0.075, -0.13), 0.042, 0.042], [v(side * 0.11, 0.04, -0.175), 0.048, 0.048]], trim, 8)
		2:   # hood over a shadow
			s.blob(v(0, 0.18, 0.045), v(0.165, 0.185, 0.17), suit, 0.08, 5, 10)
			s.spike(v(0, 0.29, 0.08), v(0, 0.02, 0.2), 0.09, suit, v(0, -0.08, 0), 6)
			for side in [-1.0, 1.0]:
				s.tube([[v(0, 0.34, -0.07), 0.035, 0.035], [v(side * 0.13, 0.25, -0.1), 0.04, 0.04], [v(side * 0.12, 0.08, -0.09), 0.035, 0.035], [v(side * 0.03, 0.01, -0.08), 0.02, 0.02]], trim.darkened(0.15), 6)
			s.blob(v(0, 0.17, -0.06), v(0.11, 0.13, 0.08), Color(0.01, 0.008, 0.014), 0.0, 4, 9)
			for side in [-1.0, 1.0]:
				g.blob(v(side * 0.042, 0.19, -0.142), v(0.019, 0.011, 0.008), Color.WHITE, 0.0, 2, 6)
		3:   # skull
			s.blob(v(0, 0.2, 0.01), v(0.135, 0.145, 0.15), IVORY, 0.05, 5, 10)
			s.blob(v(0, 0.11, -0.07), v(0.085, 0.07, 0.075), IVORY, 0.08, 4, 8)
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.052, 0.19, -0.128), v(0.042, 0.036, 0.022), BLACK, 0.06, 3, 7)
				g.blob(v(side * 0.052, 0.19, -0.148), v(0.016, 0.016, 0.008), Color.WHITE, 0.0, 2, 6)
			s.blob(v(0, 0.135, -0.146), v(0.016, 0.022, 0.01), BLACK, 0.0, 2, 5)
			for i in 6:
				s.plate(v(-0.045 + i * 0.018, 0.082, -0.14), v(0.012, 0.032, 0.012), IVORY.lightened(0.1), 0.02)
		4:   # horned helm
			s.blob(v(0, 0.18, 0.005), v(0.148, 0.155, 0.16), trim.darkened(0.25), 0.05, 5, 9)
			s.plate(v(0, 0.14, -0.14), v(0.19, 0.11, 0.05), BLACK, 0.05)
			s.plate(v(0, 0.2, -0.158), v(0.022, 0.19, 0.03), trim, 0.03)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.12, 0.23, 0), 0.045, 0.045], [v(side * 0.25, 0.27, -0.01), 0.033, 0.033], [v(side * 0.29, 0.38, -0.04), 0.018, 0.018], [v(side * 0.26, 0.47, -0.09), 0.0, 0.0]], IVORY, 6)
				g.plate(v(side * 0.055, 0.15, -0.172), v(0.052, 0.016, 0.01), Color.WHITE, 0.0, v(0, 0, side * 0.28))
		5:   # mohawk, bare face
			s.blob(v(0, 0.17, 0.0), v(0.125, 0.15, 0.13), SKIN, 0.04, 5, 10)
			s.blob(v(0, 0.16, -0.128), v(0.022, 0.032, 0.022), SKIN.darkened(0.1), 0.05, 3, 6)
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.046, 0.19, -0.115), v(0.022, 0.014, 0.012), BLACK, 0.0, 2, 6)
				s.blob(v(side * 0.128, 0.16, 0), v(0.022, 0.034, 0.024), SKIN, 0.05, 3, 6)
			s.plate(v(0, 0.098, -0.115), v(0.07, 0.014, 0.014), BLACK, 0.02)
			for i in 7:
				var a := -1.0 + i * 0.36
				var from := v(0, 0.17 + cos(a) * 0.14, sin(a) * 0.12)
				g.spike(from, v(0, cos(a), sin(a)) * (0.14 - 0.008 * absi(i - 3)), 0.032, Color.WHITE, v(0, 0, 0.03), 4, 0.45)
		6:   # lantern
			for side in [-1.0, 1.0]:
				for front in [-1.0, 1.0]:
					s.tube([[v(side * 0.11, 0.07, front * 0.11), 0.016, 0.016], [v(side * 0.11, 0.3, front * 0.11), 0.016, 0.016]], trim.darkened(0.3), 5)
			s.plate(v(0, 0.065, 0), v(0.27, 0.035, 0.27), trim.darkened(0.3), 0.02)
			s.plate(v(0, 0.315, 0), v(0.29, 0.04, 0.29), trim.darkened(0.3), 0.02)
			s.spike(v(0, 0.33, 0), v(0, 0.14, 0), 0.14, trim.darkened(0.4), Vector3.ZERO, 4)
			g.blob(v(0, 0.19, 0), v(0.07, 0.1, 0.07), Color.WHITE, 0.2, 4, 7)
		7:   # bucket
			s.blob(v(0, 0.15, 0.0), v(0.11, 0.13, 0.12), SKIN, 0.04, 4, 9)
			s.tube([[v(0, 0.12, 0), 0.162, 0.162], [v(0, 0.36, 0), 0.128, 0.128]], trim, 10)
			s.tube([[v(0, 0.115, 0), 0.172, 0.172], [v(0, 0.14, 0), 0.17, 0.17]], trim.lightened(0.15), 10)
			s.tube([[v(-0.155, 0.2, 0), 0.01, 0.01], [v(-0.16, 0.02, -0.12), 0.01, 0.01], [v(0, -0.01, -0.15), 0.01, 0.01], [v(0.16, 0.02, -0.12), 0.01, 0.01], [v(0.155, 0.2, 0), 0.01, 0.01]], BLACK, 5)
			g.plate(v(0, 0.2, -0.158), v(0.15, 0.022, 0.012), Color.WHITE, 0.0)

		8:   # watcher: one great eye in a socket of dark plates
			s.blob(v(0, 0.18, 0.02), v(0.15, 0.16, 0.14), suit.darkened(0.35), 0.1, 4, 9)
			s.blob(v(0, 0.18, -0.07), v(0.118, 0.11, 0.09), IVORY.lightened(0.2), 0.0, 6, 12)
			g.blob(v(0, 0.18, -0.152), v(0.052, 0.052, 0.014), Color.WHITE, 0.0, 4, 12)
			s.blob(v(0, 0.18, -0.166), v(0.015, 0.042, 0.006), BLACK, 0.0, 4, 8)
			for side in [-1.0, 1.0]:
				s.tube([[v(-0.14, 0.18, -0.09), 0.012, 0.012], [v(-0.07, 0.18 + side * 0.1, -0.14), 0.03, 0.02], [v(0.07, 0.18 + side * 0.1, -0.14), 0.03, 0.02], [v(0.14, 0.18, -0.09), 0.012, 0.012]], trim.darkened(0.2), 6)
			for i in 5:
				var a := -0.9 + i * 0.45
				s.spike(v(sin(a) * 0.13, 0.18 + cos(a) * 0.14, -0.03), v(sin(a) * 0.09, cos(a) * 0.09, 0.0), 0.016, BLACK)

static func _back(s, g, kind: int, suit: Color, trim: Color) -> void:
	match kind:
		0:
			s.plate(v(0, 0.24, 0.21), v(0.3, 0.36, 0.14), trim.darkened(0.25), 0.07)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.12, 0.08, 0.26), 0.052, 0.052], [v(side * 0.12, 0.42, 0.26), 0.052, 0.052]], trim, 8)
				g.blob(v(side * 0.12, 0.07, 0.26), v(0.035, 0.018, 0.035), Color.WHITE, 0.0, 2, 8)
			g.plate(v(0, 0.26, 0.283), v(0.05, 0.16, 0.012), Color.WHITE, 0.0)
		2:   # cape: ragged strips off the shoulders
			for i in 6:
				var x := -0.22 + i * 0.088
				var drop := 0.95 + 0.22 * fposmod(sin(i * 5.3), 1.0)
				s.tube([[v(x * 0.8, 0.43, 0.13), 0.055, 0.012], [v(x, 0.0, 0.25), 0.062, 0.012], [v(x * 1.35, 0.43 - drop, 0.31), 0.04, 0.008]], suit.darkened(0.12 * (i % 2)), 4)
			g.blob(v(-0.19, 0.43, 0.14), v(0.028, 0.028, 0.028), Color.WHITE, 0.0, 3, 6)
			g.blob(v(0.19, 0.43, 0.14), v(0.028, 0.028, 0.028), Color.WHITE, 0.0, 3, 6)
		3:   # moth wings, folded back
			for side in [-1.0, 1.0]:
				var root := v(side * 0.07, 0.34, 0.17)
				var edge: Array = [v(side * 0.5, 0.82, 0.32), v(side * 0.72, 0.5, 0.36), v(side * 0.55, 0.2, 0.33), v(side * 0.62, -0.12, 0.34), v(side * 0.25, -0.3, 0.28), v(side * 0.1, 0.06, 0.22)]
				s.sheet(root, edge, suit.lightened(0.12), 0.008)
				for tip in [edge[0], edge[1], edge[3], edge[4]]:
					s.tube([[root, 0.018, 0.018], [tip, 0.004, 0.004]], trim.darkened(0.3), 4)
				g.blob(v(side * 0.46, 0.5, 0.33), v(0.05, 0.065, 0.012), Color.WHITE, 0.0, 3, 8)
				g.blob(v(side * 0.4, 0.02, 0.325), v(0.026, 0.026, 0.01), Color.WHITE, 0.0, 3, 8)
		4:   # crossed blades
			for side in [-1.0, 1.0]:
				var from := v(side * -0.24, -0.02, 0.19 + side * 0.02)
				var to := v(side * 0.27, 0.66, 0.19 + side * 0.02)
				s.tube([[from, 0.032, 0.012], [from.lerp(to, 0.62), 0.042, 0.012]], trim.lightened(0.2), 4)
				s.tube([[from.lerp(to, 0.64), 0.022, 0.022], [to, 0.022, 0.022]], BLACK, 6)
				s.tube([[from.lerp(to, 0.63) + v(side * 0.06, -0.05, 0), 0.016, 0.016], [from.lerp(to, 0.63) - v(side * 0.06, -0.05, 0), 0.016, 0.016]], trim, 5)
				g.blob(to, v(0.028, 0.028, 0.028), Color.WHITE, 0.0, 3, 6)
		5:   # antenna mast
			s.plate(v(0, 0.22, 0.19), v(0.24, 0.26, 0.09), trim.darkened(0.35), 0.07)
			s.tube([[v(0.08, 0.3, 0.22), 0.014, 0.014], [v(0.11, 1.02, 0.25), 0.007, 0.007]], BLACK, 5)
			s.tube([[v(-0.07, 0.34, 0.22), 0.012, 0.012], [v(-0.13, 0.72, 0.27), 0.006, 0.006]], BLACK, 5)
			g.blob(v(0.11, 1.04, 0.25), v(0.028, 0.028, 0.028), Color.WHITE, 0.0, 3, 6)
			g.blob(v(-0.13, 0.74, 0.27), v(0.018, 0.018, 0.018), Color.WHITE, 0.0, 3, 6)
		6:   # a frame of lit candles, as a pilgrim carries them
			s.tube([[v(-0.2, -0.02, 0.2), 0.02, 0.02], [v(-0.2, 0.5, 0.21), 0.02, 0.02]], trim.darkened(0.45), 6)
			s.tube([[v(0.2, -0.02, 0.2), 0.02, 0.02], [v(0.2, 0.5, 0.21), 0.02, 0.02]], trim.darkened(0.45), 6)
			for y in [0.06, 0.45]:
				s.tube([[v(-0.3, y, 0.22), 0.018, 0.018], [v(0.3, y, 0.22), 0.018, 0.018]], trim.darkened(0.45), 6)
			for i in 5:
				var x := -0.27 + i * 0.135
				var high := 0.09 + 0.07 * fposmod(sin(i * 8.1), 1.0)
				s.tube([[v(x, 0.47, 0.22), 0.024, 0.024], [v(x, 0.47 + high, 0.22), 0.021, 0.021]], IVORY, 7)
				g.spike(v(x, 0.485 + high, 0.22), v(0, 0.07, 0), 0.019, Color.WHITE)

static func _gun(s, g) -> void:
	var steel := Color(0.17, 0.18, 0.21)
	s.plate(v(0, 0.0, 0.01), v(0.07, 0.1, 0.34), steel, 0.04)
	s.plate(v(0, -0.02, 0.21), v(0.055, 0.08, 0.12), steel.darkened(0.3), 0.05)   # stock
	s.plate(v(0, -0.09, 0.07), v(0.04, 0.1, 0.055), BLACK, 0.05, v(0.25, 0, 0))   # grip
	s.plate(v(0, -0.085, -0.07), v(0.045, 0.11, 0.065), steel.lightened(0.15), 0.04, v(-0.2, 0, 0))
	s.tube([[v(0, 0.012, -0.15), 0.026, 0.026], [v(0, 0.012, -0.4), 0.02, 0.02]], steel.lightened(0.25), 8)
	for z in [-0.36, -0.3, -0.24]:
		s.tube([[v(0, 0.012, z), 0.037, 0.037], [v(0, 0.012, z + 0.018), 0.037, 0.037]], steel, 8)
	g.plate(v(0, 0.056, -0.04), v(0.022, 0.014, 0.22), Color.WHITE, 0.0)
	g.blob(v(0, 0.012, -0.405), v(0.012, 0.012, 0.012), Color.WHITE, 0.0, 2, 6)
