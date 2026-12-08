extends RefCounted

const Builder := preload("res://arena_builder.gd")
const Textures := preload("res://texture_factory.gd")

const LAVA_DAMAGE := 12
const LAVA_TICK := 0.5
const LAVA_FIRST_DELAY := 0.25
const LAVA_SURFACE_Y := -2.0
const LAVA_FLOOR_Y := -3.5
const LAVA_IN_Y := -1.7
const LAVA_RECT := Rect2(23, -6, 10, 12)
const SPAWN_MIN_DISTANCE := 8.0
const SPAWN_LIFT := 0.3
const FLOOR_SNAP := 0.3
const NAV_REACH := 1.0
const NAV_REPLAN := 0.5
const NAV_STUCK_TIME := 1.2
const NAV_BLOCK_TIME := 6.0
const NAV_UNSTICK_TIME := 6.0
const ENGAGE_MAX_DY := 2.5
const ENGAGE_RANGE := 18.0
const BOT_SPEED := 5.6
const BOT_STRAFE_SPEED := 6.4
const BOT_ESCAPE_SPEED := 6.0

static func grade() -> Dictionary:
	return {
		"sky_energy": 0.78, "ambient": Color(0.48, 0.52, 0.40),
		"fog": Color(0.13, 0.142, 0.093), "fog_density": 0.002,
		"light_a": Color(0.53, 0.156, 0.07), "light_b": Color(0.94, 0.28, 0.07),
		"light_energy": 1.25, "exposure": 1.08
	}

static func _box(root: Node3D, name: String, minv: Vector3, maxv: Vector3, material: StandardMaterial3D, collide: bool = true) -> void:
	Builder.add_brush(root, name, minv, maxv, material, collide)

static func build(root: Node3D) -> Dictionary:
	var floor_mat := Builder.quake_material("floor")
	var stone := Builder.quake_material("stone")
	var brick := Builder.quake_material("brick")
	var rust := Builder.quake_material("rust")
	var tech := Builder.quake_material("tech")
	var wood := Builder.quake_material("wood")
	var crate := Builder.quake_material("crate")
	var trim := Builder.quake_material("trim")
	var lava := Builder.quake_material("lava")
	var slime := Builder.quake_material("slime")
	var ceiling := Builder.quake_material("stone", Color(0.6, 0.6, 0.6))

	# Continuous flagstone floor, clipped exactly to the lava trench bounds.
	for x in range(-40, 40, 5):
		for z in range(-40, 40, 5):
			var x0 := float(x)
			var x1 := float(x + 5)
			var z0 := float(z)
			var z1 := float(z + 5)
			if x0 < 20.0 and x1 > 10.0 and z0 < 35.0 and z1 > -35.0:
				continue
			var ix0 := maxf(x0, LAVA_RECT.position.x)
			var ix1 := minf(x1, LAVA_RECT.end.x)
			var iz0 := maxf(z0, LAVA_RECT.position.y)
			var iz1 := minf(z1, LAVA_RECT.end.y)
			if ix0 >= ix1 or iz0 >= iz1:
				_box(root, "FlagstoneFloor", Vector3(x0, -0.5, z0), Vector3(x1, 0, z1), floor_mat)
				continue
			if x0 < ix0:
				_box(root, "FlagstoneFloor", Vector3(x0, -0.5, z0), Vector3(ix0, 0, z1), floor_mat)
			if ix1 < x1:
				_box(root, "FlagstoneFloor", Vector3(ix1, -0.5, z0), Vector3(x1, 0, z1), floor_mat)
			if z0 < iz0:
				_box(root, "FlagstoneFloor", Vector3(ix0, -0.5, z0), Vector3(ix1, 0, iz0), floor_mat)
			if iz1 < z1:
				_box(root, "FlagstoneFloor", Vector3(ix0, -0.5, iz1), Vector3(ix1, 0, z1), floor_mat)
	# Solid sides retain the trench walls while leaving its bridge open above.
	_box(root, "PitWallX", Vector3(22.5, -3.5, -6), Vector3(23, 0, 6), rust)
	_box(root, "PitWallX", Vector3(33, -3.5, -6), Vector3(33.5, 0, 6), rust)
	_box(root, "PitWallZ", Vector3(23, -3.5, -6.5), Vector3(33, 0, -6), rust)
	_box(root, "PitWallZ", Vector3(23, -3.5, 6), Vector3(33, 0, 6.5), rust)
	_box(root, "LavaBed", Vector3(23, LAVA_FLOOR_Y - 0.2, -6), Vector3(33, LAVA_FLOOR_Y, 6), lava)
	_box(root, "SlimeChannelBed", Vector3(10, -3.5, -35), Vector3(20, -3.0, 35), floor_mat)
	_box(root, "SlimeChannel", Vector3(12, -2.95, -31), Vector3(19, -2.8, 31), slime, false)
	_box(root, "SlimeChannelWall", Vector3(10, -3.0, -35), Vector3(10.5, 0, 35), stone)
	_box(root, "SlimeChannelWall", Vector3(19.5, -3.0, -35), Vector3(20, 0, 35), stone)
	_box(root, "SlimeChannelEnd", Vector3(10, -3.0, -35.5), Vector3(20, 0, -35), stone)
	_box(root, "SlimeChannelEnd", Vector3(10, -3.0, 35), Vector3(20, 0, 35.5), stone)
	# A solid cross-bridge reconnects the two floor halves over the slime cut.
	_box(root, "SlimeCrossBridge", Vector3(9.5, -0.15, -1.6), Vector3(20.5, 0.25, 1.6), rust)
	_box(root, "LavaBridge", Vector3(21.8, -0.2, -1.2), Vector3(34.2, 0.2, 1.2), rust)
	# The molten surface, glowing pit walls and stone rim come from lava.gd's dress().

	# Eighty-metre perimeter and compact arena rooms.
	Builder.add_wall(root, "OuterWest", "x", -40.5, -39.5, -40, 40, -1, 8, [], stone)
	Builder.add_wall(root, "OuterEast", "x", 39.5, 40.5, -40, 40, -1, 8, [], stone)
	Builder.add_wall(root, "OuterNorth", "z", -40.5, -39.5, -40, 40, -1, 8, [], brick)
	Builder.add_wall(root, "OuterSouth", "z", 39.5, 40.5, -40, 40, -1, 8, [], brick)
	# Hall, court, foundry, crypt and two side closets; openings join each route.
	Builder.add_wall(root, "HallCourt", "x", -20.5, -19.5, -38, 38, -1, 6, [
		{"lo": -3.0, "hi": 3.0, "top": 3.6},
		# BalconyRamp reaches ~2.7 m here; leave standing-player clearance.
		{"lo": 29.0, "hi": 33.0, "top": 5.0}
	], brick)
	Builder.add_wall(root, "Spine", "z", -22.5, -21.5, -38, 38, -1, 6, [{"lo": -3.0, "hi": 3.0, "top": 3.6}], stone)
	Builder.add_wall(root, "FoundryPartition", "z", 12.5, 13.5, 20, 39, -1, 6, [{"lo": 26.0, "hi": 32.0, "top": 3.6}], rust)
	Builder.add_wall(root, "CryptPartition", "z", -12.5, -11.5, -39, -20, -1, 6, [{"lo": -32.0, "hi": -26.0, "top": 3.6}], stone)
	Builder.add_wall(root, "AnnexDivider", "x", 4.5, 5.5, -38, -23, -1, 5, [{"lo": -33.0, "hi": -27.0, "top": 3.6}], tech)
	Builder.add_wall(root, "SecretDivider", "x", -4.5, -3.5, 23, 38, -1, 5, [], brick)
	# Two tucked-away prize alcoves reached from the upper west and north halls.
	_box(root, "SecretAlcoveFloor", Vector3(-30, -0.5, 36), Vector3(-22, 0, 39), floor_mat)
	_box(root, "SecretAlcoveWall", Vector3(-30, 1.8, 38.7), Vector3(-22, 3.6, 39), stone)
	_box(root, "SecretAlcoveSide", Vector3(-30, 0, 36), Vector3(-29.7, 3.6, 38.7), stone)
	_box(root, "SecretAlcoveSide", Vector3(-22.3, 0, 36), Vector3(-22, 3.6, 38.7), stone)
	_box(root, "SecondSecretFloor", Vector3(8, -0.5, -38), Vector3(16, 0, -34), floor_mat)
	_box(root, "SecondSecretWall", Vector3(8, 1.8, -38.7), Vector3(16, 3.6, -38), brick)
	_box(root, "SecondSecretSide", Vector3(8, 0, -38), Vector3(8.3, 3.6, -34), brick)
	_box(root, "SecondSecretSide", Vector3(15.7, 0, -38), Vector3(16, 3.6, -34), brick)
	for zone in [
		[Vector3(-38, 6, -38), Vector3(-21, 6.4, 38)],
		[Vector3(-19, 6, -38), Vector3(12, 6.4, -23)],
		[Vector3(-19, 6, -20), Vector3(22, 6.4, 12)],
		[Vector3(14, 8.5, 14), Vector3(38, 8.9, 38)],
		[Vector3(-2, 6, 14), Vector3(12, 6.4, 38)]
	]:
		_box(root, "RoomCeiling", zone[0], zone[1], ceiling)

	# Strong horizontal trim at bases and ceilings, kept clear of apertures.
	for z in [-39.0, -22.0, -12.0, 13.0, 39.0]:
		_box(root, "Cornice", Vector3(-38, 5.8, z), Vector3(38, 6.0, z + 0.22), trim, false)
	for x in [-39.0, -20.0, -4.0, 5.0, 40.0]:
		for span in [[-38.0, -34.0], [-26.0, 23.0], [38.0, 38.0]]:
			if x == -4.0 and span[1] == 23.0:
				continue
			_box(root, "BaseTrim", Vector3(x, 0.04, span[0]), Vector3(x + 0.22, 0.34, span[1]), trim, false)
	# Boxy crossbeams, crates, secret alcoves and elevated balcony.
	for x in [-12.0, 12.0]:
		_box(root, "HallBeam", Vector3(x - 0.4, 5.7, -38), Vector3(x + 0.4, 6.4, -22), wood, false)
	for pos in [Vector3(-29, 0.7, -29), Vector3(-28, 0.7, 29), Vector3(33, 0.7, 29)]:
		_box(root, "Crate", pos - Vector3(1, 0.7, 1), pos + Vector3(1, 0.7, 1), crate)
	# Upper ledges with ramp and stepped access.
	_box(root, "UpperBalcony", Vector3(-18, 3.5, 24), Vector3(-4, 4, 38), stone)
	Builder.add_ramp_x(root, "BalconyRamp", Vector3(-27, 0, 31), Vector3(-18, 3.5, 31), 4.0, stone)
	Builder.add_stairs(root, "CourtStairs", Vector3(8, 0, 18), Vector3(17, 4, 18), 4.0, stone, ["-z", "+z"])
	# The stair top meets a broad, solid landing rather than ending over the channel.
	_box(root, "CourtStairsLanding", Vector3(15, 3.5, 15.5), Vector3(23, 4.0, 20.5), stone)
	# Jump pad elevated ledge and deliberately exposed pit flanks.
	_box(root, "FoundryLedge", Vector3(24, 4.0, 17), Vector3(37, 4.5, 28), rust)
	# Give the launch enough runway to climb above the foundry ledge before crossing it.
	Builder._build_jump_pad_mesh(root, Vector3(30, 0.1, 8), tech, rust, Color(0.612, 0.18, 0.081))
	for pos in [Vector3(-30, 6, -30), Vector3(30, 6, 30), Vector3(0, 6, 0)]:
		Builder.add_arena_fill(root, pos, Color(0.49, 0.144, 0.065), 13.0)
	for pos in [Vector3(27, 5, 0), Vector3(-28, 5, 28)]:
		Builder.add_arena_fill(root, pos, Color(0.95, 0.26, 0.08), 11.0)
	_dress(root)
	# Pickup locations are fed through the existing pickup respawn system.
	var spawns := [
		Vector3(-33, 1.0, -32), Vector3(-33, 1.0, 32), Vector3(-10, 1.0, -30),
		Vector3(-10, 1.0, 10), Vector3(0, 1.0, -30), Vector3(0, 1.0, 30),
		Vector3(34, 1.0, -30), Vector3(30, 1.0, -30)
	]
	return {
		"player_spawn": Vector3(-33, 1.0, -32), "bot_spawn": Vector3(30, 1.0, -30),
		"spawn_points": spawns, "gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [{"pos": Vector3(30, 0.1, 8), "target_deck": Vector3(30, 4.5, 24), "impulse": 14.0}],
		"ramps": [{"entry": Vector3(-27, 0, 31), "landing": Vector3(-18, 3.5, 31)}],
		"pickups": [
			{"pos": Vector3(-31, 0.8, -25), "kind": "health"},
			{"pos": Vector3(-25, 0.8, 29), "kind": "health"},
			{"pos": Vector3(31, 5.2, 23), "kind": "ammo"},
			{"pos": Vector3(0, 0.8, -30), "kind": "ammo"},
			{"pos": Vector3(-2, 0.8, 25), "kind": "flak"},
			{"pos": Vector3(-26, 0.8, 37), "kind": "ammo"},
			{"pos": Vector3(12, 0.8, -36), "kind": "health"},
			{"pos": Vector3(-11, 4.7, 36), "kind": "sniper"},
			{"pos": Vector3(35, 5.2, 26), "kind": "sniper"},
			{"pos": Vector3(-10, 0.7, -30), "kind": "launcher"},
			{"pos": Vector3(21, 4.7, 18), "kind": "launcher"},
			{"pos": Vector3(-30, 0.7, 8), "kind": "shotgun"},
			{"pos": Vector3(34, 0.7, -20), "kind": "shotgun"}
		],
		"portal_spot": Vector3(-16, 4.7, 26),
		"weapon_spots": [Vector3(26, 5.2, 19), Vector3(-34, 0.7, -8),
			Vector3(-10, 0.7, 5), Vector3(0, 0.7, -5), Vector3(0, 0.7, 20), Vector3(30, 0.7, -34),
			Vector3(-33, 0.7, 20), Vector3(34, 0.7, 34), Vector3(-30, 0.7, -35)],
		"lava_rect": LAVA_RECT, "lava_damage": LAVA_DAMAGE, "lava_tick": LAVA_TICK,
		"lava_first_delay": LAVA_FIRST_DELAY, "lava_surface_y": LAVA_SURFACE_Y,
		"lava_in_y": LAVA_IN_Y, "nav_reach": NAV_REACH, "nav_replan": NAV_REPLAN,
		"nav_nodes": {
			"west": Vector3(-30, 0, 0), "hall": Vector3(-10, 0, 0),
			"spine": Vector3(0, 0, -17), "court": Vector3(10, 0, 0),
			"east": Vector3(30, 0, 0), "north": Vector3(0, 0, -32),
			"south": Vector3(0, 0, 32), "foundry": Vector3(30, 0, 22),
			"west_gate": Vector3(-21, 0, 0), "west_crypt": Vector3(-10, 0, -17),
			"spine_crypt_gate": Vector3(0, 0, -17), "crypt_spine_gate": Vector3(0, 0, -28),
			"crypt_partition_gate": Vector3(-29, 0, -17),
			"crypt": Vector3(-30, 0, -28), "crossing": Vector3(15, 0, 0)
		},
		"nav_edges": [["west", "hall"], ["hall", "spine"], ["spine", "north"],
			["spine", "south"], ["hall", "court"], ["court", "crossing"], ["crossing", "east"],
			["east", "foundry"], ["hall", "west_gate"], ["west_gate", "west_crypt"],
			["west_crypt", "spine_crypt_gate"], ["spine_crypt_gate", "crypt_spine_gate"],
			["crypt_spine_gate", "crypt_partition_gate"], ["crypt_partition_gate", "crypt"],
			["court", "south"]],
		"bot_speed": BOT_SPEED, "bot_strafe_speed": BOT_STRAFE_SPEED
	}

# Looks only (see the kit in arena_builder.gd): ribs and ducts up under the roofs, chains,
# pipes and warnings on the walls, dirt underfoot.
static func _dress(root: Node3D) -> void:
	# 256 flagstones were 256 draws; eighteen-metre patches keep each near its own lamps.
	Builder.join_tiles(root, Builder.quake_material("floor"), 20.0)
	var kit := Builder._kit(root, 66)
	# Outer wall: pilasters, a pipe run, grates, stains and a few sick lamps.
	var bay := 0
	for out in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var side := Vector3(absf(out.z), 0, absf(out.x))
		var yaw := atan2(out.x, out.z)
		var flat := Vector3(0, yaw, 0)
		var wall: Vector3 = -out * 39.5
		for i in 10:
			var at: Vector3 = wall + side * (-36.0 + i * 8.0)
			kit.box(at + out * 0.18 + Vector3(0, 4.0, 0), Vector3(0.9, 8.0, 0.36), "dark", flat)
			kit.box(at + out * 0.3 + Vector3(0, 0.35, 0), Vector3(1.2, 0.7, 0.5), "rust", flat)
			kit.box(at + out * 0.4 + Vector3(0, 3.5, 0), Vector3(0.24, 0.8, 0.1), ["acid", "violet", "amber", "blink"][bay % 4], flat)
			var mid: Vector3 = at + side * 4.0 + out * 0.03
			kit.grime(mid + Vector3(0, 2.2, 0), Vector2(6.0, 5.0), out)
			if bay % 3 == 0:
				kit.box(mid + Vector3(0, 1.7, 0), Vector3(2.2, 1.6, 0.1), "cable", flat)
				for k in 7:
					kit.box(mid + side * (-0.9 + k * 0.3) + out * 0.08 + Vector3(0, 1.7, 0), Vector3(0.07, 1.6, 0.08), "rust", flat)
			elif bay % 3 == 1:
				kit.fan(mid + Vector3(0, 6.4, 0), out, 0.9)
			if bay % 5 == 2:
				kit.sign(mid + out * 0.1 + Vector3(0, 3.4, 0), out, ["NO WAY OUT", "KEEP MOVING", "IT SEES YOU", "DEAD HALL"][(bay / 5) % 4], Color(0.95, 0.2, 0.08) if bay % 2 == 0 else Color(0.7, 0.95, 0.3), 0.75)
			bay += 1
		for pipe in [[5.1, 0.2, "rust"], [4.6, 0.09, "olive"]]:
			kit.tube(wall + side * -39.0 + out * 0.55 + Vector3(0, pipe[0], 0), wall + side * 39.0 + out * 0.55 + Vector3(0, pipe[0], 0), pipe[1], pipe[2])
		for i in 9:
			kit.cable(wall + side * (-36.0 + i * 8.0) + out * 0.4 + Vector3(0, 7.4, 0), wall + side * (-28.0 + i * 8.0) + out * 0.4 + Vector3(0, 7.4, 0), 1.3)
	# Under every roof: beams, a duct, drooping cable, lamps and chains above head height.
	for zone in [[-38.0, -38.0, -21.0, 38.0, 6.0], [-19.0, -38.0, 12.0, -23.0, 6.0], [-19.0, -20.0, 22.0, 12.0, 6.0], [14.0, 14.0, 38.0, 38.0, 8.5], [-2.0, 14.0, 12.0, 38.0, 6.0]]:
		var h: float = zone[4]
		var mid_x: float = (zone[0] + zone[2]) * 0.5
		var z: float = zone[1] + 2.5
		var n := 0
		while z < zone[3] - 1.0:
			kit.box(Vector3(mid_x, h - 0.14, z), Vector3(zone[2] - zone[0], 0.28, 0.4), "rust")
			var x: float = zone[0] + 4.0 + fmod(n * 5.3, zone[2] - zone[0] - 8.0)
			if n % 2 == 0:
				for k in 7:
					kit.box(Vector3(x, h - 0.4 - k * 0.2, z), Vector3(0.14 if k % 2 == 0 else 0.04, 0.2, 0.04 if k % 2 == 0 else 0.14), "metal")
				kit.box(Vector3(x, h - 1.85, z), Vector3(0.2, 0.28, 0.2), "rust")
			var lamp_x := mid_x + (3.0 if n % 2 == 0 else -2.0)
			kit.box(Vector3(lamp_x, h - 0.36, z), Vector3(1.8, 0.16, 0.3), "dark")
			kit.box(Vector3(lamp_x, h - 0.46, z), Vector3(1.6, 0.06, 0.18), "flicker" if n % 3 == 1 else ("amber" if n % 3 == 0 else "acid"))
			kit.cable(Vector3(zone[0] + 0.5, h - 0.3, z), Vector3(mid_x, h - 0.3, z + 3.0), 0.8)
			z += 5.0
			n += 1
		var duct_x: float = zone[0] + 2.2
		kit.box(Vector3(duct_x, h - 0.6, (zone[1] + zone[3]) * 0.5), Vector3(1.1, 0.65, zone[3] - zone[1] - 1.0), "olive")
		for i in int((zone[3] - zone[1]) / 3.0):
			kit.box(Vector3(duct_x, h - 0.6, zone[1] + 1.5 + i * 3.0), Vector3(1.22, 0.75, 0.14), "metal")
		kit.tube(Vector3(zone[2] - 1.2, h - 0.55, zone[1]), Vector3(zone[2] - 1.2, h - 0.55, zone[3]), 0.22, "rust")
	# Inner walls: stains, pipes and a junction box beside the main doorways.
	for spot in [[Vector3(-20.52, 0, -12), Vector3.LEFT], [Vector3(-19.48, 0, -12), Vector3.RIGHT], [Vector3(-20.52, 0, 14), Vector3.LEFT], [Vector3(-19.48, 0, 14), Vector3.RIGHT], [Vector3(-10, 0, -21.48), Vector3.BACK], [Vector3(10, 0, -21.48), Vector3.BACK], [Vector3(-10, 0, -22.52), Vector3.FORWARD], [Vector3(10, 0, -22.52), Vector3.FORWARD]]:
		var at: Vector3 = spot[0]
		var out: Vector3 = spot[1]
		var side := Vector3(absf(out.z), 0, absf(out.x))
		var flat := Vector3(0, atan2(out.x, out.z), 0)
		kit.grime(at + out * 0.02 + Vector3(0, 2.0, 0), Vector2(7.0, 4.5), out)
		kit.box(at + out * 0.1 + Vector3(0, 4.4, 0), Vector3(7.0, 0.22, 0.2), "rust", flat)
		for u in [-3.0, 3.0]:
			kit.tube(at + side * u + out * 0.2, at + side * u + out * 0.2 + Vector3(0, 5.6, 0), 0.14, "rust")
		kit.box(at + side * 1.4 + out * 0.12 + Vector3(0, 2.2, 0), Vector3(0.9, 1.1, 0.2), "metal", flat)
		kit.box(at + side * 1.4 + out * 0.24 + Vector3(0, 2.5, 0), Vector3(0.14, 0.14, 0.05), "blink", flat)
		kit.box(at - side * 1.4 + out * 0.05 + Vector3(0, 2.6, 0), Vector3(1.6, 0.35, 0.06), "hazard", flat)
	Builder._floor_wear(kit, 38.0, 45, func(at: Vector3) -> bool: return (at.x > 6.0 and at.x < 24.0) or LAVA_RECT.grow(4.0).has_point(Vector2(at.x, at.z)))
	Builder._skyline(kit, 52.0, -2.0, Vector2(14.0, 34.0), 24, true)
	kit.commit()

static func in_lava(pos: Vector3) -> bool:
	return LAVA_RECT.has_point(Vector2(pos.x, pos.z)) and pos.y < LAVA_IN_Y

static func in_pit(pos: Vector3) -> bool:
	return LAVA_RECT.has_point(Vector2(pos.x, pos.z)) and pos.y < -0.5

static func near_pit(pos: Vector3) -> bool:
	return LAVA_RECT.grow(2.5).has_point(Vector2(pos.x, pos.z))

static func nearest_node(nodes: Dictionary, pos: Vector3) -> String:
	var best := ""
	var best_distance := INF
	for id in nodes:
		var point: Vector3 = nodes[id]
		var delta := point - pos
		var distance := Vector3(delta.x, delta.y * 2.0, delta.z).length()
		if distance < best_distance:
			best = str(id)
			best_distance = distance
	return best

static func route(nodes: Dictionary, edges: Array, from_id: String, to_id: String, blocked: Array = []) -> Array:
	if not nodes.has(from_id) or not nodes.has(to_id):
		return []
	var costs := {from_id: 0.0}
	var previous := {}
	var pending: Array = [from_id]
	while not pending.is_empty():
		var best_index := 0
		for index in range(1, pending.size()):
			if float(costs[pending[index]]) < float(costs[pending[best_index]]):
				best_index = index
		var current: String = pending.pop_at(best_index)
		if current == to_id:
			break
		for edge in edges:
			var next := ""
			if edge[0] == current: next = edge[1]
			elif edge[1] == current: next = edge[0]
			if next.is_empty() or (blocked.has(next) and next != to_id):
				continue
			var current_pos: Vector3 = nodes[current]
			var next_pos: Vector3 = nodes[next]
			var cost: float = float(costs[current]) + current_pos.distance_to(next_pos)
			if not costs.has(next) or cost < float(costs[next]):
				costs[next] = cost
				previous[next] = current
				if not pending.has(next): pending.append(next)
	if not costs.has(to_id):
		return []
	var result: Array = [to_id]
	var cursor := to_id
	while cursor != from_id:
		cursor = str(previous.get(cursor, ""))
		if cursor.is_empty(): return []
		result.push_front(cursor)
	return result
