class_name InvasionAlien
extends CharacterBody3D
# One alien of the Invasion mode. A capsule on the ground for movement and hits, an imported skeletal
# model for looks. Guns find it through `civilian_hurt` and `alive`, the same hook the people of the
# maps use, so every hitscan gun, flak pellet and bot bolt already works on it (game.gd `_is_enemy`).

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
var progress_origin := Vector3.INF
var stalled_time := 0.0
var stuck := 0.0
var last_spot := Vector3.INF
var clean := 0.0
var motion_time := 0.0

func setup(config: Dictionary, boss_of: InvasionDirector, at: Vector3, scale_hp: float, scale_speed: float) -> void:
	kind = config.duplicate()
	director = boss_of
	health = float(kind.hp) * scale_hp
	speed = float(kind.speed) * scale_speed
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	var shape := CapsuleShape3D.new()
	shape.radius = float(kind.radius)
	shape.height = float(kind.height)
	var hull := CollisionShape3D.new()
	hull.shape = shape
	hull.position.y = float(kind.height) * 0.5
	add_child(hull)
	model = (load(kind.path) as PackedScene).instantiate()
	if model.has_meta("motion"):
		kind.merge(model.get_meta("motion"), true)
	model.scale = Vector3.ONE * float(kind.scale)
	model.position.y = float(kind.lift)
	model.rotation.y = float(kind.get("yaw", PI))   # the models face +Z, the body forward is -Z
	add_child(model)
	var players := model.find_children("*","AnimationPlayer",true,false)
	anim = players.front() if not players.is_empty() else null
	if anim:
		for key in ["idle", "walk", "run"]:
			var name: String = kind.clips.get(key, "")
			if not name.is_empty() and anim.has_animation(name):
				anim.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	position = at
	_play("idle")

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
	health -= amount * (2.0 if head else 1.0)
	director.note_hit(self, head)
	if health <= 0.0:
		_die()
		return
	if kind.clips.get("hit", "") != "" and mode != "attack" and hit_left <= 0.0:
		hit_left = 0.35
		clip = ""
		_play("hit", 1.0, 0.05)

func _die() -> void:
	alive = false
	mode = "dead"
	collision_layer = 0
	collision_mask = 1
	velocity = Vector3.ZERO
	clip = ""
	_play("death", 1.0, 0.08)
	director.note_death(self)
	clean = 4.0 if not kind.clips.death.is_empty() else 1.8
	if anim and kind.clips.get("death", "") != "" and anim.has_animation(kind.clips.death):
		clean += anim.get_animation(kind.clips.death).length

## One physics step, called by the director only while the match is running.
func step(delta: float) -> void:
	if mode == "dead":
		velocity.y -= GRAVITY * delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		if kind.clips.death.is_empty():
			model.scale.y = move_toward(model.scale.y,0.08,delta*2.0)
		clean -= delta
		if clean < 1.5:
			model.position.y -= delta * float(kind.height) * 0.8   # sinks away
		if clean <= 0.0:
			queue_free()
		return
	motion_time += delta
	if kind.get("hover",false):
		model.position.y = 0.09*sin(motion_time*4.0)
	if kind.clips.attack.is_empty():
		model.rotation.x = -0.36*sin(PI*attack_left/kind.length) if mode=="attack" else 0.0
	cooldown = maxf(0.0, cooldown - delta)
	hit_left = maxf(0.0, hit_left - delta)
	var target: Vector3 = director.target_point()
	var has_target: bool = target != Vector3.INF
	var to_target := target - global_position if has_target else Vector3.ZERO
	var flat := Vector2(to_target.x, to_target.z)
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
				var alternate: Vector3 = director._spawn_spot(kind)
				if alternate.is_finite() and alternate.distance_squared_to(global_position)>25:
					global_position = alternate
					velocity = Vector3.ZERO
					think = 0.0
					return
	think -= delta
	if think <= 0.0:
		think = 0.12 if flat.length() < 12.0 else 0.22
		_pick_route(target)
	var aim := Vector2(to_target.x, to_target.z)
	if route_to != Vector3.INF:
		aim = Vector2(route_to.x - global_position.x, route_to.z - global_position.z)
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
	# Wedged against something: hop it.
	if last_spot != Vector3.INF and global_position.distance_to(last_spot) < speed * delta * 0.25 and flat.length() > reach:
		stuck += delta
		if stuck > 0.7 and is_on_floor():
			velocity.y = 8.0
			stuck = 0.0
	else:
		stuck = 0.0
	last_spot = global_position

func _pick_route(target: Vector3) -> void:
	route_to = Vector3.INF
	var here := global_position
	var flat := Vector2(target.x - here.x, target.z - here.z).length()
	if flat < 4.0 and absf(target.y - here.y) < 2.0 and director.can_see(here + Vector3.UP * 0.8, target):
		return
	route_to = director.path_step(here, target)

func _face(aim: Vector2, delta: float, rate: float) -> void:
	if aim.length() < 0.05:
		return
	var yaw := atan2(-aim.x, -aim.y)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(rate * delta, 0.0, 1.0))

func _move(wish: Vector2, delta: float) -> void:
	velocity.x = move_toward(velocity.x, wish.x, 40.0 * delta)
	velocity.z = move_toward(velocity.z, wish.y, 40.0 * delta)
	velocity.y -= GRAVITY * delta
	move_and_slide()
