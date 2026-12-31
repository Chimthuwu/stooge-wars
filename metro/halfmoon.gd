extends RefCounted
# HALFMOON: the one round quarter in a square city. A harbour basin with steps down into the water and a
# channel out to the canal; the moon itself on the island in the middle, with a stair up to its star; round
# that a promenade, an arcaded crescent you can walk the whole roof of, the ring street, an outer crescent,
# and beyond it streets running out like rays to the avenues. It stands where the old Vice arena was pasted in.
# Angles are radians from east, turning clockwise on the map (x east, z south); radii are metres from C.
const Kit := preload("res://metro/street_kit.gd")
const Life := preload("res://metro/life.gd")
const Rooms := preload("res://metro/rooms.gd")
const Places := preload("res://metro/places.gd")
const Lines := preload("res://metro/lines.gd")
const Plan := preload("res://metro/plan.gd")
const Traffic := preload("res://civil_traffic.gd")

const C := Vector2(-775.0, 25.0)
const AREA := Plan.HALFMOON
const WATER := 54.0
const CHANNEL := 9.0          # half its width
const ARCADE := 87.0          # the inner crescent: its columns, its shopfronts, its back
const SHOPFRONT := 91.0
const BACK := 112.0
const RING := 122.0           # the middle of the ring street
const OUTER := 132.0
const REAR := 152.0
const ROOF := 15.0            # the inner crescent's roof, all the way round
const WALK_R := 89.4          # its bridges over the gates

const IVORY := Color(0.74, 0.70, 0.61)
const MIST := Color(0.56, 0.54, 0.66)
const TEAL := Color(0.32, 0.50, 0.52)
const NIGHT := Color(0.13, 0.17, 0.30)
const ROSE := Color(0.68, 0.46, 0.45)
const SAND := Color(0.70, 0.58, 0.42)
const SEA := Color(0.42, 0.58, 0.60)
const GOLD := Color(1.0, 0.80, 0.46)
const MOON := Color(0.86, 0.82, 0.70)
const GLOW := Color(1.0, 0.93, 0.74)
const PALETTE := [IVORY, MIST, SEA, IVORY, ROSE, SAND, TEAL]
const NEONS := [Color(0.45, 0.75, 1.0), GOLD, Color(1.0, 0.55, 0.62), Color(0.62, 0.55, 1.0), Color(0.45, 0.95, 0.85)]
const NAMES := ["LUNA & SONS", "THE LOW TIDE", "NIGHT MOTH", "SILVER SPOON", "TIDE TABLES", "THE DARK SIDE", "CRESCENT RADIO", "OWL & OAR", "MILK & STARS", "GIBBOUS BOOKS", "PALE LANTERN", "THE SMALL HOURS", "COMET CLEANERS", "ECLIPSE", "NEAP & SPRING", "SLEEPWALKERS"]
const DOWN := ["HOTEL", "LUNA", "BATHS", "OYSTERS", "DANCING", "TIDES", "ROOMS", "JAZZ"]
const FLOORS := [Kit.FLATS, Kit.BALCONY, Kit.RIBBON, Kit.FLATS, Kit.GLASS]

# Streets out from the ring: [name, its points from the ring outward, half its width].
const RAYS := [
	["ORBIT LANE", [Vector2(-881.0, -26.9), Vector2(-1020.0, -95.0)]],
	["OCEAN LANE", [Vector2(-894.4, 12.8), Vector2(-1020.0, 0.0)]],
	["PALMETTO LANE", [Vector2(-889.8, 60.1), Vector2(-1020.0, 100.0)]],
	["MOON GATE", [Vector2(-775.0, -95.0), Vector2(-775.0, -205.0)]],
	["TIDE STREET", [Vector2(-775.0, 145.0), Vector2(-780.0, 205.0)]],
	["STARLING RISE", [Vector2(-683.1, -52.1), Vector2(-536.0, -175.5)]],
	["LOW LANTERN WAY", [Vector2(-677.9, 95.5), Vector2(-536.0, 198.6)]],
]
const HALF := 6.0
const WALK := 3.0

# The inner crescents, in degrees: [from, to, how many houses].
const CRESCENTS := [[-83.0, -11.5, 7], [-166.7, -101.0, 6], [101.0, 178.3, 7], [11.5, 83.0, 7]]
const STAIRS := [[-101.0, -1.0], [101.0, 1.0]]      # up to its roof: [at which end, which way is out into the gate]

var k: Kit
var taken: Array = []       # [outline, its box]: what no house may stand on
var count := {}

static func build(kit: Kit) -> void: new()._build(kit)

func _build(kit: Kit) -> void:
	k = kit
	k.at(0, 0, 0)
	k.rng.seed = 7117
	_ground()
	_harbour()
	_island()
	_streets()
	_promenade()
	_inner()
	_outer()
	_blocks()
	k.at(0, 0, 0)
	print("INFO halfmoon ", count)

# ------------------------------------------------------------------ round things

static func pt(r: float, a: float) -> Vector2: return C + Vector2(cos(a), sin(a)) * r
static func at3(r: float, a: float, y := 0.0) -> Vector3: return Vector3(C.x + cos(a) * r, y, C.y + sin(a) * r)
static func inward(a: float) -> float: return atan2(-cos(a), -sin(a))
static func outward(a: float) -> float: return atan2(cos(a), sin(a))

func _stand(r: float, a: float, yaw: float, y := 0.03) -> void:
	var p := pt(r, a)
	k.at(p.x, y, p.y, yaw)

# What is left of a convex outline on the near side of a line.
static func cut(poly: PackedVector2Array, n: Vector2, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var da := n.dot(a) - d
		var db := n.dot(b) - d
		if da <= 0.0: out.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0): out.append(a.lerp(b, da / (da - db)))
	return out

static func _area(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for i in poly.size(): sum += poly[i].cross(poly[(i + 1) % poly.size()])
	return sum * 0.5

# A convex outline without a rectangle of it: up to four pieces.
static func without(poly: PackedVector2Array, hole: Rect2) -> Array:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly: box = box.expand(p)
	if not box.intersects(hole): return [poly]
	var out := [cut(poly, Vector2.RIGHT, hole.position.x), cut(poly, Vector2.LEFT, -hole.end.x)]
	var mid := cut(cut(poly, Vector2.LEFT, -hole.position.x), Vector2.RIGHT, hole.end.x)
	if mid.size() > 2: out.append_array([cut(mid, Vector2.DOWN, hole.position.y), cut(mid, Vector2.UP, -hole.end.y)])
	return out.filter(func(p): return p.size() > 2 and absf(_area(p)) > 0.01)

func _draw(poly: PackedVector2Array, y: float, style: int, col: Color) -> void:
	if _area(poly) < 0.0: poly.reverse()
	var i := 1
	while i < poly.size() - 1:
		var last := mini(i + 2, poly.size() - 1)
		var q: Array = [poly[0], poly[i], poly[i + 1], poly[last]].map(func(p): return Vector3(p.x, y, p.y))
		k._quad("ground", q, Vector3.UP, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], col, Vector2(0, style))
		i += 2

func _prism(poly: PackedVector2Array, y0: float, y1: float) -> void:
	var points := PackedVector3Array()
	for p in poly: points.append_array([Vector3(p.x, y0, p.y), Vector3(p.x, y1, p.y)])
	_hull(points)

func _hull(points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	var mid := Vector3.ZERO
	for p in points: mid += p / points.size()
	for i in points.size(): points[i] -= mid
	shape.points = points
	k._collide(shape, Transform3D(Basis(), mid))

static func sector(r0: float, r1: float, a0: float, a1: float) -> PackedVector2Array:
	return PackedVector2Array([pt(r0, a0), pt(r1, a0), pt(r1, a1), pt(r0, a1)])

func _band(r0: float, r1: float, a0: float, a1: float, y: float, style: int, col: Color, steps := 0) -> void:
	var n := steps if steps else maxi(1, ceili((a1 - a0) * r1 / 8.0))
	for i in n: _draw(sector(r0, r1, lerpf(a0, a1, float(i) / n), lerpf(a0, a1, (i + 1.0) / n)), y, style, col)

func _tris(mat: String, faces: Array, col: Color, heart: Vector3) -> void:
	var bag = k._bag(mat, heart)
	var shade: Color = k._shade(mat, col)
	for f: Array in faces:
		k._tri(bag, f[0], f[1], f[2], shade, heart)
		if f.size() > 3: k._tri(bag, f[0], f[2], f[3], shade, heart)

func _claim(poly: PackedVector2Array) -> void:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly: box = box.expand(p)
	taken.append([poly, box])

# ------------------------------------------------------------------ the ground and the water

static func channel() -> Rect2: return Rect2(C.x, C.y - CHANNEL, AREA.end.x - C.x + 1.0, CHANNEL * 2.0)

func _ground() -> void:
	var n := 96
	var holes: Array = Lines.DEEP_HOLES.filter(func(h): return AREA.intersects(h))
	for i in n:
		var a0 := TAU * i / n - PI
		var a1 := TAU * (i + 1) / n - PI
		var far := sector(BACK, 480.0, a0, a1)
		far = cut(cut(cut(cut(far, Vector2.RIGHT, AREA.end.x), Vector2.LEFT, -AREA.position.x), Vector2.DOWN, AREA.end.y), Vector2.UP, -AREA.position.y)
		for band: Array in [[sector(WATER, ARCADE, a0, a1), Kit.PAVING, Color(0.62, 0.57, 0.50) if i % 2 else Color(0.55, 0.52, 0.49)], [sector(ARCADE, BACK, a0, a1), Kit.PAVING, Color(0.50, 0.48, 0.47)], [far, Kit.PAVING, Color(0.51, 0.49, 0.48)]]:
			var pieces: Array = [band[0]]
			if cos((a0 + a1) * 0.5) > 0.0: pieces = without(band[0], channel())
			for hole: Rect2 in holes:
				var next: Array = []
				for p: PackedVector2Array in pieces: next.append_array(without(p, hole))
				pieces = next
			for p: PackedVector2Array in pieces:
				_draw(p, 0.0, band[1], band[2])
				_prism(p, -0.7, 0.0)

func _harbour() -> void:
	# Broad steps down to the water and on under it, so that whoever falls in walks out.
	var n := 96
	for i in n:
		var a0 := TAU * i / n - PI
		var a1 := TAU * (i + 1) / n - PI
		var a := (a0 + a1) * 0.5
		if absf(a) < deg_to_rad(11.2): continue
		for j in 7:
			var r := WATER - 1.0 - j * 2.0
			var y := -0.4 * (j + 1)
			_stand(r, a, inward(a), 0.0)
			k.box("concrete", Vector3(0, y - 0.3, 0), Vector3((a1 - a0) * (r + 1.0) + 0.02, 0.6, 2.04), Color(0.60, 0.57, 0.52) * (1.0 if j % 2 else 0.9), false)
		k.at(0, 0, 0)
		var p := PackedVector3Array()
		for step: Array in [[WATER, 0.0], [WATER - 14.0, -2.8]]:
			for b in [a0, a1]: p.append_array([at3(step[0], b, step[1]), at3(step[0], b, step[1] - 1.0)])
		_hull(p)
		var q := PackedVector3Array()
		for step: Array in [[WATER - 14.0, -2.8], [WATER - 22.0, -4.4]]:
			for b in [a0, a1]: q.append_array([at3(step[0], b, step[1]), at3(step[0], b, step[1] - 1.0)])
		_hull(q)
	k.at(0, 0, 0)
	k.box("concrete", Vector3(C.x, -4.5, C.y), Vector3(108, 0.4, 108), Color(0.18, 0.23, 0.22))
	var long := AREA.end.x - C.x
	k.box("concrete", Vector3(C.x + long * 0.5 + 20.0, -4.2, C.y), Vector3(long - 40.0, 0.4, CHANNEL * 2.0 + 1.0), Color(0.18, 0.23, 0.22))
	k.drum("water", Vector3(C.x, -1.62, C.y), WATER - 6.0, WATER - 6.0, 0.06, Color(0.05, 0.20, 0.26), false, 64)
	k.box("water", Vector3(C.x + 43.0 + (long - 43.0) * 0.5, -1.57, C.y), Vector3(long - 43.0, 0.06, CHANNEL * 2.0), Color(0.05, 0.20, 0.26), false)
	for side in [-1.0, 1.0]:
		var z: float = C.y + side * CHANNEL
		k.box("concrete", Vector3(C.x + 43.0 + (long - 43.0) * 0.5, -2.0, z + side * 0.4), Vector3(long - 43.0, 4.2, 0.8), Color(0.46, 0.43, 0.39))
		k.box("concrete", Vector3(C.x + 48.0, -2.0, z + side * 1.0), Vector3(12.0, 4.2, 2.0), Color(0.50, 0.47, 0.43))      # the pierhead where the steps end
		k.drum("concrete", Vector3(C.x + 43.4, 0.1, z + side * 1.0), 0.5, 0.42, 3.4, IVORY, true, 10)
		k.drum("paint", Vector3(C.x + 43.4, 3.5, z + side * 1.0), 0.8, 0.8, 0.16, NIGHT, false, 12)
		k.lit(Vector3(C.x + 43.4, 4.05, z + side * 1.0), Vector3(0.7, 0.9, 0.7), Color(1.0, 0.35, 0.3) if side < 0 else Color(0.35, 1.0, 0.6), 1.6)
		k.drum("paint", Vector3(C.x + 43.4, 4.5, z + side * 1.0), 0.85, 0.05, 0.7, NIGHT, false, 12)
		var x := C.x + 58.0
		while x < AREA.end.x - 4.0:      # mooring posts, chained
			var bridged := absf(x - C.x - RING) < 12.0 or absf(x - C.x - 72.0) < 3.0 or absf(x - C.x - 190.0) < 3.0
			if not bridged:
				k.drum("metal", Vector3(x, 0, z + side * 0.5), 0.13, 0.17, 0.75, NIGHT, true, 7)
				if absf(x + 4.0 - C.x - RING) > 12.0 and absf(x + 4.0 - C.x - 72.0) > 3.0 and absf(x + 4.0 - C.x - 190.0) > 3.0 and x < AREA.end.x - 8.0:
					k.tube("metal", Vector3(x, 0.62, z + side * 0.5), Vector3(x + 2.0, 0.40, z + side * 0.5), 0.03, Kit.DARK, false, 4)
					k.tube("metal", Vector3(x + 2.0, 0.40, z + side * 0.5), Vector3(x + 4.0, 0.62, z + side * 0.5), 0.03, Kit.DARK, false, 4)
			x += 4.0
	# Boats: tied up along the channel, lanterns adrift on the basin.
	for i in 5: 
		k.at(C.x + 92.0 + [0.0, 4.0, 54.0, 76.0, 128.0][i], -1.5, C.y + (6.6 if i % 2 else -6.6), PI / 2)
		_narrowboat(i)
	k.at(0, 0, 0)
	for i in 34:
		var a: float = TAU * i * 0.618
		var r := lerpf(19.0, 43.0, fmod(i * 0.37, 1.0))
		if absf(sin(a)) * r < 10.0 and cos(a) > 0.0 or absf(cos(a)) * r < 4.0 or absf(sin(a)) * r < 4.0: continue
		var p := at3(r, a, -1.5)
		k.box("paint", p, Vector3(0.8, 0.08, 0.8), Kit.WOOD, false, Vector3(0, a, 0))
		k.lit(p + Vector3.UP * 0.4, Vector3(0.5, 0.7, 0.5), [GLOW, GLOW, Color(1.0, 0.6, 0.5), Color(0.6, 0.75, 1.0)][i % 4], 1.1, Vector3(0, a, 0))
	# The ring street and the footpaths over the channel.
	k.box("concrete", Vector3(C.x + RING, -0.35, C.y), Vector3(20.0, 0.7, CHANNEL * 2.0 + 1.2), Color(0.55, 0.52, 0.48))
	for x in [C.x + RING - 9.8, C.x + RING + 9.8]:
		k.box("concrete", Vector3(x, 0.45, C.y), Vector3(0.4, 1.0, CHANNEL * 2.0 + 1.0), IVORY)
		for d in [-1.0, 1.0]: k.lit(Vector3(x, 1.3, C.y + d * 8.6), Vector3(0.5, 0.6, 0.5), GLOW, 1.3)
	for x in [72.0, 190.0]: _arch(Vector3(C.x + x, 0, C.y), 0.0, CHANNEL * 2.0 + 1.6, 3.6, 1.7)

# A narrowboat lying along the frame's z (Places.narrowboat always lies north and south).
func _narrowboat(n: int) -> void:
	var paint: Color = [NIGHT, ROSE * 0.6, TEAL * 0.6][n % 3]
	k.box("metal", Vector3(0, 0.25, 0), Vector3(2.4, 1.0, 14.0), Color(0.05, 0.05, 0.06))
	k.box("metal", Vector3(0, 0.35, -7.4), Vector3(1.5, 0.8, 1.2), Color(0.05, 0.05, 0.06))
	k.box("paint", Vector3(0, 1.35, 0.6), Vector3(2.0, 1.3, 9.6), paint)
	k.box("paint", Vector3(0, 2.05, 0.6), Vector3(2.2, 0.12, 10.0), IVORY)
	for side in [-1.0, 1.0]:
		for i in 5: k.lit(Vector3(side * 1.04, 1.45, -2.8 + i * 1.7), Vector3(0.04, 0.5, 0.75), GLOW, 0.8)
	for i in 4: k.box("leaf", Vector3(-0.5 + i % 2, 2.3, -3.0 + i * 2.2), Vector3(0.5, 0.4, 0.5), Places.FLOWERS[(n + i) % 4], false)

# An arched footbridge, `long` along the frame it is given (yaw 0: along z).
func _arch(mid: Vector3, yaw: float, long: float, wide: float, rise: float) -> void:
	k.at(mid.x, mid.y, mid.z, yaw)
	var n := maxi(8, int(long / 2.0))
	var y := func(i: int) -> float: return rise * sin(PI * i / n) + 0.03
	for i in n:
		var a := -long * 0.5 + long * i / n
		var b := -long * 0.5 + long * (i + 1) / n
		var ya: float = y.call(i)
		var yb: float = y.call(i + 1)
		var tilt := Vector3(-atan2(yb - ya, b - a), 0, 0)
		var l := Vector2(b - a, yb - ya).length() + 0.06
		k.box("paint", Vector3(0, (ya + yb) * 0.5 - 0.1, (a + b) * 0.5), Vector3(wide, 0.2, l), Kit.WOOD * 0.85, true, tilt)
		for side in [-1.0, 1.0]:
			var x: float = side * (wide * 0.5 - 0.06)
			k.box("concrete", Vector3(x, (ya + yb) * 0.5 - 0.22, (a + b) * 0.5), Vector3(0.24, 0.62, l), IVORY, false, tilt)
			k.tube("metal", Vector3(x, ya + 1.0, a), Vector3(x, yb + 1.0, b), 0.05, NIGHT, false, 6)
			for q in 2:
				var at := lerpf(a, b, q * 0.5)
				var up := lerpf(ya, yb, q * 0.5)
				k.tube("metal", Vector3(x, up, at), Vector3(x, up + 1.0, at), 0.03, NIGHT, false, 4)
			k._solid_box(Vector3(x, (ya + yb) * 0.5 + 0.5, (a + b) * 0.5), Vector3(0.1, 1.0, l), tilt)
			if i % 4 == 2:
				k.tube("metal", Vector3(x, ya, a), Vector3(x, ya + 2.3, a), 0.05, NIGHT, false, 5)
				k.lit(Vector3(x, ya + 2.5, a), Vector3(0.34, 0.42, 0.34), GLOW, 1.3)
	k.at(0, 0, 0)

# ------------------------------------------------------------------ the island and its moon

func _island() -> void:
	var rim := PackedVector2Array()
	for i in 32: rim.append(pt(14.5, TAU * i / 32.0))
	_prism(rim, -4.6, 0.03)
	k.drum("concrete", Vector3(C.x, -4.6, C.y), 14.9, 14.5, 4.6, Color(0.52, 0.49, 0.45), false, 32)
	_draw(rim, 0.032, Kit.TILES, Color(0.60, 0.57, 0.52))
	for i in 24:
		var a := TAU * (i + 0.5) / 24.0
		k.lit(at3(14.75, a, -0.35), Vector3(0.9, 0.12, 0.12), Color(0.6, 0.8, 1.0), 1.1, Vector3(0, outward(a), 0))
	for a in [-PI / 2, PI / 2, PI]: _arch(at3(34.4, a), outward(a), 41.6, 4.4, 2.6)
	_moon()
	# The stair: round a mast, five turns, out along a gangway to the star.
	var mast := Vector2(C.x, C.y) + _side() * 8.2
	var deck := 21.6
	var per := 12
	var steps := per * 5
	var lift := Vector2(C.x, C.y) + _along() * 3.6
	var way := (lift - mast).normalized()
	var over := Vector2(-way.y, way.x)
	var start := _foot()
	k.drum("concrete", Vector3(mast.x, 0.03, mast.y), 0.75, 0.6, deck + 3.4, IVORY, true, 14)
	for i in steps:
		var a0 := start + TAU * i / per
		var a1 := start + TAU * (i + 1) / per
		var y0 := 0.03 + (deck - 0.03) * i / steps
		var y1 := 0.03 + (deck - 0.03) * (i + 1) / steps
		var hull := PackedVector3Array()
		for e: Array in [[a0, y0], [a1, y1]]:
			for r in [0.6, 3.5]:
				var p: Vector2 = mast + Vector2(cos(e[0]), sin(e[0])) * r
				hull.append_array([Vector3(p.x, e[1], p.y), Vector3(p.x, e[1] - 0.3, p.y)])
		_hull(hull)
		for q in 2:
			var a := lerpf(a0, a1, (q + 0.5) / 2.0)
			var y := lerpf(y0, y1, (q + 0.75) / 2.0)
			var p := mast + Vector2(cos(a), sin(a)) * 2.05
			k.box("paint", Vector3(p.x, y - 0.11, p.y), Vector3(0.95, 0.2, 2.9), IVORY if q else IVORY * 0.88, false, Vector3(0, atan2(cos(a), sin(a)), 0))
		var o0 := mast + Vector2(cos(a0), sin(a0)) * 3.45
		var o1 := mast + Vector2(cos(a1), sin(a1)) * 3.45
		if i > 0: k.tube("metal", Vector3(o0.x, y0, o0.y), Vector3(o0.x, y0 + 1.1, o0.y), 0.035, NIGHT, false, 4)
		if i < steps - 1:
			k.tube("metal", Vector3(o0.x, y0 + 1.1, o0.y), Vector3(o1.x, y1 + 1.1, o1.y), 0.05, NIGHT, false, 6)
			_hull(PackedVector3Array([Vector3(o0.x, y0, o0.y), Vector3(o1.x, y1, o1.y), Vector3(o0.x, y0 + 1.1, o0.y), Vector3(o1.x, y1 + 1.1, o1.y), Vector3(o0.x, y0, o0.y).lerp(Vector3(mast.x, y0, mast.y), 0.03), Vector3(o1.x, y1 + 1.1, o1.y).lerp(Vector3(mast.x, y1 + 1.1, mast.y), 0.03)]))
		if i % 6 == 3: k.lit(Vector3(o0.x, y0 + 1.3, o0.y), Vector3(0.22, 0.3, 0.22), GLOW, 1.4)
	# It comes round to face the star, and steps off on to a gangway that lies to the far side of the last step:
	# so there is a whole turn of headroom under it.
	var to := PackedVector2Array()
	for i in 20: to.append(lift + Vector2(cos(TAU * i / 20.0), sin(TAU * i / 20.0)) * 4.2)
	_slab(to, deck)
	_slab(PackedVector2Array([mast - over * 0.1, mast + way * 5.6 - over * 0.1, mast + way * 5.6 + over * 2.6, mast + over * 2.6]), deck)
	for i in 20:      # the star's rail, open where the gangway comes in
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		var p := Vector2(cos(a), sin(a))
		var q := Vector2(cos(b), sin(b))
		var mid := lift + (p + q) * 2.05 - mast
		if mid.dot(way) < 6.5 and mid.dot(over) > -0.5 and mid.dot(over) < 2.9: continue
		_rail(lift + p * 4.1, lift + q * 4.1, deck)
	_rail(mast + over * 2.55, mast + way * 5.2 + over * 2.55, deck)
	_rail(mast + over * 0.7, mast + over * 2.55, deck)
	_rail(mast + way * 3.55, mast + way * 4.6, deck)
	for i in 5:      # its points, lit from within
		var a := TAU * i / 5.0 + start
		var tip := lift + Vector2(cos(a), sin(a)) * 8.4
		var l := lift + Vector2(cos(a + 0.5), sin(a + 0.5)) * 4.2
		var r := lift + Vector2(cos(a - 0.5), sin(a - 0.5)) * 4.2
		var y := deck - 0.35
		_tris("glow", [[Vector3(l.x, y, l.y), Vector3(tip.x, y, tip.y), Vector3(r.x, y, r.y)], [Vector3(l.x, y - 0.5, l.y), Vector3(tip.x, y, tip.y), Vector3(r.x, y - 0.5, r.y)]], Color(GLOW.r, GLOW.g, GLOW.b, 1.2), Vector3(lift.x, y - 0.2, lift.y))
	k.lit(Vector3(lift.x, deck - 0.6, lift.y), Vector3(4.0, 0.3, 4.0), GLOW, 1.2)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var p := at3(11.6, a, 0.03)
		if p.distance_to(Vector3(mast.x, 0, mast.y)) < 6.0 or absf(cos(a)) < 0.25 or absf(sin(a)) < 0.25 and cos(a) < 0.0: continue
		k.seat(p, inward(a), 2 if i % 2 else 0)
	k.light(Vector3(mast.x, 9.0, mast.y), Vector3(C.x, 30.0, C.y), 40.0, 5.0, GLOW, 60.0)

static func _foot() -> float: return (C + _along() * 3.6 - C - _side() * 8.2).angle()      # where its stair begins, and ends five turns up
static func _along() -> Vector2: return Vector2(cos(0.62), sin(0.62))       # the way the moon's horns point
static func _side() -> Vector2: return Vector2(0.62, 0).rotated(0.0).normalized().rotated(0.62 - PI / 2)      # out of its face, towards the north-east

func _slab(poly: PackedVector2Array, y: float) -> void:
	_prism(poly, y - 0.3, y)
	_draw(poly, y + 0.01, Kit.TILES, Color(0.58, 0.56, 0.52))
	var heart := Vector2.ZERO
	for p in poly: heart += p / poly.size()
	var faces: Array = []
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		faces.append([Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, y - 0.3, b.y), Vector3(a.x, y - 0.3, a.y)])
		if i > 0 and i < poly.size() - 1: faces.append([Vector3(poly[0].x, y - 0.3, poly[0].y), Vector3(a.x, y - 0.3, a.y), Vector3(b.x, y - 0.3, b.y)])
	_tris("paint", faces, IVORY * 0.8, Vector3(heart.x, y - 0.15, heart.y))

func _rail(a: Vector2, b: Vector2, y: float, col := NIGHT) -> void:
	var long := a.distance_to(b)
	var mid := (a + b) * 0.5
	var turn := Vector3(0, atan2(-(b.y - a.y), b.x - a.x), 0)
	k._solid_box(Vector3(mid.x, y + 0.55, mid.y), Vector3(long, 1.1, 0.1), turn)
	for h in [0.4, 0.75, 1.1]: k.tube("metal", Vector3(a.x, y + h, a.y), Vector3(b.x, y + h, b.y), 0.05 if h > 1.0 else 0.025, col, false, 5)
	for i in maxi(1, int(long / 2.0)) + 1:
		var p := a.lerp(b, float(i) / maxi(1, int(long / 2.0)))
		k.tube("metal", Vector3(p.x, y, p.y), Vector3(p.x, y + 1.1, p.y), 0.035, col, false, 4)

# A crescent forty metres tall, thick in the back and drawn out to two points, standing on its lowest curve.
func _moon() -> void:
	var u := _along()
	var side := _side()
	var heart := Vector3(C.x, 23.0, C.y)
	var ux := Vector3(u.x, 0, u.y)
	var nz := Vector3(side.x, 0, side.y)
	var big := 19.6
	var n := 44
	var lean := 0.28
	var ring := func(i: int) -> Array:
		var t := (float(i) / n) * 2.0 - 1.0
		var a := PI + lean + t * deg_to_rad(143.0)
		var out := ux * cos(a) + Vector3.UP * sin(a)
		var w := 9.2 * pow(maxf(cos(t * PI * 0.5), 0.0), 0.85) + 0.12
		var d := w * 0.36 + 0.10
		var o := heart + out * big
		var q := heart + out * (big - w)
		return [o, o - out * w * 0.18 + nz * d * 0.7, o - out * w * 0.5 + nz * d, o - out * w * 0.82 + nz * d * 0.7, q, o - out * w * 0.82 - nz * d * 0.7, o - out * w * 0.5 - nz * d, o - out * w * 0.18 - nz * d * 0.7]
	var last: Array = ring.call(0)
	for i in n:
		var next: Array = ring.call(i + 1)
		var mid := Vector3.ZERO
		for p: Vector3 in last + next: mid += p / 16.0
		for q in 8: _tris("paint", [[last[q], last[(q + 1) % 8], next[(q + 1) % 8], next[q]]], MOON * (1.0 - 0.018 * ((i * 5 + q * 3) % 4)), mid)
		_hull(PackedVector3Array(last + next))
		k.tube("glow", last[4], next[4], 0.13, Color(GLOW.r, GLOW.g, GLOW.b, 1.7), false, 5)
		k.tube("glow", last[0], next[0], 0.10, Color(GLOW.r, GLOW.g, GLOW.b, 1.4), false, 5)
		last = next
	# Craters, on both faces of its back.
	for c: Array in [[-0.10, 0.50, 1.7], [0.22, 0.42, 1.1], [-0.36, 0.55, 1.2], [0.08, 0.74, 0.7], [0.42, 0.55, 0.8], [-0.22, 0.26, 0.6]]:
		var a: float = PI + lean + c[0] * deg_to_rad(143.0)
		var out := ux * cos(a) + Vector3.UP * sin(a)
		var w := 9.2 * pow(cos(c[0] * PI * 0.5), 0.85)
		for face in [-1.0, 1.0]:
			var p: Vector3 = heart + out * (big - w * c[1]) + nz * face * (w * 0.36 * (1.0 - absf(c[1] - 0.5) * 0.75) - 0.12)
			k._round("paint", p, p + nz * face * 0.22, c[2], c[2] * 0.92, MOON * 0.72, 18, MOON * 0.62)
	# What it stands in.
	k.drum("concrete", Vector3(C.x, 0.03, C.y) + ux * 3.0, 5.0, 4.2, 1.0, IVORY * 0.9, true, 20)
	k.drum("concrete", Vector3(C.x, 1.0, C.y) + ux * 3.0, 3.6, 2.6, 3.6, IVORY, true, 20)
	for i in 12:
		var a := TAU * i / 12.0
		k.lit(Vector3(C.x, 1.12, C.y) + ux * 3.0 + Vector3(cos(a), 0, sin(a)) * 3.9, Vector3(0.4, 0.12, 0.4), GLOW, 1.5)

# ------------------------------------------------------------------ streets

static func _ribbon(points: Array, half: float) -> Array:
	var out: Array = []
	for i in points.size() - 1:
		var d: Vector2 = (points[i + 1] - points[i]).normalized()
		var o := Vector2(-d.y, d.x) * half
		out.append(PackedVector2Array([points[i] + o, points[i + 1] + o, points[i + 1] - o, points[i] - o]))
	return out

func _on_road(p: Vector2, spare := 0.0) -> bool:
	var r := p.distance_to(C)
	if absf(r - RING) < HALF + spare: return true
	for ray: Array in RAYS:
		if Geometry2D.get_closest_point_to_segment(p, ray[1][0], ray[1][1]).distance_to(p) < HALF + spare and r > RING: return true
	return false

func _streets() -> void:
	var tar := Color(0.36, 0.36, 0.38)
	var pave := Color(0.58, 0.55, 0.52)
	var white := Color(0.78, 0.77, 0.72)
	_band(RING - 10.0, RING + 10.0, -PI, PI, 0.016, Kit.PAVING, pave, 120)
	_band(RING - HALF, RING + HALF, -PI, PI, 0.028, Kit.ASPHALT, tar, 120)
	for ray: Array in RAYS:
		for p: PackedVector2Array in _ribbon(ray[1], HALF + WALK): _draw(p, 0.014, Kit.PAVING, pave)
		var on: Array = [ray[1][0] + (C - ray[1][0]).normalized() * -1.0, ray[1][1]]
		for p: PackedVector2Array in _ribbon(on, HALF): _draw(p, 0.025, Kit.ASPHALT, tar)
		for p: PackedVector2Array in _ribbon([ray[1][0], ray[1][1]], HALF + WALK + 0.4): _claim(p)
	# Kerbs, wherever no other street comes in, and the paint.
	for r in [RING - HALF - 0.12, RING + HALF + 0.12]:
		for i in 180:
			var a0 := TAU * i / 180.0
			var a1 := TAU * (i + 1) / 180.0
			var a := (a0 + a1) * 0.5
			var clear := true
			for ray: Array in RAYS:
				if r > RING and Geometry2D.get_closest_point_to_segment(pt(r, a), ray[1][0], ray[1][1]).distance_to(pt(r, a)) < HALF + 1.5: clear = false
			if clear:
				_stand(r, a, outward(a), 0.0)
				k.box("concrete", Vector3(0, 0.05, 0), Vector3((a1 - a0) * r + 0.05, 0.10, 0.24), Color(0.64, 0.62, 0.58), false)
	for i in 110:
		var a := TAU * i / 110.0
		_stand(RING, a, outward(a), 0.0)
		k.box("paint", Vector3(0, 0.034, 0), Vector3(3.0, 0.012, 0.14), Color(0.80, 0.60, 0.14), false)
	for ray: Array in RAYS:
		var a: Vector2 = ray[1][0] + (ray[1][1] - ray[1][0]).normalized() * 8.0
		var b: Vector2 = ray[1][1]
		var d := (b - a).normalized()
		var yaw := atan2(d.x, d.y)
		var long := a.distance_to(b)
		k.at(a.x, 0, a.y, yaw)
		for side in [-1.0, 1.0]: k.box("concrete", Vector3(side * (HALF + 0.12), 0.05, long * 0.5), Vector3(0.24, 0.10, long), Color(0.64, 0.62, 0.58), false)
		k.box("paint", Vector3(0, 0.034, long * 0.5 + 3.0), Vector3(0.14, 0.012, long - 6.0), Color(0.80, 0.60, 0.14), false)
		for q in 10: k.box("paint", Vector3(-5.2 + q * 1.15, 0.035, 1.6), Vector3(0.6, 0.012, 3.0), white, false)
		# Lamps, trees and parked cars down it.
		var u := 9.0
		var n := 0
		while u < long - 5.0:
			for side in [-1.0, 1.0]:
				if (n + int(side)) % 2 == 0: k.lamp(Vector3(side * (HALF + 0.7), 0.03, u), 1.6, -side * PI / 2, true, 5.6)
				else: k.tree(Vector3(side * (HALF + 0.9), 0.03, u), k.rng.randf_range(0.85, 1.15), [Color(0.24, 0.40, 0.22), Color(0.50, 0.32, 0.42)][n % 2])
			if n % 2 and long > 70.0: k.car(Vector3((-1.0 if n % 4 == 1 else 1.0) * (HALF - 1.2), 0.03, u + 4.0), 0.0 if n % 4 == 1 else PI)
			u += 11.0
			n += 1
		# Its name, on the corner of the ring.
		k.tube("metal", Vector3(HALF + 0.8, 0, 1.0), Vector3(HALF + 0.8, 3.1, 1.0), 0.045, NIGHT, false, 5)
		k.box("paint", Vector3(HALF + 0.8, 3.0, 1.0), Vector3(String(ray[0]).length() * 0.17 + 0.3, 0.36, 0.05), NIGHT, false)
		for back in [0.0, PI]: k.words(ray[0], Vector3(HALF + 0.8, 3.0, 1.0 + (0.03 if back == 0.0 else -0.03)), back, 0.24, GLOW)
	k.at(0, 0, 0)
	# Down the ring: lamps outside, trees inside.
	for i in 40:
		var a := TAU * (i + 0.5) / 40.0
		if absf(sin(a)) * RING < 15.0 and cos(a) > 0.0: continue
		if i % 2 == 0 and not _on_road(pt(RING + 7.0, a), 1.6):
			_stand(RING + HALF + 0.8, a, inward(a))
			k.lamp(Vector3.ZERO, 1.7, 0.0, true, 5.8)
		elif i % 2 and not _gate(a, 1.0):
			_stand(RING - HALF - 1.0, a, 0.0)
			k.tree(Vector3.ZERO, k.rng.randf_range(0.8, 1.0), Color(0.24, 0.40, 0.22))
	k.at(0, 0, 0)

# Whether this way out from the middle is one of the gates through the inner crescent.
func _gate(a: float, spare := 0.0) -> bool:
	var d := rad_to_deg(wrapf(a, -PI, PI))
	for c: Array in CRESCENTS:
		for turn in [0.0, -360.0, 360.0]:
			if d + turn > c[0] + spare and d + turn < c[1] - spare: return false
	return true

# ------------------------------------------------------------------ the promenade

func _promenade() -> void:
	# A band of dark stone, the phases of the moon set in it, eight round the basin.
	_band(66.0, 66.5, -PI, PI, 0.012, Kit.TILES, NIGHT, 96)
	_band(56.2, 56.6, -PI, PI, 0.012, Kit.TILES, NIGHT, 96)
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var p := at3(61.3, a)
		k.drum("paint", p + Vector3.UP * 0.010, 3.3, 3.3, 0.012, NIGHT * 0.8, false, 32)
		k.drum("paint", p + Vector3.UP * 0.022, 2.9, 2.9, 0.010, MOON * 0.85, false, 32)
		if i != 4:      # the shadow, further on each time
			var off := (i - 4) * 1.45
			for q in 14:      # laid in strips, so that it stops at the moon's edge
				var z := -2.8 + 5.6 * (q + 0.5) / 14.0
				var half := sqrt(maxf(0.0, 8.41 - z * z))
				var lo := maxf(-half, off - half)
				var hi := minf(half, off + half)
				if hi > lo: k.box("paint", p + Vector3((lo + hi) * 0.5, 0.036, z), Vector3(hi - lo, 0.008, 0.41), NIGHT * 0.8, false)
	k.at(0, 0, 0)
	# Lamps like small moons at the water, trees in rings behind them.
	for i in 24:
		var a := TAU * (i + 0.5) / 24.0
		if absf(sin(a)) * 56.0 < 12.0 and cos(a) > 0.0: continue
		var p := at3(55.4, a, 0.0)
		k.drum("metal", p, 0.2, 0.12, 0.6, NIGHT, false, 8)
		k.tube("metal", p, p + Vector3.UP * 3.6, 0.07, NIGHT, true, 7)
		k.drum("glow", p + Vector3.UP * 3.6, 0.22, 0.42, 0.28, Color(GLOW.r, GLOW.g, GLOW.b, 1.3), false, 12)
		k.drum("glow", p + Vector3.UP * 3.88, 0.42, 0.22, 0.28, Color(GLOW.r, GLOW.g, GLOW.b, 1.3), false, 12)
		k.pool(p, true, 7.0)
	# Curved gardens, wherever nobody needs to pass.
	var beds := 0
	for i in 20:
		var a := TAU * (i + 0.5) / 20.0
		var wide := deg_to_rad(6.6)
		var open := true
		for r in [70.0, 81.0]:
			for q in [-1.0, 0.0, 1.0]: open = open and not _busy(at3(r, a + wide * q), 1.2)
		for start: Vector3 in Plan.STARTS: open = open and start.distance_to(at3(75.5, a)) > 12.0
		if not open: continue
		beds += 1
		k.at(0, 0, 0)
		_band(70.0, 81.0, a - wide, a + wide, 0.02, Kit.GRASS, Color(0.25, 0.43, 0.20), 3)
		for q in 5:
			var b := a + wide * (q - 2.0) / 2.5
			for r in [70.0, 81.0]:
				_stand(r, b, outward(b), 0.0)
				k.box("concrete", Vector3(0, 0.2, 0), Vector3(wide * 0.8 * r / 2.0 + 0.1, 0.4, 0.4), IVORY * 0.9)
			for j in 4:
				var f := at3(71.0 + k.rng.randf_range(0.0, 1.6), b + k.rng.randf_range(-0.02, 0.02), 0.26)
				k.at(0, 0, 0)
				k.box("leaf", f, Vector3(0.6, 0.5, 0.6), Places.LEAF * k.rng.randf_range(0.8, 1.3), false)
				k.box("leaf", f + Vector3.UP * 0.3, Vector3(0.28, 0.2, 0.28), Places.FLOWERS[(beds + q) % 4], false)
		for side in [-1.0, 1.0]:
			k.at(0, 0, 0)
			k.box("concrete", at3(75.5, a + wide * side, 0.2), Vector3(0.4, 0.4, 11.2), IVORY * 0.9, true, Vector3(0, outward(a + wide * side), 0))
		for q in 3:
			var p := at3([74.0, 78.6, 75.4][q], a + wide * (q - 1.0) * 0.62, 0.0)
			k.tree(p, k.rng.randf_range(1.2, 1.7), [Color(0.22, 0.42, 0.20), Color(0.60, 0.34, 0.46), Color(0.30, 0.46, 0.30)][(q + beds) % 3])
		for r in [68.9, 82.1]:
			_stand(r, a, inward(a) if r < 75.0 else outward(a))
			k.seat(Vector3(0, 0, 0), 0.0, beds % 3)
		k.keep(at3(75.5, a), 5.2)
	count["gardens"] = beds
	for i in 28:
		var a := TAU * i / 28.0 + 0.06
		var p := at3(71.0 if i % 2 else 78.5, a, 0.03)
		if _busy(p, 4.4) or not k.clear(p, 2.2): continue
		k.at(p.x, p.y, p.z, inward(a))
		if i % 4 == 3: k.planter(-2.4, 2.4, -0.9, 0.9)
		else:
			k.drum("concrete", Vector3.ZERO, 1.7, 1.6, 0.45, IVORY * 0.9, true, 16)
			k.tree(Vector3(0, 0.4, 0), k.rng.randf_range(1.25, 1.6), [Color(0.22, 0.42, 0.20), Color(0.58, 0.34, 0.46), Color(0.30, 0.44, 0.34)][i % 3])
			for q in 3:
				var b := TAU * q / 3.0
				if k.rng.randf() < 0.45: k.sitter(Vector3(cos(b) * 1.45, 0.45, sin(b) * 1.45), atan2(-cos(b), -sin(b)), 0.45, 0.2)
	k.at(0, 0, 0)
	for hole: Rect2 in Lines.DEEP_HOLES:
		if AREA.intersects(hole): k.note(AABB(Vector3(hole.position.x - 5.0, 0, hole.position.y - 2.4), Vector3(hole.size.x + 10.0, 1.0, hole.size.y + 4.8)))
	for p: Vector3 in Plan.STARTS: k.keep(p, 4.0)
	# What people have brought there.
	var kinds := ["tables", "cart", "tables", "stall", "sculpture", "busker", "tables", "jets", "truck", "chess", "tables", "easel", "kiosk", "stall", "balloons", "pigeons", "tables", "show", "books", "flowers", "picnic", "cart"]
	var made := 0
	for i in 96:
		var a := TAU * i / 96.0 + 0.03
		var p := at3([68.4, 76.0, 83.4, 66.0][i % 4], a, 0.03)
		if _busy(p, 3.6) or not k.clear(p, 2.4): continue
		k.at(p.x, p.y, p.z, inward(a))
		Life._make(k, kinds[made % kinds.size()])
		k.keep(p, 1.6)
		made += 1
	for i in 18:
		var a := TAU * (i + 0.25) / 18.0
		if absf(sin(a)) * 57.0 < 13.0 and cos(a) > 0.0 or absf(cos(a)) * 57.0 < 5.0 or absf(sin(a)) * 57.0 < 5.0: continue
		var p := at3(57.4, a, 0.03)
		k.at(p.x, p.y, p.z, inward(a))
		k.seat(Vector3.ZERO, 0.0, i % 3)
	k.at(0, 0, 0)
	for i in 14:
		var a := TAU * i / 14.0 + 0.2
		var b := a + 0.42
		if (_busy(at3(64.0, a), 2.0) or _busy(at3(64.0, b), 2.0)): continue
		Places.stroller(k, at3(64.0 if i % 2 else 68.6, a, 0.03), at3(64.0 if i % 2 else 68.6, b, 0.03))
	count["promenade"] = made

# Kept free on the promenade: the channel, the ways straight through to the bridges, the station mouths.
func _busy(p: Vector3, r: float) -> bool:
	var o := Vector2(p.x, p.z) - C
	if o.x > 0.0 and absf(o.y) < CHANNEL + r - 0.5: return true
	if absf(o.x) < 4.0 + r and absf(o.y) > 50.0 or absf(o.y) < 4.0 + r and o.x < 0.0: return true
	if o.x > 0.0 and absf(o.x - 72.0) < 3.0 + r and absf(o.y) < 18.0 + r: return true
	for hole: Rect2 in Lines.DEEP_HOLES:
		if hole.grow(r + 1.0).grow_individual(5.0, 0, 5.0, 0).has_point(Vector2(p.x, p.z)): return true
	return false

# ------------------------------------------------------------------ curved terraces

# One house of a terrace: four walls, a floor on top, solid. Fronts at both radii.
func _wedge(r0: float, r1: float, a0: float, a1: float, y: float, high: float, styles: Array, col: Color, roof := NIGHT) -> void:
	k.at(0, 0, 0)
	k.indoors = true
	k.front(at3(r0, a0, y), at3(r0, a1, y), high, styles[0], col)
	k.front(at3(r1, a1, y), at3(r1, a0, y), high, styles[1], col)
	k.front(at3(r0, a1, y), at3(r1, a1, y), high, styles[2], col)
	k.front(at3(r1, a0, y), at3(r0, a0, y), high, styles[2], col)
	k.indoors = false
	var poly := sector(r0, r1, a0, a1)
	_draw(poly.duplicate(), y + high, Kit.SLAB, roof)
	_prism(poly, y, y + high)

# A room to walk into behind a front at the frame's z = 0, `half` wide each side and `deep` back.
func _room(half: float, deep: float, n: int, ink: Color) -> void:
	var kind: String = Rooms.KINDS[posmod(n * 7 + 3, Rooms.KINDS.size())]
	var pane := (half - 2.2) * 0.5
	var walls: Color = Rooms.LOOK[kind][0]
	k.hall(-half, half, -deep, 0, 4.35, [["s", 0.0, 1.0, 2.7], ["s", -1.3 - pane, pane, 3.0], ["s", 1.3 + pane, pane, 3.0]], Kit.PLAIN, IVORY * 0.92, Kit.PLAIN, walls)
	for side in [-1.0, 1.0]:
		var x: float = side * (1.3 + pane)
		k.box("concrete", Vector3(x, 0.3, -0.2), Vector3(pane * 2.0, 0.6, 0.44), ink * 0.8)
		k.box("glass", Vector3(x, 1.8, -0.2), Vector3(pane * 2.0, 2.4, 0.06), Color(0.6, 0.72, 0.74))
		for i in 3: k.box("paint", Vector3(x - pane + i * pane, 1.8, -0.18), Vector3(0.09, 2.4, 0.12), GOLD * 0.6, false)
	k.box("paint", Vector3(0, 3.62, 0.12), Vector3(half * 2.0, 0.85, 0.24), ink, false)
	var name: String = Rooms.NAMES[kind][n % 3]
	k.words(name, Vector3(0, 3.62, 0.26), 0, minf(0.6, half * 1.7 / (name.length() * 0.62)), GLOW)
	k.lit(Vector3(0, 4.08, 0.26), Vector3(half * 1.9, 0.07, 0.1), GLOW, 1.0)
	k.doors.append(k.frame * Vector3(0, 0, 1.4))
	k.floor_(-half + 0.4, half - 0.4, -deep + 0.4, 0.0, Kit.TILES if kind not in ["bar", "books", "records", "ramen"] else Kit.SLAB, Rooms.LOOK[kind][1], 0.02)
	k.light(Vector3(0, 4.0, -deep * 0.5), Vector3(0, 0, -deep * 0.5), 13.0, 8.0, Color(1.0, 0.86, 0.68) if kind != "arcade" else Color(0.8, 0.5, 1.0), 72.0)
	Rooms._room(k, kind, -half + 0.5, half - 0.5, -deep + 0.5, -0.6)
	count["rooms"] = int(count.get("rooms", 0)) + 1

func _inner() -> void:
	var n := 0
	for c: Array in CRESCENTS:
		var from := deg_to_rad(c[0])
		var to := deg_to_rad(c[1])
		for i in int(c[2]):
			n += 1
			var a0 := lerpf(from, to, float(i) / c[2])
			var a1 := lerpf(from, to, (i + 1.0) / c[2])
			var a := (a0 + a1) * 0.5
			var half := SHOPFRONT * tan((a1 - a0) * 0.5)
			var col: Color = PALETTE[(n * 3) % 7]
			k.rng.seed = 5200 + n * 17
			_band(ARCADE - 0.4, SHOPFRONT, a0, a1, 0.018, Kit.TILES, Color(0.66, 0.62, 0.56), 2)
			# Under the arcade: every other front is a room you can walk into.
			var room := n % 2 == 0
			if room: _wedge(SHOPFRONT + 13.0, BACK, a0, a1, 0.0, 4.6, [Kit.PLAIN, Kit.SHOP if n % 4 else Kit.FLATS, Kit.PLAIN], col * 0.9)
			else: _wedge(SHOPFRONT, BACK, a0, a1, 0.0, 4.6, [Kit.PLAIN, Kit.FLATS, Kit.PLAIN], col * 0.9)
			var face := SHOPFRONT * cos((a1 - a0) * 0.5)      # a front is a chord
			_stand(face, a, inward(a))
			if room:
				_room(half - 0.12, 12.4, n, [NIGHT, TEAL * 0.6, ROSE * 0.6][n / 2 % 3])
				for side in [-1.0, 1.0]: k.box("concrete", Vector3(side * (half + 0.05), 2.2, -6.4), Vector3(0.3, 4.4, 12.6), col * 0.9)
			else:
				k.shop(-half + 0.5, half - 0.5, 0.02, NAMES[(n * 5) % NAMES.size()], NEONS[n % 5], 0.0, false)
				k.lit(Vector3(0, 4.35, 0.6), Vector3(half * 1.6, 0.06, 0.1), GLOW, 0.9)
			# Three floors over it, out to the columns. The front's height is three storeys of its style.
			_wedge(ARCADE, BACK, a0, a1, 4.6, ROOF - 4.6, [[Kit.FLATS, Kit.BALCONY, Kit.FLATS][n % 3], Kit.FLATS, Kit.FLATS if i == 0 or i == int(c[2]) - 1 else Kit.PLAIN], col, Color(0.42, 0.42, 0.46))
			var lid: Array = []
			var low := sector(ARCADE, SHOPFRONT + 0.4, a0, a1)
			lid.append([Vector3(low[0].x, 4.58, low[0].y), Vector3(low[1].x, 4.58, low[1].y), Vector3(low[2].x, 4.58, low[2].y), Vector3(low[3].x, 4.58, low[3].y)])
			_tris("paint", lid, IVORY * 0.8, at3(89.0, a, 6.0))
			# Columns and shallow arches between them.
			_stand(ARCADE * cos((a1 - a0) * 0.5), a, inward(a), 0.0)
			var wide := ARCADE * tan((a1 - a0) * 0.5)
			for q in 4:
				var x := lerpf(-wide, wide, q / 4.0)
				k.drum("concrete", Vector3(x, 0.03, -0.35), 0.40, 0.32, 3.4, IVORY, true, 10)
				k.box("concrete", Vector3(x, 3.5, -0.35), Vector3(0.95, 0.3, 0.8), IVORY, false)
				var step := wide * 0.5
				for s in 6:
					var t0 := s / 6.0
					var x0 := x + step * t0
					var h := 0.95 * (1.0 - sin(PI * (s + 0.5) / 6.0)) + 0.12
					k.box("concrete", Vector3(x0 + step / 12.0, 4.6 - h * 0.5, -0.35), Vector3(step / 6.0 + 0.02, h, 0.6), IVORY, false)
				if q % 2: k.lit(Vector3(x + step * 0.5, 3.9, -1.9), Vector3(0.4, 0.4, 0.4), GLOW, 1.2)
			k.cornice(-wide, wide, 0.0, 4.75, IVORY, 0.7)
			k.cornice(-wide, wide, 0.0, ROOF - 0.1, IVORY, 0.8)
			k.box("concrete", Vector3(0, ROOF + 0.45, -0.1), Vector3(wide * 2.0 + 0.1, 1.0, 0.35), IVORY)
			for q in 3: k.lit(Vector3(lerpf(-wide, wide, (q + 0.5) / 3.0), ROOF + 1.02, -0.1), Vector3(wide * 0.5, 0.06, 0.12), Color(0.55, 0.72, 1.0), 1.0)
			if n % 3 == 1: k.blade(DOWN[n % DOWN.size()], -wide + 0.4, 0.0, 5.6, 7.6, NEONS[(n + 2) % 5])
			_stand(BACK * cos((a1 - a0) * 0.5), a, outward(a), 0.0)
			var rear := BACK * tan((a1 - a0) * 0.5)
			k.box("concrete", Vector3(0, ROOF + 0.45, -0.2), Vector3(rear * 2.0 + 0.1, 1.0, 0.35), IVORY)
			k.cornice(-rear, rear, 0.0, 4.7, IVORY, 0.5)
			if not room or n % 4 == 0:
				k.box("paint", Vector3(-rear * 0.4, 1.2, 0.05), Vector3(1.4, 2.4, 0.12), NIGHT, false)
				k.lit(Vector3(-rear * 0.4, 2.7, 0.3), Vector3(0.4, 0.2, 0.3), GLOW, 1.2)
			_roof(n, a, a1 - a0, i == int(c[2]) / 2, col)
		_ends(from, to)
	for s: Array in STAIRS: _stair(deg_to_rad(s[0]), s[1])
	# Over the gates and the channel, so the roof is one walk all the way round.
	for g: Array in [[-101.0, -83.0, -1.0], [-181.7, -166.7, 0.0], [83.0, 101.0, 1.0], [-11.5, 11.5, 0.0]]:
		var a0 := deg_to_rad(g[0])
		var a1 := deg_to_rad(g[1])
		var off := 6.2 / WALK_R
		if g[2] < 0.0: a0 += off
		if g[2] > 0.0: a1 -= off
		_span(at3(WALK_R, a0, ROOF), at3(WALK_R, a1, ROOF), rad_to_deg(a1 - a0) > 20.0)
	k.at(0, 0, 0)

# The end walls of a crescent's roof, open where the bridge lands.
func _ends(from: float, to: float) -> void:
	k.at(0, 0, 0)
	for a in [from, to]: _rail(pt(94.6, a), pt(BACK - 0.3, a), ROOF, IVORY * 0.7)

func _span(a: Vector3, b: Vector3, long_: bool) -> void:
	var mid := (a + b) * 0.5
	var long := a.distance_to(b) + 1.0
	k.at(mid.x, mid.y, mid.z, atan2(b.x - a.x, b.z - a.z))
	k.box("concrete", Vector3(0, -0.2, 0), Vector3(4.2, 0.4, long), IVORY)
	k.box("paint", Vector3(0, 0.012, 0), Vector3(3.6, 0.02, long), Kit.WOOD * 0.9, false)
	var n := int(long / 2.2)
	for side in [-1.0, 1.0]:
		k._solid_box(Vector3(side * 2.0, 0.55, 0), Vector3(0.12, 1.1, long))
		k.tube("metal", Vector3(side * 2.0, 1.1, -long * 0.5), Vector3(side * 2.0, 1.1, long * 0.5), 0.06, NIGHT, false, 6)
		for i in n + 1:
			var z := lerpf(-long * 0.5, long * 0.5, float(i) / n)
			k.tube("metal", Vector3(side * 2.0, 0, z), Vector3(side * 2.0, 1.1, z), 0.04, NIGHT, false, 4)
			if i == n: continue
			var y0 := -0.4 - (1.6 if not long_ else 2.6) * (1.0 - sin(PI * i / n))      # a bow of iron under it
			var y1 := -0.4 - (1.6 if not long_ else 2.6) * (1.0 - sin(PI * (i + 1) / n))
			var z1 := lerpf(-long * 0.5, long * 0.5, (i + 1.0) / n)
			k.tube("metal", Vector3(side * 1.8, y0, z), Vector3(side * 1.8, y1, z1), 0.14, NIGHT, false, 6)
			k.tube("metal", Vector3(side * 1.8, y0, z), Vector3(side * 1.8, -0.3, z), 0.05, NIGHT, false, 4)
			if i % 2 == 0: k.lit(Vector3(side * 2.02, -0.2, z), Vector3(0.1, 0.16, 0.5), GLOW, 1.3)
	k.at(0, 0, 0)

func _stair(a: float, s: float) -> void:
	_stand(0.0, 0.0, outward(a), 0.0)      # z is now the way out from the middle, x along the ring
	Lines.stair(k, Vector3(s * 4.6, 0.03, 94.4), Vector3(s * 4.6, 7.5, 109.0), 2.7, IVORY * 0.9)
	k.box("concrete", Vector3(s * 3.1, 7.3, 110.4), Vector3(6.0, 0.4, 3.0), IVORY)
	Lines.stair(k, Vector3(s * 1.6, 7.5, 109.0), Vector3(s * 1.6, ROOF, 94.4), 2.7, IVORY * 0.9)
	k.box("concrete", Vector3(s * 3.1, ROOF - 0.2, 91.0), Vector3(6.4, 0.4, 7.2), IVORY)
	for p: Array in [[5.9, 87.9], [5.9, 93.9], [5.9, 111.4], [0.6, 111.4]]: k.box("concrete", Vector3(s * p[0], (ROOF if p[1] < 100.0 else 7.3) * 0.5 - 0.2, p[1]), Vector3(0.5, (ROOF if p[1] < 100.0 else 7.3) - 0.4, 0.5), IVORY)
	k.box("concrete", Vector3(s * 3.1, 8.05, 111.8), Vector3(6.0, 1.1, 0.2), IVORY)
	k.box("concrete", Vector3(s * 6.1, 8.05, 110.4), Vector3(0.2, 1.1, 3.0), IVORY)
	k.box("concrete", Vector3(s * 4.7, ROOF + 0.55, 94.5), Vector3(3.2, 1.1, 0.2), IVORY)
	k.box("concrete", Vector3(s * 3.1, ROOF + 0.55, 87.5), Vector3(6.4, 1.1, 0.2), IVORY)
	k.board("UP TO THE ROOF", Vector3(s * 4.6, 3.4, 93.9), PI, 0.42, GLOW, NIGHT, 4.4)
	k.lamp(Vector3(s * 6.6, 0.03, 93.0), 0.5, 0.0, true, 4.2)
	k.at(0, 0, 0)

# The roof walk: an open way along the inner edge, and something different on each house behind it.
func _roof(n: int, a: float, wide: float, middle: bool, col: Color) -> void:
	_stand(100.0, a, inward(a), ROOF + 0.01)
	var hx := 100.0 * tan(wide * 0.5) - 0.8
	if middle:      # an observatory, over the middle of each crescent
		k.at(0, 0, 0)
		_wedge(97.5, BACK - 0.6, a - wide * 0.42, a + wide * 0.42, ROOF, 6.8, [Kit.GLASS, Kit.FLATS, Kit.PLAIN], IVORY, NIGHT)
		_stand(104.6, a, inward(a), ROOF + 6.8)
		k.drum("concrete", Vector3.ZERO, 6.4, 6.2, 1.8, IVORY, true, 24)
		Places.dome(k, Vector3(0, 1.8, 0), 5.8, NIGHT.lerp(TEAL, 0.4), 24)
		for i in 24: k.lit(Vector3(cos(TAU * i / 24.0) * 6.35, 1.2, sin(TAU * i / 24.0) * 6.35), Vector3(0.3, 0.5, 0.3), GLOW, 1.1)
		k.box("paint", Vector3(0, 5.6, 4.6), Vector3(1.6, 5.2, 2.6), Color(0.04, 0.05, 0.08), false, Vector3(-0.7, 0, 0))
		k.tube("metal", Vector3(0, 4.2, 2.4), Vector3(0, 8.8, 7.2), 0.75, IVORY, false, 14)
		return
	match n % 4:
		0:      # tables under strings of bulbs
			for x in [-hx, hx]:
				for z in [-9.0, 6.0]: k.tube("metal", Vector3(x, 0, z), Vector3(x, 3.4, z), 0.05, NIGHT, true, 5)
			Places.bulbs(k, Vector3(-hx, 3.4, -9.0), Vector3(hx, 3.4, 6.0), 0.7)
			Places.bulbs(k, Vector3(hx, 3.4, -9.0), Vector3(-hx, 3.4, 6.0), 0.7)
			for i in 4: Places.parasol(k, -hx * 0.55 + (i % 2) * hx * 1.1, -5.0 + (i / 2) * 6.0, [ROSE, TEAL, MIST, SAND][i])
		1:      # a garden
			for i in 3:
				k.planter(-hx + 0.6, hx - 0.6, -9.2 + i * 4.6, -7.8 + i * 4.6)
				if i < 2: k.seat(Vector3(0, 0, -6.2 + i * 4.6), 0.0, i)
			k.tree(Vector3(-hx * 0.6, 0.0, 4.4), 0.9, Color(0.58, 0.34, 0.46))
			k.tree(Vector3(hx * 0.6, 0.0, 4.4), 0.9, Color(0.24, 0.42, 0.24))
		2:      # telescopes, and chairs to wait for a clear night
			for x in [-hx * 0.5, hx * 0.5]:
				k.drum("concrete", Vector3(x, 0, 2.0), 1.6, 1.5, 0.3, IVORY, true, 16)
				for i in 3: k.tube("metal", Vector3(x + cos(TAU * i / 3.0) * 0.7, 0.3, 2.0 + sin(TAU * i / 3.0) * 0.7), Vector3(x, 1.5, 2.0), 0.04, NIGHT, false, 5)
				k.tube("paint", Vector3(x, 1.3, 1.3), Vector3(x, 2.4, 3.0), 0.15, GOLD * 0.7, false, 10)
			for i in 4: k.box("paint", Vector3(-hx * 0.75 + i * hx * 0.5, 0.45, -3.0), Vector3(0.7, 0.05, 1.5), PALETTE[(n + i) % 7], false, Vector3(0.35, 0, 0))
			k.person("idle", Vector3(-hx * 0.5, 0.31, 0.7), 0.0)
			k.roof_gear(-hx, hx, -11.0, -5.0, 0.0, false)
		3:      # a small pool among the tiles
			k.box("concrete", Vector3(0, 0.3, -3.0), Vector3(hx * 1.5, 0.6, 7.4), IVORY)
			k.lit(Vector3(0, 0.6, -3.0), Vector3(hx * 1.5 - 1.0, 0.05, 6.4), Color(0.20, 0.62, 0.78), 0.45)
			for i in 3: k.box("paint", Vector3(-hx * 0.5 + i * hx * 0.5, 0.36, 3.4), Vector3(0.7, 0.12, 1.8), IVORY, false, Vector3(-0.08, 0, 0))

# ------------------------------------------------------------------ the outer crescent

func _outer() -> void:
	var cuts: Array = [[0.0, 17.5]]
	for ray: Array in RAYS: cuts.append([(ray[1][0] - C).angle(), HALF + WALK + 0.8])
	cuts.sort_custom(func(a, b): return a[0] < b[0])
	var n := 0
	for i in cuts.size():
		var c: Array = cuts[i]
		var d: Array = cuts[(i + 1) % cuts.size()]
		var from: float = c[0] + asin(c[1] / OUTER)
		var to: float = d[0] - asin(d[1] / OUTER) + (TAU if i == cuts.size() - 1 else 0.0)
		var many := maxi(1, roundi((to - from) * OUTER / 15.5))
		for j in many:
			n += 1
			_house(lerpf(from, to, float(j) / many), lerpf(from, to, (j + 1.0) / many), n, j == 0 or j == many - 1)
	count["outer"] = n

func _house(a0: float, a1: float, n: int, corner: bool) -> void:
	var a := (a0 + a1) * 0.5
	var col: Color = PALETTE[(n * 5 + n / 7) % 7]
	var style: int = FLOORS[(n * 2) % 5]
	var floors := 3 + (n * 5) % 4 + (2 if corner else 0)
	var up := floors * float(Kit.STOREY[style])
	var high := 4.5 + up
	var depth := OUTER + 13.0
	k.rng.seed = 6400 + n * 23
	_claim(sector(OUTER - 1.0, REAR + 0.5, a0, a1))
	var room := n % 3 == 0
	_wedge(depth if room else OUTER, REAR, a0, a1, 0.0, 4.5, [Kit.PLAIN, Kit.FLATS, Kit.PLAIN], col * 0.9)
	_wedge(OUTER, REAR, a0, a1, 4.5, up, [style, Kit.FLATS, Kit.PLAIN if not corner else style], col)
	var half := OUTER * tan((a1 - a0) * 0.5)
	_stand(OUTER * cos((a1 - a0) * 0.5), a, inward(a))
	if room:
		_room(half - 0.12, 12.4, n + 11, [NIGHT, TEAL * 0.6, ROSE * 0.6, Color(0.24, 0.16, 0.30)][n / 3 % 4])
		for side in [-1.0, 1.0]: k.box("concrete", Vector3(side * (half + 0.05), 2.2, -6.4), Vector3(0.3, 4.4, 12.6), col * 0.9)
	else: k.shop(-half + 0.4, half - 0.4, 0.02, NAMES[(n * 7 + 3) % NAMES.size()], NEONS[(n * 2) % 5])
	k.at(k.frame.origin.x, 0.0, k.frame.origin.z, inward(a))
	_dress(half, 0.0, -19.0, high, n, col, style)

# What turns a wall of windows into this quarter's: fins of pale stone, a stepped crown, a lit eyebrow over the door.
func _dress(half: float, face: float, back: float, high: float, n: int, col: Color, style: int) -> void:
	k.cornice(-half, half, face, 4.65, IVORY, 0.8)
	k.cornice(-half, half, face, high - 0.05, IVORY, 0.7)
	k.box("concrete", Vector3(0, high + 0.4, face - 0.1), Vector3(half * 2.0 - 0.1, 0.9, 0.35), IVORY)
	k.box("concrete", Vector3(0, high + 0.4, back + 0.3), Vector3(half * 2.0, 0.9, 0.35), col * 0.9)
	for side in [-1.0, 1.0]: k.box("concrete", Vector3(side * (half - 0.18), high + 0.4, (face + back) * 0.5), Vector3(0.35, 0.9, face - back), col * 0.9)
	match n % 4:
		0:      # a stepped crown over three fins
			for i in 3:
				var x := (i - 1) * 1.5
				k.box("concrete", Vector3(x, (4.6 + high + 3.0 - absf(x)) * 0.5, face + 0.22), Vector3(0.42, high - 1.6 - absf(x), 0.5), IVORY, false)
				k.lit(Vector3(x, high - 1.0, face + 0.49), Vector3(0.10, 5.0, 0.04), NEONS[n % 5], 0.9)
			for i in 3: k.box("concrete", Vector3(0, high + 0.8 + i * 0.7, face - 0.3), Vector3(5.4 - i * 1.5, 0.75, 0.8), IVORY * (1.0 - i * 0.04), false)
		1:      # portholes under the roof, and a flag
			for i in 5:
				var p := Vector3(lerpf(-half, half, (i + 0.5) / 5.0), high - 0.95, face + 0.06)
				k._round("paint", k.frame * p, k.frame * (p + Vector3(0, 0, 0.12)), 0.55, 0.50, IVORY * 0.9, 14, GLOW * 0.8)
			k.tube("metal", Vector3(0, high, face - 1.0), Vector3(0, high + 6.0, face - 1.0), 0.06, NIGHT, false, 5)
			k.box("paint", Vector3(1.1, high + 5.2, face - 1.0), Vector3(2.1, 1.3, 0.04), PALETTE[(n + 3) % 7], false)
		2: k.blade(DOWN[(n / 4) % DOWN.size()], -half + 0.7, face, 5.4, minf(high - 6.4, 8.0), NEONS[(n + 1) % 5])
		3:      # half a moon on the skyline
			for i in 8:
				var b0 := PI * i / 8.0
				var b1 := PI * (i + 1) / 8.0
				k.tube("glow", Vector3(cos(b0) * 2.6, high + 0.9 + sin(b0) * 2.6, face - 0.2), Vector3(cos(b1) * 2.6, high + 0.9 + sin(b1) * 2.6, face - 0.2), 0.09, Color(GLOW.r, GLOW.g, GLOW.b, 1.3), false, 5)
			k.box("concrete", Vector3(0, high + 1.5, face - 0.5), Vector3(3.8, 1.4, 0.4), IVORY, false)
	if half > 4.0: k.roof_gear(-half + 1.0, half - 1.0, back + 1.0, face - 2.4, high, n % 2 == 0)

# ------------------------------------------------------------------ everything beyond

func _free(poly: PackedVector2Array) -> bool:
	var box := Rect2(poly[0], Vector2.ZERO)
	for p in poly: box = box.expand(p)
	if box.position.x < AREA.position.x + 5.0 or box.end.x > AREA.end.x - 6.0 or box.position.y < AREA.position.y + 5.0 or box.end.y > AREA.end.y - 0.5: return false
	for t: Array in taken:
		if t[1].intersects(box) and not Geometry2D.intersect_polygons(t[0], poly).is_empty(): return false
	return true

static func _lot(front: Vector2, facing: float, w: float, d: float) -> PackedVector2Array:
	# `front` is the middle of its front edge; facing is a yaw.
	var out := Vector2(sin(facing), cos(facing))
	var right := Vector2(out.y, -out.x)
	return PackedVector2Array([front - right * w * 0.5, front + right * w * 0.5, front + right * w * 0.5 - out * d, front - right * w * 0.5 - out * d])

func _blocks() -> void:
	_claim(PackedVector2Array([pt(0, 0) + Vector2(50, -17.6), Vector2(AREA.end.x + 5.0, C.y - 17.6), Vector2(AREA.end.x + 5.0, C.y + 17.6), pt(0, 0) + Vector2(50, 17.6)]))
	var n := 0
	# The picture palace, on the corner of Moon Gate; the winter garden, off Low Lantern Way.
	for big: Array in [["palace", Vector2(-765.6, -164.0), -PI / 2, 40.0, 36.0], ["garden", Vector2(-618.0, 176.0), 0.0, 44.0, 34.0]]:
		for go in 60:
			var off := Vector2((go % 8) * 5.0, (go / 8) * -4.0) if big[0] == "garden" else Vector2(0, (go % 12) * 2.0)
			for m in [1.0, -1.0]:
				var poly := _lot(big[1] + Vector2(off.x * m, off.y), big[2], big[3], big[4])
				if count.has(big[0]) or not _free(poly): continue
				_claim(poly)
				count[big[0]] = 1
				var mid := (poly[0] + poly[2]) * 0.5
				k.at(mid.x, 0.03, mid.y, big[2])
				k.rng.seed = 88
				if big[0] == "palace": _palace(big[3], big[4])
				else: _garden(big[3], big[4])
	# Houses along the rays, along South Street, the canal, the channel, and the lane behind North Avenue.
	var rows: Array = []
	for ray: Array in RAYS:
		var d: Vector2 = (ray[1][1] - ray[1][0]).normalized()
		var o := Vector2(-d.y, d.x)
		var long: float = ray[1][0].distance_to(ray[1][1])
		for side in [-1.0, 1.0]: rows.append([ray[1][0] + d * 32.0 + o * side * (HALF + WALK + 0.5), d, long - 32.0, atan2(-o.x * side, -o.y * side)])
	rows.append([Vector2(AREA.position.x + 6.0, AREA.end.y - 0.6), Vector2.RIGHT, AREA.size.x - 12.0, 0.0])
	rows.append([Vector2(AREA.position.x + 6.0, AREA.position.y + 6.5), Vector2.RIGHT, AREA.size.x - 12.0, PI])
	rows.append([Vector2(AREA.end.x - 6.6, AREA.position.y + 6.0), Vector2.DOWN, AREA.size.y - 12.0, PI / 2])
	rows.append([Vector2(AREA.position.x + 5.6, AREA.position.y + 6.0), Vector2.DOWN, AREA.size.y - 12.0, -PI / 2])
	for side in [-1.0, 1.0]: rows.append([Vector2(C.x + REAR + 1.0, C.y + side * 17.8), Vector2.RIGHT, AREA.end.x - C.x - REAR - 7.0, PI if side > 0.0 else 0.0])
	for row: Array in rows:
		var u := 0.0
		while u < row[2] - 8.0:
			var kind: String = ["deco", "venue", "deco", "deco", "red_brick", "deco", "mansion", "venue"][n % 8]
			var done := false
			for size: Vector2 in [Vector2(17, 18), Vector2(14, 16), Vector2(11, 13), Vector2(9.5, 10)]:
				if kind == "venue" and size.x < 12.0 or kind in ["mansion", "red_brick"] and size.x < 14.0: kind = "deco"
				if u + size.x > row[2]: continue
				var poly := _lot(row[0] + row[1] * (u + size.x * 0.5), row[3], size.x, size.y)
				if not _free(poly): continue
				_claim(poly)
				n += 1
				var mid := (poly[0] + poly[2]) * 0.5
				k.rng.seed = 9100 + n * 31
				k.at(mid.x, 0.03, mid.y, row[3])
				if kind == "deco": _deco(size.x - 0.3, size.y, n)
				else: load("res://metro/fabric.gd").put(k, kind, size.x - 0.3, size.y, n)
				u += size.x
				done = true
				break
			if not done: u += 2.0
	count["lots"] = n
	_yards()

func _deco(w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var face := d * 0.5 - 0.5
	var style: int = FLOORS[(n * 3 + 1) % 5]
	var col: Color = PALETTE[(n * 4 + n / 5) % 7]
	var up := (2 + (n * 7) % 5) * float(Kit.STOREY[style])
	k.mass(-hx, hx, -d * 0.5, face, 0, 4.5, [Kit.PLAIN, Kit.FLATS, Kit.FLATS, Kit.FLATS], col * 0.88)
	k.mass(-hx, hx, -d * 0.5, face, 4.5, up, [style, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], col, NIGHT)
	k.shop(-hx + 0.3, hx - 0.3, face, NAMES[(n * 11 + 5) % NAMES.size()], NEONS[n % 5])
	_dress(hx, face, -d * 0.5, 4.5 + up, n, col, style)

# The Crescent, a picture palace: a fan of stone over the canopy, a foyer to walk into.
func _palace(w: float, d: float) -> void:
	var face := d * 0.5 - 3.0
	k.floor_(-w * 0.5, w * 0.5, face, d * 0.5, Kit.TILES, NIGHT.lerp(IVORY, 0.35), 0.01)
	k.hall(-9.0, 9.0, face - 13.0, face, 7.0, [["s", -3.0, 1.1, 2.9], ["s", 3.0, 1.1, 2.9]], Kit.PLAIN, IVORY, Kit.PLAIN, Color(0.36, 0.10, 0.12))
	for side in [-1.0, 1.0]:
		k.mass(minf(side * 9.0, side * w * 0.5), maxf(side * 9.0, side * w * 0.5), -d * 0.5, face, 0, 11.0, [Kit.PLAIN, Kit.RIBBON, Kit.PLAIN, Kit.RIBBON], TEAL)
		k.doors.append(k.frame * Vector3(side * 3.0, 0, face + 1.4))
		for i in 4: k.lit(Vector3(side * (11.0 + i * 2.4), 5.5, face + 0.06), Vector3(0.18, 8.0 - i * 1.4, 0.06), NEONS[i], 1.0)
	k.mass(-9.0, 9.0, -d * 0.5, face - 13.0, 0, 15.0, Kit.PLAIN, TEAL * 0.9)
	k.mass(-9.0, 9.0, face - 13.0, face, 7.0, 8.0, Kit.PLAIN, IVORY)
	for i in 9:
		var x := (i - 4) * 1.9
		var h := 21.0 - absf(i - 4) * 1.7
		k.box("concrete", Vector3(x, 7.0 + (h - 7.0) * 0.5, face + 0.3), Vector3(1.5, h - 7.0, 0.7 + 0.12 * (4 - absi(i - 4))), IVORY * (1.0 - 0.03 * absi(i - 4)), false)
		k.lit(Vector3(x + 0.95, 6.9 + (h - 8.0) * 0.5, face + 0.2), Vector3(0.12, h - 9.0, 0.1), [Color(0.45, 0.75, 1.0), Color(0.62, 0.55, 1.0)][i % 2], 1.1)
	k.box("paint", Vector3(0, 4.6, face + 1.9), Vector3(20.0, 0.9, 3.6), NIGHT)
	k.lit(Vector3(0, 4.12, face + 1.9), Vector3(19.0, 0.05, 3.2), GLOW, 0.8)
	k.words("THE CRESCENT", Vector3(0, 13.2, face + 0.9), 0, 1.5, GLOW)
	k.words("TONIGHT  A TRIP ROUND THE MOON", Vector3(0, 4.6, face + 3.73), 0, 0.62, GLOW)
	k.floor_(-8.6, 8.6, face - 12.6, face, Kit.TILES, Color(0.52, 0.20, 0.20), 0.03)
	k.box("paint", Vector3(0, 0.55, face - 8.6), Vector3(7.0, 1.1, 1.1), Color(0.34, 0.16, 0.10))
	k.lit(Vector3(0, 1.14, face - 8.6), Vector3(7.0, 0.06, 1.15), GOLD, 0.7)
	k.person("idle", Vector3(0, 0.05, face - 10.0), 0.0)
	for i in 3: k.person("idle", Vector3(-2.0 + i * 1.6, 0.05, face - 6.4), PI)
	for i in 4:
		var side := -1.0 if i % 2 else 1.0
		k.box("paint", Vector3(side * 8.5, 2.6, face - 4.0 - (i / 2) * 4.0), Vector3(0.08, 2.6, 1.8), PALETTE[i + 1], false)
		k.lit(Vector3(side * 8.4, 4.1, face - 4.0 - (i / 2) * 4.0), Vector3(0.1, 0.1, 1.8), GLOW, 1.0)
	k.light(Vector3(0, 6.4, face - 6.0), Vector3(0, 0, face - 6.0), 15.0, 9.0, Color(1.0, 0.84, 0.62), 72.0)
	k.roof_gear(-8.0, 8.0, -d * 0.5 + 1.0, face - 14.0, 15.0)

# The winter garden: a glass dome over a pond, in beds of its own.
func _garden(w: float, d: float) -> void:
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, Kit.GRASS, Color(0.24, 0.42, 0.20), 0.008)
	k.floor_(-2.4, 2.4, -d * 0.5, d * 0.5, Kit.TILES, Color(0.64, 0.60, 0.54), 0.014)
	k.floor_(-w * 0.5, w * 0.5, -2.0, 2.0, Kit.TILES, Color(0.64, 0.60, 0.54), 0.016)
	var r := 11.0
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		var b := TAU * (i + 1.5) / 16.0
		var foot := Vector3(cos(a), 0, sin(a)) * r
		var next := Vector3(cos(b), 0, sin(b)) * r
		k.tube("metal", foot, foot + Vector3.UP * 3.4, 0.12, IVORY, true, 6)
		for j in 5:      # the ribs, and panes between them
			var u := j / 5.0 * PI * 0.5
			var v := (j + 1) / 5.0 * PI * 0.5
			var p := foot * cos(u) + Vector3.UP * (3.4 + sin(u) * 8.0)
			var q := foot * cos(v) + Vector3.UP * (3.4 + sin(v) * 8.0)
			k.tube("metal", p, q, 0.08, IVORY, false, 5)
			k.tube("metal", p, next * cos(u) + Vector3.UP * (3.4 + sin(u) * 8.0), 0.05, IVORY, false, 4)
			var s := next * cos(u) + Vector3.UP * (3.4 + sin(u) * 8.0)
			var t := next * cos(v) + Vector3.UP * (3.4 + sin(v) * 8.0)
			_tris("glass", [[k.frame * p, k.frame * s, k.frame * t, k.frame * q]], Color(0.55, 0.75, 0.72), k.frame * Vector3(0, 3, 0))
		if i % 4 != 3:      # four ways in, where the paths cross it
			var mid := (foot + next) * 0.5
			k.box("glass", mid + Vector3.UP * 1.7, Vector3(foot.distance_to(next), 3.4, 0.06), Color(0.55, 0.75, 0.72), true, Vector3(0, atan2(mid.x, mid.z), 0))
	k.drum("concrete", Vector3.ZERO, 3.8, 3.7, 0.5, IVORY, true, 24)
	k.drum("water", Vector3(0, 0.44, 0), 3.3, 3.3, 0.08, Color(0.08, 0.30, 0.32), false, 24)
	k.lit(Vector3(0, 9.6, 0), Vector3(0.9, 0.9, 0.9), GLOW, 1.6, Vector3(0.6, 0.78, 0))
	k.tube("metal", Vector3(0, 10.0, 0), Vector3(0, 11.4, 0), 0.03, NIGHT, false, 4)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		Places.palm(k, cos(a) * 6.6, sin(a) * 6.6, i, 0.75)
		Places.bed(k, cos(a) * 15.6, signf(sin(a)) * (d * 0.5 - 3.6), 8.0, 3.0, i)
		k.tree(Vector3(signf(cos(a)) * (w * 0.5 - 3.5), 0, signf(sin(a)) * 7.0), 1.2, [Color(0.58, 0.34, 0.46), Color(0.22, 0.42, 0.20)][i % 2])
		k.seat(Vector3(signf(cos(a)) * 14.0, 0.02, signf(sin(a)) * 3.0), 0.0 if sin(a) < 0 else PI, i % 3)
	k.light(Vector3(0, 9.0, 0), Vector3.ZERO, 16.0, 6.0, GLOW, 74.0)

# What is left between the backs: courts, a tree, somebody's vegetables.
func _yards() -> void:
	var fabric = load("res://metro/fabric.gd")
	var n := 0
	for size: Array in [[24.0, ["park", "court", "play", "garden", "plaza"]], [15.0, ["garden", "backyard", "play"]], [7.0, ["ring", "tree", "picnic", "tree", "ring", "tubs", "tree"]], [4.0, ["tree", "bed"]]]:
		var w: float = size[0]
		var step := maxf(4.0, w / 4.0)
		var x := AREA.position.x + 8.0
		while x < AREA.end.x - 8.0:
			var z := AREA.position.y + 8.0
			while z < AREA.end.y - 6.0:
				var c := Vector2(x, z)
				var poly := _lot(c + Vector2(0, w * 0.5), 0.0, w + 0.8, w + 0.4)
				if c.distance_to(C) > REAR + w * 0.5 and _free(poly):
					_claim(poly)
					n += 1
					k.rng.seed = 12000 + n
					k.at(c.x, 0.03, c.y, (n % 4) * PI / 2)
					var kind: String = size[1][n % size[1].size()]
					if kind == "tree": k.tree(Vector3.ZERO, k.rng.randf_range(0.9, 1.5), [Color(0.22, 0.40, 0.20), Color(0.52, 0.32, 0.42), Color(0.28, 0.44, 0.26)][n % 3])
					elif kind == "bed": Places.bed(k, 0, 0, 3.0, 1.6, n)
					elif w > 10.0: fabric.put(k, kind, w, w, n)
					elif k.clear(k.frame.origin, 2.6): Life._make(k, kind)
				z += step
			x += step
	k.at(0, 0, 0)
	count["yards"] = n

# ------------------------------------------------------------------ what the game needs to know

static func info() -> Dictionary:
	var routes: Array = []
	for lane: Array in [[RING + 3.0, -1.0], [RING - 3.0, 1.0]]:      # keeping right
		var points: Array = []
		for i in 32: points.append(at3(lane[0], lane[1] * TAU * i / 32.0, 0.03))
		routes.append(Traffic.lane(points, 12.0))
	var nav := {}
	var edges: Array = []
	for i in 24:
		var a := TAU * i / 24.0
		nav["p%d" % i] = at3(64.0, a, 0.03)
		nav["r%d" % i] = at3(RING, a, 0.03)
		if i != 0 and i != 23: edges.append(["p%d" % i, "p%d" % (i + 1)])
		edges.append(["r%d" % i, "r%d" % ((i + 1) % 24)])
	for i in [6, 12, 18]: edges.append(["p%d" % i, "r%d" % i])
	for i in RAYS.size():
		var from: Vector2 = RAYS[i][1][0]
		var to: Vector2 = RAYS[i][1][1]
		nav["e%d" % i] = Vector3(to.x, 0.03, to.y)
		nav["m%d" % i] = Vector3(from.x, 0.03, from.y)
		edges.append(["r%d" % posmod(roundi((from - C).angle() / TAU * 24.0), 24), "m%d" % i])
		edges.append(["m%d" % i, "e%d" % i])
	var loot: Array = []
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		loot.append({"kind": ["health", "ammo"][i % 2], "pos": at3(84.8, a, 0.8), "fixed": false})
	loot.append({"kind": "sniper", "pos": Vector3(C.x + _along().x * 3.6, 22.4, C.y + _along().y * 3.6), "fixed": true})
	loot.append({"kind": "launcher", "pos": at3(93.0, deg_to_rad(40.0), ROOF + 0.8), "fixed": true})
	loot.append({"kind": "shotgun", "pos": at3(93.0, deg_to_rad(-140.0), ROOF + 0.8), "fixed": true})
	var rides: Array = []
	for r: Array in [["car", -70.0], ["bike", -110.0], ["car", 70.0], ["bike", 150.0]]:
		var a := deg_to_rad(r[1])
		rides.append({"kind": r[0], "pos": at3(RING + 8.2, a, 0.6), "yaw": outward(a) + PI / 2})
	var spots: Array = []
	for i in 8: spots.append(at3(70.0, TAU * (i + 0.5) / 8.0, 0.8))
	return {"civil_traffic": {"routes": routes, "crossings": []}, "nav_nodes": nav, "nav_edges": edges, "vehicle_spawns": rides, "weapon_spots": spots, "pickups": loot, "spawn_points": []}
