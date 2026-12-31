extends Control
# The map and compass of both swarm modes (zombie_director.gd, invasion.gd): a small map in the corner,
# all of it on the map key, and a compass along the bottom. The plan is read off the ground itself, a
# cell at a time, so it needs no drawing for any arena: floor, roofed places, walls, toxic water. On it:
# you and your team, every living enemy (clumped where they are thick), every pickup lying about,
# supplies that have come down, the errand and where to rally.
#
# The director gives: game, rally, wave, phase, down, active, map_enemies() -> [[position, tough]] and
# map_supplies() -> [node].
const County := preload("res://vault/hog_county.gd")
const TILE := 56.0
var county := false
const City := preload("res://metro/plan.gd")
var city := false           # the county map over the big city: its own streets, quarters and stations
var stops := {}             # the city's stations: number -> [where, name, colour]
var explored := {}
const SURVEY_TIME := 3.0
const RAIL_GOLD := Color("ffbb55")
var surveyed := {}
var station := 0 # County stops use their nonzero x coordinate as the key.
var tuning := 0.0
var notice_until := 0.0
var notice := ""
var last_tile := Vector2i(-99,-99)
const CELLS := 150           # the longest side
const PER_FRAME := 260
const CLUMP := 7.0           # metres: enemies closer than this are one mark
const CLUMPED := 4           # once there are this many of them
const COMPASS := 210.0       # half the compass's width in pixels
const SWEEP := 1.9           # radians either side of where you look that fit on it
const BONE := Color(0.9, 0.93, 0.88)
const BLOOD := Color(1.0, 0.1, 0.16)
const CORNER := 168.0
var director
var origin := Vector2.ZERO   # world x, z of the picture's corner
var step := 1.0              # metres a cell
var wide := 0
var tall := 0
var plan: Image
var picture: ImageTexture
var row := 0                 # the next cell to read
var ready_at := false
var open := false
var clock := 0.0
var foes := []               # [[position, tough]] as of the last tick
var levels := {}
var font: Font
var shape := SphereShape3D.new()

func setup(d) -> void:
	director = d
	font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shape.radius = 0.35
	var nodes: Dictionary = director.game.arena_info.get("nav_nodes", {})
	if nodes.is_empty(): return
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for id in nodes:
		var p: Vector3 = nodes[id]
		low = low.min(Vector2(p.x, p.z))
		high = high.max(Vector2(p.x, p.z))
		var key := Vector2i(floori(p.x / 12.0), floori(p.z / 12.0))
		if not levels.has(key): levels[key] = []
		levels[key].append(p)
	county = director.game.arena_info.has("county_bounds")
	if county:
		var bounds: Rect2 = director.game.arena_info.county_bounds
		city = director.game.arena_info.get("ruined", false)
		if city: _city_stops()
		low = bounds.position
		high = bounds.end
	low -= Vector2(14, 14)
	high += Vector2(14, 14)
	step = maxf(0.8, maxf(high.x - low.x, high.y - low.y) / (CELLS * (2 if city else 1)))
	origin = low
	wide = ceili((high.x - low.x) / step)
	tall = ceili((high.y - low.y) / step)
	plan = Image.create(wide, tall, false, Image.FORMAT_RGBA8)
	plan.fill(Color(0, 0, 0, 0))
	picture = ImageTexture.create_from_image(plan)

# The height people walk at near here: the lowest of the walking points close by that is at street level.
func _level(x: float, z: float) -> float:
	if county: return 0.0
	var key := Vector2i(floori(x / 12.0), floori(z / 12.0))
	var best := NAN
	var cost := INF
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for p: Vector3 in levels.get(key + Vector2i(dx, dz), []):
				var gap := Vector2(p.x - x, p.z - z).length() + absf(p.y - director.rally.y) * 2.0
				if gap < cost:
					cost = gap
					best = p.y
	return best

func _survey() -> void:
	var space: PhysicsDirectSpaceState3D = director.game.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	for n in PER_FRAME * (2 if city else 1):
		if row >= wide * tall:
			ready_at = true
			picture.update(plan)
			return
		var cx := row % wide
		var cy := row / wide
		row += 1
		var x := origin.x + (cx + 0.5) * step
		var z := origin.y + (cy + 0.5) * step
		var y := _level(x, z)
		if is_nan(y): continue
		q.transform.origin = Vector3(x, y + 1.3, z)
		var ink := Color(0, 0, 0, 0)
		if not space.intersect_shape(q, 1).is_empty(): ink = Color(0.60, 0.61, 0.55, 0.97)
		else:
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 1.6, z), Vector3(x, y - 2.6, z), 1))
			if not down.is_empty() and down.position.y < float(director.game.arena_info.get("toxic_y", -INF)):
				ink = Color(0.12, 0.20, 0.05, 0.96)
			elif not down.is_empty():
				var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 1.6, z), Vector3(x, y + 14.0, z), 1))
				ink = Color(0.165, 0.185, 0.165, 0.95) if up.is_empty() else Color(0.285, 0.245, 0.20, 0.96)
			else: ink = Color(0.02, 0.022, 0.03, 0.7)
		plan.set_pixel(cx, cy, ink)
	if row % (wide * 12) < PER_FRAME: picture.update(plan)

func _tile(at: Vector3) -> Vector2i:
	return Vector2i(((Vector2(at.x, at.z) - origin) / TILE).floor())

# The station maps divide the county into strips halfway between adjacent stops.
# Progress belongs to this player's chart and lasts for this expedition.
func _nearest_stop(x: float, unfinished := false) -> int:
	var best := INF
	var result := 0
	for stop in County.STOPS:
		if unfinished and surveyed.has(stop): continue
		var gap := absf(x - stop)
		if gap < best:
			result = stop
			best = gap
	return result

func _city_stops() -> void:
	var lines = load("res://metro/lines.gd")
	for line: Dictionary in lines.LINES:
		for stop: Array in line.stops: stops[stops.size() + 1] = [lines.world(line, stop[0], line.y, 4.5), stop[1], line.colour]
	for stop: Array in lines.BAY: stops[stops.size() + 1] = [Vector3(stop[0], stop[2], lines.BAY_Z + stop[3] * 4.5), stop[1], RAIL_GOLD]

# Three seconds on a platform draws in the streets round it.
func _city_survey(at: Vector3, dt: float) -> void:
	var here := 0
	for i: int in stops:
		var to: Vector3 = stops[i][0]
		if absf(at.y - to.y) < 1.6 and Vector2(at.x - to.x, at.z - to.z).length() < 24.0 and not surveyed.has(i): here = i
	if here != station or director.down: tuning = 0.0
	station = here
	if here == 0 or director.down: return
	tuning += dt
	if tuning < SURVEY_TIME: return
	surveyed[here] = true
	var home := _tile(stops[here][0])
	for x in range(-6, 7):
		for y in range(-6, 7):
			if Vector2(x, y).length() < 6.5: explored[home + Vector2i(x, y)] = true
	notice = "%s SURVEYED    %d / %d" % [stops[here][1], surveyed.size(), stops.size()]
	notice_until = clock + 4.0
	station = 0
	tuning = 0.0

func _station_survey(at: Vector3, dt: float) -> void:
	if city: return _city_survey(at, dt)
	var stop := _nearest_stop(at.x)
	var edge := at.z - County.TRACK
	if director.down or surveyed.has(stop) or absf(at.y - County.DECK) > 0.65 \
			or absf(at.x - stop) > 26.0 or edge < 2.02 or edge > 7.0:
		station = 0
		tuning = 0.0
		return
	if station != stop:
		station = stop
		tuning = 0.0
	tuning += dt
	if tuning < SURVEY_TIME: return
	surveyed[stop] = true
	for x in ceili(wide * step / TILE):
		if _nearest_stop(origin.x + (x + 0.5) * TILE) != stop: continue
		for y in ceili(tall * step / TILE):
			explored[Vector2i(x, y)] = true
	notice = "%s SURVEYED    %d / %d" % [County.STOPS[stop], surveyed.size(), County.STOPS.size()]
	if surveyed.size() == County.STOPS.size(): notice = "COUNTY MAP COMPLETE"
	notice_until = clock + 4.0
	station = 0
	tuning = 0.0

func tick(dt: float) -> void:
	clock += dt
	if county:
		var at: Vector3 = director.game.player.global_position
		_station_survey(at, dt)
		var tile := _tile(at)
		if tile != last_tile:
			last_tile = tile
			for x in range(-1,2):
				for y in range(-1,2): explored[tile+Vector2i(x,y)] = true
	if plan != null and not ready_at: _survey()
	foes = director.map_enemies()
	var game = director.game
	visible = game.game_state == "playing" and not game.scoped
	queue_redraw()

func _press(event: InputEvent) -> bool:
	if not event.is_action_pressed("map"): return false
	open = not open
	return true

func _draw() -> void:
	if director == null or not director.active: return
	if not open: _compass()
	if plan == null: return
	if open:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.008, 0.012, 0.72))
		var room := size - Vector2(120, 150)
		var scale_to := minf(room.x / (wide * step), room.y / (tall * step))
		var extent := Vector2(wide, tall) * step * scale_to
		var corner := (size - extent) * 0.5 + Vector2(0, 12)
		draw_rect(Rect2(corner - Vector2(3, 3), extent + Vector2(6, 6)), Color(BONE, 0.25), false, 1.0)
		draw_texture_rect(picture, Rect2(corner, extent), false)
		if county: _county_plan(corner,extent,scale_to)
		_marks(func(p: Vector2) -> Vector2: return corner + (p - origin) * scale_to, scale_to, Rect2(corner, extent), true)
		_legend(corner, extent)
	else:
		# Fifty metres across, north up, yourself in the middle.
		var frame := Rect2(Vector2(18, 34), Vector2(CORNER, CORNER))
		var me: Vector3 = director.game.player.global_position
		var span := 62.0
		var zoom := CORNER / span
		var from := Vector2(me.x, me.z) - Vector2(span, span) * 0.5
		draw_rect(frame, Color(0.012, 0.01, 0.014, 0.66))
		var src := Rect2((from - origin) / step, Vector2(span, span) / step)
		var cut := src.intersection(Rect2(0, 0, wide, tall))
		if cut.has_area():
			draw_texture_rect_region(picture, Rect2(frame.position + (cut.position - src.position) * step * zoom, cut.size * step * zoom), cut, Color(1, 1, 1, 0.9))
		_marks(func(p: Vector2) -> Vector2: return frame.position + (p - from) * zoom, zoom, frame, false)
		draw_rect(frame, Color(BONE, 0.22), false, 1.0)
		_word(frame.position + Vector2(CORNER * 0.5, -4), "N", 11, Color(BONE, 0.6), 1)
		_word(Vector2(frame.position.x, frame.end.y + 14), "[%s] MAP" % director.game.settings.key_name("map"), 11, Color(BONE, 0.45), 0)

func _word(at: Vector2, text: String, big: int, color: Color, align := 0) -> void:
	var from := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x * 0.5 * align, 0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 4, Color(0, 0, 0, color.a * 0.85))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)

# What a pickup is, for its mark: "" for nothing worth pointing at.
func kind_of(kind: String) -> String:
	if kind in ["health", "tonic"]: return "health"
	if kind in ["ammo", "energy"]: return "ammo"
	if kind in ["fury", "leap", "flak"]: return "power"
	if director.game.WEAPON_KINDS.has(kind) or kind == "portal": return "gun"
	return ""

const TONES := {"health": Color(0.35, 1.0, 0.5), "ammo": Color(0.4, 0.85, 1.0), "power": Color(0.85, 0.5, 1.0), "gun": Color(1.0, 0.8, 0.3)}

func _icon(p: Vector2, what: String, size_of := 1.0) -> void:
	var tone: Color = TONES[what]
	var r := 4.5 * size_of
	draw_circle(p, r + 1.5, Color(0, 0, 0, 0.7))
	match what:
		"health":
			draw_rect(Rect2(p - Vector2(r, r * 0.32), Vector2(r * 2, r * 0.64)), tone)
			draw_rect(Rect2(p - Vector2(r * 0.32, r), Vector2(r * 0.64, r * 2)), tone)
		"ammo":
			for k in 3: draw_rect(Rect2(p + Vector2((k - 1) * r * 0.66 - r * 0.22, -r * 0.8), Vector2(r * 0.44, r * 1.6)), tone)
		"power":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), tone)
		"gun":
			draw_rect(Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2, r * 0.7)), tone)
			draw_rect(Rect2(p - Vector2(r, r * 0.1), Vector2(r * 0.6, r * 0.9)), tone)

# Pickups lying ready: [[position, what]].
func _lying() -> Array:
	var game = director.game
	var out := []
	for i in game.pickup_nodes.size():
		var node = game.pickup_nodes[i]
		if not is_instance_valid(node) or i >= game.pickups.size() or not node.visible: continue
		if county and not explored.has(_tile(node.global_position)): continue
		var what := kind_of(game.pickups[i].kind)
		if what != "": out.append([node.global_position, what])
	return out

# Enemies gathered into clumps: [[centre, how many, any tough one]].
func _clumps(wide_of: float) -> Array:
	var cells := {}
	for foe in foes:
		var at: Vector3 = foe[0]
		var key := Vector2i(floori(at.x / wide_of), floori(at.z / wide_of))
		if not cells.has(key): cells[key] = []
		cells[key].append(foe)
	var out := []
	for key in cells:
		var group: Array = cells[key]
		if group.size() < CLUMPED:
			for foe in group: out.append([foe[0], 1, foe[1]])
			continue
		var centre := Vector3.ZERO
		var tough := false
		for foe in group:
			centre += foe[0]
			tough = tough or foe[1]
		out.append([centre / group.size(), group.size(), tough])
	return out

func _marks(put: Callable, zoom: float, frame: Rect2, full: bool) -> void:
	var game = director.game
	for thing in _lying():
		var p: Vector2 = put.call(Vector2(thing[0].x, thing[0].z))
		if frame.grow(-3).has_point(p): _icon(p, thing[1])
	for node in director.map_supplies():
		if not is_instance_valid(node) or not node.visible: continue
		var p: Vector2 = put.call(Vector2(node.global_position.x, node.global_position.z))
		if frame.grow(-3).has_point(p): draw_arc(p, 8.0 + absf(sin(clock * 3.0)) * 2.0, 0, TAU, 18, Color(BONE, 0.85), 1.5)
	for clump in _clumps(CLUMP):
		var p: Vector2 = put.call(Vector2(clump[0].x, clump[0].z))
		if not frame.grow(-3).has_point(p): continue
		if clump[1] == 1:
			draw_circle(p, 4.5 if clump[2] else 3.2, Color(0, 0, 0, 0.75))
			draw_circle(p, 3.4 if clump[2] else 2.2, Color(1.0, 0.55, 0.1) if clump[2] else BLOOD)
		else:
			var r := minf(11.0, 5.0 + clump[1] * 0.45)
			draw_circle(p, r, Color(0.75, 0.02, 0.04, 0.85))
			draw_arc(p, r, 0, TAU, 18, Color(1.0, 0.55, 0.1) if clump[2] else Color(0, 0, 0, 0.8), 1.5)
			_word(p + Vector2(0, 3.5), str(clump[1]), 10, BONE, 1)
	var r: Vector2 = put.call(Vector2(director.rally.x, director.rally.z))
	if frame.has_point(r):
		draw_arc(r, 7.0, 0, TAU, 20, Color(BONE, 0.7), 1.5)
		if full: _word(r + Vector2(0, -11), "START" if county else "RALLY", 11, Color(BONE, 0.7), 1)
	var task = director.get("task")
	if task != null and task.state == 1:
		var tone: Color = task.KINDS[task.kind].color
		var t: Vector2 = put.call(Vector2(task.at.x, task.at.z))
		var held := t.clamp(frame.position + Vector2(8, 8), frame.end - Vector2(8, 8))
		var beat := 6.0 + 2.0 * absf(sin(clock * 3.0))
		draw_colored_polygon(PackedVector2Array([held + Vector2(0, -beat), held + Vector2(beat, 0), held + Vector2(0, beat), held + Vector2(-beat, 0)]), tone)
		if full: _word(held + Vector2(0, -14), task.KINDS[task.kind].title, 13, tone, 1)
	var mp = game.mp
	for id in mp.fighters():
		var body = mp.body_of(id)
		if body == null: continue
		var p: Vector2 = put.call(Vector2(body.global_position.x, body.global_position.z)).clamp(frame.position + Vector2(5, 5), frame.end - Vector2(5, 5))
		var mine: bool = id == mp.me()
		var down: bool = director.down if mine else (mp.peers.has(id) and mp.peers[id].get("down", false))
		var tone: Color = BLOOD if down else Color(0.75, 1.0, 0.3) if mine else mp.color_of(id)
		if down: draw_arc(p, 9.0 + 3.0 * absf(sin(clock * 4.0)), 0, TAU, 20, BLOOD, 2.0)
		var ahead: Vector3 = -(game.camera if mine else body).global_basis.z
		var f := Vector2(ahead.x, ahead.z).normalized()
		var s := Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([p + f * 9.0, p - f * 5.0 + s * 5.5, p - f * 2.0, p - f * 5.0 - s * 5.5]), tone)
		if full and not mine: _word(p + Vector2(0, -12), mp.name_of(id), 12, tone, 1)

func _city_plan(corner: Vector2, zoom: float) -> void:
	var lines = load("res://metro/lines.gd")
	for line: Dictionary in lines.LINES:
		var tone: Color = (line.colour as Color).lightened(0.25)
		var a: Vector3 = lines.world(line, line.lo, 0, 0)
		var b: Vector3 = lines.world(line, line.hi, 0, 0)
		draw_line(corner + (Vector2(a.x, a.z) - origin) * zoom, corner + (Vector2(b.x, b.z) - origin) * zoom, tone, 2)
	draw_line(corner + (Vector2(lines.BAY_ENDS[0], lines.BAY_Z) - origin) * zoom, corner + (Vector2(lines.BAY_ENDS[1], lines.BAY_Z) - origin) * zoom, RAIL_GOLD, 2)
	for i: int in stops:
		var pin := corner + (Vector2(stops[i][0].x, stops[i][0].z) - origin) * zoom
		draw_circle(pin, 4.4, Color.BLACK)
		draw_circle(pin, 3.4, TONES.health if surveyed.has(i) else (stops[i][2] as Color).lightened(0.25))
	_word(corner + (Vector2(170, 0) - origin) * zoom, "DOWNTOWN", 11, BONE, 1)
	for name: String in City.QUARTERS:
		if City.QUARTERS[name].distance_to(Vector2(170, 0)) > 330.0: _word(corner + (City.QUARTERS[name] - origin) * zoom, name, 10, BONE, 1)

func _county_plan(corner: Vector2,extent: Vector2,zoom: float) -> void:
	var span := TILE*zoom
	for x in ceili(extent.x/span):
		for y in ceili(extent.y/span):
			var tile := Vector2i(x,y)
			if explored.has(tile): continue
			var start := Vector2(tile)*span
			draw_rect(Rect2(corner+start,Vector2.ONE.min((extent-start)/span)*span),Color(0.03,0.06,0.09,0.61))
	if city: return _city_plan(corner, zoom)
	var ink := Color(0.77,0.75,0.64,0.45)
	var gold := RAIL_GOLD
	for side in [-1,1]:
		for x in County.STREETS:
			draw_line(corner+(Vector2(side*x,-610)-origin)*zoom,corner+(Vector2(side*x,186)-origin)*zoom,ink,1.2)
		for z in County.AVENUES:
			var start := 0 if z in [0,-610,186,-190,-230,-270] else 160
			draw_line(corner+(Vector2(side*start,z)-origin)*zoom,corner+(Vector2(side*460,z)-origin)*zoom,ink,1.2)
	draw_line(corner+(Vector2(0,0)-origin)*zoom,corner+(Vector2(0,-610)-origin)*zoom,ink,2)
	draw_line(corner+(Vector2(-475,County.TRACK)-origin)*zoom,corner+(Vector2(475,County.TRACK)-origin)*zoom,gold,2)
	for line: Dictionary in County.Lines.LINES:
		var lay := func(u: float) -> Vector2: return corner+((Vector2(u,line.at) if line.along == "x" else Vector2(line.at,u))-origin)*zoom
		var tone: Color = (line.colour as Color).lightened(0.25)
		draw_line(lay.call(line.lo),lay.call(line.hi),tone,2)
		for stop: Array in line.stops:
			draw_circle(lay.call(stop[0]),3.6,Color.BLACK)
			draw_circle(lay.call(stop[0]),2.6,tone)
	for x in County.STOPS:
		var pin := corner+(Vector2(x,County.TRACK)-origin)*zoom
		var tone: Color = TONES.health if surveyed.has(x) else gold
		draw_circle(pin, 5, Color.BLACK)
		draw_circle(pin, 4, tone, surveyed.has(x), 1.5)
		_word(pin+Vector2(0,-7),County.STOPS[x],10,tone,1)
	for name in County.DISTRICTS:
		var at: Vector2 = County.DISTRICTS[name]
		if name=="DOWNTOWN": at.y -= 55
		_word(corner+(at-origin)*zoom,name,11,BONE,1)

func _legend(corner: Vector2, extent: Vector2) -> void:
	_word(Vector2(size.x * 0.5, corner.y - 14), ("STOOGE CITY    /    FALLEN" if city else "HOGPOCALYPSE NOW    /    COUNTY LINE") if county else "%s    —    WAVE %d" % [str(preload("res://map_catalog.gd").NAMES[director.game.arena_choice]).to_upper(), director.wave], 20, BONE, 1)
	var y := corner.y + extent.y + 22
	if county:
		var hint := "STAND ON A PLATFORM FOR 3 SECONDS TO MAP WHAT IS ROUND IT    %d / %d" % [surveyed.size(), stops.size()] if city else "STAND ON EACH PLATFORM FOR 3 SECONDS TO MAP ITS SECTOR    %d / %d" % [surveyed.size(), County.STOPS.size()]
		if not city and surveyed.size() == County.STOPS.size(): hint = "COUNTY MAP COMPLETE"
		_word(Vector2(size.x * 0.5, y + 21), hint, 12, RAIL_GOLD, 1)
	var items := [["ENEMY", BLOOD], ["HEALTH", TONES.health], ["WEAPON", TONES.gun], ["AMMO", TONES.ammo], ["POWER-UP", TONES.power], ["UNDER A ROOF", Color(0.45, 0.39, 0.32)], ["TOXIC", Color(0.3, 0.55, 0.1)]]
	var close_hint := "[%s] CLOSE" % director.game.settings.key_name("map")
	var width := font.get_string_size(close_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	for item in items:
		width += 36 + font.get_string_size(item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var x := (size.x - width) * 0.5
	for item in items:
		draw_rect(Rect2(x, y - 9, 10, 10), item[1])
		_word(Vector2(x + 16, y), item[0], 12, Color(BONE, 0.75))
		x += 36 + font.get_string_size(item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_word(Vector2(x, y), close_hint, 12, Color(BONE, 0.6))

# Along the bottom: which way is which, where they are thickest near you, and the few things worth
# walking to. Anything behind you sits at whichever end is the shorter turn.
func _compass() -> void:
	var game = director.game
	var me: Vector3 = game.player.global_position
	var ahead: Vector3 = -game.camera.global_basis.z
	var heading := atan2(ahead.x, -ahead.z)
	var middle := Vector2(size.x * 0.5, size.y - 46.0)
	if county and not director.down:
		_survey_guide(me, heading, middle)
	draw_rect(Rect2(middle - Vector2(COMPASS + 8, 9), Vector2(COMPASS * 2 + 16, 18)), Color(0.012, 0.01, 0.014, 0.6))
	draw_line(middle + Vector2(0, -12), middle + Vector2(0, -7), BONE, 2.0)
	for k in 8:
		var off := wrapf(k * PI / 4 - heading, -PI, PI)
		if absf(off) > SWEEP: continue
		var x := middle.x + off / SWEEP * COMPASS
		if k % 2 == 0: _word(Vector2(x, middle.y + 5), ["N", "E", "S", "W"][k / 2], 13, BONE, 1)
		else: draw_line(Vector2(x, middle.y - 4), Vector2(x, middle.y + 4), Color(BONE, 0.4), 1.0)
	var resting: bool = director.phase in ["prep", "break", "ready", "opening"]
	# The thickest knots near you, worst first.
	var near := []
	for clump in _clumps(14.0):
		var gap := Vector2(clump[0].x - me.x, clump[0].z - me.z).length()
		if gap < 70.0: near.append([clump[1] * 20.0 - gap, clump, gap])
	near.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(4, near.size()):
		var clump: Array = near[i][1]
		var p := _on_compass(clump[0], me, heading, middle) + Vector2(0, -15)
		var tone := Color(1.0, 0.55, 0.1) if clump[2] else BLOOD
		draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -5), p + Vector2(5, -5), p + Vector2(0, 4)]), tone)
		if clump[1] > 1: _word(p + Vector2(0, -8), str(clump[1]), 11, tone, 1)
	# Of each sort, only the nearest.
	var best := {}
	for thing in _lying():
		var what: String = thing[1]
		if what == "gun" and not resting and game.owned.size() > 2: continue
		var gap: float = thing[0].distance_to(me)
		if not best.has(what) or gap < best[what][1]: best[what] = [thing[0], gap]
	for node in director.map_supplies():
		if is_instance_valid(node) and node.visible:
			var gap: float = node.global_position.distance_to(me)
			if not best.has("supply") or gap < best.supply[1]: best.supply = [node.global_position, gap]
	for what in best:
		var p := _on_compass(best[what][0], me, heading, middle) + Vector2(0, 16)
		var tone: Color = BONE if what == "supply" else TONES[what]
		if what == "supply": draw_arc(p, 6.0, 0, TAU, 16, tone, 2.0)
		else: _icon(p, what, 1.1)
		if resting or (what == "health" and game.health < 60):
			_word(p + Vector2(0, 17), "%d M" % roundi(best[what][1]), 10, tone, 1)

func _survey_guide(me: Vector3, heading: float, middle: Vector2) -> void:
	var label := middle + Vector2(0, -44)
	if station != 0:
		_word(label, "MAPPING " + str(stops[station][1] if city else County.STOPS[station]), 13, RAIL_GOLD, 1)
		draw_rect(Rect2(label.x - 80, label.y + 4, 160, 3), Color.BLACK)
		draw_rect(Rect2(label.x - 80, label.y + 4, 160 * tuning / SURVEY_TIME, 3), RAIL_GOLD)
	elif clock < notice_until:
		_word(label, notice, 13, TONES.health, 1)
	else:
		if city:
			var best := INF
			var near := 0
			for i: int in stops:
				var off: float = me.distance_squared_to(stops[i][0])
				if off < best and not surveyed.has(i):
					best = off
					near = i
			if near == 0: return
			var there := _on_compass(stops[near][0], me, heading, label)
			_word(there, "%s STATION   %d M" % [stops[near][1], roundi(sqrt(best))], 12, RAIL_GOLD, 1)
			draw_circle(there + Vector2(0, 6), 3, RAIL_GOLD)
			return
		var stop := _nearest_stop(me.x, true)
		if stop == 0: return
		var dest := Vector3(stop, County.DECK, County.TRACK + 4.5)
		var pin := _on_compass(dest, me, heading, label)
		_word(pin, "%s PLATFORM   %d M" % [County.STOPS[stop], roundi(me.distance_to(dest))], 12, RAIL_GOLD, 1)
		draw_circle(pin + Vector2(0, 6), 3, RAIL_GOLD)

func _on_compass(at: Vector3, me: Vector3, heading: float, middle: Vector2) -> Vector2:
	var off := wrapf(atan2(at.x - me.x, -(at.z - me.z)) - heading, -PI, PI)
	return middle + Vector2(clampf(off / SWEEP, -1.0, 1.0) * COMPASS, 0)
