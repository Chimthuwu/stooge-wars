extends RefCounted
# What leaves the guns: flames, muzzle blasts, tracers, pellets, flying blades, grenades, mines and
# energy balls. Pictures only; nothing here hurts anything.

const Kit := preload("res://gun_kit.gd")

const FLAME_HOLD := 0.14     # a jet lasts this long past the last puff of fuel
const TRACER_SPEED := 150.0
const TRACER_LENGTH := 4.0

var game
var _flames := {}            # key -> {node, left}
var _tracers: Array = []
var _meshes := {}
var _textures := {}
var _mats := {}

func setup(owner) -> void:
	game = owner

func reset() -> void:
	for data in _flames.values():
		if is_instance_valid(data.node):
			data.node.queue_free()
	_flames.clear()
	for t in _tracers:
		if is_instance_valid(t.node):
			t.node.queue_free()
	_tracers.clear()

func update(delta: float) -> void:
	for key in _flames.keys():
		var data: Dictionary = _flames[key]
		if not is_instance_valid(data.node):
			_flames.erase(key)
			continue
		data.left -= delta
		var live: bool = data.left > 0.0
		for child in data.node.get_children():
			if child is CPUParticles3D:
				child.emitting = live
			elif child is OmniLight3D:
				child.light_energy = randf_range(1.6, 3.2) if live else 0.0
		if data.left < -0.8:   # the last smoke has gone
			data.node.queue_free()
			_flames.erase(key)
	for i in range(_tracers.size() - 1, -1, -1):
		var t: Dictionary = _tracers[i]
		if not is_instance_valid(t.node):
			_tracers.remove_at(i)
			continue
		t.gone += TRACER_SPEED * delta
		var head: float = minf(t.gone, t.length)
		var tail: float = maxf(0.0, t.gone - TRACER_LENGTH)
		if tail >= head:
			t.node.queue_free()
			_tracers.remove_at(i)
			continue
		_span(t.node, t.from + t.way * tail, t.from + t.way * head, t.width)

# ---------------------------------------------------------------- textures and materials

# A soft ragged puff, the grain of every flame and smoke particle.
func _puff() -> Texture2D:
	if not _textures.has("puff"):
		var noise := FastNoiseLite.new()
		noise.seed = 4
		noise.frequency = 0.07
		noise.fractal_octaves = 3
		var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				var n := noise.get_noise_2d(x, y)
				var a := clampf((1.0 - d - maxf(0.0, -n) * 0.9) * 1.6 + n * 0.5 * (1.0 - d), 0.0, 1.0)
				if d > 0.98:
					a = 0.0
				image.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
		_textures.puff = ImageTexture.create_from_image(image)
	return _textures.puff

func _particle_material(additive: bool) -> StandardMaterial3D:
	var key := "fire" if additive else "smoke"
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _puff()
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

func _glowing(colour: Color) -> StandardMaterial3D:
	var key := "add" + colour.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = colour
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

func _solid(colour: Color, metal := 0.8, rough := 0.35, lit := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var key := "solid" + colour.to_html() + lit.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = colour
		m.metallic = metal
		m.roughness = rough
		if energy > 0.0:
			m.emission_enabled = true
			m.emission = lit
			m.emission_energy_multiplier = energy
		_mats[key] = m
	return _mats[key]

func _part(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

# ---------------------------------------------------------------- flame

func _ramp(stops: Array) -> Gradient:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var colours := PackedColorArray()
	for stop in stops:
		offsets.append(stop[0])
		colours.append(stop[1])
	g.offsets = offsets
	g.colors = colours
	return g

func _jet(amount: int, life: float, speed: float, spread: float, size: float, additive: bool, stops: Array, grow: Array) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = _particle_material(additive)
	p.mesh = quad
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.FORWARD
	p.spread = spread
	p.initial_velocity_min = speed * 0.75
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.7
	p.damping_max = speed * 1.1
	p.gravity = Vector3(0, 2.6, 0)     # fire climbs
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.color_ramp = _ramp(stops)
	var curve := Curve.new()
	curve.max_value = 3.0
	for point in grow:
		curve.add_point(Vector2(point[0], point[1]))
	p.scale_amount_curve = curve
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.25
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

# One jet per shooter, kept alive while it is being fed. `key` is the shooter.
func flame(key, muzzle: Vector3, forward: Vector3) -> void:
	var data: Dictionary = _flames.get(key, {})
	if data.is_empty() or not is_instance_valid(data.node):
		var node := Node3D.new()
		node.name = "FlameJet"
		# The white-blue root, the body of the fire, and the soot it turns into.
		node.add_child(_jet(30, 0.13, 17.0, 3.5, 0.26, true,
			[[0.0, Color(0.3, 0.45, 1.0, 0.8)], [0.35, Color(1.0, 0.75, 0.3, 0.55)], [1.0, Color(1.0, 0.4, 0.05, 0.0)]], [[0.0, 0.3], [1.0, 1.2]]))
		node.add_child(_jet(130, 0.46, 30.0, 8.0, 0.5, true,
			[[0.0, Color(1.0, 0.8, 0.4, 0.0)], [0.08, Color(1.0, 0.6, 0.12, 0.42)], [0.45, Color(0.95, 0.26, 0.02, 0.38)], [0.75, Color(0.55, 0.06, 0.01, 0.25)], [1.0, Color(0.2, 0.02, 0.0, 0.0)]], [[0.0, 0.25], [0.5, 1.3], [1.0, 2.4]]))
		node.add_child(_jet(36, 0.75, 15.0, 12.0, 0.8, false,
			[[0.0, Color(0.1, 0.08, 0.07, 0.0)], [0.35, Color(0.12, 0.1, 0.09, 0.0)], [0.6, Color(0.1, 0.09, 0.08, 0.34)], [1.0, Color(0.14, 0.13, 0.13, 0.0)]], [[0.0, 0.4], [1.0, 2.6]]))
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.52, 0.14)
		light.omni_range = 9.0
		light.position = Vector3(0, 0, -2.6)
		node.add_child(light)
		game.add_child(node)
		data = {"node": node, "left": 0.0}
		_flames[key] = data
	data.left = FLAME_HOLD
	var way := forward.normalized()
	data.node.global_position = muzzle
	data.node.look_at(muzzle + way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)

# A body alight: flames licking up it, smoke above, and their light. Origin at the feet.
func burning_body() -> Node3D:
	var node := Node3D.new()
	node.name = "Burning"
	var fire := _jet(40, 0.55, 1.6, 14.0, 0.38, true,
		[[0.0, Color(1.0, 0.7, 0.25, 0.0)], [0.15, Color(1.0, 0.52, 0.06, 0.55)], [0.55, Color(0.85, 0.17, 0.01, 0.45)], [1.0, Color(0.3, 0.02, 0.0, 0.0)]], [[0.0, 0.7], [0.4, 1.2], [1.0, 0.3]])
	var smoke := _jet(14, 1.1, 1.2, 16.0, 0.5, false,
		[[0.0, Color(0.1, 0.09, 0.08, 0.0)], [0.3, Color(0.1, 0.09, 0.08, 0.35)], [1.0, Color(0.15, 0.14, 0.14, 0.0)]], [[0.0, 0.5], [1.0, 1.8]])
	smoke.position.y = 1.5
	fire.position.y = 0.65
	for p in [fire, smoke]:
		p.direction = Vector3.UP
		p.gravity = Vector3(0, 2.2, 0)
		p.damping_min = 0.0
		p.damping_max = 0.3
		p.angle_min = -25.0
		p.angle_max = 25.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.24, 0.55 if p == fire else 0.1, 0.24)
		node.add_child(p)
		p.emitting = true
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.12)
	light.light_energy = 0.7
	light.omni_range = 4.0
	light.position = Vector3(0, 2.2, 0)
	node.add_child(light)
	game.add_child(node)
	return node

# ---------------------------------------------------------------- muzzle blast and tracers

# The bark of a shotgun or flak cannon: a flare, a cone of burning grains and the smoke after.
func blast(muzzle: Vector3, forward: Vector3, big := false) -> void:
	var node := Node3D.new()
	node.name = "MuzzleBlast"
	game.add_child(node)
	node.global_position = muzzle + forward * 0.12
	node.look_at(node.global_position + forward, Vector3.UP if absf(forward.y) < 0.98 else Vector3.RIGHT)
	var flare := _jet(16, 0.09, 9.0, 16.0, 0.34 if big else 0.27, true,
		[[0.0, Color(1.0, 0.95, 0.75, 1.0)], [0.5, Color(1.0, 0.55, 0.12, 0.8)], [1.0, Color(0.6, 0.12, 0.0, 0.0)]], [[0.0, 0.5], [1.0, 1.6]])
	var grains := _jet(22 if big else 16, 0.22, 24.0, 13.0, 0.055, true,
		[[0.0, Color(1.0, 0.9, 0.55, 1.0)], [1.0, Color(1.0, 0.35, 0.05, 0.0)]], [[0.0, 1.0], [1.0, 0.4]])
	grains.gravity = Vector3(0, -9, 0)
	var smoke := _jet(10, 0.7, 4.0, 14.0, 0.3, false,
		[[0.0, Color(0.5, 0.47, 0.43, 0.0)], [0.15, Color(0.42, 0.4, 0.37, 0.3)], [1.0, Color(0.3, 0.29, 0.28, 0.0)]], [[0.0, 0.6], [1.0, 2.6]])
	for p in [flare, grains, smoke]:
		p.one_shot = true
		p.explosiveness = 0.92
		node.add_child(p)
		p.emitting = true
	node.create_tween().tween_callback(node.queue_free).set_delay(1.0)

# A streak that travels: a tapered needle, bright at its head.
func tracer(from: Vector3, to: Vector3, colour: Color, width := 0.014, nail := false) -> void:
	var length := from.distance_to(to)
	if length < 0.3:
		return
	var node := Node3D.new()
	node.name = "Tracer"
	for spec in [[2.2, Color(colour.lightened(0.55), 0.95)], [6.0, Color(colour, 0.3)]]:
		var cone := CylinderMesh.new()
		cone.top_radius = spec[0]
		cone.bottom_radius = 0.0
		cone.height = 1.0
		cone.radial_segments = 5
		cone.rings = 1
		cone.cap_bottom = false
		var mesh := _part(node, cone, _glowing(spec[1]))
		mesh.rotation.x = -PI * 0.5   # the wide end leads
	game.add_child(node)
	# The head: a hot bead, and for the nail guns a steel nail that visibly flies.
	var head := Node3D.new()
	node.add_child(head)
	head.position.z = -0.5
	var t := {"head": head, "node": node, "from": from, "way": from.direction_to(to), "length": length, "gone": TRACER_LENGTH * 0.5, "width": width}
	_tracers.append(t)
	var bead: MeshInstance3D = game._sprite_quad(head, "glow", Vector2.ONE * 0.3)
	(bead.material_override as StandardMaterial3D).albedo_color = Color(colour, 0.9)
	if nail:
		var shank := CylinderMesh.new()
		shank.top_radius = 0.018
		shank.bottom_radius = 0.0
		shank.height = 0.3
		shank.radial_segments = 6
		_part(head, shank, _solid(Color(0.85, 0.83, 0.78), 0.95, 0.25, colour, 0.5)).rotation.x = -PI * 0.5
		var cap := CylinderMesh.new()
		cap.top_radius = 0.04
		cap.bottom_radius = 0.04
		cap.height = 0.016
		cap.radial_segments = 8
		_part(head, cap, _solid(Color(0.85, 0.83, 0.78), 0.95, 0.25), Vector3(0, 0, 0.15)).rotation.x = PI * 0.5
	_span(node, from, from + t.way * minf(t.gone, length), width)

func _span(node: Node3D, a: Vector3, b: Vector3, width: float) -> void:
	var length := maxf(0.05, a.distance_to(b))
	var way := (b - a) / length
	node.global_position = (a + b) * 0.5
	node.look_at(b + way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
	node.scale = Vector3(width, width, length)
	var head := node.get_child(node.get_child_count() - 1) as Node3D
	if head and head.get_class() == "Node3D":
		head.scale = Vector3(1.0 / width, 1.0 / width, 1.0 / length)   # the head keeps its own size

# ---------------------------------------------------------------- blades, grenades, mines, balls

# The blade that is in the gun (10 sawblade, 12 glaive), with the smear of its spin round it.
func blade(kind: int, size: float) -> Node3D:
	var node := Node3D.new()
	# Flat, like the blade in the gun and like the glaive coming home: it travels edge-on to its path
	# and never banks. (It used to be tipped up 20 degrees, which looked wrong going out.)
	var tilt := Node3D.new()
	node.add_child(tilt)
	var disc := _part(tilt, Kit.disc_mesh(kind), null)
	disc.scale = Vector3(size, size, size)
	disc.tree_entered.connect(func():
		var spin := disc.create_tween().set_loops()
		spin.tween_property(disc, "rotation:y", TAU, 0.16).from(0.0), CONNECT_ONE_SHOT)
	var rim := TorusMesh.new()
	var reach := (0.174 if kind == 10 else 0.15) * size
	rim.inner_radius = reach * 0.86
	rim.outer_radius = reach * 1.02
	rim.rings = 28
	rim.ring_segments = 6
	var colour: Color = Kit.EXTRA_COLOURS[kind - 5]
	var smear := _part(tilt, rim, _glowing(Color(colour, 0.22)))
	smear.scale = Vector3(1, 0.18, 1)
	return node

# A flying disc faces the way it is going; its own spin is the tween inside it.
func aim_disc(node: Node3D, way: Vector3) -> void:
	var flat := Vector3(way.x, 0, way.z)
	if flat.length_squared() > 0.01:
		node.look_at(node.global_position + flat, Vector3.UP)

func _ball(radius: float, colour: Color, halo: float) -> Node3D:
	var node := Node3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	_part(node, sphere, _glowing(Color(colour.lightened(0.7), 1.0))).scale = Vector3.ONE * 0.55
	_part(node, sphere, _glowing(Color(colour, 0.35)))
	var quad: MeshInstance3D = game._sprite_quad(node, "glow", Vector2.ONE * radius * halo)
	(quad.material_override as StandardMaterial3D).albedo_color = Color(colour, 0.75)
	# Arcs circling it.
	for i in 2:
		var ring := TorusMesh.new()
		ring.inner_radius = radius * 1.12
		ring.outer_radius = radius * 1.2
		ring.rings = 18
		ring.ring_segments = 4
		var arc := _part(node, ring, _glowing(Color(colour.lightened(0.3), 0.6)))
		arc.rotation = Vector3(1.1 + i * 1.2, i * 1.7, 0.4)
		var spin := arc.create_tween().set_loops()
		spin.tween_property(arc, "rotation:y", arc.rotation.y + TAU, 0.45 + 0.2 * i).from(arc.rotation.y)
	return node

func _grenade() -> Node3D:
	var node := Node3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.11
	body.height = 0.3
	body.radial_segments = 12
	body.rings = 4
	_part(node, body, _solid(Color(0.2, 0.23, 0.15), 0.7, 0.4))
	for y in [-0.055, 0.055]:
		var band := CylinderMesh.new()
		band.top_radius = 0.118
		band.bottom_radius = 0.118
		band.height = 0.02
		band.radial_segments = 12
		_part(node, band, _solid(Color(0.55, 0.42, 0.18), 0.9, 0.3), Vector3(0, y, 0))
	var cap := BoxMesh.new()
	cap.size = Vector3(0.08, 0.06, 0.08)
	_part(node, cap, _solid(Color(0.1, 0.1, 0.1)), Vector3(0, 0.17, 0))
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.232, 0.025, 0.03)
	_part(node, lamp, _solid(Color(1.0, 0.4, 0.05), 0.0, 0.5, Color(1.0, 0.4, 0.05), 3.0))
	return node

# A limpet mine: a squat armoured puck with claws and a lamp.
func _mine() -> Node3D:
	var node := Node3D.new()
	var puck := CylinderMesh.new()
	puck.top_radius = 0.11
	puck.bottom_radius = 0.17
	puck.height = 0.11
	puck.radial_segments = 8
	_part(node, puck, _solid(Color(0.2, 0.2, 0.19), 0.8, 0.4))
	for i in 4:
		var claw := BoxMesh.new()
		claw.size = Vector3(0.04, 0.035, 0.12)
		var a := TAU * i / 4.0 + PI * 0.25
		var leg := _part(node, claw, _solid(Color(0.6, 0.55, 0.4), 0.9, 0.3), Vector3(sin(a) * 0.18, -0.035, cos(a) * 0.18))
		leg.rotation = Vector3(0.35, a, 0)
	var dome := SphereMesh.new()
	dome.radius = 0.055
	dome.height = 0.11
	dome.radial_segments = 8
	dome.rings = 4
	_part(node, dome, _solid(Color(1.0, 0.75, 0.05), 0.0, 0.3, Color(1.0, 0.7, 0.05), 3.0), Vector3(0, 0.06, 0))
	return node

# Whatever extras.gd throws, by the name it throws it under.
func thrown(kind: String) -> Node3D:
	match kind:
		"saw":
			return blade(10, 2.3)
		"saw_denial":
			return blade(10, 3.2)
		"glaive":
			return blade(12, 3.5)
		"grenade":
			return _grenade()
		"sticky":
			return _mine()
		"plasma":
			return _ball(0.5, Color(0.45, 0.95, 0.25), 4.0)
		_:
			return _ball(0.18, Color(0.55, 1.0, 0.3), 4.5)

# A shard of torn, still-hot metal and the streak it leaves; -z is the way it flies.
func shard() -> Node3D:
	if not _meshes.has("shard"):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p := [Vector3(0, 0, -0.09), Vector3(0.05, -0.012, 0.02), Vector3(-0.035, -0.025, 0.035), Vector3(-0.008, 0.045, 0.012), Vector3(0.012, 0.005, 0.075)]
		for face in [[0, 1, 3], [0, 3, 2], [0, 2, 1], [4, 3, 1], [4, 2, 3], [4, 1, 2]]:
			for index in face:
				tool.add_vertex(p[index])
		tool.generate_normals()
		_meshes.shard = tool.commit()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.035
		cone.height = 0.75
		cone.radial_segments = 5
		cone.rings = 1
		cone.cap_bottom = false
		_meshes.streak = cone
	var node := Node3D.new()
	var chip := _part(node, _meshes.shard, _solid(Color(0.45, 0.4, 0.36), 0.85, 0.35, Color(1.0, 0.4, 0.06), 2.2))
	chip.name = "Chip"
	var streak := _part(node, _meshes.streak, _glowing(Color(1.0, 0.55, 0.12, 0.55)), Vector3(0, 0, 0.4))
	streak.rotation.x = PI * 0.5   # the point trails behind
	return node

# A finned rocket with its motor burning and the smoke it leaves; -z is the way it flies.
func rocket(alt: bool) -> Node3D:
	var node := Node3D.new()
	var model := Node3D.new()
	model.scale = Vector3.ONE * (1.45 if alt else 1.1)
	node.add_child(model)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.075
	tube.bottom_radius = 0.075
	tube.height = 0.42
	tube.radial_segments = 10
	_part(model, tube, _solid(Color(0.25, 0.28, 0.2), 0.6, 0.45)).rotation.x = -PI * 0.5
	var nose := CylinderMesh.new()
	nose.top_radius = 0.0
	nose.bottom_radius = 0.085
	nose.height = 0.17
	nose.radial_segments = 10
	var warhead := Color(1.0, 0.15, 0.45) if alt else Color(0.85, 0.3, 0.08)
	_part(model, nose, _solid(warhead, 0.3, 0.4, warhead, 0.7), Vector3(0, 0, -0.295)).rotation.x = -PI * 0.5
	var band := CylinderMesh.new()
	band.top_radius = 0.082
	band.bottom_radius = 0.082
	band.height = 0.04
	_part(model, band, _solid(Color(0.95, 0.7, 0.1), 0.5, 0.4), Vector3(0, 0, -0.17)).rotation.x = -PI * 0.5
	for i in 4:
		var fin := BoxMesh.new()
		fin.size = Vector3(0.012, 0.11, 0.13)
		var a := TAU * i / 4.0 + PI * 0.25
		_part(model, fin, _solid(Color(0.55, 0.53, 0.48), 0.8, 0.35), Vector3(sin(a) * 0.11, cos(a) * 0.11, 0.17)).rotation.z = -a
	var burn := _jet(40, 0.11, 5.0, 6.0, 0.24, true,
		[[0.0, Color(1.0, 0.95, 0.75, 1.0)], [0.4, Color(1.0, 0.55, 0.1, 0.8)], [1.0, Color(0.7, 0.1, 0.0, 0.0)]], [[0.0, 1.1], [1.0, 0.3]])
	var smoke := _jet(48, 0.8, 1.2, 25.0, 0.3, false,
		[[0.0, Color(0.55, 0.5, 0.45, 0.0)], [0.12, Color(0.5, 0.47, 0.44, 0.4)], [1.0, Color(0.28, 0.27, 0.27, 0.0)]], [[0.0, 0.5], [1.0, 2.4]])
	for p in [burn, smoke]:
		p.direction = Vector3.BACK
		p.position.z = 0.26
		p.gravity = Vector3(0, 0.8, 0)
		node.add_child(p)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.15)
	light.light_energy = 2.2
	light.omni_range = 6.0
	light.position.z = 0.35
	node.add_child(light)
	return node

# What a bot's shot looks like, by the gun it fires. An empty node is filled.
func dress_bot_shot(bolt: Node3D, gun: int) -> bool:
	match gun:
		1:
			bolt.add_child(rocket(false))
		10:
			bolt.add_child(blade(10, 2.0))
		12:
			bolt.add_child(blade(12, 3.0))
		2, 16:
			var bit := shard()
			bit.scale = Vector3.ONE * 1.3
			bolt.add_child(bit)
		8, 13:
			bolt.add_child(_grenade())
		11:
			bolt.add_child(_mine())
		9:
			bolt.add_child(_ball(0.28, Color(0.45, 0.95, 0.25), 4.0))
		4:
			bolt.add_child(_ball(0.09, Color(1.0, 0.6, 0.1), 6.0))
		19:
			bolt.add_child(_ball(0.16, Color(0.4, 1.0, 0.7), 4.0))
		20:
			bolt.add_child(_ball(0.16, Color(0.55, 0.85, 1.0), 4.0))
		_:
			return false
	return true
