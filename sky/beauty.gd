extends RefCounted
# Rigid cosmetics on the original fighter pivots. FigureMesh owns the weighted body and clothing.
static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func hand(s, skin: Color) -> void:
	s.tube([[v(0, -0.192, 0), 0.028, 0.028], [v(0, -0.225, 0), 0.034, 0.042],
		[v(0, -0.257, -0.003), 0.032, 0.041], [v(0, -0.28, -0.009), 0.022, 0.032]], skin, 10)
	for i in 4:
		var z := -0.032 + 0.019 * i
		s.tube([[v(0, -0.25, z), 0.029, 0.01], [v(0, -0.275, z), 0.026, 0.011],
			[v(0, -0.285 + 0.002*i, z), 0.018, 0.008, skin.darkened(0.14)]], skin, 6)
	s.tube([[v(0, -0.217, -0.027), 0.019, 0.016], [v(0, -0.243, -0.045), 0.016, 0.015],
		[v(0, -0.258, -0.041), 0.01, 0.011]], skin, 7)

static func boot(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var style: int = look[18]
	var t: float = 0.8 + 0.2 * p.thigh
	var shoe: Color = pa.skin if style == 5 else suit.darkened(0.42)
	var heel := style in [0, 2, 3]
	var sole := trim if style == 4 else shoe.darkened(0.42)
	if heel:
		# The last arches down into a low toe box. Leave visible space under the instep.
		s.tube([[v(0, -0.003, 0.044), 0.044 * t, 0.022], [v(0, -0.005, 0.005), 0.051 * t, 0.033],
			[v(0, -0.027, -0.052), 0.043 * t, 0.025], [v(0, -0.052, -0.117), 0.058 * t, 0.026],
			[v(0, -0.059, -0.184), 0.034 * t, 0.016]], shoe, 12)
		s.loft([[v(0, -0.013, 0.027), 0.032, 0.03], [v(0, -0.041, 0.032), 0.017, 0.016],
			[v(0, -0.08, 0.034), 0.011, 0.012]], sole, 8)
		s.loft([[v(0, -0.063, -0.135), 0.055 * t, 0.067], [v(0, -0.08, -0.135), 0.051 * t, 0.063]], sole, 12)
	else:
		s.loft([[v(0, 0.016, 0), 0.035 * t, 0.037], [v(0, -0.022, 0), 0.049 * t, 0.053],
			[v(0, -0.046, -0.028), 0.054 * t, 0.087], [v(0, -0.055, -0.072), 0.058 * t, 0.115],
			[v(0, -0.077, -0.074), 0.055 * t, 0.108]], shoe, 14)
		if style == 5:
			return
		s.loft([[v(0, -0.059, -0.063), 0.065 * t, 0.135], [v(0, -0.08, -0.063), 0.063 * t, 0.132]], sole, 14)
		for i in 3:
			var at := v(0, -0.017 - i * 0.011, -0.05 - i * 0.027)
			s.tube([[at - v(0.032, 0, 0), 0.005, 0.005], [at + v(0.032, 0, 0), 0.005, 0.005]], trim, 4)
	s.tube([[v(0, 0.021, 0), 0.042 * t, 0.045], [v(0, 0.004, 0), 0.045 * t, 0.046]], trim, 12)
	g.plate(v(0, 0.01, 0.046), v(0.035, 0.011, 0.008), Color.WHITE, 0.0)

static func head(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	skull(s, look, pa)
	face(s, g, look, pa)

# Preset offsets share the same limits as the individual sculpt controls.
const SCULPT := [
	[0,0,0,0,0,0,0,0,0], [1,1,0,-1,1,3,-1,1,0],
	[0,0,1,-2,-1,0,0,1,2], [4,1,1,-2,-2,2,-3,-1,1],
	[-1,0,2,1,-2,-2,1,0,2], [-2,0,0,2,2,-1,2,1,-1],
	[1,-1,2,-2,-2,-2,0,2,3], [2,1,4,-1,-2,1,-2,1,2],
	[0,-1,3,2,0,-2,0,0,-2]]

static func sculpt(look: Array, axis: int) -> float:
	if look[0] < 5 or look.size() < 86:
		return 0.0
	return clampf((look[77 + axis] - 4 + SCULPT[look[76]][axis]) / 4.0, -1.0, 1.0)

static func skull(s, look: Array, pa: Dictionary) -> void:
	var male: bool = look[0] < 5
	var jaw: float = [1.22, 1.26, 1.12, 1.18, 1.15, 0.96, 1.09, 0.87, 0.94, 1.0][look[0]]
	jaw *= 1.0 + sculpt(look, 3) * 0.16
	var skin: Color = pa.skin
	s.loft([[v(0, 0.06, -0.064), 0.048 if male else 0.032 + sculpt(look, 4) * 0.011, 0.038, skin.darkened(0.12)],
		[v(0, 0.081, -0.044), (0.072 if male else 0.057) * jaw, 0.078], [v(0, 0.112, -0.022), 0.085 * jaw, 0.115],
		[v(0, 0.145, -0.01), 0.108 + sculpt(look, 5) * 0.009, 0.124], [v(0, 0.17, -0.004), 0.117, 0.127],
		[v(0, 0.197, 0), 0.118, 0.13], [v(0, 0.223, 0), 0.119, 0.128],
		[v(0, 0.27, 0.009), 0.112, 0.119], [v(0, 0.305, 0.01), 0.085, 0.093],
		[v(0, 0.328, 0.012), 0.048, 0.054], [v(0, 0.336, 0.012), 0, 0]], skin, 36)

# Conform the eye to the skull at the cheek and temple. A flat forward-facing
# iris would float off the far cheek at a three-quarter angle.
static func _orbit(x: float, y: float, depth: float) -> Vector3:
	return v(x, y, -0.131 * sqrt(maxf(0.0, 1.0 - x * x / (0.118 * 0.118))) - depth)

static func _eye_patch(s, x: float, y: float, width: float, height: float, depth: float, colour: Color, almond := false) -> void:
	var centre := _orbit(x, y, depth + 0.002)
	var inside := v(0, y, 0)
	var previous: Vector3
	for i in 17:
		var angle := TAU * i / 16
		var point := _orbit(x + width * cos(angle),
			y + height * sin(angle) * (1.0 - 0.32 * absf(cos(angle)) if almond else 1.0), depth)
		if i > 0:
			var upper := colour.darkened(0.32)
			var lower := colour.lightened(0.08)
			var a := lower.lerp(upper, clampf((previous.y-y)/height*0.5+0.5, 0.0, 1.0))
			var b := lower.lerp(upper, clampf((point.y-y)/height*0.5+0.5, 0.0, 1.0))
			s._tri(centre, previous, point, colour, a, b, inside)
		previous = point

static func face(s, g, look: Array, pa: Dictionary) -> void:
	var eye: Color = pa.eye
	var lip: Color = pa.lip
	var skin: Color = pa.skin
	var male: bool = look[0] < 5
	if male and look[15] == 0:
		lip = skin.darkened(0.28)
	var shape: int = look[12]
	var expr: int = look[13]
	var makeup: int = look[14]
	var skin_dark := skin.darkened(0.16)
	var lash := Color(0.045, 0.035, 0.05)
	if expr == 2 or makeup == 1:
		for side in [-1, 1]:
			for i in 3:
				var at := v(side * (0.055 + 0.009 * i), 0.151, -0.12 + 0.006 * i)
				s.tube([[at, 0.002, 0.002], [at + v(side * 0.005, 0.009, 0.003), 0.002, 0.002]], skin.lerp(lip, 0.55), 4)
	# Brows: angle by expression.
	var brow_tilt: float = [0.0, -0.02, 0.0, 0.02, 0.03, 0.02, 0.0, 0.015, 0.0, 0.02, 0.03, 0.02][clampi(expr, 0, 11)]
	var brow_lift: float = [0.0, 0.02, 0.0, 0.0, 0.02, 0.01, -0.02, 0.01, 0.0, 0.01, 0.02, 0.02][clampi(expr, 0, 11)]
	for side in [-1.0, 1.0]:
		var lift: float = brow_lift * side * 0.38 - (0.009 if male else 0.0)
		s.tube([[v(side * 0.022, 0.224 + lift, -0.128), 0.012 if male else 0.008, 0.006],
			[v(side * 0.06, 0.228 + 0.009 * sculpt(look, 8) + lift + brow_tilt * side * 0.35, -0.116), 0.008, 0.005],
			[v(side * 0.088, 0.22 + lift, -0.09), 0.004, 0.003]], pa.hair_dark if pa.has("hair_dark") else lash, 4)
	# Eyes. Closed, winking, half-lidded and heart-eyed all change the geometry, not just the label.
	for side in [-1.0, 1.0]:
		var closed: bool = expr == 1
		var winking: bool = expr == 3 and side > 0.0
		var half: bool = expr in [4, 10]
		if closed or winking:
			s.tube([[_orbit(side * 0.088, 0.19, 0.003), 0.006, 0.005], [_orbit(side * 0.056, 0.2, 0.004), 0.012, 0.008],
				[_orbit(side * 0.024, 0.193, 0.003), 0.008, 0.006]], lash, 4)
		elif expr == 6:   # heart eyes
			var c := v(side * 0.058, 0.19, -0.128)
			s.blob(c + v(-0.008, 0.008, 0), v(0.012, 0.012, 0.008), Color(1.0, 0.35, 0.55), 0.0, 3, 7)
			s.blob(c + v(0.008, 0.008, 0), v(0.012, 0.012, 0.008), Color(1.0, 0.35, 0.55), 0.0, 3, 7)
			s.spike(c + v(0, -0.005, 0.002), v(0, -0.022, 0), 0.016, Color(1.0, 0.35, 0.55), Vector3.ZERO, 4)
			g.blob(c + v(0, 0.002, -0.012), v(0.008, 0.008, 0.004), Color.WHITE, 0.0, 2, 5)
		else:
			var wide: float = [1.0, 0.85, 1.05, 1.1, 0.9, 1.0, 1.1, 0.9, 1.0, 1.1, 0.95, 0.9, 0.9][clampi(shape, 0, 12)]
			var tall: float = [0.9, 1.0, 0.75, 0.7, 1.05, 0.8, 1.0, 0.8, 0.9, 0.85, 0.8, 0.8, 0.8][clampi(shape, 0, 12)]
			var x: float = side * (0.051 + sculpt(look, 1) * 0.008)
			var y := 0.19 if half else 0.192
			if male:
				wide *= 0.91
				tall *= 0.74
			else:
				wide *= 1.0 + sculpt(look, 0) * 0.16
				tall *= 0.76 + sculpt(look, 0) * 0.18
			var radius := 0.032 * wide
			var height := (0.013 if half else 0.021) * tall
			var slit: bool = shape in [2, 3, 4] or look[7] == 1
			_eye_patch(s, x, y, radius, height, 0.002, Color(0.92, 0.9, 0.86), true)
			_eye_patch(s, x, y, 0.017 * wide, height * 0.96, 0.005, eye.darkened(0.62))
			_eye_patch(s, x, y, 0.014 * wide, height * 0.81, 0.0065, eye)
			_eye_patch(s, x, y, 0.003 if slit else 0.008, height * 0.64, 0.009, lash)
			_eye_patch(s, x + 0.005, y + height*0.34, 0.0054, 0.0054, 0.012, Color.WHITE)
			var lid := []
			for i in 7:
				var u := (i - 3) / 3.0
				var line := height * sqrt(maxf(0.0, 1.0 - u * u))
				var point := _orbit(x + side * radius * u, y + line + (0.003 + 0.005 * sculpt(look, 2)) * u, 0.004)
				lid.append([point, 0.003 + 0.002 * (u + 1.0), 0.004])
			if not male or makeup > 0:
				lid.append([_orbit(x + side * (radius + 0.009), y + 0.011, 0.002), 0.001, 0.001])
			s.tube(lid, lash, 5)
			if makeup >= 2:
				var shadow: Color = [Color(0.2, 0.1, 0.16, 0.7), Color(0.12, 0.05, 0.12, 0.8),
					Color(0.03, 0.03, 0.04, 0.9), Color(0.2, 0.5, 0.6, 0.6),
					Color(0.1, 0.6, 0.5, 0.7)][clampi(makeup - 2, 0, 4)]
				var shade := []
				for segment in lid:
					shade.append([segment[0] + v(0, 0.005, 0.002), 0.006, 0.004])
				s.tube(shade, shadow, 4)
				if makeup >= 4:
					s.tube([[v(side * 0.1, 0.205, -0.1), 0.004, 0.004], [v(side * 0.02, 0.198, -0.138), 0.004, 0.004]], lash, 3)
				if makeup == 5:
					for i in 3:
						g.blob(v(side * (0.045 + i * 0.012), 0.225 - i * 0.006, -0.118), v(0.004, 0.004, 0.003), Color.WHITE, 0.0, 2, 4)
				if makeup == 6:
					g.tube([[v(side * 0.1, 0.206, -0.096), 0.004, 0.003], [v(side * 0.03, 0.198, -0.136), 0.004, 0.003]], Color.WHITE, 3)
	# Nose, a small shadow.
	s.tube([[v(0, 0.205, -0.124), 0.009, 0.007], [v(0, 0.163, -0.132), 0.012, 0.013],
		[v(0, 0.153, -0.133), 0.013 + 0.004 * sculpt(look, 6), 0.009], [v(0, 0.148, -0.13), 0.009, 0.006, skin_dark]], skin, 9)
	# Mouth and lips.
	match expr:
		1, 7:   # UwU / cat: two small curves
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.038, 0.126, -0.122), 0.007, 0.005], [v(side * 0.018, 0.132, -0.132), 0.008 + 0.003 * sculpt(look, 7), 0.005],
					[v(0, 0.126, -0.134), 0.006, 0.004]], lip, 4)
		2:   # a small open smile
			s.tube([[v(-0.03, 0.128, -0.124), 0.009, 0.006], [v(0, 0.12, -0.134), 0.012 + 0.004 * sculpt(look, 7), 0.007],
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
			if male:
				s.tube([[v(-0.04, 0.124, -0.127), 0.003, 0.003], [v(0, 0.12, -0.138), 0.007, 0.005],
					[v(0.04, 0.124, -0.127), 0.003, 0.003]], lip, 7)
			else:
				var fullness := 1.0 + 0.32 * sculpt(look, 7)
				var upper := []
				var lower := []
				var crease := []
				for i in 17:
					var u := (i - 8) / 8.0
					var taper := 1.0 - u * u
					var line := 0.122 + 0.003 * u * u
					var at := v(0.036 * u, line, -0.139 + 0.011 * u * u)
					var bow := 0.003 + 0.002 * exp(-pow((absf(u) - 0.32) * 5, 2))
					upper.append([at + v(0, bow * taper * fullness, 0), 0.0006 + 0.0032 * taper * fullness, 0.003])
					lower.append([at - v(0, 0.004 * taper * fullness, 0), 0.0006 + 0.004 * taper * fullness, 0.0035])
					crease.append([at - v(0, 0, 0.003), 0.0007, 0.001])
				s.tube(upper, lip.darkened(0.12), 7)
				s.tube(lower, lip.lightened(0.09), 7)
				s.tube(crease, lip.darkened(0.55), 5)
	if male and look[23] == 8:
		for i in 8:
			var ray := Vector3(cos(i * PI / 4), sin(i * PI / 4), 0)
			s.spike(v(0, 0.252, -0.119) + ray * 0.008, ray * 0.02 + v(0, 0, ray.y * 0.009 + absf(ray.x) * 0.003), 0.005, skin.darkened(0.63))
	# Armoured bodies have no exposed arm skin. Continue the ink on their cheeks.
	if male and look[23] in [7, 9]:
		for side in [-1, 1]:
			for line in 2:
				var y := 0.158 - line * 0.012
				var tip := 0.01 if look[23] == 9 else 0.0
				s.tube([[_orbit(side * 0.039, y, 0.005), 0.003, 0.003],
					[_orbit(side * 0.060, y - tip, 0.005), 0.004, 0.004],
					[_orbit(side * 0.08, y, 0.005), 0.002, 0.002]], skin.darkened(0.7), 6)
	# Freckles across the nose when the marking is chosen.
	if male and look[23] == 6:
		for i in 5:
			var x := -0.05 + i * 0.025
			s.blob(v(x, 0.152 + 0.004 * (i % 2), -0.116), v(0.004, 0.004, 0.004), skin.darkened(0.25), 0.0, 2, 4)

static func _fringe(s, hair: Color, highlight: Color, cropped: bool) -> void:
	for i in range(-3, 4):
		var x := i * 0.032
		var end := 0.245 - 0.014 * cos(i * 1.7) + (0.02 if cropped else 0.0)
		var lock := hair.lerp(highlight, 0.14 * absf(i % 2))
		s.tube([[v(x * 0.4, 0.34, -0.04), 0.028, 0.025, lock.darkened(0.28)],
			[v(x, 0.287, -0.122 + absf(x) * 0.29), 0.033, 0.025, lock.lightened(0.09)],
			[v(x - 0.012, end, -0.142 + absf(x) * 0.32), 0.006, 0.005]], lock, 7)

static func hair(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[8]
	var hair: Color = pa.hair
	var hair2: Color = pa.hair2
	# Drape long hair over the top of the power pack.
	var clearance := 0.15 if look[2] == 0 else 0.0
	if style == 0:
		return
	# The cap every style shares, drawn over the skull.
	s.tube([[v(0, 0.239, 0.03), 0.13, 0.148], [v(0, 0.278, 0.02), 0.139, 0.154],
		[v(0, 0.326, 0.023), 0.116, 0.127], [v(0, 0.361, 0.03), 0.074, 0.08], [v(0, 0.37, 0.03), 0, 0]], hair, 18)
	for side in [-1, 1]:
		for i in 3:
			var x: float = side * (0.083 + i * 0.019)
			s.tube([[v(0.025 * side, 0.356, 0.01), 0.023, 0.022],
				[v(x * 0.77, 0.317, -0.074 + i * 0.043), 0.049, 0.045],
				[v(x, 0.255, -0.091 + i * 0.052), 0.029, 0.034],
				[v(x + side * 0.027, 0.164 - i * 0.026, -0.044 + i * 0.044), 0.003, 0.003]],
				hair.lerp(hair2, 0.22 if i == 1 else 0.04), 8)
	s.loft([[v(0, 0.315, 0.045), 0.108, 0.105], [v(0, 0.245, 0.069), 0.136, 0.102],
		[v(0, 0.163, 0.084), 0.117, 0.082], [v(0, 0.104, 0.078), 0.077, 0.052],
		[v(0, 0.072, 0.06), 0.041, 0.024]], hair.darkened(0.1), 16)
	match style:
		1:   # long flowing
			for k in range(-2, 3):
				var x := 0.049 * k
				s.tube([[v(x * 0.64, 0.302, 0.084), 0.026, 0.028], [v(x, 0.14, 0.167 + clearance * 0.42), 0.053, 0.047],
					[v(x * 1.19, -0.06, 0.185 + clearance), 0.044, 0.049], [v(x * 1.03, -0.25, 0.18 + clearance), 0.033, 0.037],
					[v(x * 0.73, -0.45 + absf(x), 0.12 + clearance), 0.004, 0.004]], hair.lerp(hair2, 0.13 * (k % 2 + 1)), 8)
			s.tube([[v(0, 0.30, 0.066), 0.098, 0.061], [v(0, 0.1, 0.12 + clearance * 0.62), 0.15, 0.1],
				[v(0, -0.12, 0.14 + clearance), 0.14, 0.08], [v(0, -0.3, 0.13 + clearance), 0.1, 0.05], [v(0, -0.42, 0.1 + clearance), 0.04, 0.02]], hair, 9, 0.02)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.13, 0.26, 0.02), 0.05, 0.05], [v(side * 0.16, 0.0, 0.02), 0.045, 0.04],
					[v(side * 0.14, -0.22, 0.0), 0.03, 0.02]], hair2, 6)
		2:   # bob
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.13, 0.18, 0.02), v(0.05, 0.1, 0.07), hair, 0.05, 4, 9)
			_fringe(s, hair, hair2, style == 13)
		3, 4:   # loose and high ponytails
			var high := style == 4
			var tie := v(0, 0.376, 0.145) if high else v(0, 0.292, 0.147)
			s.tube([[v(0, 0.293, 0.082), 0.067, 0.068], [tie, 0.045, 0.045]], hair, 10)
			s.tube([[tie - v(0, 0, 0.017), 0.055, 0.053], [tie + v(0, 0, 0.008), 0.052, 0.052]], hair2, 10)
			for i in range(-1, 2):
				var x := i * 0.034
				var lift := 0.043 if high else -0.019
				s.tube([[tie, 0.032, 0.032],
					[tie + v(x, lift, 0.067), 0.043, 0.04],
					[tie + v(x * 1.3, lift - 0.04, 0.124), 0.041, 0.037],
					[v(x * 1.2, 0.166, 0.283), 0.037, 0.032],
					[v(x, 0.01, 0.246 + clearance * 0.55), 0.025, 0.025],
					[v(x * 0.65, (-0.104 if high else -0.22) + absf(x), 0.211 + clearance * 0.8), 0.004, 0.004]],
					hair.lerp(hair2, 0.10 if i == -1 else 0.0), 9)
		5:   # twin tails
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.12, 0.34, 0.06), 0.05, 0.04], [v(side * 0.22, 0.22, 0.08), 0.06, 0.045],
					[v(side * 0.26, -0.02, 0.06), 0.045, 0.035], [v(side * 0.24, -0.2, 0.02), 0.015, 0.012]], hair, 7)
				s.tube([[v(side * 0.1, 0.33, 0.06), 0.028, 0.022], [v(side * 0.14, 0.3, 0.06), 0.028, 0.022]], hair2, 5)
		6:   # braids
			for side in [-1.0, 1.0]:
				for turn in [0.0, PI]:
					var path := []
					for k in 13:
						var wave: float = k * 1.55 + turn
						path.append([v(side * (0.139 + 0.019 * sin(wave)), 0.215 - k * 0.044, 0.018 * cos(wave)), 0.023 - k * 0.0008, 0.024 - k * 0.0008])
					s.tube(path, hair.lerp(hair2, 0.12 if turn > 0 else 0.0), 7)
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
			_fringe(s, hair, hair2, style == 13)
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
			for i in 5:
				var at := v(0, 0.32, -0.094 + i * 0.052)
				s.tube([[at, 0.031, 0.035], [at + v(0, 0.067, 0.025), 0.027, 0.034],
					[at + v(0, 0.125 - 0.009 * i, 0.108), 0.002, 0.002]], hair.lerp(hair2, 0.1 * i), 6)
			for side in [-1.0, 1.0]:
				s.spike(v(side * 0.05, 0.36, 0.02), v(side * 0.08, 0.08, 0.12), 0.03, hair2)
				g.tube([[v(side * 0.11, 0.3, 0.02), 0.005, 0.004], [v(side * 0.13, 0.15, 0.04), 0.004, 0.003]], Color.WHITE, 3)
		12:   # cat ruff: fluffy cheeks
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.135, 0.16, 0.0), v(0.05, 0.08, 0.06), hair, 0.08, 4, 9)
				s.spike(v(side * 0.15, 0.2, 0.02), v(side * 0.07, 0.09, 0.01), 0.03, hair2)
		13:   # boy cut
			s.blob(v(0, 0.26, 0.02), v(0.14, 0.1, 0.14), hair, 0.06, 4, 10)
			_fringe(s, hair, hair2, style == 13)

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
				s.spike(v(side * 0.075, 0.293, 0.015), v(side * 0.06, 0.14, -0.01), 0.05, skin, v(0, 0, side * 0.03), 5, 0.55)
				s.spike(v(side * 0.075, 0.30, 0.0), v(side * 0.04, 0.1, -0.015), 0.03, inner, Vector3.ZERO, 4, 0.5)
			2:   # folded
				s.spike(v(side * 0.08, 0.3, 0.02), v(side * 0.09, 0.07, 0.0), 0.045, skin, v(0, -0.01, side * 0.05), 5, 0.6)
			3:   # tufted
				s.spike(v(side * 0.075, 0.293, 0.015), v(side * 0.06, 0.15, -0.01), 0.05, skin, v(0, 0, side * 0.03), 5, 0.55)
				s.spike(v(side * 0.123, 0.408, 0.01), v(side * 0.02, 0.08, 0), 0.018, pa.hair2)
			4:   # elf
				s.spike(v(side * 0.105, 0.19, 0.0), v(side * 0.1, 0.05, 0.02), 0.022, skin)
			5:   # finned
				s.sheet(v(side * 0.11, 0.19, 0.02), [v(side * 0.2, 0.28, 0.0), v(side * 0.24, 0.16, 0.03), v(side * 0.18, 0.08, 0.04)], skin.lerp(Color(0.3, 0.8, 0.9), 0.3), 0.008)
				g.tube([[v(side * 0.13, 0.21, 0.0), 0.004, 0.003], [v(side * 0.2, 0.25, 0.01), 0.003, 0.002]], Color.WHITE, 3)

			6: # Hare
				s.tube([[v(side * 0.05, 0.29, 0), 0.025, 0.024], [v(side * 0.085, 0.44, 0.03), 0.05, 0.027],
					[v(side * 0.11, 0.56, 0.07), 0.031, 0.016], [v(side * 0.12, 0.59, 0.08), 0.003, 0.003]], pa.hair, 10)
				s.spike(v(side * 0.085, 0.44, 0.008), v(side * 0.025, 0.116, 0.047), 0.018, inner)

# Sweep continuous rings from inside the sacrum. Bands share the same path as the fur.
static func tail(s, _g, look: Array, pa: Dictionary) -> void:
	var style: int = look[34]
	if style == 0:
		return
	var hair: Color = pa.hair
	var light: Color = pa.hair2.lightened(0.16)
	var path := []
	for i in 25:
		var t := i / 24.0
		var at := v(0.14 * t * t, 0.31 * t * t, 0.36 * sin(t * 1.85))
		var r := lerpf(0.037, 0.019, t)
		var tint := hair
		match style:
			2:
				at = v(-0.2 * t * t, 0.6 * smoothstep(0.12, 1.0, t), 0.48 * sin(t * 2.32))
			3:
				at = v(0.31 * t, -0.26 * sin(t * 3.3), 0.64 * t)
				r *= 1.45
				tint = Color("251c24") if i % 5 < 2 else hair.lerp(Color("df9147"), 0.7)
			4:
				at = v(0.16 * t * t, 0.38 * t * t, t * 0.44)
				r *= 0.62
			5:
				at = v(-0.20 * t, 0.52 * t * t, 0.46 * sin(t * 1.7))
				r = 0.036 * (1.0 - t) + 0.112 * sin(PI * t)
				tint = hair.lerp(light, smoothstep(0.63, 0.88, t))
				if i in [10, 14, 17]:
					for side in [-1, 1]:
						s.spike(at + v(side * r * 0.64, 0, 0), v(side * 0.075, 0.135, 0.054), 0.052, tint)
			6:
				at = v(-0.3 * t, 0.13 * sin(4.4 * t), 0.62 * t)
				r = 0.045 + 0.043 * sin(t * PI)
				tint = Color("231f2b") if i % 6 < 3 else light
		path.append([at, r, r, tint])
	var end: Vector3 = path.back()[0]
	if style == 4:
		s.tube([[end, 0.012, 0.01], [end + v(0, 0.025, 0), 0.08, 0.023],
			[end + v(0, 0.154, 0.03), 0.001, 0.001]], light, 8)
	else:
		path.append([end + (end - path[23][0]).normalized() * 0.021, 0.001, 0.001, path.back()[3]])
	s.tube(path, hair, 10)

static func horns(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[35]
	if style == 0:
		return
	var bone: Color = pa.horn
	if style == 6:
		s.spike(v(0, 0.287, -0.068), v(0, 0.23, -0.128), 0.038, bone)
		return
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
				s.tube([[v(side * 0.074, 0.294, 0.03), 0.02, 0.02], [v(side * 0.12, 0.44, 0.04), 0.016, 0.016], [v(side * 0.2, 0.52, 0.03), 0.01, 0.01]], bone, 5)
				s.spike(v(side * 0.12, 0.43, 0.04), v(side * 0.03, 0.09, 0.02), 0.012, bone)
				s.spike(v(side * 0.165, 0.49, 0.04), v(side * 0.06, 0.06, 0.01), 0.009, bone)
			7:
				s.spike(v(side * 0.064, 0.29, 0), v(side * 0.124, 0.144, 0.29), 0.045, bone, v(0, 0.087, 0), 9)
			8:
				for i in 3:
					s.spike(v(side * (0.024 + i * 0.035), 0.29 - i * 0.009, 0), v(side * (0.014 + i * 0.059), 0.215 - 0.047 * i, 0.02), 0.025, bone)
			5:   # aerial antennae
				s.tube([[v(side * 0.06, 0.3, 0.02), 0.008, 0.008], [v(side * 0.1, 0.44, 0.01), 0.006, 0.006], [v(side * 0.16, 0.52, -0.01), 0.004, 0.004]], bone, 5)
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
				s.tube([[v(side * 0.06, 0.3, 0.02), 0.008, 0.008], [v(side * 0.1, 0.44, 0.01), 0.006, 0.006], [v(side * 0.16, 0.52, -0.01), 0.004, 0.004]], bone, 5)
				g.blob(v(side * 0.16, 0.53, -0.01), v(0.014, 0.014, 0.014), Color.WHITE, 0.0, 2, 6)

static func neckwear(s, g, look: Array, pa: Dictionary, suit: Color, trim: Color) -> void:
	var style: int = look[21]
	if style == 0:
		return
	if style in [1, 5, 6, 8, 9, 10]:
		var half := 0.021 if style in [8, 10] else 0.012
		for row in (2 if style == 9 else 1):
			var y := -0.018 - row * 0.032
			var radius := 0.071 + row * 0.016
			s.loft([[v(0,y+half,0),radius,radius], [v(0,y+half-0.003,0),radius+0.002,radius+0.002],
				[v(0,y-half+0.003,0),radius+0.002,radius+0.002], [v(0,y-half,0),radius,radius]], suit, 32)
			for i in 16:
				var angle := TAU * i / 16.0
				var normal := v(sin(angle),0,-cos(angle))
				var at := normal * (radius+0.003) + v(0,y,0)
				s.blob(at,v(0.005,0.005,0.005),trim,0,4,8)
				if style == 5:
					s.spike(at,normal*0.021,0.009,trim,Vector3.ZERO,6)
				if style == 10:
					g.tube([[at+v(0,0.013,0),0.003,0.003],[at-v(0,0.013,0),0.003,0.003]],Color.WHITE,6)
		if style in [6, 9]:
			var link := []
			for i in 25:
				var angle := TAU * i / 24.0
				link.append([v(0.021*cos(angle),-0.042+0.021*sin(angle),-0.085+0.01*sin(angle)),0.004,0.004])
			s.tube(link,trim,8)
		if style in [1, 8, 9]:
			for side in [-1,1]:
				s.plate(v(side*0.017,-0.019,-0.077),v(0.005,0.036,0.006),trim,0)
				s.plate(v(0,-0.019+side*0.016,-0.077),v(0.035,0.005,0.006),trim,0)
			s.plate(v(0,-0.019,-0.08),v(0.033,0.004,0.005),trim,0)
		return
	match style:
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
		7:   # chain necklace: alternating links down the throat with a pendant at the dip
			var steel7: Color = pa.get("jewellery", Color(0.82, 0.84, 0.88))
			s.tube([[v(-0.06, 0.06, -0.01), 0.05, 0.045], [v(0.06, 0.06, -0.01), 0.05, 0.045]], steel7.darkened(0.2), 8)
			for i in 5:
				var yy := 0.03 - i * 0.022
				var zz := -0.065 - 0.004 * sin(i * 1.2)
				var link := []
				for k in 5:
					var a7 := TAU * float(k) / 4.0
					link.append([v(cos(a7) * 0.007, yy + sin(a7) * 0.007, zz + (0.003 if i % 2 == 0 else 0.0)), 0.0018, 0.0018])
				s.tube(link, steel7 if i % 2 == 0 else steel7.darkened(0.3), 4)
			s.blob(v(0, -0.085, -0.075), v(0.014, 0.02, 0.008), pa.eye, 0.02, 3, 6)

# ---------------------------------------------------------------- markings

# Whiskers, drawn on the face itself.
static func whiskers(s, look: Array, pa: Dictionary) -> void:
	if look.size() <= 36 or look[36] != 1:
		return
	var colour: Color = pa.hair2.darkened(0.1)
	for side in [-1.0, 1.0]:
		for i in 3:
			var y := 0.135 + i * 0.012
			s.tube([[v(side * 0.06, y, -0.1), 0.002, 0.002], [v(side * 0.16, y + 0.02 + i * 0.008, -0.08), 0.0012, 0.0012]], colour, 3)
