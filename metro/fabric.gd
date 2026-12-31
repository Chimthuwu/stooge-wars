extends RefCounted
# The new parts of the city: the streets that join the six districts, and the quarters between them.
# Everything is drawn in the world's own metres with the city kit (vault/city_kit.gd), then laid down
# as tiles by tools/metro_bake.gd. Streets, canal, railways and the ground are "streets"; each quarter
# is one more. What stands on the ordinary lots is Redline's and Midnight's own stock of buildings;
# the places worth walking to are metro/places.gd's.
const Plan := preload("res://metro/plan.gd")
const Lines := preload("res://metro/lines.gd")
const Kit := preload("res://metro/street_kit.gd")
const Life := preload("res://metro/life.gd")
const Rooms := preload("res://metro/rooms.gd")
const Red := preload("res://vault/redline_blocks.gd")
const Night := preload("res://vault/midnight_blocks.gd")
const Places := preload("res://metro/places.gd")
const Hog := preload("res://vault/hog_kit.gd")
const Traffic := preload("res://civil_traffic.gd")

# name, along, where, from, to, half its width, its pavement. Several run straight on from a
# district's own ring road, so that the districts are part of the grid and not islands in it.
const ROADS := [
	["NORTH AVENUE", "x", -236.0, -1128.0, 2040.0, 9.0, 4.2],
	["MARKET STREET", "x", -116.0, -480.0, 1410.0, 7.0, 3.8],
	["CENTRAL STREET", "x", 50.0, -180.0, 522.0, 8.0, 4.0],
	["PARK STREET", "x", 150.0, -164.0, 522.0, 7.0, 3.8],
	["FLAMINGO BOULEVARD", "x", 240.0, -164.0, 1050.0, 7.0, 4.0],
	["SOUTH STREET", "x", 222.0, -1066.0, -496.0, 7.0, 3.4],
	["PALM ROAD", "x", 353.0, -1066.0, -127.0, 7.0, 4.0],
	["LAGOON ROAD", "x", 457.0, -1066.0, -127.0, 7.0, 4.0],
	["SHORE DRIVE", "x", 561.0, -1066.0, -127.0, 8.0, 5.0],
	["DOCK STREET", "x", 353.0, 427.0, 1050.0, 7.0, 4.0],
	["CUSTOMS ROAD", "x", 457.0, 427.0, 1050.0, 7.0, 4.0],
	["QUAY ROAD", "x", 561.0, 427.0, 1050.0, 8.0, 5.0],
	["TERRACE STREET", "x", 50.0, 883.0, 1050.0, 7.0, 3.8],
	["WESTGATE", "x", -340.0, -40.0, 2.0, 9.0, 3.5],
	["PASS ROAD", "x", -750.0, -80.0, -40.0, 7.0, 3.5],
	["TOUGE ROAD", "x", -790.0, -1128.0, -1079.0, 7.0, 3.5],
	["EAST GATE", "x", -340.0, 1038.0, 1050.0, 9.0, 3.5],
	["WEST DRIVE", "z", -1066.0, -236.0, 561.0, 8.0, 4.0],
	["MOUNTAIN ROAD", "z", -1128.0, -790.0, -236.0, 7.0, 3.5],
	["CANALSIDE", "z", -480.0, -236.0, 37.0, 7.0, 3.8],
	["STRIP ROAD", "z", -330.0, -236.0, 37.0, 8.0, 4.0],
	["TOWER AVENUE", "z", -180.0, -236.0, 37.0, 8.0, 4.0],
	["DIVISION AVENUE", "z", -40.0, -1160.0, 240.0, 9.0, 7.0],
	["EXCHANGE STREET", "z", 110.0, -236.0, 240.0, 8.0, 4.2],
	["MERIDIAN STREET", "z", 240.0, -236.0, 240.0, 7.0, 4.0],
	["BANK STREET", "z", 380.0, -236.0, 240.0, 7.0, 4.0],
	["HARBOUR ROAD", "z", 522.0, -268.0, 640.0, 9.0, 7.0],
	["HOSPITAL ROAD", "z", 660.0, -236.0, -47.0, 7.0, 4.0],
	["COLLEGE ROAD", "z", 800.0, -236.0, -47.0, 7.0, 4.0],
	["ORCHARD ROAD", "z", 930.0, -236.0, 240.0, 7.0, 4.0],
	["EAST DRIVE", "z", 1050.0, -616.0, 561.0, 8.0, 4.0],
	["LAGOON WALK", "z", -930.0, 222.0, 561.0, 6.0, 3.6],
	["PALM WALK", "z", -780.0, 222.0, 561.0, 6.0, 3.6],
	["CORAL WALK", "z", -640.0, 222.0, 561.0, 6.0, 3.6],
	["CANAL STREET", "z", -480.0, 306.0, 561.0, 7.0, 3.8],
	["PIER STREET", "z", -330.0, 306.0, 561.0, 7.0, 3.8],
	["FRONT STREET", "z", -180.0, 306.0, 561.0, 7.0, 3.8],
	["STADIUM WAY", "z", 700.0, 240.0, 561.0, 7.0, 4.0],
	["CRANE STREET", "z", 870.0, 240.0, 561.0, 7.0, 4.0],
	# Ways through the backs of the old districts, so that each is part of the town round it.
	["SUMMIT STREET", "x", -965.0, -40.0, 3.0, 6.0, 3.0],
	["KILN STREET", "x", -682.0, -40.0, 3.0, 6.0, 3.0],
	["HARUNA STREET", "x", -631.0, -83.0, -40.0, 6.0, 3.0],
	["AKINA STREET", "x", -497.0, -83.0, -40.0, 6.0, 3.0],
	["FURNACE STREET", "x", -462.0, -40.0, 3.0, 6.0, 3.0],
	["ORBIT LANE", "x", -95.0, -1066.0, -1019.0, 6.0, 2.6],
	["OCEAN LANE", "x", 0.0, -1066.0, -1019.0, 6.0, 2.6],
	["PALMETTO LANE", "x", 100.0, -1066.0, -1019.0, 6.0, 2.6],
	["PITLANE", "z", 100.0, -266.0, -236.0, 5.0, 2.6],
	["GRID STREET", "z", 977.0, -266.0, -236.0, 5.0, 2.6],
	# Hobb County (metro/hobb.gd). The wide ones have a railway over them.
	["FAIRGROUND ROAD", "x", -616.0, 1050.0, 2040.0, 6.5, 3.2],
	["MILL ROAD", "x", -496.0, 1050.0, 1430.0, 6.5, 3.2],
	["COLD STORE ROAD", "x", -496.0, 1710.0, 2040.0, 6.5, 3.2],
	["LEVEE ROAD", "x", -376.0, 1050.0, 1430.0, 9.0, 4.2],
	["TANNERY ROAD", "x", -376.0, 1710.0, 2040.0, 9.0, 4.2],
	["HOBB STREET", "x", -286.0, 1050.0, 2040.0, 6.5, 3.2],
	["STATION STREET", "x", -186.0, 1050.0, 2040.0, 6.5, 3.2],
	["MERCY ROAD", "x", -116.0, 1730.0, 2040.0, 7.0, 3.8],
	["HIGH STREET", "x", -6.0, 1050.0, 1444.0, 6.5, 3.2],
	["GLASS STREET", "x", -6.0, 1696.0, 2040.0, 6.5, 3.2],
	["MARSH ROAD", "x", 88.0, 1050.0, 1410.0, 6.5, 3.2],
	["MARINA ROAD", "x", 88.0, 1730.0, 2040.0, 6.5, 3.2],
	["LAKE ROAD", "x", 180.0, 1050.0, 2040.0, 9.0, 4.2],
	["COUNTY LINE ROAD", "z", 1110.0, -616.0, 180.0, 6.5, 3.2],
	["COOPER STREET", "z", 1210.0, -616.0, 180.0, 6.5, 3.2],
	["CHAPEL STREET", "z", 1310.0, -616.0, 180.0, 9.0, 7.0],
	["DRY DOCK STREET", "z", 1410.0, -616.0, 180.0, 6.5, 3.2],
	["FEED STREET", "z", 1490.0, -286.0, -186.0, 6.5, 3.2],
	["MAIN STREET", "z", 1570.0, -314.0, -171.5, 6.5, 3.2],
	["PACKING STREET", "z", 1650.0, -286.0, -186.0, 6.5, 3.2],
	["REFINERY LANE", "z", 1570.0, -616.0, -561.5, 6.5, 3.2],
	["FERRY LANE", "z", 1597.0, 91.0, 180.0, 6.0, 3.0],
	["LAUREL STREET", "z", 1730.0, -616.0, 180.0, 6.5, 3.2],
	["MERCY STREET", "z", 1830.0, -616.0, 180.0, 9.0, 7.0],
	["ORCHID STREET", "z", 1930.0, -616.0, 180.0, 6.5, 3.2],
	["EASTGATE ROAD", "z", 2030.0, -616.0, 180.0, 6.5, 3.2],
	# Into Halfmoon. New streets go last: what stands along each is thrown by its number in this list.
	["MOON GATE", "z", -775.0, -236.0, -205.0, 6.0, 3.0],
	["TIDE STREET", "z", -780.0, 205.0, 222.0, 6.0, 3.0],
]
const CANAL := [-524.0, -506.0]
const CANAL_Z := [-205.0, 640.0]
const QUAY := 575.0
const BAY := 214.0          # Hobb County's shore: open water from here to the sea, east of the port

const STONE := Color(0.50, 0.48, 0.47)
const TAR := Color(0.36, 0.36, 0.38)
const WALK := Color(0.56, 0.54, 0.53)

static var ghost = null      # a kit that draws only what became of Hobb (vault/hog_ghost.gd), in place of its yards
static var last: Kit        # what raised the last quarter, for whoever lays something over it (metro/ruin.gd)

static func raise(top: Node3D, id: String) -> Dictionary:
	var s = preload("res://arena_site.gd").new()
	s.root = top
	var models = preload("res://vault/neon_kit.gd").new(top)
	models.prop_shade = Vector3(0.96, 0.94, 0.90)
	var crowd = preload("res://civilians.gd").new()
	crowd.name = "People"
	top.add_child(crowd)
	var k: Kit = Kit.new(top, 20260 + hash(id) % 1000)
	last = k
	k.setup(s, models, crowd)
	_dress_ground(k)
	Life.reserve(k)
	match id:
		"streets": _streets(k)
		"downtown": _downtown(k)
		"midtown": _old_town(k)
		"eastside": _eastside(k)
		"palmgrove": _palmgrove(k)
		"front": _front_quarter(k)
		"port": _port(k)
		"halfmoon": load("res://metro/halfmoon.gd").build(k)
		"hobb":
			var hog = ghost if ghost else Hog.new(top, 6661)
			if not ghost:
				hog.calm = true
				hog.setup(s, models, crowd)
				hog.skins.ground = k.skins.ground
				hog.skins.wall = k.skins.wall
			load("res://metro/hobb.gd").build(k, hog)
			hog.at(0, 0, 0)
			if not ghost:
				hog.commit()
				k.pools.append_array(hog.pools)
	if id != "streets":
		Life.walls(k)
		var file := FileAccess.open("res://metro/tiles/%s_doors.txt" % id, FileAccess.WRITE)      # read by the streets, which come last
		for p: Vector3 in k.doors: file.store_line("%.2f %.2f" % [p.x, p.z])
	k.at(0, 0, 0)
	k.commit()
	models.commit()
	preload("res://vault/redline_city.gd")._pools(s, k.pools)
	return {"crop": [-9000.0, 9000.0, -9000.0, 9000.0], "drop": [], "info": _info(id)}

# The districts' ground and walls went through the surface pass; the new streets take the same skins.
static func _dress_ground(k: Kit) -> void:
	for file in DirAccess.get_files_at("res://metro/mat"):
		if not file.begins_with("s") or not file.ends_with(".res"): continue
		var skin = load("res://metro/mat/" + file)
		if not (skin is ShaderMaterial) or not skin.shader: continue
		if skin.shader.resource_path.ends_with("city_ground.gdshader") and skin.get_shader_parameter("sets_bound"): k.skins.ground = skin
		if skin.shader.resource_path.ends_with("city_wall.gdshader") and skin.get_shader_parameter("sets_bound"): k.skins.wall = skin

static func road(axis: String, at: float) -> Array:
	for r: Array in ROADS:
		if r[1] == axis and absf(r[2] - at) < 0.6: return r
	return []

# The block between four lines. A line that is a street gives way to its pavement; any other is an edge.
static func block(xa: float, xb: float, za: float, zb: float) -> Rect2:
	var a := road("z", xa)
	var b := road("z", xb)
	var c := road("x", za)
	var d := road("x", zb)
	var x0: float = xa + (a[5] + a[6] if a else 0.0)
	var x1: float = xb - (b[5] + b[6] if b else 0.0)
	var z0: float = za + (c[5] + c[6] if c else 0.0)
	var z1: float = zb - (d[5] + d[6] if d else 0.0)
	return Rect2(x0, z0, x1 - x0, z1 - z0)

# ------------------------------------------------------------------ the streets

static func _streets(k: Kit) -> void:
	k.at(0, 0, 0)
	_plates(k)
	for i in ROADS.size(): _road(k, i)
	_corners(k)
	_canal(k)
	Lines.build(k, ROADS)
	_division(k)
	_edges(k)
	_shores(k)
	k.at(0, 0, 0)
	for i in ROADS.size(): _life(k, i)

# Last, so that it goes round whatever else is on the pavement.
const OVER := {"MARKET STREET": "bulbs", "CANALSIDE": "bulbs", "STRIP ROAD": "bunting", "PIER STREET": "bulbs", "FRONT STREET": "bunting", "CANAL STREET": "bunting", "CENTRAL STREET": "flags",
	"MERIDIAN STREET": "flags", "BANK STREET": "flags", "EXCHANGE STREET": "flags", "PARK STREET": "flags", "SHORE DRIVE": "flags", "TERRACE STREET": "bulbs", "PALM WALK": "bulbs", "CORAL WALK": "bunting", "TOWER AVENUE": "bulbs", "ORCHARD ROAD": "bunting"}
static func _life(k: Kit, index: int) -> void:
	var r: Array = ROADS[index]
	var spots := func(u: float, y: float, v: float) -> Vector3: return _at(r, u, y, v)
	var cuts: Array = [[r[3] - 1.0, r[3]]] + _spans(r) + [[r[4], r[4] + 1.0]]
	var gaps: Array = []
	for i in cuts.size() - 1:
		var lo: float = maxf(cuts[i][1], r[3])
		var hi: float = minf(cuts[i + 1][0], r[4])
		if hi - lo > 12.0: gaps.append([lo, hi])
	if OVER.has(r[0]): Life.over(k, r, gaps, spots, OVER[r[0]])
	for gap: Array in gaps:
		for side in [-1.0, 1.0]:
			if _blocked(r, (gap[0] + gap[1]) * 0.5, side * (r[5] + r[6] * 0.5)): continue
			var yaw := (0.0 if side < 0 else PI) if r[1] == "x" else (PI / 2 if side > 0 else -PI / 2) * -1.0
			Life.pavement(k, spots, gap[0], gap[1], r[5], r[6], side, yaw, index)

# The ground wherever no district has its own.
static func _plates(k: Kit) -> void:
	var xs: Array = [-1190.0, 1130.0, 2130.0, 1062.0, 2042.0, 1430.0, 1710.0, CANAL[0], CANAL[1], -127.0, 427.0]
	var zs: Array = [-1240.0, 700.0, BAY, -628.0, 196.0, -316.0, -561.0, QUAY, CANAL_Z[0]]
	for id: String in Plan.DISTRICTS:
		var d: Dictionary = Plan.DISTRICTS[id]
		xs.append_array([d.at.x + d.crop[0], d.at.x + d.crop[1]])
		zs.append_array([d.at.z + d.crop[2], d.at.z + d.crop[3]])
	for hole: Rect2 in Lines.DEEP_HOLES + [Plan.HALFMOON]:
		xs.append_array([hole.position.x, hole.end.x])
		zs.append_array([hole.position.y, hole.end.y])
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var x0: float = xs[i]
			var x1: float = xs[i + 1]
			var z0: float = zs[j]
			var z1: float = zs[j + 1]
			if x1 - x0 < 0.01 or z1 - z0 < 0.01: continue
			var x := (x0 + x1) * 0.5
			var z := (z0 + z1) * 0.5
			if z > CANAL_Z[0] and x > CANAL[0] and x < CANAL[1]: continue
			if z > QUAY and x < 427.0 or z > BAY and x > 1130.0: continue
			var mine := true
			for id: String in Plan.DISTRICTS:
				var d: Dictionary = Plan.DISTRICTS[id]
				if x > d.at.x + d.crop[0] and x < d.at.x + d.crop[1] and z > d.at.z + d.crop[2] and z < d.at.z + d.crop[3]: mine = false
			if (Lines.DEEP_HOLES + [Plan.HALFMOON]).any(func(h): return h.has_point(Vector2(x, z))): mine = false
			if not mine: continue
			var green: bool = (x < -526.0 and z > 212.0) or x < -1079.0 or z < -1019.0 or x > 1062.0 and (x > 2042.0 or z < -628.0 or z > 196.0 and z < BAY and x < 1130.0 or z > BAY or x > 1430.0 and x < 1710.0 and z < -300.0)
			k.floor_(x0, x1, z0, z1, Kit.GRASS if green else Kit.PAVING, Color(0.27, 0.42, 0.20) if green else WALK * 0.94, 0.0)
			k._solid_box(Vector3(x, -1.0, z), Vector3(x1 - x0, 2.0, z1 - z0))

static func _spans(r: Array, extra := 0.0) -> Array:
	# Where other streets meet this one: [from, to, the other street].
	var out: Array = []
	for o: Array in ROADS:
		if o[1] == r[1]: continue
		if o[2] < r[3] - 9.0 or o[2] > r[4] + 9.0 or o[3] > r[2] + r[5] + 1.0 or o[4] < r[2] - r[5] - 1.0: continue
		out.append([o[2] - o[5] - extra, o[2] + o[5] + extra, o])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out

static func _at(r: Array, u: float, y: float, v: float) -> Vector3:
	return Vector3(u, y, r[2] + v) if r[1] == "x" else Vector3(r[2] - v, y, u)

static func _strip(k: Kit, r: Array, u0: float, u1: float, v0: float, v1: float, style: int, col: Color, y: float) -> void:
	var a := _at(r, u0, 0, v0)
	var b := _at(r, u1, 0, v1)
	k.floor_(minf(a.x, b.x), maxf(a.x, b.x), minf(a.z, b.z), maxf(a.z, b.z), style, col, y)

static func _paint(k: Kit, r: Array, u0: float, u1: float, v0: float, v1: float, col: Color, y := 0.034) -> void:
	var a := _at(r, u0, 0, v0)
	var b := _at(r, u1, 0, v1)
	k.line(minf(a.x, b.x), maxf(a.x, b.x), minf(a.z, b.z), maxf(a.z, b.z), col, y)

static func _road(k: Kit, index: int) -> void:
	var r: Array = ROADS[index]
	var half: float = r[5]
	var walk: float = r[6]
	var along_x: bool = r[1] == "x"
	k.rng.seed = 31000 + index * 57
	_strip(k, r, r[3], r[4], -half, half, Kit.ASPHALT, TAR, 0.016 if along_x else 0.020)
	var meets := _spans(r)
	var u: float = r[3]
	var cuts: Array = [[r[3] - 1.0, r[3], []]] + meets + [[r[4], r[4] + 1.0, []]]
	var late := 0
	var white := Color(0.78, 0.77, 0.72)
	for i in cuts.size() - 1:
		var lo: float = maxf(cuts[i][1], r[3])
		var hi: float = minf(cuts[i + 1][0], r[4])
		if cuts[i][2] and cuts[i][2][0] in ["MOON GATE", "TIDE STREET"]: late += 1      # these two came later: the clutter past them stays as it was
		if hi - lo < 3.0: continue
		var from := lo + (5.6 if not cuts[i][2].is_empty() else 0.0)
		var to := hi - (5.6 if not cuts[i + 1][2].is_empty() else 0.0)
		# A double line down the middle, a broken one between the lanes of a wide street, and zebras.
		for v in [-0.18, 0.18]: _paint(k, r, from, to, v - 0.06, v + 0.06, Color(0.80, 0.60, 0.14))
		if half >= 8.0:
			var d := from + 1.0
			while d < to - 3.0:
				for v in [-half * 0.5, half * 0.5]: _paint(k, r, d, d + 3.0, v - 0.06, v + 0.06, white)
				d += 9.0
		for end: Array in [[lo, 1.0, cuts[i][2]], [hi, -1.0, cuts[i + 1][2]]]:
			if end[2].is_empty() or hi - lo < 16.0: continue
			for q in int(half * 2.0 / 1.1):
				var v := -half + 0.6 + q * 1.1
				_paint(k, r, minf(end[0] + end[1] * 1.0, end[0] + end[1] * 4.0), maxf(end[0] + end[1] * 1.0, end[0] + end[1] * 4.0), v, v + 0.55, white)
			var stop: float = end[0] + end[1] * 5.0
			_paint(k, r, stop - 0.15, stop + 0.15, 0.4 if end[1] < 0 else -half + 0.3, half - 0.3 if end[1] < 0 else -0.4, white)
			_signal(k, r, end[0] + end[1] * 0.9, end[1], half)
		for side in [-1.0, 1.0]:
			_pavement(k, r, lo, hi, side, half, walk, i - late + int(side))
	if r[0] != "" and absf(r[4] - r[3]) > 60.0:
		for m: Array in meets:
			if m[1] - m[0] > 10.0: _nameplate(k, r, m[0] - 1.2, half + 0.7)

static func _nameplate(k: Kit, r: Array, u: float, v: float) -> void:
	var p := _at(r, u, 0, v)
	k.tube("metal", p, p + Vector3.UP * 3.1, 0.045, Kit.DARK, false, 5)
	var yaw := 0.0 if r[1] == "x" else PI / 2
	k.box("paint", p + Vector3.UP * 3.0, Vector3(String(r[0]).length() * 0.17 + 0.3, 0.36, 0.05), Color(0.03, 0.20, 0.13), false, Vector3(0, yaw, 0))
	for back in [0.0, PI]:
		k.words(r[0], p + Vector3.UP * 3.0 + Basis(Vector3.UP, yaw + back) * Vector3(0, 0, 0.03), yaw + back, 0.24, Color(0.95, 0.97, 0.93))

# The pavement of one side between two crossings, and what stands on it.
static func _pavement(k: Kit, r: Array, lo: float, hi: float, side: float, half: float, walk: float, salt: int) -> void:
	if _blocked(r, (lo + hi) * 0.5, side * (half + walk * 0.5)): return
	_strip(k, r, lo, hi, side * half, side * (half + walk), Kit.PAVING, WALK, 0.026)
	# A kerb you see and do not trip on.
	var u := lo
	while u < hi - 0.1:
		var to := minf(u + 30.0, hi)
		k.box("concrete", _at(r, (u + to) * 0.5, 0.05, side * (half + 0.12)), Vector3(to - u, 0.10, 0.24) if r[1] == "x" else Vector3(0.24, 0.10, to - u), Color(0.62, 0.61, 0.59), false)
		u = to
	var yaw := (0.0 if side < 0 else PI) if r[1] == "x" else (PI / 2 if side > 0 else -PI / 2) * -1.0
	var high: bool = Lines.LINES.any(func(l): return l.along == r[1] and absf(l.at - r[2]) < 1.0 and l.lo < r[4] and l.hi > r[3])
	var leafy: bool = r[2] < 1060.0 and (r[2] > 200.0 and r[1] == "x" or r[3] > 200.0)
	var beach: bool = r[4] < -100.0 and leafy
	u = lo + 7.0
	var n := absi(int(lo)) + salt
	while u < hi - 6.0:
		n += 1
		var edge := half + 0.75
		var p := _at(r, u, 0.03, side * edge)
		var busy: bool = high and _near_stop(r, u)
		if n % 4 == 0 and not high or n % 3 == 0 and high and not busy:
			k.lamp(p, 1.8 if walk > 3.6 else 1.4, yaw, n % 8 != 0, 6.4)
		elif not busy and n % 4 == 2:
			if beach: preload("res://vault/neon_shores.gd").palm(k.s, k.kit, p, n, 0.8)
			else:
				k.box("concrete", p + Vector3.UP * 0.03, Vector3(1.5, 0.08, 1.5), Color(0.40, 0.38, 0.36), false)
				k.box("paint", p + Vector3.UP * 0.05, Vector3(1.2, 0.08, 1.2), Color(0.14, 0.10, 0.07), false)
				k.tree(p, k.rng.randf_range(1.0, 1.45), [Color(0.17, 0.36, 0.16), Color(0.22, 0.40, 0.15), Color(0.42, 0.34, 0.12), Color(0.46, 0.24, 0.30)][absi(hash(r[0])) % 4])
		elif n % 8 == 1 and not busy:
			match (n / 8 + salt) % 6:
				0, 3: k.bin(p)
				1: k.seat(_at(r, u, 0.03, side * (half + walk - 0.7)), yaw + PI, n % 3)
				2: _bus_stop(k, _at(r, u, 0.03, side * (half + 1.5)), yaw)
				4: k.bikes(p + Vector3(0, 0, 0), 3)
				5: _hydrant(k, p)
		# Cars along the kerb, away from the crossings.
		if n % 3 == 1 and u > lo + 14.0 and u < hi - 14.0 and k.rng.randf() < 0.55 and half >= 7.0 and not high:
			k.car(_at(r, u + 2.0, 0.02, side * (half - 1.25)), (PI / 2 if r[1] == "x" else 0.0) + (0.0 if side < 0 else PI))
		if n % 5 == 0 and hi - lo > 40.0:
			var v := side * (half + walk * 0.62)
			var a := _at(r, u, 0.04, v)
			var b := _at(r, minf(u + k.rng.randf_range(18.0, 46.0), hi - 2.0), 0.04, v)
			k.person("walk", a, 0.0, b)
		u += 3.6

static func _near_stop(r: Array, u: float) -> bool:
	for line: Dictionary in Lines.LINES:
		if line.along == r[1] and absf(line.at - r[2]) < 1.0:
			return line.stops.any(func(s): return u > s[0] - 34.0 and u < s[0] + 30.0)
	return false

# Pavement never runs into a district: it has its own.
static func _blocked(r: Array, u: float, v: float) -> bool:
	var p := _at(r, u, 0, v)
	for id: String in Plan.DISTRICTS:
		var d: Dictionary = Plan.DISTRICTS[id]
		if p.x > d.at.x + d.crop[0] and p.x < d.at.x + d.crop[1] and p.z > d.at.z + d.crop[2] and p.z < d.at.z + d.crop[3]: return true
	return p.x > CANAL[0] - 2.0 and p.x < CANAL[1] + 2.0 and p.z > CANAL_Z[0]

static func _signal(k: Kit, r: Array, u: float, way: float, half: float) -> void:
	var side := 1.0 if way < 0 else -1.0
	var p := _at(r, u, 0, side * (half + 0.55))
	var over := _at(r, u, 6.0, side * (half * 0.45))
	k.tube("metal", p, Vector3(p.x, 6.2, p.z), 0.10, Kit.DARK, true, 7)
	k.tube("metal", Vector3(p.x, 6.0, p.z), over, 0.06, Kit.DARK, false, 6)
	var yaw := (PI / 2 if way > 0 else -PI / 2) if r[1] == "x" else (0.0 if way > 0 else PI)
	for at: Vector3 in [over, Vector3(p.x, 3.2, p.z)]:
		k.box("paint", at, Vector3(0.36, 1.05, 0.26), Color(0.05, 0.05, 0.055), false, Vector3(0, yaw, 0))
		for i in 3:
			var on := i == (0 if r[1] == "x" else 2)
			var col: Color = [Color(1.0, 0.10, 0.06), Color(1.0, 0.62, 0.08), Color(0.12, 1.0, 0.45)][i]
			k.lit(at + Basis(Vector3.UP, yaw) * Vector3(0, 0.32 - i * 0.32, 0.14), Vector3(0.22, 0.22, 0.03), col, 1.5 if on else 0.05, Vector3(0, yaw, 0))

static func _hydrant(k: Kit, p: Vector3) -> void:
	k.drum("paint", p, 0.14, 0.12, 0.6, Color(0.55, 0.06, 0.04), true, 8)
	k.drum("paint", p + Vector3.UP * 0.6, 0.15, 0.04, 0.14, Color(0.55, 0.06, 0.04), false, 8)
	k.box("paint", p + Vector3.UP * 0.42, Vector3(0.44, 0.12, 0.12), Color(0.60, 0.50, 0.12), false)

static func _bus_stop(k: Kit, p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	k.box("glass", p + b * Vector3(0, 1.3, -0.8), Vector3(4.0, 2.1, 0.06), Color(0.5, 0.65, 0.7), true, t)
	k.box("metal", p + b * Vector3(0, 2.5, -0.2), Vector3(4.4, 0.12, 1.7), Kit.DARK, false, t)
	for d in [-2.0, 2.0]: k.box("metal", p + b * Vector3(d, 1.25, -0.8), Vector3(0.1, 2.5, 0.1), Kit.DARK, false, t)
	k.lit(p + b * Vector3(1.99, 1.4, -0.15), Vector3(0.12, 1.7, 1.1), Color(0.6, 0.85, 1.0), 0.8, t)
	k.box("paint", p + b * Vector3(-0.4, 0.46, -0.5), Vector3(2.4, 0.07, 0.4), Kit.WOOD, false, t)
	k.person("idle", p + b * Vector3(-0.8, 0, 0.2), yaw + PI)

# Where two streets cross, the square corner between their pavements.
static func _corners(k: Kit) -> void:
	for r: Array in ROADS:
		if r[1] != "x": continue
		for m: Array in _spans(r):
			var o: Array = m[2]
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var x0: float = o[2] + sx * o[5]
					var x1: float = x0 + sx * o[6]
					var z0: float = r[2] + sz * r[5]
					var z1: float = z0 + sz * r[6]
					if _blocked(r, (x0 + x1) * 0.5, (z0 + z1) * 0.5 - r[2]): continue
					k.floor_(minf(x0, x1), maxf(x0, x1), minf(z0, z1), maxf(z0, z1), Kit.PAVING, WALK * 0.92, 0.030)

# The Cut: from the basin by North Avenue down to the sea, between Halfmoon and Kickflip.
static func _canal(k: Kit) -> void:
	var x0: float = CANAL[0]
	var x1: float = CANAL[1]
	var mid := (x0 + x1) * 0.5
	var mouth := Vector2(16.0, 34.0)
	k.rng.seed = 90210
	k.box("concrete", Vector3(mid, -4.2, (CANAL_Z[0] + CANAL_Z[1]) * 0.5), Vector3(x1 - x0, 0.4, CANAL_Z[1] - CANAL_Z[0]), Color(0.20, 0.24, 0.22))
	var z: float = CANAL_Z[0]
	k.box("concrete", Vector3(mid, -1.8, z - 0.3), Vector3(x1 - x0, 4.4, 0.6), STONE)
	while z < CANAL_Z[1]:
		var to := minf(z + 34.0, CANAL_Z[1])
		for side in [-1.0, 1.0]:
			var x: float = x0 if side < 0 else x1
			for part: Array in ([[z, minf(to, mouth.x)], [maxf(z, mouth.y), to]] if side < 0 and z < mouth.y and to > mouth.x else [[z, to]]):      # Halfmoon's channel comes in here
				if part[1] - part[0] < 0.1: continue
				k.box("concrete", Vector3(x + side * 0.3, -1.9, (part[0] + part[1]) * 0.5), Vector3(0.6, 4.2, part[1] - part[0]), Color(0.44, 0.40, 0.36))
				k.box("concrete", Vector3(x + side * 0.35, 0.22, (part[0] + part[1]) * 0.5), Vector3(0.7, 0.44, part[1] - part[0]), Color(0.60, 0.57, 0.53))
			for i in 3:
				var at := Vector3(x + side * 2.3, 0.02, z + 5.5 + i * 11.3)
				if ROADS.any(func(r): return r[1] == "x" and r[3] < x and r[4] > x and absf(r[2] - at.z) < r[5] + 3.0) or absf(at.z - 300.0) < 5.0 or side < 0 and at.z > mouth.x - 2.0 and at.z < mouth.y + 2.0: continue
				if i == 1: k.lamp(at, 0.6, side * PI / 2, true, 4.0)
				else: k.tree(at, k.rng.randf_range(0.9, 1.3), Color(0.22, 0.42, 0.18) if i else Color(0.52, 0.30, 0.36))
		k.box("water", Vector3(mid, -1.55, (z + to) * 0.5), Vector3(x1 - x0, 0.06, to - z), Color(0.05, 0.20, 0.22), false)
		z = to
	# Boats tied up along it, and footbridges where no street crosses.
	for i in 13:
		var at := Vector3(x0 + 2.3 if i % 2 else x1 - 2.3, -1.5, -180.0 + i * 58.0)
		if ROADS.any(func(r): return r[1] == "x" and r[3] < mid and r[4] > mid and absf(r[2] - at.z) < 20.0): continue
		Places.narrowboat(k, at, i)
	for bz: float in [-150.0, -84.0, -30.0, 44.0, 78.0, 132.0, 180.0, 272.0, 405.0, 508.0]: Places.footbridge(k, mid, bz, x1 - x0 + 2.4, int(bz))
	for r: Array in ROADS:
		if r[1] != "x" or r[3] > x0 or r[4] < x1: continue
		k.box("concrete", Vector3(mid, -0.45, r[2]), Vector3(x1 - x0 + 1.4, 0.9, (r[5] + r[6]) * 2.0), STONE)
		k.floor_(x0 - 0.7, x1 + 0.7, r[2] - r[5] - r[6], r[2] + r[5] + r[6], Kit.PAVING, WALK, 0.014)
		k.floor_(x0 - 0.7, x1 + 0.7, r[2] - r[5], r[2] + r[5], Kit.ASPHALT, TAR, 0.024)
		for side in [-1.0, 1.0]:
			k.box("concrete", Vector3(mid, 0.5, r[2] + side * (r[5] + r[6] - 0.2)), Vector3(x1 - x0 + 2.0, 1.0, 0.4), Color(0.58, 0.54, 0.50))
			for d in [-1.0, 1.0]:
				k.drum("concrete", Vector3(mid + d * 9.4, 0, r[2] + side * (r[5] + r[6] - 0.2)), 0.5, 0.45, 1.5, Color(0.62, 0.58, 0.54), true, 8)
				k.lit(Vector3(mid + d * 9.4, 1.75, r[2] + side * (r[5] + r[6] - 0.2)), Vector3(0.4, 0.4, 0.4), Color(1.0, 0.84, 0.6), 1.0)

# Between the hills and the town: Division Avenue, with a terrace either side of it the whole way.
static func _division(k: Kit) -> void:
	for side in [-1.0, 1.0]:
		var x0 := -79.5 if side < 0 else -24.0
		var x1 := -56.0 if side < 0 else 0.0
		var cuts: Array = [[-790.0, -676.0]] if side < 0 else []
		for r: Array in ROADS:
			if r[1] == "x" and r[2] < -300.0 and r[3] < x1 - 2.0 and r[4] > x0 + 2.0: cuts.append([r[2] - r[5] - r[6] - 0.4, r[2] + r[5] + r[6] + 0.4])
		_row_cut(k, Rect2(x0, -1156.0, x1 - x0, 1156.0 - (272.0 if side < 0 else 266.0)), PI / 2 if side < 0 else -PI / 2, "division", 7844, cuts)
	k.at(-68.0, 0.03, -770.0, PI / 2)
	Red.park(k, 34.0, 20.0, 3)

# A row with ways through it: `cuts` are [from, to] along it, in the world's metres.
static func _row_cut(k: Kit, r: Rect2, yaw: float, quarter: String, salt: int, cuts: Array) -> void:
	var across := absf(sin(yaw)) < 0.5
	var u: float = r.position.x if across else r.position.y
	var end: float = r.end.x if across else r.end.y
	cuts.sort_custom(func(a, b): return a[0] < b[0])
	for c: Array in cuts + [[end, end]]:
		var to: float = minf(c[0], end)
		if to > u: row(k, Rect2(u, r.position.y, to - u, r.size.y) if across else Rect2(r.position.x, u, r.size.x, to - u), yaw, quarter, salt + int(u))
		u = maxf(u, c[1])

# Hobb County's edges: the quays round the lake, the bay between it and the port, and the bed under it.
static func _shores(k: Kit) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 5150
	k.box("concrete", Vector3(1570, -1.6, 99.4), Vector3(280, 3.3, 0.8), STONE)
	for x: float in [1429.8, 1710.2]: k.box("concrete", Vector3(x, -1.6, -438.5), Vector3(0.6, 3.3, 245), STONE, false)
	for z: float in [-315.8, -561.2]: k.box("concrete", Vector3(1570, -1.6, z), Vector3(280, 3.3, 0.6), STONE, false)
	k.box("concrete", Vector3(1130.3, -2.0, (BAY + 640.0) * 0.5), Vector3(0.7, 4.4, 640.0 - BAY), STONE)
	# The water itself is the horizon's sea, let into the bay ("bays" in horizon/profiles.gd).
	k._solid_box(Vector3(1630, -5.0, 470), Vector3(1000, 1.6, 500))
	for i in 9: Places.narrowboat(k, Vector3(1133.5, -1.45, 280.0 + i * 31.0), i + 3)
	# Off the levee road and on to the foot of its station's stair.
	k.box("paint", Vector3(1581.0, -1.7, -364.7), Vector3(7.0, 4.4, 4.0), Kit.WOOD)
	k.ramp("paint", Vector3(1573.4, 0.0, -364.7), Vector3(1577.5, 0.5, -364.7), 4.0, Kit.WOOD)

# The thin strips along the backs of the districts, so nowhere shows you its stage door.
static func _edges(k: Kit) -> void:
	_row_cut(k, Rect2(0, -264.4, 507, 14.6), 0.0, "avenue", 101, [[91.8, 108.2], [195.0, 209.0]])
	_row_cut(k, Rect2(538, -264.4, 496, 14.6), 0.0, "avenue", 140, [[671.0, 685.0], [968.8, 985.2]])
	row(k, Rect2(-1079.4, -270.2, 1000, 20.0), 0.0, "avenue", 180)
	_row_cut(k, Rect2(-1018, -222.6, 486, 16.8), PI, "avenue", 220, [[-784.2, -765.8]])
	var lanes := [[-104.0, -86.0], [-9.0, 9.0], [91.0, 109.0]]
	_row_cut(k, Rect2(-1053.6, -204, 16.2, 408), -PI / 2, "west", 260, lanes)
	_row_cut(k, Rect2(-1036.8, -204, 16.2, 408), PI / 2, "west", 290, lanes)
	k.at(0, 0, 0)
	for z in range(-1010, -632, 26):
		if absf(z + 340) > 20: k.tree(Vector3(1050 + k.rng.randf_range(-6, 6), 0, z), k.rng.randf_range(1.2, 1.9))
	# The hills come down to the road on the far side.
	for i in 260:
		var out := i % 3
		var p := Vector3(k.rng.randf_range(-1186, -1140), 0, k.rng.randf_range(-1220, 560)) if out == 0 else Vector3(k.rng.randf_range(1066, 1126), 0, k.rng.randf_range(222, 690)) if out == 1 and i % 2 else Vector3(k.rng.randf_range(1050, 2120), 0, k.rng.randf_range(-1220, -730)) if out == 1 else Vector3(k.rng.randf_range(4, 1040), 0, k.rng.randf_range(-1230, -1028))
		if k.rng.randf() < 0.5: Night.pine(k, p, k.rng.randf_range(1.0, 1.9))
		else: k.tree(p, k.rng.randf_range(1.2, 2.0), Color(0.16, 0.30, 0.13))

# ------------------------------------------------------------------ rows and blocks

const KINDS := {
	"division": ["red_brick", "zakkyo", "red_shops", "mansion", "red_brick", "night_shops", "red_capsule", "red_office", "venue"],
	"avenue": ["thin", "thin", "thin", "thin"],
	"west": ["red_brick", "red_shops", "mansion", "konbini", "venue", "red_unit", "venue"],
	"downtown": ["red_tower", "red_office", "zakkyo", "red_tower", "red_shops", "red_brick", "night_office", "venue", "venue"],
	"finance": ["red_tower", "red_tower", "red_office", "night_office", "red_tower"],
	"oldtown": ["old", "venue", "red_brick", "old", "red_shops", "old", "venue"],
	"eastside": ["mansion", "danchi", "red_shops", "konbini", "venue", "house", "mansion", "venue"],
	"houses": ["house", "house", "red_shops", "house", "konbini", "house"],
	"front": ["seaside", "seaside", "red_shops", "seaside", "arcade", "red_motel", "venue"],
	"port": ["red_shed", "red_unit", "red_shed", "red_brick", "red_shed", "red_unit"],
	"villas": ["villa"],
	"hobb": ["old", "thin", "old", "red_shops", "thin", "old"],
	"hobb_homes": ["house", "old", "house", "villa", "house", "konbini"],
	"works": ["red_shed", "red_unit", "red_brick", "red_shed", "red_unit"],
}
const WIDE := {"danchi": 34.0, "red_tower": 26.0, "red_motel": 30.0, "arcade": 26.0, "red_shed": 26.0, "villa": 24.0, "konbini": 22.0, "old": 11.0, "house": 14.0, "seaside": 12.0, "thin": 15.0, "venue": 15.0}

static func put(k: Kit, kind: String, w: float, d: float, n: int) -> void:
	match kind:
		"red_shops": Red.shops(k, w, d, n)
		"red_brick": Red.brick(k, w, d, n)
		"red_tower": Red.tower(k, w, d, n)
		"red_office": Red.office(k, w, d, n)
		"red_capsule": Red.capsule(k, w, d, n)
		"red_shed": Red.shed(k, w, d, n)
		"red_unit": Red.unit(k, w, d, n)
		"red_motel": Red.motel(k, w, d)
		"zakkyo": Night.zakkyo(k, w, d, n)
		"night_shops": Night.shops(k, w, d, n)
		"night_office": Night.office(k, w, d, n)
		"arcade": Night.pachinko(k, w, d, n)
		"eatery": Night.eatery(k, w, d, n)
		"konbini": Night.konbini(k, w, d, n)
		"mansion": Night.mansion(k, w, d, n)
		"house": Night.house(k, w, d, n)
		"danchi": Night.danchi(k, w, d, n)
		"play": Night.playground(k, w, d, n)
		"garden": Night.allotment(k, w, d, n)
		"yokocho": Night.yokocho(k, w, d, n)
		"market": Red.market(k, w, d, n)
		"plaza": Red.plaza(k, w, d, n)
		"park": Red.park(k, w, d, n)
		"backyard": Red.backyard(k, w, d, n)
		"court": Red.court(k, w, d, n)
		"cars": Red.cars(k, w, d, n)
		"containers": Red.yard(k, w, d, n)
		"tanks": Red.tanks(k, w, d, n)
		"fuel": Red.fuel(k, w, d)
		"old": Places.old_house(k, w, d, n)
		"seaside": Places.seaside(k, w, d, n)
		"villa": Places.villa(k, w, d, n)
		"thin": Places.terrace(k, w, d, n)
		"venue": Rooms.venue(k, w, d, n)

# Buildings shoulder to shoulder along the front of `r`, which faces `yaw`; now and then a lane through.
static func row(k: Kit, r: Rect2, yaw: float, quarter: String, salt: int) -> void:
	var across := absf(sin(yaw)) < 0.5
	var long := r.size.x if across else r.size.y
	var deep := r.size.y if across else r.size.x
	if long < 9.0 or deep < 8.0: return
	var kinds: Array = KINDS[quarter]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150 + salt * 7919
	var u := 0.0
	var n := absi(salt)
	var last := ""
	while u < long - 8.0:
		n += 1
		var kind: String = kinds[rng.randi() % kinds.size()]
		if kind == last and kinds.size() > 1: kind = kinds[(kinds.find(kind) + 1) % kinds.size()]
		last = kind
		var wide: float = WIDE.get(kind, 20.0) * rng.randf_range(0.92, 1.16)
		if long - u - wide < 9.0: wide = long - u
		if wide > 38.0: wide *= 0.5
		var gap := 0.4
		if n % 4 == 0 and quarter not in ["villas", "avenue"]: gap = 3.4
		var mid := u + wide * 0.5
		k.rng.seed = 7000 + n * 331 + salt
		if across: k.at(r.position.x + mid, 0.03, r.position.y + deep * 0.5, yaw)
		else: k.at(r.position.x + deep * 0.5, 0.03, r.position.y + mid, yaw)
		put(k, kind, wide - gap, deep, n)
		u += wide

# A whole block: fronts to all four streets and something in the middle.
static func fill(k: Kit, r: Rect2, quarter: String, heart: String, salt: int, deep := 21.0) -> void:
	var d := minf(deep, r.size.y * 0.42)
	if r.size.y < 34.0 or r.size.x < 34.0:
		if r.size.x >= r.size.y: row(k, r, 0.0 if salt % 2 else PI, quarter, salt)
		else: row(k, r, PI / 2 if salt % 2 else -PI / 2, quarter, salt)
		return
	row(k, Rect2(r.position.x, r.end.y - d, r.size.x, d), 0.0, quarter, salt)
	row(k, Rect2(r.position.x, r.position.y, r.size.x, d), PI, quarter, salt + 1)
	var inner := Rect2(r.position.x, r.position.y + d + 2.5, r.size.x, r.size.y - d * 2.0 - 5.0)
	if inner.size.y > 26.0 and r.size.x > 78.0:
		row(k, Rect2(r.position.x, inner.position.y, d, inner.size.y), -PI / 2, quarter, salt + 2)
		row(k, Rect2(r.end.x - d, inner.position.y, d, inner.size.y), PI / 2, quarter, salt + 3)
		inner = Rect2(r.position.x + d + 2.5, inner.position.y, r.size.x - d * 2.0 - 5.0, inner.size.y)
	if inner.size.y < 9.0 or inner.size.x < 12.0: return
	var c := inner.get_center()
	k.rng.seed = 6100 + salt
	k.at(c.x, 0.03, c.y, 0.0 if salt % 2 else PI)
	put(k, heart, inner.size.x, inner.size.y, salt)

# ------------------------------------------------------------------ the quarters

static func _downtown(k: Kit) -> void:
	var xs := [-180.0, -40.0, 110.0, 240.0, 380.0, 522.0]
	var hearts := ["market", "cars", "yokocho", "plaza", "court", "backyard", "park", "yokocho"]
	for i in 5:      # north of Market Street: offices and hotels
		fill(k, block(xs[i], xs[i + 1], -236.0, -116.0), "finance" if i in [2, 3] else "downtown", hearts[i], 300 + i * 10, 23.0)
	fill(k, block(-180.0, -40.0, -116.0, 50.0), "downtown", "yokocho", 361, 23.0)
	Places.union_square(k, block(-40.0, 110.0, -116.0, 50.0))
	var on := block(-40.0, 110.0, -116.0, 50.0)
	Life.plaza(k, Rect2(on.position.x + 3.0, on.get_center().y - 2.0, on.size.x - 6.0, on.size.y * 0.5 - 1.0), ["kiosk", "pigeons", "show", "ring", "chess", "cart", "guide", "easel", "balloons", "tables"], 13.0, 1, 3)
	Places.meridian(k, block(110.0, 240.0, -116.0, 50.0))
	on = block(110.0, 240.0, -116.0, 50.0)
	Life.plaza(k, Rect2(on.position.x + 2.0, on.position.y + 4.0, on.size.x * 0.5 - 39.0, on.size.y - 8.0), ["ring", "truck", "tables", "sculpture", "chess"], 13.0, 2)
	Life.plaza(k, Rect2(on.get_center().x + 37.0, on.position.y + 4.0, on.size.x * 0.5 - 39.0, on.size.y - 8.0), ["truck", "ring", "easel", "tables", "jets"], 13.0, 3)
	Life.plaza(k, Rect2(on.position.x + 3.0, on.get_center().y + 24.0, on.size.x - 6.0, on.size.y * 0.5 - 26.0), ["sculpture", "cart", "ring", "pigeons", "kiosk"], 13.0, 4)
	Places.city_hall(k, block(240.0, 380.0, -116.0, 50.0))
	on = block(240.0, 380.0, -116.0, 50.0)
	Life.plaza(k, Rect2(on.position.x + 3.0, on.end.y - 44.0, on.size.x - 6.0, 41.0), ["ring", "pigeons", "cart", "sculpture", "chess", "guide", "show"], 14.0, 5, 2)
	fill(k, block(380.0, 522.0, -116.0, 50.0), "finance", "plaza", 371, 24.0)
	fill(k, block(-164.0, -40.0, 50.0, 150.0), "downtown", "court", 381)
	Places.great_park(k, block(-40.0, 110.0, 50.0, 150.0))
	on = block(-40.0, 110.0, 50.0, 150.0)
	Life.plaza(k, on.grow(-6.0), ["picnic", "picnic", "easel", "ring", "picnic", "balloons", "chess"], 17.0, 9)
	Places.museum(k, block(110.0, 240.0, 50.0, 150.0))
	on = block(110.0, 240.0, 50.0, 150.0)
	Life.plaza(k, Rect2(on.position.x + 2.0, on.get_center().y + 6.0, on.size.x - 4.0, on.size.y * 0.5 - 9.0), ["sculpture", "easel", "ring", "truck", "sculpture", "jets", "tables"], 13.0, 6)
	Life.plaza(k, Rect2(on.position.x + 2.0, on.position.y + 3.0, 22.0, on.size.y * 0.5), ["sculpture", "ring", "easel"], 13.0, 7)
	Life.plaza(k, Rect2(on.end.x - 24.0, on.position.y + 3.0, 22.0, on.size.y * 0.5), ["ring", "sculpture", "chess"], 13.0, 8)
	fill(k, block(240.0, 380.0, 50.0, 150.0), "downtown", "market", 391)
	fill(k, block(380.0, 522.0, 50.0, 150.0), "downtown", "cars", 401)
	for i in 5: fill(k, block(-164.0 if i == 0 else xs[i], xs[i + 1], 150.0, 240.0), "west" if i % 2 else "downtown", hearts[(i + 3) % 8], 410 + i * 10, 20.0)
	row(k, Rect2(-162.0, 252.0, 33.0, 38.0), -PI / 2, "front", 470)

static func _old_town(k: Kit) -> void:
	Places.clock_square(k, block(-330.0, -180.0, -236.0, -116.0))
	fill(k, block(-480.0, -330.0, -236.0, -116.0), "oldtown", "market", 501, 15.0)
	fill(k, block(-480.0, -330.0, -116.0, 36.0), "oldtown", "yokocho", 511, 15.0)
	var r := block(-330.0, -180.0, -116.0, 36.0)
	fill(k, Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5 - 2.5)), "oldtown", "garden", 521, 14.0)
	fill(k, Rect2(r.position + Vector2(0, r.size.y * 0.5 + 2.5), Vector2(r.size.x, r.size.y * 0.5 - 2.5)), "oldtown", "park", 531, 14.0)
	row(k, Rect2(-501.0, -203.0, 10.0, 236.0), PI / 2, "oldtown", 541)

static func _eastside(k: Kit) -> void:
	fill(k, block(522.0, 660.0, -236.0, -116.0), "eastside", "park", 601)
	Places.campus(k, block(660.0, 800.0, -236.0, -116.0))
	fill(k, block(800.0, 930.0, -236.0, -116.0), "eastside", "play", 621)
	fill(k, block(930.0, 1050.0, -236.0, -116.0), "houses", "garden", 631, 18.0)
	for part: Array in [[540.0, 648.6], [671.4, 788.6], [811.4, 918.0]]:
		row(k, Rect2(part[0], -105.0, part[1] - part[0], 24.0), PI, "eastside", 641 + int(part[0]) / 60)
		k.at((part[0] + part[1]) * 0.5, 0.03, -64.5)
		Red.park(k, part[1] - part[0] - 1.0, 31.0, 2 + int(part[0]) % 5)
	for back in 2:
		_row_cut(k, Rect2(885.0 + back * 17.2, -48.0, 16.8, 274.0), PI / 2 if back else -PI / 2, "eastside", 661 + back * 30, [[38.6, 61.4]])
	fill(k, block(930.0, 1050.0, -116.0, 50.0), "houses", "court", 671, 19.0)
	fill(k, block(930.0, 1050.0, 50.0, 240.0), "houses", "play", 681, 19.0)

static func _palmgrove(k: Kit) -> void:
	var xs := [-1066.0, -930.0, -780.0, -640.0, -526.0]
	for i in 4:
		var a := block(xs[i], xs[i + 1], 222.0, 353.0)
		var tail := 0.0 if i < 3 else 3.0
		row(k, Rect2(a.position.x, a.position.y, a.size.x - tail, 50.0), PI, "villas", 700 + i)
		row(k, Rect2(a.position.x, 314.0, a.size.x - tail, a.end.y - 314.0), 0.0, "front" if i % 2 else "villas", 710 + i)
		for j in 2:
			var r := block(xs[i], xs[i + 1], 353.0 + j * 104.0, 457.0 + j * 104.0)
			r.size.x -= tail
			if i == 1 and j == 0:
				Places.lagoon(k, r)
				Life.plaza(k, Rect2(r.position.x + 3.0, r.position.y + 22.0, r.size.x - 6.0, r.size.y - 25.0), ["tables", "cart", "sculpture", "ring", "jets", "balloons", "truck"], 14.0, 10)
			else:
				row(k, Rect2(r.position.x, r.position.y, r.size.x, r.size.y * 0.5 - 1.0), PI, "villas", 720 + i * 4 + j)
				row(k, Rect2(r.position.x, r.position.y + r.size.y * 0.5 + 1.0, r.size.x, r.size.y * 0.5 - 1.0), 0.0, "villas", 740 + i * 4 + j)
	Places.beach(k, -1130.0, -524.8, 575.0, 0)

static func _front_quarter(k: Kit) -> void:
	var xs := [-505.0, -480.0, -330.0, -180.0, -129.0]
	for i in range(1, 4):
		var a := block(xs[i], xs[i + 1], 312.0, 353.0)
		if i == 3: a = Rect2(a.position.x, 311.0, a.size.x, a.end.y - 311.0)
		row(k, a, 0.0, "front", 800 + i)
		for j in 2:
			var r := block(xs[i], xs[i + 1], 353.0 + j * 104.0, 457.0 + j * 104.0)
			if i == 2 and j == 1:
				Places.funfair(k, r)
				Life.plaza(k, r.grow(-4.0), ["balloons", "cart", "show", "stall", "tables", "truck", "ring", "stall"], 13.0, 11, 2)
			else: fill(k, r, "front", ["market", "yokocho", "plaza", "court"][(i + j * 2) % 4], 810 + i * 10 + j * 5, 18.0)
	for part: Array in [[368.0, 74.0], [472.0, 74.0]]: row(k, Rect2(-503.0, part[0], 11.0, part[1]), PI / 2, "front", 860 + int(part[0]))
	Places.beach(k, -505.2, -127.0, 575.0, 1)
	Places.pier(k, -255.0, 575.0)

static func _port(k: Kit) -> void:
	row(k, Rect2(429.0, 253.0, 76.0, 34.0), PI, "front", 900)
	for pair: Array in [[522.0, 700.0], [700.0, 870.0], [870.0, 1050.0]]:
		var a := block(pair[0], pair[1], 240.0, 353.0)
		row(k, Rect2(a.position.x, a.position.y, a.size.x, 29.0), PI, "west", 910 + int(pair[0]))
		row(k, Rect2(a.position.x, 312.0, a.size.x, a.end.y - 312.0), 0.0, "port", 911 + int(pair[0]))
	fill(k, block(427.0, 522.0, 353.0, 457.0), "port", "market", 921)
	fill(k, block(427.0, 522.0, 457.0, 561.0), "port", "tanks", 931)
	Places.stadium(k, block(522.0, 700.0, 353.0, 457.0))
	fill(k, block(700.0, 870.0, 353.0, 457.0), "port", "cars", 941)
	fill(k, block(870.0, 1050.0, 353.0, 457.0), "port", "tanks", 951)
	for pair: Array in [[522.0, 700.0], [700.0, 870.0], [870.0, 1050.0]]: Places.container_yard(k, block(pair[0], pair[1], 457.0, 561.0), int(pair[0]))
	Places.quay(k)

# ------------------------------------------------------------------ what the game needs to know

static func _info(id: String) -> Dictionary:
	if id == "halfmoon": return load("res://metro/halfmoon.gd").info()
	if id != "streets": return {}
	# Loops of traffic, two lanes a side, keeping right, round groups of blocks.
	var routes: Array = []
	for loop: Array in [[-1066, -480, -236, 222], [-480, -180, -236, -116], [-330, 110, -236, -116], [-40, 240, -116, 150], [110, 380, -116, 50], [240, 522, 50, 240], [-40, 522, -236, 240],
			[522, 930, -236, -116], [660, 1050, -236, -116], [930, 1050, -116, 240], [522, 1050, 240, 457], [700, 1050, 353, 561], [522, 870, 240, 561],
			[-1066, -780, 222, 457], [-930, -640, 353, 561], [-780, -480, 353, 561], [-480, -180, 353, 561], [-1066, -180, 457, 561], [-1066, 1050, -236, 240],
			[1050, 1410, -286, -116], [1110, 1310, -616, -376], [1210, 1410, -496, -186], [1110, 1410, -6, 180], [1730, 2030, -286, -116], [1730, 1930, -616, -376], [1830, 2030, -496, 88], [1730, 1930, -6, 180], [1410, 1730, -286, -186], [930, 1110, -236, -116]]:
		if loop == [-1066, 1050, -236, 240]: loop = [-40, 1050, -236, 240]
		var out := 2.6
		var x0: float = loop[0]
		var x1: float = loop[1]
		var z0: float = loop[2]
		var z1: float = loop[3]
		routes.append(Traffic.lane([Vector3(x0 - out, 0.03, z0 - out), Vector3(x0 - out, 0.03, z1 + out), Vector3(x1 + out, 0.03, z1 + out), Vector3(x1 + out, 0.03, z0 - out)], 9.0))
		routes.append(Traffic.lane([Vector3(x0 + out, 0.03, z0 + out), Vector3(x1 - out, 0.03, z0 + out), Vector3(x1 - out, 0.03, z1 - out), Vector3(x0 + out, 0.03, z1 - out)], 6.0))
	var crossings: Array = []
	var nav := {}
	var edges: Array = []
	for r: Array in ROADS:
		var last := ""
		for m: Array in _spans(r):
			var o: Array = m[2]
			var p := Vector3(o[2], 0.03, r[2]) if r[1] == "x" else Vector3(r[2], 0.03, o[2])
			var name := "%d_%d" % [int(p.x), int(p.z)]
			if r[1] == "x" and not nav.has(name): crossings.append([p, 13.0])
			nav[name] = p
			if last != "": edges.append([last, name])
			last = name
	var rides: Array = []
	var kinds := ["car", "bike", "car", "bike"]
	var i := 0
	for at: Array in [[60, -104.8, 0], [128, -80, 1], [-20, 62, 1], [300, 59, 0], [-300, -104.6, 0], [-470, -60, 1], [560, -104, 0], [900, -127, 0], [1040, 90, 1], [640, 363, 0], [760, 551, 0], [-700, 363, 0], [-980, 551, 0], [-300, 551, 0], [-1056, -100, 1], [-60, -560, 1], [-20, -900, 1]]:
		rides.append({"kind": kinds[i % 4], "pos": Vector3(at[0], 0.6, at[1]), "yaw": PI / 2 if at[2] == 0 else 0.0})
		i += 1
	return {"civil_traffic": {"routes": routes, "crossings": crossings}, "nav_nodes": nav, "nav_edges": edges, "vehicle_spawns": rides,
		"weapon_spots": [], "pickups": [], "spawn_points": []}
