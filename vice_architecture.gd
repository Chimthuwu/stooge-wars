extends RefCounted
## Street walls, upper floors and landmarks. Lots are still owned by ViceLife.
const Site := preload("res://arena_site.gd")
const DISPLAY := preload("res://vice_display.gdshader")

enum Family { APARTMENTS, ENTERTAINMENT, CORPORATE, UTILITY, HOTEL, ELECTRONICS, CLUB, LUXURY }

const WALLS := [Color("55505a"), Color("4b3943"), Color("25374c"), Color("484950"),
	Color("674755"), Color("354744"), Color("292638"), Color("574638")]
const ACCENTS := [Color("dac3a3"), Color("db806c"), Color("90bacd"), Color("ded2ad"),
	Color("ff81a9"), Color("6ae4bd"), Color("9d76ff"), Color("ffd17f")]

# Existing filler footprints, with three different setbacks. The nearest upper
# tiers stay behind the street wall so the base reservation is sufficient.
static func block(s: Site, lot: Rect2, height: float, family: Family, seed_value: int) -> void:
	var podium := minf(height * 0.48, 28.0)
	var shoulder := height * (0.70 if family == Family.HOTEL else 0.82 if family == Family.CORPORATE else 0.76)
	mass(s, lot, 0.0, podium, family, seed_value)
	var setback := lot.grow(-minf(4.8 if family == Family.HOTEL else 3.0, minf(lot.size.x, lot.size.y) * 0.16))
	if family == Family.ENTERTAINMENT or family == Family.ELECTRONICS:
		setback.position.x += setback.size.x * 0.12
		setback.size.x *= 0.78
	mass(s, setback, podium, shoulder, family, seed_value + 97)
	var crown := setback.grow(-minf(4.0 if family == Family.LUXURY else 2.0, minf(setback.size.x, setback.size.y) * 0.16))
	mass(s, crown, shoulder, height, family, seed_value + 215, true)

static func mass(s: Site, lot: Rect2, bottom: float, top: float, family: Family, seed_value: int, roof := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var wall := s.m(WALLS[family].darkened(0.57), 0.16, 0.84)
	var frame := s.m(WALLS[family].darkened(0.70), 0.47, 0.64)
	var edge := s.m(WALLS[family].darkened(0.36), 0.23, 0.68)
	var glass := s.m(Color("101c27"), 0.47, 0.27)
	var blind := s.m(Color("544c50"), 0.05, 0.9)
	var lit := s.m(ACCENTS[family], 0.0, 0.5, 0.52)
	var warm := s.m(Color("ddb885"), 0.0, 0.5, 0.44)
	var cool := s.m(Color("9daec6"), 0.0, 0.5, 0.36)
	var body := Site.Builder.add_box(s.root, "BuildingMass",
		Vector3(lot.get_center().x, (bottom + top) * 0.5, lot.get_center().y),
		Vector3(lot.size.x, top - bottom, lot.size.y), wall)
	body.set_meta("modelled_facade", true)
	var mid := lot.get_center()
	var corporate := family == Family.CORPORATE
	var residential := family == Family.APARTMENTS or family == Family.HOTEL
	var express := family == Family.LUXURY or family == Family.ENTERTAINMENT
	var floor_height := 4.9 if corporate or family == Family.UTILITY else 3.55
	var rows := maxi(1, floori((top - bottom - 0.75) / floor_height))
	var pitch := (top - bottom - 0.75) / rows
	for side in 4:
		var yaw := PI * side * 0.5
		var width := lot.size.x if side % 2 == 0 else lot.size.y
		var depth := lot.size.y if side % 2 == 0 else lot.size.x
		var origin := Vector3(mid.x, bottom, mid.y) + Vector3(sin(yaw), 0, cos(yaw)) * depth * 0.5
		var f := Site.Facade.new(s.root, origin, yaw)
		f.panel(0, top - bottom - 0.22, 0.17, width + 0.45, 0.58, 0.62, edge)
		var bays := maxi(2, roundi(width / (5.8 if corporate else (6.0 if family == Family.UTILITY else 4.8 if family == Family.HOTEL else 3.9))))
		var bay := width / bays
		if corporate:
			for i in range(bays + 1):
				f.panel(-width * 0.5 + i * bay, (top - bottom) * 0.5, 0.25, 0.19, top - bottom, 0.56, edge)
		for row in rows:
			var y := 0.55 + (row + 0.5) * pitch
			var glazed := bay * (0.89 if corporate else 0.46 if family == Family.HOTEL else 0.57 if residential else 0.71)
			var pane_height := pitch * (0.71 if corporate else 0.62 if family == Family.HOTEL else 0.50)
			if corporate or express or row % 3 == 0:
				f.panel(0, y - pitch * 0.48, 0.22, width, 0.22, 0.54, frame)
			for col in bays:
				var x := -width * 0.5 + (col + 0.5) * bay
				var chance := rng.randf()
				var pane := glass
				if chance < 0.13:
					pane = warm if chance < 0.10 else cool
				elif chance < 0.39:
					pane = blind
				if family == Family.UTILITY and col % 3 == 1:
					continue
				f.panel(x, y, 0.055, glazed + 0.30, pane_height + 0.26, 0.13, frame)
				f.panel(x, y, 0.13, glazed, pane_height, 0.05, pane)
				if residential:
					f.panel(x, y, 0.17, 0.075, pane_height, 0.07, frame)
					if chance < 0.39 and chance >= 0.13:
						f.panel(x + glazed * 0.24, y, 0.20, glazed * 0.42, pane_height * 0.91, 0.05, edge)
				if residential and (col + side) % 3 == 0:
					f.panel(x, y - pane_height * 0.62, 0.43, glazed + 0.65, 0.19, 1.02, edge)
					f.panel(x, y - pane_height * 0.51, 0.87, glazed + 0.61, 0.06, 0.10, frame)
					f.panel(x - glazed * 0.33, y - pane_height * 0.40, 0.49, 0.49, 0.31, 0.43, edge)
					for rail in 5:
						f.panel(x - glazed * 0.45 + rail * glazed * 0.225, y - pane_height * 0.43, 0.88, 0.045, 0.64, 0.06, frame)
		if family == Family.ELECTRONICS or family == Family.ENTERTAINMENT:
			for rib in range(1, bays, 2):
				var rib_x := -width * 0.5 + rib * bay
				f.panel(rib_x, (top - bottom) * 0.5, 0.40, 0.30, top - bottom - 0.8, 0.78, frame)
		if family == Family.UTILITY:
			for band in range(3, floori(top - bottom), 7):
				f.panel(0, band, 0.38, width - 0.5, 0.38, 0.78, edge)
		if residential or family == Family.UTILITY or family == Family.ELECTRONICS:
			f.panel(-width * 0.5 + 0.48, (top - bottom) * 0.5, 0.26, 0.16, top - bottom, 0.21, edge)
			for bracket in range(2, floori(top - bottom), 5):
				f.panel(-width * 0.5 + 0.48, bracket, 0.22, 0.32, 0.14, 0.28, frame)
	if roof:
		var x := mid.x
		var z := mid.y
		s.trim(x - 2.3, x + 2.3, z - 2.0, z + 2.0, top, top + 2.4, frame)
		s.trim(x - 2.5, x + 2.5, z - 2.2, z + 2.2, top + 2.4, top + 2.62, edge)
		s.trim(x - 0.11, x + 0.11, z - 0.11, z + 0.11, top + 2.62, top + 8.0, edge)
		s.trim(x - 0.21, x + 0.21, z - 0.21, z + 0.21, top + 8.0, top + 8.45, lit)
		# Roof plant gives the otherwise sheer procedural towers a lived-in crown.
		for side in [-1.0, 1.0]:
			var unit_x: float = x + side * minf(lot.size.x * 0.24, 3.8)
			s.trim(unit_x - 1.55, unit_x + 1.55, z - 1.3, z + 1.3, top + 0.04, top + 0.18, frame)
			s.trim(unit_x - 1.35, unit_x + 1.35, z - 1.08, z + 1.08, top + 0.18, top + 1.25, wall)
			for rib in 5:
				var rib_x: float = unit_x - 1.02 + rib * 0.51
				s.trim(rib_x, rib_x + 0.12, z - 0.87, z + 0.87, top + 0.25, top + 0.83, edge)
			s.trim(unit_x - 0.9, unit_x + 0.9, z - 0.95, z - 0.88, top + 0.8, top + 0.96, lit)
		# A fenced service corner, aerial mast and rooftop water tank.
		for side in [-1.0, 1.0]:
			var rail_x: float = x + side * minf(lot.size.x * 0.40, 5.4)
			s.trim(rail_x, rail_x + 0.09, z - 1.8, z + 2.8, top + 0.08, top + 1.24, frame)
			for rail_z in [-1.8, 0.4, 2.8]:
				s.trim(rail_x - 0.05, rail_x + 0.42, z + rail_z, z + rail_z + 0.08, top + 1.14, top + 1.22, edge)
		var tank_x: float = x + minf(lot.size.x * 0.24, 3.8)
		s.trim(tank_x - 1.0, tank_x + 1.0, z + 2.5, z + 4.1, top + 0.08, top + 0.34, frame)
		s.trim(tank_x - 0.92, tank_x + 0.92, z + 2.64, z + 3.96, top + 0.34, top + 2.0, edge)
		s.trim(tank_x - 0.88, tank_x + 0.88, z + 2.68, z + 3.92, top + 1.75, top + 1.91, lit)
		s.trim(x - 0.045, x + 0.045, z - 4.2, z - 1.1, top + 0.08, top + 3.7, frame)
		for dish in [-1.0, 1.0]:
			var dish_x: float = x + dish * minf(lot.size.x * 0.39, 5.1)
			s.trim(dish_x - 0.63, dish_x + 0.63, z - 3.8, z - 2.5, top + 1.0, top + 1.08, edge)

static func screen(s: Site, at: Vector3, yaw: float, size: Vector2, brand: int, title: String, subtitle: String, spread := 0.0) -> void:
	var colors := [Color("ffb442"), Color("a87dff"), Color("59ffcc"), Color("fb5f91")]
	var color: Color = colors[brand]
	var f := Site.Facade.new(s.root, at, yaw)
	var frame := s.m(Color("25242e"), 0.52, 0.64)
	f.panel(0, 0, -0.28, size.x + 0.58, size.y + 0.58, 0.5, frame)
	for x in [-size.x * 0.36, size.x * 0.36]:
		f.panel(x, 0, -0.73, 0.29, size.y + 1.8, 0.44, frame)
	var mesh := MeshInstance3D.new()
	mesh.name = "LEDDisplay"
	var quad := QuadMesh.new()
	quad.size = size
	mesh.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = DISPLAY
	mat.set_shader_parameter("accent", color)
	mat.set_shader_parameter("brand", brand)
	mesh.material_override = mat
	mesh.transform = f.frame
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.root.add_child(mesh)
	if title != "":
		f.sign_text(title, Vector3(0, -size.y * 0.23, 0.05), minf(size.x / title.length() * 1.08, size.y * 0.13), Color("fff0de"))
		f.sign_text(subtitle, Vector3(0, -size.y * 0.39, 0.06), size.y * 0.072, color.lightened(0.2))
	if spread > 0.0:
		var spills: Array = s.root.get_meta("vice_screen_spill", [])
		spills.append([at + f.frame.basis.z * 5.0, color.darkened(0.26), spread])
		s.root.set_meta("vice_screen_spill", spills)

static func landmarks(s: Site) -> void:
	# Two faces of the west atrium: drivers see the east-facing display first.
	screen(s, Vector3(-134, 22, -24.55), 0, Vector2(29, 25), 0, "GOLDEN ORBIT", "PROGRESSIVE  /  88 888 888", 37)
	screen(s, Vector3(-119.56, 21, -42.5), PI * 0.5, Vector2(29, 23), 0, "JACKPOT", "THE HOUSE IS AWAKE", 29)
	screen(s, Vector3(134, 20, -24.4), 0, Vector2(29, 23), 2, "NEKO-NET", "YOUR PRIVACY HAS EXPIRED", 33)
	screen(s, Vector3(70, 12.05, 22.1), PI, Vector2(26, 5.15), 1, "AFTERLIFE", "SUBLEVEL SESSIONS  /  02:30", 23)
	screen(s, Vector3(10, 27, -99.6), 0, Vector2(15, 18), 3, "LOVE.exe", "VACANCY  /  REST  /  STAY", 24)
	_orbit_suites(s)
	_kaiju(s)

# Distinguish the commercial strips at eye level. Each set fits an existing
# facade; door openings, service lanes and the vehicle route stay clear.
static func neighbourhood_frontages(s: Site) -> void:
	var anodized := s.m(Color("3d2924"), 0.42, 0.56)
	var stone := s.m(Color("403236"), 0.28, 0.68)
	var bronze := s.m(Color("896042"), 0.43, 0.45)
	var gold := s.m(Color("edb573"), 0.04, 0.47, 0.65)
	var ruby := s.m(Color("5c292e"), 0.13, 0.65)
	for x in [-97.0, -67.3, -35.0]:
		var front := Site.Facade.new(s.root, Vector3(x, 0, -18.95))
		front.panel(0, 4.44, 0.84, 12.7, 0.23, 1.72, anodized)
		front.panel(0, 4.35, 1.73, 12.72, 0.085, 0.095, gold)
		front.panel(0, 1.82, 0.18, 11.9, 3.66, 0.31, stone)
		for side: float in [-1.0, 1.0]:
			for row in 3:
				var xx := side * (1.6 + row * 1.72)
				front.panel(xx, 2.4, 0.37, 1.62, 1.94, 0.13, bronze)
				front.panel(xx, 2.4, 0.47, 1.42, 1.71, 0.09, ruby)
				for rib in [-0.41, 0.0, 0.41]:
					front.panel(xx + rib, 2.38, 0.53, 0.04, 1.57, 0.08, bronze)
		front.sign_text("PRIVATE SALON" if x < -80 else ("CASHIER  /  LEVEL 01" if x < -55 else "VALET  /  RESERVATIONS"),
			Vector3(0, 4.95, 0.37), 0.45, Color("f0ba79"))

	var pcb := s.m(Color("354944"), 0.15, 0.72)
	var rail := s.m(Color("262d33"), 0.43, 0.53)
	var green := s.m(Color("7ab999"), 0, 0.55, 0.44)
	var annex := Site.Facade.new(s.root, Vector3(150.08, 0, -36), PI / 2)
	for row in 3:
		var z := -5.3 + row * 4.1
		annex.panel(z, 2.83, 0.09, 3.79, 0.64, 0.21, pcb)
		annex.panel(z, 1.42, 0.17, 3.58, 2.11, 0.35, rail)
		for blade in 7:
			annex.panel(z, 0.61 + blade * 0.26, 0.39, 3.42, 0.11, 0.14, pcb)
		annex.panel(z - 1.53, 2.81, 0.23, 0.20, 0.15, 0.11, green)
	annex.sign_text("PHOSPHOR  /  BENCH INTAKE", Vector3(0, 3.64, 0.21), 0.35, Color("a2daba"))
	annex.panel(0, 4.48, 0.39, 15.9, 0.13, 0.19, rail)
	annex.panel(0, 4.68, 0.40, 15.9, 0.076, 0.12, pcb)
	annex.panel(-6.25, 2.6, 0.38, 0.13, 4.0, 0.14, rail)

static func street_details(s: Site) -> void:
	var mint := s.m(Color("9cddbf"), 0.0, 0.6, 0.68)
	var oxide := s.m(Color("32242e"), 0.28, 0.78)
	var frame := s.m(Color("141721"), 0.18, 0.74)
	var mustard := s.m(Color("70613c"), 0.24, 0.79)
	var steel := s.m(Color("242539"), 0.26, 0.66)
	var f := Site.Facade.new(s.root, Vector3(134, 0, -25))
	f.sign_text("PHOSPHOR ELECTRONICS  /  CASH REPAIRS", Vector3(0, 4.62, 0.37), 0.78, Color("a5ffcc"))
	f.panel(0, 4.60, 0.19, 28.8, 1.28, 0.32, frame)
	f.panel(0, 3.76, 0.96, 28.8, 0.28, 1.94, steel)
	f.panel(0, 3.61, 1.86, 28.7, 0.10, 0.22, mint)
	for bay in 5:
		var x := -11.0 + bay * 5.45
		for j in 3:
			var key_x := x + (j - 1) * 1.24
			f.panel(key_x, 1.21, 1.14, 0.92, 0.08, 0.29, oxide)
			for row in 3:
				f.panel(key_x, 1.256, 1.05 + row * 0.09, 0.85, 0.024, 0.055, mustard)
		f.panel(x, 1.61, 0.25, 4.34, 2.95, 0.36, frame)
		f.panel(x, 1.12, 0.75, 4.04, 0.15, 0.98, steel)
		for shelf in 2:
			for item in 3:
				var px := x - 1.34 + item * 1.32 + shelf * 0.16
				var y := 1.6 + shelf * 0.86
				f.panel(px, y, 0.63, 1.04, 0.68, 0.71, oxide if (item + bay) % 3 == 0 else steel)
				f.panel(px - 0.06, y + 0.035, 0.999, 0.77, 0.46, 0.055, mint if (item + bay + shelf) % 4 == 0 else frame)
				f.panel(px + 0.34, y - 0.19, 1.027, 0.06, 0.05, 0.022, mint)
		f.panel(x, 0.47, 0.65, 4.2, 0.72, 0.56, oxide)
		for slot in 8:
			f.panel(x - 1.75 + slot * 0.5, 0.45, 0.94, 0.39, 0.49, 0.12, frame)
			f.panel(x - 1.65 + slot * 0.5, 0.59, 1.01, 0.045, 0.06, 0.025, mint)
		var blade := Site.Facade.new(s.root, Vector3(134 + x + 2.39, 7.04, -23.76), -PI * 0.5)
		blade.panel(0, 0, 0, 2.45, 5.92, 0.26, frame)
		blade.panel(1.12, 0, 0, 0.08, 5.93, 0.32, mint)
		var offer: String = ["CRT", "RAM", "VHS", "CPU", "EYE"][bay]
		for side in [-1, 1]:
			var face := Site.Facade.new(s.root, blade.frame.origin, side * PI * 0.5)
			face.sign_text("\n".join(offer.split("")), Vector3(0, 0, 0.15), 1.19, Color("ffb455") if bay % 2 else Color("88ffdc"))
	for i in 3:
		var z := 0.21 + i * 0.06
		for x in range(-14, 14, 2):
			f.panel(x + 1.0, 5.86 + i * 0.23 - 0.44 * cos(x * 0.24 + i), z, 2.11, 0.078, 0.09, frame, 0.105 * sin(x * 0.24 + i))
	for x in [-13.9, 13.9]:
		f.panel(x, 4.16, 0.22, 0.16, 7.55, 0.16, steel)
		f.panel(x, 1.16, 0.28, 0.53, 0.99, 0.42, oxide)
	f.sign_text("REFURBISHED EYES / NO RECEIPTS", Vector3(0, 0.59, 1.04), 0.28, Color("d4e4ab"))

	# Nightclub smoking bay sits on the frontage, clear of both door thresholds.
	var club := Site.Facade.new(s.root, Vector3(54, 0, 22), PI)
	club.panel(0, 3.12, 1.05, 8.2, 0.25, 2.28, frame)
	club.panel(0, 2.97, 2.18, 8.1, 0.10, 0.12, s.m(Color("9d76ff"), 0, 0.5, 0.58))
	club.panel(0, 0.49, 0.43, 5.4, 0.13, 0.55, steel)
	club.sign_text("SMOKING BAY  /  NO RE-ENTRY AFTER 04:00", Vector3(0, 2.66, 0.21), 0.29, Color("dbb0d4"))
	for i in 13:
		var x := 50.3 + fposmod(i * 1.279, 6.5)
		var z := 19.03 + fposmod(i * 0.427, 1.92)
		s.trim(x, x + 0.11, z, z + 0.061, 0.014, 0.04, mustard if i % 3 == 0 else oxide)
	for x in [-3.2, 1.02, 3.66]:
		var stain := s.m(Color("251c26"), 0.0, 0.94)
		for run in 3:
			club.panel(x + run * 0.11, 1.5 + run * 0.16, 0.026, 0.04 + run * 0.08, 1.84 - run * 0.2, 0.026, stain)
	club.sign_text("THE NIGHT OWES YOU NOTHING", Vector3(-1.35, 1.10, 0.10), 0.23, Color("ac8484"))
	_ground_wear(s, Vector2(130, -22), 1087)
	_ground_wear(s, Vector2(52, 19), 1864)
	var market: Array = s.root.get_meta("vice_izakaya_out", [])
	if market.size() == 2:
		var edge: Vector3 = market[0]
		_ground_wear(s, Vector2(edge.x, edge.z), 691)

	for x in [-3.6, -2.8, 2.9]:
		club.panel(x, 1.69, 0.08, 0.65, 0.95, 0.038, oxide, x * 0.023)
		club.sign_text("404\nLIVE", Vector3(x, 1.71, 0.11), 0.19, Color("cab7d3"))

static func _ground_wear(s: Site, centre: Vector2, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tar := s.m(Color("1a1620"), 0.15, 0.57)
	var grate := s.m(Color("45404a"), 0.47, 0.61)
	var paper := s.m(Color("777064"), 0.0, 0.91)
	var f := Site.Facade.new(s.root, Vector3(centre.x, 0, centre.y))
	f.panel(0, 0.020, 0, 1.98, 0.033, 0.78, tar)
	for slot in 12:
		f.panel(-0.87 + slot * 0.158, 0.041, 0, 0.064, 0.014, 0.65, grate)
	for i in 10:
		var x := rng.randfn(0.0, 0.93)
		var z := rng.randfn(0.0, 0.88)
		f.panel(x, 0.026, z, rng.randf_range(0.09, 0.22), 0.013, rng.randf_range(0.09, 0.25),
			paper if i % 3 == 0 else tar)

# Cull interiors and pedestrians behind opaque building shells. Use inset
# solids only, never an enclosing box around an accessible room.
static func occluders(root: Node3D) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for body in root.get_children():
		if not body is StaticBody3D or body.position.y < 0.0:
			continue
		var mesh := body.get_child(0) as MeshInstance3D if body.get_child_count() else null
		if not mesh or not mesh.mesh is BoxMesh:
			continue
		var size: Vector3 = mesh.mesh.size
		if size.y < 3.0 or maxf(size.x, size.z) < 5.0 or minf(size.x, size.z) < 0.3:
			continue
		var box := BoxOccluder3D.new()
		box.size = size - Vector3.ONE * 0.16
		var occ := OccluderInstance3D.new()
		occ.occluder = box
		body.add_child(occ)

static func atmosphere(s: Site) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var life := s.root.get_node("ViceLife")
	_ambience(s, Vector3(0, 8.7, -192.5), [44.0, 88.0, 173.0], false, 42.0, life.train)
	var steam_mat := StandardMaterial3D.new()
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.albedo_color = Color(0.68, 0.62, 0.63, 0.085)
	var plume := SphereMesh.new()
	plume.radial_segments = 7
	plume.rings = 4
	plume.radius = 0.14
	plume.height = 0.32
	plume.material = steam_mat
	var kitchen: Array = s.root.get_meta("vice_izakaya_in", [])
	if kitchen.size() == 2:
		_steam(s, kitchen[1] + Vector3(0, -0.12, 0), plume, 0.4)
	var listening: Array = s.root.get_meta("vice_listening_route", [])
	if listening.size() == 3:
		_ambience(s, listening[1] + Vector3.UP * 1.8, [82.0, 123.0, 164.0], false, 8.0)
	_steam(s, Vector3(52.0, 3.34, 20.93), plume, 0.9)
	_steam(s, Vector3(-144, 50.8, -29), plume, 1.8)
	# Quiet, original periodic loops. Whole-cycle oscillators avoid loop clicks.
	_ambience(s, Vector3(54, 2.8, 22), [47.0, 69.0, 91.0], true)
	_ambience(s, Vector3(134, 3.3, -24), [55.0, 110.0, 223.0])
	_ambience(s, Vector3(-22, 5.6, -186), [33.0, 57.0, 119.0])

static func _steam(s: Site, at: Vector3, mesh: Mesh, strength: float) -> void:
	var particles := CPUParticles3D.new()
	particles.position = at
	particles.amount = 8
	particles.mesh = mesh
	particles.lifetime = 1.4
	particles.direction = Vector3(0.22, 1, 0)
	particles.spread = 17
	particles.gravity = Vector3(0.24, 0.16, 0)
	particles.initial_velocity_min = strength
	particles.initial_velocity_max = strength * 1.6
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.25))
	curve.add_point(Vector2(0.65, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	particles.scale_amount_curve = curve
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.root.add_child(particles)

static func _ambience(s: Site, at: Vector3, tones: Array, club := false, reach := 28.0, source: Node3D = null) -> void:
	const RATE := 12000
	const COUNT := RATE * 2
	var data := PackedByteArray()
	data.resize(COUNT * 2)
	for i in COUNT:
		var t := float(i) / RATE
		var phase := TAU * t
		var waveform := sin(tones[0] * phase) + 0.32 * sin(tones[1] * phase) + 0.12 * sin(tones[2] * phase)
		var envelope := pow(0.5 + 0.5 * cos(phase * 2.0), 11.0) if club else 0.7 + 0.3 * sin(phase * 1.5)
		data.encode_s16(i * 2, roundi(waveform * envelope * 3100.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = COUNT
	var sound := AudioStreamPlayer3D.new()
	sound.position = at
	sound.stream = stream
	sound.bus = &"Ambient"
	sound.volume_db = -15.0
	sound.unit_size = 5.0
	sound.max_distance = reach
	sound.autoplay = true
	(source if source else s.root).add_child(sound)

static func _kaiju(s: Site) -> void:
	var base := Vector3(-135, 52, -40)
	# Pitch the articulated head towards the crossing. Bake the pose before batching.
	var first := s.root.get_child_count()
	var armor := s.m(Color("747984"), 0.4, 0.49)
	var rust := s.m(Color("9d724a"), 0.29, 0.55)
	var bone := s.m(Color("a9a998"), 0.54, 0.39)
	var inner := s.m(Color("1f2030"), 0.54, 0.54)
	var light := s.m(Color("f9cc79"), 0.15, 0.45, 1.4)
	Site.Builder.add_arena_fill(s.root, base + Vector3(7, -1, 22), Color("ffc284"), 24.0)
	for x in [-9.2, 9.2]:
		var f := Site.Facade.new(s.root, base + Vector3(x, -4.1, 11.0))
		f.panel(0, 0, 0, 4.1, 0.42, 3.7, inner)
		f.panel(0, 0.94, 1.81, 4.1, 0.14, 0.16, armor)
		for post in [-1.85, -0.64, 0.64, 1.85]:
			f.panel(post, 0.48, 1.81, 0.12, 1.0, 0.18, armor)
	# The steel creature leans over the atrium. Its neck carries a separate
	# lower jaw, an open mouth, articulated cheeks and three crowned fins.
	_ellipsoid(s, base + Vector3(0, 0, -0.8), Vector3(20, 12, 12), armor)
	_ellipsoid(s, base + Vector3(0, 7, 3), Vector3(13, 17, 11), rust)
	_ellipsoid(s, base + Vector3(0, 15, 8), Vector3(18, 12, 15), armor)
	_ellipsoid(s, base + Vector3(0, 12.5, 16), Vector3(14, 5, 13), armor)
	for x in [-2.0, 2.0]:
		_ellipsoid(s, base + Vector3(x, 13.2, 22.18), Vector3(1.55, 0.72, 0.7), inner)
	_ellipsoid(s, base + Vector3(0, 10.4, 16.5), Vector3(12.8, 3.2, 10.2), s.m(Color("ed3522"), 0, 0.5, 1.1))
	_ellipsoid(s, base + Vector3(0, 7.6, 15), Vector3(13.5, 3.3, 12.5), rust)
	for sign_ in [-1, 1]:
		_ellipsoid(s, base + Vector3(sign_ * 6.3, 14.7, 12.4), Vector3(5.6, 4.3, 5.2), inner)
		_ellipsoid(s, base + Vector3(sign_ * 6.5, 15.1, 14.2), Vector3(4.5, 2.25, 3.4), light)
		_rod(s, base + Vector3(sign_ * 5.8, 10, 5), base + Vector3(sign_ * 6.9, 7.2, 15), 0.46, 0.52, bone)
		_rod(s, base + Vector3(sign_ * 6, 17.7, 5), base + Vector3(sign_ * 10, 24.2, 2.1), 1.5, 0.16, bone)
		for fang in 3:
			var root := base + Vector3(sign_ * (1.1 + fang * 1.47), 11.9, 21.52 - fang * 0.47)
			_rod(s, root, root + Vector3(0, -3.2, 0.5), 0.88, 0.1, light)
		for tooth in 5:
			var z := 12.0 + tooth * 1.87
			var x: float = sign_ * (5.5 - tooth * 0.46)
			_rod(s, base + Vector3(x, 11.9, z), base + Vector3(x, 9.1 + tooth * 0.13, z), 0.56, 0.08, bone)
		_rod(s, base + Vector3(sign_ * 5, 3, 2), base + Vector3(sign_ * 11, -4, 14), 2.2, 1.65, armor)
		for claw in 3:
			_rod(s, base + Vector3(sign_ * (9 + claw * 1.4), -4, 13), base + Vector3(sign_ * (9 + claw * 1.4), -6.2, 17), 0.86, 0.09, bone)
	for i in 3:
		_rod(s, base + Vector3(0, 18.6 - i * 1.8, 7 - i * 3), base + Vector3(0, 25.5 - i * 2.2, 4 - i * 4), 1.45, 0.12, rust)

	for i in range(first, s.root.get_child_count()):
		var part := s.root.get_child(i) as MeshInstance3D
		if part and part.position.y > base.y + 4.0:
			var pivot := base + Vector3(0, 7, 3)
			var tilt := Basis(Vector3.UP, 0.46) * Basis(Vector3.RIGHT, 0.91)
			part.transform = Transform3D(tilt * part.basis, pivot + tilt * (part.position - pivot))

static func _ellipsoid(s: Site, at: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 14
	mesh.rings = 7
	_mesh(s, mesh, Transform3D(Basis.from_scale(size), at), mat)

static func _rod(s: Site, from: Vector3, to: Vector3, start_radius: float, end_radius: float, mat: Material) -> void:
	var shaft := CylinderMesh.new()
	shaft.radial_segments = 8
	shaft.rings = 0
	shaft.height = from.distance_to(to)
	shaft.bottom_radius = start_radius
	shaft.top_radius = end_radius
	var up := from.direction_to(to)
	var right := up.cross(Vector3.FORWARD).normalized()
	_mesh(s, shaft, Transform3D(Basis(right, up, right.cross(up)), (from + to) * 0.5), mat)

static func _mesh(s: Site, mesh: Mesh, pose: Transform3D, mat: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.transform = pose
	node.material_override = mat
	s.root.add_child(node)


# Columns on the back edge leave the two stair landings and long sniper lane open.
static func _orbit_suites(s: Site) -> void:
	var bronze := s.m(Color("714329"), 0.42, 0.55)
	var champagne := s.m(Color("ffbf66"), 0, 0.5, 1.06)
	var wine := s.m(Color("9b2535"), 0, 0.5, 0.82)
	for x in [-87, -74, -56, -43]:
		s.box(x - 1.4, x + 1.4, -76.45, -74.6, 16, 28, bronze)
		s.trim(x - 0.15, x + 0.15, -74.6, -74.5, 16, 28, champagne)
	s.box(-93, -37, -77, -59, 26, 32, bronze)
	for side in [-1, 1]:
		var x: float = -65.0 + side * 16.0
		var height := 131.0 if side < 0 else 104.0
		mass(s, Rect2(x - 11, -76, 22, 16), 32, height, Family.LUXURY, 800 + side)
		mass(s, Rect2(x - 8, -74, 16, 12), height, height + 12, Family.CORPORATE, 610 + side, true)
		var wing := Site.Facade.new(s.root, Vector3(x, 0, -60))
		for edge in [-1, 1]:
			for rib in 3:
				var top := height + rib * 3.0
				wing.panel(edge * (10.8 - rib * 0.61), (top + 31) / 2, 0.44, 0.54, top - 31, 1.1, bronze)
				wing.panel(edge * (10.8 - rib * 0.61), (top + 31) / 2, 1.05, 0.17, top - 31, 0.15, wine if rib == 1 else champagne)
		for level in range(33, int(height), 16):
			wing.panel(0, level, 0.4, 21.6, 0.24, 0.63, champagne)
	s.box(-71, -59, -74, -61, 49, 56, bronze)
	screen(s, Vector3(-65, 48, -58.6), 0, Vector2(33, 29), 0, "ORBIT SUITES", "YOUR DEBT. OUR FUTURE.", 26)
	var lobby := Site.Facade.new(s.root, Vector3(-65, 29, -58.8))
	lobby.sign_text("G O L D E N    O R B I T     /     H O T E L", Vector3.ZERO, 1.8, Color("ffcf84"))
	s.root.set_meta("vice_suites", [Vector3(-69, 0.3, 7), Vector3(-65, 49, -62)])

static func directory(s: Site, origin: Vector3, yaw: float, height: float, key: int) -> void:
	var f := Site.Facade.new(s.root, origin, yaw)
	var steel := s.m(Color("242632"), 0.32, 0.68)
	var names := ["404 RECORDS", "SOMA", "KARAOKE", "SUSHI", "ZERO SLEEP", "VOID COLA", "NIGHT CLINIC"]
	var ink := [Color("ff835b"), Color("8bffd3"), Color("ff89a6"), Color("ffca74")]
	var floors := mini(4, int((height - 5.8) / 2.2))
	for i in floors:
		var y := 6.86 + i * 2.2
		var color: Color = ink[(key + i) % ink.size()]
		f.panel(-3.7, y, 0.22, 5.95, 2.04, 0.48, steel)
		f.panel(-6.46, y, 0.48, 0.22, 1.84, 0.08, s.m(color, 0, 0.5, 0.72))
		f.sign_text("%dF  %s" % [i + 2, names[(key + i) % names.size()]], Vector3(-3.55, y, 0.50), 0.55, color)
		f.panel(1.5, y, 0.24, 3.95, 1.62, 0.55, steel)
		for k in 3:
			f.panel(0.23 + k * 1.27, y, 0.55, 1.14, 1.32, 0.10, s.m(Color("b47546"), 0, 0.5, 0.49) if (key + k + i) % 4 == 0 else steel)
