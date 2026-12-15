extends RefCounted
# THE PERCUSSION MONKEY. Not a vision you wait out: an event with a count. The toy ape (sky/hell_toys.gd)
# appears where you can see it and shoot it, near a part of the world that can rearrange
# (sky/hell_reality.gd). It looks up, and it claps: once, twice, faster, five times. Five eyes over it open
# one to a clap. Kill it before the fifth and nothing happens: it comes apart, the eyes shut, the stone
# stops breathing. Let it finish and the place it sat in is rebuilt around you: a span swings to another
# landing, a line of hung stones is hauled up or let down. The change is real collision, chosen from the
# arrangements that keep every goal reachable, and made only when you are clear of what moves.
#
#   IDLE -> TELEGRAPH -> COUNTDOWN -> CANCELLED (killed) -> COOLDOWN
#                                  -> TRANSFORMING (fifth clap) -> SETTLED -> COOLDOWN
#
# The claps are discrete events at fixed times from the start of the count (CLAPS), counted 1..5 in
# `count`; the animation follows them, never the other way round. The first one in a run is waiting in the
# Turning Choir. After that it is rare: a long cooldown that grows each time it comes, and only where a
# sector is, only when the director (sky/hell_director.gd) would allow something to happen.

const Toys = preload("res://sky/hell_toys.gd")
const Eyes = preload("res://sky/eyes.gd")
const SHOT_LAYER := 8

enum State { IDLE, TELEGRAPH, COUNTDOWN, CANCELLED, TRANSFORMING, SETTLED, COOLDOWN }
const NAMES := ["IDLE", "TELEGRAPH", "COUNTDOWN", "CANCELLED", "TRANSFORMING", "SETTLED", "COOLDOWN"]
const TELEGRAPH_TIME := 2.4
const CLAPS := [1.6, 3.4, 4.9, 6.1, 7.0]     # seconds into the count: five, each sooner than the last
const NEAREST := 8.0
const FURTHEST := 24.0
const COOL_FIRST := 150.0
const COOL_STEP := 60.0
const SIZE := 2.3

var world
var state := State.IDLE
var timer := 0.0
var count := 0                  # claps so far in this encounter
var sector_id := ""
var monkey: Node3D
var parts := {}
var body: CharacterBody3D
var counters: Array = []        # the five eyes over it
var lamp: OmniLight3D
var cool := 0.0
var encounters := 0             # started this run
var transformed := 0            # completed by the fifth clap
var cancelled := 0              # killed in time
var looked := 0.0
var history: Array = []         # [{sector, outcome, claps}] for tests
var first_done := false
var rng := RandomNumberGenerator.new()

signal clapped(n: int)
signal finished(outcome: String)

func setup(owner_world) -> void:
	world = owner_world
	rng.seed = 5151

func active() -> bool:
	return state in [State.TELEGRAPH, State.COUNTDOWN, State.TRANSFORMING]

func state_name() -> String:
	return NAMES[state]

# ---------------------------------------------------------------- choosing

func _eye() -> Vector3:
	return world.game.camera.global_position

func _clear(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 1)
	ray.exclude = [world.game.player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _floor(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 3.0, 1)
	ray.exclude = [world.game.player.get_rid()]
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
	return Vector3.INF if hit.is_empty() else hit.position

# A place in the sector where it can be seen and shot from where you are: on a floor, at a fair distance,
# with nothing between your eye and its chest. The one most in front of you.
func stage_for(s: Dictionary) -> Vector3:
	var best := Vector3.INF
	var best_score := -INF
	var ahead: Vector3 = -world.game.camera.global_basis.z
	for spot in s.stages:
		var ground := _floor(spot)
		if ground == Vector3.INF:
			continue
		var d: float = ground.distance_to(world.game.player.global_position)
		if d < NEAREST or d > FURTHEST:
			continue
		var chest := ground + Vector3.UP * 0.9 * SIZE
		if not _clear(_eye(), chest):
			continue
		var score := ahead.dot((chest - _eye()).normalized()) - absf(d - 12.0) * 0.03
		if score > best_score:
			best_score = score
			best = ground
	return best

func _may_start() -> bool:
	var game = world.game
	if world.campaign.state < world.campaign.State.REVEALED or not game.player.is_on_floor():
		return false
	if world.level.reality.busy():
		return false
	var why: String = world.director.reason("fit")
	return why == "" or why == "global" or why == "cooldown"

# ---------------------------------------------------------------- running

func tick(delta: float) -> void:
	var game = world.game
	if game.game_state != "playing" or not is_instance_valid(game.player):
		return
	timer += delta
	match state:
		State.IDLE:
			if timer < 1.0:
				return
			timer = 0.0
			var s: Dictionary = world.level.reality.sector_near(game.player.global_position)
			if s.is_empty() or not _may_start():
				return
			# The first is waiting in the Turning Choir; after that, now and then.
			if not first_done and s.id != "choir":
				return
			if first_done and rng.randf() > 0.2:
				return
			var at := stage_for(s)
			if at != Vector3.INF:
				start(s.id, at)
		State.TELEGRAPH:
			_pose(0.0, smoothstep(0.6, 2.0, timer))
			if _gone_away():
				_abandon()
			elif timer >= TELEGRAPH_TIME:
				state = State.COUNTDOWN
				timer = 0.0
				count = 0
		State.COUNTDOWN:
			while count < CLAPS.size() and timer >= CLAPS[count]:
				_clap()
			if state != State.COUNTDOWN:
				return
			var since: float = timer - (float(CLAPS[count - 1]) if count > 0 else -1.0)
			var to_next: float = CLAPS[count] - timer if count < CLAPS.size() else 1.0
			_pose(clampf(1.0 - since / 0.18, 0.0, 1.0) + clampf(1.0 - to_next / 0.25, 0.0, 1.0) * 0.4, 1.0)
			_tremble(0.012 * count)
			world.visions.shock = maxf(world.visions.shock, 0.08 * count)
			if _gone_away():
				_abandon()
		State.TRANSFORMING:
			var r = world.level.reality
			var s: Dictionary = r.sectors[sector_id]
			_tremble(0.0)
			if s.queued < 0 and not r._moving_in(s):
				state = State.SETTLED
				timer = 0.0
				transformed += 1
				game._feedback("THE WAY HAS CHANGED", 2.2, 2)
				world.weather.sound_at("heartbeat", game.player.global_position, -6.0)
				history.append({"sector": sector_id, "outcome": "transformed", "claps": count, "layout": s.layout})
				finished.emit("transformed")
			elif s.queued >= 0 and timer > 2.0 and fmod(timer, 6.0) < delta:
				# Waiting for you to step off what is going to move.
				world.weather.sound_at("whisper", _eye() + Vector3.UP, -9.0)
		State.SETTLED:
			if timer > 1.5:
				_cool_down()
		State.CANCELLED:
			if timer > 1.2:
				_cool_down()
		State.COOLDOWN:
			cool -= delta
			if cool <= 0.0:
				state = State.IDLE
				timer = 0.0

func _cool_down() -> void:
	state = State.COOLDOWN
	cool = COOL_FIRST + COOL_STEP * maxf(0.0, encounters - 1)
	timer = 0.0

# Starts an encounter in a sector, the toy on `at`. Public so tests can start one where they want it.
func start(id: String, at: Vector3) -> void:
	_drop()
	sector_id = id
	first_done = true
	encounters += 1
	count = 0
	state = State.TELEGRAPH
	timer = 0.0
	world.director.note("fit", TELEGRAPH_TIME + CLAPS[-1] + 1.0)
	monkey = Node3D.new()
	world.add_child(monkey)
	monkey.global_position = at
	monkey.scale = Vector3.ONE * SIZE
	parts = Toys.cymbal(monkey)
	_face_you()
	# Its body: on the creature layer, for a bullet to stop on, and nothing else.
	body = CharacterBody3D.new()
	body.collision_layer = SHOT_LAYER
	body.collision_mask = 0
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.3
	shape.shape = cap
	shape.position = Vector3(0, 0.65, 0)
	body.add_child(shape)
	monkey.add_child(body)
	# A cold light on it, so it is the brightest thing there and you cannot miss it.
	lamp = OmniLight3D.new()
	lamp.light_color = Color(0.75, 0.7, 1.0)
	lamp.light_energy = 0.0
	lamp.omni_range = 9.0
	lamp.position = Vector3(0, 2.2, 0.6)
	monkey.add_child(lamp)
	lamp.create_tween().tween_property(lamp, "light_energy", 4.5, 1.2)
	# The count: five eyes in an arc over it, shut.
	counters.clear()
	for i in 5:
		var eye := Eyes.eye(0.42, Color(0.72, 0.45, 1.0), 0.0)
		var a := PI * (0.2 + 0.6 * i / 4.0)
		eye.position = Vector3(-cos(a) * 0.9, 1.45 + sin(a) * 0.5, 0.0)
		monkey.add_child(eye)
		counters.append(eye)
	world.weather.sound_at("chitter", at + Vector3.UP, -4.0, 2)
	world.weather.sound_at("whisper", _eye() + Vector3.UP * 0.4, -6.0)
	world.visions.shock = maxf(world.visions.shock, 0.3)

func _clap() -> void:
	count += 1
	clapped.emit(count)
	var eye: MeshInstance3D = counters[count - 1]
	var material: ShaderMaterial = eye.material_override
	eye.create_tween().tween_method(func(v: float): material.set_shader_parameter("open", v), 0.0, 1.0, 0.15)
	world.weather.sound_at("cymbal", monkey.global_position + Vector3.UP, -6.0 + count * 1.6, count % 3)
	world.weather.sound_at("collapse", world.level.reality.sectors[sector_id].center, -20.0 + count * 2.5, count % 2)
	world.game._feedback("%s" % ["ONE", "TWO", "THREE", "FOUR", "FIVE"][count - 1], 0.7, 2)
	if count >= CLAPS.size():
		_fifth()

func _fifth() -> void:
	var r = world.level.reality
	var n: int = r.request_transform(sector_id)
	state = State.TRANSFORMING
	timer = 0.0
	world.visions.shock = 1.0
	world.weather.strike("rare", Vector3.UP) if world.weather.has_method("strike") else null
	_collapse()
	if n < 0:
		# Nothing it could change to that keeps the way open: the world holds. (Every authored sector has
		# a valid change; this is the guard, not a design.)
		state = State.SETTLED
		history.append({"sector": sector_id, "outcome": "held", "claps": count, "layout": r.layout_of(sector_id)})
		finished.emit("held")

# A shot that lands on it ends it, and ends the count.
func shaken(at: Vector3, radius: float) -> void:
	if not (state == State.TELEGRAPH or state == State.COUNTDOWN) or not is_instance_valid(body):
		return
	var middle: Vector3 = body.global_transform * Vector3(0, 0.65, 0)
	if middle.distance_to(at) < radius + 0.55 * SIZE + 0.3:
		kill()

func kill() -> void:
	if not (state == State.TELEGRAPH or state == State.COUNTDOWN):
		return
	cancelled += 1
	history.append({"sector": sector_id, "outcome": "cancelled", "claps": count, "layout": world.level.reality.layout_of(sector_id)})
	state = State.CANCELLED
	timer = 0.0
	world.weather.sound_at("chitter", monkey.global_position + Vector3.UP * 0.6, -2.0, 1)
	world.game._spawn_elimination_burst(monkey.global_position + Vector3.UP * 0.8, false)
	world.game._feedback("THE CLAPPING STOPS", 1.8, 2)
	world.visions.shock = 0.0
	_collapse()
	finished.emit("cancelled")

# Gone too far from it (a fall, a run): it was never there, and nothing changes.
func _gone_away() -> bool:
	return is_instance_valid(monkey) and monkey.global_position.distance_to(world.game.player.global_position) > 60.0

func _abandon() -> void:
	history.append({"sector": sector_id, "outcome": "abandoned", "claps": count, "layout": world.level.reality.layout_of(sector_id)})
	state = State.CANCELLED
	timer = 0.0
	_drop()
	finished.emit("abandoned")

# ---------------------------------------------------------------- the look of it

func _face_you() -> void:
	if not is_instance_valid(monkey):
		return
	var d: Vector3 = _eye() - monkey.global_position
	monkey.rotation.y = atan2(d.x, d.z)

func _pose(clap: float, woken: float) -> void:
	if not is_instance_valid(monkey):
		return
	_face_you()
	Toys.pose_cymbal(parts, timer, clampf(clap, 0.0, 1.0), (1.0 - woken) * 2.4, lerpf(0.55, 0.0, woken))

# The pieces that will move shiver in their stone (drawn only: the collision does not move until it moves).
func _tremble(amount: float) -> void:
	var r = world.level.reality
	if not r.sectors.has(sector_id):
		return
	for e in r.sectors[sector_id].elements:
		for child in (e.body as Node).get_children():
			if child is Node3D and not child is CollisionShape3D:
				(child as Node3D).position = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * amount

# It falls in on itself: the plates drop, it sinks, it is gone.
func _collapse() -> void:
	if not is_instance_valid(monkey):
		return
	var going := monkey
	monkey = null
	if is_instance_valid(body):
		body.queue_free()
	body = null
	var fade := going.create_tween()
	fade.tween_property(going, "scale", Vector3(SIZE * 1.3, SIZE * 0.05, SIZE * 1.3), 0.5).set_trans(Tween.TRANS_BACK)
	fade.tween_callback(going.queue_free)
	counters.clear()

func _drop() -> void:
	if is_instance_valid(monkey):
		monkey.queue_free()
	monkey = null
	body = null
	counters.clear()

func reset() -> void:
	_drop()
	state = State.IDLE
	timer = 0.0
	count = 0
	cool = 0.0
	first_done = false
