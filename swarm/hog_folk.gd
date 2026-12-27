extends RefCounted
# HOGPOCALYPSE NOW!: who comes out of the swamp. The waves themselves are the Invasion's
# (invasion.gd); this is its roster for Bayou Butchery: feral hogs, the big tuskers, and the family,
# the dead's bodies remade (mutant.gd, mutant_pose.gd).

const HogModel := preload("res://hog_model.gd")
const Mutant := preload("res://swarm/mutant.gd")
const Posture := preload("res://swarm/mutant_pose.gd")

const NO_CLIPS := {"idle": "", "walk": "", "run": "", "attack": "", "death": "", "hit": ""}
const FOLK_CLIPS := {"idle": "idle", "walk": "walk", "run": "stride", "attack": "attack", "death": "death", "hit": "hit"}

const KINDS := {
	"hog_feral": {"built": "hog", "scale": 1.0, "lift": 0.0, "height": 1.2, "radius": 0.5, "hp": 45.0,
		"speed": 7.0, "walk_speed": 4.0, "run_above": 99.0, "damage": 10, "reach": 1.7,
		"length": 0.7, "windup": 0.42, "rest": 0.6, "clips": NO_CLIPS},
	"hog_tusker": {"built": "hog", "scale": 1.75, "lift": 0.0, "height": 2.1, "radius": 0.85, "hp": 360.0,
		"speed": 6.0, "walk_speed": 4.0, "run_above": 99.0, "damage": 32, "reach": 2.5,
		"length": 0.9, "windup": 0.6, "rest": 1.0, "heavy": true, "clips": NO_CLIPS},
	"hog_walker": {"path": "res://zombie_art/zombie_overalls.scn", "dress": "walker", "scale": 1.0, "lift": 0.0, "height": 1.8, "radius": 0.4,
		"hp": 70.0, "speed": 3.6, "walk_speed": 1.4, "run_above": 2.6, "damage": 14, "reach": 1.65,
		"length": 1.4, "windup": 0.75, "rest": 0.6, "clips": FOLK_CLIPS},
	"hog_squealer": {"path": "res://zombie_art/zombie_green_sweater.scn", "dress": "squealer", "scale": 0.9, "lift": 0.0, "height": 1.6, "radius": 0.36,
		"hp": 45.0, "speed": 5.8, "walk_speed": 2.0, "run_above": 2.6, "damage": 9, "reach": 1.55,
		"length": 1.0, "windup": 0.55, "rest": 0.5, "clips": FOLK_CLIPS},
	"hog_butcher": {"path": "res://zombie_art/zombie_butcher.scn", "dress": "butcher", "scale": 1.15, "lift": 0.0, "height": 2.15, "radius": 0.55,
		"hp": 300.0, "speed": 3.4, "walk_speed": 1.3, "run_above": 99.0, "damage": 36, "reach": 2.2,
		"length": 1.6, "windup": 0.9, "rest": 0.8, "heavy": true, "clips": FOLK_CLIPS},
	# Hogback cavalry: a steed and its rider are two enemies, each with its own health.
	"hog_steed": {"built": "hog", "scale": 1.3, "lift": 0.0, "height": 1.5, "radius": 0.65, "hp": 150.0,
		"speed": 7.6, "walk_speed": 4.5, "run_above": 99.0, "damage": 18, "reach": 2.0,
		"length": 0.8, "windup": 0.5, "rest": 0.9, "clips": NO_CLIPS},
	"hog_warsteed": {"built": "hog", "armour": true, "scale": 1.4, "lift": 0.0, "height": 1.6, "radius": 0.72, "hp": 420.0,
		"speed": 6.6, "walk_speed": 4.0, "run_above": 99.0, "damage": 26, "reach": 2.2,
		"length": 0.85, "windup": 0.55, "rest": 1.0, "heavy": true, "clips": NO_CLIPS},
	"hog_raider": {"path": "res://zombie_art/zombie_overalls.scn", "dress": "raider", "rides": "hog_steed", "scale": 1.0, "lift": 0.0, "height": 1.8, "radius": 0.4,
		"hp": 80.0, "speed": 4.2, "walk_speed": 1.4, "run_above": 2.6, "damage": 16, "reach": 2.4,
		"length": 1.4, "windup": 0.75, "rest": 0.7, "clips": FOLK_CLIPS},
	"hog_lantern": {"path": "res://zombie_art/zombie_green_sweater.scn", "dress": "lantern", "rides": "hog_steed", "scale": 0.95, "lift": 0.0, "height": 1.7, "radius": 0.4,
		"hp": 60.0, "speed": 4.6, "walk_speed": 1.6, "run_above": 2.6, "damage": 12, "reach": 2.4,
		"length": 1.2, "windup": 0.65, "rest": 0.7, "clips": FOLK_CLIPS},
	"hog_boss_rider": {"path": "res://zombie_art/zombie_butcher.scn", "dress": "butcher", "rides": "hog_warsteed", "scale": 1.05, "lift": 0.0, "height": 2.0, "radius": 0.5,
		"hp": 260.0, "speed": 3.4, "walk_speed": 1.3, "run_above": 99.0, "damage": 30, "reach": 2.6,
		"length": 1.5, "windup": 0.85, "rest": 0.9, "heavy": true, "clips": FOLK_CLIPS},
}

static func info(name: String) -> Dictionary:
	var kind: Dictionary = KINDS[name].duplicate()
	kind.id = name
	if kind.get("built", "") == "hog":
		kind.yaw = 0.0    # this model's nose is already forward
	return kind

## Settles which of the family, or which sort of hog, this one is (kind.look, the same everywhere).
static func cast(kind: Dictionary) -> void:
	if not kind.has("look"):
		kind.look = randi()
	var look := int(kind.look)
	if kind.get("built", "") == "hog":
		var sorts: Array = [HogModel.BOAR, HogModel.BOAR, HogModel.SICK, HogModel.SQUEALER, HogModel.BOAR, HogModel.ROTBACK,
			HogModel.SICK, HogModel.SQUEALER, HogModel.WRONG]
		match kind.id:
			"hog_tusker": sorts = [HogModel.TUSKER, HogModel.TUSKER, HogModel.TUSKER, HogModel.MOTHER]
			"hog_steed": sorts = [HogModel.BOAR, HogModel.BOAR, HogModel.SICK, HogModel.ROTBACK]
			"hog_warsteed": sorts = [HogModel.TUSKER]
		kind.sort = sorts[posmod(look, sorts.size())]
		return
	kind.who = Mutant.who(kind.id, posmod(look, 1 << 30))
	kind.path = Mutant.ART % Mutant.CAST[kind.who].body

## The imported bodies bring their own clip table and stride speeds; fit them to the director's names.
static func fit(kind: Dictionary) -> void:
	var clips: Dictionary = kind.clips.duplicate()
	for key in NO_CLIPS:
		if not clips.has(key):
			clips[key] = ""
	var running: bool = float(kind.speed) > float(kind.run_above)
	# Each of them has their own way of walking.
	var walk: String = Mutant.CAST[kind.who].walk if kind.has("who") else "walk"
	if clips.has(walk):
		clips.walk = clips[walk]
	else:
		walk = "walk"
	var gait := "stride" if running else walk
	clips.run = clips.get("stride", "") if running else ""
	var natural := float(kind.get("speeds", {}).get(gait, 0.0))
	if natural > 0.1:
		kind.walk_speed = natural
	kind.clips = clips

## The same call the alien roster answers: which kinds make up wave `number` of `count`.
static func stampede(number: int) -> bool:
	return number > 0 and number % 3 == 0

func wave(number: int, count: int) -> Array:
	var out := []
	var butchers := mini(maxi(0, number - 2), count / 8)
	var tuskers := mini(maxi(0, number - 3), count / 10)
	for i in butchers:
		out.append("hog_butcher")
	for i in tuskers:
		out.append("hog_tusker")
	# Riders from wave 2; each brings its own steed on top of the count. One armoured pair from wave 5.
	for i in mini(maxi(0, number - 1), maxi(1, count / 8)):
		out.append("hog_boss_rider" if number >= 5 and i == 0 else "hog_lantern" if i % 3 == 2 else "hog_raider")
	# Stampedes trade foot soldiers for boars inside the normal wave budget.
	if stampede(number) and out.size() < count:
		out.append("hog_tusker")
		while out.size() < count:
			out.append("hog_squealer" if out.size() % 4 == 0 else "hog_feral")
	var turn := 0
	while out.size() < count:
		out.append(["hog_walker", "hog_feral", "hog_walker", "hog_feral", "hog_squealer" if number > 1 else "hog_walker"][turn % 5])
		turn += 1
	out.shuffle()
	return out

static func build(kind: Dictionary) -> Node3D:
	if kind.get("built", "") != "hog":
		return null
	var hog: Node3D = HogModel.new()
	hog.variant = int(kind.get("sort", HogModel.BOAR))
	hog.saddled = kind.id in ["hog_steed", "hog_warsteed"]
	if kind.get("armour", false):
		var iron := _flat(Color("33180e"), 0.42)
		iron.metallic = 0.75
		var plate := CylinderMesh.new()
		plate.top_radius = 0.5
		plate.bottom_radius = 0.5
		plate.height = 1.0
		plate.radial_segments = 7
		_part(hog, "BrowPlate", plate, iron, Vector3(0, 1.17, -0.95), Vector3(0.3, 0.035, 0.26), Vector3(1.05, 0, 0))
		for d in [-1.0, 1.0]:
			_part(hog, "Flank", plate, iron, Vector3(d * 0.49, 0.84, -0.34), Vector3(0.38, 0.035, 0.46), Vector3(0, 0, PI / 2 + d * 0.2))
			_part(hog, "Haunch", plate, iron, Vector3(d * 0.36, 0.82, 0.52), Vector3(0.26, 0.03, 0.3), Vector3(0, 0, PI / 2 + d * 0.16))
	return hog

# ---------------------------------------------------------------- voices

const DEEP := 0.46     # everything they say is played a little over an octave down

static var _voices := {}
static var _speak_in := 2.0

# A short made sound: "snort", "breath", "cackle", "mutter" or "grunt".
static func _voice(name: String) -> AudioStreamWAV:
	if _voices.has(name):
		return _voices[name]
	var rate := 11025
	var long: float = {"snort": 0.5, "breath": 1.3, "cackle": 1.2, "mutter": 1.5, "grunt": 0.45}[name]
	var rng := RandomNumberGenerator.new()
	rng.seed = name.hash()
	var data := PackedByteArray()
	data.resize(int(long * rate) * 2)
	var phase := 0.0
	var soft := 0.0
	for i in int(long * rate):
		var at := float(i) / rate
		var t := at / long
		var v := 0.0
		var hiss := rng.randf_range(-1.0, 1.0)
		match name:
			"snort":
				soft = lerpf(soft, hiss, 0.3)
				phase += TAU * 58.0 / rate
				v = soft * (0.6 + 0.6 * maxf(0.0, sin(phase))) * pow(maxf(0.0, sin(at / 0.25 * PI)), 2.0) * 1.3
			"breath":
				soft = lerpf(soft, hiss, 0.07)
				var draw := maxf(0.0, sin(t * PI * 2.0))
				v = soft * (draw * 2.4 + maxf(0.0, -sin(t * PI * 2.0)) * 1.5) * (0.75 + 0.25 * sin(at * 71.0))
			"cackle":
				# Ha, ha, ha: each one higher than it should be, and lower than the last.
				var beat := fmod(at, 0.17) / 0.17
				phase += TAU * (330.0 - t * 140.0 + sin(at * 23.0) * 25.0) / rate
				v = clampf(sin(phase) * 1.6 + sin(phase * 2.0) * 0.7 + sin(phase * 3.0) * 0.4, -1.0, 1.0) * maxf(0.0, sin(beat * PI)) * (1.0 - t * 0.5) * 0.6
			"mutter":
				phase += TAU * (105.0 + sin(at * 9.0) * 22.0 + sin(at * 3.7) * 30.0) / rate
				var word := maxf(0.0, sin(at * 17.0 + sin(at * 5.0) * 3.0))
				v = (sin(phase) + sin(phase * (2.5 + sin(at * 11.0))) * 0.55 + hiss * 0.12) * word * 0.5 * sin(t * PI)
			"grunt":
				phase += TAU * lerpf(150.0, 75.0, t) / rate
				v = clampf(sin(phase) * 2.2 + hiss * 0.4, -1.0, 1.0) * sin(t * PI) * 0.75
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 22000.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = rate
	made.data = data
	_voices[name] = made
	return made

## Now and then one of those near you makes itself heard. One at a time, however many there are.
static func chatter(director, delta: float) -> void:
	_speak_in -= delta
	if _speak_in > 0.0:
		return
	_speak_in = randf_range(0.7, 2.2)
	var here: Vector3 = director.game.player.global_position
	var near: Array = director.aliens.filter(func(a): return is_instance_valid(a) and a.alive and a.global_position.distance_squared_to(here) < 45.0 * 45.0)
	if near.is_empty():
		return
	var who: Node3D = near.pick_random()
	var names: Array = ["snort", "grunt", "breath", "snort"]
	if not who.kind.has("built"):
		names = ["mutter", "cackle", "breath", "mutter"]
	var player := AudioStreamPlayer3D.new()
	player.stream = _voice(names.pick_random())
	player.bus = "SFX"
	player.max_distance = 48.0
	player.unit_size = 5.0
	player.volume_db = -3.0
	player.pitch_scale = randf_range(0.72, 1.18) * (0.75 if who.kind.get("heavy", false) else 1.0) * DEEP
	player.autoplay = true
	player.finished.connect(player.queue_free)
	who.add_child(player)
	player.position = Vector3.UP * float(who.kind.height) * 0.8

## Builds every face and hide before the first wave, so none of them costs a stutter mid-fight.
static func prepare(director) -> void:
	for who: String in Mutant.CAST:
		Mutant._face(Mutant.CAST[who].face)
	for sort in range(HogModel.BOAR, HogModel.SQUEALER + 1):
		if not HogModel.cache.has("v%d" % sort):
			HogModel._make(sort)
	for name in ["snort", "breath", "cackle", "mutter", "grunt"]:
		_voice(name)

static var _thuds: AudioStreamWAV
static var _cries: Array = []
static var _cry_after := 0

## A pig's scream: a short one when hit, a long falling one as it dies. Never more than a few a second.
static func squeal(from: Node3D, dying: bool) -> void:
	var now := Time.get_ticks_msec()
	if now < _cry_after and not dying:
		return
	if now < _cry_after - 90:
		return
	_cry_after = now + 180
	if _cries.is_empty():
		for long: float in [0.22, 0.75]:
			var rate := 11025
			var count := int(long * rate)
			var data := PackedByteArray()
			data.resize(count * 2)
			var rng := RandomNumberGenerator.new()
			rng.seed = int(long * 100)
			var phase := 0.0
			for i in count:
				var t := float(i) / count
				var pitch := lerpf(1150.0, 620.0, t * t) + sin(t * long * TAU * 14.0) * 110.0
				phase += TAU * pitch / rate
				var v := clampf(sin(phase) * 1.8 + sin(phase * 2.02) * 0.6, -1.0, 1.0) * 0.55 + rng.randf_range(-0.35, 0.35)
				data.encode_s16(i * 2, int(clampf(v * minf(t * 14.0, 1.0) * (1.0 - t), -1.0, 1.0) * 24000.0))
			var wave := AudioStreamWAV.new()
			wave.format = AudioStreamWAV.FORMAT_16_BITS
			wave.mix_rate = rate
			wave.data = data
			_cries.append(wave)
	var player := AudioStreamPlayer3D.new()
	player.stream = _cries[1 if dying else 0]
	player.bus = "SFX"
	player.max_distance = 60.0
	player.unit_size = 7.0
	player.pitch_scale = randf_range(0.8, 1.2) * DEEP * 0.85      # a big animal's scream, not a bird's
	player.autoplay = true
	player.finished.connect(player.queue_free)
	from.get_parent().add_child(player)
	player.global_position = from.global_position

## Hoofbeats, heard before the steed is seen.
static func hooves(steed: Node3D) -> void:
	if _thuds == null:
		var rate := 11025
		var data := PackedByteArray()
		data.resize(int(rate * 0.56) * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for beat: float in [0.0, 0.11, 0.24]:
			var from := int(beat * rate)
			for i in int(0.09 * rate):
				var t := float(i) / rate
				var v := (sin(TAU * 62.0 * t) * 0.8 + rng.randf_range(-0.3, 0.3)) * exp(-t * 42.0)
				data.encode_s16((from + i) * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
		_thuds = AudioStreamWAV.new()
		_thuds.format = AudioStreamWAV.FORMAT_16_BITS
		_thuds.mix_rate = rate
		_thuds.data = data
		_thuds.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_thuds.loop_end = data.size() / 2
	var player := AudioStreamPlayer3D.new()
	player.name = "Hooves"
	player.stream = _thuds
	player.bus = "SFX"
	player.max_distance = 70.0
	player.unit_size = 9.0
	player.autoplay = true
	steed.add_child(player)

static func _flat(colour: Color, rough := 0.7, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = rough
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = colour
		mat.emission_energy_multiplier = glow
	return mat

static func _part(parent: Node3D, key: String, mesh: Mesh, mat: Material, at: Vector3, size := Vector3.ONE, turn := Vector3.ZERO) -> void:
	var drawn := MeshInstance3D.new()
	drawn.name = key
	drawn.mesh = mesh
	drawn.material_override = mat
	drawn.transform = Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at)
	parent.add_child(drawn)

# An oil lantern swinging from a fist.
static func _lantern(skeleton: Skeleton3D) -> void:
	var hand := skeleton.find_bone("mixamorig_LeftHand")
	if hand < 0:
		return
	var hold := BoneAttachment3D.new()
	hold.bone_name = "mixamorig_LeftHand"
	skeleton.add_child(hold)
	var hung := Node3D.new()
	var rest := skeleton.get_bone_global_rest(hand)
	hung.transform = Transform3D(rest.basis.orthonormalized().inverse(), Vector3(0, 0.07, 0))
	hold.add_child(hung)
	var iron := _flat(Color("17120d"), 0.45)
	var glass := _flat(Color("d97b1f"), 0.3, 1.6)
	var tube := CylinderMesh.new()
	tube.height = 1.0
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.radial_segments = 8
	_part(hung, "Wire", tube, iron, Vector3(0, -0.06, 0), Vector3(0.008, 0.12, 0.008))
	_part(hung, "Cap", tube, iron, Vector3(0, -0.13, 0), Vector3(0.1, 0.03, 0.1))
	_part(hung, "Glass", tube, glass, Vector3(0, -0.19, 0), Vector3(0.07, 0.09, 0.07))
	_part(hung, "Foot", tube, iron, Vector3(0, -0.25, 0), Vector3(0.11, 0.035, 0.11))
	var light := OmniLight3D.new()
	light.position = Vector3(0, -0.19, 0)
	light.light_color = Color("ff9b35")
	light.light_energy = 1.4
	light.omni_range = 6.5
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 15.0
	hung.add_child(light)

## Makes one of the family out of an imported body. Returns the node that holds them in their pose.
static func dress(model: Node3D, kind: Dictionary, alien: Node3D) -> Node:
	Mutant.dress(model, kind.who)
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	var posture := Posture.new()
	posture.alien = alien
	posture.pose = Mutant.CAST[kind.who].pose
	posture.jaw = model.get_meta("jaw", null)
	posture.clock = randf() * 20.0
	found[0].add_child(posture)
	if kind.get("dress", "") == "lantern":
		_lantern(found[0])
	return posture
