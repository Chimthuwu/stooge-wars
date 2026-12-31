extends Node3D
# The outbreak laid over an ordinary arena, for the Zombie Apocalypse only. The map's own geometry is
# untouched: everything here is added under this node (freed with the mode) or is a change to the
# environment, the lights and the building materials that `cleanup()` takes back.
#
# What it does, driven by one profile per map (zombie/profiles.gd):
#   grade       darker, colder, foggier, less saturated air. Applied every frame on top of whatever
#               the map (or its weather and day cycle) has just set, so it never compounds and never
#               fights the weather; on a weather map it also asks for the profile's hour and sky
#   failures    a share of the map's own lamps dead, a share flickering, the rest dimmed
#   materials   facades greyed and soiled, most lit windows dark, a third of the signs dead
#   wrecks      cars (Kenney Car Kit, CC0) crashed, flipped and burnt out, with debris round them
#   street      barricades of sawhorses, cones and sandbags, emergency beacons, fires in drums and
#               in rubble, smoke columns over the roofs, mist lying in the streets, blood and drag
#               marks, scattered belongings, boarded windows and painted warnings on the walls
#   interiors   (covered places) flickering tubes, overturned furniture, blood
# Nothing solid is put within reach of the walking graph's edges, the spawns or the pickups, so a
# route, a stair or a door is never blocked; the solid pieces (wrecks, barricades) are cover beside it.

const Builder := preload("res://arena_builder.gd")
const PROPS := "res://zombie/props/"
const FURNITURE := "res://art/lowline/furniture/"
const CARS := ["sedan", "suv", "taxi", "van", "hatchback-sports", "delivery", "police", "ambulance", "truck"]
const DEBRIS := ["debris-bumper", "debris-door", "debris-tire", "debris-plate-a", "debris-plate-b", "debris-door-window", "debris-spoiler-a"]
const BELONGINGS := ["cardboardBoxOpen", "cardboardBoxClosed", "chair", "trashcan", "stoolBar", "tableRound", "pillow", "books", "radio", "televisionVintage"]

static var _blood_tex: ImageTexture
static var _mist_tex: ImageTexture

var game
var profile: Dictionary
var sound
var rng := RandomNumberGenerator.new()
var _env_base := {}
var _env_wrote := {}
var _lights := []            # [light, mode, base, wrote, phase]
var _flicker := []           # our own lamps: [light, base, speed, phase, style]
var _mat_undo := []          # [node, kind, index, original]
var _air_undo := []
var _points := []            # {at, normal, covered}
var _edges := {}             # bucket -> [[a, b]]
var _keep := []              # spawns, pickups and pads: nothing solid near them
var _t := 0.0
var built := {}

# What was actually put down, for the checks and the captures.
var stats := {"wrecks": 0, "barricades": 0, "fires": 0, "litter": 0, "blood": 0, "walls": 0, "lights_dead": 0, "lights_flicker": 0, "signs_dark": 0, "points": 0}
var _done := false
var occult                   # the older horror under this one (zombie/occult.gd)
var powered := false         # somebody got the generator going
var dark := false            # a blackout wave
var omen := 0.0              # a horde wave turns the air red
var _omen := 0.0
var _lit := {}               # label -> how lit it was last drawn
var _burners := []           # [particles, metres they are drawn to]
var _burner := 0
var _lights_cursor := 0      # round-robin cursors: a few of each list per frame
var _labels_cursor := 0
var _flicker_cursor := 0
var _out := 0.0              # a power cut, seconds left
var _dim := 1.0
var _labels := []        # [Label3D, modulate, outline modulate, mode, phase]

func build(owner_game, map_profile: Dictionary, sounds = null) -> void:
	game = owner_game
	profile = map_profile
	sound = sounds
	name = "Dressing"
	process_priority = 1000          # after the weather has written the air for this frame
	rng.seed = int(profile.get("seed", game.arena_choice * 7919 + 13))
	_air()
	_gather()
	if not game.arena_info.get("ruined", false):      # the big city sees to its own, tile by tile
		_materials()
		_failures()
	_street()
	stats.points = _points.size()
	_interiors()
	# The circles keep a few lamps of their own, whatever the streets have used up.
	profile.light_budget = int(built.get("lights", 0)) + 11
	occult = preload("res://zombie/occult.gd").new()
	add_child(occult)
	occult.build(self)
	_plumes()
	_mist()
	_process(0.0)

# The lamps fail for a moment.
func black_out(seconds: float) -> void:
	_out = maxf(_out, seconds)

# The generator: what was dead comes on, and nothing takes it away again.
func power_back() -> void:
	powered = true
	dark = false
	_out = 0.0
	for row in _lights:
		if row[1] == 0: row[1] = 2
	for row in _labels:
		if row[3] == 0: row[3] = 2
	if sound: sound.once("power_up")

func cleanup() -> void:
	# Stop first: one more frame of grading after the undo would put the outbreak's air back.
	set_process(false)
	_done = true
	var env: Environment = game.world_environment.environment if game and is_instance_valid(game.world_environment) else null
	if env:
		for key in _env_base:
			if key.begins_with("env:"):
				env.set(key.substr(4), _env_base[key])
		var key_light = game.arena_key_light
		if is_instance_valid(key_light):
			if _env_base.has("key:light_energy"): key_light.light_energy = _env_base["key:light_energy"]
			if _env_base.has("key:light_color"): key_light.light_color = _env_base["key:light_color"]
	_env_base.clear()
	for row in _lights:
		if is_instance_valid(row[0]) and absf(row[0].light_energy - row[3]) < 0.001:
			row[0].light_energy = row[2]
	_lights.clear()
	for row in _labels:
		if is_instance_valid(row[0]):
			row[0].modulate = row[1]
			row[0].outline_modulate = row[2]
	_labels.clear()
	for row in _mat_undo:
		var node = row[0]
		if not is_instance_valid(node): continue
		if row[1] == "override": node.material_override = row[3]
		else: node.set_surface_override_material(row[2], row[3])
	_mat_undo.clear()
	if game and not _air_undo.is_empty():
		game.mp.env_time = _air_undo[0]
		game.mp.env_weather = _air_undo[1]
	_air_undo.clear()

# ---------------------------------------------------------------- air

func _air() -> void:
	var wanted: Array = profile.get("air", [])
	if wanted.size() == 2 and preload("res://weather/forecast.gd").has(game.arena_choice):
		_air_undo = [game.mp.env_time, game.mp.env_weather]
		# Only in place of DYNAMIC: a room that chose an hour or a sky keeps it.
		if game.mp.env_time == 0: game.mp.env_time = wanted[0]
		if game.mp.env_weather == 0: game.mp.env_weather = wanted[1]

static func _same(a, b) -> bool:
	if a is Color and b is Color: return (a as Color).is_equal_approx(b) or absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.003
	if (a is float or a is int) and (b is float or b is int): return absf(float(a) - float(b)) < 0.0005 * maxf(1.0, absf(float(a)))
	return a == b

func _grade_value(store: String, current, made):
	# What the map set this frame is the base; what we wrote last frame is not.
	# The environment keeps 32-bit floats: what comes back is never exactly what went in.
	if not _env_wrote.has(store) or not _same(_env_wrote[store], current):
		_env_base[store] = current
	_env_wrote[store] = made.call(_env_base[store])
	return _env_wrote[store]

func _process(delta: float) -> void:
	if _done: return
	_t += delta
	_out -= delta
	var lit_to := 0.0 if _out > 0.0 else 0.1 if dark else 1.0
	_dim = move_toward(_dim, lit_to, delta * (5.0 if lit_to < _dim else 1.4))
	_omen = move_toward(_omen, omen, delta * 0.12)
	if game == null or not is_instance_valid(game.world_environment): return
	var g: Dictionary = profile.get("grade", {})
	var env: Environment = game.world_environment.environment
	var tint: Color = g.get("ambient", Color(0.30, 0.36, 0.40))
	env.ambient_light_color = _grade_value("env:ambient_light_color", env.ambient_light_color, func(c): return (c as Color).lerp(tint, 0.65))
	env.ambient_light_energy = _grade_value("env:ambient_light_energy", env.ambient_light_energy, func(v): return float(v) * float(g.get("ambient_mul", 0.55)) * lerpf(0.6, 1.0, _dim) * (1.0 + _omen * 0.5))
	env.fog_enabled = true
	var fog: Color = g.get("fog", Color(0.10, 0.12, 0.12))
	env.fog_light_color = _grade_value("env:fog_light_color", env.fog_light_color, func(c): return (c as Color).lerp(fog, 0.8).lerp(Color(0.24, 0.035, 0.02), _omen * 0.7))
	env.fog_density = _grade_value("env:fog_density", env.fog_density, func(v): return float(v) * 0.6 + float(g.get("fog_add", 0.007)))
	env.tonemap_exposure = _grade_value("env:tonemap_exposure", env.tonemap_exposure, func(v): return float(v) * float(g.get("exposure", 0.9)))
	env.adjustment_enabled = true
	env.adjustment_saturation = _grade_value("env:adjustment_saturation", env.adjustment_saturation, func(_v): return float(g.get("saturation", 0.62)))
	env.adjustment_contrast = _grade_value("env:adjustment_contrast", env.adjustment_contrast, func(_v): return float(g.get("contrast", 1.12)))
	env.glow_intensity = _grade_value("env:glow_intensity", env.glow_intensity, func(v): return maxf(float(v), float(g.get("glow", 0.45))))
	var key = game.arena_key_light
	if is_instance_valid(key):
		var cold: Color = g.get("key_color", Color(0.55, 0.62, 0.72))
		key.light_energy = _grade_value("key:light_energy", key.light_energy, func(v): return float(v) * float(g.get("key_mul", 0.42)))
		key.light_color = _grade_value("key:light_color", key.light_color, func(c): return (c as Color).lerp(cold, 0.7).lerp(Color(1.0, 0.22, 0.12), _omen * 0.75))
	var eye: Vector3 = game.camera.global_position if is_instance_valid(game.camera) else Vector3.ZERO
	# Fire and smoke further off than anyone looks are not worked out.
	for k in mini(4, _burners.size()):
		_burner = (_burner + 1) % _burners.size()
		var p: CPUParticles3D = _burners[_burner][0]
		p.visible = p.global_position.distance_to(eye) < _burners[_burner][1]
		p.set_process_internal(p.visible)
	# The map's own lamps, round-robined like the burners above: with a hundred
	# lights on a big map, touching every one every frame was half the cost of
	# the dressing node. Each list walks a few steps per frame instead.
	for i in mini(8, _lights.size()):
		_lights_cursor = (_lights_cursor + 1) % _lights.size()
		var row = _lights[_lights_cursor]
		if not is_instance_valid(row[0]): continue
		var lamp: Light3D = row[0]
		if absf(lamp.light_energy - row[3]) > 0.001:
			row[2] = lamp.light_energy
		var e: float = row[2]
		match row[1]:
			0: e = 0.0
			1: e *= _flick(row[4], 9.0)
			2: e *= 0.8
		e *= _dim
		if absf(e - lamp.light_energy) > 0.003:
			lamp.light_energy = e
			row[3] = e
	for i in mini(8, _labels.size()):
		_labels_cursor = (_labels_cursor + 1) % _labels.size()
		var row = _labels[_labels_cursor]
		if not is_instance_valid(row[0]): continue
		var label: Label3D = row[0]
		var lit := 0.0 if row[3] == 0 else (_flick(row[4], 11.0) * 0.7 if row[3] == 1 else 0.45)
		lit *= _dim
		# Writing to a label rebuilds its mesh: only when it has really changed.
		# Quantised to a tenth so the stutter steps of _flick dedupe for good -
		# the eye reads the same flicker, the mesh is rebuilt a fraction as often.
		lit = roundf(lit * 10.0) / 10.0
		if _lit.has(label) and absf(float(_lit[label]) - lit) < 0.05: continue
		if _lit.has(label) and row[3] == 1 and label.global_position.distance_squared_to(eye) > 4900.0: continue
		_lit[label] = lit
		var base: Color = row[1]
		label.modulate = Color(base.r * lit + 0.05 * (1.0 - lit), base.g * lit + 0.05 * (1.0 - lit), base.b * lit + 0.05 * (1.0 - lit), base.a)
		label.outline_modulate = Color(row[2], (row[2] as Color).a * maxf(lit, 0.2))
	for i in mini(6, _flicker.size()):
		_flicker_cursor = (_flicker_cursor + 1) % _flicker.size()
		var row = _flicker[_flicker_cursor]
		if not is_instance_valid(row[0]): continue
		var lamp: Light3D = row[0]
		match row[4]:
			"tube": lamp.light_energy = row[1] * _flick(row[3], row[2]) * _dim
			"fire": lamp.light_energy = row[1] * (0.75 + 0.25 * sin(_t * row[2] + row[3]) * sin(_t * row[2] * 1.7 + row[3] * 2.0))
			"beacon": lamp.light_energy = row[1] * maxf(0.0, sin(_t * row[2] + row[3])) ** 3
			"police": lamp.light_energy = row[1] * (1.0 if fmod(_t * 3.0 + row[3], 1.0) < 0.18 else 0.0)

# Mostly on, with stutters and the occasional dead second: a failing tube.
func _flick(phase: float, speed: float) -> float:
	var slow := sin(_t * 0.7 + phase * 3.1)
	if slow > 0.82: return 0.05
	var fast := sin(_t * speed + phase) * sin(_t * speed * 2.3 + phase * 1.7)
	return 0.25 if fast > 0.6 else 1.0

# ---------------------------------------------------------------- where things can go

func _gather() -> void:
	var info: Dictionary = game.arena_info
	var nodes: Dictionary = info.get("nav_nodes", {})
	var edges: Array = info.get("nav_edges", [])
	var candidates := []
	var zone: Rect2 = info.get("dress_zone", Rect2())
	var inside := func(p: Vector3) -> bool: return not zone.has_area() or (zone.has_point(Vector2(p.x, p.z)) and p.y > -1.0)
	for id in nodes:
		if inside.call(nodes[id]): candidates.append(nodes[id])
	for e in edges:
		if not (nodes.has(e[0]) and nodes.has(e[1])): continue
		var a: Vector3 = nodes[e[0]]
		var b: Vector3 = nodes[e[1]]
		if not inside.call(a): continue
		_add_edge(a, b)
		var n := int(a.distance_to(b) / 7.0)
		for k in range(1, n + 1):
			candidates.append(a.lerp(b, float(k) / (n + 1)))
	for key in ["spawn_points", "weapon_spots"]:
		for p in info.get(key, []):
			if p is Vector3: _keep.append(p)
	for p in info.get("pads", []):
		if p is Dictionary and p.has("position"): _keep.append(p.position)
		elif p is Vector3: _keep.append(p)
	for pick in game.pickup_nodes:
		if is_instance_valid(pick): _keep.append(pick.global_position)
	var space := get_world_3d().direct_space_state
	var seen := {}
	for c: Vector3 in candidates:
		# Spread out sideways from the line, both ways, where the props go.
		for side in [Vector3.ZERO, Vector3(4.5, 0, 0), Vector3(-4.5, 0, 0), Vector3(0, 0, 4.5), Vector3(0, 0, -4.5)]:
			var at: Vector3 = c + side
			var cell := Vector3i(floori(at.x / 3.0), floori(at.y / 2.0), floori(at.z / 3.0))
			if seen.has(cell): continue
			seen[cell] = true
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.6, at + Vector3.DOWN * 2.5, 1))
			if down.is_empty() or down.normal.y < 0.94: continue
			var floor_at: Vector3 = down.position
			var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(floor_at + Vector3.UP * 0.3, floor_at + Vector3.UP * 14.0, 1))
			_points.append({"at": floor_at, "normal": down.normal, "covered": not up.is_empty() and up.position.y - floor_at.y < 7.0, "edge": _edge_gap(floor_at)})
	_points.shuffle()

func _bucket(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))

func _add_edge(a: Vector3, b: Vector3) -> void:
	var lo := Vector2i(mini(_bucket(a).x, _bucket(b).x) - 1, mini(_bucket(a).y, _bucket(b).y) - 1)
	var hi := Vector2i(maxi(_bucket(a).x, _bucket(b).x) + 1, maxi(_bucket(a).y, _bucket(b).y) + 1)
	if (hi - lo).length() > 60: return
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var k := Vector2i(x, z)
			if not _edges.has(k): _edges[k] = []
			_edges[k].append([a, b])

func _edge_gap(p: Vector3) -> float:
	var best := INF
	for seg in _edges.get(_bucket(p), []):
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		if absf(p.y - (a.y + b.y) * 0.5) > 3.5 and absf(p.y - a.y) > 3.5 and absf(p.y - b.y) > 3.5: continue
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(p.x - a.x, p.z - a.z)
		var u := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, (ap - ab * u).length())
	return best

func _clear_of_keep(p: Vector3, gap: float) -> bool:
	for k: Vector3 in _keep:
		if k.distance_to(p) < gap: return false
	return true

# Room for something of `half` half-width: flat ground at its corners, nothing solid inside it.
func _room(at: Vector3, half: Vector3, yaw: float) -> bool:
	var space := get_world_3d().direct_space_state
	var basis := Basis(Vector3.UP, yaw)
	for c in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		var corner: Vector3 = at + basis * Vector3(c.x * half.x, 0, c.z * half.z)
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(corner + Vector3.UP * 1.0, corner + Vector3.DOWN * 0.6, 1))
		if down.is_empty() or absf(down.position.y - at.y) > 0.25: return false
	var box := BoxShape3D.new()
	box.size = Vector3(half.x * 2.0, half.y * 2.0, half.z * 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(basis, at + Vector3.UP * (half.y + 0.15))
	q.collision_mask = 1
	return space.intersect_shape(q, 1).is_empty()

# Spots for something solid of `half` half-size: keeps looking until `count` are found, turning each
# one along the nearest walking line first (a car pulled over, a barricade beside the way), then across.
func _fit(count: int, half: Vector3, apart: float, need: Callable) -> Array:
	var out := []
	for p in _points:
		if out.size() >= count: break
		if p.get("used", false) or not need.call(p): continue
		var close := false
		for o in out:
			if o[0].distance_to(p.at) < apart: close = true
		if close: continue
		var along := _edge_yaw(p.at)
		for yaw in [along, along + PI * 0.5, along + 0.4, along - 0.4]:
			if _room(p.at, half, yaw):
				p.used = true
				out.append([p.at, yaw])
				break
	return out

func _edge_yaw(p: Vector3) -> float:
	var best := INF
	var yaw := 0.0
	for seg in _edges.get(_bucket(p), []):
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		if ab.length_squared() < 0.01: continue
		var ap := Vector2(p.x - a.x, p.z - a.z)
		var u := clampf(ap.dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := (ap - ab * u).length()
		if d < best:
			best = d
			yaw = atan2(ab.x, ab.y)
	return yaw

func _take(count: int, need: Callable) -> Array:
	var out := []
	for p in _points:
		if out.size() >= count: break
		if p.get("used", false): continue
		if not need.call(p): continue
		var close := false
		for o in out:
			if o.at.distance_to(p.at) < 9.0: close = true
		if close: continue
		p.used = true
		out.append(p)
	return out

# ---------------------------------------------------------------- materials and lamps

func _materials() -> void:
	if not is_instance_valid(game.arena_root): return
	var made := {}
	var dark_windows: float = profile.get("windows_dark", 0.75)
	for node in game.arena_root.find_children("*", "GeometryInstance3D", true, false):
		if not (node is MeshInstance3D or node is MultiMeshInstance3D): continue
		var gi: GeometryInstance3D = node
		if gi.material_override:
			var m := _aged(gi.material_override, made, dark_windows)
			if m != gi.material_override:
				_mat_undo.append([gi, "override", 0, gi.material_override])
				gi.material_override = m
		elif node is MeshInstance3D and (node as MeshInstance3D).mesh:
			var mi: MeshInstance3D = node
			for i in mi.mesh.get_surface_count():
				var orig: Material = mi.get_surface_override_material(i)
				var src: Material = orig if orig else mi.mesh.surface_get_material(i)
				if src == null: continue
				var m := _aged(src, made, dark_windows)
				if m != src:
					_mat_undo.append([mi, "surface", i, orig])
					mi.set_surface_override_material(i, m)

func _aged(src: Material, made: Dictionary, dark_windows: float) -> Material:
	if made.has(src): return made[src]
	var out: Material = src
	var h := float(absi(src.get_instance_id() * 2654435761) % 1000) / 1000.0
	if src is ShaderMaterial:
		var m := (src as ShaderMaterial).duplicate() as ShaderMaterial
		var changed := false
		for key in ["tint", "pool"]:
			var v = m.get_shader_parameter(key)
			if v is Vector3:
				var lum: float = (v.x + v.y + v.z) / 3.0
				m.set_shader_parameter(key, (v as Vector3).lerp(Vector3(lum, lum * 0.97, lum * 0.95), 0.55) * 0.86)
				changed = true
			elif v is Color:
				m.set_shader_parameter(key, (v as Color).lerp(Color(v.get_luminance(), v.get_luminance(), v.get_luminance()), 0.55).darkened(0.14))
				changed = true
		for key in ["win_a", "win_b"]:
			var v = m.get_shader_parameter(key)
			if v != null and h < dark_windows:
				m.set_shader_parameter(key, Vector3(0.012, 0.012, 0.014) if v is Vector3 else Color(0.012, 0.012, 0.014))
				changed = true
		var accent = m.get_shader_parameter("accent")
		if accent is Color:
			m.set_shader_parameter("accent", Color(0.04, 0.04, 0.05) if h < 0.4 else (accent as Color).darkened(0.35))
			changed = true
		if changed: out = m
	elif src is StandardMaterial3D:
		var s := src as StandardMaterial3D
		if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and s.albedo_color.a < 0.5:
			made[src] = src
			return src
		var m := s.duplicate() as StandardMaterial3D
		var c := m.albedo_color
		var lum := c.get_luminance()
		m.albedo_color = Color(lerpf(c.r, lum, 0.5), lerpf(c.g, lum, 0.5), lerpf(c.b, lum, 0.5), c.a).darkened(0.12)
		m.roughness = maxf(m.roughness, 0.7)
		if m.emission_enabled and m.emission_energy_multiplier > 0.0:
			m.emission_energy_multiplier *= 0.0 if h < 0.4 else 0.55
		out = m
	made[src] = out
	return out

func _failures() -> void:
	if not is_instance_valid(game.arena_root): return
	# Signs: most of the lettering has lost its power, some of it stutters, the rest is dim.
	var n := 0
	for label: Label3D in game.arena_root.find_children("*", "Label3D", true, false):
		if label.text == "STILL HERE": continue      # the last lit sign in the county (vault/hog_places.gd)
		n += 1
		var roll := fposmod(sin(n * 78.233 + game.arena_choice) * 43758.5453, 1.0)
		var mode := 0 if roll < 0.5 else (1 if roll < 0.7 else 2)
		_labels.append([label, label.modulate, label.outline_modulate, mode, roll * TAU])
		if mode == 0: stats.signs_dark += 1
	var dead: float = profile.get("dead_lights", 0.35)
	var flicker: float = profile.get("flicker_lights", 0.25)
	var i := 0
	for lamp: Light3D in game.arena_root.find_children("*", "Light3D", true, false):
		if lamp is DirectionalLight3D: continue
		i += 1
		var roll := fposmod(sin(i * 12.9898 + game.arena_choice) * 43758.5453, 1.0)
		var mode := 0 if roll < dead else (1 if roll < dead + flicker else 2)
		_lights.append([lamp, mode, lamp.light_energy, -1.0, roll * TAU])
		if mode == 0: stats.lights_dead += 1
		elif mode == 1: stats.lights_flicker += 1
		if mode == 0 and i % 4 == 0:
			_sparks(lamp.global_position)
		if mode == 1 and sound and i % 5 == 0:
			sound.place_loop(lamp.global_position, "buzz")

# ---------------------------------------------------------------- shared pieces

func _lamp(at: Vector3, color: Color, energy: float, reach: float, style: String, speed := 9.0) -> OmniLight3D:
	if built.get("lights", 0) >= int(profile.get("light_budget", 34)): return null
	built.lights = built.get("lights", 0) + 1
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_length = 20.0
	add_child(lamp)
	_flicker.append([lamp, energy, speed, rng.randf() * TAU, style])
	return lamp

func _glow_mat(color: Color, energy := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func _model(path: String) -> Node3D:
	var res = load(path)
	if res is PackedScene:
		return (res as PackedScene).instantiate()
	if res is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = res
		return mi
	return null

func _shade(node: Node, mat: Material) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 140.0

func _car_mat(burnt: bool) -> StandardMaterial3D:
	var key := "burnt" if burnt else "dirty"
	if built.has(key): return built[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(PROPS + "Textures/colormap.png")
	m.albedo_color = Color(0.16, 0.14, 0.13) if burnt else Color(0.62, 0.6, 0.58)
	m.roughness = 0.9 if burnt else 0.6
	m.metallic_specular = 0.3
	built[key] = m
	return m

func _solid(parent: Node3D, center: Vector3, size: Vector3, basis: Basis) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	parent.add_child(body)
	body.global_transform = Transform3D(basis, center)

func _fire(at: Vector3, scale := 1.0) -> void:
	var fire := CPUParticles3D.new()
	fire.amount = int(26 * scale)
	fire.lifetime = 1.2
	fire.position = at
	fire.gravity = Vector3(0.2, 2.6, 0)
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.35 * scale
	fire.scale_amount_min = 0.6
	fire.scale_amount_max = 1.3
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.7) * scale
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _mist_texture()
	quad.material = mat
	fire.mesh = quad
	fire.color_ramp = Gradient.new()
	fire.color_ramp.set_color(0, Color(1.0, 0.85, 0.35))
	fire.color_ramp.set_color(1, Color(0.2, 0.05, 0.02, 0.0))
	fire.color_ramp.add_point(0.35, Color(1.0, 0.38, 0.08, 0.9))
	add_child(fire)
	_burners.append([fire, 60.0])
	_lamp(at + Vector3.UP * 0.6, Color(1.0, 0.5, 0.18), 2.2 * scale, 7.5 * scale, "fire", 13.0)
	if sound and rng.randf() < 0.5: sound.place_loop(at, "fire", 16.0)

func _smoke(at: Vector3, amount := 18, tall := 1.0) -> void:
	var smoke := CPUParticles3D.new()
	smoke.amount = amount
	smoke.lifetime = 6.0 * tall
	smoke.position = at
	smoke.gravity = Vector3(0.35, 0.9 * tall, 0.1)
	smoke.direction = Vector3.UP
	smoke.spread = 14.0
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 1.4 * tall
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.2
	var quad := QuadMesh.new()
	quad.size = Vector2(1.6, 1.6) * tall
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _mist_texture()
	mat.albedo_color = Color(0.05, 0.05, 0.055, 0.55)
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	smoke.mesh = quad
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(0.5, 1.0))
	curve.add_point(Vector2(1.0, 1.6))
	smoke.scale_amount_curve = curve
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.set_color(0, Color(1, 1, 1, 0.0))
	smoke.color_ramp.add_point(0.15, Color(1, 1, 1, 0.8))
	smoke.color_ramp.set_color(smoke.color_ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)
	_burners.append([smoke, 170.0 if tall > 1.5 else 75.0])

func _sparks(at: Vector3) -> void:
	if built.get("sparks", 0) >= 10: return
	built.sparks = built.get("sparks", 0) + 1
	var sparks := CPUParticles3D.new()
	sparks.amount = 14
	sparks.lifetime = 0.5
	sparks.explosiveness = 0.85
	sparks.position = at
	sparks.direction = Vector3.DOWN
	sparks.spread = 50.0
	sparks.initial_velocity_min = 1.5
	sparks.initial_velocity_max = 4.0
	sparks.gravity = Vector3(0, -9.0, 0)
	var box := BoxMesh.new()
	box.size = Vector3(0.03, 0.03, 0.03)
	box.material = _glow_mat(Color(1.0, 0.8, 0.4), 4.0)
	sparks.mesh = box
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	var t := sparks.create_tween().set_loops()
	t.tween_callback(func(): sparks.restart())
	t.tween_interval(1.5 + rng.randf() * 3.0)

static func _blood_texture() -> ImageTexture:
	if _blood_tex: return _blood_tex
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 66
	noise.frequency = 0.06
	for y in 128:
		for x in 128:
			var d := Vector2(x - 64, y - 64).length() / 64.0
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - d) * 1.6 + n * 0.9 - 0.75, 0.0, 1.0)
			a = smoothstep(0.15, 0.4, a)
			img.set_pixel(x, y, Color(0.22 + n * 0.12, 0.01, 0.015, a * 0.92))
	_blood_tex = ImageTexture.create_from_image(img)
	return _blood_tex

static func _mist_texture() -> ImageTexture:
	if _mist_tex: return _mist_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 32, y - 32).length() / 32.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 2))
	_mist_tex = ImageTexture.create_from_image(img)
	return _mist_tex

# Many flat stains in one draw: a multimesh of quads laid on the floor along its normal.
func _stains(rows: Array) -> void:
	if rows.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _blood_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.25
	mat.metallic_specular = 0.7
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = mat
	mm.mesh = quad
	mm.instance_count = rows.size()
	for i in rows.size():
		var r: Array = rows[i]
		var n: Vector3 = r[1]
		var basis := Basis(Vector3.UP, r[3]) if n.y > 0.99 else Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, r[3])
		basis = basis.scaled(Vector3(r[2].x, 1.0, r[2].y))
		mm.set_instance_transform(i, Transform3D(basis, r[0] + n * 0.025))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Blood"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# ---------------------------------------------------------------- the street

func _street() -> void:
	# The counts in a profile are for a small arena; a district gets more, with the ground it has.
	# A giant map's nav points used to scale the whole dressing budget past 3x;
	# 2.0 keeps huge worlds from dressing themselves into a slideshow.
	var spread := clampf(_points.size() / 1100.0, 1.0, 2.0)
	stats.spread = spread
	var count := func(key: String, fallback: int) -> int: return int(round(float(profile.get(key, fallback)) * float(profile.get("density", 1.0)) * spread))
	var blood := []
	# Wrecks: off the walking lines, where a car fits.
	for spot in _fit(count.call("wrecks", 8), Vector3(1.25, 1.0, 2.4), 10.0, func(p): return not p.covered and p.edge > 3.0 and _clear_of_keep(p.at, 5.0)):
		_wreck(spot[0], spot[1] + rng.randf_range(-0.35, 0.35), blood)
		stats.wrecks += 1
	# Barricades: a line of sandbags or sawhorses beside the way, and a beacon on it.
	for spot in _fit(count.call("barricades", 6), Vector3(1.9, 0.6, 0.6), 12.0, func(p): return not p.covered and p.edge > 2.6 and _clear_of_keep(p.at, 4.0)):
		_barricade(spot[0], spot[1])
		stats.barricades += 1
	# Fires: in a drum, or in a heap of rubble.
	for p in _take(count.call("fires", 7), func(p): return p.edge > 2.0 and _clear_of_keep(p.at, 3.0)):
		_burning_heap(p.at)
		stats.fires += 1
	# Belongings and debris, which never stop anyone: anywhere.
	var loose := _take(count.call("litter", 40), func(p): return _clear_of_keep(p.at, 1.5))
	for p in loose:
		_litter(p.at, p.covered)
		stats.litter += 1
	# Blood: on the streets and in the rooms, with long drag marks.
	for p in _take(count.call("blood", 46), func(_p): return true):
		var size := rng.randf_range(0.6, 2.2)
		blood.append([p.at, p.normal, Vector2(size, size * rng.randf_range(0.8, 1.3)), rng.randf() * TAU])
		if rng.randf() < 0.35:
			var yaw := rng.randf() * TAU
			for k in 5:
				var step := Vector3(sin(yaw), 0, cos(yaw)) * k * 0.7
				blood.append([p.at + step, p.normal, Vector2(0.35, 0.9), yaw])
	_stains(blood)
	stats.blood = blood.size()
	# Warnings: painted on the nearest wall of a street point, and on a few freestanding boards.
	var words: Array = profile.get("signs", ["QUARANTINE ZONE", "DO NOT ENTER", "INFECTED INSIDE", "EVACUATION CANCELLED", "THEY HEAR YOU", "NO SURVIVORS"])
	var walls := 0
	for p in _points:
		if walls >= count.call("walls", 12): break
		if p.get("used", false): continue
		if _paint(p.at, words[walls % words.size()]):
			walls += 1
			stats.walls += 1
			p.used = true

func _wreck(at: Vector3, yaw: float, blood: Array) -> void:
	var name_of: String = CARS[rng.randi() % CARS.size()]
	var car := _model(PROPS + name_of + ".glb")
	if car == null: return
	var holder := Node3D.new()
	holder.name = "Wreck"
	add_child(holder)
	holder.position = at
	holder.rotation.y = yaw
	holder.add_child(car)
	car.scale = Vector3.ONE * 1.5
	var roll := rng.randf()
	var burnt := roll < float(profile.get("burnt", 0.4))
	var half := Vector3(1.13, 1.0, 2.2)
	if roll > 0.82:
		# On its side.
		car.rotation.z = PI * 0.5
		car.position = Vector3(1.0, 1.15, 0)
		half = Vector3(1.0, 1.15, 2.2)
	elif roll > 0.7:
		# On its roof.
		car.rotation.z = PI
		car.position = Vector3(0, 1.95, 0)
	else:
		car.rotation = Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.06, 0.06))
	_shade(car, _car_mat(burnt))
	_solid(holder, at + Basis(Vector3.UP, yaw) * Vector3(0, half.y, 0), half * 2.0, Basis(Vector3.UP, yaw))
	# Debris round it, and blood at the driver's door.
	for k in rng.randi_range(1, 3):
		var bit := _model(PROPS + DEBRIS[rng.randi() % DEBRIS.size()] + ".glb")
		if bit == null: continue
		holder.add_child(bit)
		bit.scale = Vector3.ONE * 1.4
		bit.position = Vector3(rng.randf_range(-2.4, 2.4), 0.02, rng.randf_range(-3.4, 3.4))
		bit.rotation = Vector3(rng.randf_range(-1.4, 1.4) if rng.randf() < 0.5 else 0.0, rng.randf() * TAU, 0)
		_shade(bit, _car_mat(true))
	blood.append([at + Basis(Vector3.UP, yaw) * Vector3(1.6, 0, 0.4), Vector3.UP, Vector2(1.4, 1.1), rng.randf() * TAU])
	if burnt:
		_fire(at + Basis(Vector3.UP, yaw) * Vector3(0, 0.9, 1.3), 1.1)
		_smoke(at + Vector3.UP * 2.0, 14, 1.4)
	elif name_of in ["police", "ambulance"]:
		var red := _lamp(at + Vector3.UP * 2.2, Color(1.0, 0.1, 0.08), 3.0, 11.0, "police")
		if red: _flicker[_flicker.size() - 1][3] = 0.0
		var blue := _lamp(at + Vector3.UP * 2.2 + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.6), Color(0.15, 0.3, 1.0), 3.0, 11.0, "police")
		if blue: _flicker[_flicker.size() - 1][3] = 0.5

# Each street prop keeps its own bounds. Join its rigid parts by material
# before attaching any imported models, lamps or animated pieces.
static func batch_prop(prop: Node3D) -> void:
	preload("res://arena_site.gd").join_static(prop)
	for part in prop.get_children():
		if part is MeshInstance3D:
			part.visibility_range_end = 115.0

func _barricade(at: Vector3, yaw: float) -> void:
	var unit := Node3D.new()
	unit.name = "Barricade"
	unit.position = at
	unit.rotation.y = yaw
	add_child(unit)
	var basis := Basis(Vector3.UP, yaw)
	if rng.randf() < 0.5:
		var sand := Builder.create_material(Color("3b3628"), 0.0, 0.95)
		for i in 4:
			Builder.add_detail(unit, "Sandbag", Vector3((i - 1.5) * 0.9, 0.22, 0), Vector3(0.85, 0.42, 0.55), sand, Vector3(0, rng.randf_range(-0.12, 0.12), 0))
		for i in 3:
			Builder.add_detail(unit, "Sandbag", Vector3((i - 1.0) * 0.9, 0.62, 0), Vector3(0.85, 0.4, 0.5), sand, Vector3(0, rng.randf_range(-0.12, 0.12), 0))
		_solid(unit, at + Vector3.UP * 0.42, Vector3(3.6, 0.84, 0.6), basis)
	else:
		var white := Builder.create_material(Color("c9c2b0"), 0.0, 0.7)
		var stripe := Builder.create_material(Color("a1281e"), 0.0, 0.7)
		var leg := Builder.create_material(Color("2a2a2c"), 0.3, 0.6)
		for x in [-1.0, 1.0]:
			Builder.add_detail(unit, "Board", Vector3(x, 0.95, 0), Vector3(1.8, 0.24, 0.06), white)
			for s in 3:
				Builder.add_detail(unit, "Stripe", Vector3(x - 0.6 + s * 0.6, 0.95, 0.035), Vector3(0.2, 0.25, 0.01), stripe, Vector3(0, 0, 0.6))
			for side in [-0.8, 0.8]:
				Builder.add_detail(unit, "Leg", Vector3(x + side, 0.48, 0), Vector3(0.06, 0.96, 0.5), leg, Vector3(0.4 if side > 0 else -0.4, 0, 0))
		_solid(unit, at + Vector3.UP * 0.6, Vector3(3.8, 1.2, 0.5), basis)
	batch_prop(unit)
	for k in rng.randi_range(2, 4):
		var cone := _model(PROPS + "cone.glb")
		if cone:
			unit.add_child(cone)
			cone.scale = Vector3.ONE * 1.4
			cone.position = Vector3(rng.randf_range(-2.4, 2.4), 0, rng.randf_range(0.7, 1.4) * (1 if k % 2 else -1))
			if rng.randf() < 0.35: cone.rotation.x = PI * 0.5
			for mi: MeshInstance3D in cone.find_children("*", "MeshInstance3D", true, false):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 90.0
	var beacon := MeshInstance3D.new()
	beacon.mesh = CylinderMesh.new()
	beacon.mesh.top_radius = 0.09
	beacon.mesh.bottom_radius = 0.11
	beacon.mesh.height = 0.18
	beacon.mesh.radial_segments = 12
	beacon.mesh.rings = 0
	beacon.visibility_range_end = 115.0
	beacon.mesh.material = _glow_mat(Color(1.0, 0.45, 0.05), 4.0)
	beacon.position = Vector3(1.6, 1.15, 0)
	unit.add_child(beacon)
	_lamp(at + basis * Vector3(1.6, 1.4, 0), Color(1.0, 0.4, 0.05), 2.4, 9.0, "beacon", 5.0)

func _burning_heap(at: Vector3) -> void:
	var drum := rng.randf() < 0.5
	if drum:
		var rust := Builder.create_material(Color("3c2217"), 0.4, 0.8)
		Builder.add_detail_cylinder(self, "Drum", at + Vector3.UP * 0.45, 0.3, 0.3, 0.9, rust)
		_fire(at + Vector3.UP * 0.95, 0.7)
		_smoke(at + Vector3.UP * 1.6, 10, 0.8)
	else:
		var black := Builder.create_material(Color("161210"), 0.0, 0.95)
		for k in 6:
			Builder.add_detail(self, "Rubble", at + Vector3(rng.randf_range(-0.9, 0.9), 0.12, rng.randf_range(-0.9, 0.9)), Vector3(rng.randf_range(0.3, 0.8), rng.randf_range(0.1, 0.3), rng.randf_range(0.3, 0.8)), black, Vector3(rng.randf() * 0.5, rng.randf() * TAU, rng.randf() * 0.5))
		_fire(at + Vector3.UP * 0.3, 0.9)
		_smoke(at + Vector3.UP * 1.2, 12, 1.0)

func _litter(at: Vector3, covered: bool) -> void:
	var pick: String = BELONGINGS[rng.randi() % BELONGINGS.size()]
	var thing := _model(FURNITURE + pick + ".obj")
	if thing == null: return
	add_child(thing)
	thing.position = at + Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
	thing.rotation.y = rng.randf() * TAU
	# Furniture is knocked over more often than not.
	if pick in ["chair", "stoolBar", "tableRound", "trashcan", "televisionVintage", "radio"] and rng.randf() < 0.65:
		thing.rotation.x = PI * 0.5
		thing.position.y += 0.12
	# The pack is drawn at 0.22 of its file size everywhere in the game (lowline_kit.FURNITURE_SCALE).
	thing.scale = Vector3.ONE * 0.22
	if thing is MeshInstance3D:
		(thing as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(thing as MeshInstance3D).visibility_range_end = 90.0
	# A scatter of paper and broken glass with it.
	if not covered and rng.randf() < 0.5:
		var paper := Builder.create_material(Color("8d8a80"), 0.0, 0.9)
		for k in 4:
			Builder.add_detail(self, "Paper", at + Vector3(rng.randf_range(-1.6, 1.6), 0.01, rng.randf_range(-1.6, 1.6)), Vector3(0.22, 0.004, 0.3), paper, Vector3(0, rng.randf() * TAU, 0))

# Writing on the nearest wall, in red, sprayed. Only where wall backs every part of it: paint does not
# hang across a doorway or a shop window.
const PAINT_PIXEL := 0.0045   # metres a font pixel: letters a bit under half a metre

# The words on short lines, the longest first split in half.
static func _lines(words: String) -> String:
	var out := PackedStringArray()
	for part: String in words.split(" — "):
		var line := ""
		for word: String in part.split(" "):
			if line != "" and line.length() + word.length() > 11:
				out.append(line)
				line = word
			else:
				line = word if line == "" else line + " " + word
		out.append(line)
	return "\n".join(out)

# Whether there is flat wall behind a `size` patch centred on `at`, facing `normal`.
func _backed(at: Vector3, normal: Vector3, size: Vector2) -> bool:
	var space := get_world_3d().direct_space_state
	var side: Vector3 = normal.cross(Vector3.UP).normalized()
	var across := maxi(2, ceili(size.x / 0.45))
	for i in across + 1:
		for j in 3:
			var spot: Vector3 = at + side * (float(i) / across - 0.5) * size.x + Vector3.UP * (j * 0.5 - 0.5) * size.y
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + normal * 0.4, spot - normal * 0.25, 1))
			if hit.is_empty() or absf((hit.position - spot).dot(normal)) > 0.05 or hit.normal.dot(normal) < 0.97:
				return false
	return true

func _paint(at: Vector3, words: String) -> bool:
	var space := get_world_3d().direct_space_state
	var from := at + Vector3.UP * 1.7
	var text := _lines(words)
	var size: Vector2 = ThemeDB.fallback_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 96) * PAINT_PIXEL
	for k in 4:
		var way := Vector3(1, 0, 0).rotated(Vector3.UP, k * PI * 0.5 + rng.randf_range(-0.3, 0.3))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 7.0, 1))
		if hit.is_empty() or absf(hit.normal.y) > 0.2 or hit.normal.length() < 0.5: continue
		var normal: Vector3 = Vector3(hit.normal.x, 0, hit.normal.z).normalized()
		var side: Vector3 = normal.cross(Vector3.UP).normalized()
		# Try beside the spot too: the ray may have struck next to a doorway.
		var centre := Vector3.INF
		for shift: float in [0.0, -1.2, 1.2, -2.4, 2.4]:
			if _backed(hit.position + side * shift, normal, size + Vector2(0.2, 0.2)):
				centre = hit.position + side * shift
				break
		if centre == Vector3.INF: continue
		var label := Label3D.new()
		label.text = text
		label.font = ThemeDB.fallback_font
		label.font_size = 96
		label.pixel_size = PAINT_PIXEL
		label.modulate = Color(0.62, 0.04, 0.03) if rng.randf() < 0.75 else Color(0.85, 0.8, 0.7)
		label.outline_size = 0
		label.shaded = true
		label.double_sided = false
		label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		add_child(label)
		label.global_position = centre + normal * 0.065
		label.look_at(centre + normal * 2.0, Vector3.UP)
		label.rotate_object_local(Vector3.UP, PI)
		label.rotate_object_local(Vector3.FORWARD, rng.randf_range(-0.04, 0.04))
		# Boards over a window beside it, if there is wall there to nail them to.
		var plank_at: Vector3 = centre + side * (size.x * 0.5 + 1.3)
		if not _backed(plank_at, normal, Vector2(1.9, 1.3)):
			return true
		var wood := Builder.create_material(Color("3d2c1d"), 0.0, 0.9)
		for p in 4:
			var plank := Builder.add_detail(self, "Plank", Vector3.ZERO, Vector3(1.8, 0.2, 0.05), wood)
			plank.global_transform = Transform3D(Basis.looking_at(-normal, Vector3.UP) * Basis(Vector3.FORWARD, rng.randf_range(-0.35, 0.35)), plank_at + normal * 0.04 + Vector3.UP * (p * 0.32 - 0.5))
		return true
	return false

# ---------------------------------------------------------------- rooms

func _interiors() -> void:
	var count := int(round(float(profile.get("tubes", 8)) * float(profile.get("density", 1.0))))
	var tube := _glow_mat(Color(0.8, 0.95, 1.0), 2.5)
	for p in _take(count, func(p): return p.covered):
		var space := get_world_3d().direct_space_state
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(p.at + Vector3.UP * 0.3, p.at + Vector3.UP * 7.0, 1))
		var top: float = (up.position.y - 0.12) if not up.is_empty() else p.at.y + 3.0
		var bar := MeshInstance3D.new()
		bar.mesh = BoxMesh.new()
		bar.mesh.size = Vector3(1.3, 0.06, 0.14)
		bar.mesh.material = tube
		bar.position = Vector3(p.at.x, top, p.at.z)
		add_child(bar)
		_lamp(Vector3(p.at.x, top - 0.3, p.at.z), Color(0.78, 0.92, 1.0), 1.6, 8.0, "tube", 11.0 + rng.randf() * 8.0)
		if sound: sound.place_loop(bar.position, "buzz", 10.0)
		_litter(p.at, true)

func _plumes() -> void:
	# Black smoke over the roofs from far corners of the map, seen from anywhere.
	var far := []
	for p in _points:
		if not p.covered: far.append(p)
	far.sort_custom(func(a, b): return a.at.length() > b.at.length())
	var n := int(profile.get("plumes", 3))
	for k in mini(n, far.size()):
		var p = far[(k * 7) % mini(far.size(), 40)]
		_smoke(p.at + Vector3.UP * 4.0, 26, 4.0)
		_fire(p.at + Vector3.UP * 0.5, 1.8)

func _mist() -> void:
	# Low sheets of mist lying in the streets.
	var n := int(profile.get("mist", 14))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _mist_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = profile.get("mist_color", Color(0.42, 0.48, 0.5, 0.22))
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.orientation = PlaneMesh.FACE_Y
	quad.size = Vector2(16, 16)
	quad.material = mat
	var k := 0
	for p in _points:
		if k >= n: break
		if p.covered or p.get("misted", false): continue
		p.misted = true
		k += 1
		for layer in 2:
			var sheet := MeshInstance3D.new()
			sheet.mesh = quad
			sheet.position = p.at + Vector3.UP * (0.35 + layer * 0.5)
			sheet.rotation.y = rng.randf() * TAU
			sheet.scale = Vector3.ONE * rng.randf_range(0.8, 1.4)
			sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sheet.visibility_range_end = 125.0
			add_child(sheet)
