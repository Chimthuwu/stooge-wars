extends RefCounted
# The new quarters' own places. A lot function takes (kit, wide, deep, number) with its front at +z,
# like Redline's and Midnight's; a place takes the block it stands on, in the world's metres.
const Kit := preload("res://metro/street_kit.gd")
const Fighter := preload("res://fighter.gd")
const Red := preload("res://vault/redline_blocks.gd")
const Night := preload("res://vault/midnight_blocks.gd")
const Shores := preload("res://vault/neon_shores.gd")
const MODELS := "res://art/metro/%s.glb"
const BOATS := "res://art/neon/boats/%s.glb"

const LIME := Color(0.66, 0.62, 0.54)
const CREAM := Color(0.72, 0.66, 0.55)
const SLATE := Color(0.20, 0.22, 0.26)
const COPPER := Color(0.20, 0.44, 0.38)
const GOLD := Color(1.0, 0.80, 0.46)
const LEAF := Color(0.19, 0.38, 0.16)
const BLOSSOM := Color(0.60, 0.32, 0.40)
const FLOWERS := [Color(0.72, 0.12, 0.16), Color(0.82, 0.58, 0.10), Color(0.60, 0.22, 0.58), Color(0.80, 0.76, 0.70)]
const PLASTER := [Color(0.72, 0.54, 0.38), Color(0.68, 0.42, 0.34), Color(0.70, 0.64, 0.50), Color(0.46, 0.54, 0.50), Color(0.58, 0.48, 0.56), Color(0.74, 0.60, 0.34)]
const PASTEL := [Color(0.76, 0.50, 0.50), Color(0.46, 0.66, 0.66), Color(0.78, 0.68, 0.46), Color(0.58, 0.56, 0.74), Color(0.52, 0.70, 0.54), Color(0.80, 0.76, 0.70)]
const SHOPS := ["THE BLUE KETTLE", "MOTH & SON", "LAMPLIGHT BOOKS", "OLD TOWN BAKERY", "THE CROOKED PINT", "CLOCKMENDER", "FERN & FIG", "TINKER'S", "PICKLE ROW", "THE LONG SPOON", "VELVET RECORDS", "GOOSE & GHERKIN"]
const SEASIDE := ["CHIPS", "SEA VIEW HOTEL", "ROCK SHOP", "GELATO", "THE ANCHOR", "BINGO", "SURF HIRE", "OYSTER BAR", "SUNNY'S", "THE GULL", "DONUTS", "TIKI ROOM"]

static func _centre(k: Kit, r: Rect2, yaw := 0.0) -> void:
	k.at(r.get_center().x, 0.03, r.get_center().y, yaw)

# One of the bought-in little buildings, blown up to stand beside the rest.
static func model(k: Kit, name: String, x: float, z: float, yaw: float, scale: float, size: Vector3) -> void:
	var at: Vector3 = k.frame * Vector3(x, 0.02, z)
	var turn: float = k.frame.basis.get_euler().y + yaw
	k.kit._place(MODELS % name, at, turn + PI, scale)
	k._solid_box(Vector3(x, size.y * scale * 0.5, z), size * scale, Vector3(0, yaw, 0))

static func boat(k: Kit, name: String, where: Vector3, yaw: float, scale: float, hull: Vector3) -> void:
	k.kit._place(BOATS % name, k.frame * where, k.frame.basis.get_euler().y + yaw, scale)
	k._solid_box(where + Vector3.UP * hull.y * 0.5, hull, Vector3(0, yaw, 0))

static func palm(k: Kit, x: float, z: float, n: int, size := 0.9) -> void:
	Shores.palm(k.s, k.kit, k.frame * Vector3(x, 0, z), n, size)

# A pitched roof: two slopes and their gables, the ridge along x.
static func pitched(k: Kit, x0: float, x1: float, z0: float, z1: float, y: float, rise: float, col: Color, gable: Color, over := 0.45) -> void:
	var mid := (z0 + z1) * 0.5
	var run := (z1 - z0) * 0.5 + over
	var tilt := atan2(rise, (z1 - z0) * 0.5)
	var long := run / cos(tilt)
	for side in [-1.0, 1.0]:
		var c := Vector3((x0 + x1) * 0.5, y + rise - sin(tilt) * long * 0.5 + 0.08, mid + side * cos(tilt) * long * 0.5)
		k.box("paint", c, Vector3(x1 - x0 + over, 0.18, long), col, true, Vector3(side * tilt, 0, 0))
	var steps := 7
	for i in steps:
		var h := rise / steps
		var deep := (z1 - z0) * (1.0 - (i + 0.5) / steps)
		k.box("concrete", Vector3((x0 + x1) * 0.5, y + (i + 0.5) * h, mid), Vector3(x1 - x0 - 0.1, h + 0.02, deep), gable, false)
	k.tube("paint", Vector3(x0 - 0.2, y + rise + 0.12, mid), Vector3(x1 + 0.2, y + rise + 0.12, mid), 0.13, col * 0.7, false, 6)

static func steps(k: Kit, x0: float, x1: float, z: float, count: int, rise := 0.22, tread := 0.55) -> void:
	# Up towards -z from z; the last step's top is count * rise.
	for i in count:
		k.box("concrete", Vector3((x0 + x1) * 0.5, (i + 1) * rise * 0.5, z - (i + 0.5) * tread), Vector3(x1 - x0, (i + 1) * rise, tread), LIME * (0.92 + 0.02 * (i % 3)), false)
	k.ramp("concrete", Vector3((x0 + x1) * 0.5, -0.06, z + 0.3), Vector3((x0 + x1) * 0.5, count * rise - 0.02, z - count * tread), x1 - x0, LIME * 0.94)

static func column(k: Kit, x: float, z: float, y: float, high: float, r: float, col := LIME) -> void:
	k.box("concrete", Vector3(x, y + 0.2, z), Vector3(r * 2.8, 0.4, r * 2.8), col * 0.94, false)
	k.drum("concrete", Vector3(x, y + 0.4, z), r, r * 0.84, high - 0.9, col, true, 12)
	k.box("concrete", Vector3(x, y + high - 0.25, z), Vector3(r * 2.7, 0.5, r * 2.7), col * 1.03, false)

static func dome(k: Kit, where: Vector3, r: float, col: Color, sides := 20) -> void:
	for i in 7:
		var a := i / 7.0 * PI * 0.5
		var b := (i + 1) / 7.0 * PI * 0.5
		k.drum("paint", where + Vector3.UP * sin(a) * r, cos(a) * r, maxf(cos(b) * r, 0.05), (sin(b) - sin(a)) * r, col * (0.92 + 0.03 * (i % 3)), i < 5, sides)
	for i in 10:
		var d := Vector3(cos(TAU * i / 10.0), 0, sin(TAU * i / 10.0))
		for j in 4:
			var a := j / 4.0 * PI * 0.5
			var b := (j + 1) / 4.0 * PI * 0.5
			k.tube("paint", where + (d * cos(a) + Vector3.UP * sin(a)) * (r + 0.1), where + (d * cos(b) + Vector3.UP * sin(b)) * (r + 0.1), 0.10, col * 1.25, false, 4)

static func bed(k: Kit, x: float, z: float, w: float, d: float, n: int) -> void:
	k.box("concrete", Vector3(x, 0.2, z), Vector3(w, 0.4, d), LIME * 0.85)
	k.box("paint", Vector3(x, 0.42, z), Vector3(w - 0.4, 0.06, d - 0.4), Color(0.13, 0.09, 0.06), false)
	for i in int(w * d * 0.9):
		var p := Vector3(x + k.rng.randf_range(-0.5, 0.5) * (w - 0.8), 0.5, z + k.rng.randf_range(-0.5, 0.5) * (d - 0.8))
		k.box("leaf", p, Vector3(0.34, 0.30, 0.34), LEAF * k.rng.randf_range(0.8, 1.3), false, Vector3(0, i, 0))
		if i % 2 == 0: k.box("leaf", p + Vector3.UP * 0.22, Vector3(0.18, 0.14, 0.18), FLOWERS[(n + i / 5) % 4], false, Vector3(0.3, i, 0))

static func fountain(k: Kit, x: float, z: float, r: float) -> void:
	k.drum("concrete", Vector3(x, 0, z), r + 0.5, r + 0.4, 0.55, LIME, true, 24)
	k.drum("water", Vector3(x, 0.5, z), r, r, 0.08, Color(0.12, 0.34, 0.40), false, 24)
	k.drum("concrete", Vector3(x, 0.4, z), r * 0.16, r * 0.11, r * 0.42, LIME, true, 12)
	k.drum("concrete", Vector3(x, r * 0.42 + 0.35, z), r * 0.12, r * 0.44, 0.35, LIME * 1.05, true, 18)
	k.drum("concrete", Vector3(x, r * 0.42 + 0.6, z), r * 0.08, r * 0.05, r * 0.3, LIME, false, 10)
	k.drum("concrete", Vector3(x, r * 0.72 + 0.6, z), r * 0.06, r * 0.22, 0.25, LIME * 1.05, false, 14)
	for i in 10:
		var d := Vector3(cos(TAU * i / 10.0), 0, sin(TAU * i / 10.0))
		var last := Vector3(x, r * 0.42 + 0.75, z) + d * r * 0.42
		for j in range(1, 5):
			var t := j / 4.0
			var next := Vector3(x, lerpf(r * 0.42 + 0.75, 0.55, t * t), z) + d * r * lerpf(0.42, 0.74, t)
			k.tube("glass", last, next, 0.06, Color(0.75, 0.92, 1.0), false, 4)
			last = next
		k.lit(Vector3(x, 0.62, z) + d * r * 0.86, Vector3(0.2, 0.05, 0.2), Color(0.5, 0.85, 1.0), 0.9)

static func parasol(k: Kit, x: float, z: float, col: Color, seats := true) -> void:
	k.tube("metal", Vector3(x, 0, z), Vector3(x, 2.5, z), 0.035, Kit.STEEL, false, 5)
	k.drum("paint", Vector3(x, 2.25, z), 1.45, 0.08, 0.5, col, false, 8)
	if not seats: return
	k.drum("paint", Vector3(x, 0.7, z), 0.5, 0.5, 0.05, Color(0.8, 0.78, 0.74), true, 10)
	for i in 3:
		var a := TAU * i / 3.0 + x
		var p := Vector3(x + cos(a) * 0.95, 0, z + sin(a) * 0.95)
		k.box("paint", p + Vector3.UP * 0.44, Vector3(0.42, 0.06, 0.42), Kit.WOOD, false)
		k.box("metal", p + Vector3.UP * 0.21, Vector3(0.3, 0.42, 0.3), Kit.DARK, false)
		if k.rng.randf() < 0.5: k.sitter(p + Vector3.UP * 0.47, atan2(cos(a), sin(a)), 0.47, 0.2)

static func bulbs(k: Kit, a: Vector3, b: Vector3, sag := 0.8) -> void:
	var n := maxi(4, int(a.distance_to(b) / 1.6))
	var last := a
	for i in range(1, n + 1):
		var t := float(i) / n
		var p := a.lerp(b, t) - Vector3.UP * sin(t * PI) * sag
		k.tube("metal", last, p, 0.015, Kit.DARK, false, 3)
		if i < n: k.lit(p - Vector3.UP * 0.1, Vector3(0.13, 0.16, 0.13), [GOLD, Color(1.0, 0.45, 0.35), Color(0.5, 0.9, 0.7), GOLD][i % 4], 1.3)
		last = p

static func stroller(k: Kit, a: Vector3, b: Vector3) -> void: k.person("walk", a, 0.0, b)

# ------------------------------------------------------------------ lots

# Old Town: narrow plastered houses under steep roofs, a shop at the foot, a dormer, a hanging sign.
static func old_house(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.12
	var hz := d * 0.5 - 1.0
	var paint: Color = PLASTER[n % 6]
	var beam := Color(0.16, 0.10, 0.07)
	var floors := 2 + (n * 7 + int(w)) % 3
	var high := 4.0 + floors * 3.2
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, Kit.PAVING, Color(0.48, 0.44, 0.40))
	k.mass(-hx, hx, -hz, hz, 0, 4.0, [Kit.PLAIN, Kit.PLAIN_BRICK, Kit.PLAIN_BRICK, Kit.PLAIN_BRICK], paint * 0.7)
	var jetty := 0.45 if n % 3 else 0.0      # the upper floors lean out over the street
	k.mass(-hx, hx, -hz, hz + jetty, 4.0, floors * 3.2, [Kit.FLATS, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], paint)
	pitched(k, -hx, hx, -hz, hz + jetty, high, minf(hz * 0.95, 5.5), [Color(0.40, 0.17, 0.11), SLATE, Color(0.46, 0.22, 0.12)][n % 3], paint)
	k.shop(-hx + 0.3, hx - (1.8 if w > 9.0 else 0.3), hz, SHOPS[(n * 5) % 12], [GOLD, Color(0.95, 0.42, 0.30), Color(0.5, 0.85, 0.72)][n % 3])
	if w > 9.0: k.box("paint", Vector3(hx - 0.95, 1.15, hz + 0.05), Vector3(1.1, 2.3, 0.12), [COPPER, Color(0.42, 0.08, 0.08), Color(0.10, 0.18, 0.34)][n % 3], false)
	var face := hz + jetty + 0.05
	if n % 2 == 0:      # timbers
		for i in floors + 1: k.box("paint", Vector3(0, 4.0 + i * 3.2, face), Vector3(hx * 2.0, 0.24, 0.12), beam, false)
		for i in int(hx * 2.0 / 2.6) + 1: k.box("paint", Vector3(-hx + 0.12 + i * (hx * 2.0 - 0.24) / int(hx * 2.0 / 2.6), 4.0 + floors * 1.6, face), Vector3(0.2, floors * 3.2, 0.12), beam, false)
	else:               # window boxes
		for f in floors:
			for i in int(hx * 2.0 / 3.2):
				var x := -hx + 1.6 + i * 3.2
				k.box("paint", Vector3(x, 4.5 + f * 3.2, face + 0.18), Vector3(1.3, 0.22, 0.34), beam, false)
				k.box("leaf", Vector3(x, 4.72 + f * 3.2, face + 0.2), Vector3(1.2, 0.26, 0.36), FLOWERS[(n + i + f) % 4], false)
	k.box("paint", Vector3(hx * 0.3, high + 1.2, hz * 0.55), Vector3(1.7, 1.9, 2.2), paint * 0.9, false)
	k.lit(Vector3(hx * 0.3, high + 1.3, hz * 0.55 + 1.12), Vector3(0.9, 1.1, 0.05), GOLD, 0.7)
	k.box("concrete", Vector3(-hx * 0.6, high + 3.4, -hz * 0.35), Vector3(1.0, 6.2, 1.0), Color(0.40, 0.22, 0.17))
	for i in 2: k.drum("paint", Vector3(-hx * 0.6 - 0.22 + i * 0.44, high + 6.5, -hz * 0.35), 0.14, 0.11, 0.55, Color(0.50, 0.24, 0.15), false, 7)
	k.tube("metal", Vector3(-hx + 0.5, 4.3, hz), Vector3(-hx + 0.5, 4.3, hz + 1.5), 0.04, Kit.DARK, false, 5)
	k.box("paint", Vector3(-hx + 0.5, 3.75, hz + 1.0), Vector3(0.07, 0.8, 0.8), PLASTER[(n + 2) % 6] * 0.8, false)
	k.lamp(Vector3(hx - 0.3, 0, hz + 0.8), 0.4, 0.0, true, 3.6) if n % 3 == 0 else k.bin(Vector3(hx - 0.4, 0, hz + 0.6))

# The Front: tall painted boarding houses with bay windows, verandas and lights along the top.
static func seaside(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.15
	var hz := d * 0.5 - 1.6
	var paint: Color = PASTEL[n % 6]
	var white := Color(0.80, 0.78, 0.74)
	var floors := 2 + n % 3
	var high := 4.2 + floors * 3.2
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, Kit.TILES, Color(0.62, 0.58, 0.54))
	k.mass(-hx, hx, -hz, hz, 0, 4.2, [Kit.PLAIN, Kit.FLATS, Kit.FLATS, Kit.FLATS], white * 0.8)
	k.mass(-hx, hx, -hz, hz, 4.2, floors * 3.2, Kit.FLATS, paint)
	k.shop(-hx + 0.3, hx - 0.3, hz, SEASIDE[(n * 5) % 12], [Color(1.0, 0.42, 0.62), Color(0.35, 0.9, 0.95), Color(1.0, 0.76, 0.3)][n % 3])
	k.cornice(-hx, hx, hz, 4.3, white, 0.9)
	k.cornice(-hx, hx, hz, high - 0.05, white, 0.6)
	k.parapet(-hx, hx, -hz, hz, high, white)
	for i in maxi(1, int(hx / 3.0)):      # bays
		var x := -hx + hx * 2.0 * (i + 0.5) / maxi(1, int(hx / 3.0))
		k.mass(x - 1.35, x + 1.35, hz - 0.1, hz + 0.9, 4.4, floors * 3.2 - 0.6, Kit.GLASS, white, white, false)
		k.drum("paint", Vector3(x, high - 0.2, hz + 0.1), 1.7, 0.1, 1.5, paint * 0.7, false, 6)
	for i in int(hx * 2.0 / 0.9): k.lit(Vector3(-hx + 0.45 + i * 0.9, high + 0.95, hz), Vector3(0.14, 0.14, 0.14), [GOLD, Color(1.0, 0.4, 0.5), Color(0.4, 0.8, 1.0)][i % 3], 1.3)
	k.roof_gear(-hx, hx, -hz, hz - 2.0, high, false)
	if n % 3 == 0: k.roof_sign(SEASIDE[(n * 5 + 1) % 12], 0, high + 0.5, hz - 0.9, hx * 1.7, 1.2, Color(1.0, 0.5, 0.65))
	if n % 2: parasol(k, hx * 0.5, hz + 1.0, PASTEL[(n + 3) % 6], false)

# Palmgrove: a white house in its own garden, with a pool, a palm and a car on the drive.
static func villa(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	var m := -1.0 if n % 2 else 1.0
	var white: Color = [Color(0.80, 0.78, 0.74), Color(0.78, 0.66, 0.56), Color(0.72, 0.76, 0.76)][n % 3]
	k.floor_(-hx, hx, -hz, hz, Kit.GRASS, Color(0.24, 0.44, 0.19))
	k.box("concrete", Vector3(-hx + 0.2, 0.75, 0), Vector3(0.3, 1.5, d), white * 0.9)
	var back := -hz + 2.0
	var deep := minf(d * 0.42, 13.0)
	var wide := minf(w - 5.0, 20.0)
	k.mass(-wide * 0.5, wide * 0.5, back, back + deep, 0, 3.6, [Kit.GLASS, Kit.RIBBON, Kit.PLAIN, Kit.RIBBON], white)
	k.mass(m * wide * 0.08 - wide * 0.34, m * wide * 0.08 + wide * 0.34, back + 0.6, back + deep + 1.6, 3.9, 3.4, [Kit.GLASS, Kit.PLAIN, Kit.RIBBON, Kit.PLAIN], white)
	k.box("concrete", Vector3(0, 3.75, back + deep * 0.5 + 0.8), Vector3(wide + 1.4, 0.32, deep + 3.4), white * 1.06)
	k.box("concrete", Vector3(m * wide * 0.08, 7.45, back + deep * 0.5 + 1.2), Vector3(wide * 0.68 + 1.6, 0.3, deep + 3.0), white * 1.06)
	k.lit(Vector3(0, 3.55, back + deep + 1.6), Vector3(wide, 0.06, 0.1), GOLD, 0.8)
	for x in [-wide * 0.5, wide * 0.5]: k.tube("concrete", Vector3(x, 0, back + deep + 2.2), Vector3(x, 3.6, back + deep + 2.2), 0.14, white, true, 8)
	k.box("paint", Vector3(m * wide * 0.22, 1.2, back + deep + 0.05), Vector3(1.3, 2.4, 0.12), Kit.WOOD, false)
	var front := back + deep + 3.0
	var room := hz - front
	if room > 5.0:
		k.floor_(-hx + 1.0, hx - 1.0, front - 1.4, front + 0.8, Kit.TILES, Color(0.66, 0.60, 0.52), 0.02)
		var px := -m * w * 0.16
		var pw := minf(w * 0.42, 9.0)
		var pd := minf(room * 0.45, 4.5)
		var pz := front + 1.4 + pd * 0.5
		k.box("concrete", Vector3(px, 0.07, pz), Vector3(pw + 1.2, 0.14, pd + 1.2), LIME, false)
		k.lit(Vector3(px, 0.13, pz), Vector3(pw, 0.05, pd), Color(0.16, 0.62, 0.74), 0.28)
		for i in 2:
			k.box("paint", Vector3(px - 1.4 + i * 2.2, 0.36, pz + pd * 0.5 + 1.5), Vector3(0.7, 0.12, 1.8), Color(0.82, 0.80, 0.76), false, Vector3(-0.08, 0, 0))
		parasol(k, px + pw * 0.5 + 0.9, pz + 1.0, PASTEL[n % 6], false)
		k.floor_(m * w * 0.30 - 1.8, m * w * 0.30 + 1.8, front + 0.8, hz, Kit.SLAB, Color(0.62, 0.60, 0.57), 0.02)
		if room > 7.5: k.car(Vector3(m * w * 0.30, 0.03, front + 3.6), PI if n % 2 else 0.0)
		if n % 3 == 0: k.person("idle", Vector3(px + pw * 0.5, 0.02, pz - pd * 0.5 - 1.2), n)
	palm(k, -m * (hx - 2.2), hz - 2.4, n, 0.95)
	palm(k, m * (hx - 1.6), back + 1.0, n + 1, 1.1)
	var x := -hx + 1.0
	while x < hx - 0.8:      # a hedge with a way in
		if absf(x - m * w * 0.30) > 2.4: k.box("leaf", Vector3(x, 0.55, hz - 0.5), Vector3(1.05, 1.1, 0.8), LEAF * k.rng.randf_range(0.8, 1.15))
		x += 1.0
	for i in 5: k.box("leaf", Vector3(k.rng.randf_range(-hx + 1, hx - 1), 0.25, hz - 1.4), Vector3(0.4, 0.5, 0.4), FLOWERS[(n + i) % 4], false)

# A thin row along the back of a district: two faces, shops one side, windows the other, never the same height.
static func terrace(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.1
	var hz := d * 0.5 - 0.5
	var style: int = [Kit.BRICK, Kit.FLATS, Kit.RIBBON, Kit.BRICK, Kit.BALCONY][n % 5]
	var paint: Color = PLASTER[(n * 5) % 6].lerp(Color(0.46, 0.30, 0.25), 0.55 if style == Kit.BRICK else 0.1)
	var floors := 2 + (n * 3) % 5
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, Kit.PAVING, Color(0.52, 0.50, 0.48))
	if n % 6 == 0:      # a breath between them
		k.tree(Vector3(-2.5, 0, 0), 1.5, LEAF if n % 4 else BLOSSOM)
		k.seat(Vector3(1.5, 0, 1.0), 0.0, 2)
		bed(k, 0, -hz + 1.2, w * 0.7, 1.6, n)
		k.lamp(Vector3(4.0, 0, -1.0), 0.5, 0.0, true, 4.0)
		return
	k.mass(-hx, hx, -hz, hz, 0, 4.4, [Kit.PLAIN, Kit.PLAIN, style, Kit.PLAIN], paint * 0.8)
	var high := 4.4 + floors * float(Kit.STOREY[style])
	k.mass(-hx, hx, -hz, hz, 4.4, high - 4.4, [style, Kit.PLAIN, style, Kit.PLAIN], paint)
	k.cornice(-hx, hx, hz, 4.5, LIME, 0.6)
	k.parapet(-hx, hx, -hz, hz, high, LIME * 0.9)
	k.shop(-hx + 0.3, hx - 0.3, hz, Red.SHOPS[(n * 7) % Red.SHOPS.size()], Red.NEONS[n % 6])
	k.roof_gear(-hx, hx, -hz, hz, high, n % 2 == 0)
	if n % 3 == 0: k.blade(Red.TALL[n % Red.TALL.size()], -hx + 0.6, hz, 5.2, minf(high - 5.8, 6.0), Red.NEONS[(n + 2) % 6])

# ------------------------------------------------------------------ on the water

static func narrowboat(k: Kit, at: Vector3, n: int) -> void:
	k.at(at.x, at.y, at.z)
	var paint: Color = [Color(0.10, 0.26, 0.18), Color(0.42, 0.09, 0.08), Color(0.09, 0.17, 0.36), Color(0.46, 0.30, 0.08)][n % 4]
	k.box("metal", Vector3(0, 0.25, 0), Vector3(2.4, 1.0, 14.0), Color(0.05, 0.05, 0.06))
	k.box("metal", Vector3(0, 0.35, -7.4), Vector3(1.5, 0.8, 1.2), Color(0.05, 0.05, 0.06))
	k.box("paint", Vector3(0, 1.35, 0.6), Vector3(2.0, 1.3, 9.6), paint)
	k.box("paint", Vector3(0, 2.05, 0.6), Vector3(2.2, 0.12, 10.0), paint * 0.6)
	for side in [-1.0, 1.0]:
		k.box("paint", Vector3(side * 1.02, 1.35, 0.6), Vector3(0.03, 0.9, 8.8), paint.lerp(GOLD, 0.45), false)
		for i in 5: k.lit(Vector3(side * 1.04, 1.45, -2.8 + i * 1.7), Vector3(0.04, 0.5, 0.75), GOLD, 0.7)
	for i in 4: k.box("leaf", Vector3(-0.5 + i % 2, 2.3, -3.0 + i * 2.2), Vector3(0.5, 0.4, 0.5), FLOWERS[(n + i) % 4], false)
	k.tube("metal", Vector3(0.4, 2.1, 3.4), Vector3(0.4, 2.9, 3.4), 0.08, Kit.DARK, false, 6)
	if n % 2: k.person("idle", Vector3(0, 0.76, 6.0), n)
	k.at(0, 0, 0)

static func footbridge(k: Kit, x: float, z: float, wide: float, n: int) -> void:
	k.at(x, 0, z)
	var iron: Color = [Color(0.10, 0.30, 0.22), Color(0.36, 0.09, 0.08), Color(0.12, 0.17, 0.30)][absi(n) % 3]
	var half := wide * 0.5
	var count := 8
	for i in count:
		var a := -half + wide * i / count
		var b := -half + wide * (i + 1) / count
		var ya := 1.7 * sin(PI * i / count) + 0.02
		var yb := 1.7 * sin(PI * (i + 1) / count) + 0.02
		var long := Vector2(b - a, yb - ya).length()
		k.box("paint", Vector3((a + b) * 0.5, (ya + yb) * 0.5 - 0.09, 0), Vector3(long + 0.05, 0.18, 3.0), Kit.WOOD * 0.8, true, Vector3(0, 0, atan2(yb - ya, b - a)))
		for side in [-1.42, 1.42]:
			k.tube("metal", Vector3(a, ya + 1.0, side), Vector3(b, yb + 1.0, side), 0.05, iron, false, 5)
			k.tube("metal", Vector3(a, ya - 0.2, side), Vector3(b, yb - 0.2, side), 0.13, iron, false, 5)
			for q in 2: k.tube("metal", Vector3(a, ya - 0.1, side).lerp(Vector3(b, yb - 0.1, side), q * 0.5), Vector3(a, ya + 1.0, side).lerp(Vector3(b, yb + 1.0, side), q * 0.5), 0.03, iron, false, 4)
	for side in [-1.42, 1.42]:
		k.tube("metal", Vector3(0, 1.7, side), Vector3(0, 3.7, side), 0.05, iron, false, 5)
		k.lit(Vector3(0, 3.8, side), Vector3(0.3, 0.42, 0.3), GOLD, 1.2)
	k.at(0, 0, 0)

# ------------------------------------------------------------------ downtown

# Union Square: Central Station across the north of it, the great paved square before it.
static func union_square(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.rng.seed = 41
	var on := r.get_center()      # paved round the two stairs down to the underground
	var holes: Array = load("res://metro/lines.gd").DEEP_HOLES
	var z_a: float = holes[0].position.y - on.y
	var z_b: float = holes[0].end.y - on.y
	var pave := Color(0.60, 0.56, 0.52)
	k.floor_(-hx, hx, -hz, z_a, Kit.TILES, pave)
	k.floor_(-hx, hx, z_b, hz, Kit.TILES, pave)
	k.floor_(-hx, holes[0].position.x - on.x, z_a, z_b, Kit.TILES, pave)
	k.floor_(holes[0].end.x - on.x, holes[1].position.x - on.x, z_a, z_b, Kit.TILES, pave)
	k.floor_(holes[1].end.x - on.x, hx, z_a, z_b, Kit.TILES, pave)
	for i in 9:
		if i == 3: continue
		k.line(-hx + 3, hx - 3, 6.0 + i * 7.2, 6.4 + i * 7.2, Color(0.40, 0.34, 0.30), 0.03)
	# The concourse: walk in at the south doors and out on to Market Street.
	var z0 := -hz + 5.0
	var z1 := -8.0
	var w := hx - 9.0
	k.hall(-w, w, z0, z1, 17.0, [["s", -18.0, 4.0, 6.0], ["s", 0.0, 6.0, 9.0], ["s", 18.0, 4.0, 6.0], ["n", 0.0, 6.0, 8.0], ["w", (z0 + z1) * 0.5, 4.0, 6.0], ["e", (z0 + z1) * 0.5, 4.0, 6.0]], Kit.PLAIN, CREAM, Kit.PLAIN, CREAM * 1.1, SLATE)
	var mid := (z0 + z1) * 0.5
	# A barrel of glass over it, on iron ribs.
	for i in 13:
		var a := PI * i / 12.0
		var b := PI * (i + 1) / 12.0
		var ra := 21.0
		if i < 12:
			var p := Vector3(0, 17.2 + sin(a) * 11.0, mid - cos(a) * ra)
			var q := Vector3(0, 17.2 + sin(b) * 11.0, mid - cos(b) * ra)
			var c := (p + q) * 0.5
			k.box("glass", c, Vector3(w * 2.0 - 4.0, 0.12, p.distance_to(q)), Color(0.45, 0.62, 0.62), true, Vector3(-atan2(q.y - p.y, q.z - p.z), 0, 0))
			for j in 12:
				var x := -w + 2.0 + j * (w * 2.0 - 4.0) / 11.0
				k.tube("metal", Vector3(x, p.y, p.z), Vector3(x, q.y, q.z), 0.22, COPPER, false, 5)
		k.tube("metal", Vector3(-w + 2, 17.2 + sin(a) * 11.0, mid - cos(a) * ra), Vector3(w - 2, 17.2 + sin(a) * 11.0, mid - cos(a) * ra), 0.10, COPPER, false, 4)
	# Its front: a colonnade, a great clock between two towers, the name in lights.
	for i in 14:
		var x := -w + 3.0 + i * (w * 2.0 - 6.0) / 13.0
		if absf(x) > 7.5 and absf(absf(x) - 18.0) > 4.6: column(k, x, z1 + 3.6, 0.0, 11.0, 0.62)
	k.box("concrete", Vector3(0, 11.6, z1 + 2.6), Vector3(w * 2.0, 1.3, 5.6), LIME)
	k.box("concrete", Vector3(0, 12.5, z1 + 2.8), Vector3(w * 2.0 + 0.8, 0.45, 6.4), LIME * 1.08, false)
	k.box("concrete", Vector3(0, 17.2, z1 + 1.0), Vector3(22.0, 9.2, 2.2), CREAM)
	k.box("concrete", Vector3(0, 22.2, z1 + 1.0), Vector3(23.4, 0.9, 3.0), LIME, false)
	clock_face(k, Vector3(0, 17.6, z1 + 2.14), 3.0, 0.0)
	k.board("CENTRAL STATION", Vector3(0, 13.4, z1 + 6.1), 0, 1.7, GOLD, Color(0.05, 0.12, 0.11), 34.0)
	for side in [-1.0, 1.0]:
		var x: float = side * (w - 4.5)
		k.mass(x - 5.0, x + 5.0, z1 - 9.0, z1 + 1.0, 17.0, 15.0, Kit.BRICK, CREAM)
		k.cornice(x - 5.0, x + 5.0, z1 + 1.0, 32.0, LIME, 0.8)
		dome(k, Vector3(x, 32.2, z1 - 4.0), 5.2, COPPER, 16)
		k.tube("metal", Vector3(x, 37.0, z1 - 4.0), Vector3(x, 43.0, z1 - 4.0), 0.12, GOLD * 0.6, false, 5)
	# Inside: a chequered floor, ticket hall, departure board, kiosks, people with trains to catch.
	k.floor_(-w + 0.4, w - 0.4, z0 + 0.4, z1 - 0.4, Kit.TILES, Color(0.66, 0.60, 0.50), 0.035)
	k.box("paint", Vector3(0, 11.0, z0 + 1.0), Vector3(26.0, 5.0, 0.5), Color(0.03, 0.035, 0.04), false)
	for i in 6:
		k.words(["10:04  CROSSTOWN     EASTSIDE", "10:07  DIVISION      HILLTOP", "10:09  BAYSIDE       EAST DOCKS", "10:12  MOUNTAIN      TOUGE GATE", "10:15  HARBOUR       DOCKS", "10:18  CROSSTOWN     WEST DRIVE"][i], Vector3(0, 12.9 - i * 0.74, z0 + 1.28), 0, 0.56, [Color(1.0, 0.72, 0.25), Color(0.95, 0.9, 0.8)][i % 2])
	for side in [-1.0, 1.0]:
		for i in 3:
			var x: float = side * (13.0 + i * 11.0)
			column(k, x, mid - 9.0, 0.03, 17.0, 0.7, CREAM)
			column(k, x, mid + 9.0, 0.03, 17.0, 0.7, CREAM)
		for i in 3: k.seat(Vector3(side * (13.0 + i * 5.0), 0.04, mid), 0.0 if i % 2 else PI, 1 + i % 2)
		k.mass(side * 33.0 - 6.0, side * 33.0 + 6.0, mid - 3.0, mid + 3.0, 0.03, 3.4, Kit.PLAIN, COPPER * 0.8, SLATE)
		for face in [-1.0, 1.0]:
			k.lit(Vector3(side * 33.0, 1.9, mid + face * 3.03), Vector3(9.0, 1.5, 0.06), GOLD, 0.7)
			k.board("TICKETS" if side < 0 else "COFFEE  PAPERS", Vector3(side * 33.0, 3.9, mid + face * 2.9), 0.0 if face > 0 else PI, 0.6, GOLD, Color(0.05, 0.12, 0.11), 9.0)
	k.drum("concrete", Vector3(0, 0.03, mid), 2.2, 2.0, 0.8, LIME, true, 14)
	k.tube("metal", Vector3(0, 0.8, mid), Vector3(0, 4.2, mid), 0.16, COPPER, true, 8)
	for yaw in [0.0, PI / 2, PI, -PI / 2]: clock_face(k, Vector3(0, 4.9, mid) + Vector3(sin(yaw), 0, cos(yaw)) * 0.72, 0.62, yaw)
	k.box("metal", Vector3(0, 4.9, mid), Vector3(1.4, 1.4, 1.4), COPPER, false)
	for i in 6: k.lit(Vector3(-40 + i * 16, 16.6, mid), Vector3(5.0, 0.12, 0.6), GOLD, 1.0)
	for i in 16:
		var a := Vector3(k.rng.randf_range(-w + 6, w - 6), 0.05, k.rng.randf_range(z0 + 5, z1 - 4))
		k.person("idle" if i % 3 == 0 else "walk", a, i, Vector3(k.rng.randf_range(-5, 5), 0.05, z1 - 3) if i % 3 else null)
	# The square.
	fountain(k, 0, 46.0, 7.0)
	for side in [-1.0, 1.0]:
		for i in 4:
			k.tree(Vector3(side * (hx - 7.0), 0, 8.0 + i * 15.0), 1.6, BLOSSOM if i % 2 else LEAF)
			bed(k, side * (hx - 14.0), 10.0 + i * 15.0, 10.0, 3.0, i)
			k.seat(Vector3(side * (hx - 14.0), 0, 13.0 + i * 15.0), 0, i % 3)
			k.lamp(Vector3(side * 13.0, 0, 6.0 + i * 15.0), 0.8, side * PI / 2, true, 5.0)
		for i in 4: parasol(k, side * (hx - 32.0 + (i % 2) * 4.0), 44.0 + (i / 2) * 5.0, PASTEL[i])
		k.box("concrete", Vector3(side * 17.0, 1.3, 46.0), Vector3(3.0, 2.6, 4.6), LIME)
		stooge(k, Vector3(side * 17.0, 2.6, 46.0), 1.9, side)
	for i in 14: stroller(k, Vector3(k.rng.randf_range(-hx + 8, hx - 8), 0.04, k.rng.randf_range(4, hz - 3)), Vector3(k.rng.randf_range(-9, 9), 0.04, 2.0))

static func clock_face(k: Kit, where: Vector3, r: float, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.tube("paint", where - b.z * 0.1, where + b.z * 0.1, r * 1.12, Color(0.10, 0.09, 0.08), false, 24)
	k.tube("glow", where + b.z * 0.08, where + b.z * 0.16, r, Color(0.92, 0.86, 0.70), false, 24)
	for i in 12:
		var a := TAU * i / 12.0
		k.box("paint", where + b * Vector3(sin(a) * r * 0.84, cos(a) * r * 0.84, 0.19), Vector3(r * 0.05, r * 0.17, 0.05), Color(0.06, 0.05, 0.05), false, Vector3(0, yaw, 0) if i % 6 == 0 else Vector3(0, yaw, -a))
	k.box("paint", where + b * Vector3(r * 0.17, r * 0.14, 0.2), Vector3(r * 0.08, r * 0.5, 0.05), Color(0.06, 0.05, 0.05), false, Vector3(0, yaw, -0.9))
	k.box("paint", where + b * Vector3(-r * 0.14, r * 0.30, 0.22), Vector3(r * 0.055, r * 0.74, 0.05), Color(0.06, 0.05, 0.05), false, Vector3(0, yaw, 0.42))

# Bronze: one of our own, pointing at something.
static func stooge(k: Kit, foot: Vector3, scale: float, side := 1.0) -> void:
	var node := Node3D.new()
	k.root.add_child(node)
	var turn := Node3D.new()
	node.add_child(turn)
	var parts: Dictionary = Fighter.build(turn, [0, 0, 2, 0, 0, 0, 0], StandardMaterial3D.new())
	turn.rotation.y = PI      # a fighter faces -z, the city's fronts face +z
	parts.gun.free()
	parts.l_shoulder.rotation = Vector3(1.75, 0, -0.35) if side > 0.0 else Vector3(-0.1, 0, 0.12)
	parts.r_shoulder.rotation = Vector3(1.75, 0, 0.35) if side <= 0.0 else Vector3(-0.1, 0, -0.12)
	(parts.l_elbow if side > 0.0 else parts.r_elbow).rotation = Vector3.ZERO
	parts.l_hip.rotation.x = 0.16
	parts.r_hip.rotation.x = -0.12
	node.transform = k.frame * Transform3D(Basis.from_scale(Vector3.ONE * scale * 1.25), foot)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.50, 0.44, 0.27)
	bronze.metallic = 0.2
	bronze.roughness = 0.45
	for piece: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false): piece.material_override = bronze
	k._solid_box(foot + Vector3.UP * 1.15 * scale, Vector3(0.9, 2.3, 0.9) * scale)

# Meridian Tower, the tallest thing in the city: four setbacks of glass, a crown and a mast.
static func meridian(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	k.rng.seed = 42
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.TILES, Color(0.42, 0.43, 0.46))
	var glass := Color(0.34, 0.46, 0.52)
	k.mass(-34, 34, -46, 14, 0, 14.0, [Kit.LOBBY, Kit.GLASS, Kit.GLASS, Kit.GLASS], glass * 0.9)
	k.parapet(-34, 34, -46, 14, 14.0, SLATE)
	var y := 14.0
	var tiers := [[22.0, 72.0], [18.0, 54.0], [13.5, 40.0], [9.0, 26.0]]
	for i in 4:
		var h: float = tiers[i][0]
		var high: float = tiers[i][1]
		k.mass(-h, h, -16 - h, -16 + h, y, high, Kit.GLASS, glass.lerp(Color(0.60, 0.56, 0.44), i * 0.13))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				k.box("metal", Vector3(sx * h, y + high * 0.5, -16 + sz * h), Vector3(1.5, high, 1.5), Color(0.52, 0.49, 0.42), false)
				k.lit(Vector3(sx * (h + 0.78), y + high * 0.5, -16 + sz * (h + 0.78)), Vector3(0.14, high, 0.14), GOLD, 0.7)
		for q in range(1, 6):
			for sx in [-1.0, 1.0]:
				k.box("metal", Vector3(-h + h * 2.0 * q / 6.0, y + high * 0.5, -16 + sx * (h + 0.1)), Vector3(0.35, high, 0.5), Color(0.44, 0.44, 0.42), false)
				k.box("metal", Vector3(sx * (h + 0.1), y + high * 0.5, -16 - h + h * 2.0 * q / 6.0), Vector3(0.5, high, 0.35), Color(0.44, 0.44, 0.42), false)
		y += high
		k.box("metal", Vector3(0, y + 0.4, -16), Vector3(h * 2.0 + 2.0, 0.8, h * 2.0 + 2.0), Color(0.52, 0.49, 0.42))
		k.lit(Vector3(0, y - 0.6, -16), Vector3(h * 2.0 + 1.2, 0.5, h * 2.0 + 1.2), [GOLD, Color(0.4, 0.85, 1.0), GOLD, Color(1.0, 0.5, 0.4)][i], 0.8)
	for i in 8:
		var a := TAU * i / 8.0
		k.tube("metal", Vector3(cos(a) * 8.0, y, -16 + sin(a) * 8.0), Vector3(0, y + 20.0, -16), 0.3, Color(0.6, 0.56, 0.46), false, 6)
	k.lit(Vector3(0, y + 7.0, -16), Vector3(4.0, 9.0, 4.0), GOLD, 1.0)
	k.tube("metal", Vector3(0, y + 18, -16), Vector3(0, y + 44, -16), 0.35, Color(0.7, 0.7, 0.7), false, 8)
	k.lit(Vector3(0, y + 44, -16), Vector3(0.9, 0.9, 0.9), Color(1.0, 0.12, 0.08), 2.0)
	# The forecourt: a mirror pool, a ring you walk through, cafe tables under trees.
	k.board("MERIDIAN", Vector3(0, 11.6, 14.4), 0, 1.9, GOLD, Color(0.05, 0.06, 0.08), 24.0)
	k.box("metal", Vector3(0, 4.6, 18.0), Vector3(22.0, 0.3, 8.0), Color(0.52, 0.49, 0.42))
	for x in [-10.0, 10.0]: k.tube("metal", Vector3(x, 0, 21.0), Vector3(x, 4.6, 21.0), 0.18, Kit.STEEL, true, 8)
	for i in 5: k.lit(Vector3(-8 + i * 4, 4.4, 18), Vector3(1.6, 0.06, 1.6), GOLD, 1.0)
	k.box("concrete", Vector3(0, 0.2, 46.0), Vector3(30.0, 0.4, 16.0), SLATE)
	k.box("water", Vector3(0, 0.42, 46.0), Vector3(29.0, 0.06, 15.0), Color(0.1, 0.2, 0.25), false)
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 1) / 28.0
		k.tube("metal", Vector3(cos(a) * 7.0, 7.6 + sin(a) * 7.0, 46), Vector3(cos(b) * 7.0, 7.6 + sin(b) * 7.0, 46), 0.75, Color(0.62, 0.50, 0.26), i % 2 == 0, 10)
	for side in [-1.0, 1.0]:
		for i in 6:
			k.tree(Vector3(side * (hx - 6.0), 0, -58.0 + i * 23.0), 1.5, LEAF)
			if i > 2: parasol(k, side * (24.0 + (i % 2) * 5.0), -8.0 + i * 11.0 + 10.0, PASTEL[(i + 2) % 6])
		bed(k, side * 30.0, 24.0, 18.0, 3.4, 2)
	for i in 12: stroller(k, Vector3(k.rng.randf_range(-hx + 4, hx - 4), 0.04, k.rng.randf_range(22, 36)), Vector3(k.rng.randf_range(-hx + 4, hx - 4), 0.04, hz - 4))

static func city_hall(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	k.rng.seed = 43
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.PAVING, Color(0.60, 0.57, 0.52))
	k.floor_(-hx + 6, -9, 8, hz - 6, Kit.GRASS, Color(0.24, 0.44, 0.19), 0.022)
	k.floor_(9, hx - 6, 8, hz - 6, Kit.GRASS, Color(0.24, 0.44, 0.19), 0.022)
	k.box("concrete", Vector3(0, 1.1, -34), Vector3(92, 2.2, 54), LIME)
	k.mass(-42, 42, -58, -18, 2.2, 15.0, Kit.BRICK, CREAM)
	k.cornice(-42, 42, -18, 17.0, LIME, 1.0)
	k.parapet(-42, 42, -58, -18, 17.2, LIME, 1.2)
	k.mass(-16, 16, -54, -14, 17.2, 7.0, Kit.BRICK, CREAM)
	steps(k, -20, 20, -1.0, 10)
	for i in 8: column(k, -17.5 + i * 5.0, -8.6, 2.2, 14.0, 0.85)
	k.box("concrete", Vector3(0, 17.0, -12.4), Vector3(40, 1.8, 11.0), LIME)
	for i in 7:
		var wide := 38.0 * (1.0 - i / 7.0)
		k.box("concrete", Vector3(0, 18.3 + i * 0.85, -11.6), Vector3(wide, 0.87, 8.4), LIME * (1.0 - 0.02 * (i % 2)), false)
	k.words("CITY HALL", Vector3(0, 16.7, -6.85), 0, 1.1, Color(0.28, 0.22, 0.14))
	k.box("paint", Vector3(0, 5.0, -17.9), Vector3(5.0, 5.6, 0.3), Color(0.28, 0.16, 0.08), false)
	k.lit(Vector3(0, 9.2, -17.8), Vector3(5.0, 1.6, 0.1), GOLD, 0.8)
	# Drum and dome.
	k.drum("concrete", Vector3(0, 24.2, -34), 13.5, 13.5, 2.0, LIME, true, 24)
	k.drum("concrete", Vector3(0, 26.2, -34), 10.2, 10.2, 11.0, CREAM, true, 24)
	for i in 16:
		var a := TAU * i / 16.0
		k.drum("concrete", Vector3(cos(a) * 11.7, 26.2, -34 + sin(a) * 11.7), 0.55, 0.48, 10.4, LIME, false, 8)
		var b := a + PI / 16.0
		k.box("glow", Vector3(cos(b) * 10.2, 31.4, -34 + sin(b) * 10.2), Vector3(1.6, 5.6, 0.3), Color(1.0, 0.80, 0.48), false, Vector3(0, PI / 2 - b, 0))
	k.drum("concrete", Vector3(0, 36.8, -34), 13.0, 12.6, 1.4, LIME, true, 24)
	dome(k, Vector3(0, 38.2, -34), 11.6, COPPER, 24)
	k.drum("concrete", Vector3(0, 49.4, -34), 2.4, 2.2, 4.2, LIME, true, 10)
	k.lit(Vector3(0, 51.6, -34), Vector3(3.4, 2.2, 3.4), GOLD, 1.1)
	k.drum("paint", Vector3(0, 53.6, -34), 2.6, 0.1, 3.4, COPPER, false, 10)
	stooge(k, Vector3(0, 56.4, -34), 1.4)
	# The gardens in front.
	fountain(k, 0, 34, 5.0)
	for side in [-1.0, 1.0]:
		for i in 5:
			k.tree(Vector3(side * (hx - 9.0), 0, 12.0 + i * 12.0), 1.7, LEAF if i % 2 else Color(0.44, 0.34, 0.10))
			bed(k, side * 15.0, 14.0 + i * 11.0, 4.0, 7.0, i)
		for i in 3:
			var x: float = side * (24.0 + i * 5.0)
			k.tube("metal", Vector3(x, 0, 2.0), Vector3(x, 13.0, 2.0), 0.10, Color(0.75, 0.75, 0.75), true, 7)
			k.box("paint", Vector3(x + 1.6, 11.8, 2.0), Vector3(3.1, 1.9, 0.05), [Color(0.55, 0.07, 0.07), Color(0.07, 0.24, 0.46), Color(0.62, 0.50, 0.10)][i], false, Vector3(0, 0.25, 0.04))
		k.seat(Vector3(side * 9.0, 0, 34), side * PI / 2, 2)
		k.lamp(Vector3(side * 22.5, 0, 0.6), 0.6, 0, true, 5.0)
	for i in 10: stroller(k, Vector3(k.rng.randf_range(-8, 8), 0.04, hz - 3), Vector3(k.rng.randf_range(-hx + 5, hx - 5), 0.04, 5.0))

# The park: a lake with an island, a bandstand, paths that wander.
static func great_park(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	k.rng.seed = 44
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.GRASS, Color(0.23, 0.43, 0.18))
	# The lake is drawn as a low rim and water, so it needs no hole in the ground.
	var lake := Vector2(-17, -3)
	for i in 40:
		var a := TAU * i / 40.0
		var p := lake_edge(a) + lake
		k.box("concrete", Vector3(p.x, 0.12, p.y), Vector3(1.5, 0.3, 1.0), Color(0.44, 0.42, 0.38) * k.rng.randf_range(0.8, 1.15), false, Vector3(0, k.rng.randf() * TAU, 0))
	for i in 11:
		var x := -21.0 + i * 4.2
		var half := 16.5 * sqrt(maxf(0.0, 1.0 - x * x / 540.0))
		k.box("water", Vector3(lake.x + x, 0.09, lake.y), Vector3(4.21, 0.05, half * 2.0), Color(0.08, 0.24, 0.26), false)
	k.drum("leaf", Vector3(lake.x + 5, 0, lake.y), 5.2, 4.4, 0.5, LEAF, true, 14)
	k.tree(Vector3(lake.x + 5, 0.4, lake.y), 2.2, BLOSSOM)
	for i in 5: boat(k, "boat-row-small", Vector3(lake.x - 12 + i * 4.4, 0.12, lake.y + (9.0 if i % 2 else -9.0)), i * 1.3, 1.0, Vector3(1.0, 0.7, 2.0))
	# Bandstand.
	var c := Vector3(38, 0, 6)
	k.drum("concrete", c, 6.2, 6.0, 1.0, LIME, true, 8)
	k.ramp("concrete", c + Vector3(0, 0, 9.0), c + Vector3(0, 1.0, 5.6), 3.0, LIME)
	for i in 8:
		var a := TAU * i / 8.0
		k.tube("metal", c + Vector3(cos(a) * 5.4, 1.0, sin(a) * 5.4), c + Vector3(cos(a) * 5.4, 4.8, sin(a) * 5.4), 0.10, Color(0.75, 0.73, 0.68), true, 7)
		bulbs(k, c + Vector3(cos(a) * 5.4, 4.8, sin(a) * 5.4), c + Vector3(cos(a + TAU / 8) * 5.4, 4.8, sin(a + TAU / 8) * 5.4), 0.35)
	k.drum("paint", c + Vector3.UP * 4.8, 6.6, 1.0, 2.2, Color(0.46, 0.12, 0.12), true, 8)
	k.drum("paint", c + Vector3.UP * 7.0, 0.8, 0.05, 1.8, COPPER, false, 8)
	for i in 4: k.person("dance" if i % 2 else "idle", c + Vector3(-2.4 + i * 1.6, 1.02, -1.0), 0.0)
	for i in 12: k.person("idle", c + Vector3(-7 + (i % 6) * 2.8, 0.02, 11.0 + (i / 6) * 2.2), PI)
	# Paths, lamps, benches, trees in clumps and people on the grass.
	for path: Array in [[-hx, hx, 26.0, 29.0], [-hx, hx, -31.0, -28.0], [18.0, 21.0, -hz, hz], [-52.0, -49.0, -hz, hz]]:
		k.floor_(path[0], path[1], path[2], path[3], Kit.GRAVEL, Color(0.62, 0.54, 0.42), 0.03)
	for i in 9:
		k.lamp(Vector3(-54 + i * 13.4, 0, 30.2), 0.5, PI, true, 4.2)
		k.seat(Vector3(-48 + i * 13.4, 0, 25.0), 0.0, i % 3)
	for i in 46:
		var p := Vector3(k.rng.randf_range(-hx + 2, hx - 2), 0, k.rng.randf_range(-hz + 2, hz - 2))
		var q := Vector2(p.x, p.z)
		if (q - lake).length() < 27.0 or q.distance_to(Vector2(38, 9)) < 13.0 or absf(p.z - 27.5) < 3.0 or absf(p.z + 29.5) < 3.0 or absf(p.x - 19.5) < 3.0 or absf(p.x + 50.5) < 3.0: continue
		k.tree(p, k.rng.randf_range(1.2, 2.3), [LEAF, Color(0.26, 0.44, 0.15), Color(0.46, 0.32, 0.09), BLOSSOM][i % 4])
	for i in 6: bed(k, -hx + 12 + i * 20.0, hz - 3.2, 9.0, 2.6, i)
	for i in 12: stroller(k, Vector3(k.rng.randf_range(-hx + 2, hx - 2), 0.04, 27.5 if i % 2 else -29.5), Vector3(k.rng.randf_range(-hx + 2, hx - 2), 0.04, 27.5 if i % 2 else -29.5))
	k.board("GREAT PARK", Vector3(19.5, 5.6, hz - 1.0), 0, 0.8, GOLD, Color(0.05, 0.14, 0.08), 9.0)
	for d in [-4.4, 4.4]: k.box("concrete", Vector3(19.5 + d, 2.6, hz - 1.0), Vector3(0.9, 5.2, 0.9), LIME)

static func lake_edge(a: float) -> Vector2: return Vector2(cos(a) * 23.4, sin(a) * 17.0)

static func museum(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	k.rng.seed = 45
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.TILES, Color(0.58, 0.56, 0.54))
	# White wings folded over one another, with a hall you can cross.
	k.hall(-30, 30, -30, 2, 12.0, [["s", 0.0, 6.0, 7.0], ["n", 0.0, 5.0, 6.0]], Kit.PLAIN, Color(0.78, 0.76, 0.73), Kit.PLAIN, Color(0.74, 0.73, 0.70), Color(0.60, 0.59, 0.57))
	for i in 9:
		var a := -1.0 + i * 0.25
		for q in 5:
			var t := q / 5.0
			var p := Vector3(a * 34.0 * (1.0 - t * 0.35), 12.2 + sin(t * PI * 0.8) * 13.0, 4.0 - t * 34.0)
			var u := (q + 1) / 5.0
			var o := Vector3(a * 34.0 * (1.0 - u * 0.35), 12.2 + sin(u * PI * 0.8) * 13.0, 4.0 - u * 34.0)
			k.tube("paint", p, o, 0.55, Color(0.84, 0.82, 0.79), false, 6)
			if i < 8:
				var p2 := Vector3((a + 0.25) * 34.0 * (1.0 - t * 0.35), p.y, p.z)
				k.tube("paint", p, p2, 0.22, Color(0.84, 0.82, 0.79), false, 5)
	k.board("MUSEUM OF EVERYTHING", Vector3(0, 9.4, 2.4), 0, 1.3, Color(0.95, 0.9, 0.8), Color(0.10, 0.09, 0.10), 30.0)
	steps(k, -10, 10, 9.0, 1)
	k.floor_(-29.5, 29.5, -29.5, 1.5, Kit.TILES, Color(0.70, 0.66, 0.60), 0.035)
	# A whale of bones overhead, and cases down both sides.
	var spine: Array = []
	for i in 22: spine.append(Vector3(-22.0 + i * 2.0, 8.4 + sin(i * 0.3) * 0.7, -14.0))
	for i in 21:
		k.tube("paint", spine[i], spine[i + 1], 0.32, Color(0.80, 0.75, 0.62), false, 7)
		if i > 3 and i < 15:
			var big := sin((i - 3) / 12.0 * PI) * 2.7 + 0.5
			for side in [-1.0, 1.0]:
				k.tube("paint", spine[i], spine[i] + Vector3(0, -big * 0.35, side * big), 0.12, Color(0.80, 0.75, 0.62), false, 5)
				k.tube("paint", spine[i] + Vector3(0, -big * 0.35, side * big), spine[i] + Vector3(0, -big * 1.2, side * big * 0.7), 0.10, Color(0.80, 0.75, 0.62), false, 5)
	k.drum("paint", spine[0] + Vector3(-2.0, -1.2, 0), 1.7, 0.7, 2.0, Color(0.80, 0.75, 0.62), false, 10)
	for i in 8:
		for z in [-24.0, -4.0]:
			var x := -25.0 + i * 7.1
			if absf(x) < 7.0: continue
			k.box("paint", Vector3(x, 0.5, z), Vector3(1.8, 1.0, 1.8), SLATE)
			k.box("glass", Vector3(x, 1.8, z), Vector3(1.6, 1.6, 1.6), Color(0.6, 0.75, 0.8), false)
			k.lit(Vector3(x, 1.06, z), Vector3(1.4, 0.05, 1.4), GOLD, 0.8)
			if i % 2: k.drum("paint", Vector3(x, 1.05, z), 0.3, 0.5, 0.9, PLASTER[i % 6], false, 10)
			else: k.box("paint", Vector3(x, 1.6, z), Vector3(0.6, 0.6, 0.6), PASTEL[i % 6], false, Vector3(0.6, 0.6, 0))
	# Paintings on both long walls, a rocket, a biplane on wires, a skull the size of a car.
	var inks := [Color(0.72, 0.20, 0.14), Color(0.10, 0.36, 0.44), Color(0.82, 0.56, 0.14), Color(0.42, 0.18, 0.44), Color(0.16, 0.40, 0.24)]
	for i in 8:
		for wall in [-1.0, 1.0]:
			var x := -26.0 + i * 7.4
			if absf(x) < 7.5: continue
			var z := -29.4 if wall < 0 else 1.4
			var turn := 0.0 if wall < 0 else PI
			var out: float = -wall
			k.box("paint", Vector3(x, 4.2, z + out * 0.04), Vector3(4.2, 3.0, 0.10), GOLD * 0.6, false)
			k.box("paint", Vector3(x, 4.2, z + out * 0.10), Vector3(3.8, 2.6, 0.06), CREAM, false)
			for q in 6: k.box("paint", Vector3(x + sin(i * 3.0 + q * 2.1) * 1.1, 4.2 + cos(i + q * 1.7) * 0.7, z + out * (0.14 + q * 0.008)), Vector3(0.5 + (q * 3 + i) % 4 * 0.3, 0.4 + (q + i) % 3 * 0.35, 0.02), inks[(q + i) % 5], false, Vector3(0, 0, q * 0.5 + i))
			k.lit(Vector3(x, 5.95, z + out * 0.4), Vector3(2.4, 0.08, 0.14), GOLD, 1.1)
			k.words(["WET TUESDAY", "MOTHER OF PIGEONS", "THE LAST BUS", "SELF, TWICE", "NO TITLE", "SOUP", "THE FLOOD", "A HORSE, POSSIBLY"][i], Vector3(x, 2.4, z + out * 0.1), turn, 0.2, SLATE)
	k.drum("paint", Vector3(-24, 0.05, -14), 2.4, 2.4, 0.4, SLATE, true, 18)
	k.drum("paint", Vector3(-24, 1.4, -14), 0.9, 1.1, 3.4, Color(0.80, 0.78, 0.74), true, 14)
	k.drum("paint", Vector3(-24, 4.8, -14), 1.1, 0.05, 2.4, Color(0.70, 0.12, 0.10), false, 14)
	for i in 4: k.box("paint", Vector3(-24, 1.4, -14) + Vector3(cos(i * PI / 2), 0, sin(i * PI / 2)) * 1.4, Vector3(1.4, 1.8, 0.12), Color(0.70, 0.12, 0.10), false, Vector3(0, -i * PI / 2, 0.25))
	var plane := Vector3(17, 8.6, -20)
	k.tube("paint", plane + Vector3(0, 0, -2.6), plane + Vector3(0, 0, 2.0), 0.42, Color(0.72, 0.16, 0.10), false, 8)
	for y in [-0.3, 1.0]: k.box("paint", plane + Vector3(0, y, 1.0), Vector3(7.6, 0.08, 1.2), Color(0.76, 0.58, 0.20), false)
	for x in [-2.8, 2.8]: k.tube("metal", plane + Vector3(x, -0.3, 1.0), plane + Vector3(x, 1.0, 1.0), 0.04, SLATE, false, 4)
	k.box("paint", plane + Vector3(0, 0.1, -2.5), Vector3(2.4, 0.07, 0.7), Color(0.76, 0.58, 0.20), false)
	k.box("paint", plane + Vector3(0, 0.5, -2.6), Vector3(0.07, 0.9, 0.7), Color(0.72, 0.16, 0.10), false)
	k.box("paint", plane + Vector3(0, 0, 2.15), Vector3(0.14, 1.9, 0.05), Kit.WOOD, false, Vector3(0, 0, 0.6))
	for x in [-2.8, 2.8]: k.tube("metal", plane + Vector3(x, 1.0, 1.0), plane + Vector3(x, 3.3, 1.0), 0.015, SLATE, false, 3)
	var bone := Color(0.80, 0.75, 0.62)
	k.drum("paint", Vector3(24, 0.05, -14), 2.6, 2.6, 0.4, SLATE, true, 18)
	k.box("paint", Vector3(24, 2.2, -14), Vector3(2.0, 1.5, 1.8), bone, true)
	k.box("paint", Vector3(22.4, 1.9, -14), Vector3(2.0, 0.8, 1.2), bone, false, Vector3(0, 0, 0.1))
	k.box("paint", Vector3(22.7, 0.95, -14), Vector3(2.6, 0.35, 1.1), bone, false, Vector3(0, 0, 0.22))
	for side in [-1.0, 1.0]:
		k.box("paint", Vector3(23.6, 2.5, -14 + side * 0.86), Vector3(0.6, 0.5, 0.12), Color(0.06, 0.05, 0.05), false)
		for i in 7: k.box("paint", Vector3(21.6 + i * 0.28, 1.38, -14 + side * 0.5), Vector3(0.10, 0.36, 0.10), CREAM * 1.1, false, Vector3(0, 0, 0.2))
	for i in 4: k.seat(Vector3(-12 + i * 8.0, 0.04, -14.0 + (3.0 if i % 2 else -3.0)), 0.0 if i % 2 else PI, i % 2)
	k.box("paint", Vector3(-9.5, 0.6, -1.4), Vector3(4.0, 1.2, 1.0), Color(0.10, 0.09, 0.10))
	k.words("INFORMATION", Vector3(-9.5, 0.7, -1.92), PI, 0.34, GOLD)
	for i in 7: k.person("idle", Vector3(-20 + i * 6.6, 0.05, -20.0 if i % 2 else -7.5), 0.0 if i % 2 else PI)
	for i in 5: k.lit(Vector3(-22 + i * 11, 11.5, -14), Vector3(4, 0.1, 0.6), Color(1.0, 0.94, 0.82), 1.0)
	for side in [-1.0, 1.0]:
		for i in 3:
			k.tree(Vector3(side * (hx - 6), 0, -28.0 + i * 24.0), 1.6, LEAF)
			k.box("paint", Vector3(side * (15.0 + i * 9.0), 1.2 + i * 0.5, 22.0), Vector3(2.4, 2.4 + i, 2.4), PASTEL[i + 1], true, Vector3(0.5, 0.4 + i, 0.6))
	k.at(r.get_center().x, 0.03, r.get_center().y)
	for i in 6: bed(k, -36 + i * 14.4, hz - 3.0, 8.0, 2.4, i + 1)
	for i in 6: stroller(k, Vector3(k.rng.randf_range(-hx + 4, hx - 4), 0.04, hz - 6), Vector3(k.rng.randf_range(-6, 6), 0.04, 11))

# ------------------------------------------------------------------ Old Town

static func clock_square(k: Kit, r: Rect2) -> void:
	k.rng.seed = 46
	var F = load("res://metro/fabric.gd")
	var d := 15.0
	F.row(k, Rect2(r.position.x, r.position.y, r.size.x, d), 0.0, "oldtown", 551)
	F.row(k, Rect2(r.position.x, r.position.y + d + 3.0, d, r.size.y - d - 3.0), PI / 2, "oldtown", 552)
	F.row(k, Rect2(r.end.x - d, r.position.y + d + 3.0, d, r.size.y - d - 3.0), -PI / 2, "oldtown", 553)
	var q := Rect2(r.position.x + d, r.position.y + d, r.size.x - d * 2.0, r.size.y - d)
	k.at(q.get_center().x, 0.03, q.get_center().y)
	k.rng.seed = 47
	var hx := q.size.x * 0.5
	var hz := q.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.PAVING, Color(0.50, 0.42, 0.36))
	for i in 6: k.line(-hx + 2, hx - 2, -hz + 6 + i * 13, -hz + 6.3 + i * 13, Color(0.32, 0.26, 0.22), 0.03)
	# The clock tower, on four legs so the square runs under it.
	var t := Vector3(0, 0, -8)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]: k.box("concrete", t + Vector3(sx * 3.6, 4.0, sz * 3.6), Vector3(2.0, 8.0, 2.0), Color(0.44, 0.25, 0.19))
	k.box("concrete", t + Vector3(0, 8.6, 0), Vector3(10.2, 1.2, 10.2), LIME)
	k.mass(-4.2, 4.2, t.z - 4.2, t.z + 4.2, 9.2, 17.0, Kit.BRICK, Color(0.50, 0.28, 0.21))
	k.box("concrete", t + Vector3(0, 26.6, 0), Vector3(9.8, 0.9, 9.8), LIME)
	k.box("concrete", t + Vector3(0, 30.4, 0), Vector3(8.0, 6.8, 8.0), CREAM)
	for yaw in [0.0, PI / 2, PI, -PI / 2]: clock_face(k, t + Vector3(sin(yaw) * 4.1, 30.4, cos(yaw) * 4.1), 2.5, yaw)
	k.box("concrete", t + Vector3(0, 34.2, 0), Vector3(9.6, 0.8, 9.6), LIME)
	k.drum("paint", t + Vector3(0, 34.6, 0), 6.4, 0.2, 11.0, COPPER, true, 4)
	k.lit(t + Vector3(0, 46.0, 0), Vector3(0.7, 0.9, 0.7), GOLD, 1.6)
	# Market stalls, tables, strings of lamps across the square.
	for i in 14:
		var x := -hx + 8.0 + (i % 7) * (hx * 2.0 - 16.0) / 6.0
		var z := 14.0 if i < 7 else 25.0
		if absf(x) < 5.0: continue
		var col: Color = PASTEL[i % 6]
		for q2 in 4: k.tube("metal", Vector3(x - 1.8 + (q2 % 2) * 3.6, 0, z - 1.1 + (q2 / 2) * 2.2), Vector3(x - 1.8 + (q2 % 2) * 3.6, 2.6, z - 1.1 + (q2 / 2) * 2.2), 0.04, Kit.WOOD, false, 5)
		for q2 in 5: k.box("paint", Vector3(x - 1.6 + q2 * 0.8, 2.75, z), Vector3(0.8, 0.08, 3.0), col if q2 % 2 else Color(0.82, 0.80, 0.75), false, Vector3(0.12, 0, 0))
		k.box("paint", Vector3(x, 0.5, z), Vector3(3.4, 1.0, 1.3), Kit.WOOD * 0.8)
		for q2 in 10: k.drum("paint", Vector3(x - 1.4 + (q2 % 5) * 0.7, 1.0, z - 0.3 + (q2 / 5) * 0.6), 0.22, 0.13, 0.25, FLOWERS[(q2 + i) % 4] if i % 3 else [Color(0.70, 0.34, 0.06), LEAF][q2 % 2], false, 6)
		k.lit(Vector3(x, 2.45, z), Vector3(0.24, 0.2, 0.24), GOLD, 1.3)
		k.person("idle", Vector3(x, 0.02, z - 1.5), 0.0)
		if i % 2: k.person("idle", Vector3(x + 0.6, 0.02, z + 1.7), PI)
	for i in 6: parasol(k, -hx + 7 + (i % 3) * 6.0 + (0.0 if i < 3 else hx * 2.0 - 26.0), -2.0 - (i % 2) * 5.0, PASTEL[(i + 1) % 6])
	for i in 5: bulbs(k, Vector3(-hx + 1, 7.5, 6.0 + i * 6.0), Vector3(hx - 1, 7.5, 6.0 + i * 6.0), 1.6)
	for side in [-1.0, 1.0]:
		k.tree(Vector3(side * 17.0, 0, -18.0), 2.2, Color(0.50, 0.30, 0.08))
		k.seat(Vector3(side * 13.0, 0, -18.0), side * PI / 2, 2)
		k.lamp(Vector3(side * 9.0, 0, 4.0), 0.4, 0, true, 3.8)
	for i in 10: stroller(k, Vector3(k.rng.randf_range(-hx + 3, hx - 3), 0.04, 19.6), Vector3(k.rng.randf_range(-hx + 3, hx - 3), 0.04, -24.0 + i))

# ------------------------------------------------------------------ Eastside

static func campus(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	k.rng.seed = 48
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.PAVING, Color(0.56, 0.54, 0.51))
	k.floor_(-hx + 3, hx - 3, -7, 9, Kit.GRASS, Color(0.24, 0.44, 0.19), 0.02)
	# Back to back: fire station and hospital on Market Street, school and flats on North Avenue.
	model(k, "harborlight-hospital", -34, 30, 0, 2.6, Vector3(9.8, 8.3, 8.6))
	model(k, "ember-fire-station", 2, 31, 0, 2.4, Vector3(10.6, 6.7, 7.6))
	model(k, "sageworks-offices", 36, 31, 0, 2.6, Vector3(8.7, 12.0, 7.0))
	model(k, "willowbrook-school", -33, -29, PI, 2.7, Vector3(11.3, 5.0, 7.7))
	model(k, "meadow-apartments", 4, -30, PI, 2.4, Vector3(9.1, 11.9, 7.6))
	model(k, "freshfield-market", 37, -28, PI, 2.3, Vector3(9.4, 3.3, 7.0))
	k.board("ST. JUDE'S HOSPITAL", Vector3(-34, 1.6, hz - 1.4), 0, 0.6, Color(0.9, 0.3, 0.3), Color(0.85, 0.84, 0.80), 9.0)
	k.board("EASTSIDE SCHOOL", Vector3(-33, 1.6, -hz + 1.4), PI, 0.6, GOLD, Color(0.05, 0.14, 0.24), 9.0)
	for i in 9:
		k.tree(Vector3(-hx + 7 + i * 13.0, 0, 1.0 + (i % 2) * 4.0), 1.5 + (i % 3) * 0.3, [LEAF, BLOSSOM, Color(0.46, 0.34, 0.1)][i % 3])
		k.seat(Vector3(-hx + 12 + i * 12.0, 0, -8.6), 0.0, i % 3)
	for i in 6: bed(k, -50 + i * 20.0, 10.6, 8.0, 2.2, i)
	for i in 12: k.person("idle" if i % 2 else "walk", Vector3(-50 + i * 9, 0.03, -5.0 + (i % 4) * 3.0), i, Vector3(50 - i * 9, 0.03, 0))
	for i in 6: k.car(Vector3(-14.0 + (i % 2) * 33.0, 0.03, 17.0 + (i / 2) * 7.0), PI / 2)

# ------------------------------------------------------------------ the shore

static func lagoon(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	k.rng.seed = 49
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.TILES, Color(0.70, 0.62, 0.52))
	for pool: Array in [[-28.0, 4.0, 22.0, 15.0], [18.0, -8.0, 16.0, 12.0], [40.0, 14.0, 12.0, 10.0]]:
		var n := 26
		for i in n:
			var a := TAU * i / n
			k.box("concrete", Vector3(pool[0] + cos(a) * (pool[2] + 0.4), 0.14, pool[1] + sin(a) * (pool[3] + 0.4)), Vector3(TAU * pool[2] / n + 0.4, 0.3, 0.9), LIME, false, Vector3(0, atan2(cos(a) * pool[3], sin(a) * pool[2]) , 0))
		k.note(k.frame * AABB(Vector3(pool[0] - pool[2] - 1.0, 0, pool[1] - pool[3] - 1.0), Vector3(pool[2] * 2.0 + 2.0, 1.0, pool[3] * 2.0 + 2.0)))
		for i in 24:
			var u := (i + 0.5) / 24.0 * 2.0 - 1.0
			var rim := minf(1.0, absf(u) + 1.0 / 24.0)      # never past the kerb
			k.box("paint", Vector3(pool[0] + u * pool[2], 0.10, pool[1]), Vector3(pool[2] * 2.0 / 24.0 + 0.01, 0.06, maxf(0.4, pool[3] * 2.0 * sqrt(1.0 - rim * rim) + 0.5)), Color(0.05, 0.36, 0.44), false)
	# The hotel behind, stepping back as it climbs.
	for i in 6:
		k.mass(-40 + i * 5.0, 40 - i * 5.0, -hz + 2, -hz + 17 - i * 1.6, i * 3.4, 3.4, [Kit.BALCONY, Kit.FLATS, Kit.FLATS, Kit.FLATS], PASTEL[5].lerp(PASTEL[0], i * 0.08))
		k.lit(Vector3(0, i * 3.4 + 3.3, -hz + 17.1 - i * 1.6), Vector3(80 - i * 10.0, 0.08, 0.08), Color(1.0, 0.55, 0.6), 0.6)
	k.roof_sign("THE LAGOON", 0, 20.6, -hz + 7, 26, 2.4, Color(1.0, 0.5, 0.6))
	k.drum("paint", Vector3(-4, 0, 12), 4.2, 3.8, 1.0, Kit.WOOD, true, 12)
	k.tube("paint", Vector3(-4, 1, 12), Vector3(-4, 4.4, 12), 0.16, Kit.WOOD, true, 7)
	k.drum("paint", Vector3(-4, 3.6, 12), 5.0, 0.2, 2.4, Color(0.50, 0.38, 0.20), false, 12)
	k.person("idle", Vector3(-4, 1.02, 10), 0)
	for i in 18:
		var x := -hx + 5 + i * (hx * 2.0 - 10.0) / 17.0
		if i % 3 == 0: palm(k, x, hz - 3.0, i, 1.0)
		k.box("paint", Vector3(x, 0.36, hz - 7.0), Vector3(0.7, 0.12, 1.9), Color(0.82, 0.80, 0.76), false, Vector3(0.08, 0, 0))
		if i % 4 == 1: parasol(k, x + 0.9, hz - 7.0, PASTEL[i % 6], false)
		if i % 3 == 2: k.person("idle", Vector3(x, 0.03, hz - 9.5), i)
	for p: Array in [[-54, -10], [55, -12], [8, 30], [-2, -14], [58, 30], [-58, 30]]: palm(k, p[0], p[1], int(p[0]), 1.15)

# Sand from the promenade down into the sea, with what a beach has on it.
static func beach(k: Kit, x0: float, x1: float, z: float, n: int) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 500 + n
	var sand := Color(0.74, 0.62, 0.44)
	var x := x0
	while x < x1 - 0.1:
		var to := minf(x + 32.0, x1)
		k.ramp("concrete", Vector3((x + to) * 0.5, -3.2, z + 74.0), Vector3((x + to) * 0.5, 0.02, z - 0.6), to - x + 0.02, sand * k.rng.randf_range(0.97, 1.03), -5.0)
		k.box("concrete", Vector3((x + to) * 0.5, 0.3, z - 0.5), Vector3(to - x, 0.6, 0.5), LIME, false)
		x = to
	var y := func(pz: float) -> float: return 0.02 - (pz - z + 0.6) / 74.6 * 3.22
	var i := 0
	x = x0 + 8.0
	while x < x1 - 8.0:
		i += 1
		var pz: float = z + 7.0 + (i * 7 % 5) * 3.6
		var g: float = y.call(pz)
		if absf(x + 255.0) < 13.0:
			x += 7.0
			continue
		k.at(x, g, pz, k.rng.randf_range(-0.4, 0.4))
		match i % 5:
			0, 2:
				parasol(k, 0, 0, PASTEL[i % 6], false)
				k.box("paint", Vector3(1.4, 0.04, 0.4), Vector3(1.0, 0.05, 2.1), PASTEL[(i + 2) % 6], false)
				if i % 2: k.person("idle", Vector3(-1.4, 0, 0.5), i)
			1: Shores.palm(k.s, k.kit, Vector3(x, g - 0.1, z + 3.5), i, 1.1)
			3:
				for q in 3: k.box("paint", Vector3(q * 0.9, 0.9, 0), Vector3(0.55, 1.9, 0.09), PASTEL[(i + q) % 6], false, Vector3(0.12, 0.2, 0))
			4: k.person("walk", Vector3(0, 0, 6), 0, Vector3(18, 0, 6))
		x += 7.5
	# A lifeguard's tower, a volley net, a hut row.
	var mid := (x0 + x1) * 0.5 + 40.0
	var g: float = y.call(z + 20.0)
	k.at(mid, g, z + 20.0)
	for sx in [-1.2, 1.2]:
		for sz in [-1.2, 1.2]: k.tube("paint", Vector3(sx * 1.3, -0.3, sz * 1.3), Vector3(sx, 2.8, sz), 0.09, Kit.WOOD, true, 6)
	k.box("paint", Vector3(0, 2.8, 0), Vector3(3.6, 0.16, 3.6), Kit.WOOD)
	k.box("paint", Vector3(0, 4.0, -0.4), Vector3(2.4, 2.2, 2.2), Color(0.70, 0.16, 0.12))
	k.box("paint", Vector3(0, 5.2, 0), Vector3(3.8, 0.14, 3.8), Color(0.80, 0.78, 0.74), true, Vector3(0.12, 0, 0))
	k.ramp("paint", Vector3(0, -0.2, 7.4), Vector3(0, 2.86, 1.7), 1.2, Kit.WOOD)
	for h in 14:
		k.at(mid + 14 + h * 3.0, y.call(z + 3.4), z + 3.4)
		k.box("paint", Vector3(0, 1.2, 0), Vector3(2.4, 2.4, 2.4), PASTEL[h % 6])
		pitched(k, -1.2, 1.2, -1.2, 1.2, 2.4, 0.9, Color(0.80, 0.78, 0.74), PASTEL[h % 6], 0.2)
		k.box("paint", Vector3(0, 1.0, 1.22), Vector3(0.9, 1.9, 0.05), Color(0.82, 0.80, 0.76), false)
	k.at(0, 0, 0)

# A carousel horse, mid gallop, its nose towards -Z before it is turned.
static func horse(k: Kit, at: Vector3, yaw: float, col: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	var put := func(p: Vector3, size: Vector3, c: Color, tilt := 0.0) -> void: k.box("paint", at + b * p, size, c, false, Vector3(tilt, yaw, 0))
	put.call(Vector3(0, 0, 0), Vector3(0.40, 0.46, 1.05), col)
	put.call(Vector3(0, 0.04, 0.42), Vector3(0.44, 0.50, 0.40), col)
	put.call(Vector3(0, 0.40, -0.56), Vector3(0.24, 0.72, 0.32), col, -0.6)
	put.call(Vector3(0, 0.70, -0.92), Vector3(0.20, 0.24, 0.50), col, 0.35)
	put.call(Vector3(0, 0.58, -0.46), Vector3(0.10, 0.72, 0.16), GOLD * 0.8, -0.6)
	for x in [-0.07, 0.07]: put.call(Vector3(x, 0.88, -0.74), Vector3(0.05, 0.14, 0.05), col * 0.8)
	put.call(Vector3(0, 0.0, 0.78), Vector3(0.12, 0.60, 0.14), GOLD * 0.8, 0.5)
	put.call(Vector3(0, 0.25, 0.05), Vector3(0.44, 0.10, 0.50), Color(0.66, 0.10, 0.14))
	put.call(Vector3(0, 0.33, 0.28), Vector3(0.36, 0.14, 0.08), GOLD)
	for x in [-0.14, 0.14]:
		put.call(Vector3(x, -0.36, -0.52), Vector3(0.11, 0.46, 0.12), col, 0.9)
		put.call(Vector3(x, -0.56, -0.60), Vector3(0.10, 0.36, 0.10), col * 0.8, -0.5)
		put.call(Vector3(x, -0.38, 0.56), Vector3(0.12, 0.48, 0.13), col, -0.7)
		put.call(Vector3(x, -0.64, 0.80), Vector3(0.10, 0.36, 0.10), col * 0.8, -0.3)

static func funfair(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	k.rng.seed = 51
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.TILES, Color(0.50, 0.40, 0.42))
	# Carousel.
	var c := Vector3(-34, 0, 4)
	k.drum("paint", c, 8.4, 8.2, 0.5, Color(0.62, 0.14, 0.16), true, 20)
	k.drum("paint", c + Vector3.UP * 0.5, 1.6, 1.6, 5.2, Color(0.80, 0.70, 0.40), true, 12)
	k.drum("paint", c + Vector3.UP * 5.4, 9.0, 0.4, 3.6, Color(0.76, 0.24, 0.28), false, 16)
	for i in 16:
		var a := TAU * i / 16.0
		var p := c + Vector3(cos(a), 0, sin(a)) * (6.6 if i % 2 else 4.4)
		k.tube("metal", p + Vector3.UP * 0.5, p + Vector3.UP * 5.6, 0.05, Color(0.8, 0.66, 0.3), false, 5)
		var h := 1.5 + sin(i * 2.0) * 0.4
		horse(k, p + Vector3.UP * h, -a, PASTEL[i % 6])
		k.lit(c + Vector3(cos(a) * 8.9, 5.5, sin(a) * 8.9), Vector3(0.3, 0.3, 0.3), GOLD if i % 2 else Color(1.0, 0.4, 0.5), 1.4)
	# Helter-skelter.
	c = Vector3(36, 0, -14)
	for i in 8: k.drum("paint", c + Vector3.UP * i * 2.0, 4.0 - i * 0.25, 3.75 - i * 0.25, 2.0, Color(0.78, 0.18, 0.16) if i % 2 else Color(0.82, 0.80, 0.74), true, 14)
	k.drum("paint", c + Vector3.UP * 16, 3.4, 0.1, 4.0, Color(0.10, 0.36, 0.52), false, 12)
	for i in 40:
		var a := i * 0.42
		var b := (i + 1) * 0.42
		k.tube("paint", c + Vector3(cos(a) * (5.6 - i * 0.05), 0.6 + i * 0.36, sin(a) * (5.6 - i * 0.05)), c + Vector3(cos(b) * (5.6 - i * 0.05), 0.96 + i * 0.36, sin(b) * (5.6 - i * 0.05)), 0.55, Color(0.90, 0.66, 0.14), false, 6)
	# Swing chairs, stalls, dodgems under a lit roof.
	c = Vector3(2, 0, -18)
	k.tube("metal", c, c + Vector3.UP * 13, 0.5, Color(0.2, 0.5, 0.6), true, 10)
	k.drum("paint", c + Vector3.UP * 12, 5.5, 6.5, 1.4, Color(0.70, 0.52, 0.12), false, 14)
	for i in 14:
		var a := TAU * i / 14.0
		var top := c + Vector3(cos(a) * 6.0, 12.2, sin(a) * 6.0)
		var low := c + Vector3(cos(a) * 9.6, 5.0, sin(a) * 9.6)
		k.tube("metal", top, low, 0.03, Kit.DARK, false, 3)
		k.box("paint", low, Vector3(0.6, 0.6, 0.6), PASTEL[i % 6], false)
		k.lit(top + Vector3.UP * 0.4, Vector3(0.3, 0.3, 0.3), GOLD, 1.3)
	k.box("paint", Vector3(12, 5.0, 20), Vector3(28, 0.5, 16), Color(0.10, 0.20, 0.44))
	k.box("metal", Vector3(12, 0.1, 20), Vector3(28, 0.2, 16), Color(0.26, 0.27, 0.30))
	for x in [-1.6, 25.6]:
		for z in [12.4, 27.6]: k.tube("metal", Vector3(x, 0, z), Vector3(x, 5, z), 0.2, Color(0.75, 0.2, 0.3), true, 8)
	for i in 7: k.box("paint", Vector3(1 + i * 3.6, 0.6, 16 + (i * 5 % 8)), Vector3(1.4, 0.8, 2.2), PASTEL[i % 6], true, Vector3(0, i * 1.1, 0))
	for i in 27: k.lit(Vector3(-1.4 + i, 5.05, 28.05), Vector3(0.4, 0.3, 0.1), [Color(1, 0.3, 0.4), GOLD, Color(0.3, 0.8, 1.0)][i % 3], 1.4)
	k.note(k.frame * AABB(Vector3(-3, 0, 11), Vector3(30, 1.0, 18)))
	k.board("DODGEMS", Vector3(12, 6.3, 27.8), 0, 1.5, Color(1.0, 0.8, 0.3), Color(0.35, 0.05, 0.12), 14.0)
	for i in 7:
		var x := -hx + 8.0 + i * 7.0
		k.box("paint", Vector3(x, 0.6, -hz + 5), Vector3(5.6, 1.2, 2.4), PASTEL[i % 6])
		for q in 6: k.box("paint", Vector3(x - 2.5 + q, 3.2, -hz + 5.6), Vector3(1.0, 0.1, 4.0), Color(0.80, 0.78, 0.74) if q % 2 else PASTEL[(i + 1) % 6], false, Vector3(0.2, 0, 0))
		k.box("paint", Vector3(x, 1.6, -hz + 3.7), Vector3(5.6, 3.2, 0.2), PASTEL[(i + 2) % 6] * 0.7)
		k.board(["HOOPLA", "DUCKS", "FLOSS", "COCONUTS", "TOFFEE", "SHOOT", "DARTS"][i], Vector3(x, 3.9, -hz + 6.4), 0, 0.6, GOLD, Color(0.3, 0.05, 0.12), 5.0)
		k.person("idle", Vector3(x, 0.03, -hz + 8.6), PI)
	for i in 5: bulbs(k, Vector3(-hx + 4 + i * 24, 6.5, -hz + 9), Vector3(-hx + 14 + i * 22, 6.5, hz - 5), 1.4)
	k.board("THE FRONT", Vector3(-22, 7.0, hz - 1.4), 0, 1.6, Color(1.0, 0.45, 0.6), Color(0.08, 0.06, 0.14), 18.0)
	for d in [-8.0, 8.0]: k.tube("metal", Vector3(-22 + d, 0, hz - 1.4), Vector3(-22 + d, 8.6, hz - 1.4), 0.25, Color(0.8, 0.3, 0.45), true, 8)
	for i in 22: k.person("idle" if i % 3 == 0 else "walk", Vector3(k.rng.randf_range(-hx + 6, hx - 6), 0.03, k.rng.randf_range(-16, 10)), i, Vector3(k.rng.randf_range(-hx + 6, hx - 6), 0.03, k.rng.randf_range(8, 11)))

# Out over the water from the promenade: boards, lamps, a wheel, a pavilion at the end.
static func pier(k: Kit, x: float, z: float) -> void:
	k.at(x, 0.35, z)
	k.rng.seed = 52
	var long := 190.0
	k.ramp("paint", Vector3(0, -0.32, -4.0), Vector3(0, 0.0, 0.0), 14.0, Kit.WOOD)
	for i in 38:
		k.box("paint", Vector3(0, -0.2, 2.5 + i * 5.0), Vector3(16.0, 0.4, 4.96), Kit.WOOD * (0.86 + 0.07 * (i % 3)))
		if i % 2 == 0:
			for side in [-1.0, 1.0]:
				k.tube("metal", Vector3(side * 6.6, -9.0, 2.5 + i * 5.0), Vector3(side * 6.6, -0.4, 2.5 + i * 5.0), 0.28, Color(0.22, 0.28, 0.30), true, 8)
				k.tube("metal", Vector3(side * 6.6, -5.0, 2.5 + i * 5.0), Vector3(-side * 6.6, -0.6, 2.5 + i * 5.0), 0.09, Color(0.22, 0.28, 0.30), false, 5)
	for side in [-1.0, 1.0]:
		for i in 19:
			var at := Vector3(side * 7.6, 0, 5.0 + i * 10.0)
			k.lamp(at, 0.5, -side * PI / 2, true, 4.2) if i % 2 else k.seat(at + Vector3(-side * 0.7, 0, 3.0), side * PI / 2, i % 3)
			for h in [0.55, 1.05]: k.tube("metal", at - Vector3(0, -h, 5), at + Vector3(0, h, 5), 0.04, Color(0.75, 0.76, 0.74), false, 5)
			k._solid_box(at + Vector3.UP * 0.55, Vector3(0.12, 1.1, 10.0))
			if i < 18: bulbs(k, at + Vector3(0, 4.1, 0), at + Vector3(0, 4.1, 10), 0.6)
	# A wider deck for the wheel, then the pavilion.
	k.box("paint", Vector3(0, -0.22, 108), Vector3(46, 0.4, 44), Kit.WOOD * 0.9)
	for i in 12: k.tube("metal", Vector3(-20 + (i % 4) * 13.3, -9, 90 + (i / 4) * 18.0), Vector3(-20 + (i % 4) * 13.3, -0.4, 90 + (i / 4) * 18.0), 0.35, Color(0.22, 0.28, 0.30), true, 8)
	wheel(k, Vector3(0, 27.0, 108), 23.0)
	k.box("paint", Vector3(0, -0.22, 208), Vector3(40, 0.4, 40), Kit.WOOD * 0.9)
	for i in 9: k.tube("metal", Vector3(-17 + (i % 3) * 17, -9, 191 + (i / 3) * 17), Vector3(-17 + (i % 3) * 17, -0.4, 191 + (i / 3) * 17), 0.35, Color(0.22, 0.28, 0.30), true, 8)
	k.hall(-14, 14, 196, 222, 6.0, [["n", 0.0, 3.0, 4.0], ["s", 0.0, 3.0, 4.0]], Kit.PLAIN, PASTEL[1], Kit.PLAIN, Color(0.74, 0.70, 0.62), Color(0.7, 0.68, 0.64))
	k.drum("paint", Vector3(0, 6.4, 209), 12.0, 11.0, 2.0, Color(0.80, 0.78, 0.72), true, 20)
	dome(k, Vector3(0, 8.4, 209), 11.0, PASTEL[0], 20)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.drum("paint", Vector3(sx * 13, 6.2, 209 + sz * 12), 1.8, 1.8, 3.4, Color(0.80, 0.78, 0.72), false, 10)
			k.drum("paint", Vector3(sx * 13, 9.6, 209 + sz * 12), 2.2, 0.1, 3.0, PASTEL[1] * 0.7, false, 10)
	k.board("PIER BALLROOM", Vector3(0, 5.2, 195.6), PI, 1.2, Color(1.0, 0.8, 0.4), Color(0.3, 0.05, 0.12), 16.0)
	k.floor_(-13.6, 13.6, 196.4, 221.6, Kit.TILES, Color(0.60, 0.44, 0.30), 0.03)
	for i in 10: k.person("dance", Vector3(-9 + (i % 5) * 4.5, 0.04, 204 + (i / 5) * 7), i * 2.0)
	for i in 6: k.lit(Vector3(-10 + i * 4, 5.6, 209), Vector3(0.5, 0.5, 0.5), [GOLD, Color(1, 0.4, 0.7), Color(0.4, 0.8, 1)][i % 3], 1.5)
	for i in 14: stroller(k, Vector3(k.rng.randf_range(-5, 5), 0.02, 4.0 + i * 12), Vector3(k.rng.randf_range(-5, 5), 0.02, 4.0 + ((i * 5) % 14) * 12))
	k.at(0, 0, 0)

static func wheel(k: Kit, hub: Vector3, r: float) -> void:
	var white := Color(0.80, 0.80, 0.78)
	for side in [-1.0, 1.0]:
		for d in [-1.0, 1.0]: k.tube("metal", Vector3(d * 13.0, 0, hub.z + side * 5.4), hub + Vector3(0, 0, side * 2.4), 0.5, white, true, 10)
		var n := 32
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var p := hub + Vector3(cos(a) * r, sin(a) * r, side * 1.6)
			var q := hub + Vector3(cos(b) * r, sin(b) * r, side * 1.6)
			k.tube("metal", p, q, 0.18, white, false, 6)
			if i % 2 == 0: k.tube("metal", hub + Vector3(0, 0, side * 1.6), p, 0.07, white, false, 4)
			k.lit(p + Vector3(0, 0, side * 0.24), Vector3(0.5, 0.5, 0.12), [Color(1.0, 0.35, 0.55), Color(0.4, 0.8, 1.0), GOLD, Color(0.7, 0.5, 1.0)][i % 4], 1.5)
			var m := hub + Vector3(cos(a) * r * 0.55, sin(a) * r * 0.55, side * 1.75)
			k.lit(m, Vector3(0.35, 0.35, 0.1), GOLD, 1.2)
	k.tube("metal", hub - Vector3(0, 0, 3.2), hub + Vector3(0, 0, 3.2), 1.1, Color(0.70, 0.20, 0.26), false, 14)
	for i in 16:
		var a := TAU * i / 16.0
		var p := hub + Vector3(cos(a) * r, sin(a) * r, 0)
		k.tube("metal", p - Vector3(0, 0, 1.6), p + Vector3(0, 0, 1.6), 0.10, white, false, 5)
		k.drum("paint", p - Vector3.UP * 2.6, 1.15, 1.25, 1.0, PASTEL[i % 6], false, 10)
		k.drum("glass", p - Vector3.UP * 1.6, 1.2, 1.2, 1.0, Color(0.5, 0.7, 0.8), false, 10)
		k.drum("paint", p - Vector3.UP * 0.6, 1.4, 0.3, 0.6, PASTEL[(i + 1) % 6], false, 10)

# ------------------------------------------------------------------ the port

static func stadium(k: Kit, r: Rect2) -> void:
	_centre(k, r)
	k.rng.seed = 53
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.PAVING, Color(0.52, 0.51, 0.50))
	k.floor_(-40, 40, -20, 20, Kit.GRASS, Color(0.20, 0.46, 0.17), 0.03)
	var white := Color(0.80, 0.80, 0.76)
	for l: Array in [[-37, 37, -17.2, -17], [-37, 37, 17, 17.2], [-37.2, -37, -17, 17], [37, 37.2, -17, 17], [-0.1, 0.1, -17, 17], [-37, -26, -9, -8.8], [-37, -26, 8.8, 9], [-26.2, -26, -9, 9], [26, 37, -9, -8.8], [26, 37, 8.8, 9], [26, 26.2, -9, 9]]: k.line(l[0], l[1], l[2], l[3], white, 0.045)
	for i in 20:
		var a := TAU * i / 20.0
		k.box("paint", Vector3(cos(a) * 6, 0.045, sin(a) * 6), Vector3(1.9, 0.02, 0.2), white, false, Vector3(0, PI / 2 - a, 0))
	for side in [-1.0, 1.0]:
		for z in [-3.0, 3.0]: k.tube("paint", Vector3(side * 37, 0, z), Vector3(side * 37, 2.4, z), 0.07, white, true, 6)
		k.tube("paint", Vector3(side * 37, 2.4, -3), Vector3(side * 37, 2.4, 3), 0.07, white, false, 6)
	# Four stands with gaps at the corners to walk in by.
	var seats := [Color(0.60, 0.10, 0.10), Color(0.08, 0.22, 0.46)]
	for stand: Array in [[Vector3(0, 0, -21), 0.0, 78.0], [Vector3(0, 0, 21), PI, 78.0], [Vector3(-42, 0, 0), PI / 2, 36.0], [Vector3(42, 0, 0), -PI / 2, 36.0]]:
		var keep := k.frame
		k.frame = keep * Transform3D(Basis(Vector3.UP, stand[1]), stand[0])
		var wide: float = stand[2]
		for i in 14:
			var h := 0.9 + i * 0.62
			k.box("concrete", Vector3(0, h * 0.5, -0.6 - i * 1.1), Vector3(wide, h, 1.12), Color(0.50, 0.50, 0.49), i % 2 == 0)
			k.box("paint", Vector3(0, h + 0.28, -0.85 - i * 1.1), Vector3(wide - 1.0, 0.5, 0.16), seats[(i / 4 + int(wide)) % 2], false)
			if i % 3 == 1:
				for q in int(wide / 6.0): k.sitter(Vector3(-wide * 0.5 + 2.5 + q * 6.0 + (i % 2) * 1.5, h + 0.4, -0.65 - i * 1.1), 0.0, 0.42, 0.2)
		k.ramp("concrete", Vector3(wide * 0.5 - 1.5, 0.0, 1.6), Vector3(wide * 0.5 - 1.5, 9.0, -15.4), 2.4, Color(0.44, 0.44, 0.43))
		k.mass(-wide * 0.5, wide * 0.5, -18.0, -16.0, 0, 13.0, [Kit.PLAIN, Kit.PLAIN, Kit.RIBBON, Kit.PLAIN], Color(0.60, 0.58, 0.55))
		k.box("metal", Vector3(0, 15.2, -9.0), Vector3(wide + 2.0, 0.35, 19.0), Color(0.72, 0.72, 0.70), true, Vector3(-0.16, 0, 0))
		for q in int(wide / 12.0) + 1:
			var x := -wide * 0.5 + 1.0 + q * (wide - 2.0) / int(wide / 12.0)
			k.tube("metal", Vector3(x, 13, -17), Vector3(x, 20, -17), 0.22, white, false, 6)
			k.tube("metal", Vector3(x, 20, -17), Vector3(x, 16.5, -1.0), 0.09, white, false, 5)
		for q in int(wide / 5.0): k.lit(Vector3(-wide * 0.5 + 2.5 + q * 5.0, 16.4, 0.2), Vector3(2.2, 0.5, 0.2), Color(1.0, 0.97, 0.9), 1.6)
		k.frame = keep
	k.board("PORTSIDE UNITED", Vector3(0, 10.0, hz - 0.4), 0, 2.2, Color(1.0, 0.35, 0.3), Color(0.06, 0.08, 0.14), 34.0)
	for i in 12: k.person("walk", Vector3(-30 + i * 5.4, 0.05, -12 + (i * 7 % 24)), 0, Vector3(30 - i * 5.4, 0.05, 12 - (i * 5 % 24)), 2.4)

static func container_yard(k: Kit, r: Rect2, n: int) -> void:
	_centre(k, r)
	k.rng.seed = 540 + n
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.ASPHALT, Color(0.40, 0.40, 0.41))
	var paints := [Color(0.46, 0.12, 0.09), Color(0.08, 0.22, 0.38), Color(0.10, 0.32, 0.26), Color(0.58, 0.36, 0.08), Color(0.42, 0.42, 0.42), Color(0.52, 0.22, 0.07)]
	for row_ in 4:
		var z := -hz + 9.0 + row_ * 17.0
		var x := -hx + 9.0
		while x < hx - 8.0:
			if k.rng.randf() < 0.84:
				var high := k.rng.randi_range(1, 4)
				for lane in 2:
					for h in maxi(1, high - lane * k.rng.randi_range(0, 2)):
						k.container(Vector3(x, h * 2.62, z + lane * 2.7), 0.0, paints[k.rng.randi() % 6])
			x += 13.2
		k.line(-hx + 3, hx - 3, z + 6.0, z + 6.2, Color(0.75, 0.6, 0.12), 0.03)
	# A straddle crane over two of the rows.
	k.gantry(Vector3(k.rng.randf_range(-hx * 0.5, hx * 0.5), 0, -hz + 18.5), 30.0, 17.0, true, Color(0.70, 0.44, 0.08))
	for sx in [-1.0, 1.0]: k.flood(Vector3(sx * (hx - 3), 0, hz - 4), sx * 0.6)
	k.forklift(Vector3(4, 0.02, hz - 9), 1.2)
	k.cabin(Vector3(-hx + 10, 0.02, hz - 5), 0.0, Color(0.42, 0.44, 0.40), "YARD %d" % (n % 9 + 1))
	k.fence(Vector3(-hx, 0, -hz + 0.3), Vector3(hx, 0, -hz + 0.3))
	for i in 4: k.person("walk", Vector3(-hx + 12 + i * 12, 0.03, hz - 8), 0, Vector3(hx - 12 - i * 8, 0.03, hz - 8))

static func ship(k: Kit, x: float, z: float, long: float, hull: Color, name: String, cargo: bool) -> void:
	k.at(x, -1.4, z)
	var hx := long * 0.5
	k.box("metal", Vector3(0, 2.6, 0), Vector3(long - 26.0, 9.0, 19.0), hull)
	k.box("metal", Vector3(0, -1.0, 0), Vector3(long - 26.0, 1.8, 19.1), Color(0.40, 0.09, 0.07), false)
	for i in 7:      # the bow narrows
		k.box("metal", Vector3(-hx + 13.0 - i * 2.4, 2.9 + i * 0.22, 0), Vector3(2.5, 9.6 + i * 0.4, 18.0 - i * 2.5), hull)
	for i in 4: k.box("metal", Vector3(hx - 12.0 + i * 1.8, 3.0, 0), Vector3(1.9, 8.2 - i * 0.4, 18.6 - i * 1.4), hull)
	for side in [-1.0, 1.0]:
		k.words(name, Vector3(-hx + 26, 5.0, side * 9.56), 0.0 if side > 0 else PI, 1.8, Color(0.85, 0.85, 0.82))
		k.rail(Vector3(-hx + 14, 7.1, side * 9.2), Vector3(hx - 14, 7.1, side * 9.2), Color(0.75, 0.75, 0.72))
	var b := hx - 23.0
	k.mass(b - 7, b + 7, -8, 8, 7.1, 14.0, Kit.RIBBON, Color(0.80, 0.79, 0.75))
	k.mass(b - 8, b + 4, -10.5, 10.5, 21.1, 3.4, Kit.GLASS, Color(0.80, 0.79, 0.75))
	k.drum("paint", Vector3(b + 3.5, 24.5, 0), 2.2, 2.0, 6.0, Color(0.58, 0.14, 0.10), true, 12)
	if cargo:
		var paints := [Color(0.46, 0.12, 0.09), Color(0.08, 0.22, 0.38), Color(0.10, 0.32, 0.26), Color(0.58, 0.36, 0.08), Color(0.44, 0.44, 0.43)]
		for i in int((long - 62.0) / 13.0):
			for lane in 6:
				for h in 1 + (i * 5 + lane * 3 + 1) % 3: k.container(Vector3(-hx + 24.0 + i * 13.0, 7.1 + h * 2.62, -7.2 + lane * 2.8), 0.0, paints[(i * 3 + lane + h * 2) % 5])
	k.at(0, 0, 0)

static func crane(k: Kit, x: float, z: float, col: Color) -> void:
	k.at(x, 0.03, z)
	for sx in [-8.0, 8.0]:
		for sz in [-9.0, 9.0]:
			k.box("metal", Vector3(sx, 17.0, sz), Vector3(1.5, 32.0, 1.5), col)
			k.box("metal", Vector3(sx, 0.7, sz), Vector3(3.4, 1.4, 1.8), Kit.DARK)
		k.box("metal", Vector3(sx, 13.0, 0), Vector3(1.2, 1.5, 18.0), col, false)
		k.tube("metal", Vector3(sx, 13.5, -9), Vector3(sx, 32, 9), 0.4, col, false, 6)
	for y in [13.0, 32.5]:
		for sz in [-9.0, 9.0]: k.box("metal", Vector3(0, y, sz), Vector3(17.0, 1.5, 1.2), col, false)
	for sx in [-2.6, 2.6]: k.box("metal", Vector3(sx, 33.8, 11.0), Vector3(1.1, 1.9, 74.0), col)
	for i in 12: k.box("metal", Vector3(0, 33.8, -24.0 + i * 6.4), Vector3(5.2, 0.5, 0.5), col, false)
	for sx in [-8.0, 8.0]: k.tube("metal", Vector3(sx, 33, 9), Vector3(0, 50, 5), 0.5, col, false, 7)
	k.tube("metal", Vector3(0, 50, 5), Vector3(0, 34.6, 46), 0.18, col, false, 5)
	k.tube("metal", Vector3(0, 50, 5), Vector3(0, 34.6, -24), 0.18, col, false, 5)
	k.box("metal", Vector3(0, 35.8, -14), Vector3(6.0, 4.0, 9.0), col * 0.8, false)
	k.box("glass", Vector3(0, 30.6, 20), Vector3(2.6, 2.6, 3.0), Color(0.5, 0.65, 0.7), false)
	for sx in [-1.0, 1.0]: k.tube("metal", Vector3(sx, 33, 30), Vector3(sx, 18, 30), 0.05, Kit.DARK, false, 4)
	k.container(Vector3(0, 15.2, 30), 0.0, Color(0.08, 0.22, 0.38))
	k.lit(Vector3(0, 50.4, 5), Vector3(0.7, 0.7, 0.7), Color(1.0, 0.15, 0.1), 2.0)
	k.lit(Vector3(0, 32.4, 14), Vector3(3.0, 0.2, 1.2), Color(1.0, 0.95, 0.85), 1.5)
	k.at(0, 0, 0)

static func quay(k: Kit) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 55
	k.floor_(428, 1062, 576, 699, Kit.SLAB, Color(0.47, 0.46, 0.45), 0.02)
	k.box("concrete", Vector3(778, -2.4, 700.4), Vector3(704, 4.9, 0.8), Color(0.42, 0.41, 0.39))
	for i in 6: crane(k, 480 + i * 105.0, 684.0, [Color(0.66, 0.16, 0.10), Color(0.12, 0.30, 0.46), Color(0.70, 0.46, 0.08)][i % 3])
	ship(k, 590, 714.0, 190.0, Color(0.07, 0.11, 0.17), "MIDNIGHT HAUL", true)
	ship(k, 850, 714.0, 210.0, Color(0.30, 0.07, 0.06), "STOOGE OF THE SEAS", true)
	for i in 5:
		var x := 470.0 + i * 128.0
		k.at(x, 0.03, 610)
		Red.shed(k, 60.0, 30.0, 40 + i)
		k.at(x + 48.0, 0.03, 612)
		for h in 3: k.container(Vector3(0, h * 2.62, -6 + h * 0.0), PI / 2, [Color(0.46, 0.12, 0.09), Color(0.10, 0.32, 0.26), Color(0.58, 0.36, 0.08)][(h + i) % 3])
		k.pallet(Vector3(4, 0, 8), i % 3)
		k.drums(Vector3(-5, 0, 9), 6)
	k.at(0, 0.03, 0)
	for z in [640.0, 641.4]: k.box("metal", Vector3(745, 0.06, z), Vector3(620, 0.12, 0.1), Kit.STEEL, false)
	for i in 40: k.drum("metal", Vector3(436 + i * 16.0, 0, 698.4), 0.35, 0.45, 0.7, Kit.DARK, true, 8)
	for i in 12: k.lamp(Vector3(450 + i * 52.0, 0, 652), 2.0, PI, false, 9.0)
	for i in 22: k.person("idle" if i % 3 == 0 else "walk", Vector3(450 + i * 27.0, 0.02, 634 + (i % 4) * 5.0), i, Vector3(470 + ((i * 7) % 22) * 27.0, 0.02, 646))
	k.at(0, 0, 0)
