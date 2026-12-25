extends RefCounted
# BLACKWATER LOCK: a night-time flood-control complex, 480 m by 380 m of play. Banks at 0 m, a drained
# chamber at -10 m, a maintenance gantry and pump-house roofs at 6 m. Original layout for the car,
# the bike and people on foot.
#
#   x west (-) to east (+), z north (-) to south (+).
#
#   upper crossing  a 16 m crest bridge on z = -65 from bank to bank, parapets both sides
#   lower crossing  a 14 m road on z = 65 on the chamber floor, reached by a 44 m ramp (12.8 deg)
#                   down from each bank
#   bank roads      x = +-190 joining the two crossings: a complete loop in both directions
#   pump houses     (-85, 0) and (85, 0): two doors each onto the chamber floor, a recovery inside,
#                   a roof at 6 m that the gantry joins
#   gantry          5 m wide at 6 m along z = 0, stairs down to each bank
#   motor pools     (-195, 105) and (195, -105): walled yards, a car and two bikes each, a service
#                   lane to the bank road and a separate foot door toward the chamber

const Props := preload("res://destruction/props.gd")
const Site := preload("res://arena_site.gd")
const Art := preload("res://arena_art.gd")
const EDGE := Vector2(236.0, 186.0)
const FLOOR := -10.0
const GANTRY := 6.0

static func grade() -> Dictionary:
	return {
		"sky_energy": 1.0, "ambient": Color(0.68, 0.80, 0.88), "fog": Color(0.13, 0.22, 0.26), "fog_density": 0.0017,
		"exposure": 1.42, "glow": 0.6, "light_a": Color(0.82, 0.92, 1.0), "light_energy": 1.7,
		"light_rotation": Vector3(-40.0, 140.0, 0.0),
		# Moonlight over pumped concrete: the cold blue is the whole read.
		"identity": 0.6, "exposure_mul": 0.94, "key_mul": 0.9, "sky_mul": 0.62,
	}

static func sky() -> Texture2D:
	return Art.sky("blackwater")

static func build(root: Node3D) -> Dictionary:
	var s := Site.new()
	s.root = root
	var root_node := root
	var conc := s.m(Color(0.24, 0.25, 0.26))
	var wet := s.m(Color(0.13, 0.14, 0.16), 0.2, 0.55)
	var rust := s.m(Color(0.30, 0.17, 0.11), 0.5, 0.6)
	var red := s.m(Color(1.0, 0.12, 0.08), 0.0, 0.4, 2.0)
	var white := s.m(Color(0.9, 0.92, 0.95), 0.0, 0.4, 1.4)
	# Banks and the chamber: the banks are thick, the chamber floor is its own slab.
	_bank(s, -1.0, wet, conc)
	_bank(s, 1.0, wet, conc)
	s.box(-160, 160, -190, -150, -12, 0, conc)
	s.box(-160, 160, 150, 190, -12, 0, conc)
	s.box(-160, 160, -150, 150, -14, FLOOR, wet)
	# Perimeter wall.
	s.box(-236, 236, -190, -186, 0, 12, conc)
	s.box(-236, 236, 186, 190, 0, 12, conc)
	s.box(-240, -236, -186, 186, 0, 12, conc)
	s.box(236, 240, -186, 186, 0, 12, conc)
	# Upper crossing: a crest bridge with parapets, and its red level markers.
	s.box(-160, 160, -73, -57, -1.0, 0, wet)
	s.box(-160, 160, -73, -72, 0, 1.2, conc)
	s.box(-160, 160, -58, -57, 0, 1.2, conc)
	for x in range(-140, 141, 40):
		s.trim(x - 0.3, x + 0.3, -72.6, -72.4, 1.2, 4.0, red)
	# Lower crossing and its two ramps (44 m of run for 10 m).
	s.ramp_x("LowerRampW", Vector3(-116, FLOOR, 65), Vector3(-160, 0, 65), 14.0, wet)
	s.ramp_x("LowerRampE", Vector3(116, FLOOR, 65), Vector3(160, 0, 65), 14.0, wet)
	for x in range(-100, 101, 25):
		s.trim(x - 0.3, x + 0.3, 56.0, 74.0, FLOOR, FLOOR + 0.03, white)
	# Pump houses on the chamber floor: a door in the north wall and one in the south, roof flush with the gantry.
	for sx in [-1.0, 1.0]:
		var cx: float = 85.0 * sx
		var door := [{"lo": cx - 2.5, "hi": cx + 2.5, "top": FLOOR + 3.4}]
		Site.Builder.add_wall(root_node, "PumpN", "z", -15.0, -14.4, cx - 18, cx + 18, FLOOR, GANTRY - 0.4, door, conc)
		Site.Builder.add_wall(root_node, "PumpS", "z", 14.4, 15.0, cx - 18, cx + 18, FLOOR, GANTRY - 0.4, door, conc)
		s.box(cx - 18, cx - 17.4, -15, 15, FLOOR, GANTRY - 0.4, conc)
		s.box(cx + 17.4, cx + 18, -15, 15, FLOOR, GANTRY - 0.4, conc)
		s.box(cx - 18, cx + 18, -15, 15, GANTRY - 0.4, GANTRY, rust)
		s.trim(cx - 18, cx + 18, -15.05, -14.95, 2.0, 2.3, red)
		# Keep the long centre line of each pump hall open for its two doors and the vehicle aisle.
	# Maintenance gantry, 5 m wide, with stairs down to each bank and structural screens.
	s.box(-160, 160, -2.5, 2.5, GANTRY - 0.4, GANTRY, rust)
	s.flight("GantryStairsW", Vector3(-176, 0, 0), Vector3(-160, GANTRY, 0), 3.5, rust)
	s.flight("GantryStairsE", Vector3(176, 0, 0), Vector3(160, GANTRY, 0), 3.5, rust)
	for x in [-130.0, -40.0, 40.0, 130.0]:
		s.box(x - 0.4, x + 0.4, -2.5, 0.0, GANTRY, GANTRY + 2.4, rust)
		s.box(x - 0.4, x + 0.4, 0.0, 2.5, GANTRY, GANTRY + 0.9, rust)
	for x in range(-150, 151, 30):
		s.trim(x - 0.4, x + 0.4, -2.5, 2.5, GANTRY + 0.0, GANTRY + 0.04, white)
	# The inspection alcove at the chamber's north end.
	s.box(-9, -8, -150, -140, FLOOR, FLOOR + 4.0, conc)
	s.box(8, 9, -150, -140, FLOOR, FLOOR + 4.0, conc)
	# Bank cover on the verges, off every lane.
	for p in [Vector2(215, -30), Vector2(215, 30), Vector2(-215, -30), Vector2(-215, 30), Vector2(172, -100), Vector2(-172, 100), Vector2(172, 100), Vector2(-172, -100)]:
		s.box(p.x - 2.5, p.x + 2.5, p.y - 1.0, p.y + 1.0, 0, 1.3, conc)
	for p in [Vector2(-60, 30), Vector2(60, -30), Vector2(0, 40), Vector2(-120, 30), Vector2(120, -30)]:
		s.box(p.x - 2.0, p.x + 2.0, p.y - 1.0, p.y + 1.0, FLOOR, FLOOR + 1.3, conc)
	# Gates: two monumental slabs at the chamber's ends, for the skyline.
	s.trim(-30, 30, -149.5, -146, FLOOR, 8.0, rust)
	s.trim(-30, 30, 146, 149.5, FLOOR, 8.0, rust)
	# Lamp posts on the crest parapets and the outer verges: height for the eye, nothing to snag on.
	var pole := s.m(Color(0.12, 0.13, 0.15), 0.5, 0.5)
	var posts: Array = []
	for x in range(-140, 141, 40):
		posts.append_array([Vector3(x + 20, 1.2, -72.5), Vector3(x + 20, 1.2, -57.5)])
	for z in range(-150, 151, 50):
		posts.append_array([Vector3(-231, 0, z), Vector3(231, 0, z)])
	for x in range(-140, 141, 56):
		posts.append_array([Vector3(x, FLOOR, -149), Vector3(x, FLOOR, 149)])
	for p: Vector3 in posts:
		var tall := 16.0 if p.y < 0.0 else 8.0
		var mark := Props.begin(s)
		s.trim(p.x - 0.15, p.x + 0.15, p.z - 0.15, p.z + 0.15, p.y, p.y + tall, pole)
		s.trim(p.x - 0.7, p.x + 0.7, p.z - 0.4, p.z + 0.4, p.y + tall, p.y + tall + 0.35, white)
		Props.end(mark, "lamp", [], true)
	_superstructure(s)
	_chamber_works(s)
	_weather(s)
	_lock_marks(s)
	_bank_plant(s)
	_standing_water(s)
	_pools(s, conc)
	_graphs(s)
	_loot(s)
	for p in [Vector3(0, 4, -65), Vector3(0, -5, 65), Vector3(-85, -3, 0), Vector3(85, -3, 0), Vector3(-195, 5, 105), Vector3(195, 5, -105), Vector3(0, 9, 0), Vector3(-190, 6, 0), Vector3(190, 6, 0)]:
		Builder_fill(s, p)
	var fence := Site.Builder.Fence.new()
	fence.name = "Fence"
	fence.half = EDGE
	fence.top = 60.0
	root.add_child(fence)
	Art.dress(root, "blackwater", Site.road_segments(s.vnodes, s.vedges))
	_lockworks(s)
	_sluice_gear(s)
	_pump_machinery(s)
	_bank_gear(s)
	_backdrop(s)
	Site.join_static(root, 160.0)
	preload("res://industry_life.gd").build(root, false)
	preload("res://blackwater_works.gd").build(root, s)
	return s.info(-24.0)

# A bank with its drainage gallery cut into it: two passages in from the chamber floor, a low hall
# behind them, and one shaft up to the open. The east bank is the west one turned half round.
# What is in the halls is in blackwater_works.gd.
static func _bank(s: Site, side: float, wet: StandardMaterial3D, conc: StandardMaterial3D) -> void:
	var cut := func(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D) -> void:
		if side < 0.0:
			s.box(x0, x1, z0, z1, y0, y1, mat)
		else:
			s.box(-x1, -x0, -z1, -z0, y0, y1, mat)
	cut.call(-240.0, -160.0, -190.0, -34.0, -12.0, 0.0, wet)
	cut.call(-240.0, -160.0, 14.0, 190.0, -12.0, 0.0, wet)
	cut.call(-240.0, -222.0, -34.0, 14.0, -12.0, 0.0, wet)
	cut.call(-222.0, -160.0, -34.0, 14.0, -12.0, FLOOR, wet)
	cut.call(-190.0, -160.0, -26.0, 6.0, FLOOR, -5.0, conc)
	# The roof, in four pieces round the shaft.
	cut.call(-203.0, -160.0, -34.0, 14.0, -5.0, 0.0, wet)
	cut.call(-222.0, -209.0, -34.0, 14.0, -5.0, 0.0, wet)
	cut.call(-209.0, -203.0, -34.0, -13.0, -5.0, 0.0, wet)
	cut.call(-209.0, -203.0, -7.0, 14.0, -5.0, 0.0, wet)

# Whether a mark on a chamber wall would hang across a gallery mouth.
static func mouth(side: float, z: float, room := 0.0) -> bool:
	var at := -z * side
	return (at > -34.0 - room and at < -26.0 + room) or (at > 6.0 - room and at < 14.0 + room)

# Face plates stay on the existing gate slabs. Put the lifting machinery
# behind the perimeter so the bank between the gate and wall stays playable.
static func _lockworks(s: Site) -> void:
	var iron := s.m(Color("283440"), 0.55, 0.55)
	var zinc := s.m(Color("82949a"), 0.45, 0.47)
	var ochre := s.m(Color("c07931"), 0.38, 0.63)
	var tide := s.m(Color("1c3539"), 0.15, 0.38)
	var lamp := s.m(Color("ffaf53"), 0.0, 0.4, 1.45)
	var cold := s.m(Color("bceaf0"), 0.0, 0.4, 1.25)
	for side: float in [-1.0, 1.0]:
		var yaw := PI if side > 0 else 0.0
		var gate := Site.Facade.new(s.root, Vector3(0, FLOOR, side * 146), yaw)
		var lift := Site.Facade.new(s.root, Vector3(0, 0, side * 202), yaw)
		lift.panel(0, 33, 0, 84, 6, 9, iron)
		lift.panel(0, 35, 4.6, 84, 0.7, 0.4, ochre)
		for x in range(-36, 37, 6):
			lift.panel(x, 32.1, 4.6, 4.9, 1.6, 0.25, cold if x % 18 == 0 else zinc)
		for k: float in [-1.0, 1.0]:
			lift.panel(k * 32, 21, 0, 13, 42, 15, zinc)
			lift.panel(k * 32, 23, 7.5, 8, 36, 1, iron)
			lift.panel(k * 32, 38, 8, 5, 0.55, 0.5, lamp)
			gate.panel(k * 28, 9, 0.12, 4, 18, 0.32, iron)
			gate.panel(k * 28, 9, 0.32, 1.8, 18, 0.16, ochre)
			for i in 8:
				gate.panel(k * 28, 2 * i + 1, 0.44, 1.55 if i % 2 == 0 else 0.8, 0.28, 0.12, cold)
		for x in range(-24, 25, 8):
			gate.panel(x, 8.5, 0.06, 0.85, 17, 0.2, iron)
			gate.panel(x, 15, 0.23, 0.3, 2.4, 0.18, lamp)
		for y in [4, 9, 13, 17]:
			gate.panel(0, y, 0.22, 52, 0.65, 0.24, zinc)
		gate.panel(0, 11, 0.36, 16, 3.4, 0.24, iron)
		gate.sign_text("SLUICE  01" if side < 0 else "SLUICE  02", Vector3(0, 11, 0.51), 2.2, Color("f1dec0"))
		# Wet lower courses with uneven streaks left by the falling water.
		for x in range(-140, 141, 20):
			if absi(x) < 40:
				continue
			var wall := Site.Facade.new(s.root, Vector3(x, FLOOR, side * 150), yaw)
			wall.panel(0, 1.6, 0.025, 19.94, 3.2, 0.06, tide)
			wall.panel(0, 5, 0.1, 1.4, 10, 0.26, iron)
			for i in 4:
				var h := 0.3 + posmod(x + i * 7, 11) * 0.13
				wall.panel(-8 + i * 5, 3.2 + h * 0.5, 0.02, 0.45 + i * 0.46, h, 0.05, tide)
		for cx in [-85, 85]:
			var f := Site.Facade.new(s.root, Vector3(cx, FLOOR, side * 15), PI - yaw)
			f.panel(0, 15.2, 0.12, 36, 0.65, 0.38, iron)
			f.panel(0, 5, 0.16, 7.4, 2.7, 0.36, iron)
			f.sign_text("PUMP  W" if cx < 0 else "PUMP  E", Vector3(0, 5, 0.37), 1.2, Color("ffcb73"))
			f.panel(0, 3.62, 0.39, 5.5, 0.33, 0.2, lamp)
			for k: float in [-1.0, 1.0]:
				f.panel(k * 2.85, 1.85, 0.08, 0.64, 3.7, 0.2, ochre)
				f.panel(k * 10.6, 1.6, 0.03, 14.6, 3.2, 0.08, tide)
				f.panel(k * 16.5, 7.5, 0.14, 1.2, 15, 0.4, zinc)
				f.panel(k * 10, 9, 0.04, 10, 5, 0.16, iron)
				for i in 6:
					f.panel(k * 10, 7 + i * 0.75, 0.22, 9.5, 0.24, 0.38, zinc)
				f.panel(k * 10, 11.1, 0.19, 8.8, 0.22, 0.18, cold)
		# Longitudinal girders and expansion joints below the crossing.
		var deck := Site.Facade.new(s.root, Vector3(0, 0, -65 + side * 8), PI - yaw)
		deck.panel(0, -0.53, 0.05, 320, 0.83, 0.12, iron)
		for x in range(-150, 151, 10):
			deck.panel(x, -0.53, 0.14, 0.45, 0.94, 0.19, zinc)
		var lower := Site.Facade.new(s.root, Vector3(0, FLOOR, 65 + side * 7))
		for x in range(-110, 111, 10):
			lower.panel(x, 0.015, 0, 8.5, 0.04, 0.32, ochre)
		for x in range(-150, 151, 30):
			var edge := Site.Facade.new(s.root, Vector3(x, GANTRY, side * 2.3))
			edge.panel(0, 0.015, 0, 28, 0.04, 0.22, ochre)
			edge.panel(0, -0.36, side * 0.2, 29.96, 0.48, 0.22, iron)

static func _cyl(s, label: String, at: Vector3, top_r: float, bot_r: float, h: float, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> void:
	Site.Builder.add_detail_cylinder(s.root, label, at, top_r, bot_r, h, mat, rot)

static func _label(s, text: String, at: Vector3, height: float, color: Color, yaw: float = 0.0) -> void:
	var f := Site.Facade.new(s.root, at, yaw)
	f.sign_text(text, Vector3.ZERO, height, color)

# Perimeter relief, bridge structure and chamber retaining walls. Built before ArenaArt.dress so the
# flood-weathered concrete surface covers it.
static func _superstructure(s: Site) -> void:
	var conc := s.m(Color(0.27, 0.29, 0.30))
	var dark := s.m(Color(0.11, 0.13, 0.14), 0.3, 0.7)
	var rust := s.m(Color(0.28, 0.16, 0.10), 0.5, 0.62)
	# Perimeter wall buttresses and a heavy coping along the top.
	for x in range(-210, 211, 30):
		for side: float in [-1.0, 1.0]:
			var za := side * 186.0
			var zb := side * 183.0
			s.trim(x - 1.0, x + 1.0, minf(za, zb), maxf(za, zb), 0.0, 9.0, conc)
			s.trim(x - 1.5, x + 1.5, minf(za, zb) - 0.4, maxf(za, zb) + 0.4, 8.7, 9.5, dark)
	for z in range(-165, 166, 30):
		for side: float in [-1.0, 1.0]:
			var xa := side * 236.0
			var xb := side * 233.0
			s.trim(minf(xa, xb), maxf(xa, xb), z - 1.0, z + 1.0, 0.0, 9.0, conc)
			s.trim(minf(xa, xb) - 0.4, maxf(xa, xb) + 0.4, z - 1.5, z + 1.5, 8.7, 9.5, dark)
	s.trim(-240.5, 240.5, -190.5, -185.5, 12.0, 12.9, conc)
	s.trim(-240.5, 240.5, 185.5, 190.5, 12.0, 12.9, conc)
	s.trim(-240.5, -235.5, -186.0, 186.0, 12.0, 12.9, conc)
	s.trim(235.5, 240.5, -186.0, 186.0, 12.0, 12.9, conc)
	for z in range(-180, 181, 20):
		s.trim(-236.05, -235.85, z - 0.4, z + 0.4, 1.0, 11.0, dark)
		s.trim(235.85, 236.05, z - 0.4, z + 0.4, 1.0, 11.0, dark)
	# Crest bridge: box girders under the deck, cross diaphragms, piers and cap beams.
	for z in [-70.5, -65.0, -59.5]:
		s.trim(-160, 160, z - 0.6, z + 0.6, -2.4, -1.0, rust)
	for x in range(-150, 151, 25):
		s.trim(x - 0.35, x + 0.35, -72.6, -57.4, -1.55, -1.0, dark)
	for x: float in [-95.0, -30.0, 30.0, 95.0]:
		s.box(x - 1.7, x + 1.7, -66.4, -63.6, FLOOR, -2.6, conc)
		s.trim(x - 2.4, x + 2.4, -67.0, -63.0, -2.8, -2.35, dark)
		s.trim(x - 0.9, x + 0.9, -66.0, -64.0, -2.4, -2.2, rust)
		for side: float in [-1.0, 1.0]:
			s.trim(x - 0.7, x + 0.7, -65.0 + side * 1.3 - 0.35, -65.0 + side * 1.3 + 0.35, -10.0, -8.4, dark)
	# Parapet handrail on the crest bridge.
	for z: float in [-72.18, -57.82]:
		s.trim(-160, 160, z - 0.06, z + 0.06, 1.85, 2.05, dark)
		s.trim(-160, 160, z - 0.05, z + 0.05, 1.35, 1.47, dark)
		for x in range(-158, 159, 8):
			s.trim(x - 0.07, x + 0.07, z - 0.07, z + 0.07, 1.2, 1.9, dark)
	# Bridgehead lifting towers, clear of the road.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var bx := sx * 153.0
			var bz := -65.0 + sz * 14.5
			s.box(bx - 5.0, bx + 5.0, bz - 4.0, bz + 4.0, 0.0, 11.5, conc)
			s.trim(bx - 5.4, bx + 5.4, bz - 4.4, bz + 4.4, 11.5, 12.1, dark)
			s.trim(bx - 3.2, bx + 3.2, bz - 4.3, bz + 4.3, 3.0, 3.5, rust)
			s.trim(bx - 0.5, bx + 0.5, bz - 4.25, bz - 4.0, 0.0, 11.0, rust)
			# Operator cabin facing the bridge, with a lit slit window.
			if sz < 0.0:
				s.trim(bx - 2.2, bx + 2.2, bz + 4.0, bz + 5.4, 7.5, 10.2, conc)
				s.trim(bx - 1.8, bx - 0.4, bz + 5.35, bz + 5.45, 8.6, 9.6, s.m(Color(1.0, 0.72, 0.4), 0.0, 0.4, 1.5))
				s.trim(bx + 0.4, bx + 1.8, bz + 5.35, bz + 5.45, 8.6, 9.6, s.m(Color(1.0, 0.72, 0.4), 0.0, 0.4, 1.5))
			else:
				s.trim(bx - 2.2, bx + 2.2, bz - 5.4, bz - 4.0, 7.5, 10.2, conc)
				s.trim(bx - 1.8, bx - 0.4, bz - 5.45, bz - 5.35, 8.6, 9.6, s.m(Color(1.0, 0.72, 0.4), 0.0, 0.4, 1.5))
				s.trim(bx + 0.4, bx + 1.8, bz - 5.45, bz - 5.35, 8.6, 9.6, s.m(Color(1.0, 0.72, 0.4), 0.0, 0.4, 1.5))
	# Chamber retaining walls: ribs, flood ledges and weep holes, leaving the two ramp mouths open.
	for side: float in [-1.0, 1.0]:
		var wx := side * 160.0
		for z in range(-140, 141, 20):
			if absf(z - 65.0) < 13.0:
				continue
			s.trim(minf(wx, wx - side * 1.0), maxf(wx, wx - side * 1.0), z - 0.8, z + 0.8, FLOOR, -0.4, conc)
			s.trim(minf(wx, wx - side * 1.3), maxf(wx, wx - side * 1.3), z - 1.2, z + 1.2, -1.2, -0.4, dark)
		s.trim(minf(wx, wx - side * 0.14), maxf(wx, wx - side * 0.14), -148.0, 148.0, -3.09, -2.91, dark)
		for y: float in [-8.0, -5.5]:
			var from := -148.0
			for gap: float in ([-34.0, 6.0] if side < 0.0 else [-14.0, 26.0]):
				s.trim(minf(wx, wx - side * 0.14), maxf(wx, wx - side * 0.14), from, gap, y - 0.09, y + 0.09, dark)
				from = gap + 8.0
			s.trim(minf(wx, wx - side * 0.14), maxf(wx, wx - side * 0.14), from, 148.0, y - 0.09, y + 0.09, dark)
		for z in range(-145, 146, 10):
			if absf(z - 65.0) < 11.0:
				continue
			s.trim(minf(wx, wx - side * 0.08), maxf(wx, wx - side * 0.08), z - 0.28, z + 0.28, -9.2, -8.55, dark)
	for side: float in [-1.0, 1.0]:
		var wz := side * 150.0
		for x: float in [-140.0, -110.0, -80.0, -58.0, 58.0, 80.0, 110.0, 140.0]:
			s.trim(x - 1.1, x + 1.1, minf(wz, wz - side * 1.3), maxf(wz, wz - side * 1.3), FLOOR, -0.4, conc)
			s.trim(x - 1.5, x + 1.5, minf(wz, wz - side * 1.6), maxf(wz, wz - side * 1.6), -1.2, -0.4, dark)
		for y: float in [-8.0, -5.5, -3.0]:
			s.trim(-160.0, -32.0, minf(wz, wz - side * 0.14), maxf(wz, wz - side * 0.14), y - 0.09, y + 0.09, dark)
			s.trim(32.0, 160.0, minf(wz, wz - side * 0.14), maxf(wz, wz - side * 0.14), y - 0.09, y + 0.09, dark)

# Water has been in this chamber and will be again. A tide stain hangs below the -3 flood ledge
# round both chamber walls, drip streaks run down between the ribs, the perimeter wall weeps from
# its coping, and every pool leaves a damp frame on the concrete around it. Each stain lies a
# centimetre proud of the face it marks (back faces flush and culled), and none of it collides.
static func _weather(s: Site) -> void:
	var tide := s.m(Color(0.10, 0.16, 0.14), 0.1, 0.95)
	var drip := s.m(Color(0.13, 0.16, 0.16), 0.1, 0.92)
	var damp := s.m(Color(0.14, 0.17, 0.18), 0.2, 0.8)
	# The flood line itself, just under the ledge, broken only at the ramp mouth.
	for side: float in [-1.0, 1.0]:
		var wx := side * 160.0
		var xa: float = minf(wx, wx - side * 0.14)
		var xb: float = maxf(wx, wx - side * 0.14)
		for z in range(-148, 149, 4):
			if absf(z - 65.0) < 13.0:
				continue
			s.trim(xa, xb, float(z), float(z + 4), -3.8, -3.05, tide)
	# Streaks down from the flood line to the floor, between the ribs, of unequal width.
	for side: float in [-1.0, 1.0]:
		var wx := side * 160.0
		var xa: float = minf(wx, wx - side * 0.11)
		var xb: float = maxf(wx, wx - side * 0.11)
		# Between the ribs: a streak laid on a rib line would be buried inside it.
		for z: float in [-130.0, -90.0, -50.0, -10.0, 10.0, 50.0, 90.0, 130.0]:
			if mouth(side, z, 1.0):
				continue
			var w := 1.2 + fmod(absf(z) * 0.017, 1.6)
			s.trim(xa, xb, z - w * 0.5, z + w * 0.5, -9.95, -3.1, drip)
	for side: float in [-1.0, 1.0]:
		var wz := side * 150.0
		var za: float = minf(wz, wz - side * 0.14)
		var zb: float = maxf(wz, wz - side * 0.14)
		for x in range(-158, 159, 4):
			if absf(x) < 34.0:
				continue
			s.trim(za, zb, float(x), float(x + 4), -3.8, -3.05, tide)
		var xs := [-150, -125, -95, -69, -45, 45, 69, 95, 125, 150]
		for i in xs.size():
			if posmod(i, 3) == 1:
				continue
			var w := 2.4 if posmod(i, 2) == 0 else 1.2
			var x0: float = xs[i]
			s.trim(za, zb, x0 - w * 0.5, x0 + w * 0.5, -9.95, -3.1, drip)
	# The perimeter weeping from its coping: long and short runs down the inner faces,
	# set between the buttresses so they read on the wall, not buried in them.
	for side: float in [-1.0, 1.0]:
		var wx := side * 236.0
		var xa: float = minf(wx, wx - side * 0.11)
		var xb: float = maxf(wx, wx - side * 0.11)
		var k := 0
		for z in range(-150, 151, 30):
			k += 1
			var top := 11.4
			var bottom := 0.4 if posmod(k, 2) == 0 else 4.9
			s.trim(xa, xb, z - 0.9, z + 0.9, bottom, top, drip)
	for side: float in [-1.0, 1.0]:
		var wz := side * 186.0
		var za: float = minf(wz, wz - side * 0.11)
		var zb: float = maxf(wz, wz - side * 0.11)
		var k := 0
		for x in range(-195, 196, 30):
			k += 1
			var bottom := 0.4 if posmod(k, 2) == 0 else 4.9
			s.trim(za, zb, x - 0.9, x + 0.9, bottom, 11.4, drip)
	# Damp frames round the pools: thin bars, never a slab (a slab would take the street skin).
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x0: float = minf(sx * 96.0, sx * 157.0)
			var x1: float = maxf(sx * 96.0, sx * 157.0)
			var z0: float = minf(sz * 99.0, sz * 145.0)
			var z1: float = maxf(sz * 99.0, sz * 145.0)
			s.trim(x0, x1, z0, z0 + 1.8, -9.997, -9.992, damp)
			s.trim(x0, x1, z1 - 1.8, z1, -9.997, -9.992, damp)
			s.trim(x0, x0 + 1.8, z0, z1, -9.997, -9.992, damp)
			s.trim(x1 - 1.8, x1, z0, z1, -9.997, -9.992, damp)
	for sx: float in [-1.0, 1.0]:
		var x0: float = minf(sx * 151.0, sx * 159.4)
		var x1: float = maxf(sx * 151.0, sx * 159.4)
		for z0: float in [-104.0, 78.0]:
			s.trim(x0, x1, z0, z0 + 1.8, -9.988, -9.983, damp)
			s.trim(x0, x1, z0 + 46.0, z0 + 47.8, -9.988, -9.983, damp)
			s.trim(x0, x0 + 1.8, z0, z0 + 47.8, -9.988, -9.983, damp)
			s.trim(x1 - 1.8, x1, z0, z0 + 47.8, -9.988, -9.983, damp)

# Painted lock furniture: faded keel guide lines down the channel (broken where the drains and
# the crossing cut them) and draft gauges - a cream board let into the wall with a raised dark
# metre tick every metre - so the depth in the chamber can still be read off the floor. Paint and
# board only: none of it collides, and none is a slab, so none of it can take the street skin.
static func _lock_marks(s: Site) -> void:
	var cream := s.m(Color(0.55, 0.55, 0.50), 0.5, 0.0)
	var board := s.m(Color(0.62, 0.61, 0.55), 0.35, 0.0)
	var tick := s.m(Color(0.10, 0.11, 0.12), 0.45, 0.1)
	# Keel guide lines, two of them, straight down the channel.
	for sx: float in [-1.0, 1.0]:
		var x0: float = minf(sx * 24.6, sx * 25.4)
		var x1: float = maxf(sx * 24.6, sx * 25.4)
		s.trim(x0, x1, -148.0, 51.0, -9.99, -9.96, cream)
		s.trim(x0, x1, 79.0, 148.0, -9.99, -9.96, cream)
	# Draft gauges on the long walls, between the ribs and clear of the ramp mouths.
	for sx: float in [-1.0, 1.0]:
		var face := sx * 160.0
		var back := face - sx * 0.09
		var front := face - sx * 0.15
		for gz: float in [-110.0, -30.0, 30.0, 110.0]:
			if mouth(sx, gz):
				continue
			s.trim(minf(face, back), maxf(face, back), gz - 0.5, gz + 0.5, -9.5, -1.5, board)
			for k in 8:
				var y := -9.0 + float(k)
				s.trim(minf(back, front), maxf(back, front), gz - 0.5, gz + 0.5, y, y + 0.14, tick)
	# The same gauges on the end walls, clear of the spillway fins and their weirs.
	for sz: float in [-1.0, 1.0]:
		var face := sz * 150.0
		var back := face - sz * 0.09
		var front := face - sz * 0.15
		for gx: float in [-95.0, -35.0, 35.0, 95.0]:
			s.trim(gx - 0.5, gx + 0.5, minf(face, back), maxf(face, back), -9.5, -1.5, board)
			for k in 8:
				var y := -9.0 + float(k)
				s.trim(gx - 0.5, gx + 0.5, minf(back, front), maxf(back, front), y, y + 0.14, tick)

# Shallow standing water in the low corners and wall drains: visual only, no collision, no handling change.
static func _standing_water(s: Site) -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.035, 0.085, 0.095, 0.66)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.06
	water.metallic = 0.4
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			s.trim(sx * 100.0, sx * 153.0, sz * 103.0, sz * 141.0, -9.99, -9.955, water)
		s.trim(sx * 154.3, sx * 158.6, -100.0, 48.0, -9.99, -9.95, water)
		s.trim(sx * 154.3, sx * 158.6, 82.0, 100.0, -9.99, -9.95, water)

# Engineering subdivisions on the drained chamber floor: spillway bays beside each gate, corner sump
# pumps standing in the shallow water, and twin valve manifold stations.
static func _chamber_works(s: Site) -> void:
	var conc := s.m(Color(0.25, 0.27, 0.28))
	var wet := s.m(Color(0.12, 0.14, 0.16), 0.3, 0.5)
	var dark := s.m(Color(0.09, 0.11, 0.12), 0.35, 0.65)
	var rust := s.m(Color(0.30, 0.17, 0.11), 0.5, 0.6)
	var ochre := s.m(Color(0.78, 0.48, 0.16), 0.25, 0.6)
	var lamp := s.m(Color(1.0, 0.68, 0.32), 0.0, 0.4, 1.4)
	# Drainage channels cut across the chamber floor as flat grates.
	for z: float in [-96.0, -44.0, 44.0, 96.0]:
		s.trim(-152.0, 152.0, z - 0.55, z + 0.55, -10.0, -9.94, dark)
		for x in range(-145, 146, 6):
			s.trim(x - 0.35, x + 0.35, z - 0.62, z + 0.62, -9.97, -9.93, wet)
	for x: float in [-112.0, -40.0, 40.0, 112.0]:
		s.trim(x - 0.5, x + 0.5, -148.0, -20.0, -10.0, -9.945, dark)
		s.trim(x - 0.5, x + 0.5, 20.0, 148.0, -10.0, -9.945, dark)
	# Hazard edge of the lower crossing.
	for z: float in [55.4, 74.6]:
		s.trim(-112.0, 112.0, z - 0.34, z + 0.34, -10.0, -9.95, ochre)
	# Spillway bays each side of both gates: training fins, stepped weirs and dark inlet slots.
	for side: float in [-1.0, 1.0]:
		for k in 4:
			var x: float = 38.0 + k * 25.0
			for sx: float in [-1.0, 1.0]:
				var bx: float = sx * x
				s.box(bx - 0.7, bx + 0.7, minf(side * 146.0, side * 150.0), maxf(side * 146.0, side * 150.0), FLOOR, -2.6, conc)
				s.trim(bx - 0.9, bx + 0.9, minf(side * 145.7, side * 150.3), maxf(side * 145.7, side * 150.3), -3.1, -2.5, dark)
				s.trim(bx - 0.85, bx + 0.85, minf(side * 145.8, side * 150.2), maxf(side * 145.8, side * 150.2), -9.4, -8.8, ochre)
			if k < 3:
				for y: float in [-9.7, -8.9, -8.1]:
					for sx: float in [-1.0, 1.0]:
						var a: float = sx * (x + 0.8)
						var b: float = sx * (x + 24.2)
						s.trim(minf(a, b), maxf(a, b), minf(side * 146.2, side * 149.8), maxf(side * 146.2, side * 149.8), y, y + 0.16, wet)
				for sx: float in [-1.0, 1.0]:
					s.trim(sx * (x + 5.0), sx * (x + 9.0), minf(side * 146.4, side * 149.6), maxf(side * 146.4, side * 149.6), -10.0, -9.95, dark)
	# Corner sump pumps standing in the shallow water.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var px: float = sx * 137.0
			var pz: float = sz * 131.0
			s.box(px - 4.0, px + 4.0, pz - 4.0, pz + 4.0, FLOOR, FLOOR + 1.3, conc)
			s.trim(px - 4.2, px + 4.2, pz - 4.2, pz + 4.2, FLOOR + 1.3, FLOOR + 1.5, dark)
			_cyl(s, "SumpDrum", Vector3(px, FLOOR + 2.7, pz), 1.55, 1.7, 2.6, rust)
			_cyl(s, "SumpMotor", Vector3(px, FLOOR + 5.2, pz), 0.75, 0.75, 2.2, dark)
			_cyl(s, "SumpPipe", Vector3(px - sx * 2.5, FLOOR + 4.2, pz), 0.42, 0.42, 5.6, rust, Vector3(0, 0, PI * 0.5))
			_cyl(s, "SumpRiser", Vector3(px + sx * 5.6, FLOOR + 4.0, pz), 0.36, 0.36, 8.0, rust)
			for k in 3:
				s.trim(px - 4.1, px + 4.1, pz - 4.1 + k * 0.12, pz - 4.0 + k * 0.12, FLOOR + 2.1, FLOOR + 2.2, ochre)
			s.trim(px - 1.0, px + 1.0, pz + 4.0, pz + 4.2, FLOOR + 3.4, FLOOR + 4.8, dark)
			s.trim(px - 0.7, px + 0.7, pz + 4.16, pz + 4.26, FLOOR + 3.7, FLOOR + 4.5, lamp)
	# Valve manifold stations off the centre lanes.
	for sx: float in [-1.0, 1.0]:
		var vx: float = sx * 136.0
		var vz: float = sx * 40.0
		s.box(vx - 4.2, vx + 4.2, vz - 2.2, vz + 2.2, FLOOR, FLOOR + 0.7, conc)
		_cyl(s, "ManifoldHeader", Vector3(vx, FLOOR + 1.5, vz - 1.1), 0.46, 0.46, 7.4, rust, Vector3(0, 0, PI * 0.5))
		_cyl(s, "ManifoldHeader2", Vector3(vx, FLOOR + 1.2, vz + 1.1), 0.34, 0.34, 7.4, dark, Vector3(0, 0, PI * 0.5))
		for k in 3:
			var wx: float = vx - 2.2 + k * 2.2
			_cyl(s, "ValveBody", Vector3(wx, FLOOR + 1.5, vz - 1.1), 0.84, 0.84, 0.7, ochre, Vector3(0, 0, PI * 0.5))
			_cyl(s, "ValveStem", Vector3(wx, FLOOR + 2.5, vz - 1.1), 0.11, 0.11, 2.0, dark)
			s.trim(wx - 0.62, wx + 0.62, vz - 1.18, vz - 1.02, FLOOR + 3.3, FLOOR + 3.46, ochre)
			s.trim(wx - 0.1, wx + 0.1, vz - 1.68, vz - 0.52, FLOOR + 3.3, FLOOR + 3.46, ochre)
		s.box(vx + sx * 2.6, vx + sx * 4.2, vz + 0.8, vz + 2.2, FLOOR, FLOOR + 2.4, dark)
		s.trim(vx + sx * 3.3 - 0.5, vx + sx * 3.3 + 0.5, vz + 2.2, vz + 2.28, FLOOR + 1.8, FLOOR + 2.1, lamp)

# Substation pads, storage tanks, control kiosks and pipe racks on the banks, off every lane.
static func _bank_plant(s: Site) -> void:
	var conc := s.m(Color(0.27, 0.29, 0.30))
	var dark := s.m(Color(0.11, 0.13, 0.14), 0.35, 0.65)
	var rust := s.m(Color(0.30, 0.17, 0.11), 0.5, 0.6)
	var steel := s.m(Color(0.42, 0.45, 0.47), 0.55, 0.5)
	for sx: float in [-1.0, 1.0]:
		var sx_pos: float = sx * 220.0
		# Substation pad and transformer bund, one in the north-west and one in the south-east quarter.
		var zs: float = -sx * 150.0
		s.trim(sx_pos - 6.0, sx_pos + 6.0, zs - 4.5, zs + 4.5, 0.0, 0.3, conc)
		for e in [[-6.0, 6.0, -4.5, -4.1], [-6.0, 6.0, 4.1, 4.5], [-6.0, -5.6, -4.5, 4.5], [5.6, 6.0, -4.5, 4.5]]:
			s.trim(sx_pos + e[0], sx_pos + e[1], zs + e[2], zs + e[3], 0.3, 0.95, conc)
		s.box(sx_pos - 2.6, sx_pos + 2.6, zs - 1.7, zs + 1.7, 0.3, 3.0, dark)
		s.box(sx_pos - 1.2, sx_pos + 1.2, zs + 1.9, zs + 3.5, 0.3, 2.4, rust)
		for i in 8:
			var ax: float = sx_pos - 5.5 + i * 1.57
			s.trim(ax - 0.08, ax + 0.08, zs - 4.35, zs - 4.2, 0.3, 2.6, steel)
			s.trim(ax - 0.08, ax + 0.08, zs + 4.2, zs + 4.35, 0.3, 2.6, steel)
		s.trim(sx_pos - 5.6, sx_pos + 5.6, zs - 4.35, zs - 4.2, 2.35, 2.5, steel)
		s.trim(sx_pos - 5.6, sx_pos + 5.6, zs + 4.2, zs + 4.35, 2.35, 2.5, steel)
		# Storage tank pair and their concrete curb.
		var zt: float = sx * 150.0
		for k in 2:
			var tz: float = zt - 6.0 + k * 12.0
			s.box(sx_pos - 4.8, sx_pos + 4.8, tz - 4.8, tz + 4.8, 0.0, 1.1, conc)
			s.trim(sx_pos - 5.1, sx_pos + 5.1, tz - 5.1, tz + 5.1, 1.1, 1.35, dark)
			_cyl(s, "StorageTank", Vector3(sx_pos, 5.8, tz), 4.4, 4.6, 9.0, steel)
			_cyl(s, "StorageCap", Vector3(sx_pos, 10.5, tz), 0.6, 4.2, 0.5, dark)
			for band in 3:
				_cyl(s, "TankBand", Vector3(sx_pos, 2.4 + band * 2.6, tz), 4.65, 4.65, 0.22, rust)
			s.trim(sx_pos - 0.28, sx_pos + 0.28, tz + 4.55, tz + 4.95, 1.3, 10.4, dark)
			for r in 12:
				s.trim(sx_pos - 0.32, sx_pos + 0.32, tz + 4.9, tz + 5.0, 1.8 + r * 0.72, 1.86 + r * 0.72, steel)
		# Pipe rack near the perimeter wall, linking the tank farm along the bank.
		for z in range(-40, 41, 10):
			s.trim(sx * 228.5 - 0.25, sx * 228.5 + 0.25, z - 0.25, z + 0.25, 0.0, 3.2, steel)
			s.trim(sx * 226.0, sx * 230.0, z - 0.2, z + 0.2, 3.0, 3.2, steel)
		for y: float in [3.45, 4.15]:
			_cyl(s, "RackPipe", Vector3(sx * 227.0, y, 0.0), 0.3, 0.3, 84.0, rust if y < 3.8 else dark, Vector3(PI * 0.5, 0, 0))
		# Control kiosk.
		var kz: float = sx * 70.0
		s.box(sx * 219.0, sx * 224.5, kz - 2.5, kz + 2.5, 0.0, 3.2, conc)
		s.trim(sx * 218.4, sx * 225.1, kz - 3.1, kz + 3.1, 3.2, 3.55, dark)
		var wx0: float = sx * 219.0 + sx * 0.09
		var wx1: float = sx * 219.0 + sx * 0.22
		s.trim(minf(wx0, wx1), maxf(wx0, wx1), kz - 1.8, kz + 1.8, 1.5, 2.4, s.m(Color(0.72, 0.86, 0.95), 0.0, 0.35, 1.1))
		s.trim(sx * 221.75 - 0.6, sx * 221.75 + 0.6, kz + 2.45, kz + 2.55, 0.0, 2.2, rust)

# The lifting gear over each sluice: portal frame, hoist, chains, counterweights, walkway and ladder.
static func _sluice_gear(s: Site) -> void:
	var iron := s.m(Color(0.15, 0.19, 0.23), 0.55, 0.55)
	var zinc := s.m(Color(0.46, 0.52, 0.55), 0.45, 0.5)
	var ochre := s.m(Color(0.75, 0.47, 0.19), 0.35, 0.62)
	var rust := s.m(Color(0.35, 0.19, 0.11), 0.5, 0.64)
	var dark := s.m(Color(0.08, 0.10, 0.11), 0.3, 0.7)
	var lamp := s.m(Color(1.0, 0.68, 0.32), 0.0, 0.4, 1.7)
	var cold := s.m(Color(0.72, 0.9, 0.95), 0.0, 0.4, 1.35)
	for side: float in [-1.0, 1.0]:
		var z0: float = side * 146.6
		var z1: float = side * 151.2
		var za := minf(z0, z1)
		var zb := maxf(z0, z1)
		# Portal columns, with base plinths and bolted bands.
		for sx: float in [-1.0, 1.0]:
			var px: float = sx * 34.0
			s.box(px - 1.1, px + 1.1, za, zb, -10.0, 24.0, zinc)
			s.trim(px - 1.5, px + 1.5, za - 0.3, zb + 0.3, -10.0, -8.6, iron)
			for y: float in [-4.0, 3.0, 10.0, 17.0]:
				s.trim(px - 1.22, px + 1.22, za - 0.12, zb + 0.12, y, y + 0.5, ochre if y == 10.0 else iron)
		# Portal cross beam and its end brackets.
		s.trim(-35.5, 35.5, za + 0.6, zb - 0.6, 22.6, 25.0, iron)
		for sx: float in [-1.0, 1.0]:
			s.trim(sx * 34.0 - 2.2, sx * 34.0 + 2.2, za, zb, 25.0, 25.6, ochre)
			for k in 4:
				var tx: float = sx * (8.0 + k * 6.5)
				s.trim(tx - 0.25, tx + 0.25, za + 0.5, za + 1.0, 22.0, 22.7, zinc)
		# Hoist house on the beam, cable drums and four lifting chains.
		s.trim(-6.5, 6.5, side * 147.2, side * 150.2, 25.0, 28.6, zinc)
		s.trim(-7.0, 7.0, side * 146.8, side * 150.6, 28.6, 29.1, dark)
		s.trim(-4.6, -2.8, side * 147.05, side * 147.2, 26.2, 27.6, cold)
		s.trim(3.0, 4.8, side * 147.05, side * 147.2, 26.2, 27.6, cold)
		for sx: float in [-1.0, 1.0]:
			_cyl(s, "CableDrum", Vector3(sx * 5.6, 21.9, side * 148.4), 1.2, 1.2, 1.4, rust, Vector3(0, 0, PI * 0.5))
			_cyl(s, "CableDrumFlange", Vector3(sx * 4.9, 21.9, side * 148.4), 1.45, 1.45, 0.14, dark, Vector3(0, 0, PI * 0.5))
			_cyl(s, "CableDrumFlange", Vector3(sx * 6.3, 21.9, side * 148.4), 1.45, 1.45, 0.14, dark, Vector3(0, 0, PI * 0.5))
		for cx: float in [-24.0, -12.0, 12.0, 24.0]:
			s.trim(cx - 0.09, cx + 0.09, side * 146.0 - 0.09, side * 146.0 + 0.09, 8.4, 21.0, dark)
			s.trim(cx - 0.2, cx + 0.2, side * 146.0 - 0.2, side * 146.0 + 0.2, 7.7, 8.5, ochre)
		# Counterweights on either side of the gate.
		for sx: float in [-1.0, 1.0]:
			var wx: float = sx * 40.6
			s.trim(wx - 0.8, wx + 0.8, minf(side * 146.8, side * 148.0), maxf(side * 146.8, side * 148.0), 10.4, 15.4, zinc)
			s.trim(wx - 0.86, wx + 0.86, minf(side * 146.75, side * 148.05), maxf(side * 146.75, side * 148.05), 12.2, 13.0, ochre)
			s.trim(wx - 0.12, wx + 0.12, minf(side * 147.2, side * 147.45), maxf(side * 147.2, side * 147.45), 8.0, 21.5, dark)
			s.trim(wx - 0.09, wx + 0.09, side * 148.1 - 0.09, side * 148.1 + 0.09, 15.4, 21.0, dark)
		# Maintenance walkway along the gate top, with railings and a service ladder.
		var wz0: float = minf(side * 144.2, side * 146.2)
		var wz1: float = maxf(side * 144.2, side * 146.2)
		s.trim(-34.0, 34.0, wz0, wz1, 8.08, 8.24, iron)
		s.trim(-34.0, 34.0, minf(side * 144.2, side * 144.35), maxf(side * 144.2, side * 144.35), 9.28, 9.42, ochre)
		s.trim(-34.0, 34.0, minf(side * 144.2, side * 144.35), maxf(side * 144.2, side * 144.35), 8.78, 8.9, iron)
		for x in range(-33, 34, 6):
			s.trim(x - 0.07, x + 0.07, minf(side * 144.2, side * 144.35), maxf(side * 144.2, side * 144.35), 8.2, 9.4, iron)
		for sx: float in [-1.0, 1.0]:
			var lx: float = sx * 35.2
			for rail: float in [-0.32, 0.32]:
				s.trim(lx + rail - 0.06, lx + rail + 0.06, side * 145.4 - 0.06, side * 145.4 + 0.06, -10.0, 8.2, zinc)
			for r in 18:
				s.trim(lx - 0.3, lx + 0.3, side * 145.4 - 0.05, side * 145.4 + 0.05, -9.5 + r * 0.95, -9.4 + r * 0.95, zinc)
		# Beacons and floodlights aimed at the gate face.
		for sx: float in [-1.0, 1.0]:
			s.trim(sx * 34.0 - 0.45, sx * 34.0 + 0.45, side * 148.5 - 0.45, side * 148.5 + 0.45, 25.6, 26.5, lamp)
			_cyl(s, "GateLamp", Vector3(sx * 20.0, 21.6, side * 146.3), 0.5, 0.32, 0.8, iron, Vector3(PI * 0.5 if side < 0.0 else -PI * 0.5, 0, 0))
			_cyl(s, "GateLampLens", Vector3(sx * 20.0, 21.6, side * 145.7), 0.4, 0.4, 0.14, cold, Vector3(PI * 0.5, 0, 0))
		Site.Builder.add_arena_fill(s.root, Vector3(0, 18.0, side * 140.0), Color(0.72, 0.86, 0.95), 34.0)
		Site.Builder.add_arena_fill(s.root, Vector3(0, 12.0, side * 150.0), Color(1.0, 0.62, 0.32), 20.0)
		_label(s, "HOIST  240 T", Vector3(0.0, 26.9, side * 147.1), 1.0, Color(0.92, 0.86, 0.72), 0.0 if side < 0.0 else PI)

# Layered pump-hall interiors: two pump sets per side, risers and headers, control cabinets,
# wall catwalks, overhead crane and ceiling luminaires. The centre aisle and both doors stay clear.
static func _pump_machinery(s: Site) -> void:
	var iron := s.m(Color(0.15, 0.19, 0.23), 0.55, 0.55)
	var zinc := s.m(Color(0.47, 0.53, 0.56), 0.45, 0.5)
	var ochre := s.m(Color(0.75, 0.47, 0.19), 0.35, 0.62)
	var rust := s.m(Color(0.32, 0.18, 0.11), 0.5, 0.64)
	var dark := s.m(Color(0.08, 0.10, 0.11), 0.3, 0.7)
	var lamp := s.m(Color(1.0, 0.68, 0.32), 0.0, 0.4, 1.6)
	var cold := s.m(Color(0.72, 0.9, 0.95), 0.0, 0.4, 1.35)
	for cx: float in [-85.0, 85.0]:
		# Hazard edge along both side walls.
		s.trim(cx - 17.3, cx - 16.7, -13.2, 13.2, -10.0, -9.95, ochre)
		s.trim(cx + 16.7, cx + 17.3, -13.2, 13.2, -10.0, -9.95, ochre)
		# Interior door frames.
		for side: float in [-1.0, 1.0]:
			var z0: float = minf(side * 14.4, side * 14.0)
			var z1: float = maxf(side * 14.4, side * 14.0)
			for sx: float in [-1.0, 1.0]:
				s.trim(cx + sx * 2.7 - 0.18, cx + sx * 2.7 + 0.18, z0, z1, -10.0, -6.55, ochre)
			s.trim(cx - 2.9, cx + 2.9, z0, z1, -6.86, -6.5, iron)
		# Wall catwalks, brackets and railings on both long walls.
		for side: float in [-1.0, 1.0]:
			var za: float = minf(side * 14.4, side * 12.4)
			var zb: float = maxf(side * 14.4, side * 12.4)
			s.trim(cx - 17.4, cx + 17.4, za, zb, -2.88, -2.68, iron)
			s.trim(cx - 17.4, cx + 17.4, side * 12.42 - 0.07, side * 12.42 + 0.07, -1.58, -1.44, ochre)
			s.trim(cx - 17.4, cx + 17.4, side * 12.42 - 0.05, side * 12.42 + 0.05, -2.2, -2.08, iron)
			for x in range(-16, 17, 4):
				s.trim(cx + x - 0.07, cx + x + 0.07, side * 12.42 - 0.07, side * 12.42 + 0.07, -2.68, -1.5, iron)
			for x in range(-14, 15, 7):
				s.trim(cx + x - 0.25, cx + x + 0.25, minf(side * 14.4, side * 13.2), maxf(side * 14.4, side * 13.2), -3.5, -2.88, zinc)
		# Service ladders up to the south catwalk.
		for sx: float in [-1.0, 1.0]:
			var lx: float = cx + sx * 16.0
			for rail: float in [-0.3, 0.3]:
				s.trim(lx + rail - 0.05, lx + rail + 0.05, 13.25, 13.4, -10.0, -2.68, zinc)
			for r in 12:
				s.trim(lx - 0.3, lx + 0.3, 13.26, 13.38, -9.5 + r * 0.6, -9.43 + r * 0.6, zinc)
		# Overhead crane bridge, trolley and hook.
		s.trim(cx - 17.0, cx + 17.0, -0.55, 0.55, 3.25, 4.0, ochre)
		s.trim(cx - 17.0, cx + 17.0, -0.62, 0.62, 2.95, 3.25, iron)
		for sx: float in [-1.0, 1.0]:
			s.trim(cx + sx * 16.5 - 0.9, cx + sx * 16.5 + 0.9, -1.2, 1.2, 2.9, 4.3, dark)
		s.trim(cx - 5.0, cx - 1.0, -1.0, 1.0, 2.2, 3.25, zinc)
		s.trim(cx - 3.3, cx - 2.7, -0.12, 0.12, -1.6, 2.2, dark)
		s.trim(cx - 3.9, cx - 2.1, -0.4, 0.4, -2.2, -1.6, ochre)
		s.trim(cx - 17.4, cx + 17.4, -14.15, -14.05, 4.1, 4.24, ochre)
		# Pump sets, two per side.
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var px: float = cx + sx * 11.5
				var pz: float = sz * 8.5
				s.box(px - 2.7, px + 2.7, pz - 2.5, pz + 2.5, -10.0, -9.55, dark)
				s.trim(px - 2.85, px + 2.85, pz - 2.65, pz + 2.65, -9.55, -9.4, zinc)
				_cyl(s, "PumpCasing", Vector3(px, -8.1, pz), 1.2, 1.38, 2.3, zinc)
				_cyl(s, "PumpVolute", Vector3(px, -8.1, pz), 1.5, 1.5, 0.5, iron)
				for y: float in [-8.75, -8.1, -7.35]:
					_cyl(s, "PumpBand", Vector3(px, y, pz), 1.44, 1.44, 0.16, ochre if y == -8.1 else iron)
				var mx: float = px + sx * 2.15
				s.trim(mx - 1.25, mx + 1.25, pz - 1.0, pz + 1.0, -9.4, -7.6, dark)
				for k in 5:
					s.trim(mx - 1.0 + k * 0.45, mx - 0.88 + k * 0.45, pz - 1.12, pz + 1.12, -9.0, -8.0, rust)
				_cyl(s, "PumpShaft", Vector3((px + mx) * 0.5, -8.0, pz), 0.22, 0.22, absf(mx - px) - 1.1, iron, Vector3(0, 0, PI * 0.5))
				var wall_x: float = cx + sx * 17.4
				_cyl(s, "SuctionPipe", Vector3((px + wall_x) * 0.5, -8.6, pz), 0.5, 0.5, absf(wall_x - px) + 0.3, rust, Vector3(0, 0, PI * 0.5))
				_cyl(s, "SuctionFlange", Vector3((px + wall_x) * 0.5, -8.6, pz), 0.62, 0.62, 0.2, iron, Vector3(0, 0, PI * 0.5))
				_cyl(s, "DischargeRiser", Vector3(px, -5.2, pz), 0.42, 0.42, 5.8, rust)
				_cyl(s, "RiserJoint", Vector3(px, -2.6, pz), 0.5, 0.5, 0.18, iron)
				_cyl(s, "RiserJoint", Vector3(px, 0.6, pz), 0.5, 0.5, 0.18, iron)
				_cyl(s, "DischargeElbow", Vector3(px, 4.35, pz), 0.42, 0.42, 0.9, iron, Vector3(PI * 0.5, 0, 0))
				var hx: float = cx + sx * 15.6
				_cyl(s, "DischargeHeader", Vector3(hx, 4.35, 0.0), 0.35, 0.35, 23.0, rust, Vector3(PI * 0.5, 0, 0))
				_cyl(s, "HeaderBranch", Vector3((px + hx) * 0.5, 4.35, pz), 0.3, 0.3, absf(px - hx) + 0.4, iron, Vector3(0, 0, PI * 0.5))
				_cyl(s, "ValveBody", Vector3(px, -3.1, pz), 0.62, 0.62, 0.55, ochre)
				s.trim(px - 0.72, px + 0.72, pz - 0.07, pz + 0.07, -3.18, -3.02, ochre)
				s.trim(px - 0.07, px + 0.07, pz - 0.72, pz + 0.72, -3.18, -3.02, ochre)
				s.trim(px - 0.72, px - 0.58, pz - 0.72, pz + 0.72, -3.18, -3.02, ochre)
				s.trim(px + 0.58, px + 0.72, pz - 0.72, pz + 0.72, -3.18, -3.02, ochre)
		# Control cabinets against the long walls, clear of both doors.
		for side: float in [-1.0, 1.0]:
			for ox: float in [-6.8, 6.8]:
				var bx: float = cx + ox
				var za: float = minf(side * 14.36, side * 13.66)
				var zb: float = maxf(side * 14.36, side * 13.66)
				s.trim(bx - 1.2, bx + 1.2, za, zb, -10.0, -7.5, zinc)
				s.trim(bx - 0.95, bx + 0.95, minf(side * 13.66, side * 13.56), maxf(side * 13.66, side * 13.56), -8.1, -7.62, dark)
				s.trim(bx - 0.85, bx - 0.45, minf(side * 13.56, side * 13.46), maxf(side * 13.56, side * 13.46), -8.65, -8.25, cold)
				s.trim(bx + 0.25, bx + 0.65, minf(side * 13.56, side * 13.46), maxf(side * 13.56, side * 13.46), -8.65, -8.25, lamp)
				s.trim(bx - 1.0, bx + 1.0, minf(side * 14.36, side * 14.1), maxf(side * 14.36, side * 14.1), -7.2, -6.7, iron)
			# Wall mains either side of the door.
			for sx: float in [-1.0, 1.0]:
				_cyl(s, "WallMain", Vector3(cx + sx * 9.7, -8.5, side * 14.05), 0.32, 0.32, 12.6, rust, Vector3(0, 0, PI * 0.5))
		# Ceiling luminaires and amber wall work lamps.
		for zl: float in [-9.0, -2.0, 5.0, 11.0]:
			s.trim(cx - 4.5, cx + 4.5, zl - 0.28, zl + 0.28, 5.42, 5.52, cold)
			s.trim(cx - 5.0, cx + 5.0, zl - 0.34, zl + 0.34, 5.52, 5.6, dark)
		for sx: float in [-1.0, 1.0]:
			s.trim(cx + sx * 16.9 - 0.25, cx + sx * 16.9 + 0.25, -4.0, 4.0, -4.2, -3.9, lamp)
		Site.Builder.add_arena_fill(s.root, Vector3(cx, -2.0, -7.0), Color(0.74, 0.86, 0.95), 18.0)
		Site.Builder.add_arena_fill(s.root, Vector3(cx, -2.0, 7.0), Color(0.74, 0.86, 0.95), 18.0)
		Site.Builder.add_arena_fill(s.root, Vector3(cx, -5.0, 0.0), Color(1.0, 0.64, 0.34), 13.0)

# Switches, busbars, tank ladders, kiosk aerials, floodlight masts and grounded maintenance clutter.
static func _bank_gear(s: Site) -> void:
	var iron := s.m(Color(0.15, 0.19, 0.23), 0.55, 0.55)
	var zinc := s.m(Color(0.47, 0.53, 0.56), 0.45, 0.5)
	var ochre := s.m(Color(0.75, 0.47, 0.19), 0.35, 0.62)
	var rust := s.m(Color(0.32, 0.18, 0.11), 0.5, 0.64)
	var dark := s.m(Color(0.08, 0.10, 0.11), 0.3, 0.7)
	var cream := s.m(Color(0.82, 0.80, 0.72), 0.1, 0.5)
	var lamp := s.m(Color(1.0, 0.68, 0.32), 0.0, 0.4, 1.6)
	var cold := s.m(Color(0.72, 0.9, 0.95), 0.0, 0.4, 1.35)
	var red := s.m(Color(1.0, 0.16, 0.10), 0.0, 0.4, 1.8)
	for sx: float in [-1.0, 1.0]:
		var sx_pos: float = sx * 220.0
		var zs: float = -sx * 150.0
		# Substation radiator banks, conservator, bushings and overhead busbar gantry.
		for k in 9:
			var fx: float = sx_pos - 2.3 + k * 0.575
			s.trim(fx - 0.06, fx + 0.06, zs - 1.95, zs - 1.7, 0.6, 2.7, zinc)
			s.trim(fx - 0.06, fx + 0.06, zs + 1.7, zs + 1.95, 0.6, 2.7, zinc)
		_cyl(s, "Conservator", Vector3(sx_pos, 3.65, zs), 0.55, 0.55, 5.0, zinc, Vector3(0, 0, PI * 0.5))
		for k in 3:
			var bx: float = sx_pos - 1.6 + k * 1.6
			_cyl(s, "Bushing", Vector3(bx, 3.85, zs), 0.16, 0.22, 1.5, cream)
			_cyl(s, "BushingCap", Vector3(bx, 4.65, zs), 0.24, 0.16, 0.22, iron)
			s.trim(bx - 0.05, bx + 0.05, zs - 0.05, zs + 0.05, 4.8, 6.3, dark)
		for ex: float in [-1.0, 1.0]:
			for ez: float in [-1.0, 1.0]:
				s.trim(sx_pos + ex * 3.4 - 0.14, sx_pos + ex * 3.4 + 0.14, zs + ez * 2.4 - 0.14, zs + ez * 2.4 + 0.14, 0.3, 6.5, zinc)
		for ez: float in [-1.0, 1.0]:
			s.trim(sx_pos - 3.6, sx_pos + 3.6, zs + ez * 2.4 - 0.1, zs + ez * 2.4 + 0.1, 6.35, 6.6, iron)
		for k in 5:
			var ix: float = sx_pos - 2.8 + k * 1.4
			_cyl(s, "Insulator", Vector3(ix, 6.05, zs), 0.14, 0.2, 0.5, cream)
		# Warning board facing the bank road.
		_label(s, "DANGER 132 kV", Vector3(sx_pos - sx * 2.95, 2.1, zs), 0.62, Color(1.0, 0.72, 0.36), -sx * PI * 0.5)
		# Tank access ladders and top vents.
		for k in 2:
			var tz: float = sx * 150.0 - 6.0 + k * 12.0
			var lx: float = sx_pos + sx * 4.7
			for rail: float in [-0.28, 0.28]:
				s.trim(lx + rail - 0.05, lx + rail + 0.05, tz - 0.4, tz + 0.4, 1.35, 10.3, dark)
			for r in 12:
				s.trim(lx - 0.28, lx + 0.28, tz - 0.06, tz + 0.06, 1.9 + r * 0.68, 1.96 + r * 0.68, zinc)
			_cyl(s, "TankVent", Vector3(sx_pos, 11.0, tz), 0.2, 0.24, 3.0, dark)
		# Kiosk aerial, roof vent and door lamp.
		var kz: float = sx * 70.0
		s.trim(sx * 221.75 - 0.06, sx * 221.75 + 0.06, kz - 0.06, kz + 0.06, 3.55, 8.6, dark)
		s.trim(sx * 221.75 - 1.3, sx * 221.75 + 1.3, kz - 0.04, kz + 0.04, 7.5, 7.58, dark)
		s.trim(sx * 221.75 - 0.8, sx * 221.75 + 0.8, kz - 0.04, kz + 0.04, 6.7, 6.78, dark)
		s.trim(sx * 219.0 - 0.25 + (0.55 if sx < 0.0 else -0.55), sx * 219.0 + 0.25 + (0.55 if sx < 0.0 else -0.55), kz - 0.5, kz + 0.5, 2.85, 3.05, lamp)
		_label(s, "LOCK CONTROL", Vector3(sx * 219.0 - sx * 0.12, 2.65, kz), 0.42, Color(1.0, 0.8, 0.5), -sx * PI * 0.5)
		# Floodlight mast in each corner of the compound.
		for sz: float in [-1.0, 1.0]:
			var mx: float = sx * 231.0
			var mz: float = sz * 171.0
			s.trim(mx - 0.22, mx + 0.22, mz - 0.22, mz + 0.22, 0.0, 17.0, zinc)
			s.trim(mx - 0.7, mx + 0.7, mz - 0.7, mz + 0.7, 0.0, 0.5, iron)
			s.trim(mx - 2.0, mx + 2.0, mz - 0.14, mz + 0.14, 16.6, 16.9, iron)
			for hx: float in [-1.5, 1.5]:
				s.trim(mx + hx - 0.42, mx + hx + 0.42, mz - 0.42, mz + 0.42, 16.0, 16.7, dark)
				s.trim(mx + hx - 0.32, mx + hx + 0.32, minf(mz, mz - sz * 0.5), maxf(mz, mz - sz * 0.5), 15.85, 16.05, cold)
			Site.Builder.add_arena_fill(s.root, Vector3(mx - sx * 12.0, 11.0, mz - sz * 10.0), Color(0.74, 0.86, 0.95), 30.0)
		# Grounded maintenance clutter near the pool yards and ramp barriers.
		for p in [Vector3(206.0, 0.0, 78.0), Vector3(-206.0, 0.0, -78.0)]:
			_cyl(s, "CableSpool", Vector3(p.x, 0.85, p.z), 1.2, 1.2, 1.5, rust, Vector3(PI * 0.5, 0, 0))
			_cyl(s, "SpoolHub", Vector3(p.x, 0.85, p.z), 0.45, 0.45, 1.75, dark, Vector3(PI * 0.5, 0, 0))
		for p in [Vector3(205.0, 0.0, 64.0), Vector3(-205.0, 0.0, -64.0), Vector3(205.0, 0.0, 66.0), Vector3(-205.0, 0.0, -66.0)]:
			s.trim(p.x - 0.6, p.x + 0.6, p.z - 0.6, p.z + 0.6, 0.0, 1.0, rust)
			s.trim(p.x - 0.64, p.x + 0.64, p.z - 0.64, p.z + 0.64, 0.62, 0.78, ochre)
		for p in [Vector3(174.0, 0.0, 77.0), Vector3(-174.0, 0.0, 77.0), Vector3(174.0, 0.0, -77.0), Vector3(-174.0, 0.0, -77.0)]:
			s.trim(p.x - 2.2, p.x + 2.2, p.z - 0.12, p.z + 0.12, 0.0, 0.95, ochre)
			s.trim(p.x - 2.2, p.x + 2.2, p.z - 0.14, p.z + 0.14, 0.72, 0.86, red)
			s.trim(p.x - 2.0, p.x + 2.0, p.z - 0.14, p.z + 0.14, 0.3, 0.44, dark)

# Far silhouettes outside the perimeter: the rest of the barrage, pylons and distant water towers.
static func _backdrop(s: Site) -> void:
	var far := s.m(Color(0.055, 0.085, 0.10), 0.25, 0.8)
	var mid := s.m(Color(0.09, 0.13, 0.15), 0.3, 0.72)
	var dark := s.m(Color(0.04, 0.06, 0.07), 0.25, 0.8)
	var dot := s.m(Color(0.78, 0.92, 1.0), 0.0, 0.4, 1.2)
	var warm := s.m(Color(1.0, 0.6, 0.28), 0.0, 0.4, 1.2)
	# North and south dam wings.
	for sz: float in [-1.0, 1.0]:
		var zf: float = sz * 232.0
		s.trim(-262.0, 262.0, minf(zf, zf + sz * 26.0), maxf(zf, zf + sz * 26.0), -10.0, 20.0 + (6.0 if sz < 0.0 else 0.0), far)
		for x in range(-240, 241, 40):
			var h: float = 28.0 + (10.0 if sz < 0.0 else 4.0) + posmod(x * 7, 9)
			s.trim(x - 8.0, x + 8.0, minf(zf, zf + sz * 24.0), maxf(zf, zf + sz * 24.0), -10.0, h, mid)
			s.trim(x - 9.0, x + 9.0, minf(zf, zf + sz * 24.0) - 1.0, maxf(zf, zf + sz * 24.0) + 1.0, h, h + 1.4, dark)
			s.trim(x - 0.7, x + 0.7, minf(zf, zf - sz * 2.0), maxf(zf, zf - sz * 2.0), h + 5.0, h + 12.0, dark)
			s.trim(x - 0.3, x + 0.3, minf(zf, zf - sz * 2.2), maxf(zf, zf - sz * 2.2), h + 11.4, h + 12.2, warm if posmod(x, 80) == 0 else dot)
		for x in range(-220, 221, 20):
			s.trim(x - 0.5, x + 0.5, minf(zf, zf - sz * 1.2), maxf(zf, zf - sz * 1.2), 20.6 + (6.0 if sz < 0.0 else 0.0), 21.2 + (6.0 if sz < 0.0 else 0.0), dot)
	# East and west abutments with stepped buttresses and two water towers each.
	for sx: float in [-1.0, 1.0]:
		var xf: float = sx * 272.0
		s.trim(minf(xf, xf + sx * 30.0), maxf(xf, xf + sx * 30.0), -198.0, 198.0, -10.0, 24.0, far)
		for z in range(-170, 171, 34):
			s.trim(minf(xf - sx * 6.0, xf + sx * 34.0), maxf(xf - sx * 6.0, xf + sx * 34.0), z - 7.0, z + 7.0, -10.0, 32.0 + posmod(z * 3, 8), mid)
		for wz: float in [-120.0, 120.0]:
			_cyl(s, "FarTowerLegs", Vector3(sx * 290.0, 16.0, wz), 4.6, 3.0, 18.0, dark)
			_cyl(s, "FarTowerTank", Vector3(sx * 290.0, 28.0, wz), 5.2, 5.2, 6.5, mid)
			_cyl(s, "FarTowerCap", Vector3(sx * 290.0, 32.0, wz), 0.5, 5.0, 1.6, dark)
			s.trim(sx * 290.0 - 0.4, sx * 290.0 + 0.4, wz - 0.4, wz + 0.4, 34.0, 35.0, warm)
	# Transmission pylons outside the wall, with crossarms.
	for sx: float in [-1.0, 1.0]:
		for pz: float in [-150.0, 150.0]:
			var px: float = sx * 252.0
			s.trim(px - 1.0, px + 1.0, pz - 1.0, pz + 1.0, 0.0, 42.0, dark)
			for arm: float in [30.0, 36.0]:
				s.trim(px - 7.0, px + 7.0, pz - 0.35, pz + 0.35, arm, arm + 0.7, dark)
				s.trim(px - 0.35, px + 0.35, pz - 7.0, pz + 7.0, arm, arm + 0.7, dark)
				s.trim(px - 0.25, px + 0.25, pz - 0.25, pz + 0.25, 42.0, 44.0, warm)

static func Builder_fill(s, p: Vector3) -> void:
	Site.Builder.add_arena_fill(s.root, p, Color(1.0, 0.45, 0.35) if p.y < 2.0 else Color(0.8, 0.9, 1.0), 28.0)

static func _pools(s, mat: StandardMaterial3D) -> void:
	for k in 2:
		var sx := -1.0 if k == 0 else 1.0
		var cx := 195.0 * sx
		var cz := 105.0 if k == 0 else -105.0
		var dz := -1.0 if k == 0 else 1.0   # toward the bank road
		# Yard x cx-24..cx+24 (clamped inside the perimeter), z cz-16..cz+16; vehicle gap on the road side.
		var x0 := cx - 24.0
		var x1 := minf(cx + 24.0, 232.0) if sx > 0 else cx + 24.0
		x0 = maxf(x0, -232.0)
		var near_z := cz + dz * 16.0
		var far_z := cz - dz * 16.0
		Site.Builder.add_wall(s.root, "PoolRoad", "z", minf(near_z, near_z + dz), maxf(near_z, near_z + dz), x0, x1, 0.0, 5.0, [{"lo": cx - 7.0, "hi": cx + 7.0, "top": 5.0}], mat)
		s.box(x0, x1, minf(far_z, far_z - dz), maxf(far_z, far_z - dz), 0, 5, mat)
		var inner_x := cx - 24.0 * sx   # the side toward the chamber
		var foot_c := cz
		Site.Builder.add_wall(s.root, "PoolFoot", "x", minf(inner_x, inner_x + sx * 0.0 - 0.5), maxf(inner_x, inner_x + 0.5), cz - 16.0, cz + 16.0, 0.0, 5.0, [{"lo": foot_c - 2.0, "hi": foot_c + 2.0, "top": 3.2}], mat)
		var outer_x := cx + 24.0 * sx
		s.box(minf(outer_x, outer_x + 0.5), maxf(outer_x, outer_x + 0.5), cz - 16, cz + 16, 0, 5, mat)
		var yaw := 0.0 if k == 0 else PI
		s.vspawns.append({"kind": "car", "pos": Vector3(cx, 0, cz), "yaw": yaw})
		s.vspawns.append({"kind": "bike", "pos": Vector3(cx - 9.0, 0, cz), "yaw": yaw})
		s.vspawns.append({"kind": "bike", "pos": Vector3(cx + 9.0, 0, cz), "yaw": yaw})
		for p in [Vector2(-14, 10), Vector2(14, 10), Vector2(-14, -10), Vector2(14, -10)]:
			s.spawns.append(Vector3(cx + p.x * sx * 0.0 + p.x, 0.2, cz + p.y * (1.0 if k == 0 else -1.0)))

static func _loot(s) -> void:
	# Chamber and bank spawns: four dispersed.
	var hubs := [Vector3(-40, FLOOR + 0.2, 25), Vector3(40, FLOOR + 0.2, -25), Vector3(-178, 0.2, -20), Vector3(178, 0.2, 20)]
	var west: Array = s.spawns.slice(0, 4)
	var east: Array = s.spawns.slice(4, 8)
	s.spawns = [west[0], east[0], west[1], east[1], west[2], east[2], west[3], east[3]] + hubs
	for p in [Vector3(-85, FLOOR + 0.8, 6), Vector3(85, FLOOR + 0.8, -6), Vector3(-206, FLOOR + 0.8, -30), Vector3(206, FLOOR + 0.8, 30),
			Vector3(-60, FLOOR + 0.8, 33), Vector3(60, FLOOR + 0.8, -33), Vector3(-40, FLOOR + 0.8, 92), Vector3(215, 0.8, -10),
			Vector3(-215, 0.8, 10), Vector3(172, 0.8, -90), Vector3(-172, 0.8, 90), Vector3(-212, 0.8, -100), Vector3(212, 0.8, 100),
			Vector3(-120, GANTRY + 0.8, 0), Vector3(120, GANTRY + 0.8, 0), Vector3(6, FLOOR + 0.8, -120)]:
		s.spots.append(p)
	# Placed on purpose, and kept (`fixed`): the long gun out on the bare gantry, the close ones in the
	# pump houses and galleries, the odd ones where you have to go and look.
	for p in [["health", -85, FLOOR + 0.8, -6], ["health", 85, FLOOR + 0.8, 6], ["health", -215, 0.8, -8], ["health", 215, 0.8, 8],
			["health", -216, FLOOR + 0.8, 9], ["health", 216, FLOOR + 0.8, -9],
			["sniper", 0, GANTRY + 0.8, 0], ["fury", 5, FLOOR + 0.8, -143.5], ["grenade", -5, FLOOR + 0.8, -144], ["flak", 0, FLOOR + 0.8, 43], ["laser", 0, 0.8, -61],
			["nailer", -212, 0.8, 105], ["nailer", 212, 0.8, -105], ["shotgun", -85, FLOOR + 0.8, 0], ["shotgun", 85, FLOOR + 0.8, 0],
			["lightning", -198, FLOOR + 0.8, -20], ["plasma", 198, FLOOR + 0.8, 20], ["rail", -172, 0.8, 90], ["rail", 172, 0.8, -90],
			["launcher", 24, FLOOR + 2.1, 114.6], ["glaive", -116, FLOOR + 3.6, -112.5], ["arc", 84.5, FLOOR + 0.8, -118], ["sticky", 94, FLOOR + 0.8, 120], ["thump", -96, FLOOR + 0.8, 117]]:
		s.pickups.append({"pos": Vector3(p[1], p[2], p[3]), "kind": p[0], "fixed": true})

static func _graphs(s) -> void:
	# ---- vehicles: upper crossing, east bank, lower ramp, chamber, west ramp, west bank, and back
	for p in [["up_w", -160, 0.0, -65], ["up_m", 0, 0.0, -65], ["up_e", 160, 0.0, -65], ["eb_n", 190, 0.0, -65], ["eb_m", 190, 0.0, 0],
			["eb_s", 190, 0.0, 65], ["lr_e_top", 160, 0.0, 65], ["lr_e_bot", 116, FLOOR, 65], ["lc_m", 0, FLOOR, 65], ["lr_w_bot", -116, FLOOR, 65],
			["lr_w_top", -160, 0.0, 65], ["wb_s", -190, 0.0, 65], ["wb_m", -190, 0.0, 0], ["wb_n", -190, 0.0, -65],
			["pw_in", -195, 0.0, 105], ["pw_out", -190, 0.0, 85], ["pe_in", 195, 0.0, -105], ["pe_out", 190, 0.0, -85]]:
		s.vnode(p[0], Vector3(p[1], p[2] + 0.3, p[3]))
	s.vchain(["up_w", "up_m", "up_e", "eb_n", "eb_m", "eb_s", "lr_e_top", "lr_e_bot", "lc_m", "lr_w_bot", "lr_w_top", "wb_s", "wb_m", "wb_n", "up_w"])
	s.vchain(["pw_in", "pw_out", "wb_s"])
	s.vchain(["pe_in", "pe_out", "eb_n"])
	# ---- on foot
	var flat := {
		"pw_a": [-209, 95], "pw_b": [-181, 95], "pw_c": [-209, 115], "pw_d": [-181, 115], "pw_door": [-169, 105],
		"pe_a": [209, -95], "pe_b": [181, -95], "pe_c": [209, -115], "pe_d": [181, -115], "pe_door": [169, -105],
		"wbank": [-178, 0], "ebank": [178, 0], "wcover": [-215, -20], "ecover": [215, 20],
		"gw": [-176, 0], "ge": [176, 0]}
	for id in flat:
		s.node(id, Vector3(flat[id][0], 0.2, flat[id][1]))
	s.node("g_w", Vector3(-150, GANTRY + 0.2, 0))
	s.node("g_m", Vector3(0, GANTRY + 0.2, 0))
	s.node("g_e", Vector3(150, GANTRY + 0.2, 0))
	s.node("roof_w", Vector3(-85, GANTRY + 0.2, 0))
	s.node("roof_e", Vector3(85, GANTRY + 0.2, 0))
	s.node("c_w", Vector3(-116, FLOOR + 0.2, 65))
	s.node("c_e", Vector3(116, FLOOR + 0.2, 65))
	s.node("c_m", Vector3(0, FLOOR + 0.2, 65))
	s.node("c_alcove", Vector3(0, FLOOR + 0.2, -145))
	s.node("c_n", Vector3(0, FLOOR + 0.2, -100))
	s.node("c_nw", Vector3(-60, FLOOR + 0.2, -60))
	s.node("c_ne", Vector3(60, FLOOR + 0.2, -60))
	s.node("c_mid", Vector3(0, FLOOR + 0.2, 25))
	s.node("c_ph_w", Vector3(-85, FLOOR + 0.2, -22))
	s.node("c_ph_e", Vector3(85, FLOOR + 0.2, 22))
	s.node("ph_w_in", Vector3(-85, FLOOR + 0.2, -9))
	s.node("ph_e_in", Vector3(85, FLOOR + 0.2, 9))
	s.node("bw_s", Vector3(-176, 0.2, 65))
	s.node("be_s", Vector3(176, 0.2, 65))
	s.node("bw_n", Vector3(-176, 0.2, -65))
	s.node("be_n", Vector3(176, 0.2, -65))
	s.node("u_m", Vector3(0, 0.2, -65))
	s.chain(["pw_a", "pw_c", "pw_d", "pw_b", "pw_a"])
	s.chain(["pw_b", "pw_door", "wbank", "gw", "g_w", "roof_w", "g_m", "roof_e", "g_e", "ge", "ebank"])
	s.chain(["pe_a", "pe_c", "pe_d", "pe_b", "pe_a"])
	s.chain(["pe_b", "pe_door", "ebank"])
	s.chain(["wbank", "bw_s", "c_w", "c_m", "c_e", "be_s", "ebank"])
	s.chain(["wbank", "bw_n", "u_m", "be_n", "ebank"])
	s.chain(["c_m", "c_mid", "c_n", "c_alcove"])
	s.chain(["c_w", "c_ph_w", "c_mid", "c_ph_e", "c_e"])
	s.chain(["c_n", "c_nw", "c_ph_w"])
	s.chain(["c_n", "c_ne", "c_ph_e"])
	s.chain(["c_ph_w", "ph_w_in"])
	s.chain(["c_ph_e", "ph_e_in"])
	s.chain(["wbank", "wcover"])
	s.chain(["ebank", "ecover"])
	# ---- the drainage galleries
	for side: float in [-1.0, 1.0]:
		var t := "w" if side < 0.0 else "e"
		var at := {"dg_a": [-152, -30], "dg_b": [-176, -30], "dg_c": [-197, -30], "dg_d": [-197, -10], "dg_e": [-197, 10], "dg_f": [-176, 10], "dg_g": [-152, 10], "dg_h": [-150, -8]}
		for id in at:
			s.node(id + t, Vector3(-at[id][0] * side, FLOOR + 0.2, -at[id][1] * side))
		s.chain(["dg_a" + t, "dg_b" + t, "dg_c" + t, "dg_d" + t, "dg_e" + t, "dg_f" + t, "dg_g" + t, "dg_h" + t, "dg_a" + t])
	s.chain(["dg_aw", "c_ph_w", "dg_gw", "c_w"])
	s.chain(["dg_ae", "c_ph_e", "dg_ge", "c_e"])

