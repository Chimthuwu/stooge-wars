extends CharacterBody3D

# One zombie of the Apocalypse. A capsule drives movement, hits and bites; an imported, rigged and
# textured model supplies the look and its clips (the five Polyy.AI ones plus run, crawl, death, hit
# and scream retargeted onto it by tools/bake_zombies.gd). Guns find it through `civilian_hurt` and
# `alive`, so every weapon, blast, flame and vehicle already works on it.
#
# Locomotion is the point of this file. The speed a zombie is *seen* to cover each step (not the
# speed it asks for: a zombie pressed against a wall does not run on the spot) picks a gait from its
# kind's `move` rows and plays it at that speed divided by the speed the clip was animated for, which
# the bake measured from the planted foot. A shambler shambles at 1 m/s, a runner sprints at 4.5 and
# a zombie standing still idles.

const Kinds := preload("res://zombie/kinds.gd")
const STATES := ["DORMANT", "WANDER", "INVESTIGATE", "CHASE", "ATTACK", "SCREAM", "STAGGER", "DEAD", "RISE"]
const TURN := 5.5            # rad/s at walking pace; a runner turns faster

var director
var number: int
var kind_name := "shambler"
var kind: Dictionary
var origin := "wave"         # wave, ambient or converted: only wave zombies hold a wave open
var health := 75.0
var max_health := 75.0
var alive := true
var state := "WANDER"
var goal := Vector3.ZERO
var wait := 0.0              # recovery after a bite
var memory := 0.0
var think := 0.0
var windup := 0.0            # time left in the attack (or scream, stagger, rise)
var struck := false          # the blow of this attack has landed
var victim := 0
var net := Vector3.ZERO
var next := Vector3.ZERO
var model: Node3D
var anim: AnimationPlayer
var clips: Dictionary = {}
var speeds: Dictionary = {}
var clip := ""
var cruise := 1.0            # this zombie's own top speed
var seen_speed := 0.0        # what it actually covered, smoothed
var gait := -1
var last_pos := Vector3.INF
var hurt_sum := 0.0
var hurt_left := 0.0
var screamed := false
var corpse_left := 0.0
var progress := 0.0          # seconds without getting closer to its target (the director reads it)
var best_gap := INF
var lunge := 0.0
var credit := 0              # who hurt it last, for the kill count
var fire_left := 0.0
var size := 1.0

func setup(d, id: int, point: Vector3, kind_id := "shambler", tag := "wave") -> void:
	director = d
	number = id
	kind_name = kind_id if Kinds.KINDS.has(kind_id) else "shambler"
	kind = Kinds.KINDS[kind_name]
	origin = tag
	position = point
	net = point
	goal = point
	last_pos = point
	collision_layer = 1 << 11
	collision_mask = 1
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(50)
	var h := _hash(id)
	var spread: Array = kind.speed
	cruise = lerpf(spread[0], spread[1], h)
	var scales: Array = kind.scale
	size = lerpf(scales[0], scales[1], _hash(id * 7 + 3))
	var grow: float = director.hp_scale() if director.has_method("hp_scale") else 1.0
	max_health = float(kind.hp) * grow
	health = max_health
	var shape := CollisionShape3D.new()
	shape.name = "Hull"
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = float(kind.radius)
	shape.shape.height = maxf(float(kind.height) * size, float(kind.radius) * 2.0 + 0.05)
	shape.position.y = shape.shape.height * 0.5
	add_child(shape)
	var pool: Array = kind.models
	var pick: String = pool[(id * 5 + int(h * 97.0)) % pool.size()]
	model = (load(Kinds.scene_of(pick)) as PackedScene).instantiate()
	model.scale = Vector3.ONE * size
	add_child(model)
	if model.has_meta("motion"):
		var motion: Dictionary = model.get_meta("motion")
		clips = motion.get("clips", {})
		speeds = motion.get("speeds", {})
	var players := model.find_children("*", "AnimationPlayer", true, false)
	anim = players.front() if not players.is_empty() else null
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 150.0
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if anim:
		# Every zombie starts its cycles somewhere different, so a crowd never marches in step.
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	_play(kind.idle, float(kind.get("idle_rate", 1.0)))
	if anim and anim.current_animation != "":
		anim.seek(h * anim.current_animation_length, true)
	if kind.get("fire", false):
		fire_left = 0.0

static func _hash(n: int) -> float:
	var x := (n * 2654435761) & 0x7fffffff
	x = ((x >> 13) ^ x) * 1274126177 & 0x7fffffff
	return float(x % 10007) / 10007.0

func clip_of(key: String) -> String:
	var name: String = clips.get(key, "")
	return name if anim != null and not name.is_empty() and anim.has_animation(name) else ""

func clip_length(key: String) -> float:
	var name := clip_of(key)
	return anim.get_animation(name).length if name != "" else 0.0

func _play(key: String, rate := 1.0, blend := 0.25, restart := false) -> void:
	if anim == null:
		return
	var name := clip_of(key)
	if name.is_empty():
		return
	if clip != name or restart:
		clip = name
		anim.play(name, blend)
		if restart:
			anim.seek(0.0, true)
	anim.speed_scale = rate

# ---------------------------------------------------------------- senses

func hear(at: Vector3, radius: float) -> void:
	if alive and state not in ["ATTACK", "STAGGER", "RISE", "SCREAM"] and position.distance_to(at) < radius:
		goal = at
		if state == "DORMANT" or state == "WANDER":
			state = "INVESTIGATE"
		memory = maxf(memory, 6.0)
		think = minf(think, 0.05)

# ---------------------------------------------------------------- harm

func civilian_hurt(amount, from, head := false) -> void:
	if not alive:
		return
	var at: Vector3 = from if from is Vector3 else position
	# A burning zombie's own fire (burning.gd bites at the body's own chest) does not burn it down.
	if kind.get("fire", false) and at.distance_to(position + Vector3.UP) < 0.06:
		return
	if not director.game.mp.authority():
		director.request(number, amount, head)
		return
	var dealt: float = float(amount) * (2.6 if head else 1.0)
	health -= dealt
	hurt_sum += dealt
	hurt_left = 0.45
	var away := position - at
	away.y = 0.0
	if director.game.riding and director.game.riding.gore:
		director.game.riding.gore.hit(position + Vector3.UP * (0.4 if kind.get("low", false) else 1.1), away.normalized() if away.length() > 0.01 else Vector3.UP, amount)
	hear(at, 180.0)
	if state == "DORMANT":
		state = "INVESTIGATE"
	if health <= 0.0:
		die(head)
		return
	# A heavy hit staggers: the shove the player feels from a shotgun at the door.
	if hurt_sum >= float(kind.stagger) and state not in ["ATTACK", "STAGGER", "RISE"] and clip_of(kind.hit) != "":
		hurt_sum = 0.0
		state = "STAGGER"
		windup = 0.5
		_play(kind.hit, 1.6, 0.08, true)

func die(head := false) -> void:
	if not alive:
		return
	state = "DEAD"
	alive = false
	collision_layer = 0
	velocity = Vector3.ZERO
	var gore = director.game.riding.gore if director.game.riding else null
	if gore:
		gore.death(position + Vector3.UP * (0.4 if kind.get("low", false) else 1.0), Vector3.UP)
	var deaths: Array = kind.death
	var key: String = deaths[number % deaths.size()]
	if kind.get("low", false):
		# A crawler is already down: it stops and lies still.
		if anim:
			anim.speed_scale = 0.0
		corpse_left = 0.6
	elif clip_of(key) != "":
		_play(key, 1.15, 0.1, true)
		corpse_left = clip_length(key) / 1.15
	else:
		corpse_left = 0.4
	director.died(self, head)

# The death clip has played: leave the body to the gore layer (lying already) and go.
func _settle() -> void:
	if anim:
		anim.pause()
	var gore = director.game.riding.gore if director.game.riding else null
	if gore and gore.persistent and position.y > director.game.void_y and is_instance_valid(model):
		model.reparent(gore)
		gore.corpses.append({"body": model, "age": 0.0, "floor": position.y, "lying": true})
		director.keep_corpse(model)
	model = null

# ---------------------------------------------------------------- animation

func animate(dt: float) -> void:
	if anim == null:
		return
	if not alive:
		return
	match state:
		"ATTACK":
			var a: Dictionary = kind.attack
			_play(a.clip, float(a.rate), 0.12)
			return
		"STAGGER":
			return
		"SCREAM":
			_play(kind.get("scream", "idle"), 1.1, 0.15)
			return
		"RISE":
			return
	var flat := seen_speed
	var rows: Array = kind.move
	if flat < 0.12:
		gait = -1
		_play(kind.idle, float(kind.get("idle_rate", 1.0)), 0.3)
		return
	# The fastest row this speed has reached, with a little hysteresis so a gait does not flicker.
	var pick := 0
	for i in rows.size():
		var floor_speed: float = rows[i][0]
		if gait == i:
			floor_speed *= 0.85
		if flat >= floor_speed:
			pick = i
	gait = pick
	var key: String = rows[pick][1]
	var natural: float = float(speeds.get(key, 0.0)) * size
	var rate := 1.0
	if natural > 0.01:
		# The stride decides the rate; the only limit is the cadence it gives. Several of these clips
		# were animated in slow motion (a four-second walk cycle), so the limit is on the cycle that
		# results, never a fixed multiple: no stride faster than CYCLE.x nor slower than CYCLE.y.
		var length := clip_length(key)
		var lo := maxf(Kinds.RATE.x, length / Kinds.CYCLE.y) if length > 0.0 else Kinds.RATE.x
		var hi := minf(Kinds.RATE.y, length / Kinds.CYCLE.x) if length > 0.0 else Kinds.RATE.y
		rate = clampf(flat / natural, lo, maxf(lo, hi))
	_play(key, rate, 0.3)

# ---------------------------------------------------------------- the step

func step(dt: float) -> void:
	if not alive:
		if corpse_left > 0.0:
			corpse_left -= dt
			if corpse_left <= 0.0:
				_settle()
		return
	var mp = director.game.mp
	if not mp.authority():
		var from := position
		position = position.lerp(net, minf(1.0, dt * 12.0))
		_measure(from, dt)
		_mirror_state(dt)
		animate(dt)
		return
	wait -= dt
	memory -= dt
	think -= dt
	hurt_left -= dt
	if hurt_left <= 0.0:
		hurt_sum = 0.0
	if kind.get("fire", false):
		fire_left -= dt
		if fire_left <= 0.0:
			fire_left = 2.0
			director.game.burning.ignite(self, 0, 3.0)
	var speed := 0.0
	match state:
		"ATTACK":
			speed = _attack(dt)
		"STAGGER", "RISE":
			windup -= dt
			if windup <= 0.0:
				state = "CHASE"
				think = 0.0
		"SCREAM":
			windup -= dt
			if windup <= 0.0:
				state = "CHASE"
				think = 0.0
		_:
			if think <= 0.0:
				_decide()
			speed = _pace()
	var from := position
	var dir := next - position
	dir.y = 0.0
	var want := Vector3.ZERO
	if speed > 0.0 and dir.length() > 0.25:
		want = dir.normalized() * speed
	want += director.separation(self) * minf(speed, 1.2)
	# Momentum: a zombie leans into a change of pace rather than snapping to it.
	var flat := Vector3(velocity.x, 0, velocity.z)
	var accel := 3.0 if speed < 2.0 else 9.0
	flat = flat.move_toward(Vector3(want.x, 0, want.z), accel * dt * maxf(1.0, flat.length()))
	if flat.length() > 0.08:
		var face := atan2(-flat.x, -flat.z)
		rotation.y = rotate_toward(rotation.y, face, TURN * (1.6 if speed > 3.0 else 1.0) * dt)
	elif state == "ATTACK" or state == "CHASE":
		var look := goal - position
		if look.length() > 0.2:
			rotation.y = rotate_toward(rotation.y, atan2(-look.x, -look.z), TURN * dt)
	velocity = Vector3(flat.x, velocity.y - 19.0 * dt, flat.z)
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = -1.0
	move_and_slide()
	_measure(from, dt)
	if not director.game.sky_world and position.y < director.game.void_y:
		die()
		return
	animate(dt)

func _measure(from: Vector3, dt: float) -> void:
	var moved := position - from
	moved.y = 0.0
	var now := moved.length() / maxf(dt, 0.0001)
	seen_speed = lerpf(seen_speed, now, minf(1.0, dt * 8.0))

# On a client the host's state names the clip; its position eases in, and the legs follow the motion.
func _mirror_state(dt: float) -> void:
	if state == "ATTACK":
		windup -= dt
		if clip != clip_of(kind.attack.clip):
			_play(kind.attack.clip, float(kind.attack.rate), 0.1, true)
	elif state == "STAGGER" and clip != clip_of(kind.hit):
		_play(kind.hit, 1.6, 0.08, true)

func _decide() -> void:
	think = 0.22 + (number % 7) * 0.02
	var target = director.prey(self)
	if target != null and (state in ["CHASE", "INVESTIGATE"] or director.line(position, target.global_position) or position.distance_to(target.global_position) < float(kind.sense) * 0.4):
		var gap: float = position.distance_to(target.global_position)
		goal = target.global_position
		memory = 6.0
		if state != "CHASE" and kind.has("scream") and not screamed and gap > 7.0 and gap < 40.0:
			# A runner sees you and screams before it comes: the telegraph.
			screamed = true
			state = "SCREAM"
			windup = minf(1.4, clip_length(kind.scream) / 1.1 * 0.6)
			director.screamed(self)
			return
		state = "CHASE"
		if gap < best_gap - 0.5:
			best_gap = gap
			progress = 0.0
		var a: Dictionary = kind.attack
		if wait <= 0.0 and gap < float(a.reach) and absf(target.global_position.y - position.y) < 1.6 and director.line(position, target.global_position):
			victim = director.victim_id(target)
			_begin_attack()
			return
	elif memory <= 0.0 and state != "DORMANT":
		state = "WANDER"
		goal = director.wander_goal(self)
	next = director.hop(position, goal)

func _pace() -> float:
	match state:
		"DORMANT":
			return 0.0
		"WANDER":
			return float(kind.wander)
		"INVESTIGATE":
			return cruise * (0.75 if cruise > 2.0 else 1.0)
	var pace: float = cruise * director.pace_scale()
	# A crawler closes the last few metres in a scrabbling rush.
	if kind.has("lunge") and position.distance_to(goal) < 6.0:
		pace = float(kind.lunge)
	return pace

func _begin_attack() -> void:
	var a: Dictionary = kind.attack
	state = "ATTACK"
	struck = false
	var length := clip_length(a.clip)
	if length <= 0.0:
		length = 1.0
	windup = length * float(a.get("span", 1.0)) / float(a.rate)
	_play(a.clip, float(a.rate), 0.1, true)

func _attack(dt: float) -> float:
	var a: Dictionary = kind.attack
	var length := clip_length(a.clip)
	if length <= 0.0:
		length = 1.0
	var total := length * float(a.get("span", 1.0)) / float(a.rate)
	windup -= dt
	var into := total - windup
	# The blow lands on the frame the clip swings through, not when the attack starts.
	if not struck and into >= float(a.at) * length / float(a.rate):
		struck = true
		director.bite(self, victim, int(round(float(a.damage) * director.harm_scale())), float(a.get("shove", 0.0)))
	if windup <= 0.0:
		wait = float(a.rest)
		state = "CHASE"
		think = 0.0
	# A runner carries on into its swing; everyone else plants.
	return 1.2 if kind_name == "runner" and not struck else 0.0

func code() -> int:
	return STATES.find(state)
