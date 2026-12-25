extends SceneTree
# Strict: the weather and day/night of Lowline, Kickflip District and Neon Shores.
#   godot --headless --path . --script res://tools/weather_check.gd
# It proves the schedule, the roof map, the lamps, the clean-up on leaving and what a room is told.
# It says nothing about how any of it looks (tools/weather_shot.gd does that).

const Forecast := preload("res://weather/forecast.gd")
const MapCatalog := preload("res://map_catalog.gd")

# map: [spots under a roof, spots in the open]
const SPOTS := {
	MapCatalog.LOWLINE: [[Vector3(-119, 1.7, -10), Vector3(-52, 1.7, -60)], [Vector3(-158, 2, 0), Vector3(-158, 2, 80)]],
	MapCatalog.KICKFLIP_DISTRICT: [[Vector3(-90, 2, 55), Vector3(14, 1.5, -80)], [Vector3(-95, 1, -85), Vector3(0, 1, -40)]],
	MapCatalog.NEON_SHORES: [[Vector3(-91, 1, -50), Vector3(60, 3, 52)], [Vector3(-60, 2.2, 108), Vector3(60, 2.2, 108)]],
}

var game: Node
var passed := 0
var failed := 0
var maps: Array = SPOTS.keys()
var at := -1
var step := 0
var waited := 0
var glows := []

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("CHECK PASS ", what)
	else:
		failed += 1
		print("CHECK FAIL ", what)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _schedule() -> void:
	for map in maps:
		var name: String = Forecast.PROFILES[map].id
		var steady := true
		var jump := 0.0
		var seen := {}
		var last := {}
		for second in 3600:
			var now := Forecast.weather(map, 0, second, 7)
			steady = steady and now == Forecast.weather(map, 0, second, 7)
			for key in now:
				if not last.is_empty():
					jump = maxf(jump, absf(now[key] - last[key]))
			last = now
		for index in 200:
			seen[Forecast.spell(map, 7, index)] = true
		check(steady, "%s: the same match and second give the same weather" % name)
		check(jump < 0.12, "%s: no value moves more than 0.12 in a second over an hour (%.3f)" % [name, jump])
		check(seen.size() == Forecast.PROFILES[map].odds.size() and seen.keys().all(func(k): return Forecast.PROFILES[map].odds.has(k)), "%s: dynamic weather draws every kind in its own profile and no other" % name)
		var turn := 0.0
		for second in 961:
			var a := Forecast.hour(map, 0, second)
			var b := Forecast.hour(map, 0, second + 1)
			turn = maxf(turn, fposmod(b - a, 24.0))
		check(turn < 0.03 and is_equal_approx(Forecast.hour(map, 0, 0), Forecast.hour(map, 0, Forecast.DAY_SECONDS)), "%s: the day runs smoothly and comes round" % name)
	check(range(1, 5).map(func(i): return Forecast.hour(MapCatalog.NEON_SHORES, i, 500)) == [8.0, 12.5, 18.35, 23.5], "morning, midday, sunset and night hold their hour")
	var wet := 1.0
	for second in 130:
		wet = Forecast.soak(wet, 0.0)
	check(wet == 0.0, "a soaked street is dry two minutes after the rain")
	for second in 25:
		wet = Forecast.soak(wet, 0.8)
	check(wet == 1.0, "and soaked again after 25 s of rain")

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if at < 0:
		_schedule()
		_rooms()
		_next()
		return false
	if at >= maps.size():
		return true
	var air = game.arena_root.get_node_or_null("DistrictWeather")
	var map: int = maps[at]
	var name: String = Forecast.PROFILES[map].id
	waited += 1
	if step == 0:
		if air == null or not air.ready_to_rain:
			if waited > 2000:
				check(false, "%s: weather built its roof map" % name)
				_next()
			return false
		for spot: Vector3 in SPOTS[map][0]:
			check(air.sheltered(spot), "%s: %s is under a roof (cover %.1f)" % [name, spot, air.cover_at(spot)])
		for spot: Vector3 in SPOTS[map][1]:
			check(not air.sheltered(spot), "%s: %s is open to the sky (cover %.1f)" % [name, spot, air.cover_at(spot)])
		game.mp.env_time = 2
		game.mp.env_weather = 1
		step = 1
		waited = 0
	elif step == 1 and waited > 3:
		glows = air.glows.map(func(g): return g[0].emission_energy_multiplier)
		check(not air.glows.is_empty() and not air.rain_drops.visible and not air.overlaid, "%s: a clear midday is dry" % name)
		game.mp.env_time = 4
		game.mp.env_weather = 4
		game.mp.match_clock = 40.0
		step = 2
		waited = 0
	elif step == 2 and waited > 3:
		var brighter := 0
		for i in air.glows.size():
			if air.glows[i][0].emission_energy_multiplier > glows[i] * 1.5:
				brighter += 1
		check(brighter == air.glows.size(), "%s: every glowing sign and window is brighter at night (%d of %d)" % [name, brighter, air.glows.size()])
		check(air.look.wet == 1.0 and air.rain_drops.visible and air.overlaid and air.wet_meshes.size() > 0, "%s: a storm soaks %d surfaces" % [name, air.wet_meshes.size()])
		check(game.world_environment.environment.sky.sky_material == air.sky_material, "%s: its own sky is up" % name)
		glows = air.glows.duplicate()
		# Leaving for a map without weather hands the sky and the cached materials back.
		game.arena_choice = MapCatalog.BRIDGEWORKS
		game._build_arena()
		step = 3
		waited = 0
	elif step == 3 and waited > 3:
		# Bridgeworks is profiled in horizon/, so its own sky is the static horizon sky made for it: not the
		# district's weather sky left behind, and not the bare arena panorama (the horizon failing to attach).
		var horizon = game.arena_root.get_node_or_null("Horizon")
		var sky_now = game.world_environment.environment.sky.sky_material
		var made_here: bool = horizon != null and horizon.static_sky != null and sky_now == horizon.static_sky and int(sky_now.get_meta("horizon_place", -1)) == MapCatalog.BRIDGEWORKS
		check(game.arena_root.get_node_or_null("DistrictWeather") == null and made_here, "%s: Bridgeworks has its own sky back and no weather" % name)
		check(glows.all(func(g): return not is_instance_valid(g[0]) or is_equal_approx(g[0].emission_energy_multiplier, g[1])), "%s: cached glowing materials are as they were" % name)
		_next()
	return false

# What the host sends and what a joiner makes of it.
func _rooms() -> void:
	var mp = game.mp
	mp.set_air(3, 4, false)
	mp._take_rules({"fl": 0, "tl": 0, "vh": true, "et": 1, "ew": 5})
	check(mp.env_time == 1 and mp.env_weather == 5, "a room's hour and weather are taken from the host")
	mp._take_rules({"fl": 0, "tl": 0, "vh": true})
	check(mp.env_time == 1 and mp.env_weather == 5, "a message without them changes nothing")
	mp.set_air(99, -3, false)
	check(mp.env_time == 4 and mp.env_weather == 0, "out-of-range choices are clamped")
	mp.set_air(0, 0, false)

func _next() -> void:
	at += 1
	step = 0
	waited = 0
	if at >= maps.size():
		print("RESULT weather_check passed=%d failed=%d" % [passed, failed])
		if OS.get_environment("FORCE_FAIL") == "1":
			failed += 1
		quit(1 if failed > 0 or passed == 0 else 0)
		return
	game.arena_choice = maps[at]
	game.mp.bot_count = 0
	game.game_state = "title"
	game._build_arena()
	game.game_state = "playing"
