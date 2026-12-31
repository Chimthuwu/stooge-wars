extends RefCounted
# Which arenas host the Zombie Apocalypse, and how each one falls. One entry per map: the air (and, on the weather maps, the hour and sky asked for), how
# much wreckage, and the words. How many come is worked out from the map's size (swarm/population.gd). `folk` is who the dead were here, `armour` what the armoured ones wear
# ("riot" or "works"), `occult`, `posts` and `ash` how much of each (zombie/occult.gd). Everything not given falls back to `BASE`.
#
# Not supported, and why:
#   JURASSIC     its own survival rules (park lives, the rescue clock) and the dinosaurs' hunting AI
#                would fight the waves for the player; it needs a mode of its own, not a skin
#   MIDNIGHT     Agent A's racing district, still being built; add it once its walking graph is final
#   open worlds  City to Moon and Journey are not arenas (no wave space, streamed geometry)

const BASE := {
	"ambient": 4, "density": 1.0, "plumes": 3, "mist": 12, "tubes": 6,
	"wrecks": 8, "barricades": 5, "fires": 6, "litter": 36, "blood": 44, "walls": 10, "burnt": 0.4,
	"windows_dark": 0.75, "dead_lights": 0.35, "flicker_lights": 0.25, "light_budget": 34,
	"grade": {"ambient": Color(0.36, 0.42, 0.46), "ambient_mul": 0.85, "fog": Color(0.17, 0.19, 0.19), "fog_add": 0.011,
		"exposure": 1.0, "saturation": 0.62, "contrast": 1.1, "key_mul": 0.6, "key_color": Color(0.6, 0.68, 0.78), "glow": 0.5},
	"air": [4, 2],        # night, overcast
	"calls": [],
	"occult": 1.0, "posts": 1.0, "ash": 1.0,
	"drop_guns": ["shotgun", "pump", "flame", "launcher", "sniper", "nailer"],
}

const MAPS := {
	MapCatalog.VICE_DISTRICT: {"id": "vice_district", "folk": ["zombie_red_dress", "zombie_rotten_suit", "zombie_yellow_hoodie", "zombie_red_hoodie", "zombie_office_clerk", "zombie_chef", "zombie_cop"], "posts": 0.7, "ambient": 10, "wrecks": 14, "barricades": 6,
		"fires": 8, "litter": 50, "blood": 30, "walls": 14, "tubes": 6, "plumes": 4, "light_budget": 24,
		"calls": ["FROM THE STRIP", "UP FROM THE METRO", "OUT OF THE CLUBS", "FROM THE SEWERS", "FROM EVERY STREET"],
		"signs": ["QUARANTINE ZONE", "DO NOT ENTER", "CASINO CLOSED — INFECTED INSIDE", "EVACUATION CANCELLED", "THEY HEAR YOU", "NO SURVIVORS"]},
	MapCatalog.LOWLINE: {"id": "lowline", "folk": ["zombie_bathrobe", "zombie_grocer", "zombie_overalls", "zombie_green_sweater", "zombie_red_hoodie", "zombie_ragged"], "occult": 1.3, "ambient": 8, "wrecks": 14, "barricades": 8, "fires": 10,
		"air": [4, 3], "tubes": 10,
		"calls": ["DOWN THE STAIRWELLS", "FROM UNDER THE EXPRESSWAY", "OUT OF THE MARKET", "FROM THE COURTS", "FROM THE BOULEVARD"],
		"signs": ["BLOCK 8 SEALED", "DO NOT OPEN — DEAD INSIDE", "SHELTER IN PLACE", "MARKET CLOSED", "WE'RE ON THE ROOF", "HELP US"],
		"grade": {"ambient": Color(0.26, 0.31, 0.36), "ambient_mul": 0.8, "fog": Color(0.1, 0.12, 0.13), "fog_add": 0.01,
			"exposure": 0.98, "saturation": 0.55, "contrast": 1.14, "key_mul": 0.55, "key_color": Color(0.5, 0.58, 0.7), "glow": 0.45}},
	MapCatalog.NEON_SHORES: {"id": "neon_shores", "folk": ["zombie_red_dress", "zombie_yellow_hoodie", "zombie_chef", "zombie_rotten_suit", "zombie_bathrobe", "zombie_office_clerk"], "ambient": 8, "wrecks": 12, "barricades": 6, "fires": 8,
		"air": [4, 4], "tubes": 8, "plumes": 4,
		"calls": ["OFF THE BEACH", "OUT OF THE HOTELS", "FROM THE MARINA", "ALONG THE BOARDWALK", "FROM THE AQUARIUM"],
		"signs": ["RESORT CLOSED", "LAST FERRY LEFT", "DO NOT ENTER — QUARANTINE", "GUESTS INFECTED", "BEACH CLOSED", "NO SURVIVORS"],
		"grade": {"ambient": Color(0.25, 0.32, 0.38), "ambient_mul": 0.8, "fog": Color(0.09, 0.12, 0.14), "fog_add": 0.009,
			"exposure": 0.98, "saturation": 0.58, "contrast": 1.12, "key_mul": 0.55, "key_color": Color(0.5, 0.6, 0.75), "glow": 0.5}},
	MapCatalog.KICKFLIP_DISTRICT: {"id": "kickflip_district", "folk": ["zombie_red_hoodie", "zombie_yellow_hoodie", "zombie_green_sweater", "zombie_ragged", "zombie_overalls"], "ambient": 7, "wrecks": 10, "barricades": 6,
		"fires": 9, "air": [4, 5], "tubes": 10,
		"calls": ["UP OUT OF THE DRAINS", "FROM THE CAR PARK", "OUT OF THE WAREHOUSES", "FROM THE SKATE PARK", "FROM THE MUSIC HALL"],
		"signs": ["DRAINS FULL OF THEM", "PARK CLOSED", "GIG CANCELLED", "DO NOT ENTER", "THEY CAME FROM BELOW", "RUN"]},
	MapCatalog.YARD: {"id": "salvage_yard", "folk": ["zombie_overalls", "zombie_ragged", "zombie_green_sweater"], "armour": "works", "posts": 0.0, "ambient": 4, "wrecks": 10, "barricades": 4, "fires": 10,
		"burnt": 0.7, "litter": 20, "plumes": 3, "tubes": 4,
		"calls": ["THROUGH THE CONTAINERS", "OFF THE CRANE DECK", "FROM THE SCRAP LANES", "OUT OF THE DARK"],
		"signs": ["YARD CLOSED", "DO NOT ENTER", "INFECTED", "BURN THE BODIES"],
		"grade": {"ambient": Color(0.42, 0.4, 0.38), "ambient_mul": 1.25, "fog": Color(0.16, 0.13, 0.11), "fog_add": 0.009,
			"exposure": 1.2, "saturation": 0.6, "contrast": 1.08, "key_mul": 0.75, "key_color": Color(0.7, 0.6, 0.5), "glow": 0.5}},
	MapCatalog.REDLINE_CITY: {"id": "redline_city", "folk": ["zombie_overalls", "zombie_red_hoodie", "zombie_rotten_suit", "zombie_yellow_hoodie", "zombie_office_clerk"], "ambient": 6, "wrecks": 16, "barricades": 8, "fires": 10,
		"calls": ["OFF THE EXPRESSWAY", "OUT OF THE CAR PARK", "FROM THE WORKSHOPS", "OUT OF THE CLUB"],
		"signs": ["ROAD CLOSED", "QUARANTINE", "DO NOT STOP", "INFECTED AREA"]},
	MapCatalog.BRIDGEWORKS: {"id": "bridgeworks", "folk": ["zombie_overalls", "zombie_ragged", "zombie_green_sweater"], "armour": "works", "posts": 0.0, "occult": 1.2, "ambient": 2, "wrecks": 2, "barricades": 3, "fires": 4,
		"litter": 14, "blood": 24, "walls": 4, "plumes": 2, "mist": 6, "tubes": 2},
	MapCatalog.FOUNDRY: {"id": "reactor_foundry", "folk": ["zombie_overalls", "zombie_ragged", "zombie_green_sweater"], "armour": "works", "posts": 0.0, "occult": 1.2, "ash": 1.6, "ambient": 2, "wrecks": 1, "barricades": 3, "fires": 5,
		"litter": 14, "blood": 24, "walls": 4, "plumes": 2, "mist": 6, "tubes": 4},
	MapCatalog.HELIX: {"id": "helix_station", "folk": ["zombie_office_clerk", "zombie_overalls", "zombie_cop", "zombie_rotten_suit"], "posts": 0.0, "ash": 0.0, "occult": 1.2, "ambient": 3, "wrecks": 0, "barricades": 4, "fires": 4,
		"litter": 20, "blood": 30, "walls": 6, "plumes": 1, "mist": 8, "tubes": 10},
	MapCatalog.PSYCHOSIS_BASIN: {"id": "psychosis_basin", "folk": ["zombie_bathrobe", "zombie_ragged", "zombie_red_dress"], "posts": 0.0, "occult": 2.0, "ambient": 2, "wrecks": 0, "barricades": 3,
		"fires": 5, "litter": 14, "blood": 26, "walls": 4, "plumes": 2, "mist": 14},
	MapCatalog.DECK16: {"id": "deck16", "folk": ["zombie_overalls", "zombie_office_clerk", "zombie_cop"], "armour": "works", "posts": 0.0, "ash": 0.0, "ambient": 3, "wrecks": 0, "barricades": 3, "fires": 4,
		"litter": 16, "blood": 28, "walls": 6, "plumes": 1, "mist": 6, "tubes": 8},
	MapCatalog.ORBITAL_SIEGE: {"id": "orbital_siege", "folk": ["zombie_overalls", "zombie_office_clerk", "zombie_cop"], "armour": "works", "posts": 0.0, "ash": 0.3, "ambient": 2, "wrecks": 0, "barricades": 4, "fires": 4,
		"litter": 16, "blood": 26, "walls": 4, "plumes": 2, "tubes": 6},
	MapCatalog.FOGBOUND: {"id": "fogbound", "folk": ["zombie_ragged", "zombie_bathrobe", "zombie_overalls", "zombie_green_sweater"], "occult": 1.8, "ash": 0.4, "ambient": 4, "wrecks": 6, "barricades": 4, "fires": 6,
		"tubes": 6, "mist": 18},
	MapCatalog.BAYOU: {"id": "bayou_butchery", "folk": ["zombie_overalls", "zombie_ragged", "zombie_butcher"], "occult": 1.45, "ambient": 4,
		"wrecks": 2, "barricades": 3, "fires": 4, "mist": 12, "blood": 42, "walls": 0, "tubes": 3,
		"calls": ["THE SUPPER BELL", "IN THE REEDS", "FROM THE PENS", "FROM THE KITCHEN", "THE FAMILY", "EVERYWHERE"]},
	MapCatalog.Z_HOG: {"id": "hogpocalypse", "folk": ["zombie_ragged", "zombie_bathrobe", "zombie_overalls", "zombie_green_sweater", "zombie_cop", "zombie_office_clerk"], "occult": 1.8, "ash": 0.5, "ambient": 6, "wrecks": 12, "barricades": 6, "fires": 10,
		"tubes": 8, "mist": 22, "litter": 50, "blood": 60, "walls": 16,
		"calls": ["OUT OF FOGBOUND", "DOWN THE HIGHWAY", "FROM THE CITY", "OUT OF THE SWAMP", "FROM THE BUTCHERY", "EVERYWHERE"],
		"signs": ["THE HERD IS COMING", "BUTCHERY CLOSED", "DO NOT FEED THEM", "EVAC ROUTE SOUTH", "THEY CAME FROM THE BARN", "NO SURVIVORS"],
		"grade": {"ambient": Color("7d8a8c"), "ambient_mul": 1.3, "fog": Color("2c3a40"), "fog_add": 0.008,
			"exposure": 1.02, "saturation": 0.7, "contrast": 1.06, "key_mul": 0.69, "key_color": Color("a1bbd3"), "glow": 0.5}},
	# The whole city, fallen (metro/city.gd, metro/ruin.gd). It greys its own walls and kills its own lamps, and
	# only what is laid down by hand here keeps to the ruined quarter (arena_info.dress_zone).
	MapCatalog.METRO: {"id": "stooge_city", "folk": ["zombie_office_clerk", "zombie_rotten_suit", "zombie_red_dress", "zombie_cop", "zombie_ragged", "zombie_yellow_hoodie", "zombie_chef", "zombie_red_hoodie", "zombie_green_sweater"], "occult": 1.2, "ash": 0.6,
		"wrecks": 7, "barricades": 3, "fires": 11, "tubes": 0, "mist": 20, "litter": 30, "blood": 24, "walls": 0, "plumes": 5,
		"grade": {"ambient": Color("7d8a8c"), "ambient_mul": 1.25, "fog": Color("2c363b"), "fog_add": 0.0065,
			"exposure": 1.04, "saturation": 0.72, "contrast": 1.08, "key_mul": 0.7, "key_color": Color("a1bbd3"), "glow": 0.55}},
	MapCatalog.QUARRY: {"id": "stone_quarry", "folk": ["zombie_overalls", "zombie_ragged", "zombie_green_sweater"], "armour": "works", "occult": 1.2, "ambient": 4, "wrecks": 10, "barricades": 5, "fires": 8},
	MapCatalog.DUSTBOWL: {"grade": {"ambient": Color(0.34, 0.27, 0.22), "ambient_mul": 0.5, "fog": Color(0.17, 0.10, 0.065), "fog_add": 0.008,
			"exposure": 0.6, "saturation": 0.6, "contrast": 1.14, "key_mul": 0.32, "key_color": Color(0.9, 0.42, 0.24), "glow": 0.5},
		"id": "dustbowl_divide", "folk": ["zombie_overalls", "zombie_ragged", "zombie_cop"], "occult": 0.8, "ash": 0.6, "ambient": 4, "wrecks": 10, "barricades": 6, "fires": 8},
	MapCatalog.BLACKWATER_LOCK: {"id": "blackwater_lock", "folk": ["zombie_overalls", "zombie_cop", "zombie_ragged", "zombie_green_sweater"], "armour": "works", "ash": 0.4, "ambient": 4, "wrecks": 8, "barricades": 5, "fires": 6,
		"tubes": 8},
}

static func of(index: int) -> Dictionary:
	if not MAPS.has(index): return {}
	var out := BASE.duplicate(true)
	var own: Dictionary = MAPS[index]
	for key in own:
		out[key] = own[key]
	out.index = index
	return out

# The Hogpocalypse worlds you explore: a sleeping roster and no waves.
static func explored(index: int) -> bool: return index in [MapCatalog.Z_HOG, MapCatalog.METRO]

static func ids() -> Array:
	var out := []
	for index in MAPS:
		out.append(MAPS[index].id)
	return out

static func index_of(id: String) -> int:
	for index in MAPS:
		if MAPS[index].id == id: return index
	return -1
