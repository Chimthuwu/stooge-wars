extends RefCounted
# PSYCHOSIS BASIN: an ancient platform complex standing in a violet lake.
#
# Original deathmatch layout. The visual language is taken from the early Journey psychosis
# material (bruised stone, black-violet water, eyes), but no part of Journey's boss room, its
# progression or its creatures is here.
#
#   0 m   the main deck: a great stone floor with a broken arch over it, broken pillars, and a
#         parapet with four ways out
#   2.4 m the lake bridges: two spans north and south, a fallen one east with a walk under it, and
#         a low causeway west. Every way up is a shallow flight, none steeper than 17 degrees
#   5.6 m the outer platforms, over open water
#   8 m   the side galleries on the main deck, reached by stairs
#
# Water is lethal below VOID_Y. Every deck is above it, and the bridge edges say where the
# floor stops.

const Builder := preload("res://arena_builder.gd")
const Eyes := preload("res://sky/eyes.gd")
const Navigation := preload("res://arena_navigation.gd")

const WATER_Y := -7.0
const VOID_Y := -8.5
const DECK_HALF := 30.0
const BRIDGE_Y := 2.4
const PLATFORM_Y := 5.6

static func grade() -> Dictionary:
	return {
		"sky_energy": 0.30,
		"ambient": Color(0.30, 0.22, 0.42),
		"fog": Color(0.055, 0.028, 0.095),
		"fog_density": 0.0075,
		"exposure": 1.30,
		"glow": 0.62,
		"light_a": Color(0.72, 0.55, 1.0),
		"light_energy": 1.05,
	}

static func _box(root: Node3D, label: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> StaticBody3D:
	return Builder.add_box(root, label, pos, size, mat)

static func build(root: Node3D) -> Dictionary:
	var stone := Builder.quake_material("stone", Color(0.72, 0.62, 0.86))
	var brick := Builder.quake_material("brick", Color(0.66, 0.56, 0.80))
	var floor_mat := Builder.quake_material("floor", Color(0.72, 0.64, 0.84))
	var trim := Builder.quake_material("trim", Color(0.80, 0.74, 0.92))
	var brass := Builder.create_material(Color(0.32, 0.24, 0.10), 0.7, 0.35)
	var violet_glow := Builder.neon_material(Color(0.55, 0.22, 0.95), 2.0)
	var pale := Builder.neon_material(Color(0.62, 0.95, 0.86), 1.6)

	# ---------------------------------------------------------------- the lake
	var lake := MeshInstance3D.new()
	var water := PlaneMesh.new()
	water.size = Vector2(460, 460)
	water.subdivide_width = 1
	water.subdivide_depth = 1
	lake.mesh = water
	lake.material_override = Eyes.mire(1.9)
	lake.position = Vector3(0, WATER_Y, 0)
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lake)

	# ---------------------------------------------------------------- the main deck
	_box(root, "BasinDeck", Vector3(0, -0.5, 0), Vector3(DECK_HALF * 2.0, 1.0, DECK_HALF * 2.0), stone)
	# Inlaid rings on the floor, so a 60 m slab of stone still reads as a built floor.
	for ring in [24.0]:
		for side in 4:
			var yaw: float = side * PI * 0.5
			var along := Vector3(cos(yaw), 0, sin(yaw))
			var across := Vector3(-sin(yaw), 0, cos(yaw))
			Builder.add_detail(root, "DeckInlay", Vector3(0, 0.03, 0) + across * ring,
				Vector3(0.22, 0.06, ring * 2.0), trim, Vector3(0, yaw, 0))
			Builder.add_detail(root, "DeckInlay", Vector3(0, 0.03, 0) + along * ring,
				Vector3(ring * 2.0, 0.06, 0.22), trim)
	# The parapet, open at the four bridge mouths (a 8 m gap in the middle of each edge).
	for side in [-1.0, 1.0]:
		for span in [[-DECK_HALF, -6.0], [6.0, DECK_HALF]]:
			var mid: float = (span[0] + span[1]) * 0.5
			var run: float = span[1] - span[0]
			if side < 0.0:
				_box(root, "Parapet", Vector3(mid, 0.6, side * (DECK_HALF - 0.6)), Vector3(run, 1.2, 1.2), brick)
			_box(root, "Parapet", Vector3(side * (DECK_HALF - 0.6), 0.6, mid), Vector3(1.2, 1.2, run), brick)
	# The south edge opens behind each gallery stair on to a landing of its own: the stair's foot is on the
	# deck's edge, so you go round behind it to walk up.
	for side in [-1.0, 1.0]:
		for span in [[6.0, 15.0], [24.0, 30.0]]:
			_box(root, "Parapet", Vector3(side * (span[0] + span[1]) * 0.5, 0.6, DECK_HALF - 0.6), Vector3(span[1] - span[0], 1.2, 1.2), brick)
		_box(root, "StairLanding", Vector3(side * 19.5, -0.5, 32.0), Vector3(9.0, 1.0, 4.0), stone)
		_box(root, "LandingWall", Vector3(side * 19.5, 0.35, 33.7), Vector3(9.0, 1.7, 0.6), brick)
		for x in [15.3, 23.7]:
			_box(root, "LandingWall", Vector3(side * x, 0.35, 31.7), Vector3(0.6, 1.7, 3.4), brick)
		_box(root, "LandingLeg", Vector3(side * 19.5, -5.0, 32.0), Vector3(3.0, 8.0, 2.4), stone)
	# Broken pillars round the deck: cover, and a silhouette at every approach.
	var pillar_specs := [[45.0, 15.0], [135.0, 11.0], [225.0, 13.0], [315.0, 9.0]]
	for spec in pillar_specs:
		var a: float = deg_to_rad(float(spec[0]))
		var tall: float = float(spec[1])
		var at := Vector3(cos(a) * 21.0, 0, sin(a) * 21.0)
		_box(root, "PillarBase", at + Vector3(0, 0.4, 0), Vector3(4.4, 0.8, 4.4), brick)
		_box(root, "PillarShaft", at + Vector3(0, tall * 0.5, 0), Vector3(3.0, tall, 3.0), stone)
		for side in [-1, 1]:
			for edge in [-1, 1]:
				Builder.add_detail(root, "StoneQuoin", at + Vector3(side*1.43,tall*0.5,edge*1.43), Vector3(0.24,tall-0.1,0.24), trim)
		Builder.add_detail(root, "PillarBand", at + Vector3(0, tall - 1.2, 0), Vector3(3.4, 0.4, 3.4), trim)

	# The arch: two legs and a broken lintel, the arena's landmark, over the middle of the deck.
	for side in [-1.0, 1.0]:
		_box(root, "ArchLeg", Vector3(side * 9.0, 9.0, -18.0), Vector3(3.4, 18.0, 3.4), stone)
		_box(root, "ArchFoot", Vector3(side * 9.0, 0.5, -18.0), Vector3(5.0, 1.0, 5.0), brick)
		Builder.add_detail(root, "ArchLintelStub", Vector3(side * 7.2, 18.6, -18.0), Vector3(5.0, 1.6, 3.0), brick)
	# The eye that hangs in it, and the ones out in the lake, are in psychosis_works.gd.

	# Cover on the deck: fallen blocks.
	for spot in [Vector3(-14, 0.8, 12), Vector3(16, 0.8, 8), Vector3(-4, 0.8, 20), Vector3(10, 0.8, -8), Vector3(-18, 0.8, -6)]:
		_box(root, "FallenBlock", spot, Vector3(4.0, 1.6, 4.0), brick)
		Builder.add_detail(root, "FallenEdge", spot + Vector3(0, 0.85, 0), Vector3(4.3, 0.1, 4.3), trim)

	# ---------------------------------------------------------------- galleries (8 m)
	for side in [-1.0, 1.0]:
		_box(root, "Gallery", Vector3(side * 21.0, 7.6, 0), Vector3(16.0, 0.8, 22.0), floor_mat)
		Builder.add_detail(root, "GalleryLip", Vector3(side * 29.2, 8.1, 0), Vector3(0.3, 0.3, 22.0), trim)
		for leg in [-9.0, 0.0, 9.0]:
			_box(root, "GalleryLeg", Vector3(side * 22.0, 3.8, leg), Vector3(1.4, 7.6, 1.4), stone)
		_box(root, "GalleryRail", Vector3(side * 21.0, 8.5, -10.6), Vector3(16.0, 1.0, 0.4), brass)
		# Open where the stair arrives.
		for x in [15.8, 26.2]:
			_box(root, "GalleryRail", Vector3(side * x, 8.5, 10.6), Vector3(5.6, 1.0, 0.4), brass)
		# Stairs up from the deck to the gallery, run along the deck's side so they land on the
		# gallery's edge instead of climbing into its underside.
		Builder.add_stairs(root, "GalleryStair", Vector3(side * 21.0, 0, 30.0), Vector3(side * 21.0, 8.0, 11.0), 4.5, stone)

	# ---------------------------------------------------------------- the bridges
	var ramps: Array = []
	# North and south: a bridge deck at 3 m, a ramp up from the main deck and a ramp up to the
	# platform at 6 m. Both intact.
	for dir in [-1.0, 1.0]:
		var bridge_z: float = dir * 36.5
		for edge in [-1, 1]:
			var lip := Vector3(edge * 5.95, BRIDGE_Y - 0.48, bridge_z)
			Builder.add_detail(root, "BronzeShoe", lip, Vector3(0.26,0.6,11.0), brass)
			for n in range(-4, 5, 2):
				Builder.add_detail(root, "InlaidGuide", lip + Vector3(0,0.4,n), Vector3(0.29,0.12,1.5), pale)
				Builder.add_detail(root, "Corbel", lip + Vector3(-edge*0.62,-0.86,n), Vector3(1.7,0.38,0.6), trim, Vector3(0,0,edge*0.65))
		_box(root, "LakeBridge", Vector3(0, BRIDGE_Y - 0.4, bridge_z), Vector3(12.0, 0.8, 11.0), floor_mat)
		for rail in [-5.9, 5.9]:
			_box(root, "BridgeRail", Vector3(rail, BRIDGE_Y + 0.6, bridge_z), Vector3(0.3, 1.2, 11.0), brass)
		for post in [-5.0, 0.0, 5.0]:
			_box(root, "BridgePier", Vector3(0, BRIDGE_Y * 0.5 - 3.0, bridge_z + post), Vector3(1.2, 8.0, 1.2), stone)
		# Up onto the span: 2.4 m over 11 m of run.
		Builder.add_ramp(root, "BridgeRampIn", Vector3(0, 0, dir * 20.0), Vector3(0, BRIDGE_Y, dir * 31.0), 12.0, floor_mat, trim)
		ramps.append({"entry": Vector3(0, 0, dir * 20.0), "landing": Vector3(0, BRIDGE_Y, dir * 31.0)})
		# And on up to the outer platform: 3.2 m over 11 m, laid over the length of the span.
		Builder.add_ramp(root, "BridgeRampOut", Vector3(0, BRIDGE_Y, dir * 42.0), Vector3(0, PLATFORM_Y, dir * 53.0), 12.0, floor_mat, trim)
		ramps.append({"entry": Vector3(0, BRIDGE_Y, dir * 42.0), "landing": Vector3(0, PLATFORM_Y, dir * 53.0)})
		for rail in [-5.9, 5.9]:
			_box(root, "BridgeUpRail", Vector3(rail, 4.2, dir * 47.5), Vector3(0.3, 1.0, 11.0), brass)
		# Outer platform over open water.
		_box(root, "OuterDeck", Vector3(0, PLATFORM_Y - 0.4, dir * 63.0), Vector3(26.0, 0.8, 20.0), floor_mat)
		_box(root, "OuterParapet", Vector3(0, PLATFORM_Y + 0.7, dir * 72.6), Vector3(26.0, 1.4, 0.6), brick)
		for corner in [-11.0, 11.0]:
			_box(root, "OuterPost", Vector3(corner, PLATFORM_Y + 1.0, dir * 54.0), Vector3(1.2, 2.0, 1.2), brass)
			_box(root, "OuterLeg", Vector3(corner, PLATFORM_Y * 0.5 - 1.0, dir * 68.0), Vector3(1.6, 14.0, 1.6), stone)
		Builder.add_detail(root, "OuterInlay", Vector3(0, PLATFORM_Y + 0.02, dir * 63.0), Vector3(18.0, 0.06, 0.4), trim)
	# West: a causeway just above the water, then a ramp up to the platform at 3 m.
	_box(root, "Causeway", Vector3(-41.0, -0.4, 0), Vector3(26.0, 0.8, 12.0), floor_mat)
	for rail in [-5.9, 5.9]:
		_box(root, "CausewayRail", Vector3(-41.0, 0.9, rail), Vector3(26.0, 1.0, 0.3), brass)
	for post in [-51.0, -41.0, -31.0]:
		_box(root, "CausewayPier", Vector3(post, -3.9, 0), Vector3(1.0, 7.0, 1.0), stone)
	Builder.add_ramp_x(root, "CausewayRampOut", Vector3(-49.0, 0.0, 0), Vector3(-58.0, BRIDGE_Y, 0), 12.0, floor_mat)
	ramps.append({"entry": Vector3(-49.0, 0.0, 0), "landing": Vector3(-58.0, BRIDGE_Y, 0)})
	_box(root, "WestDeck", Vector3(-68.0, BRIDGE_Y - 0.4, 0), Vector3(20.0, 0.8, 26.0), floor_mat)
	_box(root, "WestParapet", Vector3(-77.6, BRIDGE_Y + 1.1, 0), Vector3(0.6, 1.4, 26.0), brick)
	for leg in [-10.0, 10.0]:
		_box(root, "WestLeg", Vector3(-74.0, -2.6, leg), Vector3(1.6, 14.0, 1.6), stone)

	# East: two spans at 3 m with a gap you have to jump, and a creep route under it that a bot
	# (which has no jump at all) can walk.
	# The east span broke: what is left of it stands on its piers, well over the walk beneath it, and is
	# as solid as it looks. From the gallery you can drop on to it and hop on to the far deck.
	_box(root, "EastRuinA", Vector3(36.0, 6.0, 0), Vector3(13.4, 0.8, 13.6), floor_mat)
	_box(root, "EastRuinB", Vector3(48.4, 5.6, 0), Vector3(5.0, 0.8, 13.6), floor_mat)
	for side in [-6.6, 6.6]:
		_box(root, "EastRuinRail", Vector3(35.0, 6.9, side), Vector3(11.0, 1.0, 0.3), brass)
		for x in [31.0, 41.0, 48.4]:
			_box(root, "EastRuinPier", Vector3(x, -1.4, side), Vector3(1.3, 14.0 if x < 45.0 else 13.2, 1.1), stone)
	Builder.add_ramp_x(root, "EastWalkA", Vector3(30.0, 0.0, 0), Vector3(42.0, 1.2, 0), 12.0, floor_mat)
	Builder.add_ramp_x(root, "EastWalkB", Vector3(42.0, 1.2, 0), Vector3(54.0, BRIDGE_Y, 0), 12.0, floor_mat)
	ramps.append({"entry": Vector3(30.0, 0.0, 0), "landing": Vector3(42.0, 1.2, 0)})
	ramps.append({"entry": Vector3(42.0, 1.2, 0), "landing": Vector3(54.0, BRIDGE_Y, 0)})
	for rail in [-5.9, 5.9]:
		_box(root, "EastWalkRail", Vector3(42.5, 1.7, rail), Vector3(25.0, 0.9, 0.3), brass)
	_box(root, "EastDeck", Vector3(64.0, BRIDGE_Y - 0.4, 0), Vector3(20.0, 0.8, 26.0), floor_mat)
	_box(root, "EastParapet", Vector3(73.6, BRIDGE_Y + 1.1, 0), Vector3(0.6, 1.4, 26.0), brick)
	for leg in [-10.0, 10.0]:
		_box(root, "EastLeg", Vector3(70.0, -2.6, leg), Vector3(1.6, 14.0, 1.6), stone)

	# ---------------------------------------------------------------- lights, pads, water eyes
	Builder._build_jump_pad_mesh(root, Vector3(0, 0.1, -12), violet_glow, brass, Color(0.6, 0.3, 1.0))
	Builder._build_jump_pad_mesh(root, Vector3(-12, 0.1, 6), violet_glow, brass, Color(0.6, 0.3, 1.0))
	for spot in [Vector3(0, 12, 0), Vector3(0, 9, -46), Vector3(0, 9, 46), Vector3(64, 7, 0), Vector3(-64, 7, 0)]:
		Builder.add_arena_fill(root, spot, Color(0.5, 0.24, 0.95), 22.0)
	for spot in [Vector3(9, 2.4, 18), Vector3(-9, 2.4, -18)]:
		Builder.add_arena_fill(root, spot, Color(0.45, 0.95, 0.75), 9.0)

	# ---------------------------------------------------------------- play space
	var spawns := [
		Vector3(20, 0.3, 20), Vector3(-20, 0.3, -20),
		Vector3(0, PLATFORM_Y + 0.3, -63), Vector3(0, PLATFORM_Y + 0.3, 63),
		Vector3(64, BRIDGE_Y + 0.3, 0), Vector3(-68, BRIDGE_Y + 0.3, 0),
		Vector3(21, 8.3, 0), Vector3(-21, 8.3, 0),
	]
	# Placed on purpose, so none of these is swapped: each outer deck has a gun of its own, and the one at
	# the top of the broken stair has to be jumped to.
	var pickups := [
		{"pos": Vector3(0, 0.8, 0), "kind": "health"},
		{"pos": Vector3(0, 0.8, 24), "kind": "shotgun", "fixed": true},
		{"pos": Vector3(0, 0.8, -24), "kind": "nailer", "fixed": true},
		{"pos": Vector3(-21, 8.9, 3), "kind": "flak"},
		{"pos": Vector3(21, 8.9, 3), "kind": "flak"},
		{"pos": Vector3(0, PLATFORM_Y + 0.9, -67.6), "kind": "launcher", "fixed": true},
		{"pos": Vector3(0, PLATFORM_Y + 0.9, 70), "kind": "glaive", "fixed": true},
		{"pos": Vector3(68, 13.7, 7.5), "kind": "sniper", "fixed": true},
		{"pos": Vector3(64, BRIDGE_Y + 0.9, -8), "kind": "arc", "fixed": true},
		{"pos": Vector3(-74, BRIDGE_Y + 0.9, 0), "kind": "plasma", "fixed": true},
		{"pos": Vector3(0, BRIDGE_Y + 0.9, 36), "kind": "health"},
		{"pos": Vector3(0, BRIDGE_Y + 0.9, -36), "kind": "health"},
		{"pos": Vector3(-64, BRIDGE_Y + 0.9, 8), "kind": "health"},
		{"pos": Vector3(70, BRIDGE_Y + 0.9, 0), "kind": "health"},
	]
	var spots := [
		Vector3(0, 0.7, -6), Vector3(12, 0.7, 12), Vector3(-12, 0.7, -12),
		Vector3(0, PLATFORM_Y + 0.7, 63), Vector3(64, BRIDGE_Y + 0.7, 6), Vector3(-64, BRIDGE_Y + 0.7, -6),
		Vector3(21, 8.7, 6), Vector3(-21, 8.7, -6), Vector3(0, 0.7, 14), Vector3(10, 0.7, -14), Vector3(-10, 0.7, 14), Vector3(10.8, PLATFORM_Y + 0.7, -57), Vector3(-8, PLATFORM_Y + 0.7, 58),
	]

	var nav := {
		"mc": Vector3(0, 0.2, 0),
		"dn": Vector3(0, 0.2, -25), "ds": Vector3(0, 0.2, 25),
		"de": Vector3(25, 0.2, 0), "dw": Vector3(-25, 0.2, 0),
		"gn": Vector3(0, BRIDGE_Y + 0.2, -36), "gs": Vector3(0, BRIDGE_Y + 0.2, 36),
		"cw": Vector3(-41, 0.2, 0), "en": Vector3(30.5, 0.2, 0),
		"ew": Vector3(42.0, 1.4, 0),
		"on": Vector3(0, PLATFORM_Y + 0.2, -63), "os": Vector3(0, PLATFORM_Y + 0.2, 63),
		"oe": Vector3(64, BRIDGE_Y + 0.2, 0), "ow": Vector3(-68, BRIDGE_Y + 0.2, 0),
		"ge": Vector3(21, 8.2, 0), "gw": Vector3(-21, 8.2, 0),
		# Round behind each stair and up it.
		"e1": Vector3(17, 0.2, 26.5), "e2": Vector3(17, 0.2, 32), "e3": Vector3(21, 0.2, 32), "e4": Vector3(21, 8.2, 9.5),
		"w1": Vector3(-17, 0.2, 26.5), "w2": Vector3(-17, 0.2, 32), "w3": Vector3(-21, 0.2, 32), "w4": Vector3(-21, 8.2, 9.5),
	}
	var edges := [
		["mc", "dn"], ["mc", "ds"], ["mc", "de"], ["mc", "dw"],
		["dn", "gn"], ["gn", "on"], ["ds", "gs"], ["gs", "os"],
		["dw", "cw"], ["cw", "ow"],
		["de", "en"], ["en", "ew"], ["ew", "oe"],
		["ds", "e1"], ["e1", "e2"], ["e2", "e3"], ["e3", "e4"], ["e4", "ge"],
		["ds", "w1"], ["w1", "w2"], ["w2", "w3"], ["w3", "w4"], ["w4", "gw"],
	]

	load("res://psychosis_works.gd").build(root)
	Builder.join_details(root)
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(0, 0.1, -12), "target_deck": Vector3(21, 8.4, 0), "impulse": 15.0},
			{"pos": Vector3(-12, 0.1, 6), "target_deck": Vector3(-21, 8.4, 0), "impulse": 15.0}],
		"ramps": ramps,
		# The two flights from the deck up to the side galleries.
		"stairs": [
			{"entry": Vector3(-21, 0, 30), "landing": Vector3(-21, 8, 11)},
			{"entry": Vector3(21, 0, 30), "landing": Vector3(21, 8, 11)}],
		"pickups": pickups,
		"portal_spot": Vector3(8, 0.8, 8),
		"weapon_spots": spots,
		"nav_reach": 1.4, "nav_replan": 0.5,
		"nav_nodes": nav, "nav_edges": edges,
		"void_y": VOID_Y,
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED,
	}
