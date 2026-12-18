extends RefCounted
# Life in the existing industrial buildings. Fixtures sit against walls, leaving the
# workshop haul lane and pump-house doorways open.
const Crowd = preload("res://civilians.gd")
const Life = preload("res://vice_life.gd")
const Builder = preload("res://arena_builder.gd")

static func build(root: Node3D, quarry: bool) -> void:
	var crowd = Crowd.new()
	crowd.name = "IndustryCivilians"
	root.add_child(crowd)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4701 if quarry else 4702
	var metal = Builder.create_material(Color(0.25, 0.29, 0.30), 0.5, 0.6)
	var light = Builder.create_material(Color(0.95, 0.65, 0.31), 0.0, 0.5, Color(1.0, 0.55, 0.2), 1.2)
	if quarry:
		_station(root, Vector3(45, 0, -122), "WORKSHOP / TOOL ISSUE", metal, light)
		crowd.add("work", Life._look(rng, false, false), Vector3(45, 0, -120), PI)
		crowd.add("walk", Life._look(rng, true, false), Vector3(24, 0, -115), 0.0, {"b": Vector3(65, 0, -115), "speed": 1.1})
		crowd.add("work", Life._look(rng, true, false), Vector3(76, 6, -120), PI)
		crowd.add("idle", Life._look(rng, false, false), Vector3(28, 6, -99), 0.0)
	else:
		for x in [-85.0, 85.0]:
			_station(root, Vector3(x + 12, -10, -12), "PUMP CONTROL / LOGBOOK", metal, light)
			crowd.add("work", Life._look(rng, x > 0, false), Vector3(x + 12, -10, -10), PI)
			crowd.add("walk", Life._look(rng, x < 0, false), Vector3(x - 10, -10, -10), 0.0, {"b": Vector3(x - 10, -10, 10), "speed": 0.9})
		crowd.add("walk", Life._look(rng, false, false), Vector3(-35, -10, 50), 0.0, {"b": Vector3(35, -10, 50), "speed": 1.2})

static func _station(root: Node3D, at: Vector3, title: String, metal: Material, light: Material) -> void:
	Builder.add_detail(root, "IndustryDesk", at + Vector3(0, 0.55, 0), Vector3(3, 1.1, 0.8), metal)
	Builder.add_detail(root, "IndustryPanel", at + Vector3(0, 1.8, -0.15), Vector3(3, 1, 0.2), metal)
	for i in 5:
		Builder.add_detail(root, "ControlLamp", at + Vector3(-1.0 + i * 0.5, 1.8, 0), Vector3(0.2, 0.15, 0.1), light)
	var sign := Label3D.new()
	sign.text = title
	sign.font_size = 40
	sign.pixel_size = 0.006
	sign.position = at + Vector3(0, 2.6, 0)
	root.add_child(sign)
