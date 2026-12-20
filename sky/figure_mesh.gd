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
var rest_xy := PackedVector2Array()
var rest_zone := PackedVector2Array()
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
var top_col: Color
var bot_col: Color
var chain_allowed := false
var under_col: Color
var fabric_top := 0
var fabric_bottom := 0
var fabric_under := 0
var bottom_start := 15
var pelvic_detail := false
const FABRIC_OFFSET := [0.006, 0.0028, 0.0035, 0.0045, 0.0032, 0.0024, 0.005, 0.002, 0.004, 0.0026]
const FABRIC_TIGHT := [false, true, true, false, true, true, false, true, false, true]

static func packed_colour(l: Array, slot: int, fallback: Color) -> Color:
	if slot < l.size() and int(l[slot]) > 0:
		var v := clampi(int(l[slot]) - 1, 0, 16777215)
		return Color8((v >> 16) & 255, (v >> 8) & 255, v & 255)
	return fallback

func fabric_colour(colour: Color, fabric: int) -> Color:
	var c := colour
	c.a = 194.0 / 255.0 if fabric == 9 else (200.0 + 6.0 * clampi(fabric, 0, 8)) / 255.0
	return c

static func socket(frame: Dictionary) -> float:
	return 0.232 * frame.wide * frame.shoulder

# Lateral centre, height and forward relief in metres relative to the torso.
# Keep the same attachment under animation even for stacked extreme presets.
static func chest(frame: Dictionary) -> Vector3:
	var size := log(1.0 + frame.bust)
	var load_factor := size / (size + 1.0)
	var lateral: float = 0.068 + 0.024 * load_factor + 0.015 * frame.get("spacing", 0.0)
	var height: float = 0.218 - 0.054 * load_factor + 0.021 * frame.get("chest_height", 0.0)
	height += 0.009 * frame.get("firmness", 0.0)
	var depth: float = (0.018 + 0.157 * size / (1.0 + 0.26 * size)) * (1.0 + 0.23 * frame.get("projection", 0.0))
	return Vector3(lateral * frame.wide, height, depth)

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
	# Pelvic contour is not part of the opt-in adult detail: a naked feminine body always carries
	# it (BARE bottom, no legwear, no undergarment bottom), whatever the local settings say.
	var pelvic: bool = outfit[0] in [5, 6, 7, 8, 9] and outfit[17] == 8 and outfit[19] == 0 and outfit[52] == 0
	var id := str([pelvic, outfit.slice(37, 42), outfit.slice(44, 50) if detailed else [], detailed, outfit[0], outfit[3], outfit[4], outfit[6], outfit.slice(16, 20),
		outfit.slice(22, 29), outfit[30], outfit[31], outfit.slice(71, 76), outfit.slice(95), outfit[94] if outfit[16] == 9 else 0, outfit.slice(51, 56), outfit.slice(56, 62), outfit.slice(65, 68), outfit[70] if outfit.size() > 70 else 4,
		adult and outfit[71] > 0, outfit.slice(97, 105) if outfit.size() > 97 else []])
	if not cache.has(id):
		if cache.size() >= 48:
			cache.erase(cache.keys()[0])
		var builder = new()
		builder.chain_allowed = adult and outfit[16] in [9, 11]
		cache[id] = builder.build(outfit, frame, colour, fabric, edge, detailed, pelvic)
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

func _tri(a: int, b: int, c: int, colour: Color, offset := 0.0) -> void:
	var n := (points[b] - points[a]).cross(points[c] - points[a]).normalized()
	for k in [a, b, c]:
		normals[k] += n
	faces.append([[a, b, c], colour, offset])

func _index(id: int, colour: Color, offset: float) -> int:
	var is_skin := colour == skin
	var at := points[id]
	if is_skin:
		colour = _skin_detail(at, colour)
	var key := Vector3i(id, colour.to_rgba32(), roundi(offset * 10000.0))
	if emitted.has(key):
		return emitted[key]
	var index := positions.size()
	emitted[key] = index
	var joint: Array = joints[id]
	var n := normals[id].normalized()
	directions.append(n)
	shades.append(colour)
	var arm: bool = joint[0] in [2,3,4,5] or joint[1] in [2,3,4,5]
	rest_xy.append(Vector2(at.x, at.y))
	rest_zone.append(Vector2(at.z, (2.0 if arm else 1.0) if is_skin else 0.0))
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
		for i in ids.size():
			var a: int = ids[i]
			var b: int = ids[(i + 1) % ids.size()]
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
	for pass_i in 2:
		var snap := points.duplicate()
		for id in cuts:
			var neighbours: Array = cuts[id]
			if neighbours.size() != 2:
				continue
			var mid := (snap[neighbours[0]] + snap[neighbours[1]]) * 0.5
			var delta := mid - snap[id]
			var normal := normals[id].normalized()
			# Smooth staircase garment cuts along the tangent plane while preserving surface curvature.
			var allowance := lerpf(0.028, 0.017, smoothstep(0.04, 0.14, before[id].y))
			var shortest := minf(snap[id].distance_to(snap[neighbours[0]]), snap[id].distance_to(snap[neighbours[1]]))
			var weight := 0.85 if pass_i == 0 else 0.55
			var shift := (delta.slide(normal) * weight).limit_length(minf(allowance, shortest * 0.44))
			if before[id].y > 0.09 and before[id].z < 0.0:
				shift.z = minf(shift.z, 0.0) if absf(before[id].x) > 0.115 else 0.0
			points[id] += shift
		# Never drift too far from the underlying sculpted body point.
		for id in cuts:
			var drift := points[id] - before[id]
			if drift.length() > 0.032:
				points[id] = before[id] + drift.normalized() * 0.032

func _finish() -> ArrayMesh:
	_tailor()
	# Cull covered skin. Close the difference in thickness only along cut edges.
	for face in faces:
		var ids: Array = face[0]
		var colour: Color = face[1]
		var offset: float = face[2]
		if ids.size() == 3:
			indices.append_array([_index(ids[0], colour, offset), _index(ids[2], colour, offset), _index(ids[1], colour, offset)])
		else:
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
	data[Mesh.ARRAY_TEX_UV] = rest_xy
	data[Mesh.ARRAY_TEX_UV2] = rest_zone
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh

# Soft-tissue relief is part of the connected cage, never an overlay. The front has a rounded
# mons, two outer lips, a fine central cleft and a small hood. The back uses separate upper and
# lower cheek lobes so the silhouette rolls into the thighs instead of reading as one broad pad.
func _shape_pelvis(x: float, y: float, z: float, front: float, back: float) -> float:
	if pelvic_detail:
		var mons := exp(-pow(x / 0.072, 2.0) - pow((y + 0.103) / 0.036, 2.0))
		var outer := exp(-pow((absf(x) - 0.027) / 0.017, 2.0) - pow((y + 0.148) / 0.041, 2.0))
		var hood := exp(-pow(x / 0.011, 2.0) - pow((y + 0.126) / 0.013, 2.0))
		var cleft := exp(-pow(x / 0.0055, 2.0) - pow((y + 0.157) / 0.039, 2.0))
		z -= front * (0.007 * mons + 0.020 * outer + 0.0035 * hood)
		z += front * 0.016 * cleft
	# Sculpted rounded glutes with a softer sacral slope above and smooth plush roll into the hamstring.
	var centre := hip(p) * 0.88
	var g_dy := y + 0.172
	var upper := exp(-pow((absf(x) - centre) / 0.094, 2.0) - pow((g_dy - 0.036) / 0.102, 2.0))
	var core := exp(-pow((absf(x) - centre * 0.94) / 0.086, 2.0) - pow((g_dy + 0.018) / 0.088, 2.0))
	var glute_amp: float = 0.022 + 0.024 * p.glute
	var lumbar := exp(-pow(x / 0.125, 2.0) - pow((y - 0.032) / 0.095, 2.0))
	var sacral_cleft := exp(-pow(x / 0.018, 2.0) - pow((y + 0.155) / 0.090, 2.0))
	z += back * (upper * glute_amp * 0.65 + core * glute_amp * 0.62 - 0.014 * lumbar - 0.008 * sacral_cleft)
	# Subtle lower-abdomen softness and smooth iliac curve on the front.
	var belly := exp(-pow(x / 0.085, 2.0) - pow((y + 0.065) / 0.062, 2.0))
	z -= front * 0.004 * belly
	if pelvic_detail:
		var cleft := exp(-pow(x / 0.007, 2.0) - pow((y + 0.158) / 0.065, 2.0))
		var fold := exp(-pow((absf(x) - centre) / 0.068, 2.0) - pow((y + 0.177) / 0.010, 2.0))
		z -= back * (0.022 * cleft + 0.007 * fold)
	return z

# Pigment follows the same rest positions as the relief. It is deliberately subtle: a rose tint
# on the inner lips, a narrow cleft shadow and a soft rear cleft, all fading into the chosen skin.
func _skin_detail(at: Vector3, colour: Color) -> Color:
	if not pelvic_detail:
		return colour
	var pigment := skin.lerp([Color("702621"), Color("b05159"), Color("9b4b30"), Color("612d48"), Color("512f27")][look[48]], 0.55)
	var front := smoothstep(0.025, 0.075, -at.z)
	var inner := exp(-pow(at.x / 0.018, 2.0) - pow((at.y + 0.153) / 0.034, 2.0)) * front
	var cleft := exp(-pow(at.x / 0.005, 2.0) - pow((at.y + 0.157) / 0.036, 2.0)) * front
	colour = colour.lerp(pigment, inner * 0.84).darkened(cleft * 0.26)
	var back := smoothstep(0.025, 0.075, at.z)
	var rear_cleft := exp(-pow(at.x / 0.009, 2.0) - pow((at.y + 0.16) / 0.058, 2.0)) * back
	return colour.darkened(rear_cleft * 0.20)

func build(outfit: Array, frame: Dictionary, colour: Color, fabric: Color, edge: Color, detailed := false, pelvic := false) -> ArrayMesh:
	pelvic_detail = pelvic
	look = outfit
	top = look[16] if look[16] != 0 else [6, 5, 8, 3, 2][look[0] - 5]
	bottom = look[17] if look[17] != 0 else [4, 3, 7, 5, 2][look[0] - 5]
	p = frame
	skin = colour
	cloth = fabric
	trim = edge
	# Per-layer colours and fabric presets (slots 51-67, 70). Customs fall back to the shared
	# suit colour, so an old look renders exactly as it did.
	var safe := look.size() > 70
	fabric_top = clampi(int(look[53]), 0, 9) if safe else 0
	fabric_bottom = clampi(int(look[54]), 0, 9) if safe else 0
	fabric_under = clampi(int(look[55]), 0, 9) if safe else 0
	top_col = packed_colour(look, 58, cloth)
	bot_col = packed_colour(look, 59, cloth)
	under_col = packed_colour(look, 60, cloth.darkened(0.15))
	var waist_off := clampi(roundi((float(look[70]) - 4.0) / 2.0), -2, 2) if safe else 0
	bottom_start = 16 + waist_off if bottom in [9] else (14 + waist_off if bottom == 10 else 15 + waist_off)
	var w: float = p.wide
	var h: float = hip(p) * 2.04
	var waist: float = w * (0.086 + 0.056 * p.waist)
	var shoulder: float = socket(p)
	# Height, half breadth and depth. Rows 2..6 frame the arm openings.
	# Graceful continuous trapezius slope from neck (0.50) into rounded shoulder (0.396..0.334).
	var profile := [
		[0.50, 0.052, 0.054], [0.448, 0.086, 0.070], [0.396, shoulder * 0.78, 0.095],
		[0.367, shoulder * 0.85, 0.109], [0.334, shoulder * 0.87, 0.119], [0.29, 0.176 * w, 0.123],
		[0.245, 0.170 * w, 0.121], [0.21, 0.168 * w, 0.120], [0.17, 0.163 * w, 0.117],
		[0.135, 0.158 * w, 0.113], [0.11, 0.151 * w, 0.108], [0.084, lerpf(0.149 * w, waist, 0.40), 0.104],
		[0.05, lerpf(0.146 * w, waist, 0.78), 0.100], [0.015, waist, 0.099],
		[-0.02, lerpf(waist, h, 0.18), 0.105], [-0.05, lerpf(waist, h, 0.44), 0.114],
		[-0.088, lerpf(waist, h, 0.74), 0.122], [-0.13, h * 0.96, 0.126], [-0.16, h, 0.125]]
	var rows := []
	# Extra samples through the trapezius, torso curves, waist and lower hip without shifting
	# authored integer row numbers used by the arm sockets, panel cuts and skirt.
	var form := chest(p)
	var previous := []
	var middle := []
	var pelvic_rings := []
	var samples := [0, 0.5, 1, 1.5, 2, 3, 4, 5, 6, 6.5, 7, 7.5, 8, 8.5, 9, 9.5, 10, 10.5, 11, 11.5, 12, 12.5, 13, 13.5, 14, 14.5, 15, 15.5, 16]
	samples.append_array([16.25, 16.5, 16.75, 17, 17.25, 17.5, 17.75, 18] if pelvic else [16.5, 17, 17.5, 18])
	for sample in samples:
		var row := ceili(sample)
		var section: Array = profile[row]
		if sample != row:
			section = []
			var blend: float = sample - floorf(sample)
			for k in 3:
				section.append(lerpf(profile[row - 1][k], profile[row][k], blend))
		var ring := []
		for i in 32:
			var y: float = section[0]
			var a := TAU * i / 32
			# Shape the strap in the shared surface instead of stepping between sectors.
			if (look[52] or bottom == 11) and row in range(11, 18) and sample == row:
				var rise := clampi((13 if look[52] == 3 and bottom != 11 else 15) - roundi((look[73] - 4) * 0.5), 12, 17)
				var side_curve := pow(sin(a), 2.0)
				var lift: float = (look[75] - 4) * 0.004 * side_curve
				var bias: float = (4 - look[74]) * 0.002
				var distance := row - rise
				if distance in [-1, 0]:
					y += lift + (bias if distance == 0 else -bias)
				elif distance in [-2, 1]:
					y += lift * 0.5
			var x: float = sin(a) * section[1]
			var z: float = -cos(a) * section[2] * w
			var front := maxf(0, cos(a))
			var back := maxf(0, -cos(a))
			# Carry the two apex loops with the contour. Keep the shoulder openings,
			# centre seam and waist fixed when spacing or height changes.
			var zone := smoothstep(0.08, 0.18, y) * (1.0 - smoothstep(0.21, 0.334, y)) * smoothstep(0.35, 0.93, front)
			y += zone * (form.y - 0.19)
			x += signf(x) * zone * smoothstep(0.0, 0.062 * w, absf(x)) * (form.x - 0.067 * w)
			# Soft natural teardrop bust profile: gentler upper-pole slope into clavicle, fuller rounded
			# lower pole, smoother lateral wrap toward the ribcage, and delicate centre cleavage.
			var upper: float = 0.152 + 0.024 * p.fullness - 0.010 * p.firmness
			var lower: float = 0.092 + 0.012 * p.fullness + 0.008 * p.firmness
			var level: float = (y - form.y) / (upper if y > form.y else lower)
			var roll := exp(-0.56 * level * level - (0.18 if level < 0 else 0.08) * level * level * level * level)
			# Subtle gravity drop bias on fuller chests so side profile curves like a teardrop, not a cone.
			roll *= 1.0 + 0.08 * clampf(-level, 0.0, 1.0) * (1.0 - smoothstep(0.9, 1.5, absf(level)))
			var breadth: float = (0.082 + 0.014 * p.fullness) * w + form.z * 0.095
			var u := (absf(x) - form.x) / breadth
			var arc := exp(-0.84 * u * u)
			var bust := roll * arc * smoothstep(0.0, 0.85, front)
			# Gentle rounded lateral swell into the ribcage instead of boxy widening.
			x *= 1.0 + roll * smoothstep(0.0, 0.62, front) * (0.045 + 0.36 * form.z)
			var rear := exp(-pow((absf(x) - hip(p)) / 0.105, 2) - pow((y + 0.16) / 0.115, 2)) * back
			z = _shape_pelvis(x, y, z, front, back) - bust * form.z
			# Continuous trapezius-to-deltoid slope (eliminates the horizontal shoulder shelf!).
			if sample >= 0.5 and sample <= 2.5:
				var trap_t := smoothstep(0.5, 2.2, sample)
				y -= 0.006 * trap_t * pow(absf(sin(a)), 1.6)
				# Subtle sternal notch dip & rounded clavicle ridge on the front.
				if sample >= 1.5 and sample <= 2.2:
					var clav := pow(sin(absf(a)), 2.0) * exp(-pow((absf(x) - 0.068 * w) / 0.055, 2.0)) * front
					z -= 0.004 * clav
					var notch := exp(-pow(x / 0.022, 2.0)) * front
					z += 0.004 * notch
			# Subtle ribcage/oblique contour and soft upper-back shoulder blade fullness.
			if sample >= 8.0 and sample <= 12.0:
				var side_band := exp(-pow((y - 0.11) / 0.055, 2.0)) * pow(absf(sin(a)), 2.0)
				z += side_band * 0.002 * back
			var blade := exp(-pow((absf(x) - 0.075 * w) / 0.055, 2.0) - pow((y - 0.275) / 0.075, 2.0)) * back
			z += 0.008 * blade
			# Keep a clean hairline notch at the navel on bare torso.
			var navel := exp(-pow(x / 0.012, 2.0) - pow((y + 0.008) / 0.014, 2.0)) * front
			z += 0.004 * navel
			var point := Vector3(x, y, z)
			var side := 0 if x > 0 else 1
			if y > 0.09:
				ring.append(_vertex(point, 1, 10 + side, bust * 0.54 * smoothstep(0.09, 0.15, y) * smoothstep(0.0, 0.055, absf(x))))
			elif y < -0.09:
				ring.append(_vertex(point, 0, 12 + side, rear * 0.21 * smoothstep(0.0, 0.06, absf(x))))
			else:
				ring.append(_vertex(point, 0, 1, smoothstep(-0.09, 0.09, y)))
		if pelvic and sample >= 15:
			pelvic_rings.append(ring)
		if row > 0:
			for i in 32:
				if row > 2 and row <= 6 and i % 16 in range(4, 12):
					continue
				if detailed and sample in [7.5, 8] and i in [1, 2, 29, 30]:
					continue
				var j := (i + 1) % 32
				var panel := _panel(row, mini(i, 31 - i))
				_quad(previous[i], previous[j], ring[j], ring[i], panel[0], panel[1])
		if sample == 7.5:
			middle = ring
		if detailed and sample == 8:
			for at in [2, 30]:
				_relief(rows[7], middle, ring, at, form.z)
		previous = ring
		if sample == row:
			rows.append(ring)
	if pelvic:
		_vulva_relief(pelvic_rings)
	var saddle := []
	for i in range(1, 8):
		saddle.append(_vertex(Vector3(0, -0.245 + 0.085 * pow((i - 4) / 4.0, 2), lerpf(points[rows[-1][16]].z, points[rows[-1][0]].z, i / 8.0)), 0))
	_arm(rows, 8, 1, 2)
	_arm(rows, 24, -1, 4)
	_leg(rows[-1].slice(0, 17) + saddle, 1, 6)
	saddle.reverse()
	_leg(rows[-1].slice(16)+[rows[-1][0]] + saddle, -1, 8)
	_skirt(rows)
	if top == 9:
		var metal := fabric_colour(packed_colour(look, 94, Color("ccd5e2")), 8)
		for anchor in [rows[5][3], rows[5][29], rows[13][0]]:
			_harness_ring(anchor, metal)

	# Chest chain between the two bust centres: a catenary of link rings whose bone weights
	# interpolate between the bust bones, so the sag follows secondary motion through the
	# skeleton instead of a second simulation that could drift or oscillate. Shown with
	# bare/harness tops, where it lies on skin rather than clipping a shell.
	if chain_allowed and look[71] > 0 and not middle.is_empty():
		var lp: Vector3 = points[middle[2]]
		var rp: Vector3 = points[middle[30]]
		var lj: Array = joints[middle[2]]
		var rj: Array = joints[middle[30]]
		var steel: Color = packed_colour(look, 67, Color("d5deea"))
		var link_a := _metal(steel)
		var link_b := _metal(steel.darkened(0.25))
		for layer in look[71]:
			var prev_ring := []
			var segs := 20
			for s in segs + 1:
				var t := float(s) / float(segs)
				var c: Vector3 = lp.lerp(rp, t)
				var sag := sin(t * PI)
				c.y -= sag * (0.024 + look[72] * 0.005 + layer * 0.018)
				c.z -= sag * 0.014
				var ring := []
				for off in [Vector3(0, 0.0018, 0), Vector3(0, 0, 0.0018), Vector3(0, -0.0018, 0), Vector3(0, 0, -0.0018)]:
					ring.append(_vertex(c + off * _jewel_size(), int(lj[1]), int(rj[1]), t))
				if not prev_ring.is_empty():
					for i in 4:
						var j := (i + 1) % 4
						_quad(prev_ring[i], prev_ring[j], ring[j], ring[i], link_a if s % 2 == 0 else link_b)
				prev_ring = ring
	return _finish()

# Fine external anatomy, seated in the connected pelvic surface. Each small form is closed and
# weighted to the pelvis; the body beneath stays intact, so clothing and animation keep their seams.
func _vulva_relief(rings: Array) -> void:
	if rings.is_empty():
		return
	var anchor: int = rings[-1][0]
	var joint: Array = joints[anchor]
	var depth: float = (points[rings[-1][1]].z + points[rings[-1][31]].z) * 0.5
	var pigment := skin.lerp([Color("702621"), Color("b05159"), Color("9b4b30"), Color("612d48"), Color("512f27")][look[48]], 0.40).lightened(0.03)
	var wscale := clampf(p.wide, 0.85, 1.15)
	# One soft mound carries the silhouette; separate ridges and finer inner forms sit in it,
	# tilted to the pelvic slope so their tapered ends sink into the skin instead of standing off it.
	_anatomy_ellipsoid(Vector3(0, -0.148, depth - 0.0035), Vector3(0.019 * wscale, 0.033, 0.0075), skin, joint, 0.012, 0.005, 0.35)
	for side in [-1.0, 1.0]:
		_anatomy_ellipsoid(Vector3(side * 0.0135 * wscale, -0.150, depth + 0.000), Vector3(0.007, 0.022, 0.004), skin, joint, 0.010, 0.0, 0.35)
		_anatomy_ellipsoid(Vector3(side * 0.0042 * wscale, -0.149, depth - 0.009), Vector3(0.004, 0.020, 0.0024), pigment.lightened(0.04), joint, 0.007, 0.0, 0.35)
	_anatomy_ellipsoid(Vector3(0, -0.128, depth - 0.009), Vector3(0.004, 0.003, 0.0018), pigment.darkened(0.03), joint, 0.002, 0.0, 0.35)

func _tilt(off: Vector3, tilt: float) -> Vector3:
	if tilt == 0.0:
		return off
	var c := cos(tilt)
	var s := sin(tilt)
	return Vector3(off.x, off.y * c - off.z * s, off.y * s + off.z * c)

func _anatomy_ellipsoid(centre: Vector3, radii: Vector3, colour: Color, joint: Array, seat := 0.0, cleft := 0.0, tilt := 0.0) -> void:
	var previous := []
	for r in range(1, 12):
		var phi := -PI * 0.5 + PI * float(r) / 12.0
		var ring := []
		for i in 24:
			var a := TAU * float(i) / 24.0
			var off := Vector3(radii.x * cos(phi) * cos(a), radii.y * sin(phi), radii.z * cos(phi) * sin(a) + seat * pow(maxf(0.0, -sin(phi)), 1.5))
			off.z += cleft * exp(-pow(off.x / 0.0045, 2.0)) * maxf(0.0, -sin(a))
			ring.append(_vertex(centre + _tilt(off, tilt), joint[0], joint[1], joint[2]))
		if not previous.is_empty():
			_join(previous, ring, colour)
		previous = ring
	var low := _vertex(centre + _tilt(Vector3(0, -radii.y, seat), tilt), joint[0], joint[1], joint[2])
	var high := _vertex(centre + _tilt(Vector3(0, radii.y, 0), tilt), joint[0], joint[1], joint[2])
	# The first and last latitude loops are recovered from the centre heights.
	var first := []
	var last := []
	for i in 24:
		var a := TAU * float(i) / 24.0
		var phi_low := -PI * 0.5 + PI / 12.0
		var phi_high := PI * 0.5 - PI / 12.0
		var first_off := Vector3(radii.x * cos(phi_low) * cos(a), radii.y * sin(phi_low), radii.z * cos(phi_low) * sin(a) + seat * pow(maxf(0.0, -sin(phi_low)), 1.5))
		var last_off := Vector3(radii.x * cos(phi_high) * cos(a), radii.y * sin(phi_high), radii.z * cos(phi_high) * sin(a) + seat * pow(maxf(0.0, -sin(phi_high)), 1.5))
		first_off.z += cleft * exp(-pow(first_off.x / 0.0045, 2.0)) * maxf(0.0, -sin(a))
		last_off.z += cleft * exp(-pow(last_off.x / 0.0045, 2.0)) * maxf(0.0, -sin(a))
		first.append(_vertex(centre + _tilt(first_off, tilt), joint[0], joint[1], joint[2]))
		last.append(_vertex(centre + _tilt(last_off, tilt), joint[0], joint[1], joint[2]))
	for i in 24:
		var j := (i + 1) % 24
		_tri(low, first[j], first[i], colour)
		_tri(high, last[i], last[j], colour)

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
	# Fit the ellipse inside the surrounding patch even at the shortest
	# row spacing. The raised centre and jewellery share its bone weights.
	var radius: float = (0.012 + 0.029 * size) * (1.0 + 0.12 * look[44])
	var width := minf(radius * [1.0, 0.82, 1.18][look[45]], minf(origin.distance_to(points[loop[3]]), origin.distance_to(points[loop[7]])) * 0.84)
	var height := minf(radius * [1.0, 1.14, 0.82][look[45]], minf(origin.distance_to(points[loop[1]]), origin.distance_to(points[loop[5]])) * 0.88)
	# A deeper, more saturated rose than before, so the areola and nipple read at a distance.
	var pigment := skin.lerp([Color("702621"), Color("b05159"), Color("9b4b30"), Color("612d48"), Color("512f27")][look[48]], 0.6 if look[48] == 0 else 0.7).darkened(0.0)
	var joint: Array = joints[centre]
	var cap: float = 0.26 + 0.09 * look[46]
	var lift: float = 0.0022 + 0.00078 * look[47]
	for spec in [[1.0, 0.0, skin], [0.86, 0.00045, skin.lerp(pigment, 0.5)],
			[0.68, 0.00085, pigment], [cap, 0.0011, pigment],
			[cap * 0.82, lift * 0.86, pigment.darkened(0.07)], [cap * 0.57, lift, pigment]]:
		var ring := []
		for i in 8:
			var a := (i - 3) * TAU / 8
			var tangent := along * width * cos(a) + down * height * sin(a)
			var point: Vector3 = origin + tangent * spec[0] + normal * spec[1]
			ring.append(_vertex(point, joint[0], joint[1], joint[2]))
		_join(loop, ring, spec[2])
		loop = ring
	var steel := _metal(packed_colour(look, 67, Color("d5deea")))
	if look[49] == 3:
		# Stud: the raised centre itself is the jewellery, in the chosen metal finish.
		points[centre] += normal * (lift + 0.0035 * _jewel_size())
		for i in range(0, 8, 2):
			_quad(loop[i], loop[i + 1], loop[(i + 2) % 8], centre, steel)
	else:
		points[centre] += normal * (lift + 0.00035)
		for i in range(0, 8, 2):
			_quad(loop[i], loop[i + 1], loop[(i + 2) % 8], centre, pigment)
	if look[49] == 1:
		_bar(origin + normal * (0.0014 + lift * 0.53), along, down, normal, width * cap + 0.003, joint, steel)
	elif look[49] in [2, 4]:
		# Ring: a closed loop hanging through the apex in the down/normal plane, built from
		# short bar segments so every link shares the centre's bone weights and rides the
		# secondary motion exactly with the skin.
		var rr: float = (width * cap + 0.004) * _jewel_size()
		var centre_p: Vector3 = origin + normal * (lift * 0.6) - down * rr * 0.25
		var prev_p := Vector3.ZERO
		for s in 9:
			var a1 := TAU * float(s) / 8.0
			var pt: Vector3 = centre_p + (down * cos(a1) + normal * sin(a1)) * rr
			if s > 0:
				var mid_p: Vector3 = (prev_p + pt) * 0.5
				var radial: Vector3 = (mid_p - centre_p).normalized()
				_bar(mid_p, (pt - prev_p).normalized(), radial, along, prev_p.distance_to(pt) * 0.5, joint, steel)
			prev_p = pt
		if look[49] == 4:
			_bar(centre_p + down * (rr + 0.006), down, along, normal, 0.006, joint, steel)

# The entire fitting uses the joint pair of its strap anchor.
func _harness_ring(anchor: int, metal: Color) -> void:
	var n := normals[anchor].normalized()
	var right := Vector3.UP.cross(n).normalized()
	var up := n.cross(right)
	var origin: Vector3 = points[anchor] + n * (FABRIC_OFFSET[fabric_top] + 0.004)
	var joint: Array = joints[anchor]
	var first := []
	var previous := []
	for i in 24:
		var a := TAU * i / 24.0
		var radial := right * cos(a) + up * sin(a)
		var loop := []
		for k in 8:
			var b := TAU * k / 8.0
			var pt := origin + radial * (0.015 + 0.003 * cos(b)) + n * 0.003 * sin(b)
			loop.append(_vertex(pt, joint[0], joint[1], joint[2]))
		if i == 0:
			first = loop
		else:
			_join(previous, loop, metal)
		previous = loop
	_join(previous, first, metal)

func _jewel_size() -> float:
	return 0.6 + 0.1 * look[95]

func _metal(colour: Color) -> Color:
	var result := fabric_colour(colour.darkened(0.55) if look[96] == 2 else colour, 8)
	if look[96] == 1:
		result.a = 188.0 / 255.0
	return result

func _bar(origin: Vector3, along: Vector3, down: Vector3, normal: Vector3, span: float, joint: Array, steel := Color("d5deea")) -> void:
	var loop := []
	for spec in [[-span - 0.002, 0.00045], [-span - 0.001, 0.0018], [-span, 0.0021],
			[-span + 0.0017, 0.001], [span - 0.0017, 0.001], [span, 0.0021],
			[span + 0.001, 0.0018], [span + 0.002, 0.00045]]:
		var ring := []
		for i in 8:
			var a := TAU * i / 8
			var point: Vector3 = origin + along * spec[0] + (down * cos(a) + normal * sin(a)) * spec[1] * _jewel_size()
			ring.append(_vertex(point, joint[0], joint[1], joint[2]))
		if not loop.is_empty():
			_join(loop, ring, steel)
		loop = ring

# Sector 0 is centre front, 8 the side seam and 15 centre back.
# Layer order per quad: outer top, then undergarment where the top leaves skin, then bottom
# garment (which wins at the waist), then undergarment waistband where the bottom is low-rise.
# Garment colours carry the fabric code in alpha (see Fighter.weighted_material).
func _panel(row: int, sector: int) -> Array:
	var strap := sector in [2, 3, 12, 13]
	var seam := false
	var covered := false
	var colour := top_col
	var thickness: float = FABRIC_OFFSET[fabric_top]
	var fabric := fabric_top
	match top:
		1, 2, 6, 10:
			var start := 6 if sector in [1, 2, 3] else 7
			covered = (row >= start and row <= 10 and sector < 6) or row == 10
			if top == 2:
				covered = covered or (row in range(2, 10) and sector in [1, 2, 13, 14]) or row == 11
			elif top == 6:
				covered = covered or (strap and row in range(2, 10)) or row == 11
				colour = trim.darkened(0.14) if sector < 5 else top_col
				thickness = 0.014
			elif top == 10:
				covered = covered or row in range(8, 12)
				colour = skin.lerp(top_col, 0.62)
			else:
				covered = covered or (row in range(2, 10) and sector in [3, 12])
			seam = row == 10 or sector == 0 or (top == 6 and sector in [2, 3] and row < 6)
			if top == 6 and sector < 5 and row > 6 and row < 10:
				colour = trim.darkened(0.05 * (row - 6)) if sector != 0 else top_col
				seam = false
		3:
			covered = row >= (6 if sector != 0 else 7) and row <= 15
			seam = row in [6, 15] or sector in [0, 4, 11, 15]
		4, 5, 7, 13:
			covered = (row >= 6 or (row >= 2 and strap)) and row <= (11 if top == 4 else 15)
			if top == 5:
				covered = row >= 2
				colour = top_col.darkened(0.28) if sector > 3 else top_col
			seam = row == 11 if top == 4 else sector in [5, 10] or row == 15
			if top == 5:
				# Sleek tailored neckline & princess panels instead of chunky diagonal pixel squares.
				var v_cut: bool = (row == 2 and sector == 0) or (row == 3 and sector == 0)
				if v_cut:
					covered = false
				seam = row == 2 or sector in [4, 11] or (row == 4 and sector in [0, 1]) or (row == 3 and sector == 1)
			if top == 7 and row < 7 and sector in [0, 15]:
				covered = false
		8:
			covered = row in range(7, 13)
			seam = row == 7 or row == 12
			if row == 7 and sector in [0, 1]:
				colour = top_col.darkened(0.06)
		9:
			covered = row in [8, 9, 10, 14] or (row >= 2 and row < 11 and strap)
			covered = covered or (row in [11, 12, 13] and sector in [13 - row, row + 2])
			seam = row == 10
		12:   # bandeau: a straight band across the chest, no straps
			covered = (row >= 7 and row <= 10 and sector < 6) or row == 10
			seam = row == 10 or sector == 5
	# Undergarment layer: fills only where the outer top leaves skin. Straps stay visible
	# beneath revealing tops; a bustier or sport bra shows its own panel and band.
	if not covered and look.size() > 51:
		var ut: int = look[51]
		var under_ok := false
		if ut == 1:
			under_ok = (row in [10, 11] and sector < 6) or (row in range(2, 10) and sector in [3, 12])
			seam = row == 10
		elif ut == 2:
			under_ok = row >= 6 and row <= 11 and (sector < 6 or row == 11)
			seam = row == 11 or sector == 0
		elif ut == 3:
			under_ok = (row >= 4 and row <= 11 and sector < 6) or row == 11 or (row in range(2, 10) and strap)
			seam = row == 11
		elif ut == 4:
			# A lace bralette: a narrow cup with straps, the lace edge scalloped in trim colour.
			under_ok = (row >= 5 and row <= 10 and sector < 6) or (row in range(2, 10) and strap)
			seam = row == 10 and sector % 2 == 0
		elif ut == 5:
			# Pasties: small circles over each nipple, nothing else.
			under_ok = row in [7, 8] and sector in [3, 4, 12, 13]
			seam = false
		elif ut == 6:
			# Corset: structured torso panel with a front busk line, down to the hip.
			under_ok = (row >= 5 and row <= 13 and sector < 6) or (row >= 5 and row <= 13 and sector >= 10)
			seam = sector == 0 or sector == 8
		elif ut == 7:
			# Teddy: one-piece from the bust down through the crotch, with a V neckline.
			under_ok = (row >= 5 and row <= 11 and sector < 6) or (row >= 12 and row <= 16 and sector >= 5 and sector <= 10) or row == 11
			seam = row == 11 or sector == 8
		if under_ok:
			covered = true
			colour = under_col
			thickness = FABRIC_OFFSET[fabric_under]
			fabric = fabric_under
	# The waistband wraps every sector. Front and back taper independently
	# down to the shared saddle, continuing onto the two leg loops below.
	var style: int = 2 if bottom == 11 else look[52]
	if not covered and style and row >= 12:
		var rise := clampi((13 if style == 3 else 15) - roundi((look[73] - 4) * 0.5), 12, 17)
		var start := rise
		var band := 1
		if style == 13:
			band = 0  # C-string: no waistband
		var depth := maxi(0, row - rise)
		var front := maxi(2, int([0, 7, 6, 8, 4, 6, 9, 7, 4, 1, 7, 5, 6, 3][style]) - depth)
		var rear := maxi(1, int([0, 8, 5, 9, 1, 7, 9, 8, 2, 1, 8, 3, 7, 0][style]) - depth)
		if style == 2:
			rear = maxi(1, 5 - 2 * depth)
		elif style == 4:
			# A G-string: a slim front pouch that narrows to a strap, and the thin cord behind.
			front = maxi(1, 3 - depth)
		if style == 6:
			front = 9
		if style == 12:
			# Cheeky: more rear than a thong, less than a brief — a wide, low scoop.
			rear = maxi(3, 8 - 2 * depth)
		if style == 13:
			# C-string: no waistband at all, just a small front panel lower down.
			front = maxi(1, 4 - depth)
			rear = 0
		if row >= start and (row < start + band or sector < front or sector >= 16 - rear):
			covered = true
			seam = false
			colour = bot_col if bottom == 11 else under_col
			fabric = fabric_bottom if bottom == 11 else fabric_under
			thickness = FABRIC_OFFSET[fabric]
			if row == start and style != 7:
				colour = colour.lightened(0.16)
			# Lace: the top edge of a lace brief is scalloped in trim colour, every other stitch.
			if style == 10 and row == start and sector % 2 == 0:
				colour = trim
	if row >= bottom_start and bottom not in [8, 11]:
		var high_cut := bottom in [1, 5, 7, 10]
		if not high_cut or row == bottom_start or sector < 21 - row or sector > row - 8:
			covered = true
			colour = bot_col if bottom in [9, 12] else bot_col.darkened(0.22)
			thickness = FABRIC_OFFSET[fabric_bottom] * (3.0 if bottom == 9 else 1.333)
			fabric = fabric_bottom
			seam = row == bottom_start or (bottom == 5 and row == bottom_start + 1) or (bottom in [9, 12] and sector == 8)
	if covered:
		# Tension creasing: tight fabrics pull into the hip flexion rows and read at the side
		# seam; relaxed denim (loose trousers) stays smooth. Offset-only, on the shared points,
		# so skin and garment never separate.
		if FABRIC_TIGHT[fabric] and row >= 12:
			thickness += 0.0016 * sin(sector * 1.93 + row * 2.41)
			if sector == 8 and row >= 15 and bottom in [9,12] and row >= bottom_start:
				seam = true
		return [fabric_colour(trim if seam else colour, fabric), thickness]
	return [skin, 0.0]

func _leg_panel(y: float, i: int, side_for_leg: int) -> Array:
	var boots: int = look[18]
	var hosiery: int = look[19]
	var shaft: float = [-0.65, -0.56, -1.0, -0.30, -0.78, -1.0][boots]
	if y >= -0.31 and bottom in [2, 3, 4, 6]:
		return [fabric_colour(trim if bottom == 3 and y < -0.3 else bot_col.darkened(0.22), fabric_bottom), 0.008]
	if y <= shaft:
		return [fabric_colour(trim if y > shaft - 0.035 else bot_col.darkened(0.42), fabric_bottom), 0.009]
	# Trousers and latex pants run down the leg (jeans cropped above the boot shaft, latex to
	# the ankle). Loose denim stands off the leg; tight latex hugs it, with tension creases
	# and a defined side seam. Both inherit the leg bone weights, so they follow the stride.
	if bottom in [9, 12] and y >= (-0.62 if bottom == 9 else -0.92):
		var belt_y := y < -0.56 if bottom == 9 else false
		var seam_line: bool = i == 8 or belt_y
		var crease := 0.0
		if FABRIC_TIGHT[fabric_bottom] or bottom == 12:
			crease = 0.0016 * sin(i * 1.31 + y * 34.0) if y > -0.4 else 0.0
		var legacy: float = FABRIC_OFFSET[fabric_bottom] * (3.0 if bottom == 9 else 1.0)
		return [fabric_colour(trim if seam_line else bot_col, fabric_bottom), legacy + crease]
	if bottom == 6:
		var leg_crease := 0.0016 * sin(i * 1.31 + y * 34.0) if FABRIC_TIGHT[fabric_bottom] and y > -0.4 else 0.0
		return [fabric_colour(trim if i == 8 else bot_col.darkened(0.22), fabric_bottom), 0.006 + leg_crease]
	if bottom in [8, 11]:
		var style: int = 2 if bottom == 11 else look[52]
		var edge := i if side_for_leg > 0 else (15 - i if i < 16 else 39 - i)
		# A lace brief's leg edge: a scalloped trim on the lowest row of the cover, every other stitch.
		if style == 10 and y > -0.22 and y <= -0.205 and (edge < 2 or edge >= 13) and i % 2 == 0:
			return [fabric_colour(trim, fabric_under), FABRIC_OFFSET[fabric_under]]
		# G-strings (4, 8, 9) have no thigh panel: the wings of a wide front were the flare on the thighs.
		if (style == 6 and y >= -0.26) or (style and style not in [4, 8, 9] and y > -0.22 and (edge < 2 or edge >= (15 if style in [2, 4] else 13))):
			var material: int = fabric_bottom if bottom == 11 else fabric_under
			return [fabric_colour(bot_col if bottom == 11 else under_col, material), FABRIC_OFFSET[material]]
	if hosiery > 0 and y <= [0.0, -0.20, -0.30, -0.26, -0.49][hosiery]:
		var tint := 0.8
		if hosiery == 3:
			tint = 0.56 if (i + roundi(y * 24)) % 2 == 0 else 0.16
		return [skin.lerp(bot_col.darkened(0.52), tint), 0.003]
	if bottom in [1, 5, 7, 10, 11] and y > -0.23 and (i < 2 or i >= 14):
		return [fabric_colour(bot_col.darkened(0.22), fabric_bottom), 0.006]
	return [skin, 0.0]

func _skirt(rows: Array) -> void:
	if bottom not in [2, 4, 7]:
		return
	# High-resolution 64-segment 3D pleated skirt with real radial wave folds, valley shading,
	# contoured waistband and clean hem trim so skirts never read as flat painted stripes.
	var segs := 64
	var base_ring: Array = rows[15]
	var prev := []
	var steps := [15.0, 15.6, 16.5, 17.5, 18.5, 19.3, 20.0]
	for s_idx in steps.size():
		var row: float = steps[s_idx]
		var r_lo := mini(18, floori(row))
		var r_hi := mini(18, ceili(row))
		var r_t := row - floorf(row)
		var ring := []
		for i in segs:
			var f := i * 0.5
			var i0 := floori(f) % 32
			var i1 := (i0 + 1) % 32
			var ft := f - floorf(f)
			var p0: Vector3 = points[rows[r_lo][i0]].lerp(points[rows[r_lo][i1]], ft)
			var p1: Vector3 = points[rows[r_hi][i0]].lerp(points[rows[r_hi][i1]], ft)
			var point := p0.lerp(p1, r_t)
			var angle := TAU * i / segs
			var out := Vector3(sin(angle), 0, -cos(angle))
			var flare_t := maxf(0.0, row - 15.6)
			var flare := flare_t * (0.017 if bottom == 2 else (0.014 if bottom == 4 else 0.012))
			var pleat_amp := 0.0
			if bottom == 2:
				# Crisp accordion box pleats growing smoothly down from the waistband.
				pleat_amp = sin(angle * 16.0) * 0.013 * clampf(flare_t / 2.2, 0.0, 1.0)
			elif bottom == 4:
				# Overlapping armoured tasset panels (8 wide faceted flaps).
				pleat_amp = cos(angle * 8.0) * 0.011 * clampf(flare_t / 2.0, 0.0, 1.0)
			elif bottom == 7:
				# Soft flowing draped wrap folds.
				pleat_amp = sin(angle * 10.0 + 0.4) * 0.009 * clampf(flare_t / 2.5, 0.0, 1.0)
			point += out * (0.011 + flare + pleat_amp)
			if row > 18.0:
				var drop_t := row - 18.0
				point.y -= drop_t * [0.0, 0.0, 0.056, 0.0, 0.082, 0.0, 0.0, 0.078 + 0.044 * sin(angle)][bottom]
			var weight := smoothstep(15.8, 20.5, row) * 0.52
			ring.append(_vertex(point, 0, 6 if i <= segs / 2 else 8, weight))
		if s_idx > 0:
			for i in segs:
				if bottom == 7 and i in [6, 7, 8] and row > 18.2:
					continue
				var j := (i + 1) % segs
				var is_band := s_idx == 1
				var is_hem := s_idx == steps.size() - 1
				var shade := 1.0
				if bottom == 2:
					shade = 0.86 + 0.14 * (0.5 + 0.5 * sin(TAU * (i + 0.5) / segs * 16.0))
				elif bottom == 4:
					shade = 0.88 + 0.12 * (0.5 + 0.5 * cos(TAU * (i + 0.5) / segs * 8.0))
				elif bottom == 7:
					shade = 0.88 + 0.12 * (0.5 + 0.5 * sin(TAU * (i + 0.5) / segs * 10.0 + 0.4))
				var colour := trim if is_band else (bot_col.darkened(0.08) if is_hem else bot_col * Color(shade, shade, shade, 1.0))
				if bottom == 4 and not is_band:
					var seam_gap: bool = (i % 8) == 0
					colour = trim.darkened(0.18) if seam_gap else bot_col * Color(shade, shade, shade, 1.0)
				_quad(prev[i], prev[j], ring[j], ring[i], fabric_colour(colour, fabric_bottom))
		prev = ring
	# Suppress unused warning on base_ring
	var _unused := base_ring.size()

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
	# Rounded deltoid cap blending seamlessly from the sloped trapezius into upper arm & forearm.
	for spec in [[0.320, 0.036, 0.076, 0.052, 0.50, -0.020],
			[0.306, 0.050, 0.075, 0.048, 0.66, -0.011],
			[0.290, 0.058, 0.072, 0.042, 0.78, -0.004],
			[0.268, 0.062, 0.068, 0.036, 0.91, 0.0],
			[0.233, 0.056, 0.060, 0.026, 1, 0.003],
			[0.188, 0.049, 0.056, 0, 1, 0.005],
			[0.138, 0.042, 0.046, 0, 1, 0.008],
			[0.10, 0.038, 0.041, 0, 1, 0.010],
			[0.064, 0.042, 0.045, 0, 1, 0.009],
			[0.020, 0.039, 0.041, 0, 1, 0.007],
			[-0.04, 0.031, 0.032, 0, 1, 0.005],
			[-0.098, 0.026, 0.027, 0, 1, 0.004],
			[-0.14, 0.027, 0.027, 0, 1, 0.003]]:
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
			_join(loop, ring, fabric_colour(trim if y in [0.323, 0.233] else top_col.darkened(0.18), fabric_top), 0.013)
		else:
			_join(loop, ring, fabric_colour(top_col, fabric_top) if sleeve else skin, 0.005 if sleeve else 0.0)
		loop = ring

func _leg(loop: Array, side: int, bone: int) -> void:
	var t: float = 0.62 + 0.38 * p.thigh
	var calf: float = 0.73 + 0.27 * p.thick
	# Sculpted thigh flow into patella/knee hollow, curved gastrocnemius calf and slender ankle.
	for spec in [[-0.214, 0.106, 0.124, 0.010], [-0.258, 0.101, 0.114, 0.005],
			[-0.308, 0.092, 0.103, 0.0], [-0.366, 0.078, 0.086, -0.005],
			[-0.422, 0.062, 0.069, -0.006], [-0.458, 0.055, 0.063, -0.010],
			[-0.488, 0.053, 0.059, -0.007], [-0.522, 0.050, 0.053, 0.003],
			[-0.562, 0.057, 0.063, 0.014], [-0.602, 0.058, 0.066, 0.018],
			[-0.658, 0.048, 0.053, 0.014], [-0.728, 0.034, 0.038, 0.006],
			[-0.787, 0.030, 0.034, 0.0], [-0.819, 0.031, 0.035, 0.0]]:
		var ring := []
		var y: float = spec[0]
		var scale := lerpf(calf, t, smoothstep(-0.48, -0.28, y))
		for i in 24:
			var a := TAU * (i - 2) / 24
			var x := hip(p)
			var rx: float = minf(spec[1] * scale, x * 0.995)
			rx = lerpf(rx, x * 0.985, smoothstep(-0.40, -0.19, y))
			var back := maxf(0.0, -side * cos(a))
			var fwd := maxf(0.0, side * cos(a))
			var at := Vector3(side * (x + sin(a) * rx), y, -side * cos(a) * spec[2] * scale + spec[3])
			# Soft kneecap rounding forward and subtle popliteal hollow behind.
			if y > -0.52 and y < -0.41:
				var knee_env := exp(-pow((y + 0.468) / 0.032, 2.0))
				at.z -= fwd * 0.006 * knee_env
				at.z += back * 0.004 * knee_env
			# Smooth posterior thigh rollover from the glute instead of an abrupt under-shelf.
			if y > -0.41:
				var centre := hip(p) * 0.88
				var cheek := exp(-pow((absf(at.x) - centre) / 0.086, 2.0) - pow((y + 0.195) / 0.105, 2.0))
				var fade := 1.0 - smoothstep(-0.41, -0.19, y)
				at.z += back * cheek * fade * (0.038 + 0.026 * p.glute)
				if pelvic_detail:
					var cleft := exp(-pow(at.x / 0.008, 2.0) - pow((y + 0.19) / 0.055, 2.0))
					at.z -= back * cleft * fade * 0.010
			if y > -0.31:
				at.y -= 0.052 * maxf(-sin(a), 0.0) * smoothstep(-0.31, -0.21, y)
				ring.append(_vertex(at, 0, bone, 1.0 - smoothstep(-0.31, -0.16, y)))
			else:
				ring.append(_vertex(at, bone, bone + 1, 1.0 - smoothstep(-0.54, -0.42, y)))
		for i in 24:
			var j := (i + 1) % 24
			var panel := _leg_panel(y, i, side)
			_quad(loop[i], loop[j], ring[j], ring[i], panel[0], panel[1])
		loop = ring
