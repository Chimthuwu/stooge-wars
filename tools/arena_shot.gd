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
		["vice_empty_roof", Vector3(-42, 25, 38), Vector3(38, 0, -15), "over the Afterlife roofs"],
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
		["vice_kaiju", Vector3(-104, 0.55, -4), Vector3(-135, 59, -38), "the Stooge Kaiju from the strip"],
		["vice_led", Vector3(-93, 0.35, 5), Vector3(-134, 19, -26), "the Golden Orbit displays"],
		["vice_hotel_view", Vector3.ZERO, Vector3.ZERO, "Love.exe above House of Lanterns"],
		["vice_izakaya_out", Vector3.ZERO, Vector3.ZERO, "the Golden Crane entrance"],
		["vice_izakaya_in", Vector3.ZERO, Vector3.ZERO, "inside the Golden Crane"],
		["vice_electronics", Vector3(116, 0.3, -15), Vector3(134, 4.7, -24), "Phosphor Electronics"],
		["vice_residential", Vector3(192, 0.4, 13), Vector3(207, 13, -25), "apartments over the east boulevard"],
		["vice_approach", Vector3(9, 0.6, -174), Vector3(0, 9, -184), "the west station approach"],
		["vice_smokers", Vector3(45, 0.45, 15), Vector3(54, 1.7, 20), "Afterlife smoking bay"],
		["vice_street_skyline", Vector3(-37, 0.5, 1), Vector3(-53, 59, -102), "skyline from the central strip"],
		["vice_rooftop_skyline", Vector3(-64, 16, -33), Vector3(-137, 51, -42), "above the casino roof"],
		["vice_vehicle_approach", Vector3(-163, 2.5, 1), Vector3(-103, 8, -2), "hover car chase camera approaching the strip"],
		["vice_cable_street", Vector3.ZERO, Vector3.ZERO, "Cable Steps from the south footpath"],
		["vice_cable_view", Vector3.ZERO, Vector3.ZERO, "the Golden Orbit view from Cable Steps"],
		["vice_listening_bar", Vector3.ZERO, Vector3.ZERO, "404 Listening Bar"],
		["vice_orbit_exit", Vector3.ZERO, Vector3.ZERO, "Orbit Street / Golden Orbit"],
		["vice_harbour_exit", Vector3.ZERO, Vector3.ZERO, "Harbour Gate / Afterlife"],
		["vice_orbit_platform", Vector3.ZERO, Vector3.ZERO, "Orbit Street boarding platform"],
		["vice_harbour_platform", Vector3.ZERO, Vector3.ZERO, "Harbour Gate boarding platform"],
		["vice_lantern_aerial", Vector3.ZERO, Vector3.ZERO, "Lantern Row roofs and narrow lane"],
		["vice_lantern_threshold", Vector3.ZERO, Vector3.ZERO, "Lantern Row from the street"],
		["vice_lantern_side", Vector3.ZERO, Vector3.ZERO, "the Lantern Row side entrance"],
		["vice_lantern_lane", Vector3.ZERO, Vector3.ZERO, "on foot inside Lantern Row"],
		["vice_afterlife_plant", Vector3.ZERO, Vector3.ZERO, "Afterlife roof service deck"],
		["vice_outfall", Vector3.ZERO, Vector3.ZERO, "the outfall flood portal"],
		["vice_sewer_orbit", Vector3.ZERO, Vector3.ZERO, "Orbit flood return chamber"],
		["vice_sewer_harbour", Vector3.ZERO, Vector3.ZERO, "Harbour pump chamber"],
		["vice_bench", Vector3(131, 0.29, -20.5), Vector3(135, 1.6, -24), "repair counter"],
		["vice_hosts_view", Vector3.ZERO, Vector3.ZERO, "night workers at the hotel"],
		["vice_suites", Vector3.ZERO, Vector3.ZERO, "Orbit Suites from the crossing"],
		["vice_express", Vector3(-19, 8.23, -184), Vector3(8, 10, -192), "East Loop express doors"],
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
var perf := false
var samples: Array[float] = []
var prepared := ""
var car_view := false
var selected: PackedStringArray

func _initialize() -> void:
	# A fixed viewport lets matched captures and timed passes use the same render size.
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		path = args[0]
	perf = "perf" in args
	selected = OS.get_environment("VIEWS").split(",", false)
	if perf and selected.is_empty():
		selected = PackedStringArray(["vice_strip", "vice_overview", "vice_market", "vice_platform"])
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(delta: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if maps.is_empty():
		maps = SHOTS.keys()
		if OS.get_environment("ONLY") != "":
			maps = maps.filter(func(m): return str(m) in OS.get_environment("ONLY").split(","))
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	if frame < 2:
		return false
	if frame == 2:
		_build(maps[map_index])
		return false
	if wait > 0:
		wait -= 1
		return false
	var views: Array = SHOTS[maps[map_index]]
	if not selected.is_empty():
		views = views.filter(func(camera_view): return camera_view[0] in selected)
	if views.is_empty():
		return _next_map()
	var view: Array = views[shot]
	var pose: Array = game.arena_root.get_meta(view[0], [view[1], view[2]])
	if view[0] == "vice_express":
		game.arena_root.get_node("ViceLife").t = 13.0
	if view[0] == "vice_vehicle_approach" and game.riding.active():
		if not car_view:
			var car = game.riding.manager.all().filter(func(vehicle): return vehicle.kind == "car")[0]
			car.global_position = Vector3(-161, 0.8, 0)
			car.rotation.y = -PI * 0.5
			game.riding.manager.occupy(car.vid, 0, game.mp.me())
			game.riding._board(car, 0)
			game.camera.rotation = Vector3(-0.20, 0, 0)
			car_view = true
			wait = 24
			return false
	else:
		if car_view:
			game.riding.leave_now()
			car_view = false
		game.player.global_position = pose[0]
		game.player.velocity = Vector3.ZERO
		game.camera.look_at(pose[1], Vector3.UP)
	game.health = 100.0
	if not perf and prepared != view[0]:
		prepared = view[0]
		return false
	if perf:
		if frame % 3 != 0 and samples.is_empty():
			return false
		samples.append(delta * 1000.0)
		if samples.size() < 150:
			return false
		var mean := 0.0
		for ms in samples:
			mean += ms / samples.size()
		samples.sort()
		print("PERF %s %.1f fps, p95 %.1f ms, %d draws" % [
			view[0], 1000.0 / mean, samples[142], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		samples.clear()
	elif frame % 3 != 0:
		return false
	if not perf:
		var image: Image = root.get_viewport().get_texture().get_image()
		image.save_png("%s/%s.png" % [path, view[0]])
		print("SHOT %s — %s" % [view[0], view[3]])
	shot += 1
	if shot >= views.size():
		return _next_map()
	wait = 25 if perf else 6
	return false

func _next_map() -> bool:
	shot = 0
	map_index += 1
	if map_index >= maps.size():
		quit(0)
		return true
	_build(maps[map_index])
	return false

func _build(index: int) -> void:
	game.arena_choice = index
	game.mp.bot_count = 0
	if index == MapCatalog.VICE_DISTRICT and not perf:
		game.mp.vehicles_on = true
	game.game_state = "title"
	game._build_arena()
	# The menu is the front end, not the map: step out of it before the camera moves.
	if perf:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	game.game_state = "playing"
	if is_instance_valid(game.screen):
		game.screen.visible = false
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false
	wait = 30
