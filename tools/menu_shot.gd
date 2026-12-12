extends SceneTree
# The finished front end in a real window (diagnostic, no pass/fail):
#   godot --path . --resolution 1280x720 --script res://tools/menu_shot.gd -- <output folder>
# Takes the rainy flyover at several points of its loop, then each menu page over it.

var game: Node
var folder := "user://menushots"
var frame := 0
var step := 0
var steps: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _process(_d: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if steps.is_empty():
		if game.game_state != "title" or frame < 90:
			return false
		for t in [0.0, 120.0, 300.0, 520.0]:
			steps.append({"name": "flyover_%03d" % int(t), "clock": t})
		steps.append({"name": "flyover_lightning", "clock": 200.0, "flash": true})
		for page in ["main", "options_sound", "options_graphics", "options_controls", "options_controls_pad", "multiplayer_arena", "multiplayer_roam", "singleplayer_arena", "exit"]:
			steps.append({"name": "page_" + page, "page": page})
		frame = 0
		return false
	var s: Dictionary = steps[step]
	if frame == 1:
		if s.has("clock"):
			game.flyover.clock = s.clock
			game.screen.open("main")
			if s.get("flash", false):
				game.flyover.next_flash = 0.0
		elif s.has("page"):
			game.screen.open_named(s.page)
	if frame == (60 if s.has("clock") else 50):
		root.get_texture().get_image().save_png("%s/%s.png" % [folder, s.name])
		print("SHOT ", s.name)
		step += 1
		frame = 0
		if step >= steps.size():
			quit()
	return false
