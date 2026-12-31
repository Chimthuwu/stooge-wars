extends Node3D
# The owner's raptor and T. rex (art/dino, from DinoMadness). Their files hold a skeleton and no clips, so
# the walk, the run, the bite and the fall are worked out here, bone by bone. They look along +z.

const LOOKS := {
	"raptor": {"file": "raptor", "hip": 1.05, "stride": 2.5, "tail": 10},
	"trex": {"file": "trex", "hip": 3.8, "stride": 6.4, "tail": 9},
}
static var skins := {}

var spec: Dictionary
var bones: Skeleton3D
var rest := {}                   # name -> [index, rest basis in its parent, the parent's own rest basis]
var root_rest := Vector3.ZERO
var gait := 0.0
var moving := 0.0
var biting := 0.0
var fallen := -1.0
var clock := 0.0
var last := Vector3.INF

static func skin(file: String, part: String) -> StandardMaterial3D:
	var key := file + part
	if not skins.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_texture = load("res://art/dino/%s_%s_colour.jpg" % [file, part])
		made.normal_enabled = true
		made.normal_texture = load("res://art/dino/%s_%s_normal.jpg" % [file, part])
		made.roughness = 0.62
		made.metallic_specular = 0.35
		skins[key] = made
	return skins[key]

func setup(which: String) -> void:
	spec = LOOKS[which]
	var model: Node3D = load("res://art/dino/%s.fbx" % spec.file).instantiate()
	add_child(model)
	bones = model.find_children("*", "Skeleton3D", true, false)[0]
	var tall: float = spec.hip
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var level := int(String(mesh.name).right(1))
		if level == 0:
			mesh.queue_free()      # sixty thousand triangles each: the next one down is plenty in a crowd
			continue
		mesh.set_surface_override_material(0, skin(spec.file, "body"))
		if mesh.mesh.get_surface_count() > 1: mesh.set_surface_override_material(1, skin(spec.file, "head"))
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.extra_cull_margin = tall
		if level == 1: mesh.visibility_range_end = 26.0 + tall * 6.0
		else:
			mesh.visibility_range_begin = 26.0 + tall * 6.0
			mesh.visibility_range_end = 320.0
	for i in bones.get_bone_count():
		var parent := bones.get_bone_parent(i)
		var over := bones.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis()
		rest[bones.get_bone_name(i)] = [i, bones.get_bone_rest(i).basis.orthonormalized(), over]
	root_rest = bones.get_bone_rest(int(rest["Hips"][0])).origin
	clock = randf() * 9.0

# Turns a bone about the animal's own axes: x nods, y turns, z rolls.
func _turn(bone: String, x: float, y := 0.0, z := 0.0) -> void:
	var r: Array = rest.get(bone, [])
	if r.is_empty(): return
	var by := Basis.from_euler(Vector3(x, y, z))
	var over: Basis = r[2]
	bones.set_bone_pose_rotation(r[0], ((over.inverse() * by * over) * (r[1] as Basis)).get_rotation_quaternion())

func bite() -> void: biting = 1.0
func die() -> void: fallen = 0.0

func _process(delta: float) -> void:
	if bones == null: return
	clock += delta
	var here := global_position
	if last == Vector3.INF or last.distance_to(here) > 4.0: last = here
	var gone := Vector2(here.x - last.x, here.z - last.z).length()
	last = here
	var size := scale.x
	var speed := gone / maxf(delta, 0.001) / size
	var quick := clampf(speed / (float(spec.hip) * 6.5), 0.0, 1.0)      # 0 walking, 1 flat out
	moving = move_toward(moving, clampf(speed / (float(spec.hip) * 0.6), 0.0, 1.0), delta * 4.0)
	gait += gone / size / (float(spec.stride) * lerpf(0.8, 1.35, quick)) * TAU
	biting = maxf(0.0, biting - delta * 1.9)
	if fallen >= 0.0: fallen = minf(1.0, fallen + delta * 1.3)
	var down := smoothstep(0.0, 1.0, maxf(fallen, 0.0))
	var live := 1.0 - down
	var swing := lerpf(0.36, 0.72, quick) * moving * live
	var i := 0
	for side in ["L", "R"]:
		var p := gait + PI * i
		var s := sin(p)
		# The foot is off the ground while the thigh comes forward.
		var lift := maxf(0.0, cos(p)) * moving * live
		var thigh := -s * swing - lift * 0.18 - down * 0.7
		var shin := lift * lerpf(0.55, 1.0, quick) + down * 0.8
		var foot := -lift * lerpf(0.35, 0.7, quick) + maxf(0.0, -s) * swing * 0.35 - down * 0.5
		_turn("Thigh." + side, thigh)
		_turn("Shin." + side, shin)
		_turn("Foot." + side, foot)
		_turn("Toes." + side, -(thigh + shin + foot) + lift * 0.7 if fallen < 0.0 else 0.6)
		_turn("UpperArm." + side, -0.25 + 0.12 * sin(p + PI) * moving, 0, 0)
		_turn("Forearm." + side, -0.3 + 0.08 * sin(clock * 1.7 + i))
		i += 1
	var bob := cos(gait * 2.0) * 0.035 * float(spec.hip) * moving * live
	var hips: Array = rest["Hips"]
	bones.set_bone_pose_position(hips[0], root_rest + Vector3(sin(gait) * 0.03 * float(spec.hip) * moving * live, bob - down * float(spec.hip) * 0.72, 0))
	var sway := sin(gait) * 0.07 * moving * live
	var breath := sin(clock * 1.6) * 0.012 * live
	_turn("Hips", 0.05 * quick, sway, sway * 0.5 + down * 1.25)
	for k in range(1, 5): _turn("Spine%d" % k, breath, -sway * 0.45)
	# The head stays level over all that, looks about when nothing is going on, and goes in for the bite.
	var look := sin(clock * 0.55) * 0.22 * (1.0 - moving) * live + sin(clock * 0.23 + 2.0) * 0.06
	var lunge := sin(clampf(biting, 0.0, 1.0) * PI)
	for k in range(1, 5): _turn("Neck%d" % k, lunge * 0.17 - 0.04 * quick - bob * 0.05 + down * 0.1, look * 0.5 - sway * 0.2)
	_turn("Head", -lunge * 0.25 + 0.05 * quick, look * 0.5)
	_turn("Jaw", 0.05 + 0.05 * sin(clock * 1.6) * live + 0.12 * quick + 0.62 * smoothstep(0.25, 0.6, biting) + down * 0.25)
	var many: int = spec.tail
	for k in range(1, many + 1):
		var t := float(k) / many
		_turn("Tail%d" % k, 0.02 * sin(clock * 1.1 - k * 0.5) + down * 0.02, sin(gait - k * 0.55) * 0.10 * moving * live + sin(clock * 0.8 - k * 0.42) * 0.045 * t * live)
