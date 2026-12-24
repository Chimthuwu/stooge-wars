extends RefCounted
# What makes the Salvage Yard a scrapyard: cars pressed flat and stacked, heaps of cut steel, the crusher
# still going, a magnet crane over it all, the breakers' shed and the watchman. Everything stands off the
# walking lanes (x -56, -26, 8, 37, 56 and z -52, -26, 0, 26, 52) and off the flights to the decks.
# extra_levels.build_yard calls build() after the containers are dressed.

const Yard := preload("res://yard_kit.gd")
const City := preload("res://vault/city_kit.gd")

const SCRAP := Color(0.42, 0.26, 0.18)
const HAZE := Color(0.62, 0.58, 0.70)

static func build(root: Node3D) -> void:
	var k := City.new(root, 853, 0.95)
	k.setup(null, null, _people(root))
	Yard.bounce(root, Vector3(-42, 130, 0), HAZE, 0.75)
	Yard.bounce(root, Vector3(-25, -50, 0), Color(1.0, 0.70, 0.42), 0.40)
	# Pressed cars, up to five high.
	for spec: Array in [[-46.0, -20.0, 0.0, 5], [-40.0, -19.6, 0.1, 4], [-10.0, 20.0, 1.57, 5], [-15.0, 20.4, 1.5, 3], [-10.0, 32.4, 1.6, 4],
			[46.5, 20.2, 0.0, 4], [47.0, -20.5, 0.05, 5], [-14.0, -20.0, 1.57, 4], [30.0, 19.8, 0.0, 3], [-46.0, 20.0, 0.0, 4], [25.0, -32.6, 0.0, 4]]:
		for i in int(spec[3]):
			k.car(Vector3(spec[0] + 0.12 * sin(i * 2.0), i * 0.52, spec[1] + 0.1 * cos(i * 3.0)), spec[2] + 0.07 * sin(i * 5.0 + spec[0]), -1, -1, 0.42)
	# Cars waiting for it, one on its roof.
	k.car(Vector3(20.5, 0, 32.2), 1.4)
	k.car(Vector3(27, 0, 33.0), 1.9)
	k.car(Vector3(-17.5, 0, -32.4), 0.2)
	k.frame = Transform3D(Basis(Vector3.BACK, PI), Vector3(49, 1.05, 33))
	k.car(Vector3.ZERO, 0.4)
	k.at(0, 0, 0)
	_heap(k, Vector3(-46, 0, -32), 4.2, 3.4)
	_heap(k, Vector3(-3, 0, -32.5), 3.4, 2.6)
	_heap(k, Vector3(49, 0, -32), 3.8, 3.2)
	_heap(k, Vector3(17, 0, 19.8), 3.0, 2.2)
	_shed(k)
	_crusher(k)
	_crane(k)
	k.cabin(Vector3(-15, 0, 57), PI, Color(0.36, 0.42, 0.40), "WATCHMAN")
	for spot: Vector3 in [Vector3(-31, 0, 20), Vector3(41, 0, 31), Vector3(-20, 0, 57.5), Vector3(14, 0, 32), Vector3(12.5, 0, -18), Vector3(-51, 0, 14.5)]:
		k.tyres(spot, 5)
		k.tyres(spot + Vector3(1.1, 0, 0.5), 3)
	k.drums(Vector3(42.0, 0, 17.8), 5)
	k.drums(Vector3(-51.5, 0, -8.5), 6)
	k.forklift(Vector3(-20.5, 0, 33), 0.7, false)
	k.skip(Vector3(2.0, 0, 20.5), 0.1, Color(0.42, 0.30, 0.12))
	k.skip(Vector3(-52.0, 0, 9.0), 1.6)
	k.flood(Vector3(-54, 0, -56), PI * 1.25)
	k.flood(Vector3(56, 0, 57), PI * 0.25)
	k.flood(Vector3(-34, 0, 57), 0.0)
	k.flood(Vector3(30, 0, -57), PI)
	for spec: Array in [[Vector3(-26, 11, -46), Vector2(12, 11)], [Vector3(37, 11, 46), Vector2(12, 9.4)], [Vector3(8, 11, -46), Vector2(12, 9)], [Vector3(24, 11, 46), Vector2(6, 5)]]:
		k.stand(spec[0], spec[1], 0.0, SCRAP * 1.2)
	# Oil trodden into the ground.
	for i in 26:
		var p := Vector3(k.rng.randf_range(-50, 50), 0.018, k.rng.randf_range(-50, 50))
		k.drum("paint", p, k.rng.randf_range(0.6, 1.9), 0.5, 0.004, Color(0.05, 0.045, 0.055), false, 14)
	k.commit()
	var life := Life.new()
	life.name = "YardLife"
	root.add_child(life)

static func _people(root: Node3D):
	var crew = Yard.Civilians.new()
	crew.name = "YardCrew"
	root.add_child(crew)
	return crew

# Cut steel tipped in a heap: a mound with beams, plates, wheels and panels sticking out of it.
static func _heap(k, at: Vector3, r: float, h: float) -> void:
	k.heap(at, r, h, SCRAP * 0.8)
	for i in int(r * 14):
		var a: float = k.rng.randf() * TAU
		var out: float = sqrt(k.rng.randf()) * 0.94
		var p := at + Vector3(cos(a) * r * out, h * (1.0 - out) * 0.98 + 0.05, sin(a) * r * out)
		var turn := Vector3(k.rng.randf_range(-0.8, 0.8), a, k.rng.randf_range(-0.8, 0.8))
		match i % 6:
			0: k.box("metal", p, Vector3(1.6, 0.05, 1.0), [Color(0.45, 0.12, 0.10), Color(0.14, 0.30, 0.42), Color(0.55, 0.52, 0.46), Color(0.55, 0.42, 0.12)][k.rng.randi() % 4], false, turn)
			1: k.tube("paint", p, p + Vector3(cos(a), 0.6, sin(a)).normalized() * 0.22, 0.34, Yard.TYRE * 1.6, false, 12)
			2: k.tube("metal", p - Vector3(cos(a), -0.3, sin(a)) * 0.8, p + Vector3(cos(a), 0.4, sin(a)) * 0.8, 0.06, Yard.STEEL, false, 6)
			3: k.box("metal", p, Vector3(1.9, 0.14, 0.14), SCRAP * 1.3, false, turn)
			4: k.box("metal", p, Vector3(0.7, 0.5, 0.5), Yard.DARK * 1.6, false, turn)
			5: k.box("metal", p, Vector3(1.0, 0.7, 0.05), Yard.STEEL * 0.8, false, turn)

static func _shed(k) -> void:
	k.shed(Vector3(-41, 0, 32.4), 18.0, 6.4, 4.2, Color(0.44, 0.40, 0.42), "BREAKERS")
	k.car(Vector3(-46, 0.55, 32.4), 0.0, 3)
	for sx in [-1.2, 1.2]:
		k.box("concrete", Vector3(-46 + sx, 0.28, 32.4), Vector3(0.4, 0.56, 1.6), Yard.CONC * 0.7, false)
	k.workbench(Vector3(-36.0, 0, 34.8), PI)
	k.box("metal", Vector3(-49.2, 1.0, 34.6), Vector3(0.5, 2.0, 1.6), Color(0.50, 0.12, 0.10))
	for i in 4:
		k.box("metal", Vector3(-48.92, 0.4 + i * 0.42, 34.6), Vector3(0.05, 0.34, 1.4), Color(0.40, 0.09, 0.08), false)
	k.tube("metal", Vector3(-38.6, 0.0, 30.6), Vector3(-38.6, 1.5, 30.6), 0.16, Color(0.62, 0.16, 0.10), true, 10)
	k.tube("metal", Vector3(-38.2, 0.0, 30.6), Vector3(-38.2, 1.3, 30.6), 0.13, Color(0.12, 0.30, 0.18), true, 10)
	k.person("work", Vector3(-43.6, 0, 33.2), PI * 0.5)

static func _crusher(k) -> void:
	# A press you could park in. The platen and the car on its bed are Life's.
	k.at(24, 0, -20)
	k.box("plate", Vector3(0, 0.5, 0), Vector3(8.4, 1.0, 5.0), Yard.YELLOW * 0.8)
	for sx in [-1.0, 1.0]:
		k.box("plate", Vector3(sx * 3.9, 3.0, 0), Vector3(0.6, 5.0, 5.0), Yard.YELLOW * 0.75)
		for z in [-1.4, 1.4]:
			k.tube("metal", Vector3(sx * 3.1, 3.6, z), Vector3(sx * 3.1, 6.6, z), 0.2, Yard.STEEL, false, 10)
	k.box("plate", Vector3(0, 5.8, 0), Vector3(8.4, 0.9, 5.0), Yard.YELLOW * 0.8)
	for s in [-1.0, 1.0]:
		k.sign_board("CRUSHER", Vector3(0, 5.8, s * 2.58), 0.0 if s > 0 else PI, 0.7, Color(0.1, 0.1, 0.1), Yard.YELLOW)
		for i in 10:
			k.box("paint", Vector3(-3.8 + i * 0.84, 0.5, s * 2.53), Vector3(0.36, 0.9, 0.04), Yard.DARK * 0.6, false, Vector3(0, 0, 0.5))
	# Bars across both mouths: nobody has to find out.
	for s in [-1.0, 1.0]:
		for i in 4:
			k.tube("metal", Vector3(-3.6, 1.5 + i * 1.05, s * 2.35), Vector3(3.6, 1.5 + i * 1.05, s * 2.35), 0.05, Yard.STEEL, false, 6)
		k._solid_box(Vector3(0, 3.1, s * 2.35), Vector3(7.2, 4.2, 0.1))
	k.light(Vector3(0, 7.6, 4.5), Vector3(0, 1, 0), 13.0, 6.0, Color(1.0, 0.82, 0.55), 55.0)
	k.at(0, 0, 0)

static func _crane(k) -> void:
	# A tower crane east of the deck. Its jib reaches over the middle; the magnet hangs from it.
	var foot := Vector3(30, 0, 9.5)
	k.box("concrete", foot + Vector3(0, 0.4, 0), Vector3(3.6, 0.8, 3.6), Yard.CONC * 0.6)
	for sx in [-0.8, 0.8]:
		for sz in [-0.8, 0.8]:
			k.box("metal", foot + Vector3(sx, 13.0, sz), Vector3(0.22, 25.0, 0.22), Yard.YELLOW * 0.85)
	for i in 12:
		var y := 1.2 + i * 2.0
		for s in [-0.8, 0.8]:
			k.tube("metal", foot + Vector3(-0.8, y, s), foot + Vector3(0.8, y + 2.0, s), 0.06, Yard.YELLOW * 0.8, false, 5)
			k.tube("metal", foot + Vector3(s, y, 0.8), foot + Vector3(s, y + 2.0, -0.8), 0.06, Yard.YELLOW * 0.8, false, 5)
	var way := (Vector3(-6, 0, -4) - foot)
	way.y = 0.0
	way = way.normalized()
	var turn := Vector3(0, atan2(-way.z, way.x), 0)
	k.box("plate", foot + Vector3(0, 26.2, 0), Vector3(2.4, 2.0, 2.4), Yard.YELLOW * 0.8, true, turn)
	for h in [26.0, 27.6]:
		k.box("metal", foot + way * 13.0 + Vector3.UP * h, Vector3(46, 0.24, 0.9 if h < 27.0 else 0.24), Yard.YELLOW * 0.85, true, turn)
	for i in 22:
		var a := foot + way * (-9.0 + i * 2.0)
		k.tube("metal", a + Vector3.UP * (26.0 if i % 2 else 27.6), a + way * 2.0 + Vector3.UP * (27.6 if i % 2 else 26.0), 0.06, Yard.YELLOW * 0.8, false, 5)
	k.box("concrete", foot - way * 8.4 + Vector3.UP * 25.0, Vector3(2.6, 2.0, 1.6), Yard.CONC * 0.7, true, turn)
	k.box("glow", foot + way * 35.6 + Vector3.UP * 28.0, Vector3(0.4, 0.4, 0.4), Color(1.0, 0.12, 0.05), false)

# The press goes up and down on a wreck; the magnet swings another over the deck. Looks only.
class Life extends Node3D:
	var platen: Node3D
	var wreck: Node3D
	var load_: Node3D
	var clock := 0.0

	func _car(parent: Node3D, press: float, coat: int) -> void:
		var c = load("res://vault/city_kit.gd").new(parent, 9, 0.95)
		c.setup(null, null, null)
		c.car(Vector3.ZERO, 0.0, 2, coat, press)
		c.commit()
		for body in parent.find_children("*", "CollisionObject3D", true, false):
			body.queue_free()

	func _ready() -> void:
		var kit = load("res://yard_kit.gd")
		platen = Node3D.new()
		add_child(platen)
		var p = kit.new(platen, 3, 0.95)
		p.box("plate", Vector3.ZERO, Vector3(7.0, 0.7, 4.4), Yard.DARK * 2.0, false)
		p.commit()
		wreck = Node3D.new()
		wreck.position = Vector3(24, 1.0, -20)
		add_child(wreck)
		_car(wreck, 1.0, 3)
		load_ = Node3D.new()
		add_child(load_)
		var m = kit.new(load_, 4, 0.95)
		for s in [-0.3, 0.3]:
			m.tube("metal", Vector3(s, 0, 0), Vector3(s, -8.4, 0), 0.04, Yard.DARK, false, 4)
		m.drum("metal", Vector3(0, -9.2, 0), 1.3, 1.1, 0.8, Yard.DARK * 1.8, false, 18)
		m.commit()
		var held := Node3D.new()
		held.position = Vector3(0, -10.5, 0)
		held.rotation = Vector3(0.12, 0.5, 0.08)
		load_.add_child(held)
		_car(held, 0.8, 9)
		load_.position = Vector3(-5.4, 26.0, -4.7)

	func _process(delta: float) -> void:
		clock += delta
		# Eight seconds: down, held, up, and a new wreck while it is open.
		var t := fmod(clock, 8.0)
		var down := smoothstep(1.0, 3.2, t) * (1.0 - smoothstep(4.4, 6.4, t))
		platen.position = Vector3(24, lerpf(4.6, 2.0, down), -20)
		var left := 1.0 if t < 1.0 else minf(1.0, (platen.position.y - 1.35) / 1.4)
		if t > 3.2:
			left = 0.45
		wreck.scale = Vector3(1, clampf(left, 0.45, 1.0), 1)
		load_.rotation = Vector3(0.07 * sin(clock * 0.7), 0.3 * sin(clock * 0.21), 0.05 * sin(clock * 0.83))
