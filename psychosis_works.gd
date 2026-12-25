extends RefCounted
# The four ways out of the Basin lead to four different places: a chapel hung upside down (north), a
# congregation that turns when you look away (south), a stair that came apart in the air (east) and a
# colonnade the lake is taking back (west). Something with ribs has grown up out of the water between them.
# psychosis_basin.build() calls build() before it joins its details.

const Yard := preload("res://yard_kit.gd")
const Eyes := preload("res://sky/eyes.gd")
const IRIS := Color(0.55, 0.95, 0.8)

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
	_galleries(k)
	_floors(k, root)
	_east(k)
	var eyes := _watchers(k, root)
	# Plinths for the congregation.
	for spot in Life.FIGURES:
		k.box("concrete", Vector3(spot.x, HIGH + 0.2, spot.y), Vector3(1.5, 0.4, 1.5), STONE, true)
		# They turn on the spot, so what stops you is round.
		var robe := CylinderShape3D.new()
		robe.radius = 0.52
		robe.height = 2.6
		k._collide(robe, Transform3D(Basis(), Vector3(spot.x, HIGH + 1.7, spot.y)))
	k.commit()
	var life := Life.new()
	life.name = "BasinLife"
	life.eyes = eyes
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
		root_of(k, way[i] - Vector3(0, 0.55, 0), 1.35, 1.05, 1.5 + 0.25 * (i % 3), STONE, i * 0.45)
		for j in 3:
			root_of(k, way[i] + Vector3(k.rng.randf_range(-1.6, 1.6), -1.9 - j * 0.6, k.rng.randf_range(-1.2, 1.2)), 0.22, 0.2, 0.35, STONE)
	k.box("concrete", Vector3(68, 12.4, 6.5), Vector3(7.0, 1.0, 7.0), PALE * 0.85)
	root_of(k, Vector3(68, 12.0, 6.5), 3.3, 3.3, 3.4, STONE)
	k.box("concrete", Vector3(69.4, 11.3, 3.4), Vector3(2.6, 0.5, 1.8), PALE * 0.8)
	for s in [-1.0, 1.0]:
		k.box("concrete", Vector3(68 + s * 1.5, 14.9, 9.4), Vector3(0.6, 4.0, 0.7), STONE)
	k.box("concrete", Vector3(68, 17.1, 9.4), Vector3(4.2, 0.6, 0.9), STONE)
	k.box("paint", Vector3(68, 14.8, 9.5), Vector3(2.4, 4.0, 0.1), BLACK * 0.4)
	# The same stair again, underneath, the wrong way up.
	for i in 9:
		var p := Vector3(58.0 + i * 1.5, 19.5 - i * 0.8, -4.0)
		k.box("concrete", p, Vector3(1.5, 0.8, 3.6), STONE * 0.8)
		k.box("concrete", p + Vector3(0, -0.45, 0), Vector3(1.62, 0.12, 3.9), PALE * 0.8, false)
		# Its banister hangs from it.
		for s in [-1.0, 1.0]:
			k.drum("concrete", p + Vector3(0, -1.6, s * 1.75), 0.09, 0.13, 1.1, PALE * 0.75, false, 8)
	for s in [-1.0, 1.0]:
		k.tube("concrete", Vector3(57.3, 18.25, -4.0 + s * 1.75), Vector3(70.7, 11.1, -4.0 + s * 1.75), 0.14, PALE * 0.85, false, 8)
	k.box("concrete", Vector3(55.4, 19.9, -4.0), Vector3(4.0, 0.8, 5.0), STONE * 0.8)
	# The ground it was torn from is above it.
	k.box("concrete", Vector3(55.4, 20.5, -4.0), Vector3(4.6, 0.5, 5.6), STONE * 0.6, false)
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
			k.tube("concrete", last, next, 0.75 - 0.5 * t, FLESH, true, 9)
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
			k.tube("concrete", last, next, 0.46 - 0.3 * t, BONE * 0.8, true, 8)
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
	var eyes: Array = []            # socketed eyes: they follow you, and blink one at a time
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
			# A length of cornice or a column drum, still in the rock it broke away with.
			load("res://psychosis_works.gd").root_of(k, Vector3(0, 0.1, 0), size * 0.95, size * 0.7, size * 1.2, STONE)
			if i % 2 == 0:
				k.box("concrete", Vector3(0, 0.22, 0), Vector3(size * 1.7, 0.34, size * 1.1), PALE * 0.8, false)
				k.box("concrete", Vector3(0, 0.5, 0), Vector3(size * 1.9, 0.24, size * 1.3), PALE * 0.9, false)
			else:
				k.drum("concrete", Vector3(0, 0.05, 0), size * 0.5, size * 0.46, size * 0.9, PALE * 0.85, false, 14)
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
		for i in eyes.size():
			var one: MeshInstance3D = eyes[i]
			var way := (one.global_basis.orthonormalized().inverse() * (eye.global_position - one.global_position)).normalized()
			var material: ShaderMaterial = one.material_override
			var blink := fposmod(clock * 0.11 + i * 0.37, 1.0)
			material.set_shader_parameter("open", 1.0 - smoothstep(0.0, 0.012, blink) * (1.0 - smoothstep(0.02, 0.045, blink)))
			material.set_shader_parameter("gaze", Vector2(clampf(way.x * 0.5, -0.34, 0.34), clampf(way.y * 0.3, -0.07, 0.05)))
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

# ------------------------------------------------------------------ stone, lids and what holds them

# Rock under something that was torn up: as wide as it at the top, ragged, running down to a point.
static func root_of(k, top: Vector3, rx: float, rz: float, down: float, col: Color, yaw := 0.0) -> void:
	var sides := 11
	var b := Basis(Vector3.UP, yaw)
	var rows := []
	for row: Array in [[1.0, 0.0], [0.88, 0.28], [0.5, 0.58], [0.24, 0.8]]:
		var line := []
		for s in sides:
			var a := TAU * s / sides
			var r: float = row[0] * k.rng.randf_range(0.82, 1.12)
			line.append(k.frame * (top + b * Vector3(cos(a) * rx * r, -down * (row[1] + (k.rng.randf_range(-0.07, 0.07) if row[1] > 0.0 else 0.0)), sin(a) * rz * r)))
		rows.append(line)
	var tip: Vector3 = k.frame * (top - Vector3(0, down, 0))
	var middle: Vector3 = k.frame * (top - Vector3(0, down * 0.3, 0))
	var lid: Vector3 = k.frame * top
	var bag = k._bag("rock", lid)
	for s in sides:
		var t := (s + 1) % sides
		var shade: Color = k._shade("rock", col * k.rng.randf_range(0.7, 1.05))
		for j in rows.size() - 1:
			k._tri(bag, rows[j][s], rows[j][t], rows[j + 1][t], shade, middle)
			k._tri(bag, rows[j][s], rows[j + 1][t], rows[j + 1][s], shade, middle)
		k._tri(bag, rows[-1][s], rows[-1][t], tip, shade, middle)
		k._tri(bag, rows[0][s], rows[0][t], lid, shade, middle)

# Heavy lids round an eye `wide` across at the frame's origin, looking along +z: the same two curves the
# eye's shader opens to, thickened into stone. `shell` closes the back, for one that hangs in the open.
static func lids(k, wide: float, col: Color, shell := false) -> void:
	var h := wide * 0.5
	var n := 28
	# [out from the eye's edge, forward], in half widths: under the edge, over the fold, back into the stone.
	var steps := [[-0.03, 0.02], [0.03, 0.15], [0.13, 0.20], [0.20, 0.13], [0.29, 0.15], [0.42, -0.02], [0.50, -0.30]]
	var bag = k._bag("concrete", k.frame.origin)
	var middle: Vector3 = k.frame * Vector3(0, 0, -h * 0.45)
	for up in [1.0, -1.0]:
		var rows := []
		for i in n + 1:
			var x := -1.0 + 2.0 * i / n
			var y := 0.60 * pow(1.0 - pow(absf(x), 2.1), 0.72) if up > 0.0 else -0.50 * pow(1.0 - pow(absf(x), 2.3), 0.8)
			# Outward is up in the middle and away to the side at the corners.
			var out := Vector2(x * 1.1, up * (1.0 - absf(x) * 0.75 if i > 0 and i < n else 0.0)).normalized()
			var line := []
			for step: Array in steps:
				var weight: float = 1.25 if up > 0.0 else 0.85
				line.append(k.frame * Vector3((x + out.x * step[0] * weight) * h, (y + out.y * step[0] * weight) * h, step[1] * h))
			rows.append(line)
		for i in n:
			for j in steps.size() - 1:
				var shade: Color = k._shade("concrete", col * [0.45, 0.95, 0.8, 0.62, 0.9, 0.7][j])
				k._tri(bag, rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], shade, middle)
				k._tri(bag, rows[i][j], rows[i + 1][j + 1], rows[i][j + 1], shade, middle)
			if shell:
				k._tri(bag, rows[i][-1], rows[i + 1][-1], k.frame * Vector3(0, 0, -h * 0.75), k._shade("concrete", col * 0.6), k.frame.origin)

static func _eye(k, root: Node3D, wide: float) -> MeshInstance3D:
	var one := Eyes.socketed(wide, IRIS)
	root.add_child(one)
	one.transform = k.frame * Transform3D(Basis.from_scale(Vector3.ONE * wide * 2.5), Vector3.ZERO)
	return one

# Three of the congregation, forty metres tall, stand in the lake with an eye where the face should be.
# Another eye hangs in the great arch, in lids of stone, on chains.
static func _watchers(k, root: Node3D) -> Array:
	var eyes := []
	for spec: Array in [[Vector3(-108, -9, -82), 46.0], [Vector3(118, -9, 52), 40.0], [Vector3(24, -9, 128), 43.0]]:
		var foot: Vector3 = spec[0]
		var tall: float = spec[1]
		var yaw := atan2(-foot.x, -foot.z)
		k.at(foot.x, foot.y, foot.z, yaw)
		_colossus(k, tall)
		var wide := tall * 0.27
		k.frame = k.frame * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, tall * 0.80, tall * 0.186))
		lids(k, wide, STONE * 1.15)
		eyes.append(_eye(k, root, wide))
	k.at(0, 11.6, -18.0)
	lids(k, 6.4, STONE * 1.2, true)
	k._solid_box(Vector3(0, 0, -0.7), Vector3(6.6, 3.6, 1.6))
	eyes.append(_eye(k, root, 6.4))
	for s in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			_chain(k, Vector3(s * 3.4, y * 0.9, -0.4), Vector3(s * 7.4, 0.6 + y * 4.4, 0))
	k.at(0, 0, 0)
	return eyes

static func _chain(k, a: Vector3, b: Vector3) -> void:
	var n := int(a.distance_to(b) / 0.42)
	var way := (b - a).normalized()
	var side := way.cross(Vector3.BACK).normalized()
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		var across: Vector3 = side if i % 2 == 0 else Vector3.BACK
		for s in [-1.0, 1.0]:
			k.tube("metal", p - way * 0.27 + across * s * 0.12, p + way * 0.27 + across * s * 0.12, 0.05, Color(0.20, 0.17, 0.19), false, 5)

# A robe in deep folds, narrow shoulders and a hood, all one piece of stone.
static func _colossus(k, tall: float) -> void:
	var sides := 54
	var rows := []
	# height, half width, half depth, how deep the folds are
	for row: Array in [[0.0, 0.34, 0.30, 0.16], [0.10, 0.30, 0.26, 0.16], [0.30, 0.245, 0.21, 0.13], [0.48, 0.215, 0.18, 0.09], [0.58, 0.215, 0.165, 0.05], [0.635, 0.17, 0.145, 0.02], [0.68, 0.165, 0.15, 0.0], [0.76, 0.195, 0.17, 0.0], [0.84, 0.185, 0.165, 0.0], [0.91, 0.13, 0.125, 0.0], [0.965, 0.06, 0.07, 0.0], [1.0, 0.004, 0.004, 0.0]]:
		var line := []
		for s in sides:
			var a := TAU * s / sides
			var fold: float = 1.0 + row[3] * (sin(a * 9.0 + 0.8 * sin(a * 2.0)) * 0.6 + sin(a * 17.0 + 1.0) * 0.3)
			line.append(k.frame * Vector3(sin(a) * row[1] * fold * tall, row[0] * tall, cos(a) * row[2] * fold * tall - row[0] * row[0] * tall * 0.02))
		rows.append(line)
	var bag = k._bag("concrete", k.frame.origin)
	for j in rows.size() - 1:
		var mid: Vector3 = k.frame * Vector3(0, tall * 0.5 * (j + 0.5) / rows.size() * 2.0, 0)
		mid = (rows[j][0] + rows[j][sides / 2] + rows[j + 1][0] + rows[j + 1][sides / 2]) * 0.25
		for s in sides:
			var t := (s + 1) % sides
			# Black where the lake has been up it.
			var shade: Color = k._shade("concrete", STONE.lerp(PALE, 0.25) * (0.35 if j == 0 else 0.7 if j == 1 else 0.95))
			k._tri(bag, rows[j][s], rows[j][t], rows[j + 1][t], shade, mid)
			k._tri(bag, rows[j][s], rows[j + 1][t], rows[j + 1][s], shade, mid)

# The stairs up get a parapet that follows them; the galleries get the timbers that hold them up.
static func _galleries(k) -> void:
	var tilt := atan2(8.0, 19.0)
	for s in [-1.0, 1.0]:
		for e in [-1.0, 1.0]:
			var x: float = s * 21.0 + e * 2.33
			var a := Vector3(x, (30.0 - 26.0) * 8.0 / 19.0, 26.0)
			var b := Vector3(x, 8.0, 11.0)
			var mid := (a + b) * 0.5
			var long := a.distance_to(b)
			k.box("concrete", mid + Vector3(0, 0.15, 0), Vector3(0.34, 1.4, long), STONE * 0.9, true, Vector3(tilt, 0, 0))
			k.box("concrete", mid + Vector3(0, 0.98, 0), Vector3(0.56, 0.18, long + 0.2), PALE * 0.85, false, Vector3(tilt, 0, 0))
			k.box("concrete", Vector3(x, 1.4, 26.2), Vector3(0.7, 2.8, 0.7), STONE, true)
			k.box("concrete", Vector3(x, 2.9, 26.2), Vector3(0.95, 0.24, 0.95), PALE, false)
			_candles(k, Vector3(x, 3.02, 26.2), 3, 0.22)
		for i in 6:
			var z := -9.6 + i * 3.84
			k.box("concrete", Vector3(s * 21.0, 6.95, z), Vector3(16.2, 0.5, 0.55), STONE * 0.8, false)
			for e in [13.2, 28.8]:
				k.box("concrete", Vector3(s * e, 6.6, z), Vector3(0.7, 0.4, 0.75), PALE * 0.7, false)
		for x in [16.0, 21.0, 26.0]:
			k.box("concrete", Vector3(s * x, 7.05, 0), Vector3(0.4, 0.3, 21.6), STONE * 0.65, false)
		k.light(Vector3(s * 21.0, 6.6, 0), Vector3(s * 21.0, 0, 0), 13.0, 3.0, Color(0.62, 0.42, 1.0), 68.0)

static func _candles(k, at: Vector3, count: int, spread: float) -> void:
	for i in count:
		var a := TAU * i / count + at.x
		var p := at + Vector3(cos(a), 0, sin(a)) * spread * (0.6 + 0.5 * ((i * 3) % 4) / 3.0)
		var tall := 0.12 + 0.09 * ((i * 5) % 4)
		k.drum("paint", p, 0.055, 0.045, tall, BONE, false, 7)
		k.drum("glow", p + Vector3(0, tall + 0.01, 0), 0.026, 0.004, 0.11, Color(1.0, 0.72, 0.42), false, 6)

# A band of cut stone laid in a circle, with the pieces that have gone missing.
static func _band(k, c: Vector3, r0: float, r1: float, col: Color, gaps := 0.12, pieces := 0) -> void:
	var n: int = pieces if pieces > 0 else int(TAU * r1 / 1.6)
	for i in n:
		if k.rng.randf() < gaps:
			continue
		var a0 := TAU * (i + 0.03) / n
		var a1 := TAU * (i + 0.97) / n
		var high: float = 0.012 + k.rng.randf() * 0.008
		var shade: Color = k._shade("concrete", col * k.rng.randf_range(0.8, 1.1))
		var bag = k._bag("concrete", c)
		var p := [c + Vector3(cos(a0) * r0, high, sin(a0) * r0), c + Vector3(cos(a0) * r1, high, sin(a0) * r1), c + Vector3(cos(a1) * r1, high, sin(a1) * r1), c + Vector3(cos(a1) * r0, high, sin(a1) * r0)]
		k._tri(bag, p[0], p[1], p[2], shade, c - Vector3(0, 3, 0))
		k._tri(bag, p[0], p[2], p[3], shade, c - Vector3(0, 3, 0))

# Every deck had a pattern in its paving once, and an eye in the middle of it.
static func _floors(k, root: Node3D) -> void:
	for spec: Array in [[Vector3(0, 0, 0), 17.0], [Vector3(64, LOW, 0), 9.0], [Vector3(0, HIGH, 64), 9.0]]:
		var c: Vector3 = spec[0]
		var r: float = spec[1]
		_band(k, c, r * 0.94, r, BLACK * 2.2, 0.1)
		_band(k, c, r * 0.86, r * 0.925, PALE * 0.82, 0.16)
		_band(k, c, r * 0.50, r * 0.55, BLACK * 2.2, 0.1)
		for i in 12:
			var a := TAU * i / 12.0
			if i % 5 == 3:
				continue
			k.box("concrete", c + Vector3(cos(a), 0, sin(a)) * r * 0.705 + Vector3(0, 0.004, 0), Vector3(r * 0.30, 0.016, 0.34 if i % 3 else 0.7), (PALE * 0.8 if i % 3 else BLACK * 2.2), false, Vector3(0, -a, 0))
		var mark := Eyes.sigil(r * 1.0, Color(0.42, 0.28, 0.9), 0.55)
		root.add_child(mark)
		mark.position = c + Vector3(0, 0.05, 0)
	# Cracks with the lake's light coming up through them.
	for spec: Array in [[Vector3(-26, 0, 12), 0.4], [Vector3(27, 0, -16), 2.4], [Vector3(-8, 0, -27), 5.6], [Vector3(72, LOW, -11.5), 2.7], [Vector3(-9, HIGH, 55), 0.9]]:
		var p: Vector3 = spec[0]
		var a: float = spec[1]
		for i in 9:
			a += k.rng.randf_range(-0.7, 0.7)
			var next: Vector3 = p + Vector3(cos(a), 0, sin(a)) * k.rng.randf_range(0.5, 1.1)
			var wide := 0.10 * (1.0 - i / 10.0)
			k.box("paint", (p + next) * 0.5 + Vector3(0, 0.006, 0), Vector3(p.distance_to(next) + 0.05, 0.008, wide * 3.0), BLACK, false, Vector3(0, -a, 0))
			k.box("glow", (p + next) * 0.5 + Vector3(0, 0.012, 0), Vector3(p.distance_to(next) + 0.03, 0.008, wide), Color(0.42, 0.20, 0.85), false, Vector3(0, -a, 0))
			p = next
	for spot in [Vector3(12.2, 0, 17.4), Vector3(-17.4, 0, 12.2), Vector3(-12.2, 0, -17.4), Vector3(17.4, 0, -12.2), Vector3(6.0, 0, -15.0), Vector3(-6.0, 0, -15.0), Vector3(56.5, LOW, -11.8), Vector3(72.4, LOW, 11.6), Vector3(-3.4, HIGH, 71.4), Vector3(3.4, HIGH, 71.4)]:
		_candles(k, spot, 7, 0.55)

# Under the broken stair lie the drums of the column that held it, its capital and a drift of rubble.
static func _east(k) -> void:
	k.box("concrete", Vector3(58.4, LOW + 0.62, 10.6), Vector3(2.6, 0.7, 2.6), PALE * 0.85, true, Vector3(0.16, 0.6, 0.10))
	k.box("concrete", Vector3(58.3, LOW + 1.12, 10.6), Vector3(2.0, 0.5, 2.0), STONE, true, Vector3(0.16, 0.6, 0.10))
	for spec: Array in [[Vector3(63.0, LOW, 11.3), 0.2], [Vector3(66.2, LOW, 11.0), 0.5], [Vector3(69.6, LOW, 11.7), -0.3]]:
		var c: Vector3 = spec[0]
		var way := Vector3(cos(spec[1]), 0, sin(spec[1])) * 1.05
		k.tube("concrete", c - way + Vector3(0, 0.78, 0), c + way + Vector3(0, 0.78, 0), 0.8, PALE * 0.85, true, 16)
		k.tube("concrete", c - way * 0.12 + Vector3(0, 0.78, 0), c + way * 0.12 + Vector3(0, 0.78, 0), 0.86, STONE, false, 16)
	for i in 16:
		var p := Vector3(k.rng.randf_range(55.5, 73.0), LOW + 0.08, k.rng.randf_range(8.6, 12.6) * (1.0 if i % 3 else -1.0))
		root_of(k, p + Vector3(0, 0.12, 0), k.rng.randf_range(0.12, 0.4), k.rng.randf_range(0.12, 0.35), 0.2, STONE, i)
