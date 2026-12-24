extends RefCounted
# What stands on each lot of Midnight Interchange's lowland (midnight_lots.gd): narrow buildings of bars
# and offices with their signs down the side, tiled houses behind block walls, danchi slabs, konbini,
# bar lanes, pachinko halls. Every function builds one lot in the kit's local frame: x across the
# front, +Z towards the road, `w` by `d` metres about the middle. Neighbours leave a slit between them.

const Kit := preload("res://vault/city_kit.gd")
const B := preload("res://vault/redline_blocks.gd")
const Lots := preload("res://vault/midnight_lots.gd")

const RED := Color(1.0, 0.16, 0.10)
const BLUE := Color(0.16, 0.46, 1.0)
const WHITE := Color(0.92, 0.95, 1.0)
const YELLOW := Color(1.0, 0.76, 0.16)
const GREEN := Color(0.18, 0.86, 0.42)
const ORANGE := Color(1.0, 0.44, 0.10)
const SIGNS := [RED, WHITE, BLUE, YELLOW, GREEN, ORANGE, Color(0.95, 0.40, 0.62)]
const LANTERN := Color(1.0, 0.27, 0.10)
const PAPER := Color(1.0, 0.76, 0.44)
# Tile and mortar: what a Japanese side street is faced with.
const WALLS := [Color(0.62, 0.57, 0.49), Color(0.50, 0.50, 0.49), Color(0.56, 0.45, 0.37), Color(0.68, 0.65, 0.60), Color(0.40, 0.42, 0.45), Color(0.52, 0.40, 0.34), Color(0.58, 0.60, 0.58), Color(0.44, 0.37, 0.33)]
const MORTAR := [Color(0.72, 0.68, 0.60), Color(0.60, 0.56, 0.50), Color(0.66, 0.58, 0.46), Color(0.56, 0.58, 0.58), Color(0.74, 0.72, 0.68)]
const ROOFS := [Color(0.19, 0.22, 0.27), Color(0.30, 0.20, 0.16), Color(0.15, 0.25, 0.27), Color(0.25, 0.25, 0.26), Color(0.17, 0.20, 0.34)]
const TIMBER := Color(0.23, 0.155, 0.105)

const SHOPS := ["ラーメン 風", "そば処 やま", "喫茶 ほし", "たばこ", "薬局", "寿司 みなと", "本", "酒", "焼肉 炎", "カメラ", "花", "パン工房", "時計", "MARU TYRES", "整備 伊藤", "RADIO KOGA", "お好み焼き", "茶", "文具", "うどん 月", "SAKURA CLEANERS", "AUTO SORA", "カレー", "金物", "写真"]
const STACK := ["酒場", "カラオケ", "麻雀", "歯科", "BAR", "居酒屋", "焼鳥", "占い", "SNACK", "英会話", "サウナ", "質", "寿司", "整体", "CLUB", "法律", "ホテル", "ビリヤード", "珈琲", "塾"]
const FIRMS := ["深山建設", "MINATO FREIGHT", "東峰電機", "KAZE LOGISTICS", "山手運送", "SHIOMI OPTICAL", "夜間金庫", "HOSHI MOTORS"]

static func build(k: Kit) -> void:
	for i in Lots.LOTS.size():
		var lot: Array = Lots.LOTS[i]
		var turned: bool = lot[4] % 180 != 0
		var w: float = lot[3] - lot[2] if turned else lot[1] - lot[0]
		var d: float = lot[1] - lot[0] if turned else lot[3] - lot[2]
		k.rng.seed = 9000 + i * 137
		k.at((lot[0] + lot[1]) * 0.5, 0, (lot[2] + lot[3]) * 0.5, deg_to_rad(lot[4]))
		match lot[5]:
			"zakkyo": zakkyo(k, w, d, i)
			"arcade": pachinko(k, w, d, i)
			"shops": shops(k, w, d, i)
			"open": eatery(k, w, d, i)
			"konbini": konbini(k, w, d, i)
			"mansion": mansion(k, w, d, i)
			"danchi": danchi(k, w, d, i)
			"yokocho": yokocho(k, w, d, i)
			"house": house(k, w, d, i)
			"office": office(k, w, d, i)
			"coin": coin(k, w, d, i)
			"play": playground(k, w, d, i)
			"garden": allotment(k, w, d, i)
			"fuel": fuel(k, w, d, i)
			"unit": B.unit(k, w, d, i)
			"shed": B.shed(k, w, d, i)
			"yard": B.yard(k, w, d, i)
			"tanks": B.tanks(k, w, d, i)
			_: alley(k, w, d, i)

static func pave(k: Kit, w: float, d: float, col := Color(0.36, 0.35, 0.36)) -> void:
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5 + 1.4, Kit.PAVING, col, 0.008)

# ------------------------------------------------------------------ pieces

# A tiled roof over x0..x1, z0..z1: two slopes with rows of tile, a ridge with its end tiles, boards at
# the eaves. The ridge runs along x, or along z if `turned`.
static func tiled(k: Kit, x0: float, x1: float, z0: float, z1: float, y: float, rise: float, col: Color, turned := false, solid := true) -> void:
	var keep := k.frame
	k.frame = k.frame * Transform3D(Basis(Vector3.UP, PI / 2 if turned else 0.0), Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5))
	var hx: float = ((z1 - z0) if turned else (x1 - x0)) * 0.5 + 0.55
	var hz: float = ((x1 - x0) if turned else (z1 - z0)) * 0.5 + 0.75
	var drop := rise * hz / (hz - 0.75)
	var long := sqrt(hz * hz + drop * drop)
	var lean := atan2(drop, hz)
	for s in [-1.0, 1.0]:
		var mid := Vector3(0, rise - drop * 0.5, s * hz * 0.5)
		k.box("paint", mid, Vector3(hx * 2.0, 0.14, long), col, solid, Vector3(s * lean, 0, 0))
		var b := Basis.from_euler(Vector3(s * lean, 0, 0))
		var n := int(hx * 2.0 / 0.62)
		for i in n:
			k.box("paint", mid + b * Vector3(-hx + (i + 0.5) * hx * 2.0 / n, 0.09, 0), Vector3(0.16, 0.07, long), col * 1.35, false, Vector3(s * lean, 0, 0))
		k.box("paint", Vector3(0, rise - drop - 0.05, s * hz), Vector3(hx * 2.0, 0.2, 0.1), TIMBER, false)
		k.box("paint", Vector3(0, rise - drop + 0.1, s * (hz + 0.02)), Vector3(hx * 2.0 + 0.1, 0.14, 0.16), col * 0.7, false)
		for e in [-1.0, 1.0]:      # the gable, closed in steps under the slope
			for i in 4:
				var up := rise * (i + 0.5) / 4.0
				k.box("paint", Vector3(e * (hx - 0.6), up - 0.06, s * (hz - 0.75) * (1.0 - (i + 0.5) / 4.0) * 0.5), Vector3(0.12, rise / 4.0 + 0.02, (hz - 0.75) * (1.0 - (i + 0.5) / 4.0)), MORTAR[0] * 0.8, false)
			k.box("paint", mid + b * Vector3(e * hx, 0.02, 0), Vector3(0.12, 0.3, long + 0.1), col * 0.6, false, Vector3(s * lean, 0, 0))
	k.box("paint", Vector3(0, rise + 0.16, 0), Vector3(hx * 2.0 + 0.1, 0.34, 0.34), col * 0.62, false)
	for e in [-1.0, 1.0]:
		k.box("paint", Vector3(e * (hx + 0.08), rise + 0.28, 0), Vector3(0.2, 0.62, 0.52), col * 0.55, false)
	k.frame = keep

# A lean-to of tiles over a front.
static func eaves(k: Kit, x0: float, x1: float, z: float, y: float, out: float, col: Color) -> void:
	var t := Vector3(0.36, 0, 0)
	k.box("paint", Vector3((x0 + x1) * 0.5, y, z + out * 0.5), Vector3(x1 - x0, 0.1, out * 1.08), col, false, t)
	var n := int((x1 - x0) / 0.62)
	for i in n:
		k.box("paint", Vector3(x0 + (i + 0.5) * (x1 - x0) / n, y + 0.08, z + out * 0.5), Vector3(0.15, 0.06, out * 1.08), col * 1.35, false, t)
	k.box("paint", Vector3((x0 + x1) * 0.5, y - out * 0.19 - 0.05, z + out), Vector3(x1 - x0, 0.12, 0.08), TIMBER, false)

static func lantern(k: Kit, where: Vector3, size := 1.0, col := LANTERN) -> void:
	k.drum("glow", where + Vector3.DOWN * 0.3 * size, 0.13 * size, 0.21 * size, 0.18 * size, Color(col, 0.62), false, 9)
	k.drum("glow", where + Vector3.DOWN * 0.12 * size, 0.21 * size, 0.21 * size, 0.24 * size, Color(col, 0.72), false, 9)
	k.drum("glow", where + Vector3.UP * 0.12 * size, 0.21 * size, 0.13 * size, 0.18 * size, Color(col, 0.62), false, 9)
	for y in [-0.36, 0.3]:
		k.drum("paint", where + Vector3.UP * y * size, 0.12 * size, 0.12 * size, 0.07 * size, Color(0.05, 0.045, 0.04), false, 9)

# The split curtain over a doorway.
static func noren(k: Kit, x: float, y: float, z: float, wide: float, col: Color) -> void:
	k.tube("paint", Vector3(x - wide * 0.5, y, z), Vector3(x + wide * 0.5, y, z), 0.03, TIMBER, false, 5)
	for i in 4:
		k.box("paint", Vector3(x - wide * 0.5 + (i + 0.5) * wide / 4.0, y - 0.36, z), Vector3(wide / 4.0 - 0.04, 0.7, 0.03), col * (1.0 if i % 2 else 0.88), false)
	k.box("paint", Vector3(x, y - 0.36, z + 0.02), Vector3(0.34, 0.34, 0.01), Color(0.85, 0.82, 0.74), false)

# A paper window with its lattice, lit from inside.
static func shoji(k: Kit, x: float, y: float, z: float, wide: float, tall: float, on: bool) -> void:
	if on:
		k.lit(Vector3(x, y, z), Vector3(wide, tall, 0.05), PAPER, 0.36)
	else:
		k.box("paint", Vector3(x, y, z), Vector3(wide, tall, 0.05), Color(0.46, 0.43, 0.38), false)
	for i in int(wide / 0.36) + 1:
		k.box("paint", Vector3(x - wide * 0.5 + i * wide / int(wide / 0.36), y, z + 0.035), Vector3(0.035, tall, 0.03), TIMBER, false)
	for i in 4:
		k.box("paint", Vector3(x, y - tall * 0.5 + i * tall / 3.0, z + 0.035), Vector3(wide + 0.06, 0.04, 0.03), TIMBER, false)

# Signs one above the other on a building's corner, a business to a floor.
static func stack(k: Kit, x: float, z: float, y0: float, count: int, step: float, n: int) -> void:
	for i in count:
		var col: Color = SIGNS[(n + i * 3) % SIGNS.size()]
		var text: String = STACK[(n * 5 + i * 7) % STACK.size()]
		var y := y0 + (i + 0.5) * step
		var tall := step - 0.16
		var pale := (n + i) % 3 != 0
		k.box("metal", Vector3(x, y, z + 0.68), Vector3(0.34, tall, 1.1), Kit.DARK, false)
		for s in [-1.0, 1.0]:
			if pale:
				k.lit(Vector3(x + s * 0.18, y, z + 0.68), Vector3(0.02, tall - 0.1, 1.0), Color(0.95, 0.93, 0.86), 0.42)
			else:
				k.lit(Vector3(x + s * 0.18, y, z + 0.68), Vector3(0.02, tall - 0.1, 1.0), col, 0.5)
			var letter := minf(tall / (text.length() + 0.3), 0.95 if text.length() < 4 else 0.7)
			if text.unicode_at(0) < 256:
				k.words(text, Vector3(x + s * 0.2, y, z + 0.68), s * PI / 2, minf(0.95 / text.length() * 1.5, 0.62), col if pale else Color(1, 1, 1))
			else:
				for c in text.length():
					k.words(text[c], Vector3(x + s * 0.2, y + ((text.length() - 1) * 0.5 - c) * letter, z + 0.68), s * PI / 2, letter * 0.92, (col * 0.75 if pale else Color(1, 1, 1)))
	k.box("metal", Vector3(x, y0 + count * step * 0.5, z + 0.1), Vector3(0.1, count * step, 0.1), Kit.DARK, false)

# A lit fascia: white acrylic with coloured lettering, or the other way about.
static func fascia(k: Kit, x0: float, x1: float, y: float, z: float, tall: float, text: String, col: Color, pale: bool) -> void:
	var mid := (x0 + x1) * 0.5
	k.box("metal", Vector3(mid, y, z + 0.12), Vector3(x1 - x0, tall, 0.24), Kit.DARK, false)
	k.lit(Vector3(mid, y, z + 0.25), Vector3(x1 - x0 - 0.1, tall - 0.1, 0.02), Color(0.95, 0.93, 0.87) if pale else col, 0.40)
	if pale:
		k.lit(Vector3(mid, y - tall * 0.5 + 0.12, z + 0.27), Vector3(x1 - x0 - 0.1, 0.14, 0.02), col, 0.7)
	var size := minf(tall * 0.66, (x1 - x0 - 0.5) / maxf(1.0, text.length() * (1.0 if text.unicode_at(0) > 255 else 0.62)))
	k.words(text, Vector3(mid, y + 0.04, z + 0.28), 0.0, size, col * 0.72 if pale else Color(1, 1, 1))

# What stands on a Japanese pavement.
static func clutter(k: Kit, x0: float, x1: float, z: float, n: int) -> void:
	var x := x0 + k.rng.randf_range(0.2, 1.0)
	while x < x1 - 0.5:
		match k.rng.randi() % 8:
			0, 1:
				k.vending(Vector3(x + 0.2, 0, z - 0.1), 0.0)
				x += 1.0
			2:
				k.bikes(Vector3(x, 0, z), 2 + n % 2)
				x += 1.2
			3:      # a folding sign, lit
				k.box("paint", Vector3(x, 0.55, z + 0.3), Vector3(0.5, 1.1, 0.3), Kit.DARK, false)
				k.lit(Vector3(x, 0.6, z + 0.46), Vector3(0.42, 0.9, 0.02), SIGNS[(n + int(x * 3.0)) % 7], 0.4)
			4:
				for i in 3:
					k.drum("paint", Vector3(x + i * 0.45, 0, z), 0.13, 0.18, 0.28, Color(0.50, 0.28, 0.18), false, 7)
					k.drum("paint", Vector3(x + i * 0.45, 0.28, z), 0.24, 0.05, 0.4 + 0.2 * (i % 2), Color(0.14, 0.32, 0.14), false, 6)
				x += 0.9
			5:
				k.crates(Vector3(x, 0, z), 4)
			_:
				pass
		x += k.rng.randf_range(1.5, 3.2)

# Pipes, meters and air conditioners down a side wall.
static func services(k: Kit, x: float, z0: float, z1: float, high: float, n: int) -> void:
	var s := signf(x)
	k.tube("metal", Vector3(x + s * 0.08, 0, z1 - 0.7), Vector3(x + s * 0.08, high, z1 - 0.7), 0.06, Color(0.55, 0.54, 0.50), false, 5)
	for i in mini(5, int(high / 3.2)):
		if (i + n) % 2:
			k.aircon(Vector3(x, 1.0 + i * 3.2, lerpf(z0, z1, 0.3 + 0.13 * (i % 3))), s * PI / 2)
	k.box("paint", Vector3(x + s * 0.1, 1.4, z1 - 1.6), Vector3(0.18, 0.5, 0.4), Color(0.62, 0.62, 0.58), false)

# ------------------------------------------------------------------ buildings

static func zakkyo(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.7
	var hz := d * 0.5 - 0.8
	var col: Color = WALLS[n % WALLS.size()]
	var floors := k.rng.randi_range(4, 9)
	var step := 3.3
	var high := 3.9 + floors * step
	pave(k, w, d)
	k.mass(-hx, hx, -hz, hz, 0, 3.9, [Kit.PLAIN, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], col * 0.8)
	var style: int = [Kit.RIBBON, Kit.FLATS, Kit.GLASS, Kit.RIBBON][n % 4]
	k.mass(-hx, hx, -hz, hz, 3.9, floors * step, [style, Kit.PLAIN if n % 2 else Kit.FLATS, Kit.FLATS, Kit.PLAIN], col)
	# A stair down one side of the front, open to the street at every landing.
	var sx := hx - 1.3
	k.box("concrete", Vector3(sx, high * 0.5, hz + 0.02), Vector3(2.5, high, 0.14), col * 0.6, false)
	for f in floors + 1:
		var y := 3.9 + f * step
		k.box("concrete", Vector3(sx, y + 0.45, hz + 0.16), Vector3(2.5, 1.05, 0.14), col * 1.12, false)
		k.lit(Vector3(sx, y - 0.5, hz + 0.12), Vector3(1.0, 0.09, 0.05), WHITE, 0.55)
	k.lit(Vector3(sx, 2.5, hz + 0.12), Vector3(1.7, 0.12, 0.08), WHITE, 0.6)
	k.box("paint", Vector3(sx, 1.1, hz + 0.1), Vector3(1.5, 2.2, 0.06), Color(0.10, 0.10, 0.12), false)
	# Glass on the landings side, each floor another trade with its name across it.
	for f in floors:
		if (f + n) % 3 != 2:
			var c: Color = SIGNS[(n + f * 2) % 7]
			fascia(k, -hx + 0.15, sx - 1.4, 3.9 + f * step + 0.42, hz, 0.72, STACK[(n * 3 + f * 5) % STACK.size()] if f % 2 else SHOPS[(n + f * 3) % SHOPS.size()], c, f % 2 == 0)
	stack(k, -hx + 0.1, hz + 0.1, 4.2, mini(floors, 7), minf(2.5, (high - 4.6) / mini(floors, 7)), n)
	if n % 2:
		stack(k, hx - 0.1, hz + 0.15, 4.6, mini(floors - 1, 5), 2.0, n + 11)
	ground_floor(k, -hx, sx - 1.35, hz, n)
	services(k, hx, -hz, hz, high, n)
	services(k, -hx, -hz, hz, high, n + 1)
	k.parapet(-hx, hx, -hz, hz, high, col * 0.9, 0.9)
	k.roof_gear(-hx, hx, -hz, hz, high)
	if n % 3 == 0:
		k.roof_sign([ "深夜急行", "MIDNIGHT", "月光ビール", "HOSHI TYRES"][n % 4], 0, high + 0.4, hz - 0.5, hx * 1.8, 1.8, SIGNS[(n + 2) % 7])
	clutter(k, -hx + 0.3, sx - 1.5, hz + 0.95, n)

# A shop at street level: glass, a lit fascia, a cloth or a lantern, the light on the pavement.
static func ground_floor(k: Kit, x0: float, x1: float, z: float, n: int) -> void:
	var units := maxi(1, int((x1 - x0) / 6.5))
	var wide := (x1 - x0) / units
	for u in units:
		var a := x0 + u * wide + 0.08
		var b := a + wide - 0.16
		var mid := (a + b) * 0.5
		var i := n + u * 5
		var col: Color = SIGNS[i % 7]
		if i % 4 == 3:       # a bar: timber, a paper lantern, a curtain
			k.box("paint", Vector3(mid, 1.5, z + 0.04), Vector3(b - a, 3.0, 0.08), TIMBER * 1.2, false)
			shoji(k, a + (b - a) * 0.28, 1.65, z + 0.1, (b - a) * 0.42, 1.5, true)
			k.box("paint", Vector3(b - 1.2, 1.1, z + 0.1), Vector3(1.4, 2.2, 0.05), Color(0.12, 0.09, 0.07), false)
			noren(k, b - 1.2, 2.35, z + 0.2, 1.6, [Color(0.10, 0.17, 0.34), Color(0.42, 0.10, 0.09), Color(0.16, 0.26, 0.18)][i % 3])
			lantern(k, Vector3(a + 0.45, 2.1, z + 0.4), 1.5)
			lantern(k, Vector3(b - 0.2, 2.1, z + 0.4), 1.5)
			eaves(k, a, b, z, 3.15, 1.0, ROOFS[i % 5])
		elif i % 7 == 5:     # shut for the night, and sprayed
			for r in 10:
				k.box("metal", Vector3(mid, 0.15 + r * 0.3, z + 0.05), Vector3(b - a - 0.3, 0.27, 0.08), Color(0.48, 0.50, 0.50) * (0.92 + 0.12 * (r % 2)), false)
			if i % 2:
				k.spray(load("res://graffiti.gd").tag(i), Vector3(mid, 1.4, z + 0.1), Vector3.BACK, Vector2(b - a - 0.8, 1.7))
		else:
			k.front(Vector3(a, 0, z + 0.03), Vector3(b, 0, z + 0.03), 3.1, Kit.SHOP, Color(0.5, 0.48, 0.48))
		if i % 4 != 3:
			fascia(k, a, b, 3.45, z, 0.72, SHOPS[(i * 7) % SHOPS.size()], col, i % 2 == 0)
		if i % 5 == 1:
			for q in 5:
				k.box("paint", Vector3(a + (q + 0.5) * (b - a) / 5.0, 2.95, z + 0.55), Vector3((b - a) / 5.0, 0.05, 1.1), col.lerp(Color(0.6, 0.55, 0.5), 0.35) if q % 2 else Color(0.8, 0.77, 0.7), false, Vector3(0.3, 0, 0))
		k.pool(Vector3(mid, 0, z + 1.9), i % 4 != 0, 4.2)

static func shops(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.6
	var hz := d * 0.5 - 0.8
	var col: Color = MORTAR[n % MORTAR.size()]
	pave(k, w, d)
	var floors := k.rng.randi_range(1, 3)
	var high := 3.9 + floors * 3.0
	k.mass(-hx, hx, -hz, hz, 0, 3.9, [Kit.PLAIN, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], col * 0.75)
	k.mass(-hx, hx, -hz, hz, 3.9, floors * 3.0, [Kit.FLATS, Kit.FLATS, Kit.FLATS, Kit.PLAIN], col)
	ground_floor(k, -hx, hx, hz, n)
	var bays := maxi(1, roundi(hx * 2.0 / 3.2))
	for f in floors:
		for b in bays:
			var x := -hx + (b + 0.5) * hx * 2.0 / bays
			if (b + f + n) % 3 == 0:
				k.balcony(x, 3.92 + f * 3.0, hz, hx * 2.0 / bays - 0.3, col * 0.9, n + b + f * 2)
			elif (b + f + n) % 3 == 1:
				k.aircon(Vector3(x + 0.8, 4.3 + f * 3.0, hz))
	services(k, hx, -hz, hz, high, n)
	if n % 3 != 2:
		var turned := hx < hz
		tiled(k, -hx, hx, -hz, hz, high, minf(minf(hx, hz) * 0.55, 2.8), ROOFS[(n * 3) % 5], turned)
	else:
		k.parapet(-hx, hx, -hz, hz, high, col, 0.7)
		k.roof_gear(-hx, hx, -hz, hz, high, false)
	if n % 2:
		stack(k, -hx + 0.1, hz + 0.1, 4.2, floors, 2.4, n)
	clutter(k, -hx + 0.4, hx - 0.4, hz + 0.95, n)
	if n % 4 == 0:
		k.person("idle", Vector3(-hx * 0.3, 0.02, hz + 1.9), k.rng.randf() * TAU)

# A tiled house in its own scrap of ground behind a block wall.
static func house(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.4
	var hz := d * 0.5 - 0.3
	var col: Color = MORTAR[(n * 3) % MORTAR.size()]
	var roof: Color = ROOFS[n % 5]
	k.floor_(-hx, hx, -hz, hz, Kit.GRAVEL, Color(0.40, 0.37, 0.32), 0.012)
	# The house takes one side, the car the other.
	var car_side := 1.0 if n % 2 else -1.0
	var roomy := w > 11.0
	var x0 := -hx + 0.6 if car_side > 0 else (-hx + 3.4 if roomy else -hx + 0.6)
	var x1 := hx - 0.6 if car_side < 0 else (hx - 3.4 if roomy else hx - 0.6)
	var z0 := -hz + 0.7
	var z1 := hz - 2.6
	var mid := (x0 + x1) * 0.5
	k.mass(x0, x1, z0, z1, 0, 3.0, Kit.FLATS, col)
	k.box("concrete", Vector3(mid, 0.16, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.2, 0.32, z1 - z0 + 0.2), Color(0.42, 0.41, 0.40), false)
	var ux1 := x1 - (0.0 if n % 3 else minf(2.6, (x1 - x0) * 0.35))
	k.mass(x0, ux1, z0, z1 - 1.1, 3.0, 2.8, [Kit.FLATS, Kit.FLATS, Kit.FLATS, Kit.PLAIN], col if n % 2 else TIMBER * 1.7)
	tiled(k, x0, ux1, z0, z1 - 1.1, 5.8, minf((z1 - z0) * 0.24, 2.2), roof, (ux1 - x0) < (z1 - z0) * 0.8)
	eaves(k, x0 - 0.3, x1 + 0.3, z1 - 1.1, 3.35, 1.9, roof)
	if ux1 < x1 - 0.5:
		k.box("paint", Vector3((ux1 + x1) * 0.5 + 0.2, 3.08, (z0 + z1 - 1.0) * 0.5), Vector3(x1 - ux1 + 0.6, 0.14, z1 - z0 - 0.6), roof, false, Vector3(0, 0, -0.12))
	# Porch, sliding door, a paper window, the air conditioner, washing.
	var dx := x0 + 1.4 if n % 2 else x1 - 1.4
	k.box("paint", Vector3(dx, 1.15, z1 + 0.06), Vector3(1.7, 2.1, 0.06), TIMBER, false)
	for i in 6:
		k.box("glass", Vector3(dx - 0.7 + i * 0.28, 1.2, z1 + 0.1), Vector3(0.2, 1.8, 0.02), Color(0.7, 0.62, 0.45), false)
	k.lit(Vector3(dx + 1.1, 2.1, z1 + 0.12), Vector3(0.18, 0.26, 0.14), PAPER, 0.9)
	k.box("concrete", Vector3(dx, 0.1, z1 + 0.7), Vector3(1.8, 0.2, 1.2), Color(0.5, 0.49, 0.47), false)
	shoji(k, (mid + (x1 if n % 2 else x0)) * 0.5, 1.6, z1 + 0.07, minf(2.4, (x1 - x0) * 0.36), 1.5, k.rng.randf() < 0.6)
	k.balcony(lerpf(x0, ux1, 0.5), 3.1, z1 - 1.1, minf(3.4, ux1 - x0 - 0.8), Color(0.62, 0.60, 0.56), n)
	services(k, x1, z0, z1, 3.0, n)
	# The wall on the street, its gate, the pine leaning over it.
	var gap := dx
	for run: Array in [[-hx, gap - 0.9], [gap + 0.9, (hx - 3.1) if car_side > 0 and roomy else hx]]:
		var a: float = run[0]
		if car_side < 0 and roomy:
			a = maxf(a, -hx + 3.1)
		if run[1] - a > 0.4:
			k.box("concrete", Vector3((a + run[1]) * 0.5, 0.65, hz), Vector3(run[1] - a, 1.3, 0.16), Color(0.52, 0.51, 0.49))
			k.box("concrete", Vector3((a + run[1]) * 0.5, 1.34, hz), Vector3(run[1] - a, 0.08, 0.24), Color(0.40, 0.39, 0.38), false)
	for s in [-0.95, 0.95]:
		k.box("concrete", Vector3(gap + s, 0.8, hz), Vector3(0.3, 1.6, 0.3), Color(0.45, 0.44, 0.43))
	k.lit(Vector3(gap - 0.95, 1.35, hz + 0.17), Vector3(0.24, 0.12, 0.02), PAPER, 0.7)
	if roomy:
		var cx := car_side * (hx - 1.7)
		if n % 3 != 1:
			k.car(Vector3(cx, 0.02, hz - 2.6), PI if n % 2 else 0.0)
		k.box("metal", Vector3(cx, 2.45, hz - 2.7), Vector3(2.9, 0.08, 4.8), Color(0.42, 0.46, 0.50), false)
		for z in [hz - 0.6, hz - 4.8]:
			k.tube("metal", Vector3(cx + car_side * 1.35, 0, z), Vector3(cx + car_side * 1.35, 2.45, z), 0.05, Color(0.7, 0.7, 0.7), true, 6)
	var px := -hx + 1.0 if car_side > 0 else hx - 1.0
	if absf(px - gap) > 1.4:
		pine(k, Vector3(px, 0, hz - 1.0), 0.9)
	for i in 3:
		k.box("paint", Vector3(lerpf(x0, x1, 0.2 + 0.3 * i), 0.35, z1 + 1.1 + 0.3 * (i % 2)), Vector3(0.9, 0.6, 0.6), Color(0.13, 0.25, 0.10) * (0.9 + 0.15 * i), false)
	k.drum("paint", Vector3(x1 + 0.4 if car_side < 0 else x0 - 0.35, 0, z0 + 1.5), 0.3, 0.3, 1.3, Color(0.7, 0.7, 0.68), false, 10)

# A garden pine: a crooked trunk with flat pads of needles.
static func pine(k: Kit, where: Vector3, size := 1.0) -> void:
	var bark := Color(0.22, 0.15, 0.11)
	var p := where
	for i in 4:
		var q := p + Vector3(k.rng.randf_range(-0.5, 0.5), k.rng.randf_range(0.75, 1.05), k.rng.randf_range(-0.4, 0.4)) * size
		k.tube("paint", p, q, (0.15 - 0.025 * i) * size, bark, false, 6)
		p = q
		if i > 0:
			for s in 2:
				var o := Vector3(k.rng.randf_range(0.4, 0.9) * (1 if s else -1), 0.1, k.rng.randf_range(-0.6, 0.6)) * size
				k.drum("paint", p + o, 0.75 * size, 0.35 * size, 0.24 * size, Color(0.09, 0.19, 0.085) * k.rng.randf_range(0.85, 1.2), false, 8)
	k.drum("paint", p, 0.8 * size, 0.2 * size, 0.42 * size, Color(0.10, 0.21, 0.09), false, 8)

# Long blocks of flats with their numbers on the ends.
static func danchi(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 1.2
	var deep := minf(d - 5.0, 10.0)
	var z0 := -d * 0.5 + 1.0
	var z1 := z0 + deep
	var floors := 4 + n % 3
	var col := Color(0.66, 0.63, 0.56) if n % 2 else Color(0.60, 0.62, 0.61)
	var high := 0.6 + floors * 3.0
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, Kit.PAVING, Color(0.38, 0.37, 0.36), 0.010)
	k.mass(-hx, hx, z0, z1, 0, high, [Kit.PLAIN, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], col)
	gable(k, -hx, z0, z1, 0.6, 3.0, floors, col, n)
	gable(k, hx, z0, z1, 0.6, 3.0, floors, col, n + 3)
	var bays := maxi(2, roundi(hx * 2.0 / 4.2))
	var bay := hx * 2.0 / bays
	for f in floors:
		var y := 0.6 + f * 3.0
		k.front(Vector3(-hx, y, z1 + 0.02), Vector3(hx, y, z1 + 0.02), 3.0, Kit.BALCONY, col * 0.9)
		k.box("concrete", Vector3(0, y + 0.02, z1 + 0.62), Vector3(hx * 2.0, 0.16, 1.24), col * 0.85, false)
		k.box("concrete", Vector3(0, y + 0.58, z1 + 1.2), Vector3(hx * 2.0, 0.96, 0.08), col * 1.08, false)
		for b in bays + 1:
			k.box("concrete", Vector3(-hx + b * bay, y + 1.5, z1 + 0.62), Vector3(0.1, 3.0, 1.2), col * 0.92, false)
		for b in bays:
			var x := -hx + (b + 0.5) * bay
			var r := k.rng.randi() % 5
			if r < 2:        # futons and washing over the rail
				k.box("paint", Vector3(x - 0.5, y + 0.72, z1 + 1.27), Vector3(1.1, 0.9, 0.06), [Color(0.72, 0.70, 0.66), Color(0.50, 0.58, 0.70), Color(0.72, 0.52, 0.48)][(b + f + n) % 3], false)
			elif r == 2:
				k.aircon(Vector3(x + 0.9, y + 0.42, z1 + 0.3))
			elif r == 3:
				for q in 4:
					k.box("paint", Vector3(x - 0.7 + q * 0.42, y + 1.6, z1 + 0.9), Vector3(0.34, 0.6, 0.02), [Color(0.7, 0.3, 0.3), Color(0.8, 0.8, 0.75), Color(0.25, 0.42, 0.6)][(q + f) % 3], false)
	k.box("concrete", Vector3(0, high + 0.12, (z0 + z1) * 0.5 + 0.3), Vector3(hx * 2.0 + 0.6, 0.3, deep + 1.6), col * 0.8, false)
	k.parapet(-hx, hx, z0, z1, high, col, 0.6)
	k.water_tank(Vector3(hx * 0.4, high, (z0 + z1) * 0.5), 1.3)
	for s in [-1.0, 1.0]:
		k.words(str(1 + n % 9), Vector3(s * (hx + 0.04), high - 2.6, (z0 + z1) * 0.5), s * PI / 2, 3.0, Color(0.20, 0.30, 0.42))
	# Stair towers behind, a hedge, bicycles, a bench under the lamp.
	for b in range(0, bays, 2):
		var x := -hx + (b + 1.0) * bay
		if x < hx - 1.0:
			k.box("concrete", Vector3(x, 1.4, z1 + 1.4), Vector3(2.2, 0.14, 1.4), col * 0.7, false)
			k.lit(Vector3(x, 1.3, z1 + 1.4), Vector3(0.9, 0.06, 0.3), WHITE, 0.8)
	for x in range(int(-hx) + 1, int(hx) - 1, 3):
		if x % 2 == 0:
			k.box("paint", Vector3(x, 0.4, z1 + 2.6), Vector3(2.4, 0.8, 0.8), Color(0.12, 0.24, 0.10) * k.rng.randf_range(0.85, 1.2), false)
	k.bikes(Vector3(-hx + 1.0, 0, d * 0.5 - 1.4), 4)
	k.lamp(Vector3(hx - 1.0, 0, d * 0.5 - 1.2), 0.9, PI, false, 4.8)
	if d > 14.0:
		k.seat(Vector3(0, 0, d * 0.5 - 1.6), PI, n % 3)

# A side wall with no rooms behind it: the pour lines of each storey, a stair window up the middle,
# downpipes, and on the taller ones an advertisement or the block's number.
static func gable(k: Kit, x: float, z0: float, z1: float, y0: float, step: float, floors: int, col: Color, n: int) -> void:
	var side := signf(x)
	var mid := (z0 + z1) * 0.5
	var high := step * floors
	for f in range(1, floors):
		k.box("concrete", Vector3(x + side * 0.03, y0 + f * step, mid), Vector3(0.06, 0.1, z1 - z0), col * 0.72, false)
	for f in floors:
		var y := y0 + (f + 0.55) * step
		k.box("metal", Vector3(x + side * 0.04, y, mid), Vector3(0.1, 1.25, 1.0), Kit.DARK, false)
		k.box("glow" if (f * 3 + n) % 4 == 0 else "glass", Vector3(x + side * 0.08, y, mid), Vector3(0.06, 1.1, 0.86), Color(0.95, 0.78, 0.45, 0.35) if (f * 3 + n) % 4 == 0 else Color(0.24, 0.31, 0.36), false)
	for z in [z0 + 0.5, z1 - 0.5]:
		k.tube("metal", Vector3(x + side * 0.12, 0.1, z), Vector3(x + side * 0.12, y0 + high, z), 0.07, Kit.STEEL * 0.8, false, 6)
	if z1 - z0 > 8.0 and floors > 3:
		var text: String = ["%d" % (n % 9 + 1), "空室あり", "学習塾", "%d" % (n % 7 + 2), "歯科 2F"][n % 5]
		var turn := PI / 2 * side
		if n % 5 in [0, 3]:      # (the estates have their own number)
			if y0 > 1.0:
				k.words(text, Vector3(x + side * 0.05, y0 + high - 2.4, mid + (z1 - z0) * 0.3), turn, 2.4, col * 0.5)
		else:
			k.board(text, Vector3(x + side * 0.16, y0 + high * 0.68, mid + (z1 - z0) * 0.28), turn, 1.0, WHITE, [BLUE, RED][n % 2] * 0.5, (z1 - z0) * 0.36)

static func mansion(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.7
	var hz := d * 0.5 - 1.6
	var col: Color = WALLS[(n * 5) % WALLS.size()]
	var floors := k.rng.randi_range(5, 11)
	var high := 4.0 + floors * 3.1
	pave(k, w, d, Color(0.42, 0.38, 0.35))
	k.mass(-hx, hx, -hz, hz, 0, 4.0, [Kit.LOBBY, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], col * 0.7)
	k.mass(-hx, hx, -hz, hz, 4.0, floors * 3.1, [Kit.BALCONY, Kit.FLATS, Kit.BALCONY, Kit.PLAIN], col)
	var bays := maxi(2, roundi(hx * 2.0 / 3.6))
	var bay := hx * 2.0 / bays
	for f in floors:
		var y := 4.0 + f * 3.1
		k.box("concrete", Vector3(0, y + 0.02, hz + 0.6), Vector3(hx * 2.0, 0.14, 1.2), col * 0.8, false)
		if n % 2:
			k.box("glass", Vector3(0, y + 0.58, hz + 1.16), Vector3(hx * 2.0, 0.95, 0.05), Color(0.34, 0.42, 0.44), false)
		else:
			k.box("concrete", Vector3(0, y + 0.55, hz + 1.16), Vector3(hx * 2.0, 0.95, 0.08), col * 1.15, false)
		k.box("metal", Vector3(0, y + 1.08, hz + 1.16), Vector3(hx * 2.0, 0.06, 0.08), Kit.STEEL, false)
		if f % 2 == 0:
			k.box("paint", Vector3(-hx + (k.rng.randi() % bays + 0.5) * bay, y + 0.75, hz + 1.24), Vector3(1.2, 0.85, 0.05), Color(0.70, 0.68, 0.62), false)
	for b in bays + 1:
		k.box("concrete", Vector3(-hx + b * bay, 4.0 + floors * 1.55, hz + 0.6), Vector3(0.12, floors * 3.1, 1.2), col * 0.9, false)
	k.box("concrete", Vector3(0, 3.8, hz + 1.0), Vector3(4.6, 0.24, 2.0), col * 1.1, false)
	k.lit(Vector3(0, 3.64, hz + 1.0), Vector3(3.0, 0.06, 0.4), PAPER, 0.8)
	fascia(k, -2.2, 2.2, 3.35, hz + 0.1, 0.5, ["COURT HOSHI", "メゾン風", "HILLS YAMATE", "コーポ月"][n % 4], [WHITE, YELLOW][n % 2], false)
	gable(k, -hx, -hz, hz, 4.0, 3.1, floors, col, n)
	k.parapet(-hx, hx, -hz, hz, high, col * 0.9)
	k.roof_gear(-hx, hx, -hz, hz, high)
	k.planter(-hx + 0.3, -2.8, hz + 0.5, hz + 1.3)
	k.planter(2.8, hx - 0.3, hz + 0.5, hz + 1.3)
	k.pool(Vector3(0, 0, hz + 2.0), true, 5.0)
	services(k, hx, -hz, hz, high, n)

static func office(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.7
	var hz := d * 0.5 - 1.2
	var col := Color(0.44, 0.45, 0.46) if n % 2 else Color(0.52, 0.47, 0.41)
	var floors := k.rng.randi_range(4, 8)
	var high := 4.2 + floors * 3.4
	pave(k, w, d)
	k.mass(-hx, hx, -hz, hz, 0, 4.2, [Kit.LOBBY, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], col * 0.75)
	k.mass(-hx, hx, -hz, hz, 4.2, floors * 3.4, [Kit.RIBBON, Kit.RIBBON, Kit.RIBBON, Kit.PLAIN], col)
	for f in floors:
		k.box("concrete", Vector3(0, 4.2 + f * 3.4, hz + 0.12), Vector3(hx * 2.0 + 0.2, 0.3, 0.3), col * 1.2, false)
	fascia(k, -hx + 0.5, hx - 0.5, 4.0, hz + 0.05, 0.9, FIRMS[n % FIRMS.size()], BLUE if n % 3 else RED, true)
	gable(k, -hx, -hz, hz, 4.2, 3.4, floors, col, n + 1)
	k.parapet(-hx, hx, -hz, hz, high, col)
	k.roof_gear(-hx, hx, -hz, hz, high)
	k.board(FIRMS[n % FIRMS.size()], Vector3(0, high + 1.6, hz - 0.4), 0.0, 1.5, WHITE, Color(0.06, 0.08, 0.14), hx * 1.8)
	services(k, hx, -hz, hz, high, n)
	clutter(k, -hx + 0.5, -1.5, hz + 1.2, n)

# A hall of silver balls: a front that is nothing but light.
static func pachinko(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.8
	var hz := d * 0.5 - 1.6
	var h := 5.4
	pave(k, w, d, Color(0.44, 0.40, 0.42))
	k.hall(-hx, hx, -hz, hz, h, [["s", 0.0, 2.4, 3.2]], Kit.PLAIN, Color(0.36, 0.33, 0.38), Kit.PLAIN, Color(0.50, 0.34, 0.36))
	k.floor_(-hx + 0.4, hx - 0.4, -hz + 0.4, hz - 0.4, Kit.TILES, Color(0.40, 0.16, 0.16), 0.03)
	k.mass(-hx, hx, -hz, hz, h + 0.3, 3.4, [Kit.PLAIN, Kit.PLAIN, Kit.PLAIN, Kit.PLAIN], Color(0.30, 0.28, 0.34))
	k.parapet(-hx, hx, -hz, hz, h + 3.7, Color(0.3, 0.28, 0.34))
	k.roof_gear(-hx, hx, -hz, hz, h + 3.7)
	# Bars of coloured light fanning up from the door, and the name.
	for i in int(hx * 2.0 / 0.8):
		var x := -hx + 0.5 + i * 0.8
		var t := absf(x) / hx
		if absf(x) > 2.8:
			k.lit(Vector3(x, 1.7, hz + 0.06), Vector3(0.12, 3.0, 0.05), [RED, YELLOW, WHITE][i % 3], 0.6)
		k.lit(Vector3(x, 4.0 + 2.2 * (1.0 - t * 0.4), hz + 0.06), Vector3(0.14, 4.0 * (1.0 - t * 0.4), 0.05), SIGNS[(i / 2 + n) % 7], 0.6)
	k.box("paint", Vector3(0, 6.6, hz + 0.3), Vector3(minf(12.0, hx * 1.5), 2.0, 0.3), Color(0.09, 0.03, 0.05), false)
	k.words("パチンコ ★ 月光", Vector3(0, 6.6, hz + 0.48), 0.0, 1.35, Color(1.0, 0.86, 0.4))
	for e in [-1.0, 1.0]:
		k.lit(Vector3(0, 6.6 + e * 1.06, hz + 0.42), Vector3(minf(12.2, hx * 1.52), 0.12, 0.1), RED, 1.0)
	k.box("concrete", Vector3(0, 3.5, hz + 0.9), Vector3(7.0, 0.2, 1.8), Color(0.2, 0.18, 0.2), false)
	k.lit(Vector3(0, 3.38, hz + 0.9), Vector3(6.4, 0.05, 1.4), YELLOW, 0.6)
	var rows := maxi(2, int((hx * 2.0 - 3.0) / 3.6))
	for r in rows + 1:
		var x := -hx + 1.5 + r * (hx * 2.0 - 3.0) / rows
		if absf(x) < 1.3:
			continue
		var count := int((hz * 2.0 - 5.0) / 0.8)
		k._solid_box(Vector3(x, 0.95, -0.8), Vector3(0.5, 1.9, count * 0.8))
		for i in count:
			var z := -0.8 - count * 0.4 + (i + 0.5) * 0.8
			for s in [-1.0, 1.0]:
				k.box("paint", Vector3(x + s * 0.14, 0.95, z), Vector3(0.24, 1.9, 0.74), Color(0.20, 0.16, 0.20), false)
				k.lit(Vector3(x + s * 0.27, 1.35, z), Vector3(0.02, 0.62, 0.52), SIGNS[(i + r * 2) % 7], 0.42)
				k.box("metal", Vector3(x + s * 0.3, 0.8, z), Vector3(0.12, 0.1, 0.6), Kit.STEEL * 1.5, false)
				k.lit(Vector3(x + s * 0.27, 1.82, z), Vector3(0.02, 0.1, 0.66), [RED, YELLOW][i % 2], 0.8)
				if (i * 3 + r + int(s) + n) % 4 == 0:
					k.drum("paint", Vector3(x + s * 0.85, 0, z), 0.19, 0.19, 0.47, Color(0.5, 0.1, 0.1), false, 9)
					k.sitter(Vector3(x + s * 0.85, 0.47, z), s * PI / 2, 0.47, 0.19)
	for i in 3:
		k.lit(Vector3(0, h - 0.7, -hz + 3.0 + i * (hz * 2.0 - 6.0) / 2.0), Vector3(hx * 1.6, 0.05, 0.3), WHITE, 0.8)
	k.light(Vector3(0, h - 0.6, 0), Vector3(0, 0, 0), 14.0, 5.0, Color(1.0, 0.86, 0.8), 74.0)
	k.box("paint", Vector3(0, 0.55, -hz + 1.6), Vector3(4.0, 1.1, 0.7), Color(0.5, 0.08, 0.1))
	k.person("work", Vector3(0.6, 0.03, -hz + 0.9), PI)
	k.person("idle", Vector3(1.2, 0.02, hz + 2.4), 2.0)
	k.bikes(Vector3(-hx + 0.6, 0, hz + 0.9), 5)
	door(k, 0.0, hz, 0.0)
	k.pool(Vector3(0, 0, hz + 2.4), true, 8.0)

static func door(k: Kit, x: float, z: float, y: float) -> void:
	k.s.set_meta("doors", k.s.get_meta("doors", []) + [[k.frame * Vector3(x, y + 0.2, z + 2.2), k.frame * Vector3(x, y + 0.2, z - 2.4)]])

# A small place to eat or buy, open to walk into, with rooms over it.
const TRADES := ["ramen", "izakaya", "cafe", "bath", "parts", "grocer", "sushi", "records"]
static func eatery(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.6
	var hz := d * 0.5 - 1.0
	var kind: String = TRADES[n % TRADES.size()]
	var h := 3.4
	var col: Color = MORTAR[n % 5]
	pave(k, w, d)
	room(k, -hx, hx, -hz, hz, h, kind, n)
	var up := 3.0 + 3.0 * (n % 2)
	k.mass(-hx, hx, -hz, hz, h + 0.3, up, [Kit.FLATS, Kit.FLATS, Kit.FLATS, Kit.PLAIN], col)
	if n % 3:
		tiled(k, -hx, hx, -hz, hz, h + 0.3 + up, minf(minf(hx, hz) * 0.55, 2.6), ROOFS[(n * 7) % 5], hx < hz)
	else:
		k.parapet(-hx, hx, -hz, hz, h + 0.3 + up, col, 0.8)
		k.roof_gear(-hx, hx, -hz, hz, h + 0.3 + up, false)
	k.balcony(-hx * 0.45, h + 0.4, hz, minf(3.2, hx), col * 0.85, n)
	clutter(k, 1.9, hx, hz + 1.0, n)
	services(k, hx, -hz, hz, h + up, n)

const NAMES := {"ramen": ["ラーメン 一番星", "ラーメン 夜風", "RAMEN KAZE"], "izakaya": ["居酒屋 月", "酒処 とうげ", "焼鳥 まる"], "cafe": ["喫茶 ドリフト", "COFFEE YAMATE", "喫茶 ほし"],
	"bath": ["月の湯", "松の湯", "峠の湯"], "parts": ["パーツ 山田", "PARTS KOGA", "タイヤ 伊藤"], "grocer": ["青果 みどり", "食料品", "米・酒"], "sushi": ["寿司 みなと", "回転寿司", "寿司 波"], "records": ["レコード 夜", "音盤堂", "TAPE CITY"],
	"noodle": ["そば処 やま"], "souvenir": ["おみやげ 峠"]}

# The shell and the fittings of one of those, between x0..x1 and z0..z1, its door in the middle of +z.
static func room(k: Kit, x0: float, x1: float, z0: float, z1: float, h: float, kind: String, n: int, title := "") -> void:
	var mid := (x0 + x1) * 0.5
	var warm := kind in ["ramen", "izakaya", "cafe", "sushi", "noodle", "souvenir"]
	var inside: Color = {"ramen": Color(0.60, 0.34, 0.24), "izakaya": Color(0.44, 0.30, 0.20), "cafe": Color(0.42, 0.34, 0.27), "bath": Color(0.60, 0.70, 0.70), "parts": Color(0.52, 0.53, 0.54), "grocer": Color(0.62, 0.62, 0.54), "sushi": Color(0.62, 0.54, 0.42), "records": Color(0.34, 0.26, 0.34), "noodle": Color(0.54, 0.42, 0.30), "souvenir": Color(0.58, 0.48, 0.36)}[kind]
	k.hall(x0, x1, z0, z1, h, [["s", mid, 1.35, 2.6]], Kit.PLAIN, MORTAR[n % 5] * 0.85, Kit.PLAIN, inside)
	k.floor_(x0 + 0.4, x1 - 0.4, z0 + 0.4, z1 + 0.05, Kit.TILES if kind in ["ramen", "bath", "grocer", "sushi"] else Kit.SLAB, {"ramen": Color(0.42, 0.16, 0.12), "bath": Color(0.56, 0.64, 0.66), "grocer": Color(0.52, 0.52, 0.48), "sushi": Color(0.42, 0.38, 0.32)}.get(kind, Color(0.34, 0.24, 0.17) if warm else Color(0.40, 0.40, 0.40)), 0.03)
	var i0 := x0 + 0.4
	var i1 := x1 - 0.4
	var b0 := z0 + 0.4
	var b1 := z1 - 0.4
	var name: String = title if title != "" else NAMES[kind][n % NAMES[kind].size()]
	var sign_col: Color = {"ramen": RED, "izakaya": ORANGE, "cafe": YELLOW, "bath": BLUE, "parts": BLUE, "grocer": GREEN, "sushi": WHITE, "records": Color(0.9, 0.4, 0.7), "noodle": ORANGE, "souvenir": YELLOW}[kind]
	# The front: timber and paper for the old trades, glass for the new.
	if warm or kind == "bath":
		for s in [-1.0, 1.0]:
			var wide: float = (x1 - x0) * 0.5 - 1.6
			k.box("paint", Vector3(mid + s * (1.5 + wide * 0.5), 1.35, z1 + 0.04), Vector3(wide, 2.7, 0.08), TIMBER * 1.25, false)
			if wide > 1.6:
				shoji(k, mid + s * (1.5 + wide * 0.5), 1.55, z1 + 0.1, wide - 0.7, 1.4, true)
			lantern(k, Vector3(mid + s * 1.75, 2.15, z1 + 0.42), 1.5)
		eaves(k, x0 - 0.1, x1 + 0.1, z1, h - 0.25, 1.2, ROOFS[n % 5])
		noren(k, mid, 2.62, z1 + 0.14, 2.6, {"ramen": Color(0.50, 0.08, 0.06), "izakaya": Color(0.09, 0.15, 0.30), "bath": Color(0.10, 0.22, 0.42)}.get(kind, Color(0.20, 0.27, 0.20)))
		fascia(k, mid - minf(3.6, (x1 - x0) * 0.42), mid + minf(3.6, (x1 - x0) * 0.42), h + 0.3, z1 + 0.05, 0.8, name, sign_col, n % 2 == 0)
	else:
		for s in [-1.0, 1.0]:
			var a: float = mid + s * 1.5
			var b: float = x1 - 0.1 if s > 0 else x0 + 0.1
			k.front(Vector3(minf(a, b), 0, z1 + 0.04), Vector3(maxf(a, b), 0, z1 + 0.04), 2.9, Kit.SHOP, Color(0.5, 0.5, 0.5))
		fascia(k, x0 + 0.1, x1 - 0.1, h + 0.2, z1 + 0.05, 0.95, name, sign_col, n % 2 == 0)
	k.pool(Vector3(mid, 0, z1 + 1.9), true, 4.6)
	k.light(Vector3(mid, h - 0.25, (z0 + z1) * 0.5), Vector3(mid, 0, (z0 + z1) * 0.5), 9.0, 3.6, Color(1.0, 0.74, 0.46) if warm else Color(1.0, 0.94, 0.84), 76.0)
	var deep := b1 - b0
	for i in maxi(1, int(deep / 3.5)):
		var z := b0 + (i + 0.5) * deep / maxi(1, int(deep / 3.5))
		if warm:
			for s in [-1.0, 1.0]:
				lantern(k, Vector3(mid + s * (i1 - i0) * 0.25, h - 0.75, z), 1.1, PAPER)
		else:
			k.lit(Vector3(mid, h - 0.12, z), Vector3((i1 - i0) * 0.6, 0.06, 0.22), WHITE, 0.8)
	match kind:
		"ramen", "sushi", "noodle", "izakaya":
			# The counter along the left, the kitchen behind it, tables down the right.
			var cx := i0 + minf(2.7, (i1 - i0) * 0.33)
			var long := deep - 2.4
			k.box("paint", Vector3(cx, 0.52, b0 + 0.6 + long * 0.5), Vector3(0.6, 1.04, long), TIMBER * 1.6)
			k.box("paint", Vector3(cx + 0.08, 1.07, b0 + 0.6 + long * 0.5), Vector3(0.8, 0.07, long + 0.1), Color(0.50, 0.33, 0.20), false)
			k.box("metal", Vector3(i0 + 0.45, 0.45, b0 + 0.6 + long * 0.5), Vector3(0.7, 0.9, long), Kit.STEEL)
			k.box("metal", Vector3(i0 + 0.5, 2.5, b0 + 0.6 + long * 0.5), Vector3(0.9, 0.4, long - 0.4), Kit.STEEL * 0.8, false)
			for i in int(long / 1.1):
				var z := b0 + 1.1 + i * 1.1
				k.drum("metal", Vector3(i0 + 0.45, 0.9, z), 0.22, 0.22, 0.3, Kit.STEEL * 1.3, false, 10)
				k.drum("metal", Vector3(cx + 0.85, 0, z), 0.04, 0.04, 0.7, Kit.STEEL, false, 6)
				k.drum("paint", Vector3(cx + 0.85, 0.68, z), 0.19, 0.19, 0.08, Color(0.55, 0.12, 0.09), false, 10)
				k.drum("paint", Vector3(cx + 0.18, 1.1, z), 0.07, 0.14, 0.08, Color(0.82, 0.80, 0.74), false, 9, Color(0.6, 0.34, 0.14))
				if (i + n) % 2 == 0:
					k.sitter(Vector3(cx + 0.85, 0.76, z), PI / 2, 0.73, 0.19)
			for i in 6:     # the day's dishes, written on strips
				k.box("paint", Vector3(i0 + 0.05, 1.95, b0 + 0.9 + i * (long - 0.6) / 6.0), Vector3(0.03, 0.62, 0.2), Color(0.84, 0.78, 0.62), false)
			k.person("work", Vector3(i0 + 1.35, 0.03, b0 + 0.6 + long * 0.4), -PI / 2)
			var tables := int((deep - 2.2) / 2.6)
			for i in tables:
				var z := b0 + 1.6 + i * 2.6
				if i1 - cx > 4.6:
					k.table(Vector3(i1 - 1.0, 0.03, z), Vector2(1.4, 0.8), 0.0, TIMBER * 1.8)
					for s in [-1.0, 1.0]:
						k.box("paint", Vector3(i1 - 1.0, 0.26, z + s * 0.78), Vector3(1.4, 0.46, 0.34), Color(0.40, 0.12, 0.09) if n % 2 else TIMBER)
						if (i + int(s) + n) % 3 != 0:
							k.sitter(Vector3(i1 - 0.75, 0.49, z + s * 0.78), 0.0 if s > 0 else PI, 0.46, 0.17)
					for q in 2:
						k.drum("paint", Vector3(i1 - 1.3 + q * 0.6, 0.82, z), 0.06, 0.12, 0.07, Color(0.82, 0.80, 0.74), false, 9)
			for i in 5:
				k.box("glass", Vector3(mid + 0.6 + i * 0.22, 1.9, b0 + 0.1), Vector3(0.09, 0.32, 0.09), [Color(0.3, 0.5, 0.25), Color(0.5, 0.3, 0.12), Color(0.7, 0.7, 0.6)][i % 3], false)
			k.box("paint", Vector3(mid + 1.0, 1.7, b0 + 0.1), Vector3(1.4, 0.05, 0.2), TIMBER, false)
		"cafe":
			k.box("paint", Vector3(mid, 0.55, b0 + 1.7), Vector3((i1 - i0) * 0.6, 1.1, 0.6), TIMBER * 1.5)
			k.box("metal", Vector3(mid - 0.8, 1.35, b0 + 1.7), Vector3(0.7, 0.5, 0.45), Kit.STEEL * 1.3, false)
			k.person("work", Vector3(mid + 0.4, 0.03, b0 + 0.8), PI)
			for i in 3:
				k.box("paint", Vector3(mid, 1.5 + i * 0.4, b0 + 0.12), Vector3((i1 - i0) * 0.55, 0.04, 0.24), TIMBER, false)
				for q in 8:
					k.drum("paint", Vector3(mid - (i1 - i0) * 0.24 + q * (i1 - i0) * 0.068, 1.53 + i * 0.4, b0 + 0.12), 0.05, 0.05, 0.16, MORTAR[(q + i) % 5], false, 7)
			for s in [-1.0, 1.0]:
				for i in maxi(1, int((deep - 4.0) / 2.3)):
					var at_ := Vector3(mid + s * ((i1 - i0) * 0.5 - 1.2), 0.03, b0 + 3.6 + i * 2.3)
					k.drum("paint", at_, 0.06, 0.06, 0.72, Kit.DARK, true, 8)
					k.drum("paint", at_ + Vector3.UP * 0.7, 0.45, 0.45, 0.05, TIMBER * 1.7, false, 14)
					for e in [-1.0, 1.0]:
						k.box("paint", at_ + Vector3(0, 0.23, e * 0.85), Vector3(0.8, 0.46, 0.5), Color(0.42, 0.10, 0.10))
						k.box("paint", at_ + Vector3(0, 0.62, e * 1.08), Vector3(0.8, 0.5, 0.1), Color(0.42, 0.10, 0.10), false)
					k.sitter(at_ + Vector3(0, 0.46, 0.82), 0.0, 0.46, 0.22)
		"bath":
			# The attendant's desk between the two doors, lockers, and the tub under a painted mountain.
			k.box("paint", Vector3(mid, 0.6, b1 - 2.6), Vector3(1.5, 1.2, 0.9), TIMBER * 1.6)
			k.person("work", Vector3(mid, 0.03, b1 - 3.6), PI)
			var zt := b0 + minf(3.4, deep * 0.36)
			k.box("concrete", Vector3(mid, 0.25, (b0 + zt) * 0.5), Vector3(i1 - i0 - 0.4, 0.5, zt - b0), Color(0.62, 0.70, 0.72))
			k.box("water", Vector3(mid, 0.51, (b0 + zt) * 0.5), Vector3(i1 - i0 - 1.2, 0.04, zt - b0 - 0.6), Color(0.14, 0.42, 0.48), false)
			k.box("paint", Vector3(mid, 1.9, b0 + 0.03), Vector3(i1 - i0 - 0.4, 2.0, 0.04), Color(0.34, 0.56, 0.74), false)
			for i in 7:
				k.box("paint", Vector3(mid, 1.05 + i * 0.2, b0 + 0.06), Vector3((i1 - i0) * (0.8 - i * 0.105), 0.21, 0.03), Color(0.20, 0.30, 0.48) if i < 5 else Color(0.86, 0.88, 0.90), false)
			for s in [-1.0, 1.0]:
				for i in maxi(1, int((b1 - zt - 1.0) / 0.9)):
					k.box("paint", Vector3(mid + s * ((i1 - i0) * 0.5 - 0.3), 0.95, zt + 0.7 + i * 0.9), Vector3(0.5, 1.9, 0.84), Color(0.46, 0.34, 0.22))
					for q in 3:
						k.box("paint", Vector3(mid + s * ((i1 - i0) * 0.5 - 0.57), 0.4 + q * 0.6, zt + 0.7 + i * 0.9), Vector3(0.03, 0.5, 0.74), Color(0.56, 0.42, 0.28), false)
			k.person("idle", Vector3(mid + 1.4, 0.03, zt + 1.2), 1.0)
		_:
			# Shelves in rows, a till by the door, the stock by trade.
			var rows := maxi(1, int((i1 - i0 - 2.4) / 2.3))
			for r in rows + 2:
				var x := i0 + 0.3 if r == 0 else (i1 - 0.3 if r == rows + 1 else i0 + 1.2 + (r - 0.5) * (i1 - i0 - 2.4) / rows)
				if absf(x - mid) < 1.0:
					continue
				var long := deep - (1.0 if r in [0, rows + 1] else 4.2)
				var tall := 2.1 if r in [0, rows + 1] else 1.45
				k.box("metal", Vector3(x, tall * 0.5, b0 + 0.4 + long * 0.5), Vector3(0.5, tall, long), Color(0.42, 0.42, 0.42))
				for q in int(tall / 0.42):
					for i in int(long / 0.5):
						var c := Vector3(x, 0.3 + q * 0.42, b0 + 0.65 + i * 0.5)
						for s in ([1.0] if r == 0 else ([-1.0] if r == rows + 1 else [-1.0, 1.0])):
							var o := c + Vector3(s * 0.28, 0, 0)
							if kind == "parts":
								if (q + i) % 3 == 0:
									k.tube("paint", o + Vector3(-0.08, 0, 0), o + Vector3(0.1, 0, 0), 0.19, Kit.TYRE, false, 10)
								else:
									k.box("paint", o, Vector3(0.18, 0.28, 0.4), SIGNS[(q * 2 + i + n) % 7] * 0.55, false)
							elif kind == "records":
								k.box("paint", o, Vector3(0.05, 0.34, 0.34), SIGNS[(q + i * 3 + n) % 7] * 0.6, false)
							elif q == 0 or i % 2:
								k.box("paint", o, Vector3(0.16, 0.24, 0.36), [Color(0.62, 0.30, 0.12), Color(0.28, 0.46, 0.16), Color(0.62, 0.16, 0.12), Color(0.70, 0.62, 0.26), Color(0.66, 0.64, 0.58)][(q * 2 + i + r) % 5], false)
							else:
								for g in 3:
									k.drum("paint", o + Vector3(0, -0.12, -0.13 + g * 0.13), 0.05, 0.045, 0.24, SIGNS[(g + i + q) % 7] * 0.6, false, 7)
			k.box("paint", Vector3(i1 - 1.6, 0.5, b1 - 1.2), Vector3(1.8, 1.0, 0.6), TIMBER * 1.6)
			k.box("metal", Vector3(i1 - 1.4, 1.14, b1 - 1.2), Vector3(0.42, 0.3, 0.36), Kit.DARK, false)
			k.person("work", Vector3(i1 - 1.5, 0.03, b1 - 2.0), PI)
			k.person("idle", Vector3(mid + 0.2, 0.03, b0 + deep * 0.35), PI / 2)
			if kind == "souvenir":
				for i in 4:
					k.box("paint", Vector3(mid - 1.8 + i * 1.2, 0.5, b0 + 0.6), Vector3(1.0, 1.0, 0.7), TIMBER * 1.6)
					for q in 4:
						k.box("paint", Vector3(mid - 2.1 + i * 1.2 + q * 0.22, 1.08, b0 + 0.6), Vector3(0.18, 0.16, 0.4), SIGNS[(q + i) % 7] * 0.6, false)
	door(k, mid, z1, 0.0)

# A convenience store in its own car park: striped band, glass front, aisles, a hot counter.
static func konbini(k: Kit, w: float, d: float, n: int, name := "") -> void:
	var hx := minf(w * 0.5 - 0.8, 10.0)
	var z0 := -d * 0.5 + 0.8
	var z1 := z0 + clampf(d * 0.6, 8.5, 12.0)
	var h := 3.6
	var stripes: Array = [[GREEN, WHITE, ORANGE], [BLUE, WHITE, RED], [RED, WHITE, YELLOW]][n % 3]
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5 + 1.4, Kit.ASPHALT, Color(0.33, 0.33, 0.34), 0.012)
	k.hall(-hx, hx, z0, z1, h, [["s", 0.0, 1.5, 2.7]], Kit.PLAIN, Color(0.66, 0.66, 0.64), Kit.PLAIN, Color(0.80, 0.80, 0.78))
	k.floor_(-hx + 0.4, hx - 0.4, z0 + 0.4, z1 + 0.05, Kit.TILES, Color(0.66, 0.66, 0.64), 0.03)
	for s in [-1.0, 1.0]:
		k.front(Vector3(1.55 if s > 0 else -hx + 0.1, 0, z1 + 0.04), Vector3(hx - 0.1 if s > 0 else -1.55, 0, z1 + 0.04), 2.9, Kit.SHOP, Color(0.7, 0.72, 0.72))
	for e: Array in [[Vector3(0, 3.5, z1 + 0.2), Vector3(hx * 2.0 + 0.4, 0.34, 0.4)], [Vector3(-hx - 0.1, 3.5, (z0 + z1) * 0.5), Vector3(0.3, 0.34, z1 - z0 + 0.6)], [Vector3(hx + 0.1, 3.5, (z0 + z1) * 0.5), Vector3(0.3, 0.34, z1 - z0 + 0.6)]]:
		for i in 3:
			k.lit(e[0] + Vector3.UP * (i - 1) * 0.36, e[1], stripes[i], 0.5)
	k.words(name if name != "" else ["ミッドナイト マート", "コンビニ 24", "DAILY KAZE 24"][n % 3], Vector3(0, 3.52, z1 + 0.43), 0.0, 0.62, Color(0.08, 0.12, 0.16))
	k.parapet(-hx, hx, z0, z1, h + 0.3, Color(0.6, 0.6, 0.58), 0.5)
	k.box("paint", Vector3(hx * 0.4, h + 0.9, (z0 + z1) * 0.5), Vector3(2.4, 1.2, 1.4), Color(0.6, 0.6, 0.58))
	for x in [-hx * 0.5, hx * 0.5]:
		k.lit(Vector3(x, h - 0.1, (z0 + z1) * 0.5), Vector3(0.3, 0.05, z1 - z0 - 2.0), WHITE, 1.0)
		k.light(Vector3(x, h - 0.2, (z0 + z1) * 0.5), Vector3(x, 0, (z0 + z1) * 0.5), 9.0, 3.6, Color(0.94, 0.97, 1.0), 76.0)
	# Fridges along the back, gondolas, the counter with its hot case.
	for i in int((hx * 2.0 - 5.0) / 1.05):
		var x := -hx + 1.1 + i * 1.05
		k.box("paint", Vector3(x, 1.05, z0 + 0.75), Vector3(1.0, 2.1, 0.7), Color(0.75, 0.76, 0.76))
		k.lit(Vector3(x, 1.15, z0 + 1.11), Vector3(0.9, 1.7, 0.02), Color(0.7, 0.86, 1.0), 0.3)
		for q in 4:
			for g in 5:
				k.box("paint", Vector3(x - 0.34 + g * 0.17, 0.5 + q * 0.42, z0 + 1.13), Vector3(0.1, 0.26, 0.03), SIGNS[(q * 2 + g + i) % 7] * 0.7, false)
	for r in 3:
		var x := -hx + 2.6 + r * 2.4
		if x > hx - 4.6:
			break
		var long := z1 - z0 - 5.0
		k.box("paint", Vector3(x, 0.7, z0 + 2.6 + long * 0.5), Vector3(0.9, 1.4, long), Color(0.70, 0.70, 0.68))
		for s in [-1.0, 1.0]:
			for q in 3:
				for i in int(long / 0.3):
					k.box("paint", Vector3(x + s * 0.47, 0.3 + q * 0.42, z0 + 2.75 + i * 0.3), Vector3(0.05, 0.28, 0.24), SIGNS[(i * 3 + q + r) % 7] * (0.5 + 0.1 * (i % 3)), false)
	k.box("paint", Vector3(hx - 2.2, 0.5, (z0 + z1) * 0.5), Vector3(0.7, 1.0, z1 - z0 - 3.6), Color(0.76, 0.74, 0.70))
	k.box("glass", Vector3(hx - 2.2, 1.25, z1 - 3.2), Vector3(0.6, 0.5, 1.1), Color(1.0, 0.8, 0.5), false)
	for i in 6:
		k.drum("paint", Vector3(hx - 2.25, 1.02, z1 - 3.6 + i * 0.16), 0.06, 0.06, 0.12, Color(0.62, 0.36, 0.14), false, 7)
	for i in 5:
		k.box("paint", Vector3(hx - 0.55, 1.3, z0 + 2.0 + i * 1.0), Vector3(0.24, 1.7, 0.9), SIGNS[(i + n) % 7] * 0.45, false)
	k.person("work", Vector3(hx - 1.3, 0.03, (z0 + z1) * 0.5 + 0.8), -PI / 2)
	k.person("idle", Vector3(-hx + 1.4, 0.03, z0 + 1.9), PI)
	k.person("idle", Vector3(hx - 3.3, 0.03, (z0 + z1) * 0.5 + 0.8), PI / 2)
	door(k, 0.0, z1, 0.0)
	# Outside: bins, bikes, bays, the sign on its pole, whoever is smoking by the wall.
	for i in 3:
		k.box("paint", Vector3(-hx + 0.8 + i * 0.62, 0.55, z1 + 0.6), Vector3(0.54, 1.1, 0.5), [Color(0.3, 0.42, 0.34), Color(0.42, 0.42, 0.44), Color(0.5, 0.34, 0.2)][i])
	k.bikes(Vector3(hx - 2.0, 0, z1 + 1.0), 3)
	for i in int(w / 2.8):
		var x := -w * 0.5 + 1.0 + i * 2.8
		k.line(x - 0.05, x + 0.05, z1 + 2.2, minf(z1 + 6.8, d * 0.5 + 0.8))
	if d * 0.5 - z1 > 5.5:
		k.car(Vector3(-w * 0.5 + 2.4, 0.02, z1 + 4.6), 0.0)
		k.car(Vector3(-w * 0.5 + 8.0, 0.02, z1 + 4.6), PI)
	for i in 2:
		k.person("idle", Vector3(-hx + 3.4 + i * 1.0, 0.02, z1 + 1.3 + 0.4 * i), i * 2.4)
	var px := w * 0.5 - 1.0
	k.tube("metal", Vector3(px, 0, d * 0.5 - 0.6), Vector3(px, 7.0, d * 0.5 - 0.6), 0.12, Color(0.7, 0.7, 0.7), true, 8)
	for i in 3:
		k.lit(Vector3(px, 6.0 + (1 - i) * 0.6, d * 0.5 - 0.6), Vector3(2.0, 0.58, 0.4), stripes[i], 0.6)
	k.words("24", Vector3(px, 6.0, d * 0.5 - 0.38), 0.0, 0.62, Color(0.08, 0.12, 0.16))
	k.words("24", Vector3(px, 6.0, d * 0.5 - 0.82), PI, 0.62, Color(0.08, 0.12, 0.16))
	k.pool(Vector3(0, 0, z1 + 2.4), false, 8.0)

# Two rows of bars a few feet wide, face to face across a lane, under strings of lanterns.
static func yokocho(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.6
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, Kit.PAVING, Color(0.30, 0.28, 0.28), 0.012)
	var lane := 1.9
	var rows := [[lane, d * 0.5 - 0.5, 1.0], [-d * 0.5 + 0.5, -lane, -1.0]]
	for row: Array in rows:
		var count := int(hx * 2.0 / 4.2)
		var wide := hx * 2.0 / count
		var deep: float = row[1] - row[0]
		var s: float = row[2]
		for i in count:
			var a := -hx + i * wide + 0.06
			var b := a + wide - 0.12
			var mid := (a + b) * 0.5
			var q := n + i * 3 + (7 if s > 0 else 0)
			var face: float = s * lane
			var tall := 3.0 + 2.6 * float(q % 3 > 0)
			k.mass(a, b, row[0], row[1], 0, tall, [Kit.PLAIN, Kit.PLAIN, Kit.PLAIN, Kit.PLAIN] if tall < 4 else [Kit.FLATS, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], [TIMBER * 1.9, MORTAR[q % 5] * 0.8, WALLS[q % 8] * 0.8][q % 3])
			var keep := k.frame
			k.frame = k.frame * Transform3D(Basis(Vector3.UP, PI if s > 0 else 0.0), Vector3(mid, 0, face))
			k.box("paint", Vector3(0, 1.3, 0.05), Vector3(b - a - 0.1, 2.6, 0.08), TIMBER * (1.1 + 0.3 * (q % 2)), false)
			shoji(k, -0.75, 1.55, 0.12, 1.5, 1.2, true)
			k.box("paint", Vector3(1.0, 1.05, 0.12), Vector3(1.1, 2.0, 0.05), Color(0.10, 0.07, 0.05), false)
			noren(k, 1.0, 2.2, 0.24, 1.3, [Color(0.10, 0.17, 0.34), Color(0.42, 0.09, 0.07), Color(0.34, 0.26, 0.12), Color(0.12, 0.24, 0.17)][q % 4])
			lantern(k, Vector3(-1.65, 2.0, 0.34), 1.3)
			fascia(k, -1.7, 1.7, 2.85, 0.06, 0.55, STACK[(q * 3) % STACK.size()], SIGNS[q % 7], q % 2 == 0)
			eaves(k, -wide * 0.5, wide * 0.5, 0.0, 3.2, 0.7, ROOFS[q % 5])
			if q % 3 == 0:
				for e in 2:
					k.drum("paint", Vector3(-1.2 + e * 0.8, 0, 0.62), 0.17, 0.17, 0.46, Color(0.5, 0.36, 0.2), false, 9)
				k.sitter(Vector3(-1.2, 0.46, 0.62), PI, 0.46, 0.17)
			elif q % 3 == 1:
				k.crates(Vector3(-0.9, 0, 0.4), 4)
			k.frame = keep
			if tall > 4:
				k.aircon(Vector3(mid, 3.9, face), 0.0 if s < 0 else PI)
			k.box("metal", Vector3(mid, tall + 0.15, (row[0] + row[1]) * 0.5), Vector3(wide, 0.1, deep), Color(0.36, 0.24, 0.18) if q % 2 else Color(0.28, 0.32, 0.34), false)
	for i in int(hx * 2.0 / 1.5):
		lantern(k, Vector3(-hx + 0.8 + i * 1.5, 3.9 - 0.25 * absf(sin(i * 0.9)), (-1.0 if i % 2 else 1.0) * 0.4), 1.0, LANTERN if i % 3 else PAPER)
	for x in [-hx, hx]:       # the gate at each end of the lane
		for s in [-1.0, 1.0]:
			k.tube("metal", Vector3(x, 0, s * (lane - 0.1)), Vector3(x, 4.3, s * (lane - 0.1)), 0.08, Color(0.45, 0.08, 0.06), true, 7)
		k.box("paint", Vector3(x, 4.5, 0), Vector3(0.2, 0.9, lane * 2.0 + 0.6), Color(0.40, 0.07, 0.05), false)
		for e in [-1.0, 1.0]:
			k.words("夜風横丁", Vector3(x + e * 0.12, 4.5, 0), e * PI / 2, 0.7, Color(1.0, 0.86, 0.5))
	k.light(Vector3(0, 3.8, 0), Vector3(0, 0, 0), 11.0, 3.4, Color(1.0, 0.52, 0.26), 76.0)
	k.pool(Vector3(-hx * 0.5, 0, 0), true, 5.0)
	k.pool(Vector3(hx * 0.5, 0, 0), true, 5.0)
	k.person("walk", Vector3(-hx + 1.0, 0.02, 0.3), 0.0, Vector3(hx - 1.0, 0.02, 0.3))
	for i in 3:
		k.person("idle", Vector3(-hx * 0.6 + i * hx * 0.6, 0.02, -0.7), i * 2.1)

# Pay-by-the-hour parking: numbered bays, flap locks, a machine under a yellow sign.
static func coin(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.ASPHALT, Color(0.30, 0.30, 0.31), 0.012)
	var rows := 1 if d < 14.0 else (2 if d < 26.0 else 4)
	for r in rows:
		var z: float = -hz + 3.4 if rows == 1 else ((-1.0 if r == 0 else 1.0) * (hz - 3.4) if rows == 2 else [-hz + 3.2, -2.8, 2.8, hz - 3.2][r])
		var count := int((w - 2.0) / 2.8)
		for i in count + 1:
			k.line(-count * 1.4 + i * 2.8 - 0.05, -count * 1.4 + i * 2.8 + 0.05, z - 2.4, z + 2.4)
		for i in count:
			var x := -count * 1.4 + (i + 0.5) * 2.8
			k.box("metal", Vector3(x, 0.07, z), Vector3(1.5, 0.1, 0.5), Color(0.72, 0.58, 0.12), false)
			k.box("concrete", Vector3(x, 0.09, z - 2.1), Vector3(1.7, 0.16, 0.2), Color(0.6, 0.6, 0.58), false)
			if k.rng.randf() < 0.42:
				k.car(Vector3(x, 0.02, z), 0.0 if k.rng.randf() < 0.5 else PI)
	k.box("paint", Vector3(hx - 1.0, 0.85, hz - 0.8), Vector3(0.7, 1.7, 0.5), YELLOW * 0.8)
	k.lit(Vector3(hx - 1.0, 1.3, hz - 0.54), Vector3(0.42, 0.3, 0.02), WHITE, 0.7)
	k.tube("metal", Vector3(hx - 1.0, 0, hz - 1.3), Vector3(hx - 1.0, 5.2, hz - 1.3), 0.08, Kit.DARK, true, 7)
	for s in [-1.0, 1.0]:
		k.lit(Vector3(hx - 1.0, 4.4, hz - 1.3 + s * 0.12), Vector3(1.5, 1.9, 0.02), YELLOW, 0.5)
		k.words("P", Vector3(hx - 1.0, 4.75, hz - 1.3 + s * 0.15), 0.0 if s > 0 else PI, 1.1, Color(0.05, 0.05, 0.06))
		k.words("駐車場", Vector3(hx - 1.0, 3.8, hz - 1.3 + s * 0.15), 0.0 if s > 0 else PI, 0.42, Color(0.05, 0.05, 0.06))
	if w > 14.0 and d > 14.0:
		k.lamp(Vector3(-hx + 1.0, 0, 0), 1.4, PI / 2, false, 6.4)
	else:
		k.pool(Vector3(0, 0, 0), false, 6.0)
	if n % 2:
		k.vending(Vector3(-hx + 1.0, 0, -hz + 0.7), 0.0)
	if n % 3 == 0:
		k.fence(Vector3(-hx + 0.2, 0, -hz + 0.2), Vector3(hx - 0.2, 0, -hz + 0.2), 1.8)

# Swings, a slide, a shut kiosk: the park at the end of every such street.
static func playground(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.GRAVEL, Color(0.44, 0.38, 0.29), 0.012)
	k.floor_(-hx + 1.0, hx - 1.0, hz - 2.6, hz - 1.0, Kit.PAVING, Color(0.44, 0.42, 0.40), 0.018)
	for i in int(w / 4.5):
		var x := -hx + 2.2 + i * 4.5
		if i % 2 == n % 2:
			k.tree(Vector3(x, 0, -hz + 1.8), k.rng.randf_range(1.0, 1.4), [Color(0.44, 0.16, 0.08), Color(0.16, 0.28, 0.10), Color(0.52, 0.34, 0.08)][(n + i) % 3])
		else:
			k.box("paint", Vector3(x, 0.45, -hz + 1.0), Vector3(3.6, 0.9, 0.9), Color(0.12, 0.24, 0.09), false)
	# The swings.
	var sx := -hx * 0.4
	for s in [-1.7, 1.7]:
		for e in [-0.8, 0.8]:
			k.tube("metal", Vector3(sx + s, 0, e), Vector3(sx + s, 2.4, 0), 0.05, [RED, BLUE, YELLOW][n % 3] * 0.7, false, 6)
	k.tube("metal", Vector3(sx - 1.7, 2.4, 0), Vector3(sx + 1.7, 2.4, 0), 0.05, [RED, BLUE, YELLOW][n % 3] * 0.7, false, 6)
	for s in [-0.7, 0.7]:
		for e in [-0.22, 0.22]:
			k.tube("metal", Vector3(sx + s + e, 0.5, 0.1), Vector3(sx + s + e, 2.4, 0), 0.015, Kit.STEEL, false, 4)
		k.box("paint", Vector3(sx + s, 0.48, 0.1), Vector3(0.5, 0.05, 0.2), TIMBER, false)
	# The slide.
	var lx := hx * 0.4
	k.box("paint", Vector3(lx, 0.8, -1.2), Vector3(1.0, 1.6, 1.0), GREEN * 0.5)
	k.box("metal", Vector3(lx, 0.82, 0.7), Vector3(0.8, 0.08, 3.2), Kit.STEEL * 1.4, false, Vector3(0.52, 0, 0))
	for s in [-0.42, 0.42]:
		k.box("paint", Vector3(lx + s, 0.95, 0.7), Vector3(0.05, 0.24, 3.2), YELLOW * 0.8, false, Vector3(0.52, 0, 0))
	if d > 15.0:
		k.box("concrete", Vector3(0, 0.12, hz * 0.45 - 1.0), Vector3(3.2, 0.24, 2.6), Color(0.5, 0.48, 0.44), false)
		k.box("paint", Vector3(0, 0.25, hz * 0.45 - 1.0), Vector3(2.9, 0.03, 2.3), Color(0.56, 0.48, 0.34), false)
	k.seat(Vector3(-hx * 0.5, 0, hz - 3.4), 0.0, n % 3)
	k.seat(Vector3(hx * 0.45, 0, hz - 3.4), 0.0, (n + 1) % 2)
	k.lamp(Vector3(0, 0, hz - 0.8), 0.8, PI, true, 4.4)
	k.vending(Vector3(hx - 1.2, 0, hz - 3.2), 0.0)
	k.bin(Vector3(hx - 2.2, 0, hz - 3.2))
	k.person("idle", Vector3(-1.0, 0.02, hz - 2.0), n)

# Vegetable rows, a plastic tunnel, a tool shed.
static func allotment(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.GRAVEL, Color(0.24, 0.18, 0.13), 0.012)
	var rows := int((d - 2.0) / 1.5)
	for r in rows:
		var z := -hz + 1.4 + r * 1.5
		if r % 5 == 4:
			continue
		k.box("rock", Vector3(-1.4, 0.08, z), Vector3(w - 5.4, 0.2, 0.7), Color(0.25, 0.18, 0.13), false)
		for i in int((w - 6.0) / 0.8):
			k.drum("paint", Vector3(-hx + 1.7 + i * 0.8, 0.14, z), 0.24, 0.08, 0.3 + 0.35 * float((r + n) % 3), [Color(0.17, 0.33, 0.10), Color(0.24, 0.38, 0.12), Color(0.12, 0.26, 0.10)][(r + n) % 3], false, 5)
	k.box("paint", Vector3(hx - 1.7, 1.1, -hz + 1.7), Vector3(2.4, 2.2, 2.2), TIMBER * 1.5)
	k.box("metal", Vector3(hx - 1.7, 2.3, -hz + 1.7), Vector3(2.8, 0.08, 2.7), Color(0.36, 0.24, 0.18), false, Vector3(0.1, 0, 0))
	if d > 13.0:
		for i in 5:
			var z := -hz + 4.6 + i * 1.2
			for q in 6:
				var a0 := PI * q / 6.0
				var a1 := PI * (q + 1) / 6.0
				k.tube("metal", Vector3(hx - 1.9 + cos(a0) * 1.4, sin(a0) * 1.7, z), Vector3(hx - 1.9 + cos(a1) * 1.4, sin(a1) * 1.7, z), 0.02, Kit.STEEL * 1.5, false, 4)
				if i < 4:
					var m := (a0 + a1) * 0.5
					k.box("glass", Vector3(hx - 1.9 + cos(m) * 1.4, sin(m) * 1.7, z + 0.6), Vector3(0.02, 0.86, 1.2), Color(0.75, 0.82, 0.80), false, Vector3(0, 0, m))
	k.drum("paint", Vector3(hx - 0.6, 0, hz - 1.2), 0.4, 0.42, 0.9, BLUE * 0.4, true, 12, Color(0.05, 0.08, 0.1))
	if n % 2:
		k.person("work", Vector3(-hx + 2.4, 0.02, hz - 0.9), PI)

static func fuel(k: Kit, w: float, d: float, n: int, name := "HOSHI 石油") -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz + 1.4, Kit.SLAB, Color(0.48, 0.47, 0.46), 0.012)
	# The kiosk behind.
	var h := 3.3
	k.hall(-hx + 1.0, hx - 1.0, -hz + 0.6, -hz + 5.6, h, [["s", 0.0, 1.3, 2.5]], Kit.PLAIN, Color(0.68, 0.67, 0.64), Kit.PLAIN, Color(0.66, 0.66, 0.62))
	k.floor_(-hx + 1.4, hx - 1.4, -hz + 1.0, -hz + 5.6, Kit.TILES, Color(0.5, 0.5, 0.48), 0.03)
	for s in [-1.0, 1.0]:
		k.front(Vector3(1.4 if s > 0 else -hx + 1.1, 0, -hz + 5.64), Vector3(hx - 1.1 if s > 0 else -1.4, 0, -hz + 5.64), 2.7, Kit.SHOP, Color(0.6, 0.6, 0.6))
	k.box("paint", Vector3(-hx * 0.45, 0.5, -hz + 2.6), Vector3(2.6, 1.0, 0.7), RED * 0.5)
	k.person("work", Vector3(-hx * 0.45, 0.03, -hz + 1.8), PI)
	for i in 4:
		k.box("metal", Vector3(hx * 0.35 + i * 1.1, 0.9, -hz + 1.4), Vector3(1.0, 1.8, 0.4), Color(0.6, 0.6, 0.58))
		for q in 3:
			for g in 4:
				k.drum("paint", Vector3(hx * 0.35 + i * 1.1 - 0.36 + g * 0.24, 0.3 + q * 0.55, -hz + 1.64), 0.08, 0.08, 0.3, SIGNS[(i + q + g) % 7] * 0.6, false, 7)
	k.light(Vector3(0, h - 0.2, -hz + 3.0), Vector3(0, 0, -hz + 3.0), 8.0, 3.2, Color(0.94, 0.97, 1.0), 76.0)
	door(k, 0.0, -hz + 5.6, 0.0)
	# Hoses hang from the roof here, not from pumps.
	var cz := hz - 3.6
	k.box("paint", Vector3(0, 5.3, cz), Vector3(w - 3.0, 0.7, 8.4), Color(0.82, 0.81, 0.78))
	k.lit(Vector3(0, 5.3, cz + 4.23), Vector3(w - 3.0, 0.5, 0.04), RED, 0.55)
	k.words(name, Vector3(0, 5.3, cz + 4.28), 0.0, 0.5, Color(1, 1, 1))
	for x in [-hx * 0.5, hx * 0.5]:
		k.box("concrete", Vector3(x, 2.5, cz - 2.6), Vector3(0.5, 5.0, 0.5), Color(0.7, 0.7, 0.68))
		k.lit(Vector3(x, 4.93, cz), Vector3(2.4, 0.05, 1.0), WHITE, 1.0)
		k.box("concrete", Vector3(x, 0.1, cz), Vector3(1.2, 0.2, 4.2), Color(0.62, 0.60, 0.56), false)
		k.fuel_pump(Vector3(x, 0.2, cz - 0.8))
		k.fuel_pump(Vector3(x, 0.2, cz + 0.9))
		for s in [-0.4, 0.4]:
			k.tube("paint", Vector3(x + s, 4.9, cz), Vector3(x + s, 2.2, cz + 0.2), 0.03, Color(0.07, 0.07, 0.08), false, 5)
	k.pool(Vector3(-hx * 0.5, 0, cz), false, 7.0)
	k.pool(Vector3(hx * 0.5, 0, cz), false, 7.0)
	k.car(Vector3(-hx * 0.5 + 2.4, 0.02, cz), 0.0)
	k.person("work", Vector3(-hx * 0.5 + 0.9, 0.02, cz + 2.6), 1.6)
	k.tyres(Vector3(hx - 1.8, 0, -hz + 6.6), 5)

# What is left between buildings: a way through with bins, pipes, a bicycle and somebody's plants.
static func alley(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.PAVING, Color(0.31, 0.30, 0.31), 0.010)
	k.box("concrete", Vector3(hx - 0.35, 0.02, 0), Vector3(0.4, 0.03, d), Color(0.20, 0.20, 0.21), false)
	if minf(w, d) < 6.0 and maxf(w, d) < 9.0 and n % 2:
		return
	match n % 6:
		0:
			k.vending(Vector3(-hx + 0.8, 0, 0), PI / 2)
			k.crates(Vector3(-hx + 0.8, 0, -hz + 1.0), 4)
		1:
			k.skip(Vector3(-hx + 1.4, 0, -hz + 0.9))
			k.bin(Vector3(-hx + 0.6, 0, 0.6))
		2:
			pine(k, Vector3(-hx + 1.2, 0, -hz + 1.2), 1.0)
			k.bikes(Vector3(-hx + 0.8, 0, hz - 1.2), 2)
		3:
			k.tyres(Vector3(-hx + 0.8, 0, -hz + 1.0), 4)
			k.drums(Vector3(-hx + 1.2, 0, 0.8), 3)
		4:      # a roadside shrine the size of a letterbox
			k.box("concrete", Vector3(-hx + 0.9, 0.35, -hz + 0.9), Vector3(1.0, 0.7, 1.0), Color(0.42, 0.41, 0.40))
			k.box("paint", Vector3(-hx + 0.9, 1.05, -hz + 0.9), Vector3(0.7, 0.7, 0.6), RED * 0.45, false)
			k.lit(Vector3(-hx + 0.9, 1.0, -hz + 1.21), Vector3(0.4, 0.4, 0.02), PAPER, 0.7)
			tiled(k, -hx + 0.75, -hx + 1.05, -hz + 0.75, -hz + 1.05, 1.42, 0.3, ROOFS[0], false, false)
			k.pool(Vector3(-hx + 0.9, 0, -hz + 1.8), true, 2.6)
		_:
			for i in 4:
				k.drum("paint", Vector3(-hx + 0.6 + i * 0.5, 0, -hz + 0.6), 0.14, 0.19, 0.3, Color(0.50, 0.28, 0.18), false, 7)
				k.drum("paint", Vector3(-hx + 0.6 + i * 0.5, 0.3, -hz + 0.6), 0.26, 0.06, 0.4 + 0.25 * (i % 2), Color(0.14, 0.31, 0.13), false, 6)
	if n % 9 == 2:
		k.person("idle", Vector3(0, 0.02, 0), n)
