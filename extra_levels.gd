extends RefCounted
# Two more arenas, both original layouts.
#   5  HELIX STATION: an industrial atrium. A pit in the middle, a catwalk ring one storey up,
#      a gallery above that and a crossing at the top. Rooms in the four corners.
#   6  SALVAGE YARD: a night scrapyard. Container lanes, a crane deck and a loading ramp.

const Builder := preload("res://arena_builder.gd")
const Deadhall := preload("res://deadhall_level.gd")

const STATION := 5
const YARD := 6

static func grade(choice: int) -> Dictionary:
	if choice == STATION:
		return {
			"sky_energy": 0.6, "ambient": Color(0.46, 0.5, 0.56),
			"fog": Color(0.06, 0.075, 0.1), "fog_density": 0.003,
			"light_a": Color(0.7, 0.8, 0.95), "light_energy": 1.2, "exposure": 1.1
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
	var floor_mat := Builder.quake_material("floor")
	var tech := Builder.quake_material("tech")
	var rust := Builder.quake_material("rust")
	var trim := Builder.quake_material("trim")
	var crate := Builder.quake_material("crate")
	var stone := Builder.quake_material("stone")
	var cyan := Color(0.2, 0.85, 1.0)
	var amber := Color(1.0, 0.6, 0.15)

	# Ground floor with a square pit in the middle (falling in is fatal below y -5).
	var pit := 9.0
	_box(root, "FloorN", Vector3(-35, -0.5, pit), Vector3(35, 0, 35), floor_mat)
	_box(root, "FloorS", Vector3(-35, -0.5, -35), Vector3(35, 0, -pit), floor_mat)
	_box(root, "FloorW", Vector3(-35, -0.5, -pit), Vector3(-pit, 0, pit), floor_mat)
	_box(root, "FloorE", Vector3(pit, -0.5, -pit), Vector3(35, 0, pit), floor_mat)
	_box(root, "PitFloor", Vector3(-pit, -9, -pit), Vector3(pit, -8.5, pit), tech, false)
	for edge in [0.0, 1.0]:
		var sign_e := -1.0 if edge == 0.0 else 1.0
		_strip(root, Vector3(sign_e * pit - 0.1, 0.02, -pit), Vector3(sign_e * pit + 0.1, 0.12, pit), cyan)
		_strip(root, Vector3(-pit, 0.02, sign_e * pit - 0.1), Vector3(pit, 0.12, sign_e * pit + 0.1), cyan)
	# Two crossings over the pit.
	_box(root, "CrossX", Vector3(-pit, -0.5, -1.5), Vector3(pit, 0.0, 1.5), rust)
	_box(root, "CrossZ", Vector3(-1.5, -0.5, -pit), Vector3(1.5, 0.0, pit), rust)

	# Shell and roof.
	Builder.add_wall(root, "WallW", "x", -35.5, -34.5, -35, 35, -1, 18, [], stone)
	Builder.add_wall(root, "WallE", "x", 34.5, 35.5, -35, 35, -1, 18, [], stone)
	Builder.add_wall(root, "WallS", "z", -35.5, -34.5, -35, 35, -1, 18, [], stone)
	Builder.add_wall(root, "WallN", "z", 34.5, 35.5, -35, 35, -1, 18, [], stone)
	_box(root, "Roof", Vector3(-36, 18, -36), Vector3(36, 18.5, 36), tech)

	# Corner rooms: walls at 21, each with a door onto both halls. Their roofs are the ring catwalk.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x0 := minf(sx * 21.0, sx * 35.0)
			var x1 := maxf(sx * 21.0, sx * 35.0)
			var z0 := minf(sz * 21.0, sz * 35.0)
			var z1 := maxf(sz * 21.0, sz * 35.0)
			var d := 24.0 if sz > 0.0 else -30.0
			Builder.add_wall(root, "RoomWallX", "x", sx * 21.0 - 0.4, sx * 21.0 + 0.4, minf(sz * 21.0, sz * 35.0), maxf(sz * 21.0, sz * 35.0), -1, 4.5, [{"lo": minf(d, d + 6.0), "hi": maxf(d, d + 6.0), "top": 3.6}], tech)
			var e := 24.0 if sx > 0.0 else -30.0
			Builder.add_wall(root, "RoomWallZ", "z", sz * 21.0 - 0.4, sz * 21.0 + 0.4, minf(sx * 21.0, sx * 35.0), maxf(sx * 21.0, sx * 35.0), -1, 4.5, [{"lo": minf(e, e + 6.0), "hi": maxf(e, e + 6.0), "top": 3.6}], tech)
			_box(root, "RoomCrate", Vector3(sx * 31.0 - 1.0, 0, sz * 31.0 - 1.0), Vector3(sx * 31.0 + 1.0, 1.6, sz * 31.0 + 1.0), crate)
			_box(root, "RoomLamp", Vector3(x0 + 2.0, 4.1, z0 + 2.0), Vector3(x1 - 2.0, 4.3, z0 + 2.4), Builder.neon_material(amber, 2.0), false)
			Builder.add_arena_fill(root, Vector3(sx * 28.0, 3.2, sz * 28.0), amber, 12.0)
	# Ring catwalk (storey one), a 7 m band round the edge with a low rail.
	var ring_y := 5.0
	_box(root, "RingN", Vector3(-35, ring_y - 0.5, 28), Vector3(35, ring_y, 35), tech)
	_box(root, "RingS", Vector3(-35, ring_y - 0.5, -35), Vector3(35, ring_y, -28), tech)
	_box(root, "RingW", Vector3(-35, ring_y - 0.5, -28), Vector3(-28, ring_y, 28), tech)
	_box(root, "RingE", Vector3(28, ring_y - 0.5, -28), Vector3(35, ring_y, 28), tech)
	for side in [[Vector3(-28, ring_y, 28), Vector3(28, ring_y + 1.0, 28.3)], [Vector3(-28, ring_y, -28.3), Vector3(28, ring_y + 1.0, -28)],
			[Vector3(-28.3, ring_y, -28), Vector3(-28, ring_y + 1.0, 28)], [Vector3(28, ring_y, -28), Vector3(28.3, ring_y + 1.0, 28)]]:
		_box(root, "RingRail", side[0], side[1], trim)
	# Gallery (storey two): a square loop round the atrium.
	var gal_y := 10.0
	_box(root, "GalN", Vector3(-22, gal_y - 0.5, 17), Vector3(22, gal_y, 22), tech)
	_box(root, "GalS", Vector3(-22, gal_y - 0.5, -22), Vector3(22, gal_y, -17), tech)
	_box(root, "GalW", Vector3(-22, gal_y - 0.5, -17), Vector3(-17, gal_y, 17), tech)
	_box(root, "GalE", Vector3(17, gal_y - 0.5, -17), Vector3(22, gal_y, 17), tech)
	_strip(root, Vector3(-17, gal_y, -17), Vector3(17, gal_y + 0.1, -16.8), cyan)
	_strip(root, Vector3(-17, gal_y, 16.8), Vector3(17, gal_y + 0.1, 17), cyan)
	# Stairs up the middle of every ring side, to the gallery.
	Builder.add_stairs(root, "StairN", Vector3(0, ring_y, 30), Vector3(0, gal_y, 20), 4.0, tech, ["-x", "+x"])
	Builder.add_stairs(root, "StairS", Vector3(0, ring_y, -30), Vector3(0, gal_y, -20), 4.0, tech, ["-x", "+x"])
	Builder.add_stairs(root, "StairW", Vector3(-30, ring_y, 0), Vector3(-20, gal_y, 0), 4.0, tech, ["-z", "+z"])
	Builder.add_stairs(root, "StairE", Vector3(30, ring_y, 0), Vector3(20, gal_y, 0), 4.0, tech, ["-z", "+z"])
	# Top deck over the pit, reached by four bridges from the gallery.
	_box(root, "TopDeck", Vector3(-5, gal_y - 0.5, -5), Vector3(5, gal_y, 5), rust)
	_box(root, "BridgeN", Vector3(-1.5, gal_y - 0.5, 5), Vector3(1.5, gal_y, 17), rust)
	_box(root, "BridgeS", Vector3(-1.5, gal_y - 0.5, -17), Vector3(1.5, gal_y, -5), rust)
	_box(root, "BridgeW", Vector3(-17, gal_y - 0.5, -1.5), Vector3(-5, gal_y, 1.5), rust)
	_box(root, "BridgeE", Vector3(5, gal_y - 0.5, -1.5), Vector3(17, gal_y, 1.5), rust)
	_box(root, "DeckCover", Vector3(2.5, gal_y, -1), Vector3(4.5, gal_y + 1.3, 1), crate)
	# Hall cover and a pair of launch pads up to the ring.
	for pos in [Vector3(-14, 0.7, 14), Vector3(14, 0.7, -14), Vector3(-14, 0.7, -14), Vector3(14, 0.7, 14)]:
		_box(root, "HallCrate", pos - Vector3(1.2, 0.7, 1.2), pos + Vector3(1.2, 0.7, 1.2), crate)
	Builder._build_jump_pad_mesh(root, Vector3(22, 0.1, 0), tech, rust, Color(0.2, 0.7, 1.0))
	Builder._build_jump_pad_mesh(root, Vector3(-22, 0.1, 0), tech, rust, Color(0.2, 0.7, 1.0))
	for pos in [Vector3(0, 9, 0), Vector3(0, 14, 0), Vector3(-26, 8, 0), Vector3(26, 8, 0), Vector3(0, 8, 26), Vector3(0, 8, -26)]:
		Builder.add_arena_fill(root, pos, cyan, 16.0)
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
		"ramps": [],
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
			{"pos": Vector3(20, 10.8, -20), "kind": "health"}
		],
		"portal_spot": Vector3(0, 10.8, 12),
		"weapon_spots": [Vector3(-12, 0.7, 20), Vector3(12, 0.7, -20), Vector3(-31, 5.7, 0),
			Vector3(31, 5.7, 0), Vector3(0, 5.7, 32), Vector3(0, 5.7, -32), Vector3(-12, 0.7, -20), Vector3(12, 0.7, 20)],
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": {
			"c": Vector3(0, 0, 0), "cn": Vector3(0, 0, 13), "cs": Vector3(0, 0, -13),
			"cw": Vector3(-13, 0, 0), "ce": Vector3(13, 0, 0),
			"hn": Vector3(0, 0, 26), "hs": Vector3(0, 0, -26), "hw": Vector3(-26, 0, 0), "he": Vector3(26, 0, 0),
			"dnw_a": Vector3(-21, 0, 27), "dnw_b": Vector3(-27, 0, 21), "rnw": Vector3(-28, 0, 28),
			"dne_a": Vector3(21, 0, 27), "dne_b": Vector3(27, 0, 21), "rne": Vector3(28, 0, 28),
			"dsw_a": Vector3(-21, 0, -27), "dsw_b": Vector3(-27, 0, -21), "rsw": Vector3(-28, 0, -28),
			"dse_a": Vector3(21, 0, -27), "dse_b": Vector3(27, 0, -21), "rse": Vector3(28, 0, -28)
		},
		"nav_edges": [["c", "cn"], ["c", "cs"], ["c", "cw"], ["c", "ce"],
			["cn", "hn"], ["cs", "hs"], ["cw", "hw"], ["ce", "he"],
			["hn", "dnw_a"], ["dnw_a", "rnw"], ["rnw", "dnw_b"], ["dnw_b", "hw"],
			["hn", "dne_a"], ["dne_a", "rne"], ["rne", "dne_b"], ["dne_b", "he"],
			["hs", "dsw_a"], ["dsw_a", "rsw"], ["rsw", "dsw_b"], ["dsw_b", "hw"],
			["hs", "dse_a"], ["dse_a", "rse"], ["rse", "dse_b"], ["dse_b", "he"]],
		"bot_speed": Deadhall.BOT_SPEED, "bot_strafe_speed": Deadhall.BOT_STRAFE_SPEED
	}

# ------------------------------------------------------------------- salvage yard

static func _container(root: Node3D, centre: Vector3, along_x: bool, mat: StandardMaterial3D, stripe: Color) -> void:
	var half := Vector3(6.0, 1.3, 1.3) if along_x else Vector3(1.3, 1.3, 6.0)
	_box(root, "Container", centre - half, centre + half, mat)
	var rib := Vector3(half.x + 0.05, half.y * 0.15, half.z + 0.05)
	_box(root, "ContainerBand", centre + Vector3(0, half.y * 0.55, 0) - rib, centre + Vector3(0, half.y * 0.55, 0) + rib, Builder.neon_material(stripe, 0.8), false)

static func build_yard(root: Node3D) -> Dictionary:
	var floor_mat := Builder.quake_material("floor")
	var rust := Builder.quake_material("rust")
	var tech := Builder.quake_material("tech")
	var crate := Builder.quake_material("crate")
	var stone := Builder.quake_material("stone")
	var trim := Builder.quake_material("trim")
	var amber := Color(1.0, 0.62, 0.2)
	var teal := Color(0.2, 0.8, 0.8)

	for x in range(-40, 40, 20):
		for z in range(-40, 40, 20):
			_box(root, "Ground", Vector3(x, -0.5, z), Vector3(x + 20, 0, z + 20), floor_mat)
	Builder.add_wall(root, "FenceW", "x", -40.5, -39.5, -40, 40, -1, 7, [], stone)
	Builder.add_wall(root, "FenceE", "x", 39.5, 40.5, -40, 40, -1, 7, [], stone)
	Builder.add_wall(root, "FenceS", "z", -40.5, -39.5, -40, 40, -1, 7, [], stone)
	Builder.add_wall(root, "FenceN", "z", 39.5, 40.5, -40, 40, -1, 7, [], stone)

	# Two rows of containers, stacked one to three high, with crossings between the blocks.
	var colours := [Color(0.62, 0.22, 0.12), Color(0.18, 0.36, 0.5), Color(0.55, 0.45, 0.15), Color(0.3, 0.42, 0.25)]
	var cmats: Array = []
	for c in colours:
		cmats.append(Builder.create_material(c, 0.3, 0.7))
	var n := 0
	for row_z in [-14.0, 14.0]:
		for block in [[-34.0, -20.0], [-10.0, 10.0], [20.0, 34.0]]:
			var x := float(block[0]) + 6.0
			while x < float(block[1]) - 5.0:
				var stack := 1 + (n * 7 + int(absf(row_z))) % 3
				for level in range(stack):
					_container(root, Vector3(x, 1.3 + 2.6 * level, row_z), true, cmats[(n + level) % cmats.size()], amber if (n + level) % 2 == 0 else teal)
				n += 1
				x += 12.0
	# A stair of crates up onto each outer block, so the rooftops are reachable.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(root, "StepLow", Vector3(sx * 27 - 1.5, 0, sz * 10.5 - 1.5), Vector3(sx * 27 + 1.5, 1.4, sz * 10.5 + 1.5), crate)
			_box(root, "StepHigh", Vector3(sx * 27 - 1.5, 1.4, sz * 8.2 - 1.2), Vector3(sx * 27 + 1.5, 2.8, sz * 8.2 + 1.2), crate)

	# Crane deck in the middle: reached by two ramps from the west or by pads from the east.
	var deck_y := 4.5
	_box(root, "CraneDeck", Vector3(-8, deck_y - 0.5, -8), Vector3(8, deck_y, 8), tech)
	for corner in [Vector3(-7.5, 0, -7.5), Vector3(7.5, 0, -7.5), Vector3(-7.5, 0, 7.5), Vector3(7.5, 0, 7.5)]:
		_box(root, "CraneLeg", corner + Vector3(-0.5, 0, -0.5), corner + Vector3(0.5, deck_y - 0.5, 0.5), rust)
	for side in [[Vector3(-8, deck_y, 7.7), Vector3(8, deck_y + 1.0, 8)], [Vector3(-8, deck_y, -8), Vector3(8, deck_y + 1.0, -7.7)], [Vector3(7.7, deck_y, -8), Vector3(8, deck_y + 1.0, 8)]]:
		_box(root, "CraneRail", side[0], side[1], trim)
	_box(root, "CraneCover", Vector3(-1.5, deck_y, -1.5), Vector3(1.5, deck_y + 1.3, 1.5), crate)
	Builder.add_ramp_x(root, "RampA", Vector3(-24, 0, 4), Vector3(-8, deck_y, 4), 4.0, tech)
	Builder.add_ramp_x(root, "RampB", Vector3(-24, 0, -4), Vector3(-8, deck_y, -4), 4.0, tech)
	Builder._build_jump_pad_mesh(root, Vector3(14, 0.1, 4), tech, rust, Color(1.0, 0.6, 0.2))
	Builder._build_jump_pad_mesh(root, Vector3(14, 0.1, -4), tech, rust, Color(1.0, 0.6, 0.2))
	# A tall gantry mast with a light on it, so the middle can be seen from every lane.
	_box(root, "MastN", Vector3(-0.3, deck_y, 7.2), Vector3(0.3, 15, 7.8), rust)
	_box(root, "MastS", Vector3(-0.3, deck_y, -7.8), Vector3(0.3, 15, -7.2), rust)
	_box(root, "MastBeam", Vector3(-0.3, 14.4, -7.8), Vector3(0.3, 15, 7.8), rust, false)
	_strip(root, Vector3(-1.0, 14.2, -6), Vector3(1.0, 14.4, 6), amber)
	for pos in [Vector3(0, 8, 0), Vector3(-26, 6, -26), Vector3(26, 6, 26), Vector3(-26, 6, 26), Vector3(26, 6, -26), Vector3(0, 6, 28), Vector3(0, 6, -28)]:
		Builder.add_arena_fill(root, pos, amber if pos.y > 7.0 else Color(0.85, 0.75, 0.6), 18.0)
	Builder.join_tiles(root, floor_mat, 20.0)

	var spawns := [Vector3(-36, 1.0, 0), Vector3(36, 1.0, 0), Vector3(0, 1.0, -36), Vector3(0, 1.0, 36),
		Vector3(-30, 1.0, -30), Vector3(30, 1.0, 30), Vector3(-30, 1.0, 30), Vector3(30, 1.0, -30)]
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(14, 0.1, 4), "target_deck": Vector3(4, deck_y, 4), "impulse": 14.0},
			{"pos": Vector3(14, 0.1, -4), "target_deck": Vector3(4, deck_y, -4), "impulse": 14.0}],
		"ramps": [{"entry": Vector3(-24, 0, 4), "landing": Vector3(-8, deck_y, 4)},
			{"entry": Vector3(-24, 0, -4), "landing": Vector3(-8, deck_y, -4)}],
		"pickups": [
			{"pos": Vector3(0, 5.3, 4), "kind": "sniper"},
			{"pos": Vector3(0, 5.3, -4), "kind": "launcher"},
			{"pos": Vector3(-27, 3.6, 8.2), "kind": "flak"},
			{"pos": Vector3(27, 3.6, -8.2), "kind": "flak"},
			{"pos": Vector3(-36, 0.8, -30), "kind": "health"},
			{"pos": Vector3(36, 0.8, 30), "kind": "health"},
			{"pos": Vector3(0, 0.8, 30), "kind": "ammo"},
			{"pos": Vector3(0, 0.8, -30), "kind": "ammo"},
			{"pos": Vector3(-15, 0.8, 0), "kind": "shotgun"},
			{"pos": Vector3(24, 0.8, 0), "kind": "shotgun"},
			{"pos": Vector3(-15, 0.8, 24), "kind": "health"},
			{"pos": Vector3(15, 0.8, -24), "kind": "health"},
			{"pos": Vector3(15, 0.8, 24), "kind": "ammo"},
			{"pos": Vector3(-15, 0.8, -24), "kind": "ammo"}
		],
		"portal_spot": Vector3(0, 5.3, 0),
		"weapon_spots": [Vector3(-27, 3.6, -8.2), Vector3(27, 3.6, 8.2), Vector3(-34, 0.7, 20),
			Vector3(34, 0.7, -20), Vector3(0, 0.7, 10.5), Vector3(0, 0.7, -10.5), Vector3(-34, 0.7, -20), Vector3(34, 0.7, 20)],
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": _yard_nodes(),
		"nav_edges": _yard_edges(),
		"bot_speed": Deadhall.BOT_SPEED, "bot_strafe_speed": Deadhall.BOT_STRAFE_SPEED
	}

const YARD_X := [-34.0, -15.0, 0.0, 15.0, 34.0]
const YARD_Z := [-30.0, 0.0, 30.0]

static func _yard_nodes() -> Dictionary:
	var nodes := {}
	for i in YARD_X.size():
		for j in YARD_Z.size():
			nodes["n%d_%d" % [i, j]] = Vector3(YARD_X[i], 0, YARD_Z[j])
	return nodes

static func _yard_edges() -> Array:
	var edges := []
	for j in YARD_Z.size():
		for i in range(YARD_X.size() - 1):
			edges.append(["n%d_%d" % [i, j], "n%d_%d" % [i + 1, j]])
	# Only the crossings at x = -15 and x = 15 are open between the lanes.
	for i in [1, 3]:
		for j in range(YARD_Z.size() - 1):
			edges.append(["n%d_%d" % [i, j], "n%d_%d" % [i, j + 1]])
	return edges
