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
	for pair in BAYS:
		list.append({"points": Line._straight(pair[0], pair[1]), "half": 4.5, "closed": false, "cut": true, "name": "bay"})
	return list

# A road point rests on the ground (rather than on pillars) on the mountain, or at street level.
static func grounded(p: Vector3) -> bool:
	return p.z < -42.0 or p.y < 0.25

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
	return h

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
			if not grounded(a) or not grounded(b):
				continue
			var key := Vector2i(floori((a.x + b.x) * 0.5 / BUCKET), floori((a.z + b.z) * 0.5 / BUCKET))
			if not cells.has(key):
				cells[key] = []
			cells[key].append([a, b, float(road.half)])
	return cells

# The ground's height: flat across a road and its verge, easing back to the land within 30 m.
static func height(noise: FastNoiseLite, index: Dictionary, x: float, z: float) -> float:
	var p := Vector2(x, z)
	var home := Vector2i(floori(x / BUCKET), floori(z / BUCKET))
	var nearest := INF
	var near_h := 0.0
	var sum := 0.0
	var weight := 0.0
	var covered := tunnelled(x, z)
	for i in range(-1, 2):
		for j in range(-1, 2):
			for seg: Array in index.get(home + Vector2i(i, j), []):
				var a: Vector3 = seg[0]
				var b: Vector3 = seg[1]
				# A tunnelled stretch does not cut its own hill away.
				if covered >= 0 and tunnelled((a.x + b.x) * 0.5, (a.z + b.z) * 0.5) == covered:
					continue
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
	if covered >= 0:
		return maxf(land, float(TUNNELS[covered][2]) + 9.5)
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
