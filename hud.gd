extends Control
# The in-match display: health, energy, weapons, score and who killed whom.

const WEAPONS := ["RIFLE", "LAUNCHER", "FLAK"]
const INK := Color(0.02, 0.018, 0.016, 0.78)
const BONE := Color(0.86, 0.82, 0.72)
const BLOOD := Color(0.78, 0.07, 0.05)
const ENERGY := Color(0.95, 0.78, 0.12)
const MAYHEM := Color(1.0, 0.15, 0.55)

var game
var kills: Array[Dictionary] = []
var shown_health := 100.0
var lagging_health := 100.0
var clock := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func add_kill(killer: String, killer_color: Color, victim: String, victim_color: Color) -> void:
	kills.push_front({"killer": killer, "kc": killer_color, "victim": victim, "vc": victim_color, "left": 5.0})
	if kills.size() > 5:
		kills.resize(5)

func _process(delta: float) -> void:
	clock += delta
	visible = game.game_state == "playing" or game.game_state == "paused"
	if game.crosshair:
		game.crosshair.visible = game.game_state == "playing"
	if not visible:
		return
	shown_health = move_toward(shown_health, float(game.health), delta * 220.0)
	# The pale trail shows what you just lost.
	lagging_health = maxf(shown_health, move_toward(lagging_health, shown_health, delta * 45.0))
	for entry in kills:
		entry.left -= delta
	while not kills.is_empty() and kills.back().left <= 0.0:
		kills.pop_back()
	queue_redraw()

func _text(at: Vector2, text: String, font_size: int, color: Color, align: int = 0) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from := at - Vector2(width * 0.5 * align, 0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color(0, 0, 0, color.a * 0.9))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _bar(area: Rect2, fraction: float, color: Color, segments: int) -> void:
	draw_rect(area.grow(2), Color(0, 0, 0, 0.85))
	var gap := 2.0
	var width := (area.size.x - gap * (segments - 1)) / segments
	for i in range(segments):
		var cell := Rect2(area.position + Vector2(i * (width + gap), 0), Vector2(width, area.size.y))
		draw_rect(cell, Color(color, 0.12))
		var fill := clampf(fraction * segments - i, 0.0, 1.0)
		if fill > 0.0:
			draw_rect(Rect2(cell.position, Vector2(cell.size.x * fill, cell.size.y)), color)
			draw_rect(Rect2(cell.position, Vector2(cell.size.x * fill, 3)), color.lightened(0.45))

func _draw() -> void:
	_draw_danger()
	_draw_vitals()
	_draw_weapons()
	_draw_score()
	_draw_kills()
	if game.mayhem_time > 0.0:
		_text(Vector2(size.x * 0.5, size.y * 0.5 + 52), "MAYHEM  %.0f" % ceilf(game.mayhem_time), 22, MAYHEM.lightened(0.2 * sin(clock * 12.0)), 1)
	_draw_ping()
	if game.arena_choice >= game.SKY:
		_text(Vector2(size.x * 0.5, 132), "PLATFORM %d%s" % [game.SkyWorld.number_at(game.player.position.y), "   " + game.sky_world.Biomes.DATA[game.sky_world.biome].name if is_instance_valid(game.sky_world) else ""], 20, Color(0.87, 0.83, 0.74), 1)

func _draw_danger() -> void:
	if game.health > 35:
		return
	var strength: float = (1.0 - game.health / 35.0) * (0.65 + 0.35 * sin(clock * 6.0))
	for i in range(10):
		draw_rect(Rect2(Vector2.ONE * i * 7.0, size - Vector2.ONE * i * 14.0), Color(BLOOD, strength * 0.34 * (1.0 - i / 10.0)), false, 7.0)

func _draw_vitals() -> void:
	var at := Vector2(24, size.y - 104)
	draw_rect(Rect2(at, Vector2(390, 84)), INK)
	var low: bool = game.health <= 35
	var number := BLOOD.lightened(0.35 + 0.25 * sin(clock * 8.0)) if low else BONE
	draw_rect(Rect2(at, Vector2(4, 84)), BLOOD)
	_text(at + Vector2(56, 52), str(maxi(0, game.health)), 46, number, 1)
	_text(at + Vector2(56, 72), "HEALTH", 11, Color(BONE, 0.65), 1)
	var health_area := Rect2(at + Vector2(108, 14), Vector2(266, 28))
	_bar(health_area, shown_health / 100.0, BLOOD, 10)
	if lagging_health > shown_health + 0.5:
		draw_rect(Rect2(health_area.position + Vector2(health_area.size.x * shown_health / 100.0, 0), Vector2(health_area.size.x * (lagging_health - shown_health) / 100.0, health_area.size.y)), Color(1, 0.85, 0.7, 0.55))
	var color := ENERGY
	var label := "SPRINT"
	if game.boost_time > 0.0:
		color = ENERGY.lightened(0.3 + 0.3 * sin(clock * 10.0))
		label = "UNLIMITED  %.0f" % ceilf(game.boost_time)
	elif game.exhausted:
		color = Color(0.45, 0.4, 0.3)
		label = "WINDED"
	_bar(Rect2(at + Vector2(108, 52), Vector2(266, 10)), game.energy / 100.0, color, 20)
	_text(at + Vector2(108, 77), label, 11, Color(color, 0.95))

func _draw_weapons() -> void:
	var at := Vector2(size.x - 24 - 3 * 112, size.y - 74)
	for i in range(3):
		var picked: bool = (game.target_weapon if game.switch_state != 0 else game.selected_weapon) == i
		var cell := Rect2(at + Vector2(i * 112, -8 if picked else 0), Vector2(104, 54 if picked else 46))
		draw_rect(cell, INK)
		draw_rect(Rect2(cell.position, Vector2(cell.size.x, 3)), Color(0.85, 0.38, 0.1) if picked else Color(BONE, 0.2))
		_text(cell.position + Vector2(8, 18), str(i + 1), 12, Color(BONE, 0.6))
		_text(cell.position + Vector2(cell.size.x * 0.5, 36), WEAPONS[i], 15, BONE if picked else Color(BONE, 0.45), 1)

func _draw_score() -> void:
	var mp = game.mp
	var middle := size.x * 0.5
	if mp.teams_mode:
		draw_rect(Rect2(middle - 150, 12, 300, 46), INK)
		for team in range(2):
			var x := middle - 105 if team == 0 else middle + 105
			var color: Color = mp.TEAM_COLORS[team]
			draw_rect(Rect2(x - 45, 12 if mp.my_team != team else 55, 90, 3), color)
			_text(Vector2(x, 47), str(mp.team_scores[team]), 30, color, 1)
		_text(Vector2(middle, 33), "TEAMS", 12, Color(BONE, 0.7), 1)
		_text(Vector2(middle, 49), "TO %d" % mp.frag_limit(), 12, Color(BONE, 0.7), 1)
		return
	var mine := int(mp.scores.get(mp.me(), 0))
	var best := 0
	var leader := ""
	for id in mp.fighters():
		if id != mp.me() and int(mp.scores.get(id, 0)) >= best:
			best = int(mp.scores.get(id, 0))
			leader = mp.name_of(id)
	draw_rect(Rect2(middle - 150, 12, 300, 46), INK)
	_text(Vector2(middle - 105, 47), str(mine), 30, BONE, 1)
	_text(Vector2(middle - 105, 24), "YOU", 11, Color(BONE, 0.6), 1)
	_text(Vector2(middle, 42), "TO %d" % mp.frag_limit(), 12, Color(BONE, 0.7), 1)
	if not leader.is_empty():
		_text(Vector2(middle + 105, 47), str(best), 30, Color(0.85, 0.38, 0.1), 1)
		_text(Vector2(middle + 105, 24), leader, 11, Color(BONE, 0.6), 1)

func _draw_ping() -> void:
	var ms: int = game.mp.ping_ms
	if ms < 0:
		return
	var color := Color(0.55, 0.52, 0.46) if ms < 120 else Color(0.95, 0.6, 0.2) if ms < 220 else Color(0.95, 0.25, 0.2)
	draw_string(ThemeDB.fallback_font, Vector2(18, 28), "PING %d ms" % ms, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)

func _draw_kills() -> void:
	var font := get_theme_default_font()
	var y := 32.0
	for entry in kills:
		var alpha := clampf(entry.left, 0.0, 1.0)
		var parts := [[entry.victim, entry.vc], ["  ✕  ", BONE]]
		parts.append([entry.killer if not entry.killer.is_empty() else "OOPS", entry.kc if not entry.killer.is_empty() else Color(BONE, 0.5)])
		var x := size.x - 22.0
		# Drawn right to left so the line ends at the screen edge.
		for part in parts:
			x -= font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			_text(Vector2(x, y), part[0], 15, Color(part[1], alpha))
		y += 22.0
