extends RefCounted
# Rigid cosmetics on the original fighter pivots. FigureMesh owns the weighted body and clothing.
# Character Creator 2.0 pass: sculpted hands/footwear, higher-res adult facial contours, tapered
# eyebrows & winged lashes, layered curved hair ribbons, cupped ears & tapered tails.
static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func hand(s, skin: Color) -> void:
	# Refined wrist-to-palm taper with soft knuckle arch and subtle finger separation.
	s.loft([[v(0, -0.186, 0), 0.026, 0.027], [v(0, -0.205, 0), 0.029, 0.035],
		[v(0, -0.228, -0.002), 0.026, 0.041], [v(0, -0.252, -0.004), 0.021, 0.040],
		[v(0, -0.264, -0.006), 0.015, 0.034]], skin, 14)
	# Four softly curved tapered fingers (index to pinky) with subtle distal shadow.
	var lengths := [0.052, 0.059, 0.055, 0.044]
	var offsets := [-0.026, -0.009, 0.009, 0.026]
	for i in 4:
		var z: float = offsets[i]
		var flen: float = lengths[i]
		var r := 0.0086 - 0.0005 * i
		s.tube([[v(-0.002, -0.256, z), r * 1.08, r * 1.02],
			[v(0.006, -0.256 - flen * 0.45, z - 0.001), r * 0.96, r * 0.92],
			[v(0.016, -0.256 - flen * 0.80, z - 0.001), r * 0.78, r * 0.76],
			[v(0.020, -0.256 - flen, z), r * 0.56, r * 0.52, skin.darkened(0.08)]], skin, 8)
	# Naturally angled thumb with soft pad.
	s.tube([[v(0.004, -0.214, -0.027), 0.015, 0.013],
		[v(0.007, -0.236, -0.044), 0.012, 0.011],
		[v(0.014, -0.254, -0.048), 0.009, 0.0085],
		[v(0.018, -0.266, -0.044), 0.006, 0.006, skin.darkened(0.08)]], skin, 8)

static func boot(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var style: int = look[18]
	var t: float = 0.8 + 0.2 * p.thigh
	var shoe: Color = pa.skin if style == 5 else suit.darkened(0.38)
	var shoe_hi := shoe.lightened(0.14)
	var heel := style in [0, 2, 3]
	var sole := trim if style == 4 else shoe.darkened(0.45)
	if heel:
		# Sleek arched stiletto/boot last with contoured heel cup, almond toe box & tapered block heel.
		s.tube([[v(0, 0.004, 0.036), 0.039 * t, 0.022, shoe],
			[v(0, -0.006, 0.004), 0.045 * t, 0.030, shoe_hi],
			[v(0, -0.028, -0.048), 0.040 * t, 0.022, shoe],
			[v(0, -0.050, -0.105), 0.051 * t, 0.024, shoe_hi],
			[v(0, -0.058, -0.158), 0.044 * t, 0.019, shoe],
			[v(0, -0.062, -0.192), 0.024 * t, 0.011, shoe.darkened(0.12)]], shoe, 16)
		# Sculpted flared stiletto/block heel (no peg toothpick).
		s.loft([[v(0, -0.006, 0.029), 0.029 * t, 0.029, sole],
			[v(0, -0.028, 0.031), 0.020 * t, 0.021, sole],
			[v(0, -0.066, 0.032), 0.013 * t, 0.014, sole],
			[v(0, -0.080, 0.032), 0.014 * t, 0.015, sole.darkened(0.2)]], sole, 10)
		# Sleek forefoot platform sole.
		s.loft([[v(0, -0.060, -0.132), 0.052 * t, 0.072, sole],
			[v(0, -0.072, -0.132), 0.050 * t, 0.069, sole],
			[v(0, -0.080, -0.132), 0.046 * t, 0.065, sole.darkened(0.22)]], sole, 16)
	else:
		# Sculpted combat boot / sneaker / bare foot with smooth ankle transition.
		s.loft([[v(0, 0.018, 0), 0.034 * t, 0.036, shoe],
			[v(0, -0.018, -0.004), 0.046 * t, 0.050, shoe],
			[v(0, -0.044, -0.032), 0.052 * t, 0.088, shoe_hi],
			[v(0, -0.055, -0.074), 0.055 * t, 0.114, shoe],
			[v(0, -0.076, -0.074), 0.052 * t, 0.106, shoe.darkened(0.14)]], shoe, 18)
		if style == 5:
			# Subtle tapered toe mound on bare foot.
			for i in 5:
				var tx := (-0.028 + i * 0.014) * t
				var tz := -0.168 + 0.007 * i
				s.blob(v(tx, -0.069, tz), v(0.009 * t, 0.008, 0.015), pa.skin.darkened(0.06), 0.0, 3, 6)
			return
		# Thick lugged/sculpted sole with subtle midsole trim stripe.
		s.loft([[v(0, -0.058, -0.064), 0.061 * t, 0.134, trim.darkened(0.1) if style == 4 else sole.lightened(0.12)],
			[v(0, -0.068, -0.064), 0.062 * t, 0.135, sole],
			[v(0, -0.080, -0.064), 0.060 * t, 0.132, sole.darkened(0.25)]], sole, 18)
		# Crisscross lace bars.
		for i in 4:
			var at := v(0, -0.008 - i * 0.012, -0.042 - i * 0.024)
			s.tube([[at - v(0.028 * t, 0, 0), 0.0045, 0.0045], [at + v(0.028 * t, 0, 0), 0.0045, 0.0045]], trim, 6)
	# Crisp ankle cuff collar & small rear glow tab.
	s.loft([[v(0, 0.026, 0), 0.039 * t, 0.042, trim.lightened(0.08)],
		[v(0, 0.012, 0), 0.042 * t, 0.044, trim],
		[v(0, 0.002, 0), 0.040 * t, 0.042, trim.darkened(0.2)]], trim, 16)
	g.plate(v(0, 0.012, 0.044), v(0.032, 0.009, 0.007), Color.WHITE, 0.0)

static func head(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	skull(s, look, pa)
	face(s, g, look, pa)

# Distinct adult face-style sculpt offsets:
# [eye_size, eye_space, eye_tilt, jaw_width, chin, cheek, nose, lips, brow]
# 0 NATURAL, 1 SOFT, 2 ELEGANT, 3 ANIME, 4 SHARP, 5 MATURE, 6 GOTHIC, 7 FELINE, 8 CYBERPUNK
const SCULPT := [
	[0, 0, 0, 0, 0, 0, 0, 0, 0],
	[1, 1, -1, -1, 1, 2, -1, 2, -1],
	[0, 0, 2, -2, -2, 3, -1, 2, 2],
	[3, 1, 1, -2, -2, 1, -3, 0, 1],
	[-1, 0, 3, 2, -2, 3, 1, 0, 3],
	[-1, 0, 1, 2, 2, 2, 2, 2, -1],
	[1, -1, 3, -2, -2, 2, -1, 3, 3],
	[2, 1, 4, -2, -2, 2, -2, 1, 3],
	[0, -1, 3, 2, -1, 3, 0, 1, -2]]

static func sculpt(look: Array, axis: int) -> float:
	if look[0] < 5 or look.size() < 86:
		return 0.0
	return clampf((look[77 + axis] - 4 + SCULPT[look[76]][axis]) / 4.0, -1.0, 1.0)

static func skull(s, look: Array, pa: Dictionary) -> void:
	var male: bool = look[0] < 5
	var jaw: float = [1.22, 1.26, 1.12, 1.18, 1.15, 0.96, 1.08, 0.89, 0.95, 1.0][look[0]]
	jaw *= 1.0 + sculpt(look, 3) * 0.14
	var chin_w: float = 0.048 if male else (0.036 + sculpt(look, 4) * 0.009)
	var cheek_w: float = 0.112 + (0.011 * sculpt(look, 5) if not male else 0.0)
	var skin: Color = pa.skin
	# Higher-res 48-sided adult cranial loft with softer submental curve, sculpted cheekbones,
	# gentle temple taper, and smooth rounded crown dome.
	s.loft([
		[v(0, 0.059, -0.058), chin_w * 0.72, 0.034, skin.darkened(0.08)],
		[v(0, 0.070, -0.050), chin_w * 1.15, 0.054, skin.darkened(0.03)],
		[v(0, 0.086, -0.038), (0.070 if male else 0.060) * jaw, 0.082],
		[v(0, 0.106, -0.025), (0.082 if male else 0.078) * jaw, 0.106],
		[v(0, 0.128, -0.015), 0.095 * (0.5 + 0.5 * jaw), 0.119],
		[v(0, 0.150, -0.009), cheek_w, 0.125],
		[v(0, 0.174, -0.004), cheek_w + 0.005, 0.128],
		[v(0, 0.198, -0.001), 0.117, 0.130],
		[v(0, 0.224, 0.001), 0.118, 0.129],
		[v(0, 0.252, 0.005), 0.116, 0.125],
		[v(0, 0.280, 0.008), 0.106, 0.114],
		[v(0, 0.305, 0.010), 0.085, 0.093],
		[v(0, 0.324, 0.011), 0.056, 0.062],
		[v(0, 0.335, 0.012), 0.022, 0.025],
		[v(0, 0.338, 0.012), 0, 0]
	], skin, 48)

# Conform the eye smoothly to the curved skull at the cheek and temple.
static func _orbit(x: float, y: float, depth: float) -> Vector3:
	return v(x, y, -0.130 * sqrt(maxf(0.0, 1.0 - x * x / (0.118 * 0.118))) - depth)

static func _eye_patch(s, x: float, y: float, width: float, height: float, depth: float, colour: Color, almond := false, upper_darken := 0.30, lower_lift := 0.14) -> void:
	var centre := _orbit(x, y, depth + 0.0022)
	var inside := v(0, y, 0)
	var previous: Vector3
	for i in 21:
		var angle := TAU * i / 20.0
		var shape_k := 1.0 - 0.34 * pow(absf(cos(angle)), 1.4) if almond else 1.0
		var point := _orbit(x + width * cos(angle), y + height * sin(angle) * shape_k, depth)
		if i > 0:
			var upper := colour.darkened(upper_darken)
			var lower := colour.lightened(lower_lift)
			var a := lower.lerp(upper, clampf((previous.y - y) / maxf(height, 0.001) * 0.5 + 0.5, 0.0, 1.0))
			var b := lower.lerp(upper, clampf((point.y - y) / maxf(height, 0.001) * 0.5 + 0.5, 0.0, 1.0))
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
	var skin_warm := skin.lerp(lip, 0.38)
	var lash := Color(0.04, 0.03, 0.048)
	var brow_col: Color = pa.hair_dark if pa.has("hair_dark") else lash
	# Soft cheek blush strokes for blush expression or light makeup.
	if not male and (expr == 2 or makeup == 1 or makeup == 3):
		for side in [-1.0, 1.0]:
			var cx: float = side * 0.068
			var bl := []
			for i in 5:
				var u := (i - 2) / 2.0
				bl.append([_orbit(cx + u * 0.018, 0.153 + 0.002 * u, 0.0015), 0.003 + 0.004 * (1.0 - absf(u) * 0.5), 0.0018])
			s.tube(bl, skin.lerp(Color(0.95, 0.42, 0.48), 0.36 if expr == 2 else 0.22), 5)
	# Sleek tapered arched eyebrows (no chunky rectangular logs!).
	var brow_tilt: float = [0.0, -0.012, 0.004, 0.014, 0.020, 0.014, 0.002, 0.012, 0.005, 0.014, 0.022, 0.015][clampi(expr, 0, 11)]
	var brow_lift: float = [0.0, 0.010, 0.004, 0.002, 0.010, 0.008, -0.008, 0.006, 0.004, 0.008, 0.010, 0.010][clampi(expr, 0, 11)]
	var brow_arch: float = 0.009 * sculpt(look, 8)
	for side in [-1.0, 1.0]:
		var lift: float = brow_lift * (1.0 if side > 0 else 0.7) - (0.009 if male else 0.0)
		var b_thick := 0.0082 if male else 0.0048
		var path := []
		for i in 7:
			var t := float(i) / 6.0
			var bx: float = side * lerpf(0.021, 0.092, t)
			var arch_y := sin(t * PI * 0.85) * (0.0085 + brow_arch)
			var tilt_y := (t - 0.3) * brow_tilt * (0.5 if side < 0 else 1.0)
			var by: float = 0.224 + lift + arch_y + tilt_y - 0.009 * t * t
			var r := lerpf(b_thick, b_thick * 0.28, pow(t, 1.4))
			path.append([_orbit(bx, by, 0.0025), r, r * 0.55])
		s.tube(path, brow_col, 6)
	# Eyes with rich iris gradient, limbal ring, double catchlights, winged upper lashes & subtle lower lash.
	for side in [-1.0, 1.0]:
		var closed: bool = expr == 1
		var winking: bool = expr == 3 and side > 0.0
		var half: bool = expr in [4, 10]
		if closed or winking:
			var arc_path := []
			for i in 9:
				var u := (i - 4) / 4.0
				var cx: float = side * (0.052 + 0.032 * u)
				var cy: float = 0.194 - 0.007 * (1.0 - u * u) + 0.004 * u
				arc_path.append([_orbit(cx, cy, 0.0042), 0.0026 + 0.0024 * (1.0 - absf(u) * 0.6), 0.003])
			s.tube(arc_path, lash, 6)
		elif expr == 6:   # stylized crisp heart eyes
			var c := _orbit(side * 0.052, 0.191, 0.004)
			var hcol := Color(1.0, 0.28, 0.54)
			s.blob(c + v(-0.008, 0.007, 0), v(0.011, 0.011, 0.005), hcol, 0.0, 4, 8)
			s.blob(c + v(0.008, 0.007, 0), v(0.011, 0.011, 0.005), hcol, 0.0, 4, 8)
			s.spike(c + v(0, -0.003, 0.001), v(0, -0.022, 0), 0.0155, hcol, Vector3.ZERO, 6)
			g.blob(c + v(0.005, 0.006, -0.006), v(0.005, 0.005, 0.003), Color.WHITE, 0.0, 2, 6)
		else:
			var wide: float = [1.0, 0.90, 1.06, 1.12, 0.94, 0.98, 1.08, 0.94, 1.02, 1.10, 0.98, 0.94, 0.96][clampi(shape, 0, 12)]
			var tall: float = [0.92, 0.96, 0.78, 0.72, 1.04, 0.80, 1.0, 0.82, 0.88, 0.90, 0.82, 0.82, 0.84][clampi(shape, 0, 12)]
			var x: float = side * (0.051 + sculpt(look, 1) * 0.007)
			var y := 0.191 if half else 0.192
			if male:
				wide *= 0.91
				tall *= 0.74
			else:
				wide *= 1.0 + sculpt(look, 0) * 0.14
				tall *= 0.78 + sculpt(look, 0) * 0.16
			var radius := 0.0315 * wide
			var height := (0.013 if half else 0.0205) * tall
			var slit: bool = shape in [2, 3, 4] or look[7] == 1
			# Sclera with soft upper lash shade.
			_eye_patch(s, x, y, radius, height, 0.0020, Color(0.95, 0.93, 0.90), true, 0.16, 0.02)
			# Subtle tear-duct warmth at inner corner.
			s.blob(_orbit(x - side * (radius * 0.88), y - 0.001, 0.0028), v(0.004, 0.003, 0.002), skin_warm, 0.0, 2, 5)
			# Dark limbal ring.
			_eye_patch(s, x, y, 0.0172 * wide, height * 0.96, 0.0048, eye.darkened(0.68), false, 0.18, 0.0)
			# Rich gradient iris (dark top under lid shadow, bright jewel tone below).
			_eye_patch(s, x, y - height * 0.04, 0.0144 * wide, height * 0.82, 0.0063, eye, false, 0.42, 0.34)
			# Luminous lower crescent glint inside the iris.
			_eye_patch(s, x, y - height * 0.30, 0.0095 * wide, height * 0.32, 0.0072, eye.lightened(0.42), false, 0.0, 0.15)
			# Crisp pupil.
			_eye_patch(s, x, y, 0.0032 if slit else 0.0078, height * 0.58, 0.0086, lash, false, 0.0, 0.0)
			# Double anime/fighting-game catchlights.
			_eye_patch(s, x + 0.0052, y + height * 0.34, 0.0050, 0.0048, 0.0112, Color.WHITE, false, 0.0, 0.0)
			_eye_patch(s, x - 0.0048, y - height * 0.24, 0.0025, 0.0024, 0.0112, Color(1.0, 0.98, 0.95), false, 0.0, 0.0)
			# Upper lid & sleek winged eyelash line.
			var lid := []
			var tilt_amt := 0.0035 + 0.0055 * sculpt(look, 2)
			for i in 9:
				var u := (i - 4) / 4.0
				var line := height * sqrt(maxf(0.0, 1.0 - u * u))
				var point := _orbit(x + side * radius * u, y + line + tilt_amt * u, 0.0044)
				var thick := 0.0020 + 0.0026 * (0.5 + 0.5 * u) * (1.0 - 0.25 * u * u)
				lid.append([point, thick, 0.0032])
			if not male or makeup > 0:
				lid.append([_orbit(x + side * (radius + 0.0095), y + 0.011 + tilt_amt * 0.5, 0.0025), 0.0012, 0.0012])
			s.tube(lid, lash, 6)
			# Subtle upper eyelid crease fold for adult depth.
			var crease_line := []
			for i in 7:
				var u := (i - 3) / 3.0
				crease_line.append([_orbit(x + side * radius * u * 0.92, y + height * 1.18 + 0.0055 + tilt_amt * u * 0.6, 0.0018), 0.0014, 0.0012])
			s.tube(crease_line, skin_dark.darkened(0.08), 4)
			# Delicate lower outer lash accent.
			if not male:
				s.tube([
					[_orbit(x + side * (radius * 0.28), y - height * 0.88, 0.0032), 0.0015, 0.0014],
					[_orbit(x + side * (radius * 0.84), y - height * 0.68, 0.0030), 0.0012, 0.0012]
				], lash, 4)
			if makeup >= 2:
				var shadow: Color = [Color(0.24, 0.11, 0.18, 0.7), Color(0.14, 0.06, 0.14, 0.8),
					Color(0.03, 0.03, 0.04, 0.9), Color(0.24, 0.45, 0.65, 0.65),
					Color(0.12, 0.72, 0.62, 0.75)][clampi(makeup - 2, 0, 4)]
				var shade := []
				for segment in lid:
					shade.append([segment[0] + v(0, 0.0055, 0.002), 0.0055, 0.0032])
				s.tube(shade, shadow, 5)
				if makeup >= 4:
					s.tube([[_orbit(side * 0.095, 0.204, 0.0035), 0.0025, 0.002],
						[_orbit(side * 0.056, 0.198, 0.005), 0.0032, 0.0025],
						[_orbit(side * 0.022, 0.195, 0.0035), 0.002, 0.0018]], lash, 4)
				if makeup == 5:
					for i in 3:
						g.blob(_orbit(side * (0.044 + i * 0.012), 0.219 - i * 0.005, 0.005), v(0.0032, 0.0032, 0.0025), Color.WHITE, 0.0, 2, 4)
				if makeup == 6:
					g.tube([[_orbit(side * 0.096, 0.206, 0.0055), 0.0032, 0.0025],
						[_orbit(side * 0.032, 0.198, 0.006), 0.0028, 0.0022]], Color.WHITE, 4)
	# Sculpted nose: tapered bridge, soft rounded tip, delicate alar wings & gentle under-shadow.
	var nose_w := 1.0 + 0.24 * sculpt(look, 6)
	s.tube([
		[v(0, 0.206, -0.123), 0.0075 * nose_w, 0.006, skin],
		[v(0, 0.184, -0.129), 0.0065 * nose_w, 0.0085, skin.lightened(0.04)],
		[v(0, 0.163, -0.136), 0.0088 * nose_w, 0.0115, skin.lightened(0.06)],
		[v(0, 0.154, -0.138), 0.0102 * nose_w, 0.0095, skin.lightened(0.04)],
		[v(0, 0.148, -0.131), 0.0085 * nose_w, 0.006, skin_dark]
	], skin, 12)
	for side in [-1.0, 1.0]:
		s.blob(v(side * 0.0095 * nose_w, 0.153, -0.131), v(0.0060 * nose_w, 0.0050, 0.0058), skin.darkened(0.03), 0.0, 3, 6)
		s.blob(v(side * 0.0052 * nose_w, 0.1495, -0.131), v(0.0028, 0.0018, 0.0026), skin_dark.darkened(0.06), 0.0, 2, 5)
	# Sculpted mouth & cupid's-bow lips across all expressions.
	var fullness := 1.0 + 0.30 * sculpt(look, 7)
	match expr:
		1, 7:   # UwU / cat: crisp stylized dual curves
			for side in [-1.0, 1.0]:
				var c_path := []
				for i in 7:
					var u := float(i) / 6.0
					var cx: float = side * lerpf(0.0, 0.036, u)
					var cy: float = 0.122 + 0.007 * sin(u * PI) - 0.002 * u
					c_path.append([_orbit(cx, cy, 0.005), 0.0026 + 0.0014 * sin(u * PI) * fullness, 0.0022])
				s.tube(c_path, lip, 6)
		2:   # warm open smile
			var upper := []
			var lower := []
			for i in 15:
				var u := (i - 7) / 7.0
				var t := 1.0 - u * u
				var at := _orbit(0.035 * u, 0.126 + 0.005 * u * u, 0.0045)
				upper.append([at + v(0, 0.003 * t * fullness, 0), 0.0014 + 0.0026 * t * fullness, 0.0026])
				lower.append([at - v(0, 0.006 * t * fullness, 0), 0.0014 + 0.0038 * t * fullness, 0.0032])
			s.tube(upper, lip.darkened(0.1), 7)
			s.tube(lower, lip.lightened(0.1), 7)
			s.plate(v(0, 0.124, -0.132), v(0.038, 0.007, 0.005), Color(0.95, 0.93, 0.88), 0.0)
		9:   # confident grin with clean teeth
			var upper := []
			var lower := []
			for i in 15:
				var u := (i - 7) / 7.0
				var t := 1.0 - u * u
				var at := _orbit(0.040 * u, 0.124 + 0.008 * u * u, 0.0045)
				upper.append([at + v(0, 0.004 * t, 0), 0.0016 + 0.0028 * t * fullness, 0.0026])
				lower.append([at - v(0, 0.006 * t, 0), 0.0016 + 0.0036 * t * fullness, 0.0030])
			s.tube(upper, lip.darkened(0.12), 7)
			s.tube(lower, lip.lightened(0.08), 7)
			s.plate(v(0, 0.124, -0.132), v(0.048, 0.010, 0.006), Color(0.95, 0.93, 0.88), 0.0)
		3, 4, 5, 10, 11:   # wink / smug / tease / seduce / invite: sculpted asymmetric smirk
			var upper := []
			var lower := []
			var crease := []
			for i in 17:
				var u := (i - 8) / 8.0
				var taper := 1.0 - u * u
				var skew := 0.0048 * u + 0.0025 * u * u
				var at := _orbit(0.036 * u, 0.125 + skew, 0.0052)
				var bow := 0.0028 + 0.002 * exp(-pow((absf(u) - 0.30) * 5.0, 2.0))
				upper.append([at + v(0, bow * taper * fullness, 0), 0.0008 + 0.0030 * taper * fullness, 0.0028])
				lower.append([at - v(0, 0.0042 * taper * fullness, 0), 0.0008 + 0.0038 * taper * fullness, 0.0033])
				crease.append([at - v(0, 0, 0.0026), 0.0007, 0.001])
			s.tube(upper, lip.darkened(0.12), 7)
			s.tube(lower, lip.lightened(0.11), 7)
			s.tube(crease, lip.darkened(0.5), 5)
		_:
			if male:
				s.tube([[v(-0.04, 0.124, -0.127), 0.003, 0.003], [v(0, 0.12, -0.138), 0.007, 0.005],
					[v(0.04, 0.124, -0.127), 0.003, 0.003]], lip, 7)
			else:
				var upper := []
				var lower := []
				var crease := []
				for i in 19:
					var u := (i - 9) / 9.0
					var taper := 1.0 - u * u
					var line := 0.123 + 0.0035 * u * u
					var at := _orbit(0.036 * u, line, 0.0058)
					var bow := 0.0032 + 0.0022 * exp(-pow((absf(u) - 0.32) * 5.0, 2.0))
					upper.append([at + v(0, bow * taper * fullness, 0), 0.0006 + 0.0034 * taper * fullness, 0.0030])
					lower.append([at - v(0, 0.0044 * taper * fullness, 0), 0.0006 + 0.0043 * taper * fullness, 0.0036])
					crease.append([at - v(0, 0, 0.0028), 0.0007, 0.001])
				s.tube(upper, lip.darkened(0.12), 8)
				s.tube(lower, lip.lightened(0.12), 8)
				s.tube(crease, lip.darkened(0.55), 5)
	if male and look[23] == 8:
		for i in 8:
			var ray := Vector3(cos(i * PI / 4), sin(i * PI / 4), 0)
			s.spike(v(0, 0.252, -0.119) + ray * 0.008, ray * 0.02 + v(0, 0, ray.y * 0.009 + absf(ray.x) * 0.003), 0.005, skin.darkened(0.63))
	if male and look[23] in [7, 9]:
		for side in [-1, 1]:
			for line in 2:
				var y := 0.158 - line * 0.012
				var tip := 0.01 if look[23] == 9 else 0.0
				s.tube([[_orbit(side * 0.039, y, 0.005), 0.003, 0.003],
					[_orbit(side * 0.060, y - tip, 0.005), 0.004, 0.004],
					[_orbit(side * 0.08, y, 0.005), 0.002, 0.002]], skin.darkened(0.7), 6)
	if male and look[23] == 6:
		for i in 5:
			var x := -0.05 + i * 0.025
			s.blob(v(x, 0.152 + 0.004 * (i % 2), -0.116), v(0.004, 0.004, 0.004), skin.darkened(0.25), 0.0, 2, 4)

# Smooth layered ribbon lock helper: flattened cross-sections read like sleek anime hair ribbons,
# never fat round plastic sausages.
static func _ribbon(s, pts: Array, widths: Array, thicks: Array, colour: Color, tip_tint: Color, sides := 8) -> void:
	var path := []
	for i in pts.size():
		var t := float(i) / maxf(1.0, float(pts.size() - 1))
		path.append([pts[i], widths[i], thicks[i], colour.lerp(tip_tint, t * t)])
	s.tube(path, colour, sides)

# High-resolution smooth rounded scalp cap so no hairstyle ever has octagonal helmet corners.
static func _scalp_cap(s, hair: Color, hair_dark: Color) -> void:
	s.loft([
		[v(0, 0.228, 0.022), 0.122, 0.133, hair_dark],
		[v(0, 0.252, 0.017), 0.126, 0.138, hair],
		[v(0, 0.278, 0.014), 0.125, 0.136, hair.lightened(0.05)],
		[v(0, 0.304, 0.014), 0.116, 0.126, hair.lightened(0.08)],
		[v(0, 0.326, 0.015), 0.098, 0.107, hair.lightened(0.06)],
		[v(0, 0.343, 0.015), 0.072, 0.079, hair],
		[v(0, 0.354, 0.015), 0.038, 0.042, hair_dark],
		[v(0, 0.358, 0.015), 0, 0, hair_dark]
	], hair, 36)
	# Smooth nape shroud hugging behind the ears and tapering cleanly down the back of the skull.
	s.loft([
		[v(0, 0.312, 0.040), 0.106, 0.102, hair],
		[v(0, 0.262, 0.056), 0.124, 0.098, hair],
		[v(0, 0.202, 0.068), 0.119, 0.084, hair_dark],
		[v(0, 0.145, 0.072), 0.096, 0.064, hair_dark],
		[v(0, 0.102, 0.066), 0.062, 0.040, hair_dark],
		[v(0, 0.078, 0.054), 0.032, 0.020, hair_dark]
	], hair_dark, 24)

# Soft layered overlapping bangs framing the brow without spiky dark gaps or obscuring the eyes.
static func _fringe(s, hair: Color, highlight: Color, cropped: bool) -> void:
	for i in range(-3, 4):
		var u := float(i) / 3.0
		var x := u * 0.098
		var drop := 0.242 - 0.010 * (1.0 - absf(u)) + (0.018 if cropped else 0.0)
		var curve_z := -0.125 + 0.038 * u * u
		var lock := hair.lerp(highlight, 0.14 if absf(i % 2) == 1 else 0.02)
		var root_col := lock.darkened(0.14)
		var tip_col := lock.lerp(highlight, 0.22)
		_ribbon(s, [
			v(x * 0.44, 0.344, -0.026),
			v(x * 0.88, 0.304, curve_z + 0.008),
			v(x * 1.02, 0.268, curve_z - 0.008),
			v(x * 1.04 + (0.006 if i < 0 else -0.006), drop, curve_z - 0.005)
		], [0.026, 0.031, 0.024, 0.006], [0.012, 0.013, 0.010, 0.003], root_col, tip_col, 8)
	# Feathered cheek-framing side tendrils on both temples.
	for side in [-1.0, 1.0]:
		for layer in 2:
			var lx: float = side * (0.106 + layer * 0.014)
			var lz: float = -0.056 + layer * 0.036
			var end_y := 0.118 + layer * 0.022
			var col := hair.lerp(highlight, 0.22 if layer == 0 else 0.06)
			_ribbon(s, [
				v(side * 0.052, 0.336, 0.002),
				v(lx * 0.92, 0.292, lz - 0.016),
				v(lx, 0.224, lz - 0.018),
				v(lx + side * 0.008, end_y, lz + 0.010)
			], [0.018, 0.026, 0.020, 0.003], [0.009, 0.012, 0.009, 0.002], col.darkened(0.1), col.lerp(highlight, 0.2), 8)

static func hair(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[8]
	var hair: Color = pa.hair
	var hair2: Color = pa.hair2
	var hair_dark := hair.darkened(0.24)
	# Smooth drape over the back pack when present.
	var clearance := 0.14 if look[2] == 0 else 0.0
	if style == 0:
		return
	_scalp_cap(s, hair, hair_dark)
	_fringe(s, hair, hair2, style in [10, 11, 13])
	match style:
		1:   # long flow: lush cascading feathered layered ribbons with full side-view volume
			for k in range(-4, 5):
				var u := float(k) / 4.0
				var x := u * 0.128
				var col := hair.lerp(hair2, 0.18 if absf(k % 2) == 1 else 0.03)
				var z_back := 0.098 + clearance * (1.0 - 0.22 * u * u)
				var end_y := -0.34 + 0.12 * u * u + (0.03 if k % 2 == 0 else 0.0)
				_ribbon(s, [
					v(x * 0.55, 0.305, 0.056),
					v(x * 0.92, 0.165, 0.128 + clearance * 0.38),
					v(x * 1.12, -0.02, z_back + 0.052),
					v(x * 1.06, -0.20, z_back + 0.042),
					v(x * 0.92, end_y, z_back + 0.016)
				], [0.030, 0.044, 0.040, 0.028, 0.006], [0.022, 0.030, 0.028, 0.020, 0.004], col.darkened(0.08), col.lerp(hair2, 0.28), 8)
			# Soft front shoulder-draping layered strands.
			for side in [-1.0, 1.0]:
				_ribbon(s, [
					v(side * 0.114, 0.268, 0.010),
					v(side * 0.136, 0.115, 0.006),
					v(side * 0.142, -0.045, -0.008),
					v(side * 0.126, -0.18, -0.016)
				], [0.026, 0.034, 0.028, 0.005], [0.018, 0.022, 0.018, 0.003], hair, hair2, 8)
		2:   # sleek jaw-length curved bob cupping the face smoothly
			for k in range(-5, 6):
				var angle := lerpf(-1.18, 1.18, float(k + 5) / 10.0)
				var sx := sin(angle)
				var cz := cos(angle)
				var col := hair.lerp(hair2, 0.15 if absf(k % 2) == 1 else 0.0)
				_ribbon(s, [
					v(sx * 0.095, 0.305, cz * 0.095 + 0.020),
					v(sx * 0.132, 0.225, cz * 0.122 + 0.024),
					v(sx * 0.128, 0.145, cz * 0.105 + 0.022),
					v(sx * 0.098, 0.088 + 0.015 * absf(sx), cz * 0.088 + 0.018)
				], [0.022, 0.034, 0.029, 0.008], [0.010, 0.015, 0.012, 0.004], col.darkened(0.1), col.lerp(hair2, 0.22), 8)
		3, 4:   # lush full arched ponytails (smooth volume in BOTH front and side views!)
			var high := style == 4
			var tie := v(0, 0.348 if high else 0.285, 0.118 if high else 0.132)
			s.tube([[v(0, 0.312 if high else 0.278, 0.068), 0.060, 0.056], [tie, 0.042, 0.042]], hair, 12)
			s.tube([[tie - v(0, 0.005, 0.012), 0.049, 0.048], [tie + v(0, 0.004, 0.010), 0.047, 0.046]], hair2.lightened(0.15), 14)
			for i in range(-2, 3):
				var u := float(i) / 2.0
				var x := u * 0.048
				var col := hair.lerp(hair2, 0.22 if i in [-1, 1] else 0.02)
				var lift := 0.054 if high else 0.008
				_ribbon(s, [
					tie,
					tie + v(x * 0.65, lift, 0.068),
					tie + v(x * 1.15, lift * 0.35 - 0.055, 0.138),
					tie + v(x * 1.25, -0.175, 0.156 + clearance * 0.45),
					tie + v(x * 1.05, -0.32 - (0.04 if not high else 0.0), 0.132 + clearance * 0.72),
					tie + v(x * 0.72, -0.46 + 0.04 * absf(u), 0.106 + clearance * 0.85)
				], [0.028, 0.048, 0.048, 0.036, 0.024, 0.005], [0.022, 0.038, 0.038, 0.028, 0.018, 0.004], col, col.lerp(hair2, 0.3), 10)
		5:   # sweeping twin tails with sculpted ties and cascading ribbons
			for side in [-1.0, 1.0]:
				var tie := v(side * 0.122, 0.312, 0.056)
				s.tube([[v(side * 0.088, 0.310, 0.045), 0.038, 0.036], [tie, 0.032, 0.032]], hair, 10)
				s.tube([[tie - v(side * 0.012, 0, 0), 0.040, 0.038], [tie + v(side * 0.012, 0, 0), 0.038, 0.036]], hair2.lightened(0.12), 12)
				for layer in range(-1, 2):
					var lz := layer * 0.028
					var col := hair.lerp(hair2, 0.25 if layer == 0 else 0.05)
					_ribbon(s, [
						tie,
						v(side * 0.188, 0.282, 0.072 + lz),
						v(side * 0.232, 0.155, 0.082 + lz),
						v(side * 0.245, -0.02, 0.068 + lz),
						v(side * 0.220, -0.21 + 0.03 * absf(layer), 0.040 + lz)
					], [0.020, 0.032, 0.034, 0.025, 0.004], [0.011, 0.017, 0.016, 0.012, 0.002], col, col.lerp(hair2, 0.3), 8)
		6:   # interwoven tapered dual braids with metallic hair ties
			for side in [-1.0, 1.0]:
				for strand in [0.0, PI]:
					var path := []
					for k in 16:
						var t := float(k) / 15.0
						var wave: float = k * 1.45 + strand
						var r := lerpf(0.022, 0.006, t * t)
						var col := hair.lerp(hair2, 0.18 if strand > 0 else 0.0)
						path.append([v(side * (0.132 + 0.014 * sin(wave)), 0.232 - t * 0.52, 0.018 + 0.015 * cos(wave)), r, r * 0.92, col])
					s.tube(path, hair, 8)
				for k in 3:
					var y_tie := 0.11 - k * 0.145
					s.tube([[v(side * 0.132, y_tie, 0.018), 0.027 - 0.004 * k, 0.026 - 0.004 * k],
						[v(side * 0.132, y_tie - 0.014, 0.018), 0.025 - 0.004 * k, 0.024 - 0.004 * k]], hair2.lightened(0.1), 10)
		7:   # messy layered anime/punk flicks (upward-swept crown locks, zero airplane wings!)
			for i in 12:
				var a := -1.45 + i * 0.265
				var col := hair.lerp(hair2, 0.28 if i % 2 == 0 else 0.04)
				var base_p := v(sin(a) * 0.088, 0.320, cos(a) * 0.088 + 0.024)
				var out := v(sin(a) * 0.55, 0.86 + 0.18 * (i % 3), cos(a) * 0.72 + 0.18).normalized()
				_ribbon(s, [
					base_p,
					base_p + out * 0.052,
					base_p + out * 0.106 + v(sin(a) * 0.010, -0.018, 0.018)
				], [0.024, 0.019, 0.003], [0.014, 0.011, 0.002], col.darkened(0.1), col.lerp(hair2, 0.35), 8)
			for side in [-1.0, 1.0]:
				_ribbon(s, [
					v(side * 0.116, 0.255, 0.014),
					v(side * 0.136, 0.135, 0.008),
					v(side * 0.144, 0.01, -0.004)
				], [0.022, 0.018, 0.003], [0.012, 0.010, 0.002], hair, hair2, 8)
		8:   # sleek layered fringe & tucked curved sides
			for side in [-1.0, 1.0]:
				_ribbon(s, [
					v(side * 0.106, 0.290, 0.002),
					v(side * 0.128, 0.215, 0.004),
					v(side * 0.116, 0.132, 0.018)
				], [0.026, 0.028, 0.008], [0.012, 0.012, 0.004], hair, hair2, 8)
		9:   # glamorous sweeping side drape
			for k in 4:
				var off := float(k) * 0.020
				var col := hair.lerp(hair2, 0.24 if k % 2 == 1 else 0.04)
				_ribbon(s, [
					v(0.06, 0.342, -0.012 + off * 0.6),
					v(-0.08, 0.305, -0.055 + off),
					v(-0.145, 0.205, -0.032 + off),
					v(-0.148, 0.04, 0.004 + off),
					v(-0.124, -0.14 + off * 0.8, 0.018 + off)
				], [0.026, 0.036, 0.034, 0.024, 0.004], [0.011, 0.015, 0.014, 0.010, 0.002], col, col.lerp(hair2, 0.3), 8)
			_ribbon(s, [v(0.088, 0.312, 0.014), v(0.128, 0.248, 0.020), v(0.120, 0.175, 0.022)],
				[0.024, 0.026, 0.008], [0.011, 0.011, 0.004], hair, hair2, 8)
		10:   # sculpted twin chignon buns with wrapped hair ties & loose ribbon tails
			for side in [-1.0, 1.0]:
				var bc := v(side * 0.104, 0.362, 0.044)
				s.blob(bc, v(0.054, 0.052, 0.054), hair.lightened(0.04), 0.0, 8, 16)
				# Wrapped ribbon ring at base of bun.
				s.tube([[bc - v(side * 0.022, 0.030, 0.005), 0.036, 0.036],
					[bc - v(side * 0.012, 0.018, 0.002), 0.042, 0.042]], hair2.lightened(0.1), 12)
				# Trailing soft ribbon tail.
				_ribbon(s, [bc + v(side * 0.024, -0.024, 0.020), v(side * 0.155, 0.225, 0.068), v(side * 0.150, 0.095, 0.058)],
					[0.018, 0.016, 0.003], [0.008, 0.007, 0.002], hair, hair2, 8)
		11:   # cyberpunk swept crest with glowing circuit edges (sleek curved fins, not spikes!)
			for i in 6:
				var u := float(i) / 5.0
				var z0 := lerpf(-0.092, 0.105, u)
				var col := hair.lerp(hair2, 0.28 * u)
				_ribbon(s, [
					v(0, 0.326, z0),
					v(0, 0.382 + 0.020 * sin(u * PI), z0 + 0.036),
					v(0, 0.398 + 0.012 * (1.0 - u), z0 + 0.118)
				], [0.030, 0.026, 0.004], [0.016, 0.012, 0.002], col, hair2, 8)
			for side in [-1.0, 1.0]:
				g.tube([[v(side * 0.104, 0.296, 0.012), 0.004, 0.0035],
					[v(side * 0.122, 0.225, 0.028), 0.0035, 0.003],
					[v(side * 0.124, 0.155, 0.036), 0.003, 0.0025]], Color.WHITE, 5)
		12:   # fluffy layered cat ruff sweeping softly outward
			for side in [-1.0, 1.0]:
				for layer in 3:
					var y_off := -0.025 * layer
					var col := hair.lerp(hair2, 0.22 if layer == 1 else 0.05)
					_ribbon(s, [
						v(side * 0.102, 0.258 + y_off, 0.008),
						v(side * 0.146, 0.212 + y_off, -0.006),
						v(side * 0.172, 0.168 + y_off * 1.2, 0.002)
					], [0.028, 0.024, 0.004], [0.016, 0.013, 0.002], col, col.lerp(hair2, 0.32), 8)
		13:   # feathered pixie/boy cut hugging the nape
			for k in range(-3, 4):
				var angle := lerpf(-0.95, 0.95, float(k + 3) / 6.0)
				_ribbon(s, [
					v(sin(angle) * 0.088, 0.298, cos(angle) * 0.095 + 0.018),
					v(sin(angle) * 0.118, 0.215, cos(angle) * 0.115 + 0.024),
					v(sin(angle) * 0.096, 0.145, cos(angle) * 0.092 + 0.026)
				], [0.022, 0.024, 0.006], [0.010, 0.010, 0.003], hair, hair2, 8)

# Cupped sculpted cat ears with outer fur shell, clearly visible concave pink inner ear & fluffy tufts.
static func _cat_ear(s, side: float, outer: Color, inner: Color, tuft: Color, height: float, fold: float) -> void:
	var tilt := side * 0.26
	var path_outer := [
		[v(side * 0.068, 0.286, 0.024), 0.045, 0.026, outer],
		[v(side * 0.088, 0.286 + height * 0.38, 0.018), 0.039, 0.020, outer.lightened(0.06)],
		[v(side * 0.102, 0.286 + height * 0.72, 0.012 - fold * 0.04), 0.025, 0.013, outer.lightened(0.10)],
		[v(side * 0.110 + tilt * 0.04, 0.286 + height, 0.006 - fold * 0.09), 0.005, 0.004, tuft]
	]
	s.tube(path_outer, outer, 12)
	# Crisp forward-facing pink inner ear dish cleanly clear of the outer shell.
	s.tube([
		[v(side * 0.072, 0.296, -0.006), 0.029, 0.009, inner.darkened(0.12)],
		[v(side * 0.090, 0.296 + height * 0.36, -0.009), 0.025, 0.008, inner.lightened(0.08)],
		[v(side * 0.102, 0.296 + height * 0.70, -0.008 - fold * 0.035), 0.014, 0.005, inner]
	], inner, 10)
	# Soft inner cheek ear fluff tuft.
	s.tube([
		[v(side * 0.062, 0.304, -0.014), 0.013, 0.007, tuft],
		[v(side * 0.080, 0.326, -0.018), 0.008, 0.004, tuft.lightened(0.12)],
		[v(side * 0.089, 0.338, -0.020), 0.002, 0.002, tuft.lightened(0.15)]
	], tuft, 6)

# Ears, tails, horns and small species details.
static func ears(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[33]
	if style == 0:
		return
	var skin: Color = pa.skin
	var outer: Color = pa.hair.lerp(skin, 0.25)
	var inner: Color = pa.skin.lerp(Color(0.95, 0.56, 0.64), 0.52)
	var tuft: Color = pa.hair2.lightened(0.15)
	for side in [-1.0, 1.0]:
		match style:
			1:   # cat
				_cat_ear(s, side, outer, inner, tuft, 0.145, 0.0)
			2:   # folded Scottish-fold ear
				_cat_ear(s, side, outer, inner, tuft, 0.105, 0.65)
			3:   # lynx tufted
				_cat_ear(s, side, outer, inner, tuft, 0.158, 0.0)
				_ribbon(s, [v(side * 0.118, 0.436, 0.002), v(side * 0.132, 0.478, -0.004), v(side * 0.138, 0.506, -0.008)],
					[0.012, 0.008, 0.002], [0.007, 0.005, 0.002], tuft, tuft.lightened(0.15), 6)
			4:   # graceful curved elf ear
				s.tube([[v(side * 0.106, 0.190, 0.004), 0.020, 0.014, skin],
					[v(side * 0.158, 0.212, 0.014), 0.016, 0.010, skin],
					[v(side * 0.205, 0.236, 0.024), 0.008, 0.005, skin.lerp(inner, 0.3)],
					[v(side * 0.228, 0.246, 0.028), 0.002, 0.002, inner]], skin, 8)
			5:   # finned aquatic ear
				s.sheet(v(side * 0.11, 0.19, 0.02), [v(side * 0.20, 0.29, 0.0), v(side * 0.245, 0.165, 0.03), v(side * 0.185, 0.08, 0.04)], skin.lerp(Color(0.3, 0.85, 0.94), 0.38), 0.007)
				g.tube([[v(side * 0.13, 0.21, 0.0), 0.004, 0.003], [v(side * 0.205, 0.258, 0.01), 0.003, 0.002]], Color.WHITE, 4)
			6:   # sculpted hare ear with soft concave inner pink
				s.tube([[v(side * 0.052, 0.292, 0.004), 0.024, 0.020, outer],
					[v(side * 0.082, 0.435, 0.028), 0.046, 0.024, outer.lightened(0.05)],
					[v(side * 0.106, 0.555, 0.068), 0.028, 0.015, outer],
					[v(side * 0.115, 0.592, 0.082), 0.004, 0.003, tuft]], outer, 12)
				s.tube([[v(side * 0.058, 0.312, -0.006), 0.014, 0.006, inner],
					[v(side * 0.084, 0.436, 0.014), 0.024, 0.008, inner.lightened(0.06)],
					[v(side * 0.104, 0.538, 0.048), 0.011, 0.004, inner]], inner, 8)

# Smooth tapering S-curved tails rooted inside the sacrum with rounded tapered tips (no blunt ends).
static func tail(s, _g, look: Array, pa: Dictionary) -> void:
	var style: int = look[34]
	if style == 0:
		return
	var hair: Color = pa.hair
	var light: Color = pa.hair2.lightened(0.16)
	var path := []
	for i in 29:
		var t := i / 28.0
		var tip_taper := 1.0 - pow(clampf((t - 0.72) / 0.28, 0.0, 1.0), 1.8)
		var at := v(0.14 * sin(t * 2.1) * t, 0.30 * t * t + 0.06 * sin(t * PI), 0.36 * sin(t * 1.88) - 0.02)
		var r := lerpf(0.036, 0.018, t) * maxf(0.18, tip_taper)
		var tint := hair
		match style:
			2:   # long graceful cat tail
				at = v(-0.18 * sin(t * 2.5) * t, 0.58 * smoothstep(0.10, 1.0, t), 0.49 * sin(t * 2.35) - 0.02)
				r = lerpf(0.034, 0.017, t) * maxf(0.16, tip_taper)
			3:   # plush banded tiger tail (tapered tip, smooth fur bands)
				at = v(0.28 * sin(t * 1.8) * t, -0.22 * sin(t * 3.1), 0.62 * t - 0.02)
				r = (0.046 + 0.010 * sin(t * PI)) * maxf(0.16, tip_taper)
				var stripe := smoothstep(-0.2, 0.2, sin(t * 26.0))
				tint = Color("241a24").lerp(hair.lerp(Color("e09042"), 0.72), stripe)
			4:   # sleek spade tail
				at = v(0.14 * t * t, 0.37 * t * t, t * 0.46 - 0.02)
				r = lerpf(0.024, 0.012, t)
			5:   # fluffy plume fox tail with layered ruff tufts
				at = v(-0.16 * sin(t * 1.9) * t, 0.48 * t * t, 0.48 * sin(t * 1.72) - 0.02)
				r = (0.034 * (1.0 - t) + 0.104 * pow(sin(PI * t), 0.85)) * maxf(0.12, tip_taper)
				tint = hair.lerp(light, smoothstep(0.58, 0.86, t))
				if i in [10, 15, 20]:
					for side in [-1.0, 1.0]:
						_ribbon(s, [at + v(side * r * 0.55, 0, 0), at + v(side * 0.072, 0.088, 0.034), at + v(side * 0.092, 0.152, 0.056)],
							[0.034, 0.026, 0.004], [0.018, 0.013, 0.002], tint, light, 8)
			6:   # fluffy ringed raccoon/red-panda tail
				at = v(-0.26 * sin(t * 1.7) * t, 0.12 * sin(4.2 * t), 0.60 * t - 0.02)
				r = (0.044 + 0.040 * sin(t * PI)) * maxf(0.18, tip_taper)
				var band := smoothstep(-0.15, 0.15, sin(t * 20.0))
				tint = Color("231e2a").lerp(light, band)
		path.append([at, r, r, tint])
	var end: Vector3 = path.back()[0]
	if style == 4:
		s.tube([[end, 0.012, 0.010], [end + v(0, 0.030, 0.008), 0.072, 0.020],
			[end + v(0, 0.112, 0.028), 0.036, 0.012],
			[end + v(0, 0.156, 0.038), 0.001, 0.001]], light, 10)
	else:
		path.append([end + (end - path[27][0]).normalized() * 0.028, 0.001, 0.001, path.back()[3]])
	s.tube(path, hair, 12)

static func horns(s, g, look: Array, pa: Dictionary) -> void:
	var style: int = look[35]
	if style == 0:
		return
	var bone: Color = pa.horn
	if style == 6:
		s.tube([[v(0, 0.285, -0.068), 0.034, 0.034, bone.darkened(0.18)],
			[v(0, 0.388, -0.112), 0.022, 0.022, bone],
			[v(0, 0.495, -0.172), 0.008, 0.008, bone.lightened(0.12)],
			[v(0, 0.528, -0.194), 0.001, 0.001, bone.lightened(0.15)]], bone, 10)
		return
	for side in [-1.0, 1.0]:
		match style:
			1:   # curled demon horns
				s.tube([[v(side * 0.078, 0.308, 0.020), 0.024, 0.024, bone.darkened(0.2)],
					[v(side * 0.132, 0.358, 0.022), 0.020, 0.020, bone],
					[v(side * 0.158, 0.312, -0.004), 0.015, 0.015, bone],
					[v(side * 0.140, 0.258, -0.034), 0.008, 0.008, bone.lightened(0.1)],
					[v(side * 0.120, 0.236, -0.044), 0.001, 0.001, bone.lightened(0.14)]], bone, 10)
			2:   # sleek straight horns
				s.tube([[v(side * 0.078, 0.298, 0.020), 0.028, 0.028, bone.darkened(0.18)],
					[v(side * 0.100, 0.392, 0.030), 0.018, 0.018, bone],
					[v(side * 0.118, 0.476, 0.040), 0.001, 0.001, bone.lightened(0.12)]], bone, 10)
			3:   # ram horns
				s.tube([[v(side * 0.088, 0.30, 0.02), 0.029, 0.029, bone.darkened(0.2)],
					[v(side * 0.156, 0.284, 0.022), 0.025, 0.025, bone],
					[v(side * 0.178, 0.212, -0.006), 0.019, 0.019, bone],
					[v(side * 0.138, 0.168, -0.028), 0.011, 0.011, bone.lightened(0.08)],
					[v(side * 0.108, 0.164, -0.036), 0.001, 0.001, bone.lightened(0.12)]], bone, 10)
			4:   # antler
				s.tube([[v(side * 0.074, 0.294, 0.03), 0.02, 0.02], [v(side * 0.12, 0.44, 0.04), 0.015, 0.015], [v(side * 0.2, 0.52, 0.03), 0.006, 0.006]], bone, 8)
				s.spike(v(side * 0.12, 0.43, 0.04), v(side * 0.03, 0.09, 0.02), 0.012, bone)
				s.spike(v(side * 0.165, 0.49, 0.04), v(side * 0.06, 0.06, 0.01), 0.009, bone)
			5:   # aerial antennae
				s.tube([[v(side * 0.06, 0.3, 0.02), 0.007, 0.007], [v(side * 0.1, 0.44, 0.01), 0.0055, 0.0055], [v(side * 0.16, 0.52, -0.01), 0.004, 0.004]], bone, 8)
				g.blob(v(side * 0.16, 0.53, -0.01), v(0.013, 0.013, 0.013), Color.WHITE, 0.0, 3, 8)
			7:   # swept ibex
				s.spike(v(side * 0.064, 0.29, 0), v(side * 0.124, 0.144, 0.29), 0.042, bone, v(0, 0.087, 0), 10)
			8:   # horn crown
				for i in 3:
					s.spike(v(side * (0.024 + i * 0.035), 0.29 - i * 0.009, 0), v(side * (0.014 + i * 0.059), 0.215 - 0.047 * i, 0.02), 0.023, bone, Vector3.ZERO, 8)

static func headwear(s, g, look: Array, pa: Dictionary, suit: Color, trim: Color) -> void:
	var style: int = look[20]
	if style == 0:
		return
	match style:
		1:   # cat-ear headband (cupped sculpted ears on sleek band)
			s.tube([[v(-0.118, 0.24, 0.01), 0.010, 0.008], [v(-0.085, 0.326, 0.014), 0.011, 0.008],
				[v(0, 0.354, 0.012), 0.012, 0.008], [v(0.085, 0.326, 0.014), 0.011, 0.008],
				[v(0.118, 0.24, 0.01), 0.010, 0.008]], suit.darkened(0.2), 8)
			for side in [-1.0, 1.0]:
				_cat_ear(s, side, suit, pa.skin.lerp(pa.lip, 0.45), trim, 0.132, 0.0)
		2:   # horn band
			horns_at(s, g, 2, pa)
		3:   # antennae
			horns_at(s, g, 5, pa)
		4:   # halo
			var ring := []
			for i in 25:
				var a := TAU * i / 24.0
				ring.append([v(sin(a) * 0.135, 0.458, cos(a) * 0.125), 0.008, 0.008])
			s.tube(ring, trim.lightened(0.15), 8)
			g.blob(v(0, 0.458, -0.125), v(0.013, 0.013, 0.013), Color.WHITE, 0.0, 2, 8)
		5:   # sleek wrap-around cyberpunk visor
			s.loft([[v(0, 0.222, -0.056), 0.128, 0.104, suit.darkened(0.45)],
				[v(0, 0.194, -0.062), 0.132, 0.112, suit.darkened(0.32)],
				[v(0, 0.172, -0.056), 0.124, 0.102, suit.darkened(0.45)]], suit.darkened(0.38), 18)
			g.tube([[v(-0.098, 0.198, -0.122), 0.008, 0.008],
				[v(-0.048, 0.195, -0.152), 0.009, 0.009],
				[v(0.0, 0.194, -0.159), 0.010, 0.009],
				[v(0.048, 0.195, -0.152), 0.009, 0.009],
				[v(0.098, 0.198, -0.122), 0.008, 0.008]], Color.WHITE, 6)
		6:   # sculpted tiara/crown
			var band := []
			for i in 21:
				var a := lerpf(-1.6, 1.6, i / 20.0)
				band.append([v(sin(a) * 0.120, 0.335 + 0.012 * cos(a), -cos(a) * 0.115 + 0.015), 0.010, 0.008])
			s.tube(band, trim, 8)
			for i in 5:
				var u := float(i - 2) * 0.42
				s.spike(v(sin(u) * 0.112, 0.342, -cos(u) * 0.105 + 0.015), v(sin(u) * 0.012, 0.068 - 0.012 * absi(i - 2), -0.010), 0.012, trim.lightened(0.22), Vector3.ZERO, 6)
			g.blob(v(0, 0.354, -0.104), v(0.012, 0.012, 0.009), Color.WHITE, 0.0, 2, 6)
		7:   # smooth knitted beanie
			s.loft([[v(0, 0.258, 0.022), 0.138, 0.146, suit.darkened(0.18)],
				[v(0, 0.295, 0.024), 0.144, 0.150, suit],
				[v(0, 0.355, 0.028), 0.128, 0.134, suit.lightened(0.08)],
				[v(0, 0.405, 0.036), 0.082, 0.090, suit],
				[v(0, 0.424, 0.044), 0.024, 0.028, suit.darkened(0.1)]], suit, 24)
		8:   # sleek frame glasses
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.02, 0.198, -0.128), 0.005, 0.005], [v(side * 0.112, 0.200, -0.068), 0.005, 0.005]], trim, 6)
				s.tube([[v(side * 0.052, 0.178, -0.134), 0.025, 0.004], [v(side * 0.052, 0.208, -0.130), 0.025, 0.004]], suit.lightened(0.25), 8)
		9:   # twin layered blossom
			for side in [-1.0, 1.0]:
				for i in 6:
					var a := i * TAU / 6.0
					s.blob(v(side * 0.112 + sin(a) * 0.024, 0.342 + cos(a) * 0.024, -0.012), v(0.016, 0.016, 0.007), pa.hair2 if i % 2 else pa.lip, 0.0, 3, 8)
				g.blob(v(side * 0.112, 0.342, -0.022), v(0.009, 0.009, 0.005), Color.WHITE, 0.0, 2, 6)

static func horns_at(s, g, style: int, pa: Dictionary) -> void:
	var bone: Color = pa.horn
	for side in [-1.0, 1.0]:
		match style:
			2:
				s.tube([[v(side * 0.078, 0.298, 0.020), 0.026, 0.026, bone.darkened(0.18)],
					[v(side * 0.100, 0.392, 0.030), 0.017, 0.017, bone],
					[v(side * 0.118, 0.476, 0.040), 0.001, 0.001, bone.lightened(0.12)]], bone, 10)
			5:
				s.tube([[v(side * 0.06, 0.3, 0.02), 0.007, 0.007], [v(side * 0.1, 0.44, 0.01), 0.0055, 0.0055], [v(side * 0.16, 0.52, -0.01), 0.004, 0.004]], bone, 8)
				g.blob(v(side * 0.16, 0.53, -0.01), v(0.013, 0.013, 0.013), Color.WHITE, 0.0, 3, 8)

static func neckwear(s, g, look: Array, pa: Dictionary, suit: Color, trim: Color) -> void:
	var style: int = look[21]
	if style == 0:
		return
	if style in [1, 5, 6, 8, 9, 10]:
		var half := 0.020 if style in [8, 10] else 0.012
		for row in (2 if style == 9 else 1):
			var y := -0.018 - row * 0.032
			var radius := 0.068 + row * 0.015
			s.loft([[v(0, y + half, 0), radius, radius], [v(0, y + half - 0.003, 0), radius + 0.0025, radius + 0.0025],
				[v(0, y - half + 0.003, 0), radius + 0.0025, radius + 0.0025], [v(0, y - half, 0), radius, radius]], suit, 36)
			for i in 16:
				var angle := TAU * i / 16.0
				var normal := v(sin(angle), 0, -cos(angle))
				var at := normal * (radius + 0.003) + v(0, y, 0)
				s.blob(at, v(0.0048, 0.0048, 0.0048), trim, 0, 4, 8)
				if style == 5:
					s.spike(at, normal * 0.020, 0.0085, trim, Vector3.ZERO, 6)
				if style == 10:
					g.tube([[at + v(0, 0.012, 0), 0.003, 0.003], [at - v(0, 0.012, 0), 0.003, 0.003]], Color.WHITE, 6)
		if style in [6, 9]:
			var link := []
			for i in 25:
				var angle := TAU * i / 24.0
				link.append([v(0.020 * cos(angle), -0.042 + 0.020 * sin(angle), -0.082 + 0.009 * sin(angle)), 0.0038, 0.0038])
			s.tube(link, trim, 8)
		if style in [1, 8, 9]:
			for side in [-1, 1]:
				s.plate(v(side * 0.016, -0.019, -0.074), v(0.0048, 0.034, 0.006), trim, 0)
				s.plate(v(0, -0.019 + side * 0.015, -0.074), v(0.033, 0.0048, 0.006), trim, 0)
			s.plate(v(0, -0.019, -0.077), v(0.031, 0.004, 0.005), trim, 0)
		return
	match style:
		2:
			s.tube([[v(-0.06, 0.056, -0.01), 0.048, 0.044], [v(0.06, 0.056, -0.01), 0.048, 0.044]], trim, 10)
			s.blob(v(0, 0.02, -0.062), v(0.019, 0.019, 0.015), pa.hair2, 0.0, 4, 8)
			g.blob(v(0, 0.01, -0.072), v(0.01, 0.01, 0.006), Color.WHITE, 0.0, 2, 6)
		3:
			s.tube([[v(-0.078, 0.056, -0.02), 0.010, 0.010], [v(0, 0.0, -0.078), 0.012, 0.010], [v(0.078, 0.056, -0.02), 0.010, 0.010]], trim, 6)
			s.blob(v(0, -0.016, -0.088), v(0.019, 0.025, 0.012), pa.eye, 0.0, 4, 8)
			g.blob(v(0, -0.016, -0.102), v(0.008, 0.008, 0.004), Color.WHITE, 0.0, 2, 6)
		4:
			s.tube([[v(-0.106, 0.092, 0.025), 0.028, 0.02], [v(-0.076, 0.0, 0.02), 0.038, 0.025], [v(0.076, 0.0, 0.02), 0.038, 0.025], [v(0.106, 0.092, 0.025), 0.028, 0.02]], suit.lightened(0.1), 10)
		7:
			var steel7: Color = pa.get("jewellery", Color(0.82, 0.84, 0.88))
			s.tube([[v(-0.06, 0.056, -0.01), 0.048, 0.044], [v(0.06, 0.056, -0.01), 0.048, 0.044]], steel7.darkened(0.2), 10)
			for i in 5:
				var yy := 0.03 - i * 0.022
				var zz := -0.065 - 0.004 * sin(i * 1.2)
				var link := []
				for k in 5:
					var a7 := TAU * float(k) / 4.0
					link.append([v(cos(a7) * 0.007, yy + sin(a7) * 0.007, zz + (0.003 if i % 2 == 0 else 0.0)), 0.0018, 0.0018])
				s.tube(link, steel7 if i % 2 == 0 else steel7.darkened(0.3), 5)
			s.blob(v(0, -0.085, -0.075), v(0.014, 0.02, 0.008), pa.eye, 0.0, 4, 8)

static func whiskers(s, look: Array, pa: Dictionary) -> void:
	if look.size() <= 36 or look[36] != 1:
		return
	var colour: Color = pa.hair2.darkened(0.1)
	for side in [-1.0, 1.0]:
		for i in 3:
			var y := 0.138 + i * 0.011
			s.tube([[_orbit(side * 0.056, y, 0.002), 0.0018, 0.0018],
				[_orbit(side * 0.102, y + 0.008 + i * 0.004, 0.001), 0.0013, 0.0013],
				[v(side * 0.155, y + 0.020 + i * 0.008, -0.072), 0.0008, 0.0008]], colour, 4)
