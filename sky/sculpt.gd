extends RefCounted
# Faceted anatomy for the creatures of Hell: connected tubes (spines, limbs, horns, claws), lumpy blobs
# (ribcages, skulls, sacs) and rough plates (armour), with every vertex placed and jittered on purpose.
# Triangles are not shared, so each face is flat and catches the light on its own: that is the look.
# Vertex colour: rgb is the material, alpha picks what it is (1 hide and bone, ~0.7 wet tissue, 0 ember).
# Everything is deterministic: the same call builds the same mesh.

var points := PackedVector3Array()
var colours := PackedColorArray()
var salt := 1.0

func _init(seed_value: float = 1.0) -> void:
	salt = seed_value

func _hash(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233 + salt * 3.7) * 43758.5453, 1.0)

func _jit(a: int, b: int, amount: float) -> float:
	return (_hash(float(a), float(b)) - 0.5) * 2.0 * amount

# A triangle, wound so that its front faces away from `inside`.
func _tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, inside: Vector3) -> void:
	var cross := (b - a).cross(c - a)
	if cross.length_squared() < 1e-10:
		return
	# Godot's front faces run clockwise: the geometric normal points inward on a visible face.
	if cross.dot((a + b + c) / 3.0 - inside) > 0.0:
		var swap := b
		b = c
		c = swap
		var swap_colour := cb
		cb = cc
		cc = swap_colour
	points.append_array([a, b, c])
	colours.append_array([ca, cb, cc])

# A lofted tube through path points [position, radius_x, radius_y, (colour)]. A radius of 0 makes a tip.
func tube(path: Array, colour: Color, sides: int = 6, rough: float = 0.0, twist: float = 0.0) -> void:
	var rings: Array = []
	var shades: Array = []
	var previous := Vector3.ZERO
	var middle := Vector3.ZERO
	for item in path:
		middle += item[0]
	middle /= path.size()
	for i in path.size():
		var here: Vector3 = path[i][0]
		var behind: Vector3 = path[maxi(i - 1, 0)][0]
		var ahead: Vector3 = path[mini(i + 1, path.size() - 1)][0]
		var along := (ahead - behind).normalized()
		if along == Vector3.ZERO:
			along = Vector3.UP
		var side: Vector3
		if i == 0:
			var reference := Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP
			side = (reference - along * reference.dot(along)).normalized()
		else:
			side = (previous - along * previous.dot(along)).normalized()
			if side == Vector3.ZERO:
				side = along.cross(Vector3.UP).normalized()
		previous = side
		var up := along.cross(side)
		var ring := PackedVector3Array()
		for k in sides:
			var angle := TAU * k / sides + twist * i
			var wobble := 1.0 + _jit(i, k, rough)
			ring.append(here + (side * cos(angle) * path[i][1] + up * sin(angle) * path[i][2]) * wobble)
		rings.append(ring)
		shades.append(path[i][3] if path[i].size() > 3 else colour)
	for i in rings.size() - 1:
		var centre: Vector3 = (path[i][0] + path[i + 1][0]) * 0.5
		for k in sides:
			var k2 := (k + 1) % sides
			_tri(rings[i][k], rings[i][k2], rings[i + 1][k2], shades[i], shades[i], shades[i + 1], centre)
			_tri(rings[i][k], rings[i + 1][k2], rings[i + 1][k], shades[i], shades[i + 1], shades[i + 1], centre)
	for end in [0, rings.size() - 1]:
		var centre: Vector3 = path[end][0]
		if path[end][1] + path[end][2] < 0.004:
			continue
		var ring: PackedVector3Array = rings[end]
		for k in sides:
			_tri(centre, ring[k], ring[(k + 1) % sides], shades[end], shades[end], shades[end], middle)

# Horizontal sections for faces, shoe lasts and armour. Unlike tube(), a
# forward offset of the next section does not rotate this section's plane.
func loft(path: Array, colour: Color, sides := 16) -> void:
	var previous := []
	var last: Vector3
	var last_colour := colour
	for row in path.size():
		var section: Array = path[row]
		var centre: Vector3 = section[0]
		var tint: Color = section[3] if section.size() > 3 else colour
		var ring := []
		for i in sides:
			var a := TAU * i / sides
			ring.append(centre + Vector3(sin(a) * section[1], 0, -cos(a) * section[2]))
		if not previous.is_empty():
			var inside := (last + centre) * 0.5
			for i in sides:
				var j := (i + 1) % sides
				_tri(previous[i], previous[j], ring[j], last_colour, last_colour, tint, inside)
				_tri(previous[i], ring[j], ring[i], last_colour, tint, tint, inside)
				if row == 1:
					_tri(last, previous[j], previous[i], last_colour, last_colour, last_colour, inside)
				if row == path.size() - 1:
					_tri(centre, ring[i], ring[j], tint, tint, tint, inside)
		last = centre
		previous = ring
		last_colour = tint

# A lumpy ellipsoid, tilted by `turn`: skulls, ribcages, sacs, knuckles.
func blob(centre: Vector3, radii: Vector3, colour: Color, rough: float = 0.1, rings: int = 4, sides: int = 7, turn: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis.from_euler(turn)
	var path: Array = []
	for i in rings + 1:
		var u := -1.0 + 2.0 * i / rings
		var shrink := sqrt(maxf(0.0, 1.0 - u * u))
		path.append([centre + basis * Vector3(0, u * radii.y, 0), radii.x * shrink, radii.z * shrink])
	# tube() frames its rings from the path, so a tilted blob stays round.
	tube(path, colour, sides, rough, 0.35)

# A horn, claw, tooth or spine: tapers to a point, bending by `bend` (added along its length squared).
func spike(base: Vector3, reach: Vector3, radius: float, colour: Color, bend: Vector3 = Vector3.ZERO, sides: int = 4, flat: float = 1.0) -> void:
	var path: Array = []
	for i in 5:
		var u := i / 4.0
		path.append([base + reach * u + bend * u * u, radius * (1.0 - u) * (1.0 - 0.25 * u), radius * flat * (1.0 - u)])
	path[4][1] = 0.0
	path[4][2] = 0.0
	tube(path, colour, sides, 0.0)

# A rough slab: armour plates, ribs, teeth rows. `turn` tilts it; the corners are jittered.
func plate(centre: Vector3, size: Vector3, colour: Color, rough: float = 0.12, turn: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis.from_euler(turn)
	var corners: Array = []
	for i in 8:
		var sx := -1.0 if (i & 1) == 0 else 1.0
		var sy := -1.0 if (i & 2) == 0 else 1.0
		var sz := -1.0 if (i & 4) == 0 else 1.0
		var j := Vector3(_jit(i, 1, rough), _jit(i, 2, rough), _jit(i, 3, rough))
		corners.append(centre + basis * (Vector3(sx, sy, sz) * size * 0.5 * (Vector3.ONE + j)))
	var faces := [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
	for face in faces:
		_tri(corners[face[0]], corners[face[1]], corners[face[2]], colour, colour, colour, centre)
		_tri(corners[face[0]], corners[face[2]], corners[face[3]], colour, colour, colour, centre)

# A wing or hide membrane: a fan between a root and an outer edge of points. Two-sided.
func sheet(root: Vector3, edge: Array, colour: Color, thick: float = 0.04) -> void:
	for i in edge.size() - 1:
		var a: Vector3 = edge[i]
		var b: Vector3 = edge[i + 1]
		var lift := Vector3(0, thick, 0)
		_tri(root, a, b, colour, colour, colour, root - lift)
		_tri(root + lift * 0.0, b + lift, a + lift, colour, colour, colour, root + lift * 8.0)

# Another sculpt, mirrored across x (the other side of the body, or a different one: pass your own).
func add_mirrored(other: RefCounted) -> void:
	var n: int = other.points.size()
	for i in range(0, n, 3):
		var a: Vector3 = other.points[i]
		var b: Vector3 = other.points[i + 1]
		var c: Vector3 = other.points[i + 2]
		points.append_array([Vector3(-a.x, a.y, a.z), Vector3(-c.x, c.y, c.z), Vector3(-b.x, b.y, b.z)])
		colours.append_array([other.colours[i], other.colours[i + 2], other.colours[i + 1]])

func add(other: RefCounted) -> void:
	points.append_array(other.points)
	colours.append_array(other.colours)

# The mesh, with the origin moved to `pivot`.
func to_mesh(pivot: Vector3 = Vector3.ZERO, smooth: bool = false) -> ArrayMesh:
	var out_points := PackedVector3Array()
	var normals := PackedVector3Array()
	var accumulated := {}
	var keys: Array[Vector3i] = []
	for i in range(0, points.size(), 3):
		var a := points[i] - pivot
		var b := points[i + 1] - pivot
		var c := points[i + 2] - pivot
		var normal := -(b - a).cross(c - a).normalized()
		out_points.append_array([a, b, c])
		if not smooth:
			normals.append_array([normal, normal, normal])
			continue
		for point in [a, b, c]:
			var key := Vector3i((point * 100000.0).round())
			keys.append(key)
			accumulated[key] = accumulated.get(key, Vector3.ZERO) + normal
			normals.append(normal)
	if smooth:
		for i in normals.size():
			normals[i] = accumulated[keys[i]].normalized()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = out_points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colours
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return made
