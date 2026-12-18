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
	if choice == YARD:
		# Sodium smog and neon: purple air, cold fill, everything a bit wet.
		return {
			"sky_energy": 0.35, "ambient": Color(0.42, 0.34, 0.56),
			"fog": Color(0.105, 0.035, 0.13), "fog_density": 0.0075,
			"light_a": Color(0.86, 0.66, 1.0), "light_energy": 1.15, "exposure": 1.22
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
	# A cathedral under the world, 120 m across and 30 m to the vault: three storeys of stone round
	# a sunken pit, four corner chambers, twelve ramps, and four bridges to a platform hung over
	# the hole. The masonry, the ritual circle, the candles and the eyes are the language of
	# Journey's opening hall; the plan - a square pit, tiered galleries, four towers - is Helix's
	# own and answers to deathmatch: every tier sees the one below it.
	var stone := Builder.quake_material("stone", Color(0.60, 0.58, 0.63))
	var brick := Builder.quake_material("brick", Color(0.55, 0.50, 0.56))
	var floor_mat := Builder.quake_material("floor", Color(0.64, 0.62, 0.68))
	var trim := Builder.quake_material("trim", Color(0.74, 0.70, 0.80))
	var crate := Builder.quake_material("crate", Color(0.52, 0.47, 0.42))
	var violet := Builder.neon_material(Color(0.52, 0.24, 0.92), 2.0)
	var blood := Builder.neon_material(Color(0.60, 0.04, 0.06), 1.0)
	var candle := Builder.neon_material(Color(1.0, 0.56, 0.20), 2.6)
	var ember := Color(1.0, 0.50, 0.16)

	var half := 60.0
	var vault := 30.0
	var pit := 9.0
	var pit_floor := -9.4
	var ring_y := 6.0
	var gal_y := 10.0
	var bal_y := 14.0
	var ramps: Array = []

	# ------------------------------------------------------------------ floor, pit and its flights
	_box(root, "FloorN", Vector3(-half, -0.5, pit), Vector3(half, 0, half), floor_mat)
	_box(root, "FloorS", Vector3(-half, -0.5, -half), Vector3(half, 0, -pit), floor_mat)
	_box(root, "FloorW", Vector3(-half, -0.5, -pit), Vector3(-pit, 0, pit), floor_mat)
	_box(root, "FloorE", Vector3(pit, -0.5, -pit), Vector3(half, 0, pit), floor_mat)
	_box(root, "PitFloor", Vector3(-pit, pit_floor - 0.5, -pit), Vector3(pit, pit_floor, pit), floor_mat)
	# Pit walls in masonry, with the south-east corner left open as the doorway the last flight
	# comes up through.
	_box(root, "PitWallW", Vector3(-pit - 0.4, pit_floor, -pit), Vector3(-pit + 0.4, 0, pit), brick)
	_box(root, "PitWallE", Vector3(pit - 0.4, pit_floor, -pit), Vector3(pit + 0.4, 0, 4.5), brick)
	for side in [-1.0, 1.0]:
		_box(root, "PitWallZ", Vector3(-pit, pit_floor, side * pit - 0.4), Vector3(pit, 0, side * pit + 0.4), brick)
	for course in 4:
		for side in [-1.0, 1.0]:
			Builder.add_detail(root, "PitCourse", Vector3(side * (pit - 0.5), pit_floor + 1.4 + course * 2.4, 0),
				Vector3(0.3, 0.3, pit * 2.0), trim)
			Builder.add_detail(root, "PitCourse", Vector3(0, pit_floor + 1.4 + course * 2.4, side * (pit - 0.5)),
				Vector3(pit * 2.0, 0.3, 0.3), trim)
	# The crossings over the pit stop short of the east side, where the flights come up.
	_box(root, "CrossX", Vector3(-pit, -0.5, -1.6), Vector3(4.0, 0.0, 1.6), trim)
	_box(root, "CrossZ", Vector3(-1.6, -0.5, -pit), Vector3(1.6, 0.0, pit), trim)
	for side in [-1.0, 1.0]:
		Builder.add_detail(root, "PitRim", Vector3(side * pit, 0.06, 0), Vector3(0.6, 0.12, pit * 2.0), violet)
		Builder.add_detail(root, "PitRim", Vector3(0, 0.06, side * pit), Vector3(pit * 2.0, 0.12, 0.6), violet)
	_box(root, "PitLandingA", Vector3(4.5, pit_floor + 3.6, -9.0), Vector3(9.0, pit_floor + 4.2, -4.5), floor_mat)
	_box(root, "PitLandingB", Vector3(4.5, pit_floor + 7.5, 4.5), Vector3(9.0, pit_floor + 8.1, 9.0), floor_mat)
	Builder.add_ramp_x(root, "PitRampA", Vector3(-7.0, pit_floor + 0.2, -7.0), Vector3(4.5, pit_floor + 4.2, -7.0), 5.0, floor_mat)
	Builder.add_ramp(root, "PitRampB", Vector3(7.0, pit_floor + 4.2, -7.0), Vector3(7.0, pit_floor + 8.1, 4.5), 5.0, floor_mat, trim)
	Builder.add_ramp_x(root, "PitRampC", Vector3(4.5, pit_floor + 8.1, 7.0), Vector3(9.0, 0.0, 7.0), 5.0, floor_mat)
	ramps.append({"entry": Vector3(-7.0, pit_floor + 0.2, -7.0), "landing": Vector3(4.5, pit_floor + 4.2, -7.0)})
	ramps.append({"entry": Vector3(7.0, pit_floor + 4.2, -7.0), "landing": Vector3(7.0, pit_floor + 8.1, 4.5)})
	ramps.append({"entry": Vector3(4.5, pit_floor + 8.1, 7.0), "landing": Vector3(9.0, 0.0, 7.0)})
	_box(root, "PitBlock", Vector3(-2.0, pit_floor, -2.0), Vector3(2.0, pit_floor + 1.8, 2.0), brick)
	Builder.add_arena_fill(root, Vector3(0, pit_floor + 3.0, 0), Color(0.5, 0.22, 0.9), 14.0)
	var pit_eye := Eyes.mounted(3.4, Color(0.55, 0.9, 0.78))
	pit_eye.position = Vector3(0, pit_floor + 5.5, -pit + 0.6)
	root.add_child(pit_eye)

	# ------------------------------------------------------------------ shell, vault and piers
	Builder.add_wall(root, "WallW", "x", -half - 0.6, -half + 0.4, -half, half, -1, vault, [], stone)
	Builder.add_wall(root, "WallE", "x", half - 0.4, half + 0.6, -half, half, -1, vault, [], stone)
	Builder.add_wall(root, "WallS", "z", -half - 0.6, -half + 0.4, -half, half, -1, vault, [], brick)
	Builder.add_wall(root, "WallN", "z", half - 0.4, half + 0.6, -half, half, -1, vault, [], brick)
	_box(root, "Roof", Vector3(-half - 1, vault, -half - 1), Vector3(half + 1, vault + 0.8, half + 1), stone)
	# Eight piers standing free in the middle: the vault springs off their capitals.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = sx * 22.0
			var pz: float = sz * 22.0
			_box(root, "Pier", Vector3(px - 2.0, 0, pz - 2.0), Vector3(px + 2.0, vault, pz + 2.0), stone)
			for cap in [ring_y, gal_y, bal_y, vault - 1.6]:
				_box(root, "PierCap", Vector3(px - 2.8, cap, pz - 2.8), Vector3(px + 2.8, cap + 0.6, pz + 2.8), trim)
			Builder.add_detail(root, "PierShaft", Vector3(px, 14.0, pz - 2.15), Vector3(1.4, 20.0, 0.2), brick)
	# Vault ribs: five bays across, with the vault springing from the walls as well.
	for z in [-48.0, -30.0, -12.0, 6.0, 24.0, 42.0]:
		Builder.add_detail(root, "VaultRib", Vector3(0, vault - 0.5, z), Vector3(half * 2.0, 1.1, 0.9), trim)
		for sx in [-1.0, 1.0]:
			Builder.add_detail(root, "VaultHaunch", Vector3(sx * 30.0, vault - 2.4, z), Vector3(12.0, 3.2, 0.9), brick)
	for x in [-40.0, -14.0, 14.0, 40.0]:
		Builder.add_detail(root, "VaultRibX", Vector3(x, vault - 2.6, 0), Vector3(0.9, 0.9, half * 2.0), trim)

	# ------------------------------------------------------------------ the three catwalks
	# A square band of stone round the wall at 6, 10 and 14 m, each one narrower than the last.
	# The flights sit in the open middle at |lane| 24, clear of the corner chambers and of the
	# piers, and every one of them arrives at the *outer* edge of the band above it, so nothing
	# lands against the underside of a catwalk.
	for spec in [[ring_y, 50.0, 60.0, "Ring"], [gal_y, 38.0, 48.0, "Gal"], [bal_y, 24.0, 34.0, "Bal"]]:
		var y: float = spec[0]
		var lo: float = spec[1]
		var hi: float = spec[2]
		var label: String = spec[3]
		_box(root, label + "Z", Vector3(-half, y - 0.5, lo), Vector3(half, y, hi), floor_mat)
		_box(root, label + "Z", Vector3(-half, y - 0.5, -hi), Vector3(half, y, -lo), floor_mat)
		_box(root, label + "X", Vector3(lo, y - 0.5, -lo), Vector3(hi, y, lo), floor_mat)
		_box(root, label + "X", Vector3(-hi, y - 0.5, -lo), Vector3(-lo, y, lo), floor_mat)
		for side in [-1.0, 1.0]:
			Builder.add_detail(root, label + "Lip", Vector3(0, y + 0.12, side * lo), Vector3(half * 2.0, 0.12, 0.35), trim)
			Builder.add_detail(root, label + "Lip", Vector3(side * lo, y + 0.12, 0), Vector3(0.35, 0.12, half * 2.0), trim)

	# Twelve flights: the hall to the ring, the ring to the gallery, the gallery to the balcony.
	var arms := [
		{"side": "n", "along_x": false, "sign": 1.0},
		{"side": "s", "along_x": false, "sign": -1.0},
		{"side": "e", "along_x": true, "sign": 1.0},
		{"side": "w", "along_x": true, "sign": -1.0},
	]
	for arm: Dictionary in arms:
		var sg: float = arm.sign
		var legs := [
			{"tier": "R", "lane": -24.0 * sg, "y0": 0.0, "y1": ring_y, "from": 30.0, "to": 50.0},
			{"tier": "G", "lane": -18.0 * sg, "y0": ring_y, "y1": gal_y, "from": 58.0, "to": 48.0},
			{"tier": "B", "lane": -12.0 * sg, "y0": gal_y, "y1": bal_y, "from": 48.0, "to": 34.0},
		]
		for leg: Dictionary in legs:
			var a: Vector3
			var b: Vector3
			if arm.along_x:
				a = Vector3(leg.from * sg, leg.y0, leg.lane)
				b = Vector3(leg.to * sg, leg.y1, leg.lane)
				Builder.add_ramp_x(root, "Stair" + leg.tier, a, b, 4.5, floor_mat)
			else:
				a = Vector3(leg.lane, leg.y0, leg.from * sg)
				b = Vector3(leg.lane, leg.y1, leg.to * sg)
				Builder.add_ramp(root, "Stair" + leg.tier, a, b, 4.5, floor_mat)
			ramps.append({"entry": a, "landing": b})

	# ------------------------------------------------------------------ the platform over the pit
	_box(root, "TopDeck", Vector3(-10, bal_y - 0.5, -10), Vector3(10, bal_y, 10), stone)
	_box(root, "BridgeN", Vector3(-2.2, bal_y - 0.5, 10), Vector3(2.2, bal_y, 24), stone)
	_box(root, "BridgeS", Vector3(-2.2, bal_y - 0.5, -24), Vector3(2.2, bal_y, -10), stone)
	_box(root, "BridgeW", Vector3(-24, bal_y - 0.5, -2.2), Vector3(-10, bal_y, 2.2), stone)
	_box(root, "BridgeE", Vector3(10, bal_y - 0.5, -2.2), Vector3(24, bal_y, 2.2), stone)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(root, "DeckLeg", Vector3(sx * 10.0 - 0.6, pit_floor, sz * 10.0 - 0.6), Vector3(sx * 10.0 + 0.6, bal_y, sz * 10.0 + 0.6), stone)
	_box(root, "DeckCover", Vector3(2.5, bal_y, -1.2), Vector3(5.0, bal_y + 1.4, 1.2), crate)
	_box(root, "DeckAltar", Vector3(-5.0, bal_y, -5.0), Vector3(-2.0, bal_y + 1.0, -2.0), brick)

	# ------------------------------------------------------------------ corner chambers
	# Four rooms in the corners, walled to just over head height with an arched way in from the
	# hall on both faces. Above the wall the tiers are open, so a chamber is a place to fight in
	# and not a sealed box.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lo_x: float = sx * 36.0
			var lo_z: float = sz * 36.0
			Builder.add_wall(root, "ChamberWallX", "x", lo_x - 0.4, lo_x + 0.4,
				minf(sz * 36.0, sz * half), maxf(sz * 36.0, sz * half), -1, 5.8,
				[{"lo": minf(sz * 44.0, sz * 50.0), "hi": maxf(sz * 44.0, sz * 50.0), "top": 4.6}], stone)
			Builder.add_wall(root, "ChamberWallZ", "z", lo_z - 0.4, lo_z + 0.4,
				minf(sx * 36.0, sx * half), maxf(sx * 36.0, sx * half), -1, 5.8,
				[{"lo": minf(sx * 44.0, sx * 50.0), "hi": maxf(sx * 44.0, sx * 50.0), "top": 4.6}], brick)
			# A crypt in each: an altar, candle stubs, a crate, and an eye that watches it.
			_box(root, "CryptAltar", Vector3(sx * 50.0 - 2.0, 0, sz * 50.0 - 1.2), Vector3(sx * 50.0 + 2.0, 1.1, sz * 50.0 + 1.2), brick)
			_box(root, "CryptCrate", Vector3(sx * 42.0 - 1.2, 0, sz * 54.0 - 1.2), Vector3(sx * 42.0 + 1.2, 1.6, sz * 54.0 + 1.2), crate)
			for i in 3:
				Builder.add_detail(root, "CryptCandle", Vector3(sx * (46.0 + i * 1.6), 1.1, sz * 48.0), Vector3(0.14, 0.5, 0.14), candle)
			var crypt_eye := Eyes.mounted(2.4, Color(0.72, 0.95, 0.82))
			crypt_eye.position = Vector3(sx * 56.0, 4.4, sz * 56.0)
			root.add_child(crypt_eye)
			Builder.add_arena_fill(root, Vector3(sx * 50.0, 3.2, sz * 50.0), ember, 13.0)
			Builder.add_detail(root, "CryptArch", Vector3(sx * 36.0, 5.2, sz * 47.0), Vector3(0.5, 1.2, 7.0), trim)

	# ------------------------------------------------------------------ ritual circle and candles
	var altar_at := Vector3(0, 0, 32)
	for ring in 2:
		var r: float = 6.0 + ring * 3.4
		var segments := 24
		for i in segments:
			var a: float = TAU * float(i) / segments
			Builder.add_detail(root, "RitualRing", altar_at + Vector3(cos(a) * r, 0.03, sin(a) * r),
				Vector3(0.5, 0.06, 0.5), blood, Vector3(0, -a, 0))
	for spoke in 6:
		var a: float = TAU * float(spoke) / 6.0 + 0.22
		Builder.add_detail(root, "RitualSpoke", altar_at + Vector3(cos(a) * 5.0, 0.03, sin(a) * 5.0),
			Vector3(0.35, 0.06, 6.4), blood, Vector3(0, -a, 0))
	_box(root, "RitualStone", Vector3(-1.6, 0, altar_at.z - 1.6), Vector3(1.6, 1.2, altar_at.z + 1.6), brick)
	for i in 10:
		var a: float = TAU * float(i) / 10.0
		var at: Vector3 = altar_at + Vector3(cos(a) * 11.0, 0.0, sin(a) * 11.0)
		for c in 4:
			Builder.add_detail(root, "Candle", at + Vector3(0.18 * c, 0.26, 0.1 * c), Vector3(0.13, 0.52, 0.13), candle)
	# Inscriptions cut into the north wall, and a pair of eyes above them.
	for i in 3:
		Builder.add_detail(root, "Inscription", Vector3(-9.0 + i * 9.0, 8.6 + (i % 2) * 1.4, 59.2), Vector3(5.0, 1.1, 0.3), blood)
	var wall_eye := Eyes.mounted(5.0, Color(0.62, 0.95, 0.8))
	wall_eye.position = Vector3(0, 14.0, 58.8)
	root.add_child(wall_eye)
	var high_eye := Eyes.mounted(7.0, Color(0.66, 0.94, 0.82))
	high_eye.position = Vector3(0, 25.0, -44.0)
	root.add_child(high_eye)

	# Hanging chains off the vault, each with a censer, none of them solid.
	for spot in [Vector3(-14, 0, -18), Vector3(14, 0, -18), Vector3(-14, 0, 18), Vector3(14, 0, 18),
			Vector3(0, 0, -30), Vector3(0, 0, 30), Vector3(-34, 0, 0), Vector3(34, 0, 0)]:
		var length: float = 10.0 + float(int(absf(spot.x) + absf(spot.z)) % 7)
		Builder.add_detail(root, "Chain", spot + Vector3(0, vault - length * 0.5, 0), Vector3(0.16, length, 0.16), trim)
		Builder.add_detail(root, "Censer", spot + Vector3(0, vault - length - 0.4, 0), Vector3(0.7, 0.8, 0.7), trim)

	# ------------------------------------------------------------------ light
	# Violet high in the vault, warm fire at floor level, and the far corners left dark.
	for spot in [Vector3(0, 24.0, 0), Vector3(-30, 22.0, -30), Vector3(30, 22.0, 30)]:
		Builder.add_arena_fill(root, spot, Color(0.52, 0.26, 0.95), 34.0)
	Builder.add_arena_fill(root, Vector3(0, 4.0, 30), ember, 20.0)
	Builder.add_arena_fill(root, Vector3(0, bal_y + 1.0, 0), Color(0.6, 0.9, 0.8), 12.0)
	for spot in [Vector3(-20, 12.6, 43), Vector3(20, 12.6, -43)]:
		Builder.add_arena_fill(root, spot, Color(0.55, 0.30, 0.95), 16.0)

	# ------------------------------------------------------------------ hall cover and pads
	for pos in [Vector3(-16, 0.8, -24), Vector3(16, 0.8, 24), Vector3(-30, 0.8, 6), Vector3(30, 0.8, -6)]:
		_box(root, "HallCrate", pos - Vector3(1.3, 0.8, 1.3), pos + Vector3(1.3, 0.8, 1.3), crate)
	for pos in [Vector3(22, 0.1, 0), Vector3(-22, 0.1, 0)]:
		Builder._build_jump_pad_mesh(root, pos, violet, trim, Color(0.55, 0.3, 1.0))
	# Springing arches in the roof space, above the balcony routes.
	for x in [-22.0, 22.0]:
		for side in [-1.0, 1.0]:
			var pier := Vector3(x, 18.7, side * 22.0)
			Builder.add_detail(root, "Brazier", pier - Vector3(0,0,side*2.05), Vector3(0.52, 2.8, 0.26), candle)
			Builder.add_arena_fill(root, pier - Vector3(0,0,side*3.5), ember, 13.0)
			for i in 9:
				var a := (i + 0.5) * PI / 18.0
				var centre := Vector3(x, 20.0 + sin(a)*8.7, side*cos(a)*20.0)
				var slope := atan2(-8.7*cos(a), -side*20.0*sin(a))
				var length := Vector2(8.7*cos(a),20.0*sin(a)).length() * PI / 18.0
				Builder.add_detail(root, "Voussoir", centre, Vector3(1.65, 1.25, length + 0.07), stone if i % 3 else trim, Vector3(slope,0,0))
	Builder.join_tiles(root, floor_mat, 20.0)
	Builder.join_details(root)

	var spawns := [
		Vector3(-46, 1.0, -18), Vector3(46, 1.0, 18), Vector3(-18, 1.0, -46), Vector3(18, 1.0, 46),
		Vector3(-34, 1.0, 34), Vector3(34, 1.0, -34),
		Vector3(-55, ring_y + 1.0, -24), Vector3(55, ring_y + 1.0, 24),
		Vector3(-24, ring_y + 1.0, 55), Vector3(24, ring_y + 1.0, -55),
		Vector3(-43, gal_y + 1.0, 4), Vector3(43, gal_y + 1.0, -4)]
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(22, 0.1, 0), "target_deck": Vector3(56, ring_y, 0), "impulse": 15.0},
			{"pos": Vector3(-22, 0.1, 0), "target_deck": Vector3(-56, ring_y, 0), "impulse": 15.0}],
		"ramps": ramps,
		"void_y": pit_floor - 5.0,
		"pickups": [
			{"pos": Vector3(0, bal_y + 0.8, 0), "kind": "sniper"},
			{"pos": Vector3(0, 0.8, 0), "kind": "health"},
			{"pos": Vector3(0, gal_y + 0.8, 43), "kind": "launcher"},
			{"pos": Vector3(0, gal_y + 0.8, -43), "kind": "launcher"},
			{"pos": Vector3(-55, ring_y + 0.8, 0), "kind": "flak"},
			{"pos": Vector3(55, ring_y + 0.8, 0), "kind": "flak"},
			{"pos": Vector3(0, ring_y + 0.8, 55), "kind": "shotgun"},
			{"pos": Vector3(0, ring_y + 0.8, -55), "kind": "shotgun"},
			{"pos": Vector3(-50, 0.8, 50), "kind": "health"},
			{"pos": Vector3(50, 0.8, 50), "kind": "ammo"},
			{"pos": Vector3(-50, 0.8, -50), "kind": "ammo"},
			{"pos": Vector3(50, 0.8, -50), "kind": "health"},
			{"pos": Vector3(-30, 0.8, 0), "kind": "ammo"},
			{"pos": Vector3(30, 0.8, 0), "kind": "ammo"},
			{"pos": Vector3(0, 0.8, -30), "kind": "health"},
			{"pos": Vector3(-17, bal_y + 0.8, 29), "kind": "ammo"},
			{"pos": Vector3(17, bal_y + 0.8, -29), "kind": "health"},
			{"pos": Vector3(0, pit_floor + 2.0, 0), "kind": "shotgun"},
			{"pos": Vector3(-6, pit_floor + 0.8, 6), "kind": "health"}],
		"portal_spot": Vector3(0, bal_y + 0.8, 6),
		"weapon_spots": [Vector3(-16, 0.7, 24), Vector3(16, 0.7, -24), Vector3(-34, 0.7, -34),
			Vector3(34, 0.7, 34), Vector3(-55, ring_y + 0.7, 20), Vector3(55, ring_y + 0.7, -20),
			Vector3(-20, ring_y + 0.7, 55), Vector3(20, ring_y + 0.7, -55),
			Vector3(-43, gal_y + 0.7, -20), Vector3(43, gal_y + 0.7, 20),
			Vector3(0, bal_y + 0.7, 28), Vector3(0, bal_y + 0.7, -28),
			Vector3(-4, pit_floor + 0.7, 4), Vector3(4, pit_floor + 0.7, -4)],
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": _helix_nodes(pit, pit_floor, ring_y, gal_y, bal_y),
		"nav_edges": _helix_edges(),
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED
	}

# The route graph for the cathedral: the hall, the four corner chambers, the three catwalks and
# the twelve flights that reach them through the slots, the bridges to the platform over the pit,
# and the pit itself.
static func _helix_nodes(pit: float, pit_floor: float, ring_y: float, gal_y: float, bal_y: float) -> Dictionary:
	var nodes := {
		"cn": Vector3(0, 0.2, 16), "cs": Vector3(0, 0.2, -16),
		"cw": Vector3(-16, 0.2, 0), "ce": Vector3(16, 0.2, 0),
		"hn": Vector3(0, 0.2, 34), "hs": Vector3(0, 0.2, -34),
		"hw": Vector3(-34, 0.2, 0), "he": Vector3(34, 0.2, 0),
		"knw": Vector3(-46, 0.2, -46), "kne": Vector3(46, 0.2, -46),
		"ksw": Vector3(-46, 0.2, 46), "kse": Vector3(46, 0.2, 46),
		"pit": Vector3(-4, pit_floor + 0.2, -4), "pit_a": Vector3(7, pit_floor + 4.4, -7),
		"pit_b": Vector3(7, pit_floor + 8.3, 7), "pit_out": Vector3(13, 0.2, 7),
		"top": Vector3(0, bal_y + 0.2, 0), "top_n": Vector3(0, bal_y + 0.2, 22),
		"top_s": Vector3(0, bal_y + 0.2, -22), "top_w": Vector3(-22, bal_y + 0.2, 0), "top_e": Vector3(22, bal_y + 0.2, 0),
		"rn": Vector3(0, ring_y + 0.2, 54), "rs": Vector3(0, ring_y + 0.2, -54),
		"re": Vector3(54, ring_y + 0.2, 0), "rw": Vector3(-54, ring_y + 0.2, 0),
		"gn": Vector3(0, gal_y + 0.2, 42), "gs": Vector3(0, gal_y + 0.2, -42),
		"ge": Vector3(42, gal_y + 0.2, 0), "gw": Vector3(-42, gal_y + 0.2, 0),
		"bn": Vector3(0, bal_y + 0.2, 28), "bs": Vector3(0, bal_y + 0.2, -28),
		"be": Vector3(28, bal_y + 0.2, 0), "bw": Vector3(-28, bal_y + 0.2, 0),
	}
	for arm in [["n", false, 1.0], ["s", false, -1.0], ["e", true, 1.0], ["w", true, -1.0]]:
		var side: String = arm[0]
		var sg: float = arm[2]
		var legs := [["R", 0.0, ring_y, -24.0 * sg, 30.0, 50.0], ["G", ring_y, gal_y, -18.0 * sg, 58.0, 48.0],
			["B", gal_y, bal_y, -12.0 * sg, 48.0, 34.0]]
		for leg in legs:
			var tier: String = leg[0]
			if arm[1]:
				nodes[side + tier + "0"] = Vector3(leg[4] * sg, leg[1] + 0.2, leg[3])
				nodes[side + tier + "1"] = Vector3(leg[5] * sg, leg[2] + 0.2, leg[3])
			else:
				nodes[side + tier + "0"] = Vector3(leg[3], leg[1] + 0.2, leg[4] * sg)
				nodes[side + tier + "1"] = Vector3(leg[3], leg[2] + 0.2, leg[5] * sg)
	return nodes

static func _helix_edges() -> Array:
	var edges := [
		["cn", "cs"], ["cn", "cw"], ["cn", "ce"], ["cs", "cw"], ["cs", "ce"],
		["cn", "hn"], ["cs", "hs"], ["cw", "hw"], ["ce", "he"],
		["cn", "knw"], ["cn", "kne"], ["cs", "ksw"], ["cs", "kse"],
		["cs", "pit"], ["pit", "pit_a"], ["pit_a", "pit_b"], ["pit_b", "pit_out"], ["pit_out", "ce"],
		["top", "top_n"], ["top", "top_s"], ["top", "top_w"], ["top", "top_e"],
		["top_n", "bn"], ["top_s", "bs"], ["top_w", "bw"], ["top_e", "be"],
	]
	for side in ["n", "s", "e", "w"]:
		var hall: String = "h" + side
		edges.append([hall, side + "R0"])
		edges.append([side + "R0", side + "R1"])
		edges.append([side + "R1", "r" + side])
		edges.append(["r" + side, side + "G0"])
		edges.append([side + "G0", side + "G1"])
		edges.append([side + "G1", "g" + side])
		edges.append(["g" + side, side + "B0"])
		edges.append([side + "B0", side + "B1"])
		edges.append([side + "B1", "b" + side])
	for band in [["rn", "rs", "re", "rw"], ["gn", "gs", "ge", "gw"], ["bn", "bs", "be", "bw"]]:
		edges.append([band[0], band[1]])
		edges.append([band[1], band[3]])
		edges.append([band[3], band[0]])
		edges.append([band[0], band[2]])
		edges.append([band[2], band[1]])
	return edges

static func _container(root: Node3D, centre: Vector3, along_x: bool, mat: StandardMaterial3D, stripe: Color) -> void:
	var half := Vector3(6.0, 1.3, 1.3) if along_x else Vector3(1.3, 1.3, 6.0)
	Builder.add_box(root, "Container", centre, half * 2, mat).set_meta("freight", true)
	var rib := Vector3(half.x + 0.05, half.y * 0.045, half.z + 0.05)
	_box(root, "ContainerBand", centre + Vector3(0, half.y * 0.55, 0) - rib, centre + Vector3(0, half.y * 0.55, 0) + rib, Builder.neon_material(stripe, 0.8), false)

static var _yard_materials: Dictionary = {}

# The yard's own surfaces, painted once: wet asphalt, stained concrete and corrugated steel.
static func _yard_material(kind: String, tint: Color) -> StandardMaterial3D:
	var key := "%s %s" % [kind, tint]
	if _yard_materials.has(key):
		return _yard_materials[key]
	var n := 128
	var albedo := Image.create(n, n, false, Image.FORMAT_RGB8)
	var normal := Image.create(n, n, false, Image.FORMAT_RGB8)
	var broad := FastNoiseLite.new()
	broad.seed = kind.hash()
	broad.frequency = 0.025
	var fine := FastNoiseLite.new()
	fine.seed = kind.hash() + 1
	fine.frequency = 0.19
	var a := broad.get_seamless_image(n, n)
	var b := fine.get_seamless_image(n, n)
	for y in n:
		for x in n:
			var big := a.get_pixel(x, y).r
			var small := b.get_pixel(x, y).r
			var shade := 0.62 + 0.55 * big + 0.3 * (small - 0.5)
			var colour := Color(shade, shade, shade)
			var tilt := Vector2.ZERO
			match kind:
				"container":
					var ridge := sin(x * TAU / 16.0)
					shade = 0.72 + 0.2 * ridge + 0.25 * (small - 0.5)
					colour = Color(shade, shade, shade)
					# Rust bleeding through, heaviest where the broad noise pools.
					var rot := smoothstep(0.52, 0.72, big + 0.18 * (small - 0.5))
					var under := Color(0.30, 0.12, 0.045) / Color(maxf(tint.r, 0.06), maxf(tint.g, 0.06), maxf(tint.b, 0.06))
					colour = colour.lerp(under, rot * 0.8)
					tilt.x = cos(x * TAU / 16.0) * 0.55
				"wall":
					if x % 64 < 2 or y % 42 < 2:
						colour = colour.darkened(0.55)
					colour = colour.darkened(0.35 * smoothstep(0.5, 0.8, big))
					tilt = Vector2(small - 0.5, big - 0.5) * 0.5
				"asphalt":
					if small > 0.72:
						colour = colour.lightened(0.18)
					tilt = Vector2(small - 0.5, small - 0.5) * 0.7
			colour.a = 1.0
			albedo.set_pixel(x, y, colour)
			var up := Vector3(-tilt.x, tilt.y, 1.0).normalized()
			normal.set_pixel(x, y, Color(up.x * 0.5 + 0.5, up.y * 0.5 + 0.5, up.z * 0.5 + 0.5))
	albedo.generate_mipmaps()
	normal.generate_mipmaps(true)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = ImageTexture.create_from_image(albedo)
	mat.normal_enabled = true
	mat.normal_texture = ImageTexture.create_from_image(normal)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * (0.42 if kind == "container" else 0.16 if kind == "wall" else 0.3)
	mat.roughness = 0.34 if kind == "asphalt" else 0.62
	mat.metallic = 0.45 if kind == "container" else 0.1
	_yard_materials[key] = mat
	return mat

static func build_yard(root: Node3D) -> Dictionary:
	# A night scrapyard, now 120 m across: four container lanes instead of two, a bigger crane
	# deck, and three decks hanging over the lanes with a walkway joining two of them. The
	# containers, the crane, the mast and the scrapyard air are the map's own; only the size and
	# the height are new.
	var floor_mat := _yard_material("asphalt", Color(0.20, 0.20, 0.25))
	var rust := Builder.quake_material("rust", Color(0.62, 0.5, 0.55))
	var tech := Builder.quake_material("tech", Color(0.5, 0.5, 0.62))
	var crate := Builder.quake_material("crate", Color(0.55, 0.48, 0.55))
	var stone := _yard_material("wall", Color(0.25, 0.23, 0.29))
	var trim := Builder.quake_material("trim", Color(0.5, 0.42, 0.55))
	var amber := Color(1.0, 0.16, 0.62)
	var teal := Color(0.1, 0.9, 1.0)
	var half := 60

	for x in range(-half, half, 20):
		for z in range(-half, half, 20):
			_box(root, "Ground", Vector3(x, -0.5, z), Vector3(x + 20, 0, z + 20), floor_mat)
	Builder.add_wall(root, "FenceW", "x", -half - 0.5, -half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceE", "x", half - 0.5, half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceS", "z", -half - 0.5, -half + 0.5, -half, half, -1, 7, [], stone)
	Builder.add_wall(root, "FenceN", "z", half - 0.5, half + 0.5, -half, half, -1, 7, [], stone)

	# Four rows of containers, stacked one to three high, with crossings between the blocks.
	var colours := [Color(0.42, 0.11, 0.09), Color(0.08, 0.22, 0.30), Color(0.40, 0.28, 0.07), Color(0.20, 0.13, 0.28)]
	var cmats: Array = []
	for c in colours:
		cmats.append(_yard_material("container", c))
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
	# A loading arm off the south-west deck's outer edge, over the corner of the yard: flush with the
	# deck, no step, and it puts the deck within sight of the corner containers.
	Builder._add_float(root, Vector3(-35, 11, -46), Vector2(6, 6))
	Builder._add_float(root, Vector3(37, 11, 46), Vector2(12, 10))
	Builder._add_float(root, Vector3(8, 11, -46), Vector2(12, 10))
	var flight := [
		[Vector3(-26, 0.1, -8.4), Vector3(-26, 6.0, -22), Vector3(-26, 11, -40)],   # foot clear of RampB (z -7.25)
		[Vector3(37, 0.1, 4), Vector3(37, 6.0, 22), Vector3(37, 11, 41)],
		[Vector3(8, 0.1, -14), Vector3(8, 6.0, -30), Vector3(8, 11, -41)],
	]
	var ramps: Array = []
	for route in flight:
		for i in 2:
			# Start the upper flight beyond the landing, leaving headroom above the
			# last metre of the lower flight.
			var start: Vector3 = route[i]
			if i == 1 and absf(route[2].z - route[1].z) > 13.0:
				start.z += signf(route[2].z - route[1].z) * 2.0
			Builder.add_ramp(root, "FloatRamp", start, route[i + 1], 6.0, tech, trim)
			ramps.append({"entry": start, "landing": route[i + 1]})
		# The half-way landing: cover, a sightline over the lanes, and somewhere to turn round.
		var mid: Vector3 = route[1]
		# The landing sits beyond the top of the first flight, not over it: a ramp that runs under
		# a deck finishes against its underside.
		var direction: float = signf(route[2].z - mid.z)
		_box(root, "FloatLanding", Vector3(mid.x - 4.5, mid.y - 0.5, minf(mid.z, mid.z + direction * 3.0)), Vector3(mid.x + 4.5, mid.y, maxf(mid.z, mid.z + direction * 3.0)), tech)
		for rail in [-3.0, 0.0]:
			_box(root, "FloatRail", Vector3(mid.x - 4.5, mid.y + 1.0, mid.z + rail), Vector3(mid.x - 4.2, mid.y + 1.8, mid.z + rail + 0.3), trim)
			_box(root, "FloatRail", Vector3(mid.x + 4.2, mid.y + 1.0, mid.z + rail), Vector3(mid.x + 4.5, mid.y + 1.8, mid.z + rail + 0.3), trim)
	# The upper connection: a walkway from the south-west deck across to the middle one.
	Builder.add_ramp_x(root, "UpperWalk", Vector3(-20, 11, -46), Vector3(2, 11, -46), 3.2, tech)
	ramps.append({"entry": Vector3(-20, 11, -46), "landing": Vector3(2, 11, -46)})
	# The pad that feeds the south-west deck stands clear of that deck's flight: a pad two metres
	# from a ramp's foot is something to snag on, for players and for the bots.
	for pad_at in [Vector3(-19, 0.1, 2), Vector3(37, 0.1, 2), Vector3(8, 0.1, -12)]:
		Builder._build_jump_pad_mesh(root, pad_at, tech, rust, Color(0.9, 0.55, 0.2))

	# ---------------------------------------------------------------- the scrap towers
	# Three more platforms beyond the decks: the gantry off the middle deck, the scaffold off the
	# south-west one, and the perch out over the container lanes. They sit flush with the decks they
	# hang from - the decks' own two-leg flights already do the climbing - so a new platform never
	# starts a ramp inside a lane someone is walking up, and the bots are never baited up a flight
	# that leads away from the fight. Each one overlaps the deck edge by half a metre: no gap, no
	# step, nothing to snag on.
	Builder._add_float(root, Vector3(6, 11, -53.5), Vector2(12, 7))
	Builder._add_float(root, Vector3(-22, 11, -53.5), Vector2(10, 7))
	Builder._add_float(root, Vector3(24, 11, 46), Vector2(6, 6))
	# Rails only on the far edge: a rail across the near edge would wall off the deck it joins.
	_box(root, "GantryRail", Vector3(0.0, 11.0, -56.65), Vector3(12.0, 11.9, -56.35), trim)
	_box(root, "ScaffoldRail", Vector3(-27.0, 11.0, -56.65), Vector3(-17.0, 11.9, -56.35), trim)
	# The perch: a small sniper deck hung off the north-east deck's inner side on a short catwalk,
	# level with the deck it comes from, so it is walked to rather than climbed. It hangs over the
	# container lanes, out of the line of the deck's own flight, which rises at x 37.
	_box(root, "PerchWalk", Vector3(27.0, 10.5, 45.5), Vector3(31.0, 11.0, 47.5), tech)
	for spot in [Vector3(6, 12.5, -53.5), Vector3(-22, 12.5, -53.5), Vector3(24, 12, 46)]:
		Builder.add_arena_fill(root, spot, Color(0.95, 0.6, 0.25), 12.0)

	for pos in [Vector3(0, 8, 0), Vector3(-26, 14, -46), Vector3(37, 14, 46), Vector3(8, 14, -46),
			Vector3(-26, 9, -22), Vector3(37, 9, 22), Vector3(8, 9, -22), Vector3(-38, 6, 38), Vector3(38, 6, -38)]:
		Builder.add_arena_fill(root, pos, amber if pos.y > 7.0 else Color(0.85, 0.75, 0.6), 20.0)
	var candle := Builder.neon_material(Color(1.0, 0.56, 0.20), 2.6)
	var ember := Color(1.0, 0.50, 0.16)
	# Springing arches in the roof space, above the balcony routes.
	for x in [-22.0, 22.0]:
		for side in [-1.0, 1.0]:
			var pier := Vector3(x, 18.7, side * 22.0)
			Builder.add_detail(root, "Brazier", pier - Vector3(0,0,side*2.05), Vector3(0.52, 2.8, 0.26), candle)
			Builder.add_arena_fill(root, pier - Vector3(0,0,side*3.5), ember, 13.0)
			for i in 9:
				var a := (i + 0.5) * PI / 18.0
				var centre := Vector3(x, 20.0 + sin(a)*8.7, side*cos(a)*20.0)
				var slope := atan2(-8.7*cos(a), -side*20.0*sin(a))
				var length := Vector2(8.7*cos(a),20.0*sin(a)).length() * PI / 18.0
				Builder.add_detail(root, "Voussoir", centre, Vector3(1.65, 1.25, length + 0.07), stone if i % 3 else trim, Vector3(slope,0,0))
	Builder.join_tiles(root, floor_mat, 20.0)
	Builder.join_details(root)
	Builder.dress_yard(root)

	var spawns := [Vector3(-52, 1.0, 0), Vector3(52, 1.0, 0), Vector3(0, 1.0, -52), Vector3(0, 1.0, 52),
		Vector3(-44, 1.0, -44), Vector3(44, 1.0, 44), Vector3(-44, 1.0, 44), Vector3(44, 1.0, -44)]
	return {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(20, 0.1, 5), "target_deck": Vector3(8, deck_y, 5), "impulse": 14.0},
			{"pos": Vector3(20, 0.1, -5), "target_deck": Vector3(8, deck_y, -5), "impulse": 14.0},
			{"pos": Vector3(37, 0.1, 2), "target_deck": Vector3(37, 11, 44), "impulse": 16.0},
			{"pos": Vector3(-19, 0.1, 2), "target_deck": Vector3(-26, 11, -44), "impulse": 17.0},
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
			{"pos": Vector3(6, 11.8, -53.5), "kind": "launcher"},
			{"pos": Vector3(-22, 11.8, -53.5), "kind": "health"},
			{"pos": Vector3(24, 11.8, 46), "kind": "sniper"},
			{"pos": Vector3(24, 11.8, 46), "kind": "ammo"},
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
			{"pos": Vector3(27, 11.8, 46.5), "kind": "sniper"},
			{"pos": Vector3(6, 12.3, -53.5), "kind": "health"}],
		"portal_spot": Vector3(0, deck_y + 0.8, 0),
		"weapon_spots": [Vector3(-33, 3.6, -11.0), Vector3(33, 3.6, 11.0), Vector3(-52, 0.7, 22),
			Vector3(52, 0.7, -22), Vector3(0, 0.7, 14), Vector3(0, 0.7, -14), Vector3(-52, 0.7, -22), Vector3(52, 0.7, 22),
			Vector3(-26, 11.7, -44), Vector3(37, 11.7, 44), Vector3(8, 11.7, -44), Vector3(-11, 11.7, -46),
			Vector3(6, 11.7, -53.5), Vector3(-22, 11.7, -53.5), Vector3(24, 11.7, 46)],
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
	nodes["sw0"] = Vector3(-26, 0.2, -8.4)
	nodes["sw1"] = Vector3(-26, 6.2, -22)
	nodes["sw"] = Vector3(-26, 11.2, -44)
	nodes["ne0"] = Vector3(37, 0.2, 4)
	nodes["ne1"] = Vector3(37, 6.2, 22)
	nodes["ne"] = Vector3(37, 11.2, 44)
	nodes["mid0"] = Vector3(8, 0.2, -14)
	nodes["mid1"] = Vector3(8, 6.2, -30)
	nodes["mid"] = Vector3(8, 11.2, -44)
	nodes["walk"] = Vector3(-9, 11.2, -46)
	# The scrap towers: the gantry above the middle deck, the scaffold beside it, and the perch.
	# The three new platforms hang off decks that are already on the graph, so they are left off it:
	# a node out on a deck nobody has to cross only pulls the bots away from the fight.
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
	# Up from the middle deck to the gantry, across to the scaffold, and off the north-east deck
	# along the flight to the perch. Every platform is on the graph, so no deck is a sniper roost
	# the bots can never reach.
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
	var candle := Builder.neon_material(Color(1.0, 0.56, 0.20), 2.6)
	var ember := Color(1.0, 0.50, 0.16)
	# Springing arches in the roof space, above the balcony routes.
	for x in [-22.0, 22.0]:
		for side in [-1.0, 1.0]:
			var pier := Vector3(x, 18.7, side * 22.0)
			Builder.add_detail(root, "Brazier", pier - Vector3(0,0,side*2.05), Vector3(0.52, 2.8, 0.26), candle)
			Builder.add_arena_fill(root, pier - Vector3(0,0,side*3.5), ember, 13.0)
			for i in 9:
				var a := (i + 0.5) * PI / 18.0
				var centre := Vector3(x, 20.0 + sin(a)*8.7, side*cos(a)*20.0)
				var slope := atan2(-8.7*cos(a), -side*20.0*sin(a))
				var length := Vector2(8.7*cos(a),20.0*sin(a)).length() * PI / 18.0
				Builder.add_detail(root, "Voussoir", centre, Vector3(1.65, 1.25, length + 0.07), stone if i % 3 else trim, Vector3(slope,0,0))
	Builder.join_tiles(root, floor_mat, 20.0)
	Builder.join_details(root)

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
