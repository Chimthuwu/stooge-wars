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
const Highways = preload("res://sky/highways.gd")
const Landmarks = preload("res://sky/landmarks.gd")

const ROUTE_SEED := 6660
const LAKE := -3033.0        # the sea of fire under the throne
const HOLD := 3.0            # seconds in a station's light before it takes you up
const BATCH := [10, 10, 14, 20, 20, 10, 16, 20]  # steps made at once, one batch per station
const START := PI * 0.72     # where round the column platform 0 hides
const DECK := 7.0            # a platform 0 is this wide
const TILE := 440.0          # platform 0s are drawn in tiles this wide, so far ones are culled
const CELL := 64.0           # and found by a grid of this size
const CORE := 1100.0         # inside this far from the middle of the city they stand closer
const ROWS := [[2, 112.0], [3, 168.0]]   # city: street lines between rows (in blocks), and the gap along a row
const CITY := [-40, 41]      # first and last street line, in blocks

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
		"pool": ["butt", "gazer", "eyebat"]},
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
var pillars_section: Array = []   # the ring of mountain-high columns round the fire; Crawling Out of Hell takes it down
var throne_section: Array = []   # the head's entry in `sections`, so a mode can keep it out of sight
var locked_chunks: Array[Node3D] = []
var movers: Array = []
var batches: Array = []      # {node, steps, high, low}; the first `unlocked` exist
var dressing: Dictionary = {} # batch -> what sky/wonder.gd hung round it
var unlocked := 0
var unharmed := false
var below := false           # stood down here since last up in the sky
var zero := Vector3.ZERO     # the top of the platform 0 the way down starts from
var zero_base := Vector3.ZERO  # where that was when it was planned; the route is planned from here
var shift := Vector3.ZERO    # how far the whole descent has moved to start from the platform last landed on
var zeros: Array = []        # the top middle of every platform 0 in the world
var _zero_cells: Dictionary = {}  # grid cell -> indexes into zeros
var zero_altars: Node3D      # the way up on every platform 0, shown once the way down is open
var zero_label: Label3D      # one sign, moved to the nearest of them
var label_wait := 0.0
var _dressed_from: Dictionary = {}  # dressing node -> where it stood before the descent moved
var gate: Node3D
var shaft: Node3D           # the far scenery under the decks: what looking down finds
var lake: MeshInstance3D
var embers: Node3D
var echoes: Array[MeshInstance3D] = []
var opened := false
var thread := 260.0            # how tall the light over a platform 0 stands
var gate_from := 6             # how much of the way down exists before the Black Gate shows
var hell_mode := false         # Crawling Out of Hell (sky/hell_world.gd): the fire sends you back to hell_start
var hell_start := Vector3.INF
const CLIMB_FLOOR := -2900.0   # a checkpoint above this is on the climb, not in the crypt or the Expanse
const CLIMB_DROP := 260.0     # metres under that checkpoint at which a fall from the climb is a fall into nothing
var hell_axis := PackedVector3Array()   # the climb's line: from the throne to platform 0

func _near_axis(at: Vector3, within: float) -> bool:
	var a := Vector2(hell_axis[0].x, hell_axis[0].z)
	var b := Vector2(hell_axis[1].x, hell_axis[1].z)
	var p := Vector2(at.x, at.z)
	var ab := b - a
	var t := 0.0 if ab.length_squared() < 0.01 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t) < within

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
	_build_shaft()
	# Each stretch of the way down is batched by itself, so it can still be hidden.
	var kept: Array = [lake, zero_altars]
	for batch in batches:
		kept.append(batch.node)
	for part in sections:
		kept.append(part[0])
		world.Batch.merge(part[0])
	world.Batch.merge(self, kept)

# ---------------------------------------------------------------- the plan

func _zone_of(number: int) -> Dictionary:
	var zones: Array = world.depth_zones() if world.has_method("depth_zones") else ZONES
	for zone in zones:
		if number >= zone.below:
			return zone
	return zones[-1]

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
	zero_base = zero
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
	_scatter()
	var ground := Node3D.new()
	add_child(ground)
	var faint := Color(0.3, 0.3, 0.23)
	var glow_up: Material = world.glow(Color(0.6, 0.58, 0.48))
	var altar_glow: Material = world.glow(Color(0.52, 0.56, 0.36))
	var slab: Material = world.matte(Color(0.2, 0.18, 0.16))
	var number := TextMesh.new()
	number.text = "0"
	number.font_size = 160
	number.pixel_size = 0.04
	number.depth = 0.01
	zero_altars = Node3D.new()
	zero_altars.visible = false
	add_child(zero_altars)
	# Everything is drawn in tiles, a few multimeshes each, so the far ones are culled. Only
	# the bodies are one to a platform: a shared box, nothing else.
	var tiles: Dictionary = {}
	for at: Vector3 in zeros:
		var key := Vector2i(floori(at.x / TILE), floori(at.z / TILE))
		if not tiles.has(key):
			tiles[key] = {"slabs": [], "numbers": [], "lights": [], "pools": [], "beams": []}
		var tile: Dictionary = tiles[key]
		var turn := Basis(Vector3.UP, START)
		tile.slabs.append(Transform3D(turn, at + Vector3(0, -0.5, 0)))
		tile.numbers.append(Transform3D(turn * Basis(Vector3.RIGHT, -PI * 0.5), at + Vector3(0, 0.03, 0)))
		tile.lights.append([at + Vector3(0, thread * 0.5, 0), Vector3(0.25, thread, 0.25), faint])
		_edges(tile.lights, at, DECK * 0.5, START, faint)
		var way := _altar_at(at)
		tile.pools.append(Transform3D(Basis(Vector3.UP, PI * 0.25), way + Vector3(0, 0.06, 0)))
		tile.beams.append([way + Vector3(0, 19.0, 0), Vector3(0.22, 30.0, 0.22), Color(0.62, 0.66, 0.42)])
		_solid(ground, at + Vector3(0, -0.5, 0), Vector3(DECK, 1.0, DECK), START)
	for key in tiles:
		var tile: Dictionary = tiles[key]
		_instances(ground, world.box_mesh(Vector3(DECK, 1.0, DECK)), slab, tile.slabs, 1500.0)
		_instances(ground, number, glow_up, tile.numbers, 900.0)
		_lights(ground, tile.lights)
		_instances(zero_altars, world.box_mesh(Vector3(3.4, 0.1, 3.4)), altar_glow, tile.pools, 400.0)
		_lights(zero_altars, tile.beams)
	# One sign for the way up, put by whichever is nearest.
	zero_label = _altar_sign()
	zero_label.visible = false
	add_child(zero_label)

# Where the way up stands on a platform 0: the edge away from the way down.
func _altar_at(deck: Vector3) -> Vector3:
	return deck - Vector3(cos(START), 0, -sin(START)) * 2.8

# Many copies of one mesh in a single node.
func _instances(parent: Node3D, mesh: Mesh, material: Material, spots: Array, range_end: float) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = range_end
	parent.add_child(node)

# ---- where the platform 0s are

# Platform 0 is the only deck there is under the clouds, so it is put under every way a
# fall can end: in the city, a staggered scatter of them along the street lines (closer
# together near the middle), each clear of towers, giants, landmarks, roads and their piers.
# Always the same, so it is the same for everyone. Any other world has the one.
func _scatter() -> void:
	zeros = [zero]
	if world.has_method("zero_spots"):
		zeros.append_array(world.zero_spots())
	elif world.look_index == 0 and world.has_method("tower"):
		var piers := _piers()
		for family in ROWS.size():
			var every: int = ROWS[family][0]
			var gap: float = ROWS[family][1]
			var row := 0
			for line in range(CITY[0], CITY[1] + 1, every):
				var z := line * 44.0
				var x := CITY[0] * 44.0 - gap * 0.5 * (row % 2)
				row += 1
				while x < (CITY[1] + 1) * 44.0:
					# The two scatters overlap a little where they meet, so no seam is left bare.
					var far := Vector2(x, z).length()
					if far < CORE if family == 0 else far >= CORE - 50.0:
						var spot := _free_deck(x, z, piers)
						if spot != Vector3.INF and Vector2(spot.x - zero.x, spot.z - zero.z).length() > 55.0:
							zeros.append(spot)
					x += gap
	_zero_cells.clear()
	for i in zeros.size():
		var at: Vector3 = zeros[i]
		var key := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		if not _zero_cells.has(key):
			_zero_cells[key] = []
		_zero_cells[key].append(i)

# Where the piers of the roads stand on the ground: the world's own spacing.
func _piers() -> Array:
	var found: Array = []
	Highways._make_loops()
	for loop in Highways.loops:
		var s: float = Highways.PYLON_EVERY * 0.5
		while s < float(loop.total):
			found.append(Highways.sample(loop, s).at)
			s += Highways.PYLON_EVERY
	return found

# Whether a deck here keeps three quarters of a metre off the foot of every tower round it, whatever its width.
func _off_towers(at: Vector3) -> bool:
	var x := floori(at.x / world.BLOCK)
	var z := floori(at.z / world.BLOCK)
	for i in range(x - 1, x + 2):
		for k in range(z - 1, z + 2):
			var here: Dictionary = world.tower(i, k)
			if here.top > 0.0 and maxf(absf(at.x - (i + 0.5) * world.BLOCK), absf(at.z - (k + 0.5) * world.BLOCK)) < here.width * 0.5 + DECK * 0.7071 + 0.75:
				return false
	return true

# A clear place for a deck on this street line, near x, or INF. Sliding along the street
# is allowed, and then down the cross streets either side, but never so far that it crowds
# the next one.
func _free_deck(x: float, z: float, piers: Array) -> Vector3:
	var tries: Array = []
	for slide in [0.0, 10.0, -10.0, 20.0, -20.0, 30.0, -30.0, 40.0, -40.0]:
		tries.append(Vector2(x + slide, z))
	var cross: float = roundf(x / 44.0) * 44.0
	for out in [0.0, 12.0, -12.0, 24.0, -24.0, 36.0, -36.0]:
		tries.append(Vector2(cross, z + out))
	for spot: Vector2 in tries:
		var at := Vector3(spot.x, 0.0, spot.y)
		var clear := _off_towers(at) and not Landmarks.blocks(at, 14.0)
		for height in [0.0, 40.0]:
			if clear and world.blocked(Vector3(at.x, height, at.z), 0.0):
				clear = false
		if clear:
			for pier: Vector2 in piers:
				if maxf(absf(pier.x - at.x), absf(pier.y - at.z)) < 12.0:
					clear = false
					break
		if clear:
			return at
	return Vector3.INF

# The top of the platform 0 within `reach` of a spot, or INF. Nearest, if several.
func deck_near(at: Vector3, reach: float = 6.0) -> Vector3:
	var best := Vector3.INF
	var best_gap := reach
	var span := ceili(reach / CELL)
	var here := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for i in range(here.x - span, here.x + span + 1):
		for k in range(here.y - span, here.y + span + 1):
			for index: int in _zero_cells.get(Vector2i(i, k), []):
				var gap := at.distance_to(zeros[index])
				if gap < best_gap:
					best_gap = gap
					best = zeros[index]
	return best

# The signpost over the way up that stands where you are.
func _altar_sign() -> Label3D:
	var label := Label3D.new()
	label.text = "THE WAY UP\nstand in the light"
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.font_size = 64
	label.modulate = Color(0.75, 0.74, 0.56)
	label.visibility_range_end = 60.0
	return label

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
	pillars_section = [node, top, LAKE]
	sections.append(pillars_section)
	_build_throne()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1100, 1100)
	lake = world.decoration(self, Vector3(middle.x, LAKE, middle.z), sheet, Lava.material())
	lake.visible = false
	embers = Node3D.new()
	add_child(embers)
	Lava._embers(embers, Vector3.ZERO, Vector3(24, 8, 24), 90)
	embers.visible = false

# ---------------------------------------------------------------- the shaft under the decks

# What lies under the decks before any of the way down is made: a field of far, unsolid shapes
# hanging in the dark, lit only at their rims, and a distant echo of the way down through it. It
# is two batches (the far layer's material and the lights no haze hides), so looking down from a
# platform 0 finds a shaft with something in it instead of empty cloud. Nothing here is solid,
# nothing moves, and none of it is the route: the fall still ends where it always did.
func _build_shaft() -> void:
	shaft = Node3D.new()
	add_child(shaft)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([ROUTE_SEED, "shaft", world.look_index])
	var shapes: Array = []
	var lights: Array = []
	# Rough walls of rock, thinning out with distance, from under the decks far down. Nothing
	# crowds the drop itself: the first of them stands well out, so looking over the edge reads
	# as a fall.
	for i in 150:
		var angle := rng.randf() * TAU
		var out := 200.0 + pow(rng.randf(), 0.7) * 1300.0
		var low := -rng.randf_range(40.0, 1180.0)
		var tall := rng.randf_range(60.0, 240.0) * (1.0 + out / 1100.0)
		var wide := rng.randf_range(20.0, 70.0) * (1.0 + out / 1100.0)
		var zone := _zone_of(world.number_at(low))
		shapes.append(Far.item(_spot(angle, out, low + tall * 0.5), Vector3(wide, tall, wide), zone.rock * 0.75, angle + rng.randf(), zone.rim * 0.7))
	# Ledges, and the decks a long fall has to pass.
	for i in 80:
		var angle := rng.randf() * TAU
		var out := 220.0 + pow(rng.randf(), 0.8) * 1180.0
		var low := -rng.randf_range(50.0, 1150.0)
		var zone := _zone_of(world.number_at(low))
		var wide := rng.randf_range(20.0, 60.0) * (1.0 + out / 1200.0)
		var at := _spot(angle, out, low)
		shapes.append(Far.item(at, Vector3(wide, 1.6, wide * rng.randf_range(0.55, 1.0)), zone.rock * 1.1, angle, zone.rim))
		if i % 4 == 0:
			lights.append([at + Vector3(0, 0.5, 0), Vector3.ONE * 0.8, zone.rim * 0.8])
	# A far echo of the way down: a spiral of small lit decks, so the shaft reads as a way rather
	# than a pit, and the eye follows the lights into the dark.
	var angle := START + 0.9
	for i in 90:
		var height := -28.0 - pow(i, 1.5) * 2.2
		angle += 0.34
		var zone := _zone_of(world.number_at(height))
		var spot := _spot(angle, 165.0 + sin(i * 0.31) * 45.0, height)
		var wide := rng.randf_range(4.5, 9.0)
		shapes.append(Far.item(spot, Vector3(wide * 2.0, 1.2, wide * 2.0), zone.rock * 1.2, angle, zone.rim))
		lights.append([spot + Vector3(0, 0.5, 0), Vector3.ONE * 0.9, zone.rim])
	# A broken floor far under everything, so even the bottom of the view has something to end at.
	for i in 60:
		var way := TAU * i / 60.0
		var spot := _spot(way, rng.randf_range(120.0, 900.0), -1120.0 - rng.randf() * 60.0)
		shapes.append(Far.item(spot, Vector3(rng.randf_range(40.0, 110.0), 8.0, rng.randf_range(40.0, 110.0)), Color(0.07, 0.06, 0.06), way, Color(0.36, 0.04, 0.03)))
	Far.fill(Far.batch(shaft, Far.box(), rock_material), shapes)
	_lights(shaft, lights)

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
	throne_section = [node, world.height_of(-690), LAKE]
	sections.append(throne_section)

# ---------------------------------------------------------------- the caverns

func _box_solid(at: Vector3, size: Vector3, turn: float) -> Dictionary:
	return {"shape": "box", "at": at, "size": size, "turn": turn}

# A cylinder collider: radius and height of the solid, centred on `at`.
func _cylinder_solid(at: Vector3, radius: float, height: float) -> Dictionary:
	return {"shape": "cylinder", "at": at, "size": Vector3(radius, height, radius), "turn": 0.0}

# One StaticBody3D for the whole chunk, a CollisionShape3D for each solid piece. It is a child of the
# chunk's root, so it lives and goes with the chunk, and the locked-chunk code switches its shapes
# off and on with the rest of the chunk. Shapes are shared by size.
func _collide(root: Node3D, solids: Array) -> void:
	if solids.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "DepthsSolids"
	for piece in solids:
		var shape := CollisionShape3D.new()
		var size: Vector3 = piece.size
		if piece.shape == "box":
			shape.shape = world._shared(["box_shape", size], func():
				var made := BoxShape3D.new()
				made.size = size
				return made)
		else:
			shape.shape = world._shared(["cylinder_shape", size], func():
				var made := CylinderShape3D.new()
				made.radius = size.x
				made.height = size.y
				return made)
		shape.transform = Transform3D(Basis(Vector3.UP, piece.turn), piece.at)
		body.add_child(shape)
	root.add_child(body)

func fill_chunk(root: Node3D, corner: Vector3, _key: Vector3i, rng: RandomNumberGenerator) -> void:
	var locked := corner.y < 0.0 and not opened
	var size: Vector3 = world.CHUNK
	var centre := corner + size * 0.5
	var out := Vector2(centre.x - middle.x - shift.x, centre.z - middle.z - shift.z).length()
	# Keep the ground ring and the line of the descent clear.
	if (centre.y > -28.0 and (out < ring + 45.0 or deck_near(centre, 34.0) != Vector3.INF)) or absf(out - ring) < 28.0 or corner.y < LAKE:
		return
	# Nothing in the way of a station, or of the face at the bottom.
	if (centre.y < -2850.0 and out < 170.0) or route.any(func(s): return s.station >= 0 and centre.distance_to(_at(s)) < 50.0):
		return
	if world.has_method("deep_blocked") and world.deep_blocked(centre - shift):
		return
	# Crawling Out of Hell is built by hand (sky/hell_level.gd): no random scenery over it.
	if hell_mode and hell_start != Vector3.INF and Vector2(centre.x - hell_start.x, centre.z - hell_start.z).length() < 340.0 and centre.y > -3060.0 and centre.y < -2880.0:
		return
	if hell_mode and hell_axis.size() == 2 and centre.y > -3060.0 and centre.y < 40.0 and _near_axis(centre, 125.0):
		return   # the lane the climb's throws fly through stays clear of scenery
	var zone := _zone(centre)
	var hell: bool = centre.y < world.height_of(world.HELL_FROM)
	if hell_mode and hell:
		return   # Journey has its own scenery: the Depths' red spires are not part of it
	var boxes: Array = []
	var drums: Array = []
	var lights: Array = []
	var solids: Array = []
	if rng.randf() < 0.4:
		_scenery(zone, hell, corner, rng, boxes, drums, lights, solids)
	_shapes(root, Far.box(), boxes)
	_shapes(root, Far.drum(), drums)
	_lights(root, lights)
	_collide(root, solids)
	if locked:
		root.visible = false
		_set_collisions_enabled(root, false)
		locked_chunks.append(root)

# What each region is made of. Only the substantial pieces are also solid (listed in `solids`):
# mushrooms (stalk and cap), drain pipes, the skull, black shards and the spires of Hell. Ribs,
# lights, seams and frames are dressing and stay without collision.
func _scenery(zone: Dictionary, hell: bool, corner: Vector3, rng: RandomNumberGenerator, boxes: Array, drums: Array, lights: Array, solids: Array) -> void:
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
		solids.append(_box_solid(at, Vector3(thick, tall, thick), turn))
		return
	match zone.name:
		"THE SUMP":  # drain pipes and dripping green
			boxes.append(Far.item(at, Vector3(3.2, 3.2, 30.0), rock * 1.2, turn))
			solids.append(_box_solid(at, Vector3(3.2, 3.2, 30.0), turn))
			for k in 3:
				boxes.append(Far.item(at + along * (k - 1) * 11.0, Vector3(4.0, 4.0, 1.0), rock * 0.6, turn))
			lights.append([at + along * 15.2 + Vector3(0, -4.0, 0), Vector3(0.25, 7.0, 0.25), rim * 0.7])
		"THE SPORE VAULTS":  # mushrooms taller than a house
			var tall := rng.randf_range(8.0, 20.0)
			var cap := rng.randf_range(7.0, 15.0)
			drums.append(Far.item(at, Vector3(1.8, tall, 1.8), Color(0.28, 0.24, 0.2)))
			drums.append(Far.item(at + Vector3(0, tall * 0.5, 0), Vector3(cap, 2.4, cap), Color(0.17, 0.12, 0.09), turn, rim))
			# The drum mesh tapers (top radius 0.5, foot 0.38 of its width): the mean keeps the landing
			# surface within a few tenths of the visible top and the sides within a few tenths of the cap.
			solids.append(_cylinder_solid(at, 0.5 * 1.8 * 0.89, tall))
			solids.append(_cylinder_solid(at + Vector3(0, tall * 0.5, 0), 0.5 * cap * 0.88, 2.4))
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
			solids.append(_box_solid(at - along * 4.0 + Vector3(0, 4.0, 0), Vector3(4.5, 4.0, 4.5), turn))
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
				solids.append(_box_solid(spot, Vector3(1.8, tall, 1.8), turn + k))
				lights.append([spot + Vector3(0, tall * 0.5 + 0.5, 0), Vector3.ONE * 0.5, rim])

# ---------------------------------------------------------------- while playing

func _station_loot(step: Dictionary) -> void:
	var kinds := ["shotgun", "ammo", "launcher", "laser", "health", "flak", "sniper", "flak", "rail", "nailer", "arc", "grenade", "saw", "sticky", "glaive", "thump"]
	var at := _at(step)
	game.take_sky_loot([{"pos": at + Vector3(3, 0.7, 0), "kind": "health"},
		{"pos": at + Vector3(-3, 0.7, 0), "kind": kinds[step.station]}])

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
		zero_altars.visible = true
		for root in locked_chunks:
			if is_instance_valid(root):
				root.visible = true
				_set_collisions_enabled(root, true)
		locked_chunks.clear()

func update(delta: float, player_at: Vector3) -> void:
	var eye: float = game.camera.global_position.y
	# The sections used to stop 320 m below the camera whichever way you faced, so looking down the shaft
	# cut the descent off and left its platforms hanging in the dark.
	var under: float = 320.0 + down_look() * 760.0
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
		part[0].visible = (opened or part[2] >= 0.0) and eye < part[1] + 320.0 and eye > part[2] - under
	gate.visible = gate.visible and unlocked >= gate_from
	# The shaft under the decks is City to Moon's; Crawling Out of Hell has its own dark.
	shaft.visible = not hell_mode
	for k in batches.size():
		var near: bool = k < unlocked and eye < batches[k].high + 320.0 and eye > batches[k].low - under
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
	if player_at.y < LAKE + 1.5 and burn_wait <= 0.0 and not world.has_method("zero_spots"):
		burn_wait = 1.0
		game._narrate("YOU WOKE AGAIN" if hell_mode else "HELLFIRE — BACK TO THE TOP", 2.5, 3)
		game._player_damage(100)
		return
	var down := player.is_on_floor()
	if down and player_at.y < zero.y + 1.2:
		var below_before := below
		below = true
		# Landing on any platform 0 from the sky: the way down starts from there.
		var deck := deck_near(player_at)
		if not below_before and deck != Vector3.INF:
			unharmed = true
			_anchor(deck)
		_landing(player_at, deck)
	var standing := down and opened and not hell_mode and _in_light(player_at)
	if standing:
		if held == 0.0:
			game._narrate("STAY IN THE LIGHT", HOLD, 2)
		held += delta
		if held >= HOLD:
			held = 0.0
			player.position = world.way_up()
			player.velocity = Vector3.ZERO
			world.peak = player.position.y
			world._stream(player.position, 10000)
			game._narrate("UP. PLATFORM %d" % world.number_at(player.position.y), 2.5, 3)
	else:
		held = 0.0
	# The sign over the way up sits on whichever platform 0 is near.
	label_wait -= delta
	if label_wait <= 0.0:
		label_wait = 0.4
		var near := deck_near(player_at, 70.0) if opened and player_at.y < zero.y + 40.0 else Vector3.INF
		zero_label.visible = near != Vector3.INF
		if near != Vector3.INF:
			zero_label.position = _altar_at(near) + Vector3(0, 3.6, 0)

# Stood on something down here: what that makes appear. deck: the platform 0 underfoot, or INF.
func _landing(player_at: Vector3, deck: Vector3) -> void:
	if unlocked == 0 and deck != Vector3.INF:
		_unlock()
	for step in route:
		if step.station >= 0 and step.batch < unlocked and absf(player_at.y - _at(step).y) < 1.5 and player_at.distance_to(_at(step)) < step.half * 1.5:
			if step.station > reached:
				_arrive(step)
			if step.station == unlocked - 1:
				_unlock()

# Where a step of the route is now: the route is planned round the first platform 0,
# and the whole of it moves to start from whichever one you landed on last.
func _at(step: Dictionary) -> Vector3:
	return step.at + shift

# Whether a spot is in the pool of light of the way up: a station's, or one on a platform 0.
func _in_light(at: Vector3) -> bool:
	for altar: Vector3 in altars:
		if at.distance_to(altar + shift) < 2.4:
			return true
	var deck := deck_near(at, 6.0)
	return deck != Vector3.INF and at.distance_to(_altar_at(deck)) < 2.4

# The way down starts from this platform 0: everything made for it moves there.
func _anchor(deck: Vector3) -> void:
	var to := deck - zero_base
	zero = deck
	if to.is_equal_approx(shift):
		return
	shift = to
	for batch in batches:
		batch.node.position = shift
	for part in sections:
		part[0].position = shift
	for k in dressing:
		for dressed: Node3D in dressing[k]:
			if not _dressed_from.has(dressed):
				_dressed_from[dressed] = dressed.position
			dressed.position = _dressed_from[dressed] + shift

func _arrive(step: Dictionary) -> void:
	reached = step.station
	if STATIONS[step.station][0] == -666 and unharmed:
		game.take_sky_loot([{"pos": _at(step) + Vector3.UP, "kind": "fury"}])
		game._play_cue("shield")
	var data: Array = STATIONS[step.station]
	game._narrate("PLATFORM %d. %s" % [data[0], data[1]], 3.5, 3)
	# Something was waiting. At the bottom, the biggest of them.
	if step.station == STATIONS.size() - 1:
		world.request_creature("boss_hell", _at(step) + Vector3(0, 14.0, 26.0))
	var pool: Array = _zone_of(data[0]).pool
	for i in 2 + step.station / 2:
		var angle: float = i * 2.4
		world.request_creature(pool[i % pool.size()], _at(step) + Vector3(sin(angle) * 16.0, 6.0, cos(angle) * 16.0))

func reset() -> void:
	held = 0.0
	burn_wait = 0.0
	below = false

func reverses(at: Vector3) -> bool:
	var level: int = world.number_at(at.y)
	return opened and level <= -400 and level > -600

func rules(at: Vector3) -> Dictionary:
	# Crawling Out of Hell is a climb of authored throws: its physics are the same all the way.
	var gravity: float = 1.0 if (at.y > zero.y - 3.0 or hell_mode) else _zone(at).gravity
	return {"gravity": gravity, "jump": 1.0, "air_jump": 1.0}

func biome_at(at: Vector3) -> int:
	return 0 if not opened or at.y > zero.y - 3.0 or hell_mode else _zone(at).biome

# How hard you are looking down, 0 level .. 1 straight down, held with hysteresis so tilting past the
# edge does not pump the fog.
var looking_down := false

func down_look() -> float:
	if not game or not is_instance_valid(game.camera):
		return 0.0
	var pitch: float = -game.camera.global_transform.basis.z.y
	looking_down = pitch < (-0.35 if looking_down else -0.6)
	return clampf((-pitch - 0.35) / 0.5, 0.0, 1.0) if looking_down else 0.0

func air(at: Vector3) -> Dictionary:
	var under := smoothstep(8.0, minf(-30.0, zero.y + 20.0), at.y)
	if under <= 0.0:
		return {}
	var down := down_look()
	var zone := _zone(at)
	var hell: bool = at.y < world.height_of(world.HELL_FROM)
	var found := {"fog": zone.fog, "ambient": zone.ambient, "energy": 2.7, "sky_cover": under, "trip": zone.trip,
		"density": lerpf(0.0012, 0.0022 if hell else 0.0065, under), "space": 0.0, "open": 0.0}
	if hell_mode and hell:
		# Crawling Out of Hell: dark and close. You see the lit edges of the next platform, not the way.
		# Out in the guardian's domain (south) or on the chain island (east) it opens up: the fire and the
		# red sky of the Depths proper, which is what the dark was hiding.
		var out := 0.0
		if hell_start != Vector3.INF:
			out = maxf(smoothstep(hell_start.z + 90.0, hell_start.z + 140.0, at.z), smoothstep(hell_start.x + 100.0, hell_start.x + 140.0, at.x))
		found["fog"] = Color(0.006, 0.006, 0.016).lerp(Color(0.04, 0.028, 0.08), out)
		found["ambient"] = Color(0.23, 0.24, 0.33).lerp(Color(0.32, 0.3, 0.46), out)
		found["energy"] = lerpf(1.5, found["energy"], out)
		found["density"] = lerpf(0.0075, found["density"], out)
	if under >= 1.0:
		# Looking down, the shaft opens: the dark is meant to hide the way ahead, not to be a wall a few
		# hundred metres under your feet.
		found["far"] = lerpf(1200.0 if hell else 700.0, 2600.0 if hell else 1800.0, down)
		found["density"] *= lerpf(1.0, 0.45, down)
	return found

func region_name(at: Vector3) -> String:
	if not opened or at.y > zero.y - 3.0:
		return ""
	return _zone(at).name

func creature_pool(at: Vector3):
	return null if not opened or at.y > zero.y - 6.0 else _zone(at).pool

# No falling past what has been made: miss the last of it and you come round again.
func fall_loops(at: Vector3, _fallen: float) -> int:
	if at.y < LAKE + 1.5:
		return 1
	if hell_mode:
		# Crawling Out of Hell: the fire takes you back, and so does a fall from the climb past everything
		# that could have caught it. The landing below is 146 m down and its galleries reach 99 m under
		# that, so 260 m under the last landing stood on is a fall into nothing; without this it ended on
		# the crypt floor, kilometres under the climb. It has to be a real fall (from the last ground, and
		# at speed), so being put somewhere else is not one.
		if hell_start != Vector3.INF and hell_start.y > CLIMB_FLOOR and at.y < hell_start.y - CLIMB_DROP and _fallen > CLIMB_DROP \
				and is_instance_valid(game) and is_instance_valid(game.player) and game.player.velocity.y < -40.0:
			return 1
		return 0
	if at.y >= zero.y:
		return -1
	# Nothing opened yet: the way down starts from a platform 0, so a fall past the sky's floor starts again.
	if unlocked == 0:
		return 1 if at.y < zero.y - 10.0 else 0
	# Opened: the Depths' scenery is solid (mushrooms, pipes, skulls, shards, spires) and is footing
	# wherever it stands, below the unlocked batches as much as beside them. The numbered platforms
	# are the route and where the rewards are, not the floor of what can be explored: so no recovery
	# for being under the last batch. What recovers you is the real bottom: the sea of fire above.
	return 0

# Fell while working down: the deepest station catches you, or platform 0. Fell from the
# sky, or into the fire: the usual way round.
func loop_to(_at: Vector3) -> Vector3:
	if hell_mode:
		return hell_start
	if not below or _at.y < LAKE + 1.5 or world.has_method("zero_spots"):
		return Vector3.INF
	for step in route:
		if reached >= 0 and step.station == reached:
			return _at(step) + Vector3(0, 1.5, 0)
	return zero + Vector3(0, 1.5, 0)
