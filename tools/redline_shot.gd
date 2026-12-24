extends SceneTree
# Redline City from set viewpoints at chosen hours and skies, in a real window. Diagnostic.
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/redline_shot.gd -- <folder>
# VIEWS=a,b keeps some views; SKIES=noon,rain keeps some conditions.

const SKIES := {"noon": [2, 1, 3.0], "sunset": [3, 1, 3.0], "night": [4, 1, 3.0], "rain": [4, 3, 40.0], "dusk": [0, 0, 1.0]}
const VIEWS := {
	"thumb": [Vector3(92, 13, 214), Vector3(8, 26, 100), ["sunset"]],
	"overview": [Vector3(-420, 210, 430), Vector3(0, 0, -20), ["dusk", "noon"]],
	"boulevard": [Vector3(-90, 2.2, 303), Vector3(60, 6, 296), ["noon", "sunset", "night", "rain"]],
	"avenue": [Vector3(323, 2.4, 250), Vector3(314, 6, 130), ["night"]],
	"tower": [Vector3(60, 8, 210), Vector3(10, 30, 100), ["sunset", "night"]],
	"centre": [Vector3(147, 2.2, 60), Vector3(154, 6, -80), ["night"]],
	"expressway": [Vector3(437, 15, 40), Vector3(443, 12, -200), ["sunset", "rain"]],
	"northdeck": [Vector3(250, 16, -323), Vector3(0, 10, -300), ["night"]],
	"tunnel": [Vector3(-440, 2.2, 190), Vector3(-440, 3, 40), ["noon"]],
	"technical": [Vector3(-222, 3, 60), Vector3(-232, 3, -90), ["noon"]],
	"overpass": [Vector3(63, 2.4, 14), Vector3(60, 5, -80), ["sunset"]],
	"meet": [Vector3(-262, 3.4, -304), Vector3(-200, 1, -322), ["night"]],
	"charging": [Vector3(150, 9, 130), Vector3(226, 2, 196), ["night", "rain"]],
	"carpark": [Vector3(150, 24, 90), Vector3(235, 4, -20), ["noon", "night"]],
	"dealer": [Vector3(-110, 3, 200), Vector3(-155, 4, 250), ["sunset"]],
	"garages": [Vector3(-24, 3.0, 214), Vector3(8, 2, 256), ["night"]],
	"club": [Vector3(-344, 6.5, 176), Vector3(-404, 2, 100), ["night"]],
	"works": [Vector3(322, 26, -70), Vector3(382, 8, -165), ["sunset"]],
}

var game: Node
var path := "res://.godot/redline_shots"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		path = args[0]
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)
	_run.call_deferred()

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	game._set_arena(MapCatalog.REDLINE_CITY)
	game.game_state = "playing"
	game.screen.visible = false
	game.hud.visible = false
	var names := OS.get_environment("VIEWS").split(",", false)
	var skies := OS.get_environment("SKIES").split(",", false)
	for name: String in VIEWS:
		if not names.is_empty() and name not in names:
			continue
		var view: Array = VIEWS[name]
		for sky: String in view[2]:
			if not skies.is_empty() and sky not in skies:
				continue
			game.mp.env_time = SKIES[sky][0]
			game.mp.env_weather = SKIES[sky][1]
			game.mp.match_clock = SKIES[sky][2]
			for i in 40:
				game.player.global_position = view[0]
				game.player.velocity = Vector3.ZERO
				game.camera.look_at(view[1], Vector3.UP)
				game.health = 100.0
				if OS.get_environment("NOGUN") == "1":
					for child in game.camera.find_children("*", "VisualInstance3D", true, false):
						child.visible = false
				await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [path, name, sky])
			print("SHOT ", name, " ", sky, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " fps ", Performance.get_monitor(Performance.TIME_FPS))
	quit()
