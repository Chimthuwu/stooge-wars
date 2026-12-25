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
	var turn := 0
	while out.size() < count:
		out.append(["hog_walker", "hog_feral", "hog_walker", "hog_feral", "hog_squealer" if number > 1 else "hog_walker"][turn % 5])
		turn += 1
	out.shuffle()
	return out

static func build(kind: Dictionary) -> Node3D:
	return HogModel.new() if kind.get("built", "") == "hog" else null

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

# A pig's head, built once, facing +Z as the imported bodies do.
static func _pig_head() -> Node3D:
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
			"dark": _flat(Color("170b09"), 0.5), "eye": _flat(Color("ffcf1a"), 0.2, 2.4), "tusk": _flat(Color("d8cca4"), 0.35)}
	var head := Node3D.new()
	head.name = "PigHead"
	var h := _head
	_part(head, "Skull", h.ball, h.skin, Vector3(0, 0.02, 0), Vector3(0.36, 0.35, 0.34))
	_part(head, "Jowls", h.ball, h.skin, Vector3(0, -0.08, 0.05), Vector3(0.34, 0.2, 0.3))
	_part(head, "Muzzle", h.tube, h.snout, Vector3(0, -0.035, 0.19), Vector3(0.16, 0.14, 0.14), Vector3(PI / 2, 0, 0))
	for d in [-1.0, 1.0]:
		_part(head, "Nostril", h.ball, h.dark, Vector3(d * 0.035, -0.03, 0.262), Vector3(0.036, 0.05, 0.02))
		_part(head, "Eye", h.ball, h.eye, Vector3(d * 0.082, 0.055, 0.15), Vector3(0.042, 0.03, 0.03))
		_part(head, "Ear", h.cone, h.skin, Vector3(d * 0.165, 0.185, -0.02), Vector3(0.13, 0.22, 0.05), Vector3(0.25, 0, -d * 0.65))
		_part(head, "Tusk", h.cone, h.tusk, Vector3(d * 0.085, -0.075, 0.21), Vector3(0.035, 0.1, 0.035), Vector3(0.2, 0, -d * 0.35))
	return head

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
	var head := _pig_head()
	var shrink := 1.0 / maxf(0.0001, scaled.get_scale().x)
	var size := 1.1 if style == "butcher" else 0.92 if style == "walker" else 0.86
	# Upright and forward in the rest pose, sitting where the human head's middle is.
	head.transform = Transform3D(rest.inverse().scaled(Vector3.ONE * shrink * size), rest.inverse() * Vector3(0, 0.11, 0.02) * shrink)
	hold.add_child(head)
