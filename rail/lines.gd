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
		"wall": false, "room": false, "machines_x": -99.0, "access_x": -38.0, "accent": Color("1fbfd6"), "sign": Color("5fe8ff"), "line": "BAYSIDE"},
}

const LINES := {"neon": NEON}

static func install(parent: Node3D, game, key: String) -> Node3D:
	var cfg: Dictionary = LINES[key]
	var train = Train.new()
	train.name = "Railway_" + key
	parent.add_child(train)
	train.setup(game, cfg)
	var lo: float = float(cfg.turn[0]) - 32.0
	var hi: float = float(cfg.turn[1]) + 32.0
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
