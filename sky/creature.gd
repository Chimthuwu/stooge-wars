extends CharacterBody3D
# One monkey, three personalities: in the jungle it charges and shoves, at the rave it
# dances with glow sticks and bumps you, in the glitch it stutters and jumps about.
# It keeps to its own platform. In a room, the longest-standing player near a monkey moves
# it for everyone, and hits are shared (mp.gd keeps the count).
# Far from the start some are alphas: bigger, tougher and they bite.

const Biomes = preload("res://sky/biomes.gd")
const SIGHT := 11.0
# Journey's climb holds troops of these (sky/hell_campaign.gd calls them up). The same animal with the
# same charge and shove, but it means it: it gets on the inside of you, rears up, and throws itself at
# you towards the nearest edge. The look is sky/hell_ape.gd.
const HELL := 99
const Ape = preload("res://sky/hell_ape.gd")
const HELL_SIGHT := 30.0
signal fallen                 # it died (not: it was put away)
var hell := false
var mood := "climb"       # hell only: climb (over the rim), stalk, wind, rush, spent
var mood_left := 0.0
var aim := Vector3.ZERO   # the way it has committed to
var keep := 1             # how many of its troop may go for you at once
var rim_from := Vector3.ZERO
var parts := {}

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

func setup(owner_game, world, kind: int, top: float, reach: Vector2, member: int = 0, big: bool = false) -> void:
	game = owner_game
	biome = kind
	floor_y = top
	lane = member * 2.4 + randf() * 0.8
	half = (reach - Vector2(0.5, 0.5)).max(Vector2(0.2, 0.2))
	position = Vector3(0, top, 0)
	collision_mask = 0
	if kind == HELL:
		# Shots hit them (the aim ray reads layer 8) but you never stand on one or get wedged behind one.
		collision_layer = 8
	add_to_group("sky_creatures")
	# Which are alphas comes from where they stand, so everyone agrees.
	var spot: Vector3 = (get_parent() as Node3D).position
	alpha = spot.distance_to(world.home) > 240.0 and minf(reach.x, reach.y) >= 3.0 and posmod(hash(Vector3i(spot)), 5) == 0
	bulk = 2.7 if alpha else 1.7
	hp = 14.0 if alpha else (4.0 if kind == Biomes.JUNGLE else 3.0)
	if kind == HELL:
		hell = true
		alpha = big
		bulk = 2.6 if alpha else 1.75
		hp = 18.0 if alpha else 5.0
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
	if hell:
		parts = Ape.build(rig, alpha)
	else:
		# Not a threat: they shove you and sap a little, so they are furred, not black with red eyes.
		var model := MeshInstance3D.new()
		model.mesh = _model(LOOKS[clampi(kind, 0, LOOKS.size() - 1)], alpha)
		model.material_override = _fur_material()
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(model)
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
	if hell:
		_hunt(delta, away)
		return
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

# ---------------------------------------------------------------- the hell monkeys' hunt

# Puts one over the rim: `from` is a point on the landing's edge, in the landing's own space. It hauls
# itself up and over, then joins in. `most` is how many of the troop may attack at the same time.
func climb_in(from: Vector3, delay: float, most: int) -> void:
	rim_from = from
	keep = most
	mood = "climb"
	mood_left = delay + 0.9
	position = from + Vector3.DOWN * 2.6
	visible = false

# The way off the landing from a point on it: straight out over the nearest side, easing to the corner
# when two sides are near. In the landing's own space (landings are never turned).
func edge_from(at: Vector3) -> Vector3:
	var gap := Vector2(half.x - absf(at.x), half.y - absf(at.z))
	var pull := Vector3(signf(at.x) / maxf(0.6, gap.x), 0, signf(at.z) / maxf(0.6, gap.y))
	if absf(gap.x - gap.y) > 3.0:
		pull = Vector3(signf(at.x), 0, 0) if gap.x < gap.y else Vector3(0, 0, signf(at.z))
	return pull.normalized() if pull.length() > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, lane)

func _mates() -> Array:
	return get_parent().get_children().filter(func(o): return o != self and o is CharacterBody3D and o.get("hell") and o.hp > 0.0)

func _on_deck(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -half.x, half.x), floor_y, clampf(p.z, -half.y, half.y))

func _hunt(delta: float, away: Vector3) -> void:
	mood_left = maxf(0.0, mood_left - delta)
	var flat := Vector3(away.x, 0, away.z)
	var gap := flat.length()
	var deck: Node3D = get_parent()
	var prey := deck.to_local(game.player.global_position)
	# On the landing with it: not sailing over on a pad's throw, and not already gone over the side.
	var here: bool = absf(prey.x) < half.x + 2.0 and absf(prey.z) < half.y + 2.0 and away.y > -1.2 and away.y < 3.2
	var wind := 0.0
	var rush := 0.0
	var moving := 0.0
	match mood:
		"climb":
			var u := 1.0 - mood_left / 0.9
			visible = u > 0.0
			if u > 0.0:
				# Up the side, then a hop in over the lip.
				var inward := -Vector3(signf(rim_from.x) if absf(rim_from.x) >= half.x - 0.1 else 0.0, 0, signf(rim_from.z) if absf(rim_from.z) >= half.y - 0.1 else 0.0)
				position = rim_from + inward * maxf(0.0, u - 0.6) * 4.0 + Vector3.UP * (lerpf(-2.6, 0.5, minf(1.0, u / 0.7)) if u < 0.7 else lerpf(0.5, 0.0, (u - 0.7) / 0.3))
				wind = 0.5 * (1.0 - u)
			if mood_left <= 0.0:
				position = _on_deck(position)
				_set_mood("stalk", 0.35 + 0.3 * absf(sin(lane * 3.0)))
		"stalk":
			if here:
				_stalk(delta, prey, gap)
				moving = 1.0
				var busy := _mates().filter(func(o): return o.mood in ["wind", "rush"]).size()
				if mood_left <= 0.0 and busy < keep and gap < 8.5 and gap > 1.6 and away.y < 1.6 and game.player.is_on_floor():
					_set_mood("wind", 0.8 if alpha else 0.6)
					game._play_cue_3d("growl", global_position)
		"wind":
			wind = 1.0 - mood_left / (0.8 if alpha else 0.6)
			# It follows you for the first part; then it has chosen, and you can step out of the way.
			if wind < 0.6 and gap > 0.1:
				aim = (flat / gap).lerp(edge_from(prey), 0.25).normalized()
			if mood_left <= 0.0:
				_set_mood("rush", 0.62)
		"rush":
			rush = 1.0
			position = _on_deck(position + aim * (17.0 if alpha else 15.0) * delta)
			# The landing may have been left behind by the charge: it stops at the rim, you do not.
			if here and away.y < 1.5 and gap < 0.85 * bulk and aim.dot(flat / maxf(gap, 0.01)) > -0.2:
				_hurl(prey)
				_set_mood("spent", 1.3)
			elif mood_left <= 0.0:
				_set_mood("spent", 1.0)
		"spent":
			# Missed, or done: down on its knuckles and open.
			wind = -0.25
			if mood_left <= 0.0:
				_set_mood("stalk", 0.5 + 0.5 * absf(sin(age)))
	if mood != "climb":
		position = _on_deck(position)
		var face := aim if mood in ["wind", "rush"] else flat
		if face.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-14.0 * delta))
	Ape.pose(parts, age + lane, moving, wind, rush, flinch > 0.0)

func _set_mood(next: String, seconds: float) -> void:
	mood = next
	mood_left = seconds

# Into place: each has its own bearing on a ring round you, but the ring is bent so that all of them are
# between you and the middle of the landing. From there, at you is also off the edge.
func _stalk(delta: float, prey: Vector3, gap: float) -> void:
	var out := edge_from(prey)
	var mates := _mates()
	var rank := 0
	for mate in mates:
		if mate.lane < lane:
			rank += 1
	var spread := (rank - mates.size() * 0.5) * 0.85
	var ring := 5.2 + 0.6 * sin(age * 0.9 + lane)
	var post := _on_deck(prey - out.rotated(Vector3.UP, spread) * ring)
	var to := post - position
	to.y = 0.0
	var step := to.normalized() * minf(to.length(), (9.0 if to.length() > 4.0 else 6.0) * delta)
	for mate in mates:
		var off: Vector3 = position - mate.position
		off.y = 0.0
		var room: float = 0.75 * (bulk + mate.bulk)
		if off.length() < room:
			step += (off.normalized() if off.length() > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, lane)) * 5.0 * delta
	# Never through you to get there: round.
	var ahead := (position + step) - Vector3(prey.x, position.y, prey.z)
	if ahead.length() < 2.4 and gap < 3.4:
		step += ahead.normalized() * 6.0 * delta
	position = _on_deck(position + step)

# The blow: along its charge, bent towards the edge you are nearest to. It takes your footing, not your
# second jump, so there is always one way back.
func _hurl(prey: Vector3) -> void:
	var push := (aim + edge_from(prey) * 0.9).normalized()
	var player: CharacterBody3D = game.player
	player.velocity = push * (23.0 if alpha else 18.0) + Vector3.UP * (9.0 if alpha else 7.5)
	game._play_cue_3d("mantle", global_position)
	game._player_damage(8 if alpha else 4, global_position, true)

# The hell kind is tall enough that a shot in the chest lands well over a metre from its feet, which is all
# the jungle's rule measures: for these, how far the shot was from the body itself.
func struck(at: Vector3, radius: float) -> bool:
	var low := global_position + Vector3.UP * 0.45 * bulk
	var near := Geometry3D.get_closest_point_to_segment(at, low, low + Vector3.UP * 0.4 * bulk)
	return near.distance_to(at) - 0.45 * bulk < radius * 0.5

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
	hp -= damage * game.weapon_power
	if hp > 0.0:
		flinch = 0.12
		return
	fallen.emit()
	if is_instance_valid(game.sky_world) and game.sky_world.wonder and not hell:
		game.sky_world.wonder.burst(global_position + Vector3.UP, game.sky_world.NEON[randi() % 4], 2.4 if alpha else 1.3)
	game._spawn_elimination_burst(global_position, false)
	game._play_cue_3d("impact", global_position)
	var shares: bool = by_you or (alpha and game.player.global_position.distance_to(global_position) < 40.0)
	if shares and is_instance_valid(game.sky_world) and game.sky_world.critters:
		game.sky_world.critters._reward(global_position + Vector3.UP, 3 if alpha else 1)
	queue_free()

# ---------------------------------------------------------------- the model

static var models := {}
static var fur_shader_material: StandardMaterial3D

static func _fur_material() -> StandardMaterial3D:
	if not fur_shader_material:
		var made := StandardMaterial3D.new()
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.roughness = 1.0
		made.rim_enabled = true
		made.rim = 0.35
		made.rim_tint = 0.4
		fur_shader_material = made
	return fur_shader_material

# One monkey as a single mesh, so a troop of them costs a draw call each: a hunched ape with
# long arms, a face with muzzle, brow and ears, bent legs and a curling tail. It faces -z.
static func _model(look: Array, strong: bool) -> ArrayMesh:
	var key := "%s%s" % [look, strong]
	if models.has(key):
		return models[key]
	var fur: Color = look[0].lightened(0.12) if strong else look[0]
	if fur.get_luminance() > 0.7:
		fur = fur.darkened(0.22)   # pale fur would blow out to a white shape
	var face: Color = look[1]
	var eye: Color = Color(1.0, 0.72, 0.1) if strong else look[2]
	var dark := fur.darkened(0.5)
	var belly := fur.lerp(face, 0.5)
	var white := Color(0.95, 0.92, 0.82)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 6
	var rod := CylinderMesh.new()
	rod.top_radius = 0.5
	rod.bottom_radius = 0.42
	rod.height = 1.0
	rod.radial_segments = 8
	rod.rings = 1
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	var parts: Array = []
	var blob := func(at: Vector3, size: Vector3, colour: Color, turn: Vector3 = Vector3.ZERO):
		parts.append([ball, Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), at), colour])
	var limb := func(a: Vector3, b: Vector3, width: float, colour: Color):
		var along := b - a
		var up := along.normalized()
		var tmp := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.95 else Vector3.FORWARD
		var side := tmp.cross(up).normalized()
		var depth := side.cross(up).normalized()
		parts.append([rod, Transform3D(Basis(side * width, along, depth * width), (a + b) * 0.5), colour])
	var pelvis := Vector3(0, 0.46, 0.05)
	blob.call(pelvis, Vector3(0.38, 0.32, 0.36), fur)
	blob.call(Vector3(0, 0.78, -0.02), Vector3(0.54, 0.58, 0.44), fur, Vector3(-0.3, 0, 0))
	blob.call(Vector3(0, 0.74, -0.17), Vector3(0.34, 0.38, 0.2), belly, Vector3(-0.3, 0, 0))
	var shoulders := Vector3(0.7, 0.36, 0.44) * (1.25 if strong else 1.0)
	blob.call(Vector3(0, 0.99, 0.0), shoulders, fur.darkened(0.12) if strong else fur, Vector3(-0.2, 0, 0))
	# The head, with a face set into the front of it.
	blob.call(Vector3(0, 1.13, -0.14), Vector3(0.4, 0.38, 0.38), fur)
	blob.call(Vector3(0, 1.1, -0.3), Vector3(0.3, 0.26, 0.17), face)
	blob.call(Vector3(0, 1.04, -0.39), Vector3(0.2, 0.15, 0.15), face.lightened(0.12))
	blob.call(Vector3(0, 1.21, -0.28), Vector3(0.36, 0.07, 0.13), dark)
	for s in [-1.0, 1.0]:
		blob.call(Vector3(s * 0.04, 1.06, -0.47), Vector3(0.04, 0.03, 0.03), dark)
		blob.call(Vector3(s * 0.088, 1.155, -0.32), Vector3(0.1, 0.1, 0.07), white)
		blob.call(Vector3(s * 0.088, 1.155, -0.355), Vector3(0.055, 0.06, 0.04), eye)
		blob.call(Vector3(s * 0.25, 1.15, -0.1), Vector3(0.17, 0.2, 0.09), fur)
		blob.call(Vector3(s * 0.255, 1.15, -0.065), Vector3(0.1, 0.13, 0.06), face)
		# Long arms hanging forward to the knuckles, dark hands.
		var shoulder := Vector3(s * 0.38, 0.96, -0.02)
		var elbow := Vector3(s * 0.55, 0.6, -0.1)
		var hand := Vector3(s * 0.52, 0.27, -0.3)
		blob.call(shoulder, Vector3(0.26, 0.26, 0.26), fur)
		limb.call(shoulder, elbow, 0.17, fur)
		blob.call(elbow, Vector3(0.15, 0.15, 0.15), fur)
		limb.call(elbow, hand, 0.14, fur)
		blob.call(hand + Vector3(0, -0.03, -0.03), Vector3(0.2, 0.17, 0.22), dark)
		# Bent legs and big feet.
		var hip := Vector3(s * 0.17, 0.47, 0.05)
		var knee := Vector3(s * 0.26, 0.25, -0.1)
		var foot := Vector3(s * 0.23, 0.06, -0.2)
		limb.call(hip, knee, 0.2, fur)
		blob.call(knee, Vector3(0.18, 0.18, 0.18), fur)
		limb.call(knee, foot, 0.15, fur)
		blob.call(foot + Vector3(0, 0, -0.07), Vector3(0.18, 0.1, 0.3), dark)
	# A tail that rises behind it and curls over.
	var before := Vector3(0, 0.42, 0.18)
	for i in range(1, 10):
		var t := i / 9.0
		var here := Vector3(0, 0.42 + 0.68 * t * t, 0.18 + 0.52 * sin(t * 2.3))
		var width := 0.13 - 0.06 * t
		limb.call(before, here, width, fur if i < 9 else face)
		blob.call(here, Vector3.ONE * width * (1.05 if i < 9 else 1.5), fur if i < 9 else face)
		before = here
	if strong:
		blob.call(Vector3(0, 1.33, -0.12), Vector3(0.14, 0.2, 0.36), dark)
		for s in [-1.0, 1.0]:
			parts.append([cone, Transform3D(Basis.from_euler(Vector3(PI, 0, 0)) * Basis.from_scale(Vector3(0.05, 0.13, 0.05)), Vector3(s * 0.07, 0.95, -0.45)), white])
			blob.call(Vector3(s * 0.46, 1.12, 0.08), Vector3(0.3, 0.3, 0.3), fur.darkened(0.12))
	models[key] = _bake(parts)
	return models[key]

static func _bake(parts: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var order := PackedInt32Array()
	for part in parts:
		var arrays: Array = part[0].get_mesh_arrays()
		var place: Transform3D = part[1]
		var normal_basis := place.basis.inverse().transposed()
		var base := points.size()
		for point in arrays[Mesh.ARRAY_VERTEX]:
			points.append(place * point)
			colours.append(part[2])
		for normal in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((normal_basis * normal).normalized())
		for index in arrays[Mesh.ARRAY_INDEX]:
			order.append(base + index)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colours
	data[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return made
