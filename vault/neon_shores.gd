extends "res://vault/night_city.gd"
# Neon Shores: a coastal resort district at dusk. The sea is to the south. From the sand northwards:
# boardwalk, the coastal boulevard, the night club, the restaurant lane, the aquarium and the pool park,
# Flamingo Way, then the quarantine zone, two hotel blocks and the multistorey. The ring road, Flamingo
# Way, the three cross streets and the roof route over the hotels are all kept open for racing later.
# Built as the map loads (not baked): RUNTIME tells vault_builder so.

const RUNTIME := true

const D := preload("res://vault/kickflip_district.gd")
const Blocks := preload("res://vault/neon_blocks.gd")
const Waterfront := preload("res://vault/neon_waterfront.gd")
const Kit := preload("res://vault/neon_kit.gd")
const Palm := preload("res://vault/neon_palm.gd")
const Club := preload("res://vault/neon_club.gd")
const North := preload("res://vault/neon_north.gd")
const More := preload("res://vault/neon_more.gd")
const Traffic := preload("res://civil_traffic.gd")
const Detail := preload("res://vault/neon_detail.gd")

const ART := "res://art/neon/"
const RING_X := 230
const RING_Z := 104
const STREETS := [-125.0, 0.0, 125.0]

# ---------------------------------------------------------------- materials
# Sun-faded painted stucco: the concrete grain under a pastel.
static func stucco(s, tint: Color) -> StandardMaterial3D:
	return D.tex(s, "res://art/tex/concrete.jpg", tint, 5.0, 0.06)

static func planks(s, tint := Color("c89a70")) -> StandardMaterial3D:
	return D.tex(s, "res://vault/sources/Pallet-Texture.png", tint, 3.0)

static func glow(s, color: Color, energy := 1.6) -> StandardMaterial3D:
	return s.m(color, 0.0, 0.4, energy)

# A billboard: one of the painted boards, lit from inside.
static func board(s, i: int, at: Vector3, yaw: float, width: float) -> void:
	var key := ["board", i]
	if not s.mats.has(key):
		var texture: Texture2D = load(ART + "board_%d.png" % i)
		var m := StandardMaterial3D.new()
		m.albedo_texture = texture
		m.emission_enabled = true
		m.emission_texture = texture
		m.emission = Color.BLACK
		m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		m.emission_energy_multiplier = 0.55
		s.mats[key] = m
	var quad := QuadMesh.new()
	quad.size = Vector2(width, width * 0.5)
	var node := MeshInstance3D.new()
	node.name = "Board"
	node.mesh = quad
	node.material_override = s.mats[key]
	node.position = at
	node.rotation.y = yaw
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.root.add_child(node)

# A palm of one of six shapes, with a trunk you bump into.
static func palm(s, kit, at: Vector3, n: int, size := 1.0) -> void:
	var mark := Props.begin(kit)
	kit._place(Palm.ready_in(kit, n), at, n * 2.4, size * 1.05)
	kit.solid(at + Vector3.UP * 2.0 * size, Vector3(0.5, 4.0 * size, 0.5))
	Props.end(mark, "tree")

static func plant(s, kit, at: Vector3, n: int, size := 1.0) -> void:
	var shape: String = ["plant_bush", "plant_bushLarge", "grass_large", "flower_redA"][n % 4]
	kit._place(ART + "nature/%s.glb" % shape, at, n * 1.7, 3.0 * size)

static func boat(s, kit, model: String, at: Vector3, yaw: float, size := 2.0, hull := Vector3.ZERO) -> void:
	kit._place(ART + "boats/%s.glb" % model, at, yaw, size)
	if hull != Vector3.ZERO:
		var turned := hull if absf(cos(yaw)) > 0.7 else Vector3(hull.z, hull.y, hull.x)
		kit.solid(at + Vector3.UP * hull.y * 0.5, turned)

# ---------------------------------------------------------------- graphs
static func path(s, points: Array, roads := false) -> void:
	D.path(s, points, roads)

# ---------------------------------------------------------------- the ground
# The sand runs level to z 134, then dips under the sea.
static func beach_height(_x: float, z: float) -> float:
	return -clampf((z - 134.0) * 0.06, 0.0, 2.8)

# The pool in the park: a metre and a half deep, with walk-in slopes all round.
static func pool_height(x: float, z: float) -> float:
	var edge := minf(minf(x - 150.0, 196.0 - x), minf(z - 32.0, 64.0 - z))
	return -clampf(edge * 0.3, 0.0, 1.4)

static func _ground(s) -> void:
	var paving: StandardMaterial3D = D.paving(s, Color("c9b3a4"))
	D.Skate.slab(s, [-290.0, 290.0, -210.0, 128.0], [[150.0, 196.0, 32.0, 64.0]], -7.0, 0.0, paving)
	D.Skate.field(s, -290.0, 290.0, 128.0, 190.0, 2.0, beach_height, D.tex(s, ART + "sand.jpg", Color("e6d2b8"), 7.0))
	s.box(-290, 290, 190, 420, -9, -6, s.m(Color("1b3f52")))
	D.Skate.field(s, 150.0, 196.0, 32.0, 64.0, 1.0, pool_height, D.tex(s, "res://art/tex/walk.jpg", Color("8fdbe0"), 3.0))
	var edge: StandardMaterial3D = stucco(s, Color("d9c7c2"))
	for d in [-1, 1]:
		s.box(d * 288, d * 290, -210, 128, 0, 3.0, edge)
	s.box(-290, 290, -210, -208, 0, 3.0, edge)

static func _roads(s) -> void:
	var tar: StandardMaterial3D = D.tarmac(s)
	var kerb: StandardMaterial3D = stucco(s, Color("e6d6cf"))
	var line: StandardMaterial3D = glow(s, Color("ffd36b"), 0.35)
	var white: StandardMaterial3D = s.m(Color("eee8da"), 0.0, 0.7, 0.15)
	road_paint(s, RING_X, RING_Z, kerb, line)
	# Flamingo Way, west to east through the middle.
	s.trim(-218, 218, -9, 9, 0.02, 0.05, tar)
	for x in range(-214, 210, 12):
		if absf(x) > 12 and absf(absf(x) - 125.0) > 10:
			s.trim(x, x + 6, -0.15, 0.15, 0.055, 0.07, line)
	# The three cross streets, ring road to ring road.
	for cx: float in STREETS:
		var half := 8.0 if cx == 0.0 else 6.0
		for part: Array in [[-92.0, -9.0], [9.0, 92.0]]:
			s.trim(cx - half, cx + half, part[0], part[1], 0.02, 0.052, tar)
			for z in range(int(part[0]) + 3, int(part[1]) - 5, 11):
				s.trim(cx - 0.15, cx + 0.15, z, z + 5, 0.057, 0.072, line)
		for z: float in [-86.0, -14.0, 14.0, 86.0]:
			for i in int(half):
				s.trim(cx - half + 0.6 + i * 2.0, cx - half + 1.6 + i * 2.0, z - 1.4, z + 1.4, 0.075, 0.09, white)
	# The start line of the someday circuit, and two kickers to one side of the long straights.
	for i in 11:
		for j in 2:
			s.trim(-32.0 + j, -31.0 + j, 93.0 + (i * 2 + j % 2), 94.0 + (i * 2 + j % 2), 0.07, 0.09, white)
	for z in [92.6, 115.4]:
		s.box(-32, -31, z - 0.4, z + 0.4, 0, 8, D.iron(s))
	s.trim(-31.8, -31.2, 92.6, 115.4, 6.6, 8.0, s.m(Color("2b1f4a")))
	for face in [-1, 1]:
		signboard(s, "NEON SHORES  GP", Vector3(-31.5 + face * 0.35, 7.3, 104), 1.0, Color("8affea"), face * PI / 2)
	D.kicker(s, "Boulevard kicker", Vector3(176, 0, 110), Vector3(188, 2.0, 110), 6.0, D.corrugated(s, Color("e2794a")))
	D.kicker(s, "North kicker", Vector3(-70, 0, -110), Vector3(-82, 2.0, -110), 6.0, D.corrugated(s, Color("3fb6b0")))

static func _graphs(s) -> void:
	# A point on every street wherever a route turns off it.
	var turns := {-125.0: [-104, -52, -37, 0, 47, 51, 104], 0.0: [-104, -52, 0, 47, 51, 104], 125.0: [-104, -52, -37, -19, 0, 66, 86, 104]}
	for cx: float in turns:
		path(s, turns[cx].map(func(z): return Vector3(cx, 0.2, z)), true)
	var way := [-230.0, -172.0, -125.0, -117.5, -91.0, -36.0, -9.5, 0.0, 9.5, 36.0, 91.0, 117.5, 125.0, 160.0, 230.0]
	path(s, way.map(func(x): return Vector3(x, 0.2, 0)), true)

# Where a street or a doorway meets the ring road, join it to the circuit's nearest node.
static func _to_ring(s) -> void:
	var mouths := [Vector3(-174, 0.2, 104), Vector3(-125, 0.2, 104), Vector3(0, 0.2, 104), Vector3(64, 0.2, 104), Vector3(125, 0.2, 104),
		Vector3(-125, 0.2, -104), Vector3(0, 0.2, -104), Vector3(125, 0.2, -104),
		Vector3(-230, 0.2, 0), Vector3(-230, 0.2, 51), Vector3(230, 0.2, 0), Vector3(230, 0.2, -52), Vector3(230, 0.2, 68),
		Vector3(-230, 0.2, 104), Vector3(230, 0.2, 104)]
	for at: Vector3 in mouths:
		var best := ""
		var far := INF
		for key: String in s.vnodes:
			if key.begins_with("k"):
				continue
			var p: Vector3 = s.vnodes[key]
			var d := Vector2(p.x - at.x, p.z - at.z).length()
			if d < far:
				far = d
				best = key
		if far > 1.5:
			path(s, [at, s.vnodes[best]], true)
		else:
			path(s, [at, at + Vector3(0, 0, -0.1)], true)

# ---------------------------------------------------------------- the build
# Each neighbourhood is joined into its own few meshes, so lamps only have to light their own.
static func _zone(s, whole: Node3D, name: String) -> Node3D:
	var zone := Node3D.new()
	zone.name = name
	whole.add_child(zone)
	s.root = zone
	return zone

static func build(s) -> Dictionary:
	var whole: Node3D = s.root
	var crowd = preload("res://civilians.gd").new()
	crowd.name = "ShoresCivilians"
	whole.add_child(crowd)

	# Windows, street lamps and finishes shared with Redline City (city_kit.gd), poured last.
	var poured := _zone(s, whole, "City")
	var city = preload("res://vault/city_kit.gd").new(poured, 1313)
	city.setup(s, Kit.new(poured), crowd)
	s.set_meta("city", city)
	var streets := _zone(s, whole, "Streets")
	_ground(s)
	_roads(s)
	circuit(s, RING_X, RING_Z, D.tarmac(s), glow(s, Color("ffd36b"), 0.35))
	_graphs(s)
	# The tar is repoured with the district's ground: patches, wear and wet, not one stretched picture.
	var tar: StandardMaterial3D = D.tarmac(s)
	for node in streets.find_children("*", "MeshInstance3D", true, false):
		var skin = node.material_override if node.material_override != null else node.mesh.surface_get_material(0)
		if skin == tar or (skin is StandardMaterial3D and skin.albedo_texture != null and skin.albedo_texture.resource_path.contains("asphalt")):
			var box: AABB = node.transform * node.get_aabb()
			city.floor_(box.position.x, box.end.x, box.position.z, box.end.z, 0, Color(0.30, 0.29, 0.32), box.end.y)
			node.free()
	tile_boxes(streets)
	s.join_static(streets)

	var parts := [[Blocks, "streetscape"], [Blocks, "hotels"], [Blocks, "garage"], [Blocks, "quarantine"], [Blocks, "club"],
		[Blocks, "lane"], [Blocks, "aquarium"], [Blocks, "park"], [Waterfront, "boardwalk"], [Waterfront, "beach"],
		[Waterfront, "marina"], [Waterfront, "ferry"], [Blocks, "frontage"], [Detail, "pavements"], [Detail, "paint"], [Detail, "ends"],
		[North, "drive"], [North, "gardens"], [North, "interchange"], [North, "court"], [North, "drivein"], [North, "courts"], [North, "roadside"], [North, "halts"],
		[More, "upstairs"], [More, "aquarium"], [More, "seaside"]]
	for part: Array in parts:
		var zone := _zone(s, whole, String(part[1]).capitalize())
		var kit = Kit.new(zone)
		kit.shade = 1.0
		kit.prop_shade = Vector3(0.95, 0.92, 0.9)
		var script: GDScript = part[0]
		script.call(part[1], s, kit, crowd)
		tile_boxes(zone)
		kit.commit()
		s.join_static(zone)
	s.root = poured
	preload("res://vault/neon_city.gd").build(city, s)
	city.commit()
	poured.set_meta("neon", city.neon)
	load("res://vault/redline_city.gd")._pools(s, city.pools)
	# Pale stucco, paving and sand sit near white and burn out in full sun: bring them down a step.
	for mat in s.mats.values():
		if mat is StandardMaterial3D and (not mat.emission_enabled or mat.emission_energy_multiplier < 0.1):
			var light: float = mat.albedo_color.get_luminance()
			if light > 0.45:
				var by := lerpf(1.0, 0.62, clampf((light - 0.45) / 0.45, 0.0, 1.0))
				mat.albedo_color = Color(mat.albedo_color.r * by, mat.albedo_color.g * by, mat.albedo_color.b * by, mat.albedo_color.a)
	More.hours(crowd)

	_to_ring(s)
	var sky := _zone(s, whole, "Skyline")
	skyline(s, 300, 225, true)
	viaduct(s, -156, 24, 284, [-258, -213, -158, -100, -35, 35, 100, 188, 258], glow(s, Color("5fe8ff"), 1.0))
	for side in [-1, 1]:
		portal(s, side, 280.0, -156, 24, stucco(s, Color("b98a9c")), stucco(s, Color("d9c7c2")))
	tile_boxes(sky)
	s.join_static(sky)
	s.root = whole
	# Where a driver in a playable car would keep to, on a map without civilian traffic: the ring road.
	var ring := {}
	for key: String in s.vnodes:
		var p: Vector3 = s.vnodes[key]
		if absf(p.y) < 0.5 and (absf(p.x) > RING_X - 1 or absf(p.z) > RING_Z - 1):
			ring[key] = p
	var loop: Array = s.vedges.filter(func(e): return ring.has(e[0]) and ring.has(e[1]))
	return {"portal_spot": Vector3(85, 1.0, 214), "vehicle_ai_nodes": ring, "vehicle_ai_edges": loop, "civil_traffic": traffic()}

# Everyday cars, keeping right. Every block is driven clockwise, so those loops only ever turn right and
# never meet; the ring road's outer lane runs the other way, and one long loop takes in Coral Drive.
static func traffic() -> Dictionary:
	var routes: Array = []
	var y := 0.06
	var streets := [-RING_X, -125.0, 0.0, 125.0, RING_X]
	var off := [4.5, 3.0, 4.0, 3.0, 4.5]
	for i in 4:
		var x0: float = streets[i] + off[i]
		var x1: float = streets[i + 1] - off[i + 1]
		for z: Array in [[-RING_Z + 4.5, -4.0], [4.0, RING_Z - 4.5]]:
			routes.append(Traffic.lane([Vector3(x0, y, z[0]), Vector3(x1, y, z[0]), Vector3(x1, y, z[1]), Vector3(x0, y, z[1])], 7.0))
	# Close to the middle line, inside the two kickers.
	routes.append(Traffic.lane([Vector3(234.5, y, -105.7), Vector3(-234.5, y, -105.7), Vector3(-234.5, y, 105.7), Vector3(234.5, y, 105.7)], 9.0))
	routes.append(Traffic.lane([Vector3(-265, y, -195), Vector3(265, y, -195), Vector3(265, y, 99.5), Vector3(-265, y, 99.5)], 9.0))
	var crossings: Array = []
	for x: float in streets:
		crossings.append([Vector3(x, y, RING_Z), 15.0])
	return {"routes": routes, "crossings": crossings, "cars": 30, "speed": 9.5, "night": 0.7}
