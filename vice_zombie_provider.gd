extends RefCounted

const catalog_index = MapCatalog.VICE_DISTRICT
const Life = preload("vice_life.gd")
const Builder = preload("arena_builder.gd")
const Art = preload("arena_art.gd")
const Architecture = preload("vice_architecture.gd")
const Site = preload("arena_site.gd")
const Dressing = preload("res://zombie/dressing.gd")
const Profiles = preload("res://zombie/profiles.gd")

var data: Dictionary
var game = null
var _cleanup_done := false
var _undo_env := {}
var _undo_mats := {}
var dressing

func bind(g):
	game = g
	data = g.arena_info

static func configure(info, life):
	info.zombie_life = life
	info.zombie_spawns = info.spawn_points.duplicate()
	info.zombie_conversion_points = []
	for person in life.crowd.people:
		if person.role == "walk":
			info.zombie_conversion_points.append({"person": person, "position": person.home})
	info.zombie_nav = {"nodes": info.nav_nodes, "edges": info.nav_edges}
	var root: Node3D = life.get_parent() as Node3D
	var roads = info.vehicle_ai_nodes
	var entries = []
	# Street: the vehicle routes, the classic ground the horde pours in from.
	for edge in info.vehicle_ai_edges:
		var a = roads[edge[0]]
		var b = roads[edge[1]]
		if a.y > 3 or a.y < -1 or a.distance_to(b) < 3: continue
		entries.append(_entry(a, b, 0, "street"))
	# Underground: metro platforms, sewer nodes and the service passages.
	for meta_key in ["vice_orbit_platform", "vice_harbour_platform"]:
		var pts: Array = root.get_meta(meta_key, [])
		if pts.size() >= 2:
			entries.append(_entry(pts[0], pts[1], 1, "metro"))
	for meta_key in ["vice_orbit_exit", "vice_harbour_exit"]:
		var pts: Array = root.get_meta(meta_key, [])
		if pts.size() >= 2:
			entries.append(_entry(pts[0], pts[1], 2, "station"))
	var sewer_seen := {}
	for node_key in info.nav_nodes:
		var p: Vector3 = info.nav_nodes[node_key]
		if p.y < -1.0 and not sewer_seen.has(node_key):
			sewer_seen[node_key] = true
			entries.append(_entry(p, p + Vector3(6, 0, 0), 3, "sewer"))
	# Interiors and walkable interiors: venues, the market, the izakaya, the listening bar.
	for room: Rect2 in root.get_meta("indoors", []):
		var c := Vector3(room.get_center().x, 0.3, room.get_center().y)
		entries.append(_entry(c, c + Vector3(4, 0, 0), 4, "interior"))
	for meta_key in ["vice_market_walk", "vice_listening_route", "vice_izakaya_route", "vice_izakaya_in"]:
		var pts: Array = root.get_meta(meta_key, [])
		if pts.size() >= 2:
			entries.append(_entry(pts[0], pts[pts.size() - 1], 4, "interior"))
	info.zombie_horde_entries = entries

static func _entry(a: Vector3, b: Vector3, sector_offset: int, zone: String) -> Dictionary:
	return {"position": a, "route": b, "weight": 1,
		"sector": posmod(roundi(atan2(a.z, a.x) * 2 / PI) + sector_offset, 4), "zone": zone}

func spawn_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	points.assign(data.zombie_spawns)
	return points

func horde_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	entries.assign(data.zombie_horde_entries)
	return entries

func conversion_points() -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	points.assign(data.zombie_conversion_points)
	return points

func navigation_data() -> Dictionary:
	return data.zombie_nav

# The imported Polyy.AI zombies, baked to zombie_art/*.scn, one metre-tall rig each.
# Shamblers fill the middle, a runner leads the lunge variant, and the brutes are tougher.
const SHAMBLERS := ["zombie_ragged", "zombie_cop", "zombie_overalls", "zombie_green_sweater",
	"zombie_rotten_suit", "zombie_office_clerk", "zombie_grocer", "zombie_chef",
	"zombie_bathrobe", "zombie_red_dress", "zombie_yellow_hoodie", "zombie_red_hoodie"]
const RUNNERS := ["zombie_runner"]
const TOUGH := ["zombie_brute", "zombie_bloater", "zombie_butcher"]

func tuning() -> Dictionary:
	var out := Profiles.of(catalog_index)
	out.near = 24.0
	out.far = 62.0
	out.interval = 40.0
	out.initial = 0
	out.speed = 1.0
	return out

func audio_events() -> Array[Dictionary]:
	return [{"cue": "damage", "radius": 25}, {"cue": "impact", "radius": 45}]

# ---------------------------------------------------------------- the apocalypse

# Dress the still-living night city as an outbreak: dead neon, broken glass, wrecked cars,
# fires, smoke, barricades and blood, all exclusive to Zombie Apocalypse. Everything here is
# reversible — `cleanup()` puts the environment and the shared building materials back.
func dress(root: Node3D, life) -> void:
	_cleanup_done = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xDEAD
	# The shared outbreak (air, dead lamps and signs, greyed facades, litter, blood, writing on the walls,
	# smoke over the roofs); the district's own places get their ruin below.
	dressing = Dressing.new()
	root.add_child(dressing)
	dressing.build(game, Profiles.of(catalog_index), root.get_node_or_null("Soundscape"))
	# The horde entries carry a zone label, so each part of the district gets its own ruin.
	var street := []
	var metro := []
	var sewer := []
	var interior := []
	for e in data.zombie_horde_entries:
		match str(e.get("zone", "")):
			"metro": metro.append(e.position)
			"sewer": sewer.append(e.position)
			"interior": interior.append(e.position)
			_: street.append(e)
	_road_dressing(root, life, street, rng)
	_market_dressing(root, life, rng)
	_metro_dressing(root, life, metro, rng)
	_sewer_dressing(root, life, sewer, rng)
	_venue_dressing(root, life, interior, rng)

func cleanup() -> void:
	if _cleanup_done:
		return
	_cleanup_done = true
	if dressing and is_instance_valid(dressing):
		dressing.cleanup()
	dressing = null
	_restore_light()
	_restore_materials()

func _apocalypse_light(rng: RandomNumberGenerator) -> void:
	if game == null:
		return
	var env: Environment = game.world_environment.environment
	_undo_env = {
		"ambient": env.ambient_light_color, "fog": env.fog_light_color, "fog_density": env.fog_density,
		"ambient_energy": env.ambient_light_energy, "exposure": env.tonemap_exposure,
		"glow": env.glow_intensity, "glow_threshold": env.glow_hdr_threshold,
		"saturation": env.adjustment_saturation, "sky_energy": game.arena_sky_material.energy_multiplier,
		"key_energy": game.arena_key_light.light_energy, "key_color": game.arena_key_light.light_color,
	}
	env.ambient_light_color = Color(0.16, 0.20, 0.21)
	env.fog_light_color = Color(0.11, 0.13, 0.12)
	env.fog_density = 0.0065
	env.ambient_light_energy = 1.0
	env.tonemap_exposure = 0.95
	env.glow_intensity = 0.32
	env.glow_hdr_threshold = 1.35
	env.adjustment_saturation = 0.72
	game.arena_sky_material.energy_multiplier = 0.35
	game.arena_key_light.light_color = Color(0.55, 0.62, 0.70)
	game.arena_key_light.light_energy = 0.5

func _restore_light() -> void:
	if game == null or _undo_env.is_empty():
		return
	var env: Environment = game.world_environment.environment
	env.ambient_light_color = _undo_env.ambient
	env.fog_light_color = _undo_env.fog
	env.fog_density = _undo_env.fog_density
	env.ambient_light_energy = _undo_env.ambient_energy
	env.tonemap_exposure = _undo_env.exposure
	env.glow_intensity = _undo_env.glow
	env.glow_hdr_threshold = _undo_env.glow_threshold
	env.adjustment_saturation = _undo_env.saturation
	game.arena_sky_material.energy_multiplier = _undo_env.sky_energy
	game.arena_key_light.light_energy = _undo_env.key_energy
	game.arena_key_light.light_color = _undo_env.key_color
	_undo_env = {}

# The district's surfaces are shared ShaderMaterials from arena_art. Duplicate each one and
# desaturate it, so the neon city goes cold and grey — without ever touching the cached copies.
func _desaturate_buildings() -> void:
	if game == null or not is_instance_valid(game.arena_root):
		return
	_undo_mats = {}
	var seen := {}
	for piece: MeshInstance3D in game.arena_root.find_children("*", "MeshInstance3D", true, false):
		var orig: Material = piece.material_override
		if not orig is ShaderMaterial:
			continue
		if not seen.has(orig):
			seen[orig] = _desaturate(orig as ShaderMaterial)
		if not piece.has_meta("_apoc_orig"):
			piece.set_meta("_apoc_orig", orig)
		piece.material_override = seen[orig]

func _desaturate(orig: ShaderMaterial) -> ShaderMaterial:
	var m := orig.duplicate(true) as ShaderMaterial
	for key in ["tint", "win_a", "win_b", "pool"]:
		var v = m.get_shader_parameter(key)
		if v is Vector3:
			var c: Vector3 = v
			var lum := (c.x + c.y + c.z) / 3.0
			m.set_shader_parameter(key, Vector3(lum * 0.62, lum * 0.58, lum * 0.66))
	return m

func _restore_materials() -> void:
	if game == null or not is_instance_valid(game.arena_root):
		_undo_mats = {}
		return
	for piece: MeshInstance3D in game.arena_root.find_children("*", "MeshInstance3D", true, false):
		if piece.has_meta("_apoc_orig"):
			piece.material_override = piece.get_meta("_apoc_orig")
			piece.remove_meta("_apoc_orig")
	_undo_mats = {}

# ---------------------------------------------------------------- shared dressing pieces

func _flicker(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float, life, speed: float = 11.0) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = reach * 3.0
	parent.add_child(lamp)
	life.pulses.append({"node": lamp, "base": energy, "speed": speed, "phase": randf() * TAU})
	lamp.tree_exiting.connect(func():
		life.pulses = life.pulses.filter(func(p): return p.node != lamp))
	return lamp

func _strobe(parent: Node3D, at: Vector3, color: Color, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = 0.0
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	parent.add_child(lamp)
	var t := lamp.create_tween().set_loops()
	t.tween_property(lamp, "light_energy", 2.4, 0.08)
	t.tween_interval(0.5 + randf() * 0.7)
	t.tween_property(lamp, "light_energy", 0.0, 0.05)
	t.tween_interval(0.35 + randf() * 0.9)

func _fire(parent: Node3D, at: Vector3, rng: RandomNumberGenerator, scale := 1.0) -> void:
	var fire := CPUParticles3D.new()
	fire.amount = int(30 * scale)
	fire.lifetime = 1.9
	fire.position = at
	fire.gravity = Vector3(0.4, 1.8, 0)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.4 * scale
	fire.mesh = BoxMesh.new()
	fire.mesh.size = Vector3(0.18, 0.4, 0.18) * scale
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fire.mesh.material = mat
	fire.color_ramp = Gradient.new()
	fire.color_ramp.set_color(0, Color.YELLOW)
	fire.color_ramp.set_color(1, Color(0.2, 0.19, 0.2, 0))
	fire.color_ramp.add_point(0.3, Color.ORANGE_RED)
	fire.color_ramp.add_point(0.52, Color(0.1, 0.09, 0.1, 0.8))
	parent.add_child(fire)
	var glow := OmniLight3D.new()
	glow.position = at + Vector3.UP * 0.4
	glow.light_color = Color.ORANGE_RED
	glow.light_energy = 1.4 * scale
	glow.omni_range = 7.0 * scale
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 20.0
	parent.add_child(glow)

func _smoke(parent: Node3D, at: Vector3, rng: RandomNumberGenerator, amount := 26) -> void:
	var smoke := CPUParticles3D.new()
	smoke.amount = amount
	smoke.lifetime = 4.5
	smoke.position = at
	smoke.gravity = Vector3(0.1, 0.7, 0)
	smoke.direction = Vector3.UP
	smoke.spread = 22.0
	smoke.initial_velocity_min = 0.8
	smoke.initial_velocity_max = 1.6
	smoke.mesh = SphereMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.09, 0.1, 0.11, 0.16)
	smoke.mesh.material = mat
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.6, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	smoke.scale_amount_curve = curve
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(smoke)

func _sparks(parent: Node3D, at: Vector3) -> void:
	var sparks := CPUParticles3D.new()
	sparks.amount = 24
	sparks.lifetime = 0.4
	sparks.position = at
	sparks.direction = Vector3.UP
	sparks.spread = 60.0
	sparks.initial_velocity_min = 3.0
	sparks.initial_velocity_max = 7.0
	sparks.gravity = Vector3(0, -9.0, 0)
	sparks.mesh = BoxMesh.new()
	sparks.mesh.size = Vector3(0.03, 0.03, 0.03)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.3)
	mat.emission_energy_multiplier = 2.0
	sparks.mesh.material = mat
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sparks)

func _blood(parent: Node3D, at: Vector3, rng: RandomNumberGenerator, mat: StandardMaterial3D, count := 6) -> void:
	for i in count:
		var off := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
		var w := rng.randf_range(0.1, 0.5)
		Builder.add_detail_cylinder(parent, "Blood", at + off, w, w, 0.015, mat)

func _debris(parent: Node3D, at: Vector3, rng: RandomNumberGenerator, mat: StandardMaterial3D, count := 5) -> void:
	for i in count:
		var off := Vector3(rng.randf_range(-2.5, 2.5), 0.05, rng.randf_range(-2.5, 2.5))
		var s := Vector3(rng.randf_range(0.15, 0.5), rng.randf_range(0.08, 0.2), rng.randf_range(0.15, 0.5))
		Builder.add_detail(parent, "Rubble", at + off, s, mat, Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6))

func _barricade(parent: Node3D, at: Vector3, yaw: float, wood: StandardMaterial3D, dark: StandardMaterial3D, rng: RandomNumberGenerator) -> void:
	var unit := Node3D.new()
	unit.position = at
	unit.rotation.y = yaw
	parent.add_child(unit)
	for i in 5:
		var x := (i - 2) * 0.9
		Builder.add_detail(unit, "Plank", Vector3(x, 0.55 + rng.randf() * 0.4, rng.randf_range(-0.05, 0.05)), Vector3(0.7, 0.12, 0.06), wood, Vector3(rng.randf() * 0.4, 0, rng.randf() * 0.3))
	for i in 3:
		var x := (i - 1) * 1.5
		Builder.add_detail(unit, "Sandbag", Vector3(x, 0.24, -0.4), Vector3(1.3, 0.5, 0.8), dark, Vector3(0.2, 0, 0))

func _wreck(parent: Node3D, at: Vector3, yaw: float, rng: RandomNumberGenerator, burnt: bool) -> void:
	var hull := Builder.create_material(Color("1a1b20"), 0.5, 0.6)
	var scorch := Builder.create_material(Color("120d0c"), 0.4, 0.8)
	var glass := Builder.create_material(Color("0a0d10"), 0.0, 0.2)
	var wreck := Node3D.new()
	wreck.position = at
	wreck.rotation.y = yaw + rng.randf_range(-0.3, 0.3)
	parent.add_child(wreck)
	Builder.add_detail(wreck, "Hull", Vector3.UP * 0.6, Vector3(2.1, 0.62, 4.6), hull if not burnt else scorch)
	Builder.add_detail(wreck, "Cabin", Vector3.UP * 1.12, Vector3(1.7, 0.55, 2.3), hull)
	for x in [-1.0, 1.0]:
		for z in [-1.5, 1.5]:
			Builder.add_detail_cylinder(wreck, "Wheel", Vector3(x, 0.38, z), 0.39, 0.39, 0.22, scorch, Vector3(0, 0, PI / 2))
	Builder.add_detail(wreck, "Hood", Vector3(0, 0.8, 1.9), Vector3(1.6, 0.3, 0.9), scorch, Vector3(0.1, 0, 0))
	for j in 6:
		Builder.add_detail(wreck, "Glass", Vector3(rng.randf_range(-1.0, 1.0), 0.1, rng.randf_range(-1.0, 1.0)), Vector3(0.2, 0.04, 0.3), glass, Vector3(0, rng.randf() * TAU, 0))
	if burnt:
		_fire(wreck, Vector3(0, 1.2, 1.5), rng, 0.8)
		_smoke(wreck, Vector3(0, 1.6, 1.5), rng, 18)

# ---------------------------------------------------------------- zone dressing

func _road_dressing(parent: Node3D, life, street: Array, rng: RandomNumberGenerator) -> void:
	var blood := Builder.create_material(Color("480d13"), 0.0, 0.74)
	var wood := Builder.create_material(Color("3a2a1c"), 0.4, 0.8)
	var dark := Builder.create_material(Color("15161b"), 0.5, 0.7)
	var i := 0
	for e in street:
		i += 1
		if i % 3 != 0:
			continue
		var at: Vector3 = e.position
		var yaw := atan2(e.route.x - at.x, e.route.z - at.z)
		at.y = 0.02
		if i % 6 == 0:
			# A real car off the lane, wrecked, and a barricade across the pavement beside it.
			var side := Vector3(cos(yaw), 0, -sin(yaw))
			var car_at: Vector3 = at + side * 4.2
			if dressing and dressing._room(car_at, Vector3(1.25, 1.0, 2.4), yaw) and dressing._clear_of_keep(car_at, 5.0):
				var blood_rows := []
				dressing._wreck(car_at, yaw + rng.randf_range(-0.5, 0.5), blood_rows)
				dressing._stains(blood_rows)
			var block_at: Vector3 = at - side * 5.0
			if dressing and dressing._room(block_at, Vector3(1.9, 0.6, 0.6), yaw) and dressing._clear_of_keep(block_at, 4.0):
				dressing._barricade(block_at, yaw)
		else:
			_debris(parent, at, rng, dark, 4)
			_blood(parent, at, rng, blood, 4)
			if i % 9 == 0:
				_fire(parent, at + Vector3(0, 0.3, 2.5), rng)
				_smoke(parent, at + Vector3(0, 1.2, 2.5), rng)
		if i % 5 == 0:
			_flicker(parent, at + Vector3(0, 4.4, 0), Color(1.0, 0.5, 0.25), 2.6, 9.0, life)
		if i % 7 == 0:
			_strobe(parent, at + Vector3(1.5, 1.2, 0), Color(1.0, 0.2, 0.1), 10.0)
			_sparks(parent, at + Vector3(0, 4.8, 0))

func _market_dressing(parent: Node3D, life, rng: RandomNumberGenerator) -> void:
	var root: Node3D = game.arena_root if game else null
	if root == null:
		return
	var blood := Builder.create_material(Color("4a0e14"), 0.0, 0.7)
	var dark := Builder.create_material(Color("131418"), 0.5, 0.7)
	var walk: Array = root.get_meta("vice_market_walk", [])
	for j in walk.size():
		_blood(parent, walk[j], rng, blood, 5)
		_debris(parent, walk[j], rng, dark, 3)
		_flicker(parent, walk[j] + Vector3(0, 3.2, 0), Color(1.0, 0.42, 0.2), 1.6, 7.0, life, 7.0)
	# Abandoned market: a toppled stall, scattered goods, smoke from a burnt-out grill.
	var lane: Array = root.get_meta("vice_lantern_lane", [])
	if lane.size() >= 2:
		var mid: Vector3 = (lane[0] as Vector3).lerp(lane[1] as Vector3, 0.5)
		Builder.add_detail(parent, "Stall", mid + Vector3(0, 0.4, 0), Vector3(3.2, 0.9, 1.2), Builder.create_material(Color("2c2018"), 0.3, 0.8), Vector3(0.35, 0, 0.12))
		_smoke(parent, mid + Vector3(0, 1.2, 1.4), rng, 22)
		_strobe(parent, mid + Vector3(0, 2.6, 0), Color(1.0, 0.24, 0.1), 9.0)
	var threshold: Array = root.get_meta("vice_lantern_threshold", [])
	if threshold.size() >= 2:
		_barricade(parent, threshold[0] + Vector3(1.5, 0, 0), 0.4, Builder.create_material(Color("3a2a1c"), 0.4, 0.8), dark, rng)

func _metro_dressing(parent: Node3D, life, metro: Array, rng: RandomNumberGenerator) -> void:
	var blood := Builder.create_material(Color("4a0e14"), 0.0, 0.7)
	var dark := Builder.create_material(Color("101216"), 0.5, 0.7)
	for at in metro:
		_blood(parent, at, rng, blood, 6)
		_debris(parent, at, rng, dark, 4)
		_flicker(parent, at + Vector3(0, 2.6, 0), Color(0.9, 1.0, 1.0), 1.8, 8.0, life, 17.0)
		_strobe(parent, at + Vector3(0, 1.4, 1.0), Color(1.0, 0.16, 0.1), 9.0)
		if rng.randf() < 0.4:
			_sparks(parent, at + Vector3(0, 3.0, 0))
	# Fog pooling on the platforms.
	var fog := StandardMaterial3D.new()
	fog.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fog.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fog.albedo_color = Color(0.16, 0.19, 0.2, 0.12)
	var cloud := MeshInstance3D.new()
	cloud.mesh = SphereMesh.new()
	cloud.mesh.radius = 6.0
	cloud.mesh.height = 12.0
	cloud.mesh.material = fog
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for at in metro:
		var m := cloud.duplicate()
		m.position = at + Vector3(0, -0.5, 0)
		m.scale = Vector3(1, 0.2, 1)
		parent.add_child(m)

func _sewer_dressing(parent: Node3D, life, sewer: Array, rng: RandomNumberGenerator) -> void:
	var blood := Builder.create_material(Color("420c12"), 0.0, 0.7)
	var dark := Builder.create_material(Color("0f1114"), 0.5, 0.7)
	for at in sewer:
		_blood(parent, at, rng, blood, 3)
		_debris(parent, at, rng, dark, 3)
		_flicker(parent, at + Vector3(0, 2.4, 0), Color(0.5, 1.0, 0.6), 1.2, 6.0, life, 13.0)

func _venue_dressing(parent: Node3D, life, interior: Array, rng: RandomNumberGenerator) -> void:
	var blood := Builder.create_material(Color("4a0e14"), 0.0, 0.7)
	var dark := Builder.create_material(Color("15161b"), 0.5, 0.7)
	var root: Node3D = game.arena_root if game else null
	if root == null:
		return
	# Dance floors and cabaret take the worst of it: fire, smoke, blood and a toppled table.
	var floors: Array = root.get_meta("vice_dance_floors", [])
	for entry in floors:
		var c: Vector2 = entry[0]
		var at := Vector3(c.x, 0.3, c.y)
		_blood(parent, at, rng, blood, 6)
		_fire(parent, at + Vector3(0, 0.5, 2.0), rng)
		_smoke(parent, at + Vector3(0, 1.6, 2.0), rng, 24)
		Builder.add_detail(parent, "Table", at + Vector3(1.5, 0.4, -1.0), Vector3(2.0, 0.16, 1.0), Builder.create_material(Color("2c2018"), 0.3, 0.8), Vector3(0.4, 0, 0.2))
		_strobe(parent, at + Vector3(0, 2.8, 0), Color(1.0, 0.2, 0.2), 8.0)
	for at in interior:
		_blood(parent, at, rng, blood, 3)
		_debris(parent, at, rng, dark, 3)
		_flicker(parent, at + Vector3(0, 3.0, 0), Color(1.0, 0.55, 0.3), 1.6, 7.0, life, 9.0)

func _broken_neon(parent: Node3D, rng: RandomNumberGenerator) -> void:
	if game == null or not is_instance_valid(game.arena_root):
		return
	var index := 0
	for mesh: MeshInstance3D in game.arena_root.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.material_override as ShaderMaterial
		if mat == null or not mat.get_shader_parameter("accent") is Color:
			continue
		index += 1
		if index % 3 != 0:
			continue
		# A dead, corrupted screen: near-black with the faintest flicker of its accent.
		var dead := mat.duplicate(true) as ShaderMaterial
		dead.set_shader_parameter("accent", Color(0.05, 0.05, 0.07))
		if not mesh.has_meta("_apoc_orig"):
			mesh.set_meta("_apoc_orig", mat)
		mesh.material_override = dead
