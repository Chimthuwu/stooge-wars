extends SceneTree
# Pictures of every Arena Match map, in a real window:
#   godot --path . --script res://tools/arena_shot.gd
# Frames go to %APPDATA%/Godot/app_userdata/Stooge Wars/arenashots/.
#
# Diagnostic, not a test: nothing here passes or fails. It is how the maps are looked at.

const SHOTS := {
	MapCatalog.KICKFLIP_DISTRICT: [
		["kf_overview", Vector3(-150, 70, 150), Vector3(0, 0, 0), "overview"],
		["kf_park", Vector3(-128, 9, -30), Vector3(-90, -2, -72), "skate park"],
		["kf_bowl", Vector3(-112, 0.0, -74), Vector3(-84, 0, -68), "in the bowl"],
		["kf_canal", Vector3(-104, -3.4, 6), Vector3(0, -4, 0), "canal bed"],
		["kf_strip", Vector3(-3, 1.8, -96), Vector3(2, 3, 0), "the strip"],
		["kf_shop", Vector3(12.6, 2.0, -92), Vector3(22, 1.4, -78), "inside a shop"],
		["kf_roofs", Vector3(-14, 7, -90), Vector3(10, 5, 0), "rooftops"],
		["kf_garage", Vector3(20, 11, -20), Vector3(75, 7, -70), "multistorey"],
		["kf_garage_roof", Vector3(116, 19, -40), Vector3(40, 15, -72), "top deck"],
		["kf_warehouse", Vector3(-31, 6, 96), Vector3(-104, 2, 48), "warehouse park"],
		["kf_halfpipe", Vector3(-97, 7, 62), Vector3(-118, 0, 40), "indoor half pipe"],
		["kf_plaza", Vector3(31, 7, 30), Vector3(62, 1, 72), "plaza"],
		["kf_hall", Vector3(94, 6, 92), Vector3(110, 2, 44), "music hall"],
		["kf_road", Vector3(-110, 2, 118), Vector3(20, 8, 105), "south straight"],
	],
	MapCatalog.NEON_SHORES: [
		["marina",Vector3(120, 22, 236),Vector3(30, 4, 100),"marina"],
		["air",Vector3(-190, 90, 250),Vector3(30, 0, -20),"from the sea"],
		["boulevard",Vector3(-60, 2.2, 108),Vector3(60, 6, 92),"coastal boulevard"],
		["flamingo",Vector3(-90, 2.2, 3),Vector3(20, 9, -12),"Flamingo Way"],
		["hotels",Vector3(-40, 14, 8),Vector3(-20, 16, -70),"hotel district"],
		["lobby",Vector3(-91, 0.3, -24),Vector3(-91, 1.5, -72),"lobby"],
		["terrace",Vector3(-72, 9, -22),Vector3(-30, 5, -46),"terraces"],
		["lane",Vector3(-116, 3.5, 51),Vector3(-20, 2, 51),"restaurant lane"],
		["diner",Vector3(-106, 2.6, 34),Vector3(-111, 1.2, 18),"diner"],
		["club",Vector3(-163, 5, 74),Vector3(-182, 3, 20),"club"],
		["club_front",Vector3(-150, 3, 106),Vector3(-178, 6, 80),"club front"],
		["aquarium",Vector3(30, 2, 52),Vector3(80, 3, 52),"tunnel"],
		["great_tank",Vector3(96, 4, 66),Vector3(40, 3, 18),"exhibition hall"],
		["aquarium_front",Vector3(100, 5, 116),Vector3(56, 6, 86),"aquarium front"],
		["park",Vector3(204, 9, 80),Vector3(165, 0, 40),"pool park"],
		["beach",Vector3(-205, 4, 128),Vector3(-130, 0, 160),"beach"],
		["ferry",Vector3(-150, 8, 200),Vector3(-84, 2, 160),"ferry"],
		["quarantine",Vector3(-140, 8, -8),Vector3(-195, 2, -62),"quarantine"],
		["garage",Vector3(130, 16, -6),Vector3(178, 9, -60),"multistorey"],
		["coast",Vector3(-231, 2.2, 90),Vector3(-190, 8, -60),"west straight"],
	],
	MapCatalog.FOGBOUND: [
		["arrival",Vector3(25,1.9,88),Vector3(29,6,115),"last ferry"],
		["motel",Vector3(-71,1.7,48.5),Vector3(-14,2,48.5),"motel passage"],
		["signal",Vector3(39,2,72),Vector3(15,7,48),"signal room"],
		["lake",Vector3(-5, 2.4, 80),Vector3(-46, 5, 58),"lake"],
		["arcade",Vector3(7,1.75,1),Vector3(-16,4,-22),"arcade"],
		["street",Vector3(-65,1.7,2),Vector3(0,2,0),"street"],
		["inside",Vector3(-10,1.7,-29),Vector3(-26,2,-51),"inside"],
		["tank",Vector3(-83,1.75,-2),Vector3(-83,26,-50),"tank face"],
		["pitch",Vector3(-76,10.05,41),Vector3(-35,8,41),"motel roof"],
		["tower",Vector3(-50, 3, 9),Vector3(-78, 18, -46),"tower"],
		["ferry",Vector3(43, 4, 80),Vector3(69, 7, 45),"ferry"],
	],
	MapCatalog.DECK16: [["deck_overview",Vector3(0,12,20),Vector3(6,14,0),"central deck"]],
	MapCatalog.ORBITAL_SIEGE: [
		["relay",Vector3(-13,4,38),Vector3(0,16,0),"iris"],
		["orbital_spawn",Vector3(0,0.2,40),Vector3(0,12,0),"observatory spawn"],
		["gallery",Vector3(0,8,-38),Vector3(0,18,0),"upper deck"],
		["freight",Vector3(-32,2,-19),Vector3(-24,5,-35),"freight"],
		["station",Vector3(59,65,78),Vector3.ZERO,"overview"]],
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
		["quarry_workshop", Vector3(28, 2.4, -110), Vector3(68, 5.2, -110), "inside the workshop hall"],
		["quarry_plant_inside", Vector3(119, 2.2, 12.5), Vector3(128, 4.0, -2), "inside the crusher plant"],
		["quarry_plant", Vector3(92, 10, -46), Vector3(127, 8, 0), "the crusher plant from the rim"],
		["quarry_bridge", Vector3(0, 2.4, 98), Vector3(0, 2.2, 34), "vehicle approach along the pit bridge"],
		["quarry_loadout", Vector3(-92, 2.4, 110), Vector3(-42, 3.8, 110), "under the silo loadout"],
		["quarry_kilns", Vector3(158, 3.5, -146), Vector3(232, 26, -62), "the kiln stacks beyond the north-east rim"],
	],
	MapCatalog.DUSTBOWL: [
		["port_folk", Vector3(62, 1.2, -72), Vector3(63, 0.6, -95), "the port folk"],
		["port_folk_near", Vector3(55, 0.4, -90), Vector3(50, 0.2, -97), "traders and scrappers"],
		["dustbowl_overview", Vector3(-170, 52, 165), Vector3(0, 2, -10), "the divide from the south-west"],
		["dustbowl_town_day", Vector3(-115, 1.8, 88), Vector3(-135, 2.4, 62), "a town cluster in daylight"],
		["dustbowl_town_night", Vector3(-115, 1.8, 88), Vector3(-135, 2.4, 62), "the same cluster at night"],
		["dustbowl_cantina_out", Vector3.ZERO, Vector3.ZERO, "a cantina from the street"],
		["dustbowl_cantina_night", Vector3.ZERO, Vector3.ZERO, "the cantina porch at night"],
		["dustbowl_cantina_in", Vector3.ZERO, Vector3.ZERO, "inside a cantina"],
		["dustbowl_town_second", Vector3(-90, 1.8, 128), Vector3(-70, 2.4, 110), "the south-west settlement pocket"],
		["dustbowl_vehicle_approach", Vector3(-188, 1.9, 26), Vector3(-140, 2.2, 62), "driving in toward the settlement"],
		["dustbowl_dam", Vector3(26, 1.9, 44), Vector3(-6, 2.4, 0), "the broken dam and its breach"],
		["dustbowl_dam_jump", Vector3(28, 4.9, 0), Vector3(-30, 3.4, 0), "vehicle approach along the dam crest"],
		["dustbowl_arch", Vector3(46, 1.8, -148), Vector3(0, 12, -172), "the natural arch over the north gorge"],
		["dustbowl_river", Vector3(0, 1.8, 138), Vector3(2, -2.5, 95), "the dry riverbed and the buried head"],
		["dustbowl_mesa", Vector3(150, 1.8, -150), Vector3(60, 14, -160), "the mesa road at the top of the ramp"],
	],
	MapCatalog.LOWLINE: [
		["lowline_overview", Vector3(-150, 60, 150), Vector3(0, 0, 0), "the district from the south-west"],
		["lowline_street_south", Vector3(-30, 1.7, 112), Vector3(-72, 7, 82), "beneath the south tenements"],
		["lowline_street_west", Vector3(-92, 1.7, 53), Vector3(-118, 8, 36), "the west lane"],
		["lowline_viaduct_under", Vector3(-100, 1.7, -48), Vector3(-40, 4, -62), "under the viaduct"],
		["lowline_viaduct_deck", Vector3(-106, 11.8, -55), Vector3(0, 11, -58), "driving the viaduct"],
		["lowline_viaduct_ramp", Vector3(-154, 2.4, -50), Vector3(-110, 9, -58), "the west ramp"],
		["lowline_bridges", Vector3(-86, 16, 58), Vector3(20, 14, 62), "across the rooftop bridges"],
		["lowline_stairs", Vector3(-52, 2.2, 100), Vector3(-72, 7, 89), "the switchback stairs"],
		["lowline_roofs_north", Vector3(40, 26, -40), Vector3(-10, 15, -92), "the north roofs from above"],
		["lowline_corridor", Vector3(-119, 1.7, 9.2), Vector3(-119, 1.6, -20), "a block corridor"],
		["lowline_kitchen", Vector3(-113.5, 2.3, 8.3), Vector3(-104, 0.8, 1), "a room off the corridor"],
		["lowline_bus_stop", Vector3(-156, 2.2, 52), Vector3(-148, 1.8, 38), "a stop on the boulevard"],
		["lowline_depot_bays", Vector3(-34, 2.4, -44), Vector3(8, 1.8, -54), "buses in the depot"],
		["lowline_shop", Vector3(-124.5, 2.3, 8.3), Vector3(-134, 0.8, 1), "inside a ground floor"],
		["lowline_laundry", Vector3(83.5, 2.3, 57), Vector3(77, 0.9, 49), "inside a ground floor"],
		["lowline_market_cover", Vector3(-52, 1.7, 45), Vector3(-52, 3, 10), "down the covered market"],
		["lowline_vehicle_approach", Vector3(-158, 2.6, 112), Vector3(-150, 3.6, 40), "driving in along the boulevard"],
		["lowline_boulevard", Vector3(-158, 3, 100), Vector3(-158, 2, -60), "the boulevard, from the road"],
		["lowline_depot", Vector3(-70, 3, -48), Vector3(40, 3, -48), "through the bus depot"],
		["lowline_market", Vector3(-30, 4, 44), Vector3(-60, 2, 20), "the night market"],
		["lowline_market_lane", Vector3(-52, 1.75, 6), Vector3(-52, 2.3, 40), "on foot inside the market lane"],
		["lowline_market_cross", Vector3(-68, 1.7, 24.5), Vector3(-30, 2.2, 23.5), "the market cross lane"],
		["lowline_market_west", Vector3(-72, 1.7, 45), Vector3(-71.5, 2.0, 10), "the west market lane"],
		["lowline_eating", Vector3(-30.5, 1.8, 33), Vector3(-25, 1.2, 37), "a shop front in the market"],
		["lowline_flat", Vector3(-30, 6.8, 69.5), Vector3(-40, 5.2, 66), "a flat in the walk-up"],
		["lowline_stairwell", Vector3(-15, 6.9, 63.5), Vector3(-30, 7.0, 59), "the walk-up stair"],
		["lowline_roof_garden", Vector3(-13, 17, 87), Vector3(-34, 14.5, 68), "the roof garden"],
		["lowline_cannery", Vector3(-4, 1.8, 96), Vector3(-6, 3, 20), "Cannery Cut"],
		["lowline_canteen", Vector3(22, 1.65, -100), Vector3(-8, 1.1, -90), "inside the neighbourhood canteen"],
		["lowline_court", Vector3(30, 4, 36), Vector3(60, 2, 42), "the court"],
		["lowline_roof", Vector3(66, 22, -40), Vector3(80, 14, -13), "the radio roof"],
		["lowline_radio", Vector3(90, 16.5, 24), Vector3(79, 17.5, -15), "the radio mast and roof sign from the street"],
		["lowline_pool_yard", Vector3(-104, 2.3, 76), Vector3(-122, 2.2, 95), "the sheltered vehicle yard"],
		["lowline_watertower", Vector3(-96, 30, -52), Vector3(-119, 21, -90), "the water tower on the north-west roof"],
	],
	MapCatalog.BLACKWATER_LOCK: [
		["blackwater_overview", Vector3(-200, 70, 170), Vector3(0, -5, 0), "the lock from the south-west"],
		["blackwater_upper", Vector3(-150, 5, -65), Vector3(150, 3, -65), "along the crest crossing"],
		["blackwater_approach", Vector3(190, 2.4, 118), Vector3(190, 2.6, 25), "vehicle approach along the east bank"],
		["blackwater_chamber", Vector3(-110, -8, 65), Vector3(0, -8, 65), "the lower crossing"],
		["blackwater_gantry", Vector3(-140, 8, 0), Vector3(0, 6, 0), "the maintenance gantry"],
		["blackwater_pump", Vector3(-60, -6, 40), Vector3(-85, -6, 0), "a pump house"],
		["blackwater_pump_inside", Vector3(-82, -8.2, 13), Vector3(-100, -8.0, -3), "inside a pump house"],
		["blackwater_gate", Vector3(-56, -3.0, 104), Vector3(-12, -1, 146), "the south sluice gate mechanism"],
		["blackwater_bank_plant", Vector3(196, 3.2, -128), Vector3(220, 2.4, -150), "the bank substation and pumps"],
		["blackwater_wall", Vector3(118, -6.5, -70), Vector3(160, -6, -70), "the east chamber wall: tide line and drips"],
		["blackwater_gauge", Vector3(128, -6.5, 30), Vector3(160, -6, 30), "a draft gauge on the east wall"],
		["blackwater_channel", Vector3(0, 24, 125), Vector3(0, -10, -50), "down the channel from above"],
	],
	MapCatalog.VICE_DISTRICT: [
		["vice_station", Vector3(-40, 3, -150), Vector3(0, 9, -185), "the station"],
		["vice_platform", Vector3(-55, 9.5, -179), Vector3(20, 9, -188), "on the platform"],
		["vice_highway", Vector3(60, 4, 140), Vector3(0, 14, 186), "the south highway"],
		["vice_empty_roof", Vector3(-42, 25, 38), Vector3(38, 0, -15), "over the Afterlife roofs"],
		["vice_overview", Vector3(-200, 80, 170), Vector3(0, 0, 0), "the district from the south-west"],
		["vice_boulevard", Vector3(-180, 3, 130), Vector3(-180, 2, -60), "the neon boulevard"],
		["vice_strip", Vector3(-150, 3, 0), Vector3(0, 3, 0), "the casino strip"],
		["vice_drive", Vector3.ZERO, Vector3.ZERO, "high speed along the casino strip"],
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
		["vice_kaiju", Vector3(-104, 0.55, -4), Vector3(-135, 59, -38), "the Orbit eye from the strip"],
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
		["vice_train_skin", Vector3(-109,-15.8,-7.7), Vector3(-101,-14.4,-12), "M2 carriage"],
		["vice_underpass", Vector3(-87,-7.78,87), Vector3(-78,-5.6,78), "bypass paint"],
		["vice_passengers", Vector3.ZERO, Vector3.ZERO, "riders between stops"],
		["vice_tags", Vector3.ZERO, Vector3.ZERO, "running tunnel from inside M2"],
		["vice_coach", Vector3.ZERO, Vector3.ZERO, "aboard the moving Vice Metro"],
		["vice_express", Vector3(-19, 8.23, -184), Vector3(8, 10, -192), "East Loop express doors"],
		["vice_ruby_gate", Vector3(27,0.24,-12), Vector3(27,3.3,-37), "Ruby Row from the strip"],
		["vice_ruby_row", Vector3(26,0.24,-26), Vector3(30,2,-40), "Ruby Row"],
		["vice_ruby_bar", Vector3(26,0.27,-30), Vector3(36,1.7,-31.5), "cabaret"],
		["vice_ruby_back", Vector3(9,0.25,-29), Vector3(14,1.75,-35), "back lane"],
		["vice_kitten_floor", Vector3(60,0.24,-162), Vector3(60,1.6,-170), "Kitten crowd"],
		["vice_pit", Vector3(70,0.25,37), Vector3(74,1.75,52), "Afterlife crowd"],
		["vice_kitten", Vector3(64,0.25,-145), Vector3(60,3.6,-164), "Neon Kitten from the boulevard"],
		["vice_kitten_road", Vector3(66,0.25,-151), Vector3(106,10,-151), "east along station row"],
		["vice_court", Vector3(43,1,-17), Vector3(13,3,-55), "Club Vice forecourt"],
		["vice_club_vice", Vector3(30,0.3,-39), Vector3(30,4,-54), "Club Vice"],
		["vice_east_yard", Vector3(137,0.3,42), Vector3(110,3,21), "Afterlife east lane"],
		["vice_supper", Vector3(-69,0.24,61), Vector3(-81,2.02,59), "covered night market"],
		["vice_west_yard", Vector3(-56,0.3,61), Vector3(-98,3,46), "market back street"],
		["vice_east_air", Vector3(148,41,76), Vector3(119,0,35), "above east lane"],
		["vice_west_air", Vector3(-64,57,108), Vector3(-92,0,46), "above market back street"],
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
var previews := false
var samples: Array[float] = []
var prepared := ""
var car_view := false
var selected: PackedStringArray
const GROUND_VIEWS := ["dustbowl_town_day", "dustbowl_town_night", "dustbowl_town_second", "dustbowl_vehicle_approach",
	"dustbowl_dam", "dustbowl_arch", "dustbowl_river", "dustbowl_mesa"]

# The one view each map shows while it is only being browsed in the menu (PREVIEWS in
# map_catalog.gd). Captured with: godot --path . --script res://tools/arena_shot.gd -- previews
const PREVIEW_VIEWS := {
	MapCatalog.KICKFLIP_DISTRICT: "kf_park",
	MapCatalog.NEON_SHORES: "marina",
	MapCatalog.FOGBOUND: "arcade",
	MapCatalog.DECK16: "deck_overview",
	MapCatalog.ORBITAL_SIEGE: "relay",
	MapCatalog.BRIDGEWORKS: "bridgeworks_floor",
	MapCatalog.FOUNDRY: "foundry_core",
	MapCatalog.HELIX: "helix_chamber",
	MapCatalog.YARD: "yard_overview",
	MapCatalog.PSYCHOSIS_BASIN: "basin_wide",
	MapCatalog.QUARRY: "quarry_overview",
	MapCatalog.DUSTBOWL: "dustbowl_overview",
	MapCatalog.LOWLINE: "lowline_viaduct_under",
	MapCatalog.BLACKWATER_LOCK: "blackwater_overview",
	MapCatalog.VICE_DISTRICT: "vice_overview",
}

func _initialize() -> void:
	# A fixed viewport lets matched captures and timed passes use the same render size.
	var args := OS.get_cmdline_user_args()
	previews = "previews" in args
	if previews:
		# Menu map pictures go straight into the project so the menu can load them.
		path = "res://art/maps"
	elif not args.is_empty():
		path = args[0]
	perf = "perf" in args and not previews
	selected = OS.get_environment("VIEWS").split(",", false)
	if perf and selected.is_empty():
		selected = PackedStringArray(["vice_strip", "vice_lantern_lane", "vice_pit", "vice_metro",
			"vice_tunnel", "vice_street_skyline", "vice_drive"])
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
	if previews:
		views = views.filter(func(camera_view): return camera_view[0] == PREVIEW_VIEWS.get(maps[map_index], ""))
	elif not selected.is_empty():
		views = views.filter(func(camera_view): return camera_view[0] in selected)
	if views.is_empty():
		return _next_map()
	var view: Array = views[shot]
	if game.arena_choice == MapCatalog.FOGBOUND:
		game.mp.match_clock = 34.0 if view[0]=="arrival" else 12.0
	elif game.arena_choice == MapCatalog.KICKFLIP_DISTRICT:
		game.mp.match_clock = 8.5
	elif game.arena_choice == MapCatalog.NEON_SHORES:
		game.mp.match_clock = 7.0
	var pose: Array = game.arena_root.get_meta(view[0], [view[1], view[2]])
	if maps[map_index] == MapCatalog.DUSTBOWL and view[0] in GROUND_VIEWS and pose[0] != Vector3.ZERO:
		var dust = load("res://dustbowl_divide.gd")
		var gp: Vector3 = pose[0]
		pose = [Vector3(gp.x, dust.ground(gp.x, gp.z) + gp.y, gp.z), pose[1]]
	if maps[map_index] == MapCatalog.DUSTBOWL:
		var sky = game.arena_root.get_node_or_null("DustbowlSky")
		if sky != null:
			sky.frozen = true
			var want_clock := 700.0 if str(view[0]).ends_with("_night") else 60.0
			if absf(sky.clock - want_clock) > 1.0:
				sky.clock = want_clock
				sky.wait = 0.0
	if view[0] == "vice_market":
		var walk: Array = game.arena_root.get_meta("vice_market_walk", [])
		if walk.size() >= 2:
			var ma: Vector3 = walk[0]
			var mb: Vector3 = walk[1]
			var md := mb - ma
			md.y = 0.0
			if md.length() > 0.1:
				md = md.normalized()
				pose = [ma - md * 5.0 + Vector3.UP * 4.2, mb + Vector3.UP * 2.2]
	if view[0] in ["vice_passengers", "vice_tags"]:
		# Hold the match clock between stops for repeatable interior views.
		game.mp.match_clock = 17.0
		var car: Node3D = game.arena_root.get_node("Metro/Carriage")
		var side_view: bool = view[0] == "vice_tags"
		pose = [car.global_position+Vector3(-8,0.18,0),car.global_position+Vector3(5,1.61,0)]
		if side_view:
			pose = [car.global_position+Vector3(-1,0.18,0),car.global_position+Vector3(0,1.68,-3)]
		if prepared != view[0] and prepared != "tracking":
			prepared = "tracking"
			wait = 4
			return false
	if view[0] == "vice_coach":
		var coach: Node3D = game.arena_root.get_node("Metro/Carriage")
		pose = [coach.global_position+Vector3(-7,0.2,0),coach.global_position+Vector3(3,1.8,-1)]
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
	elif view[0] == "vice_drive":
		# High-speed driving: board a car at the west end of the strip and hold the road east.
		if not car_view:
			if not game.riding.active():
				print("PERF vice_drive skipped — this map has no vehicles")
				shot += 1
				wait = 5
				return false
			var cars: Array = game.riding.manager.all().filter(func(vehicle): return vehicle.kind == "car")
			if cars.is_empty():
				print("PERF vice_drive skipped — no car to drive")
				shot += 1
				wait = 5
				return false
			var drive_car: Node3D = cars[0]
			drive_car.global_position = Vector3(-161, 0.8, 0)
			drive_car.rotation.y = -PI * 0.5
			game.riding.manager.occupy(drive_car.vid, 0, game.mp.me())
			game.riding._board(drive_car, 0)
			game.camera.rotation = Vector3(-0.20, 0, 0)
			Input.action_press("move_forward")
			car_view = true
			wait = 90    # off the mark and up to speed before the frames are counted
			return false
	else:
		if car_view:
			Input.action_release("move_forward")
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
		print("PERF %s %.1f fps, p95 %.1f ms, p99 %.1f ms, worst %.1f ms, %d draws, %d prims, %d objs, %.0f MB mem, cpu %.1f ms, phys %.1f ms" % [
			view[0], 1000.0 / mean, samples[142], samples[148], samples[149],
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
		samples.clear()
	elif frame % 3 != 0:
		return false
	if not perf:
		var image: Image = root.get_viewport().get_texture().get_image()
		if previews:
			# One JPEG per map for the menu's map browser, small enough to ship in the repo.
			if image.get_width() > 1280:
				image.resize(1280, int(1280.0 * image.get_height() / image.get_width()), Image.INTERPOLATE_LANCZOS)
			var slug := MapCatalog.preview_of(maps[map_index]).get_file()
			image.save_jpg("%s/%s" % [path, slug], 0.86)
			print("PREVIEW %s" % slug)
		else:
			image.save_png("%s/%s.png" % [path, view[0]])
			print("SHOT %s — %s" % [view[0], view[3]])
	shot += 1
	if shot >= views.size():
		return _next_map()
	wait = 25 if perf else 6
	return false

func _next_map() -> bool:
	if car_view:
		Input.action_release("move_forward")
		car_view = false
	shot = 0
	map_index += 1
	if map_index >= maps.size():
		quit(0)
		return true
	_build(maps[map_index])
	return false

func _build(index: int) -> void:
	game.arena_choice = index
	game.viewmodel_container.visible = false
	game.mp.bot_count = 0
	if index == MapCatalog.VICE_DISTRICT:
		# Vehicles stay on for every pass, perf included: the driving view needs them and
		# the traffic is part of what the frame costs.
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
