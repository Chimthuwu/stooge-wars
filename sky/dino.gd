extends "res://sky/creature.gd"
# A mount that hunts. Unlike the monkeys, which only shove, it goes for you. It cannot leave
# its platform, so the way to beat one is to keep moving and shoot it, or jump off.
# It is a HOVER RIDER on a bike everywhere, and a RAPTOR again whenever the world is jungle:
# land on a jungle platform and every rider in view turns back into the dinosaur it was.
# Shots reach it the same way as a monkey (group "sky_creatures", die() and take()).

const RAPTOR := 0
const RIDER := 1

const CHARGE := 6.8
const BITE := 12
const BITE_EVERY := 1.7
const SPOT := 19.0
const RIDE_SPEED := 10.5
const RAM := 14
const RAM_EVERY := 1.5

var title := "HOVER RIDER"
var form := -1
var world_ref
var palette: Array = []
var bite_wait := 0.0
var roared := false
var prowl_turn := 0.0
var prowl_wait := 0.0
var retreat := 0.0   # a rider swings away after a pass, then comes round again
var lean := 0.0

# body, trim, accent (stripes, lights, visors), per biome in the order of Biomes.
const COLOURS := [
	[Color(0.34, 0.27, 0.18), Color(0.55, 0.45, 0.3), Color(0.9, 0.55, 0.1)],
	[Color(0.12, 0.3, 0.1), Color(0.5, 0.55, 0.25), Color(1.0, 0.45, 0.05)],
	[Color(0.3, 0.08, 0.4), Color(0.55, 0.3, 0.6), Color(0.2, 1.0, 0.35)],
	[Color(0.45, 0.48, 0.46), Color(0.7, 0.72, 0.7), Color(1.0, 0.1, 0.3)],
	[Color(0.12, 0.2, 0.32), Color(0.3, 0.4, 0.5), Color(0.4, 0.8, 1.0)],
	[Color(0.8, 0.85, 0.92), Color(0.55, 0.68, 0.8), Color(0.3, 0.8, 1.0)],
	[Color(0.8, 0.2, 0.65), Color(0.25, 0.8, 0.8), Color(1.0, 0.9, 0.2)],
	[Color(0.05, 0.2, 0.6), Color(0.1, 0.7, 0.4), Color(1.0, 0.9, 0.1)],
	[Color(0.12, 0.05, 0.05), Color(0.4, 0.35, 0.3), Color(1.0, 0.1, 0.05)],
]

func setup(owner_game, world, kind: int, top: float, reach: Vector2, _member: int = 0, _big: bool = false) -> void:
	game = owner_game
	world_ref = world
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
	palette = COLOURS[clampi(kind, 0, COLOURS.size() - 1)]
	_build(RIDER if world.biome != Biomes.JUNGLE else RAPTOR)
	var spot: Vector3 = (get_parent() as Node3D).position
	key = "%s:%s:raptor" % [game.get("arena_choice"), Vector3i(spot.round())]
	if game.get("mp") and game.mp.connected():
		hp -= game.mp.monkey_damage(key)
		if hp <= 0.0:
			queue_free()

# Builds the body for a form, replacing the old one.
func _build(which: int) -> void:
	if rig and is_instance_valid(rig):
		rig.queue_free()
	form = which
	title = "HOSTILE RAPTOR" if which == RAPTOR else "HOVER RIDER"
	rig = Node3D.new()
	add_child(rig)
	var skin: Material = Biomes.glow(palette[0])
	var belly: Material = Biomes.glow(palette[1])
	var accent: Material = Biomes.glow(palette[2])
	var tooth: Material = Biomes.glow(Color(0.9, 0.88, 0.8))
	var part := func(at: Vector3, size: Vector3, material: Material, tilt: float = 0.0, pitch: float = 0.0):
		var piece: MeshInstance3D = world_ref.decoration(rig, at, world_ref.box_mesh(size), material)
		piece.rotation.z = tilt
		piece.rotation.x = pitch
	# Both face -z, like the monkeys.
	if which == RAPTOR:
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
	else:
		# The bike: a low hull, a nose, a fin, glowing under-plates, and a rider leaning into it.
		part.call(Vector3(0, 0.55, 0.1), Vector3(0.62, 0.28, 2.0), skin)
		part.call(Vector3(0, 0.62, -1.15), Vector3(0.5, 0.2, 0.7), skin, 0.0, -0.18)
		part.call(Vector3(0, 0.98, 1.15), Vector3(0.08, 0.6, 0.55), belly)
		part.call(Vector3(0, 0.32, 0.1), Vector3(0.5, 0.08, 1.8), accent)
		for z in [-0.7, 0.85]:
			part.call(Vector3(0, 0.24, z), Vector3(0.9, 0.05, 0.7), accent)
		part.call(Vector3(0, 1.1, -0.55), Vector3(0.95, 0.07, 0.09), belly)
		for side in [-1.0, 1.0]:
			part.call(Vector3(side * 0.18, 0.8, -0.55), Vector3(0.07, 0.5, 0.07), belly)
			part.call(Vector3(side * 0.2, 0.92, 0.3), Vector3(0.17, 0.52, 0.6), skin)
			part.call(Vector3(side * 0.32, 1.28, -0.2), Vector3(0.12, 0.12, 0.7), belly)
			part.call(Vector3(side * 0.34, 0.55, 1.2), Vector3(0.1, 0.14, 0.35), accent)
		part.call(Vector3(0, 1.45, 0.3), Vector3(0.48, 0.65, 0.36), belly, 0.0, -0.35)
		part.call(Vector3(0, 1.98, -0.12), Vector3(0.42, 0.42, 0.44), skin)
		part.call(Vector3(0, 1.98, -0.36), Vector3(0.36, 0.14, 0.05), accent)
		part.call(Vector3(0, 0.62, -1.52), Vector3(0.22, 0.14, 0.05), tooth)
	world_ref.Batch.merge(rig)
	rig.scale = Vector3.ONE * bulk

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
	# Jungle makes it a dinosaur; anywhere else it is a rider.
	var wanted := RAPTOR if (is_instance_valid(world_ref) and world_ref.biome == Biomes.JUNGLE and not world_ref.on_moon) else RIDER
	if wanted != form:
		_build(wanted)
		if is_instance_valid(world_ref) and world_ref.wonder:
			world_ref.wonder.burst(global_position + Vector3.UP * 1.2, palette[2], 2.2)
		game._play_cue_3d("impact", global_position)
		game._narrate("IT CHANGES" if wanted == RAPTOR else "IT RIDES", 0.9, 2)
	age += delta
	bite_wait = maxf(0.0, bite_wait - delta)
	if flinch > 0.0:
		flinch -= delta
		rig.scale = Vector3.ONE * bulk * (1.0 + maxf(0.0, flinch) * 1.2)
	var flat := Vector3(away.x, 0, away.z)
	var sees := flat.length() < SPOT and away.y > -2.5 and away.y < 4.5
	if form == RAPTOR:
		_raptor(delta, away, flat, sees, player)
	else:
		_rider(delta, away, flat, sees, player)

func _raptor(delta: float, away: Vector3, flat: Vector3, sees: bool, player: CharacterBody3D) -> void:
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
	rig.rotation.z = 0.0
	if sees and bite_wait <= 0.0 and game.game_state == "playing" and flat.length() < 2.4 and absf(away.y) < 1.8:
		_bite(flat)

# Passes at you at speed, hits once, swings away and comes round again.
func _rider(delta: float, away: Vector3, flat: Vector3, sees: bool, _player: CharacterBody3D) -> void:
	retreat = maxf(0.0, retreat - delta)
	var heading := Vector3.ZERO
	if sees:
		if not roared:
			roared = true
			game._narrate("HOVER RIDER!", 1.0, 2)
			game._play_cue_3d("impact", global_position)
		if retreat > 0.0:
			heading = -flat.normalized().rotated(Vector3.UP, 0.7)
		else:
			heading = flat
		look_at(global_position + heading)
		_walk(heading, RIDE_SPEED * delta)
	else:
		roared = false
		prowl_wait -= delta
		if prowl_wait <= 0.0:
			prowl_wait = randf_range(1.2, 3.0)
			prowl_turn = randf() * TAU
		heading = Vector3(cos(prowl_turn), 0, sin(prowl_turn))
		look_at(global_position + heading)
		_walk(heading, 4.0 * delta)
	# It hovers a little above the deck and banks into its turns.
	rig.position.y = 0.4 + sin(age * 3.2) * 0.07
	lean = lerpf(lean, clampf(sin(age * 1.3) * 0.2 if not sees else 0.0, -0.3, 0.3), minf(1.0, delta * 4.0))
	rig.rotation.z = lean
	if sees and retreat <= 0.0 and bite_wait <= 0.0 and game.game_state == "playing" and flat.length() < 2.7 and absf(away.y) < 2.0:
		_ram(flat)

func _ram(toward: Vector3) -> void:
	bite_wait = RAM_EVERY
	retreat = 0.9
	var push := toward.normalized() if toward.length() > 0.05 else Vector3.FORWARD
	game.player.velocity = push * 13.0 + Vector3.UP * 6.0
	game._play_cue_3d("impact", global_position)
	game._player_damage(RAM, global_position, true)

func _bite(toward: Vector3) -> void:
	bite_wait = BITE_EVERY
	var push := toward.normalized() if toward.length() > 0.05 else Vector3.FORWARD
	game.player.velocity = push * 7.0 + Vector3.UP * 5.0
	game._play_cue_3d("impact", global_position)
	game._player_damage(BITE, global_position, true)
