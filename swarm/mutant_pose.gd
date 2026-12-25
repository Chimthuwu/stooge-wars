extends SkeletonModifier3D
# How one of the family carries themselves, laid over whatever clip is playing: the hunch and the
# long arms, breathing, the twitch of a head, a spasm, the reach before a blow, being hit, and sitting
# astride a hog. It moves bones only; where they are and what can be shot are the game's own.

const BONE := "mixamorig_"
const NEAR := 34.0     # metres from the camera past which only the standing shape is kept up

var alien              # InvasionAlien
var pose: Dictionary = {}
var jaw: Node3D
var clock := 0.0
var struck := 0.0
var jerk := Vector3.ZERO     # the head's twitch, decaying
var next_jerk := 1.0
var fit := 0.0               # a spasm, running
var next_fit := 3.0
var fade := 1.0              # the standing shape lets go as it dies, and the death clip takes over
var _bones := {}
var _above := {}              # each bone's parent as it stands at rest: close enough to turn it by

func _bone(skeleton: Skeleton3D, name: String) -> int:
	if not _bones.has(name):
		_bones[name] = skeleton.find_bone(BONE + name)
	return _bones[name]

# Turns a bone about the body's own axes, on top of the clip.
func _turn(skeleton: Skeleton3D, name: String, by: Vector3) -> void:
	var at := _bone(skeleton, name)
	if at < 0 or by.is_zero_approx():
		return
	if not _above.has(at):
		# Asking for the posed parent would have the skeleton work itself out again for every bone turned.
		var above := skeleton.get_bone_parent(at)
		var held := skeleton.get_bone_global_rest(above).basis if above >= 0 else Basis.IDENTITY
		_above[at] = held.orthonormalized().get_rotation_quaternion()
	var parent: Quaternion = _above[at]
	var local := parent.inverse() * Quaternion.from_euler(by) * parent
	skeleton.set_bone_pose_rotation(at, local * skeleton.get_bone_pose_rotation(at))

func _sit(skeleton: Skeleton3D, name: String, by: Vector3) -> void:
	var at := _bone(skeleton, name)
	if at < 0:
		return
	skeleton.set_bone_pose_rotation(at, skeleton.get_bone_rest(at).basis.get_rotation_quaternion())
	_turn(skeleton, name, by)

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or alien == null or not is_instance_valid(alien):
		return
	for name: String in pose.get("stretch", {}):
		var at := _bone(skeleton, name)
		if at >= 0:
			skeleton.set_bone_pose_position(at, skeleton.get_bone_pose_position(at) * float(pose.stretch[name]))
	clock += delta
	struck = maxf(0.0, struck - delta)
	var camera := skeleton.get_viewport().get_camera_3d()
	var close: bool = camera == null or camera.global_position.distance_squared_to(alien.global_position) < NEAR * NEAR
	var alive: bool = alien.alive
	var moving := clampf(Vector2(alien.velocity.x, alien.velocity.z).length() / 3.0, 0.0, 1.0) if alive else 0.0
	var turns: Dictionary = pose.get("turn", {})
	var upright := 1.0
	if pose.has("rear_up") and alive and alien.far < 4.5:
		upright = clampf((alien.far - 2.2) / 2.3, 0.15, 1.0)     # it straightens up as it gets to you
	if not alive:
		fade = maxf(0.0, fade - delta * 3.0)
	for name: String in turns:
		var by: Vector3 = turns[name]
		_turn(skeleton, name, by * upright * fade)
	if not alive:
		return
	if alien.mounted:
		_sit(skeleton, "LeftUpLeg", Vector3(-1.32, 0, 0.82))
		_sit(skeleton, "RightUpLeg", Vector3(-1.32, 0, -0.82))
		_sit(skeleton, "LeftLeg", Vector3(1.45, 0, -0.42))
		_sit(skeleton, "RightLeg", Vector3(1.45, 0, 0.42))
		var rock := sin(alien.ride_stride * 2.0) * 0.11 if alien.ride_stride > 0.0 else 0.0
		_turn(skeleton, "Spine", Vector3(0.04 + rock, 0, 0))
		if alien.mode != "attack":
			_turn(skeleton, "LeftArm", Vector3(-0.55 - rock, 0, -0.16))
			_turn(skeleton, "RightArm", Vector3(-0.55 - rock, 0, 0.16))
	if not close:
		return
	if camera != null and camera.global_position.distance_squared_to(alien.global_position) > 18.0 * 18.0 and alien.mode != "attack" and struck <= 0.0:
		return             # further off, the stance is enough
	# Forward into the chase.
	_turn(skeleton, "Spine", Vector3(float(pose.get("lean", 0.1)) * moving, 0, 0))
	var slow := 1.0 - moving
	var breath := sin(clock * 2.1 + sin(clock * 0.7) * 1.6) * 0.05 * float(pose.get("breathe", 1.0))
	_turn(skeleton, "Spine1", Vector3(breath * (0.4 + slow), 0, sin(clock * 0.83) * 0.045 * slow))
	if pose.has("limp") and moving > 0.1:
		var step := sin(clock * 6.4)
		_turn(skeleton, "Hips", Vector3(0, 0, maxf(0.0, step) * float(pose.limp)))
		_turn(skeleton, "Spine", Vector3(0, 0, -maxf(0.0, step) * float(pose.limp) * 1.4))
	if pose.has("erratic") and moving > 0.1:
		var wild: float = float(pose.erratic) * moving
		_turn(skeleton, "Spine1", Vector3(sin(clock * 9.0) * 0.16, sin(clock * 5.3) * 0.22, 0) * wild)
		_turn(skeleton, "LeftArm", Vector3(sin(clock * 11.0) * 0.6, 0, sin(clock * 7.0) * 0.3) * wild)
		_turn(skeleton, "RightArm", Vector3(sin(clock * 13.0 + 2.0) * 0.45, 0, 0) * wild)
	# The head will not stay still, and then it stays far too still.
	next_jerk -= delta
	if next_jerk <= 0.0:
		next_jerk = randf_range(0.5, 2.8)
		jerk = Vector3(randf_range(-0.2, 0.2), randf_range(-0.45, 0.45), randf_range(-0.55, 0.55)) * float(pose.get("twitch", 0.35))
	jerk = jerk.lerp(Vector3.ZERO, clampf(delta * 2.2, 0.0, 1.0))
	_turn(skeleton, "Neck", jerk)
	if pose.has("scan"):
		_turn(skeleton, "Neck", Vector3(0, sin(clock * 0.55) * 0.55 * slow, 0))
	next_fit -= delta
	if next_fit <= 0.0:
		next_fit = randf_range(3.0, 8.0) / maxf(0.3, float(pose.get("spasm", 0.3)))
		fit = 0.45
	if fit > 0.0:
		fit = maxf(0.0, fit - delta)
		var shake := sin(clock * 34.0) * fit * float(pose.get("spasm", 0.3))
		_turn(skeleton, "Spine1", Vector3(shake * 0.5, shake * 0.3, 0))
		_turn(skeleton, "RightArm", Vector3(shake * 1.2, 0, shake))
	# The blow: it rears back to show you, then throws itself at you.
	if alien.mode == "attack":
		var spent: float = float(alien.kind.length) - alien.attack_left
		var wind: float = float(alien.kind.windup)
		var swing := -sin(PI * clampf(spent / wind, 0.0, 1.0) * 0.5) if spent < wind else lerpf(1.0, 0.0, clampf((spent - wind) / 0.4, 0.0, 1.0))
		_turn(skeleton, "Spine", Vector3(swing * 0.34, 0, 0))
		_turn(skeleton, "Neck", Vector3(-swing * 0.26, 0, 0))
		if spent < wind:
			_turn(skeleton, "LeftArm", Vector3(swing * 1.1, 0, -swing * 0.4))
			_turn(skeleton, "RightArm", Vector3(swing * 1.1, 0, swing * 0.4))
	if struck > 0.0:
		var hurt := sin(struck / 0.3 * PI)
		_turn(skeleton, "Spine1", Vector3(-0.34 * hurt, sin(clock * 40.0) * 0.2 * hurt, 0))
		_turn(skeleton, "Neck", Vector3(-0.5 * hurt, 0, 0.3 * hurt))
	if jaw != null and is_instance_valid(jaw):
		var gape: float = 0.34 if alien.mode == "attack" else 0.06 + absf(sin(clock * (7.5 if moving > 0.5 else 1.3))) * (0.16 if moving > 0.5 else 0.07)
		if struck > 0.0:
			gape = 0.45
		jaw.rotation.x = lerpf(jaw.rotation.x, gape, clampf(delta * 14.0, 0.0, 1.0))
		jaw.rotation.z = sin(clock * 0.9) * 0.05
