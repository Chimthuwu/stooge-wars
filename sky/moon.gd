extends RefCounted
# The moon: a real place hung in the sky, seen from everywhere below. Its top is a
# cratered dome to walk and fight on and its underside is round, so from the ground it
# is simply the moon. It lights itself and no haze touches it.

const TextureFactory = preload("res://texture_factory.gd")
const RADIUS := 140.0
const DOME := 30.0      # how far the walkable top falls away from the middle to the edge
const DEPTH := 110.0    # the round belly below the edge
const GRAVITY := 6.0
const JUMP := 9.0
const AIR_JUMP := 7.5

static var rock: StandardMaterial3D
static var craters: Array = []

static func material() -> StandardMaterial3D:
	if not rock:
		rock = StandardMaterial3D.new()
		rock.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rock.vertex_color_use_as_albedo = true
		rock.albedo_texture = TextureFactory.moon_dust()
		rock.uv1_triplanar = true
		rock.uv1_world_triplanar = true
		rock.uv1_scale = Vector3.ONE / 34.0
		rock.uv1_triplanar_sharpness = 6.0
		rock.cull_mode = BaseMaterial3D.CULL_DISABLED
		rock.disable_fog = true
	return rock

static func _craters() -> Array:
	if craters.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 40961
		while craters.size() < 26:
			var at := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * RADIUS * 0.9
			if at.length() < RADIUS * 0.88:
				craters.append([at, rng.randf_range(7.0, 24.0) if craters.size() > 2 else 36.0])
	return craters

# x: height of the ground below the dome's highest point. y: how dark the spot is.
static func ground(x: float, z: float) -> Vector2:
	var out := Vector2(x, z).length() / RADIUS
	var height := -DOME * out * out
	var shade := 0.0
	for crater in _craters():
		var d: float = Vector2(x, z).distance_to(crater[0]) / crater[1]
		if d < 1.5:
			var deep: float = crater[1] * 0.17
			if d < 1.0:
				height -= deep * (1.0 - d * d)
				shade += (1.0 - d * d) * 0.55
			var lip := maxf(0.0, 1.0 - absf(d - 1.0) * 2.8)
			height += deep * 0.45 * lip * lip
			shade -= lip * 0.28
	return Vector2(height, shade)

# A point standing on the moon whose centre of the top is `apex`.
static func on(apex: Vector3, x: float, z: float, lift: float = 0.0) -> Vector3:
	return apex + Vector3(x, ground(x, z).x + lift, z)

static func build(parent: Node3D, apex: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = apex
	body.set_meta("slick", true)  # no hooking it from below: land on it
	parent.add_child(body)
	var top := _skin(56, 120, func(t: float, angle: float) -> Array:
		var r := t * RADIUS
		var x := sin(angle) * r
		var z := cos(angle) * r
		var here := ground(x, z)
		var normal := Vector3(ground(x - 1.0, z).x - ground(x + 1.0, z).x, 2.0, ground(x, z - 1.0).x - ground(x, z + 1.0).x).normalized()
		var lit := clampf(normal.dot(Vector3(-0.55, 0.6, 0.58).normalized()), 0.0, 1.0)
		var color := Color(0.1, 0.07, 0.14).lerp(Color(0.5, 0.48, 0.42), pow(lit, 1.4))
		return [Vector3(x, here.x, z), color.darkened(clampf(here.y, 0.0, 0.6)).lightened(clampf(-here.y, 0.0, 0.35))])
	var belly := _skin(30, 120, func(t: float, angle: float) -> Array:
		var turn := (1.0 - t) * PI * 0.5
		var normal := Vector3(sin(angle) * cos(turn), -sin(turn), cos(angle) * cos(turn))
		var at := Vector3(normal.x * RADIUS, -DOME + normal.y * DEPTH, normal.z * RADIUS)
		var lit := clampf(normal.dot(Vector3(-0.8, -0.25, 0.55).normalized()) * 0.75 + 0.4, 0.0, 1.0)
		# Seas: the dark patches that make it read as the moon from far off.
		var seas := 0.0
		for sea in [[Vector3(-0.5, -0.5, 0.7), 0.5], [Vector3(0.3, -0.8, 0.5), 0.35], [Vector3(-0.85, -0.5, -0.1), 0.4],
				[Vector3(0.6, -0.4, -0.7), 0.55], [Vector3(-0.1, -0.3, 0.95), 0.25], [Vector3(0.9, -0.35, 0.25), 0.3]]:
			seas += smoothstep(sea[1], sea[1] * 0.4, normal.distance_to(sea[0].normalized()) + sin(angle * 9.0 + turn * 13.0) * 0.07)
		var color := Color(0.14, 0.09, 0.19).lerp(Color(0.75, 0.76, 0.62), lit)
		return [at, color.darkened(clampf(seas * 0.42, 0.0, 0.5))])
	for mesh in [top, belly]:
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.material_override = material()
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(visual)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(mesh.get_faces())
		shape.backface_collision = true
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)

# A round walkable body like the moon, for the planets (sky/space.gd). `height` takes
# (x, z) from the middle and gives the ground below the apex; `paint` takes (x, z) and
# gives the top's colour; `under` takes (normal, angle) and gives the belly's.
static func globe(parent: Node3D, apex: Vector3, radius: float, depth: float, height: Callable, paint: Callable, under: Callable) -> void:
	var body := StaticBody3D.new()
	body.position = apex
	body.set_meta("slick", true)
	parent.add_child(body)
	var rim: float = height.call(0.0, radius)
	var top := _skin(26, 72, func(t: float, angle: float) -> Array:
		var x := sin(angle) * t * radius
		var z := cos(angle) * t * radius
		return [Vector3(x, height.call(x, z), z), paint.call(x, z)])
	var belly := _skin(16, 72, func(t: float, angle: float) -> Array:
		var turn := (1.0 - t) * PI * 0.5
		var normal := Vector3(sin(angle) * cos(turn), -sin(turn), cos(angle) * cos(turn))
		# The edge meets the top exactly, however lumpy it is.
		var edge: float = height.call(sin(angle) * radius, cos(angle) * radius)
		var y := lerpf(rim, edge, t * t * t) + normal.y * depth
		return [Vector3(normal.x * radius, y, normal.z * radius), under.call(normal, angle)])
	for mesh in [top, belly]:
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		visual.material_override = material()
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(visual)
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(mesh.get_faces())
		shape.backface_collision = true
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)

# A surface of rings from the middle (t = 0) to the edge (t = 1).
static func _skin(rings: int, around: int, point: Callable) -> ArrayMesh:
	var places := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for i in rings + 1:
		for j in around + 1:
			var made: Array = point.call(float(i) / rings, TAU * j / around)
			places.append(made[0])
			colors.append(made[1])
	for i in rings:
		for j in around:
			var a := i * (around + 1) + j
			var b := a + around + 1
			order.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
