extends RefCounted
# A zombie's body, piece by piece: which part a shot struck, what each part can take, and what is left
# when one comes off. A lost limb is really gone: its bone is collapsed on the skeleton (the clips carry
# no scale tracks, so nothing puts it back), raw flesh closes the joint, and the limb itself, cut from
# the same model by tools/zombie_parts.gd, drops where it was.
#
# The zone of a shot is worked out on the shooter's machine, from their own line of sight against the
# bones as they stand in that frame, and travels to the host with the hit. `lost` is a bit mask and goes
# out with every snapshot row, so every machine shows the same body.

const ZONES := ["torso", "head", "larm", "rarm", "lleg", "rleg", "blast"]
const HEAD := 1
const LARM := 2
const RARM := 4
const LLEG := 8
const RLEG := 16
const LAME := 32
const HELMET := 64            # armour gone
const VEST := 128
const BIT := {"head": HEAD, "larm": LARM, "rarm": RARM, "lleg": LLEG, "rleg": RLEG}
# What a part takes before it goes, as a share of the kind's health, and what a hit there costs the body.
const SHARE := {"head": 0.55, "larm": 0.5, "rarm": 0.5, "lleg": 0.6, "rleg": 0.6}
const COST := {"torso": 1.0, "head": 2.6, "larm": 0.45, "rarm": 0.45, "lleg": 0.45, "rleg": 0.45}
const CUTS := {"head": ["head"], "larm": ["larm", "lfore"], "rarm": ["rarm", "rfore"], "lleg": ["lleg", "lshin"], "rleg": ["rleg", "rshin"]}
const BONES := {"head": "Head", "larm": "LeftArm", "lfore": "LeftForeArm", "rarm": "RightArm", "rfore": "RightForeArm",
	"lleg": "LeftUpLeg", "lshin": "LeftLeg", "rleg": "RightUpLeg", "rshin": "RightLeg"}
const LINES := {
	"head": ["Head", "HeadTop_End", 0.17], "torso": ["Hips", "Neck", 0.2],
	"larm": ["LeftArm", "LeftHand", 0.08], "rarm": ["RightArm", "RightHand", 0.08],
	"lleg": ["LeftUpLeg", "LeftFoot", 0.1], "rleg": ["RightUpLeg", "RightFoot", 0.1],
}

static var _kits := {}
static var _flesh: StandardMaterial3D
static var _coats := {}
static var _stump: SphereMesh

var body: Node3D              # the actor
var skeleton: Skeleton3D
var skin: MeshInstance3D
var model_name := ""
var hp := {}
var lost := 0
var worn := {}                # "head"/"torso" -> armour left
var gear := {}                # "head"/"torso" -> its node
var gored := -1

func setup(actor: Node3D, model: Node3D, scene_name: String, health: float, plates: Dictionary) -> void:
	body = actor
	model_name = scene_name
	var found := model.find_children("*", "Skeleton3D", true, false)
	skeleton = found.front() if not found.is_empty() else null
	found = model.find_children("*", "MeshInstance3D", true, false)
	skin = found.front() if not found.is_empty() else null
	for zone in SHARE: hp[zone] = health * float(SHARE[zone])
	worn = plates.duplicate()

func bone(name: String) -> int:
	return skeleton.find_bone("mixamorig_" + name) if skeleton else -1

func at_bone(name: String) -> Vector3:
	var b := bone(name)
	if b < 0: return body.global_position + Vector3.UP
	return skeleton.global_transform * skeleton.get_bone_global_pose(b).origin

func has(mask: int) -> bool:
	return lost & mask != 0

func legs() -> int:
	return int(not has(LLEG)) + int(not has(RLEG))

func arms() -> int:
	return int(not has(LARM)) + int(not has(RARM))

# The part a line of sight from `eye` through `point` meets: the one it passes nearest, allowing for how
# thick each is. A miss between the parts goes to the nearest, since the hull says it was a hit.
func zone_along(eye: Vector3, point: Vector3) -> String:
	if skeleton == null: return "torso"
	var way := (point - eye).normalized()
	var far := eye + way * (eye.distance_to(point) + 1.6)
	var best := "torso"
	var gap := INF
	for zone in LINES:
		if BIT.has(zone) and has(BIT[zone]): continue
		var row: Array = LINES[zone]
		var a := at_bone(row[0])
		var b := at_bone(row[1]) if bone(row[1]) >= 0 else a + (a - at_bone("Neck")).normalized() * 0.2
		var near := Geometry3D.get_closest_points_between_segments(eye, far, a, b)
		var d: float = near[0].distance_to(near[1]) - float(row[2])
		if d < gap:
			gap = d
			best = zone
	return best

# The two limbs nearest a blast.
func nearest_limbs(at: Vector3) -> Array:
	var rows := []
	for zone in ["larm", "rarm", "lleg", "rleg"]:
		if not has(BIT[zone]): rows.append([at_bone(LINES[zone][1]).distance_to(at), zone])
	rows.sort()
	return rows.slice(0, 2).map(func(r): return r[1])

# Which joint a limb comes off at: the same on every machine, from the zombie's number.
func cut_of(zone: String) -> String:
	var ways: Array = CUTS[zone]
	return ways[(int(body.number) * 7 + zone.length() + BIT[zone]) % ways.size()]

# Takes the part off. `fly` is the push it leaves with; Vector3.INF for one already gone (a client
# joining, a zombie that rose without it).
func sever(zone: String, fly: Vector3) -> void:
	if has(BIT[zone]) or skeleton == null: return
	lost |= BIT[zone]
	if zone == "head":
		var face := skeleton.get_node_or_null("Face") as Node3D
		if face: face.visible = false
	var part := cut_of(zone)
	var b := bone(BONES[part])
	if b < 0: return
	var where := skeleton.global_transform * skeleton.get_bone_global_pose(b)
	var up := skeleton.get_bone_parent(b)
	var joint := skeleton.get_bone_pose_position(b)
	skeleton.set_bone_pose_scale(b, Vector3.ONE * 0.001)
	if up >= 0:
		var hold := BoneAttachment3D.new()
		hold.bone_name = skeleton.get_bone_name(up)
		skeleton.add_child(hold)
		var raw := MeshInstance3D.new()
		if _stump == null:
			_stump = SphereMesh.new()
			_stump.radial_segments = 8
			_stump.rings = 4
			_stump.radius = 0.5
			_stump.height = 1.0
		raw.mesh = _stump
		raw.material_override = flesh()
		raw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wide: float = {"head": 0.13, "larm": 0.12, "rarm": 0.12, "lfore": 0.085, "rfore": 0.085, "lleg": 0.17, "rleg": 0.17, "lshin": 0.11, "rshin": 0.11}[part]
		var unit := 1.0 / maxf(0.0001, skeleton.global_basis.get_scale().y / maxf(0.01, body.size))
		raw.scale = Vector3(wide, wide * 0.8, wide) * unit
		raw.position = joint
		hold.add_child(raw)
	if zone == "head" and gear.has("head"): drop_gear("head", fly)
	if fly == Vector3.INF: return
	var piece := piece_of(model_name, part)
	if piece and body.director.has_method("shed"):
		var node := MeshInstance3D.new()
		node.mesh = piece
		node.material_override = skin.get_active_material(0) if skin else null
		body.director.shed(node, where, fly, 0.09 if part != "head" else 0.14)

static func piece_of(model: String, part: String) -> Mesh:
	if not _kits.has(model):
		var path := "res://zombie_art/parts/%s.res" % model
		_kits[model] = load(path).get_meta("parts", {}) if ResourceLoader.exists(path) else {}
	return _kits[model].get(part)

static func flesh() -> StandardMaterial3D:
	if _flesh == null:
		_flesh = StandardMaterial3D.new()
		_flesh.albedo_color = Color(0.34, 0.03, 0.035)
		_flesh.roughness = 0.28
		_flesh.emission_enabled = true
		_flesh.emission = Color(0.05, 0.0, 0.0)
	return _flesh

# Blood on the body itself, in four steps shared by the whole horde.
func bloody(level: int) -> void:
	level = clampi(level, 0, 3)
	if skin == null or level <= gored: return
	gored = level
	if not _coats.has(level):
		var m := ShaderMaterial.new()
		m.shader = preload("res://zombie/wounds.gdshader")
		m.set_shader_parameter("map", preload("res://zombie/art/wounds.png"))
		m.set_shader_parameter("level", [0.66, 0.56, 0.45, 0.34][level])
		_coats[level] = m
	skin.material_overlay = _coats[level]

# ---------------------------------------------------------------- armour

static var _paint := {}
static func metal(color: Color, rough: float, shiny: float) -> StandardMaterial3D:
	if not _paint.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = shiny
		_paint[color] = m
	return _paint[color]

# A riot helmet and vest, or a hard hat and a work harness, hung on the bones.
func dress(look: String) -> void:
	if skeleton == null: return
	var unit := 1.0 / maxf(0.0001, skeleton.global_basis.get_scale().y / maxf(0.01, body.size))
	var riot := look != "works"
	var dark := metal(Color(0.075, 0.085, 0.1), 0.45, 0.25)
	var hat: StandardMaterial3D = dark if riot else metal(Color(0.62, 0.36, 0.04), 0.5, 0.0)
	var head := _hang("Head")
	var shell := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.5
	dome.height = 0.62
	dome.is_hemisphere = true
	dome.radial_segments = 14
	dome.rings = 5
	shell.mesh = dome
	shell.material_override = hat
	head.add_child(shell)
	var box := _head_box()
	shell.position = Vector3(box.get_center().x, box.position.y + box.size.y * 0.52, box.get_center().z)
	shell.scale = Vector3(box.size.x * 1.16, box.size.y * 0.98, box.size.z * 1.16)
	var brim := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.5
	ring.bottom_radius = 0.56
	ring.height = 0.1
	ring.radial_segments = 14
	brim.mesh = ring
	brim.material_override = hat
	brim.position = shell.position
	brim.scale = Vector3(box.size.x * 1.2, box.size.y * 0.7, box.size.z * 1.22)
	head.add_child(brim)
	if riot:
		var visor := MeshInstance3D.new()
		var glass := CylinderMesh.new()
		glass.top_radius = 0.5
		glass.bottom_radius = 0.5
		glass.height = 1.0
		glass.cap_top = false
		glass.cap_bottom = false
		glass.radial_segments = 14
		visor.mesh = glass
		visor.material_override = metal(Color(0.12, 0.15, 0.18), 0.12, 0.6)
		visor.position = Vector3(shell.position.x, box.position.y + box.size.y * 0.42, shell.position.z)
		visor.scale = Vector3(box.size.x * 1.13, box.size.y * 0.24, box.size.z * 1.13)
		head.add_child(visor)
	gear["head"] = head
	var chest := _hang("Spine1")
	var plate := MeshInstance3D.new()
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.42
	barrel.bottom_radius = 0.5
	barrel.height = 1.0
	barrel.radial_segments = 12
	barrel.rings = 1
	plate.mesh = barrel
	plate.material_override = dark if riot else metal(Color(0.5, 0.2, 0.03), 0.8, 0.0)
	plate.scale = Vector3(0.47, 0.42, 0.36) * unit
	plate.position = Vector3(0, 0.03, 0) * unit
	chest.add_child(plate)
	for side in [-1.0, 1.0]:
		var strap := MeshInstance3D.new()
		var pouch := BoxMesh.new()
		strap.mesh = pouch
		strap.material_override = metal(Color(0.03, 0.03, 0.035), 0.8, 0.0) if riot else metal(Color(0.75, 0.75, 0.7), 0.5, 0.0)
		strap.scale = (Vector3(0.11, 0.09, 0.06) if riot else Vector3(0.05, 0.4, 0.37)) * unit
		strap.position = Vector3(0.09 * side, -0.07 if riot else 0.03, 0.18 if riot else 0.0) * unit
		chest.add_child(strap)
	gear["torso"] = chest

# The head's own extents in the head bone's space (the cut-out head is drawn in it).
func _head_box() -> AABB:
	var piece := piece_of(model_name, "head")
	return piece.get_aabb() if piece else AABB(Vector3(-0.1, 0, -0.1), Vector3(0.2, 0.25, 0.2))

func _hang(name: String) -> BoneAttachment3D:
	var hold := BoneAttachment3D.new()
	hold.bone_name = "mixamorig_" + name
	skeleton.add_child(hold)
	return hold

func drop_gear(where: String, fly: Vector3) -> void:
	if not gear.has(where): return
	lost |= HELMET if where == "head" else VEST
	worn.erase(where)
	var node: Node3D = gear[where]
	gear.erase(where)
	if fly != Vector3.INF and body.director.has_method("shed") and node.is_inside_tree():
		var held := Node3D.new()
		var from := node.global_transform
		for child in node.get_children():
			node.remove_child(child)
			held.add_child(child)
		body.director.shed(held, from, fly, 0.1)
	node.queue_free()

# A client brings a body to the state the host reports.
func match_mask(mask: int, fresh: bool) -> void:
	if mask == lost: return
	var fly: Vector3 = Vector3.INF if fresh else Vector3(randf_range(-2, 2), 3.0, randf_range(-2, 2))
	for zone in BIT:
		if mask & BIT[zone] and not has(BIT[zone]): sever(zone, fly)
	if mask & HELMET: drop_gear("head", fly)
	if mask & VEST: drop_gear("torso", fly)
	lost = mask
