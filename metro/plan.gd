extends RefCounted
# The big city's plan: where each finished district stands, what is trimmed off its edges, and the
# streets between. x east, z south, the sea along the south. Every district keeps its own directions.
#
#      MIDNIGHT INTERCHANGE   |   REDLINE CITY
#      ---------------- NORTH AVENUE ----------------
#      HALFMOON      | KICKFLIP | DOWNTOWN | LOWLINE | EASTSIDE
#      ---------------- the Bayside viaduct ---------
#      PALMGROVE     | THE FRONT | NEON SHORES | PORT
#
# and east of all of it, over East Drive, HOBB COUNTY: Fogbound and the bayou with the town round them.
#
# crop: what is kept, in the district's own metres [x0, x1, z0, z1]. Outside it stood the walls, the
# painted skylines and the fog domes that ended each map. drop: boxes taken out of what is kept, for
# the gates that are open now and the trains that only pretended.
const TILE := 64.0
const BLOCK := 4         # tiles to a side of what stands for them from afar (tools/metro_far.gd)

const DISTRICTS := {
	"midnight": {"map": 17, "at": Vector3(-580, 0, -690), "crop": [-499.8, 499.8, -478.0, 419.8], "drop": []},
	"redline": {"map": 16, "at": Vector3(520, 0, -640), "crop": [-519.5, 519.5, -379.5, 375.5], "drop": [
		AABB(Vector3(498, -0.2, 286), Vector3(30, 9, 28)), AABB(Vector3(-528, -0.2, 286), Vector3(30, 9, 28)), AABB(Vector3(-14, -0.2, 354), Vector3(28, 9, 30))]},
	"kickflip": {"map": 12, "at": Vector3(-330, 0, 166), "crop": [-166.0, 166.0, -130.0, 143.8], "drop": []},
	"lowline": {"map": 8, "at": Vector3(712, 0, 89.4), "crop": [-171.3, 171.3, -137.2, 137.2], "drop": [AABB(Vector3(21.3, -6.98, -105.95), Vector3(1.4, 5.9, 5.9))]},
	"neon": {"map": 13, "at": Vector3(150, 0, 457.3), "crop": [-277.0, 277.0, -206.0, 330.0], "drop": []},
	# These two are the Hogpocalypse's, built sound (`living` in vault/streets.gd), not taken from a map.
	"fogbound": {"living": true, "at": Vector3(1570, 0, -6), "crop": [-140.0, 140.0, -165.0, 105.0], "drop": []},
	"bayou": {"living": true, "at": Vector3(1570, 0, -6), "crop": [-140.0, 140.0, -555.0, -310.0], "drop": []},
}

# Where the old Vice arena used to be let in: metro/halfmoon.gd draws it, its ground too, up to the canal.
const HALFMOON := Rect2(-1020.0, -205.0, 496.0, 410.0)

# What each part of town is called, on the Hogpocalypse's map and over your head: [its middle, name].
const QUARTERS := {"UNION SQUARE": Vector2(35, -33), "GREAT PARK": Vector2(35, 100), "MERIDIAN": Vector2(175, -33), "CITY HALL": Vector2(310, -33), "FINANCE DISTRICT": Vector2(450, -60), "MUSEUM ROW": Vector2(230, 130), "FLAMINGO": Vector2(-110, 150), "OLD TOWN": Vector2(-255, -110),
	"MIDNIGHT INTERCHANGE": Vector2(-580, -690), "REDLINE CITY": Vector2(520, -640), "HALFMOON": Vector2(-775, 25), "KICKFLIP": Vector2(-330, 166), "LOWLINE": Vector2(712, 89), "EASTSIDE": Vector2(990, 0),
	"NEON SHORES": Vector2(150, 457), "PALMGROVE": Vector2(-780, 430), "THE FRONT": Vector2(-250, 480), "THE PORT": Vector2(780, 440),
	"HOBB": Vector2(1570, -236), "FOGBOUND": Vector2(1570, 0), "THE BAYOU": Vector2(1570, -440), "ST JUDE": Vector2(1260, -80), "MERCY ROW": Vector2(1880, -80), "ASH MILL": Vector2(1240, -470),
	"FAIRGROUND": Vector2(1880, -520), "HOBB LAKE": Vector2(1570, 200)}
static func district(at: Vector3) -> String:
	var best := ""
	var least := INF
	for name: String in QUARTERS:
		var off := Vector2(at.x, at.z).distance_squared_to(QUARTERS[name])
		if off < least:
			least = off
			best = name
	return best

static func tile_of(at: Vector3) -> Vector2i: return Vector2i(floori(at.x / TILE), floori(at.z / TILE))


# Baked one at a time, laid down in this order. The last ones are new: metro/fabric.gd builds them.
const NEW := ["streets", "downtown", "midtown", "eastside", "palmgrove", "front", "port", "hobb", "halfmoon"]
const GILD := {"gild_lowline": "lowline"}      # what the city adds to a finished district (metro/gild.gd): bake after it
const RUINS := ["ruin_downtown", "ruin_midtown", "ruin_front", "ruin_hobb_n", "ruin_hobb_s"]      # laid over the city for the Hogpocalypse only (metro/ruin.gd)
const ALL := ["midnight", "redline", "kickflip", "lowline", "neon", "fogbound", "bayou", "streets", "downtown", "midtown", "eastside", "palmgrove", "front", "port", "hobb", "halfmoon", "gild_lowline"]
# You step off the kerb somewhere different each time: the square before Central Station first.
const START := Vector3(37.0, 0.4, 30.0)
const STARTS := [START, Vector3(-775, 0.4, -50), Vector3(-255, 0.4, -150), Vector3(20, 0.4, 118), Vector3(174, 0.4, 26), Vector3(310, 0.4, 24), Vector3(-255, 0.4, 566), Vector3(-700, 0.4, 566), Vector3(750, 0.4, -178.8), Vector3(480, 0.4, 566), Vector3(1540, 0.4, -178.0), Vector3(1500, 0.4, 172.0)]
const MODULE := Vector3(60.0, 1.0, 24.0)
const BOUNDS := Rect2(-1190.0, -1240.0, 3320.0, 2140.0)

# Open swamp, where whatever stands stands on the bottom.
static func wet(at: Vector3) -> bool: return at.x > 1130.0 and at.z > 214.0 or at.x > 1430.0 and at.x < 1710.0 and at.z > -561.0 and at.z < -316.0 and absf(at.x - 1570.0) > 7.0

# What stands in a quarter's place in the ruined city: the same town from the same script, not made sound.
const HORROR := {"fogbound": "horror_fogbound", "bayou": "horror_bayou"}

static func offset(id: String) -> Vector3: return DISTRICTS[id].at if DISTRICTS.has(id) else Vector3.ZERO

# Whether a place in the district's own metres is still there after the trimming.
static func kept(id: String, at: Vector3) -> bool:
	if not DISTRICTS.has(id): return true
	var c: Array = DISTRICTS[id].crop
	return at.x > c[0] + 1.0 and at.x < c[1] - 1.0 and at.z > c[2] + 1.0 and at.z < c[3] - 1.0
