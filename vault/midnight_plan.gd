extends RefCounted
# Midnight Interchange's roads and ground as data with no scene. The district is poured from these and
# the three circuits drive the same points. x east, z south: the mountain is north, the city south.
# A corner is [x, z, height, radius]; heights change along the straights (see redline_plan.line).
# Where two circuits share a stretch, a radius-0 corner sits where the other one's curve begins, so
# the two have the same heights and lie exactly on top of each other.

const Line := preload("res://vault/redline_plan.gd")

# The expressway loop: two long straights, a sweeping S down the east side and the west tunnel.
const WANGAN := [
	[-430, 380, 13, 110], [430, 380, 13, 110], [430, 190, 13, 140], [350, 90, 13, 140], [350, -20, 13, 80],
	[-200, -20, 13, 0], [-310, -20, 0, 0], [-430, -20, 0, 80], [-430, 150, 0, 0], [-430, 260, 13, 0],
]
# The mountain: up the west flank by hairpins, over the summit (and through it), down the east side.
const TOUGE := [
	[390, -60, 0, 35], [-330, -60, 0, 30], [-330, -150, 0, 28], [-80, -150, 24, 24], [-80, -215, 24, 24],
	[-320, -215, 42, 24], [-320, -290, 42, 24], [-100, -290, 52, 40], [0, -390, 56, 60], [200, -390, 56, 50],
	[200, -290, 56, 25], [80, -290, 48, 25], [80, -220, 48, 25], [390, -220, 12, 30],
]
# Everything: the mountain, down into the works, up the ramp, the south straight and the tunnel.
const GRAND := [
	[-302, -150, 0, 0], [-80, -150, 24, 24], [-80, -215, 24, 24], [-320, -215, 42, 24], [-320, -290, 42, 24],
	[-100, -290, 52, 40], [0, -390, 56, 60], [200, -390, 56, 50], [200, -290, 56, 25], [80, -290, 48, 25],
	[80, -220, 48, 25], [390, -220, 12, 30], [390, -95, 0, 0], [390, 200, 0, 40], [250, 200, 0, 35],
	[250, 290, 0, 35], [170, 290, 0, 40], [20, 380, 13, 80], [-430, 380, 13, 110], [-430, 260, 13, 0],
	[-430, 150, 0, 0], [-430, 60, 0, 0], [-430, -150, 0, 40],
]
const CIRCUITS := {
	"wangan": {"corners": WANGAN, "start": Vector2(-90, 380)},
	"touge": {"corners": TOUGE, "start": Vector2(120, -60)},
	"grand": {"corners": GRAND, "start": Vector2(-90, 380)},
}

# City streets no circuit uses (all on the ground).
const STREETS := [
	[Vector3(-330, 0, 60), Vector3(390, 0, 60)],
	[Vector3(-330, 0, 172), Vector3(250, 0, 172)],
	[Vector3(-200, 0, -60), Vector3(-200, 0, 350)],
	[Vector3(30, 0, -60), Vector3(30, 0, 350)],
	[Vector3(-330, 0, -60), Vector3(-330, 0, 60)],
	[Vector3(30, 0, 290), Vector3(170, 0, 290)],
	# Ways out, shut for now.
	[Vector3(390, 0, -60), Vector3(495, 0, -60)],
	[Vector3(-330, 0, -60), Vector3(-495, 0, -100)],
]
# Narrow ways that cut a corner.
const SHORTCUTS := [
	[Vector3(322, 0, 200), Vector3(390, 0, 132)],
	[Vector3(-270, 0, -60), Vector3(-330, 0, -118)],
]
# Lay-bys on the south straight: the rail opens for them.
const BAYS := [
	[Vector3(-280, 13, 392.5), Vector3(-230, 13, 392.5)],
	[Vector3(180, 13, 392.5), Vector3(230, 13, 392.5)],
]
# Openings: the rail stops and the tarmac carries on into a place beside the road.
const GAPS := [
	[Vector3(-172, 13, 367.4), Vector3(-138, 13, 367.4)],     # the service area, in
	[Vector3(-46, 13, 367.4), Vector3(-12, 13, 367.4)],       # and out
	[Vector3(272, 13, -7.4), Vector3(300, 13, -7.4)],         # the control centre's yard on the deck
	[Vector3(32, 56, -376), Vector3(50, 56, -376)],           # the summit
	[Vector3(-334, 42, -264), Vector3(-334, 42, -238)],       # the hairpin overlook
]
const WIDTH := 9.5
const DECK_WIDTH := 9.0
const CUT_WIDTH := 4.0
# Stretches with a hill over them: [from, to] along a road, and the road's height there.
const TUNNELS := [
	[Vector2(-430, 66), Vector2(-430, 142), 0.0],
	[Vector2(50, -390), Vector2(146, -390), 56.0],
]
# Level ground for buildings: [x0, x1, z0, z1, height].
const PADS := [
	[-292.0, -96.0, -134.0, -72.0, 0.0],     # the village, west
	[-64.0, 330.0, -134.0, -72.0, 0.0],      # the village, east
	[-100.0, -60.0, -118.0, -72.0, 0.0],     # the lane between the village halves
	[34.0, 92.0, -137.0, -108.0, 6.0],       # the shrine
	[6.0, 74.0, -362.0, -308.0, 56.0],       # the summit rest area
]

# The hillside settlement's shelves and the hairpin overlook. Exact, whatever road is near: walls
# stand where they end (midnight_venues.gd). The ground's grid is 5 m, so keep these on it.
const SHELVES := [
	[150.0, 320.0, -155.0, -140.0, 5.0],
	[150.0, 320.0, -175.0, -160.0, 11.0],
	[150.0, 320.0, -195.0, -180.0, 17.0],
	[-355.0, -335.0, -270.0, -235.0, 42.0],
]
# The stream: [x, z, bed height], from under the north ridge to the pool behind the village.
const STREAM := [[-118.0, -478.0, 66.0], [-78.0, -402.0, 47.0], [-52.0, -338.0, 32.0], [-32.0, -282.0, 23.0], [-14.0, -228.0, 14.0], [-24.0, -184.0, 6.5], [-18.0, -146.0, 0.6]]
# The forest path from the pool to the summit car park.
const TRAIL := [Vector2(-3, -140), Vector2(24, -164), Vector2(6, -190), Vector2(36, -214), Vector2(12, -242), Vector2(40, -266), Vector2(16, -288), Vector2(32, -310)]

const TRAIL_FOOT := 0.4
const TRAIL_HEAD := 56.0
static var _trail_long := 0.0

# The path's own height at the point of it nearest (x, z), and how far off that is.
static func trail(x: float, z: float) -> Vector2:
	if _trail_long == 0.0:
		for i in TRAIL.size() - 1:
			_trail_long += TRAIL[i].distance_to(TRAIL[i + 1])
	var p := Vector2(x, z)
	var best := INF
	var along := 0.0
	var walked := 0.0
	for i in TRAIL.size() - 1:
		var on := Geometry2D.get_closest_point_to_segment(p, TRAIL[i], TRAIL[i + 1])
		var d := on.distance_to(p)
		if d < best:
			best = d
			along = walked + TRAIL[i].distance_to(on)
		walked += TRAIL[i].distance_to(TRAIL[i + 1])
	return Vector2(best, lerpf(TRAIL_FOOT, TRAIL_HEAD, along / _trail_long))

# How far a spot is from the stream's line.
static func from_stream(x: float, z: float) -> float:
	var best := INF
	for i in STREAM.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(x, z), Vector2(STREAM[i][0], STREAM[i][1]), Vector2(STREAM[i + 1][0], STREAM[i + 1][1])).distance_to(Vector2(x, z)))
	return best

static func line(corners: Array) -> PackedVector3Array:
	return Line.line(corners)

# Every road: [{points, half, closed, cut, name}].
static func roads() -> Array:
	var list: Array = []
	for key in CIRCUITS:
		list.append({"points": line(CIRCUITS[key].corners), "half": WIDTH, "closed": true, "cut": false, "name": key})
	for pair in STREETS:
		list.append({"points": Line._straight(pair[0], pair[1]), "half": 7.0, "closed": false, "cut": false, "name": "street"})
	for pair in SHORTCUTS:
		list.append({"points": Line._straight(pair[0], pair[1]), "half": CUT_WIDTH, "closed": false, "cut": true, "name": "cut"})
	for pair in GAPS:
		list.append({"points": Line._straight(pair[0], pair[1]), "half": 4.5, "closed": false, "cut": true, "name": "gap"})
	for pair in BAYS:
		list.append({"points": Line._straight(pair[0], pair[1]), "half": 4.5, "closed": false, "cut": true, "name": "bay"})
	return list

# A road point rests on the ground (rather than on pillars) on the mountain, or at street level.
static func grounded(p: Vector3) -> bool:
	return (p.z < -42.0 and not bridged(p)) or p.y < 0.25

# The bridge over the stream's valley, on the leg up to the summit.
static func bridged(p: Vector3) -> bool:
	return p.y > 45.0 and p.x > -80.0 and p.x < -27.0 and p.z < -305.0 and absf(p.x + p.z + 390.0) < 14.0

# How far the expressway leans into its big corners: rise per metre to the right.
static func bank(points: PackedVector3Array, i: int, closed: bool) -> float:
	var p := points[i]
	if not closed or p.z < -42.0 or p.y < 12.9:
		return 0.0
	var share := smoothstep(300.0, 330.0, p.x) + smoothstep(-310.0, -340.0, p.x)
	if share <= 0.0:
		return 0.0
	var n := points.size()
	var turn := 0.0
	var run := 0.0
	for k in range(-6, 6):
		var a := points[posmod(i + k - 1, n)]
		var b := points[posmod(i + k, n)]
		var c := points[posmod(i + k + 1, n)]
		turn += Vector2(b.x - a.x, b.z - a.z).angle_to(Vector2(c.x - b.x, c.z - b.z))
		run += Vector2(b.x - a.x, b.z - a.z).length()
	return clampf(-turn / maxf(run, 1.0) * 6.0, -0.055, 0.055) * share

static func tunnelled(x: float, z: float, margin := 0.0) -> int:
	for i in TUNNELS.size():
		var a: Vector2 = TUNNELS[i][0]
		var b: Vector2 = TUNNELS[i][1]
		var p := Vector2(x, z)
		var along := (p - a).dot((b - a).normalized())
		if along > 0.0 and along < a.distance_to(b) and Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < WIDTH + 6.0 + margin:
			return i
	return -1

static func _bump(x: float, z: float, cx: float, cz: float, rx: float, rz: float) -> float:
	return 1.0 - smoothstep(0.35, 1.0, Vector2((x - cx) / rx, (z - cz) / rz).length())

# The land before any road is cut into it.
static func wild(noise: FastNoiseLite, x: float, z: float) -> float:
	var m := smoothstep(-60.0, -400.0, z)
	var h := m * 58.0 + noise.get_noise_2d(x, z) * 16.0 * smoothstep(-90.0, -200.0, z)
	h += 24.0 * _bump(x, z, -430.0, 104.0, 75.0, 80.0)      # the spur over the west tunnel
	h += 22.0 * _bump(x, z, 98.0, -390.0, 80.0, 62.0)       # the ridge over the summit tunnel
	h += 26.0 * smoothstep(-420.0, -475.0, z)               # the far wall of the valley
	return minf(h, valley(x, z))

# The sides of the stream's valley.
static func valley(x: float, z: float) -> float:
	if x < -200.0 or x > 80.0 or z > -128.0:
		return INF
	var best := INF
	for i in STREAM.size() - 1:
		var a := Vector2(STREAM[i][0], STREAM[i][1])
		var b := Vector2(STREAM[i + 1][0], STREAM[i + 1][1])
		var on := Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b)
		var bed := lerpf(STREAM[i][2], STREAM[i + 1][2], a.distance_to(on) / a.distance_to(b))
		best = minf(best, bed + maxf(on.distance_to(Vector2(x, z)) - 5.0, 0.0) * 0.72)
	return best

const BUCKET := 40.0

# Grounded road segments by square of ground: [a, b, half].
static func ground_index(all: Array) -> Dictionary:
	var cells := {}
	for road in all:
		var points: PackedVector3Array = road.points
		var count := points.size()
		for i in range(0, count if road.closed else count - 1):
			var a := points[i]
			var b := points[(i + 1) % count]
			# (a tunnelled stretch does not cut its own hill away)
			if not grounded(a) or not grounded(b) or tunnelled((a.x + b.x) * 0.5, (a.z + b.z) * 0.5) >= 0:
				continue
			var key := Vector2i(floori((a.x + b.x) * 0.5 / BUCKET), floori((a.z + b.z) * 0.5 / BUCKET))
			if not cells.has(key):
				cells[key] = []
			cells[key].append([a, b, float(road.half)])
	return cells

# The ground's height; under the bridge it always stays below the deck.
static func height(noise: FastNoiseLite, index: Dictionary, x: float, z: float) -> float:
	var land := _height(noise, index, x, z)
	var t_ := (x - z - 190.0) / 200.0
	if t_ > 0.14 and t_ < 0.76 and absf(x + z + 390.0) < 22.0:
		return minf(land, 52.0 + 4.0 * t_ - 1.3)
	return land

# The ground's height: flat across a road and its verge, easing back to the land within 30 m.
static func _height(noise: FastNoiseLite, index: Dictionary, x: float, z: float) -> float:
	for shelf: Array in SHELVES:
		if x >= shelf[0] and x <= shelf[1] and z >= shelf[2] and z <= shelf[3]:
			return shelf[4]
	var p := Vector2(x, z)
	var home := Vector2i(floori(x / BUCKET), floori(z / BUCKET))
	var nearest := INF
	var near_h := 0.0
	var sum := 0.0
	var weight := 0.0
	for i in range(-1, 2):
		for j in range(-1, 2):
			for seg: Array in index.get(home + Vector2i(i, j), []):
				var a: Vector3 = seg[0]
				var b: Vector3 = seg[1]
				var a2 := Vector2(a.x, a.z)
				var b2 := Vector2(b.x, b.z)
				var on := Geometry2D.get_closest_point_to_segment(p, a2, b2)
				var d := on.distance_to(p) - float(seg[2])
				var h := lerpf(a.y, b.y, a2.distance_to(on) / maxf(a2.distance_to(b2), 0.001))
				if d < nearest:
					nearest = d
					near_h = h
				if d < 32.0:
					var w := 1.0 / pow(maxf(d, 1.0), 3.0)
					sum += h * w
					weight += w
	var land := wild(noise, x, z)
	for pad: Array in PADS:
		var off := Vector2(maxf(maxf(pad[0] - x, x - pad[1]), 0.0), maxf(maxf(pad[2] - z, z - pad[3]), 0.0)).length()
		land = lerpf(pad[4], land, smoothstep(0.0, 9.0, off))
	if x > -20.0 and x < 56.0 and z > -324.0 and z < -128.0:
		var way := trail(x, z)
		land = lerpf(way.y, land, smoothstep(4.5, 13.0, way.x))
	# Over a tunnel the hill comes down to the top of the portal at each mouth and stays above the lining.
	var about := tunnelled(x, z, 22.0)
	if about >= 0:
		var from: Vector2 = TUNNELS[about][0]
		var to: Vector2 = TUNNELS[about][1]
		var way := (to - from).normalized()
		var along := (p - from).dot(way)
		var aside := absf((p - from).dot(way.orthogonal()))
		var top: float = TUNNELS[about][2]
		land = minf(land, top + 10.6 + maxf(minf(along, from.distance_to(to) - along) - 9.0, 0.0) * 0.95 + maxf(aside - 16.0, 0.0) * 0.9)
		if aside < WIDTH + 10.5:
			return maxf(land, top + 9.5)
	if nearest < 7.0:
		return near_h
	if weight <= 0.0:
		return land
	return lerpf(sum / weight, land, smoothstep(7.0, 30.0, nearest))

static func noise() -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = 1187
	n.frequency = 0.012
	return n
