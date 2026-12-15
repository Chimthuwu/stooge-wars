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

# Use actual max bone weights and vertical offsets, in mm. Separate steady
# running from startup and landing so one large impact cannot mask weak gait.
func _measure(parts: Dictionary, fps: int, weight: float) -> Array:
	var state := {}
	var motion = parts.anatomy.get_meta("motion")
	var dt := 1.0 / fps
	Fighter.animate(parts, state, Vector3.ZERO, dt, 0.0)
	var peaks := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for tick in 6 * fps:
		var t := tick * dt
		var speed := 0.0 if t < 0.2 or t >= 3.75 else (3.0 if t < 1.2 else 16.0)
		var vy := 7.6 - 15.0 * (t - 2.2) if t >= 2.2 and t < 3.21 else 0.0
		Fighter.animate(parts, state, Vector3(0, vy, -speed), dt)
		var y: float = motion.displacement[0].y * weight * 1000.0
		if t < 0.2:
			peaks[0] = maxf(peaks[0], absf(y))
		elif t > 0.55 and t < 1.2:
			peaks[1] = maxf(peaks[1], absf(y))
		elif t > 1.6 and t < 2.2:
			peaks[2] = maxf(peaks[2], absf(y))
		elif t >= 2.2 and t < 2.35:
			peaks[3] = maxf(peaks[3], -y)
		elif t >= 3.21 and t < 3.4:
			peaks[4] = maxf(peaks[4], -y)
		elif t > 5.8:
			peaks[5] = maxf(peaks[5], motion.displacement[0].length() * weight * 1000.0)
	return peaks

func _extremes(body: int, original: Array) -> void:
	for size in [0, 8]:
		var look := original.duplicate()
		look[24] = size
		look[6] = 9 if size else 1
		for slot in range(37, 48):
			look[slot] = size if slot != 45 else 1
		look[49] = 1
		look[50] = 1
		look[51] = 2 if size else 0
		look[52] = 3 if size else 0
		look[53] = 5 if size else 0
		look[54] = 2 if size else 0
		look[55] = 4 if size else 0
		look[70] = size
		var valid := true
		for top in Fighter.TOPS.size():
			look[16] = top
			look[17] = 8 if top == 11 else top % Fighter.BOTTOMS.size()
			var rig := Node3D.new()
			root.add_child(rig)
			var parts := Fighter.build(rig, look, null, true)
			var arrays: Array = parts.anatomy.mesh.surface_get_arrays(0)
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for i in arrays[Mesh.ARRAY_VERTEX].size():
				var n: Vector3 = arrays[Mesh.ARRAY_NORMAL][i]
				var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
				valid = valid and n.is_finite() and n.length() > 0.98 and at.is_finite()
				valid = valid and absf(weights[4 * i] + weights[4 * i + 1] - 1.0) < 0.0001
			var motion = parts.anatomy.get_meta("motion")
			for fps in [30, 60, 120, 240]:
				var state := {}
				for vy in [0.0, 7.6, -7.5, 0.0]:
					Fighter.animate(parts, state, Vector3(0, vy, -16), 1.0 / fps)
					valid = valid and motion.displacement[0].length() <= motion.tuning[0].w + 0.00001
				Fighter.animate(parts, state, Vector3.ZERO, 1.0 / fps, 0.0)
				valid = valid and not motion.ready and motion.displacement[0] == Vector3.ZERO
			rig.free()
		check("all tops, weights, normals, limits and reset %d size %d" % [body, size], valid)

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
		var valid: bool = mesh.surface_get_array_index_len(0) == standard.surface_get_array_index_len(0) + 2 * (6 * 8 + 4 - 4) * 6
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
				var root_pose := rig.transform
				Fighter.animate(parts, state, rig.basis * Vector3(0, vy, -speed), dt)
				stable = stable and rig.transform == root_pose
				var drop: float = parts.hips.position.y
				stable = stable and drop >= -0.09 and drop <= 0 and parts.hips.basis == Basis.IDENTITY
				stable = stable and is_equal_approx(parts.l_hip.position.y, 0.72 + drop) and is_equal_approx(parts.r_hip.position.y, 0.72 + drop)
				if i == 5 * fps - 1:
					stable = stable and is_zero_approx(drop) and state.air == 0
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
			check("body %d at %d fps drives both regions, settles and keeps both hips aligned through landing" % [body, fps], stable and peaks.min() > 0.0005)
		var minimum := INF
		var maximum := 0.0
		for fps in [30, 60, 120, 240]:
			var mm := _measure(parts, fps, influences[0])
			print("SKIN_MM ", body, " ", fps, " ", mm)
			minimum = minf(minimum, mm[4])
			maximum = maxf(maximum, mm[4])
			check("idle walk run takeoff impact stop %d/%d" % [body, fps], mm[0] < 0.01 and mm[1] > 0.5 and mm[2] > 4.0 and mm[3] > 4.0 and mm[4] > 5.0 and mm[5] < 0.1)
		check("landing peak across frame rates %d" % body, maximum - minimum < 4.0)
		if look.size() > 37:
			_extremes(body, look)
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
