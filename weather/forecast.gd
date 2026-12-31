extends RefCounted
# What the sky is doing on the three reconstructed districts. Everything here is a pure function of
# the room's two settings, the match clock and the match number, so every machine in a room works out
# the same hour, the same weather and the same lightning, and a late joiner inherits it all.

const MapCatalog := preload("res://map_catalog.gd")

const TIMES := ["DYNAMIC", "MORNING", "MIDDAY", "SUNSET", "NIGHT"]
const WEATHERS := ["DYNAMIC", "CLEAR", "OVERCAST", "RAIN", "THUNDERSTORM", "FOG", "SHADOW FOG"]
const SHADOW := 6     # its own look (weather/shadow_fog.gd), on every arena; no profile's odds hold it, so DYNAMIC never brings it
const HOURS := [0.0, 8.0, 12.5, 18.35, 23.5]
const FIXED := ["", "clear", "overcast", "rain", "storm", "fog", "shadow"]

const DAY_SECONDS := 960.0      # one full day and night
const SPELL := 90.0             # how long one kind of weather is scheduled for
const CHANGE := 30.0            # the last part of a spell turns into the next

# cloud, rain, fog, wind, storm
const STATES := {
	"clear": [0.10, 0.0, 0.0, 0.25, 0.0], "partly": [0.45, 0.0, 0.0, 0.35, 0.0],
	"overcast": [0.92, 0.0, 0.12, 0.40, 0.0], "drizzle": [0.95, 0.30, 0.25, 0.35, 0.0],
	"rain": [1.0, 0.75, 0.30, 0.60, 0.0], "storm": [1.0, 1.0, 0.30, 1.0, 1.0],
	"mist": [0.70, 0.0, 0.50, 0.20, 0.0], "fog": [0.65, 0.0, 1.0, 0.10, 0.0],
	"shadow": [0.80, 0.0, 0.85, 0.12, 0.0],
}

# start: the hour a DYNAMIC match opens at. first: its opening weather. odds: what follows.
# haze: the map's everyday fog. ground: the lowest place rain can land. lift: extra light after dark,
# for a district of narrow lanes. warm: the lamp light that wet ground throws back at night.
const PROFILES := {
	MapCatalog.LOWLINE: {"id": "lowline", "start": 15.0, "first": "overcast", "haze": 0.0022, "ground": -0.0, "lift": 1.6, "warm": Color(1.0, 0.62, 0.26),
		"odds": {"overcast": 4.0, "drizzle": 3.0, "rain": 2.0, "mist": 2.0, "partly": 1.0, "storm": 1.0}},
	MapCatalog.KICKFLIP_DISTRICT: {"id": "kickflip", "start": 15.5, "first": "clear", "haze": 0.0007, "ground": -8.0, "lift": 1.2, "warm": Color(1.0, 0.66, 0.40),
		# Floodlights for after dark: the skate park, then the indoor park. [at, reach, power, colour, indoors]
		"floods": [[Vector3(-104, 13, -74), 34.0, 13.0, Color(1.0, 0.93, 0.82), false], [Vector3(-72, 13, -62), 34.0, 13.0, Color(1.0, 0.93, 0.82), false],
			[Vector3(-104, 7.5, 46), 30.0, 15.0, Color(1.0, 0.84, 0.62), true], [Vector3(-70, 7.5, 66), 30.0, 15.0, Color(1.0, 0.84, 0.62), true]],
		"odds": {"clear": 5.0, "partly": 3.0, "overcast": 1.5, "rain": 1.0, "storm": 0.5}},
	MapCatalog.NEON_SHORES: {"id": "neon", "day": 0.72, "glow": Color(0.62, 0.46, 0.60), "start": 16.5, "first": "partly", "haze": 0.0008, "ground": -1.2, "lift": 1.1, "warm": Color(0.95, 0.38, 0.75),
		"odds": {"clear": 5.0, "partly": 3.0, "storm": 1.5, "rain": 1.0, "mist": 0.5, "overcast": 0.5}},
	# Night by the time you arrive, with mist off the mountain.
	MapCatalog.MIDNIGHT: {"id": "midnight", "day": 0.80, "glow": Color(0.46, 0.415, 0.41), "start": 20.4, "first": "partly", "haze": 0.00048, "ground": -0.0, "lift": 1.45, "warm": Color(1.0, 0.55, 0.45),
		"cell": 3.4, "origin": Vector2(-540.0, -512.0),
		"odds": {"clear": 3.0, "partly": 2.5, "overcast": 1.0, "rain": 2.0, "storm": 1.2, "mist": 2.0},
		"floods": [
			[Vector3(-90, 6.0, 268), 34.0, 8.0, Color(1.0, 0.35, 0.65), true], [Vector3(-150, 6.0, 274), 34.0, 8.0, Color(1.0, 0.75, 0.5), true],
			[Vector3(-30, 6.0, 280), 34.0, 8.0, Color(0.35, 0.8, 1.0), true],
			[Vector3(-430, 6.6, 82), 26.0, 8.0, Color(1.0, 0.62, 0.28), true], [Vector3(-430, 6.6, 124), 26.0, 8.0, Color(1.0, 0.62, 0.28), true],
			[Vector3(74, 62.6, -390), 26.0, 8.0, Color(1.0, 0.62, 0.28), true], [Vector3(122, 62.6, -390), 26.0, 8.0, Color(1.0, 0.62, 0.28), true],
			[Vector3(63, 13.0, -106), 30.0, 7.0, Color(1.0, 0.6, 0.35), false], [Vector3(40, 66.0, -334), 34.0, 7.0, Color(1.0, 0.84, 0.62), false],
			[Vector3(291, 6.0, 249), 26.0, 7.0, Color(0.85, 0.92, 1.0), true], [Vector3(351, 6.0, 249), 26.0, 7.0, Color(1.0, 0.85, 0.6), true],
			[Vector3(321, 18.0, 330), 50.0, 11.0, Color(1.0, 0.75, 0.4), false], [Vector3(-110, 22.0, 338), 40.0, 8.0, Color(1.0, 0.86, 0.66), false],
			[Vector3(235, 14.0, -150), 40.0, 7.0, Color(1.0, 0.66, 0.38), false],
		]},
	# The whole city. Its roof map is coarse, because it covers two kilometres.
	MapCatalog.METRO: {"id": "metro", "day": 0.86, "glow": Color(0.60, 0.46, 0.54), "start": 16.6, "first": "clear", "haze": 0.00055, "ground": -0.0, "lift": 1.3, "warm": Color(1.0, 0.56, 0.50),
		"cell": 7.2, "origin": Vector2(-1160.0, -1190.0),
		"odds": {"clear": 5.0, "partly": 3.0, "overcast": 1.0, "rain": 1.2, "storm": 0.6, "mist": 0.6}},
	# A bigger district: the roof map is coarser so that it still covers all of it.
	MapCatalog.REDLINE_CITY: {"id": "redline", "day": 0.86, "glow": Color(0.66, 0.46, 0.52), "start": 19.2, "first": "partly", "haze": 0.0007, "ground": -0.0, "lift": 1.35, "warm": Color(1.0, 0.50, 0.55),
		"cell": 3.4, "origin": Vector2(-544.0, -476.0),
		"floods": [
			[Vector3(-398, 8.4, 76), 34.0, 9.0, Color(1.0, 0.25, 0.65), true], [Vector3(-366, 8.4, 160), 30.0, 8.0, Color(0.3, 0.85, 1.0), true],
			[Vector3(-37, 6.2, 252), 24.0, 7.0, Color(0.9, 0.94, 1.0), true], [Vector3(6, 6.2, 252), 24.0, 7.0, Color(1.0, 0.8, 0.9), true],
			[Vector3(49, 6.2, 252), 24.0, 7.0, Color(0.85, 1.0, 0.92), true], [Vector3(-150, 6.6, 250), 36.0, 8.0, Color(0.95, 0.9, 1.0), true],
			[Vector3(226, 5.0, 196), 44.0, 8.0, Color(0.8, 1.0, 0.75), false], [Vector3(-250, 9.0, -316), 34.0, 8.0, Color(0.7, 0.4, 1.0), false],
			[Vector3(-130, 9.0, -316), 34.0, 8.0, Color(1.0, 0.5, 0.3), false], [Vector3(368, 7.4, -95), 26.0, 7.0, Color(1.0, 0.75, 0.4), true],
			[Vector3(380, 20.0, -150), 46.0, 12.0, Color(1.0, 0.72, 0.35), false], [Vector3(232, 4.4, -20), 36.0, 6.0, Color(0.55, 0.85, 1.0), true],
		],
		"odds": {"clear": 3.0, "partly": 3.0, "overcast": 1.0, "rain": 2.0, "storm": 1.5, "mist": 0.5}},
}

static func has(map: int) -> bool:
	return PROFILES.has(map)

static func hour(map: int, time_choice: int, clock: float) -> float:
	if time_choice > 0 and time_choice < HOURS.size():
		return HOURS[time_choice]
	return fposmod(PROFILES[map].start + clock * 24.0 / DAY_SECONDS, 24.0)

static func _hash(a: int, b: int, c: int) -> float:
	return float(absi(hash(Vector3i(a, b, c))) % 100000) / 100000.0

# The named weather of one spell.
static func spell(map: int, seed_number: int, index: int) -> String:
	var profile: Dictionary = PROFILES[map]
	if index <= 0:
		return profile.first
	var total := 0.0
	for key in profile.odds:
		total += profile.odds[key]
	var pick := _hash(map, seed_number, index) * total
	for key in profile.odds:
		pick -= profile.odds[key]
		if pick <= 0.0:
			return key
	return profile.first

# {cloud, rain, fog, wind, storm} at this moment.
static func weather(map: int, weather_choice: int, clock: float, seed_number: int) -> Dictionary:
	var a: Array
	var b: Array
	var k := 0.0
	if weather_choice > 0 and weather_choice < FIXED.size():
		a = STATES[FIXED[weather_choice]]
		b = a
	else:
		var index := floori(maxf(clock, 0.0) / SPELL)
		a = STATES[spell(map, seed_number, index)]
		b = STATES[spell(map, seed_number, index + 1)]
		k = clampf((maxf(clock, 0.0) - index * SPELL - (SPELL - CHANGE)) / CHANGE, 0.0, 1.0)
	# Clouds gather before the rain starts, and the rain stops before they part.
	var early := smoothstep(0.0, 0.65, k)
	var late := smoothstep(0.35, 1.0, k)
	var wetter: bool = b[1] >= a[1]
	return {
		"cloud": lerpf(a[0], b[0], early if wetter else late),
		"rain": lerpf(a[1], b[1], late if wetter else early),
		"fog": lerpf(a[2], b[2], smoothstep(0.0, 1.0, k)),
		"wind": lerpf(a[3], b[3], smoothstep(0.0, 1.0, k)),
		"storm": lerpf(a[4], b[4], late if wetter else early),
	}

# How wet the ground is at the start of a match.
static func first_wetness(map: int, weather_choice: int) -> float:
	if weather_choice == 3 or weather_choice == 4:
		return 1.0
	return 0.3 if weather_choice == 0 and map == MapCatalog.LOWLINE else 0.0

# One second of soaking or drying. Twenty seconds of hard rain floods the gutters; drying takes two minutes.
static func soak(wet: float, rain: float) -> float:
	return clampf(wet + (rain / 20.0 if rain > 0.04 else -1.0 / 110.0), 0.0, 1.0)

# Lightning strikes in this clock window: [second it lands, how far off 0..1], or nothing.
static func strike(seed_number: int, window: int) -> Array:
	if window < 0 or _hash(911, seed_number, window) > 0.7:
		return []
	return [window * 7.0 + _hash(912, seed_number, window) * 6.0, _hash(913, seed_number, window)]
