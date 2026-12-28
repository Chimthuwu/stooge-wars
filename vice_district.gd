extends RefCounted
# VICE DISTRICT: corporate nightlife after midnight, 500 m by 420 m of play. Street 0 m, an
# underground bypass at -8 m, skywalks and mezzanines at 8 m, club and casino roofs at 16 m.
# Original layout for the car, the bike and people on foot.
#
#   x west (-) to east (+), z north (-) to south (+).
#
#   neon boulevard  a 16 m loop on x = +-180 and z = +-145, corners cut
#   casino strip    a 16 m cross-route on z = 0 between the two sides of the loop
#   casino          (-65, -48): lobby with cover islands, a mezzanine at 8 m, two street doors,
#                   a rear service door, a roof terrace at 16 m with two outside stair routes
#   nightclub       (70, 48): dance floor, a balcony at 8 m, a street door and a loading door,
#                   a roof terrace at 16 m with two outside stair routes
#   skywalk         at 8 m from the casino mezzanine over the strip into the club balcony
#   bypass          a 14 m tunnel on z = 85 at -8 m with an open 36 m ramp (12.5 deg) at each end
#                   and two stairwells up to the surface; the street is cut open above the ramps
#   motor pools     (-150, 115) and (150, -115): walled courtyards, a car and two bikes each

const Architecture := preload("res://vice_architecture.gd")
const Site := preload("res://arena_site.gd")
const Art := preload("res://arena_art.gd")
const Life := preload("res://vice_life.gd")
const Sewer := preload("res://vice_sewer.gd")
const Undercity := preload("res://vice_undercity.gd")
const Metro := preload("res://vice_subway.gd")
const BuildClock := preload("res://build_clock.gd")
const EDGE := Vector2(246.0, 206.0)
const TUN := -8.0
const MEZ := 8.0
const ROOF := 16.0

static func grade() -> Dictionary:
	return {
		"sky_energy": 1.0, "ambient": Color(0.23, 0.27, 0.39), "fog": Color(0.059, 0.085, 0.141), "fog_density": 0.0042,
		"exposure": 1.15, "glow": 0.75, "light_a": Color(0.55, 0.65, 1.0), "light_energy": 0.47,
		"light_rotation": Vector3(-46.0, -30.0, 0.0),
	}

static func sky() -> Texture2D:
	return Art.sky("vice")

static func build(root: Node3D) -> Dictionary:
	var s := Site.new()
	s.root = root
	var stone := s.m(Color(0.10, 0.10, 0.12), 0.5, 0.35)
	var glass := s.m(Color(0.05, 0.06, 0.09), 0.7, 0.2)
	var road := s.m(Color(0.07, 0.07, 0.09), 0.3, 0.45)
	var chrome := s.m(Color(0.5, 0.5, 0.55), 0.8, 0.3)
	var magenta := s.m(Color(1.0, 0.1, 0.6), 0.0, 0.4, 2.2)
	var blue := s.m(Color(0.2, 0.4, 1.0), 0.0, 0.4, 2.0)
	var gold := s.m(Color(1.0, 0.7, 0.2), 0.0, 0.4, 1.6)
	var cold := s.m(Color(0.85, 0.95, 1.0), 0.0, 0.4, 1.4)
	# ---- the street, cut open over the bypass
	# A thin deck with the sewers under it (vice_sewer.gd cuts the holes).
	BuildClock.begin("underground: sewer")
	Sewer.deck(s, road)
	Sewer.build(s)
	BuildClock.end()
	BuildClock.begin("metro")
	Metro.build(s)
	BuildClock.end()
	BuildClock.begin("street and bypass")
	s.box(-150, 150, 78, 96, -14, TUN, stone)
	s.ramp_x("BypassRampW", Vector3(-114, TUN, 85), Vector3(-150, 0, 85), 13.8, road)
	s.ramp_x("BypassRampE", Vector3(114, TUN, 85), Vector3(150, 0, 85), 13.8, road)
	s.flight("StairwellW", Vector3(-8, TUN, 94), Vector3(-28, 0, 94), 3.5, stone)
	s.flight("StairwellE", Vector3(8, TUN, 94), Vector3(28, 0, 94), 3.5, stone)
	for x in range(-100, 101, 40):
		s.box(x - 3, x + 3, 78.0, 80.0, TUN, TUN + 1.4, stone)   # parked cars, out of the lane
		s.trim(x - 3, x + 3, 79.9, 80.0, TUN + 5.0, TUN + 5.1, cold)
	for x in range(-100, 101, 25):
		s.trim(x - 0.3, x + 0.3, 80.0, 90.0, TUN, TUN + 0.03, cold)
	# ---- perimeter wall and lane paint
	for b in [[-246, 246, -210, -206], [-246, 246, 206, 210], [-250, -246, -206, 206], [246, 250, -206, 206]]:
		s.box(b[0], b[1], b[2], b[3], 0, 14, glass)
	BuildClock.end()
	# ---- the casino
	BuildClock.begin("architecture: massing")
	_casino(s, stone, glass, gold, magenta)
	_club(s, stone, glass, blue, magenta)
	_skywalk(s, stone, cold)
	# These are the original filler lots, including the two long boulevard walls.
	var blocks := [
		[Rect2(-150, -135, 35, 45), 119.0, Architecture.Family.CORPORATE],
		[Rect2(-150, -60, 30, 35), 52.0, Architecture.Family.LUXURY],
		[Rect2(118, -60, 32, 35), 61.0, Architecture.Family.ELECTRONICS],
		[Rect2(118, 100, 32, 35), 48.0, Architecture.Family.UTILITY],
		[Rect2(-25, -140, 50, 40), 158.0, Architecture.Family.HOTEL],
		[Rect2(-25, 105, 50, 35), 55.0, Architecture.Family.APARTMENTS],
		[Rect2(-225, -60, 25, 120), 39.0, Architecture.Family.ENTERTAINMENT],
		[Rect2(200, -60, 25, 120), 58.0, Architecture.Family.APARTMENTS],
	]
	for i in blocks.size():
		var block: Array = blocks[i]
		Architecture.block(s, block[0], block[1], block[2], 0x71CE + i * 631)
	# distant towers as landmarks, outside the play space
	for x in range(-200, 201, 100):
		s.trim(x - 8, x + 8, -230, -214, 0, 70 + (absi(x) % 3) * 20, glass)
	BuildClock.end()
	# ---- pools, graphs, loot
	BuildClock.begin("architecture: props")
	_pools(s, stone)
	_graphs(s)
	_afterlife_service(s)
	_cable_steps(s)
	Sewer.graph(s)
	Undercity.graph(s)
	Metro.graph(s)
	_loot(s)
	for p in [Vector3(-65, 6, -48), Vector3(70, 6, 48), Vector3(0, 6, 0), Vector3(-180, 6, 0), Vector3(180, 6, 0), Vector3(0, -4, 85), Vector3(-65, 20, -48), Vector3(70, 20, 48),
			Vector3(-150, 5, 115), Vector3(150, 5, -115), Vector3(0, 6, -145), Vector3(0, 6, 145)]:
		Site.Builder.add_arena_fill(root, p, Color(1.0, 0.7, 0.3) if p.x < -50 and p.y < 10 else (Color(0.7, 0.4, 1.0) if p.y >= 0 else Color(0.9, 0.95, 1.0)), 30.0)
	var fence := Site.Builder.Fence.new()
	fence.name = "Fence"
	fence.half = EDGE
	fence.top = 70.0
	root.add_child(fence)
	BuildClock.end()
	BuildClock.begin("npc: life build")
	var life := Life.build(s)
	BuildClock.end()
	BuildClock.begin("architecture: frontages")
	Architecture.landmarks(s)
	Architecture.neighbourhood_frontages(s)
	BuildClock.end()
	Art.dress(root, "vice", Site.road_segments(s.vnodes, s.vedges))
	BuildClock.begin("interiors: nightlife")
	_nightlife(s)
	BuildClock.end()
	for label: Label3D in root.find_children("*", "Label3D", true, false):
		if is_zero_approx(label.visibility_range_end):
			label.visibility_range_end = 52.0 + label.pixel_size * label.font_size * 65.0
	BuildClock.begin("occluders")
	Architecture.occluders(root)
	BuildClock.end()
	# Each destructible kiosk owns its batches, so collapse and restore
	# still toggle the whole storefront along with its collision.
	for shop in life.shops:
		Site.join_static(shop, 115.0, false)
	Site.join_static(root, 115.0, false)
	Undercity.build(s)      # after the join: its colours are in the vertices
	BuildClock.begin("npc: life start")
	Life.start(s, life)
	BuildClock.end()
	BuildClock.begin("atmosphere")
	Architecture.atmosphere(s)
	BuildClock.end()
	var info := s.info(-26.0)
	s.vnodes = s.vnodes.duplicate()
	s.vedges = s.vedges.duplicate()
	_strip_turns(s)
	info["vehicle_ai_nodes"] = s.vnodes
	info["vehicle_ai_edges"] = s.vedges
	preload("vice_zombie_provider.gd").configure(info,life)
	var district=preload("district_damage.gd").new()
	root.add_child(district)
	district.setup(root.get_parent(),life)
	info.district=district
	return info

# Keep the painted and reserved road unchanged. AI needs a rounded line
# across each junction so a car can line up with the strip before accelerating.
static func _strip_turns(s: Site) -> void:
	for direction in [-1, 1]:
		var west: bool = direction < 0
		var prefix := "west_strip" if west else "east_strip"
		var from := "w_85" if west else "e_85"
		var to := "cs_w" if west else "cs_e"
		var chain := [from]
		for point in [Vector2(180, 32), Vector2(178, 18), Vector2(173, 8), Vector2(163, 2), Vector2(150, 0)]:
			var id := "%s_%d" % [prefix, chain.size()]
			s.vnode(id, Vector3(point.x * direction, 0.3, point.y))
			chain.append(id)
		chain.append(to)
		s.vchain(chain)

# A deep proscenium around the existing six-metre openings. Recesses and
# fins sit beside the door or above the lintel, clear of the strip.
static func _nightlife(s: Site) -> void:
	var glass := s.m(Color("17223c"), 0.3, 0.16)
	var frame := s.m(Color("35394c"), 0.55, 0.34)
	var pearl := s.m(Color("afabb5"), 0.55, 0.29)
	var brass := s.m(Color("bc8145"), 0.47, 0.39)
	var gold := s.m(Color("ffc16a"), 0, 0.4, 1.15)
	var ice: StandardMaterial3D = s.m(Color("55deff"), 0, 0.4, 1.25)
	var rose: StandardMaterial3D = s.m(Color("eb3687"), 0, 0.4, 1.1)
	for door in [Vector3(-82, 0, -19), Vector3(-49, 0, -19), Vector3(63, 0, 22)]:
		var club: bool = door.z > 0
		var f := Site.Facade.new(s.root, door, PI if club else 0.0)
		var trim := pearl if club else brass
		var light := ice if club else gold
		f.panel(0, 5.6, 0.12, 16, 2.98, 0.31, glass)
		f.panel(0, 4.33, 1.37, 14, 0.56, 2.8, frame)
		f.panel(0, 4.36, 2.8, 13.8, 0.13, 0.12, light)
		f.panel(0, 4.9, 0.8, 13, 0.22, 1.5, trim)
		f.sign_text("A F T E R L I F E" if club else "G O L D E N   O R B I T", Vector3(0, 5.97, 0.31), 0.94, Color("e4efff") if club else Color("fcd89c"))
		for side in [-1, 1]:
			f.panel(side * 6, 2, 0.04, 6, 4, 0.16, glass)
			f.panel(side * 3.25, 2, 0.18, 0.44, 4, 0.41, trim)
			f.panel(side * 3.55, 2, 0.16, 0.09, 3.85, 0.18, rose if club else gold)
			for i in 6:
				f.panel(side * (4.3 + i * 0.75), 2, 0.24, 0.16, 3.91, 0.44, trim, side * 0.19)
				f.panel(side * (5 + i * 0.86), 6.3, 0.35, 0.26, 2.5 + i * 0.35, 0.32, frame if i % 2 else trim, -side * 0.45)
	# Concentric light fittings over the two halls. The stairs and
	# mezzanines remain outside the suspended rings.
	for club in [true, false]:
		var centre := Vector3(77, 15.6, 48) if club else Vector3(-72, 15.6, -48)
		for i in 4:
			var radius := 6.0 + i * 2.8
			var drop := 3.6 - i * 0.77
			for j in 32:
				var angle := TAU * j / 32
				var at := centre + Vector3(sin(angle) * radius, -drop, cos(angle) * radius)
				var f := Site.Facade.new(s.root, at, angle)
				var chord := 2 * radius * tan(PI / 32)
				f.panel(0, 0, 0, chord, 0.7, 0.48, frame if club else brass)
				f.panel(0, -0.37, 0, chord * 0.91, 0.12, 0.35, (ice if i % 2 else rose) if club else gold)
				if j % 8 == 0:
					f.panel(0, drop * 0.5, 0, 0.12, drop, 0.12, frame)
		# Suspended sound and gaming floors follow the existing cover islands.
		var anchor := Vector3(70,0,48) if club else Vector3(-65,0,-48)
		for side: float in [-1,1]:
			var end := Site.Facade.new(s.root,anchor+Vector3(0,0,side*(25.1 if club else 28.1)),PI if side>0 else 0)
			for k in 13:
				var x := k*4-24.0
				end.panel(x,9.8,0.03,3.94,10.4,0.38,glass)
				end.panel(x,9.72,0.34,0.22,10.25,0.25,frame if club else brass)
				end.panel(x,9.72,0.51,0.084,9.96,0.09,ice if club else gold)
			Architecture.screen(s,end.frame*Vector3(0,9.7,0.83),PI if side>0 else 0,Vector2(22,8.7),1 if club else 0,"AFTERLIFE" if club else "ORBIT LIVE","FLOOR 01   /   24H")
		for x in range(-18,19,9):
			for z in [-12,0,12]:
				var hang := anchor+Vector3(x,8.3,z)
				for dx in [-1.7,1.7]:
					Site.Builder.add_detail_cylinder(s.root,"Suspension",hang+Vector3(dx,3.56,0),0.046,0.046,7.2,frame)
				Site.Builder.add_detail_cylinder(s.root,"Pendant",hang,2.11,2.54,0.73,frame if club else brass)
				Site.Builder.add_detail_cylinder(s.root,"Diffuser",hang-Vector3.UP*0.42,2.43,2.43,0.11,rose if club else gold)
				if x%18==0:
					Site.Builder.add_arena_fill(s.root,hang-Vector3.UP,Color("946dff") if club else Color("ffb36a"),12)
	for x in range(-108, 109, 12):
		var cross := Site.Facade.new(s.root, Vector3(x, TUN, 85), PI * 0.5)
		cross.panel(0, 6.82, 0, 13.8, 0.48, 0.66, frame)
		cross.panel(0, 6.54, 0, 6, 0.14, 0.37, ice if x % 36 == 0 else pearl)

# Walls with openings along each of the four sides, from a table: side -> list of {lo, hi, top, sill}.
static func _shell(s, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, doors: Dictionary, mat: StandardMaterial3D) -> void:
	var t := 0.6
	var b = Site.Builder
	b.add_wall(s.root, "ShellN", "z", z0, z0 + t, x0, x1, y0, y1, doors.get("n", []), mat)
	b.add_wall(s.root, "ShellS", "z", z1 - t, z1, x0, x1, y0, y1, doors.get("s", []), mat)
	b.add_wall(s.root, "ShellW", "x", x0, x0 + t, z0, z1, y0, y1, doors.get("w", []), mat)
	b.add_wall(s.root, "ShellE", "x", x1 - t, x1, z0, z1, y0, y1, doors.get("e", []), mat)
	s.box(x0, x1, z0, z1, y1, y1 + 0.4, mat)

# Two outside routes to a roof terrace: one on the west face and one on the east, each two flights
# with a landing at the mezzanine height. The roof's own edge is left open where they arrive.
static func _roof_routes(s, x0: float, x1: float, z0: float, z1: float, mat: StandardMaterial3D) -> void:
	for side in 2:
		var sx := -1.0 if side == 0 else 1.0
		var sz := -1.0 if side == 0 else 1.0
		var xe := x0 if side == 0 else x1
		var zb := z1 - 6.0 if side == 0 else z0 + 6.0
		var zt := zb + sz * 20.0
		s.flight("RoofA%d" % side, Vector3(xe + sx * 8.0, 0, zb), Vector3(xe + sx * 8.0, MEZ, zt), 3.0, mat)
		s.box(minf(xe + sx * 2.0, xe + sx * 14.0), maxf(xe + sx * 2.0, xe + sx * 14.0), minf(zt, zt + sz * 14.0), maxf(zt, zt + sz * 14.0), MEZ - 0.4, MEZ, mat)
		s.box(xe + sx * 14.0 - 0.5, xe + sx * 14.0, zt, zt + sz * 14.0, 0, MEZ - 0.4, mat)
		s.flight("RoofB%d" % side, Vector3(xe + sx * 4.0, MEZ, zt + sz * 12.0), Vector3(xe + sx * 4.0, ROOF, zt - sz * 8.0), 3.0, mat)
		var za := zt - sz * 8.0
		var zc := zt - sz * 22.0
		s.box(minf(xe, xe + sx * 8.0), maxf(xe, xe + sx * 8.0), minf(za, zc), maxf(za, zc), ROOF - 0.4, ROOF, mat)
		s.box(xe + sx * 8.0 - 0.4, xe + sx * 8.0, minf(za, zc), maxf(za, zc), MEZ, ROOF - 0.4, mat)
	# Parapets with a gap where each route arrives.
	var para = s.m(Color(0.12, 0.12, 0.15), 0.4, 0.4)
	var gw := [{"lo": z1 - 18.0, "hi": z1 - 4.0, "top": ROOF + 1.1}]
	var ge := [{"lo": z0 + 4.0, "hi": z0 + 18.0, "top": ROOF + 1.1}]
	Site.Builder.add_wall(s.root, "ParaW", "x", x0, x0 + 0.5, z0, z1, ROOF, ROOF + 1.1, gw, para)
	Site.Builder.add_wall(s.root, "ParaE", "x", x1 - 0.5, x1, z0, z1, ROOF, ROOF + 1.1, ge, para)
	s.box(x0, x1, z0, z0 + 0.5, ROOF, ROOF + 1.1, para)
	s.box(x0, x1, z1 - 0.5, z1, ROOF, ROOF + 1.1, para)

static func _casino(s, stone, glass, gold, magenta) -> void:
	var x0 := -105.0
	var x1 := -25.0
	var z0 := -77.0
	var z1 := -19.0
	_shell(s, x0, x1, z0, z1, 0.0, ROOF - 0.4, {
		"s": [{"lo": -85.0, "hi": -79.0, "top": 4.0}, {"lo": -52.0, "hi": -46.0, "top": 4.0}],
		"n": [{"lo": -70.0, "hi": -66.0, "top": 3.5}],
		"e": [{"lo": -50.0, "hi": -46.0, "top": 11.5, "sill": MEZ}, {"lo": -44.0, "hi": -39.0, "top": 3.5}]}, stone)
	# Mezzanine along the east wall, with two stairs up from the lobby.
	s.box(-37, -25.6, z0 + 0.6, z1 - 0.6, MEZ - 0.4, MEZ, stone)
	s.flight("CasinoStairA", Vector3(-58, 0, -30), Vector3(-37, MEZ, -30), 3.5, stone)
	s.flight("CasinoStairB", Vector3(-58, 0, -66), Vector3(-37, MEZ, -66), 3.5, stone)
	# Cover islands with readable gaps.
	for p in [Vector2(-90, -40), Vector2(-80, -58), Vector2(-70, -34), Vector2(-66, -50), Vector2(-86, -66), Vector2(-52, -48)]:
		s.box(p.x - 3, p.x + 3, p.y - 1.5, p.y + 1.5, 0, 1.3, s.m(Color(0.30, 0.10, 0.18), 0.2, 0.5))
		var table := Site.Facade.new(s.root, Vector3(p.x, 0, p.y))
		table.panel(0, 1.21, 0, 6.14, 0.21, 3.14, s.m(Color("cd9362"), 0.46, 0.45))
		table.panel(0, 1.33, 0, 5.56, 0.06, 2.63, s.m(Color("13605a")))
		for side in [-1, 1]:
			table.panel(0, 0.42, side * 1.51, 5.7, 0.065, 0.05, gold)
			table.panel(side * 2.6, 1.37, 0, 0.05, 0.03, 2.35, gold)
	s.trim(-100, -30, z1 + 0.05, z1 + 0.15, 12.6, 12.9, gold)
	s.trim(-100, -30, z1 + 0.05, z1 + 0.15, 9.1, 9.4, magenta)
	_marquee(s, "GOLDEN ORBIT  CASINO", Vector3(-65, 11.0, z1 + 0.2), 0.0, Color(1.0, 0.72, 0.2))
	_marquee(s, "GOLDEN ORBIT  CASINO", Vector3(-65, 11.0, z0 - 0.2), PI, Color(1.0, 0.72, 0.2))
	_roof_routes(s, x0, x1, z0, z1, stone)
	# Roof cover: the long-range perch is the north-west corner, behind a low wall.
	s.box(-103, -97, -76, -75, ROOF, ROOF + 1.4, s.m(Color(0.12, 0.12, 0.15)))
	s.box(-60, -52, -50, -49, ROOF, ROOF + 1.4, s.m(Color(0.12, 0.12, 0.15)))

static func _club(s, stone, glass, blue, magenta) -> void:
	var x0 := 34.0
	var x1 := 106.0
	var z0 := 22.0
	var z1 := 74.0
	_shell(s, x0, x1, z0, z1, 0.0, ROOF - 0.4, {
		"n": [{"lo": 60.0, "hi": 66.0, "top": 4.0}],
		"s": [{"lo": 87.0, "hi": 93.0, "top": 4.0}],
		"w": [{"lo": 31.0, "hi": 35.0, "top": 11.5, "sill": MEZ}],
		"e": [{"lo": 45.0, "hi": 51.0, "top": 4.0}]}, stone)
	s.box(34.6, 46, z0 + 0.6, z1 - 0.6, MEZ - 0.4, MEZ, stone)
	s.flight("ClubStairA", Vector3(67, 0, 28), Vector3(46, MEZ, 28), 3.5, stone)
	s.flight("ClubStairB", Vector3(67, 0, 68), Vector3(46, MEZ, 68), 3.5, stone)
	s.trim(x0 + 2, x1 - 2, z0 + 0.6, z0 + 0.7, 0, 0.04, magenta)
	for p in [Vector2(62, 40), Vector2(78, 40), Vector2(62, 56), Vector2(78, 56), Vector2(70, 48), Vector2(92, 36), Vector2(92, 60)]:
		s.box(p.x - 2, p.x + 2, p.y - 1.5, p.y + 1.5, 0, 1.2, s.m(Color(0.18, 0.12, 0.35), 0.2, 0.5))
	# The inset dance floor is flush with the main crossing. Keep the combat
	# islands in place, with low backlit grilles facing the dancers.
	var vinyl: StandardMaterial3D = s.m(Color("170f27"), 0.44, 0.29)
	var rail: StandardMaterial3D = s.m(Color("241937"), 0.62, 0.31)
	var rose: StandardMaterial3D = s.m(Color("df285f"), 0.1, 0.5, 0.88)
	var ice: StandardMaterial3D = s.m(Color("5366ee"), 0.1, 0.5, 0.94)
	for row in 10:
		for col in 14:
			var x := 58.0 + col * 2
			var z := 38.0 + row * 2
			s.trim(x, x+1.96, z, z+1.96, 0.003, 0.018, vinyl)
			if row in [0,9] or col in [0,13] or (row + 2*col) % 7 == 0:
				s.trim(x+0.04, x+1.92, z+0.05, z+0.11, 0.019, 0.025, rose if col%3 else ice)
	for island in [Vector2(62,40), Vector2(62,56), Vector2(78,40), Vector2(78,56), Vector2(70,48)]:
		for edge in 4:
			var frame := Site.Facade.new(s.root, Vector3(island.x,0,island.y), edge*PI/2)
			var d := 1.51 if edge%2==0 else 2.01
			var w := 4 if edge%2==0 else 3
			frame.panel(0,0.62,d,w,1.17,0.04,rail)
			for n in 3:
				frame.panel(0,0.83+n*0.11,d+0.04,w,0.04,0.04,ice if edge%2 else rose)
			for n in w*5:
				frame.panel(-w*0.5+0.1+n*0.2,0.46,d+0.05,0.09,0.63,0.12,vinyl)
	s.trim(40, 100, z0 - 0.1, z0 - 0.05, 12.6, 12.9, blue)
	s.trim(40, 100, z0 - 0.1, z0 - 0.05, 8.6, 8.9, magenta)
	_marquee(s, "AFTERLIFE  NIGHTCLUB", Vector3(70, 10.8, z0 - 0.2), PI, Color(0.3, 0.6, 1.0))
	_marquee(s, "AFTERLIFE  NIGHTCLUB", Vector3(70, 10.8, z1 + 0.2), 0.0, Color(0.3, 0.6, 1.0))
	_roof_routes(s, x0, x1, z0, z1, stone)
	s.box(97, 103, 70, 71, ROOF, ROOF + 1.4, s.m(Color(0.12, 0.12, 0.15)))
	s.box(50, 58, 40, 41, ROOF, ROOF + 1.4, s.m(Color(0.12, 0.12, 0.15)))

# Roof plant belongs to Afterlife's service side. The existing stair gates,
# pickup and route across the deck remain open around both ends of the plant.
static func _afterlife_service(s: Site) -> void:
	var panel := s.m(Color("352b43"), 0.35, 0.71)
	var iron := s.m(Color("343744"), 0.42, 0.55)
	var black := s.m(Color("1a1922"), 0.28, 0.78)
	var violet := s.m(Color("9756ce"), 0.0, 0.46, 0.72)
	var red := s.m(Color("df694e"), 0.0, 0.5, 0.58)
	s.box(59, 80, 36, 50, ROOF, ROOF + 3.35, panel)
	s.trim(58.8, 80.2, 35.8, 50.2, ROOF + 3.32, ROOF + 3.60, iron)
	for x in [61.9, 68.1, 74.3]:
		s.trim(x - 1.7, x + 1.7, 38.5, 42.1, ROOF + 3.6, ROOF + 4.48, black)
		Site.Builder.add_detail_cylinder(s.root, "FanHousing", Vector3(x, ROOF + 4.53, 40.3), 1.20, 1.20, 0.13, iron)
		for fin in 5:
			Site.Builder.add_detail(s.root, "FanGrille", Vector3(x, ROOF + 4.62, 39.53 + fin * 0.38), Vector3(1.64, 0.06, 0.10), panel)
		s.trim(x - 0.48, x + 0.48, 42.1, 47.2, ROOF + 3.62, ROOF + 4.17, iron)
	# Three exhaust stacks and a rooftop broadcast rack mark the club from flight.
	for n in 3:
		var x := 63.0+6*n
		var height := 7.0+3.4*n
		var bottom := ROOF+3.58
		Site.Builder.add_detail_cylinder(s.root,"Chimney",Vector3(x,bottom+height/2,46),0.82,1.28,height,black)
		for k in 5:
			var r := 1.35-0.1*k
			Site.Builder.add_detail_cylinder(s.root,"Clamp",Vector3(x,bottom+height*(0.08+0.22*k),46),r,r,0.26,red if k==4 else iron)
		Site.Builder.add_detail_cylinder(s.root,"Cowl",Vector3(x,bottom+height,46),1.08,0.83,0.52,iron)
		Site.Builder.add_detail_cylinder(s.root,"Flue",Vector3(x,bottom+height+0.27,46),0.82,0.82,0.06,black)
		for edge: float in [-1,1]:
			var steel := Site.Facade.new(s.root,Vector3(x+edge*1.74,ROOF+3.6,43.6))
			steel.panel(0,4.1,0,0.25,8.2,0.32,iron)
			steel.panel(0,2.14,0,0.22,5.1,0.2,iron,edge*0.57)
	Architecture.screen(s,Vector3(69,ROOF+9,43),PI,Vector2(16.3,5.9),1,"404  /  FM","AFTERLIFE RADIO")
	var frame := Site.Facade.new(s.root, Vector3(69.5, ROOF, 50.0))
	frame.panel(0, 3.02, 0.13, 20.6, 0.16, 0.28, violet)
	frame.sign_text("AFTERLIFE  /  AIR HANDLING 03", Vector3(0, 2.45, 0.14), 0.46, Color("d4b5fa"))
	for x in [-8.7, -5.5, 5.5, 8.7]:
		frame.panel(x, 1.42, 0.13, 2.44, 2.23, 0.25, black)
		for slat in 7:
			frame.panel(x, 0.54 + slat * 0.275, 0.27, 2.21, 0.078, 0.11, iron)
		frame.panel(x + 1.15, 2.69, 0.18, 0.20, 0.13, 0.22, red)
	for x in [38.0, 96.0]:
		for z in [27.5, 67.0]:
			s.trim(x - 1.50, x + 1.50, z - 0.045, z + 0.045, ROOF + 0.015, ROOF + 0.038, violet)
	for x in [42.0, 90.0]:
		var exit := Site.Facade.new(s.root, Vector3(x, ROOF, 57), PI / 2 if x < 60.0 else -PI / 2)
		exit.panel(0, 0.86, 0, 2.6, 1.72, 0.18, iron)
		exit.sign_text("STAIR / STREET", Vector3(0, 1.45, 0.10), 0.28, Color("f5b2a6"))
	for pair in [["roof_service_w", Vector3(30, ROOF + 0.2, 59)], ["roof_service_s", Vector3(46, ROOF + 0.2, 63)],
			["roof_service_e", Vector3(88, ROOF + 0.2, 59)], ["roof_service_n", Vector3(95, ROOF + 0.2, 34)],
			["roof_service_out", Vector3(109, ROOF + 0.2, 34)], ["roof_service_mid", Vector3(110, MEZ + 0.2, 59)]]:
		s.node(pair[0], pair[1])
	s.node("roof_service_e_street", Vector3(118.4, 0.2, 47))
	s.node("roof_service_e_approach", Vector3(118.4, 0.2, 26))
	s.node("roof_service_e_foot", Vector3(114, 0.2, 27))
	s.node("roof_service_e_mez", Vector3(114, MEZ + 0.2, 50))
	s.node("roof_service_e_head", Vector3(110, ROOF + 0.2, 38))
	s.node("roof_service_w_foot", Vector3(26, 0.2, 69))
	s.node("roof_service_w_mez", Vector3(26, MEZ + 0.2, 46))
	s.node("roof_service_w_turn", Vector3(30, MEZ + 0.2, 36.5))
	s.node("roof_service_w_head", Vector3(30, ROOF + 0.2, 58))
	s.node("roof_service_w_street", Vector3(19.5, 0.2, 73.0))
	s.chain(["k_e", "roof_service_e_street", "roof_service_e_approach", "roof_service_e_foot", "roof_service_e_mez", "roof_service_mid", "roof_service_e_head", "roof_service_out",
		"roof_service_n", "roof_service_e", "roof_service_s", "roof_service_w", "roof_service_w_head", "roof_service_w_turn",
		"roof_service_w_mez", "roof_service_w_foot", "roof_service_w_street", "mid_far"])
	for x in [63.8, 75.0]:
		s.trim(x - 0.37, x + 0.37, 43.8, 45.7, ROOF + 3.60, ROOF + 5.7, iron)
		s.trim(x - 0.56, x + 0.56, 43.62, 45.88, ROOF + 5.65, ROOF + 5.83, black)
		s.trim(x - 0.40, x + 0.40, 43.72, 43.88, ROOF + 5.34, ROOF + 5.45, red)
	for z in range(53, 69, 3):
		s.trim(55.5, 55.67, z, z + 1.7, ROOF + 0.015, ROOF + 0.035, red)
		s.trim(83.5, 83.67, z, z + 1.7, ROOF + 0.015, ROOF + 0.035, red)
	s.root.set_meta("vice_afterlife_plant", [Vector3(85, ROOF + 0.25, 57), Vector3(67, ROOF + 3.0, 46)])

static func _marquee(s, text: String, at: Vector3, yaw: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 2.6 / 96.0
	label.outline_size = 20
	label.modulate = color.lerp(Color.WHITE, 0.3)
	label.outline_modulate = color.darkened(0.65)
	label.double_sided = false
	label.position = at
	label.rotation.y = yaw
	s.root.add_child(label)

static func _skywalk(s, stone, cold) -> void:
	s.box(-25, 2, -50, -46, MEZ - 0.4, MEZ, stone)
	s.box(-2, 2, -50, 35, MEZ - 0.4, MEZ, stone)
	s.box(2, 34, 31, 35, MEZ - 0.4, MEZ, stone)
	s.box(-0.5, 0.5, -26, -25, 0, MEZ - 0.4, stone)
	s.box(-0.5, 0.5, 25, 26, 0, MEZ - 0.4, stone)
	# Enclose the central span with tied steel arches, leaving Cable Steps open.
	var truss: StandardMaterial3D = s.m(Color("234156"),0.38,0.51)
	var edge: StandardMaterial3D = s.m(Color("7ac2c6"),0,0.5,0.7)
	for z in range(-44,31,5):
		var f := Site.Facade.new(s.root,Vector3(0,MEZ,z))
		for side: float in [-1,1]:
			if side>0 and z in [16,21]:
				continue
			f.panel(side*2.14,1.33,0,0.21,2.91,0.26,truss)
			f.panel(side*1.77,3.04,0,1.27,0.22,0.28,truss,-side*0.74)
			f.panel(side*2.12,-0.28,2.5,0.22,0.41,5,edge)
		f.panel(0,3.46,0,3,0.22,0.25,truss)
		f.panel(0,3.58,2.5,2.94,0.12,5,truss)
		if z%3==0:
			f.panel(0,3.28,0,2.8,0.1,0.23,edge)
	for z in range(-40, 31, 14):
		s.trim(-2.0, 2.0, z, z + 1, MEZ + 2.6, MEZ + 2.7, cold)

# Halfway between Golden Orbit and Afterlife. This branch joins the
# existing skywalk away from the boulevard and lands on the south footpath.
static func _cable_steps(s: Site) -> void:
	var steel := s.m(Color("333b48"), 0.56, 0.52)
	var rail: StandardMaterial3D = s.m(Color("222530"), 0.36, 0.61)
	var orange := s.m(Color("dc8e55"), 0.0, 0.49, 0.84)
	var cyan := s.m(Color("72bfca"), 0.0, 0.54, 0.49)
	var foot := Vector3(10.5, 0, 45)
	var landing := Vector3(10.5, MEZ, 23)
	s.box(2, 12.8, 16.2, 20.4, MEZ - 0.26, MEZ, steel)
	s.box(8.25, 12.8, 20.4, 23, MEZ - 0.26, MEZ, steel)
	s.flight("CableSteps", foot, landing, 3.6, steel)
	for x in [8.43, 12.57]:
		s.box(x - 0.07, x + 0.07, 20.4 if x < 10.5 else 16.2, 23.0, MEZ, MEZ + 1.06, rail)
		var side := -1.0 if x < 10.5 else 1.0
		var pose := Vector3(atan2(8.0, 22.0), 0, 0)
		var rail_mid := (foot + landing) * 0.5 + Vector3(side * 1.78, 0, 0)
		for height in [0.30, 0.89]:
			Site.Builder.add_box(s.root, "CableStairRail", rail_mid + Vector3.UP * height,
				Vector3(0.17, 0.25, foot.distance_to(landing)), rail, pose)
		for i in 11:
			var u := float(i) / 10.0
			var at := foot.lerp(landing, u) + Vector3(side * 1.82, 0.53, 0)
			s.trim(at.x - 0.052, at.x + 0.052, at.z - 0.15, at.z + 0.15, at.y - 0.48, at.y + 0.48, rail)
			s.trim(at.x - 0.076, at.x + 0.076, at.z - 0.11, at.z + 0.11, at.y + 0.45, at.y + 0.5, orange if i % 2 else cyan)
	s.box(2, 12.8, 16.2, 16.36, MEZ, MEZ + 1.05, rail)
	s.box(2, 8.25, 20.24, 20.4, MEZ, MEZ + 1.05, rail)
	for x in [8.28, 12.72]:
		s.box(x - 0.15, x + 0.15, 18.9, 19.25, 0, MEZ - 0.28, steel)
	s.trim(2.0, 12.6, 16.08, 16.2, MEZ - 0.24, MEZ - 0.1, cyan)
	s.trim(8.4, 12.6, 19.55, 19.66, MEZ + 2.55, MEZ + 2.68, orange)
	for x in [8.32, 12.68]:
		s.trim(x - 0.06, x + 0.06, 19.59, 19.71, MEZ + 1.0, MEZ + 2.68, steel)
	var street := Site.Facade.new(s.root, Vector3(10.5, 0, 44.92))
	street.panel(0, 3.2, 0, 3.86, 0.75, 0.23, rail)
	for x in [-1.85, 1.85]:
		street.panel(x, 1.49, 0, 0.12, 2.99, 0.18, steel)
	street.sign_text("CABLE STEPS  /  SKYWALK", Vector3(0, 3.22, 0.14), 0.31, Color("ffd99c"))
	var upper := Site.Facade.new(s.root, Vector3(10.5, MEZ, 19.7))
	upper.sign_text("AFTERLIFE  /  STREET EXIT", Vector3(0, 2.37, 0.12), 0.3, Color("bedeea"))
	s.node("cable_foot", foot + Vector3(0, 0.2, 1.4))
	s.node("cable_landing", landing + Vector3(0, 0.2, -1))
	s.node("cable_turn", Vector3(10.5, MEZ + 0.2, 18.25))
	s.node("cable_skywalk", Vector3(0, MEZ + 0.2, 18.25))
	s.chain(["mid_far", "cable_foot", "cable_landing", "cable_turn", "cable_skywalk"])
	# Insert the branch into the existing skywalk edge so incoming routes
	# turn on the deck instead of cutting diagonally over open space.
	s.edges.erase(["sk_b", "sk_c"])
	s.chain(["sk_b", "cable_skywalk", "sk_c"])
	s.pickups.append({"pos": Vector3(7.15, MEZ + 0.8, 17.32), "kind": "health"})
	s.root.set_meta("vice_cable_street", [Vector3(10.5, 0.25, 54), Vector3(10.5, MEZ + 1.5, 20)])
	s.root.set_meta("vice_cable_view", [Vector3(10.2, MEZ + 0.22, 18.5), Vector3(-12.0, 17.0, -34.0)])

static func _pools(s, mat: StandardMaterial3D) -> void:
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var cx := 150.0 * sx
		var cz := 115.0 if k == 0 else -115.0
		# Courtyard x cx-19..cx+19, z cz-15..cz+15. A vehicle gap in the wall facing the boulevard,
		# a foot door in the wall facing the middle.
		var out_x := cx + 19.0 * sx
		var in_x := cx - 19.0 * sx
		Site.Builder.add_wall(s.root, "PoolOut", "x", minf(out_x, out_x + 0.5), maxf(out_x, out_x + 0.5), cz - 15, cz + 15, 0, 6, [{"lo": cz - 7.0, "hi": cz + 7.0, "top": 6.0}], mat)
		Site.Builder.add_wall(s.root, "PoolIn", "x", minf(in_x, in_x - 0.5), maxf(in_x, in_x - 0.5), cz - 15, cz + 15, 0, 6, [{"lo": cz + 8.0, "hi": cz + 12.0, "top": 3.4}], mat)
		s.box(cx - 19, cx + 19, cz - 15.5, cz - 15, 0, 6, mat)
		s.box(cx - 19, cx + 19, cz + 15, cz + 15.5, 0, 6, mat)
		var yaw := PI * 0.5 if k == 0 else -PI * 0.5   # forward is -z at yaw 0: west for the west pool
		s.vspawns.append({"kind": "car", "pos": Vector3(cx, 0, cz), "yaw": yaw})
		s.vspawns.append({"kind": "bike", "pos": Vector3(cx, 0, cz - 8.0), "yaw": yaw})
		s.vspawns.append({"kind": "bike", "pos": Vector3(cx, 0, cz + 8.0), "yaw": yaw})
		for p in [Vector2(-10, -11), Vector2(10, -11), Vector2(-10, 11), Vector2(10, 11)]:
			s.spawns.append(Vector3(cx + p.x, 0.2, cz + p.y))

static func _loot(s) -> void:
	var hubs := [Vector3(-90, 0.2, -30), Vector3(92, 0.2, 40), Vector3(-45, 0.2, -110), Vector3(45, 0.2, 110)]
	var west: Array = s.spawns.slice(0, 4)
	var east: Array = s.spawns.slice(4, 8)
	s.spawns = [west[0], east[0], west[1], east[1], west[2], east[2], west[3], east[3]] + hubs
	# Guaranteed guns at both motor pools, the outer loop, bypass and interior routes.
	# Keep the rotating pool separate so two guns never share one pickup.
	s.spots.clear() # sewer chambers already have fixed loot
	for pair in [
		["nailer", Vector3(-140, 0.8, 115)], ["nailer", Vector3(140, 0.8, -115)],
		["arc", Vector3(-130, 0.8, 125)], ["arc", Vector3(130, 0.8, -105)],
		["plasma", Vector3(-90, 0.8, -145)], ["plasma", Vector3(90, 0.8, 145)],
		["grenade", Vector3(-180, 0.8, -65)], ["grenade", Vector3(180, 0.8, 65)],
		["saw", Vector3(-78, TUN + 0.8, 86)], ["glaive", Vector3(78, TUN + 0.8, 86)],
		["laser", Vector3(-59, 0.8, -45)], ["sticky", Vector3(86, 0.8, 50)],
		["thump", Vector3(0, MEZ + 0.8, 0)], ["rail", Vector3(-130, 0.8, 0)],
		["arc", Vector3(-90, 0.8, -66)], ["plasma", Vector3(95, 0.8, 66)],
		["shotgun", Vector3(-30, MEZ + 0.8, -30)], ["rail", Vector3(0, TUN + 0.8, 85)],
		["laser", Vector3(130, 0.8, 0)], ["nailer", Vector3(-45, 0.8, -110)],
		["grenade", Vector3(45, 0.8, 110)], ["sniper", Vector3(0, MEZ + 0.8, 33)],
		["thump", Vector3(0, MEZ + 0.8, -20)], ["saw", Vector3(-160, 0.8, -145)],
		["sticky", Vector3(160, 0.8, 145)], ["glaive", Vector3(112, 0.8, -62)]]:
		s.pickups.append({"pos": pair[1], "kind": pair[0], "fixed": true})
	for p in [Vector3(-20, 0.8, -42), Vector3(60, 0.8, 90), Vector3(112, 0.8, 48),
			Vector3(-60, 0.8, 60), Vector3(-20, 0.8, -30), Vector3(20, 0.8, 15),
			Vector3(-50, TUN + 0.8, 86), Vector3(50, TUN + 0.8, 86), Vector3(12, 0.8, 70),
			Vector3(-90, 0.8, 0), Vector3(90, 0.8, 0), Vector3(40, MEZ + 0.8, 68)]:
		s.spots.append(p)
	s.pickups.append({"pos": Vector3(-101, ROOF + 0.8, -73), "kind": "sniper", "fixed": true})
	s.pickups.append({"pos": Vector3(102, ROOF + 0.8, 68), "kind": "rail", "fixed": true})
	s.pickups.append({"pos": Vector3(-30, MEZ + 0.8, -60), "kind": "launcher", "fixed": true})
	s.pickups.append({"pos": Vector3(70, 0.8, 30), "kind": "shotgun", "fixed": true})
	s.pickups.append({"pos": Vector3(-68, 0.8, -85), "kind": "health"})
	s.pickups.append({"pos": Vector3(93, 0.8, 82), "kind": "health"})
	s.pickups.append({"pos": Vector3(40, 0.8, 100), "kind": "health"})
	s.pickups.append({"pos": Vector3(-80, 0.8, -30), "kind": "ammo"})
	s.pickups.append({"pos": Vector3(40, MEZ + 0.8, 48), "kind": "ammo"})

static func _graphs(s) -> void:
	# ---- vehicles: three levels. Surface nodes sit at 0.3, bypass nodes at -7.7.
	for p in [["n_w", -160, 0.3, -145], ["n_m", 0, 0.3, -145], ["n_e", 160, 0.3, -145], ["ne1", 180, 0.3, -125], ["e_p", 180, 0.3, -115],
			["e_0", 180, 0.3, 0], ["e_85", 180, 0.3, 85], ["se1", 180, 0.3, 125], ["s_e", 160, 0.3, 145], ["s_m", 0, 0.3, 145], ["s_w", -160, 0.3, 145],
			["sw1", -180, 0.3, 125], ["w_p", -180, 0.3, 115], ["w_85", -180, 0.3, 85], ["w_0", -180, 0.3, 0], ["nw1", -180, 0.3, -125],
			["cs_w", -90, 0.3, 0], ["cs_m", 0, 0.3, 0], ["cs_e", 90, 0.3, 0],
			["pt_w", -165, 0.3, 85], ["rt_w", -150, 0.3, 85], ["rb_w", -114, TUN + 0.3, 85], ["tun_m", 0, TUN + 0.3, 85], ["rb_e", 114, TUN + 0.3, 85],
			["rt_e", 150, 0.3, 85], ["pt_e", 165, 0.3, 85],
			["pw_in", -150, 0.3, 115], ["pw_out", -172, 0.3, 115], ["pe_in", 150, 0.3, -115], ["pe_out", 172, 0.3, -115]]:
		s.vnode(p[0], Vector3(p[1], p[2], p[3]))
	s.vchain(["n_w", "n_m", "n_e", "ne1", "e_p", "e_0", "e_85", "se1", "s_e", "s_m", "s_w", "sw1", "w_p", "w_85", "w_0", "nw1", "n_w"])
	s.vchain(["w_0", "cs_w", "cs_m", "cs_e", "e_0"])
	s.vchain(["w_85", "pt_w", "rt_w", "rb_w", "tun_m", "rb_e", "rt_e", "pt_e", "e_85"])
	s.vchain(["pw_in", "pw_out", "w_p"])
	s.vchain(["pe_in", "pe_out", "e_p"])
	# ---- on foot
	var flat := {
		"pw_a": [-160, 104], "pw_b": [-140, 104], "pw_c": [-160, 126], "pw_d": [-140, 126], "pw_door": [-130, 125],
		"pe_a": [160, -126], "pe_b": [140, -126], "pe_c": [160, -104], "pe_d": [140, -104], "pe_door": [130, -105],
		"c_lobby": [-80, -30], "c_mid": [-59, -45], "c_s1": [-82, -17], "c_s2": [-49, -17], "c_rear": [-68, -80], "c_alley": [-68, -90],
		"e_n": [112, -62], "e_m": [112, -20], "c_out_e": [-20, -42], "c_out_s": [-65, -12], "st_a_b": [-58, -30], "st_b_b": [-58, -66],
		"k_floor": [74, 48], "k_mid": [86, 50], "k_n": [63, 18], "k_s": [93, 78], "k_e": [112, 48], "k_w": [66, 28], "k_stair_a": [67, 28], "k_stair_b": [67, 68],
		"mid_n": [-20, -30], "mid_s": [20, 15], "alley": [93, 88], "garage_n": [40, 100], "garage_s": [-40, 100],
		"plaza": [0, -12], "e_side": [130, 0], "w_side": [-130, 0], "south_w": [-60, 60], "south_e": [60, 90], "k_se": [112, 80], "mid_far": [12, 70], "c_q": [-60, -23], "c_q2": [-49, -23], "cr_e_side": [-22, -73], "cr_e_app": [-17, -75], "ne_c": [-18, -95], "cas_sw": [-113, -12],
		"north_x": [-45, -110], "south_x": [45, 110]}
	for id in flat:
		s.node(id, Vector3(flat[id][0], 0.2, flat[id][1]))
	s.node("st_a_t", Vector3(-37, MEZ + 0.2, -30))
	s.node("st_b_t", Vector3(-37, MEZ + 0.2, -66))
	s.node("mez_c", Vector3(-31, MEZ + 0.2, -48))
	s.node("sk_a", Vector3(-10, MEZ + 0.2, -48))
	s.node("sk_b", Vector3(0, MEZ + 0.2, -20))
	s.node("sk_c", Vector3(0, MEZ + 0.2, 33))
	s.node("sk_d", Vector3(24, MEZ + 0.2, 33))
	s.node("bal_c", Vector3(40, MEZ + 0.2, 33))
	s.node("kst_a_t", Vector3(46, MEZ + 0.2, 28))
	s.node("kst_b_t", Vector3(46, MEZ + 0.2, 68))
	s.node("bal_s", Vector3(40, MEZ + 0.2, 68))
	# Underground: a lane-side path, kept to its own level.
	for id in [["u_w", -100], ["u_wm", -50], ["u_m", 0], ["u_em", 50], ["u_e", 100]]:
		s.node(id[0], Vector3(id[1], TUN + 0.2, 86))
	s.node("u_sw_b", Vector3(-9, TUN + 0.2, 94))
	s.node("u_sw_a", Vector3(-10, TUN + 0.2, 90))
	s.node("u_se_a", Vector3(10, TUN + 0.2, 90))
	s.node("u_se_b", Vector3(9, TUN + 0.2, 94))
	s.node("u_sw_t", Vector3(-28, 0.2, 94))
	s.node("u_se_t", Vector3(28, 0.2, 94))
	s.chain(["pw_a", "pw_c", "pw_d", "pw_b", "pw_a"])
	s.chain(["pw_d", "pw_door", "south_w", "garage_s", "u_sw_t"])
	s.chain(["pe_a", "pe_c", "pe_d", "pe_b", "pe_a"])
	s.chain(["pe_c", "pe_door", "e_n", "e_m", "e_side", "k_e"])
	s.chain(["u_w", "u_wm", "u_m", "u_em", "u_e"])
	s.chain(["u_m", "u_sw_a", "u_sw_b", "u_sw_t"])
	s.chain(["u_m", "u_se_a", "u_se_b", "u_se_t", "garage_n"])
	s.chain(["garage_s", "garage_n"])
	s.chain(["garage_n", "south_e", "alley", "k_s"])
	s.chain(["k_s", "k_mid", "k_floor"])
	s.chain(["c_alley", "c_rear", "c_mid", "c_q", "c_lobby", "c_s1", "c_out_s", "plaza"])
	s.chain(["c_mid", "c_q", "c_q2", "c_s2", "c_out_s"])
	s.chain(["c_mid", "st_a_b", "st_a_t", "mez_c", "st_b_t", "st_b_b", "c_mid"])
	s.chain(["mez_c", "sk_a", "sk_b", "sk_c", "sk_d", "bal_c", "kst_a_t", "bal_s", "kst_b_t"])
	s.chain(["kst_a_t", "k_stair_a", "k_floor", "k_stair_b", "kst_b_t"])
	s.chain(["k_floor", "k_w", "k_n", "mid_s", "plaza"])
	s.chain(["plaza", "mid_n", "c_out_e", "c_mid"])
	s.chain(["k_floor", "k_e", "k_se", "k_s"])
	s.chain(["plaza", "w_side", "pw_door"])
	s.chain(["mid_n", "ne_c", "north_x", "c_alley"])
	s.chain(["mid_s", "mid_far", "south_x", "garage_n"])
	# Roofs, by the outside stairs: node the foot, the first landing, the roof landing and the perch.
	s.node("cr_w_foot", Vector3(-113, 0.2, -25))
	s.node("cr_w_land", Vector3(-113, MEZ + 0.2, -52))
	s.node("cr_w_roof", Vector3(-109, ROOF + 0.2, -30))
	s.node("cr_perch", Vector3(-101, ROOF + 0.2, -73))
	s.node("cr_e_foot", Vector3(-17, 0.2, -71))
	s.node("cr_e_land", Vector3(-17, MEZ + 0.2, -45))
	s.node("cr_e_roof", Vector3(-21, ROOF + 0.2, -66))
	s.chain(["c_out_e", "cr_e_side", "cr_e_app", "cr_e_foot"])
	s.chain(["c_out_s", "cas_sw", "cr_w_foot"])
	s.chain(["cr_w_foot", "cr_w_land", "cr_w_roof", "cr_perch", "cr_e_roof"])
	s.node("cr_mid", Vector3(-63, ROOF + 0.2, -55))
	s.chain(["cr_w_roof", "cr_mid", "cr_e_roof"])
	s.chain(["cr_e_foot", "cr_e_land", "cr_e_roof"])
