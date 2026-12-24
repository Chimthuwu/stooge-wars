extends Node3D
# Things moving in the distance (horizon/profiles.gd `life`): airliners crossing high with their navigation
# lights and strobes, helicopters circling the far city with a searchlight, ships along the horizon, trains on
# the far viaducts, flocks wheeling over the land, searchlights sweeping the cloud. They are scenery, not
# entities: nothing collides, nothing is sent over the network, and each picks its next route from its
# own seeded generator, so they never fall into step with each other.

const Bag := preload("res://horizon/bag.gd")
const Scenery := preload("res://horizon/scenery.gd")
const BEAM_SHADER := preload("res://horizon/beam.gdshader")
const BIRD_SHADER := preload("res://horizon/bird.gdshader")

var owner_node
var ctx: Dictionary
var spec: Dictionary
var rng := RandomNumberGenerator.new()
var planes: Array = []
var helis: Array = []
var ships: Array = []
var trains: Array = []
var flocks: Array = []
var lights: Array = []
var beam_material: ShaderMaterial
var bird_material: ShaderMaterial
var bird_node: MultiMeshInstance3D
var night := 0.0

func setup(owner, context: Dictionary, life: Dictionary, far_material: Material) -> void:
	owner_node = owner
	ctx = context
	spec = life
	rng.seed = hash([ctx.seed, "life"])
	beam_material = ShaderMaterial.new()
	beam_material.shader = BEAM_SHADER
	if life.has("beam"):
		var c: Color = life.beam
		beam_material.set_shader_parameter("colour", Vector3(c.r, c.g, c.b))
	var plane_mesh := _plane_mesh()
	for i in life.get("aircraft", 0):
		var node := _instance(plane_mesh, far_material, "Aircraft")
		var plane := {"node": node, "from": Vector3.ZERO, "to": Vector3.ZERO, "t": 1.0, "speed": 1.0, "rest": rng.randf_range(0.0, 30.0)}
		planes.append(plane)
	var heli_mesh := _heli_mesh()
	for i in life.get("helicopters", 0):
		var node := _instance(heli_mesh, far_material, "Helicopter")
		var beam := _beam(260.0, 0.07)
		node.add_child(beam)
		beam.rotation = Vector3(-1.05, 0.0, 0.0)
		var bearing := rng.randf() * TAU
		var dist := Scenery._edge(ctx, bearing) + rng.randf_range(200.0, 900.0)
		helis.append({"node": node, "beam": beam, "middle": Scenery._polar(ctx, bearing, dist, rng.randf_range(110.0, 220.0)),
			"r": rng.randf_range(120.0, 320.0), "a": rng.randf() * TAU, "w": rng.randf_range(0.05, 0.12) * (1.0 if rng.randf() < 0.5 else -1.0), "sweep": rng.randf() * TAU})
	var ship_mesh := _ship_mesh(life.get("ship_colour", Color("2a2c30")))
	for i in life.get("ships", 0):
		var node := _instance(ship_mesh, far_material, "Ship")
		ships.append({"node": node, "lane": i})
		_ship_route(ships[-1], true)
	for line_key in owner.get_meta_list():
		if String(line_key).begins_with("rail_") and life.get("trains", 0) > trains.size():
			var line: PackedVector3Array = owner.get_meta(line_key)
			trains.append(_train(line, far_material))
	if life.get("birds", 0) > 0:
		_birds(life.birds, life.get("bird_colour", Color(0.08, 0.08, 0.09)))
	for i in life.get("searchlights", 0):
		var bearing := rng.randf() * TAU
		if spec.has("search_arcs"):
			for tries in 12:
				if Scenery._in_arc({"arcs": spec.search_arcs}, bearing) > 0.5:
					break
				bearing = rng.randf() * TAU
		var at := Scenery._polar(ctx, bearing, Scenery._edge(ctx, bearing) + rng.randf_range(250.0, 1300.0), 2.0)
		var beam := _beam(1400.0, 0.06)
		beam.position = at
		add_child(beam)
		lights.append({"node": beam, "phase": rng.randf() * TAU, "rate": rng.randf_range(0.05, 0.14), "tilt": rng.randf_range(0.35, 0.8)})

func _instance(mesh: Mesh, material: Material, label: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 200.0
	add_child(node)
	return node

# An airliner pointing down -Z: fuselage, wings, tail, and its lights.
func _plane_mesh() -> Mesh:
	var bag = Bag.new()
	var body := Color(0.55, 0.56, 0.6)
	bag.bar(Vector3(0, 0, 22), Vector3(0, 0, -22), 4.2, body)
	bag.bar(Vector3(-19, -0.6, 2), Vector3(19, -0.6, 2), 1.0, body)
	bag.quad(Vector3(-19, -0.6, 5), Vector3(19, -0.6, 5), Vector3(2, -0.6, -6), Vector3(-2, -0.6, -6), body, Bag.GROUND)
	bag.bar(Vector3(0, 0, 19), Vector3(0, 8, 22), 1.0, body)
	bag.lamp(Vector3(-19.5, -0.6, 3), Color(1.0, 0.1, 0.08), Bag.LAMP, 0.0)
	bag.lamp(Vector3(19.5, -0.6, 3), Color(0.1, 1.0, 0.3), Bag.LAMP, 0.0)
	bag.lamp(Vector3(0, 8.5, 22.5), Color(1.0, 1.0, 1.0), Bag.STROBE, 0.3)
	bag.lamp(Vector3(-19.5, -0.6, 3.5), Color(1.0, 1.0, 1.0), Bag.STROBE, 0.0)
	bag.lamp(Vector3(19.5, -0.6, 3.5), Color(1.0, 1.0, 1.0), Bag.STROBE, 0.0)
	bag.lamp(Vector3(0, 2.6, 0), Color(1.0, 0.12, 0.06), Bag.BEACON, 0.5)
	return bag.mesh()

func _heli_mesh() -> Mesh:
	var bag = Bag.new()
	var body := Color(0.2, 0.21, 0.24)
	bag.box(Vector3(0, -1.5, 0), 3.0, 7.0, 3.0, 0.0, body, Bag.GROUND)
	bag.bar(Vector3(0, 0, 3.0), Vector3(0, 0.8, 11.0), 0.8, body)
	bag.bar(Vector3(-6, 1.9, 0), Vector3(6, 1.9, 0), 0.3, body)
	bag.bar(Vector3(0, 1.9, -6), Vector3(0, 1.9, 6), 0.3, body)
	bag.lamp(Vector3(0, 1.8, 0), Color(1.0, 0.1, 0.06), Bag.BEACON, 0.2)
	bag.lamp(Vector3(0, -3.1, -3.0), Color(1.0, 1.0, 0.95), Bag.LAMP, 0.0)
	return bag.mesh()

func _ship_mesh(hull: Color) -> Mesh:
	var bag = Bag.new()
	bag.box(Vector3(0, -2, 0), 18.0, 130.0, 9.0, 0.0, hull, Bag.GROUND, 0.0, hull.lightened(0.2))
	bag.box(Vector3(0, 7, 40), 16.0, 22.0, 12.0, 0.0, Color(0.86, 0.85, 0.8), Bag.WALL, 4.0)
	for k in 6:
		bag.box(Vector3(0, 7, -45 + k * 14.0), 15.0, 12.0, 5.0 + (k % 3) * 2.0, 0.0, [Color("8a3a28"), Color("2a5a8a"), Color("aa8a30")][k % 3], Bag.GROUND)
	bag.lamp(Vector3(0, 24, 40), Color(1.0, 1.0, 0.95), Bag.LAMP, 0.0)
	bag.lamp(Vector3(0, 14, -62), Color(1.0, 1.0, 0.95), Bag.LAMP, 0.0)
	bag.lamp(Vector3(-8.5, 19, 42), Color(1.0, 0.1, 0.08), Bag.LAMP, 0.0)
	bag.lamp(Vector3(8.5, 19, 42), Color(0.1, 1.0, 0.3), Bag.LAMP, 0.0)
	return bag.mesh()

func _beam(length: float, spread: float) -> Node3D:
	var cone := CylinderMesh.new()
	cone.top_radius = spread
	cone.bottom_radius = 0.004
	cone.height = 1.0
	cone.radial_segments = 16
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var node := MeshInstance3D.new()
	node.name = "Beam"
	node.mesh = cone
	node.material_override = beam_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The cylinder stands on Y; lay it along -Z from the lamp, `length` long.
	var holder := Node3D.new()
	holder.name = "Searchlight"
	node.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3(length, length, length)), Vector3(0, 0, -length * 0.5))
	holder.add_child(node)
	return holder

func _ship_route(ship: Dictionary, first: bool) -> void:
	var sea: float = spec.get("sea_y", 0.0)
	var arcs: Array = spec.get("sea_arcs", [[0.0, 360.0]])
	var arc: Array = arcs[rng.randi() % arcs.size()]
	var a := deg_to_rad(rng.randf_range(arc[0], arc[1]))
	var dist := Scenery._edge(ctx, a) + rng.randf_range(spec.get("ship_out", [700.0, 2600.0])[0], spec.get("ship_out", [700.0, 2600.0])[1])
	var middle := Scenery._polar(ctx, a, dist)
	middle.y = sea
	var across := Vector3(cos(a), 0, sin(a)) * (1.0 if rng.randf() < 0.5 else -1.0)
	var run := rng.randf_range(1200.0, 2600.0)
	ship.from = middle - across * run * 0.5
	ship.to = middle + across * run * 0.5
	ship.speed = rng.randf_range(5.0, 11.0)
	ship.t = rng.randf() if first else 0.0
	ship.node.position = ship.from.lerp(ship.to, ship.t)
	ship.node.basis = Basis.looking_at(across, Vector3.UP)

func _train(line: PackedVector3Array, material: Material) -> Dictionary:
	var bag = Bag.new()
	bag.box(Vector3(0, 0, 0), 3.2, 20.0, 3.8, 0.0, Color(0.7, 0.72, 0.76), Bag.WALL, 0.0)
	bag.lamp(Vector3(0, 2.0, -10.2), Color(1.0, 0.95, 0.8), Bag.LAMP, 0.0)
	var mesh: Mesh = bag.mesh()
	var cars := []
	for k in 7:
		cars.append(_instance(mesh, material, "Car"))
	var lengths := PackedFloat32Array([0.0])
	for k in line.size() - 1:
		lengths.append(lengths[-1] + line[k].distance_to(line[k + 1]))
	return {"cars": cars, "line": line, "lengths": lengths, "s": rng.randf() * lengths[-1], "dir": 1.0, "speed": rng.randf_range(22.0, 34.0)}

func _along(train: Dictionary, s: float) -> Array:
	var lengths: PackedFloat32Array = train.lengths
	var line: PackedVector3Array = train.line
	s = clampf(s, 0.0, lengths[-1])
	var k := lengths.bsearch(s) - 1
	k = clampi(k, 0, line.size() - 2)
	var t := (s - lengths[k]) / maxf(lengths[k + 1] - lengths[k], 0.01)
	return [line[k].lerp(line[k + 1], t) + Vector3.UP * 2.4, (line[k + 1] - line[k]).normalized()]

func _birds(count: int, colour: Color) -> void:
	bird_material = ShaderMaterial.new()
	bird_material.shader = BIRD_SHADER
	bird_material.set_shader_parameter("colour", Vector3(colour.r, colour.g, colour.b))
	var bag = Bag.new()
	bag.tri(Vector3(0, 0, -0.3), Vector3(-0.9, 0.1, 0.25), Vector3(0, 0, 0.3), colour)
	bag.tri(Vector3(0, 0, -0.3), Vector3(0, 0, 0.3), Vector3(0.9, 0.1, 0.25), colour)
	# The wing tips carry their side in UV.x for the beat.
	bag.uvs[1] = Vector2(1, 0)
	bag.uvs[5] = Vector2(1, 0)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = bag.mesh()
	multi.instance_count = count
	bird_node = MultiMeshInstance3D.new()
	bird_node.name = "Birds"
	bird_node.multimesh = multi
	bird_node.material_override = bird_material
	bird_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bird_node.extra_cull_margin = 2000.0
	add_child(bird_node)
	var per := maxi(1, count / maxi(1, int(spec.get("flocks", 3))))
	for i in count:
		var f := i / per
		while flocks.size() <= f:
			var bearing := rng.randf() * TAU
			var dist := Scenery._edge(ctx, bearing) + rng.randf_range(spec.get("bird_out", [60.0, 500.0])[0], spec.get("bird_out", [60.0, 500.0])[1])
			flocks.append({"middle": Scenery._polar(ctx, bearing, dist, rng.randf_range(spec.get("bird_y", [40.0, 160.0])[0], spec.get("bird_y", [40.0, 160.0])[1])),
				"r": rng.randf_range(40.0, 140.0), "w": rng.randf_range(0.08, 0.2) * (1.0 if rng.randf() < 0.5 else -1.0), "a": rng.randf() * TAU, "size": float(spec.get("bird_size", 1.6))})
		multi.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))

func light(haze: Color, dark: float, _sun_dir: Vector3, _sun: Color) -> void:
	night = dark
	beam_material.set_shader_parameter("night", dark)
	if bird_material:
		bird_material.set_shader_parameter("haze", Vector3(haze.r, haze.g, haze.b))

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for plane in planes:
		var node: MeshInstance3D = plane.node
		if plane.t >= 1.0:
			plane.rest -= delta
			node.visible = false
			if plane.rest <= 0.0:
				var a := rng.randf() * TAU
				var reach := float(spec.get("air_reach", 3400.0))
				var high := rng.randf_range(spec.get("air_y", [500.0, 1400.0])[0], spec.get("air_y", [500.0, 1400.0])[1])
				plane.from = ctx.centre + Vector3(sin(a) * reach, high, -cos(a) * reach)
				var b := a + PI + rng.randf_range(-0.9, 0.9)
				plane.to = ctx.centre + Vector3(sin(b) * reach, high + rng.randf_range(-150.0, 150.0), -cos(b) * reach)
				plane.speed = rng.randf_range(70.0, 150.0) / plane.from.distance_to(plane.to)
				plane.t = 0.0
				plane.rest = rng.randf_range(4.0, 40.0)
				node.visible = true
				node.look_at_from_position(plane.from, plane.to, Vector3.UP)
			continue
		plane.t += delta * plane.speed
		node.position = plane.from.lerp(plane.to, plane.t)
	for heli in helis:
		heli.a += heli.w * delta
		var node: MeshInstance3D = heli.node
		var p: Vector3 = heli.middle + Vector3(cos(heli.a) * heli.r, sin(t * 0.3 + heli.r) * 8.0, sin(heli.a) * heli.r)
		var ahead := Vector3(-sin(heli.a), 0, cos(heli.a)) * signf(heli.w)
		node.look_at_from_position(p, p + ahead, Vector3.UP)
		node.rotate_object_local(Vector3.RIGHT, -0.12)
		heli.beam.rotation = Vector3(-1.1 + 0.25 * sin(t * 0.4 + heli.sweep), 0.5 * sin(t * 0.23 + heli.sweep), 0.0)
		heli.beam.visible = night > 0.25
	for ship in ships:
		ship.t += delta * ship.speed / maxf(ship.from.distance_to(ship.to), 1.0)
		if ship.t >= 1.0:
			_ship_route(ship, false)
		ship.node.position = ship.from.lerp(ship.to, ship.t)
	for train in trains:
		var end: float = train.lengths[-1]
		train.s += train.dir * train.speed * delta
		if train.s > end - 160.0 or train.s < 10.0:
			train.dir = -train.dir
			train.s = clampf(train.s, 10.0, end - 160.0)
		for k in train.cars.size():
			var place := _along(train, train.s + k * 21.0)
			var car: MeshInstance3D = train.cars[k]
			car.look_at_from_position(place[0], place[0] + place[1], Vector3.UP)
	for light_ in lights:
		var node: Node3D = light_.node
		node.rotation = Vector3(light_.tilt + 0.18 * sin(t * light_.rate * 1.7 + light_.phase), t * light_.rate + light_.phase, 0.0)
		node.visible = night > 0.3
	if bird_node:
		bird_node.visible = night < 0.6
		var multi := bird_node.multimesh
		var per := maxi(1, multi.instance_count / maxi(1, flocks.size()))
		for i in multi.instance_count:
			var f: Dictionary = flocks[mini(i / per, flocks.size() - 1)]
			var k := float(i % per)
			var a: float = f.a + f.w * t + k * 0.17
			var lag := Vector3(sin(k * 2.3) * 9.0, sin(k * 1.7 + t * 0.5) * 5.0, cos(k * 3.1) * 9.0)
			var p: Vector3 = f.middle + Vector3(cos(a) * f.r, 0, sin(a) * f.r) + lag
			var ahead := Vector3(-sin(a), 0, cos(a)) * signf(f.w)
			var b := Basis.looking_at(ahead, Vector3.UP).scaled(Vector3.ONE * f.size)
			multi.set_instance_transform(i, Transform3D(b, p))
