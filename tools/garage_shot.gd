extends SceneTree
# The race setup page with the garage open, in a real window (diagnostic, no pass/fail). ALWAYS add --screen 1:
#   godot --path . --screen 1 --resolution 1600x900 --script res://tools/garage_shot.gd -- <output folder>
# Saves and restores the player's livery choices.

const Livery := preload("res://livery/livery.gd")

var game: Node
var folder := "user://garageshots"
var started := false
var frame := 0
var saved := PackedByteArray()
var had := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	DirAccess.make_dir_recursive_absolute(folder)
	had = FileAccess.file_exists(Livery.SAVE)
	if had:
		saved = FileAccess.get_file_as_bytes(Livery.SAVE)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	frame += 1
	if started or game.warming or game.game_state != "title" or frame < 5:
		return false
	started = true
	_run()
	return false

func _run() -> void:
	var menu = game.screen
	var shots := [["car", "cherry_red", false], ["car", "drift_team", true], ["car", "stooge", true], ["bike", "peta", true], ["bike", "synthwave", false]]
	for s in shots:
		game.race.kind = s[0]
		Livery.choose(s[0], [s[1], -1, -1, -1, -1, -1])
		var g = load("res://livery/garage.gd")
		g.paint_open = s[2]
		menu.open("racing")
		for i in 12:
			await process_frame
		root.get_texture().get_image().save_png("%s/garage_%s_%s.png" % [folder, s[0], s[1]])
	if had:
		var f := FileAccess.open(Livery.SAVE, FileAccess.WRITE)
		f.store_buffer(saved)
		f.close()
	elif FileAccess.file_exists(Livery.SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Livery.SAVE))
	print("SHOTS ", shots.size())
	quit(0)
