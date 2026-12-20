extends SceneTree
# What one flashlight toggle costs: the frame times right after it flips, cold (the first
# toggle after a real match start) and then repeated. The game's own toggle only sets
# flashlight.visible, so this measures the same path the F key takes.
#
#   godot --path . --script res://tools/flashlight_perf.gd
#
# Prints one line per toggle: the frame at the flip and the worst frame in the 30 after it.
# Windowed on purpose — a headless run has no GPU to pay the cost on.

var game: Node
var frame := 0
var phase := 0            # 0 wait, 1 start match, 2 wait playing, 3 settle, 4..: toggling
var round_index := 0
var capture_left := 0
var capture_on := false
var results: Array = []
var pending: Array = []   # frame deltas of the current capture window
var started := false

const SETTLE := 60        # frames of stillness before the first toggle
const WINDOW := 30        # frames measured after each flip

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(delta: float) -> bool:
	frame += 1
	if game.warming:
		return false
	if phase == 0:
		if frame < 3:
			return false
		game.game_state = "title"
		game.mp.bot_count = 0
		game.mp.vehicles_on = true
		game.arena_choice = MapCatalog.VICE_DISTRICT
		game._start_match()
		started = true
		phase = 1
		return false
	if phase == 1:
		if game.warming or not started:
			return false
		phase = 2
		return false
	if phase == 2:
		if game.game_state != "playing" or game.warming:
			return false
		# A real match start ran (including the flashlight warm-up). Look down the strip.
		game.player.global_position = Vector3(-150, 3, 0)
		game.player.velocity = Vector3.ZERO
		game.camera.look_at(Vector3(0, 3, 0), Vector3.UP)
		if is_instance_valid(game.screen):
			game.screen.visible = false
		for node in game.find_children("*", "CanvasLayer", true, false):
			node.visible = false
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		phase = 3
		frame = 0
		return false
	if phase == 3:
		game.player.velocity = Vector3.ZERO
		if frame < SETTLE:
			return false
		phase = 4
		_begin_toggle()
		return false
	if capture_left > 0:
		pending.append(delta * 1000.0)
		capture_left -= 1
		if capture_left == 0:
			return _end_toggle()
		return false
	return false

func _begin_toggle() -> void:
	# The flip itself: measure the frame it lands on plus the next WINDOW frames.
	game.flashlight.visible = not game.flashlight.visible
	capture_on = game.flashlight.visible
	capture_left = WINDOW
	pending = []

func _end_toggle() -> bool:
	var worst := 0.0
	var at := -1
	for i in pending.size():
		if pending[i] > worst:
			worst = pending[i]
			at = i
	results.append([round_index, capture_on, pending[0], worst, at])
	print("FLASHLIGHT round %d %s: flip frame %.1f ms, worst %.1f ms at +%d over %d" % [
		round_index, "on " if capture_on else "off", pending[0], worst, at, WINDOW])
	round_index += 1
	if round_index >= 8:
		_report()
		quit(0)
		return true
	_begin_toggle()
	return false

func _report() -> void:
	var cold_on: Array = results[0]
	var cold_off: Array = results[1]
	var warm_worst := 0.0
	for i in range(2, results.size()):
		warm_worst = maxf(warm_worst, results[i][3])
	print("FLASHLIGHT SUMMARY cold on: flip %.1f worst %.1f | cold off: flip %.1f worst %.1f | warm worst over %d rounds: %.1f" % [
		cold_on[2], cold_on[3], cold_off[2], cold_off[3], results.size() - 2, warm_worst])
