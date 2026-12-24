extends RefCounted
# Redline City's roads, as data with no scene: the district is poured from these and the three race
# circuits drive the same points, so a road and its racing line cannot drift apart. x east, z south.

# A corner is [x, z, height, radius]. Turns are true arcs; height changes ease along the straights,
# so a ramp's foot and crest are smooth. A corner with radius 0 only marks where a ramp starts or ends.

# Long straights, the elevated expressway round three sides, the west tunnel.
const EXPRESSWAY := [
	[440, 300, 0, 110], [440, 165, 0, 0], [440, 25, 12, 0], [440, -320, 12, 130], [-440, -320, 12, 130],
	[-440, -165, 12, 0], [-440, -25, 0, 0], [-440, 300, 0, 110],
]
# The south boulevard, the commercial avenue, the centre and the north side streets.
const METRO := [
	[320, 300, 0, 45], [320, 100, 0, 35], [150, 100, 0, 30], [150, -140, 0, 35], [320, -140, 0, 35],
	[320, -235, 0, 45], [-150, -235, 0, 60], [-150, -60, 0, 30], [-320, -60, 0, 35], [-320, 300, 0, 45],
]
# Hairpins, a chicane and the overpass in the old industrial quarter.
const TECHNICAL := [
	[-230, 200, 0, 25], [90, 200, 0, 25], [90, 150, 0, 25], [-60, 150, 0, 22], [-60, 50, 0, 22], [60, 50, 0, 22],
	[60, 22, 0, 0], [60, -42, 7, 0], [60, -82, 7, 0], [60, -146, 0, 0], [60, -185, 0, 25], [-60, -185, 0, 22],
	[-60, -110, 0, 22], [-230, -110, 0, 30], [-230, 30, 0, 22], [-198, 70, 0, 24], [-230, 112, 0, 22],
]
# Streets no circuit uses. The last three run to the district's edge, for whatever is built next.
const STREETS := [
	[Vector3(-150, 0, -60), Vector3(150, 0, -60)],
	[Vector3(-320, 0, 100), Vector3(-230, 0, 100)],
	[Vector3(320, 0, 100), Vector3(440, 0, 100)],
	[Vector3(150, 0, -235), Vector3(150, 0, -320)],
	[Vector3(326, 0, 300), Vector3(510, 0, 300)],
	[Vector3(-326, 0, 300), Vector3(-510, 0, 300)],
	[Vector3(0, 0, 300), Vector3(0, 0, 366)],
]
# Narrow ways that cut a corner. Each stays within reach of the checkpoints it passes.
const SHORTCUTS := [
	[Vector3(320, 0, 155), Vector3(268, 0, 100)],
	[Vector3(-150, 0, -112), Vector3(-202, 0, -60)],
	[Vector3(-178, 0, -110), Vector3(-230, 0, -58)],
]
const WIDTH := 10.0          # half a street
const DECK_WIDTH := 9.0      # half an elevated road
const CUT_WIDTH := 4.0       # half a shortcut

const CIRCUITS := {
	"metro": {"corners": METRO, "start": Vector2(-70, 300), "toward": Vector2(1, 0)},
	"expressway": {"corners": EXPRESSWAY, "start": Vector2(-70, 300), "toward": Vector2(1, 0)},
	"technical": {"corners": TECHNICAL, "start": Vector2(-110, 200), "toward": Vector2(1, 0)},
}

# A closed road as points about `every` metres apart, running the way `corners` lists it.
static func line(corners: Array, every := 3.0) -> PackedVector3Array:
	var n := corners.size()
	var into: Array = []    # where the curve at each corner begins
	var out_of: Array = []  # ...and ends
	var arcs: Array = []
	for i in n:
		var p := Vector2(corners[i][0], corners[i][1])
		var a := Vector2(corners[(i - 1 + n) % n][0], corners[(i - 1 + n) % n][1])
		var b := Vector2(corners[(i + 1) % n][0], corners[(i + 1) % n][1])
		var d0 := (p - a).normalized()
		var d1 := (b - p).normalized()
		var turn := d0.angle_to(d1)
		var radius: float = corners[i][3]
		var arc: Array = []
		var t := 0.0
		if radius > 0.0 and absf(turn) > 0.02:
			t = minf(radius * tan(absf(turn) * 0.5), minf(p.distance_to(a), p.distance_to(b)) * 0.5)
			var r := t / tan(absf(turn) * 0.5)
			var begin := p - d0 * t
			var side := Vector2(-d0.y, d0.x) * signf(turn)
			var centre := begin + side * r
			var count := maxi(2, int(r * absf(turn) / every))
			for k in range(1, count):
				arc.append(centre + (begin - centre).rotated(turn * k / count))
		into.append(p - d0 * t)
		out_of.append(p + d1 * t)
		arcs.append(arc)
	var points := PackedVector3Array()
	for i in n:
		var y: float = corners[i][2]
		points.append(Vector3(into[i].x, y, into[i].y))
		for q: Vector2 in arcs[i]:
			points.append(Vector3(q.x, y, q.y))
		# The straight from this corner to the next, easing from one height to the other.
		var j := (i + 1) % n
		var from: Vector2 = out_of[i]
		var to: Vector2 = into[j]
		var next_y: float = corners[j][2]
		if into[i].distance_to(from) > 0.1:
			points.append(Vector3(from.x, y, from.y))
		var steps := maxi(1, int(from.distance_to(to) / every))
		for k in range(1, steps):
			var u := float(k) / steps
			var q := from.lerp(to, u)
			points.append(Vector3(q.x, lerpf(y, next_y, smoothstep(0.0, 1.0, u)), q.y))
	return points

# Every road in the district: [{points, half, closed, cut}].
static func roads() -> Array:
	var list: Array = []
	for key in CIRCUITS:
		var points := line(CIRCUITS[key].corners)
		list.append({"points": points, "half": WIDTH, "closed": true, "cut": false, "name": key})
	for pair in STREETS:
		list.append({"points": _straight(pair[0], pair[1]), "half": WIDTH, "closed": false, "cut": false, "name": "street"})
	for pair in SHORTCUTS:
		list.append({"points": _straight(pair[0], pair[1]), "half": CUT_WIDTH, "closed": false, "cut": true, "name": "cut"})
	return list

static func _straight(a: Vector3, b: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	var n := maxi(1, int(a.distance_to(b) / 3.0))
	for i in n + 1:
		points.append(a.lerp(b, float(i) / n))
	return points

const BUCKET := 40.0

# The roads' segments sorted into squares of ground, for quick "how close is a road" questions.
static func index(all: Array) -> Dictionary:
	var cells := {}
	for road in all:
		var points: PackedVector3Array = road.points
		var count := points.size()
		for i in range(0, count if road.closed else count - 1):
			var a := Vector2(points[i].x, points[i].z)
			var b := Vector2(points[(i + 1) % count].x, points[(i + 1) % count].z)
			var key := Vector2i(floori((a.x + b.x) * 0.5 / BUCKET), floori((a.y + b.y) * 0.5 / BUCKET))
			if not cells.has(key):
				cells[key] = []
			cells[key].append([a, b, float(road.half)])
	return cells

# Flat distance from a point to the nearest road, less that road's half width (negative: on it).
# Roads further than a square away are not looked for.
static func clearance(cells: Dictionary, x: float, z: float) -> float:
	var best := INF
	var p := Vector2(x, z)
	var home := Vector2i(floori(x / BUCKET), floori(z / BUCKET))
	for i in range(-1, 2):
		for j in range(-1, 2):
			for seg: Array in cells.get(home + Vector2i(i, j), []):
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1]).distance_to(p) - float(seg[2]))
	return best
