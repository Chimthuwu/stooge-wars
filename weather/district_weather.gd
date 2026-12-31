extends Node3D
# The air over Lowline, Kickflip District and Neon Shores: sun and sky round the clock, cloud, rain,
# fog, wind, lightning, wet ground and the lamps that come on as it gets dark. What the weather is
# comes from forecast.gd; this only draws and sounds it. Nothing here touches how anyone moves.

const Forecast := preload("res://weather/forecast.gd")
const MapCatalog := preload("res://map_catalog.gd")

const CELL := 1.6
const ORIGIN := Vector2(-256.0, -224.0)
const COLUMNS := 320
const ROWS := 280
const RAYS := 4500          # cast per physics tick while the roof map is being made

# The day in keyframes: hour, sun, sun power, ambient, ambient energy, fog, zenith, horizon, night.
const DAY := [
	[0.0, "7f9cff", 0.34, "4a5590", 0.80, "101329", "03050f", "171b38", 1.0],
	[4.8, "7f9cff", 0.30, "4a5590", 0.78, "141730", "060a1c", "252447", 1.0],
	[6.1, "ff9a70", 0.45, "8a7596", 0.82, "b98595", "34487e", "f49a86", 0.45],
	[8.0, "ffdcae", 0.85, "9aa6bc", 0.92, "b9c4cc", "3f74bd", "c9dbe4", 0.05],
	[12.5, "fff4e0", 1.05, "a9bccd", 0.98, "b4cbdb", "1f68c4", "b9dcee", 0.0],
	[16.0, "ffdfad", 0.92, "a7a9b8", 0.92, "c2bab2", "3469b4", "dccdb8", 0.0],
	[18.35, "ff8246", 0.70, "a284a8", 0.90, "c87f7e", "343a7c", "ff9556", 0.3],
	[19.7, "c06ab0", 0.20, "6d5f98", 0.86, "4d365f", "141a48", "83466e", 0.75],
	[21.0, "7f9cff", 0.32, "4e5894", 0.80, "151931", "050818", "21224a", 1.0],
	[24.0, "7f9cff", 0.34, "4a5590", 0.80, "101329", "03050f", "171b38", 1.0],
]

var game: Node
var root: Node3D
var map := 0
var profile: Dictionary
var movers: Array[RID] = []
var cell := CELL          # the roof map, coarser on a big district
var origin := ORIGIN

var look := {}              # this frame's hour, weather and wetness, for tests
var wet := 0.0
var wet_second := 0
var wet_choice := -1
var cover := PackedFloat32Array()
var cover_texture: ImageTexture
var scan_row := 0
var waited := 0
var ready_to_rain := false

var sky_material := ShaderMaterial.new()
var sky_wait := 0.0
var saved := {}
var rain_drops: MultiMeshInstance3D
var splashes: MultiMeshInstance3D
var drips: MultiMeshInstance3D
var wet_material := ShaderMaterial.new()
var wet_meshes: Array[GeometryInstance3D] = []
var overlaid := false
var lamps_set := -1.0
var lamp_turn := 0
var glows: Array = []       # [material, its own energy]
var lamps: Array = []       # [light, its own energy, under a roof]
var floods: Array = []      # [light, full power, indoors]
var art_skins: Array = []
var sway_materials: Array = []
var rain_sound: AudioStreamPlayer
var wind_sound: AudioStreamPlayer
var thunder_sound: AudioStreamPlayer
var sea_node: Node
var heard := -1
var flash := 0.0
var indoors := 0.0          # eased
var shut_in := 0.0
var look_round := 0.0
const LAMPLIT := Color(1.0, 0.86, 0.70)
const LAMPLIT_FILL := 0.62

static func attach(to_game: Node, to_root: Node3D, map_index: int) -> Node3D:
	var node: Node3D = load("res://weather/district_weather.gd").new()
	node.name = "DistrictWeather"
	node.game = to_game
	node.root = to_root
	node.map = map_index
	to_root.add_child(node)
	return node

func _ready() -> void:
	profile = Forecast.PROFILES[map]
	# The big city after the outbreak: nothing left burning to light the clouds, and a sick haze.
	if game.arena_info.get("ruined", false): profile = profile.merged({"glow": Color(0.13, 0.17, 0.17), "day": 0.6, "lift": 1.0, "haze": 0.0022, "warm": Color(1.0, 0.5, 0.3), "first": "overcast", "odds": {"overcast": 4.0, "mist": 3.0, "rain": 2.0, "storm": 1.0}}, true)
	cell = float(profile.get("cell", CELL))
	origin = profile.get("origin", ORIGIN)
	process_priority = 50   # after the map's own moving parts
	sky_material.shader = preload("res://horizon/sky.gdshader")   # the same day uniforms; horizon/ adds the rest
	sky_material.set_shader_parameter("skyline", {MapCatalog.NEON_SHORES: 2.0, MapCatalog.MIDNIGHT: 0.0}.get(map, 1.0))
	wet_material.shader = preload("res://weather/wet.gdshader")
	wet_material.render_priority = 1
	cover.resize(COLUMNS * ROWS)
	cover.fill(float(profile.ground))
	_sounds()
	for flood: Array in profile.get("floods", []):
		# Spot lights, because the level's joined floors already have their fill of omni lamps.
		var lamp := SpotLight3D.new()
		lamp.position = flood[0]
		lamp.rotation.x = -PI / 2
		lamp.spot_range = flood[1]
		lamp.spot_angle = 72.0
		lamp.light_color = flood[3]
		lamp.spot_attenuation = 0.8
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 90.0
		lamp.distance_fade_length = 30.0
		add_child(lamp)
		floods.append([lamp, flood[2], flood[4]])

# ------------------------------------------------------------------ the roof map

func _physics_process(_delta: float) -> void:
	if ready_to_rain:
		return
	waited += 1
	if waited < 3:          # the level's collision has to reach the physics server first
		return
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	if movers.is_empty():      # a car or a passer-by is no roof
		for body in game.find_children("*", "PhysicsBody3D", true, false):
			if body is CharacterBody3D or body.has_method("civilian_hurt"):
				movers.append(body.get_rid())
	query.exclude = movers
	var cast := 0
	while scan_row < ROWS and cast < RAYS:
		var z := origin.y + (scan_row + 0.5) * cell
		for i in COLUMNS:
			var x := origin.x + (i + 0.5) * cell
			query.from = Vector3(x, 120.0, z)
			query.to = Vector3(x, -30.0, z)
			var hit := space.intersect_ray(query)
			if not hit.is_empty() and not hit.collider is CharacterBody3D:
				cover[scan_row * COLUMNS + i] = maxf(float(profile.ground), hit.position.y)
		cast += COLUMNS
		scan_row += 1
	if scan_row >= ROWS:
		_finish()

func cover_at(at: Vector3) -> float:
	var i := floori((at.x - origin.x) / cell)
	var j := floori((at.z - origin.y) / cell)
	if i < 0 or j < 0 or i >= COLUMNS or j >= ROWS:
		return float(profile.ground)
	return cover[j * COLUMNS + i]

func sheltered(at: Vector3) -> bool:
	return cover_at(at) > at.y + 0.6

func _finish() -> void:
	ready_to_rain = true
	var image := Image.create_from_data(COLUMNS, ROWS, false, Image.FORMAT_RF, cover.to_byte_array())
	cover_texture = ImageTexture.create_from_image(image)
	var effects: int = game.settings.effects
	rain_drops = _particles("Rain", preload("res://weather/rain.gdshader"), 900 + 1500 * effects, _quad(Vector2(1, 1)))
	splashes = _particles("Splashes", preload("res://weather/splash.gdshader"), 200 + 350 * effects, _quad(Vector2(2, 2)))
	_drips(250 + 350 * effects)
	_gather()
	for material: ShaderMaterial in [wet_material, rain_drops.material_override, splashes.material_override]:
		material.set_shader_parameter("cover_map", cover_texture)
		material.set_shader_parameter("cover_origin", origin)
		material.set_shader_parameter("cover_span", Vector2(COLUMNS, ROWS) * cell)

func _quad(size: Vector2) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	return quad

func _particles(label: String, shader: Shader, count: int, mesh: Mesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = count
	for i in count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
	node.multimesh = many
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = 2
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	node.visible = false
	add_child(node)
	return node

# Drips hang where the roof map drops sharply: the edges of decks, roofs and awnings.
func _drips(count: int) -> void:
	var edges: Array = []
	for j in range(1, ROWS - 1):
		for i in range(1, COLUMNS - 1):
			var high := cover[j * COLUMNS + i]
			if high < 2.5 or high > 30.0:
				continue
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var low := cover[(j + step.y) * COLUMNS + i + step.x]
				if high - low > 2.4:
					edges.append([Vector3(origin.x + (i + 0.5 + step.x * 0.52) * cell, high - 0.15, origin.y + (j + 0.5 + step.y * 0.52) * cell), high - 0.15 - low, Vector2(absf(step.y), absf(step.x))])
					break
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + map
	drips = _particles("Drips", preload("res://weather/drip.gdshader"), 1, _quad(Vector2(1, 1)))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _quad(Vector2(1, 1))
	many.instance_count = 0 if edges.is_empty() else count
	for k in many.instance_count:
		var edge: Array = edges[rng.randi() % edges.size()]
		var along: Vector2 = edge[2] * rng.randf_range(-0.5, 0.5) * cell
		many.set_instance_transform(k, Transform3D(Basis.IDENTITY, edge[0] + Vector3(along.x, 0, along.y)))
		many.set_instance_custom_data(k, Color(edge[1], 0, 0, 0))
	drips.multimesh = many

# The map's surfaces, glowing materials, lamps and palm leaves, noted once.
func _gather() -> void:
	var seen := {}
	for node: Node in root.find_children("*", "", true, false):
		if node == self or is_ancestor_of(node) or _alive(node):
			continue
		if node is OmniLight3D or node is SpotLight3D:
			if not node.has_meta("animated"):
				lamps.append([node, node.light_energy, sheltered(node.global_position)])
		elif node is MeshInstance3D and node.mesh:
			var materials: Array = [node.material_override] if node.material_override else []
			if materials.is_empty():
				for s in node.mesh.get_surface_count():
					materials.append(node.get_active_material(s))
			var solid := true
			for material in materials:
				if material is StandardMaterial3D:
					solid = solid and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not material.emission_enabled
					if material.has_meta("sway"):
						var skin := ShaderMaterial.new()
						skin.shader = preload("res://weather/sway.gdshader")
						skin.set_shader_parameter("albedo", material.albedo_color)
						node.material_override = skin
						sway_materials.append(skin)
					elif material.emission_enabled and not seen.has(material):
						seen[material] = true
						if not material.has_meta("own_energy"):
							material.set_meta("own_energy", material.emission_energy_multiplier)
						if material.has_meta("own_glow"): continue      # a gun that glows with its own heat
						glows.append([material, float(material.get_meta("own_energy"))])
				elif material is ShaderMaterial and not seen.has(material):
					seen[material] = true
					if material.shader and material.shader.code.contains("lamp_level"):
						art_skins.append(material)
					else:
						solid = false       # water, glass shimmer and the like are never wetted
			var size: Vector3 = node.global_transform.basis.get_scale() * node.mesh.get_aabb().size
			if solid and maxf(size.x * size.z, maxf(size.x, size.z) * size.y) >= 4.0 and node.material_overlay == null:
				wet_meshes.append(node)

# People, vehicles and anything else that walks about is left alone.
func _alive(node: Node) -> bool:
	while node and node != root:
		if node is CharacterBody3D or node is AnimatableBody3D or node is RigidBody3D or node.is_in_group("civilians"):
			return true
		node = node.get_parent()
	return false

# ------------------------------------------------------------------ every frame

func _keyframe(hour: float) -> Dictionary:
	for i in DAY.size() - 1:
		if hour <= DAY[i + 1][0]:
			var a: Array = DAY[i]
			var b: Array = DAY[i + 1]
			var k := smoothstep(0.0, 1.0, (hour - a[0]) / (b[0] - a[0]))
			return {"sun": Color(a[1]).lerp(Color(b[1]), k), "power": lerpf(a[2], b[2], k),
				"ambient": Color(a[3]).lerp(Color(b[3]), k), "fill": lerpf(a[4], b[4], k),
				"fog": Color(a[5]).lerp(Color(b[5]), k), "zenith": Color(a[6]).lerp(Color(b[6]), k),
				"horizon": Color(a[7]).lerp(Color(b[7]), k), "night": lerpf(a[8], b[8], k)}
	return _keyframe(0.0)

# Toward the sun by day (east, over the sea to the south, west) and toward the moon by night.
func light_direction(hour: float) -> Vector3:
	var turn := PI * clampf((hour - 5.6) / 14.0, 0.0, 1.0)
	var height := maxf(sin(turn), 0.0) * 0.85 + 0.10
	var sun := Vector3(cos(turn), height, 0.25 + sin(turn) * 0.45).normalized()
	var moon := Vector3(-0.35, 0.72, 0.55).normalized()
	var night := smoothstep(18.9, 20.6, hour) if hour > 12.0 else 1.0 - smoothstep(4.8, 6.4, hour)
	return sun.slerp(moon, night)

# How shut in the camera is, 0 to 1: a ceiling close overhead and walls most of the way round. A
# bridge or an awning has the ceiling and not the walls, so a street stays a street.
func _enclosed(delta: float) -> float:
	look_round -= delta
	if look_round > 0.0:
		return shut_in
	look_round = 0.15
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return shut_in
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 18.0, 1)
	if space.intersect_ray(query).is_empty():
		shut_in = 0.0
		return shut_in
	var walls := 0
	for i in 12:
		var a := TAU * i / 12.0
		query.to = from + Vector3(sin(a) * 60.0, 6.0, cos(a) * 60.0)
		if not space.intersect_ray(query).is_empty():
			walls += 1
	shut_in = smoothstep(0.5, 0.85, walls / 12.0)
	return shut_in

func _advance_wetness(clock: float) -> void:
	var mp = game.mp
	var second := floori(maxf(clock, 0.0))
	if mp.env_weather != wet_choice or second < wet_second:
		wet_choice = mp.env_weather
		wet_second = 0
		wet = Forecast.first_wetness(map, wet_choice)
	while wet_second < second:
		wet_second += 1
		wet = Forecast.soak(wet, Forecast.weather(map, mp.env_weather, wet_second, mp.match_id).rain)

func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game.world_environment):
		return
	var mp = game.mp
	var clock: float = mp.match_clock
	var hour := Forecast.hour(map, mp.env_time, clock)
	var sky := Forecast.weather(map, mp.env_weather, clock, mp.match_id)
	_advance_wetness(clock)
	_lightning(clock, sky.storm, mp.match_id)
	var day := _keyframe(hour)
	var night: float = day.night
	var gloom := smoothstep(0.45, 1.0, sky.cloud)
	var dark := clampf(night + gloom * 0.35 + sky.fog * 0.15, 0.0, 1.0)
	look = {"hour": hour, "night": night, "dark": dark, "wet": wet, "cloud": sky.cloud, "rain": sky.rain, "fog": sky.fog, "wind": sky.wind, "storm": sky.storm, "flash": flash}

	# Cloud takes the colour out of the sky and most of the sun.
	var grey := Color(0.46, 0.50, 0.56).lerp(Color(0.055, 0.065, 0.11), night).darkened(sky.rain * 0.28)
	var zenith: Color = day.zenith.lerp(grey.darkened(0.25), gloom * 0.85)
	var horizon: Color = day.horizon.lerp(grey, gloom * 0.75)
	var fog: Color = day.fog.lerp(grey, maxf(gloom * 0.7, sky.fog * 0.6))
	var cold := 0.35 if map == MapCatalog.LOWLINE else 0.0
	var ambient: Color = day.ambient.lerp(Color(0.56, 0.62, 0.72).lerp(Color(0.30, 0.34, 0.56), night), gloom * 0.5 + cold * (1.0 - night) * 0.4)

	# A district with a "glow" lights its own night: the lamps' colour hangs in the air and comes back
	# off the walls, in place of plain moonlit blue.
	if profile.has("glow"):
		var own: Color = profile.glow
		ambient = ambient.lerp(own, night * 0.72)
		fog = fog.lerp(own.darkened(0.62), night * 0.7)
		horizon = horizon.lerp(own.darkened(0.45), night * (0.75 - gloom * 0.25))

	var environment: Environment = game.world_environment.environment
	var key: DirectionalLight3D = game.arena_key_light
	if saved.is_empty():
		saved = {"sky": environment.sky.sky_material, "affect": environment.fog_sky_affect, "size": environment.sky.radiance_size, "mode": environment.sky.process_mode}
		environment.sky.sky_material = sky_material
		environment.sky.radiance_size = Sky.RADIANCE_SIZE_64
		environment.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var toward := light_direction(hour)
	key.global_basis = Basis.looking_at(-toward, Vector3.UP if absf(toward.y) < 0.98 else Vector3.FORWARD)
	key.light_color = day.sun.lerp(Color(0.75, 0.8, 0.9), gloom * 0.7)
	var shade_ := lerpf(profile.get("day", 1.0), 1.0, night)      # pale districts burn out in full sun
	key.light_energy = day.power * shade_ * (1.0 - gloom * 0.72) + flash * 1.2
	environment.ambient_light_color = ambient.lerp(Color(0.8, 0.85, 1.0), flash * 0.6)
	environment.ambient_light_energy = day.fill * (1.0 - sky.rain * 0.08) * lerpf(1.0, profile.lift, night) * shade_ + flash * 0.7
	# Rooms are lit by their own lamps, not by the night: inside four walls the blue fill gives way
	# to lamplight thrown back off the walls.
	indoors = lerpf(indoors, _enclosed(delta), 1.0 - exp(-delta * 3.0))
	var room := indoors * smoothstep(0.15, 0.8, dark)
	environment.ambient_light_color = environment.ambient_light_color.lerp(LAMPLIT, room * 0.85)
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy, maxf(environment.ambient_light_energy, LAMPLIT_FILL), room)
	environment.ambient_light_sky_contribution = lerpf(0.16, 0.02, room)
	environment.fog_light_color = fog
	environment.fog_density = profile.haze * (1.0 + gloom * 0.8) + sky.fog * 0.012 + sky.rain * 0.0018
	environment.fog_sky_affect = clampf(0.12 + sky.fog * 0.6 + sky.rain * 0.2, 0.0, 0.85)
	# Lowline's mist lies low, between the blocks and under the expressway.
	environment.fog_height = 6.0
	environment.fog_height_density = sky.fog * 0.05 if map == MapCatalog.LOWLINE else 0.0
	environment.tonemap_exposure = lerpf(0.94, 1.08 * sqrt(profile.lift), night)

	sky_wait -= delta
	if sky_wait <= 0.0 or flash > 0.02:
		sky_wait = 0.3       # changing the sky re-renders its reflections, so not every frame
		for item in [["zenith", zenith], ["horizon", horizon], ["sun_colour", key.light_color]]:
			sky_material.set_shader_parameter(item[0], Vector3(item[1].r, item[1].g, item[1].b))
		sky_material.set_shader_parameter("sun_dir", toward)
		sky_material.set_shader_parameter("night", night)
		sky_material.set_shader_parameter("cloud", sky.cloud)
		sky_material.set_shader_parameter("flash", flash)
		sky_material.set_shader_parameter("drift", clock * (0.004 + sky.wind * 0.02))

	# Lamps, signs and windows come on as the daylight goes. Indoors they are always on.
	var glow := lerpf(0.35, 1.3, dark)
	# Hundreds of them, and the daylight moves slowly: only when it has, or now and then for new ones.
	lamp_turn += 1
	if absf(dark - lamps_set) < 0.002 and lamp_turn % 15 != 0:
		_rest_of_weather(clock, sky, zenith, horizon, night, gloom)
		return
	lamps_set = dark
	for entry: Array in glows:
		entry[0].emission_energy_multiplier = entry[1] * (1.3 * smoothstep(0.1, 0.75, dark) if entry[0].has_meta("street_light") else glow)
	for entry: Array in lamps:
		if is_instance_valid(entry[0]):
			entry[0].light_energy = entry[1] * (1.0 if entry[2] else lerpf(0.12, 1.35, dark))
	for entry: Array in floods:
		entry[0].light_energy = entry[1] * (maxf(dark, 0.3) if entry[2] else smoothstep(0.35, 0.8, dark))
		entry[0].visible = entry[0].light_energy > 0.05
	for skin: ShaderMaterial in art_skins:
		skin.set_shader_parameter("lamp_level", lerpf(0.18, 1.6, dark))

	_rest_of_weather(clock, sky, zenith, horizon, night, gloom)

func _rest_of_weather(clock: float, sky: Dictionary, zenith: Color, horizon: Color, night: float, gloom: float) -> void:
	if ready_to_rain:
		_weather_fx(clock, sky, zenith.lerp(horizon, 0.7), night)
	_sound(clock, sky)
	_sea(sky, night, gloom, clock)

func _weather_fx(clock: float, sky: Dictionary, reflected: Color, night: float) -> void:
	var soaked := wet > 0.01
	if soaked != overlaid:
		overlaid = soaked
		for mesh in wet_meshes:
			if is_instance_valid(mesh):
				mesh.material_overlay = wet_material if soaked else null
	wet_material.set_shader_parameter("wet", wet)
	wet_material.set_shader_parameter("rain", sky.rain)
	wet_material.set_shader_parameter("clock", clock)
	wet_material.set_shader_parameter("sky_tint", reflected.lightened(0.1) + Color(flash, flash, flash) * 0.5)
	wet_material.set_shader_parameter("lamp_tint", profile.warm)
	wet_material.set_shader_parameter("lamp_glow", smoothstep(0.3, 0.9, maxf(night, sky.cloud * 0.5)))
	var drop := Color(0.72, 0.80, 0.90).lerp(Color(0.46, 0.54, 0.78), night) + Color(flash, flash, flash) * 0.4
	rain_drops.visible = sky.rain > 0.02
	splashes.visible = sky.rain > 0.02
	drips.visible = wet > 0.08
	for node: MultiMeshInstance3D in [rain_drops, splashes, drips]:
		var material: ShaderMaterial = node.material_override
		material.set_shader_parameter("clock", clock)
		material.set_shader_parameter("rain", sky.rain)
		material.set_shader_parameter("tint", drop)
		material.set_shader_parameter("amount", clampf(wet * 1.4 - 0.1, 0.0, 1.0))
	rain_drops.material_override.set_shader_parameter("wind", Vector2(3.0, 1.2) * sky.wind * 2.0)
	for skin: ShaderMaterial in sway_materials:
		skin.set_shader_parameter("clock", clock)
		skin.set_shader_parameter("wind", sky.wind)

# The sea takes the colour of the sky and gets up in a blow. It is only ever looked at.
func _sea(sky: Dictionary, night: float, gloom: float, _clock: float) -> void:
	if map != MapCatalog.NEON_SHORES:
		return
	if sea_node == null:
		for node in root.find_children("*", "Node3D", true, false):
			if "surge" in node and node.water_shader:
				sea_node = node
				break
	for live in [sea_node]:
		if live:
			var surge: float = clampf((sky.wind - 0.35) * 1.5, 0.0, 1.0)
			live.surge = surge
			var water := Color("138a94").lerp(Color("17607a"), smoothstep(0.0, 0.4, night))
			water = water.lerp(Color("0a1c38"), night).lerp(Color("314c52").lerp(Color("0c161f"), night), gloom)
			var glint := Color("fff2d2").lerp(Color("ffa878"), smoothstep(0.05, 0.3, night)).lerp(Color("5a6cc0"), smoothstep(0.5, 1.0, night))
			live.water_shader.set_shader_parameter("water", water)
			live.water_shader.set_shader_parameter("glimmer", glint.darkened(gloom * 0.6))
			live.water_shader.set_shader_parameter("surge", surge)

# ------------------------------------------------------------------ thunder and rain

func _lightning(clock: float, storm: float, seed_number: int) -> void:
	flash = 0.0
	if storm < 0.5:
		return
	var window := floori(clock / 7.0)
	for k in [window - 1, window]:
		var strike := Forecast.strike(seed_number, k)
		if strike.is_empty():
			continue
		var since: float = clock - strike[0]
		if since >= 0.0 and since < 0.55:
			flash = maxf(flash, (1.0 - since / 0.55) * (1.0 if since < 0.08 or since > 0.17 else 0.25) * (1.0 - strike[1] * 0.6))
		var sound_at: float = strike[0] + 0.5 + strike[1] * 3.0
		if clock >= sound_at and clock < sound_at + 0.5 and heard != k:
			heard = k
			thunder_sound.volume_db = lerpf(-4.0, -16.0, strike[1]) - (8.0 if _indoors() else 0.0)
			thunder_sound.pitch_scale = lerpf(1.1, 0.75, strike[1])
			thunder_sound.play()

func _noise_loop(seconds: float, smooth: float, seed_number: int, decay := false) -> AudioStreamWAV:
	const RATE := 22050
	var count := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	var held := 0.0
	for i in count:
		held = lerpf(rng.randf_range(-1.0, 1.0), held, smooth)
		var envelope := 1.0
		if decay:
			var t := float(i) / count
			envelope = minf(t * 30.0, 1.0) * pow(1.0 - t, 2.2) * (0.7 + 0.3 * sin(t * 47.0) * sin(t * 13.0))
		data.encode_s16(i * 2, int(clampf(held * envelope / maxf(1.0 - smooth, 0.04) * 0.35, -1.0, 1.0) * 26000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = data
	if not decay:
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = count
	return wave

func _sounds() -> void:
	var streams := [_noise_loop(2.0, 0.35, 5), _noise_loop(3.0, 0.975, 6), _noise_loop(3.5, 0.985, 7, true)]
	var players: Array[AudioStreamPlayer] = []
	for stream in streams:
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.bus = "Ambient"
		add_child(player)
		players.append(player)
	rain_sound = players[0]
	wind_sound = players[1]
	thunder_sound = players[2]

func _indoors() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera != null and sheltered(camera.global_position)

func _sound(_clock: float, sky: Dictionary) -> void:
	var muffle := 0.35 if _indoors() else 1.0
	for item: Array in [[rain_sound, sky.rain * 0.45 * muffle], [wind_sound, maxf(sky.wind - 0.3, 0.0) * 0.4 * muffle]]:
		var player: AudioStreamPlayer = item[0]
		var level: float = item[1]
		if level > 0.005:
			player.volume_db = linear_to_db(level)
			if not player.playing:
				player.play()
		elif player.playing:
			player.stop()

# Glowing materials are cached between builds and the sky belongs to the next map: hand both back.
func _exit_tree() -> void:
	for entry: Array in glows:
		entry[0].emission_energy_multiplier = entry[1]
	for skin: ShaderMaterial in art_skins:
		skin.set_shader_parameter("lamp_level", 1.0)
	if saved.is_empty() or game == null or not is_instance_valid(game.world_environment):
		return
	var environment: Environment = game.world_environment.environment
	environment.fog_sky_affect = saved.affect
	environment.fog_height_density = 0.0
	if environment.sky.sky_material == sky_material:
		environment.sky.sky_material = saved.sky
		environment.sky.radiance_size = saved.size
		environment.sky.process_mode = saved.mode
