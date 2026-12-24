extends "res://vault/night_city.gd"
# Kickflip District: an urban skate quarter round a drainage canal. North west the skate park, north
# east the multistorey, south west the warehouse park, south east the plaza and the music hall, and the
# strip of shops down the middle. The ring road, the strip, the canal bed and the two halls are all
# through routes, with roofs and kickers over them, for the racing modes that come later.
# Built as the map loads (not baked): RUNTIME tells vault_builder so.

const RUNTIME := true

const Skate := preload("res://vault/kickflip_skate.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Kit := preload("res://lowline_kit.gd")

const Graffiti := preload("res://graffiti.gd")
const RAIL_Z := 134.0
const RAIL_Y := 23.0
const LANE := 63.0              # the west-east line through the warehouse, the plaza and the hall

# ---------------------------------------------------------------- materials and paint
static func tex(s, path: String, tint: Color, metres: float, glow := 0.0) -> StandardMaterial3D:
	var key := ["tex", path, tint, metres, glow]
	if not s.mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(path)
		m.albedo_color = tint
		m.roughness = 0.86
		if glow > 0.0:
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission = Color.BLACK
			m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
			m.emission_energy_multiplier = glow
		m.set_meta("tile", metres)
		s.mats[key] = m
	return s.mats[key]

static func concrete(s, tint := Color("b9b0a4")) -> StandardMaterial3D:
	return tex(s, "res://art/tex/concrete.jpg", tint, 5.0)

static func paving(s, tint := Color("c2b7a8")) -> StandardMaterial3D:
	return tex(s, "res://art/tex/walk.jpg", tint, 4.0)

static func tarmac(s) -> StandardMaterial3D:
	return tex(s, "res://art/tex/road.jpg", Color("8c8792"), 7.0)

static func brick(s, tint := Color("d29a86")) -> StandardMaterial3D:
	return tex(s, "res://vault/sources/brick_modern_04.jpg", tint, 3.0)

static func iron(s, tint := Color("3d4249")) -> StandardMaterial3D:
	return s.m(tint, 0.65, 0.45)

static func corrugated(s, tint: Color) -> StandardMaterial3D:
	return tex(s, "res://vault/sources/Shed_Corrugated_Texture.png", tint, 3.0)

# A painting on a flat quad. `at` is its middle, `yaw` the way it faces (0 = towards +Z). `tall` is
# how much wall there is to paint on: a taller picture is painted smaller, never past the edge.
static func art(s, name: String, at: Vector3, yaw: float, width: float, tall := INF) -> void:
	var out := Vector3(sin(yaw), 0, cos(yaw))
	Graffiti.spray(s.root, name, at - out * Graffiti.OFF, out, Vector2(width, tall), Vector3.UP, 0.22)

# The same, lying on the ground: `at` is on the floor, `way` which way the top of the letters points.
static func floor_art(s, name: String, at: Vector3, width: float, way := Vector3.FORWARD) -> void:
	Graffiti.spray(s.root, name, at, Vector3.UP, Vector2(width, INF), way, 0.22)

# A thin solid bar between two points: rails to grind the look of, and handrails.
static func rail(s, a: Vector3, b: Vector3, mat: StandardMaterial3D, legs := 3, base_a := -1000.0, base_b := -1000.0) -> void:
	var mid := (a + b) * 0.5
	var bar := B.add_box(s.root, "Rail", mid, Vector3(0.14, 0.14, a.distance_to(b)), mat)
	bar.basis = Basis.looking_at(b - a, Vector3.RIGHT if absf((b - a).normalized().y) > 0.98 else Vector3.UP)
	for i in legs:
		var t := (i + 0.5) / legs
		var p := a.lerp(b, t)
		var floor_y := lerpf(base_a, base_b, t) if base_a > -999.0 else p.y - 0.55
		if p.y - floor_y > 0.05:
			B.add_detail(s.root, "Leg", Vector3(p.x, (p.y + floor_y) * 0.5, p.z), Vector3(0.09, p.y - floor_y, 0.09), mat)

# A free-standing launch along x: the ramp the player rides, on a solid wedge that closes its sides
# and its back down to the floor.
static func kicker(s, label: String, foot: Vector3, top: Vector3, width: float, mat: StandardMaterial3D) -> void:
	s.ramp_x(label, foot, top, width, mat)
	Skate.wedge(s, foot, top, width, mat)

# Pairs of legs under a deck between x0 and x1, down to the canal's own bed or bank.
static func trestle(s, x0: float, x1: float, zs: Array, under: float, steel: StandardMaterial3D, stone: StandardMaterial3D) -> void:
	for z: float in zs:
		var foot := canal_height(0.0, z)
		s.trim(x0 - 0.2, x1 + 0.2, z - 0.15, z + 0.15, under - 0.35, under, steel)
		for x in [x0, x1]:
			s.box(x - 0.14, x + 0.14, z - 0.14, z + 0.14, foot - 0.3, under - 0.3, steel)
			s.box(x - 0.4, x + 0.4, z - 0.4, z + 0.4, foot - 0.4, foot + 0.35, stone)
		truss(s, Vector3(x0, foot + 0.4, z), Vector3(x1, under - 0.35, z), 0.1, steel)
		truss(s, Vector3(x1, foot + 0.4, z), Vector3(x0, under - 0.35, z), 0.1, steel)

# ---------------------------------------------------------------- graphs
static func nid(s, at: Vector3, roads: bool) -> String:
	# Routes meet where their points do: reuse a node within a stride.
	var key := ""
	for other: String in s.nav:
		var p: Vector3 = s.nav[other]
		if absf(p.y - at.y) < 0.8 and Vector2(p.x - at.x, p.z - at.z).length() < 1.5:
			key = other
			at = p
			break
	if key == "":
		key = "k%d_%d_%d" % [roundi(at.x), roundi(at.y), roundi(at.z)]
	if not s.nav.has(key):
		s.node(key, at)
	if roads and not s.vnodes.has(key):
		s.vnode(key, at)
	return key

# A chain through these points, cut into steps the bots can follow.
static func path(s, points: Array, roads := false) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var steps := maxi(1, ceili(a.distance_to(b) / 18.0))
		var last := nid(s, a, roads)
		for k in range(1, steps + 1):
			var next := nid(s, a.lerp(b, float(k) / steps), roads)
			if next != last:
				s.chain([last, next])
				if roads:
					s.vchain([last, next])
			last = next

# Join a point to the ring road's nearest node.
static func to_ring(s, at: Vector3) -> void:
	var best := ""
	var far := INF
	for key: String in s.nav:
		var p: Vector3 = s.nav[key]
		if (absf(p.x) > 149.0 or absf(p.z) > 115.0) and at.distance_to(p) < far:
			far = at.distance_to(p)
			best = key
	path(s, [at, s.nav[best]], true)

# ---------------------------------------------------------------- the ground
static func canal_height(x: float, z: float) -> float:
	var bank := -6.0 + clampf(absf(z) - 9.0, 0.0, 11.0) * 6.0 / 11.0
	var end := -6.0 + clampf(absf(x) - 116.0, 0.0, 22.0) * 6.0 / 22.0
	return maxf(bank, end)

static func _ground(s) -> void:
	var soil := paving(s, Color("8a827c"))
	# Holes: the canal, the park's poured floor.
	Skate.slab(s, [-195.0, 195.0, -160.0, 160.0], [[-138.0, 138.0, -20.0, 20.0], [-134.0, -28.0, -100.0, -28.0]], -7.0, 0.0, soil)

static func _canal(s) -> void:
	var bed := concrete(s, Color("a9a39b"))
	Skate.field(s, -138.0, 138.0, -20.0, 20.0, 1.0, canal_height, bed)
	var stone := concrete(s, Color("8f877f"))
	var warn: StandardMaterial3D = s.m(Color("f2c14e"), 0.0, 0.7, 0.25)
	var bars := iron(s)
	# The low flow channel, lane stripes and the lip.
	s.trim(-116, 116, -0.9, 0.9, -5.99, -5.97, s.m(Color("2f5c63"), 0.3, 0.2))
	for x in range(-108, 109, 12):
		for z in [-4.5, 4.5]:
			# Not through the piers' feet or up the backs of the kickers.
			if absf(x + 2.5) > 11.0 and not (absf(absf(x + 2.5) - 54.0) < 7.0 and signf(x) == signf(z)):
				s.trim(x, x + 5, z - 0.12, z + 0.12, -5.995, -5.985, warn)
	for side in [-1.0, 1.0]:
		s.trim(-138, 138, side * 20.0 - 0.35, side * 20.0 + 0.35, 0.0, 0.06, warn)
	# Kickers in the bed, each a poured wedge.
	for side in [-1.0, 1.0]:
		kicker(s, "Spillway kicker", Vector3(side * 58.0, -6, side * 5.5), Vector3(side * 50.0, -4.3, side * 5.5), 5.0, concrete(s, Color("d0b48a")))
	# The road bridge of the strip on two rows of piers, and two footbridges on trestles.
	s.box(-8, 8, -20, 20, -0.7, 0, stone)
	for z in [-9.6, 9.6]:
		s.box(-8.2, 8.2, z - 0.7, z + 0.7, -1.3, -0.7, stone)
		for x in [-6.4, 0.0, 6.4]:
			s.box(x - 0.6, x + 0.6, z - 0.6, z + 0.6, -6.2, -1.3, stone)
	for side in [-1.0, 1.0]:
		s.box(side * 7.6, side * 8.0, -20, 20, 0, 1.0, stone)
		s.trim(side * 7.4, side * 8.04, -20, 20, -1.1, -0.7, stone)
		art(s, "tag_slooma" if side < 0 else "tag_doz", Vector3(side * 8.04, 0.5, 0), side * PI * 0.5, 2.0, 0.9)
	var plank := corrugated(s, Color("8f6a52"))
	for bx in [-66.0, 58.0]:
		s.box(bx - 2, bx + 2, -20, 20, -0.4, 0, plank)
		for side in [-1.8, 1.8]:
			rail(s, Vector3(bx + side, 1.0, -19.8), Vector3(bx + side, 1.0, 19.8), bars, 9, 0.0, 0.0)
			s.trim(bx + side - 0.12, bx + side + 0.12, -19.8, 19.8, -0.95, -0.4, bars)
		trestle(s, bx - 1.8, bx + 1.8, [-9.8, 9.8], -0.4, bars, stone)
		path(s, [Vector3(bx, 0.2, -24), Vector3(bx, 0.2, 24)])
	# The roof line's plank bridges cross here too: they stand on the banks.
	for side in [-1.0, 1.0]:
		trestle(s, side * 13.75 - 1.6, side * 13.75 + 1.6, [-19.0, -10.4, 10.4, 19.0], 4.65, bars, stone)
	# The culvert: a long covered stretch under the plaza's side.
	s.box(70, 104, -20, 20, -0.6, 0.05, stone)
	for x in [70.0, 104.0]:
		s.box(x - 0.4, x + 0.4, -20, 20, -1.3, -0.6, stone)
		var face := -PI * 0.5 if x < 80.0 else PI * 0.5
		Places.say(s, "FLOOD TUNNEL 02", Vector3(x + signf(x - 87.0) * 0.45, -0.95, 0), face, 0.45, Color("f2c14e"))
	for x in [70.0, 78.5, 87.0, 95.5, 104.0]:
		for z in [-9.8, 9.8]:
			s.box(x - 0.5, x + 0.5, z - 0.5, z + 0.5, -6.0, -0.6, stone)
	for x in [78.0, 87.0, 96.0]:
		s.trim(x - 1.5, x + 1.5, -0.25, 0.25, -0.68, -0.6, s.m(Color("ffd9a0"), 0.0, 0.4, 2.2))
	s.box(70, 104, -20, -19.6, 0.05, 1.1, stone)
	s.box(70, 104, 19.6, 20, 0.05, 1.1, stone)
	# The pump station on the north bank, its three outfalls watching the water.
	var walls := brick(s, Color("c98d78"))
	s.box(-106, -74, -27.6, -20.2, 0, 7, walls)
	s.box(-107, -73, -27.9, -19.8, 7, 7.5, corrugated(s, Color("7b8f8a")))
	for i in 3:
		var x := -100.0 + i * 10.0
		drum(s, Vector3(x, 4.2, -20.1), 3.2, 3.2, 0.8, bars, Vector3(PI / 2, 0, 0))
		drum(s, Vector3(x, 9.5, -24), 1.2, 1.5, 5.0, corrugated(s, Color("a0604a")))
		Places.say(s, "OUTFALL 0%d" % (i + 1), Vector3(x, 0.6, -20.15), 0.0, 0.5, Color("f2c14e"))
	Places.say(s, "PUMP HOUSE", Vector3(-90, 6.4, -20.15), 0.0, 0.9, Color("f4ead2"))
	# Storm drains: a pipe end in a poured headwall set into the bank, with a stain below it.
	var hole: StandardMaterial3D = s.m(Color("0c0f14"), 0.0, 1.0)
	var damp: StandardMaterial3D = concrete(s, Color("88857d"))
	var lean := atan(6.0 / 11.0)
	for side in [-1.0, 1.0]:
		for x in range(-108, 110, 24):
			if x > 60 and x < 108:
				continue
			s.box(x - 1.5, x + 1.5, side * 13.4, side * 17.4, -5.0, -1.6, stone)
			s.trim(x - 1.7, x + 1.7, side * 13.2, side * 14.0, -1.6, -1.4, stone)
			drum(s, Vector3(x, -2.7, side * 13.3), 0.85, 0.85, 0.5, bars, Vector3(PI / 2, 0, 0))
			drum(s, Vector3(x, -2.7, side * 13.03), 0.7, 0.7, 0.04, hole, Vector3(PI / 2, 0, 0))
			B.add_detail(s.root, "Stain", Vector3(x, canal_height(0.0, 11.1) + 0.012, side * 11.1), Vector3(0.8, 0.02, 4.4), damp, Vector3(-side * lean, 0, 0))
		# A water main along the lip, on saddles.
		drum(s, Vector3(-40, 0.36, side * 20.9), 0.3, 0.3, 46.0, corrugated(s, Color("a0604a")), Vector3(0, 0, PI / 2))
		for k in 8:
			s.trim(-62.2 + k * 6.3, -61.8 + k * 6.3, side * 20.5, side * 21.3, 0.0, 0.36, stone)
	# Murals painted flat on the banks, clear of the ladders and the drains.
	for spot in [[-96.0, 1.0, "piece_gleegack"], [-72.0, -1.0, "mural_6"], [-48.0, 1.0, "piece_slooma"], [-24.5, -1.0, "mural_2"], [35.0, 1.0, "piece_hellman"], [48.0, -1.0, "piece_doz"], [-48.0, -1.0, "old_dixon"], [35.0, -1.0, "stencil_gooch"]]:
		var side: float = spot[1]
		var up := Vector3(0, sin(lean), side * cos(lean))
		var out := Vector3(0, cos(lean), -side * sin(lean))
		Graffiti.spray(s.root, spot[2], Vector3(spot[0], canal_height(0.0, 14.6), side * 14.6), out, Vector2(10.0, 7.0), up, 0.22)
	var puddle: StandardMaterial3D = s.m(Color("3b565c"), 0.25, 0.12)
	var rubber: StandardMaterial3D = s.m(Color("23242a"), 0.0, 0.9)
	for i in 7:
		var x := -104.0 + i * 32.0
		var z := -2.6 if i % 2 else 2.6
		drum(s, Vector3(x, -5.992, z), 1.2 + (i % 3) * 0.5, 1.2 + (i % 3) * 0.5, 0.02, puddle)
		if i % 3 == 0:
			for k in 3:
				drum(s, Vector3(x + 2.0 + k * 0.25, -5.87 + k * 0.26, -signf(z) * 7.8), 0.55, 0.55, 0.26, rubber)
	# Tags on the flat beside the lane lines, readable from the bank they face.
	for spot in [[-90.0, 1.0, "tag_greedo"], [-34.0, -1.0, "tag_4"], [20.0, 1.0, "tag_chimi"], [74.0, -1.0, "tag_skullfuck"], [108.0, 1.0, "tag_2"]]:
		floor_art(s, spot[2], Vector3(spot[0], -6.0, spot[1] * 7.0), 4.4, Vector3(0, 0, spot[1]))
	for x in [-86.0, -32.0, 24.0, 112.0]:
		for side in [-1.0, 1.0]:
			for dx in [-0.35, 0.35]:
				rail(s, Vector3(x + dx, -5.6, side * 9.9), Vector3(x + dx, 0.5, side * 21.0), bars, 0)
			for k in 10:
				var t := (k + 0.5) / 10.0
				B.add_detail(s.root, "Rung", Vector3(x, lerpf(-5.6, 0.5, t), side * lerpf(9.9, 21.0, t)), Vector3(0.7, 0.07, 0.07), bars)
	# Ways in and out: the two ends, along the bed.
	path(s, [Vector3(150, 0.2, 0), Vector3(138, 0.2, 0), Vector3(116, -5.8, 0), Vector3(0, -5.8, 0), Vector3(-116, -5.8, 0), Vector3(-138, 0.2, 0), Vector3(-150, 0.2, 0)], true)
	s.pickups.append({"kind": "launcher", "pos": Vector3(87, -5.2, 0), "fixed": true})
	s.spots.append_array([Vector3(-30, -5.2, 0), Vector3(36, -5.2, 6), Vector3(100, -5.2, -6), Vector3(-90, -5.2, -6)])

static func _roads(s) -> void:
	var tar := tarmac(s)
	var kerb := concrete(s, Color("d8cfbf"))
	var yellow: StandardMaterial3D = s.m(Color("f2c14e"), 0.0, 0.7, 0.2)
	var white: StandardMaterial3D = s.m(Color("eee8da"), 0.0, 0.7, 0.15)
	road_paint(s, 150, 116, kerb, yellow)
	# The strip.
	for side in [[-106.0, -20.0], [20.0, 106.0]]:
		s.trim(-8, 8, side[0], side[1], 0.02, 0.05, tar)
		for z in range(int(side[0]) + 4, int(side[1]) - 4, 10):
			s.trim(-0.15, 0.15, z, z + 5, 0.055, 0.07, yellow)
		for edge in [-9.4, 8.6]:
			s.trim(edge, edge + 0.8, side[0], side[1], 0.02, 0.09, kerb)
	s.trim(-8, 8, -20, 20, 0.02, 0.05, tar)
	# Crossings on the strip, and the start line of the someday circuit.
	for z in [-31.0, 31.0, -88.0, 88.0]:
		for i in 8:
			s.trim(-7.4 + i * 2.0, -6.4 + i * 2.0, z - 1.4, z + 1.4, 0.06, 0.08, white)
	for i in 11:
		for j in 2:
			s.trim(-25.0 + j, -24.0 + j, 105.0 + (i * 2 + j % 2), 106.0 + (i * 2 + j % 2), 0.07, 0.09, white)
	for z in [105.0, 127.0]:
		s.box(-25, -24, z - 0.4, z + 0.4, 0, 7.5, iron(s))
	s.trim(-24.8, -24.2, 105, 127, 6.4, 7.6, s.m(Color("2b2540")))
	Places.say(s, "KICKFLIP CIRCUIT", Vector3(-24.85, 7.0, 116), -PI * 0.5, 0.95, Color("c8f050"))
	# Two kickers on the outer straights, set to one side so the lane beside them stays flat.
	kicker(s, "South kicker", Vector3(56, 0, 122), Vector3(66, 1.9, 122), 6.0, corrugated(s, Color("d0793f")))
	kicker(s, "North kicker", Vector3(-56, 0, -122), Vector3(-66, 1.9, -122), 6.0, corrugated(s, Color("4f9e98")))

static func _lamps(s) -> void:
	for z in [-102.0, -76.0, -50.0, -30.0, 30.0, 50.0, 76.0, 102.0]:
		Places.lamp(s, Vector3(-9.0, 0, z), 1.0)
		Places.lamp(s, Vector3(9.0, 0, z), -1.0)
	for x in range(-128, 129, 32):
		if absf(x + 24.0) > 6.0:
			Places.lamp(s, Vector3(x, 0, 103.6), 1.0, true)
		Places.lamp(s, Vector3(x, 0, -103.6), -1.0, true)

# ---------------------------------------------------------------- the build
# Each neighbourhood is joined into its own few meshes, so lamps only have to light their own.
static func _zone(s, whole: Node3D, name: String) -> Node3D:
	var zone := Node3D.new()
	zone.name = name
	whole.add_child(zone)
	s.root = zone
	return zone

# The commuter line's station: a long flight up from the south pavement to the viaduct's platform. The
# train (rail/lines.gd, "kickflip") stops beside the platform; the flight is the way up, 24 degrees all the
# way, wide enough to be a street. A landing at the top, a parapet down the open side, a gun on the platform.
const STATION_X := 20.0                      # where the train stops
const STAIR_TOP := -6.0                      # x of the top of the flight (the platform starts here)
const STAIR_FOOT := 46.0                     # x of the foot of the flight
const STAIR_Z := 141.2                       # the flight's centre line, between the viaduct and the frontage

static func _station(s) -> void:
	var stone := concrete(s, Color("a39a8e"))
	var iron: StandardMaterial3D = s.m(Color("232831"))
	var paint: StandardMaterial3D = s.m(Color("ff9a3c"), 0.0, 0.5, 0.7)
	s.flight("Station stairs", Vector3(STAIR_FOOT, 0.0, STAIR_Z), Vector3(STAIR_TOP, RAIL_Y, STAIR_Z), 4.4, stone)
	# The top landing, level with the platform, closed at its west end and along the south side.
	s.box(STAIR_TOP - 4.0, STAIR_TOP, RAIL_Z + 5.0, STAIR_Z + 2.2, 0.0, RAIL_Y, stone)
	var slope := atan2(RAIL_Y, STAIR_FOOT - STAIR_TOP)
	var mid_x := (STAIR_FOOT + STAIR_TOP) * 0.5
	var run := sqrt(pow(STAIR_FOOT - STAIR_TOP, 2.0) + RAIL_Y * RAIL_Y)
	# A solid parapet along the open south edge of the flight, tilted to the stair.
	var rail: StaticBody3D = B.add_box(s.root, "Station parapet", Vector3(mid_x, RAIL_Y * 0.5 + 0.7, STAIR_Z + 2.28), Vector3(run, 1.4, 0.14), iron, Vector3(0, 0, slope))
	rail.get_child(0).visible = true
	for end_x in [STAIR_TOP - 4.0, STAIR_TOP - 3.9]:
		B.add_box(s.root, "Landing parapet W", Vector3(end_x, RAIL_Y + 0.7, RAIL_Z + 5.0 + (STAIR_Z + 2.2 - RAIL_Z - 5.0) * 0.5), Vector3(0.14, 1.4, STAIR_Z + 2.2 - RAIL_Z - 5.0), iron)
	B.add_box(s.root, "Landing parapet S", Vector3(STAIR_TOP - 2.0, RAIL_Y + 0.7, STAIR_Z + 2.28), Vector3(4.0, 1.4, 0.14), iron)
	for k in 6:
		var x := lerpf(STAIR_TOP, STAIR_FOOT, (k + 0.5) / 6.0)
		s.trim(x - 0.6, x + 0.6, STAIR_Z - 2.1, STAIR_Z - 2.0, RAIL_Y * (1.0 - (x - STAIR_TOP) / (STAIR_FOOT - STAIR_TOP)) + 2.0, RAIL_Y * (1.0 - (x - STAIR_TOP) / (STAIR_FOOT - STAIR_TOP)) + 2.9, paint)
	# The platform's open south side is a 23 m drop onto the flight: a solid wall, the one the station's back wall is drawn on.
	var back_wall: StaticBody3D = B.add_box(s.root, "Platform back wall", Vector3((STAIR_TOP + STAIR_FOOT) * 0.5, RAIL_Y + 1.4, RAIL_Z + 4.9), Vector3(STAIR_FOOT - STAIR_TOP, 2.8, 0.2), iron)
	back_wall.get_child(0).visible = false
	# Walking: from the ring road down the pavement, up the flight, along the platform.
	path(s, [Vector3(39.0, 0.0, 116.0), Vector3(STAIR_FOOT, 0.2, 128.0), Vector3(STAIR_FOOT, 0.2, STAIR_Z)])
	path(s, [Vector3(STAIR_FOOT, 0.2, STAIR_Z), Vector3(mid_x, RAIL_Y * 0.5, STAIR_Z), Vector3(STAIR_TOP + 0.4, RAIL_Y + 0.2, STAIR_Z)])
	path(s, [Vector3(STAIR_TOP + 0.4, RAIL_Y + 0.2, STAIR_Z), Vector3(STAIR_TOP + 0.4, RAIL_Y + 0.2, RAIL_Z + 2.7), Vector3(STATION_X + 22.0, RAIL_Y + 0.2, RAIL_Z + 2.7)])
	s.pickups.append({"kind": "shotgun", "pos": Vector3(STATION_X - 14.0, RAIL_Y + 0.8, RAIL_Z + 2.7), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(STATION_X + 16.0, RAIL_Y + 0.8, RAIL_Z + 2.7), "fixed": true})
	s.spots.append_array([Vector3(STATION_X - 14.0, RAIL_Y + 0.8, RAIL_Z + 2.7), Vector3(STAIR_FOOT + 2.0, 0.8, STAIR_Z - 4.0)])

static func _close(s) -> void:
	tile_boxes(s.root)
	s.join_static(s.root)

static func build(s) -> Dictionary:
	var whole: Node3D = s.root
	var crowd = preload("res://civilians.gd").new()
	crowd.name = "KickflipCivilians"
	whole.add_child(crowd)

	_zone(s, whole, "Streets")
	_ground(s)
	_roads(s)
	circuit(s, 150, 116, tarmac(s), s.m(Color("f2c14e"), 0.0, 0.7, 0.2))
	bounds(s, 195, 160, brick(s, Color("8a6a66")))
	path(s, [Vector3(0, 0.2, -116), Vector3(0, 0.2, -66), Vector3(0, 0.2, -63), Vector3(0, 0.2, -39), Vector3(0, 0.2, -24), Vector3(0, 0.2, 24), Vector3(0, 0.2, LANE), Vector3(0, 0.2, 116)], true)
	path(s, [Vector3(-66, 0.2, -24), Vector3(-55, 0.2, -31), Vector3(-55, 0.2, -63)])
	path(s, [Vector3(58, 0.2, -24), Vector3(58, 0.2, -39)])
	_lamps(s)
	_close(s)

	_zone(s, whole, "Canal")
	_canal(s)
	_close(s)

	for part in ["park", "garage", "strip", "warehouse", "plaza", "hall", "frontage"]:
		var zone := _zone(s, whole, part.capitalize())
		var kit = Kit.new(zone)
		kit.shade = 1.0
		kit.prop_shade = Vector3(0.9, 0.88, 0.86)
		var places: GDScript = Places
		places.call(part, s, kit, crowd)
		tile_boxes(zone)
		kit.commit()
		s.join_static(zone)

	_zone(s, whole, "Skyline")
	skyline(s, 205, 172, false)
	# The commuter line over the south pavement, from one tower to the other.
	viaduct(s, RAIL_Z, RAIL_Y, 198, [-184, -148, -112, -76, -40, -4, 32, 68, 104, 140, 176], s.m(Color("ff9a3c"), 0.0, 0.5, 0.7))
	for side in [-1.0, 1.0]:
		portal(s, side, 196.0, RAIL_Z, RAIL_Y, brick(s, Color("8a5f58")), concrete(s, Color("938c86")))
	_station(s)
	_close(s)
	s.root = whole
	# Ambient traffic keeps to the ring road: the through routes inside are for players.
	var ring := {}
	for key: String in s.vnodes:
		var p: Vector3 = s.vnodes[key]
		if absf(p.y) < 0.5 and (absf(p.x) > 149.0 or absf(p.z) > 115.0):
			ring[key] = p
	var loop: Array = s.vedges.filter(func(e): return ring.has(e[0]) and ring.has(e[1]))
	return {"portal_spot": Vector3(-12, -5.6, 7), "vehicle_ai_nodes": ring, "vehicle_ai_edges": loop}
