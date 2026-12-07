extends Node3D
# What every sky world shares: building round the player and clearing behind them, the
# pieces platforms are made of, and falling back in. A world has no shared layout. Each
# one writes its own build_home(), build_landmark() and fill_chunk().
# Chunks are generated from their own coordinates, so everyone in a room sees the same
# sky without sending it. Rules and later steps: PLAN-SKYWORLD.md.

const Biomes = preload("res://sky/biomes.gd")
const Creature = preload("res://sky/creature.gd")
const CHUNK := Vector3(44, 14, 44)
const AROUND := 3        # chunks built each side
const UP_DOWN := 3       # chunks built above and below
const PER_FRAME := 8     # how many new chunks a frame may build
const SEED := 7123
const FLOOR_HEIGHT := 6.0     # metres per platform number
const HOME_HEIGHT := 600.0    # platform 100
const LOWEST := 6.0           # the bottom, until the underground is built
const TOP := 840.0
const LOST_AFTER := 140.0     # metres fallen without touching anything
const PAD_BOOST := 30.0
const NEON := [Color(0.22, 1.0, 0.12), Color(0.68, 0.16, 1.0), Color(1.0, 0.36, 0.04), Color(1.0, 0.1, 0.55)]

var game
var chunks: Dictionary = {}   # Vector3i -> Node3D
var waiting: Array = []
var centre := Vector3i(99999, 0, 0)
var peak := HOME_HEIGHT
var home := Vector3(0, HOME_HEIGHT, 0)  # where you start: the top of this surface
var dark: StandardMaterial3D
var rims: Array = []
var cache: Dictionary = {}    # shared meshes and shapes, by kind and size
var biome := 0                # the one the player is in
var base_info: Dictionary = {}
var was_on_floor := true
var own_air: Array = []       # this world's fog and ambient colours

# ---------------------------------------------------------------- each world's own

func build_home() -> void:
	pass

func build_landmark() -> void:
	pass

func fill_chunk(_root: Node3D, _corner: Vector3, _key: Vector3i, _rng: RandomNumberGenerator) -> void:
	pass

# ---------------------------------------------------------------- setting up

func setup(owner_game) -> Dictionary:
	game = owner_game
	dark = game.ArenaBuilder.palette_material("deck")
	for color in NEON:
		rims.append(glow(color * 0.75))
	build_home()
	build_landmark()
	_stream(home, 10000)
	base_info = {
		"gravity": 30.0, "jump": 11.5, "air_jump": 10.0, "glide_fall": 3.0, "glide_seconds": 8.0,
		"dodge_speed": 12.0, "dodge_time": 0.2, "dodge_cooldown": 0.8,
		"player_spawn": home + Vector3(0, 1.2, 5), "bot_spawn": home + Vector3(0, 1.2, -5),
		"jump_pads": [], "ramps": [],
		"pickups": [
			{"pos": home + Vector3(-5, 0.7, 0), "kind": "health"},
			{"pos": home + Vector3(5, 0.7, 0), "kind": "ammo"},
			{"pos": home + Vector3(0, 0.7, 0), "kind": "flak"},
		],
	}
	return base_info

# The platform number at a height. The home platform is 100.
static func number_at(height: float) -> int:
	return floori(height / FLOOR_HEIGHT + 0.25)

static func glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material

static func matte(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material

# ---------------------------------------------------------------- streaming

func enter(next: int) -> void:
	if next == biome:
		return
	biome = next
	var data: Dictionary = Biomes.DATA[biome]
	game.arena_gravity = base_info.gravity * data.gravity
	game.arena_jump = base_info.jump * data.jump
	game.arena_air_jump = base_info.air_jump * data.jump
	if biome != Biomes.PLAIN:
		game._feedback("%s — %s" % [data.name, data.rule], 3.0, 3)

func _blend_air(delta: float) -> void:
	var air: Environment = game.world_environment.environment
	if own_air.is_empty():
		own_air = [air.fog_light_color, air.ambient_light_color]
	var data: Dictionary = Biomes.DATA[biome]
	var step := minf(1.0, delta * 1.6)
	air.fog_light_color = air.fog_light_color.lerp(own_air[0] if data.fog == null else data.fog, step)
	air.ambient_light_color = air.ambient_light_color.lerp(own_air[1] if data.ambient == null else data.ambient, step)

# Rockets and bullets that land on a monkey.
func splash(at: Vector3, radius: float) -> void:
	for creature in get_tree().get_nodes_in_group("sky_creatures"):
		if creature.global_position.distance_to(at - Vector3.UP * 0.6) < radius:
			creature.die()

func _process(_delta: float) -> void:
	if not game or not is_instance_valid(game.player):
		return
	var player: CharacterBody3D = game.player
	_stream(player.position, PER_FRAME)
	if game.game_state != "playing":
		peak = player.position.y
		return
	# A region takes hold when you land in it.
	if player.is_on_floor():
		enter(Biomes.at(player.position, home))
		# In the glitch each landing deals you a new jump, feeble or huge.
		if biome == Biomes.GLITCH and not was_on_floor:
			var luck := randf_range(0.6, 1.5)
			game.arena_jump = base_info.jump * luck
			game.arena_air_jump = base_info.air_jump * (2.1 - luck)
	was_on_floor = player.is_on_floor()
	_blend_air(_delta)
	if player.is_on_floor() or game.grapple_attached or game.gliding:
		peak = player.position.y
	peak = maxf(peak, player.position.y)
	# Miss everything and you drop back in from higher up, keeping your speed.
	if peak - player.position.y > LOST_AFTER or player.position.y < LOWEST:
		player.position.y = HOME_HEIGHT + 130.0 if player.position.y < LOWEST + 60.0 else player.position.y + LOST_AFTER * 0.8
		peak = player.position.y
		_stream(player.position, 10000)
		game._feedback("AROUND AGAIN", 1.6, 2)

# Builds what is near and drops what is far.
func _stream(around: Vector3, budget: int) -> void:
	var here := Vector3i((around / CHUNK).floor())
	if here != centre:
		centre = here
		waiting.clear()
		for x in range(-AROUND, AROUND + 1):
			for y in range(-UP_DOWN, UP_DOWN + 1):
				for z in range(-AROUND, AROUND + 1):
					var key := here + Vector3i(x, y, z)
					if not chunks.has(key):
						waiting.append(key)
		# Nearest first.
		waiting.sort_custom(func(a, b): return (a - here).length_squared() > (b - here).length_squared())
		for key in chunks.keys():
			var away: Vector3i = (key - here).abs()
			if away.x > AROUND + 1 or away.y > UP_DOWN + 1 or away.z > AROUND + 1:
				chunks[key].queue_free()
				chunks.erase(key)
	while budget > 0 and not waiting.is_empty():
		var key: Vector3i = waiting.pop_back()
		build_chunk(key)
		budget -= 1

func build_chunk(key: Vector3i) -> void:
	var root := Node3D.new()
	add_child(root)
	chunks[key] = root
	var corner := Vector3(key) * CHUNK
	if corner.y < LOWEST or corner.y > TOP:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, key.x, key.y, key.z])
	fill_chunk(root, corner, key, rng)
	for piece in root.get_children():
		if piece.has_meta("deck"):
			_settle(piece, rng)

# Gives a platform the look of its region, and sometimes a resident.
func _settle(deck: Node3D, rng: RandomNumberGenerator) -> void:
	var kind := Biomes.at(deck.position, home)
	if kind == Biomes.PLAIN:
		return
	var top: float = deck.get_meta("deck").x
	var half := Vector2(deck.get_meta("deck").y, deck.get_meta("deck").z)
	if deck.has_meta("edge"):
		deck.get_meta("edge").material_override = Biomes.glow(Biomes.edge_colour(kind, rng) * 0.8)
	Biomes.dress(self, deck, kind, top, half, rng)
	if minf(half.x, half.y) >= 2.5 and rng.randf() < 0.22:
		var creature = Creature.new()
		deck.add_child(creature)
		creature.setup(game, self, kind, top, half)

# ---------------------------------------------------------------- pieces

func _shared(key: Array, make: Callable):
	if not cache.has(key):
		cache[key] = make.call()
	return cache[key]

func _body(parent: Node3D, at: Vector3, turn: float, shape: Shape3D, mesh: Mesh, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = turn
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	# Thousands of pieces: shadows would draw every one twice.
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(visual)
	parent.add_child(body)
	return body

func decoration(parent: Node3D, at: Vector3, mesh: Mesh, material: Material, turn: float = 0.0) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	# Thousands of pieces: shadows would draw every one twice.
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.position = at
	visual.rotation.y = turn
	parent.add_child(visual)
	return visual

func box_mesh(size: Vector3) -> BoxMesh:
	return _shared(["box", size], func():
		var mesh := BoxMesh.new()
		mesh.size = size
		return mesh)

# A solid block, centred on `at`. rim: -1 for none.
func block(parent: Node3D, at: Vector3, size: Vector3, material: Material, rim: int = -1, turn: float = 0.0) -> StaticBody3D:
	var shape: BoxShape3D = _shared(["box_shape", size], func():
		var made := BoxShape3D.new()
		made.size = size
		return made)
	var body := _body(parent, at, turn, shape, box_mesh(size), material)
	if rim >= 0:
		body.set_meta("edge", decoration(body, Vector3.ZERO, _shared(["edge", size], func(): return _edge_mesh(size)), rims[rim]))
	if size.y <= 2.0 and minf(size.x, size.z) >= 2.0:
		body.set_meta("deck", Vector3(size.y * 0.5, size.x * 0.5, size.z * 0.5))
	return body

# A flat round platform: a leaf, a pod, a landing.
func disc(parent: Node3D, at: Vector3, radius: float, height: float, material: Material, rim: int = -1) -> StaticBody3D:
	var shape: CylinderShape3D = _shared(["disc_shape", radius, height], func():
		var made := CylinderShape3D.new()
		made.radius = radius
		made.height = height
		return made)
	var mesh: CylinderMesh = _shared(["disc", radius, height], func():
		var made := CylinderMesh.new()
		made.top_radius = radius
		made.bottom_radius = radius * 0.75
		made.height = height
		made.radial_segments = 9
		made.rings = 1
		return made)
	var body := _body(parent, at, 0.0, shape, mesh, material)
	if rim >= 0:
		var ring: TorusMesh = _shared(["ring", radius], func():
			var made := TorusMesh.new()
			made.inner_radius = radius - 0.1
			made.outer_radius = radius + 0.08
			made.rings = 18
			made.ring_segments = 4
			return made)
		body.set_meta("edge", decoration(body, Vector3(0, height * 0.5 - 0.05, 0), ring, rims[rim]))
	if height <= 2.0 and radius >= 3.0:
		body.set_meta("deck", Vector3(height * 0.5, radius * 0.7, radius * 0.7))
	return body

# The glowing edge of a block, as one piece so each platform costs two draws, not five.
func _edge_mesh(size: Vector3) -> ArrayMesh:
	var tool := SurfaceTool.new()
	var long := BoxMesh.new()
	long.size = Vector3(size.x + 0.12, 0.14, 0.14)
	var wide := BoxMesh.new()
	wide.size = Vector3(0.14, 0.14, size.z + 0.12)
	for side in [-1.0, 1.0]:
		tool.append_from(long, 0, Transform3D(Basis(), Vector3(0, size.y * 0.5 - 0.1, side * size.z * 0.5)))
		tool.append_from(wide, 0, Transform3D(Basis(), Vector3(side * size.x * 0.5, size.y * 0.5 - 0.1, 0)))
	return tool.commit()

# The platform number, painted on the surface whose top is `top` above the body.
func number(body: Node3D, top: float, color: Color, offset: Vector3 = Vector3.ZERO) -> void:
	var label := Label3D.new()
	label.text = str(number_at(body.position.y + top))
	label.modulate = color
	label.font_size = 160
	label.pixel_size = 0.012
	label.rotation.x = -PI * 0.5
	label.position = offset + Vector3(0, top + 0.03, 0)
	body.add_child(label)

# A bounce plate. It takes itself off the game's list when its chunk is cleared.
func pad(body: Node3D, local: Vector3, rim: int) -> void:
	var mesh: CylinderMesh = _shared(["pad"], func():
		var made := CylinderMesh.new()
		made.top_radius = 1.4
		made.bottom_radius = 1.6
		made.height = 0.18
		return made)
	var plate := decoration(body, local + Vector3(0, 0.09, 0), mesh, rims[rim])
	var entry := {"pos": body.position + body.basis * plate.position, "impulse": PAD_BOOST}
	game.jump_pads.append.call_deferred(entry)
	plate.tree_exiting.connect(func(): game.jump_pads.erase(entry))
