extends RefCounted
# STONE QUARRY, the expanse: an open-pit stone quarry at dusk, 392 x 316 m inside its highwalls.
#
#   +10  two base plateaus in the NW and SE corners, each over a drivable motor pool (an L-shaped
#        tunnel and a rock chamber the team's vehicles start in), reached on foot by two ramps and a
#        stair down through the rock
#     0  the rim: a haul-road loop round the pit (16 m, through both motor pools), the WORKSHOP hall
#        on the north road (drive-through, mezzanines, an overlook), the SILO LOADOUT over the south
#        road (a deck at +9 you drive under), the CRUSHER PLANT (east) and the SCREEN HOUSE (west),
#        two cable-crane towers (NE, SW) and the highwall round everything
#    -7  bench 1, a ring 24-26 m wide
#   -14  bench 2, a ring 22-24 m wide
#   -21  the floor of the deep excavation: 120 x 68 m, flooded in the middle, two rock knuckles
#
# Haul roads spiral down the terrace walls at 14 degrees (rim -> bench 1 north and south, bench 1 ->
# bench 2 -> floor east and west), a 14 m vehicle bridge crosses the whole pit north-south at rim
# level, and a conveyor gantry crosses it east-west at +7 between the plant and the screen house
# (infantry only, hookable underneath). Two footbridges cross the deep pit at bench 1. Rock-cut
# stairs join the levels at the north-west and south-east corners for infantry; every infantry-only
# way in has a dog-leg gate (two 90-degree turns in 1.5 m corridors) that no hover vehicle can turn
# through.
#
# Point symmetric: everything but the workshop, the loadout and the eye is built twice, once as
# written (half "a", the north-west base) and once turned 180 degrees about the middle (half "b").
#
# Static geometry is batched per material and 64 m patch (SurfaceTool), collision is plain boxes,
# convex wedges for the ramps and cylinders for the silos.

const Builder := preload("res://arena_builder.gd")
const Navigation := preload("res://arena_navigation.gd")
const Eyes := preload("res://sky/eyes.gd")
const TextureFactory := preload("res://texture_factory.gd")

const RIM := 0.0
const B1 := -7.0
const B2 := -14.0
const FLOOR := -21.0
const TOP := 10.0
const DEEP := -32.0
const VOID_Y := -28.0
const EDGE_X := 196.0
const EDGE_Z := 158.0
# Half-extents of the three pit outlines: the rim edge, the inner edge of bench 1, and of bench 2
# (which is the floor's edge).
const P0 := Vector2(110, 80)
const P1 := Vector2(84, 56)
const P2 := Vector2(60, 34)
const PATCH := 128.0
const APRON := 0.8
const GATE_W := 3.2      # inner width of an infantry gate and of every infantry-only flight
const SODIUM := Color(1.0, 0.58, 0.24)

static var _root: Node3D
static var _tools: Dictionary = {}
static var _bodies: Dictionary = {}
static var _box_shapes: Dictionary = {}
static var _mats: Dictionary = {}
static var _noise: FastNoiseLite
static var _rng := RandomNumberGenerator.new()
static var _strata: Array = []
static var _s := 1.0
static var _tag := "a"
static var _ramps: Array = []
static var _nodes: Dictionary = {}
static var _edges: Array = []
static var _vnodes: Dictionary = {}
static var _vedges: Array = []
static var _spawns_a: Array = []
static var _spawns_b: Array = []
static var _spawns_free: Array = []
static var _vspawns: Array = []
static var _spots: Array = []
static var _pickups: Array = []
static var _shape_count := 0
static var _lights := 0
static var _life: Node3D
static var _gates: Array = []

# ------------------------------------------------------------------ entry point

static func build(root: Node3D) -> Dictionary:
	_root = root
	_tools = {}
	_bodies = {}
	_ramps = []
	_nodes = {}
	_edges = []
	_vnodes = {}
	_vedges = []
	_spawns_a = []
	_spawns_b = []
	_spawns_free = []
	_vspawns = []
	_spots = []
	_pickups = []
	_gates = []
	_shape_count = 0
	_lights = 0
	_rng.seed = 90210
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 7703
		_noise.frequency = 0.05
		_noise.fractal_octaves = 3
	_make_strata()
	_life = Node3D.new()
	_life.name = "QuarryLife"
	root.add_child(_life)

	_terrain()
	_highwall()
	_kilns()
	_bridge()
	_gantry()
	_cable()
	_floor_water()
	for side in [1.0, -1.0]:
		_s = side
		_tag = "a" if side > 0.0 else "b"
		_plateau()
		_haul_roads()
		_rock_stairs()
		_plant()
		_extras_half()
		_footbridge()
		_knuckle()
		_crane_tower()
		_rim_half()
		_benches_half()
		_floor_half()
		_lamps_half()
	_s = 1.0
	_tag = "a"
	_workshop()
	_loadout()
	_eye()
	_extras_shared()
	_backdrop()
	_shared_graph()
	_berms()
	_commit()

	var fence = Builder.Fence.new()
	fence.name = "Fence"
	fence.half = Vector2(EDGE_X - 0.5, EDGE_Z - 0.5)
	fence.top = 46.0
	root.add_child(fence)
	preload("res://industry_life.gd").build(root, true)
	preload("res://quarry_works.gd").build(root)
	_places(preload("res://quarry_old.gd").build(root))
	root.set_meta("quarry_shapes", _shape_count)
	return _info()

# Walk-in places built in their own file: their way in joins the graph at the nearest node.
static func _places(made: Dictionary) -> void:
	_ramps.append_array(made.ramps)
	_pickups.append_array(made.pickups)
	for path: Array in made.paths:
		var last := ""
		var best := 1.0e9
		for id in _nodes:
			var d: float = _nodes[id].distance_to(path[0])
			if d < best:
				best = d
				last = id
		for i in path.size():
			var id := "pl_%d_%d" % [made.paths.find(path), i]
			_ns(id, path[i])
			_edges.append([last, id])
			last = id

# The air the quarry is meant to be seen in: a low sodium dusk. game.gd owns the environment; this is
# what the lead can hand to `_apply_arena_grade` for this map.
static func grade() -> Dictionary:
	return {
		"sky_energy": 0.6, "ambient": Color(0.52, 0.44, 0.38),
		"fog": Color(0.42, 0.26, 0.14), "fog_density": 0.0042,
		"light_a": Color(1.0, 0.66, 0.40), "light_energy": 1.35, "exposure": 1.12,
		# Sodium dusk: hold the amber instead of washing it back to grey.
		"identity": 0.62, "exposure_mul": 0.94, "key_mul": 0.86, "sky_mul": 0.62,
	}

# Long nav edges are cut into pieces of at most 24 m: the bots start every route from the node
# nearest them, and along a long edge that can be a node round a corner.
static func _subdivide() -> void:
	var out: Array = []
	# Through each gate by way of the channel.
	for e in _edges:
		var a: Vector3 = _nodes[e[0]]
		var b: Vector3 = _nodes[e[1]]
		var through := false
		for gate in _gates:
			var ga: Vector3 = gate[0]
			var gb: Vector3 = gate[1]
			var fwd := a.distance_to(ga) < 0.05 and b.distance_to(gb) < 0.05
			var back := a.distance_to(gb) < 0.05 and b.distance_to(ga) < 0.05
			if fwd or back:
				var m1 := "%s~m1" % (e[0] if fwd else e[1])
				var m2 := "%s~m2" % (e[0] if fwd else e[1])
				_nodes[m1] = gate[2]
				_nodes[m2] = gate[3]
				var first: String = e[0] if fwd else e[1]
				var last: String = e[1] if fwd else e[0]
				out.append([first, m1])
				out.append([m1, m2])
				out.append([m2, last])
				through = true
				break
		if not through:
			out.append(e)
	_edges = out
	out = []
	for e in _edges:
		var a: Vector3 = _nodes[e[0]]
		var b: Vector3 = _nodes[e[1]]
		var flat := Vector2(b.x - a.x, b.z - a.z).length()
		# Flights get a node every 8 m: a bot half way up is then nearest a node on the flight.
		var climb := absf(b.y - a.y) > 1.0
		if flat <= (8.0 if climb else 36.0):
			out.append(e)
			continue
		var pieces := int(ceil(flat / (8.0 if climb else 24.0)))
		var last: String = e[0]
		for i in range(1, pieces):
			var id := "%s>%s.%d" % [e[0], e[1], i]
			_nodes[id] = a.lerp(b, float(i) / pieces)
			out.append([last, id])
			last = id
		out.append([last, e[1]])
	_edges = out

static func _info() -> Dictionary:
	_subdivide()
	# Walkable short cuts between nearby nodes on one level (measured by the validation harness
	# with the real collision, then baked in below): the bots start every route from the node
	# nearest them, and with these that node always has a straight way on, never back round a gate.
	for link in LINKS:
		if _nodes.has(link[0]) and _nodes.has(link[1]):
			_edges.append(link)
	var directed: Array = []
	for e in _edges:
		directed.append({"from": e[0], "to": e[1]})
		directed.append({"from": e[1], "to": e[0]})
	var spawns: Array = []
	# The first two are the two ends (game.gd puts the player at the one farthest from spawn 1 and the
	# bot opposite), then the rest of each base, then the free-for-all spots round the map.
	for i in maxi(_spawns_a.size(), _spawns_b.size()):
		if i < _spawns_a.size():
			spawns.append(_spawns_a[i])
		if i < _spawns_b.size():
			spawns.append(_spawns_b[i])
	spawns.append_array(_spawns_free)
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [],
		"ramps": _ramps,
		"pickups": _pickups,
		"portal_spot": Vector3(0, 7.8, 0.6),
		"weapon_spots": _spots,
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": _nodes, "nav_edges": _edges, "nav_directed_edges": directed,
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED,
		"void_y": VOID_Y,
		"vehicle_spawns": _vspawns, "loose_ground": true,
		"vehicle_nodes": _vnodes, "vehicle_edges": _vedges,
		"vehicle_respawn": 20.0,
		# Routes only: no legacy "step off the ledge at the player" - here that is a 10-28 m fall.
		"strict_nav_graph": true,
		"large": true,
	}

# ------------------------------------------------------------------ mirroring and graph helpers

# A point of the half being built: as written for half "a", turned 180 degrees for half "b".
static func _p(x: float, y: float, z: float) -> Vector3:
	return Vector3(_s * x, y, _s * z)

static func _pv(v: Vector3) -> Vector3:
	return Vector3(_s * v.x, v.y, _s * v.z)

# Node names: "x" is this half's, "x~" the other half's, "=x" one of the shared ones.
static func _name(id: String) -> String:
	if id.begins_with("="):
		return id.substr(1)
	if id.ends_with("~"):
		return id.left(-1) + ("_b" if _tag == "a" else "_a")
	return id + "_" + _tag

static func _n(id: String, x: float, y: float, z: float) -> void:
	_nodes[_name(id)] = _p(x, y, z)

static func _ns(id: String, at: Vector3) -> void:
	_nodes[id] = at

static func _e(a: String, b: String) -> void:
	_edges.append([_name(a), _name(b)])

static func _chain(ids: Array) -> void:
	for i in ids.size() - 1:
		_e(ids[i], ids[i + 1])

static func _vn(id: String, x: float, y: float, z: float) -> void:
	_vnodes[_name(id)] = _p(x, y, z)

static func _ve(a: String, b: String) -> void:
	_vedges.append([_name(a), _name(b)])

static func _vchain(ids: Array) -> void:
	for i in ids.size() - 1:
		_ve(ids[i], ids[i + 1])

static func _spawn(base: bool, x: float, y: float, z: float) -> void:
	var at := _p(x, y, z)
	if base:
		(_spawns_a if _tag == "a" else _spawns_b).append(at)
	else:
		_spawns_free.append(at)

static func _spot(x: float, y: float, z: float) -> void:
	_spots.append(_p(x, y, z))

static func _pick(kind: String, x: float, y: float, z: float) -> void:
	# Placed on purpose: kept as they are, not dealt out again.
	_pickups.append({"pos": _p(x, y, z), "kind": kind, "fixed": kind != "ammo"})

# ------------------------------------------------------------------ materials

static func _image_texture(kind: String) -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = hash(kind) % 10000
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	var cells := FastNoiseLite.new()
	cells.seed = noise.seed + 7
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.frequency = 0.06
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var a: Image = noise.get_seamless_image(128, 128, false, false, 0.1, true)
	var c: Image = cells.get_seamless_image(128, 128, false, false, 0.1, true)
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var n := a.get_pixel(x, y).r
			var k := c.get_pixel(x, y).r
			var v := 0.8
			match kind:
				"rock":
					v = 0.62 + n * 0.34 - (0.18 if k < 0.12 else 0.0) + float((x * 7 + y * 13) % 5) * 0.012
				"ground":
					v = 0.70 + n * 0.22 + (0.1 if (x * 31 + y * 17) % 23 == 0 else 0.0) - (0.12 if k < 0.08 else 0.0)
				"concrete":
					v = 0.72 + n * 0.18 - (0.22 if y % 32 == 0 else 0.0) - (0.08 if x % 64 == 0 else 0.0)
				"sheet":
					v = 0.66 + 0.18 * sin(x * TAU / 8.0) + n * 0.16
				"steel":
					v = 0.6 + n * 0.3 - (0.2 if y % 64 < 2 else 0.0)
			image.set_pixel(x, y, Color(v, v, v))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func _mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	match name:
		"rock", "ground", "concrete", "sheet", "steel":
			m.albedo_texture = _image_texture(name)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_triplanar_sharpness = 8.0
			m.uv1_scale = Vector3.ONE * {"rock": 0.16, "ground": 0.2, "concrete": 0.25, "sheet": 0.5, "steel": 0.4}[name]
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if name == "steel" or name == "sheet":
				m.metallic = 0.35
				m.roughness = 0.6
		"hazard":
			m.albedo_texture = TextureFactory.surface("hazard").albedo
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.5
		"glow":
			# Lamps, lit windows, beacons: the vertex colour is the light, three times over.
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(3.0, 3.0, 3.0)
			m.disable_fog = false
		"water":
			m.vertex_color_use_as_albedo = false
			m.albedo_color = Color(0.09, 0.11, 0.09, 0.82)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.6
			m.roughness = 0.08
			m.metallic_specular = 0.9
		"dark":
			m.roughness = 0.95
		"haze":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.no_depth_test = false
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mats[name] = m
	return m

# ------------------------------------------------------------------ batching

static func _tool(mat: String, at: Vector3) -> SurfaceTool:
	var key := "%s|%d|%d" % [mat, floori(at.x / PATCH), floori(at.z / PATCH)]
	if not _tools.has(key):
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = t
	return _tools[key]

# Godot's front faces wind clockwise seen from the front.
static func _tri(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var swap := b
		b = c
		c = swap
		var swap_c := cb
		cb = cc
		cc = swap_c
	for pair in [[a, ca], [b, cb], [c, cc]]:
		t.set_normal(n)
		t.set_color(pair[1])
		t.add_vertex(pair[0])

static func _quad(t: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_tri(t, a, b, c, n, col, col, col)
	_tri(t, a, c, d, n, col, col, col)

static func _quadc(t: SurfaceTool, p: Array, cols: Array, n: Vector3) -> void:
	_tri(t, p[0], p[1], p[2], n, cols[0], cols[1], cols[2])
	_tri(t, p[0], p[2], p[3], n, cols[0], cols[2], cols[3])

# A box of `size` placed by `xf`, all six faces.
static func _vbox(mat: String, xf: Transform3D, size: Vector3, col: Color) -> void:
	var t := _tool(mat, xf.origin)
	var h := size * 0.5
	for axis in 3:
		for sgn: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			v[(axis + 2) % 3] = 1.0
			var c := n * h[axis]
			var du := u * h[(axis + 1) % 3]
			var dv := v * h[(axis + 2) % 3]
			var wn := (xf.basis * n).normalized()
			_quad(t, xf * (c - du - dv), xf * (c + du - dv), xf * (c + du + dv), xf * (c - du + dv), wn, col)

# A round bar or post from `a` to `b`.
static func _tube(mat: String, a: Vector3, b: Vector3, r: float, col: Color, seg: int = 6) -> void:
	var along := b - a
	var length := along.length()
	if length < 0.01:
		return
	var up := along / length
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var other := up.cross(side)
	var t := _tool(mat, (a + b) * 0.5)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := side * cos(a0) + other * sin(a0)
		var d1 := side * cos(a1) + other * sin(a1)
		_quad(t, a + d0 * r, a + d1 * r, b + d1 * r, b + d0 * r, ((d0 + d1) * 0.5).normalized(), col)

# An upright cylinder (or cone) with caps, from `foot` up `h`.
static func _cyl(mat: String, foot: Vector3, r0: float, r1: float, h: float, col: Color, seg: int = 16, caps: bool = true) -> void:
	var t := _tool(mat, foot)
	var top := foot + Vector3.UP * h
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var slope := (r0 - r1) / maxf(h, 0.01)
		var n := ((d0 + d1) * 0.5 + Vector3.UP * slope).normalized()
		_quad(t, foot + d0 * r0, foot + d1 * r0, top + d1 * r1, top + d0 * r1, n, col)
		if caps:
			if r1 > 0.01:
				_tri(t, top, top + d0 * r1, top + d1 * r1, Vector3.UP, col, col, col)
			if r0 > 0.01:
				_tri(t, foot, foot + d1 * r0, foot + d0 * r0, Vector3.DOWN, col, col, col)

# ------------------------------------------------------------------ collision

static func _body(group: String) -> StaticBody3D:
	if not _bodies.has(group):
		var b := StaticBody3D.new()
		b.name = group
		_root.add_child(b)
		_bodies[group] = b
	return _bodies[group]

static func _shape(group: String, shape: Shape3D, xf: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = xf
	_body(group).add_child(c)
	_shape_count += 1

static func _box_shape(size: Vector3) -> BoxShape3D:
	var key := size.snappedf(0.001)
	if not _box_shapes.has(key):
		var s := BoxShape3D.new()
		s.size = size
		_box_shapes[key] = s
	return _box_shapes[key]

# A solid box between two corners already in world space. `mat` "" leaves it invisible.
static func _solid(group: String, a: Vector3, b: Vector3, mat: String = "", col: Color = Color.WHITE, collide: bool = true) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var size := hi - lo
	if size.x < 0.001 or size.y < 0.001 or size.z < 0.001:
		return
	var xf := Transform3D(Basis(), (lo + hi) * 0.5)
	if collide:
		_shape(group, _box_shape(size), xf)
	if mat != "":
		_vbox(mat, xf, size, col)

# The same, written in this half's coordinates.
static func _B(group: String, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, mat: String = "", col: Color = Color.WHITE, collide: bool = true) -> void:
	_solid(group, _p(x0, y0, z0), _p(x1, y1, z1), mat, col, collide)

# A decoration box (no collision) in this half's coordinates, centred, turned `yaw` about Y.
static func _D(mat: String, x: float, y: float, z: float, sx: float, sy: float, sz: float, col: Color, yaw: float = 0.0, tilt: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis.from_euler(Vector3(tilt.x, yaw + (PI if _s < 0.0 else 0.0), tilt.z))
	_vbox(mat, Transform3D(basis, _p(x, y, z)), Vector3(sx, sy, sz), col)

# A turned solid box (collision and look), centre in this half's coordinates.
static func _RB(group: String, mat: String, at: Vector3, size: Vector3, col: Color, rot: Vector3) -> void:
	var basis := Basis.from_euler(Vector3(rot.x, rot.y + (PI if _s < 0.0 else 0.0), rot.z))
	var xf := Transform3D(basis, _pv(at))
	_shape(group, _box_shape(size), xf)
	if mat != "":
		_vbox(mat, xf, size, col)

# ------------------------------------------------------------------ strata, cliffs and ground

static func _make_strata() -> void:
	if not _strata.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4471
	var y := -44.0
	while y < 64.0:
		var thick := rng.randf_range(0.45, 2.3)
		var hard := rng.randf() < 0.55
		_strata.append({"y": y, "top": y + thick, "hard": hard, "tone": rng.randf(),
			"depth": -rng.randf_range(0.0, 0.1) if hard else -rng.randf_range(0.3, 0.8)})
		y += thick

static func _band_colour(band: Dictionary, y: float) -> Color:
	var tone: float = band.tone
	var c: Color
	if tone < 0.28:
		c = Color(0.90, 0.84, 0.72)      # cream limestone
	elif tone < 0.48:
		c = Color(0.78, 0.72, 0.62)      # buff
	elif tone < 0.64:
		c = Color(0.84, 0.62, 0.40)      # ochre
	elif tone < 0.78:
		c = Color(0.70, 0.43, 0.30)      # iron red
	elif tone < 0.92:
		c = Color(0.52, 0.53, 0.55)      # grey shale
	else:
		c = Color(0.36, 0.32, 0.30)      # a dark seam
	# Weathered and warm near the top, fresh and colder down the pit.
	var weather := clampf((y + 21.0) / 45.0, 0.0, 1.0)
	c = c.lerp(Color(0.80, 0.60, 0.42), weather * 0.2)
	c = c.lerp(Color(0.50, 0.53, 0.58), (1.0 - weather) * 0.22)
	if not band.hard:
		c = c.darkened(0.14)
	return c

# A quarry face from `a` to `b` (its foot, y ignored), from y0 to y1, looking along `out`. The face
# is the plane of the collision box behind it; the strata are cut back into it (never out of it), so
# what you see is never in front of what you hit. Soft beds weather back further than hard ones.
static func _cliff(a: Vector3, b: Vector3, y0: float, y1: float, out: Vector3) -> void:
	var along := Vector3(b.x - a.x, 0, b.z - a.z)
	var length := along.length()
	if length < 0.05 or y1 - y0 < 0.05:
		return
	along /= length
	out = Vector3(out.x, 0, out.z).normalized()
	var cols := maxi(1, ceili(length / 2.6))
	var dip := (a.x + b.x) * 0.004 + (a.z + b.z) * 0.0035
	var bands: Array = []
	for band in _strata:
		var lo: float = band.y + dip
		var hi: float = band.top + dip
		if hi <= y0 or lo >= y1:
			continue
		bands.append([maxf(lo, y0), minf(hi, y1), band])
	var depth := []
	var where := []
	for j in cols + 1:
		var u := length * j / cols
		var base := Vector3(a.x, 0, a.z) + along * u
		where.append(base)
		var taper := clampf(minf(u, length - u) / 2.2, 0.0, 1.0)
		var col_depth := []
		for k in bands.size():
			var band: Dictionary = bands[k][2]
			var mid: float = (bands[k][0] + bands[k][1]) * 0.5
			var wobble := _noise.get_noise_3d(base.x * 0.9, mid * 2.0, base.z * 0.9) * 0.68
			col_depth.append(minf(0.0, (float(band.depth) + wobble) * taper))
		depth.append(col_depth)
	var pos := func(j: int, y: float, d: float) -> Vector3:
		return (where[j] as Vector3) + Vector3.UP * y + out * d
	for j in cols:
		var t := _tool("rock", (where[j] + where[j + 1]) * 0.5 + Vector3.UP * y0)
		for k in bands.size():
			var ylo: float = bands[k][0]
			var yhi: float = bands[k][1]
			var band: Dictionary = bands[k][2]
			var d0: float = depth[j][k]
			var d1: float = depth[j + 1][k]
			var c0 := _rock_colour(band, where[j], ylo, y0)
			var c1 := _rock_colour(band, where[j + 1], ylo, y0)
			var c2 := _rock_colour(band, where[j + 1], yhi, y0)
			var c3 := _rock_colour(band, where[j], yhi, y0)
			var p0: Vector3 = pos.call(j, ylo, d0)
			var p1: Vector3 = pos.call(j + 1, ylo, d1)
			var p2: Vector3 = pos.call(j + 1, yhi, d1)
			var p3: Vector3 = pos.call(j, yhi, d0)
			var n := (p1 - p0).cross(p3 - p0).normalized()
			if n.dot(out) < 0.0:
				n = -n
			n = (n + out * 0.6).normalized()
			_quadc(t, [p0, p1, p2, p3], [c0, c1, c2, c3], n)
			# The ledge or overhang to the next bed up (or the lip under the ground at the top).
			var up_d0: float = depth[j][k + 1] if k + 1 < bands.size() else 0.0
			var up_d1: float = depth[j + 1][k + 1] if k + 1 < bands.size() else 0.0
			if absf(up_d0 - d0) > 0.01 or absf(up_d1 - d1) > 0.01:
				var ledge_up := (up_d0 + up_d1) < (d0 + d1)
				var shade := c3.darkened(0.25 if ledge_up else 0.45)
				_quad(t, p3, p2, pos.call(j + 1, yhi, up_d1), pos.call(j, yhi, up_d0), Vector3.UP if ledge_up else Vector3.DOWN, shade)
		# The strip of floor at the foot, into the deepest recess.
		var b0: float = depth[j][0] if not bands.is_empty() else 0.0
		var b1: float = depth[j + 1][0] if not bands.is_empty() else 0.0
		if b0 < -0.01 or b1 < -0.01:
			var dust := Color(0.42, 0.38, 0.34)
			_quad(t, pos.call(j, y0 + 0.01, 0.0), pos.call(j + 1, y0 + 0.01, 0.0), pos.call(j + 1, y0 + 0.01, b1), pos.call(j, y0 + 0.01, b0), Vector3.UP, dust)

static func _rock_colour(band: Dictionary, at: Vector3, y: float, foot: float) -> Color:
	var c := _band_colour(band, y)
	var n := _noise.get_noise_3d(at.x * 0.7, y * 1.3, at.z * 0.7)
	c = c * (0.83 + n * 0.39)
	# Drill-hole half barrels every three metres, dust settled at the foot, rust bleeding down.
	var drill := fposmod(at.x + at.z * 1.0001, 3.0)
	if drill < 0.5:
		c = c.darkened(0.12)
	var near_foot := clampf((y - foot) / 1.6, 0.0, 1.0)
	c = c.lerp(Color(0.46, 0.40, 0.34), (1.0 - near_foot) * 0.45)
	var streak := _noise.get_noise_2d(at.x * 3.1 + at.z * 2.3, 7.0)
	if streak > 0.42:
		c = c.lerp(Color(0.48, 0.22, 0.10), (streak - 0.42) * 1.4)
	c.a = 1.0
	return c

# Level ground: a top surface over a rectangle, in quads of up to 4 m, coloured by what it is.
static func _ground(x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var lo := Vector2(minf(x0, x1), minf(z0, z1))
	var hi := Vector2(maxf(x0, x1), maxf(z0, z1))
	var nx := maxi(1, ceili((hi.x - lo.x) / 4.0))
	var nz := maxi(1, ceili((hi.y - lo.y) / 4.0))
	for i in nx:
		for j in nz:
			var ax := lerpf(lo.x, hi.x, float(i) / nx)
			var bx := lerpf(lo.x, hi.x, float(i + 1) / nx)
			var az := lerpf(lo.y, hi.y, float(j) / nz)
			var bz := lerpf(lo.y, hi.y, float(j + 1) / nz)
			var p := [Vector3(ax, y, az), Vector3(bx, y, az), Vector3(bx, y, bz), Vector3(ax, y, bz)]
			var cols := []
			for q in p:
				cols.append(_ground_colour(q))
			_quadc(_tool("ground", (p[0] + p[2]) * 0.5), p, cols, Vector3.UP)

static func _G(x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var a := _p(x0, y, z0)
	var b := _p(x1, y, z1)
	_ground(a.x, a.z, b.x, b.z, y)

# A downward-looking rectangle: the roof of a tunnel or a chamber.
static func _ceiling(x0: float, z0: float, x1: float, z1: float, y: float, col: Color) -> void:
	var a := _p(x0, y, z0)
	var b := _p(x1, y, z1)
	var lo := Vector2(minf(a.x, b.x), minf(a.z, b.z))
	var hi := Vector2(maxf(a.x, b.x), maxf(a.z, b.z))
	var t := _tool("rock", Vector3((lo.x + hi.x) * 0.5, y, (lo.y + hi.y) * 0.5))
	_quad(t, Vector3(lo.x, y, lo.y), Vector3(hi.x, y, lo.y), Vector3(hi.x, y, hi.y), Vector3(lo.x, y, hi.y), Vector3.DOWN, col)

static func _ground_colour(q: Vector3) -> Color:
	var n := _noise.get_noise_2d(q.x * 0.5, q.z * 0.5)
	var fine := _noise.get_noise_2d(q.x * 3.7, q.z * 3.7)
	var c: Color
	if q.y > 5.0:
		c = Color(0.66, 0.63, 0.58)
	elif q.y > -3.0:
		c = Color(0.80, 0.67, 0.50)
	elif q.y > -10.0:
		c = Color(0.74, 0.64, 0.53)
	elif q.y > -17.0:
		c = Color(0.66, 0.60, 0.53)
	else:
		c = Color(0.50, 0.46, 0.41)
		var wet := clampf(1.0 - (maxf(absf(q.x) - 34.0, 0.0) + maxf(absf(q.z) - 20.0, 0.0)) / 8.0, 0.0, 1.0)
		c = c.lerp(Color(0.30, 0.28, 0.25), wet * 0.6)
	c = c * (0.79 + n * 0.26 + fine * 0.12)
	# Scree and mineral staining: the quarry floor is worked rock, not a flat tone. Coarse patches
	# of broken grey stone, and oxide wash where water has run off the benches.
	var scree := 0.5 + 0.5 * _noise.get_noise_2d(q.x * 0.09 + 40.0, q.z * 0.09 - 17.0)
	c = c.lerp(Color(0.47, 0.45, 0.43), smoothstep(0.62, 0.92, scree) * 0.5)
	var oxide := 0.5 + 0.5 * _noise.get_noise_2d(q.x * 0.045 - 61.0, q.z * 0.045 + 23.0)
	c = c.lerp(Color(0.60, 0.34, 0.20), smoothstep(0.70, 0.95, oxide) * 0.34)
	# Haul roads: compacted, paler, with two darker wheel ruts.
	var road := _road_distance(q)
	if road < 9.0:
		var pale := 1.0 - smoothstep(6.0, 9.0, road)
		c = c.lerp(Color(0.88, 0.80, 0.66), pale * 0.62)
		var rut := absf(road - 2.6)
		if rut < 1.9:
			c = c.darkened(0.28 * (1.0 - rut / 1.9))
	c.a = 1.0
	return c

# Distance in plan to the middle of the nearest haul road (rim loop, bench loops, the floor road).
static func _road_distance(q: Vector3) -> float:
	var best := INF
	if q.y > -3.0 and q.y < 5.0:
		var lane := Vector2(absf(absf(q.x) - 150.0), absf(absf(q.z) - 110.0))
		if absf(q.z) < 110.0:
			best = minf(best, lane.x)
		if absf(q.x) < 150.0:
			best = minf(best, lane.y)
		if absf(q.x) < 7.0:
			best = minf(best, absf(q.x))
	elif q.y > -10.0:
		if absf(q.z) < 70.0:
			best = minf(best, absf(absf(q.x) - 97.0))
		if absf(q.x) < 100.0:
			best = minf(best, absf(absf(q.z) - 66.0))
	elif q.y > -17.0:
		if absf(q.z) < 46.0:
			best = minf(best, absf(absf(q.x) - 68.0))
		if absf(q.x) < 70.0:
			best = minf(best, absf(absf(q.z) - 45.0))
	else:
		best = minf(best, absf(q.z))
	return best

# ------------------------------------------------------------------ the pit

static func _block(group: String, x0: float, z0: float, x1: float, z1: float, top: float) -> void:
	_solid(group, Vector3(x0, DEEP, z0), Vector3(x1, top, z1))
	_ground(x0, z0, x1, z1, top)

static func _terrain() -> void:
	# The rim: four bands round the hole.
	_block("Rim", -EDGE_X - 4, -EDGE_Z - 4, EDGE_X + 4, -P0.y, RIM)
	_block("Rim", -EDGE_X - 4, P0.y, EDGE_X + 4, EDGE_Z + 4, RIM)
	_block("Rim", -EDGE_X - 4, -P0.y, -P0.x, P0.y, RIM)
	_block("Rim", P0.x, -P0.y, EDGE_X + 4, P0.y, RIM)
	# Bench 1 and bench 2: rings.
	for spec in [[P0, P1, B1, "Bench1"], [P1, P2, B2, "Bench2"]]:
		var o: Vector2 = spec[0]
		var i: Vector2 = spec[1]
		var y: float = spec[2]
		var g: String = spec[3]
		_block(g, -o.x, -o.y, o.x, -i.y, y)
		_block(g, -o.x, i.y, o.x, o.y, y)
		_block(g, -o.x, -i.y, -i.x, i.y, y)
		_block(g, i.x, -i.y, o.x, i.y, y)
	_block("Floor", -P2.x, -P2.y, P2.x, P2.y, FLOOR)
	# The three terrace walls, all four sides each.
	for spec in [[P0, B1, RIM], [P1, B2, B1], [P2, FLOOR, B2]]:
		var o: Vector2 = spec[0]
		var y0: float = spec[1]
		var y1: float = spec[2]
		_cliff(Vector3(-o.x, 0, -o.y), Vector3(o.x, 0, -o.y), y0, y1, Vector3.BACK)
		_cliff(Vector3(o.x, 0, o.y), Vector3(-o.x, 0, o.y), y0, y1, Vector3.FORWARD)
		_cliff(Vector3(-o.x, 0, o.y), Vector3(-o.x, 0, -o.y), y0, y1, Vector3.RIGHT)
		_cliff(Vector3(o.x, 0, -o.y), Vector3(o.x, 0, o.y), y0, y1, Vector3.LEFT)

# The highwall: the unworked hill the quarry is cut into, on all four sides, in segments of uneven
# height so its skyline is broken. Its inner faces are where the watching eyes hang.
# Kilns and transfer towers on the far side of the cut. The stacks
# deliberately clear the bench silhouettes when seen from the haul roads.
static func _kilns() -> void:
	var shale := Color(0.27, 0.25, 0.23)
	var oxide := Color(0.61, 0.24, 0.1)
	for side: float in [-1, 1]:
		var hub := Vector3(232 * side, 0, -62 * side)
		for i in 3:
			var p := hub + Vector3(0, 0, 17 * i)
			var h := 56.0 + 7 * i
			_cyl("concrete", p, 8, 6, h, Color(0.56, 0.51, 0.44))
			_cyl("steel", p + Vector3.UP * h, 6.4, 3, 4, shale)
			for j in 3:
				_cyl("steel", p + Vector3.UP * (h - 5 - 6 * j), 6.85, 6.85, 2.4, oxide)
		var tower := hub + Vector3(0, 0, 94 * side)
		for dx in [-6, 6]:
			for dz in [-6, 6]:
				var leg := tower + Vector3(dx, 0, dz)
				_tube("steel", leg, leg + Vector3.UP * 65, 1, shale)
				for j in range(24, 62, 10):
					_tube("steel", leg + Vector3.UP * j, leg + Vector3(-dx * 2, j + 10, 0), 0.6, oxide)
		_vbox("sheet", Transform3D(Basis(), tower + Vector3.UP * 66), Vector3(18, 9, 18), oxide)
		_tube("steel", tower + Vector3.UP * 64, hub + Vector3.UP * 53, 2.5, shale, 8)
		_tube("glow", tower + Vector3.UP * 70, tower + Vector3.UP * 72, 0.6, Color(0.8, 0.1, 0.04))

# Extra mechanical detail on the plant and screen house: rooftop dust extraction, vents and
# interior cabinets and pipe runs. All of it is decorative geometry outside the walkways.
static func _extras_half() -> void:
	var g := "Extras_" + _tag
	var steel := Color(0.42, 0.4, 0.37)
	var rust := Color(0.46, 0.3, 0.19)
	var dark := Color(0.14, 0.14, 0.14)
	var yellow := Color(0.84, 0.62, 0.2)
	var blue := Color(0.28, 0.38, 0.42)
	# Rooftop cyclone bank and baghouse east of the head house.
	for cz in [-15.4, -12.6]:
		_cyl("steel", _p(136.4, 14.9, cz), 0.26, 1.2, 0.9, rust, 12)
		_cyl("steel", _p(136.4, 15.8, cz), 1.2, 1.02, 4.0, steel, 12)
		_cyl("steel", _p(136.4, 19.8, cz), 1.06, 0.5, 0.35, rust, 12)
		for lx in [-1.0, 1.0]:
			for lz in [-0.85, 0.85]:
				_D("steel", 136.4 + lx, 14.45, cz + lz, 0.16, 0.9, 0.16, dark)
		_D("steel", 136.4, 15.8, cz, 2.6, 0.14, 2.6, dark)
	_D("steel", 132.0, 18.6, -14.0, 9.0, 1.05, 1.05, steel)
	_D("steel", 134.4, 18.0, -14.0, 0.5, 0.6, 2.2, rust)
	_B(g, 136.2, 14.0, -9.4, 139.2, 16.6, -4.4, "steel", blue, false)
	_D("steel", 137.7, 16.72, -6.9, 2.8, 0.14, 4.8, dark)
	for k in 4:
		_D("dark", 137.7, 15.6, -8.8 + k * 1.3, 0.1, 0.9, 0.9, dark)
	_D("steel", 135.9, 15.4, -6.9, 0.3, 1.4, 1.4, rust)
	_tube("steel", _p(137.7, 16.7, -5.0), _p(137.7, 22.4, -5.0), 0.42, steel, 8)
	_tube("steel", _p(137.7, 22.4, -5.0), _p(137.7, 23.2, -5.0), 0.62, rust, 8)
	_D("blink", 137.7, 23.35, -5.0, 0.24, 0.24, 0.24, Color.WHITE)
	# Low monitor vents on the west roof.
	for vx in [117.2, 119.6]:
		_D("steel", vx, 14.55, 10.5, 1.1, 0.9, 1.1, steel)
		_D("dark", vx, 15.02, 10.5, 0.86, 0.1, 0.86, dark)
		_D("steel", vx, 15.12, 10.5, 1.24, 0.1, 1.24, rust)
	for vx in [119.0, 121.6]:
		_D("steel", vx, 14.4, 14.4, 0.8, 0.6, 0.8, steel)
		_D("dark", vx, 14.74, 14.4, 0.6, 0.08, 0.6, dark)
	# Control cabinets and switchgear on the ground floor, against the walls.
	for cz in [-16.4, -15.2, -14.0]:
		_D("steel", 115.65, 1.15, cz, 0.85, 2.3, 1.05, dark)
		_D("steel", 115.65, 2.34, cz, 0.95, 0.1, 1.14, steel)
		for k in 3:
			_D("glow", 116.1, 1.55 + (k % 2) * 0.3, cz - 0.28 + k * 0.28, 0.04, 0.09, 0.1, Color(1.0, 0.62, 0.28))
	for cz in [13.2, 14.4]:
		_D("steel", 139.0, 1.0, cz, 0.75, 2.0, 1.0, blue)
		_D("glow", 138.6, 1.45, cz, 0.04, 0.1, 0.34, Color(1.0, 0.42, 0.2))
	# Pipe header along the inner south wall and drops around the bay.
	_D("steel", 127.0, 5.9, 19.1, 21.0, 0.34, 0.34, rust)
	_D("steel", 127.0, 5.45, 19.12, 19.0, 0.2, 0.2, blue)
	for px in [118.0, 121.4, 134.6, 137.0]:
		_tube("steel", _p(px, 5.9, 19.1), _p(px, 0.6, 19.1), 0.16, rust, 6)
		_D("steel", px, 3.4, 19.02, 0.34, 0.2, 0.3, dark)
		_D("steel", px, 4.6, 19.02, 0.34, 0.2, 0.3, dark)
	for px in [120.2, 133.8]:
		_tube("steel", _p(px, 5.4, 18.6), _p(px, 5.4, 6.2), 0.2, rust, 6)
	# Hydraulic cylinders and hoses at the crusher base.
	for side in [-1.0, 1.0]:
		for hx in [123.6, 130.4]:
			_tube("steel", _p(hx, 0.2, 6.0 + side * 1.6), _p(hx + side * 0.3, 2.6, 6.0 + side * 0.6), 0.22, steel, 8)
			_tube("dark", _p(hx, 2.5, 6.0 + side * 0.65), _p(hx, 3.5, 6.0 + side * 0.15), 0.1, dark, 6)
		_D("hazard", 127, 5.52, 6.72, 2.4, 0.1, 0.1, yellow)
	# Pit-side facade: steel buttresses, cross bracing, external duct rises, ladder and name sign.
	for bz in [-18.4, -11.0, 11.0, 18.4]:
		_D("steel", 113.72, 7.0, bz, 0.55, 14.0, 0.8, steel)
		_D("hazard", 113.5, 1.0, bz, 0.4, 2.0, 0.52, yellow)
		for ky in [4.6, 9.0]:
			_D("steel", 113.9, ky, bz, 0.8, 0.3, 1.0, rust)
	_tube("steel", _p(113.6, 1.4, -18.4), _p(113.6, 9.4, -11.0), 0.15, rust, 6)
	_tube("steel", _p(113.6, 9.4, -18.4), _p(113.6, 1.4, -11.0), 0.13, steel, 6)
	_tube("steel", _p(113.6, 1.4, 11.0), _p(113.6, 9.4, 18.4), 0.15, rust, 6)
	_tube("steel", _p(113.6, 9.4, 11.0), _p(113.6, 1.4, 18.4), 0.13, steel, 6)
	for dz in [-15.2, 15.2]:
		_tube("steel", _p(113.45, 4.2, dz), _p(113.45, 13.9, dz), 0.56, rust, 8)
		_D("steel", 113.7, 3.4, dz, 1.25, 1.5, 2.7, rust)
		_D("steel", 113.1, 3.4, dz, 0.24, 0.24, 3.0, dark)
		_D("steel", 113.45, 13.9, dz, 0.8, 0.5, 0.9, steel)
		_tube("steel", _p(113.45, 13.9, dz), _p(119.0, 14.9, dz), 0.5, steel, 8)
		for ly in [5.4, 7.2, 9.0, 10.8, 12.6]:
			_D("steel", 113.35, ly, dz + 1.3, 0.34, 0.12, 0.5, dark)
	for ry in range(1, 13):
		_D("steel", 113.42, float(ry), -11.0, 0.08, 0.1, 0.62, dark)
	var wall_sign := Label3D.new()
	wall_sign.text = "CRUSHER No.2" if _s > 0.0 else "SCREEN HOUSE"
	wall_sign.font_size = 110
	wall_sign.pixel_size = 0.032
	wall_sign.modulate = Color(1.0, 0.78, 0.42)
	wall_sign.outline_size = 0
	wall_sign.double_sided = false
	wall_sign.position = _p(113.86, 12.3, 0.0)
	wall_sign.rotation.y = -PI * 0.5 if _s > 0.0 else PI * 0.5
	wall_sign.visibility_range_end = 150.0
	_root.add_child(wall_sign)

# Shared extras: workshop roof vents, loadout service pipes and lamp fittings.
static func _extras_shared() -> void:
	var steel := Color(0.42, 0.44, 0.46)
	var rust := Color(0.42, 0.27, 0.17)
	var dark := Color(0.13, 0.13, 0.13)
	for sx in [28.0, 40.0, 52.0, 64.0, 76.0]:
		_cyl("steel", Vector3(sx, 11.0, -99.0), 0.4, 0.34, 2.6, steel, 10)
		_cyl("steel", Vector3(sx, 13.6, -99.0), 0.6, 0.2, 0.4, rust, 10)
		_D("steel", sx, 11.35, -99.0, 1.0, 0.14, 1.0, dark)
	_D("steel", 52.0, 11.5, -99.4, 58.0, 0.24, 0.24, rust)
	for sx in [25.0, 79.0]:
		_cyl("steel", Vector3(sx, 11.0, -118.5), 0.34, 0.3, 2.0, steel, 10)
		_cyl("steel", Vector3(sx, 13.0, -118.5), 0.52, 0.18, 0.35, rust, 10)
	# Loadout: service lines under the deck and warning beacons on the silo catwalk.
	for corner in [Vector2(-70.0, 97.5), Vector2(-34.0, 97.5), Vector2(-70.0, 122.5), Vector2(-34.0, 122.5)]:
		_D("steel", corner.x, 9.4, corner.y, 0.22, 0.9, 0.22, dark)
		_D("blink", corner.x, 9.95, corner.y, 0.24, 0.24, 0.24, Color.WHITE)
	_D("steel", -52.0, 8.5, 102.0, 36.0, 0.34, 0.34, rust)
	_D("steel", -52.0, 8.05, 102.0, 34.0, 0.2, 0.2, steel)
	for px in [-69.0, -56.0, -43.0, -34.0]:
		_tube("steel", Vector3(px, 8.4, 102.0), Vector3(px, 4.2, 102.0), 0.14, rust, 6)
		_D("steel", px, 4.1, 102.0, 0.34, 0.2, 0.34, dark)

static func _highwall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	for side in [[Vector3(0, 0, -1), EDGE_Z, EDGE_X], [Vector3(0, 0, 1), EDGE_Z, EDGE_X], [Vector3(-1, 0, 0), EDGE_X, EDGE_Z], [Vector3(1, 0, 0), EDGE_X, EDGE_Z]]:
		var out: Vector3 = side[0]
		var reach: float = side[1]
		var span: float = side[2]
		var across := Vector3(absf(out.z), 0, absf(out.x))
		var u := -span - 10.0
		var last_top := 0.0
		while u < span + 10.0:
			var seg := rng.randf_range(14.0, 30.0)
			var top := rng.randf_range(22.0, 34.0)
			if out.z < 0.0 and absf(u + seg * 0.5) < 40.0:
				top = 36.0      # the eye's face
			var a := across * u + out * reach
			var b := across * (u + seg) + out * reach
			_solid("Highwall", a + Vector3(0, -4, 0) - across * 0.01, b + out * 10.0 + Vector3(0, top, 0) + across * 0.01)
			_cliff(a, b, 0.0, top, -out)
			# The broken top, and the step to the next segment.
			var t0 := a + Vector3(0, top, 0)
			var crest := _tool("rock", t0)
			var cc := Color(0.46, 0.40, 0.33)
			_quad(crest, t0, b + Vector3(0, top, 0), b + out * 10.0 + Vector3(0, top, 0), t0 + out * 10.0, Vector3.UP, cc)
			if last_top > 0.0:
				var lo := minf(last_top, top)
				var hi := maxf(last_top, top)
				var face := -across if top > last_top else across
				_cliff(a + out * 10.0, a, lo, hi, face)
			last_top = top
			u += seg
	# Scrub and fallen blocks along the foot are dressing, added with the rest.

# ------------------------------------------------------------------ wedges (ramps)

# A solid ramp from `entry` (the foot) to `landing` (the top), `width` wide, filled down to the floor
# under it. The slab runs on past the foot below the floor (APRON), so the foot is a slope meeting a
# floor and never a lip, and it stops dead at the landing, which it meets on the edge of a deck.
static func _wedge(group: String, entry: Vector3, landing: Vector3, width: float, top_mat: String, top_col: Color, register: bool, steps: bool = false) -> void:
	var dir := Vector3(landing.x - entry.x, 0, landing.z - entry.z)
	var run := dir.length()
	dir /= run
	var rise := landing.y - entry.y
	var slope := rise / run
	var side := dir.cross(Vector3.UP).normalized() * (width * 0.5)
	var foot := entry - dir * APRON - Vector3.UP * (APRON * slope)
	var base := foot.y - 0.3
	var pts := PackedVector3Array([
		foot - side, foot + side, landing - side, landing + side,
		Vector3(foot.x, base, foot.z) - side, Vector3(foot.x, base, foot.z) + side,
		Vector3(landing.x, base, landing.z) - side, Vector3(landing.x, base, landing.z) + side])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	_shape(group, shape, Transform3D())
	var normal := Vector3(-dir.x * slope, 1.0, -dir.z * slope).normalized()
	if steps:
		var count := maxi(1, roundi(rise / 0.25))
		for k in count:
			var t0 := float(k) / count
			var t1 := float(k + 1) / count
			var h := entry.y + rise * (k + 0.5) / count
			var a := entry + dir * (run * t0)
			var b := entry + dir * (run * t1)
			var tt := _tool(top_mat, a)
			var shade := top_col * (0.92 if k % 2 == 0 else 1.0)
			shade.a = 1.0
			_quad(tt, Vector3(a.x, h, a.z) - side, Vector3(b.x, h, b.z) - side, Vector3(b.x, h, b.z) + side, Vector3(a.x, h, a.z) + side, Vector3.UP, shade)
			var hb := entry.y + rise * (k - 0.5) / count if k > 0 else entry.y
			_quad(tt, Vector3(a.x, hb, a.z) - side, Vector3(a.x, h, a.z) - side, Vector3(a.x, h, a.z) + side, Vector3(a.x, hb, a.z) + side, -dir, shade.darkened(0.3))
	else:
		var t := _tool(top_mat, (entry + landing) * 0.5)
		var cols := []
		for q in [entry - side, landing - side, landing + side, entry + side]:
			cols.append(top_col if top_mat != "ground" else _ground_colour(Vector3(q.x, -100.0 if entry.y < -17.5 else entry.y, q.z)).lerp(Color(0.86, 0.78, 0.64), 0.3))
		_quadc(t, [entry - side, landing - side, landing + side, entry + side], cols, normal)
	# The cut faces at the sides: rock with the beds running through them.
	for sgn: float in [-1.0, 1.0]:
		var e0 := entry + side * sgn
		var e1 := landing + side * sgn
		var g0 := Vector3(e0.x, entry.y, e0.z)
		var g1 := Vector3(e1.x, entry.y, e1.z)
		var mid := (e0 + e1) * 0.5
		var band := _band_at(mid.y)
		var col := _band_colour(band, mid.y).darkened(0.05)
		var t := _tool("rock", mid)
		_tri(t, g0, g1, e1, side.normalized() * sgn, col.darkened(0.15), col.darkened(0.15), col)
	if register:
		_ramps.append({"entry": entry, "landing": landing})

static func _band_at(y: float) -> Dictionary:
	for band in _strata:
		if y >= band.y and y < band.top:
			return band
	return _strata[0]

static func _W(group: String, ex: float, ey: float, ez: float, lx: float, ly: float, lz: float, width: float, top_mat: String, top_col: Color, register: bool = true, steps: bool = false) -> void:
	_wedge(group, _p(ex, ey, ez), _p(lx, ly, lz), width, top_mat, top_col, register, steps)

# ------------------------------------------------------------------ gates, rails, lamps

# An infantry gate on level ground at `c`, for travel along `d` (this half's coordinates): two cross
# walls with 1.5 m openings at opposite sides and a 1.2 m channel between, closed at both ends. A
# person side-steps through; a 2.9 m hover bike cannot make the two turns, a car cannot even enter.
# Returns the two opening centres (world), for the route graph.
static func _gate(group: String, c: Vector3, d: Vector3, mat: String = "concrete", col: Color = Color(0.62, 0.6, 0.56)) -> Array:
	var at := _pv(c)
	var dir := _pv(d).normalized()
	var lat := dir.cross(Vector3.UP).normalized()
	var w := GATE_W
	var o := 1.5
	var h := 1.6
	var y := at.y
	var make := func(u0: float, u1: float, v0: float, v1: float) -> void:
		var corners := [at + dir * u0 + lat * v0, at + dir * u1 + lat * v1]
		_solid(group, Vector3(corners[0].x, y, corners[0].z), Vector3(corners[1].x, y + h, corners[1].z), mat, col)
	# Wall A at u [-1.5,-1.2] leaves the opening at +lat; wall B at u [0, 0.3] leaves it at -lat.
	make.call(-1.5, -1.2, -w * 0.5, w * 0.5 - o)
	make.call(0.0, 0.3, -w * 0.5 + o, w * 0.5)
	# The cheeks: nothing goes round the ends.
	make.call(-1.5, 0.3, -w * 0.5 - 0.4, -w * 0.5)
	make.call(-1.5, 0.3, w * 0.5, w * 0.5 + 0.4)
	# Hazard caps on the walls.
	var a := at + dir * -1.35 + lat * (w * 0.5 - o * 0.5) + Vector3.UP * 0.2
	var b := at + dir * 0.15 + lat * (-w * 0.5 + o * 0.5) + Vector3.UP * 0.2
	_vbox("hazard", Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), at + dir * -1.35 - lat * (o * 0.5) + Vector3.UP * (h + 0.05)), Vector3(w - o, 0.1, 0.32), Color.WHITE)
	_vbox("hazard", Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), at + dir * 0.15 + lat * (o * 0.5) + Vector3.UP * (h + 0.05)), Vector3(w - o, 0.1, 0.32), Color.WHITE)
	# Two waypoints in the channel, so a bot walks the dog-leg instead of cutting wall A's corner.
	_gates.append([a, b, at + dir * -0.6 + lat * (w * 0.5 - o * 0.5) + Vector3.UP * 0.2, at + dir * -0.6 + lat * (-w * 0.5 + o * 0.5) + Vector3.UP * 0.2])
	# [opening A, opening B, on the axis outside, on the axis inside]
	return [a, b, at - dir * 3.0 + Vector3.UP * 0.2, at + dir * 1.8 + Vector3.UP * 0.2]

# Gate a flight: the gate stands `back` metres before the foot, and cheek walls run from it up the
# sides of the flight until the flight stands higher than a bike can hop.
static func _gate_flight(group: String, entry_w: Vector3, landing_w: Vector3, back: float = 2.4) -> Array:
	# Takes world points (as the wedges are given); the gate itself is placed in half coordinates.
	var entry := _pv(entry_w)
	var landing := _pv(landing_w)
	var d := Vector3(landing.x - entry.x, 0, landing.z - entry.z).normalized()
	var c := entry - d * back
	var g := _gate(group, Vector3(c.x, entry.y, c.z), d)
	var at := _pv(c)
	var dir := _pv(d)
	var lat := dir.cross(Vector3.UP).normalized()
	var y := entry.y
	for sgn: float in [-1.0, 1.0]:
		var p0 := at + dir * 0.3 + lat * sgn * (GATE_W * 0.5)
		var p1 := entry_w + dir * 3.6 + lat * sgn * (GATE_W * 0.5 + 0.4)
		_solid(group, Vector3(p0.x, y, p0.z), Vector3(p1.x, y + 2.4, p1.z), "rock", Color(0.6, 0.55, 0.5))
	return g

# A safety rail along a deck edge from a to b (world, at deck height): a solid 1.05 m barrier.
static func _rail(group: String, a: Vector3, b: Vector3, col: Color = Color(0.95, 0.72, 0.18)) -> void:
	var along := b - a
	var length := Vector2(along.x, along.z).length()
	if length < 0.1:
		return
	var dir := Vector3(along.x, 0, along.z) / length
	var yaw := atan2(dir.x, dir.z)
	var mid := (a + b) * 0.5
	_shape(group, _box_shape(Vector3(0.12, 1.05, length)), Transform3D(Basis(Vector3.UP, yaw), mid + Vector3.UP * 0.525))
	_tube("steel", a + Vector3.UP * 1.05, b + Vector3.UP * 1.05, 0.05, col)
	_tube("steel", a + Vector3.UP * 0.55, b + Vector3.UP * 0.55, 0.035, col)
	var posts := maxi(1, int(length / 2.0))
	for i in posts + 1:
		var p := a.lerp(b, float(i) / posts)
		_tube("steel", p, p + Vector3.UP * 1.08, 0.045, col)
	_vbox("steel", Transform3D(Basis(Vector3.UP, yaw), mid + Vector3.UP * 0.08), Vector3(0.04, 0.16, length), col.darkened(0.3))

static func _R(group: String, x0: float, y: float, z0: float, x1: float, z1: float, col: Color = Color(0.95, 0.72, 0.18)) -> void:
	_rail(group, _p(x0, y, z0), _p(x1, y, z1), col)

# A sodium work lamp: a mast with heads, and (if `light`) a real light. Light count is kept small.
static func _lamp_mast(x: float, y: float, z: float, h: float, heads: int, light: bool, aim: Vector3 = Vector3.ZERO) -> void:
	var foot := _p(x, y, z)
	_cyl("steel", foot, 0.9, 0.9, 0.6, Color(0.55, 0.52, 0.48), 8)
	_tube("steel", foot, foot + Vector3.UP * h, 0.22, Color(0.32, 0.30, 0.28), 8)
	var top := foot + Vector3.UP * h
	_vbox("steel", Transform3D(Basis(), top), Vector3(heads * 1.1 + 0.4, 0.25, 0.4), Color(0.3, 0.28, 0.26))
	for i in heads:
		var at := top + Vector3((i - (heads - 1) * 0.5) * 1.1, 0.4, 0.0)
		_vbox("steel", Transform3D(Basis(), at), Vector3(0.9, 0.5, 0.45), Color(0.24, 0.22, 0.2))
		_vbox("glow", Transform3D(Basis(), at + Vector3(0, -0.27, 0)), Vector3(0.75, 0.06, 0.36), SODIUM)
	if light:
		_light(top + Vector3(0, -1.2, 0), SODIUM, 46.0, 1.6)

static func _light(at: Vector3, col: Color, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.name = "QuarryLamp"
	l.position = at
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.light_specular = 0.3
	_root.add_child(l)
	_lights += 1

# ------------------------------------------------------------------ the bridge and the gantry

# A 14 m vehicle bridge across the whole pit at rim level, on six piers standing on the terrace
# lips and the floor. Its deck is flush with the rim at both ends.
static func _bridge() -> void:
	var g := "Bridge"
	var deck_col := Color(0.62, 0.6, 0.56)
	_solid(g, Vector3(-7, -1.2, -P0.y), Vector3(7, 0, P0.y))
	_ground_strip(Vector3(-7, 0, -P0.y), Vector3(7, 0, P0.y), "concrete", deck_col)
	# Deck edge beams and the underside.
	for x in [-7.0, 7.0]:
		_vbox("steel", Transform3D(Basis(), Vector3(x * 0.98, -0.9, 0)), Vector3(0.6, 1.6, P0.y * 2.0), Color(0.42, 0.25, 0.16))
		_rail(g, Vector3(x * 0.97, 0, -P0.y), Vector3(x * 0.97, 0, P0.y), Color(0.85, 0.62, 0.2))
	var t := _tool("concrete", Vector3(0, -1.2, 0))
	_quad(t, Vector3(-7, -1.2, -P0.y), Vector3(7, -1.2, -P0.y), Vector3(7, -1.2, P0.y), Vector3(-7, -1.2, P0.y), Vector3.DOWN, Color(0.4, 0.38, 0.36))
	# Piers: on bench 2 against the bench 1 wall, straddling the floor's edge, and two on the floor.
	for z in [-56.0, -35.0, -8.0, 8.0, 35.0, 56.0]:
		var foot := B2 if absf(z) > 50.0 else FLOOR
		var zz: float = z
		_solid(g, Vector3(-4, foot, zz - 2.0), Vector3(4, -1.2, zz + 2.0), "concrete", Color(0.56, 0.54, 0.5))
		_vbox("steel", Transform3D(Basis(), Vector3(0, -2.2, zz)), Vector3(13.6, 1.6, 2.2), Color(0.45, 0.27, 0.17))
		for x in [-5.6, 5.6]:
			_tube("steel", Vector3(x, -2.6, zz), Vector3(signf(x) * 3.8, foot + 6.0, zz), 0.25, Color(0.4, 0.24, 0.15))
	# Cross bracing between the piers, under the deck.
	for z in range(-76, 77, 8):
		_vbox("steel", Transform3D(Basis(), Vector3(0, -1.7, z)), Vector3(13.0, 0.6, 0.5), Color(0.38, 0.23, 0.15))
	# Sodium lamps along the rail.
	for z in [-60.0, -20.0, 20.0, 60.0]:
		for x in [-7.2, 7.2]:
			var at := Vector3(x, 0, z)
			_tube("steel", at, at + Vector3(0, 5.5, 0), 0.08, Color(0.3, 0.28, 0.26))
			_tube("steel", at + Vector3(0, 5.5, 0), at + Vector3(-signf(x) * 1.6, 5.7, 0), 0.06, Color(0.3, 0.28, 0.26))
			_vbox("glow", Transform3D(Basis(), at + Vector3(-signf(x) * 1.6, 5.55, 0)), Vector3(0.7, 0.12, 0.35), SODIUM)
	_light(Vector3(0, 6.0, -40), SODIUM, 34.0, 1.1)
	_light(Vector3(0, 6.0, 40), SODIUM, 34.0, 1.1)
	# The graph: the deck, from road to road.
	_ns("br_0", Vector3(0, 0.2, 0))
	_vnodes["vbr_0"] = Vector3(0, 0, 0)

static func _ground_strip(a: Vector3, b: Vector3, mat: String, col: Color) -> void:
	var nz := maxi(1, ceili(absf(b.z - a.z) / 8.0))
	var nx := maxi(1, ceili(absf(b.x - a.x) / 8.0))
	for i in nx:
		for j in nz:
			var p0 := Vector3(lerpf(a.x, b.x, float(i) / nx), a.y, lerpf(a.z, b.z, float(j) / nz))
			var p1 := Vector3(lerpf(a.x, b.x, float(i + 1) / nx), a.y, lerpf(a.z, b.z, float(j + 1) / nz))
			var c := col * (0.92 + _noise.get_noise_2d(p0.x * 2.0, p0.z * 2.0) * 0.12)
			c.a = 1.0
			_quad(_tool(mat, (p0 + p1) * 0.5), Vector3(p0.x, a.y + 0.01, p0.z), Vector3(p1.x, a.y + 0.01, p0.z), Vector3(p1.x, a.y + 0.01, p1.z), Vector3(p0.x, a.y + 0.01, p1.z), Vector3.UP, c)

# The conveyor gantry, east-west at +7 between the crusher plant and the screen house: a walkway
# beside the belt inside a through truss, on trestles on the terrace lips. Infantry only (both ends
# are inside buildings with gated doors). Its bottom chords are grapple targets.
static func _gantry() -> void:
	var g := "Gantry"
	var y := 7.0
	var x0 := 114.0
	_solid(g, Vector3(-x0, y - 0.4, -2), Vector3(x0, y, 2))
	_ground_strip(Vector3(-x0, y, -0.8), Vector3(x0, y, 2), "steel", Color(0.5, 0.48, 0.45))
	# The belt: a waist-high box on the north side, rollers, and ore on it.
	_solid(g, Vector3(-x0, y, -2), Vector3(x0, y + 0.55, -0.8), "steel", Color(0.28, 0.27, 0.26))
	_vbox("dark", Transform3D(Basis(), Vector3(0, y + 0.6, -1.4)), Vector3(x0 * 2.0, 0.08, 1.0), Color(0.12, 0.11, 0.1))
	for i in 60:
		var x := -x0 + 4.0 + i * 3.8
		_vbox("rock", Transform3D(Basis(Vector3.UP, i * 1.3), Vector3(x, y + 0.75, -1.4)), Vector3(0.7, 0.3, 0.6), Color(0.7, 0.6, 0.48))
	# Truss sides (looks only) and the rails (solid).
	for z in [-2.0, 2.0]:
		_rail(g, Vector3(-x0, y, z), Vector3(x0, y, z), Color(0.78, 0.52, 0.18))
		_tube("steel", Vector3(-x0, y + 3.2, z), Vector3(x0, y + 3.2, z), 0.14, Color(0.5, 0.3, 0.17))
		var x := -x0
		var up := true
		while x < x0 - 0.1:
			var nx := minf(x + 4.0, x0)
			_tube("steel", Vector3(x, y + (0.0 if up else 3.2), z), Vector3(nx, y + (3.2 if up else 0.0), z), 0.08, Color(0.5, 0.3, 0.17))
			_tube("steel", Vector3(x, y, z), Vector3(x, y + 3.2, z), 0.07, Color(0.45, 0.28, 0.16))
			up = not up
			x = nx
	for i in 57:
		var x := -x0 + 2.0 + i * 4.0
		_tube("steel", Vector3(x, y + 3.2, -2), Vector3(x, y + 3.2, 2), 0.06, Color(0.45, 0.28, 0.16))
	# Bottom chords: hookable, on the grapple layer only.
	for z in [-2.2, 2.2]:
		var x := -x0 + 6.0
		while x < x0 - 6.0:
			var body := Builder.add_grapple_box(_root, "GantryChord", Vector3(x + 5.0, y - 0.75, z), Vector3(10.0, 0.5, 0.5), Builder.dress_material("rust"))
			body.get_child(0).visible = false
			_vbox("steel", Transform3D(Basis(), Vector3(x + 5.0, y - 0.75, z)), Vector3(10.0, 0.5, 0.5), Color(0.42, 0.24, 0.14))
			x += 12.0
	# Trestles: on bench 1, on the bench 1 lip, and on the bench 2 lip.
	for spec in [[104.0, B1], [84.6, B1], [60.6, B2]]:
		for sgn: float in [-1.0, 1.0]:
			var x: float = spec[0] * sgn
			var foot: float = spec[1]
			for z in [-2.9, 2.9]:
				_solid(g, Vector3(x - 0.4, foot, z - 0.4), Vector3(x + 0.4, y - 0.4, z + 0.4), "steel", Color(0.45, 0.28, 0.17))
			for k in int((y - foot) / 4.0):
				var yy := foot + 2.0 + k * 4.0
				_tube("steel", Vector3(x, yy, -2.9), Vector3(x, yy + 4.0, 2.9), 0.08, Color(0.42, 0.26, 0.16))
				_tube("steel", Vector3(x, yy, 2.9), Vector3(x, yy + 4.0, -2.9), 0.08, Color(0.42, 0.26, 0.16))
			_vbox("steel", Transform3D(Basis(), Vector3(x, y - 0.6, 0)), Vector3(1.0, 0.5, 6.6), Color(0.45, 0.28, 0.17))
	# Amber walkway lights under the top chord.
	for i in 12:
		var x := -100.0 + i * 18.2
		_vbox("glow", Transform3D(Basis(), Vector3(x, y + 3.0, 1.9)), Vector3(0.6, 0.12, 0.12), Color(1.0, 0.55, 0.2))
	_ns("gt_0", Vector3(0, y + 0.2, 0.6))

# The cable crane: a track cable between the two crane towers (NE and SW, built with each half),
# sagging over the middle, with a trolley and a skip bucket hung at the centre. The bucket and the
# trolley are grapple targets.
static func _cable() -> void:
	var a := Vector3(176, 38.5, -138)
	var b := Vector3(-176, 38.5, 138)
	var last := a
	for i in range(1, 25):
		var t := i / 24.0
		var p := a.lerp(b, t) - Vector3(0, 15.0 * 4.0 * t * (1.0 - t), 0)
		_tube("dark", last, p, 0.09, Color(0.08, 0.07, 0.07), 5)
		_tube("dark", last + Vector3(0, -0.5, 0), p + Vector3(0, -0.5, 0), 0.05, Color(0.08, 0.07, 0.07), 4)
		last = p
	var mid := Vector3(0, 38.5 - 15.0, 0)
	var trolley := Builder.add_grapple_box(_root, "CraneTrolley", mid + Vector3(0, -0.6, 0), Vector3(3.0, 1.2, 1.6), Builder.dress_material("rust"))
	trolley.get_child(0).visible = false
	_vbox("steel", Transform3D(Basis(), mid + Vector3(0, -0.6, 0)), Vector3(3.0, 1.2, 1.6), Color(0.85, 0.55, 0.12))
	var bucket_at := mid + Vector3(0, -6.5, 0)
	for x in [-1.2, 1.2]:
		_tube("dark", mid + Vector3(x, -1.2, 0), bucket_at + Vector3(x * 1.4, 1.6, 0), 0.05, Color(0.08, 0.07, 0.07), 4)
	var bucket := Builder.add_grapple_box(_root, "SkipBucket", bucket_at, Vector3(4.2, 2.8, 3.4), Builder.dress_material("rust"))
	bucket.get_child(0).visible = false
	_vbox("steel", Transform3D(Basis(), bucket_at), Vector3(4.2, 2.8, 3.4), Color(0.5, 0.28, 0.14))
	_vbox("hazard", Transform3D(Basis(), bucket_at + Vector3(0, 1.3, 0)), Vector3(4.3, 0.3, 3.5), Color.WHITE)
	_vbox("glow", Transform3D(Basis(), mid + Vector3(0, -1.25, 0)), Vector3(0.4, 0.15, 0.4), Color(1.0, 0.15, 0.05))

# The flooded middle of the floor: still, dark water half a metre deep over the floor.
static func _floor_water() -> void:
	var t := _tool("water", Vector3.ZERO)
	var y := FLOOR + 0.45
	var lo := Vector2(-34, -20)
	var hi := Vector2(34, 20)
	for i in 8:
		for j in 4:
			var ax := lerpf(lo.x, hi.x, i / 8.0)
			var bx := lerpf(lo.x, hi.x, (i + 1) / 8.0)
			var az := lerpf(lo.y, hi.y, j / 4.0)
			var bz := lerpf(lo.y, hi.y, (j + 1) / 4.0)
			_quad(t, Vector3(ax, y, az), Vector3(bx, y, az), Vector3(bx, y, bz), Vector3(ax, y, bz), Vector3.UP, Color.WHITE)
	# A dark tide line on the floor round it.
	for z in [lo.y, hi.y]:
		_vbox("dark", Transform3D(Basis(), Vector3(0, FLOOR + 0.02, z)), Vector3(68.6, 0.04, 0.6), Color(0.2, 0.18, 0.15))
	for x in [lo.x, hi.x]:
		_vbox("dark", Transform3D(Basis(), Vector3(x, FLOOR + 0.02, 0)), Vector3(0.6, 0.04, 40.6), Color(0.2, 0.18, 0.15))
	# Floor-level glow off the pumps.
	_light(Vector3(0, FLOOR + 3.0, 0), Color(0.55, 0.85, 0.75), 30.0, 0.7)

# ------------------------------------------------------------------ one half: the base plateau

static func _plateau() -> void:
	var g := "Plateau_" + _tag
	# The mass, around the motor pool: chamber x[-170,-130] z[-130,-94], tunnel E x[-130,-118]
	# z[-118,-102], tunnel S x[-158,-142] z[-94,-88], all 7 m high, and the stair slot through the roof.
	_B(g, -196, 0, -158, -170, TOP, -88)
	_B(g, -170, 0, -158, -118, TOP, -130)
	_B(g, -130, 0, -130, -118, TOP, -118)
	_B(g, -130, 0, -102, -118, TOP, -88)
	_B(g, -142, 0, -94, -130, TOP, -88)
	_B(g, -170, 0, -94, -158, TOP, -88)
	_B(g, -166, 7, -130, -130, TOP, -94)
	_B(g, -170, 7, -104, -166, TOP, -94)
	_B(g, -130, 7, -118, -118, TOP, -102)
	_B(g, -158, 7, -94, -142, TOP, -88)
	# Its top.
	_G(-196, -158, -170, -88, TOP)
	_G(-170, -158, -166, -130, TOP)
	_G(-170, -104, -166, -88, TOP)
	_G(-166, -158, -118, -88, TOP)
	# Its faces: the east and south faces outside, the motor pool inside.
	var f := func(x0: float, z0: float, x1: float, z1: float, y0: float, y1: float, ox: float, oz: float) -> void:
		_cliff(_p(x0, 0, z0), _p(x1, 0, z1), y0, y1, _pv(Vector3(ox, 0, oz)))
	f.call(-118, -158, -118, -118, 0.0, TOP, 1, 0)
	f.call(-118, -118, -118, -102, 7.0, TOP, 1, 0)
	f.call(-118, -102, -118, -88, 0.0, TOP, 1, 0)
	f.call(-118, -88, -142, -88, 0.0, TOP, 0, 1)
	f.call(-142, -88, -158, -88, 7.0, TOP, 0, 1)
	f.call(-158, -88, -196, -88, 0.0, TOP, 0, 1)
	f.call(-170, -130, -130, -130, 0.0, 7.0, 0, 1)
	f.call(-130, -94, -142, -94, 0.0, 7.0, 0, -1)
	f.call(-158, -94, -170, -94, 0.0, 7.0, 0, -1)
	f.call(-170, -94, -170, -130, 0.0, 7.0, 1, 0)
	f.call(-130, -130, -130, -118, 0.0, 7.0, -1, 0)
	f.call(-130, -102, -130, -94, 0.0, 7.0, -1, 0)
	f.call(-118, -118, -130, -118, 0.0, 7.0, 0, 1)
	f.call(-130, -102, -118, -102, 0.0, 7.0, 0, -1)
	f.call(-158, -88, -158, -94, 0.0, 7.0, 1, 0)
	f.call(-142, -94, -142, -88, 0.0, 7.0, -1, 0)
	f.call(-170, -104, -170, -130, 7.0, TOP, 1, 0)
	f.call(-166, -130, -166, -104, 7.0, TOP, -1, 0)
	f.call(-166, -104, -170, -104, 7.0, TOP, 0, -1)
	_ceiling(-166, -130, -130, -94, 7.0, Color(0.34, 0.32, 0.3))
	_ceiling(-170, -104, -166, -94, 7.0, Color(0.34, 0.32, 0.3))
	_ceiling(-130, -118, -118, -102, 7.0, Color(0.34, 0.32, 0.3))
	_ceiling(-158, -94, -142, -88, 7.0, Color(0.34, 0.32, 0.3))
	# Steel sets in the tunnels and the chamber, with sodium tubes.
	for x in [-127.0, -122.0]:
		_D("steel", x, 6.6, -110, 0.5, 0.6, 16, Color(0.42, 0.26, 0.15))
		for z in [-117.6, -102.4]:
			_D("steel", x, 3.4, z, 0.5, 6.8, 0.5, Color(0.42, 0.26, 0.15))
	for z in [-120.0, -110.0, -100.0]:
		_D("steel", -150, 6.6, z, 40, 0.5, 0.5, Color(0.42, 0.26, 0.15))
		for x in [-160.0, -140.0]:
			_D("glow", x, 6.3, z, 4.0, 0.12, 0.25, SODIUM)
	_light(_p(-150, 5.0, -112), SODIUM, 26.0, 1.4)
	_light(_p(-124, 5.0, -110), SODIUM, 14.0, 0.9)
	# The parking bays: painted lines and a wall of tool lockers.
	for i in 4:
		_D("hazard", -163 + i * 10, 0.02, -126.5, 0.25, 0.02, 7.0, Color.WHITE)
	_D("steel", -150, 1.2, -129.4, 30, 2.4, 1.0, Color(0.32, 0.38, 0.36))
	for i in 10:
		_D("glow", -164 + i * 3.0, 2.2, -128.85, 0.25, 0.12, 0.04, Color(0.4, 1.0, 0.5) if i % 3 else Color(1.0, 0.3, 0.1))
	# The stair down through the rock into the chamber, along its west wall.
	_W(g, -168, 0, -105, -168, TOP, -130, GATE_W, "concrete", Color(0.66, 0.64, 0.6), true, true)
	var gate := _gate_flight(g, _p(-168, 0, -105), _p(-168, TOP, -130))
	for x in [-170.0, -166.0]:
		_R(g, x, TOP, -104, x, -130)
	_R(g, -170, TOP, -104, -166, -104)
	# The two flights up from the rim on the south face, and their gates.
	_W(g, -187.5, 0, -63, -187.5, TOP, -88, GATE_W, "concrete", Color(0.66, 0.64, 0.6), true, true)
	_W(g, -135.5, 0, -63, -135.5, TOP, -88, GATE_W, "concrete", Color(0.66, 0.64, 0.6), true, true)
	var g1 := _gate_flight(g, _p(-187.5, 0, -63), _p(-187.5, TOP, -88))
	var g2 := _gate_flight(g, _p(-135.5, 0, -63), _p(-135.5, TOP, -88))
	# The corner flight: down the east face to the rim by the pit's corner - the quick way to the fight.
	_W(g, -93, 0, -92, -118, TOP, -92, GATE_W, "concrete", Color(0.66, 0.64, 0.6), true, true)
	var g3 := _gate_flight(g, _p(-93, 0, -92), _p(-118, TOP, -92))
	# Parapets on the edges, gaps for the flights.
	var parapet := func(x0: float, z0: float, x1: float, z1: float) -> void:
		_B(g, x0, TOP, z0, x1, TOP + 1.1, z1, "concrete", Color(0.6, 0.58, 0.54))
	parapet.call(-118.6, -156, -118, -94.2)
	parapet.call(-194, -88.6, -189.8, -88)
	parapet.call(-185.2, -88.6, -137.8, -88)
	parapet.call(-133.2, -88.6, -118, -88)
	# The base: a guard house you can go into, sandbag cover, a radio mast and floodlights.
	_hut(g, -186, -150, 8.0, 7.0)
	for spot in [Vector3(-150, 0, -118), Vector3(-140, 0, -101), Vector3(-176, 0, -108), Vector3(-162, 0, -151)]:
		_sandbags(g, spot.x, TOP, spot.z, 4.2, 0.0)
	_B(g, -127.5, TOP, -136, -126, TOP + 1.3, -128, "concrete", Color(0.55, 0.53, 0.5))
	var mast := _p(-192, TOP, -96)
	_tube("steel", mast, mast + Vector3.UP * 22.0, 0.18, Color(0.6, 0.2, 0.15), 6)
	for k in 5:
		var y := 3.0 + k * 4.0
		_tube("steel", mast + Vector3(-1.2, y, 0), mast + Vector3(1.2, y + 2.0, 0), 0.05, Color(0.75, 0.75, 0.72), 4)
	_vbox("glow", Transform3D(Basis(), mast + Vector3.UP * 22.3), Vector3(0.5, 0.5, 0.5), Color(1.0, 0.12, 0.05))
	_lamp_mast(-121, TOP, -122, 9.0, 3, true)
	_lamp_mast(-190, TOP, -155, 9.0, 2, false)
	_light(_p(-160, TOP + 6.0, -100), SODIUM, 30.0, 1.0)

	# Vehicles: one car and two bikes in the motor pool, nosed at the south tunnel.
	var yaw := PI if _s > 0.0 else 0.0
	_vspawns.append({"kind": "car", "pos": _p(-150, 0, -124), "yaw": yaw})
	_vspawns.append({"kind": "bike", "pos": _p(-139, 0, -123), "yaw": yaw})
	_vspawns.append({"kind": "bike", "pos": _p(-161, 0, -123), "yaw": yaw})
	_vn("gar_n", -150, 0, -122)
	_vn("gar", -150, 0, -111)
	_vn("tE_in", -124, 0, -110)
	_vn("tE", -106, 0, -110)
	_vn("tS_in", -150, 0, -91)
	_vn("tS", -150, 0, -74)
	_vchain(["gar_n", "gar", "tE_in", "tE"])
	_vchain(["gar", "tS_in", "tS"])

	# Spawns, behind the parapets.
	_spawn(true, -125, TOP + 1.0, -101)
	_spawn(true, -148, TOP + 1.0, -142)
	_spawn(true, -176, TOP + 1.0, -124)

	# The route graph: the top, the flights, the stair, the motor pool.
	_n("pl_c", -150, TOP + 0.2, -146)
	_n("pl_ne", -124, TOP + 0.2, -146)
	_n("pl_e", -124, TOP + 0.2, -112)
	_n("pl_se", -125, TOP + 0.2, -95)
	_n("pl_r2a", -135.5, TOP + 0.2, -92.5)
	_n("pl_r2t", -135.5, TOP + 0.2, -88)
	_n("pl_w", -182, TOP + 0.2, -128)
	_n("pl_sw", -182, TOP + 0.2, -97)
	_n("pl_r1a", -187.5, TOP + 0.2, -92.5)
	_n("pl_r1t", -187.5, TOP + 0.2, -88)
	_n("pl_sta", -168, TOP + 0.2, -134)
	_n("pl_stt", -168, TOP + 0.2, -130)
	_chain(["pl_c", "pl_ne", "pl_e", "pl_se", "pl_r2a", "pl_r2t"])
	_chain(["pl_c", "pl_w", "pl_sw", "pl_r1a", "pl_r1t"])
	_chain(["pl_c", "pl_sta", "pl_stt"])
	_e("pl_sw", "pl_se")
	_flight_nodes("r2", _p(-135.5, 0, -63), _p(-135.5, TOP, -88), g2, "pl_r2t", "r_r2", [1.0, -1.0])
	_flight_nodes("r1", _p(-187.5, 0, -63), _p(-187.5, TOP, -88), g1, "pl_r1t", "r_r1", [1.0, -1.0])
	_n("pl_ft", -118.3, TOP + 0.2, -92)
	_e("pl_se", "pl_ft")
	_flight_nodes("r3", _p(-93, 0, -92), _p(-118, TOP, -92), g3, "pl_ft", "r_pit1", [1.0, -1.0])
	_flight_nodes("st", _p(-168, 0, -105), _p(-168, TOP, -130), gate, "pl_stt", "ch_st", [1.0])
	_n("ch_c", -150, 0.2, -111)
	_n("ch_e", -124, 0.2, -110)
	_n("ch_s", -150, 0.2, -91)
	_n("r_tE", -106, 0.2, -110)
	_n("r_tS", -150, 0.2, -76)
	_n("ch_st", -168, 0.2, -97)
	_chain(["ch_st", "ch_c", "ch_e", "r_tE"])
	_chain(["ch_c", "ch_s", "r_tS"])
	_n("r_r1", -187.5, 0.2, -56)
	_n("r_r2", -135.5, 0.2, -56)
	_chain(["r_r1", "r_r2", "r_tS"])

	_pick("health", -150, TOP + 0.8, -138)
	_pick("shotgun", -150, 0.8, -100)
	_pick("laser", -124, TOP + 0.8, -136)
	_spot(-160, 0.7, -104)

# Graph nodes for a gated flight: outside the gate, its two openings, the foot, then the landing node
# (already made) - `low` is the node on the ground side, made here.
static func _flight_nodes(id: String, entry: Vector3, landing: Vector3, gate: Array, top_id: String, low_id: String, sides: Array = []) -> void:
	var d := Vector3(landing.x - entry.x, 0, landing.z - entry.z).normalized()
	_side_nodes(id, gate, entry, landing, sides, id + "_o")
	_nodes[_name(id + "_f")] = entry + Vector3.UP * 0.2
	_nodes[_name(id + "_g2")] = gate[1] + Vector3.UP * 0.0
	_nodes[_name(id + "_g1")] = gate[0] + Vector3.UP * 0.0
	_nodes[_name(id + "_o")] = gate[2]
	_e(top_id, id + "_f")
	_e(id + "_f", id + "_g2")
	_e(id + "_g2", id + "_g1")
	_e(id + "_g1", id + "_o")
	_e(id + "_o", low_id)

# Nodes beside a gated flight, on the sides that are open: a bot that ends up beside the gate or the
# flight is then nearest a node it can walk from, not a gate opening on the far side of a cheek wall.
static func _side_nodes(id: String, gate: Array, entry: Vector3, landing: Vector3, sides: Array, o_id: String) -> void:
	var d := Vector3(landing.x - entry.x, 0, landing.z - entry.z)
	var run := d.length()
	d = d / run
	var lat := d.cross(Vector3.UP).normalized()
	var c: Vector3 = gate[2] + d * 3.0
	for v: float in sides:
		var tag := id + ("_sp" if v > 0.0 else "_sm")
		_nodes[_name(tag + "a")] = Vector3(c.x, entry.y + 0.2, c.z) - d * 3.0 + lat * v * 4.2
		_nodes[_name(tag + "c")] = Vector3(c.x, entry.y + 0.2, c.z) + d * 1.0 + lat * v * 3.4
		_nodes[_name(tag + "b")] = entry + Vector3.UP * 0.2 + d * (run * 0.45) + lat * v * 4.2
		_chain([o_id, tag + "a", tag + "c", tag + "b"])

static func _hut(g: String, x: float, z: float, w: float, d: float) -> void:
	# A block house: four walls with a door on the side towards the plateau middle, and a roof.
	var y := TOP
	var h := 3.2
	var col := Color(0.58, 0.56, 0.52)
	_B(g, x - w * 0.5, y, z - d * 0.5, x + w * 0.5, y + h, z - d * 0.5 + 0.4, "concrete", col)
	_B(g, x - w * 0.5, y, z - d * 0.5, x - w * 0.5 + 0.4, y + h, z + d * 0.5, "concrete", col)
	_B(g, x + w * 0.5 - 0.4, y, z - d * 0.5, x + w * 0.5, y + h, z + d * 0.5, "concrete", col)
	_B(g, x - w * 0.5, y, z + d * 0.5 - 0.4, x - 0.9, y + h, z + d * 0.5, "concrete", col)
	_B(g, x + 0.9, y, z + d * 0.5 - 0.4, x + w * 0.5, y + h, z + d * 0.5, "concrete", col)
	_B(g, x - 0.9, y + 2.3, z + d * 0.5 - 0.4, x + 0.9, y + h, z + d * 0.5, "concrete", col)
	_B(g, x - w * 0.5 - 0.3, y + h, z - d * 0.5 - 0.3, x + w * 0.5 + 0.3, y + h + 0.3, z + d * 0.5 + 0.3, "concrete", col.darkened(0.2))
	_D("glow", x + w * 0.5 + 0.02, y + 2.0, z, 0.06, 0.5, 1.6, Color(1.0, 0.7, 0.35))
	_D("glow", x, y + 2.95, z, 1.2, 0.08, 0.4, Color(1.0, 0.8, 0.5))

static func _sandbags(g: String, x: float, y: float, z: float, length: float, yaw: float) -> void:
	var at := _p(x, y, z)
	var axis := Vector3(cos(yaw), 0, -sin(yaw))
	_solid(g, at - axis * length * 0.5 + Vector3(-0.6, 0, -0.6), at + axis * length * 0.5 + Vector3(0.6, 1.2, 0.6))
	var count := int(length / 0.8)
	for row in 3:
		for i in count:
			var p := at + axis * ((i - (count - 1) * 0.5) * 0.8 + (0.4 if row % 2 else 0.0)) + Vector3.UP * (0.2 + row * 0.38)
			_vbox("ground", Transform3D(Basis(Vector3.UP, yaw + _rng.randf_range(-0.1, 0.1)), p), Vector3(0.78, 0.36, 1.1), Color(0.55, 0.5, 0.38))

# ------------------------------------------------------------------ one half: haul roads

# Rim -> bench 1 on the north wall, bench 1 -> bench 2 in the north-east corner, bench 2 -> floor in
# the north-west corner (and the same turned round): each a notch of the upper level and a 12 m road
# at 14 degrees down the wall.
static func _haul_roads() -> void:
	var g := "Haul_" + _tag
	var road := Color(0.86, 0.78, 0.66)
	# H1: rim -> bench 1.
	_B(g, -66, DEEP, -80, -40, RIM, -68)
	_G(-66, -80, -40, -68, RIM)
	_cliff(_p(-66, 0, -68), _p(-40, 0, -68), B1, RIM, _pv(Vector3.BACK))
	_cliff(_p(-66, 0, -80), _p(-66, 0, -68), B1, RIM, _pv(Vector3.LEFT))
	_W(g, -12, B1, -74, -40, RIM, -74, 12.0, "ground", road)
	# H2: bench 1 -> bench 2.
	_B(g, 72, DEEP, -56, 84, B1, -34)
	_G(72, -56, 84, -34, B1)
	_cliff(_p(72, 0, -56), _p(72, 0, -34), B2, B1, _pv(Vector3.LEFT))
	_W(g, 78, B2, -6, 78, B1, -34, 12.0, "ground", road)
	# H3: bench 2 -> floor.
	_B(g, -60, DEEP, -34, -36, B2, -22)
	_G(-60, -34, -36, -22, B2)
	_cliff(_p(-60, 0, -22), _p(-36, 0, -22), FLOOR, B2, _pv(Vector3.BACK))
	_W(g, -8, FLOOR, -28, -36, B2, -28, 12.0, "ground", road)
	# Chevron boards at the tops.
	for spot in [[-41.0, RIM, -67.6, 0.0], [72.4, B1, -35.0, PI * 0.5], [-37.0, B2, -21.6, 0.0]]:
		_D("hazard", spot[0], spot[1] + 1.2, spot[2], 2.4, 0.8, 0.12, Color.WHITE, spot[3])
		_D("steel", spot[0], spot[1] + 0.4, spot[2], 0.15, 0.8, 0.15, Color(0.3, 0.3, 0.3), spot[3])

	_vn("h1a", -58, 0, -92)
	_vn("h1n", -53, 0, -74)
	_vn("h1t", -40, 0, -74)
	_vn("h1b", -12, B1, -74)
	_vchain(["h1a", "h1n", "h1t", "h1b"])
	_vn("h2n", 78, B1, -48)
	_vn("h2t", 78, B1, -34)
	_vn("h2b", 78, B2, -6)
	_vchain(["h2n", "h2t", "h2b"])
	_vn("h3n", -48, B2, -28)
	_vn("h3t", -36, B2, -28)
	_vn("h3b", -8, FLOOR, -28)
	_vchain(["h3n", "h3t", "h3b"])

	_n("h1a", -58, 0.2, -92)
	_n("h1n", -53, 0.2, -74)
	_n("h1t", -40, 0.2, -74)
	_n("h1b", -12, B1 + 0.2, -74)
	_chain(["h1a", "h1n", "h1t", "h1b"])
	_n("h2n", 78, B1 + 0.2, -48)
	_n("h2t", 78, B1 + 0.2, -34)
	_n("h2b", 78, B2 + 0.2, -6)
	_chain(["h2n", "h2t", "h2b"])
	_n("h3n", -48, B2 + 0.2, -28)
	_n("h3t", -36, B2 + 0.2, -28)
	_n("h3b", -8, FLOOR + 0.2, -28)
	_chain(["h3n", "h3t", "h3b"])

# ------------------------------------------------------------------ one half: rock-cut stairs

# Infantry stairs at the north-west corners of the terraces: each lands on a little notch of the
# level above, runs down along the wall, and has a gate at its foot.
static func _rock_stairs() -> void:
	var g := "Stairs_" + _tag
	var stone := Color(0.74, 0.70, 0.62)
	# S1 rim -> bench 1, along the north wall, landing on a notch in the corner.
	_B(g, -110, DEEP, -80, -106, RIM, -76)
	_G(-110, -80, -106, -76, RIM)
	_cliff(_p(-110, 0, -76), _p(-106, 0, -76), B1, RIM, _pv(Vector3.BACK))
	_W(g, -89, B1, -78, -106, RIM, -78, GATE_W, "concrete", stone, true, true)
	var s1 := _gate_flight(g, _p(-89, B1, -78), _p(-106, RIM, -78))
	# S2 bench 1 -> bench 2, along the north wall of bench 2.
	_B(g, -84, DEEP, -56, -80, B1, -52)
	_G(-84, -56, -80, -52, B1)
	_cliff(_p(-84, 0, -52), _p(-80, 0, -52), B2, B1, _pv(Vector3.BACK))
	_W(g, -63, B2, -54, -80, B1, -54, GATE_W, "concrete", stone, true, true)
	var s2 := _gate_flight(g, _p(-63, B2, -54), _p(-80, B1, -54))
	# S3 bench 2 -> floor, along the west wall of the floor.
	_B(g, -60, DEEP, -22, -56, B2, -18)
	_G(-60, -22, -56, -18, B2)
	_cliff(_p(-56, 0, -22), _p(-56, 0, -18), FLOOR, B2, _pv(Vector3.RIGHT))
	_W(g, -58, FLOOR, -1, -58, B2, -18, GATE_W, "concrete", stone, true, true)
	var s3 := _gate_flight(g, _p(-58, FLOOR, -1), _p(-58, B2, -18))
	# Hand chains along the open side.
	_n("s1a", -108, 0.2, -86)
	_n("s1t", -106, 0.2, -78)
	_e("s1a", "s1t")
	_n("b1_s1", -84, B1 + 0.2, -73)
	_flight_nodes("s1", _p(-89, B1, -78), _p(-106, RIM, -78), s1, "s1t", "b1_s1", [-1.0])
	_n("b1_s2", -82, B1 + 0.2, -61)
	_n("s2t", -80, B1 + 0.2, -54)
	_e("b1_s2", "s2t")
	_n("b2_s2", -58, B2 + 0.2, -48)
	_flight_nodes("s2", _p(-63, B2, -54), _p(-80, B1, -54), s2, "s2t", "b2_s2", [-1.0])
	_n("b2_s3", -66, B2 + 0.2, -20)
	_n("s3t", -58, B2 + 0.2, -18)
	_e("b2_s3", "s3t")
	_n("f_s3", -54, FLOOR + 0.2, 6)
	_flight_nodes("s3", _p(-58, FLOOR, -1), _p(-58, B2, -18), s3, "s3t", "f_s3", [1.0])

# ------------------------------------------------------------------ one half: plant / screen house

# The crusher plant (half a, east rim) and the screen house (half b, west rim): the same three-storey
# shell - a ground floor round the crusher, an upper floor at +7 that opens onto the gantry, and a
# roof at +14 with a head house - with gated doors.
static func _plant() -> void:
	var g := "Plant_" + _tag
	var x0 := 114.0
	var x1 := 140.0
	var z0 := -20.0
	var z1 := 20.0
	var wall := Color(0.62, 0.5, 0.4) if _s > 0.0 else Color(0.5, 0.55, 0.58)
	var trim := Color(0.85, 0.62, 0.2)
	# Walls with openings: doors (3.2 m, gated inside), windows, the gantry door at +7.
	var wl := func(axis: String, f0: float, f1: float, s0: float, s1: float, openings: Array) -> void:
		var spans: Array = []
		var y0 := 0.0
		var y1 := 14.0
		var lo := s0
		for o in openings:
			if o.lo > lo:
				spans.append([lo, o.lo, y0, y1])
			if o.get("sill", 0.0) > y0:
				spans.append([o.lo, o.hi, y0, o.sill])
			if o.top < y1:
				spans.append([o.lo, o.hi, o.top, y1])
			lo = o.hi
		if lo < s1:
			spans.append([lo, s1, y0, y1])
		for sp in spans:
			if axis == "x":
				_B(g, f0, sp[2], sp[0], f1, sp[3], sp[1], "sheet", wall)
			else:
				_B(g, sp[0], sp[2], f0, sp[1], sp[3], f1, "sheet", wall)
	wl.call("x", x0, x0 + 0.6, z0, z1, [
		{"lo": -14.0, "hi": -10.0, "sill": 8.6, "top": 11.0},
		{"lo": -2.0, "hi": 2.0, "sill": 7.0, "top": 10.0},
		{"lo": 3.4, "hi": 6.6, "top": 3.0},
		{"lo": 10.0, "hi": 14.0, "sill": 8.6, "top": 11.0}])
	wl.call("x", x1 - 0.6, x1, z0, z1, [
		{"lo": -11.6, "hi": -8.4, "top": 3.0},
		{"lo": -4.0, "hi": 4.0, "sill": 8.6, "top": 11.0},
		{"lo": 8.4, "hi": 11.6, "top": 3.0}])
	wl.call("z", z0, z0 + 0.6, x0, x1, [{"lo": 120.0, "hi": 126.0, "sill": 8.6, "top": 11.0}])
	wl.call("z", z1 - 0.6, z1, x0, x1, [{"lo": 124.0, "hi": 132.0, "sill": 2.0, "top": 4.5}])
	# Floors and roof.
	_B(g, x0 + 0.6, 6.6, -15, x1 - 0.6, 7.0, z1 - 0.6, "concrete", Color(0.55, 0.53, 0.5))
	_B(g, 136, 6.6, z0 + 0.6, x1 - 0.6, 7.0, -15, "concrete", Color(0.55, 0.53, 0.5))
	_B(g, x0, 13.6, z0, x1, 14.0, 15, "concrete", Color(0.5, 0.48, 0.45))
	_B(g, x0, 13.6, 15, 118, 14.0, z1, "concrete", Color(0.5, 0.48, 0.45))
	# Ramps inside: up the north wall to the upper floor, up the south wall to the roof.
	_W(g, 118, 0, -17, 136, 7.0, -17, 4.0, "steel", Color(0.5, 0.48, 0.44))
	_W(g, 136, 7.0, 17, 118, 14.0, 17, 4.0, "steel", Color(0.5, 0.48, 0.44))
	_R(g, 118, 7.0, -15, 136, -15)
	_R(g, 118, 14.0, 15, 140, 15)
	# Ground floor: the crusher (cover), its feed chute, and walkway lamps.
	_B(g, 123, 0, -6, 131, 5.0, 6, "steel", Color(0.45, 0.3, 0.2) if _s > 0.0 else Color(0.28, 0.36, 0.4))
	_D("steel", 127, 6.0, 0, 6.0, 2.0, 8.0, Color(0.4, 0.26, 0.17), 0.0, Vector3(0.25, 0, 0))
	_D("hazard", 127, 5.05, -6.05, 8.1, 0.3, 0.12, Color.WHITE)
	_B(g, 135.6, 0, -3, 137.6, 2.2, 3, "steel", Color(0.3, 0.33, 0.35))
	_B(g, 117, 0, 9, 120, 1.4, 15, "steel", Color(0.35, 0.3, 0.26))
	# Drive end: the inset flywheel and jaws are mounted on the cover,
	# leaving both walkways clear. Local coordinates mirror with the plant.
	for side in [-1, 1]:
		var z: float = 6.0 * side
		_D("dark", 127, 2.6, z, 7.6, 4.3, 0.13, Color(0.12, 0.13, 0.13))
		for i in 8:
			_D("steel", 124 + 0.38 * i, 2.6, z * 1.02, 0.17, 3.8, 0.2, wall)
		var hub := _p(128.9, 2.6, z)
		var axle := _p(128.9, 2.6, z + 0.23 * side)
		_tube("steel", hub, axle, 1.85, trim, 18)
		_tube("dark", axle, axle.lerp(hub, -0.24), 1.47, Color(0.09, 0.08, 0.07), 18)
		for i in 4:
			_D("steel", 128.9, 2.6, z + 0.3 * side, 0.14, 3.1, 0.09, trim, 0, Vector3(0, 0, i * PI / 4))
		_tube("steel", hub, axle.lerp(hub, -0.9), 0.48, wall, 10)
		for x in [123.2, 130.8]:
			_D("steel", x, 2.5, z + 0.09 * side, 0.32, 5, 0.31, trim)
		for i in 4:
			_D("steel", 126, 7.44 + i * 0.36, 7 + side * 3.04, 7.5, 0.14, 0.2, wall)
	# Upper floor: screens / motor housings as cover, lit windows.
	_B(g, 122, 7.0, 4, 130, 9.0, 10, "steel", Color(0.34, 0.36, 0.38))
	_B(g, 126, 7.0, -11, 130, 8.4, -7, "steel", Color(0.4, 0.3, 0.22))
	# Roof: parapet and the head house over the belt.
	for spec in [[x0, z0, x1, z0 + 0.4], [x0, z1 - 0.4, 118, z1], [x0, z0, x0 + 0.4, z1], [x1 - 0.4, z0, x1, 15]]:
		_B(g, spec[0], 14.0, spec[1], spec[2], 15.0, spec[3], "concrete", Color(0.5, 0.48, 0.45))
	_B(g, 126, 14.0, -8, 134, 17.5, 2, "sheet", wall.darkened(0.1))
	_B(g, 125.5, 17.5, -8.5, 134.5, 17.8, 2.5, "steel", Color(0.3, 0.28, 0.26))
	_D("glow", 125.45, 16.2, -3, 0.05, 0.4, 3.0, Color(1.0, 0.7, 0.35))
	# Signs and lit windows.
	_D("glow", x0 - 0.05, 9.8, -12, 0.05, 1.6, 3.6, Color(1.0, 0.62, 0.3))
	_D("glow", x0 - 0.05, 9.8, 12, 0.05, 1.6, 3.6, Color(1.0, 0.62, 0.3))
	_D("glow", x1 + 0.05, 9.8, 0, 0.05, 1.6, 7.6, Color(1.0, 0.62, 0.3))
	_D("hazard", x1 + 0.06, 12.6, 0, 0.1, 0.5, 20, Color.WHITE)
	_light(_p(127, 4.5, -10), SODIUM, 18.0, 1.0)
	_light(_p(127, 11.5, 0), Color(1.0, 0.75, 0.5), 16.0, 0.9)
	# The ground floor under the deck: sodium tubes on the soffit, a third lamp over the south bay,
	# hazard paint round the crusher and down the bay walls, and a belt out of the crusher's mouth.
	for tz in [-12.0, -4.0, 4.0, 12.0]:
		_D("glow", 119.0, 6.52, tz, 0.35, 0.06, 5.0, Color(1.0, 0.66, 0.32))
		_D("glow", 134.0, 6.52, tz, 0.35, 0.06, 5.0, Color(1.0, 0.66, 0.32))
	_light(_p(121, 5.2, 10), SODIUM, 14.0, 1.1)
	_light(_p(133, 5.2, -2), Color(1.0, 0.7, 0.42), 12.0, 0.8)
	for hz in [-6.7, 6.7]:
		_D("hazard", 127, 0.03, hz, 9.4, 0.04, 0.5, Color.WHITE)
	_D("hazard", 122.3, 0.03, 0, 0.5, 0.04, 13.4, Color.WHITE)
	_D("hazard", 131.7, 0.03, 0, 0.5, 0.04, 13.4, Color.WHITE)
	_D("hazard", 114.62, 1.0, -8, 0.04, 0.8, 8.0, Color.WHITE)
	_D("hazard", 139.38, 1.0, 0, 0.04, 0.8, 12.0, Color.WHITE)
	_D("steel", 127, 5.4, 6.4, 2.2, 0.25, 0.8, Color(0.22, 0.2, 0.18))
	_D("dark", 127, 5.3, 6.4, 1.8, 0.1, 0.6, Color(0.12, 0.1, 0.09))
	# Pipework along the north wall over the upper floor, and a motor on the crusher.
	_D("steel", 127, 12.6, -19.1, 24.0, 0.5, 0.5, Color(0.5, 0.32, 0.18))
	_D("steel", 127, 11.8, -19.1, 24.0, 0.3, 0.3, Color(0.3, 0.42, 0.46))
	_D("steel", 124.0, 5.6, -2.0, 1.6, 1.2, 2.4, Color(0.25, 0.3, 0.32))
	var label := Label3D.new()
	label.text = "CRUSHER No.2" if _s > 0.0 else "SCREEN HOUSE"
	label.font_size = 96
	label.pixel_size = 0.03
	label.modulate = Color(1.0, 0.78, 0.4)
	label.outline_size = 0
	label.position = _p(x1 + 0.1, 12.6, 0)
	label.rotation.y = PI * 0.5 if _s > 0.0 else -PI * 0.5
	label.double_sided = false
	label.visibility_range_end = 160.0
	_root.add_child(label)
	# Outside: a hopper on the pit side, a stockpile on the south side.
	_D("steel", 116, 10.5, -17, 5.0, 4.0, 5.0, Color(0.42, 0.27, 0.17))
	_cyl("ground", _p(132, 0, 34), 7.0, 0.6, 5.0, Color(0.72, 0.62, 0.5), 14, false)
	_shape(g, _cone_shape(7.0, 5.0), Transform3D(Basis(), _p(132, 0, 34)))
	# Doors: gates just inside each doorway.
	var gw := _gate(g, Vector3(116.6, 0, 5.0), Vector3(1, 0, 0))
	var ge1 := _gate(g, Vector3(138.0, 0, -10.0), Vector3(-1, 0, 0))
	var ge2 := _gate(g, Vector3(138.0, 0, 10.0), Vector3(-1, 0, 0))

	# Spawns, weapons and pickups.
	_spawn(false, 126, 8.0, -2)
	_spot(127, 14.7, -12)
	_spot(119, 7.7, -6)
	_spot(132, 0.7, -14)
	_pick("sniper", 120, 14.8, -5)
	_pick("shotgun", 127, 0.8, 9)
	_pick("health", 136, 7.8, 0)

	# The graph: ground floor, ramps, upper floor, roof, and out onto the gantry.
	_n("p_wo", 112.2, 0.2, 5.0)
	_ns(_name("p_wg1"), gw[0])
	_ns(_name("p_wg2"), gw[1])
	_n("p0_w", 119.5, 0.2, 4.0)
	_chain(["p_wo", "p_wg1", "p_wg2", "p0_w"])
	_n("p_eo1", 143, 0.2, -10)
	_ns(_name("p_eg1a"), ge1[0])
	_ns(_name("p_eg1b"), ge1[1])
	_n("p0_e1", 134.5, 0.2, -9.0)
	_chain(["p_eo1", "p_eg1a", "p_eg1b", "p0_e1"])
	_n("p_eo2", 143, 0.2, 10)
	_ns(_name("p_eg2a"), ge2[0])
	_ns(_name("p_eg2b"), ge2[1])
	_n("p0_e2", 134.5, 0.2, 14.0)
	_chain(["p_eo2", "p_eg2a", "p_eg2b", "p0_e2"])
	_n("p0_nw", 119.5, 0.2, -10)
	_n("p0_sw", 121.5, 0.2, 17)
	_chain(["p0_w", "p0_nw"])
	_chain(["p0_w", "p0_sw", "p0_e2"])
	_e("p0_e1", "p0_e2")
	_n("p0_r1a", 116.2, 0.2, -17)
	_n("p0_r1b", 118, 0.2, -17)
	_n("p1_r1t", 136, 7.2, -17)
	_n("p1_a", 137.5, 7.2, -13)
	_chain(["p0_nw", "p0_r1a", "p0_r1b", "p1_r1t", "p1_a"])
	_n("p1_b", 132, 7.2, -2)
	_n("p1_gt", 117.5, 7.2, 0.6)
	_n("p1_c", 134, 7.2, 13)
	_n("p1_r2a", 138.5, 7.2, 17)
	_n("p1_r2b", 136, 7.2, 17)
	_n("rf_r2t", 118, 14.2, 17)
	_n("rf_a", 116, 14.2, 17)
	_n("rf_b", 116.5, 14.2, 8)
	_n("rf_c", 121, 14.2, -14)
	_n("rf_d", 137, 14.2, 8)
	_chain(["p1_a", "p1_b", "p1_gt"])
	_chain(["p1_b", "p1_c", "p1_r2a", "p1_r2b", "rf_r2t", "rf_a", "rf_b", "rf_c"])
	_e("rf_b", "rf_d")
	_n("gt_1", 108, 7.2, 0.6)
	_n("gt_2", 56, 7.2, 0.6)
	_chain(["p1_gt", "gt_1", "gt_2", "=gt_0"])

static func _cone_shape(r: float, h: float) -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	for i in 12:
		var a := TAU * i / 12.0
		pts.append(Vector3(cos(a) * r, 0, sin(a) * r))
	pts.append(Vector3(0, h, 0))
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	return s

# ------------------------------------------------------------------ one half: footbridge, knuckle

# A footbridge over the deep pit at bench 1 level, x = 40 (and -40), from the north bench to the
# south bench, gated at its north end.
static func _footbridge() -> void:
	var g := "Footbridge_" + _tag
	var x := 40.0
	_B(g, x - 1.6, B1 - 0.4, -P1.y, x + 1.6, B1, P1.y)
	var a := _p(x - 1.6, B1, -P1.y)
	var b := _p(x + 1.6, B1, P1.y)
	_ground_strip(Vector3(minf(a.x, b.x), B1, minf(a.z, b.z)), Vector3(maxf(a.x, b.x), B1, maxf(a.z, b.z)), "steel", Color(0.5, 0.47, 0.42))
	_R(g, x - 1.6, B1, -P1.y + 3.0, x - 1.6, P1.y)
	_R(g, x + 1.6, B1, -P1.y + 3.0, x + 1.6, P1.y)
	_D("steel", x, B1 - 0.8, 0, 3.4, 0.8, P1.y * 2.0, Color(0.4, 0.26, 0.16))
	for z in [-34.0, -12.0, 12.0, 34.0]:
		var foot := FLOOR
		_B(g, x - 0.8, foot, z - 0.8, x + 0.8, B1 - 0.4, z + 0.8, "concrete", Color(0.55, 0.53, 0.5))
	for z in [-44.0, -23.0, 0.0, 23.0, 44.0]:
		_D("glow", x - 1.55, B1 + 1.0, z, 0.08, 0.12, 0.5, SODIUM)
	var gate := _gate(g, Vector3(x, B1, -P1.y + 1.7), Vector3(0, 0, 1), "steel", Color(0.5, 0.45, 0.4))
	_n("fb_n", x, B1 + 0.2, -60)
	_ns(_name("fb_g1"), gate[0])
	_ns(_name("fb_g2"), gate[1])
	_n("fb_1", x, B1 + 0.2, -50)
	_n("fb_m", x, B1 + 0.2, 0)
	_n("fb_s", x, B1 + 0.2, 60)
	_chain(["fb_n", "fb_g1", "fb_g2", "fb_1", "fb_m", "fb_s"])
	_spot(x, B1 + 0.7, -8)

# A rock knuckle left standing on the floor, with a gated adit through it east-west.
static func _knuckle() -> void:
	var g := "Knuckle_" + _tag
	var x0 := 11.0
	var x1 := 25.0
	var z0 := -17.0
	var z1 := -7.0
	var ad := Vector2(-13.6, -10.4)
	var top := FLOOR + 8.0
	_B(g, x0, FLOOR, z0, x1, top, ad.x)
	_B(g, x0, FLOOR, ad.y, x1, top, z1)
	_B(g, x0, FLOOR + 4.2, ad.x, x1, top, ad.y)
	var f := func(ax: float, az: float, bx: float, bz: float, y0: float, y1: float, ox: float, oz: float) -> void:
		_cliff(_p(ax, 0, az), _p(bx, 0, bz), y0, y1, _pv(Vector3(ox, 0, oz)))
	f.call(x1, z0, x0, z0, FLOOR, top, 0, -1)
	f.call(x0, z1, x1, z1, FLOOR, top, 0, 1)
	f.call(x0, z0, x0, ad.x, FLOOR, top, -1, 0)
	f.call(x0, ad.y, x0, z1, FLOOR, top, -1, 0)
	f.call(x0, ad.x, x0, ad.y, FLOOR + 4.2, top, -1, 0)
	f.call(x1, ad.x, x1, z0, FLOOR, top, 1, 0)
	f.call(x1, z1, x1, ad.y, FLOOR, top, 1, 0)
	f.call(x1, ad.y, x1, ad.x, FLOOR + 4.2, top, 1, 0)
	f.call(x0, ad.x, x1, ad.x, FLOOR, FLOOR + 4.2, 0, 1)
	f.call(x1, ad.y, x0, ad.y, FLOOR, FLOOR + 4.2, 0, -1)
	_ceiling(x0, ad.x, x1, ad.y, FLOOR + 4.2, Color(0.3, 0.28, 0.26))
	var t0 := _p(x0, top, z0)
	var t1 := _p(x1, top, z1)
	_ground(t0.x, t0.z, t1.x, t1.z, top)
	for x in [14.0, 18.0, 22.0]:
		_D("steel", x, FLOOR + 3.9, -12, 0.3, 0.4, 3.2, Color(0.4, 0.25, 0.15))
	_D("glow", 18, FLOOR + 3.7, -12, 0.3, 0.08, 1.2, Color(0.6, 1.0, 0.8))
	var gate := _gate(g, Vector3(x0 + 1.6, FLOOR, -12), Vector3(1, 0, 0), "steel", Color(0.45, 0.4, 0.36))
	_n("k_w", 6, FLOOR + 0.2, -12)
	_ns(_name("k_g1"), gate[0])
	_ns(_name("k_g2"), gate[1])
	_n("k_m", 18, FLOOR + 0.2, -12)
	_n("k_e", 30, FLOOR + 0.2, -12)
	_chain(["k_w", "k_g1", "k_g2", "k_m", "k_e"])
	_spawn(false, 20, FLOOR + 1.0, -12)

# ------------------------------------------------------------------ one half: crane tower

static func _crane_tower() -> void:
	var g := "Crane_" + _tag
	var at := Vector3(176, 0, -138)
	var h := 38.0
	_B(g, at.x - 4, 0, at.z - 4, at.x + 4, 1.6, at.z + 4, "concrete", Color(0.58, 0.56, 0.52))
	_B(g, at.x - 1.0, 1.6, at.z - 1.0, at.x + 1.0, h, at.z + 1.0, "steel", Color(0.42, 0.3, 0.2))
	var c := _pv(at)
	for corner: Vector3 in [Vector3(-2.6, 0, -2.6), Vector3(2.6, 0, -2.6), Vector3(2.6, 0, 2.6), Vector3(-2.6, 0, 2.6)]:
		var top_corner := corner * 0.45
		_tube("steel", c + corner + Vector3.UP * 1.6, c + top_corner + Vector3.UP * h, 0.2, Color(0.85, 0.55, 0.12), 6)
	for k in 9:
		var y0 := 1.6 + k * 4.0
		var y1 := y0 + 4.0
		var s0 := lerpf(1.0, 0.45, (y0 - 1.6) / (h - 1.6)) * 2.6
		var s1 := lerpf(1.0, 0.45, (y1 - 1.6) / (h - 1.6)) * 2.6
		for side in [[Vector3(-1, 0, -1), Vector3(1, 0, -1)], [Vector3(1, 0, -1), Vector3(1, 0, 1)], [Vector3(1, 0, 1), Vector3(-1, 0, 1)], [Vector3(-1, 0, 1), Vector3(-1, 0, -1)]]:
			_tube("steel", c + side[0] * s0 + Vector3.UP * y0, c + side[1] * s1 + Vector3.UP * y1, 0.07, Color(0.8, 0.5, 0.12), 4)
			_tube("steel", c + side[0] * s1 + Vector3.UP * y1, c + side[1] * s1 + Vector3.UP * y1, 0.07, Color(0.8, 0.5, 0.12), 4)
	var head := c + Vector3.UP * h
	var house := Builder.add_grapple_box(_root, "CraneHead", head + Vector3(0, 1.4, 0), Vector3(5.0, 2.8, 4.0), Builder.dress_material("rust"))
	house.get_child(0).visible = false
	_vbox("sheet", Transform3D(Basis(), head + Vector3(0, 1.4, 0)), Vector3(5.0, 2.8, 4.0), Color(0.82, 0.55, 0.15))
	_vbox("glow", Transform3D(Basis(), head + Vector3(0, 3.0, 0)), Vector3(0.6, 0.6, 0.6), Color(1.0, 0.1, 0.05))
	_cyl("steel", head + _pv(Vector3(-2.6, 0.6, 0)), 1.2, 1.2, 0.5, Color(0.2, 0.2, 0.2), 12)
	# Guy ropes to the highwall.
	for off in [Vector3(14, 0, -18), Vector3(18, 0, 10), Vector3(-16, 0, -18)]:
		var anchor := c + _pv(off)
		anchor.x = clampf(anchor.x, -EDGE_X, EDGE_X)
		anchor.z = clampf(anchor.z, -EDGE_Z, EDGE_Z)
		_tube("dark", head + Vector3.UP * 0.5, anchor + Vector3.UP * 12.0, 0.04, Color(0.1, 0.09, 0.08), 4)
	_lamp_mast(at.x - 12.0, 0, at.z + 10.0, 12.0, 3, true)
	_n("cr", at.x - 8, 0.2, at.z + 6)
	_spawn(false, at.x - 9, 1.0, at.z + 9)
	_pick("launcher", at.x - 6, 0.8, at.z + 6)

# ------------------------------------------------------------------ one half: rim, benches, floor

static func _rim_half() -> void:
	var g := "RimProps_" + _tag
	# Vehicle lanes: the north road from the motor pool to the NE corner, the east road down to the
	# middle, and the strip between the road and the pit edge.
	_vn("rn1", -60, 0, -110)
	_vn("rnB", 0, 0, -110)
	_vn("rne", 146, 0, -106)
	_vn("re1", 150, 0, -60)
	_vn("re0", 150, 0, -20)
	_vn("rw1", -150, 0, -40)
	_vn("rw0", -150, 0, 20)
	_vchain(["tE", "rn1", "rnB"])
	_ve("rn1", "h1a")
	_vchain(["rne", "re1", "re0", "rw0~"])
	_vchain(["tS", "rw1", "rw0"])
	_vn("bN", 0, 0, -86)
	_vchain(["rnB", "bN", "=vbr_0"])
	# Infantry: the same roads and the pit-side strips.
	_n("r_n1", -60, 0.2, -110)
	_n("r_n2", -24, 0.2, -110)
	_n("r_nB", 0, 0.2, -110)
	_n("r_ne", 146, 0.2, -106)
	_n("r_e1", 150, 0.2, -60)
	_n("r_e0", 150, 0.2, -20)
	_n("r_w1", -150, 0.2, -40)
	_n("r_w0", -150, 0.2, 20)
	_n("r_pit1", -86, 0.2, -98)
	_n("r_cn", -84, 0.2, -86)
	_n("r_wc", -117, 0.2, -84)
	_n("r_pit2", -30, 0.2, -86)
	_n("r_wi1", -118, 0.2, -50)
	_n("r_wi2", -112.9, 0.2, -24)
	_n("br_n", 0, 0.2, -86)
	_n("br_m", 0, 0.2, -40)
	_chain(["r_tE", "r_n1", "r_n2", "r_nB"])
	_chain(["r_ne", "r_e1", "r_e0", "r_w0~"])
	_chain(["r_tS", "r_w1", "r_w0"])
	_e("r_tE", "r_pit1")
	_chain(["r3_o", "r_cn", "s1a", "r_wc", "r_r2"])
	_e("r_wc", "r_wi1")
	_chain(["r_pit1", "h1a", "r_pit2", "br_n"])
	_e("r_n1", "h1a")
	_chain(["r_r2", "r_wi1", "r_wi2"])
	_e("r_w1", "r_wi1")
	_chain(["r_nB", "br_n", "br_m", "=br_0"])
	# The plant's doors from the east road and the strip; the screen house the same from the west.
	_e("r_e0", "p_eo1")
	_e("p_eo1", "p_eo2")
	_e("p_eo2", "r_w0~")
	_n("r_pn", 142, 0.2, -28)
	_n("r_pw", 112.9, 0.2, -24)
	_n("r_pm", 127, 0.2, -24.5)
	_n("r_pcn", 117.5, 0.2, -23.2)
	_n("r_wmn", 112.8, 0.2, -18.5)
	_n("r_wmm", 112.4, 0.2, -7.0)
	_chain(["r_e1", "r_pn", "r_pm", "r_pcn", "r_pw", "r_wmn", "r_wmm", "p_wo"])
	# Round the plant's south side too, so a fighter outside a wall is never nearest a node inside.
	_n("r_ps", 124, 0.2, 23.5)
	_n("r_pse", 146, 0.2, 23)
	_n("r_pc", 117.5, 0.2, 23.2)
	_n("r_wm", 112.8, 0.2, 18.5)
	_chain(["r_wi2~", "r_pc", "r_ps", "r_pse", "r_w0~"])
	_n("r_wms", 112.4, 0.2, 12.0)
	_chain(["r_wi2~", "r_wm", "r_wms", "p_wo"])
	_e("r_pse", "p_eo2")
	_e("r_pn", "p_eo1")
	_chain(["r_ne", "cr"])
	_e("r_e1", "cr")
	# Dressing: a parked haul truck, a fuel bowser, boulders along the pit edge, light masts.
	_haul_truck(g, -84, -131, 0.5)
	_boulders(g, Vector2(-30, -100), Vector2(22, 3), 9, 61)
	_boulders(g, Vector2(124, -60), Vector2(10, 18), 8, 62)
	_boulders(g, Vector2(-178, -18), Vector2(8, 22), 12, 63)
	_boulders(g, Vector2(170, -100), Vector2(14, 8), 6, 64)
	_B(g, -40, 0, -150, -20, 3.0, -138, "concrete", Color(0.55, 0.52, 0.48))
	_D("glow", -30, 2.2, -137.95, 6.0, 0.4, 0.06, Color(1.0, 0.3, 0.1))
	_D("hazard", -30, 3.1, -144, 20.4, 0.25, 12.4, Color.WHITE)
	_cyl("ground", _p(-110, 0, -140), 11.0, 0.8, 7.0, Color(0.68, 0.6, 0.5), 14, false)
	_shape(g, _cone_shape(11.0, 7.0), Transform3D(Basis(), _p(-110, 0, -140)))
	_cyl("ground", _p(-82, 0, -146), 8.0, 0.6, 5.0, Color(0.74, 0.62, 0.48), 12, false)
	_shape(g, _cone_shape(8.0, 5.0), Transform3D(Basis(), _p(-82, 0, -146)))
	_n("r_yard", -60, 0.2, -132)
	_e("r_n1", "r_yard")
	_spot(-60, 0.7, -134)
	_pick("health", -24, 0.8, -94)
	_pick("flak", 150, 0.8, -40)
	_spot(-117, 0.7, -44)
	_spot(150, 0.7, -80)

static func _haul_truck(g: String, x: float, z: float, yaw: float) -> void:
	# A dead dump truck: a solid body to hide behind, a bed, cab and great tyres.
	_RB(g, "steel", Vector3(x, 2.4, z), Vector3(5.6, 2.6, 11.0), Color(0.78, 0.52, 0.12), Vector3(0, yaw, 0))
	_D("steel", x, 4.4, z + 1.5, 5.8, 1.6, 7.6, Color(0.7, 0.45, 0.1), yaw, Vector3(-0.12, 0, 0))
	_D("steel", x - 1.4, 4.6, z - 4.2, 2.4, 1.8, 2.2, Color(0.75, 0.5, 0.12), yaw)
	_D("glow", x - 1.4, 4.9, z - 5.32, 2.0, 0.7, 0.04, Color(0.4, 0.5, 0.55), yaw)
	for tz in [-3.6, 3.4]:
		for tx in [-2.9, 2.9]:
			var c := _p(x + tx, 1.6, z + tz)
			_tube("dark", c - _pv(Vector3(0.8, 0, 0)), c + _pv(Vector3(0.8, 0, 0)), 1.6, Color(0.1, 0.09, 0.09), 10)

static func _boulders(g: String, centre: Vector2, half: Vector2, count: int, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		var at := Vector3(centre.x + rng.randf_range(-half.x, half.x), 0, centre.y + rng.randf_range(-half.y, half.y))
		var s := Vector3(rng.randf_range(1.6, 3.4), rng.randf_range(1.2, 2.6), rng.randf_range(1.6, 3.2))
		var base_y := _level_at(_pv(at))
		at.y = base_y + s.y * 0.45
		var band := _band_at(rng.randf_range(-10.0, 0.0))
		_RB(g, "rock", at, s, _band_colour(band, 0.0), Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))

# The level of the terrace under a point (world).
static func _level_at(q: Vector3) -> float:
	var ax := absf(q.x)
	var az := absf(q.z)
	if ax <= P2.x and az <= P2.y:
		return FLOOR
	if ax <= P1.x and az <= P1.y:
		return B2
	if ax <= P0.x and az <= P0.y:
		return B1
	return RIM

static func _benches_half() -> void:
	var g := "BenchProps_" + _tag
	# Bench 1 lanes (vehicles), round the north and east and down the west.
	_vn("b1n0", 4, B1, -66)
	_vn("b1nw", -97, B1, -64)
	_vn("b1nwa", -30, B1, -61)
	_vn("b1n2", 40, B1, -66)
	_vn("b1n3", 72, B1, -66)
	_vn("b1ne", 97, B1, -66)
	_vn("b1e1", 97, B1, -30)
	_vn("b1w0", -97, B1, 10)
	_vchain(["h1b", "b1n0", "b1n2", "b1n3", "b1ne", "b1e1", "b1w0~"])
	_vchain(["b1n0", "b1nwa", "b1nw", "b1w0"])
	_ve("b1n3", "h2n")
	# Bench 2 lanes.
	_vn("b2n1", -30, B2, -45)
	_vn("b2nw", -72, B2, -45)
	_vn("b2n2", 30, B2, -45)
	_vn("b2ne", 66, B2, -45)
	_vn("b2e1", 66, B2, -20)
	_vn("b2e2", 72, B2, 14)
	_vn("b2w1", -72, B2, -28)
	_vchain(["b2nw", "b2n1", "b2n2", "b2ne", "b2e1"])
	_vchain(["h2b", "b2e2", "h3n~"])
	_ve("b2e1", "b2e2")
	_vchain(["b2nw", "b2w1", "h3n"])
	_ve("b2w1", "b2e2~")
	# Infantry on the benches.
	_n("b1_n0", 4, B1 + 0.2, -66)
	_n("b1_nw", -97, B1 + 0.2, -64)
	_n("b1_nwa", -30, B1 + 0.2, -61)
	_n("b1_n2", 40, B1 + 0.2, -66)
	_n("b1_n3", 72, B1 + 0.2, -66)
	_n("b1_ne", 97, B1 + 0.2, -66)
	_n("b1_e1", 97, B1 + 0.2, -30)
	_n("b1_w0", -97, B1 + 0.2, 10)
	_chain(["h1b", "b1_n0", "b1_n2", "b1_n3", "b1_ne", "b1_e1", "b1_w0~"])
	_chain(["b1_n0", "b1_nwa", "b1_nw", "b1_w0"])
	_e("b1_n3", "h2n")
	_e("b1_n2", "fb_n")
	_e("b1_nw", "b1_s2")
	_e("b1_nw", "b1_s1")
	_e("b1_s1", "b1_s2")
	_n("b2_n1", -30, B2 + 0.2, -45)
	_n("b2_nw", -72, B2 + 0.2, -45)
	_n("b2_n2", 30, B2 + 0.2, -45)
	_n("b2_ne", 66, B2 + 0.2, -45)
	_n("b2_e1", 66, B2 + 0.2, -20)
	_n("b2_e2", 72, B2 + 0.2, 14)
	_n("b2_w1", -72, B2 + 0.2, -28)
	_chain(["b2_nw", "b2_n1", "b2_n2", "b2_ne", "b2_e1"])
	_chain(["h2b", "b2_e2", "h3n~"])
	_e("b2_e1", "b2_e2")
	_chain(["b2_nw", "b2_w1", "h3n"])
	_e("b2_w1", "b2_e2~")
	_e("b2_nw", "b2_s2")
	_e("b2_w1", "b2_s3")
	_e("b2_s2", "b2_n1")
	# Cover: blast rubble at the wall foot, a drill rig on bench 1, pipe stacks on bench 2.
	_boulders(g, Vector2(-55, -77), Vector2(12, 1.5), 5, 71)
	_boulders(g, Vector2(106, -20), Vector2(1.5, 20), 5, 72)
	_boulders(g, Vector2(-40, -53.5), Vector2(14, 1.0), 4, 73)
	_drill_rig(g, 104.5, -48)
	for k in 3:
		_RB(g, "steel", Vector3(-20 + k * 0.1, B2 + 0.6 + k * 1.1, -53.5), Vector3(12.0, 1.1, 1.1), Color(0.35, 0.22, 0.14), Vector3(0, 0, 0))
	_spot(-97, B1 + 0.7, -40)
	_spot(30, B2 + 0.7, -52)
	_pick("launcher", 97, B1 + 0.8, -10)
	_pick("health", 64, B2 + 0.8, -30)
	_spawn(false, -100, B1 + 1.0, -72)

static func _drill_rig(g: String, x: float, z: float) -> void:
	_RB(g, "steel", Vector3(x, B1 + 1.4, z), Vector3(4.0, 2.2, 7.0), Color(0.85, 0.6, 0.12), Vector3.ZERO)
	_D("steel", x, B1 + 9.0, z - 1.8, 0.8, 14.0, 0.8, Color(0.8, 0.55, 0.12))
	_D("steel", x, B1 + 3.2, z + 1.8, 3.2, 1.6, 2.6, Color(0.75, 0.5, 0.1))
	_D("glow", x, B1 + 16.2, z - 1.8, 0.5, 0.3, 0.5, Color(1.0, 0.1, 0.05))
	for tz in [-2.4, 2.4]:
		_D("dark", x, B1 + 0.4, z + tz, 4.4, 0.8, 1.4, Color(0.12, 0.11, 0.1))

static func _floor_half() -> void:
	var g := "FloorProps_" + _tag
	_vn("f_n", 20, FLOOR, -27)
	_vn("f_ne", 48, FLOOR, -24)
	_vn("f_w", -48, FLOOR, 0)
	_vchain(["h3b", "f_n", "f_ne", "f_w~", "=vf_0"])
	_ve("f_ne~", "f_w")
	_n("f_n", 20, FLOOR + 0.2, -27)
	_n("f_ne", 48, FLOOR + 0.2, -24)
	_n("f_w", -48, FLOOR + 0.2, 0)
	_chain(["h3b", "f_n", "f_ne", "f_w~", "=f_0"])
	_e("f_ne~", "f_w")
	_e("f_s3", "f_w")
	_e("k_e", "f_ne")
	_e("k_e", "f_w~")
	_e("k_w", "h3b")
	_e("k_e", "f_n")
	# An excavator up to its tracks in the water's edge, and a pump barge.
	_RB(g, "steel", Vector3(-24, FLOOR + 1.6, -13), Vector3(5.0, 3.2, 7.0), Color(0.86, 0.6, 0.12), Vector3(0, 0.4, 0))
	_D("steel", -22, FLOOR + 5.2, -17, 1.2, 1.2, 12.0, Color(0.82, 0.56, 0.12), 0.4, Vector3(-0.6, 0, 0))
	_D("steel", -19.6, FLOOR + 3.6, -22.0, 2.2, 2.0, 2.0, Color(0.3, 0.28, 0.26), 0.4)
	_D("dark", -24, FLOOR + 0.6, -13, 5.6, 1.2, 8.0, Color(0.1, 0.1, 0.09), 0.4)
	_RB(g, "steel", Vector3(8, FLOOR + 0.9, 14), Vector3(6.0, 1.4, 4.0), Color(0.3, 0.4, 0.42), Vector3(0, 0.2, 0))
	_tube("steel", _p(8, FLOOR + 1.6, 14), _p(8, FLOOR + 1.6, 34), 0.4, Color(0.15, 0.15, 0.15))
	_tube("steel", _p(8, FLOOR + 1.6, 34), _p(8, B2 + 0.4, 36), 0.4, Color(0.15, 0.15, 0.15))
	_boulders(g, Vector2(40, 16), Vector2(4, 4), 5, 81)
	_lamp_mast(54, FLOOR, -30, 12.0, 3, true)
	_spot(48, FLOOR + 0.7, -10)
	_pick("nailer", -20, FLOOR + 0.8, 25)
	_pick("shotgun", 26, FLOOR + 0.8, -14)
	_pick("health", 46, FLOOR + 0.8, -30)
	_spawn(false, 50, FLOOR + 1.0, -16)

static func _lamps_half() -> void:
	_lamp_mast(-114, 0, -86, 16.0, 4, true)
	_lamp_mast(116, 0, -84, 16.0, 4, true)
	_lamp_mast(-160, 0, 10, 12.0, 2, false)
	_lamp_mast(104, B1, 50, 12.0, 3, true)

# ------------------------------------------------------------------ shared graph glue

static func _shared_graph() -> void:
	_ns("f_0", Vector3(0, FLOOR + 0.2, 0))
	_vnodes["vf_0"] = Vector3(0, FLOOR, 0)
	_s = 1.0
	_tag = "a"
	_e("=br_0", "br_m~")
	_ve("=vbr_0", "bN~")

# ------------------------------------------------------------------ the workshop (north road)

static func _workshop() -> void:
	var g := "Workshop"
	var x0 := 20.0
	var x1 := 84.0
	var z0 := -124.0
	var z1 := -96.0
	var wall := Color(0.46, 0.5, 0.48)
	var h := 11.0
	# End walls with the 16 m road doors; long walls with a side door and a door onto the overlook
	# catwalk at mezzanine height.
	for x in [x0, x1]:
		var xa: float = x if x == x0 else x1 - 0.6
		_B(g, xa, 0, z0, xa + 0.6, h, -118, "sheet", wall)
		_B(g, xa, 0, -102, xa + 0.6, h, z1, "sheet", wall)
		_B(g, xa, 8.0, -118, xa + 0.6, h, -102, "sheet", wall)
		_D("hazard", xa + 0.3, 7.8, -110, 0.8, 0.4, 16.0, Color.WHITE)
	_B(g, x0, 0, z0, 68.4, h, z0 + 0.6, "sheet", wall)
	_B(g, 71.6, 0, z0, x1, h, z0 + 0.6, "sheet", wall)
	_B(g, 68.4, 3.0, z0, 71.6, h, z0 + 0.6, "sheet", wall)
	_B(g, x0, 0, z1 - 0.6, 30.4, h, z1, "sheet", wall)
	_B(g, 33.6, 0, z1 - 0.6, 50, h, z1, "sheet", wall)
	_B(g, 30.4, 3.0, z1 - 0.6, 33.6, h, z1, "sheet", wall)
	_B(g, 50, 0, z1 - 0.6, 54, 6.0, z1, "sheet", wall)
	_B(g, 50, 9.0, z1 - 0.6, 54, h, z1, "sheet", wall)
	_B(g, 54, 0, z1 - 0.6, x1, h, z1, "sheet", wall)
	# Roof (solid), with sawtooth north lights.
	_B(g, x0, h - 0.4, z0, x1, h, z1, "sheet", Color(0.36, 0.34, 0.32))
	for i in 8:
		var x := x0 + 4.0 + i * 8.0
		_D("sheet", x, h + 1.2, -110, 0.3, 2.4, 27.6, Color(0.36, 0.34, 0.32))
		_D("glow", x - 0.2, h + 1.1, -110, 0.05, 1.8, 26.0, Color(0.95, 0.75, 0.45))
	# Mezzanines at +6 along both long walls, their stairs (gated) and rails.
	_B(g, 41, 5.6, z0 + 0.6, x1 - 0.6, 6.0, -118, "steel", Color(0.45, 0.44, 0.42))
	_B(g, x0 + 0.6, 5.6, -102, 63, 6.0, z1 - 0.6, "steel", Color(0.45, 0.44, 0.42))
	_W(g, 27, 0, -121, 41, 6.0, -121, GATE_W, "steel", Color(0.5, 0.48, 0.44), true, true)
	_W(g, 77, 0, -99, 63, 6.0, -99, GATE_W, "steel", Color(0.5, 0.48, 0.44), true, true)
	_R(g, 41, 6.0, -118, x1 - 0.6, -118)
	_R(g, x0 + 0.6, 6.0, -102, 63, -102)
	for x in [36.0, 52.0, 68.0]:
		for z in [-118.0, -102.0]:
			_B(g, x - 0.3, 0, z - 0.3, x + 0.3, h - 0.4, z + 0.3, "steel", Color(0.3, 0.32, 0.33))
	# Portal frames, braced knee joints and two continuous inspection
	# light runs above the side rails.
	for x in [36, 52, 68]:
		_D("steel", x, 10.14, -110, 0.63, 0.72, 16.6, wall)
		for sign_z in [-1, 1]:
			var z: float = -110 + sign_z * 8
			_D("hazard", x, 1.5, z, 0.66, 2.6, 0.66, Color.WHITE)
			_D("steel", x, 0.18, z, 0.78, 0.36, 0.78, wall)
			_tube("steel", Vector3(x, 7.3, z), Vector3(x, 10, z - 3 * sign_z), 0.23, wall, 6)
	for sign_z in [-1, 1]:
		var z: float = -110 + sign_z * 6
		_D("steel", 52, 9.54, z, 63, 0.46, 0.46, wall)
		for x in range(24, 84, 8):
			_D("glow", x, 9.28, z, 5.2, 0.12, 0.26, Color(0.52, 0.61, 0.65))
		for x in [19.91, 84.09]:
			_D("steel", x, 5.35, -110 + sign_z * 8.5, 0.35, 10.7, 1, wall)
			_D("glow", x, 4, -110 + sign_z * 8.5, 0.4, 4.8, 0.19, Color(0.9, 0.36, 0.06))
	# The hoist rail down the middle: hookable.
	var rail := Builder.add_grapple_box(_root, "HoistRail", Vector3(52, 9.6, -110), Vector3(60, 0.6, 0.8), Builder.dress_material("rust"))
	rail.get_child(0).visible = false
	_vbox("steel", Transform3D(Basis(), Vector3(52, 9.6, -110)), Vector3(60, 0.6, 0.8), Color(0.85, 0.6, 0.12))
	_vbox("steel", Transform3D(Basis(), Vector3(44, 8.6, -110)), Vector3(1.4, 1.6, 1.4), Color(0.85, 0.6, 0.12))
	_tube("dark", Vector3(44, 7.8, -110), Vector3(44, 3.4, -110), 0.04, Color(0.1, 0.1, 0.1), 4)
	_vbox("steel", Transform3D(Basis(), Vector3(44, 3.2, -110)), Vector3(0.6, 0.4, 0.3), Color(0.8, 0.8, 0.75))
	# Benches, lockers and an engine block in the bays (cover).
	_B(g, 40, 0, -123.2, 52, 1.0, -121.4, "steel", Color(0.4, 0.3, 0.22))
	_B(g, 58, 0, -123.2, 66, 2.2, -122.4, "steel", Color(0.3, 0.4, 0.42))
	_B(g, 26, 0, -100.4, 36, 1.0, -98.6, "steel", Color(0.4, 0.3, 0.22))
	_B(g, 56, 0, -104, 60, 1.8, -101, "steel", Color(0.5, 0.2, 0.12))
	for x in [30.0, 46.0, 62.0, 78.0]:
		_vbox("glow", Transform3D(Basis(), Vector3(x, 9.0, -110)), Vector3(3.0, 0.12, 0.4), Color(1.0, 0.85, 0.6))
	_light(Vector3(40, 8.0, -110), Color(1.0, 0.78, 0.5), 22.0, 1.1)
	_light(Vector3(68, 8.0, -110), Color(1.0, 0.78, 0.5), 22.0, 1.1)
	_D("hazard", 52, 0.02, -118, 64, 0.02, 0.3, Color.WHITE)
	_D("hazard", 52, 0.02, -102, 64, 0.02, 0.3, Color.WHITE)
	var label := Label3D.new()
	label.text = "WORKSHOP 3"
	label.font_size = 96
	label.pixel_size = 0.03
	label.modulate = Color(1.0, 0.78, 0.4)
	label.outline_size = 0
	label.position = Vector3(x0 - 0.1, 9.6, -110)
	label.rotation.y = -PI * 0.5
	label.visibility_range_end = 160.0
	_root.add_child(label)
	# The overlook: a catwalk out of the south mezzanine over the rim strip to a cage over the pit.
	_B(g, 50, 5.6, -96, 54, 6.0, -80, "steel", Color(0.45, 0.44, 0.42))
	_B(g, 48, 5.6, -80, 56, 6.0, -72, "steel", Color(0.45, 0.44, 0.42))
	_R(g, 50, 6.0, -96, 50, -80)
	_R(g, 54, 6.0, -96, 54, -80)
	_R(g, 48, 6.0, -80, 48, -72)
	_R(g, 56, 6.0, -80, 56, -72)
	_R(g, 48, 6.0, -72, 56, -72)
	_R(g, 48, 6.0, -80, 50, -80)
	_R(g, 54, 6.0, -80, 56, -80)
	for x in [50.4, 53.6]:
		_B(g, x - 0.2, 0, -86.2, x + 0.2, 5.6, -85.8, "steel", Color(0.4, 0.4, 0.4))
	_D("glow", 52, 8.5, -72.5, 0.6, 0.2, 0.3, SODIUM)
	_light(Vector3(52, 9.0, -76), SODIUM, 18.0, 0.9)
	var gn := _gate_flight(g, Vector3(27, 0, -121), Vector3(41, 6.0, -121), 2.0)
	var gs := _gate_flight(g, Vector3(77, 0, -99), Vector3(63, 6.0, -99), 2.0)

	# Spawns, weapons.
	_spawn(false, 62, 7.0, -121)
	_spot(52, 6.7, -76)
	_spot(30, 0.7, -106)
	_pick("shotgun", 52, 0.8, -100)
	_pick("health", 76, 6.8, -121)

	# Graph.
	_vn("ws_w", 12, 0, -110)
	_vn("ws_m", 52, 0, -110)
	_vn("ws_e", 92, 0, -110)
	_vchain(["rnB", "ws_w", "ws_m", "ws_e", "rne"])
	_n("ws_w", 12, 0.2, -110)
	_n("ws_m", 52, 0.2, -110)
	_n("ws_e", 92, 0.2, -110)
	_chain(["r_nB", "ws_w", "ws_m", "ws_e", "r_ne"])
	_n("ws_nb", 26, 0.2, -114)
	_e("ws_w", "ws_nb")
	_n("ws_nf", 27, 0.2, -121)
	_ns(_name("ws_ngo"), gn[2])
	_ns(_name("ws_ng1"), gn[0])
	_ns(_name("ws_ng2"), gn[1])
	_chain(["ws_nb", "ws_ngo", "ws_ng1", "ws_ng2", "ws_nf"])
	_side_nodes("ws_n", gn, Vector3(27, 0, -121), Vector3(41, 6.0, -121), [1.0], "ws_ngo")
	_n("ws_nt", 41, 6.2, -121)
	_n("ws_nm", 60, 6.2, -121)
	_n("ws_nm2", 80, 6.2, -121)
	_chain(["ws_nf", "ws_nt", "ws_nm", "ws_nm2"])
	_n("ws_sf", 77, 0.2, -99)
	_ns(_name("ws_sgo"), gs[2])
	_ns(_name("ws_sg1"), gs[0])
	_ns(_name("ws_sg2"), gs[1])
	_n("ws_sin", 82, 0.2, -104)
	_chain(["ws_m", "ws_sin", "ws_sgo", "ws_sg1", "ws_sg2", "ws_sf"])
	_side_nodes("ws_s", gs, Vector3(77, 0, -99), Vector3(63, 6.0, -99), [1.0], "ws_sgo")
	_n("ws_st", 63, 6.2, -99)
	_n("ws_sm", 52, 6.2, -99)
	_n("ws_ow1", 52, 6.2, -92)
	_n("ws_ow2", 52, 6.2, -76)
	_chain(["ws_sf", "ws_st", "ws_sm", "ws_ow1", "ws_ow2"])
	_n("ws_out", 70, 0.2, -132)
	_n("ws_door", 70, 0.2, -126)
	_n("ws_din", 70, 0.2, -120)
	_chain(["ws_m", "ws_din", "ws_door", "ws_out"])
	_e("r_n2", "r_yard")
	# The rim strip between the workshop and the pit.
	_n("r_ws1", 30, 0.2, -88)
	_n("r_ws2", 70, 0.2, -88)
	_chain(["br_n", "r_ws1", "r_ws2", "r_ne"])

# ------------------------------------------------------------------ the silo loadout (south road)

static func _loadout() -> void:
	var g := "Loadout"
	var x0 := -72.0
	var x1 := -32.0
	var z0 := 96.0
	var z1 := 124.0
	var y := 9.0
	_B(g, x0, y - 0.6, z0, x1, y, z1, "concrete", Color(0.55, 0.53, 0.5))
	for x in [-71.0, -52.0, -33.0]:
		_B(g, x - 1.0, 0, z0, x + 1.0, y - 0.6, z0 + 1.5, "concrete", Color(0.5, 0.48, 0.45))
		_B(g, x - 1.0, 0, z1 - 1.5, x + 1.0, y - 0.6, z1, "concrete", Color(0.5, 0.48, 0.45))
		_D("steel", x, y - 1.2, 110, 1.2, 1.0, 28, Color(0.42, 0.27, 0.17))
	# Three silos with cone chutes hanging over the road.
	for x in [-64.0, -52.0, -40.0]:
		var foot := Vector3(x, y, 110)
		var s := CylinderShape3D.new()
		s.radius = 5.4
		s.height = 18.0
		_shape(g, s, Transform3D(Basis(), foot + Vector3.UP * 9.0))
		_cyl("sheet", foot, 5.4, 5.4, 18.0, Color(0.72, 0.7, 0.66), 20, false)
		_cyl("sheet", foot + Vector3.UP * 18.0, 5.5, 0.8, 2.4, Color(0.6, 0.58, 0.55), 20, true)
		_cyl("steel", foot + Vector3(0, -3.0, 0), 0.8, 4.0, 2.4, Color(0.42, 0.3, 0.2), 12, false)
		for k in 4:
			_cyl("steel", foot + Vector3.UP * (3.0 + k * 4.2), 5.5, 5.5, 0.3, Color(0.5, 0.3, 0.18), 20, false)
		_vbox("glow", Transform3D(Basis(), foot + Vector3(0, 20.6, 0)), Vector3(0.4, 0.4, 0.4), Color(1.0, 0.12, 0.05))
	_D("hazard", -52, y - 0.62, 110, 40, 0.06, 0.6, Color.WHITE)
	_light(Vector3(-52, 6.5, 110), SODIUM, 22.0, 1.3)
	# Rails round the deck, open at the two flights and the overlook catwalk.
	_R(g, x0, y, z0, -54, z0)
	_R(g, -50, y, z0, x1, z0)
	_R(g, x0, y, z1, -60, z1)
	_R(g, -56, y, z1, x1, z1)
	_R(g, x0, y, z0, x0, z1)
	_R(g, x1, y, 101.5, x1, z1)
	# Flights: from the south yard (L1) and along the road edge (L2), both gated.
	_W(g, -58, 0, 146, -58, y, z1, GATE_W, "concrete", Color(0.66, 0.64, 0.6), true, true)
	_W(g, -10, 0, 99.75, x1, y, 99.75, GATE_W, "concrete", Color(0.66, 0.64, 0.6), true, true)
	var l1 := _gate_flight(g, Vector3(-58, 0, 146), Vector3(-58, y, z1), 2.0)
	var l2 := _gate_flight(g, Vector3(-10, 0, 99.75), Vector3(x1, y, 99.75), 2.4)
	# The overlook: a catwalk from the north edge out over the pit.
	_B(g, -54, y - 0.4, 80, -50, y, 96, "steel", Color(0.45, 0.44, 0.42))
	_B(g, -56, y - 0.4, 72, -48, y, 80, "steel", Color(0.45, 0.44, 0.42))
	_R(g, -54, y, 80, -54, 96)
	_R(g, -50, y, 80, -50, 96)
	_R(g, -56, y, 72, -56, 80)
	_R(g, -48, y, 72, -48, 80)
	_R(g, -56, y, 72, -48, 72)
	_R(g, -56, y, 80, -54, 80)
	_R(g, -50, y, 80, -48, 80)
	for x in [-53.6, -50.4]:
		_B(g, x - 0.2, 0, 84.8, x + 0.2, y - 0.4, 85.2, "steel", Color(0.4, 0.4, 0.4))
	_D("glow", -52, y + 2.5, 72.5, 0.6, 0.2, 0.3, SODIUM)
	# A weighbridge hut by the road.
	_B(g, -26, 0, 120, -18, 3.2, 126, "sheet", Color(0.4, 0.46, 0.5))
	_D("glow", -22, 2.0, 119.95, 5.0, 0.9, 0.05, Color(1.0, 0.75, 0.4))
	var label := Label3D.new()
	label.text = "LOADOUT"
	label.font_size = 96
	label.pixel_size = 0.035
	label.modulate = Color(1.0, 0.78, 0.4)
	label.outline_size = 0
	label.position = Vector3(-52, 6.8, 95.9)
	label.rotation.y = PI
	label.visibility_range_end = 160.0
	_root.add_child(label)

	_spawn(false, -58, y + 1.0, 120)
	_spot(-52, y + 0.7, 76)
	_spot(-36, y + 0.7, 116)
	_pick("sniper", -52, y + 0.8, 74)
	_pick("ammo", -70, y + 0.8, 100)

	# Graph: under the deck along the road, up the flights, round the silos, out to the overlook.
	_vn("ld_w", -92, 0, 110)
	_vn("ld_m", -52, 0, 110)
	_vn("ld_e", -12, 0, 110)
	_vchain(["rnB~", "ld_e", "ld_m", "ld_w", "rne~"])
	_n("ld_w", -92, 0.2, 110)
	_n("ld_m", -52, 0.2, 110)
	_n("ld_e", -12, 0.2, 110)
	_chain(["r_nB~", "ld_e", "ld_m", "ld_w", "r_ne~"])
	_n("ld_l1o", -58, 0.2, 152)
	_ns(_name("ld_l1g1"), l1[0])
	_ns(_name("ld_l1g2"), l1[1])
	_n("ld_l1f", -58, 0.2, 146)
	_n("ld_l1t", -58, y + 0.2, z1)
	_n("ld_s1", -58, y + 0.2, 120)
	_chain(["ld_l1o", "ld_l1g1", "ld_l1g2", "ld_l1f", "ld_l1t", "ld_s1"])
	_side_nodes("ld_l1", l1, Vector3(-58, 0, 146), Vector3(-58, y, z1), [1.0, -1.0], "ld_l1o")
	_n("ld_yard", -80, 0.2, 140)
	_chain(["ld_w", "ld_yard", "ld_l1o"])
	_n("ld_l2o", -4, 0.2, 99.75)
	_ns(_name("ld_l2g1"), l2[0])
	_ns(_name("ld_l2g2"), l2[1])
	_n("ld_l2f", -10, 0.2, 99.75)
	_n("ld_l2t", x1, y + 0.2, 99.75)
	_n("ld_ne", -36, y + 0.2, 99.5)
	_chain(["ld_l2o", "ld_l2g1", "ld_l2g2", "ld_l2f", "ld_l2t", "ld_ne"])
	_side_nodes("ld_l2", l2, Vector3(-10, 0, 99.75), Vector3(x1, y, 99.75), [1.0, -1.0], "ld_l2o")
	_e("ld_e", "ld_l2o")
	_n("ld_n", -52, y + 0.2, 99.5)
	_n("ld_nw", -69, y + 0.2, 99.5)
	_n("ld_wq", -70.6, y + 0.2, 110)
	_n("ld_sw", -69, y + 0.2, 120.5)
	_n("ld_s2", -40, y + 0.2, 120.5)
	_n("ld_eq", -33.4, y + 0.2, 110)
	_chain(["ld_ne", "ld_n", "ld_nw", "ld_wq", "ld_sw", "ld_s1", "ld_s2", "ld_eq", "ld_ne"])
	_n("ld_o1", -52, y + 0.2, 90)
	_n("ld_o2", -52, y + 0.2, 76)
	_chain(["ld_n", "ld_o1", "ld_o2"])

# ------------------------------------------------------------------ the eye in the highwall

# One great eye cut into the north highwall over the pit: carved stone lids and brow, rust weeping
# from its lower lid, and in it the game's own eye, open, under two floodlights.
static func _eye() -> void:
	var c := Vector3(0, 18.0, -EDGE_Z + 0.02)
	var w := 34.0
	var h := 15.0
	var stone := Color(0.78, 0.72, 0.62)
	var dark := Color(0.16, 0.12, 0.11)
	# The socket: a dark almond slightly proud of the face.
	var t := _tool("rock", c)
	var steps := 24
	for i in steps:
		var x0 := -w * 0.5 + w * i / steps
		var x1 := -w * 0.5 + w * (i + 1) / steps
		var y0 := (h * 0.5) * (1.0 - pow(x0 / (w * 0.5), 2.0))
		var y1 := (h * 0.5) * (1.0 - pow(x1 / (w * 0.5), 2.0))
		_quad(t, c + Vector3(x0, -y0 * 0.85, 0.3), c + Vector3(x1, -y1 * 0.85, 0.3), c + Vector3(x1, y1, 0.3), c + Vector3(x0, y0, 0.3), Vector3.BACK, dark)
	# Lids and brow: chunky carved blocks along the two arcs.
	for arc in [[1.0, 1.25, 1.8], [-0.85, 1.1, 1.4], [1.0, 2.1, 1.2]]:
		var sgn: float = arc[0]
		var grow: float = arc[1]
		var thick: float = arc[2]
		for i in 16:
			var u0 := -1.0 + 2.0 * i / 16.0
			var u1 := -1.0 + 2.0 * (i + 1) / 16.0
			var p0 := Vector3(u0 * w * 0.5 * (1.0 + (grow - 1.0) * 0.3), sgn * h * 0.5 * grow * (1.0 - u0 * u0), 0)
			var p1 := Vector3(u1 * w * 0.5 * (1.0 + (grow - 1.0) * 0.3), sgn * h * 0.5 * grow * (1.0 - u1 * u1), 0)
			var mid := (p0 + p1) * 0.5
			var length := (p1 - p0).length() + 0.25
			var ang := atan2(p1.y - p0.y, p1.x - p0.x)
			var depth := 1.4 if grow < 2.0 else 2.2
			var tint := stone.darkened(0.12 if i % 3 == 0 else 0.0)
			_vbox("rock", Transform3D(Basis(Vector3.BACK, ang), c + mid + Vector3(0, 0, depth * 0.5)), Vector3(length, thick, depth), tint)
	# Rust weeping from the lower lid, carved ticks round it like lashes.
	for i in 7:
		var x := -10.0 + i * 3.3
		var y_lid := -h * 0.5 * 0.85 * (1.0 - pow(x / (w * 0.5), 2.0))
		var long := 4.0 + float((i * 7) % 5) * 1.6
		_vbox("rock", Transform3D(Basis(), c + Vector3(x, y_lid - long * 0.5 - 0.8, 0.15)), Vector3(0.7, long, 0.2), Color(0.5, 0.22, 0.1))
	for i in 9:
		var u := -0.8 + 1.6 * i / 8.0
		var p := Vector3(u * w * 0.5 * 1.08, h * 0.5 * 1.25 * (1.0 - u * u) + 1.4, 0)
		_vbox("rock", Transform3D(Basis(Vector3.BACK, -u * 0.6), c + p + Vector3(0, 0, 0.6)), Vector3(0.6, 2.6, 1.2), stone.darkened(0.2))
	# The eye itself.
	var eye := Eyes.mounted(16.0, Color(0.95, 0.62, 0.25))
	eye.name = "QuarryEye"
	eye.position = c + Vector3(0, 0.2, 0.45)
	eye.scale = Vector3(26.0, 26.0, 26.0)
	_root.add_child(eye)
	_light(c + Vector3(-10, -6, 14), Color(1.0, 0.7, 0.45), 30.0, 1.4)
	_light(c + Vector3(10, -6, 14), Color(1.0, 0.7, 0.45), 30.0, 1.4)
	for x in [-10.0, 10.0]:
		var foot := Vector3(x, 0, -EDGE_Z + 14.0)
		_tube("steel", foot, foot + Vector3.UP * 12.0, 0.2, Color(0.3, 0.28, 0.26))
		_vbox("steel", Transform3D(Basis(Vector3.RIGHT, -0.5), foot + Vector3(0, 12.4, -0.3)), Vector3(1.6, 1.0, 0.9), Color(0.25, 0.24, 0.22))
		_vbox("glow", Transform3D(Basis(Vector3.RIGHT, -0.5), foot + Vector3(0, 12.2, -0.8)), Vector3(1.3, 0.7, 0.05), Color(1.0, 0.85, 0.6))

# ------------------------------------------------------------------ berms

# Safety berms of broken rock along the edges of the rim and the two benches (1 m: cover for anyone
# on the bench, and what keeps a careless driver on it), with gaps for every way on or off.
static func _berms() -> void:
	var g := "Berms"
	for spec in [[P0, RIM, 0.0], [P1, B1, 0.0], [P2, B2, 0.0]]:
		var o: Vector2 = spec[0]
		var y: float = spec[1]
		for side in [[Vector3(0, 0, -1), o.y, o.x], [Vector3(0, 0, 1), o.y, o.x], [Vector3(-1, 0, 0), o.x, o.y], [Vector3(1, 0, 0), o.x, o.y]]:
			var out: Vector3 = side[0]
			var reach: float = side[1]
			var span: float = side[2]
			var across := Vector3(absf(out.z), 0, absf(out.x))
			var u := -span + 2.0
			while u < span - 2.0:
				var seg := 9.0
				var a := across * u + out * (reach + 0.9)
				var b := across * minf(u + seg, span - 2.0) + out * (reach + 0.9)
				var mid := (a + b) * 0.5
				if not _berm_blocked(mid, y) and not _berm_blocked(a, y) and not _berm_blocked(b, y):
					var size := (b - a).abs() + Vector3(1.6, 0, 1.6) - across * 1.6 + Vector3(0, 1.0, 0)
					size = Vector3(maxf(size.x, 1.6), 1.0, maxf(size.z, 1.6))
					var xf := Transform3D(Basis(), Vector3(mid.x, y + 0.5, mid.z))
					_shape(g, _box_shape(size), xf)
					for k in 4:
						var p := a.lerp(b, (k + 0.5) / 4.0) + Vector3(0, y + 0.45, 0)
						var s := Vector3(2.6 + _rng.randf() * 0.8, 0.9 + _rng.randf() * 0.35, 1.7)
						var basis := Basis(Vector3.UP, atan2(across.x, across.z) + PI * 0.5 + _rng.randf_range(-0.3, 0.3))
						_vbox("rock", Transform3D(basis, p), s, Color(0.62, 0.55, 0.46) * (0.85 + _rng.randf() * 0.25))
				u += seg + 3.0

# Places a berm must leave open: the bridge, the notches and the flights, the footbridges, the gantry
# trestles and the stockpiles' approach.
static func _berm_blocked(at: Vector3, y: float) -> bool:
	var keep := [
		# [x, z, half-x, half-z, level]
		[0.0, 0.0, 10.0, 90.0, RIM], [-53.0, -80.0, 18.0, 6.0, RIM], [53.0, 80.0, 18.0, 6.0, RIM],
		[-108.0, -80.0, 6.0, 6.0, RIM], [108.0, 80.0, 6.0, 6.0, RIM],
		[78.0, -56.0, 10.0, 6.0, B1], [-78.0, 56.0, 10.0, 6.0, B1],
		[-82.0, -56.0, 6.0, 6.0, B1], [82.0, 56.0, 6.0, 6.0, B1],
		[-48.0, -34.0, 16.0, 6.0, B2], [48.0, 34.0, 16.0, 6.0, B2],
		[-60.0, -20.0, 6.0, 6.0, B2], [60.0, 20.0, 6.0, 6.0, B2],
		[40.0, -56.0, 5.0, 6.0, B1], [-40.0, -56.0, 5.0, 6.0, B1], [40.0, 56.0, 5.0, 6.0, B1], [-40.0, 56.0, 5.0, 6.0, B1],
		[0.0, 0.0, 120.0, 4.0, RIM], [0.0, 0.0, 120.0, 4.0, B1], [0.0, 0.0, 120.0, 4.0, B2],
		[0.0, -56.0, 8.0, 6.0, B1], [0.0, 56.0, 8.0, 6.0, B1], [0.0, -34.0, 8.0, 6.0, B2], [0.0, 34.0, 8.0, 6.0, B2],
		[52.0, -80.0, 6.0, 6.0, RIM], [-52.0, 80.0, 6.0, 6.0, RIM],
	]
	for k in keep:
		if absf(y - float(k[4])) < 0.1 and absf(at.x - float(k[0])) < float(k[2]) and absf(at.z - float(k[1])) < float(k[3]):
			return true
	return false

# ------------------------------------------------------------------ the dusk beyond the highwall

# The game owns the sky; this is scenery hung in it. A band of dusk round the horizon (ember low in
# the south-west where the key light comes from, bruise-violet opposite), a low sun half sunk behind
# the south-west wall, and dust haze over the pit. Unshaded, no fog, no collision, three draws.
static func _backdrop() -> void:
	var band := SurfaceTool.new()
	band.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sun_dir := Vector3(-0.47, 0.0, 0.88).normalized()
	var radius := 560.0
	var rows := [[-60.0, 1.0], [18.0, 1.0], [60.0, 0.85], [120.0, 0.45], [220.0, 0.12], [340.0, 0.0]]
	var seg := 48
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		for r in rows.size() - 1:
			var quad: Array = []
			for corner in [[a0, r], [a1, r], [a1, r + 1], [a0, r + 1]]:
				var ang: float = corner[0]
				var row: Array = rows[corner[1]]
				var dir := Vector3(sin(ang), 0, cos(ang))
				var warm := clampf((dir.dot(sun_dir) + 0.35) / 1.35, 0.0, 1.0)
				var y: float = row[0]
				var height := clampf((y - 10.0) / 260.0, 0.0, 1.0)
				var low := Color(0.42, 0.2, 0.24).lerp(Color(1.0, 0.5, 0.2), warm)
				var high := Color(0.16, 0.09, 0.2).lerp(Color(0.62, 0.26, 0.22), warm)
				var col := low.lerp(high, pow(height, 0.6))
				col.a = float(row[1]) * (0.75 + 0.25 * warm)
				quad.append([dir * radius + Vector3.UP * y, col])
			for k in [0, 1, 2, 0, 2, 3]:
				band.set_color(quad[k][1])
				band.add_vertex(quad[k][0])
	var sky := MeshInstance3D.new()
	sky.name = "QuarryDusk"
	sky.mesh = band.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -10
	sky.material_override = m
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.extra_cull_margin = 1000.0
	_root.add_child(sky)
	# The sun: a swollen disc half behind the wall, and a soft corona round it.
	var sun := MeshInstance3D.new()
	sun.name = "QuarrySun"
	var disc := SphereMesh.new()
	disc.radius = 26.0
	disc.height = 52.0
	disc.radial_segments = 24
	disc.rings = 12
	sun.mesh = disc
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1.6, 0.75, 0.32)
	sm.disable_fog = true
	sun.material_override = sm
	sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sun.position = sun_dir * 540.0 + Vector3.UP * 34.0
	_root.add_child(sun)
	var corona := MeshInstance3D.new()
	corona.name = "QuarrySunHaze"
	var halo := QuadMesh.new()
	halo.size = Vector2(260, 260)
	corona.mesh = halo
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.disable_fog = true
	hm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.55, 0.25, 0.55))
	grad.set_color(1, Color(0.6, 0.2, 0.1, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	hm.albedo_texture = tex
	corona.material_override = hm
	corona.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corona.position = sun_dir * 530.0 + Vector3.UP * 34.0
	_root.add_child(corona)

# ------------------------------------------------------------------ commit

static func _commit() -> void:
	for key in _tools:
		var parts: PackedStringArray = (key as String).split("|")
		var node := MeshInstance3D.new()
		node.name = "Quarry_" + parts[0]
		node.mesh = (_tools[key] as SurfaceTool).commit()
		node.material_override = _mat(parts[0])
		if parts[0] in ["ground", "glow", "water", "dark", "hazard"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(node)
	_tools = {}

# ------------------------------------------------------------------ baked walk links

const LINKS := [
	["pl_se_a", "pl_r2t_a"],
	["pl_r2a_a", "pl_sw_a>pl_se_a.2"],
	["pl_r2t_a", "pl_sw_a>pl_se_a.2"],
	["pl_w_a", "pl_sta_a"],
	["pl_sw_a", "pl_r1t_a"],
	["pl_sta_a", "pl_c_a>pl_w_a.1"],
	["pl_stt_a", "pl_c_a>pl_w_a.1"],
	["r2_spa_a", "r2_sma_a"],
	["r2_spa_a", "r_r2_a"],
	["r2_spa_a", "r_wi1_a"],
	["r2_sma_a", "r_r2_a"],
	["r2_sma_a", "r_r1_a>r_r2_a.2"],
	["r2_smc_a", "r_r1_a>r_r2_a.2"],
	["r2_smb_a", "r_tS_a"],
	["r2_f_a", "r2_g1_a~m2"],
	["r2_g1_a", "r_r2_a"],
	["r1_spa_a", "r1_sma_a"],
	["r1_spa_a", "r_r1_a"],
	["r1_spa_a", "r_r1_a>r_r2_a.1"],
	["r1_spc_a", "r_r1_a>r_r2_a.1"],
	["r1_sma_a", "r_r1_a"],
	["r1_f_a", "r1_g1_a~m2"],
	["r1_g1_a", "r_r1_a"],
	["r3_spa_a", "r3_sma_a"],
	["r3_spa_a", "r_pit1_a"],
	["r3_spa_a", "r_cn_a"],
	["r3_spa_a", "r_tE_a>r_n1_a.1"],
	["r3_spc_a", "r_pit1_a"],
	["r3_spb_a", "r_tE_a"],
	["r3_sma_a", "r_pit1_a"],
	["r3_sma_a", "r_cn_a"],
	["r3_smc_a", "r_cn_a"],
	["r3_smb_a", "s1a_a"],
	["r3_smb_a", "r_wc_a"],
	["r3_f_a", "r3_g1_a~m2"],
	["st_spa_a", "ch_st_a"],
	["st_spb_a", "ch_c_a"],
	["st_f_a", "st_g1_a~m2"],
	["st_g1_a", "ch_st_a"],
	["ch_st_a", "st_g1_a~m1"],
	["r_r1_a", "r1_g1_a~m1"],
	["r_r2_a", "r2_g1_a~m1"],
	["s1t_a", "r_wc_a"],
	["b1_s1_a", "s1_sma_a"],
	["b1_s1_a", "s1_smc_a"],
	["b1_s1_a", "s1_smb_a"],
	["b1_s1_a", "b1_nwa_a>b1_nw_a.2"],
	["s1_sma_a", "s1_smb_a"],
	["s1_sma_a", "b1_s2_a"],
	["s1_sma_a", "b1_nwa_a>b1_nw_a.2"],
	["s1_smc_a", "b1_s2_a"],
	["s1_smc_a", "b1_nw_a"],
	["s1_smb_a", "b1_nw_a"],
	["s1_f_a", "s1_g1_a~m2"],
	["b1_s2_a", "b1_nwa_a>b1_nw_a.2"],
	["b2_s2_a", "s2_sma_a"],
	["b2_s2_a", "s2_smc_a"],
	["b2_s2_a", "s2_smb_a"],
	["b2_s2_a", "b2_nw_a>b2_n1_a.1"],
	["s2_sma_a", "s2_smb_a"],
	["s2_sma_a", "b2_nw_a"],
	["s2_sma_a", "b2_nw_a>b2_n1_a.1"],
	["s2_smc_a", "b2_nw_a"],
	["s2_smc_a", "b2_nw_a>b2_n1_a.1"],
	["s2_smb_a", "b2_nw_a"],
	["s2_f_a", "s2_g1_a~m2"],
	["s2_o_a", "b2_nw_a>b2_n1_a.1"],
	["b2_s3_a", "b2_e2_b"],
	["f_s3_a", "s3_spa_a"],
	["f_s3_a", "s3_spc_a"],
	["f_s3_a", "s3_spb_a"],
	["s3_spa_a", "s3_spb_a"],
	["s3_spa_a", "f_w_a"],
	["s3_spc_a", "f_w_a"],
	["s3_spb_a", "f_w_a"],
	["s3_f_a", "s3_g1_a~m2"],
	["s3_o_a", "f_w_a"],
	["p_wo_a", "p_wg1_a~m1"],
	["p0_w_a", "p_wg1_a~m2"],
	["p_eo1_a", "r_w0_b"],
	["p_eo1_a", "p_eg1a_a~m1"],
	["p_eo1_a", "r_pse_a>r_w0_b.1"],
	["p_eo1_a", "r_w1_b>r_w0_b.2"],
	["p0_e1_a", "p0_nw_a"],
	["p0_e1_a", "p_eg1a_a~m2"],
	["p_eo2_a", "p_eg2a_a~m1"],
	["p_eo2_a", "r_pse_a>r_w0_b.1"],
	["p_eo2_a", "r_w1_b>r_w0_b.1"],
	["p_eo2_a", "r_w1_b>r_w0_b.2"],
	["fb_n_a", "fb_g1_a~m1"],
	["fb_g1_a", "b1_n2_a"],
	["fb_1_a", "fb_g1_a~m2"],
	["fb_s_a", "b1_nwa_b"],
	["fb_s_a", "b1_nwa_b>b1_nw_b.1"],
	["k_w_a", "k_g1_a~m1"],
	["k_m_a", "k_g1_a~m2"],
	["k_e_a", "f_w_b>f_0.1"],
	["r_e0_a", "r_pn_a"],
	["r_w0_a", "p_eo1_b"],
	["r_w0_a", "r_pn_b"],
	["r_pit1_a", "r_cn_a"],
	["r_pit1_a", "r_tE_a>r_n1_a.1"],
	["r_wi2_a", "r_ps_b"],
	["r_wi2_a", "r_wms_b"],
	["r_pn_a", "r_w0_b"],
	["r_pn_a", "r_e1_a>r_e0_a.1"],
	["r_pw_a", "r_pm_a"],
	["r_ps_a", "r_wi2_b"],
	["r_pse_a", "r_w1_b>r_w0_b.1"],
	["r_wms_a", "r_wi2_b"],
	["b1_nwa_a", "fb_s_b"],
	["b1_n2_a", "fb_g1_a~m1"],
	["b2_e2_a", "b2_s3_b"],
	["pl_se_b", "pl_r2t_b"],
	["pl_r2a_b", "pl_sw_b>pl_se_b.2"],
	["pl_r2t_b", "pl_sw_b>pl_se_b.2"],
	["pl_w_b", "pl_sta_b"],
	["pl_sw_b", "pl_r1t_b"],
	["pl_sta_b", "pl_c_b>pl_w_b.1"],
	["pl_stt_b", "pl_c_b>pl_w_b.1"],
	["r2_spa_b", "r2_sma_b"],
	["r2_spa_b", "r_r2_b"],
	["r2_spa_b", "r_wi1_b"],
	["r2_sma_b", "r_r2_b"],
	["r2_sma_b", "r_r1_b>r_r2_b.2"],
	["r2_smc_b", "r_r1_b>r_r2_b.2"],
	["r2_smb_b", "r_tS_b"],
	["r2_f_b", "r2_g1_b~m2"],
	["r2_g1_b", "r_r2_b"],
	["r1_spa_b", "r1_sma_b"],
	["r1_spa_b", "r_r1_b"],
	["r1_spa_b", "r_r1_b>r_r2_b.1"],
	["r1_spc_b", "r_r1_b>r_r2_b.1"],
	["r1_sma_b", "r_r1_b"],
	["r1_f_b", "r1_g1_b~m2"],
	["r1_g1_b", "r_r1_b"],
	["r3_spa_b", "r3_sma_b"],
	["r3_spa_b", "r_pit1_b"],
	["r3_spa_b", "r_cn_b"],
	["r3_spa_b", "r_tE_b>r_n1_b.1"],
	["r3_spc_b", "r_pit1_b"],
	["r3_spb_b", "r_tE_b"],
	["r3_sma_b", "r_pit1_b"],
	["r3_sma_b", "r_cn_b"],
	["r3_smc_b", "r_cn_b"],
	["r3_smb_b", "s1a_b"],
	["r3_smb_b", "r_wc_b"],
	["r3_f_b", "r3_g1_b~m2"],
	["st_spa_b", "ch_st_b"],
	["st_spb_b", "ch_c_b"],
	["st_f_b", "st_g1_b~m2"],
	["st_g1_b", "ch_st_b"],
	["ch_st_b", "st_g1_b~m1"],
	["r_r1_b", "r1_g1_b~m1"],
	["r_r2_b", "r2_g1_b~m1"],
	["s1t_b", "r_wc_b"],
	["b1_s1_b", "s1_sma_b"],
	["b1_s1_b", "s1_smc_b"],
	["b1_s1_b", "s1_smb_b"],
	["b1_s1_b", "b1_nwa_b>b1_nw_b.2"],
	["s1_sma_b", "s1_smb_b"],
	["s1_sma_b", "b1_s2_b"],
	["s1_sma_b", "b1_nwa_b>b1_nw_b.2"],
	["s1_smc_b", "b1_s2_b"],
	["s1_smc_b", "b1_nw_b"],
	["s1_smb_b", "b1_nw_b"],
	["s1_f_b", "s1_g1_b~m2"],
	["b1_s2_b", "b1_nwa_b>b1_nw_b.2"],
	["b2_s2_b", "s2_sma_b"],
	["b2_s2_b", "s2_smc_b"],
	["b2_s2_b", "s2_smb_b"],
	["b2_s2_b", "b2_nw_b>b2_n1_b.1"],
	["s2_sma_b", "s2_smb_b"],
	["s2_sma_b", "b2_nw_b"],
	["s2_sma_b", "b2_nw_b>b2_n1_b.1"],
	["s2_smc_b", "b2_nw_b"],
	["s2_smc_b", "b2_nw_b>b2_n1_b.1"],
	["s2_smb_b", "b2_nw_b"],
	["s2_f_b", "s2_g1_b~m2"],
	["s2_o_b", "b2_nw_b>b2_n1_b.1"],
	["f_s3_b", "s3_spa_b"],
	["f_s3_b", "s3_spc_b"],
	["f_s3_b", "s3_spb_b"],
	["s3_spa_b", "s3_spb_b"],
	["s3_spa_b", "f_w_b"],
	["s3_spc_b", "f_w_b"],
	["s3_spb_b", "f_w_b"],
	["s3_f_b", "s3_g1_b~m2"],
	["s3_o_b", "f_w_b"],
	["p_wo_b", "r_wm_b"],
	["p_wo_b", "p_wg1_b~m1"],
	["p0_w_b", "p_wg1_b~m2"],
	["p_eo1_b", "p_eg1a_b~m1"],
	["p_eo1_b", "r_w1_a>r_w0_a.2"],
	["p_eo1_b", "r_pse_b>r_w0_a.1"],
	["p0_e1_b", "p0_nw_b"],
	["p0_e1_b", "p_eg1a_b~m2"],
	["p_eo2_b", "p_eg2a_b~m1"],
	["p_eo2_b", "r_w1_a>r_w0_a.1"],
	["p_eo2_b", "r_w1_a>r_w0_a.2"],
	["p_eo2_b", "r_pse_b>r_w0_a.1"],
	["fb_n_b", "fb_g1_b~m1"],
	["fb_g1_b", "b1_n2_b"],
	["fb_1_b", "fb_g1_b~m2"],
	["fb_s_b", "b1_nwa_a>b1_nw_a.1"],
	["k_w_b", "k_g1_b~m1"],
	["k_m_b", "k_g1_b~m2"],
	["k_e_b", "f_w_a>f_0.1"],
	["r_nB_b", "ld_l2o_a"],
	["r_nB_b", "ld_l2_spa_a"],
	["r_nB_b", "ld_l2_sma_a"],
	["r_nB_b", "ld_l2_smc_a"],
	["r_e0_b", "r_pn_b"],
	["r_pit1_b", "r_cn_b"],
	["r_pit1_b", "r_tE_b>r_n1_b.1"],
	["br_n_b", "ld_l2o_a"],
	["br_n_b", "ld_l2_spa_a"],
	["br_n_b", "ld_l2_spc_a"],
	["r_pn_b", "r_e1_b>r_e0_b.1"],
	["r_pw_b", "r_pm_b"],
	["r_pse_b", "r_w1_a>r_w0_a.1"],
	["b1_n2_b", "fb_g1_b~m1"],
	["ws_w_a", "ws_n_spa_a"],
	["ws_w_a", "ws_n_spc_a"],
	["ws_e_a", "ws_sin_a"],
	["ws_e_a", "ws_s_spa_a"],
	["ws_e_a", "ws_s_spc_a"],
	["ws_nb_a", "ws_n_spa_a"],
	["ws_nb_a", "ws_n_spc_a"],
	["ws_nb_a", "ws_n_spb_a"],
	["ws_nb_a", "ws_w_a>ws_m_a.1"],
	["ws_n_spa_a", "ws_n_spb_a"],
	["ws_n_spa_a", "ws_w_a>ws_m_a.1"],
	["ws_n_spc_a", "ws_w_a>ws_m_a.1"],
	["ws_n_spb_a", "ws_w_a>ws_m_a.1"],
	["ws_sin_a", "ws_s_spa_a"],
	["ws_sin_a", "ws_s_spc_a"],
	["ws_sin_a", "ws_s_spb_a"],
	["ws_sin_a", "ws_m_a>ws_e_a.1"],
	["ws_s_spa_a", "ws_s_spb_a"],
	["ws_s_spa_a", "ws_m_a>ws_e_a.1"],
	["ws_s_spc_a", "ws_m_a>ws_e_a.1"],
	["ws_s_spb_a", "ws_m_a>ws_e_a.1"],
	["ws_out_a", "ws_din_a"],
	["ws_din_a", "ws_m_a>ws_e_a.1"],
	["ld_e_a", "ld_l2_sma_a"],
	["ld_e_a", "ld_l2_smc_a"],
	["ld_e_a", "ld_l2_smb_a"],
	["ld_l1o_a", "ld_l1g1_a~m1"],
	["ld_l1_spa_a", "ld_l1_spb_a"],
	["ld_l1_spa_a", "ld_l1_sma_a"],
	["ld_l1_sma_a", "ld_l1_smb_a"],
	["ld_l2o_a", "ld_l2g1_a~m1"],
	["ld_l2f_a", "ld_l2g1_a~m2"],
	["ld_l2_spa_a", "ld_l2_spb_a"],
	["ld_l2_spa_a", "ld_l2_sma_a"],
	["ld_l2_sma_a", "ld_l2_smb_a"],
	["ld_l2_smb_a", "ld_e_a>ld_m_a.1"],
	["r_ne_a>r_e1_a.1", "r_e1_a>cr_a.1"],
	["r_w1_a>r_w0_a.2", "r_pse_b>r_w0_a.1"],
	["r_pse_a>r_w0_b.1", "r_w1_b>r_w0_b.2"],
	["r_ne_b>r_e1_b.1", "r_e1_b>cr_b.1"],
	["ws_e_a>r_ne_a.1", "r_ws2_a>r_ne_a.2"],
	["ws_e_a>r_ne_a.2", "r_ws2_a>r_ne_a.3"],
]

