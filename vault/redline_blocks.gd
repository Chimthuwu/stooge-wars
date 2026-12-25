extends RefCounted
# What stands on each lot of Redline City (redline_lots.gd). Every function builds one lot in the
# kit's local frame: x across the front, +Z towards the road, `w` by `d` metres about the middle.

const Props := preload("res://destruction/props.gd")
const Kit := preload("res://vault/city_kit.gd")
const Lots := preload("res://vault/redline_lots.gd")

const PINK := Color(1.0, 0.18, 0.50)
const CYAN := Color(0.18, 0.90, 1.0)
const AMBER := Color(1.0, 0.66, 0.18)
const LIME := Color(0.50, 1.0, 0.28)
const VIOLET := Color(0.60, 0.36, 1.0)
const RED := Color(1.0, 0.20, 0.12)
const NEONS := [PINK, CYAN, AMBER, LIME, VIOLET, RED]
const PAINTS := [Color(0.66, 0.60, 0.52), Color(0.58, 0.40, 0.33), Color(0.40, 0.46, 0.54), Color(0.36, 0.48, 0.47), Color(0.66, 0.52, 0.34), Color(0.50, 0.40, 0.48), Color(0.72, 0.70, 0.66), Color(0.46, 0.44, 0.42)]
const BRICKS := [Color(0.62, 0.36, 0.28), Color(0.52, 0.30, 0.26), Color(0.70, 0.52, 0.38), Color(0.46, 0.36, 0.34), Color(0.74, 0.66, 0.56)]
const TINS := [Color(0.42, 0.50, 0.56), Color(0.56, 0.36, 0.30), Color(0.40, 0.50, 0.42), Color(0.66, 0.62, 0.54), Color(0.36, 0.38, 0.46)]

const SHOPS := ["NITRO NOODLES", "APEX TYRES", "24/7 MART", "CHROME DINER", "VOLT RECORDS", "NIGHT OWL CAFE", "PISTON BAR", "OVERDRIVE", "SLIPSTREAM", "MIDNIGHT RAMEN", "BOOST JUICE", "THE PIT STOP", "DOUBLE CLUTCH",
	"HOT LAP PIZZA", "RED LIGHT BOOKS", "TANAKA PARTS", "GRIP + SLIP", "LUCKY 7 PAWN", "FULL TANK", "AFTERMARKET", "SODA FOUNTAIN", "NEON NAILS", "KEYS CUT", "TOFU STAR", "PINK SLIP LOANS", "BLOWOFF BARBERS",
	"OCTANE COFFEE", "GEARBOX ARCADE", "LAUNDRETTE", "PHARMACY", "VINYL WRAP", "KEBAB KING", "BIG END DELI", "HOTEL TORQUE", "CAMERA CORNER", "HELMET HOUSE"]
const TALL := ["HOTEL", "KARAOKE", "ARCADE", "SAUNA", "BILLIARDS", "RAMEN", "TYRES", "CINEMA", "DISCO", "BOWL", "GYM", "MOTEL"]
const FIRMS := ["VOLTLINE", "APEX MOTORS", "HALCYON", "KUROSAWA STEEL", "NORTHSIDE", "REDLINE FM", "ORBIT FREIGHT", "MERIDIAN", "TORQUE + CO", "SABLE BANK"]
const TRADES := ["COLD STORE", "TYRE DEPOT", "PANEL BEATERS", "PARTS + SPARES", "PAINT SHOP", "ENGINE REBUILDS", "FREIGHT 12", "GLASS + TRIM", "SCRAP BOUGHT", "BONDED STORE"]

static func build(k: Kit) -> void:
	for i in Lots.LOTS.size():
		var lot: Array = Lots.LOTS[i]
		var turned: bool = lot[4] % 180 != 0
		var w: float = lot[3] - lot[2] if turned else lot[1] - lot[0]
		var d: float = lot[1] - lot[0] if turned else lot[3] - lot[2]
		k.rng.seed = 5000 + i * 131
		k.at((lot[0] + lot[1]) * 0.5, 0, (lot[2] + lot[3]) * 0.5, deg_to_rad(lot[4]))
		match lot[5]:
			"shops": shops(k, w, d, i)
			"brick": brick(k, w, d, i)
			"tower": tower(k, w, d, i)
			"capsule": capsule(k, w, d, i)
			"office": office(k, w, d, i)
			"shed": shed(k, w, d, i)
			"open": unit(k, w, d, i)
			"motel": motel(k, w, d)
			"market": market(k, w, d, i)
			"fuel": fuel(k, w, d)
			"cars": cars(k, w, d, i)
			"park": park(k, w, d, i)
			"court": court(k, w, d, i)
			"yard": yard(k, w, d, i)
			"tanks": tanks(k, w, d, i)
			"drift": drift(k, w, d, i)
			"plaza": plaza(k, w, d, i)
			"allot": backyard(k, w, d, i)
			_: alley(k, w, d, i)

static func pick(k: Kit, from: Array):
	return from[k.rng.randi() % from.size()]

# The strip between a building and the pavement, and round its other sides.
static func apron(k: Kit, w: float, d: float, col := Color(0.46, 0.44, 0.47)) -> void:
	k.floor_(-w * 0.5 - 2.0, w * 0.5 + 2.0, -d * 0.5 - 2.0, d * 0.5 + 2.6, Kit.SLAB, col, 0.006)

# ------------------------------------------------------------------ on the street

# Shops with flats over them.
static func shops(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.3
	var hz := d * 0.5 - 0.6
	var paint: Color = PAINTS[n % PAINTS.size()]
	var trim := paint.lerp(Color(0.80, 0.77, 0.72), 0.55)
	var floors := k.rng.randi_range(2, 4 if minf(w, d) < 18 else 6)
	var style: int = [Kit.FLATS, Kit.BALCONY, Kit.RIBBON, Kit.FLATS, Kit.BALCONY][n % 5]
	var step: float = Kit.STOREY[style]
	apron(k, w, d)
	k.mass(-hx, hx, -hz, hz, 0, 4.8, [Kit.PLAIN, Kit.FLATS, Kit.FLATS, Kit.FLATS], paint * 0.86)
	var set_back := floors > 2 and k.rng.randf() < 0.45
	var full := floors - 1 if set_back else floors
	var high := 4.8 + full * step
	k.mass(-hx, hx, -hz, hz, 4.8, full * step, [style, style, Kit.FLATS, style], paint)
	k.parapet(-hx, hx, -hz, hz, high, trim)
	if set_back:
		k.mass(-hx + 1.6, hx - 1.6, -hz + 0.4, hz - 2.6, high, step, style, paint * 0.9)
		k.parapet(-hx + 1.6, hx - 1.6, -hz + 0.4, hz - 2.6, high + step, trim, 0.5)
		k.roof_gear(-hx + 1.6, hx - 1.6, -hz + 0.4, hz - 2.6, high + step)
		for i in 2:
			k.planter(-hx + 0.8 + i * (hx * 2.0 - 4.0), -hx + 3.2 + i * (hx * 2.0 - 4.0), hz - 1.7, hz - 0.8, high)
	else:
		k.roof_gear(-hx, hx, -hz, hz, high)
	k.cornice(-hx, hx, hz, 4.95, trim, 0.7)
	k.cornice(-hx, hx, hz, high - 0.1, trim, 0.6)
	# The shops themselves, and the door to the stairs.
	var units := maxi(1, int((w - 2.6) / 7.5))
	var wide := (hx * 2.0 - 2.2) / units
	for i in units:
		var x0 := -hx + 0.2 + i * wide
		k.shop(x0, x0 + wide - 0.3, hz, SHOPS[(n * 7 + i * 11) % SHOPS.size()], NEONS[(n + i * 2) % 6])
	k.box("paint", Vector3(hx - 1.0, 1.15, hz + 0.05), Vector3(1.1, 2.3, 0.1), Color(0.22, 0.26, 0.30), false)
	k.box("concrete", Vector3(hx - 1.0, 2.6, hz + 0.3), Vector3(1.7, 0.14, 0.9), trim, false)
	k.lit(Vector3(hx - 1.0, 2.48, hz + 0.3), Vector3(0.5, 0.06, 0.2), Color(1.0, 0.82, 0.55), 0.9)
	# Balconies, plant on the wall, a sign down the corner.
	var bays := maxi(1, roundi(hx * 2.0 / Kit.BAYS[style]))
	var bay := hx * 2.0 / bays
	for f in full:
		for b in bays:
			var x := -hx + (b + 0.5) * bay
			if style == Kit.BALCONY:
				if (b + f * (n % 2)) % (1 + n % 2) == 0:
					k.balcony(x, 4.8 + f * step + 0.02, hz, bay - 0.5, paint.lerp(trim, 0.5), n + b * 3 + f)
			elif style == Kit.FLATS and k.rng.randf() < 0.22:
				k.aircon(Vector3(x, 4.8 + f * step + 0.55, hz))
			if k.rng.randf() < 0.12:
				k.aircon(Vector3(hx, 4.8 + f * step + 0.6, k.rng.randf_range(-hz + 1, hz - 1)), PI / 2)
	if style == Kit.RIBBON:
		for f in full:
			k.lit(Vector3(0, 4.8 + f * step + 0.55, hz + 0.05), Vector3(hx * 2.0, 0.07, 0.07), NEONS[(n + 3) % 6], 0.45)
	if n % 3 != 1:
		k.blade(TALL[n % TALL.size()], -hx + 0.5, hz, 5.4, minf(high - 5.9, 6.5), NEONS[(n + 1) % 6])
	if n % 4 == 0:
		k.roof_sign(SHOPS[(n * 5 + 3) % SHOPS.size()], 0, high + 0.5, hz - 0.7 - (0.0 if not set_back else 0.4), hx * 1.7, 1.5, NEONS[(n + 4) % 6])

static func brick(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.3
	var hz := d * 0.5 - 0.6
	var paint: Color = BRICKS[n % BRICKS.size()]
	var stone := Color(0.60, 0.56, 0.52)
	var floors := k.rng.randi_range(3, 6)
	var has_shop := n % 2 == 0
	var base := 4.4 if has_shop else 0.0
	apron(k, w, d)
	if has_shop:
		k.mass(-hx, hx, -hz, hz, 0, base, [Kit.PLAIN_BRICK, Kit.BRICK, Kit.PLAIN_BRICK, Kit.BRICK], paint)
	var high := base + floors * 3.2
	k.mass(-hx, hx, -hz, hz, base, floors * 3.2, Kit.BRICK, paint)
	k.parapet(-hx, hx, -hz, hz, high, stone, 0.7)
	k.cornice(-hx, hx, hz, high, stone, 0.9)
	for i in int(hx * 2.0 / 1.3):
		k.box("concrete", Vector3(-hx + 0.6 + i * 1.3, high - 0.62, hz + 0.25), Vector3(0.24, 0.5, 0.5), stone * 0.9, false)
	for x in [-hx, hx]:
		k.box("concrete", Vector3(x, high * 0.5, hz + 0.05), Vector3(0.5, high, 0.3), paint * 0.8, false)
	if has_shop:
		k.cornice(-hx, hx, hz, base + 0.05, stone, 0.6)
		var units := maxi(1, int(w / 9.0))
		for i in units:
			k.shop(-hx + 0.2 + i * hx * 2.0 / units, -hx + (i + 1) * hx * 2.0 / units - 0.2, hz, SHOPS[(n * 5 + i * 13) % SHOPS.size()], NEONS[(n + i) % 6])
	else:
		# A stoop, a lit door and its railings.
		k.box("paint", Vector3(0, 1.75, hz + 0.05), Vector3(1.3, 2.5, 0.12), Color(0.30, 0.13, 0.12), false)
		k.lit(Vector3(0, 3.12, hz + 0.09), Vector3(1.2, 0.3, 0.06), Color(1.0, 0.80, 0.52), 0.6)
		k.box("concrete", Vector3(0, 3.5, hz + 0.45), Vector3(2.4, 0.2, 1.1), stone, false)
		for i in 3:
			k.box("concrete", Vector3(0, 0.08 + i * 0.16, hz + 1.3 - i * 0.4), Vector3(2.4, 0.16, 0.5 + 0.02 * i), stone * 0.9, false)
		k._solid_box(Vector3(0, 0.2, hz + 0.45), Vector3(2.4, 0.4, 0.8))
		for x in [-1.25, 1.25]:
			k.tube("metal", Vector3(x, 1.4, hz + 0.1), Vector3(x, 1.0, hz + 1.5), 0.04, Kit.DARK, false, 5)
			k.tube("metal", Vector3(x, 0, hz + 1.5), Vector3(x, 1.0, hz + 1.5), 0.04, Kit.DARK, false, 5)
		k.pool(Vector3(0, 0, hz + 2.0), true, 4.0)
		k.bikes(Vector3(-hx + 1.2, 0, hz + 1.3), 3)
		k.bin(Vector3(hx - 1.0, 0, hz + 0.9))
	if w > 13.0:
		k.fire_escape(hx - 3.6 if n % 4 < 2 else -hx + 3.6, hz, base + 0.4, floors)
	k.roof_gear(-hx, hx, -hz, hz, high)
	if n % 2:
		k.water_tank(Vector3(-hx * 0.5, high, -hz * 0.35), 1.5)
	for i in k.rng.randi_range(2, 5):
		k.aircon(Vector3([-hx, hx][i % 2], base + 3.2 * k.rng.randi_range(0, floors - 1) + 0.6, k.rng.randf_range(-hz + 1.5, hz - 1.5)), [-PI / 2, PI / 2][i % 2])
	if n % 3 == 0:
		k.spray(load("res://graffiti.gd").piece(n), Vector3(hx, base * 0.5 + 0.2 if has_shop else 1.0, 0), Vector3.RIGHT, Vector2(d - 5.0, 2.6 if has_shop else 0.8))

# A podium of shops and one or two shafts of glass on it.
static func tower(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.3
	var hz := d * 0.5 - 0.6
	var tint: Color = [Color(0.20, 0.30, 0.36), Color(0.34, 0.26, 0.40), Color(0.22, 0.36, 0.34), Color(0.40, 0.34, 0.30), Color(0.24, 0.26, 0.34)][n % 5]
	var neon: Color = NEONS[n % 6]
	var stone := Color(0.40, 0.39, 0.42)
	apron(k, w, d, Color(0.52, 0.50, 0.54))
	k.mass(-hx, hx, -hz, hz, 0, 4.8, [Kit.PLAIN, Kit.SHOP, Kit.FLATS, Kit.SHOP], stone)
	k.mass(-hx, hx, -hz, hz, 4.8, 3.4, Kit.RIBBON, stone)
	k.parapet(-hx, hx, -hz, hz, 8.2, stone * 1.2, 0.8)
	var units := maxi(2, int(w / 8.0))
	for i in units:
		k.shop(-hx + 0.2 + i * hx * 2.0 / units, -hx + (i + 1) * hx * 2.0 / units - 0.2, hz, SHOPS[(n * 3 + i * 17) % SHOPS.size()], NEONS[(n + i + 1) % 6])
	k.lit(Vector3(0, 8.0, hz + 0.16), Vector3(hx * 2.0 + 0.2, 0.12, 0.1), neon, 0.9)
	var floors := k.rng.randi_range(9, 19)
	var ix := hx - 2.2
	var iz := hz - 2.4
	var high := 8.2 + floors * 3.6
	var drop := k.rng.randi_range(3, 6) * 3.6
	var split := n % 2 == 0 and w > 22.0
	var shafts := [[-ix, 0.6, -iz, iz, high], [0.6, ix, -iz + 1.4, iz - 2.0, high - drop]] if split else [[-ix, ix, -iz, iz, high]]
	for b: Array in shafts:
		k.mass(b[0], b[1], b[2], b[3], 8.2, b[4] - 8.2, Kit.GLASS, tint)
		# Fins, floor bands and a crown.
		for x in [b[0], b[1]]:
			k.box("paint", Vector3(x, (8.2 + b[4]) * 0.5 + 0.6, b[3]), Vector3(0.5, b[4] - 7.0, 0.5), stone * 0.7, false)
			k.box("paint", Vector3(x, (8.2 + b[4]) * 0.5 + 0.6, b[2]), Vector3(0.5, b[4] - 7.0, 0.5), stone * 0.7, false)
		k.lit(Vector3(b[0], (8.2 + b[4]) * 0.5 + 0.8, b[3] + 0.28), Vector3(0.14, b[4] - 7.0, 0.08), neon, 0.95)
		k.lit(Vector3(b[1] + 0.28, (8.2 + b[4]) * 0.5 + 0.8, b[2]), Vector3(0.08, b[4] - 7.0, 0.14), neon, 0.95)
		for f in range(4, floors, 5):
			var y := 8.2 + f * 3.6
			if y < b[4] - 1.0:
				for e: Array in [[(b[0] + b[1]) * 0.5, b[3], b[1] - b[0] + 0.6, 0.6], [(b[0] + b[1]) * 0.5, b[2], b[1] - b[0] + 0.6, 0.6]]:
					k.box("paint", Vector3(e[0], y, e[1]), Vector3(e[2], 0.5, e[3]), stone, false)
				for x in [b[0], b[1]]:
					k.box("paint", Vector3(x, y, (b[2] + b[3]) * 0.5), Vector3(0.6, 0.5, b[3] - b[2]), stone, false)
		k.parapet(b[0], b[1], b[2], b[3], b[4], stone, 1.4)
		k.roof_gear(b[0], b[1], b[2], b[3], b[4])
	k.lit(Vector3((shafts[0][0] + shafts[0][1]) * 0.5, high + 1.3, iz + 0.14), Vector3(shafts[0][1] - shafts[0][0], 0.16, 0.08), neon, 1.0)
	if n % 3 != 2:
		k.board(FIRMS[n % FIRMS.size()], Vector3((shafts[0][0] + shafts[0][1]) * 0.5, high - 1.0, iz + 0.25), 0.0, 1.9, neon, Color(0.07, 0.065, 0.10), shafts[0][1] - shafts[0][0] - 1.4)
	for x in [-hx + 2.0, hx - 2.0]:
		k.planter(x - 1.4, x + 1.4, hz - 1.6, hz - 0.7, 8.2)

# Rooms slotted into a frame, each its own colour and depth.
static func capsule(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.5
	var hz := d * 0.5 - 1.5
	var hue: Array = [[Color(0.72, 0.42, 0.34), Color(0.76, 0.70, 0.62), Color(0.34, 0.50, 0.54)], [Color(0.38, 0.44, 0.62), Color(0.74, 0.72, 0.70), Color(0.70, 0.46, 0.56)], [Color(0.70, 0.60, 0.36), Color(0.44, 0.54, 0.44), Color(0.72, 0.70, 0.64)]][n % 3]
	var frame := Color(0.26, 0.26, 0.30)
	var floors := k.rng.randi_range(3, 6)
	apron(k, w, d)
	k.mass(-hx, hx, -hz, hz, 0, 4.8, [Kit.PLAIN, Kit.FLATS, Kit.FLATS, Kit.FLATS], frame * 1.4)
	var high := 4.8 + floors * 3.4
	k.mass(-hx, hx, -hz, hz, 4.8, floors * 3.4, [Kit.PLAIN, Kit.FLATS, Kit.FLATS, Kit.FLATS], frame * 1.5)
	var units := maxi(1, int(w / 8.0))
	for i in units:
		k.shop(-hx + i * hx * 2.0 / units, -hx + (i + 1) * hx * 2.0 / units - 0.2, hz, SHOPS[(n * 9 + i * 7) % SHOPS.size()], NEONS[(n + i + 3) % 6])
	var pods := maxi(2, roundi(hx * 2.0 / 4.0))
	var wide := hx * 2.0 / pods
	for f in floors:
		for p in pods:
			var x := -hx + (p + 0.5) * wide
			var y := 4.95 + f * 3.4
			var out := 0.25 + 0.45 * float((p * 5 + f * 3 + n) % 4)
			var col: Color = hue[(p * 2 + f + n) % 3]
			var z := hz + out
			if (p + f * 2 + n) % 7 == 3:      # an empty slot: a terrace with washing on it
				k.balcony(x, y - 0.1, hz, wide - 0.4, col, p + f * 2 + 1)
				continue
			k.box("concrete", Vector3(x, y + 1.55, hz + out * 0.5 - 0.02), Vector3(wide - 0.3, 3.1, out), col, false)
			k.front(Vector3(x - wide * 0.5 + 0.28, y + 0.1, z), Vector3(x + wide * 0.5 - 0.28, y + 0.1, z), 2.9, Kit.FLATS, col)
			if (p + f) % 3 == 0:
				k.lit(Vector3(x, y + 0.02, z + 0.02), Vector3(wide - 0.5, 0.07, 0.07), NEONS[(n + f) % 6], 0.7)
			elif (p + f) % 3 == 1:
				k.aircon(Vector3(x + wide * 0.3, y - 0.05, z - 0.3))
	for i in pods + 1:
		k.box("metal", Vector3(-hx + i * wide, (4.8 + high) * 0.5, hz + 0.2), Vector3(0.2, high - 4.8, 0.5), frame, false)
	for f in floors + 1:
		k.box("metal", Vector3(0, 4.85 + f * 3.4, hz + 0.2), Vector3(hx * 2.0 + 0.3, 0.18, 0.5), frame, false)
	k.parapet(-hx, hx, -hz, hz, high, frame * 1.5, 0.7)
	k.roof_gear(-hx, hx, -hz, hz, high)
	if n % 2:
		k.blade(TALL[(n * 3) % TALL.size()], hx - 0.2, hz + 0.6, 5.2, minf(high - 5.6, 7.0), NEONS[(n + 2) % 6])
	else:
		k.roof_sign(TALL[(n * 5) % TALL.size()], 0, high + 0.4, hz - 0.5, hx * 1.6, 2.0, NEONS[(n + 5) % 6])

static func office(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.4
	var hz := d * 0.5 - 1.6
	var paint: Color = [Color(0.62, 0.60, 0.58), Color(0.40, 0.42, 0.46), Color(0.58, 0.48, 0.40), Color(0.34, 0.44, 0.48)][n % 4]
	var floors := k.rng.randi_range(3, 6)
	var style: int = Kit.RIBBON if n % 2 else Kit.GLASS
	var step: float = Kit.STOREY[style]
	var high := 4.2 + floors * step
	apron(k, w, d, Color(0.54, 0.52, 0.54))
	k.mass(-hx, hx, -hz, hz, 0, 4.2, [Kit.PLAIN, Kit.LOBBY, Kit.FLATS, Kit.LOBBY], paint * 0.75)
	k.front(Vector3(-hx + 1.2, 0, hz + 0.03), Vector3(hx - 1.2, 0, hz + 0.03), 3.6, Kit.LOBBY, paint * 0.8)
	k.mass(-hx, hx, -hz, hz, 4.2, floors * step, style, paint if style == Kit.RIBBON else paint * 0.6)
	k.box("concrete", Vector3(0, 4.1, hz + 1.2), Vector3(minf(w - 4.0, 9.0), 0.3, 2.6), paint * 1.1, false)
	for x in [-3.2, 3.2]:
		if absf(x) < hx - 1.0:
			k.tube("metal", Vector3(x, 0, hz + 2.2), Vector3(x, 4.0, hz + 2.2), 0.12, Kit.STEEL, true, 8)
	k.lit(Vector3(0, 3.92, hz + 1.2), Vector3(minf(w - 5.0, 7.6), 0.05, 0.4), Color(1.0, 0.86, 0.64), 0.7)
	k.board(FIRMS[(n * 3) % FIRMS.size()], Vector3(0, 4.75, hz + 2.3), 0.0, 0.8, NEONS[n % 6], Color(0.07, 0.065, 0.10), w - 5.0)
	var fins := roundi(hx * 2.0 / (4.0 if style == Kit.RIBBON else 3.6))
	for i in fins + 1:
		k.box("concrete", Vector3(-hx + i * hx * 2.0 / fins, 4.2 + floors * step * 0.5, hz + 0.22), Vector3(0.3, floors * step, 0.5), paint * 1.1, false)
	k.parapet(-hx, hx, -hz, hz, high, paint * 1.1)
	k.roof_gear(-hx, hx, -hz, hz, high)
	k.planter(-hx + 0.3, -hx + 3.6, hz + 0.9, hz + 1.9)
	if w > 15.0:
		k.planter(hx - 3.6, hx - 0.3, hz + 0.9, hz + 1.9)
	k.pool(Vector3(0, 0, hz + 2.6), true, 6.0)
	k.lit(Vector3(0, high - 0.25, hz + 0.5), Vector3(hx * 2.0, 0.1, 0.1), NEONS[(n + 2) % 6], 0.6)

# ------------------------------------------------------------------ industry

static func _tin_roof(k: Kit, hx: float, hz: float, h: float, col: Color, kind: int) -> void:
	if kind % 2:      # saw teeth, each with its north light
		var teeth := maxi(2, int(hz * 2.0 / 6.0))
		var run := hz * 2.0 / teeth
		for i in teeth:
			var z := -hz + (i + 0.5) * run
			var rise := 1.8
			k.box("metal", Vector3(0, h + rise * 0.5, z + 0.1), Vector3(hx * 2.0 + 0.3, 0.12, sqrt(run * run + rise * rise)), col * 0.8, false, Vector3(atan2(rise, run), 0, 0))
			k.front(Vector3(hx, h, z - run * 0.5), Vector3(-hx, h, z - run * 0.5), rise, Kit.PLAIN, Color(0.5, 0.58, 0.62))
			for d in [-1.0, 1.0]:
				k.box("metal", Vector3(d * hx, h + 0.45, z - run * 0.12), Vector3(0.12, 0.9, run * 0.7), col * 0.7, false)
	else:             # a low gable
		var rise := hx * 0.28
		for d in [-1.0, 1.0]:
			k.box("metal", Vector3(d * hx * 0.5, h + rise * 0.5, 0), Vector3(sqrt(hx * hx + rise * rise) + 0.4, 0.12, hz * 2.0 + 0.5), col * 0.8, false, Vector3(0, 0, -d * atan2(rise, hx)))
			for i in 5:
				var y := rise * (1.0 - (i + 0.5) / 5.0)
				k.box("metal", Vector3(0, h + rise * (i + 0.5) / 5.0, d * hz), Vector3(hx * 2.0 * (1.0 - (i + 0.5) / 5.0), rise / 5.0 + 0.02, 0.1), col * 0.9, false)
		for i in maxi(1, int(hz / 4.0)):
			k.drum("metal", Vector3(0, h + rise - 0.1, -hz + 3.0 + i * 7.0), 0.4, 0.4, 0.9, Kit.STEEL, false, 9)
			k.drum("metal", Vector3(0, h + rise + 0.8, -hz + 3.0 + i * 7.0), 0.62, 0.3, 0.3, Kit.STEEL * 0.8, false, 9)

static func _roller(k: Kit, x: float, z: float, wide: float, tall: float, col: Color, up := 0.0) -> void:
	var shut := tall * (1.0 - up)
	for i in int(shut / 0.3):
		k.box("metal", Vector3(x, tall - 0.15 - i * 0.3, z + 0.06), Vector3(wide, 0.27, 0.1), col * (0.92 + 0.12 * (i % 2)), false)
	for d in [-1.0, 1.0]:
		k.box("concrete", Vector3(x + d * (wide * 0.5 + 0.15), tall * 0.5, z + 0.1), Vector3(0.3, tall + 0.2, 0.3), Color(0.55, 0.53, 0.50), false)
		k.box("paint", Vector3(x + d * (wide * 0.5 + 0.15), 0.5, z + 0.26), Vector3(0.32, 1.0, 0.04), Color(0.88, 0.68, 0.16), false)
	k.box("metal", Vector3(x, tall + 0.25, z + 0.25), Vector3(wide + 0.7, 0.5, 0.55), Kit.STEEL * 0.8, false)

static func shed(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5 - 0.3
	var hz := d * 0.5 - 2.4
	var h := k.rng.randf_range(6.0, 8.5)
	var col: Color = TINS[n % TINS.size()]
	apron(k, w, d, Color(0.42, 0.41, 0.42))
	k.mass(-hx, hx, -hz, hz, 0, 1.3, Kit.PLAIN_BRICK, Color(0.52, 0.40, 0.36), Color(0.3, 0.3, 0.3), false)
	k.mass(-hx, hx, -hz, hz, 1.3, h - 1.3, Kit.SHED, col, Color(0.34, 0.33, 0.34), false)
	k._solid_box(Vector3(0, h * 0.5, 0), Vector3(hx * 2.0, h, hz * 2.0))
	_tin_roof(k, hx, hz, h, col, n)
	var doors := 1 if w < 16.0 else (2 if w < 26.0 else 3)
	for i in doors:
		var x := (i - (doors - 1) * 0.5) * 7.0 + (1.4 if doors == 1 else 0.0)
		_roller(k, x, hz, 4.6, 4.2, [Color(0.55, 0.57, 0.58), Color(0.30, 0.42, 0.55), Color(0.62, 0.36, 0.24)][(n + i) % 3])
		k.lit(Vector3(x, 5.0, hz + 0.62), Vector3(0.6, 0.12, 0.3), Color(1.0, 0.82, 0.55), 0.9)
		k.pool(Vector3(x, 0, hz + 2.0), true, 4.5)
	k.board("%s" % TRADES[n % TRADES.size()], Vector3(0, minf(h - 0.6, 6.1), hz + 0.2), 0.0, 0.85, NEONS[(n * 2) % 6], Color(0.10, 0.10, 0.12), w - 2.0)
	k.pallet(Vector3(-hx + 1.0, 0, hz + 1.1), n)
	k.pallet(Vector3(hx - 1.0, 0, hz + 1.2), n + 1, 0.2)
	if n % 2:
		k.drums(Vector3(-hx + 2.8, 0, hz + 1.0), 4)
	else:
		k.skip(Vector3(-hx + 3.0, 0, hz + 1.1), 0.0, [Color(0.16, 0.34, 0.24), Color(0.60, 0.42, 0.12)][n % 4 / 2])
	k.spray(load("res://graffiti.gd").piece(n * 3), Vector3(hx, 2.9, 0), Vector3.RIGHT, Vector2(hz * 2.0 - 3.0, 2.7))
	k.spray(load("res://graffiti.gd").piece(n * 3 + 1), Vector3(-hx, 2.9, 0), Vector3.LEFT, Vector2(hz * 2.0 - 3.0, 2.7))
	for x in [-hx + 0.3, hx - 0.3]:
		k.tube("metal", Vector3(x, 0, hz + 0.14), Vector3(x, h, hz + 0.14), 0.09, Kit.STEEL, false, 6)

# A unit you can walk into. Its door is always up; what it is goes by number.
const UNITS := ["ARCADE", "NOODLE BAR", "GARAGE", "GYM", "RECORDS", "BIKE SHOP", "LAUNDRETTE", "PRINT WORKS"]
static func unit(k: Kit, w: float, d: float, n: int) -> void:
	var kind := n % UNITS.size()
	var stairs := d >= 20.0 and w >= 19.0
	var x0 := -w * 0.5 + 0.3
	var x1 := w * 0.5 - (3.2 if stairs else 0.3)
	var hz := d * 0.5 - 1.2
	var h := 6.0
	var brick_ := kind in [1, 4, 6]
	var col: Color = BRICKS[n % 5] if brick_ else TINS[n % 5]
	var style: int = Kit.PLAIN_BRICK if brick_ else Kit.SHED
	var inner: Color = [Color(0.18, 0.15, 0.28), Color(0.62, 0.42, 0.28), Color(0.56, 0.57, 0.56), Color(0.50, 0.52, 0.54), Color(0.46, 0.30, 0.34), Color(0.60, 0.58, 0.52), Color(0.62, 0.74, 0.74), Color(0.62, 0.60, 0.54)][kind]
	var neon: Color = NEONS[(n * 5 + 1) % 6]
	var mid := (x0 + x1) * 0.5
	var gap := 2.6                      # half the doorway
	apron(k, w, d, Color(0.42, 0.41, 0.42))
	k.floor_(x0, x1, -hz, hz, Kit.TILES if kind in [0, 1, 6] else Kit.SLAB, [Color(0.22, 0.20, 0.30), Color(0.56, 0.36, 0.26), Color(0.40, 0.40, 0.40), Color(0.24, 0.24, 0.26), Color(0.44, 0.32, 0.24), Color(0.46, 0.45, 0.43), Color(0.66, 0.70, 0.70), Color(0.44, 0.43, 0.42)][kind], 0.02)
	# Four walls with a wide door in the front, drawn on both sides.
	for wall: Array in [[x0, x1, -hz, -hz + 0.3], [x0, x0 + 0.3, -hz, hz], [x1 - 0.3, x1, -hz, hz], [x0, mid - gap, hz - 0.3, hz], [mid + gap, x1, hz - 0.3, hz]]:
		k._solid_box(Vector3((wall[0] + wall[1]) * 0.5, h * 0.5, (wall[2] + wall[3]) * 0.5), Vector3(wall[1] - wall[0], h, wall[3] - wall[2]))
	k._solid_box(Vector3(mid, 5.0, hz - 0.15), Vector3(gap * 2.0, 2.0, 0.3))
	k._solid_box(Vector3(mid, h + 0.15, 0), Vector3(x1 - x0, 0.3, hz * 2.0))
	k.front(Vector3(x1, 0, hz), Vector3(x1, 0, -hz), h, style, col)
	k.front(Vector3(x1, 0, -hz), Vector3(x0, 0, -hz), h, style, col)
	k.front(Vector3(x0, 0, -hz), Vector3(x0, 0, hz), h, style, col)
	k.front(Vector3(x0, 0, hz), Vector3(mid - gap, 0, hz), h, style, col)
	k.front(Vector3(mid + gap, 0, hz), Vector3(x1, 0, hz), h, style, col)
	k.front(Vector3(mid - gap, 4.0, hz), Vector3(mid + gap, 4.0, hz), 2.0, Kit.PLAIN, col * 0.8)
	var i0 := x0 + 0.3
	var i1 := x1 - 0.3
	var iz := hz - 0.3
	k.front(Vector3(i0, 0, -iz), Vector3(i1, 0, -iz), h, Kit.PLAIN_BRICK if kind in [2, 7] else Kit.PLAIN, inner)
	k.front(Vector3(i0, 0, iz), Vector3(i0, 0, -iz), h, Kit.PLAIN, inner)
	k.front(Vector3(i1, 0, -iz), Vector3(i1, 0, iz), h, Kit.PLAIN, inner)
	k.front(Vector3(i1, 0, iz), Vector3(mid + gap, 0, iz), h, Kit.PLAIN, inner)
	k.front(Vector3(mid - gap, 0, iz), Vector3(i0, 0, iz), h, Kit.PLAIN, inner)
	k.box("concrete", Vector3(mid, 4.05, hz - 0.15), Vector3(gap * 2.0 + 0.6, 0.2, 0.4), Kit.STEEL, false)
	for s in [-1.0, 1.0]:
		k.box("concrete", Vector3(mid + s * (gap + 0.12), 2.05, hz - 0.1), Vector3(0.3, 4.1, 0.6), Color(0.40, 0.39, 0.42), false)
		k.lit(Vector3(mid + s * (gap + 0.12), 2.05, hz + 0.22), Vector3(0.08, 3.9, 0.05), neon, 0.9)
	# Ceiling, beams and light.
	k.box("paint", Vector3(mid, h - 0.04, 0), Vector3(i1 - i0, 0.06, iz * 2.0), inner * 0.5, false)
	k.floor_(x0, x1, -hz, hz, Kit.SLAB, Color(0.34, 0.33, 0.35), h + 0.31)
	if stairs:      # open where the stairs come up
		var top := hz - 0.6 - 15.0 - 1.0
		var rim: Color = col * 0.9
		k.box("concrete", Vector3(mid, h + 0.7, -hz + 0.125), Vector3(x1 - x0, 0.8, 0.25), rim)
		k.box("concrete", Vector3(mid, h + 0.7, hz - 0.125), Vector3(x1 - x0, 0.8, 0.25), rim)
		k.box("concrete", Vector3(x0 + 0.125, h + 0.7, 0), Vector3(0.25, 0.8, hz * 2.0), rim)
		for run: Array in [[-hz, top - 1.1], [top + 1.1, hz]]:
			if run[1] - run[0] > 0.2:
				k.box("concrete", Vector3(x1 - 0.125, h + 0.7, (run[0] + run[1]) * 0.5), Vector3(0.25, 0.8, run[1] - run[0]), rim)
	else:
		k.parapet(x0, x1, -hz, hz, h + 0.3, col * 0.9, 0.8)
	for i in maxi(2, int(iz * 2.0 / 4.5)):
		var z := -iz + (i + 0.5) * iz * 2.0 / maxi(2, int(iz * 2.0 / 4.5))
		k.box("metal", Vector3(mid, h - 0.3, z), Vector3(i1 - i0, 0.4, 0.22), Kit.STEEL * 0.8, false)
		for s in [-1.0, 1.0]:
			k.box("metal", Vector3(mid + s * (i1 - i0) * 0.24, h - 0.62, z), Vector3(1.9, 0.08, 0.34), Kit.DARK, false)
			k.lit(Vector3(mid + s * (i1 - i0) * 0.24, h - 0.67, z), Vector3(1.8, 0.04, 0.2), neon if kind == 0 else Color(1.0, 0.92, 0.78), 0.9)
	var glow := Color(1.0, 0.86, 0.66) if kind != 0 else neon
	k.light(Vector3(mid, h - 0.5, 0), Vector3(mid, 0, 0), 13.0, 5.0, glow, 72.0)
	k.board(UNITS[kind], Vector3(mid, 5.05, hz + 0.16), 0.0, 1.0, neon, Color(0.07, 0.065, 0.10), x1 - x0 - 1.0)
	k.pool(Vector3(mid, 0, hz + 2.0), true, 5.5)
	k.doorstep(x0 + 0.5, mid - gap - 0.6, hz + 0.9)
	k.spray(load("res://graffiti.gd").piece(n + 4), Vector3(x0, 2.6, 0), Vector3.LEFT, Vector2(hz * 1.6, 3.2))
	_inside(k, kind, i0, i1, iz, neon, n)
	_middle(k, kind, i0, i1, iz, neon, inner, n)
	if stairs:
		# Up the side to the roof, with a rail, a place to shoot from.
		var a := Vector3(x1 + 1.45, 0, hz - 0.6)
		var b := Vector3(x1 + 1.45, h + 0.31, hz - 0.6 - 15.0)
		k.s.root = k.root
		k.s.flight("Unit stairs %d" % n, k.frame * a, k.frame * b, 2.2, load("res://vault/kickflip_district.gd").iron(k.s, Color("6a6f80")))
		k.box("metal", Vector3(x1 + 1.45, h + 0.21, b.z - 1.0), Vector3(2.6, 0.2, 2.2), Kit.STEEL)
		for side: Array in [[2.62, 0.0], [2.62, 0.45]]:
			k.tube("metal", a + Vector3(1.15, 1.0 - side[1], 0), b + Vector3(1.15, 1.0 - side[1], 0), 0.035, Kit.STEEL, false, 5)
		for i in 7:
			var p := a.lerp(b, i / 6.0) + Vector3(1.15, 0, 0)
			k.tube("metal", p, p + Vector3.UP, 0.03, Kit.STEEL, false, 5)
		k.box("paint", Vector3(mid, h + 0.85, -hz * 0.4), Vector3(3.6, 1.1, 1.4), Color(0.58, 0.58, 0.56))
		k.box("paint", Vector3(mid + 1.0, h + 0.85, hz * 0.45), Vector3(1.8, 1.1, 1.6), Color(0.52, 0.53, 0.54))
		k.s.spots.append(k.frame * Vector3(mid - 2.0, h + 0.5, hz * 0.45))
	else:
		k.roof_gear(x0, x1, -hz, hz, h + 0.31)
	k.s.set_meta("doors", k.s.get_meta("doors", []) + [[k.frame * Vector3(mid, 0.2, hz + 2.4), k.frame * Vector3(mid, 0.2, hz - 2.6)]])

# What is in a unit. The middle aisle from the door stays clear.
static func _inside(k: Kit, kind: int, x0: float, x1: float, hz: float, neon: Color, n: int) -> void:
	var mid := (x0 + x1) * 0.5
	match kind:
		0:      # cabinets back to back down both sides
			for s in [-1.0, 1.0]:
				for i in maxi(2, int(hz * 2.0 / 1.7) - 2):
					var x: float = (x0 if s < 0 else x1) - s * 0.6
					arcade(k, Vector3(x, 0, -hz + 1.6 + i * 1.5), -s * PI / 2, NEONS[(i + n) % 6])
					if i % 3 == 1:
						k.person("idle", Vector3(x - s * 1.0, 0, -hz + 1.6 + i * 1.5), -s * PI / 2)
			for i in 2:
				k.box("paint", Vector3(mid + (i * 2 - 1) * 1.6, 0.45, -hz + 2.6), Vector3(1.5, 0.9, 2.4), Color(0.14, 0.22, 0.42))
				k.box("paint", Vector3(mid + (i * 2 - 1) * 1.6, 0.92, -hz + 2.6), Vector3(1.3, 0.04, 2.2), Color(0.72, 0.86, 0.92), false)
			k.lit(Vector3(mid, 4.4, -hz + 0.06), Vector3(5.0, 0.1, 0.05), neon, 1.0)
			k.words("INSERT COIN", Vector3(mid, 3.6, -hz + 0.05), 0.0, 0.9, neon.lerp(Color.WHITE, 0.3))
		1:      # a counter with stools, a kitchen behind, tables by the wall
			var cx := x0 + 3.2
			k.box("paint", Vector3(cx, 0.52, 0), Vector3(0.7, 1.04, hz * 2.0 - 5.0), Color(0.36, 0.20, 0.13))
			k.box("paint", Vector3(cx + 0.05, 1.08, 0), Vector3(0.95, 0.07, hz * 2.0 - 4.8), Color(0.62, 0.42, 0.26), false)
			for i in int((hz * 2.0 - 5.0) / 1.3):
				var z := -hz + 3.2 + i * 1.3
				k.drum("metal", Vector3(cx + 1.0, 0, z), 0.05, 0.05, 0.68, Kit.STEEL, false, 7)
				k.drum("paint", Vector3(cx + 1.0, 0.66, z), 0.2, 0.2, 0.09, Color(0.62, 0.14, 0.12), false, 10)
				if i % 2 == 0:
					k.sitter(Vector3(cx + 1.0, 0.75, z), PI / 2, 0.75, 0.2)
					k.drum("paint", Vector3(cx + 0.2, 1.11, z), 0.08, 0.15, 0.09, Color(0.85, 0.82, 0.76), false, 10, Color(0.62, 0.36, 0.14))
			k.box("metal", Vector3(x0 + 0.6, 0.46, 0), Vector3(0.8, 0.92, hz * 2.0 - 5.0), Kit.STEEL)
			for i in 4:
				k.drum("metal", Vector3(x0 + 0.6, 0.92, -hz + 3.4 + i * 1.4), 0.26, 0.26, 0.4, Kit.STEEL * 1.2, false, 10)
			k.box("metal", Vector3(x0 + 0.65, 2.9, 0), Vector3(1.0, 0.5, hz * 2.0 - 6.0), Kit.STEEL * 0.9, false)
			for i in 5:
				k.lit(Vector3(cx, 2.35 + 0.05 * (i % 2), -hz + 3.2 + i * (hz * 2.0 - 6.4) / 4.0), Vector3(0.3, 0.42, 0.3), Color(1.0, 0.34, 0.16), 0.55)
			k.person("work", Vector3(x0 + 1.9, 0, -hz + 4.0), -PI / 2)
			k.person("work", Vector3(x0 + 1.9, 0, 1.0), -PI / 2)
			for i in maxi(1, int((hz * 2.0 - 3.0) / 3.0)):
				var z := -hz + 2.2 + i * 3.0
				k.table(Vector3(x1 - 1.5, 0, z), Vector2(1.6, 0.9))
				for s in [-1.0, 1.0]:
					k.box("paint", Vector3(x1 - 1.5, 0.23, z + s * 0.95), Vector3(1.6, 0.46, 0.45), Color(0.42, 0.24, 0.16))
				k.sitter(Vector3(x1 - 1.2, 0.46, z - 0.95), PI, 0.46, 0.22)
				if i % 2 == 0:
					k.sitter(Vector3(x1 - 1.8, 0.46, z + 0.95), 0.0, 0.46, 0.22)
		2:      # a car on the lift, benches, tyres, engines
			k.box("metal", Vector3(x1 - 3.4, 0.1, -1.0), Vector3(3.0, 0.2, 5.2), Kit.YELLOW * 0.8)
			k.car(Vector3(x1 - 3.4, 0.2, -1.0), 0.0, 4 + n % 5)
			for s in [-1.0, 1.0]:
				k.box("metal", Vector3(x1 - 3.4 + s * 1.7, 1.5, -1.0), Vector3(0.3, 3.0, 0.4), Color(0.66, 0.14, 0.12))
			for i in 3:
				k.workbench(Vector3(x0 + 0.8, 0, -hz + 2.0 + i * 2.6), PI / 2)
			for i in 4:
				k.tyres(Vector3(x0 + 1.0 + i * 0.9, 0, -hz + 0.7), 3 + i % 3)
			engine(k, Vector3(mid + 0.4, 0, -hz + 2.4))
			k.box("paint", Vector3(x1 - 0.5, 0.7, hz - 2.0), Vector3(0.7, 1.4, 1.2), Color(0.70, 0.12, 0.12))
			k.person("work", Vector3(x1 - 5.6, 0, -1.6), PI / 2)
			k.person("work", Vector3(x0 + 1.8, 0, -hz + 4.6), PI / 2)
		3:      # racks, benches, a ring of mats
			for i in 3:
				var z := -hz + 2.0 + i * 2.8
				k.box("paint", Vector3(x0 + 1.8, 0.42, z), Vector3(1.7, 0.12, 0.42), Color(0.15, 0.15, 0.17))
				k.box("metal", Vector3(x0 + 1.8, 0.2, z), Vector3(1.3, 0.36, 0.1), Kit.STEEL, false)
				for s in [-0.45, 0.45]:
					k.tube("metal", Vector3(x0 + 1.0, 0, z + s), Vector3(x0 + 1.0, 1.25, z + s), 0.04, Kit.STEEL, false, 6)
				k.tube("metal", Vector3(x0 + 1.05, 1.2, z - 1.0), Vector3(x0 + 1.05, 1.2, z + 1.0), 0.025, Kit.STEEL * 1.4, false, 6)
				for s in [-0.86, 0.86]:
					k.tube("paint", Vector3(x0 + 1.05, 1.2, z + s - 0.05), Vector3(x0 + 1.05, 1.2, z + s + 0.05), 0.24, Kit.TYRE, false, 12)
			k.box("paint", Vector3(x1 - 3.0, 0.1, -1.0), Vector3(5.0, 0.2, 5.0), Color(0.16, 0.28, 0.46))
			for a in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				k.tube("metal", Vector3(x1 - 3.0 + a[0] * 2.4, 0.2, -1.0 + a[1] * 2.4), Vector3(x1 - 3.0 + a[0] * 2.4, 1.6, -1.0 + a[1] * 2.4), 0.07, Color(0.7, 0.15, 0.15), false, 7)
			for y in [0.8, 1.15, 1.5]:
				for s in [-2.4, 2.4]:
					k.tube("paint", Vector3(x1 - 5.4, y, -1.0 + s), Vector3(x1 - 0.6, y, -1.0 + s), 0.03, Color(0.85, 0.85, 0.82), false, 5)
			k.person("dance", Vector3(x1 - 3.8, 0.2, -1.0), PI / 2)
			k.person("dance", Vector3(x1 - 2.3, 0.2, -1.0), -PI / 2)
			for i in 4:
				k.tube("paint", Vector3(mid - 1.0 + i * 1.1, 4.2, -hz + 1.0), Vector3(mid - 1.0 + i * 1.1, 5.4, -hz + 1.0), 0.02, Kit.DARK, false, 4)
				k.drum("paint", Vector3(mid - 1.0 + i * 1.1, 1.2, -hz + 1.0), 0.2, 0.2, 1.2, [Color(0.6, 0.12, 0.1), Color(0.12, 0.12, 0.14)][i % 2], false, 10)
				k.tube("metal", Vector3(mid - 1.0 + i * 1.1, 2.4, -hz + 1.0), Vector3(mid - 1.0 + i * 1.1, 4.3, -hz + 1.0), 0.015, Kit.STEEL, false, 4)
		4, 5, 7:      # browsing bins, or bikes in rows, or presses
			for i in maxi(2, int((hz * 2.0 - 3.0) / 2.4)):
				var z := -hz + 1.8 + i * 2.4
				for s in [-1.0, 1.0]:
					var x: float = mid + s * ((x1 - x0) * 0.5 - 2.0)
					if kind == 4:
						k.box("paint", Vector3(x, 0.45, z), Vector3(2.6, 0.9, 0.9), Color(0.40, 0.26, 0.18))
						for j in 12:
							k.box("paint", Vector3(x - 1.15 + j * 0.21, 1.0, z), Vector3(0.05, 0.3, 0.7), NEONS[(j * 5 + i) % 6] * 0.6, false, Vector3(0, 0, 0.12))
					elif kind == 5:
						k.bikes(Vector3(x - 1.0, 0, z), 4)
					else:
						k.box("metal", Vector3(x, 0.7, z), Vector3(2.4, 1.4, 1.2), Color(0.32, 0.42, 0.46))
						k.tube("metal", Vector3(x - 1.2, 1.55, z), Vector3(x + 1.2, 1.55, z), 0.26, Kit.STEEL, false, 10)
						k.box("paint", Vector3(x + 0.4, 1.42, z + 0.62), Vector3(1.0, 0.03, 0.4), Color(0.88, 0.86, 0.80), false)
						k.lit(Vector3(x - 0.9, 1.45, z + 0.61), Vector3(0.12, 0.08, 0.03), LIME, 0.9)
				if i % 2 == 1:      # (the first row stands against the till)
					k.person("idle" if kind != 7 else "work", Vector3(mid - (2.1 if x1 - x0 >= 16.0 else 0.9), 0, z), PI / 2)
			for i in 5:
				k.box("paint", Vector3(mid - 3.0 + i * 1.5, 3.2, -hz + 0.05), Vector3(1.1, 1.1, 0.04), NEONS[(i + n) % 6] * 0.5, false)
				k.box("paint", Vector3(mid - 3.0 + i * 1.5, 3.2, -hz + 0.08), Vector3(0.6, 0.6, 0.04), Color(0.85, 0.80, 0.70), false)
			k.box("paint", Vector3(mid, 0.5, -hz + 1.6), Vector3(3.0, 1.0, 0.7), Color(0.30, 0.22, 0.20))
			k.box("metal", Vector3(mid + 0.8, 1.18, -hz + 1.6), Vector3(0.45, 0.34, 0.4), Kit.DARK, false)
			k.person("work", Vector3(mid, 0, -hz + 0.8), PI)
		6:      # machines both sides, a bench down the middle
			for s in [-1.0, 1.0]:
				var x: float = (x0 if s < 0 else x1) - s * 0.5
				for i in int((hz * 2.0 - 2.4) / 0.95):
					var z := -hz + 1.0 + i * 0.95
					k.box("paint", Vector3(x, 0.55, z), Vector3(0.8, 1.1, 0.86), Color(0.86, 0.87, 0.88))
					k.tube("glass", Vector3(x - s * 0.36, 0.58, z), Vector3(x - s * 0.44, 0.58, z), 0.27, Color(0.10, 0.14, 0.18), false, 14)
					k.box("paint", Vector3(x - s * 0.41, 1.0, z), Vector3(0.03, 0.12, 0.7), Color(0.20, 0.30, 0.42), false)
					k.lit(Vector3(x - s * 0.43, 1.0, z + 0.24), Vector3(0.02, 0.05, 0.08), [LIME, RED][i % 2], 0.9)
			k.seat(Vector3(mid - 1.2, 0, -1.0), PI / 2, 1)
			k.seat(Vector3(mid - 1.2, 0, -3.4), PI / 2, 2)
			k.person("work", Vector3(x1 - 1.6, 0, 0.6), -PI / 2)

# The walls above the fittings, and an island down the middle of the wider units with a way round it.
static func _middle(k: Kit, kind: int, x0: float, x1: float, hz: float, neon: Color, inner: Color, n: int) -> void:
	var mid := (x0 + x1) * 0.5
	for s in [-1.0, 1.0]:
		var x: float = x0 + 0.03 if s < 0 else x1 - 0.03
		k.box("paint", Vector3(x, 0.14, 0), Vector3(0.05, 0.28, hz * 2.0), Kit.DARK, false)
		k.box("paint", Vector3(x, 2.1, 0), Vector3(0.05, 0.5, hz * 2.0), neon * 0.45, false)
		k.box("paint", Vector3(x, 2.42, 0), Vector3(0.06, 0.06, hz * 2.0), inner * 1.5, false)
		k.lit(Vector3(x - s * 0.06, 4.75, 0), Vector3(0.07, 0.08, hz * 2.0 - 1.0), neon, 0.85)
		for i in maxi(1, int(hz * 2.0 / 4.2)):
			var z := -hz + 2.4 + i * 4.2
			if z < hz - 1.4:
				k.spray("poster_%d" % ((i * 5 + n + int(s)) % 6), Vector3(x, 3.6, z), Vector3(-s, 0, 0), Vector2(1.5, 2.0))
	for d in [-1.0, 1.0]:      # ducts under the beams
		var x: float = mid + d * (x1 - x0) * 0.40
		k.tube("metal", Vector3(x, 5.0, -hz + 0.4), Vector3(x, 5.0, hz - 0.4), 0.24, Kit.STEEL * 1.2, false, 10)
	k.floor_(mid - 1.6, mid + 1.6, hz - 2.6, hz - 0.3, Kit.SLAB, neon * 0.22, 0.03)
	if x1 - x0 < 16.0 or hz < 6.5:
		return
	var z0 := -hz + 5.0
	var z1 := hz - 6.0
	var long := z1 - z0
	var steps := maxi(1, int(long / 3.4))
	for i in steps:
		var c := Vector3(mid, 0.02, z0 + (i + 0.5) * long / steps)
		match kind:
			0:
				for s in [-1.0, 1.0]:
					for j in 2:
						arcade(k, c + Vector3(s * 0.5, 0, -0.5 + j * 0.95), s * PI / 2, NEONS[(i * 2 + j + int(s) + 1) % 6])
				k.person("idle", c + Vector3(1.6, 0, 0.4), PI / 2)
				k.lit(c + Vector3(0, 3.3, 0), Vector3(1.8, 0.1, 0.1), NEONS[i % 6], 1.0)
			1:
				k.drum("paint", c, 0.08, 0.3, 0.72, Kit.DARK, true, 10)
				k.drum("paint", c + Vector3.UP * 0.72, 0.72, 0.72, 0.06, Color(0.56, 0.34, 0.20), false, 18)
				for a in 3:
					var way := Vector3(cos(a * 2.1 + i), 0, sin(a * 2.1 + i))
					k.drum("paint", c + way * 1.15, 0.24, 0.26, 0.46, Color(0.62, 0.14, 0.12), true, 12)
					k.drum("paint", c + way * 0.42 + Vector3.UP * 0.78, 0.15, 0.08, 0.09, Color(0.85, 0.82, 0.76), false, 10)
					if a != i % 3:
						k.sitter(c + way * 1.15 + Vector3.UP * 0.46, atan2(way.x, way.z), 0.46, 0.2)
				k.drum("glow", c + Vector3.UP * 2.7, 0.3, 0.3, 0.5, Color(1.0, 0.36, 0.16, 0.7), false, 12)
				k.tube("paint", c + Vector3.UP * 3.2, c + Vector3.UP * 5.6, 0.02, Kit.DARK, false, 4)
			2:
				if i % 2 == 0:
					k.car(c, 0.0 if i % 4 else PI)
					k.person("work", c + Vector3(1.5, 0, 0.8), PI / 2)
				else:
					k.box("paint", c + Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 0.7), Color(0.70, 0.12, 0.12))
					for j in 3:
						k.box("metal", c + Vector3(0, 0.25 + j * 0.27, 0.36), Vector3(1.35, 0.03, 0.03), Kit.STEEL * 1.6, false)
					engine(k, c + Vector3(-0.4, 0, 1.3))
			3:
				for s in [-0.65, 0.65]:
					k.box("paint", c + Vector3(s, 0.13, 0), Vector3(0.8, 0.26, 1.8), Color(0.11, 0.11, 0.13))
					k.box("metal", c + Vector3(s, 0.7, -0.8), Vector3(0.7, 1.1, 0.08), Kit.STEEL, false)
					k.lit(c + Vector3(s, 1.25, -0.74), Vector3(0.44, 0.24, 0.03), CYAN, 0.8, Vector3(-0.4, 0, 0))
				k.person("idle", c + Vector3(-0.65, 0.26, 0.1), 0.0)
			4:
				k.box("paint", c + Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 2.3), Color(0.30, 0.20, 0.16))
				for s in [-0.38, 0.38]:
					for j in 11:
						k.box("paint", c + Vector3(s, 1.0, -1.0 + j * 0.2), Vector3(0.62, 0.3, 0.04), NEONS[(j * 5 + i) % 6] * 0.55, false, Vector3(0.12, 0, 0))
				k.board(["SOUL", "PUNK", "SYNTH", "DUB"][(i + n) % 4], c + Vector3(0, 2.9, 0), 0.0, 0.36, neon)
				k.person("idle", c + Vector3(1.4, 0, 0.3), PI / 2)
			5:
				k.drum("paint", c, 1.35, 1.35, 0.3, Color(0.12, 0.12, 0.15), true, 24, Color(0.24, 0.24, 0.28))
				k.drum("glow", c + Vector3.UP * 0.25, 1.38, 1.38, 0.04, Color(neon, 0.9), false, 24)
				k.bikes(c + Vector3(-0.3, 0.3, 0), 1)
			6:
				k.box("paint", c + Vector3(1.0, 0.45, 0), Vector3(1.1, 0.9, 2.2), Color(0.80, 0.82, 0.84))
				for j in 4:
					k.box("paint", c + Vector3(1.0, 0.96 + 0.06 * (j % 2), -0.75 + j * 0.5), Vector3(0.6, 0.12 + 0.05 * (j % 3), 0.36), PAINTS[(i * 3 + j) % 8] * 1.1, false)
				k.person("work", c + Vector3(2.1, 0, 0.2), PI / 2)
			7:
				k.pallet(c + Vector3(0, 0, -0.8), i + n)
				for j in 3:
					k.box("paint", c + Vector3(0, 0.25 + j * 0.34, 0.9), Vector3(1.2, 0.3, 1.0), [Color(0.84, 0.82, 0.76), Color(0.50, 0.66, 0.70), Color(0.78, 0.56, 0.52)][(i + j) % 3], j == 0)

static func arcade(k: Kit, where: Vector3, yaw: float, col: Color) -> void:
	var b := Basis(Vector3.UP, yaw + PI)
	var t := Vector3(0, yaw + PI, 0)
	b = Basis(Vector3.UP, yaw)
	t = Vector3(0, yaw, 0)
	k.box("paint", where + Vector3.UP * 0.5, Vector3(0.78, 1.0, 0.85), Color(0.10, 0.09, 0.13), true, t)
	k.box("paint", where + b * Vector3(0, 1.45, -0.18), Vector3(0.78, 0.95, 0.5), Color(0.10, 0.09, 0.13), false, t)
	k.lit(where + b * Vector3(0, 1.38, 0.09), Vector3(0.6, 0.48, 0.03), col.lerp(Color(0.3, 0.5, 0.9), 0.4), 0.55, t + Vector3(-0.2, 0, 0))
	k.lit(where + b * Vector3(0, 1.85, 0.09), Vector3(0.7, 0.18, 0.03), col, 0.9, t)
	k.box("paint", where + b * Vector3(0, 1.02, 0.34), Vector3(0.74, 0.06, 0.3), Color(0.20, 0.20, 0.24), false, t)
	for x in [-0.2, 0.05, 0.17]:
		k.box("paint", where + b * Vector3(x, 1.07, 0.34), Vector3(0.05, 0.05, 0.05), [RED, AMBER, LIME][int(absf(x) * 10) % 3], false, t)
	for d in [-0.4, 0.4]:
		k.lit(where + b * Vector3(d, 1.0, 0.26), Vector3(0.02, 1.9, 0.04), col, 0.7, t)

# An engine on a stand.
static func engine(k: Kit, where: Vector3) -> void:
	k.box("metal", where + Vector3(0, 0.4, 0), Vector3(0.9, 0.08, 0.7), Color(0.62, 0.14, 0.12), false)
	k.box("metal", where + Vector3(0, 0.75, 0), Vector3(0.6, 0.6, 0.5), Kit.STEEL)
	for i in 4:
		k.box("metal", where + Vector3(-0.22 + i * 0.15, 1.1, 0), Vector3(0.1, 0.12, 0.42), Color(0.72, 0.12, 0.10), false)
		k.tube("metal", where + Vector3(-0.22 + i * 0.15, 0.95, 0.25), where + Vector3(-0.1 + i * 0.08, 0.7, 0.5), 0.035, Kit.RUST, false, 6)
	k.drum("metal", where + Vector3(0.42, 0.72, 0.1), 0.17, 0.17, 0.16, Kit.STEEL * 1.3, false, 10)
	for x in [-0.4, 0.4]:
		k.tube("metal", where + Vector3(x, 0, 0), where + Vector3(x, 0.4, 0), 0.04, Kit.DARK, false, 5)

static func motel(k: Kit, w: float, d: float) -> void:
	var hx := w * 0.5 - 0.4
	var back := -d * 0.5 + 0.4
	var face := back + minf(8.0, d * 0.5)
	var paint := Color(0.74, 0.50, 0.44)
	k.floor_(-w * 0.5 - 2, w * 0.5 + 2, -d * 0.5, d * 0.5 + 2.6, Kit.ASPHALT, Color(0.34, 0.33, 0.35), 0.006)
	k.mass(-hx, hx, back, face, 0, 6.8, [Kit.PLAIN, Kit.PLAIN, Kit.FLATS, Kit.PLAIN], paint)
	k.parapet(-hx, hx, back, face, 6.8, Color(0.30, 0.52, 0.54), 0.8)
	k.box("concrete", Vector3(0, 3.35, face + 0.9), Vector3(hx * 2.0, 0.2, 1.8), Color(0.72, 0.70, 0.66))
	k.box("concrete", Vector3(0, 6.85, face + 1.0), Vector3(hx * 2.0 + 0.6, 0.2, 2.2), Color(0.30, 0.52, 0.54))
	k.lit(Vector3(0, 6.78, face + 2.1), Vector3(hx * 2.0 + 0.6, 0.08, 0.08), PINK, 1.0)
	k.box("metal", Vector3(0, 4.35, face + 1.76), Vector3(hx * 2.0, 0.06, 0.06), Kit.DARK, false)
	k._solid_box(Vector3(0, 3.95, face + 1.76), Vector3(hx * 2.0, 1.0, 0.08))
	for i in int(hx * 2.0 / 0.3):
		k.box("metal", Vector3(-hx + i * 0.3, 3.9, face + 1.76), Vector3(0.03, 0.9, 0.03), Kit.DARK, false)
	var rooms := int(hx * 2.0 / 4.0)
	for i in rooms:
		var x := -hx + (i + 0.5) * hx * 2.0 / rooms
		for f in 2:
			var y := f * 3.45
			k.box("paint", Vector3(x - 1.0, y + 1.05, face + 0.04), Vector3(0.95, 2.1, 0.08), [Color(0.20, 0.46, 0.48), Color(0.72, 0.30, 0.24)][(i + f) % 2], false)
			k.front(Vector3(x - 0.3, y + 0.1, face + 0.04), Vector3(x + 1.7, y + 0.1, face + 0.04), 2.9, Kit.FLATS, paint)
			k.lit(Vector3(x - 1.0, y + 2.4, face + 0.12), Vector3(0.2, 0.2, 0.14), Color(1.0, 0.78, 0.5), 1.0)
		k.tube("metal", Vector3(x + 2.0, 0, face + 1.8), Vector3(x + 2.0, 6.8, face + 1.8), 0.07, Color(0.78, 0.76, 0.72), false, 6)
		k.line(x - 2.0, x - 1.88, face + 3.2, face + 8.0)
		if i % 2 == 0 and d > 18.0:
			k.car(Vector3(x, 0.02, face + 5.6), PI * (i % 4) / 2.0)
	k.tube("metal", Vector3(hx - 1.0, 0, d * 0.5 - 1.0), Vector3(hx - 1.0, 9.0, d * 0.5 - 1.0), 0.16, Kit.DARK, true, 8)
	k.board("PIT LANE MOTEL", Vector3(hx - 3.6, 8.6, d * 0.5 - 0.8), 0.0, 1.3, PINK)
	k.board("VACANCY", Vector3(hx - 2.4, 6.7, d * 0.5 - 0.8), 0.0, 0.6, LIME)
	k.vending(Vector3(-hx + 1.0, 0, face + 0.5), 0.0)
	k.person("idle", Vector3(-hx + 1.0, 0, face + 1.8), PI)
	k.person("idle", Vector3(2.0, 3.45, face + 1.0), 0.0)

# ------------------------------------------------------------------ open ground

static func cars(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.ASPHALT, Color(0.32, 0.31, 0.33), 0.010)
	# Rows of bays across the lot, an aisle between.
	var rows := 1 if d < 13.0 else (2 if d < 30.0 else 4)
	for r in rows:
		var z: float
		if rows == 1:
			z = 0.0
		elif rows == 2:
			z = (-1.0 if r == 0 else 1.0) * (hz - 3.0)
		else:
			z = [-hz + 3.0, -2.7, 2.7, hz - 3.0][r]
		var count := int((w - 1.6) / 2.7)
		for i in count + 1:
			k.line(-count * 1.35 + i * 2.7 - 0.05, -count * 1.35 + i * 2.7 + 0.05, z - 2.4, z + 2.4)
		for i in count:
			if k.rng.randf() < 0.34:
				k.car(Vector3(-count * 1.35 + (i + 0.5) * 2.7, 0.02, z), 0.0 if k.rng.randf() < 0.6 else PI)
	if w > 14.0 and d > 14.0:
		k.lamp(Vector3(0, 0, 0), 1.4, 0.0, false, 7.5)
		k.lamp(Vector3(0, 0, 0), 1.4, PI, false, 7.5)
		for s in [-1.0, 1.0]:
			k.box("concrete", Vector3(s * (hx - 0.4), 0.12, 0), Vector3(0.4, 0.24, d - 6.0), Color(0.62, 0.60, 0.58), false)
		k.box("paint", Vector3(hx - 1.2, 0.8, hz - 0.8), Vector3(0.5, 1.6, 0.4), Color(0.16, 0.36, 0.62))
		k.lit(Vector3(hx - 1.2, 1.35, hz - 0.58), Vector3(0.32, 0.22, 0.03), CYAN, 0.7)
		k.board("P", Vector3(-hx + 0.8, 3.0, hz - 0.6), 0.0, 1.1, CYAN)
		k.tube("metal", Vector3(-hx + 0.8, 0, hz - 0.6), Vector3(-hx + 0.8, 2.3, hz - 0.6), 0.07, Kit.DARK, true, 7)
	if n % 3 == 0:
		k.skip(Vector3(-hx + 1.8, 0, -hz + 1.0))

static func park(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.GRASS, Color(0.24, 0.40, 0.20), 0.012)
	k.floor_(-1.5, 1.5, -hz, hz, Kit.PAVING, Color(0.58, 0.54, 0.52), 0.020)
	k.floor_(-hx, hx, -1.5, 1.5, Kit.PAVING, Color(0.58, 0.54, 0.52), 0.022)
	var big := minf(w, d) > 22.0
	if big:
		# A fountain where the paths cross.
		k.floor_(-5.0, 5.0, -5.0, 5.0, Kit.PAVING, Color(0.64, 0.58, 0.54), 0.026)
		k.drum("concrete", Vector3.ZERO, 3.0, 3.0, 0.5, Color(0.64, 0.62, 0.62), true, 18)
		k.drum("water", Vector3(0, 0.44, 0), 2.7, 2.7, 0.08, Color(0.1, 0.3, 0.36), false, 18)
		k.drum("concrete", Vector3.ZERO, 0.5, 0.35, 1.5, Color(0.64, 0.62, 0.62), true, 10)
		k.drum("concrete", Vector3(0, 1.5, 0), 0.3, 1.2, 0.3, Color(0.64, 0.62, 0.62), false, 14)
		k.drum("glow", Vector3(0, 0.50, 0), 2.72, 2.72, 0.04, Color(0.2, 0.75, 0.9, 0.35), false, 18)
		k.drum("glass", Vector3(0, 1.8, 0), 0.22, 0.03, 1.3, Color(0.6, 0.75, 0.8), false, 8)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx: float = sx * hx * 0.55
			var cz: float = sz * hz * 0.55
			k.tree(Vector3(cx + k.rng.randf_range(-1, 1), 0, cz + k.rng.randf_range(-1, 1)), k.rng.randf_range(1.1, 1.5), [Color(0.17, 0.35, 0.17), Color(0.50, 0.30, 0.38), Color(0.22, 0.38, 0.16)][(n + int(sx)) % 3])
			if big:
				k.tree(Vector3(sx * (hx - 2.0), 0, sz * (hz - 2.4)), k.rng.randf_range(0.8, 1.1))
				k.planter(sx * 6.0 - 1.4, sx * 6.0 + 1.4, sz * 2.8 - 0.45, sz * 2.8 + 0.45)
	k.seat(Vector3(hx * 0.45, 0, 2.2), PI, 1 + n % 2)
	k.seat(Vector3(-hx * 0.45, 0, -2.2), 0.0, n % 3)
	k.lamp(Vector3(-2.0, 0, 2.0), 0.7, PI * 0.75, true, 4.2)
	k.lamp(Vector3(2.0, 0, -hz + 2.0), 0.7, 0.0, true, 4.2)
	k.bin(Vector3(2.1, 0, hz - 1.4))
	k.person("walk", Vector3(-0.6, 0.02, -hz + 1.5), 0.0, Vector3(-0.6, 0.02, -5.2 if big else hz - 1.5))
	k.person("idle", Vector3(3.4, 0.02, 3.6 if big else 1.0), 2.4)

static func court(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.SLAB, Color(0.44, 0.43, 0.45), 0.010)
	var long_x := w >= d
	var keep := k.frame
	if not long_x:
		k.frame = k.frame * Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)
		var t := hx
		hx = hz
		hz = t
	var cx := minf(hx - 2.0, 13.0)
	var cz := minf(hz - 2.0, 7.4)
	var paint: Color = [Color(0.52, 0.24, 0.20), Color(0.18, 0.34, 0.48), Color(0.36, 0.26, 0.48)][n % 3]
	k.floor_(-cx, cx, -cz, cz, Kit.ASPHALT, paint, 0.018)
	var white := Color(0.88, 0.86, 0.80)
	for z in [-cz, cz]:
		k.line(-cx, cx, z - 0.05, z + 0.05, white, 0.028)
	for x in [-cx, 0.0, cx]:
		k.line(x - 0.05, x + 0.05, -cz, cz, white, 0.028)
	for s in [-1.0, 1.0]:
		k.floor_(s * cx - (0.0 if s < 0 else 4.4), s * cx + (4.4 if s < 0 else 0.0), -1.9, 1.9, Kit.ASPHALT, paint.lerp(Color(0.85, 0.62, 0.2), 0.45), 0.023)
		for i in 14:
			var a := -PI / 2 + PI * (i + 0.5) / 14.0
			k.box("paint", Vector3(s * (cx - 1.2 - cos(a) * 5.4), 0.028, sin(a) * minf(5.4, cz - 0.3)), Vector3(0.08, 0.012, 1.25), white, false, Vector3(0, s * a, 0))
		k.tube("metal", Vector3(s * (cx + 0.7), 0, 0), Vector3(s * (cx + 0.7), 3.3, 0), 0.1, Kit.DARK, true, 8)
		k.tube("metal", Vector3(s * (cx + 0.7), 3.2, 0), Vector3(s * (cx - 0.4), 3.4, 0), 0.07, Kit.DARK, false, 6)
		k.box("paint", Vector3(s * (cx - 0.45), 3.5, 0), Vector3(0.06, 1.1, 1.8), white, false)
		k.box("paint", Vector3(s * (cx - 0.50), 3.35, 0), Vector3(0.03, 0.5, 0.62), Color(0.8, 0.2, 0.1), false)
		for i in 10:
			var a := TAU * i / 10.0
			k.box("metal", Vector3(s * (cx - 0.78) + cos(a) * 0.24, 3.1, sin(a) * 0.24), Vector3(0.05, 0.03, 0.17), Color(0.85, 0.3, 0.1), false, Vector3(0, -a, 0))
			k.box("paint", Vector3(s * (cx - 0.78) + cos(a) * 0.19, 2.88, sin(a) * 0.19), Vector3(0.015, 0.42, 0.015), white, false)
	for i in 14:
		var a := TAU * i / 14.0
		k.box("paint", Vector3(cos(a) * 1.8, 0.028, sin(a) * 1.8), Vector3(0.08, 0.012, 0.84), white, false, Vector3(0, -a, 0))
	k.fence(Vector3(-hx + 0.4, 0, -hz + 0.4), Vector3(hx - 0.4, 0, -hz + 0.4), 3.6)
	k.fence(Vector3(-hx + 0.4, 0, -hz + 0.4), Vector3(-hx + 0.4, 0, hz * 0.2), 3.6)
	# A practice wall, painted.
	k.box("concrete", Vector3(hx * 0.35, 1.7, hz - 0.7), Vector3(hx * 0.9, 3.4, 0.4), Color(0.58, 0.56, 0.56))
	k.spray(load("res://graffiti.gd").piece(n * 5 + 2), Vector3(hx * 0.35, 1.7, hz - 0.9), Vector3.FORWARD, Vector2(hx * 0.85, 3.0))
	k.spray(load("res://graffiti.gd").piece(n * 5 + 6), Vector3(hx * 0.35, 1.7, hz - 0.5), Vector3.BACK, Vector2(hx * 0.85, 3.0))
	k.seat(Vector3(-hx * 0.55, 0, hz - 1.0), PI, 2)
	k.lamp(Vector3(-hx + 1.0, 0, hz - 1.0), 1.6, PI * 0.75, false, 7.0)
	k.lamp(Vector3(hx - 1.0, 0, -hz + 1.0), 1.6, -PI * 0.25, false, 7.0)
	for i in 4:
		k.person("dance" if i % 2 else "idle", Vector3(cx * (0.25 + 0.5 * (i % 2)) * (-1 if i > 1 else 1), 0.02, [-2.0, 1.4, 2.6, -1.0][i]), i * 1.7)
	k.drum("paint", Vector3(cx * 0.3, 0.02, -0.6), 0.12, 0.12, 0.24, Color(0.75, 0.36, 0.12), false, 9)
	k.frame = keep

static func plaza(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.TILES, Color(0.56, 0.52, 0.56), 0.012)
	for i in 4:
		var r := minf(hx, hz) - 2.0 - i * 2.2
		if r < 3.0:
			break
		for s in [-1.0, 1.0]:
			k.line(-r, r, s * r - 0.12, s * r + 0.12, [Color(0.72, 0.34, 0.42), Color(0.30, 0.50, 0.56)][i % 2], 0.022)
			k.line(s * r - 0.12, s * r + 0.12, -r, r, [Color(0.72, 0.34, 0.42), Color(0.30, 0.50, 0.56)][i % 2], 0.022)
	# The district's sculpture: a crankshaft on end, lit from below.
	k.drum("concrete", Vector3.ZERO, 2.6, 2.4, 0.6, Color(0.40, 0.39, 0.42), true, 16)
	for i in 6:
		var a := i * 2.1
		k.drum("metal", Vector3(cos(a) * 0.7, 0.6 + i * 1.3, sin(a) * 0.7), 1.0, 1.0, 0.4, Kit.STEEL * 1.2, false, 14)
		k.drum("metal", Vector3(0, 1.0 + i * 1.3, 0), 0.42, 0.42, 0.9, Kit.STEEL * 1.4, false, 10)
		k.drum("glow", Vector3(cos(a) * 0.7, 0.98 + i * 1.3, sin(a) * 0.7), 1.03, 1.03, 0.05, Color(NEONS[(n + i) % 6], 0.8), false, 14)
	k._solid_box(Vector3(0, 4.4, 0), Vector3(1.6, 7.6, 1.6))
	k.pool(Vector3.ZERO, false, 8.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.planter(sx * (hx - 3.4) - 1.8, sx * (hx - 3.4) + 1.8, sz * (hz - 3.4) - 0.6, sz * (hz - 3.4) + 0.6)
			k.tree(Vector3(sx * (hx - 3.4), 0.5, sz * (hz - 3.4)), 1.0, Color(0.52, 0.30, 0.40) if n % 2 else Color(0.18, 0.36, 0.18))
			k.lamp(Vector3(sx * (hx - 1.0), 0, sz * (hz - 6.0)), 0.8, -sx * PI / 2, true, 4.6)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4
		k.seat(Vector3(sin(a), 0, cos(a)) * minf(hx, hz) * 0.55, 0.0 if cos(a) < 0 else PI, i % 3)
	for i in 3:
		k.person("idle", Vector3(-hx * 0.5 + i * 1.1, 0.02, hz * 0.2 + (i % 2) * 0.9), i * 2.0)
	k.person("walk", Vector3(-hx + 2, 0.02, hz - 1.6), 0.0, Vector3(hx - 2, 0.02, hz - 1.6))

# Stalls under striped roofs, tables, a string of lamps.
static func market(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.PAVING, Color(0.54, 0.48, 0.44), 0.012)
	var names := ["TAKOYAKI", "GRILL", "NOODLES", "JUICE", "TAPES", "FRUIT", "BAO", "PARTS"]
	var lanes := 1 if d < 15.0 else (2 if d < 30 else 3)
	for lane in lanes:
		var z := -hz + 2.6 + lane * (d - 5.2) / maxf(1.0, lanes - 0.0)
		if lanes == 1:
			z = -hz + 2.4
		for i in int((w - 2.0) / 5.0):
			var x := -hx + 3.2 + i * 5.0
			stall(k, Vector3(x, 0, z), names[(n + i * 3 + lane) % 8], NEONS[(i + lane + n) % 6], i)
	for i in int((w - 4.0) / 3.6):
		var x := -hx + 3.0 + i * 3.6
		var z := hz - 2.4
		k.table(Vector3(x, 0, z), Vector2(1.1, 1.1))
		for s in [-1.0, 1.0]:
			k.box("paint", Vector3(x + s * 0.95, 0.44, z), Vector3(0.4, 0.05, 0.4), Color(0.6, 0.2, 0.16), false)
			k.tube("metal", Vector3(x + s * 0.95, 0, z), Vector3(x + s * 0.95, 0.44, z), 0.04, Kit.STEEL, false, 5)
			if (i + int(s)) % 2 == 0:
				k.sitter(Vector3(x + s * 0.95, 0.465, z), s * PI / 2, 0.465, 0.2)
		k.drum("paint", Vector3(x, 0.79, z), 0.08, 0.14, 0.08, Color(0.85, 0.82, 0.76), false, 8)
	for s in [-1.0, 1.0]:
		k.tube("metal", Vector3(-hx + 0.6, 0, s * (hz - 0.8)), Vector3(-hx + 0.6, 4.6, s * (hz - 0.8)), 0.07, Kit.DARK, true, 6)
		k.tube("metal", Vector3(hx - 0.6, 0, s * (hz - 0.8)), Vector3(hx - 0.6, 4.6, s * (hz - 0.8)), 0.07, Kit.DARK, true, 6)
	for run in 2:
		for i in int(w / 1.3):
			var f := (i + 0.5) / int(w / 1.3)
			var z := lerpf(hz - 0.8, -hz + 0.8, f if run else 1.0 - f)
			var y := 4.5 - sin(f * PI) * 0.9
			k.lit(Vector3(lerpf(-hx + 0.6, hx - 0.6, f), y, z), Vector3(0.14, 0.2, 0.14), [Color(1.0, 0.72, 0.38), Color(1.0, 0.36, 0.28)][i % 2], 0.9)
	k.pool(Vector3(-hx * 0.5, 0, 0), true, 7.0)
	k.pool(Vector3(hx * 0.5, 0, 0), true, 7.0)
	for i in 4:
		k.person("idle", Vector3(-hx + 3.4 + i * (w - 6.8) / 3.0, 0.02, -hz + 5.2), PI + 0.3 * i)
	k.person("walk", Vector3(-hx + 1.5, 0.02, hz - 4.6), 0.0, Vector3(hx - 1.5, 0.02, hz - 4.6))

static func stall(k: Kit, where: Vector3, name: String, col: Color, n: int) -> void:
	var mark := Props.begin(k)
	k.box("paint", where + Vector3(0, 0.48, 0.6), Vector3(3.8, 0.96, 0.8), Color(0.40, 0.27, 0.19))
	k.box("paint", where + Vector3(0, 0.98, 0.6), Vector3(4.0, 0.06, 0.95), Color(0.60, 0.46, 0.32), false)
	for x in [-1.9, 1.9]:
		for z in [-1.1, 1.2]:
			k.tube("metal", where + Vector3(x, 0, z), where + Vector3(x, 2.6, z), 0.04, Kit.DARK, false, 5)
	var cloth := col.lerp(Color(0.55, 0.42, 0.36), 0.35)
	for i in 6:
		k.box("paint", where + Vector3(-1.75 + i * 0.7, 2.72, 0.15), Vector3(0.7, 0.05, 3.1), cloth if i % 2 else Color(0.86, 0.82, 0.74), false, Vector3(0.14, 0, 0))
	for i in 8:
		var kind := (i + n) % 4
		k.box("paint", where + Vector3(-1.65 + i * 0.47, 1.08, 0.62), Vector3(0.4, 0.16, 0.55), [Color(0.75, 0.24, 0.14), Color(0.80, 0.58, 0.18), Color(0.30, 0.48, 0.20), Color(0.62, 0.32, 0.42)][kind], false)
	k.box("metal", where + Vector3(0, 0.7, -0.9), Vector3(3.2, 1.4, 0.5), Color(0.44, 0.42, 0.40))
	k.lit(where + Vector3(0, 2.42, 0.9), Vector3(2.6, 0.06, 0.08), Color(1.0, 0.82, 0.55), 0.9)
	k.board(name, where + Vector3(0, 2.2, 1.66), 0.0, 0.42, col)
	k.person("work", where + Vector3(0.4, 0, -0.25), PI)
	Props.end(mark, "stall")

static func fuel(k: Kit, w: float, d: float) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz + 2.6, Kit.SLAB, Color(0.46, 0.45, 0.46), 0.010)
	k.mass(-hx + 1, hx - 1, -hz + 0.4, -hz + 5.4, 0, 4.4, Kit.PLAIN, Color(0.70, 0.68, 0.66))
	k.shop(-hx + 1.2, hx - 1.2, -hz + 5.4, "FULL TANK MART", AMBER)
	k.box("concrete", Vector3(0, 5.2, hz * 0.35), Vector3(w - 3.0, 0.7, minf(9.0, d - 10.0)), Color(0.80, 0.78, 0.76))
	k.lit(Vector3(0, 5.2, hz * 0.35 + minf(9.0, d - 10.0) * 0.5 + 0.04), Vector3(w - 2.9, 0.3, 0.08), RED, 0.9)
	for i in 3:
		k.lit(Vector3((i - 1) * (w - 6.0) / 3.0, 4.82, hz * 0.35), Vector3(2.2, 0.06, 1.0), Color(0.95, 0.97, 1.0), 1.0)
		k.pool(Vector3((i - 1) * (w - 6.0) / 3.0, 0, hz * 0.35), false, 6.0)
	for x in [-w * 0.25, w * 0.25]:
		k.box("concrete", Vector3(x, 0.1, hz * 0.35), Vector3(1.4, 0.2, 5.0), Color(0.62, 0.60, 0.58))
		k.tube("metal", Vector3(x, 0, hz * 0.35), Vector3(x, 5.0, hz * 0.35), 0.18, Color(0.78, 0.76, 0.74), true, 8)
		for z in [-1.6, 1.6]:
			k.fuel_pump(Vector3(x, 0.2, hz * 0.35 + z), PI / 2)
	k.car(Vector3(-w * 0.25 + 2.4, 0.02, hz * 0.35), 0.1)
	k.person("work", Vector3(-w * 0.25 + 1.0, 0.2, hz * 0.35 + 0.2), PI / 2)

static func yard(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.GRAVEL if n % 2 else Kit.SLAB, Color(0.42, 0.38, 0.35), 0.010)
	var tins := [Color(0.62, 0.26, 0.18), Color(0.20, 0.42, 0.52), Color(0.66, 0.50, 0.18), Color(0.28, 0.44, 0.30), Color(0.50, 0.50, 0.52)]
	# Stacks along the back and one side; the rest is room to move.
	var across := int((w - 2.0) / 12.8)
	for i in across:
		var x := -hx + 7.0 + i * 12.8
		for level in 1 + (i + n) % 3:
			k.container(Vector3(x, level * 2.62, -hz + 1.8), 0.0, tins[(i + level * 2 + n) % 5])
		if d > 22.0:
			for level in 1 + (i + n + 1) % 2:
				k.container(Vector3(x, level * 2.62, -hz + 4.9), 0.0, tins[(i * 2 + level + n + 1) % 5])
	if d > 26.0 and w > 16.0:
		k.container(Vector3(-hx + 5.6, 0, 1.0), 0.12, tins[(n + 3) % 5], true)
		k.forklift(Vector3(2.0, 0, 2.0), 0.7)
		k.cabin(Vector3(hx - 5.2, 0, hz - 3.0), 0.0, Color(0.52, 0.58, 0.52), "OFFICE", true)
		k.person("work", Vector3(4.6, 0, 1.2), 2.0)
	for i in 3:
		k.pallet(Vector3(hx - 1.6, 0, -hz + 8.0 + i * 2.0), n + i, 0.1 * i)
	if d > 18.0:
		k.drums(Vector3(-hx + 1.6, 0, hz - 3.6), 5)
		k.tyres(Vector3(-hx + 1.4, 0, hz - 6.0), 5)
		k.tyres(Vector3(-hx + 2.4, 0, hz - 6.2), 3)
	k.fence(Vector3(-hx + 0.3, 0, hz - 0.4), Vector3(-3.4, 0, hz - 0.4))
	k.fence(Vector3(3.4, 0, hz - 0.4), Vector3(hx - 0.3, 0, hz - 0.4))
	k.lamp(Vector3(-hx + 1.0, 0, hz - 1.4), 1.8, PI * 0.8, true, 7.0)

static func tanks(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.SLAB, Color(0.40, 0.39, 0.40), 0.010)
	var r := minf(4.2, minf(w, d) * 0.17)
	var count := 0
	for i in int(w / (r * 2.0 + 3.0)):
		var x := -hx + r + 2.0 + i * (r * 2.0 + 3.0)
		if x > hx - r - 1.0:
			break
		k.tank(Vector3(x, 0, -hz + r + 2.0), r, 5.0 + (i + n) % 3 * 1.6, [Color(0.70, 0.68, 0.64), Color(0.44, 0.52, 0.54), Color(0.62, 0.44, 0.34)][(i + n) % 3])
		count += 1
	k.pipes(Vector3(0, 0, -hz + r * 2.0 + 3.6), w - 4.0, 3, 0.2, Color(0.60, 0.42, 0.20))
	if d > 18.0:
		k.generator(Vector3(-hx + 4.0, 0, hz - 4.6), 0.0)
		k.drums(Vector3(hx - 3.0, 0, hz - 4.0), 5)
		k.pallet(Vector3(hx - 5.4, 0, hz - 4.0), n)
		k.person("work", Vector3(-hx + 7.4, 0, hz - 4.6), PI / 2)
	k.fence(Vector3(-hx + 0.3, 0, hz - 0.4), Vector3(-2.4, 0, hz - 0.4))
	k.fence(Vector3(2.4, 0, hz - 0.4), Vector3(hx - 0.3, 0, hz - 0.4))
	k.lamp(Vector3(0, 0, hz - 3.0), 1.8, PI, false, 7.0)

# A square of tarmac for going sideways on.
static func drift(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.ASPHALT, Color(0.27, 0.27, 0.29), 0.012)
	var black := Color(0.07, 0.07, 0.08)
	for ring in 3:
		var r := minf(hx, hz) * (0.42 + ring * 0.13)
		var steps := 36
		for i in steps:
			if (i * 7 + ring * 5 + n) % 11 < 3:
				continue
			var a := TAU * i / steps
			for t in [0.0, 1.3]:
				k.box("paint", Vector3(cos(a) * (r + t) + ring * 0.6, 0.024 + ring * 0.002, sin(a) * (r + t)), Vector3(0.24, 0.008, TAU * (r + t) / steps + 0.1), black, false, Vector3(0, -a, 0))
	for i in 8:
		var a := TAU * i / 8.0
		var p := Vector3(cos(a), 0, sin(a)) * minf(hx, hz) * 0.28
		k.drum("paint", p, 0.2, 0.04, 0.6, Color(0.90, 0.36, 0.10), false, 8)
		k.drum("paint", p + Vector3.UP * 0.24, 0.135, 0.10, 0.14, Color(0.92, 0.90, 0.86), false, 8)
	k.tyres(Vector3.ZERO, 5)
	for i in 5:
		var a := TAU * i / 5.0
		k.tyres(Vector3(cos(a), 0, sin(a)) * 0.95, 3)
	for i in int(w / 1.2) - 2:
		k.tyres(Vector3(-hx + 1.4 + i * 1.2, 0, -hz + 0.8), 2)
	k.car(Vector3(hx * 0.62, 0.02, hz * 0.66), 0.8, 7 + n % 2)
	k.car(Vector3(-hx * 0.66, 0.02, hz * 0.62), 2.2, 4)
	for i in 5:
		k.person("idle", Vector3(-hx * 0.3 + i * 1.4, 0.02, hz - 1.4), PI + 0.2 * (i - 2))
	k.board("SIDEWAYS ONLY", Vector3(0, 3.4, -hz + 0.8), 0.0, 0.9, NEONS[n % 6])
	for x in [-3.6, 3.6]:
		k.tube("metal", Vector3(x, 0, -hz + 0.7), Vector3(x, 3.4, -hz + 0.7), 0.07, Kit.DARK, false, 6)
	k.lamp(Vector3(-hx + 1.0, 0, -hz + 2.0), 2.0, PI * 0.25, false, 8.0)
	k.lamp(Vector3(hx - 1.0, 0, hz - 2.0), 2.0, -PI * 0.75, true, 8.0)

static func backyard(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, [Kit.GRASS, Kit.SLAB, Kit.GRAVEL][n % 3], [Color(0.26, 0.38, 0.20), Color(0.46, 0.44, 0.45), Color(0.44, 0.40, 0.36)][n % 3], 0.010)
	k.box("paint", Vector3(-hx + 1.7, 1.15, -hz + 1.6), Vector3(2.6, 2.3, 2.2), Color(0.42, 0.32, 0.24))
	k.box("metal", Vector3(-hx + 1.7, 2.4, -hz + 1.6), Vector3(3.0, 0.1, 2.6), Kit.DARK, false, Vector3(0.12, 0, 0))
	k.box("paint", Vector3(-hx + 1.7, 0.95, -hz + 2.72), Vector3(0.9, 1.9, 0.05), Color(0.30, 0.22, 0.17), false)
	if n % 3 != 1:
		k.tree(Vector3(hx * 0.4, 0, -hz * 0.35), k.rng.randf_range(0.8, 1.2), Color(0.20, 0.36, 0.17))
	# Washing on a line.
	if w > 14.0:
		for s in [-1.0, 1.0]:
			k.tube("metal", Vector3(s * 3.0, 0, hz * 0.45), Vector3(s * 3.0, 2.1, hz * 0.45), 0.04, Kit.STEEL, false, 5)
		k.box("paint", Vector3(0, 2.05, hz * 0.45), Vector3(6.0, 0.015, 0.015), Color(0.8, 0.8, 0.8), false)
		for i in 7:
			var tall := 0.5 + 0.3 * ((i * 3 + n) % 3)
			k.box("paint", Vector3(-2.5 + i * 0.82, 2.04 - tall * 0.5, hz * 0.45), Vector3(0.62, tall, 0.02), [Color(0.78, 0.76, 0.72), Color(0.62, 0.24, 0.24), Color(0.24, 0.38, 0.56), Color(0.72, 0.60, 0.28)][(i + n) % 4], false)
			# Shirts have sleeves and trousers have legs; the rest are towels.
			if (i + n) % 3 == 0:
				for s in [-1.0, 1.0]:
					k.box("paint", Vector3(-2.5 + i * 0.82 + s * 0.33, 1.86, hz * 0.45), Vector3(0.16, 0.34, 0.02), Color(0.62, 0.60, 0.58), false, Vector3(0, 0, s * 0.35))
			elif (i + n) % 3 == 1:
				k.box("paint", Vector3(-2.5 + i * 0.82, 2.04 - tall * 0.75, hz * 0.45), Vector3(0.07, tall * 0.55, 0.03), Color(0.10, 0.10, 0.11), false)
	k.skip(Vector3(hx - 1.8, 0, -hz + 1.0), 0.0)
	k.crates(Vector3(hx - 1.4, 0, hz - 1.2), 5)
	k.bin(Vector3(-hx + 0.8, 0, hz - 0.8))
	k.lamp(Vector3(-hx + 0.8, 0, 0), 0.8, PI / 2, true, 4.4)
	if n % 4 == 0:
		k.person("idle", Vector3(0.5, 0.02, hz * 0.1), n)

# The gap between buildings: bins, pipes, a lamp, one side left to walk.
static func alley(k: Kit, w: float, d: float, n: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	k.floor_(-hx, hx, -hz, hz, Kit.ASPHALT, Color(0.28, 0.27, 0.29), 0.010)
	var side := -1.0 if n % 2 else 1.0
	var x := side * (hx - 1.0)
	var z := -hz + 1.6
	var i := n
	while z < hz - 1.4:
		match i % 6:
			0: k.skip(Vector3(x, 0, z), PI / 2, [Color(0.16, 0.34, 0.24), Color(0.42, 0.20, 0.16), Color(0.20, 0.26, 0.40)][n % 3])
			1: k.pallet(Vector3(x, 0, z), i)
			2: k.crates(Vector3(x, 0, z), 4)
			3: k.drums(Vector3(x, 0, z), 4)
			4: k.bin(Vector3(x, 0, z))
			5: k.tyres(Vector3(x, 0, z), 4)
		i += 1
		z += k.rng.randf_range(2.6, 4.4)
	if maxf(w, d) > 11.0:
		k.lamp(Vector3(-side * (hx - 0.4), 0, 0), 0.9, side * PI / 2, n % 3 != 0, 4.8)
