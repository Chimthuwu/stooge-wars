extends SceneTree
const Fighter = preload("res://fighter.gd")
var passed := 0
var failed := 0

func check(label: String, ok: bool) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for body in range(5, 10):
		var look := Fighter.clean([body, 13, 1, 6, 12, 1, 0])
		look[16] = 11
		look[17] = 8
		look[32] = 8
		var rig := Node3D.new()
		root.add_child(rig)
		var neutral := Fighter.build(rig, look, null)
		var standard: Mesh = neutral.anatomy.mesh
		rig.free()
		rig = Node3D.new()
		root.add_child(rig)
		var parts := Fighter.build(rig, look, null, true)
		var mesh: Mesh = parts.anatomy.mesh
		var data := mesh.surface_get_arrays(0)
		var valid: bool = mesh.surface_get_array_index_len(0) == standard.surface_get_array_index_len(0) + 2 * (4 * 8 + 4 - 4) * 6
		var influences := [0.0, 0.0, 0.0, 0.0]
		for i in data[Mesh.ARRAY_VERTEX].size():
			var n: Vector3 = data[Mesh.ARRAY_NORMAL][i]
			valid = valid and n.is_finite() and n.length() > 0.98
			var joint: int = data[Mesh.ARRAY_BONES][i * 4 + 1]
			if joint >= 10:
				influences[joint - 10] = maxf(influences[joint - 10], data[Mesh.ARRAY_WEIGHTS][i * 4 + 1])
		check("integrated opt-in topology and normals %d" % body, valid)
		var snapshot := look.duplicate()
		var skel: Skeleton3D = parts.anatomy.get_parent()
		var motion = parts.anatomy.get_meta("motion")
		for fps in [30, 60, 120, 240]:
			var state := {}
			var stable := true
			var peaks := [0.0, 0.0, 0.0, 0.0]
			var dt: float = 1.0 / fps
			for i in range(5 * fps):
				var t: float = i * dt
				var speed := 0.0 if t < 0.2 or t >= 3.0 else (2.0 if t < 0.8 else 8.0)
				var vy := 5.0 - (t - 1.3) * 12.0 if t >= 1.3 and t < 2.1 else 0.0
				rig.rotation.y = PI * smoothstep(2.2, 2.6, t)
				parts.torso.rotation.y = 0.12 * sin(t * 7.0) if speed > 0.0 else 0.0
				var pelvis: Transform3D = parts.hips.transform
				Fighter.animate(parts, state, rig.basis * Vector3(0, vy, -speed), dt)
				stable = stable and parts.hips.transform == pelvis
				for k in 4:
					var offset: Vector3 = motion.displacement[k]
					stable = stable and offset.is_finite() and offset.length() <= motion.tuning[k / 2].w + 0.00001
					var delta: Transform3D = skel.get_bone_pose(k + 10) * parts.anatomy.skin.get_bind_pose(k + 10)
					if k < 2:
						delta = (skel.get_bone_pose(1) * parts.anatomy.skin.get_bind_pose(1)).affine_inverse() * delta
					var effect: float = delta.origin.length() * influences[k]
					peaks[k] = maxf(peaks[k], effect)
					if i == 5 * fps - 1:
						stable = stable and effect < 0.0001
			print("Peak skin displacement in metres ", peaks)
			check("body %d at %d fps drives both regions, settles and preserves pelvis" % [body, fps], stable and peaks.min() > 0.0005)
		check("saved shape unchanged", look == snapshot)
		rig.free()
		var covered := true
		for top in 11:
			look[16] = top
			var plain: Mesh
			for enabled in [false, true]:
				rig = Node3D.new()
				root.add_child(rig)
				var rebuilt := Fighter.build(rig, look, null, enabled)
				covered = covered and not rebuilt.anatomy.get_meta("motion").ready
				if enabled:
					covered = covered and rebuilt.anatomy.mesh == plain
				else:
					plain = rebuilt.anatomy.mesh
				rig.free()
		check("all clothed builds omit relief and reset springs", covered)
	print("RESULT body_motion_check passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)
