extends RefCounted
# A bag of far geometry poured into one mesh: one draw call for a whole layer of scenery. Vertex colour
# carries the colour, its alpha the kind of surface (horizon/far.gdshader), UV the window grid in metres
# or a lamp's phase, UV2 a lamp's corner.

const GROUND := 0.0
const WALL := 0.2
const LAMP := 0.4
const BEACON := 0.6
const STROBE := 0.8
const AD := 1.0

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var index := PackedInt32Array()
# The window style of the building being poured (0..1, horizon/far.gdshader picks the facade from it).
var style := 0.0

func size() -> int:
	return verts.size()

func _v(p: Vector3, n: Vector3, c: Color, uv: Vector2, uv2 := Vector2.ZERO) -> int:
	verts.append(p)
	normals.append(n)
	colours.append(c)
	uvs.append(uv)
	uv2s.append(uv2)
	return verts.size() - 1

# a b c d counter-clockwise seen from the side the normal points to.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, kind: float, uva := Vector2.ZERO, uvc := Vector2.ZERO, n := Vector3.ZERO) -> void:
	if n == Vector3.ZERO:
		n = (b - a).cross(d - a).normalized()
	var k := Color(col.r, col.g, col.b, kind)
	var s2 := Vector2(style, 0.0) if kind == WALL else Vector2.ZERO
	var i := _v(a, n, k, uva, s2)
	_v(b, n, k, Vector2(uvc.x, uva.y), s2)
	_v(c, n, k, uvc, s2)
	_v(d, n, k, Vector2(uva.x, uvc.y), s2)
	index.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

# A quad with a normal and a colour at each corner, for smooth ground (ridges, islands).
func quad4(p: Array, n: Array, c: Array, kind: float) -> void:
	var i := verts.size()
	for k in 4:
		var col: Color = c[k]
		_v(p[k], n[k], Color(col.r, col.g, col.b, kind), Vector2.ZERO)
	index.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

# A grid of points (rows of columns) as smooth ground: normals from the neighbours, one colour per point.
# `wrap` joins the last column to the first (a ring).
func sheet(grid: Array, colours: Array, wrap: bool, kind := GROUND) -> void:
	var rows := grid.size()
	var cols: int = grid[0].size()
	var normals_at := []
	for j in rows:
		var line := []
		for s in cols:
			var l: Vector3 = grid[j][(s - 1 + cols) % cols] if (wrap or s > 0) else grid[j][s]
			var r: Vector3 = grid[j][(s + 1) % cols] if (wrap or s < cols - 1) else grid[j][s]
			var d: Vector3 = grid[maxi(j - 1, 0)][s]
			var u: Vector3 = grid[mini(j + 1, rows - 1)][s]
			var nn := (r - l).cross(u - d)
			if nn.y < 0.0:
				nn = -nn
			line.append(nn.normalized() if nn.length() > 0.0001 else Vector3.UP)
		normals_at.append(line)
	var span := cols if wrap else cols - 1
	for j in rows - 1:
		for s in span:
			var t := (s + 1) % cols
			quad4([grid[j][s], grid[j][t], grid[j + 1][t], grid[j + 1][s]],
				[normals_at[j][s], normals_at[j][t], normals_at[j + 1][t], normals_at[j + 1][s]],
				[colours[j][s], colours[j][t], colours[j + 1][t], colours[j + 1][s]], kind)

func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, kind := GROUND) -> void:
	var n := (b - a).cross(c - a).normalized()
	var k := Color(col.r, col.g, col.b, kind)
	var i := _v(a, n, k, Vector2.ZERO)
	_v(b, n, k, Vector2.ZERO)
	_v(c, n, k, Vector2.ZERO)
	index.append_array([i, i + 1, i + 2])

# An upright box on the ground at `foot`, turned by yaw, with windows on its walls when kind is WALL.
# u0 shifts the window grid so neighbours do not share a pattern. No floor: nobody looks up at it.
func box(foot: Vector3, w: float, d: float, h: float, yaw: float, col: Color, kind := WALL, u0 := 0.0, roof := Color(-1, 0, 0)) -> void:
	var b := Basis(Vector3.UP, yaw)
	var x := b.x * (w * 0.5)
	var z := b.z * (d * 0.5)
	var up := Vector3.UP * h
	var c := [foot - x - z, foot + x - z, foot + x + z, foot - x + z]
	var widths := [w, d, w, d]
	var u := u0
	for i in 4:
		var a: Vector3 = c[i]
		var e: Vector3 = c[(i + 1) % 4]
		# Outward faces: walk the corners clockwise from above, so a -> e -> up is outward.
		quad(e, a, a + up, e + up, col, kind, Vector2(u + widths[i], 0.0), Vector2(u, h))
		u += widths[i] + 1.7
	var top: Color = col.darkened(0.25) if roof.r < 0.0 else roof
	quad(c[0] + up, c[3] + up, c[2] + up, c[1] + up, top, GROUND)

# A round tower from a profile of [radius, height] rings, bottom first.
func lathe(foot: Vector3, rings: Array, sides: int, col: Color, kind := GROUND, bands := []) -> void:
	for r in rings.size() - 1:
		var r0: float = rings[r][0]
		var r1: float = rings[r + 1][0]
		var y0: float = rings[r][1]
		var y1: float = rings[r + 1][1]
		var c: Color = col
		for band in bands:
			if (y0 + y1) * 0.5 >= band[0] and (y0 + y1) * 0.5 < band[1]:
				c = band[2]
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var p0 := foot + Vector3(sin(a0) * r0, y0, cos(a0) * r0)
			var p1 := foot + Vector3(sin(a1) * r0, y0, cos(a1) * r0)
			var p2 := foot + Vector3(sin(a1) * r1, y1, cos(a1) * r1)
			var p3 := foot + Vector3(sin(a0) * r1, y1, cos(a0) * r1)
			var n := Vector3(sin((a0 + a1) * 0.5), (r0 - r1) / maxf(y1 - y0, 0.01), cos((a0 + a1) * 0.5)).normalized()
			quad(p0, p1, p2, p3, c, kind, Vector2(TAU * r0 * s / sides + 0.0, y0), Vector2(TAU * r0 * (s + 1) / sides, y1), n)

# A four-sided pyramid on a roof (yaw-turned), for crowns.
func pyramid(foot: Vector3, w: float, d: float, h: float, yaw: float, col: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var x := b.x * (w * 0.5)
	var z := b.z * (d * 0.5)
	var c := [foot - x - z, foot + x - z, foot + x + z, foot - x + z]
	var apex := foot + Vector3.UP * h
	for i in 4:
		tri(c[(i + 1) % 4], c[i], apex, col)

# A thin bar from a to b, square in section: masts, jibs, pylons.
func bar(a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized() * width * 0.5
	var up := side.cross(along).normalized() * width * 0.5
	var c := [side + up, -side + up, -side - up, side - up]
	for i in 4:
		var p: Vector3 = c[i]
		var q: Vector3 = c[(i + 1) % 4]
		quad(a + p, a + q, b + q, b + p, col, GROUND)

# A lamp that stays a couple of pixels wide however far away it is.
func lamp(at: Vector3, col: Color, kind := LAMP, phase := 0.0) -> void:
	var k := Color(col.r, col.g, col.b, kind)
	var i := _v(at, Vector3.UP, k, Vector2(phase, 0), Vector2(-1, -1))
	_v(at, Vector3.UP, k, Vector2(phase, 0), Vector2(1, -1))
	_v(at, Vector3.UP, k, Vector2(phase, 0), Vector2(1, 1))
	_v(at, Vector3.UP, k, Vector2(phase, 0), Vector2(-1, 1))
	index.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	if verts.is_empty():
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

func commit(parent: Node3D, label: String, material: Material) -> MeshInstance3D:
	if verts.is_empty():
		return null
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh()
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# The lamps are pulled out to the camera in the shader, so the box must not cull them.
	node.extra_cull_margin = 400.0
	parent.add_child(node)
	return node
