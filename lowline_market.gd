extends RefCounted
# The night market: two-storey shop units packed back to back, narrow lanes between them, patched
# sheeting and lantern strings overhead. The lanes keep the foot graph's lines clear (x -72, -52, -30
# and z 24).
const Builder := preload("res://arena_builder.gd")
const Works := preload("res://lowline_works.gd")
const Life := preload("res://vice_life.gd")
const Kit := preload("res://lowline_kit.gd")

const SIGNS := {
	"noodle": ["NOODLES", "BROTH + RICE", "DUMPLINGS", "NIGHT WOK"], "grocer": ["GREENGROCER", "DAILY PRODUCE", "DRY GOODS"],
	"eating": ["AUNTIE'S TABLE", "EATING HOUSE", "TEA ROOM"], "repair": ["RADIO DOCTOR", "PHONES FIXED", "APPLIANCES"],
	"cloth": ["TAILOR", "SECOND HAND", "CLOTH BY THE METRE"],
}

# [centre of the front, outward, width, depth, trade]
static func _plan() -> Array:
	var plan: Array = []
	var south := Vector3(0, 0, 1)
	var north := Vector3(0, 0, -1)
	var east := Vector3(1, 0, 0)
	var west := Vector3(-1, 0, 0)
	for row in [[9.0, south, 7.0], [12.0, north, 5.0], [22.0, south, 5.0], [26.0, north, 5.0], [36.0, south, 5.0], [39.0, north, 4.0], [47.0, south, 4.0]]:
		for k in 3:
			plan.append([Vector3(-66.4 + k * 5.17, 0, row[0]), row[1], 5.17, row[2]])
			plan.append([Vector3(-46.9 + k * 4.3, 0, row[0]), row[1], 4.3, row[2]])
	for z in [14.5, 19.5, 28.5, 33.5, 41.0, 45.0]:
		plan.append([Vector3(-74.0, 0, z), east, 4.8 if z < 40.0 else 4.0, 7.6])
	for z in [28.5, 33.5, 38.5, 43.5]:
		plan.append([Vector3(-28.0, 0, z), west, 5.0, 6.0])
	var trades := ["noodle", "grocer", "eating", "repair", "noodle", "cloth", "grocer"]
	for i in plan.size():
		plan[i].append(trades[(i * 3 + i / 6) % trades.size()])
	return plan

static func build(site, kit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1901
	var n := 0
	for u: Array in _plan():
		_unit(site, kit, rng, u[0], u[1], u[2], u[3], u[4], n)
		n += 1
	_overhead(site, rng)
	_side_walls(site, kit, rng)
	_east_row(site)
	# Gates, service clutter in the gap behind the west units, and people about.
	for x in [-72.0, -52.0, -30.0]:
		Works._say(site, "LOWLINE NIGHT MARKET", Vector3(x, 4.3, 47.3), 0.0, 0.34, Color("ffc46b"))
		Works._say(site, "LOWLINE NIGHT MARKET", Vector3(x, 4.3, 1.8), PI, 0.34, Color("ffc46b"))
	for z in [16.0, 30.0, 42.0]:
		kit.prop("trashcan", Vector3(-82.9, 0, z), 0.0)
		kit.prop("cardboardBoxClosed", Vector3(-82.8, 0, z + 1.0), 0.4)
		kit.food("barrel", Vector3(-82.9, 0, z - 1.2), 0.0, 1.3)
	var crowd = site.root.get_node("LowlineCivilians")
	for walk in [[Vector3(-70.8, 0, 6), Vector3(-70.8, 0, 46)], [Vector3(-53, 0, 44), Vector3(-53, 0, 4)], [Vector3(-68, 0, 23), Vector3(-35, 0, 23)],
			[Vector3(-31, 0, 45), Vector3(-31, 0, 12)], [Vector3(-66, 0, 37.5), Vector3(-36, 0, 37.5)], [Vector3(-36, 0, 10.5), Vector3(-66, 0, 10.5)]]:
		crowd.add("walk", Life._look(rng, rng.randf() < 0.5, false), walk[0], 0, {"b": walk[1], "speed": rng.randf_range(0.6, 1.0)})
	for spot in [Vector3(-72, 3.6, 18), Vector3(-72, 3.6, 40), Vector3(-52, 3.6, 8), Vector3(-52, 3.6, 30), Vector3(-30, 3.6, 34), Vector3(-44, 3.6, 24), Vector3(-62, 3.6, 37)]:
		Builder.add_arena_fill(site.root, spot, Color(1.0, 0.62, 0.3), 7.0)

static func _unit(site, kit, rng: RandomNumberGenerator, front: Vector3, out: Vector3, w: float, depth: float, trade: String, n: int) -> void:
	var right := Vector3.UP.cross(out)
	var at := func(u: float, y: float, d: float) -> Vector3:
		return front + right * u + Vector3.UP * y - out * d
	var size := func(u: float, y: float, d: float) -> Vector3:
		return Vector3(absf(right.x) * u + absf(out.x) * d, y, absf(right.z) * u + absf(out.z) * d)
	var yaw := atan2(out.x, out.z)
	var box := func(u: float, y: float, d: float, s: Vector3, mat: StandardMaterial3D, solid: bool) -> void:
		Works._n += 1
		if solid:
			Builder.add_box(site.root, "Unit%d" % Works._n, at.call(u, y, d), size.call(s.x, s.y, s.z), mat)
		else:
			Builder.add_detail(site.root, "UnitTrim%d" % Works._n, at.call(u, y, d), size.call(s.x, s.y, s.z), mat)
	var paints := [Color("7a5138"), Color("46655c"), Color("6c6a66"), Color("7a3f36"), Color("5d696c"), Color("8a7350")]
	var wall := Works._m(paints[n % paints.size()])
	var inner := Works._m(Color("9a907c"))
	var iron := Works._m(Color("3c4245"), 0.6, 0.45)
	var wood := Works._m(Color("654631"))
	var warm := Works._m(Color(1.0, 0.72, 0.4), 0.0, 0.4, 2.0)
	var cloth := Works._m(Works.CLOTH[n % Works.CLOTH.size()])
	var half := w * 0.5
	var back := depth - 0.1
	var tall := 6.0
	# Shell: back and sides, a floor, a ceiling, and the loft or lodging above.
	box.call(0.0, 1.5, back, Vector3(w, 3.0, 0.2), wall, true)
	for s in [-1.0, 1.0]:
		box.call(s * (half - 0.08), 1.5, depth * 0.5, Vector3(0.16, 3.0, depth), wall, true)
	box.call(0.0, 0.008, depth * 0.5, Vector3(w - 0.3, 0.016, depth), Works._m(Color("56605f")), false)
	box.call(0.0, (3.0 + tall) * 0.5, depth * 0.5 + 0.1, Vector3(w, tall - 3.0, depth - 0.2), wall, true)
	box.call(0.0, 2.97, depth * 0.5, Vector3(w - 0.3, 0.05, depth - 0.3), inner, false)
	box.call(0.0, 1.5, back - 0.12, Vector3(w - 0.35, 2.9, 0.04), inner, false)
	kit.wall(at.call(-half, 3.0, 0.0), at.call(half, 3.0, 0.0), 1, rng.randi() % Kit.STYLES.size(), false)
	# Sign band, awning into the lane, a lamp inside and a downpipe.
	box.call(0.0, 2.86, -0.08, Vector3(w - 0.4, 0.46, 0.1), Works._m(Color("1f2426")), false)
	var names: Array = SIGNS[trade]
	Works._say(site, names[n % names.size()], at.call(0.0, 2.86, -0.15), yaw, 0.32, [Color("ffc46b"), Color("f0e6d0"), Color("8fe0d0")][n % 3])
	Works._n += 1
	var awning := Builder.add_detail(site.root, "Awning%d" % Works._n, at.call(0.0, 2.55, -0.55), Vector3(w - 0.3, 0.05, 1.1), cloth)
	awning.basis = Basis(right, Vector3.UP, out) * Basis(Vector3.RIGHT, 0.22)
	box.call(0.0, 2.75, depth * 0.45, Vector3(0.7, 0.07, 0.14), warm, false)
	box.call(half - 0.12, 3.0, -0.08, Vector3(0.09, 6.0, 0.09), iron, false)
	var crowd = site.root.get_node("LowlineCivilians")
	var staffed := n % 3 != 2
	match trade:
		"noodle":
			box.call(-0.45, 0.5, 0.55, Vector3(w - 1.5, 1.0, 0.45), wood, true)
			box.call(-0.45, 1.03, 0.5, Vector3(w - 1.4, 0.07, 0.6), iron, false)
			var u := -half + 0.7
			while u < half - 1.3:
				kit.food("bowl-broth" if rng.randf() < 0.5 else "bowl-soup", at.call(u, 1.06, 0.5), rng.randf() * TAU, 0.45)
				kit.prop("stoolBar", at.call(u, 0.0, -0.05), yaw, 0.75)
				u += 0.85
			for k in 2:
				kit.prop("kitchenStove", at.call(-half + 0.85 + k * 1.0, 0.0, back - 0.65), yaw)
				kit.food("pot-stew" if k else "pan-stew", at.call(-half + 0.85 + k * 1.0, 1.0, back - 0.65), rng.randf() * TAU, 0.7)
			kit.prop("kitchenFridge", at.call(half - 0.75, 0.0, back - 0.55), yaw)
			kit.food("steamer", at.call(half - 1.5, 1.06, 0.55), 0.0, 0.6)
			if staffed:
				crowd.add("work", Life._look(rng, rng.randf() < 0.5, false), at.call(-0.3, 0.0, minf(1.5, depth - 1.8)), yaw)
			if n % 4 == 0:
				crowd.sit(Life._look(rng, n % 8 == 0, false), at.call(-half + 0.7, 0.72, -0.05), yaw + PI, false, 0.72, 0.2)
		"grocer":
			var produce := ["apple", "orange", "cabbage", "pumpkin", "carrot", "watermelon", "pineapple"]
			for tier in 2:
				box.call(0.0, 0.3 + tier * 0.22, 0.45 + tier * 0.55, Vector3(w - 1.3, 0.6 + tier * 0.44, 0.55), wood, true)
				var u := -half + 0.85
				var k := n + tier
				while u < half - 0.85:
					for j in 2:
						kit.food(produce[k % produce.size()], at.call(u - 0.1 + j * 0.2, 0.61 + tier * 0.44, 0.45 + tier * 0.55), rng.randf() * TAU, 0.8)
					u += 0.5
					k += 1
			for k in 3:
				kit.prop("cardboardBoxClosed", at.call(-half + 0.55 + k * 0.6, 0.0, back - 0.4), yaw, 0.7)
			kit.prop("bookcaseOpen", at.call(half - 0.65, 0.0, back - 0.4), yaw)
			kit.food("bag", at.call(half - 0.55, 0.0, 0.2), 0.0, 0.7)
			if staffed:
				crowd.add("idle", Life._look(rng, rng.randf() < 0.5, false), at.call(half - 0.5, 0.0, 1.0), yaw)
		"eating":
			var d := 1.3
			while d < depth - 1.0:
				kit.prop("tableRound", at.call(-half * 0.4, 0.0, d), yaw, 0.55)
				kit.solid(at.call(-half * 0.4, 0.4, d), size.call(0.8, 0.8, 0.8))
				kit.food("plate-dinner", at.call(-half * 0.4, 0.82, d), 0.0, 0.35)
				for s in [-1.0, 1.0]:
					kit.prop("chair", at.call(-half * 0.4 + s * 0.65, 0.0, d), yaw - s * PI * 0.5)
				d += 1.9
			kit.prop("kitchenBar", at.call(half - 0.8, 0.0, back - 0.8), yaw)
			kit.prop("kitchenMicrowave", at.call(half - 0.8, 0.93, back - 0.8), yaw)
			if staffed:
				crowd.sit(Life._look(rng, rng.randf() < 0.5, false), at.call(-half * 0.4 - 0.65, 0.53, 1.3), yaw + PI * 0.5, false, 0.51)
				crowd.add("work", Life._look(rng, true, false), at.call(half - 0.9, 0.0, back - 1.4), yaw)
		"repair":
			box.call(-0.3, 0.45, 0.5, Vector3(w - 1.7, 0.9, 0.5), wood, true)
			var u := -half + 0.8
			var k := n
			while u < half - 1.4:
				kit.prop(["radio", "televisionVintage", "speaker"][k % 3], at.call(u, 0.91, 0.5), yaw, 0.85)
				u += 0.8
				k += 1
			for j in 3:
				box.call(0.0, 0.9 + j * 0.6, back - 0.35, Vector3(w - 0.6, 0.05, 0.4), wood, false)
				var su := -half + 0.7
				while su < half - 0.7:
					if rng.randf() < 0.7:
						kit.prop(["radio", "speaker", "cardboardBoxClosed", "televisionVintage"][rng.randi() % 4], at.call(su, 0.93 + j * 0.6, back - 0.35), yaw, 0.55)
					su += 0.7
			if staffed:
				crowd.add("work", Life._look(rng, false, false), at.call(0.0, 0.0, 1.2), yaw)
		"cloth":
			box.call(0.0, 2.35, 0.3, Vector3(w - 0.6, 0.05, 0.05), iron, false)
			var u := -half + 0.5
			while u < half - 0.5:
				box.call(u, 1.75, 0.3 + rng.randf_range(-0.05, 0.05), Vector3(0.3, rng.randf_range(0.8, 1.15), 0.08), Works._m(Works.CLOTH[rng.randi() % Works.CLOTH.size()]), false)
				u += 0.42 if absf(u) > 0.7 else 1.3
			kit.prop("table", at.call(0.0, 0.0, minf(2.0, depth - 1.6)), yaw)
			kit.solid(at.call(0.0, 0.36, minf(2.0, depth - 1.6)), size.call(1.85, 0.72, 0.98))
			for k in 3:
				kit.prop("cardboardBoxOpen", at.call(-0.8 + k * 0.8, 0.0, back - 0.45), yaw, 0.7)
			if staffed:
				crowd.add("idle", Life._look(rng, true, false), at.call(half - 0.6, 0.0, 1.2), yaw)

# Sheeting over the lanes only, gaps left to the sky, with cables and lanterns under it.
static func _overhead(site, rng: RandomNumberGenerator) -> void:
	var tin := Works._m(Color("5d696c"), 0.55, 0.5)
	var rust := Works._m(Color("7a5138"), 0.4, 0.7)
	var iron := Works._m(Color("3c4245"), 0.6, 0.45)
	var cable := Works._m(Color("101112"))
	var lantern := Works._m(Color(1.0, 0.44, 0.2), 0.0, 0.5, 0.75)
	# [lane x0, x1, z0, z1, runs along z]
	for lane: Array in [[-74.0, -69.0, 2.0, 47.0, true], [-53.5, -49.05, 2.0, 47.0, true], [-36.15, -28.0, 26.0, 47.0, true],
			[-69.0, -53.5, 22.0, 26.0, false], [-49.05, -36.15, 22.0, 26.0, false], [-69.0, -53.5, 36.0, 39.0, false], [-49.05, -36.15, 36.0, 39.0, false],
			[-69.0, -53.5, 9.0, 12.0, false], [-49.05, -36.15, 9.0, 12.0, false]]:
		var along: bool = lane[4]
		var from: float = lane[2] if along else lane[0]
		var to: float = lane[3] if along else lane[1]
		var lo: float = lane[0] if along else lane[2]
		var hi: float = lane[1] if along else lane[3]
		var put := func(a0: float, a1: float, b0: float, b1: float, y: float, h: float, mat: StandardMaterial3D, tilt: float) -> void:
			if along:
				Works._trim(site, b0, b1, y, y + h, a0, a1, mat, Vector3(tilt, 0, 0))
			else:
				Works._trim(site, a0, a1, y, y + h, b0, b1, mat, Vector3(0, 0, tilt))
		var t := from
		while t < to - 0.5:
			var run := minf(rng.randf_range(2.0, 3.6), to - t)
			if rng.randf() < 0.62:
				put.call(t, t + run, lo - 0.2, hi + 0.2, rng.randf_range(6.05, 6.35), 0.07, rust if rng.randf() < 0.4 else tin, rng.randf_range(-0.06, 0.06))
			put.call(t, t + 0.08, lo, hi, 5.9, 0.1, iron, 0.0)
			t += run + 0.1
		t = from + 1.5
		while t < to - 0.5:
			put.call(t, t + 0.012, lo, hi, rng.randf_range(4.4, 5.0), 0.012, cable, 0.0)
			put.call(t + 1.0, t + 1.012, lo, hi, 4.55, 0.012, cable, 0.0)
			for k in 2:
				var across := lerpf(lo, hi, 0.28 + 0.44 * k)
				if rng.randf() < 0.75:
					put.call(t + 0.93, t + 1.11, across - 0.09, across + 0.09, 4.27, 0.26, lantern, 0.0)
					put.call(t + 0.9, t + 1.14, across - 0.12, across + 0.12, 4.53, 0.03, iron, 0.0)
			t += 2.8

# The ends of the unit rows face the north-south lanes: hatches, shutters, posters, meters, pipes and
# signs, none standing more than a hand's width proud so the lanes stay walkable.
static func _side_walls(site, kit, rng: RandomNumberGenerator) -> void:
	var iron := Works._m(Color("3c4245"), 0.6, 0.45)
	var shutter := Works._m(Color("75604a"), 0.3, 0.7)
	var dark := Works._m(Color("141b20"), 0.4, 0.2)
	var warm := Works._m(Color(1.0, 0.72, 0.42), 0.0, 0.4, 0.9)
	var words := ["KEYS CUT", "NO CREDIT", "HOT WATER 2", "LODGINGS UP STAIRS", "ICE", "WE MEND", "MIND THE DRIP", "PAY AT COUNTER"]
	# [wall x, which way it looks]
	for face: Array in [[-68.98, -1.0], [-53.48, 1.0], [-49.05, -1.0], [-36.15, 1.0]]:
		var x: float = face[0]
		var s: float = face[1]
		var put := func(z0: float, z1: float, y0: float, y1: float, proud: float, mat: StandardMaterial3D) -> void:
			Works._trim(site, minf(x, x + s * proud), maxf(x, x + s * proud), y0, y1, z0, z1, mat)
		for span: Array in [[2.0, 9.0], [12.0, 22.0], [26.0, 36.0], [39.0, 47.0]]:
			var z: float = span[0] + 1.4
			while z < float(span[1]) - 1.0:
				match rng.randi() % 4:
					0:
						put.call(z - 0.95, z + 0.95, 0.1, 2.4, 0.05, shutter)
						for k in 7:
							put.call(z - 0.95, z + 0.95, 0.3 + k * 0.3, 0.34 + k * 0.3, 0.09, iron)
					1:
						put.call(z - 0.8, z + 0.8, 1.1, 2.2, 0.04, warm if rng.randf() < 0.5 else dark)
						for k in 5:
							put.call(z - 0.8 + k * 0.4, z - 0.76 + k * 0.4, 1.1, 2.2, 0.09, iron)
						put.call(z - 0.9, z + 0.9, 1.0, 1.1, 0.22, shutter)
						for k in 4:
							kit.food(["soda-bottle", "bottle-ketchup", "soda-can", "bowl-broth"][rng.randi() % 4], Vector3(x + s * 0.12, 1.1, z - 0.6 + k * 0.4), 0.0, 0.4)
					2:
						for k in 4:
							var w := rng.randf_range(0.4, 0.7)
							var y := rng.randf_range(0.9, 1.9)
							put.call(z - 0.9 + k * 0.45, z - 0.9 + k * 0.45 + w, y, y + w * 1.3, 0.012 + k * 0.004, Works._m(Works.CLOTH[rng.randi() % Works.CLOTH.size()]))
					_:
						for k in 3:
							put.call(z - 0.6 + k * 0.45, z - 0.25 + k * 0.45, 1.3, 1.8, 0.14, shutter)
							put.call(z - 0.45 + k * 0.45, z - 0.4 + k * 0.45, 1.8, 3.0, 0.07, iron)
				Works._say(site, words[rng.randi() % words.size()], Vector3(x + s * 0.1, 2.68, z), s * PI * 0.5, 0.24, Color("e8d9a8"))
				z += 2.7
			# A pipe run, a lit window above and washing poles.
			put.call(span[0], span[1], 3.05, 3.17, 0.14, iron)
			var wz: float = span[0] + 2.0
			while wz < float(span[1]) - 1.0:
				put.call(wz - 0.55, wz + 0.55, 3.8, 4.9, 0.05, warm if rng.randf() < 0.45 else dark)
				put.call(wz - 0.62, wz + 0.62, 3.72, 3.8, 0.18, iron)
				put.call(wz - 0.03, wz + 0.03, 3.8, 4.9, 0.07, iron)
				wz += 2.9

# The three-storey shop row that closes the east side, backing the east lane's units.
static func _east_row(site) -> void:
	var wall := Works._m(Color("6c5048"))
	var conc := Works._m(Color("6c6a66"))
	var glass := Works._m(Color("1a2328"), 0.3, 0.2)
	Works._box(site, -22.0, -16.5, 0.0, 9.5, 18.0, 46.0, wall)
	Works._trim(site, -22.2, -16.3, 9.5, 10.1, 17.8, 46.2, conc)
	for k in 4:
		for level in 2:
			Works._trim(site, -16.52, -16.42, 3.6 + level * 2.8, 5.2 + level * 2.8, 20.0 + k * 6.8, 22.4 + k * 6.8, glass)
