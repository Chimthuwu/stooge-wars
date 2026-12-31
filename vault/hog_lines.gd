extends RefCounted
# The county's railways: five lines that meet. The County Line (hog_county.gd) crosses the middle; this
# file adds the Levee Line over the swamp road and the Lake Line along the shore, and two high lines,
# Chapel and Mercy, that run the whole length of the county over the streets either side of town and
# cross all three. Where a high line passes a low one there is a stair between the two platforms, so
# every station can be reached from every other without touching the street.
#
# A line is written in its own terms: `u` along the track, `v` across it from the middle of the rails
# towards the platform. world() turns that into the county.

const Rail := preload("res://rail/lines.gd")
const LOW := 10.0
const HIGH := 17.0
const NEAR := 2.02          # the platform's edge, from the middle of the track
const BACK := 7.0
const X := 260.0            # the streets the high lines run over

const LINES := [
	{"id": "levee", "name": "LEVEE LINE", "along": "x", "at": -370.0, "y": LOW, "lo": -508.0, "hi": 508.0, "colour": Color("4c7a52"), "shell": Color("8d9484"), "number": "13",
		"ends": ["ASH MILL", "BONEYARD"], "stops": [[-390.0, "ASH MILL"], [-211.0, "TANNERY"], [0.0, "THE LEVEE"], [211.0, "COLD STORE"], [390.0, "BONEYARD"]]},
	{"id": "lake", "name": "LAKE LINE", "along": "x", "at": 186.0, "y": LOW, "lo": -508.0, "hi": 508.0, "colour": Color("3f6c86"), "shell": Color("9a9d9b"), "number": "02",
		"ends": ["LAKE PATROL", "MARINA"], "stops": [[-390.0, "LAKE PATROL"], [-211.0, "STARVUE"], [-44.0, "FERRY"], [211.0, "LAST SUPPER"], [390.0, "MARINA"]]},
	{"id": "chapel", "name": "CHAPEL LINE", "along": "z", "at": -X, "y": HIGH, "lo": -632.0, "hi": 276.0, "colour": Color("b08a3a"), "shell": Color("a59a80"), "number": "66",
		"ends": ["SALT", "LAKE"], "stops": [[-560.0, "SIDINGS"], [-343.0, "TANNERY HIGH LEVEL"], [-150.0, "ST JUDE HIGH LEVEL"], [50.0, "OLD TOWN"], [213.0, "STARVUE HIGH LEVEL"]]},
	{"id": "mercy", "name": "MERCY LINE", "along": "z", "at": X, "y": HIGH, "lo": -632.0, "hi": 276.0, "colour": Color("8c2a22"), "shell": Color("b9b3a4"), "number": "41",
		"ends": ["SALT", "LAKE"], "stops": [[-560.0, "FAIRGROUND"], [-343.0, "COLD STORE HIGH LEVEL"], [-150.0, "MERCY HIGH LEVEL"], [50.0, "GLASS STREET"], [213.0, "SUPPER HIGH LEVEL"]]},
]
# The low lines a high line crosses, and which of its stops stands over each.
const CROSS := [[-370.0, -343.0, "levee"], [-177.0, -150.0, "county"], [186.0, 213.0, "lake"]]
const ALONE := [-560.0, 50.0]     # high stops with a stair of their own from the street

# Where `u`, `v` of a line is: the high lines' platforms face the middle of town.
static func world(line: Dictionary, u: float, y: float, v: float) -> Vector3:
	if line.along == "x": return Vector3(u, y, line.at + v)
	return Vector3(line.at - signf(line.at) * v, y, u)

static func frame(line: Dictionary) -> Transform3D:
	if line.along == "x": return Transform3D(Basis(), Vector3(0, line.y, line.at))
	var in_ := -signf(line.at)      # local x runs along the line, local z towards the platform
	return Transform3D(Basis(Vector3(0, 0, -in_), Vector3.UP, Vector3(in_, 0, 0)), Vector3(line.at, line.y, 0))

static func _box(s, line: Dictionary, u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, mat) -> void:
	var a := world(line, u0, y0, v0)
	var b := world(line, u1, y1, v1)
	s.box(a.x, b.x, a.z, b.z, y0, y1, mat)

# Decks, platforms and stairs: everything that is stood on. Called before the county is joined.
static func build(s, cement, steel) -> void:
	var County = load("res://vault/hog_county.gd")
	for line: Dictionary in LINES:
		_box(s, line, line.lo, line.hi, -2, 2, line.y - 2.1, line.y - 1.32, cement)
		for stop: Array in line.stops:
			var u: float = stop[0]
			var id := "%s_%d" % [line.id, u]
			_box(s, line, u - 28, u + 26, NEAR, BACK, line.y - 0.9, line.y, cement)
			s.node(id, world(line, u + 3.0, line.y, 3.8))
			s.node(id + "end", world(line, u - 25.0, line.y, 3.8))
			s.chain([id + "end", id])
			s.pickups.append({"kind": "ammo" if int(absf(u)) % 4 == 0 else "health", "pos": world(line, u - 9, line.y + 0.9, 4.2)})
			if line.along == "z": continue
			if u == 0.0:
				# Off the levee road itself: a ramp up on to a landing, then the stair out over the water.
				s.box(-14, -7, line.at + BACK, line.at + BACK + 4, -2.4, 0.5, cement)
				s.ramp_x("Levee stop", Vector3(-3.6, 0, line.at + 9), Vector3(-7.0, 0.5, line.at + 9), 4.0, cement)
				s.flight("Levee stair", Vector3(-10, 0.5, line.at + 9), Vector3(-42, line.y, line.at + 9), 4.0, cement)
				s.box(-47, -42, line.at + NEAR, line.at + BACK + 4, line.y - 0.9, line.y, cement)
				s.box(-42, -28, line.at + NEAR, line.at + BACK, line.y - 0.9, line.y, cement)
				s.node(id + "foot", Vector3(-8.5, 0.5, line.at + 9))
				s.node(id + "top", Vector3(-44, line.y, line.at + 9))
				s.node(id + "in", Vector3(-44, line.y, line.at + 3.9))
				s.chain(["lev1", id + "foot", id + "top", id + "in", id + "end"])
				continue
			var z: float = line.at + BACK + 2.0
			s.box(u - 28, u - 23, line.at + BACK, line.at + BACK + 4, line.y - 0.9, line.y, steel)
			s.flight("Line stair", Vector3(u + 10, 0, z), Vector3(u - 23, line.y, z), 4.0, cement)
			s.node(id + "kerb", Vector3(u + 15.0, 0.02, line.at))
			s.node(id + "foot", Vector3(u + 12.6, 0.05, z))
			s.node(id + "top", Vector3(u - 25, line.y, z))
			var street := "lake_road" if u == -44.0 else "county_%d_%d" % [int(signf(u)) * (360 if absf(u) > 300 else 260), int(line.at)]
			s.chain([street, id + "kerb", id + "foot", id + "top", id + "end"])
	for line: Dictionary in LINES:
		if line.along == "x": continue
		var d := signf(line.at)
		for u: float in ALONE:
			var id := "%s_%d" % [line.id, u]
			var turn := HIGH * 0.5
			var u0 := u + 14.0
			var foot := world(line, u0, 0.08, 13.6)
			var half := world(line, u0 - 28, turn, 13.6)
			s.flight("High stair", foot, half, 3.0, cement)
			_box(s, line, u0 - 31, u0 - 28, 8.9, 15.1, turn - 0.5, turn, steel)
			_box(s, line, u0 - 30.8, u0 - 30.2, 9.2, 9.8, 0, turn - 0.5, steel)
			_box(s, line, u0 - 30.8, u0 - 30.2, 14.3, 14.9, 0, turn - 0.5, steel)
			s.flight("High stair", world(line, u0 - 28, turn, 10.4), world(line, u0, HIGH, 10.4), 3.0, cement)
			_box(s, line, u0, u0 + 3, BACK, 11.9, HIGH - 0.5, HIGH, steel)
			_box(s, line, u0 + 2.2, u0 + 2.8, 11.2, 11.8, 0, HIGH - 0.5, steel)
			s.node(id + "foot", world(line, u0 + 1.0, 0.1, 13.6))
			s.node(id + "half", world(line, u0 - 29.5, turn, 13.6))
			s.node(id + "turn", world(line, u0 - 29.5, turn, 10.4))
			s.node(id + "top", world(line, u0 + 1.5, HIGH, 10.4))
			s.node(id + "door", world(line, u0 + 1.5, HIGH, 3.9))
			s.chain(["county_%d_%d" % [int(line.at), -490 if u < 0 else 94], id + "foot", id + "half", id + "turn", id + "top", id + "door", id])
		for meet: Array in CROSS:
			# From the low platform along a gallery, up a stair, and out on to the high one.
			var z: float = meet[0]
			var inner := d * 239.0 if d < 0 else d * 237.0
			s.box(inner, d * 253.0, z + NEAR, z + BACK, LOW - 0.6, LOW, steel)
			s.flight("Interchange", Vector3(d * 250.5, LOW, z + BACK), Vector3(d * 250.5, HIGH, z + BACK + 24), 4.0, cement)
			s.box(d * 248.5, d * 253.0, z + BACK + 24, z + BACK + 27, HIGH - 0.6, HIGH, steel)
			for at: Array in [[246.6, z + 6.6], [246.6, z + BACK + 25.5]]:
				s.box(d * at[0] - 0.25, d * at[0] + 0.25, at[1] - 0.25, at[1] + 0.25, 0, (LOW if at[1] < z + BACK else HIGH) - 0.6, steel)
			s.box(d * 246.6 - 0.25, d * 249.0, z + BACK + 25.2, z + BACK + 25.8, HIGH - 1.0, HIGH - 0.6, steel)
			for rail: float in [248.3, 252.7]:
				s.trim(d * rail - 0.05, d * rail + 0.05, z + BACK + 24, z + BACK + 27, HIGH + 0.95, HIGH + 1.05, steel)
			var id := "%s_%d" % [line.id, meet[1]]
			s.node(id + "low", Vector3(d * 250.5, LOW, z + 3.8))
			s.node(id + "high", Vector3(d * 250.5, HIGH, z + BACK + 25.5))
			s.node(id + "door", world(line, z + BACK + 25.5, HIGH, 3.9))
			var low := "stop_%d%s" % [int(d) * 211, "board"] if meet[2] == "county" else "%s_%d" % [meet[2], int(d) * 211]
			s.chain([low, id + "low", id + "high", id + "door", id])

# ------------------------------------------------------------------ steel, rust and what hangs from it

static func dress(k) -> void:
	k.rng.seed = 40117
	var Kit := k.get_script() as Script
	var rust: Color = Kit.RUST
	var streets := [0.0]
	for x in [160.0, 260.0, 360.0, 460.0]: streets.append_array([x, -x])
	var all := LINES.duplicate()
	all.append({"id": "county", "name": "COUNTY LINE", "along": "x", "at": -177.0, "y": LOW, "lo": -508.0, "hi": 508.0, "colour": Color("b54b27"),
		"stops": [[-390.0, "DRY DOCK"], [-211.0, "ST JUDE"], [-44.0, "CENTRAL"], [211.0, "MERCY"], [390.0, "EASTGATE"]]})
	for line: Dictionary in all:
		k.frame = frame(line)
		var y: float = line.y
		var blocked: Array = streets if line.along == "x" else [-610.0, -490.0, -370.0, -366.0, -270.0, -230.0, -190.0, -177.0, -170.0, -100.0, 0.0, 94.0, 186.0, 192.0]
		var u: float = line.lo + 8.0
		var n := 0
		while u < line.hi - 4.0:
			n += 1
			var clear := not blocked.any(func(b): return absf(u - b) < 10.0)
			# The latticed sides, a span at a time.
			for v in [-2.05, 2.05]:
				if not _at_stop(line, u + 5) or v < 0:
					k.box("metal", Vector3(u + 5, -0.35, v), Vector3(10.0, 0.12, 0.12), rust, false)
					for i in 4: k.box("metal", Vector3(u + 1.25 + i * 2.5, -0.95, v), Vector3(2.75, 0.09, 0.07), rust * 0.85, false, Vector3(0, 0, 0.44 if i % 2 else -0.44))
				k.box("metal", Vector3(u + 5, -1.6, v), Vector3(10.0, 0.5, 0.16), rust * 0.8, false)
			if clear and n % 2 == 1 and line.id != "county":
				var foot := -y if line.along == "z" or absf(u) > 140 or line.at > 0 else -y - 3.0
				for v: float in [-7.2, 6.2 if _at_stop(line, u) else 7.2]:
					k.box("metal", Vector3(u, (foot - 2.1) * 0.5, v), Vector3(0.5, -foot - 2.1, 0.5), rust * 0.75)
					k.box("concrete", Vector3(u, foot + 0.35, v), Vector3(1.1, 0.9, 1.1), Color(0.5, 0.5, 0.47), false)
					k.box("metal", Vector3(u, -3.4, signf(v) * 5.4), Vector3(0.2, 0.2, 4.4), rust * 0.75, false, Vector3(signf(v) * 0.72, 0, 0))
				k.box("metal", Vector3(u, -2.35, 0), Vector3(0.6, 0.6, 15.2), rust * 0.75, false)
				if n % 6 == 3:
					k.lit(Vector3(u, -2.75, 0), Vector3(0.3, 0.16, 1.2), Kit.SICK if n % 12 == 3 else Kit.HELL, 1.2)
					k.shine(Vector3(u, foot + 0.03, 0), Kit.SICK if n % 12 == 3 else Kit.HELL, 8.0, 0.34)
				if n % 4 == 1:
					for v in [-4.4, 4.6]:
						if k.rng.randf() < 0.55: k.side_of_meat(Vector3(u, -2.6, v), 1.15, PI * 0.5)
			u += 10.0
		for v in [-2.3, 2.3]:                    # the wires beside the rails
			for i in int((line.hi - line.lo) / 40.0): k.wire(Vector3(line.lo + i * 40.0, -2.2, v), Vector3(line.lo + (i + 1) * 40.0, -2.2, v), 0.35, 0.03)
		for stop: Array in line.stops: _station(k, line, stop, Kit)

static func _at_stop(line: Dictionary, u: float) -> bool:
	return line.stops.any(func(s): return u > s[0] - 47.0 and u < s[0] + 26.0) if line.id == "levee" else line.stops.any(func(s): return u > s[0] - 28.0 and u < s[0] + 26.0)

# A platform after the last crowd: the map of the lines, what they left, the lamps that still work.
static func _station(k, line: Dictionary, stop: Array, Kit: Script) -> void:
	var u: float = stop[0]
	var keep: Transform3D = k.frame
	k.frame = keep * Transform3D(Basis(), Vector3(u, 0, 0))
	var n := absi(hash(stop[1]))
	# Rail along the back, open where the stairs come up.
	for i in 13:
		var at := -21.0 + i * 3.75
		if line.along == "z" and ((at > 11.0 and at < 19.0) if u in ALONE else (at > 1.0 and at < 9.0)): continue
		if at + 3.75 > 26.0: continue
		k.box("metal", Vector3(at + 1.8, 1.05, BACK - 0.08), Vector3(3.6, 0.08, 0.08), Kit.RUST, false)
		k.box("metal", Vector3(at + 1.8, 0.55, BACK - 0.08), Vector3(3.6, 0.05, 0.05), Kit.RUST, false)
		k.box("metal", Vector3(at, 0.53, BACK - 0.08), Vector3(0.09, 1.06, 0.09), Kit.RUST, false)
	_map(k, Vector3(-12.0, 2.0, BACK - 0.55), PI, stop[1], Kit)
	k.box("metal", Vector3(-1, -0.5, BACK + 0.04), Vector3(54, 0.8, 0.10), (line.colour as Color) * 0.8, false)
	k.words(str(stop[1]), Vector3(-1, -0.52, BACK + 0.11), 0, 0.62, Color(0.80, 0.72, 0.55))
	for i in 2:
		k.lit(Vector3(-20 + i * 40, 3.68, 3.4), Vector3(0.2, 0.1, 2.0), [Kit.HELL, Kit.SICK, Kit.PALE][(n + i) % 3], 1.3)
	k.light(Vector3(-18, 3.6, 4.0), Vector3(-18, 0, 4.4), 9, 4.0, [Kit.HELL, Kit.SICK, Kit.PALE][n % 3], 74)
	if line.along == "z" and not u in ALONE: k.frame = k.frame.translated_local(Vector3(9.5, 0, 0))      # off the stair's doorstep
	match n % 6:
		0:
			for i in 4: k.body_bag(Vector3(5.0 + i * 1.2, 0, 5.4), 0.1 * (i - 1.5))
		1:
			k.candles(Vector3(6.5, 0, 5.3), 1.1, 18)
			k.skull(Vector3(6.5, 0, 5.4), 1.5, PI)
		2:
			for i in 3: k.side_of_meat(Vector3(4.0 + i * 1.7, 3.75, 5.2), 1.0, 0.5 * i)
			k.stain(Vector3(5.7, 0, 5.2), 2.0)
		3:
			k.cage(Vector3(7.0, 0, 5.6), Vector3(2.0, 2.0, 1.8), PI)
		4:
			for i in 7: k.box("paint", Vector3(3.6 + i * 0.75, 0.22, 5.4 + 0.3 * (i % 2)), Vector3(0.6, 0.42, 0.26), [Color(0.4, 0.26, 0.18), Color(0.25, 0.3, 0.38), Color(0.45, 0.2, 0.18)][i % 3], false, Vector3(0, i * 0.7, 0))
			k.stain(Vector3(5, 0, 5), 1.4)
		5:
			k.sandbags(Vector3(3.6, 0, 5.6), Vector3(7.6, 0, 5.6), 3)
			k.brazier(Vector3(9.4, 0, 5.4))
	for i in 4: k.stain(Vector3(k.rng.randf_range(-24, 22), 0, k.rng.randf_range(3.2, 5.4)), k.rng.randf_range(0.8, 1.8))
	k.frame = keep

# The network on a board: every line in its colour, every stop a dot, this one ringed.
static func _map(k, where: Vector3, yaw: float, here: String, Kit: Script) -> void:
	var keep: Transform3D = k.frame
	k.frame = keep * Transform3D(Basis(Vector3.UP, yaw), where)
	k.box("paint", Vector3.ZERO, Vector3(4.4, 2.5, 0.10), Color(0.10, 0.09, 0.08), false)
	k.box("paint", Vector3(0, -0.08, 0.06), Vector3(4.2, 2.16, 0.02), Color(0.92, 0.86, 0.70), false)
	for x in [-1.9, 1.9]: k.box("metal", Vector3(x, -1.0, -0.02), Vector3(0.1, 2.0, 0.1), Kit.DARK, false)
	k.words("HOBB COUNTY TRANSIT", Vector3(0, 1.12, 0.06), 0, 0.17, Color(1.0, 0.9, 0.65))
	var put := func(x: float, z: float) -> Vector3: return Vector3(x / 508.0 * 1.95, -0.22 - (z + 178.0) / 454.0 * 0.86, 0.075)
	var rows := LINES.duplicate()
	rows.append({"id": "county", "along": "x", "at": -177.0, "lo": -508.0, "hi": 508.0, "colour": Color("b54b27"), "stops": [[-390.0, "DRY DOCK"], [-211.0, "ST JUDE"], [-44.0, "CENTRAL"], [211.0, "MERCY"], [390.0, "EASTGATE"]]})
	for line: Dictionary in rows:
		var a: Vector3 = put.call(line.lo, line.at) if line.along == "x" else put.call(line.at, line.lo)
		var b: Vector3 = put.call(line.hi, line.at) if line.along == "x" else put.call(line.at, line.hi)
		var col: Color = line.colour
		k.lit((a + b) * 0.5, Vector3(absf(a.x - b.x) + 0.05, absf(a.y - b.y) + 0.05, 0.012), col, 0.32)
		for stop: Array in line.stops:
			var p: Vector3 = put.call(stop[0], line.at) if line.along == "x" else put.call(line.at, stop[0])
			var me: bool = stop[1] == here
			k.box("paint", p + Vector3(0, 0, 0.012), Vector3.ONE * (0.15 if me else 0.09) * Vector3(1, 1, 0.1), Color(0.02, 0.02, 0.02), false)
			if me: k.lit(p + Vector3(0, 0, 0.022), Vector3(0.09, 0.09, 0.012), Kit.HELL, 1.3)
	k.frame = keep

# ------------------------------------------------------------------ the trains

static func railway(parent, game) -> void:
	for line: Dictionary in LINES:
		var cfg: Dictionary = Rail.KICKFLIP.duplicate(true)
		var side := 1
		var track: float = line.at
		if line.along == "z":
			# The train runs along its own x; its node is turned to lay that along the street.
			track = -line.at
			side = -1 if line.at < 0 else 1
		cfg.merge({"name": line.id, "y": line.y, "z": track, "turn": [line.lo + 32.0, line.hi - 32.0], "track": [line.lo, line.hi],
			"ends": line.ends, "stops": [], "stations": [], "vmax": 34.0, "dwell": 12.0}, true)
		cfg.style.merge({"stripe": line.colour, "shell": line.shell, "wear": 0.85, "number": line.number, "line": line.name,
			"ads": [["THEY EAT WHAT YOU ARE", Color("f99b65")], ["MERCY GENERAL  NO BEDS", Color("acdfcf")], ["HOBB & DAUGHTER", Color("f7c466")]]}, true)
		for stop: Array in line.stops:
			var u: float = stop[0]
			cfg.stops.append({"x": u, "name": stop[1], "side": side})
			cfg.stations.append({"x0": u - 26, "x1": u + 26, "edge": track + side * NEAR, "back": track + side * BACK, "side": side,
				"canopy": true, "benches": true, "wall": false, "room": false, "vending": false, "machines_x": u + 20.0,
				"accent": line.colour, "sign": Color("ffce76"), "line": line.name})
		var train = Rail.install_config(parent, game, cfg)
		if line.along == "z": train.rotation.y = -PI * 0.5
		settle(train)

# Twenty-five platforms' worth of benches and lamps is a lot to draw through fog: each shows within reach.
static func settle(train: Node3D) -> void:
	for station in train.get_children():
		if not str(station.name).begins_with("Station_"): continue
		for part in station.find_children("*", "", true, false):
			if part is OmniLight3D:
				part.distance_fade_enabled = true
				part.distance_fade_begin = 45.0
				part.distance_fade_length = 15.0
			elif part is Label3D: part.visibility_range_end = 70.0
			elif part is GeometryInstance3D:
				var small: bool = not (part is MeshInstance3D and part.mesh is BoxMesh and part.mesh.size.x > 20.0)
				part.visibility_range_end = 110.0 if small else 260.0
