extends SceneTree
# Windowed frame-time probe for Deck 16: fps and draw calls with the scene lights on, then off.
var game: Node
var frame := 0
var phase := "build"
var lights: Array = []
var samples: Array = []
var results := {}

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if game.game_state != "title":
		game.game_state = "playing"
	frame += 1
	if phase == "build":
		if frame < 3:
			return false
		game.arena_choice = MapCatalog.DECK16
		game.mp.bot_count = int(OS.get_environment("BOTS")) if not OS.get_environment("BOTS").is_empty() else 0
		game.mp.skill = 1
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		game.game_state = "playing"
		var stack: Array = [game.arena_root] if "arena_root" in game else [game]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if n is Light3D: lights.append(n)
		phase = "lit"
		frame = 0
		samples = []
		return false
	if phase == "lit" or phase == "dark":
		if frame > 60:
			samples.append([Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		if frame >= 60 * 8:
			results[phase] = samples
			if phase == "lit":
				for l in lights: l.visible = false
				phase = "dark"
			else:
				print("RESULT lights=%d" % lights.size())
				for key in results:
					var fps := 0.0
					var draws := 0
					for smp in results[key]:
						fps += smp[0]
						draws = smp[1]
					print("FPS %s avg %.1f draws %d" % [key, fps / maxf(1.0, results[key].size()), draws])
				quit(0)
				return true
			frame = 0
			samples = []
	return false
