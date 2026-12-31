extends RefCounted
# Places you can walk into: a glazed ground floor with its door open, a room fitted out as one of ten
# things, and flats above. Local metres, the street along +Z.
const Kit := preload("res://metro/street_kit.gd")
const Places := preload("res://metro/places.gd")
const Life := preload("res://metro/life.gd")
const GOLD := Color(1.0, 0.80, 0.46)
const INKS := Life.INKS
const PALE := Life.PALE
const H := 4.4
const KINDS := ["diner", "records", "bar", "arcade", "laundry", "barber", "gym", "books", "gallery", "ramen"]
const NAMES := {"diner": ["PEGGY'S DINER", "THE FULL PLATE", "ALL NIGHT EGGS"], "records": ["GROOVE & SON", "B SIDE", "NEEDLE DROP"], "bar": ["THE LONG MOON", "LOW LIGHTS", "THE SPARE KEY"],
	"arcade": ["COIN DROP", "PLAYER TWO", "HIGH SCORE"], "laundry": ["SUDS", "SPIN CYCLE", "THE LOST SOCK"], "barber": ["SHORT BACK", "CLIPPER JOINT", "FADE AWAY"], "gym": ["IRON HOUSE", "KNUCKLES", "SECOND WIND"],
	"books": ["DOG EAR BOOKS", "THE SPINE", "PAGE & PAGE"], "gallery": ["WHITE ROOM", "GALLERY NO", "THE BLANK WALL"], "ramen": ["SLOW BROTH", "NINE BOWLS", "STEAM"]}
const LOOK := {"diner": [Color(0.78, 0.74, 0.68), Color(0.60, 0.14, 0.14)], "records": [Color(0.50, 0.30, 0.20), Color(0.22, 0.18, 0.26)], "bar": [Color(0.24, 0.13, 0.09), Color(0.16, 0.10, 0.09)],
	"arcade": [Color(0.12, 0.08, 0.20), Color(0.10, 0.08, 0.16)], "laundry": [Color(0.66, 0.76, 0.76), Color(0.58, 0.62, 0.62)], "barber": [Color(0.70, 0.66, 0.56), Color(0.30, 0.30, 0.31)],
	"gym": [Color(0.40, 0.40, 0.42), Color(0.16, 0.16, 0.18)], "books": [Color(0.36, 0.24, 0.15), Color(0.34, 0.22, 0.14)], "gallery": [Color(0.82, 0.81, 0.78), Color(0.52, 0.50, 0.47)], "ramen": [Color(0.44, 0.26, 0.15), Color(0.28, 0.20, 0.16)]}

static func venue(k: Kit, w: float, d: float, n: int) -> void:
	var kind: String = KINDS[posmod(n * 7 + int(k.frame.origin.x * 0.13) + int(k.frame.origin.z * 0.29), KINDS.size())]
	var hx := w * 0.5 - 0.3
	var hz := d * 0.5 - 0.6
	var deep := minf(d - 1.6, 13.0)
	var back := hz - deep
	var ink: Color = INKS[n % 7]
	var walls_: Color = LOOK[kind][0]
	var brick: bool = n % 2 == 0
	var body: Color = Places.PLASTER[n % 6]
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, Kit.PAVING, Color(0.50, 0.48, 0.47), 0.01)
	# The front: two windows and an open doorway between them.
	var pane := (hx - 1.3 - 0.9) * 0.5
	k.hall(-hx, hx, back, hz, H, [["s", 0.0, 1.0, 2.7], ["s", -1.3 - pane, pane, 3.0], ["s", 1.3 + pane, pane, 3.0]], Kit.PLAIN_BRICK if brick else Kit.PLAIN, body, Kit.PLAIN, walls_, Color(0.36, 0.35, 0.34))
	for side in [-1.0, 1.0]:
		var x: float = side * (1.3 + pane)
		k.box("concrete", Vector3(x, 0.3, hz - 0.2), Vector3(pane * 2.0, 0.6, 0.44), ink * 0.8)
		k.box("glass", Vector3(x, 1.8, hz - 0.2), Vector3(pane * 2.0, 2.4, 0.06), Color(0.6, 0.72, 0.74))
		for i in 3: k.box("paint", Vector3(x - pane + i * pane, 1.8, hz - 0.18), Vector3(0.09, 2.4, 0.12), ink * 0.7, false)
		k.box("paint", Vector3(side * 1.02, 1.35, hz + 0.45), Vector3(0.05, 2.6, 0.95), ink * 0.7, false)
	k.box("paint", Vector3(0, 3.55, hz + 0.12), Vector3(hx * 2.0, 0.95, 0.24), ink, false)
	k.doors.append(k.frame * Vector3(0, 0, hz + 1.4))
	var names: Array = NAMES[kind]
	var name: String = names[n % 3]
	k.words(name, Vector3(0, 3.55, hz + 0.26), 0, minf(0.62, hx * 1.7 / (name.length() * 0.62)), PALE)
	k.lit(Vector3(0, 4.06, hz + 0.3), Vector3(hx * 1.9, 0.07, 0.12), GOLD, 1.0)
	var u := -hx + 0.5
	while u < hx - 0.4:
		k.box("paint", Vector3(u + 0.35, 2.98, hz + 0.7), Vector3(0.7, 0.05, 1.3), ink if int(u * 1.5) % 2 else PALE, false, Vector3(0.32, 0, 0))
		u += 0.7
	k.floor_(-hx + 0.4, hx - 0.4, back + 0.4, hz, Kit.TILES if kind not in ["bar", "books", "records", "ramen"] else Kit.SLAB, LOOK[kind][1], 0.035)
	k.light(Vector3(0, H - 0.3, (back + hz) * 0.5), Vector3(0, 0, (back + hz) * 0.5), 13.0, 8.0, Color(1.0, 0.86, 0.68) if kind != "arcade" else Color(0.8, 0.5, 1.0), 72.0)
	_room(k, kind, -hx + 0.5, hx - 0.5, back + 0.5, hz - 0.6)
	# The building over and behind it.
	if deep < d - 3.0: k.mass(-hx, hx, -hz, back, 0, H, [Kit.PLAIN, Kit.FLATS, Kit.FLATS, Kit.FLATS], body)
	var style: int = [Kit.FLATS, Kit.BRICK, Kit.BALCONY, Kit.BRICK][n % 4]
	var up: float = k.rng.randi_range(1, 4) * float(Kit.STOREY[style])
	k.mass(-hx, hx, -hz, hz, H, up, style, body)
	k.parapet(-hx, hx, -hz, hz, H + up, body.lerp(PALE, 0.4))
	k.cornice(-hx, hx, hz, H + up, body.lerp(PALE, 0.5), 0.6)
	if n % 3 == 0: k.fire_escape(-hx + 2.4, hz, H, maxi(1, int(up / 3.3)))
	roof(k, -hx + 0.8, hx - 0.8, -hz + 0.8, hz - 0.8, H + up, n)

# What people do with a flat roof when nobody stops them.
static func roof(k: Kit, x0: float, x1: float, z0: float, z1: float, y: float, n: int) -> void:
	var c := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	match n % 4:
		0:      # beds of vegetables and a greenhouse
			for i in int((x1 - x0) / 3.0):
				k.box("paint", Vector3(x0 + 1.4 + i * 3.0, y + 0.25, c.z + 2.0), Vector3(2.2, 0.5, 3.4), Kit.WOOD, false)
				for q in 9: k.box("leaf", Vector3(x0 + 0.7 + i * 3.0 + (q % 3) * 0.7, y + 0.62, c.z + 0.9 + (q / 3) * 1.0), Vector3(0.4, 0.4, 0.4), Places.LEAF * (0.8 + 0.1 * (q % 4)), false, Vector3(0, q, 0.3))
			k.box("glass", c + Vector3(0, 1.1, -2.4), Vector3(5.0, 2.2, 2.6), Color(0.6, 0.75, 0.7), false)
		1:      # deckchairs and a string of bulbs
			for i in 4:
				k.box("paint", Vector3(x0 + 1.5 + i * 1.6, y + 0.45, c.z), Vector3(0.7, 0.05, 1.5), INKS[(n + i) % 7], false, Vector3(0.35, 0, 0))
			for a: Array in [[x0, z0, x1, z1], [x1, z0, x0, z1]]:
				for p: Array in [[a[0], a[1]], [a[2], a[3]]]: k.tube("metal", Vector3(p[0], y, p[1]), Vector3(p[0], y + 3.0, p[1]), 0.04, Kit.DARK, false, 5)
				Places.bulbs(k, Vector3(a[0], y + 3.0, a[1]), Vector3(a[2], y + 3.0, a[3]), 0.7)
		2:      # washing, and a loft of pigeons
			for i in 3:
				var z := z0 + 1.0 + i * 1.6
				k.tube("metal", Vector3(x0 + 0.5, y + 2.0, z), Vector3(x1 - 0.5, y + 2.0, z), 0.012, PALE, false, 3)
				for q in int((x1 - x0 - 2.0) / 1.1): k.box("paint", Vector3(x0 + 1.4 + q * 1.1, y + 1.5, z), Vector3(0.8, 0.95, 0.03), [PALE, INKS[(q + i) % 7].lerp(PALE, 0.4)][(q + i) % 2], false, Vector3(0.08, 0, 0))
			k.box("paint", c + Vector3(0, 1.0, 2.5), Vector3(3.0, 1.8, 1.6), Color(0.20, 0.38, 0.34), false)
			for i in 5: k.box("paint", c + Vector3(-1.1 + i * 0.55, 1.2, 3.32), Vector3(0.36, 0.36, 0.03), Kit.DARK, false)
		3: k.roof_gear(x0, x1, z0, z1, y)

static func _room(k: Kit, kind: String, x0: float, x1: float, z0: float, z1: float) -> void:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var ceiling := Color(1.0, 0.90, 0.74)
	for i in 3:
		if kind in ["bar", "arcade"]: k.lit(Vector3(x0 + w * (i + 0.5) / 3.0, H - 0.5, z0 + 3.0), Vector3(0.3, 0.3, 0.3), [Color(1.0, 0.45, 0.25), Color(0.6, 0.35, 1.0)][int(kind == "arcade")], 1.4)
		else: k.lit(Vector3(x0 + w * (i + 0.5) / 3.0, H - 0.25, (z0 + z1) * 0.5), Vector3(0.24, 0.07, 3.2), ceiling, 1.1)
	# A dado round the walls, pictures over it, a mat at the door, a plant in the corner.
	if kind not in ["books", "arcade", "laundry", "gallery"]:
		for side in [-1.0, 1.0]:
			var x: float = x0 + 0.02 if side < 0 else x1 - 0.02
			k.box("paint", Vector3(x, 0.55, (z0 + z1) * 0.5), Vector3(0.05, 1.1, z1 - z0), INKS[(int(w * 7.0) + 2) % 7] * 0.7, false)
			k.box("paint", Vector3(x, 1.12, (z0 + z1) * 0.5), Vector3(0.09, 0.07, z1 - z0), Kit.WOOD, false)
			for i in int((z1 - z0) / 1.7):
				var p := Vector3(x, 2.05 + (i % 3) * 0.16, z0 + 1.2 + i * 1.7)
				k.box("paint", p, Vector3(0.08, 0.8, 0.62 + (i % 2) * 0.4), [Kit.DARK, GOLD * 0.6][i % 2], false)
				k.box("paint", p - Vector3(side * 0.045, 0, 0), Vector3(0.02, 0.62, 0.46 + (i % 2) * 0.4), INKS[(i * 3 + int(side)) % 7].lerp(PALE, 0.35), false)
				k.box("paint", p - Vector3(side * 0.06, 0.05, 0), Vector3(0.012, 0.3, 0.24), INKS[(i * 5 + 1) % 7], false, Vector3(0.5 + i, 0, 0))
	k.box("paint", Vector3(0, 0.05, z1 - 0.6), Vector3(1.7, 0.02, 1.0), INKS[int(w * 3.0) % 7] * 0.6, false)
	k.drum("concrete", Vector3(x1 - 0.6, 0.03, z1 - 0.5), 0.2, 0.3, 0.5, Color(0.46, 0.30, 0.22), true, 8)
	for i in 7: k.box("leaf", Vector3(x1 - 0.6 + cos(i) * 0.2, 0.8 + i * 0.13, z1 - 0.5 + sin(i) * 0.2), Vector3(0.5, 0.06, 0.2), Places.LEAF, false, Vector3(0.5, i * 1.3, 0.4))
	if kind in ["diner", "ramen", "bar"]:
		for i in maxi(1, int(w / 4.2)):
			for j in 2:
				var p := Vector3(x0 + w * (i + 0.5) / maxi(1, int(w / 4.2)), 0, z0 + 5.2 + j * 2.7)
				if p.z < z1 - 3.4 and absf(p.x) > 1.5: table(k, p.x, p.z)
		for i in maxi(2, int(w / 3.0)): k.lit(Vector3(x0 + w * (i + 0.5) / maxi(2, int(w / 3.0)), 2.7, z0 + 2.2), Vector3(0.34, 0.2, 0.34), GOLD, 1.2)
	match kind:
		"diner":
			counter(k, cx, z0 + 2.0, w - 3.0, Color(0.62, 0.12, 0.12), true)
			shelf(k, cx, z0 + 0.2, w - 2.0, 0)
			for i in int(w / 3.4):
				var x := x0 + 1.7 + i * 3.4
				if absf(x) < 1.6: continue
				booth(k, x, z1 - 2.0, Color(0.62, 0.12, 0.12))
			k.box("paint", Vector3(x0 + 0.5, 0.8, z1 - 5.0), Vector3(0.7, 1.6, 1.0), INKS[2])
			k.lit(Vector3(x0 + 0.88, 1.0, z1 - 5.0), Vector3(0.04, 0.9, 0.7), Color(1.0, 0.5, 0.7), 1.0)
		"ramen":
			counter(k, cx, z0 + 2.4, w - 2.4, Color(0.34, 0.18, 0.10), true)
			for i in 5: k.box("paint", Vector3(x0 + 1.2 + i * (w - 2.4) / 4.0, 2.7, z0 + 2.6), Vector3(0.9, 0.7, 0.03), Color(0.10, 0.14, 0.32), false)
			for i in 3:
				k.drum("metal", Vector3(cx - 1.4 + i * 1.4, 1.0, z0 + 0.7), 0.4, 0.4, 0.6, Kit.STEEL, false, 12)
				k.box("glass", Vector3(cx - 1.4 + i * 1.4, 2.1, z0 + 0.7), Vector3(0.5, 0.9, 0.5), Color(0.9, 0.9, 0.9), false, Vector3(0.3, i, 0.2))
			for i in 2: table(k, x0 + 2.0 + i * (w - 4.0), z1 - 2.6)
			for i in 4: k.lit(Vector3(x0 + 1.5 + i * (w - 3.0) / 3.0, 3.3, z1 - 0.6), Vector3(0.4, 0.55, 0.4), Color(1.0, 0.25, 0.12), 1.1)
		"bar":
			counter(k, cx, z0 + 2.2, w - 3.0, Color(0.30, 0.15, 0.08), true)
			shelf(k, cx, z0 + 0.2, w - 2.0, 1)
			k.lit(Vector3(cx, 1.2, z0 + 0.12), Vector3(w - 2.0, 2.4, 0.04), Color(1.0, 0.55, 0.25), 0.35)
			k.box("paint", Vector3(x0 + 2.4, 0.78, z1 - 3.0), Vector3(1.5, 0.16, 2.7), Kit.WOOD * 0.7)
			k.box("paint", Vector3(x0 + 2.4, 0.87, z1 - 3.0), Vector3(1.3, 0.03, 2.5), Color(0.06, 0.34, 0.20), false)
			for i in 9: k.drum("paint", Vector3(x0 + 2.0 + (i % 3) * 0.3, 0.885, z1 - 3.8 + (i * 5 % 9) * 0.2), 0.035, 0.035, 0.06, INKS[i % 7], false, 6)
			table(k, x1 - 1.8, z1 - 2.0)
			k.words("NO SINGING", Vector3(cx, 3.6, z0 + 0.1), 0, 0.3, GOLD)
		"records":
			for j in 3:
				for side in [-1.0, 1.0]:
					var x: float = cx + side * w * 0.25
					var z := z0 + 2.2 + j * 2.7
					if z > z1 - 1.4: continue
					k.box("paint", Vector3(x, 0.45, z), Vector3(w * 0.34, 0.9, 0.9), Kit.WOOD * 0.8)
					for i in int(w * 0.34 / 0.14): k.box("paint", Vector3(x - w * 0.17 + 0.1 + i * 0.14, 1.02, z), Vector3(0.05, 0.34, 0.7), INKS[(i * 3 + j) % 7], false, Vector3(0, 0, 0.25))
			covers(k, cx, z0 + 0.06, w - 1.5, 0.0)
			counter(k, x1 - 1.6, z1 - 1.4, 2.2, Kit.WOOD * 0.6, false)
		"books":
			for x in [x0 + 0.3, x1 - 0.3]: stack(k, x, (z0 + z1) * 0.5, z1 - z0 - 2.0, PI / 2)
			for j in 2: stack(k, cx + (j * 2.0 - 1.0) * w * 0.2, z0 + 3.6, 4.6, PI / 2)
			stack(k, cx, z0 + 0.3, w - 2.0, 0.0)
			counter(k, x0 + 2.0, z1 - 1.5, 2.0, Kit.WOOD * 0.6, false)
			table(k, x1 - 2.0, z1 - 1.8)
		"arcade":
			for i in int(w / 1.3): cabinet(k, x0 + 0.8 + i * 1.3, z0 + 0.6, 0.0, i)
			for i in int((z1 - z0 - 3.0) / 1.3):
				cabinet(k, x0 + 0.6, z0 + 2.6 + i * 1.3, PI / 2, i + 3)
				cabinet(k, x1 - 0.6, z0 + 2.6 + i * 1.3, -PI / 2, i + 5)
			k.box("paint", Vector3(cx, 0.42, z0 + 5.0), Vector3(1.3, 0.84, 2.4), INKS[1])      # air hockey
			k.lit(Vector3(cx, 0.86, z0 + 5.0), Vector3(1.1, 0.03, 2.2), Color(0.7, 0.9, 1.0), 0.6)
			for i in 6: k.box("paint", Vector3(x0 + 1.5 + i * (w - 3.0) / 5.0, 0.045, z0 + 3.0 + (i % 3) * 1.8), Vector3(0.6, 0.012, 0.6), INKS[i % 7], false, Vector3(0, i, 0))
		"laundry":
			for side in [-1.0, 1.0]:
				for i in int((z1 - z0 - 1.6) / 0.95):
					var p := Vector3(x0 + 0.45 if side < 0 else x1 - 0.45, 0, z0 + 1.0 + i * 0.95)
					k.box("paint", p + Vector3.UP * 0.5, Vector3(0.8, 1.0, 0.86), Color(0.82, 0.83, 0.82))
					for y in [0.5, 1.55]:
						if y > 1.0: k.box("paint", p + Vector3.UP * 1.5, Vector3(0.8, 0.95, 0.86), Color(0.74, 0.77, 0.78), false)
						k.tube("metal", p + Vector3(-side * 0.40, y, 0), p + Vector3(-side * 0.44, y, 0), 0.3, Kit.STEEL, false, 14)
						k.tube("paint", p + Vector3(-side * 0.44, y, 0), p + Vector3(-side * 0.45, y, 0), 0.23, INKS[(i + int(y)) % 7] * 0.6, false, 12)
			for i in 2: k.seat(Vector3(cx, 0.04, z0 + 3.0 + i * 3.2), 0, 1 - i)
			k.drum("paint", Vector3(cx + 1.8, 0.04, z0 + 4.4), 0.26, 0.36, 0.5, Color(0.30, 0.44, 0.60), true, 8)
			k.words("PLEASE CHECK YOUR POCKETS", Vector3(cx, 3.2, z0 + 0.06), 0, 0.26, INKS[1])
		"barber":
			for i in int((z1 - z0 - 1.5) / 2.2):
				var p := Vector3(x0 + 1.6, 0, z0 + 1.5 + i * 2.2)
				k.drum("metal", p, 0.3, 0.12, 0.5, Kit.STEEL, true, 10)
				k.box("paint", p + Vector3.UP * 0.6, Vector3(0.62, 0.18, 0.6), Color(0.46, 0.08, 0.08), false)
				k.box("paint", p + Vector3(0.3, 1.05, 0), Vector3(0.14, 0.9, 0.56), Color(0.46, 0.08, 0.08), false, Vector3(0, 0, -0.12))
				k.box("glass", Vector3(x0 + 0.04, 1.9, p.z), Vector3(0.04, 1.4, 1.3), Color(0.8, 0.9, 0.95), false)
				k.lit(Vector3(x0 + 0.05, 2.7, p.z), Vector3(0.08, 0.1, 1.3), ceiling, 1.2)
				k.box("paint", Vector3(x0 + 0.25, 0.9, p.z), Vector3(0.45, 0.06, 1.4), PALE, false)
				if i % 2 == 0: k.person("idle", p + Vector3(0.9, 0.03, 0.2), -PI / 2)
			for i in 3: k.seat(Vector3(x1 - 0.5, 0.04, z0 + 2.0 + i * 2.6), -PI / 2, i % 2)
			covers(k, cx, z0 + 0.06, w - 2.0, 0.4)
		"gym":
			k.box("concrete", Vector3(cx, 0.35, z0 + 3.4), Vector3(5.0, 0.7, 5.0), Color(0.24, 0.26, 0.34))
			for sx in [-2.3, 2.3]:
				for sz in [-2.3, 2.3]: k.tube("metal", Vector3(cx + sx, 0.7, z0 + 3.4 + sz), Vector3(cx + sx, 2.1, z0 + 3.4 + sz), 0.07, INKS[0], true, 7)
			for y in [1.1, 1.5, 1.9]:
				for d in [-2.3, 2.3]:
					k.tube("paint", Vector3(cx - 2.3, y, z0 + 3.4 + d), Vector3(cx + 2.3, y, z0 + 3.4 + d), 0.03, PALE, false, 5)
					k.tube("paint", Vector3(cx + d, y, z0 + 1.1), Vector3(cx + d, y, z0 + 5.7), 0.03, PALE, false, 5)
			for i in 2: k.person("dance", Vector3(cx - 0.7 + i * 1.4, 0.72, z0 + 3.4), PI / 2 - i * PI)
			for i in 3:
				var x := x0 + 1.2 + i * 1.0
				k.tube("metal", Vector3(x, 2.6, z1 - 1.4), Vector3(x, H, z1 - 1.4), 0.02, Kit.DARK, false, 4)
				k.drum("paint", Vector3(x, 1.3, z1 - 1.4), 0.2, 0.2, 1.3, INKS[(i * 2) % 7], true, 10)
			for i in 6: k.drum("metal", Vector3(x1 - 0.7, 0.05 + (i % 3) * 0.5, z1 - 1.0 - (i / 3) * 1.1), 0.22, 0.22, 0.14, Kit.DARK, false, 10)
		"gallery":
			for wall in 3:
				for i in 3:
					var yaw: float = [0.0, PI / 2, -PI / 2][wall]
					var p: Vector3 = [Vector3(x0 + w * (i + 0.5) / 3.0, 1.9, z0 + 0.05), Vector3(x0 + 0.05, 1.9, z0 + 2.0 + i * 3.0), Vector3(x1 - 0.05, 1.9, z0 + 2.0 + i * 3.0)][wall]
					if p.z > z1 - 1.2: continue
					var b := Basis(Vector3.UP, yaw)
					k.box("paint", p, Vector3(1.8, 1.8, 0.08), Color(0.10, 0.10, 0.11), false, Vector3(0, yaw, 0))
					for q in 5: k.box("paint", p + b * Vector3(sin(q * 2.0 + i) * 0.4, cos(q * 1.4 + wall) * 0.4, 0.05 + q * 0.008), Vector3(0.9 - q * 0.12, 0.5 + (q % 2) * 0.4, 0.012), INKS[(q * 2 + i + wall * 3) % 7], false, Vector3(0, yaw, 0))
					k.lit(p + b * Vector3(0, 1.2, 0.3), Vector3(0.9, 0.06, 0.1), ceiling, 1.2, Vector3(0, yaw, 0))
			var keep_ := k.frame
			k.frame = keep_ * Transform3D(Basis(), Vector3(cx, 0.04, z0 + 4.6))
			Life.sculpture(k)
			k.frame = keep_
	for i in 4: k.person("idle", Vector3(k.rng.randf_range(x0 + 1.4, x1 - 1.4), 0.04, k.rng.randf_range(z0 + 3.2, z1 - 0.9)), k.rng.randf() * TAU)

static func counter(k: Kit, x: float, z: float, long: float, col: Color, stools: bool) -> void:
	k.box("paint", Vector3(x, 0.52, z), Vector3(long, 1.04, 0.6), col)
	k.box("paint", Vector3(x, 1.07, z), Vector3(long + 0.16, 0.07, 0.76), PALE * 0.9, false)
	k.box("paint", Vector3(x - long * 0.3, 1.25, z), Vector3(0.4, 0.3, 0.36), Kit.DARK, false)
	k.person("idle", Vector3(x + long * 0.15, 0.04, z - 0.8), 0)
	if not stools: return
	for i in int(long / 1.1):
		var p := Vector3(x - long * 0.5 + 0.6 + i * 1.1, 0.04, z + 0.85)
		k.tube("metal", p, p + Vector3.UP * 0.66, 0.05, Kit.STEEL, false, 6)
		k.drum("paint", p + Vector3.UP * 0.64, 0.2, 0.2, 0.1, col, false, 10)
		if k.rng.randf() < 0.35: k.sitter(p + Vector3.UP * 0.74, PI, 0.7, 0.18)
		if i % 2: k.drum("paint", Vector3(p.x, 1.11, z + 0.12), 0.11, 0.15, 0.06, INKS[i % 7], false, 8)

static func shelf(k: Kit, x: float, z: float, long: float, _n: int) -> void:
	for y in [1.5, 2.05, 2.6]:
		k.box("paint", Vector3(x, y, z), Vector3(long, 0.05, 0.34), Kit.WOOD * 0.7, false)
		for i in int(long / 0.26): k.drum("paint", Vector3(x - long * 0.5 + 0.2 + i * 0.26, y + 0.03, z), 0.05, 0.025, 0.24 + (i % 3) * 0.06, INKS[(i * 3 + int(y * 2)) % 7], false, 6)

static func booth(k: Kit, x: float, z: float, col: Color) -> void:
	k.box("paint", Vector3(x, 0.74, z), Vector3(1.0, 0.06, 1.3), PALE)
	k.tube("metal", Vector3(x, 0, z), Vector3(x, 0.74, z), 0.06, Kit.STEEL, false, 6)
	for i in 2: k.drum("paint", Vector3(x - 0.2 + i * 0.4, 0.77, z - 0.3 + i * 0.5), 0.13, 0.15, 0.03, Color(0.9, 0.9, 0.88), false, 10)
	for s in [-1.0, 1.0]:
		k.box("paint", Vector3(x + s * 0.95, 0.24, z), Vector3(0.5, 0.48, 1.3), col)
		k.box("paint", Vector3(x + s * 1.24, 0.75, z), Vector3(0.12, 0.9, 1.3), col, false)
		if k.rng.randf() < 0.5: k.sitter(Vector3(x + s * 0.95, 0.49, z), -s * PI / 2, 0.48, 0.2)

static func table(k: Kit, x: float, z: float) -> void:
	k.drum("paint", Vector3(x, 0.72, z), 0.5, 0.5, 0.05, Kit.WOOD, true, 12)
	k.tube("metal", Vector3(x, 0, z), Vector3(x, 0.72, z), 0.05, Kit.DARK, false, 6)
	for i in 3:
		var a := i * TAU / 3.0
		var p := Vector3(x + cos(a) * 0.85, 0, z + sin(a) * 0.85)
		k.box("paint", p + Vector3.UP * 0.44, Vector3(0.4, 0.06, 0.4), Kit.WOOD, false, Vector3(0, -a, 0))
		k.box("metal", p + Vector3.UP * 0.21, Vector3(0.28, 0.42, 0.28), Kit.DARK, false)
		if k.rng.randf() < 0.5: k.sitter(p + Vector3.UP * 0.47, atan2(-cos(a), -sin(a)), 0.47, 0.18)

static func stack(k: Kit, x: float, z: float, long: float, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.box("paint", Vector3(x, 1.25, z), Vector3(long, 2.5, 0.12), Kit.WOOD * 0.6, true, Vector3(0, yaw, 0))
	for row in 5:
		for face in [-1.0, 1.0]:
			k.box("paint", Vector3(x, 0.2 + row * 0.48, z) + b * Vector3(0, 0, face * 0.16), Vector3(long, 0.04, 0.24), Kit.WOOD * 0.7, false, Vector3(0, yaw, 0))
			var u := -long * 0.5 + 0.1
			var i := row * 3
			while u < long * 0.5 - 0.3:      # a run of one colour at a time
				var run := k.rng.randf_range(0.12, 0.5)
				k.box("paint", Vector3(x, 0.2 + row * 0.48 + 0.17 + (i % 3) * 0.02, z) + b * Vector3(u + run * 0.5, 0, face * 0.17), Vector3(run * 0.94, 0.30 + (i % 3) * 0.04, 0.18), INKS[(i * 5 + row) % 7].lerp(Kit.WOOD, 0.25), false, Vector3(0, yaw, 0))
				u += run
				i += 1

static func covers(k: Kit, x: float, z: float, long: float, up: float) -> void:
	for i in int(long / 0.75):
		for row in 2:
			var p := Vector3(x - long * 0.5 + 0.4 + i * 0.75, 2.0 + up + row * 0.75, z)
			k.box("paint", p, Vector3(0.62, 0.62, 0.03), INKS[(i * 3 + row * 2) % 7], false)
			k.tube("paint", p + Vector3(0, 0, 0.01), p + Vector3(0, 0, 0.03), 0.10 + (i + row) % 3 * 0.06, INKS[(i * 3 + row * 2 + 3) % 7].lerp(PALE, 0.4), false, 9)

static func cabinet(k: Kit, x: float, z: float, yaw: float, n: int) -> void:
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	var p := Vector3(x, 0.03, z)
	var col: Color = INKS[n % 7]
	k.box("paint", p + Vector3.UP * 0.5, Vector3(0.78, 1.0, 0.8), col, true, t)
	k.box("paint", p + b * Vector3(0, 1.4, -0.16), Vector3(0.78, 0.8, 0.5), col, false, t)
	k.lit(p + b * Vector3(0, 1.38, 0.12), Vector3(0.6, 0.5, 0.03), [Color(0.3, 0.9, 1.0), Color(1.0, 0.4, 0.7), Color(0.5, 1.0, 0.5), Color(1.0, 0.8, 0.3)][n % 4], 0.9, Vector3(-0.2, yaw, 0))
	k.lit(p + b * Vector3(0, 1.92, 0.0), Vector3(0.76, 0.22, 0.6), [Color(1.0, 0.5, 0.3), Color(0.6, 0.4, 1.0), Color(1.0, 0.9, 0.5)][n % 3], 0.9, t)
	k.box("paint", p + b * Vector3(0, 1.03, 0.3), Vector3(0.76, 0.06, 0.34), Kit.DARK, false, t)
	if n % 3 == 0: k.person("idle", p + b * Vector3(0, 0, 0.95), yaw + PI)
