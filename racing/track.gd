extends RefCounted
# A closed circuit: a smooth line of points a few metres apart, measured in metres along it.
# Built from any polyline, so another map (or the open world) only has to supply its corners.

const STEP := 3.0

var points := PackedVector3Array()
var length := 0.0
var step := STEP
var half_width := 8.0
var banks := PackedFloat32Array()      # rise per metre to the right at each point; empty where the road is level

# `control` is a closed loop of Vector2 (x, z). `corners` is [[Vector2, metres], ...]: each sharp
# junction is replaced by a curve starting that far before it and ending that far after it.
# `height` gives the ground under a point; `start` is where the start line is.
func build(control: Array, corners: Array, height: Callable, start: Vector2) -> void:
	var line := _dense(control, 1.0)
	for corner in corners:
		var at := _nearest_2d(line, corner[0])
		var reach := int(corner[1])
		var a: Vector2 = line[posmod(at - reach, line.size())]
		var c: Vector2 = line[at]
		var b: Vector2 = line[posmod(at + reach, line.size())]
		for i in range(-reach, reach + 1):
			var t := float(i + reach) / float(reach * 2)
			line[posmod(at + i, line.size())] = a.lerp(c, t).lerp(c.lerp(b, t), t)
	# The curve moved points together: measure again and lay them out evenly from the start line.
	var first := _nearest_2d(line, start)
	var turned: Array = line.slice(first) + line.slice(0, first)
	var total := 0.0
	for i in turned.size():
		total += (turned[i] as Vector2).distance_to(turned[(i + 1) % turned.size()])
	var count := maxi(8, roundi(total / STEP))
	step = total / count
	length = total
	points.clear()
	var at_index := 0
	var walked := 0.0
	for i in count:
		var want := i * step
		var seg := (turned[at_index] as Vector2).distance_to(turned[(at_index + 1) % turned.size()])
		while walked + seg < want and at_index < turned.size() - 1:
			walked += seg
			at_index += 1
			seg = (turned[at_index] as Vector2).distance_to(turned[(at_index + 1) % turned.size()])
		var p: Vector2 = (turned[at_index] as Vector2).lerp(turned[(at_index + 1) % turned.size()], clampf((want - walked) / maxf(seg, 0.001), 0.0, 1.0))
		points.append(Vector3(p.x, height.call(p.x, p.y), p.y))

# A closed line that already has its shape and heights: lay it out evenly from the point nearest `start`.
func build_path(path: PackedVector3Array, start: Vector2) -> void:
	var first := 0
	for i in path.size():
		if Vector2(path[i].x, path[i].z).distance_squared_to(start) < Vector2(path[first].x, path[first].z).distance_squared_to(start):
			first = i
	var turned: Array = []
	# Begin at the start line itself, not merely at the nearest point of a long straight.
	var a := path[(first - 1 + path.size()) % path.size()]
	var b := path[(first + 1) % path.size()]
	var on := Geometry3D.get_closest_point_to_segment(Vector3(start.x, path[first].y, start.y), a, b)
	var after := on.distance_squared_to(b) < path[first].distance_squared_to(b)
	turned.append(on)
	for k in path.size():
		var i := (first + k + (1 if after else 0)) % path.size()
		if path[i].distance_to(on) > 0.3:
			turned.append(path[i])
	var total := 0.0
	for i in turned.size():
		total += (turned[i] as Vector3).distance_to(turned[(i + 1) % turned.size()])
	var count := maxi(8, int(round(total / STEP)))
	step = total / count
	length = total
	points = PackedVector3Array()
	var at_index := 0
	var walked := 0.0
	for k in count:
		var want := k * step
		var seg := (turned[at_index] as Vector3).distance_to(turned[(at_index + 1) % turned.size()])
		while walked + seg < want and at_index < turned.size() - 1:
			walked += seg
			at_index += 1
			seg = (turned[at_index] as Vector3).distance_to(turned[(at_index + 1) % turned.size()])
		points.append((turned[at_index] as Vector3).lerp(turned[(at_index + 1) % turned.size()], clampf((want - walked) / maxf(seg, 0.001), 0.0, 1.0)))

func _dense(control: Array, every: float) -> Array:
	var out: Array = []
	for i in control.size():
		var a: Vector2 = control[i]
		var b: Vector2 = control[(i + 1) % control.size()]
		var n := maxi(1, int(a.distance_to(b) / every))
		for k in n:
			out.append(a.lerp(b, float(k) / n))
	return out

func _nearest_2d(line: Array, p: Vector2) -> int:
	var best := 0
	var best_d := INF
	for i in line.size():
		var d: float = (line[i] as Vector2).distance_squared_to(p)
		if d < best_d:
			best = i
			best_d = d
	return best

func at(s: float) -> Vector3:
	var u := fposmod(s, length) / step
	var i := int(u)
	return points[i % points.size()].lerp(points[(i + 1) % points.size()], u - i)

func bank(s: float) -> float:
	if banks.is_empty():
		return 0.0
	var u := fposmod(s, length) / step
	var i := int(u)
	return lerpf(banks[i % banks.size()], banks[(i + 1) % banks.size()], u - i)

# Flat unit vector the race runs in at s.
func tangent(s: float) -> Vector3:
	var d := at(s + 2.0) - at(s - 2.0)
	d.y = 0.0
	return d.normalized()

# Flat unit vector to the right of the direction of travel.
func right(s: float) -> Vector3:
	return tangent(s).cross(Vector3.UP)

# Signed metres from `from` forward to `to`, the short way round.
func gap(from: float, to: float) -> float:
	return fposmod(to - from + length * 0.5, length) - length * 0.5

# Where a world position is on the circuit: {s, lateral (right positive), off (flat distance)}.
# With a hint only the stretch round it is searched, so a road passing close by cannot steal you.
func project(pos: Vector3, hint := -1.0, window := 90.0) -> Dictionary:
	var count := points.size()
	var from := 0
	var span := count
	if hint >= 0.0:
		from = int(fposmod(hint - window, length) / step)
		span = mini(count, int(window * 2.0 / step) + 2)
	var best := 0
	var best_d := INF
	for k in span:
		var i := (from + k) % count
		var dx := points[i].x - pos.x
		var dz := points[i].z - pos.z
		var d := dx * dx + dz * dz
		if d < best_d:
			best = i
			best_d = d
	# Nowhere near the stretch it was on (it cut across, or was moved): look at the whole lap.
	if hint >= 0.0 and best_d > 45.0 * 45.0:
		return project(pos)
	var s := best * step
	var t := tangent(s)
	var rel := pos - points[best]
	var along := rel.x * t.x + rel.z * t.z
	s = fposmod(s + clampf(along, -step, step), length)
	var side := rel.dot(t.cross(Vector3.UP))
	return {"s": s, "lateral": side, "off": sqrt(best_d)}

# Radius of the bend at s (metres; very large on a straight). Positive turns right.
func bend(s: float) -> float:
	var a := tangent(s - 7.0)
	var b := tangent(s + 7.0)
	var angle := a.signed_angle_to(b, Vector3.UP)
	if absf(angle) < 0.002:
		return 100000.0
	return -14.0 / angle

# The fastest speed for every point of the line, given how hard a driver corners and brakes.
func speed_profile(corner_accel: float, brake_accel: float, top: float) -> PackedFloat32Array:
	var v := PackedFloat32Array()
	var count := points.size()
	v.resize(count)
	for i in count:
		v[i] = minf(top, sqrt(corner_accel * absf(bend(i * step))))
	# Twice round, backwards, so braking for the first corner reaches back across the line.
	for k in range(count * 2 - 1, -1, -1):
		var i := k % count
		var next := v[(i + 1) % count]
		v[i] = minf(v[i], sqrt(next * next + 2.0 * brake_accel * step))
	return v
