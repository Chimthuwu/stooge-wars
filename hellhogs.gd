class_name Hellhogs
extends Node
# The hellhogs. A five-kill streak (and every fifth after it) sends feral hogs
# out of the walls at everyone but the streaker. They charge, gore and fling.
# Every machine runs its own local hogs so everyone sees them; only the
# machine that owns the match's bots (the authority) deals their damage.

const COUNT_PER_TARGET := 2
const SPEED := 7.5
const GORE_DAMAGE := 30
const GORE_RANGE := 2.1
const GORE_WAIT := 1.4
const LIFE := 75.0          # seconds before they give up on their own
const LAYER := 16           # shot at by everyone, blocks nobody's probes

const Model := preload("res://hog_model.gd")

var game
var streaker := 0           # who they will not touch
var hogs: Array = []        # [{body, target, wait, health, life}]
var flank_in := 0.0

func active() -> bool:
	return not hogs.is_empty()

func on_streak(by: int) -> void:
	# The same fighter reaching the next milestone refreshes the pack at the
	# new victims; a different streaker takes the hogs over.
	if streaker == by and active():
		streaker = by
		for entry in hogs:
			entry.life = LIFE
		return
	clear()
	unleash(by)

func unleash(by: int) -> void:
	if game.arena_choice >= game.SKY or game.match_state_over():
		return
	if streaker != 0:
		return  # one pack at a time: the holder of the streak keeps its hogs
	streaker = by
	for id in game.mp.fighters():
		if id == by:
			continue
		var body = game.mp.body_of(id)
		if body and body.position.y > game.mp.GONE.y * 0.5:
			for i in COUNT_PER_TARGET:
				_spawn_hog(body)
	if not hogs.is_empty():
		game._play_cue("growl")
		game.announcer.play_slug("hellhogs")
		if is_instance_valid(game.hud_ui):
			game.hud_ui.announce("HELLHOGS", false)
		game._feedback("HELLHOGS — %s RILED THEM" % game.mp.name_of(by), 3.0, 3)

func _spawn_hog(near: CharacterBody3D) -> void:
	var at := near.global_position
	for i in 12:
		var probe := at + Vector3(randf_range(-16.0, 16.0), 0, randf_range(-16.0, 16.0))
		if not game.walkable_floor(probe):
			continue
		at = probe
		break
	var body := CharacterBody3D.new()
	body.name = "HellHog"
	body.set_meta("hellhog", true)
	body.collision_layer = LAYER
	body.platform_floor_layers = 0
	body.position = at + Vector3.UP * 0.6
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.55
	capsule.height = 1.9
	shape.shape = capsule
	shape.rotation.x = PI * 0.5
	shape.position.y = 0.58
	body.add_child(shape)
	# No two quite the same size.
	var model := Model.new()
	model.name = "Model"
	model.scale = Vector3.ONE * randf_range(0.92, 1.12)
	body.add_child(model)
	game.add_child(body)
	hogs.append({"body": body, "target": null, "wait": 0.0, "health": 90, "life": LIFE})

func hurt(body: CharacterBody3D, amount: int, attacker: int) -> void:
	for entry in hogs:
		if entry.body == body:
			entry.health = int(entry.health) - amount
			game._play_cue_3d("gore", body.global_position)
			var blood = game.riding.gore
			blood.hit(body.global_position + Vector3.UP * 0.8, body.global_transform.basis.z, float(amount))
			if int(entry.health) <= 0:
				blood.death(body.global_position, body.global_transform.basis.z)
				game._spawn_elimination_burst(body.global_position, true)
				_free_hog(entry)
			return

func _free_hog(entry: Dictionary) -> void:
	hogs.erase(entry)
	entry.body.queue_free()
	if hogs.is_empty():
		streaker = 0

# They drop dead at once when their streak falls.
func clear() -> void:
	for entry in hogs:
		game._spawn_elimination_burst(entry.body.global_position, true)
		entry.body.queue_free()
	hogs.clear()
	streaker = 0

func tick(delta: float) -> void:
	flank_in -= delta
	var expired := []
	for entry in hogs:
		entry.life = float(entry.life) - delta
		if float(entry.life) <= 0.0:
			expired.append(entry)
			continue
		var body: CharacterBody3D = entry.body
		if body.global_position.y < game.void_y:
			expired.append(entry)
			continue
		_pick_target(entry)
		var target: CharacterBody3D = entry.target
		if target == null:
			body.velocity.x = 0.0
			body.velocity.z = 0.0
		else:
			var to := target.global_position - body.global_position
			to.y = 0.0
			var gap := to.length()
			var run := to.normalized()
			# A hog runs crooked, so it is not a trivial lead.
			if gap > 4.0:
				run = (run + Vector3(-run.z, 0, run.x) * sin(flank_in * 3.0 + float(entry.wait)) * 0.5).normalized()
			body.velocity.x = run.x * SPEED
			body.velocity.z = run.z * SPEED
			body.rotation.y = atan2(-run.x, -run.z)
			entry.wait = maxf(0.0, float(entry.wait) - delta)
			if gap < GORE_RANGE and float(entry.wait) <= 0.0:
				entry.wait = GORE_WAIT
				body.get_node("Model").toss()
				_gore(entry, target)
		if not body.is_on_floor():
			body.velocity.y -= game.arena_gravity * game.gravity_scale(body.global_position) * delta
		else:
			body.velocity.y = 0.0
		body.move_and_slide()
	for entry in expired:
		hogs.erase(entry)
		entry.body.queue_free()
		if hogs.is_empty():
			streaker = 0

func _pick_target(entry: Dictionary) -> void:
	var best: CharacterBody3D = null
	var best_gap := 90.0
	for id in game.mp.fighters():
		if id == streaker:
			continue
		var body = game.mp.body_of(id)
		if body == null or body.position.y <= game.mp.GONE.y * 0.5:
			continue
		var gap: float = entry.body.global_position.distance_to(body.global_position)
		if entry.target == body:
			gap *= 0.7
		if gap < best_gap:
			best = body
			best_gap = gap
	entry.target = best

# The charge lands: damage and a fling. Only the authority's pack hurts anyone.
func _gore(entry: Dictionary, target: CharacterBody3D) -> void:
	if not game.mp.authority():
		return
	var dir: Vector3 = target.global_position - entry.body.global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var fling: Vector3 = dir * 14.0 + Vector3.UP * 8.0
	var id: int = game.mp.id_of(target)
	game._play_cue_3d("gore", target.global_position)
	if id == game.mp.me():
		game._player_damage(GORE_DAMAGE, target.global_position, true, 0)
		game.player.velocity += fling
	elif game.mp.bots.has(id):
		game.mp.bots[id].damage(GORE_DAMAGE, target.global_position, true, true, 0)
		game.mp.bots[id].bot.velocity += fling
	else:
		game.mp.hurt(0, target, GORE_DAMAGE, target.global_position, true, true)
