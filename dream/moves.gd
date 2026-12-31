extends Node
# What your body can do here and nowhere else:
#   ground pound: crouch in the air. It hurts what is under it; hold jump as you land to bounce high.
#   wall climb: run at a wall holding jump, for as long as your arms last. Jump off it at the top.
#   the tunnel: walk through one of the railway's and you come out behind yourself, twice.

const ARMS := 1.15            # seconds of climbing before you must touch the ground
const DIVE := 46.0
var world
var game
var diving := false
var fell_from := 0.0
var arms := ARMS
var was_crouched := false
var turns := {}               # tunnel -> times it has sent you back
var kicked := 0.0

func setup(owner_world) -> void:
	world = owner_world
	game = world.game

func reset() -> void:
	diving = false
	arms = ARMS

func update(delta: float, player: CharacterBody3D) -> void:
	kicked = maxf(0.0, kicked - delta)
	var crouch := Input.is_action_pressed("crouch")
	var pressed := crouch and not was_crouched
	was_crouched = crouch
	var grounded := player.is_on_floor()
	if grounded:
		arms = ARMS
		if diving: _land(player)
		diving = false
	elif game.grapple_attached: diving = false
	elif pressed and not diving and game.air_time > 0.15:
		diving = true
		fell_from = player.global_position.y
		game.gliding = false
		game._play_cue("double_jump")
	if diving:
		player.velocity = Vector3(player.velocity.x * 0.9, -DIVE, player.velocity.z * 0.9)
		return
	if not grounded and not game.grapple_attached: _climb(delta, player)
	_tunnels(player)

func _land(player: CharacterBody3D) -> void:
	var at := player.global_position
	var fall := clampf((fell_from - at.y) / 14.0, 0.25, 1.0)
	var reach := 4.0 + 6.0 * fall
	world.wonder.burst(at + Vector3.UP * 0.4, Color(1.0, 0.8, 0.4), 2.0 + 3.0 * fall)
	world.splash(at + Vector3.UP * 0.6, reach)
	for beast in world.beasts:
		if is_instance_valid(beast) and beast.alive and beast.global_position.distance_to(at) < reach: beast.civilian_hurt(int(70.0 * fall) + 20, at)
	game._play_cue("grapple_attach")
	# Not in the wall: nothing there throws you upward.
	if Input.is_action_pressed("jump") and at.y < world.Plan.WALL_FROM - 60.0:
		player.velocity.y = 10.0 + 6.0 * fall
		game.jumps_used = 1

func _climb(delta: float, player: CharacterBody3D) -> void:
	if not player.is_on_wall() or player.get_slide_collision_count() == 0: return
	var out := player.get_wall_normal()
	for i in player.get_slide_collision_count():
		var hit = player.get_slide_collision(i).get_collider()
		if hit is Node and hit.has_meta("slick"): return
	var push := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var way := player.global_transform.basis * Vector3(push.x, 0, push.y)
	if kicked <= 0.0 and Input.is_action_just_pressed("jump") and game.jumps_used >= 2:
		kicked = 0.35
		player.velocity = out * 8.5 + Vector3.UP * 9.0
		game._play_cue("double_jump")
		return
	if arms > 0.0 and way.dot(-out) > 0.5 and Input.is_action_pressed("jump") and player.velocity.y < 7.0:
		arms -= delta
		player.velocity.y = lerpf(3.0, 7.0, clampf(arms / ARMS * 2.0, 0.0, 1.0))

# Past the middle you are put back before it, the same way round. The third time it lets you go.
func _tunnels(player: CharacterBody3D) -> void:
	if world.line == null or world.line.aboard != null or not player.is_on_floor(): return
	var tunnels: Array = world.plan.rail.tunnels
	for i in tunnels.size():
		var middle := (float(tunnels[i][0]) + float(tunnels[i][1])) * 0.5
		for side in [1.0, -1.0]:
			var there: Transform3D = world.plan.rail_frame(middle + 22.0 * side)
			var local: Vector3 = there.affine_inverse() * player.global_position
			if absf(local.x) > 1.2 or absf(local.z) > 4.0 or absf(local.y) > 4.0: continue
			if there.basis.x.dot(player.velocity) * side < 1.0: continue
			var times: int = turns.get(i, 0)
			if times >= 2:
				turns[i] = 0
				game._narrate("OUT, THEN", 2.0, 2)
				player.global_position += player.velocity.normalized() * 2.8
				return
			turns[i] = times + 1
			var back: Transform3D = world.plan.rail_frame(middle - 22.0 * side)
			var turned := back.basis * there.basis.inverse()
			player.global_position = back * local
			player.velocity = turned * player.velocity
			player.rotation.y += wrapf(back.basis.get_euler().y - there.basis.get_euler().y, -PI, PI)
			game._narrate(["YOU HAVE JUST BEEN HERE", "SO HAS HE"][times], 2.2, 2)
			return
