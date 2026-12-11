extends Node3D
# Street traffic, and the cars and trucks the player can drive.
#
# Ambient traffic is cheap: plain meshes stepped along fixed lanes, with no physics. They
# follow the road surface (down the tunnel ramps too), keep their distance from each other,
# give way at crossings, and stop for the player and the player's car. Walk up to one and
# press E: it becomes a real Drive body on the spot (it has already stopped for you).
#
# A Drive is a CharacterBody3D: it steers, accelerates, brakes, reverses, collides and
# follows the ground. Only Drive bodies near the player are simulated.

const CAR_COLOURS := [Color(0.85, 0.12, 0.16), Color(0.95, 0.75, 0.1), Color(0.85, 0.85, 0.88), Color(0.2, 0.7, 0.45), Color(0.6, 0.25, 0.9)]
const TRUCK_COLOURS := [Color(0.12, 0.45, 0.85), Color(0.9, 0.45, 0.1), Color(0.3, 0.32, 0.35)]
const GLASS := Color(0.04, 0.06, 0.09)
const CAR_SIZE := Vector3(2.0, 1.4, 4.4)     # x across, z along: the front is -z
const TRUCK_SIZE := Vector3(2.5, 2.4, 7.0)
const REACH := 4.5            # how close you must be to take one
const MOST_DRIVABLE := 6      # hijacked cars left lying about, before the oldest is towed
const LANE_OFFSET := 3.0      # each direction keeps to its own side of the street
const GAP := 9.0              # ambient cars stop this far behind anything ahead
const RETURN := 20.0          # a hijacked lane car is replaced after this long

var world
var drivable: Array = []
var ambient: Array = []
var hint_wait := 0.0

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
		# Something solid ahead takes the speed off, so a wall is a stop, not a slide.
		for i in get_slide_collision_count():
			var hit := get_slide_collision(i)
			if absf(hit.get_normal().y) < 0.5:
				velocity *= 0.6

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
	# Two parked at the kerb by the start, one car and one truck, with a prompt over them.
	_park(Vector3(14, world.HOME_Y + 0.2, 33.0), PI * 0.5, false, 0)
	_park(Vector3(-16, world.HOME_Y + 0.2, 33.0), PI * 0.5, true, 0)
	_make_ambient()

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
	label.text = "E  —  DRIVE"
	label.font_size = 56
	label.pixel_size = 0.012
	label.modulate = Color(1.0, 0.85, 0.25)
	label.position = Vector3(0, (TRUCK_SIZE if truck else CAR_SIZE).y + 1.6, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	car.add_child(label)
	car.prompt = label

# ---------------------------------------------------------------- ambient traffic

func _make_ambient() -> void:
	# [axis the lane runs along, the street it is on, direction, speed]
	var lanes := [
		["x", 28.0, 1, 11.0], ["x", -28.0, -1, 10.0], ["x", -28.0, 1, 9.0], ["x", 140.0, 1, 8.0],
		["z", 84.0, 1, 10.0], ["z", -84.0, -1, 12.0], ["z", -140.0, 1, 9.0], ["z", 28.0, -1, 10.0],
	]
	var n := 0
	for i in lanes.size():
		var spec: Array = lanes[i]
		var lane := {"axis": spec[0], "street": float(spec[1]), "dir": int(spec[2]), "speed": float(spec[3])}
		lane.side = float(spec[1]) - LANE_OFFSET * lane.dir if lane.axis == "x" else float(spec[1]) + LANE_OFFSET * lane.dir
		for k in 2:
			var truck := n % 3 == 2
			var node := Node3D.new()
			_model(node, truck, (TRUCK_COLOURS if truck else CAR_COLOURS)[n % (TRUCK_COLOURS if truck else CAR_COLOURS).size()])
			add_child(node)
			var t := -170.0 + 340.0 * (float(k) + 0.37 * float(i % 3)) / 2.0
			var npc := {"node": node, "lane": lane, "t": t, "truck": truck, "gone": 0.0, "colour": n}
			ambient.append(npc)
			_place(npc)
			n += 1

func _lane_point(lane: Dictionary, t: float) -> Vector3:
	var x: float = t if lane.axis == "x" else lane.side
	var z: float = lane.side if lane.axis == "x" else t
	return Vector3(x, world.road_y(x, z), z)

func _lane_dir(lane: Dictionary) -> Vector3:
	return Vector3(lane.dir, 0, 0) if lane.axis == "x" else Vector3(0, 0, lane.dir)

func _place(npc: Dictionary) -> void:
	var lane: Dictionary = npc.lane
	var at := _lane_point(lane, npc.t)
	var ahead := _lane_point(lane, npc.t + lane.dir * 2.0)
	var d := _lane_dir(lane)
	npc.node.position = at
	npc.node.rotation = Vector3(atan2(ahead.y - at.y, 2.0), atan2(-d.x, -d.z), 0.0)

func _blocked(npc: Dictionary, index: int) -> bool:
	var at: Vector3 = npc.node.position
	var d := _lane_dir(npc.lane)
	var player: CharacterBody3D = world.game.player if world.game else null
	if is_instance_valid(player) and world.game.driving == null and player.global_position.distance_to(at) < 6.5:
		return true
	for car in drivable:
		if is_instance_valid(car) and _ahead(at, d, car.global_position, 12.0, 0.45):
			return true
	for j in ambient.size():
		if j == index:
			continue
		var other: Dictionary = ambient[j]
		if other.gone > 0.0:
			continue
		var there: Vector3 = other.node.position
		if not _ahead(at, d, there, GAP, 0.5):
			continue
		# Two cars that each see the other ahead (a crossing): the lower number goes first.
		if _ahead(there, _lane_dir(other.lane), at, GAP, 0.5) and index < j:
			continue
		return true
	return false

func _ahead(from: Vector3, dir: Vector3, there: Vector3, reach: float, cone: float) -> bool:
	var to := there - from
	to.y = 0.0
	var dist := to.length()
	return dist < reach and dist > 0.1 and dir.dot(to / dist) > cone

func _process(delta: float) -> void:
	if world.game == null:
		return
	for index in ambient.size():
		var npc: Dictionary = ambient[index]
		if npc.gone > 0.0:
			npc.gone -= delta
			if npc.gone <= 0.0:
				npc.t = -175.0 * npc.lane.dir
				npc.node.visible = true
				_place(npc)
			continue
		if _blocked(npc, index):
			continue
		npc.t += npc.lane.dir * npc.lane.speed * delta
		if npc.t * npc.lane.dir > 180.0:
			npc.t = -180.0 * npc.lane.dir
		_place(npc)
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
	hint_wait -= delta
	if hint_wait > 0.0 or world.game.driving != null or world.game.game_state != "playing":
		return
	hint_wait = 0.25
	var at: Vector3 = world.game.player.global_position
	for npc in ambient:
		if npc.gone <= 0.0 and npc.node.position.distance_to(at) < REACH:
			world.game._feedback("E  —  HIJACK THE %s" % ("TRUCK" if npc.truck else "CAR"), 0.4, 1)
			return

# The nearest car or truck the player can take: a parked or abandoned Drive, or a lane car,
# which is turned into a Drive where it stands.
func nearest(at: Vector3):
	var best = null
	var best_d := REACH + 1.5
	for car in drivable:
		if is_instance_valid(car):
			var d: float = car.global_position.distance_to(at)
			if d < best_d:
				best = car
				best_d = d
	var lane_best := -1
	for i in ambient.size():
		var npc: Dictionary = ambient[i]
		if npc.gone > 0.0:
			continue
		var d: float = npc.node.position.distance_to(at)
		if d < minf(best_d, REACH):
			lane_best = i
			best_d = d
	if lane_best >= 0:
		return _hijack(ambient[lane_best])
	return best

func _hijack(npc: Dictionary) -> Drive:
	var node: Node3D = npc.node
	var colours: Array = TRUCK_COLOURS if npc.truck else CAR_COLOURS
	var car := _make_drive(node.position + Vector3(0, 0.15, 0), node.rotation.y, npc.truck, colours[npc.colour % colours.size()])
	node.visible = false
	npc.gone = RETURN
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
