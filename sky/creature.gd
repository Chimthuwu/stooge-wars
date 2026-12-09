extends CharacterBody3D
# One monkey, three personalities: in the jungle it charges and shoves, at the rave it
# dances with glow sticks and bumps you, in the glitch it stutters and jumps about.
# It keeps to its own platform. In a room, the longest-standing player near a monkey moves
# it for everyone, and hits are shared (mp.gd keeps the count).
# Far from the start some are alphas: bigger, tougher and they bite.

const Biomes = preload("res://sky/biomes.gd")
const SIGHT := 11.0

var game
var biome := Biomes.JUNGLE
var half := Vector2.ONE   # the platform's reach, in its local space
var floor_y := 0.0
var wait := 0.0
var blink := 0.0
var age := 0.0
var rig: Node3D
var hp := 3.0
var full := 3.0
var alpha := false
var bulk := 1.0
var flinch := 0.0
var key := ""             # the same on every machine
var net_at := Vector3.INF
var tell_wait := 0.0
var lane := 0.0           # where on a ring round you it goes, so a troop surrounds you and does not stack up

# fur, face and eyes, in the order of Biomes.
const LOOKS := [
	[Color(0.3, 0.19, 0.1), Color(0.55, 0.4, 0.27), Color(0.05, 0.03, 0.02)],
	[Color(0.3, 0.19, 0.1), Color(0.55, 0.4, 0.27), Color(0.05, 0.03, 0.02)],
	[Color(0.42, 0.12, 0.5), Color(0.8, 0.5, 0.85), Color(0.05, 0.03, 0.02)],
	[Color(0.5, 0.52, 0.5), Color(0.75, 0.78, 0.75), Color(0.05, 0.03, 0.02)],
	[Color(0.3, 0.19, 0.1), Color(0.55, 0.4, 0.27), Color(0.05, 0.03, 0.02)],
	[Color(0.82, 0.86, 0.92), Color(0.55, 0.68, 0.8), Color(0.04, 0.05, 0.1)],
	[Color(0.9, 0.3, 0.7), Color(0.3, 0.9, 0.8), Color(0.1, 0.0, 0.2)],
	[Color(0.1, 0.7, 0.4), Color(0.95, 0.9, 0.2), Color(0.0, 0.05, 0.1)],
	[Color(0.1, 0.06, 0.06), Color(0.6, 0.5, 0.45), Color(1.0, 0.1, 0.05)],
]

func setup(owner_game, world, kind: int, top: float, reach: Vector2, member: int = 0) -> void:
	game = owner_game
	biome = kind
	floor_y = top
	lane = member * 2.4 + randf() * 0.8
	half = (reach - Vector2(0.5, 0.5)).max(Vector2(0.2, 0.2))
	position = Vector3(0, top, 0)
	collision_mask = 0
	add_to_group("sky_creatures")
	# Which are alphas comes from where they stand, so everyone agrees.
	var spot: Vector3 = (get_parent() as Node3D).position
	alpha = spot.distance_to(world.home) > 240.0 and minf(reach.x, reach.y) >= 3.0 and posmod(hash(Vector3i(spot)), 5) == 0
	bulk = 2.7 if alpha else 1.7
	hp = 14.0 if alpha else (4.0 if kind == Biomes.JUNGLE else 3.0)
	full = hp
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45 * bulk
	capsule.height = 1.3 * bulk
	shape.shape = capsule
	shape.position.y = 0.65 * bulk
	add_child(shape)
	rig = Node3D.new()
	add_child(rig)
	# Not a threat: they shove you and sap a little, so they are furred, not black with red eyes.
	var look: Array = LOOKS[clampi(kind, 0, LOOKS.size() - 1)]
	var fur: Material = Biomes.glow(look[0] * (1.2 if alpha else 1.0))
	var face: Material = Biomes.glow(look[1])
	var eye: Material = Biomes.glow(look[2] if not alpha else Color(1.0, 0.7, 0.1))
	var part := func(at: Vector3, size: Vector3, material: Material, tilt: float = 0.0):
		var piece: MeshInstance3D = world.decoration(rig, at, world.box_mesh(size), material)
		piece.rotation.z = tilt
	part.call(Vector3(0, 0.6, 0), Vector3(0.55, 0.6, 0.4), fur)
	part.call(Vector3(0, 1.1, -0.04), Vector3(0.46, 0.4, 0.4), fur)
	part.call(Vector3(0, 1.06, -0.25), Vector3(0.3, 0.22, 0.04), face)
	for side in [-1.0, 1.0]:
		part.call(Vector3(side * 0.09, 1.15, -0.26), Vector3(0.1, 0.08, 0.03), eye)
		part.call(Vector3(side * 0.3, 1.16, 0), Vector3(0.14, 0.18, 0.08), face)
		part.call(Vector3(side * 0.18, 0.17, 0), Vector3(0.18, 0.34, 0.22), fur)
		part.call(Vector3(side * 0.42, 0.62, -0.06), Vector3(0.14, 0.62, 0.16), fur, side * 0.35)
	part.call(Vector3(0, 0.7, 0.38), Vector3(0.1, 0.1, 0.45), fur)
	if alpha:
		for side in [-1.0, 1.0]:
			part.call(Vector3(side * 0.2, 1.4, 0), Vector3(0.09, 0.3, 0.09), eye, -side * 0.5)
	world.Batch.merge(rig)
	rig.scale = Vector3.ONE * bulk
	key = "%s:%s" % [game.get("arena_choice"), Vector3i(spot.round())] + (":%d" % member if member > 0 else "")
	# Hurt or killed by someone before this platform was built here.
	if game.get("mp") and game.mp.connected():
		hp -= game.mp.monkey_damage(key)
		if hp <= 0.0:
			queue_free()

func _process(delta: float) -> void:
	if not game:
		return
	var shared: bool = game.mp.connected()
	if game.game_state != "playing" and not (shared and game.game_state == "paused"):
		return
	var player: CharacterBody3D = game.player
	var away := player.global_position - global_position
	if absf(away.x) > 40.0 or absf(away.z) > 40.0 or absf(away.y) > 25.0:
		return
	age += delta
	if flinch > 0.0:
		flinch -= delta
		rig.scale = Vector3.ONE * bulk * (1.0 + maxf(0.0, flinch) * 2.0)
	wait = maxf(0.0, wait - delta)
	var mine := away
	var prey: Vector3 = player.global_position
	var leads := true
	var watched := false
	if shared:
		# Whoever is lowest in the room and close enough moves it; it goes for the nearest.
		var lowest: int = game.mp.my_id
		for id in game.mp.peers:
			var p: Dictionary = game.mp.peers[id]
			var gap: Vector3 = p.position - global_position
			if not p.playing or absf(gap.x) > 38.0 or absf(gap.z) > 38.0 or absf(gap.y) > 23.0:
				continue
			lowest = mini(lowest, id)
			watched = true
			if gap.length_squared() < (prey - global_position).length_squared():
				prey = p.position
		leads = lowest == game.mp.my_id
		away = prey - global_position
	var flat := Vector3(away.x, 0, away.z)
	var near := flat.length() < SIGHT and away.y > -1.5 and away.y < 3.0
	if near and flat.length_squared() > 0.01:
		look_at(Vector3(prey.x, global_position.y, prey.z))
		_apart(delta)
	match biome:
		Biomes.JUNGLE:
			if leads and near and wait <= 0.4:
				_walk(_goal(flat), 6.5 * delta)
			rig.position.y = absf(sin(age * 9.0)) * 0.12 if near else 0.0
		Biomes.RAVE:
			if leads and near:
				_walk(_goal(flat), 2.5 * delta)
			rig.rotation.y += delta * 3.5
			rig.position.y = absf(sin(age * 7.0)) * 0.35
		Biomes.SNOW:
			# Charges like the jungle's, but on ice it overshoots.
			if leads and near and wait <= 0.4:
				_walk(_goal(flat), 7.5 * delta)
		Biomes.PSYCH:
			if leads and near:
				_walk(_goal(flat), 3.2 * delta)
			rig.rotation.y = sin(age * 1.7) * 0.8
			rig.position.y = 0.3 + sin(age * 2.1) * 0.25
		Biomes.ARCADE:
			# Moves in jerks, like a sprite on a slow frame rate.
			if leads and near and int(age * 7.0) % 2 == 0:
				_walk(_goal(flat), 11.0 * delta)
			rig.position.y = float(int(age * 7.0) % 2) * 0.18
		Biomes.HORROR:
			# It does not hurry. It is simply always nearer.
			if leads and near and wait <= 0.4:
				_walk(_goal(flat), 4.4 * delta)
			rig.position.y = 0.0
			rig.rotation.z = sin(age * 0.9) * 0.1
		Biomes.GLITCH:
			blink -= delta
			if leads and blink <= 0.0:
				blink = randf_range(0.5, 1.6)
				position = Vector3(randf_range(-half.x, half.x), floor_y, randf_range(-half.y, half.y))
				if near and randf() < 0.35 and wait <= 0.0:
					global_position = Vector3(prey.x + randf_range(-0.8, 0.8), global_position.y, prey.z + randf_range(-0.8, 0.8))
			rig.scale = (Vector3(randf_range(0.8, 1.2), randf_range(0.85, 1.15), 1) if randf() < 0.1 else Vector3.ONE) * bulk
	if shared:
		if not leads:
			if net_at != Vector3.INF:
				position = net_at if position.distance_to(net_at) > 3.0 else position.lerp(net_at, 1.0 - exp(-12.0 * delta))
		elif near and watched:
			tell_wait -= delta
			if tell_wait <= 0.0:
				tell_wait = 0.15
				game.mp.send({"t": "mm", "k": key, "x": snappedf(position.x, 0.01), "z": snappedf(position.z, 0.01)})
		away = mine
		flat = Vector3(away.x, 0, away.z)
	if game.game_state == "playing" and wait <= 0.0 and flat.length() < 1.35 * bulk and absf(away.y) < 1.6:
		_shove(flat)

# Where to head: a point on a ring round the prey, so a troop closes in from every side.
func _goal(flat: Vector3) -> Vector3:
	if flat.length() < 2.2 * bulk:
		return flat
	return flat + Vector3(cos(lane), 0.0, sin(lane)) * 1.6 * bulk

func _apart(delta: float) -> void:
	var mates := get_parent().get_children()
	for other in mates:
		if other == self or not (other is CharacterBody3D) or not other.is_in_group("sky_creatures"):
			continue
		var gap: Vector3 = position - (other as Node3D).position
		gap.y = 0.0
		if gap.length() < 1.5 * bulk:
			position += (gap.normalized() if gap.length() > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, lane)) * 4.0 * delta
	position.x = clampf(position.x, -half.x, half.x)
	position.z = clampf(position.z, -half.y, half.y)

func _walk(toward: Vector3, step: float) -> void:
	var platform: Node3D = get_parent()
	var move := platform.global_transform.basis.inverse() * toward.normalized() * step
	position.x = clampf(position.x + move.x, -half.x, half.x)
	position.z = clampf(position.z + move.z, -half.y, half.y)

func _shove(toward: Vector3) -> void:
	wait = 1.6
	var push := toward.normalized() if toward.length() > 0.05 else Vector3.FORWARD
	var force := 8.0 if biome == Biomes.RAVE else 15.0
	game.player.velocity = push * force + Vector3.UP * 8.0
	game._play_cue_3d("mantle", global_position)
	game._narrate("ALPHA MONKEY!" if alpha else "MONKEY!", 0.9, 2)
	game._player_damage(5 if alpha else 2, global_position, true)

# One hit from a shot or blast near it (sky/base.gd splash).
func die() -> void:
	if hp <= 0.0:
		return
	var damage: float = [1.0, 8.0, 1.0, 7.0, 0.9, 9.0, 0.7, 3.0, 8.0, 14.0][game.selected_weapon]
	if game.fury_time > 0.0:
		damage *= 2.0
	game._trigger_hitmarker()
	if game.mp.connected():
		game.mp.hit_monkey(key, damage)
	take(damage, true)

# by_you: the drop goes to whoever finished it; an alpha's to all who are near.
func take(damage: float, by_you: bool) -> void:
	if hp <= 0.0:
		return
	hp -= damage
	if hp > 0.0:
		flinch = 0.12
		return
	if is_instance_valid(game.sky_world) and game.sky_world.wonder:
		game.sky_world.wonder.burst(global_position + Vector3.UP, game.sky_world.NEON[randi() % 4], 2.4 if alpha else 1.3)
	game._spawn_elimination_burst(global_position, false)
	game._play_cue_3d("impact", global_position)
	var shares: bool = by_you or (alpha and game.player.global_position.distance_to(global_position) < 40.0)
	if shares and is_instance_valid(game.sky_world) and game.sky_world.critters:
		game.sky_world.critters._reward(global_position + Vector3.UP, 3 if alpha else 1)
	queue_free()
