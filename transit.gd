extends Node3D
# A two-stop shuttle train on a straight line along X. Where it is, and whether its doors are open,
# is a pure function of the match clock, so every machine in a room runs the same train without a
# word sent. It runs whether or not vehicles are switched on: it is part of the map.

const Builder := preload("res://arena_builder.gd")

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
var _own_clock := 0.0

# {x, station (0, 1 or -1 while moving), waited (seconds at the station), open (0..1)}
func state(t: float) -> Dictionary:
	var half := DWELL + RIDE
	var u := fposmod(t, half * 2.0)
	var from := 0 if u < half else 1
	u = fposmod(u, half)
	if u < DWELL:
		return {"x": stops[from], "station": from, "waited": u, "open": clampf(minf(u, DWELL - u) / 0.8, 0.0, 1.0)}
	var k := smoothstep(0.0, 1.0, (u - DWELL) / RIDE)
	return {"x": lerpf(stops[from], stops[1 - from], k), "station": -1, "waited": 0.0, "open": 0.0}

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
	# The far wall is solid with windows; the platform side has two doorways.
	_part(carriage, Vector3(0, 1.7, -side * platform_side), Vector3(LENGTH, 3.4, 0.2), shell)
	for x in [-6.0, 0.0, 6.0]:
		Builder.add_detail(carriage, "Pane", Vector3(x, 2.2, -(side - 0.12) * platform_side), Vector3(3.6, 1.0, 0.04), glow)
	for span in [[-half, -7.0], [-3.0, 3.0], [7.0, half]]:
		_part(carriage, Vector3((span[0] + span[1]) * 0.5, 1.7, side * platform_side), Vector3(span[1] - span[0], 3.4, 0.2), shell)
	for gap in [-5.0, 5.0]:
		var door := _part(carriage, Vector3(gap, 1.6, side * platform_side), Vector3(4.0, 3.2, 0.12), trim)
		doors.append({"shape": door[0], "mesh": door[1], "x": gap})
	for x in [-8.0, -2.0, 2.0, 8.0]:
		_part(carriage, Vector3(x, 0.45, -(side - 0.6) * platform_side), Vector3(2.4, 0.5, 0.8), trim)
	Builder.add_detail(carriage, "Strip", Vector3(0, 3.3, 0), Vector3(LENGTH - 2.0, 0.06, 0.4), glow)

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

# The player ignores moving floors (a teleported body underfoot would fling them), so whoever is
# aboard is moved with the train by hand. Each machine carries the bodies it owns.
func _carry(step: float) -> void:
	var game = crowd._game() if crowd != null else null
	if game == null:
		return
	var aboard: Array = [game.player]
	for id in game.mp.bots:
		aboard.append(game.mp.bots[id].bot)
	for body in aboard:
		if not is_instance_valid(body):
			continue
		var local: Vector3 = body.global_position - carriage.global_position
		if absf(local.x) < LENGTH * 0.5 and absf(local.z) < WIDTH * 0.5 and local.y > -0.3 and local.y < 3.3:
			body.global_position.x += step

func _physics_process(delta: float) -> void:
	_own_clock += delta
	if carriage == null:
		return
	var now := state(clock())
	var step: float = now.x - carriage.position.x
	if step != 0.0:
		_carry(step)
	carriage.position.x = now.x
	for door in doors:
		var shift: float = 3.9 * now.open * signf(door.x)
		door.shape.position.x = door.x + shift
		door.mesh.position.x = door.x + shift
