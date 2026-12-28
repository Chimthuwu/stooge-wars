extends RefCounted
# A single wild hog breaks from the pack. The host commits to a lane when
# the snort begins. Replicas only play the pose and sound from the flags.
const BRACE := 8
const RUSH := 16
const STUN := 32
const MASK := BRACE | RUSH | STUN
const WARNING := 0.95
const SPEED := 19.0
var stage := 0
var left := 0.0
var lane := Vector3.ZERO
var victim := 0
var glow: OmniLight3D

func _change(hog, next: int) -> void:
	stage = next
	if is_instance_valid(glow):
		glow.visible = stage == BRACE or stage == RUSH
	match stage:
		BRACE:
			left = WARNING
			hog.director.charger = hog
			var snort := AudioStreamPlayer3D.new()
			snort.stream = hog.HogFolk._voice("snort")
			snort.pitch_scale = hog.HogFolk.DEEP
			snort.unit_size = 14.0
			snort.max_distance = 45.0
			snort.bus = "SFX"
			snort.finished.connect(snort.queue_free)
			hog.add_child(snort)
			snort.play()
			if hog.director.game.settings.effects > 0 and not is_instance_valid(glow):
				glow = OmniLight3D.new()
				glow.light_color = Color("ff3814")
				glow.omni_range = 3.4
				glow.position = Vector3(0, 0.7, -1.7) * float(hog.kind.scale)
				hog.add_child(glow)
		RUSH:
			left = 0.85
			hog.model.toss()
		STUN:
			left = 1.35
			hog.director.game._play_cue_3d("impact", hog.global_position)
		_:
			hog.model.pitch_bias = 0.0
			hog.model.roll_bias = 0.0

func _pose(hog) -> void:
	if stage == BRACE:
		var tension := clampf(1.0 - left / WARNING, 0.0, 1.0)
		hog.model.pitch_bias = -0.23 * tension
		hog.model.roll_bias = sin(left * 32.0) * 0.04 * tension
		if is_instance_valid(glow):
			glow.light_energy = 1.0 + 4.0 * tension
	elif stage == RUSH:
		hog.model.pitch_bias = -0.12
		hog.model.roll_bias = 0.0
	elif stage == STUN:
		hog.model.roll_bias = 0.34 * smoothstep(0.0, 0.45, left)

func mirror(hog, delta: float) -> void:
	var next: int = hog.net_flags & MASK
	if stage != next:
		_change(hog, next)
	if stage != 0:
		left -= delta
		_pose(hog)

func step(hog, target: Vector3, delta: float) -> bool:
	var inv = hog.director
	if stage == 0:
		if inv.charge_wait > 0.0 or inv.phase != "fight" or hog.mode != "chase" or hog.cooldown > 0.0 or hog.hit_left > 0.0:
			return false
		if not target.is_finite() or hog.far < 6.0 or hog.far > 13.0 or absf(target.y - hog.global_position.y) > 1.2:
			return false
		if not inv.can_see(hog.global_position + Vector3.UP * 0.75, target):
			return false
		start(hog, target, hog.target_id)
	advance(hog, target if victim == hog.target_id else Vector3.INF, delta)
	if stage == 0:
		hog.cooldown = 0.35
	return true

func start(hog, target: Vector3, id: int) -> void:
	lane = target - hog.global_position
	lane.y = 0
	lane = lane.normalized()
	victim = id
	hog.rotation.y = atan2(-lane.x, -lane.z)
	hog.director.charge_wait = 3.1 if hog.director.stampede() else 5.0
	_change(hog, BRACE)

func advance(hog, target: Vector3, delta: float) -> void:
	left -= delta
	if stage == RUSH:
		# No steering or separation during the rush. A real body sweep stops
		# at solid cover, including rails below the initial sight line.
		var before: Vector3 = hog.global_position
		hog.velocity = lane * SPEED + Vector3.UP * (hog.velocity.y - hog.GRAVITY * delta)
		hog.move_and_slide()
		var hit := false
		if target.is_finite():
			var closest := Geometry3D.get_closest_point_to_segment(target, before, hog.global_position)
			hit = closest.distance_to(target) < float(hog.kind.radius) + 0.8
		if hit:
			hog.charge_hit()
			_change(hog, STUN)
		elif left <= 0.0 or hog.is_on_wall():
			_change(hog, STUN)
	else:
		hog.velocity.x = 0.0
		hog.velocity.z = 0.0
		hog.velocity.y -= hog.GRAVITY * delta
		hog.move_and_slide()
		if left <= 0.0:
			if stage == BRACE:
				_change(hog, RUSH)
			else:
				_change(hog, 0)
				hog.think = 0.0
	_pose(hog)
