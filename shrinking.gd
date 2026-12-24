extends RefCounted
# Who is small, and stepping on them. Every machine keeps its own list of the shrunk (the shooter
# tells the others); each machine resizes the bodies it draws, and only the machine that owns a
# foot (your own, and the host's bots) may crush with it. The kill goes through mp.hurt, so score,
# the feed, teams and respawns are the usual ones.

const TIME := 8.0
const SCALE := 0.4
const REACH := 0.75            # metres between feet, flat
const ABOVE := 0.9             # how far above the small one's feet yours may be and still tread on it
const MOVING := 1.0            # m/s: walking over, not merely standing beside
const CRUSH := 9999

var game
var left := {}                 # fighter id -> seconds still small
var crushes := 0
var _again := {}               # victim id -> seconds before it can be trodden on again

func setup(owner) -> void:
	game = owner

func is_small(id: int) -> bool:
	return left.has(id)

# Your own ray (or a bot's bolt) struck a fighter.
func hit(shooter: int, body) -> bool:
	var id: int = game.mp.id_of(body)
	if id == 0 or not game.mp.hostile(shooter, id):
		return false
	apply(id, TIME)
	if game.mp.connected():
		game.mp.send({"t": "fx", "w": 0, "small": id, "by": shooter})
	return true

func apply(id: int, seconds: float) -> void:
	var fresh := not left.has(id)
	left[id] = maxf(float(left.get(id, 0.0)), seconds)
	if fresh:
		_size(id, true)
		var body = game.mp.body_of(id)
		if body != null:
			game._play_cue_3d("shrink", body.global_position + Vector3.UP * 0.5)

# Death, respawn and match restarts put them back.
func clear(id: int) -> void:
	if left.erase(id):
		_size(id, false)

func reset() -> void:
	for id in left.keys():
		clear(id)
	_again.clear()

func _size(id: int, small: bool) -> void:
	if id == game.mp.me():
		game.set_small(small)
	elif game.mp.bots.has(id):
		game.mp.bots[id].set_small(small)
	elif game.mp.peers.has(id):
		var body: Node3D = game.mp.peers[id].body
		if is_instance_valid(body):
			var size := SCALE if small else 1.0   # mp.gd draws the rig at this size; here, what can be hit
			for child in body.get_children():
				if child is CollisionShape3D and child.shape is CapsuleShape3D:
					child.shape.radius = 0.45 * size
					child.shape.height = 1.8 * size
					child.position.y = 0.9 * size

# On the physics step, after everyone has moved.
func update(delta: float) -> void:
	for id in _again.keys():
		_again[id] -= delta
		if _again[id] <= 0.0:
			_again.erase(id)
	for id in left.keys():
		left[id] -= delta
		if left[id] <= 0.0:
			clear(id)
	if left.is_empty():
		return
	var feet := {game.mp.me(): [game.player, game.player.velocity]}
	if game.mp.authority():
		for id in game.mp.bots:
			var bot = game.mp.bots[id].bot
			if is_instance_valid(bot):
				feet[id] = [bot, bot.velocity]
	for foot in feet:
		if left.has(foot) or (foot == game.mp.me() and (game.riding.riding() or game.driving)):
			continue
		var body: Node3D = feet[foot][0]
		var moving: Vector3 = feet[foot][1]
		if Vector2(moving.x, moving.z).length() < MOVING and moving.y > -MOVING:
			continue
		for id in left.keys():
			if _again.has(id) or not game.mp.hostile(foot, id):
				continue
			var under = game.mp.body_of(id)
			if under != null and treads(body, under):
				crush(foot, id, under)

# Your foot is on them: close flat, at their level or just above, and nothing solid between.
func treads(over: Node3D, under: Node3D) -> bool:
	var gap: Vector3 = over.global_position - under.global_position
	if Vector2(gap.x, gap.z).length() > REACH or gap.y < -0.35 or gap.y > ABOVE:
		return false
	var query := PhysicsRayQueryParameters3D.create(over.global_position + Vector3.UP * 0.9, under.global_position + Vector3.UP * 0.25, 1)
	query.exclude = [over.get_rid(), under.get_rid()]
	var wall: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	return wall.is_empty() or wall.collider is CharacterBody3D

func crush(by: int, victim: int, body: Node3D) -> void:
	var at: Vector3 = body.global_position
	_again[victim] = 1.0
	crushes += 1
	squash(at)
	if game.mp.connected():
		game.mp.send({"t": "fx", "w": 0, "squash": [at.x, at.y, at.z], "by": by})
	if by == game.mp.me():
		game._feedback("SQUASHED", 1.2, 3)
		game._trigger_hitmarker()
	game.mp.hurt(by, body, CRUSH, at + Vector3.UP * 0.2, false, true, false)

# The mess: a flat splat that fades and a burst off it.
func squash(at: Vector3) -> void:
	game._play_cue_3d("squash", at)
	var splat := MeshInstance3D.new()
	splat.name = "Squash"
	var disc := CylinderMesh.new()
	disc.top_radius = 0.55
	disc.bottom_radius = 0.6
	disc.height = 0.025
	disc.radial_segments = 13
	splat.mesh = disc
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.45, 0.02, 0.03, 0.95)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.roughness = 0.25
	splat.material_override = paint
	game.add_child(splat)
	splat.global_position = at + Vector3.UP * 0.02
	splat.scale = Vector3(0.2, 1, 0.2)
	var fade := splat.create_tween()
	fade.tween_property(splat, "scale", Vector3(1.25, 1, 1.1), 0.12)
	fade.tween_interval(5.0)
	fade.tween_property(paint, "albedo_color:a", 0.0, 2.0)
	fade.tween_callback(splat.queue_free)
	game._spawn_elimination_burst(at, false)
