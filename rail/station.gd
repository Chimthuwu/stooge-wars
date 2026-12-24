extends RefCounted
# What stands beside a stopped train: the rails, the platform edge, a canopy, signs, benches, ticket
# machines and barriers, timetables and route maps, a live "next train" display, vending machines and a
# maintenance room. Platform surfaces that already exist are kept; only the strip between them and the
# train is added. Everything here is built as it loads, in world coordinates.

const Builder := preload("res://arena_builder.gd")

static func _mat(c: Color, metallic := 0.2, rough := 0.7, glow := 0.0) -> StandardMaterial3D:
	return Builder.create_material(c, metallic, rough, c if glow > 0.0 else Color.BLACK, glow)

static func _label(parent: Node3D, text: String, at: Vector3, yaw: float, size: float, colour: Color, font := 48) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.rotation.y = yaw
	l.pixel_size = size
	l.font_size = font
	l.modulate = colour
	l.shaded = false
	l.double_sided = false
	parent.add_child(l)
	return l

# ------------------------------------------------------------------ the track

# Two rails, sleepers and ballast under a train's wheels from x0 to x1.
static func lay_track(parent: Node3D, x0: float, x1: float, floor_y: float, z: float, wear := 0.0) -> void:
	var steel := _mat(Color("8d9298").darkened(wear * 0.3), 0.8, 0.45)
	var ballast := _mat(Color("5b5a58").darkened(wear * 0.2), 0.0, 0.95)
	var wood := _mat(Color("3a2f28"), 0.0, 0.9)
	var len := x1 - x0
	var mid := (x0 + x1) * 0.5
	Builder.add_detail(parent, "Ballast", Vector3(mid, floor_y - 1.22, z), Vector3(len, 0.16, 3.4), ballast)
	for rz in [-0.75, 0.75]:
		Builder.add_detail(parent, "Rail", Vector3(mid, floor_y - 1.07, z + rz), Vector3(len, 0.14, 0.1), steel)
	var step := 1.2
	var count := int(len / step)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cube := BoxMesh.new()
	cube.size = Vector3(0.28, 0.1, 2.5)
	mm.mesh = cube
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x0 + 0.6 + i * step, floor_y - 1.13, z)))
	var node := MultiMeshInstance3D.new()
	node.name = "Sleepers"
	node.multimesh = mm
	node.material_override = wood
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

# Buffer stops at the end of the line.
static func buffer(parent: Node3D, x: float, dir: float, floor_y: float, z: float) -> void:
	var red := _mat(Color("b42626"), 0.2, 0.6)
	var dark := _mat(Color("23262b"), 0.4, 0.6)
	Builder.add_box(parent, "BufferBlock", Vector3(x + dir * 0.5, floor_y - 0.4, z), Vector3(1.0, 1.4, 3.0), dark)
	for rz in [-0.9, 0.9]:
		Builder.add_detail(parent, "Buffer", Vector3(x - dir * 0.1, floor_y - 0.1, z + rz), Vector3(0.5, 0.35, 0.35), red)

# ------------------------------------------------------------------ a platform

# spec: stop (index in train.stops), x0, x1, y (platform top = train floor), side (+1 platform at +z of the
# track, -1 at -z), edge (z of the platform's existing edge nearest the track, or == near to add none),
# back (z of its far edge), canopy, access_x and access_z (where people come up), style {accent, sign, ink}, name.
# Returns {cache: Vector3 (a spot inside the maintenance room), seats: n}.
static func fit(parent: Node3D, train, spec: Dictionary) -> Dictionary:
	var side: float = float(spec.side)
	var tz: float = train.track_z
	var y: float = spec.y
	var near: float = tz + side * (train.WIDTH * 0.5 + 0.22)
	var edge: float = float(spec.get("edge", near))
	var back: float = float(spec.back)
	var x0: float = spec.x0
	var x1: float = spec.x1
	var mid := (x0 + x1) * 0.5
	var L := x1 - x0
	var depth := absf(back - near)
	var accent: Color = spec.get("accent", Color("2b78c4"))
	var concrete := _mat(Color("8b8f95"), 0.0, 0.9)
	var steel := _mat(Color("5a6068"), 0.6, 0.45)
	var white := _mat(Color("e9ebee"), 0.0, 0.6)
	var dark := _mat(Color("1b1d22"), 0.2, 0.6)
	var yellow := _mat(Color("f0c020"), 0.0, 0.7, 0.3)
	var paint := _mat(accent, 0.2, 0.55)
	var screen := _mat(Color("0b1a24"), 0.0, 0.3, 0.0)
	var light := _mat(Color("fff2d0"), 0.0, 0.5, 1.8)
	var node := Node3D.new()
	node.name = "Station_" + str(spec.name).replace(" ", "_")
	parent.add_child(node)
	# The strip that closes the gap between the platform and the train.
	if absf(edge - near) > 0.05:
		var z0 := minf(near, edge)
		Builder.add_box(node, "Lip", Vector3(mid, y - 0.5, (near + edge) * 0.5), Vector3(L, 1.0, absf(near - edge)), concrete)
		z0 = z0
	Builder.add_detail(node, "SafetyLine", Vector3(mid, y + 0.012, near + side * 0.32), Vector3(L, 0.02, 0.42), yellow)
	for k in range(int(L / 1.1)):
		Builder.add_detail(node, "Tactile", Vector3(x0 + 0.55 + k * 1.1, y + 0.014, near + side * 0.7), Vector3(0.7, 0.012, 0.3), yellow)
	var info := {"cache": Vector3.ZERO, "seats": 0}
	var row: float = near + side * minf(depth * 0.55, 3.2)
	var rear: float = back - side * 0.35
	# Canopy and its posts, lit from below.
	if spec.get("canopy", true):
		var roof_y := y + 3.9
		var roof_z := (near + side * 0.5 + back) * 0.5
		Builder.add_box(node, "Canopy", Vector3(mid, roof_y, roof_z), Vector3(L, 0.22, absf(back - near) - 0.5), white)
		Builder.add_detail(node, "CanopyEdge", Vector3(mid, roof_y - 0.1, near + side * 0.55), Vector3(L, 0.3, 0.14), paint)
		# Posts stand between the doors, never in front of one: a car's doors are at +-4.8 and the outer pairs
		# +-11.2 and +-20.8 of its middle, so the gaps are at 0, +-16 and past the last door.
		var stop_x: float = float(train.stops[int(spec.stop)].x)
		var post_xs: Array = []
		for off in [-26.0, -16.0, 0.0, 16.0, 26.0]:
			if stop_x + off > x0 + 0.5 and stop_x + off < x1 - 0.5:
				post_xs.append(stop_x + off)
		for px in post_xs:
			Builder.add_box(node, "Post", Vector3(px, y + 1.95, near + side * 0.95), Vector3(0.22, 3.9, 0.22), steel)
			var board := Builder.add_detail(node, "NameBoard", Vector3(px, y + 3.35, near + side * 0.95 - side * 0.14), Vector3(2.6, 0.55, 0.06), dark)
			for facing in [-1.0, 1.0]:
				_label(node, str(spec.name), Vector3(px, y + 3.35, near + side * 0.95 - side * 0.14 + facing * 0.04), 0.0 if facing > 0 else PI, 0.0046, Color.WHITE, 60)
			board.name = "NameBoard"
			Builder.add_detail(node, "Strip", Vector3(px, y + 3.76, row), Vector3(3.0, 0.05, 0.3), light)
			if post_xs.find(px) % 2 == 0:
				var lamp := OmniLight3D.new()
				lamp.position = Vector3(px, y + 3.4, row)
				lamp.omni_range = 11.0
				lamp.light_energy = 0.8
				lamp.light_color = Color("fff0d0")
				node.add_child(lamp)
	# Benches along the back, and a bin by each.
	var seats := 0
	for i in range(int(L / 14.0) if spec.get("benches", true) else 0):
		var bx: float = x0 + 7.0 + i * 14.0
		Builder.add_box(node, "Bench", Vector3(bx, y + 0.24, rear - side * 0.45), Vector3(2.4, 0.48, 0.5), _mat(Color("3a3f48"), 0.2, 0.7))
		Builder.add_detail(node, "BenchBack", Vector3(bx, y + 0.8, rear - side * 0.15), Vector3(2.4, 0.5, 0.08), paint)
		seats += 3
		Builder.add_detail_cylinder(node, "Bin", Vector3(bx + 2.0, y + 0.45, rear - side * 0.3), 0.26, 0.22, 0.9, steel)
	info.seats = seats
	# Ticket machines, an information pillar with the live display, a timetable and a route map.
	var machines: float = float(spec.get("machines_x", x0 + 5.0))
	for k in (2 if spec.get("machines", true) else 0):
		Builder.add_box(node, "TicketMachine", Vector3(machines + k * 1.1, y + 0.9, rear - side * 0.5), Vector3(0.8, 1.8, 0.55), paint)
		Builder.add_detail(node, "TicketScreen", Vector3(machines + k * 1.1, y + 1.4, rear - side * 1.0 + side * 0.31), Vector3(0.56, 0.4, 0.03), screen)
		_label(node, "TICKETS", Vector3(machines + k * 1.1, y + 1.4, rear - side * 1.0 + side * 0.33), 0.0 if side < 0 else PI, 0.0034, Color("8affea"), 40)
		Builder.add_detail(node, "CardSlot", Vector3(machines + k * 1.1, y + 1.0, rear - side * 1.0 + side * 0.31), Vector3(0.24, 0.06, 0.03), yellow)
	var ix: float = x0 + L * 0.5 - 6.0
	Builder.add_box(node, "InfoPillar", Vector3(ix, y + 1.3, row), Vector3(0.5, 2.6, 0.3), dark)
	for facing in [-1.0, 1.0]:
		var d := _label(node, "NEXT TRAIN\n--", Vector3(ix, y + 2.1, row + facing * 0.17), 0.0 if facing > 0 else PI, 0.0046, spec.get("sign", Color("ff9a2e")), 52)
		train.boards.append({"label": d, "stop": int(spec.stop), "kind": "eta"})
		_label(node, "%s PLATFORM" % str(spec.name), Vector3(ix, y + 1.45, row + facing * 0.17), 0.0 if facing > 0 else PI, 0.0036, Color.WHITE, 40)
	# Back wall furniture: timetable, route map, adverts. Without a wall they stand free, lettered both sides.
	var wall: bool = spec.get("wall", true)
	var board_x: float = x0 + L * 0.5 + 4.0
	var wall_z: float = back - side * 0.1 if wall else rear - side * 1.6
	if wall:
		Builder.add_detail(node, "BackWall", Vector3(mid, y + 1.4, back), Vector3(L, 2.8, 0.2), _mat(Color("9aa2a4").darkened(float(spec.get("wear", 0.0)) * 0.3), 0.0, 0.8))
		# Tiled to shoulder height with a stripe in the line's colour; ribs and a coping on the street side,
		# where the whole length of it is seen from below.
		var tile := _mat(Color("5d6d72"), 0.0, 0.5)
		for face in [-1.0, 1.0]:
			Builder.add_detail(node, "WallTiles", Vector3(mid, y + 0.55, back + face * 0.11), Vector3(L, 1.1, 0.03), tile)
			Builder.add_detail(node, "WallStripe", Vector3(mid, y + 1.17, back + face * 0.115), Vector3(L, 0.12, 0.04), _mat(accent, 0.0, 0.5, 0.2))
		Builder.add_detail(node, "WallCoping", Vector3(mid, y + 2.86, back), Vector3(L + 0.1, 0.14, 0.42), concrete)
		for i in int(L / 4.0) + 1:
			Builder.add_detail(node, "WallRib", Vector3(x0 + minf(L, i * 4.0), y + 1.4, back + side * 0.2), Vector3(0.24, 2.8, 0.22), steel)
	var dir: float = 0.0 if side < 0 else PI
	var ink := Color(0.1, 0.1, 0.14)
	var put := func(text: String, px: float, py: float, off: float, size: float, colour: Color, font: int) -> void:
		_label(node, text, Vector3(px, py, wall_z - side * off), dir, size, colour, font)
		if not wall:
			_label(node, text, Vector3(px, py, wall_z + side * off), dir + PI, size, colour, font)
	var panel := func(px: float, size: Vector3, mat: StandardMaterial3D, py := 1.6) -> void:
		Builder.add_detail(node, "Panel", Vector3(px, y + py, wall_z), Vector3(size.x, size.y, 0.08 if wall else 0.1), mat)
		if not wall:
			for leg in [-1.0, 1.0]:
				Builder.add_detail(node, "PanelLeg", Vector3(px + leg * (size.x * 0.5 - 0.1), y + (py - size.y * 0.5) * 0.5 + 0.4, wall_z), Vector3(0.08, py - size.y * 0.5 + 0.2, 0.08), steel)
	panel.call(board_x, Vector3(1.6, 1.2, 0.05), white)
	put.call("TIMETABLE", board_x, y + 2.05, 0.1, 0.0036, ink, 56)
	put.call("TRAINS RUN BOTH WAYS\nALL DAY AND ALL NIGHT\nEVERY %d MIN" % int(train.period / 60.0 + 0.5), board_x, y + 1.55, 0.1, 0.0026, ink, 48)
	var map_x: float = board_x - 3.0
	panel.call(map_x, Vector3(2.4, 1.2, 0.05), white)
	var lo: float = float(train.turn[0])
	var hi: float = float(train.turn[1])
	Builder.add_detail(node, "MapLine", Vector3(map_x, y + 1.35, wall_z - side * 0.07), Vector3(2.0, 0.06, 0.02), paint)
	for i in train.stops.size():
		var f: float = (float(train.stops[i].x) - lo) / maxf(hi - lo, 1.0)
		var sx: float = map_x - 1.0 + 2.0 * f if side > 0 else map_x + 1.0 - 2.0 * f
		Builder.add_detail(node, "MapStop", Vector3(sx, y + 1.35, wall_z - side * 0.08), Vector3(0.14, 0.14, 0.02), _mat(Color("d6342b"), 0.0, 0.6, 0.4) if i == int(spec.stop) else dark)
		put.call(str(train.stops[i].name), sx, y + 1.62, 0.1, 0.0028, ink, 48)
	put.call("%s  ROUTE MAP  •  YOU ARE HERE" % str(spec.get("line", "LINE")), map_x, y + 2.05, 0.1, 0.0028, ink, 44)
	var ads: Array = spec.get("ads", [["VOLT ENERGY", Color("ffdc3a")], ["KAZE COLA", Color("e8453c")], ["NOVA OIL", Color("3ac4ff")]])
	for k in 3:
		var ax: float = x0 + 12.0 + k * (L - 24.0) * 0.5
		var info_ad: Array = ads[k % ads.size()]
		panel.call(ax, Vector3(2.0, 1.5, 0.05), _mat((info_ad[1] as Color).darkened(0.4), 0.0, 0.5, 0.5))
		put.call(info_ad[0], ax, y + 1.6, 0.1, 0.0042, info_ad[1], 56)
	# Vending machines at the far end, and gates at the access.
	for k in (2 if spec.get("vending", true) else 0):
		var vx: float = (float(spec.vending_x) + k * 1.1) if spec.has("vending_x") else x1 - 3.0 - k * 1.1
		Builder.add_box(node, "Vending", Vector3(vx, y + 0.95, rear - side * 0.5), Vector3(0.9, 1.9, 0.7), _mat([Color("d6342b"), Color("2f7fd0")][k], 0.2, 0.5))
		Builder.add_detail(node, "VendingFront", Vector3(vx, y + 1.1, rear - side * 1.0 + side * 0.36), Vector3(0.7, 1.1, 0.03), _mat(Color("fff2d0"), 0.0, 0.5, 1.2))
	if spec.has("access_x"):
		var gx: float = float(spec.access_x)
		# Lanes 1.4 m clear: a fighter has to walk through without lining up.
		var lanes := 3 if depth > 5.5 else 1
		var gz: float = spec.get("access_z", row)
		for k in lanes + 1:
			Builder.add_box(node, "GatePost", Vector3(gx, y + 0.5, gz + (k - lanes * 0.5) * 1.5), Vector3(0.3, 1.0, 0.1), steel)
		for k in lanes:
			Builder.add_detail(node, "GateLight", Vector3(gx, y + 1.05, gz + (k + 0.5 - lanes * 0.5) * 1.5), Vector3(0.12, 0.06, 0.12), _mat(Color("3aff9a"), 0.0, 0.5, 2.0))
		_label(node, "TICKET GATES  •  TAP IN / TAP OUT", Vector3(gx, y + 2.6, gz), -PI * 0.5, 0.0034, Color("8affea"), 48)
	# Maintenance room against the back, door on the platform end, with a locker and a crate.
	var rx: float = x1 - 12.0
	var rw := 4.0
	var rd := minf(3.2, depth - 1.2)
	if rd > 2.2 and L > 30.0 and spec.get("room", true):
		var rz: float = back - side * (rd * 0.5 + 0.05)
		for end in [-1.0, 1.0]:
			Builder.add_box(node, "RoomWall", Vector3(rx + end * rw * 0.5, y + 1.3, rz), Vector3(0.14, 2.6, rd), concrete)
		Builder.add_box(node, "RoomWall", Vector3(rx, y + 1.3, rz + side * (rd * 0.5 - 0.07)), Vector3(rw, 2.6, 0.14), concrete)
		Builder.add_box(node, "RoomWall", Vector3(rx - 1.45, y + 1.3, rz - side * (rd * 0.5 - 0.07)), Vector3(1.1, 2.6, 0.14), concrete)
		Builder.add_box(node, "RoomWall", Vector3(rx + 1.45, y + 1.3, rz - side * (rd * 0.5 - 0.07)), Vector3(1.1, 2.6, 0.14), concrete)
		Builder.add_box(node, "RoomLintel", Vector3(rx, y + 2.4, rz - side * (rd * 0.5 - 0.07)), Vector3(1.8, 0.4, 0.14), concrete)
		Builder.add_box(node, "RoomRoof", Vector3(rx, y + 2.7, rz), Vector3(rw + 0.3, 0.2, rd + 0.1), steel)
		Builder.add_detail(node, "Locker", Vector3(rx - 1.4, y + 1.0, rz + side * (rd * 0.5 - 0.35)), Vector3(1.0, 2.0, 0.5), _mat(Color("4a5a50"), 0.3, 0.6))
		Builder.add_box(node, "Crate", Vector3(rx + 1.2, y + 0.4, rz + side * (rd * 0.5 - 0.5)), Vector3(0.9, 0.8, 0.8), _mat(Color("6b5a3a"), 0.0, 0.9))
		Builder.add_detail(node, "RoomLight", Vector3(rx, y + 2.55, rz), Vector3(1.2, 0.05, 0.25), light)
		_label(node, "STAFF ONLY", Vector3(rx, y + 2.15, rz - side * (rd * 0.5 + 0.03)), dir, 0.0034, Color("f0c020"), 48)
		var room_light := OmniLight3D.new()
		room_light.position = Vector3(rx, y + 2.2, rz)
		room_light.omni_range = 6.0
		room_light.light_energy = 0.7
		node.add_child(room_light)
		info.cache = Vector3(rx, y + 0.45, rz)
	return info
