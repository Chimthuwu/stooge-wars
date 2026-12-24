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
const ART := "res://art/interchange/"

const X0 := -500.0
const X1 := 500.0
const Z0 := -480.0
const Z1 := 420.0
const CELL := 5.0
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

# ---------------------------------------------------------------- the land

static func _terrain(s, noise: FastNoiseLite, index: Dictionary) -> Dictionary:
	var nx := int((X1 - X0) / CELL) + 1
	var nz := int((Z1 - Z0) / CELL) + 1
	var heights := PackedFloat32Array()
	var covered := PackedInt32Array()
	heights.resize(nx * nz)
	covered.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := X0 + i * CELL
			var z := Z0 + j * CELL
			heights[j * nx + i] = Plan.height(noise, index, x, z)
			covered[j * nx + i] = Plan.tunnelled(x, z)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = load("res://art/tex/concrete.jpg")
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.09
	material.roughness = 0.97
	var faces := PackedVector3Array()
	var tools := {}
	for j in nz - 1:
		for i in nx - 1:
			var ids := [j * nx + i, j * nx + i + 1, (j + 1) * nx + i, (j + 1) * nx + i + 1]
			# The hillside stops short of a tunnel mouth: the portal wall covers the gap.
			var mouth := false
			var x := X0 + i * CELL
			var z := Z0 + j * CELL
			for t in Plan.TUNNELS.size():
				var a: Vector2 = Plan.TUNNELS[t][0]
				var b: Vector2 = Plan.TUNNELS[t][1]
				var along := (b - a).normalized()
				for end: Vector2 in [a, b]:
					var off := Vector2(x + CELL * 0.5, z + CELL * 0.5) - end
					if absf(off.dot(along)) < CELL * 0.75 and absf(off.dot(along.orthogonal())) < Plan.WIDTH + 6.0:
						mouth = true
			if mouth:
				continue
			var key := Vector2i(i / 32, j / 32)
			if not tools.has(key):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[key] = tool
			var points: Array[Vector3] = []
			for k in 4:
				points.append(Vector3(x + CELL * (k % 2), heights[ids[k]] - 0.07, z + CELL * (k / 2)))
			for tri: Array in [[0, 1, 2], [2, 1, 3]]:
				var a := points[tri[0]]
				var b := points[tri[1]]
				var c := points[tri[2]]
				var normal := (c - a).cross(b - a).normalized()
				var colour := _ground_colour(noise, (a + b + c) / 3.0, normal)
				for v: Vector3 in [a, b, c]:
					tools[key].set_normal(normal)
					tools[key].set_color(colour)
					tools[key].add_vertex(v)
					faces.append(v)
	for key: Vector2i in tools:
		var node := MeshInstance3D.new()
		node.name = "Land%d_%d" % [key.x, key.y]
		node.mesh = tools[key].commit()
		node.material_override = material
		s.root.add_child(node)
	var body := StaticBody3D.new()
	body.name = "LandBody"
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.backface_collision = true
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)
	s.root.add_child(body)
	return {"nx": nx, "heights": heights}

static func _ground_colour(noise: FastNoiseLite, p: Vector3, normal: Vector3) -> Color:
	var speck := noise.get_noise_2d(p.x * 6.0, p.z * 6.0) * 0.12
	if normal.y < 0.78:
		return Color("6a625e").lightened(speck) if speck > 0.0 else Color("6a625e").darkened(-speck)
	var base := Color("3f5a34")
	if p.z > -46.0 and p.y < 0.6:
		base = Color("5a5766")           # the city's paving
	elif p.z > -136.0 and p.y < 0.6:
		base = Color("6d6558")           # the village's beaten earth
	elif noise.get_noise_2d(p.x * 2.0, p.z * 2.0) > 0.18:
		base = Color("5c5a30")
	return base.lightened(speck) if speck > 0.0 else base.darkened(-speck)

# ---------------------------------------------------------------- roads

# Whether a spot beside one road lies on another at about the same height.
static func _on_other(roads: Array, self_index: int, p: Vector3) -> bool:
	var at := Vector2(p.x, p.z)
	for k in roads.size():
		if k == self_index:
			continue
		var points: PackedVector3Array = roads[k].points
		var count := points.size()
		for i in range(0, count if roads[k].closed else count - 1):
			var a := points[i]
			var b := points[(i + 1) % count]
			if absf(a.x - p.x) > 30.0 or absf(a.z - p.z) > 30.0:
				continue
			var a2 := Vector2(a.x, a.z)
			var b2 := Vector2(b.x, b.z)
			var on := Geometry2D.get_closest_point_to_segment(at, a2, b2)
			if on.distance_to(at) < float(roads[k].half) - 0.4 and absf(lerpf(a.y, b.y, a2.distance_to(on) / maxf(a2.distance_to(b2), 0.001)) - p.y) < 1.6:
				return true
	return false

static func _road_under(roads: Array, foot: Vector3, below: float) -> bool:
	var at := Vector2(foot.x, foot.z)
	for road: Dictionary in roads:
		var points: PackedVector3Array = road.points
		var count := points.size()
		for i in range(0, count if road.closed else count - 1):
			var a := points[i]
			var b := points[(i + 1) % count]
			if a.y < below and absf(a.x - at.x) < 30.0 and absf(a.z - at.y) < 30.0 and Geometry2D.get_closest_point_to_segment(at, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(at) < float(road.half) + 1.6:
				return true
	return false

static func _road(s, roads: Array, index: int, land: Dictionary) -> void:
	var road: Dictionary = roads[index]
	var points: PackedVector3Array = road.points
	var n := points.size()
	var lift := 0.02 + index * 0.0015
	var faces := {}
	for key in ["top", "edge", "dash", "under", "rail", "glow", "drain", "wall", "coping"]:
		faces[key] = PackedVector3Array()
	var walked := 0.0
	for i in (n if road.closed else n - 1):
		var j := (i + 1) % n
		var a := points[i]
		var b := points[j]
		var ra := R._side(points, i, road.closed)
		var rb := R._side(points, j, road.closed)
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
					R._quad(faces.glow, e + Vector3.UP * 1.15, e + Vector3.UP * 1.3, f + Vector3.UP * 1.15, f + Vector3.UP * 1.3)
				else:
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
				var rise: float = _height_at(land, probe.x, probe.z) - a.y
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
				if not _road_under(roads, foot, a.y - 2.5):
					s.box(foot.x - 0.9, foot.x + 0.9, foot.z - 0.9, foot.z + 0.9, 0.0, a.y - 1.0, D.concrete(s, Color("85828f")))
			B.add_detail(s.root, "CrossBeam", a + Vector3.DOWN * 1.35, Vector3((wide - 0.6) * 2.0, 0.7, 1.4), D.concrete(s, Color("6f6c7c")), Vector3(0, atan2(-ra.z, ra.x), 0))
	var tar: StandardMaterial3D = D.tarmac(s)
	if road.cut:
		tar = D.concrete(s, Color("77727f"))
	R._mesh(s, faces.top, tar, true, "Road%d" % index)
	R._mesh(s, faces.edge, neon(s, Color("e9e4d8"), 0.3), false, "Edge%d" % index)
	var paint: StandardMaterial3D = neon(s, Color("ffb52f"), 0.45)
	if not faces.dash.is_empty():
		R._mesh(s, faces.dash, paint, false, "Dash%d" % index)
	if not faces.under.is_empty():
		R._mesh(s, faces.under, D.concrete(s, Color("6f6c7c")), true, "Deck%d" % index)
	if not faces.rail.is_empty():
		R._mesh(s, faces.rail, s.m(Color("aeb0ba"), 0.6, 0.45), true, "Rail%d" % index)
	if not faces.glow.is_empty():
		R._mesh(s, faces.glow, neon(s, Color("ff9a3c"), 1.3), false, "Glow%d" % index)
	if not faces.drain.is_empty():
		R._mesh(s, faces.drain, s.m(Color("14151c"), 0.0, 0.9), false, "Drain%d" % index)
	if not faces.wall.is_empty():
		R._mesh(s, faces.wall, D.concrete(s, Color("8a8577")), true, "Retaining%d" % index)
	if not faces.coping.is_empty():
		R._mesh(s, faces.coping, s.m(Color("5b5964"), 0.2, 0.8), false, "Coping%d" % index)

static func _height_at(land: Dictionary, x: float, z: float) -> float:
	var nx: int = land.nx
	var i := clampi(int(round((x - X0) / CELL)), 0, nx - 1)
	var j := clampi(int(round((z - Z0) / CELL)), 0, land.heights.size() / nx - 1)
	return land.heights[j * nx + i]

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
		s.box(mid.x - 0.3, mid.x + 0.3, mid.z + 3.2, mid.z + 3.7, 13.0, 14.6, s.m(Color("d9861f"), 0.2, 0.5))
		B.add_detail(s.root, "Phone", mid + Vector3(0, 1.85, 3.45), Vector3(0.7, 0.4, 0.5), neon(s, Color("ffb52f"), 1.8))
		say(s, "SOS", mid + Vector3(0, 2.4, 3.2), PI, 0.5, Color("ffd27a"))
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
			s.box(foot.x - 0.13, foot.x + 0.13, foot.z - 0.13, foot.z + 0.13, foot.y - 0.3, foot.y + 7.5, pole)
			var head := foot - right * side * 2.2 + Vector3.UP * 7.5
			var turn := Vector3(0, atan2(right.x, right.z), 0)
			B.add_detail(s.root, "Arm", (foot + Vector3.UP * 7.5 + head) * 0.5, Vector3(0.14, 0.12, 2.3), pole, turn)
			var warm := p.z < -42.0 or k % 3 != 0
			B.add_detail(s.root, "Lamp", head, Vector3(0.6, 0.18, 0.9), neon(s, Color("ffc27a") if warm else Color("bfe8ff"), 2.4), turn)
			pools.append([Vector3(head.x, p.y, head.z), warm])
	R._pools(s, pools)

# ---------------------------------------------------------------- bought-in buildings

# A Crayon building merged into the zone's meshes, one per material, with a plain solid for it.
static func _crayon(s, tools: Dictionary, name: String, at: Vector3, yaw: float, size := 1.3) -> void:
	var scene: Node3D = load(ART + "city/%s.glb" % name).instantiate()
	var place := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	var box := AABB()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var into := part.transform
		var up := part.get_parent()
		while up != scene and up != null:
			into = (up as Node3D).transform * into
			up = up.get_parent()
		var spot: Transform3D = place * into
		var bounds: AABB = spot * part.mesh.get_aabb()
		box = bounds if box.size == Vector3.ZERO else box.merge(bounds)
		for surface in part.mesh.get_surface_count():
			var material: Material = part.mesh.surface_get_material(surface)
			var key := str(material.resource_name, (material as BaseMaterial3D).albedo_color) if material is BaseMaterial3D else str(material)
			if not tools.has(key):
				var tool := SurfaceTool.new()
				tools[key] = [tool, material]
			tools[key][0].append_from(part.mesh, surface, spot)
	scene.free()
	var body := StaticBody3D.new()
	body.name = "CrayonBody"
	body.position = box.get_center()
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = box.size * Vector3(0.94, 1.0, 0.94)
	shape.shape = solid
	body.add_child(shape)
	s.root.add_child(body)

static func _commit(s, tools: Dictionary) -> void:
	for key: String in tools:
		var node := MeshInstance3D.new()
		node.name = "CrayonParts"
		node.mesh = (tools[key][0] as SurfaceTool).commit()
		for i in node.mesh.get_surface_count():
			node.mesh.surface_set_material(i, tools[key][1])
		s.root.add_child(node)

# ---------------------------------------------------------------- the village, the shrine, the summit

const FOOD := ["RAMEN KAZE", "SOBA YAMA", "TEA HOUSE HOSHI", "TAKOYAKI", "IZAKAYA TSUKI", "MIDNIGHT UDON", "CURRY SORA", "KONBINI 24", "PARTS  YAMADA", "TYRE SHOP ITO"]

static func _village(s, seats: Array, doors: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var shops := 0
	# A front row on the settlement road and a back row across a narrow lane.
	for row: Array in [[-86.0, -77.0, Vector3(0, 0, 1)], [-113.0, -101.0, Vector3(0, 0, 1)]]:
		var x := -288.0
		while x < 318.0:
			var wide := rng.randf_range(9.0, 13.0)
			var rect := [x, x + wide, row[0], row[1]]
			x += wide + rng.randf_range(2.0, 4.5)
			var blocked := false
			for keep: Array in [[-212.0, -188.0], [18.0, 100.0], [-343.0, -266.0]]:
				blocked = blocked or (rect[0] < keep[1] and rect[1] > keep[0])
			if blocked:
				continue
			var open: bool = rng.randf() < (0.5 if row[0] > -90.0 else 0.2)
			var name := ""
			if row[0] > -90.0 and (open or rng.randf() < 0.35):
				name = FOOD[shops % FOOD.size()]
				shops += 1
			var front: Vector3 = Jp.house(s, rng, rect, 0.0, row[2], 1 if rng.randf() < 0.45 else 2, name, open)
			if open:
				var inside := front - (row[2] as Vector3) * 3.4
				doors.append([front, inside])
				var centre := Vector3((rect[0] + rect[1]) * 0.5, 0, (rect[2] + rect[3]) * 0.5)
				var back: Vector3 = centre - (row[2] as Vector3) * ((rect[3] - rect[2]) * 0.5 - 2.6)
				seats.append([back + Vector3(1.3, 0.59, 0), PI])
				seats.append([back + Vector3(-1.3, 0.59, 0), PI])
	var poles: Array = []
	var x := -240.0
	while x <= 310.0:
		poles.append(Vector3(x, 0, -72.6))
		x += 38.0
	for i in poles.size():
		Jp.pole(s, poles[i], poles[i + 1] if i + 1 < poles.size() else Vector3.INF)
	for i in 9:
		Jp.vending(s, Vector3(-262.0 + i * 66.0 + 4.0, 0, -73.4), 0.0, i)
	for i in 22:
		Jp.lantern(s, Vector3(-284.0 + i * 28.0, 3.6, -74.8), Color("ff6a3c"), 0.9)
	# The bus stop.
	var stop: StandardMaterial3D = s.m(Color("3c4a66"), 0.4, 0.5)
	s.box(96, 104, -75.0, -74.6, 0, 2.8, stop)
	s.box(96.2, 103.8, -74.6, -73.6, 0, 0.5, Jp.wood(s))
	B.add_detail(s.root, "StopRoof", Vector3(100, 2.95, -73.8), Vector3(8.6, 0.15, 2.4), stop)
	say(s, "BUS  •  YAMA LINE", Vector3(100, 2.4, -74.55), 0.0, 0.5, Color("cfe8ff"))
	for k in 3:
		seats.append([Vector3(98.0 + k * 2.0, 0.5, -74.1), 0.0])

static func _shrine(s) -> void:
	var stone: StandardMaterial3D = s.m(Color("6f6b74"), 0.0, 0.95)
	s.flight("Shrine stairs", Vector3(63, 0, -93), Vector3(63, 6.0, -108), 7.0, stone)
	s.box(36, 90, -136, -108, 5.2, 6.0, stone)
	Jp.torii(s, Vector3(63, 0, -90), 0.0)
	Jp.torii(s, Vector3(63, 6, -111), 0.0, 0.85)
	for i in 4:
		for side in [-4.6, 4.6]:
			Jp.stone_lantern(s, Vector3(63 + side, 6.0, -112.0 - i * 3.6) if i > 0 else Vector3(63 + side, 0, -90.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	# The hall, open to the front, with the eye that watches the road from inside it.
	var red: StandardMaterial3D = s.m(Color("8c2a22"), 0.0, 0.7)
	s.box(52, 74, -135, -134.3, 6.0, 10.2, red)
	s.box(52, 52.7, -135, -124, 6.0, 10.2, red)
	s.box(73.3, 74, -135, -124, 6.0, 10.2, red)
	for x in [52.4, 57.5, 68.5, 73.6]:
		s.box(x - 0.3, x + 0.3, -124.3, -123.7, 6.0, 10.2, red)
	Jp.roof(s, 51, 75, -136, -122.5, 10.2, 3.6, 0, true)
	for x in [56.0, 63.0, 70.0]:
		Jp.lantern(s, Vector3(x, 9.3, -123.6), Color("ffd27a"), 1.3)
	s.box(59, 67, -133.6, -131.6, 6.0, 7.0, Jp.wood(s))
	say(s, "THE  WATCHING  SHRINE", Vector3(63, 10.0, -122.2), 0.0, 0.7, Color("ffd27a"))

static func _summit(s, seats: Array, doors: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 56
	var front: Vector3 = Jp.house(s, rng, [14.0, 30.0, -358.0, -346.0], 56.0, Vector3(0, 0, 1), 1, "SUMMIT REST", true)
	doors.append([front, front - Vector3(0, 0, 3.4)])
	for k in 3:
		Jp.vending(s, Vector3(34.0 + k * 1.5, 56, -352), 0.0, k)
	for k in 3:
		var x := 44.0 + k * 9.0
		s.box(x, x + 4.0, -322.4, -321.4, 56.0, 56.5, Jp.wood(s))
		seats.append([Vector3(x + 1.2, 56.5, -321.9), 0.0])
		Streets.vehicle(s, "Car_1_R", Vector3(x + 2.0, 56.0, -344.0), 0.1 * k)
		var body := StaticBody3D.new()
		body.position = Vector3(x + 2.0, 56.8, -344.0)
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = Vector3(2.0, 1.6, 4.4)
		shape.shape = solid
		body.add_child(shape)
		s.root.add_child(body)
	# The overlook's fence, facing the city.
	for k in 13:
		var x := 8.0 + k * 5.0
		s.box(x, x + 0.25, -309.0, -308.75, 56.0, 57.1, Jp.wood(s))
	s.box(8, 68.25, -309.0, -308.85, 56.9, 57.1, Jp.wood(s))
	for x in [10.0, 68.0]:
		Jp.stone_lantern(s, Vector3(x, 56, -312))
	say(s, "YAMA  SUMMIT  •  1280 m", Vector3(40, 59.0, -360), 0.0, 1.2, Color("cfe8ff"))
	for x in [30.0, 50.0]:
		s.box(x - 0.15, x + 0.15, -360.3, -360.0, 56.0, 59.6, Jp.wood(s))

# ---------------------------------------------------------------- under the city deck

static func _underground(s, seats: Array, doors: Array) -> void:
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
	# Tuning bays along the north side.
	var names := ["SPEED LAB", "ROTARY WORKS", "DRIFT DEN", "NIGHT TUNE"]
	for k in 4:
		var bx := x0 + 8.0 + k * 30.0
		s.room(bx, bx + 24.0, z0 + 8.0, z0 + 30.0, 4.6, "s", bx + 12.0, 11.0, D.corrugated(s, [Color("5f6c86"), Color("84586a"), Color("587670"), Color("8a7450")][k]))
		var hue: Color = [Color("ff3f8f"), Color("2fe6ff"), Color("8dff4a"), Color("ffb52f")][k]
		say(s, names[k], Vector3(bx + 12.0, 5.4, z0 + 30.4), 0.0, 0.9, hue)
		s.trim(bx + 6.4, bx + 17.6, z0 + 30.0, z0 + 30.15, 4.6, 4.8, neon(s, hue, 1.8))
		s.box(bx + 7, bx + 17, z0 + 13, z0 + 19, 0.0, 0.3, D.iron(s))
		Streets.vehicle(s, "Car_1_R", Vector3(bx + 12.0, 0.3, z0 + 16.0), PI / 2 + k * 0.2)
		for t in 3:
			B.add_detail_cylinder(s.root, "Tyres", Vector3(bx + 2.2, 0.2 + t * 0.34, z0 + 11.0), 0.55, 0.55, 0.32, s.m(Color("14141a"), 0.0, 0.9))
		s.box(bx + 19.5, bx + 22.5, z0 + 9.0, z0 + 10.2, 0.0, 1.7, D.iron(s, Color("a3303a")))
		s.trim(bx + 4, bx + 20, z0 + 8.45, z0 + 8.6, 2.2, 3.4, neon(s, Color("ffd9a0"), 0.6))
		doors.append([Vector3(bx + 12.0, 0.2, z0 + 34.0), Vector3(bx + 12.0, 0.2, z0 + 24.0)])
	# The car dealership: glass on three sides, turntables inside.
	var glass: StandardMaterial3D = s.m(Color("274866"), 0.85, 0.1, 0.1)
	s.room(x1 - 66.0, x1 - 6.0, z0 + 8.0, z0 + 46.0, 5.2, "w", z0 + 27.0, 10.0, s.m(Color("c4c1d0"), 0.1, 0.4))
	for k in 6:
		s.trim(x1 - 62.0 + k * 9.5, x1 - 55.0 + k * 9.5, z0 + 46.0, z0 + 46.1, 0.8, 4.2, glass)
	for k in 3:
		var at := Vector3(x1 - 54.0 + k * 19.0, 0, z0 + 27.0)
		B.add_detail_cylinder(s.root, "Turntable", at + Vector3.UP * 0.2, 4.2, 4.4, 0.4, s.m(Color("1c1a28"), 0.8, 0.2))
		s.box(at.x - 1.2, at.x + 1.2, at.z - 2.4, at.z + 2.4, 0.0, 0.42, s.m(Color("2a2840"), 0.8, 0.2))
		Streets.vehicle(s, "Car_1_R", at + Vector3.UP * 0.42, 0.7 + k * 1.1)
		B.add_detail(s.root, "Spot", at + Vector3.UP * 4.9, Vector3(3.0, 0.12, 0.5), white)
	say(s, "GT  MOTORS", Vector3(x1 - 66.4, 5.9, z0 + 27.0), -PI / 2, 1.3, Color("e8f4ff"))
	doors.append([Vector3(x1 - 70.0, 0.2, z0 + 27.0), Vector3(x1 - 58.0, 0.2, z0 + 27.0)])
	# A food and parts street of small fronts along the south side.
	var rng := RandomNumberGenerator.new()
	rng.seed = 340
	var stalls := ["RAMEN NEON", "PARTS  KOGA", "KONBINI", "GYOZA BAR", "AUDIO  MAX", "ARCADE  88"]
	for k in 6:
		var sx := x0 + 10.0 + k * 31.0
		var front: Vector3 = Jp.house(s, rng, [sx, sx + 20.0, z1 - 24.0, z1 - 14.0], 0.0, Vector3(0, 0, -1), 1, stalls[k], true)
		doors.append([front, front + Vector3(0, 0, 3.4)])
		seats.append([Vector3(sx + 11.3, 0.59, z1 - 16.6), 0.0])
		seats.append([Vector3(sx + 8.7, 0.59, z1 - 16.6), 0.0])
		Jp.vending(s, Vector3(sx + 23.0, 0, z1 - 20.0), PI, k)
	# Two parking fields with painted stalls, most of them taken, and a number on every column.
	var fleet := ["Car_1_R", "Pick_Up_1", "Van_1", "Car_1_R", "Car_1_R"]
	var lines: StandardMaterial3D = neon(s, Color("e8e4d4"), 0.25)
	var field := RandomNumberGenerator.new()
	field.seed = 77
	for row: Array in [[250.0, 1.0], [301.0, -1.0]]:
		var sx := x0 + 8.0
		while sx < x1 - 12.0:
			s.trim(sx - 0.07, sx + 0.07, row[0] - 3.2, row[0] + 3.2, 0.02, 0.05, lines)
			if field.randf() < 0.62:
				var kind: String = fleet[field.randi() % fleet.size()]
				Streets.vehicle(s, kind, Vector3(sx + 1.4, 0, row[0]), PI / 2 + (0.0 if row[1] > 0 else PI) + field.randf_range(-0.04, 0.04))
			sx += 3.8
		s.trim(x0 + 8.0, x1 - 12.0, row[0] - 3.3, row[0] - 3.2, 0.02, 0.05, lines)
		s.trim(x0 + 8.0, x1 - 12.0, row[0] + 3.2, row[0] + 3.3, 0.02, 0.05, lines)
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
	s.trim(x0 + 4.0, x1 - 4.0, 275.9, 276.1, 0.02, 0.05, neon(s, Color("ffb52f"), 0.5))
	# The meet: parked machines on lit ground in the middle.
	for k in 7:
		var at := Vector3(x0 + 22.0 + k * 26.0, 0, z0 + 76.0 + (k % 2) * 12.0)
		Streets.vehicle(s, "Van_1" if k == 3 else "Car_1_R", at, 0.5 + k * 1.4)
		s.trim(at.x - 2.6, at.x + 2.6, at.z - 2.6, at.z + 2.6, 0.02, 0.05, neon(s, [Color("ff3f8f"), Color("2fe6ff"), Color("9a5cff")][k % 3], 1.2))
		var body := StaticBody3D.new()
		body.position = at + Vector3.UP * 0.8
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = Vector3(2.4, 1.6, 2.4)
		shape.shape = solid
		body.add_child(shape)
		s.root.add_child(body)
	say(s, "UNDERGROUND  •  MIDNIGHT MEET", Vector3((x0 + x1) * 0.5, 5.6, z0 + 0.2), PI, 1.6, Color("ff7ac0"))
	say(s, "UNDERGROUND  •  MIDNIGHT MEET", Vector3((x0 + x1) * 0.5, 5.6, z1 - 0.2), 0.0, 1.6, Color("ff7ac0"))

# ---------------------------------------------------------------- the depot

static func _works(s, doors: Array) -> void:
	var metal: StandardMaterial3D = D.iron(s, Color("6a6f80"))
	var deck: StandardMaterial3D = D.concrete(s, Color("76737d"))
	# Two warehouses you can fight through, joined by a walkway, with stairs to their roofs.
	for pair: Array in [[270.0, 312.0, "A"], [330.0, 372.0, "B"]]:
		var x0: float = pair[0]
		var x1: float = pair[1]
		var sheet: StandardMaterial3D = D.corrugated(s, Color("6e7c8e") if pair[2] == "A" else Color("8a6a58"))
		s.room(x0, x1, 228, 270, 6.6, "s", (x0 + x1) * 0.5, 9.0, sheet)
		s.box(x0, x1, 228, 270, 6.6, 7.0, sheet)
		s.trim((x0 + x1) * 0.5 - 8.0, (x0 + x1) * 0.5 + 8.0, 248.6, 249.4, 6.45, 6.6, neon(s, Color("e8f4ff"), 1.8))
		for k in 3:
			var cx := x0 + 7.0 + k * 13.0
			s.box(cx - 2.0, cx + 2.0, 238, 242, 0.0, 1.4 + k % 2 * 1.2, D.corrugated(s, Color("b0773c")))
		say(s, "BAY  " + pair[2], Vector3((x0 + x1) * 0.5, 5.4, 270.4), 0.0, 1.3, Color("ffd27a"))
		doors.append([Vector3((x0 + x1) * 0.5, 0.2, 274.0), Vector3((x0 + x1) * 0.5, 0.2, 260.0)])
	s.box(312, 330, 244, 250, 6.6, 7.0, metal)
	for z in [244.0, 249.8]:
		s.box(312, 330, z, z + 0.2, 7.0, 8.0, metal)
	s.flight("Depot stairs A", Vector3(291, 0, 287), Vector3(291, 7.0, 270), 4.0, metal)
	s.flight("Depot stairs B", Vector3(351, 0, 287), Vector3(351, 7.0, 270), 4.0, metal)
	# A loading bay, containers and a gantry crane.
	s.box(270, 372, 296, 306, 0.0, 1.1, deck)
	s.flight("Dock steps", Vector3(266, 0, 301), Vector3(270, 1.1, 301), 4.0, deck)
	for i in 9:
		var x := 274.0 + (i % 5) * 21.0
		var z := 322.0 + (i / 5) * 15.0
		for level in (1 + i % 2):
			s.box(x - 5, x + 5, z - 1.4, z + 1.4, level * 2.7, level * 2.7 + 2.6, D.corrugated(s, [Color("b0503c"), Color("3c7890"), Color("b08a32")][(i + level) % 3]))
	for x in [268.0, 374.0]:
		s.box(x - 0.6, x + 0.6, 314.0, 315.2, 0.0, 15.0, metal)
		s.box(x - 0.6, x + 0.6, 344.0, 345.2, 0.0, 15.0, metal)
	for z in [314.6, 344.6]:
		s.box(268, 374, z - 0.6, z + 0.6, 15.0, 16.0, s.m(Color("4a3c24"), 0.5, 0.6))
	say(s, "SHIOMI  FREIGHT DEPOT", Vector3(321, 17.2, 345.4), 0.0, 1.8, Color("ffd27a"))

# ---------------------------------------------------------------- city blocks

const CRAYON := ["sageworks-offices", "meadow-apartments", "cornerleaf-cafe", "freshfield-market", "mossline-garage", "cloudline-tower"]

static func _blocks(s, everything: Dictionary, land: Dictionary, whole: Node3D, seats: Array, doors: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8841
	var zones := {}
	var crayons := {}   # one mesh per material for the whole district, not per zone
	var shops := 3
	var cell := 24.0
	var z := -8.0
	while z < 372.0:
		var x := -416.0
		while x < 470.0:
			var cx := x + cell * 0.5
			var cz := z + cell * 0.5
			x += cell
			var rect := [cx - 8.0, cx + 8.0, cz - 8.0, cz + 8.0]
			var taken := false
			for keep: Array in [[UNDER[0] - 8.0, UNDER[1] + 8.0, UNDER[2] - 10.0, UNDER[3] + 10.0], [WORKS[0] - 10.0, WORKS[1] + 4.0, WORKS[2], WORKS[3] + 6.0]]:
				taken = taken or (rect[0] < keep[1] and rect[1] > keep[0] and rect[2] < keep[3] and rect[3] > keep[2])
			if taken:
				continue
			var clear := INF
			for p in [[rect[0], rect[2]], [rect[1], rect[2]], [rect[0], rect[3]], [rect[1], rect[3]], [cx, rect[2]], [cx, rect[3]], [rect[0], cz], [rect[1], cz], [cx, cz]]:
				clear = minf(clear, Plan.Line.clearance(everything, p[0], p[1]))
			if clear < 3.5:
				continue
			var lie := 0.0
			for off: Array in [[-10, -10], [10, -10], [-10, 10], [10, 10], [0, 0], [0, -22], [0, 22], [-22, 0], [22, 0]]:
				lie = maxf(lie, absf(_height_at(land, cx + off[0], cz + off[1])))
			if lie > 0.45:
				continue   # a hillside: trees stand there instead
			var face := Vector3(0, 0, 1)
			var best := INF
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				var away := Plan.Line.clearance(everything, cx + d.x * 20.0, cz + d.z * 20.0)
				if away < best:
					best = away
					face = d
			var key := "Block%d_%d" % [int((cx + 500.0) / 500.0), int((cz + 10.0) / 215.0)]   # four halves: each costs a draw per material
			if not zones.has(key):
				zones[key] = _zone(s, whole, key)
			s.root = zones[key]
			var roll := rng.randf()
			var yaw := atan2(face.x, face.z)
			if roll < 0.34:
				var name := ""
				if rng.randf() < 0.55:
					name = FOOD[shops % FOOD.size()]
					shops += 1
				var open := name != "" and rng.randf() < 0.35
				var front: Vector3 = Jp.house(s, rng, [cx - 6.5, cx + 6.5, cz - 6.0, cz + 6.0], 0.0, face, rng.randi_range(2, 3), name, open)
				if open:
					doors.append([front, front - face * 3.4])
			elif roll < 0.68:
				var which: String = CRAYON[rng.randi() % CRAYON.size()]
				_crayon(s, crayons, which, Vector3(cx, 0, cz), yaw, 2.0 if which == "cloudline-tower" else 1.45)
			elif roll < 0.86:
				var floors := rng.randi_range(5, 11)
				var h := floors * 3.4 + 4.0
				var half := [cx - 7.0, cx + 7.0, cz - 7.0, cz + 7.0]
				s.box(half[0], half[1], half[2], half[3], 0.0, h, D.tex(s, "res://art/tex/concrete.jpg", [Color("6f6a86"), Color("7d6a74"), Color("5d7088")][rng.randi() % 3], 5.0))
				R._front(s, rng, half, face)
				R._bands(s, rng, half, 4.0, floors, neon(s, Color("ffcf8a"), 1.0))
				if rng.randf() < 0.4:
					R._glow_line(s, half, h, [Color("ff3f8f"), Color("2fe6ff"), Color("9a5cff")][rng.randi() % 3])
				if rng.randf() < 0.5:
					R._blade(s, rng, half, face, minf(h, 14.0))
				R._roof_clutter(s, rng, half, h)
			else:
				# A pocket of green: a bench, a lantern and a vending machine.
				Jp.stone_lantern(s, Vector3(cx - 4.0, 0, cz - 4.0))
				s.box(cx - 2.0, cx + 2.0, cz, cz + 0.8, 0.0, 0.5, Jp.wood(s))
				seats.append([Vector3(cx - 0.8, 0.5, cz + 0.4), yaw])
				Jp.vending(s, Vector3(cx + 4.5, 0, cz - 3.0), yaw, rng.randi() % 3)
		z += cell
	for key: String in zones:
		s.root = zones[key]
		tile_boxes(zones[key])
		s.join_static(zones[key], 520.0, false)
	s.root = _zone(s, whole, "CrayonParts")
	_commit(s, crayons)

# ---------------------------------------------------------------- trees, rocks and the far view

static func _scatter(root: Node3D, models: Dictionary, label: String) -> void:
	for key: String in models:
		var parts: PackedStringArray = key.split("|")
		var scene: Node = load(ART + "nature/%s.glb" % parts[0]).instantiate()
		var source: MeshInstance3D = scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = source.mesh
		var list: Array = models[key]
		many.instance_count = list.size()
		for i in list.size():
			many.set_instance_transform(i, list[i] * source.transform)
		var node := MultiMeshInstance3D.new()
		node.name = label
		node.multimesh = many
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		scene.free()

static func _nature(s, everything: Dictionary, noise: FastNoiseLite, land: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3301
	var trees := {}
	var rocks := {}
	var kinds := ["tree_pineTallA_detailed", "tree_pineTallB_detailed", "tree_pineRoundB", "tree_pineRoundD", "tree_pineSmallB"]
	var x := X0 + 6.0
	while x < X1 - 6.0:
		var z := Z0 + 6.0
		while z < 250.0:
			var px := x + rng.randf_range(-4.0, 4.0)
			var pz := z + rng.randf_range(-4.0, 4.0)
			z += 10.5
			var spur := Vector2(px + 430.0, pz - 104.0).length() < 80.0
			if pz > -46.0 and not spur:
				continue
			if Plan.tunnelled(px, pz, 8.0) >= 0 or Plan.Line.clearance(everything, px, pz) < 5.0:
				continue
			if Plan.PADS.any(func(p): return px > p[0] - 3.0 and px < p[1] + 3.0 and pz > p[2] - 3.0 and pz < p[3] + 3.0):
				continue
			var h := _height_at(land, px, pz)
			var steep := absf(_height_at(land, px + 5.0, pz) - h) + absf(_height_at(land, px, pz + 5.0) - h)
			var cell := "%d_%d" % [int((px - X0) / 170.0), int((pz - Z0) / 170.0)]
			if steep > 5.5:
				if rng.randf() < 0.6:
					var rock: String = ["rock_tallB", "rock_tallF", "rock_largeA", "rock_largeD"][rng.randi() % 4]
					var key := rock + "|" + cell
					if not rocks.has(key):
						rocks[key] = []
					rocks[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(3.0, 7.0)), Vector3(px, h - 0.8, pz)))
				continue
			if rng.randf() < 0.18:
				continue
			var kind: String = kinds[rng.randi() % kinds.size()]
			var key := kind + "|" + cell
			if not trees.has(key):
				trees[key] = []
			trees[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(4.2, 6.6)), Vector3(px, h - 0.3, pz)))
		x += 10.5
	# Bamboo behind the shrine and bushes along the village.
	for i in 90:
		var p := Vector3(rng.randf_range(26.0, 100.0), 0.0, rng.randf_range(-150.0, -138.0))
		if not trees.has("crops_bambooStageB|shrine"):
			trees["crops_bambooStageB|shrine"] = []
		trees["crops_bambooStageB|shrine"].append(Transform3D(Basis().scaled(Vector3(6.0, rng.randf_range(8.0, 11.0), 6.0)), Vector3(p.x, _height_at(land, p.x, p.z) - 0.2, p.z)))
	_scatter(s.root, trees, "Trees")
	_scatter(s.root, rocks, "Rocks")

static func _far(s, whole: Node3D) -> void:
	var sky := _zone(s, whole, "Skyline")
	skyline(s, 530, 450, false)
	# The north row would stand in the mountain, so it goes; mountains take its place.
	var north := sky.get_child(0)
	sky.remove_child(north)
	north.free()
	tile_boxes(sky)
	s.join_static(sky, 700.0, false)
	var peaks := _zone(s, whole, "Peaks")
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var rock: StandardMaterial3D = s.m(Color("26313f"), 0.0, 1.0)
	for i in 14:
		var x := -720.0 + i * 110.0 + rng.randf_range(-30.0, 30.0)
		var tall := rng.randf_range(150.0, 260.0)
		B.add_detail_cylinder(peaks, "Peak", Vector3(x, tall * 0.5 - 10.0, -640.0 - rng.randf_range(0.0, 90.0)), 8.0, tall * 0.9, tall, rock)
	var wall: StandardMaterial3D = D.concrete(s, Color("575466"))
	s.box(X0 - 2, X0, Z0, Z1, -4, 9, wall)
	s.box(X1, X1 + 2, Z0, Z1, -4, 9, wall)
	s.box(X0, X1, Z1, Z1 + 2, -4, 9, wall)
	s.box(X0, X1, Z0 - 2, Z0, 40, 110, s.m(Color("2c3530"), 0.0, 1.0))
	for gate: Array in [[Vector3(495, 0, -60), PI / 2, "EAST PASS  •  CLOSED"], [Vector3(-495, 0, -100), PI / 2, "WEST VALLEY  •  CLOSED"]]:
		var at: Vector3 = gate[0]
		B.add_box(peaks, "Gate", at + Vector3.UP * 1.5, Vector3(1.2, 3.0, 18), neon(s, Color("c98a1b"), 0.35))
		say(s, gate[2], at + Vector3(-signf(at.x) * 0.8, 4.6, 0), -signf(at.x) * PI / 2, 1.4, Color("ffd27a"))

# ---------------------------------------------------------------- people

static func _people(s, crowd, seats: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6006
	# Sat at counters and benches.
	for i in seats.size():
		if i % 2 == 0 or seats[i][0].y < 0.55:
			crowd.sit(Places.face(rng, rng.randf() < 0.5, false), seats[i][0], seats[i][1])
	# Mechanics at the tuning bays and the depot.
	for p: Vector3 in [Vector3(-168, 0, 211.5), Vector3(-138, 0, 211.5), Vector3(-108, 0, 211.5), Vector3(-78, 0, 211.5), Vector3(286, 0, 256), Vector3(346, 0, 256), Vector3(300, 1.1, 301), Vector3(-24, 0, 222)]:
		Places.person(s, crowd, rng, "work", p, rng.randf() * TAU)
	# Stood about the meet, the dealership, the toll of the day.
	for i in 14:
		var car := Vector3(UNDER[0] + 22.0 + (i % 7) * 26.0, 0, UNDER[2] + 76.0 + ((i % 7) % 2) * 12.0)
		var away := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 4.4
		Places.person(s, crowd, rng, "idle", car + away, atan2(-away.x, -away.z) + PI)
	for p: Vector3 in [Vector3(58, 6, -116), Vector3(70, 6, -119), Vector3(22, 56, -314), Vector3(42, 56, -316), Vector3(98, 0, -72.6), Vector3(-204, 0, 178), Vector3(36, 0, 66), Vector3(-336, 0, 68)]:
		Places.person(s, crowd, rng, "idle", p, rng.randf() * TAU)
	# Walking the village lane, the pavements and the depot.
	for i in 12:
		var x := -270.0 + i * 48.0
		if x > 30.0 and x < 100.0:
			x += 72.0
		Places.person(s, crowd, rng, "walk", Vector3(x, 0, -93.5), 0.0, {"b": Vector3(x + 16.0, 0, -93.5), "speed": rng.randf_range(0.8, 1.2)})
	for i in 10:
		var x := -300.0 + i * 62.0
		var z := 68.6 if i % 2 else 180.6
		Places.person(s, crowd, rng, "walk", Vector3(x, 0, z), 0.0, {"b": Vector3(x + 14.0, 0, z), "speed": rng.randf_range(0.8, 1.3)})

# ---------------------------------------------------------------- the whole district

static func build(s) -> Dictionary:
	var whole: Node3D = s.root
	var roads := Plan.roads()
	var noise := Plan.noise()
	var index := Plan.ground_index(roads)
	var everything := Plan.Line.index(roads)
	var seats: Array = []
	var doors: Array = []

	_zone(s, whole, "Land")
	var land := _terrain(s, noise, index)

	var tar := _zone(s, whole, "Roads")
	for i in roads.size():
		_road(s, roads, i, land)
	_done(s, tar, 220.0)

	var works := _zone(s, whole, "Furniture")
	_furniture(s, roads, everything)
	_done(s, works, 260.0)
	var tunnels := _zone(s, whole, "Tunnels")
	_tunnels(s)
	_done(s, tunnels, 160.0)

	var village := _zone(s, whole, "Village")
	_village(s, seats, doors)
	_done(s, village, 190.0)
	var shrine := _zone(s, whole, "Shrine")
	_shrine(s)
	_done(s, shrine)
	var summit := _zone(s, whole, "Summit")
	_summit(s, seats, doors)
	_done(s, summit)
	var under := _zone(s, whole, "Underground")
	_underground(s, seats, doors)
	_done(s, under, 130.0)
	var depot := _zone(s, whole, "Depot")
	_works(s, doors)
	_done(s, depot, 160.0)

	_blocks(s, everything, land, whole, seats, doors)
	_zone(s, whole, "Nature")
	_nature(s, everything, noise, land)
	_far(s, whole)
	s.root = whole

	R._graphs(s, roads, doors)
	_paths(s)
	_loot(s, roads)

	var crowd = preload("res://civilians.gd").new()
	crowd.name = "MidnightCivilians"
	whole.add_child(crowd)
	_people(s, crowd, seats)

	# Ambient traffic potters round one city block.
	var nodes := {"t0": Vector3(-200, 0.2, 60), "t1": Vector3(-80, 0.2, 60), "t2": Vector3(30, 0.2, 60), "t3": Vector3(30, 0.2, 172), "t4": Vector3(-80, 0.2, 172), "t5": Vector3(-200, 0.2, 172)}
	var edges: Array = []
	for i in 6:
		edges.append(["t%d" % i, "t%d" % ((i + 1) % 6)])
	return {"vehicle_ai_nodes": nodes, "vehicle_ai_edges": edges, "large": true}

# The ways about on foot that are not roads: stairs, roofs and the shrine.
static func _paths(s) -> void:
	var lists := [
		[Vector3(63, 0.2, -70), Vector3(63, 0.2, -93), Vector3(63, 6.2, -108), Vector3(63, 6.2, -120)],
		[Vector3(-184, 0.2, 172), Vector3(-184, 0.2, 187), Vector3(-167, 7.2, 187), Vector3(-164, 7.2, 196), Vector3(-90, 7.2, 215), Vector3(-10, 7.2, 300), Vector3(1, 7.2, 334), Vector3(-3, 7.2, 343), Vector3(14, 0.2, 343), Vector3(14, 0.2, 356)],
		[Vector3(258, 0.2, 290), Vector3(291, 0.2, 290), Vector3(291, 0.2, 287), Vector3(291, 7.2, 269), Vector3(300, 7.2, 247), Vector3(342, 7.2, 247), Vector3(351, 7.2, 269), Vector3(351, 0.2, 287), Vector3(351, 0.2, 290), Vector3(320, 0.2, 290), Vector3(291, 0.2, 290)],
		[Vector3(40, 56.2, -376), Vector3(40, 56.2, -340), Vector3(40, 56.2, -315)],
	]
	var made := 0
	for points: Array in lists:
		var keys: Array = []
		for p: Vector3 in points:
			var key := "p%d" % made
			made += 1
			s.node(key, p)
			keys.append(key)
		s.chain(keys)
		# Both ends join the nearest road node.
		for end: String in [keys[0], keys[-1]]:
			var best := ""
			var far := INF
			for other: String in s.nav:
				if other.begins_with("r"):
					var d: float = s.nav[other].distance_to(s.nav[end])
					if d < far:
						far = d
						best = other
			if far < 30.0:
				s.chain([end, best])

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
	for p: Vector3 in [Vector3(-90, 0.2, -66), Vector3(120, 0.2, -93), Vector3(-240, 0.2, -93), Vector3(63, 6.2, -116), Vector3(-80, 24.2, -183), Vector3(-320, 42.2, -250),
			Vector3(0, 56.2, -386), Vector3(46, 56.2, -330), Vector3(200, 56.2, -340), Vector3(236, 33.2, -220), Vector3(98, 56.2, -390), Vector3(-430, 0.2, 100),
			Vector3(-90, 0.2, 265), Vector3(-90, 7.2, 260), Vector3(-30, 0.2, 228), Vector3(-150, 0.2, 206), Vector3(291, 0.2, 250), Vector3(351, 7.2, 250),
			Vector3(320, 1.3, 301), Vector3(110, 0.2, 60), Vector3(-270, 0.2, 172), Vector3(200, 13.2, 380), Vector3(-200, 13.2, 380), Vector3(150, 13.2, -20),
			Vector3(390, 0.2, 20), Vector3(30, 0.2, 110)]:
		s.spots.append(p)
	for p: Array in [[Vector3(-30, 0.2, -93), "health"], [Vector3(60, 56.2, -316), "health"], [Vector3(-60, 0.2, 300), "health"], [Vector3(321, 7.2, 247), "health"],
			[Vector3(180, 0.2, 60), "health"], [Vector3(-200, 42.2, -215), "health"], [Vector3(34, 56.2, -350), "sniper"], [Vector3(63, 6.2, -130), "rail"],
			[Vector3(321, 1.3, 297), "launcher"], [Vector3(-150, 7.2, 320), "shotgun"]]:
		s.pickups.append({"pos": p[0], "kind": p[1], "fixed": true})
	for p: Vector3 in [Vector3(-260, 0.2, -93), Vector3(200, 0.2, -93), Vector3(30, 56.2, -330), Vector3(-90, 0.2, 290), Vector3(321, 0.2, 290),
			Vector3(150, 0.2, 110), Vector3(-270, 0.2, 110), Vector3(-320, 42.2, -215), Vector3(200, 0.2, 240), Vector3(63, 6.2, -122)]:
		s.spawns.append(p)
	for bay: Array in [[Vector3(-40, 0.2, -64), "car", PI / 2], [Vector3(10, 0.2, -56), "bike", -PI / 2], [Vector3(-60, 0.2, 168), "car", PI / 2], [Vector3(36, 0.2, 240), "bike", 0.0],
			[Vector3(25, 0.2, 120), "car", PI], [Vector3(315, 0.2, 280), "car", PI / 2], [Vector3(62, 56.2, -336), "car", PI], [Vector3(16, 56.2, -336), "bike", PI],
			[Vector3(-200, 0.2, 20), "bike", 0.0], [Vector3(230, 0.2, 63), "car", PI / 2]]:
		s.vspawns.append({"pos": bay[0], "kind": bay[1], "yaw": bay[2]})
	for i in s.spots.size():
		s.spots[i] = _snap(roads, s.spots[i])
	for item: Dictionary in s.pickups:
		item.pos = _snap(roads, item.pos)
	for i in s.spawns.size():
		s.spawns[i] = _snap(roads, s.spawns[i])
	for item: Dictionary in s.vspawns:
		item.pos = _snap(roads, item.pos)
