extends "res://sky/layer.gd"
# Under the clouds: platforms 1 and 0, caverns down to -666, hell below. Everything
# with a height under world.SURFACE_FROM. Platform n is at world.height_of(n).
# Platform 0 is one small slab alone under the clouds, marked only by a thread of pale
# light. Landing on it makes the first batch of steps; landing on the last step of a batch
# makes the next, eight batches down to -1000. Every batch ends at a station with a way
# up: stand in its light.
# Visuals are batched with the far layer's material; only bodies are one per piece.
# No materials of its own kind, so there is nothing for warm() to draw.

const Far = preload("res://sky/far.gd")
const Climb = preload("res://sky/climb.gd")
const Lava = preload("res://lava.gd")

const ROUTE_SEED := 6660
const LAKE := -3033.0        # the sea of fire under the throne
const HOLD := 3.0            # seconds in a station's light before it takes you up
const BATCH := [10, 10, 14, 20, 20, 10, 16, 20]  # steps made at once, one batch per station
const START := PI * 0.72     # where round the column platform 0 hides

# From the top down. below: the region runs down to this number.
# The way down drains: mud, mould, bone, bruised flesh, almost nothing, then fire.
const ZONES := [
	{"below": -50, "name": "THE SUMP", "biome": 0, "gravity": 1.0, "rock": Color(0.13, 0.11, 0.08), "rim": Color(0.34, 0.33, 0.16),
		"fog": Color(0.035, 0.034, 0.024), "ambient": Color(0.48, 0.47, 0.38), "trip": [Color(0.12, 0.14, 0.04), Color(0.1, 0.06, 0.04)],
		"pool": ["deadfish", "butt", "maw", "gazer"]},
	{"below": -100, "name": "THE SPORE VAULTS", "biome": 1, "gravity": 0.72, "rock": Color(0.095, 0.11, 0.075), "rim": Color(0.3, 0.46, 0.14),
		"fog": Color(0.022, 0.034, 0.02), "ambient": Color(0.4, 0.5, 0.36), "trip": [Color(0.1, 0.2, 0.03), Color(0.1, 0.08, 0.05)],
		"pool": ["puff", "moth", "maw", "wasp", "jelly"]},
	{"below": -200, "name": "THE OSSUARY", "biome": 0, "gravity": 1.0, "rock": Color(0.3, 0.27, 0.22), "rim": Color(0.52, 0.48, 0.38),
		"fog": Color(0.032, 0.029, 0.026), "ambient": Color(0.52, 0.49, 0.45), "trip": [Color(0.12, 0.1, 0.08), Color(0.2, 0.18, 0.13)],
		"pool": ["butt", "gazer", "eyebat", "pilgrim"]},
	{"below": -400, "name": "THE PSYCHOSIS HOLLOW", "biome": 3, "gravity": 0.85, "rock": Color(0.17, 0.075, 0.075), "rim": Color(0.46, 0.1, 0.12),
		"fog": Color(0.034, 0.008, 0.012), "ambient": Color(0.74, 0.54, 0.52), "trip": [Color(0.22, 0.01, 0.03), Color(0.12, 0.05, 0.08)],
		"pool": ["watcher", "static", "deadfish", "worm", "dj"]},
	{"below": -666, "name": "THE BLACK GATE", "biome": 3, "gravity": 1.0, "rock": Color(0.065, 0.055, 0.055), "rim": Color(0.34, 0.025, 0.02),
		"fog": Color(0.006, 0.003, 0.004), "ambient": Color(0.56, 0.48, 0.49), "trip": [Color(0.16, 0.0, 0.01), Color(0.05, 0.03, 0.03)],
		"pool": ["watcher", "gazer", "eyebat", "static"]},
	{"below": -800, "name": "HELL", "biome": 0, "gravity": 1.0, "rock": Color(0.13, 0.05, 0.035), "rim": Color(0.92, 0.28, 0.03),
		"fog": Color(0.1, 0.02, 0.008), "ambient": Color(0.7, 0.4, 0.3), "trip": [Color(0.5, 0.07, 0.0), Color(0.4, 0.2, 0.0)],
		"pool": ["eyebat", "gazer", "butt", "wasp"]},
	{"below": -1000, "name": "THE FURNACE THRONE", "biome": 0, "gravity": 1.0, "rock": Color(0.09, 0.035, 0.03), "rim": Color(1.0, 0.13, 0.02),
		"fog": Color(0.14, 0.026, 0.006), "ambient": Color(0.82, 0.38, 0.22), "trip": [Color(0.7, 0.05, 0.0), Color(0.65, 0.3, 0.0)],
		"pool": ["eyebat", "gazer", "butt", "watcher", "bass"]},
]
# The stations on the descent: number, what it is called.
const STATIONS := [[-50, "THE DRAIN'S END"], [-100, "THE MOTHER CAP"], [-200, "THE COUNTING OF BONES"],
	[-400, "THE LAST SANE PLACE"], [-600, "THE DEEPENING DARK"], [-666, "THE BLACK GATE"],
	[-800, "THE CHAINWORKS"], [-1000, "THE FURNACE THRONE"]]

var middle := Vector3.ZERO   # the column everything winds round, at height 0
var ring := 35.0             # how far out platform 0 and the descent run
var route: Array = []        # {at (top middle), half, station (index or -1), mover}
var altars: Array = []       # where the way up stands
var sections: Array = []     # [node, high, low]: only drawn when you are near
var locked_chunks: Array[Node3D] = []
var movers: Array = []
var batches: Array = []      # {node, steps, high, low}; the first `unlocked` exist
var dressing: Dictionary = {} # batch -> what sky/wonder.gd hung round it
var unlocked := 0
var unharmed := false
var below := false           # stood down here since last up in the sky
var zero := Vector3.ZERO     # the top of platform 0
var zero_altar: Node3D
var gate: Node3D
var lake: MeshInstance3D
var embers: Node3D
var echoes: Array[MeshInstance3D] = []
var opened := false
var reached := -1            # deepest station stood on
var held := 0.0
var burn_wait := 0.0
var rock_material: ShaderMaterial

func owns(at: Vector3) -> bool:
	return at.y < world.SURFACE_FROM

# Fall below this and you always come round again. Not under -6000.
func floor_y() -> float:
	return world.DEEPEST

func setup(owner_world) -> void:
	super.setup(owner_world)
	var tree: bool = world.look_index == 1
	middle = Vector3.ZERO if tree else Vector3(world.home.x, 0, world.home.z)
	ring = 47.0 if tree else 35.0
	rock_material = Far.material()
	_plan()
	_build_ground()
	_build_route()
	_build_gate()
	_build_hell()
	# Each stretch of the way down is batched by itself, so it can still be hidden.
	var kept: Array = [lake, zero_altar]
	for batch in batches:
		kept.append(batch.node)
	for part in sections:
		kept.append(part[0])
		world.Batch.merge(part[0])
	world.Batch.merge(self, kept)

# ---------------------------------------------------------------- the plan

func _zone_of(number: int) -> Dictionary:
	for zone in ZONES:
		if number >= zone.below:
			return zone
	return ZONES[-1]

func _zone(at: Vector3) -> Dictionary:
	return _zone_of(floori(at.y / world.DEEP_HEIGHT + 0.25))

func _spot(angle: float, out: float, height: float) -> Vector3:
	return middle + Vector3(sin(angle) * out, height, cos(angle) * out)

func _plan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([ROUTE_SEED, world.look_index])
	var angle := START
	var height := 0.0
	var count := 0
	zero = _spot(START, ring, 0.0)
	for s in STATIONS.size():
		var target: float = world.height_of(STATIONS[s][0])
		var drop: float = (height - target) / BATCH[s]
		var from := height
		for i in range(1, BATCH[s]):
			height = from - drop * i
			count += 1
			var out := ring + sin(count * 0.21) * 7.0 if count > 3 else ring
			angle += (13.5 if route.is_empty() or route[-1].station < 0 else 20.0) / out
			var half := rng.randf_range(2.1, 3.3) + (0.5 if drop > 18.0 else 0.0)
			route.append({"at": _spot(angle, out, height), "half": half, "station": -1, "batch": s,
				"mover": count % 11 == 7})
		height = target
		angle += 19.0 / ring
		route.append({"at": _spot(angle, ring, height), "half": 10.0 if s != STATIONS.size() - 1 else 22.0, "station": s, "batch": s, "mover": false})

# ---------------------------------------------------------------- platform 0

# A painted figure bigger than the usual.
func _figure(body: Node3D, top: float, color: Color, size: float, offset: Vector3 = Vector3.ZERO) -> Label3D:
	world.number(body, top, color, offset)
	var label: Label3D = body.get_child(body.get_child_count() - 1)
	label.pixel_size = size
	return label

# Small, dark and by itself. All that gives it away is a thread of pale light.
func _build_ground() -> void:
	var body: StaticBody3D = world.block(self, zero + Vector3(0, -0.5, 0), Vector3(7.0, 1.0, 7.0), world.matte(Color(0.2, 0.18, 0.16)), -1, START)
	_figure(body, 0.5, Color(0.6, 0.58, 0.48), 0.02)
	var faint := Color(0.3, 0.3, 0.23)
	var lights: Array = [[zero + Vector3(0, 48.0, 0), Vector3(0.1, 80.0, 0.1), faint]]
	_edges(lights, zero, 3.5, START, faint)
	_lights(self, lights)
	# The way up, at the edge away from the way down; it only shows once you have landed.
	zero_altar = Node3D.new()
	add_child(zero_altar)
	_altar(zero - Vector3(cos(START), 0, -sin(START)) * 2.8, zero_altar)
	zero_altar.visible = false

# A pool of light to stand in, with a beam to find it by.
func _altar(at: Vector3, parent: Node3D) -> void:
	altars.append(at)
	world.decoration(parent, at + Vector3(0, 0.06, 0), world.box_mesh(Vector3(3.4, 0.1, 3.4)), world.glow(Color(0.52, 0.56, 0.36)), PI * 0.25)
	_lights(parent, [[at + Vector3(0, 19.0, 0), Vector3(0.22, 30.0, 0.22), Color(0.62, 0.66, 0.42)]])
	var label := Label3D.new()
	label.text = "THE WAY UP\nstand in the light"
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.font_size = 64
	label.modulate = Color(0.75, 0.74, 0.56)
	label.position = at + Vector3(0, 3.6, 0)
	label.visibility_range_end = 60.0
	parent.add_child(label)

# A lit lip round a platform's top, so a way reads in the dark.
func _edges(lights: Array, at: Vector3, half: float, turn: float, rim: Color) -> void:
	for k in 4:
		var way := turn + k * PI * 0.5
		lights.append([at + Vector3(sin(way), 0, cos(way)) * (half - 0.07), Vector3(half * 2.0, 0.07, 0.14), rim * 0.75, way])

# Glows that no haze hides: [where, size, colour, turn].
func _lights(parent: Node3D, lights: Array) -> void:
	if lights.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = world.box_mesh(Vector3.ONE)
	many.instance_count = lights.size()
	for i in lights.size():
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, lights[i][3] if lights[i].size() > 3 else 0.0) * Basis.from_scale(lights[i][1]), lights[i][0]))
		many.set_instance_color(i, lights[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = Climb.beacon
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func _shapes(parent: Node3D, mesh: Mesh, items: Array) -> void:
	if not items.is_empty():
		Far.fill(Far.batch(parent, mesh, rock_material), items)

func _set_collisions_enabled(root: Node, enabled: bool) -> void:
	for shape: CollisionShape3D in root.find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", not enabled)

# Collision only: what it looks like is in a batch.
func _solid(parent: Node3D, at: Vector3, size: Vector3, turn: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = turn
	var shape := CollisionShape3D.new()
	shape.shape = world._shared(["box_shape", size], func():
		var made := BoxShape3D.new()
		made.size = size
		return made)
	body.add_child(shape)
	parent.add_child(body)
	return body

# ---------------------------------------------------------------- the descent

func _build_route() -> void:
	for s in STATIONS.size():
		var holder := Node3D.new()
		add_child(holder)
		holder.visible = false
		batches.append({"node": holder, "steps": [], "high": 0.0 if s == 0 else world.height_of(STATIONS[s - 1][0]),
			"low": world.height_of(STATIONS[s][0])})

func _build_batch(batch_index: int) -> void:
	for i in route.size():
		var step: Dictionary = route[i]
		if step.batch != batch_index:
			continue
		var at: Vector3 = step.at
		var half: float = step.half
		var node := Node3D.new()
		batches[step.batch].node.add_child(node)
		batches[step.batch].steps.append(node)
		var decks: Array = []
		var lights: Array = []
		var zone := _zone_of(world.number_at(at.y))
		var turn := atan2(at.x - middle.x, at.z - middle.z)
		var out := Vector3(sin(turn), 0, cos(turn))
		var size := Vector3(half * 2.0, 1.0, half * 2.0)
		if step.mover:
			_mover(node, at, size, zone.rim, turn, i)
		else:
			var body := _solid(node, at + Vector3(0, -0.5, 0), size, turn)
			decks.append(Far.item(body.position, size, zone.rock, turn, zone.rim))
			# A root of rock underneath, so it reads from above and below.
			decks.append(Far.item(at + Vector3(0, -2.2 - (i % 3) * 0.5, 0), Vector3(half * 0.7, 2.6 + (i % 3), half * 0.7), zone.rock * 0.7, turn + 0.7))
			var label := _figure(body, 0.5, zone.rim, 0.03 if step.station >= 0 else 0.012)
			label.visibility_range_end = 130.0 if step.station >= 0 else 45.0
			label.rotation.y = -PI * 0.5  # upright to someone coming down the line
		lights.append([at + Vector3(0, -1.2, 0) + out * (half + 0.3), Vector3.ONE * 0.45, zone.rim])
		if not step.mover:
			_edges(lights, at, half, turn, zone.rim)
		if step.station >= 0:
			# The last altar stands on the throne's own floor.
			_altar(at + out * (half - 3.0), node)
			if step.station < STATIONS.size() - 1:
				for side in [-1.0, 1.0]:
					var post: Vector3 = at + out * 4.0 + out.cross(Vector3.UP) * side * (half - 1.0)
					decks.append(Far.item(post + Vector3(0, 4.0, 0), Vector3(1.4, 8.0, 1.4), zone.rock * 1.3, turn, zone.rim))
					lights.append([post + Vector3(0, 8.8, 0), Vector3.ONE * 1.2, zone.rim])
		if step.batch in [3,4,5] and step.station < 0 and i % 4 == 1:
			var echo := MeshInstance3D.new()
			echo.mesh = world.box_mesh(size)
			echo.material_override = world.matte(zone.rock)
			echo.position = at + out * 14.0
			node.add_child(echo)
			echoes.append(echo)
		_shapes(node, Far.box(), decks)
		_lights(node, lights)
		_set_collisions_enabled(node, false)

func _mover(parent: Node3D, at: Vector3, size: Vector3, rim: Color, turn: float, i: int) -> void:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.position = at + Vector3(0, -0.5, 0)
	body.rotation.y = turn
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	world.decoration(body, Vector3.ZERO, world.box_mesh(size), world.dark)
	world.decoration(body, Vector3.ZERO, world._edge_mesh(size), world.glow(rim * 0.85))
	parent.add_child(body)
	movers.append({"body": body, "at": body.position, "reach": Vector3(sin(turn), 0, cos(turn)) * 4.0, "phase": i * 1.7})

func _physics_process(_delta: float) -> void:
	var time := fmod(Time.get_unix_time_from_system(), 10000.0)
	for m in movers:
		if m.body.is_visible_in_tree():
			m.body.position = m.at + m.reach * sin(time * 0.8 + m.phase)

# ---------------------------------------------------------------- the gate and hell

func _build_gate() -> void:
	var at: Vector3 = route.filter(func(s): return s.station >= 0 and STATIONS[s.station][0] == -666)[0].at
	var turn := atan2(at.x - middle.x, at.z - middle.z)
	var out := Vector3(sin(turn), 0, cos(turn))
	var side := out.cross(Vector3.UP)
	var node := Node3D.new()
	add_child(node)
	gate = node
	var decks: Array = []
	var lights: Array = []
	var cold := Color(0.5, 0.02, 0.02)
	for s in [-1.0, 1.0]:
		var foot: Vector3 = at + out * 15.0 + side * s * 15.0
		decks.append(Far.item(foot + Vector3(0, 14.0, 0), Vector3(6.0, 60.0, 6.0), Color(0.04, 0.03, 0.05), turn, cold))
		for k in 6:
			lights.append([foot - out * 3.2 + Vector3(0, 3.0 + k * 6.0, 0), Vector3(0.6, 2.4, 0.6), cold])
	decks.append(Far.item(at + out * 15.0 + Vector3(0, 46.0, 0), Vector3(42.0, 6.0, 7.0), Color(0.05, 0.03, 0.06), turn, cold))
	_shapes(node, Far.box(), decks)
	_lights(node, lights)
	var label := Label3D.new()
	label.text = "-666"
	label.font_size = 256
	label.pixel_size = 0.045
	label.modulate = Color(0.75, 0.04, 0.02)
	label.position = at + out * 11.0 + Vector3(0, 36.0, 0)
	label.rotation.y = turn + PI
	node.add_child(label)
	sections.append([node, at.y + 60.0, at.y])

func _build_hell() -> void:
	var node := Node3D.new()
	add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([ROUTE_SEED, "hell", world.look_index])
	var black := Color(0.075, 0.035, 0.03)
	var fire := Color(1.0, 0.3, 0.02)
	var pillars: Array = []
	var seams: Array = []
	var top: float = world.height_of(-690)
	# Columns the height of mountains standing in the fire, hung with chain.
	for i in 22:
		var angle := TAU * i / 22.0 + rng.randf_range(-0.08, 0.08)
		var far := rng.randf_range(115.0, 260.0)
		var tall := rng.randf_range(300.0, top - LAKE)
		var thick := rng.randf_range(12.0, 30.0)
		var foot := _spot(angle, far, LAKE)
		pillars.append(Far.item(foot + Vector3(0, tall * 0.5, 0), Vector3(thick, tall, thick), black, angle, fire))
		for k in int(tall / 55.0):
			seams.append(Far.lamp(foot + Vector3(0, 25.0 + k * 55.0 + rng.randf() * 20.0, 0), Vector3(thick + 0.4, 1.1, thick + 0.4), fire * 0.8))
		if i % 2 == 0:
			var link := foot + Vector3(0, minf(tall - 20.0, 130.0 + rng.randf() * 300.0), 0)
			var to := _spot(angle + TAU / 11.0, far, link.y)
			for k in 20:
				var t := (k + 0.5) / 20.0
				var spot := link.lerp(to, t) + Vector3(0, -sin(t * PI) * 28.0, 0)
				pillars.append(Far.item(spot, Vector3(2.2, 5.0, 2.2) if k % 2 else Vector3(5.0, 2.0, 2.0), Color(0.12, 0.1, 0.1), angle + k))
	_shapes(node, Far.box(), pillars)
	_shapes(node, Far.box(), seams)
	sections.append([node, top, LAKE])
	_build_throne()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1100, 1100)
	lake = world.decoration(self, Vector3(middle.x, LAKE, middle.z), sheet, Lava.material())
	lake.visible = false
	embers = Node3D.new()
	add_child(embers)
	Lava._embers(embers, Vector3.ZERO, Vector3(24, 8, 24), 90)
	embers.visible = false

func _spike(bottom: float, top: float, height: float, sides: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh

# The landmark: a horned head taller than any tower, sunk to the chin in the fire.
func _build_throne() -> void:
	var node := Node3D.new()
	add_child(node)
	var end: Vector3 = route[-1].at
	var toward := Vector3(end.x - middle.x, 0, end.z - middle.z).normalized()
	var base := Vector3(end.x, LAKE, end.z) - toward * 125.0
	var turn := atan2(toward.x, toward.z)
	var face := Basis(Vector3.UP, turn)
	var hide: StandardMaterial3D = world.matte(Color(0.2, 0.08, 0.06))
	var horn: StandardMaterial3D = world.matte(Color(0.34, 0.27, 0.2))
	var blaze: StandardMaterial3D = world.glow(Color(1.0, 0.55, 0.04))
	var maw: StandardMaterial3D = world.glow(Color(0.85, 0.12, 0.0))
	var skull := SphereMesh.new()
	skull.radius = 42.0
	skull.height = 96.0
	skull.radial_segments = 14
	skull.rings = 8
	world.decoration(node, base + Vector3(0, 52, 0), skull, hide, turn)
	var eye := SphereMesh.new()
	eye.radius = 7.5
	eye.height = 9.0
	eye.radial_segments = 8
	eye.rings = 4
	for side in [-1.0, 1.0]:
		world.decoration(node, base + face * Vector3(side * 15.0, 62, 39), eye, blaze, turn)
		var brow: MeshInstance3D = world.decoration(node, base + face * Vector3(side * 16.0, 72, 40), world.box_mesh(Vector3(25, 5, 10)), horn, turn)
		brow.rotation.z = side * 0.35
		var at := base + face * Vector3(side * 36.0, 78, 0)
		var way := Vector3(side * 0.9, 0.5, 0).normalized()
		for k in 4:
			var dir := face * way
			var shown: MeshInstance3D = world.decoration(node, at + dir * 14.0, _spike(13.0 - k * 3.0, 10.0 - k * 3.0 if k < 3 else 0.0, 30.0, 8), horn)
			shown.basis = Basis(Quaternion(Vector3.UP, dir))
			at += dir * 27.0
			way = (way + Vector3(-side * 0.42, 0.5, 0.12)).normalized()
	world.decoration(node, base + face * Vector3(0, 28, 37), world.box_mesh(Vector3(40, 18, 8)), maw, turn)
	for k in 9:
		world.decoration(node, base + face * Vector3((k - 4) * 4.4, 33.5, 42.0), _spike(0.0, 2.2, 8.0, 5), horn, turn)
		world.decoration(node, base + face * Vector3((k - 4) * 4.4, 22.5, 42.0), _spike(2.2, 0.0, 8.0, 5), horn, turn)
	sections.append([node, world.height_of(-690), LAKE])

# ---------------------------------------------------------------- the caverns

func fill_chunk(root: Node3D, corner: Vector3, _key: Vector3i, rng: RandomNumberGenerator) -> void:
	var locked := corner.y < 0.0 and not opened
	var size: Vector3 = world.CHUNK
	var centre := corner + size * 0.5
	var out := Vector2(centre.x - middle.x, centre.z - middle.z).length()
	# Keep the ground ring and the line of the descent clear.
	if (centre.y > -28.0 and out < ring + 45.0) or absf(out - ring) < 28.0 or corner.y < LAKE:
		return
	# Nothing in the way of a station, or of the face at the bottom.
	if (centre.y < -2850.0 and out < 170.0) or route.any(func(s): return s.station >= 0 and centre.distance_to(s.at) < 50.0):
		return
	var zone := _zone(centre)
	var hell: bool = centre.y < world.height_of(world.HELL_FROM)
	var boxes: Array = []
	var drums: Array = []
	var lights: Array = []
	if rng.randf() < 0.4:
		_scenery(zone, hell, corner, rng, boxes, drums, lights)
	_shapes(root, Far.box(), boxes)
	_shapes(root, Far.drum(), drums)
	_lights(root, lights)
	if locked:
		root.visible = false
		_set_collisions_enabled(root, false)
		locked_chunks.append(root)

# What each region is made of. Nothing here is solid.
func _scenery(zone: Dictionary, hell: bool, corner: Vector3, rng: RandomNumberGenerator, boxes: Array, drums: Array, lights: Array) -> void:
	var size: Vector3 = world.CHUNK
	var at := corner + Vector3(rng.randf_range(5.0, size.x - 5.0), rng.randf() * size.y, rng.randf_range(5.0, size.z - 5.0))
	var rock: Color = zone.rock
	var rim: Color = zone.rim
	var turn := rng.randf() * TAU
	var along := Vector3(sin(turn), 0, cos(turn))
	var across := along.cross(Vector3.UP)
	if hell:
		# Broken spires with fire in their seams.
		var tall := rng.randf_range(16.0, 44.0)
		var thick := rng.randf_range(3.0, 8.0)
		boxes.append(Far.item(at, Vector3(thick, tall, thick), rock, turn, rim))
		boxes.append(Far.lamp(at + Vector3(0, rng.randf_range(-0.4, 0.4) * tall, 0), Vector3(thick + 0.2, 0.5, thick + 0.2), rim * 0.8))
		return
	match zone.name:
		"THE SUMP":  # drain pipes and dripping green
			boxes.append(Far.item(at, Vector3(3.2, 3.2, 30.0), rock * 1.2, turn))
			for k in 3:
				boxes.append(Far.item(at + along * (k - 1) * 11.0, Vector3(4.0, 4.0, 1.0), rock * 0.6, turn))
			lights.append([at + along * 15.2 + Vector3(0, -4.0, 0), Vector3(0.25, 7.0, 0.25), rim * 0.7])
		"THE SPORE VAULTS":  # mushrooms taller than a house
			var tall := rng.randf_range(8.0, 20.0)
			var cap := rng.randf_range(7.0, 15.0)
			drums.append(Far.item(at, Vector3(1.8, tall, 1.8), Color(0.28, 0.24, 0.2)))
			drums.append(Far.item(at + Vector3(0, tall * 0.5, 0), Vector3(cap, 2.4, cap), Color(0.17, 0.12, 0.09), turn, rim))
			for k in 4:
				lights.append([at + Vector3(sin(k * 1.6), 0, cos(k * 1.6)) * cap * 0.28 + Vector3(0, tall * 0.5 - 2.0, 0), Vector3.ONE * 0.45, rim])
		"THE OSSUARY":  # ribs and a skull
			var bone := Color(0.55, 0.5, 0.4)
			for k in 5:
				var spine := at + along * k * 3.4
				for side in [-1.0, 1.0]:
					boxes.append(Far.item(spine + across * side * 5.0, Vector3(0.7, 9.0, 0.7), bone, turn))
					boxes.append(Far.item(spine + across * side * 2.8 + Vector3(0, 4.8, 0), Vector3(4.6, 0.7, 0.7), bone * 0.8, turn))
			boxes.append(Far.item(at - along * 4.0 + Vector3(0, 4.0, 0), Vector3(4.5, 4.0, 4.5), bone, turn))
			for side in [-1.0, 1.0]:
				lights.append([at - along * 6.4 + across * side * 1.1 + Vector3(0, 4.4, 0), Vector3.ONE * 0.8, rim])
		"THE PSYCHOSIS HOLLOW":  # eyes, and frames hung one inside another
			if rng.randf() < 0.5:
				lights.append([at, Vector3(2.8, 0.9, 0.4), Color(0.5, 0.42, 0.3)])
				lights.append([at, Vector3(0.6, 1.0, 0.5), Color(0.05, 0.0, 0.06)])
			else:
				for k in 4:
					var wide := 14.0 - k * 3.0
					var colour: Color = rim * (0.8 - k * 0.12)
					var middle_at := at + Vector3(0, 0, k * 0.2)
					for side in [-1.0, 1.0]:
						lights.append([middle_at + Vector3(0, side * wide * 0.5, 0), Vector3(wide, 0.2, 0.2), colour])
						lights.append([middle_at + Vector3(side * wide * 0.5, 0, 0), Vector3(0.2, wide, 0.2), colour])
		_:  # black shards with a cold seam
			for k in 3:
				var tall := rng.randf_range(10.0, 26.0)
				var spot := at + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))
				boxes.append(Far.item(spot, Vector3(1.8, tall, 1.8), rock, turn + k, rim))
				lights.append([spot + Vector3(0, tall * 0.5 + 0.5, 0), Vector3.ONE * 0.5, rim])

# ---------------------------------------------------------------- while playing

func _station_loot(step: Dictionary) -> void:
	var kinds := ["shotgun", "ammo", "launcher", "laser", "health", "flak", "sniper", "flak"]
	game.take_sky_loot([{"pos": step.at + Vector3(3, 0.7, 0), "kind": "health"},
		{"pos": step.at + Vector3(-3, 0.7, 0), "kind": kinds[step.station]}])

# Makes the next batch, one step after another, so you watch it come.
func _unlock() -> void:
	if unlocked >= batches.size():
		return
	_build_batch(unlocked)
	var batch: Dictionary = batches[unlocked]
	unlocked += 1
	batch.node.visible = true
	for i in batch.steps.size():
		var node: Node3D = batch.steps[i]
		node.visible = false
		var tween := node.create_tween()
		tween.tween_interval(0.05 + i * 0.16)
		tween.tween_callback(func():
			node.visible = true
			node.position.y = -5.0
			_set_collisions_enabled(node, true))
		tween.tween_property(node, "position:y", 0.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		if i == batch.steps.size() - 1:
			for station in route:
				if station.station == unlocked - 1:
					tween.tween_callback(_station_loot.bind(station))
	game._play_cue("pickup")
	if not opened:
		opened = true
		zero_altar.visible = true
		for root in locked_chunks:
			if is_instance_valid(root):
				root.visible = true
				_set_collisions_enabled(root, true)
		locked_chunks.clear()

func update(delta: float, player_at: Vector3) -> void:
	var eye: float = game.camera.global_position.y
	for echo in echoes:
		if echo.global_position.distance_squared_to(player_at) < 10000:
			# As the false ledge passes out of sight it moves to the other side.
			if not game.camera.is_position_in_frustum(echo.global_position):
				echo.position.x = echo.get_meta("rest_x", echo.position.x)
				if not echo.has_meta("rest_x"):
					echo.set_meta("rest_x",echo.position.x)
				echo.position.x += 6.0 if int(Time.get_ticks_msec()/2400) % 2 else 0.0
			echo.visible = echo.global_position.distance_to(player_at) > 4.0
	for part in sections:
		part[0].visible = (opened or part[2] >= 0.0) and eye < part[1] + 320.0 and eye > part[2] - 320.0
	gate.visible = gate.visible and unlocked > 5
	for k in batches.size():
		var near: bool = k < unlocked and eye < batches[k].high + 320.0 and eye > batches[k].low - 320.0
		batches[k].node.visible = near
		for dressed: Node3D in dressing.get(k, []):
			dressed.visible = near
	var hell: bool = eye < world.height_of(world.HELL_FROM)
	lake.visible = hell
	embers.visible = hell
	if hell:
		lake.position = Vector3(player_at.x, LAKE, player_at.z)
		embers.position = player_at + Vector3(0, -8, 0)
	if player_at.y >= world.SURFACE_FROM:
		below = false
	if game.game_state != "playing" or player_at.y >= world.SURFACE_FROM:
		held = 0.0
		return
	var player: CharacterBody3D = game.player
	burn_wait = maxf(0.0, burn_wait - delta)
	if player_at.y < LAKE + 1.5 and burn_wait <= 0.0:
		burn_wait = 1.0
		game._narrate("HELLFIRE — BACK TO THE TOP", 2.5, 3)
		game._player_damage(100)
		return
	var down := player.is_on_floor()
	if down and player_at.y < 1.2:
		var below_before := below
		below = true
		if not below_before and player_at.distance_to(zero) < 6.0:
			unharmed = true
		if unlocked == 0 and player_at.distance_to(zero) < 6.0:
			_unlock()
		for step in route:
			if step.station >= 0 and step.batch < unlocked and absf(player_at.y - step.at.y) < 1.5 and player_at.distance_to(step.at) < step.half * 1.5:
				if step.station > reached:
					_arrive(step)
				if step.station == unlocked - 1:
					_unlock()
	var standing := false
	for altar: Vector3 in altars:
		if down and opened and player_at.distance_to(altar) < 2.4:
			standing = true
			if held == 0.0:
				game._narrate("STAY IN THE LIGHT", HOLD, 2)
			held += delta
			if held >= HOLD:
				held = 0.0
				player.position = world.home + Vector3(0, 1.2, 5)
				player.velocity = Vector3.ZERO
				world.peak = player.position.y
				world._stream(player.position, 10000)
				game._narrate("UP. PLATFORM 100", 2.5, 3)
			break
	if not standing:
		held = 0.0

func _arrive(step: Dictionary) -> void:
	reached = step.station
	if STATIONS[step.station][0] == -666 and unharmed:
		game.take_sky_loot([{"pos": step.at + Vector3.UP, "kind": "fury"}])
		game._play_cue("shield")
	var data: Array = STATIONS[step.station]
	game._narrate("PLATFORM %d. %s" % [data[0], data[1]], 3.5, 3)
	# Something was waiting. At the bottom, the biggest of them.
	if step.station == STATIONS.size() - 1:
		world.request_creature("boss_hell", step.at + Vector3(0, 14.0, 26.0))
	var pool: Array = _zone_of(data[0]).pool
	for i in 2 + step.station / 2:
		var angle: float = i * 2.4
		world.request_creature(pool[i % pool.size()], step.at + Vector3(sin(angle) * 16.0, 6.0, cos(angle) * 16.0))

func reset() -> void:
	held = 0.0
	burn_wait = 0.0
	below = false

func reverses(at: Vector3) -> bool:
	var level: int = world.number_at(at.y)
	return opened and level <= -400 and level > -600

func rules(at: Vector3) -> Dictionary:
	var gravity: float = 1.0 if at.y > -3.0 else _zone(at).gravity
	return {"gravity": gravity, "jump": 1.0, "air_jump": 1.0}

func biome_at(at: Vector3) -> int:
	return 0 if not opened or at.y > -3.0 else _zone(at).biome

func air(at: Vector3) -> Dictionary:
	var under := smoothstep(8.0, -30.0, at.y)
	if under <= 0.0:
		return {}
	var zone := _zone(at)
	var hell: bool = at.y < world.height_of(world.HELL_FROM)
	var found := {"fog": zone.fog, "ambient": zone.ambient, "energy": 2.7, "sky_cover": under, "trip": zone.trip,
		"density": lerpf(0.0012, 0.0022 if hell else 0.0065, under), "space": 0.0, "open": 0.0}
	if under >= 1.0:
		found["far"] = 1200.0 if hell else 700.0
	return found

func region_name(at: Vector3) -> String:
	if not opened or at.y > -3.0:
		return ""
	return _zone(at).name

func creature_pool(at: Vector3):
	return null if not opened or at.y > -6.0 else _zone(at).pool

# No falling past what has been made: miss the last of it and you come round again.
func fall_loops(at: Vector3, _fallen: float) -> int:
	if at.y < LAKE + 1.5:
		return 1
	if at.y >= 0.0:
		return -1
	var bottom: float = 0.0 if unlocked == 0 else batches[unlocked - 1].low
	if unlocked == batches.size():
		return 0  # all made: the fire is the end of it
	return 1 if at.y < bottom - 10.0 else 0

# Fell while working down: the deepest station catches you, or platform 0. Fell from the
# sky, or into the fire: the usual way round.
func loop_to(_at: Vector3) -> Vector3:
	if not below or _at.y < LAKE + 1.5:
		return Vector3.INF
	for step in route:
		if reached >= 0 and step.station == reached:
			return step.at + Vector3(0, 1.5, 0)
	return zero + Vector3(0, 1.5, 0)
