extends Node3D
# A real two-station railway: the carriage stops, opens its doors, waits, closes them and
# runs to the other station. The carriage is an AnimatableBody3D on layer 3, so the player's
# CharacterBody3D rides it through the existing platform_floor_layers path.

const STATIONS := [-150.0, 150.0]
const SPEED := 14.0
const WAIT := 6.0

var world
var carriage: AnimatableBody3D
var doors: Array = []
var state := "wait"
var timer := WAIT
var dir := 1
var x := STATIONS[0]
var door_open := 1.0

func setup(owner_world) -> void:
	world = owner_world
	_track()
	for station in STATIONS:
		_station(station)
	_carriage()

func _track() -> void:
	for z in [-2.0, 2.0]:
		world._box(Vector3(0, world.RAIL_Y - 0.3, world.RAIL_Z + z), Vector3(300.0, 0.2, 0.25), world.metal)
	for x in range(-150, 151, 4):
		world._box(Vector3(float(x), world.RAIL_Y - 0.45, world.RAIL_Z), Vector3(0.5, 0.2, 5.0), world.dark)

func _station(x: float) -> void:
	# Platform, roof, sign and a lift tower from the street.
	world._box(Vector3(x, world.RAIL_Y + 0.1, world.RAIL_Z), Vector3(20.0, 0.4, 8.0), world.walk)
	world._box(Vector3(x, world.RAIL_Y + 3.4, world.RAIL_Z), Vector3(20.0, 0.3, 8.0), world.dark)
	for side in [-1.0, 1.0]:
		world._box(Vector3(x + side * 10.0, world.RAIL_Y + 1.8, world.RAIL_Z), Vector3(0.3, 3.4, 8.0), world.metal)
	world._box(Vector3(x, world.RAIL_Y + 2.4, world.RAIL_Z - 4.0), Vector3(8.0, 1.2, 0.3), world.neon_a)
	var label := Label3D.new()
	label.text = "STATION %s" % ("A" if x < 0.0 else "B")
	label.font_size = 72
	label.pixel_size = 0.012
	label.modulate = world.neon_a.albedo_color
	label.position = Vector3(x, world.RAIL_Y + 3.0, world.RAIL_Z - 4.2)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	# The lift tower: a shell with a door facing the platform.
	var half := 5.0
	world._wall_z(world.RAIL_Z - half, x - half, x + half, world.HOME_Y, world.RAIL_Y, world.wall_b)
	world._wall_z(world.RAIL_Z + half, x - half, x + half, world.HOME_Y, world.RAIL_Y, world.wall_b)
	world._wall_x(x - half, world.RAIL_Z - half, world.RAIL_Z + half, world.HOME_Y, world.RAIL_Y, world.wall_b)
	world._wall_x(x + half, world.RAIL_Z - half, world.RAIL_Z + half, world.HOME_Y, world.RAIL_Y, world.wall_b, world.RAIL_Z)
	world.add_lift(Vector3(x, world.HOME_Y - 0.4, world.RAIL_Z), world.RAIL_Y, Vector3(4.0, 0.8, 4.0), world.metal)

func _carriage() -> void:
	carriage = AnimatableBody3D.new()
	carriage.collision_layer = 3
	carriage.collision_mask = 0
	carriage.position = Vector3(x, world.RAIL_Y, world.RAIL_Z)
	add_child(carriage)
	# Floor, roof, side walls with two door gaps each, and the undercarriage.
	_part(Vector3(0, 0, 0), Vector3(18.0, 0.4, 4.0), world.metal)
	_part(Vector3(0, 3.4, 0), Vector3(18.0, 0.3, 4.0), world.dark)
	_part(Vector3(0, -0.4, 0), Vector3(17.0, 0.5, 3.0), world.dark)
	for side in [-1.0, 1.0]:
		for span in [[-9.0, -6.0], [-2.0, 2.0], [6.0, 9.0]]:
			var mid: float = (span[0] + span[1]) * 0.5
			_part(Vector3(mid, 1.7, side * 2.0), Vector3(span[1] - span[0], 3.0, 0.25), world.wall_b)
		# Windows above the doors.
		for k in 3:
			_part(Vector3(-6.0 + k * 6.0, 2.6, side * 2.02), Vector3(3.2, 0.9, 0.08), world.glass)
		# Two sliding doors.
		for gap in [-4.0, 4.0]:
			var door := Node3D.new()
			door.position = Vector3(gap, 1.5, side * 2.0)
			var mesh := MeshInstance3D.new()
			mesh.mesh = world.box_mesh(Vector3(3.8, 2.8, 0.18))
			mesh.material_override = world.neon_a
			door.add_child(mesh)
			carriage.add_child(door)
			doors.append({"node": door, "base": gap, "side": side})
	# End walls keep a passenger from walking out of the moving carriage.
	for end in [-1.0, 1.0]:
		_part(Vector3(end * 9.0, 1.7, 0.0), Vector3(0.25, 3.0, 4.0), world.wall_b)
	# Seats and handrails.
	for k in 4:
		_part(Vector3(-6.0 + k * 4.0, 0.7, -1.2), Vector3(2.4, 0.5, 0.8), world.wood)
		_part(Vector3(-6.0 + k * 4.0, 0.7, 1.2), Vector3(2.4, 0.5, 0.8), world.wood)
	_part(Vector3(0, 2.4, 0), Vector3(16.0, 0.12, 0.12), world.metal)

func _part(at: Vector3, size: Vector3, mat: Material) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = at
	carriage.add_child(col)
	var mesh := MeshInstance3D.new()
	mesh.mesh = world.box_mesh(size)
	mesh.material_override = mat
	mesh.position = at
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	carriage.add_child(mesh)

func _physics_process(delta: float) -> void:
	if state == "wait":
		timer -= delta
		door_open = move_toward(door_open, 1.0, delta * 2.5)
		if timer <= 0.0:
			state = "move"
	else:
		door_open = move_toward(door_open, 0.0, delta * 2.5)
		if door_open < 0.02:
			x += dir * SPEED * delta
			if x >= STATIONS[1]:
				x = STATIONS[1]
				dir = -1
				state = "wait"
				timer = WAIT
			elif x <= STATIONS[0]:
				x = STATIONS[0]
				dir = 1
				state = "wait"
				timer = WAIT
	carriage.position.x = x
	for door in doors:
		door.node.position.x = door.base + door.side * 0.0 + (2.0 if door.base > 0.0 else -2.0) * door_open
