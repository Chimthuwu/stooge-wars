extends Control
# The map you carry in an outbreak: a small one in the corner, and all of it on the map key. The plan is
# read off the ground itself, a cell at a time, so it needs no drawing for any arena: floor, roofed
# places, walls. On it: you and your team, what you have found, supplies that have come down, the
# errand, where to rally. The dead are never pointed at; where there are many of them it is darker red.
const CELLS := 150           # the longest side
const PER_FRAME := 260
const FOUND := 15.0          # how close you have to come to a cache to have it marked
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
var known := {}              # pickup node id -> true
var heat := []               # [{at, many}] roughly where the dead are thick
var heat_wait := 0.0
var levels := {}
var font: Font
var shape := SphereShape3D.new()

func setup(d) -> void:
	director = d
	font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shape.radius = 0.35
	var nodes: Dictionary = director.nav.get("nodes", {})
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
	low -= Vector2(14, 14)
	high += Vector2(14, 14)
	step = maxf(0.8, maxf(high.x - low.x, high.y - low.y) / CELLS)
	origin = low
	wide = ceili((high.x - low.x) / step)
	tall = ceili((high.y - low.y) / step)
	plan = Image.create(wide, tall, false, Image.FORMAT_RGBA8)
	plan.fill(Color(0, 0, 0, 0))
	picture = ImageTexture.create_from_image(plan)

# The height people walk at near here: the lowest of the walking points close by that is at street level.
func _level(x: float, z: float) -> float:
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
	var space: PhysicsDirectSpaceState3D = director.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	for n in PER_FRAME:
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
			if not down.is_empty():
				var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 1.6, z), Vector3(x, y + 14.0, z), 1))
				ink = Color(0.165, 0.185, 0.165, 0.95) if up.is_empty() else Color(0.285, 0.245, 0.20, 0.96)
			else: ink = Color(0.02, 0.022, 0.03, 0.7)
		plan.set_pixel(cx, cy, ink)
	if row % (wide * 12) < PER_FRAME: picture.update(plan)

func tick(dt: float) -> void:
	if plan == null: return
	if not ready_at: _survey()
	var me: Vector3 = director.game.player.global_position
	for node in director.caches:
		if is_instance_valid(node) and not known.has(node.get_instance_id()) and node.global_position.distance_to(me) < FOUND and director.line(me, node.global_position - Vector3.UP * 0.8):
			known[node.get_instance_id()] = true
	heat_wait -= dt
	if heat_wait <= 0.0:
		heat_wait = 1.6
		heat.clear()
		var cells := {}
		for a in director.actors.values():
			if not a.alive or a.state == "DORMANT": continue
			var key := Vector2i(roundi(a.position.x / 18.0), roundi(a.position.z / 18.0))
			cells[key] = int(cells.get(key, 0)) + 1
		for key in cells:
			if cells[key] >= 3: heat.append([Vector2(key) * 18.0, cells[key]])
	var game = director.game
	visible = game.game_state == "playing" and not game.scoped
	queue_redraw()

func _press(event: InputEvent) -> bool:
	if not event.is_action_pressed("map"): return false
	open = not open
	return true

func _draw() -> void:
	if plan == null or director == null or not director.active: return
	if open:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.008, 0.012, 0.72))
		var room := size - Vector2(120, 150)
		var scale_to := minf(room.x / (wide * step), room.y / (tall * step))
		var extent := Vector2(wide, tall) * step * scale_to
		var corner := (size - extent) * 0.5 + Vector2(0, 12)
		draw_rect(Rect2(corner - Vector2(3, 3), extent + Vector2(6, 6)), Color(BONE, 0.25), false, 1.0)
		draw_texture_rect(picture, Rect2(corner, extent), false)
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

func _marks(put: Callable, zoom: float, frame: Rect2, full: bool) -> void:
	for h in heat:
		var c: Vector2 = put.call(h[0])
		if not frame.grow(-4).has_point(c): continue
		var much := clampf(h[1] / 14.0, 0.15, 1.0)
		var reach := minf(16.0 * zoom, minf(minf(c.x - frame.position.x, frame.end.x - c.x), minf(c.y - frame.position.y, frame.end.y - c.y)))
		for k in 5: draw_circle(c, reach * (1.0 - k * 0.18), Color(0.75, 0.02, 0.03, 0.075 * much + 0.02))
	var game = director.game
	for i in game.pickup_nodes.size():
		var node = game.pickup_nodes[i]
		if not is_instance_valid(node) or i >= game.pickups.size(): continue
		var drop: bool = node in director.drops and not node in director.caches
		if not drop and not known.has(node.get_instance_id()): continue
		var p: Vector2 = put.call(Vector2(node.global_position.x, node.global_position.z))
		if not frame.has_point(p): continue
		var there: bool = node.visible
		var tone := (Color(0.35, 1.0, 0.5) if game.pickups[i].kind == "health" else Color(1.0, 0.8, 0.3)) if there else Color(0.5, 0.5, 0.5, 0.5)
		if game.pickups[i].kind == "health":
			draw_rect(Rect2(p - Vector2(5, 1.6), Vector2(10, 3.2)), tone)
			draw_rect(Rect2(p - Vector2(1.6, 5), Vector2(3.2, 10)), tone)
		else: draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), tone)
	var r: Vector2 = put.call(Vector2(director.rally.x, director.rally.z))
	if frame.has_point(r):
		draw_arc(r, 7.0, 0, TAU, 20, Color(BONE, 0.7), 1.5)
		if full: _word(r + Vector2(0, -11), "RALLY", 11, Color(BONE, 0.7), 1)
	var task = director.task
	if task != null and task.state == 1:
		var tone: Color = task.KINDS[task.kind].color
		var t: Vector2 = put.call(Vector2(task.at.x, task.at.z))
		var held := t.clamp(frame.position + Vector2(8, 8), frame.end - Vector2(8, 8))
		var beat := 6.0 + 2.0 * absf(sin(director.elapsed * 3.0))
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
		if down: draw_arc(p, 9.0 + 3.0 * absf(sin(director.elapsed * 4.0)), 0, TAU, 20, BLOOD, 2.0)
		var ahead: Vector3 = -(game.camera if mine else body).global_basis.z
		var f := Vector2(ahead.x, ahead.z).normalized()
		var s := Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([p + f * 9.0, p - f * 5.0 + s * 5.5, p - f * 2.0, p - f * 5.0 - s * 5.5]), tone)
		if full and not mine: _word(p + Vector2(0, -12), mp.name_of(id), 12, tone, 1)

func _legend(corner: Vector2, extent: Vector2) -> void:
	_word(Vector2(size.x * 0.5, corner.y - 14), "%s    —    WAVE %d" % [str(preload("res://map_catalog.gd").NAMES[director.game.arena_choice]).to_upper(), director.wave], 20, BONE, 1)
	var y := corner.y + extent.y + 22
	var x := corner.x
	for item in [["HEALTH", Color(0.35, 1.0, 0.5)], ["SUPPLIES", Color(1.0, 0.8, 0.3)], ["MANY OF THEM", Color(0.9, 0.1, 0.1)], ["UNDER A ROOF", Color(0.45, 0.39, 0.32)]]:
		draw_rect(Rect2(x, y - 9, 10, 10), item[1])
		_word(Vector2(x + 16, y), item[0], 12, Color(BONE, 0.75))
		x += 36 + font.get_string_size(item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_word(Vector2(corner.x + extent.x, y), "[%s] CLOSE" % director.game.settings.key_name("map"), 12, Color(BONE, 0.6), 2)
