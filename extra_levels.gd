extends RefCounted
# Two more arenas, both original layouts.
#   5  HELIX STATION: an industrial atrium. A pit in the middle, a catwalk ring one storey up,
#      a gallery above that and a crossing at the top. Rooms in the four corners.
#   6  SALVAGE YARD: a night scrapyard. Container lanes, a crane deck and a loading ramp.

const Builder := preload("res://arena_builder.gd")
const Navigation := preload("res://arena_navigation.gd")
const Eyes := preload("res://sky/eyes.gd")

const STATION := MapCatalog.HELIX
const YARD := MapCatalog.YARD

static func grade(choice: int) -> Dictionary:
	if choice == STATION:
		# The Journey opening's air: deep shadow, a violet wash, and just enough light to fight in.
		return {
			"sky_energy": 0.22, "ambient": Color(0.34, 0.30, 0.44),
			"fog": Color(0.05, 0.035, 0.075), "fog_density": 0.006,
			"light_a": Color(0.66, 0.58, 0.92), "light_energy": 1.0, "exposure": 1.25
		}
	return {
		"sky_energy": 0.8, "ambient": Color(0.5, 0.46, 0.4),
		"fog": Color(0.1, 0.08, 0.06), "fog_density": 0.003,
		"light_a": Color(1.0, 0.82, 0.6), "light_energy": 1.3, "exposure": 1.1
	}

static func _box(root: Node3D, name: String, a: Vector3, b: Vector3, mat: StandardMaterial3D, collide: bool = true) -> void:
	Builder.add_brush(root, name, a, b, mat, collide)

static func _strip(root: Node3D, a: Vector3, b: Vector3, colour: Color) -> void:
	_box(root, "Strip", a, b, Builder.neon_material(colour, 2.2), false)

# ------------------------------------------------------------------ helix station

static func build_station(root: Node3D) -> Dictionary:
	# The same atrium the map always had - floor, pit, ring, gallery, corner rooms - built out of
	# the world Journey opens in: aged masonry, deep shadow, violet light, a few eyes in the walls.
	# The layout is Helix's own: no part of the Undercrypt's geometry is repeated here.
	var stone := Builder.quake_material("stone", Color(0.66, 0.64, 0.70))
	var brick := Builder.quake_material("brick", Color(0.62, 0.58, 0.66))
	var floor_mat := Builder.quake_material("floor", Color(0.70, 0.68, 0.74))
	var trim := Builder.quake_material("trim", Color(0.78, 0.74, 0.84))
	var crate := Builder.quake_material("crate", Color(0.55, 0.50, 0.46))
	var violet := Builder.neon_material(Color(0.52, 0.24, 0.92), 2.0)

	# Ground floor with a square pit in the middle. The pit is a room now, not a death sentence.
	var pit := 9.0
	var pit_floor := -9.0
	_box(root, "FloorN", Vector3(-35, -0.5, pit), Vector3(35, 0, 35), floor_mat)
	_box(root, "FloorS", Vector3(-35, -0.5, -35), Vector3(35, 0, -pit), floor_mat)
	_box(root, "FloorW", Vector3(-35, -0.5, -pit), Vector3(-pit, 0, pit), floor_mat)
	_box(root, "FloorE", Vector3(pit, -0.5, -pit), Vector3(35, 0, pit), floor_mat)
	# Real collision: falling in lands you on this, eight and a half metres down.
	_box(root, "PitFloor", Vector3(-pit, pit_floor - 0.5, -pit), Vector3(pit, pit_floor, pit), floor_mat)
	# The pit walls, in masonry courses, so the lower chamber reads as a room rather than a hole.
	_box(root, "PitWallW", Vector3(-pit - 0.4, pit_floor, -pit), Vector3(-pit + 0.4, 0, pit), brick)
	# The east wall stops short of the south-east corner: that gap is where the last flight out of
	# the pit comes through, so it is a doorway in the masonry, not a ramp into a wall.
	_box(root, "PitWallE", Vector3(pit - 0.4, pit_floor, -pit), Vector3(pit + 0.4, 0, 4.5), brick)
	for side in [-1.0, 1.0]:
		_box(root, "PitWallZ", Vector3(-pit, pit_floor, side * pit - 0.4), Vector3(pit, 0, side * pit + 0.4), brick)
	# The doorway is left open to the ceiling of the pit: the flight out of it comes up through here.
	for course in 3:
		for side in [-1.0, 1.0]:
			Builder.add_detail(root, "PitCourse", Vector3(side * (pit - 0.5), pit_floor + 1.2 + course * 2.6, 0),
				Vector3(0.3, 0.3, pit * 2.0), trim)
			Builder.add_detail(root, "PitCourse", Vector3(0, pit_floor + 1.2 + course * 2.6, side * (pit - 0.5)),
				Vector3(pit * 2.0, 0.3, 0.3), trim)
	# Two crossings over the pit, and a rim you can see from the floor.
	# The crossings stop short of the east side: that corner is where the flights out of the pit
	# pass under them.
	_box(root, "CrossX", Vector3(-pit, -0.5, -1.5), Vector3(4.0, 0.0, 1.5), trim)
	_box(root, "CrossZ", Vector3(-1.5, -0.5, -pit), Vector3(1.5, 0.0, pit), trim)
	for side in [-1.0, 1.0]:
		Builder.add_detail(root, "PitRim", Vector3(side * pit, 0.06, 0), Vector3(0.5, 0.12, pit * 2.0), violet)
		Builder.add_detail(root, "PitRim", Vector3(0, 0.06, side * pit), Vector3(pit * 2.0, 0.12, 0.5), violet)

	# The way back out: a switchback of ramps round the inside of the pit. Not a teleport, and not
	# a jump - three flights a player and a bot can both walk.
	_box(root, "PitLandingA", Vector3(4.5, pit_floor + 3.6, -9.0), Vector3(9.0, pit_floor + 4.2, -4.5), floor_mat)
	_box(root, "PitLandingB", Vector3(4.5, pit_floor + 7.5, 4.5), Vector3(9.0, pit_floor + 8.1, 9.0), floor_mat)
	Builder.add_ramp_x(root, "PitRampA", Vector3(-7.0, pit_floor + 0.2, -7.0), Vector3(4.5, pit_floor + 4.2, -7.0), 4.5, floor_mat)
	Builder.add_ramp(root, "PitRampB", Vector3(7.0, pit_floor + 4.2, -7.0), Vector3(7.0, pit_floor + 8.1, 4.5), 4.5, floor_mat, trim)
	Builder.add_ramp_x(root, "PitRampC", Vector3(5.5, pit_floor + 8.1, 7.0), Vector3(9.0, 0.0, 7.0), 4.5, floor_mat)
	_box(root, "PitBlock", Vector3(-2.0, pit_floor, -2.0), Vector3(2.0, pit_floor + 1.8, 2.0), brick)
	Builder.add_arena_fill(root, Vector3(0, pit_floor + 3.0, 0), Color(0.5, 0.22, 0.9), 14.0)
	var pit_eye := Eyes.mounted(3.2, Color(0.55, 0.9, 0.78))
	pit_eye.position = Vector3(0, pit_floor + 5.0, -pit + 0.6)
	root.add_child(pit_eye)

	# Shell and roof.
	Builder.add_wall(root, "WallW", "x", -35.5, -34.5, -35, 35, -1, 18, [], stone)
	Builder.add_wall(root, "WallE", "x", 34.5, 35.5, -35, 35, -1, 18, [], stone)
	Builder.add_wall(root, "WallS", "z", -35.5, -34.5, -35, 35, -1, 18, [], brick)
	Builder.add_wall(root, "WallN", "z", 34.5, 35.5, -35, 35, -1, 18, [], brick)
	_box(root, "Roof", Vector3(-36, 18, -36), Vector3(36, 18.5, 36), stone)
	# Masonry along the walls: pilasters, a course at shoulder height, blinded arches.
	for side in 4:
		var yaw: float = side * PI * 0.5
		var along := Vector3(cos(yaw), 0, sin(yaw))
		var inward := Vector3(-sin(yaw), 0, cos(yaw))
		for i in 6:
			var at: Vector3 = along * (-25.0 + i * 10.0) + inward * -34.0
			Builder.add_detail(root, "Pilaster", at + Vector3(0, 9.0, 0), Vector3(2.2, 18.0, 1.6), trim,
				Vector3(0, yaw, 0))
			Builder.add_detail(root, "PilasterCap", at + Vector3(0, 17.4, 0), Vector3(2.8, 0.8, 2.2), brick,
				Vector3(0, yaw, 0))
			if i % 2 == 0:
				Builder.add_detail(root, "WallCourse", at + along * 5.0 + Vector3(0, 6.4, 0),
					Vector3(8.0, 0.5, 0.5), brick, Vector3(0, yaw, 0))
				for swing in [-1.0, 1.0]:
					Builder.add_detail(root, "ArchHaunch", at + along * (5.0 + swing * 3.2) + Vector3(0, 4.6, 0),
						Vector3(1.4, 3.0, 0.6), trim, Vector3(0, yaw, 0))

	# Corner rooms: walls at 21, each with a door onto both halls. Their roofs are the ring catwalk.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var d := 24.0 if sz > 0.0 else -30.0
			Builder.add_wall(root, "RoomWallX", "x", sx * 21.0 - 0.4, sx * 21.0 + 0.4, minf(sz * 21.0, sz * 35.0), maxf(sz * 21.0, sz * 35.0), -1, 4.5, [{"lo": minf(d, d + 6.0), "hi": maxf(d, d + 6.0), "top": 3.6}], stone)
			var e := 24.0 if sx > 0.0 else -30.0
			Builder.add_wall(root, "RoomWallZ", "z", sz * 21.0 - 0.4, sz * 21.0 + 0.4, minf(sx * 21.0, sx * 35.0), maxf(sx * 21.0, sx * 35.0), -1, 4.5, [{"lo": minf(e, e + 6.0), "hi": maxf(e, e + 6.0), "top": 3.6}], brick)
			_box(root, "RoomCrate", Vector3(sx * 31.0 - 1.0, 0, sz * 31.0 - 1.0), Vector3(sx * 31.0 + 1.0, 1.6, sz * 31.0 + 1.0), crate)
			Builder.add_detail(root, "RoomLintel", Vector3(sx * 28.0, 4.0, sz * 28.0), Vector3(10.0, 0.5, 0.5), trim)
			Builder.add_arena_fill(root, Vector3(sx * 28.0, 3.2, sz * 28.0), Color(0.55, 0.26, 0.95), 13.0)
	# Ring catwalk (storey one), a 7 m band round the edge with a low rail.
	var ring_y := 5.0
	_box(root, "RingN", Vector3(-35, ring_y - 0.5, 28), Vector3(35, ring_y, 35), floor_mat)
	_box(root, "RingS", Vector3(-35, ring_y - 0.5, -35), Vector3(35, ring_y, -28), floor_mat)
	_box(root, "RingW", Vector3(-35, ring_y - 0.5, -28), Vector3(-28, ring_y, 28), floor_mat)
	_box(root, "RingE", Vector3(28, ring_y - 0.5, -28), Vector3(35, ring_y, 28), floor_mat)
	# The ring rail stands in two pieces a side, with a four metre doorway in the middle of each,
	# because that is where the stairs to the gallery come up through it.
	for side in [[Vector3(-28, ring_y, 28), Vector3(28, ring_y + 1.0, 28.3)], [Vector3(-28, ring_y, -28.3), Vector3(28, ring_y + 1.0, -28)],
			[Vector3(-28.3, ring_y, -28), Vector3(-28, ring_y + 1.0, 28)], [Vector3(28, ring_y, -28), Vector3(28.3, ring_y + 1.0, 28)]]:
		var min: Vector3 = side[0]
		var max: Vector3 = side[1]
		if absf(max.x - min.x) > absf(max.z - min.z):
			_box(root, "RingRail", min, Vector3(-2.0, max.y, max.z), trim)
			_box(root, "RingRail", Vector3(2.0, min.y, min.z), max, trim)
		else:
			_box(root, "RingRail", min, Vector3(max.x, max.y, -2.0), trim)
			_box(root, "RingRail", Vector3(min.x, min.y, 2.0), max, trim)
	# Gallery (storey two): a square loop round the atrium.
	var gal_y := 10.0
	_box(root, "GalN", Vector3(-22, gal_y - 0.5, 17), Vector3(22, gal_y, 22), floor_mat)
	_box(root, "GalS", Vector3(-22, gal_y - 0.5, -22), Vector3(22, gal_y, -17), floor_mat)
	_box(root, "GalW", Vector3(-22, gal_y - 0.5, -17), Vector3(-17, gal_y, 17), floor_mat)
	_box(root, "GalE", Vector3(17, gal_y - 0.5, -17), Vector3(22, gal_y, 17), floor_mat)
	for side in [-1.0, 1.0]:
		Builder.add_detail(root, "GalleryLip", Vector3(0, gal_y, side * 17.2), Vector3(34.0, 0.3, 0.4), trim)
		Builder.add_detail(root, "GalleryLip", Vector3(side * 17.2, gal_y, 0), Vector3(0.4, 0.3, 34.0), trim)
	# Stairs up the middle of every ring side, to the gallery.
	# Four flights from the ring up to the gallery, each 5 m over a 12 m run, landing on the
	# gallery's own edge rather than under its floor.
	Builder.add_stairs(root, "StairN", Vector3(0, ring_y, 34), Vector3(0, gal_y, 22), 4.0, floor_mat, ["-x", "+x"])
	Builder.add_stairs(root, "StairS", Vector3(0, ring_y, -34), Vector3(0, gal_y, -22), 4.0, floor_mat, ["-x", "+x"])
	Builder.add_stairs(root, "StairW", Vector3(-34, ring_y, 0), Vector3(-22, gal_y, 0), 4.0, floor_mat, ["-z", "+z"])
	Builder.add_stairs(root, "StairE", Vector3(34, ring_y, 0), Vector3(22, gal_y, 0), 4.0, floor_mat, ["-z", "+z"])
	# Top deck over the pit, reached by four bridges from the gallery.
	_box(root, "TopDeck", Vector3(-5, gal_y - 0.5, -5), Vector3(5, gal_y, 5), stone)
	_box(root, "BridgeN", Vector3(-1.5, gal_y - 0.5, 5), Vector3(1.5, gal_y, 17), stone)
	_box(root, "BridgeS", Vector3(-1.5, gal_y - 0.5, -17), Vector3(1.5, gal_y, -5), stone)
	_box(root, "BridgeW", Vector3(-17, gal_y - 0.5, -1.5), Vector3(-5, gal_y, 1.5), stone)
	_box(root, "BridgeE", Vector3(5, gal_y - 0.5, -1.5), Vector3(17, gal_y, 1.5), stone)
	_box(root, "DeckCover", Vector3(2.5, gal_y, -1), Vector3(4.5, gal_y + 1.3, 1), crate)

	# Vault ribs under the roof, and the lamps that do most of the lighting.
	for z in [-24.0, -12.0, 0.0, 12.0, 24.0]:
		Builder.add_detail(root, "RoofRib", Vector3(0, 17.4, z), Vector3(70.0, 1.2, 0.8), trim)
		for side in [-1.0, 1.0]:
			Builder.add_detail(root, "RibHaunch", Vector3(side * 16.0, 16.4, z), Vector3(4.0, 0.8, 0.8), brick)
	for spot in [Vector3(0, 15.0, -20), Vector3(0, 15.0, 20), Vector3(-20, 15.0, 0), Vector3(20, 15.0, 0)]:
		Builder.add_arena_fill(root, spot, Color(0.55, 0.30, 0.95), 20.0)
	for spot in [Vector3(-28, 4.2, 28), Vector3(28, 4.2, -28), Vector3(0, 11.0, 0)]:
		Builder.add_arena_fill(root, spot, Color(0.6, 0.9, 0.8), 10.0)

	# Hall cover and a pair of launch pads up to the ring.
	for pos in [Vector3(-14, 0.7, 14), Vector3(14, 0.7, -14), Vector3(-14, 0.7, -14), Vector3(14, 0.7, 14)]:
		_box(root, "HallCrate", pos - Vector3(1.2, 0.7, 1.2), pos + Vector3(1.2, 0.7, 1.2), crate)
	for pos in [Vector3(22, 0.1, 0), Vector3(-22, 0.1, 0)]:
		Builder._build_jump_pad_mesh(root, pos, violet, trim, Color(0.55, 0.3, 1.0))
	Builder.join_tiles(root, floor_mat, 20.0)

	var spawns := [Vector3(-29, 1.0, -29), Vector3(29, 1.0, 29), Vector3(-29, 1.0, 29), Vector3(29, 1.0, -29),
		Vector3(0, 1.0, 26), Vector3(0, 1.0, -26), Vector3(-26, 1.0, 0), Vector3(26, 1.0, 0)]
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(22, 0.1, 0), "target_deck": Vector3(30, ring_y, 0), "impulse": 14.0},
			{"pos": Vector3(-22, 0.1, 0), "target_deck": Vector3(-30, ring_y, 0), "impulse": 14.0}],
		"ramps": [
			{"entry": Vector3(-7.0, pit_floor + 0.2, -7.0), "landing": Vector3(4.5, pit_floor + 4.2, -7.0)},
			{"entry": Vector3(7.0, pit_floor + 4.2, -7.0), "landing": Vector3(7.0, pit_floor + 8.1, 4.5)},
			{"entry": Vector3(5.5, pit_floor + 8.1, 7.0), "landing": Vector3(9.0, 0.0, 7.0)}],
		# The four flights from the ring up to the gallery are stairs, walked the same test.
		"stairs": [
			{"entry": Vector3(0, ring_y, 34), "landing": Vector3(0, gal_y, 22)},
			{"entry": Vector3(0, ring_y, -34), "landing": Vector3(0, gal_y, -22)},
			{"entry": Vector3(-34, ring_y, 0), "landing": Vector3(-22, gal_y, 0)},
			{"entry": Vector3(34, ring_y, 0), "landing": Vector3(22, gal_y, 0)}],
		# The lower chamber is part of the map, so the lethal line is under it.
		"void_y": pit_floor - 5.0,
		"pickups": [
			{"pos": Vector3(0, 10.8, 0), "kind": "sniper"},
			{"pos": Vector3(0, 0.8, 0), "kind": "health"},
			{"pos": Vector3(-30, 5.8, 31), "kind": "launcher"},
			{"pos": Vector3(30, 5.8, -31), "kind": "launcher"},
			{"pos": Vector3(20, 10.8, 20), "kind": "flak"},
			{"pos": Vector3(-20, 10.8, -20), "kind": "flak"},
			{"pos": Vector3(-28, 0.8, 28), "kind": "health"},
			{"pos": Vector3(28, 0.8, -28), "kind": "health"},
			{"pos": Vector3(28, 0.8, 28), "kind": "ammo"},
			{"pos": Vector3(-28, 0.8, -28), "kind": "ammo"},
			{"pos": Vector3(-20, 0.8, 0), "kind": "shotgun"},
			{"pos": Vector3(20, 0.8, 0), "kind": "shotgun"},
			{"pos": Vector3(0, 0.8, 22), "kind": "ammo"},
			{"pos": Vector3(0, 0.8, -22), "kind": "ammo"},
			{"pos": Vector3(-20, 10.8, 20), "kind": "health"},
			{"pos": Vector3(20, 10.8, -20), "kind": "health"},
			# Down in the pit: the reason to go down there, and the reason to fight your way out.
			{"pos": Vector3(0, pit_floor + 2.0, 0), "kind": "shotgun"},
			{"pos": Vector3(-6, pit_floor + 0.8, 6), "kind": "health"}],
		"portal_spot": Vector3(0, 10.8, 12),
		"weapon_spots": [Vector3(-12, 0.7, 20), Vector3(12, 0.7, -20), Vector3(-31, 5.7, 0),
			Vector3(31, 5.7, 0), Vector3(0, 5.7, 32), Vector3(0, 5.7, -32), Vector3(-12, 0.7, -20), Vector3(12, 0.7, 20),
			Vector3(-4, pit_floor + 0.7, 4), Vector3(4, pit_floor + 0.7, -4)],
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": {
			"c": Vector3(0, 0, 0), "cn": Vector3(0, 0, 13), "cs": Vector3(0, 0, -13),
			"cw": Vector3(-13, 0, 0), "ce": Vector3(13, 0, 0),
			"hn": Vector3(0, 0, 26), "hs": Vector3(0, 0, -26), "hw": Vector3(-26, 0, 0), "he": Vector3(26, 0, 0),
			"dnw_a": Vector3(-21, 0, 27), "dnw_b": Vector3(-27, 0, 21), "rnw": Vector3(-28, 0, 28),
			"dne_a": Vector3(21, 0, 27), "dne_b": Vector3(27, 0, 21), "rne": Vector3(28, 0, 28),
			"dsw_a": Vector3(-21, 0, -27), "dsw_b": Vector3(-27, 0, -21), "rsw": Vector3(-28, 0, -28),
			"dse_a": Vector3(21, 0, -27), "dse_b": Vector3(27, 0, -21), "rse": Vector3(28, 0, -28),
			# Into the pit, and back out along the ramps.
			"pit": Vector3(-4, pit_floor + 0.2, -4), "pit_a": Vector3(7, pit_floor + 4.4, -7),
			"pit_b": Vector3(7, pit_floor + 8.3, 7), "pit_out": Vector3(13, 0.2, 7)
		},
		"nav_edges": [["c", "cn"], ["c", "cs"], ["c", "cw"], ["c", "ce"],
			["cn", "hn"], ["cs", "hs"], ["cw", "hw"], ["ce", "he"],
			["hn", "dnw_a"], ["dnw_a", "rnw"], ["rnw", "dnw_b"], ["dnw_b", "hw"],
			["hn", "dne_a"], ["dne_a", "rne"], ["rne", "dne_b"], ["dne_b", "he"],
			["hs", "dsw_a"], ["dsw_a", "rsw"], ["rsw", "dsw_b"], ["dsw_b", "hw"],
			["hs", "dse_a"], ["dse_a", "rse"], ["rse", "dse_b"], ["dse_b", "he"],
			["cs", "pit"], ["pit", "pit_a"], ["pit_a", "pit_b"], ["pit_b", "pit_out"], ["pit_out", "ce"]],
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED
	}

static func _container(root: Node3D, centre: Vector3, along_x: bool, mat: StandardMaterial3D, stripe: Color) -> void:
	var half := Vector3(6.0, 1.3, 1.3) if along_x else Vector3(1.3, 1.3, 6.0)
	_box(root, "Container", centre - half, centre + half, mat)
	var rib := Vector3(half.x + 0.05, half.y * 0.15, half.z + 0.05)
	_box(root, "ContainerBand", centre + Vector3(0, half.y * 0.55, 0) - rib, centre + Vector3(0, half.y * 0.55, 0) + rib, Builder.neon_material(stripe, 0.8), false)

static func build_yard(root: Node3D) -> Dictionary:
	# A night scrapyard, now 120 m across: four container lanes instead of two, a bigger crane
	# deck, and three decks hanging over the lanes with a walkway joining two of them. The
	# containers, the crane, the mast and the scrapyard air are the map's own; only the size and
	# the height are new.
	var floor_mat := Builder.quake_material("floor")
	var rust := Builder.quake_material("rust")
	var tech := Builder.quake_material("tech")
	var crate := Builder.quake_material("crate")
	var stone := Builder.quake_material("stone")
	var trim := Builder.quake_material("trim")
	var amber := Color(1.0, 0.62, 0.2)
	var teal := Color(0.2, 0.8, 0.8)
	var half := 60

	for x in range(-half, half, 20):
		for z in range(-half, half, 20):
			_box(root, "Ground", Vector3(x, -0.5, z), Vector3(x + 20, 0, z + 20), floor_mat)
	Builder.add_wall(root, "FenceW", "x", -half - 0.5, -half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceE", "x", half - 0.5, half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceS", "z", -half - 0.5, -half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceN", "z", half - 0.5, half + 0.5, -half, half, -1, 7, [], stone)

	# Four rows of containers, stacked one to three high, with crossings between the blocks.
	var colours := [Color(0.62, 0.22, 0.12), Color(0.18, 0.36, 0.5), Color(0.55, 0.45, 0.15), Color(0.3, 0.42, 0.25)]
	var cmats: Array = []
	for c in colours:
		cmats.append(Builder.create_material(c, 0.3, 0.7))
	var n := 0
	for row_z in [-38.0, -14.0, 14.0, 38.0]:
		for block in [[-54.0, -30.0], [-22.0, 4.0], [12.0, 34.0], [40.0, 54.0]]:
			var x := float(block[0]) + 6.0
			while x < float(block[1]) - 5.0:
				var stack := 1 + (n * 7 + int(absf(row_z))) % 3
				# The three deck flights cross these rows at x -46, 0 and 46, and the ramp surface is
				# still below a three-high stack's top where it crosses, so the stack would stand
				# through the ramp and stop anything walking up it. Those stacks are left out.
				if Vector2(x, row_z) not in [Vector2(-48.0, -38.0), Vector2(-4.0, -38.0), Vector2(46.0, 38.0)]:
					for level in range(stack):
						_container(root, Vector3(x, 1.3 + 2.6 * level, row_z), true, cmats[(n + level) % cmats.size()], amber if (n + level) % 2 == 0 else teal)
				n += 1
				x += 12.0
	# A stair of crates up onto each outer block, so the rooftops are reachable.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(root, "StepLow", Vector3(sx * 44 - 1.5, 0, sz * 14.5 - 1.5), Vector3(sx * 44 + 1.5, 1.4, sz * 14.5 + 1.5), crate)
			_box(root, "StepHigh", Vector3(sx * 44 - 1.5, 1.4, sz * 11.0 - 1.2), Vector3(sx * 44 + 1.5, 2.8, sz * 11.0 + 1.2), crate)

	# Crane deck in the middle: reached by two ramps from the west or by pads from the east.
	var deck_y := 5.0
	var deck := 12.0
	_box(root, "CraneDeck", Vector3(-deck, deck_y - 0.5, -deck), Vector3(deck, deck_y, deck), tech)
	for corner in [Vector3(-deck + 0.5, 0, -deck + 0.5), Vector3(deck - 0.5, 0, -deck + 0.5), Vector3(-deck + 0.5, 0, deck - 0.5), Vector3(deck - 0.5, 0, deck - 0.5)]:
		_box(root, "CraneLeg", corner + Vector3(-0.5, 0, -0.5), corner + Vector3(0.5, deck_y - 0.5, 0.5), rust)
	for side in [[Vector3(-deck, deck_y, deck - 0.3), Vector3(deck, deck_y + 1.0, deck)], [Vector3(-deck, deck_y, -deck), Vector3(deck, deck_y + 1.0, -deck + 0.3)], [Vector3(deck - 0.3, deck_y, -deck), Vector3(deck, deck_y + 1.0, deck)]]:
		_box(root, "CraneRail", side[0], side[1], trim)
	_box(root, "CraneCover", Vector3(-2.0, deck_y, -2.0), Vector3(2.0, deck_y + 1.4, 2.0), crate)
	Builder.add_ramp_x(root, "RampA", Vector3(-34, 0, 5), Vector3(-12, deck_y, 5), 4.5, tech)
	Builder.add_ramp_x(root, "RampB", Vector3(-34, 0, -5), Vector3(-12, deck_y, -5), 4.5, tech)
	Builder._build_jump_pad_mesh(root, Vector3(20, 0.1, 5), tech, rust, Color(1.0, 0.6, 0.2))
	Builder._build_jump_pad_mesh(root, Vector3(20, 0.1, -5), tech, rust, Color(1.0, 0.6, 0.2))
	# A tall gantry mast with a light on it, so the middle can be seen from every lane.
	_box(root, "MastN", Vector3(-0.3, deck_y, deck - 0.8), Vector3(0.3, 18, deck - 0.2), rust)
	_box(root, "MastS", Vector3(-0.3, deck_y, -deck + 0.2), Vector3(0.3, 18, -deck + 0.8), rust)
	_box(root, "MastBeam", Vector3(-0.3, 17.4, -deck + 0.2), Vector3(0.3, 18, deck - 0.2), rust, false)
	_strip(root, Vector3(-1.0, 17.2, -10), Vector3(1.0, 17.4, 10), amber)

	# ---------------------------------------------------------------- the decks over the lanes
	# Three substantial decks, at staggered heights and on different sides, plus a walkway that
	# joins two of them. The container blocks stop at x -30, 4, 34 and 40, which leaves three clear
	# lanes up the yard at x -26, 8 and 37: each deck sits at the top of one of them, and its flight
	# rises in two legs (about 18 and 15 degrees) with a landing between, so the climb is walked and
	# not scrambled. The flights land on the deck edge they reach, never under the deck.
	Builder._add_float(root, Vector3(-26, 11, -46), Vector2(12, 12))
	Builder._add_float(root, Vector3(37, 11, 46), Vector2(12, 10))
	Builder._add_float(root, Vector3(8, 11, -46), Vector2(12, 10))
	var flight := [
		[Vector3(-26, 0.1, -4), Vector3(-26, 6.0, -22), Vector3(-26, 11, -40)],
		[Vector3(37, 0.1, 4), Vector3(37, 6.0, 22), Vector3(37, 11, 41)],
		[Vector3(8, 0.1, -14), Vector3(8, 6.0, -30), Vector3(8, 11, -41)],
	]
	var ramps: Array = []
	for route in flight:
		for i in 2:
			Builder.add_ramp(root, "FloatRamp", route[i], route[i + 1], 6.0, tech, trim)
			ramps.append({"entry": route[i], "landing": route[i + 1]})
		# The half-way landing: cover, a sightline over the lanes, and somewhere to turn round.
		var mid: Vector3 = route[1]
		# The landing sits beyond the top of the first flight, not over it: a ramp that runs under
		# a deck finishes against its underside.
		_box(root, "FloatLanding", Vector3(mid.x - 4.5, mid.y - 0.5, mid.z - 3.0), Vector3(mid.x + 4.5, mid.y, mid.z), tech)
		for rail in [-3.0, 0.0]:
			_box(root, "FloatRail", Vector3(mid.x - 4.5, mid.y + 1.0, mid.z + rail), Vector3(mid.x - 4.2, mid.y + 1.8, mid.z + rail + 0.3), trim)
			_box(root, "FloatRail", Vector3(mid.x + 4.2, mid.y + 1.0, mid.z + rail), Vector3(mid.x + 4.5, mid.y + 1.8, mid.z + rail + 0.3), trim)
	# The upper connection: a walkway from the south-west deck across to the middle one.
	Builder.add_ramp_x(root, "UpperWalk", Vector3(-20, 11, -46), Vector3(2, 11, -46), 3.2, tech)
	ramps.append({"entry": Vector3(-20, 11, -46), "landing": Vector3(2, 11, -46)})
	# Two floating platforms off the crane deck: one east of it, reached by an 18 degree ramp off
	# its east edge, and one north over the lane, reached by a 22 degree ramp off the north edge.
	# Each ramp lands on a platform edge, never under a deck (a ramp that ends in a deck finishes
	# against its underside). They are cover above the crane and hang in air the ground never uses.
	Builder._add_float(root, Vector3(25, 7.6, 0), Vector2(10, 8))
	Builder.add_ramp_x(root, "CraneRampE", Vector3(12, deck_y, 0), Vector3(20, 7.6, 0), 4.5, tech)
	ramps.append({"entry": Vector3(12, deck_y, 0), "landing": Vector3(20, 7.6, 0)})
	Builder._add_float(root, Vector3(5, 9.0, -26), Vector2(9, 8))
	Builder.add_ramp(root, "CraneRampN", Vector3(5, deck_y, -12), Vector3(5, 9.0, -22), 4.5, tech)
	ramps.append({"entry": Vector3(5, deck_y, -12), "landing": Vector3(5, 9.0, -22)})
	for pad_at in [Vector3(-26, 0.1, -2), Vector3(37, 0.1, 2), Vector3(8, 0.1, -2)]:
		Builder._build_jump_pad_mesh(root, pad_at, tech, rust, Color(0.9, 0.55, 0.2))

	for pos in [Vector3(0, 8, 0), Vector3(-26, 14, -46), Vector3(37, 14, 46), Vector3(8, 14, -46),
			Vector3(-26, 9, -22), Vector3(37, 9, 22), Vector3(8, 9, -22), Vector3(-38, 6, 38), Vector3(38, 6, -38)]:
		Builder.add_arena_fill(root, pos, amber if pos.y > 7.0 else Color(0.85, 0.75, 0.6), 20.0)
	Builder.join_tiles(root, floor_mat, 20.0)

	var spawns := [Vector3(-52, 1.0, 0), Vector3(52, 1.0, 0), Vector3(0, 1.0, -52), Vector3(0, 1.0, 52),
		Vector3(-44, 1.0, -44), Vector3(44, 1.0, 44), Vector3(-44, 1.0, 44), Vector3(44, 1.0, -44)]
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(20, 0.1, 5), "target_deck": Vector3(8, deck_y, 5), "impulse": 14.0},
			{"pos": Vector3(20, 0.1, -5), "target_deck": Vector3(8, deck_y, -5), "impulse": 14.0},
			{"pos": Vector3(-26, 0.1, -2), "target_deck": Vector3(-26, 11, -44), "impulse": 16.0},
			{"pos": Vector3(37, 0.1, 2), "target_deck": Vector3(37, 11, 44), "impulse": 16.0},
			{"pos": Vector3(8, 0.1, -12), "target_deck": Vector3(8, 11, -44), "impulse": 16.0}],
		"ramps": [{"entry": Vector3(-34, 0, 5), "landing": Vector3(-12, deck_y, 5)},
			{"entry": Vector3(-34, 0, -5), "landing": Vector3(-12, deck_y, -5)}] + ramps,
		"pickups": [
			{"pos": Vector3(0, deck_y + 0.8, 5), "kind": "sniper"},
			{"pos": Vector3(0, deck_y + 0.8, -5), "kind": "launcher"},
			{"pos": Vector3(-26, 11.8, -46), "kind": "launcher"},
			{"pos": Vector3(37, 11.8, 46), "kind": "sniper"},
			{"pos": Vector3(8, 11.8, -46), "kind": "health"},
			{"pos": Vector3(-4, 11.8, -46), "kind": "ammo"},
			{"pos": Vector3(-26, 6.9, -22), "kind": "ammo"},
			{"pos": Vector3(8, 6.9, -22), "kind": "health"},
			{"pos": Vector3(-33, 3.6, 11.0), "kind": "flak"},
			{"pos": Vector3(33, 3.6, -11.0), "kind": "flak"},
			{"pos": Vector3(-52, 0.8, -44), "kind": "health"},
			{"pos": Vector3(52, 0.8, 44), "kind": "health"},
			{"pos": Vector3(0, 0.8, 44), "kind": "ammo"},
			{"pos": Vector3(0, 0.8, -30), "kind": "ammo"},
			{"pos": Vector3(-22, 0.8, 0), "kind": "shotgun"},
			{"pos": Vector3(34, 0.8, 0), "kind": "shotgun"},
			{"pos": Vector3(-22, 0.8, 30), "kind": "health"},
			{"pos": Vector3(22, 0.8, -30), "kind": "health"},
			{"pos": Vector3(22, 0.8, 30), "kind": "ammo"},
			{"pos": Vector3(-22, 0.8, -30), "kind": "ammo"},
			{"pos": Vector3(25, 8.4, 0), "kind": "sniper"},
			{"pos": Vector3(5, 9.8, -26), "kind": "health"}],
		"portal_spot": Vector3(0, deck_y + 0.8, 0),
		"weapon_spots": [Vector3(-33, 3.6, -11.0), Vector3(33, 3.6, 11.0), Vector3(-52, 0.7, 22),
			Vector3(52, 0.7, -22), Vector3(0, 0.7, 14), Vector3(0, 0.7, -14), Vector3(-52, 0.7, -22), Vector3(52, 0.7, 22),
			Vector3(-26, 11.7, -44), Vector3(37, 11.7, 44), Vector3(8, 11.7, -44), Vector3(-11, 11.7, -46),
				Vector3(25, 8.3, 0), Vector3(5, 9.7, -26)],
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": _yard_nodes(),
		"nav_edges": _yard_edges(),
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED
	}

const YARD_X := [-56.0, -26.0, 8.0, 37.0, 56.0]
const YARD_Z := [-52.0, -26.0, 0.0, 26.0, 52.0]

# Every node stands in the open between the container blocks: the blocks start at x = -54, -22,
# 12 and 40, and the lanes between the rows are at z = -26, 0 and 26. Nothing here is placed on a
# container roof, because nothing claims to be walkable there.
static func _yard_nodes() -> Dictionary:
	var nodes := {}
	for i in YARD_X.size():
		for j in YARD_Z.size():
			nodes["n%d_%d" % [i, j]] = Vector3(YARD_X[i], 0, YARD_Z[j])
	# The decks over the lanes, the flights up to them, and the walkway between two of them. Each
	# flight stands in a clear lane and its nodes follow the ramp, not a straight line over the top.
	nodes["sw0"] = Vector3(-26, 0.2, -4)
	nodes["sw1"] = Vector3(-26, 6.2, -22)
	nodes["sw"] = Vector3(-26, 11.2, -44)
	nodes["ne0"] = Vector3(37, 0.2, 4)
	nodes["ne1"] = Vector3(37, 6.2, 22)
	nodes["ne"] = Vector3(37, 11.2, 44)
	nodes["mid0"] = Vector3(8, 0.2, -14)
	nodes["mid1"] = Vector3(8, 6.2, -30)
	nodes["mid"] = Vector3(8, 11.2, -44)
	nodes["walk"] = Vector3(-9, 11.2, -46)
	return nodes

static func _yard_edges() -> Array:
	var edges := []
	for j in YARD_Z.size():
		for i in range(YARD_X.size() - 1):
			edges.append(["n%d_%d" % [i, j], "n%d_%d" % [i + 1, j]])
	for i in YARD_X.size():
		for j in range(YARD_Z.size() - 1):
			edges.append(["n%d_%d" % [i, j], "n%d_%d" % [i, j + 1]])
	# Ground to each flight, the flights, and the walkway along the top.
	edges.append(["n1_2", "sw0"])
	edges.append(["sw0", "sw1"])
	edges.append(["sw1", "sw"])
	edges.append(["n3_2", "ne0"])
	edges.append(["ne0", "ne1"])
	edges.append(["ne1", "ne"])
	edges.append(["n2_2", "mid0"])
	edges.append(["mid0", "mid1"])
	edges.append(["mid1", "mid"])
	edges.append(["sw", "walk"])
	edges.append(["walk", "mid"])
	return edges

# ------------------------------------------------------------------ stone quarry
# The largest arena: a 120 m quarry floor with open ground on every side and a stone plateau in the
# middle, 4 m up, reached by four ramps (one from each side, about 12 degrees each). Pillars on the
# plateau are the cover; the plateau's edge is the only high ground, so every fight is on the floor
# or on the plateau, and the bots walk the ramps as the nav graph says they should.

const QUARRY_EDGE := 56.0
const QUARRY_TOP := 4.0
const QUARRY_TOP_EDGE := 22.0   # the plateau's half-width

static func build_quarry(root: Node3D) -> Dictionary:
	var floor_mat := Builder.quake_material("floor")
	var stone := Builder.quake_material("stone")
	var rust := Builder.quake_material("rust")
	var trim := Builder.quake_material("trim")
	var half := 60
	for x in range(-half, half, 20):
		for z in range(-half, half, 20):
			_box(root, "Ground", Vector3(x, -0.5, z), Vector3(x + 20, 0, z + 20), floor_mat)
	Builder.add_wall(root, "FenceW", "x", -half - 0.5, -half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceE", "x", half - 0.5, half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceS", "z", -half - 0.5, -half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceN", "z", half - 0.5, half + 0.5, -half, half, -1, 7, [], stone)

	# The plateau, its four ramps and the pillars on it.
	_box(root, "Plateau", Vector3(-22, -0.5, -22), Vector3(22, QUARRY_TOP, 22), stone)
	var ramps: Array = [
		{"entry": Vector3(0, 0, -40), "landing": Vector3(0, QUARRY_TOP, -22)},
		{"entry": Vector3(0, 0, 40), "landing": Vector3(0, QUARRY_TOP, 22)},
		{"entry": Vector3(-40, 0, 0), "landing": Vector3(-22, QUARRY_TOP, 0)},
		{"entry": Vector3(40, 0, 0), "landing": Vector3(22, QUARRY_TOP, 0)},
	]
	for route in ramps:
		var entry: Vector3 = route.entry
		var landing: Vector3 = route.landing
		if absf(entry.z) > absf(entry.x):
			Builder.add_ramp(root, "QuarryRamp", entry, landing, 6.0, stone, trim)
		else:
			Builder.add_ramp_x(root, "QuarryRamp", entry, landing, 6.0, stone)
	for p in [Vector3(-12, 0, -12), Vector3(12, 0, -12), Vector3(-12, 0, 12), Vector3(12, 0, 12)]:
		_box(root, "Pillar", Vector3(p.x - 1.5, QUARRY_TOP, p.z - 1.5), Vector3(p.x + 1.5, 8.0, p.z + 1.5), rust)
	for pos in [Vector3(-30, 6, -30), Vector3(30, 6, 30), Vector3(0, 9, 0)]:
		Builder.add_arena_fill(root, pos, Color(1.0, 0.82, 0.6), 30.0)
	Builder.join_tiles(root, floor_mat, 20.0)

	var spawns := [Vector3(-50, 1.0, -50), Vector3(50, 1.0, 50), Vector3(-50, 1.0, 50), Vector3(50, 1.0, -50),
		Vector3(0, 1.0, -50), Vector3(0, 1.0, 50), Vector3(-50, 1.0, 0), Vector3(50, 1.0, 0)]
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [],
		"ramps": ramps,
		"pickups": [
			{"pos": Vector3(0, QUARRY_TOP + 0.8, -6), "kind": "sniper"},
			{"pos": Vector3(0, QUARRY_TOP + 0.8, 6), "kind": "launcher"},
			{"pos": Vector3(-16, QUARRY_TOP + 0.8, -16), "kind": "flak"},
			{"pos": Vector3(16, QUARRY_TOP + 0.8, 16), "kind": "health"},
			{"pos": Vector3(-44, 0.8, 44), "kind": "ammo"},
			{"pos": Vector3(44, 0.8, -44), "kind": "health"},
			{"pos": Vector3(-30, 0.8, -30), "kind": "shotgun"},
			{"pos": Vector3(30, 0.8, 30), "kind": "shotgun"},
			{"pos": Vector3(-52, 0.8, 0), "kind": "ammo"},
			{"pos": Vector3(52, 0.8, 0), "kind": "ammo"},
			{"pos": Vector3(0, 0.8, -50), "kind": "flak"},
			{"pos": Vector3(0, 0.8, 50), "kind": "flak"},
		],
		"portal_spot": Vector3(0, QUARRY_TOP + 0.8, 0),
		"weapon_spots": [Vector3(-14, 0.7, -30), Vector3(14, 0.7, 30), Vector3(-30, 0.7, 14), Vector3(30, 0.7, -14),
			Vector3(0, QUARRY_TOP + 0.7, 0), Vector3(-40, 0.7, -40), Vector3(40, 0.7, 40), Vector3(-44, 0.7, 0)],
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": _quarry_nodes(),
		"nav_edges": _quarry_edges(),
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED
	}

# The ring of ground nodes, the feet of the four ramps, and a 3x3 grid on the plateau. Every edge
# runs in the open or up a ramp; none crosses the plateau's footprint at ground level.
static func _quarry_nodes() -> Dictionary:
	var e := QUARRY_EDGE
	var nodes := {
		"ne": Vector3(e, 0.2, -e), "se": Vector3(e, 0.2, e), "sw": Vector3(-e, 0.2, e), "nw": Vector3(-e, 0.2, -e),
		"n": Vector3(0, 0.2, -e), "s": Vector3(0, 0.2, e), "w": Vector3(-e, 0.2, 0), "e": Vector3(e, 0.2, 0),
		"fN": Vector3(0, 0.2, -44), "fS": Vector3(0, 0.2, 44), "fW": Vector3(-44, 0.2, 0), "fE": Vector3(44, 0.2, 0),
		# Ground nodes at the plateau corners: a bot on the floor picks one of these, not a node on top.
		"cne": Vector3(26, 0.2, -26), "cse": Vector3(26, 0.2, 26), "csw": Vector3(-26, 0.2, 26), "cnw": Vector3(-26, 0.2, -26),
	}
	# Ground nodes along each plateau edge. A bot beside the plateau must start from one of these:
	# a plateau node is nearer in plan but cannot be reached on foot from the ground.
	var edge := QUARRY_TOP_EDGE
	nodes["gN_w"] = Vector3(-14, 0.2, -edge - 4.0)
	nodes["gN_e"] = Vector3(14, 0.2, -edge - 4.0)
	nodes["gS_w"] = Vector3(-14, 0.2, edge + 4.0)
	nodes["gS_e"] = Vector3(14, 0.2, edge + 4.0)
	nodes["gW_n"] = Vector3(-edge - 4.0, 0.2, -14)
	nodes["gW_s"] = Vector3(-edge - 4.0, 0.2, 14)
	nodes["gE_n"] = Vector3(edge + 4.0, 0.2, -14)
	nodes["gE_s"] = Vector3(edge + 4.0, 0.2, 14)
	for i in 3:
		for j in 3:
			nodes["p%d_%d" % [i, j]] = Vector3(-14 + 14 * i, QUARRY_TOP + 0.2, -14 + 14 * j)
	return nodes

static func _quarry_edges() -> Array:
	var edges := [
		["nw", "n"], ["n", "ne"], 		["ne", "e"], ["e", "se"], ["se", "s"], ["s", "sw"], ["sw", "w"], ["w", "nw"],
		["cne", "ne"], ["cne", "n"], ["cne", "e"], ["cse", "se"], ["cse", "s"], ["cse", "e"],
		["csw", "sw"], ["csw", "s"], ["csw", "w"], ["cnw", "nw"], ["cnw", "n"], ["cnw", "w"],
		["gN_w", "gN_e"], ["gN_w", "fN"], ["gN_e", "fN"], ["gN_w", "cnw"], ["gN_e", "cne"],
		["gS_w", "gS_e"], ["gS_w", "fS"], ["gS_e", "fS"], ["gS_w", "csw"], ["gS_e", "cse"],
		["gW_n", "gW_s"], ["gW_n", "fW"], ["gW_s", "fW"], ["gW_n", "cnw"], ["gW_s", "csw"],
		["gE_n", "gE_s"], ["gE_n", "fE"], ["gE_s", "fE"], ["gE_n", "cne"], ["gE_s", "cse"],
		["n", "fN"], ["fN", "p1_0"], ["s", "fS"], ["fS", "p1_2"], ["w", "fW"], ["fW", "p0_1"], ["e", "fE"], ["fE", "p2_1"],
	]
	for i in 3:
		for j in 3:
			if i < 2:
				edges.append(["p%d_%d" % [i, j], "p%d_%d" % [i + 1, j]])
			if j < 2:
				edges.append(["p%d_%d" % [i, j], "p%d_%d" % [i, j + 1]])
	return edges
