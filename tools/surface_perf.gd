extends SceneTree
# Frame time of an arena's views with the surface pass and without it (SURFACE_OFF=1), in a real window:
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/surface_perf.gd -- <map> [<map> ...]
# For each map: the first spawn at standing height looking along the ground, and from 7 m up looking
# across and down. Prints the mean and 95th-percentile frame time over 240 frames. Diagnostic.
var game
var maps: Array = []
var at := -1
var view := 0
var frames := 0
var times: Array = []
var poses: Array = []
var last := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		maps.append(int(a))
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)

func _process(_d: float) -> bool:
	if game.warming:
		return false
	if poses.is_empty() or view >= poses.size():
		at += 1
		if at >= maps.size():
			quit()
			return true
		game.arena_choice = maps[at]
		game.mp.bot_count = 0
		game.viewmodel_container.visible = false
		game.game_state = "title"
		game._build_arena()
		game.game_state = "playing"
		var s: Vector3 = game.arena_info.get("spawn_points", [Vector3.ZERO])[0]
		poses = [[s + Vector3(0, 1.7, 0), s + Vector3(30, 0.5, 0)], [s + Vector3(0, 8.7, 0), s + Vector3(30, -3.0, 30)]]
		view = 0
		frames = -90
		times = []
		return false
	game.player.global_position = poses[view][0] - Vector3.UP * (game.camera.global_position.y - game.player.global_position.y)
	game.player.velocity = Vector3.ZERO
	game.camera.look_at(poses[view][1], Vector3.UP)
	game.health = 100
	var now := Time.get_ticks_usec()
	if frames >= 0:
		times.append((now - last) / 1000.0)
	last = now
	frames += 1
	if frames >= 240:
		times.sort()
		var mean := 0.0
		for t in times:
			mean += t
		mean /= times.size()
		print("PERF map=%d view=%d surfaces=%s mean=%.2fms p95=%.2fms draws=%d" % [maps[at], view, OS.get_environment("SURFACE_OFF") != "1", mean, times[int(times.size() * 0.95)],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		view += 1
		frames = -30
		times = []
	return false
