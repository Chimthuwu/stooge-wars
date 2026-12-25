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
var since := 0    # the physics tick this map began on: the roof map is built per tick, not per frame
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
		return false
	var air = game.arena_root.get_node_or_null("DistrictWeather")
	var map: int = maps[at]
	var name: String = Forecast.PROFILES[map].id
	waited += 1
	if step == 0:
		if air == null or not air.ready_to_rain:
			if Engine.get_physics_frames() - since > 1800:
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
	since = Engine.get_physics_frames()
	if at >= maps.size():
		_shadow.call_deferred()
		return
	game.arena_choice = maps[at]
	game.mp.bot_count = 0
	game.game_state = "title"
	game._build_arena()
	game.game_state = "playing"

# SHADOW FOG: on any arena, only when chosen, gone without a trace when it is not.
func _shadow() -> void:
	var never := true
	for map in maps:
		for index in 400:
			never = never and Forecast.spell(map, 3, index) != "shadow"
	check(never, "shadow fog never comes round in dynamic weather")
	check(Forecast.WEATHERS[Forecast.SHADOW] == "SHADOW FOG" and Forecast.FIXED[Forecast.SHADOW] == "shadow", "it is a weather you can choose")
	var mp = game.mp
	mp.set_air(2, 0, false)
	for map in [MapCatalog.BRIDGEWORKS, MapCatalog.NEON_SHORES]:
		var label: String = MapCatalog.NAMES[map]
		mp.env_weather = 0
		game.arena_choice = map
		game._build_arena()
		for i in 20:
			await process_frame
		var env: Environment = game.world_environment.environment
		var fog = game.arena_root.get_node_or_null("ShadowFog")
		check(fog != null and not fog.on, "%s: not there until chosen" % label)
		var before := [env.fog_density, env.adjustment_saturation, game.arena_key_light.light_energy, env.ambient_light_color]
		mp.env_weather = Forecast.SHADOW
		for i in 5:
			await process_frame
		check(fog.on and env.fog_enabled and env.fog_density >= 0.009 and is_equal_approx(env.adjustment_saturation, 0.68), "%s: the fog comes down (density %.3f)" % [label, env.fog_density])
		check(fog.blooms != null and fog.blooms.get_child_count() > 0, "%s: its lamps bloom in it (%d)" % [label, fog.blooms.get_child_count()])
		mp.zombie = true
		for i in 3:
			await process_frame
		check(not fog.on, "%s: an outbreak keeps its own air" % label)
		mp.zombie = false
		for i in 3:
			await process_frame
		mp.env_weather = 0
		for i in 8:
			await process_frame
		var after := [env.fog_density, env.adjustment_saturation, game.arena_key_light.light_energy, env.ambient_light_color]
		check(not fog.on and absf(after[0] - before[0]) < 0.001 and is_equal_approx(after[1], before[1]) and absf(after[2] - before[2]) < 0.05 and fog.blooms == null, "%s: switched off, the arena is as it was (%s against %s)" % [label, after, before])
	# From the pause menu in a running match: the weather changes and the arena is not rebuilt.
	for race in [false, true]:
		var mode := "a race" if race else "a match"
		game._go_to_menu()
		for i in 20:
			await process_frame
		mp.env_weather = 0
		if race:
			game.race.config = {"laps": 1, "bots": 1, "skill": 1, "track": 0}
			game.race.armed = true
		else:
			game._set_arena(MapCatalog.NEON_SHORES)
		game._start_match()
		var left := 6000
		while left > 0 and (game.warming or game.loading_match or game.game_state != "playing"):
			await process_frame
			left -= 1
		var root_before: Node = game.arena_root
		var clock: float = mp.match_clock
		game.game_state = "paused"
		game.screen.open("pause")
		await process_frame
		var controls: Node = game.screen.find_child("match_controls", true, false)
		check(controls != null, "%s: match controls are offered while paused" % mode)
		if controls == null:
			continue
		controls.pressed.emit()
		await process_frame
		var forward: Node = game.screen.find_child("match_weather_forward", true, false)
		check(forward != null, "%s: they have the weather" % mode)
		var presses := 0
		while forward != null and mp.env_weather != Forecast.SHADOW and presses < 8:
			forward.pressed.emit()
			presses += 1
			await process_frame
			await process_frame
			forward = game.screen.find_child("match_weather_forward", true, false)
		for i in 10:
			await process_frame
		check(mp.env_weather == Forecast.SHADOW and game.arena_root.get_node("ShadowFog").on, "%s: SHADOW FOG comes down over it" % mode)
		check(game.arena_root == root_before and mp.match_clock >= clock and game.race.active == race, "%s: nothing is rebuilt or restarted" % mode)
		mp.env_weather = 0
	print("RESULT weather_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
