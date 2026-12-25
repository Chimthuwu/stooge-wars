extends "res://vault/night_city.gd"
# Midnight Interchange: a mountain pass above a stacked expressway city. The roads and the ground's
# height come from midnight_plan.gd (the circuits drive the same points). Built as the map loads.

const RUNTIME := true

const Plan := preload("res://vault/midnight_plan.gd")
const Jp := preload("res://vault/midnight_kit.gd")
const R := preload("res://vault/redline_city.gd")   # its road, sign and lamp builders are shared
const D := preload("res://vault/kickflip_district.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Streets := preload("res://vault/streets.gd")
const CityKit := preload("res://vault/city_kit.gd")
const GreenKit := preload("res://vault/neon_kit.gd")
const Land := preload("res://vault/midnight_land.gd")
const Blocks := preload("res://vault/midnight_blocks.gd")
const Venues := preload("res://vault/midnight_venues.gd")

const X0 := -500.0
const X1 := 500.0
const Z0 := -480.0
const Z1 := 420.0
const UNDER := [-188.0, 18.0, 190.0, 340.0]      # the underground automotive district
const WORKS := [268.0, 374.0, 214.0, 346.0]      # the depot inside the grand circuit's south-east corner

static func neon(s, color: Color, energy := 2.0) -> StandardMaterial3D:
	return s.m(color, 0.0, 0.4, energy)

static func say(s, text: String, at: Vector3, yaw: float, size: float, color: Color) -> void:
	Places.say(s, text, at, yaw, size, color)

static func _zone(s, whole: Node3D, name: String) -> Node3D:
	var zone := Node3D.new()
	zone.name = name
	whole.add_child(zone)
	s.root = zone
	return zone

static func _done(s, zone: Node3D, patch := 200.0) -> void:
	tile_boxes(zone)
	s.join_static(zone, patch, false)

# ---------------------------------------------------------------- roads

const SQUARE := 24.0
static var _squares := {}      # road segments by square of ground: [road, a, b, half]

static func _index(roads: Array) -> void:
	_squares = {}
	for k in roads.size():
		var points: PackedVector3Array = roads[k].points
		var count := points.size()
		for i in range(0, count if roads[k].closed else count - 1):
			var a := points[i]
			var b := points[(i + 1) % count]
			var reach := float(roads[k].half) + 1.6
			for x in range(floori((minf(a.x, b.x) - reach) / SQUARE), floori((maxf(a.x, b.x) + reach) / SQUARE) + 1):
				for z in range(floori((minf(a.z, b.z) - reach) / SQUARE), floori((maxf(a.z, b.z) + reach) / SQUARE) + 1):
					var key := Vector2i(x, z)
					if not _squares.has(key):
						_squares[key] = []
					_squares[key].append([k, a, b, float(roads[k].half)])

# Whether a spot beside one road lies on another at about the same height.
static func _on_other(_roads: Array, self_index: int, p: Vector3) -> bool:
	var at := Vector2(p.x, p.z)
	for seg: Array in _squares.get(Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE)), []):
		if seg[0] == self_index:
			continue
		var a2 := Vector2(seg[1].x, seg[1].z)
		var b2 := Vector2(seg[2].x, seg[2].z)
		var on := Geometry2D.get_closest_point_to_segment(at, a2, b2)
		if on.distance_to(at) < seg[3] - 0.4 and absf(lerpf(seg[1].y, seg[2].y, a2.distance_to(on) / maxf(a2.distance_to(b2), 0.001)) - p.y) < 1.6:
			return true
	return false

static func _road_under(_roads: Array, foot: Vector3, below: float) -> bool:
	var at := Vector2(foot.x, foot.z)
	for seg: Array in _squares.get(Vector2i(floori(foot.x / SQUARE), floori(foot.z / SQUARE)), []):
		if seg[1].y < below and Geometry2D.get_closest_point_to_segment(at, Vector2(seg[1].x, seg[1].z), Vector2(seg[2].x, seg[2].z)).distance_to(at) < seg[3] + 1.6:
			return true
	return false

# Where people cross a guard rail on their way to a door or a path: the rail stands open there.
static var _gates: Array = []

static func _open_gates(s) -> void:
	_gates = []
	for edge: Array in s.edges:
		var a: String = edge[0]
		var b: String = edge[1]
		if a.begins_with("r") != b.begins_with("r"):
			var from: Vector3 = s.nav[a]
			var to: Vector3 = s.nav[b]
			_gates.append([Vector2(from.x, from.z), Vector2(to.x, to.z), minf(from.y, to.y), maxf(from.y, to.y)])

static func _gated(e: Vector3, f: Vector3) -> bool:
	var mid := Vector2(e.x + f.x, e.z + f.z) * 0.5
	var half := Vector2(f.x - e.x, f.z - e.z) * 0.5
	var long := maxf(half.length(), 0.01)
	var a := mid - half * (long + 1.2) / long
	var b := mid + half * (long + 1.2) / long
	return _gates.any(func(g): return e.y > g[2] - 3.0 and e.y < g[3] + 3.0 and Geometry2D.segment_intersects_segment(a, b, g[0], g[1]) != null)

static func _road(s, roads: Array, index: int, land) -> void:
	var road: Dictionary = roads[index]
	var points: PackedVector3Array = road.points
	var n := points.size()
	var lift := 0.02 + index * 0.0015
	var faces := {}
	for key in ["top", "edge", "dash", "under", "rail", "glow", "drain", "wall", "coping", "joint", "screen", "pane"]:
		faces[key] = PackedVector3Array()
	var walked := 0.0
	for i in (n if road.closed else n - 1):
		var j := (i + 1) % n
		var a := points[i]
		var b := points[j]
		var ra := R._side(points, i, road.closed)
		var rb := R._side(points, j, road.closed)
		ra.y = Plan.bank(points, i, road.closed)
		rb.y = Plan.bank(points, j, road.closed)
		var deck: bool = not Plan.grounded(a) or not Plan.grounded(b)
		var wide: float = road.half
		if deck and not road.cut:
			wide = Plan.DECK_WIDTH
		var up := Vector3.UP * lift
		R._quad(faces.top, a - ra * wide + up, a + ra * wide + up, b - rb * wide + up, b + rb * wide + up)
		var mountain := a.z < -42.0
		for side in [-1.0, 1.0]:
			var near := Vector3.UP * (lift + 0.012)
			R._quad(faces.edge, a + ra * side * (wide - 0.55) + near, a + ra * side * (wide - 0.3) + near, b + rb * side * (wide - 0.55) + near, b + rb * side * (wide - 0.3) + near)
		if int(walked / 3.0) % 3 == 0 and not road.cut:
			var near := Vector3.UP * (lift + 0.012)
			R._quad(faces.dash, a - ra * 0.14 + near, a + ra * 0.14 + near, b - rb * 0.14 + near, b + rb * 0.14 + near)
		if deck and not road.cut and i % 9 == 4:       # an expansion joint
			var near := Vector3.UP * (lift + 0.008)
			var along := (b - a).normalized() * 0.32
			R._quad(faces.joint, a - ra * wide + near, a + ra * wide + near, a - ra * wide + along + near, a + ra * wide + along + near)
		walked += a.distance_to(b)
		if road.cut and road.name != "bay":
			continue
		var deep_a := Vector3.UP * minf(1.0, a.y)
		var deep_b := Vector3.UP * minf(1.0, b.y)
		if deck:
			R._quad(faces.under, a + ra * wide - deep_a, a - ra * wide - deep_a, b + rb * wide - deep_b, b - rb * wide - deep_b)
		for side in [-1.0, 1.0]:
			var e: Vector3 = a + ra * side * wide
			var f: Vector3 = b + rb * side * wide
			if deck:
				R._quad(faces.under, e - deep_a, e, f - deep_b, f)
			var fenced: bool = (deck and (a.y > 0.9 or b.y > 0.9)) or (mountain and road.name != "street" and Plan.tunnelled(a.x, a.z, 4.0) < 0)
			var reach: Vector3 = ra * side * (0.2 if deck else 0.5)
			if fenced and not [e, (e + f) * 0.5, f].any(func(q): return _on_other(roads, index, q + reach)):
				if deck:
					R._quad(faces.rail, e, e + Vector3.UP * 1.15, f, f + Vector3.UP * 1.15)
					# Sound screens where people live next door: steel to the waist, clear above.
					var homes: bool = (e.z > 385.0 and absf(e.x) < 300.0 and not Plan.BAYS.any(func(q): return e.x > q[0].x - 8.0 and e.x < q[1].x + 8.0)) or (a.z < -10.0 and e.z > a.z and e.x > -190.0 and e.x < 225.0 and a.y > 12.5 and not (e.x > 80.0 and e.x < 200.0))
					if homes and road.name == "wangan":
						R._quad(faces.screen, e + Vector3.UP * 1.3, e + Vector3.UP * 2.1, f + Vector3.UP * 1.3, f + Vector3.UP * 2.1)
						R._quad(faces.pane, e + Vector3.UP * 2.1, e + Vector3.UP * 3.7, f + Vector3.UP * 2.1, f + Vector3.UP * 3.7)
						R._quad(faces.screen, e + Vector3.UP * 3.7, e + Vector3.UP * 3.85, f + Vector3.UP * 3.7, f + Vector3.UP * 3.85)
						R._quad(faces.screen, e, e + Vector3.UP * 3.8, e + (f - e).normalized() * 0.16, e + (f - e).normalized() * 0.16 + Vector3.UP * 3.8)
					R._quad(faces.glow, e + Vector3.UP * 1.15, e + Vector3.UP * 1.3, f + Vector3.UP * 1.15, f + Vector3.UP * 1.3)
				elif not _gated(e, f):
					# A steel guard rail on posts; what can be hit is the band itself.
					var out: Vector3 = ra * side * 0.5
					R._quad(faces.rail, e + out + Vector3.UP * 0.45, e + out + Vector3.UP * 0.95, f + out + Vector3.UP * 0.45, f + out + Vector3.UP * 0.95)
					if i % 2 == 0:
						var post: Vector3 = e + out
						R._quad(faces.coping, post, post + Vector3.UP * 0.9, post + (f - e).normalized() * 0.2, post + (f - e).normalized() * 0.2 + Vector3.UP * 0.9)
						if i % 4 == 0:
							B.add_detail(s.root, "Reflector", post + Vector3.UP * 0.92, Vector3(0.14, 0.14, 0.14), neon(s, Color("ffae35"), 1.8))
			if mountain and not road.cut and road.name != "street" and Plan.tunnelled(a.x, a.z, 8.0) < 0:
				var g: Vector3 = a + ra * side * (wide + 0.9)
				var h: Vector3 = b + rb * side * (wide + 0.9)
				if not _on_other(roads, index, g):
					var low := Vector3.UP * 0.006
					R._quad(faces.drain, g - ra * side * 0.3 + low, g + ra * side * 0.3 + low, h - rb * side * 0.3 + low, h + rb * side * 0.3 + low)
				# Where the hill stands well above the road, a retaining wall holds it back.
				var probe: Vector3 = a + ra * side * (wide + 17.0)
				var rise: float = land.ground(probe.x, probe.z) - a.y
				var foot: Vector3 = a + ra * side * (wide + 6.6)
				var next: Vector3 = b + rb * side * (wide + 6.6)
				if rise > 3.5 and not _on_other(roads, index, foot) and not _on_other(roads, index, next):
					var tall := Vector3.UP * minf(rise * 0.6, 4.5)
					R._quad(faces.wall, foot, foot + tall, next, next + tall)
					R._quad(faces.coping, foot + tall, foot + tall + Vector3.UP * 0.3, next + tall, next + tall + Vector3.UP * 0.3)
		# A pillar under the deck now and then, never standing in a street below.
		if deck and i % 9 == 0 and a.y > 4.0:
			for side in [-1.0, 1.0]:
				var foot: Vector3 = a + ra * side * (wide - 1.4)
				if not Plan.bridged(a) and not _road_under(roads, foot, a.y - 2.5):
					s.box(foot.x - 0.9, foot.x + 0.9, foot.z - 0.9, foot.z + 0.9, 0.0, a.y - 1.0, D.concrete(s, Color("85828f")))
			B.add_detail(s.root, "CrossBeam", a + Vector3.DOWN * 1.35, Vector3((wide - 0.6) * 2.0, 0.7, 1.4), D.concrete(s, Color("6f6c7c")), Vector3(0, atan2(-ra.z, ra.x), 0))
	var tar: StandardMaterial3D = D.tarmac(s).duplicate()
	tar.albedo_color = Color(tar.albedo_color * 0.62, 1.0)      # old, dark asphalt
	R._mesh(s, faces.top, tar, true, "Road%d" % index)
	R._mesh(s, faces.edge, neon(s, Color("e9e4d8"), 0.3), false, "Edge%d" % index)
	var paint: StandardMaterial3D = neon(s, Color("ffb52f"), 0.45)
	if not faces.dash.is_empty():
		R._mesh(s, faces.dash, paint, false, "Dash%d" % index)
	if not faces.under.is_empty():
		R._mesh(s, faces.under, D.concrete(s, Color("6f6c7c")), true, "Deck%d" % index)
	if not faces.rail.is_empty():
		R._mesh(s, faces.rail, s.m(Color("aeb0ba"), 0.6, 0.45), true, "Rail%d" % index)
	if not faces.joint.is_empty():
		R._mesh(s, faces.joint, s.m(Color("17181c"), 0.4, 0.6), false, "Joints%d" % index)
	if not faces.screen.is_empty():
		R._mesh(s, faces.screen, s.m(Color("8f959c"), 0.4, 0.5), false, "Screens%d" % index)
		var pane := StandardMaterial3D.new()
		pane.albedo_color = Color(0.55, 0.66, 0.70, 0.22)
		pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pane.cull_mode = BaseMaterial3D.CULL_DISABLED
		pane.roughness = 0.1
		R._mesh(s, faces.pane, pane, false, "Panes%d" % index)
	if not faces.glow.is_empty():
		R._mesh(s, faces.glow, neon(s, Color("ff9a3c"), 1.3), false, "Glow%d" % index)
	if not faces.drain.is_empty():
		R._mesh(s, faces.drain, s.m(Color("14151c"), 0.0, 0.9), false, "Drain%d" % index)
	if not faces.wall.is_empty():
		R._mesh(s, faces.wall, D.concrete(s, Color("8a8577")), true, "Retaining%d" % index)
	if not faces.coping.is_empty():
		R._mesh(s, faces.coping, s.m(Color("5b5964"), 0.2, 0.8), false, "Coping%d" % index)

# ---------------------------------------------------------------- tunnels

static func _tunnels(s) -> void:
	var wall: StandardMaterial3D = D.concrete(s, Color("8d8a82"))
	var portal: StandardMaterial3D = D.concrete(s, Color("76737d"))
	var lamp: StandardMaterial3D = neon(s, Color("ffb45a"), 2.6)
	var green: StandardMaterial3D = neon(s, Color("3dff8a"), 1.8)
	for t in Plan.TUNNELS.size():
		var from: Vector2 = Plan.TUNNELS[t][0]
		var to: Vector2 = Plan.TUNNELS[t][1]
		var y: float = Plan.TUNNELS[t][2]
		var along := Vector3(to.x - from.x, 0, to.y - from.y).normalized()
		var across := along.cross(Vector3.UP)
		var length := from.distance_to(to)
		var start := Vector3(from.x, y, from.y)
		# A box of length `along` and width `across`, placed at (u metres in, v metres to the side).
		var slab := func(u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, mat: StandardMaterial3D) -> void:
			var p: Vector3 = start + along * u0 + across * v0
			var q: Vector3 = start + along * u1 + across * v1
			s.box(minf(p.x, q.x), maxf(p.x, q.x), minf(p.z, q.z), maxf(p.z, q.z), y + y0, y + y1, mat)
		var half: float = Plan.WIDTH + 0.8
		# One wall is solid; the other has two doors into a maintenance corridor and a plant room.
		slab.call(0.0, length, -half - 0.8, -half, -0.2, 7.0, wall)
		var doors := [length * 0.22, length * 0.74]
		var edges := [0.0, doors[0] - 1.4, doors[0] + 1.4, doors[1] - 1.4, doors[1] + 1.4, length]
		for k in [0, 2, 4]:
			slab.call(edges[k], edges[k + 1], half, half + 0.6, -0.2, 7.0, wall)
		for u: float in doors:
			slab.call(u - 1.4, u + 1.4, half, half + 0.6, 3.0, 7.0, wall)
			slab.call(u - 1.4, u - 1.3, half - 0.06, half, 0.0, 3.0, green)
			slab.call(u + 1.3, u + 1.4, half - 0.06, half, 0.0, 3.0, green)
			var sign_at: Vector3 = start + along * u + across * (half - 0.15) + Vector3.UP * 3.5
			say(s, "EXIT", sign_at, atan2(-across.x, -across.z), 0.6, Color("3dff8a"))
		slab.call(0.0, length, half + 0.6, half + 5.4, -0.2, -0.02, portal)
		slab.call(0.0, length, half + 5.4, half + 6.0, -0.2, 7.0, wall)
		slab.call(length * 0.5 - 0.3, length * 0.5 + 0.3, half + 0.6, half + 3.4, 0.0, 3.4, wall)
		for k in 3:
			slab.call(length * 0.56 + k * 3.0, length * 0.56 + k * 3.0 + 2.0, half + 3.8, half + 5.4, 0.0, 2.2, D.iron(s, Color("4c6a72")))
		slab.call(0.0, length, -half - 0.8, half + 6.0, 7.0, 7.8, wall)
		slab.call(0.0, length, half + 2.8, half + 3.0, 6.85, 6.98, neon(s, Color("dff4ff"), 1.6))
		for u in range(5, int(length), 7):
			for v: float in [-half + 2.0, half - 2.0]:
				slab.call(u, u + 2.4, v - 0.25, v + 0.25, 6.86, 6.98, lamp)
		for v: float in [-half + 0.02, half - 0.12]:
			var a: Vector3 = start + along * 0.0 + across * v + Vector3.UP * 1.1
			var b: Vector3 = start + along * length + across * (v + 0.1) + Vector3.UP * 1.35
			s.trim(minf(a.x, b.x), maxf(a.x, b.x), minf(a.z, b.z), maxf(a.z, b.z), a.y, b.y, neon(s, Color("ffb45a"), 1.4))
		for u in range(16, int(length), 26):
			var fan: Vector3 = start + along * u + Vector3.UP * 6.3
			var tube := B.add_detail_cylinder(s.root, "Fan", fan, 0.75, 0.75, 2.4, s.m(Color("9aa0aa"), 0.7, 0.35))
			tube.basis = Basis.looking_at(across, Vector3.UP).rotated(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, PI / 2)
		# The portals: a concrete face with an arch of lamps and the tunnel's name.
		for end in [0.0, length]:
			var out := -1.0 if end == 0.0 else 1.0
			var u0: float = minf(end, end + out * 3.0)
			var u1: float = maxf(end, end + out * 3.0)
			slab.call(u0, u1, half, half + 8.0, -0.2, 11.0, portal)
			slab.call(u0, u1, -half - 8.0, -half, -0.2, 11.0, portal)
			slab.call(u0, u1, -half, half, 7.0, 11.0, portal)
			var face_u: float = end + out * 3.06
			slab.call(minf(face_u, face_u + out * 0.1), maxf(face_u, face_u + out * 0.1), -half, half, 7.0, 7.25, lamp)
			var name_at: Vector3 = start + along * (end + out * 3.2) + Vector3.UP * 9.0
			say(s, ["KAZE TUNNEL", "YAMA TUNNEL"][t], name_at, atan2(along.x * out, along.z * out), 1.4, Color("ffd27a"))

# ---------------------------------------------------------------- signs, lamps and road furniture

static func _sign_gantry(s, at: Vector3, yaw: float, half: float, text: String) -> void:
	var pole: StandardMaterial3D = s.m(Color("2b2f3e"), 0.6, 0.45)
	var across := Vector3(cos(yaw), 0, -sin(yaw))
	for side in [-1.0, 1.0]:
		var foot: Vector3 = at + across * side * (half + 0.4)
		s.box(foot.x - 0.25, foot.x + 0.25, foot.z - 0.25, foot.z + 0.25, at.y - 0.2, at.y + 8.4, pole)
	B.add_detail(s.root, "Beam", at + Vector3.UP * 8.2, Vector3(half * 2.0 + 0.8, 0.35, 0.35), pole, Vector3(0, yaw, 0))
	B.add_detail(s.root, "Board", at + Vector3.UP * 7.15, Vector3(half * 1.7, 1.8, 0.2), s.m(Color("0d3f30"), 0.2, 0.6, 0.45), Vector3(0, yaw, 0))
	var ahead := Vector3(sin(yaw), 0, cos(yaw))
	for face in [1.0, -1.0]:
		say(s, text, at + Vector3.UP * 7.15 + ahead * face * 0.14, yaw + (0.0 if face > 0 else PI), 0.85, Color("eafff4"))

static func _furniture(s, roads: Array, near: Dictionary) -> void:
	for g: Array in [[Vector3(60, 13, 380), PI / 2, "SHUTO LINE   WANGAN  >"], [Vector3(250, 13, 380), PI / 2, "EAST LOOP  2 km    KAZE TUNNEL"],
			[Vector3(80, 13, -20), PI / 2, "<  KAZE TUNNEL    WEST LOOP"], [Vector3(-430, 13, 310), 0.0, "TOLL  •  ETC ONLY"],
			[Vector3(120, 0, -60), PI / 2, "TOUGE PASS  ^    VILLAGE"], [Vector3(390, 0, 60), 0.0, "WORKS DEPOT    RAMP  >"],
			[Vector3(-180, 24, -171), 0.0, "YAMA PASS   SUMMIT 3 km"]]:
		var at: Vector3 = g[0]
		if at == Vector3(-180, 24, -171):
			at = Vector3(-80, 24, -182)
		_sign_gantry(s, at, g[1], Plan.DECK_WIDTH if at.y > 0.25 and not Plan.grounded(at) else Plan.WIDTH, g[2])
	# The toll station on the west ramp: a canopy of lit lanes overhead and a booth on each verge.
	var roof: StandardMaterial3D = s.m(Color("39435a"), 0.4, 0.5)
	for x in [-440.2, -419.8]:
		s.box(x - 0.55, x + 0.55, 296, 304, 12.6, 16.4, s.m(Color("c9c6d6"), 0.2, 0.5))
		s.trim(x - 0.6, x + 0.6, 296.5, 303.5, 14.2, 15.4, neon(s, Color("bfe8ff"), 1.0))
		s.box(x - 0.3, x + 0.3, 299.7, 300.3, 16.4, 20.0, roof)
	B.add_detail(s.root, "TollRoof", Vector3(-430, 20.2, 300), Vector3(24, 0.5, 11), roof)
	for x in [-434.5, -425.5]:
		B.add_detail(s.root, "TollLamp", Vector3(x, 19.9, 300), Vector3(2.6, 0.12, 0.6), neon(s, Color("3dff8a"), 2.0))
	say(s, "MIDNIGHT  TOLL", Vector3(-430, 21.3, 305.6), 0.0, 1.3, Color("ffd27a"))
	say(s, "MIDNIGHT  TOLL", Vector3(-430, 21.3, 294.4), PI, 1.3, Color("ffd27a"))
	# Emergency telephones in the lay-bys.
	for bay: Array in Plan.BAYS:
		var mid: Vector3 = (bay[0] + bay[1]) * 0.5
		var mark := Props.begin(s)
		s.box(mid.x - 0.3, mid.x + 0.3, mid.z + 3.2, mid.z + 3.7, 13.0, 14.6, s.m(Color("d9861f"), 0.2, 0.5))
		B.add_detail(s.root, "Phone", mid + Vector3(0, 1.85, 3.45), Vector3(0.7, 0.4, 0.5), neon(s, Color("ffb52f"), 1.8))
		say(s, "SOS", mid + Vector3(0, 2.4, 3.2), PI, 0.5, Color("ffd27a"))
		Props.end(mark, "road_sign")
	# Street lamps: tall on the city's roads, fewer and warmer up the mountain.
	var pole: StandardMaterial3D = s.m(Color("2a2d3c"), 0.6, 0.45)
	var pools: Array = []
	var side := 1.0
	for road in roads:
		if road.cut:
			continue
		var points: PackedVector3Array = road.points
		var walked := 0.0
		var k := 0
		for i in points.size() - 1:
			walked += points[i].distance_to(points[i + 1])
			if walked < (34.0 if points[i].z > -42.0 else 40.0):
				continue
			walked = 0.0
			side = -side
			k += 1
			var p := points[i]
			if Plan.tunnelled(p.x, p.z, 10.0) >= 0:
				continue
			var right := R._side(points, i, road.closed)
			var deck := not Plan.grounded(p)
			var foot := p + right * side * ((Plan.DECK_WIDTH + 0.35) if deck else (float(road.half) + 1.3))
			if (not deck and Plan.Line.clearance(near, foot.x, foot.z) < 0.8) or _on_other(roads, roads.find(road), foot) or (deck and _road_under(roads, foot, foot.y - 2.5)):
				continue
			var mark := Props.begin(s)
			s.box(foot.x - 0.13, foot.x + 0.13, foot.z - 0.13, foot.z + 0.13, foot.y - 0.3, foot.y + 7.5, pole)
			var head := foot - right * side * 2.2 + Vector3.UP * 7.5
			var turn := Vector3(0, atan2(right.x, right.z), 0)
			B.add_detail(s.root, "Arm", (foot + Vector3.UP * 7.5 + head) * 0.5, Vector3(0.14, 0.12, 2.3), pole, turn)
			var warm := p.z < -42.0 or k % 3 != 0
			B.add_detail(s.root, "Lamp", head, Vector3(0.6, 0.18, 0.9), neon(s, Color("ffc27a") if warm else Color("bfe8ff"), 2.4), turn)
			pools.append([Vector3(head.x, p.y, head.z), warm])
			Props.end(mark, "lamp", [Vector3(head.x, p.y, head.z)])
	R._pools(s, pools)

# ---------------------------------------------------------------- under the city deck

static func _underground(s) -> void:
	var x0: float = UNDER[0]
	var x1: float = UNDER[1]
	var z0: float = UNDER[2]
	var z1: float = UNDER[3]
	var concrete: StandardMaterial3D = D.concrete(s, Color("6b6878"))
	var white: StandardMaterial3D = neon(s, Color("e8f4ff"), 1.7)
	# One great roof, walkable on top, on a grid of columns.
	s.box(x0, x1, z0, z1, 6.4, 7.0, concrete)
	var x := x0 + 1.0
	while x <= x1:
		var z := z0 + 1.0
		while z <= z1:
			s.box(x - 0.6, x + 0.6, z - 0.6, z + 0.6, 0.0, 6.4, concrete)
			s.trim(x - 0.64, x + 0.64, z - 0.64, z + 0.64, 1.0, 1.3, neon(s, Color("ffb52f"), 0.8))
			z += 37.0
		x += 34.0
	var lx := x0 + 17.0
	while lx < x1:
		s.trim(lx - 0.25, lx + 0.25, z0 + 6, z1 - 6, 6.28, 6.4, white)
		lx += 34.0
	for edge: Array in [[x0, x1, z0, z0 + 0.5], [x0, x1, z1 - 0.5, z1], [x0, x0 + 0.5, z0, z1], [x1 - 0.5, x1, z0, z1]]:
		s.trim(edge[0] - 0.05, edge[1] + 0.05, edge[2] - 0.05, edge[3] + 0.05, 6.55, 6.8, neon(s, Color("ff3f8f"), 1.6))
	# Stairs to the roof at two corners, and a low parapet with gaps at the stairheads.
	for stair: Array in [[Vector3(x0 + 4.0, 0, z0 - 3.0), 1.0], [Vector3(x1 - 4.0, 0, z1 + 3.0), -1.0]]:
		var bottom: Vector3 = stair[0]
		var top := bottom + Vector3(17.0 * stair[1], 7.0, 0)
		s.flight("Roof stairs", bottom, top, 4.0, D.iron(s))
		s.box(minf(top.x, top.x + 6.0 * stair[1]), maxf(top.x, top.x + 6.0 * stair[1]), minf(top.z - 2.0 * signf(top.z - z0 - 10.0), z0 if top.z < z0 + 10 else z1) - 0.0, maxf(top.z - 2.0 * signf(top.z - z0 - 10.0), z0 if top.z < z0 + 10 else z1), 6.5, 7.0, concrete)
	for edge: Array in [[x0 + 30.0, x1, z0, z0 + 0.3], [x0, x1 - 30.0, z1 - 0.3, z1], [x0, x0 + 0.3, z0, z1], [x1 - 0.3, x1, z0, z1]]:
		s.box(edge[0], edge[1], edge[2], edge[3], 7.0, 8.0, concrete)
	for k in 7:
		var px := x0 + 24.0 + k * 27.0
		s.box(px - 2.5, px + 2.5, z0 + 60.0 + (k % 2) * 30.0, z0 + 62.0 + (k % 2) * 30.0, 7.0, 8.2 + (k % 3), D.iron(s, Color("555c6c")))
	var tag := 0
	x = x0 + 1.0
	while x <= x1:
		var z := z0 + 1.0
		while z <= z1:
			tag += 1
			say(s, "%s-%02d" % ["ABCD"[tag % 4], tag], Vector3(x, 3.6, z - 0.66), PI, 0.5, Color("ffd27a"))
			say(s, "%s-%02d" % ["ABCD"[tag % 4], tag], Vector3(x, 3.6, z + 0.66), 0.0, 0.5, Color("ffd27a"))
			z += 37.0
		x += 34.0
	# Roof beams and a lit yellow lane down the middle.
	var beam := x0 + 9.0
	while beam < x1:
		s.trim(beam, beam + 0.5, z0 + 0.5, z1 - 0.5, 5.9, 6.4, concrete)
		beam += 17.0

# The city goes on to the south and along both sides as far as the mountain; Land.build does the rest.
static func _far(s, whole: Node3D) -> void:
	var sky := _zone(s, whole, "Skyline")
	skyline(s, 530, 450, false)
	var north := sky.get_child(0)
	sky.remove_child(north)
	north.free()
	for row in sky.get_children():
		for part: Node3D in row.get_children():
			if (row.transform * part.position).z < -18.0:
				part.free()
	tile_boxes(sky)
	s.join_static(sky, 700.0, false)
	var edge := _zone(s, whole, "Edge")
	var wall: StandardMaterial3D = D.concrete(s, Color("575466"))
	s.box(X0 - 2, X0, -44, Z1, -4, 6, wall)
	s.box(X1, X1 + 2, -44, Z1, -4, 6, wall)
	s.box(X0, X1, Z1, Z1 + 2, -4, 6, wall)
	# Nothing to see where the mountain goes on, but nobody walks off it.
	for shut: Array in [[Vector3(X0 - 1, 60, -262), Vector3(2, 160, 440)], [Vector3(X1 + 1, 60, -262), Vector3(2, 160, 440)], [Vector3(0, 110, Z0 - 1), Vector3(1004, 180, 2)]]:
		var body := StaticBody3D.new()
		body.name = "Boundary"
		body.position = shut[0]
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = shut[1]
		shape.shape = solid
		body.add_child(shape)
		edge.add_child(body)
	tile_boxes(edge)

# ---------------------------------------------------------------- the whole district

static func build(s) -> Dictionary:
	var whole: Node3D = s.root
	var roads := Plan.roads()
	var everything := Plan.Line.index(roads)
	_index(roads)

	var land := Land.new()
	land.build(_zone(s, whole, "Land"), Plan.noise(), Plan.ground_index(roads))

	var works := _zone(s, whole, "Furniture")
	_furniture(s, roads, everything)
	_done(s, works, 260.0)
	var tunnels := _zone(s, whole, "Tunnels")
	_tunnels(s)
	_done(s, tunnels, 160.0)

	var crowd = preload("res://civilians.gd").new()
	crowd.name = "MidnightCivilians"
	whole.add_child(crowd)
	var built := _zone(s, whole, "Blocks")
	var models = GreenKit.new(built)
	var city: CityKit = CityKit.new(built, 1187)
	city.setup(s, models, crowd)
	city.at(0, 0, 0)
	city.floor_(X0, X1, -46.0, Z1, CityKit.ASPHALT, Color(0.27, 0.27, 0.28), 0.0)
	Blocks.build(city)
	city.at(0, 0, 0)
	land.root = whole.get_node("Land")
	land.stream(city.mats.water, city)
	var path: Array = land.trail(city)
	var places := _zone(s, whole, "Venues")
	Venues.build(city, s, land)
	Venues.people(city, everything)
	_done(s, places, 200.0)
	s.root = built
	city.commit()
	models.commit()
	tile_boxes(city.cars_root)
	s.join_static(city.cars_root, 260.0, false)
	built.set_meta("neon", city.neon)
	R._pools(s, city.pools)
	land.forest(everything)

	var under := _zone(s, whole, "Underground")
	_underground(s)
	_done(s, under, 130.0)
	_far(s, whole)
	s.root = whole

	R._graphs(s, roads, s.get_meta("doors", []))
	_paths(s, path)
	_open_gates(s)
	var tar := _zone(s, whole, "Roads")
	for i in roads.size():
		_road(s, roads, i, land)
	_done(s, tar, 220.0)
	s.root = whole
	_loot(s, roads)
	if ResourceLoader.exists("res://vault/midnight_walkways.gd"):
		R._walkways(s, "res://vault/midnight_walkways.gd")

	return {"civil_traffic": _civil(), "large": true}

# The ways about on foot that are not roads: [points, joined to the street at the start, at the end].
# Two ways that share a point meet there.
static func _paths(s, trail: Array) -> void:
	var lists := [
		[[Vector3(63, 0.2, -70), Vector3(63, 0.2, -93), Vector3(63, 6.2, -108), Vector3(63, 6.2, -120)], true, false],
		[[Vector3(-184, 0.2, 172), Vector3(-184, 0.2, 187), Vector3(-167, 7.2, 187), Vector3(-164, 7.2, 196), Vector3(-90, 7.2, 215), Vector3(-10, 7.2, 296), Vector3(1, 7.2, 334), Vector3(-3, 7.2, 343), Vector3(14, 0.2, 343), Vector3(18, 0.2, 348), Vector3(26, 0.2, 348)], true, true],
		[[Vector3(-90, 7.2, 215), Vector3(-155, 7.2, 250), Vector3(-154, 7.2, 297.6), Vector3(-150.4, 7.2, 297.6), Vector3(-136, 13.2, 297.6), Vector3(-133.5, 13.2, 298), Vector3(-133.5, 13.2, 301.8), Vector3(-155, 13.2, 301.8), Vector3(-155, 13.2, 328), Vector3(-155, 13.2, 356)], false, true],
		[[Vector3(18, 0.2, 348), Vector3(-0.5, 0.2, 348), Vector3(-0.5, 0.2, 352.4), Vector3(2.4, 0.2, 352.4), Vector3(17, 6.7, 352.4), Vector3(19, 6.7, 353.4), Vector3(19, 6.7, 356), Vector3(17, 6.7, 356.2), Vector3(2.4, 13.2, 356.2), Vector3(-5, 13.2, 356.2), Vector3(-28, 13.2, 358)], false, true],
		[[Vector3(258, 0.2, 290), Vector3(291, 0.2, 290), Vector3(291, 0.2, 287), Vector3(291, 7.2, 269), Vector3(300, 7.2, 247), Vector3(342, 7.2, 247), Vector3(351, 7.2, 269), Vector3(351, 0.2, 287), Vector3(351, 0.2, 290), Vector3(320, 0.2, 290), Vector3(291, 0.2, 290)], true, false],
		[[Vector3(40, 56.2, -376), Vector3(40, 56.2, -345), Vector3(40, 56.2, -330), Vector3(34, 56.2, -318), Vector3(44, 56.2, -318), Vector3(50, 57.7, -318), Vector3(60, 57.7, -314)], true, false],
		[[Vector3(-4, 0.2, -66), Vector3(-4, 0.2, -93), Vector3(-4, 0.2, -120)] + trail + [Vector3(34, 56.2, -318)], true, false],
		[[Vector3(72, 0.2, -56), Vector3(72, 0.2, -47.6), Vector3(77.5, 0.2, -47.6), Vector3(100, 9.6, -47.6), Vector3(120, 9.6, -47.3), Vector3(142, 9.6, -47.3), Vector3(142, 9.6, -60), Vector3(142, 9.6, -73.2), Vector3(144.6, 9.6, -73.3), Vector3(166.8, 0.2, -73.3), Vector3(171, 0.2, -70)], true, true],
		[[Vector3(142, 9.6, -47.3), Vector3(160, 9.6, -47.3), Vector3(176, 9.6, -47.3)], false, false],
		[[Vector3(214, 0.2, -52), Vector3(210, 0.2, -47), Vector3(208, 0.2, -33), Vector3(202.5, 0.2, -33), Vector3(180, 9.6, -33), Vector3(150, 9.6, -33.2), Vector3(110, 9.6, -33.2)], true, false],
		[[Vector3(196, 0.2, -66), Vector3(196, 0.2, -93), Vector3(196, 0.2, -120), Vector3(196, 0.2, -133.4), Vector3(200, 0.2, -133.4), Vector3(212, 5.2, -133.4), Vector3(213.8, 5.2, -133.6), Vector3(213.8, 5.2, -138.4), Vector3(235, 5.2, -138.4), Vector3(235, 5.2, -153.4),
			Vector3(238, 5.2, -153.4), Vector3(252, 11.2, -153.4), Vector3(253.7, 11.2, -153.6), Vector3(253.7, 11.2, -158.4), Vector3(222, 11.2, -158.4), Vector3(222, 11.2, -173.4), Vector3(214, 11.2, -173.4), Vector3(200, 17.2, -173.4), Vector3(198.2, 17.2, -173.6), Vector3(198.2, 17.2, -178.8), Vector3(250, 17.2, -178.8), Vector3(299.8, 17.2, -178.8), Vector3(299.8, 17.2, -173.6), Vector3(298, 17.2, -173.4), Vector3(284, 11.2, -173.4)], true, false],
		[[Vector3(213.8, 5.2, -138.4), Vector3(180, 5.2, -138.4), Vector3(156, 5.2, -138.4)], false, false],
		[[Vector3(235, 5.2, -138.4), Vector3(260, 5.2, -138.4), Vector3(286.2, 5.2, -138.4), Vector3(286.2, 5.2, -133.6), Vector3(288, 5.2, -133.4), Vector3(300, 0.2, -133.4), Vector3(303, 0.2, -120)], false, false],
		[[Vector3(306, 0.2, 53), Vector3(301.7, 0.2, 41), Vector3(301.7, 0.2, 35), Vector3(301.7, 6.7, 20), Vector3(303, 6.7, 18), Vector3(304.8, 6.7, 19.6), Vector3(304.8, 13.2, 35), Vector3(303, 13.2, 36.4), Vector3(297, 13.2, 36.4), Vector3(297, 13.2, 14), Vector3(286, 13.2, 14), Vector3(286, 13.2, 4), Vector3(286, 13.2, -7)], true, true],
		[[Vector3(303, 6.7, 18), Vector3(293, 6.7, 18), Vector3(293, 6.7, 24), Vector3(272, 6.7, 24), Vector3(248, 6.7, 24)], false, false],
		[[Vector3(286, 13.2, 4), Vector3(258, 13.2, 4), Vector3(258, 13.2, 8.2), Vector3(262.4, 13.2, 8.2), Vector3(274.8, 18.2, 8.2), Vector3(277, 18.2, 8.6), Vector3(277, 18.2, 24)], false, false],
		[[Vector3(-334, 42.2, -251), Vector3(-344, 42.2, -247)], true, false],
	]
	var made := {}
	for list: Array in lists:
		var keys: Array = []
		for p: Vector3 in list[0]:
			if not made.has(p):
				made[p] = "p%d" % made.size()
				s.node(made[p], p)
			keys.append(made[p])
		s.chain(keys)
		for end: Array in [[keys[0], list[1]], [keys[-1], list[2]]]:
			var best := ""
			var far := 30.0
			for other: String in s.nav:
				if end[1] and other.begins_with("r"):
					var d: float = s.nav[other].distance_to(s.nav[end[0]])
					if d < far:
						far = d
						best = other
			if best != "":
				s.chain([end[0], best])

# The lanes of the ordinary traffic: both ways round the expressway, over the pass and round the city.
static func _civil() -> Dictionary:
	var Traffic := preload("res://civil_traffic.gd")
	var city := Plan.Line.line([[-200, 60, 0, 12], [30, 60, 0, 12], [30, 172, 0, 12], [-200, 172, 0, 12]])
	var routes: Array = []
	for plan: Array in [[Plan.line(Plan.WANGAN), 4.6], [Plan.line(Plan.TOUGE), 4.6], [city, 3.4]]:
		var middle: PackedVector3Array = plan[0]
		for way in 2:
			if way == 1:
				middle.reverse()
			var lane: Array = []
			var n := middle.size()
			for i in n:
				var ahead := middle[(i + 1) % n] - middle[posmod(i - 1, n)]
				ahead.y = 0.0
				var off: float = plan[1]
				var p := middle[i] + ahead.normalized().cross(Vector3.UP) * off + Vector3.UP * (0.06 + Plan.bank(middle, i, true) * off)
				if lane.is_empty() or p.distance_to(lane[-1]) > 0.8:
					lane.append(p)
			routes.append(Traffic.lane(lane, 1.2))
	return {"routes": routes, "crossings": [], "cars": 40, "speed": 13.0, "night": 0.8}

# A point on the mountain roads takes the height of the road under it, so a spawn is never a few metres off.
static func _snap(roads: Array, p: Vector3) -> Vector3:
	if p.z > -150.0:
		return p
	var best := 4.0
	var out := p
	for road: Dictionary in roads:
		for q: Vector3 in road.points:
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < best and absf(q.y - p.y) < 14.0:
				best = d
				out = Vector3(p.x, q.y + 0.2, p.z)
	return out

static func _loot(s, roads: Array) -> void:
	for p: Vector3 in [Vector3(-90, 0.2, -66), Vector3(120, 0.2, -93), Vector3(-200, 0.2, -76), Vector3(63, 6.2, -116), Vector3(-80, 24.2, -183), Vector3(-344, 42.2, -247),
			Vector3(0, 56.2, -386), Vector3(46, 56.2, -330), Vector3(200, 56.2, -340), Vector3(236, 33.2, -220), Vector3(98, 56.2, -390), Vector3(-430, 0.2, 100),
			Vector3(-90, 0.2, 260), Vector3(-90, 7.2, 260), Vector3(-26, 0.2, 224), Vector3(-147.5, 0.2, 206), Vector3(281, 0.2, 262), Vector3(351, 7.2, 250),
			Vector3(320, 1.3, 303), Vector3(110, 0.2, 60), Vector3(-270, 0.2, 172), Vector3(200, 13.2, 380), Vector3(-93, 13.2, 337.5), Vector3(-129, 13.2, 312.4),
			Vector3(150, 13.2, -20), Vector3(390, 0.2, 20), Vector3(30, 0.2, 110), Vector3(130, 9.6, -47.3), Vector3(160, 9.6, -33.2), Vector3(230, 5.2, -138.4),
			Vector3(240, 11.2, -158.4), Vector3(270, 13.2, 14), Vector3(262, 6.7, 24), Vector3(284, 0.2, 34)]:
		s.spots.append(p)
	for p: Array in [[Vector3(-30, 0.2, -93), "health"], [Vector3(37, 56.2, -330), "health"], [Vector3(-60, 0.2, 306), "health"], [Vector3(321, 7.2, 247), "health"],
			[Vector3(180, 0.2, 60), "health"], [Vector3(-200, 42.2, -215), "health"], [Vector3(-160, 13.2, 315), "health"], [Vector3(297, 13.2, 30), "health"], [Vector3(230, 17.2, -178.8), "health"],
			[Vector3(66, 57.7, -314), "sniper"], [Vector3(63, 6.2, -122), "rail"], [Vector3(279, 18.2, 24), "sniper"],
			[Vector3(330, 1.3, 298), "launcher"], [Vector3(-150, 7.2, 280), "shotgun"],
			[Vector3(-97.5, 13.2, 344), "plasma"], [Vector3(-163, 0.2, -88), "laser"], [Vector3(190, 0.2, -88), "nailer"], [Vector3(193.4, 0.2, 290), "arc"]]:
		s.pickups.append({"pos": p[0], "kind": p[1], "fixed": true})
	for p: Vector3 in [Vector3(-170, 0.2, -93), Vector3(196, 0.2, -93), Vector3(30, 56.2, -330), Vector3(-90, 0.2, 291), Vector3(321, 0.2, 290),
			Vector3(150, 0.2, 60), Vector3(-270, 0.2, 172), Vector3(-318, 42.2, -215), Vector3(200, 0.2, 290), Vector3(63, 6.2, -114), Vector3(-93, 13.2, 338), Vector3(286, 13.2, 4)]:
		s.spawns.append(p)
	for bay: Array in [[Vector3(-40, 0.2, -64), "car", PI / 2], [Vector3(10, 0.2, -56), "bike", -PI / 2], [Vector3(-60, 0.2, 168), "car", PI / 2], [Vector3(36, 0.2, 240), "bike", 0.0],
			[Vector3(25, 0.2, 120), "car", PI], [Vector3(315, 0.2, 280), "car", PI / 2], [Vector3(12, 56.2, -344), "car", PI], [Vector3(16, 56.2, -326), "bike", PI],
			[Vector3(-200, 0.2, 20), "bike", 0.0], [Vector3(230, 0.2, 63), "car", PI / 2], [Vector3(-162, 13.2, 342), "car", 0.0], [Vector3(-40, 13.2, 342), "bike", 0.0], [Vector3(292, 13.2, -1), "car", PI / 2]]:
		s.vspawns.append({"pos": bay[0], "kind": bay[1], "yaw": bay[2]})
	for i in s.spots.size():
		s.spots[i] = _snap(roads, s.spots[i])
	for item: Dictionary in s.pickups:
		item.pos = _snap(roads, item.pos)
	for i in s.spawns.size():
		s.spawns[i] = _snap(roads, s.spawns[i])
	for item: Dictionary in s.vspawns:
		item.pos = _snap(roads, item.pos)
