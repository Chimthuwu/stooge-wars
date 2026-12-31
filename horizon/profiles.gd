extends RefCounted
# Each arena's sky, air and horizon (docs/horizon/README.md). Keyed by MapCatalog constants.
#
# Sky keys go straight to horizon/sky.gdshader. DAY keys are only used where this module owns the sky
# (`"sky": "own"`); a map whose own clock drives it (district weather, Dustbowl) keeps its day and takes
# only the PLACE keys. `moonlit` makes the key light the moon and puts the sun under the horizon.
# fog / fog_colour / fog_sky replace a static map's fog so the far world can be seen through it.
# layers: horizon/scenery.gd builders, built in order. Bearings are degrees from north (-Z) toward east
# (+X); `out` is metres beyond the arena's built edge on that bearing.
# life: horizon/life.gd.
#
# Left out, and why:
#   HELIX         underground: it has no sky.
#   DECK16        the owner's local UT99 import; its sky is part of the imported map.
#   CITY_TO_MOON, JOURNEY  open worlds with their own sky (sky/air.gd) and far layer (sky/far.gd).

const MapCatalog := preload("res://map_catalog.gd")

const DAY := ["zenith", "horizon", "sun_colour", "sun_dir", "night", "cloud", "flash", "drift", "use_light0"]
const PLACE := ["ground", "ground_auto", "glow", "cloud_tint", "shade_tint", "cloud_scale", "wind", "speed", "cumulus", "alto",
	"cirrus", "towers", "storm_dir", "storm", "stars", "milky", "moon_dir", "moon_phase", "moon_size", "moon_tint", "moon_day",
	"rays", "dust", "dust_colour", "planet_dir", "planet_size", "planet_a", "planet_b", "planet_rings", "meteors", "satellites",
	"seed", "sky_gain", "skyline", "space"]

static func of(choice: int) -> Dictionary:
	return MAPS.get(choice, {})

const MAPS := {
	# An industrial river city at night under low cloud, its sodium light on the cloud's belly, a storm
	# working along the far hills.
	MapCatalog.BRIDGEWORKS: {
		"clear": 2200.0,
		"sky": "own", "moonlit": true,
		"zenith": Color(0.045, 0.08, 0.17), "horizon": Color(0.3, 0.18, 0.12), "night": 1.0, "cloud": 0.68,
		"glow": Color(0.29, 0.14, 0.065), "cumulus": 1.0, "alto": 0.35, "cirrus": 0.15, "cloud_scale": 1.1,
		"storm": 0.8, "storm_dir": Vector3(0.8, 0, -0.6), "stars": 0.8, "moon_phase": 0.62, "moon_size": 0.016, "meteors": 0.25, "seed": 1.0,
		"wind": Vector2(1.0, 0.25),
		"fog": 0.0036, "fog_colour": Color(0.18, 0.25, 0.36), "far_fog": 0.48,
		"layers": [
			{"type": "plain", "y": -8.0, "colours": [Color("1a1816"), Color("201c18"), Color("16171a")]},
			{"type": "city", "out": [40.0, 1500.0], "count": 360, "height": [10.0, 120.0], "y": -8.0, "downtowns": 2,
				"palette": [Color("3a3632"), Color("4a3a30"), Color("2e3238"), Color("524840")], "ads": 0.02, "spires": 0.15},
			{"type": "viaduct", "ring": [260.0, 15.0, 150.0], "height": 22.0, "width": 24.0, "train": true},
			{"type": "viaduct", "ring": [700.0, 190.0, 330.0], "height": 16.0, "width": 26.0},
			{"type": "stacks", "count": 7, "out": [300.0, 1600.0], "height": [70.0, 160.0], "arcs": [[200.0, 340.0], [20.0, 80.0]]},
			{"type": "cooling", "count": 2, "out": [1600.0, 2200.0], "arcs": [[240.0, 300.0]]},
			{"type": "cranes", "count": 6, "out": [120.0, 900.0]},
			{"type": "ridge", "out": 2300.0, "height": [70.0, 210.0], "foot": Color("15161a"), "top": Color("25252a"), "depth": 500.0},
		],
		"life": {"aircraft": 3, "helicopters": 1, "searchlights": 2, "trains": 1},
	},

	# The foundry's own fire under a lid of ash: cooling towers lit orange from below, stacks with flame at
	# their mouths, a scorched plain and a broken volcanic range behind.
	MapCatalog.FOUNDRY: {
		"shafts": {"count": 8, "power": 0.3, "tint": 0.3},
		"clear": 2000.0,
		"sky": "own", "moonlit": true,
		"zenith": Color(0.03, 0.018, 0.02), "horizon": Color(0.34, 0.12, 0.05), "night": 1.0, "cloud": 0.86,
		"glow": Color(0.62, 0.18, 0.05), "cumulus": 1.0, "alto": 0.55, "cirrus": 0.0, "cloud_scale": 0.9,
		"shade_tint": Color(0.5, 0.35, 0.3), "storm": 0.45, "storm_dir": Vector3(-0.7, 0, -0.7), "stars": 0.25,
		"moon_phase": 0.3, "moon_tint": Color(1.0, 0.7, 0.55), "meteors": 0.0, "seed": 2.0, "wind": Vector2(0.6, 1.0),
		"fog": 0.0022, "fog_colour": Color(0.2, 0.075, 0.035), "far_fog": 0.85,
		"layers": [
			{"type": "plain", "y": -9.0, "colours": [Color("1c1310"), Color("24160f"), Color("140f0d")]},
			{"type": "sheds", "count": 120, "out": [40.0, 1100.0], "palette": [Color("3a2c26"), Color("2c2624"), Color("4a3428")], "tanks": 0.3},
			{"type": "stacks", "count": 11, "out": [150.0, 1400.0], "height": [60.0, 180.0], "smoke": "fire", "colour": Color("4a3c34"), "band": Color("8a2a18")},
			{"type": "cooling", "count": 4, "out": [500.0, 1500.0], "colour": Color("5a4a40")},
			{"type": "pylons", "lines": [[30.0, 200.0, 2600.0, 30.0], [210.0, 150.0, 2400.0, -25.0]]},
			{"type": "ridge", "out": 1900.0, "height": [120.0, 380.0], "peaks": 2.6, "foot": Color("140d0b"), "top": Color("2a1a14"), "depth": 600.0},
		],
		"life": {"aircraft": 1},
	},

	# The scrapyard at night on the edge of a port: gantry cranes against the glow, scrap fires burning in
	# the lots, the city's light low on the cloud and a storm out over the water.
	MapCatalog.YARD: {
		"clear": 2000.0,
		"sky": "own", "moonlit": true,
		"zenith": Color(0.02, 0.022, 0.04), "horizon": Color(0.17, 0.09, 0.14), "night": 1.0, "cloud": 0.6,
		"glow": Color(0.36, 0.13, 0.22), "cumulus": 1.0, "alto": 0.3, "cirrus": 0.25, "storm": 0.65, "storm_dir": Vector3(0, 0, 1),
		"stars": 1.0, "moon_phase": 0.85, "moon_size": 0.017, "meteors": 0.35, "seed": 3.0,
		"fog": 0.0026, "fog_colour": Color(0.1, 0.06, 0.09), "far_fog": 0.8,
		"layers": [
			{"type": "plain", "y": -3.0, "colours": [Color("17151a"), Color("1c1a1c"), Color("141618")]},
			{"type": "sea", "y": -4.0, "out": 300.0, "arcs": [[120.0, 240.0]], "deep": Color("05080d"), "shallow": Color("0a1018"), "rough": 0.35},
			{"type": "gantries", "bearing": 180.0, "out": 260.0, "count": 6, "step": 80.0},
			{"type": "sheds", "count": 90, "out": [30.0, 700.0], "palette": [Color("2a2830"), Color("3a3030"), Color("24282c")], "tanks": 0.2, "arcs": [[250.0, 110.0]]},
			{"type": "city", "out": [500.0, 1800.0], "count": 260, "height": [20.0, 190.0], "downtowns": 2, "ads": 0.08, "arcs": [[270.0, 90.0]],
				"palette": [Color("2a2a34"), Color("343038"), Color("26303a")]},
			{"type": "plume", "smoke": "fire", "at": [[300.0, 120.0], [60.0, 260.0], [330.0, 420.0], [90.0, 180.0]]},
			{"type": "cranes", "count": 4, "out": [300.0, 1200.0], "arcs": [[280.0, 80.0]]},
		],
		"life": {"aircraft": 2, "helicopters": 1, "ships": 2, "sea_arcs": [[130.0, 230.0]], "ship_out": [400.0, 1400.0], "sea_y": -4.0, "searchlights": 1},
	},

	# The basin is not of this world: a violet night with too many stars, a pale green moon too large,
	# black spires and broken arches standing in the haze, stones hanging over them.
	MapCatalog.PSYCHOSIS_BASIN: {
		"clear": 2400.0,
		"sky": "own", "moonlit": true,
		"zenith": Color(0.03, 0.01, 0.06), "horizon": Color(0.2, 0.07, 0.24), "night": 1.0, "cloud": 0.32,
		"glow": Color(0.25, 0.06, 0.3), "cumulus": 0.5, "alto": 0.0, "cirrus": 0.7, "cloud_tint": Color(0.7, 0.5, 0.9),
		"storm": 0.55, "storm_dir": Vector3(-1, 0, 0.3), "stars": 1.6, "milky": 1.2, "moon_phase": 0.95, "moon_size": 0.055,
		"moon_tint": Color(0.8, 1.0, 0.82), "meteors": 0.8, "satellites": 0.0, "seed": 4.0,
		"fog": 0.0028, "fog_colour": Color(0.1, 0.035, 0.12), "far_fog": 0.75,
		"layers": [
			{"type": "plain", "y": -10.0, "colours": [Color("120c16"), Color("181020"), Color("0e0a12")]},
			{"type": "spires", "count": 60, "out": [120.0, 2400.0], "colour": Color("2a2236"), "lit": Color("a070ff")},
			{"type": "ridge", "out": 1600.0, "height": [160.0, 520.0], "peaks": 3.2, "foot": Color("0e0a12"), "top": Color("241a2c"), "depth": 400.0, "frequency": 2.6},
		],
		"life": {"birds": 24, "flocks": 3, "bird_colour": Color(0.02, 0.01, 0.03), "bird_y": [60.0, 200.0], "bird_out": [100.0, 700.0]},
	},

	# An open-pit quarry at dusk in hill country: the land rolls away to wooded ridges and a snow range,
	# a haul town's lights come on, cirrus burns pink over the setting sun.
	MapCatalog.QUARRY: {
		"shafts": {"count": 10, "power": 0.55, "tint": 0.4},
		"clear": 4500.0,
		"sky": "own",
		"zenith": Color(0.09, 0.11, 0.22), "horizon": Color(0.78, 0.42, 0.26), "sun_colour": Color(1.0, 0.62, 0.38), "night": 0.3, "cloud": 0.42,
		"glow": Color(0.18, 0.1, 0.05), "cumulus": 0.7, "alto": 0.6, "cirrus": 0.9, "towers": 0.7, "rays": 0.9, "stars": 0.6,
		"moon_phase": 0.35, "moon_dir": Vector3(0.6, 0.35, 0.7), "moon_day": 0.6, "meteors": 0.1, "seed": 6.0,
		"fog": 0.0011, "fog_colour": Color(0.42, 0.26, 0.2), "far_fog": 1.0,
		"layers": [
			{"type": "plain", "y": -3.0, "colours": [Color("4a4030"), Color("3a4028"), Color("50462f"), Color("343a26")], "lift": 12.0},
			{"type": "ridge", "out": 280.0, "height": [30.0, 110.0], "foot": Color("3a3a24"), "top": Color("2c3a22"), "depth": 260.0, "peaks": 1.2, "frequency": 2.2},
			{"type": "sheds", "count": 30, "out": [120.0, 700.0], "palette": [Color("6a5a48"), Color("5a5048")], "tanks": 0.4},
			{"type": "city", "out": [900.0, 1500.0], "count": 70, "height": [6.0, 28.0], "downtowns": 1, "arcs": [[60.0, 140.0]], "palette": [Color("7a6a5a"), Color("8a7660")]},
			{"type": "pylons", "lines": [[100.0, 160.0, 2200.0, 40.0]]},
			{"type": "ridge", "out": 1200.0, "height": [140.0, 340.0], "foot": Color("2a3424"), "top": Color("3c4232"), "depth": 500.0, "peaks": 1.6},
			{"type": "ridge", "out": 2700.0, "height": [380.0, 900.0], "foot": Color("4a4a58"), "top": Color("6a6a7a"), "snow": 0.62, "depth": 800.0, "peaks": 2.2},
		],
		"life": {"aircraft": 1, "birds": 30, "flocks": 3},
	},

	# Badlands under a big sky: mesas and buttes in red bands, dust lifting off the plain, a thunderhead
	# far off and vultures on the thermals. Dustbowl's own clock drives the day.
	MapCatalog.DUSTBOWL: {
		"shafts": {"count": 12, "power": 0.6, "tint": 0.45},
		"clear": 5000.0,
		"sky": "driven", "moon_follows_key": true,
		"cumulus": 0.6, "alto": 0.3, "cirrus": 0.6, "towers": 1.0, "storm": 0.5, "storm_dir": Vector3(0.9, 0, 0.4), "rays": 0.7,
		"dust": 0.35, "dust_colour": Color(0.78, 0.56, 0.38), "stars": 1.2, "milky": 1.0, "moon_phase": 0.75, "moon_dir": Vector3(-0.5, 0.4, -0.75), "meteors": 0.4, "seed": 7.0,
		"cloud_tint": Color(1.0, 0.95, 0.9), "far_fog": 0.55,
		"layers": [
			{"type": "plain", "y": -4.0, "colours": [Color("9a6a48"), Color("a8784e"), Color("8a5a40"), Color("b08860")], "lift": 6.0},
			{"type": "mesas", "count": 46, "out": [150.0, 2600.0], "height": [40.0, 180.0], "size": [60.0, 360.0]},
			{"type": "ridge", "out": 2900.0, "height": [200.0, 520.0], "foot": Color("8a5a48"), "top": Color("a07060"), "depth": 700.0, "peaks": 1.3},
			{"type": "pylons", "lines": [[340.0, 120.0, 2400.0, 30.0]]},
			{"type": "sheds", "count": 10, "out": [300.0, 1600.0], "palette": [Color("6a5040"), Color("7a6a58")], "tanks": 0.5},
			{"type": "plume", "smoke": "dust", "at": [[40.0, 500.0], [140.0, 900.0], [250.0, 700.0], [310.0, 1300.0]]},
		],
		"life": {"aircraft": 1, "birds": 14, "flocks": 3, "bird_size": 3.0, "bird_y": [80.0, 220.0], "bird_out": [60.0, 600.0]},
	},

	# A working city beyond the expressway: blocks of flats to the hills, a power station and its towers,
	# rail and road viaducts with their traffic, a flight path overhead. The weather drives the day.
	MapCatalog.LOWLINE: {
		"shafts": {"count": 8, "power": 0.35},
		"clear": 2000.0,
		"sky": "driven", "skyline": 0.0,
		"cumulus": 1.0, "alto": 0.5, "cirrus": 0.4, "towers": 0.3, "rays": 0.5, "glow": Color(0.3, 0.18, 0.1),
		"stars": 0.8, "moon_phase": 0.5, "moon_dir": Vector3(0.4, 0.5, 0.75), "seed": 8.0, "far_fog": 0.7,
		"layers": [
			{"type": "plain", "y": -7.0, "colours": [Color("5a5854"), Color("625e58"), Color("56585a")]},
			{"type": "city", "out": [30.0, 1700.0], "count": 460, "height": [9.0, 70.0], "y": -7.0, "downtowns": 3, "spires": 0.05,
				"palette": [Color("6a4a3c"), Color("5a5048"), Color("7a6a58"), Color("4a4c52"), Color("8a5a44")]},
			{"type": "city", "out": [1500.0, 2200.0], "count": 70, "height": [60.0, 200.0], "y": -7.0, "downtowns": 1, "arcs": [[300.0, 40.0]], "spires": 0.3,
				"palette": [Color("5a6070"), Color("6a6e78")]},
			{"type": "viaduct", "ring": [320.0, 200.0, 350.0], "height": 18.0, "width": 26.0},
			{"type": "viaduct", "ring": [600.0, 30.0, 150.0], "height": 12.0, "width": 10.0, "train": true, "traffic": false},
			{"type": "stacks", "count": 3, "out": [900.0, 1300.0], "height": [120.0, 180.0], "arcs": [[95.0, 135.0]]},
			{"type": "cooling", "count": 2, "out": [1000.0, 1300.0], "arcs": [[100.0, 130.0]]},
			{"type": "pylons", "lines": [[110.0, 300.0, 2400.0, 50.0]]},
			{"type": "ridge", "out": 2400.0, "height": [90.0, 260.0], "foot": Color("2c3030"), "top": Color("3a3e40"), "depth": 600.0},
		],
		"life": {"aircraft": 3, "helicopters": 1, "trains": 1, "birds": 20, "flocks": 3, "bird_size": 0.9, "bird_y": [25.0, 70.0], "bird_out": [10.0, 200.0]},
	},

	# A flood-control works at night in a dark valley: forested hills, the reservoir behind the dam, power
	# lines striding off with their red lights, a town's lamps down the valley.
	MapCatalog.BLACKWATER_LOCK: {
		"clear": 2200.0,
		"sky": "own", "moonlit": true,
		"zenith": Color(0.02, 0.04, 0.05), "horizon": Color(0.1, 0.17, 0.18), "night": 1.0, "cloud": 0.45,
		"glow": Color(0.08, 0.1, 0.08), "cumulus": 0.9, "alto": 0.5, "cirrus": 0.4, "storm": 0.5, "storm_dir": Vector3(-0.3, 0, 1),
		"stars": 1.3, "milky": 0.9, "moon_phase": 0.92, "moon_size": 0.019, "meteors": 0.5, "satellites": 1.0, "seed": 9.0,
		"fog": 0.0016, "fog_colour": Color(0.06, 0.1, 0.11), "far_fog": 0.85,
		"layers": [
			{"type": "plain", "y": -12.0, "colours": [Color("0f1614"), Color("121a16"), Color("0d1210")]},
			{"type": "sea", "y": -11.0, "out": 120.0, "arcs": [[300.0, 60.0]], "deep": Color("03080a"), "shallow": Color("061014"), "rough": 0.25},
			{"type": "ridge", "out": 1300.0, "height": [70.0, 170.0], "foot": Color("0c1410"), "top": Color("16201a"), "depth": 380.0, "arcs": [[60.0, 300.0]], "frequency": 2.0},
			{"type": "ridge", "out": 2400.0, "height": [260.0, 600.0], "foot": Color("101814"), "top": Color("1e2622"), "depth": 700.0, "peaks": 2.0},
			{"type": "pylons", "lines": [[150.0, 80.0, 2200.0, 25.0], [200.0, 100.0, 2400.0, -20.0]]},
			{"type": "city", "out": [900.0, 1600.0], "count": 60, "height": [6.0, 24.0], "y": -12.0, "downtowns": 1, "arcs": [[150.0, 210.0]], "palette": [Color("3a3a36"), Color("4a4440")]},
		],
		"life": {"aircraft": 1},
	},

	# One neighbourhood in a metropolis without an end: towers to the cloud, advertising running up them,
	# rail and road on viaducts, helicopters and searchlights, the whole sky lit magenta from below.
	MapCatalog.VICE_DISTRICT: {
		"clear": 2400.0,
		"sky": "own", "moonlit": true,
		"zenith": Color(0.03, 0.015, 0.06), "horizon": Color(0.3, 0.1, 0.26), "night": 1.0, "cloud": 0.72,
		"glow": Color(0.55, 0.14, 0.42), "cumulus": 1.0, "alto": 0.4, "cirrus": 0.2, "cloud_scale": 1.3,
		"storm": 0.4, "storm_dir": Vector3(0.5, 0, 0.85), "stars": 0.4, "moon_phase": 0.45, "moon_size": 0.014, "seed": 10.0,
		"fog": 0.0019, "fog_colour": Color(0.14, 0.05, 0.13), "far_fog": 0.75, "far": 6000.0,
		"layers": [
			{"type": "plain", "y": -24.0, "colours": [Color("100c14"), Color("140e16"), Color("0e0c10")]},
			{"type": "city", "out": [20.0, 900.0], "count": 420, "height": [40.0, 260.0], "y": -24.0, "downtowns": 3, "ads": 0.3, "spires": 0.3,
				"palette": [Color("1c1a26"), Color("24202e"), Color("1a2230"), Color("2c2634")], "far_shrink": 1.0},
			{"type": "city", "out": [800.0, 2800.0], "count": 520, "height": [60.0, 420.0], "y": -24.0, "downtowns": 4, "ads": 0.2, "spires": 0.4,
				"palette": [Color("1c1a26"), Color("221e2c"), Color("1a2030")], "far_shrink": 0.85},
			{"type": "viaduct", "ring": [180.0, 0.0, 170.0], "height": 34.0, "width": 26.0, "train": true},
			{"type": "viaduct", "ring": [420.0, 160.0, 350.0], "height": 48.0, "width": 30.0},
			{"type": "viaduct", "ring": [1100.0, 40.0, 260.0], "height": 70.0, "width": 30.0},
			{"type": "stacks", "count": 3, "out": [1600.0, 2400.0], "height": [100.0, 180.0], "arcs": [[200.0, 250.0]]},
		],
		"life": {"aircraft": 4, "helicopters": 3, "searchlights": 6, "trains": 1, "beam": Color(0.9, 0.85, 1.0)},
	},

	# Orbit: the relay hangs over a blue planet with the sun hard and white, stations and satellites round
	# it, the stars thick and steady.
	MapCatalog.ORBITAL_SIEGE: {
		"clear": 30000.0,
		"sky": "own", "space": 1.0,
		"zenith": Color(0.004, 0.005, 0.012), "horizon": Color(0.01, 0.012, 0.03), "night": 0.0, "cloud": 0.0, "sun_colour": Color(1.0, 0.97, 0.92),
		"cumulus": 0.0, "alto": 0.0, "cirrus": 0.0, "stars": 1.8, "milky": 1.6, "meteors": 0.0, "satellites": 1.0, "moon_size": 0.0, "rays": 0.0,
		"planet_dir": Vector3(0.25, -0.75, -0.6), "planet_size": 0.9, "planet_a": Color(0.1, 0.25, 0.55), "planet_b": Color(0.85, 0.88, 0.92), "seed": 11.0,
		"fog": 0.0004, "fog_colour": Color(0.01, 0.012, 0.03), "far_fog": 0.3,
		"layers": [
			{"type": "stations", "count": 7, "out": [400.0, 2600.0], "y": [-200.0, 400.0]},
		],
		"life": {"aircraft": 2, "air_y": [-300.0, 600.0]},
	},

	# The skate quarter's city: warehouses and works to one side, mid-rise flats and a downtown on the
	# other, cranes over new blocks, the freight line and a road viaduct, a flight path. Weather drives it.
	MapCatalog.KICKFLIP_DISTRICT: {
		"shafts": {"count": 10, "power": 0.45},
		"clear": 2800.0,
		"sky": "driven", "skyline": 0.0,
		"cumulus": 1.0, "alto": 0.6, "cirrus": 0.8, "towers": 0.6, "rays": 0.8, "glow": Color(0.3, 0.17, 0.12),
		"stars": 0.9, "moon_phase": 0.25, "moon_dir": Vector3(-0.6, 0.45, -0.65), "seed": 12.0, "far_fog": 0.8,
		"layers": [
			{"type": "plain", "y": -8.0, "colours": [Color("7a7064"), Color("6e665c"), Color("82786a")]},
			{"type": "sheds", "count": 110, "out": [30.0, 900.0], "palette": [Color("6a5a4a"), Color("5a5a58"), Color("7a6248")], "tanks": 0.2, "arcs": [[180.0, 330.0]]},
			{"type": "city", "out": [60.0, 1900.0], "count": 380, "height": [12.0, 90.0], "y": -8.0, "downtowns": 1, "arcs": [[320.0, 190.0]],
				"palette": [Color("7a5a48"), Color("6a6460"), Color("8a7a68"), Color("5a5c64")]},
			{"type": "city", "out": [1100.0, 1700.0], "count": 60, "height": [80.0, 240.0], "y": -8.0, "downtowns": 1, "arcs": [[10.0, 70.0]], "spires": 0.4,
				"palette": [Color("6a7480"), Color("7a7e86"), Color("5a6878")]},
			{"type": "cranes", "count": 7, "out": [120.0, 1100.0]},
			{"type": "stacks", "count": 4, "out": [300.0, 900.0], "height": [50.0, 110.0], "arcs": [[200.0, 300.0]]},
			{"type": "viaduct", "ring": [450.0, 100.0, 260.0], "height": 16.0, "width": 24.0},
			{"type": "viaduct", "ring": [800.0, 280.0, 420.0], "height": 12.0, "width": 10.0, "train": true, "traffic": false},
			{"type": "ridge", "out": 2300.0, "height": [120.0, 320.0], "foot": Color("4a4a48"), "top": Color("5e5c5a"), "depth": 600.0},
		],
		"life": {"aircraft": 3, "helicopters": 1, "trains": 1, "birds": 18, "flocks": 3, "bird_size": 0.9, "bird_y": [30.0, 90.0], "bird_out": [10.0, 300.0]},
	},

	# The resort city on its bay: the sea runs out south to islands and a lighthouse, ferries and freighters
	# cross the horizon, the coast climbs to mountains in the north behind a waterfront of towers.
	# The big city: open sea to the south, its suburbs running out to hills on the other three sides.
	MapCatalog.METRO: {
		"clear": 4200.0, "ground_y": 0.0, "edge_cap": 1690.0, "edge_cap_z": 1130.0,
		"sky": "driven", "skyline": 0.0,
		"cumulus": 1.0, "alto": 0.5, "cirrus": 0.8, "towers": 0.7, "rays": 0.9, "glow": Color(0.42, 0.22, 0.28),
		"stars": 1.0, "moon_phase": 0.2, "moon_dir": Vector3(0.7, 0.3, 0.6), "moon_day": 0.4, "seed": 20.0, "far_fog": 0.6, "far": 8000.0,
		"layers": [
			{"type": "sea", "y": -1.45, "from_z": 577.0, "bays": [Rect2(1130.6, 240.0, 999.4, 337.0)], "out": -330.0, "deep": Color("0d4e5e"), "shallow": Color("138a94"), "inner_tint": Color("138a94"), "rough": 0.6},
			{"type": "plain", "y": -1.7, "arcs": [[250.0, 110.0, 4.0]], "colours": [Color("5c6450"), Color("6a6a58"), Color("545c4c")]},
			{"type": "city", "out": [30.0, 1500.0], "count": 460, "height": [10.0, 90.0], "downtowns": 2, "arcs": [[256.0, 104.0]], "ads": 0.03, "spires": 0.1,
				"palette": [Color("8a7a72"), Color("7a7480"), Color("a8988c"), Color("6a6a74"), Color("988a90")]},
			{"type": "ridge", "out": 1300.0, "height": [160.0, 480.0], "foot": Color("3a4a3a"), "top": Color("5a6058"), "depth": 800.0, "arcs": [[250.0, 110.0, 25.0]], "peaks": 1.8},
			{"type": "islands", "count": 6, "out": [500.0, 3200.0], "size": [120.0, 520.0], "arcs": [[120.0, 240.0]], "lighthouses": 0.6},
		],
		"life": {"aircraft": 4, "helicopters": 2, "ships": 6, "sea_arcs": [[120.0, 240.0]], "ship_out": [200.0, 2400.0], "sea_y": -1.5, "searchlights": 2,
			"search_arcs": [[270.0, 90.0]], "birds": 24, "flocks": 4, "bird_colour": Color(0.85, 0.85, 0.82), "bird_size": 1.2, "bird_y": [20.0, 80.0], "bird_out": [-900.0, 100.0]},
	},

	MapCatalog.NEON_SHORES: {
		"shafts": {"count": 12, "power": 0.45, "tint": 0.4},
		"clear": 3400.0,
		"sky": "driven", "skyline": 0.0,
		"cumulus": 1.0, "alto": 0.5, "cirrus": 0.9, "towers": 0.9, "rays": 0.9, "glow": Color(0.42, 0.18, 0.34),
		"stars": 1.0, "moon_phase": 0.2, "moon_dir": Vector3(0.7, 0.3, 0.6), "moon_day": 0.4, "seed": 13.0, "far_fog": 0.7, "far": 6000.0,
		"layers": [
			{"type": "sea", "y": -1.35, "out": 0.0, "arcs": [[95.0, 265.0, 8.0]], "deep": Color("0d4e5e"), "shallow": Color("138a94"), "inner_tint": Color("138a94"), "rough": 0.6},
			{"type": "plain", "y": -1.0, "arcs": [[262.0, 98.0, 4.0]], "colours": [Color("9c8068"), Color("8a7866"), Color("a08872")]},
			{"type": "city", "out": [40.0, 1500.0], "count": 420, "height": [14.0, 240.0], "downtowns": 3, "arcs": [[255.0, 105.0]], "ads": 0.06, "spires": 0.2,
				"palette": [Color("8a6a70"), Color("7a6a80"), Color("b0928a"), Color("6a6a7a"), Color("a08aa0")]},
			{"type": "ridge", "out": 1400.0, "height": [180.0, 520.0], "foot": Color("3a4a3a"), "top": Color("5a6058"), "depth": 700.0, "arcs": [[250.0, 110.0, 25.0]], "peaks": 1.8},
			{"type": "islands", "count": 6, "out": [600.0, 3200.0], "size": [120.0, 520.0], "arcs": [[110.0, 250.0]], "lighthouses": 0.6},
			{"type": "gantries", "bearing": 105.0, "out": 120.0, "count": 4, "step": 70.0, "y": -1.0},
		],
		"life": {"aircraft": 3, "helicopters": 1, "ships": 5, "sea_arcs": [[110.0, 250.0]], "ship_out": [400.0, 2800.0], "sea_y": -1.35, "searchlights": 2,
			"search_arcs": [[270.0, 90.0]], "birds": 24, "flocks": 3, "bird_colour": Color(0.85, 0.85, 0.82), "bird_size": 1.2, "bird_y": [20.0, 70.0], "bird_out": [-40.0, 200.0]},
	},

	# The fog is the place: only lights get through it. The lighthouse on its rock, the ferry coming in,
	# the signal mast on the hill, the next town's lamps across the water.
	MapCatalog.FOGBOUND: {
		"clear": 0.0,
		"sky": "own", "moonlit": true,
		"zenith": Color(0.04, 0.08, 0.11), "horizon": Color(0.25, 0.31, 0.35), "night": 0.85, "cloud": 0.9,
		"cumulus": 1.0, "alto": 0.6, "cirrus": 0.0, "stars": 0.2, "moon_phase": 0.7, "moon_size": 0.02, "seed": 14.0, "glow": Color(0.12, 0.13, 0.12),
		"far_fog": 0.18, "haze_sky": 0.0, "horizon_fog": 0.85,
		"layers": [
			{"type": "sea", "y": -1.0, "out": 0.0, "arcs": [[100.0, 260.0]], "deep": Color("0a1418"), "shallow": Color("15242a"), "rough": 0.3},
			{"type": "plain", "y": -0.8, "arcs": [[255.0, 105.0]], "colours": [Color("1a2220"), Color("1e2622")]},
			{"type": "islands", "count": 3, "out": [400.0, 1400.0], "size": [60.0, 180.0], "arcs": [[140.0, 220.0]], "lighthouses": 1.0, "green": Color("1c2a24"), "rock": Color("2a3030")},
			{"type": "ridge", "out": 300.0, "height": [40.0, 130.0], "foot": Color("141c1a"), "top": Color("1c2622"), "depth": 300.0, "arcs": [[260.0, 100.0]]},
			{"type": "pylons", "lines": [[320.0, 80.0, 900.0, 40.0]]},
			{"type": "city", "out": [700.0, 1200.0], "count": 40, "height": [5.0, 16.0], "downtowns": 1, "arcs": [[110.0, 150.0]], "palette": [Color("3a3a3a")]},
		],
		"life": {"ships": 2, "sea_arcs": [[150.0, 210.0]], "ship_out": [200.0, 900.0], "sea_y": -1.0},
	},

	# A tropical island chain: volcanic islands rising out of the haze, cumulus towering over them, rain
	# falling from one or two, seabirds over the shore, and the park's helicopter on its rounds.
	MapCatalog.JURASSIC: {
		"shafts": {"count": 14, "power": 0.6, "tint": 0.4},
		"clear": 1500.0,
		"sky": "own",
		"zenith": Color(0.12, 0.36, 0.72), "horizon": Color(0.74, 0.86, 0.9), "sun_colour": Color(1.0, 0.94, 0.8), "night": 0.0, "cloud": 0.46,
		"cumulus": 1.0, "alto": 0.3, "cirrus": 0.5, "towers": 1.2, "rays": 0.5, "cloud_scale": 0.9, "stars": 0.0, "moon_phase": 0.4,
		"moon_dir": Vector3(-0.5, 0.45, 0.7), "moon_day": 0.35, "meteors": 0.0, "seed": 15.0, "wind": Vector2(1.0, 0.6),
		"far_fog": 0.42, "far": 7000.0,
		"layers": [
			{"type": "islands", "count": 9, "out": [400.0, 3600.0], "size": [250.0, 1300.0], "volcano": true, "lighthouses": 0.0,
				"green": Color("2a5a26"), "rock": Color("5a5448"), "sand": Color("d8c898")},
			{"type": "plume", "smoke": "rain", "at": [[70.0, 1400.0, 0.0], [230.0, 2400.0, 0.0], [300.0, 1800.0, 0.0]]},
		],
		"life": {"helicopters": 1, "ships": 1, "ship_out": [600.0, 2200.0], "birds": 30, "flocks": 4, "bird_colour": Color(0.12, 0.11, 0.1), "bird_size": 1.6,
			"bird_y": [40.0, 180.0], "bird_out": [-300.0, 300.0]},
	},

	# The racing district in its sprawl: motorway interchanges carrying streams of lights, a skyline of
	# commercial towers with one landmark mast, industrial suburbs, cranes over the next development.
	MapCatalog.REDLINE_CITY: {
		"shafts": {"count": 10, "power": 0.4},
		"clear": 3000.0,
		"sky": "driven", "skyline": 0.0,
		"cumulus": 1.0, "alto": 0.6, "cirrus": 0.7, "towers": 0.5, "rays": 0.7, "glow": Color(0.45, 0.2, 0.25),
		"stars": 0.6, "moon_phase": 0.6, "moon_dir": Vector3(-0.3, 0.4, 0.85), "seed": 16.0, "far_fog": 0.75, "far": 6000.0,
		"layers": [
			{"type": "plain", "y": -5.0, "colours": [Color("221e24"), Color("262226"), Color("1e2022")]},
			{"type": "city", "out": [40.0, 2200.0], "count": 520, "height": [12.0, 200.0], "y": -5.0, "downtowns": 3, "ads": 0.1, "spires": 0.25,
				"palette": [Color("3a3a48"), Color("4a4450"), Color("34404c"), Color("504850")]},
			{"type": "sheds", "count": 90, "out": [60.0, 1000.0], "palette": [Color("4a4848"), Color("3a3e44")], "tanks": 0.2, "arcs": [[60.0, 160.0]]},
			{"type": "viaduct", "ring": [200.0, -40.0, 120.0], "height": 20.0, "width": 30.0},
			{"type": "viaduct", "ring": [520.0, 100.0, 300.0], "height": 28.0, "width": 30.0},
			{"type": "viaduct", "ring": [950.0, 250.0, 420.0], "height": 22.0, "width": 30.0},
			{"type": "viaduct", "ring": [1500.0, 0.0, 200.0], "height": 34.0, "width": 26.0, "train": true},
			{"type": "cranes", "count": 9, "out": [100.0, 1400.0]},
			{"type": "stacks", "count": 3, "out": [900.0, 1400.0], "height": [90.0, 150.0], "arcs": [[80.0, 140.0]]},
		],
		"life": {"aircraft": 4, "helicopters": 2, "searchlights": 2, "trains": 1},
	},

	# The pass at night: ridge behind ridge going blue into the dark, the valley city's lights below,
	# expressways winding off through it with their traffic, pylons with red lights over the hills, a
	# power station's stacks and an industrial estate's lamps.
	MapCatalog.MIDNIGHT: {
		"clear": 3600.0,
		"sky": "driven", "skyline": 0.0, "margin": -120.0,
		"cumulus": 1.0, "alto": 0.5, "cirrus": 0.5, "towers": 0.2, "glow": Color(0.36, 0.2, 0.14),
		"stars": 1.2, "milky": 0.8, "moon_phase": 0.15, "moon_dir": Vector3(0.6, 0.35, -0.7), "satellites": 1.0, "meteors": 0.4, "seed": 17.0, "far_fog": 0.6, "far": 7000.0,
		"layers": [
			{"type": "plain", "y": -6.0, "colours": [Color("141618"), Color("181a1c"), Color("121416")]},
			{"type": "city", "out": [300.0, 2400.0], "count": 360, "height": [8.0, 120.0], "y": -6.0, "downtowns": 2, "arcs": [[120.0, 250.0]], "spires": 0.2,
				"palette": [Color("2a2a30"), Color("343038"), Color("2a3036")]},
			{"type": "viaduct", "ring": [500.0, 110.0, 260.0], "height": 24.0, "width": 30.0},
			{"type": "viaduct", "ring": [1300.0, 140.0, 230.0], "height": 30.0, "width": 30.0},
			{"type": "sheds", "count": 70, "out": [400.0, 1600.0], "palette": [Color("3a3a3e"), Color("2e3034")], "arcs": [[90.0, 150.0]]},
			{"type": "stacks", "count": 2, "out": [1600.0, 2000.0], "height": [140.0, 200.0], "arcs": [[95.0, 115.0]]},
			{"type": "cooling", "count": 2, "out": [1700.0, 2000.0], "arcs": [[100.0, 120.0]]},
			{"type": "pylons", "lines": [[260.0, 200.0, 2400.0, 40.0], [20.0, 150.0, 2200.0, -30.0]]},
			{"type": "ridge", "out": 600.0, "height": [160.0, 420.0], "foot": Color("0e1214"), "top": Color("161c1e"), "depth": 500.0, "arcs": [[260.0, 110.0, 30.0]]},
			{"type": "ridge", "out": 2200.0, "height": [400.0, 1000.0], "foot": Color("12161c"), "top": Color("1e242c"), "snow": 0.75, "depth": 900.0, "peaks": 2.0},
		],
		"life": {"aircraft": 3, "trains": 0},
	},
}
