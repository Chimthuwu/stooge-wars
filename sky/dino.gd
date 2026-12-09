extends "res://sky/creature.gd"
# A raptor: unlike the monkeys, which only shove, it hunts. It prowls its own platform,
# charges when it sees you and bites. It cannot fly and cannot leave the platform, so the
# way to beat one is to keep moving and shoot it, or jump off. Its colours follow the biome.
# Shots reach it the same way as a monkey (group "sky_creatures", die() and take()).

const CHARGE := 6.8
const BITE := 12
const BITE_EVERY := 1.7
const SPOT := 19.0

var title := "HOSTILE RAPTOR"
var bite_wait := 0.0
var roared := false
var prowl_turn := 0.0
var prowl_wait := 0.0

# body, belly, accent (stripes, spines, eyes), per biome in the order of Biomes.
const COLOURS := [
	[Color(0.34, 0.27, 0.18), Color(0.55, 0.45, 0.3), Color(0.9, 0.55, 0.1)],
	[Color(0.12, 0.3, 0.1), Color(0.5, 0.55, 0.25), Color(1.0, 0.45, 0.05)],
	[Color(0.3, 0.08, 0.4), Color(0.55, 0.3, 0.6), Color(0.2, 1.0, 0.35)],
	[Color(0.45, 0.48, 0.46), Color(0.7, 0.72, 0.7), Color(1.0, 0.1, 0.3)],
	[Color(0.12, 0.2, 0.32), Color(0.3, 0.4, 0.5), Color(0.4, 0.8, 1.0)],
]

func setup(owner_game, world, kind: int, top: float, reach: Vector2) -> void:
	game = owner_game
	biome = kind
	floor_y = top
	half = (reach - Vector2(0.8, 0.8)).max(Vector2(0.2, 0.2))
	position = Vector3(randf_range(-half.x, half.x) * 0.6, top, randf_range(-half.y, half.y) * 0.6)
	collision_mask = 0
	add_to_group("sky_creatures")
	alpha = false
	bulk = 1.5
	hp = 14.0
	full = hp
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5 * bulk
	capsule.height = 1.3 * bulk
	shape.shape = capsule
	shape.position.y = 0.65 * bulk
	add_child(shape)
	rig = Node3D.new()
	add_child(rig)
	var palette: Array = COLOURS[clampi(kind, 0, COLOURS.size() - 1)]
	var skin: Material = Biomes.glow(palette[0])
	var belly: Material = Biomes.glow(palette[1])
	var accent: Material = Biomes.glow(palette[2])
	var tooth: Material = Biomes.glow(Color(0.9, 0.88, 0.8))
	var part := func(at: Vector3, size: Vector3, material: Material, tilt: float = 0.0, pitch: float = 0.0):
		var piece: MeshInstance3D = world.decoration(rig, at, world.box_mesh(size), material)
		piece.rotation.z = tilt
		piece.rotation.x = pitch
	# It faces -z, like the monkeys; the tail trails behind along +z.
	part.call(Vector3(0, 0.95, 0.1), Vector3(0.7, 0.72, 1.3), skin)
	part.call(Vector3(0, 0.78, -0.05), Vector3(0.5, 0.3, 1.1), belly)
	part.call(Vector3(0, 0.98, 1.0), Vector3(0.45, 0.42, 0.9), skin, 0.0, 0.1)
	part.call(Vector3(0, 0.9, 1.7), Vector3(0.3, 0.3, 0.8), skin, 0.0, 0.15)
	part.call(Vector3(0, 0.82, 2.3), Vector3(0.18, 0.18, 0.7), skin, 0.0, 0.2)
	part.call(Vector3(0, 1.4, -0.55), Vector3(0.36, 0.55, 0.4), skin, 0.0, -0.3)
	part.call(Vector3(0, 1.72, -0.95), Vector3(0.46, 0.42, 0.8), skin)
	part.call(Vector3(0, 1.5, -1.0), Vector3(0.4, 0.12, 0.65), belly)
	for side in [-1.0, 1.0]:
		part.call(Vector3(side * 0.3, 0.42, 0.15), Vector3(0.26, 0.85, 0.34), skin)
		part.call(Vector3(side * 0.3, 0.05, -0.05), Vector3(0.28, 0.1, 0.5), belly)
		part.call(Vector3(side * 0.4, 1.1, -0.5), Vector3(0.1, 0.1, 0.4), skin)
		part.call(Vector3(side * 0.22, 1.82, -1.18), Vector3(0.09, 0.09, 0.09), accent)
		for k in 3:
			part.call(Vector3(side * 0.12, 1.57, -1.15 + k * 0.17), Vector3(0.05, 0.1, 0.05), tooth)
	for k in 5:
		part.call(Vector3(0, 1.42 - k * 0.04, -0.1 + k * 0.42), Vector3(0.1, 0.28, 0.18), accent)
	world.Batch.merge(rig)
	rig.scale = Vector3.ONE * bulk
	var spot: Vector3 = (get_parent() as Node3D).position
	key = "%s:%s:raptor" % [game.get("arena_choice"), Vector3i(spot.round())]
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
	if absf(away.x) > 45.0 or absf(away.z) > 45.0 or absf(away.y) > 25.0:
		return
	age += delta
	bite_wait = maxf(0.0, bite_wait - delta)
	if flinch > 0.0:
		flinch -= delta
		rig.scale = Vector3.ONE * bulk * (1.0 + maxf(0.0, flinch) * 1.2)
	var flat := Vector3(away.x, 0, away.z)
	var sees := flat.length() < SPOT and away.y > -2.5 and away.y < 4.5
	var moving := false
	if sees:
		if not roared:
			roared = true
			game._narrate("RAPTOR!", 1.0, 2)
			game._play_cue_3d("impact", global_position)
		look_at(Vector3(player.global_position.x, global_position.y, player.global_position.z))
		if flat.length() > 1.9:
			_walk(flat, CHARGE * delta)
			moving = true
	else:
		roared = false
		# Prowling: turn now and then, walk the platform.
		prowl_wait -= delta
		if prowl_wait <= 0.0:
			prowl_wait = randf_range(1.5, 4.0)
			prowl_turn = randf() * TAU
		var heading := Vector3(cos(prowl_turn), 0, sin(prowl_turn))
		look_at(global_position + heading)
		_walk(heading, 1.6 * delta)
		moving = true
	rig.position.y = absf(sin(age * (11.0 if sees else 5.0))) * 0.1 if moving else 0.0
	if sees and bite_wait <= 0.0 and game.game_state == "playing" and flat.length() < 2.4 and absf(away.y) < 1.8:
		_bite(flat)

func _bite(toward: Vector3) -> void:
	bite_wait = BITE_EVERY
	var push := toward.normalized() if toward.length() > 0.05 else Vector3.FORWARD
	game.player.velocity = push * 7.0 + Vector3.UP * 5.0
	game._play_cue_3d("impact", global_position)
	game._player_damage(BITE, global_position, true)
