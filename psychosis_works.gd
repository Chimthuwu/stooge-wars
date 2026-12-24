extends RefCounted
# The four ways out of the Basin lead to four different places: a chapel hung upside down (north), a
# congregation that turns when you look away (south), a stair that came apart in the air (east) and a
# colonnade the lake is taking back (west). Something with ribs has grown up out of the water between them.
# psychosis_basin.build() calls build() before it joins its details.

const Yard := preload("res://yard_kit.gd")

const STONE := Color(0.40, 0.34, 0.48)
const PALE := Color(0.62, 0.56, 0.66)
const BONE := Color(0.66, 0.60, 0.56)
const FLESH := Color(0.34, 0.14, 0.24)
const BLACK := Color(0.035, 0.02, 0.05)
const MINT := Color(0.55, 1.0, 0.82)
const HIGH := 5.6
const LOW := 2.4

static func build(root: Node3D) -> void:
	var k := Yard.new(root, 877, 0.95)
	Yard.bounce(root, Vector3(-40, 160, 0), Color(0.62, 0.44, 0.95), 0.55)
	Yard.bounce(root, Vector3(28, -60, 0), Color(0.40, 0.75, 0.68), 0.30)
	_chapel(k)
	_stair(k)
	_colonnade(k)
	_growth(k)
	_deck(k)
	# Plinths for the congregation.
	for spot in Life.FIGURES:
		k.box("concrete", Vector3(spot.x, HIGH + 0.2, spot.y), Vector3(1.5, 0.4, 1.5), STONE, true)
	k.commit()
	var life := Life.new()
	life.name = "BasinLife"
	root.add_child(life)

static func _chapel(k) -> void:
	k.at(0, HIGH, -64.6)
	var h := 7.0
	k.box("concrete", Vector3(0, h * 0.5, -6.6), Vector3(17, h, 0.8), STONE)
	for s in [-1.0, 1.0]:
		k.box("concrete", Vector3(s * 5.3, h * 0.5, 6.2), Vector3(6.4, h, 0.8), STONE)
		for z in [-4.2, 3.9]:
			k.box("concrete", Vector3(s * 8.1, h * 0.5, z), Vector3(0.8, h, 4.6), STONE)
		k.box("concrete", Vector3(s * 8.1, 5.2, 0), Vector3(0.8, 3.6, 4.0), STONE)
		# Slit windows with nothing healthy behind them.
		for z in [-4.2, 3.9]:
			k.box("glow", Vector3(s * 7.66, 3.6, z), Vector3(0.06, 3.0, 0.4), Color(0.30, 0.12, 0.55), false)
			k.box("glow", Vector3(s * 8.54, 3.6, z), Vector3(0.06, 3.0, 0.4), Color(0.42, 0.18, 0.75), false)
		k.box("concrete", Vector3(s * 4.4, h + 1.7, 0), Vector3(9.9, 0.5, 14.4), PALE * 0.7, true, Vector3(0, 0, -s * 0.42))
		k.box("concrete", Vector3(s * 2.35, 3.0, 6.7), Vector3(0.5, 6.0, 0.5), PALE, false)
	k.box("concrete", Vector3(0, 5.8, 6.2), Vector3(4.2, 2.4, 0.8), STONE)
	k.box("concrete", Vector3(0, 6.1, 6.7), Vector3(5.6, 0.5, 0.7), PALE, false)
	# Everything that belongs on the floor is on the ceiling, and lit from there.
	k.box("paint", Vector3(0, 6.9, -0.2), Vector3(15.4, 0.2, 12.6), Color(0.16, 0.10, 0.10), false)
	for i in 4:
		for s in [-1.0, 1.0]:
			var p := Vector3(s * 4.2, 6.8, -3.0 + i * 2.2)
			k.box("paint", p + Vector3(0, -0.45, 0), Vector3(4.4, 0.1, 0.5), Color(0.30, 0.19, 0.12), false)
			k.box("paint", p + Vector3(0, -0.75, 0.28), Vector3(4.4, 0.9, 0.08), Color(0.26, 0.16, 0.10), false)
			for e in [-2.1, 2.1]:
				k.box("paint", p + Vector3(e, -0.4, 0.1), Vector3(0.1, 0.8, 0.6), Color(0.20, 0.12, 0.08), false)
	for i in 7:
		var a := TAU * i / 7.0
		k.drum("paint", Vector3(cos(a) * 1.0, 5.6, -4.6 + sin(a) * 0.5), 0.05, 0.07, 1.2, BONE, false, 6)
		k.box("glow", Vector3(cos(a) * 1.0, 5.48, -4.6 + sin(a) * 0.5), Vector3(0.09, 0.2, 0.09), MINT, false)
	k.light(Vector3(0, 6.2, -2.0), Vector3(0, 0, -2.6), 11.0, 6.0, MINT, 66.0)
	# On the floor there is only the outline of where it all stood.
	for i in 4:
		for s in [-1.0, 1.0]:
			k.box("paint", Vector3(s * 4.2, 0.02, -3.0 + i * 2.2), Vector3(4.4, 0.03, 0.6), BLACK, false)
	k.box("paint", Vector3(0, 0.02, -4.8), Vector3(3.0, 0.03, 1.2), BLACK, false)
	k.at(0, 0, 0)

# Steps that hang in the air, up to a landing with a door on it. Each is one easy hop from the last.
static func _stair(k) -> void:
	var way := [Vector3(59.5, 3.7, -9), Vector3(63.0, 5.0, -10.6), Vector3(66.8, 6.3, -9.6), Vector3(69.6, 7.6, -6.4), Vector3(70.4, 8.9, -2.4), Vector3(69.6, 10.2, 1.4)]
	for i in way.size():
		k.box("concrete", way[i] - Vector3(0, 0.3, 0), Vector3(3.0, 0.6, 2.4), PALE * (0.85 + 0.05 * (i % 3)), true, Vector3(0, i * 0.45, 0))
		k.heap(way[i] - Vector3(0, 1.0, 0), 0.9, 0.5, STONE)
		for j in 3:
			k.box("concrete", way[i] + Vector3(k.rng.randf_range(-1.6, 1.6), -1.2 - j * 0.7, k.rng.randf_range(-1.2, 1.2)), Vector3.ONE * k.rng.randf_range(0.2, 0.55), STONE, false, Vector3(j, i, j * 2.0))
	k.box("concrete", Vector3(68, 12.4, 6.5), Vector3(7.0, 1.0, 7.0), PALE * 0.85)
	k.box("concrete", Vector3(69.4, 11.3, 3.4), Vector3(2.6, 0.5, 1.8), PALE * 0.8)
	for s in [-1.0, 1.0]:
		k.box("concrete", Vector3(68 + s * 1.5, 14.9, 9.4), Vector3(0.6, 4.0, 0.7), STONE)
	k.box("concrete", Vector3(68, 17.1, 9.4), Vector3(4.2, 0.6, 0.9), STONE)
	k.box("paint", Vector3(68, 14.8, 9.5), Vector3(2.4, 4.0, 0.1), BLACK * 0.4, false)
	# The same stair again, underneath, the wrong way up.
	for i in 9:
		k.box("concrete", Vector3(58.0 + i * 1.5, 19.5 - i * 0.8, -4.0), Vector3(1.5, 0.8, 4.0), STONE * 0.8, false)
	k.box("concrete", Vector3(55.4, 19.9, -4.0), Vector3(4.0, 0.8, 5.0), STONE * 0.8, false)
	k.light(Vector3(63, 15, 2), Vector3(66, 2, -2), 22.0, 5.0, Color(0.72, 0.50, 1.0), 58.0)

static func _colonnade(k) -> void:
	for s in [-1.0, 1.0]:
		for i in 4:
			var x := -60.5 - i * 5.0
			var lean: float = s * 0.05 * i
			var tall: float = [8.4, 8.4, 6.0, 3.4][i] if s < 0 else [8.4, 5.0, 8.4, 6.6][i]
			k.box("concrete", Vector3(x, LOW + 0.35, s * 10.0), Vector3(2.2, 0.7, 2.2), STONE)
			k.tube("concrete", Vector3(x, LOW + 0.6, s * 10.0), Vector3(x + sin(lean) * tall, LOW + tall, s * 10.0 + lean * 2.0), 0.8, PALE * 0.9, true, 12)
			if tall > 8.0:
				k.box("concrete", Vector3(x + sin(lean) * tall, LOW + tall + 0.3, s * 10.0 + lean * 2.0), Vector3(2.4, 0.6, 2.4), PALE)
		# What is left of the roof beam; and the columns that already went in.
		k.box("concrete", Vector3(-63.0, LOW + 9.4, s * 10.0), Vector3(7.6, 1.2, 1.8), STONE, true, Vector3(0, 0, 0.03 * s))
		for i in 3:
			var x := -56.0 - i * 9.0
			k.tube("concrete", Vector3(x, -9, s * (19.0 + i * 3.0)), Vector3(x - 1.5, -2.5 + i, s * (20.0 + i * 3.0)), 0.8, STONE, true, 12)
	# A basin let into the paving, brim full of the lake.
	k.drum("concrete", Vector3(-69.5, LOW, 0), 3.4, 3.2, 0.5, PALE * 0.8, true, 24)
	k.drum("paint", Vector3(-69.5, LOW + 0.5, 0), 2.9, 2.9, 0.02, BLACK, false, 24)
	for i in 5:
		var a := TAU * i / 5.0
		k.box("glow", Vector3(-69.5 + cos(a) * 1.6, LOW + 0.53, sin(a) * 1.6), Vector3(0.5, 0.01, 0.12), MINT * 0.8, false, Vector3(0, -a, 0))
	k.light(Vector3(-66, LOW + 9.0, 0), Vector3(-69, LOW, 0), 14.0, 5.0, MINT, 60.0)

# Ribs out of the water over the causeway and the northern span, and the cord they grew from.
static func _growth(k) -> void:
	for i in 6:
		_rib(k, Vector3(-33.5 - i * 4.0, 0, 0), 0.0, 9.5 + 1.6 * sin(i * 1.3))
	for i in 3:
		_rib(k, Vector3(0, 0, -34.0 - i * 4.5), PI * 0.5, 10.5 - i)
	for s in [-1.0, 1.0]:
		var last := Vector3(s * 31.0, -8, 34.0)
		for i in range(1, 15):
			var t := i / 14.0
			var next := Vector3(s * (31.0 - 7.5 * t), -8.0 + 16.5 * t + sin(t * 9.0) * 0.5, 34.0 - 26.0 * t + cos(t * 7.0) * 1.4 * s)
			k.tube("concrete", last, next, 0.75 - 0.5 * t, FLESH, false, 9)
			last = next
	# It has come down through the galleries.
	for s in [-1.0, 1.0]:
		for i in 9:
			var p := Vector3(s * (15.0 + (i * 5) % 13), 7.2, -8.5 + i * 2.1)
			var long := 0.8 + 0.5 * ((i * 7) % 5)
			k.tube("concrete", p, p + Vector3(0.12 * s, -long, 0.1), 0.09, FLESH * 1.2, false, 6)
			k.drum("concrete", p + Vector3(0.12 * s, -long - 0.28, 0.1), 0.05, 0.2, 0.3, FLESH * 1.5, false, 8)
			if i % 3 == 0:
				k.box("glow", p + Vector3(0.12 * s, -long - 0.3, 0.1), Vector3(0.12, 0.05, 0.12), MINT, false)

static func _rib(k, at: Vector3, yaw: float, tall: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for s in [-1.0, 1.0]:
		var last := at + b * Vector3(0, -8.5, s * 8.4)
		for i in range(1, 11):
			var t := i / 10.0
			var next := at + b * Vector3(0.5 * sin(t * 3.0), lerpf(-8.5, tall, sin(t * PI * 0.5)), s * (8.4 * cos(t * PI * 0.5) + 0.5))
			k.tube("concrete", last, next, 0.46 - 0.3 * t, BONE * 0.8, false, 8)
			last = next

static func _deck(k) -> void:
	# Doors standing on their own about the main deck. One is open a hand's width.
	for spec: Array in [[Vector3(-7, 0, -4), 0.5], [Vector3(24.5, 0, -24.5), 2.3], [Vector3(-25, 0, 24), 0.9]]:
		k.at(spec[0].x, 0, spec[0].z, spec[1])
		for s in [-1.0, 1.0]:
			k.box("paint", Vector3(s * 0.75, 1.4, 0), Vector3(0.22, 2.8, 0.3), Color(0.30, 0.20, 0.15))
		k.box("paint", Vector3(0, 2.8, 0), Vector3(1.9, 0.24, 0.34), Color(0.30, 0.20, 0.15), false)
		k.box("paint", Vector3(0.08, 1.35, 0.14), Vector3(1.2, 2.6, 0.08), Color(0.42, 0.40, 0.44), true, Vector3(0, 0.22, 0))
		k.box("glow", Vector3(-0.61, 1.35, 0), Vector3(0.05, 2.5, 0.05), MINT, false)
		k.drum("metal", Vector3(0.5, 1.2, 0.24), 0.05, 0.05, 0.08, Color(0.6, 0.5, 0.25), false, 8)
	k.at(0, 0, 0)

# The congregation, the slow stones overhead, and what they say. Looks and sound only.
class Life extends Node3D:
	const FIGURES := [Vector2(-9, 58), Vector2(-5, 62), Vector2(-10, 65), Vector2(-4, 68.5), Vector2(4.5, 60.5), Vector2(9.5, 59), Vector2(10, 64), Vector2(5, 66.5), Vector2(10.5, 69.5), Vector2(-10.5, 70)]
	var figures: Array[Node3D] = []
	var stones: Array[Node3D] = []
	var clock := 0.0
	var wait := 6.0
	var voice: AudioStreamPlayer3D

	func _figure(kind: int) -> Node3D:
		var body := Node3D.new()
		var k = Yard.new(body, 31 + kind, 0.95)
		var tall: float = [2.6, 3.4, 2.1][kind]
		# A robe with folds, no arms, a hood and nothing under it; the last one's neck goes on too long.
		k.drum("concrete", Vector3.ZERO, 0.62, 0.34, tall * 0.72, PALE * 0.75, false, 14)
		for i in 10:
			var a := TAU * i / 10.0
			k.tube("concrete", Vector3(cos(a) * 0.62, 0.02, sin(a) * 0.62), Vector3(cos(a) * 0.32, tall * 0.7, sin(a) * 0.32), 0.07, PALE * 0.62, false, 5)
		var top := tall * 0.72
		if kind == 1:
			k.tube("concrete", Vector3(0, top, 0), Vector3(0.12, top + 0.7, 0.16), 0.12, PALE * 0.7, false, 8)
			top += 0.6
		k.drum("concrete", Vector3(0, top - 0.05, 0.02), 0.34, 0.27, 0.36, PALE * 0.8, false, 12)
		k.drum("concrete", Vector3(0, top + 0.31, 0.0), 0.27, 0.04, 0.24, PALE * 0.8, false, 12)
		k.box("paint", Vector3(0, top + 0.12, 0.27), Vector3(0.32, 0.36, 0.14), BLACK * 0.3, false)
		k.commit()
		for extra in body.find_children("*", "CollisionObject3D", true, false):
			extra.free()
		return body

	func _ready() -> void:
		for i in FIGURES.size():
			var one := _figure(i % 3)
			add_child(one)
			one.position = Vector3(FIGURES[i].x, HIGH + 0.4, FIGURES[i].y)
			one.rotation.y = PI
			figures.append(one)
		for i in 7:
			var stone := Node3D.new()
			var k = Yard.new(stone, 60 + i, 0.95)
			var size := 1.2 + 0.5 * (i % 4)
			k.box("concrete", Vector3.ZERO, Vector3(size * 1.5, size, size), STONE, false)
			k.box("concrete", Vector3(0, size * 0.55, 0), Vector3(size * 1.6, 0.2, size * 1.1), PALE * 0.8, false)
			k.commit()
			add_child(stone)
			stones.append(stone)
		voice = AudioStreamPlayer3D.new()
		voice.bus = "Ambient"
		voice.unit_size = 9.0
		voice.max_distance = 60.0
		add_child(voice)

	func _process(delta: float) -> void:
		clock += delta
		for i in stones.size():
			var a := TAU * i / stones.size() + clock * 0.03
			stones[i].position = Vector3(cos(a) * (15.0 + 3.0 * (i % 3)), 24.0 + i * 1.7 + sin(clock * 0.3 + i) * 0.8, sin(a) * 15.0 - 6.0)
			stones[i].rotation = Vector3(clock * 0.05 + i, a, clock * 0.03 * (i % 3))
		var eye := get_viewport().get_camera_3d()
		if eye == null:
			return
		for one in figures:
			if eye.is_position_in_frustum(one.global_position + Vector3.UP * 1.5):
				continue
			var to := eye.global_position - one.global_position
			one.rotation.y = atan2(to.x, to.z)
		wait -= delta
		if wait < 0.0:
			wait = randf_range(9.0, 18.0)
			var near: Node3D = figures[randi() % figures.size()]
			voice.global_position = near.global_position + Vector3.UP * 2.0
			voice.stream = load("res://sky/hell_audio.gd").get_sound("whisper", randi() % 3)
			voice.volume_db = -9.0
			voice.play()
