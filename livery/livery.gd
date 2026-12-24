extends RefCounted
## Vehicle liveries: the catalogue, the validation, the saving and the paint itself.
##
## Everything here is cosmetic. A look is data about colour and graphics and nothing else; handling, the hull,
## collision, health and weapons live in `arena_vehicles.gd`'s SPECS and never read a look. The paint is one
## shader (`livery.gdshader`) over the hulls' existing meshes, so a livery costs one material, never a model.
##
## A look is a small array, safe to save and to send:
##     [livery id, finish, primary, secondary, accent, underglow]
## the id a string from LIVERIES (ids are stable, the list is append-only), the rest integers: a finish index
## or a PALETTE index, -1 meaning "the livery's own". `clean()` makes anything into a valid look, so missing
## or damaged data falls back to the factory finish and a peer can never make a vehicle draw something odd.
##
## A new hull needs one entry in HULLS (its size and where the door decal sits) and nothing else. A livery may
## list `only` classes if it is not meant for every hull.

const SHADER := preload("res://livery/livery.gdshader")
const ATLAS := preload("res://art/liveries/decals.png")
const SAVE := "user://liveries.cfg"

const FINISHES := ["GLOSS", "MATTE", "SATIN", "METALLIC", "PEARL", "CARBON"]
const DEFAULT_ID := "stock"

# Colours for the pickers, and the only colours a custom look can ask for. Append only.
const PALETTE := [
	["MIDNIGHT", Color(0.035, 0.035, 0.045)], ["ARCTIC", Color(0.93, 0.95, 0.97)], ["GUNMETAL", Color(0.27, 0.29, 0.33)],
	["CHERRY", Color(0.78, 0.04, 0.09)], ["ELECTRIC BLUE", Color(0.04, 0.3, 0.96)], ["RACING GREEN", Color(0.02, 0.27, 0.13)],
	["BURNT ORANGE", Color(0.85, 0.30, 0.03)], ["AMETHYST", Color(0.36, 0.1, 0.58)], ["CHAMPAGNE", Color(0.82, 0.70, 0.46)],
	["CYAN", Color(0.08, 0.9, 1.0)], ["MAGENTA", Color(1.0, 0.12, 0.62)], ["LIME", Color(0.55, 1.0, 0.12)],
	["YELLOW", Color(1.0, 0.82, 0.04)], ["HOT PINK", Color(1.0, 0.36, 0.62)], ["TEAL", Color(0.08, 0.68, 0.62)],
	["NAVY", Color(0.04, 0.08, 0.32)], ["SILVER", Color(0.72, 0.74, 0.78)], ["BROWN", Color(0.36, 0.2, 0.1)],
	["SAND", Color(0.86, 0.76, 0.55)], ["OLIVE", Color(0.3, 0.34, 0.15)], ["MAROON", Color(0.36, 0.04, 0.08)],
	["SKY", Color(0.45, 0.76, 1.0)], ["MINT", Color(0.6, 1.0, 0.8)], ["NEON VIOLET", Color(0.66, 0.3, 1.0)],
]

# Where each hull's paint sits. size/centre normalise the pattern; decal is [centre z, centre y, length, height]
# of the door sticker in metres; `class` says what kind of design suits it.
const HULLS := {
	"car": {"class": "sport", "centre": Vector3(0, 0.7, 0), "half": Vector3(1.05, 0.7, 2.3),
		"decal": Vector4(0.03, 0.41, 1.2, 0.6), "bike": 0.0,
		"stock_primary": Color(0.68, 0.73, 0.79), "stock_secondary": Color(0.42, 0.47, 0.53)},
	"bike": {"class": "bike", "centre": Vector3(0, 0.55, -0.2), "half": Vector3(0.45, 0.55, 1.55),
		"decal": Vector4(-0.1, 0.36, 0.8, 0.4), "bike": 1.0,
		"stock_primary": Color(0.15, 0.16, 0.19), "stock_secondary": Color(0.7, 0.71, 0.74)},
}

# The designs for a bike are drawn for a bike: the same idea, cut to a tank, a nose cone and a fairing.
const BIKE_GRAPHIC := {1: 20, 2: 21, 3: 22, 4: 21, 5: 21, 6: 21, 7: 20, 8: 21, 9: 24, 10: 22, 14: 23, 15: 22}

const FACTORY := "FACTORY"
const STREET := "STREET"
const FUTURE := "FUTURE"
const STOOGE := "STOOGE"
const GROUPS := [FACTORY, STREET, FUTURE, STOOGE]

# id, name, group, primary, secondary, accent, finish, graphic, then optional: glow, shimmer, decal, under.
static var LIVERIES: Array = _catalogue()

static func _l(id: String, name: String, group: String, p: Color, s: Color, a: Color, finish: int, graphic: int, extra := {}) -> Dictionary:
	var d := {"id": id, "name": name, "group": group, "p": p, "s": s, "a": a, "finish": finish, "graphic": graphic,
		"glow": 0.0, "shimmer": 0.0, "decal": -1, "under": Color(-1, 0, 0)}
	d.merge(extra, true)
	return d

static func _two(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k)

static func _catalogue() -> Array:
	var P: Array = PALETTE
	var list: Array = []
	# Stock: the hulls exactly as they were built.
	list.append(_l(DEFAULT_ID, "FACTORY STEEL", FACTORY, Color(0.68, 0.73, 0.79), Color(0.42, 0.47, 0.53), Color(0.3, 0.95, 1.0), 0, 0))
	for e in [
		["midnight_black", "MIDNIGHT BLACK", 0, 0, Color(0.8, 0.82, 0.86)],
		["arctic_white", "ARCTIC WHITE", 1, 0, Color(0.4, 0.45, 0.5)],
		["gunmetal_grey", "GUNMETAL GREY", 2, 3, Color(0.9, 0.5, 0.1)],
		["cherry_red", "CHERRY RED", 3, 0, Color(0.9, 0.9, 0.92)],
		["electric_blue", "ELECTRIC BLUE", 4, 0, Color(0.95, 0.95, 1.0)],
		["british_green", "BRITISH RACING GREEN", 5, 2, Color(0.82, 0.7, 0.4)],
		["burnt_orange", "BURNT ORANGE", 6, 0, Color(0.1, 0.1, 0.12)],
		["metallic_purple", "METALLIC PURPLE", 7, 3, Color(0.8, 0.6, 1.0)],
		["champagne_gold", "CHAMPAGNE GOLD", 8, 3, Color(0.2, 0.15, 0.1)],
	]:
		var base: Color = P[e[2]][1]
		list.append(_l(e[0], e[1], FACTORY, base, _two(base, 0.58), e[4], e[3], 0))
	# Street racing.
	list.append(_l("tuner_sweep", "TUNER SWEEP", STREET, Color(0.93, 0.94, 0.96), Color(0.08, 0.1, 0.3), Color(0.9, 0.08, 0.14), 0, 4))
	list.append(_l("two_tone", "TWO-TONE", STREET, Color(0.82, 0.82, 0.84), Color(0.07, 0.07, 0.09), Color(0.85, 0.1, 0.12), 2, 3))
	list.append(_l("racing_stripes", "RACING STRIPES", STREET, Color(0.05, 0.2, 0.6), Color(0.75, 0.78, 0.85), Color(0.97, 0.97, 1.0), 0, 1))
	list.append(_l("drift_team", "KAZE DRIFT TEAM", STREET, Color(0.04, 0.04, 0.06), Color(0.95, 0.95, 0.97), Color(0.95, 0.1, 0.38), 0, 5, {"decal": 12}))
	list.append(_l("sponsor_livery", "NOVA SPONSORED", STREET, Color(0.95, 0.95, 0.97), Color(0.08, 0.2, 0.55), Color(0.85, 0.1, 0.12), 0, 6, {"decal": 10}))
	list.append(_l("retro_racer", "RETRO RACER", STREET, Color(0.93, 0.87, 0.7), Color(0.4, 0.15, 0.05), Color(0.82, 0.32, 0.05), 2, 7, {"decal": 11}))
	list.append(_l("geometric", "ASYMMETRIC", STREET, Color(0.05, 0.05, 0.07), Color(1.0, 0.42, 0.5), Color(0.1, 0.85, 0.8), 0, 8))
	list.append(_l("flames", "HOT ROD FLAMES", STREET, Color(0.03, 0.03, 0.04), Color(1.0, 0.82, 0.12), Color(1.0, 0.36, 0.04), 0, 9))
	list.append(_l("graffiti", "STREET TAG", STREET, Color(0.13, 0.13, 0.18), Color(0.55, 1.0, 0.2), Color(1.0, 0.1, 0.55), 2, 10, {"decal": 14}))
	# Futuristic.
	list.append(_l("cyber_neon", "CYBERPUNK NEON", FUTURE, Color(0.04, 0.04, 0.07), Color(0.09, 0.09, 0.14), Color(1.0, 0.12, 0.7), 0, 11, {"glow": 1.1, "under": Color(1.0, 0.12, 0.7)}))
	list.append(_l("circuit", "CIRCUITRY", FUTURE, Color(0.02, 0.03, 0.04), Color(0.04, 0.12, 0.15), Color(0.1, 0.9, 1.0), 0, 12, {"glow": 1.2, "under": Color(0.1, 0.9, 1.0)}))
	list.append(_l("synthwave", "SYNTHWAVE", FUTURE, Color(0.1, 0.03, 0.26), Color(1.0, 0.42, 0.14), Color(1.0, 0.1, 0.55), 0, 13, {"glow": 0.5, "under": Color(1.0, 0.1, 0.65)}))
	list.append(_l("holographic", "HOLOGRAPHIC", FUTURE, Color(0.74, 0.8, 0.9), Color(0.45, 0.5, 0.62), Color(0.7, 0.9, 1.0), 3, 0, {"shimmer": 1.0}))
	list.append(_l("hazard", "INDUSTRIAL HAZARD", FUTURE, Color(0.2, 0.2, 0.22), Color(0.08, 0.08, 0.09), Color(1.0, 0.78, 0.0), 2, 14, {"decal": 15, "under": Color(1.0, 0.7, 0.05)}))
	list.append(_l("stealth", "STEALTH MATTE", FUTURE, Color(0.03, 0.03, 0.035), Color(0.05, 0.05, 0.06), Color(0.9, 0.08, 0.08), 1, 17, {"glow": 0.7, "under": Color(0.9, 0.08, 0.08)}))
	list.append(_l("iridescent", "IRIDESCENT", FUTURE, Color(0.1, 0.45, 0.6), Color(0.06, 0.22, 0.4), Color(0.8, 0.5, 1.0), 4, 0, {"shimmer": 0.9}))
	list.append(_l("team_future", "ZERO-1 FACTORY TEAM", FUTURE, Color(0.94, 0.95, 0.97), Color(0.1, 0.11, 0.16), Color(1.0, 0.45, 0.05), 5, 15, {"decal": 13, "under": Color(1.0, 0.5, 0.1)}))
	# Stooge Edition. Each has its own colours, its own graphic and its own sticker.
	list.append(_l("stooge", "STOOGE EDITION", STOOGE, Color(1.0, 0.78, 0.05), Color(0.07, 0.07, 0.08), Color(0.05, 0.05, 0.06), 0, 2, {"decal": 0, "under": Color(1.0, 0.8, 0.1)}))
	list.append(_l("chimi", "CHIMI SPECIAL", STOOGE, Color(1.0, 0.58, 0.78), Color(0.97, 0.97, 1.0), Color(1.0, 0.2, 0.55), 4, 3, {"decal": 1, "shimmer": 0.3, "under": Color(1.0, 0.3, 0.7)}))
	list.append(_l("hellman", "HELLMAN HOT LAP", STOOGE, Color(0.04, 0.03, 0.03), Color(1.0, 0.85, 0.12), Color(1.0, 0.38, 0.04), 0, 9, {"decal": 2, "under": Color(1.0, 0.35, 0.05)}))
	list.append(_l("greedo", "GREEDO GREEN", STOOGE, Color(0.22, 0.6, 0.14), Color(0.05, 0.25, 0.1), Color(0.6, 1.0, 0.12), 3, 8, {"decal": 3, "under": Color(0.5, 1.0, 0.15)}))
	list.append(_l("dixon", "DIXON MOTORS", STOOGE, Color(0.04, 0.1, 0.38), Color(0.95, 0.95, 0.98), Color(0.85, 0.1, 0.12), 0, 1, {"decal": 4}))
	list.append(_l("gooch", "GOOCH SLIME", STOOGE, Color(0.38, 0.21, 0.09), Color(0.8, 0.62, 0.35), Color(1.0, 0.62, 0.12), 2, 10, {"decal": 5, "under": Color(1.0, 0.6, 0.1)}))
	list.append(_l("gleegack", "GLEEGACK", STOOGE, Color(0.08, 0.58, 0.52), Color(0.3, 0.12, 0.5), Color(0.55, 0.22, 0.85), 4, 15, {"decal": 6, "shimmer": 0.35, "under": Color(0.5, 0.2, 0.9)}))
	list.append(_l("slooma", "SLOOMA", STOOGE, Color(0.6, 1.0, 0.8), Color(0.2, 0.62, 0.55), Color(0.98, 1.0, 1.0), 0, 4, {"decal": 7, "under": Color(0.4, 1.0, 0.75)}))
	list.append(_l("doz", "DOZ AFTER DARK", STOOGE, Color(0.04, 0.05, 0.22), Color(0.12, 0.13, 0.38), Color(0.75, 0.82, 1.0), 1, 11, {"decal": 8, "glow": 0.5, "under": Color(0.5, 0.6, 1.0)}))
	list.append(_l("peta", "PETA BYTE", STOOGE, Color(0.02, 0.03, 0.05), Color(0.04, 0.16, 0.24), Color(0.1, 0.9, 1.0), 0, 12, {"decal": 9, "glow": 0.9, "under": Color(0.1, 0.9, 1.0)}))
	return list

static var _index: Dictionary = {}
static var _chosen: Dictionary = {}
static var _loaded := false

# ------------------------------------------------------------------ the look as data

static func index_of(id: String) -> int:
	if _index.is_empty():
		for i in LIVERIES.size():
			_index[LIVERIES[i].id] = i
	return int(_index.get(id, 0))

static func default_look() -> Array:
	return [DEFAULT_ID, -1, -1, -1, -1, -1]

static func hull_of(kind: String) -> Dictionary:
	return HULLS.get(kind, HULLS["car"])

static func entry(look: Array) -> Dictionary:
	return LIVERIES[index_of(String(look[0]) if not look.is_empty() else DEFAULT_ID)]

# Anything in, a valid look out. Wire data arrives as floats and strings: nothing here trusts its shape.
static func clean(kind: String, look) -> Array:
	var out := default_look()
	if not look is Array or look.is_empty():
		return out
	var id := str(look[0])
	if _index.is_empty():
		index_of(id)
	if not _index.has(id):
		return out
	var made: Dictionary = LIVERIES[int(_index[id])]
	var only: Array = made.get("only", [])
	if not only.is_empty() and not only.has(String(hull_of(kind).get("class", "sport"))):
		return out
	out[0] = id
	for i in range(1, 6):
		if look.size() > i and (look[i] is int or look[i] is float):
			var limit: int = FINISHES.size() - 1 if i == 1 else PALETTE.size() - 1
			out[i] = clampi(int(look[i]), -1, limit)
	return out

static func is_stock(look: Array) -> bool:
	return look[0] == DEFAULT_ID and look.slice(1).all(func(v): return int(v) == -1)

# The finished colours and settings for one hull.
static func resolve(kind: String, look) -> Dictionary:
	var l := clean(kind, look)
	var e: Dictionary = entry(l)
	var hull := hull_of(kind)
	var r := {"id": e.id, "name": e.name, "group": e.group, "glow": e.glow, "shimmer": e.shimmer, "decal": e.decal}
	var stock: bool = l[0] == DEFAULT_ID
	if stock:
		r["p"] = Color(hull["stock_primary"]).linear_to_srgb()
		r["s"] = Color(hull["stock_secondary"]).linear_to_srgb()
	else:
		r["p"] = e.p
		r["s"] = e.s
	r["a"] = e.a
	r["finish"] = e.finish
	if int(l[1]) >= 0:
		r["finish"] = int(l[1])
	for pair in [[2, "p"], [3, "s"], [4, "a"]]:
		if int(l[pair[0]]) >= 0:
			r[pair[1]] = PALETTE[int(l[pair[0]])][1]
	r["graphic"] = int(e.graphic)
	if kind == "bike" or float(hull.get("bike", 0.0)) > 0.5:
		r["graphic"] = int(BIKE_GRAPHIC.get(int(e.graphic), int(e.graphic)))
	var under: Color = e.under
	if int(l[5]) >= 0:
		under = PALETTE[int(l[5])][1]
	r["under"] = under if under.r >= 0.0 else Color(-1, 0, 0)
	r["stock"] = is_stock(l)
	r["look"] = l
	return r

static func under_colour(kind: String, look, fallback: Color) -> Color:
	var c: Color = resolve(kind, look).under
	return c if c.r >= 0.0 else fallback

# ------------------------------------------------------------------ the paint

# A fresh material for this vehicle, or null for the stock hull (it keeps the mesh's own material).
# Each call makes its own, so one vehicle's paint can never leak onto another. `plain` is the same shader for the
# hull's black trim (door seams, belt line): it keeps its colour and finish, but a sticker is drawn across it.
static func material(kind: String, look, plain: bool = false) -> ShaderMaterial:
	var r := resolve(kind, look)
	if r.stock:
		return null
	var hull := hull_of(kind)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("primary", r.p)
	m.set_shader_parameter("secondary", r.s)
	m.set_shader_parameter("accent", r.a)
	m.set_shader_parameter("finish", int(r.finish))
	m.set_shader_parameter("graphic", int(r.graphic))
	m.set_shader_parameter("glow", float(r.glow))
	m.set_shader_parameter("shimmer", float(r.shimmer))
	m.set_shader_parameter("stock", 0.0)
	m.set_shader_parameter("plain", 1.0 if plain else 0.0)
	m.set_shader_parameter("wet", 0.0)
	m.set_shader_parameter("bike", float(hull.bike))
	m.set_shader_parameter("centre", hull.centre)
	m.set_shader_parameter("half_ext", hull.half)
	m.set_shader_parameter("decals", ATLAS)
	m.set_shader_parameter("decal", int(r.decal))
	m.set_shader_parameter("decal_box", hull.decal)
	return m

static func set_wet(m: ShaderMaterial, wet: float) -> void:
	if m != null:
		m.set_shader_parameter("wet", clampf(wet, 0.0, 1.0))

# ------------------------------------------------------------------ choosing and varying

static func random_look(rng: RandomNumberGenerator, kind: String) -> Array:
	var look := default_look()
	look[0] = LIVERIES[1 + rng.randi() % (LIVERIES.size() - 1)].id
	if rng.randf() < 0.45:
		look[1] = rng.randi() % FINISHES.size()
	if rng.randf() < 0.4:
		look[2] = rng.randi() % PALETTE.size()
		look[3] = rng.randi() % PALETTE.size()
		look[4] = rng.randi() % PALETTE.size()
	if rng.randf() < 0.5:
		look[5] = rng.randi() % PALETTE.size()
	return clean(kind, look)

# Liveries a map's own vehicles and a race's computer drivers may wear: all but the plain stock hull.
static func eligible(kind: String) -> Array:
	var out: Array = []
	for e in LIVERIES:
		var only: Array = e.get("only", [])
		if e.id != DEFAULT_ID and (only.is_empty() or only.has(String(hull_of(kind).get("class", "sport")))):
			out.append(e.id)
	return out

# The same look on every machine for the same arrival number: a stride coprime with the list walks it
# without repeating until it has shown everything.
static func for_arena(kind: String, seed: int, index: int) -> Array:
	var ids := eligible(kind)
	var n := ids.size()
	var start := posmod(seed * 2654435761 + 7, n)
	var look := default_look()
	look[0] = ids[posmod(start + index * 7, n)]
	return look

# A computer racer keeps its livery from race to race (it follows the racer's id), and the field never
# repeats one while there are liveries left.
static func for_racers(entries: Array) -> Array:
	var used := {}
	var out: Array = []
	for e in entries:
		var kind := str(e[1])
		var ids := eligible(kind)
		var start := posmod(int(e[0]) * 11 + 3, ids.size())
		var pick := ""
		for step in ids.size():
			var id: String = ids[posmod(start + step, ids.size())]
			if not used.has(id):
				pick = id
				break
		if pick.is_empty():
			pick = ids[start]
		used[pick] = true
		var look := default_look()
		look[0] = pick
		out.append(look)
	return out

# ------------------------------------------------------------------ what each player has chosen

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(SAVE) != OK:
		return
	for kind in HULLS.keys():
		var kept = file.get_value("look", kind, null)
		if kept is Array:
			_chosen[kind] = clean(kind, kept)

static func chosen(kind: String) -> Array:
	_load()
	return clean(kind, _chosen.get(kind, null))

static func choose(kind: String, look) -> void:
	_load()
	_chosen[kind] = clean(kind, look)
	var file := ConfigFile.new()
	file.load(SAVE)
	file.set_value("look", kind, _chosen[kind])
	file.save(SAVE)

static func reset(kind: String) -> void:
	choose(kind, default_look())

# Tests use this to read the saved file again.
static func reload() -> void:
	_chosen.clear()
	_loaded = false

# ------------------------------------------------------------------ names for the menus

static func finish_name(look: Array) -> String:
	var r := resolve("car", look)
	return FINISHES[int(r.finish)]

static func colour_name(index: int) -> String:
	return "LIVERY" if index < 0 else String(PALETTE[index][0])

# Step through the catalogue in order, group by group.
static func step_id(kind: String, look: Array, step: int) -> String:
	var ids: Array = [DEFAULT_ID] + eligible(kind)
	var at := ids.find(String(look[0]))
	return ids[posmod(at + step, ids.size())]
