extends RefCounted
# Where everything in the open world is. Pure numbers from one seed: no nodes, so it can be tested on its
# own (tools/dream_check.gd) and is the same on every machine in a room.
#
# Bottom to top: platform 0, LOW TOWN, THE WILD, NEON SKY, THE WALL (the hard part, up through the
# clouds), HEAVEN, SPACE. Islands are baked pieces of the finished levels. Routes climb from each island
# to higher ones, step by step. There is no main path: every island has at least two ways up, every way
# up ends over SPACE_LINE, and the moon takes you from there wherever you are.

const Cuts := preload("res://dream/cuts.gd")
const Spots := preload("res://dream/spots.gd")
const Highways := preload("res://sky/highways.gd")
const Lotus := preload("res://dream/lotus.gd")

const SEED := 90417
const FOUND := 120                  # the first try that gives a layout with no dead ends (tools/dream_layout.gd prints it)
const EDGE := 440.0
const WALL_FROM := 800.0
const HEAVEN_FROM := 1010.0
const SPACE_FROM := 1180.0
const SPACE_LINE := 1400.0        # over this the moon has you
const MOON := Vector3(0, 1600, 0)
const ROAD_Y := [96.0, 639.0]
const TALL := 44.0                # room kept over an island's ground

const ZERO_Y := -150.0

# Band, lowest and highest ground, pieces.
const BANDS := [
	{"name": "low", "title": "LOW TOWN", "y": Vector2(95, 215)},
	{"name": "wild", "title": "THE WILD", "y": Vector2(300, 440)},
	{"name": "neon", "title": "NEON SKY", "y": Vector2(520, 700)},
	{"name": "over", "title": "THE UPSIDE DOWN", "y": Vector2(800, 830)},
	{"name": "heaven", "title": "HEAVEN", "y": Vector2(1045, 1130)},
	{"name": "space", "title": "SPACE", "y": Vector2(1235, 1335)},
]

# The seven lotus cities (dream/lotus.gd): how high, which way off the middle, and the level pieces that are
# their blocks. The five with a height the railway passes stand where it passes, so each has its station.
const CITIES := [
	{"band": "low", "y": 105.0, "way": 5.0, "pieces": ["kick_plaza", "lowline_market", "redline_shops", "fog_motel", "lowline_court", "kick_shops"]},
	{"band": "low", "y": 210.0, "way": -1.0, "pieces": ["hog_church", "bayou_swamp", "hog_fair", "bayou_house", "hog_shrine", "fog_ferry"]},
	{"band": "wild", "y": 318.0, "way": -1.0, "pieces": ["jungle_a", "basin", "jungle_b", "jungle_a", "neon_beach", "jungle_b"]},
	{"band": "wild", "y": 424.0, "way": -1.0, "pieces": ["dust_gulch", "quarry_crusher", "dust_base", "foundry", "yard", "bridgeworks"]},
	{"band": "neon", "y": 532.0, "way": -1.0, "pieces": ["vice_strip", "neon_hotel", "helix", "vice_corner", "neon_beach", "redline_yard"]},
	{"band": "neon", "y": 648.0, "way": 5.4, "pieces": ["midnight_shrine", "redline_shops", "midnight_street", "midnight_shrine", "blackwater", "midnight_street"]},
	{"band": "over", "y": 818.0, "way": 2.2, "pieces": ["hog_hospital", "midnight_street", "vice_corner", "hog_cold", "kick_shops", "blackwater_lock"], "flip": true},
]
const ABOUT := ["hog_church", "hog_hospital"]      # built facing the other way: turned to look at the plaza
const OFF := 108.0                # how far off the middle a city stands
const WIDE := Lotus.PETAL + Lotus.CURL + 4.0

# What a step can be: how much higher than the last, the gap to it, half its width.
const KINDS := {
	"hop": [2.2, 4.6, 2.2], "ledge": [2.1, 4.0, 1.3], "mover": [1.4, 4.2, 2.3], "phase": [1.6, 4.0, 2.3],
	"crumble": [1.9, 4.4, 2.0], "spin": [1.5, 4.4, 2.4], "pad": [11.0, 5.0, 3.0], "lift": [32.0, 3.0, 3.2],
	"knot": [11.0, 20.0, 3.6], "rest": [1.8, 4.6, 4.4], "biome": [1.8, 4.6, 4.6],
}
const EASY := {
	"low": ["hop", "hop", "pad", "hop", "mover", "hop", "rest", "biome", "lift", "hop"],
	"wild": ["hop", "lift", "hop", "ledge", "biome", "knot", "hop", "pad", "crumble", "rest", "hop"],
	"neon": ["hop", "phase", "pad", "hop", "biome", "spin", "knot", "hop", "mover", "lift", "ledge", "rest"],
	"heaven": ["hop", "hop", "lift", "ledge", "hop", "biome", "phase", "rest"],
	"space": ["hop", "crumble", "hop", "mover", "biome", "spin", "ledge", "rest"],
}
# The wall: no lifts, no pads, nothing to rest a hook on, and each stretch asks for something else.
const HARD := [
	["mover", "mover", "ledge", "mover", "hop", "spin"],
	["crumble", "crumble", "hop", "crumble", "ledge", "crumble"],
	["phase", "hop", "phase", "phase", "ledge", "phase"],
	["ledge", "ledge", "knot", "ledge", "ledge", "hop"],
	["spin", "mover", "phase", "crumble", "spin", "ledge"],
]

var islands: Array = []    # {id, piece, band, at (ground, middle), turn, half, flip, doors: [[place, out]], spots}
var stones: Array = []     # the places you wake: {at, turn, theme, route}
var routes: Array = []     # {from, to, band, steps: [{kind, at (top middle), half, ...}]}
var rail: Dictionary = {}  # {pts, cum, total, stations: [{s, at, dir, side, name}], tunnels: [[s0, s1]]}
var grinds: Array = []     # rails to ride down: arrays of points
var zeros: Array = []
var blocks: Array = []     # the level pieces inside the cities, as islands are: {id, piece, band, at, turn, half, flip, doors, spots, city}
var shafts: Array = []     # (x, z) with nothing in the way from space to the low town
var rng := RandomNumberGenerator.new()
var _rail_cells := {}
var _step_cells := {}      # 16 m cells -> [step], for the routes already made

const FILE := "res://dream/layout.res"

# The layout is worked out once (tools/dream_layout.gd) and loaded: the search takes seconds.
func load_or_make() -> void:
	var saved: Resource = load(FILE) if ResourceLoader.exists(FILE) else null
	if saved == null:
		make()
		return
	_roads()
	for key in ["islands", "blocks", "stones", "routes", "rail", "grinds", "zeros", "shafts"]: set(key, saved.get_meta(key))

# What the layout was worked out from, so a test can tell when it is out of date.
static func source() -> String:
	var text := ""
	for path in ["res://dream/plan.gd", "res://dream/spots.gd", "res://dream/cuts.gd"]:
		text += FileAccess.get_file_as_string(path).replace("\r", "")
	return text.md5_text()

func save() -> void:
	var made := Resource.new()
	for key in ["islands", "blocks", "stones", "routes", "rail", "grinds", "zeros", "shafts"]: made.set_meta(key, get(key))
	made.set_meta("source", source())
	ResourceSaver.save(made, FILE, ResourceSaver.FLAG_COMPRESS)

func make() -> void:
	# Tried until no island is a dead end: that is the one rule a layout may not break.
	var from := int(OS.get_environment("DREAM_FROM")) if OS.has_environment("DREAM_FROM") else FOUND
	for attempt in range(from, from + 40):
		if _try(attempt):
			print("LAYOUT try ", attempt)
			break
	_grinds()
	_zeros()
	_shafts()

func _try(attempt: int) -> bool:
	for list in [islands, blocks, stones, routes, grinds, zeros, shafts]: list.clear()
	_rail_cells.clear()
	_step_cells.clear()
	rng.seed = SEED + attempt
	_roads()
	_rail()
	_islands()
	_stones()
	return islands.size() >= CITIES.size() + 12 and stones.size() >= 20 and _routes()

static func band_at(y: float) -> Dictionary:
	if y >= WALL_FROM - 20.0 and y < HEAVEN_FROM:
		return {"name": "wall", "title": "THE WALL"}
	for i in range(BANDS.size() - 1, -1, -1):
		if BANDS[i].name != "over" and y >= BANDS[i].y.x - 35.0: return BANDS[i]
	return BANDS[0]

# ---------------------------------------------------------------- the lines through it

static func _city_at(i: int) -> Vector2:
	var way: float = CITIES[i].way
	if way < 0.0:
		# Toward where the railway goes by at this height; odd ones on the way down.
		var turn := acos(clampf((RAIL_MID - CITIES[i].y) / RAIL_RISE, -1.0, 1.0))
		if i % 2 == 0: turn = TAU - turn
		way = turn * 2.0 + 0.4
	return Vector2(cos(way), sin(way)) * OFF

func _roads() -> void:
	Highways.configure(1.0, [])
	var loops: Array = []
	# A ring road round the lowest city and one round the highest that is the right way up.
	for spec in [[ROAD_Y[0], func(t: float) -> Vector2: return _city_at(0) + Vector2(cos(t), sin(t)) * (238.0 + 7.0 * sin(6.0 * t))],
			[ROAD_Y[1], func(t: float) -> Vector2: return _city_at(5) + Vector2(cos(t), sin(t)) * (238.0 + 7.0 * sin(6.0 * t))]]:
		var pts := PackedVector2Array()
		for k in Highways.STATIONS: pts.append(spec[1].call(TAU * k / Highways.STATIONS))
		var cum := PackedFloat32Array()
		var norms := PackedVector2Array()
		var total := 0.0
		for k in Highways.STATIONS:
			cum.append(total)
			total += pts[k].distance_to(pts[(k + 1) % Highways.STATIONS])
		for k in Highways.STATIONS:
			var along := (pts[(k + 1) % Highways.STATIONS] - pts[(k + Highways.STATIONS - 1) % Highways.STATIONS]).normalized()
			norms.append(Vector2(-along.y, along.x))
		loops.append({"y": spec[0], "pts": pts, "cum": cum, "norms": norms, "total": total})
	Highways.loops = loops

const RAIL_POINTS := 720
const RAIL_MID := 372.0
const RAIL_RISE := 214.0
const STATION_NAMES := ["LAST STOP BEFORE THE FIRST", "MIDDLE OF THE AIR", "ALMOST", "THE SAME STATION AGAIN", "NOBODY'S PLATFORM"]

# Twice round the world and up and down it: one closed curve.
static func rail_point(t: float) -> Vector3:
	var turn := t * TAU
	var a := turn * 2.0 + 0.4
	var out := 378.0 + 14.0 * sin(turn * 2.0) + 6.0 * sin(turn * 5.0)
	return Vector3(cos(a) * out, RAIL_MID - RAIL_RISE * cos(turn), sin(a) * out)

func _rail() -> void:
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()
	var total := 0.0
	for i in RAIL_POINTS + 1:
		var p := rail_point(float(i) / RAIL_POINTS)
		if i > 0: total += p.distance_to(pts[i - 1])
		pts.append(p)
		cum.append(total)
	rail = {"pts": pts, "cum": cum, "total": total, "stations": [], "tunnels": []}
	# A station by each city it passes, on the city's side.
	var stops: Array = []
	for i in range(1, 6):
		if CITIES[i].y > RAIL_MID + RAIL_RISE - 6.0: continue
		var middle := _city_at(i)
		var best := 0
		var near := INF
		for k in RAIL_POINTS:
			var d := absf(pts[k].y - CITIES[i].y - 1.0) * 6.0 + Vector2(pts[k].x, pts[k].z).distance_to(middle)
			if d < near:
				near = d
				best = k
		stops.append([cum[best], middle])
	stops.sort_custom(func(a, b): return a[0] < b[0])
	for i in stops.size():
		var frame := rail_frame(stops[i][0])
		var to := Vector3(stops[i][1].x, frame.origin.y, stops[i][1].y) - frame.origin
		var side := 1.0 if frame.basis.z.dot(to) > 0.0 else -1.0
		rail.stations.append({"s": stops[i][0], "side": side, "frame": frame, "name": STATION_NAMES[i], "at": frame * Vector3(0, 0, side * 5.4)})
	# The longest gaps between stations go through tunnels.
	for i in stops.size():
		var from: float = stops[i][0]
		var to: float = stops[(i + 1) % stops.size()][0]
		if to < from: to += total
		if to - from < 420.0: continue
		var middle := (from + to) * 0.5
		if middle > total: middle -= total
		if middle > 170.0 and middle < total - 170.0: rail.tunnels.append([middle - 150.0, middle + 150.0])

# Where a distance along the line is: x along it, y up, z across.
func rail_frame(s: float) -> Transform3D:
	var total: float = rail.total
	s = fposmod(s, total)
	var cum: PackedFloat32Array = rail.cum
	var i: int = clampi(cum.bsearch(s) - 1, 0, RAIL_POINTS - 1)
	var pts: PackedVector3Array = rail.pts
	var f := clampf((s - cum[i]) / maxf(cum[i + 1] - cum[i], 0.001), 0.0, 1.0)
	var here := (pts[i + 1] - pts[i]).normalized()
	var next := (pts[(i + 1) % RAIL_POINTS + 1] - pts[(i + 1) % RAIL_POINTS]).normalized()
	var before := (pts[posmod(i - 1, RAIL_POINTS) + 1] - pts[posmod(i - 1, RAIL_POINTS)]).normalized()
	var x := ((before + here).lerp(here + next, f)).normalized()
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, z.cross(x).normalized(), z), pts[i].lerp(pts[i + 1], f))

func _near_rail(at: Vector3, reach: float, under: float, over: float) -> bool:
	if reach < 20.0:
		# Small things ask often: by cell.
		if _rail_cells.is_empty():
			for i in RAIL_POINTS:
				var c := Vector2i(floori(rail.pts[i].x / 20.0), floori(rail.pts[i].z / 20.0))
				if not _rail_cells.has(c): _rail_cells[c] = []
				_rail_cells[c].append(rail.pts[i])
		var cell := Vector2i(floori(at.x / 20.0), floori(at.z / 20.0))
		for x in range(-1, 2):
			for z in range(-1, 2):
				for p: Vector3 in _rail_cells.get(cell + Vector2i(x, z), []):
					if p.y > at.y - under and p.y < at.y + over and Vector2(p.x - at.x, p.z - at.z).length() < reach: return true
		return false
	for i in range(0, RAIL_POINTS, 3):
		var p: Vector3 = rail.pts[i]
		if p.y > at.y - under and p.y < at.y + over and Vector2(p.x - at.x, p.z - at.z).length() < reach: return true
	return false

# ---------------------------------------------------------------- islands

func _half(piece: String) -> float:
	if piece == "#cloud": return 26.0
	if piece == "#planet": return 24.0
	for cut in Cuts.LIST:
		if cut.name == piece: return cut.half
	return 30.0

func _islands() -> void:
	for i in CITIES.size():
		var city: Dictionary = CITIES[i]
		var middle := _city_at(i)
		var flip: bool = city.get("flip", false)
		var fold: int = city.pieces.size()
		var entry := {"id": islands.size(), "piece": "#lotus", "band": city.band, "at": Vector3(middle.x, city.y, middle.y), "turn": rng.randf() * TAU, "half": Lotus.REACH, "flip": flip, "doors": [], "spots": [], "fold": fold, "look": i}
		var turn := Basis(Vector3.UP, entry.turn)
		for k in fold:
			var lane := turn * Vector3(sin((k + 0.5) * TAU / fold), 0, cos((k + 0.5) * TAU / fold))
			entry.doors.append([entry.at + lane * Lotus.REACH, lane])
			for r in [48.0, 92.0, 137.0]: entry.spots.append(entry.at + lane * r + lane.cross(Vector3.UP) * (2.6 if k % 2 else -2.6))
		for k in fold: entry.spots.append(entry.at + turn * Vector3(sin(k * TAU / fold), 0, cos(k * TAU / fold)) * 30.0)
		islands.append(entry)
		for k in fold:
			var own := Basis(Vector3.UP, k * TAU / fold)
			var block := {"id": blocks.size(), "piece": city.pieces[k], "band": city.band, "at": entry.at + turn * own * Vector3(0, 0, Lotus.RING), "turn": float(entry.turn) + k * TAU / fold + (PI if city.pieces[k] in ABOUT else 0.0), "half": _half(city.pieces[k]), "flip": flip, "doors": [], "spots": [], "city": entry.id}
			if not flip: _openings(block)
			blocks.append(block)
	# Heaven goes up in a ring of six, each a little over the last; space is a wider one round the station.
	for ring in [["heaven", ["#cloud", "#cloud", "#cloud", "#cloud", "#cloud", "#cloud"], 235.0, 1048.0, 13.0], ["space", ["#planet", "orbital", "#planet", "#planet", "#planet", "#planet"], 265.0, 1238.0, 17.0]]:
		var from := rng.randf() * TAU
		for k in 6:
			var angle := from + k * TAU / 6.0
			var at := Vector3(cos(angle) * ring[2], ring[3] + k * ring[4], sin(angle) * ring[2])
			var entry := {"id": islands.size(), "piece": ring[1][k], "band": ring[0], "at": at, "turn": rng.randf() * TAU, "half": _half(ring[1][k]), "flip": false, "doors": [], "spots": []}
			_openings(entry)
			islands.append(entry)

# Everywhere there is ground to put someone on: the cities' streets, the blocks in them, and what stands alone.
func places() -> Array: return islands + blocks

func _openings(entry: Dictionary) -> void:
	var turn := Basis(Vector3.UP, entry.turn)
	var half: float = entry.half
	if entry.flip or entry.piece.begins_with("#"):
		# The flat back of a piece, or something made in code: open all round.
		var reach := half - 1.6 if entry.piece != "#planet" else half * 0.72
		var y := 0.0 if entry.piece != "#planet" else -3.6
		for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			entry.doors.append([entry.at + turn * (side * reach) + Vector3(0, y, 0), turn * side])
		for i in 5: entry.spots.append(entry.at + turn * (Vector3(cos(i * 1.26), 0, sin(i * 1.26)) * half * 0.45) + Vector3(0, 0.0 if entry.piece != "#planet" else -0.9, 0))
		return
	var found: Dictionary = Spots.OF[entry.piece]
	for d in found.doors: entry.doors.append([entry.at + turn * Vector3(d[0], d[1], d[2]), turn * Vector3(d[3], 0, d[4])])
	for s in found.spots: entry.spots.append(entry.at + turn * Vector3(s[0], s[1], s[2]))

# Whether a step here would be inside an island, a road or the railway.
func _taken(at: Vector3, half: float, but: Array = []) -> bool:
	for other in islands:
		if other.piece == "#lotus":
			var here: Vector3 = Basis(Vector3.UP, -other.turn) * (at - other.at)
			if other.flip:
				if here.y >= 0.0:
					if here.y < 7.0 and Vector2(here.x, here.z).length() < Lotus.REACH - 1.6 + half: return true
					continue
				here = Vector3(here.x, -here.y, -here.z)
			if Lotus.fills(int(other.fold), here, half): return true
			continue
		var under: float = other.half * 0.95 if not other.flip else TALL + 4.0
		var over: float = TALL if not other.flip else 5.0
		if other.piece == "#cloud": over = 16.0
		if at.y < other.at.y - under or at.y > other.at.y + over: continue
		var local: Vector3 = Basis(Vector3.UP, -other.turn) * (at - other.at)
		var reach: float = other.half
		# The root under an island narrows as it goes down.
		if at.y < other.at.y - 6.0 and not other.flip: reach *= clampf(1.1 + (at.y - other.at.y) / (other.half * 1.1), 0.25, 1.0)
		if maxf(absf(local.x), absf(local.z)) < reach + half + 1.5: return true
	if Highways.hits(at, Vector3(half, 1.0, half)): return true
	return _near_rail(at, half + 7.0, 6.0, 6.0)

# ---------------------------------------------------------------- waking stones

const THEMES := ["bed", "bus", "lift", "booth", "phone", "swing", "bath", "altar", "television", "piano"]

# A few outside each city's gates, a short way off and looking in.
func _stones() -> void:
	for city in islands:
		if city.piece != "#lotus" or city.flip or city.at.y > 600.0: continue
		var found := 0
		for attempt in 500:
			if found >= 5: break
			var door: Array = city.doors[rng.randi() % city.doors.size()]
			var at: Vector3 = door[0] + door[1] * rng.randf_range(30.0, 78.0) + (door[1] as Vector3).cross(Vector3.UP) * rng.randf_range(-30.0, 30.0)
			at.y = snappedf(city.at.y + rng.randf_range(-9.0, 14.0), 0.5)
			if Vector2(at.x, at.z).length() > EDGE - 10.0 or _taken(at, 9.0) or _taken(at + Vector3(0, 7, 0), 9.0): continue
			if stones.any(func(s): return s.at.distance_to(at) < 60.0): continue
			stones.append({"at": at, "turn": rng.randf() * TAU, "theme": THEMES[stones.size() % THEMES.size()], "look": Vector3.ZERO, "city": city.id})
			found += 1

# ---------------------------------------------------------------- routes

func _routes() -> bool:
	for stone in stones:
		var near := islands.filter(func(i): return i.band != "over" and i.at.y > stone.at.y - 14.0 and i.at.y < stone.at.y + 80.0)
		near.sort_custom(func(a, b): return (0.0 if a.id == stone.city else a.at.distance_to(stone.at)) < (0.0 if b.id == stone.city else b.at.distance_to(stone.at)))
		for i in mini(4, near.size()):
			var route := _route(stone.at, 5.0, near[i], "low" if near[i].band == "low" else near[i].band, [], false)
			if not route.is_empty():
				stone.look = route.steps[0].at
				_keep(route)
				break
	stones = stones.filter(func(s): return s.look != Vector3.ZERO)
	for station in rail.stations:
		var near := islands.filter(func(i): return i.band != "over" and i.at.y > station.at.y - 14.0 and i.at.y < station.at.y + 90.0 and i.piece == "#lotus")
		near.sort_custom(func(a, b): return a.at.distance_to(station.at) < b.at.distance_to(station.at))
		var out: Vector3 = station.frame.basis.z * station.side
		for i in mini(4, near.size()):
			var route := _route(station.at + Vector3(0, 0.1, 0) + out * 3.4, 1.0, near[i], near[i].band, [], false, out)
			if not route.is_empty():
				route.station = station.name
				_keep(route)
				break
	# Everyone's first way up, before anyone's second takes the room.
	for turn in 4:
		for island in islands:
			if turn > 1 and island.piece != "#lotus": continue
			# One way from cloud to cloud: more is only litter in the sky.
			if turn > 0 and island.band == "heaven": continue
			var ups := islands.filter(func(i): return i.at.y > island.at.y + 6.0 and i.at.y < island.at.y + 330.0 and i.id != island.id and _next(island.band, i.band))
			ups.sort_custom(func(a, b): return _cost(island, a) < _cost(island, b))
			var hard: bool = island.band == "over"
			var gone: Array = routes.filter(func(r): return r.from == island.id).map(func(r): return r.to)
			var route := {}
			for up in ups:
				if up.id in gone and island.piece != "#lotus": continue
				# A city sends each of its ways up out of a different gate.
				var door := _door_to(island, up.at)
				if island.piece == "#lotus": door = island.doors[(turn * 2 + island.id + (1 if turn > 2 else 0)) % island.doors.size()]
				var foot := _foot(door)
				route = _route(foot[0], foot[1], up, island.band, [island.id], hard, door[1])
				if not route.is_empty(): break
			if route.is_empty() and turn == 0 and island.band != "space":
				# Never a dead end: any door to anything higher, until something works.
				for up in ups:
					for door in island.doors:
						for salt in 2:
							if route.is_empty(): route = _try_route(_foot(door)[0], _foot(door)[1], up, island.band, [island.id], hard, door[1], 5 + salt)
			if route.is_empty() and turn == 0 and island.band != "space":
				# Or from a few steps back along a way that comes in.
				for coming in routes.filter(func(r): return r.to == island.id):
					for back in [3, 6, 9, 13]:
						if not route.is_empty() or coming.steps.size() < back + 2: continue
						var step: Dictionary = coming.steps[-back]
						if step.kind in ["mover", "crumble", "phase", "spin"]: continue
						for up in ups.slice(0, 5):
							if route.is_empty(): route = _try_route(step.at, float(step.half), up, island.band, [island.id], hard, Vector3.ZERO, 9 + back)
			if route.is_empty() and island.band == "space":
				for door in island.doors:
					if route.is_empty(): route = _route(_foot(door)[0], _foot(door)[1], {}, "space", [island.id], false, door[1])
			if route.is_empty():
				if turn == 0:
					if OS.has_environment("DREAM_WHY"): print("stuck: ", island.id, " ", island.band, " ", island.piece, " ", island.at, " of ", ups.size())
					return false
				continue
			route.from = island.id
			_keep(route)
	return true

# Where a way out of a door starts: the door, or the last step of a route that already comes in by it.
func _foot(door: Array) -> Array:
	var spot: Vector3 = door[0]
	for route in routes:
		var step: Dictionary = route.steps[-1]
		if absf(step.at.y - spot.y) < 3.0 and Vector2(step.at.x - spot.x, step.at.z - spot.z).length() < 11.0: return [step.at, float(step.half)]
	return [spot, 0.0]

func _keep(route: Dictionary) -> void:
	routes.append(route)
	for step in route.steps:
		var at: Vector3 = step.at
		_mark(at, step)
		if step.kind == "pad":
			for k in range(1, 5): _mark(step.foot + Vector3(0, k * 5.0, 0), {"at": step.foot + Vector3(0, k * 5.0, 0), "half": 0.9, "air": true})
		if step.kind == "lift":
			# The air of a lift is taken too.
			for k in range(1, 5): _mark(Vector3(step.foot.x, step.foot.y + k * 8.0, step.foot.z), {"at": Vector3(step.foot.x, step.foot.y + k * 8.0, step.foot.z), "half": 3.4})

func _mark(at: Vector3, step: Dictionary) -> void:
	var cell := Vector3i((at / 16.0).floor())
	if not _step_cells.has(cell): _step_cells[cell] = []
	_step_cells[cell].append(step)

func _next(a: String, b: String) -> bool:
	var order := ["low", "wild", "neon", "over", "heaven", "space"]
	var step := order.find(b) - order.find(a)
	return step == 0 or step == 1

func _cost(a: Dictionary, b: Dictionary) -> float:
	return Vector2(a.at.x - b.at.x, a.at.z - b.at.z).length() + (b.at.y - a.at.y) * 1.3

func _door_to(island: Dictionary, toward: Vector3) -> Array:
	var best: Array = [island.at + Vector3(island.half, 0, 0), Vector3.RIGHT]
	var score := -INF
	for door in island.doors:
		var way: Vector3 = toward - door[0]
		way.y = 0
		var s: float = (door[1] as Vector3).dot(way.normalized()) * 40.0 - way.length() * 0.3
		if s > score:
			score = s
			best = door
	return best

# The way from a place to an island (or, with none, to the space line). Each step is chosen from the
# band's bag and put where it fits; empty if it could not get there.
func _route(from: Vector3, from_half: float, to: Dictionary, band: String, but: Array, hard: bool, out := Vector3.ZERO) -> Dictionary:
	var spare := rng.seed
	for attempt in 5:
		var made := _try_route(from, from_half, to, band, but, hard, out, attempt)
		if not made.is_empty(): return made
	rng.seed = hash([spare, "after"])
	return {}

func _try_route(from: Vector3, from_half: float, to: Dictionary, band: String, but: Array, hard: bool, out: Vector3, attempt: int) -> Dictionary:
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([SEED, from.round(), to.get("id", -1), attempt])
	var goal: Vector3
	var goal_out := Vector3.ZERO
	if to.is_empty():
		goal = Vector3(from.x * 1.1, SPACE_LINE + 6.0, from.z * 1.1)
	else:
		var door: Array = _door_to(to, from) if attempt < 3 else to.doors[attempt % to.doors.size()]
		goal = door[0]
		goal_out = door[1]
	var lobby := goal + goal_out * 26.0        # the climb goes up out here, clear of the island, then steps in
	var steps: Array = []
	var last := {"at": from, "half": from_half}
	var bag: Array = []
	var chapter := roll.randi() % HARD.size()
	var heading := out
	var turned := 1.0 if roll.randf() < 0.5 else -1.0
	var first := true
	var backed := 0
	var inward := false
	while steps.size() < 150:
		var here: Vector3 = last.at
		var left := goal.y - here.y
		var flat := Vector3(goal.x - here.x, 0, goal.z - here.z)
		if absf(left) < 2.6 and flat.length() < float(last.half) + 5.6 and not first:
			break
		if to.is_empty() and here.y > SPACE_LINE + 1.0: break
		if bag.is_empty():
			if hard:
				bag = (HARD[chapter % HARD.size()] as Array).duplicate()
				bag.append_array(HARD[chapter % HARD.size()])
				bag.append("rest" if chapter % 3 == 2 else "hop")
				chapter += 1
			else:
				bag = (EASY.get(band, EASY.neon) as Array).duplicate()
				for i in range(bag.size() - 1, 0, -1):
					var j := roll.randi() % (i + 1)
					var swap = bag[i]
					bag[i] = bag[j]
					bag[j] = swap
		var kind: String = bag.pop_back()
		if first: kind = "hop"
		var close := absf(left) < 3.0 or flat.length() < 22.0
		if close and left < 6.0 and kind in ["lift", "pad", "knot", "mover", "spin"]: kind = "hop"
		# On the way there, no higher than the ground still to cover asks for.
		var level: bool = not to.is_empty() and Vector2(lobby.x - here.x, lobby.z - here.z).length() > 30.0 and left < 3.0
		if level and kind in ["lift", "pad", "knot"]: kind = "hop"
		if float(KINDS[kind][0]) > maxf(left + 0.4, 2.3) and kind != "hop": kind = "hop"
		var easy := _thin(here.y)
		var stretch := pow(1.0 / easy, 0.7)
		var rise: float = KINDS[kind][0]
		if not kind in ["lift", "pad"]: rise *= stretch
		rise = clampf(rise, -3.0, left) if absf(left) < rise or left < 0.0 else rise
		var gap: float = KINDS[kind][1] * stretch
		var half: float = KINDS[kind][2]
		if kind == "hop": half = roll.randf_range(1.8, 2.7)
		# Head for the foot of the climb; if there is more height than ground left, go round it.
		var to_lobby := Vector2(lobby.x - here.x, lobby.z - here.z).length()
		if not inward and absf(left) < 3.0 and (to_lobby < 15.0 or flat.length() < 24.0): inward = true
		var target := goal if inward or to.is_empty() else lobby
		var toward := Vector3(target.x - here.x, 0, target.z - here.z)
		var want: float = float(last.half) + gap + half
		var way := toward.normalized()
		if not first and to_lobby < 24.0 and left >= 3.0:
			# Round the lobby, at about 17 m from it.
			var spoke := Vector3(here.x - lobby.x, 0, here.z - lobby.z)
			var r := maxf(spoke.length(), 0.01)
			var round_way := spoke.normalized().cross(Vector3.UP) * turned
			way = (round_way + spoke.normalized() * clampf((17.0 - r) / 12.0, -1.0, 1.0)).normalized()
		if first and heading != Vector3.ZERO: way = heading
		if absf(left) < 3.0: want = minf(want, maxf(flat.length() - 2.0, float(last.half) + half + 1.0))
		var placed := false
		for bend in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.2, -2.2, 3.0]:
			var dir := way.rotated(Vector3.UP, bend * turned)
			var at := here + dir * want
			at.y = here.y + rise
			if _step_blocked(at, half, kind, here, steps) or _on_a_doorstep(at, half, but, to.get("id", -1)): continue
			# Not into the last approach's own island unless it is the final hop.
			var step := {"kind": kind, "at": at, "half": half, "dir": dir, "phase": roll.randf()}
			if kind == "knot": step.anchor = at + dir * 2.0 + Vector3(0, 9.0, 0)
			if kind == "biome": step.biome = roll.randi()
			if kind == "pad" or kind == "lift": step.foot = here
			steps.append(step)
			last = step
			placed = true
			break
		if not placed:
			# Into a corner: back out of it and go round the other way.
			if backed >= 7 or steps.size() < 2: return {}
			backed += 1
			turned = -turned
			for i in mini(2 + backed, steps.size() - 1): steps.pop_back()
			last = steps[-1]
			continue
		first = false
	if steps.size() >= 150 or steps.is_empty(): return {}
	return {"from": -1, "to": to.get("id", -1), "band": band, "hard": hard, "goal": goal, "steps": steps, "start": from, "start_half": from_half}

# The way out of every island is kept for its own routes.
func _on_a_doorstep(at: Vector3, half: float, but: Array, to: int) -> bool:
	for island in islands:
		if island.id == to or island.id in but or absf(island.at.y - at.y) > 9.0: continue
		if Vector2(island.at.x - at.x, island.at.z - at.z).length() > island.half * 1.42 + 18.0 + half: continue
		for door in island.doors:
			var spot: Vector3 = door[0] + door[1] * 9.0
			if Vector2(spot.x - at.x, spot.z - at.z).length() < 7.0 + half: return true
	return false

const THROW := 20.0      # how far up a jump pad sends you, and a little

# Whether something here would be hit by the head of whoever that pad throws.
static func _over_pad(foot: Vector3, at: Vector3, half: float) -> bool:
	return at.y > foot.y + 1.5 and at.y < foot.y + THROW and Vector2(at.x - foot.x, at.z - foot.z).length() < half * 1.42 + 0.9

func _step_blocked(at: Vector3, half: float, kind: String, here: Vector3, steps: Array) -> bool:
	if Vector2(at.x, at.z).length() > EDGE + 60.0: return true
	if _taken(at, half) : return true
	if kind == "lift":
		for k in 5:
			if _taken(here.lerp(at, k / 4.0) * Vector3(0, 1, 0) + Vector3(here.x, 0, here.z), 3.0) and k > 0: return true
	if _taken(at + Vector3(0, 4.0, 0), half * 0.6): return true
	if kind == "pad":
		for k in range(1, 5):
			var air := here + Vector3(0, k * THROW / 4.0, 0)
			if _taken(air, 1.0): return true
			var cell_ := Vector3i((air / 16.0).floor())
			for x in range(-1, 2):
				for z in range(-1, 2):
					for step in _step_cells.get(cell_ + Vector3i(x, 0, z), []):
						if _over_pad(here, step.at, float(step.half)): return true
	# Not over or under this route's other steps too closely.
	for i in range(maxi(0, steps.size() - 60), steps.size()):
		var other: Vector3 = steps[i].at
		if absf(other.y - at.y) < 5.5 and Vector2(other.x - at.x, other.z - at.z).length() < float(steps[i].half) + half + 0.8: return true
		if steps[i].kind == "pad" and _over_pad(steps[i].foot, at, half): return true
		if kind == "pad" and _over_pad(here, steps[i].at, float(steps[i].half)): return true
		if steps[i].kind == "lift" and at.y > other.y - 32.0 and at.y < other.y + 4.0 and Vector2(steps[i].foot.x - at.x, steps[i].foot.z - at.z).length() < half + 4.0: return true
	var cell := Vector3i((at / 16.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for step in _step_cells.get(cell + Vector3i(x, y, z), []):
					if absf(step.at.y - at.y) < 5.0 and Vector2(step.at.x - at.x, step.at.z - at.z).length() < float(step.half) + half + 1.5: return true
	for stone in stones:
		if absf(stone.at.y - at.y) < 7.0 and Vector2(stone.at.x - at.x, stone.at.z - at.z).length() < 6.5 + half and here.distance_to(stone.at) > 0.5: return true
	return false

# How strong gravity is at a height, as a share of the usual.
static func thin(y: float) -> float:
	return lerpf(1.0, 0.8, smoothstep(HEAVEN_FROM - 20.0, HEAVEN_FROM + 40.0, y)) * lerpf(1.0, 0.5, smoothstep(SPACE_FROM - 20.0, SPACE_FROM + 40.0, y))

func _thin(y: float) -> float:
	return thin(y)

# ---------------------------------------------------------------- the rest

# Long rails from a high island down to a lower one, to be ridden.
func _grinds() -> void:
	var pairs: Array = []
	for a in islands:
		if a.piece != "#lotus": continue
		for b in islands:
			if b.piece != "#lotus" or b.flip or b.at.y > a.at.y - 25.0 or b.at.y < a.at.y - 330.0: continue
			for from in a.doors:
				for to in b.doors:
					var length: float = (from[0] as Vector3).distance_to(to[0])
					if length > 110.0 and length < 430.0: pairs.append([length + 200.0 * (from[1] as Vector3).distance_to(to[1]), from, to, a.id, length])
	pairs.sort_custom(func(p, q): return p[0] < q[0])
	var sent := {}
	for pair in pairs:
			if grinds.size() >= 12: break
			if sent.get(pair[3], 0) >= 3: continue
			var from: Array = pair[1]
			var to: Array = pair[2]
			var length: float = pair[4]
			var pts := PackedVector3Array()
			var ok := true
			var p0: Vector3 = from[0] + from[1] * 3.0 + Vector3(0, 0.7, 0)
			var p3: Vector3 = to[0] + to[1] * 3.5 + Vector3(0, 1.6, 0)
			var p1: Vector3 = p0 + from[1] * length * 0.4 + Vector3(0, 6, 0)
			var p2: Vector3 = p3 + to[1] * length * 0.4 + Vector3(0, 10, 0)
			for i in 61:
				var p := p0.bezier_interpolate(p1, p2, p3, i / 60.0)
				if i > 4 and i < 56 and _taken(p, 1.5): ok = false
				pts.append(p)
			if not ok or grinds.any(func(g): return g[0].distance_to(pts[0]) < 8.0): continue
			grinds.append(pts)
			sent[pair[3]] = int(sent.get(pair[3], 0)) + 1

# Platform 0s, far down in the dark: thin enough to have to look for, thick enough that a fall can find one.
func _zeros() -> void:
	for i in 52:
		var out := 67.0 * sqrt(i + 1.0)
		var a := i * 2.399963
		zeros.append(Vector3(roundf(cos(a) * out), ZERO_Y, roundf(sin(a) * out)))

func _shafts() -> void:
	for x in range(-24, 25):
		for z in range(-24, 25):
			var at := Vector2(x, z) * 19.0
			if at.length() > EDGE or shafts.size() >= 40: continue
			if _clear_down(at, 13.0): shafts.append(at)
	# Spread over the world rather than all in one corner.
	shafts.sort_custom(func(a, b): return hash(a) < hash(b))

func _clear_down(at: Vector2, reach: float) -> bool:
	for island in islands:
		if at.distance_to(Vector2(island.at.x, island.at.z)) < (WIDE if island.piece == "#lotus" else island.half * 1.42) + reach: return false
	for route in routes:
		for step in route.steps:
			if at.distance_to(Vector2(step.at.x, step.at.z)) < step.half + reach: return false
	for i in range(0, RAIL_POINTS, 4):
		if at.distance_to(Vector2(rail.pts[i].x, rail.pts[i].z)) < 6.0 + reach: return false
	for loop in Highways.loops:
		if Highways._across(loop, at) < Highways.WIDTH * 0.5 + reach: return false
	for stone in stones:
		if at.distance_to(Vector2(stone.at.x, stone.at.z)) < 7.0 + reach: return false
	return true
