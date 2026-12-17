extends SceneTree
# Diagnostic (windowed): how long the game takes to reach the main menu and what the menu costs to sit in.
#   godot --path . --script res://tools/menu_perf.gd
var game
var t0 := 0
var ready_at := -1
var frames: Array = []
var last := 0
func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	t0 = Time.get_ticks_msec()
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if ready_at < 0:
		if game.is_node_ready() and not game.warming and game.game_state == "title":
			ready_at = Time.get_ticks_msec()
			Engine.max_fps = 0
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			last = now
		return false
	frames.append((now - last) / 1000.0)
	last = now
	if Time.get_ticks_msec() - ready_at < 20000:
		return false
	frames.sort()
	var total := 0.0
	for f in frames:
		total += f
	print("PERF to_menu=%.1fs  avg_fps=%.0f  p95_frame=%.1fms  worst=%.0fms  draws=%d  objects=%d  nodes=%d  ram=%.0fMB  vram=%.0fMB" % [
		(ready_at - t0) / 1000.0, frames.size() / (total / 1000.0), frames[int(frames.size() * 0.95)], frames[-1],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	return true
