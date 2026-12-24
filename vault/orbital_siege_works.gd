extends RefCounted
# What makes Orbital Siege a working station: two pressurised modules to walk through, a docking arm with
# a freighter on the end of it, dishes, cryogenic tanks, plating on the decks and pipes in the trench.
# extend() is the routes and pickups (read by vault_builder), build() the things themselves (called by
# orbital_siege_live as the map loads).

const HULL := Color(0.46, 0.49, 0.53)
const DARK := Color(0.13, 0.15, 0.18)
const FOIL := Color(0.72, 0.50, 0.18)
const ORANGE := Color(0.80, 0.33, 0.10)
const WARM := Color(1.0, 0.82, 0.58)
const COLD := Color(0.55, 0.85, 1.0)

static func extend(s) -> void:
	# Quarters (west), the greenhouse (east), and out along the arm into the freighter's hold.
	var places := {"hwn": Vector3(-66, 0, -41), "hws": Vector3(-66, 0, -7), "hen": Vector3(66, 0, -41), "hes": Vector3(66, 0, -7),
			"arm0": Vector3(-76, 0, 4), "arm1": Vector3(-76, 0, 50), "arm2": Vector3(-92, 0, 50), "hold": Vector3(-105, 0, 50)}
	for id in places:
		s.node(id, places[id])
	s.chain(["nw", "hwn", "hws", "west"])
	s.chain(["ne", "hen", "hes", "east"])
	s.chain(["west", "arm0", "arm1", "arm2", "hold"])
	s.pickups.append_array([
		{"pos": Vector3(-109, 0.8, 50), "kind": "rail", "fixed": true},
		{"pos": Vector3(66, 0.8, -24), "kind": "plasma", "fixed": true},
		{"pos": Vector3(-66, 0.8, -20), "kind": "shotgun", "fixed": true},
		{"pos": Vector3(-9, 8.8, -30), "kind": "laser", "fixed": true},
		{"pos": Vector3(0, 0.8, 34), "kind": "launcher", "fixed": true},
		{"pos": Vector3(-66, 0.8, -28), "kind": "health"},
		{"pos": Vector3(66, 0.8, -16), "kind": "health"},
		{"pos": Vector3(-86, 0.8, 50), "kind": "health"},
		{"pos": Vector3(76, 0.8, 4), "kind": "health"},
		{"pos": Vector3(12, 8.8, -40), "kind": "flak"}])

static func build(root: Node3D) -> void:
	var Yard = load("res://yard_kit.gd")
	var k = Yard.new(root, 1109, 0.95)
	k.mats.plate = Yard._plate("clean")      # nothing rusts up here
	# The planet's own light, on whatever the sun does not reach.
	Yard.bounce(root, Vector3(-28, -160, 0), Color(0.42, 0.60, 0.95), 0.55)
	Yard.bounce(root, Vector3(40, 30, 0), Color(0.70, 0.60, 0.55), 0.20)
	_plating(k)
	_module(k, -66.0, "QUARTERS", true)
	_module(k, 66.0, "GREENHOUSE", false)
	_arm(k)
	_freighter(k)
	_dish(k, Vector3(74, 0, 61), 7.0, Vector3(-0.75, -0.6, 0))
	_dish(k, Vector3(-75, 0, -61), 6.0, Vector3(-0.6, 2.4, 0))
	_dish(k, Vector3(-60, 0, 62), 3.2, Vector3(-0.9, 0.4, 0))
	_tanks(k)
	_trench(k)
	_rim(k)
	k.commit()

# Plates with a gap between them, a few of them newer than the rest; walkways and stands marked out.
static func _plating(k) -> void:
	for side in [-1.0, 1.0]:
		for i in 27:
			for j in 9:
				var x := -78.0 + i * 6.0
				var z: float = side * (13.6 + j * 6.3)
				var shade: float = [0.62, 0.68, 0.72, 0.66, 0.80][k.rng.randi() % 5]
				k.box("plate", Vector3(x, 0.012, z), Vector3(5.9, 0.024, 6.2), HULL * shade, false)
	for s in [-1.0, 1.0]:
		for i in 8:
			for j in 3:
				k.box("plate", Vector3(s * (33.2 + i * 6.3), 0.012, -6.6 + j * 6.6), Vector3(6.2, 0.024, 6.5), HULL * (0.62 + 0.05 * ((i + j) % 3)), false)
	for x in [-46.0, 46.0]:
		for z in [14.0, -14.0]:
			for i in 7:
				k.box("paint", Vector3(x - 6.0 + i * 2.0, 0.03, z), Vector3(1.0, 0.012, 0.5), ORANGE, false, Vector3(0, 0.6, 0))
	for z in [34.0, -56.0]:
		for i in 14:
			k.box("paint", Vector3(-39.0 + i * 6.0, 0.03, z), Vector3(3.0, 0.012, 0.18), Color(0.85, 0.85, 0.80), false)
	for s in [-1.0, 1.0]:
		k.sign_board("LOCK %s" % ("A" if s < 0 else "B"), Vector3(s * 30.0, 1.6, -9.3), 0.0 if s < 0 else PI, 0.5, WARM)

# A pressurised module lying north to south, open at both ends, with a run of windows down each side.
static func _module(k, x: float, title: String, quarters: bool) -> void:
	k.at(x, 0, -24)
	var half := 13.0
	k.box("plate", Vector3(0, 0.03, 0), Vector3(6.4, 0.06, half * 2.0), HULL * 0.55, false)
	k.box("plate", Vector3(0, 4.35, 0), Vector3(5.6, 0.5, half * 2.0), HULL)
	for s in [-1.0, 1.0]:
		# Sill, window band with mullions, head, and the slope that makes it a pressure hull.
		k.box("plate", Vector3(s * 3.45, 0.6, 0), Vector3(0.5, 1.2, half * 2.0), HULL)
		k.box("plate", Vector3(s * 3.45, 3.3, 0), Vector3(0.5, 1.2, half * 2.0), HULL)
		k._solid_box(Vector3(s * 3.45, 2.0, 0), Vector3(0.3, 1.8, half * 2.0))
		k.box("plate", Vector3(s * 3.05, 4.12, 0), Vector3(1.0, 0.4, half * 2.0), HULL * 0.9, true, Vector3(0, 0, -s * 0.7))
		for i in 7:
			var z := -12.0 + i * 4.0
			k.box("plate", Vector3(s * 3.5, 2.0, z), Vector3(0.66, 4.0, 0.7), HULL * 0.75, false)
			k.box("plate", Vector3(s * 2.4, 4.45, z), Vector3(2.8, 0.5, 0.7), HULL * 0.75, false)
		# The collar at each end.
		k.box("plate", Vector3(0, 4.1, s * half), Vector3(8.2, 1.2, 1.2), ORANGE)
		for e in [-1.0, 1.0]:
			k.box("plate", Vector3(e * 3.3, 2.0, s * half), Vector3(1.4, 4.0, 1.2), ORANGE)
			k.box("glow", Vector3(e * 2.56, 2.0, s * half), Vector3(0.05, 2.4, 0.12), COLD, false)
		k.sign_board(title, Vector3(0, 4.12, s * 13.66), 0.0 if s > 0 else PI, 0.62, Color(0.96, 0.94, 0.88), DARK)
		k.tube("metal", Vector3(s * 4.2, 0.5, -11), Vector3(s * 4.2, 0.5, 11), 0.22, FOIL, false, 8)
		k.tube("metal", Vector3(s * 1.4, 4.9, -12), Vector3(s * 1.4, 4.9, 12), 0.2, HULL * 0.7, false, 8)
	for z in [-7.0, 0.0, 7.0]:
		k.box("glow", Vector3(0, 4.06, z), Vector3(0.5, 0.06, 3.4), WARM if quarters else Color(0.95, 0.60, 0.95), false)
		k.light(Vector3(0, 3.95, z), Vector3(0, 0, z), 8.0, 4.0, WARM if quarters else Color(0.95, 0.62, 0.98), 74.0)
	if quarters:
		for i in 4:
			var z := -9.6 + i * 2.6
			for y in [0.5, 1.75]:
				k.box("paint", Vector3(-2.55, y, z), Vector3(1.2, 0.14, 2.2), HULL * 0.6, y < 1.0)
				k.box("paint", Vector3(-2.55, y + 0.13, z), Vector3(1.1, 0.14, 2.0), [Color(0.20, 0.30, 0.42), Color(0.45, 0.22, 0.16)][i % 2], false)
				k.box("paint", Vector3(-2.55, y + 0.25, z - 0.75), Vector3(0.8, 0.12, 0.4), Color(0.8, 0.8, 0.76), false)
			k.box("plate", Vector3(-2.55, 1.2, z + 1.25), Vector3(1.2, 2.4, 0.1), HULL * 0.6)
		k.table(Vector3(-2.2, 0, 7.4), Vector2(1.4, 2.6))
		for z in [6.4, 8.2]:
			k.box("paint", Vector3(-2.2, 0.83, z), Vector3(0.4, 0.03, 0.3), ORANGE, false)
			k.drum("paint", Vector3(-1.8, 0.79, z + 0.3), 0.05, 0.05, 0.12, Color(0.85, 0.85, 0.8), false, 8)
		for i in 7:
			k.box("metal", Vector3(2.75, 1.05, -9.0 + i * 0.95), Vector3(0.8, 2.1, 0.88), Color(0.30, 0.36, 0.40), true)
			k.box("metal", Vector3(2.33, 1.6, -9.0 + i * 0.95), Vector3(0.03, 0.12, 0.5), DARK, false)
		k.box("metal", Vector3(2.7, 0.5, 6.4), Vector3(0.9, 1.0, 3.6), Color(0.30, 0.36, 0.40))
		k.box("glow", Vector3(3.1, 1.5, 6.4), Vector3(0.04, 0.7, 1.5), Color(0.30, 0.75, 0.55), false)
	else:
		for s in [-1.0, 1.0]:
			for i in 5:
				var z := -10.0 + i * 5.0
				k.box("plate", Vector3(s * 2.5, 0.4, z), Vector3(1.3, 0.8, 3.8), HULL * 0.7)
				k.box("paint", Vector3(s * 2.5, 0.82, z), Vector3(1.1, 0.06, 3.6), Color(0.12, 0.08, 0.05), false)
				for j in 16:
					var p := Vector3(s * 2.5 + k.rng.randf_range(-0.45, 0.45), 0.85, z + k.rng.randf_range(-1.6, 1.6))
					var tall: float = k.rng.randf_range(0.4, 1.3)
					k.tube("paint", p, p + Vector3(k.rng.randf_range(-0.1, 0.1), tall, 0), 0.02, Color(0.20, 0.36, 0.12), false, 4)
					for leaf in 3:
						k.box("paint", p + Vector3.UP * tall * (0.45 + leaf * 0.27), Vector3(0.42 - leaf * 0.08, 0.03, 0.16), Color(0.16, 0.42 + 0.06 * (j % 3), 0.14), false, Vector3(0.4, j * 1.1 + leaf * 2.1, 0.3))
	k.at(0, 0, 0)

# Out over nothing: a truss walkway with a rail on one side only.
static func _arm(k) -> void:
	k.box("plate", Vector3(-89.5, -0.25, 50), Vector3(17.4, 0.5, 5.0), HULL * 0.7)
	for z in [47.7, 52.3]:
		k.tube("metal", Vector3(-81, -2.4, z), Vector3(-98, -2.4, z), 0.16, FOIL, false, 8)
		for i in 6:
			var x := -81.0 - i * 2.8
			k.tube("metal", Vector3(x, -0.4, z), Vector3(x - 2.8, -2.4, z), 0.09, FOIL, false, 6)
			k.tube("metal", Vector3(x - 2.8, -2.4, z), Vector3(x - 2.8, -0.4, z), 0.09, FOIL, false, 6)
	k.rail(Vector3(-81, 0, 47.7), Vector3(-97, 0, 47.7), ORANGE)
	for i in 5:
		k.box("glow", Vector3(-82.0 - i * 3.6, 0.02, 52.2), Vector3(1.6, 0.05, 0.12), Color(1.0, 0.35, 0.10), false)
	k.sign_board("DOCK 3   CLIP ON", Vector3(-81.6, 2.5, 53.2), PI * 0.5, 0.5, WARM)
	k.box("metal", Vector3(-81.7, 1.2, 53.2), Vector3(0.14, 2.4, 0.14), DARK, false)

static func _freighter(k) -> void:
	# The hold: a room 16 by 10, its side door on the arm.
	k.at(-106, 0, 50)
	k.box("plate", Vector3(0, -0.4, 0), Vector3(16, 0.8, 10.6), DARK * 2.2)
	k.box("plate", Vector3(0, 5.0, 0), Vector3(16, 0.8, 10.6), HULL * 0.9)
	for s in [-1.0, 1.0]:
		k.box("plate", Vector3(0, 2.3, s * 5.0), Vector3(16, 4.6, 0.6), HULL * 0.9)
		k.box("plate", Vector3(7.7, 2.3, s * 3.6), Vector3(0.6, 4.6, 3.4), ORANGE)
		for i in 5:
			k.box("plate", Vector3(-6.4 + i * 3.2, 2.3, s * 4.62), Vector3(0.3, 4.6, 0.22), HULL * 0.6, false)
			k.box("plate", Vector3(-6.4 + i * 3.2, 2.3, s * 5.4), Vector3(0.5, 5.8, 0.3), HULL * 0.6, false)
	k.box("plate", Vector3(7.7, 4.0, 0), Vector3(0.6, 1.3, 3.8), ORANGE)
	k.box("plate", Vector3(-7.7, 2.3, 0), Vector3(0.6, 4.6, 9.6), HULL * 0.8)
	for z in [-2.4, 2.4]:
		k.box("glow", Vector3(-1, 4.56, z), Vector3(5.0, 0.06, 0.2), WARM, false)
	k.light(Vector3(-1, 4.5, 0), Vector3(-1, 0, 0), 11.0, 5.0, WARM, 76.0)
	# Freight, lashed down along both walls.
	for i in 3:
		for s in [-1.0, 1.0]:
			var x: float = -4.6 + i * 3.6
			k.box("plate", Vector3(x, 0.9, s * 3.6), Vector3(2.4, 1.8, 1.8), [Color(0.52, 0.30, 0.14), Color(0.24, 0.36, 0.44), Color(0.40, 0.42, 0.30)][(i + int(s)) % 3])
			k.box("paint", Vector3(x, 0.9, s * 3.6), Vector3(0.14, 1.84, 1.86), ORANGE, false)
	k.box("plate", Vector3(-4.6, 2.5, 3.6), Vector3(2.0, 1.4, 1.6), Color(0.24, 0.36, 0.44))
	# Outside: the ship it is part of. Cab forward, tanks along the spine, four engines aft.
	k.box("plate", Vector3(0, 6.4, 0), Vector3(12, 2.0, 5.0), HULL * 0.8)
	for s in [-1.0, 1.0]:
		k.tube("plate", Vector3(-9, 2.0, s * 7.6), Vector3(9, 2.0, s * 7.6), 1.9, FOIL, true, 16)
		for x in [-7.0, 0.0, 7.0]:
			k.tube("metal", Vector3(x - 0.2, 2.0, s * 7.6), Vector3(x + 0.2, 2.0, s * 7.6), 2.05, HULL * 0.6, false, 16)
	k.at(-106, 0, 50, PI * 0.5)       # local z runs along the hull, +z aft (east) is the dock: build off to the sides
	k.box("plate", Vector3(0, 9.0, -1.0), Vector3(4.2, 3.2, 5.4), HULL)
	k.box("glow", Vector3(0, 9.5, -3.76), Vector3(3.4, 0.9, 0.06), Color(0.35, 0.55, 0.70), false)
	for s in [-1.0, 1.0]:
		k.box("glow", Vector3(s * 2.13, 9.5, -1.6), Vector3(0.06, 0.8, 2.6), Color(0.35, 0.55, 0.70), false)
		k.drum("metal", Vector3(s * 3.4, -4.6, 3.0), 1.9, 1.0, 3.6, DARK * 1.6, false, 16)
		k.drum("metal", Vector3(s * 3.4, -4.6, -4.0), 1.9, 1.0, 3.6, DARK * 1.6, false, 16)
	k.at(0, 0, 0)
	k.sign_board("LONG HAUL   7", Vector3(-106, 6.4, 52.6), 0.0, 1.1, Color(0.95, 0.92, 0.85), HULL * 0.5)

static func _dish(k, at: Vector3, r: float, aim: Vector3) -> void:
	var high := r * 1.25
	k.box("plate", at + Vector3(0, 0.5, 0), Vector3(r * 0.7, 1.0, r * 0.7), HULL * 0.7)
	k.drum("plate", at + Vector3(0, 1.0, 0), r * 0.18, r * 0.12, high - 1.0, HULL * 0.85, true, 12)
	k.frame = Transform3D(Basis.from_euler(Vector3(aim.x + PI * 0.5, aim.y, 0), EULER_ORDER_YXZ), at + Vector3.UP * high)
	# Rings of a shallow bowl, ribs behind it, the horn on its legs in front.
	for i in 5:
		var a := r * (0.12 + 0.88 * i / 5.0)
		var b := r * (0.12 + 0.88 * (i + 1) / 5.0)
		k.drum("plate", Vector3(0, 0.32 * a * a / r, 0), a, b, maxf(0.05, 0.32 * (b * b - a * a) / r), HULL * (1.15 - 0.06 * (i % 2)), false, 28)
	for i in 8:
		var d := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		k.tube("metal", Vector3.ZERO, d * r + Vector3(0, 0.26 * r, 0), 0.09, DARK * 1.5, false, 5)
	for i in 3:
		var d := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
		k.tube("metal", d * r * 0.75 + Vector3(0, 0.2 * r, 0), Vector3(0, r * 0.85, 0), 0.06, HULL, false, 5)
	k.drum("metal", Vector3(0, r * 0.76, 0), 0.5, 0.25, 0.7, FOIL, false, 10)
	k.frame = Transform3D()

static func _tanks(k) -> void:
	for i in 3:
		var x := 60.0 + i * 7.4
		k.drum("plate", Vector3(x, 0.8, -64.4), 2.9, 2.9, 7.0, [Color(0.74, 0.76, 0.76), FOIL, Color(0.74, 0.76, 0.76)][i], true, 20)
		k.drum("plate", Vector3(x, 7.8, -64.4), 2.9, 1.2, 1.2, HULL * 0.9, false, 20)
		k.drum("metal", Vector3(x, 0, -64.4), 2.2, 2.2, 0.8, DARK * 1.5, true, 12)
		for y in [2.4, 5.6]:
			k.drum("metal", Vector3(x, y, -64.4), 3.0, 3.0, 0.24, HULL * 0.6, false, 20)
		k.sign_board(["O2", "H2", "O2"][i], Vector3(x, 4.2, -61.44), 0.0, 0.9, Color(0.1, 0.12, 0.15), Color(0.8, 0.8, 0.76))
		k.tube("metal", Vector3(x, 0.5, -61.4), Vector3(x, 0.5, -59.0), 0.16, ORANGE, false, 8)
	k.tube("metal", Vector3(57, 0.5, -59.0), Vector3(79, 0.5, -59.0), 0.2, ORANGE, true, 8)

# The trench under the relay carries everything the station runs on.
static func _trench(k) -> void:
	for s in [-1.0, 1.0]:
		for i in 3:
			k.tube("metal", Vector3(-29, -4.9 + i * 1.3, s * 9.5), Vector3(29, -4.9 + i * 1.3, s * 9.5), 0.34, [ORANGE, HULL, FOIL][i], false, 10)
		for i in 9:
			k.box("metal", Vector3(-28.0 + i * 7.0, -3.4, s * 9.6), Vector3(0.4, 4.8, 0.7), DARK * 1.5, false)
		k.box("glow", Vector3(0, -1.0, s * 9.86), Vector3(48, 0.10, 0.06), COLD, false)
	k.light(Vector3(-16, -0.8, 8.8), Vector3(-10, -6, 0), 17.0, 5.0, COLD, 64.0)
	k.light(Vector3(16, -0.8, -8.8), Vector3(10, -6, 0), 17.0, 5.0, COLD, 64.0)

# A coaming with a rail along the outer edge. Gaps are left: the drop is part of the place.
static func _rim(k) -> void:
	for s in [-1.0, 1.0]:
		for i in 6:
			if i % 3 == 2:
				continue
			var x := -66.0 + i * 26.4
			k.box("plate", Vector3(x, 0.35, s * 67.6), Vector3(20, 0.7, 0.8), HULL * 0.7)
			k.rail(Vector3(x - 9.5, 0.7, s * 67.6), Vector3(x + 9.5, 0.7, s * 67.6), ORANGE)
			k.box("glow", Vector3(x, 0.4, s * 68.02), Vector3(18, 0.1, 0.05), COLD, false)
