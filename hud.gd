extends Control
# The in-match display, kept lean: health and sprint, the gun in your hands,
# the score and who killed whom. Angular slabs with neon edges; plain 2D drawing.

const BONE := Color(0.9, 0.93, 0.88)
const INK := Color(0.016, 0.012, 0.022, 0.72)
const HEALTH := Color(0.22, 1.0, 0.4)
const HURT := Color(1.0, 0.76, 0.1)
const BLOOD := Color(1.0, 0.1, 0.16)
const ACID := Color(0.72, 1.0, 0.25)
const ENERGY := Color(0.88, 1.0, 0.36)   # game.gd tints pickup labels with these two
const MAYHEM := Color(1.0, 0.15, 0.55)
# Rifle, launcher, flak, sniper, laser.
const GUN_COLORS := [Color(0.72, 1.0, 0.25), Color(1.0, 0.24, 0.42), Color(1.0, 0.86, 0.3), Color(0.76, 0.36, 1.0), Color(1.0, 0.6, 0.1), Color(0.55, 0.95, 1.0), Color(1.0, 0.6, 0.15), Color(0.72, 0.35, 1.0), Color(0.45, 0.95, 0.3), Color(0.6, 1.0, 0.2),
	Color(1.0, 0.32, 0.18), Color(1.0, 0.85, 0.15), Color(0.95, 0.92, 0.85), Color(0.35, 0.55, 1.0), Color(0.95, 0.55, 0.2), Color(0.75, 1.0, 0.55),
	Color(0.9, 0.62, 0.3), Color(1.0, 0.5, 0.1), Color(0.7, 1.0, 1.0), Color(0.5, 1.0, 0.75), Color(0.6, 0.85, 1.0), Color(1.0, 0.16, 0.45)]
const NAME_FLASH := 1.6
const IVORY := Color("ffe1bb")
const RUST := Color("e85739")

var game
var kills: Array[Dictionary] = []
var shown_health := 100.0
var lagging_health := 100.0
var clock := 0.0
const HOOK := Color(0.23, 0.93, 1.0)
const HIT_TIME := 0.95
var bearings: Array[Dictionary] = []
var shock := 0.0
const HIT_PULSE := 0.21
const KILL_PULSE := 0.36
var pulse_left := 0.0
var lethal := false
var headshot := false
var hit_sound_wait := 0.0
var held := -1
var flash := 0.0
var announce_text := ""
var announce_left := 0.0
var announce_big := false
var digits: FontVariation   # slanted and heavy, for the big numbers
var words: FontVariation

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	digits = FontVariation.new()
	digits.base_font = ThemeDB.fallback_font
	digits.variation_embolden = 1.2
	digits.variation_transform = Transform2D(Vector2(1.0, 0.22), Vector2(0.0, 1.0), Vector2.ZERO)
	words = FontVariation.new()
	words.base_font = ThemeDB.fallback_font
	words.variation_embolden = 0.8
	words.spacing_glyph = 2
	words.variation_transform = digits.variation_transform

func add_kill(killer: String, killer_color: Color, victim: String, victim_color: Color, head: bool = false) -> void:
	kills.push_front({"killer": killer, "kc": killer_color, "victim": victim, "vc": victim_color, "left": 5.0, "head": head})
	if kills.size() > 4:
		kills.resize(4)

# The announcer's call, centre stage. Big ones get the heavy lettering.
func announce(text: String, big: bool = false) -> void:
	announce_text = text
	announce_big = big
	announce_left = 2.4 if big else 1.6

func reset_round() -> void:
	clear_damage()
	kills.clear()
	announce_text = ""
	announce_left = 0.0
	shown_health = 100.0
	lagging_health = shown_health
	held = -1

# One pulse per impact, even when a salvo lands together. A scoring call can
# arrive before the final pellet callback or later over the network.
func confirm_hit() -> bool:
	if lethal and pulse_left > KILL_PULSE - 0.14:
		return false
	lethal = false
	pulse_left = HIT_PULSE
	if hit_sound_wait > 0.0:
		return false
	hit_sound_wait = 0.055
	return true

func confirm_kill(head: bool) -> void:
	lethal = true
	headshot = head
	pulse_left = KILL_PULSE

func _process(delta: float) -> void:
	clock += delta
	var was_visible := visible
	visible = game.game_state == "playing" or game.game_state == "paused"
	_show_alight()
	if game.crosshair:
		game.crosshair.visible = game.game_state == "playing" and not game.scoped and not game.race.active and not game.driving
	if not visible:
		held = -1
		return
	var gun: int = game.target_weapon if game.switch_state != 0 else game.selected_weapon
	if gun != held or not was_visible:
		held = gun
		flash = NAME_FLASH
	if game.game_state == "playing":
		pulse_left = maxf(0.0, pulse_left - delta)
		hit_sound_wait = maxf(0.0, hit_sound_wait - delta)
		shock = maxf(0.0, shock - delta * 2.6)
		for i in range(bearings.size() - 1, -1, -1):
			bearings[i].left -= delta
			if bearings[i].left <= 0.0:
				bearings.remove_at(i)
	flash = maxf(0.0, flash - delta)
	shown_health = move_toward(shown_health, float(game.health), delta * 220.0)
	# The pale trail shows what you just lost.
	lagging_health = maxf(shown_health, move_toward(lagging_health, shown_health, delta * 45.0))
	for entry in kills:
		entry.left -= delta
	while not kills.is_empty() and kills.back().left <= 0.0:
		kills.pop_back()
	if announce_left > 0.0:
		announce_left -= delta
	queue_redraw()

# ---------------------------------------------------------------- pieces

func _width(text: String, font: Font, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

# align: 0 starts at the point, 1 is centred on it, 2 ends at it.
func _text(at: Vector2, text: String, font_size: int, color: Color, align: int = 0, font: Font = null) -> void:
	if font == null:
		font = words
	var from := at - Vector2(_width(text, font, font_size) * 0.5 * align, 0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, color.a * 0.85))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

# A parallelogram leaning with the letters.
func _slant(x: float, y: float, width: float, height: float, color: Color) -> void:
	var lean := height * 0.35
	draw_colored_polygon(PackedVector2Array([Vector2(x + lean, y), Vector2(x + width + lean, y), Vector2(x + width, y + height), Vector2(x, y + height)]), color)

# A dark plate with two corners cut off and a neon edge along the bottom.
func _slab(area: Rect2, edge: Color, cut: float = 12.0) -> void:
	var a := area.position
	var b := area.end
	draw_colored_polygon(PackedVector2Array([a + Vector2(cut, 0), Vector2(b.x, a.y), Vector2(b.x, b.y - cut), b - Vector2(cut, 0), Vector2(a.x, b.y), Vector2(a.x, a.y + cut)]), INK)
	var line := PackedVector2Array([Vector2(a.x, a.y + cut + 10), Vector2(a.x, b.y), Vector2(b.x - cut, b.y), Vector2(b.x, b.y - cut)])
	draw_polyline(line, Color(edge, edge.a * 0.22), 6.0)
	draw_polyline(line, edge, 2.0)
	draw_polyline(PackedVector2Array([Vector2(a.x, a.y + cut), a + Vector2(cut, 0), a + Vector2(cut + 22, 0)]), edge, 2.0)

func _infinity(middle: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(41):
		var t := TAU * i / 40.0
		var k := 1.0 + sin(t) * sin(t)
		points.append(middle + Vector2(cos(t), sin(t) * cos(t) * 1.25) * (radius / k))
	draw_polyline(points, Color(0, 0, 0, 0.85), 10.0, true)
	draw_polyline(points, color, 5.0, true)

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	_draw_hud()
	if scoreboard_held():
		_draw_scoreboard()

# Held, not toggled: the + key (with or without Shift) or the number pad's.
func scoreboard_held() -> bool:
	return game.game_state == "playing" and (Input.is_physical_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_PLUS) or Input.is_key_pressed(KEY_KP_ADD))

# Everyone in the match, best first: most kills, then fewest deaths.
func score_rows() -> Array:
	var mp = game.mp
	var rows: Array = []
	for id in mp.fighters():
		rows.append({"id": id, "name": mp.name_of(id), "kills": int(mp.scores.get(id, 0)), "deaths": int(mp.fallen.get(id, 0)),
			"team": mp.team_of(id), "color": mp.color_of(id), "me": id == mp.me()})
	rows.sort_custom(func(a, b) -> bool:
		if a.kills != b.kills:
			return a.kills > b.kills
		return a.deaths < b.deaths if a.deaths != b.deaths else a.id < b.id)
	return rows

func _draw_scoreboard() -> void:
	var mp = game.mp
	var rows := score_rows()
	var row_height := minf(34.0, (size.y - 190.0) / maxf(1.0, rows.size()))
	var width := minf(620.0, size.x - 40.0)
	var height := 104.0 + rows.size() * row_height
	var at := Vector2((size.x - width) * 0.5, maxf(60.0, (size.y - height) * 0.5))
	draw_rect(Rect2(at, Vector2(width, height)), Color(0.02, 0.01, 0.03, 0.9))
	draw_rect(Rect2(at, Vector2(width, 3)), ACID)
	_text(at + Vector2(width * 0.5, 36), "SCOREBOARD", 26, BONE, 1)
	if mp.teams_mode:
		for team in 2:
			_text(at + Vector2(24.0 if team == 0 else width - 24.0, 36), "%s  %d" % [mp.TEAM_NAMES[team], mp.team_scores[team]], 17, mp.TEAM_COLORS[team], 0 if team == 0 else 2)
	var kills_x := width - 150.0
	var deaths_x := width - 56.0
	_text(at + Vector2(62, 72), "NAME", 14, Color(BONE, 0.6))
	_text(at + Vector2(kills_x, 72), "KILLS", 14, Color(BONE, 0.6), 1)
	_text(at + Vector2(deaths_x, 72), "DEATHS", 14, Color(BONE, 0.6), 1)
	var font_size := int(clampf(row_height * 0.6, 12.0, 20.0))
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := 84.0 + i * row_height
		if row.me:
			draw_rect(Rect2(at + Vector2(10, y), Vector2(width - 20, row_height - 2)), Color(ACID, 0.18))
		var line := y + row_height * 0.5 + font_size * 0.36
		_text(at + Vector2(24, line), str(i + 1), font_size, Color(BONE, 0.6))
		_text(at + Vector2(62, line), str(row.name), font_size, row.color)
		_text(at + Vector2(kills_x, line), str(row.kills), font_size, BONE, 1)
		_text(at + Vector2(deaths_x, line), str(row.deaths), font_size, Color(BONE, 0.75), 1)

func _draw_hud() -> void:
	if game.race.active:
		RaceHud.draw(self, game.race)
		return
	_draw_damage()
	_draw_danger()
	_draw_toxic()
	if game.scoped:
		_draw_sight()
	elif game.game_state == "playing" and game.grapple_unlocked and not game.riding.riding() and not game.driving and not game.laid_low():
		_draw_hook()
	if pulse_left > 0.0 and game.game_state == "playing" and not game.driving and not game.laid_low():
		_draw_hit()
	_draw_vitals()
	_draw_vehicle()
	if not game.driving:
		_draw_weapon()
	_draw_ping()
	_draw_invasion()
	# Down the sight, only what keeps you alive stays up.
	if game.scoped:
		return
	if not game.invasion.active:
		_draw_score()
	var feed_top := 30.0
	if game.arena_choice >= game.SKY:
		_draw_platform()
		feed_top = 62.0
	_draw_kills(feed_top)
	_draw_announce()
	if game.fury_time > 0.0:
		_text(Vector2(size.x * 0.5, size.y * 0.5 + 78), "FURY  %.0f" % ceilf(game.fury_time), 20, MAYHEM, 1)
	if game.leap_time > 0.0:
		_text(Vector2(size.x * 0.5, size.y * 0.5 + 102), "LEAP  %.0f" % ceilf(game.leap_time), 20, ENERGY, 1)
	if game.mayhem_time > 0.0:
		_text(Vector2(size.x * 0.5, size.y * 0.5 + 52), "MAYHEM  %.0f" % ceilf(game.mayhem_time), 22, MAYHEM.lightened(0.2 * sin(clock * 12.0)), 1)

# The announcer's call: a big gold word over the middle of the picture, with a
# punch-in on arrival.
func _draw_announce() -> void:
	if announce_left <= 0.0 or announce_text.is_empty():
		return
	var alpha := clampf(announce_left, 0.0, 1.0)
	var age := (2.4 if announce_big else 1.6) - announce_left
	var punch := 1.0 + 0.5 * exp(-age * 9.0)
	var font_size := int((44 if announce_big else 28) * punch)
	var at := Vector2(size.x * 0.5, size.y * 0.24)
	draw_string_outline(words, at - Vector2(_width(announce_text, words, font_size) * 0.5, 0), announce_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(0, 0, 0, alpha * 0.85))
	var ink := Color(1.0, 0.85, 0.25)
	if game.invasion.active and game.invasion.hogs():
		ink = IVORY
		var start := at - Vector2(_width(announce_text, words, font_size) * 0.5, 0)
		draw_string(words, start + Vector2(-2, 3), announce_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.55, 0.02, 0.01, alpha))
	draw_string(words, at - Vector2(_width(announce_text, words, font_size) * 0.5, 0), announce_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(ink, alpha))

# Keep a short history of distinct directions. A burst from one side refreshes
# that mark, while crossfire still reads as separate attacks.
func took_damage(amount: int, offset: Vector3) -> void:
	var power := clampf(amount / 40.0, 0.0, 1.0)
	shock = maxf(shock, 0.6 + 0.4 * power)
	var dir := Vector2(offset.x, offset.z)
	if dir.length_squared() < 0.01:
		return
	dir = dir.normalized()
	for i in bearings.size():
		if bearings[i].dir.dot(dir) > 0.94:
			bearings.remove_at(i)
			break
	bearings.push_front({"dir": dir, "left": HIT_TIME, "power": power})
	if bearings.size() > 5:
		bearings.pop_back()

func clear_damage() -> void:
	bearings.clear()
	shock = 0.0
	pulse_left = 0.0
	hit_sound_wait = 0.0

func _draw_damage() -> void:
	if shock > 0.0:
		# Four gradients share their corner seams and leave the centre clear.
		var corners := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
		var red := Color(0.9, 0.025, 0.06, shock * 0.56)
		var fade := Color(red, 0)
		var colors := PackedColorArray([red, red, fade, fade])
		for i in 4:
			var a := corners[i]
			var b := corners[(i + 1) % 4]
			draw_polygon(PackedVector2Array([a, b, b.lerp(size * 0.5, 0.36), a.lerp(size * 0.5, 0.36)]), colors)
	if bearings.is_empty() or game.laid_low():
		return
	var right: Vector3 = game.camera.global_basis.x
	var yaw := Vector2(right.x, right.z).angle()
	var center := size * 0.5
	for hit in bearings:
		var angle: float = hit.dir.angle() - yaw
		var dir := Vector2.from_angle(angle)
		var side := dir.orthogonal()
		var fade := smoothstep(0.0, 0.55, hit.left)
		var radius := size.y * 0.17 + 12.0 * exp(-18.0 * (HIT_TIME - hit.left))
		var sweep: float = 0.19 + hit.power * 0.14
		var tip := center + dir * radius
		draw_arc(center, radius, angle - sweep, angle + sweep, 24, Color(INK, fade * 0.85), 9.0, true)
		draw_arc(center, radius, angle - sweep, angle + sweep, 24, Color(BLOOD, fade), 5.0, true)
		draw_colored_polygon(PackedVector2Array([tip + side * 10, tip + dir * 12, tip - side * 10]), Color(BLOOD, fade))
		draw_line(tip - side * 7, tip + side * 7, Color(1, 0.85, 0.65, fade), 2.0, true)

func _draw_hit() -> void:
	var center := size * 0.5
	var age := (KILL_PULSE if lethal else HIT_PULSE) - pulse_left
	var inner := 10.0 + 7.0 * pow(maxf(0.0, 1.0 - age / 0.09), 2.0)
	var fade := smoothstep(0.0, 0.13, pulse_left)
	var tint := Color.WHITE
	if lethal:
		tint = HURT if headshot else Color(1.0, 0.22, 0.29)
	for i in 4:
		var axis := Vector2.from_angle(PI * (0.25 + i * 0.5))
		var a := center + axis * inner
		var b := a + axis * (15.0 if lethal else 9.0)
		draw_line(a, b, Color(INK, 0.95 * fade), 6.0, true)
		draw_line(a, b, Color(tint, fade), 3.5 if lethal else 2.5, true)
		if lethal:
			draw_line(a, a + axis * 4.0, Color(Color.WHITE, fade), 2.5, true)
			if headshot:
				draw_circle(b + axis * 5.0, 3.0, Color(INK, fade))
				draw_circle(b + axis * 5.0, 2.0, Color(tint, fade))

func _draw_hook() -> void:
	var center := size * 0.5
	if game.grapple_cooldown_left > 0.0:
		var start := 0.25 * PI
		var progress: float = 1.0 - game.grapple_cooldown_left / game.hook_recovery
		draw_arc(center, 21, start, PI - start, 20, INK, 5.0, true)
		draw_arc(center, 21, start, start + PI * 0.5 * progress, 20, HOOK, 2.5, true)
		return
	if not game.hook_ready and not game.grapple_attached:
		return
	# Side brackets stay out of the diagonal hit ticks. Close in when latched.
	var locked: bool = game.grapple_attached
	for angle in [0.0, PI]:
		var radius := 18.0 if locked else 22.0
		var span := 0.58 if locked else 0.32
		draw_arc(center, radius, angle - span, angle + span, 12, INK, 4.5, true)
		draw_arc(center, radius, angle - span, angle + span, 12, HOOK, 2.0, true)
	if locked:
		var distance: float = game.player.global_position.distance_to(game.grapple_anchor)
		_text(center + Vector2(0, -30), "%d m" % roundi(distance), 14, HOOK, 1)

func _draw_danger() -> void:
	if game.health > 35:
		return
	var strength: float = (1.0 - game.health / 35.0) * (0.65 + 0.35 * sin(clock * 6.0))
	for i in range(10):
		draw_rect(Rect2(Vector2.ONE * i * 7.0, size - Vector2.ONE * i * 14.0), Color(BLOOD, strength * 0.34 * (1.0 - i / 10.0)), false, 7.0)

# In the poisoned water: the edges of the picture go sick and it says so.
func _draw_toxic() -> void:
	if Time.get_ticks_msec() > game.toxic_until:
		return
	var beat := 0.7 + 0.3 * sin(clock * 9.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.25, 0.34, 0.02, 0.14))
	for i in range(12):
		draw_rect(Rect2(Vector2.ONE * i * 8.0, size - Vector2.ONE * i * 16.0), Color(0.48, 0.62, 0.05, beat * 0.45 * (1.0 - i / 12.0)), false, 8.0)
	var at := Vector2(size.x * 0.5, size.y * 0.68)
	draw_circle(at + Vector2(-112, -7), 7.0, Color(0.7, 0.85, 0.15, beat))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-118.5, -9), at + Vector2(-112, -22), at + Vector2(-105.5, -9)]), Color(0.7, 0.85, 0.15, beat))
	_text(at + Vector2(10, 0), "TOXIC WATER", 26, Color(0.78, 0.9, 0.2), 1, words)

# Extra marks over game.gd's scope: range ticks, a centre dot and four brackets.
func _draw_sight() -> void:
	var middle := size * 0.5
	var radius := size.y * 0.42
	var neon: Color = GUN_COLORS[3]
	for i in range(1, 6):
		var out := 22.0 + i * (radius - 22.0) / 7.0
		var half := 7.0 if i % 2 == 0 else 4.0
		for side in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
			var across := Vector2(side.y, side.x) * half
			draw_line(middle + side * out - across, middle + side * out + across, Color(neon, 0.85), 2.0)
	for quarter in range(4):
		var from := PI * 0.25 + quarter * PI * 0.5 - 0.2
		draw_arc(middle, radius + 12.0, from, from + 0.4, 12, Color(neon, 0.7), 3.0)
	draw_circle(middle, 2.5, Color(1.0, 0.2, 0.35))

func _draw_vitals() -> void:
	var at := Vector2(22, size.y - 92)
	var hp: int = maxi(0, game.health)
	var color := HEALTH
	if hp <= 25:
		color = BLOOD.lightened(0.15 + 0.2 * sin(clock * 8.0))
	elif hp <= 50:
		color = HURT
	_slab(Rect2(at, Vector2(250, 70)), color)
	# A cross, so the number needs no word under it.
	draw_rect(Rect2(at + Vector2(14, 26), Vector2(18, 6)), color)
	draw_rect(Rect2(at + Vector2(20, 20), Vector2(6, 18)), color)
	_text(at + Vector2(126, 49), str(hp), 52, color, 2, digits)
	# Health in ten cells.
	for i in range(10):
		var x := at.x + 134 + i * 10.5
		_slant(x, at.y + 16, 7, 24, Color(color, 0.14))
		var fill := clampf(shown_health / 10.0 - i, 0.0, 1.0)
		if fill > 0.05:
			_slant(x, at.y + 16, 7 * fill, 24, color)
		elif lagging_health / 10.0 - i > 0.0:
			_slant(x, at.y + 16, 7, 24, Color(1, 0.9, 0.85, 0.5))
	if game.gliding:
		var budget := float(game.arena_info.get("glide_seconds", INF))
		var left := 1.0 if is_inf(budget) else clampf(1.0 - game.glide_used / budget, 0.0, 1.0)
		var wing := HURT if left < 0.25 else HOOK
		_slant(at.x + 4, at.y - 49, 229, 24, INK)
		_text(at + Vector2(17, -32), "GLIDE", 13, wing)
		for i in 8:
			var bar := at.x + 85 + i * 18
			_slant(bar, at.y - 42, 14, 10, Color(wing, 0.2))
			var fill := clampf(left * 8.0 - i, 0.0, 1.0)
			if fill > 0.0:
				_slant(bar, at.y - 42, 14 * fill, 10, wing)
	# Sprint energy: one thin line.
	var energy := ENERGY
	var label := ""
	if game.boost_time > 0.0:
		energy = ENERGY.lerp(Color.WHITE, 0.4 + 0.4 * sin(clock * 10.0))
		label = "UNLIMITED %.0f" % ceilf(game.boost_time)
	elif game.exhausted:
		energy = Color(0.55, 0.45, 0.62)
		label = "WINDED"
	draw_rect(Rect2(at + Vector2(14, 58), Vector2(222, 4)), Color(energy, 0.16))
	draw_rect(Rect2(at + Vector2(14, 58), Vector2(222 * clampf(game.energy / 100.0, 0.0, 1.0), 4)), energy)
	if not label.is_empty():
		_text(at + Vector2(24, -7), label, 13, energy)

# In a vehicle: its name, your seat, its health and the boost left. On foot beside one: how to get in.
func _draw_vehicle() -> void:
	if game.driving:
		var speed := absf(game.driving.speed())
		var can_exit: bool = speed <= game.CITY_EXIT_SPEED
		var tint := ACID if can_exit else HURT
		var action := "[%s]  EXIT" % game.settings.key_name("use") if can_exit else "SLOW TO EXIT"
		var corner := size - Vector2(290, 92)
		_slab(Rect2(corner, Vector2(268, 70)), tint)
		_text(corner + Vector2(84, 51), str(roundi(speed * 3.6)), 40, BONE, 2, digits)
		_text(corner + Vector2(95, 28), "KM/H", 13, Color(BONE, 0.8))
		_text(corner + Vector2(95, 51), action, 14, tint)
		return
	if game.sky_world and game.sky_world.vehicles:
		var prompt: String = game.sky_world.vehicles.hint
		if not prompt.is_empty():
			var width := _width(prompt, words, 16) + 40
			var center := Vector2(size.x * 0.5, size.y - 64)
			_slab(Rect2(center - Vector2(width / 2, 18), Vector2(width, 36)), ACID, 8)
			_text(center + Vector2(0, 6), prompt, 16, BONE, 1)
		return
	var riding = game.riding
	if riding == null:
		return
	if not riding.riding():
		if not riding.hint.is_empty():
			_text(Vector2(size.x * 0.5, size.y * 0.5 + 64), riding.hint, 18, BONE, 1)
		return
	var ride = riding.ride
	var at := Vector2(22, size.y - 150)
	var share: float = clampf(ride.health / maxf(1.0, ride.max_health), 0.0, 1.0)
	var color := HEALTH if share > 0.5 else (HURT if share > 0.25 else BLOOD.lightened(0.15 + 0.2 * sin(clock * 8.0)))
	_slab(Rect2(at, Vector2(250, 50)), color, 9.0)
	_text(at + Vector2(14, 20), riding.vehicle_name() + "  •  " + riding.seat_name(), 13, Color(BONE, 0.85))
	draw_rect(Rect2(at + Vector2(14, 28), Vector2(222, 7)), Color(color, 0.16))
	draw_rect(Rect2(at + Vector2(14, 28), Vector2(222 * share, 7)), color)
	var boost = ride.get("boost")
	var boost_max = ride.get("boost_max")
	if boost != null and boost_max != null and float(boost_max) > 0.0:
		draw_rect(Rect2(at + Vector2(14, 40), Vector2(222, 3)), Color(ENERGY, 0.16))
		draw_rect(Rect2(at + Vector2(14, 40), Vector2(222 * clampf(float(boost) / float(boost_max), 0.0, 1.0), 3)), ENERGY)
	if riding.seat == 0:
		var fly: float = clampf(float(ride.fly_meter) / float(ride.fly_max), 0.0, 1.0) if ride.fly_max > 0.0 else 0.0
		draw_rect(Rect2(at + Vector2(14, 45), Vector2(222, 3)), Color(BONE, 0.14))
		draw_rect(Rect2(at + Vector2(14, 45), Vector2(222 * fly, 3)), Color(BONE, 0.9))

# Only the gun in your hands; the others are specks.
func _draw_weapon() -> void:
	var gun := clampi(held, 0, GUN_COLORS.size() - 1)
	var color: Color = GUN_COLORS[gun]
	var at := Vector2(size.x - 22 - 168, size.y - 92)
	_slab(Rect2(at, Vector2(168, 70)), color)
	var rounds: int = game.ammo[gun]
	if rounds < 0:
		_infinity(at + Vector2(120, 32), 32.0, color)
	else:
		_text(at + Vector2(150, 50), str(rounds), 52, color if rounds > (20 if gun == 4 else 3) else BLOOD.lightened(0.2 + 0.2 * sin(clock * 9.0)), 2, digits)
	# One pip per gun you carry, in slot order.
	var x := at.x + 14
	var strip_width := 140.0
	if gun == 12:
		strip_width = 86.0   # leave room for the three flying blade indicators
	var step := minf(16.0, (strip_width - 12.0) / maxi(1, game.owned.count(true)))
	for i in range(game.owned.size()):
		if not game.owned[i]:
			continue
		var picked := i == gun
		_slant(x, at.y + 54, step * 0.62 + (12 if picked else 0), 5, GUN_COLORS[i] if picked else Color(GUN_COLORS[i], 0.4))
		x += step + (12 if picked else 0)
	_text(at + Vector2(14, 28), str(gun + 1), 16, Color(BONE, 0.55), 0, digits)
	if game.has_portal:
		_draw_portals(at + Vector2(-34, 22), gun == game.PORTAL_GUN)
	if flash > 0.0:
		var alpha := clampf(flash * 2.5, 0.0, 1.0)
		var slide := maxf(0.0, flash - (NAME_FLASH - 0.15)) * 160.0
		_text(Vector2(size.x - 26 + slide, at.y - 10), game.WEAPON_NAMES[gun], 22, Color(color, alpha), 2)
		var hint: String = game.ALT_HINTS[gun] if gun < game.ALT_HINTS.size() else ""
		if not hint.is_empty():
			var key := "RMB"
			if is_instance_valid(game.settings) and game.settings.bindings.has("alt_fire"):
				key = game.settings.key_name("alt_fire")
			_text(Vector2(size.x - 26, at.y - 32), "ALT %s: %s" % [key, hint], 14, Color(color, alpha), 2)
	if gun == 12 and is_instance_valid(game.extras):
		# Glaive: three slots — outbound (bright), returning (amber), free (dim).
		var states: Array = game.extras.glaive_slots()
		for s in 3:
			var st: String = states[s] if s < states.size() else "free"
			var c: Color = Color(0.95, 0.92, 0.85) if st == "out" else (Color(1.0, 0.6, 0.15) if st == "back" else Color(0.45, 0.45, 0.42, 0.55))
			var px: float = at.x + 108 + s * 18.0
			draw_circle(Vector2(px, at.y + 58), 5.0, Color(0, 0, 0, 0.7))
			draw_circle(Vector2(px, at.y + 58), 3.5, c)
	if gun == 4 and game.laser_charge > 0.01:
		draw_rect(Rect2(at + Vector2(14, -8), Vector2(120, 4)), Color(color, 0.25))
		draw_rect(Rect2(at + Vector2(14, -8), Vector2(120 * game.laser_charge, 4)), color)
	if gun == 21:
		# The cannon's heat: full is an overheat.
		var hot: Color = BLOOD.lightened(0.25) if game.arms.overheated else color.lerp(Color(1.0, 0.7, 0.2), game.arms.heat)
		draw_rect(Rect2(at + Vector2(14, -10), Vector2(140, 6)), Color(color, 0.22))
		draw_rect(Rect2(at + Vector2(14, -10), Vector2(140 * game.arms.heat, 6)), hot)
		if game.arms.overheated:
			_text(at + Vector2(84, -16), "OVERHEATED", 14, hot, 1)
	if game.burning.is_burning(game.mp.me()):
		_text(Vector2(size.x * 0.5, size.y - 150), "ON FIRE", 24, Color(1.0, 0.62, 0.15), 1)

const RaceHud := preload("res://racing/hud.gd")

# Your own body burning: fire licking in from the bottom and sides, clear of the sights.
const ALIGHT_CODE := """
shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1) * 0.3 + noise(p * 4.3) * 0.15; }
void fragment() {
	vec2 uv = UV;
	float side = pow(abs(uv.x - 0.5) * 2.0, 3.0);
	float reach = 0.2 + 0.42 * side;
	float rise = 1.0 - (1.0 - uv.y) / reach;
	vec2 p = vec2(uv.x * 11.0, uv.y * 5.0 + TIME * 3.2);
	float warp = fbm(p * 0.7 + vec2(TIME * 0.4, TIME));
	float heat = clamp(rise + (fbm(p + warp * 2.0) - 0.55) * 1.3, 0.0, 1.0);
	vec3 col = mix(vec3(0.5, 0.02, 0.0), vec3(1.0, 0.36, 0.02), smoothstep(0.2, 0.6, heat));
	col = mix(col, vec3(1.0, 0.82, 0.36), smoothstep(0.65, 1.0, heat));
	COLOR = vec4(col, smoothstep(0.05, 0.7, heat) * 0.8);
}
"""
var alight: ColorRect

func _show_alight() -> void:
	var on: bool = visible and game.burning.is_burning(game.mp.me())
	if alight == null:
		if not on:
			return
		var shader := Shader.new()
		shader.code = ALIGHT_CODE
		alight = ColorRect.new()
		alight.material = ShaderMaterial.new()
		alight.material.shader = shader
		alight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		alight.show_behind_parent = true
		add_child(alight)
		alight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	alight.visible = on

# The module's two portals: solid when open, a white mark on the one you shoot next.
func _draw_portals(at: Vector2, in_hand: bool) -> void:
	var pair: Array = game.portals.mine()
	for i in 2:
		var middle := at + Vector2(0, i * 30.0)
		var color := Color(game.Portals.COLORS[i], 1.0 if in_hand else 0.35)
		draw_arc(middle, 11.0, 0.0, TAU, 24, Color(0, 0, 0, 0.8), 7.0)
		draw_arc(middle, 11.0, 0.0, TAU, 24, color, 3.0)
		if pair[i] != null:
			draw_circle(middle, 6.0, color)
		if in_hand:
			_text(middle + Vector2(-30, 6), "LR"[i], 14, Color(BONE, 0.8))

# ALIEN INVASION: the wave, what is left of it, and the count while you are down.
# A short, directional tell, only for the intended victim. The red wedge
# points to the boar even when the fixed lane starts behind the player.
func _draw_charge(hog) -> void:
	if not is_instance_valid(hog) or not hog.alive or hog.charge.stage == 0:
		return
	if game.mp.connected():
		var mine: int = 0 if game.mp.authority() and not game.zombie.active else game.mp.me()
		if hog.charge.victim != mine:
			return
	if hog.charge.stage == hog.HogCharge.STUN:
		_text(size * 0.5 + Vector2(0, 119), "STUNNED   ×1.5", 15, HURT, 1)
		return
	if hog.charge.stage != hog.HogCharge.BRACE:
		return
	var offset: Vector3 = game.player.to_local(hog.global_position)
	var dir := Vector2(offset.x, offset.z).normalized()
	var mid := size * 0.5
	var tip := mid + dir * 76
	var side := dir.orthogonal()
	var fill := clampf(hog.charge.left / hog.HogCharge.WARNING, 0.0, 1.0)
	var tint := BLOOD.lerp(HURT, fill)
	for i in [-1, 1]:
		var end: Vector2 = tip - dir * 12 + side * i * 13
		draw_line(tip, end, INK, 9, true)
		draw_line(tip, end, tint, 4, true)
	var at := mid + Vector2(0, 119)
	_text(at, "SIDESTEP", 16, BONE, 1)
	_slant(at.x - 61, at.y + 6, 122, 6, INK)
	_slant(at.x - 60 * fill, at.y + 7, 120 * fill, 4, tint)

func _draw_invasion() -> void:
	var inv = game.invasion
	if not inv.active or (is_instance_valid(inv.chart) and inv.chart.open):
		return
	var middle := size.x * 0.5
	var stampede: bool = inv.stampede() and inv.phase == "fight"
	var title := "WAVE %d   /   STAMPEDE" % inv.wave if stampede else "WAVE %d" % maxi(1, inv.wave)
	if inv.hogs() and not inv.down:
		_draw_charge(inv.charger)
	var accent := RUST if inv.hogs() else ACID
	var lettering := IVORY if inv.hogs() else BONE
	_slab(Rect2(middle - 150, 10, 300, 54), Color(BLOOD if stampede else accent, 0.85 if inv.hogs() else 0.7), 10.0)
	_text(Vector2(middle, 38), title, 22 if stampede else 28, HURT if stampede else lettering, 1, digits)
	var left: int = inv.alive_count() + inv.to_spawn
	var line := "%d %s%s LEFT" % [left, "HOG" if inv.hogs() else "ALIEN", "" if left == 1 else "S"] if inv.phase == "fight" else ("FIRST WAVE IN %d" % ceili(inv.phase_left) if inv.phase == "ready" else "NEXT WAVE IN %d    —    ENTER WHEN READY" % ceili(inv.phase_left))
	if inv.phase == "break" and game.mp.connected():
		var said: Vector2i = inv.Rally.tally(game, inv.readied)
		line += "  %d/%d" % [said.x, said.y]
	_text(Vector2(middle, 58), line, 13, Color(BONE, 0.8), 1)
	_text(Vector2(middle - 160, 38), "KILLS %d" % inv.kills, 15, IVORY if inv.hogs() else ACID, 2)
	_text(Vector2(middle + 160, 38), "DOWNS %d" % inv.deaths, 15, HURT)
	if not inv.down and (is_instance_valid(inv.shooter) or inv.net_lock > 0.0):
		_text(Vector2(middle, size.y * 0.36), "DRONE LOCK   /   MOVE", 21, HURT, 1, words)
	elif not inv.down and inv.phase == "fight" and inv.to_spawn == 0 and left in [1, 2, 3]:
		var nearest := INF
		var bearing := ""
		for a in inv.aliens:
			if not is_instance_valid(a) or not a.alive: continue
			var offset: Vector3 = game.player.to_local(a.global_position)
			if offset.length() >= nearest: continue
			nearest = offset.length()
			if absf(offset.x) > absf(offset.z):
				bearing = "LEFT" if offset.x < 0 else "RIGHT"
			else:
				bearing = "BEHIND" if offset.z > 0 else "AHEAD"
		if nearest < INF:
			_text(Vector2(middle, 83), "%s   /   %d M" % [bearing, roundi(nearest)], 16, IVORY if inv.hogs() else ACID, 1)
	if inv.down:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.0, 0.02, 0.35))
		_text(Vector2(middle, size.y * 0.42), "YOU ARE DOWN", 40, BLOOD, 1, words)
		_text(Vector2(middle, size.y * 0.42 + 56), "BACK IN %d" % ceili(inv.down_left), 34, BONE, 1, digits)

func _draw_score() -> void:
	var mp = game.mp
	if game.zombie.active:
		_draw_zombie()
		return
	if mp.surviving():
		var remaining: int = ceili(maxf(0.0, mp.ParkRules.DURATION - mp.match_clock))
		var centre_x := size.x * 0.5
		_text(Vector2(centre_x, 34), "RESCUE  %s     /     %d LIVES" % [game._clock_text(remaining), maxi(0, mp.ParkRules.LIVES - mp.park_losses)], 22, BONE, 1)
		if game.arena_info.has("wildlife"):
			var camp = game.arena_info.wildlife.rescue
			var k = camp.kit(mp.me())
			var state := "FOOD %d   WATER %d   BATTERY %d%%   ENERGY REGEN %d%%" % [k.food,k.water,k.battery,roundi(100*camp.recovery(mp.me()))]
			_text(Vector2(centre_x,56),state,15,HURT if minf(k.food,k.water)<25 else ACID,1)
			var hint := "[%s] FIRE %d    [%s] %s %d    [%s] DRINK %d" % [game.settings.key_name("camp"),k.wood,game.settings.key_name("eat"),"COOK + EAT" if camp.near_fire(game.player.position) else "EAT RAW",k.meals,game.settings.key_name("drink"),k.drinks]
			_text(Vector2(centre_x,76),hint,14,BONE,1)
		return
	# Alone in an open world there is no match to keep score of.
	if mp.fighters().size() < 2:
		return
	var middle := size.x * 0.5
	var left := 0
	var right := 0
	var left_color := HEALTH
	var right_color := MAYHEM
	var left_name: String = mp.name_of(mp.me())
	var right_name := ""
	if mp.teams_mode:
		left = mp.team_scores[0]
		right = mp.team_scores[1]
		left_color = mp.TEAM_COLORS[0]
		right_color = mp.TEAM_COLORS[1]
		left_name = mp.name_of(mp.me()) if mp.my_team == 0 else ""
		right_name = mp.name_of(mp.me()) if mp.my_team == 1 else ""
	else:
		left = int(mp.scores.get(mp.me(), 0))
		left_color = BONE
		for id in mp.fighters():
			if id != mp.me() and int(mp.scores.get(id, 0)) >= right:
				right = int(mp.scores.get(id, 0))
				right_name = mp.name_of(id)
	_slab(Rect2(middle - 70, 10, 140, 38), Color(ACID, 0.7), 10.0)
	_text(Vector2(middle - 40, 40), str(left), 30, left_color, 1, digits)
	_text(Vector2(middle + 40, 40), str(right), 30, right_color, 1, digits)
	# The frag target between the scores, only when there is one; under them the time left (or the
	# time played, in a match with no time limit).
	if mp.frag_limit() > 0:
		_text(Vector2(middle, 34), str(mp.frag_limit()), 14, Color(BONE, 0.55), 1)
	var left_s: float = mp.time_left()
	var clock: String = game._clock_text(left_s if left_s >= 0.0 else mp.match_clock)
	var urgent: bool = left_s >= 0.0 and left_s < 60.0
	_text(Vector2(middle, 64), clock, 14, HURT if urgent else Color(BONE, 0.5 if left_s < 0.0 else 0.8), 1, digits)
	if not left_name.is_empty():
		_text(Vector2(middle - 80, 34), left_name, 13, left_color, 2)
	if not right_name.is_empty():
		_text(Vector2(middle + 80, 34), right_name, 13, right_color)
	# Whoever carries THE SKULL is named under the clock, in bone.
	if int(mp.skull_holder) != 0:
		var holder: String = mp.name_of(mp.skull_holder)
		_text(Vector2(middle, 84), "THE SKULL — " + holder, 13, Color(BONE, 0.9))

# The Zombie Apocalypse draws its own part of this (zombie/outbreak_hud.gd).
func _draw_zombie() -> void:
	preload("res://zombie/outbreak_hud.gd").draw(self, game.zombie)

func _draw_platform() -> void:
	var number := str(game.SkyWorld.number_at(game.player.position.y))
	var right := size.x - 24
	_text(Vector2(right, 34), number, 24, BONE, 2, digits)
	var x := right - _width(number, digits, 24) - 28
	# A little stack of decks says what the number counts.
	for i in range(3):
		_slant(x + i * 2.0, 30 - i * 6.0, 14, 3, Color(ACID, 0.9 - i * 0.2))

func _draw_ping() -> void:
	var ms: int = game.mp.ping_ms
	if ms < 0:
		return
	var color := Color(BONE, 0.45) if ms < 120 else HURT if ms < 220 else BLOOD
	_text(Vector2(14, 22), "%d MS" % ms, 12, color)

func _draw_kills(top: float) -> void:
	var y := top
	for entry in kills:
		var alpha := clampf(entry.left, 0.0, 1.0)
		var killer: String = entry.killer
		var victim_wide := _width(entry.victim, words, 14)
		var killer_wide := _width(killer, words, 14) if not killer.is_empty() else 0.0
		var right := size.x - 24.0
		var from := right - victim_wide - killer_wide - 30.0
		_slant(from - 10, y - 14, right - from + 12, 19, Color(INK, 0.55 * alpha))
		# Killer, a slash, victim; a fall has no killer. A skull marks a headshot kill.
		if not killer.is_empty():
			_text(Vector2(from, y), killer, 14, Color(entry.kc, alpha))
			if entry.get("head", false):
				var sx := from + killer_wide + 7.0
				draw_circle(Vector2(sx, y - 5.0), 4.5, Color(BONE, alpha))
				draw_rect(Rect2(sx - 2.5, y - 2.0, 5.0, 3.5), Color(BONE, alpha))
				draw_circle(Vector2(sx - 1.8, y - 5.5), 1.3, Color(0, 0, 0, alpha))
				draw_circle(Vector2(sx + 1.8, y - 5.5), 1.3, Color(0, 0, 0, alpha))
		var x := right - victim_wide - 22.0
		_slant(x + 3, y - 10, 3, 11, Color(BLOOD, alpha))
		_slant(x + 10, y - 10, 3, 11, Color(BLOOD, alpha))
		_text(Vector2(right, y), entry.victim, 14, Color(entry.vc, alpha), 2)
		y += 23.0
