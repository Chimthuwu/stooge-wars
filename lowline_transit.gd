extends RefCounted
# The cellar opens onto a covered platform below the street. The shuttle never crosses a road.
const Builder := preload("res://arena_builder.gd")
const Transit := preload("res://transit.gd")
const Fitout := preload("res://rail/fitout.gd")

static func build(site, crowd) -> void:
	var concrete := Builder.create_material(Color(0.2, 0.22, 0.24), 0.1, 0.8)
	var steel := Builder.create_material(Color(0.4, 0.43, 0.46), 0.6, 0.4)
	var glow := Builder.create_material(Color(0.4, 0.9, 1.0), 0.0, 0.4, Color(0.4, 0.9, 1.0), 1.5)
	var box := func(label: String, pos: Vector3, size: Vector3, mat: Material) -> void:
		Builder.add_box(site.root, label, pos, size, mat)
	# Stair lands at the edge of the platform; the cellar's existing floor is its upper landing.
	Builder.add_stairs(site.root, "TransitStairs", Vector3(32, -6, -97), Vector3(19, -4, -97), 3.6, concrete)
	site.stairs.append({"entry": Vector3(32, -6, -97), "landing": Vector3(19, -4, -97)})
	box.call("Platform", Vector3(72, -6.5, -95), Vector3(80, 1, 10), concrete)
	box.call("TrackBed", Vector3(72, -7.5, -103), Vector3(100, 1, 6), concrete)
	box.call("TunnelNorth", Vector3(72, -4, -106.5), Vector3(100, 6, 1), concrete)
	box.call("PlatformSouth", Vector3(72, -4, -89.5), Vector3(80, 6, 1), concrete)
	for x in [22.0, 122.0]:
		box.call("TunnelEnd", Vector3(x, -4, -103), Vector3(1, 6, 6), concrete)
	for x in [50.0, 100.0]:
		var sign := Label3D.new()
		sign.text = "LOWLINE  •  " + ("CANTEEN" if x < 75 else "EAST")
		sign.position = Vector3(x, -2.0, -90.1)
		sign.pixel_size = 0.012
		sign.modulate = Color(0.4, 0.9, 1.0)
		site.root.add_child(sign)
		Builder.add_arena_fill(site.root, Vector3(x, -2, -96), Color(0.5, 0.8, 1), 15.0)
	var train := Transit.new()
	train.name = "LowlineMetro"
	train.stops = [50.0, 100.0]
	train.floor_y = -6.0
	train.z = -103.0
	train.crowd = crowd
	site.root.add_child(train)
	train.build(steel, concrete, glow)
	crowd.transit = train
	# An old suburban carriage: grab straps, worn paint, adverts, seats you can sit in, and the sound of a train.
	Fitout.attach(train, null, {"line": "LOWLINE", "ends": ["CANTEEN", "EAST"], "accent": Color("d98a2b"), "wear": 0.7,
		"ads": [["TYRES • BATTERIES", Color("ffdc3a")], ["CANAL BREW", Color("e8453c")]]})
	site.node("transit_stair_top", Vector3(19, -3.8, -97))
	site.node("transit_stair_bottom", Vector3(32, -5.8, -97))
	site.node("transit_west", Vector3(50, -5.8, -97))
	site.node("transit_east", Vector3(100, -5.8, -97))
	site.chain(["cellar", "transit_stair_top", "transit_stair_bottom", "transit_west", "transit_east"])
