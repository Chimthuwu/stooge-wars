extends RefCounted
# The room Journey starts in: a low burial crypt under the throne platform, five bays by five, groin
# vaults on sixteen squat piers. Built once from sky/sculpt.gd in nine parts (so no mesh is lit by
# more lamps than the renderer allows), with plain box collision behind it.
#
#   THE CROSSING   the middle bay has no vault: a shaft to a barred grate, the only daylight there is.
#                  You wake under it, beside a tomb that has been opened from the inside.
#   THE PORTAL     north, three orders of arch between two fires: the way on, and the brightest thing.
#   THE GALLERY    north-west, open to the roof: a stair to a ledge (health, ammo).
#   THE CELL       south-west, a low door to a side room (the shotgun). Only its candles show it.
#   THE FALL       south-east: the vault came down. Nothing goes that way.
#   THE SEALS      east, west and south: slabs, strapped and chained. They are gone once Hell is
#                  revealed (sky/hell_campaign.gd frees `level.seals`), and the doors are ways back in.
#
# Coordinates are the level's own (level.at): x east, z south, the floor at 0.06.

const Gore = preload("res://sky/hell_gore.gd")
const Sculpt = preload("res://sky/sculpt.gd")
const Profane = preload("res://sky/hell_profane.gd")

const LINES := [-22.5, -14.0, -5.5, 5.5, 14.0, 22.5]   # the bays' edges, the same both ways
const WALL := 22.5
const THICK := 2.0
const ROOF := 14.0
const FLOOR := 0.06
const SPRING := 2.5        # where the vaults start
const RISE := 2.9          # and how far they climb: the crown is at 5.4
const DOOR_HALF := 3.4
const DOOR_SPRING := 2.0
const DOOR_RISE := 2.7
const OPEN := [Vector2i(2, 2), Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(4, 4)]   # bays with no vault

const STONE := Color(0.27, 0.245, 0.22, 1.0)     # alpha 1: laid in courses
const CUT := Color(0.32, 0.29, 0.25, 0.6)        # alpha 0.6: one piece, dressed
const VAULT := Color(0.24, 0.215, 0.195, 0.6)
const FLAG := Color(0.25, 0.23, 0.21, 0.8)        # alpha 0.8: paving
const EARTH := Color(0.075, 0.06, 0.052, 0.3)
const DARK := Color(0.008, 0.007, 0.007, 0.3)
const IRON := Color(0.075, 0.07, 0.07, 0.3)
const BONE := Color(0.36, 0.32, 0.25, 0.3)
const SHROUD := Color(0.2, 0.17, 0.14, 0.3)

var level
var world
var node: Node3D
var parts: Array = []         # nine sculpts, three by three

func build(owner_level, parent: Node3D) -> void:
	level = owner_level
	world = level.world
	node = Node3D.new()
	node.name = "Awakening"
	node.set_meta("whole", true)      # kept out of the level's merge: its nine parts are its batches
	parent.add_child(node)
	for i in 9:
		parts.append(Sculpt.new(31.0 + i))
	_floor()
	_walls()
	_vaults()
	_piers()
	_portal()
	_gallery()
	_cell()
	_fall()
	_tombs()
	_bones_in_the_walls()
	_lantern()
	_seals()
	_remains()
	_lamps()
	for i in 9:
		var mesh := MeshInstance3D.new()
		mesh.name = "Masonry %d" % i
		mesh.mesh = parts[i].to_mesh()
		mesh.material_override = masonry()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.add_child(mesh)
	level.routes["awakening_gallery"] = [level.at(0, 0, -11), level.at(-5.0, 0, -18.2), level.at(-13.5, 4.2, -18.2), level.at(-18.5, 4.5, -16)]
	level.routes["awakening_alcove"] = [level.at(-9.7, 0, 0), level.at(-9.7, 0, 5.5), level.at(-17.2, 0, 10), level.at(-17.2, 0, 21), level.at(-16, 0, 31)]

# ---------------------------------------------------------------- pieces

func _in(x: float, z: float) -> Sculpt:
	return parts[(0 if x < -6.5 else (1 if x < 6.5 else 2)) + (0 if z < -6.5 else (3 if z < 6.5 else 6))]

func _at(x: float, y: float, z: float) -> Vector3:
	return level.at(x, y, z)

func _shade(colour: Color, by: float) -> Color:
	return Color(colour.r * by, colour.g * by, colour.b * by, colour.a)

func _rand(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)

func _quad(sc: Sculpt, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color, inside: Vector3) -> void:
	sc._tri(a, b, c, colour, colour, colour, inside)
	sc._tri(a, c, d, colour, colour, colour, inside)

func _arch(t: float) -> float:
	return sqrt(maxf(0.0, 1.0 - t * t))

# A box you can walk into and not see: the shapes drawn over it are the sculpts'.
func _solid(middle: Vector3, size: Vector3, turn := 0.0) -> void:
	level.depths._solid(node, middle, size, turn)

# A run of arch stones along `points`. `across` is the way through the arch, `inner` is one point the
# stones face (the middle of the opening). Each stone is a shade of its own.
func _band(points: Array, across: Vector3, inner: Vector3, deep: float, colour: Color, salt: float) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var mid := (a + b) * 0.5
		var along := (b - a).normalized()
		var n := across.cross(along).normalized()
		if n.dot(inner - mid) < 0.0:
			n = -n
		var sc := _in(mid.x - level.start.x, mid.z - level.start.z)
		var tone := _shade(colour, 0.82 + 0.36 * _rand(i, salt))
		var step := 0.02 + 0.05 * _rand(i, salt + 3.0)      # no two stones sit quite flush
		var core := mid - n * 0.2
		var p := [a - across, a + across, b + across, b - across]
		var q: Array = p.map(func(v): return v + n * (deep + step))
		_quad(sc, q[0], q[1], q[2], q[3], tone, core)
		_quad(sc, p[0], q[0], q[3], p[3], tone, core)
		_quad(sc, p[1], q[1], q[2], p[2], tone, core)
		_quad(sc, p[0], p[1], q[1], q[0], _shade(tone, 0.6), core)
		_quad(sc, p[3], p[2], q[2], q[3], _shade(tone, 0.6), core)

# ---------------------------------------------------------------- the shell

func _floor() -> void:
	_solid(_at(0, FLOOR - 0.15, 0), Vector3(49.5, 0.3, 49.5))
	level.platforms.append({"name": "hall floor", "top": _at(0, FLOOR, 0), "size": Vector2(45, 45)})
	var n := 33
	var cell := 49.5 / n
	for i in n:
		for j in n:
			var x := -24.75 + cell * i
			var z := -24.75 + cell * j
			var mx := x + cell * 0.5
			var mz := z + cell * 0.5
			# Worn pale along the way people were carried in, dark into the corners.
			var tone := 0.62 + 0.2 * _rand(i, j)
			tone += 0.34 * exp(-pow(mx / 2.4, 2.0))
			tone *= lerpf(0.5, 1.0, smoothstep(0.0, 4.0, 23.0 - maxf(absf(mx), absf(mz))) if absf(mx) > 4.0 and absf(mz) > 4.0 else 1.0)
			_quad(_in(mx, mz), _at(x, FLOOR, z), _at(x + cell, FLOOR, z), _at(x + cell, FLOOR, z + cell), _at(x, FLOOR, z + cell), _shade(FLAG, tone), _at(mx, -1, mz))
# One wall: `out` points out of the room, openings are [middle, half width, spring, rise].
func _wall(out: Vector3, along: Vector3, openings: Array) -> void:
	var face := func(t: float, y: float, d: float) -> Vector3: return level.start + along * t + Vector3.UP * y + out * (WALL + d)
	var place := func(a: float, b: float, y0: float, y1: float, y2: float) -> void:
		# A panel from a to b, its foot sloping y0 to y1, its head at y2; drawn inside and out.
		for part in 2:
			var u0 := lerpf(a, b, part * 0.5)
			var u1 := lerpf(a, b, part * 0.5 + 0.5)
			var v0 := lerpf(y0, y1, part * 0.5)
			var v1 := lerpf(y0, y1, part * 0.5 + 0.5)
			for side in 2:
				var d := THICK * side
				var mid: Vector3 = face.call((u0 + u1) * 0.5, 1.0, 0.0) - level.start
				_quad(_in(mid.x, mid.z), face.call(u0, v0, d), face.call(u1, v1, d), face.call(u1, y2, d), face.call(u0, y2, d), STONE, face.call((u0 + u1) * 0.5, (v0 + y2) * 0.5, THICK * 0.5))
	var block := func(a: float, b: float, y0: float, y1: float) -> void:
		var size: Vector3 = along.abs() * (b - a) + out.abs() * THICK + Vector3.UP * (y1 - y0)
		_solid(face.call((a + b) * 0.5, (y0 + y1) * 0.5, THICK * 0.5), size)
	var from := -WALL - THICK
	for hole in openings:
		var left: float = hole[0] - hole[1]
		var right: float = hole[0] + hole[1]
		place.call(from, left, 0.0, 0.0, ROOF)
		block.call(from, left, 0.0, ROOF)
		block.call(left, right, hole[2] + hole[3], ROOF)
		var before := Vector2(left, 0.0)
		var rim: Array = [Vector2(left, hole[2])]
		for i in range(1, 15):
			var t := -cos(PI * i / 14.0)
			rim.append(Vector2(hole[0] + hole[1] * t, hole[2] + hole[3] * _arch(t)))
		for i in rim.size() - 1:
			place.call(rim[i].x, rim[i + 1].x, rim[i].y, rim[i + 1].y, ROOF)
		rim.append(Vector2(right, 0.0))
		for p in rim:      # the thickness of the wall, round the opening
			var mid: Vector3 = face.call(p.x, 0.0, 0.0) - level.start
			_quad(_in(mid.x, mid.z), face.call(before.x, before.y, 0.0), face.call(p.x, p.y, 0.0), face.call(p.x, p.y, THICK), face.call(before.x, before.y, THICK), _shade(CUT, 0.75), face.call(hole[0] + (p.x - hole[0]) * 1.5, p.y * 1.5 + 0.1, THICK * 0.5))
			before = p
		from = right
	place.call(from, WALL + THICK, 0.0, 0.0, ROOF)
	block.call(from, WALL + THICK, 0.0, ROOF)

func _walls() -> void:
	var door := [0.0, DOOR_HALF, DOOR_SPRING, DOOR_RISE]
	_wall(Vector3.FORWARD, Vector3.RIGHT, [door])
	_wall(Vector3.BACK, Vector3.RIGHT, [[-17.2, 1.7, 1.75, 1.0], door])
	_wall(Vector3.LEFT, Vector3.BACK, [door])
	_wall(Vector3.RIGHT, Vector3.BACK, [door])
	level._block(node, _at(0, ROOF + 0.5, 0), Vector3(49, 1, 49), world.matte(Color(0.03, 0.03, 0.035)))
	# What the doors open on to once they open.
	for p in [["east threshold", Vector3(24.5, 0, 0), Vector2(6, 14)], ["west threshold", Vector3(-24.5, 0, 0), Vector2(6, 14)], ["south threshold", Vector3(0, 0, 24.5), Vector2(14, 6)]]:
		level._slab(node, p[0], _at(p[1].x, p[1].y, p[1].z), p[2], 2.0)

func _vaulted(ix: int, iz: int) -> bool:
	return ix >= 0 and iz >= 0 and ix < 5 and iz < 5 and not Vector2i(ix, iz) in OPEN

func _vaults() -> void:
	var n := 14
	for ix in 5:
		for iz in 5:
			if not _vaulted(ix, iz):
				continue
			var cx: float = (LINES[ix] + LINES[ix + 1]) * 0.5
			var cz: float = (LINES[iz] + LINES[iz + 1]) * 0.5
			var hx: float = (LINES[ix + 1] - LINES[ix]) * 0.5
			var hz: float = (LINES[iz + 1] - LINES[iz]) * 0.5
			var sc := _in(cx, cz)
			var top := func(i: int, j: int) -> Vector3:
				var u := -cos(PI * i / n)
				var v := -cos(PI * j / n)
				return _at(cx + hx * u, SPRING + RISE * maxf(_arch(u), _arch(v)), cz + hz * v)
			for i in n:
				for j in n:
					var a: Vector3 = top.call(i, j)
					var b: Vector3 = top.call(i + 1, j)
					var c: Vector3 = top.call(i + 1, j + 1)
					var d: Vector3 = top.call(i, j + 1)
					var tone := _shade(VAULT, 0.86 + 0.2 * _rand(ix * 7.0 + (i if absf(i - 6.5) > absf(j - 6.5) else j), iz))
					var above := (a + c) * 0.5 + Vector3(cx - (a.x - level.start.x), 0, 0) * -0.3 + Vector3.UP * 3.0
					# Cut each square along the groin, so the edge of the vault is a line and not a saw.
					if (i < n / 2) == (j < n / 2):
						sc._tri(a, b, c, tone, tone, tone, above)
						sc._tri(a, c, d, tone, tone, tone, above)
					else:
						sc._tri(a, b, d, tone, tone, tone, above)
						sc._tri(b, c, d, tone, tone, tone, above)
			# Ribs on the groins, and a boss where they cross.
			for way in [-1.0, 1.0]:
				var rib: Array = []
				for i in range(1, 16):
					var t := -cos(PI * i / 16.0)
					rib.append([_at(cx + hx * t, SPRING + RISE * _arch(t) - 0.04, cz + hz * t * way), 0.15, 0.15])
				sc.tube(rib, _shade(CUT, 0.8), 5, 0.06)
			sc.blob(_at(cx, SPRING + RISE - 0.12, cz), Vector3(0.36, 0.22, 0.36), CUT, 0.15, 3, 8)
	# The arches between bays; and where a bay has no vault, the wall that stands on its arches.
	for line in range(0, 6):
		for k in 5:
			for way in 2:
				var across := Vector3(0, 0, 1) if way == 0 else Vector3(1, 0, 0)
				var one := _vaulted(k, line - 1) if way == 0 else _vaulted(line - 1, k)
				var two := _vaulted(k, line) if way == 0 else _vaulted(line, k)
				var middle: float = (LINES[k] + LINES[k + 1]) * 0.5
				var half: float = (LINES[k + 1] - LINES[k]) * 0.5
				var edge: float = LINES[line]
				var spot := func(t: float, y: float) -> Vector3:
					return _at(middle + half * t, y, edge) if way == 0 else _at(edge, y, middle + half * t)
				if one or two:
					var points: Array = []
					for i in 13:
						var t := -cos(PI * i / 12.0)
						points.append(spot.call(t, SPRING + RISE * _arch(t)))
					_band(points, across * (0.5 if line > 0 and line < 5 else 0.3), spot.call(0.0, SPRING - 1.0), 0.28, CUT, line * 5.0 + k + way * 31.0)
				if one != two and line > 0 and line < 5:
					var filled := across * (-1.0 if one else 1.0)
					for i in 12:
						var t0 := -cos(PI * i / 12.0)
						var t1 := -cos(PI * (i + 1) / 12.0)
						var a: Vector3 = spot.call(t0, SPRING + RISE * _arch(t0))
						var b: Vector3 = spot.call(t1, SPRING + RISE * _arch(t1))
						var lift := -filled * 0.42
						var rel: Vector3 = (a + b) * 0.5 - level.start
						_quad(_in(rel.x - filled.x, rel.z - filled.z), a + lift, b + lift, Vector3(b.x, _at(0, ROOF, 0).y, b.z) + lift, Vector3(a.x, _at(0, ROOF, 0).y, a.z) + lift, STONE, (a + b) * 0.5 + filled * 2.0 + Vector3.UP * 4.0)

func _piers() -> void:
	for x in [-14.0, -5.5, 5.5, 14.0]:
		for z in [-14.0, -5.5, 5.5, 14.0]:
			if x == 14.0 and z == 14.0:
				continue            # under the fall
			_pier(x, z, 1.0)
	# Half piers, let into the walls.
	for side in [-WALL, WALL]:
		for k in [-14.0, 14.0]:
			_pier(side, k, 0.72)
			if not (side > 0.0 and k < 0.0):
				_pier(k, side, 0.72)
		for k in [-5.5, 5.5]:
			_pier(side, k, 0.72)
			_pier(k, side, 0.72)

func _pier(x: float, z: float, size: float) -> void:
	var sc := _in(x, z)
	var tone := 0.85 + 0.3 * _rand(x, z)
	var foot := _at(x, 0, z)
	_solid(foot + Vector3.UP * SPRING * 0.5, Vector3(2.0 * size, SPRING + 0.4, 2.0 * size))
	sc.plate(foot + Vector3(0, 0.2, 0), Vector3(2.35, 0.42, 2.35) * Vector3(size, 1, size), _shade(CUT, tone * 0.72), 0.02)
	sc.plate(foot + Vector3(0, 0.5, 0), Vector3(2.1, 0.2, 2.1) * Vector3(size, 1, size), _shade(CUT, tone * 0.85), 0.02)
	# An eight-sided drum in courses, thick in the waist, and a capital that flares to the springing.
	var path: Array = []
	for i in 5:
		var u := i / 4.0
		var r := (0.98 + 0.05 * sin(u * PI)) * size
		path.append([foot + Vector3(0, 0.58 + 1.2 * u, 0), r, r, _shade(STONE, tone * (0.85 + 0.3 * _rand(i, x + z)))])
	sc.tube(path, STONE, 8, 0.012, 0.0)
	sc.tube([[foot + Vector3(0, 1.76, 0), 1.08 * size, 1.08 * size], [foot + Vector3(0, 1.88, 0), 1.1 * size, 1.1 * size], [foot + Vector3(0, 1.94, 0), 0.98 * size, 0.98 * size], [foot + Vector3(0, 2.2, 0), 1.3 * size, 1.3 * size]], _shade(CUT, tone), 8, 0.01)
	sc.plate(foot + Vector3(0, 2.33, 0), Vector3(2.5, 0.3, 2.5) * Vector3(size, 1, size), _shade(CUT, tone * 1.08), 0.015)
	# The block the arches spring from.
	sc.plate(foot + Vector3(0, 2.95, 0), Vector3(1.5, 1.0, 1.5) * Vector3(size, 1, size), _shade(STONE, tone), 0.02)

# ---------------------------------------------------------------- the way on

func _opening(half: float, spring: float, rise: float, spot: Callable) -> Array:
	var points: Array = []
	for i in 5:
		points.append(spot.call(-half, spring * i / 4.0))
	for i in range(1, 12):
		var t := -cos(PI * i / 12.0)
		points.append(spot.call(half * t, spring + rise * _arch(t)))
	for i in 5:
		points.append(spot.call(half, spring * (4 - i) / 4.0))
	return points

func _portal() -> void:
	# Three orders, each wider and nearer to you than the one inside it.
	for k in 3:
		var grow := 0.46 * (k + 1)
		var deep := 0.42 + 0.34 * k
		var spot := func(t: float, y: float) -> Vector3: return _at(t, y, -WALL + deep * 0.5)
		_band(_opening(DOOR_HALF + grow - 0.1, DOOR_SPRING + 0.1 * k, DOOR_RISE + grow, spot), Vector3(0, 0, deep * 0.5), _at(0, 1.6, -WALL), 0.4, _shade(CUT, 1.25 - 0.14 * k), 61.0 + k)
	var sc := _in(-1, -1)
	# The keystone is a goat's skull, and under the jaw of it everyone has to walk.
	var key := _at(0, DOOR_SPRING + DOOR_RISE + 0.62, -WALL + 1.25)
	sc.tube([[key + Vector3(0, 0.3, -0.1), 0.2, 0.2], [key + Vector3(0, 0.12, 0.08), 0.32, 0.28], [key + Vector3(0, -0.25, 0.2), 0.22, 0.2], [key + Vector3(0, -0.68, 0.34), 0.13, 0.12], [key + Vector3(0, -0.8, 0.36), 0.08, 0.07]], BONE, 9, 0.05)
	for s in [-1.0, 1.0]:
		sc.blob(key + Vector3(s * 0.2, 0.02, 0.28), Vector3(0.1, 0.12, 0.08), DARK, 0.0, 3, 7)
		sc.blob(key + Vector3(s * 0.2, 0.01, 0.35), Vector3(0.028, 0.028, 0.02), Color(1.0, 0.16, 0.02, 0.0), 0.0, 2, 5)
		sc.blob(key + Vector3(s * 0.05, -0.6, 0.45), Vector3(0.03, 0.08, 0.04), DARK, 0.0, 2, 5)
		sc.tube([[key + Vector3(s * 0.16, 0.28, 0.0), 0.12, 0.12], [key + Vector3(s * 0.62, 0.62, 0.0), 0.11, 0.11], [key + Vector3(s * 1.15, 0.5, 0.1), 0.085, 0.085], [key + Vector3(s * 1.42, 0.1, 0.25), 0.055, 0.055], [key + Vector3(s * 1.3, -0.25, 0.42), 0.0, 0.0]], BONE, 7, 0.12)
	# Hooded stone mourners, one each side, heads bowed to the door.
	for s in [-1.0, 1.0]:
		var who := _in(s, -1)
		var foot := _at(s * 7.2, 0, -WALL + 1.5)
		_solid(foot + Vector3.UP * 1.5, Vector3(1.3, 3.0, 1.2))
		who.plate(foot + Vector3(0, 0.3, 0), Vector3(1.5, 0.6, 1.4), _shade(CUT, 0.8), 0.02)
		who.tube([[foot + Vector3(0, 0.55, 0), 0.62, 0.5], [foot + Vector3(0, 1.3, 0), 0.48, 0.38], [foot + Vector3(0, 2.0, 0.02), 0.52, 0.38], [foot + Vector3(-s * 0.04, 2.35, 0.08), 0.34, 0.3], [foot + Vector3(-s * 0.1, 2.62, 0.2), 0.27, 0.3], [foot + Vector3(-s * 0.14, 2.85, 0.14), 0.12, 0.14], [foot + Vector3(-s * 0.14, 2.92, 0.06), 0.0, 0.0]], CUT, 9, 0.07)
		who.blob(foot + Vector3(-s * 0.15, 2.5, 0.42), Vector3(0.17, 0.22, 0.1), DARK, 0.0, 3, 7)
		who.tube([[foot + Vector3(-0.42, 1.95, 0.15), 0.15, 0.15], [foot + Vector3(-0.3, 1.5, 0.48), 0.13, 0.13], [foot + Vector3(0.0, 1.62, 0.6), 0.1, 0.1], [foot + Vector3(0.3, 1.5, 0.48), 0.13, 0.13], [foot + Vector3(0.42, 1.95, 0.15), 0.15, 0.15]], CUT, 6, 0.08)
	# The step down into the dark: worn paving through the thickness of the wall.
	sc.plate(_at(0, 0.0, -25.3), Vector3(DOOR_HALF * 2.0, 0.14, 2.4), _shade(FLAG, 0.8), 0.0)

# ---------------------------------------------------------------- the gallery

func _box(sc: Sculpt, low: Vector3, high: Vector3, colour: Color) -> void:
	sc.plate((low + high) * 0.5, high - low, colour, 0.0)

func _gallery() -> void:
	# The stair: fifteen treads to see, one slope to walk on.
	var steps := 15
	for i in steps:
		var x0 := -7.0 - i * 0.5
		_box(_in(-1, -1), _at(x0 - 0.5, 0, -20.2), _at(x0, 0.3 * (i + 1), -16.2), _shade(CUT, 0.75 + 0.3 * _rand(i, 5.0)))
	var climb := Vector2(7.9, 4.5)
	var slope := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var plank := BoxShape3D.new()
	plank.size = Vector3(climb.length(), 0.6, 4.0)
	shape.shape = plank
	slope.rotation.z = -atan2(climb.y, climb.x)
	# The plank's upper face runs from the foot of the first tread to the lip of the ledge.
	slope.position = _at(-6.6 - climb.x * 0.5, climb.y * 0.5 + FLOOR * 0.5, -18.2) - slope.basis.y * 0.3
	slope.add_child(shape)
	node.add_child(slope)
	_solid(_at(-12.8, 1.1, -18.2), Vector3(3.2, 2.2, 3.8))   # kept under the slope: a lip here stops you dead
	# The ledge, on two arches.
	var sc := _in(-1, -1)
	_solid(_at(-18.5, 4.15, -16.25), Vector3(8.0, 0.7, 8.5))
	level.platforms.append({"name": "gallery", "top": _at(-18.5, 4.5, -16.25), "size": Vector2(8, 8)})
	_box(sc, _at(-22.5, 4.18, -20.5), _at(-14.5, 4.5, -11.9), _shade(FLAG, 0.95))
	_box(sc, _at(-22.5, 3.75, -20.4), _at(-14.7, 4.18, -12.1), _shade(STONE, 0.7))
	for z in [-12.4, -20.2]:
		var points: Array = []
		for i in 13:
			var t := -cos(PI * i / 12.0)
			points.append(_at(-18.4 + 3.7 * t, 1.6 + 2.1 * _arch(t), z))
		_band(points, Vector3(0, 0, 0.35), _at(-18.4, 1.0, z), 0.4, CUT, 90.0 + z)
	# A parapet with the stumps of its balusters; the gap in it is where something went over.
	for run in [[-22.5, -19.6], [-17.2, -14.6]]:
		_box(sc, _at(run[0], 5.25, -12.3), _at(run[1], 5.45, -11.95), CUT)
		_solid(_at((run[0] + run[1]) * 0.5, 4.95, -12.12), Vector3(run[1] - run[0], 0.95, 0.35))
		var x: float = run[0] + 0.3
		while x < run[1]:
			sc.tube([[_at(x, 4.5, -12.12), 0.11, 0.11], [_at(x, 4.8, -12.12), 0.15, 0.15], [_at(x, 5.28, -12.12), 0.08, 0.08]], CUT, 6, 0.05)
			x += 0.48
	for i in 4:
		sc.plate(_at(-19.2 + i * 0.5, 0.2 + FLOOR, -10.9 + 0.4 * _rand(i, 4)), Vector3(0.5, 0.35, 0.4), CUT, 0.3, Vector3(0.3 * i, i, 0.2))
	# The upper wall: three tiers of the dead, seen from below by the gallery's candles.
	for tier in 3:
		_shelf(Vector3(-18.4, 6.6 + tier * 1.9, -WALL), Vector3.RIGHT, Vector3.BACK, 6.6, 1, 4, 20.0 + tier)
	level._loot(_at(-18.5, 4.5, -16), "health")
	level._loot(_at(-18.5, 4.5, -13.4), "ammo")

# ---------------------------------------------------------------- the cell

func _cell() -> void:
	# Through a low door in the south wall: a watchman's cell, and what the watchman kept.
	level._slab(node, "alcove", _at(-16, 0.0, 29.5), Vector2(9, 10.4), 2.0)
	for b in [[Vector3(-16, 2.5, 34.5), Vector3(9, 5, 1)], [Vector3(-20.8, 2.5, 29.5), Vector3(1, 5, 10)], [Vector3(-11.2, 2.5, 29.5), Vector3(1, 5, 10)], [Vector3(-16, 4.8, 29.5), Vector3(10.6, 1, 11)]]:
		level._block(node, _at(b[0].x, b[0].y, b[0].z), b[1], level.wall_material)
	var sc := _in(-1, 1)
	var core := _at(-16, 1.5, 29.2)
	var low := -20.28
	var high := -11.72
	_quad(sc, _at(low, FLOOR, 24.4), _at(high, FLOOR, 24.4), _at(high, FLOOR, 33.98), _at(low, FLOOR, 33.98), _shade(FLAG, 0.8), _at(-16, -2, 29))
	for s in [[low, low - 1.0], [high, high + 1.0]]:
		_quad(sc, _at(s[0], 0, 24.4), _at(s[0], 0, 33.98), _at(s[0], 4.3, 33.98), _at(s[0], 4.3, 24.4), STONE, _at(s[1], 1.5, 29))
	_quad(sc, _at(low, 0, 33.97), _at(high, 0, 33.97), _at(high, 4.3, 33.97), _at(low, 4.3, 33.97), STONE, _at(-16, 1.5, 36))
	for i in 10:
		var t0 := -cos(PI * i / 10.0)
		var t1 := -cos(PI * (i + 1) / 10.0)
		_quad(sc, _at(-16 + 4.28 * t0, 2.1 + 2.1 * _arch(t0), 24.4), _at(-16 + 4.28 * t1, 2.1 + 2.1 * _arch(t1), 24.4), _at(-16 + 4.28 * t1, 2.1 + 2.1 * _arch(t1), 33.98), _at(-16 + 4.28 * t0, 2.1 + 2.1 * _arch(t0), 33.98), _shade(VAULT, 0.9 + 0.2 * _rand(i, 8)), core + Vector3(0, 9, 0) + Vector3(t0 * 12, 0, 0))
	# A stone bench, a ledger stand, and a tally: years of it, cut in the end wall.
	_box(sc, _at(low, 0, 27), _at(low + 0.9, 0.55, 33), CUT)
	_solid(_at(low + 0.45, 0.27, 30), Vector3(0.9, 0.55, 6))
	sc.blob(_at(low + 0.5, 0.72, 31.6), Vector3(0.3, 0.2, 0.75), SHROUD, 0.2, 4, 7)
	for row in 4:
		for i in 14:
			if _rand(i, row) > 0.93:
				continue
			var x := -19.0 + i * 0.4 + (0.1 if i % 5 == 4 else 0.0)
			_quad(sc, _at(x, 1.1 + row * 0.5, 33.95), _at(x + 0.05, 1.1 + row * 0.5, 33.95), _at(x + 0.07, 1.48 + row * 0.5, 33.95), _at(x + 0.02, 1.48 + row * 0.5, 33.95), DARK, _at(-16, 1.5, 36))
	# An arch of its own, so it reads as a door and not a hole.
	var spot := func(t: float, y: float) -> Vector3: return _at(-17.2 + t, y, WALL - 0.2)
	_band(_opening(2.0, 1.75, 1.3, spot), Vector3(0, 0, 0.22), _at(-17.2, 1.2, WALL), 0.36, _shade(CUT, 1.1), 77.0)
	level._loot(_at(-16, 0, 31), "shotgun")

# ---------------------------------------------------------------- the fall

func _fall() -> void:
	# The south-east vault came down, and the ground above it followed: the corner is full to the roof.
	var sc := _in(1, 1)
	var middle := Vector3(19.5, 0, 19.5)
	var body := StaticBody3D.new()
	body.position = _at(middle.x, 0, middle.z)
	for tier in [[6.9, 1.5], [5.7, 3.2], [4.0, 8.0]]:
		var shape := CollisionShape3D.new()
		var drum := CylinderShape3D.new()
		drum.radius = tier[0]
		drum.height = tier[1]
		shape.shape = drum
		shape.position.y = tier[1] * 0.5
		body.add_child(shape)
	node.add_child(body)
	sc.tube([[_at(19.5, 0, 19.5), 7.6, 7.6], [_at(19.5, 1.4, 19.5), 6.7, 6.7], [_at(19.5, 2.8, 19.5), 5.6, 5.6], [_at(19.5, 4.6, 19.5), 4.4, 4.4], [_at(19.5, 6.5, 19.5), 3.2, 3.2], [_at(19.5, 14.0, 19.5), 5.0, 5.0]], EARTH, 14, 0.16, 0.2)
	for i in 70:
		# Blocks on the slope, the big ones low: most are vault stone, dressed on one face.
		var a := PI + _rand(i, 1.0) * PI * 0.75 - 0.25
		var u := pow(_rand(i, 2.0), 1.4)
		var r := lerpf(8.2, 3.4, u)
		var size := lerpf(1.5, 0.5, _rand(i, 3.0)) * (1.2 - 0.5 * u)
		var p := middle + Vector3(cos(a) * r, u * 6.0 + size * 0.15, sin(a) * r)
		if absf(p.x) > 22.3 or absf(p.z) > 22.3:
			continue
		sc.plate(_at(p.x, p.y, p.z), Vector3(size * 1.3, size * 0.7, size), _shade(CUT if i % 3 else STONE, 0.6 + 0.5 * _rand(i, 4.0)), 0.18, Vector3(_rand(i, 5.0) - 0.5, _rand(i, 6.0) * TAU, _rand(i, 7.0) - 0.5) * Vector3(1.3, 1, 1.3))
	# A length of rib lying as it fell, still curved; and the pier it came off, snapped at the waist.
	var rib: Array = []
	for i in 8:
		var t := i / 7.0
		rib.append([_at(10.6 + t * 4.5, 0.5 + 2.6 * sin(t * PI * 0.6), 18.8 - t * 3.0), 0.3, 0.3])
	sc.tube(rib, CUT, 5, 0.06)
	sc.tube([[_at(14, 0, 14), 1.15, 1.15], [_at(14, 1.1, 14), 1.0, 1.0], [_at(14.15, 1.75, 13.9), 0.85, 0.95], [_at(14.3, 2.3, 13.8), 0.35, 0.5], [_at(14.4, 2.5, 13.8), 0.0, 0.0]], STONE, 8, 0.1)
	_solid(_at(14, 0.9, 14), Vector3(1.9, 1.8, 1.9))
	# A hand, from under the edge of it.
	for k in 4:
		sc.spike(_at(12.0 - k * 0.07, 0.1, 15.6 + k * 0.09), Vector3(-0.34, 0.12 - k * 0.03, 0.02 * k), 0.035, BONE, Vector3(0, -0.12, 0), 4)
	sc.tube([[_at(12.8, 0.16, 15.9), 0.07, 0.07], [_at(12.1, 0.12, 15.72), 0.05, 0.05]], BONE, 5, 0.1)

# ---------------------------------------------------------------- the dead

# A closed tomb with a figure on its lid, chained. Built lying along x, then turned.
func _tomb(x: float, z: float, turn: float, broken := false) -> void:
	var sc := _in(x, z)
	var basis := Basis(Vector3.UP, turn)
	var put := func(p: Vector3) -> Vector3: return _at(x, 0, z) + basis * p
	var tone := 0.8 + 0.3 * _rand(x, z + 2.0)
	_solid(_at(x, 0.6, z), Vector3(2.7, 1.2, 1.35), turn)
	var face := Vector3(0, turn, 0)
	sc.plate(put.call(Vector3(0, 0.14, 0)), Vector3(3.0, 0.28, 1.6), _shade(CUT, tone * 0.7), 0.02, face)
	sc.plate(put.call(Vector3(0, 0.58, 0)), Vector3(2.5, 0.7, 1.15), _shade(CUT, tone * 0.85), 0.015, face)
	for s in [-1.0, 1.0]:
		for i in 4:         # blind arcading down the long sides
			var p := Vector3(-0.9 + i * 0.6, 0.58, s * 0.585)
			sc.plate(put.call(p), Vector3(0.36, 0.48, 0.03), DARK, 0.0, face)
	if broken:
		# Two halves of a lid, and what was inside went north on its knees.
		sc.plate(put.call(Vector3(-0.8, 0.98, 0.1)), Vector3(1.2, 0.2, 1.35), _shade(CUT, tone), 0.06, Vector3(0.12, turn, 0.1))
		sc.plate(put.call(Vector3(0.95, 0.5, 1.05)), Vector3(1.3, 0.2, 1.35), _shade(CUT, tone), 0.06, Vector3(1.0, turn + 0.2, 0.0))
		sc.plate(put.call(Vector3(0.55, 0.935, 0)), Vector3(1.2, 0.02, 0.85), DARK, 0.0, face)
		return
	sc.plate(put.call(Vector3(0, 1.0, 0)), Vector3(2.75, 0.2, 1.4), _shade(CUT, tone), 0.02, face)
	sc.blob(put.call(Vector3(-0.98, 1.24, 0)), Vector3(0.17, 0.17, 0.15), _shade(CUT, tone * 1.1), 0.08, 4, 8)
	sc.tube([[put.call(Vector3(-0.78, 1.16, 0)), 0.12, 0.1], [put.call(Vector3(-0.55, 1.18, 0)), 0.17, 0.32], [put.call(Vector3(0.1, 1.16, 0)), 0.13, 0.25], [put.call(Vector3(0.85, 1.13, 0)), 0.1, 0.2], [put.call(Vector3(1.05, 1.2, 0)), 0.14, 0.17], [put.call(Vector3(1.15, 1.15, 0)), 0.0, 0.0]], _shade(CUT, tone * 1.1), 8, 0.05)
	for i in 2:              # shut from outside
		var cx := -0.45 + i * 0.95
		_chain(sc, [put.call(Vector3(cx, 0.28, 0.72)), put.call(Vector3(cx, 1.1, 0.76)), put.call(Vector3(cx + 0.06, 1.36, 0.1)), put.call(Vector3(cx, 1.1, -0.76)), put.call(Vector3(cx, 0.28, -0.72))], 0.085)

# Links along a line of points: alternate rings, flat and on edge.
func _chain(sc: Sculpt, points: Array, size: float) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var along := (b - a).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var count := maxi(1, int(a.distance_to(b) / (size * 2.6)))
		for k in count:
			var p := a.lerp(b, (k + 0.5) / count)
			var w := side if k % 2 else side.cross(along)
			sc.tube([[p - along * size * 1.7, size * 0.36, size * 0.36], [p + w * size, size * 0.36, size * 0.36], [p + along * size * 1.7, size * 0.36, size * 0.36], [p - w * size, size * 0.36, size * 0.36], [p - along * size * 1.7, size * 0.36, size * 0.36]], IRON, 3, 0.0)

func _tombs() -> void:
	for t in [[-9.75, 9.75, -0.05], [-9.75, -9.6, 0.04], [18.4, -9.75, PI / 2], [18.4, 9.0, PI / 2 + 0.14], [-9.6, 18.2, 0.0]]:
		_tomb(t[0], t[1], t[2])
	_tomb(9.75, -9.75, -0.08, true)
	# Yours. The lid is off, and the marks on it are on the underside.
	var sc := _in(-1, -1)
	var turn := 0.42
	var basis := Basis(Vector3.UP, turn)
	var put := func(p: Vector3) -> Vector3: return _at(-3.3, 0, -3.1) + basis * p
	var face := Vector3(0, turn, 0)
	sc.plate(put.call(Vector3(0, 0.14, 0)), Vector3(2.8, 0.28, 1.6), _shade(CUT, 0.75), 0.02, face)
	for s in [-1.0, 1.0]:
		sc.plate(put.call(Vector3(0, 0.6, s * 0.56)), Vector3(2.4, 0.75, 0.16), CUT, 0.03, face)
		sc.plate(put.call(Vector3(s * 1.16, 0.6, 0)), Vector3(0.16, 0.75, 1.1), CUT, 0.03, face)
	sc.plate(put.call(Vector3(0, 0.33, 0)), Vector3(2.2, 0.06, 1.0), DARK, 0.0, face)
	sc.blob(put.call(Vector3(0.1, 0.4, 0)), Vector3(0.85, 0.08, 0.36), SHROUD, 0.3, 4, 8)
	_solid(_at(-3.3, 0.5, -3.1), Vector3(2.5, 1.0, 1.3), turn)
	var lid := Vector3(0.95, turn, 0.0)
	var lean := Basis.from_euler(lid)
	var slab: Vector3 = put.call(Vector3(0.1, 0.55, 1.12))
	sc.plate(slab, Vector3(2.6, 0.16, 1.35), _shade(CUT, 0.6), 0.03, lid)
	for hand in 2:          # fingernails, from inside
		for k in 4:
			var p := slab + lean * Vector3(-0.5 + hand * 0.75 + k * 0.07, 0.1, -0.1 - 0.05 * absf(k - 1.5))
			sc.plate(p, Vector3(0.02, 0.012, 0.62 - 0.1 * absf(k - 1.5)), Gore.OLD, 0.1, lid + Vector3(0, 0.06 * hand, 0))
	# The chains that were on it, burst.
	_chain(sc, [put.call(Vector3(-0.9, 0.1, 1.9)), put.call(Vector3(0.0, 0.1, 2.35)), put.call(Vector3(0.9, 0.1, 2.0))], 0.085)
	_chain(sc, [put.call(Vector3(1.5, 0.1, 0.2)), put.call(Vector3(2.0, 0.1, -0.5))], 0.085)

# Burial shelves against a wall: `foot` in level coordinates, `along` the wall, `out` into the room.
func _shelf(foot: Vector3, along: Vector3, out: Vector3, wide: float, rows: int, columns: int, salt: float) -> void:
	var sc := _in(foot.x, foot.z)
	var deep := 0.75
	var tall := 1.15
	var base := _at(foot.x, foot.y, foot.z)
	var size := func(w: float, h: float, d: float) -> Vector3: return along.abs() * w + Vector3.UP * h + out.abs() * d
	_solid(base + Vector3.UP * (rows * tall + 0.2) * 0.5 + out * deep * 0.5, size.call(wide, rows * tall + 0.2, deep))
	sc.plate(base + Vector3.UP * rows * tall * 0.5 + out * 0.06, size.call(wide, rows * tall, 0.1), DARK, 0.0)
	for r in rows + 1:
		sc.plate(base + Vector3.UP * (r * tall + 0.08) + out * deep * 0.5, size.call(wide + 0.2, 0.18, deep + 0.1), _shade(CUT, 0.75 + 0.3 * _rand(r, salt)), 0.015)
	for c in columns + 1:
		sc.plate(base + along * (-wide * 0.5 + wide * c / columns) + Vector3.UP * rows * tall * 0.5 + out * deep * 0.45, size.call(0.24, rows * tall, deep), _shade(CUT, 0.7 + 0.3 * _rand(c, salt + 1.0)), 0.015)
	for r in rows:
		for c in columns:
			var cell := base + along * (-wide * 0.5 + wide * (c + 0.5) / columns) + Vector3.UP * (r * tall + 0.18) + out * deep * 0.5
			var room := wide / columns
			match int(_rand(c * 3.0 + r, salt) * 4.0):
				0:        # skulls, packed
					for k in 5:
						var p := cell + along * (-room * 0.3 + room * 0.15 * k) + out * 0.08 * _rand(k, c)
						sc.blob(p + Vector3.UP * 0.13, Vector3(0.12, 0.14, 0.13), _shade(BONE, 0.6 + 0.5 * _rand(k, r + c)), 0.1, 3, 6)
						for s in [-1.0, 1.0]:
							sc.blob(p + Vector3.UP * 0.14 + out * 0.12 + along * s * 0.045, Vector3(0.03, 0.035, 0.02), DARK, 0.0, 2, 4)
				1:        # someone wrapped, feet to you
					sc.tube([[cell + along * room * -0.36 + Vector3.UP * 0.2, 0.0, 0.0], [cell + along * room * -0.28 + Vector3.UP * 0.2, 0.13, 0.13], [cell + along * room * -0.1 + Vector3.UP * 0.2, 0.2, 0.24], [cell + along * room * 0.2 + Vector3.UP * 0.16, 0.13, 0.17], [cell + along * room * 0.36 + Vector3.UP * 0.18, 0.1, 0.1]], _shade(SHROUD, 0.7 + 0.5 * _rand(c, r)), 7, 0.15)
				2:        # bricked up, and not neatly
					sc.plate(cell + Vector3.UP * 0.43 + out * 0.16, size.call(room - 0.2, 0.95, 0.25), _shade(STONE, 0.9), 0.03)
				_:        # empty
					sc.tube([[cell + along * -0.2 + Vector3.UP * 0.05, 0.03, 0.03], [cell + along * 0.25 + Vector3.UP * 0.05 + out * 0.1, 0.04, 0.04]], BONE, 4, 0.2)

func _bones_in_the_walls() -> void:
	for z in [-18.25, -9.75, 9.75]:
		_shelf(Vector3(WALL, 0, z), Vector3.BACK, Vector3.LEFT, 5.8, 2, 3, z)
	for z in [9.75, 18.25]:
		_shelf(Vector3(-WALL, 0, z), Vector3.BACK, Vector3.RIGHT, 5.8, 2, 3, z + 40.0)
	_shelf(Vector3(-WALL, 0, -9.75), Vector3.BACK, Vector3.RIGHT, 5.8, 2, 3, 71.0)
	_shelf(Vector3(18.25, 0, -WALL), Vector3.RIGHT, Vector3.BACK, 5.8, 2, 3, 12.0)
	_shelf(Vector3(11.2, 0, -WALL), Vector3.RIGHT, Vector3.BACK, 4.0, 2, 2, 15.0)
	_shelf(Vector3(-9.75, 0, WALL), Vector3.RIGHT, Vector3.FORWARD, 5.8, 2, 3, 18.0)
	level._loot(_at(17.2, 0, -18), "energy")

# ---------------------------------------------------------------- the shaft

func _lantern() -> void:
	# The grate at the top of the shaft, and what hangs from it.
	var glow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4.4, 4.4)
	glow.mesh = plane
	glow.material_override = world.glow(Color(0.34, 0.42, 0.44))
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = _at(0, ROOF - 0.06, 0)
	glow.rotation.x = PI
	node.add_child(glow)
	var sc := _in(-1, -1)
	for i in 7:
		var x := -2.1 + i * 0.7
		sc.tube([[_at(x, ROOF - 0.2, -2.3), 0.07, 0.07], [_at(x, ROOF - 0.2, 2.3), 0.07, 0.07]], IRON, 4, 0.0)
	for z in [-1.4, 0.0, 1.4]:
		sc.tube([[_at(-2.3, ROOF - 0.26, z), 0.08, 0.08], [_at(2.3, ROOF - 0.26, z), 0.08, 0.08]], IRON, 4, 0.0)
	# The light that gets down it, thinning out before the floor.
	var beam := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 1.9
	cone.bottom_radius = 3.5
	cone.height = ROOF - 0.4
	cone.radial_segments = 28
	cone.cap_top = false
	cone.cap_bottom = false
	beam.mesh = cone
	beam.material_override = _beam_material()
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = _at(0, (ROOF - 0.4) * 0.5 + FLOOR, 0)
	node.add_child(beam)
	var light := SpotLight3D.new()
	light.position = _at(0, ROOF - 0.5, 0)
	light.rotation.x = -PI / 2
	light.light_color = Color(0.66, 0.82, 0.86)
	light.light_energy = 5.0
	light.spot_range = 19.0
	light.spot_angle = 24.0
	light.spot_attenuation = 0.5
	node.add_child(light)

# ---------------------------------------------------------------- the seals

func _seals() -> void:
	# Three doors shut for good reason: a slab in the arch, iron across it, chains, and a wheel of bone
	# at the crossing. All of it belongs to level.seals and goes when they do.
	for turn in [PI / 2, -PI / 2, PI]:
		# Built in the north door's place, then turned to its own.
		var basis := Basis(Vector3.UP, turn)
		var sc = Sculpt.new(500.0 + turn)
		sc.plate(Vector3(0, 2.4, -WALL - 0.75), Vector3(7.4, 4.9, 0.7), _shade(CUT, 0.72), 0.01)
		for i in 5:        # the slab is five great planks of stone
			sc.plate(Vector3(-2.7 + i * 1.36, 2.35, -WALL - 0.42), Vector3(1.28, 4.7 - 0.1 * (i % 2), 0.16), _shade(CUT, 0.62 + 0.3 * _rand(i, turn)), 0.012)
		for y in [0.75, 2.2, 3.6]:
			sc.plate(Vector3(0, y, -WALL - 0.28), Vector3(6.9 if y < 3.0 else 5.6, 0.3, 0.14), IRON, 0.02)
			for k in 7:
				sc.blob(Vector3((-2.9 + k * 0.97) * (1.0 if y < 3.0 else 0.8), y, -WALL - 0.2), Vector3(0.09, 0.09, 0.07), _shade(IRON, 1.6), 0.0, 2, 6)
		_chain(sc, [Vector3(-3.3, 4.0, -WALL + 0.1), Vector3(-1.5, 2.7, -WALL + 0.18), Vector3(0, 2.0, -WALL + 0.2), Vector3(1.6, 1.2, -WALL + 0.18), Vector3(3.4, 0.5, -WALL + 0.1)], 0.16)
		_chain(sc, [Vector3(3.3, 4.0, -WALL + 0.1), Vector3(1.5, 2.75, -WALL + 0.18), Vector3(0, 2.1, -WALL + 0.2), Vector3(-1.6, 1.25, -WALL + 0.18), Vector3(-3.4, 0.5, -WALL + 0.1)], 0.16)
		var wheel: Array = []
		for i in 17:
			var a := TAU * i / 16.0
			wheel.append([Vector3(cos(a) * 0.82, 2.1 + sin(a) * 0.82, -WALL + 0.16), 0.1, 0.1])
		sc.tube(wheel, BONE, 6, 0.1)
		for i in 8:
			var a := TAU * i / 8.0
			sc.spike(Vector3(cos(a) * 0.9, 2.1 + sin(a) * 0.9, -WALL + 0.16), Vector3(cos(a), sin(a), 0.1) * 0.5, 0.08, BONE, Vector3.ZERO, 4)
		sc.blob(Vector3(0, 2.12, -WALL + 0.24), Vector3(0.3, 0.34, 0.26), BONE, 0.1, 4, 8)
		for s in [-1.0, 1.0]:
			sc.blob(Vector3(s * 0.11, 2.14, -WALL + 0.46), Vector3(0.075, 0.085, 0.05), DARK, 0.0, 2, 6)
		var mesh := MeshInstance3D.new()
		mesh.name = "Seal"
		mesh.mesh = sc.to_mesh()
		mesh.material_override = masonry()
		mesh.position = level.start
		mesh.basis = basis
		mesh.set_meta("whole", true)
		level.seals.add_child(mesh)
		var middle: Vector3 = level.start + basis * Vector3(0, 2.6, -WALL - 0.9)
		level.depths._solid(level.seals, middle, Vector3(7.6, 5.2, 1.4), turn)
		# The stones round the arch stay when the slab goes.
		var spot := func(t: float, y: float) -> Vector3: return level.start + basis * Vector3(t, y, -WALL + 0.22)
		_band(_opening(DOOR_HALF + 0.4, DOOR_SPRING, DOOR_RISE + 0.4, spot), basis * Vector3(0, 0, 0.24), level.start + basis * Vector3(0, 1.6, -WALL), 0.4, _shade(CUT, 1.05), 140.0 + turn)

# ---------------------------------------------------------------- what is left

func _remains() -> void:
	var sc = Sculpt.new(77)
	# You woke in the middle of it: the star is point down to anyone coming from the portal, and the
	# cuts in the paving are still full.
	Profane.seal(sc, _at(0, FLOOR + 0.012, 0), 2.75, Vector3.BACK, Profane.FRESH, 0.13)
	for i in 5:
		var a := PI / 2.0 + i * TAU / 5.0
		_candles(cos(a) * 3.55, FLOOR - 0.02, sin(a) * 3.55, 4)
	# Nailed head down to the piers of the nave, facing you; and to the two behind.
	for s in [-1.0, 1.0]:
		Profane.crucified(sc, _at(s * 5.1, FLOOR, -12.75), Vector3(-s * 0.35, 0, 1).normalized(), 3.0, s)
		Profane.crucified(sc, _at(s * 5.2, FLOOR, 6.75), Vector3(-s * 0.3, 0, 1).normalized(), 3.0, s + 4.0)
	# The goat in its own bay, and the one it was given last.
	var look := Vector3(-1, 0, -0.9).normalized()
	Profane.idol(sc, _at(10.9, FLOOR, 10.4), look)
	_solid(_at(10.9, 1.5, 10.4), Vector3(2.4, 3.0, 2.3), atan2(look.x, look.z))
	Profane.sacrifice(sc, _at(8.3, FLOOR, 8.0), look.cross(Vector3.UP).normalized())
	_solid(_at(8.3, 0.5, 8.0), Vector3(2.4, 1.1, 1.2), atan2(look.x, look.z))
	Profane.seal(sc, _at(8.9, FLOOR + 0.02, 8.6), 2.6, look, Profane.SETTLED, 0.14)
	# Hung in the aisles at all heights, so that the dark between the piers is never empty.
	for h in [[-10.2, 5.2, -5.0, 1.3, 0.4], [-9.3, 5.2, 4.1, 0.9, 2.0], [10.4, 5.2, -4.2, 1.1, -1.2], [17.6, 5.2, 2.6, 1.6, 1.9], [-17.6, 5.2, 4.0, 0.8, 0.9], [2.0, 5.1, 14.6, 1.2, 2.8], [-18.0, 5.2, 13.6, 1.1, 3.9], [18.1, 5.2, -13.6, 1.0, 5.0]]:
		Profane.hanged(sc, _at(h[0], h[1], h[2]), h[3], h[4], h[0])
		Gore.pool(sc, _at(h[0], FLOOR, h[2]), 0.55 + 0.1 * absf(sin(h[0])))
	Profane.hanged(sc, _at(-2.1, ROOF - 0.3, 1.2), 5.6, 0.6, 9.0)
	Profane.hanged(sc, _at(1.5, ROOF - 0.3, -2.2), 7.2, 2.4, 8.0)
	# On the walls of the shaft, over every arch: the only prayers said here.
	Profane.words(sc, "NON SERVIAM", _at(0, 7.1, -5.06), Vector3.RIGHT, Vector3.BACK, 1.25, Profane.SETTLED)
	Profane.words(sc, "HE IS RISEN", _at(0, 7.1, 5.06), Vector3.LEFT, Vector3.FORWARD, 1.25, Profane.SETTLED)
	_inverted(sc, _at(5.06, 7.4, 0), Vector3.BACK, Vector3.LEFT, 2.6)
	_inverted(sc, _at(-5.06, 7.4, 0), Vector3.FORWARD, Vector3.RIGHT, 2.6)
	_inverted(sc, _at(-16, 2.5, 33.92), Vector3.LEFT, Vector3.FORWARD, 1.7)
	# Out of the broken tomb, round the pier and through the portal: the way it went is the way out.
	Profane.smear(sc, [_at(9.2, FLOOR, -11.2), _at(7.9, FLOOR, -13.6), _at(5.6, FLOOR, -16.6), _at(2.6, FLOOR, -18.4), _at(0.9, FLOOR, -21.0), _at(0.4, FLOOR, -24.2)], 0.34)
	Gore.pool(sc, _at(8.7, FLOOR, -11.7), 0.7)
	Gore.pool(sc, _at(-18.4, FLOOR, -10.6), 0.8)       # under the gap in the parapet
	Gore.bones(sc, _at(-18.8, FLOOR, -10.2), 0.9)
	Gore.bones(sc, _at(20.2, FLOOR, -13.9), 1.0)
	Profane.smear(sc, [_at(-16.6, FLOOR, 21.4), _at(-16.9, FLOOR, 25.0), _at(-18.2, FLOOR, 29.4)], 0.3)
	Gore.cage(sc, _at(2.4, ROOF - 0.3, 2.2), 6.4)      # in the shaft, turning against the light
	Gore.cage(sc, _at(-10.0, ROOF - 0.2, -18.6), 3.2)
	for s in [-1.0, 1.0]:
		Profane.runs(sc, _at(s * 1.0, DOOR_SPRING + DOOR_RISE + 0.3, -WALL + 1.13), Vector3.RIGHT, Vector3.BACK, 1.7, 1.3, 26)
		Profane.runs(sc, _at(s * 4.85, 4.0, -WALL + 0.04), Vector3.RIGHT, Vector3.BACK, 1.5, 3.4, 22)
	var mesh := Gore.node_for(sc, "HallGore")
	node.add_child(mesh)

# A cross the wrong way up, daubed on a wall.
func _inverted(sc, middle: Vector3, right: Vector3, out: Vector3, tall: float) -> void:
	var up := Vector3.UP * tall * 0.5
	var o := out * 0.03
	Profane._line(sc, middle + up + o, middle - up + o, right, tall * 0.1, Profane.SETTLED)
	Profane._line(sc, middle - up * 0.45 - right * tall * 0.3 + o, middle - up * 0.45 + right * tall * 0.3 + o, Vector3.UP, tall * 0.1, Profane.SETTLED)
	for i in 6:
		var x := (i - 2.5) * tall * 0.1
		Profane._line(sc, middle - up * 0.5 + right * x + o, middle - up * (0.9 + 0.5 * _rand(i, tall)) + right * x + o, right, tall * 0.02, Profane.SETTLED)

# ---------------------------------------------------------------- light

func _lamp(p: Vector3, colour: Color, energy: float, reach: float, steady := false, shadow := false) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_color = colour
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.1
	lamp.shadow_enabled = shadow
	lamp.shadow_bias = 0.12
	lamp.shadow_normal_bias = 2.5
	lamp.set_meta("energy", energy)
	lamp.set_meta("steady", steady)
	node.add_child(lamp)
	level.lights.append(lamp)

func _flame(p: Vector3, size: float) -> void:
	var flame := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size * 1.7)
	quad.center_offset = Vector3(0, size * 0.75, 0)
	flame.mesh = quad
	flame.material_override = _flame_material()
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.position = p
	node.add_child(flame)

# A clutch of candles, all heights, run together at the foot.
func _candles(x: float, y: float, z: float, count: int) -> void:
	var sc := _in(x, z)
	for i in count:
		var a := i * 2.4
		var r := 0.09 + 0.055 * i
		var p := _at(x + cos(a) * r, y, z + sin(a) * r)
		var tall := 0.12 + 0.28 * _rand(i, x + z)
		sc.tube([[p, 0.07, 0.07], [p + Vector3.UP * 0.04, 0.045, 0.045], [p + Vector3.UP * tall, 0.035, 0.035]], Color(0.42, 0.36, 0.25, 0.3), 6, 0.1)
		_flame(p + Vector3.UP * tall, 0.085)

func _brazier(x: float, z: float) -> void:
	var sc := _in(x, z)
	_solid(_at(x, 0.6, z), Vector3(1.0, 1.2, 1.0))
	for k in 3:
		var a := k * TAU / 3.0 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		sc.tube([[_at(x, 0, z) + d * 0.62, 0.05, 0.05], [_at(x, 0.5, z) + d * 0.22, 0.05, 0.05], [_at(x, 0.95, z) + d * 0.5, 0.05, 0.05], [_at(x, 1.4, z) + d * 0.66, 0.0, 0.0]], IRON, 5, 0.0)
	sc.tube([[_at(x, 0.72, z), 0.1, 0.1], [_at(x, 0.8, z), 0.36, 0.36], [_at(x, 1.05, z), 0.56, 0.56], [_at(x, 1.12, z), 0.58, 0.58], [_at(x, 1.06, z), 0.48, 0.48]], _shade(IRON, 1.3), 10, 0.03)
	for k in 9:
		var a := k * 2.4
		sc.blob(_at(x + cos(a) * 0.05 * k, 1.08, z + sin(a) * 0.05 * k), Vector3(0.12, 0.08, 0.1), Color(0.9, 0.2, 0.03, 0.0) if k % 3 else DARK, 0.3, 2, 5)
	_flame(_at(x, 1.02, z), 0.95)
	_flame(_at(x + 0.16, 1.02, z + 0.1), 0.62)
	_flame(_at(x - 0.18, 1.02, z - 0.06), 0.55)

func _lamps() -> void:
	var fire := Color(1.0, 0.52, 0.2)
	var tallow := Color(1.0, 0.66, 0.34)
	for s in [-1.0, 1.0]:
		_brazier(s * 5.1, -19.6)
		_lamp(_at(s * 4.7, 2.15, -19.2), fire, 5.0, 17.0, true, true)
	# The gallery, the cell and the shelves: small lights where there is something to find.
	_candles(-21.6, 4.5, -19.6, 7)
	_lamp(_at(-21.2, 5.6, -19.0), tallow, 3.0, 12.0)
	_candles(-12.5, 0.0, 33.2, 6)
	_candles(-19.7, 0.55, 28.2, 4)
	_lamp(_at(-16.2, 1.7, 31.6), tallow, 3.2, 13.0)
	_candles(20.6, 0.0, -20.6, 6)
	_lamp(_at(19.9, 1.3, -19.6), tallow, 2.6, 10.0)
	# A few stubs at the foot of each seal: someone still tends them, and none of them lights a way.
	for p in [[20.9, 2.6], [-20.9, 2.6]]:
		_candles(p[0], 0.0, p[1], 5)
		_lamp(_at(p[0] * 0.97, 1.0, p[1] * 0.8), tallow, 2.2, 9.0)
	# The goat's are red.
	for c in [[8.6, 11.6], [12.3, 8.4], [6.4, 8.4], [9.0, 5.9]]:
		_candles(c[0], 0.0, c[1], 5)
	_lamp(_at(8.4, 2.3, 8.6), Color(1.0, 0.2, 0.07), 4.0, 9.0, true)
	_lamp(_at(0, 0.9, 1.6), Color(1.0, 0.36, 0.14), 1.6, 8.0)
	_candles(2.9, 0.0, 21.0, 5)
	_lamp(_at(2.4, 1.0, 20.2), tallow, 2.2, 9.0)

# ---------------------------------------------------------------- materials

static var stone: ShaderMaterial
static var fire_material: ShaderMaterial
static var beam_material: ShaderMaterial

# Everything in the room is one lit stone, told apart by vertex colour; alpha says how it is worked.
static func masonry() -> ShaderMaterial:
	if stone == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
uniform vec3 tint = vec3(1.0);
uniform float madness = 0.0;      // sky/hell_visions.gd: how far gone you are
uniform float floor_y = 0.0;
varying vec3 p;
varying vec3 wn;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The room breathes. One field for every stone, so nothing comes apart; the floor lies still.
	float free = smoothstep(0.4, 3.0, p.y - floor_y) * madness;
	float lung = sin(TIME * 1.15 + p.z * 0.16);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(sin(p.y * 0.9 + TIME * 0.6) * 0.05, -0.1 * lung, cos(p.y * 0.8 + p.x * 0.3 + TIME * 0.5) * 0.05)) * free;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float h3(vec3 q) { q = fract(q * vec3(0.1031, 0.1130, 0.0973)); q += dot(q, q.yzx + 19.19); return fract((q.x + q.y) * q.z); }
float noise(vec3 q) {
	vec3 i = floor(q); vec3 f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void fragment() {
	vec3 a = abs(wn);
	float big = noise(p * 0.45);
	float mid = noise(p * 2.1);
	float fine = noise(p * 9.0);
	float joint = 1.0;
	float away = length(VERTEX);
	float block = 0.5;
	float eye = 0.0; vec3 eye_tone = vec3(0.0); float eye_glow = 0.0;
	bool flat_up = a.y > 0.7;
	if (COLOR.a > 0.9) {                         // walls and drums: courses, broken joint
		vec2 q = vec2(a.x > a.z ? p.z : p.x, p.y) * vec2(0.85, 1.9);
		float row = floor(q.y);
		q.x = q.x + 0.5 * mod(row, 2.0) + 0.23 * h3(vec3(row, 3.0, 1.0));
		vec2 e = min(fract(q), 1.0 - fract(q)) / vec2(0.85, 1.9);
		joint = smoothstep(0.004, 0.034, min(e.x, e.y) - 0.014 * mid);
		block = h3(vec3(floor(q.x), row, 7.0));
		// Some of the blocks are looking at you.
		float odd = h3(vec3(floor(q.x), row, 23.0));
		if (odd > 0.9 && madness > 0.25) {
			float wake = smoothstep(0.25 + (odd - 0.9) * 5.0, 0.4 + (odd - 0.9) * 5.0, madness);
			float blink = smoothstep(0.0, 0.08, abs(fract(TIME * (0.07 + odd * 0.09) + odd * 37.0) - 0.5) - 0.02);
			vec2 l = (fract(q) - 0.5) / vec2(0.85, 1.9);
			vec3 to = CAMERA_POSITION_WORLD - p;
			vec2 look = normalize(vec3(a.x > a.z ? to.z : to.x, to.y, 2.0 + 0.0 * odd)).xy;
			float lid = 0.15 * (1.0 - pow(min(abs(l.x) / 0.3, 1.0), 2.0)) * wake * blink;
			eye = smoothstep(0.0, 0.012, lid - abs(l.y)) * step(abs(l.x), 0.3);
			float r = length(l - look * vec2(0.13, 0.06));
			float veins2 = smoothstep(0.42, 0.5, noise(vec3(l * 34.0, odd * 9.0))) * smoothstep(0.08, 0.3, r);
			eye_tone = mix(vec3(0.46, 0.4, 0.3), vec3(0.4, 0.02, 0.01), veins2 * 0.8);
			eye_tone = mix(eye_tone, vec3(0.5, 0.17, 0.01), smoothstep(0.098, 0.088, r));
			eye_tone = mix(eye_tone, vec3(0.002), smoothstep(0.018, 0.01, abs((l - look * vec2(0.13, 0.06)).x)) * smoothstep(0.085, 0.075, r));   // a goat would have it lying down
			eye_glow = smoothstep(0.1, 0.06, r) * 0.5 + 0.07;
			joint = mix(joint, 0.0, smoothstep(0.05, 0.0, abs(abs(l.y) - lid)) * wake * step(abs(l.x), 0.32) * 0.8);
		}
	} else if (COLOR.a > 0.7 && flat_up) {       // paving: long flags, laid across
		vec2 q = p.xz * vec2(0.62, 1.05);
		float row = floor(q.y);
		q.x = q.x + 0.37 * h3(vec3(row, 5.0, 2.0)) + 0.5 * mod(row, 2.0);
		vec2 e = min(fract(q), 1.0 - fract(q)) / vec2(0.62, 1.05);
		joint = smoothstep(0.004, 0.032, min(e.x, e.y) - 0.015 * mid);
		block = h3(vec3(floor(q.x), row, 11.0));
	}
	joint = mix(joint, 0.82, smoothstep(45.0, 130.0, away));      // too far to see a joint: no shimmer
	vec3 tone = COLOR.rgb * tint * (0.66 + 0.32 * block + 0.3 * mid + 0.16 * (fine - 0.5));
	tone = mix(tone, tone * vec3(0.72, 0.8, 0.7), smoothstep(0.5, 0.8, big) * 0.6);
	// Water has been coming down these walls for a long time.
	float run = noise(vec3(p.x * 2.6, p.y * 0.16, p.z * 2.6)) * (1.0 - a.y);
	float damp = smoothstep(0.52, 0.78, run) + (flat_up ? smoothstep(0.55, 0.75, big) : 0.0);
	tone *= 1.0 - 0.42 * clamp(damp, 0.0, 1.0);
	tone *= mix(0.5, 1.0, joint);
	float wet = clamp(damp, 0.0, 1.0) * joint;
	if (madness > 0.02) {
		// Veins under the face of the stone, filling on the beat; and blood out of the joints, coming down.
		float ridge = 1.0 - abs(noise(p * 1.35 + vec3(0.0, 3.0, 0.0)) * 2.0 - 1.0);
		float fork = 1.0 - abs(noise(p * 3.1) * 2.0 - 1.0);
		float beat = 0.55 + 0.45 * pow(max(0.0, sin(TIME * 3.3)), 3.0);
		float vein = smoothstep(0.9, 0.985, max(ridge, fork * 0.97)) * smoothstep(0.2, 0.75, madness);
		tone = mix(tone, vec3(0.16, 0.012, 0.018) * (0.6 + beat), vein * 0.8);
		float fall = noise(vec3(p.x * 5.5, p.y * 0.42 + TIME * 0.16, p.z * 5.5)) * (1.0 - a.y) + 0.12 * noise(p * vec3(14.0, 1.0, 14.0));
		float seep = smoothstep(1.02 - madness * 0.5, 1.1 - madness * 0.5, fall);
		tone = mix(tone, vec3(0.13, 0.006, 0.008), seep);
		wet = max(wet, seep);
	}
	tone = mix(tone, eye_tone, eye);
	ALBEDO = tone;
	ROUGHNESS = mix(mix(0.94, 0.5, wet), 0.12, eye);
	SPECULAR = 0.35;
	if (COLOR.a < 0.1) EMISSION = COLOR.rgb;
	EMISSION += eye_tone * eye * eye_glow;
	// Chisel marks and joints as relief, taken from the picture itself.
	float height = joint * 0.035 + fine * 0.014 + mid * 0.022 + block * 0.012;
	vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL); vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	float far = 1.0 - smoothstep(9.0, 24.0, length(VERTEX));
	vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2) * far;
	if (abs(det) > 1e-9) NORMAL = normalize(abs(det) * NORMAL - grad);
}
"""
		stone = ShaderMaterial.new()
		stone.shader = shader
	return stone

# The same stone for the plain boxes of the passages beyond, which carry no colours of their own.
static var tinted := {}
static func stone_of(tint: Vector3) -> ShaderMaterial:
	if not tinted.has(tint):
		var made: ShaderMaterial = masonry().duplicate()
		made.set_shader_parameter("tint", tint)
		tinted[tint] = made
	return tinted[tint]

# How mad the stones are: 0 as built, 1 all eyes.
static func set_madness(amount: float, floor_height: float) -> void:
	for made in [masonry()] + tinted.values():
		made.set_shader_parameter("madness", amount)
		made.set_shader_parameter("floor_y", floor_height)

static func _flame_material() -> ShaderMaterial:
	if fire_material == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying float seed;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	seed = fract(at.x * 3.71 + at.z * 1.93) * 20.0;
	vec3 look = normalize(vec3(INV_VIEW_MATRIX[3].x - at.x, 0.0, INV_VIEW_MATRIX[3].z - at.z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(cross(vec3(0,1,0), look), 0), vec4(0,1,0,0), vec4(look, 0), MODEL_MATRIX[3]);
}
float h(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5); }
float n(vec2 q) { vec2 i = floor(q), f = fract(q); f = f*f*(3.0-2.0*f); return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * 1.6 + seed;
	float x = (UV.x - 0.5) * 2.0;
	x += (n(vec2(up * 3.0 - t * 2.0, seed)) - 0.5) * 0.9 * up;
	float wide = 0.62 * sqrt(max(0.0, sin(3.1416 * pow(up, 0.62)))) * (1.0 - 0.45 * up);
	float lick = n(vec2(x * 3.0 + seed, up * 4.0 - t * 3.2));
	float body = smoothstep(wide, wide * 0.25, abs(x)) * smoothstep(0.05, 0.45, lick + 0.75 - up);
	float core = smoothstep(wide * 0.6, 0.0, abs(x)) * (1.0 - smoothstep(0.1, 0.65, up));
	ALBEDO = mix(vec3(0.95, 0.2, 0.025), vec3(1.0, 0.72, 0.3), core) * body * 1.25;
	ALPHA = body;
}
"""
		fire_material = ShaderMaterial.new()
		fire_material.shader = shader
	return fire_material

static func _beam_material() -> ShaderMaterial:
	if beam_material == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float fall = smoothstep(1.0, 0.1, UV.y * 2.0);
	// Inside it there is nothing to see: only a beam you stand outside of is a beam.
	float close = smoothstep(1.5, 6.0, length(VERTEX));
	ALBEDO = vec3(0.5, 0.64, 0.68);
	ALPHA = edge * fall * close * 0.085;
}
"""
		beam_material = ShaderMaterial.new()
		beam_material.shader = shader
	return beam_material
