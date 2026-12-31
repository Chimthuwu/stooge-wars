extends RefCounted
class_name MapCatalog
# The one list of maps in the game. Every map index, name, description and type comes from here,
# so removing or reordering a map means editing this file and nothing else.
#
# Order of the arena entries is the Arena Match menu order. The open worlds follow them, and
# OPEN_WORLD was added last, after Journey, so no saved index moved.

# Bumped whenever the numbering below changes. Rooms compare it before they trust a map index
# from the other end of the connection.
const VERSION := 19  # The big city took 20, so the platformer worlds moved up one.

const BRIDGEWORKS := 0
const FOUNDRY := 1
const HELIX := 2
const YARD := 3
const PSYCHOSIS_BASIN := 4
const DECK16 := 5
const QUARRY := 6
const DUSTBOWL := 7
const LOWLINE := 8
const BLACKWATER_LOCK := 9
const VICE_DISTRICT := 10
const ORBITAL_SIEGE := 11
const KICKFLIP_DISTRICT := 12
const NEON_SHORES := 13
const FOGBOUND := 14
const REDLINE_CITY := 16
const MIDNIGHT := 17
const BAYOU := 18
const Z_HOG := 19
const VAULT := {
	ORBITAL_SIEGE: "orbital_siege",
	KICKFLIP_DISTRICT: "kickflip_district",
	NEON_SHORES: "neon_shores",
	FOGBOUND: "fogbound",
	REDLINE_CITY: "redline_city",
	MIDNIGHT: "midnight_city",
	BAYOU: "bayou_butchery",
	Z_HOG: "hogpocalypse",
}
const JURASSIC := 15
const METRO := 20                # metro/city.gd: the whole city, what OPEN WORLD on the menu opens
const CITY_TO_MOON := 21
const JOURNEY := 22
const OPEN_WORLD := 23           # dream/dream_world.gd, the first of the platformers

const ARENA_COUNT := CITY_TO_MOON
const SKY := CITY_TO_MOON        # the open worlds start here
const LAST := OPEN_WORLD

const NAMES := [
	"BRIDGEWORKS",
	"REACTOR FOUNDRY",
	"HELIX STATION",
	"SALVAGE YARD",
	"PSYCHOSIS BASIN",
	"DECK 16",
	"STONE QUARRY",
	"DUSTBOWL DIVIDE",
	"LOWLINE",
	"BLACKWATER LOCK",
	"VICE DISTRICT",
	"ORBITAL SIEGE",
	"KICKFLIP DISTRICT",
	"NEON SHORES",
	"FOGBOUND",
	"JURASSIC ISLAND",
	"REDLINE CITY",
	"MIDNIGHT INTERCHANGE",
	"BAYOU BUTCHERY",
	"HOGPOCALYPSE NOW",
	"STOOGE CITY",
	"CITY TO MOON",
	"JOURNEY",
	"UP AND DOWN FOREVER",
]

const ABOUT := [
	"Bridges and decks between two ends, with jump pads.",
	"A foundry floor fought over round the reactor.",
	"An underground atrium: masonry, a black pit you can fight out of, a catwalk ring and a gallery.",
	"Container lanes, a crane deck and a night scrapyard, with a few decks hanging over the lanes.",
	"A violet lake under an ancient platform complex, watched.",
	"Classic UT99 industrial arena: molten vats, twin lifts, sniper ledges and tight combat.",
	"A 400 m open-pit quarry at dusk: terraces, haul roads, a crusher plant, tunnels and a bridge over the pit. Vehicles.",
	"Two walled bases across a dry riverbed, with a mesa road, the badlands and a broken dam between. Vehicles.",
	"A housing district under the expressway: night market, court, murals and a boulevard loop. Vehicles.",
	"A flood-control complex at night: crest road, drained chamber, pump galleries and a maintenance gantry. Vehicles.",
	"Neon boulevard, casino strip and an underground bypass: three ways to run. Vehicles.",
	"Ride the freight lift or launch through the aerials to seize the orbital relay.",
	"Fly over the stage under the freight line. The drains are watching.",
	"Run the port checkpoint. Cross the aquarium roof beneath the eclipse.",
	"Cut through the motel to the signal room. Watch the last ferry come in.",
	"Take the jungle loop from the falls to East Dock. Watch the treeline. Vehicles.",
	"Expressways, a car park, workshops and a club: a district built for racing and for a fight. Vehicles.",
	"A mountain pass, a shrine village and a stacked night expressway. Drift it or fight through it. Vehicles.",
	"Swine Country: a swamp, a family and the last chicken restaurant standing. Vehicles.",
	"Fogbound, the city and the butchery far out in the swamplands. One world, one outbreak.",
	"The whole city: downtown to Hobb County, Fogbound and the bayou, by road and rail. Drive it, ride it, walk it.",
	"Tower City's dense core, highways, landmarks and train, with a direct climb to the moon.",
	"You wake at the bottom. Nothing is explained.",
	"Every place you have been, floating. Up is the moon. Down is worse.",
]

# The maps a saved settings file may name, by the index it was written with. Removed arenas point
# at Bridgeworks rather than being clamped into whatever now sits at their number.
# v1: 0 Bridgeworks 1 Foundry 2 Orbital Scaffold 3 Skyrig 4 Deadhall 5 Helix 6 Yard
#     7 Facing Worlds 8 Deck 16 9 Phobos 10 Moon Ascent 11 City to Moon 12 Journey
const LEGACY_MAPS_V1 := [0, 1, 0, 0, 0, 2, 3, 0, DECK16, 0, 0, CITY_TO_MOON, JOURNEY]
const LEGACY_MAPS_V2 := [0, 1, 2, 3, 4, CITY_TO_MOON, JOURNEY]
# v3: the same arenas as now, but the quarry was not there, so Journey and City to Moon moved up one.
const LEGACY_MAPS_V3 := [0, 1, 2, 3, 4, DECK16, CITY_TO_MOON, JOURNEY]
# v4: the same arenas and the 120 m quarry, without Dustbowl Divide, so the open worlds moved up one.
const LEGACY_MAPS_V4 := [0, 1, 2, 3, 4, DECK16, QUARRY, CITY_TO_MOON, JOURNEY]
# v5: the arenas ended at Dustbowl (7); City to Moon was 8 and Journey 9.
const LEGACY_MAPS_V5 := [0, 1, 2, 3, 4, DECK16, QUARRY, DUSTBOWL, CITY_TO_MOON, JOURNEY]
# Reserved arena slots with no world behind them yet.
const UPCOMING_ARENAS := []
# The large arenas, built for the hover car and bike as well as on foot.
const VEHICLE_MAPS := [QUARRY, DUSTBOWL, LOWLINE, BLACKWATER_LOCK, VICE_DISTRICT, KICKFLIP_DISTRICT, NEON_SHORES, JURASSIC, REDLINE_CITY, MIDNIGHT, BAYOU, Z_HOG, METRO]

# Static captures from tools/arena_shot.gd. Missing art never triggers a build.
const PREVIEWS := {
	JURASSIC: "res://art/maps/jurassic.jpg",
	REDLINE_CITY: "res://art/maps/redline.jpg",
	MIDNIGHT: "res://art/maps/midnight.jpg",
	BAYOU: "res://art/maps/bayou.jpg",
	Z_HOG: "res://art/maps/hogpocalypse.png",
	KICKFLIP_DISTRICT: "res://art/maps/kickflip_district.jpg",
	NEON_SHORES: "res://art/maps/neon_shores.jpg",
	FOGBOUND: "res://art/maps/fogbound.jpg",
	DECK16: "res://art/maps/deck16.jpg",
	ORBITAL_SIEGE: "res://art/maps/orbital.jpg",
	BRIDGEWORKS: "res://art/maps/bridgeworks.jpg",
	FOUNDRY: "res://art/maps/foundry.jpg",
	HELIX: "res://art/maps/helix.jpg",
	YARD: "res://art/maps/yard.jpg",
	PSYCHOSIS_BASIN: "res://art/maps/basin.jpg",
	QUARRY: "res://art/maps/quarry.jpg",
	DUSTBOWL: "res://art/maps/dustbowl.jpg",
	LOWLINE: "res://art/maps/lowline.jpg",
	BLACKWATER_LOCK: "res://art/maps/blackwater.jpg",
	VICE_DISTRICT: "res://art/maps/vice.jpg",
	METRO: "res://art/maps/big_city.jpg",
}


static func preview_of(index: int) -> String:
	return String(PREVIEWS.get(index, ""))

static func count() -> int:
	return LAST + 1

static func valid(index: int) -> bool:
	return index >= 0 and index <= LAST

static func name_of(index: int) -> String:
	return NAMES[index] if valid(index) else "UNKNOWN"

static func about_of(index: int) -> String:
	return ABOUT[index] if valid(index) else ""

static func has_vehicles(index: int) -> bool:
	return index in VEHICLE_MAPS

static func is_arena(index: int) -> bool:
	return index >= 0 and index < ARENA_COUNT and index not in UPCOMING_ARENAS and index != METRO

static func is_open_world(index: int) -> bool:
	return index == METRO or (index >= SKY and index <= LAST)

# The worlds of platforms, climbed and fallen through: what PLATFORMER on the menu offers.
static func current(index: int) -> int: return OPEN_WORLD if index == CITY_TO_MOON else index

static func is_platformer(index: int) -> bool:
	return index >= SKY and index <= LAST

# The open worlds that a room may play. Journey is single-player and is never one of them.
static func room_worlds() -> Array:
	return [METRO, OPEN_WORLD]

# Every index a menu may offer on the arena pages.
static func arenas() -> Array:
	var list: Array = []
	for i in ARENA_COUNT:
		if is_arena(i):
			list.append(i)
	return list

# City to Moon is retired (owner, 2026-12-31): its index stays, because saves count by it and Journey is
# built on its code, but nothing offers it and a saved choice of it opens Up and Down Forever.
static func worlds() -> Array:
	return [OPEN_WORLD]

static func all() -> Array:
	var list: Array = []
	for i in count():
		list.append(i)
	return list

# A saved index from a previous numbering, mapped to what it means now.
static func migrate(old_index: int, from_version: int = 1) -> int:
	if from_version <= 1:
		if old_index >= 0 and old_index < LEGACY_MAPS_V1.size():
			return int(LEGACY_MAPS_V1[old_index])
		return BRIDGEWORKS
	if from_version == 2:
		if old_index >= 0 and old_index < LEGACY_MAPS_V2.size():
			return int(LEGACY_MAPS_V2[old_index])
		return BRIDGEWORKS
	if from_version == 3:
		if old_index >= 0 and old_index < LEGACY_MAPS_V3.size():
			return int(LEGACY_MAPS_V3[old_index])
		return BRIDGEWORKS
	if from_version == 4:
		if old_index >= 0 and old_index < LEGACY_MAPS_V4.size():
			return int(LEGACY_MAPS_V4[old_index])
		return BRIDGEWORKS
	if from_version == 5:
		if old_index >= 0 and old_index < LEGACY_MAPS_V5.size():
			return int(LEGACY_MAPS_V5[old_index])
		return BRIDGEWORKS
	if from_version == 6:
		if old_index == 11: return CITY_TO_MOON
		if old_index == 12: return JOURNEY
		if old_index > 12: return BRIDGEWORKS
	if from_version == 7:
		if old_index == 12: return CITY_TO_MOON
		if old_index == 13: return JOURNEY
		if old_index > 13: return BRIDGEWORKS
	if from_version == 8:
		if old_index == 12: return ORBITAL_SIEGE
		if old_index in range(13,18): return migrate(old_index - 1, 9)
		if old_index >= 18: return BRIDGEWORKS
	if from_version == 9:
		if old_index == 15: return CITY_TO_MOON
		if old_index == 16: return JOURNEY
		if old_index > 16: return BRIDGEWORKS
	# v10 to v13 had City to Moon at 16 and Journey at 17.
	if from_version <= 13:
		if old_index == 16: return CITY_TO_MOON
		if old_index == 17: return JOURNEY
		if old_index > 17: return BRIDGEWORKS
	# v14 had them at 17 and 18.
	if from_version == 14:
		if old_index == 17: return CITY_TO_MOON
		if old_index == 18: return JOURNEY
		if old_index > 18: return BRIDGEWORKS
	# v15 had them at 18 and 19.
	if from_version == 15:
		if old_index == 18: return CITY_TO_MOON
		if old_index == 19: return JOURNEY
		if old_index > 19: return BRIDGEWORKS
	# v16 had them at 19 and 20; Zombie Hogpocalypse took 19.
	if from_version == 16:
		if old_index == 19: return CITY_TO_MOON
		if old_index == 20: return JOURNEY
		if old_index > 20: return BRIDGEWORKS
	# Up to v18 the platformer worlds began at 20.
	if from_version <= 18 and old_index >= 20:
		return old_index + 1 if valid(old_index + 1) else BRIDGEWORKS
	if valid(old_index):
		return old_index
	return BRIDGEWORKS
