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

const ART := "res://art/kickflip/"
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

# A painting on a flat quad. `at` is its middle, `yaw` the way it faces (0 = towards +Z).
static func art(s, name: String, at: Vector3, yaw: float, width: float) -> void:
	var key := ["art", name]
	if not s.mats.has(key):
		var texture: Texture2D = load(ART + name + ".png")
		var m := StandardMaterial3D.new()
		m.albedo_texture = texture
		m.roughness = 0.95
		m.emission_enabled = true
		m.emission_texture = texture
		m.emission = Color.BLACK
		m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		m.emission_energy_multiplier = 0.22
		if name.begins_with("tag") or name.begins_with("stickers"):
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		s.mats[key] = m
	var quad := QuadMesh.new()
	var painting: Texture2D = s.mats[key].albedo_texture
	quad.size = Vector2(width, width * painting.get_height() / painting.get_width())
	var node := MeshInstance3D.new()
	node.name = "Art"
	node.mesh = quad
	node.material_override = s.mats[key]
	node.position = at
	node.rotation.y = yaw
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.root.add_child(node)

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
			s.trim(x, x + 5, z - 0.12, z + 0.12, -5.99, -5.96, warn)
	for side in [-1.0, 1.0]:
		s.trim(-138, 138, side * 20.0 - 0.35, side * 20.0 + 0.35, 0.0, 0.06, warn)
	# Kickers in the bed.
	for side in [-1.0, 1.0]:
		s.ramp_x("Spillway kicker", Vector3(side * 58.0, -6, side * 5.5), Vector3(side * 50.0, -4.3, side * 5.5), 5.0, concrete(s, Color("d0b48a")))
	# The road bridge of the strip, and two footbridges.
	s.box(-8, 8, -20, 20, -0.7, 0, stone)
	for side in [-1.0, 1.0]:
		s.box(side * 7.6, side * 8.0, -20, 20, 0, 1.0, stone)
		art(s, "mural_0" if side < 0 else "mural_3", Vector3(side * 8.02, -0.05, 0), side * PI * 0.5, 2.2)
	for bx in [-66.0, 58.0]:
		s.box(bx - 2, bx + 2, -20, 20, -0.4, 0, corrugated(s, Color("8f6a52")))
		for side in [-1.8, 1.8]:
			rail(s, Vector3(bx + side, 1.0, -19.8), Vector3(bx + side, 1.0, 19.8), bars, 9, 0.0, 0.0)
		path(s, [Vector3(bx, 0.2, -24), Vector3(bx, 0.2, 24)])
	# The culvert: a long covered stretch under the plaza's side.
	s.box(70, 104, -20, 20, -0.6, 0.05, stone)
	for x in [70.0, 104.0]:
		s.box(x - 0.4, x + 0.4, -20, 20, -1.3, -0.6, stone)
		var face := -PI * 0.5 if x < 80.0 else PI * 0.5
		Places.say(s, "FLOOD TUNNEL 02", Vector3(x + signf(x - 87.0) * 0.45, -0.95, 0), face, 0.45, Color("f2c14e"))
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
	# Pipes, drains and paint down the banks.
	for side in [-1.0, 1.0]:
		for x in range(-108, 110, 24):
			if x > 60 and x < 108:
				continue
			drum(s, Vector3(x, -3.4, side * 14.6), 0.9, 0.9, 1.6, bars, Vector3(PI / 2 - side * 0.5, 0, 0))
		drum(s, Vector3(-40, -0.9, side * 19.2), 0.3, 0.3, 46.0, corrugated(s, Color("a0604a")), Vector3(0, 0, PI / 2))
	for i in 10:
		var x := -112.0 + i * 24.0
		if x > 60 and x < 108 or absf(x) < 12:
			continue
		var side := -1.0 if i % 2 else 1.0
		# Painted flat on the bank.
		var z := side * 14.5
		var lean := atan(6.0 / 11.0)
		var node_count: int = s.root.get_child_count()
		art(s, "mural_%d" % (i % 8), Vector3(x, canal_height(x, z) + 0.06, z), 0.0, 11.0)
		var painted: Node3D = s.root.get_child(node_count)
		painted.basis = Basis(Vector3.UP, 0.0 if side < 0 else PI) * Basis(Vector3.RIGHT, -PI * 0.5 + lean)
	var puddle: StandardMaterial3D = s.m(Color("2f4a57"), 0.6, 0.06)
	var rubber: StandardMaterial3D = s.m(Color("23242a"), 0.0, 0.9)
	for i in 14:
		var x := -104.0 + i * 16.0
		var z := -6.5 if i % 2 else 7.2
		drum(s, Vector3(x, -5.985, z), 1.2 + (i % 3) * 0.6, 1.2 + (i % 3) * 0.6, 0.02, puddle)
		if i % 3 == 0:
			for k in 3:
				drum(s, Vector3(x + 2.0 + k * 0.25, -5.85 + k * 0.26, -z), 0.55, 0.55, 0.26, rubber)
		art(s, "tag_%d" % (i % 6), Vector3(x + 5.0, -5.97, -z * 0.8), 0.0, 5.0)
		var sprayed: Node3D = s.root.get_child(s.root.get_child_count() - 1)
		sprayed.rotation.x = -PI * 0.5
	for x in [-84.0, -28.0, 24.0, 112.0]:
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
	s.ramp_x("South kicker", Vector3(56, 0, 122), Vector3(66, 1.9, 122), 6.0, corrugated(s, Color("d0793f")))
	s.ramp_x("North kicker", Vector3(-56, 0, -122), Vector3(-66, 1.9, -122), 6.0, corrugated(s, Color("4f9e98")))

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
