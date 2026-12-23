extends RefCounted
# The built-up half of Lowline: the viaduct through the middle and what is kept under it, the bridges and
# stairs that join the roofs, ground-floor fronts, lived-in rooms, the covered market, and the huts that
# fill the open ground. `site` is lowline.gd's Site.
const Builder := preload("res://arena_builder.gd")
const Kit := preload("res://lowline_kit.gd")
const Civilians := preload("res://civilians.gd")
const Life := preload("res://vice_life.gd")

const DECK_Y := 10.0
const DECK_Z := -58.0
const DECK_HALF := 110.0
const COLUMNS := [-92.0, -66.0, -41.5, -14.0, 14.0, 41.5, 66.0, 92.0]
# Switchback stairs from the street to a roof: [x of the foot, z of the block's south face].
const SWITCHBACKS := [[-76.0, 88.0], [57.0, 80.0], [-115.0, 70.0], [107.0, 105.0]]
# Roof bridges [x0, x1, z0, z1], all at 14 m.
const BRIDGES := [[-60.0, -44.0, 57.5, 60.0], [-10.0, 4.0, 57.5, 60.0], [30.0, 38.0, 57.5, 60.0], [70.0, 74.0, 57.5, 60.0],
	[-121.5, -118.5, 10.0, 40.0], [119.5, 122.5, 60.0, 70.0]]
const CLOTH := [Color("8d3b32"), Color("2f6f6a"), Color("b7852f"), Color("5b6b8c"), Color("c9c2b3"), Color("4d5a3c")]

static var _mats := {}
static var _n := 0

static func _m(c: Color, metallic := 0.15, rough := 0.85, glow := 0.0) -> StandardMaterial3D:
	if glow <= 0.0:
		c = Color(c.r * 0.62, c.g * 0.62, c.b * 0.62)
	var key := [c, metallic, rough, glow]
	if not _mats.has(key):
		_mats[key] = Builder.create_material(c, metallic, rough, c if glow > 0.0 else Color.BLACK, glow)
	return _mats[key]

static func _box(site, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: StandardMaterial3D, rot := Vector3.ZERO) -> void:
	_n += 1
	Builder.add_box(site.root, "Works%d" % _n, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), mat, rot)

static func _trim(site, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, mat: StandardMaterial3D, rot := Vector3.ZERO) -> void:
	_n += 1
	Builder.add_detail(site.root, "WorksTrim%d" % _n, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), mat, rot)

static func _can(site, at: Vector3, radius: float, tall: float, mat: StandardMaterial3D, rot := Vector3.ZERO) -> void:
	Builder.add_detail_cylinder(site.root, "WorksCan", at, radius, radius, tall, mat, rot)

static func _say(site, text: String, at: Vector3, yaw: float, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = height / 64.0
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	label.position = at
	label.rotation.y = yaw
	label.visibility_range_end = 120.0 * height
	label.set_meta("painted", true)
	site.root.add_child(label)

static func _stairs(site, label: String, bottom: Vector3, top: Vector3, width: float) -> void:
	Builder.add_stairs(site.root, label, bottom, top, width, _m(Color("5a5e60"), 0.55, 0.5))
	site.stairs.append({"entry": bottom, "landing": top})

# ---------------------------------------------------------------- the viaduct

static func viaduct(site) -> void:
	var deck := _m(Color("55585a"))
	var conc := _m(Color("6c6a66"))
	var iron := _m(Color("3c4245"), 0.6, 0.45)
	var rust := _m(Color("6e4a34"), 0.35, 0.75)
	var paint := _m(Color("d6b24a"), 0.0, 0.8)
	var lamp := _m(Color(1.0, 0.72, 0.38), 0.0, 0.4, 2.0)
	var z0 := DECK_Z - 7.0
	var z1 := DECK_Z + 7.0
	_box(site, -DECK_HALF, DECK_HALF, DECK_Y - 1.0, DECK_Y, z0, z1, deck)
	# The ramps, up from the boulevard at both ends.
	for s in [-1.0, 1.0]:
		var entry := Vector3(s * 144.0, 0, DECK_Z)
		var landing := Vector3(s * DECK_HALF, DECK_Y, DECK_Z)
		Builder.add_ramp_x(site.root, "ViaductRamp%d" % int(s + 1), entry, landing, 12.0, deck)
		site.ramps.append({"entry": entry, "landing": landing})
		var angle := atan((landing.y - entry.y) / (landing.x - entry.x))
		var mid := (entry + landing) * 0.5
		var length := Vector2(34.0, DECK_Y).length()
		for z in [DECK_Z - 6.2, DECK_Z + 6.2]:
			_n += 1
			Builder.add_box(site.root, "RampWall%d" % _n, Vector3(mid.x, mid.y + 0.45, z), Vector3(length, 0.9, 0.4), conc, Vector3(0, 0, angle))
		# Piers under the ramp's high half.
		for x in [116.0, 126.0]:
			var h: float = DECK_Y * (144.0 - x) / 34.0 - 0.7
			for z in [DECK_Z - 4.6, DECK_Z + 4.6]:
				_box(site, s * x - 0.6, s * x + 0.6, 0, h, z - 0.6, z + 0.6, conc)
	# Parapets, with gaps where the stairs come up and go on to the roofs.
	for run in [[-DECK_HALF, 44.0], [48.0, DECK_HALF]]:
		for gap in [[run[0], minf(run[1], -5.5)], [maxf(run[0], -2.5), run[1]]]:
			if gap[1] > gap[0]:
				_box(site, gap[0], gap[1], DECK_Y, DECK_Y + 1.1, z0, z0 + 0.4, conc)
				_trim(site, gap[0], gap[1], DECK_Y + 1.1, DECK_Y + 1.18, z0 - 0.05, z0 + 0.45, rust)
	_box(site, -DECK_HALF, DECK_HALF, DECK_Y, DECK_Y + 1.1, z1 - 0.4, z1, conc)
	_trim(site, -DECK_HALF, DECK_HALF, DECK_Y + 1.1, DECK_Y + 1.18, z1 - 0.45, z1 + 0.05, rust)
	# Lane paint, expansion joints and drain gullies.
	var x := -106.0
	while x < 106.0:
		_trim(site, x, x + 3.0, DECK_Y, DECK_Y + 0.02, DECK_Z - 0.1, DECK_Z + 0.1, paint)
		x += 7.0
	for column: float in COLUMNS:
		_trim(site, column - 0.18, column + 0.18, DECK_Y, DECK_Y + 0.025, z0 + 0.4, z1 - 0.4, iron)
		_trim(site, column - 0.3, column + 0.3, DECK_Y - 1.0, DECK_Y + 0.01, z0 - 0.03, z1 + 0.03, iron)
		# The column, its crosshead, a drainpipe down the face and a painted bay number.
		_box(site, column - 0.9, column + 0.9, 0, 7.8, DECK_Z - 2.9, DECK_Z - 1.1, conc)
		_box(site, column - 1.2, column + 1.2, 7.8, 9.0, DECK_Z - 6.4, DECK_Z + 6.4, conc)
		_trim(site, column + 0.9, column + 1.08, 0, 7.8, DECK_Z - 2.2, DECK_Z - 2.0, rust)
		_trim(site, column - 0.91, column + 0.91, 0.0, 1.0, DECK_Z - 2.91, DECK_Z - 1.09, paint)
		for rung in 18:
			_trim(site, column - 0.95, column - 0.9, 1.2 + rung * 0.36, 1.26 + rung * 0.36, DECK_Z - 2.3, DECK_Z - 1.7, iron)
		_say(site, "BAY %d" % (COLUMNS.find(column) + 1), Vector3(column, 2.4, DECK_Z - 1.05), 0.0, 0.6, Color("e8d9a8"))
	# Girders, pipe runs and a cable tray along the underside.
	for z in [z0 + 1.0, DECK_Z - 2.5, DECK_Z + 2.5, z1 - 1.0]:
		_trim(site, -DECK_HALF, DECK_HALF, DECK_Y - 1.5, DECK_Y - 1.0, z - 0.2, z + 0.2, iron)
	for pipe in [[z1 - 2.0, 8.3, rust], [z1 - 2.5, 8.3, iron], [z0 + 2.2, 8.5, rust]]:
		_can(site, Vector3(0, pipe[1], pipe[0]), 0.18, DECK_HALF * 2.0, pipe[2], Vector3(0, 0, PI * 0.5))
	# Lamps under the deck and over it.
	var k := 0
	x = -100.0
	while x <= 100.0:
		_trim(site, x - 1.0, x + 1.0, 8.6, 8.75, DECK_Z + 3.0, DECK_Z + 3.35, lamp)
		if k % 2 == 0:
			Builder.add_arena_fill(site.root, Vector3(x, 7.5, DECK_Z + 1.0), Color(1.0, 0.66, 0.34), 14.0)
		_trim(site, x + 6.0, x + 6.2, DECK_Y, DECK_Y + 5.0, z1 - 0.3, z1 - 0.1, iron)
		_trim(site, x + 6.0, x + 6.2, DECK_Y + 4.9, DECK_Y + 5.05, z1 - 1.8, z1 - 0.1, iron)
		_trim(site, x + 5.85, x + 6.35, DECK_Y + 4.75, DECK_Y + 4.9, z1 - 1.9, z1 - 1.4, lamp)
		x += 16.0
		k += 1
	# Sign gantries across the carriageway.
	for gantry in [[-72.0, "NORTH POOL  /  DEPOT"], [72.0, "EAST WORKS  /  CANTEEN"]]:
		var gx: float = gantry[0]
		for z in [z0 + 0.2, z1 - 0.2]:
			_trim(site, gx - 0.15, gx + 0.15, DECK_Y, DECK_Y + 6.0, z - 0.15, z + 0.15, iron)
		_trim(site, gx - 0.2, gx + 0.2, DECK_Y + 4.4, DECK_Y + 6.0, z0, z1, _m(Color("1f4038"), 0.2, 0.7))
		for s in [-1.0, 1.0]:
			_say(site, gantry[1], Vector3(gx + s * 0.23, DECK_Y + 5.2, DECK_Z), s * PI * 0.5, 0.8, Color("e8efe6"))
	# Up from the street on the north side, and on from the deck to the north roofs.
	_stairs(site, "ViaductStairs", Vector3(20, 0, -67), Vector3(44, DECK_Y, -67), 3.0)
	_box(site, 44, 48, DECK_Y - 0.3, DECK_Y, -68.5, -65.0, conc)
	_box(site, 47.6, 48.0, 0, DECK_Y - 0.3, -68.4, -68.0, iron)
	_stairs(site, "ViaductRoofStairs", Vector3(-4, DECK_Y, -65), Vector3(-4, 14.0, -76), 3.0)
	site.node("via_foot", Vector3(19, 0.2, -67))
	site.node("via_top", Vector3(46, DECK_Y + 0.2, -66.5))
	site.node("via_deck", Vector3(46, DECK_Y + 0.2, DECK_Z))
	site.node("via_mid", Vector3(-4, DECK_Y + 0.2, DECK_Z))
	site.node("via_north", Vector3(-4, DECK_Y + 0.2, -64.5))
	site.node("roof_north", Vector3(-4, 14.2, -78))
	site.chain(["off_n", "via_foot", "via_top", "via_deck", "via_mid", "via_north", "roof_north"])
	# Vehicles: up one end, along, down the other.
	for p in [["vw_foot", -150.0, 0.3], ["vw_top", -108.0, DECK_Y + 0.3], ["vw_mid", 0.0, DECK_Y + 0.3], ["ve_top", 108.0, DECK_Y + 0.3], ["ve_foot", 150.0, 0.3]]:
		site.vnode(p[0], Vector3(p[1], p[2], DECK_Z))
	site.vchain(["w_dep", "vw_foot", "vw_top", "vw_mid", "ve_top", "ve_foot", "e_dep"])

# Workshops, lock-ups and food stalls backed against the north edge under the deck.
static func under_viaduct(site) -> void:
	var kinds := ["TYRES + WELDING", "STORAGE 14", "HOT NOODLES", "RADIO REPAIR", "SCOOTER PARTS", "LOCKSMITH", "PHONES", "STORAGE 9"]
	var metal := _m(Color("5c6b66"), 0.45, 0.6)
	var rust := _m(Color("76513a"), 0.35, 0.75)
	var wood := _m(Color("654631"))
	var dark := _m(Color("17191a"))
	var crowd = site.root.get_node("LowlineCivilians")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var i := 0
	for x0 in [-104.0, -90.0, -78.0, -64.0, -52.0, 45.0, 52.0, 68.0, 78.0, 94.0]:
		var x1: float = x0 + 8.0
		var wall := metal if i % 3 else rust
		_box(site, x0, x1, 0, 3.2, -67.0, -66.6, wall)
		_box(site, x0, x0 + 0.2, 0, 3.2, -66.6, -63.6, wall)
		_box(site, x1 - 0.2, x1, 0, 3.2, -66.6, -63.6, wall)
		_trim(site, x0 - 0.3, x1 + 0.3, 3.2, 3.35, -67.2, -62.4, rust, Vector3(0.07, 0, 0))
		_trim(site, x0 + 0.5, x1 - 0.5, 2.55, 3.05, -63.55, -63.45, dark)
		_say(site, kinds[i % kinds.size()], Vector3((x0 + x1) * 0.5, 2.8, -63.4), 0.0, 0.42, Color("ffc46b") if i % 2 else Color("8fe0d0"))
		_box(site, x0 + 0.8, x0 + 4.4, 0, 1.0, -64.4, -63.8, wood)
		for j in 3:
			_trim(site, x0 + 0.4, x1 - 0.4, 1.3 + j * 0.55, 1.36 + j * 0.55, -66.6, -66.1, wood)
			for n in 8:
				if rng.randf() < 0.75:
					var bx: float = x0 + 0.7 + n * 0.85
					_trim(site, bx, bx + rng.randf_range(0.3, 0.6), 1.36 + j * 0.55, 1.36 + j * 0.55 + rng.randf_range(0.15, 0.4), -66.55, -66.15, _m(CLOTH[rng.randi() % CLOTH.size()]))
		_trim(site, x0 + 3.6, x0 + 4.4, 2.9, 2.98, -65.2, -64.8, _m(Color(1.0, 0.76, 0.45), 0.0, 0.4, 2.0))
		for n in 3:
			_can(site, Vector3(x1 - 1.0 - n * 0.75, 0.5, -63.4 - (n % 2) * 0.5), 0.32, 1.0, rust if n % 2 else metal)
		if i % 2 == 0:
			crowd.add("work" if i % 4 == 0 else "idle", Life._look(rng, i % 3 == 0, false), Vector3(x0 + 2.6, 0, -65.2), PI)
		i += 1
	Builder.add_arena_fill(site.root, Vector3(-78, 2.8, -64), Color(1.0, 0.7, 0.4), 12.0)
	Builder.add_arena_fill(site.root, Vector3(74, 2.8, -64), Color(1.0, 0.7, 0.4), 12.0)

# ---------------------------------------------------------------- roofs and stairs

static func roof_links(site) -> void:
	var deck := _m(Color("5d5a55"))
	var iron := _m(Color("3c4245"), 0.6, 0.45)
	var rust := _m(Color("6e4a34"), 0.35, 0.75)
	for b: Array in BRIDGES:
		var along_x: bool = b[1] - b[0] > b[3] - b[2] and absf(b[3] - b[2]) < 3.5 and (b[1] - b[0]) >= 4.0
		_box(site, b[0], b[1], 13.6, 14.0, b[2], b[3], deck)
		for s in 2:
			if along_x:
				var z: float = b[2] + 0.05 if s == 0 else b[3] - 0.15
				_box(site, b[0], b[1], 14.9, 15.0, z, z + 0.1, rust)
				var x: float = b[0]
				while x <= b[1]:
					_trim(site, x - 0.04, x + 0.04, 14.0, 14.9, z, z + 0.1, iron)
					x += 1.6
				_trim(site, b[0], b[1], 13.2, 13.6, z, z + 0.1, iron)
			else:
				var x2: float = b[0] + 0.05 if s == 0 else b[1] - 0.15
				_box(site, x2, x2 + 0.1, 14.9, 15.0, b[2], b[3], rust)
				var z2: float = b[2]
				while z2 <= b[3]:
					_trim(site, x2, x2 + 0.1, 14.0, 14.9, z2 - 0.04, z2 + 0.04, iron)
					z2 += 1.6
				_trim(site, x2, x2 + 0.1, 13.2, 13.6, b[2], b[3], iron)
	# The long western bridge stands on two posts.
	for z in [20.0, 30.0]:
		_box(site, -120.25, -119.75, 0, 13.6, z - 0.25, z + 0.25, iron)
	var n := 0
	for s: Array in SWITCHBACKS:
		_switchback(site, s[0], s[1], n)
		n += 1

# Three flights of 11 m, side by side in turn, from the street to a 14 m roof.
static func _switchback(site, x: float, face: float, n: int) -> void:
	var deck := _m(Color("5d5a55"))
	var iron := _m(Color("3c4245"), 0.6, 0.45)
	var h := 14.0 / 3.0
	var za := face + 2.6
	var zb := face + 5.1
	_stairs(site, "Switch%dA" % n, Vector3(x, 0, za), Vector3(x + 11, h, za), 2.4)
	_box(site, x + 11, x + 13.4, h - 0.3, h, za - 1.2, zb + 1.2, deck)
	_stairs(site, "Switch%dB" % n, Vector3(x + 11, h, zb), Vector3(x, h * 2, zb), 2.4)
	_box(site, x - 2.4, x, h * 2 - 0.3, h * 2, za - 1.2, zb + 1.2, deck)
	_stairs(site, "Switch%dC" % n, Vector3(x, h * 2, za), Vector3(x + 11, 14.0, za), 2.4)
	_box(site, x + 11, x + 13.4, 13.7, 14.0, face, za + 1.2, deck)
	for post in [[x + 13.1, zb + 0.9, h - 0.3], [x - 2.1, zb + 0.9, h * 2 - 0.3], [x + 13.1, za + 0.9, 13.7]]:
		_box(site, post[0] - 0.12, post[0] + 0.12, 0, post[2], post[1] - 0.12, post[1] + 0.12, iron)
	# Guard rails on the outer edges of the landings.
	_trim(site, x + 11, x + 13.4, h + 0.95, h + 1.05, zb + 1.1, zb + 1.2, iron)
	_trim(site, x - 2.4, x, h * 2 + 0.95, h * 2 + 1.05, zb + 1.1, zb + 1.2, iron)
	_trim(site, x + 11, x + 13.4, 14.95, 15.05, za + 1.1, za + 1.2, iron)

# ---------------------------------------------------------------- fronts and rooms

# Doors, shutters, barred windows, awnings, meters, pipes and posters on the three faces the shopfronts
# leave bare.
static func ground_fronts(site, kit, blocks: Array) -> void:
	var iron := _m(Color("3c4245"), 0.6, 0.45)
	var shutter := [_m(Color("5d6d70"), 0.4, 0.6), _m(Color("75604a"), 0.3, 0.7), _m(Color("46584a"), 0.3, 0.7)]
	var glass := _m(Color("141b20"), 0.4, 0.2)
	var warm := _m(Color(1.0, 0.72, 0.42), 0.0, 0.4, 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33117
	var tags := ["RENT DUE", "NO DUMPING", "WATER OFF FRI", "KEEP CLEAR", "LOWLINE HOLDS", "WE LIVE HERE", "ROOMS", "CASH ONLY"]
	for i in range(1, blocks.size()):
		if i == 16:
			continue
		var b: Array = blocks[i]
		# [start, right, outward, length]
		var faces := [
			[Vector3(b[1], 0, b[2]), Vector3(-1, 0, 0), Vector3(0, 0, -1), b[1] - b[0]],
			[Vector3(b[1], 0, b[3]), Vector3(0, 0, -1), Vector3(1, 0, 0), b[3] - b[2]],
			[Vector3(b[0], 0, b[2]), Vector3(0, 0, 1), Vector3(-1, 0, 0), b[3] - b[2]],
		]
		for f: Array in faces:
			var origin: Vector3 = f[0]
			var right: Vector3 = f[1]
			var out: Vector3 = f[2]
			var basis := Basis(right, Vector3.UP, out)
			var put := func(u: float, y: float, d: float, size: Vector3, mat: StandardMaterial3D, tilt := 0.0) -> void:
				_n += 1
				var piece := Builder.add_detail(site.root, "Front%d" % _n, origin + right * u + Vector3.UP * y + out * d, size, mat)
				piece.basis = basis * Basis(Vector3.RIGHT, tilt)
			var u := 2.4
			while u < f[3] - 2.4:
				var roll := rng.randf()
				if roll < 0.28:
					var mat: StandardMaterial3D = shutter[rng.randi() % 3]
					put.call(u, 1.45, 0.06, Vector3(3.2, 2.9, 0.1), mat)
					for s in 8:
						put.call(u, 0.3 + s * 0.34, 0.13, Vector3(3.2, 0.05, 0.05), iron)
					put.call(u, 3.05, 0.2, Vector3(3.4, 0.34, 0.36), iron)
				elif roll < 0.48:
					kit.put("Door_2", Transform3D(basis, origin + right * (u + 0.5) + out * 0.14), -1)
					put.call(u, 2.5, 0.45, Vector3(1.9, 0.08, 0.9), shutter[rng.randi() % 3], 0.22)
					put.call(u + 0.95, 2.1, 0.1, Vector3(0.14, 0.2, 0.14), warm)
				elif roll < 0.72:
					put.call(u, 1.9, 0.04, Vector3(2.2, 1.3, 0.08), warm if rng.randf() < 0.3 else glass)
					for bar in 9:
						put.call(u - 1.0 + bar * 0.25, 1.9, 0.16, Vector3(0.04, 1.4, 0.04), iron)
					put.call(u, 1.17, 0.16, Vector3(2.4, 0.08, 0.28), iron)
				elif roll < 0.86:
					for k in 4:
						put.call(u - 0.6 + k * 0.4, 1.4, 0.12, Vector3(0.3, 0.45, 0.2), shutter[k % 3])
						put.call(u - 0.6 + k * 0.4, 2.9, 0.08, Vector3(0.06, 2.7, 0.06), iron)
				else:
					for k in 3:
						put.call(u - 0.8 + k * 0.75, 1.6 + rng.randf_range(-0.3, 0.3), 0.03 + k * 0.005, Vector3(0.65, 0.9, 0.02), _m(CLOTH[rng.randi() % CLOTH.size()]))
					if rng.randf() < 0.6:
						_say(site, tags[rng.randi() % tags.size()], origin + right * u + Vector3.UP * 2.8 + out * 0.06, atan2(out.x, out.z), 0.42, CLOTH[rng.randi() % 4].lightened(0.45))
				u += 4.6
			# A conduit and a water pipe running the length of the wall, above the doors.
			put.call(f[3] * 0.5, 3.75, 0.12, Vector3(f[3] - 0.4, 0.07, 0.07), iron)
			put.call(f[3] * 0.5, 4.1, 0.16, Vector3(f[3] - 0.4, 0.14, 0.14), shutter[1])

# Each ground floor is a corridor from the south door with separate rooms off it; a narrow block is one
# room. Furniture keeps to the north wall and the far side, leaving the doorway clear.
static func interiors(site, blocks: Array) -> void:
	var wood := _m(Color("654631"))
	var metal := _m(Color("7d868a"), 0.55, 0.45)
	var dark := _m(Color("1b1e20"), 0.3, 0.6)
	var white := _m(Color("b9b8ae"))
	var bulb := _m(Color(1.0, 0.78, 0.5), 0.0, 0.4, 2.0)
	var glass := _m(Color("22343a"), 0.5, 0.15)
	var wall := _m(Color("625c50"))
	var dado := _m(Color("46655c"))
	var floors := [_m(Color("6b5844")), _m(Color("56605f")), _m(Color("74706a")), _m(Color("704a3c"))]
	var crowd = site.root.get_node("LowlineCivilians")
	var rng := RandomNumberGenerator.new()
	rng.seed = 60606
	var kinds := ["shop", "kitchen", "laundry", "flats", "repair", "hall"]
	var names := {"shop": "CORNER STORE", "repair": "MENDING SHOP", "laundry": "WASH HOUSE", "kitchen": "SHARED KITCHEN", "flats": "ROOMS TO LET", "hall": "RESIDENTS' HALL"}
	var cells: Array = []
	var indoors: Array = []
	# The art pass nearly puts out the baked street light inside these.
	for b: Array in blocks:
		indoors.append(Rect2(b[0], b[2], b[1] - b[0], b[3] - b[2]))
	site.root.set_meta("indoors", indoors)
	for i in range(1, blocks.size()):
		if i == 16:
			continue
		var b: Array = blocks[i]
		var x0: float = b[0] + 0.6
		var x1: float = b[1] - 0.6
		var z0: float = b[2] + 0.6
		var z1: float = b[3] - 0.6
		var cx: float = (b[0] + b[1]) * 0.5
		_say(site, ["ASHGROVE HOUSE", "TANNER'S COURT", "BLOCK 9", "NORTHGATE", "CANNERY ROW", "SUMP LANE"][i % 6], Vector3(cx, 3.82, b[3] + 0.34), 0.0, 0.46, Color("ffd9a0"))
		var x := x0 + 3.0
		while x < x1 - 2.0:
			_trim(site, x - 0.06, x + 0.06, 4.2, 4.32, z0, z1, dark)
			x += 7.0
		if x1 - x0 < 12.0:
			cells.append([x0, x1, z0, z1])
			continue
		var rows := clampi(int((z1 - z0) / 9.0), 1, 4)
		var depth := (z1 - z0) / rows
		for side in [-1.0, 1.0]:
			var at: float = cx + side * 2.4
			var openings: Array = []
			for r in rows:
				var mid := z0 + depth * (r + 0.5)
				openings.append({"lo": mid - 1.2, "hi": mid + 1.2, "top": 3.0})
			Builder.add_wall(site.root, "Corridor", "x", at - 0.15, at + 0.15, z0, z1, 0.0, 4.4, openings, wall)
			var far: float = x0 if side < 0.0 else x1
			for r in rows:
				cells.append([minf(at + side * 0.15, far), maxf(at + side * 0.15, far), z0 + depth * r, z0 + depth * (r + 1)])
				if r > 0:
					var zc := z0 + depth * r
					_box(site, minf(at, far), maxf(at, far), 0.0, 4.4, zc - 0.15, zc + 0.15, wall)
					_trim(site, minf(at, far), maxf(at, far), 0.0, 1.1, zc + 0.15, zc + 0.18, dado)
			# Painted dado, a meter cupboard and a notice along the corridor.
			var face: float = at - side * 0.18
			for r in rows:
				var mid2 := z0 + depth * (r + 0.5)
				_trim(site, face - 0.02, face + 0.02, 0.0, 1.1, z0 + depth * r, mid2 - 1.2, dado)
				_trim(site, face - 0.02, face + 0.02, 0.0, 1.1, mid2 + 1.2, z0 + depth * (r + 1), dado)
				_trim(site, face - 0.06, face + 0.06, 1.3, 2.1, mid2 + 1.8, mid2 + 2.5, metal if r % 2 == 0 else white)
		var zl := z0 + 4.0
		while zl < z1:
			_trim(site, cx - 0.6, cx + 0.6, 4.3, 4.38, zl - 0.12, zl + 0.12, bulb)
			zl += 9.0
		Builder.add_arena_fill(site.root, Vector3(cx, 3.6, z1 - 5.0), Color(1.0, 0.74, 0.46), 9.0)
	var n := 0
	for cell: Array in cells:
		var x0: float = cell[0]
		var x1: float = cell[1]
		var z0: float = cell[2] + 0.15
		var z1: float = cell[3] - 0.15
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		var kind: String = kinds[n % kinds.size()]
		n += 1
		_say(site, names[kind], Vector3(cx, 3.55, z0 + 0.04), 0.0, 0.42, Color("e6dcc6"))
		_trim(site, x0, x1, 0.0, 0.015, z0, z1, floors[n % floors.size()])
		_trim(site, x0, x1, 0.0, 1.1, z0, z0 + 0.04, dado)
		_trim(site, cx - 0.8, cx + 0.8, 4.3, 4.38, cz - 0.12, cz + 0.12, bulb)
		Builder.add_arena_fill(site.root, Vector3(cx, 3.5, cz), Color(1.0, 0.72, 0.44), 5.5)
		match kind:
			"shop":
				# Aisles of shelving and a counter by the door.
				for off in [-0.3, -0.15, 0.15, 0.3]:
					var sx: float = cx + (x1 - x0) * off
					var lo := z0 + 2.2
					var hi := z1 - 2.4
					if hi - lo < 2.0 or x1 - x0 < 7.0:
						continue
					_box(site, sx - 0.35, sx + 0.35, 0, 0.35, lo, hi, dark)
					_box(site, sx - 0.05, sx + 0.05, 0.35, 2.1, lo, hi, metal)
					for level in 3:
						_trim(site, sx - 0.4, sx + 0.4, 0.75 + level * 0.55, 0.8 + level * 0.55, lo, hi, metal)
						var z := lo + 0.2
						while z < hi - 0.3:
							_trim(site, sx - 0.34, sx + 0.34, 0.8 + level * 0.55, 0.8 + level * 0.55 + rng.randf_range(0.2, 0.42), z, z + 0.28, _m(CLOTH[rng.randi() % CLOTH.size()]))
							z += rng.randf_range(0.4, 0.75)
				_box(site, cx - 1.5, cx + 1.5, 0, 1.05, z1 - 1.9, z1 - 1.2, wood)
				_trim(site, cx - 1.1, cx - 0.5, 1.05, 1.45, z1 - 1.7, z1 - 1.3, dark)
				for f in (3 if z1 - z0 > 7.5 else 1):
					_box(site, x0 + 0.1, x0 + 0.9, 0, 2.2, z0 + 3.0 + f * 1.3, z0 + 4.1 + f * 1.3, white)
					_trim(site, x0 + 0.9, x0 + 0.93, 0.3, 2.0, z0 + 3.1 + f * 1.3, z0 + 4.0 + f * 1.3, glass)
				crowd.add("work", Life._look(rng, rng.randf() < 0.5, false), Vector3(cx + 0.6, 0, z1 - 0.7), PI)
			"repair":
				for k in 3:
					var bx: float = x0 + 2.0 + k * 4.0
					if bx + 2.6 > x1:
						break
					_box(site, bx, bx + 2.6, 0, 0.95, z0 + 0.1, z0 + 1.1, wood)
					_trim(site, bx, bx + 2.6, 1.4, 2.8, z0 + 0.02, z0 + 0.08, dark)
					for t in 9:
						var tx: float = bx + 0.2 + t * 0.26
						_trim(site, tx, tx + 0.08, 1.7 + (t % 3) * 0.15, 2.4 + (t % 2) * 0.2, z0 + 0.08, z0 + 0.14, metal)
				for s in 2:
					for t in 3:
						_can(site, Vector3(x1 - 1.0, 0.18 + t * 0.32, z0 + 2.5 + s * 1.2), 0.5, 0.28, dark)
				# A stripped runabout up on stands.
				var carx: float = cx
				var carz: float = cz + 0.8
				_box(site, carx - 1.1, carx + 1.1, 0.55, 1.15, carz - 2.0, carz + 2.0, _m(Color("8a4a32"), 0.5, 0.5))
				_trim(site, carx - 0.95, carx + 0.95, 1.15, 1.65, carz - 0.6, carz + 1.2, glass)
				for s in [-1.0, 1.0]:
					_box(site, carx + s * 0.8 - 0.15, carx + s * 0.8 + 0.15, 0, 0.55, carz - 1.5, carz - 1.1, metal)
					_box(site, carx + s * 0.8 - 0.15, carx + s * 0.8 + 0.15, 0, 0.55, carz + 1.1, carz + 1.5, metal)
				crowd.add("work", Life._look(rng, false, false), Vector3(carx - 2.0, 0, carz), PI * 0.5)
			"laundry":
				var m := 0
				var wx := x0 + 1.0
				while wx < x1 - 2.0:
					_box(site, wx, wx + 1.1, 0, 1.25, z0 + 0.1, z0 + 1.1, white)
					_can(site, Vector3(wx + 0.55, 0.65, z0 + 1.12), 0.34, 0.06, glass if m % 3 else bulb, Vector3(PI * 0.5, 0, 0))
					_trim(site, wx + 0.1, wx + 1.0, 1.0, 1.18, z0 + 1.1, z0 + 1.13, dark)
					wx += 1.4
					m += 1
				_box(site, cx - 1.7, cx + 1.7, 0, 0.9, cz - 0.6, cz + 0.6, wood)
				for line in 3:
					var lz: float = z0 + 2.4 + line * 1.5
					_trim(site, x0, x1, 2.75, 2.78, lz, lz + 0.03, dark)
					var cl := x0 + 0.6
					while cl < x1 - 0.8:
						if rng.randf() < 0.7:
							_trim(site, cl, cl + 0.6, 2.75 - rng.randf_range(0.5, 0.95), 2.75, lz, lz + 0.025, _m(CLOTH[rng.randi() % CLOTH.size()]))
						cl += 0.75
				crowd.add("work", Life._look(rng, true, false), Vector3(x0 + 3.0, 0, z0 + 1.9), PI)
			"kitchen":
				var rx := x0 + 0.5
				while rx < x1 - 1.4:
					_box(site, rx, rx + 1.3, 0, 0.95, z0 + 0.1, z0 + 1.0, metal)
					_can(site, Vector3(rx + 0.4, 1.1, z0 + 0.5), 0.24, 0.3, dark)
					_can(site, Vector3(rx + 0.95, 1.02, z0 + 0.6), 0.2, 0.12, dark)
					_trim(site, rx + 0.1, rx + 1.2, 2.2, 2.9, z0 + 0.02, z0 + 0.6, wood)
					rx += 1.5
				for t in (2 if z1 - z0 > 9.0 else 1):
					var tz: float = cz + t * 2.6
					var tx: float = cx
					_box(site, tx - 2.0, tx + 2.0, 0.72, 0.84, tz - 0.6, tz + 0.6, wood)
					for leg in [-1.8, 1.8]:
						_box(site, tx + leg - 0.1, tx + leg + 0.1, 0, 0.72, tz - 0.5, tz + 0.5, wood)
					for s in [-1.15, 1.15]:
						_box(site, tx - 1.8, tx + 1.8, 0, 0.45, tz + s - 0.2, tz + s + 0.2, wood)
					for bowl in 4:
						_can(site, Vector3(tx - 1.5 + bowl * 1.0, 0.9, tz + (0.25 if bowl % 2 else -0.25)), 0.18, 0.12, white)
					crowd.sit(Life._look(rng, rng.randf() < 0.5, false), Vector3(tx - 1.0 + t, 0.45, tz + 1.15), PI, false, 0.45)
				crowd.add("work", Life._look(rng, true, false), Vector3(x0 + 2.0, 0, z0 + 1.8), PI)
			"flats":
				# Curtained cubicles along the back wall, one bed and one shelf each.
				var fx := x0 + 0.1
				var k := 0
				while fx + 3.4 < x1:
					_box(site, fx, fx + 0.15, 0, 2.6, z0, z0 + 3.4, wood)
					_box(site, fx + 0.4, fx + 1.6, 0, 0.55, z0 + 0.2, z0 + 2.4, wood)
					_trim(site, fx + 0.45, fx + 1.55, 0.55, 0.72, z0 + 0.25, z0 + 2.35, _m(CLOTH[k % CLOTH.size()]))
					_trim(site, fx + 0.55, fx + 1.45, 0.72, 0.85, z0 + 0.3, z0 + 0.75, white)
					_trim(site, fx + 2.0, fx + 3.2, 1.5, 1.56, z0, z0 + 0.45, wood)
					_trim(site, fx + 2.3, fx + 2.8, 1.56, 2.0, z0 + 0.05, z0 + 0.35, dark if k % 3 else glass)
					_trim(site, fx + 0.15, fx + 3.4, 2.55, 2.6, z0 + 3.35, z0 + 3.4, metal)
					_trim(site, fx + 0.15, fx + 1.1 + (k % 3) * 0.6, 0.15, 2.55, z0 + 3.36, z0 + 3.39, _m(CLOTH[(k + 2) % CLOTH.size()]))
					if k % 3 == 1:
						crowd.add("idle", Life._look(rng, k % 2 == 0, false), Vector3(fx + 2.5, 0, z0 + 1.8), 0)
					fx += 3.5
					k += 1
			"hall":
				_box(site, cx - 2.2, cx + 2.2, 0, 0.35, z0, z0 + 1.4, wood)
				_trim(site, cx - 1.6, cx + 1.6, 1.4, 3.2, z0 + 0.1, z0 + 0.2, dark)
				_trim(site, cx - 1.4, cx + 1.4, 1.55, 3.05, z0 + 0.2, z0 + 0.22, _m(Color("5a7f96"), 0.0, 0.4, 0.7))
				for row in 4:
					for seat in 6:
						var sx: float = cx + (seat - 2.5) * 1.1
						var sz: float = z0 + 3.0 + row * 1.5
						if sx < x0 + 1.0 or sx > x1 - 1.0 or sz > z1 - 1.2 or rng.randf() < 0.12:
							continue
						_box(site, sx - 0.3, sx + 0.3, 0.4, 0.5, sz - 0.3, sz + 0.3, _m(CLOTH[(row + 1) % CLOTH.size()]))
						_trim(site, sx - 0.3, sx + 0.3, 0.5, 1.1, sz + 0.24, sz + 0.3, metal)
				_trim(site, x0 + 0.02, x0 + 0.08, 1.0, 2.8, z0 + 2.0, z0 + 7.0, wood)
				for k in 12:
					var pz: float = z0 + 2.2 + (k % 6) * 0.78
					_trim(site, x0 + 0.08, x0 + 0.1, 1.15 + (k / 6) * 0.8, 1.7 + (k / 6) * 0.8, pz, pz + 0.5, white if k % 3 else _m(CLOTH[k % 4]))
				crowd.add("idle", Life._look(rng, true, false), Vector3(x0 + 1.0, 0, z0 + 4.0), PI * 0.5)

# ---------------------------------------------------------------- the covered market

static func market_cover(site) -> void:
	var rust := _m(Color("7a5138"), 0.4, 0.7)
	var tin := _m(Color("5d696c"), 0.55, 0.5)
	var iron := _m(Color("3c4245"), 0.6, 0.45)
	var cable := _m(Color("101112"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1901
	# Patched sheeting over the lanes, gaps left between runs.
	var z := 3.0
	while z < 47.0:
		var x := -70.0
		while x < -33.0:
			var w := rng.randf_range(3.0, 6.5)
			if rng.randf() < 0.78:
				var y := rng.randf_range(5.15, 5.45)
				_trim(site, x, minf(x + w, -33.0), y, y + 0.08, z, z + rng.randf_range(2.4, 3.4), rust if rng.randf() < 0.4 else tin, Vector3(rng.randf_range(-0.07, 0.07), 0, 0))
			x += w + 0.15
		_trim(site, -70.2, -32.8, 5.0, 5.12, z - 0.06, z + 0.06, iron)
		for px in [-70.2, -32.8]:
			_trim(site, px - 0.1, px + 0.1, 0.0, 5.1, z - 0.1, z + 0.1, iron)
		z += 4.4
	# Loose cables looping between the two sides.
	for k in 9:
		var a := Vector3(-70.0, rng.randf_range(3.8, 5.0), rng.randf_range(3.0, 46.0))
		var b := Vector3(-33.0, rng.randf_range(3.8, 5.0), a.z + rng.randf_range(-6.0, 6.0))
		var sag := (a + b) * 0.5 - Vector3(0, rng.randf_range(0.3, 0.8), 0)
		for seg in [[a, sag], [sag, b]]:
			var d: Vector3 = seg[1] - seg[0]
			_n += 1
			var piece := Builder.add_detail(site.root, "Cable%d" % _n, (seg[0] + seg[1]) * 0.5, Vector3(d.length(), 0.02, 0.02), cable)
			var right := d.normalized()
			var back := right.cross(Vector3.UP).normalized()
			piece.basis = Basis(right, back.cross(right), back)
	for spot in [Vector3(-60, 4.4, 12), Vector3(-44, 4.4, 26), Vector3(-60, 4.4, 40)]:
		Builder.add_arena_fill(site.root, spot, Color(1.0, 0.62, 0.3), 12.0)
	var n := 0
	for x0 in [-82.0, -74.0, -66.0, -46.0, -38.0, -30.0]:
		_stall(site, Rect2(x0, 0.2, 6.0, 2.8), rng, n)
		if x0 < -70.0 or x0 > -44.0:
			_stall(site, Rect2(x0, 47.6, 6.0, 2.8), rng, n + 3)
		n += 1
	for c in [[-62.0, -57.0, 14.0, 18.0, 1.4], [-47.0, -42.0, 22.0, 26.0, 1.4], [-62.0, -57.0, 30.0, 34.0, 1.4], [-47.0, -42.0, 38.0, 42.0, 1.4], [-60.0, -56.0, 4.0, 6.0, 2.0]]:
		for k in 5:
			var y: float = 0.1 + k * c[4] / 5.0
			_trim(site, c[0] - 0.03, c[1] + 0.03, y, y + 0.07, c[2] - 0.03, c[3] + 0.03, rust)
		for k in 6:
			var sx := rng.randf_range(c[0] + 0.5, c[1] - 0.5)
			var sz := rng.randf_range(c[2] + 0.4, c[3] - 0.4)
			_trim(site, sx - 0.45, sx + 0.45, c[4], c[4] + rng.randf_range(0.2, 0.55), sz - 0.35, sz + 0.35, _m(CLOTH[rng.randi() % CLOTH.size()]))
	_say(site, "LOWLINE NIGHT MARKET", Vector3(-51.5, 4.4, 47.6), 0.0, 0.9, Color("ffc46b"))

# ---------------------------------------------------------------- filling the open ground

# Everything already standing, and every way somebody or something walks or drives, as ground rectangles.
static func _claims(site) -> Array:
	var taken: Array = [
		Rect2(-86, 0, 72, 50), Rect2(34, 27, 40, 30), Rect2(92, 80, 60, 30), Rect2(-152, 80, 60, 30), Rect2(92, -110, 60, 30), Rect2(-152, -110, 60, 30),
		Rect2(-150, -72, 300, 28), Rect2(-44, -44, 88, 14), Rect2(-30, -82, 60, 12), Rect2(20, -71, 30, 7)]
	for s: Array in SWITCHBACKS:
		taken.append(Rect2(s[0] - 4.0, s[1], 19.0, 8.0))
	for body: StaticBody3D in site.root.find_children("*", "StaticBody3D", true, false):
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			var box := shape.shape as BoxShape3D
			if box == null:
				continue
			var t := body.transform * shape.transform
			var span := t * AABB(-box.size * 0.5, box.size)
			if span.end.y > 0.3 and span.position.y < 4.0:
				taken.append(Rect2(span.position.x, span.position.z, span.size.x, span.size.z))
	return taken

static func _ways(site) -> Array:
	var ways: Array = []
	for e: Array in site.edges:
		ways.append([site.nav[e[0]], site.nav[e[1]], 2.6])
	for e: Array in site.vedges:
		ways.append([site.vnodes[e[0]], site.vnodes[e[1]], 7.0])
	for f: Dictionary in site.stairs + site.ramps:
		ways.append([f.entry, f.landing, 4.0])
	return ways

static func _clear(rect: Rect2, taken: Array, ways: Array, points: Array) -> bool:
	for other: Rect2 in taken:
		if rect.grow(1.6).intersects(other):
			return false
	for p: Vector3 in points:
		if rect.grow(2.5).has_point(Vector2(p.x, p.z)):
			return false
	var centre := rect.get_center()
	for w: Array in ways:
		var a := Vector2(w[0].x, w[0].z)
		var b := Vector2(w[1].x, w[1].z)
		var reach: float = w[2]
		var grown := rect.grow(reach)
		var steps := int(a.distance_to(b) / 1.5) + 1
		var near := Geometry2D.get_closest_point_to_segment(centre, a, b)
		if near.distance_to(centre) > rect.size.length() * 0.5 + reach:
			continue
		for i in steps + 1:
			if grown.has_point(a.lerp(b, float(i) / steps)):
				return false
	return true

static func infill(site, kit, blocks: Array) -> void:
	var taken := _claims(site)
	for b: Array in blocks:
		taken.append(Rect2(b[0], b[2], b[1] - b[0], b[3] - b[2]))
	var ways := _ways(site)
	var points: Array = site.spawns.duplicate()
	for item in site.spots + site.pickups:
		points.append(item if item is Vector3 else item.pos)
	var rng := RandomNumberGenerator.new()
	rng.seed = 24601
	var placed := 0
	var z := -112.0
	while z < 112.0:
		var x := -146.0
		while x < 146.0:
			var w := float(rng.randi_range(2, 5) * 2)
			var d := rng.randf_range(4.0, 8.0)
			var at := Vector2(x + rng.randf_range(0.0, 2.0), z + rng.randf_range(0.0, 3.0))
			var rect := Rect2(at, Vector2(w, d))
			if _clear(rect, taken, ways, points) and absf(at.x + w * 0.5) < 146.0 and at.y + d < 116.0:
				var roll := rng.randf()
				if roll < 0.52:
					_hut(site, kit, rect, rng, placed)
				elif roll < 0.72:
					_stall(site, rect, rng, placed)
				elif roll < 0.86:
					_containers(site, rect, rng)
				else:
					_yard(site, rect, rng)
				taken.append(rect)
				placed += 1
				x += w + 1.6
			else:
				x += 2.0
		z += 7.5

static func _hut(site, kit, r: Rect2, rng: RandomNumberGenerator, n: int) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var style := rng.randi() % Kit.STYLES.size()
	var storeys := 2 if rng.randf() < 0.38 else 1
	var tall := storeys * 3.0
	var body := _m(Kit.STYLES[style].post.lightened(0.08))
	var tin := _m(Color("6b4a35") if rng.randf() < 0.5 else Color("556065"), 0.45, 0.6)
	_box(site, x0, x1, 0, tall, z0, z1, body)
	if storeys == 2:
		kit.shell(x0, x1, z0, z1, 3.0, 1, style)
		kit.wall(Vector3(x0, 0, z1), Vector3(x1, 0, z1), 1, style, false)
	else:
		kit.shell(x0, x1, z0, z1, 0.0, 1, style)
	_trim(site, x0 - 0.6, x1 + 0.6, tall + 0.3, tall + 0.42, z0 - 0.6, z1 + 0.9, tin, Vector3(rng.randf_range(0.04, 0.12), 0, 0))
	_trim(site, x0 - 0.2, x1 + 0.2, 2.6, 2.7, z1 + 0.3, z1 + 1.5, _m(CLOTH[n % CLOTH.size()]), Vector3(0.2, 0, 0))
	if rng.randf() < 0.5:
		_can(site, Vector3(x0 + 1.2, tall + 1.2, z0 + 1.2), 0.75, 1.4, _m(Color("7b7468"), 0.35, 0.65))
	else:
		_trim(site, x1 - 1.4, x1 - 0.4, tall + 0.3, tall + 1.0, z0 + 0.5, z0 + 1.5, _m(Color("8d9093"), 0.4, 0.5))
		_trim(site, x1 - 0.95, x1 - 0.85, tall + 0.3, tall + 2.6, z0 + 2.0, z0 + 2.1, _m(Color("2a2d2f"), 0.6, 0.4))

static func _stall(site, r: Rect2, rng: RandomNumberGenerator, n: int) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var wood := _m(Color("654631"))
	var iron := _m(Color("3c4245"), 0.6, 0.45)
	_box(site, x0, x1, 0, 2.6, z0, z0 + 0.3, wood)
	_box(site, x0 + 0.3, x1 - 0.3, 0, 1.05, z1 - 1.6, z1 - 0.8, wood)
	for x in [x0 + 0.1, x1 - 0.1]:
		_trim(site, x - 0.07, x + 0.07, 0, 2.7, z1 - 0.3, z1 - 0.16, iron)
	_trim(site, x0 - 0.3, x1 + 0.3, 2.65, 2.75, z0 - 0.2, z1 + 0.5, _m(CLOTH[n % CLOTH.size()]), Vector3(0.12, 0, 0))
	for k in int((x1 - x0 - 0.8) / 0.6):
		var bx: float = x0 + 0.5 + k * 0.6
		_trim(site, bx, bx + 0.45, 1.05, 1.05 + rng.randf_range(0.12, 0.35), z1 - 1.4, z1 - 1.0, _m(CLOTH[rng.randi() % CLOTH.size()]))
		_trim(site, bx, bx + 0.4, 1.5, 1.95, z0 + 0.3, z0 + 0.55, _m(CLOTH[rng.randi() % CLOTH.size()]))
	_trim(site, (x0 + x1) * 0.5 - 0.15, (x0 + x1) * 0.5 + 0.15, 2.25, 2.45, z1 - 1.0, z1 - 0.7, _m(Color(1.0, 0.7, 0.38), 0.0, 0.4, 2.2))
	for k in 3:
		_can(site, Vector3(x0 + 0.8 + k * 0.9, 0.22, z1 + 0.1), 0.22, 0.45, iron)

static func _containers(site, r: Rect2, rng: RandomNumberGenerator) -> void:
	var colours := [Color("8a4636"), Color("2f5a68"), Color("6c6a3a"), Color("5a5d63")]
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := z0 + minf(r.size.y, 2.8)
	var y := 0.0
	for level in (2 if rng.randf() < 0.45 else 1):
		var mat := _m(colours[rng.randi() % colours.size()], 0.45, 0.65)
		var rib := _m(Color("25282a"), 0.5, 0.6)
		var shift := rng.randf_range(-0.5, 0.5) * level
		_box(site, x0 + shift, x1 + shift, y, y + 2.6, z0, z1, mat)
		var x := x0 + shift + 0.3
		while x < x1 + shift - 0.2:
			_trim(site, x, x + 0.14, y + 0.15, y + 2.45, z1, z1 + 0.05, rib)
			_trim(site, x, x + 0.14, y + 0.15, y + 2.45, z0 - 0.05, z0, rib)
			x += 0.65
		y += 2.6
	for k in 4:
		var bx := rng.randf_range(x0, x1 - 1.0)
		_box(site, bx, bx + 0.9, 0, rng.randf_range(0.5, 1.1), z1 + 0.3, z1 + 1.2, _m(Color("8a6a42")))

static func _yard(site, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var iron := _m(Color("3c4245"), 0.6, 0.45)
	for x in [x0, x1]:
		_box(site, x - 0.08, x + 0.08, 0, 2.6, z0, z0 + 0.16, iron)
	_trim(site, x0, x1, 2.52, 2.56, z0, z0 + 0.04, iron)
	var x := x0 + 0.3
	while x < x1 - 0.7:
		if rng.randf() < 0.75:
			_trim(site, x, x + 0.6, 2.52 - rng.randf_range(0.6, 1.1), 2.52, z0, z0 + 0.03, _m(CLOTH[rng.randi() % CLOTH.size()]))
		x += 0.8
	# A discarded sofa, a table and somebody's fridge.
	_box(site, x0 + 0.2, x0 + 2.4, 0, 0.5, z1 - 1.1, z1 - 0.2, _m(CLOTH[rng.randi() % 3]))
	_box(site, x0 + 0.2, x0 + 2.4, 0.5, 1.05, z1 - 0.45, z1 - 0.2, _m(CLOTH[rng.randi() % 3]))
	_box(site, x1 - 1.1, x1 - 0.2, 0, 1.8, z1 - 1.0, z1 - 0.2, _m(Color("b9b8ae")))
	_can(site, Vector3((x0 + x1) * 0.5, 0.35, (z0 + z1) * 0.5), 0.5, 0.7, _m(Color("76513a"), 0.35, 0.75))

# ---------------------------------------------------------------- transit, watchfulness and noise

# Shelters on the inner pavement of the boulevard, buses standing in the depot and a fitting bay beside
# them, and cameras on the corners of the blocks.
static func street_works(site, blocks: Array) -> void:
	var iron := _m(Color("3c4245"), 0.6, 0.45)
	var roof := _m(Color("46655c"), 0.3, 0.6)
	var glass := _m(Color("22343a"), 0.5, 0.15)
	var bench := _m(Color("654631"))
	var lamp := _m(Color(1.0, 0.76, 0.45), 0.0, 0.4, 2.0)
	# [centre, which way the road lies, name]
	var stops := [[Vector3(-148.5, 0, -22), Vector3(-1, 0, 0), "1  WEST WORKS"], [Vector3(-148.5, 0, 38), Vector3(-1, 0, 0), "2  MARKET GATE"],
		[Vector3(148.5, 0, 24), Vector3(1, 0, 0), "3  EAST YARDS"], [Vector3(-58, 0, 115.5), Vector3(0, 0, 1), "4  TANNER'S"],
		[Vector3(62, 0, 115.5), Vector3(0, 0, 1), "5  COURT"], [Vector3(-60, 0, -115.5), Vector3(0, 0, -1), "6  CANTEEN"]]
	for s: Array in stops:
		var c: Vector3 = s[0]
		var out: Vector3 = s[1]
		var right := out.cross(Vector3.UP)
		var basis := Basis(right, Vector3.UP, out)
		var part := func(u: float, y: float, d: float, size: Vector3, mat: StandardMaterial3D, solid: bool) -> void:
			_n += 1
			var at: Vector3 = c + right * u + Vector3.UP * y + out * d
			var turned := Vector3(absf(right.x) * size.x + absf(out.x) * size.z, size.y, absf(right.z) * size.x + absf(out.z) * size.z)
			if solid:
				Builder.add_box(site.root, "Stop%d" % _n, at, turned, mat)
			else:
				Builder.add_detail(site.root, "Stop%d" % _n, at, turned, mat)
		part.call(0.0, 1.3, -0.9, Vector3(6.0, 2.6, 0.12), glass, true)
		part.call(0.0, 2.75, 0.0, Vector3(6.6, 0.14, 2.3), roof, false)
		for u in [-3.0, 3.0]:
			part.call(u, 1.35, 0.9, Vector3(0.12, 2.7, 0.12), iron, false)
		part.call(-0.8, 0.45, -0.55, Vector3(3.4, 0.12, 0.45), bench, true)
		part.call(2.2, 1.5, -0.8, Vector3(1.0, 1.4, 0.05), _m(Color("c9c2b3")), false)
		part.call(0.0, 2.64, 0.0, Vector3(2.0, 0.07, 0.25), lamp, false)
		part.call(3.7, 1.6, 0.8, Vector3(0.1, 3.2, 0.1), iron, false)
		_say(site, s[2], c + right * 3.7 + Vector3.UP * 3.2 + out * 0.9, atan2(out.x, out.z), 0.36, Color("ffe2a8"))
	# Two buses laid up inside the depot, clear of the through lane.
	for bus in [[-22.0, "OUT OF SERVICE"], [8.0, "7  LOWLINE LOOP"]]:
		var x: float = bus[0]
		var body := _m(Color("8a6a35") if x < 0.0 else Color("3f6560"), 0.4, 0.55)
		_box(site, x, x + 11.0, 0.55, 3.0, -54.4, -51.8, body)
		_trim(site, x + 0.4, x + 10.6, 1.75, 2.6, -51.8, -51.76, glass)
		for k in 8:
			_trim(site, x + 0.4 + k * 1.45, x + 0.5 + k * 1.45, 1.7, 2.65, -51.78, -51.73, body)
		for wx in [x + 1.8, x + 9.2]:
			_can(site, Vector3(wx, 0.55, -51.9), 0.55, 0.3, _m(Color("141517")), Vector3(PI * 0.5, 0, 0))
		_say(site, bus[1], Vector3(x + 5.5, 2.82, -51.72), 0.0, 0.3, Color("ffc46b"))
	for k in 6:
		_can(site, Vector3(27.0 + (k % 3) * 0.8, 0.5 + (k / 3) * 1.0, -53.8), 0.35, 1.0, _m(Color("76513a"), 0.35, 0.75))
	_box(site, 31.0, 36.0, 0, 1.0, -54.3, -53.2, bench)
	_trim(site, 31.0, 36.0, 1.4, 2.8, -54.45, -54.4, iron)
	_say(site, "DEPOT FITTERS  -  RING TWICE", Vector3(33.5, 3.1, -54.38), 0.0, 0.34, Color("e8d9a8"))
	# Cameras watching from the block corners.
	var eye := _m(Color(1.0, 0.2, 0.15), 0.0, 0.4, 2.5)
	for i in range(1, blocks.size(), 2):
		var b: Array = blocks[i]
		var at := Vector3(b[1] + 0.5, 4.35, b[3] + 0.5)
		_trim(site, at.x - 0.5, at.x, at.y, at.y + 0.08, at.z - 0.5, at.z - 0.42, iron)
		_trim(site, at.x - 0.2, at.x + 0.2, at.y - 0.22, at.y + 0.04, at.z - 0.3, at.z + 0.3, iron)
		_trim(site, at.x - 0.05, at.x + 0.05, at.y - 0.14, at.y - 0.04, at.z + 0.3, at.z + 0.33, eye)

# A looping sound made here: "hum" is machinery, "talk" is the murmur of people behind a wall,
# "drip" is water off the deck. Each plays on the Ambient bus and carries a few metres.
static func _loop(kind: String, seed_value: int) -> AudioStreamWAV:
	var rate := 11025
	var count := rate * 4
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var low := 0.0
	var syllable := 0.0
	var pitch := 140.0
	var phase := 0.0
	var drip := 0
	for j in count:
		var t := float(j) / rate
		var v := 0.0
		if kind == "hum":
			low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.05)
			v = sin(TAU * 50.0 * t) * 0.35 + sin(TAU * 100.0 * t) * 0.15 + low * 0.5 * (0.7 + 0.3 * sin(TAU * 2.0 * t))
		elif kind == "talk":
			if j % (rate / 5) == 0:
				pitch = rng.randf_range(110.0, 260.0)
				syllable = 1.0 if rng.randf() < 0.65 else 0.0
			phase += TAU * pitch / rate
			low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.2)
			v = syllable * sin(PI * float(j % (rate / 5)) / (rate / 5)) * (sin(phase) * 0.3 + sin(phase * 3.0) * 0.12 + low * 0.25)
		else:
			if drip == 0 and rng.randf() < 0.00012:
				drip = 500
			if drip > 0:
				v = sin(TAU * (900.0 + drip) * t) * drip / 500.0 * 0.6
				drip -= 1
		pcm.encode_s16(j * 2, int(clampf(v, -1.0, 1.0) * 5000.0))
	var wave := AudioStreamWAV.new()
	wave.mix_rate = rate
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.data = pcm
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = count
	return wave

static func ambience(site) -> void:
	var streams := {"hum": _loop("hum", 11), "talk": _loop("talk", 12), "drip": _loop("drip", 13)}
	var places := [["talk", Vector3(-51, 2, 24)], ["talk", Vector3(-30, 2, 40)], ["hum", Vector3(-78, 2, -64)], ["hum", Vector3(72, 2, -64)],
		["drip", Vector3(-41, 7, -55)], ["drip", Vector3(41, 7, -55)], ["talk", Vector3(-119, 2, -4)], ["hum", Vector3(-119, 2, -24)],
		["talk", Vector3(0, -2, -92)], ["hum", Vector3(20, 2, -48)], ["talk", Vector3(54, 2, 42)], ["hum", Vector3(79, 15, -15)]]
	for p: Array in places:
		var sound := AudioStreamPlayer3D.new()
		sound.stream = streams[p[0]]
		sound.position = p[1]
		sound.unit_size = 5.0
		sound.max_distance = 34.0
		sound.bus = "Ambient"
		sound.autoplay = true
		site.root.add_child(sound)
