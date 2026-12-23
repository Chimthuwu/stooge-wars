extends "res://tools/arena_shot.gd"
# Pictures of the three districts with weather, at chosen hours and skies, in a real window:
#   godot --path . --resolution 1280x720 --script res://tools/weather_shot.gd -- <folder> [perf]
# ONLY=8 keeps one map; VIEWS=a,b keeps some views; SKIES=noon,rain keeps some conditions.
# Diagnostic, not a test.

const Forecast := preload("res://weather/forecast.gd")

# name: [time choice, weather choice, match clock]
const SKIES := {
	"noon": [2, 1, 3.0], "sunset": [3, 1, 3.0], "night": [4, 1, 3.0],
	"rain": [2, 3, 40.0], "nightrain": [4, 3, 40.0], "storm": [3, 4, 40.0], "fog": [1, 5, 20.0], "overcast": [2, 2, 20.0],
}
const WATCH := {
	MapCatalog.LOWLINE: ["lowline_viaduct_under", "lowline_market_cross", "lowline_stairs", "lowline_boulevard", "lowline_corridor"],
	MapCatalog.KICKFLIP_DISTRICT: ["kf_park", "kf_strip", "kf_canal", "kf_warehouse", "kf_shop"],
	MapCatalog.NEON_SHORES: ["marina", "boulevard", "beach", "aquarium", "lobby", "quarantine"],
}

var jobs: Array = []
var job := -1
var building := 0
var settle := 0

func _process(delta: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if jobs.is_empty():
		var only := OS.get_environment("ONLY")
		var views := OS.get_environment("VIEWS").split(",", false)
		var skies := OS.get_environment("SKIES").split(",", false)
		for map in WATCH:
			if only != "" and str(map) not in only.split(","):
				continue
			for view in SHOTS[map]:
				if view[0] not in WATCH[map] or (not views.is_empty() and view[0] not in views):
					continue
				for key in SKIES:
					if skies.is_empty() or key in skies:
						jobs.append([map, view, key])
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
		_advance()
		return false
	if job >= jobs.size():
		quit()
		return true
	var map: int = jobs[job][0]
	var view: Array = jobs[job][1]
	var sky: Array = SKIES[jobs[job][2]]
	game.mp.env_time = sky[0]
	game.mp.env_weather = sky[1]
	game.mp.match_clock = sky[2]
	game.player.global_position = view[1]
	game.player.velocity = Vector3.ZERO
	game.camera.look_at(view[2], Vector3.UP)
	game.health = 100.0
	var air = game.arena_root.get_node_or_null("DistrictWeather")
	if air == null or not air.ready_to_rain:
		return false
	settle += 1
	if settle < 40:
		return false
	if perf:
		samples.append(delta * 1000.0)
		if samples.size() < 120:
			return false
		var mean := 0.0
		for ms in samples:
			mean += ms / samples.size()
		samples.sort()
		print("PERF %s %s %.0f fps, worst %.1f ms, %d draws" % [view[0], jobs[job][2], 1000.0 / mean, samples[119], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		samples.clear()
	else:
		root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [path, view[0], jobs[job][2]])
		print("SHOT %s %s wet=%.2f rain=%.2f hour=%.1f" % [view[0], jobs[job][2], air.look.wet, air.look.rain, air.look.hour])
	_advance()
	return false

func _advance() -> void:
	job += 1
	settle = 0
	if job < jobs.size() and jobs[job][0] != building:
		building = jobs[job][0]
		_build(building)
