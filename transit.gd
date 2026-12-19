extends Node3D
# A two-stop shuttle train on a straight line along X. Where it is, and whether its doors are open,
# is a pure function of the match clock, so every machine in a room runs the same train without a
# word sent. It runs whether or not vehicles are switched on: it is part of the map.

const Builder := preload("res://arena_builder.gd")

# For station boards and audible cues. The clock and phase are the ones
# already used by the carriage and the commuter routines.
signal service_tick(time: float, state_now: Dictionary)

const DWELL := 10.0
const RIDE := 14.0
const LENGTH := 20.0
const WIDTH := 5.8

var stops := [-100.0, 100.0]
var floor_y := -16.0
var z := 0.0
var platform_side := 1.0        # +1 if the platforms are on the +z side
var crowd = null                # civilians.gd, for its clock
var carriage: AnimatableBody3D
var doors: Array = []
var split_doors := false
var window_bays := false
var _service_second := -1
var _own_clock := 0.0

# {x, station (0, 1 or -1 while moving), waited (seconds at the station), open (0..1),
#  n (global service index: the visit now dwelling or just departed)}
func state(t: float) -> Dictionary:
	var half := DWELL + RIDE
	var u := fposmod(t, half * 2.0)
	var from := 0 if u < half else 1
	u = fposmod(u, half)
	if u < DWELL:
		return {"x": stops[from], "station": from, "waited": u, "open": clampf(minf(u, DWELL - u) / 0.8, 0.0, 1.0), "n": floori(t / half)}
	var k := smoothstep(0.0, 1.0, (u - DWELL) / RIDE)
	return {"x": lerpf(stops[from], stops[1 - from], k), "station": -1, "waited": 0.0, "open": 0.0, "n": floori(t / half)}

func clock() -> float:
	return crowd.clock() if crowd != null else _own_clock

func build(shell: Material, trim: Material, glow: Material) -> void:
	carriage = AnimatableBody3D.new()
	carriage.name = "Carriage"
	carriage.collision_layer = 3
	carriage.collision_mask = 0
	carriage.position = Vector3(state(0.0).x, floor_y, z)
	add_child(carriage)
	var half := LENGTH * 0.5
	var side := WIDTH * 0.5
	var built := func() -> void:
		for mesh: MeshInstance3D in carriage.find_children("*", "MeshInstance3D", true, false):
			mesh.layers = 1 << 18          # underground: not lit by the sun
	built.call_deferred()
	_part(carriage, Vector3(0, -0.2, 0), Vector3(LENGTH, 0.4, WIDTH), trim)
	_part(carriage, Vector3(0, 3.5, 0), Vector3(LENGTH, 0.3, WIDTH), shell)
	for end in [-1.0, 1.0]:
		_part(carriage, Vector3(end * half, 1.7, 0), Vector3(0.25, 3.4, WIDTH), shell)
	if window_bays:
		# Collision stays continuous across the glazing. Model the actual reveals
		# independently so the tunnel and platform can be seen from the seats.
		for face in [-1.0, 1.0]:
			var spans := [[-half,-7.0],[-3.0,3.0],[7.0,half]] if face > 0 else [[-half,-3.0],[-3.0,3.0],[3.0,half]]
			for span in spans:
				var x: float = (span[0]+span[1])*0.5
				var width: float = span[1]-span[0]
				var z_wall: float = side*face*platform_side
				var wall := _part(carriage,Vector3(x,1.7,z_wall),Vector3(width,3.4,0.2),shell)
				wall[1].visible = false
				Builder.add_detail(carriage,"Sill",Vector3(x,0.65,z_wall),Vector3(width,1.3,0.2),shell)
				Builder.add_detail(carriage,"Header",Vector3(x,3.05,z_wall),Vector3(width,0.7,0.2),shell)
				for k in [-1.0,1.0]:
					Builder.add_detail(carriage,"Jamb",Vector3(x+k*(width/2-0.14),2,z_wall),Vector3(0.28,1.4,0.2),shell)
	else:
		# The far wall is solid with windows; the platform side has two doorways.
		_part(carriage, Vector3(0, 1.7, -side * platform_side), Vector3(LENGTH, 3.4, 0.2), shell)
		for x in [-6.0, 0.0, 6.0]:
			Builder.add_detail(carriage, "Pane", Vector3(x, 2.2, -(side - 0.12) * platform_side), Vector3(3.6, 1.0, 0.04), glow)
		for span in [[-half, -7.0], [-3.0, 3.0], [7.0, half]]:
			_part(carriage, Vector3((span[0] + span[1]) * 0.5, 1.7, side * platform_side), Vector3(span[1] - span[0], 3.4, 0.2), shell)
	for gap in [-5.0, 5.0]:
		if split_doors:
			for direction in [-1.0, 1.0]:
				_door(carriage, gap + direction, direction * 2.02, 2.0, side, trim)
		else:
			_door(carriage, gap, signf(gap) * 3.9, 4.0, side, trim)
	for x in [-8.0, -2.0, 2.0, 8.0]:
		_part(carriage, Vector3(x, 0.45, -(side - 0.6) * platform_side), Vector3(2.4, 0.5, 0.8), trim)
	Builder.add_detail(carriage, "Strip", Vector3(0, 3.3, 0), Vector3(LENGTH - 2.0, 0.06, 0.4), glow)

func _door(body: Node3D, x: float, travel: float, width: float, side: float, trim: Material) -> void:
	var door := _part(body, Vector3(x, 1.6, side * platform_side), Vector3(width, 3.2, 0.12), trim)
	doors.append({"shape": door[0], "mesh": door[1], "x": x, "travel": travel})

func seconds_until_arrival(time: float, station: int) -> int:
	var half := DWELL + RIDE
	return ceili(fposmod(half * station - time, half * 2.0))

func _part(body: Node3D, at: Vector3, size: Vector3, mat: Material) -> Array:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = mat
	mesh.position = at
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	return [shape, mesh]

func _local_bodies() -> Array:
	var game = crowd._game() if crowd != null else null
	if game == null:
		return []
	var bodies: Array = [game.player]
	for id in game.mp.bots:
		bodies.append(game.mp.bots[id].bot)
	return bodies

# The player ignores moving floors (a teleported body underfoot would fling them), so whoever is
# aboard is moved with the train by hand. Each machine carries the bodies it owns.
func _carry(step: float) -> void:
	for body in _local_bodies():
		if not is_instance_valid(body):
			continue
		var local: Vector3 = body.global_position - carriage.global_position
		if absf(local.x) < LENGTH * 0.5 and absf(local.z) < WIDTH * 0.5 and local.y > -0.3 and local.y < 3.3:
			body.global_position.x += step

# While the split leaves close, clear the narrow overlap between a body's
# capsule and the panels. Keep the player on the side their feet are on.
func _clear_threshold() -> void:
	for body in _local_bodies():
		if not is_instance_valid(body):
			continue
		var local: Vector3 = body.global_position - carriage.global_position
		var outside := local.z * platform_side - WIDTH * 0.5
		if absf(absf(local.x) - 5.0) < 2.3 and absf(outside) < 0.5 and local.y >= -0.12 and local.y < 2.8:
			body.global_position.z = carriage.global_position.z + (WIDTH * 0.5 + signf(outside + 0.001) * 0.52) * platform_side

func _physics_process(delta: float) -> void:
	_own_clock += delta
	if carriage == null:
		return
	var time := clock()
	var now := state(time)
	var step: float = now.x - carriage.position.x
	if step != 0.0:
		_carry(step)
	carriage.position.x = now.x
	if split_doors and now.station >= 0 and now.waited >= DWELL - 0.7:
		_clear_threshold()
	for door in doors:
		var shift: float = door.travel * now.open
		door.shape.position.x = door.x + shift
		door.mesh.position.x = door.x + shift
	var second := floori(time)
	if second != _service_second:
		_service_second = second
		service_tick.emit(time, now)
