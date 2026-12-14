extends RefCounted
# PSYCHOSIS BASIN: an ancient platform complex standing in a violet lake.
#
# Original deathmatch layout. The visual language is taken from the early Journey psychosis
# material (bruised stone, black-violet water, eyes), but no part of Journey's boss room, its
# progression or its creatures is here.
#
#   0 m   the main deck: a great stone floor with a broken arch over it, broken pillars, and a
#         parapet with four ways out
#   3 m   the lake bridges: two long spans north and south, one broken span east with a creep
#         route under the gap, and a low causeway west
#   6 m   the outer platforms: north and south, over open water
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
const BRIDGE_Y := 3.0
const PLATFORM_Y := 6.0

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
	for ring in [8.0, 16.0, 24.0]:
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
			_box(root, "Parapet", Vector3(mid, 0.6, side * (DECK_HALF - 0.6)), Vector3(run, 1.2, 1.2), brick)
			_box(root, "Parapet", Vector3(side * (DECK_HALF - 0.6), 0.6, mid), Vector3(1.2, 1.2, run), brick)
	# Broken pillars round the deck: cover, and a silhouette at every approach.
	var pillar_specs := [[45.0, 15.0], [135.0, 11.0], [225.0, 13.0], [315.0, 9.0]]
	for spec in pillar_specs:
		var a: float = deg_to_rad(float(spec[0]))
		var tall: float = float(spec[1])
		var at := Vector3(cos(a) * 21.0, 0, sin(a) * 21.0)
		_box(root, "PillarBase", at + Vector3(0, 0.4, 0), Vector3(4.4, 0.8, 4.4), brick)
		_box(root, "PillarShaft", at + Vector3(0, tall * 0.5, 0), Vector3(3.0, tall, 3.0), stone)
		Builder.add_detail(root, "PillarBand", at + Vector3(0, tall - 1.2, 0), Vector3(3.4, 0.4, 3.4), trim)

	# The arch: two legs and a broken lintel, the arena's landmark, over the middle of the deck.
	for side in [-1.0, 1.0]:
		_box(root, "ArchLeg", Vector3(side * 9.0, 9.0, -18.0), Vector3(3.4, 18.0, 3.4), stone)
		_box(root, "ArchFoot", Vector3(side * 9.0, 0.5, -18.0), Vector3(5.0, 1.0, 5.0), brick)
		Builder.add_detail(root, "ArchLintelStub", Vector3(side * 7.2, 18.6, -18.0), Vector3(5.0, 1.6, 3.0), brick)
	Builder.add_detail(root, "ArchRune", Vector3(0, 14.0, -18.0), Vector3(0.5, 0.5, 0.5), violet_glow)
	# A watch-eye set into the arch, looking down the deck.
	var arch_eye := Eyes.mounted(5.0, Color(0.6, 0.95, 0.8))
	arch_eye.position = Vector3(0, 16.5, -18.0)
	root.add_child(arch_eye)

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
		for rail in [-10.6, 10.6]:
			_box(root, "GalleryRail", Vector3(side * 21.0, 9.0, rail), Vector3(16.0, 1.0, 0.4), brass)
		# Stairs up from the deck, cut into the deck side.
		Builder.add_stairs(root, "GalleryStair", Vector3(side * 13.0, 0, 0), Vector3(side * 21.0, 8.0, 0), 4.5, stone, ["-z", "+z"])

	# ---------------------------------------------------------------- the bridges
	var ramps: Array = []
	# North and south: a bridge deck at 3 m, a ramp up from the main deck and a ramp up to the
	# platform at 6 m. Both intact.
	for dir in [-1.0, 1.0]:
		var bridge_z: float = dir * 41.0
		_box(root, "LakeBridge", Vector3(0, BRIDGE_Y - 0.4, bridge_z), Vector3(12.0, 0.8, 22.0), floor_mat)
		for rail in [-5.9, 5.9]:
			_box(root, "BridgeRail", Vector3(rail, BRIDGE_Y + 0.6, bridge_z), Vector3(0.3, 1.2, 22.0), brass)
		for post in [-11.0, 0.0, 11.0]:
			_box(root, "BridgePier", Vector3(0, BRIDGE_Y * 0.5 - 3.0, bridge_z + post), Vector3(1.2, 8.0, 1.2), stone)
		Builder.add_ramp(root, "BridgeRampIn", Vector3(0, 0, dir * 25.0), Vector3(0, BRIDGE_Y + 0.4, dir * 31.0), 12.0, floor_mat, trim)
		ramps.append({"entry": Vector3(0, 0, dir * 25.0), "landing": Vector3(0, BRIDGE_Y + 0.4, dir * 31.0)})
		# The last two metres rise to the platform and are a ramp, not a step.
		Builder.add_ramp(root, "BridgeRampOut", Vector3(0, BRIDGE_Y + 0.4, dir * 49.0), Vector3(0, PLATFORM_Y + 0.4, dir * 53.0), 12.0, floor_mat, trim)
		ramps.append({"entry": Vector3(0, BRIDGE_Y + 0.4, dir * 49.0), "landing": Vector3(0, PLATFORM_Y + 0.4, dir * 53.0)})
		# Outer platform over open water.
		_box(root, "OuterDeck", Vector3(0, PLATFORM_Y - 0.4, dir * 63.0), Vector3(26.0, 0.8, 20.0), floor_mat)
		_box(root, "OuterParapet", Vector3(0, PLATFORM_Y + 0.7, dir * 72.6), Vector3(26.0, 1.4, 0.6), brick)
		for corner in [-11.0, 11.0]:
			_box(root, "OuterPost", Vector3(corner, PLATFORM_Y + 1.0, dir * 54.0), Vector3(1.2, 2.0, 1.2), brass)
			_box(root, "OuterLeg", Vector3(corner, PLATFORM_Y * 0.5 - 1.0, dir * 68.0), Vector3(1.6, 14.0, 1.6), stone)
		Builder.add_detail(root, "OuterInlay", Vector3(0, PLATFORM_Y + 0.02, dir * 63.0), Vector3(18.0, 0.06, 0.4), trim)
	# West: a causeway just above the water, then a ramp up to the platform at 3 m.
	_box(root, "Causeway", Vector3(-41.0, 0.2, 0), Vector3(26.0, 0.8, 12.0), floor_mat)
	for rail in [-5.9, 5.9]:
		_box(root, "CausewayRail", Vector3(-41.0, 0.9, rail), Vector3(26.0, 1.0, 0.3), brass)
	for post in [-51.0, -41.0, -31.0]:
		_box(root, "CausewayPier", Vector3(post, -3.4, 0), Vector3(1.0, 8.0, 1.0), stone)
	Builder.add_ramp_x(root, "CausewayRampOut", Vector3(-54.0, 0.6, 0), Vector3(-58.0, 3.0, 0), 12.0, floor_mat)
	ramps.append({"entry": Vector3(-54.0, 0.6, 0), "landing": Vector3(-58.0, 3.0, 0)})
	_box(root, "WestDeck", Vector3(-64.0, 2.6, 0), Vector3(20.0, 0.8, 26.0), floor_mat)
	_box(root, "WestParapet", Vector3(-73.6, 3.7, 0), Vector3(0.6, 1.4, 26.0), brick)
	for leg in [-10.0, 10.0]:
		_box(root, "WestLeg", Vector3(-70.0, -2.0, leg), Vector3(1.6, 14.0, 1.6), stone)

	# East: two spans at 3 m with a gap you have to jump, and a creep route under it that a bot
	# (which has no jump at all) can walk.
	_box(root, "EastSpanIn", Vector3(38.0, BRIDGE_Y - 0.4, 0), Vector3(16.0, 0.8, 12.0), floor_mat)
	for rail in [-2.8, 2.8]:
		_box(root, "EastSpanRail", Vector3(38.0, BRIDGE_Y + 0.6, rail), Vector3(16.0, 1.2, 0.3), brass)
	Builder.add_ramp_x(root, "EastRampIn", Vector3(27.0, 0, 0), Vector3(30.0, BRIDGE_Y, 0), 6.0, floor_mat)
	ramps.append({"entry": Vector3(27.0, 0, 0), "landing": Vector3(30.0, BRIDGE_Y, 0)})
	# Under the broken span: two long, shallow flights down to the water's edge and up again. A
	# player can jump the gap above; a bot, which has no jump at all, walks this.
	Builder.add_ramp_x(root, "EastWalkA", Vector3(30.0, 0.0, 0), Vector3(42.0, 1.5, 0), 12.0, floor_mat)
	Builder.add_ramp_x(root, "EastWalkB", Vector3(42.0, 1.5, 0), Vector3(55.0, BRIDGE_Y, 0), 12.0, floor_mat)
	ramps.append({"entry": Vector3(30.0, 0.0, 0), "landing": Vector3(42.0, 1.5, 0)})
	ramps.append({"entry": Vector3(42.0, 1.5, 0), "landing": Vector3(55.0, BRIDGE_Y, 0)})
	for rail in [-5.9, 5.9]:
		_box(root, "EastWalkRail", Vector3(42.5, 1.9, rail), Vector3(25.0, 0.9, 0.3), brass)
	_box(root, "EastDeck", Vector3(64.0, 2.6, 0), Vector3(20.0, 0.8, 26.0), floor_mat)
	_box(root, "EastParapet", Vector3(73.6, 3.7, 0), Vector3(0.6, 1.4, 26.0), brick)
	for leg in [-10.0, 10.0]:
		_box(root, "EastLeg", Vector3(70.0, -2.0, leg), Vector3(1.6, 14.0, 1.6), stone)

	# ---------------------------------------------------------------- lights, pads, water eyes
	Builder._build_jump_pad_mesh(root, Vector3(0, 0.1, -12), violet_glow, brass, Color(0.6, 0.3, 1.0))
	Builder._build_jump_pad_mesh(root, Vector3(-12, 0.1, 6), violet_glow, brass, Color(0.6, 0.3, 1.0))
	for spot in [Vector3(0, 12, 0), Vector3(0, 9, -46), Vector3(0, 9, 46), Vector3(64, 7, 0), Vector3(-64, 7, 0)]:
		Builder.add_arena_fill(root, spot, Color(0.5, 0.24, 0.95), 22.0)
	for spot in [Vector3(9, 2.4, 18), Vector3(-9, 2.4, -18)]:
		Builder.add_arena_fill(root, spot, Color(0.45, 0.95, 0.75), 9.0)
	# Eyes rising out of the water, far out, so the lake is watched from more than one place.
	for spot in [Vector3(-120, 6, -90), Vector3(140, 8, 60), Vector3(20, 5, 130)]:
		var watcher := Eyes.eye(26.0 + absf(spot.x) * 0.05, Color(0.58, 0.92, 0.8), 0.75)
		watcher.position = spot
		root.add_child(watcher)
	var great := Eyes.eye(64.0, Color(0.62, 0.9, 0.82), 0.9)
	great.position = Vector3(0, 46.0, -150.0)
	root.add_child(great)

	# ---------------------------------------------------------------- play space
	var spawns := [
		Vector3(20, 0.3, 20), Vector3(-20, 0.3, -20),
		Vector3(0, PLATFORM_Y + 0.3, -63), Vector3(0, PLATFORM_Y + 0.3, 63),
		Vector3(64, 3.3, 0), Vector3(-64, 3.3, 0),
		Vector3(21, 8.3, 0), Vector3(-21, 8.3, 0),
	]
	var pickups := [
		{"pos": Vector3(0, 0.8, 0), "kind": "health"},
		{"pos": Vector3(-16, 0.8, 16), "kind": "ammo"},
		{"pos": Vector3(16, 0.8, -16), "kind": "ammo"},
		{"pos": Vector3(0, 0.8, 24), "kind": "shotgun"},
		{"pos": Vector3(-21, 8.9, 0), "kind": "flak"},
		{"pos": Vector3(21, 8.9, 0), "kind": "flak"},
		{"pos": Vector3(0, PLATFORM_Y + 0.9, -63), "kind": "launcher"},
		{"pos": Vector3(0, PLATFORM_Y + 0.9, 45), "kind": "health"},
		{"pos": Vector3(64, BRIDGE_Y + 0.9, 0), "kind": "sniper"},
		{"pos": Vector3(-64, BRIDGE_Y + 0.9, 0), "kind": "health"},
		{"pos": Vector3(-41, 1.3, 0), "kind": "ammo"},
	]
	var spots := [
		Vector3(0, 0.7, -6), Vector3(12, 0.7, 12), Vector3(-12, 0.7, -12),
		Vector3(0, PLATFORM_Y + 0.7, 63), Vector3(64, BRIDGE_Y + 0.7, 6), Vector3(-64, BRIDGE_Y + 0.7, -6),
		Vector3(21, 8.7, 6), Vector3(-21, 8.7, -6),
	]

	var nav := {
		"mc": Vector3(0, 0.2, 0),
		"dn": Vector3(0, 0.2, -25), "ds": Vector3(0, 0.2, 25),
		"de": Vector3(25, 0.2, 0), "dw": Vector3(-25, 0.2, 0),
		"gn": Vector3(0, 3.6, -36), "gs": Vector3(0, 3.6, 36),
		"cw": Vector3(-41, 0.6, 0), "en": Vector3(38, 3.2, 0),
		"ew": Vector3(42.0, 1.7, 0),
		"on": Vector3(0, PLATFORM_Y + 0.6, -63), "os": Vector3(0, PLATFORM_Y + 0.6, 63),
		"oe": Vector3(64, BRIDGE_Y + 0.2, 0), "ow": Vector3(-64, BRIDGE_Y + 0.2, 0),
		"ge": Vector3(21, 8.2, 0), "gw": Vector3(-21, 8.2, 0),
	}
	var edges := [
		["mc", "dn"], ["mc", "ds"], ["mc", "de"], ["mc", "dw"],
		["dn", "gn"], ["gn", "on"], ["ds", "gs"], ["gs", "os"],
		["dw", "cw"], ["cw", "ow"],
		["de", "en"], ["en", "ew"], ["ew", "oe"],
		["de", "ge"], ["dw", "gw"],
	]

	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(0, 0.1, -12), "target_deck": Vector3(21, 8.4, 0), "impulse": 15.0},
			{"pos": Vector3(-12, 0.1, 6), "target_deck": Vector3(-21, 8.4, 0), "impulse": 15.0}],
		"ramps": ramps,
		"pickups": pickups,
		"portal_spot": Vector3(8, 0.8, 8),
		"weapon_spots": spots,
		"nav_reach": 1.4, "nav_replan": 0.5,
		"nav_nodes": nav, "nav_edges": edges,
		"void_y": VOID_Y,
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED,
	}
