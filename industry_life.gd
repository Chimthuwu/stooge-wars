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
		_quarters(root, crowd, rng)
		_quarry_service(root, crowd, rng)
		_station(root, Vector3(45, 0, -122), "WORKSHOP / TOOL ISSUE", metal, light)
		crowd.add("work", Life._look(rng, false, false), Vector3(45, 0, -120), PI)
		crowd.add("walk", Life._look(rng, true, false), Vector3(24, 0, -115), 0.0, {"b": Vector3(65, 0, -115), "speed": 1.1})
		crowd.add("work", Life._look(rng, true, false), Vector3(79, 6, -120), PI)
		crowd.add("idle", Life._look(rng, false, false), Vector3(28, 6, -99), 0.0)
	else:
		_dockside(root, crowd, rng)
		_pump_facilities(root, crowd, rng)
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

# Both rooms occupy the workshop mezzanines, clear of the stairs and haul lane.
static func _quarters(root: Node3D, crowd, rng: RandomNumberGenerator) -> void:
	var wood = Builder.create_material(Color(0.36, 0.25, 0.16))
	var linen = Builder.create_material(Color(0.52, 0.57, 0.49))
	var steel = Builder.create_material(Color(0.22, 0.27, 0.28))
	for x in [48.0, 57.0, 66.0, 75.0]:
		_furniture(root, "BunkFrame", Vector3(x, 6.4, -121.5), Vector3(2.4, 0.8, 3.0), steel)
		Builder.add_detail(root, "Mattress", Vector3(x, 6.88, -121.5), Vector3(2.2, 0.18, 2.8), linen)
		Builder.add_detail(root, "Pillow", Vector3(x, 7.02, -122.45), Vector3(1.0, 0.12, 0.5), wood)
		_furniture(root, "Locker", Vector3(x + 2.0, 7.0, -122.6), Vector3(0.8, 2.0, 0.7), steel)
	for x in [37.0, 46.0, 55.0]:
		_furniture(root, "CanteenTable", Vector3(x, 6.7, -99.0), Vector3(3.4, 1.4, 1.3), wood)
		Builder.add_detail(root, "Bench", Vector3(x, 6.35, -100.5), Vector3(3.0, 0.7, 0.5), steel)
		Builder.add_detail(root, "Bench", Vector3(x, 6.35, -97.5), Vector3(3.0, 0.7, 0.5), steel)
	_sign(root, "WORKERS' QUARTERS", Vector3(60, 9.0, -123.25))
	_sign(root, "CANTEEN / HOT MEALS", Vector3(45, 9.0, -95.3))
	crowd.add("idle", Life._look(rng, false, false), Vector3(50, 6, -120), 0.0)
	crowd.add("idle", Life._look(rng, true, false), Vector3(42, 6, -101.2), 0.0)

# A small dockside dining room stands off the lower crossing and away from the pumps.
# The south wall has a 4 m entrance at floor level, with no threshold.
static func _dockside(root: Node3D, crowd, rng: RandomNumberGenerator) -> void:
	var wall = Builder.create_material(Color(0.28, 0.33, 0.34))
	var wood = Builder.create_material(Color(0.39, 0.25, 0.15))
	var warm = Builder.create_material(Color(1.0, 0.65, 0.32), 0.0, 0.5, Color(1.0, 0.45, 0.15), 1.2)
	_furniture(root, "DockRestaurantBack", Vector3(-65, -7.5, -116), Vector3(20, 5, 0.5), wall)
	_furniture(root, "DockRestaurantWest", Vector3(-75, -7.5, -109), Vector3(0.5, 5, 14), wall)
	_furniture(root, "DockRestaurantEast", Vector3(-55, -7.5, -109), Vector3(0.5, 5, 14), wall)
	for x in [-71.0, -59.0]:
		_furniture(root, "DockRestaurantFront", Vector3(x, -7.5, -102), Vector3(8, 5, 0.5), wall)
	_furniture(root, "DockRestaurantRoof", Vector3(-65, -5.2, -109), Vector3(20, 0.4, 14), wall)
	_furniture(root, "ServingCounter", Vector3(-65, -9.4, -114), Vector3(8, 1.2, 1.2), wood)
	for x in [-71.0, -59.0]:
		_furniture(root, "DiningTable", Vector3(x, -9.3, -108), Vector3(3, 1.4, 2), wood)
		Builder.add_detail(root, "DiningBench", Vector3(x, -9.65, -110), Vector3(3, 0.7, 0.6), wall)
	Builder.add_detail(root, "RestaurantLamp", Vector3(-65, -5.5, -109), Vector3(3, 0.15, 0.6), warm)
	_sign(root, "LOCKSIDE GALLEY", Vector3(-65, -6.0, -101.7))
	crowd.add("work", Life._look(rng, false, false), Vector3(-65, -10, -112.5), PI)
	crowd.add("idle", Life._look(rng, true, false), Vector3(-71, -10, -105.5), 0.0)
	# Maintenance bench stays to the side of the east pump's through doorway.
	_furniture(root, "MaintenanceBench", Vector3(97, -9.4, 11.5), Vector3(5, 1.2, 1.2), wood)
	_sign(root, "MAINTENANCE / SPARES", Vector3(97, -6.7, 14.0))
	for x in [95.0, 97.0, 99.0]:
		Builder.add_detail(root, "SpareParts", Vector3(x, -8.7, 11.5), Vector3(0.7, 0.3, 0.6), wall)

# The two rock motor pools already have entrances and stairs. Fit service bays
# against the south wall, leaving the vehicle exits and parking bays unobstructed.
static func _quarry_service(root: Node3D, crowd, rng: RandomNumberGenerator) -> void:
	var steel = Builder.create_material(Color(0.26, 0.31, 0.30))
	var wood = Builder.create_material(Color(0.40, 0.29, 0.18))
	var lamp = Builder.create_material(Color(1.0, 0.7, 0.35), 0.0, 0.5, Color(1.0, 0.5, 0.2), 1.5)
	for side in [-1.0, 1.0]:
		var area := Node3D.new()
		area.name = "UndergroundServiceBay"
		area.rotation.y = PI if side < 0 else 0.0
		root.add_child(area)
		_furniture(area, "RepairBench", Vector3(-135, 0.6, -95.2), Vector3(6, 1.2, 1.4), wood)
		_furniture(area, "PartsCabinet", Vector3(-131.4, 1.2, -97), Vector3(1.0, 2.4, 3), steel)
		Builder.add_detail(area, "TaskLight", Vector3(-135, 4.5, -95), Vector3(3, 0.15, 0.4), lamp)
		_sign(area, "UNDERGROUND / REPAIR BAY", Vector3(-135, 3.3, -94.5))
		crowd.add("work", Life._look(rng, side > 0, false), Vector3(-135 * side, 0, -97 * side), 0.0)

# The pump halls sit below the banks. Their side walls have room for a shift
# room and a control shop while the central north/south doorways remain clear.
static func _pump_facilities(root: Node3D, crowd, rng: RandomNumberGenerator) -> void:
	var steel = Builder.create_material(Color(0.24, 0.30, 0.32))
	var wood = Builder.create_material(Color(0.40, 0.29, 0.19))
	var linen = Builder.create_material(Color(0.47, 0.53, 0.49))
	var warm = Builder.create_material(Color(1.0, 0.68, 0.35), 0.0, 0.5, Color(1.0, 0.48, 0.2), 1.3)
	# West hall: sleeping and a shift table along the western wall.
	for z in [-10.0, -5.0, 5.0, 10.0]:
		_furniture(root, "ShiftBunk", Vector3(-100, -9.6, z), Vector3(2.5, 0.8, 3.4), steel)
		Builder.add_detail(root, "BunkMattress", Vector3(-100, -9.12, z), Vector3(2.3, 0.18, 3.1), linen)
	_furniture(root, "ShiftTable", Vector3(-94, -9.35, 10), Vector3(3, 1.3, 1.5), wood)
	_sign(root, "PUMP CREW / SHIFT ROOM", Vector3(-98, -5.5, 13.9))
	crowd.add("idle", Life._look(rng, false, false), Vector3(-96, -10, 6), 0.0)
	# East hall: instruments and stores on the east side, clear of its doors.
	for z in [-10.0, -5.0, 5.0]:
		_furniture(root, "PumpStores", Vector3(100, -9.0, z), Vector3(1.5, 2.0, 3.0), steel)
	_furniture(root, "InstrumentBench", Vector3(96, -9.4, -11.5), Vector3(5, 1.2, 1.2), wood)
	Builder.add_detail(root, "InstrumentLamp", Vector3(96, -6.0, -12), Vector3(3, 0.15, 0.4), warm)
	_sign(root, "PUMP CONTROL / INSTRUMENTS", Vector3(96, -5.2, -14.0))
	crowd.add("work", Life._look(rng, true, false), Vector3(96, -10, -9.5), PI)

static func _furniture(root: Node3D, title: String, at: Vector3, size: Vector3, mat: StandardMaterial3D) -> void:
	Builder.add_box(root, title, at, size, mat)

static func _sign(root: Node3D, title: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = title
	label.font_size = 48
	label.pixel_size = 0.01
	label.position = at
	root.add_child(label)
