extends Node3D
# Stooge City: six finished districts and the quarters between them, as one place. It was all built
# once and laid down as 64 m tiles (tools/metro_bake.gd; the plan is metro/plan.gd, the new quarters
# metro/fabric.gd). Here the ground stands from the start, so nothing ever falls through it; what is
# drawn, who is about and which lamps burn come and go around whoever is looking; and beyond that a
# plain version of every tile keeps the skyline.
const Plan := preload("res://metro/plan.gd")
const Crowd := preload("res://civilians.gd")
const TILES := "res://metro/tiles/%s/%s%d_%d.%s"
const NEAR := 176.0         # metres from you to a tile's nearest edge: drawn in full inside this
const GONE := 232.0         # and let go beyond this
const FOLK := 84.0
const MOST_FOLK := 72      # the last third is kept for people close by
const LAMPS := 22           # real lamps, handed from post to post as you go
const LAMP_REACH := 90.0
const WORDS := 120.0

var game
var live: Array = []         # the tiles that are in, or on their way
var tiles: Array = []       # {id, key, file, mid, state 0 away 1 coming 2 here, node, far, people, lamps, signs, crowd, waiting}
var mats: Array = []
var lamp_pool: Array = []
var weather
var tick := 0
var folk := 0
var eye_override = null     # tests look from here
var stats := {}
var trains: Array = []
var ruined := false         # the same city after the outbreak: dead lamps, dead signs, nobody about (metro/ruin.gd)
var gone_off := {}          # material -> what it looks like now
var blocks: Array = []      # [middle, its far mesh, the tiles it stands for, whether it is standing for them]

static func grade() -> Dictionary:
	return {"identity": 1.0, "ambient": Color(0.62, 0.62, 0.70), "fog": Color(0.50, 0.46, 0.48), "fog_density": 0.0007,
		"light_energy": 1.5, "light_a": Color(1.0, 0.90, 0.78), "exposure": 1.2, "sky_energy": 1.0, "sky_mul": 0.9, "glow": 0.9}

static func build(root: Node3D) -> Dictionary:
	var city = new()
	city.name = "Metro"
	city.game = root.get_parent()
	city.ruined = city.game != null and city.game.get("mp") != null and city.game.mp.zombie
	root.add_child(city)
	return city._raise()

func _raise() -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var spawns: Array = []
	var pickups: Array = []
	var spots: Array = []
	var rides: Array = []
	var nav := {}
	var edges: Array = []
	var routes: Array = []
	var crossings: Array = []
	var stairs: Array = []
	var keys := {}
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)
	for id: String in Plan.ALL + (Plan.RUINS if ruined else []):
		var drawn: String = Plan.HORROR.get(id, id) if ruined else id
		if not ResourceLoader.exists("res://metro/%s_facts.res" % drawn): drawn = id
		var path := "res://metro/%s_facts.res" % drawn
		if not ResourceLoader.exists(path): continue
		var facts: Dictionary = load(path).get_meta("facts")
		if not facts.has("tiles"): continue
		var at: Vector3 = facts.at
		for key in facts.mats: keys[key] = true
		for row: Array in facts.tiles: _tile(drawn, row, at, ground)
		for p in facts.get("spawn_points", []): spawns.append(p + at)
		for p in facts.get("weapon_spots", []): spots.append(p + at)
		for spec: Dictionary in facts.get("pickups", []):
			if not Plan.kept(id, spec.pos): continue
			spec = spec.duplicate()
			spec.pos += at
			pickups.append(spec)
		for spec: Dictionary in facts.get("vehicle_spawns", []):
			if not Plan.kept(id, spec.pos): continue
			spec = spec.duplicate()
			spec.pos += at
			rides.append(spec)
		var walk: Dictionary = facts.get("nav_nodes", {})
		for n in walk:
			if Plan.kept(id, walk[n]): nav["%s:%s" % [id, n]] = walk[n] + at
		for e: Array in facts.get("nav_edges", []):
			var a := "%s:%s" % [id, e[0]]
			var b := "%s:%s" % [id, e[1]]
			if nav.has(a) and nav.has(b): edges.append([a, b])
		for s: Dictionary in facts.get("stairs", []): stairs.append({"entry": s.entry + at, "landing": s.landing + at})
		if ruined and id in Plan.RUINS: _join(id, facts, nav, edges)
		var cars: Dictionary = facts.get("civil_traffic", {})
		for route: PackedVector3Array in cars.get("routes", []):
			var moved := PackedVector3Array()
			for p in route: moved.append(p + at)
			routes.append(moved)
		for c: Array in cars.get("crossings", []): crossings.append([c[0] + at, c[1]])
	trains = preload("res://metro/lines.gd").railway(self, game)
	_blocks()
	stats.ground_ms = Time.get_ticks_msec() - t0
	_palette(keys)
	for i in LAMPS:
		var lamp := OmniLight3D.new()
		lamp.visible = false
		lamp.shadow_enabled = false
		lamp.set_meta("animated", true)
		add_child(lamp)
		lamp_pool.append(lamp)
	var start: Vector3 = Plan.START
	_around(start, true)
	stats.ms = Time.get_ticks_msec() - t0
	if OS.is_debug_build(): print("METRO ", stats, " tiles ", tiles.size(), " routes ", routes.size(), " rides ", rides.size())
	var out := {"player_spawn": start, "bot_spawn": start + Vector3(6, 0, 0), "spawn_points": Plan.STARTS, "open_world_spawn": start,
		"pickups": pickups, "weapon_spots": spots, "portal_spot": Plan.MODULE, "jump_pads": [], "ramps": [], "stairs": stairs,
		"nav_nodes": nav, "nav_edges": edges, "nav_reach": 1.6, "nav_replan": 0.5, "strict_nav_graph": true,
		"county_bounds": Plan.BOUNDS, "void_y": -40.0, "large": true, "road_only": true, "gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"vehicle_spawns": rides, "vehicle_nodes": {}, "vehicle_edges": [], "vehicle_jumps": [], "vehicle_respawn": 30.0,
		"civil_traffic": {"routes": routes, "crossings": crossings, "cars": 80, "round": 230.0, "speed": 10.0, "night": 0.7}}
	if ruined:
		out.erase("civil_traffic")
		out["ruined"] = true
		out["dress_zone"] = preload("res://metro/ruin.gd").ZONES.ruin_downtown.area
	return out

# The dead cross from the ruin's own net on to the streets' and the districts'.
func _join(id: String, facts: Dictionary, nav: Dictionary, edges: Array) -> void:
	var own: Dictionary = facts.nav_nodes
	var reach: Rect2 = preload("res://metro/ruin.gd").ZONES[id].area.grow(14.0)
	for name_: String in nav.keys():
		if name_.begins_with(id) or not reach.has_point(Vector2(nav[name_].x, nav[name_].z)): continue
		var best := ""
		var least := 13.0
		for n: String in own:
			var off: float = own[n].distance_to(nav[name_])
			if off < least:
				least = off
				best = n
		if best != "": edges.append(["%s:%s" % [id, best], name_])

func _tile(id: String, row: Array, at: Vector3, ground: StaticBody3D) -> void:
	var key: Vector2i = row[0]
	var t := {"id": id, "key": key, "file": TILES % [id, "", key.x, key.y, "scn"], "mid": Vector3((key.x + 0.5) * Plan.TILE, 0, (key.y + 0.5) * Plan.TILE),
		"state": 0, "node": null, "far": null, "people": [], "lamps": [], "signs": [], "crowd": null, "waiting": [], "words": null}
	if row[1]:
		var shape := CollisionShape3D.new()
		shape.shape = load(TILES % [id, "solid_", key.x, key.y, "res"])
		shape.position = at
		ground.add_child(shape)
	if row[2]:
		var far := MeshInstance3D.new()
		far.mesh = load(TILES % [id, "far_", key.x, key.y, "res"])
		_rot(far)
		far.position = at
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(far)
		t.far = far
	tiles.append(t)

# The weather goes over a map once, when it is built, for the materials it dims and lights. Most of this
# city is not here yet, so a pinhead of each material is.
func _palette(keys: Dictionary) -> void:
	var speck := BoxMesh.new()
	speck.size = Vector3.ONE * 0.001
	var holder := Node3D.new()
	holder.name = "Palette"
	holder.position.y = -300.0
	add_child(holder)
	for key: String in keys:
		var path := "res://metro/mat/%s.res" % key
		if not ResourceLoader.exists(path): continue
		var material: Material = _off_colour(load(path)) if ruined else load(path)
		mats.append(material)
		if not (material is ShaderMaterial or material.emission_enabled): continue
		var node := MeshInstance3D.new()
		node.mesh = speck
		node.material_override = material
		node.visibility_range_end = 1.0
		holder.add_child(node)

# The city in its other state. Its walls know how to rot (vault/city_wall.gdshader), the ground goes
# brown, whatever glowed mostly does not, and everything painted loses its colour.
func _off_colour(from: Material) -> Material:
	if from == null: return null
	if gone_off.has(from): return gone_off[from]
	var out: Material = from.duplicate()
	if out is ShaderMaterial:
		var code: String = out.shader.code
		if code.contains("uniform float rot"): out.set_shader_parameter("rot", 1.0)
		if code.contains("uniform vec3 steep"): out.set_shader_parameter("steep", Vector3(0.70, 0.62, 0.54))
		if code.contains("uniform float dead"): out.set_shader_parameter("dead", 0.8)
	elif out is StandardMaterial3D:
		var c: Color = out.albedo_color
		out.albedo_color = Color(c.r * 0.70, c.g * 0.54, c.b * 0.48, c.a)      # what was green is brown
		if out.emission_enabled: out.emission_energy_multiplier *= 0.12
	if from.has_meta("street_light"): out.set_meta("street_light", true)
	gone_off[from] = out
	return out

func _rot(node: MeshInstance3D) -> void:
	if not ruined or node.mesh == null: return
	for i in node.mesh.get_surface_count():
		var from: Material = node.get_surface_override_material(i)
		if from == null: from = node.mesh.surface_get_material(i)
		if from: node.set_surface_override_material(i, _off_colour(from))

func _dead(at: Vector3) -> float:      # 0..1, the same for the same lamp every night
	return float(absi(hash(Vector3i(at.round()))) % 1000) / 1000.0

func _off(t: Dictionary, eye: Vector3) -> float:
	return Vector2(maxf(absf(t.mid.x - eye.x) - Plan.TILE * 0.5, 0.0), maxf(absf(t.mid.z - eye.z) - Plan.TILE * 0.5, 0.0)).length()

# ---------------------------------------------------------------- coming and going

func eye() -> Vector3:
	if eye_override != null: return eye_override
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera else Plan.START

func _process(_delta: float) -> void:
	tick += 1
	_around(eye(), false)

func _around(at: Vector3, all_now: bool) -> void:
	var asked := 0
	var landed := 0
	var next: Dictionary = {}
	var best := INF
	# The whole city is gone through every sixth time; in between, only what is out or on its way.
	var all := all_now or tick % 6 == 0
	if all: live = []
	for t: Dictionary in (tiles if all else live):
		if all and t.state != 0: live.append(t)
		if t.state == 2 and not all_now and (tick + t.key.x) % 5 != 0: continue
		var off := _off(t, at)
		match t.state:
			0:
				if off < NEAR:
					if all_now:
						t.state = 1
						_land(t, load(t.file))
					elif off < best:
						best = off
						next = t
			1:
				if landed == 0:
					var how := ResourceLoader.load_threaded_get_status(t.file)
					if how == ResourceLoader.THREAD_LOAD_LOADED:
						landed += 1
						_land(t, ResourceLoader.load_threaded_get(t.file))
					elif how != ResourceLoader.THREAD_LOAD_IN_PROGRESS: t.state = 3
				asked += 1
			2:
				if off > GONE: _leave(t)
				else: _life(t, off)
	# The nearest missing tile first, and a few at a time.
	if not next.is_empty() and asked < 4:
		next.state = 1
		live.append(next)
		ResourceLoader.load_threaded_request(next.file)
	if tick % 12 == 0 or all_now: _lamps(at)
	if tick % 10 == 0 or all_now: _afar(at)
	if tick == 30: _distant()

func _blocks() -> void:
	var by := {}
	for t: Dictionary in tiles:
		if not t.far: continue
		var home := Vector2i(floori(t.key.x / float(Plan.BLOCK)), floori(t.key.y / float(Plan.BLOCK)))
		if not by.has(home): by[home] = []
		by[home].append(t)
	for home: Vector2i in by:
		var path := "res://metro/tiles/blocks/%d_%d.res" % [home.x, home.y]
		if not ResourceLoader.exists(path): continue
		var node := MeshInstance3D.new()
		node.mesh = load(path)
		_rot(node)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		var side := Plan.TILE * Plan.BLOCK
		blocks.append([Vector3((home.x + 0.5) * side, 0, (home.y + 0.5) * side), node, by[home], false])

# A block all of whose tiles are only being looked at from afar is one mesh.
func _afar(at: Vector3) -> void:
	var half := Plan.TILE * Plan.BLOCK * 0.5
	for b: Array in blocks:
		var off := maxf(maxf(absf(at.x - b[0].x), absf(at.z - b[0].z)) - half, 0.0)
		if b[3] and off > GONE + 24.0: continue      # nothing of it can have come in
		var whole: bool = off > (GONE + 8.0 if b[3] else GONE + 24.0) and not b[2].any(func(t): return t.state != 0)
		if whole == b[3]: continue
		b[3] = whole
		b[1].visible = whole
		for t: Dictionary in b[2]: t.far.visible = not whole and t.state != 2

# Trains, parked rides and passing cars are whole models: past this nobody can tell them from the street.
func _distant() -> void:
	for train in trains:
		for part: GeometryInstance3D in train.body.find_children("*", "GeometryInstance3D", true, false):
			var big: bool = part is MeshInstance3D and part.mesh and part.mesh.get_aabb().size.length() > 8.0
			part.visibility_range_end = 620.0 if big else 110.0
	for name_: String in ["Vehicles", "CivilTraffic"]:
		var all := get_parent().get_node_or_null(name_)
		if all == null: continue
		for part: GeometryInstance3D in all.find_children("*", "GeometryInstance3D", true, false):
			if part.visibility_range_end <= 0.0: part.visibility_range_end = 260.0 if part is MeshInstance3D and part.mesh and part.mesh.get_aabb().size.length() > 2.5 else 120.0

# Drawn as a ruin from the start: not to be dirtied again.
static func _own_colours(id: String) -> bool: return id in Plan.RUINS or id in Plan.HORROR.values()

func _land(t: Dictionary, scene: PackedScene) -> void:
	var node: Node3D = scene.instantiate()
	if ruined and not _own_colours(t.id):
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if part.material_override: part.material_override = _off_colour(part.material_override)
			else: _rot(part)
	elif ruined:      # the ruin is drawn in its own colours already, all but the cars it borrows
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if part.mesh == null: continue
			for i in part.mesh.get_surface_count():
				var skin = part.mesh.surface_get_material(i)
				if skin is StandardMaterial3D and skin.albedo_texture: part.set_surface_override_material(i, _off_colour(skin))
	add_child(node)
	t.node = node
	t.state = 2
	t.people = [] if ruined else node.get_meta("people", [])
	t.lamps = node.get_meta("lamps", [])
	t.signs = node.get_meta("signs", [])
	t.waiting = t.people.duplicate()
	if t.far: t.far.visible = false

func _leave(t: Dictionary) -> void:
	if t.crowd:
		folk -= t.crowd.people.size()
		t.crowd.queue_free()
	t.node.queue_free()
	t.merge({"node": null, "crowd": null, "words": null, "people": [], "lamps": [], "signs": [], "waiting": [], "state": 0}, true)
	if t.far: t.far.visible = true

func _life(t: Dictionary, off: float) -> void:
	if off < WORDS and t.words == null and not t.signs.is_empty(): _write(t)
	if off > (FOLK * 1.5 if folk < MOST_FOLK * 0.66 else FOLK * 0.8) and t.crowd:
		folk -= t.crowd.people.size()
		t.crowd.queue_free()
		t.crowd = null
		t.waiting = t.people.duplicate()
	elif off < FOLK and not t.waiting.is_empty() and folk < MOST_FOLK and game and game.game_state != "title":
		if not t.crowd:
			t.crowd = Crowd.new()
			t.crowd.name = "People_%s_%d_%d" % [t.id, t.key.x, t.key.y]
			add_child(t.crowd)
		# Whoever is nearest, and nobody far off once the streets are busy.
		var here := eye()
		var best := 0
		var least := INF
		for i in t.waiting.size():
			var away: float = here.distance_squared_to(t.waiting[i].at)
			if away < least:
				least = away
				best = i
		if least > (pow(FOLK * 0.78, 2.0) if folk < MOST_FOLK * 0.66 else 34.0 * 34.0): return
		var who: Dictionary = t.waiting[best]
		t.waiting.remove_at(best)
		folk += 1
		var extra: Dictionary = who.extra.duplicate()
		var shift: Vector3 = who.at - extra.a if who.role != "walk" else Plan.offset(t.id)
		for end in ["a", "b"]: extra[end] += shift
		if who.has("sit"):
			var s: Array = who.sit
			t.crowd.sit(s[0], s[1] + Plan.offset(t.id), s[2], s[3], s[4], s[5])
		else: t.crowd.add(who.role, who.look, who.at, who.yaw, extra)

func _write(t: Dictionary) -> void:
	t.words = Node3D.new()
	t.node.add_child(t.words)
	for s: Dictionary in t.signs:
		var label := Label3D.new()
		label.text = s.text
		label.pixel_size = s.px
		label.font_size = s.font
		label.modulate = s.colour
		if ruined and not _own_colours(t.id) and _dead(s.at.origin) < 0.82: label.modulate = Color(0.09, 0.085, 0.08, s.colour.a)
		label.outline_size = s.outline
		label.outline_modulate = s.rim
		label.double_sided = s.get("both", false)
		label.shaded = s.get("shaded", false)
		label.width = s.get("width", 500.0)
		label.horizontal_alignment = s.get("align", HORIZONTAL_ALIGNMENT_CENTER)
		label.visibility_range_end = clampf(45.0 + 95.0 * s.px * s.font, 50.0, 220.0)
		label.transform = s.at
		t.words.add_child(label)

func _lamps(at: Vector3) -> void:
	if weather == null: weather = get_parent().get_node_or_null("DistrictWeather")
	var beat := fmod(Time.get_ticks_msec() * 0.001, 100.0)
	var dark: float = weather.look.get("dark", 1.0) if weather and weather.look else 1.0
	var close: Array = []
	for t: Dictionary in tiles:
		if t.state != 2 or t.lamps.is_empty() or _off(t, at) > LAMP_REACH: continue
		for spec: Array in t.lamps:
			var d: float = spec[0].distance_squared_to(at)
			if ruined and not _own_colours(t.id) and _dead(spec[0]) < 0.86: continue
			if d < LAMP_REACH * LAMP_REACH: close.append([d, spec])
	close.sort_custom(func(a, b): return a[0] < b[0])
	for i in LAMPS:
		var lamp: OmniLight3D = lamp_pool[i]
		lamp.visible = i < close.size()
		if not lamp.visible: continue
		var spec: Array = close[i][1]
		lamp.position = spec[0]
		lamp.light_color = spec[1]
		lamp.omni_range = minf(spec[3], 22.0)
		lamp.light_energy = (minf(spec[2], 5.0) * lerpf(0.25, 1.2, dark) if spec[2] < 7.5 else 3.4) * clampf(1.6 - sqrt(close[i][0]) / LAMP_REACH * 1.6, 0.0, 1.0)
		if ruined and _dead(spec[0] * 1.7) < 0.25 and sin(beat * 7.0 + spec[0].x) > 0.3: lamp.light_energy *= 0.15
