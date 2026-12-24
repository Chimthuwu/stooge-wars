extends RefCounted
# Two places on the Quarry's rim to go and look at: the dragline that opened the pit, parked where it
# was switched off, and the Old Cut, the hamlet of the men who worked this stone by hand before it.
const Kit := preload("res://yard_kit.gd")
const STONE := Color(0.78, 0.70, 0.58)
const MOSS := Color(0.52, 0.52, 0.40)
const GREEN := Color(0.34, 0.44, 0.36)

static func build(root: Node3D) -> Dictionary:
	var k := Kit.new(root, 6161, 0.88)
	var made := {"ramps": [], "pickups": [], "paths": []}
	_dragline(k, made)
	_old_cut(k, made)
	k.commit()
	made.ramps = k.ramps
	return made

static func _gun(k, made: Dictionary, kind: String, at: Vector3) -> void:
	made.pickups.append({"pos": k.frame * (at + Vector3.UP * 0.8), "kind": kind, "fixed": true})

# South rim. The house stands on its tub with the ramp down; inside are the winches and the seat.
static func _dragline(k, made: Dictionary) -> void:
	k.at(33, 0, 129)
	var y := 2.4
	k.drum("metal", Vector3.ZERO, 6.2, 6.0, 1.5, Kit.RUST * 0.8, true, 24)
	k.drum("metal", Vector3(0, 1.5, 0), 4.6, 4.6, 0.5, Kit.DARK, true, 20)
	for s in [-1.0, 1.0]:      # the shoes it walked on
		k.box("metal", Vector3(0.6, 0.6, s * 7.4), Vector3(13, 1.2, 2.1), Kit.RUST * 0.7)
		k.tube("metal", Vector3(-3.2, 3.6, s * 6.3), Vector3(-3.2, 3.6, s * 7.6), 1.5, Kit.DARK, false, 18)
		k.box("metal", Vector3(-1.6, 2.3, s * 7.3), Vector3(0.6, 3.6, 0.5), Kit.STEEL * 0.7, false, Vector3(0, 0, 0.7))
	k.box("metal", Vector3(0, y - 0.2, 0), Vector3(17, 0.4, 12), Kit.STEEL * 0.7)
	# Walls: a way in at the back (+x) and at the front left, by the driver's cab.
	var skin := GREEN
	k.box("plate", Vector3(0, y + 2.5, -5.9), Vector3(17, 5, 0.2), skin)
	k.box("plate", Vector3(0, y + 0.55, 5.9), Vector3(17, 1.1, 0.2), skin)
	k.box("plate", Vector3(0, y + 3.95, 5.9), Vector3(17, 2.1, 0.2), skin)
	for x in [-8.4, -4.2, 0.0, 4.2, 8.4]:
		k.box("plate", Vector3(x, y + 2.0, 5.9), Vector3(0.5, 1.9, 0.2), skin)
	for w in [[8.4, -5.9, -1.6], [8.4, 1.6, 5.9], [-8.4, -5.9, 1.0], [-8.4, 3.6, 5.9]]:
		k.box("plate", Vector3(w[0], y + 2.5, (w[1] + w[2]) * 0.5), Vector3(0.2, 5, w[2] - w[1]), skin)
	k.box("plate", Vector3(8.4, y + 4.1, 0), Vector3(0.2, 1.8, 3.2), skin, false)
	k.box("plate", Vector3(-8.4, y + 4.1, 2.3), Vector3(0.2, 1.8, 2.6), skin, false)
	k.box("metal", Vector3(0, y + 5.15, 0), Vector3(17.6, 0.3, 12.6), Kit.RUST * 0.8)
	for x in [-6.0, -2.0, 2.0, 6.0]:
		k.box("metal", Vector3(x, y + 4.9, 0), Vector3(0.25, 0.3, 11.8), Kit.DARK, false)
		for s in [-1.0, 1.0]:
			k.box("metal", Vector3(x, y + 2.5, s * 6.03), Vector3(0.22, 5, 0.12), Kit.RUST * 0.8, false)
	k.sign_board("OLD  BERTHA", Vector3(0, y + 4.0, 6.05), 0.0, 1.3, Color(0.95, 0.88, 0.70), GREEN * 0.75)
	k.sign_board("OUT OF SERVICE  -  DO NOT START", Vector3(8.56, y + 3.7, 0), PI * 0.5, 0.2, Color(0.95, 0.9, 0.8), Color(0.55, 0.12, 0.08))
	k.ramp("metal", Vector3(14.4, 0, 0), Vector3(8.5, y, 0), 2.6, Kit.STEEL * 0.8)
	for s in [-1.35, 1.35]:
		k.rail(Vector3(14.4, 0, s), Vector3(8.6, y, s))
	# Two winches, their rope going out through the front, and the motor between.
	for q in [[-3.0, -3.4, 1.35], [2.6, -3.4, 1.15]]:
		k.tube("metal", Vector3(q[0], y + 1.6, q[1] - 1.5), Vector3(q[0], y + 1.6, q[1] + 1.5), q[2] * 0.8, Kit.DARK, true, 20)
		for e in [-1.6, 1.6]:
			k.tube("metal", Vector3(q[0], y + 1.6, q[1] + e - 0.08), Vector3(q[0], y + 1.6, q[1] + e + 0.08), q[2] + 0.15, Color(0.55, 0.22, 0.12), false, 22)
		k.box("metal", Vector3(q[0], y + 0.3, q[1]), Vector3(2.0, 0.6, 3.6), Kit.DARK)
		k.tube("paint", Vector3(q[0], y + 2.6, q[1]), Vector3(-8.6, y + 3.6, q[1] + 0.5), 0.05, Kit.DARK)
	k.box("metal", Vector3(5.9, y + 0.9, -4.2), Vector3(2.4, 1.8, 2.2), Color(0.30, 0.36, 0.38))
	for i in 5:
		k.box("metal", Vector3(5.0 + i * 0.45, y + 1.0, -3.06), Vector3(0.1, 1.3, 0.06), Kit.DARK, false)
	k.workbench(Vector3(1.0, y, 5.2), PI)
	k.drums(Vector3(6.4, y, 4.4), 3)
	# The seat, the levers, and a calendar nobody turned.
	k.box("paint", Vector3(-6.6, y + 0.45, 4.6), Vector3(0.7, 0.9, 0.7), Color(0.36, 0.22, 0.14))
	k.box("paint", Vector3(-6.3, y + 1.1, 4.6), Vector3(0.12, 0.8, 0.7), Color(0.36, 0.22, 0.14), false)
	for i in 4:
		k.tube("metal", Vector3(-7.6, y, 4.1 + i * 0.28), Vector3(-7.45, y + 1.15, 4.1 + i * 0.28), 0.03, Kit.STEEL, false, 6)
		k.box("paint", Vector3(-7.45, y + 1.18, 4.1 + i * 0.28), Vector3(0.09, 0.12, 0.09), [Color(0.7, 0.12, 0.08), Color(0.1, 0.1, 0.1)][i % 2], false)
	for x in [-4.0, 4.0]:
		k.box("glow", Vector3(x, y + 4.72, 1.0), Vector3(0.9, 0.08, 0.25), Color(1.0, 0.78, 0.45), false)
		k.light(Vector3(x, y + 4.6, 1.0), Vector3(x, y, 0), 10.0, 6.0, Color(1.0, 0.76, 0.46), 70.0)
	# Boom, mast and the ropes that held them. All of it well over anyone's head past the house.
	var foot := Vector3(-8.0, y + 0.6, 0)
	var tip := Vector3(-52, 27, 2)
	for e in [[-2.0, 0.0], [2.0, 0.0], [0.0, 2.4]]:
		k.tube("metal", foot + Vector3(0, e[1] * 0.4, e[0]), tip + Vector3(0, e[1] * 0.3, e[0] * 0.25), 0.2, Color(0.62, 0.40, 0.16), false, 7)
	for i in 14:
		var a := i / 14.0
		var b := (i + 1) / 14.0
		var side := 1.0 if i % 2 else -1.0
		var pa := foot.lerp(tip, a) + Vector3(0, 0, side * lerpf(2.0, 0.5, a))
		var pb := foot.lerp(tip, b) + Vector3(0, 0, -side * lerpf(2.0, 0.5, b))
		k.tube("metal", pa, pb, 0.08, Color(0.62, 0.40, 0.16), false, 5)
		k.tube("metal", pa, foot.lerp(tip, (a + b) * 0.5) + Vector3(0, lerpf(1.0, 0.7, a), 0), 0.07, Color(0.62, 0.40, 0.16), false, 5)
	var mast := Vector3(-3.0, y + 15.0, 0)
	for s in [-3.6, 3.6]:
		k.tube("metal", Vector3(-6.0, y + 5.2, s), mast, 0.18, Kit.RUST, false, 7)
		k.tube("metal", Vector3(6.0, y + 5.2, s), mast, 0.14, Kit.RUST, false, 7)
	for s in [-0.5, 0.5]:
		k.sling(mast + Vector3(0, 0, s), tip + Vector3(0, 0.5, s), 1.4, 0.05)
	k.tube("paint", tip, Vector3(-46, 4.7, 2), 0.05, Kit.DARK)
	k.sling(Vector3(-8.6, y + 1.0, 0.5), Vector3(-41.6, 2.0, 2), 1.2, 0.05)
	k.box("glow", tip + Vector3(0, 0.6, 0), Vector3(0.35, 0.35, 0.35), Color(1.0, 0.2, 0.1), false)
	# The bucket, down on the ground with its mouth to the house: big enough to stand in.
	for s in [-1.0, 1.0]:
		k.box("metal", Vector3(-46, 1.6, 2 + s * 2.4), Vector3(6.4, 3.2, 0.3), Kit.RUST * 0.9)
		k.tube("metal", Vector3(-43.4, 3.2, 2 + s * 2.4), Vector3(-46, 4.7, 2), 0.09, Kit.DARK, false, 6)
	k.box("metal", Vector3(-49.1, 1.6, 2), Vector3(0.3, 3.2, 4.8), Kit.RUST * 0.8)
	k.box("metal", Vector3(-46, 0.05, 2), Vector3(6.4, 0.1, 4.8), Kit.RUST * 0.6)
	for i in 5:
		k.box("metal", Vector3(-42.4, 0.12, 0 + i), Vector3(1.0, 0.2, 0.34), Kit.STEEL, false, Vector3(0, 0, 0.12))
	k.heap(Vector3(-54, 0, 4), 4.6, 2.2, STONE * 0.9)
	k.person("idle", Vector3(12.0, 0, 5.6), 0.5)
	k.person("photo", Vector3(-39, 0, 7.5), -2.4)
	k.barrier(Vector3(-20, 0, -7), Vector3(-12, 0, -7))
	_gun(k, made, "rail", Vector3(-3.6, y, 1.6))
	_gun(k, made, "saw", Vector3(-46.5, 0.1, 2))
	made.pickups.append({"pos": k.frame * Vector3(5.4, y + 0.8, 2.2), "kind": "health"})
	var f: Transform3D = k.frame
	made.paths.append([f * Vector3(17, 0.2, -10), f * Vector3(17, 0.2, 0), f * Vector3(8.0, y + 0.2, 0), f * Vector3(0, y + 0.2, 0.8), f * Vector3(-3.6, y + 0.2, 1.6)])
	made.paths.append([f * Vector3(-38, 0.2, -4), f * Vector3(-39, 0.2, 2), f * Vector3(-45, 0.3, 2)])

# A dry-stone wall from a to b that has been coming down for a century. `gaps` are [from, to] metres.
static func _wall(k, a: Vector3, b: Vector3, high: float, gaps := []) -> void:
	var run := a.distance_to(b)
	var way := (b - a) / run
	var turn := Vector3(0, atan2(-way.z, way.x), 0)
	var at := 0.0
	var h := high
	while at < run - 0.05:
		var step: float = minf(k.rng.randf_range(0.9, 1.5), run - at)
		h = clampf(h + k.rng.randf_range(-0.8, 0.7), high * 0.45, high * 1.1)
		var lo := 0.0
		var skip := false
		var top := h
		for g: Array in gaps:
			if at + step > g[0] and at < g[1]:
				if at < g[0] - 0.05:
					step = g[0] - at
				else:
					step = g[1] - at
					skip = g.size() < 3
					top = 1.0
		if not skip:
			var mid := a + way * (at + step * 0.5)
			var col: Color = STONE.lerp(MOSS, k.rng.randf_range(0.0, 0.7)) * k.rng.randf_range(0.8, 1.05)
			while lo < top - 0.05:
				var c: float = minf(k.rng.randf_range(0.4, 0.62), top - lo)
				k.box("rock", mid + Vector3(0, lo + c * 0.5, 0), Vector3(step + 0.03, c - 0.03, 0.62 + k.rng.randf_range(-0.07, 0.07)), col * k.rng.randf_range(0.88, 1.08), false, turn)
				lo += c
			k._solid_box(mid + Vector3(0, top * 0.5, 0), Vector3(step, top, 0.62), turn)
		at += step

static func _cottage(k, w: float, d: float, high: float) -> void:
	var x := w * 0.5
	var z := d * 0.5
	_wall(k, Vector3(-x, 0, z), Vector3(x, 0, z), high, [[w * 0.5 - 0.9, w * 0.5 + 0.9]])
	_wall(k, Vector3(x, 0, -z), Vector3(-x, 0, -z), high, [[1.4, 3.2], [w - 3.4, w - 2.0, 1]])
	_wall(k, Vector3(-x, 0, -z), Vector3(-x, 0, z), high * 0.8, [[d * 0.5 - 0.7, d * 0.5 + 0.7, 1]])
	_wall(k, Vector3(x, 0, z), Vector3(x, 0, -z), high)
	# The chimney always outlasts the roof.
	k.box("rock", Vector3(x - 0.75, 1.6, 0), Vector3(1.1, 3.2, 2.2), STONE * 0.8)
	k.box("rock", Vector3(x - 0.55, 4.1, 0), Vector3(1.0, 2.0, 1.2), STONE * 0.86)
	k.box("rock", Vector3(x - 0.55, 5.2, 0), Vector3(1.25, 0.25, 1.45), STONE * 0.7, false)
	k.box("paint", Vector3(x - 1.32, 0.7, 0), Vector3(0.06, 1.1, 1.3), Color(0.05, 0.045, 0.04), false)
	# Rafters, one end on the wall and one in the room.
	for i in 3:
		k.tube("paint", Vector3(-x + 1.2 + i * 1.7, 0.1, -z + 1.2), Vector3(-x + 1.6 + i * 1.7, high * 0.95, z - 0.2), 0.1, Kit.WOOD * 0.6, false, 6)

static func _old_cut(k, made: Dictionary) -> void:
	k.at(106, 0, -134, 0.12)
	_cottage(k, 9.0, 6.5, 2.9)
	k.table(Vector3(-1.0, 0, -1.4), Vector2(1.5, 0.8), 0.3)
	_gun(k, made, "sticky", Vector3(-2.4, 0, 1.2))
	made.paths.append([k.frame * Vector3(0, 0.2, 6.5), k.frame * Vector3(0, 0.2, 1.0)])
	k.at(143, 0, -131, -0.22)
	_cottage(k, 10.5, 7.0, 3.3)
	k.box("paint", Vector3(-3.6, 0.3, -1.8), Vector3(1.0, 0.5, 2.0), Kit.WOOD * 0.7)
	made.pickups.append({"pos": k.frame * Vector3(-1.4, 0.8, 0.6), "kind": "health"})
	made.paths.append([k.frame * Vector3(0, 0.2, 7.0), k.frame * Vector3(0, 0.2, 1.4)])
	k.at(156, 0, -145.5, PI)
	_cottage(k, 8.0, 5.6, 2.5)
	# The hand derrick they lifted with: a mast, a jib, a crab winch, and a block still in the chain.
	k.at(124, 0, -129)
	k.box("rock", Vector3(0, 0.3, 0), Vector3(2.0, 0.6, 2.0), STONE * 0.8)
	k.tube("paint", Vector3(0, 0.5, 0), Vector3(0, 11, 0), 0.24, Kit.WOOD * 0.8, true, 9)
	k.tube("paint", Vector3(0.2, 1.6, 0), Vector3(7.6, 9.0, 1.2), 0.17, Kit.WOOD * 0.85, false, 8)
	k.sling(Vector3(0, 10.9, 0), Vector3(7.6, 9.0, 1.2), 0.3, 0.04)
	for p in [Vector3(-9, 0, -5), Vector3(-7, 0, 7), Vector3(7, 0, -8)]:
		k.tube("paint", Vector3(0, 10.9, 0), p, 0.04, Kit.DARK, false, 5)
		k.box("rock", p + Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 0.9), STONE * 0.75, false)
	k.tube("paint", Vector3(7.6, 9.0, 1.2), Vector3(7.6, 2.6, 1.2), 0.05, Kit.DARK, false, 5)
	k.box("rock", Vector3(7.6, 1.6, 1.2), Vector3(2.2, 1.6, 1.4), STONE * 1.05, true, Vector3(0, 0.4, 0))
	for s in [-0.4, 0.4]:
		k.box("paint", Vector3(-0.9, 0.9, s), Vector3(0.9, 1.0, 0.1), Kit.WOOD * 0.7, false)
	k.tube("metal", Vector3(-0.9, 1.2, -0.7), Vector3(-0.9, 1.2, 0.7), 0.22, Kit.RUST, false, 10)
	_gun(k, made, "glaive", Vector3(4.2, 0, -3.4))
	# A tramway with its wagon off the end, and the stone that names them.
	k.at(118, 0, -141, 0.35)
	k.track(16.0)
	k.box("metal", Vector3(9.4, 0.75, 0.9), Vector3(2.2, 1.0, 1.4), Kit.RUST, true, Vector3(0.5, 0.4, 0.1))
	k.heap(Vector3(11.6, 0, 2.2), 1.8, 0.8, STONE * 0.8)
	k.at(166, 0, -143)
	k.box("rock", Vector3(0, 0.2, 0), Vector3(4.4, 0.4, 2.0), STONE * 0.8)
	k.box("rock", Vector3(0, 1.7, 0), Vector3(3.4, 2.7, 0.5), STONE * 0.95)
	k.box("rock", Vector3(0, 3.15, 0), Vector3(3.9, 0.3, 0.8), STONE * 0.8, false)
	k.sign_board("THE OLD CUT", Vector3(0, 2.65, 0.31), 0.0, 0.3, Color(0.16, 0.13, 0.10), STONE * 0.9)
	k.sign_board("1888  -  1931", Vector3(0, 2.1, 0.31), 0.0, 0.2, Color(0.16, 0.13, 0.10), STONE * 0.9)
	for i in 5:
		k.sign_board(["41 MEN", "2 HORSES", "ONE EYE", "IN THE ROCK", "STILL OPEN"][i], Vector3(0, 1.72 - i * 0.22, 0.31), 0.0, 0.13, Color(0.2, 0.16, 0.12), STONE * 0.9)
	k.person("idle", Vector3(-1.2, 0, 3.0), PI)
	_wall(k, Vector3(-26, 0, 17), Vector3(-12, 0, 18.5), 1.2)
	_wall(k, Vector3(-54, 0, 14), Vector3(-37, 0, 16.5), 1.1)
