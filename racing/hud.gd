extends RefCounted
# The race HUD, drawn on the game's own HUD layer with its lettering: place and lap top left, times
# top right, the lap map under them, speed bottom right, the car's health and kit bottom left.

const State := preload("res://racing/state.gd")

const GOLD := Color(1.0, 0.82, 0.2)
const PANEL := Color(0.02, 0.03, 0.04, 0.6)

static func draw(hud, race) -> void:
	var size: Vector2 = hud.size
	var game = race.game
	var me: int = game.mp.me()
	if race.phase == "wait":
		hud._text(Vector2(size.x * 0.5, size.y * 0.4), "WAITING FOR RACERS", 40, GOLD, 1)
		return
	if not race.state.racers.has(me):
		hud._text(Vector2(size.x * 0.5, 80), "RACE IN PROGRESS  •  YOU JOIN THE NEXT ONE", 26, GOLD, 1)
		return
	var r: Dictionary = race.state.racers[me]
	var kit: Dictionary = race.cars[me]

	hud.draw_rect(Rect2(24, 22, 210, 108), PANEL)
	var place: int = race.state.place(me)
	hud._text(Vector2(40, 84), race._ordinal(place), 58, GOLD if place == 1 else Color.WHITE)
	hud._text(Vector2(180, 84), "/ %d" % race.field.size(), 24, Color(0.75, 0.78, 0.8))
	hud._text(Vector2(40, 118), "LAP  %d / %d" % [race.state.lap_of(me), race.state.laps], 24, Color.WHITE)

	var right := size.x - 24.0
	hud.draw_rect(Rect2(right - 230, 22, 230, 108), PANEL)
	var total: float = r.finish if r.finish >= 0.0 else maxf(0.0, race.clock)
	var lap_time: float = r.last if r.finish >= 0.0 else maxf(0.0, race.clock - r.lapped_at)
	hud._text(Vector2(right - 14, 62), State.time_text(total), 34, Color.WHITE, 2)
	hud._text(Vector2(right - 14, 92), "LAP   %s" % State.time_text(lap_time), 20, Color(0.8, 0.85, 0.9), 2)
	hud._text(Vector2(right - 14, 118), "BEST  %s" % State.time_text(r.best), 20, GOLD, 2)
	_map(hud, race, Rect2(right - 230, 140, 230, 180))

	var v = race.my_car()
	if v != null:
		var speed := int(v.velocity.length() * 3.6)
		hud.draw_rect(Rect2(right - 230, size.y - 130, 230, 108), PANEL)
		hud._text(Vector2(right - 82, size.y - 52), str(speed), 62, Color.WHITE, 2)
		hud._text(Vector2(right - 14, size.y - 52), "KM/H", 18, Color(0.7, 0.75, 0.8), 2)
		_bar(hud, Rect2(right - 214, size.y - 40, 200, 8), v.boost_meter / maxf(v.boost_max, 0.01), GOLD)

		hud.draw_rect(Rect2(24, size.y - 130, 260, 108), PANEL)
		var health: float = v.health / v.max_health if v.alive else 0.0
		hud._text(Vector2(40, size.y - 100), "%s HULL" % v.spec.name, 18, Color(0.8, 0.85, 0.9))
		_bar(hud, Rect2(40, size.y - 90, 228, 16), health, Color(0.25, 0.9, 0.4) if health > 0.35 else Color(1.0, 0.3, 0.2))
		hud._text(Vector2(40, size.y - 52), "CANNON  FIRE", 17, Color.WHITE)
		hud._text(Vector2(40, size.y - 30), "ROCKETS  %d   RIGHT CLICK" % kit.rockets, 17, Color(1.0, 0.45, 0.35) if kit.rockets > 0 else Color(0.55, 0.55, 0.55))
		hud._text(Vector2(40, size.y - 140), "%s  BACK ON THE ROAD" % game.riding._key("use"), 15, Color(0.7, 0.75, 0.8))
		if kit.shield > 0.0:
			hud._text(Vector2(268, size.y - 100), "SHIELD %d" % ceili(kit.shield), 18, Color(0.4, 0.75, 1.0), 2)
		if v.alive:
			_bend_warning(hud, race, r.s, v)
			_checkpoint(hud, race, r, v)

	var mid := size.x * 0.5
	if race.phase == "countdown":
		var n := ceili(-race.clock)
		hud._text(Vector2(mid, size.y * 0.36), str(n) if n <= 3 else "GET READY", 130 if n <= 3 else 54, Color(1.0, 0.35, 0.2) if n <= 3 else GOLD, 1)
		hud._text(Vector2(mid, size.y * 0.36 + 60), "%d %s  •  %s" % [race.state.laps, "LAP" if race.state.laps == 1 else "LAPS", "COMBAT RACE"], 24, Color.WHITE, 1)
	elif race.phase == "racing" and race.clock < 1.2:
		hud._text(Vector2(mid, size.y * 0.36), "GO!", 150, Color(0.35, 1.0, 0.4), 1)
	if kit.pending > 0.0:
		hud._text(Vector2(mid, size.y * 0.5), "RECOVERING  %0.1f" % kit.pending, 40, GOLD, 1)
	elif race.wrong_for > 1.0 and int(race.clock * 4.0) % 2 == 0:
		hud._text(Vector2(mid, size.y * 0.3), "WRONG WAY", 72, Color(1.0, 0.2, 0.15), 1)
	if race.notice_left > 0.0:
		hud._text(Vector2(mid, size.y * 0.22), race.notice, 46, GOLD, 1)

static func _bar(hud, rect: Rect2, amount: float, colour: Color) -> void:
	hud.draw_rect(rect, Color(0, 0, 0, 0.55))
	hud.draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(amount, 0.0, 1.0), rect.size.y)), colour)

# The sharp bend coming up, and how far off it is.
static func _bend_warning(hud, race, s: float, v) -> void:
	var track = race.track
	var far := 30.0
	while far < 170.0:
		var radius: float = track.bend(s + far)
		if absf(radius) < 48.0:
			if v.velocity.length() < 14.0:
				return
			var turn := signf(radius)
			var at := Vector2(hud.size.x * 0.5, 150)
			var colour := Color(1.0, 0.3, 0.2) if far < 80.0 else GOLD
			for i in 3:
				var x := (i - 1) * 34.0 * turn
				hud.draw_polyline(PackedVector2Array([at + Vector2(x - 12 * turn, -20), at + Vector2(x + 10 * turn, 0), at + Vector2(x - 12 * turn, 20)]), colour, 9.0)
			hud._text(at + Vector2(0, 52), "%d M" % (int(far / 10.0) * 10), 20, Color.WHITE, 1)
			return
		far += 8.0

# The way to the next checkpoint: an arrow from where the car is pointing, and the distance by road.
static func _checkpoint(hud, race, r: Dictionary, v) -> void:
	if r.finish >= 0.0 or race.phase != "racing" or race.clock < 3.0:   # the controls hint has the spot till then
		return
	var s: float = race.state.gates[r.next]
	var to: Vector3 = v.global_transform.affine_inverse() * race.track.at(s)
	var angle := atan2(to.x, -to.z)
	var at := Vector2(hud.size.x * 0.5, 56)
	var arrow := PackedVector2Array([Vector2(0, -22), Vector2(15, 14), Vector2(0, 5), Vector2(-15, 14)])
	for i in arrow.size():
		arrow[i] = at + arrow[i].rotated(angle)
	hud.draw_colored_polygon(arrow, GOLD)
	var away := fposmod(s - float(r.s), race.track.length)
	hud._text(at + Vector2(0, 42), "CHECKPOINT  %d M" % (int(away / 5.0) * 5), 18, Color.WHITE, 1)

static func _map(hud, race, rect: Rect2) -> void:
	hud.draw_rect(rect, PANEL)
	var track = race.track
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for p in track.points:
		low = low.min(Vector2(p.x, p.z))
		high = high.max(Vector2(p.x, p.z))
	var scale: float = minf((rect.size.x - 20.0) / (high.x - low.x), (rect.size.y - 20.0) / (high.y - low.y))
	var origin: Vector2 = rect.get_center() - (low + high) * 0.5 * scale
	var line := PackedVector2Array()
	for i in range(0, track.points.size(), 4):
		var p: Vector3 = track.points[i]
		line.append(origin + Vector2(p.x, p.z) * scale)
	line.append(line[0])
	hud.draw_polyline(line, Color(0.85, 0.88, 0.9, 0.8), 3.0)
	var start: Vector3 = track.at(0.0)
	hud.draw_rect(Rect2(origin + Vector2(start.x, start.z) * scale - Vector2(3, 7), Vector2(6, 14)), Color.WHITE)
	var me: int = race.game.mp.me()
	if race.state.racers.has(me) and race.state.racers[me].finish < 0.0:
		var next: Vector3 = track.at(race.state.gates[race.state.racers[me].next])
		hud.draw_arc(origin + Vector2(next.x, next.z) * scale, 7.0, 0.0, TAU, 16, Color(0.25, 0.85, 1.0), 2.5)
	for entry in race.field:
		var v = race.car(int(entry[0]))
		if v == null:
			continue
		var mine: bool = int(entry[0]) == me
		hud.draw_circle(origin + Vector2(v.global_position.x, v.global_position.z) * scale, 5.5 if mine else 3.5, GOLD if mine else Color(1.0, 0.35, 0.3))
