extends RefCounted
# The city's railways. Every train here is a real one (rail/train.gd): it stands at each platform with
# its doors open, runs to the end of the line and comes back, and you can ride it all the way.
#
#   BAYSIDE     along the shore from Palmgrove to the Port, on the viaducts Kickflip District and Neon
#               Shores already had: the two were always the same straight line
#   CROSSTOWN   over North Avenue, west side to east side
#   DIVISION    high over Division Avenue, from the hills to the sea
#   HARBOUR     high over Harbour Road, from Redline to the docks
#   CHAPEL, MERCY, LEVEE, LAKE   Hobb County's, all four crossing Crosstown or a line that does
#   MOUNTAIN    Midnight Interchange's viaduct, run on to Division Avenue
#
# Where a high line passes a low one there is a stair from platform to platform. A line is written in
# its own terms: `u` along the track, `v` across it from the rails towards the platform.
const Rail := preload("res://rail/lines.gd")
const Plan := preload("res://metro/plan.gd")
const Station := preload("res://rail/station.gd")
const NEAR := 2.02
const BACK := 7.0
const POST := 9.6

const LINES := [
	{"id": "crosstown", "name": "CROSSTOWN LINE", "along": "x", "at": -236.0, "side": 1, "y": 10.0, "lo": -1100.0, "hi": 2060.0, "colour": Color("d8483a"), "shell": Color("e9e4da"), "number": "C-07",
		"ends": ["WEST DRIVE", "EASTGATE"], "stops": [[-960.0, "MOON GATE"], [-640.0, "CANAL BASIN"], [-265.0, "OLD TOWN"], [-89.0, "DIVISION"], [175.0, "EXCHANGE"], [473.0, "HARBOUR ROAD"], [740.0, "PARKSIDE"], [985.0, "EAST GATE"], [1160.0, "COUNTY LINE"], [1361.0, "CHAPEL CROSS"], [1610.0, "HOBB"], [1781.0, "MERCY CROSS"], [1980.0, "EASTGATE"]]},
	{"id": "division", "name": "DIVISION LINE", "along": "z", "at": -40.0, "side": -1, "y": 17.0, "lo": -1110.0, "hi": 236.0, "colour": Color("2f8f6a"), "shell": Color("d9dedb"), "number": "D-21",
		"ends": ["HILLTOP", "FLAMINGO"], "stops": [[-1020.0, "HILLTOP"], [-703.0, "MOUNTAIN JUNCTION"], [-450.0, "THE DIVIDE"], [-209.0, "NORTH AVENUE"], [-30.0, "CENTRAL"], [186.0, "FLAMINGO"]]},
	{"id": "harbour", "name": "HARBOUR LINE", "along": "z", "at": 522.0, "side": -1, "y": 17.0, "lo": -262.0, "hi": 600.0, "colour": Color("2f6fb8"), "shell": Color("dfe3e8"), "number": "H-13",
		"ends": ["REDLINE", "DOCKS"], "stops": [[-209.0, "REDLINE GATE"], [90.0, "LOWLINE"], [330.0, "STADIUM"], [520.0, "DOCKS"]]},
	{"id": "chapel", "name": "CHAPEL LINE", "along": "z", "at": 1310.0, "side": 1, "y": 17.0, "lo": -650.0, "hi": 262.0, "colour": Color("b08a3a"), "shell": Color("e4ddcb"), "number": "K-66",
		"ends": ["SIDINGS", "STARVUE"], "stops": [[-560.0, "SIDINGS"], [-349.0, "LEATHER WORKS"], [-209.0, "CHAPEL CROSS"], [40.0, "ST JUDE"], [207.0, "STARVUE"]]},
	{"id": "mercy", "name": "MERCY LINE", "along": "z", "at": 1830.0, "side": -1, "y": 17.0, "lo": -650.0, "hi": 262.0, "colour": Color("b03a4a"), "shell": Color("e6dfda"), "number": "R-41",
		"ends": ["FAIRGROUND", "MARINA"], "stops": [[-560.0, "FAIRGROUND"], [-349.0, "TANNERY MARKET"], [-209.0, "MERCY CROSS"], [40.0, "GLASS STREET"], [207.0, "MARINA"]]},
	{"id": "levee", "name": "LEVEE LINE", "along": "x", "at": -376.0, "side": 1, "y": 10.0, "lo": 1068.0, "hi": 2060.0, "colour": Color("4c8a52"), "shell": Color("dfe4d6"), "number": "L-13",
		"ends": ["ASH MILL", "SCRAPYARD"], "stops": [[1160.0, "ASH MILL"], [1361.0, "LEATHER WORKS"], [1570.0, "THE LEVEE"], [1781.0, "TANNERY MARKET"], [1980.0, "SCRAPYARD"]]},
	{"id": "lake", "name": "LAKE LINE", "along": "x", "at": 180.0, "side": 1, "y": 10.0, "lo": 1068.0, "hi": 2060.0, "colour": Color("3f7c9e"), "shell": Color("dbe4e8"), "number": "B-02",
		"ends": ["BAYSHORE", "EAST MARINA"], "stops": [[1160.0, "BAYSHORE"], [1361.0, "STARVUE"], [1560.0, "FERRY"], [1781.0, "MARINA"], [1980.0, "EAST MARINA"]]},
]
const CROSS := [["crosstown", "division"], ["crosstown", "harbour"], ["mountain", "division"],
	["crosstown", "chapel"], ["crosstown", "mercy"], ["levee", "chapel"], ["levee", "mercy"], ["lake", "chapel"], ["lake", "mercy"]]
const MOUNTAIN_Z := -730.0
const MOUNTAIN_Y := 9.4
# The shore line keeps the platforms its two districts built and adds these: [x, name, floor, side].
const BAY_Z := 300.0
const BAY := [[-960.0, "PALMGROVE", 23.0, -1], [-700.0, "PALM BEACH", 23.0, -1], [620.0, "STADIUM EAST", 25.0, -1], [900.0, "EAST DOCKS", 25.0, -1]]
const BAY_ENDS := [-1080.0, 1040.0]
const BAY_RISE := [[-164.0, 23.0], [-127.0, 25.0]]

static func line_of(id: String) -> Dictionary:
	if id == "mountain": return {"id": id, "along": "x", "at": MOUNTAIN_Z, "side": 1, "y": MOUNTAIN_Y}
	for line: Dictionary in LINES:
		if line.id == id: return line
	return {}

static func world(line: Dictionary, u: float, y: float, v: float) -> Vector3:
	return Vector3(u, y, line.at + line.side * v) if line.along == "x" else Vector3(line.at + line.side * v, y, u)

# The underground: from Halfmoon, under Union Square, to Lowline's own old subway.
const DEEP_Z := -13.6
const DEEP_RISE := [[500.0, -16.0], [728.0, -6.0]]
const DEEP_HOLES := [Rect2(5.5, -8.4, 9.6, 3.8), Rect2(58.9, -8.4, 9.6, 3.8), Rect2(-853.1, -8.4, 9.6, 3.8), Rect2(-706.5, -8.4, 9.6, 3.8)]      # its stairs down: two from the square, one at either of Halfmoon's
const DEEP_STOPS := [[37.0, "CENTRAL", [-1.0, 1.0]], [-875.0, "OCEAN LANE", [1.0]], [-675.0, "HALFMOON", [-1.0]]]      # [middle, name, at which ends its stairs are]

static func bay_y(x: float) -> float: return lerpf(23.0, 25.0, smoothstep(-164.0, -127.0, x))
static func deep_y(x: float) -> float: return lerpf(-16.0, -6.0, smoothstep(500.0, 728.0, x))

# ------------------------------------------------------------------ what is stood on

static func _box(k, line: Dictionary, u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, mat: String, col: Color, solid := true) -> void:
	var a := world(line, u0, y0, v0)
	var b := world(line, u1, y1, v1)
	k.box(mat, (a + b) * 0.5, (b - a).abs(), col, solid)

# Steps from a to b with a rail either side, and one smooth slope to walk on.
static func stair(k, a: Vector3, b: Vector3, wide: float, col := Color(0.62, 0.60, 0.58)) -> void:
	var flat := Vector3(b.x - a.x, 0, b.z - a.z)
	var count := int(ceil((b.y - a.y) / 0.25))
	var along := flat.normalized()
	var across := along.cross(Vector3.UP)
	var yaw := atan2(along.x, along.z)
	for i in count:
		var at := a + flat * ((i + 0.5) / count) + Vector3.UP * ((i + 1.0) / count * (b.y - a.y) - 0.13)
		k.box("concrete", at, Vector3(wide, 0.26, flat.length() / count + 0.12), col, false, Vector3(0, yaw, 0))
	var slope := PrismSlope.of(a, b, wide)
	k._collide(slope, k.frame)
	for side in [-1.0, 1.0]:
		var o: Vector3 = across * side * (wide * 0.5 - 0.05)
		k.tube("metal", a + o + Vector3.UP * 1.0, b + o + Vector3.UP * 1.0, 0.045, k.DARK, false, 6)
		k.tube("metal", a + o - Vector3.UP * 0.25, b + o - Vector3.UP * 0.25, 0.16, k.STEEL, false, 6)
		for i in int(flat.length() / 2.2) + 1:
			var p: Vector3 = a.lerp(b, minf(i * 2.2 / flat.length(), 1.0)) + o
			k.tube("metal", p, p + Vector3.UP, 0.025, k.DARK, false, 4)

class PrismSlope:
	static func of(a: Vector3, b: Vector3, wide: float) -> ConvexPolygonShape3D:
		var along := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var o := along.cross(Vector3.UP) * wide * 0.5
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array([a - o, a + o, b - o, b + o, a - o - Vector3.UP * 0.5, a + o - Vector3.UP * 0.5, b - o - Vector3.UP * 0.5, b + o - Vector3.UP * 0.5])
		return shape

# From the street to a platform `line.y` up, back and forth in two lanes behind it; it comes out at u0.
static func climb(k, line: Dictionary, u0: float, high: float, lanes := [11.2, 14.4], ground := 0.04) -> void:
	var flights := int(ceil(high / 8.6))
	var step := (high - ground) / flights
	var long := step / 0.30
	for i in flights:
		var inner := (flights - 1 - i) % 2 == 0
		var v: float = lanes[0] if inner else lanes[1]
		var from := u0 - long if inner else u0
		var to := u0 if inner else u0 - long
		var y0 := ground + step * i
		stair(k, world(line, from, y0, v), world(line, to, y0 + step, v), 2.8)
		if i == flights - 1: continue
		var out := 3.0 if to == u0 else -3.0
		_box(k, line, to, to + out, lanes[0] - 1.6, lanes[1] + 1.6, y0 + step - 0.4, y0 + step, "metal", k.STEEL)
		for w in [lanes[0] - 1.3, lanes[1] + 1.3]: _box(k, line, to + out * 0.6 - 0.2, to + out * 0.6 + 0.2, w - 0.2, w + 0.2, 0.0, y0 + step - 0.4, "metal", k.STEEL)
		_box(k, line, to + out * 0.97 - 0.04, to + out * 0.97 + 0.04, lanes[0] - 1.6, lanes[1] + 1.6, y0 + step + 0.95, y0 + step + 1.05, "metal", k.DARK, false)
	_box(k, line, u0, u0 + 3.2, BACK, lanes[0] + 1.5, high - 0.4, high, "metal", k.STEEL)
	_box(k, line, u0 + 2.4, u0 + 2.8, lanes[0] + 0.8, lanes[0] + 1.2, 0.0, high - 0.4, "metal", k.STEEL)
	_box(k, line, u0 + 3.1, u0 + 3.2, BACK, lanes[0] + 1.5, high + 0.95, high + 1.05, "metal", k.DARK, false)

# Every way up on foot, street to platform and platform to platform: [name, its corners]. For the tests.
static func ways() -> Array:
	var out: Array = []
	for line: Dictionary in LINES:
		var met: Array = CROSS.filter(func(c): return c[1] == line.id).map(func(c): return line_of(c[0]).at + 27.0)
		for stop: Array in line.stops:
			var u: float = stop[0]
			if line.along == "x":
				out.append(["%s %s" % [line.name, stop[1]], [world(line, u + 11.5, 0, 11.3), world(line, u - 23, line.y, 11.3), world(line, u - 25.4, line.y, 11.0), world(line, u - 25.4, line.y, 4.6), world(line, u - 9, line.y, 4.6)]])
			elif not u in met: out.append(["%s %s" % [line.name, stop[1]], _climbed(line, u + 14.0, line.y) + [world(line, u + 9, line.y, 2.9)]])
	for stop: Array in BAY:
		var line := {"along": "x", "at": BAY_Z, "side": stop[3], "y": stop[2]}
		out.append(["BAYSIDE %s" % stop[1], _climbed(line, stop[0] + 14.0, stop[2]) + [world(line, stop[0] + 9, stop[2], 2.9)]])
	for c: Array in CROSS:
		var low := line_of(c[0])
		var high := line_of(c[1])
		var x: float = high.at
		var s: float = high.side
		out.append(["%s to %s" % c, [Vector3(x + s * 24.0, low.y, low.at + 2.9), Vector3(x + s * 9.6, low.y, low.at + 2.9), Vector3(x + s * 9.6, low.y, low.at + BACK), Vector3(x + s * 9.6, high.y, low.at + BACK + 23.0), Vector3(x + s * 9.6, high.y, low.at + BACK + 25.5), Vector3(x + s * 4.6, high.y, low.at + BACK + 25.5)]])
	out.append(["MOUNTAIN DIVISION", [Vector3(-59.5, 0, MOUNTAIN_Z + 42.0), Vector3(-59.5, MOUNTAIN_Y, MOUNTAIN_Z + 10.4), Vector3(-59.5, MOUNTAIN_Y, MOUNTAIN_Z + 7.6), Vector3(-64.5, MOUNTAIN_Y, MOUNTAIN_Z + 4.6)]])
	for stop: Array in DEEP_STOPS:
		for e: float in stop[2]:
			var c: float = stop[0]
			out.append(["%s %s stair" % [stop[1], "east" if e > 0 else "west"], [Vector3(c + e * 32.4, 0, -6.5), Vector3(c + e * 0.8, -16, -6.5), Vector3(c + 0.3, -16, -9.5), Vector3(c + e * 3.0, -16, -10.7)]])
	return out

static func _climbed(line: Dictionary, u0: float, high: float) -> Array:
	var lanes := [11.2, 14.4]
	var flights := int(ceil(high / 8.6))
	var step := (high - 0.04) / flights
	var out: Array = []
	for i in flights:
		var inner := (flights - 1 - i) % 2 == 0
		var v: float = lanes[0] if inner else lanes[1]
		var long := step / 0.30
		var from := u0 - long if inner else u0
		var to := u0 if inner else u0 - long
		if i == 0: out.append(world(line, from + (-1.2 if inner else 1.2), 0, v))
		out.append(world(line, from, 0.04 + step * i, v))
		out.append(world(line, to, 0.04 + step * (i + 1), v))
		if i < flights - 1:
			var beyond := to + (1.5 if to == u0 else -1.5)
			out.append(world(line, beyond, 0.04 + step * (i + 1), v))
			out.append(world(line, beyond, 0.04 + step * (i + 1), lanes[0] if not inner else lanes[1]))
	out.append(world(line, u0 + 1.4, high, lanes[0]))
	out.append(world(line, u0 + 1.4, high, 2.9))
	return out

static func _platform(k, line: Dictionary, stop: Array) -> void:
	var u: float = stop[0]
	var y: float = line.y
	_box(k, line, u - 28, u + 26, NEAR, BACK, y - 0.8, y, "concrete", Color(0.60, 0.59, 0.58))
	_box(k, line, u - 28, u + 26, BACK, BACK + 0.1, y - 0.75, y - 0.1, "paint", (line.colour as Color).srgb_to_linear() * 1.2, false)
	var face := world(line, u - 1, y - 0.43, BACK + 0.12)
	var yaw: float = (0.0 if line.side > 0 else PI) if line.along == "x" else line.side * PI / 2
	k.words(str(stop[1]), face, yaw, 0.52, Color(1, 0.98, 0.92))

static func _rail(k, line: Dictionary, u0: float, u1: float, y: float) -> void:
	for h in [0.55, 1.05]: _box(k, line, u0, u1, BACK - 0.12, BACK - 0.05, y + h - 0.03, y + h + 0.03, "metal", k.DARK, false)
	_box(k, line, u0, u1, BACK - 0.12, BACK - 0.05, y, y + 1.05, "glass", Color(0.45, 0.62, 0.66))
	for i in int((u1 - u0) / 2.5) + 1: _box(k, line, u0 + i * 2.5 - 0.04, u0 + i * 2.5 + 0.04, BACK - 0.13, BACK - 0.04, y, y + 1.05, "metal", k.DARK, false)

# The deck and its legs. `streets` are the crossings along it that a leg must not stand in.
static func _deck(k, line: Dictionary, lo: float, hi: float, streets: Array, post := POST) -> void:
	var y: float = line.y
	var steel: Color = (line.colour as Color).srgb_to_linear().lerp(Color(0.20, 0.23, 0.25), 0.62)
	_box(k, line, lo, hi, -2.2, 2.2, y - 2.1, y - 1.32, "concrete", Color(0.52, 0.52, 0.52))
	for v in [-2.35, 2.35]: _box(k, line, lo, hi, v - 0.12, v + 0.12, y - 2.35, y - 0.95, "metal", steel, false)
	var u := lo + 6.0
	while u < hi - 3.0:
		if streets.any(func(c): return absf(u - c) < 14.0):
			u += 4.0
			continue
		var there: bool = line.stops.any(func(s): return u > s[0] - 40.0 and u < s[0] + 30.0)
		for side in [-1.0, 1.0]:
			var v: float = side * (8.2 if there and side > 0 else post)
			_box(k, line, u - 0.35, u + 0.35, v - 0.35, v + 0.35, -4.0 if Plan.wet(world(line, u, 0, v)) else 0.0, y - 2.3, "metal", steel)
			_box(k, line, u - 0.6, u + 0.6, v - 0.6, v + 0.6, 0, 0.7, "concrete", Color(0.5, 0.5, 0.5), false)
			_box(k, line, u - 0.38, u + 0.38, v - 0.38, v + 0.38, 2.2, 2.5, "paint", (line.colour as Color).srgb_to_linear() * 1.3, false)
		_box(k, line, u - 0.35, u + 0.35, -post - 0.35, post + 0.35, y - 2.95, y - 2.1, "metal", steel, false)
		if int(u) % 2 == 0:
			var under := world(line, u, y - 3.05, 0.0)
			k.lit(under, Vector3(0.3, 0.1, 1.6) if line.along == "x" else Vector3(1.6, 0.1, 0.3), Color(1.0, 0.82, 0.56), 1.0)
			k.pool(world(line, u, 0.03, 0), true, 9.0)
		u += 24.0

static func build(k, roads: Array) -> void:
	k.frame = Transform3D()
	for line: Dictionary in LINES:
		var streets: Array = roads.filter(func(r): return r[1] != line.along and r[3] - 12 < line.at and r[4] + 12 > line.at).map(func(r): return r[2])
		_deck(k, line, line.lo, line.hi, streets)
		var met: Array = CROSS.filter(func(c): return c[1] == line.id).map(func(c): return line_of(c[0]).at + 27.0)
		for stop: Array in line.stops:
			var u: float = stop[0]
			_platform(k, line, stop)
			if line.along == "x":
				# One long flight behind the platform, its foot towards the middle of the block.
				_box(k, line, u - 28, u - 23, BACK, 12.9, line.y - 0.4, line.y, "metal", k.STEEL)
				stair(k, world(line, u + 10, 0.04, 11.3), world(line, u - 23, line.y, 11.3), 3.0)
				_box(k, line, u - 27.6, u - 27.2, 12.3, 12.7, 0, line.y - 0.4, "metal", k.STEEL)
				_rail(k, line, u - 22.8, u + 26, line.y)
			elif u in met:
				_rail(k, line, u - 28, u - 0.2, line.y)
				_rail(k, line, u + 8.0, u + 26, line.y)
			else:
				climb(k, line, u + 14.0, line.y)
				_rail(k, line, u - 28, u + 14.0, line.y)
				_rail(k, line, u + 17.2, u + 26, line.y)
			k.pool(world(line, u, 0.03, 9.0), true, 11.0)
	for c: Array in CROSS: _meet(k, line_of(c[0]), line_of(c[1]))
	_mountain(k)
	_bay(k, roads)
	_deep(k)

# From the end of the low platform along a gallery, up a stair, and out on to the high one.
static func _meet(k, low: Dictionary, high: Dictionary) -> void:
	var x: float = high.at
	var s: float = high.side
	var z: float = low.at
	var box := func(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: String, col: Color) -> void:
		k.box(mat, Vector3(x + s * (x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), y1 - y0, z1 - z0), col)
	box.call(7.0, 23.0, z + NEAR, z + BACK, low.y - 0.5, low.y, "metal", k.STEEL)
	stair(k, Vector3(x + s * 9.6, low.y, z + BACK), Vector3(x + s * 9.6, high.y, z + BACK + 23.0), 3.6)
	box.call(BACK, 11.4, z + BACK + 23.0, z + BACK + 28.0, high.y - 0.5, high.y, "metal", k.STEEL)
	for at: Array in [[12.8, z + 6.6, low.y], [21.0, z + 6.6, low.y], [11.0, z + BACK + 27.4, high.y]]:
		box.call(at[0] - 0.22, at[0] + 0.22, at[1] - 0.22, at[1] + 0.22, 0.0, at[2] - 0.5, "metal", k.STEEL)
	for h in [0.55, 1.05]:
		k.box("metal", Vector3(x + s * 17.4, low.y + h, z + BACK - 0.08), Vector3(11.0, 0.06, 0.06), k.DARK, false)
		k.box("metal", Vector3(x + s * 7.1, low.y + h, z + 4.5), Vector3(0.06, 0.06, 5.0), k.DARK, false)
		k.box("metal", Vector3(x + s * 11.35, high.y + h, z + BACK + 25.5), Vector3(0.06, 0.06, 5.0), k.DARK, false)
	k.lit(Vector3(x + s * 9.6, high.y + 3.0, z + BACK + 25.5), Vector3(1.4, 0.08, 0.3), Color(1.0, 0.9, 0.7), 1.0)
	k.board("CHANGE HERE", Vector3(x + s * 9.6, low.y + 3.2, z + BACK + 0.2), PI, 0.36, Color(1.0, 0.82, 0.3), Color(0.05, 0.06, 0.08), 4.0)

# Midnight's viaduct stops at the edge of its district: 45 m more, and a platform over the last of it.
static func _mountain(k) -> void:
	var line := {"along": "x", "at": MOUNTAIN_Z, "side": 1, "y": MOUNTAIN_Y, "colour": Color("3f8f6a"), "stops": [[-89.0, "DIVISION"]]}
	k.box("concrete", Vector3(-64.0, 8.0, MOUNTAIN_Z), Vector3(33.0, 1.0, 10.0), Color(0.42, 0.42, 0.43))
	for x in [-76.0, -54.0]: k.box("concrete", Vector3(x, 3.75, MOUNTAIN_Z), Vector3(2.4, 7.5, 4.0), Color(0.42, 0.42, 0.43))
	_box(k, line, -117, -63, NEAR, BACK, MOUNTAIN_Y - 0.8, MOUNTAIN_Y, "concrete", Color(0.60, 0.59, 0.58))
	_rail(k, line, -117, -63, MOUNTAIN_Y)
	k.words("DIVISION", Vector3(-90, MOUNTAIN_Y - 0.4, MOUNTAIN_Z + BACK + 0.05), 0, 0.5, Color(1, 0.98, 0.92))
	# Down to the avenue from the far end of the gallery.
	k.box("metal", Vector3(-59.5, MOUNTAIN_Y - 0.25, MOUNTAIN_Z + 8.6), Vector3(3.4, 0.5, 3.6), k.STEEL)
	stair(k, Vector3(-59.5, 0.04, MOUNTAIN_Z + 41.0), Vector3(-59.5, MOUNTAIN_Y, MOUNTAIN_Z + 10.4), 3.0)

# The shore line's new spans: brick arches with something let into each of them.
static func _bay(k, roads: Array) -> void:
	var brick := Color(0.46, 0.27, 0.21)
	for span: Array in [[BAY_ENDS[0], -496.0], [-164.0, -127.0], [427.0, BAY_ENDS[1]]]:
		var u: float = span[0]
		var streets: Array = roads.filter(func(r): return r[1] == "z" and r[3] < BAY_Z and r[4] > BAY_Z).map(func(r): return [r[2], r[5] + r[6]])
		streets.append([-513.0, 13.0])     # the canal
		while u < span[1] - 0.1:
			var long := minf(16.0, span[1] - u)
			var mid := u + long * 0.5
			var y := bay_y(mid)
			var tilt := (bay_y(u + long) - bay_y(u)) / long
			k.box("concrete", Vector3(mid, y - 1.75, BAY_Z), Vector3(long + 0.05, 0.9, 6.6), Color(0.62, 0.58, 0.54), true, Vector3(0, 0, atan(tilt)))
			for side in [-1.0, 1.0]:
				k.box("concrete", Vector3(mid, y - 1.0, BAY_Z + side * 3.2), Vector3(long + 0.05, 0.6, 0.3), Color(0.70, 0.66, 0.60), false, Vector3(0, 0, atan(tilt)))
			var over: bool = streets.any(func(s): return absf(mid - s[0]) < s[1] + 8.0)
			if not over:
				# A pier, and the spring of an arch either side of it.
				k.box("concrete", Vector3(u, (y - 2.2) * 0.5, BAY_Z), Vector3(2.4, y - 2.2, 6.0), brick)
				k.box("concrete", Vector3(u, 0.6, BAY_Z), Vector3(2.9, 1.2, 6.5), brick * 0.8, false)
				k.box("concrete", Vector3(u, y - 6.4, BAY_Z), Vector3(2.8, 0.4, 6.4), Color(0.70, 0.64, 0.56), false)
				for q in 5:
					var a := (q + 0.5) / 5.0 * PI * 0.5
					for way in [-1.0, 1.0]:
						if u + way * 6.0 < span[0] or u + way * 6.0 > span[1]: continue
						k.box("concrete", Vector3(u + way * (1.0 + (1.0 - cos(a)) * 6.4), y - 6.2 + sin(a) * 3.8, BAY_Z), Vector3(1.9, 0.7, 6.0), brick * 0.92, false, Vector3(0, 0, way * (PI * 0.5 - a)))
			u += long
	for stop: Array in BAY:
		var line := {"along": "x", "at": BAY_Z, "side": stop[3], "y": stop[2], "colour": Color("1fbfd6"), "stops": []}
		_platform(k, line, stop)
		climb(k, line, stop[0] + 14.0, stop[2])
		_rail(k, line, stop[0] - 28, stop[0] + 14.0, stop[2])
		_rail(k, line, stop[0] + 17.2, stop[0] + 26, stop[2])
		for d in [-20.0, 0.0, 20.0]: _box(k, line, stop[0] + d - 0.4, stop[0] + d + 0.4, 5.4, 6.2, 0, stop[2] - 0.8, "metal", k.STEEL)

static func _deep(k) -> void:
	var tile := Color(0.92, 0.84, 0.68)
	var dark := Color(0.16, 0.16, 0.18)
	var red := Color(0.62, 0.13, 0.10)
	# The bore, from behind Ocean Lane to Central, and on up to Lowline's.
	k.box("concrete", Vector3(-947.3, deep_y(-947.0) + 1.4, DEEP_Z), Vector3(0.6, 6.4, 6.8), dark)
	for run: Array in [[-947.0, -910.0], [-840.0, -710.0], [-640.0, 2.0], [72.0, 734.0]]:
		var u: float = run[0]
		var i := 0
		while u < run[1] - 0.1:
			var to: float = minf(u + 12.0, run[1])
			var mid := (u + to) * 0.5
			var y := deep_y(mid)
			var turn := Vector3(0, 0, atan2(deep_y(to) - deep_y(u), to - u))
			var long := Vector2(to - u, deep_y(to) - deep_y(u)).length() + 0.1
			k.box("concrete", Vector3(mid, y - 1.6, DEEP_Z), Vector3(long, 0.6, 6.4), dark, true, turn)
			k.box("concrete", Vector3(mid, y + 4.35, DEEP_Z), Vector3(long, 0.5, 6.8), dark, true, turn)
			for side in [-1.0, 1.0]:
				k.box("concrete", Vector3(mid, y + 1.4, DEEP_Z + side * 3.3), Vector3(long, 6.2, 0.4), Color(0.26, 0.26, 0.28), true, turn)
				k.tube("metal", Vector3(u, deep_y(u) + 2.6, DEEP_Z + side * 3.0), Vector3(to, deep_y(to) + 2.6, DEEP_Z + side * 3.0), 0.07, k.DARK, false, 4)
				k.box("concrete", Vector3(u, deep_y(u) + 1.4, DEEP_Z + side * 3.0), Vector3(0.5, 5.6, 0.3), Color(0.30, 0.30, 0.32), false)
			if i % 2 == 0: k.lit(Vector3(mid, y + 2.0, DEEP_Z - 3.05), Vector3(0.9, 0.16, 0.08), Color(1.0, 0.86, 0.6) if i % 6 else Color(0.3, 1.0, 0.5), 1.4)
			u = to
			i += 1
	for stop: Array in DEEP_STOPS: _hall(k, stop[0], stop[1], stop[2])
	# What stands round the holes in the pavement.
	for hole: Rect2 in DEEP_HOLES:
		var c := hole.get_center()
		for z in [hole.position.y - 0.2, hole.end.y + 0.2]:
			k.box("concrete", Vector3(c.x, 0.55, z), Vector3(hole.size.x + 0.6, 1.1, 0.4), Color(0.62, 0.58, 0.50))
			for d in [-1.0, 1.0]:
				k.tube("metal", Vector3(c.x + d * hole.size.x * 0.48, 1.1, z), Vector3(c.x + d * hole.size.x * 0.48, 3.3, z), 0.07, Color(0.10, 0.30, 0.25), false, 6)
		var west: bool = DEEP_STOPS.any(func(d): return -1.0 in d[2] and absf(hole.get_center().x - d[0] + 26.7) < 1.0)
		var far: float = hole.end.x + 0.2 if west else hole.position.x - 0.2
		k.box("concrete", Vector3(far, 0.55, c.y), Vector3(0.4, 1.1, hole.size.y + 0.8), Color(0.62, 0.58, 0.50))
		k.box("glass", Vector3(c.x, 3.4, c.y), Vector3(hole.size.x + 1.2, 0.1, hole.size.y + 1.4), Color(0.4, 0.6, 0.55))
		var near: float = hole.position.x if west else hole.end.x
		k.board("UNDERGROUND", Vector3(near, 3.1, c.y), -PI / 2 if west else PI / 2, 0.5, Color(1.0, 0.72, 0.35), Color(0.07, 0.20, 0.17), 4.4)
	# Lowline's old platform stood back from a wider train: a strip brings it up to this one.
	for lip: Array in [[744.0, 824.0, -6.0, -10.6]]:
		k.box("concrete", Vector3((lip[0] + lip[1]) * 0.5, lip[2] - 0.5, (lip[3] - 11.58) * 0.5), Vector3(lip[1] - lip[0], 1.0, lip[3] + 11.58), tile * 0.8)
		k.box("paint", Vector3((lip[0] + lip[1]) * 0.5, lip[2] + 0.01, -11.4), Vector3(lip[1] - lip[0], 0.02, 0.3), Color(0.80, 0.60, 0.10), false)

# A station of it: one tall vaulted hall below the pavement, a stair up at one end or at both.
static func _hall(k, c: float, name: String, stairs: Array) -> void:
	var tile := Color(0.92, 0.84, 0.68)
	var dark := Color(0.16, 0.16, 0.18)
	var red := Color(0.62, 0.13, 0.10) if name == "CENTRAL" else Color(0.14, 0.26, 0.46)
	k.box("concrete", Vector3(c, -17.6, -11.0), Vector3(70, 1.2, 13.6), dark)
	k.box("concrete", Vector3(c, -16.4, -8.0), Vector3(70, 0.8, 7.16), tile * 0.9)
	k.box("paint", Vector3(c, -15.99, -11.2), Vector3(70, 0.02, 0.4), Color(0.80, 0.60, 0.10), false)
	k.box("concrete", Vector3(c, -9.0, -17.2), Vector3(70, 17.0, 0.6), tile)
	k.box("concrete", Vector3(c, -9.0, -4.2), Vector3(70, 17.0, 0.4), tile)
	k.box("concrete", Vector3(c, -1.1, -12.7), Vector3(70, 0.7, 8.6), tile * 0.8)
	k.box("concrete", Vector3(c, -1.1, -6.5), Vector3(43.6, 0.7, 4.4), tile * 0.8)
	for e in [-1.0, 1.0]:
		if e in stairs: k.box("concrete", Vector3(c + e * 33.4, -1.1, -6.5), Vector3(3.8, 0.7, 4.4), tile * 0.8)
		else: k.box("concrete", Vector3(c + e * 28.4, -1.1, -6.5), Vector3(13.8, 0.7, 4.4), tile * 0.8)
	for x in [c - 35.0, c + 35.0]:
		k.box("concrete", Vector3(x, -6.4, -11.0), Vector3(0.5, 10.6, 13.4), tile)
		k.box("concrete", Vector3(x, -14.0, -7.3), Vector3(0.5, 6.0, 6.0), tile)
	for e: float in stairs: stair(k, Vector3(c + (-1.0 if e < 0 else 1.6), -16.0, -6.5), Vector3(c + e * 31.7, 0.03, -6.5), 3.2)
	for i in 9:
		var x := c - 31.0 + i * 7.75
		for q in 8:
			var a := PI * q / 8.0
			var b := PI * (q + 1) / 8.0
			k.tube("concrete", Vector3(x, -5.4 + sin(a) * 3.6, -11.0 - cos(a) * 5.8), Vector3(x, -5.4 + sin(b) * 3.6, -11.0 - cos(b) * 5.8), 0.26, red, false, 6)
		k.box("concrete", Vector3(x, -11.0, -16.7), Vector3(0.7, 11.4, 0.5), red, false)
		if i < 8:
			k.lit(Vector3(x + 3.9, -7.2, -16.84), Vector3(5.4, 0.14, 0.12), Color(1.0, 0.88, 0.66), 1.2)
			# Posters, each lit from above, and tiles behind them to head height.
			var paper: Color = [Color(0.86, 0.36, 0.16), Color(0.10, 0.42, 0.50), Color(0.72, 0.16, 0.26), Color(0.88, 0.70, 0.30)][i % 4]
			var ink: Color = Color(0.98, 0.94, 0.84) if i % 4 != 3 else Color(0.14, 0.12, 0.16)
			k.box("paint", Vector3(x + 3.9, -13.3, -16.86), Vector3(4.9, 2.1, 0.06), k.DARK, false)
			k.box("paint", Vector3(x + 3.9, -13.3, -16.82), Vector3(4.6, 1.8, 0.06), paper, false)
			k.box("paint", Vector3(x + 3.9, -14.0, -16.78), Vector3(4.6, 0.3, 0.05), paper.darkened(0.45), false)
			k.words(["NEON SHORES", "PALM GROVE", "THE BIG WHEEL", "KICKFLIP"][i % 4], Vector3(x + 3.9, -13.0, -16.76), 0, 0.55, ink)
			k.words(["END OF THE BAYSIDE LINE", "CHANGE FOR THE BEACH", "OPEN LATE ON THE PIER", "SKATE ALL NIGHT"][i % 4], Vector3(x + 3.9, -13.6, -16.76), 0, 0.22, ink)
			k.lit(Vector3(x + 3.9, -12.1, -16.7), Vector3(4.4, 0.08, 0.12), Color(1.0, 0.88, 0.66), 1.0)
			for q in 14: k.box("paint", Vector3(x + 0.6 + q * 0.5, -10.4, -16.86), Vector3(0.44, 0.9, 0.05), [red, Color(0.78, 0.62, 0.22), Color(0.10, 0.30, 0.34)][(q + i) % 3], false)
		if i % 2 == 0: k.light(Vector3(x, -3.0, -10.5), Vector3(x, -16.0, -10.5), 17.0, 4.0, Color(1.0, 0.86, 0.64), 62.0)
	for x in [c - 17.0, c + 17.0]:
		k.words(name, Vector3(x, -9.0, -16.85), 0, 1.3, Color(0.98, 0.94, 0.84))
		k.board("DEEP LINE", Vector3(x, -12.4, -9.4), 0, 0.5, Color(1.0, 0.75, 0.35), Color(0.05, 0.06, 0.08), 5.0)
		k.board("DEEP LINE", Vector3(x, -12.4, -9.7), PI, 0.5, Color(1.0, 0.75, 0.35), Color(0.05, 0.06, 0.08), 5.0)
	for i in 8: k.person("idle", Vector3(c - 29.0 + i * 8.2, -15.98, -9.6 + (i % 2) * 0.8), PI)

# ------------------------------------------------------------------ the trains

static func railway(parent: Node3D, game) -> Array:
	var out: Array = []
	for line: Dictionary in LINES:
		var turned: bool = line.along == "z"
		var side: int = -line.side if turned else line.side
		var track: float = -line.at if turned else line.at
		var cfg := _cfg(line, track)
		for stop: Array in line.stops: _stop(cfg, stop[0], stop[1], side, track, line.colour, line.name)
		var train = Rail.install_config(parent, game, cfg)
		if turned: train.rotation.y = -PI * 0.5
		out.append(train)
	# The shore: two districts' stations between four new ones.
	var bay: Dictionary = Rail.NEON.duplicate(true)
	bay.merge({"name": "bayside", "z": BAY_Z, "y": 23.0, "rise": BAY_RISE, "turn": [BAY_ENDS[0] + 34.0, BAY_ENDS[1] - 34.0], "track": [BAY_ENDS[0], BAY_ENDS[1]],
		"ends": ["PALMGROVE", "EAST DOCKS"], "vmax": 38.0, "dwell": 14.0, "stops": [], "stations": []}, true)
	for old: Array in [[Rail.KICKFLIP, -330.0, 166.0], [Rail.NEON, 150.0, 457.3]]:
		for i in old[0].stops.size():
			var stop: Dictionary = old[0].stops[i].duplicate()
			stop.x += old[1]
			bay.stops.append(stop)
			var fit: Dictionary = old[0].stations[i].duplicate()
			for key in ["x0", "x1", "machines_x", "vending_x", "access_x"]:
				if fit.has(key): fit[key] += old[1]
			for key in ["edge", "back", "access_z"]:
				if fit.has(key): fit[key] += old[2]
			fit.line = "BAYSIDE"
			bay.stations.append(fit)
	for stop: Array in BAY: _stop(bay, stop[0], stop[1], stop[3], BAY_Z, Color("1fbfd6"), "BAYSIDE LINE")
	bay.stations.sort_custom(func(a, b): return a.x0 < b.x0)
	out.append(Rail.install_config(parent, game, bay))
	var up := {"id": "mountain", "name": "MOUNTAIN LINE", "colour": Color("3f8f6a"), "shell": Color("cdd6cf"), "number": "M-04", "y": MOUNTAIN_Y, "lo": -1074.0, "hi": -50.0, "ends": ["TOUGE GATE", "DIVISION"]}
	var cfg := _cfg(up, MOUNTAIN_Z)
	cfg.turn = [-1040.0, -84.0]
	cfg.stops.append({"x": -440.0, "name": "MIDNIGHT", "side": 1})
	cfg.stations.append({"x0": -480.0, "x1": -400.0, "edge": MOUNTAIN_Z + 4.9, "back": MOUNTAIN_Z + 9.0, "side": 1, "canopy": false, "benches": false, "wall": false, "room": false, "machines": false, "vending": false, "accent": up.colour, "sign": Color("9dff8a"), "line": up.name})
	_stop(cfg, -89.0, "DIVISION", 1, MOUNTAIN_Z, up.colour, up.name)
	out.append(Rail.install_config(parent, game, cfg))
	var deep := {"id": "deep", "name": "DEEP LINE", "colour": Color("9a2f26"), "shell": Color("c8c2b4"), "number": "U-01", "y": -16.0, "lo": -945.0, "hi": 833.0, "ends": ["OCEAN LANE", "LOWLINE"]}
	cfg = _cfg(deep, DEEP_Z)
	cfg.merge({"rise": DEEP_RISE, "cars": 2, "turn": [-905.0, 808.0]}, true)
	for old: Array in [[-875.0, "OCEAN LANE"], [-675.0, "HALFMOON"], [37.0, "CENTRAL"], [787.0, "LOWLINE"]]:
		_stop(cfg, old[0], old[1], 1, DEEP_Z, deep.colour, deep.name)
		cfg.stations[-1].canopy = false
		cfg.stations[-1].back = DEEP_Z + 6.0
	out.append(Rail.install_config(parent, game, cfg))
	for train in out: _settle(train)
	return out

static func _cfg(line: Dictionary, track: float) -> Dictionary:
	var cfg: Dictionary = Rail.KICKFLIP.duplicate(true)
	cfg.merge({"name": line.id, "y": line.y, "z": track, "turn": [line.lo + 34.0, line.hi - 34.0], "track": [line.lo, line.hi], "ends": line.ends,
		"stops": [], "stations": [], "vmax": 36.0, "dwell": 14.0}, true)
	cfg.style.merge({"stripe": line.colour, "shell": line.shell, "wear": 0.1, "number": line.number, "line": line.name, "seat": (line.colour as Color).darkened(0.2), "seat2": Color("30343c")}, true)
	return cfg

static func _stop(cfg: Dictionary, u: float, name: String, side: int, track: float, colour: Color, line: String) -> void:
	cfg.stops.append({"x": u, "name": name, "side": side})
	cfg.stations.append({"x0": u - 26, "x1": u + 26, "edge": track + side * NEAR, "back": track + side * BACK, "side": side, "canopy": true, "benches": true,
		"wall": false, "room": false, "vending": false, "machines_x": u + 21.0, "accent": colour, "sign": Color("ffce76"), "line": line})

# Thirty platforms' worth of benches and boards: each shows within reach.
static func _settle(train: Node3D) -> void:
	for station in train.get_children():
		if not str(station.name).begins_with("Station_"): continue
		for part in station.find_children("*", "", true, false):
			if part is OmniLight3D:
				part.distance_fade_enabled = true
				part.distance_fade_begin = 45.0
				part.distance_fade_length = 15.0
			elif part is Label3D: part.visibility_range_end = 60.0
			elif part is GeometryInstance3D:
				var small: bool = not (part is MeshInstance3D and part.mesh is BoxMesh and part.mesh.size.x > 20.0)
				part.visibility_range_end = 90.0 if small else 420.0
