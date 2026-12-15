extends RefCounted
# A ring cage in torso space. Arms start on open loops in the rib cage and the two
# legs share a saddle. The existing animated pivots drive a flat skin palette.
const BONES := ["hips", "torso", "r_shoulder", "r_elbow", "l_shoulder", "l_elbow",
	"r_hip", "r_knee", "l_hip", "l_knee", "r_bust", "l_bust", "r_glute", "l_glute"]
const ORIGIN := Vector3(0, 0.88, 0)
static var cache := {}
var points := PackedVector3Array()
var normals := PackedVector3Array()
var joints := []
var faces := []
var emitted := {}
var hems := []
var positions := PackedVector3Array()
var shades := PackedColorArray()
var directions := PackedVector3Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var indices := PackedInt32Array()
var p: Dictionary
var look: Array
var skin: Color
var cloth: Color
var trim: Color
var top: int
var bottom: int

static func socket(frame: Dictionary) -> float:
	return 0.232 * frame.wide * frame.shoulder

# Lateral centre, height and forward relief in metres relative to the torso.
# Keep the same attachment under animation even for stacked extreme presets.
static func chest(frame: Dictionary) -> Vector3:
	var size := log(1.0 + frame.bust)
	var load_factor := size / (size + 1.0)
	return Vector3((0.068 + 0.024 * load_factor) * frame.wide,
		0.229 - 0.068 * load_factor, 0.017 + 0.14 * size / (1.0 + 0.24 * size))

static func hip(frame: Dictionary) -> float:
	return 0.096 * frame.wide * (1.0 + 0.47 * log(frame.hip) + 0.12 * (frame.thigh - 1.0))

static func attach(rig: Node3D, parts: Dictionary, outfit: Array, frame: Dictionary, colour: Color, fabric: Color, edge: Color, material: Material, adult: bool) -> void:
	var skeleton := Skeleton3D.new()
	skeleton.name = "AnatomyRig"
	skeleton.position = ORIGIN
	rig.add_child(skeleton)
	var bind := Skin.new()
	for key in BONES:
		var i := skeleton.add_bone(key)
		# Elbows have a carry pose at build time. Bind to the straight arm.
		var at := _relative(parts[key], rig).origin
		if key.ends_with("_elbow"):
			at = Vector3(socket(frame) * (1 if key == "r_elbow" else -1), 0.10, 0)
		bind.add_bind(i, Transform3D(Basis.IDENTITY, -at))
	var body := MeshInstance3D.new()
	body.name = "ConnectedAnatomy"
	skeleton.add_child(body)
	body.skeleton = NodePath("..")
	body.skin = bind
	# Heads, backs, team colours, height scale and spring settings never change this mesh.
	var detailed: bool = adult and outfit[0] in [5, 6, 7, 8, 9] and outfit[16] == 11
	var id := str([detailed, outfit[0], outfit[3], outfit[4], outfit[6], outfit.slice(16, 20),
		outfit.slice(22, 29), outfit[30], outfit[31]])
	if not cache.has(id):
		if cache.size() >= 48:
			cache.erase(cache.keys()[0])
		var builder = new()
		cache[id] = builder.build(outfit, frame, colour, fabric, edge, detailed)
	body.mesh = cache[id]
	body.material_override = material
	parts.anatomy = body
	parts.torso_mesh = body
	sync(parts)

static func _relative(node: Node3D, rig: Node3D) -> Transform3D:
	var pose := node.transform
	var parent := node.get_parent()
	while parent != rig:
		pose = parent.transform * pose
		parent = parent.get_parent()
	pose.origin -= ORIGIN
	return pose

static func sync(parts: Dictionary) -> void:
	var skel := parts.anatomy.get_parent() as Skeleton3D
	var rig := skel.get_parent() as Node3D
	for i in BONES.size():
		skel.set_bone_pose(i, _relative(parts[BONES[i]], rig))

func _vertex(point: Vector3, a: int, b := 0, blend := 0.0) -> int:
	points.append(point)
	normals.append(Vector3.ZERO)
	joints.append([a, b, blend])
	return points.size() - 1

func _quad(a: int, b: int, c: int, d: int, colour: Color, offset := 0.0) -> void:
	var n := (points[c] - points[a]).cross(points[d] - points[b]).normalized()
	for k in [a, b, c, d]:
		normals[k] += n
	faces.append([[a, b, c, d], colour, offset])

func _join(prev: Array, ring: Array, colour: Color, offset := 0.0) -> void:
	for i in ring.size():
		var j := (i + 1) % ring.size()
		_quad(prev[i], prev[j], ring[j], ring[i], colour, offset)

func _index(id: int, colour: Color, offset: float) -> int:
	var key := Vector3i(id, colour.to_rgba32(), roundi(offset * 10000.0))
	if emitted.has(key):
		return emitted[key]
	var index := positions.size()
	emitted[key] = index
	var joint: Array = joints[id]
	var n := normals[id].normalized()
	directions.append(n)
	shades.append(colour)
	bones.append_array([joint[0], joint[1], 0, 0])
	weights.append_array([1.0 - joint[2], joint[2], 0, 0])
	positions.append(points[id] + n * offset)
	return index

func _triangulate(a: int, b: int, c: int, d: int) -> void:
	indices.append_array([a, c, b, a, d, c])

# Relax the cut line in the surface itself. Skin and fabric share each moved
# point and joint pair, including at diagonal leg openings and necklines.
func _tailor() -> void:
	var borders := {}
	var cuts := {}
	for face in faces:
		var ids: Array = face[0]
		for i in 4:
			var a: int = ids[i]
			var b: int = ids[(i + 1) % 4]
			var edge := Vector2i(mini(a, b), maxi(a, b))
			if borders.has(edge):
				if borders[edge] != face[2]:
					hems.append([a, b, borders[edge], face[2]])
					if not cuts.has(a):
						cuts[a] = []
					if not cuts.has(b):
						cuts[b] = []
					cuts[a].append(b)
					cuts[b].append(a)
				borders.erase(edge)
			else:
				borders[edge] = face[2]
	var before := points.duplicate()
	for id in cuts:
		var neighbours: Array = cuts[id]
		if neighbours.size() != 2:
			continue
		var mid := (before[neighbours[0]] + before[neighbours[1]]) * 0.5
		var delta := mid - before[id]
		var normal := normals[id].normalized()
		# Limit tangential adjustments on the more closely spaced upper rings.
		var allowance := lerpf(0.025, 0.016, smoothstep(0.04, 0.10, before[id].y))
		# Round corners in the local tangent plane. Limit the shift by the
		# shorter incident edge to prevent folds around narrow straps.
		var shortest := minf(before[id].distance_to(before[neighbours[0]]), before[id].distance_to(before[neighbours[1]]))
		var shift := (delta.slide(normal) * 0.88).limit_length(minf(allowance, shortest * 0.45))
		# Round stepped panel corners without pulling the front inward.
		if before[id].y > 0.09 and before[id].z < 0.0:
			shift.z = minf(shift.z, 0.0) if absf(before[id].x) > 0.115 else 0.0
		points[id] += shift

func _finish() -> ArrayMesh:
	_tailor()
	# Cull covered skin. Close the difference in thickness only along cut edges.
	for face in faces:
		var ids: Array = face[0]
		var colour: Color = face[1]
		var offset: float = face[2]
		_triangulate(_index(ids[0], colour, offset), _index(ids[1], colour, offset),
			_index(ids[2], colour, offset), _index(ids[3], colour, offset))
	for hem in hems:
		_triangulate(_index(hem[0], trim, hem[2]), _index(hem[1], trim, hem[2]),
			_index(hem[1], trim, hem[3]), _index(hem[0], trim, hem[3]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = positions
	data[Mesh.ARRAY_NORMAL] = directions
	data[Mesh.ARRAY_COLOR] = shades
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh

func build(outfit: Array, frame: Dictionary, colour: Color, fabric: Color, edge: Color, detailed := false) -> ArrayMesh:
	look = outfit
	top = look[16] if look[16] != 0 else [6, 5, 8, 3, 2][look[0] - 5]
	bottom = look[17] if look[17] != 0 else [4, 3, 7, 5, 2][look[0] - 5]
	p = frame
	skin = colour
	cloth = fabric
	trim = edge
	var w: float = p.wide
	var h: float = hip(p) * 2.04
	var waist: float = w * (0.086 + 0.056 * p.waist)
	var shoulder: float = socket(p)
	# Height, half breadth and depth. Rows 2..6 frame the arm openings.
	var profile := [
		[0.50, 0.054, 0.056], [0.445, 0.068, 0.068], [0.396, shoulder * 0.82, 0.095],
		[0.367, shoulder * 0.86, 0.109], [0.334, shoulder * 0.87, 0.119], [0.29, 0.178 * w, 0.122],
		[0.245, 0.171 * w, 0.120], [0.21, 0.17 * w, 0.119], [0.17, 0.166 * w, 0.118],
		[0.135, 0.161 * w, 0.113], [0.11, 0.155 * w, 0.109], [0.084, lerpf(0.153 * w, waist, 0.36), 0.106],
		[0.05, lerpf(0.15 * w, waist, 0.74), 0.102], [0.015, waist, 0.10],
		[-0.02, lerpf(waist, h, 0.12), 0.104], [-0.05, lerpf(waist, h, 0.36), 0.111],
		[-0.088, lerpf(waist, h, 0.69), 0.119], [-0.13, h * 0.96, 0.125], [-0.16, h, 0.124]]
	var rows := []
	# Extra samples through the lower curve only. Preserve the authored row
	# numbers used by the arm sockets, panel cuts and skirt.
	var form := chest(p)
	var previous := []
	var middle := []
	for sample in [0, 1, 2, 3, 4, 5, 6, 6.5, 7, 7.5, 8, 8.5, 9, 9.5, 10, 10.5, 11, 12, 13, 14, 15, 16, 17, 18]:
		var row := ceili(sample)
		var section: Array = profile[row]
		if sample != row:
			section = []
			for k in 3:
				section.append(lerpf(profile[row - 1][k], profile[row][k], 0.5))
		var ring := []
		for i in 32:
			var y: float = section[0]
			var a := TAU * i / 32
			var x: float = sin(a) * section[1]
			var z: float = -cos(a) * section[2] * w
			var front := maxf(0, cos(a))
			var back := maxf(0, -cos(a))
			# A long transition off the clavicle, a shorter return under the
			# rib cage and a broad lateral arc. Fade into the side before the arm.
			var level: float = (y - form.y) / (0.132 if y > form.y else 0.083)
			var roll := exp(-0.55 * level * level - 0.32 * pow(level, 4))
			var u: float = (absf(x) - form.x) / (0.079 * w + form.z * 0.075)
			var arc := exp(-0.87 * u * u)
			var bust := roll * arc * smoothstep(0.0, 0.88, front)
			x *= 1.0 + roll * smoothstep(0.0, 0.54, front) * (0.055 + 0.65 * form.z)
			var rear := exp(-pow((absf(x) - hip(p)) / 0.093, 2) - pow((y + 0.16) / 0.099, 2)) * back
			z += rear * (0.023 + 0.024 * p.glute) - bust * form.z
			# Flatten the clavicle where it turns out from the neck.
			if row == 2:
				y -= 0.009 * pow(sin(a), 4)
			var point := Vector3(x, y, z)
			var side := 0 if x > 0 else 1
			if y > 0.09:
				ring.append(_vertex(point, 1, 10 + side, bust * 0.26 * smoothstep(0.09, 0.15, y) * smoothstep(0.0, 0.055, absf(x))))
			elif y < -0.09:
				ring.append(_vertex(point, 0, 12 + side, rear * 0.21 * smoothstep(0.0, 0.06, absf(x))))
			else:
				ring.append(_vertex(point, 0, 1, smoothstep(-0.09, 0.09, y)))
		if row > 0:
			for i in 32:
				if row > 2 and row <= 6 and i % 16 in range(4, 12):
					continue
				if detailed and sample in [7.5, 8] and i in [1, 2, 29, 30]:
					continue
				var j := (i + 1) % 32
				var panel := _panel(row, mini(i, 31 - i))
				_quad(previous[i], previous[j], ring[j], ring[i], panel[0], panel[1])
		if detailed and sample == 7.5:
			middle = ring
		if detailed and sample == 8:
			for at in [2, 30]:
				_relief(rows[7], middle, ring, at, form.z)
		previous = ring
		if sample == row:
			rows.append(ring)
	var saddle := []
	for i in range(1, 8):
		saddle.append(_vertex(Vector3(0, -0.245 + 0.085 * pow((i - 4) / 4.0, 2), lerpf(points[rows[-1][16]].z, points[rows[-1][0]].z, i / 8.0)), 0))
	_arm(rows, 8, 1, 2)
	_arm(rows, 24, -1, 4)
	_leg(rows[-1].slice(0, 17) + saddle, 1, 6)
	saddle.reverse()
	_leg(rows[-1].slice(16)+[rows[-1][0]] + saddle, -1, 8)
	_skirt(rows)
	return _finish()

# Replace four quads per side. The outer boundary is the actual torso loop.
# Each concentric ring inherits the centre's joint pair. The final fan
# reuses the original centre so there is no overlay or hidden skin.
func _relief(upper: Array, mid: Array, lower: Array, at: int, size: float) -> void:
	var loop := [upper[at - 1], upper[at], upper[at + 1], mid[at + 1],
		lower[at + 1], lower[at], lower[at - 1], mid[at - 1]]
	var centre: int = mid[at]
	var origin := points[centre]
	var along := (points[loop[3]] - points[loop[7]]).normalized()
	var normal := along.cross(points[loop[5]] - points[loop[1]]).normalized()
	var down := normal.cross(along)
	var radius := clampf(0.012 + 0.031 * size, 0.013, 0.019)
	var pigment := skin.lerp(Color(0.44, 0.15, 0.13), 0.24).darkened(0.14)
	var joint: Array = joints[centre]
	for spec in [[1.0, 0.0, skin], [0.83, 0.0006, skin.lerp(pigment, 0.55)],
			[0.36, 0.0014, pigment], [0.24, 0.0036, pigment.darkened(0.08)]]:
		var ring := []
		for i in 8:
			var a := (i - 3) * TAU / 8
			var tangent := along * cos(a) + down * sin(a)
			var point: Vector3 = origin + tangent * radius * spec[0] + normal * spec[1]
			ring.append(_vertex(point, joint[0], joint[1], joint[2]))
		_join(loop, ring, spec[2])
		loop = ring
	points[centre] += normal * 0.0043
	for i in range(0, 8, 2):
		_quad(loop[i], loop[i + 1], loop[(i + 2) % 8], centre, pigment)

# Sector 0 is centre front, 8 the side seam and 15 centre back.
func _panel(row: int, sector: int) -> Array:
	var strap := sector in [2, 3, 12, 13]
	var seam := false
	var covered := false
	var colour := cloth
	var thickness := 0.006
	match top:
		1, 2, 6, 10:
			var start := 6 if sector in [1, 2, 3] else 7
			covered = (row >= start and row <= 10 and sector < 6) or row == 10
			if top == 2:
				covered = covered or (row in range(2, 10) and sector in [1, 2, 13, 14]) or row == 11
			elif top == 6:
				covered = covered or (strap and row in range(2, 10)) or row == 11
				colour = trim.darkened(0.14) if sector < 5 else cloth
				thickness = 0.014
			elif top == 10:
				covered = covered or row in range(8, 12)
				colour = skin.lerp(cloth, 0.62)
			else:
				covered = covered or (row in range(2, 10) and sector in [3, 12])
			seam = row == 10 or sector == 0 or (top == 6 and sector in [2, 3] and row < 6)
			if top == 6 and sector < 5 and row > 6 and row < 10:
				colour = trim.darkened(0.05 * (row - 6)) if sector != 0 else cloth
				seam = false
		3:
			covered = row >= (6 if sector != 0 else 7) and row <= 15
			seam = row in [6, 15] or sector in [0, 4, 11, 15]
		4, 5, 7:
			covered = (row >= 6 or (row >= 2 and strap)) and row <= (11 if top == 4 else 15)
			if top == 5:
				covered = row >= 2
				colour = cloth.darkened(0.35) if sector > 3 else cloth
			seam = row == 11 if top == 4 else sector in [5, 10] or row == 15
			if top == 5:
				seam = seam or row == 2 or (row in [4, 5, 6] and sector == 6 - row)
			if top == 7 and row < 7 and sector in [0, 15]:
				covered = false
		8:
			covered = row in range(7, 13)
			seam = row == 7 or (sector in [0, 15] and row == 8)
		9:
			covered = row in [9, 10, 14] or (row >= 2 and row < 14 and strap)
			seam = row == 9
	if row >= 15 and bottom != 8:
		var high_cut := bottom in [1, 5, 7]
		if not high_cut or row == 15 or sector < 21 - row or sector > row - 8:
			covered = true
			colour = cloth.darkened(0.22)
			thickness = 0.008
			seam = row == 15 or (bottom == 5 and row == 16)
	if covered:
		return [trim if seam else colour, thickness]
	match look[23]:
		1:
			if row in [9, 11, 13] and sector in range(4, 12):
				return [skin.darkened(0.35), 0.0]
		2:
			if (sector * 7 + row * 3) % 17 == 0:
				return [skin.darkened(0.24), 0.0]
		4:
			return [skin.lightened(0.12 * sin(row * PI / 19)), 0.0]
		5:
			if (sector + row) % 2 == 0:
				return [skin.lightened(0.10), 0.0]
	return [skin, 0.0]

func _leg_panel(y: float, i: int) -> Array:
	var boots: int = look[18]
	var hosiery: int = look[19]
	var shaft: float = [-0.65, -0.56, -1.0, -0.30, -0.78, -1.0][boots]
	if y >= -0.31 and bottom in [2, 3, 4, 6]:
		return [trim if bottom == 3 and y < -0.3 else cloth.darkened(0.22), 0.008]
	if y <= shaft:
		return [trim if y > shaft - 0.035 else cloth.darkened(0.42), 0.009]
	if bottom == 6:
		return [trim if i == 8 else cloth.darkened(0.22), 0.006]
	if hosiery > 0 and y <= [0.0, -0.20, -0.30, -0.26, -0.49][hosiery]:
		var tint := 0.8
		if hosiery == 3:
			tint = 0.56 if (i + roundi(y * 24)) % 2 == 0 else 0.16
		return [skin.lerp(cloth.darkened(0.52), tint), 0.003]
	if bottom in [1, 5, 7] and y > -0.23 and (i < 2 or i >= 14):
		return [cloth.darkened(0.22), 0.006]
	return [skin, 0.0]

func _skirt(rows: Array) -> void:
	if bottom not in [2, 4, 7]:
		return
	var prev := []
	for row in [15, 16, 17, 18, 19, 20]:
		var ring := []
		for i in 32:
			var point: Vector3 = points[rows[mini(18, row)][i]]
			var angle := TAU * i / 32
			var flare := maxf(0, row - 16) * 0.016
			if bottom == 4 and i % 4 == 0:
				flare *= 0.6
			point += Vector3(sin(angle), 0, -cos(angle)) * (0.011 + flare)
			if row > 18:
				point.y -= (row - 18)*[0.0, 0.0, 0.053, 0.0, 0.081, 0.0, 0.0, 0.076 + 0.041 * sin(angle)][bottom]
			var weight := smoothstep(16, 21, row) * 0.54
			ring.append(_vertex(point, 0, 6 if i <= 16 else 8, weight))
		if row > 15:
			for i in 32:
				if bottom == 7 and i in [3, 4] and row > 18:
					continue
				var j := (i + 1) % 32
				var colour := trim if row == 16 else cloth.darkened(0.16 * (i % 2))
				if bottom == 4:
					colour = cloth if i % 4 == 0 else trim.darkened(0.12 * (i % 3))
				_quad(prev[i], prev[j], ring[j], ring[i], colour)
		prev = ring

func _arm(rows: Array, start: int, side: int, bone: int) -> void:
	var loop := []
	for i in 4:
		loop.append(rows[2][start + i])
	for i in 4:
		loop.append(rows[2 + i][start + 4])
	for i in 8:
		loop.append(rows[6][start + 4 - i])
	for i in 4:
		loop.append(rows[6 - i][start - 4])
	for i in 4:
		loop.append(rows[2][start - 4 + i])
	var t: float = 0.55 + 0.45 * p.thick
	# Roll the top of the shoulder into the upper arm. The inner edge drops into the axilla.
	# Centre height, lateral/depth radii, ring tilt, arm influence, centre offset.
	# The upper rings turn around the deltoid. The inner edge drops faster so
	# it clears the chest before the elbow starts to flex.
	for spec in [[0.323, 0.025, 0.076, 0.070, 0.50, -0.026],
			[0.309, 0.043, 0.074, 0.076, 0.66, -0.014],
			[0.294, 0.055, 0.071, 0.071, 0.77, -0.006],
			[0.272, 0.061, 0.068, 0.059, 0.91, 0.0],
			[0.233, 0.057, 0.061, 0.029, 1, 0.003],
			[0.191, 0.051, 0.057, 0, 1, 0.006],
			[0.141, 0.043, 0.047, 0, 1, 0.009],
			[0.10, 0.039, 0.04, 0, 1, 0.011],
			[0.065, 0.043, 0.046, 0, 1, 0.010],
			[0.022, 0.041, 0.042, 0, 1, 0.007],
			[-0.04, 0.032, 0.033, 0, 1, 0.005],
			[-0.101, 0.027, 0.027, 0, 1, 0.004],
			[-0.14, 0.03, 0.03, 0, 1, 0.003]]:
		var ring := []
		var y: float = spec[0]
		for i in 24:
			var a := TAU * i / 24
			var x: float = socket(p) + spec[5]
			var at := Vector3(side * (x + cos(a) * spec[1] * t), y + cos(a) * spec[3], side * sin(a) * spec[2] * t)
			if y > 0.2:
				ring.append(_vertex(at, 1, bone, spec[4]))
			else:
				ring.append(_vertex(at, bone, bone + 1, 1.0 - smoothstep(0.045, 0.155, y)))
		var sleeve: bool = (top == 8 and y in [0.233, 0.191]) or (top == 5 and y > 0.23)
		var armour: bool = top == 6 and y > 0.23
		if armour:
			_join(loop, ring, trim if y in [0.323, 0.233] else cloth.darkened(0.18), 0.013)
		else:
			var bands: bool = look[23] == 7 and y in [0.191, 0.10, -0.04]
			var ink := skin.darkened(0.62)
			if look[23] == 9 and side == 1 and y >= 0.141 and y <= 0.294 and not sleeve:
				for i in 24:
					var j := (i + 1) % 24
					var stripe := (mini(i, 23 - i) / 2 + [0.294, 0.272, 0.233, 0.191, 0.141].find(y)) % 3 == 0
					_quad(loop[i], loop[j], ring[j], ring[i], ink if stripe else skin)
			else:
				_join(loop, ring, cloth if sleeve else (ink if bands else skin), 0.005 if sleeve else 0.0)
		loop = ring

func _leg(loop: Array, side: int, bone: int) -> void:
	var t: float = 0.62 + 0.38 * p.thigh
	var calf: float = 0.73 + 0.27 * p.thick
	for spec in [[-0.217, 0.104, 0.122, 0.012], [-0.26, 0.099, 0.11, 0.006],
			[-0.306, 0.093, 0.102, 0], [-0.366, 0.079, 0.087, -0.004],
			[-0.423, 0.062, 0.069, -0.005], [-0.461, 0.055, 0.061, -0.008],
			[-0.49, 0.054, 0.06, -0.006], [-0.52, 0.051, 0.052, 0.002],
			[-0.56, 0.055, 0.061, 0.013], [-0.6, 0.057, 0.065, 0.017],
			[-0.66, 0.049, 0.054, 0.014], [-0.73, 0.035, 0.04, 0.006],
			[-0.787, 0.032, 0.035, 0], [-0.819, 0.033, 0.036, 0]]:
		var ring := []
		var y: float = spec[0]
		var scale := lerpf(calf, t, smoothstep(-0.48, -0.3, y))
		for i in 24:
			var a := TAU * (i - 2) / 24
			var x := hip(p)
			var rx: float = minf(spec[1] * scale, x * 0.995)
			rx = lerpf(rx, x * 0.99, smoothstep(-0.39, -0.19, y))
			var at := Vector3(side * (x + sin(a) * rx), y, -side * cos(a) * spec[2] * scale + spec[3])
			if y > -0.31:
				at.y -= 0.052 * maxf(-sin(a), 0.0) * smoothstep(-0.31, -0.21, y)
				ring.append(_vertex(at, 0, bone, 1.0 - smoothstep(-0.31, -0.16, y)))
			else:
				ring.append(_vertex(at, bone, bone + 1, 1.0 - smoothstep(-0.54, -0.42, y)))
		for i in 24:
			var j := (i + 1) % 24
			var panel := _leg_panel(y, i)
			_quad(loop[i], loop[j], ring[j], ring[i], panel[0], panel[1])
		loop = ring
