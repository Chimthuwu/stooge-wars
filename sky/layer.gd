extends Node3D
# What sky/base.gd asks of a layer: paths.gd, depths.gd and space.gd. Override what you
# need. Each is a child of the world at the origin, so positions are world positions.
# Platforms are made with world.block/disc/number/pad; moving or permanent things are
# children of the layer, streamed things go on the chunk root given to fill_chunk().
# Same for every player: seed everything from coordinates or world.SEED.

var world
var game

# Once, after the world, climb and moon exist and before any chunk is filled.
func setup(owner_world) -> void:
	world = owner_world
	game = world.game

# Pickups to add to the level: {"pos": Vector3, "kind": "health"/"ammo"/"flak"/...}.
func pickups() -> Array:
	return []

# Whether this place is ruled by this layer. (Never asked of paths.)
func owns(_at: Vector3) -> bool:
	return false

# Fill one chunk (world.CHUNK in size, low corner `corner`). rng is seeded from the key.
func fill_chunk(_root: Node3D, _corner: Vector3, _key: Vector3i, _rng: RandomNumberGenerator) -> void:
	pass

# Every frame, wherever the player is.
func update(_delta: float, _player_at: Vector3) -> void:
	pass

# After a respawn.
func reset() -> void:
	pass

# Movement in an owned place, as multipliers on gravity 30, jump 11.5, second jump 10:
# {"gravity": 1.0, "jump": 1.0, "air_jump": 1.0}. Empty: the ordinary biome rules.
func rules(_at: Vector3) -> Dictionary:
	return {}

# A further per-position gravity multiplier in an owned place, read every physics frame.
func gravity_scale(_at: Vector3) -> float:
	return 1.0

# Which of the Biomes (0..3) an owned place counts as, for motes and creatures.
func biome_at(_at: Vector3) -> int:
	return 0

# Overrides for the air in an owned place. Any of: fog (Color), ambient (Color),
# energy, density, space (0..1 black sky and stars), open (0..1), sky_cover (0..1 the
# sky buried in fog), far (camera distance), trip ([Color, Color] sky shapes).
func air(_at: Vector3) -> Dictionary:
	return {}

# Shown on the HUD in an owned place.
func region_name(_at: Vector3) -> String:
	return ""

# Which creatures appear on their own round a place: names from Critters.KINDS.
# null: the usual ones. []: none.
func creature_pool(_at: Vector3):
	return null

# -1: the usual rule. 0: do not loop here. 1: loop now. `fallen` is metres since the
# last footing (or highest point since).
func fall_loops(_at: Vector3, _fallen: float) -> int:
	return -1

# Where a loop from here puts you. INF: the usual place, high up at moon height.
func loop_to(_at: Vector3) -> Vector3:
	return Vector3.INF

# Draw one of each new kind of material under `sample` near `near`, so a browser
# builds its shaders behind the loading screen.
static func warm(_sample: Node3D, _near: Vector3) -> void:
	pass
