extends Node3D
# The way to the moon, on foot: hundreds of metres of platforms winding up from home.
# Nothing carries you. plan() lays out the same steps for everyone; build() makes them.
# Only the violet knots take the grapple: every other piece of the climb is "slick".

const Far = preload("res://sky/far.gd")
const Moon = preload("res://sky/moon.gd")

const RADIUS := 28.0         # how wide the way winds
const PAD_HEIGHT := 15.0     # what a bounce plate gains
const THIN_FROM := 1080.0    # above the clouds the gravity falls away
const THIN_FULL := 1300.0
const THIN := 0.45
const CLOUD_LOW := 950.0
const CLOUD_HIGH := 1080.0
const PATTERN := ["hop", "ledge", "hop", "mover", "hop", "pad", "spinner", "swing", "grapple", "rest"]

var steps: Array = []        # {kind, at (top middle), half, pad?, anchor?}
var cells: Dictionary = {}   # Vector2i -> step places, for near()
var movers: Array = []

static var beacon: StandardMaterial3D

# How strong gravity is at a height, as a share of the usual.
static func thinness(height: float) -> float:
	return lerpf(1.0, THIN, smoothstep(THIN_FROM, THIN_FULL, height))

func plan(first: Vector3, moon: Vector3, seed_value: int, direct := false) -> void:
	if direct:
		_plan_direct(first, moon, seed_value)
		return
	# A moon hanging over the start is climbed by a ring that circles it, so any way up
	# is a way up from wherever the player stands in the city.
	if Vector2(moon.x - first.x, moon.z - first.z).length() < OVERHEAD:
		_plan_ring(first, moon, seed_value)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var toward := Vector3(moon.x - first.x, 0, moon.z - first.z).normalized()
	var end := Vector3(moon.x, 0, moon.z) - toward * (Moon.RADIUS + 42.0)
	var top := moon.y - 22.0
	var angle := atan2(-toward.z, -toward.x)
	var start := Vector3(first.x, 0, first.z) - Vector3(cos(angle), 0, sin(angle)) * RADIUS
	_add({"kind": "rest", "at": first, "half": 5.0})
	var i := 0
	while steps[-1].at.y < top:
		var kind: String = PATTERN[i % PATTERN.size()]
		i += 1
		var last: Dictionary = steps[-1]
		var s := 1.0 / thinness(last.at.y)
		var rise := 2.5 * pow(s, 0.8)
		var gap := 5.5 * pow(s, 0.7)
		var half := rng.randf_range(1.8, 2.4)
		match kind:
			"ledge":
				half = 1.3
				gap = 5.0 * pow(s, 0.7)
			"mover", "swing", "spinner":
				rise = 1.5 * pow(s, 0.8)
				gap = 4.5
				half = 2.4
			"pad":
				rise = 11.0
				gap = 6.0
				half = 3.0
				last.half = maxf(last.half, 3.0)
				last.pad = true
			"grapple":
				rise = 12.0
				gap = rng.randf_range(28.0, 36.0)  # the winding way is only 56 m across
				half = 4.0
			"rest":
				half = 6.0
		var height: float = last.at.y + rise
		var want: float = last.half + gap + half
		var middle := start.lerp(end, clampf((height - first.y) / (top - first.y), 0.0, 1.0))
		var at := Vector3.ZERO
		for turn in 320:
			at = middle + Vector3(cos(angle), 0, sin(angle)) * RADIUS
			if Vector2(at.x - last.at.x, at.z - last.at.z).length() >= want:
				break
			angle += 0.02
		at.y = height
		var step := {"kind": kind, "at": at, "half": half}
		if kind == "grapple":
			var along := Vector3(at.x - last.at.x, 0, at.z - last.at.z).normalized()
			step.anchor = at + along * 3.0 + Vector3(0, 10.0, 0)
		_add(step)
	# The last stretch, level, out over the moon's rim.
	for n in 20:
		var last: Dictionary = steps[-1]
		var flat := Vector3(moon.x - last.at.x, 0, moon.z - last.at.z)
		if flat.length() < Moon.RADIUS + 13.0:
			break
		var at: Vector3 = last.at + flat.normalized() * minf(last.half + 12.0, flat.length() - Moon.RADIUS - 8.0)
		_add({"kind": "hop", "at": at, "half": 3.0})

const RING := Moon.RADIUS + 26.0   # the ring climbs just outside the moon's rim
const OVERHEAD := 100.0            # a moon this near (sideways) to the start counts as overhead

# The moon over the start: out from the start to the ring, round it, then in onto the dome.
func _plan_ring(first: Vector3, moon: Vector3, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var axis := Vector3(moon.x, 0, moon.z)
	var out := Vector3(first.x - axis.x, 0, first.z - axis.z).normalized()
	if out == Vector3.ZERO:
		out = Vector3.RIGHT
	var rim_top := moon.y - Moon.DOME
	_add({"kind": "rest", "at": first, "half": 5.0})
	# Straight out from the middle to the ring, a hop at a time.
	while steps[-1].at.y < rim_top and _radius(steps[-1].at, axis) < RING - 6.0 and steps.size() < 60:
		var last: Dictionary = steps[-1]
		var reach := minf(12.5, RING - _radius(last.at, axis))
		var at := axis + out * (_radius(last.at, axis) + reach)
		at.y = last.at.y + 2.5
		_add({"kind": "hop", "at": at, "half": 2.0})
	# Round the ring, climbing.
	var angle := atan2(out.z, out.x)
	var i := 0
	while steps[-1].at.y < rim_top and steps.size() < 2000:
		var kind: String = PATTERN[i % PATTERN.size()]
		i += 1
		var last: Dictionary = steps[-1]
		var s := 1.0 / thinness(last.at.y)
		var rise := 2.5 * pow(s, 0.8)
		var gap := 5.5 * pow(s, 0.7)
		var half := rng.randf_range(1.8, 2.4)
		match kind:
			"ledge":
				half = 1.3
				gap = 5.0 * pow(s, 0.7)
			"mover", "swing", "spinner":
				rise = 1.5 * pow(s, 0.8)
				gap = 4.5
				half = 2.4
			"pad":
				rise = 11.0
				gap = 6.0
				half = 3.0
				last.half = maxf(last.half, 3.0)
				last.pad = true
			"grapple":
				rise = 12.0
				gap = 8.0   # the ring is round, so a long gap would not fit its curve
				half = 4.0
			"rest":
				half = 6.0
		var height: float = last.at.y + rise
		var want: float = last.half + gap + half
		var at := Vector3.ZERO
		for turn in 720:
			at = axis + Vector3(cos(angle), 0, sin(angle)) * RING
			if Vector2(at.x - last.at.x, at.z - last.at.z).length() >= want:
				break
			angle += 0.01
		at.y = height
		var step := {"kind": kind, "at": at, "half": half}
		if kind == "grapple":
			var along := Vector3(at.x - last.at.x, 0, at.z - last.at.z).normalized()
			step.anchor = at + along * 3.0 + Vector3(0, 10.0, 0)
		_add(step)
	# In from the ring onto the dome, a hop at a time, ending on the top.
	var from: Dictionary = steps[-1]
	var start_r := _radius(from.at, axis)
	var target_r := 122.0
	var hops := maxi(1, ceili((start_r - target_r) / 12.0))
	var dir := Vector3(from.at.x - axis.x, 0, from.at.z - axis.z).normalized()
	var end_y := moon.y - Moon.DOME * (target_r / Moon.RADIUS) * (target_r / Moon.RADIUS) + 1.5
	for n in range(1, hops + 1):
		var f := float(n) / hops
		var at := axis + dir * lerpf(start_r, target_r, f)
		at.y = lerpf(from.at.y, end_y, f)
		_add({"kind": "rest" if n == hops else "hop", "at": at, "half": 4.0 if n == hops else 3.0})

# A direct way up: a tight spiral round the centreline, opening out only in the last
# stretch so the landing hop reaches the moon's rim instead of its underside.
func _plan_direct(first: Vector3, moon: Vector3, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var axis := Vector3(moon.x, 0.0, moon.z)
	var top := moon.y - 24.0
	var angle := 0.0
	_add({"kind": "rest", "at": first, "half": 6.0})
	var i := 0
	while steps[-1].at.y < top and steps.size() < 2400:
		var kind: String = PATTERN[i % PATTERN.size()]
		i += 1
		var last: Dictionary = steps[-1]
		var s := 1.0 / thinness(last.at.y)
		var rise := 2.5 * pow(s, 0.8)
		var gap := 5.5 * pow(s, 0.7)
		var half := rng.randf_range(1.8, 2.4)
		match kind:
			"ledge":
				half = 1.3
				gap = 5.0 * pow(s, 0.7)
			"mover", "swing", "spinner":
				rise = 1.5 * pow(s, 0.8)
				gap = 4.5
				half = 2.4
			"pad":
				rise = 11.0
				gap = 6.0
				half = 3.0
				last.half = maxf(last.half, 3.0)
				last.pad = true
			"grapple":
				rise = 12.0
				gap = 8.0
				half = 4.0
			"rest":
				half = 6.0
		var height: float = last.at.y + rise
		# Keep the way within 18 m of the middle until the moon is close, then open out
		# to just past its rim: the climb is vertical, not a ring around the moon.
		var radius := 18.0
		if height > 1280.0:
			radius = lerpf(18.0, Moon.RADIUS + 12.0, clampf((height - 1280.0) / 170.0, 0.0, 1.0))
		var want: float = last.half + gap + half
		var at := Vector3.ZERO
		for turn in 720:
			at = axis + Vector3(cos(angle), 0.0, sin(angle)) * radius
			if Vector2(at.x - last.at.x, at.z - last.at.z).length() >= want:
				break
			angle += 0.02
		at.y = height
		var step := {"kind": kind, "at": at, "half": half}
		if kind == "grapple":
			var along := Vector3(at.x - last.at.x, 0.0, at.z - last.at.z).normalized()
			step.anchor = at + along * 3.0 + Vector3(0, 10.0, 0)
		_add(step)
	# Four short hops in onto the dome, ending on a resting place at the rim.
	var from: Dictionary = steps[-1]
	var rim := Vector3(axis.x + 118.0, moon.y - Moon.DOME * pow(118.0 / Moon.RADIUS, 2.0) + 1.0, axis.z)
	for n in range(1, 5):
		var f := float(n) / 4.0
		var at: Vector3 = from.at.lerp(rim, f)
		at.y = lerpf(from.at.y, rim.y, f)
		_add({"kind": "rest" if n == 4 else "hop", "at": at, "half": 4.0 if n == 4 else 3.0})

func _radius(at: Vector3, axis: Vector3) -> float:
	return Vector2(at.x - axis.x, at.z - axis.z).length()

func _add(step: Dictionary) -> void:
	steps.append(step)
	var cell := Vector2i(floori(step.at.x / 32.0), floori(step.at.z / 32.0))
	if not cells.has(cell):
		cells[cell] = []
	cells[cell].append(step.at)

# The heights of the steps within `reach` (up to 32 m) of a spot on the ground.
func _heights(at: Vector3, reach: float) -> Array:
	var found: Array = []
	var cell := Vector2i(floori(at.x / 32.0), floori(at.z / 32.0))
	for x in range(-1, 2):
		for z in range(-1, 2):
			for step in cells.get(cell + Vector2i(x, z), []):
				if Vector2(step.x - at.x, step.z - at.z).length() < reach:
					found.append(step.y)
	return found

func near(at: Vector3, reach: float = 16.0, high: float = 12.0) -> bool:
	return _heights(at, reach).any(func(y): return absf(y - at.y) < high)

# The lowest step over a spot, so nothing tall is built through the way.
func lowest_over(at: Vector3) -> float:
	var found := _heights(at, 28.0)
	return found.min() if not found.is_empty() else INF

# ---------------------------------------------------------------- building

var carried: Array = []   # the movers' looks, batched
const world_batch = preload("res://sky/batch.gd")

# round_pieces: discs (the tree) or blocks (the city).
func build(world, round_pieces: bool, body_colour: Color) -> void:
	var decks: Array = []
	var puffs: Array = []
	var lights: Array = []
	for i in steps.size():
		var step: Dictionary = steps[i]
		var at: Vector3 = step.at
		var half: float = step.half
		var rim: Color = world.NEON[[0, 1, 3][(i / PATTERN.size()) % 3]]
		var cloudy := at.y > CLOUD_LOW and at.y < CLOUD_HIGH
		var along := Vector3.FORWARD
		if i > 0:
			along = Vector3(at.x - steps[i - 1].at.x, 0, at.z - steps[i - 1].at.z).normalized()
		var turn := atan2(along.x, along.z)
		var colour := Color(0.46, 0.4, 0.52) if cloudy else body_colour
		match step.kind:
			"mover", "swing":
				var side := along.cross(Vector3.UP)
				_moving(world, step, rim, side * (4.0 if step.kind == "mover" else 5.0), 1.6 if step.kind == "swing" else 0.0, 0.0, i)
			"spinner":
				_moving(world, step, rim, Vector3.ZERO, 0.0, 0.7, i)
			_:
				_solid(at + Vector3(0, -0.5, 0), half, 1.0, round_pieces and not cloudy, turn)
				decks.append(Far.item(at + Vector3(0, -0.5, 0), Vector3(half * 2.0, 1.0, half * 2.0), colour, turn, rim * 0.8))
				if cloudy:
					for p in 6:
						var round_at := Vector3(sin(p * 1.05 + i), 0, cos(p * 1.05 + i)) * half * 0.9
						puffs.append(Far.item(at + round_at + Vector3(0, -1.8, 0), Vector3(half * 1.5, 2.2, half * 1.5), Color(0.36, 0.3, 0.44)))
				elif step.kind == "rest":
					# A mast on every resting place, to steer by.
					var mast := at + along.cross(Vector3.UP) * (half - 0.6)
					decks.append(Far.lamp(mast + Vector3(0, 4.0, 0), Vector3(0.35, 8.0, 0.35), rim))
		lights.append([at + Vector3(0, -1.8, 0), 1.1 if step.kind == "rest" else 0.55, rim])
		if step.has("pad"):
			var next: Vector3 = steps[i + 1].at
			var out := Vector3(next.x - at.x, 0, next.z - at.z).normalized()
			world.plate(self, at + out * (half - 1.5), i % 4)
		if step.has("anchor"):
			_knot(world, step.anchor)
			lights.append([step.anchor + Vector3(0, 2.4, 0), 1.2, world.NEON[1]])
	var far_material := Far.material()
	Far.fill(Far.batch(self, Far.drum() if round_pieces else Far.box(), far_material), decks)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	Far.fill(Far.batch(self, ball, far_material), puffs)
	_beacons(lights)
	carried = world.Batch.carry(self, movers.map(func(m): return m.body))

func _solid(at: Vector3, half: float, thick: float, round_piece: bool, turn: float) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = turn
	body.set_meta("slick", true)
	var shape := CollisionShape3D.new()
	if round_piece:
		var drum := CylinderShape3D.new()
		drum.radius = half
		drum.height = thick
		shape.shape = drum
	else:
		var box := BoxShape3D.new()
		box.size = Vector3(half * 2.0, thick, half * 2.0)
		shape.shape = box
	body.add_child(shape)
	add_child(body)

# A platform that slides, swings (dip) or turns (spin). Layer 2 is what carries you.
func _moving(world, step: Dictionary, rim: Color, reach: Vector3, dip: float, spin: float, i: int) -> void:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.set_meta("slick", true)
	var at: Vector3 = step.at + Vector3(0, -0.4, 0)
	body.position = at
	var sizes := [Vector3(step.half * 2.0, 0.8, step.half * 2.0)]
	if spin != 0.0:
		sizes.append(Vector3(13.0, 0.8, 1.8))
	for size in sizes:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		world.decoration(body, Vector3.ZERO, world.box_mesh(size), world.dark)
		world.decoration(body, Vector3.ZERO, world._edge_mesh(size), world.glow(rim * 0.85))
	add_child(body)
	movers.append({"body": body, "at": at, "reach": reach, "dip": dip, "spin": spin, "phase": i * 1.3})

# The only thing up here the grapple takes.
func _knot(world, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.set_meta("knot", true)
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.8
	shape.shape = ball
	body.add_child(shape)
	var mesh := SphereMesh.new()
	mesh.radius = 1.8
	mesh.height = 3.6
	mesh.radial_segments = 6
	mesh.rings = 2
	world.decoration(body, Vector3.ZERO, mesh, world.glow(world.NEON[1]))
	add_child(body)

# Lights under every step that no haze hides: the way reads from far below.
func _beacons(lights: Array) -> void:
	if not beacon:
		beacon = StandardMaterial3D.new()
		beacon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beacon.vertex_color_use_as_albedo = true
		beacon.disable_fog = true
	var shape := BoxMesh.new()
	shape.size = Vector3.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = shape
	many.instance_count = lights.size()
	for i in lights.size():
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * lights[i][1]), lights[i][0]))
		many.set_instance_color(i, lights[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = beacon
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _physics_process(_delta: float) -> void:
	_move()
	world_batch.follow(carried)

func _move() -> void:
	# Wall-clock time, so players in a room see roughly the same positions.
	var time := fmod(Time.get_unix_time_from_system(), 10000.0)
	for m in movers:
		var wave := sin(time * 0.8 + m.phase)
		m.body.position = m.at + m.reach * wave + Vector3(0, m.dip * wave * wave, 0)
		if m.spin != 0.0:
			m.body.rotation.y = time * m.spin + m.phase
