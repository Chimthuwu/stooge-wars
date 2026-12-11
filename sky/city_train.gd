extends Node3D
# A passenger train on the world's railway: the carriage stops at a station, opens its doors,
# waits, closes them and runs to the other station. The carriage is an AnimatableBody3D on
# layer 3, so the player's CharacterBody3D rides it through platform_floor_layers.
#
# The world gives the line: {"y": carriage floor level, "z": track line, "stations": [x, x],
# "lift_top": height of the landing each station's lift climbs to}. In City to Moon this is
# Tower City's own railway, which already runs through slots cut in the towers on its row.
# The floor stands half a metre clear of the static rail beam: a passenger must stand on the
# carriage, never on the beam under it, or the carriage slides out from under them.

const SPEED := 14.0
const WAIT := 7.0
const LIFT_PERIOD := 14.0

var world
var line: Dictionary
var carriage: AnimatableBody3D
var doors: Array = []
var lifts: Array = []
var state := "wait"
var timer := WAIT
var dir := 1
var x := 0.0
var door_open := 1.0
var clock := 0.0

var steel: StandardMaterial3D
var shell: StandardMaterial3D
var seat: StandardMaterial3D
var pane: StandardMaterial3D
var door_glow: StandardMaterial3D
var sign_glow: StandardMaterial3D

func setup(owner_world, config: Dictionary) -> void:
	world = owner_world
	line = config
	steel = world.matte(Color(0.3, 0.31, 0.33))
	shell = world.matte(Color(0.16, 0.19, 0.21))
	seat = world.matte(Color(0.32, 0.22, 0.13))
	pane = world.glow(Color(0.16, 0.42, 0.55))
	door_glow = world.glow(Color(0.1, 0.95, 0.95))
	sign_glow = world.glow(Color(1.0, 0.75, 0.25))
	x = float(line.stations[0])
	for i in line.stations.size():
		_station(float(line.stations[i]), "STATION %s" % ["WEST", "EAST"][i])
	_carriage()

func _b(at: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	return world.block(world, at, size, mat, -1, 0.0, true)

# A platform on the south side of the track, a canopy, a sign, and a lift up to a landing at
# rooftop height (the city is up there; the line runs low through the towers).
func _station(sx: float, title: String) -> void:
	var y: float = line.y
	var z: float = line.z
	var deck := y + 0.2
	_b(Vector3(sx, deck - 0.5, z + 6.0), Vector3(22.0, 1.0, 8.0), world.dark)
	_b(Vector3(sx, deck + 3.6, z + 6.0), Vector3(22.0, 0.3, 8.0), shell)
	for side in [-1.0, 1.0]:
		_b(Vector3(sx + side * 11.0, deck + 1.8, z + 9.6), Vector3(0.4, 3.6, 0.4), steel)
	world.decoration(world, Vector3(sx, deck + 3.2, z + 9.9), world.box_mesh(Vector3(10.0, 0.6, 0.1)), sign_glow)
	var label := Label3D.new()
	label.text = title
	label.font_size = 72
	label.pixel_size = 0.012
	label.modulate = sign_glow.albedo_color
	label.position = Vector3(sx, deck + 4.6, z + 6.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	world.add_child(label)
	# The lift: a plate at the back of the platform, and a landing beside its top.
	var top: float = line.lift_top
	var shaft := Vector3(sx + 8.0, deck, z + 12.0)
	_b(Vector3(shaft.x, deck - 0.5, shaft.z), Vector3(5.0, 1.0, 5.0), world.dark)
	_b(Vector3(shaft.x + 2.8, (deck + top) * 0.5, shaft.z), Vector3(0.6, top - deck, 5.0), shell)
	_b(Vector3(shaft.x - 7.0, top - 0.5, shaft.z), Vector3(10.0, 1.0, 10.0), world.dark)
	var up := Label3D.new()
	up.text = "%s  •  LIFT DOWN" % title
	up.font_size = 64
	up.pixel_size = 0.012
	up.modulate = sign_glow.albedo_color
	up.position = Vector3(shaft.x - 7.0, top + 4.0, shaft.z)
	up.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	world.add_child(up)
	var lift := AnimatableBody3D.new()
	lift.collision_layer = 3
	lift.collision_mask = 0
	lift.position = shaft
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 0.6, 4.0)
	col.shape = box
	lift.add_child(col)
	var plate := MeshInstance3D.new()
	plate.mesh = world.box_mesh(box.size)
	plate.material_override = door_glow
	lift.add_child(plate)
	world.add_child(lift)
	lifts.append({"body": lift, "base": deck - 0.3, "top": top - 0.3})

func _carriage() -> void:
	carriage = AnimatableBody3D.new()
	carriage.collision_layer = 3
	carriage.collision_mask = 0
	carriage.position = Vector3(x, line.y, line.z)
	world.add_child(carriage)
	# Floor, roof, side walls with two door gaps each, and the undercarriage.
	_part(Vector3(0, 0, 0), Vector3(18.0, 0.4, 4.0), steel)
	_part(Vector3(0, 3.4, 0), Vector3(18.0, 0.3, 4.0), world.dark)
	_part(Vector3(0, -0.4, 0), Vector3(17.0, 0.5, 3.0), world.dark)
	for side in [-1.0, 1.0]:
		for span in [[-9.0, -6.0], [-2.0, 2.0], [6.0, 9.0]]:
			var mid: float = (span[0] + span[1]) * 0.5
			_part(Vector3(mid, 1.7, side * 2.0), Vector3(span[1] - span[0], 3.0, 0.25), shell)
		for k in 3:
			_part(Vector3(-6.0 + k * 6.0, 2.6, side * 2.02), Vector3(3.2, 0.9, 0.08), pane)
		for gap in [-4.0, 4.0]:
			var door := Node3D.new()
			door.position = Vector3(gap, 1.5, side * 2.0)
			var mesh := MeshInstance3D.new()
			mesh.mesh = world.box_mesh(Vector3(3.8, 2.8, 0.18))
			mesh.material_override = door_glow
			door.add_child(mesh)
			carriage.add_child(door)
			doors.append({"node": door, "base": gap, "side": side})
	# End walls keep a passenger from walking out of the moving carriage.
	for end in [-1.0, 1.0]:
		_part(Vector3(end * 9.0, 1.7, 0.0), Vector3(0.25, 3.0, 4.0), shell)
	# Seats and a handrail.
	for k in 4:
		_part(Vector3(-6.0 + k * 4.0, 0.7, -1.2), Vector3(2.4, 0.5, 0.8), seat)
		_part(Vector3(-6.0 + k * 4.0, 0.7, 1.2), Vector3(2.4, 0.5, 0.8), seat)
	_part(Vector3(0, 2.4, 0), Vector3(16.0, 0.12, 0.12), steel)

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
	var first: float = line.stations[0]
	var last: float = line.stations[-1]
	if state == "wait":
		timer -= delta
		door_open = move_toward(door_open, 1.0, delta * 2.5)
		if timer <= 0.0:
			state = "move"
	else:
		door_open = move_toward(door_open, 0.0, delta * 2.5)
		if door_open < 0.02:
			x += dir * SPEED * delta
			if x >= last:
				x = last
				dir = -1
				state = "wait"
				timer = WAIT
			elif x <= first:
				x = first
				dir = 1
				state = "wait"
				timer = WAIT
	carriage.position.x = x
	for door in doors:
		door.node.position.x = door.base + (2.0 if door.base > 0.0 else -2.0) * door_open
	clock += delta
	for lift in lifts:
		var f := 0.5 - 0.5 * cos(clock * TAU / LIFT_PERIOD)
		lift.body.position.y = lerpf(lift.base, lift.top, f)
