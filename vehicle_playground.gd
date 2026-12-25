extends Node3D
## Things to do in a car on the big vehicle maps: kicker ramps, boost pads, crate stacks to plough
## through, barrels that blow, and lights strung over the routes. Everything is placed along the
## map's own driving routes, only where the static geometry leaves room, from a seed per map, so
## every machine in a match builds the same thing. Only the ramps are solid.

const Props := preload("res://destruction/props.gd")
const Blast := preload("res://vehicle_blast.gd")

const WANT := {"ramps": 12, "pads": 10, "crates": 16, "barrels": 12, "cones": 18, "strings": 26, "beams": 10}
const RAMP := {"length": 9.0, "width": 5.0, "height": 2.7}
const PAD_SHOVE := 17.0
const RESPAWN := 25.0
const LOOKS := {
	# light colours, then whether searchlight beams sweep the sky
	"dustbowl": [[Color(1.0, 0.62, 0.2), Color(1.0, 0.85, 0.55)], false],
	"lowline": [[Color(1.0, 0.5, 0.25), Color(0.3, 0.9, 0.8), Color(1.0, 0.8, 0.4)], false],
	# A flood lock with the river held back: work lamps, nobody has hung a party over it.
	"blackwater": [[Color(1.0, 0.72, 0.38)], false, false],
	"vice": [[Color(1.0, 0.2, 0.75), Color(0.2, 0.85, 1.0), Color(0.65, 0.3, 1.0)], true],
}

var game = null
var manager = null
var info: Dictionary = {}
var look := "lowline"

var ramps := 0
var smashed := 0
var pads: Array = []        # {pos, way, cool}
var props: Array = []       # {node, pos, barrel, gone}
var built := false

var _wait := 2
var _rng := RandomNumberGenerator.new()
var _taken: Array = []      # [pos, radius] already used
var _keep: Array = []       # spawn, pickup and nav points to leave clear
var _beams: Array = []
var _paints := {}
var _clock := 0.0

func _physics_process(delta: float) -> void:
	if not built:
		# The arena's bodies are not queryable until the physics server has stepped.
		_wait -= 1
		if _wait <= 0:
			_build()
		return
	_clock += delta
	for i in _beams.size():
		_beams[i].rotation = Vector3(sin(_clock * 0.31 + i * 2.1) * 0.45, 0, cos(_clock * 0.23 + i * 1.3) * 0.45)
	for pad in pads:
		pad.cool = maxf(0.0, float(pad.cool) - delta)
	for prop in props:
		if float(prop.gone) > 0.0:
			prop.gone = float(prop.gone) - delta
			if float(prop.gone) <= 0.0:
				prop.node.visible = true
	if manager == null or not is_instance_valid(manager):
		return
	for vehicle in manager.all():
		if vehicle.alive:
			_touch(vehicle)

func _touch(vehicle) -> void:
	var at: Vector3 = vehicle.global_position
	var speed: float = vehicle.velocity.length()
	if vehicle.local_control:
		for pad in pads:
			if float(pad.cool) <= 0.0 and absf(at.y - pad.pos.y) < 3.0 and Vector2(at.x - pad.pos.x, at.z - pad.pos.z).length() < 3.2 and speed > 4.0:
				pad.cool = 0.6
				var way: Vector3 = pad.way
				if way.dot(vehicle.velocity) < 0.0:
					way = -way
				var flat := way * (Vector2(vehicle.velocity.x, vehicle.velocity.z).length() + PAD_SHOVE)
				vehicle.velocity = Vector3(flat.x, vehicle.velocity.y, flat.z)
				vehicle.boost_meter = vehicle.boost_max
				vehicle._kick = 0.5
				game._play_cue_3d("laser", pad.pos)
	if speed < 5.0:
		return
	for prop in props:
		if float(prop.gone) > 0.0 or at.distance_to(prop.pos) > 3.4:
			continue
		var local: Vector3 = vehicle.global_transform.affine_inverse() * (prop.pos + Vector3.UP * 0.6)
		var half: Vector3 = vehicle.spec["half"]
		if absf(local.x) > half.x + 0.9 or absf(local.z) > half.z + 1.0 or absf(local.y) > 2.2:
			continue
		prop.gone = RESPAWN
		prop.node.visible = false
		smashed += 1
		if prop.barrel:
			_barrel(vehicle, prop.pos)
		else:
			_splinters(prop.pos, vehicle.velocity)
			game._play_cue_3d("impact", prop.pos)

func _barrel(vehicle, at: Vector3) -> void:
	var marker := Node3D.new()
	add_child(marker)
	marker.global_position = at
	Blast.burst(marker, true)
	marker.queue_free()
	game._play_cue_3d("blast", at)
	var driver := int(vehicle.seats[0]["occupant"])
	var aboard: Array = []
	for seat in vehicle.seats:
		aboard.append(int(seat["occupant"]))
	# Whoever set it off is thrown, not killed; anyone standing by is not so lucky.
	vehicle.toss(vehicle.global_transform.basis.z * _rng.randf_range(-5.0, 5.0) + vehicle.global_transform.basis.x * _rng.randf_range(-3.0, 3.0), 10.0)
	if game.mp.authority():
		game.riding._apply_hit(vehicle, 30.0, driver, at)
	game.riding._blast.call_deferred(at, driver, aboard)

func _splinters(at: Vector3, push: Vector3) -> void:
	var bits := CPUParticles3D.new()
	var plank := BoxMesh.new()
	plank.size = Vector3(0.55, 0.09, 0.14)
	plank.material = _paint(Color(0.5, 0.34, 0.18))
	bits.mesh = plank
	bits.amount = 34
	bits.lifetime = 1.3
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.direction = (push.normalized() + Vector3.UP * 0.8).normalized()
	bits.spread = 55.0
	bits.gravity = Vector3(0, -18, 0)
	bits.initial_velocity_min = 5.0
	bits.initial_velocity_max = minf(22.0, 6.0 + push.length() * 0.5)
	bits.angle_min = -180.0
	bits.angle_max = 180.0
	bits.angular_velocity_min = -500.0
	bits.angular_velocity_max = 500.0
	bits.particle_flag_rotate_y = true
	add_child(bits)
	bits.global_position = at + Vector3.UP * 0.7
	bits.emitting = true
	get_tree().create_timer(2.0).timeout.connect(bits.queue_free)

# ---------------------------------------------------------------- placing

func _build() -> void:
	built = true
	_rng.seed = 9001 + int(game.arena_choice) * 77
	for list in [info.get("spawn_points", []), info.get("pickups", []), info.get("weapon_spots", []), info.get("vehicle_spawns", [])]:
		for entry in list:
			if entry is Vector3:
				_keep.append(entry)
			elif entry is Dictionary and entry.get("pos") is Vector3:
				_keep.append(entry.pos)
	_keep.append_array((info.get("nav_nodes", {}) as Dictionary).values())
	var nodes: Dictionary = info.get("vehicle_nodes", {})
	var routes: Array = []
	for edge in info.get("vehicle_edges", []):
		if nodes.has(str(edge[0])) and nodes.has(str(edge[1])):
			var a: Vector3 = nodes[str(edge[0])]
			var b: Vector3 = nodes[str(edge[1])]
			if a.distance_to(b) > 12.0 and absf(a.y - b.y) < 2.0:
				routes.append([a, b])
	if routes.is_empty():
		return
	# Big things first, while there is most room.
	_scatter(routes, "ramps", [9.0, -9.0, 13.0, -13.0, 6.0, -6.0], _ramp)
	_scatter(routes, "pads", [0.0], _pad)
	_scatter(routes, "crates", [5.0, -5.0, 8.0, -8.0, 2.5, -2.5], _crates)
	_scatter(routes, "barrels", [6.0, -6.0, 3.5, -3.5, 10.0, -10.0], _barrels)
	_scatter(routes, "cones", [4.5, -4.5, 7.0, -7.0], _cones)
	_strings(routes)
	if LOOKS[look][1]:
		_searchlights(routes)
	if game != null and is_instance_valid(game.destruction):
		game.destruction.gather(self)

func _scatter(routes: Array, what: String, offsets: Array, place: Callable) -> void:
	var tries: Array = []
	for route in routes:
		for t in [0.2, 0.35, 0.5, 0.65, 0.8]:
			for off: float in offsets:
				tries.append([route, t, off])
	# A shuffle of our own: Array.shuffle would not match between machines.
	for i in range(tries.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var held = tries[i]
		tries[i] = tries[j]
		tries[j] = held
	var placed := 0
	for entry in tries:
		if placed >= int(WANT[what]):
			return
		var a: Vector3 = entry[0][0]
		var b: Vector3 = entry[0][1]
		var way := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var at := a.lerp(b, entry[1]) + way.cross(Vector3.UP) * float(entry[2])
		if _rng.randf() < 0.5:
			way = -way
		var floor_at = _floor(at)
		if floor_at != null and place.call(floor_at, way):
			placed += 1

func _solid(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	for i in 6:
		var found := get_world_3d().direct_space_state.intersect_ray(query)
		if found.is_empty() or (found.collider is StaticBody3D and not found.collider is AnimatableBody3D):
			return found
		query.exclude = query.exclude + [found.rid]
	return {}

func _floor(at: Vector3) -> Variant:
	var found := _solid(at + Vector3.UP * 3.0, at + Vector3.DOWN * 4.0)
	if found.is_empty() or (found.normal as Vector3).y < 0.98:
		return null
	return found.position

# Flat ground with nothing standing on it, `back` behind to `ahead` in front and `wide` across.
func _clear(at: Vector3, way: Vector3, back: float, ahead: float, wide: float, radius: float) -> bool:
	for used in _taken:
		if at.distance_to(used[0]) < radius + float(used[1]):
			return false
	for point in _keep:
		if Vector2(point.x - at.x, point.z - at.z).length() < radius + 1.5 and absf(point.y - at.y) < 4.0:
			return false
	var side := way.cross(Vector3.UP)
	var d := -back
	while d <= ahead:
		for s in [-wide * 0.5, 0.0, wide * 0.5]:
			var p = _floor(at + way * d + side * s)
			if p == null or absf(p.y - at.y) > 0.35:
				return false
		d += 4.0
	var box := BoxShape3D.new()
	box.size = Vector3(wide + 0.5, 3.6, back + ahead)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	query.transform = Transform3D(Basis.looking_at(way, Vector3.UP), at + way * (ahead - back) * 0.5 + Vector3.UP * 2.4)
	for found in get_world_3d().direct_space_state.intersect_shape(query, 16):
		if found.collider is StaticBody3D and not found.collider is AnimatableBody3D:
			return false
	return true

# ---------------------------------------------------------------- the things

func _paint(colour: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s%.1f" % [colour.to_html(), glow]
	if not _paints.has(key):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = colour
		paint.roughness = 0.6
		if glow > 0.0:
			paint.emission_enabled = true
			paint.emission = colour
			paint.emission_energy_multiplier = glow
		_paints[key] = paint
	return _paints[key]

func _box(parent: Node3D, at: Vector3, size: Vector3, paint: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = paint
	node.mesh = mesh
	node.position = at
	node.rotation = turn
	parent.add_child(node)
	return node

func _colour() -> Color:
	var palette: Array = LOOKS[look][0]
	return palette[_rng.randi() % palette.size()]

func _ramp(at: Vector3, way: Vector3) -> bool:
	var length: float = RAMP.length
	var width: float = RAMP.width
	var height: float = RAMP.height
	if not _clear(at, way, 16.0, 26.0, width + 1.0, 14.0) or _crosses_route(at, way * length * 0.5, width * 0.5 + 0.8):
		return false
	var body := StaticBody3D.new()
	body.name = "Kicker"
	add_child(body)
	body.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), at)
	# Climbing towards -Z, the lip at the far end.
	var w := width * 0.5
	var l := length * 0.5
	var a := Vector3(-w, -0.05, l)
	var b := Vector3(w, -0.05, l)
	var c := Vector3(w, -0.05, -l)
	var d := Vector3(-w, -0.05, -l)
	var e := Vector3(w, height, -l)
	var f := Vector3(-w, height, -l)
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array([a, b, c, d, e, f])
	shape.shape = hull
	body.add_child(shape)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in [[a, f, e], [a, e, b], [d, c, e], [d, e, f], [a, d, f], [b, e, c], [a, b, c], [a, c, d]]:
		var n: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
		for v: Vector3 in tri:
			st.set_normal(n)
			st.add_vertex(v)
	var wedge := MeshInstance3D.new()
	wedge.mesh = st.commit()
	var steel := _paint(Color(0.17, 0.17, 0.19)).duplicate() as StandardMaterial3D
	steel.metallic = 0.6
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	wedge.material_override = steel
	body.add_child(wedge)
	var tilt := atan2(height, length)
	var colour := _colour()
	for i in 4:
		var k := (i + 0.5) / 4.0
		var centre := Vector3(0, height * k + 0.03, l - length * k)
		for side in [-1.0, 1.0]:
			_box(body, centre + Vector3(side * 0.75, 0, 0), Vector3(1.9, 0.04, 0.45), _paint(Color(1.0, 0.75, 0.05), 0.7), Vector3(tilt, side * 0.5, 0))
	for side in [-1.0, 1.0]:
		_box(body, Vector3(side * w, height * 0.5 + 0.06, 0), Vector3(0.14, 0.14, sqrt(length * length + height * height)), _paint(colour, 3.0), Vector3(tilt, 0, 0))
	_box(body, Vector3(0, height + 0.02, -l), Vector3(width, 0.14, 0.14), _paint(colour, 3.5))
	_taken.append([at, 14.0])
	ramps += 1
	return true

# Its back end is a wall: it must not stand across a line that bots drive or walk.
func _crosses_route(at: Vector3, half: Vector3, reach: float) -> bool:
	for pair in [["vehicle_nodes", "vehicle_edges"], ["nav_nodes", "nav_edges"]]:
		var nodes: Dictionary = info.get(pair[0], {})
		for edge in info.get(pair[1], []):
			if not nodes.has(str(edge[0])) or not nodes.has(str(edge[1])):
				continue
			var near := Geometry3D.get_closest_points_between_segments(at - half, at + half, nodes[str(edge[0])], nodes[str(edge[1])])
			if near[0].distance_to(near[1]) < reach:
				return true
	return false

func _pad(at: Vector3, way: Vector3) -> bool:
	if not _clear(at, way, 4.0, 10.0, 4.0, 5.0):
		return false
	var node := Node3D.new()
	add_child(node)
	node.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), at)
	var glow := _paint(Color(0.2, 1.0, 0.75), 3.0)
	_box(node, Vector3(0, 0.02, 0), Vector3(4.0, 0.03, 5.6), _paint(Color(0.03, 0.09, 0.09)))
	for i in 3:
		for side in [-1.0, 1.0]:
			_box(node, Vector3(side * 0.8, 0.06, 1.7 - i * 1.7), Vector3(2.0, 0.05, 0.4), glow, Vector3(0, -side * 0.62, 0))
	pads.append({"pos": at, "way": way, "cool": 0.0})
	_taken.append([at, 5.0])
	return true

func _crates(at: Vector3, way: Vector3) -> bool:
	if not _clear(at, way, 2.0, 2.0, 2.6, 2.6):
		return false
	var node := Node3D.new()
	add_child(node)
	node.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), at)
	var wood := _paint(Color(0.45, 0.3, 0.15))
	var band := _paint(Color(0.2, 0.13, 0.08))
	for spot in [Vector3(-0.62, 0.55, 0), Vector3(0.62, 0.55, 0.1), Vector3(0.0, 0.55, -1.1), Vector3(0.0, 1.66, 0.0)]:
		var turn := Vector3(0, _rng.randf_range(-0.3, 0.3), 0)
		_box(node, spot, Vector3.ONE * 1.1, wood, turn)
		for y in [-0.42, 0.42]:
			_box(node, spot + Vector3(0, y, 0), Vector3(1.14, 0.14, 1.14), band, turn)
	props.append({"node": node, "pos": at, "barrel": false, "gone": 0.0})
	_taken.append([at, 2.6])
	return true

func _barrels(at: Vector3, way: Vector3) -> bool:
	if not _clear(at, way, 2.0, 2.0, 2.4, 2.4):
		return false
	var node := Node3D.new()
	add_child(node)
	node.global_position = at
	var red := _paint(Color(0.55, 0.05, 0.03))
	var hot := _paint(Color(1.0, 0.75, 0.05), 2.0)
	for spot in [Vector3(0, 0, 0), Vector3(0.9, 0, 0.35), Vector3(0.3, 0, -0.85)]:
		for part in [[0.42, 1.2, 0.6, red], [0.435, 0.14, 0.82, hot], [0.435, 0.1, 0.3, hot]]:
			var drum := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = part[0]
			mesh.bottom_radius = part[0]
			mesh.height = part[1]
			mesh.radial_segments = 14
			mesh.material = part[3]
			drum.mesh = mesh
			drum.position = spot + Vector3(0, part[2], 0)
			node.add_child(drum)
	props.append({"node": node, "pos": at, "barrel": true, "gone": 0.0})
	_taken.append([at, 2.4])
	return true

# A short line of traffic cones along the verge, each its own thing to send flying.
func _cones(at: Vector3, way: Vector3) -> bool:
	if not _clear(at, way, 5.0, 5.0, 1.2, 4.5) or _crosses_route(at, way * 4.0, 1.6):
		return false
	var orange := _paint(Color(0.95, 0.36, 0.05), 0.35)
	var white := _paint(Color(0.92, 0.92, 0.88), 0.5)
	var black := _paint(Color(0.07, 0.07, 0.08))
	for i in 4:
		var mark := Props.begin(self)
		var body := StaticBody3D.new()
		body.name = "Cone"
		add_child(body)
		body.global_position = at + way * (i - 1.5) * 2.4
		var shape := CollisionShape3D.new()
		var round_shape := CylinderShape3D.new()
		round_shape.radius = 0.22
		round_shape.height = 0.74
		shape.shape = round_shape
		shape.position.y = 0.37
		body.add_child(shape)
		_box(body, Vector3(0, 0.03, 0), Vector3(0.52, 0.06, 0.52), black)
		# [bottom radius, top radius, bottom, height, paint]
		for part: Array in [[0.2, 0.135, 0.06, 0.25, orange], [0.135, 0.095, 0.31, 0.16, white], [0.095, 0.025, 0.47, 0.27, orange]]:
			var mesh := CylinderMesh.new()
			mesh.bottom_radius = part[0]
			mesh.top_radius = part[1]
			mesh.height = part[3]
			mesh.radial_segments = 12
			mesh.rings = 1
			mesh.material = part[4]
			var cone := MeshInstance3D.new()
			cone.mesh = mesh
			cone.position.y = float(part[2]) + float(part[3]) * 0.5
			body.add_child(cone)
		Props.end(mark, "cone")
	_taken.append([at, 4.5])
	return true

# Lamps strung over the routes, high above any car without wings.
func _strings(routes: Array) -> void:
	var plan: Array = LOOKS.get(look, [])
	if plan.size() > 2 and not plan[2]:
		return
	var done := 0
	var step := maxi(1, routes.size() / int(WANT.strings))
	for i in range(0, routes.size(), step):
		var a: Vector3 = routes[i][0]
		var b: Vector3 = routes[i][1]
		var mid = _floor(a.lerp(b, 0.5))
		if mid == null:
			continue
		var side := Vector3(b.x - a.x, 0, b.z - a.z).normalized().cross(Vector3.UP)
		var from: Vector3 = mid + side * 10.0 + Vector3.UP * 9.0
		var to: Vector3 = mid - side * 10.0 + Vector3.UP * 9.0
		var colour := _colour()
		for k in 17:
			var t := k / 16.0
			var p := from.lerp(to, t) + Vector3.DOWN * sin(t * PI) * 1.8
			_box(self, p, Vector3(0.24, 0.32, 0.24), _paint(colour, 3.5))
			if k < 16:
				var q := from.lerp(to, (k + 1) / 16.0) + Vector3.DOWN * sin((k + 1) / 16.0 * PI) * 1.8
				var wire := _box(self, Vector3.ZERO, Vector3(0.035, 0.035, p.distance_to(q)), _paint(Color(0.02, 0.02, 0.02)))
				wire.look_at_from_position((p + q) * 0.5 + Vector3.UP * 0.18, q + Vector3.UP * 0.18, Vector3.UP)
		done += 1
		if done >= int(WANT.strings):
			return

func _searchlights(routes: Array) -> void:
	var done := 0
	for i in 60:
		if done >= int(WANT.beams):
			return
		var route: Array = routes[_rng.randi() % routes.size()]
		var side: Vector3 = (route[1] - route[0]).cross(Vector3.UP).normalized()
		var at = _floor((route[0] as Vector3).lerp(route[1], _rng.randf()) + side * 16.0)
		if at == null:
			continue
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.global_position = at
		var cone := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = 0.35
		mesh.top_radius = 5.5
		mesh.height = 70.0
		mesh.cap_top = false
		mesh.cap_bottom = false
		var light := StandardMaterial3D.new()
		var colour := _colour()
		light.albedo_color = Color(colour.r, colour.g, colour.b, 0.07)
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		light.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.material = light
		cone.mesh = mesh
		cone.position.y = 35.0
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(cone)
		_beams.append(pivot)
		done += 1
