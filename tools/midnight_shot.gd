extends SceneTree
# Midnight Interchange from set viewpoints at chosen hours and skies, in a real window. Diagnostic.
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/redline_shot.gd -- <folder>
# VIEWS=a,b keeps some views; SKIES=noon,rain keeps some conditions.

const SKIES := {"noon": [2, 1, 3.0], "sunset": [3, 1, 3.0], "night": [4, 1, 3.0], "rain": [4, 3, 40.0], "dusk": [0, 0, 1.0]}
const VIEWS := {
	"thumb": [Vector3(70, 72, -250), Vector3(-70, 18, 130), ["dusk"]],
	"overview": [Vector3(-470, 240, 440), Vector3(20, 0, -150), ["dusk", "night"]],
	"wangan": [Vector3(-10, 15.2, 380), Vector3(250, 16, 380), ["night", "sunset"]],
	"wangan_rain": [Vector3(350, 15.4, 75), Vector3(350, 14, -20), ["rain"]],
	"pass_low": [Vector3(-290, 3, -150), Vector3(-80, 22, -150), ["sunset"]],
	"hairpin": [Vector3(-60, 29, -170), Vector3(-320, 44, -220), ["noon", "night"]],
	"summit": [Vector3(0, 59, -330), Vector3(60, 58, -380), ["sunset", "night"]],
	"overlook": [Vector3(40, 58, -318), Vector3(-80, 10, 60), ["night"]],
	"village": [Vector3(-200, 2.2, -78), Vector3(-80, 4, -82), ["sunset", "night"]],
	"village_lane": [Vector3(-60, 2.0, -93), Vector3(60, 5, -93), ["night"]],
	"shrine": [Vector3(63, 1.8, -75), Vector3(63, 10, -125), ["sunset", "night"]],
	"tunnel_in": [Vector3(-430, 2.0, 70), Vector3(-430, 3.5, 140), ["noon", "night"]],
	"tunnel_out": [Vector3(-430, 2.4, 40), Vector3(-430, 4, 110), ["night"]],
	"corridor": [Vector3(-443, 1.7, 76), Vector3(-443, 2, 134), ["night"]],
	"summit_tunnel": [Vector3(30, 58.0, -390), Vector3(130, 59, -390), ["night"]],
	"toll": [Vector3(-430, 16, 345), Vector3(-430, 14, 280), ["night"]],
	"city_street": [Vector3(-200, 2.2, 20), Vector3(-200, 6, 170), ["night", "noon"]],
	"underground": [Vector3(-100, 2.0, 340), Vector3(-100, 3, 230), ["night"]],
	"bays": [Vector3(-90, 2.0, 245), Vector3(-130, 3, 210), ["night"]],
	"meet": [Vector3(-100, 2.0, 262), Vector3(-80, 1, 278), ["night"]],
	"dealer": [Vector3(-58, 1.8, 215), Vector3(-10, 2, 215), ["night"]],
	"parking": [Vector3(-170, 2.0, 262), Vector3(-60, 2, 252), ["night"]],
	"food": [Vector3(-90, 2.0, 255), Vector3(-90, 3, 330), ["night"]],
	"depot": [Vector3(320, 3, 360), Vector3(320, 8, 240), ["sunset", "night"]],
	"depot_roofs": [Vector3(300, 8.5, 247), Vector3(350, 10, 247), ["night"]],
	"blocks": [Vector3(130, 2.2, 20), Vector3(130, 8, 170), ["noon", "night"]],
	"interchange": [Vector3(-330, 22, 120), Vector3(-330, 10, -60), ["night"]],
}

var game: Node
var path := "res://.godot/midnight_shots"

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
	game._set_arena(int(OS.get_environment("MAPID")) if OS.get_environment("MAPID") != "" else MapCatalog.MIDNIGHT)
	game.game_state = "playing"
	game.screen.visible = false
	game.hud.visible = false
	for hide: String in OS.get_environment("HIDE").split(",", false):
		for node in game.arena_root.find_children(hide + "*", "Node3D", true, false):
			node.visible = false
	if OS.get_environment("NOPEOPLE") == "1":
		for node in game.arena_root.find_children("MidnightCivilians", "Node", true, false):
			node.queue_free()
	if OS.get_environment("NOLAND") == "1":
		for node in game.arena_root.find_children("LandBody", "StaticBody3D", true, false):
			node.queue_free()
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
			if OS.get_environment("PERF") == "1":
				var t := Time.get_ticks_usec()
				for i in 120:
					await process_frame
				print("PERF ", name, " ", sky, " ms/frame ", (Time.get_ticks_usec() - t) / 120000.0, " process ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " physics ", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, " bodies ", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), " objects ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [path, name, sky])
			print("SHOT ", name, " ", sky, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " fps ", Performance.get_monitor(Performance.TIME_FPS))
	quit()
