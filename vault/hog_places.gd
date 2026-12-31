extends RefCounted
# The county's own places, one to a yard, none of them borrowed: each is drawn in the kit's local frame
# (vault/hog_kit.gd), +Z towards the road it is entered from, `w` by `d` metres about the middle, with
# everything it needs inside that square, so one can be cut out and used elsewhere (dream/cuts.gd).
# `gx` is the line across it that stays open to walk, from the road in to the middle.

const Kit := preload("res://vault/hog_kit.gd")

static func ground(k: Kit, w: float, d: float, style: int, col: Color) -> void:
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, style, col, 0.012)
	k.litter(w, d, int(w * d / 62.0))

static func gate(k: Kit, gx: float, z: float, title: String, wide := 7.0) -> void:
	for s in [-1.0, 1.0]:
		k.tube("metal", Vector3(gx + s * wide * 0.5, 0, z), Vector3(gx + s * wide * 0.5, 5.4, z), 0.13, Kit.RUST, true, 8)
		k.skull(Vector3(gx + s * wide * 0.5, 5.35, z), 1.2)
		k.candle(Vector3(gx + s * (wide * 0.5 + 0.4), 0, z + 0.3))
	k.tube("metal", Vector3(gx - wide * 0.5, 5.2, z), Vector3(gx + wide * 0.5, 5.2, z), 0.09, Kit.RUST)
	k.board(title, Vector3(gx, 4.55, z), 0.0, 0.62, Kit.SICK, Color(0.10, 0.07, 0.05), wide - 0.8)
	k.words(title, Vector3(gx, 4.55, z - 0.13), PI, minf(0.62, (wide - 1.6) / (title.length() * 0.6)), Kit.SICK)

static func edges(k: Kit, w: float, d: float, gx: float) -> void:
	var z := d * 0.5 - 0.5
	k.fence(Vector3(-w * 0.5, 0, z), Vector3(gx - 3.6, 0, z), 2.6)
	k.fence(Vector3(gx + 3.6, 0, z), Vector3(w * 0.5, 0, z), 2.6)

# ------------------------------------------------------------------ where the trains took them

# Slaughter Sidings: three roads of cattle wagons, a loading bank with its rail of meat, a water tower.
static func sidings(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.GRAVEL, Color(0.34, 0.30, 0.26))
	gate(k, gx, d * 0.5 - 0.8, "SLAUGHTER SIDINGS")
	edges(k, w, d, gx)
	for row in 3:
		var z := -d * 0.5 + 6.0 + row * 7.5
		k.track(w - 4.0, z)
		var x := -w * 0.5 + 7.0 + row * 3.0
		while x < w * 0.5 - 6.0:
			if absf(x - gx) > 6.5 and k.rng.randf() < 0.8:
				_cattle_car(k, Vector3(x, 0, z), k.rng.randf() < 0.5)
			x += 9.4
	# The bank they were driven off, and the rail they left on.
	for s in [-1.0, 1.0]:
		var a := gx + 4.5 if s > 0 else -w * 0.5 + 3.0
		var b := w * 0.5 - 3.0 if s > 0 else gx - 4.5
		if b - a < 5.0: continue
		k.box("concrete", Vector3((a + b) * 0.5, 0.5, 3.0), Vector3(b - a, 1.0, 6.0), Kit.CONC)
		k.meat_rail(Vector3(a + 0.6, 1.0, 3.6), Vector3(b - 0.6, 1.0, 3.6), 3.8)
		k.box("metal", Vector3((a + b) * 0.5, 5.6, 3.4), Vector3(b - a + 1.0, 0.14, 7.0), Kit.RUST, false, Vector3(0.07, 0, 0))
		k.lit(Vector3((a + b) * 0.5, 5.3, 1.4), Vector3(1.4, 0.07, 0.2), Kit.HELL, 1.1)
		k.light(Vector3((a + b) * 0.5, 5.2, 1.6), Vector3((a + b) * 0.5, 1, 4.0), 12, 4.0, Kit.HELL, 66)
		k.candles(Vector3(a + 2.0, 1.0, 5.2), 0.8, 7)
	var tower := Vector3(-w * 0.5 + 7.0 if gx > -5 else w * 0.5 - 7.0, 0, d * 0.5 - 8.0)
	k.stand(tower + Vector3.UP * 11.0, Vector2(6, 6), 0.0, Kit.RUST)
	k.drum("paint", tower + Vector3.UP * 11.0, 3.6, 3.6, 5.6, Kit.PLANK * 1.4, true, 16)
	k.drum("metal", tower + Vector3.UP * 16.6, 3.9, 0.2, 2.2, Kit.RUST, false, 16)
	k.words("HOBB CO.", tower + Vector3(0, 13.8, 3.66), 0, 1.5, Color(0.7, 0.62, 0.5))
	for i in 5: k.stain(Vector3(gx + k.rng.randf_range(-1, 1), 0, d * 0.4 - i * 6.0), 1.8)

static func _cattle_car(k: Kit, at: Vector3, open: bool) -> void:
	for x in [-2.7, -1.7, 1.7, 2.7]:
		for s in [-0.72, 0.72]:
			k.tube("metal", at + Vector3(x, 0.42, s - 0.06), at + Vector3(x, 0.42, s + 0.06), 0.42, Kit.DARK, false, 12)
	k.box("metal", at + Vector3(0, 0.98, 0), Vector3(8.2, 0.24, 2.6), Kit.DARK)
	for i in 6:
		for s in [-1.0, 1.0]:
			if open and s > 0: k.box("paint", at + Vector3(-2.7, 1.32 + i * 0.42, 1.3), Vector3(2.6, 0.27, 0.07), Kit.PLANK, false)
			if open and s > 0: k.box("paint", at + Vector3(2.7, 1.32 + i * 0.42, 1.3), Vector3(2.6, 0.27, 0.07), Kit.PLANK, false)
			else: k.box("paint", at + Vector3(0, 1.32 + i * 0.42, s * 1.3), Vector3(8.0, 0.27, 0.07), Kit.PLANK * (0.8 + 0.1 * (i % 3)), false)
			k.box("paint", at + Vector3(s * 4.0, 1.32 + i * 0.42, 0), Vector3(0.07, 0.27, 2.6), Kit.PLANK, false)
	for x in [-4.0, -1.35, 1.35, 4.0]:
		for s in [-1.32, 1.32]: k.box("metal", at + Vector3(x, 2.4, s), Vector3(0.14, 2.8, 0.1), Kit.RUST, false)
	k.box("metal", at + Vector3(0, 3.86, 0), Vector3(8.4, 0.14, 2.9), Kit.RUST * 0.8, false)
	k._solid_box(at + Vector3(0, 2.4, 0), Vector3(8.2, 3.0, 2.7))
	if open:
		for i in 2: k.side_of_meat(at + Vector3(-0.6 + i * 1.2, 3.75, 0.9), 1.0, 0.4 * i)
		k.stain(at + Vector3(0, 0, 2.2), 2.2)

# The Bone Furnace: a stack that never quite went out, belts feeding it, and what is left over.
static func furnace(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.SLAB, Color(0.27, 0.24, 0.22))
	gate(k, gx, d * 0.5 - 0.8, "BONE & ASH")
	edges(k, w, d, gx)
	var z := -d * 0.5 + 11.0
	k.mass(-15, 15, z - 7, z + 5, 0, 11, [Kit.PLAIN_BRICK, Kit.BRICK, Kit.BRICK, Kit.BRICK], Color(0.44, 0.28, 0.24))
	k.parapet(-15, 15, z - 7, z + 5, 11, Color(0.4, 0.36, 0.33))
	# The mouth: an arch of iron with teeth, and the fire behind.
	k.lit(Vector3(0, 3.0, z + 5.08), Vector3(7.0, 5.6, 0.06), Color(1.0, 0.16, 0.03), 0.75)
	k.lit(Vector3(0, 1.4, z + 5.14), Vector3(6.2, 2.0, 0.06), Color(1.0, 0.46, 0.10), 1.0)
	for i in 9:
		var x := -3.6 + i * 0.9
		k.box("metal", Vector3(x, 5.4 - absf(i - 4) * 0.25, z + 5.3), Vector3(0.34, 1.5, 0.2), Kit.DARK, false, Vector3(0, 0, 0.12 * (i % 3 - 1)))
		k.box("metal", Vector3(x + 0.4, 0.4, z + 5.3), Vector3(0.34, 0.9, 0.2), Kit.DARK, false)
	for s in [-1.0, 1.0]:
		k.box("metal", Vector3(s * 4.2, 3.2, z + 5.3), Vector3(1.1, 6.4, 0.6), Kit.RUST, false)
		k.lit(Vector3(s * 6.8, 8.0, z + 5.1), Vector3(3.0, 1.7, 0.08), Color(1.0, 0.30, 0.05), 0.95, Vector3(0, 0, -s * 0.32))
		k.drum("concrete", Vector3(s * 9.5, 11, z - 2), 2.3, 1.5, 24.0 + s * 4.0, Kit.CONC * 0.7, true, 14)
		for y in [15.0, 21.0, 27.0]: k.drum("metal", Vector3(s * 9.5, y, z - 2), 2.2 - (y - 11) * 0.03, 2.2 - (y - 11) * 0.03, 0.3, Kit.RUST, false, 14)
		k.lit(Vector3(s * 9.5, 35.1 + s * 4.0, z - 2), Vector3(1.8, 0.3, 1.8), Color(1.0, 0.25, 0.06), 1.1)
	k.box("metal", Vector3(0, 6.7, z + 5.3), Vector3(9.6, 0.9, 0.7), Kit.RUST, false)
	k.light(Vector3(0, 6.0, z + 8), Vector3(0, 0, z + 17), 26, 9.0, Color(1.0, 0.33, 0.10), 74)
	k.conveyor(Vector3(-w * 0.5 + 6, 0.8, 9), Vector3(-13, 9.6, z + 3), Kit.RUST, Kit.BONE)
	k.conveyor(Vector3(w * 0.5 - 6, 0.8, 9), Vector3(13, 9.6, z + 3), Kit.RUST, Kit.BONE)
	for p: Array in [[-w * 0.5 + 7, 14, 5.0], [w * 0.5 - 7, 13, 5.5], [-10, 4, 3.0], [12, 2, 2.6]]:
		if absf(p[0] - gx) > p[2] + 2.0: k.bones(Vector3(p[0], 0, p[1]), p[2], 24)
	k.digger(Vector3(w * 0.5 - 16, 0, 18), 2.3)
	k.lamp(Vector3(-w * 0.5 + 14, 0, d * 0.5 - 6), 1.8, 2.4, true, 7)

# Hobb County Fair: a dead wheel over the town, a merry-go-round of hogs, stalls, one string still lit.
static func fair(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.GRASS, Color.WHITE)
	k.floor_(gx - 4, gx + 4, -d * 0.3, d * 0.5, Kit.GRAVEL, Color(0.5, 0.42, 0.34), 0.02)
	gate(k, gx, d * 0.5 - 0.8, "HOBB COUNTY FAIR", 8.0)
	var hub := Vector3(-w * 0.5 + 18 if gx > -5 else w * 0.5 - 18, 17.5, -d * 0.5 + 11)
	var paint := [Color(0.62, 0.14, 0.10), Color(0.66, 0.58, 0.36), Color(0.20, 0.36, 0.40)]
	for s in [-1.5, 1.5]:
		for i in 16:
			var a := TAU * i / 16.0 + 0.11
			var b := TAU * (i + 1) / 16.0 + 0.11
			var p := hub + Vector3(cos(a), sin(a), 0) * 14.5 + Vector3(0, 0, s)
			if not (i == 5 and s > 0):
				k.tube("metal", p, hub + Vector3(cos(b), sin(b), 0) * 14.5 + Vector3(0, 0, s), 0.13, Kit.STEEL, false, 5)
			k.tube("metal", p, hub + Vector3(0, 0, s), 0.055, Kit.RUST, false, 4)
			if s > 0: k.blob("glow", p, Vector3.ONE * 0.24, Color(1.0, 0.16, 0.06, 1.3 if i % 5 == 1 else 0.0))
		for f in [-1.0, 1.0]: k.tube("metal", hub + Vector3(0, 0, s * 1.5), Vector3(hub.x + f * 7.5, 0, hub.z + s * 2.6), 0.24, Kit.RUST, true, 7)
	k.tube("metal", hub - Vector3(0, 0, 2.6), hub + Vector3(0, 0, 2.6), 0.5, Kit.DARK, false, 12)
	k.skull(hub + Vector3(0, -0.6, 2.7), 3.2)
	for i in 16:
		if i % 7 == 3: continue
		var a := TAU * i / 16.0 + 0.11
		var p := hub + Vector3(cos(a), sin(a), 0) * 14.5
		if p.y < 4.0: continue
		var tip := k.rng.randf_range(-0.25, 0.25)
		k.box("paint", p + Vector3(0, -1.75, 0), Vector3(1.9, 0.9, 1.8), paint[i % 3], false, Vector3(0, 0, tip))
		k.box("paint", p + Vector3(0, -0.2, 0), Vector3(2.2, 0.12, 2.2), paint[(i + 1) % 3], false, Vector3(0, 0, tip))
		for x in [-0.8, 0.8]: k.tube("metal", p + Vector3(x, -1.4, 0), p + Vector3(x, -0.2, 0), 0.03, Kit.STEEL, false, 4)
		if i % 4 == 0: k.blob("gore", p + Vector3(0.2, -1.1, 0), Vector3(0.5, 0.8, 0.5), Kit.HIDE * 0.7)
	# The merry-go-round.
	var ride := Vector3(w * 0.5 - 15 if gx > -5 else 14.0, 0, 6)
	k.drum("paint", ride, 7.6, 7.6, 0.45, Color(0.5, 0.2, 0.15), true, 24)
	k.drum("paint", ride + Vector3.UP * 0.45, 1.5, 1.5, 4.2, Color(0.62, 0.55, 0.40), true, 12)
	k.drum("paint", ride + Vector3.UP * 4.6, 8.0, 0.3, 2.8, Color(0.55, 0.13, 0.10), false, 16)
	k.drum("paint", ride + Vector3.UP * 4.2, 8.05, 8.05, 0.45, Color(0.66, 0.56, 0.32), false, 24)
	for i in 10:
		var a := TAU * i / 10.0
		var p := ride + Vector3(cos(a) * 5.4, 0, sin(a) * 5.4)
		var up := 1.35 + 0.35 * sin(i * 2.0)
		k.tube("metal", p + Vector3.UP * 0.45, p + Vector3.UP * 4.4, 0.045, Color(0.75, 0.6, 0.3), false, 6)
		if i == 4: continue
		hog(k, p + Vector3.UP * up, -a, 0.8, [Color(0.60, 0.42, 0.38), Color(0.55, 0.50, 0.42), Color(0.25, 0.20, 0.20)][i % 3])
		k.blob("glow", ride + Vector3(cos(a) * 8.05, 4.42, sin(a) * 8.05), Vector3.ONE * 0.2, Color(1.0, 0.55, 0.2, 1.2 if i % 3 else 0.0))
	k.light(ride + Vector3(0, 9, 3), ride, 15, 5.0, Kit.HELL, 62)
	var stripes := [Color(0.62, 0.12, 0.09), Color(0.68, 0.62, 0.50)]
	for i in 5:
		var x := -w * 0.5 + 6 + i * (w - 12.0) / 4.0
		if absf(x - gx) < 6.0: continue
		var at := Vector3(x, 0, d * 0.5 - 6.5)
		k.box("paint", at + Vector3(0, 0.55, 0), Vector3(4.4, 1.1, 0.7), Kit.PLANK)
		k.box("paint", at + Vector3(0, 1.4, -2.6), Vector3(4.6, 2.8, 0.1), Kit.PLANK * 0.8)
		for j in 7: k.box("paint", at + Vector3(-1.98 + j * 0.66, 2.85, -0.9), Vector3(0.64, 0.05, 4.0), stripes[j % 2], false, Vector3(0.16, 0, 0))
		k.board(["GUESS ITS WEIGHT", "RING THE SNOUT", "HOT FAT", "THE HOG LADY", "LUCKY TROTTER"][i], at + Vector3(0, 2.5, 1.12), 0, 0.42, Kit.SICK, Color(0.12, 0.07, 0.05), 4.2)
		k.cage(at + Vector3(0, 0, -1.4), Vector3(1.4, 1.2, 1.2), 0, i % 2 == 0)
	for i in 3: k.bulbs(Vector3(gx - 4.0, 5.0, d * 0.5 - 2 - i * 10.0), Vector3(gx + 4.0 , 5.0, d * 0.5 - 8 - i * 10.0), 0.3)
	for i in 4:
		for s in [-4.0, 4.0]: k.tube("paint", Vector3(gx + s, 0, d * 0.5 - 2 - i * 10.0), Vector3(gx + s, 5.0, d * 0.5 - 2 - i * 10.0), 0.07, Kit.PLANK, false, 5)
	k.tree(Vector3(w * 0.5 - 4, 0, -d * 0.5 + 6), 1.8)

# A hog in the round, standing: for rides, idols and shop roofs.
static func hog(k: Kit, at: Vector3, yaw: float, size: float, col: Color, mat := "paint") -> void:
	var keep := k.frame
	k.frame = k.frame * Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * size), at)
	k.blob(mat, Vector3(0, 0, 0), Vector3(1.0, 1.05, 1.9), col)
	k.blob(mat, Vector3(0, 0.22, 0.95), Vector3(0.72, 0.72, 0.8), col)
	k.tube(mat, Vector3(0, 0.12, 1.2), Vector3(0, 0.04, 1.58), 0.17, col * 0.85, false, 9)
	for s in [-1.0, 1.0]:
		for z in [-0.55, 0.55]: k.tube(mat, Vector3(s * 0.3, -0.25, z), Vector3(s * 0.34, -0.95, z + 0.12), 0.1, col * 0.8, false, 6)
		k.tube(mat, Vector3(s * 0.24, 0.46, 0.8), Vector3(s * 0.42, 0.74, 0.86), 0.09, col * 0.8, false, 4)
		k.tube("paint", Vector3(s * 0.14, 0.02, 1.42), Vector3(s * 0.3, 0.26, 1.52), 0.035, Kit.BONE * 1.3, false, 5)
		k.blob("glow", Vector3(s * 0.22, 0.36, 1.2), Vector3.ONE * 0.09, Color(1.0, 0.1, 0.03, 1.2))
	k.frame = keep

static func graveyard(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.GRASS, Color.WHITE)
	k.floor_(gx - 2, gx + 2, -d * 0.5 + 10, d * 0.5, Kit.GRAVEL, Color(0.44, 0.40, 0.34), 0.02)
	gate(k, gx, d * 0.5 - 0.8, "POTTER'S ACRE", 5.0)
	for s in [-1.0, 1.0]:
		var a := gx + 3 if s > 0 else -w * 0.5
		var b := w * 0.5 if s > 0 else gx - 3
		for i in int((b - a) / 0.42): k.box("metal", Vector3(a + i * 0.42, 1.0, d * 0.5 - 0.6), Vector3(0.05, 2.0 + 0.18 * (i % 2), 0.05), Kit.DARK, false)
		k.box("metal", Vector3((a + b) * 0.5, 1.7, d * 0.5 - 0.6), Vector3(b - a, 0.07, 0.07), Kit.DARK, false)
		k._solid_box(Vector3((a + b) * 0.5, 1.0, d * 0.5 - 0.6), Vector3(b - a, 2.0, 0.1))
	for i in int(w / 4.2):
		for j in int((d - 20.0) / 5.4):
			var p := Vector3(-w * 0.5 + 3 + i * 4.2 + k.rng.randf_range(-0.5, 0.5), 0, d * 0.5 - 6 - j * 5.4 + k.rng.randf_range(-0.6, 0.6))
			if absf(p.x - gx) < 3.4 or k.rng.randf() < 0.18: continue
			k.grave(p, k.rng.randf_range(-0.15, 0.15), k.rng.randf() < 0.4)
			if k.rng.randf() < 0.14: k.candles(p + Vector3(0.6, 0, 0.6), 0.4, 4)
	# The Hobb vault, its doors off.
	var z := -d * 0.5 + 6.5
	k.hall(gx - 6, gx + 6, z - 4.5, z + 3.5, 5.0, [["s", gx, 1.5, 3.4]], Kit.PLAIN, Color(0.52, 0.50, 0.46), Kit.PLAIN, Color(0.36, 0.34, 0.32))
	for x in [-4.8, -2.4, 2.4, 4.8]: k.drum("concrete", Vector3(gx + x, 0, z + 4.6), 0.42, 0.34, 5.0, Kit.CONC, true, 12)
	k.box("concrete", Vector3(gx, 5.5, z + 4.2), Vector3(12.8, 1.0, 2.2), Kit.CONC, false)
	k.words("HOBB", Vector3(gx, 5.5, z + 5.32), 0, 0.8, Color(0.5, 0.45, 0.36))
	for x in [-3.4, 3.4]:
		k.box("concrete", Vector3(gx + x, 0.5, z - 0.6), Vector3(1.5, 1.0, 3.2), Kit.CONC)
		k.box("concrete", Vector3(gx + x * 1.08, 1.1, z - 0.4), Vector3(1.7, 0.2, 3.4), Kit.CONC * 0.8, false, Vector3(0, 0.2, 0))
	k.candles(Vector3(gx, 0.02, z - 2.8), 1.7, 16)
	k.light(Vector3(gx, 4.4, z), Vector3(gx, 0, z - 1), 8, 3.4, Kit.SICK, 70)
	for i in 6: k.tree(Vector3(k.rng.randf_range(0.3, 0.46) * w * (1 if i % 2 else -1), 0, k.rng.randf_range(-0.42, 0.42) * d), k.rng.randf_range(1.0, 1.7))

# The Boneyard: every car the county left behind, stacked, with the crane that did it.
static func boneyard(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.GRAVEL, Color(0.30, 0.27, 0.24))
	gate(k, gx, d * 0.5 - 0.8, "PARTS / WHOLE")
	edges(k, w, d, gx)
	for lane in 3:
		var z := -d * 0.5 + 8 + lane * 13.0
		var x := -w * 0.5 + 4.0
		while x < w * 0.5 - 3.0:
			if absf(x - gx) > 6.0:
				for level in 1 + k.rng.randi() % 3:
					k.car(Vector3(x, level * 1.02, z + k.rng.randf_range(-0.3, 0.3)), k.rng.randf_range(-0.1, 0.1) + PI * (level % 2), -1, -1, 0.66)
			x += 3.1
	var c := Vector3(w * 0.5 - 13 if gx < 5 else -w * 0.5 + 13, 0, d * 0.5 - 14)
	k.gantry(c, 14, 11, false, Kit.RUST)
	k.tube("metal", c + Vector3(0, 11, 0), c + Vector3(0, 6.6, 0), 0.05, Kit.DARK)
	k.drum("metal", c + Vector3(0, 6.1, 0), 1.3, 1.3, 0.5, Kit.DARK, false, 14)
	k.car(c + Vector3(0, 4.6, 0), 0.7, 1, -1, 0.9)
	for i in 5: k.tyres(Vector3(-w * 0.5 + 2.4 + i * 1.3, 0, d * 0.5 - 4), 3 + i % 3)
	k.trailer(Vector3(gx + 13 if gx < 5 else gx - 13, 0, d * 0.5 - 6), 0.1, Color(0.44, 0.40, 0.32))

# The Pens: mud, rails, troughs, the chute, and a tower to watch them from.
static func pens(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.GRAVEL, Color(0.20, 0.155, 0.11))
	gate(k, gx, d * 0.5 - 0.8, "FEED THEM")
	for s in [-1.0, 1.0]:
		var a := gx + 4.0 if s > 0 else -w * 0.5 + 2.0
		var b := w * 0.5 - 2.0 if s > 0 else gx - 4.0
		var n := maxi(1, int((b - a) / 13.0))
		for i in n:
			for j in 3:
				var x0 := a + i * (b - a) / n
				var x1 := a + (i + 1) * (b - a) / n - 0.6
				var z0 := -d * 0.5 + 3 + j * (d - 10.0) / 3.0
				var z1 := z0 + (d - 10.0) / 3.0 - 1.6
				k.pen(Vector3(x0, 0, z0), Vector3(x1, 0, z0))
				k.pen(Vector3(x0, 0, z1), Vector3(x1, 0, z1))
				k.pen(Vector3(x1 if s < 0 else x0, 0, z0), Vector3(x1 if s < 0 else x0, 0, z0 + (z1 - z0) * 0.6))
				k.box("murk", Vector3((x0 + x1) * 0.5, 0.025, (z0 + z1) * 0.5), Vector3((x1 - x0) * 0.6, 0.01, (z1 - z0) * 0.5), Kit.MUD, false, Vector3(0, 0.3 * j, 0))
				k.trough(Vector3((x0 + x1) * 0.5, 0, z0 + 1.2), minf(6.0, x1 - x0 - 3.0))
				match (i + j * 2) % 4:
					0: k.bones(Vector3((x0 + x1) * 0.5 + 1, 0, z1 - 3), 1.6, 12)
					1: k.blob("gore", Vector3((x0 + x1) * 0.5, 0.5, z1 - 4), Vector3(1.6, 1.1, 2.4), Kit.HIDE * 0.75, Vector3(0, i, 1.3))
					2: k.heap(Vector3((x0 + x1) * 0.5, 0, z1 - 3), 1.9, 0.9, Color(0.36, 0.30, 0.16))
	var t := Vector3(gx + 6.0 if gx < 0 else gx - 6.0, 0, 0)
	k.stand(t + Vector3.UP * 7.0, Vector2(3.4, 3.4), 0.0, Kit.PLANK)
	k.box("paint", t + Vector3(0, 9.6, 0), Vector3(4.2, 0.14, 4.2), Kit.PLANK, false, Vector3(0.08, 0, 0.05))
	for x in [-1.5, 1.5]:
		for z in [-1.5, 1.5]: k.tube("paint", t + Vector3(x, 7, z), t + Vector3(x, 9.6, z), 0.07, Kit.PLANK, false, 5)
	k.lit(t + Vector3(0, 8.9, 1.6), Vector3(0.7, 0.4, 0.3), Kit.SICK, 1.5)
	k.light(t + Vector3(0, 9.0, 2.0), Vector3(gx, 0, d * 0.25), 30, 7.0, Kit.SICK, 30)

# Camp Mercy: where they were told to wait.
static func camp(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.ASPHALT, Color(0.36, 0.36, 0.36))
	edges(k, w, d, gx)
	k.board("QUARANTINE  -  WAIT TO BE CALLED", Vector3(gx, 5.2, d * 0.5 - 0.6), 0, 0.6, Kit.PALE, Color(0.05, 0.07, 0.07), 14)
	for s in [-7.4, 7.4]: k.tube("metal", Vector3(gx + s, 0, d * 0.5 - 0.7), Vector3(gx + s, 5.8, d * 0.5 - 0.7), 0.1, Kit.STEEL, true, 7)
	for s in [-1.0, 1.0]:
		k.sandbags(Vector3(gx + s * 3.4, 0, d * 0.5 - 5), Vector3(gx + s * 8.0, 0, d * 0.5 - 5), 4)
		k.barrier(Vector3(gx + s * 2.6, 0, d * 0.5 - 9), Vector3(gx + s * 2.6, 0, d * 0.5 - 14))
	var canvas := [Color(0.50, 0.52, 0.40), Color(0.60, 0.60, 0.54)]
	var i := 0
	for x in [-w * 0.5 + 7, -w * 0.5 + 15, -w * 0.5 + 23, w * 0.5 - 23, w * 0.5 - 15, w * 0.5 - 7]:
		for z in [-d * 0.5 + 9, -d * 0.5 + 21, -d * 0.5 + 33]:
			if absf(x - gx) < 6.5: continue
			i += 1
			if i % 7 == 3:
				k.stain(Vector3(x, 0, z), 3.0)
				k.brazier(Vector3(x, 0, z))
				continue
			k.tent(Vector3(x, 0, z), 0, 5.6, 8.0, canvas[i % 2])
			k.cot(Vector3(x - 1.8, 0, z - 1.4), 0, i % 3)
			k.cot(Vector3(x + 1.8, 0, z - 1.4), 0, (i + 1) % 3)
			if i % 3 == 0: k.lit(Vector3(x, 2.7, z), Vector3(0.3, 0.2, 0.3), Kit.PALE if i % 2 else Kit.HELL, 1.2)
	for r in 2:
		for j in 11:
			var p := Vector3(-w * 0.5 + 4 + j * 1.5, 0, d * 0.5 - 14 - r * 3.0)
			if absf(p.x - gx) > 4.5: k.body_bag(p, k.rng.randf_range(-0.12, 0.12))
	k.words("COUNTED", Vector3(-w * 0.5 + 9, 0.03, d * 0.5 - 11.6), 0, 0.01, Kit.PALE)
	k.flood(Vector3(-w * 0.5 + 3, 0, d * 0.5 - 6), 2.3)
	k.flood(Vector3(w * 0.5 - 3, 0, -d * 0.5 + 4), -0.8)
	k.light(Vector3(gx, 9, d * 0.3), Vector3(gx, 0, d * 0.1), 18, 5.0, Color(0.70, 0.95, 0.88), 50)
	k.generator(Vector3(w * 0.5 - 6, 0, d * 0.5 - 7), 0.0)
	k.cabin(Vector3(w * 0.5 - 14, 0, d * 0.5 - 7), 0.0, Color(0.55, 0.58, 0.55), "NAMES", false)

# The Cold Store: an open hall you can walk through, four rails of meat under bad green tubes.
static func cold(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.SLAB, Color(0.40, 0.40, 0.42))
	var hx := w * 0.5 - 5.0
	var z0 := -d * 0.5 + 3
	var z1 := d * 0.5 - 14
	k.hall(-hx, hx, z0, z1, 7.0, [["s", gx, 3.6, 4.6], ["n", gx, 2.4, 3.6], ["w", (z0 + z1) * 0.5, 2.4, 3.6], ["e", (z0 + z1) * 0.5, 2.4, 3.6]], Kit.SHED, Color(0.46, 0.50, 0.52), Kit.PLAIN, Color(0.52, 0.58, 0.56))
	k.floor_(-hx, hx, z0, z1, Kit.TILES, Color(0.46, 0.50, 0.47), 0.03)
	var rails := 0
	for x: float in [-hx + 5, -hx + 12, -hx + 19, hx - 19, hx - 12, hx - 5]:
		if absf(x - gx) < 4.2: continue
		rails += 1
		k.meat_rail(Vector3(x, 0, z0 + 3), Vector3(x, 0, (z0 + z1) * 0.5 - 3.4), 4.6, false)
		k.meat_rail(Vector3(x, 0, (z0 + z1) * 0.5 + 3.4), Vector3(x, 0, z1 - 3), 4.6, false)
		for z: float in [z0 + 8, z1 - 8]:
			k.lit(Vector3(x + 2.0, 6.1, z), Vector3(0.16, 0.09, 3.0), Kit.PALE if rails % 3 else Kit.HELL, 1.3 if rails % 4 else 0.0)
		if rails % 2: k.light(Vector3(x + 1.6, 6.0, z1 - 8), Vector3(x + 1.6, 0, z1 - 8), 9, 3.2, Kit.PALE, 72)
	k.light(Vector3(gx, 6.4, z0 + 6), Vector3(gx, 0, z0 + 8), 12, 6.0, Kit.HELL, 60)
	k.board("COLD STORE No. 6", Vector3(gx, 6.0, z1 + 0.2), 0, 1.1, Kit.PALE, Color(0.05, 0.07, 0.07), 22)
	k.candles(Vector3(gx + 3.4, 0, z0 + 2.4), 1.0, 9)
	for i in 6:
		k.crates(Vector3(-hx + 2 + i * 9.0, 0, z1 + 2.0), 4)
		k.stain(Vector3(gx, 0.02, z0 + 5 + i * 6.0), 2.2)
	k.container(Vector3(-w * 0.5 + 9, 0, d * 0.5 - 5), 0.15, Color(0.6, 0.62, 0.62), true)
	k.lamp(Vector3(w * 0.5 - 6, 0, d * 0.5 - 3), 2.0, PI, false, 7.0)

# The Tannery: hides stretched on frames like sails, vats, a drying shed on stilts.
static func tannery(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.SLAB, Color(0.33, 0.28, 0.23))
	gate(k, gx, d * 0.5 - 0.8, "HIDES BOUGHT")
	for row in 3:
		for i in int((w - 6.0) / 5.4):
			var x := -w * 0.5 + 5 + i * 5.4
			var z := d * 0.5 - 8 - row * 6.5
			if absf(x - gx) < 5.0: continue
			var turn := k.rng.randf_range(-0.35, 0.35)
			var keep := k.frame
			k.frame = k.frame * Transform3D(Basis(Vector3.UP, turn), Vector3(x, 0, z))
			for s in [-1.0, 1.0]: k.tube("paint", Vector3(s * 1.7, 0, 0), Vector3(s * 1.5, 3.9, 0), 0.08, Kit.PLANK, true, 6)
			for y in [0.5, 3.7]: k.tube("paint", Vector3(-1.7, y, 0), Vector3(1.7, y, 0), 0.07, Kit.PLANK, false, 6)
			var tone := Kit.HIDE.lerp(Color(0.42, 0.33, 0.20), k.rng.randf())
			k.blob("gore", Vector3(0, 2.1, 0), Vector3(2.1, 2.5, 0.07), tone)
			for c: Array in [[-1, 1], [1, 1], [-1, -1], [1, -1]]:
				k.blob("gore", Vector3(c[0] * 0.85, 2.1 + c[1] * 1.05, 0), Vector3(0.7, 0.9, 0.06), tone, Vector3(0, 0, -c[0] * c[1] * 0.6))
				k.tube("paint", Vector3(c[0] * 1.0, 2.1 + c[1] * 1.35, 0), Vector3(c[0] * 1.6, 2.1 + c[1] * 1.6, 0), 0.015, Kit.BONE, false, 3)
			k.frame = keep
	for i in int((w - 8.0) / 6.0):
		var p := Vector3(-w * 0.5 + 6 + i * 6.0, 0, -d * 0.5 + 12)
		if absf(p.x - gx) < 4.4: continue
		k.drum("paint", p, 2.2, 2.2, 1.1, Kit.PLANK * 0.9, true, 16)
		for y in [0.2, 0.9]: k.drum("metal", p + Vector3.UP * y, 2.24, 2.24, 0.07, Kit.RUST, false, 16)
		k.drum("murk", p + Vector3.UP * 1.1, 2.0, 2.0, 0.02, Color.BLACK, false, 16)
		k.blob("gore", p + Vector3(0.5, 1.12, 0.3), Vector3(0.8, 0.3, 1.1), Kit.HIDE * 0.7, Vector3(0, i, 0))
	k.mass(-w * 0.5 + 4, w * 0.5 - 4, -d * 0.5 + 1.5, -d * 0.5 + 8, 0, 6.0, Kit.SHED, Color(0.44, 0.34, 0.27))
	k.lit(Vector3(gx, 4.8, -d * 0.5 + 8.2), Vector3(3.0, 0.1, 0.1), Kit.HELL, 1.2)
	k.light(Vector3(gx, 6.5, -d * 0.5 + 11), Vector3(gx, 0, -d * 0.5 + 15), 14, 5.0, Kit.HELL, 60)

# The Shrine of the First Hog: a head as big as a house on a hill of scrap, and rows to kneel in.
static func shrine(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.PAVING, Color(0.38, 0.33, 0.30))
	gate(k, gx, d * 0.5 - 0.8, "KNEEL", 6.0)
	var z := -d * 0.5 + 12.0
	k.heap(Vector3(gx, 0, z - 2), 11.0, 4.6, Color(0.20, 0.16, 0.13), 1.25)
	k.skull(Vector3(gx, 3.0, z - 2.6), 13.0)
	for s in [-1.0, 1.0]:
		k.lit(Vector3(gx + s * 1.95, 7.7, z + 0.1), Vector3(0.8, 0.6, 0.4), Kit.HELL, 1.5)
		var last := Vector3(gx + s * 3.0, 9.0, z - 4)       # horns of welded pipe
		for i in 7:
			var a := i * 0.33
			var next := last + Vector3(s * cos(a) * 2.0, sin(a) * 2.0 + 0.5, 0.25)
			k.tube("metal", last, next, 0.62 - i * 0.075, Kit.RUST, false, 8)
			last = next
		for i in 5:
			var p := Vector3(gx + s * (6.0 + i * 2.2), 0, z + 6 + i * 3.2)
			if absf(p.x) > w * 0.5 - 1: continue
			k.tube("paint", p, p + Vector3(0, 3.4 + 0.5 * (i % 2), 0), 0.08, Kit.PLANK, true, 6)
			k.skull(p + Vector3.UP * (3.3 + 0.5 * (i % 2)), 1.3, -s * 0.5)
			k.candles(p + Vector3(0.3, 0, 0.4), 0.7, 6)
		for r in 5:
			k.box("paint", Vector3(gx + s * 5.2, 0.42, z + 12 + r * 2.7), Vector3(5.6, 0.1, 0.5), Kit.PLANK)
			for e in [-2.4, 2.4]: k.box("paint", Vector3(gx + s * 5.2 + e, 0.2, z + 12 + r * 2.7), Vector3(0.12, 0.4, 0.46), Kit.PLANK, false)
	k.candles(Vector3(gx, 0.02, z + 7.4), 4.6, 60)
	k.box("gore", Vector3(gx, 0.035, z + 15), Vector3(2.4, 0.01, 17), Kit.BLOOD, false)
	k.light(Vector3(gx, 4.5, z + 10), Vector3(gx, 7.5, z - 1), 22, 8.0, Kit.HELL, 56)
	k.light(Vector3(gx, 9, z + 6), Vector3(gx, 0, z + 9), 14, 5.0, Kit.SICK, 64)
	for i in 4: k.wire(Vector3(gx, 13, z - 2), Vector3((i - 1.5) * w * 0.3, 7.5, d * 0.5 - 3), 1.4)

# The Lot: the last people in the county, behind two buses. The only warm light for a mile.
static func holdouts(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.ASPHALT, Color(0.34, 0.33, 0.33))
	for s in [-1.0, 1.0]:
		var x: float = gx + s * 9.5
		_bus(k, Vector3(x, 0, d * 0.5 - 3.4), 0.05 * s)
		k.sandbags(Vector3(gx + s * 2.8, 0, d * 0.5 - 3), Vector3(gx + s * 4.0, 0, d * 0.5 - 3), 4)
	k.board("STILL HERE", Vector3(gx, 4.6, d * 0.5 - 3.4), 0, 0.8, Color(1.0, 0.72, 0.34), Color(0.16, 0.11, 0.07), 7.0)
	for s in [-3.6, 3.6]: k.tube("paint", Vector3(gx + s, 0, d * 0.5 - 3.5), Vector3(gx + s, 5.0, d * 0.5 - 3.5), 0.1, Kit.PLANK, true, 6)
	var homes := 0
	for x: float in [-w * 0.5 + 6, -w * 0.5 + 17, w * 0.5 - 17, w * 0.5 - 6]:
		for z: float in [-d * 0.5 + 6, -d * 0.5 + 18]:
			if absf(x - gx) < 6.0: continue
			homes += 1
			if homes % 3: k.trailer(Vector3(x, 0, z), 0.12 * (homes % 3 - 1), [Color(0.62, 0.60, 0.50), Color(0.42, 0.54, 0.52), Color(0.60, 0.42, 0.32)][homes % 3])
			else: k.tent(Vector3(x, 0, z), 0.2, 5.0, 6.0)
	k.brazier(Vector3(gx, 0, -2.5))
	for a in 5:
		var p := Vector3(gx + cos(a * 1.25) * 3.0, 0, -2.5 + sin(a * 1.25) * 3.0)
		k.drum("paint", p, 0.24, 0.24, 0.46, Kit.PLANK, false, 9)
	k.light(Vector3(gx, 6.5, -2), Vector3(gx, 0, -2.5), 15, 6.5, Color(1.0, 0.62, 0.28), 68)
	var mast := Vector3(gx, 7.0, -2.5)
	for p: Vector3 in [Vector3(-w * 0.5 + 4, 4.4, d * 0.5 - 5), Vector3(w * 0.5 - 4, 4.4, d * 0.5 - 5), Vector3(-w * 0.5 + 4, 4.4, -d * 0.5 + 3), Vector3(w * 0.5 - 4, 4.4, -d * 0.5 + 3)]:
		k.bulbs(mast, p, 0.45)
		k.tube("paint", Vector3(p.x, 0, p.z), p, 0.07, Kit.PLANK, true, 5)
	k.tube("paint", Vector3(gx + 1.6, 0, -4.4), mast, 0.1, Kit.PLANK, false, 6)
	for i in 4:
		var p := Vector3(-w * 0.5 + 5 + i * 3.4, 0, 6)
		if absf(p.x - gx) < 4: continue
		k.box("paint", p + Vector3.UP * 0.22, Vector3(2.6, 0.44, 5.0), Kit.PLANK)
		for j in 7: k._clump(p + Vector3(k.rng.randf_range(-0.9, 0.9), 0.55, k.rng.randf_range(-2.1, 2.1)), 0.3, Color(0.34, 0.60, 0.26))
	k.drums(Vector3(w * 0.5 - 5, 0, 7), 5)
	k.generator(Vector3(w * 0.5 - 7, 0, 3), 0)

static func _bus(k: Kit, at: Vector3, yaw: float) -> void:
	var keep := k.frame
	k.frame = k.frame * Transform3D(Basis(Vector3.UP, yaw), at)
	var col := Color(0.86, 0.60, 0.16)
	k.box("paint", Vector3(0, 1.1, 0), Vector3(10.6, 1.4, 2.5), col)
	k.box("paint", Vector3(-0.4, 2.35, 0), Vector3(9.8, 1.15, 2.4), Color(0.04, 0.045, 0.05))
	k.box("paint", Vector3(-0.4, 3.0, 0), Vector3(10.0, 0.22, 2.5), col, false)
	for i in 8:
		for s in [-1.0, 1.0]:
			k.box("paint", Vector3(-4.9 + i * 1.3, 2.35, s * 1.22), Vector3(0.16, 1.15, 0.06), col, false)
			if i % 2: k.box("paint", Vector3(-4.3 + i * 1.3, 2.3, s * 1.27), Vector3(1.3, 0.24, 0.05), Kit.PLANK, false, Vector3(0, 0, 0.1 * (i % 3 - 1)))
	for x in [-3.4, 3.4]:
		for s in [-1.15, 1.15]: k._wheel(Vector3(x, 0.45, s), Vector3.BACK, 0.48, 0.3)
	for s in [-1.26, 1.26]:
		k.box("paint", Vector3(0, 1.35, s), Vector3(10.6, 0.1, 0.02), Color(0.05, 0.05, 0.05), false)
		k.words("COUNTY SCHOOLS", Vector3(0, 1.0, s * 1.012), 0 if s > 0 else PI, 0.5, Color(0.08, 0.07, 0.05))
	k.frame = keep

# The Mill: silos, the gallery along their heads, a leg of conveyor, spilt feed.
static func silos(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.GRAVEL, Color(0.34, 0.32, 0.28))
	gate(k, gx, d * 0.5 - 0.8, "ASH MILL")
	edges(k, w, d, gx)
	var z := -d * 0.5 + 9
	for i in 5:
		var x := -28.0 + i * 14.0
		k.drum("concrete", Vector3(x, 0, z), 5.8, 5.8, 25.0, Color(0.56, 0.54, 0.48) * (0.88 + 0.06 * (i % 3)), true, 20)
		for y in [2.0, 9.0, 16.0, 23.0]: k.drum("metal", Vector3(x, y, z), 5.88, 5.88, 0.25, Kit.RUST, false, 20)
		k.drum("metal", Vector3(x, 25, z), 5.9, 1.0, 2.4, Kit.RUST * 0.8, false, 20)
		for y in 20: k.box("metal", Vector3(x + 1.2, 1.0 + y * 1.2, z + 5.9), Vector3(0.6, 0.05, 0.05), Kit.STEEL, false)
		# What was painted there by somebody with a long ladder.
		if i == 1 or i == 3:
			for e in [-1.0, 1.0]:
				k.blob("gore", Vector3(x + e * 1.7, 17.4, z + 5.62), Vector3(1.5, 2.0, 0.4), Kit.BLOOD)
				k.tube("gore", Vector3(x + e * 1.7, 16.8, z + 5.75), Vector3(x + e * 1.75, 12.0, z + 5.8), 0.12, Kit.BLOOD, false, 5)
			k.blob("gore", Vector3(x, 13.6, z + 5.72), Vector3(4.0, 1.4, 0.3), Kit.BLOOD)
	k.box("metal", Vector3(0, 29.2, z), Vector3(68, 2.6, 3.0), Color(0.48, 0.44, 0.40), false)
	for i in 10: k.lit(Vector3(-31 + i * 6.8, 29.3, z + 1.53), Vector3(1.6, 0.8, 0.06), Kit.HELL if i % 4 == 1 else Color(0.02, 0.02, 0.025), 1.0 if i % 4 == 1 else 0.0)
	k.mass(-12, 4, z + 9, z + 18, 0, 8, [Kit.SHED, Kit.SHED, Kit.SHED, Kit.SHED], Color(0.45, 0.36, 0.30))
	k.conveyor(Vector3(w * 0.5 - 8, 0.8, 12), Vector3(22, 24.0, z + 7), Kit.RUST, Color(0.42, 0.36, 0.2))
	k.heap(Vector3(w * 0.5 - 9, 0, 14), 5.0, 2.6, Color(0.44, 0.37, 0.20))
	k.trough(Vector3(-w * 0.5 + 8, 0, 8), 6.0, 0.3)
	k.bones(Vector3(-w * 0.5 + 9, 0, 16), 3.0, 18)
	for i in 3: k.wagon(Vector3(-w * 0.5 + 8 + i * 8.0, 0, d * 0.5 - 7) if absf(-w * 0.5 + 8 + i * 8.0 - gx) > 7 else Vector3(w * 0.5 - 8, 0, d * 0.5 - 7 - i * 4.0), Kit.RUST, Color(0.42, 0.36, 0.2))

# The Starvue: a picture still running for nobody, and everybody who came to see it.
static func drivein(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.ASPHALT, Color(0.30, 0.29, 0.30))
	var z := -d * 0.5 + 2.0
	for x in [-13.0, -4.5, 4.5, 13.0]:
		k.tube("metal", Vector3(x, 0, z), Vector3(x, 15.5, z), 0.24, Kit.RUST, true, 8)
		k.tube("metal", Vector3(x, 0, z - 1.6 ), Vector3(x, 12, z), 0.12, Kit.RUST, false, 6)
	k.box("paint", Vector3(0, 9.6, z + 0.3), Vector3(30, 13, 0.3), Kit.DARK)
	k.lit(Vector3(0, 9.6, z + 0.5), Vector3(28.6, 11.8, 0.06), Color(0.34, 0.50, 0.46), 0.20)
	# On it: an eye, wide open.
	k.lit(Vector3(0, 9.6, z + 0.56), Vector3(15.0, 5.2, 0.04), Color(0.72, 0.80, 0.70), 0.34)
	for s in [-1.0, 1.0]:
		for i in 5: k.lit(Vector3(s * (7.5 + i * 0.9), 9.6, z + 0.56), Vector3(0.92, 4.2 - i * 0.9, 0.04), Color(0.72, 0.80, 0.70), 0.34)
	k.drum("glow", Vector3(0, 9.6, z + 0.5), 0.1, 0.1, 0.02, Color(0, 0, 0, 0), false, 6)
	k.blob("glow", Vector3(0, 9.6, z + 0.62), Vector3(5.0, 5.0, 0.12), Color(0.60, 0.22, 0.05, 0.6))
	k.blob("glow", Vector3(0, 9.6, z + 0.70), Vector3(1.2, 4.2, 0.12), Color(0.0, 0.0, 0.0, 0.0))
	k.light(Vector3(0, 9, z + 3), Vector3(0, 0, z + 22), 40, 5.0, Color(0.62, 0.90, 0.80), 58)
	for r in 3:
		for i in 9:
			var x := -w * 0.5 + 5 + i * (w - 10) / 8.0
			if absf(x - gx) < 4.5: continue
			var p := Vector3(x, 0, z + 17 + r * 9.0)
			if k.rng.randf() < 0.74: k.car(p, PI)
			k.tube("metal", p + Vector3(1.9, 0, 0), p + Vector3(1.9, 1.3, 0), 0.04, Kit.STEEL, false, 5)
			k.box("metal", p + Vector3(1.9, 1.35, 0), Vector3(0.24, 0.3, 0.2), Kit.RUST, false)
	k.board("STARVUE  /  ALL NIGHT", Vector3(gx, 6.4, d * 0.5 - 1.5), 0, 1.0, Kit.HELL, Color(0.10, 0.05, 0.05), 16)
	for s in [-6.0, 6.0]: k.tube("metal", Vector3(gx + s, 0, d * 0.5 - 1.6), Vector3(gx + s, 7.4, d * 0.5 - 1.6), 0.14, Kit.RUST, true, 7)
	k.mass(w * 0.5 - 15, w * 0.5 - 3, d * 0.5 - 9, d * 0.5 - 2, 0, 4.4, Kit.PLAIN, Color(0.50, 0.42, 0.38))
	k.shop(w * 0.5 - 14.6, w * 0.5 - 3.4, d * 0.5 - 2, "POPCORN / GRISTLE", Kit.SICK)

# St Jude's: a nave you can walk up, the pews still full of candles, something else on the altar.
static func church(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.GRASS, Color.WHITE)
	var stone := Color(0.42, 0.40, 0.38)
	var z1 := d * 0.5 - 17
	var z0 := z1 - 40
	k.floor_(gx - 3, gx + 3, z1, d * 0.5, Kit.PAVING, Color(0.42, 0.38, 0.34), 0.02)
	k.hall(gx - 9, gx + 9, z0, z1, 11, [["s", gx, 2.2, 4.8], ["e", z0 + 8, 1.6, 3.0]], Kit.PLAIN, stone, Kit.PLAIN, Color(0.33, 0.31, 0.30))
	k.floor_(gx - 9, gx + 9, z0, z1, Kit.TILES, Color(0.34, 0.30, 0.28), 0.03)
	# Roof slopes, with a hole the rain comes in by.
	for s in [-1.0, 1.0]:
		for i in 10:
			if i == 6 and s > 0: continue
			k.box("paint", Vector3(gx + s * 4.9, 14.4, z0 + 2 + i * 4.0), Vector3(12.4, 0.22, 3.9), Color(0.16, 0.16, 0.18), false, Vector3(0, 0, -s * 0.62))
		for i in 6:
			var z := z0 + 4 + i * 6.4
			k.box("concrete", Vector3(gx + s * 9.8, 4.2, z), Vector3(1.6, 8.4, 0.9), stone * 0.9)
			if i < 5:
				# Tall lights: red glass, seen from both sides.
				for f in [9.06, 8.55]:
					k.lit(Vector3(gx + s * f, 5.6, z + 3.2), Vector3(0.05, 5.0, 1.3), Color(0.85, 0.05, 0.03) if (i + int(s)) % 3 else Color(0.8, 0.42, 0.08), 0.62)
					for y in [4.4, 5.8, 7.2]: k.box("paint", Vector3(gx + s * f, y, z + 3.2), Vector3(0.1, 0.1, 1.4), Kit.DARK, false)
					k.box("paint", Vector3(gx + s * f, 5.6, z + 3.2), Vector3(0.1, 5.1, 0.1), Kit.DARK, false)
			for r in 1:
				if i < 5: 
					k.box("paint", Vector3(gx + s * 5.0, 0.46, z + 4.0), Vector3(6.0, 0.1, 0.55), Kit.PLANK)
					k.box("paint", Vector3(gx + s * 5.0, 0.8, z + 3.7), Vector3(6.0, 0.8, 0.09), Kit.PLANK)
					k.candles(Vector3(gx + s * (3.0 + i % 3 * 1.6), 0.52, z + 4.0), 0.22, 3)
	# Gables.
	for z: float in [z0 + 0.3, z1 - 0.3]:
		for i in 8: k.box("concrete", Vector3(gx, 11.5 + i * 0.85, z), Vector3(17.6 - i * 2.3, 0.86, 0.6), stone, false)
	# The spire, bent.
	var t := Vector3(gx - 12.5, 0, z1 - 5)
	k.mass(t.x - 3.2, t.x + 3.2, t.z - 3.2, t.z + 3.2, 0, 20, Kit.PLAIN, stone)
	for s: Array in [[0, 1, 0.0], [1, 0, PI / 2], [0, -1, PI], [-1, 0, -PI / 2]]:
		k.lit(t + Vector3(s[0] * 3.24, 16.4, s[1] * 3.24), Vector3(1.7, 3.6, 0.06), Kit.HELL, 0.8, Vector3(0, s[2], 0))
	k._round("paint", k.frame * (t + Vector3.UP * 20), k.frame * (t + Vector3(0.7, 32, 0.2)), 4.4, 1.1, k.grim(Color(0.26, 0.26, 0.30)), 4, Color(-1, 0, 0))
	k._round("paint", k.frame * (t + Vector3(0.7, 32, 0.2)), k.frame * (t + Vector3(2.6, 38, 0.6)), 1.1, 0.06, k.grim(Color(0.26, 0.26, 0.30)), 4, Color(-1, 0, 0))
	k.tube("metal", t + Vector3(2.6, 41, 0.6), t + Vector3(2.6, 37.4, 0.6), 0.1, Kit.RUST, false, 5)
	k.tube("metal", t + Vector3(1.6, 38.6, 0.6), t + Vector3(3.6, 38.6, 0.6), 0.1, Kit.RUST, false, 5)
	# The altar.
	k.box("concrete", Vector3(gx, 0.25, z0 + 4.5), Vector3(12, 0.5, 6), stone)
	k.box("concrete", Vector3(gx, 1.05, z0 + 4.2), Vector3(3.4, 1.1, 1.4), stone * 1.2)
	k.skull(Vector3(gx, 1.6, z0 + 4.0), 2.6)
	k.candles(Vector3(gx, 0.5, z0 + 6.2), 2.6, 34)
	for s in [-3.6, 3.6]: k.side_of_meat(Vector3(gx + s, 7.0, z0 + 2.6), 1.7, 0)
	k.box("gore", Vector3(gx, 0.04, (z0 + z1) * 0.5 + 2), Vector3(1.6, 0.01, 27), Kit.BLOOD, false)
	k.light(Vector3(gx, 9.0, z0 + 9), Vector3(gx, 1, z0 + 4), 16, 7.0, Kit.HELL, 60)
	k.light(Vector3(gx, 9.5, z1 - 9), Vector3(gx, 0, z1 - 11), 14, 4.0, Kit.SICK, 66)
	k.words("ST JUDE OF THE LAST CAUSES", Vector3(gx, 6.0, z1 + 0.06), 0, 0.7, Color(0.62, 0.54, 0.40))
	k.light(Vector3(gx, 6, z1 + 5), Vector3(gx, 4, z1), 12, 3.5, Kit.SICK, 60)
	for i in 14:
		var x := (-1.0 if i % 2 else 1.0) * k.rng.randf_range(12.0, w * 0.46)
		var p := Vector3(gx + x, 0, k.rng.randf_range(-0.42, 0.42) * d)
		if absf(p.x) < w * 0.47 and (p.x > gx or p.z < t.z - 6 or p.z > t.z + 6): k.grave(p, 0.1 * (i % 3 - 1), i % 3 == 0)
	for x in [-w * 0.42, w * 0.42]:
		for z in [-d * 0.34, d * 0.38]: k.tree(Vector3(x, 0, z), 1.5)

# Mercy General: the whole ground floor open, wards either side of a corridor, ambulances at the door.
static func hospital(k: Kit, w: float, d: float, gx: float) -> void:
	ground(k, w, d, Kit.ASPHALT, Color(0.34, 0.34, 0.36))
	var paint := Color(0.62, 0.66, 0.62)
	var z1 := d * 0.5 - 20
	var z0 := z1 - 30
	var hx := w * 0.5 - 6
	k.hall(-hx, hx, z0, z1, 4.6, [["s", gx, 2.6, 3.2], ["n", gx, 2.0, 3.0]], Kit.SHOP, paint, Kit.PLAIN, Color(0.50, 0.58, 0.54))
	k.floor_(-hx, hx, z0, z1, Kit.TILES, Color(0.48, 0.54, 0.50), 0.03)
	k.mass(-hx, hx, z0, z1, 4.9, 13.6, Kit.RIBBON, paint, Color(0.3, 0.29, 0.31))
	k.parapet(-hx, hx, z0, z1, 18.5, paint)
	k.mass(-9, 9, z0 + 3, z1 - 6, 18.5, 9.0, Kit.BRICK, paint * 0.9)
	k.roof_gear(-hx, -10, z0, z1, 18.5)
	k.box("paint", Vector3(gx, 23.4, z1 - 5.7), Vector3(7, 7, 0.4), Color(0.05, 0.05, 0.05), false)
	k.lit(Vector3(gx, 23.4, z1 - 5.4), Vector3(1.6, 6.0, 0.2), Kit.HELL, 1.2)
	k.lit(Vector3(gx, 23.4, z1 - 5.4), Vector3(6.0, 1.6, 0.2), Kit.HELL, 1.2)
	k.board("MERCY GENERAL", Vector3(gx, 6.0, z1 + 0.3), 0, 1.4, Kit.PALE, Color(0.05, 0.07, 0.07), 24)
	k.box("concrete", Vector3(gx, 4.9, z1 + 3.4), Vector3(16, 0.4, 7), paint)
	for s in [-7.0, 7.0]: k.drum("concrete", Vector3(gx + s, 0, z1 + 6), 0.3, 0.3, 4.7, paint, true, 10)
	k.lit(Vector3(gx, 4.66, z1 + 3.4), Vector3(6, 0.06, 0.3), Kit.PALE, 1.2)
	k.light(Vector3(gx, 4.6, z1 + 4), Vector3(gx, 0, z1 + 4), 10, 4.0, Kit.PALE, 74)
	# Partitions make rooms of the wards; curtains, cots, drips.
	for s in [-1.0, 1.0]:
		var far := hx if s > 0 else hx
		var rooms := 4
		for i in rooms:
			var a := z0 + 0.4 + i * (z1 - z0 - 0.8) / rooms
			if i > 0: k.box("paint", Vector3(s * (far + 5.0) * 0.5, 2.3, a), Vector3(far - 5.4, 4.5, 0.16), Color(0.50, 0.58, 0.54))
			var mid := a + (z1 - z0) / rooms * 0.5
			for j in 4:
				var x: float = s * (8.5 + j * 5.4)
				if absf(x) > hx - 1.5: continue
				k.cot(Vector3(x, 0.03, a + 1.9), 0, (i * 3 + j) % 4)
				k.tube("metal", Vector3(x + 0.8, 0, a + 1.4), Vector3(x + 0.8, 2.0, a + 1.4), 0.02, Kit.STEEL, false, 4)
				k.blob("gore", Vector3(x + 0.8, 1.9, a + 1.4), Vector3(0.18, 0.3, 0.1), Kit.BLOOD if j % 2 else Color(0.5, 0.55, 0.5))
				if (i + j) % 3 == 0: k.box("paint", Vector3(x + 1.7, 1.5, a + 2.0), Vector3(0.04, 2.4, 2.6), Color(0.42, 0.55, 0.50), false)
			k.lit(Vector3(s * 14, 4.5, mid), Vector3(2.6, 0.06, 0.24), Kit.PALE if (i + int(s)) % 2 else Kit.HELL, 1.2 if i != 1 else 0.0)
			if i % 2 == 0: k.light(Vector3(s * 14, 4.4, mid), Vector3(s * 14, 0, mid), 9, 3.0, Kit.PALE if s > 0 else Kit.HELL, 74)
			k.stain(Vector3(s * 5.0, 0.02, mid), 1.8)
	for i in 5: k.lit(Vector3(gx, 4.5, z0 + 3 + i * 6.0), Vector3(0.24, 0.06, 2.4), Kit.PALE, 1.0 if i % 2 else 0.0)
	k.box("paint", Vector3(gx - 3.6, 0.55, z1 - 4), Vector3(1.0, 1.1, 4.0), paint * 0.8)
	for i in 3:
		k.car(Vector3(gx + 13 + i * 5.0, 0, z1 + 8 + i), 0.3 * i + 1.2, 5)
		k.cot(Vector3(gx - 9 - i * 2.4, 0, z1 + 7), 0.3 * i, 1)
	for i in 8: k.body_bag(Vector3(gx - 24 + i * 1.4, 0, z1 + 13), 0.06 * (i % 3))
	k.sandbags(Vector3(gx + 3.6, 0, d * 0.5 - 5), Vector3(gx + 10, 0, d * 0.5 - 4), 3)
	k.lamp(Vector3(-w * 0.5 + 6, 0, d * 0.5 - 4), 2.0, PI * 0.9, false, 7)

# A square in front of a station: stalls that sold what the trains brought, a clock, a well of candles.
static func square(k: Kit, w: float, d: float, gx: float, title: String) -> void:
	ground(k, w, d, Kit.PAVING, Color(0.44, 0.40, 0.37))
	k.box("concrete", Vector3(gx - 9, 0.3, 0), Vector3(3.4, 0.6, 3.4), Kit.CONC)
	k.tube("metal", Vector3(gx - 9, 0.6, 0), Vector3(gx - 9, 6.0, 0), 0.16, Kit.DARK, true, 8)
	for t in [0.0, PI / 2, PI, -PI / 2]:
		var b := Basis(Vector3.UP, t)
		k.lit(Vector3(gx - 9, 6.8, 0) + b * Vector3(0, 0, 0.72), Vector3(1.25, 1.25, 0.05), Color(0.8, 0.72, 0.5), 0.55, Vector3(0, t, 0))
		k.box("paint", Vector3(gx - 9, 6.95, 0) + b * Vector3(0, 0, 0.77), Vector3(0.07, 0.5, 0.03), Kit.DARK, false, Vector3(0, t, 0))
		k.box("paint", Vector3(gx - 9, 6.75, 0) + b * Vector3(0.13, 0, 0.77), Vector3(0.36, 0.07, 0.03), Kit.DARK, false, Vector3(0, t, 0))
	k.box("metal", Vector3(gx - 9, 6.8, 0), Vector3(1.4, 1.5, 1.4), Kit.DARK, false)
	k.candles(Vector3(gx - 9, 0.6, 0), 1.6, 16)
	var B := preload("res://vault/redline_blocks.gd")
	k.foreign = true
	for i in 6:
		var x := -w * 0.5 + 5 + i * (w - 10) / 5.0
		if absf(x - gx) < 4.4 or absf(x - gx + 9) < 4.0: continue
		var keep := k.frame
		k.frame = k.frame * Transform3D(Basis(Vector3.UP, PI if i % 2 else 0.0), Vector3(x, 0, (-1.0 if i % 2 else 1.0) * 5.0))
		B.stall(k, Vector3.ZERO, "MEAT", Kit.HELL, i)
		k.side_of_meat(Vector3(-1.2, 2.6, 1.0), 0.75)
		k.side_of_meat(Vector3(0.9, 2.6, 1.1), 0.8, 0.5)
		k.frame = keep
	k.foreign = false
	k.board(title, Vector3(gx, 4.7, d * 0.5 - 1.0), 0, 0.8, Kit.SICK, Color(0.10, 0.08, 0.06), 12)
	for s in [-5.4, 5.4]: k.tube("metal", Vector3(gx + s, 0, d * 0.5 - 1.1), Vector3(gx + s, 5.3, d * 0.5 - 1.1), 0.1, Kit.RUST, true, 7)
	k.tree(Vector3(w * 0.5 - 4, 0, -d * 0.3), 1.3)
	k.brazier(Vector3(gx + 7, 0, -2))
