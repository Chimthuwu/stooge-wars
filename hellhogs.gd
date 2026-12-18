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
	capsule.radius = 0.45
	capsule.height = 0.9
	shape.shape = capsule
	shape.rotation.x = PI * 0.5
	shape.position.y = 0.45
	body.add_child(shape)
	_build_hog(body)
	game.add_child(body)
	hogs.append({"body": body, "target": null, "wait": 0.0, "health": 90, "life": LIFE})

# A boar of the arena: dark bristled bulk, pale tusks, two burning eyes.
func _build_hog(body: CharacterBody3D) -> void:
	var hide: StandardMaterial3D = game.ArenaBuilder.create_material(Color(0.28, 0.12, 0.1), 0.7, 0.4, Color(0.35, 0.15, 0.12), 0.3)
	var bone: StandardMaterial3D = game.ArenaBuilder.create_material(Color(0.92, 0.88, 0.78), 0.4, 0.2, Color.WHITE, 0.2)
	var coal: StandardMaterial3D = game.ArenaBuilder.create_material(Color(0.05, 0.02, 0.02), 0.2, 0.1, Color(1.0, 0.3, 0.05), 3.5)
	var trunk := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.25
	trunk.mesh = capsule
	trunk.rotation.x = PI * 0.5
	trunk.position.y = 0.5
	trunk.material_override = hide
	body.add_child(trunk)
	var head := MeshInstance3D.new()
	var snout := SphereMesh.new()
	snout.radius = 0.3
	snout.height = 0.6
	head.mesh = snout
	head.position = Vector3(0, 0.5, -0.72)
	head.material_override = hide
	body.add_child(head)
	for side in [-1.0, 1.0]:
		var tusk := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.05
		cone.height = 0.3
		tusk.mesh = cone
		tusk.position = Vector3(0.16 * side, 0.38, -0.88)
		tusk.rotation.x = -0.7
		tusk.material_override = bone
		body.add_child(tusk)
		var eye := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.06
		ball.height = 0.12
		eye.mesh = ball
		eye.position = Vector3(0.15 * side, 0.62, -0.8)
		eye.material_override = coal
		body.add_child(eye)
	for leg in [Vector3(0.24, 0.0, 0.3), Vector3(-0.24, 0.0, 0.3), Vector3(0.24, 0.0, -0.3), Vector3(-0.24, 0.0, -0.3)]:
		var stump := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.09
		cylinder.bottom_radius = 0.07
		cylinder.height = 0.35
		stump.mesh = cylinder
		stump.position = leg + Vector3(0, 0.17, 0)
		stump.material_override = hide
		body.add_child(stump)

func hurt(body: CharacterBody3D, amount: int, attacker: int) -> void:
	for entry in hogs:
		if entry.body == body:
			entry.health = int(entry.health) - amount
			game._play_cue_3d("gore", body.global_position)
			if int(entry.health) <= 0:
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
