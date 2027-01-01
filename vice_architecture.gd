extends RefCounted
## Street walls, upper floors and landmarks. Lots are still owned by ViceLife.
const Site := preload("res://arena_site.gd")
const Builder := preload("res://arena_builder.gd")
const DISPLAY := preload("res://vice_display.gdshader")

enum Family { APARTMENTS, ENTERTAINMENT, CORPORATE, UTILITY, HOTEL, ELECTRONICS, CLUB, LUXURY }

const WALLS := [Color("55505a"), Color("4b3943"), Color("25374c"), Color("484950"),
	Color("674755"), Color("354744"), Color("292638"), Color("574638")]
const ACCENTS := [Color("dac3a3"), Color("db806c"), Color("90bacd"), Color("ded2ad"),
	Color("ff81a9"), Color("6ae4bd"), Color("9d76ff"), Color("ffd17f")]

# A podium and offset wings share party walls. All solids stay in the
# reservation, including the taller return on the ends of the boulevard.
static func block(s: Site, lot: Rect2, height: float, family: Family, seed_value: int) -> void:
	var deck := minf(14.5, height * 0.38)
	mass(s, lot, 0, deck, family, seed_value)
	if lot.size.y > 80:
		for i in 6:
			var bay := Rect2(lot.position.x + (i % 3), lot.position.y + i * 20, lot.size.x - 3, 20)
			var h: float = height * [1.65, 0.78, 1.08, 2.25, 1.3, 0.91][i]
			mass(s, bay, deck, h, [Family.CLUB, Family.HOTEL, Family.ENTERTAINMENT, Family.CORPORATE, Family.APARTMENTS, Family.ELECTRONICS][i], seed_value + i, true)
			var east := lot.position.x > 0
			screen(s, Vector3(bay.position.x - 1.1 if east else bay.end.x + 1.1, deck + 7, bay.get_center().y), -PI/2 if east else PI/2, Vector2(16, 12), i%4, ["B-SIDE","REST","REDLINE","SOMA","LAST TRAIN","NEKO"][i], "VICE  /  24H")
		return
	var wing := lot.grow(-0.45)
	var annex := wing
	var cut := wing.size.x * (0.33 if family != Family.HOTEL else 0.46)
	annex.size.x = cut
	wing.size.x -= cut
	if seed_value % 2:
		wing.position.x += cut
	else:
		annex.position.x += wing.size.x
	annex.size.y *= 0.83
	wing.position.y += 0.9
	wing.size.y -= 0.9
	var lower := deck + (height - deck) * (0.42 + 0.11 * (seed_value % 4))
	mass(s, annex, deck, lower, Family.UTILITY if family == Family.CORPORATE else Family.CLUB, seed_value+42)
	mass(s, wing, deck, height, family, seed_value+97, true)
	if family == Family.LUXURY:
		# The eye pedestal rests on the whole west atrium.
		mass(s, annex, lower, height, family, seed_value+43)
	elif height > 65:
		var fin := Rect2(wing.position, Vector2(wing.size.x*0.42, wing.size.y*0.66))
		mass(s, fin, height, height + 17, Family.CORPORATE, seed_value+32)

# World-space glazing stays aligned around corners and through static batching.
const CURTAIN := """
shader_type spatial;
varying vec3 world;
varying vec3 face;
uniform vec3 tint : source_color;
uniform float pitch;
uniform float module;
uniform float phase;
float rnd(vec2 p){return fract(sin(dot(p,vec2(41.31,73.73)))*1431.782);}
uniform float seam_lift = 0.0;           // metres this stands proud of what lies in the same plane (seams.gd)
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face=MODEL_NORMAL_MATRIX*NORMAL;
	VERTEX += NORMAL * (seam_lift / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.0001));
}
void fragment(){
	vec2 p=vec2(abs(face.x)>0.5?world.z:world.x,world.y);
	vec2 grid=p/vec2(module,pitch)+vec2(phase,0.);
	vec2 cell=fract(grid);
	float suite=rnd(floor(grid/vec2(3.,1.)));
	float office=rnd(floor(grid));
	float room=step(0.06,cell.x)*step(0.14,cell.y)*step(cell.y,0.91)*(1.-step(0.5,abs(face.y)));
	float blinds=step(0.65,office)*step(0.39+office*0.38,cell.y);
	float lamp=step(0.79,suite)*step(0.19,office);
	float slat=0.75+0.25*step(0.27,fract(p.y*6.));
	vec3 hue=mix(vec3(1.,0.61,0.32),vec3(0.45,0.8,1.),step(0.51,suite-0.29));
	float band=0.34+0.66*smoothstep(0.2,0.83,cell.y);
	vec3 glass=tint*(0.29+0.25*office+0.16*sin(p.x*0.21+world.y*0.09));
	ALBEDO=mix(tint*0.24,glass,room);
	EMISSION=room*(glass*0.27+hue*lamp*band*(1.-0.76*blinds)*slat*(0.28+0.51*office));
	ROUGHNESS=0.65-room*0.41;
	METALLIC=0.36;
}
"""
static func glazing(s: Site, mesh: MeshInstance3D, family: int) -> void:
	var key := "vice_glass_%d" % family
	if not s.root.has_meta(key):
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = CURTAIN
		mat.set_shader_parameter("pitch", [3.1,3.7,4.5,5.7,3.3,3.5,4.0,3.9][family])
		mat.set_shader_parameter("module", [1.3,1.6,1.8,3.2,1.1,2.0,2.5,1.5][family])
		mat.set_shader_parameter("phase", float(family)*3.3)
		mat.set_shader_parameter("tint", WALLS[family].lightened(0.17))
		s.root.set_meta(key,mat)
	mesh.material_override = s.root.get_meta(key)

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
	var curtain := family in [Family.LUXURY, Family.CLUB, Family.CORPORATE, Family.ELECTRONICS, Family.HOTEL]
	if curtain:
		glazing(s, body.get_child(0), family)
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
		if curtain:
			var rise := top - bottom
			var strip := s.m(ACCENTS[family],0,0.4,0.83)
			var spacing := 3.1 if corporate else 5.4
			var count := maxi(1,roundi(width/spacing))
			for i in count+1:
				var x := width*(float(i)/count - 0.5)
				var outer := i == 0 or i == count
				f.panel(x,rise/2,0.27,0.42 if outer else 0.17,rise,0.65,edge)
				if outer and (family == Family.LUXURY or family == Family.HOTEL):
					f.panel(x,rise/2,0.63,0.12,rise,0.08,strip)
			for k in range(1,ceili(rise/8)):
				var y := 8.0*k
				f.panel(0,y,0.31,width,0.56,0.79,frame)
				if family == Family.CLUB or family == Family.ELECTRONICS:
					f.panel(0,y-0.2,0.74,width*0.91,0.1,0.08,strip)
			if corporate or family == Family.CLUB:
				var spans := maxi(1,roundi(rise/16))
				var dh := rise/spans
				for k in spans:
					f.panel(0,(k+0.5)*dh,0.75,sqrt(width*width+dh*dh),0.46,0.49,edge,atan2(dh,width)*(1 if k%2 else -1))
			continue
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
	if roof and minf(lot.size.x,lot.size.y) >= 8.0:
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
	_entertainment(s)
	_orbit_suites(s)
	_kaiju(s)
	_media_walls(s)
	skyline_dressing(s)
	street_wear(s)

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
	if s.root.has_meta("vice_cabaret_count"):
		_ambience(s, Vector3(27, 3, -34), [52.0, 78.0, 105.0], true, 23.0)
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
	# An enormous corporate surveillance eye is mounted to the casino atrium.
	# Its structural cradle is part of the building, and its face is visible
	# from the strip and the elevated approaches.
	var base := Vector3(-129, 54, -30)
	var steel := s.m(Color("353a40"), 0.62, 0.48)
	var bronze := s.m(Color("85613d"), 0.55, 0.46)
	var black := s.m(Color("111820"), 0.30, 0.60)
	var gold := s.m(Color("e4ab56"), 0.10, 0.48, 0.8)
	var cyan := s.m(Color("8ee2d1"), 0.05, 0.42, 1.2)
	for side: float in [-1,1]:
		var foot := Vector3(-134 + side*9,50,-32)
		var tip := Vector3(-131 + side*9,57,-25-side*4)
		_rod(s,foot,tip,2.1,1.36,bronze)
		_rod(s,foot+Vector3(0,0,2),tip+Vector3(0,0,2),0.24,0.18,gold)
	var first := s.root.get_child_count()
	var front := Site.Facade.new(s.root, base + Vector3(0, 14, 8))
	# A tapered mechanical cradle with a substantial mounting and maintenance decks.
	front.panel(0, -12.8, -1.5, 24, 2.1, 9, steel)
	front.panel(0, -10.9, -1.0, 20, 0.5, 7.5, bronze)
	for side: float in [-1.0, 1.0]:
		front.panel(side * 11.5, -6.5, -0.4, 2.6, 12.5, 5.0, steel, side * 0.23)
		front.panel(side * 12.8, 0.0, 0.0, 1.3, 8.5, 2.5, bronze, side * 0.42)
		front.panel(side * 12.9, -2.0, 1.45, 0.32, 5.8, 0.25, gold, side * 0.42)
		front.panel(side * 8.0, -9.8, 4.4, 7.2, 0.25, 2.0, steel)
		for k in 4:
			front.panel(side * (5.0 + k * 1.8), -9.1, 5.35, 0.12, 1.4, 0.15, bronze)
	# Concentric rings are genuine meshes, giving the sign a recognizable eye silhouette.
	for spec in [[11.8, 1.15, steel], [9.8, 0.30, gold], [6.7, 0.38, bronze], [4.4, 0.22, cyan]]:
		var ring := TorusMesh.new()
		ring.outer_radius = spec[0]
		ring.inner_radius = spec[0] - spec[1]
		ring.rings = 48
		ring.ring_segments = 12
		_mesh(s, ring, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), base + Vector3(0, 14, 9.0)), spec[2])
	front.panel(0, 0, 0.3, 16.5, 10.0, 0.45, black)
	for i in 40:
		var a := TAU*i/40
		front.panel(5.5*cos(a),5.5*sin(a),0.96,1.44,0.21,0.2,gold if i%5==0 else bronze,a)
	_ellipsoid(s,base+Vector3(0,14,9),Vector3(2.4,7.6,1.8),cyan)
	front.panel(0, -7.2, 0.6, 16.5, 1.3, 0.8, steel)
	front.sign_text("ORBIT  /  WE SEE TOMORROW", Vector3(0, -7.18, 1.06), 0.54, Color("ffd89a"))
	for side: float in [-1.0, 1.0]:
		for ray in 4:
			front.panel(side * (14.2 + ray * 1.15), 0, 0.20, 0.34, 12.0 - ray * 2.2, 0.55, bronze)
	# Turn the face down toward the crossing and east along the strip.
	var pivot := base + Vector3(0, 14, 8)
	var aim := Basis(Vector3.UP, 0.70) * Basis(Vector3.RIGHT, 0.64)
	for i in range(first, s.root.get_child_count()):
		var part := s.root.get_child(i) as Node3D
		if part != null:
			part.transform = Transform3D(aim * part.basis, pivot + aim * (part.position - pivot))
	Site.Builder.add_arena_fill(s.root, base + Vector3(0, 15, 18), Color("84d8c8"), 30.0)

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

# The club is a folded metal sound baffle. The casino fans outward in
# champagne terraces. Both sit outside the open roof lanes and door heads.
static func _entertainment(s: Site) -> void:
	var ink := s.m(Color("111121"),0.24,0.65)
	var gold := s.m(Color("bc7043"),0.41,0.43)
	var champagne := s.m(Color("ffb961"),0,0.5,1.23)
	var violet := s.m(Color("9662ff"),0,0.5,1.07)
	var steel := s.m(Color("273144"),0.41,0.36)
	for club in [false,true]:
		var pos := Vector3(70,0,22) if club else Vector3(-65,0,-19)
		var face := Site.Facade.new(s.root,pos,PI if club else 0.0)
		var light := violet if club else champagne
		for side: float in [-1,1]:
			var x := side*25.5
			face.panel(x,10.3,0.52,19.7,12.4,1.16,ink)
			if club:
				for i in 11:
					var dx := side*(16+i*1.78)
					var rise := 12.0+5.8*sin(i*0.55+0.3)
					face.panel(dx,5+rise/2,1.45,1.39,rise,1.6,steel,-side*0.19)
					face.panel(dx,5+rise/2,2.28,0.18,rise,0.11,light,-side*0.19)
				screen(s,face.frame*Vector3(x,10,2.6),PI,Vector2(14,9),1 if side>0 else 3,"SUB BASS" if side>0 else "VOID COLA","02:30   /   LIVE",16)
			else:
				for tier in 5:
					face.panel(x,6+tier*2.27,1+tier*0.33,19.2,1.86,1.52,gold)
					face.panel(x,5.17+tier*2.27,1.8+tier*0.33,19.3,0.17,0.2,light)
				for i in 9:
					var dx := side*(17.5+i*2)
					var h := 10+9*sin(i*PI/8)
					face.panel(dx,4.5+h/2,3.27,0.8,h,0.93,ink)
					face.panel(dx,4.5+h/2,3.77,0.23,h,0.09,light)
				screen(s,face.frame*Vector3(x,10.5,4.1),0,Vector2(14,8),0 if side<0 else 3,"MIDAS" if side<0 else "ROSE VIP","SKY LOUNGE   /   88F",19)
		for k in 3:
			face.panel(0,14.9+k*0.46,0.68,32-k*2,0.35,1.48,ink)
			face.panel(0,14.87+k*0.46,1.45,32-k*2,0.095,0.1,light)
	# Deep strip frontage along the sides of the electronics exchange and eye.
	for side: float in [-1,1]:
		var f := Site.Facade.new(s.root,Vector3(134*side,0,-25))
		if side < 0:
			arcade(s,f,4,false)
		else:
			arcade(s,Site.Facade.new(s.root,Vector3(150,0,-42),PI/2),4,true)
	# Wrap a media drum around the electronics exchange's upper floors.
	for i in 9:
		var a := (i-4)*0.20
		var f := Site.Facade.new(s.root,Vector3(134,0,-42)+Vector3(sin(a),0,cos(a))*18.8,a)
		f.panel(0,41,0,3.86,13,4.8,steel)
		for y in [35,46.8]:
			f.panel(0,y,2.5,4.3,0.22,0.31,violet)
		f.sign_text("PHOSPHOR+"[i],Vector3(0,41,2.5),3.8,Color("6dfbe2"))

static func arcade(s: Site, f: Site.Facade, bays: int, east: bool) -> void:
	var wood := s.m(Color("45262a"),0.12,0.77)
	var iron := s.m(Color("1c1b27"),0.45,0.67)
	var shop := s.m(Color("6c3834") if not east else Color("214946"),0,0.6,0.32)
	var light := s.m(Color("ffaf62") if not east else Color("8bead6"),0,0.5,1.08)
	for i in bays:
		var x := (i-0.5*(bays-1))*7
		var y := 4.1+0.41*(i%2)
		f.panel(x,2.1,0.52,6.94,4.2,0.76,iron)
		f.panel(x,1.95,0.96,6.35,2.91,0.09,shop)
		for j in 9:
			f.panel(x-3+j*0.75,1.98,1.07,0.086,3.3,0.16,wood)
		for j in 3:
			f.panel(x-0.8,0.85+j*0.81,1.22,4.35,0.08,0.52,iron)
			for n in 6:
				f.panel(x-2.63+n*0.72,1.12+j*0.81,1.22,0.45,0.44,0.32,light if (n+i+j)%5==0 else wood)
		f.panel(x,y,1.5,6.99,0.26,3,wood if i%2 else iron)
		f.panel(x,y-0.15,2.8,6.8,0.08,0.09,light)
		f.panel(x,y+0.58,2.86,6.95,1.18,0.31,iron)
		var title: String = ["RE:BOOT","CRT LAB","PAWN 24","NIGHT CLINIC"][i] if east else ["YAKITORI","RICE CLUB","OLD PORT","KARAOKE"][i]
		f.sign_text(title,Vector3(x,y+0.58,3.05),0.62,Color("8efbea") if east else Color("ffc28c"))
		for end: float in [-1,1]:
			f.panel(x+end*3.3,y*0.5,1.15,0.32,y,0.6,wood)
			f.panel(x+end*3.3,y-0.46,1.86,0.16,0.23,2.2,iron)


# ---------------------------------------------------------------- reboot pass
# Two tower-height media walls that turn the boulevard into a canyon of light.
static func _media_walls(s: Site) -> void:
	screen(s, Vector3(199.35, 27, 4), -PI * 0.5, Vector2(36, 24), 2, "ORBIT", "THE CITY RUNS ON CREDIT", 41)
	screen(s, Vector3(-199.35, 24, -6), PI * 0.5, Vector2(34, 22), 0, "GOLDEN ORBIT", "WIN BACK YOUR NIGHT", 38)
	# Crowd the frame: stacked storefront bands and a ticker under each wall.
	for side: float in [-1.0, 1.0]:
		var x: float = 199.3 if side < 0 else -199.3
		var yaw: float = -PI * 0.5 if side < 0 else PI * 0.5
		var f := Site.Facade.new(s.root, Vector3(x, 0, 4 + side * 22))
		var band := s.m(Color("26233a"), 0.2, 0.7)
		for tier in 3:
			f.panel(0, 3.4 + tier * 3.1, 0.24, 30, 2.5, 0.3, band)
			f.panel(0, 4.5 + tier * 3.1, 0.42, 28.4, 0.34, 0.14, s.m([Color("ff7c2e"), Color("59ffcc"), Color("fb5f91")][tier], 0, 0.5, 0.9))
			for bay in 7:
				f.panel(-12.6 + bay * 4.2, 3.4 + tier * 3.1, 0.44, 3.1, 1.7, 0.12, s.m(Color("ffdf9b"), 0, 0.5, 0.55) if (bay + tier) % 3 == 0 else s.m(Color("2c2940"), 0.1, 0.6))
		f.sign_text("CREDIT RATES DROP AT DAWN   ///   THE ORBIT SEES YOU   ///   SLEEP IS A LOAN", Vector3(0, 0.6, 0.5), 0.52, Color("ffd27f"))

# Silhouette variety for the skyline: beacons, spires, sky bridges, cranes
# and giant rooftop billboards on the towers Life registers in meta.
static func skyline_dressing(s: Site) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 93274
	var steel := s.m(Color("3a4048"), 0.55, 0.5)
	var rust := s.m(Color("6d4a33"), 0.5, 0.6)
	var beacon := s.m(Color("ff3b30"), 0, 0.4, 2.4)
	# The two atrium towers get crowns and aircraft beacons of their own.
	for crown in [[-81.0, 131.0], [-49.0, 104.0]]:
		var top: float = crown[1]
		var x: float = crown[0]
		s.trim(x - 5.2, x + 5.2, -81.2, -70.8, top, top + 1.6, steel)
		s.trim(x - 3.6, x + 3.6, -79.6, -72.4, top + 1.6, top + 4.2, rust)
		s.trim(x - 0.5, x + 0.5, -76.4, -75.6, top + 4.2, top + 12.0, steel)
		s.trim(x - 0.8, x + 0.8, -76.7, -75.3, top + 12.0, top + 12.6, beacon)
		s.trim(x - 0.14, x + 0.14, -76.04, -75.96, top + 12.6, top + 19.0, steel)
		s.trim(x - 0.5, x + 0.5, -76.4, -75.6, top + 19.0, top + 19.4, beacon)
	if not s.root.has_meta("vice_ring_towers"):
		return
	var ring: Array = s.root.get_meta("vice_ring_towers")
	var tallest: Array = []
	for entry in ring:
		tallest.append(entry)
	tallest.sort_custom(func(a, b): return a["h"] > b["h"])
	# Spires and twin masts on the six tallest, tickers and beacons on the rest.
	for i in mini(6, tallest.size()):
		var t: Dictionary = tallest[i]
		var c: Vector2 = t["p"]
		var w: float = t["w"]
		var h: float = t["h"]
		s.trim(c.x - 1.1, c.x + 1.1, c.y - 1.1, c.y + 1.1, h, h + rng.randf_range(9.0, 17.0), steel)
		s.trim(c.x - 0.24, c.x + 0.24, c.y - 0.24, c.y + 0.24, h + 8.0, h + rng.randf_range(22.0, 34.0), steel)
		s.trim(c.x - 0.7, c.x + 0.7, c.y - 0.7, c.y + 0.7, h + 6.0, h + 6.6, beacon)
		if i % 2 == 0:
			for side: float in [-1.0, 1.0]:
				var mx: float = c.x + side * w * 0.55
				s.trim(mx - 0.16, mx + 0.16, c.y - 0.16, c.y + 0.16, h, h + rng.randf_range(11.0, 20.0), rust)
				s.trim(mx - 0.4, mx + 0.4, c.y - 0.4, c.y + 0.4, h + 5.0, h + 5.5, beacon)
	for i in ring.size():
		var t: Dictionary = ring[i]
		if i % 4 == 1:
			var c: Vector2 = t["p"]
			var h: float = t["h"]
			var ticker := s.m([Color("59ffcc"), Color("ff7c2e"), Color("fb5f91")][i % 3], 0, 0.4, 1.3)
			s.trim(c.x - t["w"], c.x + t["w"], c.y - t["w"] - 0.4, c.y - t["w"] - 0.1, h * 0.82, h * 0.82 + 1.5, ticker)
	# Sky bridges join neighbouring inner-ring towers into a real skyline.
	var glass := s.m(Color("141d2c"), 0.4, 0.3)
	var glow := s.m(Color("ffd89a"), 0, 0.4, 1.0)
	for k in 3:
		var a: Dictionary = ring[(k * 8 + 2) % ring.size()]
		var b: Dictionary = ring[(k * 8 + 3) % ring.size()]
		var pa: Vector2 = a["p"]
		var pb: Vector2 = b["p"]
		var span: float = pa.distance_to(pb)
		if span < 8.0 or span > 150.0:
			continue
		var y: float = minf(a["h"], b["h"]) * 0.58
		var mid: Vector2 = (pa + pb) * 0.5
		var tube := Builder.add_detail(s.root, "SkyBridge", Vector3(mid.x, y, mid.y), Vector3(span, 3.4, 4.2), glass)
		tube.rotation.y = atan2(pb.x - pa.x, pb.y - pa.y) - PI * 0.5
		var floor := Builder.add_detail(tube, "WalkGlow", Vector3(0, -1.55, 0), Vector3(span * 0.9, 0.16, 3.4), glow)
		floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Construction cranes over two outer-borough roofs.
	var outer: Array = s.root.get_meta("vice_outer_towers", [])
	if not outer.is_empty():
		for k in 2:
			if k * 9 >= outer.size():
				break
			var t: Dictionary = outer[k * 9]
			var c: Vector2 = t["at"]
			var h: float = t["top"]
			s.trim(c.x - 1.0, c.x + 1.0, c.y - 1.0, c.y + 1.0, h, h + 26.0, rust)
			for zig in 6:
				s.trim(c.x - 1.4 + zig * 0.4, c.x - 1.0 + zig * 0.4, c.y - 1.0, c.y + 1.0, h + zig * 4.0, h + zig * 4.0 + 4.0, steel)
			var jib := Builder.add_detail(s.root, "CraneJib", Vector3(c.x + 14.0, h + 26.0, c.y), Vector3(34.0, 1.4, 1.4), rust)
			var counter := Builder.add_detail(s.root, "CraneCounter", Vector3(c.x - 9.0, h + 26.0, c.y), Vector3(10.0, 2.0, 2.0), steel)
			jib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			counter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			s.trim(c.x + 30.0, c.x + 30.4, c.y - 0.2, c.y + 0.2, h + 15.0, h + 26.0, steel)
			s.trim(c.x + 29.7, c.x + 30.7, c.y - 0.7, c.y + 0.7, h + 14.0, h + 15.0, beacon)
	# Three enormous rooftop billboards aimed back at the district.
	var ads := [["ORBIT", "WE SEE TOMORROW", 0], ["SOMA", "HAPPINESS IS A SUBSCRIPTION", 1], ["NEKO-NET", "YOUR PRIVACY HAS EXPIRED", 2]]
	for k in 3:
		if k * 13 + 4 >= outer.size():
			break
		var t: Dictionary = outer[k * 13 + 4]
		var c: Vector2 = t["at"]
		var h: float = t["top"]
		var toward := Vector2(-signf(c.x), 0) if absf(c.x) > absf(c.y) else Vector2(0, -signf(c.y))
		var yaw: float = atan2(toward.x, toward.y)
		screen(s, Vector3(c.x, h * 0.72, c.y) + Vector3(toward.x, 0, toward.y) * (t["w"] + 1.2), yaw,
			Vector2(30.0, 19.0), ads[k][2], ads[k][0], ads[k][1], 0.0)

const GRAFFITI := "
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 ink : source_color = vec4(1.0);
uniform float seed_value = 1.0;
uniform float slant = 1.0;
float hash(vec2 p){ return fract(sin(dot(p + seed_value, vec2(127.1, 311.7))) * 43758.5453); }
void fragment(){
	vec2 uv = UV;
	float band = 0.0;
	for (int k = 0; k < 3; k++) {
		float fk = float(k);
		float y = 0.5 + slant * (0.16 * sin(uv.x * (7.0 + fk * 2.6) + fk * 2.1 + seed_value) + (hash(vec2(fk, 3.0)) - 0.5) * 0.12);
		float wgt = 0.035 + 0.03 * hash(vec2(fk, 7.0));
		band += 1.0 - smoothstep(0.0, wgt, abs(uv.y - y));
	}
	band *= 0.55 + 0.45 * step(0.25, hash(floor(uv * vec2(30.0, 12.0)) + seed_value));
	float drips = (1.0 - smoothstep(0.0, 0.2, uv.y)) * step(0.72, hash(floor(uv * vec2(14.0, 3.0)) + seed_value * 2.0));
	float spray = step(0.9, hash(floor(uv * 46.0) + seed_value));
	float alpha = clamp(band * 0.92 + drips * 0.5 + spray * 0.4, 0.0, 1.0);
	ALBEDO = ink.rgb;
	ALPHA = alpha * 0.88;
}
"
# One spray tag on a wall. `at` sits a hand-width off the surface; yaw faces out.
static func tag(s: Site, at: Vector3, yaw: float, size: Vector2, color: Color, seed_value: int, slant := 1.0) -> void:
	spray(s.root, at, yaw, size, color, seed_value, slant)

static func spray(parent: Node3D, at: Vector3, yaw: float, size: Vector2, color: Color, seed_value: int, slant := 1.0) -> void:
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	mesh.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = GRAFFITI
	mat.set_shader_parameter("ink", color)
	mat.set_shader_parameter("seed_value", float(seed_value % 97) * 1.7)
	mat.set_shader_parameter("slant", slant)
	mesh.material_override = mat
	mesh.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)

# Layered paint attached in local coordinates, including on moving stock.
static func throw_up(parent: Node3D, at: Vector3, yaw: float, width: float, index: int) -> void:
	# Every third is one of the writers whose names turn up all over the city.
	if index % 3 == 1:
		preload("res://graffiti.gd").spray(parent, preload("res://graffiti.gd").piece(index), at, Basis(Vector3.UP, yaw).z, Vector2(width, width * (0.5 if width > 5.0 else 0.27)), Vector3.UP, 0.3)
		return
	var words := ["RUST","FANG","STATIC","BITE","NITE","GHOST","NOISE","SOUR","RENT","VOID","LOST","RAZE"]
	var inks := [Color("ff5856"), Color("52e4ca"), Color("ffbb42"), Color("dd61ed"), Color("9cc93f")]
	var frame := Transform3D(Basis(Vector3.UP,yaw),at)
	var ink: Color = inks[index % inks.size()]
	spray(parent,at,yaw,Vector2(width,width*0.39),ink,index*11)
	var word: String = words[index % words.size()]
	var scale := width / (word.length()+1)
	frame.basis *= Basis(Vector3.BACK, sin(1.7*index)*0.082)
	for n in word.length():
		var offset := Vector3((n-(word.length()-1)*0.5)*scale*0.77,scale*0.08*sin(n*3.7+index),0.014+0.004*n)
		for layer in 2:
			var glyph := Label3D.new()
			glyph.set_meta("painted", true)
			glyph.text = word[n]
			glyph.font_size = 96
			glyph.pixel_size = scale / 90.0
			glyph.outline_size = 23 if layer==0 else 10
			glyph.outline_modulate = Color("110f20") if layer==0 else ink.darkened(0.21)
			glyph.modulate = ink.lightened(0.61)
			glyph.double_sided = false
			var tilt := Basis(Vector3.BACK, 0.19*sin(index+n*2.17))
			tilt.y.x += 0.21
			glyph.transform = frame*Transform3D(tilt,offset+Vector3(0.035,-0.08,0)*scale*(1-layer)+Vector3.BACK*0.002*layer)
			glyph.visibility_range_end = 96
			parent.add_child(glyph)

# Grime, tags, posters, a shrine, a condemned front: the district used by weather.
static func street_wear(s: Site) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1027043
	var stain := StandardMaterial3D.new()
	stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stain.albedo_color = Color(0.05, 0.045, 0.07, 0.34)
	var rust_run := StandardMaterial3D.new()
	rust_run.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rust_run.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rust_run.albedo_color = Color(0.23, 0.12, 0.07, 0.3)
	# Rain streaks down the big walls.
	for wall in [[Vector3(199.83, 12, -30), -PI * 0.5], [Vector3(199.83, 12, 38), -PI * 0.5],
			[Vector3(-199.83, 10, -34), PI * 0.5], [Vector3(-199.83, 10, 30), PI * 0.5]]:
		for i in 5:
			var x: float = wall[0].z + i * 5.1
			var h := rng.randf_range(5.0, 11.0)
			var mesh := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(rng.randf_range(0.7, 1.6), h)
			mesh.mesh = quad
			mesh.material_override = rust_run if i % 3 == 0 else stain
			mesh.transform = Transform3D(Basis(Vector3.UP, wall[1]), Vector3(wall[0].x, h * 0.5 + 3.0, x))
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			s.root.add_child(mesh)
	# Tags on the boulevard walls and around the media-wall frames.
	var inks := [Color("ff5f8e"), Color("5ff0ff"), Color("ffe25f"), Color("9dff5f"), Color("c99bff")]
	var spots := [
		[Vector3(-224.6, 3.4, -42), PI * 0.5, Vector2(5.2, 2.4)],
		[Vector3(-224.6, 2.8, 14), PI * 0.5, Vector2(3.6, 1.8)],
		[Vector3(-224.6, 4.0, 46), PI * 0.5, Vector2(6.0, 2.6)],
		[Vector3(199.5, 3.2, -46), -PI * 0.5, Vector2(4.4, 2.2)],
		[Vector3(199.5, 3.6, 52), -PI * 0.5, Vector2(5.6, 2.4)],
		[Vector3(-97.6, 5.4, -18.5), 0.0, Vector2(3.8, 1.9)],
	]
	for i in spots.size():
		var spot: Array = spots[i]
		tag(s, spot[0], spot[1], spot[2], inks[i % inks.size()], 31 + i * 13, 1.0 if i % 2 == 0 else -1.0)
	# MISSING board beside the Orbit Street stair.
	var board := Site.Facade.new(s.root, Vector3(-96.2, 0, 8.6), -PI * 0.5)
	var paper := s.m(Color("b8ad98"), 0.0, 0.9)
	var cork := s.m(Color("4a3826"), 0.05, 0.85)
	var post := s.m(Color("2c2c33"), 0.4, 0.6)
	board.panel(0, 1.62, 0.08, 3.4, 2.3, 0.14, cork)
	for row in 2:
		for col in 3:
			board.panel(-1.05 + col * 1.05, 1.15 + row * 0.98, 0.2, 0.86, 0.82, 0.06, paper)
			board.sign_text("MISSING\nSINCE THE\nBLACKOUT", Vector3(-1.05 + col * 1.05, 1.15 + row * 0.98, 0.26), 0.085, Color("40342a"))
	for px in [-1.5, 1.5]:
		board.panel(px, 0.8, 0.02, 0.12, 1.6, 0.12, post)
	board.sign_text("HAVE YOU SEEN THEM?", Vector3(0, 2.62, 0.2), 0.17, Color("ffd9a0"))
	tag(s, Vector3(-96.05, 1.2, 9.7), -PI * 0.5, Vector2(2.4, 1.2), Color("ff5f8e"), 77, -1.0)
	# A street shrine against the west wall: candles, cranes, a photograph.
	var shrine := Site.Facade.new(s.root, Vector3(-224.55, 0, 26), PI * 0.5)
	var marble := s.m(Color("5c5650"), 0.1, 0.6)
	shrine.panel(0, 0.42, 0.3, 1.9, 0.84, 0.7, marble)
	shrine.panel(0, 0.95, 0.3, 1.7, 0.1, 0.62, s.m(Color("3a342e"), 0.1, 0.7))
	for candle in 5:
		shrine.panel(-0.7 + candle * 0.35, 1.06, 0.24 + (candle % 2) * 0.16, 0.09, 0.14, 0.09, s.m(Color("fff3cf"), 0, 0.4, 2.2))
	for crane in 6:
		shrine.panel(-0.75 + crane * 0.3, 1.24 + (crane % 3) * 0.1, 0.36, 0.16, 0.02, 0.09,
			s.m([Color("ff8fae"), Color("8fd8ff"), Color("ffe28f")][crane % 3], 0, 0.8), crane * 0.7)
	shrine.panel(0, 1.42, 0.18, 0.5, 0.38, 0.04, s.m(Color("201d22"), 0.1, 0.5))
	shrine.sign_text("MIDNIGHT  /  ALWAYS", Vector3(0, 1.72, 0.2), 0.14, Color("ffcf9b"))
	# Condemned frontage: plywood, tape, an Orbit closure order.
	var dead := Site.Facade.new(s.root, Vector3(-224.55, 0, -30), PI * 0.5)
	var ply := s.m(Color("6e5433"), 0.05, 0.9)
	var tape := s.m(Color("ffd23c"), 0, 0.6, 0.5)
	dead.panel(0, 1.7, 0.1, 7.2, 3.4, 0.18, s.m(Color("12101a"), 0.2, 0.7))
	for panel_x in [-1.85, 0.0, 1.85]:
		dead.panel(panel_x, 1.7, 0.24, 1.75, 3.2, 0.1, ply)
		dead.panel(panel_x, 1.7, 0.32, 2.5, 0.24, 0.08, ply, 0.62)
		dead.panel(panel_x, 1.7, 0.32, 2.5, 0.24, 0.08, ply, -0.62)
	for strip_y in [0.6, 2.6]:
		dead.panel(0, strip_y, 0.4, 7.0, 0.22, 0.05, tape)
	dead.sign_text("CLOSED BY ORDER OF ORBIT  /  FILE 88-C", Vector3(0, 3.65, 0.2), 0.24, Color("ff9d6b"))
	dead.sign_text("WE JUST WANTED TO KEEP THE LIGHTS ON", Vector3(0, 0.42, 0.42), 0.19, Color("d8c9b8"))
	tag(s, Vector3(-224.4, 2.2, -26.2), PI * 0.5, Vector2(3.2, 1.6), Color("5ff0ff"), 41)
	# Protest posters under the eye, facing the crossing.
	var protest := Site.Facade.new(s.root, Vector3(-26.5, 0, -13.75), 0.0)
	var stock := s.m(Color("e8ddc4"), 0.0, 0.9)
	for i in 4:
		protest.panel(-2.4 + i * 1.6, 2.3, 0.1, 1.28, 1.8, 0.06, stock)
		protest.panel(-2.4 + i * 1.6, 2.72, 0.16, 0.7, 0.7, 0.04, s.m(Color("2a2438"), 0, 0.6))
		protest.panel(-2.4 + i * 1.6, 2.72, 0.2, 0.16, 0.7, 0.05, s.m(Color("8ee2d1"), 0, 0.4, 1.6))
		protest.sign_text("THE EYE\nIS NOT\nA NEIGHBOR", Vector3(-2.4 + i * 1.6, 1.9, 0.2), 0.14, Color("332a2a"))
	protest.sign_text("ORBIT WATCHES  /  WE COUNT BACK", Vector3(0, 3.5, 0.14), 0.2, Color("ffb45f"))
