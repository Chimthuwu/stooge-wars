extends Node3D
# What every sky world shares: building round the player and clearing behind them, the
# pieces platforms are made of, and falling back in. A world has no shared layout. Each
# one writes its own build_home(), build_landmark() and fill_chunk().
# Chunks are generated from their own coordinates, so everyone in a room sees the same
# sky without sending it. Rules and later steps: PLAN-SKYWORLD.md.

const Biomes = preload("res://sky/biomes.gd")
const Creature = preload("res://sky/creature.gd")
const Dino = preload("res://sky/dino.gd")
const Air = preload("res://sky/air.gd")
const Far = preload("res://sky/far.gd")
const Moon = preload("res://sky/moon.gd")
const Climb = preload("res://sky/climb.gd")
const Critters = preload("res://sky/critters.gd")
const Paths = preload("res://sky/paths.gd")
const Depths = preload("res://sky/depths.gd")
const Space = preload("res://sky/space.gd")
const Batch = preload("res://sky/batch.gd")
const Wonder = preload("res://sky/wonder.gd")
const Journey = preload("res://sky/journey.gd")
const CHUNK := Vector3(44, 14, 44)
const AROUND := 3        # chunks built each side
const UP_DOWN := 3       # chunks kept above; the fall direction gets extra lead
const FALL_AHEAD := 10   # chunks kept below while falling quickly (140 m)
const LOOK_DOWN := 6     # chunks kept below while looking steeply down (84 m)
const LOOK_DOWN_HIGH := 14  # and, looking down from high up, a deeper column of detailed geometry (196 m)
const PER_FRAME := 8     # normal chunk-build budget
const FALL_FRAME_BUDGET := 16 # extra build budget when a fast fall needs ground sooner
const CAMERA_FAR := 10000.0
const SEED := 7123
const FLOOR_HEIGHT := 6.0     # metres per platform number, from platform 0 up
const DEEP_HEIGHT := 3.0      # metres per platform number below 0: -666 is at y = -1998
const HELL_FROM := -800       # hell begins after the horror descent and the Black Gate
const HOME_HEIGHT := 600.0    # platform 100
const SURFACE_FROM := 14.0    # chunks and places below this belong to sky/depths.gd
const DEEPEST := -3072.0      # platform -1024; under this you always come round again
const BARE_BELOW := 60.0
const BARE_FROM := 230.0
const TOP := 840.0            # where building stops; above it only the way to the moon
const SPACE_FROM := 1230.0    # the sky starts turning black here
const SPACE_FULL := 1430.0
const LOST_DEEP := 700.0      # metres fallen below ground without touching anything
const HIDE_SURFACE := -60.0   # deeper than this the city, tree, climb and moon are not drawn
const DROP_AWAY := 420.0      # how far from home, on the far side from the moon, you come back in
const DROP_HEIGHT := 960.0    # with the moon overhead: come back in just over the tallest tower...
const DROP_RADIUS := 75.0     # ...somewhere above the middle, and fall into the world
const FASTEST_FALL := 70.0   # endless falling would otherwise speed up without end
# Four worn trim colours; what a platform actually gets comes from sky/journey.gd.
const NEON := [Color(0.72, 0.46, 0.16), Color(0.6, 0.57, 0.48), Color(0.58, 0.3, 0.13), Color(0.62, 0.14, 0.08)]

var game
var chunks: Dictionary = {}   # Vector3i -> Node3D
var waiting: Array = []
var centre := Vector3i(99999, 0, 0)
# The rings actually kept, from the CITY DETAIL setting (settings.gd): the constants are the default.
var around := AROUND
var up_down := UP_DOWN
# The far layer is cut away only over chunks that are really built (see _fit_cut): inclusive chunk keys.
var cut_lo := Vector3i.ZERO
var cut_hi := Vector3i(-1, -1, -1)   # lo > hi: nothing is cut
var column_lo := Vector3i.ZERO     # a second box: the tall column over you while you look up
var column_hi := Vector3i(-1, -1, -1)
var cut_dirty := true
var held_down := UP_DOWN      # rows below kept a while after you stop looking down (no rebuild churn)
var held_until := 0
var held_up := UP_DOWN        # and rows above, after looking up or falling past them
var held_up_until := 0
var last_up := UP_DOWN
var looking_up := false
const LOOK_UP_HIGH := 12      # looking up beside a tower: up to 168 m of it built above you
var peak := HOME_HEIGHT
var home := Vector3(0, HOME_HEIGHT, 0)  # where you start: the top of this surface
var dark: StandardMaterial3D
var rims: Array = []
var cache: Dictionary = {}    # shared meshes and shapes, by kind and size
var biome := 0                # the one the player is in
var base_info: Dictionary = {}
var was_on_floor := true
var last_fate_floor := 0
var last_secret_number := -9999
var even_landings := 0
var odd_landings := 0
var own_air: Array = []       # this world's fog and ambient colours
var look_index := 0           # which of Air.LOOKS
var moon := Vector3.ZERO      # the middle of the top of the moon
var on_moon := false
var climb                     # the way up to the moon
var dropping := false         # on the long way down from moon height
var far_material: ShaderMaterial
var sea: Array = []           # the cloud layers below
var stone: StandardMaterial3D
var critters                  # the creatures, giants and motes
var pulse := 0.0
var paths                     # the layers: see sky/layer.gd
var depths
var space
var wonder                    # paint, ghost life, playthings and sky events
var surface: Array = []       # what is hidden when you are deep underground
var applied: Dictionary = {}  # the layer's movement rules now in force
var look_mix := Vector4.ZERO  # jungle, rave, glitch, rain: how far each has taken the city
var look_mix2 := Vector4.ZERO  # snow, psychedelic, arcade, horror
var tint_now := Color.WHITE   # the biome's colour over every platform
var tintables: Array = []     # [material, its colour before any biome tint]
var ground_skin_material: ShaderMaterial
var ground_skin_batch: MultiMeshInstance3D
var platform_decks: Array = [] # bodies contributing instances to the single ground-skin batch
var ground_skin_dirty := true
var loot: Array = []          # pickups found while building chunks, for the game to spawn
var loot_made := 0            # unique loot positions created this visit
var loot_positions: Dictionary = {} # position key -> already spawned
var traps: Array = []         # platforms that seal and fight when you land on them
var trap_clean := 0.0
var bounce_chain := 0         # trampolines hit in a row without landing on anything else

const TRAP_WARNING := 1.8     # seconds to jump clear before the walls close
const TRAP_LASTS := 45.0      # they never hold anyone longer than this

# ---------------------------------------------------------------- each world's own

func build_home() -> void:
	pass

func build_landmark() -> void:
	pass

func fill_chunk(_root: Node3D, _corner: Vector3, _key: Vector3i, _rng: RandomNumberGenerator) -> void:
	pass

# Whether something of the world already stands there.
func blocked(_at: Vector3, _half: float) -> bool:
	return false

# The silhouettes beyond the built chunks, and the giants on the horizon.
func build_far() -> void:
	pass

func update_far() -> void:
	pass

# The far layer swaps to its tree-shaped mesh while the world is jungle (and back).
func far_look(_trees: bool) -> void:
	pass

# The way to this world's moon starts here: the top of its first platform.
func climb_start() -> Vector3:
	return home + Vector3(0, 2, -20)

# Discs or blocks, and their colour.
func climb_style() -> Array:
	return [false, Color(0.2, 0.18, 0.25)]

# A world can turn off the systems it does not use. The old worlds keep everything.
func hostile() -> bool:
	return true

func uses_space() -> bool:
	return true

func uses_paths() -> bool:
	return true

# The moon over the start is normally climbed by a ring. A world can ask for a direct
# vertical route instead (sky/climb.gd: _plan_direct).
func direct_climb() -> bool:
	return false

# How often a chunk gets a floating path (sky/paths.gd). The old worlds keep the old density.
func path_chance() -> float:
	return 0.82

func build_moon_landmark() -> void:
	pass

# ---------------------------------------------------------------- setting up

func setup(owner_game) -> Dictionary:
	game = owner_game
	Journey.reset()
	# The shared wall and tree materials belong to no world: leaving puts them back to plain.
	tree_exiting.connect(func(): Batch.set_look(Vector4.ZERO, Vector3.ONE, null))
	# Its own copy: the biome tint must not leak into the arenas.
	dark = game.ArenaBuilder.palette_material("deck").duplicate() as StandardMaterial3D
	_note_tint(dark)
	for color in NEON:
		var rim_material := glow(color * 0.5)
		rims.append(rim_material)
		_note_tint(rim_material)
	build_home()
	climb = Climb.new()
	climb.plan(climb_start(), moon, hash([SEED, "climb", look_index]), direct_climb())
	build_landmark()
	far_material = Far.material()
	build_far()
	_build_sea()
	_build_moon()
	_gather_tints(self)   # every material this world draws with, for the biome tint
	Batch.merge(self, sea)
	surface = get_children().filter(func(node): return node is Node3D)
	ground_skin_material = Biomes.skin_material()
	ground_skin_material.set_shader_parameter("biome", Biomes.PLAIN)
	ground_skin_batch = MultiMeshInstance3D.new()
	ground_skin_batch.name = "BiomeGroundBatch"
	ground_skin_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_skin_batch.material_override = ground_skin_material
	ground_skin_batch.multimesh = MultiMesh.new()
	ground_skin_batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	ground_skin_batch.multimesh.use_custom_data = false
	ground_skin_batch.multimesh.mesh = Biomes.skin_mesh()
	add_child(ground_skin_batch)
	paths = Paths.new() if uses_paths() else null
	depths = new_depths()
	space = Space.new() if uses_space() else null
	for layer in [paths, depths, space]:
		if layer:
			add_child(layer)
			layer.setup(self)
	wonder = Wonder.new()
	add_child(wonder)
	wonder.setup(self)
	if hostile():
		critters = Critters.new()
		add_child(critters)
		critters.setup(self)
	_apply_detail()
	_stream(home, 27)
	_fit_cut()
	_rebuild_platform_skin_batch()
	base_info = {
		"gravity": 30.0, "jump": 11.5, "air_jump": 10.0, "glide_fall": 3.0, "glide_seconds": 8.0,
		"dodge_speed": 12.0, "dodge_time": 0.2, "dodge_cooldown": 0.8,
		"player_spawn": home + Vector3(0, 1.2, 5), "bot_spawn": home + Vector3(0, 1.2, -5),
		"jump_pads": [], "ramps": [], "gravity_at": _gravity_at,
		"pickups": [
			{"pos": home + Vector3(-5, 0.7, 0), "kind": "health"},
			{"pos": home + Vector3(5, 0.7, 0), "kind": "ammo"},
			{"pos": home + Vector3(0, 0.7, 0), "kind": "flak"},
			{"pos": home + Vector3(7, 0.7, 7), "kind": "portal"},
			# Two guns in plain sight of where you start.
			{"pos": home + Vector3(-3.5, 0.7, -10), "kind": "shotgun"},
			{"pos": home + Vector3(3.5, 0.7, -10), "kind": "launcher"},
			{"pos": Moon.on(moon, -14, 18, 0.7), "kind": "health"},
			{"pos": Moon.on(moon, 30, -22, 0.7), "kind": "health"},
			{"pos": Moon.on(moon, 6, 4, 0.7), "kind": "flak"},
			{"pos": Moon.on(moon, -40, -30, 0.7), "kind": "ammo"},
		],
	}
	# Rest points on the climb carry the rewards for getting there.
	var rests := 0
	for step in climb.steps.slice(1):
		if step.kind == "rest":
			if rests % 2 == 0:
				base_info.pickups.append({"pos": step.at + Vector3(2, 0.7, 0), "kind": "health"})
			if rests % 3 == 2:
				base_info.pickups.append({"pos": step.at + Vector3(-2, 0.7, 0), "kind": ["sniper", "launcher", "laser", "shotgun", "rail", "nailer", "arc", "grenade", "saw", "sticky", "glaive", "thump", "plasma"][(rests / 3) % 13]})
			rests += 1
	for layer in [paths, depths, space]:
		if layer:
			base_info.pickups.append_array(layer.pickups())
	# What streaming found in the same places is not wanted twice.
	for spec in base_info.pickups:
		loot_positions[Vector3i((spec.pos as Vector3).round())] = true
	var listed: Array = base_info.pickups.map(func(spec): return Vector3i((spec.pos as Vector3).round()))
	loot = loot.filter(func(spec): return not listed.has(Vector3i((spec.pos as Vector3).round())))
	return base_info

# Something to find, once per place. The game collects `loot` each frame.
# `fixed` is for a reward put there on purpose (the end of a route, a curated pickup): it keeps
# its kind and is exempt from the 700-place cap, which only bounds ambient loot. Either way a
# place holds one thing, once.
func add_loot(at: Vector3, kind: String, fixed: bool = false) -> void:
	var key := Vector3i(at.round())
	if (loot_made >= 700 and not fixed) or loot_positions.has(key):
		return
	loot_positions[key] = true
	loot_made += 1
	loot.append({"pos": at, "kind": kind, "fixed": true} if fixed else {"pos": at, "kind": kind})

func new_depths(): return Depths.new()

# The layer that rules a place: depths, space, or null for the open sky.
func layer_at(at: Vector3):
	if depths and depths.owns(at):
		return depths
	if space and space.owns(at):
		return space
	return null

# null: critters.gd chooses. An Array: only these kinds (empty: none).
func creature_pool(at: Vector3):
	var layer = layer_at(at)
	return null if layer == null else layer.creature_pool(at)

# A layer asks for one creature at a place. Empty if refused.
func request_creature(kind: String, at: Vector3) -> Dictionary:
	return critters.request(kind, at) if critters else {}

# Above the clouds the gravity falls away. The moon has its own.
func _gravity_at(at: Vector3) -> float:
	if on_moon:
		return 1.0
	var layer = layer_at(at)
	return Climb.thinness(at.y) if layer == null else layer.gravity_scale(at)

func _build_sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000, 6000)
	for height in [1010.0, 455.0, 335.0]:  # the first is the cloud layer you climb through
		sea.append(decoration(self, Vector3(home.x, height, home.z), plane, Air.cloud_material(look_index)))

func _build_moon() -> void:
	add_child(climb)
	climb.build(self, climb_style()[0], climb_style()[1])
	stone = matte(Color(0.3, 0.28, 0.32))
	Moon.build(self, moon)
	build_moon_landmark()
	# Boulders to fight round, kept off the ways in and out.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, "boulders", look_index])
	for i in 34:
		var angle := rng.randf() * TAU
		var out := rng.randf_range(16.0, Moon.RADIUS * 0.85)
		var size := Vector3([2.0, 3.5, 6.0][rng.randi_range(0, 2)], [1.4, 2.4, 4.0][rng.randi_range(0, 2)], [2.0, 3.0, 5.0][rng.randi_range(0, 2)])
		var at := Moon.on(moon, sin(angle) * out, cos(angle) * out, size.y * 0.3)
		var turn := rng.randf() * TAU
		var boulder := block(self, at, size, stone, -1, turn)
		boulder.rotation.z = rng.randf_range(-0.2, 0.2)
		boulder.remove_meta("deck")

# Where you face when you arrive.
func look_point() -> Vector3:
	return moon

# What the HUD calls the place you are in. Biomes are not announced.
func region_name() -> String:
	if on_moon:
		return "THE MOON"
	var layer = layer_at(game.player.position) if is_instance_valid(game.player) else null
	return "" if layer == null else layer.region_name(game.player.position)

# After a respawn.
func stop_ride() -> void:
	last_secret_number = -9999
	even_landings = 0
	odd_landings = 0
	last_fate_floor = 0
	enter(Biomes.PLAIN)
	peak = home.y
	dropping = false
	applied = {}
	for layer in [paths, depths, space, wonder]:
		if layer:
			layer.reset()
	if critters:
		critters.reset()
	_apply_rules()

# The platform number at a height. The home platform is 100, the ground is 0, and
# below it the numbers run negative, closer together.
# The open world hangs its platform 0 lower (dream/dream_world.gd): zero_y and deep_height are its.
static var zero_y := 0.0
static var deep_height := DEEP_HEIGHT

func _init() -> void:
	zero_y = 0.0
	deep_height = DEEP_HEIGHT

static func number_at(height: float) -> int:
	height -= zero_y
	return floori(height / (FLOOR_HEIGHT if height >= 0.0 else deep_height) + 0.25)

# The height of the top of a numbered platform.
static func height_of(platform: int) -> float:
	return zero_y + platform * (FLOOR_HEIGHT if platform >= 0 else deep_height)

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
	_show_ground_skin(biome)
	_apply_rules()
	if critters:
		critters.biome_shift(biome)
	# Name the shift and throw a larger colour pulse so a landing reads clearly.
	var biome_name: String = Biomes.DATA[biome].get("name", "")
	game._narrate("WORLD SHIFT: %s" % (biome_name if not biome_name.is_empty() else "OPEN SKY"), 2.4, 3)
	if wonder and is_instance_valid(game.player) and not on_moon:
		wonder.burst(game.player.global_position + Vector3.UP, Journey.SIGNATURE[biome], 3.0)

func _apply_rules() -> void:
	if on_moon:
		game.arena_gravity = Moon.GRAVITY
		game.arena_jump = Moon.JUMP
		game.arena_air_jump = Moon.AIR_JUMP
	elif not applied.is_empty():
		game.arena_gravity = base_info.gravity * applied.get("gravity", 1.0)
		game.arena_jump = base_info.jump * applied.get("jump", 1.0)
		game.arena_air_jump = base_info.air_jump * applied.get("air_jump", applied.get("jump", 1.0))
	else:
		var data: Dictionary = Biomes.DATA[biome]
		game.arena_gravity = base_info.gravity * data.gravity
		game.arena_jump = base_info.jump * data.jump
		game.arena_air_jump = base_info.air_jump * data.jump
	for entry in game.jump_pads:
		_aim_pad(entry, game.arena_gravity)

# A plate always throws you the same height, whatever the gravity there.
func _aim_pad(entry: Dictionary, gravity: float) -> void:
	if entry.get("authored", false):   # a level that sets its own throw (Crawling Out of Hell)
		return
	var layer = layer_at(entry.pos)
	if layer:
		gravity = 30.0 * layer.rules(entry.pos).get("gravity", 1.0) * layer.gravity_scale(entry.pos)
	else:
		gravity *= Climb.thinness(entry.pos.y)
	entry.impulse = sqrt(2.0 * gravity * Climb.PAD_HEIGHT)

# The look of the air for a biome, how much colour a place has, and where a fall comes back in:
# a world may answer differently (dream/dream_world.gd).
func air_data(shown: int) -> Dictionary:
	return Biomes.DATA[shown]

func vivid_at(eye: Vector3, earned: bool) -> float:
	return Journey.vivid(eye, home, earned)

func drop_point(usual: Vector3) -> Vector3:
	return usual

# Where the light on a platform 0 takes you.
func way_up() -> Vector3:
	return home + Vector3(0, 1.2, 5)

func _near_moon(at: Vector3) -> bool:
	return at.y > moon.y - 45.0 and at.y < moon.y + 120.0 and Vector2(at.x - moon.x, at.z - moon.z).length() < Moon.RADIUS + 12.0

func _blend_air(delta: float) -> void:
	var air: Environment = game.world_environment.environment
	if own_air.is_empty():
		own_air = [air.fog_light_color, air.ambient_light_color]
	var shown := 0 if on_moon else biome
	var data: Dictionary = air_data(shown)
	var look: Dictionary = Air.LOOKS[look_index]
	var layer = null if on_moon else layer_at(game.camera.global_position)
	var over: Dictionary = {} if layer == null else layer.air(game.camera.global_position)
	var step := minf(1.0, delta * 4.5)
	var eye: Vector3 = game.camera.global_position
	var black := smoothstep(SPACE_FROM, SPACE_FULL, eye.y)
	# A region tints the distance without swallowing it.
	var haze: Color = own_air[0] if data.fog == null else own_air[0].lerp(data.fog, 0.8)
	black = over.get("space", black)
	air.fog_light_color = air.fog_light_color.lerp(over.get("fog", haze.lerp(Color(0.01, 0.006, 0.016), black)), step)
	# The light breathes very slowly. Nothing in it beats or flashes.
	pulse += delta
	var ambient: Color = own_air[1] if data.ambient == null else data.ambient
	air.ambient_light_color = air.ambient_light_color.lerp(over.get("ambient", ambient), step)
	air.ambient_light_energy = over.get("energy", float(data.get("energy", 1.35)) + sin(pulse * 0.4) * 0.08)
	var open := smoothstep(690.0, 900.0, eye.y)
	open = over.get("open", open)
	var want: float = over.get("density", lerpf(Air.FOG, Air.FOG * 0.2, maxf(black, open * 0.7)))
	# Looking down, the haze comes off the view. From a roof the night fog used to close over the descent
	# below and leave the shaft a wall of murk. From the climb the city is a kilometre off, so it comes
	# further off still with height.
	want *= lerpf(1.0, lerpf(0.4, 0.2, smoothstep(240.0, 1080.0, eye.y)), _look_down())
	air.fog_density = lerpf(air.fog_density, want, step)
	# 1 buries the sky in the fog colour, for caverns.
	air.fog_sky_affect = lerpf(air.fog_sky_affect, over.get("sky_cover", 0.0), step)
	game.camera.far = over.get("far", _camera_far())
	var vivid := vivid_at(eye, on_moon or (layer != null and layer == space))
	var sky: ShaderMaterial = Air.sky_material(look_index)
	sky.set_shader_parameter("wild", vivid)
	sky.set_shader_parameter("open_sky", open)
	sky.set_shader_parameter("space", black)
	# The biome owns the sky's own colours: gradient, clouds, haze and ribbons.
	var sky_look: Dictionary = Air.EARNED if on_moon else data.get("sky", {})
	for key in ["zenith", "band", "cloud", "haze", "ribbon"]:
		var wanted: Color = sky_look.get(key, look[key])
		var now = sky.get_shader_parameter(key)
		sky.set_shader_parameter(key, Vector3(wanted.r, wanted.g, wanted.b) if now == null else (now as Vector3).lerp(Vector3(wanted.r, wanted.g, wanted.b), step))
	for i in 2:
		var key: String = ["trip_a", "trip_b"][i]
		var wanted: Color = over.get("trip", data.get("trip", Air.TRIPS[look_index][mini(shown, 3)]))[i]
		var now = sky.get_shader_parameter(key)
		sky.set_shader_parameter(key, Vector3(wanted.r, wanted.g, wanted.b) if now == null else (now as Vector3).lerp(Vector3(wanted.r, wanted.g, wanted.b), step))
	sky.set_shader_parameter("moon_dir", (moon - Vector3(0, 60, 0) - eye).normalized())
	# The key light, the platform colours and the screen grade follow the biome too.
	var sun: Color = look.sun if on_moon else data.get("sun", look.sun)
	game.arena_key_light.light_color = game.arena_key_light.light_color.lerp(sun, step)
	game.arena_key_light.light_energy = lerpf(game.arena_key_light.light_energy, 0.9 if on_moon else float(data.get("sun_energy", 0.9)), step)
	tint_now = tint_now.lerp(Color.WHITE if on_moon else data.get("tint", Color.WHITE), step)
	for entry in tintables:
		var base: Color = entry[1]
		(entry[0] as StandardMaterial3D).albedo_color = Color(base.r * tint_now.r, base.g * tint_now.g, base.b * tint_now.b, base.a)
	# The city turns with the biome: how much of each look is worn eases toward the target,
	# and the same four numbers drive the walls, the trees and the far silhouettes.
	var target := Vector4.ZERO
	var target2 := Vector4.ZERO
	if shown >= Biomes.JUNGLE and shown <= Biomes.RAIN:
		target[shown - 1] = 1.0
	elif shown >= Biomes.SNOW:
		target2[shown - Biomes.SNOW] = 1.0
	look_mix = look_mix.lerp(target, minf(1.0, delta * 1.6))
	look_mix2 = look_mix2.lerp(target2, minf(1.0, delta * 1.6))
	if look_mix.length_squared() < 0.00001:
		look_mix = Vector4.ZERO
	if look_mix2.length_squared() < 0.00001:
		look_mix2 = Vector4.ZERO
	var tint_vec := Vector3(tint_now.r, tint_now.g, tint_now.b)
	Batch.set_look(look_mix, tint_vec, get_tree(), look_mix2)
	far_look(look_mix.x > 0.001)
	if far_material:
		far_material.set_shader_parameter("tint", tint_vec)
		far_material.set_shader_parameter("mixes", look_mix)
		far_material.set_shader_parameter("mixes2", look_mix2)
	if ground_skin_material:
		ground_skin_material.set_shader_parameter("tint", Vector3(tint_now.r, tint_now.g, tint_now.b))
	var grade: Array = [1.0, 1.06, 1.04] if on_moon else data.get("grade", [1.0, 1.02, 1.04])
	air.adjustment_saturation = lerpf(air.adjustment_saturation, Journey.saturation(vivid) * grade[0], step)
	air.adjustment_contrast = lerpf(air.adjustment_contrast, minf(grade[1], 1.1), step)
	air.adjustment_brightness = lerpf(air.adjustment_brightness, grade[2], step)
	for sheet in sea:
		sheet.position.x = eye.x
		sheet.position.z = eye.z

# Cuts the silhouettes away where the real things stand.
# The far layer (sky/far.gd) throws its silhouettes away inside one box, where the real chunks
# stand. That box used to be the box of chunks *wanted*, moved only once every one of them was
# built; while you fell or flew the queue never emptied, the box stayed behind, and chunks inside it
# were freed as they fell out of range: a hole with neither the real wall nor its silhouette, right
# beside you. Now the box is the largest one round you whose every chunk is built, refitted as chunks
# come and go, and no chunk inside it is freed. Outside it the silhouettes stand in.
func _cut_far() -> void:
	if not far_material:
		return
	_cut_box("near_min", "near_max", cut_lo, cut_hi)
	_cut_box("column_min", "column_max", column_lo, column_hi)

func _cut_box(low_name: String, high_name: String, lo: Vector3i, hi: Vector3i) -> void:
	if lo.x > hi.x:
		far_material.set_shader_parameter(low_name, Vector3.ZERO)
		far_material.set_shader_parameter(high_name, Vector3.ZERO)
		return
	var low := Vector3(lo) * CHUNK
	var high := Vector3(hi + Vector3i.ONE) * CHUNK
	# The silhouettes' real things only stand between these heights.
	low.y = maxf(low.y, SURFACE_FROM)
	high.y = minf(high.y, floorf(TOP / CHUNK.y + 1.0) * CHUNK.y)
	far_material.set_shader_parameter(low_name, low)
	far_material.set_shader_parameter(high_name, high)

func _built(lo: Vector3i, hi: Vector3i) -> bool:
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				if not chunks.has(Vector3i(x, y, z)):
					return false
	return true

# Grows a box out from your own chunk, one face at a time, while every chunk on the new face is
# built, up to the rings wanted. If your own chunk is not built yet nothing is cut.
func _fit_cut() -> void:
	cut_dirty = false
	var none := [Vector3i.ZERO, Vector3i(-1, -1, -1)]
	var ring: Array = none
	var column: Array = none
	if chunks.has(centre):
		ring = _grow_box(centre - Vector3i(around, mini(last_down, LOOK_DOWN), around), centre + Vector3i(around, up_down, around))
		# Cut only completely built cells, with a narrower column for both steep views.
		if last_up > up_down or last_down > LOOK_DOWN:
			column = _grow_box(centre - Vector3i(1, last_down, 1), centre + Vector3i(1, last_up, 1))
	cut_lo = ring[0]
	cut_hi = ring[1]
	column_lo = column[0]
	column_hi = column[1]
	_cut_far()

func _grow_box(want_lo: Vector3i, want_hi: Vector3i) -> Array:
	var lo := centre
	var hi := centre
	# A face that met a missing chunk stays stuck: growing the box sideways only makes that face
	# bigger, and it still holds the same missing chunk.
	var stuck := [false, false, false, false, false, false]
	var grew := true
	while grew:
		grew = false
		for axis in [1, 0, 2]:
			if not stuck[axis * 2] and lo[axis] > want_lo[axis]:
				var face_lo := lo
				var face_hi := hi
				face_lo[axis] = lo[axis] - 1
				face_hi[axis] = lo[axis] - 1
				if _built(face_lo, face_hi):
					lo[axis] -= 1
					grew = true
				else:
					stuck[axis * 2] = true
			if not stuck[axis * 2 + 1] and hi[axis] < want_hi[axis]:
				var face_lo := lo
				var face_hi := hi
				face_lo[axis] = hi[axis] + 1
				face_hi[axis] = hi[axis] + 1
				if _built(face_lo, face_hi):
					hi[axis] += 1
					grew = true
				else:
					stuck[axis * 2 + 1] = true
	return [lo, hi]

func _in_cut(key: Vector3i) -> bool:
	return _inside(key, cut_lo, cut_hi) or _inside(key, column_lo, column_hi)

static func _inside(key: Vector3i, lo: Vector3i, hi: Vector3i) -> bool:
	return key.x >= lo.x and key.x <= hi.x and key.y >= lo.y and key.y <= hi.y and key.z >= lo.z and key.z <= hi.z

# VIEW DISTANCE (settings.gd): how far the camera sees in the open world.
func _camera_far() -> float:
	if game and game.get("settings") and game.settings.get("view_distance") != null:
		return game.settings.VIEW_FAR[clampi(int(game.settings.view_distance), 0, 3)]
	return CAMERA_FAR

# A world with a far field of its own refills it at the new reach (sky/tower_city.gd).
func set_view_distance() -> void:
	pass

# CITY DETAIL (settings.gd): how many chunks are built each way and above.
func _apply_detail() -> void:
	var level := 2
	if game and game.get("settings") and game.settings.get("detail_distance") != null:
		level = clampi(int(game.settings.detail_distance), 0, 3)
	around = [2, 3, 3, 4][level]
	up_down = [3, 3, 3, 4][level]

# How hard you are looking down, 0 level .. 1 straight down. Smooth, so the fog follows the tilt.
func _look_down() -> float:
	if not is_instance_valid(game.camera) or not game.camera.is_inside_tree():
		return 0.0
	# basis.z points backwards, and its y is positive when the camera is tipped down.
	return clampf((game.camera.global_transform.basis.z.y - 0.35) / 0.5, 0.0, 1.0)

func _down_lookahead() -> int:
	if game and is_instance_valid(game.player) and game.player.velocity.y < -8.0:
		# About two and a half seconds of the fall ahead, at the speed you are falling now.
		var projected := clampi(ceili(-game.player.velocity.y * 2.5 / CHUNK.y), FALL_AHEAD, LOOK_DOWN_HIGH)
		# A slow descent must not cut the visible column short when looking down.
		if is_instance_valid(game.camera) and game.camera.global_basis.z.y > 0.5:
			projected = maxi(projected, clampi(ceili((game.camera.global_position.y - SURFACE_FROM) / CHUNK.y), LOOK_DOWN, LOOK_DOWN_HIGH))
		return projected
	# Looking steeply down, the real city is kept further below you (about 100 m instead of
	# 42 m), so the plain far silhouettes start well past the first thing you see. From high up
	# the rows follow the height: a roof or the climb has the ground hundreds of metres below,
	# and without them the far layer is cut in a hole right under you.
	if game and is_instance_valid(game.camera) and game.camera.is_inside_tree():
		var pitch: float = -game.camera.global_transform.basis.z.y
		# Held until you look well back up, so a wobble at the edge does not rebuild chunks.
		looking_down = pitch < (-0.3 if looking_down else -0.5)
		if looking_down:
			var eye: float = game.camera.global_position.y
			return clampi(ceili((eye - SURFACE_FROM) / CHUNK.y), LOOK_DOWN, LOOK_DOWN_HIGH)
	return up_down

var looking_down := false
var last_down := UP_DOWN

# Rows kept above you. Looking steeply up, the real tower is built up to its top (or LOOK_UP_HIGH rows),
# so a facade does not end in its silhouette a few storeys over your head.
func _up_lookahead() -> int:
	if game and is_instance_valid(game.camera) and game.camera.is_inside_tree():
		var pitch: float = -game.camera.global_transform.basis.z.y
		looking_up = pitch > (0.3 if looking_up else 0.5)
		if looking_up:
			var eye: float = game.camera.global_position.y
			return clampi(ceili((TOP - eye) / CHUNK.y), up_down, maxi(up_down, LOOK_UP_HIGH))
	return up_down

# Rockets and bullets that land on a monkey.
func splash(at: Vector3, radius: float) -> void:
	if wonder:
		wonder.shot(at, radius)
	if critters:
		critters.splash(at, radius)
	for creature in get_tree().get_nodes_in_group("sky_creatures"):
		if creature.global_position.distance_to(at - Vector3.UP * 0.6) < radius or (creature.get("hell") and creature.struck(at, radius)):
			creature.die()

func _process(_delta: float) -> void:
	if not climb or not is_instance_valid(game.player):  # no climb: only warm_up's sample
		return
	var player: CharacterBody3D = game.player
	var budget := FALL_FRAME_BUDGET if player.velocity.y < -8.0 else PER_FRAME
	_stream(player.position, budget)
	if hostile() and game.game_state == "playing":
		_update_traps(player.position, _delta)
	if player.is_on_floor() and player.velocity.y <= 0.0:
		bounce_chain = 0
	if not loot.is_empty():
		game.take_sky_loot(loot)
		loot.clear()
	if cut_dirty:
		_fit_cut()
	if waiting.is_empty() and ground_skin_dirty:
		_rebuild_platform_skin_batch()
	update_far()
	_blend_air(_delta)
	for part in [paths, depths, space, wonder]:
		if part:
			part.update(_delta, player.position)
	var buried: bool = game.camera.global_position.y < HIDE_SURFACE
	if ground_skin_batch:
		ground_skin_batch.visible = not buried and not on_moon and biome != Biomes.PLAIN
	for node in surface:
		node.visible = not buried
	if critters:
		critters.step(_delta, Biomes.PLAIN if on_moon else biome)
	if game.game_state != "playing":
		peak = player.position.y
		return
	player.velocity.y = maxf(player.velocity.y, -FASTEST_FALL)
	# Only the moving pieces of the climb (layer 2) carry you.
	player.platform_floor_layers = 2
	var near := _near_moon(player.position)
	if near != on_moon:
		on_moon = near
		var surface_biome := Biomes.PLAIN if on_moon else biome
		_show_ground_skin(surface_biome)
		_apply_rules()
		if on_moon:
			game._narrate("THE MOON", 3.5, 3)
	var layer = null if on_moon else layer_at(player.position)
	# A layer's rules hold wherever you are in it; leaving puts the biome's back.
	var rules: Dictionary = {} if layer == null else layer.rules(player.position)
	if rules != applied:
		applied = rules
		_apply_rules()
	if layer:
		biome = layer.biome_at(player.position)
	# A region takes hold when you land in it. The climb keeps the ordinary rules.
	elif player.is_on_floor() and not on_moon:
		for i in player.get_slide_collision_count():
			var contact := player.get_slide_collision(i)
			if contact.get_normal().y < 0.65:
				continue
			var floor_body := contact.get_collider()
			# A map swap or streamed chunk can retire the previous physics contact.
			if not is_instance_valid(floor_body):
				continue
			if was_on_floor and last_fate_floor == floor_body.get_instance_id():
				break
			last_fate_floor = floor_body.get_instance_id()
			if floor_body.has_meta("fate"):
				enter(floor_body.get_meta("fate"))
			elif climb.near(player.position) or player.position.distance_to(home) < 55.0:
				enter(Biomes.PLAIN)
			if not was_on_floor:
				var n := number_at(player.position.y)
				if n != last_secret_number:
					even_landings = even_landings + 1 if posmod(n, 2) == 0 else 0
					odd_landings = odd_landings + 1 if posmod(n, 2) == 1 else 0
					last_secret_number = n
					if odd_landings == 4:
						game.take_sky_loot([{"pos": player.position + Vector3.UP, "kind": "leap"}])
						wonder._sing(4)
						odd_landings = 0
					if even_landings == 4:
						game.take_sky_loot([{"pos": player.position + Vector3.UP, "kind": "fury"}])
						wonder._sing(6)
						even_landings = 0
			break
		# In the glitch each landing deals you a new jump, feeble or huge.
		if biome == Biomes.GLITCH and not was_on_floor:
			var luck := randf_range(0.6, 1.5)
			game.arena_jump = base_info.jump * luck
			game.arena_air_jump = base_info.air_jump * (2.1 - luck)
	was_on_floor = player.is_on_floor()
	if player.is_on_floor() or game.grapple_attached:
		peak = player.position.y
		dropping = false
	peak = maxf(peak, player.position.y)
	# Miss everything and you fall into the depths. Fall too far down there, or off the
	# very bottom, and you come back in at the height of the moon, well away from it and
	# from the climb: the whole way down, and the whole way up again.
	var at := player.position
	var said: int = -1 if layer == null else layer.fall_loops(at, peak - at.y)
	var lost: bool = at.y < depths.floor_y()
	if said >= 0:
		lost = lost or said == 1
	elif not on_moon:
		lost = lost or minf(peak, 0.0) - at.y > LOST_DEEP
	if lost:
		var away := Vector3(home.x - moon.x, 0, home.z - moon.z).normalized()
		var back: Vector3 = Vector3.INF if layer == null else layer.loop_to(at)
		var spawn := Vector3(home.x, moon.y, home.z) + away * DROP_AWAY
		if Vector2(moon.x - home.x, moon.z - home.z).length() < 100.0:
			# The moon hangs over the start, so coming back in at its height would be inside
			# it. Drop in from the sky above the world instead, somewhere over the middle.
			var turn := randf() * TAU
			spawn = Vector3(moon.x + cos(turn) * DROP_RADIUS, DROP_HEIGHT, moon.z + sin(turn) * DROP_RADIUS)
		player.position = back if back != Vector3.INF else drop_point(spawn)
		player.velocity = Vector3(0, -20, 0)
		peak = player.position.y
		dropping = true
		_stream(player.position, 10000)
		_fit_cut()
		game._narrate("AROUND AGAIN", 1.6, 2)

# Builds what is near and drops what is far.
func _stream(at: Vector3, budget: int) -> void:
	var here := Vector3i((at / CHUNK).floor())
	var down := _down_lookahead()
	var up := _up_lookahead()
	var now := Time.get_ticks_msec()
	if down >= held_down or now > held_until:
		held_down = down
		held_until = now + 4000
	# Falling, the rows you have just passed are kept a while: a look back up finds them built.
	var passed := up
	if game and is_instance_valid(game.player) and game.player.velocity.y < -8.0:
		passed = maxi(up, centre.y - here.y + held_up) if centre.x != 99999 else up
	if passed >= held_up or now > held_up_until:
		held_up = mini(maxi(passed, up), LOOK_UP_HIGH)
		held_up_until = now + 4000
	if here != centre or down != last_down or up != last_up:
		last_down = down
		last_up = up
		centre = here
		waiting.clear()
		for x in range(-around, around + 1):
			for y in range(-down, up + 1):
				for z in range(-around, around + 1):
					# Above the usual rows only the column round you is built: the towers you stand
					# beside, whose facades you look up. Further off the silhouettes stand in.
					if (y > up_down or y < -LOOK_DOWN) and (absi(x) > 1 or absi(z) > 1):
						continue
					var key := here + Vector3i(x, y, z)
					if not chunks.has(key):
						waiting.append(key)
		# Nearest first, in metres (a chunk is three times wider than it is tall), measured from where
		# you will be in half a second: a fall or a flight is built ahead of you, not behind.
		var ahead := at
		if game and is_instance_valid(game.player):
			ahead += game.player.velocity * 0.5
		waiting.sort_custom(func(a, b): return (Vector3(a) * CHUNK + CHUNK * 0.5).distance_squared_to(ahead) > (Vector3(b) * CHUNK + CHUNK * 0.5).distance_squared_to(ahead))
		_fit_cut()
		for key in chunks.keys():
			if _in_cut(key):
				continue
			var inner: bool = absi(key.x - here.x) <= 1 and absi(key.z - here.z) <= 1
			if abs(key.x - here.x) > around + 1 or key.y > here.y + (maxi(up, held_up) if inner else up_down) + 1 \
				or key.y < here.y - (maxi(down, held_down) if inner else mini(LOOK_DOWN, maxi(down, held_down))) - 1 or abs(key.z - here.z) > around + 1:
				chunks[key].queue_free()
				chunks.erase(key)
	var deadline := Time.get_ticks_usec() + (3500 if budget <= FALL_FRAME_BUDGET else 1000000000)
	while budget > 0 and not waiting.is_empty():
		var key: Vector3i = waiting.pop_back()
		build_chunk(key)
		cut_dirty = true
		budget -= 1
		if Time.get_ticks_usec() >= deadline:
			break

func build_chunk(key: Vector3i) -> void:
	var root := Node3D.new()
	add_child(root)
	chunks[key] = root
	var corner := Vector3(key) * CHUNK
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, key.x, key.y, key.z])
	var layer = layer_at(corner + CHUNK * 0.5)
	if layer:
		layer.fill_chunk(root, corner, key, rng)
		if wonder:
			wonder.dress_chunk(root, corner, key)
		Batch.merge(root)
		return
	if corner.y < SURFACE_FROM or corner.y > TOP:
		return
	fill_chunk(root, corner, key, rng)
	if paths:
		var other := RandomNumberGenerator.new()
		other.seed = hash([SEED, "paths", key.x, key.y, key.z])
		paths.fill_chunk(root, corner, key, other)
	for piece in root.get_children():
		if piece.has_meta("deck") and piece.get_meta("deck").x < 2.0 and bare(piece.position):
			root.remove_child(piece)
			piece.queue_free()
		elif piece.has_meta("deck"):
			_settle(piece, rng)
	if wonder:
		wonder.dress_chunk(root, corner, key)
	Batch.merge(root)

# The sky empties toward the bottom, so that platform 0 is truly alone: no footholds
# under BARE_BELOW, thinning from BARE_FROM down. The same for everyone.
static func bare(at: Vector3) -> bool:
	if at.y >= BARE_FROM:
		return false
	return posmod(hash(Vector3i(at.round())), 1000) >= 1000.0 * smoothstep(BARE_BELOW, BARE_FROM, at.y)

# Gives a platform the look of its region, sometimes a resident, now and then a bounce
# or a trap, and now and then something to loot.
func _settle(deck: Node3D, rng: RandomNumberGenerator) -> void:
	var top: float = deck.get_meta("deck").x
	var half := Vector2(deck.get_meta("deck").y, deck.get_meta("deck").z)
	_register_platform_skin(deck, top, half)
	var wide := minf(half.x, half.y)
	if wide >= 3.0:
		# A whole platform that throws you back up the moment you touch it.
		if rng.randf() < 0.07:
			var reach := wide * 0.85
			plate(deck, Vector3(0, top, 0), rng.randi_range(0, 3), deck.position + Vector3(0, top, 0), reach)
			if rng.randf() < 0.5:
				_bounce_chain(deck, top, rng)
		# A platform that seals and fights when you land on it.
		# Something worth finding, scattered through the world.
		elif rng.randf() < 0.16:
			# Guns outnumber everything else, so the open world is never short of one.
			add_loot(deck.position + Vector3(0, top + 0.7, 0),
				["health", "launcher", "shotgun", "sniper", "flak", "laser", "ammo", "shotgun", "launcher", "fury", "laser", "leap"][rng.randi_range(0, 11)])
	var kind := Biomes.PLAIN if climb.near(deck.position) else Biomes.at(deck.position, home)
	deck.set_meta("fate", kind)
	if kind != Biomes.PLAIN and not deck.has_meta("path"):
		var mark := Biomes.glow(Journey.SIGNATURE[kind])
		# One to four stripes, so the newer biomes still fit on a deck.
		var stripes := 1 + (kind - 1) % 4
		for i in stripes:
			var x := (i - (stripes - 1) * 0.5) * wide * 0.28
			decoration(deck, Vector3(x, top + 0.17, 0), box_mesh(Vector3(wide * 0.12, 0.04, wide * 1.15)), mark)
	if kind == Biomes.GLITCH and rng.randf() < 0.18:
		add_loot(deck.position + Vector3(0, top + 1.0, 0), "laser")
	if deck.has_meta("edge"):
		deck.get_meta("edge").material_override = Biomes.glow(Journey.trim(deck.position, home, kind, rng))

# Small trampolines stepping away from a big one, to bounce along.
func _bounce_chain(deck: Node3D, top: float, rng: RandomNumberGenerator) -> void:
	var angle := rng.randf() * TAU
	var step := Vector3(cos(angle), 0, sin(angle)) * 13.0
	var at: Vector3 = deck.position + Vector3(0, top, 0)
	for i in 2:
		at += step + Vector3(0, 3.0, 0)
		if not _open_sky(at) or blocked(at, 3.0):
			return
		var rim := rng.randi_range(0, 3)
		var landing := disc(deck.get_parent(), at - Vector3(0, 0.25, 0), 3.0, 0.5, dark, rim)
		plate(landing, Vector3(0, 0.25, 0), rim, at, 2.6)

# Whether a trampoline may stand here: never anywhere it could cut the climb short.
func _open_sky(at: Vector3) -> bool:
	return climb != null and at.y > SURFACE_FROM and at.y < TOP and layer_at(at) == null and not climb.near(at, 28.0, 32.0)

# A platform that seals itself and calls a pack when you land, then opens with a reward.
# Marked posts show which ones; the walls flash first, and jumping clear calls it off.
func _trap(deck: Node3D, top: float, half: Vector2, rng: RandomNumberGenerator) -> void:
	var walls: Array = []
	var tall := 8.0
	var warn := glow(Color(1.0, 0.06, 0.02))
	for side in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var size := Vector3(0.6, tall, half.y * 2.0 + 2.0) if side.x != 0.0 else Vector3(half.x * 2.0 + 2.0, tall, 0.6)
		var at := Vector3(side.x * (half.x + 0.3), top + tall * 0.5, side.z * (half.y + 0.3))
		var shape: BoxShape3D = _shared(["trap_shape", size], func():
			var made := BoxShape3D.new()
			made.size = size
			return made)
		var wall := _body(deck, at, 0.0, shape, box_mesh(size), rims[rng.randi_range(0, 3)])
		wall.visible = false
		wall.collision_layer = 0
		walls.append(wall)
		# A red strip along each edge, and a post at one end of it.
		var strip := Vector3(0.35, 0.08, half.y * 2.0) if side.x != 0.0 else Vector3(half.x * 2.0, 0.08, 0.35)
		decoration(deck, Vector3(side.x * (half.x - 0.5), top + 0.05, side.z * (half.y - 0.5)), box_mesh(strip), warn)
		var corner: Vector3 = side + side.rotated(Vector3.UP, PI * 0.5)
		decoration(deck, Vector3(corner.x * half.x, top + 1.1, corner.z * half.y), box_mesh(Vector3(0.3, 2.2, 0.3)), warn)
	traps.append({"at": deck.position + Vector3(0, top, 0), "half": half, "walls": walls,
		"warn": -1.0, "armed": false, "done": false, "wave": [], "wait": 0.0, "age": 0.0})

func _on_trap(at: Vector3, trap: Dictionary, slack: float) -> bool:
	return absf(at.x - trap.at.x) < trap.half.x + slack and absf(at.z - trap.at.z) < trap.half.y + slack \
		and at.y > trap.at.y - 1.5 and at.y < trap.at.y + 8.0

func _show_walls(trap: Dictionary, shown: bool, solid: bool) -> void:
	for wall in trap.walls:
		if is_instance_valid(wall):
			wall.visible = shown
			wall.collision_layer = 1 if solid else 0

func _update_traps(at: Vector3, delta: float) -> void:
	trap_clean -= delta
	if trap_clean <= 0.0:
		trap_clean = 2.0
		traps = traps.filter(func(t): return not t.done and is_instance_valid(t.walls[0]))
	for trap in traps:
		if trap.done or not is_instance_valid(trap.walls[0]):
			continue
		if trap.armed:
			var left := 0
			for entry in trap.wave:
				if is_instance_valid(entry.node) and not entry.node.is_queued_for_deletion() \
						and entry.node.global_position.distance_to(trap.at) < 60.0:
					left += 1
			trap.age += delta
			if left == 0:
				trap.wait -= delta
			# Gone from inside (killed, portal, grapple) or held too long: open, no prize.
			if not _on_trap(at, trap, 1.5) or trap.age > TRAP_LASTS:
				_open(trap, false)
			elif left == 0 and trap.wait <= 0.0:
				_open(trap, true)
		elif trap.warn >= 0.0:
			if not _on_trap(at, trap, 0.5):
				trap.warn = -1.0
				_show_walls(trap, false, false)
				continue
			var before := int(trap.warn / 0.45)
			trap.warn += delta
			if int(trap.warn / 0.45) != before:
				game._play_cue("trap_warn")
			_show_walls(trap, true, false)   # steady: the beeps do the warning
			if trap.warn >= TRAP_WARNING:
				_arm(trap)
		elif game.player.is_on_floor() and _on_trap(at, trap, -1.0) and at.y < trap.at.y + 2.5:
			trap.warn = 0.0
			game._play_cue("trap_warn")
			game._narrate("TRAP! JUMP CLEAR", TRAP_WARNING, 3)

# More for more people and further out.
func _wave_size(at: Vector3) -> int:
	var people: int = game.mp.player_count() if game.mp and game.mp.connected() else 1
	var tier: int = 0 if critters == null else critters.tier(at)
	return mini(2 + tier + (people - 1), 8)

func _arm(trap: Dictionary) -> void:
	trap.armed = true
	trap.wait = 2.0
	if critters:
		trap.wave = critters.surprise_pack(trap.at + Vector3(0, 2.0, 0), _wave_size(trap.at))
	# Nothing came (a full sky, or a room where someone else runs the creatures): no walls.
	if trap.wave.is_empty():
		_open(trap, false)
		return
	_show_walls(trap, true, true)
	game._play_cue_3d("portal_open", trap.at)

func _open(trap: Dictionary, won: bool) -> void:
	trap.done = true
	_show_walls(trap, false, false)
	if not won:
		return
	game._play_cue_3d("portal_through", trap.at)
	var kinds := ["health", "ammo", "launcher", "shotgun", "sniper", "flak", "laser", "rail", "arc", "grenade", "saw", "sticky", "glaive", "thump"]
	game._spawn_pickups([{"pos": trap.at + Vector3(0, 0.7, 0), "kind": kinds[randi() % kinds.size()]}])

# ---------------------------------------------------------------- the biome's look

# Every StandardMaterial3D this world draws with, and its colour before any tint.
func _gather_tints(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D:
			_note_tint(child.material_override)
		_gather_tints(child)

func _note_tint(material: StandardMaterial3D) -> void:
	if material == Moon.material():
		return
	for entry in tintables:
		if entry[0] == material:
			return
	tintables.append([material, material.albedo_color])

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

func _register_platform_skin(deck: Node3D, top: float = -1.0, half: Vector2 = Vector2.ZERO) -> void:
	if deck.has_meta("biome_skin_registered"):
		return
	if not deck.has_meta("deck"):
		return
	if top < 0.0:
		var size: Vector3 = deck.get_meta("deck")
		top = size.x
		half = Vector2(size.y, size.z)
	if minf(half.x, half.y) < 2.0:
		return
	deck.set_meta("biome_skin_registered", true)
	platform_decks.append(deck)
	deck.tree_exiting.connect(func():
		platform_decks.erase(deck)
		ground_skin_dirty = true)
	ground_skin_dirty = true

func _show_ground_skin(kind: int) -> void:
	if ground_skin_material:
		ground_skin_material.set_shader_parameter("biome", kind)
	if ground_skin_batch:
		ground_skin_batch.visible = kind != Biomes.PLAIN and not on_moon

func _rebuild_platform_skin_batch() -> void:
	if not ground_skin_batch:
		return
	var transforms: Array[Transform3D] = []
	var kept: Array = []
	var inverse := global_transform.affine_inverse()
	for deck in platform_decks:
		if not is_instance_valid(deck) or deck.is_queued_for_deletion():
			continue
		kept.append(deck)
		if not deck.has_meta("deck"):
			continue
		var size: Vector3 = deck.get_meta("deck")
		var local_top := Vector3(0, size.x + 0.065, 0)
		var at: Vector3 = inverse * deck.global_transform * local_top
		if at.y <= SURFACE_FROM or at.y >= TOP:
			continue
		var shape: Basis = deck.global_transform.basis * Basis.from_scale(Vector3(size.y, 1.0, size.z))
		transforms.append(Transform3D(inverse.basis * shape, at))
	platform_decks = kept
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Biomes.skin_mesh()
	many.instance_count = transforms.size()
	for i in transforms.size():
		many.set_instance_transform(i, transforms[i])
	ground_skin_batch.multimesh = many
	ground_skin_dirty = false
	ground_skin_batch.visible = biome != Biomes.PLAIN and not on_moon

func box_mesh(size: Vector3) -> BoxMesh:
	return _shared(["box", size], func():
		var mesh := BoxMesh.new()
		mesh.size = size
		return mesh)

# A solid block, centred on `at`. rim: -1 for none.
# `solid` keeps a piece out of the platform rules (no loot, traps or residents settle on it): walls, floors, stairs.
func block(parent: Node3D, at: Vector3, size: Vector3, material: Material, rim: int = -1, turn: float = 0.0, solid: bool = false) -> StaticBody3D:
	var shape: BoxShape3D = _shared(["box_shape", size], func():
		var made := BoxShape3D.new()
		made.size = size
		return made)
	var body := _body(parent, at, turn, shape, box_mesh(size), material)
	if rim >= 0:
		body.set_meta("edge", decoration(body, Vector3.ZERO, _shared(["edge", size], func(): return _edge_mesh(size)), rims[rim]))
	if not solid and size.y <= 2.0 and minf(size.x, size.z) >= 2.0:
		body.set_meta("deck", Vector3(size.y * 0.5, size.x * 0.5, size.z * 0.5))
		_register_platform_skin(body)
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
		_register_platform_skin(body)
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
	var made := tool.commit()
	# The four bars as stretched boxes, for sky/batch.gd.
	var boxes: Array = []
	for side in [-1.0, 1.0]:
		boxes.append(Transform3D(Basis.from_scale(long.size), Vector3(0, size.y * 0.5 - 0.1, side * size.z * 0.5)))
		boxes.append(Transform3D(Basis.from_scale(wide.size), Vector3(side * size.x * 0.5, size.y * 0.5 - 0.1, 0)))
	made.set_meta("boxes", boxes)
	return made

# The platform number, painted on the surface whose top is `top` above the body.
func number(body: Node3D, top: float, color: Color, offset: Vector3 = Vector3.ZERO) -> void:
	var label := Label3D.new()
	label.text = str(number_at(body.position.y + top))
	label.modulate = color
	label.font_size = 160
	label.pixel_size = 0.012
	label.rotation.x = -PI * 0.5
	label.position = offset + Vector3(0, top + 0.18, 0)
	# Flat on the floor: clear of the biome skin, and faded out before it shimmers.
	label.visibility_range_end = 250.0
	label.visibility_range_end_margin = 40.0
	label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	body.add_child(label)

# A bounce plate. It takes itself off the game's list when its chunk is cleared.
func pad(body: Node3D, local: Vector3, rim: int) -> void:
	plate(body, local, rim, body.position + body.basis * local)

# The same on any parent; `at` is where it is in the world, if the parent is not at zero.
# radius: how wide it catches you. quiet: no HUD line in the open world.
# In the open sky it is a trampoline; on the climb, below ground and in space, a flat plate.
func plate(parent: Node3D, local: Vector3, rim: int, at = null, radius: float = 1.6, quiet: bool = true) -> void:
	var where: Vector3 = local if at == null else at
	var entry := {"pos": where + Vector3(0, 0.09, 0), "impulse": 30.0, "radius": radius, "quiet": quiet}
	var shown: Node3D
	if parent != climb and _open_sky(where):
		shown = _trampoline(parent, local, rim, radius)
		var spring := shown
		entry.bounce = func() -> float: return _bounce(spring)
	else:
		var mesh: CylinderMesh = _shared(["pad", radius], func():
			var made := CylinderMesh.new()
			made.top_radius = radius
			made.bottom_radius = radius * 1.14
			made.height = 0.18
			return made)
		shown = decoration(parent, local + Vector3(0, 0.09, 0), mesh, rims[rim])
	_aim_pad(entry, 30.0)
	game.jump_pads.append.call_deferred(entry)
	shown.tree_exiting.connect(func(): game.jump_pads.erase(entry))

# Squashes the mat and springs, and says how much higher this one throws than the first.
func _bounce(spring: Node3D) -> float:
	bounce_chain = mini(bounce_chain + 1, 3)
	if is_instance_valid(spring) and spring.is_inside_tree():
		var tween := spring.create_tween()
		tween.tween_property(spring, "scale", Vector3(1.08, 0.2, 1.08), 0.07)
		tween.tween_property(spring, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	game._play_cue_3d("boing%d" % bounce_chain, spring.global_position)
	return sqrt(1.0 + 0.12 * (bounce_chain - 1))

# Coil springs, a padded frame and a mat, standing on whatever is under it. Two meshes and
# a bullseye each, shared by size.
func _trampoline(parent: Node3D, local: Vector3, rim: int, radius: float) -> Node3D:
	var size := snappedf(radius, 0.4)
	var holder := Node3D.new()
	holder.position = local
	holder.set_meta("whole", true)   # it moves: sky/batch.gd leaves it alone
	parent.add_child(holder)
	var steel: StandardMaterial3D = _shared(["steel"], func():
		var made := glow(Color(0.75, 0.78, 0.82))
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		return made)
	var black: StandardMaterial3D = _shared(["mat"], func(): return glow(Color(0.025, 0.02, 0.035)))
	decoration(holder, Vector3.ZERO, _shared(["springs", size], func(): return _spring_mesh(size)), steel)
	var mat: CylinderMesh = _shared(["tramp_mat", size], func():
		var made := CylinderMesh.new()
		made.top_radius = size * 0.84
		made.bottom_radius = size * 0.84
		made.height = 0.06
		made.radial_segments = 20
		made.rings = 1
		return made)
	decoration(holder, Vector3(0, 0.52, 0), mat, black)
	for ring in [[size * 0.93, 0.13], [size * 0.4, 0.05]]:
		var torus: TorusMesh = _shared(["tramp_ring", ring[0]], func():
			var made := TorusMesh.new()
			made.inner_radius = ring[0] - ring[1]
			made.outer_radius = ring[0] + ring[1]
			made.rings = 20
			made.ring_segments = 5
			return made)
		decoration(holder, Vector3(0, 0.55, 0), torus, rims[rim])
	return holder

# Coils round the edge, as ribbons wound from the deck up to the frame.
func _spring_mesh(radius: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many := clampi(int(radius * 4.0), 6, 14)
	for k in many:
		var angle := TAU * k / many
		var foot := Vector3(cos(angle), 0, sin(angle)) * radius * 0.9
		var points: Array = []
		for i in 33:
			var t := i / 32.0
			points.append(foot + Vector3(cos(t * TAU * 3.5) * 0.17, t * 0.48, sin(t * TAU * 3.5) * 0.17))
		for i in 32:
			var up := Vector3(0, 0.05, 0)
			for point in [points[i], points[i + 1], points[i] + up, points[i] + up, points[i + 1], points[i + 1] + up]:
				tool.add_vertex(point)
	return tool.commit()

# A plain colour that has been rained on for years.
static func weathered(made: StandardMaterial3D) -> StandardMaterial3D:
	made.albedo_color = Color(made.albedo_color.r * 2.7, made.albedo_color.g * 2.7, made.albedo_color.b * 2.7)
	made.albedo_texture = load("res://art/surface/concrete_floor_worn_001_a.jpg")
	made.normal_enabled = true
	made.normal_texture = load("res://art/surface/concrete_floor_worn_001_n.jpg")
	made.roughness = 0.8
	made.uv1_triplanar = true
	made.uv1_world_triplanar = true
	made.uv1_scale = Vector3.ONE * 0.35
	return made
