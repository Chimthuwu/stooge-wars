extends Node3D
# Ambient life for the Jungle city, and only for it. Birds cross the skyline in loose groups, birds
# sit on roofs beside their nests, and monkeys hop from one rooftop to the next. None of it fights,
# none of it collides with anything, and none of it is drawn (or moved) while the city is not in its
# Jungle look.
#
# It is deliberately not the hostile creature system: CityWorld keeps `hostile()` false, and turning
# the combat creatures on across the city would turn the whole map into a fight. This is a few
# MultiMeshes — a flock, a row of perched birds, a troop of monkeys — so a whole living forest costs
# about four draw calls.
#
# Everything is seeded from the cell of the city it belongs to (see CELL), so the same birds sit on
# the same roofs whatever the player does or the order they arrive in.
const Cell := 132.0

var world                      # the CityWorld; read for its jungle blend and its player
var flock: MultiMesh
var perched: MultiMesh
var monkeys: MultiMesh
var nests: MultiMesh
var birds: Array = []          # {at: Vector3, from: Vector3, to: Vector3, t: float, pace: float, wing: float}
var sits: Array = []           # {at: Vector3, away: float, wing: float}
var troop: Array = []          # {from: Vector3, to: Vector3, t: float, pace: float, turn: float}
var cell := Vector2i(9999, 9999)
var clock := 0.0
var shown := false

func _ready() -> void:
	set_process(true)

# One bird: a body and two wings that beat.
func _bird_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := SphereMesh.new()
	body.radius = 0.5
	body.height = 1.0
	body.radial_segments = 6
	body.rings = 3
	tool.append_from(body, 0, Transform3D(Basis.from_scale(Vector3(0.34, 0.28, 0.72)), Vector3.ZERO))
	tool.append_from(body, 0, Transform3D(Basis.from_scale(Vector3(0.3, 0.26, 0.3)), Vector3(0, 0.16, 0.34)))
	for side in [-1.0, 1.0]:
		var wing := BoxMesh.new()
		wing.size = Vector3(0.72, 0.05, 0.34)
		tool.append_from(wing, 0, Transform3D(Basis(Vector3.FORWARD, side * 0.35), Vector3(side * 0.4, 0.05, 0)))
	tool.commit(mesh)
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color(0.17, 0.16, 0.15)
	coat.roughness = 1.0
	mesh.surface_set_material(0, coat)
	return mesh

# One monkey: body, head, four limbs and a tail, in one merged mesh with two colours.
func _monkey_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color(0.20, 0.14, 0.10)
	coat.roughness = 1.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.10, 0.075, 0.055)
	dark.roughness = 1.0
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 6
	ball.rings = 3
	for pair in [[coat, [[Vector3(0.55, 0.72, 0.42), Vector3(0, 0.55, 0), Vector3.ZERO], [Vector3(0.36, 0.34, 0.36), Vector3(0, 1.02, 0.05), Vector3(0.16, 0, 0)], [Vector3(0.16, 0.16, 0.5), Vector3(0, 0.62, -0.42), Vector3(0.5, 0, 0)]]],
			[dark, [[Vector3(0.11, 0.62, 0.11), Vector3(-0.24, 0.28, 0.16), Vector3(0.2, 0, 0)], [Vector3(0.11, 0.62, 0.11), Vector3(0.24, 0.28, 0.16), Vector3(-0.2, 0, 0)], [Vector3(0.12, 0.55, 0.12), Vector3(-0.22, 0.26, -0.2), Vector3(-0.3, 0, 0)], [Vector3(0.12, 0.55, 0.12), Vector3(0.22, 0.26, -0.2), Vector3(0.3, 0, 0)], [Vector3(0.26, 0.2, 0.14), Vector3(0, 0.96, 0.2), Vector3.ZERO]]]]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in pair[1]:
			var size: Vector3 = part[0]
			var at: Vector3 = part[1]
			var turn: Vector3 = part[2]
			var turn_basis := Basis(Vector3.RIGHT, turn.x) * Basis(Vector3.UP, turn.y) * Basis(Vector3.FORWARD, turn.z)
			if size.x < 0.4 and size.y < 0.4 and size.z > 0.4:
				tool.append_from(ball, 0, Transform3D(turn_basis * Basis.from_scale(size), at))
			else:
				var box := BoxMesh.new()
				box.size = size
				tool.append_from(box, 0, Transform3D(turn_basis, at))
		tool.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, pair[0])
	return mesh

# A nest: a shallow bowl of woven sticks, from two rings of thin boxes.
func _nest_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stick := BoxMesh.new()
	stick.size = Vector3(0.08, 0.08, 0.7)
	for ring in 2:
		for k in 9:
			var angle := k * TAU / 9.0 + ring * 0.3
			var turn := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, 0.5 - ring * 0.3)
			tool.append_from(stick, 0, Transform3D(turn, Vector3(cos(angle) * (0.5 - ring * 0.12), 0.1 + ring * 0.12, sin(angle) * (0.5 - ring * 0.12))))
	tool.commit(mesh)
	var weave := StandardMaterial3D.new()
	weave.albedo_color = Color(0.16, 0.115, 0.07)
	weave.roughness = 1.0
	mesh.surface_set_material(0, weave)
	return mesh

func _multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = maxi(count, 1)
	var holder := MultiMeshInstance3D.new()
	holder.multimesh = many
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.custom_aabb = AABB(Vector3(-2000, -2000, -2000), Vector3(4000, 4000, 4000))
	add_child(holder)
	return many

var swing_lines: MultiMesh
var swing_arms: MultiMesh

func _segments(shade: Color) -> MultiMesh:
	var limb := CylinderMesh.new()
	limb.top_radius = 0.065
	limb.bottom_radius = 0.08
	limb.height = 1
	limb.radial_segments = 6
	limb.material = world.matte(shade)
	return _multimesh(limb,12)

func _segment(batch: MultiMesh,index:int,a:Vector3,b:Vector3) -> void:
	var d := b-a
	var turn := Basis(Quaternion(Vector3.UP,d.normalized()))
	batch.set_instance_transform(index,Transform3D(turn*Basis.from_scale(Vector3(1,d.length(),1)),(a+b)*0.5))

func _ensure() -> void:
	if flock != null:
		return
	flock = _multimesh(_bird_mesh(), 30)
	perched = _multimesh(_bird_mesh(), 24)
	monkeys = _multimesh(_monkey_mesh(), 12)
	swing_lines = _segments(Color("678438"))
	swing_arms = _segments(Color("412721"))
	nests = _multimesh(_nest_mesh(), 8)
	for many in [flock, perched, monkeys, nests, swing_lines, swing_arms]:
		(many as MultiMesh).visible_instance_count = 0

func _hide(many: MultiMesh) -> void:
	(many as MultiMesh).visible_instance_count = 0

# Everything here belongs to a cell of the city, so it is rebuilt only when the player crosses into
# another one, and built the same way every time.
func _rng(for_what: String) -> RandomNumberGenerator:
	var made := RandomNumberGenerator.new()
	made.seed = hash([world.get("seed_value") if world.get("seed_value") != null else 0, "life", for_what, cell.x, cell.y])
	return made

func _blocks() -> void:
	var spots: Array = []
	if world == null:
		return
	for x in range(cell.x - 1, cell.x + 2):
		for z in range(cell.y - 1, cell.y + 2):
			if maxi(absi(x), absi(z)) > int(world.EDGE):
				continue
			var here: Dictionary = world.tower(x, z)
			if here.top < float(world.SURFACE_FROM) + 40.0:
				continue
			spots.append(Vector3((x + 0.5) * float(world.BLOCK), float(here.top), (z + 0.5) * float(world.BLOCK)))
	spots.sort()   # a fixed order, so the picks do not depend on iteration order
	sits.clear()
	troop.clear()
	var pick := _rng("life")
	var i := 0
	for spot in spots:
		if i % 2 == 0 and sits.size() < 22:
			for k in pick.randi_range(1, 2):
				sits.append({"at": spot + Vector3(pick.randf_range(-8, 8), 1.2, pick.randf_range(-8, 8)), "away": 0.0, "wing": pick.randf() * TAU})
		if i % 3 == 1 and troop.size() < 5 and spots.size() > 1:
			var next: Vector3 = spots[(i + 1) % spots.size()]
			troop.append({"from": spot + Vector3(0, 1.0, 0), "to": next + Vector3(0, 1.0, 0), "t": pick.randf(), "pace": pick.randf_range(0.12, 0.22), "turn": pick.randf() * TAU})
		i += 1
	# A flock or two, high over the roofs of the cell.
	birds.clear()
	for g in 2:
		var centre := Vector3((cell.x + 0.5 + (g - 0.5) * 0.8) * Cell, 0, (cell.y + 0.5) * Cell)
		for k in 11:
			birds.append({"at": centre + Vector3(pick.randf_range(-40, 40), pick.randf_range(60, 130), pick.randf_range(-40, 40)),
				"from": Vector3.ZERO, "to": Vector3.ZERO, "t": pick.randf(), "pace": pick.randf_range(0.02, 0.05), "wing": pick.randf() * TAU})
	for b in birds:
		b.from = b.at + Vector3(-70, 6, -70)
		b.to = b.at + Vector3(70, -4, 70)

func _process(delta: float) -> void:
	if world == null:
		return
	var jungle: float = float(world.get("look_mix").x) if world.get("look_mix") != null else 0.0
	var on: bool = jungle > 0.25
	if on != shown:
		shown = on
		visible = on
		if not on:
			_ensure()
			for many in [flock, perched, monkeys, nests, swing_lines, swing_arms]:
				_hide(many)
			return
	if not on:
		return
	_ensure()
	var player: Vector3 = world.game.player.global_position if world.get("game") and world.game.player else Vector3.ZERO
	var here := Vector2i(floori(player.x / Cell), floori(player.z / Cell))
	if here != cell:
		cell = here
		_blocks()
	clock += delta
	# The birds circle their cell slowly, in a loose group, and the group drifts with the player.
	var count := 0
	for b in birds:
		var t := fposmod(float(b.t) + clock * float(b.pace), 1.0)
		var at: Vector3 = (b.from as Vector3).lerp(b.to, t) + Vector3(0, sin(clock * 0.7 + float(b.wing)) * 2.2, 0)
		var heading: Vector3 = ((b.to as Vector3) - (b.from as Vector3))
		var beat := sin(clock * 7.0 + float(b.wing)) * 0.5
		var basis := Basis(Vector3.UP, atan2(heading.x, heading.z)) * Basis(Vector3.BACK, beat)
		flock.set_instance_transform(count, Transform3D(basis.scaled(Vector3.ONE * 0.8), at))
		count += 1
	flock.visible_instance_count = count
	# Birds on the roofs, sitting until you come too near, then away.
	count = 0
	var flown := 0
	for s in sits:
		var at: Vector3 = s.at
		s.away = maxf(0.0, float(s.away) - delta * 0.35)
		if (at as Vector3).distance_to(player) < 22.0 and float(s.away) <= 0.0:
			s.away = 1.0
		if float(s.away) > 0.0:
			at += Vector3(0, (1.0 - float(s.away)) * 9.0, 0)
		if count < 24:
			perched.set_instance_transform(count, Transform3D(Basis(Vector3.UP, clock * 0.2 + float(s.wing)).scaled(Vector3.ONE * 0.9), at))
			count += 1
		flown += 1 if float(s.away) > 0.0 else 0
	perched.visible_instance_count = count
	# Nests on some of the same roofs.
	count = 0
	for i in mini(sits.size(), 8):
		nests.set_instance_transform(count, Transform3D(Basis.IDENTITY, (sits[i].at as Vector3) + Vector3(0.9, -0.9, 0.6)))
		count += 1
	nests.visible_instance_count = count
	# The troop moves along the roofs a hop at a time.
	count = 0
	for m in troop:
		var pace := float(m.pace)
		m.t = fposmod(float(m.t) + delta * pace, 1.0)
		var t: float = m.t
		var at: Vector3 = (m.from as Vector3).lerp(m.to, t)
		at.y += sin(t * PI) * 7.0
		var heading: Vector3 = ((m.to as Vector3) - (m.from as Vector3))
		var turn := Basis(Vector3.UP, atan2(heading.x, heading.z)) * Basis(Vector3.RIGHT, sin(t * PI) * 0.5)
		monkeys.set_instance_transform(count, Transform3D(turn.scaled(Vector3.ONE * 1.6), at))
		count += 1
	# Pendulums use the exact canopy fork positions from district construction.
	var active := 0
	for anchor in world.districts.perches:
		if player.distance_squared_to(anchor) > 180.0*180.0:
			continue
		var phase := clock*1.32 + active*1.7
		var swing := sin(phase)*0.83
		var rope := Vector3(sin(swing),-cos(swing),0)
		var hand: Vector3 = anchor+rope*(5.8+0.55*cos(phase*0.5))
		var turn := Basis(Vector3.BACK,swing*0.56)
		var root_pos := hand-turn.y*1.87
		monkeys.set_instance_transform(count,Transform3D(turn.scaled(Vector3.ONE*1.4),root_pos))
		_segment(swing_lines,active,anchor,hand)
		for side in 2:
			var shoulder := root_pos+turn.y*1.11+turn.x*(side*2-1)*0.28
			var reach := hand+rope*minf(0.0,sin(phase+side*PI))*0.29
			_segment(swing_arms,active*2+side,shoulder,reach)
		count+=1
		active+=1
	swing_lines.visible_instance_count = active
	swing_arms.visible_instance_count = active*2
	monkeys.visible_instance_count = count
