extends RefCounted
# Rig-local spring displacement in metres before the skin weights are applied.
# Rows follow the adult body order. Each region has its own stiffness,
# damping ratio, influence and displacement stop (metres).
const CHEST := [
	Vector4(235, 0.72, 0.90, 0.065), Vector4(255, 0.76, 0.85, 0.060),
	Vector4(205, 0.68, 1.00, 0.068), Vector4(190, 0.71, 1.03, 0.070),
	Vector4(178, 0.73, 1.07, 0.072)]
const GLUTES := [
	Vector4(285, 0.73, 0.91, 0.050), Vector4(310, 0.78, 0.88, 0.047),
	Vector4(255, 0.74, 1.01, 0.053), Vector4(235, 0.70, 1.08, 0.055),
	Vector4(225, 0.76, 1.04, 0.054)]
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
var since_land := 99.0

func _init(parts: Dictionary, look: Array) -> void:
	tuning = [CHEST[look[0] - 5], GLUTES[look[0] - 5]]
	configure(look)
	for key in KEYS:
		rest.append(parts[key].position)
		displacement.append(Vector3.ZERO)
		rate.append(Vector3.ZERO)

func configure(look: Array) -> void:
	influence = look[32] / 8.0
	var base: Vector4 = CHEST[look[0] - 5]
	var gbase: Vector4 = GLUTES[look[0] - 5]
	var mass: float = (look[24] - 4) / 4.0 + (look[37] - 4) * 0.04
	var firm: float = (look[41] - 4) / 4.0
	tuning[0] = Vector4(base.x * (0.94 + 0.17 * firm - 0.12 * mass + 0.075 * (look[42] - 4)),
		clampf(base.y - 0.08 + 0.065 * (look[43] - 4), 0.41, 1.0),
		base.z * (1.0 + 0.18 * mass - 0.14 * firm), base.w)
	# Glutes get their own tuning from the same sliders, weighted toward hips/thighs mass.
	var gmass: float = (look[26] - 4) / 4.0 + (look[27] - 4) / 4.0
	var gfirm: float = (look[41] - 4) / 4.0
	tuning[1] = Vector4(gbase.x * (0.94 + 0.17 * gfirm - 0.12 * gmass + 0.075 * (look[42] - 4)),
		clampf(gbase.y - 0.08 + 0.065 * (look[43] - 4), 0.41, 1.0),
		gbase.z * (1.0 + 0.18 * gmass - 0.14 * gfirm), gbase.w)

func advance(parts: Dictionary, velocity: Vector3, dt: float, detail: float) -> void:
	if influence == 0.0 or detail <= 0.0 or dt <= 0.0 or dt > 0.15 or not velocity.is_finite():
		if ready:
			for i in 4:
				parts[KEYS[i]].position = rest[i]
				displacement[i] = Vector3.ZERO
				rate[i] = Vector3.ZERO
			ready = false
			phase = 0.0
			since_land = 99.0
		return
	var rig: Node3D = parts.torso.get_parent()
	var basis := (rig.global_basis if rig.is_inside_tree() else rig.basis).orthonormalized()
	var frames: Array[Basis] = [basis * parts.torso.basis, basis * parts.hips.basis]
	if not ready:
		previous = velocity
		orientations = frames
		ready = true
	# Apply the net change in momentum once per update. Clipping dv/dt made
	# the same impact eight times weaker at 240 Hz than at 30 Hz.
	var change := (velocity - previous).limit_length(14.0)
	var landing := previous.y < -2.5 and absf(velocity.y) < 1.0
	var accel := (change / dt).limit_length(160.0)
	previous = velocity
	var speed := Vector2(velocity.x, velocity.z).length()
	# Gait force ramps back in over a quarter second after touchdown. Without the ramp it
	# resumes at full strength on the landing frame, and its phase alignment then varies
	# with frame rate, which read as a frame-rate-dependent landing peak.
	since_land = 0.0 if landing else since_land + dt
	var gait := clampf(speed / 8.0, 0.0, 1.0) * (1.0 - smoothstep(1.0, 4.0, absf(velocity.y))) * smoothstep(0.0, 0.25, since_land)
	var frequency := clampf(speed * 2.2, 5.0, 18.0)
	phase = fmod(phase + dt * frequency, TAU)
	var steps := ceili(dt * 120.0)
	var h := dt / steps
	for region in 2:
		var chest := region == 0
		var spec := tuning[region]
		var stiffness := spec.x
		var damping := 2.0 * sqrt(stiffness) * spec.y
		var local := frames[region].transposed() * accel
		var impulse := frames[region].transposed() * change
		var response := spec.z * influence * clampf(detail, 0.0, 1.0)
		var turn := frames[region].transposed() * orientations[region]
		for i in range(region * 2, region * 2 + 2):
			var side := -1.0 if i % 2 == 0 else 1.0
			var stride: float = parts.l_hip.rotation.x - parts.r_hip.rotation.x
			var drive := Vector3(0.25 * stride, side * stride, -0.34 * side * sin(phase))
			var lever := Vector3(rest[i].x, 0.0, -0.18 if chest else 0.13)
			var rotation_lag := ((turn * lever - lever) / dt).limit_length(0.85)
			var force := drive * gait * 5.0 - local * 0.12 + rotation_lag * 5.5
			var x := displacement[i]
			var v := rate[i]
			if chest:
				# The momentum change is a velocity impulse, applied once: spreading it as a
				# force over the frame made the landing peak depend on frame duration (the
				# 30 fps overshoot the check measured), an instantaneous kick does not.
				var kick := Vector3(impulse.x * 0.075, impulse.y * (0.19 if landing else 0.135), impulse.z * 0.08)
				v -= kick.limit_length(1.38) * response
			for tick in steps:
				if chest:
					var angle := phase - (steps - tick - 0.5) * h * frequency
					var footfall := sin(angle * 2.0)
					# Compensate for the spring attenuating fast strides.
					var lift := footfall * (4.0 + 0.061 * frequency * frequency)
					force = Vector3(1.6 * sin(angle), lift + 1.3 * side * stride, -1.6 * footfall) * gait + rotation_lag * 6.0
				v += (force * response - stiffness * x - damping * v) * h
				x += v * h
				# Project against the ribcage/pelvis and remove outward velocity at the stop.
				var allowed := x.limit_length(spec.w)
				allowed.z = minf(allowed.z, INWARD[region]) if chest else maxf(allowed.z, -INWARD[region])
				var normal := (x - allowed).normalized()
				v -= normal * maxf(0.0, v.dot(normal))
				x = allowed
			displacement[i] = x
			rate[i] = v
			parts[KEYS[i]].position = rest[i] + x + (Vector3.ZERO if chest else parts.hips.position)
	orientations = frames
