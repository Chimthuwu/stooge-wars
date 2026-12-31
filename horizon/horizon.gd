extends Node3D
# The sky and the world beyond an arena (docs/horizon/README.md). One of these hangs under the arena's root
# for as long as the map is up, so everything it builds goes with the map. It:
#   - puts horizon/sky.gdshader in the sky, or gives the profile's settings to the sky the map's own clock
#     already drives (district weather, Dustbowl);
#   - builds the profile's far layers (horizon/scenery.gd) round the map's own footprint;
#   - starts the distant life (horizon/life.gd);
#   - four times a second, lights the far world from the arena's own key light and hazes it into the arena's
#     own fog, so the near and the far fade to the same air.
# Nothing it makes has collision, and nothing in gameplay reads it.

const Profiles := preload("res://horizon/profiles.gd")
const Scenery := preload("res://horizon/scenery.gd")
const Bag := preload("res://horizon/bag.gd")
const Life := preload("res://horizon/life.gd")
const SKY_SHADER := preload("res://horizon/sky.gdshader")
const FAR_SHADER := preload("res://horizon/far.gdshader")
const SEA_SHADER := preload("res://horizon/sea.gdshader")
const Shafts := preload("res://horizon/shafts.gd")
const PLUME_SHADER := preload("res://horizon/plume.gdshader")
const TRAFFIC_SHADER := preload("res://horizon/traffic.gdshader")

var game
var map := -1
var profile: Dictionary = {}
var ctx: Dictionary = {}
var far_material := ShaderMaterial.new()
var sea_material: ShaderMaterial
# The map's own lakes and canals (vault/lake_surface.gdshader): given the sky to reflect, found on the first tick.
var lakes: Array = []
var lakes_found := false
var shafts: Node = null     # horizon/shafts.gd, on the maps whose profile asks for "shafts"
var traffic_material: ShaderMaterial
var plume_materials: Array = []
var murk_saved: Array = []   # [material, its own haze_max] while Shadow Fog has the far world
var static_sky: ShaderMaterial       # the sky this node owns, when nothing else drives one
var sky_material: ShaderMaterial     # whichever horizon sky is up
var life
var wait := 0.0
var saved := {}
var fog_ref := 0.0     # the arena's fog density when the horizon was put up
var stats := {}

static func has_profile(choice: int) -> bool:
	return Profiles.MAPS.has(choice)

# Called once the map's root is built. Safe to call twice: the second does nothing.
static func attach(owner_game, root: Node3D, choice: int):
	if not is_instance_valid(root) or not Profiles.MAPS.has(choice) or root.get_node_or_null("Horizon"):
		return null
	var made = new()
	made.name = "Horizon"
	made.game = owner_game
	made.map = choice
	made.profile = Profiles.of(choice)
	var info = made.game.get("arena_info") if made.get("game") else null
	if info is Dictionary and info.get("ruined", false):      # nobody left to fly, sail or light the clouds
		made.profile = made.profile.merged({"glow": Color(0.05, 0.065, 0.065), "life": {"birds": 40, "flocks": 5, "bird_colour": Color(0.03, 0.03, 0.03), "bird_size": 1.4, "bird_y": [30.0, 90.0], "bird_out": [-900.0, 100.0]}}, true)
	root.add_child(made)
	return made

func _ready() -> void:
	process_priority = 1100     # read the air after the weather and Shadow Fog have had their say
	var started := Time.get_ticks_usec()
	ctx = _measure()
	_air()
	_build()
	life = Life.new()
	life.name = "Life"
	life.setup(self, ctx, profile.get("life", {}), far_material)
	add_child(life)
	if profile.has("shafts"):
		shafts = Shafts.new()
		shafts.setup(ctx, profile.shafts, map)
		add_child(shafts)
	_tick()
	stats.build_ms = (Time.get_ticks_usec() - started) / 1000.0
	if OS.is_debug_build() and OS.get_environment("HORIZON_LOG") != "":
		print("HORIZON map=%d %s" % [map, stats])

# The next map's sky/air.gd apply() resets the camera's reach and the sky; all that is left to do is to
# hand back the sky if it is still ours (the old root can go after the next map's horizon is up, so
# nothing else is restored here).
func _exit_tree() -> void:
	var env: Environment = _env()
	if env and static_sky and env.sky and env.sky.sky_material == static_sky:
		env.sky.sky_material = game.arena_sky_material
	if env and env.sky and saved.has("mode"):
		env.sky.process_mode = saved.mode
		env.sky.radiance_size = saved.size
	if env and saved.has("fog_sky"):
		env.fog_sky_affect = saved.fog_sky
	for lm: ShaderMaterial in lakes:
		if is_instance_valid(lm):
			lm.set_shader_parameter("sky_amount", 0.0)

func _env() -> Environment:
	if not is_instance_valid(game) or not game.world_environment:
		return null
	return game.world_environment.environment

# ---------------------------------------------------------------- where the map is

# The walkable middle, and the built footprint as a rounded rectangle round it: layers stand out from its
# edge in every direction, so a long map gets its horizon at the same distance on every side.
func _measure() -> Dictionary:
	var info: Dictionary = game.arena_info
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var points: Array = info.get("nav_nodes", {}).values() + info.get("spawn_points", [])
	if points.is_empty():
		points = [info.get("player_spawn", Vector3.ZERO)]
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	var centre := (lo + hi) * 0.5
	var ground: float = float(profile.ground_y) if profile.has("ground_y") else lo.y
	var bx := 10.0
	var bz := 10.0
	var root := get_parent()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if node == self or is_ancestor_of(node) or String(node.get_path()).contains("Watchers"):
			continue
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		if b.size.x > 4000.0 or b.size.z > 4000.0:
			continue
		bx = maxf(bx, maxf(absf(b.position.x - centre.x), absf(b.end.x - centre.x)))
		bz = maxf(bz, maxf(absf(b.position.z - centre.z), absf(b.end.z - centre.z)))
	var cap: float = profile.get("edge_cap", 1800.0)
	bx = maxf(minf(bx, cap) + float(profile.get("margin", 20.0)), 30.0)
	bz = maxf(minf(bz, float(profile.get("edge_cap_z", cap))) + float(profile.get("margin", 20.0)), 30.0)
	stats.edge = Vector2(snappedf(bx, 1.0), snappedf(bz, 1.0))
	return {"centre": Vector3(centre.x, ground, centre.z), "ground": ground, "half": Vector2(bx, bz),
		"radius": maxf(bx, bz), "seed": hash(["horizon", map])}

# ---------------------------------------------------------------- the sky and the air

func _air() -> void:
	var env: Environment = _env()
	if env == null:
		return
	if is_instance_valid(game.camera):
		game.camera.far = maxf(game.camera.far, float(profile.get("far", 4000.0)))
	# A map whose own clock drives the sky keeps its material; anything else gets one of ours.
	var current = env.sky.sky_material if env.sky else null
	if current is ShaderMaterial and current.shader == SKY_SHADER:
		sky_material = current
	elif profile.get("sky", "own") == "own":
		static_sky = ShaderMaterial.new()
		static_sky.shader = SKY_SHADER
		sky_material = static_sky
		for key in Profiles.DAY:
			if profile.has(key):
				_put(static_sky, key, profile[key])
		env.sky.sky_material = static_sky
		saved.mode = env.sky.process_mode
		saved.size = env.sky.radiance_size
		env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
		env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	_adopt()
	# Static maps: the fog the far world is seen through, in the sky's own colour.
	if static_sky and profile.has("fog"):
		env.fog_density = profile.fog
	if static_sky and profile.has("fog_colour"):
		env.fog_light_color = profile.fog_colour
	if static_sky and profile.has("fog_sky"):
		saved.fog_sky = env.fog_sky_affect
		env.fog_sky_affect = profile.fog_sky

# A map's own clock may put its horizon sky up a frame or two after the map is built: take it then.
func _adopt() -> void:
	var env: Environment = _env()
	if env == null or env.sky == null:
		return
	var current = env.sky.sky_material
	if current is ShaderMaterial and current.shader == SKY_SHADER and (current != sky_material or not current.has_meta("horizon_place")):
		sky_material = current
		for key in Profiles.PLACE:
			if profile.has(key):
				_put(sky_material, key, profile[key])
		sky_material.set_meta("horizon_place", map)

func _f(material: ShaderMaterial, key: String) -> float:
	var v = material.get_shader_parameter(key)
	return float(v) if v is float or v is int else 0.0

func _put(material: ShaderMaterial, key: String, value) -> void:
	if value is Color:
		value = Vector3(value.r, value.g, value.b)
	material.set_shader_parameter(key, value)

# ---------------------------------------------------------------- the far world

func _build() -> void:
	far_material.shader = FAR_SHADER
	if OS.get_environment("HORIZON_CLEAR") != "":
		far_material.set_shader_parameter("haze_max", 0.0)
	for key in profile.get("far_look", {}):
		_put(far_material, key, profile.far_look[key])
	var bags := {}
	var mouths := []
	var salt := 0
	for layer in profile.get("layers", []):
		salt += 1
		var kind: String = layer.type
		var group: String = layer.get("group", "far")
		if not bags.has(group):
			bags[group] = Bag.new()
		var bag = bags[group]
		var before: int = bag.size()
		match kind:
			"ridge": Scenery.ridge(bag, ctx, layer, salt)
			"plain": Scenery.plain(bag, ctx, layer, salt)
			"mesas": Scenery.mesas(bag, ctx, layer, salt)
			"city":
				var tops: Array = Scenery.city(bag, ctx, layer, salt)
				stats["towers"] = stats.get("towers", 0) + tops.size()
			"stacks":
				for m in Scenery.stacks(bag, ctx, layer, salt):
					mouths.append([m, layer.get("smoke", "smoke")])
			"cooling":
				for m in Scenery.cooling(bag, ctx, layer, salt):
					mouths.append([m, "steam"])
			"cranes": Scenery.cranes(bag, ctx, layer, salt)
			"gantries": Scenery.gantries(bag, ctx, layer, salt)
			"pylons": Scenery.pylons(bag, ctx, layer, salt)
			"sheds": Scenery.sheds(bag, ctx, layer, salt)
			"islands":
				for m in Scenery.islands(bag, ctx, layer, salt):
					mouths.append([m, "ash"])
			"spires": Scenery.spires(bag, ctx, layer, salt)
			"stations": Scenery.stations(bag, ctx, layer, salt)
			"viaduct":
				var line: PackedVector3Array = Scenery.viaduct(bag, ctx, layer, salt)
				if layer.get("traffic", true):
					if not bags.has("traffic"):
						bags["traffic"] = Bag.new()
					Scenery.ribbon(bags.traffic, line, float(layer.get("width", 22.0)) * 0.8, 0.5)
				if layer.get("train", false):
					stats["rail"] = line.size()
					set_meta("rail_%d" % salt, line)
			"sea": _sea(layer)
			"plume":
				for at in layer.get("at", []):
					mouths.append([Scenery._polar(ctx, deg_to_rad(at[0]), Scenery._edge(ctx, deg_to_rad(at[0])) + float(at[1]), float(at[2]) if at.size() > 2 else 0.0), layer.get("smoke", "smoke")])
		if OS.get_environment("HORIZON_LOG") != "":
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for i in range(before, bag.size()):
				lo = lo.min(bag.verts[i])
				hi = hi.max(bag.verts[i])
			print("  layer %d %s +%d %s..%s" % [salt, kind, bag.size() - before, lo.snapped(Vector3.ONE), hi.snapped(Vector3.ONE)])
	var vertices := 0
	for group in bags:
		var bag = bags[group]
		vertices += bag.size()
		if group == "traffic":
			traffic_material = ShaderMaterial.new()
			traffic_material.shader = TRAFFIC_SHADER
			bag.commit(self, "Traffic", traffic_material)
		else:
			bag.commit(self, "Far_" + group, far_material)
	for m in mouths:
		_plume(m[0], m[1])
	stats.vertices = vertices
	stats.plumes = mouths.size()

func _sea(layer: Dictionary) -> void:
	sea_material = ShaderMaterial.new()
	sea_material.shader = SEA_SHADER
	for key in layer:
		if key in ["type", "out", "reach", "y", "arcs", "under", "bays"]:
			continue
		_put(sea_material, key, layer[key])
	var inner: float = ctx.radius * 0.5 + float(layer.get("out", 0.0))
	var reach: float = layer.get("reach", 7000.0)
	var bag = Bag.new()
	var segments := 64
	var rings := 10
	var y: float = layer.get("y", 0.0)
	if layer.has("from_z"):      # a straight shore: everything south of a line
		for j in rings:
			var z0 := lerpf(layer.from_z, reach, pow(float(j) / rings, 2.0))
			var z1 := lerpf(layer.from_z, reach, pow(float(j + 1) / rings, 2.0))
			for i in 24:
				var x0 := (i / 12.0 - 1.0) * reach
				var x1 := ((i + 1) / 12.0 - 1.0) * reach
				bag.quad(Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), Color.WHITE, 0.0, Vector2.ZERO, Vector2.ZERO, Vector3.UP)
		for bay: Rect2 in layer.get("bays", []):      # and where the shore turns inland
			var p := bay.position
			var e := bay.end
			bag.quad(Vector3(p.x, y, e.y), Vector3(e.x, y, e.y), Vector3(e.x, y, p.y), Vector3(p.x, y, p.y), Color.WHITE, 0.0, Vector2.ZERO, Vector2.ZERO, Vector3.UP)
	else: for j in rings:
		var r0 := lerpf(inner, reach, pow(float(j) / rings, 2.0))
		var r1 := lerpf(inner, reach, pow(float(j + 1) / rings, 2.0))
		for s in segments:
			var a0 := TAU * s / segments
			var a1 := TAU * (s + 1) / segments
			if Scenery._in_arc(layer, (a0 + a1) * 0.5) < 0.5:
				continue
			var c: Vector3 = ctx.centre
			bag.quad(Vector3(c.x + sin(a0) * r0, y, c.z - cos(a0) * r0), Vector3(c.x + sin(a1) * r0, y, c.z - cos(a1) * r0),
				Vector3(c.x + sin(a1) * r1, y, c.z - cos(a1) * r1), Vector3(c.x + sin(a0) * r1, y, c.z - cos(a0) * r1), Color.WHITE, 0.0, Vector2.ZERO, Vector2.ZERO, Vector3.UP)
	sea_material.set_shader_parameter("centre", Vector2(ctx.centre.x, ctx.centre.z))
	sea_material.set_shader_parameter("inner_r", inner)
	var node = bag.commit(self, "FarSea", sea_material)
	if node and layer.get("under", true):
		node.sorting_offset = -10.0

const SMOKE := {
	"smoke": [Color(0.32, 0.31, 0.3), 0.75, Color(0, 0, 0)],
	"steam": [Color(0.86, 0.87, 0.88), 0.6, Color(0, 0, 0)],
	"ash": [Color(0.24, 0.22, 0.22), 0.85, Color(1.0, 0.35, 0.1)],
	"fire": [Color(0.2, 0.18, 0.17), 0.85, Color(1.0, 0.45, 0.12)],
	"dust": [Color(0.72, 0.58, 0.42), 0.4, Color(0, 0, 0)],
	"rain": [Color(0.46, 0.5, 0.56), 0.42, Color(0, 0, 0)],
}

func _plume(at: Vector3, kind: String) -> void:
	var look: Array = SMOKE.get(kind, SMOKE.smoke)
	var material := ShaderMaterial.new()
	material.shader = PLUME_SHADER
	_put(material, "tint", look[0])
	material.set_shader_parameter("density", look[1])
	_put(material, "base_glow", look[2])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([ctx.seed, at])
	var w: Vector2 = profile.get("wind", Vector2(1.0, 0.35))
	material.set_shader_parameter("lean", w.normalized() * rng.randf_range(0.25, 0.6))
	material.set_shader_parameter("rise", rng.randf_range(0.03, 0.07))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	var node := MeshInstance3D.new()
	node.name = "Plume"
	node.mesh = quad
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 600.0
	var tall: float = rng.randf_range(160.0, 320.0) * (1.6 if kind == "ash" else 1.0)
	node.position = at
	node.scale = Vector3(tall * 0.22, tall, 1.0)
	if kind == "rain":
		material.set_shader_parameter("streaks", 1.0)
		material.set_shader_parameter("lean", Vector2(0.05, 0.02))
		node.scale = Vector3(rng.randf_range(220.0, 420.0), rng.randf_range(520.0, 700.0), 1.0)
		node.position.y = ctx.ground - 20.0
	add_child(node)
	plume_materials.append(material)

# ---------------------------------------------------------------- the light, four times a second

func _process(delta: float) -> void:
	wait -= delta
	if wait > 0.0:
		return
	wait = 0.25
	_tick()

func _tick() -> void:
	var env: Environment = _env()
	if env == null or not is_instance_valid(game.arena_key_light):
		return
	_adopt()
	var key: DirectionalLight3D = game.arena_key_light
	var toward: Vector3 = key.global_transform.basis.z.normalized()
	var energy: float = key.light_energy if key.visible else 0.0
	var sun: Color = key.light_color * clampf(energy, 0.0, 2.2) * float(profile.get("far_sun", 0.8))
	var amb: Color = env.ambient_light_color * env.ambient_light_energy * float(profile.get("far_ambient", 0.55))
	var fog: Color = env.fog_light_color
	var night := 0.0
	var horizon_c := fog
	var zenith_c := fog
	if sky_material:
		night = _f(sky_material, "night")
		var h = sky_material.get_shader_parameter("horizon")
		var z = sky_material.get_shader_parameter("zenith")
		if h is Vector3:
			horizon_c = Color(h.x, h.y, h.z)
		if z is Vector3:
			zenith_c = Color(z.x, z.y, z.z)
	if static_sky and profile.has("horizon_fog"):
		# A map that changes its own fog (Fogbound's two phases) takes its sky's horizon with it.
		var k: float = profile.horizon_fog
		var base_h: Color = profile.get("horizon", horizon_c)
		var base_z: Color = profile.get("zenith", zenith_c)
		horizon_c = base_h.lerp(fog, k)
		zenith_c = base_z.lerp(fog.darkened(0.6), k * 0.5)
		static_sky.set_shader_parameter("horizon", Vector3(horizon_c.r, horizon_c.g, horizon_c.b))
		static_sky.set_shader_parameter("zenith", Vector3(zenith_c.r, zenith_c.g, zenith_c.b))
	if static_sky:
		# A fixed sky: the key light is the sun by day and the moon by night.
		if profile.get("moonlit", false):
			static_sky.set_shader_parameter("moon_dir", toward)
			static_sky.set_shader_parameter("sun_dir", Vector3(-toward.x, -absf(toward.y) - 0.25, -toward.z).normalized())
		elif not profile.has("sun_dir"):
			static_sky.set_shader_parameter("sun_dir", toward)
	if sky_material and profile.get("moon_follows_key", false):
		# Dustbowl's key light is the sun by day and the moon by night: the sky follows it.
		var down := Vector3(-toward.x, -absf(toward.y) - 0.3, -toward.z).normalized()
		sky_material.set_shader_parameter("sun_dir", toward.lerp(down, smoothstep(0.35, 0.9, night)).normalized())
		sky_material.set_shader_parameter("moon_dir", toward if night > 0.6 else Vector3(-toward.x, 0.45, -toward.z).normalized())
	var haze: Color = fog.lerp(horizon_c, float(profile.get("haze_sky", 0.35)))
	# How far one can see beyond the arena is the place's own (`clear`, metres to two-thirds haze), not
	# the arena's fog, which is set for the fight and would bury a range 2 km out. When the weather
	# thickens the arena's fog past what it was on arrival, the far world closes in by the same share.
	# A place whose far world should be its fog (Fogbound) sets `clear` to 0.
	var scale: float
	var clear: float = profile.get("clear", 2600.0)
	if clear <= 0.0:
		var density: float = maxf(env.fog_density * float(profile.get("far_fog", 1.0)), float(profile.get("far_fog_min", 0.00035)))
		scale = 1.0 / density
	else:
		if fog_ref <= 0.0:
			fog_ref = maxf(env.fog_density, 0.0001)
		scale = clear / clampf(env.fog_density / fog_ref, 0.6, 8.0)
	var near: float = profile.get("haze_near", 0.0)
	# Under Shadow Fog nothing far off can be seen. The far world is drawn without the arena's fog, so it
	# would stand sharp over ground that has vanished: it becomes the fog itself, and what flies, smokes
	# or shines out there is put away.
	var cover: Node = get_parent().get_node_or_null("ShadowFog")
	var murky: bool = cover != null and cover.on
	if murky:
		haze = fog
		horizon_c = fog
		zenith_c = fog
		scale = 1.0 / maxf(env.fog_density, 0.001)
		near = 0.0
	_cover(murky)
	for m in [far_material, sea_material, traffic_material] + plume_materials:
		if m == null:
			continue
		m.set_shader_parameter("haze", Vector3(haze.r, haze.g, haze.b))
		m.set_shader_parameter("haze_scale", scale)
		m.set_shader_parameter("haze_near", near)
		m.set_shader_parameter("night", night)
		m.set_shader_parameter("sun_dir", toward)
	var high: Color = haze.lerp(zenith_c, 0.35)
	far_material.set_shader_parameter("haze_high", Vector3(high.r, high.g, high.b))
	far_material.set_shader_parameter("sun_colour", Vector3(sun.r, sun.g, sun.b))
	far_material.set_shader_parameter("ambient", Vector3(amb.r, amb.g, amb.b))
	far_material.set_shader_parameter("ground_y", ctx.ground)
	if sky_material:
		far_material.set_shader_parameter("flash", _f(sky_material, "flash"))
	if not lakes_found:
		lakes_found = true
		for node: Node in get_parent().find_children("*", "MeshInstance3D", true, false):
			var lm := (node as MeshInstance3D).material_override as ShaderMaterial
			if lm and lm.shader and lm.shader.resource_path == "res://vault/lake_surface.gdshader" and not lm in lakes:
				lakes.append(lm)
	for lm: ShaderMaterial in lakes:
		var lit_sun := sun * (1.0 - night * 0.85)
		lm.set_shader_parameter("sky_zenith", Vector3(zenith_c.r, zenith_c.g, zenith_c.b))
		lm.set_shader_parameter("sky_horizon", Vector3(horizon_c.r, horizon_c.g, horizon_c.b))
		lm.set_shader_parameter("sky_sun_dir", toward)
		lm.set_shader_parameter("sky_sun", Vector3(lit_sun.r, lit_sun.g, lit_sun.b))
		lm.set_shader_parameter("sky_amount", float(profile.get("lake_sky", 0.55)))
	if sea_material:
		sea_material.set_shader_parameter("zenith", Vector3(zenith_c.r, zenith_c.g, zenith_c.b))
		sea_material.set_shader_parameter("sun_colour", Vector3(sun.r, sun.g, sun.b))
	for m in plume_materials:
		var lit := sun.lightened(0.1)
		m.set_shader_parameter("lit", Vector3(lit.r, lit.g, lit.b))
	if life:
		life.light(haze, night, toward, sun)
	if shafts:
		shafts.light(toward, key.light_color * clampf(energy, 0.0, 1.6) * float(profile.shafts.get("tint", 0.35)), night, _f(sky_material, "cloud") if sky_material else 0.4)

func _cover(murky: bool) -> void:
	if murky != murk_saved.is_empty():
		return
	for node: Node in get_children():
		if node is Node3D and (node == life or node == shafts or (node is GeometryInstance3D and node.material_override in plume_materials + [traffic_material])):
			node.visible = not murky
			if node == shafts:
				node.set_process(not murky)
	if murky:
		for m: ShaderMaterial in [far_material, sea_material]:
			if m != null:
				murk_saved.append([m, m.get_shader_parameter("haze_max")])
				m.set_shader_parameter("haze_max", 1.0)
	else:
		for row: Array in murk_saved:
			(row[0] as ShaderMaterial).set_shader_parameter("haze_max", row[1])
		murk_saved.clear()
