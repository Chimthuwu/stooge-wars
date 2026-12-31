extends Node3D
# What the open world's set pieces (dream/play.gd) are made of, and the portals that stand about its cities:
# one on each plaza with somewhere else showing in it, two avenues that run into each other, and a puddle with
# the sky in it. Nothing here shuts you in: every portal lets you out in the open.

const Plan := preload("res://dream/plan.gd")
const Lotus := preload("res://dream/lotus.gd")
const Gates := preload("res://dream/gates.gd")

var world
var game
var plan
var gates
var doors: Array = []             # the one on each plaza
var outs: Array = []              # where a loop's own door lets you out: a frame one city up
var mats := {}
var spinners: Array = []          # [node, axis, speed]

func setup(owner_world, owner_gates) -> void:
	world = owner_world
	game = world.game
	plan = world.plan
	gates = owner_gates
	var cities: Array = plan.islands.filter(func(i): return i.piece == "#lotus")
	for i in cities.size() - 1: outs.append(_way_out(cities[i + 1]))
	for city in cities: _streets(city)
	for i in cities.size() - 1: doors.append(_door(cities, i))

# Tall and thin, wide and low, a keyhole: each looks out over the city below it. Down is a gift; up is still to be earned.
func _door(cities: Array, i: int) -> Gates.Gate:
	var city: Dictionary = cities[i]
	var shape: int = [Gates.ARCH, Gates.TRIANGLE, Gates.HEX, Gates.ROUND, Gates.EYE, Gates.KEY][i % 6]
	var half: Vector2 = [Vector2(2.0, 3.2), Vector2(3.6, 3.2), Vector2(3.1, 3.1), Vector2(3.0, 3.0), Vector2(4.4, 2.6), Vector2(1.6, 2.9)][i % 6]
	var angle := TAU * 2.0 / int(city.fold)
	var middle := _in_city(city, angle, 30.5, half.y + 0.12)
	var made: Gates.Gate = gates.gate(Gates.facing(middle, _in_city(city, angle, 0.0, half.y + 0.12) - middle), half, shape)
	var end := Gates.Gate.new()
	end.half = half
	# High over the rooftops at the end of an avenue, looking down it: you come out flying. The lowest city has
	# none below it, and looks back at itself.
	var under: Dictionary = cities[maxi(0, i - 1)]
	var a := (3.5 if i == 0 else 1.5) * TAU / int(under.fold)
	var from := _in_city(under, a, 128.0, 30.0)
	end.frame = Gates.facing(from, _in_city(under, a, 0.0, 6.0) - from)
	made.through = func(_g): game.player.velocity = (_in_city(under, a, 0.0, 30.0) - from).normalized() * 24.0 + Vector3.UP * 9.0
	made.to = end
	return made

func _way_out(city: Dictionary) -> Transform3D:
	var angle := TAU * 4.0 / int(city.fold)
	var middle := _in_city(city, angle, 30.5, 2.6)
	return Gates.facing(middle, _in_city(city, angle, 0.0, 2.6) - middle)

# Two things every city does with itself. An avenue that leaves by one side and comes back in at the other,
# and a puddle with the sky in it: step in and you fall out of the sky.
func _streets(city: Dictionary) -> void:
	if city.flip: return
	var fold := int(city.fold)
	# The two avenues with least coming and going at their gates.
	var use: Array = []
	for k in fold:
		var gate_at: Vector3 = city.doors[k][0]
		var many := 0
		for route in plan.routes:
			for p in [route.steps[0].at, route.steps[-1].at]:
				if p.distance_to(gate_at) < 34.0: many += 1
		use.append([many, k])
	use.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var pair: Array = []
	for n in 2:
		var angle := (int(use[n][1]) + 0.5) * TAU / fold
		var middle := _in_city(city, angle, 141.0, 3.9)
		pair.append(gates.gate(Gates.facing(middle, _in_city(city, angle, 0.0, 3.9) - middle), Vector2(4.2, 3.9), Gates.ARCH))
	Gates.join(pair[0], pair[1])
	var angle := TAU * 5.0 / fold
	var low := _in_city(city, angle, 29.0, 0.09)
	var toward := (_in_city(city, angle, 0.0, 0.09) - low).normalized()
	var puddle: Gates.Gate = gates.gate(Gates.facing(low, Vector3.UP, toward), Vector2(2.7, 2.7), Gates.FLOWER)
	var sky: Gates.Gate = gates.gate(Gates.facing(_in_city(city, angle, 21.0, 27.0), Vector3.DOWN, toward), Vector2(2.7, 2.7), Gates.FLOWER)
	puddle.wet = true
	puddle.to = sky

func land_at(frame: Transform3D, half: Vector2) -> Gates.Gate:
	var end := Gates.Gate.new()
	end.frame = frame
	end.half = Vector2(half.x / half.y, 1.0) * 2.55
	return end

func _process(delta: float) -> void:
	for s in spinners: s[0].rotate_object_local(s[1], s[2] * delta)

# ---------------------------------------------------------------- what they are made of

# A photographed surface, leaning towards a colour but never taking all of it.
func _stone(tint: Color, tex := "concrete_slab_wall", scale_ := 0.25, gloss := 0.25, metal := 0.0) -> StandardMaterial3D:
	return _once(["stone", tint, tex, scale_, metal], func():
		var made := StandardMaterial3D.new()
		var l := tint.get_luminance()
		made.albedo_color = tint.lerp(Color(l, l, l), 0.35) * 1.15
		made.albedo_color.a = 1.0
		made.albedo_texture = load("res://art/surface/%s_a.jpg" % tex)
		made.normal_enabled = true
		made.normal_texture = load("res://art/surface/%s_n.jpg" % tex)
		made.roughness_texture = load("res://art/surface/%s_r.jpg" % tex)
		made.roughness = 1.0 - gloss * 0.6
		made.metallic = metal
		made.uv1_triplanar = true
		made.uv1_world_triplanar = true
		made.uv1_scale = Vector3.ONE * scale_
		return made)

# For sheets with nothing behind them.
func _both(of: StandardMaterial3D) -> StandardMaterial3D:
	return _once(["both", of], func():
		var made: StandardMaterial3D = of.duplicate()
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		return made)

func _iron() -> StandardMaterial3D: return _stone(Color(0.58, 0.55, 0.52), "metal_plate", 0.5, 0.5, 0.1)
func _rust() -> StandardMaterial3D: return _stone(Color(0.62, 0.52, 0.44), "rusty_metal_02", 0.4, 0.3, 0.2)

func _in_city(city: Dictionary, angle: float, r: float, y: float) -> Vector3:
	return city.at + Basis(Vector3.UP, city.turn) * Vector3(sin(angle) * r, y, cos(angle) * r)

func _colours(city: Dictionary) -> Array:
	var look: Dictionary = Lotus.LOOKS[int(city.look)]
	return [Color(look.light), Color(look.walls[4]).lerp(Color(look.leaf[0]), 0.4), Color(look.trim), Color(look.walls[2])].map(func(v): return Lotus.real(v))

# On the edge of the plaza, facing what stands in the middle of it.
func _once(key: Array, make: Callable):
	if not mats.has(key): mats[key] = make.call()
	return mats[key]

# A photographed surface, in a colour.
func _plain(tint: Color, gloss := 0.2) -> StandardMaterial3D:
	return _once(["plain", tint, gloss], func():
		var made := StandardMaterial3D.new()
		made.albedo_color = tint
		made.roughness = 1.0 - gloss
		return made)

func _glow(tint: Color) -> StandardMaterial3D:
	return _once(["glow", tint], func():
		var made := StandardMaterial3D.new()
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		made.albedo_color = tint
		return made)

func _code(key: String, code: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = _once(["code", key], func():
		var shader := Shader.new()
		shader.code = code
		return shader)
	return made

# Shelves and shelves of books, drawn on one flat sheet. UV is metres.
func _mesh(parent: Node3D, where: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = material
	made.position = where
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(made)
	return made

# Solid.
func _block(parent: Node3D, where: Vector3, size: Vector3, material: Material, turn := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = where
	body.rotation = turn
	body.set_meta("slick", true)
	var shape := CollisionShape3D.new()
	shape.shape = _once(["shape", size], func():
		var made := BoxShape3D.new()
		made.size = size
		return made)
	body.add_child(shape)
	if material: _mesh(body, Vector3.ZERO, world.box_mesh(size), material)
	parent.add_child(body)
	return body

func _ball(parent: Node3D, where: Vector3, r: float, material: Material) -> MeshInstance3D:
	return _mesh(parent, where, _once(["ball", r], func():
		var made := SphereMesh.new()
		made.radius = r
		made.height = r * 2.0
		made.radial_segments = 24
		made.rings = 12
		return made), material)

func _words(parent: Node3D, text: String, where: Vector3, high: float, colour: Color, turn := 0.0) -> Label3D:
	var made := Label3D.new()
	made.text = text
	made.font_size = 96
	made.pixel_size = high / 96.0
	made.outline_size = 10
	made.outline_modulate = Color(0.02, 0.01, 0.03, 0.8)
	made.modulate = colour
	made.position = where
	made.rotation.y = turn
	made.double_sided = false
	parent.add_child(made)
	return made

# A flat sheet with UV in metres, its middle at `where`, facing `normal`.
