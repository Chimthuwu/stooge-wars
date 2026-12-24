extends RefCounted
# The carriages of a rail/train.gd consist: shell, interior, doors, gangways, cabs. Everything that never
# moves relative to the train is batched into a few meshes per material (a train is a dozen draw calls,
# not hundreds); only the door leaves are separate nodes. Coordinates are the train body's: x along the
# track, z across it, y up from the floor.

const LENGTH := 15.0
const GAP := 1.0
const WIDTH := 3.6
const HEIGHT := 3.2
const CEILING := 2.95
const WALL := 0.12
const DOOR_WIDTH := 1.5
const DOOR_TRAVEL := 0.8
const DOOR_AT := 4.8
const CAB := 1.9
const SILL := 0.95
const HEADER := 2.25

const DEFAULTS := {
	"shell": Color("c9ced4"), "stripe": Color("2b78c4"), "roof": Color("8c929a"), "under": Color("2a2d33"),
	"inside": Color("d8d9d2"), "floor": Color("4a4d52"), "seat": Color("2f5f86"), "seat2": Color("e3b341"),
	"door": Color("a9b0b8"), "light": Color("fff1d0"), "pole": Color("d9dde2"), "wear": 0.0,
	"number": "7001", "line": "LINE", "ads": [["VOLT ENERGY", Color("ffdc3a")], ["KAZE COLA", Color("e8453c")]],
	"cab": true, "sign": Color("ff9a2e"), "glass": Color(0.45, 0.65, 0.78, 0.2),
}

# ------------------------------------------------------------------ batching

class Mesher extends RefCounted:
	var tools := {}
	var mats := {}
	const FACES := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	func material(key: String) -> StandardMaterial3D:
		if mats.has(key):
			return mats[key]
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.5
		m.metallic = 0.2
		match key:
			"matte":
				m.roughness = 0.92
				m.metallic = 0.0
			"metal":
				m.roughness = 0.34
				m.metallic = 0.8
			"glass":
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.roughness = 0.08
				m.metallic = 0.1
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
			_:
				if key.begins_with("g:"):
					var c := Color(key.substr(2))
					m.vertex_color_use_as_albedo = false
					m.albedo_color = c
					m.emission_enabled = true
					m.emission = c
					m.emission_energy_multiplier = 1.6
		mats[key] = m
		return m

	func box(key: String, colour: Color, centre: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
		var st: SurfaceTool = tools.get(key)
		if st == null:
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = st
		var half := size * 0.5
		for face in FACES:
			var n: Vector3 = basis * face[0]
			var du: Vector3 = basis * (face[1] * half)
			var dv: Vector3 = basis * (face[2] * half)
			var c: Vector3 = centre + basis * (face[0] * half)
			var quad := [c - du - dv, c - du + dv, c + du + dv, c + du - dv]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(colour)
				st.set_normal(n)
				st.add_vertex(quad[idx])

	# A round bar between two points (poles, rails, wheels on their sides).
	func bar(key: String, colour: Color, a: Vector3, b: Vector3, radius: float) -> void:
		var axis := b - a
		var length := axis.length()
		if length < 0.001:
			return
		var y := axis / length
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		var z := x.cross(y)
		box(key, colour, (a + b) * 0.5, Vector3(radius * 2.0, length, radius * 2.0), Basis(x, y, z))

	func commit(parent: Node3D) -> void:
		for key in tools:
			var st: SurfaceTool = tools[key]
			var mesh := st.commit()
			var node := MeshInstance3D.new()
			node.name = "Hull_" + key.replace(":", "_")
			node.mesh = mesh
			node.material_override = material(key)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)

# ------------------------------------------------------------------ the consist

static func build(train, given: Dictionary) -> void:
	var style: Dictionary = DEFAULTS.duplicate(true)
	style.merge(given, true)
	var m := Mesher.new()
	var n: int = train.cars
	var cx0: float = -((n - 1) * 0.5) * (LENGTH + GAP)
	for i in n:
		_car(train, m, style, i, cx0 + i * (LENGTH + GAP))
	for i in n - 1:
		_gangway(train, m, style, cx0 + i * (LENGTH + GAP) + LENGTH * 0.5 + GAP * 0.5)
	if style.cab:
		_nose(train, m, style, -1.0, cx0 - LENGTH * 0.5)
		_nose(train, m, style, 1.0, cx0 + (n - 1) * (LENGTH + GAP) + LENGTH * 0.5)
	m.commit(train.body)

static func _solid(train, centre: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	train.body.add_child(shape)
	return shape

static func _label(train, text: String, at: Vector3, yaw: float, size: float, colour: Color, font := 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.rotation.y = yaw
	l.pixel_size = size
	l.font_size = font
	l.modulate = colour
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	train.body.add_child(l)
	return l

static func _car(train, m: Mesher, s: Dictionary, index: int, cx: float) -> void:
	var first: bool = index == 0 and s.cab
	var last: bool = index == train.cars - 1 and s.cab
	var h := LENGTH * 0.5
	var x_min: float = cx - h + (CAB if first else 0.0)
	var x_max: float = cx + h - (CAB if last else 0.0)
	var wear: float = s.wear
	# Floor, ceiling, roof, underframe.
	_solid(train, Vector3(cx, -0.15, 0), Vector3(LENGTH, 0.3, WIDTH))
	m.box("matte", s.floor, Vector3(cx, -0.01, 0), Vector3(LENGTH - 0.1, 0.02, WIDTH - 0.3))
	m.box("matte", s.floor.lightened(0.18), Vector3(cx, 0.0, 0), Vector3(LENGTH - 0.1, 0.022, 0.5))
	m.box("matte", s.under, Vector3(cx, -0.5, 0), Vector3(LENGTH - 2.0, 0.55, WIDTH - 0.9))
	for bx in [-5.2, 5.2]:
		for z in [-1.35, 1.35]:
			m.bar("metal", Color("1b1d22"), Vector3(cx + bx - 0.7, -0.62, z - 0.1), Vector3(cx + bx - 0.7, -0.62, z + 0.1), 0.38)
			m.bar("metal", Color("1b1d22"), Vector3(cx + bx + 0.7, -0.62, z - 0.1), Vector3(cx + bx + 0.7, -0.62, z + 0.1), 0.38)
		m.box("metal", Color("23262c"), Vector3(cx + bx, -0.55, 0), Vector3(2.0, 0.22, 2.4))
	_solid(train, Vector3(cx, CEILING + 0.125, 0), Vector3(LENGTH, 0.25, WIDTH))
	m.box("matte", s.inside.lightened(0.1), Vector3(cx, CEILING - 0.01, 0), Vector3(LENGTH - 0.1, 0.03, WIDTH - 0.3))
	m.box("paint", s.roof, Vector3(cx, HEIGHT - 0.03, 0), Vector3(LENGTH, 0.14, WIDTH - 0.3))
	m.box("paint", s.roof.darkened(0.12), Vector3(cx, HEIGHT + 0.12, 0), Vector3(LENGTH - 1.4, 0.16, WIDTH - 1.2))
	for ux in [-4.0, 0.5, 4.5]:
		m.box("metal", Color("6f757c"), Vector3(cx + ux, HEIGHT + 0.36, 0), Vector3(1.9, 0.28, 1.5))
		m.box("matte", Color("2d3036"), Vector3(cx + ux, HEIGHT + 0.51, 0), Vector3(1.7, 0.04, 1.3))
	# Side walls with door openings, window band and header.
	var spans := [[x_min - cx, -DOOR_AT - DOOR_WIDTH * 0.5], [-DOOR_AT + DOOR_WIDTH * 0.5, DOOR_AT - DOOR_WIDTH * 0.5], [DOOR_AT + DOOR_WIDTH * 0.5, x_max - cx]]
	for side in [-1.0, 1.0]:
		var zw: float = side * (WIDTH * 0.5 - WALL * 0.5)
		for span in spans:
			var a: float = cx + span[0]
			var b: float = cx + span[1]
			if b - a < 0.2:
				continue
			_solid(train, Vector3((a + b) * 0.5, 1.5, zw), Vector3(b - a, 3.0, WALL))
			_wall_visual(m, s, a, b, side, wear)
		for door_x in [-DOOR_AT, DOOR_AT]:
			_door(train, m, s, cx + door_x, side, index)
		# Livery band, plate and dirt on the outside.
		m.box("paint", s.stripe, Vector3(cx, 0.78, side * (WIDTH * 0.5 + 0.005)), Vector3(LENGTH - 0.05, 0.22, 0.02))
		m.box("paint", s.stripe.darkened(0.25), Vector3(cx, 0.55, side * (WIDTH * 0.5 + 0.005)), Vector3(LENGTH - 0.05, 0.07, 0.02))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s%d%d" % [s.number, index, int(side)])
		for k in int(wear * 14.0):
			var wx := cx + rng.randf_range(-6.8, 6.8)
			m.box("matte", Color(0.08, 0.07, 0.06).lerp(Color("5a4a3a"), rng.randf()), Vector3(wx, rng.randf_range(0.3, 1.6), side * (WIDTH * 0.5 + 0.012)), Vector3(rng.randf_range(0.2, 0.8), rng.randf_range(0.4, 1.8), 0.012))
		_label(train, "%s  %s" % [s.line, s.number], Vector3(cx - 3.3 * side, 1.25, side * (WIDTH * 0.5 + 0.02)), 0.0 if side > 0 else PI, 0.006, Color(0.12, 0.14, 0.16), 48)
	# Ends: the doorway to the next carriage, or the cab partition.
	for end in [-1.0, 1.0]:
		var open_end: bool = not ((end < 0.0 and first) or (end > 0.0 and last))
		var ex: float = cx + end * h
		if open_end:
			for side in [-1.0, 1.0]:
				_solid(train, Vector3(ex, 1.5, side * 1.2), Vector3(WALL, 3.0, 1.2))
				m.box("paint", s.inside, Vector3(ex - end * 0.0, 1.45, side * 1.2), Vector3(WALL, 2.9, 1.2))
			_solid(train, Vector3(ex, 2.6, 0), Vector3(WALL, 0.8, 1.2))
			m.box("paint", s.inside, Vector3(ex, 2.6, 0), Vector3(WALL, 0.8, 1.2))
		else:
			var px: float = cx + end * (h - CAB)
			_solid(train, Vector3(px, 1.5, 0), Vector3(WALL, 3.0, WIDTH))
			_cab(train, m, s, px, end)
	_interior(train, m, s, cx, x_min, x_max, first, last)

static func _wall_visual(m: Mesher, s: Dictionary, a: float, b: float, side: float, wear: float) -> void:
	var zo: float = side * (WIDTH * 0.5 - 0.02)
	var zi: float = side * (WIDTH * 0.5 - WALL + 0.02)
	var mid := (a + b) * 0.5
	var len := b - a
	m.box("paint", s.shell, Vector3(mid, SILL * 0.5, zo), Vector3(len, SILL, 0.05))
	m.box("paint", s.shell, Vector3(mid, (HEADER + CEILING + 0.1) * 0.5, zo), Vector3(len, CEILING + 0.1 - HEADER, 0.05))
	m.box("matte", s.inside, Vector3(mid, SILL * 0.5, zi), Vector3(len, SILL, 0.06))
	m.box("matte", s.inside, Vector3(mid, (HEADER + CEILING) * 0.5, zi), Vector3(len, CEILING - HEADER, 0.06))
	m.box("glass", s.glass, Vector3(mid, (SILL + HEADER) * 0.5, side * (WIDTH * 0.5 - 0.06)), Vector3(len, HEADER - SILL, 0.02))
	var pillars := maxi(1, int(len / 1.9))
	for k in range(pillars + 1):
		var px: float = a + len * k / pillars
		m.box("paint", s.shell.darkened(0.08), Vector3(px, (SILL + HEADER) * 0.5, side * (WIDTH * 0.5 - 0.07)), Vector3(0.1, HEADER - SILL, 0.09))

static func _door(train, m: Mesher, s: Dictionary, x: float, side: float, car: int) -> void:
	var zw: float = side * (WIDTH * 0.5 - WALL * 0.5)
	# Header over the opening, and the frame.
	_solid(train, Vector3(x, (HEADER + CEILING) * 0.5 + 0.02, zw), Vector3(DOOR_WIDTH + 0.1, CEILING - HEADER + 0.1, WALL))
	m.box("paint", s.shell, Vector3(x, (HEADER + CEILING + 0.1) * 0.5, side * (WIDTH * 0.5 - 0.02)), Vector3(DOOR_WIDTH + 0.1, CEILING + 0.1 - HEADER, 0.05))
	m.box("matte", s.inside, Vector3(x, (HEADER + CEILING) * 0.5, side * (WIDTH * 0.5 - WALL + 0.02)), Vector3(DOOR_WIDTH + 0.1, CEILING - HEADER, 0.06))
	for edge in [-1.0, 1.0]:
		m.box("metal", s.pole.darkened(0.2), Vector3(x + edge * (DOOR_WIDTH * 0.5 + 0.03), HEADER * 0.5, side * (WIDTH * 0.5 - 0.06)), Vector3(0.07, HEADER, 0.1))
	m.box("matte", Color("3b3e44"), Vector3(x, 0.01, side * (WIDTH * 0.5 - WALL * 0.5)), Vector3(DOOR_WIDTH + 0.1, 0.03, WALL))
	# The two leaves slide into the wall to either side.
	var record := {"car": car, "x": x, "side": int(side), "leaves": []}
	for dir in [-1.0, 1.0]:
		var base_x: float = x + dir * DOOR_WIDTH * 0.25
		var leaf_w: float = DOOR_WIDTH * 0.5 - 0.01
		var mesh := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = Vector3(leaf_w, HEADER - 0.02, 0.05)
		mesh.mesh = cube
		var paint := StandardMaterial3D.new()
		paint.albedo_color = s.door
		paint.metallic = 0.3
		paint.roughness = 0.5
		mesh.material_override = paint
		mesh.position = Vector3(base_x, (HEADER - 0.02) * 0.5, zw)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		train.body.add_child(mesh)
		var pane := MeshInstance3D.new()
		var pane_mesh := BoxMesh.new()
		pane_mesh.size = Vector3(leaf_w - 0.16, 0.9, 0.06)
		pane.mesh = pane_mesh
		var glass := StandardMaterial3D.new()
		glass.albedo_color = s.glass
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.08
		pane.material_override = glass
		pane.position = Vector3(0, 0.35, 0)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.add_child(pane)
		var shape := _solid(train, mesh.position, Vector3(leaf_w, HEADER - 0.02, WALL * 0.8))
		record.leaves.append({"shape": shape, "mesh": mesh, "x": base_x, "dir": dir})
	train.doors.append(record)

# ------------------------------------------------------------------ inside a carriage

static func _interior(train, m: Mesher, s: Dictionary, cx: float, x_min: float, x_max: float, first: bool, last: bool) -> void:
	# Light strips and a lamp.
	var glow: String = "g:" + (s.light as Color).to_html(false)
	for side in [-1.0, 1.0]:
		m.box(glow, s.light, Vector3((x_min + x_max) * 0.5, CEILING - 0.04, side * 0.95), Vector3(x_max - x_min - 0.8, 0.04, 0.22))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3((x_min + x_max) * 0.5, 2.6, 0)
	lamp.omni_range = 7.5
	lamp.light_energy = 0.9
	lamp.light_color = s.light
	lamp.shadow_enabled = false
	train.body.add_child(lamp)
	# Benches along the walls between the doors and the ends, with seat backs and dividers.
	var benches := [[-3.7, 3.7]]
	if not first:
		benches.append([-DOOR_AT - DOOR_WIDTH * 0.5 - 1.5, -DOOR_AT - DOOR_WIDTH * 0.5 - 0.1])
	else:
		benches.append([x_min - cx + 0.15, -DOOR_AT - DOOR_WIDTH * 0.5 - 0.15])
	if not last:
		benches.append([DOOR_AT + DOOR_WIDTH * 0.5 + 0.1, DOOR_AT + DOOR_WIDTH * 0.5 + 1.5])
	else:
		benches.append([DOOR_AT + DOOR_WIDTH * 0.5 + 0.15, x_max - cx - 0.15])
	for side in [-1.0, 1.0]:
		var zc: float = side * (WIDTH * 0.5 - WALL - 0.27)
		for bench in benches:
			var a: float = cx + bench[0]
			var b: float = cx + bench[1]
			if b - a < 0.6:
				continue
			_solid(train, Vector3((a + b) * 0.5, 0.23, zc), Vector3(b - a, 0.46, 0.54))
			var seat_colour: Color = s.seat if int(a) % 2 == 0 else s.seat
			m.box("matte", seat_colour, Vector3((a + b) * 0.5, 0.35, zc), Vector3(b - a, 0.12, 0.5))
			m.box("matte", s.seat.darkened(0.3), Vector3((a + b) * 0.5, 0.15, zc), Vector3(b - a, 0.3, 0.46))
			m.box("matte", seat_colour, Vector3((a + b) * 0.5, 0.78, side * (WIDTH * 0.5 - WALL - 0.04)), Vector3(b - a, 0.5, 0.07))
			var count := maxi(1, int((b - a) / 0.72))
			for k in range(count + 1):
				var dx: float = a + (b - a) * k / count
				m.box("matte", s.seat.darkened(0.45), Vector3(dx, 0.4, zc), Vector3(0.025, 0.14, 0.5))
			for k in count:
				var sx: float = a + (b - a) * (k + 0.5) / count
				train.seats.append({"pos": Vector3(sx, 0.1, side * 1.28), "yaw": 0.0 if side > 0.0 else PI, "who": 0})
			# Priority seats are a different colour.
			m.box("matte", s.seat2, Vector3(a + 0.36, 0.415, zc), Vector3(0.7, 0.02, 0.46))
	# Handrails along the ceiling, and strap handles hanging from them.
	for z in [-0.75, 0.75]:
		m.bar("metal", s.pole, Vector3(x_min + 0.3, 2.5, z), Vector3(x_max - 0.3, 2.5, z), 0.022)
		var hx: float = x_min + 1.0
		while hx < x_max - 0.6:
			m.box("matte", Color("1d1f23"), Vector3(hx, 2.33, z), Vector3(0.025, 0.34, 0.025))
			m.bar("matte", s.seat2, Vector3(hx, 2.12, z - 0.07), Vector3(hx, 2.12, z + 0.07), 0.03)
			hx += 1.25
	# Poles by the doors and in the middle, and an extinguisher and emergency handle by each door.
	for dx in [-DOOR_AT, DOOR_AT]:
		for edge in [-1.0, 1.0]:
			for side in [-1.0, 1.0]:
				m.bar("metal", s.pole, Vector3(cx + dx + edge * 1.0, 0.0, side * 1.2), Vector3(cx + dx + edge * 1.0, CEILING, side * 1.2), 0.026)
	for side in [-1.0, 1.0]:
		var ex: float = cx + (DOOR_AT + 1.2 if not last or true else 0.0)
		m.bar("paint", Color("c93232"), Vector3(ex, 0.78, side * (WIDTH * 0.5 - WALL - 0.12)), Vector3(ex, 1.18, side * (WIDTH * 0.5 - WALL - 0.12)), 0.075)
		m.box("paint", Color("f0f0f0"), Vector3(ex, 1.34, side * (WIDTH * 0.5 - WALL - 0.03)), Vector3(0.28, 0.2, 0.02))
		_label(train, "FIRE", Vector3(ex, 1.34, side * (WIDTH * 0.5 - WALL - 0.045)), PI if side > 0 else 0.0, 0.0035, Color("b01c1c"), 44)
		var hx2: float = cx - DOOR_AT - 1.3
		m.box("paint", Color("d62222"), Vector3(hx2, 1.25, side * (WIDTH * 0.5 - WALL - 0.03)), Vector3(0.22, 0.14, 0.04))
		_label(train, "EMERGENCY", Vector3(hx2, 1.13, side * (WIDTH * 0.5 - WALL - 0.05)), PI if side > 0 else 0.0, 0.0028, Color("f0f0f0"), 40)
	# Information: a destination display over each door, a route map and adverts above the windows.
	for side in [-1.0, 1.0]:
		var zf: float = side * (WIDTH * 0.5 - WALL - 0.045)
		var yaw := PI if side > 0.0 else 0.0
		for dx in [-DOOR_AT, DOOR_AT]:
			m.box("matte", Color("15171b"), Vector3(cx + dx, 2.78, zf + side * -0.0), Vector3(1.2, 0.26, 0.04))
			var l := _label(train, "NEXT", Vector3(cx + dx, 2.78, zf - side * 0.03), yaw, 0.0036, s.sign, 48)
			train.dest_labels.append(l)
		var ad := 0
		for ax in [-2.2, 2.2]:
			var info: Array = s.ads[(ad + int(cx * 0.1)) % s.ads.size()]
			ad += 1
			m.box("matte", Color("101216"), Vector3(cx + ax, 2.6, zf), Vector3(1.7, 0.6, 0.03))
			m.box("paint", (info[1] as Color).darkened(0.35), Vector3(cx + ax, 2.6, zf - side * 0.008), Vector3(1.62, 0.54, 0.02))
			_label(train, info[0], Vector3(cx + ax, 2.6, zf - side * 0.03), yaw, 0.0042, info[1], 54)
		_route_map(train, m, s, cx, side, zf, yaw)

static func _route_map(train, m: Mesher, s: Dictionary, cx: float, side: float, zf: float, yaw: float) -> void:
	var at := Vector3(cx, 2.55, zf)
	# Only one map per side per carriage, over the opposite window.
	var x: float = cx + 0.0
	m.box("matte", Color("f4f2ea"), Vector3(x, 2.58, zf), Vector3(2.0, 0.5, 0.025))
	var stops: Array = train.stops
	var lo: float = float(train.turn[0])
	var hi: float = float(train.turn[1])
	m.box("paint", s.stripe, Vector3(x, 2.5, zf - side * 0.016), Vector3(1.8, 0.04, 0.012))
	for i in stops.size():
		var fx: float = (float(stops[i].x) - lo) / maxf(hi - lo, 1.0)
		var px: float = x - 0.9 + 1.8 * fx
		m.box("paint", Color("d6342b"), Vector3(px, 2.5, zf - side * 0.02), Vector3(0.08, 0.08, 0.012))
		_label(train, str(stops[i].name).substr(0, 12), Vector3(px, 2.66 if i % 2 == 0 else 2.36, zf - side * 0.022), yaw, 0.0022, Color(0.1, 0.1, 0.12), 40)
	_label(train, "%s  •  YOU ARE ON THIS TRAIN" % s.line, Vector3(x, 2.77, zf - side * 0.022), yaw, 0.0019, s.stripe.darkened(0.2), 40)

# ------------------------------------------------------------------ gangways, cabs and noses

static func _gangway(train, m: Mesher, s: Dictionary, x: float) -> void:
	_solid(train, Vector3(x, -0.15, 0), Vector3(GAP + 0.2, 0.3, 1.8))
	for side in [-1.0, 1.0]:
		_solid(train, Vector3(x, 1.5, side * 0.95), Vector3(GAP + 0.2, 3.0, 0.1))
		# The folded rubber outside, a lining inside, and the joint between the two roofs.
		m.box("matte", Color("141518"), Vector3(x, 1.5, side * (WIDTH * 0.5 - 0.22)), Vector3(GAP + 0.2, 3.0, 0.12))
		m.box("matte", s.inside.darkened(0.12), Vector3(x, 1.45, side * 0.9), Vector3(GAP + 0.1, 2.9, 0.05))
		for k in 3:
			m.box("matte", Color("0c0d0f"), Vector3(x - GAP * 0.4 + k * GAP * 0.4, 1.5, side * (WIDTH * 0.5 - 0.15)), Vector3(0.05, 3.05, 0.2))
	m.box("matte", Color("141518"), Vector3(x, HEIGHT - 0.08, 0), Vector3(GAP + 0.2, 0.16, WIDTH - 0.5))
	m.box("matte", s.floor.lightened(0.25), Vector3(x, 0.0, 0), Vector3(GAP + 0.15, 0.03, 1.5))
	m.box("matte", s.inside.darkened(0.1), Vector3(x, CEILING - 0.02, 0), Vector3(GAP + 0.1, 0.04, 1.76))

static func _cab(train, m: Mesher, s: Dictionary, px: float, end: float) -> void:
	# The partition has a window, so the driver and the line ahead can be seen from the saloon.
	var wz := 0.85
	m.box("matte", s.inside, Vector3(px, 0.5, 0), Vector3(WALL, 1.0, WIDTH - 0.2))
	m.box("matte", s.inside, Vector3(px, (2.25 + CEILING) * 0.5, 0), Vector3(WALL, CEILING - 2.25, WIDTH - 0.2))
	for side in [-1.0, 1.0]:
		m.box("matte", s.inside, Vector3(px, 1.62, side * (wz + (WIDTH * 0.5 - 0.1 - wz) * 0.5)), Vector3(WALL, 1.25, WIDTH * 0.5 - 0.1 - wz))
	m.box("glass", s.glass, Vector3(px - end * 0.03, 1.62, 0.0), Vector3(0.02, 1.25, wz * 2.0))
	# The cab: a floor, a console with screens, a driver's seat and the driver.
	var cx: float = px + end * CAB * 0.5
	var cab_lamp := OmniLight3D.new()
	cab_lamp.position = Vector3(cx, 2.4, 0)
	cab_lamp.omni_range = 4.0
	cab_lamp.light_energy = 0.8
	cab_lamp.light_color = Color("cfe6ff")
	train.body.add_child(cab_lamp)
	m.box("matte", s.floor.darkened(0.2), Vector3(cx, 0.0, 0), Vector3(CAB - 0.1, 0.03, WIDTH - 0.4))
	m.box("matte", Color("2a2d33"), Vector3(px + end * (CAB - 0.45), 0.85, 0), Vector3(0.55, 0.7, 2.6))
	m.box("matte", Color("3a3d44"), Vector3(px + end * (CAB - 0.52), 1.25, 0), Vector3(0.45, 0.1, 2.6), Basis(Vector3(0, 0, 1), end * -0.35))
	for z in [-0.9, -0.3, 0.3]:
		m.box("g:" + s.sign.to_html(false), s.sign, Vector3(px + end * (CAB - 0.58), 1.34, z), Vector3(0.03, 0.2, 0.4), Basis(Vector3(0, 0, 1), end * -0.35))
	m.box("matte", Color("52545a"), Vector3(px + end * 0.55, 0.5, 0.5), Vector3(0.5, 0.1, 0.5))
	m.box("matte", Color("52545a"), Vector3(px + end * 0.78, 0.85, 0.5), Vector3(0.1, 0.7, 0.5))
	m.box("matte", Color("233a5a"), Vector3(px + end * 0.55, 0.9, 0.5), Vector3(0.32, 0.8, 0.34))
	m.box("matte", Color("d0a88a"), Vector3(px + end * 0.55, 1.45, 0.5), Vector3(0.2, 0.22, 0.2))
	m.box("matte", Color("1c2c4a"), Vector3(px + end * 0.58, 1.58, 0.5), Vector3(0.24, 0.08, 0.24))
	m.box("paint", s.shell, Vector3(cx, (CEILING + 0.1) * 0.5 + 0.1, WIDTH * 0.5 - 0.03), Vector3(CAB, CEILING, 0.05))
	m.box("paint", s.shell, Vector3(cx, (CEILING + 0.1) * 0.5 + 0.1, -WIDTH * 0.5 + 0.03), Vector3(CAB, CEILING, 0.05))
	# A window in each cab side wall.
	for side in [-1.0, 1.0]:
		m.box("glass", s.glass, Vector3(cx, 1.6, side * (WIDTH * 0.5 - 0.06)), Vector3(CAB - 0.3, 0.9, 0.02))

static func _nose(train, m: Mesher, s: Dictionary, end: float, edge: float) -> void:
	# Past the end wall: a lower nose block, a raked windscreen over the cab, side cheeks, lamps and a blind.
	_solid(train, Vector3(edge + end * 0.6, 0.55, 0), Vector3(1.2, 1.1, WIDTH - 0.3))
	_solid(train, Vector3(edge + end * 0.3, 2.0, 0), Vector3(0.6, 1.9, WIDTH - 0.3))
	m.box("paint", s.shell, Vector3(edge + end * 0.6, 0.62, 0), Vector3(1.2, 1.24, WIDTH - 0.1))
	m.box("paint", s.stripe, Vector3(edge + end * 0.6, 0.86, 0), Vector3(1.22, 0.2, WIDTH - 0.08))
	m.box("matte", Color("16181c"), Vector3(edge + end * 0.58, 0.12, 0), Vector3(1.1, 0.28, WIDTH - 0.5))
	var rake := end * 0.557
	m.box("glass", s.glass.darkened(0.1), Vector3(edge + end * 0.58, 2.03, 0), Vector3(0.05, 2.2, WIDTH - 0.75), Basis(Vector3(0, 0, 1), rake))
	m.box("paint", s.shell, Vector3(edge + end * 0.58, 2.03, (WIDTH - 0.75) * 0.5 + 0.1), Vector3(0.1, 2.2, 0.2), Basis(Vector3(0, 0, 1), rake))
	m.box("paint", s.shell, Vector3(edge + end * 0.58, 2.03, -(WIDTH - 0.75) * 0.5 - 0.1), Vector3(0.1, 2.2, 0.2), Basis(Vector3(0, 0, 1), rake))
	for step in [[0.0, 0.4, 2.55], [0.4, 0.8, 1.95], [0.8, 1.15, 1.35]]:
		for side in [-1.0, 1.0]:
			m.box("paint", s.shell, Vector3(edge + end * (float(step[0]) + float(step[1])) * 0.5, float(step[2]) * 0.5 + 0.1, side * (WIDTH * 0.5 - 0.03)), Vector3(float(step[1]) - float(step[0]), float(step[2]), 0.06))
	for z in [-1.2, 1.2]:
		m.box("g:fff4d0" if end > 0.0 else "g:ff3a2a", Color.WHITE, Vector3(edge + end * 1.21, 0.7, z), Vector3(0.05, 0.22, 0.34))
	m.box("matte", Color("111317"), Vector3(edge + end * 0.2, 3.02, 0), Vector3(0.05, 0.22, 1.5))
	var blind := _label(train, "SPECIAL", Vector3(edge + end * 0.23, 3.02, 0), -PI * 0.5 if end > 0.0 else PI * 0.5, 0.0035, s.sign, 50)
	train.dest_labels.append(blind)
