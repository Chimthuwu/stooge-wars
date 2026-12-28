extends Node
# SHADOW FOG: Fogbound's air laid over any arena. Dense blue-grey fog, little colour, a low cold light,
# and the map's own lamps blooming warm in it. It is chosen with WEATHER and is never part of DYNAMIC,
# and an outbreak keeps its own look. It runs after the map's own weather each frame, and puts back what
# it found when it is switched off. Fogbound itself is unchanged by not choosing it.

const Forecast := preload("res://weather/forecast.gd")
const Population := preload("res://swarm/population.gd")

const FOG_NIGHT := Color("2c3f4a")
const FOG_DAY := Color("5c7079")
const BLOOMS := 90           # the most lamps given a glow

var game
var root: Node3D
var map := 0
var on := false
var saved := {}
var blooms: Node3D
var _density := 0.02

static func attach(to_game, to_root: Node3D, map_index: int) -> void:
	var node = new()
	node.name = "ShadowFog"
	node.game = to_game
	node.root = to_root
	node.map = map_index
	to_root.add_child(node)

func _ready() -> void:
	process_priority = 1000       # after the district's weather and Jurassic's climate
	# Thick on a small map; thinner on a big one, so that there is still a skyline to make out.
	_density = clampf(0.021 / pow(Population.size(map) / Population.size(MapCatalog.FOGBOUND), 0.8), 0.009, 0.024)

func wanted() -> bool:
	return game.mp.env_weather == Forecast.SHADOW and not game.mp.zombie and not game.zombie.active

func _process(_delta: float) -> void:
	if game == null or not is_instance_valid(game.world_environment):
		return
	if wanted() != on:
		on = not on
		if on:
			_save()
			_bloom()
		else:
			_restore()
	if not on:
		return
	var env: Environment = game.world_environment.environment
	# A district with a clock keeps its hours under the fog; elsewhere it is Fogbound's own dusk.
	var day := 0.25
	var weather: Node = root.get_node_or_null("DistrictWeather")
	if weather != null and weather.look.has("night"):
		day = 1.0 - float(weather.look.night)
	env.fog_enabled = true
	env.fog_light_color = FOG_NIGHT.lerp(FOG_DAY, day)
	env.fog_density = _density
	env.fog_sky_affect = 0.9
	env.fog_height = 4.0
	env.fog_height_density = 0.015
	env.ambient_light_color = Color("8994ac")
	env.ambient_light_energy = lerpf(0.34, 0.55, day)
	env.ambient_light_sky_contribution = 0.0
	env.background_energy_multiplier = lerpf(0.35, 0.65, day)
	env.tonemap_exposure = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.68
	env.adjustment_contrast = 1.06
	var key: DirectionalLight3D = game.arena_key_light
	if is_instance_valid(key):
		key.light_color = Color("b2bdcc")
		key.light_energy = lerpf(0.28, 0.55, day)

const FIELDS := ["fog_enabled", "fog_light_color", "fog_density", "fog_sky_affect", "fog_height", "fog_height_density",
	"ambient_light_color", "ambient_light_energy", "ambient_light_sky_contribution", "background_energy_multiplier",
	"tonemap_exposure", "adjustment_enabled", "adjustment_saturation", "adjustment_contrast"]

func _save() -> void:
	var env: Environment = game.world_environment.environment
	saved.clear()
	for field: String in FIELDS:
		saved[field] = env.get(field)
	var key: DirectionalLight3D = game.arena_key_light
	if is_instance_valid(key):
		saved["key"] = [key.light_color, key.light_energy]

func _restore() -> void:
	if is_instance_valid(blooms):
		blooms.queue_free()
	blooms = null
	if saved.is_empty() or game == null or not is_instance_valid(game.world_environment):
		return
	var env: Environment = game.world_environment.environment
	for field: String in FIELDS:
		env.set(field, saved[field])
	if saved.has("key") and is_instance_valid(game.arena_key_light):
		game.arena_key_light.light_color = saved.key[0]
		game.arena_key_light.light_energy = saved.key[1]
	saved.clear()

func _exit_tree() -> void:
	if on:
		on = false
		_restore()

# A soft warm halo at each fixed lamp, so that pools and signs stand out of the fog.
func _bloom() -> void:
	blooms = Node3D.new()
	blooms.name = "ShadowFogGlow"
	root.add_child(blooms)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.55))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var glow := GradientTexture2D.new()
	glow.gradient = fade
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	var placed: Array = []
	var lamps: Array = root.find_children("*", "OmniLight3D", true, false)
	var step := maxi(1, lamps.size() / BLOOMS)
	for i in range(0, lamps.size(), step):
		var lamp: OmniLight3D = lamps[i]
		if not lamp.is_visible_in_tree() or lamp.light_energy <= 0.0 or lamp.has_meta("own_halo"): continue
		var at: Vector3 = lamp.global_position
		if placed.size() >= BLOOMS or _moves(lamp) or placed.any(func(p): return p.distance_to(at) < 5.0):
			continue
		placed.append(at)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.albedo_texture = glow
		material.albedo_color = lamp.light_color.lerp(Color("ffb066"), 0.55)
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * clampf(lamp.omni_range * 0.45, 2.0, 7.0)
		var halo := MeshInstance3D.new()
		halo.mesh = quad
		halo.visibility_range_begin = 3.0
		halo.visibility_range_end = 85.0
		halo.material_override = material
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blooms.add_child(halo)
		halo.global_position = at

# A lamp on a car or a person goes where they go; it gets no halo.
func _moves(node: Node) -> bool:
	var parent := node.get_parent()
	while parent != null and parent != root:
		if parent is PhysicsBody3D and not parent is StaticBody3D:
			return true
		if parent is AnimatableBody3D:
			return true
		parent = parent.get_parent()
	return false
