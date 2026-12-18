extends RefCounted

const Life = preload("res://vice_life.gd")

static func build(site, crowd: Node3D) -> void:
	var steel := Color(0.31, 0.32, 0.30)
	var rust := Color(0.49, 0.27, 0.15)
	var sand := Color(0.72, 0.58, 0.40)
	var glow := Color(1.0, 0.62, 0.25)
	# Painted landing circle leaves the apron and its vehicle routes unobstructed.
	for i in 24:
		var a := TAU * i / 24.0
		var p := Vector3(65 + cos(a) * 11, 0.04, -94 + sin(a) * 8)
		site.box("metal", p, Vector3(1.8, 0.04, 0.16), glow, false, -a)
	# A freighter on raised gear, with a clear walk beneath the hull.
	site.box("metal", Vector3(65, 3.8, -94), Vector3(12, 1.8, 6), steel, false)
	site.box("metal", Vector3(65, 4.6, -94), Vector3(5, 1.0, 4), sand, false)
	for x in [60.5, 69.5]:
		for z in [-96.0, -92.0]:
			site.box("metal", Vector3(x, 1.35, z), Vector3(0.35, 2.7, 0.35), steel, false)
	for z in [-96.0, -92.0]:
		site.geo.tube("metal", Vector3(59, 3.8, z), Vector3(57, 3.8, z), 0.8, rust, 8)
	# Workshop benches and market counters flank the apron, away from the conduit stairs.
	for z in [-100.0, -95.0, -90.0]:
		site.box("metal", Vector3(43, 0.55, z), Vector3(2, 1.1, 2.5), rust, true)
		site.box("metal", Vector3(43, 2.8, z), Vector3(3, 0.15, 3.5), sand, false)
	for z in [-100.0, -95.0, -90.0]:
		site.box("metal", Vector3(87, 0.5, z), Vector3(2, 1, 2.5), steel, true)
		site.box("lamp", Vector3(87, 1.15, z), Vector3(0.5, 0.3, 0.6), glow, false)
	for x in [62.0, 84.0]:
		site.light(Vector3(x, -2.2, -115), glow, 7.0)
	site.light(Vector3(65, 6, -94), glow, 16.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12873
	for p in [Vector3(44.5, 0, -95), Vector3(85.5, 0, -95), Vector3(73, -3.8, -114)]:
		crowd.add("work", Life._look(rng, false, false), p, 0.0)
	for entry in [["LANDING CONTROL", Vector3(65, 2.8, -103)], ["MARKET", Vector3(43, 3.2, -95)], ["WORKSHOP", Vector3(87, 2.2, -95)]]:
		var label := Label3D.new()
		label.text = entry[0]
		label.position = entry[1]
		label.font_size = 48
		label.pixel_size = 0.01
		site.root.add_child(label)
