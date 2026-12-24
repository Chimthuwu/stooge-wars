extends SceneTree
# Windowed pictures of Racing: the menu, the grid, the lap at speed, combat and the results.
# godot --path . --screen 1 --resolution 1280x720 --script res://tools/race_shot.gd -- <folder> [car|bike]
var game: Node
var folder := ""
var kind := "car"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	if args.size() > 1: kind = args[1]
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _shot(name: String) -> void:
	if game.game_state == "paused":
		game._overlay_primary()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [folder, kind, name])

func _until(done: Callable) -> void:
	while not done.call():
		if game.game_state == "paused":
			game._overlay_primary()
		await physics_frame

func _wait(seconds: float) -> void:
	var race = game.race
	var until: float = race.clock + seconds
	await _until(func(): return race.clock >= until)

func _run() -> void:
	await _until(func(): return not game.warming and game.game_state == "title")
	var race = game.race
	game.screen.open("main"); await _shot("menu_main")
	race.kind = kind
	race.config = {"laps": 1, "bots": 7, "skill": 1, "combat": true, "track": 3}
	game.screen.open("racing"); await _shot("menu_race")
	race.armed = true
	game._start_match()
	await _until(func(): return race.active and race.phase == "countdown" and not game.loading_match)
	await _wait(2.8); await _shot("grid")
	await _until(func(): return race.phase == "racing")
	var mine = load("res://racing/driver.gd").new()
	mine.setup(race.track, 2, 4, 45.0)
	race.drivers[game.mp.me()] = mine
	race.cars[game.mp.me()].rockets = 4
	await _wait(2.5); await _shot("start")
	var me: int = game.mp.me()
	for mark in [[170, "straight"], [260, "paddock"], [420, "gallery"], [520, "bridge"], [1010, "dock"], [1500, "coast"], [1850, "station"], [2300, "service"], [2630, "gate"], [2850, "finish"]]:
		await _until(func(): return race.state.racers[me].s >= mark[0] and race.state.racers[me].lap >= 0 or race.phase != "racing" or race.clock > 160.0)
		if mark[1] in ["dock", "coast"]:
			race._fire_rocket(me)
			await _wait(0.12)
		await _shot(mark[1])
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 64
	await _until(func(): return race.phase == "over")
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	for i in 20: await process_frame
	await _shot("results")
	quit()
