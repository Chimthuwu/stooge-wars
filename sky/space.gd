extends "res://sky/layer.gd"
# Beyond the moon: five planets, each further and stranger, strung out on the far side
# of the moon from home. Nothing carries you there. Two ways cross each gap: stepping
# rocks (some of them drifting), and a thin chain of islands joined by grapple knots.
# Each planet has its own gravity, ground, things to climb and something that hurts.
# After SkyJump3D's Mars and outer planets: a body seen from far off, a column of light
# and a name over it, more than one lane, and a loot rock off to the side.
# The moon itself is moon.gd. Keep everything within 8000 m of the origin.

const Moon = preload("res://sky/moon.gd")

const SEEN_FROM := 1480.0    # below the moon's height nothing out here is drawn
const FEATURES := 800.0      # how near a planet's smaller things are drawn
const LOST := 350.0
const VOID := {"gravity": 0.22, "jump": 0.92, "air_jump": 0.9}

# out/aside/up: where it is from the moon. mine: its rules. crust: ground colours.
const PLANETS := [
	{"name": "MARS", "out": 620.0, "aside": 0.0, "up": 30.0, "radius": 90.0, "dome": 16.0, "depth": 80.0,
		"mine": {"gravity": 0.38, "jump": 0.9, "air_jump": 0.85}, "biome": 0,
		"crust": [Color(0.55, 0.2, 0.09), Color(0.28, 0.07, 0.07), Color(0.72, 0.42, 0.2)], "glow": Color(1.0, 0.36, 0.04),
		"fog": Color(0.12, 0.03, 0.02), "ambient": Color(0.75, 0.46, 0.38), "creatures": ["butt", "eyebat", "gazer"]},
	{"name": "JUPITER", "out": 1350.0, "aside": 300.0, "up": 140.0, "radius": 170.0, "dome": 24.0, "depth": 150.0,
		"mine": {"gravity": 0.85, "jump": 1.0, "air_jump": 0.95}, "biome": 3,
		"crust": [Color(0.62, 0.45, 0.22), Color(0.26, 0.13, 0.16), Color(0.78, 0.68, 0.46)], "glow": Color(0.85, 0.9, 0.2),
		"fog": Color(0.09, 0.06, 0.03), "ambient": Color(0.7, 0.6, 0.45), "creatures": ["bass", "static", "bass", "gazer"]},
	{"name": "SATURN", "out": 2160.0, "aside": -140.0, "up": 60.0, "radius": 105.0, "dome": 18.0, "depth": 95.0,
		"mine": {"gravity": 0.28, "jump": 0.85, "air_jump": 0.8}, "biome": 0,
		"crust": [Color(0.6, 0.55, 0.25), Color(0.25, 0.24, 0.1), Color(0.8, 0.75, 0.5)], "glow": Color(0.95, 0.85, 0.25),
		"fog": Color(0.05, 0.05, 0.015), "ambient": Color(0.65, 0.62, 0.4), "creatures": ["manta", "deadfish", "eyebat"]},
	{"name": "THE ROT", "out": 2950.0, "aside": -520.0, "up": 220.0, "radius": 110.0, "dome": 14.0, "depth": 100.0,
		"mine": {"gravity": 0.5, "jump": 1.05, "air_jump": 1.0}, "biome": 1,
		"crust": [Color(0.16, 0.3, 0.05), Color(0.06, 0.07, 0.03), Color(0.45, 0.62, 0.08)], "glow": Color(0.3, 1.0, 0.1),
		"fog": Color(0.03, 0.09, 0.015), "ambient": Color(0.45, 0.7, 0.35), "creatures": ["wasp", "maw", "puff", "maw"]},
	{"name": "OSIS", "out": 3800.0, "aside": 0.0, "up": 330.0, "radius": 135.0, "dome": 30.0, "depth": 125.0,
		"mine": {"gravity": 0.4, "jump": 0.95, "air_jump": 0.9}, "biome": 3,
		"crust": [Color(0.2, 0.05, 0.3), Color(0.04, 0.0, 0.08), Color(0.6, 0.06, 0.45)], "glow": Color(1.0, 0.1, 0.75),
		"fog": Color(0.07, 0.0, 0.09), "ambient": Color(0.6, 0.35, 0.75), "creatures": ["watcher", "static", "gazer"]},
]

static var flat: StandardMaterial3D
static var shapes: Dictionary = {}

var out := Vector3.FORWARD     # from home, through the moon, and on
var side := Vector3.RIGHT
var planets: Array = []        # the entry above, plus apex, node, small (hidden when far)
var movers: Array = []
var hazards: Array = []
var loot: Array = []
var noise := FastNoiseLite.new()
var checkpoint := Vector3.INF
var met_last := false         # the thing at the end of the line has been called
var tick := 0.0

# ---------------------------------------------------------------- building

func setup(owner_world) -> void:
	super.setup(owner_world)
	out = Vector3(world.moon.x - world.home.x, 0, world.moon.z - world.home.z).normalized()
	if out == Vector3.ZERO:
		# The moon hangs right over home: the planets still lead off to one side.
		out = Vector3(0.7071, 0, -0.7071)
	side = out.cross(Vector3.UP)
	noise.seed = world.SEED + world.look_index
	noise.frequency = 0.035
	for data in PLANETS:
		var planet: Dictionary = data.duplicate()
		planet.apex = world.moon + out * planet.out + side * planet.aside * (1.0 if world.look_index == 0 else -1.0) + Vector3.UP * planet.up
		planets.append(planet)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.SEED, "space", world.look_index])
	for i in planets.size():
		_planet(i, rng)
	var from: Vector3 = Moon.on(world.moon, out.x * (Moon.RADIUS - 6.0), out.z * (Moon.RADIUS - 6.0))
	_gate(from, planets[0])
	for i in planets.size():
		var planet: Dictionary = planets[i]
		var toward := _flat(planet.apex - from).normalized()
		_leg(i, from, _edge(planet, -toward, 6.0), rng)
		if i + 1 < planets.size():
			var next := _flat(planets[i + 1].apex - planet.apex).normalized()
			from = _edge(planet, next, -4.0)
			_gate(from, planets[i + 1])

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

# A point off (or just inside, if `beyond` is negative) the rim of a planet. Saturn's
# ways meet its ring.
func _edge(planet: Dictionary, toward: Vector3, beyond: float) -> Vector3:
	var reach: float = planet.radius * (1.75 if planet.name == "SATURN" else 1.0)
	return planet.apex + toward * (reach + beyond) + Vector3(0, -planet.dome, 0)

# Height of the ground below a planet's apex.
func _height(planet: Dictionary, x: float, z: float) -> float:
	var away: float = minf(1.0, Vector2(x, z).length() / planet.radius)
	var lumps := noise.get_noise_2d(x + planet.out, z) * 3.0 * (1.0 - away * away)
	return -planet.dome * away * away + lumps

func _on(planet: Dictionary, x: float, z: float, lift: float = 0.0) -> Vector3:
	return planet.apex + Vector3(x, _height(planet, x, z) + lift, z)

func _paint(planet: Dictionary, x: float, z: float) -> Color:
	var crust: Array = planet.crust
	var n := noise.get_noise_2d(x * 0.8, z * 0.8 + planet.out)
	var color: Color = crust[0].lerp(crust[1], smoothstep(0.0, 0.35, n)).lerp(crust[2], smoothstep(0.05, 0.4, -n))
	match planet.name:
		"JUPITER":
			var band := sin(z * 0.11 + n * 5.0)
			color = crust[0].lerp(crust[2], smoothstep(0.1, 0.8, band)).lerp(crust[1], smoothstep(0.2, 0.9, -band))
			var spot := Vector2((x - 55.0) / 48.0, (z + 40.0) / 28.0).length()
			if spot < 1.0:
				color = Color(0.45, 0.06, 0.09).lerp(color, smoothstep(0.55, 1.0, spot))
		"OSIS":
			# Rings that do not quite close.
			var ring := sin(Vector2(x, z).length() * 0.28 + atan2(z, x) * 3.0)
			color = color.lerp(Color(0.25, 0.85, 0.1), smoothstep(0.88, 1.0, ring))
	return color

func _planet(i: int, rng: RandomNumberGenerator) -> void:
	var planet: Dictionary = planets[i]
	var node := Node3D.new()
	add_child(node)
	var small := Node3D.new()
	node.add_child(small)
	planet.node = node
	planet.small = small
	var radius: float = planet.radius
	var apex: Vector3 = planet.apex
	Moon.globe(node, apex, radius, planet.depth,
		func(x: float, z: float) -> float: return _height(planet, x, z),
		func(x: float, z: float) -> Color:
			var normal := Vector3(_height(planet, x - 2, z) - _height(planet, x + 2, z), 4.0, _height(planet, x, z - 2) - _height(planet, x, z + 2)).normalized()
			return _paint(planet, x, z).darkened(clampf(0.75 - normal.dot(Vector3(-0.55, 0.6, 0.58).normalized()), 0.0, 0.6)),
		func(normal: Vector3, angle: float) -> Color:
			var lit := clampf(normal.dot(Vector3(-0.8, -0.25, 0.55).normalized()) * 0.75 + 0.45, 0.1, 1.0)
			var band := sin(normal.y * 19.0 + sin(angle * 4.0 + normal.y * 7.0) * 1.4)
			var color: Color = planet.crust[0].lerp(planet.crust[2], smoothstep(0.1, 0.8, band)).lerp(planet.crust[1], smoothstep(0.1, 0.9, -band))
			return Color(0.02, 0.0, 0.03).lerp(color, lit))
	# The column of light and the name, to steer by.
	var far_things: Array = [[Transform3D(Basis.from_scale(Vector3(1.0, 420.0, 1.0)), apex + Vector3(0, 215.0, 0)), planet.glow]]
	_many(node, "box", far_things)
	var name_plate := _label(planet.name, planet.glow)
	name_plate.position = apex + Vector3(0, 75.0, 0)
	node.add_child(name_plate)

	var parts := {"box": [], "drum": [], "spike": [], "ball": []}
	match planet.name:
		"MARS":
			_mars(planet, parts, rng)
		"JUPITER":
			_jupiter(planet, parts, rng)
		"SATURN":
			_saturn(planet, parts, rng)
		"THE ROT":
			_rot(planet, parts, rng)
		"OSIS":
			_osis(planet, parts, rng)
	for kind in parts:
		_many(small, kind, parts[kind])
	# The summit: a numbered landing with something worth the trip.
	var pad := _solid(planet, parts, "drum", apex + Vector3(0, -1.0, 0), Vector3(8.0, 4.0, 8.0), planet.crust[1].lightened(0.15), true)
	_many(small, "drum", [[Transform3D(Basis.from_scale(Vector3(8.0, 4.0, 8.0)), pad.position), planet.crust[1].lightened(0.15)]])
	world.number(pad, 2.0, planet.glow)
	var prize: String = ["launcher", "shotgun", "sniper", "flak", "laser", "rail", "nailer", "arc", "grenade", "saw", "sticky", "glaive", "thump", "plasma"][i % 14]
	loot.append({"pos": apex + Vector3(3, 1.7, 0), "kind": prize})
	loot.append({"pos": apex + Vector3(-3, 1.7, 0), "kind": "health"})
	for n in 4:
		var angle := rng.randf() * TAU
		var far := rng.randf_range(0.35, 0.75) * radius
		loot.append({"pos": _on(planet, sin(angle) * far, cos(angle) * far, 0.8), "kind": "health" if n % 2 == 0 else "ammo"})

# A solid thing standing on a planet. size: (radius, height, radius) for round ones.
func _solid(planet: Dictionary, parts: Dictionary, kind: String, at: Vector3, size: Vector3, color: Color, hidden: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.set_meta("slick", true)
	var collision := CollisionShape3D.new()
	if kind == "box":
		var box := BoxShape3D.new()
		box.size = size
		collision.shape = box
	else:
		var drum := CylinderShape3D.new()
		drum.radius = size.x * (0.35 if kind == "spike" else 1.0)
		drum.height = size.y
		collision.shape = drum
	body.add_child(collision)
	planet.node.add_child(body)
	if not hidden:
		parts[kind].append([Transform3D(Basis.from_scale(size), at), color])
	return body

func _spot(planet: Dictionary, rng: RandomNumberGenerator, low: float = 0.18, high: float = 0.85) -> Vector2:
	var angle := rng.randf() * TAU
	var far: float = rng.randf_range(low, high) * planet.radius
	return Vector2(sin(angle) * far, cos(angle) * far)

# Rust mesas in steps, a dead lander, and dust devils that throw you.
func _mars(planet: Dictionary, parts: Dictionary, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var at := _spot(planet, rng, 0.25, 0.8)
		var wide := rng.randf_range(5.0, 10.0)
		for step in rng.randi_range(2, 4):
			var offset := Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2))
			_solid(planet, parts, "drum", _on(planet, at.x + offset.x * step, at.y + offset.y * step, 1.5 + step * 3.5),
				Vector3(wide - step * 1.6, 3.5, wide - step * 1.6), planet.crust[step % 2].darkened(0.1))
	var wreck := _on(planet, -30.0, 25.0, 3.0)
	_solid(planet, parts, "box", wreck, Vector3(14, 5, 6), Color(0.3, 0.27, 0.3))
	_solid(planet, parts, "box", wreck + Vector3(9, -1.5, 0), Vector3(4, 3, 4), Color(0.2, 0.18, 0.22))
	parts.box.append([Transform3D(Basis.from_scale(Vector3(0.4, 12, 0.4)), wreck + Vector3(-5, 8, 0)), Color(0.5, 0.5, 0.45)])
	parts.ball.append([Transform3D(Basis.from_scale(Vector3.ONE * 0.9), wreck + Vector3(-5, 14, 0)), Color(1.0, 0.1, 0.2)])
	for i in 4:
		var whirl := Node3D.new()
		planet.small.add_child(whirl)
		var bits: Array = []
		for n in 36:
			var up := n * 0.45
			var wide := 1.0 + up * 0.22
			bits.append([Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.25, 0.7)), Vector3(sin(n * 2.4) * wide, up, cos(n * 2.4) * wide)), planet.crust[2].darkened(rng.randf() * 0.4)])
		_many(whirl, "box", bits)
		hazards.append({"planet": planet, "kind": "devil", "node": whirl, "at": _spot(planet, rng, 0.25, 0.65), "phase": i * 1.7})

# Heavy. Short jumps, vents to throw you up the storm rods, and lightning.
func _jupiter(planet: Dictionary, parts: Dictionary, rng: RandomNumberGenerator) -> void:
	for i in 14:
		var at := _spot(planet, rng, 0.2, 0.85)
		var tall := rng.randf_range(18.0, 40.0)
		_solid(planet, parts, "spike", _on(planet, at.x, at.y, tall * 0.5 - 2.0), Vector3(2.4, tall, 2.4), Color(0.16, 0.1, 0.18))
		parts.ball.append([Transform3D(Basis.from_scale(Vector3.ONE * 1.4), _on(planet, at.x, at.y, tall - 2.0)), planet.glow])
	# Towers of slabs, too tall to jump here without the vent at the foot.
	for i in 6:
		var angle := i * TAU / 6.0 + 0.4
		var at: Vector2 = Vector2(sin(angle), cos(angle)) * planet.radius * 0.5
		for step in 3:
			_solid(planet, parts, "box", _on(planet, at.x + step * 5.0, at.y, 10.0 + step * 9.0), Vector3(7, 1.2, 7), planet.crust[step % 3])
		world.plate(planet.node, _on(planet, at.x - 6.0, at.y), 2)
	for i in 5:
		var ring := _ring(planet.small, 7.0, planet.glow)
		var bolt: MeshInstance3D = world.decoration(planet.small, Vector3.ZERO, world.box_mesh(Vector3(0.9, 90.0, 0.9)), world.glow(Color(0.95, 1.0, 0.7)))
		bolt.visible = false
		hazards.append({"planet": planet, "kind": "strike", "node": ring, "bolt": bolt, "at": Vector2.ZERO, "phase": i * 0.9, "turn": -1})

# A ring you can run all the way round, ice teeth, and blades that sweep it.
func _saturn(planet: Dictionary, parts: Dictionary, rng: RandomNumberGenerator) -> void:
	var inner: float = planet.radius * 1.35
	var outer: float = planet.radius * 1.75
	var level: float = planet.apex.y - planet.dome
	var middle := (inner + outer) * 0.5
	# Slabs with a broken place now and then.
	var count := 34
	for i in count:
		if i % 9 == 4:
			continue
		var angle := i * TAU / count
		var at := Vector3(planet.apex.x + sin(angle) * middle, level - 0.8, planet.apex.z + cos(angle) * middle)
		var size := Vector3(TAU * middle / count * 0.86, 1.6, outer - inner)
		var colour: Color = planet.crust[i % 3]
		var body := _solid(planet, parts, "box", at, size, colour, true)
		body.rotation.y = angle
		_many(planet.node, "box", [[Transform3D(Basis(Vector3.UP, angle) * Basis.from_scale(size), at), colour.darkened(0.15)]])
		if i % 3 == 0:
			var tooth := rng.randf_range(4.0, 11.0)
			var where := at + Vector3(sin(angle), 0, cos(angle)) * rng.randf_range(-14.0, 14.0) + Vector3(0, tooth * 0.5, 0)
			_solid(planet, parts, "spike", where, Vector3(2.2, tooth, 2.2), Color(0.85, 0.82, 0.6))
		if i % 11 == 2:
			loot.append({"pos": at + Vector3(0, 1.5, 0), "kind": "ammo" if i % 2 else "health"})
		if i % 7 == 1:
			var arm: MeshInstance3D = world.decoration(planet.small, at + Vector3(0, 1.6, 0), world.box_mesh(Vector3(26.0, 0.7, 0.9)), world.glow(Color(1.0, 0.15, 0.5)))
			hazards.append({"planet": planet, "kind": "sweeper", "node": arm, "phase": i * 0.6})
	# The crossing from the ring to the planet.
	for k in 4:
		var angle := k * TAU / 4.0 + 0.3
		var at := Vector3(planet.apex.x + sin(angle) * planet.radius * 1.17, level - 0.8, planet.apex.z + cos(angle) * planet.radius * 1.17)
		_solid(planet, parts, "drum", at, Vector3(5, 1.6, 5), planet.crust[2])
	for i in 8:
		var at := _spot(planet, rng, 0.3, 0.8)
		var tall := rng.randf_range(8.0, 20.0)
		_solid(planet, parts, "spike", _on(planet, at.x, at.y, tall * 0.5 - 1.0), Vector3(3.5, tall, 3.5), Color(0.75, 0.72, 0.45))

# Giant fungus to climb by its caps, and pools that eat you.
func _rot(planet: Dictionary, parts: Dictionary, rng: RandomNumberGenerator) -> void:
	for i in 11:
		var at := _spot(planet, rng, 0.2, 0.8)
		var tall := rng.randf_range(7.0, 22.0)
		var cap := rng.randf_range(5.0, 9.0)
		_solid(planet, parts, "drum", _on(planet, at.x, at.y, tall * 0.5 - 1.0), Vector3(1.4, tall, 1.4), Color(0.3, 0.26, 0.18))
		_solid(planet, parts, "drum", _on(planet, at.x, at.y, tall), Vector3(cap, 1.4, cap), Color(0.55, 0.03, 0.4) if i % 2 else Color(0.35, 0.6, 0.05))
		for n in 5:
			var dot := Vector2(sin(n * 1.9), cos(n * 1.9)) * cap * 0.55
			parts.ball.append([Transform3D(Basis.from_scale(Vector3(1.2, 0.5, 1.2)), _on(planet, at.x, at.y, tall + 0.7) + Vector3(dot.x, 0, dot.y)), Color(0.85, 0.95, 0.5)])
		if i % 3 == 0:
			world.plate(planet.node, _on(planet, at.x + cap + 2.0, at.y), 0)
	for i in 12:
		var at := _spot(planet, rng, 0.15, 0.85)
		var wide := rng.randf_range(6.0, 12.0)
		var ground := _on(planet, at.x, at.y)
		var pool: MeshInstance3D = world.decoration(planet.small, ground + Vector3(0, 0.7, 0), _shape("drum"), world.glow(Color(0.35, 0.8, 0.02)))
		pool.scale = Vector3(wide, 0.5, wide)
		hazards.append({"planet": planet, "kind": "pool", "at": ground, "wide": wide})

# Teeth, fingers, steps that hang over nothing, and eyes that look for you. The gravity
# breathes.
func _osis(planet: Dictionary, parts: Dictionary, rng: RandomNumberGenerator) -> void:
	for i in 40:
		var angle := i * TAU / 40.0
		var at: Vector2 = Vector2(sin(angle), cos(angle)) * planet.radius * (0.62 + 0.03 * (i % 2))
		if i % 10 < 2:
			continue  # the ways in
		var tall := rng.randf_range(7.0, 15.0)
		_solid(planet, parts, "spike", _on(planet, at.x, at.y, tall * 0.5 - 1.0), Vector3(3.0, tall, 3.0), Color(0.72, 0.68, 0.55))
	# A stair of loose slabs winding up to the highest eye.
	for i in 22:
		var angle := i * 0.55
		var at: Vector3 = planet.apex + Vector3(sin(angle) * 34.0, 5.0 + i * 3.6, cos(angle) * 34.0)
		_solid(planet, parts, "box", at, Vector3(5.5 - i * 0.1, 1.0, 5.5 - i * 0.1), Color(0.6, 0.06, 0.45) if i % 2 else Color(0.25, 0.8, 0.1))
		if i == 21:
			loot.append({"pos": at + Vector3(0, 1.4, 0), "kind": "sniper"})
	for i in 10:
		var at := _spot(planet, rng, 0.2, 0.5)
		for joint in 4:
			parts.drum.append([Transform3D(Basis(Vector3.RIGHT, joint * 0.22) * Basis.from_scale(Vector3(1.6 - joint * 0.3, 4.0, 1.6 - joint * 0.3)),
				_on(planet, at.x, at.y, joint * 3.6) + Vector3(0, 0, joint * joint * 0.45)), Color(0.32, 0.1, 0.3).lightened(joint * 0.07)])
	for i in 3:
		var ball := Node3D.new()
		planet.small.add_child(ball)
		ball.position = planet.apex + Vector3(sin(i * 2.1) * 55.0, 38.0 + i * 14.0, cos(i * 2.1) * 55.0)
		_many(ball, "ball", [[Transform3D(Basis.from_scale(Vector3.ONE * 9.0), Vector3.ZERO), Color(0.8, 0.82, 0.7)],
			[Transform3D(Basis.from_scale(Vector3.ONE * 5.0), Vector3(0, 0, -6.4)), Color(0.45, 1.0, 0.05)],
			[Transform3D(Basis.from_scale(Vector3.ONE * 2.4), Vector3(0, 0, -8.4)), Color(0.02, 0.0, 0.03)]])
		var ring := _ring(planet.small, 6.0, planet.glow)
		hazards.append({"planet": planet, "kind": "gaze", "node": ball, "ring": ring, "phase": i * 2.1})

# ---------------------------------------------------------------- the ways across

# Where a way sets off: two pylons and the name of where it goes.
func _gate(at: Vector3, next: Dictionary) -> void:
	var toward := _flat(next.apex - at).normalized()
	var across := toward.cross(Vector3.UP)
	var bits: Array = []
	for hand in [-1.0, 1.0]:
		bits.append([Transform3D(Basis.from_scale(Vector3(1.0, 11.0, 1.0)), at + across * hand * 7.0 + Vector3(0, 4.0, 0)), next.glow])
	_many(self, "box", bits)
	var board := _label("TO " + next.name, next.glow)
	board.pixel_size = 0.025
	board.position = at + Vector3(0, 12.0, 0)
	add_child(board)

func _leg(index: int, from: Vector3, to: Vector3, rng: RandomNumberGenerator) -> void:
	var planet: Dictionary = planets[index]
	var along := _flat(to - from)
	var length := along.length()
	var across := along.normalized().cross(Vector3.UP)
	var rocks: Array = []
	var lights: Array = []
	var tint: Color = planet.crust[0].lightened(0.1)
	# The stepping rocks: bowed out one way. Gaps widen the further out you are.
	var count := ceili(length / (21.0 + index * 1.2))
	for i in range(1, count):
		var t := float(i) / count
		var at := from.lerp(to, t) + across * (sin(t * PI) * 55.0 + sin(i * 1.9) * 5.0)
		at.y += sin(t * PI) * 22.0 + sin(i * 1.3) * 2.5
		var half := rng.randf_range(3.0, 4.6) - index * 0.2
		var rest := i == count / 2
		if rest:
			half = 9.0
		if not rest and i % 5 == 3:
			_mover(at, half, across, tint, planet.glow, i)
		else:
			_rock(at, half, rocks, lights, tint if i % 3 else planet.crust[1].lightened(0.2), planet.glow, rng)
		if rest:
			var body := _rock_body(at, half)
			world.number(body, 1.0, planet.glow)
			loot.append({"pos": at + Vector3(3, 0.7, 0), "kind": "health"})
			loot.append({"pos": at + Vector3(-3, 0.7, 0), "kind": "ammo"})
			# A rock off to the side, with a gun on it.
			for k in range(1, 4):
				var aside := at + across * (k * 22.0) + Vector3(0, k * 3.0, 0)
				_rock(aside, 3.0 if k < 3 else 11.0, rocks, lights, planet.crust[2], Color(0.68, 0.16, 1.0), rng)
				if k == 3:
					loot.append({"pos": aside + Vector3(0, 0.7, 0), "kind": ["sniper", "launcher", "laser", "shotgun", "rail", "nailer", "arc", "grenade", "saw", "sticky", "glaive", "thump", "plasma"][index % 13]})
					loot.append({"pos": aside + Vector3(4, 0.7, 2), "kind": "health"})
	# The chain, bowed the other way: few islands, a knot hung between each pair.
	var hops := ceili(length / 62.0)
	var last := from
	for i in range(1, hops + 1):
		var t := float(i) / hops
		var at := from.lerp(to, t)
		if i < hops:
			at += -across * (sin(t * PI) * 60.0)
			at.y += sin(t * PI) * 8.0 + (6.0 if i % 2 else -4.0)
			_rock(at, 3.6, rocks, lights, planet.crust[1].lightened(0.25), planet.glow, rng)
		_knot(last.lerp(at, 0.55) + Vector3(0, 17.0, 0))
		last = at
	_many(self, "rock", rocks)
	_many(self, "box", lights)

func _rock_body(at: Vector3, half: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at + Vector3(0, -1.0, 0)
	body.set_meta("slick", true)
	var collision := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = half * 0.94
	drum.height = 2.0
	collision.shape = drum
	body.add_child(collision)
	add_child(body)
	return body

func _rock(at: Vector3, half: float, rocks: Array, lights: Array, color: Color, light: Color, rng: RandomNumberGenerator) -> void:
	_rock_body(at, half)
	rocks.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(half, half * rng.randf_range(0.8, 1.5), half)), at), color])
	lights.append([Transform3D(Basis.from_scale(Vector3.ONE * 0.8), at + Vector3(0, -half * 1.7, 0)), light])

# A rock that drifts across the way. Layer 2 is what carries you.
func _mover(at: Vector3, half: float, reach: Vector3, color: Color, light: Color, i: int) -> void:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.set_meta("slick", true)
	body.position = at + Vector3(0, -1.0, 0)
	var collision := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = half * 0.94
	drum.height = 2.0
	collision.shape = drum
	body.add_child(collision)
	_many(body, "rock", [[Transform3D(Basis.from_scale(Vector3.ONE * half), Vector3(0, 1.0, 0)), color.lerp(light, 0.45)]])
	add_child(body)
	movers.append({"body": body, "at": body.position, "reach": reach * 7.0, "phase": i * 1.3})

# The only thing out here the grapple takes, one to a landing.
func _knot(at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.set_meta("knot", true)
	var collision := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 2.2
	collision.shape = ball
	body.add_child(collision)
	_many(body, "ball", [[Transform3D(Basis.from_scale(Vector3.ONE * 4.4), Vector3.ZERO), world.NEON[1]]])
	add_child(body)

# ---------------------------------------------------------------- shared looks

# One material for everything small out here: the colour of each thing times the shading
# baked into its shape, seen through any haze.
static func _material() -> StandardMaterial3D:
	if not flat:
		flat = StandardMaterial3D.new()
		flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flat.vertex_color_use_as_albedo = true
		flat.disable_fog = true
	return flat

# Unit shapes: box is 1 across; drum and spike have radius 1 and height 1; ball is 1
# across; rock has radius 1 with its flat top at 0.
static func _shape(kind: String) -> ArrayMesh:
	if shapes.has(kind):
		return shapes[kind]
	var source: PrimitiveMesh
	if kind == "box":
		source = BoxMesh.new()
	elif kind == "ball":
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 10
		ball.rings = 6
		source = ball
	else:
		var drum := CylinderMesh.new()
		drum.height = 1.0
		drum.radial_segments = 9 if kind != "spike" else 6
		drum.rings = 1
		drum.top_radius = 0.0 if kind == "spike" else 1.0
		drum.bottom_radius = 0.18 if kind == "rock" else (0.75 if kind == "spike" else 1.0)
		if kind == "rock":
			drum.height = 1.4
		source = drum
	var arrays := source.get_mesh_arrays()
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	var light := Vector3(-0.55, 0.6, 0.58).normalized()
	for i in places.size():
		var shade := 0.35 + 0.65 * clampf(normals[i].dot(light) * 0.7 + 0.45, 0.0, 1.0)
		colors.append(Color(shade, shade, shade))
		if kind == "rock":
			places[i].y -= 0.7
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	shapes[kind] = mesh
	return mesh

# items: [Transform3D, Color], all drawn at once.
static func _many(parent: Node3D, kind: String, items: Array) -> void:
	if items.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = _shape(kind)
	many.instance_count = items.size()
	for i in items.size():
		many.set_instance_transform(i, items[i][0])
		many.set_instance_color(i, items[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

static func _label(text: String, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.font_size = 128
	label.pixel_size = 0.11
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return label

func _ring(parent: Node3D, radius: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.4
	mesh.outer_radius = radius
	mesh.rings = 24
	mesh.ring_segments = 4
	return world.decoration(parent, Vector3.ZERO, mesh, world.glow(color))

static func warm(sample: Node3D, near: Vector3) -> void:
	_many(sample, "rock", [[Transform3D(Basis.from_scale(Vector3.ONE * 0.2), near), Color.GRAY]])
	var label := _label("MARS", Color.WHITE)
	label.pixel_size = 0.002
	label.position = near
	sample.add_child(label)
	sample.decoration(sample, near, _shape("box"), sample.glow(Color.GRAY)).scale = Vector3.ONE * 0.1

# ---------------------------------------------------------------- what the world asks

func pickups() -> Array:
	return loot

# Above the moon, and everything past its far rim down to well below the planets.
func owns(at: Vector3) -> bool:
	if at.y > world.moon.y + 130.0:
		return true
	return at.y > world.moon.y - 700.0 and (at - world.moon).dot(out) > Moon.RADIUS + 12.0

# The planet whose pull a place is in, or an empty Dictionary.
func _planet_at(at: Vector3) -> Dictionary:
	for planet in planets:
		var reach: float = planet.radius * (1.85 if planet.name == "SATURN" else 1.08)
		var up: float = at.y - planet.apex.y
		if up > -planet.dome - 25.0 and up < 150.0 and _flat(at - planet.apex).length() < reach:
			return planet
	return {}

func rules(at: Vector3) -> Dictionary:
	var planet := _planet_at(at)
	return VOID if planet.is_empty() else planet.mine

func gravity_scale(at: Vector3) -> float:
	var planet := _planet_at(at)
	if not planet.is_empty() and planet.name == "OSIS":
		return 1.0 + 0.55 * sin(Time.get_ticks_msec() * 0.0009)
	return 1.0

func _near(at: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var least := 420.0
	for planet in planets:
		var far: float = at.distance_to(planet.apex) - planet.radius
		if far < least:
			least = far
			best = planet
	return best

func biome_at(at: Vector3) -> int:
	var planet := _near(at)
	return 0 if planet.is_empty() else planet.biome

func air(at: Vector3) -> Dictionary:
	var planet := _near(at)
	if planet.is_empty():
		return {"space": 1.0}
	return {"space": 0.85, "fog": planet.fog, "ambient": planet.ambient, "density": 0.0009,
		"trip": [planet.glow * 0.5, planet.crust[2] * 0.6]}

func region_name(at: Vector3) -> String:
	var planet := _planet_at(at)
	if not planet.is_empty():
		return planet.name
	var next := _near(at)
	return "THE VOID" if next.is_empty() else "NEAR " + next.name

func creature_pool(at: Vector3):
	var planet := _planet_at(at)
	return [] if planet.is_empty() else planet.creatures

func fall_loops(_at: Vector3, fallen: float) -> int:
	return 1 if fallen > LOST else 0

# Back to the last ground you stood on out here.
func loop_to(_at: Vector3) -> Vector3:
	return checkpoint

func reset() -> void:
	checkpoint = Vector3.INF

# ---------------------------------------------------------------- every frame

func update(delta: float, player_at: Vector3) -> void:
	var eye: Vector3 = game.camera.global_position
	visible = eye.y > SEEN_FROM
	if not visible:
		return
	for planet in planets:
		planet.small.visible = eye.distance_to(planet.apex) < FEATURES + planet.radius
	if game.game_state != "playing" or not is_instance_valid(game.player):
		return
	var on_floor: bool = game.player.is_on_floor()
	tick = maxf(0.0, tick - delta)
	if on_floor and world.on_moon:
		checkpoint = Moon.on(world.moon, out.x * (Moon.RADIUS - 25.0), out.z * (Moon.RADIUS - 25.0), 2.0)
	var here := _planet_at(player_at)
	if on_floor and not here.is_empty():
		checkpoint = here.apex + Vector3(0, 3.0, 0)
		if here.name == "OSIS" and not met_last:
			met_last = true
			world.request_creature("boss_void", here.apex + Vector3(0, 30.0, 45.0))
	var time := fmod(Time.get_unix_time_from_system(), 10000.0)
	for hazard in hazards:
		if hazard.planet.small.visible:
			_hazard(hazard, time, delta, player_at, on_floor, here == hazard.planet)

func _hurt(amount: int, from: Vector3, word: String) -> void:
	if tick > 0.0:
		return
	tick = 1.0
	game._player_damage(amount, from, true)
	game._narrate(word, 1.2, 2)

func _hazard(hazard: Dictionary, time: float, delta: float, at: Vector3, on_floor: bool, here: bool) -> void:
	var planet: Dictionary = hazard.planet
	var player: CharacterBody3D = game.player
	match hazard.kind:
		"devil":
			# Wanders in a slow loop; inside it you are thrown up and round.
			var wander: Vector2 = hazard.at + Vector2(sin(time * 0.23 + hazard.phase), cos(time * 0.31 + hazard.phase)) * 18.0
			var base := _on(planet, wander.x, wander.y)
			hazard.node.position = base
			hazard.node.rotation.y = time * 5.0
			var off := _flat(at - base)
			if here and off.length() < 4.5 and at.y > base.y - 2.0 and at.y < base.y + 16.0:
				player.velocity.y = minf(player.velocity.y + 60.0 * delta, 18.0)
				player.velocity += off.cross(Vector3.UP).normalized() * 30.0 * delta
				_hurt(4, base, "DUST DEVIL")
		"strike":
			# A ring warns, then the bolt. The next one is somewhere else.
			var beat: float = (time + hazard.phase) / 4.5
			var turn := floori(beat)
			if turn != hazard.turn:
				hazard.turn = turn
				var seeded := hash([turn, hazard.phase])
				var angle := float(seeded % 628) / 100.0
				var far: float = planet.radius * (0.12 + float((seeded / 628) % 100) / 140.0)
				hazard.at = Vector2(sin(angle), cos(angle)) * far
				hazard.node.position = _on(planet, hazard.at.x, hazard.at.y, 0.6)
				hazard.bolt.position = hazard.node.position + Vector3(0, 45.0, 0)
			var phase := fposmod(beat, 1.0)
			hazard.node.scale = Vector3.ONE * lerpf(1.6, 1.0, minf(1.0, phase / 0.75))
			var struck := phase > 0.75 and phase < 0.82
			hazard.bolt.visible = struck
			if struck and here and _flat(at - hazard.node.position).length() < 7.0:
				_hurt(18, hazard.node.position, "STRUCK")
		"sweeper":
			var arm: MeshInstance3D = hazard.node
			arm.rotation.y = time * 1.1 + hazard.phase
			var off := at - (arm.position + Vector3(0, -1.6, 0))
			var line := arm.basis.x
			if here and off.y > -0.5 and off.y < 2.0 and absf(off.dot(line)) < 13.0 and absf(off.dot(arm.basis.z)) < 1.0:
				player.velocity += arm.basis.z * signf(off.dot(arm.basis.z)) * 12.0 + Vector3(0, 6.0, 0)
				_hurt(10, arm.position, "SLICED")
		"pool":
			if here and on_floor and _flat(at - hazard.at).length() < hazard.wide and at.y < hazard.at.y + 2.0:
				_hurt(6, hazard.at, "IT IS DIGESTING YOU")
		"gaze":
			# The eye turns to where it is looking; standing in the look hurts.
			var angle: float = time * 0.35 + hazard.phase
			var wide: float = planet.radius * (0.28 + 0.2 * sin(time * 0.21 + hazard.phase))
			var spot := _on(planet, sin(angle) * wide, cos(angle) * wide, 0.5)
			hazard.ring.position = spot
			hazard.node.look_at(spot)
			if here and _flat(at - spot).length() < 6.0 and at.y < spot.y + 12.0:
				_hurt(9, hazard.node.position, "IT SEES YOU")

func _physics_process(_delta: float) -> void:
	if not visible:
		return
	var time := fmod(Time.get_unix_time_from_system(), 10000.0)
	for m in movers:
		m.body.position = m.at + m.reach * sin(time * 0.6 + m.phase)
