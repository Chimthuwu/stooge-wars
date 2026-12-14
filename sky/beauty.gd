extends RefCounted
# The feminine body, its species features and its wardrobe, drawn into a Sculpt.
#
# Every function here is handed the appearance array (`look`), the resolved proportions (`p`) and the
# palette (`pa`), and draws only into `s` (vertex-coloured skin and cloth) or `g` (the team/glow colour
# material). Nothing here knows about gameplay: the hit capsule is still the one in game.gd.
#
# The shapes are deliberately stylised: lofted torsos, teardrop busts built from overlapping lobes,
# rounded glute masses, sculpted faces. The flat-shaded sculpt turns the overlaps into one volume.

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static var anatomy_cache: Dictionary = {}
const ANATOMY_Y := [-0.29, -0.23, -0.17, -0.08, 0.0, 0.09, 0.16, 0.24, 0.32, 0.39, 0.45, 0.50]
const ANATOMY_WIDTH := [0.12, 0.15, 0.14, 0.13, 0.124, 0.148, 0.178, 0.208, 0.232, 0.216, 0.13, 0.065]
const ANATOMY_DEPTH := [0.09, 0.11, 0.102, 0.095, 0.092, 0.104, 0.118, 0.132, 0.14, 0.13, 0.095, 0.062]

# One continuous skin shell for torso, bust, pelvis and glutes. Its shared ring topology keeps the
# silhouette closed and smooth; chest and glute volume are integrated into the rings themselves.
static func anatomy_mesh(p: Dictionary, skin: Color) -> ArrayMesh:
	var cache_key := str([p.wide, p.waist, p.hip, p.glute, p.bust, p.shoulder, skin])
	if anatomy_cache.has(cache_key):
		return anatomy_cache[cache_key]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skin_tint := skin.lightened(0.025)
	const ROWS := 38
	const SIDES := 32
	var rings: Array[Array] = []
	for row in ROWS:
		var y := lerpf(-0.29, 0.50, float(row) / float(ROWS - 1))
		var section := clampi(ANATOMY_Y.bsearch(y), 1, ANATOMY_Y.size() - 1)
		var t := clampf((y - ANATOMY_Y[section - 1]) / (ANATOMY_Y[section] - ANATOMY_Y[section - 1]), 0.0, 1.0)
		var rx: float = lerpf(_anatomy_width(section - 1, p), _anatomy_width(section, p), t) * p.wide
		var rz: float = lerpf(ANATOMY_DEPTH[section - 1], ANATOMY_DEPTH[section], t) * p.wide
		var ring: Array[Vector3] = []
		for side in SIDES:
			var angle := TAU * float(side) / float(SIDES)
			var x: float = rx * cos(angle)
			var z: float = rz * sin(angle)
			var front := maxf(0.0, -sin(angle))
			var back := maxf(0.0, sin(angle))
			for sign_x in [-1.0, 1.0]:
				var lobe := exp(-pow((x - sign_x * 0.09 * p.wide) / 0.072, 2.0))
				var breast: float = (0.025 + 0.032 * p.bust) * exp(-pow((y - 0.19) / 0.105, 2.0)) * lobe * front
				var cheek: float = (0.02 + 0.035 * p.glute) * exp(-pow((y + 0.145) / 0.10, 2.0)) * lobe * back
				z += cheek - breast
			ring.append(Vector3(x, y, z))
		rings.append(ring)
	for row in ROWS - 1:
		for side in SIDES:
			var next := (side + 1) % SIDES
			var a: Vector3 = rings[row][side]
			var b: Vector3 = rings[row + 1][side]
			var c: Vector3 = rings[row + 1][next]
			var d: Vector3 = rings[row][next]
			_emit_ring_triangle(surface, a, b, c, skin_tint)
			_emit_ring_triangle(surface, a, c, d, skin_tint)
	var bottom_center := Vector3(0.0, rings[0][0].y, 0.0)
	var top_center := Vector3(0.0, rings[ROWS - 1][0].y, 0.0)
	for side in SIDES:
		var next := (side + 1) % SIDES
		_emit_cap_triangle(surface, bottom_center, rings[0][side], rings[0][next], Vector3.DOWN, skin_tint)
		_emit_cap_triangle(surface, top_center, rings[ROWS - 1][next], rings[ROWS - 1][side], Vector3.UP, skin_tint)
	surface.index()
	surface.generate_normals()
	var result := surface.commit()
	if anatomy_cache.size() >= 80:
		anatomy_cache.clear()
	anatomy_cache[cache_key] = result
	return result

static func _anatomy_width(index: int, p: Dictionary) -> float:
	var width: float = ANATOMY_WIDTH[index]
	if index in [0, 1, 2]:
		return width * p.hip
	if index in [3, 4]:
		return width * p.waist
	if index in [8, 9]:
		return width * p.shoulder
	return width

static func _emit_ring_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, colour: Color) -> void:
	var outward := Vector3((a.x + b.x + c.x) / 3.0, 0.0, (a.z + b.z + c.z) / 3.0)
	if (b - a).cross(c - a).dot(outward) > 0.0:
		var swap := b
		b = c
		c = swap
	for point in [a, b, c]:
		surface.set_color(colour)
		surface.add_vertex(point)

static func _emit_cap_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, colour: Color) -> void:
	if (b - a).cross(c - a).dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
	for point in [a, b, c]:
		surface.set_color(colour)
		surface.add_vertex(point)

# ---------------------------------------------------------------- which parts are skin

# How a top covers the bust: 0 bare skin, 1 suit, 2 trim, 3 skin with straps.
static func cup_style(look: Array) -> int:
	var top: int = look[16]
	if top == 0:
		match look[0]:
			5, 6: return 2
			9: return 1
			_: return 1
	match top:
		1, 2, 3, 4, 5, 7, 8: return 1
		6: return 2
		9, 10: return 3
		11: return 0
	return 1

static func glute_style(look: Array) -> int:
	var bottom: int = look[17]
	if bottom == 0:
		return 1 if look[0] <= 9 else 1
	match bottom:
		2, 3, 4, 6: return 1
		1, 5, 7, 8: return 0
	return 1

# ---------------------------------------------------------------- torso

static func torso(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var w: float = p.wide
	var hip: float = p.hip
	var waist: float = p.waist
	var thick: float = p.thick
	var skin: Color = pa.skin
	var dark := skin.darkened(0.18)
	# Pelvis lip to ribcage to the base of the neck. The waist pinches in between, the ribcage flares
	# under the bust, and the shoulders are a separate multiplier so a narrow waist can sit under a
	# broader frame without the whole body turning into one shape.
	# The continuous skin silhouette is generated once by anatomy_mesh() and attached at the torso
	# pivot. This builder now adds only surface detail and fitted clothing.
	# Navel, collarbones, the soft line under the bust.
	s.blob(v(0, 0.015, -0.098 * w), v(0.016, 0.028, 0.01), dark, 0.0, 2, 6)
	for side in [-1.0, 1.0]:
		s.tube([[v(side * 0.115 * w, 0.355, -0.142), 0.011, 0.008],
			[v(0, 0.335, -0.17 - 0.012 * p.bust), 0.008, 0.006],
			[v(side * 0.115 * w, 0.355, -0.142), 0.011, 0.008]], skin.lightened(0.06), 4)
		# The crease where the breast meets the ribs, so the shelf reads from the front.
		s.tube([[v(side * 0.1 * w, 0.15, -0.11), 0.015, 0.008],
			[v(side * 0.03 * w, 0.142, -0.124), 0.013, 0.007]], dark, 4)
	# The spine groove: a soft shadow down the back.
	s.tube([[v(0, -0.02, 0.098 * w), 0.012, 0.006], [v(0, 0.2, 0.12 * w), 0.012, 0.006],
		[v(0, 0.34, 0.105 * w), 0.01, 0.005]], dark, 4)
	# A toned stomach: two long creases and the obliques, only when the muscle slider is up.
	if p.muscle > 1.04:
		for side in [-1.0, 1.0]:
			s.tube([[v(side * 0.028 * w, 0.09, -0.1), 0.006, 0.004],
				[v(side * 0.022 * w, 0.0, -0.1), 0.006, 0.004]], skin.darkened(0.12), 3)
			s.tube([[v(side * 0.1 * w, 0.15, -0.075), 0.006, 0.004],
				[v(side * 0.07 * w, 0.02, -0.09), 0.005, 0.003]], skin.darkened(0.1), 3)
	markings(s, g, look, p, pa, true)
	top(s, g, look, p, pa, suit, trim)

# ---------------------------------------------------------------- clothing: tops

static func top(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var top: int = look[16]
	var w: float = p.wide
	var waist: float = p.waist
	var skin: Color = pa.skin
	var dark := suit.darkened(0.35)
	var light := suit.lightened(0.18)
	match top:
		0: _builtin_top(s, g, look, p, pa, suit, trim)
		1:   # bikini: a narrow band under the bust and straps to the neck
			s.tube([[v(-0.15 * w, 0.17, -0.115), 0.018, 0.012], [v(0, 0.165, -0.13), 0.02, 0.013],
				[v(0.15 * w, 0.17, -0.115), 0.018, 0.012]], suit, 6)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.1 * w, 0.175, -0.126), 0.01, 0.006],
					[v(side * 0.045 * w, 0.36, -0.14), 0.009, 0.006],
					[v(side * 0.02 * w, 0.43, -0.1), 0.008, 0.005]], suit, 4)
			g.blob(v(0, 0.165, -0.142), v(0.018, 0.018, 0.008), Color.WHITE, 0.0, 2, 6)
		2:   # halter: the band, and a strap up the back of the neck
			s.tube([[v(-0.15 * w, 0.175, -0.115), 0.02, 0.013], [v(0, 0.17, -0.135), 0.022, 0.014],
				[v(0.15 * w, 0.175, -0.115), 0.02, 0.013]], suit, 6)
			s.tube([[v(-0.08 * w, 0.19, -0.135), 0.012, 0.008], [v(0, 0.42, -0.02), 0.011, 0.007]], suit, 4)
			s.tube([[v(0.08 * w, 0.19, -0.135), 0.012, 0.008], [v(0, 0.42, -0.02), 0.011, 0.007]], suit, 4)
		3:   # corset: a boned wrap from the hip bones to just under the bust
			s.tube([[v(0, -0.06, 0.0), 0.13 * w * waist + 0.008, 0.1 * w + 0.008],
				[v(0, 0.06, -0.006), 0.152 * w + 0.008, 0.112 * w + 0.008],
				[v(0, 0.17, -0.01), 0.185 * w + 0.008, 0.126 * w + 0.008]], suit, 12, 0.004)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.11 * w, -0.04, -0.09), 0.01, 0.006],
					[v(side * 0.11 * w, 0.16, -0.11), 0.01, 0.006]], trim, 4)
			for i in 5:
				var y := 0.0 + i * 0.034
				s.tube([[v(-0.085 * w, y, -0.112), 0.006, 0.004], [v(0.085 * w, y + 0.016, -0.112), 0.006, 0.004]], light, 3)
				g.blob(v(0, y + 0.008, -0.118), v(0.007, 0.007, 0.004), Color.WHITE, 0.0, 2, 5)
		4:   # crop top: covers the bust, leaves the midriff bare
			s.tube([[v(0, 0.14, -0.01), 0.183 * w + 0.006, 0.122 * w + 0.006],
				[v(0, 0.28, -0.006), 0.214 * w + 0.006, 0.136 * w + 0.006],
				[v(0, 0.36, 0.0), 0.2 * w + 0.006, 0.13 * w + 0.006]], suit, 12, 0.004)
			s.tube([[v(-0.17 * w, 0.145, -0.1), 0.016, 0.01], [v(0.17 * w, 0.145, -0.1), 0.016, 0.01]], trim, 5)
		5:   # bodysuit: a high-cut shell over the whole torso
			s.tube([[v(0, -0.16, 0.012), 0.154 * w * p.hip + 0.006, 0.112 * w + 0.006],
				[v(0, -0.02, 0.0), 0.126 * w * waist + 0.006, 0.094 * w + 0.006],
				[v(0, 0.16, -0.01), 0.18 * w + 0.006, 0.12 * w + 0.006],
				[v(0, 0.3, -0.004), 0.226 * w + 0.006, 0.138 * w + 0.006],
				[v(0, 0.4, 0.0), 0.19 * w + 0.006, 0.12 * w + 0.006]], suit, 14, 0.004)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.06 * w, 0.34, -0.14), 0.01, 0.006], [v(side * 0.12 * w, 0.42, -0.02), 0.009, 0.005]], trim, 4)
			g.plate(v(0, 0.24, -0.148), v(0.03, 0.1, 0.008), Color.WHITE, 0.0)
		6:   # armoured bra: plates over the cups and thick shoulder straps
			for side in [-1.0, 1.0]:
				s.plate(v(side * 0.095 * w, 0.235, -0.15 - 0.02 * p.bust), v(0.16 * w, 0.15, 0.05), trim, 0.04, v(0, 0, side * 0.25))
				s.tube([[v(side * 0.05 * w, 0.33, -0.14), 0.018, 0.01], [v(side * 0.17 * w, 0.4, -0.01), 0.016, 0.009]], trim.darkened(0.1), 4)
			s.tube([[v(-0.17 * w, 0.17, -0.1), 0.016, 0.01], [v(0.17 * w, 0.17, -0.1), 0.016, 0.01]], trim.darkened(0.2), 5)
			g.plate(v(0, 0.24, -0.19 - 0.02 * p.bust), v(0.035, 0.07, 0.008), Color.WHITE, 0.0)
		7:   # tank: a soft scoop-neck vest
			s.tube([[v(0, -0.06, 0.0), 0.13 * w * waist + 0.006, 0.1 * w + 0.006],
				[v(0, 0.1, -0.006), 0.158 * w + 0.006, 0.112 * w + 0.006],
				[v(0, 0.26, -0.006), 0.216 * w + 0.006, 0.138 * w + 0.006],
				[v(0, 0.37, 0.0), 0.2 * w + 0.006, 0.13 * w + 0.006]], suit, 12, 0.004)
			s.tube([[v(-0.14 * w, 0.37, -0.09), 0.012, 0.008], [v(0, 0.33, -0.15), 0.012, 0.008], [v(0.14 * w, 0.37, -0.09), 0.012, 0.008]], trim, 4)
		8:   # off the shoulders: a band across the chest and upper arms
			s.tube([[v(-0.27 * w, 0.28, -0.03), 0.045, 0.03], [v(-0.16 * w, 0.31, -0.11), 0.04, 0.025],
				[v(0, 0.32, -0.15), 0.05, 0.03], [v(0.16 * w, 0.31, -0.11), 0.04, 0.025],
				[v(0.27 * w, 0.28, -0.03), 0.045, 0.03]], suit, 8)
			g.tube([[v(-0.2 * w, 0.305, -0.09), 0.008, 0.005], [v(0.2 * w, 0.305, -0.09), 0.008, 0.005]], Color.WHITE, 4)
		9:   # harness: straps and studs, almost all skin
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.02 * w, 0.41, -0.1), 0.012, 0.008],
					[v(side * 0.14 * w, 0.24, -0.14), 0.012, 0.008],
					[v(side * 0.1 * w, 0.05, -0.1), 0.012, 0.008],
					[v(side * 0.02 * w, 0.0, -0.06), 0.012, 0.008]], suit, 4)
				g.blob(v(side * 0.14 * w, 0.24, -0.152), v(0.014, 0.014, 0.007), Color.WHITE, 0.0, 2, 6)
			s.tube([[v(-0.1 * w, 0.18, -0.115), 0.01, 0.007], [v(0, 0.0, -0.1), 0.01, 0.007], [v(0.1 * w, 0.18, -0.115), 0.01, 0.007]], suit, 4)
		10:   # sheer: a light shell over the skin
			s.tube([[v(0, -0.02, 0.0), 0.128 * w * waist + 0.005, 0.096 * w + 0.005],
				[v(0, 0.16, -0.01), 0.182 * w + 0.005, 0.122 * w + 0.005],
				[v(0, 0.3, -0.004), 0.229 * w + 0.005, 0.14 * w + 0.005],
				[v(0, 0.39, 0.0), 0.2 * w + 0.005, 0.128 * w + 0.005]], suit.lightened(0.35), 12, 0.004)
			g.tube([[v(-0.16 * w, 0.19, -0.1), 0.006, 0.004], [v(0.16 * w, 0.19, -0.1), 0.006, 0.004]], Color.WHITE, 4)
		11:  # bare: nothing but a little shine on the skin
			g.plate(v(0, 0.24, -0.145 - 0.02 * p.bust), v(0.012, 0.05, 0.004), Color.WHITE, 0.0)
	_shoulder_sleeves(s, g, look, p, pa, suit, trim)

# The signature garment each feminine body used to be built with, kept as the "built in" choice.
static func _builtin_top(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var w: float = p.wide
	var bust: float = p.bust
	var dark := suit.darkened(0.4)
	match look[0]:
		5:   # VALKYRIE: a light chestplate and a shoulder harness
			s.plate(v(0, 0.3, -0.185 - 0.02 * bust), v(0.2 * w, 0.2, 0.06), trim, 0.05, v(-0.08, 0, 0))
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.02, 0.4, -0.14), 0.03, 0.02], [v(side * 0.16 * w, 0.34, -0.15), 0.026, 0.018],
					[v(side * 0.22 * w, 0.22, -0.11), 0.024, 0.016]], trim, 4)
			g.plate(v(0, 0.36, -0.16), v(0.05, 0.085, 0.012), Color.WHITE, 0.0)
		6:   # AMAZON: armour over all of it
			s.plate(v(0, 0.3, -0.19), v(0.3 * w, 0.26, 0.09), trim, 0.07, v(-0.06, 0, 0))
			s.tube([[v(0, 0.43, 0.02), 0.155 * w, 0.1], [v(0, 0.52, 0.01), 0.125 * w, 0.09]], trim.darkened(0.15), 10)
			g.plate(v(0, 0.31, -0.245), v(0.04, 0.1, 0.012), Color.WHITE, 0.0)
		7:   # SIREN: off one shoulder, and a stone at the throat
			s.tube([[v(-0.14 * w, 0.42, -0.09), 0.05, 0.02], [v(0, 0.33, -0.155), 0.06, 0.02],
				[v(0.15 * w, 0.44, -0.07), 0.045, 0.02]], trim, 4)
			g.blob(v(0, 0.2, -0.2 - 0.02 * bust), v(0.018, 0.018, 0.012), Color.WHITE, 0.0, 2, 6)
		8:   # VENUS: laced, with every crossing lit
			for i in 5:
				var y := 0.0 + i * 0.062
				s.tube([[v(-0.105 * w, y, -0.15), 0.011, 0.011], [v(0.105 * w, y + 0.024, -0.15), 0.011, 0.011]], dark, 3)
				g.blob(v(0, y + 0.012, -0.165), v(0.012, 0.012, 0.008), Color.WHITE, 0.0, 2, 6)
			s.plate(v(0, 0.285, -0.175 - 0.02 * bust), v(0.26 * w, 0.11, 0.05), trim.darkened(0.1), 0.05)
		9:   # BOMBSHELL: a halter, and a belt worn low
			s.tube([[v(0, 0.4, -0.13), 0.05, 0.02], [v(0, 0.33, -0.19), 0.06, 0.02],
				[v(0, 0.22, -0.215 - 0.03 * bust), 0.075, 0.02]], trim, 4)
			s.plate(v(0, 0.0, -0.135), v(0.22 * w, 0.07, 0.06), trim.darkened(0.35), 0.05)
			g.plate(v(0, 0.0, -0.17), v(0.05, 0.025, 0.012), Color.WHITE, 0.0)
		_:
			s.tube([[v(0, 0.26, -0.14), 0.2 * w, 0.06], [v(0, 0.17, -0.12), 0.18 * w, 0.05]], trim, 10)

# A cropped sleeve or bracer on each upper arm, when the top has one.
static func _shoulder_sleeves(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var top: int = look[16]
	if top in [0, 6]:
		return
	for side in [-1.0, 1.0]:
		s.tube([[v(side * 0.28 * p.wide * p.shoulder, 0.34, 0.0), 0.06 * p.thick, 0.06 * p.thick],
			[v(side * 0.3 * p.wide * p.shoulder, 0.27, 0.0), 0.055 * p.thick, 0.055 * p.thick]], suit.darkened(0.15), 7)

# ---------------------------------------------------------------- bust

static func bust(s, g, look: Array, p: Dictionary, pa: Dictionary, side: float, suit: Color, trim: Color) -> void:
	var bust: float = p.bust
	var w: float = p.wide
	var r := minf(0.19, (0.042 + 0.031 * bust + 0.012 * maxf(0.0, bust - 2.0)) * w)
	var style := cup_style(look)
	var colour: Color = pa.skin
	if style == 1:
		colour = suit
	elif style == 2:
		colour = trim
	var dark := colour.darkened(0.22)
	# Three overlapping lobes: a full lower pole, the round main mass and a shallow upper slope. The
	# silhouette is a teardrop, not a sphere, and the lower lobe is what moves when it bounces.
	s.blob(v(side * 0.004, -0.012, -r * 0.58), v(r, r * 1.04, r * 0.92), colour, 0.012, 6, 12)
	s.blob(v(0, -r * 0.6, -r * 0.5), v(r * 0.8, r * 0.72, r * 0.8), colour.darkened(0.03), 0.01, 5, 10)
	s.blob(v(0, r * 0.52, -r * 0.42), v(r * 0.74, r * 0.55, r * 0.68), colour.lightened(0.03), 0.014, 4, 10)
	if style == 0:
		# Bare: the areola and nipple, so the anatomy reads rather than looking like two balloons.
		s.blob(v(0, -r * 0.08, -r * 1.42), v(r * 0.3, r * 0.3, r * 0.12), pa.lip.darkened(0.02), 0.0, 3, 8)
		s.blob(v(0, -r * 0.08, -r * 1.5), v(r * 0.12, r * 0.12, r * 0.06), pa.lip.darkened(0.25), 0.0, 2, 6)
	elif style == 3:
		# Straps over skin: the breast still shows between them.
		s.blob(v(0, -r * 0.08, -r * 1.42), v(r * 0.24, r * 0.24, r * 0.1), pa.lip.darkened(0.05), 0.0, 3, 8)
		s.tube([[v(-r * 1.05, 0.0, -r * 1.02), 0.008, 0.006], [v(0, -r * 0.1, -r * 1.48), 0.008, 0.006],
			[v(r * 1.05, 0.0, -r * 1.02), 0.008, 0.006]], suit, 4)
	else:
		# A thin lit line along the upper edge and a darker band under the cup.
		s.tube([[v(-r * 0.8, r * 0.15, -r * 1.2), 0.007, 0.005], [v(0, r * 0.35, -r * 1.4), 0.007, 0.005],
			[v(r * 0.8, r * 0.15, -r * 1.2), 0.007, 0.005]], trim.lightened(0.15), 4)
		s.tube([[v(-r * 0.7, -r * 0.82, -r * 1.1), 0.008, 0.006], [v(r * 0.7, -r * 0.82, -r * 1.1), 0.008, 0.006]], dark, 4)
		g.blob(v(0, -r * 0.15, -r * 1.48), v(r * 0.07, r * 0.07, r * 0.03), Color.WHITE, 0.0, 2, 6)

# ---------------------------------------------------------------- hips and glutes

static func hips(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var w: float = p.wide
	var hip: float = p.hip
	var glute: float = p.glute
	var skin: Color = pa.skin
	var dark := skin.darkened(0.16)
	var bottom: int = look[17]
	# The pelvis: wide at the hip bones, narrow at the waist, with the crease between the cheeks.
	# Pelvic skin comes from the connected anatomy surface; clothing and optional markings remain here.
	markings(s, g, look, p, pa, false)
	_bottom(s, g, look, p, pa, suit, trim)

static func glute(s, g, look: Array, p: Dictionary, pa: Dictionary, side: float, suit: Color, trim: Color) -> void:
	var hip: float = p.hip
	var glute: float = p.glute
	var w: float = p.wide
	var rx := (0.088 + 0.03 * glute) * w * hip
	var ry := (0.078 + 0.022 * glute) * w
	var rz := (0.082 + 0.034 * glute) * w
	var style := glute_style(look)
	var colour: Color = pa.skin
	if style == 1:
		colour = suit
	elif style == 2:
		colour = trim
	# Upper fullness, the lower cheek and its under-curve, split so the bounce has a visible bottom edge.
	s.blob(v(side * 0.008, 0.014, 0.026), v(rx, ry, rz), colour, 0.01, 5, 10)
	s.blob(v(0, -ry * 0.55, 0.042), v(rx * 0.9, ry * 0.75, rz * 0.95), colour.darkened(0.03), 0.012, 5, 9)
	s.blob(v(0, -ry * 0.98, 0.02), v(rx * 0.62, ry * 0.5, rz * 0.7), colour.darkened(0.06), 0.012, 4, 8)
	if style == 0:
		# A darker inner crease and a highlight on the upper cheek.
		s.tube([[v(-side * rx * 0.8, -ry * 0.2, rz * 0.7), 0.009, 0.006],
			[v(-side * rx * 0.5, -ry * 1.05, rz * 0.5), 0.009, 0.006]], colour.darkened(0.26), 4)
		s.tube([[v(-rx * 0.5, ry * 0.7, rz * 0.55), 0.006, 0.004], [v(rx * 0.5, ry * 0.7, rz * 0.55), 0.006, 0.004]], colour.lightened(0.08), 3)
	else:
		s.tube([[v(-rx * 0.8, -ry * 0.1, rz * 0.9), 0.008, 0.006], [v(rx * 0.8, -ry * 0.1, rz * 0.9), 0.008, 0.006]], trim.darkened(0.1), 4)
		g.blob(v(0, ry * 0.4, rz * 0.95), v(0.012, 0.012, 0.005), Color.WHITE, 0.0, 2, 6)

static func _bottom(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var w: float = p.wide
	var hip: float = p.hip
	var bottom: int = look[17]
	var dark := suit.darkened(0.4)
	var light := suit.lightened(0.15)
	match bottom:
		0: _builtin_bottom(s, g, look, p, pa, suit, trim)
		1:   # bikini: two small triangles and a tie at each hip
			s.plate(v(0, 0.66, -0.108 * w), v(0.12 * w, 0.11, 0.04), suit, 0.02, v(0.1, 0, 0))
			s.plate(v(0, 0.69, 0.122 * w), v(0.13 * w, 0.09, 0.035), suit, 0.02, v(-0.08, 0, 0))
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.155 * w * hip, 0.73, -0.04), 0.008, 0.006], [v(side * 0.155 * w * hip, 0.73, 0.06), 0.008, 0.006]], light, 3)
			g.blob(v(0, 0.66, -0.13 * w), v(0.012, 0.012, 0.006), Color.WHITE, 0.0, 2, 6)
		2:   # micro skirt: a short pleated flare round the hips
			for i in 12:
				var a := i * TAU / 12.0
				var out := v(sin(a), 0, -cos(a))
				var top := v(out.x * 0.16 * w * hip, 0.79, out.z * 0.11 * w)
				var hem := v(out.x * 0.27 * w * hip, 0.6 + 0.02 * sin(i * 3.1), out.z * 0.2 * w)
				s.tube([[top, 0.06, 0.012], [top.lerp(hem, 0.55), 0.07, 0.01], [hem, 0.06, 0.008]], suit.darkened(0.06 * (i % 3)), 4)
			s.tube([[v(0, 0.79, 0.0), 0.16 * w * hip + 0.01, 0.11 * w + 0.01]], trim, 10)
			g.tube([[v(-0.16 * w, 0.795, -0.02), 0.006, 0.004], [v(0.16 * w, 0.795, -0.02), 0.006, 0.004]], Color.WHITE, 3)
		3:   # shorts: a tight shell over the hips and the tops of the thighs
			s.tube([[v(0, 0.6, 0.01), 0.14 * w * hip + 0.006, 0.1 * w + 0.006],
				[v(0, 0.66, 0.01), 0.168 * w * hip + 0.006, 0.118 * w + 0.006],
				[v(0, 0.74, 0.01), 0.172 * w * hip + 0.006, 0.12 * w + 0.006],
				[v(0, 0.8, 0.01), 0.14 * w + 0.006, 0.1 * w + 0.006]], suit, 12, 0.004)
			for side in [-1.0, 1.0]:
				g.tube([[v(side * 0.11 * w, 0.62, -0.08), 0.006, 0.004], [v(side * 0.11 * w, 0.79, -0.06), 0.006, 0.004]], Color.WHITE, 3)
		4:   # armoured skirt: plates hung from a belt
			s.tube([[v(0, 0.79, 0.0), 0.165 * w * hip, 0.112 * w]], trim.darkened(0.2), 10)
			for i in 8:
				var a := 0.4 + i * (TAU - 0.8) / 7.0
				var out := v(sin(a), 0, -cos(a))
				s.plate(v(out.x * 0.19 * w * hip, 0.68, out.z * 0.13 * w), v(0.09, 0.18, 0.03), trim.darkened(0.06 * (i % 3)), 0.03, v(0, -a, 0))
			g.blob(v(0, 0.72, -0.145 * w), v(0.02, 0.02, 0.01), Color.WHITE, 0.0, 2, 6)
		5:   # belted: a wide belt and a strap or two, nothing else
			s.tube([[v(0, 0.77, 0.0), 0.164 * w * hip, 0.112 * w], [v(0, 0.82, 0.0), 0.148 * w, 0.105 * w]], dark, 10)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.05 * w, 0.78, -0.11), 0.012, 0.008], [v(side * 0.11 * w, 0.64, -0.09), 0.012, 0.008],
					[v(side * 0.07 * w, 0.6, -0.02), 0.012, 0.008]], suit, 4)
			g.plate(v(0, 0.78, -0.118 * w), v(0.04, 0.03, 0.008), Color.WHITE, 0.0)
		6:   # leggings: a full sheath, continued down the legs
			s.tube([[v(0, 0.6, 0.01), 0.14 * w * hip + 0.006, 0.1 * w + 0.006],
				[v(0, 0.68, 0.012), 0.174 * w * hip + 0.006, 0.12 * w + 0.006],
				[v(0, 0.78, 0.012), 0.168 * w * hip + 0.006, 0.116 * w + 0.006],
				[v(0, 0.83, 0.01), 0.12 * w + 0.006, 0.096 * w + 0.006]], suit.darkened(0.1), 12, 0.004)
		7:   # sarong: a long panel over one hip, tied at the waist
			s.tube([[v(0, 0.8, 0.0), 0.166 * w * hip, 0.112 * w]], trim.darkened(0.25), 10)
			s.sheet(v(-0.06 * w, 0.8, 0.02), [v(-0.2 * w, 0.64, 0.1), v(-0.24 * w, 0.42, 0.12), v(-0.12 * w, 0.3, 0.1), v(0.02 * w, 0.5, 0.1)], suit.lightened(0.05), 0.008)
			g.blob(v(-0.12 * w, 0.8, -0.06), v(0.018, 0.018, 0.008), Color.WHITE, 0.0, 2, 6)
		8:   # bare
			g.blob(v(0, 0.64, -0.1 * w), v(0.02, 0.02, 0.008), Color.WHITE, 0.0, 2, 6)

static func _builtin_bottom(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var w: float = p.wide
	var hip: float = p.hip
	var dark := suit.darkened(0.45)
	# A high-cut line round the hips, and a short panel or plates at the back.
	s.tube([[v(0, 0.65, 0.01), 0.12 * w, 0.1 * w], [v(0, 0.72, 0.01), 0.166 * w * hip, 0.116 * w * hip],
		[v(0, 0.8, 0.01), 0.132 * w, 0.104 * w]], dark, 12)
	match look[0]:
		7, 8:
			s.tube([[v(0, 0.76, 0.12), 0.1, 0.02], [v(0, 0.56, 0.115), 0.11, 0.015], [v(0, 0.42, 0.1), 0.07, 0.012]], suit.darkened(0.1), 4)
		_:
			for side in [-1.0, 1.0]:
				s.plate(v(side * 0.155 * w * hip, 0.72, -0.01), v(0.075, 0.16, 0.16), trim.darkened(0.2), 0.07, v(0, 0, side * 0.22))
				g.tube([[v(side * 0.09 * w, 0.68, -0.085), 0.011, 0.011], [v(side * 0.14 * w, 0.76, -0.055), 0.011, 0.011]], Color.WHITE, 4)

# ---------------------------------------------------------------- limbs

static func upper_arm(s, g, look: Array, p: Dictionary, pa: Dictionary, side: float, suit: Color, trim: Color) -> void:
	var t: float = p.thick
	var skin: Color = pa.skin
	s.tube([[v(0, 0.02, 0), 0.058 * t, 0.058 * t], [v(0, -0.1, 0), 0.05 * t, 0.052 * t],
		[v(0, -0.25, 0), 0.041 * t, 0.043 * t]], skin, 8)
	# The deltoid is part of the shoulder it hangs from, so it follows the shoulder line a little: the
	# cap stays a rounded joint on a wider or narrower frame instead of a fixed ball beside it.
	var cap: float = lerpf(1.0, p.shoulder, 0.7)
	s.blob(v(0, 0.015, 0), v(0.068 * cap, 0.064, 0.07 * cap), skin, 0.05, 3, 8)
	if look[16] == 6:
		s.blob(v(side * 0.02, 0.02, 0), v(0.082, 0.06, 0.086), trim, 0.06, 3, 8)
	g.tube([[v(0, -0.19, 0), 0.045 * t, 0.045 * t], [v(0, -0.21, 0), 0.044 * t, 0.044 * t]], Color.WHITE, 8)
	if look[22] == 2:   # an alien's lit vein down the arm
		g.tube([[v(side * 0.03, 0.0, -0.03), 0.006, 0.006], [v(side * 0.02, -0.2, -0.02), 0.005, 0.005]], Color.WHITE, 4)

static func forearm(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var t: float = p.thick
	var skin: Color = pa.skin
	s.tube([[v(0, 0.01, 0), 0.044 * t, 0.045 * t], [v(0, -0.11, 0), 0.038 * t, 0.039 * t],
		[v(0, -0.2, 0), 0.031 * t, 0.032 * t]], skin, 8)
	s.blob(v(0, -0.245, 0), v(0.036, 0.05, 0.036), skin.darkened(0.04), 0.06, 3, 7)
	g.plate(v(0, -0.12, -0.05 * t), v(0.016, 0.05, 0.008), Color.WHITE, 0.0)
	if look[22] == 2:
		g.tube([[v(0.02, -0.02, -0.02), 0.005, 0.005], [v(0.01, -0.2, -0.02), 0.004, 0.004]], Color.WHITE, 4)

static func thigh(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var t: float = p.thigh
	var skin: Color = pa.skin
	s.tube([[v(0, 0.03, 0), 0.105 * t, 0.105 * t], [v(0, -0.1, 0), 0.09 * t, 0.092 * t],
		[v(0, -0.33, 0), 0.055 * t, 0.057 * t]], skin, 8)
	if look[18] == 0 and look[17] in [0, 2, 3, 4, 6]:
		s.tube([[v(0, -0.09, 0), 0.095 * t, 0.095 * t], [v(0, -0.13, 0), 0.091 * t, 0.091 * t]], trim, 8)
	var legwear: int = look[19]
	if legwear == 1:
		s.tube([[v(0, -0.04, 0), 0.1 * t, 0.1 * t], [v(0, -0.33, 0), 0.056 * t, 0.057 * t]], suit.darkened(0.08), 8)
	elif legwear == 2:
		s.tube([[v(0, -0.02, 0), 0.102 * t, 0.102 * t], [v(0, -0.33, 0), 0.056 * t, 0.057 * t]], suit.darkened(0.05), 8)
		s.tube([[v(0, -0.02, 0), 0.104 * t, 0.104 * t], [v(0, -0.05, 0), 0.103 * t, 0.103 * t]], trim, 8)
	elif legwear == 4:
		s.tube([[v(0, -0.18, 0), 0.082 * t, 0.082 * t], [v(0, -0.33, 0), 0.057 * t, 0.058 * t]], suit.darkened(0.08), 8)
	# The bottom and the footwear continue onto the leg, so leggings and thigh boots are one piece.
	if look[17] == 6:
		s.tube([[v(0, 0.03, 0), 0.106 * t, 0.106 * t], [v(0, -0.33, 0), 0.056 * t, 0.057 * t]], suit.darkened(0.1), 8)
	elif look[17] == 3:
		s.tube([[v(0, 0.03, 0), 0.106 * t, 0.106 * t], [v(0, -0.13, 0), 0.09 * t, 0.092 * t]], suit, 8)
	if look[18] == 3:
		s.tube([[v(0, 0.05, 0), 0.108 * t, 0.108 * t], [v(0, -0.2, 0), 0.085 * t, 0.086 * t]], suit.darkened(0.35), 8)

static func shin(s, g, look: Array, p: Dictionary, pa: Dictionary, side: float, suit: Color, trim: Color) -> void:
	var t: float = p.thigh
	var skin: Color = pa.skin
	s.tube([[v(0, 0.01, 0), 0.056 * t, 0.056 * t], [v(0, -0.15, -0.006), 0.052 * t, 0.056 * t],
		[v(0, -0.31, 0), 0.04 * t, 0.042 * t]], skin, 8)
	s.blob(v(0, 0.0, -0.012), v(0.052 * t, 0.052 * t, 0.045 * t), skin, 0.08, 3, 6)
	if look[17] == 6:
		s.tube([[v(0, 0.01, 0), 0.057 * t, 0.057 * t], [v(0, -0.31, 0), 0.041 * t, 0.043 * t]], suit.darkened(0.1), 8)
	if look[18] == 3:
		s.tube([[v(0, 0.01, 0), 0.058 * t, 0.058 * t], [v(0, -0.31, 0), 0.042 * t, 0.044 * t]], suit.darkened(0.35), 8)
	elif look[18] == 1:
		s.tube([[v(0, -0.12, 0), 0.052 * t, 0.054 * t], [v(0, -0.31, 0), 0.042 * t, 0.044 * t]], suit.darkened(0.2), 8)
	var legwear: int = look[19]
	if legwear in [1, 2]:
		s.tube([[v(0, 0.01, 0), 0.057 * t, 0.057 * t], [v(0, -0.31, 0), 0.041 * t, 0.043 * t]], suit.darkened(0.08), 8)
		if legwear == 2:
			s.tube([[v(0, 0.0, 0), 0.059 * t, 0.059 * t], [v(0, -0.02, 0), 0.058 * t, 0.058 * t]], trim, 8)
	elif legwear == 3:
		# fishnets: a handful of crossing lines, so it reads without thousands of triangles
		for i in 4:
			var a := -0.035 + i * 0.02
			s.tube([[v(-0.05 * t, 0.0, a), 0.003, 0.003], [v(0.05 * t, -0.3, a), 0.003, 0.003]], suit.darkened(0.25), 3)
			s.tube([[v(0.05 * t, 0.0, a), 0.003, 0.003], [v(-0.05 * t, -0.3, a), 0.003, 0.003]], suit.darkened(0.25), 3)
	elif legwear == 4:
		s.tube([[v(0, 0.01, 0), 0.057 * t, 0.057 * t], [v(0, -0.16, 0), 0.053 * t, 0.055 * t]], suit.darkened(0.08), 8)
		s.tube([[v(0, -0.15, 0), 0.055 * t, 0.057 * t], [v(0, -0.18, 0), 0.054 * t, 0.056 * t]], trim, 8)
	g.plate(v(side * 0.02, -0.18, -0.058 * t), v(0.014, 0.08, 0.008), Color.WHITE, 0.0)
	if look[22] == 2:
		g.tube([[v(0.02, -0.02, -0.03), 0.004, 0.004], [v(0.01, -0.25, -0.02), 0.004, 0.004]], Color.WHITE, 4)

static func boot(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var t: float = p.thigh
	var foot: int = look[18]
	if foot == 5:   # barefoot: just the foot
		s.tube([[v(0, -0.03, 0.06), 0.05 * t, 0.035], [v(0, -0.02, -0.02), 0.058 * t, 0.045],
			[v(0, -0.045, -0.12), 0.05 * t, 0.03]], pa.skin, 8)
		_soles(s, t, trim)
	elif foot == 2:   # strappy heels
		s.tube([[v(0, -0.06, 0.07), 0.045 * t, 0.03], [v(0, -0.03, 0.0), 0.052 * t, 0.035],
			[v(0, -0.055, -0.13), 0.045 * t, 0.022]], suit.darkened(0.3), 8)
		for i in 3:
			s.tube([[v(-0.04 * t, -0.005 - i * 0.012, 0.03 - i * 0.03), 0.006, 0.005],
				[v(0.04 * t, -0.005 - i * 0.012, 0.03 - i * 0.03), 0.006, 0.005]], trim, 3)
		s.tube([[v(0, -0.04, 0.05), 0.026, 0.022], [v(0, -0.14, 0.07), 0.03, 0.022]], suit.darkened(0.4), 6)
		_soles(s, t, trim)
	elif foot == 4:   # sneakers
		s.tube([[v(0, -0.03, 0.07), 0.058 * t, 0.04], [v(0, -0.02, -0.02), 0.066 * t, 0.05],
			[v(0, -0.035, -0.16), 0.058 * t, 0.032]], suit, 8)
		s.plate(v(0, -0.075, -0.05), v(0.15 * t, 0.03, 0.28), trim.lightened(0.2), 0.02)
		s.tube([[v(0, 0.01, 0.0), 0.06 * t, 0.045], [v(0, 0.05, 0.01), 0.055 * t, 0.04]], trim, 8)
		g.plate(v(0, -0.02, 0.08), v(0.05, 0.016, 0.01), Color.WHITE, 0.0)
	elif foot == 3:   # thigh boots: a tall shaft, folded at the top
		s.tube([[v(0, -0.04, 0.07), 0.058 * t, 0.04], [v(0, -0.025, -0.01), 0.068 * t, 0.052],
			[v(0, -0.045, -0.12), 0.062 * t, 0.036], [v(0, -0.06, -0.175), 0.032, 0.02]], suit.darkened(0.35), 8)
		s.tube([[v(0, 0.0, 0.0), 0.072 * t, 0.07 * t], [v(0, 0.3, 0.0), 0.07 * t, 0.068 * t]], suit.darkened(0.35), 8)
		s.tube([[v(0, 0.28, 0.0), 0.076 * t, 0.074 * t], [v(0, 0.31, 0.0), 0.074 * t, 0.072 * t]], trim, 8)
		s.plate(v(0, -0.09, -0.045), v(0.12 * t, 0.02, 0.25), trim.darkened(0.5), 0.03)
		s.tube([[v(0, -0.05, 0.05), 0.032, 0.028], [v(0, -0.14, 0.065), 0.038, 0.028]], suit.darkened(0.5), 6)
		g.plate(v(0, -0.02, 0.08), v(0.045, 0.016, 0.01), Color.WHITE, 0.0)
	elif foot == 1:   # combat boots
		s.tube([[v(0, -0.02, 0.06), 0.064 * t, 0.042], [v(0, -0.02, 0.0), 0.072 * t, 0.056],
			[v(0, -0.04, -0.13), 0.066 * t, 0.038]], suit.darkened(0.2), 8)
		s.tube([[v(0, 0.0, 0.0), 0.07 * t, 0.062 * t], [v(0, 0.2, 0.0), 0.065 * t, 0.058 * t]], suit.darkened(0.2), 8)
		s.plate(v(0, -0.085, -0.045), v(0.14 * t, 0.025, 0.27), trim.darkened(0.45), 0.03)
		s.tube([[v(0, -0.02, 0.06), 0.038, 0.03], [v(0, -0.02, 0.1), 0.04, 0.03]], trim, 6)
		g.plate(v(0, -0.02, 0.08), v(0.05, 0.018, 0.012), Color.WHITE, 0.0)
	else:   # built in: the original heeled boot
		s.tube([[v(0, -0.035, 0.07), 0.054 * t, 0.04], [v(0, -0.025, -0.01), 0.064 * t, 0.052],
			[v(0, -0.043, -0.12), 0.06 * t, 0.036], [v(0, -0.06, -0.175), 0.03, 0.02]], Color(0.035, 0.032, 0.04), 8)
		s.plate(v(0, -0.088, -0.045), v(0.12 * t, 0.02, 0.25), trim.darkened(0.55), 0.03)
		s.tube([[v(0, -0.05, 0.05), 0.032, 0.028], [v(0, -0.13, 0.065), 0.038, 0.028]], Color(0.035, 0.032, 0.04), 6)
		g.plate(v(0, -0.02, 0.076), v(0.045, 0.016, 0.01), Color.WHITE, 0.0)

static func _soles(s, t: float, trim: Color) -> void:
	s.plate(v(0, -0.085, -0.04), v(0.13 * t, 0.018, 0.26), trim.darkened(0.5), 0.02)

# ---------------------------------------------------------------- head, face, hair

static func head(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	# A neutral feminine face: a soft skull, a tapered jaw and a small chin.
	var skin: Color = pa.skin
	s.blob(v(0, 0.19, 0.0), v(0.118, 0.142, 0.124), skin, 0.03, 6, 12)
	s.blob(v(0, 0.135, -0.055), v(0.082, 0.072, 0.085), skin, 0.04, 4, 9)
	s.blob(v(0, 0.095, -0.075), v(0.045, 0.045, 0.04), skin, 0.05, 3, 7)
	face(s, g, look, pa)

static func face(s, g, look: Array, pa: Dictionary) -> void:
	var eye: Color = pa.eye
	var lip: Color = pa.lip
	var skin: Color = pa.skin
	var shape: int = look[12]
	var expr: int = look[13]
	var makeup: int = look[14]
	var skin_dark := skin.darkened(0.16)
	var lash := Color(0.045, 0.035, 0.05)
	# Blush: soft discs high on each cheek.
	var blush_strength: float = [0.18, 0.5, 0.35, 0.26, 0.24, 0.3, 0.45, 0.35, 0.22, 0.3, 0.32, 0.5][clampi(expr, 0, 11)]
	for side in [-1.0, 1.0]:
		s.blob(v(side * 0.072, 0.145, -0.09), v(0.04, 0.022, 0.02), skin.lerp(Color(0.95, 0.35, 0.48), blush_strength), 0.0, 3, 7)
	# Brows: angle by expression.
	var brow_tilt: float = [0.0, -0.02, 0.0, 0.02, 0.03, 0.02, 0.0, 0.015, 0.0, 0.02, 0.03, 0.02][clampi(expr, 0, 11)]
	var brow_lift: float = [-0.1, 0.02, 0.0, 0.0, 0.02, 0.01, -0.02, 0.01, 0.0, 0.01, 0.02, 0.02][clampi(expr, 0, 11)]
	for side in [-1.0, 1.0]:
		var lift: float = brow_lift * side
		s.tube([[v(side * 0.022, 0.224 + lift, -0.128), 0.012, 0.008],
			[v(side * 0.06, 0.228 + lift + brow_tilt * side, -0.121), 0.011, 0.007],
			[v(side * 0.088, 0.22 + lift, -0.106), 0.007, 0.005]], pa.hair_dark if pa.has("hair_dark") else lash, 4)
	# Eyes. Closed, winking, half-lidded and heart-eyed all change the geometry, not just the label.
	for side in [-1.0, 1.0]:
		var closed: bool = expr == 1
		var winking: bool = expr == 3 and side > 0.0
		var half: bool = expr in [4, 10]
		if closed or winking:
			s.tube([[v(side * 0.105, 0.19, -0.088), 0.006, 0.005], [v(side * 0.075, 0.2, -0.118), 0.012, 0.008],
				[v(side * 0.045, 0.193, -0.13), 0.008, 0.006]], lash, 4)
		elif expr == 6:   # heart eyes
			var c := v(side * 0.058, 0.19, -0.128)
			s.blob(c + v(-0.008, 0.008, 0), v(0.012, 0.012, 0.008), Color(1.0, 0.35, 0.55), 0.0, 3, 7)
			s.blob(c + v(0.008, 0.008, 0), v(0.012, 0.012, 0.008), Color(1.0, 0.35, 0.55), 0.0, 3, 7)
			s.spike(c + v(0, -0.005, 0.002), v(0, -0.022, 0), 0.016, Color(1.0, 0.35, 0.55), Vector3.ZERO, 4)
			g.blob(c + v(0, 0.002, -0.012), v(0.008, 0.008, 0.004), Color.WHITE, 0.0, 2, 5)
		else:
			var wide: float = [1.0, 0.85, 1.05, 1.1, 0.9, 1.0, 1.1, 0.9, 1.0, 1.1, 0.95, 0.9, 0.9][clampi(shape, 0, 12)]
			var tall: float = [0.9, 1.0, 0.75, 0.7, 1.05, 0.8, 1.0, 0.8, 0.9, 0.85, 0.8, 0.8, 0.8][clampi(shape, 0, 12)]
			var at := v(side * 0.056, 0.192, -0.122)
			s.blob(at, v(0.03 * wide, 0.021 * tall, 0.012), Color(0.92, 0.9, 0.86), 0.0, 3, 8)
			var iris := 0.019 * wide
			var iris_y := 0.018 * tall
			s.blob(at + v(side * 0.002, -0.001, -0.007), v(iris, iris_y, 0.009), eye, 0.0, 3, 8)
			# Pupil: a slit for a feline or an alien cat-eye, a round dot otherwise.
			var slit: bool = shape in [2, 3, 4] or look[7] == 1 or (look[7] == 2 and shape != 0)
			if slit:
				s.blob(at + v(side * 0.002, -0.001, -0.014), v(0.004, iris_y * 0.8, 0.004), Color(0.02, 0.02, 0.03), 0.0, 2, 6)
			else:
				s.blob(at + v(side * 0.002, -0.001, -0.014), v(iris * 0.42, iris_y * 0.52, 0.004), Color(0.02, 0.02, 0.03), 0.0, 2, 6)
			g.blob(at + v(side * 0.007, 0.006, -0.017), v(0.005, 0.005, 0.003), Color.WHITE, 0.0, 2, 5)
			# Upper lash line.
			s.tube([[v(side * 0.1, 0.202, -0.1), 0.008, 0.005], [v(side * 0.058, 0.211, -0.128), 0.008, 0.005],
				[v(side * 0.026, 0.203, -0.134), 0.006, 0.004]], lash, 4)
			if half:
				s.plate(v(side * 0.056, 0.2, -0.132), v(0.06 * wide, 0.012, 0.01), skin, 0.0)
			if makeup >= 2:
				var shadow: Color = [Color(0.2, 0.1, 0.16, 0.7), Color(0.12, 0.05, 0.12, 0.8),
					Color(0.03, 0.03, 0.04, 0.9), Color(0.2, 0.5, 0.6, 0.6),
					Color(0.1, 0.6, 0.5, 0.7)][clampi(makeup - 2, 0, 4)]
				s.plate(v(side * 0.06, 0.216, -0.11), v(0.07 * wide, 0.022, 0.012), shadow, 0.0)
				if makeup >= 4:
					s.tube([[v(side * 0.1, 0.205, -0.1), 0.004, 0.004], [v(side * 0.02, 0.198, -0.138), 0.004, 0.004]], lash, 3)
				if makeup == 5:
					for i in 3:
						g.blob(v(side * (0.045 + i * 0.012), 0.225 - i * 0.006, -0.118), v(0.004, 0.004, 0.003), Color.WHITE, 0.0, 2, 4)
				if makeup == 6:
					g.tube([[v(side * 0.1, 0.206, -0.096), 0.004, 0.003], [v(side * 0.03, 0.198, -0.136), 0.004, 0.003]], Color.WHITE, 3)
	# Nose, a small shadow.
	s.blob(v(0, 0.163, -0.135), v(0.014, 0.018, 0.018), skin_dark, 0.02, 3, 6)
	# Mouth and lips.
	match expr:
		1, 7:   # UwU / cat: two small curves
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.038, 0.126, -0.122), 0.007, 0.005], [v(side * 0.018, 0.132, -0.132), 0.008, 0.005],
					[v(0, 0.126, -0.134), 0.006, 0.004]], lip, 4)
		2:   # a small open smile
			s.tube([[v(-0.03, 0.128, -0.124), 0.009, 0.006], [v(0, 0.12, -0.134), 0.012, 0.007],
				[v(0.03, 0.128, -0.124), 0.009, 0.006]], lip, 4)
		9:   # grin, with teeth
			s.tube([[v(-0.042, 0.13, -0.118), 0.008, 0.006], [v(0, 0.118, -0.136), 0.012, 0.008],
				[v(0.042, 0.13, -0.118), 0.008, 0.006]], lip, 4)
			s.plate(v(0, 0.123, -0.132), v(0.05, 0.012, 0.008), Color(0.92, 0.9, 0.82), 0.0)
		3, 4, 5, 10, 11:   # wink / smug / tease / seduce: a smirk, parted for the last
			s.tube([[v(-0.04, 0.129, -0.12), 0.008, 0.006], [v(0, 0.124, -0.134), 0.009, 0.006],
				[v(0.042, 0.135, -0.116), 0.007, 0.005]], lip, 4)
			if expr in [10, 11]:
				s.blob(v(0, 0.112, -0.126), v(0.022, 0.008, 0.012), lip.darkened(0.15), 0.0, 3, 6)
		_:
			s.tube([[v(-0.036, 0.128, -0.122), 0.011, 0.007], [v(0, 0.122, -0.134), 0.014, 0.009],
				[v(0.036, 0.128, -0.122), 0.011, 0.007]], lip, 4)
			s.tube([[v(0, 0.122, -0.136), 0.008, 0.005], [v(0, 0.133, -0.132), 0.01, 0.006]], lip.darkened(0.2), 3)
	# Freckles across the nose when the marking is chosen.
	if look[23] == 6:
		for i in 5:
			var x := -0.05 + i * 0.025
			s.blob(v(x, 0.152 + 0.004 * (i % 2), -0.116), v(0.004, 0.004, 0.004), skin.darkened(0.25), 0.0, 2, 4)
	# Glow freckles for an alien.
	if look[22] == 2 and look[23] in [3, 5]:
		for i in 4:
			g.blob(v(-0.06 + i * 0.04, 0.165 + 0.01 * (i % 2), -0.118), v(0.005, 0.005, 0.003), Color.WHITE, 0.0, 2, 4)

static func hair(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[8]
	var hair: Color = pa.hair
	var hair2: Color = pa.hair2
	if style == 0:
		return
	# The cap every style shares, drawn over the skull.
	s.blob(v(0, 0.285, 0.035), v(0.148, 0.115, 0.146), hair, 0.05, 5, 11)
	s.blob(v(0, 0.245, 0.06), v(0.14, 0.1, 0.14), hair, 0.06, 4, 10)
	match style:
		1:   # long flowing
			s.tube([[v(0, 0.31, 0.07), 0.14, 0.11], [v(0, 0.1, 0.12), 0.15, 0.1],
				[v(0, -0.12, 0.14), 0.14, 0.08], [v(0, -0.3, 0.13), 0.1, 0.05], [v(0, -0.42, 0.1), 0.04, 0.02]], hair, 9, 0.02)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.13, 0.26, 0.02), 0.05, 0.05], [v(side * 0.16, 0.0, 0.02), 0.045, 0.04],
					[v(side * 0.14, -0.22, 0.0), 0.03, 0.02]], hair2, 6)
		2:   # bob
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.13, 0.18, 0.02), v(0.05, 0.1, 0.07), hair, 0.05, 4, 9)
			s.plate(v(0, 0.24, -0.11), v(0.24, 0.09, 0.08), hair, 0.04, v(-0.2, 0, 0))
		3:   # ponytail
			s.tube([[v(0, 0.31, 0.14), 0.06, 0.05], [v(0, 0.18, 0.24), 0.07, 0.05],
				[v(0, -0.02, 0.24), 0.05, 0.04], [v(0, -0.2, 0.2), 0.02, 0.015]], hair, 7)
			s.tube([[v(-0.04, 0.3, 0.13), 0.03, 0.025], [v(0.04, 0.3, 0.13), 0.03, 0.025]], hair2, 5)
		4:   # high ponytail
			s.tube([[v(0, 0.42, 0.06), 0.05, 0.045], [v(0, 0.42, 0.2), 0.065, 0.05],
				[v(0, 0.26, 0.28), 0.05, 0.04], [v(0, 0.04, 0.28), 0.02, 0.015]], hair, 7)
			s.tube([[v(-0.05, 0.4, 0.08), 0.03, 0.02], [v(0.05, 0.4, 0.08), 0.03, 0.02]], hair2, 5)
		5:   # twin tails
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.12, 0.34, 0.06), 0.05, 0.04], [v(side * 0.22, 0.22, 0.08), 0.06, 0.045],
					[v(side * 0.26, -0.02, 0.06), 0.045, 0.035], [v(side * 0.24, -0.2, 0.02), 0.015, 0.012]], hair, 7)
				s.tube([[v(side * 0.1, 0.33, 0.06), 0.028, 0.022], [v(side * 0.14, 0.3, 0.06), 0.028, 0.022]], hair2, 5)
		6:   # braids
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.12, 0.26, 0.03), 0.045, 0.03], [v(side * 0.14, 0.02, 0.02), 0.045, 0.03],
					[v(side * 0.12, -0.18, -0.01), 0.032, 0.022], [v(side * 0.1, -0.32, -0.03), 0.016, 0.012]], hair, 6, 0.08)
				for k in 3:
					s.tube([[v(side * 0.145, 0.08 - k * 0.09, 0.01), 0.048, 0.032], [v(side * 0.142, 0.07 - k * 0.09, 0.01), 0.046, 0.031]], hair2, 6)
		7:   # messy: spikes and loose strands
			for i in 9:
				var a := -1.3 + i * 0.33
				s.spike(v(sin(a) * 0.11, 0.34, cos(a) * 0.1 + 0.03), v(sin(a) * 0.05, 0.09 + 0.03 * (i % 3), cos(a) * 0.05), 0.022, hair if i % 2 == 0 else hair2)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.12, 0.24, 0.02), 0.035, 0.025], [v(side * 0.16, 0.05, 0.02), 0.025, 0.018]], hair2, 5)
		8:   # fringe and short sides
			s.plate(v(0, 0.255, -0.115), v(0.26, 0.1, 0.08), hair, 0.04, v(-0.22, 0, 0))
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.125, 0.19, 0.0), v(0.035, 0.08, 0.05), hair, 0.05, 3, 8)
		9:   # side sweep
			s.tube([[v(-0.1, 0.33, -0.02), 0.07, 0.06], [v(-0.15, 0.2, -0.06), 0.08, 0.05],
				[v(-0.13, 0.0, -0.04), 0.06, 0.04], [v(-0.1, -0.18, 0.0), 0.03, 0.02]], hair, 7)
			s.tube([[v(0.1, 0.32, 0.02), 0.05, 0.04], [v(0.15, 0.24, 0.03), 0.045, 0.035]], hair2, 5)
		10:   # buns
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.11, 0.38, 0.04), v(0.062, 0.06, 0.06), hair, 0.06, 4, 9)
				s.tube([[v(side * 0.08, 0.36, 0.04), 0.03, 0.02], [v(side * 0.13, 0.36, 0.04), 0.02, 0.015]], hair2, 4)
		11:   # future: an angular crest and shaved sides
			s.plate(v(0, 0.35, 0.02), v(0.05, 0.12, 0.22), hair, 0.02, v(0.2, 0, 0))
			for side in [-1.0, 1.0]:
				s.spike(v(side * 0.05, 0.36, 0.02), v(side * 0.08, 0.08, 0.12), 0.03, hair2)
				g.tube([[v(side * 0.11, 0.3, 0.02), 0.005, 0.004], [v(side * 0.13, 0.15, 0.04), 0.004, 0.003]], Color.WHITE, 3)
		12:   # cat ruff: fluffy cheeks
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.135, 0.16, 0.0), v(0.05, 0.08, 0.06), hair, 0.08, 4, 9)
				s.spike(v(side * 0.15, 0.2, 0.02), v(side * 0.07, 0.09, 0.01), 0.03, hair2)
		13:   # boy cut
			s.blob(v(0, 0.26, 0.02), v(0.14, 0.1, 0.14), hair, 0.06, 4, 10)
			s.plate(v(0, 0.245, -0.1), v(0.22, 0.08, 0.07), hair2, 0.05, v(-0.2, 0, 0))

# Ears, tails, horns and small species details.
static func ears(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[33]
	if style == 0:
		return
	var skin: Color = pa.skin
	var inner: Color = pa.skin.lerp(pa.lip, 0.35)
	for side in [-1.0, 1.0]:
		match style:
			1:   # cat
				s.spike(v(side * 0.075, 0.31, 0.015), v(side * 0.06, 0.14, -0.01), 0.05, skin, v(0, 0, side * 0.03), 5, 0.55)
				s.spike(v(side * 0.075, 0.315, 0.0), v(side * 0.04, 0.1, -0.015), 0.03, inner, Vector3.ZERO, 4, 0.5)
			2:   # folded
				s.spike(v(side * 0.08, 0.3, 0.02), v(side * 0.09, 0.07, 0.0), 0.045, skin, v(0, -0.01, side * 0.05), 5, 0.6)
			3:   # tufted
				s.spike(v(side * 0.075, 0.31, 0.015), v(side * 0.06, 0.15, -0.01), 0.05, skin, v(0, 0, side * 0.03), 5, 0.55)
				s.spike(v(side * 0.1, 0.44, 0.0), v(side * 0.02, 0.08, 0), 0.018, pa.hair2)
			4:   # elf
				s.spike(v(side * 0.105, 0.19, 0.0), v(side * 0.1, 0.05, 0.02), 0.022, skin)
			5:   # finned
				s.sheet(v(side * 0.11, 0.19, 0.02), [v(side * 0.2, 0.28, 0.0), v(side * 0.24, 0.16, 0.03), v(side * 0.18, 0.08, 0.04)], skin.lerp(Color(0.3, 0.8, 0.9), 0.3), 0.008)
				g.tube([[v(side * 0.13, 0.21, 0.0), 0.004, 0.003], [v(side * 0.2, 0.25, 0.01), 0.003, 0.002]], Color.WHITE, 3)

static func tail(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[34]
	if style == 0:
		return
	var hair: Color = pa.hair
	var tip: Color = pa.hair2
	match style:
		1:   # cat
			s.tube([[v(0, 0.0, 0.0), 0.04, 0.04], [v(0, 0.02, 0.12), 0.045, 0.045], [v(0, 0.1, 0.22), 0.035, 0.035], [v(0.03, 0.2, 0.26), 0.02, 0.02]], hair, 7)
			s.blob(v(0.03, 0.21, 0.26), v(0.025, 0.025, 0.025), tip, 0.03, 3, 7)
		2:   # long cat
			s.tube([[v(0, 0.0, 0.0), 0.04, 0.04], [v(0, 0.04, 0.15), 0.05, 0.05], [v(0.02, 0.18, 0.3), 0.04, 0.04], [v(0.05, 0.36, 0.38), 0.028, 0.028], [v(0.04, 0.5, 0.34), 0.015, 0.015]], hair, 7)
			s.blob(v(0.04, 0.51, 0.34), v(0.02, 0.02, 0.02), tip, 0.03, 3, 7)
		3:   # tiger: banded
			s.tube([[v(0, 0.0, 0.0), 0.045, 0.045], [v(0, 0.03, 0.14), 0.05, 0.05], [v(0.02, 0.15, 0.28), 0.038, 0.038], [v(0.04, 0.34, 0.36), 0.022, 0.022]], hair, 7)
			for i in 3:
				s.tube([[v(0.0, 0.03 + i * 0.1, 0.1 + i * 0.1), 0.052, 0.052], [v(0.0, 0.05 + i * 0.1, 0.1 + i * 0.1), 0.05, 0.05]], tip, 7)
		4:   # devil
			s.tube([[v(0, 0.0, 0.0), 0.025, 0.025], [v(0, 0.05, 0.16), 0.02, 0.02], [v(0.02, 0.2, 0.28), 0.012, 0.012]], hair, 6)
			s.spike(v(0.02, 0.2, 0.28), v(0.01, 0.06, 0.04), 0.035, tip, Vector3.ZERO, 4, 0.8)
		5:   # fluff
			s.tube([[v(0, 0.0, 0.0), 0.06, 0.06], [v(0, 0.04, 0.14), 0.08, 0.08], [v(0.03, 0.18, 0.26), 0.07, 0.07], [v(0.04, 0.32, 0.3), 0.04, 0.04]], hair, 8, 0.06)
			s.blob(v(0.04, 0.33, 0.3), v(0.05, 0.05, 0.05), tip, 0.08, 3, 8)

static func horns(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[35]
	if style == 0:
		return
	var bone: Color = pa.horn
	for side in [-1.0, 1.0]:
		match style:
			1:   # curled
				s.tube([[v(side * 0.08, 0.31, 0.02), 0.025, 0.025], [v(side * 0.14, 0.36, 0.02), 0.022, 0.022],
					[v(side * 0.16, 0.29, -0.01), 0.018, 0.018], [v(side * 0.12, 0.24, -0.04), 0.01, 0.01]], bone, 6)
			2:   # straight
				s.spike(v(side * 0.08, 0.3, 0.02), v(side * 0.04, 0.18, 0.02), 0.03, bone)
			3:   # ram
				s.tube([[v(side * 0.09, 0.3, 0.02), 0.03, 0.03], [v(side * 0.16, 0.28, 0.02), 0.028, 0.028],
					[v(side * 0.18, 0.2, -0.01), 0.022, 0.022], [v(side * 0.12, 0.16, -0.03), 0.012, 0.012]], bone, 6)
			4:   # antler
				s.tube([[v(side * 0.08, 0.32, 0.03), 0.02, 0.02], [v(side * 0.12, 0.44, 0.04), 0.016, 0.016], [v(side * 0.2, 0.52, 0.03), 0.01, 0.01]], bone, 5)
				s.spike(v(side * 0.12, 0.43, 0.04), v(side * 0.03, 0.09, 0.02), 0.012, bone)
				s.spike(v(side * 0.165, 0.49, 0.04), v(side * 0.06, 0.06, 0.01), 0.009, bone)
			5:   # aerial antennae
				s.tube([[v(side * 0.06, 0.32, 0.02), 0.008, 0.008], [v(side * 0.1, 0.44, 0.01), 0.006, 0.006], [v(side * 0.16, 0.52, -0.01), 0.004, 0.004]], bone, 5)
				g.blob(v(side * 0.16, 0.53, -0.01), v(0.014, 0.014, 0.014), Color.WHITE, 0.0, 2, 6)

static func headwear(s, g, look: Array, pa: Dictionary, suit: Color, trim: Color) -> void:
	var style: int = look[20]
	if style == 0:
		return
	var skin: Color = pa.skin
	match style:
		1:   # cat-ear headband (independent of species)
			for side in [-1.0, 1.0]:
				s.spike(v(side * 0.075, 0.31, 0.02), v(side * 0.055, 0.13, -0.01), 0.045, suit, v(0, 0, side * 0.02), 5, 0.55)
				s.spike(v(side * 0.075, 0.315, 0.008), v(side * 0.035, 0.09, -0.012), 0.026, pa.skin.lerp(pa.lip, 0.4), Vector3.ZERO, 4, 0.5)
		2:   # horn band
			horns_at(s, g, 2, pa)
		3:   # antennae
			horns_at(s, g, 5, pa)
		4:   # halo
			s.tube([[v(-0.12, 0.44, 0.0), 0.012, 0.012], [v(0, 0.47, 0.0), 0.014, 0.014], [v(0.12, 0.44, 0.0), 0.012, 0.012]], trim, 8)
			g.blob(v(0, 0.47, 0.0), v(0.012, 0.012, 0.012), Color.WHITE, 0.0, 2, 6)
		5:   # visor
			s.plate(v(0, 0.2, -0.12), v(0.23, 0.06, 0.05), suit.darkened(0.4), 0.02)
			g.plate(v(0, 0.2, -0.146), v(0.2, 0.028, 0.01), Color.WHITE, 0.0)
		6:   # crown
			s.tube([[v(-0.11, 0.33, 0.0), 0.014, 0.014], [v(0, 0.35, -0.04), 0.014, 0.014], [v(0.11, 0.33, 0.0), 0.014, 0.014]], trim, 6)
			for i in 5:
				s.spike(v(-0.08 + i * 0.04, 0.34, -0.02), v(0, 0.06, 0), 0.014, trim.lightened(0.2))
			g.blob(v(0, 0.35, -0.04), v(0.014, 0.014, 0.01), Color.WHITE, 0.0, 2, 6)
		7:   # beanie
			s.blob(v(0, 0.3, 0.03), v(0.15, 0.12, 0.15), suit, 0.04, 4, 10)
			s.tube([[v(0, 0.33, 0.03), 0.15, 0.14], [v(0, 0.38, 0.03), 0.14, 0.13]], suit.darkened(0.2), 10)
		8:   # glasses
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.02, 0.2, -0.12), 0.012, 0.008], [v(side * 0.09, 0.2, -0.09), 0.012, 0.008]], trim.darkened(0.2), 4)
				s.tube([[v(side * 0.058, 0.19, -0.128), 0.026, 0.018], [v(side * 0.058, 0.21, -0.125), 0.026, 0.018]], suit.lightened(0.3), 6)
		9:   # flower
			for side in [-1.0, 1.0]:
				for i in 5:
					var a := i * TAU / 5.0
					s.blob(v(side * 0.11 + sin(a) * 0.025, 0.35 + cos(a) * 0.025, 0.0), v(0.018, 0.018, 0.008), pa.hair2 if i % 2 else pa.lip, 0.0, 3, 6)
				g.blob(v(side * 0.11, 0.35, -0.012), v(0.01, 0.01, 0.006), Color.WHITE, 0.0, 2, 5)

static func horns_at(s, g, style: int, pa: Dictionary) -> void:
	var bone: Color = pa.horn
	for side in [-1.0, 1.0]:
		match style:
			2:
				s.spike(v(side * 0.08, 0.3, 0.02), v(side * 0.04, 0.18, 0.02), 0.03, bone)
			5:
				s.tube([[v(side * 0.06, 0.32, 0.02), 0.008, 0.008], [v(side * 0.1, 0.44, 0.01), 0.006, 0.006], [v(side * 0.16, 0.52, -0.01), 0.004, 0.004]], bone, 5)
				g.blob(v(side * 0.16, 0.53, -0.01), v(0.014, 0.014, 0.014), Color.WHITE, 0.0, 2, 6)

static func neckwear(s, g, look: Array, pa: Dictionary, suit: Color, trim: Color) -> void:
	var style: int = look[21]
	if style == 0:
		return
	match style:
		1:
			s.tube([[v(-0.06, 0.06, -0.01), 0.05, 0.045], [v(0.06, 0.06, -0.01), 0.05, 0.045]], suit.darkened(0.3), 8)
			g.blob(v(0, 0.055, -0.06), v(0.01, 0.01, 0.006), Color.WHITE, 0.0, 2, 5)
		2:
			s.tube([[v(-0.06, 0.06, -0.01), 0.05, 0.045], [v(0.06, 0.06, -0.01), 0.05, 0.045]], trim, 8)
			s.blob(v(0, 0.02, -0.06), v(0.02, 0.02, 0.015), pa.hair2, 0.02, 3, 6)
			g.blob(v(0, 0.01, -0.07), v(0.01, 0.01, 0.006), Color.WHITE, 0.0, 2, 5)
		3:
			s.tube([[v(-0.08, 0.06, -0.02), 0.012, 0.012], [v(0, 0.0, -0.08), 0.014, 0.012], [v(0.08, 0.06, -0.02), 0.012, 0.012]], trim, 4)
			s.blob(v(0, -0.015, -0.09), v(0.02, 0.026, 0.012), pa.eye, 0.02, 3, 6)
			g.blob(v(0, -0.015, -0.104), v(0.008, 0.008, 0.004), Color.WHITE, 0.0, 2, 5)
		4:
			s.tube([[v(-0.11, 0.1, 0.03), 0.03, 0.02], [v(-0.08, 0.0, 0.02), 0.04, 0.025], [v(0.08, 0.0, 0.02), 0.04, 0.025], [v(0.11, 0.1, 0.03), 0.03, 0.02]], suit.lightened(0.1), 6)

# ---------------------------------------------------------------- markings

static func markings(s, g, look: Array, p: Dictionary, pa: Dictionary, front: bool) -> void:
	var style: int = look[23]
	var species: int = look[7]
	if style == 0 and species != 2:
		return
	var mark: Color = pa.mark
	if style == 1:   # stripes
		for i in 4:
			var y := 0.02 + i * 0.06
			if front:
				s.tube([[v(-0.1 * p.wide, y, -0.1), 0.006, 0.004], [v(-0.04 * p.wide, y + 0.02, -0.115), 0.005, 0.003]], mark, 3)
				s.tube([[v(0.1 * p.wide, y, -0.1), 0.006, 0.004], [v(0.04 * p.wide, y + 0.02, -0.115), 0.005, 0.003]], mark, 3)
			else:
				for side in [-1.0, 1.0]:
					s.tube([[v(side * 0.16 * p.wide * p.hip, y + 0.6, 0.2), 0.006, 0.004], [v(side * 0.1 * p.wide, y + 0.62, 0.14), 0.005, 0.003]], mark, 3)
	elif style == 2:   # spots
		for i in 6:
			var a := float(i) * 1.7
			var at := v(cos(a) * 0.12 * p.wide, 0.05 + fposmod(a, 0.3), (-0.1 if front else 0.1))
			s.blob(at, v(0.012, 0.012, 0.006), mark, 0.0, 2, 5)
	elif style == 3:   # glow veins
		for side in [-1.0, 1.0]:
			g.tube([[v(side * 0.02, 0.0, -0.12), 0.005, 0.004], [v(side * 0.09, 0.12, -0.12), 0.004, 0.003], [v(side * 0.06, 0.28, -0.11), 0.004, 0.003]], Color.WHITE, 3)
	elif style == 4:   # gradient: a band of lighter scales at the waist
		s.tube([[v(0, -0.02, 0.0), 0.13 * p.wide * p.waist + 0.004, 0.1 * p.wide + 0.004], [v(0, 0.02, 0.0), 0.135 * p.wide * p.waist + 0.004, 0.103 * p.wide + 0.004]], pa.light, 8)
	elif style == 5:   # scales
		for i in 5:
			var y := 0.02 + i * 0.05
			s.plate(v(0, y, -0.11), v(0.08, 0.018, 0.01), pa.light, 0.02)
	if species == 2 and front:
		# An alien's lit seams along the ribs.
		for side in [-1.0, 1.0]:
			g.tube([[v(side * 0.12, 0.08, -0.08), 0.004, 0.003], [v(side * 0.16, 0.2, -0.07), 0.004, 0.003], [v(side * 0.1, 0.3, -0.05), 0.003, 0.002]], Color.WHITE, 3)

# Whiskers, drawn on the face itself.
static func whiskers(s, look: Array, pa: Dictionary) -> void:
	if look.size() <= 36 or look[36] != 1:
		return
	if not (look[7] == 1 or look[33] in [1, 2, 3] or look[34] in [1, 2, 3]):
		return
	var colour: Color = pa.hair2.darkened(0.1)
	for side in [-1.0, 1.0]:
		for i in 3:
			var y := 0.135 + i * 0.012
			s.tube([[v(side * 0.06, y, -0.1), 0.002, 0.002], [v(side * 0.16, y + 0.02 + i * 0.008, -0.08), 0.0012, 0.0012]], colour, 3)
