extends RefCounted
# The outbreak's part of the in-match display, drawn on the shared HUD with its letters and colours: the
# wave as a bar that empties, the breath between waves, the errand, the team, and how you die.
const BONE := Color(0.9, 0.93, 0.88)
const BLOOD := Color(0.92, 0.07, 0.1)
const RUST := Color(0.66, 0.2, 0.12)
const ACID := Color(0.72, 1.0, 0.25)

static func draw(hud, z) -> void:
	if z.chart != null and z.chart.open: return
	var middle: float = hud.size.x * 0.5
	var me: int = hud.game.mp.me()
	var half := 170.0
	var bayou: bool = hud.game.arena_choice in [MapCatalog.Z_HOG, MapCatalog.METRO]
	if bayou and not z.down:
		hud._draw_charge(z.charger)
	match z.phase:
		"explore":
			var here: Vector3 = hud.game.player.global_position
			var district: String = preload("res://metro/plan.gd").district(here) if hud.game.arena_choice == MapCatalog.METRO else preload("res://vault/hog_county.gd").district(here)
			hud._text(Vector2(middle, 34), district, 18, BONE, 1)
		"opening":
			hud._text(Vector2(middle, 36), "THE BELL CALLS THEM TO FEED" if bayou else "THEY ARE COMING", 22, BLOOD, 1)
		"prep":
			hud._text(Vector2(middle, 34), "WAVE %d SURVIVED" % z.wave, 18, BONE, 1)
			_bar(hud, middle, 44, half, clampf(z.phase_left / z.prep, 0.0, 1.0), Color(BONE, 0.85))
			var line := "NEXT IN %d    —    RESUPPLY, ENTER WHEN READY" % ceili(maxf(0.0, z.phase_left))
			if hud.game.mp.connected():
				var said: Vector2i = z.Rally.tally(hud.game, z.readied)
				line += "    %d/%d" % [said.x, said.y]
			hud._text(Vector2(middle, 70), line, 13, Color(BONE, 0.8), 1)
		_:
			var title := "WAVE %d" % z.wave
			if z.stampede(): title += "    —    STAMPEDE"
			elif z.mood != "": title += "    —    " + str(z.Kinds.MOODS[z.mood].call)
			hud._text(Vector2(middle, 34), title, 20, BLOOD if z.mood != "" or z.hunting or z.stampede() else (hud.IVORY if bayou else ACID), 1)
			_bar(hud, middle, 44, half, float(z.wave_left()) / maxf(1.0, z.wave_total), BLOOD)
			hud._text(Vector2(middle, 70), "THE LAST %d ARE COMING FOR YOU" % z.wave_left() if z.hunting else "%d LEFT" % z.wave_left(), 13, Color(BONE, 0.85), 1)
	# Lives as marks, then what you have done.
	var lives: int = maxi(0, z.lives_left)
	for i in mini(lives, 12):
		hud._slant(middle - half + i * 11.0, 80, 6, 11, Color(BLOOD, 0.95))
	hud._text(Vector2(middle + half, 90), "%d KILLS    %d" % [int(z.kills.get(me, 0)), int(z.score.get(me, 0))], 13, Color(BONE, 0.8), 2)
	_task(hud, z, middle)
	_team(hud, z)
	if z.down: _down(hud, z, middle)
	elif z.helping != 0:
		hud._text(Vector2(middle, hud.size.y * 0.62), "HELPING %s UP" % str(hud.game.mp.name_of(z.helping)).to_upper(), 18, ACID, 1)

static func _bar(hud, middle: float, y: float, half: float, full: float, tone: Color) -> void:
	hud.draw_rect(Rect2(middle - half, y, half * 2.0, 7), Color(0.02, 0.012, 0.016, 0.8))
	hud.draw_rect(Rect2(middle - half * full, y + 1.5, half * 2.0 * full, 4), tone)
	# Eaten away at the ends rather than cut square.
	for k in 5:
		var bite: float = fposmod(sin(k * 91.7) * 437.5, 1.0) * 6.0
		hud.draw_rect(Rect2(middle - half * full, y + 1.5 + k * 0.8, bite, 0.8), Color(0.02, 0.012, 0.016, 0.95))
		hud.draw_rect(Rect2(middle + half * full - bite, y + 1.5 + k * 0.8, bite, 0.8), Color(0.02, 0.012, 0.016, 0.95))

static func _task(hud, z, middle: float) -> void:
	var task = z.task
	if task == null or task.state != 1: return
	var spec: Dictionary = task.KINDS[task.kind]
	var to: Vector3 = task.at - hud.game.player.global_position
	var gap := Vector2(to.x, to.z).length()
	var inside: bool = gap < float(spec.reach) and absf(to.y) < 3.0
	var line := "%s    %d M" % [spec.title, roundi(gap)]
	if inside: line = str(spec.do)
	if spec.has("limit"): line += "    %d" % ceili(task.left)
	hud._text(Vector2(middle, 116), line, 14, Color(spec.color, 0.95), 1)
	if task.progress > 0.0:
		hud.draw_rect(Rect2(middle - 80, 122, 160, 4), Color(0, 0, 0, 0.7))
		hud.draw_rect(Rect2(middle - 80, 122, 160 * task.progress, 4), spec.color)
	# Where it is, over the world.
	var cam: Camera3D = hud.game.camera
	var at: Vector3 = task.at + Vector3.UP * 2.4
	if not inside and not cam.is_position_behind(at):
		var p := cam.unproject_position(at)
		p = p.clamp(Vector2(30, 140), hud.size - Vector2(30, 120))
		hud.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7), p + Vector2(-7, 0)]), Color(spec.color, 0.85))
		hud._text(p + Vector2(0, 22), "%d M" % roundi(gap), 11, Color(spec.color, 0.85), 1)

static func _team(hud, z) -> void:
	var mp = hud.game.mp
	if not mp.connected(): return
	var y := 238.0
	for id in mp.fighters():
		if id == mp.me() or not mp.peers.has(id) or mp.peers[id].bot: continue
		var body = mp.body_of(id)
		if body == null: continue
		var down: bool = mp.peers[id].get("down", false)
		var gap: float = body.global_position.distance_to(hud.game.player.global_position)
		hud._text(Vector2(18, y), mp.name_of(id), 13, BLOOD if down else mp.color_of(id))
		hud._text(Vector2(186, y), "DOWN  %d M" % roundi(gap) if down else "%d M" % roundi(gap), 12, BLOOD if down else Color(BONE, 0.6), 2)
		var cam: Camera3D = hud.game.camera
		if down and not cam.is_position_behind(body.global_position):
			var p := cam.unproject_position(body.global_position + Vector3.UP * 1.2).clamp(Vector2(30, 140), hud.size - Vector2(30, 120))
			hud.draw_arc(p, 12.0 + 3.0 * absf(sin(z.elapsed * 4.0)), 0, TAU, 24, BLOOD, 2.5)
			hud._text(p + Vector2(0, 32), "HELP %s UP" % str(mp.name_of(id)).to_upper(), 12, BONE, 1)
		y += 20.0

static func _down(hud, z, middle: float) -> void:
	hud.draw_rect(Rect2(Vector2.ZERO, hud.size), Color(0.3, 0.0, 0.01, 0.34))
	hud._text(Vector2(middle, hud.size.y * 0.40), "YOU ARE DOWN", 38, BLOOD, 1)
	if z.raise > 0.0:
		hud._text(Vector2(middle, hud.size.y * 0.40 + 36), "SOMEONE HAS YOU", 16, ACID, 1)
		_bar(hud, middle, hud.size.y * 0.40 + 50, 120.0, clampf(z.raise / z.RAISE, 0.0, 1.0), ACID)
	else: hud._text(Vector2(middle, hud.size.y * 0.40 + 40), "BLEEDING OUT    %d" % ceili(z.down_left), 18, BONE, 1)
