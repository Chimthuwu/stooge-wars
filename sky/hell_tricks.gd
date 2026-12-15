extends Node3D
# The lies the place tells. Everything here is only ever seen: no collision is added, moved or taken
# away, so a trick cannot trap you or drop you. (The one exception turns you round while it is dark.)
#   the vigil      hooded ones standing where you woke, gone the moment you look away
#   the wall       the way back is bricked up; walk into it and there is nothing
#   the closing    the passage walls slide together round you
#   the floor      opens on black water and eyes, and you are standing on it
#   lost time      the dark takes a second; you are facing the other way
#   the gift       something to pick up that is not there
#   the follower   comes closer every time you look away
#   the sleepers   the wrapped ones turn to face you when you are not watching them

const Sculpt = preload("res://sky/sculpt.gd")
const Gore = preload("res://sky/hell_gore.gd")
const Eyes = preload("res://sky/eyes.gd")
const Watchers = preload("res://watchers.gd")

var world
var director
var done: Dictionary = {}
var clock := 0.0
var vigil: Array = []
var vigil_time := 0.0
var wall: Node3D                 # the bricked-up way back
var wall_mouth: Node3D           # and the way on
var closing: Array = []
var closing_time := -1.0
var pool: MeshInstance3D
var pool_time := -1.0
var black: ColorRect
var black_time := -1.0
var turned := false
var gift: MeshInstance3D
var follower: Node3D
var follower_seen := true
var next_lie := 30.0             # on the climb

func setup(owner_world, owner_director) -> void:
	world = owner_world
	director = owner_director
	name = "Tricks"
	world.add_child(self)
	var l = world.level
	for spot in [Vector3(-3.4, 0, -7.5), Vector3(-1.4, 0, -9.0), Vector3(1.0, 0, -9.3), Vector3(3.2, 0, -8.0), Vector3(-9.0, 0, -3.6), Vector3(-12.6, 0, -8.0)]:
		var figure := _hooded(spot.x * 3.1 + spot.z)
		figure.position = l.at(spot.x, 0.06, spot.z)
		add_child(figure)
		var toward: Vector3 = l.at(0, 0, 0) - figure.position
		figure.rotation.y = atan2(-toward.x, -toward.z)
		vigil.append(figure)
	wall = _slab(l.at(0, 4.5, -50), Vector3(14, 9, 0.4))
	wall_mouth = _slab(l.at(0, 4.5, -111), Vector3(14, 9, 0.4))
	for side in [-1.0, 1.0]:
		var panel := _slab(l.at(side * 7.4, 4.5, -101), Vector3(0.4, 9, 15))
		panel.set_meta("side", side)
		closing.append(panel)
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	black = ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.hide()
	layer.add_child(black)

# A tall robed shape with no face, only one eye where the face would be.
static func _hooded(seed_of: float) -> Node3D:
	var sc = Sculpt.new(seed_of)
	var cloth := Color(0.035, 0.03, 0.06, 1.0)
	sc.tube([[Vector3(0, 0, 0), 0.52, 0.42], [Vector3(0, 0.6, 0), 0.34, 0.27], [Vector3(0, 1.35, 0), 0.3, 0.2], [Vector3(0, 1.75, 0), 0.33, 0.2], [Vector3(0, 1.95, 0), 0.1, 0.1]], cloth, 10, 0.14)
	sc.blob(Vector3(0, 2.12, 0.03), Vector3(0.24, 0.29, 0.25), cloth, 0.08, 5, 10)
	sc.blob(Vector3(0, 2.09, -0.13), Vector3(0.15, 0.19, 0.11), Color(0.004, 0.0, 0.008, 1.0), 0.0, 4, 9)
	for side in [-1.0, 1.0]:
		sc.tube([[Vector3(side * 0.3, 1.68, 0), 0.11, 0.11], [Vector3(side * 0.42, 1.15, -0.08), 0.09, 0.09], [Vector3(side * 0.1, 1.0, -0.36), 0.04, 0.04]], cloth, 6, 0.15)
	var node := Gore.node_for(sc, "Vigil")
	var eye := Eyes.mounted(0.34, Color(0.7, 1.0, 0.9))
	eye.position = Vector3(0, 2.1, -0.255)
	eye.rotation.y = PI
	node.add_child(eye)
	return node

# A stretch of false wall with an eye in the middle of it, hidden until wanted.
func _slab(at: Vector3, size: Vector3) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.position = at
	var mesh := BoxMesh.new()
	mesh.size = size
	var stone := MeshInstance3D.new()
	stone.mesh = mesh
	stone.material_override = world.level.wall_material
	node.add_child(stone)
	if size.x > size.z:
		var eye := Eyes.mounted(3.6, Color(0.72, 0.45, 1.0))
		eye.position = Vector3(0, -1.6, size.z * 0.5 + 0.03)
		node.add_child(eye)
	node.hide()
	return node

# 1 when the camera points straight at a place, 0 and below when it does not.
func _looking(point: Vector3) -> float:
	var camera: Camera3D = world.game.camera
	return (-camera.global_basis.z).dot((point - camera.global_position).normalized())

func _whisper(at: Vector3, db := -6.0) -> void:
	world.weather.sound_at("whisper", at, db)

func _dark(seconds: float) -> void:
	black_time = seconds
	black.show()

func _open_floor(at: Vector3, wide: float) -> void:
	if pool:
		pool.queue_free()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * wide
	pool = MeshInstance3D.new()
	pool.mesh = plane
	pool.material_override = Eyes.mire()
	add_child(pool)
	pool.global_position = at + Vector3.UP * 0.12
	pool_time = 0.0
	world.weather.sound_at("heartbeat", at, 2.0)

# Is this the first time here?
func _once(id: String) -> bool:
	if done.has(id):
		return false
	done[id] = true
	return true

func tick(delta: float) -> void:
	var game = world.game
	if game.game_state != "playing" or not is_instance_valid(game.player):
		return
	clock += delta
	var l = world.level
	var at: Vector3 = game.player.global_position
	var rel: Vector3 = at - l.start
	var state = world.campaign.state
	_effects(delta, at, rel)
	_sleepers(delta, at)
	if state != world.campaign.State.UNDERCRYPT:
		if state == world.campaign.State.ASCENT:
			_climb_lies(delta, at)
		wall.hide()
		wall_mouth.hide()
		return

	# The vigil stays just long enough to be sure you saw it.
	if not vigil.is_empty():
		vigil_time += delta
		var looked := false
		for figure in vigil:
			if _looking(figure.position + Vector3.UP * 1.5) > 0.55:
				looked = true
		var near := vigil.any(func(f): return f.position.distance_to(at) < 3.6)
		if near or (vigil_time > 5.5 and not looked):
			for figure in vigil:
				figure.queue_free()
			vigil.clear()
			_whisper(at + Vector3(0, 1.5, 2.0), 0.0)
			director.surge = 0.8

	# Taking the first gun: everything opens its eyes.
	if rel.distance_to(Vector3(-16, 0, 31)) < 3.0 and _once("gun"):
		director.stare(6.0)
		director.say("now it has seen you")
		world.weather.sound_at("heartbeat", at, 6.0)

	# Past the second rock fall the way you came is stone.
	if rel.z < -62 and rel.z > -70 and _once("wall"):
		wall.show()
	if wall.visible:
		if wall.global_position.distance_to(at + Vector3.UP * 4.5) < 2.6:
			wall.hide()
			director.on_your_face()
			_whisper(wall.global_position, 0.0)
		elif rel.z < -100:
			wall.hide()
	# And ahead, the passage ends in a wall that is gone by the time you are nearly there.
	if rel.z < -76 and rel.z > -90 and _once("mouth"):
		wall_mouth.show()
	if wall_mouth.visible and rel.z < -101:
		wall_mouth.hide()
		director.surge = 0.6

	if rel.z < -20 and rel.z > -26 and absf(rel.x) < 7 and _once("gift"):
		var orb := SphereMesh.new()
		orb.radius = 0.22
		orb.height = 0.44
		gift = MeshInstance3D.new()
		gift.mesh = orb
		gift.material_override = world.glow(Color(0.4, 1.0, 0.75))
		add_child(gift)
		gift.position = l.at(-4, 0.9, -36)
	if gift:
		gift.position.y = l.at(0, 0.9, 0).y + sin(clock * 2.0) * 0.12
		if gift.position.distance_to(at + Vector3.UP * 0.9) < 1.8:
			# It was never an object.
			gift.queue_free()
			gift = null
			director.on_your_face()

	if rel.z < -74 and rel.z > -80 and absf(rel.x) < 8 and _once("lost"):
		_dark(0.9)
		turned = false
		world.weather.sound_at("heartbeat", at, 4.0)

	if rel.z < -97 and rel.z > -103 and absf(rel.x) < 7 and _once("close"):
		closing_time = 0.0
		for panel in closing:
			panel.show()
		world.weather.sound_at("drag", at, 4.0)

	if rel.z < -128 and absf(rel.x) < 14 and _once("floor"):
		_open_floor(l.at(0, 0, -136), 24.0)
		director.say("you are still falling")

	if rel.z < -117 and _once("follower"):
		follower = _hooded(77.0)
		add_child(follower)
		follower.position = l.at(0, 0.06, -155)

func _effects(delta: float, at: Vector3, rel: Vector3) -> void:
	if black_time >= 0.0:
		black_time -= delta
		if black_time < 0.45 and not turned:
			turned = true
			world.game.player.rotation.y += PI
			director.say("how long were you standing here")
		if black_time < 0.0:
			black.hide()
	if closing_time >= 0.0:
		closing_time += delta
		var in_by := smoothstep(0.0, 3.2, closing_time) * (1.0 - smoothstep(4.0, 4.6, closing_time))
		for panel in closing:
			var side: float = panel.get_meta("side")
			panel.position.x = world.level.start.x + side * lerpf(7.4, 1.1, in_by)
			if closing_time > 4.8:
				panel.hide()
		if closing_time > 4.8:
			closing_time = -1.0
	if pool_time >= 0.0:
		pool_time += delta
		var size := smoothstep(0.0, 1.6, pool_time) * (1.0 - smoothstep(6.0, 7.5, pool_time))
		pool.scale = Vector3(size, 1.0, size)
		if pool_time > 7.5:
			pool.queue_free()
			pool = null
			pool_time = -1.0
	if follower:
		var seen := _looking(follower.position + Vector3.UP * 1.5) > 0.6
		if not seen:
			if follower_seen:
				# Every time you look back it has crossed more of the floor.
				var toward := at - follower.position
				toward.y = 0.0
				follower.position += toward.normalized() * minf(5.0, maxf(0.0, toward.length() - 1.4))
				follower.rotation.y = atan2(-toward.x, -toward.z)
		elif follower.position.distance_to(at) < 3.2 or rel.z > -110:
			follower.queue_free()
			follower = null
			director.on_your_face()
		follower_seen = seen

func _sleepers(delta: float, at: Vector3) -> void:
	for entry in world.level.sleepers:
		var node: Node3D = entry.node
		var to: Vector3 = at - node.global_position
		if to.length_squared() > 1600.0:
			continue
		node.rotation.z = sin(clock * 0.7 + entry.phase) * 0.05
		if _looking(node.global_position) < 0.7:
			node.rotation.y = atan2(-to.x, -to.z)

# On the climb the lies are smaller and keep coming.
func _climb_lies(delta: float, at: Vector3) -> void:
	next_lie -= delta
	if next_lie > 0.0 or not world.game.player.is_on_floor():
		return
	if world.director and not world.director.allow("lie"):
		next_lie = 5.0
		return
	next_lie = randf_range(24.0, 50.0)
	match randi() % 3:
		0:
			_open_floor(at - Vector3.UP * 0.05, 14.0)
		1:
			var figure := _hooded(clock)
			add_child(figure)
			var ahead: Vector3 = -world.game.camera.global_basis.z
			figure.position = at - Vector3(ahead.x, 0, ahead.z).normalized() * 4.0
			figure.rotation.y = atan2(ahead.x, ahead.z) + PI
			_whisper(figure.position + Vector3.UP * 2.0)
			# It stands behind you until you have turned and seen it.
			var tween := figure.create_tween()
			tween.tween_interval(6.0)
			tween.tween_callback(figure.queue_free)
		2:
			director.stare(5.0)
