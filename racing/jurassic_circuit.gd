extends RefCounted
# The Jurassic Island lap, made only of roads the island already has: the main straight past the
# visitor centre, the rock gallery, the tidal bridge, East Dock, the power station, the service
# road, the Main Gate and back to the hub.

const Routes := preload("res://jurassic/routes.gd")
const Track := preload("res://racing/track.gd")

const NAME := "PARK LOOP"
const START := Vector2(175, 64)

# [which road, from, to]
const LEGS := [
	[2, Vector2(0, 64), Vector2(810, 64)],
	[0, Vector2(810, 64), Vector2(1180, 200)],
	[1, Vector2(1180, 200), Vector2(500, 580)],
	[3, Vector2(500, 580), Vector2(450, 335)],
	[4, Vector2(450, 335), Vector2(0, 320)],
	[0, Vector2(0, 320), Vector2(0, 64)],
]
# The junctions, and how far either side of each the line curves.
const CORNERS := [
	[Vector2(0, 64), 36], [Vector2(810, 64), 40], [Vector2(1180, 200), 56],
	[Vector2(500, 580), 40], [Vector2(450, 335), 42], [Vector2(0, 320), 34],
]

# Where the line leaves a road to get round something standing on it: the wreckage spilling off the
# rex paddock, and the substation the power station road runs through. [from, to, by way of]
const DETOURS := [
	[Vector2(365, 64), Vector2(470, 64), [Vector2(385, 69), Vector2(400, 70), Vector2(440, 70), Vector2(455, 68)]],
	[Vector2(500, 580), Vector2(480, 496), [Vector2(484, 563), Vector2(470, 544), Vector2(469, 515)]],
]

static func make(terrain) -> Track:
	var control: Array = []
	for leg in LEGS:
		var road: Array = Routes.ROADS[leg[0]]
		var i := _nearest(road, leg[1])
		var j := _nearest(road, leg[2])
		var dir := 1 if j > i else -1
		while i != j:
			control.append(Vector2(road[i].x, road[i].z))
			i += dir
	for detour in DETOURS:
		var a := _closest(control, detour[0])
		var b := _closest(control, detour[1])
		control = control.slice(0, a + 1) + detour[2] + control.slice(b)
	var track := Track.new()
	track.build(control, CORNERS, func(x: float, z: float) -> float:
		# The tidal bridge is a deck over the channel, not the ground under it.
		return 29.0 if absf(z - 64.0) < 3.0 and absf(x - 640.0) < 40.0 else terrain.y(x, z), START)
	return track

static func _nearest(road: Array, p: Vector2) -> int:
	var best := 0
	var best_d := INF
	for i in road.size():
		var d: float = Vector2(road[i].x, road[i].z).distance_squared_to(p)
		if d < best_d:
			best = i
			best_d = d
	return best

static func _closest(list: Array, p: Vector2) -> int:
	var best := 0
	for i in list.size():
		if list[i].distance_squared_to(p) < list[best].distance_squared_to(p):
			best = i
	return best
