extends Node3D
# The cars and trucks the player can drive, on the city's highways.
#
# Ambient traffic is the highway timetable (sky/highways.gd): cheap batched meshes. Stand by
# one on the deck and press E: it leaves the timetable and a real Drive body takes its place
# at the same spot, heading and speed, with you in it. A car and a truck also wait in the
# lay-by off the first loop.
#
# A Drive is a CharacterBody3D: it steers, accelerates, brakes, reverses, collides and
# follows the deck. Only Drive bodies near the player are simulated.

const CAR_COLOURS := [Color(0.85, 0.12, 0.16), Color(0.95, 0.75, 0.1), Color(0.85, 0.85, 0.88), Color(0.2, 0.7, 0.45), Color(0.6, 0.25, 0.9)]
const TRUCK_COLOURS := [Color(0.12, 0.45, 0.85), Color(0.9, 0.45, 0.1), Color(0.3, 0.32, 0.35)]
const GLASS := Color(0.04, 0.06, 0.09)
const CAR_SIZE := Vector3(2.0, 1.4, 4.4)     # x across, z along: the front is -z
const TRUCK_SIZE := Vector3(2.5, 2.4, 7.0)
const REACH := 4.5            # how close you must be to take one
const MOST_DRIVABLE := 6      # hijacked cars left lying about, before the oldest is towed
const RETURN := 30.0          # a hijacked highway car is back in the timetable after this long

var world
var drivable: Array = []
var hint_wait := 0.0
var hint := ""

class Drive extends CharacterBody3D:
	var truck := false
	var driver := false
	var prompt: Label3D
	var max_speed := 30.0
	var reverse_speed := 10.0
	var accel := 24.0
	var brake := 34.0
	var turn := 2.1
	var length := 4.4

	func _ready() -> void:
		floor_max_angle = deg_to_rad(40.0)
		floor_snap_length = 0.8
		up_direction = Vector3.UP
		safe_margin = 0.04

	func speed() -> float:
		return velocity.dot(-global_transform.basis.z)

	func drive(delta: float, input: Vector2) -> void:
		var along := speed()
		var throttle := -input.y
		var target := 0.0
		if throttle > 0.06:
			target = throttle * max_speed
		elif throttle < -0.06:
			# Brake first, then reverse.
			target = -reverse_speed if along < 1.0 else 0.0
		var rate := accel if absf(target) > absf(along) and signf(target) == signf(along) or absf(along) < 0.5 else brake
		along = move_toward(along, target, rate * delta)
		if absf(along) > 0.4:
			var grip := clampf(absf(along) / 10.0, 0.25, 1.0)
			rotation.y -= input.x * turn * delta * grip * signf(along)
		_roll(along, delta)

	func coast(delta: float) -> void:
		_roll(move_toward(speed(), 0.0, brake * 0.5 * delta), delta)

	func _roll(along: float, delta: float) -> void:
		var fall := velocity.y
		velocity = -global_transform.basis.z * along
		velocity.y = 0.0 if is_on_floor() else fall - 30.0 * delta
		move_and_slide()
		# A wall takes speed off by how squarely it is hit: head-on is a stop, a glancing
		# scrape along a barrier keeps most of it (move_and_slide does the sliding).
		var ahead := -global_transform.basis.z
		for i in get_slide_collision_count():
			var hit := get_slide_collision(i)
			var normal := hit.get_normal()
			if absf(normal.y) < 0.5:
				var square := absf(ahead.dot(normal))
				velocity *= 1.0 - 0.5 * square
				# A glancing hit turns the car to run along the wall, the way a barrier does.
				var flat := Vector3(velocity.x, 0.0, velocity.z)
				if square < 0.8 and along > 2.0 and flat.length() > 1.0:
					rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 0.3)

	# The camera rides behind and above, looking down the bonnet.
	func chase() -> Vector3:
		var back: Vector3 = global_transform.basis.z
		back.y = 0.0
		return global_position + back.normalized() * (length * 0.5 + 6.0) + Vector3(0, 3.2 if truck else 2.4, 0)

	# Somewhere a standing player fits, beside the car, behind it, in front or on top.
	func safe_exit() -> Vector3:
		var space := get_world_3d().direct_space_state
		var side: Vector3 = global_transform.basis.x
		var ahead: Vector3 = -global_transform.basis.z
		var half_w := (TRUCK_SIZE.x if truck else CAR_SIZE.x) * 0.5
		var spots := [side * (half_w + 1.2), -side * (half_w + 1.2), -ahead * (length * 0.5 + 1.4), ahead * (length * 0.5 + 1.4)]
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.45
		capsule.height = 1.8
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.collision_mask = 1
		query.exclude = [get_rid()]
		for offset in spots:
			var at: Vector3 = global_position + offset + Vector3(0, 1.4, 0)
			query.transform = Transform3D(Basis(), at)
			if not space.intersect_shape(query, 1).is_empty():
				continue
			# There must be ground under it, not the open tunnel cut or the well.
			var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3(0, -3.5, 0), 1, [get_rid()])
			if space.intersect_ray(ray).is_empty():
				continue
			return at
		return Vector3.INF

	func set_driver(on: bool) -> void:
		driver = on
		if prompt:
			prompt.visible = not on

func setup(owner_world) -> void:
	world = owner_world
	var spots: Array = world.bay_parking()
	_park(spots[0][0], spots[0][1] - PI * 0.5, false, 0)
	_park(spots[1][0], spots[1][1] - PI * 0.5, true, 0)

# ---------------------------------------------------------------- models

func _model(parent: Node3D, truck: bool, colour: Color) -> void:
	var size := TRUCK_SIZE if truck else CAR_SIZE
	var paint := _mat(colour)
	var dark := _mat(Color(0.03, 0.03, 0.035))
	var glass := _mat(GLASS)
	if truck:
		# A cab at the front and a box behind it.
		_part(parent, Vector3(0, 1.1, -size.z * 0.5 + 1.1), Vector3(size.x, 1.6, 2.2), paint)
		_part(parent, Vector3(0, 1.55, -size.z * 0.5 + 0.35), Vector3(size.x - 0.2, 0.7, 0.1), glass)
		_part(parent, Vector3(0, 1.5, 1.1), Vector3(size.x, size.y, size.z - 2.4), _mat(colour.lightened(0.35)))
	else:
		_part(parent, Vector3(0, 0.6, 0), Vector3(size.x, 0.7, size.z), paint)
		_part(parent, Vector3(0, 1.15, 0.3), Vector3(size.x - 0.2, 0.55, 2.2), glass)
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var wheel := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.45
			cyl.bottom_radius = 0.45
			cyl.height = 0.35
			wheel.mesh = cyl
			wheel.material_override = dark
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(side * size.x * 0.5, 0.45, end * size.z * 0.32)
			parent.add_child(wheel)
	# Head and tail lights, so you can tell which way it faces at night.
	for side in [-1.0, 1.0]:
		_part(parent, Vector3(side * (size.x * 0.5 - 0.3), 0.75, -size.z * 0.5 - 0.02), Vector3(0.4, 0.2, 0.05), _glow(Color(1.0, 0.95, 0.75)))
		_part(parent, Vector3(side * (size.x * 0.5 - 0.3), 0.75, size.z * 0.5 + 0.02), Vector3(0.4, 0.2, 0.05), _glow(Color(1.0, 0.1, 0.1)))

func _part(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = _box_mesh(size)
	mesh.material_override = mat
	mesh.position = at
	parent.add_child(mesh)

# ---------------------------------------------------------------- drivable

func _make_drive(at: Vector3, facing: float, truck: bool, colour: Color) -> Drive:
	var car := Drive.new()
	car.truck = truck
	car.position = at
	car.rotation.y = facing
	car.collision_layer = 1
	car.collision_mask = 1
	var size := TRUCK_SIZE if truck else CAR_SIZE
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y - 0.3, size.z)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.3 + shape.size.y * 0.5
	car.add_child(col)
	_model(car, truck, colour)
	car.length = size.z
	if truck:
		# Heavier: slower to speed up, slower to stop, wider to turn.
		car.max_speed = 17.0
		car.reverse_speed = 6.0
		car.accel = 9.0
		car.brake = 16.0
		car.turn = 1.05
	else:
		car.max_speed = 32.0
		car.reverse_speed = 11.0
		car.accel = 22.0
		car.brake = 34.0
		car.turn = 2.2
	add_child(car)
	drivable.append(car)
	return car

func _park(at: Vector3, facing: float, truck: bool, tint: int) -> void:
	var car := _make_drive(at, facing, truck, (TRUCK_COLOURS if truck else CAR_COLOURS)[tint])
	var label := Label3D.new()
	label.text = "TRUCK" if truck else "CAR"
	label.visibility_range_end = 50.0
	label.font_size = 56
	label.pixel_size = 0.012
	label.modulate = Color(1.0, 0.85, 0.25)
	label.position = Vector3(0, (TRUCK_SIZE if truck else CAR_SIZE).y + 1.6, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	car.add_child(label)
	car.prompt = label

func _process(delta: float) -> void:
	if world.game:
		_hint(delta)

func _physics_process(delta: float) -> void:
	if world.game == null or not is_instance_valid(world.game.player):
		return
	var eye: Vector3 = world.game.player.global_position
	for car in drivable:
		if is_instance_valid(car) and car != world.game.driving and car.global_position.distance_to(eye) < 120.0:
			if not car.is_on_floor() or absf(car.speed()) > 0.05:
				car.coast(delta)

func _hint(delta: float) -> void:
	var game = world.game
	if game.driving or game.game_state != "playing" or game.mp.connected():
		hint = ""
		hint_wait = 0.0
		return
	hint_wait -= delta
	if hint_wait > 0.0:
		return
	hint_wait = 0.10
	hint = ""
	var at: Vector3 = game.player.global_position
	var parked = _parked_near(at)
	if parked:
		hint = "[%s]  DRIVE %s" % [game.settings.key_name("use"), "TRUCK" if parked.truck else "CAR"]
	elif world.highways:
		var car: Dictionary = world.highways.near(at, REACH)
		if not car.is_empty():
			hint = "[%s]  HIJACK %s" % [game.settings.key_name("use"), ["CAR", "LORRY", "BUS"][int(car.kind)]]

func _parked_near(at: Vector3):
	var best = null
	var best_d := REACH + 1.5
	for car in drivable:
		if is_instance_valid(car):
			var d: float = car.global_position.distance_to(at)
			if d < best_d:
				best = car
				best_d = d
	return best

# A parked or abandoned vehicle takes priority over passing traffic.
func nearest(at: Vector3):
	var best = _parked_near(at)
	if best == null and world.highways:
		var taken: Dictionary = world.highways.take_near(at, REACH, RETURN)
		if not taken.is_empty():
			return _hijack(taken)
	return best

func _hijack(taken: Dictionary) -> Drive:
	var dir: Vector3 = taken.dir
	var truck: bool = int(taken.kind) > 0
	var car := _make_drive(taken.pos + Vector3(0, 0.4, 0), atan2(-dir.x, -dir.z), truck, taken.colour)
	# It keeps going at the timetable's pace, so the take-over is smooth; the brake is yours.
	car.velocity = dir * minf(float(taken.speed), car.max_speed)
	_tow()
	return car

# Too many abandoned cars: take away the oldest one nobody is in or near.
func _tow() -> void:
	if drivable.size() <= MOST_DRIVABLE:
		return
	var eye: Vector3 = world.game.player.global_position
	for car in drivable:
		if is_instance_valid(car) and car != world.game.driving and car.prompt == null and car.global_position.distance_to(eye) > 40.0:
			drivable.erase(car)
			car.queue_free()
			return

func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.5
	return mat

func _glow(color: Color) -> StandardMaterial3D:
	var mat := _mat(color)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.0
	return mat
