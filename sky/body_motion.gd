extends RefCounted
# Rig-local spring displacement in metres before the skin weights are applied.
# Rows follow the adult body order. Each region has its own stiffness,
# damping ratio, influence and displacement stop (metres).
const CHEST := [
	Vector4(235, 0.72, 0.90, 0.043), Vector4(255, 0.76, 0.85, 0.040),
	Vector4(205, 0.68, 1.00, 0.046), Vector4(190, 0.71, 1.03, 0.047),
	Vector4(178, 0.73, 1.07, 0.048)]
const GLUTES := [
	Vector4(285, 0.73, 0.91, 0.031), Vector4(310, 0.78, 0.88, 0.029),
	Vector4(255, 0.74, 1.01, 0.033), Vector4(235, 0.70, 1.08, 0.035),
	Vector4(225, 0.76, 1.04, 0.034)]
const KEYS := ["l_bust", "r_bust", "l_glute", "r_glute"]
const INWARD := [0.016, 0.012]
var rest: Array[Vector3] = []
var displacement := PackedVector3Array()
var rate := PackedVector3Array()
var tuning: Array[Vector4]
var influence: float
var previous := Vector3.ZERO
var orientations: Array[Basis] = []
var ready := false
var phase := 0.0

func _init(parts: Dictionary, look: Array) -> void:
	tuning = [CHEST[look[0] - 5], GLUTES[look[0] - 5]]
	influence = look[32] / 8.0
	for key in KEYS:
		rest.append(parts[key].position)
		displacement.append(Vector3.ZERO)
		rate.append(Vector3.ZERO)

func advance(parts: Dictionary, velocity: Vector3, dt: float, detail: float) -> void:
	if influence == 0.0 or detail <= 0.0 or dt <= 0.0 or dt > 0.15 or not velocity.is_finite():
		if ready:
			for i in 4:
				parts[KEYS[i]].position = rest[i]
				displacement[i] = Vector3.ZERO
				rate[i] = Vector3.ZERO
			ready = false
			phase = 0.0
		return
	var rig: Node3D = parts.torso.get_parent()
	var basis := (rig.global_basis if rig.is_inside_tree() else rig.basis).orthonormalized()
	var frames: Array[Basis] = [basis * parts.torso.basis, basis * parts.hips.basis]
	if not ready:
		previous = velocity
		orientations = frames
		ready = true
	var accel := ((velocity - previous) / dt).limit_length(160.0)
	previous = velocity
	var speed := Vector2(velocity.x, velocity.z).length()
	var gait := clampf(speed / 8.0, 0.0, 1.0) * (1.0 - smoothstep(1.0, 4.0, absf(velocity.y)))
	phase = fmod(phase + dt * clampf(speed * 2.2, 5.0, 18.0), TAU)
	var steps := ceili(dt * 120.0)
	var h := dt / steps
	for region in 2:
		var chest := region == 0
		var spec := tuning[region]
		var stiffness := spec.x
		var damping := 2.0 * sqrt(stiffness) * spec.y
		var local := frames[region].transposed() * accel
		var turn := frames[region].transposed() * orientations[region]
		for i in range(region * 2, region * 2 + 2):
			var side := -1.0 if i % 2 == 0 else 1.0
			var stride: float = parts.l_hip.rotation.x - parts.r_hip.rotation.x
			var drive := Vector3(0.14 * sin(phase), sin(phase * 2.0) + 0.16 * side * stride, 0.0)
			if not chest:
				drive = Vector3(0.25 * stride, side * stride, -0.34 * side * sin(phase))
			var lever := Vector3(rest[i].x, 0.0, -0.18 if chest else 0.13)
			var rotation_lag := ((turn * lever - lever) / dt).limit_length(1.4)
			var force := drive * gait * 5.0 - local * (0.18 if chest else 0.12) + rotation_lag * 6.0
			force *= spec.z * influence * clampf(detail, 0.0, 1.0)
			var x := displacement[i]
			var v := rate[i]
			for tick in steps:
				v += (force - stiffness * x - damping * v) * h
				x += v * h
				# Project against the ribcage/pelvis and remove outward velocity at the stop.
				var allowed := x.limit_length(spec.w)
				allowed.z = minf(allowed.z, INWARD[region]) if chest else maxf(allowed.z, -INWARD[region])
				var normal := (x - allowed).normalized()
				v -= normal * maxf(0.0, v.dot(normal))
				x = allowed
			displacement[i] = x
			rate[i] = v
			parts[KEYS[i]].position = rest[i] + x
	orientations = frames
