extends RefCounted
# What makes Bridgeworks a bridge: a suspension span with its towers, cables, hangers and anchorages, the
# erection gantry over it, and the yard that is building it. The anchorages are rooms, and their roofs
# are the walk up to the bridge. arena_builder.build_bridgeworks calls build() last.

const Yard := preload("res://yard_kit.gd")

const OXIDE := Color(0.62, 0.20, 0.11)
const PALE := Color(0.50, 0.52, 0.50)
const TOWER_Z := 29.3
const TOWER_TOP := 35.0
const ROOF := 6.3

static func build(root: Node3D) -> Array:
	var B = load("res://arena_builder.gd")
	var k := Yard.new(root, 811, 0.95)
	Yard.bounce(root, Vector3(-38, 150, 0), Color(0.72, 0.80, 0.92), 0.55)
	Yard.bounce(root, Vector3(35, -20, 0), Color(0.95, 0.72, 0.50), 0.22)
	for end in [-1.0, 1.0]:
		_tower(k, end)
		_anchorage(k, B, root, end)
	_cables(k)
	_gantry(k)
	for x in [-34.0, 34.0]:
		for z in [-30.0, 30.0]:
			k.stand(Vector3(x, 15, z), Vector2(9, 9), 0.0, PALE)
	_yard(k)
	k.commit()
	return [
		{"entry": Vector3(-28.8, 0, -47), "landing": Vector3(-13, ROOF, -47)},
		{"entry": Vector3(28.8, 0, 47), "landing": Vector3(13, ROOF, 47)},
		{"entry": Vector3(0, ROOF, -43), "landing": Vector3(0, 9, -28)},
		{"entry": Vector3(0, ROOF, 43), "landing": Vector3(0, 9, 28)}]

static func _tower(k, end: float) -> void:
	var z := end * TOWER_Z
	for s in [-1.0, 1.0]:
		k.box("concrete", Vector3(s * 9.0, 0.5, z), Vector3(2.9, 1.0, 3.3), Yard.CONC * 0.75)
		k.box("plate", Vector3(s * 9.0, TOWER_TOP * 0.5, z), Vector3(1.9, TOWER_TOP, 2.4), OXIDE)
		for y in range(3, 35, 4):
			k.box("plate", Vector3(s * 9.0, y, z), Vector3(2.1, 0.22, 2.6), OXIDE * 0.75, false)
		# The saddle the cable rides over, and a red lamp for aircraft.
		k.box("metal", Vector3(s * 9.0, TOWER_TOP + 0.5, z), Vector3(1.3, 1.0, 3.6), Yard.DARK * 1.4, false)
		k.box("glow", Vector3(s * 9.0, TOWER_TOP + 1.6, z), Vector3(0.4, 0.5, 0.4), Color(1.0, 0.12, 0.05), false)
	# Struts across: solid, so the hook takes them.
	for y in [5.4, 19.0, 33.4]:
		k.box("plate", Vector3(0, y, z), Vector3(16.2, 1.5, 1.7), OXIDE)
		for i in 7:
			k.box("plate", Vector3(-7.2 + i * 2.4, y, z), Vector3(0.18, 1.62, 1.86), OXIDE * 0.7, false)
	for face in [-0.7, 0.7]:
		k.tube("plate", Vector3(-8, 19.8, z + face), Vector3(8, 32.6, z + face), 0.24, OXIDE * 0.9)
		k.tube("plate", Vector3(8, 19.8, z + face), Vector3(-8, 32.6, z + face), 0.24, OXIDE * 0.9)
	k.light(Vector3(0, 18, z - end * 1.0), Vector3(0, 7, end * 12.0), 34.0, 6.0, Color(1.0, 0.80, 0.55), 48.0)
	k.sign_board("SPAN %s" % ("NORTH" if end < 0 else "SOUTH"), Vector3(0, 19.0, z - end * 0.98), 0.0 if end < 0 else PI, 0.8, Color(0.95, 0.90, 0.78), OXIDE * 0.5)

static func _cable_y(z: float) -> float:
	return 15.6 + (TOWER_TOP + 0.9 - 15.6) * pow(z / TOWER_Z, 2.0)

static func _cables(k) -> void:
	for s in [-1.0, 1.0]:
		var x: float = s * 9.0
		var last := Vector3(x, _cable_y(-TOWER_Z), -TOWER_Z)
		for i in range(1, 25):
			var z := -TOWER_Z + TOWER_Z * 2.0 * i / 24.0
			var next := Vector3(x, _cable_y(z), z)
			k.tube("metal", last, next, 0.26, Yard.DARK * 1.7, false, 10)
			last = next
		for i in 13:
			var z := -24.0 + i * 4.0
			k.tube("metal", Vector3(x, _cable_y(z), z), Vector3(s * 7.0, 7.6, z), 0.05, Yard.STEEL, false, 5)
			k.box("plate", Vector3(x, _cable_y(z), z), Vector3(0.7, 0.34, 0.5), OXIDE, false)
		for end in [-1.0, 1.0]:
			k.tube("metal", Vector3(x, TOWER_TOP + 0.9, end * TOWER_Z), Vector3(x, ROOF + 0.6, end * 49.0), 0.26, Yard.DARK * 1.7, true, 10)

# A concrete block the cables are tied into, with a room through it. `end` -1 is the north one.
static func _anchorage(k, B, root: Node3D, end: float) -> void:
	k.frame = Transform3D(Basis(Vector3.UP, 0.0 if end > 0 else PI), Vector3.ZERO)   # +z is outwards
	var c: Color = Yard.CONC * 0.72
	k.box("concrete", Vector3(0, ROOF - 0.35, 47), Vector3(26, 0.7, 8), c)
	k.box("concrete", Vector3(0, 2.8, 50.6), Vector3(26, 5.6, 0.8), c)
	for s in [-1.0, 1.0]:
		k.box("concrete", Vector3(s * 7.75, 2.8, 43.4), Vector3(10.5, 5.6, 0.8), c)
	k.box("concrete", Vector3(0, 4.6, 43.4), Vector3(5, 2.0, 0.8), c)
	# The +x end is closed by the ramp; the other has a doorway.
	k.box("concrete", Vector3(12.6, 2.8, 47), Vector3(0.8, 5.6, 6.4), c)
	for z in [44.4, 49.6]:
		k.box("concrete", Vector3(-12.6, 2.8, z), Vector3(0.8, 5.6, 1.4), c)
	k.box("concrete", Vector3(-12.6, 4.5, 47), Vector3(0.8, 2.2, 3.8), c)
	k.ramp("concrete", Vector3(28.8, 0, 47), Vector3(13, ROOF, 47), 4.2, c * 0.95)
	k.ramps.clear()
	for z in [44.9, 49.1]:
		var a := Vector3(28.4, 0.15, z)
		var b := Vector3(13.2, ROOF, z)
		k.tube("metal", a + Vector3.UP * 0.95, b + Vector3.UP * 0.95, 0.045, Yard.YELLOW, false, 6)
		for i in 8:
			var p := a.lerp(b, i / 7.0)
			k.tube("metal", p, p + Vector3.UP * 0.95, 0.035, Yard.YELLOW, false, 5)
	# Strand shoes: where the cables come down and fan into the concrete.
	for s in [-1.0, 1.0]:
		k.box("concrete", Vector3(s * 9.0, ROOF + 0.5, 49.2), Vector3(2.6, 1.6, 2.4), c * 0.85)
		for i in 5:
			k.tube("metal", Vector3(s * 9.0, ROOF + 1.5, 47.8), Vector3(s * 9.0 - 0.9 + i * 0.45, ROOF + 0.4, 50.2), 0.08, Yard.DARK * 1.7, false, 6)
	k.rail(Vector3(-13, ROOF, 50.8), Vector3(13, ROOF, 50.8))
	k.rail(Vector3(-12.8, ROOF, 43.4), Vector3(-12.8, ROOF, 50.6))
	for s in [-1.0, 1.0]:
		k.rail(Vector3(s * 2.6, ROOF, 43.2), Vector3(s * 12.8, ROOF, 43.2))
	# Tide marks and board joints down the front.
	for i in 11:
		k.box("concrete", Vector3(-12.5 + i * 2.5, 3.0, 42.98), Vector3(0.07, 5.6, 0.05), c * 0.6, false)
	k.sign_board(["", "SOUTH ANCHORAGE", "NORTH ANCHORAGE"][int(end)], Vector3(0, 4.8, 42.94), PI, 0.55, Color(0.95, 0.85, 0.5), Yard.DARK)
	# Inside: winches one end, stores the other.
	for x in [-6.0, 6.0]:
		k.box("glow", Vector3(x, 5.5, 47), Vector3(2.6, 0.08, 0.3), Color(1.0, 0.85, 0.6), false)
		k.light(Vector3(x, 5.3, 47), Vector3(x, 0, 47), 9.0, 5.0, Color(1.0, 0.80, 0.55), 72.0)
	if end > 0:
		k.box("concrete", Vector3(9.6, 0.25, 48.6), Vector3(4.6, 0.5, 2.6), c * 0.8)
		k.tube("plate", Vector3(8.0, 1.5, 48.6), Vector3(11.2, 1.5, 48.6), 0.95, OXIDE, true, 16)
		for x in [7.8, 11.4]:
			k.tube("metal", Vector3(x - 0.08, 1.5, 48.6), Vector3(x + 0.08, 1.5, 48.6), 1.25, Yard.DARK * 1.4, false, 18)
		for i in 9:
			k.tube("metal", Vector3(8.2 + i * 0.36, 1.5, 48.6), Vector3(8.36 + i * 0.36, 1.5, 48.6), 1.03, Yard.STEEL * (0.8 + 0.1 * (i % 2)), false, 14)
		k.workbench(Vector3(-8.5, 0, 49.7), PI)
		k.drums(Vector3(-10.6, 0, 45.2), 4)
	else:
		for i in 3:
			k.pallet(Vector3(7.0 + i * 1.7, 0, 49.2), i)
		k.box("metal", Vector3(-9.0, 1.05, 49.8), Vector3(5.0, 2.1, 0.7), Color(0.26, 0.36, 0.34))
		for i in 6:
			k.box("metal", Vector3(-11.0 + i * 0.82, 1.2, 49.42), Vector3(0.7, 1.5, 0.05), Color(0.18, 0.26, 0.25), false)
			k.box("glow", Vector3(-11.0 + i * 0.82, 1.75, 49.38), Vector3(0.1, 0.1, 0.03), [Color(0.3, 1.0, 0.4), Color(1.0, 0.5, 0.1)][i % 2], false)
		k.sign_board("STRAND TENSION", Vector3(-9.0, 2.5, 49.9), PI, 0.3)
	k.frame = Transform3D()
	# The approach: from this roof up to the end of the bridge.
	B.add_ramp(root, "Approach", Vector3(0, ROOF, end * 43.0), Vector3(0, 9, end * 28.0), 4.6, B.palette_material("steel"), B.palette_material("hazard"))
	for x in [-2.35, 2.35]:
		var a := Vector3(x, ROOF, end * 42.6)
		var b := Vector3(x, 9, end * 28.4)
		for h in [0.55, 1.05]:
			k.tube("metal", a + Vector3.UP * h, b + Vector3.UP * h, 0.04, Yard.YELLOW, false, 5)
		for i in 8:
			var p := a.lerp(b, i / 7.0)
			k.tube("metal", p, p + Vector3.UP * 1.05, 0.035, Yard.YELLOW, false, 5)
		k.tube("plate", a.lerp(b, 0.12) + Vector3.DOWN * 0.9, b + Vector3.DOWN * 1.3, 0.12, OXIDE, false, 6)
	for z in [38.0, 33.5]:
		for x in [-2.0, 2.0]:
			k.box("plate", Vector3(x, 3.3, end * z), Vector3(0.4, 6.6, 0.4), OXIDE)

# The erection gantry: it straddles the bridge and carries the three highest platforms.
static func _gantry(k) -> void:
	for s in [-1.0, 1.0]:
		for z in [-7.0, 7.0]:
			k.tube("metal", Vector3(s * 31.0, 0, z), Vector3(s * 25.0, 32.0, z * 0.25), 0.42, PALE, true, 10)
			k.box("concrete", Vector3(s * 31.0, 0.3, z), Vector3(1.8, 0.6, 1.8), Yard.CONC * 0.75)
		for t in [0.32, 0.6]:
			var x: float = lerpf(31.0, 25.0, t) * s
			var half: float = lerpf(7.0, 1.75, t)
			k.tube("metal", Vector3(x, 32.0 * t, -half), Vector3(x, 32.0 * t, half), 0.2, PALE, false, 8)
	for z in [-1.6, 1.6]:
		for y in [32.0, 34.4]:
			k.box("metal", Vector3(0, y, z), Vector3(56, 0.5, 0.4), PALE)
		for i in 20:
			var x := -28.0 + i * 2.8
			k.tube("metal", Vector3(x, 32.0 if i % 2 else 34.4, z), Vector3(x + 2.8, 34.4 if i % 2 else 32.0, z), 0.11, PALE * 0.9, false, 5)
	for spec: Array in [[Vector3(0, 28, 0), 3.2], [Vector3(-18, 21, 0), 3.7], [Vector3(18, 21, 0), 3.7]]:
		var at: Vector3 = spec[0]
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				k.tube("metal", at + Vector3(sx * spec[1], -0.3, sz * spec[1]), Vector3(at.x + sx * spec[1] * 0.6, 32.0, sz * 1.6), 0.06, Yard.DARK * 1.6, false, 5)
		for s in [-1.0, 1.0]:
			k.box("plate", at + Vector3(s * spec[1], -0.75, 0), Vector3(0.24, 0.4, spec[1] * 2.0), OXIDE, false)
	k.sign_board("SAFE LOAD 40 T", Vector3(0, 33.2, 1.86), 0.0, 1.1, Color(0.12, 0.12, 0.12), Yard.YELLOW)
	k.sign_board("SAFE LOAD 40 T", Vector3(0, 33.2, -1.86), PI, 1.1, Color(0.12, 0.12, 0.12), Yard.YELLOW)

static func _yard(k) -> void:
	# West: cable reels, and a box girder waiting to be lifted. It can be walked through.
	for i in 3:
		k.reel(Vector3(-47.5, 0, -9.0 - i * 3.4), 1.5, PI * 0.5 + 0.06 * i)
	k.at(-45, 0, 24, PI * 0.5)
	for s in [-1.0, 1.0]:
		k.box("plate", Vector3(0, 2.0, s * 2.2), Vector3(12, 3.4, 0.25), OXIDE)
		for i in 6:
			k.box("plate", Vector3(-5.0 + i * 2.0, 2.0, s * 2.4), Vector3(0.16, 3.3, 0.2), OXIDE * 0.75, false)
	k.box("plate", Vector3(0, 3.75, 0), Vector3(12, 0.25, 5.6), OXIDE)
	k.box("plate", Vector3(0, 0.22, 0), Vector3(12, 0.12, 4.4), OXIDE * 0.7, false)
	k.sign_board("SEGMENT 14", Vector3(-2.5, 2.4, 2.36), 0.0, 0.7, Color(0.95, 0.92, 0.85), OXIDE)
	k.at(0, 0, 0)
	k.pipes(Vector3(-46, 0, -27), 9.0, 4, 0.3, OXIDE)
	for i in 3:
		k.pallet(Vector3(-49.5, 0, 36 + i * 1.8), i + 1)
	# East: the travelling crane with a segment on its hook, and the control cabin.
	k.gantry(Vector3(43, 0, 0), 19.0, 10.5, true, Yard.YELLOW)
	k.cabin(Vector3(47.6, 0, -26), -PI * 0.5, Color(0.42, 0.48, 0.46), "SPAN CONTROL")
	k.forklift(Vector3(45, 0, 17), 0.5)
	k.generator(Vector3(48, 0, 24), PI * 0.5)
	for x in [-42.0, 42.0]:
		k.barrier(Vector3(x, 0, -signf(x) * 42.0), Vector3(x + signf(x) * 9.0, 0, -signf(x) * 42.0))
	k.flood(Vector3(-38, 0, 46), PI * 0.25)
	k.flood(Vector3(38, 0, -46), PI * 1.25)
