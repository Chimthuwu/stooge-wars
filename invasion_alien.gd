class_name InvasionAlien
extends CharacterBody3D
# One alien of the Invasion mode. A capsule on the ground for movement and hits, an imported skeletal
# model for looks. Guns find it through `civilian_hurt` and `alive`, the same hook the people of the
# maps use, so every hitscan gun, flak pellet and bot bolt already works on it (game.gd `_is_enemy`).

const HogFolk := preload("res://swarm/hog_folk.gd")
const Pursuit := preload("res://swarm/pursuit.gd")
const HogCharge := preload("res://swarm/hog_charge.gd")
var charge: HogCharge

const GRAVITY := 26.0
const LAYER := 1 << 17     # shot at by every gun; the ground (bit 1) and other aliens stop it

var kind: Dictionary
var director
var alive := true
var health := 50.0
var model: Node3D
var anim: AnimationPlayer
var clip := ""
var mode := "chase"         # chase, attack, dead
var attack_left := 0.0
var attack_hit := false
var cooldown := 0.0
var hit_left := 0.0
var think := randf() * 0.3
var route_to := Vector3.INF # the next node on the way, or INF when it can see the player
var speed := 5.0
const SADDLE := 1.05      # how far above its steed's feet a rider stands
const Blood = preload("res://swarm/blood.gd")
const BACK := 1.42        # where a rider's hips go, over a hog of scale 1
var hurt_taken := 0.0     # what this machine has seen done to it, for how bloody it is drawn
var spurt_after := 0
var drip_in := 0.5
var posture: Node         # swarm/mutant_pose.gd, on one of the bayou's family
var seat := 1.85          # how high above the steed's feet this rider sits
var ride_stride := 0.0
var mount: InvasionAlien  # the steed this one rides, while both live
var mounted := false
var idle_since := 0.0     # time coasted since the last full step
var far := 0.0            # flat metres to whoever it is after, from the last step
var hull: CollisionShape3D
var progress_origin := Vector3.INF
var stalled_time := 0.0
var stuck := 0.0
var closest := INF        # the nearest it has got to its mark, and how long since it last did better
var no_gain := 0.0
var last_spot := Vector3.INF
var clean := 0.0
var motion_time := 0.0
var flank := randf_range(-1.0, 1.0)   # which side of its mark this one drifts to, so no queue forms
var ledge_tries := 0                  # wedged hops since it last moved freely, before it vaults off
var airborne := false
var fall_peak := INF                  # the highest point of the current fall, for the landing

# Online co-op. The host thinks for the alien; a client only copies where it is.
var net_id := 0             # the id the host gave it (0 offline and on the host before sending)
var target_id := 0          # which player it chases: 0 is this machine's own player (host only)
var lock_id := 0            # which player the drone's beam lock is on (host, ranged kinds)
var net_pos := Vector3.ZERO
var net_yaw := 0.0
var net_flags := 0          # 1 attacking, 2 dying
var net_seen := 1.0         # seconds of grace before a missed bundle removes the alien

func setup(config: Dictionary, boss_of: InvasionDirector, at: Vector3, scale_hp: float, scale_speed: float) -> void:
	kind = config.duplicate()
	if str(kind.get("id", "")).begins_with("hog_"):
		HogFolk.cast(kind)
		if kind.id in ["hog_feral", "hog_tusker"]:
			charge = HogCharge.new()
	director = boss_of
	health = float(kind.hp) * scale_hp
	# No two of the pack move at exactly the same pace: the group spreads as it comes.
	speed = float(kind.speed) * scale_speed * randf_range(0.9, 1.1)
	collision_layer = LAYER
	# The ground only: enemies keep off each other by a gentle push (director.separation), which a
	# crowd can afford and colliding bodies cannot.
	collision_mask = 1
	max_slides = 3
	floor_max_angle = deg_to_rad(50)
	var shape := CapsuleShape3D.new()
	shape.radius = float(kind.radius)
	shape.height = float(kind.height)
	hull = CollisionShape3D.new()
	hull.shape = shape
	hull.position.y = float(kind.height) * 0.5
	add_child(hull)
	model = HogFolk.build(kind)
	if model == null:
		model = (load(kind.path) as PackedScene).instantiate()
	if model.has_meta("motion"):
		kind.merge(model.get_meta("motion"), true)
	if kind.has("dress"):
		HogFolk.fit(kind)
	model.scale = Vector3.ONE * float(kind.scale)
	model.position.y = float(kind.lift)
	model.rotation.y = float(kind.get("yaw", PI))   # the models face +Z, the body forward is -Z
	add_child(model)
	if kind.has("dress"):
		posture = HogFolk.dress(model, kind, self)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.visibility_range_end == 0.0:     # a hog's moving parts already stop where its still mesh takes over
			mesh.visibility_range_end = 150.0
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var players := model.find_children("*","AnimationPlayer",true,false)
	anim = players.front() if not players.is_empty() else null
	if anim:
		for key in ["idle", "walk", "run"]:
			var name: String = kind.clips.get(key, "")
			if not name.is_empty() and anim.has_animation(name):
				anim.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	position = at
	if kind.get("built", "") == "hog" and kind.id in ["hog_steed", "hog_warsteed"]:
		HogFolk.hooves(self)
	_play("idle")

## Puts a rider in the saddle. The two keep their own health and hulls.
func ride(steed: InvasionAlien) -> void:
	mount = steed
	add_collision_exception_with(steed)
	steed.add_collision_exception_with(self)
	seat = BACK * float(steed.kind.scale)
	set_mounted(true)

# In the saddle only the rider's upper body can be hit: the rest is behind the steed.
func set_mounted(on: bool) -> void:
	if mounted == on:
		return
	mounted = on
	var shape := hull.shape as CapsuleShape3D
	var tall := float(kind.height)
	shape.radius = 0.36 if on else float(kind.radius)
	shape.height = 0.95 if on else tall
	hull.position.y = seat - SADDLE + 0.45 if on else tall * 0.5
	if posture != null:
		_seat()
	clip = ""

# Down into the saddle, and back to their own feet.
func _seat() -> void:
	var hips := float(model.get_meta("hips", 0.9)) * float(kind.scale)
	if mounted:
		var bob := 0.0
		if is_instance_valid(mount) and mount.model != null and mount.kind.has("built"):
			bob = mount.model.position.y
			ride_stride = mount.model.stride if mount.velocity.length_squared() > 1.0 else 0.0
		else:
			ride_stride = ride_stride + 0.15 if velocity.length_squared() > 1.0 else 0.0
		model.position = Vector3(0.0, seat - SADDLE - hips + bob + 0.06, 0.2)
	else:
		model.position = Vector3(0.0, float(kind.lift), 0.0)

# The steed does the walking; the rider only swings at whoever it passes.
func _ride(delta: float) -> void:
	global_position = mount.global_position + Vector3.UP * SADDLE
	rotation.y = mount.rotation.y
	velocity = mount.velocity
	if posture != null:
		_seat()
	cooldown = maxf(0.0, cooldown - delta)
	hit_left = maxf(0.0, hit_left - delta)
	var target: Vector3 = director.target_point_for(self)
	var to_target := target - mount.global_position if target != Vector3.INF else Vector3.INF
	var near: bool = target != Vector3.INF and Vector2(to_target.x, to_target.z).length() <= float(kind.reach) and absf(to_target.y) < 2.6
	if mode == "attack":
		attack_left -= delta
		if not attack_hit and attack_left <= float(kind.length) - float(kind.windup):
			attack_hit = true
			if near:
				director.hit_player(self, int(kind.damage))
		if attack_left <= 0.0:
			mode = "chase"
			cooldown = float(kind.rest)
		return
	if near and cooldown <= 0.0 and hit_left <= 0.0 and director.can_see(global_position + Vector3.UP * 1.3, target):
		mode = "attack"
		attack_hit = false
		attack_left = float(kind.length)
		clip = ""
		_play("attack", 1.0, 0.1)
		return
	_play("idle")

# Thrown: the steed is dead and the rider carries on, on foot.
func _dismount() -> void:
	set_mounted(false)
	mount = null
	mode = "chase"
	velocity = Vector3(randf_range(-3.0, 3.0), 5.0, randf_range(-3.0, 3.0))
	think = 0.0

func _play(key: String, rate: float = 1.0, blend: float = 0.2) -> void:
	if anim == null:
		return
	var name: String = kind.clips.get(key, "")
	if name.is_empty() or not anim.has_animation(name):
		return
	if clip != name:
		clip = name
		anim.play(name, blend)
	anim.speed_scale = rate

func civilian_hurt(amount: float, _origin: Vector3, head: bool = false) -> void:
	if not alive:
		return
	_recoil(health <= amount, _origin, amount)
	# A client does not own the aliens' health: its shot is told to the host, and the
	# hitmarker it saw was drawn by the gun. The host's copy here is the real one.
	if director != null and director.game.mp.connected() and not director.game.mp.authority():
		director.client_hit(self, amount, head)
		return
	if charge and charge.stage == HogCharge.STUN:
		amount *= 1.5
	health -= amount * (2.0 if head else 1.0)
	director.note_hit(self, head)
	if health <= 0.0:
		_die()
		return
	if kind.clips.get("hit", "") != "" and mode != "attack" and hit_left <= 0.0:
		hit_left = 0.35
		clip = ""
		_play("hit", 1.0, 0.05)

# What being shot looks and sounds like, on whoever fired.
func _recoil(killing: bool, at := Vector3.INF, amount := 0.0) -> void:
	_bleed_from(at, amount)
	if model.has_method("flinch"):
		model.flinch()
	if posture != null:
		posture.struck = 0.3
	if not killing and str(kind.id).begins_with("hog_"):
		HogFolk.squeal(self, false)

# Everything in the invasion is flesh: aliens and the family alike bleed where they are hit, and it
# shows on them after.
func _gore():
	if director == null or director.game.riding == null:
		return null
	var gore = director.game.riding.gore
	return gore if gore != null and gore.is_inside_tree() else null

func _away() -> Vector3:
	var away: Vector3 = global_position - director.game.player.global_position
	away.y = 0.0
	return away.normalized() if away.length() > 0.1 else -global_basis.z

func _bleed_from(at: Vector3, amount: float) -> void:
	var gore = _gore()
	if gore == null:
		return
	hurt_taken += amount
	var share := hurt_taken / maxf(1.0, float(kind.hp))
	Blood.wet(model, 3 if share > 0.6 else 2 if share > 0.3 else 1)
	# A beam bites many times a second: it need not spurt for every one.
	var now := Time.get_ticks_msec()
	if now < spurt_after:
		return
	spurt_after = now + 70
	var tall: float = float(kind.height)
	# A blast reports where it went off, not where it struck.
	if at == Vector3.INF or Vector2(at.x - global_position.x, at.z - global_position.z).length() > 1.6:
		at = global_position + Vector3.UP * tall * 0.55
	at.y = clampf(at.y, global_position.y + tall * 0.2, global_position.y + tall)
	gore.maul(at, _away(), maxf(amount, 8.0))

func _torn_open() -> void:
	var gore = _gore()
	if gore == null:
		return
	Blood.wet(model, 3)
	gore.butcher(global_position + Vector3.UP * float(kind.height) * 0.5, _away())

# Badly hurt, it leaves a trail.
func _drip(delta: float) -> void:
	if hurt_taken < float(kind.hp) * 0.35:
		return
	drip_in -= delta * (0.4 + Vector2(velocity.x, velocity.z).length() * 0.35)
	if drip_in > 0.0:
		return
	drip_in = 0.5
	var gore = _gore()
	if gore != null and global_position.distance_squared_to(director.game.player.global_position) < 45.0 * 45.0:
		gore.drip(global_position + Vector3.UP * 0.6, 0.7)

func _die() -> void:
	_torn_open()
	if str(kind.id).begins_with("hog_"):
		HogFolk.squeal(self, true)
	alive = false
	mode = "dead"
	collision_layer = 0
	collision_mask = 1
	velocity = Vector3.ZERO
	set_mounted(false)    # a dead rider drops off
	mount = null
	clip = ""
	_play("death", 1.7 if posture != null else 1.0, 0.08)
	_topple()
	director.note_death(self)
	clean = 4.0 if not kind.clips.death.is_empty() else 1.8
	if anim and kind.clips.get("death", "") != "" and anim.has_animation(kind.clips.death):
		clean += anim.get_animation(kind.clips.death).length

## One physics step, called by the director only while the match is running.
func step(delta: float) -> void:
	if mode == "dead":
		decay_dead(delta)
		return
	if mounted:
		if is_instance_valid(mount) and mount.alive:
			_ride(delta)
			return
		_dismount()
	_drip(delta)
	motion_time += delta
	if kind.get("hover",false):
		model.position.y = 0.09*sin(motion_time*4.0)
	if kind.clips.attack.is_empty():
		model.rotation.x = -0.36*sin(PI*attack_left/kind.length) if mode=="attack" else 0.0
	cooldown = maxf(0.0, cooldown - delta)
	hit_left = maxf(0.0, hit_left - delta)
	var target: Vector3 = director.target_point_for(self)
	var has_target: bool = target != Vector3.INF
	var to_target := target - global_position if has_target else Vector3.ZERO
	var flat := Vector2(to_target.x, to_target.z)
	far = flat.length() if has_target else 40.0
	if charge and charge.step(self, target, delta):
		return
	var reach: float = float(kind.reach)

	if mode == "attack":
		attack_left -= delta
		if has_target:
			_face(flat, delta, 10.0)
		if not attack_hit and attack_left <= float(kind.length) - float(kind.windup):
			attack_hit = true
			if has_target and flat.length() <= reach + 0.9 and absf(to_target.y) < 2.6:
				director.hit_player(self, int(kind.damage))
		if attack_left <= 0.0:
			mode = "chase"
			cooldown = float(kind.rest)
		_move(Vector2.ZERO, delta)
		return

	if not has_target:
		stalled_time = 0.0
		_move(Vector2.ZERO, delta)
		_play("idle")
		return

	if flat.length() <= reach and absf(to_target.y) < 2.4 and cooldown <= 0.0 and hit_left <= 0.0 and director.can_see(global_position + Vector3.UP * 0.65, target):
		mode = "attack"
		attack_hit = false
		attack_left = float(kind.length)
		clip = ""
		_play("attack", 1.0, 0.1)
		if kind.has("built"):
			model.toss()
		return

	# Recover an out-of-sight straggler without duplicating a kill, healing
	# it or changing the wave count. Count oscillating hops as no progress.
	if global_position.distance_squared_to(progress_origin) > 16.0 or flat.length() < reach:
		progress_origin = global_position
		stalled_time = 0.0
	else:
		stalled_time += delta
		if stalled_time >= 9.0:
			stalled_time = 0.0
			if not director.can_see(global_position + Vector3.UP, target):
				var alternate: Vector3 = director._spawn_spot(kind, target_id)
				if alternate.is_finite() and alternate.distance_squared_to(global_position)>25:
					global_position = alternate
					velocity = Vector3.ZERO
					think = 0.0
					return
	# Going round and round counts as stuck too: far off, unseen and no nearer for a long while.
	if flat.length() < closest - 4.0 or flat.length() < 20.0:
		closest = flat.length()
		no_gain = 0.0
	else:
		no_gain += delta
		if no_gain >= 20.0:
			no_gain = 0.0
			closest = INF
			if not director.can_see(global_position + Vector3.UP, target):
				var nearer: Vector3 = director._spawn_spot(kind, target_id)
				if nearer.is_finite():
					global_position = nearer
					velocity = Vector3.ZERO
					think = 0.0
					return
	think -= delta
	# Reached the waypoint: ask for the next one now, not at the next leisurely think.
	if route_to != Vector3.INF and Vector2(route_to.x - global_position.x, route_to.z - global_position.z).length_squared() < 0.36:
		think = minf(think, 0.08)
	if think <= 0.0:
		think = 0.15 if flat.length() < 12.0 else 0.45
		_pick_route(target)
	var aim := Vector2(to_target.x, to_target.z)
	if route_to != Vector3.INF:
		aim = Vector2(route_to.x - global_position.x, route_to.z - global_position.z)
	# The pack does not queue up behind one another: each one bears off towards its own side
	# of the mark, easing back on course as it closes in so the last strides are honest.
	if aim.length_squared() > 0.0025 and flat.length() > reach:
		var turn := flank * (0.4 if route_to == Vector3.INF else 0.22)
		aim = aim.rotated(turn * clampf((flat.length() - reach) / 14.0, 0.0, 1.0))
	var move_speed := speed * (0.35 if hit_left > 0.0 else 1.0)
	if flat.length() > reach * 0.8 or route_to != Vector3.INF:
		_face(aim, delta, 8.0)
		var heading := aim.normalized() if aim.length() > 0.05 else Vector2.ZERO
		_move(heading * move_speed, delta)
		var fast: bool = move_speed > float(kind.run_above) and kind.clips.get("run", "") != ""
		_play("run" if fast else "walk", clampf(move_speed / float(kind.walk_speed), 0.7, 1.6))
	else:
		_move(Vector2.ZERO, delta)
		_play("idle")
	# Wedged against something: hop it. Wedged above its prey (a rooftop rail between them),
	# after a couple of hops it goes over the edge instead — and takes the fall with it.
	if last_spot != Vector3.INF and global_position.distance_to(last_spot) < speed * delta * 0.25 and flat.length() > reach:
		stuck += delta
		if stuck > 0.7 and is_on_floor():
			stuck = 0.0
			ledge_tries += 1
			if to_target.y < -2.5 and ledge_tries >= 2:
				var over := Vector2(to_target.x, to_target.z).normalized()
				velocity = Vector3(over.x * speed, 4.0, over.y * speed)
				ledge_tries = 0
			else:
				velocity.y = 8.0
	else:
		stuck = 0.0
		if ledge_tries > 0:
			ledge_tries -= 1
	last_spot = global_position

func _pick_route(target: Vector3) -> void:
	route_to = Vector3.INF
	var here := global_position
	var flat := Vector2(target.x - here.x, target.z - here.z).length()
	if flat < 4.0 and absf(target.y - here.y) < 2.0 and director.can_see(here + Vector3.UP * 0.8, target):
		return
	if not kind.get("hover", false):
		var landing := Pursuit.drop_point(self, target, maxf(director.game.void_y, director.game.arena_info.get("toxic_y", -INF)))
		if landing.is_finite():
			route_to = landing
			return
	# Use the pack's existing left/right bias for the approach. Route
	# around cover normally, and close the last few metres on the victim.
	var destination := target
	if flat > 4.0 and flat < 35.0 and absf(here.y - target.y) < 1.5:
		var body = director.game.mp.body_of(target_id) if target_id != 0 else director.game.player
		if body is CharacterBody3D:
			var ahead := Pursuit.intercept(here, target, body.velocity, roundi(flank * 2.0))
			if ahead != target and director.can_see(target + Vector3.UP, ahead):
				var ground := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ahead + Vector3.UP, ahead + Vector3.DOWN, 1))
				if not ground.is_empty() and ground.normal.y > 0.75: destination = ground.position
	route_to = director.path_step(here, destination, target_id)

# ---- the client's copy: follow the host's word, and never think

## One mirror step: ease to the last position the host sent, and animate from speed.
func net_step(delta: float) -> void:
	if mode == "dead":
		decay_dead(delta)
		return
	if net_flags & 2:
		net_die()
		return
	_drip(delta)
	var before := global_position
	if global_position.distance_to(net_pos) > 8.0:
		global_position = net_pos   # a recovery teleport, not a walk
	else:
		global_position = global_position.lerp(net_pos, clampf(delta * 12.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, net_yaw, clampf(delta * 10.0, 0.0, 1.0))
	if kind.get("hover", false):
		motion_time += delta
		model.position.y = 0.09 * sin(motion_time * 4.0)
	if charge:
		charge.mirror(self, delta)
	set_mounted(net_flags & 4 != 0)
	if mounted and posture != null:
		_seat()
	if mounted and not net_flags & 1:
		_play("idle")
		return
	if net_flags & 1:
		_play("attack", 1.0, 0.1)
		if kind.has("built") and model.tossing <= 0.0:
			model.toss()
		return
	var moved := (global_position - before).length() / maxf(delta, 0.001)
	if moved > float(kind.run_above) and kind.clips.get("run", "") != "":
		_play("run", clampf(moved / float(kind.walk_speed), 0.7, 1.6))
	elif moved > 0.4:
		_play("walk", clampf(moved / float(kind.walk_speed), 0.7, 1.6))
	else:
		_play("idle")

## The host says this one died: the same body the players saw goes down, without
## touching the wave's bookkeeping (the kill count travels with the bundle).
func net_die() -> void:
	if mode == "dead":
		return
	alive = false
	mode = "dead"
	_torn_open()
	director.leave_loot(self)
	if str(kind.id).begins_with("hog_"):
		HogFolk.squeal(self, true)
	collision_layer = 0
	collision_mask = 1
	velocity = Vector3.ZERO
	clip = ""
	_play("death", 1.7 if posture != null else 1.0, 0.08)
	_topple()
	clean = 4.0 if not kind.clips.death.is_empty() else 1.8
	if anim and kind.clips.get("death", "") != "" and anim.has_animation(kind.clips.death):
		clean += anim.get_animation(kind.clips.death).length
	director.game._play_cue_3d("gore", global_position)

# A hog has no death clip: it goes over on its side.
func _topple() -> void:
	if not kind.has("built"):
		return
	if charge:
		charge._change(self, 0)
	model.die()
	var over := create_tween().set_parallel()
	over.tween_property(model, "rotation:z", PI / 2 * (1.0 if randf() < 0.5 else -1.0), 0.35)
	over.tween_property(model, "position:y", 0.45 * float(kind.scale), 0.35)

## What a dead body does while it is still on screen (shared with the host's death).
func decay_dead(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()
	if kind.clips.death.is_empty() and not kind.has("built"):
		model.scale.y = move_toward(model.scale.y, 0.08, delta * 2.0)
	clean -= delta
	if clean < 1.5:
		model.position.y -= delta * float(kind.height) * 0.8   # sinks away
	if clean <= 0.0:
		queue_free()

func _face(aim: Vector2, delta: float, rate: float) -> void:
	if aim.length() < 0.05:
		return
	var yaw := atan2(-aim.x, -aim.y)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(rate * delta, 0.0, 1.0))

## Between turns for the ones further off: carried on along their way, without the physics.
func coast(delta: float) -> void:
	idle_since += delta
	position += Vector3(velocity.x, 0.0, velocity.z) * delta

func charge_hit() -> void:
	director.hit_player(self, int(kind.damage) + 5)

func _move(wish: Vector2, delta: float) -> void:
	if wish != Vector2.ZERO:
		var push: Vector3 = director.separation(self)
		wish += Vector2(push.x, push.z) * minf(speed, 3.0)
	velocity.x = move_toward(velocity.x, wish.x, 40.0 * delta)
	velocity.z = move_toward(velocity.z, wish.y, 40.0 * delta)
	if velocity.y <= 0.1 and velocity.y > -1.5 and _glide():
		return
	velocity.y -= GRAVITY * delta
	move_and_slide()
	_fall_hurt()

## A long drop off a ledge hurts — heavier bodies shrug more of it off. The director's machines
## run this with the rest of the thinking; a client's mirrors never do.
func _fall_hurt() -> void:
	if not is_on_floor():
		if velocity.y < -2.0:
			fall_peak = global_position.y if not airborne else maxf(fall_peak, global_position.y)
			airborne = true
		return
	if not airborne:
		return
	airborne = false
	var drop := fall_peak - global_position.y
	fall_peak = INF
	if drop <= 4.0 or director == null:
		return
	var weight := 0.45 if kind.get("heavy", false) or float(kind.height) >= 2.5 else 1.0
	civilian_hurt((drop - 3.5) * 9.0 * weight, global_position, false)
	if alive:
		hit_left = maxf(hit_left, 0.8 if weight < 1.0 else 0.32)
		cooldown = maxf(cooldown, hit_left)

# A collision sweep every tick for every body is more than a crowd can afford. On open ground, feel
# for the floor ahead and step onto it; a wall, a drop or a kerb too tall hands the tick to the physics.
func _glide() -> bool:
	var step := Vector3(velocity.x, 0.0, velocity.z) * get_physics_process_delta_time()
	if step.length_squared() < 0.000001:
		return is_on_floor()
	var space := get_world_3d().direct_space_state
	var to := global_position + step
	var chest := Vector3.UP * 0.8
	var ahead := to + step.normalized() * float(kind.radius)
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + chest, ahead + chest, 1)).is_empty():
		return false
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 1.0, to + Vector3.DOWN * 1.5, 1))
	if floor_hit.is_empty():
		return false
	var rise: float = floor_hit.position.y - global_position.y
	if rise > 0.45 or rise < -0.8:
		return false
	global_position = Vector3(to.x, floor_hit.position.y, to.z)
	velocity.y = 0.0
	return true
