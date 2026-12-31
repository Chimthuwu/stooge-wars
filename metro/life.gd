extends RefCounted
# What makes a street lived in. Every piece is made at the kit's frame, standing at 0 with +Z towards
# whoever looks at it. pavement(), walls(), plaza() and over() decide where, and only where there is room.
const Kit := preload("res://metro/street_kit.gd")
const Places := preload("res://metro/places.gd")
const Lines := preload("res://metro/lines.gd")
const GOLD := Color(1.0, 0.80, 0.46)
const RED := Color(0.62, 0.07, 0.06)
const INKS := [Color(0.72, 0.20, 0.14), Color(0.10, 0.36, 0.44), Color(0.82, 0.56, 0.14), Color(0.42, 0.18, 0.44), Color(0.16, 0.40, 0.24), Color(0.80, 0.42, 0.46), Color(0.08, 0.14, 0.30)]
const PALE := Color(0.84, 0.80, 0.72)
const ART := ["piece_chimi", "piece_dixon", "piece_doz", "piece_gleegack", "piece_gooch", "piece_greedo", "piece_hellman", "piece_peta", "piece_slooma"]
const ADS := [["FIZZ", "COLD SINCE FOREVER"], ["MOTH & SON", "REMOVALS"], ["BLUE KETTLE", "TEA BY THE POT"], ["ORBIT RADIO", "ALWAYS ON"], ["CRUST", "BREAD, MOSTLY"], ["GEARBOX", "TYRES  BRAKES  LUCK"], ["SLEEP WELL", "BEDS & BEDDING"], ["PICKLE ROW", "TRY THE GREEN ONES"], ["DIXON'S", "GOOD HATS"], ["THE BIG WHEEL", "END OF THE PIER"]]
const CARTS := ["HOT DOGS", "NOODLES", "ICES", "TACOS", "WAFFLES", "CHESTNUTS", "DUMPLINGS", "COFFEE"]
const TITLES := ["NEWS", "LATE EXTRA", "PAPERS", "STAR"]

# ------------------------------------------------------------------ along the kerb (under 1.4 m wide)

static func phone_box(k: Kit) -> void:
	k.box("paint", Vector3(0, 0.1, 0), Vector3(0.95, 0.2, 0.95), RED * 0.7, false)
	for x in [-0.42, 0.42]:
		for z in [-0.42, 0.42]: k.box("paint", Vector3(x, 1.25, z), Vector3(0.09, 2.3, 0.09), RED, false)
	for i in 5:
		for z in [-0.42, 0.42]: k.box("paint", Vector3(0, 0.45 + i * 0.4, z), Vector3(0.8, 0.035, 0.03), RED, false)
	k.box("glass", Vector3(0, 1.25, 0), Vector3(0.84, 2.1, 0.84), Color(0.6, 0.72, 0.74), false)
	k.box("paint", Vector3(0, 2.5, 0), Vector3(1.0, 0.26, 1.0), RED)
	k.lit(Vector3(0, 2.5, 0.51), Vector3(0.7, 0.14, 0.02), Color(1.0, 0.94, 0.8), 0.9)
	k.box("paint", Vector3(0, 1.4, -0.32), Vector3(0.4, 0.6, 0.12), Kit.DARK, false)
	k._solid_box(Vector3(0, 1.2, 0), Vector3(0.95, 2.4, 0.95))

static func post_box(k: Kit) -> void:
	k.drum("paint", Vector3.ZERO, 0.34, 0.30, 0.12, Kit.DARK, false, 12)
	k.drum("paint", Vector3(0, 0.12, 0), 0.28, 0.28, 1.2, RED, true, 14)
	k.drum("paint", Vector3(0, 1.32, 0), 0.34, 0.12, 0.2, RED * 0.9, false, 14)
	k.box("paint", Vector3(0, 1.12, 0.27), Vector3(0.3, 0.05, 0.05), Kit.DARK, false)
	k.box("paint", Vector3(0, 0.8, 0.275), Vector3(0.2, 0.28, 0.02), PALE, false)

static func news_boxes(k: Kit) -> void:
	for i in 3:
		var x := -0.55 + i * 0.55
		var col: Color = INKS[k.rng.randi() % 7]
		k.box("metal", Vector3(x, 0.25, 0), Vector3(0.1, 0.5, 0.1), Kit.DARK, false)
		k.box("paint", Vector3(x, 0.8, 0), Vector3(0.48, 0.72, 0.44), col, false, Vector3(0, 0, 0))
		k.box("glass", Vector3(x, 0.92, 0.225), Vector3(0.36, 0.34, 0.02), Color(0.7, 0.75, 0.75), false)
		k.box("paint", Vector3(x, 0.92, 0.215), Vector3(0.32, 0.30, 0.02), PALE, false)
	k._solid_box(Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 0.46))

static func cabinet(k: Kit) -> void:
	k.box("concrete", Vector3(0, 0.07, 0), Vector3(1.3, 0.14, 0.5), Kit.STEEL * 0.8, false)
	k.box("paint", Vector3(0, 0.75, 0), Vector3(1.2, 1.25, 0.42), Color(0.20, 0.30, 0.24))
	for x in [-0.3, 0.3]: k.box("paint", Vector3(x, 0.75, 0.215), Vector3(0.54, 1.1, 0.015), Color(0.24, 0.35, 0.28), false)
	for i in 5: k.box("paint", Vector3(k.rng.randf_range(-0.5, 0.5), k.rng.randf_range(0.4, 1.2), 0.23), Vector3(0.18, 0.14, 0.012), INKS[k.rng.randi() % 7], false, Vector3(0, 0, k.rng.randf_range(-0.5, 0.5)))

static func tubs(k: Kit) -> void:
	for x in [-0.45, 0.45]:
		k.drum("concrete", Vector3(x, 0, 0), 0.28, 0.38, 0.5, Color(0.46, 0.30, 0.22), true, 8)
		k.drum("leaf", Vector3(x, 0.45, 0), 0.36, 0.2, 0.42, Places.LEAF, false, 7)
		for i in 6: k.box("leaf", Vector3(x + cos(i * 1.05) * 0.27, 0.72 + (i % 2) * 0.12, sin(i * 1.05) * 0.27), Vector3(0.13, 0.12, 0.13), Places.FLOWERS[(i + k.rng.randi()) % 4], false, Vector3(0, i, 0.4))

static func bags(k: Kit) -> void:
	for i in 5: k.drum("paint", Vector3(cos(i * 1.9) * 0.36, 0, sin(i * 1.9) * 0.24), 0.28, 0.10, 0.42 + (i % 3) * 0.08, [Color(0.05, 0.05, 0.06), Color(0.07, 0.08, 0.09), Color(0.62, 0.60, 0.56)][i % 3], false, 6)
	k.box("paint", Vector3(0.6, 0.3, 0.1), Vector3(0.5, 0.55, 0.4), Color(0.46, 0.33, 0.20), true, Vector3(0, 0.4, 0))
	k.box("paint", Vector3(-0.6, 0.45, -0.1), Vector3(0.12, 0.9, 0.8), Color(0.40, 0.42, 0.44), true, Vector3(0, 0.1, 0.18))

static func scooter(k: Kit) -> void:
	var col: Color = INKS[k.rng.randi() % 7]
	var t := Vector3(0, 0, 0.12)
	for x in [-0.55, 0.55]: k.tube("paint", Vector3(x, 0.22, -0.05), Vector3(x, 0.22, 0.05), 0.22, Color(0.05, 0.05, 0.055), false, 10)
	k.box("paint", Vector3(-0.42, 0.52, 0), Vector3(0.62, 0.34, 0.3), col, false)
	k.box("paint", Vector3(-0.36, 0.74, 0), Vector3(0.66, 0.10, 0.28), Kit.DARK, false)
	k.box("paint", Vector3(0.08, 0.26, 0), Vector3(0.6, 0.07, 0.32), col, false)
	k.box("paint", Vector3(0.44, 0.62, 0), Vector3(0.10, 0.72, 0.36), col, false, t)
	k.tube("metal", Vector3(0.42, 0.9, 0), Vector3(0.36, 1.08, 0), 0.03, Kit.STEEL, false, 5)
	k.tube("metal", Vector3(0.36, 1.06, -0.3), Vector3(0.36, 1.06, 0.3), 0.025, Kit.DARK, false, 5)
	k._solid_box(Vector3(0, 0.45, 0), Vector3(1.4, 0.9, 0.4))

static func board_a(k: Kit) -> void:
	for d in [-1.0, 1.0]:
		k.box("paint", Vector3(0, 0.48, d * 0.16), Vector3(0.6, 0.95, 0.04), Color(0.07, 0.07, 0.075), false, Vector3(-d * 0.2, 0, 0))
	k.words(["SOUP", "2 FOR 1", "OPEN", "FRESH", "CAKE", "TODAY"][k.rng.randi() % 6], Vector3(0, 0.62, 0.19), 0, 0.17, PALE)
	k._solid_box(Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.4))

static func cart(k: Kit, crowd := true) -> void:
	var n := k.rng.randi() % CARTS.size()
	var col: Color = INKS[n % 7]
	k.box("paint", Vector3(0, 0.72, 0), Vector3(1.7, 0.8, 0.85), col)
	k.box("metal", Vector3(0, 1.14, 0), Vector3(1.8, 0.06, 0.95), Kit.STEEL, false)
	for x in [-0.6, 0.6]: k.tube("paint", Vector3(x, 0.28, -0.46), Vector3(x, 0.28, 0.46), 0.28, Color(0.06, 0.06, 0.065), false, 10)
	k.box("glass", Vector3(-0.35, 1.4, 0.1), Vector3(0.9, 0.46, 0.6), Color(0.7, 0.8, 0.8), false)
	for i in 4: k.drum("paint", Vector3(-0.68 + i * 0.22, 1.17, 0.1), 0.08, 0.07, 0.16, [Color(0.60, 0.30, 0.10), GOLD * 0.7][i % 2], false, 6)
	k.tube("metal", Vector3(0.6, 1.1, 0), Vector3(0.6, 2.4, 0), 0.03, Kit.STEEL, false, 5)
	for i in 8:
		var a := TAU * i / 8.0
		k.box("paint", Vector3(0.6 + cos(a) * 0.62, 2.38, sin(a) * 0.62), Vector3(0.95, 0.04, 0.66), col if i % 2 else PALE, false, Vector3(0, -a, -0.26))
	k.lit(Vector3(0.6, 2.24, 0), Vector3(0.18, 0.14, 0.18), GOLD, 1.3)
	k.words(CARTS[n], Vector3(0, 0.76, 0.435), 0, 0.30, PALE)
	k.person("idle", Vector3(0.1, 0, -0.95), 0)
	if crowd: for i in 2: k.person("idle", Vector3(-0.4 + i * 0.8, 0, 1.2), PI)

static func busker(k: Kit) -> void:
	k.box("paint", Vector3(-0.8, 0.3, -0.3), Vector3(0.5, 0.6, 0.36), Color(0.07, 0.07, 0.075))
	k.box("paint", Vector3(-0.8, 0.32, -0.11), Vector3(0.4, 0.42, 0.02), Color(0.24, 0.23, 0.21), false)
	k.box("paint", Vector3(0.1, 0.05, 1.0), Vector3(1.1, 0.1, 0.42), Color(0.12, 0.08, 0.05), false)
	k.box("paint", Vector3(0.1, 0.105, 1.0), Vector3(1.0, 0.02, 0.34), Color(0.50, 0.08, 0.12), false)
	for i in 6: k.box("paint", Vector3(-0.3 + i * 0.15, 0.125, 0.95 + (i % 3) * 0.06), Vector3(0.05, 0.02, 0.05), GOLD, false)
	k.tube("metal", Vector3(0, 0, 0.35), Vector3(0, 1.45, 0.3), 0.02, Kit.DARK, false, 4)
	k.person("dance", Vector3(0.1, 0, 0), 0)

# ------------------------------------------------------------------ against the shops (under 1.2 m deep)

static func cafe(k: Kit) -> void:
	var col: Color = Places.PASTEL[k.rng.randi() % 6]
	for i in 3:
		var x := -1.9 + i * 1.9
		k.drum("paint", Vector3(x, 0.70, 0), 0.34, 0.34, 0.04, PALE, false, 10)
		k.tube("metal", Vector3(x, 0, 0), Vector3(x, 0.7, 0), 0.035, Kit.DARK, false, 5)
		k.drum("paint", Vector3(x + 0.12, 0.74, 0.05), 0.045, 0.05, 0.09, Color(0.9, 0.88, 0.84), false, 6)
		k.lit(Vector3(x - 0.1, 0.78, -0.06), Vector3(0.05, 0.08, 0.05), GOLD, 1.0)
		for d in [-1.0, 1.0]:
			k.box("paint", Vector3(x + d * 0.62, 0.45, 0), Vector3(0.38, 0.04, 0.38), col, false)
			k.box("paint", Vector3(x + d * 0.80, 0.68, 0), Vector3(0.04, 0.42, 0.38), col, false)
			k.box("metal", Vector3(x + d * 0.62, 0.22, 0), Vector3(0.3, 0.44, 0.3), Kit.DARK, false)
			if k.rng.randf() < 0.4: k.sitter(Vector3(x + d * 0.62, 0.47, 0), -d * PI / 2, 0.47, 0.18)
		k._solid_box(Vector3(x, 0.4, 0), Vector3(1.6, 0.8, 0.6))

static func greens(k: Kit) -> void:
	for row_ in 3:
		k.box("paint", Vector3(0, 0.35 + row_ * 0.24, 0.35 - row_ * 0.32), Vector3(2.8, 0.06, 0.5), Kit.WOOD, false, Vector3(0.35, 0, 0))
		for i in 5:
			var x := -1.12 + i * 0.56
			var col: Color = [Color(0.72, 0.12, 0.08), Color(0.80, 0.42, 0.06), Color(0.30, 0.48, 0.12), Color(0.80, 0.66, 0.14), Color(0.42, 0.10, 0.34)][(i + row_ * 2) % 5]
			for q in 5: k.box("paint", Vector3(x - 0.16 + (q % 3) * 0.16, 0.44 + row_ * 0.24, 0.28 - row_ * 0.32 + (q / 3) * 0.18), Vector3(0.14, 0.13, 0.14), col * k.rng.randf_range(0.8, 1.15), false, Vector3(0.4, q, 0.3))
	k._solid_box(Vector3(0, 0.5, 0), Vector3(2.8, 1.0, 1.0))
	k.person("idle", Vector3(1.8, 0, 0.1), 0)

static func flowers(k: Kit) -> void:
	for i in 9:
		var p := Vector3(-1.2 + (i % 5) * 0.6, 0.0 if i > 4 else 0.38, 0.34 if i > 4 else -0.1)
		k.drum("metal", p, 0.13, 0.18, 0.36, Kit.STEEL, false, 8)
		for q in 6: k.box("leaf", p + Vector3(cos(q * 1.05) * 0.13, 0.46 + (q % 3) * 0.08, sin(q * 1.05) * 0.13), Vector3(0.12, 0.12, 0.12), Places.FLOWERS[(i + q / 4) % 4], false, Vector3(0.3, q, 0))
		k.box("leaf", p + Vector3.UP * 0.4, Vector3(0.24, 0.16, 0.24), Places.LEAF, false)
	k.box("paint", Vector3(0, 0.19, -0.1), Vector3(3.0, 0.38, 0.44), Kit.WOOD * 0.8)

static func books(k: Kit) -> void:
	k.box("paint", Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 0.7), Kit.WOOD * 0.7)
	for i in 26: k.box("paint", Vector3(-1.1 + i * 0.088, 0.92, (i % 2) * 0.3 - 0.15), Vector3(0.05 + (i % 3) * 0.012, 0.24, 0.2), INKS[(i * 5 + i / 4) % 7], false, Vector3(0, 0, 0.12 if i % 7 == 3 else 0.0))
	k.words("ALL 50c", Vector3(0, 0.5, 0.36), 0, 0.2, PALE)
	k.person("idle", Vector3(0.4, 0, 0.8), PI)

static func machines(k: Kit) -> void:
	for x in [-0.55, 0.55]: k.vending(Vector3(x, 0, -0.05), 0)

static func telly(k: Kit) -> void:      # what someone put out for the dustmen
	k.box("paint", Vector3(0, 0.36, 0), Vector3(2.0, 0.42, 0.8), Color(0.40, 0.22, 0.18))
	k.box("paint", Vector3(0, 0.75, -0.3), Vector3(2.0, 0.6, 0.22), Color(0.44, 0.25, 0.20), false)
	for x in [-1.0, 1.0]: k.box("paint", Vector3(x, 0.55, 0), Vector3(0.22, 0.5, 0.8), Color(0.44, 0.25, 0.20), false)
	k.box("paint", Vector3(1.6, 0.25, 0.1), Vector3(0.6, 0.5, 0.5), Color(0.09, 0.09, 0.10), true, Vector3(0, -0.4, 0))
	k.box("glass", Vector3(1.5, 0.27, 0.36), Vector3(0.44, 0.36, 0.02), Color(0.3, 0.4, 0.4), false, Vector3(0, -0.4, 0))
	k.words("FREE", Vector3(0, 0.95, -0.17), 0, 0.2, PALE)

# ------------------------------------------------------------------ out in the open (within 3 m of the middle)

static func kiosk(k: Kit) -> void:
	var col: Color = [Color(0.08, 0.26, 0.20), Color(0.34, 0.08, 0.10), Color(0.08, 0.18, 0.32)][k.rng.randi() % 3]
	k.drum("paint", Vector3.ZERO, 1.8, 1.8, 1.0, col, true, 8)
	k.drum("glass", Vector3(0, 1.0, 0), 1.7, 1.7, 1.4, Color(0.6, 0.7, 0.7), true, 8)
	k.drum("paint", Vector3(0, 2.4, 0), 2.5, 2.4, 0.25, col, false, 8)
	k.drum("paint", Vector3(0, 2.65, 0), 2.3, 0.3, 1.0, Places.COPPER, false, 8)
	k.tube("metal", Vector3(0, 3.6, 0), Vector3(0, 4.4, 0), 0.05, GOLD * 0.7, false, 5)
	k.lit(Vector3(0, 2.36, 0), Vector3(2.4, 0.06, 2.4), GOLD, 1.0)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var out := Vector3(sin(a), 0, cos(a))
		for q in 3: k.box("paint", out * 1.75 + Vector3(0, 0.35 + q * 0.3, 0), Vector3(1.0, 0.24, 0.05), [PALE, INKS[(i + q) % 7]][(i + q) % 2], false, Vector3(0, a, 0))
	k.board(TITLES[k.rng.randi() % 4], Vector3(0, 2.9, 2.0), 0, 0.42, GOLD, col * 0.6, 3.0)
	k.person("idle", Vector3(0.4, 0, 2.6), PI)

static func chess(k: Kit) -> void:
	for t: Vector3 in [Vector3(-1.3, 0, 0), Vector3(1.4, 0, 0.7)]:
		k.box("concrete", t + Vector3(0, 0.36, 0), Vector3(0.3, 0.72, 0.3), Places.LIME, false)
		k.box("concrete", t + Vector3(0, 0.74, 0), Vector3(0.9, 0.07, 0.9), Places.LIME)
		for i in 16: if (i + i / 4) % 2 == 0: k.box("paint", t + Vector3(-0.3 + (i % 4) * 0.2, 0.782, -0.3 + (i / 4) * 0.2), Vector3(0.2, 0.006, 0.2), Kit.DARK, false)
		for i in 7: k.drum("paint", t + Vector3(-0.3 + (i % 4) * 0.2, 0.785, -0.3 + (i * 3 % 4) * 0.2), 0.045, 0.02, 0.15, PALE if i % 2 else Color(0.12, 0.08, 0.06), false, 6)
		for d in [-1.0, 1.0]:
			k.drum("concrete", t + Vector3(0, 0, d * 0.85), 0.22, 0.22, 0.46, Places.LIME, true, 8)
			k.sitter(t + Vector3(0, 0.47, d * 0.85), 0.0 if d < 0 else PI, 0.47, 0.18)
	k.person("idle", Vector3(-0.2, 0, -1.2), 0.6)

static func easel(k: Kit) -> void:
	for x in [-0.4, 0.4]: k.tube("paint", Vector3(x, 0, 0.1), Vector3(x * 0.2, 1.9, -0.1), 0.025, Kit.WOOD, false, 4)
	k.box("paint", Vector3(0, 1.25, 0.03), Vector3(1.0, 0.75, 0.04), PALE, false, Vector3(-0.1, 0, 0))
	for i in 4: k.box("paint", Vector3(0, 1.0 + i * 0.15, 0.06), Vector3(0.9, 0.15, 0.02), [Color(0.12, 0.32, 0.42), Color(0.26, 0.42, 0.24), Color(0.84, 0.48, 0.24), Color(0.44, 0.32, 0.52)][i], false, Vector3(-0.1, 0, 0))
	k.lit(Vector3(0.2, 1.42, 0.085), Vector3(0.16, 0.16, 0.01), GOLD, 0.7)
	k.person("idle", Vector3(0.1, 0, 0.95), PI)
	for i in 5:      # those finished, leaning on a rail
		var x := -2.0 + i * 0.9
		k.box("paint", Vector3(x, 0.45, -1.7), Vector3(0.75, 0.75, 0.04), Kit.WOOD * 0.6, false, Vector3(-0.2, 0, 0))
		k.box("paint", Vector3(x, 0.45, -1.665), Vector3(0.62, 0.62, 0.02), INKS[(i * 3) % 7], false, Vector3(-0.2, 0, 0))
		k.drum("paint", Vector3(x, 0.4, -1.67), 0.1, 0.18, 0.2, INKS[(i * 3 + 2) % 7], false, 5)

static func pigeons(k: Kit) -> void:
	for i in 13:
		var p := Vector3(k.rng.randf_range(-2.0, 2.0), 0, k.rng.randf_range(-1.0, 2.0))
		var yaw := k.rng.randf() * TAU
		var way := Vector3(sin(yaw), 0, cos(yaw))
		k.box("paint", p + Vector3.UP * 0.13, Vector3(0.10, 0.11, 0.24), Color(0.34, 0.36, 0.42) if i % 4 else PALE, false, Vector3(0.15, yaw, 0))
		k.box("paint", p + way * 0.12 + Vector3.UP * 0.23, Vector3(0.06, 0.10, 0.07), Color(0.14, 0.26, 0.26), false, Vector3(0, yaw, 0))
	k.seat(Vector3(0, 0, -1.7), 0, 2)

static func picnic(k: Kit) -> void:
	var col: Color = INKS[k.rng.randi() % 7]
	for i in 25: k.box("paint", Vector3(-1.0 + (i % 5) * 0.5, 0.045, -1.0 + (i / 5) * 0.5), Vector3(0.5, 0.02, 0.5), col if i % 2 else PALE, false)
	k.box("paint", Vector3(0.5, 0.2, -0.4), Vector3(0.55, 0.3, 0.36), Kit.WOOD, false, Vector3(0, 0.5, 0))
	for i in 4: k.drum("paint", Vector3(-0.5 + i * 0.28, 0.06, 0.3 + (i % 2) * 0.25), 0.1, 0.12, 0.04, PALE, false, 8)
	k.person("idle", Vector3(-1.4, 0, -0.4), 1.2)
	k.person("idle", Vector3(1.4, 0, 0.6), -1.6)

static func sculpture(k: Kit) -> void:
	k.drum("concrete", Vector3.ZERO, 1.7, 1.6, 0.5, Places.LIME, true, 16)
	var col: Color = INKS[k.rng.randi() % 7]
	match k.rng.randi() % 4:
		0:      # a ribbon that ties itself in a knot
			for i in 40:
				var p := []
				for j in 2:
					var a := TAU * (i + j) / 40.0
					var r := 1.0 + 0.42 * cos(3.0 * a)
					p.append(Vector3(cos(2.0 * a) * r, 2.3 + sin(2.0 * a) * r, sin(3.0 * a) * 0.5))
				k.tube("metal", p[0], p[1], 0.17, col, false, 7)
		1:      # stacked stones, painted
			var y := 0.5
			for i in 6:
				var r := 1.0 - i * 0.12
				k.drum("paint", Vector3(sin(i * 2.0) * 0.14, y, cos(i * 2.0) * 0.14), r * 0.7, r, r * 0.35, INKS[i % 7], false, 9)
				k.drum("paint", Vector3(sin(i * 2.0) * 0.14, y + r * 0.35, cos(i * 2.0) * 0.14), r, r * 0.65, r * 0.35, INKS[i % 7], i < 3, 9)
				y += r * 0.7
		2:      # a hand holding up a lamp
			k.drum("concrete", Vector3(0, 0.5, 0), 0.5, 0.42, 1.5, Places.LIME, true, 10)
			k.box("concrete", Vector3(0, 2.4, 0), Vector3(1.2, 1.0, 0.5), Places.LIME, false)
			for i in 4: k.tube("concrete", Vector3(-0.45 + i * 0.3, 2.8, 0), Vector3(-0.62 + i * 0.41, 3.9 - absf(i - 1.4) * 0.16, 0.25), 0.13, Places.LIME, false, 7)
			k.tube("concrete", Vector3(0.55, 2.2, 0), Vector3(1.05, 2.95, 0.3), 0.14, Places.LIME, false, 7)
			k.lit(Vector3(0, 4.2, 0.35), Vector3(0.6, 0.6, 0.6), GOLD, 1.2, Vector3(0.6, 0.6, 0))
		3:      # a flock turning
			for i in 22:
				var a := i * 0.5
				var p := Vector3(cos(a) * (0.4 + i * 0.05), 0.8 + i * 0.17, sin(a) * (0.4 + i * 0.05))
				for d in [-1.0, 1.0]: k.box("metal", p + Vector3(cos(a), 0, sin(a)) * d * 0.17, Vector3(0.4, 0.03, 0.18), col.lerp(PALE, i / 22.0), false, Vector3(0, -a, d * 0.5))
			k.tube("metal", Vector3(0, 0.5, 0), Vector3(0, 4.4, 0), 0.05, Kit.STEEL, false, 5)

static func ring(k: Kit) -> void:      # a tree in a round bench
	k.drum("concrete", Vector3.ZERO, 1.5, 1.5, 0.5, Places.LIME, true, 16)
	k.drum("leaf", Vector3(0, 0.5, 0), 1.2, 1.1, 0.08, Color(0.13, 0.09, 0.06), false, 14)
	for i in 14:
		var a := TAU * i / 14.0
		k.box("paint", Vector3(cos(a) * 1.75, 0.45, sin(a) * 1.75), Vector3(0.6, 0.06, 0.8), Kit.WOOD, false, Vector3(0, -a, 0))
		k.box("leaf", Vector3(cos(a) * 0.9, 0.66, sin(a) * 0.9), Vector3(0.26, 0.24, 0.26), Places.LEAF if i % 2 else Places.FLOWERS[i / 2 % 4], false, Vector3(0, a, 0))
	k.tree(Vector3(0, 0.4, 0), 1.3, [Places.LEAF, Places.BLOSSOM, Color(0.46, 0.30, 0.10)][k.rng.randi() % 3])
	for i in 3: if k.rng.randf() < 0.7: k.sitter(Vector3(cos(i * 2.1) * 1.8, 0.47, sin(i * 2.1) * 1.8), PI / 2 - i * 2.1, 0.47, 0.2)

static func jets(k: Kit) -> void:      # water that comes straight up out of the paving
	k.box("paint", Vector3(0, 0.03, 0), Vector3(4.8, 0.02, 4.8), Color(0.24, 0.30, 0.34), false)
	for i in 16:
		var p := Vector3(-1.8 + (i % 4) * 1.2, 0, -1.8 + (i / 4) * 1.2)
		var high := 0.7 + absf(sin(i * 1.7)) * 1.5
		k.tube("glass", p, p + Vector3.UP * high, 0.06, Color(0.75, 0.92, 1.0), false, 5)
		k.box("glass", p + Vector3.UP * high, Vector3(0.2, 0.14, 0.2), Color(0.85, 0.96, 1.0), false, Vector3(0.5, i, 0.3))
		k.lit(p + Vector3.UP * 0.045, Vector3(0.24, 0.02, 0.24), [Color(0.4, 0.8, 1.0), Color(1.0, 0.5, 0.8), GOLD][i % 3], 0.9)
	k.person("dance", Vector3(0.6, 0, 0.6), 1)

static func stall(k: Kit) -> void:
	var col: Color = INKS[k.rng.randi() % 7]
	for i in 4: k.tube("metal", Vector3(-1.7 + (i % 2) * 3.4, 0, -1.0 + (i / 2) * 2.0), Vector3(-1.7 + (i % 2) * 3.4, 2.5, -1.0 + (i / 2) * 2.0), 0.04, Kit.STEEL, false, 5)
	for i in 6: k.box("paint", Vector3(-1.6 + i * 0.64, 2.62, 0), Vector3(0.64, 0.07, 2.7), col if i % 2 else PALE, false, Vector3(0.14, 0, 0))
	k.box("paint", Vector3(0, 0.45, 0.4), Vector3(3.2, 0.9, 0.9), Kit.WOOD * 0.75)
	k.box("paint", Vector3(0, 0.92, 0.4), Vector3(3.3, 0.04, 1.0), col * 0.8, false)
	match k.rng.randi() % 4:
		0: for i in 18: k.box("paint", Vector3(-1.4 + (i % 9) * 0.35, 1.02, 0.2 + (i / 9) * 0.4), Vector3(0.2, 0.18, 0.2), [Color(0.72, 0.14, 0.08), Color(0.84, 0.50, 0.08), Color(0.34, 0.5, 0.14)][i % 3], false, Vector3(0.4, i, 0))
		1: for i in 7: k.drum("paint", Vector3(-1.35 + i * 0.45, 0.94, 0.35), 0.10, 0.16, 0.2 + (i % 3) * 0.1, INKS[i % 7], false, 9)
		2: for i in 8: k.box("paint", Vector3(-1.4 + i * 0.4, 1.95, 0.75), Vector3(0.34, 0.8, 0.04), INKS[(i * 2) % 7], false, Vector3(0, 0.3, 0))
		3: for i in 10: k.box("paint", Vector3(-1.4 + i * 0.31, 1.06, 0.4), Vector3(0.24, 0.24, 0.5), INKS[(i * 3) % 7].lerp(PALE, 0.3), false)
	k.lit(Vector3(0, 2.35, 0.2), Vector3(0.22, 0.2, 0.22), GOLD, 1.3)
	k.person("idle", Vector3(0, 0, -0.6), 0)
	k.person("idle", Vector3(k.rng.randf_range(-1.0, 1.0), 0, 1.5), PI)

static func truck(k: Kit) -> void:      # a food truck, hatch up
	var n := k.rng.randi() % CARTS.size()
	var col: Color = INKS[n % 7].lerp(PALE, 0.2)
	k.box("paint", Vector3(-0.4, 1.55, 0), Vector3(4.4, 2.1, 2.0), col)
	k.box("paint", Vector3(2.3, 1.2, 0), Vector3(1.1, 1.4, 1.9), PALE)
	k.box("glass", Vector3(2.75, 1.65, 0), Vector3(0.3, 0.6, 1.7), Color(0.2, 0.3, 0.34), false, Vector3(0, 0, 0.2))
	k.box("paint", Vector3(-0.4, 0.98, 1.01), Vector3(4.4, 0.16, 0.03), PALE, false)
	for x in [-1.8, 1.9]:
		for z in [-0.95, 0.95]: k.tube("paint", Vector3(x, 0.38, z - 0.12), Vector3(x, 0.38, z + 0.12), 0.38, Color(0.05, 0.05, 0.055), false, 12)
	k.lit(Vector3(-0.5, 1.85, 1.0), Vector3(2.6, 0.9, 0.06), Color(1.0, 0.86, 0.6), 0.6)
	k.box("paint", Vector3(-0.5, 2.5, 1.5), Vector3(2.8, 0.06, 1.1), col * 0.8, false, Vector3(-0.25, 0, 0))
	k.box("metal", Vector3(-0.5, 1.36, 1.25), Vector3(2.8, 0.05, 0.5), Kit.STEEL, false)
	k.board(CARTS[n], Vector3(-0.4, 2.95, 0.6), 0, 0.5, GOLD, col * 0.4, 4.0)
	for i in 3: k.person("idle", Vector3(-1.3 + i * 0.8, 0, 2.2 + (i % 2) * 0.5), PI)
	k.drum("paint", Vector3(2.0, 0, 2.0), 0.28, 0.32, 0.8, Kit.DARK, true, 8)

static func balloons(k: Kit) -> void:
	for i in 12:
		var a := i * 2.4
		var p := Vector3(cos(a) * 0.12 * sqrt(i), 2.5 + (i % 4) * 0.3, sin(a) * 0.16 * sqrt(i))
		k.tube("metal", Vector3(0.25, 1.1, 0), p, 0.006, PALE, false, 3)
		k.drum("paint", p, 0.06, 0.19, 0.16, INKS[i % 7].lerp(Color.WHITE, 0.15), false, 8)
		k.drum("paint", p + Vector3.UP * 0.16, 0.19, 0.07, 0.17, INKS[i % 7].lerp(Color.WHITE, 0.15), false, 8)
	k.person("idle", Vector3.ZERO, 0)

static func show(k: Kit) -> void:
	busker(k)
	for i in 6:
		var a := -0.9 + i * 0.36
		k.person("idle", Vector3(sin(a) * 2.8, 0, cos(a) * 2.8), a + PI)

static func tables(k: Kit) -> void:
	for i in 3: Places.parasol(k, cos(i * 2.1) * 1.7, sin(i * 2.1) * 1.7, INKS[(i + k.rng.randi()) % 7])

static func guide(k: Kit) -> void:      # the lines, on a board
	k.box("metal", Vector3(0, 1.3, 0), Vector3(2.4, 2.2, 0.16), Kit.DARK)
	for side in [0.0, PI]:
		var b := Basis(Vector3.UP, side)
		k.lit(b * Vector3(0, 1.45, 0.085), Vector3(2.2, 1.6, 0.02), Color(0.86, 0.88, 0.84), 0.35)
		for i in 5: k.box("paint", b * Vector3(-0.1 + i * 0.06, 1.0 + i * 0.2, 0.10), Vector3(1.8 - i * 0.22, 0.05, 0.01), INKS[i], false, Vector3(0, side, 0))
		for i in 3: k.box("paint", b * Vector3(-0.6 + i * 0.55, 1.42, 0.105), Vector3(0.05, 1.1 - i * 0.2, 0.01), INKS[6 - i], false, Vector3(0, side, 0))
		k.words("STOOGE CITY TRANSIT", b * Vector3(0, 2.12, 0.105), side, 0.17, Color(0.08, 0.08, 0.1))
	k.person("idle", Vector3(0.4, 0, 1.1), PI)

static func ramp(k: Kit) -> void:
	k.ramp("paint", Vector3(-2.4, 0, 0), Vector3(-0.8, 0.9, 0), 2.2, Kit.WOOD)
	k.ramp("paint", Vector3(2.6, 0, 0), Vector3(1.0, 0.9, 0), 2.2, Kit.WOOD)
	k.box("paint", Vector3(0.1, 0.45, 0), Vector3(1.8, 0.9, 2.2), INKS[k.rng.randi() % 7])
	k.tube("metal", Vector3(-0.8, 1.25, 0.9), Vector3(1.0, 1.25, 0.9), 0.04, GOLD * 0.8, false, 6)
	k.person("dance", Vector3(0, 0.9, 0), 1)

# A picture let into the paving.
static func inlay(k: Kit, x: float, z: float, r: float, n: int) -> void:
	var from: Color = INKS[n % 7]
	var to: Color = INKS[(n + 2) % 7]
	k.drum("paint", Vector3(x, 0.036, z), r, r, 0.006, from.lerp(PALE, 0.35) * 0.8, false, 32)
	k.drum("paint", Vector3(x, 0.044, z), r * 0.93, r * 0.93, 0.006, PALE * 0.8, false, 32)
	var arms := 8 + (n % 3) * 4
	for i in arms:
		var a := TAU * i / arms
		var out := Vector3(cos(a), 0, sin(a))
		k.box("paint", Vector3(x, 0.056, z) + out * r * 0.55, Vector3(r * 0.62, 0.008, r * 0.17), from if i % 2 else to, false, Vector3(0, -a + 0.35, 0))
		k.box("paint", Vector3(x, 0.054, z) + out * r * 0.86, Vector3(r * 0.10, 0.008, r * 0.10), to if i % 2 else from, false, Vector3(0, -a + PI / 4, 0))
	k.drum("paint", Vector3(x, 0.060, z), r * 0.24, r * 0.24, 0.006, from * 0.8, false, 20)
	k.drum("paint", Vector3(x, 0.068, z), r * 0.14, r * 0.14, 0.006, GOLD * 0.75, false, 16)

# ------------------------------------------------------------------ deciding where

# Where people walk up to the trains, where the lines stand and where you start: left alone.
static func reserve(k: Kit) -> void:
	k.near = {}
	for way: Array in Lines.ways():
		for i in way[1].size() - 1:
			var a: Vector3 = way[1][i]
			var b: Vector3 = way[1][i + 1]
			if minf(a.y, b.y) > 3.0: continue
			for j in int(a.distance_to(b) / 2.0) + 2:
				var p := a.lerp(b, minf(1.0, j * 2.0 / maxf(a.distance_to(b), 0.1)))
				k.keep(Vector3(p.x, 0, p.z), 2.4)
	for id: String in load("res://metro/plan.gd").NEW:
		var path := "res://metro/tiles/%s_doors.txt" % id
		if not FileAccess.file_exists(path): continue
		for line: String in FileAccess.get_file_as_string(path).split("\n", false):
			var at := line.split(" ")
			k.keep(Vector3(float(at[0]), 0, float(at[1])), 1.5)
	for p: Vector3 in load("res://metro/plan.gd").STARTS: k.keep(Vector3(p.x, 0, p.z), 3.0)
	for hole: Rect2 in Lines.DEEP_HOLES: k.note(AABB(Vector3(hole.position.x - 2.0, 0, hole.position.y - 2.0), Vector3(hole.size.x + 4.0, 1.0, hole.size.y + 4.0)))
	for ride: Dictionary in load("res://metro/fabric.gd")._info("streets").vehicle_spawns: k.keep(Vector3(ride.pos.x, 0, ride.pos.z), 3.4)

const KERB := ["phone_box", "post_box", "news_boxes", "cabinet", "tubs", "bags", "scooter", "tubs", "scooter", "cart", "news_boxes", "busker"]
const SHOPS := ["cafe", "greens", "flowers", "books", "machines", "cafe", "board_a", "telly", "cafe", "tubs"]
const ROOM := {"cafe": 2.7, "greens": 2.2, "flowers": 1.6, "books": 1.5, "machines": 1.2, "telly": 2.0}

static func pavement(k: Kit, spots: Callable, lo: float, hi: float, half: float, walk: float, side: float, yaw: float, salt: int) -> void:
	k.rng.seed = 88000 + salt * 131 + int(lo) * 7 + int(side)
	var u := lo + 8.8
	var n := absi(int(lo) * 3 + salt)
	while u < hi - 7.0:
		n += 1
		var p: Vector3 = spots.call(u, 0.03, side * (half + 0.8))
		if k.rng.randf() < 0.42 and k.clear(p, 1.0):
			k.at(p.x, p.y, p.z, yaw + (PI if k.rng.randf() < 0.75 else 0.0))
			var kind: String = KERB[(n * 5 + n / 3) % KERB.size()]
			if kind == "cart" and walk < 3.7: kind = "tubs"
			if kind == "cart": cart(k, false)
			else: _make(k, kind)
		if n % 3 == 0 and walk >= 3.7:
			var kind: String = SHOPS[(n / 3 * 7 + salt) % SHOPS.size()]
			var q: Vector3 = spots.call(u + 1.8, 0.03, side * (half + walk - 0.62))
			if u + 1.8 < hi - 6.0 and _along(k, spots, u + 1.8, side * (half + walk - 0.62), ROOM.get(kind, 0.8)):
				k.at(q.x, q.y, q.z, yaw)
				_make(k, kind)
		k.at(0, 0, 0)
		u += 3.6
	# In the road: covers, drains, patches where it was dug up.
	u = lo + 6.0
	while u < hi - 6.0:
		var v := side * half * k.rng.randf_range(0.25, 0.8)
		var p: Vector3 = spots.call(u, 0.022, v)
		if n % 2: k.drum("metal", p, 0.38, 0.38, 0.016, Color(0.17, 0.17, 0.18), false, 12)
		else: k.box("paint", p + Vector3.UP * 0.004, Vector3(k.rng.randf_range(1.2, 3.4), 0.012, k.rng.randf_range(1.0, 2.2)), Color(0.075, 0.075, 0.08), false)
		var g: Vector3 = spots.call(u + 4.0, 0.03, side * (half - 0.3))
		for i in 4: k.box("metal", g + Basis(Vector3.UP, yaw) * Vector3(-0.24 + i * 0.16, 0, 0), Vector3(0.09, 0.012, 0.4), Color(0.05, 0.05, 0.055), false, Vector3(0, yaw, 0))
		n += 1
		u += k.rng.randf_range(11.0, 19.0)

static func _along(k: Kit, spots: Callable, u: float, v: float, wide: float) -> bool:
	var d := -wide
	while d <= wide:
		if not k.clear(spots.call(u + d, 0.0, v), 0.45): return false
		d += 0.5
	return true

static func _make(k: Kit, kind: String) -> void:
	match kind:
		"phone_box": phone_box(k)
		"post_box": post_box(k)
		"news_boxes": news_boxes(k)
		"cabinet": cabinet(k)
		"tubs": tubs(k)
		"bags": bags(k)
		"scooter": scooter(k)
		"board_a": board_a(k)
		"busker": busker(k)
		"cart": cart(k)
		"cafe": cafe(k)
		"greens": greens(k)
		"flowers": flowers(k)
		"books": books(k)
		"machines": machines(k)
		"telly": telly(k)
		"kiosk": kiosk(k)
		"chess": chess(k)
		"easel": easel(k)
		"pigeons": pigeons(k)
		"picnic": picnic(k)
		"sculpture": sculpture(k)
		"ring": ring(k)
		"jets": jets(k)
		"stall": stall(k)
		"truck": truck(k)
		"balloons": balloons(k)
		"show": show(k)
		"tables": tables(k)
		"guide": guide(k)
		"ramp": ramp(k)

# Things in the open, in a loose grid about `every` apart, each where it has room and turned to the middle.
static func plaza(k: Kit, r: Rect2, kinds: Array, every: float, salt: int, inlays := 0) -> void:
	k.rng.seed = 91000 + salt
	var c := r.get_center()
	for i in inlays:
		k.at(0, 0, 0)
		var x := r.position.x + r.size.x * (i + 0.5) / inlays
		if k.clear(Vector3(x, 0, c.y), 2.0): inlay(k, x, c.y, minf(r.size.y * 0.32, 5.5), salt + i)
	var n := 0
	var nx := maxi(1, int(r.size.x / every))
	var nz := maxi(1, int(r.size.y / every))
	for i in nx:
		for j in nz:
			var kind: String = kinds[(n + salt) % kinds.size()]
			for go in 4:
				var p := Vector3(r.position.x + (i + 0.5) * r.size.x / nx + k.rng.randf_range(-0.22, 0.22) * every, 0.03, r.position.y + (j + 0.5) * r.size.y / nz + k.rng.randf_range(-0.22, 0.22) * every)
				if not k.clear(p, 3.1): continue
				k.at(p.x, p.y, p.z, snappedf(atan2(c.x - p.x, c.y - p.z), PI / 4))
				_make(k, kind)
				k.keep(p, 1.6)
				n += 1
				break
	k.at(0, 0, 0)

# ------------------------------------------------------------------ over the street

static func over(k: Kit, r: Array, gaps: Array, spots: Callable, kind: String) -> void:
	var v: float = r[5] + 0.45
	for gap: Array in gaps:
		var u: float = gap[0] + 15.0
		var n := 0
		while u < gap[1] - 14.0:
			n += 1
			var a: Vector3 = spots.call(u, 0.0, -v)
			var b: Vector3 = spots.call(u, 0.0, v)
			if k.clear(a, 0.35) and k.clear(b, 0.35):
				if kind == "flags":
					for foot: Vector3 in [a, b]:
						k.tube("metal", foot, foot + Vector3.UP * 5.6, 0.06, Kit.DARK, true, 6)
						k.lit(foot + Vector3.UP * 5.7, Vector3(0.24, 0.24, 0.24), GOLD, 1.1)
						for d in [-1.0, 1.0]:
							var side := (spots.call(u + d * 0.42, 0.0, 0.0) as Vector3) - (spots.call(u, 0.0, 0.0) as Vector3)
							k.box("paint", foot + side + Vector3.UP * 4.4, Vector3(maxf(absf(side.x) * 1.6, 0.04), 1.7, maxf(absf(side.z) * 1.6, 0.04)), INKS[(n + int(r[2])) % 7 if d < 0 else (n + int(r[2]) + 2) % 7], false)
				else:
					for foot: Vector3 in [a, b]: k.tube("metal", foot, foot + Vector3.UP * 7.4, 0.07, Kit.DARK, true, 6)
					if kind == "bulbs":
						Places.bulbs(k, a + Vector3.UP * 7.3, b + Vector3.UP * 7.3, 0.9)
						if n % 2 == 0: k.lit((a + b) * 0.5 + Vector3.UP * 6.1, Vector3(0.7, 0.7, 0.7), [GOLD, Color(1.0, 0.5, 0.45), Color(0.5, 0.9, 0.85)][n / 2 % 3], 0.9, Vector3(0.6, 0.78, 0))
					else:
						k.tube("metal", a + Vector3.UP * 7.3, b + Vector3.UP * 7.3, 0.012, Kit.DARK, false, 3)
						for i in range(1, 17):
							var p := a.lerp(b, i / 17.0) + Vector3.UP * 7.05
							k.box("paint", p, Vector3(0.04 if r[1] == "x" else 0.44, 0.5, 0.44 if r[1] == "x" else 0.04), INKS[(i + n) % 7].lerp(PALE, 0.15), false)
			u += 27.0

# ------------------------------------------------------------------ bare walls

static func walls(k: Kit) -> void:
	var done := 0
	for i in k.walls.size():
		var w: Array = k.walls[i]
		var foot: Vector3 = w[0]
		var out: Vector3 = w[1]
		var long: float = w[2]
		var high: float = w[3]
		if foot.y > 0.6 or long < 5.0 or high < 3.0: continue
		if not k.clear(foot + out * 1.6, 0.7): continue
		var open: bool = k.clear(foot + out * 4.5, 1.2)
		k.rng.seed = 4400 + int(foot.x * 3.0) + int(foot.z * 7.0) * 31
		k.at(foot.x, foot.y, foot.z, atan2(out.x, out.z))
		var bare: bool = w[4] in [Kit.PLAIN, Kit.PLAIN_BRICK]
		var hx := long * 0.5
		# A pipe down one corner and a lamp over the lane, whatever the wall.
		var end := (hx - 0.4) * (1.0 if k.rng.randf() < 0.5 else -1.0)
		k.tube("metal", Vector3(end, 0, 0.12), Vector3(end, high, 0.12), 0.07, Color(0.24, 0.25, 0.27), false, 6)
		if high > 4.0:
			k.tube("metal", Vector3(-end * 0.5, 3.5, 0), Vector3(-end * 0.5, 3.7, 0.6), 0.035, Kit.DARK, false, 4)
			k.lit(Vector3(-end * 0.5, 3.62, 0.62), Vector3(0.3, 0.12, 0.3), GOLD, 1.2)
		if not bare:
			for q in int(long / 5.0):
				if k.rng.randf() < 0.5: k.aircon(Vector3(-hx + 2.5 + q * 5.0, 2.7, 0.0))
			if not open and k.clear(foot + out * 0.6, 0.5): bags(k)
			continue
		done += 1
		if not open or high < 4.4:
			posters(k, minf(long - 1.6, 6.0))
			continue
		match k.rng.randi() % 5:
			0, 1: mural(k, minf(long - 1.4, 16.0), minf(high - 0.8, 9.0), done)
			2: advert(k, minf(long - 1.4, 13.0), minf(high - 1.0, 7.0), done)
			3:
				var wide := minf(long - 1.4, 8.0)
				k.spray(ART[done % ART.size()], Vector3(0, minf(high * 0.45, 2.3), 0.02), Vector3(0, 0, 1), Vector2(wide, minf(high - 1.0, 3.6)))
			4:
				ivy(k, long, minf(high, 9.0))
				posters(k, 3.0)
	k.at(0, 0, 0)

static func posters(k: Kit, wide: float) -> void:
	var x := -wide * 0.5
	while x < wide * 0.5 - 0.5:
		var w := k.rng.randf_range(0.6, 1.1)
		var y := 1.55 + k.rng.randf_range(-0.2, 0.25)
		var paper: Color = INKS[k.rng.randi() % 7].lerp(PALE, k.rng.randf_range(0.0, 0.7))
		k.box("paint", Vector3(x + w * 0.5, y, 0.03), Vector3(w, w * 1.4, 0.02), paper, false, Vector3(0, 0, k.rng.randf_range(-0.04, 0.04)))
		k.box("paint", Vector3(x + w * 0.5, y + w * 0.12, 0.045), Vector3(w * 0.66, w * 0.6, 0.012), INKS[k.rng.randi() % 7], false, Vector3(0, 0, k.rng.randf_range(-0.6, 0.6)))
		k.box("paint", Vector3(x + w * 0.5, y - w * 0.52, 0.045), Vector3(w * 0.8, w * 0.10, 0.012), Kit.DARK, false)
		x += w + k.rng.randf_range(0.04, 0.5)

static func ivy(k: Kit, long: float, high: float) -> void:
	for i in int(long * 3.0):
		var x := k.rng.randf_range(-0.5, 0.5) * long
		var top := high * (0.35 + 0.6 * absf(sin(x * 0.6 + 1.0)))
		var y := k.rng.randf() * top
		var s := k.rng.randf_range(0.5, 1.1)
		k.box("leaf", Vector3(x, y, 0.1), Vector3(s, s * 0.9, 0.22), Places.LEAF * k.rng.randf_range(0.7, 1.25), false, Vector3(k.rng.randf_range(-0.2, 0.2), 0.1, k.rng.randf() * 1.5))

static func advert(k: Kit, wide: float, high: float, n: int) -> void:
	var ad: Array = ADS[n % ADS.size()]
	var back: Color = INKS[n % 7].lerp(Color(0.42, 0.36, 0.32), 0.3)
	var y := 0.7 + high * 0.5
	k.box("paint", Vector3(0, y, 0.02), Vector3(wide, high, 0.04), PALE * 0.72, false)
	k.box("paint", Vector3(0, y, 0.04), Vector3(wide - 0.4, high - 0.4, 0.04), back, false)
	var big := minf(high * 0.34, (wide - 1.2) / (String(ad[0]).length() * 0.62))
	k.words(ad[0], Vector3(0, y + high * 0.12, 0.07), 0, big, PALE)
	k.words(ad[1], Vector3(0, y - high * 0.22, 0.07), 0, minf(high * 0.12, (wide - 1.2) / (String(ad[1]).length() * 0.62)), GOLD)
	k.box("paint", Vector3(0, y - high * 0.10, 0.065), Vector3(wide * 0.7, 0.08, 0.02), GOLD * 0.8, false)
	for d in [-0.3, 0.3]:
		k.tube("metal", Vector3(d * wide, y + high * 0.5, 0), Vector3(d * wide, y + high * 0.5 + 0.35, 0.8), 0.03, Kit.DARK, false, 4)
		k.lit(Vector3(d * wide, y + high * 0.5 + 0.3, 0.82), Vector3(0.5, 0.1, 0.16), GOLD, 1.2)

static func _disc(k: Kit, x: float, y: float, z: float, r: float, col: Color, sides := 24) -> void:
	k.tube("paint", Vector3(x, y, z - 0.03), Vector3(x, y, z), r, col, false, sides)

static func mural(k: Kit, wide: float, high: float, n: int) -> void:
	var y0 := 0.5
	var mid := y0 + high * 0.5
	match n % 5:
		0:      # a sun going down into the sea
			for i in 6: k.box("paint", Vector3(0, y0 + high * (i + 0.5) / 6.0, 0.02), Vector3(wide, high / 6.0 + 0.01, 0.04), [Color(0.06, 0.20, 0.30), Color(0.10, 0.34, 0.42), Color(0.80, 0.40, 0.22), Color(0.82, 0.54, 0.26), Color(0.62, 0.28, 0.36), Color(0.30, 0.18, 0.38)][i], false)
			_disc(k, 0, y0 + high * 0.5, 0.07, high * 0.27, Color(0.94, 0.72, 0.30))
			k.box("paint", Vector3(0, y0 + high / 6.0, 0.075), Vector3(wide, high / 3.0, 0.02), Color(0.08, 0.27, 0.36), false)
			for i in 9: k.box("paint", Vector3(sin(i * 2.6) * wide * 0.16, y0 + high * (0.04 + i * 0.032), 0.09), Vector3(wide * (0.05 + 0.02 * i), 0.09, 0.012), Color(0.94, 0.72, 0.30), false)
		1:      # flowers taller than the door
			k.box("paint", Vector3(0, mid, 0.02), Vector3(wide, high, 0.04), Color(0.10, 0.24, 0.28), false)
			var many := maxi(2, int(wide / 3.0))
			for i in many:
				var x := -wide * 0.5 + (i + 0.5) * wide / many
				var y := y0 + high * (0.55 + 0.2 * sin(i * 2.2))
				var r := minf(wide / many * 0.24, high * 0.15)
				k.box("paint", Vector3(x, (y0 + y) * 0.5, 0.05), Vector3(0.14, y - y0, 0.02), Places.LEAF, false)
				for d in [-1.0, 1.0]: k.box("paint", Vector3(x + d * r * 0.7, y0 + (y - y0) * 0.45, 0.055), Vector3(r * 1.5, r * 0.5, 0.02), Places.LEAF * 1.3, false, Vector3(0, 0, d * 0.6))
				for q in 8: _disc(k, x + cos(q * PI / 4) * r, y + sin(q * PI / 4) * r, 0.075 + (q % 2) * 0.012, r * 0.56, INKS[[0, 2, 5, 3][i % 4]], 12)
				_disc(k, x, y, 0.11, r * 0.62, GOLD * 0.85, 14)
		2:      # a pair of eyes that follow you down the lane
			k.box("paint", Vector3(0, mid, 0.02), Vector3(wide, high, 0.04), Color(0.78, 0.44, 0.28), false)
			for i in 7: k.box("paint", Vector3(0, y0 + high * (i + 0.5) / 7.0, 0.045), Vector3(wide, high * 0.06, 0.012), Color(0.62, 0.26, 0.22), false, Vector3(0, 0, 0.0))
			var r := minf(wide * 0.17, high * 0.28)
			for d in [-1.0, 1.0]:
				var x: float = d * wide * 0.23
				_disc(k, x, mid, 0.08, r * 1.12, Color(0.06, 0.08, 0.14))
				_disc(k, x, mid, 0.10, r, PALE)
				_disc(k, x + r * 0.2, mid - r * 0.1, 0.12, r * 0.55, Color(0.10, 0.46, 0.50))
				_disc(k, x + r * 0.2, mid - r * 0.1, 0.14, r * 0.28, Color(0.03, 0.03, 0.04))
				_disc(k, x + r * 0.36, mid + r * 0.1, 0.155, r * 0.11, Color.WHITE, 10)
				k.box("paint", Vector3(x, mid + r * 1.35, 0.09), Vector3(r * 2.0, r * 0.26, 0.04), Color(0.06, 0.08, 0.14), false, Vector3(0, 0, -d * 0.2))
		3:      # triangles upon triangles
			k.box("paint", Vector3(0, mid, 0.02), Vector3(wide, high, 0.04), PALE, false)
			var s := high / 4.0
			for i in int(wide / s):
				for j in 4:
					var x := -wide * 0.5 + (i + 0.5) * wide / int(wide / s)
					var w := wide / int(wide / s)
					k.box("paint", Vector3(x, y0 + (j + 0.5) * s, 0.045 + ((i + j) % 2) * 0.01), Vector3(w * 0.68, s * 0.68, 0.02), INKS[(i * 3 + j * 5 + n) % 7], false, Vector3(0, 0, PI / 4))
					k.box("paint", Vector3(x, y0 + (j + 0.5) * s, 0.07), Vector3(w * 0.3, s * 0.3, 0.02), INKS[(i + j * 2 + n) % 7].lerp(PALE, 0.4), false, Vector3(0, 0, PI / 4 * ((i + j) % 2)))
		4:      # the city itself, at night
			k.box("paint", Vector3(0, mid, 0.02), Vector3(wide, high, 0.04), Color(0.09, 0.08, 0.20), false)
			_disc(k, wide * 0.28, y0 + high * 0.76, 0.06, high * 0.13, Color(0.90, 0.86, 0.70))
			var x := -wide * 0.5
			while x < wide * 0.5 - 0.4:
				var w := minf(k.rng.randf_range(0.8, 1.8), wide * 0.5 - x)
				var h := high * k.rng.randf_range(0.25, 0.68)
				k.box("paint", Vector3(x + w * 0.5, y0 + h * 0.5, 0.07), Vector3(w, h, 0.02), INKS[k.rng.randi() % 7].lerp(Color(0.12, 0.10, 0.24), 0.5), false)
				for q in int(h / 0.7): k.box("paint", Vector3(x + w * (0.3 + 0.4 * (q % 2)), y0 + 0.4 + q * 0.7, 0.085), Vector3(0.2, 0.28, 0.012), GOLD, false)
				x += w
	for d in [-1.0, 1.0]: k.box("paint", Vector3(d * wide * 0.5, mid, 0.05), Vector3(0.1, high, 0.10), Kit.DARK, false)
