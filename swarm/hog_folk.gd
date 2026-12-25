extends RefCounted
# HOGPOCALYPSE NOW!: who comes out of the swamp. The waves themselves are the Invasion's
# (invasion.gd); this is its roster for Bayou Butchery: feral hogs, the big tuskers, and the family,
# the zombie set's working folk with a pig's head on them.

const HogModel := preload("res://hog_model.gd")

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

## The imported bodies bring their own clip table and stride speeds; fit them to the director's names.
static func fit(kind: Dictionary) -> void:
	var clips: Dictionary = kind.clips.duplicate()
	for key in NO_CLIPS:
		if not clips.has(key):
			clips[key] = ""
	var running: bool = float(kind.speed) > float(kind.run_above)
	var gait := "stride" if running else "walk"
	clips.run = clips.get("stride", "") if running else ""
	var natural := float(kind.get("speeds", {}).get(gait, 0.0))
	if natural > 0.1:
		kind.walk_speed = natural
	kind.clips = clips

## The same call the alien roster answers: which kinds make up wave `number` of `count`.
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
	hog.variant = randi_range(1, 3)
	if kind.get("armour", false):
		var iron := _flat(Color("4a4440"), 0.35)
		iron.metallic = 0.7
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		_part(hog, "BrowPlate", box, iron, Vector3(0, 1.12, -0.92), Vector3(0.5, 0.3, 0.08), Vector3(-0.5, 0, 0))
		for d in [-1.0, 1.0]:
			_part(hog, "Flank", box, iron, Vector3(d * 0.48, 0.86, -0.3), Vector3(0.07, 0.34, 0.62), Vector3(0, 0, d * 0.18))
			_part(hog, "Haunch", box, iron, Vector3(d * 0.4, 0.86, 0.52), Vector3(0.06, 0.3, 0.36), Vector3(0, 0, d * 0.15))
	return hog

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
	player.pitch_scale = randf_range(0.8, 1.25)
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

static var _head := {}

static func _part(parent: Node3D, key: String, mesh: Mesh, mat: Material, at: Vector3, size := Vector3.ONE, turn := Vector3.ZERO) -> void:
	var drawn := MeshInstance3D.new()
	drawn.name = key
	drawn.mesh = mesh
	drawn.material_override = mat
	drawn.transform = Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at)
	parent.add_child(drawn)

# A pig's head, built once (and once diseased), facing +Z as the imported bodies do.
static func _pig_head(sick := false) -> Node3D:
	if _head.is_empty():
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 12
		ball.rings = 7
		var tube := CylinderMesh.new()
		tube.top_radius = 0.5
		tube.bottom_radius = 0.5
		tube.height = 1.0
		tube.radial_segments = 12
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.5
		cone.height = 1.0
		cone.radial_segments = 6
		_head = {"ball": ball, "tube": tube, "cone": cone, "skin": _flat(Color("8f584a"), 0.6), "snout": _flat(Color("74423a"), 0.4),
			"dark": _flat(Color("170b09"), 0.5), "eye": _flat(Color("ffcf1a"), 0.2, 2.4), "tusk": _flat(Color("d8cca4"), 0.35),
			"milky": _flat(Color("9fb385"), 0.2, 1.1), "red": _flat(Color("c01408"), 0.2, 2.0), "raw": _flat(Color("5c0d0b"), 0.25)}
	var key := "sick" if sick else "whole"
	if not _head.has(key):
		_head[key] = _merge_head(sick)
	var head := MeshInstance3D.new()
	head.name = "PigHead"
	head.mesh = _head[key]
	head.visibility_range_end = 120.0
	return head

# Thirteen small shapes in five colours, as one mesh.
static func _merge_head(sick: bool) -> ArrayMesh:
	var head := Node3D.new()
	var h := _head
	_part(head, "Skull", h.ball, h.skin, Vector3(0, 0.02, 0), Vector3(0.36, 0.35, 0.34))
	_part(head, "Jowls", h.ball, h.skin, Vector3(0, -0.08, 0.05), Vector3(0.34, 0.2, 0.3))
	_part(head, "Muzzle", h.tube, h.snout, Vector3(0, -0.035, 0.19), Vector3(0.16, 0.14, 0.14), Vector3(PI / 2, 0, 0))
	for d in [-1.0, 1.0]:
		_part(head, "Nostril", h.ball, h.dark, Vector3(d * 0.035, -0.03, 0.262), Vector3(0.036, 0.05, 0.02))
		var eye: Material = h.eye if not sick else (h.milky if d < 0.0 else h.red)
		_part(head, "Eye", h.ball, eye, Vector3(d * 0.082, 0.055, 0.15), Vector3(0.052 if sick and d < 0.0 else 0.042, 0.04 if sick and d < 0.0 else 0.03, 0.03))
		var torn: bool = sick and d > 0.0
		_part(head, "Ear", h.cone, h.skin, Vector3(d * 0.165, 0.15 if torn else 0.185, -0.02), Vector3(0.13, 0.11 if torn else 0.22, 0.05), Vector3(0.25, 0, -d * (1.1 if torn else 0.65)))
		_part(head, "Tusk", h.cone, h.tusk, Vector3(d * 0.085, -0.075, 0.21), Vector3(0.035, 0.1, 0.035), Vector3(0.2, 0, -d * 0.35))
	if sick:
		# The face opened down one side, and growths over the crown.
		_part(head, "Gash", h.ball, h.raw, Vector3(0.11, 0.0, 0.12), Vector3(0.05, 0.14, 0.07), Vector3(0, 0, 0.5))
		_part(head, "Growth", h.ball, h.raw, Vector3(-0.1, 0.15, 0.06), Vector3(0.09, 0.07, 0.09))
		_part(head, "Growth", h.ball, h.snout, Vector3(-0.15, 0.08, 0.05), Vector3(0.1, 0.1, 0.09))
	var tools := {}
	for drawn: MeshInstance3D in head.get_children():
		var paint: Material = drawn.material_override
		if not tools.has(paint):
			tools[paint] = SurfaceTool.new()
			tools[paint].begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[paint].append_from(drawn.mesh, 0, drawn.transform)
	var whole := ArrayMesh.new()
	for paint in tools:
		tools[paint].commit(whole)
		whole.surface_set_material(whole.get_surface_count() - 1, paint)
	head.free()
	return whole

# The bodies are the dead's; a warm wash takes the grave colour off them.
static var _tinted := {}

static func _warm(model: Node3D) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.get_active_material(i) as BaseMaterial3D
			if paint == null:
				continue
			if not _tinted.has(paint):
				var warm: BaseMaterial3D = paint.duplicate()
				warm.albedo_color = paint.albedo_color * Color(1.0, 0.68, 0.55)
				_tinted[paint] = warm
			mesh.set_surface_override_material(i, _tinted[paint])

## Puts the family face on an imported body. Its bones are Mixamo's.
static func dress(model: Node3D, style: String) -> void:
	_warm(model)
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	var skeleton: Skeleton3D = found[0]
	var bone := skeleton.find_bone("mixamorig_Head")
	if bone < 0:
		return
	var hold := BoneAttachment3D.new()
	hold.bone_name = "mixamorig_Head"
	skeleton.add_child(hold)
	# Undo whatever the importer scaled the skeleton and bone by, then size in metres.
	var up: Node3D = skeleton
	var scaled := skeleton.get_bone_global_rest(bone).basis
	while up != model:
		scaled = up.transform.basis * scaled
		up = up.get_parent()
	var rest := scaled.orthonormalized()
	var head := _pig_head(randf() < 0.5)
	var shrink := 1.0 / maxf(0.0001, scaled.get_scale().x)
	var size := 1.1 if style == "butcher" else 0.92 if style == "walker" else 0.86
	# Upright and forward in the rest pose, sitting where the human head's middle is.
	head.transform = Transform3D(rest.inverse().scaled(Vector3.ONE * shrink * size), rest.inverse() * Vector3(0, 0.11, 0.02) * shrink)
	hold.add_child(head)
	if style == "lantern":
		var glass := _flat(Color("ffb347"), 0.3, 3.0)
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		_part(model, "Lantern", box, glass, Vector3(0.42, 1.25, 0.18), Vector3(0.14, 0.2, 0.14))
		var light := OmniLight3D.new()
		light.position = Vector3(0.42, 1.3, 0.25)
		light.light_color = Color("ff9b35")
		light.light_energy = 1.6
		light.omni_range = 7.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.0
		light.distance_fade_length = 15.0
		model.add_child(light)
