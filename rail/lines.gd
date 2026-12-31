extends RefCounted
# The railway lines, one per map: where the track runs, where the trains stop, and what they look like.
# install() lays the track, builds the train and fits its stations.

const Train := preload("res://rail/train.gd")
const Station := preload("res://rail/station.gd")

# Neon Shores: the Bayside monorail along its viaduct. Three stations, each up its own stair tower
# (vault/neon_north.gd): Coral Gardens in the west, Bayside in the middle, the Starlite drive-in in the east.
const NEON := {
	"name": "bayside",
	"y": 25.0, "z": -157.3, "turn": [-238.0, 238.0], "cars": 3, "vmax": 30.0, "accel": 2.8, "dwell": 22.0, "hold": 6.0,
	"ends": ["WEST POINT", "EAST POINT"],
	"stops": [{"x": -176.0, "name": "CORAL GARDENS", "side": -1}, {"x": -67.3, "name": "BAYSIDE", "side": -1}, {"x": 204.0, "name": "STARLITE", "side": -1}],
	"style": {
		"shell": Color("eef3f5"), "stripe": Color("1fbfd6"), "roof": Color("9aa6ad"), "inside": Color("f1ede4"), "floor": Color("5d6670"),
		"seat": Color("1d8f9d"), "seat2": Color("ff6fa8"), "door": Color("c8d3d8"), "light": Color("fff4dc"), "sign": Color("5fe8ff"),
		"number": "0701", "line": "BAYSIDE",
		"ads": [["SEASIDE SPA", Color("ff6fa8")], ["TIDE & TWINE", Color("ffb648")], ["AQUARIUM  OPEN LATE", Color("5fe8ff")]],
	},
	# One platform fitting per stop, west to east.
	"stations": [
		{"x0": -213.4, "x1": -140.0, "edge": -161.2, "back": -167.6, "side": -1, "canopy": false, "benches": false,
			"wall": false, "room": false, "machines_x": -208.0, "vending_x": -158.0, "access_x": -147.0, "access_z": -164.4, "accent": Color("35b85a"), "sign": Color("9dff8a"), "line": "BAYSIDE"},
		{"x0": -104.0, "x1": -30.6, "edge": -161.2, "back": -167.6, "side": -1, "canopy": false, "benches": false,
			"wall": false, "room": false, "machines_x": -99.0, "vending_x": -46.0, "access_x": -38.0, "access_z": -164.4, "accent": Color("1fbfd6"), "sign": Color("5fe8ff"), "line": "BAYSIDE"},
		{"x0": 167.6, "x1": 241.0, "edge": -161.2, "back": -167.6, "side": -1, "canopy": false, "benches": false,
			"wall": false, "room": false, "machines_x": 173.0, "vending_x": 223.0, "access_x": 234.0, "access_z": -164.4, "accent": Color("ff5fa8"), "sign": Color("ff8ac4"), "line": "BAYSIDE"},
	],
}

# Kickflip District: the commuter line over the south pavement, from one tower portal to the other. Two
# stations, each at the top of long stairs (vault/kickflip_district.gd _station): SKATEPARK in the west,
# KICKFLIP in the east. The train runs out into each portal and back.
const KICKFLIP := {
	"name": "kickflip",
	"y": 23.0, "z": 134.0, "turn": [-203.0, 203.0], "track": [-229.0, 229.0], "cars": 3, "vmax": 26.0, "accel": 2.4, "dwell": 24.0, "hold": 6.0,
	"ends": ["WEST TOWER", "EAST TOWER"],
	"stops": [{"x": -120.0, "name": "SKATEPARK", "side": 1}, {"x": 20.0, "name": "KICKFLIP", "side": 1}],
	"style": {
		"shell": Color("e8e1d4"), "stripe": Color("ff7a1c"), "roof": Color("7d7468"), "inside": Color("e4dccb"), "floor": Color("4b4a4c"),
		"seat": Color("d9622b"), "seat2": Color("2f4858"), "door": Color("b9b0a0"), "light": Color("ffe9c4"), "sign": Color("ffb648"),
		"number": "KD-12", "line": "CANAL LINE", "wear": 0.35,
		"ads": [["DECK & DEMOLISH", Color("c8f050")], ["PUMPHOUSE PIZZA", Color("ff8a3c")], ["GRIND SUPPLY CO", Color("5fe8ff")]],
	},
	"stations": [{"x0": -146.0, "x1": -94.0, "edge": 135.82, "back": 139.0, "side": 1, "canopy": true, "benches": true,
		"wall": true, "room": false, "machines_x": -104.0, "accent": Color("35b85a"), "sign": Color("9dff8a"), "line": "CANAL LINE"},
		{"x0": -6.0, "x1": 46.0, "edge": 135.82, "back": 139.0, "side": 1, "canopy": true, "benches": true,
		"wall": true, "room": false, "machines_x": 36.0, "accent": Color("ff7a1c"), "sign": Color("ffb648"), "line": "CANAL LINE"}],
}

const LINES := {"neon": NEON, "kickflip": KICKFLIP}

static func install(parent: Node3D, game, key: String) -> Node3D:
	return install_config(parent,game,LINES[key],key)

static func install_config(parent: Node3D, game, cfg: Dictionary, key := "") -> Node3D:
	if key.is_empty(): key = cfg.name
	var train = Train.new()
	train.name = "Railway_" + key
	parent.add_child(train)
	train.setup(game, cfg)
	var track: Array = cfg.get("track", [float(cfg.turn[0]) - 32.0, float(cfg.turn[1]) + 32.0])
	var lo: float = float(track[0])
	var hi: float = float(track[1])
	var wear := float(cfg.style.get("wear", 0.0))
	if cfg.has("rise"):      # level, a slope, and level again
		var a: Array = cfg.rise[0]
		var b: Array = cfg.rise[1]
		Station.lay_track(train, lo, a[0], a[1], float(cfg.z), wear)
		Station.lay_track(train, b[0], hi, b[1], float(cfg.z), wear)
		for i in 12:
			var x0 := lerpf(a[0], b[0], i / 12.0)
			var x1 := lerpf(a[0], b[0], (i + 1) / 12.0)
			var slope := Node3D.new()
			slope.name = "Slope%d" % i
			slope.position = Vector3((x0 + x1) * 0.5, (train.height(x0) + train.height(x1)) * 0.5, 0)
			slope.rotation.z = atan2(train.height(x1) - train.height(x0), x1 - x0)
			train.add_child(slope)
			Station.lay_track(slope, (x0 - x1) * 0.5, (x1 - x0) * 0.5, 0.0, float(cfg.z), wear)
	else: Station.lay_track(train, lo, hi, float(cfg.y), float(cfg.z), wear)
	Station.buffer(train, lo + 4.0, -1.0, train.height(lo), float(cfg.z))
	Station.buffer(train, hi - 4.0, 1.0, train.height(hi), float(cfg.z))
	var fittings: Array = cfg.get("stations", [])
	for i in mini(fittings.size(), train.stops.size()):      # stops are in order west to east by now
		var spec: Dictionary = fittings[i].duplicate()
		spec.stop = i
		spec.name = train.stops[i].name
		spec.y = train.height(train.stops[i].x)
		var info: Dictionary = Station.fit(train, train, spec)
		if train.station_info.is_empty():
			train.station_info = info
	return train
