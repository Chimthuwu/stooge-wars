extends SceneTree
# Measures the new city at 1280x720 in a real window.
#   godot --path . --resolution 1280x720 --script res://tools/city_perf.gd

var game: Node
var frame := 0
var built := false
var samples: Array = []

func _initialize() -> void:
	var scene: PackedScene = load("res://Main.tscn")
	game = scene.instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if not built:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		game.arena_choice = 10
		game._build_arena()
		game._start_match()
		built = true
		return false
	frame += 1
	if frame > 30 and frame % 30 == 0:
		samples.append(Engine.get_frames_per_second())
	if frame >= 630:
		var total := 0.0
		for s in samples:
			total += s
		print("PERF frames=", frame, " samples=", samples.size(), " avg_fps=", snappedf(total / maxf(1.0, samples.size()), 0.1), " min=", samples.min(), " max=", samples.max())
		print("PERF draw_calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " physics_bodies=", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
		quit()
		return true
	return false
