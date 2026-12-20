extends SceneTree
# What a match costs, map by map, at the High and Low presets with three bots:
#   godot --path . --resolution 1920x1080 --script res://tools/match_perf.gd
# Prints one line per map and preset. Uses (and saves over) the settings in user://, so give it its own APPDATA.
var game
var runs: Array = []
var at := -1
var samples: Array[float] = []
var last_us := 0
var t := 0.0
var frames := 0
var worst := 0.0
var load_ms := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	for preset in ([2] if OS.get_environment('HIGH_ONLY') else [2, 0]):
		for map in MapCatalog.SKY:
			runs.append([preset, map])

func _next() -> bool:
	at += 1
	if at >= runs.size():
		quit()
		return false
	var settings = game.settings
	settings.set_preset(runs[at][0])
	settings.vsync = false
	settings.fps_cap = 0
	settings.resolution = settings.RESOLUTIONS.find(Vector2i(1920, 1080))
	settings.apply_display()
	settings.apply_graphics()
	seed(8128)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game.mp.bot_count = 3
	var before := Time.get_ticks_msec()
	if game.arena_choice == runs[at][1]:
		game._reload_arena()
	else:
		game._set_arena(runs[at][1])
		# Browsing no longer builds: measure the build itself, as this number means to.
		if not game.arena_built():
			game._build_arena()
	load_ms = Time.get_ticks_msec() - before
	game._start_match()
	game.health = 100000
	t = 0.0
	samples.clear()
	last_us = Time.get_ticks_usec()
	frames = 0
	worst = 0.0
	samples.clear()
	last_us = Time.get_ticks_usec()
	return true

func _process(delta: float) -> bool:
	if at < 0:
		if game.warming or game.game_state != "title":
			return false
		_next()
		return false
	if at >= runs.size():
		return true
	game.game_state = "playing"
	game.health = 100000
	game.player.rotation.y += delta * 0.8
	var now := Time.get_ticks_usec()
	var elapsed := (now - last_us) * 0.001
	last_us = now
	t += delta
	if t < 2.5:
		return false
	samples.append(elapsed)
	frames += 1
	worst = maxf(worst, delta)
	if t > 10.5:
		samples.sort()
		print("TIMES %s %s median=%.2f p95=%.2f" % [MapCatalog.name_of(runs[at][1]),root.size,samples[samples.size()/2], samples[int(samples.size()*0.95)]])
		print("PERF %-4s %-16s load %5.1fs  fps %4d  worst %4dms  draws %5d  vram %4dMB" % [
			game.settings.PRESETS[runs[at][0]], MapCatalog.name_of(runs[at][1]), load_ms / 1000.0, frames / (t - 2.5), worst * 1000,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
		_next()
	return false
