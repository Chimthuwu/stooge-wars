extends RefCounted
# VICE METRO: a third layer under the sewers. Two stations, each a street stair down to a ticket
# hall beside the sewers (with a door through to them), a second stair to the platform at -16 m,
# and a shuttle train between the two. The sewer floor above is the metro's roof.

const Transit := preload("res://transit.gd")
const Builder := preload("res://arena_builder.gd")

const PLATFORM := -16.0
const BED := -17.0
const HALL := -8.0
const TRACK_Z := -13.6
# Street holes (stair down to the ticket hall) and holes in the hall floor (stair to the platform).
const ENTRANCES := [Rect2(-118, 10, 20, 4), Rect2(98, 10, 20, 4)]
const DOWNS := [Rect2(-110, -6, 20, 4), Rect2(90, -6, 20, 4)]
# What the ticket halls and their doors to the sewers need hollowed out at -8 m.
const HALLS := [Rect2(-120, -6, 34, 22), Rect2(86, -6, 34, 22), Rect2(-87, 2, 8, 8), Rect2(79, 2, 8, 8)]

static func build(s) -> void:
	var tile: StandardMaterial3D = s.m(Color(0.2, 0.22, 0.24), 0.1, 0.4)
	var dark: StandardMaterial3D = s.m(Color(0.08, 0.08, 0.1), 0.2, 0.8)
	var steel: StandardMaterial3D = s.m(Color(0.42, 0.44, 0.5), 0.7, 0.3)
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
	for i in 2:
		var tile_band: StandardMaterial3D = s.m(Color("82694b") if i == 0 else Color("326d68"), 0.16, 0.57)
		var side := -1.0 if i == 0 else 1.0
		var name_: String = ["ORBIT STREET", "HARBOUR GATE"][i]
		var x0 := -125.0 if i == 0 else 75.0
		var x1 := x0 + 50.0
		var mid := (x0 + x1) * 0.5
		# Platform, its walls and its furniture. The edge is where the train's doors are.
		s.box(x0, x1, -10.4, 2.0, BED - 1.0, PLATFORM, tile)
		s.box(x0, x1, 2.0, 2.6, PLATFORM, -10.0, tile)
		s.box(x0 - 0.6, x0, -10.4, 2.6, BED, -10.0, tile)
		s.box(x1, x1 + 0.6, -10.4, 2.6, BED, -10.0, tile)
		s.trim(x0, x1, -10.4, -10.0, PLATFORM, PLATFORM + 0.02, yellow)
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
		_sign(s, "M  %s" % name_, Vector3(far + 0.25 * side, 4.0, 12.0), side * PI * 0.5, Color(0.1, 0.85, 1.0), 0.7)
		_sign(s, "M  %s" % name_, Vector3(far - 0.25 * side, 4.0, 12.0), -side * PI * 0.5, Color(0.1, 0.85, 1.0), 0.7)
		Builder.add_arena_fill(s.root, Vector3(mid, -12.0, -5.0), Color(0.8, 0.9, 1.0), 24.0)
		Builder.add_arena_fill(s.root, Vector3(side * 100.0, -4.0, 6.0), Color(1.0, 0.8, 0.5), 20.0)

static func _sign(s, text: String, at: Vector3, yaw: float, color: Color, height: float) -> void:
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

static func transit(crowd) -> Node3D:
	var train := Transit.new()
	train.name = "Metro"
	train.stops = [-100.0, 100.0]
	train.floor_y = PLATFORM
	train.z = TRACK_Z
	train.platform_side = 1.0
	train.crowd = crowd
	var shell := Builder.create_material(Color(0.5, 0.53, 0.6), 0.8, 0.25)
	var trim := Builder.create_material(Color(0.6, 0.08, 0.35), 0.5, 0.35)
	var glow := Builder.create_material(Color(1.0, 0.92, 0.7), 0.0, 0.4, Color(1.0, 0.92, 0.7), 1.2)
	train.build(shell, trim, glow)
	return train

static func graph(s) -> void:
	for i in 2:
		var tile_band: StandardMaterial3D = s.m(Color("82694b") if i == 0 else Color("326d68"), 0.16, 0.57)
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
