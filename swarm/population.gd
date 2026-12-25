extends RefCounted
# How many enemies a map can hold. Both swarm modes (zombie_director.gd, invasion.gd) ask here, so the
# numbers live in one place.
#
# WALK is each arena's walkable floor in square metres, measured by tools/arena_survey.gd (a flood fill on
# foot from the spawns and walking graph: no oceans, scenery or roofs nobody reaches). Run it again after
# a map grows. OVERRIDE gives a map a different figure where the measure misses something.

const WALK := {
	MapCatalog.BRIDGEWORKS: 13800, MapCatalog.FOUNDRY: 11400, MapCatalog.HELIX: 26400, MapCatalog.YARD: 14800,
	MapCatalog.PSYCHOSIS_BASIN: 7800, MapCatalog.DECK16: 6700, MapCatalog.QUARRY: 132000, MapCatalog.DUSTBOWL: 191000,
	MapCatalog.LOWLINE: 105000, MapCatalog.BLACKWATER_LOCK: 189000, MapCatalog.VICE_DISTRICT: 219000,
	MapCatalog.ORBITAL_SIEGE: 23900, MapCatalog.KICKFLIP_DISTRICT: 131000, MapCatalog.NEON_SHORES: 396000,
	MapCatalog.FOGBOUND: 53000, MapCatalog.REDLINE_CITY: 715000, MapCatalog.MIDNIGHT: 918000, MapCatalog.BAYOU: 60000,
}
# Deck 16 is seven floors on a small footprint, which the flat measure undercounts.
const OVERRIDE := {MapCatalog.DECK16: 16000}
const MIDDLE := 30000.0      # a map this size plays at 1.0
const CURVE := 0.35          # thirty times the floor is about three times the enemies, not thirty
const SMALLEST := 0.7
const LARGEST := 3.2

# What the machine is asked to carry at once, whatever the map and the room would like.
# Measured with 130 alive round one player (RX 6600, 720p): hogs 47 fps, aliens 65, zombies about 35.
const ZOMBIES_AT_ONCE := 130
const ALIENS_AT_ONCE := 110

static func size(map: int) -> float:
	var area: float = OVERRIDE.get(map, WALK.get(map, MIDDLE))
	return clampf(pow(area / MIDDLE, CURVE), SMALLEST, LARGEST)

# The whole of a wave: twice the players, about twice the enemies.
static func wave(base: float, map: int, people: int) -> int:
	return maxi(4, roundi(base * size(map) * maxi(1, people)))

# How many are up and about together. It grows more slowly than the wave: the rest are on their way.
static func at_once(base: float, map: int, people: int, ceiling: int) -> int:
	return clampi(roundi(base * size(map) * (1.0 + 0.7 * (maxi(1, people) - 1))), 4, ceiling)
