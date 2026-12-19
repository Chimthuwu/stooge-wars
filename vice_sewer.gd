extends RefCounted
# The undercity: the street is a 1 m deck, and under it a grid of sewer tunnels at -8 m with junction
# chambers, stairs back up, the open canal in the south and the road bypass all joined together.

const Site := preload("res://arena_site.gd")
const Builder := preload("res://arena_builder.gd")
const Metro := preload("res://vice_subway.gd")

const FLOOR := -8.0
const HALF := 5.0                       # half a tunnel's width
const NS := [-195.0, -75.0, 75.0, 195.0]
const EW := [-150.0, -60.0, 40.0, 130.0]
const Z_END := 169.0                    # the canal
const CHAMBERS := [Vector2(-75, -60), Vector2(75, 40), Vector2(-195, 40), Vector2(195, -60), Vector2(-75, 130), Vector2(75, -150)]
# Stairs up, each against one side of its tunnel so the middle stays clear: the hole in the street,
# walked from its +z end at the bottom to the other at the top.
const HOLES := [Rect2(-194, -122, 4, 21), Rect2(196, 96, 4, 21), Rect2(-74, -129, 4, 21), Rect2(76, -113, 4, 21),
	Rect2(76, 101, 4, 21), Rect2(-74, 101, 4, 21)]
# Everything else that is open to the sky: the canal (either side of its tunnel) and the bypass.
const OPEN_DECK := [Rect2(-230, 162, 70, 14), Rect2(-96, 162, 56, 14), Rect2(-150, 78, 36, 14), Rect2(114, 78, 36, 14),
	Rect2(-28, 92, 20, 4), Rect2(8, 92, 20, 4)]

static func deck(s, road: StandardMaterial3D) -> void:
	for p in _cut(HOLES + OPEN_DECK + Metro.ENTRANCES):
		s.box(p.position.x, p.end.x, p.position.y, p.end.y, -1.0, 0.0, road)

# The whole district as rectangles, less the holes.
static func _cut(holes: Array) -> Array[Rect2]:
	var pieces: Array[Rect2] = [Rect2(-250, -210, 500, 420)]
	for hole: Rect2 in holes:
		var next: Array[Rect2] = []
		for p in pieces:
			if not p.intersects(hole):
				next.append(p)
				continue
			var cut := p.intersection(hole)
			if cut.position.y > p.position.y:
				next.append(Rect2(p.position.x, p.position.y, p.size.x, cut.position.y - p.position.y))
			if cut.end.y < p.end.y:
				next.append(Rect2(p.position.x, cut.end.y, p.size.x, p.end.y - cut.end.y))
			if cut.position.x > p.position.x:
				next.append(Rect2(p.position.x, cut.position.y, cut.position.x - p.position.x, cut.size.y))
			if cut.end.x < p.end.x:
				next.append(Rect2(cut.end.x, cut.position.y, p.end.x - cut.end.x, cut.size.y))
		pieces = next
	return pieces

static func _open_rects() -> Array[Rect2]:
	var open: Array[Rect2] = []
	for x in NS:
		open.append(Rect2(x - HALF, EW[0] - HALF, HALF * 2, Z_END - EW[0] + HALF) if x < 0.0 else Rect2(x - HALF, EW[0] - HALF, HALF * 2, EW[3] - EW[0] + HALF * 2))
	for z in EW:
		open.append(Rect2(NS[0] - HALF, z - HALF, NS[3] - NS[0] + HALF * 2, HALF * 2))
	for c in CHAMBERS:
		open.append(Rect2(c - Vector2(13, 13), Vector2(26, 26)))
	open.append(Rect2(-230, 162, 190, 14))   # the canal
	open.append(Rect2(-150, 78, 300, 14))    # the bypass
	open.append(Rect2(-28, 92, 24, 4))
	open.append(Rect2(4, 92, 24, 4))
	for hall: Rect2 in Metro.HALLS:
		open.append(hall)
	return open

# Walls wherever rock would be: a 2 m ring round everything open, merged into as few boxes as it can.
static func _walls(s, mat: StandardMaterial3D) -> void:
	const CELL := 2.0
	const W := 250
	const H := 210
	var open := PackedByteArray()
	open.resize(W * H)
	for r in _open_rects():
		for j in range(floori((r.position.y + 210.0) / CELL), ceili((r.end.y + 210.0) / CELL)):
			for i in range(floori((r.position.x + 250.0) / CELL), ceili((r.end.x + 250.0) / CELL)):
				if i >= 0 and i < W and j >= 0 and j < H:
					open[j * W + i] = 1
	var wall := PackedByteArray()
	wall.resize(W * H)
	for j in H:
		for i in W:
			if open[j * W + i] == 1:
				continue
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]:
				var a: int = i + d.x
				var b: int = j + d.y
				if a >= 0 and a < W and b >= 0 and b < H and open[b * W + a] == 1:
					wall[j * W + i] = 1
					break
	for j in H:
		for i in W:
			if wall[j * W + i] == 0:
				continue
			var w := 1
			while i + w < W and wall[j * W + i + w] == 1:
				w += 1
			var h := 1
			while j + h < H:
				var row := true
				for k in w:
					row = row and wall[(j + h) * W + i + k] == 1
				if not row:
					break
				h += 1
			for b in h:
				for a in w:
					wall[(j + b) * W + i + a] = 0
			s.box(i * CELL - 250.0, (i + w) * CELL - 250.0, j * CELL - 210.0, (j + h) * CELL - 210.0, FLOOR, -1.0, mat)

static func build(s) -> void:
	var brick: StandardMaterial3D = s.m(Color(0.13, 0.14, 0.12), 0.1, 0.9)
	var floor_mat: StandardMaterial3D = s.m(Color(0.1, 0.11, 0.1), 0.2, 0.6)
	var pipe: StandardMaterial3D = s.m(Color(0.28, 0.24, 0.2), 0.7, 0.35)
	var slime: StandardMaterial3D = s.m(Color(0.35, 1.0, 0.25), 0.0, 0.4, 1.6)
	var amber: StandardMaterial3D = s.m(Color(1.0, 0.6, 0.15), 0.0, 0.4, 1.6)
	# The floor is also the metro's roof: open only where its platform stairs go down.
	for p in _cut(Metro.DOWNS):
		s.box(p.position.x, p.end.x, p.position.y, p.end.y, FLOOR - 2.0, FLOOR, floor_mat)
	_walls(s, brick)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.06, 0.15, 0.12, 0.73)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.emission_enabled = true
	water.emission = Color(0.026, 0.065, 0.045)
	water.roughness = 0.05
	water.metallic = 0.4
	# Drains down the middle, pipes and lamps along the walls.
	for z in EW:
		s.trim(NS[0], NS[3], z - 1.6, z + 1.6, FLOOR, FLOOR + 0.05, water)
		for side in [-HALF + 0.25, HALF - 0.25]:
			for span in [[-190.0, -80.0], [-70.0, 70.0], [80.0, 190.0]]:
				s.trim(span[0], span[1], z + side - 0.18, z + side + 0.18, -2.4, -2.0, pipe)
		for x in range(-184, 190, 22):
			s.trim(x - 0.6, x + 0.6, z - 0.3, z + 0.3, -1.12, -1.0, slime if (x + int(z)) % 3 else amber)
	for x in NS:
		s.trim(x - 1.6, x + 1.6, EW[0], EW[3], FLOOR, FLOOR + 0.06, water)
		for z in range(-138, 130, 22):
			s.trim(x - 0.3, x + 0.3, z - 0.6, z + 0.6, -1.12, -1.0, slime)
		for z in [-105.0, -10.0, 85.0]:
			Builder.add_arena_fill(s.root, Vector3(x, -3.0, z), Color(0.4, 1.0, 0.35), 24.0)
	# Junction chambers: four brick columns, a lit ring and something worth coming down for.
	var loot := ["health", "shotgun", "ammo", "launcher", "health", "ammo"]
	for i in CHAMBERS.size():
		var c: Vector2 = CHAMBERS[i]
		for dx in [-7.0, 7.0]:
			for dz in [-7.0, 7.0]:
				s.box(c.x + dx - 1.0, c.x + dx + 1.0, c.y + dz - 1.0, c.y + dz + 1.0, FLOOR, -1.0, brick)
				s.trim(c.x + dx - 1.08, c.x + dx + 1.08, c.y + dz - 1.08, c.y + dz + 1.08, -4.6, -4.4, amber)
		_service_chamber(s, c, i, pipe)
		Builder.add_arena_fill(s.root, Vector3(c.x, -2.5, c.y), Color(1.0, 0.6, 0.25) if i % 2 == 0 else Color("65a8a3"), 21.0)
		var at := Vector3(c.x + 3.0, FLOOR + 0.8, c.y + 3.0)
		s.spots.append(at)
		s.pickups.append({"pos": at, "kind": loot[i]})
	# Stairs up, railed round at street level.
	for i in HOLES.size():
		var h: Rect2 = HOLES[i]
		var x := h.get_center().x
		s.flight("SewerStair%d" % i, Vector3(x, FLOOR, h.end.y - 1.0), Vector3(x, 0.0, h.position.y), 3.6, pipe)
		for side in [h.position.x - 0.1, h.end.x]:
			s.trim(side, side + 0.1, h.position.y, h.end.y, 1.0, 1.1, amber)
			for z in range(int(h.position.y), int(h.end.y), 4):
				s.trim(side, side + 0.1, z, z + 0.1, 0.0, 1.0, pipe)

# Dress the existing junctions as recognizable pieces of working flood
# infrastructure. Pipes and control panels stay above or beside the routes.
static func _service_chamber(s, c: Vector2, index: int, pipe: StandardMaterial3D) -> void:
	var ink: StandardMaterial3D = s.m(Color("1d241f"), 0.18, 0.91)
	var oxide: StandardMaterial3D = s.m(Color("574534"), 0.23, 0.78)
	var metal: StandardMaterial3D = s.m(Color("3c4143"), 0.43, 0.63)
	var accent: Color = Color("dda269") if index % 2 == 0 else Color("75c7b7")
	var light: StandardMaterial3D = s.m(accent, 0, 0.55, 0.55)
	var name_: String = ["ORBIT RETURN", "HARBOUR PUMP", "WEST FLOOD RELIEF", "EAST INTERCEPTOR", "OUTFALL CONTROLS", "NORTH CATCHMENT"][index]
	for side: int in [-1, 1]:
		var frame := Site.Facade.new(s.root, Vector3(c.x + side * 7, -6.1, c.y - 5.95))
		frame.panel(0, 0, 0.05, 1.62, 2.08, 0.31, metal)
		frame.panel(0, 0.42, 0.22, 1.31, 0.13, 0.055, light)
		for detail in 5:
			frame.panel(-0.58 + detail * 0.285, -0.55, 0.24, 0.10, 0.62, 0.057, ink)
		for j in 3:
			var x := c.x + side * (7.3 + j * 0.61)
			s.trim(x - 0.11, x + 0.11, c.y - 7.7, c.y - 7.55, -7.65, -3.22 - j * 0.64, oxide)
		for z in [-7.0, 7.0]:
			s.trim(c.x + side * 7 - 0.97, c.x + side * 7 + 0.97, c.y + z + 1.02, c.y + z + 1.1, -6.4, -6.26, oxide)
	for z in [-7.0, 7.0]:
		Builder.add_detail_cylinder(s.root, "PressureMain", Vector3(c.x, -2.56, c.y + z), 0.33, 0.33, 14.3, pipe, Vector3(0, 0, PI / 2))
		for n in range(-6, 7, 3):
			Builder.add_detail_cylinder(s.root, "Coupling", Vector3(c.x + n, -2.56, c.y + z), 0.39, 0.39, 0.16, oxide, Vector3(0, 0, PI / 2))
		var header := Site.Facade.new(s.root, Vector3(c.x, -3.27, c.y + z), PI if z > 0.0 else 0.0)
		header.panel(0, 0, 0.04, 8.8, 0.67, 0.23, ink)
		header.panel(0, 0.35, 0.14, 8.7, 0.09, 0.12, light)
		header.sign_text("%02d  /  %s" % [index + 1, name_], Vector3(0, -0.03, 0.17), 0.42, accent)
	for i in range(-9, 10, 2):
		s.trim(c.x + i, c.x + i + 0.27, c.y - 2.02, c.y - 1.8, FLOOR + 0.01, FLOOR + 0.025, oxide)
	if index == 0 or index == 1:
		s.root.set_meta("vice_sewer_" + ("orbit" if index == 0 else "harbour"),
			[Vector3(c.x - 10, FLOOR + 0.22, c.y - 1.4), Vector3(c.x + 3, -4.0, c.y + 5.5)])

# Walking graph: every junction, the stair feet and heads, joined to the streets above.
static func graph(s) -> void:
	for i in NS.size():
		for j in EW.size():
			s.node("sw_%d_%d" % [i, j], Vector3(NS[i], FLOOR + 0.2, EW[j]))
	for i in NS.size():
		for j in EW.size() - 1:
			s.chain(["sw_%d_%d" % [i, j], "sw_%d_%d" % [i, j + 1]])
	for j in EW.size():
		for i in NS.size() - 1:
			s.chain(["sw_%d_%d" % [i, j], "sw_%d_%d" % [i + 1, j]])
	# Stair feet join the tunnel they stand in; heads join the nearest street node.
	for k in HOLES.size():
		var h: Rect2 = HOLES[k]
		var x := h.get_center().x
		var foot := Vector3(x, FLOOR + 0.2, h.end.y + 1.0)
		var head := Vector3(x, 0.2, h.position.y - 1.5)
		var best := ""
		var street := ""
		for id in s.nav:
			if String(id).begins_with("sw_"):
				if absf(s.nav[id].x - x) < 4.0 and s.nav[id].z > foot.z and (best == "" or s.nav[id].distance_to(foot) < s.nav[best].distance_to(foot)):
					best = id
			elif absf(s.nav[id].y - 0.2) < 0.5 and (street == "" or s.nav[id].distance_to(head) < s.nav[street].distance_to(head)):
				street = id
		s.node("sf_%d" % k, foot)
		s.node("sh_%d" % k, head)
		s.chain([best, "sf_%d" % k, "sh_%d" % k])
		if k > 0:   # the first stair comes up behind a tower: no straight line to a street node
			s.chain(["sh_%d" % k, street])
	# Out to the canal from the two western tunnels.
	s.node("sw_c0", Vector3(NS[0], FLOOR + 0.2, Z_END))
	s.node("sw_c1", Vector3(NS[1], FLOOR + 0.2, Z_END))
	s.chain(["sw_0_3", "sw_c0", "cn_w_b"])
	s.chain(["sw_1_3", "sw_c1", "cn_mid"])
