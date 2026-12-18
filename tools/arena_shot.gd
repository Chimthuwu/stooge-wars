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
		["helix_chamber", Vector3(-44, 8.2, -44), Vector3(0, 8, 0), "the 120 m chamber from the ring"],
		["helix_vault", Vector3(-40, 2.2, -40), Vector3(0, 22, 0), "the vault and the hanging chains, from the floor"],
		["helix_gallery", Vector3(-43, 12.2, 0), Vector3(0, 12, 0), "the gallery across the void"],
		["helix_balcony", Vector3(-29, 16.2, 0), Vector3(0, 14, 0), "the balcony and the bridges"],
		["helix_pit", Vector3(-6, -8.2, -6), Vector3(6, -4, 6), "the lower chamber, from the pit floor"],
		["helix_nave", Vector3(-52, 2.2, 0), Vector3(0, 10, 0), "the long sightline down the nave"],
	],
	MapCatalog.YARD: [
		["yard_overview", Vector3(-52, 18, -52), Vector3(0, 8, -24), "the enlarged yard"],
		["yard_towers", Vector3(2, 22, -78), Vector3(0, 14, -50), "the gantry and the scaffold above the middle deck"],
		["yard_perch", Vector3(10, 14, 46), Vector3(24, 11, 46), "the perch off the north-east deck"],
		["yard_lanes", Vector3(0, 3, 0), Vector3(30, 2, 22), "container lanes"],
		["yard_crane", Vector3(-20, 8, -16), Vector3(0, 5, 0), "the crane deck"],
		["yard_floats", Vector3(-6, 13, 12), Vector3(18, 6, -4), "the two floating platforms off the crane deck"],
	],
	MapCatalog.PSYCHOSIS_BASIN: [
		["basin_wide", Vector3(0, 22, 80), Vector3(0, 6, -20), "the basin, the lake and the arch"],
		["basin_deck", Vector3(18, 4, 18), Vector3(0, 8, -10), "the main deck"],
		["basin_outer", Vector3(64, 7, 0), Vector3(0, 6, -40), "from the east platform, over the water"],
		["basin_lake", Vector3(-20, 2, -40), Vector3(30, -6, 20), "the lake surface"],
	],
	MapCatalog.QUARRY: [
		["quarry_overview", Vector3(-62, 34, -62), Vector3(0, 2, 0), "the quarry floor, the plateau and the four ramps"],
		["quarry_plateau", Vector3(-34, 9, -34), Vector3(0, 4, 0), "the plateau and its pillars, from the north-west"],
		["quarry_ring", Vector3(40, 2.2, 40), Vector3(-10, 4, -10), "the open floor, from the south-east corner"],
	],
	MapCatalog.DUSTBOWL: [
		["port_folk", Vector3(62, 1.2, -72), Vector3(63, 0.6, -95), "the port folk"],
		["port_folk_near", Vector3(55, 0.4, -90), Vector3(50, 0.2, -97), "traders and scrappers"],
	],
	MapCatalog.LOWLINE: [
		["lowline_overview", Vector3(-150, 60, 150), Vector3(0, 0, 0), "the district from the south-west"],
		["lowline_boulevard", Vector3(-158, 3, 100), Vector3(-158, 2, -60), "the boulevard, from the road"],
		["lowline_depot", Vector3(-70, 3, -48), Vector3(40, 3, -48), "through the bus depot"],
		["lowline_market", Vector3(-30, 4, 44), Vector3(-60, 2, 20), "the night market"],
		["lowline_court", Vector3(30, 4, 36), Vector3(60, 2, 42), "the court"],
		["lowline_roof", Vector3(66, 22, -40), Vector3(80, 14, -13), "the radio roof"],
	],
	MapCatalog.BLACKWATER_LOCK: [
		["blackwater_overview", Vector3(-200, 70, 170), Vector3(0, -5, 0), "the lock from the south-west"],
		["blackwater_upper", Vector3(-150, 5, -65), Vector3(150, 3, -65), "along the crest crossing"],
		["blackwater_chamber", Vector3(-110, -8, 65), Vector3(0, -8, 65), "the lower crossing"],
		["blackwater_gantry", Vector3(-140, 8, 0), Vector3(0, 6, 0), "the maintenance gantry"],
		["blackwater_pump", Vector3(-60, -6, 40), Vector3(-85, -6, 0), "a pump house"],
	],
	MapCatalog.VICE_DISTRICT: [
		["vice_station", Vector3(-40, 3, -150), Vector3(0, 9, -185), "the station"],
		["vice_platform", Vector3(-55, 9.5, -179), Vector3(20, 9, -188), "on the platform"],
		["vice_highway", Vector3(60, 4, 140), Vector3(0, 14, 186), "the south highway"],
		["vice_overview", Vector3(-200, 80, 170), Vector3(0, 0, 0), "the district from the south-west"],
		["vice_boulevard", Vector3(-180, 3, 130), Vector3(-180, 2, -60), "the neon boulevard"],
		["vice_strip", Vector3(-150, 3, 0), Vector3(0, 3, 0), "the casino strip"],
		["vice_casino", Vector3(-82, 2, -17), Vector3(-65, 3, -48), "the casino lobby"],
		["vice_club", Vector3(70, 22, 30), Vector3(70, 3, 48), "the club"],
		["vice_tunnel", Vector3(-110, -5, 85), Vector3(0, -6, 85), "the bypass tunnel"],
		["vice_skywalk", Vector3(-12, 12, -48), Vector3(0, 8, 20), "the skywalk"],
		["vice_metro_street", Vector3(-90, 2, 24), Vector3(-112, 1, 12), "the metro entrance"],
		["vice_metro_hall", Vector3(-88, -5, 12), Vector3(-112, -7, -4), "the ticket hall"],
		["vice_metro", Vector3(-122, -13.5, -2), Vector3(-92, -15, -13), "the metro platform and train"],
		["vice_pachinko", Vector3(-64, 0.6, 27), Vector3(-78, 1, 18), "the pachinko parlour"],
		["vice_stripclub", Vector3(35.9, 0.8, -115), Vector3(45, 0.6, -110), "the Velvet Room"],
		["vice_parlour", Vector3(89.4, 0.6, -99.4), Vector3(95.5, 0.4, -95), "the parlour reception"],
		["vice_market", Vector3(-118, 3.5, 33), Vector3(-114, 1.5, 62), "the night market"],
		["vice_venue_street", Vector3(20, 4, -84), Vector3(40, 3, -112), "a venue from the street"],
	],
	MapCatalog.FOUNDRY: [
		["foundry_core", Vector3(-22, 6, -22), Vector3(0, 5, 0), "the reactor floor"],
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
		if OS.get_environment("ONLY") != "":
			maps = maps.filter(func(m): return str(m) in OS.get_environment("ONLY").split(","))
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
