extends SceneTree
# Pictures of every Arena Match map, in a real window:
#   godot --path . --script res://tools/arena_shot.gd
# Frames go to %APPDATA%/Godot/app_userdata/Stooge Wars/arenashots/.
#
# Diagnostic, not a test: nothing here passes or fails. It is how the maps are looked at.

const SHOTS := {
	MapCatalog.BRIDGEWORKS: [
		["bridgeworks_trusses", Vector3(0, 9.0, -26), Vector3(0, 12.5, 0), "the overhead trusses, from the floor"],
		["bridgeworks_floor", Vector3(-34, 6, -34), Vector3(0, 2, 0), "the arena floor"],
	],
	MapCatalog.HELIX: [
		["helix_chamber", Vector3(-30, 9, -30), Vector3(4, 4, 4), "the main chamber from the ring"],
		["helix_ground", Vector3(-20, 2.2, -20), Vector3(4, 2, 4), "ground floor and the pit rim"],
		["helix_gallery", Vector3(-18, 13, -18), Vector3(4, 6, 4), "the gallery"],
		["helix_pit", Vector3(-6, -6.5, -6), Vector3(6, -8, 6), "the lower chamber, from the pit floor"],
	],
	MapCatalog.YARD: [
		["yard_overview", Vector3(-52, 16, -52), Vector3(0, 6, 0), "the enlarged yard"],
		["yard_decks", Vector3(-30, 14, -12), Vector3(-46, 11, -46), "the decks over the lanes"],
		["yard_lanes", Vector3(0, 3, 0), Vector3(30, 2, 22), "container lanes"],
		["yard_crane", Vector3(-20, 8, -16), Vector3(0, 5, 0), "the crane deck"],
	],
	MapCatalog.PSYCHOSIS_BASIN: [
		["basin_wide", Vector3(0, 22, 80), Vector3(0, 6, -20), "the basin, the lake and the arch"],
		["basin_deck", Vector3(18, 4, 18), Vector3(0, 8, -10), "the main deck"],
		["basin_outer", Vector3(64, 7, 0), Vector3(0, 6, -40), "from the east platform, over the water"],
		["basin_lake", Vector3(-20, 2, -40), Vector3(30, -6, 20), "the lake surface"],
	],
	MapCatalog.FOUNDRY: [
		["foundry_core", Vector3(-22, 6, -22), Vector3(0, 5, 0), "the reactor floor"],
	],
	MapCatalog.DECK16: [
		["deck16_overview", Vector3(34, 28, -34), Vector3(-6, 8, 22), "the whole Deck 16 footprint"],
		["deck16_lifts", Vector3(-28, 15, 20), Vector3(-44, 4, 21), "the twin lifts and slime vats"],
		["deck16_floor", Vector3(24, 3.5, -6), Vector3(-16, 2, 22), "the main floor"],
		["deck16_ledge", Vector3(35, 25, 20), Vector3(-6, 10, 2), "from the high sniper spawn"],
	],
}

var game: Node
var frame := 0
var map_index := 0
var shot := 0
var maps: Array = []
var wait := 0
var path := "user://arenashots"

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if maps.is_empty():
		maps = SHOTS.keys()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	if frame == 2:
		_build(maps[map_index])
		return false
	if wait > 0:
		wait -= 1
		return false
	var views: Array = SHOTS[maps[map_index]]
	var view: Array = views[shot]
	game.player.global_position = view[1]
	game.player.velocity = Vector3.ZERO
	game.health = 100.0
	game.camera.look_at(view[2], Vector3.UP)
	if frame % 3 == 0:
		var image: Image = root.get_viewport().get_texture().get_image()
		image.save_png("%s/%s.png" % [path, view[0]])
		print("SHOT %s — %s" % [view[0], view[3]])
		shot += 1
		if shot >= views.size():
			shot = 0
			map_index += 1
			if map_index >= maps.size():
				quit(0)
				return true
			_build(maps[map_index])
		wait = 6
	return false

func _build(index: int) -> void:
	game.arena_choice = index
	game.mp.bot_count = 0
	game.game_state = "title"
	game._build_arena()
	# The menu is the front end, not the map: step out of it before the camera moves.
	game.game_state = "playing"
	if is_instance_valid(game.screen):
		game.screen.visible = false
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false
	wait = 30
