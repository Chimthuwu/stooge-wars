extends RefCounted
# Everything that turns the island's roads into a circuit. It all hangs under one node, so it
# exists only while a race is on: tarmac, edge lines, kerbs, posts, corner boards, the start
# gantry, checkpoint lamps, a jump ramp and barriers across the roads that leave the lap.

const ArenaBuilder := preload("res://arena_builder.gd")

const ITEM_COLOURS := {"boost": Color(1.0, 0.75, 0.1), "repair": Color(0.25, 1.0, 0.4), "rockets": Color(1.0, 0.25, 0.2), "shield": Color(0.3, 0.7, 1.0)}

var root: Node3D
var track
var gate_lamps: Array = []      # per checkpoint: the two lamp materials
var item_nodes: Array = []
var barriers := 0

func _flat(colour: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 0.9
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = glow
	return m

func _edge(s: float, side: float, lift := 0.0) -> Vector3:
	return track.at(s) + track.right(s) * side + Vector3.UP * (lift + track.bank(s) * side)

func _yaw(s: float) -> float:
	var t: Vector3 = track.tangent(s)
	return atan2(-t.x, -t.z)

# A band following the road between two offsets from its centre line.
func _strip(left: float, right: float, lift: float, material: Material, from := 0.0, to := -1.0) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var end: float = track.length if to < 0.0 else to
	var s := from
	while s < end - 0.01:
		var n := minf(s + 3.0, end)
		var a := _edge(s, left, lift)
		var b := _edge(s, right, lift)
		var c := _edge(n, left, lift)
		var d := _edge(n, right, lift)
		for p in [a, c, b, b, c, d]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(p)
		s = n
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)

func _many(mesh: Mesh, spots: Array) -> void:
	if spots.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	root.add_child(node)

func _box(size: Vector3, material: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh

func build(parent: Node3D, circuit, gates: PackedFloat32Array, items: Array, roads: Array, title: String) -> Node3D:
	track = circuit
	root = Node3D.new()
	root.name = "RaceDressing"
	parent.add_child(root)
	var half: float = track.half_width
	_strip(-half, half, 0.10, _flat(Color(0.13, 0.13, 0.14)))
	for side in [-1.0, 1.0]:
		_strip(side * (half - 0.45), side * (half - 0.15), 0.13, _flat(Color(0.92, 0.9, 0.82), 0.25))
	# Centre dashes, kerbs on the bends, reflector posts and boards before the sharp ones.
	var dashes: Array = []
	var red: Array = []
	var white: Array = []
	var posts: Array = []
	var caps: Array = []
	var s := 0.0
	var k := 0
	while s < track.length:
		if k % 4 == 0:
			dashes.append(Transform3D(Basis(Vector3.UP, _yaw(s)), _edge(s, 0.0, 0.13)))
		if absf(track.bend(s)) < 75.0:
			for side in [-1.0, 1.0]:
				var t := Transform3D(Basis(Vector3.UP, _yaw(s)), _edge(s, side * (half + 0.45), 0.12))
				(red if k % 2 == 0 else white).append(t)
		if k % 7 == 0:
			for side in [-1.0, 1.0]:
				var base := _edge(s, side * (half + 1.7))
				posts.append(Transform3D(Basis(), base + Vector3.UP * 0.55))
				caps.append(Transform3D(Basis(), base + Vector3.UP * 1.18))
		s += 3.0
		k += 1
	_many(_box(Vector3(0.22, 0.02, 3.0), _flat(Color(0.95, 0.75, 0.2), 0.3)), dashes)
	_many(_box(Vector3(0.9, 0.14, 3.05), _flat(Color(0.85, 0.08, 0.05), 0.2)), red)
	_many(_box(Vector3(0.9, 0.14, 3.05), _flat(Color(0.95, 0.95, 0.9), 0.2)), white)
	_many(_box(Vector3(0.16, 1.1, 0.16), _flat(Color(0.12, 0.1, 0.08))), posts)
	_many(_box(Vector3(0.24, 0.18, 0.24), _flat(Color(1.0, 0.6, 0.1), 2.2)), caps)
	_boards()
	_gantry(title)
	_gates(gates)
	_ramp()
	_barriers(roads)
	item_nodes.clear()
	for item in items:
		item_nodes.append(_item(item))
	return root

# Chevrons on the outside of every sharp bend, turned to face the car coming in.
func _boards() -> void:
	var back := _flat(Color(0.05, 0.05, 0.05))
	var arrow := _flat(Color(1.0, 0.82, 0.05), 1.6)
	var s := 0.0
	var last := -100.0
	while s < track.length:
		var radius: float = track.bend(s)
		if absf(radius) < 45.0 and s - last > 11.0:
			last = s
			var turn := signf(radius)
			var at := _edge(s, -turn * (track.half_width + 3.0), 1.7)
			var basis := Basis(Vector3.UP, _yaw(s))
			ArenaBuilder.add_detail(root, "Board", at, Vector3(2.6, 1.6, 0.12), back, Vector3(0, _yaw(s), 0))
			for arm in [-1.0, 1.0]:
				var piece := ArenaBuilder.add_detail(root, "Chevron", at + basis * Vector3(0, arm * 0.3, 0.09), Vector3(1.05, 0.28, 0.06), arrow)
				piece.basis = basis * Basis(Vector3.BACK, -arm * turn * 0.72)
		s += 3.0

func _gantry(title: String) -> void:
	var yaw := _yaw(0.0)
	var dark := _flat(Color(0.07, 0.08, 0.09))
	var half: float = track.half_width
	for side in [-1.0, 1.0]:
		ArenaBuilder.add_box(root, "GantryLeg", _edge(0.0, side * (half + 1.6), 4.0), Vector3(0.9, 8.0, 0.9), dark)
	ArenaBuilder.add_detail(root, "GantryBeam", _edge(0.0, 0.0, 8.4), Vector3(half * 2.0 + 4.4, 1.7, 0.7), dark, Vector3(0, yaw, 0))
	for face in [0.0, PI]:
		var text := Label3D.new()
		text.text = "STOOGE GRAND PRIX" if face == 0.0 else title
		text.font_size = 110
		text.pixel_size = 0.011
		text.modulate = Color(1.0, 0.86, 0.2)
		text.position = _edge(0.0, 0.0, 8.4) - track.tangent(0.0) * (0.4 if face == 0.0 else -0.4)
		text.rotation.y = yaw + face
		root.add_child(text)
	var black: Array = []
	var white: Array = []
	for i in 16:
		for j in 2:
			var x := -half + 0.5 + i * (half * 2.0 - 1.0) / 15.0
			var t := Transform3D(Basis(Vector3.UP, yaw), _edge(0.0, x, 0.14) + track.tangent(0.0) * (j - 0.5))
			(black if (i + j) % 2 == 0 else white).append(t)
	var cell: float = (half * 2.0 - 1.0) / 15.0
	_many(_box(Vector3(cell, 0.02, 1.0), _flat(Color(0.02, 0.02, 0.02))), black)
	_many(_box(Vector3(cell, 0.02, 1.0), _flat(Color(0.95, 0.95, 0.95), 0.35)), white)

# A pair of lamps at each checkpoint; the next one you need is lit bright.
func _gates(gates: PackedFloat32Array) -> void:
	gate_lamps.clear()
	for i in gates.size():
		var s: float = gates[i]
		var lamp := _flat(Color(0.25, 0.85, 1.0), 0.5)
		for side in [-1.0, 1.0]:
			var base := _edge(s, side * (track.half_width + 2.4))
			ArenaBuilder.add_detail(root, "GatePost", base + Vector3.UP * 2.0, Vector3(0.28, 4.0, 0.28), _flat(Color(0.1, 0.1, 0.12)))
			ArenaBuilder.add_detail(root, "GateLamp", base + Vector3.UP * 4.3, Vector3(0.55, 0.55, 0.55), lamp)
		gate_lamps.append(lamp)

func light_gate(next: int) -> void:
	for i in gate_lamps.size():
		var m: StandardMaterial3D = gate_lamps[i]
		var on := i == next
		m.emission_energy_multiplier = 3.5 if on else 0.35
		m.emission = Color(1.0, 0.85, 0.15) if on else Color(0.25, 0.85, 1.0)

# A kicker on the right half of the power-station straight: take it or go round.
func _ramp() -> void:
	var s := _longest_straight()
	if s < 0.0:
		return
	var t: Vector3 = track.tangent(s)
	var length := 11.0
	var rise := 1.5
	var tilt := atan2(rise, length)
	var basis := Basis(Vector3.UP, _yaw(s)) * Basis(Vector3.RIGHT, tilt)
	var centre := _edge(s, 3.8, rise * 0.5 - 0.12) + t * length * 0.5
	var body := ArenaBuilder.add_box(root, "Kicker", centre, Vector3(5.5, 0.3, length + 0.3), _flat(Color(0.9, 0.55, 0.08), 0.15))
	body.basis = basis
	for i in 3:
		var stripe := ArenaBuilder.add_detail(root, "KickerStripe", centre + basis * Vector3(0, 0.18, -3.0 + i * 3.0), Vector3(5.5, 0.03, 0.6), _flat(Color(0.05, 0.05, 0.05)))
		stripe.basis = basis

# The middle of the longest stretch without a bend, well clear of the start.
func _longest_straight() -> float:
	var best := -1.0
	var best_run := 80.0
	var run := 0.0
	var s := 250.0
	while s < track.length - 150.0:
		run = run + 3.0 if absf(track.bend(s)) > 400.0 else 0.0
		if run > best_run:
			best_run = run
			best = s - run * 0.5
		s += 3.0
	return best

# Wherever a road leaves the lap, close its mouth.
func _barriers(roads: Array) -> void:
	var yellow := _flat(Color(0.95, 0.7, 0.05), 0.3)
	var dark := _flat(Color(0.08, 0.08, 0.08))
	var placed: Array = []
	var limit: float = track.half_width + 8.0
	for road in roads:
		for i in road.size() - 1:
			var a := Vector2(road[i].x, road[i].z)
			var b := Vector2(road[i + 1].x, road[i + 1].z)
			var n := maxi(1, int(a.distance_to(b) / 2.0))
			for k in n:
				var p := a.lerp(b, float(k) / n)
				var q := a.lerp(b, float(k + 1) / n)
				var here: float = track.project(Vector3(p.x, 0, p.y)).off
				var there: float = track.project(Vector3(q.x, 0, q.y)).off
				if (here < limit) == (there < limit):
					continue
				var at := q if there >= limit else p
				if placed.any(func(o): return o.distance_to(at) < 16.0):
					continue
				# A street passing under or over the race is not a turning off it.
				if absf(track.at(track.project(Vector3(at.x, 0, at.y)).s).y - float(road[i].y)) > 4.0:
					continue
				placed.append(at)
				var way := (q - p).normalized()
				var ground: Vector3 = track.at(track.project(Vector3(at.x, 0, at.y)).s)
				var yaw := atan2(way.x, way.y)
				var centre := Vector3(at.x, ground.y + 0.7, at.y)
				ArenaBuilder.add_box(root, "Barrier", centre, Vector3(13.0, 1.4, 0.8), yellow, Vector3(0, yaw, 0))
				for j in 5:
					var stripe := ArenaBuilder.add_detail(root, "Stripe", centre + Basis(Vector3.UP, yaw) * Vector3(-5.0 + j * 2.5, 0, 0), Vector3(0.6, 1.45, 0.86), dark)
					stripe.rotation = Vector3(0, yaw, 0.6)
	barriers = placed.size()

func _item(item: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.position = item.pos + Vector3.UP * 1.1
	root.add_child(node)
	var colour: Color = ITEM_COLOURS[item.kind]
	var gem := ArenaBuilder.add_detail(node, "Item", Vector3.ZERO, Vector3.ONE * 0.9, _flat(colour, 1.8))
	gem.rotation = Vector3(0.62, 0.0, 0.78)
	var label := Label3D.new()
	label.text = String(item.kind).to_upper()
	label.font_size = 48
	label.pixel_size = 0.009
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = colour
	label.position.y = 1.0
	node.add_child(label)
	var spin := node.create_tween().set_loops()
	spin.tween_property(gem, "rotation:y", TAU, 1.6).from(0.0)
	return node
