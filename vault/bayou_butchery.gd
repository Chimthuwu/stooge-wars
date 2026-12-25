extends "res://vault/streets.gd"
# Bayou Butchery: Swine Country. A swamp with causeways through it and, in the middle, a fried chicken
# restaurant turned hog farm. The ground is one height function (dry yards and roads, wading water, a
# levee to the north); the places are built by bayou_poopies.gd and bayou_places.gd.

const RUNTIME := true

const B2 := preload("res://arena_builder.gd")
const Skate := preload("res://vault/kickflip_skate.gd")
const Flora := preload("res://vault/bayou_flora.gd")
const Poopies := preload("res://vault/bayou_poopies.gd")
const Locations := preload("res://vault/bayou_places.gd")
const Kit := preload("res://vault/bayou_kit.gd")

const HALF_X := 172.0
const HALF_Z := 150.0
const WATER := -0.3
const BED := -0.75           # deep enough to wade, never to drown
const LEVEE := 5.0
const LEVEE_Z := -125.0

# Dry ground: [x0, x1, z0, z1].
const YARDS := [
	[-46.0, 46.0, -32.0, 36.0],       # Last Poopies Standing
	[-156.0, -106.0, -52.0, 2.0],     # Southern Discomfort
	[106.0, 160.0, -68.0, -2.0],      # Porkatory
	[-142.0, -86.0, 80.0, 126.0],     # the Hog Gospel
	[80.0, 136.0, 84.0, 114.0],       # Deliverance
	[-72.0, -34.0, 45.0, 74.0],       # the fuel station
	[24.0, 62.0, 45.0, 74.0],         # the diner
	[58.0, 84.0, -66.0, -40.0],       # the water tower
	[-74.0, -40.0, -72.0, -42.0],     # the trailers
]
# Causeways a car can take: [from, to].
const ROADS := [
	[Vector2(-166, 40), Vector2(166, 40)],
	[Vector2(-110, 40), Vector2(-110, -125)],
	[Vector2(110, 40), Vector2(110, -125)],
	[Vector2(-112, -125), Vector2(112, -125)],
	[Vector2(0, -30), Vector2(0, -125)],
	[Vector2(-90, 40), Vector2(-90, 84)],
	[Vector2(96, 40), Vector2(96, 88)],
]
# Mud trails, on foot.
const TRAILS := [
	[Vector2(44, -26), Vector2(70, -50)],
	[Vector2(-44, -26), Vector2(-56, -52)],
	[Vector2(-108, -34), Vector2(-70, -90)],
	[Vector2(-70, -90), Vector2(-40, -122)],
	[Vector2(108, -40), Vector2(70, -90)],
	[Vector2(70, -90), Vector2(40, -122)],
]

# How far (x, z) is from dry ground: negative inside it.
static func clear_of(x: float, z: float) -> float:
	var best := INF
	for r: Array in YARDS:
		var dx := maxf(r[0] - x, x - r[1])
		var dz := maxf(r[2] - z, z - r[3])
		var d := maxf(dx, dz) if dx < 0.0 or dz < 0.0 else Vector2(dx, dz).length()
		best = minf(best, d)
	var p := Vector2(x, z)
	for r: Array in ROADS:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, r[0], r[1])) - 5.0)
	for r: Array in TRAILS:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, r[0], r[1])) - 2.0)
	return best

# How much room a tree has: clear of dry ground, the boardwalks and the top of the levee.
static func _room(x: float, z: float) -> float:
	var room := clear_of(x, z)
	var p := Vector2(x, z)
	for r: Array in [[Vector2(-92, 100), Vector2(86, 100)], [Vector2(0, 38), Vector2(0, 102)]]:
		room = minf(room, p.distance_to(Geometry2D.get_closest_point_to_segment(p, r[0], r[1])) - 2.0)
	if absf(x) < 118.0 and absf(z - LEVEE_Z) < 9.0:
		room -= 2.0
	return room

static func ground(x: float, z: float) -> float:
	var low := BED * clampf(clear_of(x, z) / 4.0, 0.0, 1.0)
	var bank := LEVEE * minf(clampf((22.0 - absf(z - LEVEE_Z)) / 15.0, 0.0, 1.0), clampf((134.0 - absf(x)) / 15.0, 0.0, 1.0))
	return maxf(low, bank) if bank > 0.0 else low

static func build(s) -> Dictionary:
	var whole: Node3D = s.root
	var kit := Kit.new()
	_earth(s, kit)
	for part in [[Poopies, "compound"], [Locations, "homestead"], [Locations, "porkatory"], [Locations, "gospel"],
			[Locations, "deliverance"], [Locations, "hills"], [Locations, "roadside"], [Locations, "boardwalks"]]:
		var zone := Node3D.new()
		zone.name = String(part[1]).capitalize()
		whole.add_child(zone)
		s.root = zone
		var script: GDScript = part[0]
		script.call(part[1], s, kit)
		tile_boxes(zone)
		s.join_static(zone)
	var green := Node3D.new()
	green.name = "Swamp"
	whole.add_child(green)
	s.root = green
	Flora.grow(s, HALF_X - 4.0, HALF_Z - 4.0, WATER, func(x: float, z: float) -> float: return _room(x, z), func(x: float, z: float) -> float: return ground(x, z))
	s.root = whole
	_graphs(s, kit)
	return {"void_y": -12.0, "loose_ground": true, "vehicle_respawn": 25.0}

# The bed of the swamp, poured in forty metre squares so each is lit by the lamps near it.
static func _earth(s, kit) -> void:
	var whole: Node3D = s.root
	var earth := Node3D.new()
	earth.name = "Earth"
	whole.add_child(earth)
	s.root = earth
	var mud: StandardMaterial3D = kit.mud(s)
	var grass: StandardMaterial3D = kit.moss_ground(s)
	var road: StandardMaterial3D = kit.gravel(s)
	var cell := 24.0
	var z := -HALF_Z
	while z < HALF_Z:
		var x := -HALF_X
		while x < HALF_X:
			var x1 := minf(x + cell, HALF_X)
			var z1 := minf(z + cell, HALF_Z)
			var middle := clear_of((x + x1) * 0.5, (z + z1) * 0.5)
			var bank := ground((x + x1) * 0.5, (z + z1) * 0.5) > 0.5
			Skate.field(s, x, x1, z, z1, 2.0, func(px: float, pz: float) -> float: return ground(px, pz),
				grass if bank else mud if middle > 2.0 else grass if middle < -4.0 else mud)
			x = x1
		z += cell
	# Crushed shell and gravel on the causeways, laid on the flat (they climb the levee with the ground).
	for r: Array in ROADS:
		var from: Vector2 = r[0]
		var to: Vector2 = r[1]
		var along := (to - from).normalized()
		var side := along.orthogonal() * 3.6
		var long := from.distance_to(to)
		var done := 0.0
		while done < long - 0.01:
			var next := minf(done + 24.0, long)
			var a := from + along * done
			var b := from + along * next
			Skate.field(s, minf(a.x, b.x) - absf(side.x), maxf(a.x, b.x) + absf(side.x), minf(a.y, b.y) - absf(side.y), maxf(a.y, b.y) + absf(side.y), 2.0,
				func(px: float, pz: float) -> float: return ground(px, pz) + 0.025, road)
			done = next
	# Nobody leaves: the forest beyond is only for looking at.
	var edge := StaticBody3D.new()
	edge.name = "Edge"
	edge.set_meta("no_eyes", true)
	earth.add_child(edge)
	for spec in [[Vector3(HALF_X + 1, 15, 0), Vector3(2, 40, HALF_Z * 2)], [Vector3(-HALF_X - 1, 15, 0), Vector3(2, 40, HALF_Z * 2)],
			[Vector3(0, 15, HALF_Z + 1), Vector3(HALF_X * 2, 40, 2)], [Vector3(0, 15, -HALF_Z - 1), Vector3(HALF_X * 2, 40, 2)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec[1]
		shape.shape = box
		shape.position = spec[0]
		edge.add_child(shape)
	var floor_below := MeshInstance3D.new()
	floor_below.name = "FarBed"
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	floor_below.mesh = plane
	floor_below.material_override = s.m(Color("14150e"), 0.0, 1.0)
	floor_below.position.y = BED - 0.5
	earth.add_child(floor_below)
	var water := MeshInstance3D.new()
	water.name = "Water"
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(560, 520)
	water.mesh = sheet
	var wet := ShaderMaterial.new()
	wet.shader = load("res://vault/bayou_water.gdshader")
	water.material_override = wet
	water.position.y = WATER
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	earth.add_child(water)
	s.root = whole

static func _id(p: Vector3) -> String:
	return "n%d_%d_%d" % [roundi(p.x), roundi(p.y), roundi(p.z)]

static func _link(s, id: String, own: Array) -> void:
	var mine := {}
	for p: Vector3 in own:
		mine[_id(p)] = true
	var at: Vector3 = s.nav[id]
	var best := ""
	var reach := 24.0
	for other: String in s.nav:
		var p: Vector3 = s.nav[other]
		if other != id and not mine.has(other) and absf(p.y - at.y) < 1.0 and p.distance_to(at) < reach:
			best = other
			reach = p.distance_to(at)
	if best != "":
		s.chain([id, best])

# A walk as points; long legs are cut so no edge is more than 18 m, and shared ends join up.
static func path(s, points: Array) -> void:
	var ids := []
	for i in points.size():
		var p: Vector3 = points[i]
		if i > 0:
			var from: Vector3 = points[i - 1]
			var cuts := ceili(from.distance_to(p) / 18.0)
			for k in range(1, cuts):
				var mid := from.lerp(p, float(k) / cuts)
				if absf(from.y - p.y) < 0.6:
					mid.y = maxf(mid.y, ground(mid.x, mid.z) + 0.2)
				var mid_id := "n%d_%d_%d" % [roundi(mid.x), roundi(mid.y), roundi(mid.z)]
				s.node(mid_id, mid)
				ids.append(mid_id)
		var id := "n%d_%d_%d" % [roundi(p.x), roundi(p.y), roundi(p.z)]
		s.node(id, p)
		ids.append(id)
	s.chain(ids)

static func _road(s, points: Array) -> void:
	var ids := []
	var walk := []
	for i in points.size():
		var p: Vector2 = points[i]
		if i > 0:
			var from: Vector2 = points[i - 1]
			var cuts := ceili(from.distance_to(p) / 18.0)
			for k in range(1, cuts):
				var mid := from.lerp(p, float(k) / cuts)
				var id := "r%d_%d" % [roundi(mid.x), roundi(mid.y)]
				s.vnode(id, Vector3(mid.x, ground(mid.x, mid.y) + 0.2, mid.y))
				ids.append(id)
				walk.append(Vector3(mid.x, ground(mid.x, mid.y) + 0.2, mid.y))
		var here := "r%d_%d" % [roundi(p.x), roundi(p.y)]
		s.vnode(here, Vector3(p.x, ground(p.x, p.y) + 0.2, p.y))
		ids.append(here)
		walk.append(Vector3(p.x, ground(p.x, p.y) + 0.2, p.y))
	s.vchain(ids)
	path(s, walk)

static func _graphs(s, kit) -> void:
	_road(s, [Vector2(-164, 40), Vector2(-110, 40), Vector2(-90, 40), Vector2(-53, 40), Vector2(0, 40), Vector2(43, 40), Vector2(96, 40), Vector2(110, 40), Vector2(164, 40)])
	for side in [-110.0, 110.0]:
		_road(s, [Vector2(side, 40), Vector2(side, -30), Vector2(side, -100), Vector2(side, -112), Vector2(side, -125)])
	_road(s, [Vector2(-110, -125), Vector2(-40, -125), Vector2(0, -125), Vector2(40, -125), Vector2(110, -125)])
	_road(s, [Vector2(0, -30), Vector2(0, -100), Vector2(0, -112), Vector2(0, -125)])
	_road(s, [Vector2(-90, 40), Vector2(-90, 82)])
	_road(s, [Vector2(96, 40), Vector2(96, 86)])
	for r: Array in TRAILS:
		var points := []
		# Close enough together to follow the ground up the levee.
		var steps := ceili((r[0] as Vector2).distance_to(r[1]) / 7.0)
		for k in steps + 1:
			var p: Vector2 = (r[0] as Vector2).lerp(r[1], float(k) / steps)
			points.append(Vector3(p.x, ground(p.x, p.y) + 0.2, p.y))
		var fresh := [not s.nav.has(_id(points[0])), not s.nav.has(_id(points[-1]))]
		path(s, points)
		for end in 2:
			if fresh[end]:
				_link(s, _id(points[0 if end == 0 else -1]), points)
	for walk: Array in kit.walks:
		# A walk that starts somewhere new starts out of doors: tie it to the nearest way already laid.
		var fresh_start: bool = not s.nav.has(_id(walk[0]))
		path(s, walk)
		if fresh_start:
			_link(s, _id(walk[0]), walk)
	for at: Vector3 in [Vector3(-12, 0.8, 22), Vector3(14, 0.8, 24), Vector3(-21, 0.8, -26), Vector3(34, 0.8, 30), Vector3(-134, 0.8, -6), Vector3(132, 0.8, -8),
			Vector3(-96, 0.8, 86), Vector3(92, 0.8, 90), Vector3(-44, 0.8, 68), Vector3(29, 0.8, 68), Vector3(-60, 0.8, -48), Vector3(64, 0.8, -44),
			Vector3(0, 0.8, -70), Vector3(-150, 0.8, 40), Vector3(150, 0.8, 40), Vector3(-70, 5.8, -125), Vector3(72, 5.8, -125)]:
		s.spawns.append(at)
	for at: Vector3 in [Vector3(-30, 0.8, 30), Vector3(30, 0.8, 14), Vector3(0, 0.8, -50), Vector3(0, 0.8, -90), Vector3(-110, 0.8, -70), Vector3(110, 0.8, -90),
			Vector3(-40, 5.8, -125), Vector3(40, 5.8, -125), Vector3(-90, 0.8, 62), Vector3(96, 0.8, 64), Vector3(-150, 0.8, 34), Vector3(150, 0.8, 46), Vector3(70, -0.1, -90), Vector3(-70, -0.1, -90)]:
		s.spots.append(at)
	s.spots.append_array(kit.spots)
	for spec in [["car", Vector3(-24, 1.0, 22), PI / 2], ["car", Vector3(58, 1.0, 40), -PI / 2], ["bike", Vector3(24, 1.0, 30), 0.0],
			["car", Vector3(-110, 1.0, -70), 0.0], ["bike", Vector3(96, 1.0, 70), 0.0], ["car", Vector3(0, 1.0, -70), PI], ["bike", Vector3(-60, 6.0, -125), PI / 2], ["car", Vector3(150, 1.0, 40), PI / 2]]:
		s.vspawns.append({"kind": spec[0], "pos": spec[1], "yaw": spec[2]})
