extends RefCounted
# VICE METRO: a third layer under the sewers. Two stations, each a street stair down to a ticket
# hall beside the sewers (with a door through to them), a second stair to the platform at -16 m,
# and a shuttle train between the two. The sewer floor above is the metro's roof.

const Site := preload("res://arena_site.gd")
const Art := preload("res://vice_architecture.gd")
const Transit := preload("res://transit.gd")
const Builder := preload("res://arena_builder.gd")

const PLATFORM := -16.0
const BED := -17.0
const HALL := -8.0
const TRACK_Z := -13.6
const NAMES := ["ORBIT STREET", "HARBOUR GATE"]
const EXITS := ["CASINO STRIP / LANTERN ROW", "PHOSPHOR ELECTRONICS / AFTERLIFE"]
const PALETTE := [Color("ee9f59"), Color("68e0d2")]
# Street holes (stair down to the ticket hall) and holes in the hall floor (stair to the platform).
const ENTRANCES := [Rect2(-118, 10, 20, 4), Rect2(98, 10, 20, 4)]
const DOWNS := [Rect2(-110, -6, 20, 4), Rect2(90, -6, 20, 4)]
# What the ticket halls and their doors to the sewers need hollowed out at -8 m.
const HALLS := [Rect2(-120, -6, 34, 22), Rect2(86, -6, 34, 22), Rect2(-87, 2, 8, 8), Rect2(79, 2, 8, 8)]

static func build(s) -> void:
	var tile: StandardMaterial3D = s.m(Color(0.2, 0.22, 0.24), 0.1, 0.4)
	var dark: StandardMaterial3D = s.m(Color(0.08, 0.08, 0.1), 0.2, 0.8)
	var steel: StandardMaterial3D = s.m(Color("363943"), 0.43, 0.52)
	var white: StandardMaterial3D = s.m(Color(0.9, 0.95, 1.0), 0.0, 0.4, 2.0)
	var yellow: StandardMaterial3D = s.m(Color(1.0, 0.75, 0.1), 0.0, 0.4, 1.2)
	var red: StandardMaterial3D = s.m(Color(1.0, 0.15, 0.2), 0.0, 0.4, 2.0)
	var cyan: StandardMaterial3D = s.m(Color(0.1, 0.85, 1.0), 0.0, 0.4, 1.8)
	# The running tunnel.
	s.box(-172, 172, -16.8, -10.4, BED - 1.0, BED, dark)
	s.box(-172, 172, -17.4, -16.8, BED, -10.0, dark)
	for x in [-172.0, 171.4]:
		s.box(x, x + 0.6, -16.8, -10.4, BED, -10.0, dark)
	for span in [[-172.0, -125.0], [-75.0, 75.0], [125.0, 172.0]]:
		s.box(span[0], span[1], -10.4, -9.8, BED, -10.0, dark)
	for rail in [-15.0, -12.2]:
		s.trim(-171, 171, rail - 0.1, rail + 0.1, BED, BED + 0.16, steel)
	for x in range(-168, 170, 12):
		s.trim(x - 0.3, x + 0.3, -15.6, -11.6, BED, BED + 0.08, dark)
		s.trim(x - 0.2, x + 0.2, -16.8, -16.7, -12.4, -12.0, red if x % 48 == 0 else white)
	# Graffiti runs uninterrupted behind the platforms. Keep the boards above
	# the paint and stay inside the narrow clearance to the moving car.
	for i in 31:
		var x := -120.0+i*8
		Art.throw_up(s.root,Vector3(x,-14.92,-16.57),0,5.8+sin(i),i)
		if absf(x)<71:
			Art.throw_up(s.root,Vector3(x,-14.43,-10.48),PI,6.4,i+5)
			for z in [-16.63,-10.56]:
				s.trim(x-3.99,x+3.99,z-0.058,z+0.058,-11.84,-11.72,steel)
				s.trim(x-2.6,x+1.0,z-0.06,z+0.06,-12.31,-12.19,white if i%3 else red)
				s.trim(x+3.7,x+3.91,z-0.09,z+0.09,-12.11,-10.0,steel)
	for x in range(-115,116,1):
		s.trim(x-0.12,x+0.12,-15.72,-11.48,BED,BED+0.09,steel)
	for i in 2:
		var tile_band: StandardMaterial3D = s.m(Color("82694b") if i == 0 else Color("326d68"), 0.16, 0.57)
		var side := -1.0 if i == 0 else 1.0
		var name_: String = NAMES[i]
		var x0 := -125.0 if i == 0 else 75.0
		var x1 := x0 + 50.0
		var mid := (x0 + x1) * 0.5
		# Platform, its walls and its furniture. The edge is where the train's doors are.
		s.box(x0, x1, -10.4, 2.0, BED - 1.0, PLATFORM, tile)
		s.box(x0, x1, 2.0, 2.6, PLATFORM, -10.0, tile)
		s.box(x0 - 0.6, x0, -10.4, 2.6, BED, -10.0, tile)
		s.box(x1, x1 + 0.6, -10.4, 2.6, BED, -10.0, tile)
		s.trim(x0, x1, -10.4, -10.0, PLATFORM, PLATFORM + 0.02, yellow)
		_platform_address(s, i, mid, steel, dark)
		var enamel: StandardMaterial3D = s.m(PALETTE[i].darkened(0.52),0.25,0.55)
		var line: StandardMaterial3D = s.m(PALETTE[i],0,0.5,0.5)
		for j in 10:
			var x := x0+2.5+j*5
			s.trim(x-2.46,x+2.46,-16.8,-16.69,-16.2,-10.1,enamel)
			s.trim(x-2.45,x+2.45,-16.67,-16.62,-13.5,-13.31,line)
			if j%3==1:
				_sign(s,name_,Vector3(x,-12.6,-16.58),0,PALETTE[i],0.58)
			# Suspended baffles flanking the open stair slot.
			for pz in [-9.3,-7.6,0.4]:
				s.trim(x-2.45,x+2.45,pz,pz+0.6,-10.49,-10.11,enamel)
				s.trim(x-2.23,x+2.23,pz,pz+0.09,-10.56,-10.48,line)
			s.trim(x-0.14,x+0.14,-10,-6.3,-10.82,-10.22,steel)
			s.trim(x-0.14,x+0.14,-2,2,-10.82,-10.22,steel)
		for k in 7:
			var x := mid-13.5+k*4.5
			var wall := Site.Facade.new(s.root,Vector3(x,HALL,15.87),PI)
			wall.panel(0,3.4,0,4.46,6.71,0.18,enamel)
			wall.panel(0,4,0.12,4.46,0.19,0.1,line)
			if k in [0,1,5,6]:
				wall.panel(0,1.57,0.26,2.58,3.12,0.48,dark)
				wall.panel(0,2,0.53,2.27,1.7,0.09,steel)
				for row in 4:
					for n in 6:
						wall.panel(-0.89+n*0.35,1.42+row*0.39,0.61,0.21,0.29,0.11,line if (n+row)%3 else red)
				wall.sign_text("VOID COLA",Vector3(0,0.62,0.52),0.29,PALETTE[i])
			for z in [0,6]:
				s.trim(x-0.2,x+0.2,z,z+9,-1.49,-1.02,steel)
				s.trim(x-0.06,x+0.06,z,z+4.8,-1.57,-1.5,line)
		_sign(s,"EXIT / "+EXITS[i],Vector3(mid,HALL+2.25,15.69),PI,PALETTE[i],0.43)
		for x in [x0 + 8.0, x0 + 20.0, x1 - 20.0, x1 - 8.0]:
			s.box(x - 0.4, x + 0.4, -1.0, -0.2, PLATFORM, -10.0, steel)
			s.trim(x - 3.0, x - 1.0, 0.8, 1.6, PLATFORM + 0.4, PLATFORM + 0.55, steel)
			s.trim(x - 3.0, x + 3.0, -7.0, -6.6, -10.12, -10.0, white)
		s.trim(x0 + 1.0, x1 - 1.0, 1.76, 2.0, -12.0, -11.75, tile_band)
		for col in 16:
			var cx := x0 + 1.0 + col * 3.0
			s.trim(cx, cx + 2.93, 1.85, 2.0, -15.7, -13.4, tile_band)
			if col % 5 == 0:
				s.trim(cx + 0.38, cx + 1.47, 1.74, 1.89, -13.34, -12.19, dark)
		_sign(s, "GOLDEN ORBIT / WIN BACK YOUR NIGHT" if i == 0 else "ORBIT INDUSTRIES / ACCESS CONTROL",
			Vector3(mid, -11.87, 1.7), PI, Color("f7bf7d") if i == 0 else Color("9feddb"), 0.44)
		_sign(s, "01  ORBIT STREET    --------    HARBOUR GATE  02", Vector3(mid, -14.91, 1.69),
			PI, Color("f6d998") if i == 0 else Color("8cddd2"), 0.36)
		for px in [mid - 17.0, mid + 17.0]:
			s.trim(px - 1.1, px + 1.1, 1.74, 1.98, -15.7, -14.73, dark)
			s.trim(px - 0.97, px + 0.97, 1.12, 1.77, -15.55, -15.43, steel)
		for x in [mid - 14.0, mid + 14.0]:
			_sign(s, name_, Vector3(x, -12.8, 1.9), PI, Color(0.9, 0.95, 1.0), 1.1)
		_sign(s, "METRO  →  %s" % ["HARBOUR GATE", "ORBIT STREET"][i], Vector3(mid, -14.1, 1.9), PI, Color(1.0, 0.75, 0.2), 0.5)
		# Ticket hall: a counter, gates and a board.
		var hx := mid + 3.0 * side
		for k in 4:
			var gz := 1.0 + k * 1.8
			s.box(hx - 0.2, hx + 0.2, gz, gz + 0.5, HALL, HALL + 1.1, steel)
		s.box(side * 112.0 - 2.0, side * 112.0 + 2.0, -5.4, -4.2, HALL, HALL + 1.2, steel)
		_sign(s, "TICKETS", Vector3(side * 112.0, HALL + 2.6, -5.9), 0.0, Color(0.1, 0.85, 1.0), 0.8)
		_sign(s, "%s  ·  PLATFORM BELOW" % name_, Vector3(side * 100.0, HALL + 4.2, -5.9), 0.0, Color(1.0, 0.75, 0.2), 0.7)
		_sign(s, "TO SEWERS  ·  STAFF ONLY", Vector3(side * 86.3, HALL + 3.2, 6.0), -side * PI * 0.5, Color(0.5, 1.0, 0.25), 0.5)
		for x in [side * 92.0, side * 106.0]:
			s.trim(x - 2.0, x + 2.0, 4.0, 4.5, -1.12, -1.0, white)
		# Stairs: street to hall, hall to platform, railed round their holes.
		var e: Rect2 = ENTRANCES[i]
		var near := e.position.x if side > 0.0 else e.end.x
		var far := e.end.x if side > 0.0 else e.position.x
		s.flight("MetroStreet%d" % i, Vector3(near, HALL, 12.0), Vector3(far, 0.0, 12.0), 3.6, steel)
		var d: Rect2 = DOWNS[i]
		var top := d.position.x if side > 0.0 else d.end.x
		var foot := d.end.x if side > 0.0 else d.position.x
		s.flight("MetroPlatform%d" % i, Vector3(foot, PLATFORM, -4.0), Vector3(top, HALL, -4.0), 3.6, steel)
		for z in [d.position.y - 0.1, d.end.y]:
			s.box(d.position.x, d.end.x, z, z + 0.1, HALL, HALL + 1.0, steel)
		for z in [e.position.y - 0.1, e.end.y]:
			s.box(e.position.x, e.end.x, z, z + 0.1, 0.0, 1.1, steel)
		# The deep end of each hole is railed too: the stair is entered from the other.
		s.box(near - 0.05, near + 0.05, e.position.y, e.end.y, 0.0, 1.1, steel)
		s.box(foot - 0.05, foot + 0.05, d.position.y, d.end.y, HALL, HALL + 1.0, steel)
		# The street canopy stays within the stairwell footprint.
		s.trim(e.position.x - 0.17, e.end.x + 0.17, e.position.y - 0.37, e.end.y + 0.37, 3.57, 3.77, tile_band)
		for px in [near, far]:
			for pz in [e.position.y - 0.25, e.end.y + 0.17]:
				s.trim(px - 0.10, px + 0.10, pz - 0.10, pz + 0.10, 0.07, 3.62, steel)
		s.trim(e.position.x, e.end.x, e.position.y - 0.37, e.position.y - 0.29, 3.50, 3.65, yellow if i == 0 else cyan)
		# The entrance seen from the street.
		for z in [e.position.y - 0.4, e.end.y + 0.1]:
			s.box(far - 0.15, far + 0.15, z, z + 0.3, 0.0, 4.0, steel)
		s.trim(far - 0.2, far + 0.2, e.position.y - 0.4, e.end.y + 0.4, 3.4, 4.6, dark)
		var signal_mat: StandardMaterial3D = s.m(PALETTE[i], 0.0, 0.5, 0.68)
		_sign(s, "M  %s" % name_, Vector3(far + 0.25 * side, 4.0, 12.0), side * PI * 0.5, PALETTE[i], 0.7)
		_sign(s, "M  %s" % name_, Vector3(far - 0.25 * side, 4.0, 12.0), -side * PI * 0.5, PALETTE[i], 0.7)
		if i == 0:
			s.trim(far - 0.21, far + 0.21, 9.49, 14.51, 4.50, 4.59, signal_mat)
			s.trim(far - 0.21, far + 0.21, 9.49, 14.51, 3.45, 3.53, signal_mat)
		else:
			for z in [9.54, 14.39]:
				for n in 3:
					s.trim(far - 0.35 - n * 0.15, far + 0.35 + n * 0.15,
						z - 0.06, z + 0.06, 2.8 + n * 0.27, 2.94 + n * 0.27, signal_mat)
		_sign(s, EXITS[i], Vector3(far - 0.26 * side, 3.32, 12.0), -side * PI * 0.5, PALETTE[i], 0.29)
		var fill := Color("efc69b") if i == 0 else Color("9bd9de")
		Builder.add_arena_fill(s.root, Vector3(mid, -12.0, -5.0), fill, 24.0)
		Builder.add_arena_fill(s.root, Vector3(side * 100.0, -4.0, 6.0), fill, 20.0)
		var suffix := "orbit" if i == 0 else "harbour"
		s.root.set_meta("vice_" + suffix + "_exit", [Vector3(far + 4.4 * side, 0.35, 12), Vector3(far - 4.0 * side, 2.6, 12)])
		s.root.set_meta("vice_" + suffix + "_platform", [Vector3(mid - 7.0, PLATFORM + 0.2, -6.8), Vector3(mid + 6.0, PLATFORM + 2.0, -10.0)])

static func _platform_address(s, station: int, mid: float, steel: StandardMaterial3D, dark: StandardMaterial3D) -> void:
	# Thinner end of the platform lip reaches the train floor, leaving room for
	# the carriage's walls beside the platform during arrival and departure.
	var lit: StandardMaterial3D = s.m(PALETTE[station], 0.0, 0.52, 0.55)
	for door_x in [mid - 5.0, mid + 5.0]:
		s.box(door_x - 2.02, door_x + 2.02, -10.62, -10.37, PLATFORM - 0.18, PLATFORM, steel)
		s.trim(door_x - 1.9, door_x + 1.9, -10.40, -9.87, PLATFORM, PLATFORM + 0.035, lit)
		s.trim(door_x - 1.2, door_x + 1.2, -9.15, -9.03, PLATFORM, PLATFORM + 0.021, lit)
	# At the ends a curb gives anyone knocked down to the rail bed a way up.
	for x in [mid - 22.0, mid + 22.0]:
		s.box(x - 1.12, x + 1.12, -10.82, -10.39, BED, BED + 0.53, steel)
		s.trim(x - 1.09, x + 1.09, -10.8, -10.75, BED + 0.47, BED + 0.54, lit)
	for x in [mid - 5.0, mid + 5.0]:
		s.trim(x - 3.8, x + 3.8, -10.38, -10.03, -12.47, -11.53, dark)
		_sign(s, ("01" if station == 0 else "02") + "  /  BOARD HERE", Vector3(x, -11.79, -9.98), 0.0, PALETTE[station], 0.33)
	var label := _sign(s, "SERVICE STARTING", Vector3(mid, -12.06, -9.97), 0.0, PALETTE[station], 0.35)
	label.name = "MetroDeparture%d" % station
	s.trim(mid - 6.8, mid + 6.8, -10.36, -10.02, -12.36, -11.88, dark)
	for x in [mid - 19.0, mid + 19.0]:
		_sign(s, "EXIT  /  " + EXITS[station], Vector3(x, -13.6, 1.64), PI, PALETTE[station], 0.26)

static func _sign(s, text: String, at: Vector3, yaw: float, color: Color, height: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.outline_size = 16
	label.modulate = color
	label.outline_modulate = color.darkened(0.75)
	label.double_sided = false
	label.position = at
	label.rotation.y = yaw
	s.root.add_child(label)
	return label

static func transit(s, crowd) -> Node3D:
	var train := Transit.new()
	train.name = "Metro"
	train.stops = [-100.0, 100.0]
	train.floor_y = PLATFORM
	train.z = TRACK_Z
	train.platform_side = 1.0
	train.crowd = crowd
	train.split_doors = true
	train.window_bays = true
	var shell := Builder.create_material(Color("b9bcb6"), 0.32, 0.42, Color("809795"), 0.38)
	var trim := Builder.create_material(Color("8d3744"),0.27,0.44,Color("a54239"),0.33)
	var glow := Builder.create_material(Color(1.0, 0.92, 0.7), 0.0, 0.4, Color(1.0, 0.92, 0.7), 1.2)
	train.build(shell, trim, glow)
	var coach := train.carriage
	var seat := Builder.create_material(Color("167070"),0.06,0.8,Color("237770"),0.36)
	var ink := Builder.create_material(Color("162439"),0.26,0.56)
	for x in [-6,0,6]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x,2.95,0)
		lamp.omni_range = 5.5
		lamp.light_cull_mask = 1 << 18
		lamp.light_color = Color("ffebc4")
		lamp.light_energy = 1.65
		coach.add_child(lamp)
	var glass := Builder.create_material(Color("81b9b2"),0.13,0.21)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.38,0.62,0.64,0.17)
	var gold := Builder.create_material(Color("f29237"),0.23,0.38,Color("df7119"),0.35)
	for face: float in [-1,1]:
		var bays := [[-8.5,3],[0,6],[8.5,3]] if face>0 else [[-6.5,7],[0,6],[6.5,7]]
		for spec in bays:
			var x: float = spec[0]
			var w: float = spec[1]
			var f := Site.Facade.new(coach,Vector3(x,0,face*2.9),0 if face>0 else PI)
			f.panel(0,2,0,w-0.46,1.42,0.022,glass)
			for k: float in [-1,1]:
				f.panel(k*(w/2-0.27),2,0,0.14,1.47,0.23,ink)
				f.panel(0,2+k*0.67,0,w-0.4,0.12,0.23,ink)
			for n in (1 if w<4 else 3):
				f.panel((n-(0 if w<4 else 1))*1.37,2,0,0.063,1.36,0.21,ink)
			f.panel(0,0.74,0.11,w,0.74,0.04,trim)
			f.panel(0,1.21,0.11,w,0.092,0.05,gold)
			f.panel(0,3.12,0.11,w,0.13,0.04,ink)
			for n in 3:
				f.panel(0,0.07+n*0.095,0.11,w,0.035,0.05,ink)
			if x==0:
				f.sign_text("M2   /   VICE  TRANSIT",Vector3(0,0.76,0.15),0.31,Color.WHITE)
			elif x<0 or face<0:
				Art.throw_up(coach,f.frame*Vector3(0,0.72,0.16),0 if face>0 else PI,w*0.87,3+int(x+9))
			else:
				f.sign_text("M  7204",Vector3(0,0.76,0.15),0.28,Color.WHITE)
		for y in [0.19,3.19]:
			Builder.add_detail(coach,"LuggageRail",Vector3(0,y,face*2.67),Vector3(19.6,0.08,0.13),ink)
		Builder.add_detail(coach,"Cove",Vector3(0,3.24,face*2.36),Vector3(19.7,0.18,0.67),shell,Vector3(face*0.32,0,0))
		Builder.add_detail(coach,"Light",Vector3(0,3.11,face*2.13),Vector3(19,0.055,0.13),glow)
		Builder.add_detail(coach,"Aisle",Vector3(0,0.011,face*1.49),Vector3(19.71,0.017,0.061),gold)
	# Rubber gangway runners, inset brass seams and a ceiling vent spine.
	var tread := Builder.create_material(Color("292e36"),0.36,0.73,Color("242734"),0.22)
	var teal := Builder.create_material(Color("216163"),0.22,0.55,Color("208985"),0.31)
	for n in 16:
		var centre := -9.15+n*1.22
		Builder.add_detail(coach,"Runner",Vector3(centre,0.012,0),Vector3(1.208,0.022,2.89),tread)
		Builder.add_detail(coach,"Ceiling grille",Vector3(centre,3.31,0),Vector3(0.054,0.11,1.2),ink)
	for n in 4:
		var x := -7.2+n*4.8
		var card := Site.Facade.new(coach,Vector3(x,2.84,-1.51),0)
		card.panel(0,0,0,1.79,0.69,0.056,ink)
		card.panel(0,0,0.039,1.69,0.59,0.021,trim if n%2 else teal)
		card.panel(-0.66,0,0.07,0.17,0.43,0.028,gold,0.37)
		card.sign_text(["NEKO","RUBY","SOMA","404 FM"][n],Vector3(0.12,0.07,0.068),0.24,Color("fff0ce"))
		card.sign_text(["STAY ONLINE","OPEN ALL NIGHT","RENT A DREAM","OFF THE AIR"][n],Vector3(0.12,-0.14,0.068),0.091,Color("fff0ce"))
		for dx in [-0.64,0.64]:
			card.panel(dx,0.42,0,0.052,0.26,0.052,ink)
	for x in [-8.5,-5.0,-1.65,1.65,5.0,8.5]:
		Builder.add_detail(coach,"Rib",Vector3(x,3.26,0),Vector3(0.084,0.09,4.35),ink)
	for x in [-5,5]:
		for n in 11:
			Builder.add_detail(coach,"Threshold",Vector3(x-1.75+n*0.35,0.013,2.48),Vector3(0.18,0.018,0.43),gold,Vector3(0,0.4,0))
		var board := Site.Facade.new(coach,Vector3(x,3.04,2.64),PI)
		board.panel(0,0,0,3.9,0.48,0.08,ink)
		board.sign_text("M2   /   MIND THE GAP",Vector3(0,0,0.052),0.23,Color("ffb543"))
	for x in [-9.85,9.85]:
		var cab := Site.Facade.new(coach,Vector3(signf(x)*10.14,0,0),signf(x)*PI/2)
		cab.panel(0,2.26,0,5.64,2.2,0.13,ink)
		for side: float in [-1,1]:
			cab.panel(side*1.33,2.12,0.09,2.46,1.33,0.08,seat)
			cab.panel(side*1.33,1.81,0.16,1.78,0.06,0.06,ink,side*0.26)
			cab.panel(side*2.01,0.82,0.12,0.87,0.14,0.19,glow)
		cab.sign_text("M2    /    ORBIT - HARBOUR",Vector3(0,3.02,0.085),0.27,Color("ffbc78"))
		Builder.add_detail(coach,"Apron",Vector3(x,0.61,0),Vector3(0.46,0.54,5.74),trim)
		for z in [-2.1,2.1]:
			Builder.add_detail(coach,"Tail",Vector3(x*1.025,0.66,z),Vector3(0.06,0.26,0.49),glow)
	for x in [-6,0,6]:
		var view := Site.Facade.new(coach,Vector3(x,2.2,-2.73))
		view.panel(0,0.88,0,4.82,0.47,0.13,trim)
		view.sign_text(["NEKO  /  FREE SIGNAL","VOID COLA   120","NEXT STOP  /  SOMA"][1+x/6],Vector3(0,0.89,0.09),0.26,Color("ffedbd"))
	for x in [-8,-2,2,8]:
		Builder.add_detail(coach,"Cushion",Vector3(x,0.72,-2.3),Vector3(2.38,0.12,0.82),seat)
		for dx in [-0.78,0.0,0.78]:
			Builder.add_detail(coach,"Pad",Vector3(x+dx,0.82,-2.27),Vector3(0.74,0.12,0.69),teal)
			Builder.add_detail(coach,"Headrest",Vector3(x+dx,1.37,-2.51),Vector3(0.72,0.18,0.16),ink)
			Builder.add_detail(coach,"Upholstery",Vector3(x+dx,1.1,-2.54),Vector3(0.74,0.44,0.19),teal)
		Builder.add_detail(coach,"SeatBack",Vector3(x,1.1,-2.66),Vector3(2.38,0.81,0.15),seat)
		for dx in [-1.14,1.14]:
			Builder.add_detail_cylinder(coach,"Pole",Vector3(x+dx,1.67,-1.94),0.041,0.041,3.3,shell)
	for z in [-1.42,1.42]:
		Builder.add_detail(coach,"Rail",Vector3(0,3.02,z),Vector3(18.4,0.07,0.07),ink)
		for x in range(-9,10):
			Builder.add_detail(coach,"Strap",Vector3(x,2.84,z),Vector3(0.036,0.36,0.04),ink)
			var loop := TorusMesh.new()
			loop.inner_radius = 0.09
			loop.outer_radius = 0.13
			loop.rings = 12
			loop.ring_segments = 6
			var grip := MeshInstance3D.new()
			grip.mesh = loop
			grip.material_override = trim
			grip.position = Vector3(x,2.57,z)
			grip.rotation.x = PI/2
			coach.add_child(grip)
	for end: float in [-1,1]:
		var f := Site.Facade.new(coach,Vector3(end*9.83,1.85,0),-end*PI/2)
		f.panel(0,0,0,5.35,2.8,0.12,ink)
		f.panel(0,0.02,0.09,4.92,0.09,0.05,trim)
		f.sign_text("01   ORBIT   /   HARBOUR   02",Vector3(0,0.47,0.11),0.27,Color("ffcf88"))
		f.sign_text("SOMA   /   SLEEP LESS",Vector3(0,-0.61,0.11),0.35,Color("69f4cc"))
	Art.throw_up(coach,Vector3(9.69,1.02,0.6),-PI/2,2.2,8)
	Art.throw_up(coach,Vector3(-9.69,1.02,-0.8),PI/2,2.1,3)
	Art.throw_up(coach,Vector3(-5.3,0.76,-2.74),0,2.37,2)
	for door in train.doors:
		# The original node still carries the sliding collision and transform.
		door.mesh.mesh = null
		var leaf := Site.Facade.new(door.mesh,Vector3.ZERO)
		leaf.panel(0,-0.96,0,1.99,1.28,0.12,trim)
		leaf.panel(0,1.36,0,1.99,0.48,0.12,shell)
		leaf.panel(0,0.4,0,1.57,1.45,0.021,glass)
		for k: float in [-1,1]:
			leaf.panel(k*0.89,0.4,0,0.22,1.44,0.12,shell)
			leaf.panel(k*0.79,0.4,0,0.081,1.44,0.16,ink)
			leaf.panel(0,0.4+k*0.72,0,1.69,0.1,0.15,ink)
			leaf.panel(k*0.96,0,0,0.05,3.2,0.14,ink)
		leaf.panel(0,-0.52,0,1.93,0.098,0.16,gold)
		if door.x<0:
			Art.throw_up(door.mesh,Vector3(0,-1.06,0.083),0,1.76,6)
	var boards: Array[Label3D] = [s.root.get_node("MetroDeparture0"), s.root.get_node("MetroDeparture1")]
	var chimes := [_platform_chime(train, 0, [392.0, 494.0, 587.0]), _platform_chime(train, 1, [330.0, 392.0, 440.0])]
	train.service_tick.connect(func(time: float, now: Dictionary) -> void:
		for station in 2:
			var text: String = "TO " + NAMES[1 - station] + "  /  "
			if now.station == station:
				if now.waited < 1.0:
					chimes[station].play()
					text += "ARRIVING"
				elif now.waited >= Transit.DWELL - 1.0:
					text += "STAND CLEAR"
				else:
					text += "BOARD  %02ds" % ceili(Transit.DWELL - now.waited)
			else:
				text += "NEXT TRAIN  %02ds" % train.seconds_until_arrival(time, station)
			boards[station].text = text
	)
	return train

static func _platform_chime(train: Node3D, station: int, notes: Array) -> AudioStreamPlayer3D:
	const RATE := 16000
	const NOTE := 2560
	var samples := PackedByteArray()
	samples.resize(NOTE * 2 * notes.size())
	for i in notes.size():
		for step in NOTE:
			var t := float(step) / RATE
			var u := float(step) / NOTE
			var volume := sin(PI * u) * (1.0 - u * 0.6)
			var value := sin(TAU * notes[i] * t) + 0.18 * sin(TAU * notes[i] * t * 2.0)
			samples.encode_s16((i * NOTE + step) * 2, roundi(value * volume * 3800.0))
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = RATE
	audio.data = samples
	var chime := AudioStreamPlayer3D.new()
	chime.position = Vector3(train.stops[station], PLATFORM + 2.6, -7.0)
	chime.bus = &"Ambient"
	chime.max_distance = 24.0
	chime.unit_size = 5.0
	chime.volume_db = -13.0
	chime.stream = audio
	train.add_child(chime)
	return chime

static func graph(s) -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var t := "w" if i == 0 else "e"
		s.node("mh_" + t, Vector3(side * 120.5, 0.2, 12.0))
		s.node("mf_" + t, Vector3(side * 96.5, HALL + 0.2, 12.0))
		s.node("mc_" + t, Vector3(side * 89.0, HALL + 0.2, 6.0))
		s.node("mt_" + t, Vector3(side * 88.0, HALL + 0.2, -4.0))
		s.node("mb_" + t, Vector3(side * 112.0, PLATFORM + 0.2, -4.0))
		s.node("mp_" + t, Vector3(side * 112.0, PLATFORM + 0.2, -8.0))
		s.node("mm_" + t, Vector3(side * 100.0, PLATFORM + 0.2, -8.0))
		s.node("md_" + t, Vector3(side * 75.0, HALL + 0.2, 6.0))
		s.chain(["w_side" if i == 0 else "e_side", "mh_" + t, "mf_" + t, "mc_" + t, "mt_" + t, "mb_" + t, "mp_" + t, "mm_" + t])
		s.chain(["mc_" + t, "md_" + t])
		var column := 1 if i == 0 else 2
		s.chain(["sw_%d_1" % column, "md_" + t, "sw_%d_2" % column])
