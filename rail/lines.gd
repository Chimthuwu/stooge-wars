extends RefCounted
# The railway lines, one per map: where the track runs, where the trains stop, and what they look like.
# install() lays the track, builds the train and fits its stations.

const Train := preload("res://rail/train.gd")
const Station := preload("res://rail/station.gd")

# Neon Shores: the Bayside monorail along the seafront viaduct. It stops at the platform the stair tower
# serves, runs out to either end of the viaduct and back.
const NEON := {
	"name": "bayside",
	"y": 25.0, "z": -157.3, "turn": [-238.0, 238.0], "cars": 3, "vmax": 30.0, "accel": 2.8, "dwell": 22.0, "hold": 6.0,
	"ends": ["WEST POINT", "EAST POINT"],
	"stops": [{"x": -67.3, "name": "BAYSIDE", "side": -1}],
	"style": {
		"shell": Color("eef3f5"), "stripe": Color("1fbfd6"), "roof": Color("9aa6ad"), "inside": Color("f1ede4"), "floor": Color("5d6670"),
		"seat": Color("1d8f9d"), "seat2": Color("ff6fa8"), "door": Color("c8d3d8"), "light": Color("fff4dc"), "sign": Color("5fe8ff"),
		"number": "0701", "line": "BAYSIDE",
		"ads": [["SEASIDE SPA", Color("ff6fa8")], ["TIDE & TWINE", Color("ffb648")], ["AQUARIUM  OPEN LATE", Color("5fe8ff")]],
	},
	"station": {"x0": -104.0, "x1": -30.6, "edge": -161.2, "back": -167.6, "side": -1, "canopy": false, "benches": false,
		"wall": false, "room": false, "machines_x": -99.0, "vending_x": -46.0, "access_x": -38.0, "access_z": -164.4, "accent": Color("1fbfd6"), "sign": Color("5fe8ff"), "line": "BAYSIDE"},
}

# Kickflip District: the commuter line over the south pavement, from one tower portal to the other. One
# stop, KICKFLIP, at the top of the long station stairs (vault/kickflip_district.gd _station). The train
# runs out into each portal and back.
const KICKFLIP := {
	"name": "kickflip",
	"y": 23.0, "z": 134.0, "turn": [-203.0, 203.0], "track": [-229.0, 229.0], "cars": 3, "vmax": 26.0, "accel": 2.4, "dwell": 24.0, "hold": 6.0,
	"ends": ["WEST TOWER", "EAST TOWER"],
	"stops": [{"x": 20.0, "name": "KICKFLIP", "side": 1}],
	"style": {
		"shell": Color("e8e1d4"), "stripe": Color("ff7a1c"), "roof": Color("7d7468"), "inside": Color("e4dccb"), "floor": Color("4b4a4c"),
		"seat": Color("d9622b"), "seat2": Color("2f4858"), "door": Color("b9b0a0"), "light": Color("ffe9c4"), "sign": Color("ffb648"),
		"number": "KD-12", "line": "CANAL LINE", "wear": 0.35,
		"ads": [["DECK & DEMOLISH", Color("c8f050")], ["PUMPHOUSE PIZZA", Color("ff8a3c")], ["GRIND SUPPLY CO", Color("5fe8ff")]],
	},
	"station": {"x0": -6.0, "x1": 46.0, "edge": 135.82, "back": 139.0, "side": 1, "canopy": true, "benches": true,
		"wall": true, "room": false, "machines_x": 36.0, "accent": Color("ff7a1c"), "sign": Color("ffb648"), "line": "CANAL LINE"},
}

const LINES := {"neon": NEON, "kickflip": KICKFLIP}

static func install(parent: Node3D, game, key: String) -> Node3D:
	var cfg: Dictionary = LINES[key]
	var train = Train.new()
	train.name = "Railway_" + key
	parent.add_child(train)
	train.setup(game, cfg)
	var track: Array = cfg.get("track", [float(cfg.turn[0]) - 32.0, float(cfg.turn[1]) + 32.0])
	var lo: float = float(track[0])
	var hi: float = float(track[1])
	Station.lay_track(train, lo, hi, float(cfg.y), float(cfg.z), float(cfg.style.get("wear", 0.0)))
	Station.buffer(train, lo + 4.0, -1.0, float(cfg.y), float(cfg.z))
	Station.buffer(train, hi - 4.0, 1.0, float(cfg.y), float(cfg.z))
	if cfg.has("station"):
		var spec: Dictionary = cfg.station.duplicate()
		spec.stop = 0
		spec.name = cfg.stops[0].name
		spec.y = cfg.y
		train.station_info = Station.fit(train, train, spec)
	return train
