extends Control
# Every menu: a column down the left with the arena showing behind it.

const BONE := Color(0.9, 0.93, 0.88)
const DIM := Color(0.56, 0.56, 0.6)
const ACID := Color(0.72, 1.0, 0.25)    # whatever you are about to press
const ARENA := Color(1.0, 0.16, 0.38)   # arenas and their pages
const INK := Color(0.018, 0.012, 0.024)
const WORLD := Color(0.72, 0.28, 1.0)   # open worlds
# In game.gd's order: the arenas first, then the open worlds from game.SKY on.
const MAPS := [
	{"name": "BRIDGEWORKS", "about": "Bridges and decks between two ends, with jump pads."},
	{"name": "REACTOR FOUNDRY", "about": "A foundry floor fought over round the reactor."},
	{"name": "ORBITAL SCAFFOLD", "about": "Low gravity decks and ramps out in orbit."},
	{"name": "SKYRIG", "about": "A low gravity rig. Long jumps, long drops."},
	{"name": "DEADHALL", "about": "Tight brick halls, stairs and a lava pit."},
	{"name": "HELIX STATION", "about": "An industrial atrium: pit, catwalk ring, gallery and corner rooms."},
	{"name": "SALVAGE YARD", "about": "Container lanes, a crane deck and a night scrapyard."},
	{"name": "FACING WORLDS", "about": "Two asteroid towers, a two-lane bridge and a flag dais. Deathmatch adaptation."},
	{"name": "DECK 16", "about": "Three-tier industrial hall: slime pools, catwalk ring, rocket chamber."},
	{"name": "PHOBOS", "about": "Low-gravity station: three-level core, sniper tower, outer-space roof."},
	{"name": "CITY TO MOON", "about": "Tower City's dense core, highways, landmarks and train, with a direct climb to the moon."},
	{"name": "CRAWLING OUT OF HELL", "about": "You wake at the bottom of the Depths. No hook until platform zero. First slice: the start only."},
]

var game
var page := ""
var note := ""
var heading := ""
var came_from := "main"
var capturing := ""
var room_input: LineEdit
var password_input: LineEdit
var room_list: VBoxContainer
var lister: HTTPRequest
var list_wait := 0.0
var typed_room := ""
var typed_password := ""
var new_map := -1         # what a room you make from the multiplayer page will play
var last_rooms = null
var column: VBoxContainer
var scroller: ScrollContainer
var heavy: FontVariation
var slanted: FontVariation

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heavy = FontVariation.new()
	heavy.base_font = ThemeDB.fallback_font
	heavy.variation_embolden = 1.1
	heavy.spacing_glyph = 2
	slanted = heavy.duplicate()
	slanted.variation_transform = Transform2D(Vector2(1.0, 0.22), Vector2(0.0, 1.0), Vector2.ZERO)
	theme = Theme.new()

func open(next_page: String, message: String = "", title: String = "") -> void:
	var focused := ""
	var owner_now := get_viewport().gui_get_focus_owner()
	if next_page == page and owner_now and is_ancestor_of(owner_now):
		focused = owner_now.name
	if next_page == "options" and page != "options":
		came_from = page
	if next_page == "multiplayer" and page != "multiplayer":
		new_map = -1
		last_rooms = null
	var scrolled := scroller.scroll_vertical if next_page == page and is_instance_valid(scroller) else 0
	page = next_page
	note = message
	heading = title
	capturing = ""
	room_input = null
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_backdrop()
	match page:
		"main": _main_page()
		"play": _play_page()
		"multiplayer": _multiplayer_page()
		"options": _options_page()
		"pause": _pause_page()
		"finished": _finished_page()
	if not focused.is_empty():
		var again := find_child(focused, true, false)
		if again is Control:
			again.grab_focus()
	if scrolled > 0:
		scroller.set_deferred("scroll_vertical", scrolled)

# ---------------------------------------------------------------- pieces

func _backdrop() -> void:
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.35 if page == "main" else 0.62)
	add_child(shade)
	var width := 880.0 if page == "options" else 600.0
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	gradient.colors = PackedColorArray([Color(INK, 0.97), Color(INK, 0.9), Color(INK, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	var side := TextureRect.new()
	side.texture = texture
	side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	side.offset_right = width + 160.0
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	var trim := Trim.new()
	trim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(trim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	margin.offset_right = width
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	# Scrolls only when a page is taller than the window.
	scroller = ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus = true
	margin.add_child(scroller)
	column = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroller.add_child(column)

func _label(parent: Control, text: String, font_size: int, color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_font_override("font", heavy)
	parent.add_child(label)
	return label

func _gap(height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	column.add_child(space)

func _title(text: String, font_size: int, under: String = "", accent: Color = ACID) -> void:
	var title := _label(column, text, font_size, BONE)
	title.add_theme_font_override("font", slanted)
	title.add_theme_constant_override("line_spacing", -int(font_size * 0.22))
	title.add_theme_color_override("font_shadow_color", Color(accent, 0.75))
	title.add_theme_constant_override("shadow_offset_x", maxi(3, font_size / 16))
	title.add_theme_constant_override("shadow_offset_y", maxi(2, font_size / 22))
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	var line := ColorRect.new()
	line.color = accent
	line.custom_minimum_size = Vector2(150, 2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(line)
	if not under.is_empty():
		_label(column, under, 15, DIM)
	_gap(6)

# Two corners cut off and a neon bar down the left.
func _style(fill: Color, edge: Color, edge_width: int = 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.border_width_left = edge_width
	box.corner_radius_top_right = 12
	box.corner_radius_bottom_left = 12
	box.corner_detail = 1
	box.content_margin_left = 18
	box.content_margin_right = 14
	return box

# The lit look: a thin neon line all the way round, and a thick one on the left.
func _lit(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := _style(fill, edge)
	box.set_border_width_all(1)
	box.border_width_left = 8
	box.shadow_color = Color(edge, 0.18)
	box.shadow_size = 5
	return box

func _button(parent: Control, text: String, action: Callable, height: float = 44.0, font_size: int = 20) -> Button:
	var button := Button.new()
	if not text.is_empty():
		button.name = text.validate_node_name()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = height
	button.add_theme_font_override("font", heavy)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", BONE)
	for state in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(DIM, 0.5))
	button.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.04), Color(DIM, 0.4)))
	button.add_theme_stylebox_override("disabled", _style(Color(1, 1, 1, 0.015), Color(DIM, 0.15)))
	button.add_theme_stylebox_override("hover", _lit(Color(ACID, 0.14), ACID))
	button.add_theme_stylebox_override("pressed", _lit(Color(ACID, 0.3), ACID))
	button.add_theme_stylebox_override("focus", _lit(Color(ACID, 0.1), ACID))
	button.pressed.connect(func():
		game._play_cue("switch")
		action.call())
	parent.add_child(button)
	return button

func _primary(text: String, action: Callable, accent: Color = ACID) -> Button:
	var button := _button(column, text, action, 50, 24)
	button.add_theme_font_override("font", slanted)
	button.add_theme_stylebox_override("normal", _style(Color(accent, 0.28), accent, 8))
	button.add_theme_stylebox_override("hover", _lit(Color(accent, 0.55), Color.WHITE))
	button.add_theme_stylebox_override("focus", _lit(Color(accent, 0.42), Color.WHITE))
	button.add_theme_stylebox_override("pressed", _lit(Color(accent, 0.65), Color.WHITE))
	return button

# A setting with arrows either side of its value.
func _choice(id: String, label: String, value: String, change: Callable, enabled: bool = true, color: Color = BONE) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	column.add_child(row)
	var name_label := _label(row, label, 15, DIM, true)
	name_label.custom_minimum_size.x = 150
	var back := _button(row, "‹", func(): change.call(-1), 34, 22)
	back.name = id + "_back"
	back.custom_minimum_size.x = 44
	var shown := _label(row, value, 19, color if enabled else DIM, true)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var forward := _button(row, "›", func(): change.call(1), 34, 22)
	forward.name = id + "_forward"
	forward.custom_minimum_size.x = 44
	back.disabled = not enabled
	forward.disabled = not enabled

func _slider(label: String, low: float, high: float, step: float, value: float, change: Callable) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	var name_label := _label(row, label, 15, DIM, true)
	name_label.custom_minimum_size.x = 220
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.1)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var filled: StyleBoxFlat = track.duplicate()
	filled.bg_color = ACID
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	slider.focus_entered.connect(func(): name_label.add_theme_color_override("font_color", ACID))
	slider.focus_exited.connect(func(): name_label.add_theme_color_override("font_color", DIM))
	var percent := _label(row, "", 15, BONE)
	percent.custom_minimum_size.x = 56
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var show_value := func(v: float): percent.text = "%d%%" % roundi((v - low) / (high - low) * 100.0)
	show_value.call(value)
	slider.value_changed.connect(func(v: float):
		show_value.call(v)
		change.call(v)
		game.settings.save())
	row.add_child(slider)
	row.move_child(slider, 1)

# ---------------------------------------------------------------- arenas and open worlds

func is_world(index: int) -> bool:
	return index >= game.SKY

func kind_color(world: bool) -> Color:
	return WORLD if world else ARENA

func kind_name(world: bool) -> String:
	return "OPEN WORLD" if world else "ARENA"

func maps_of(world: bool) -> Array:
	return range(game.SKY, game.LAST_ARENA + 1) if world else range(0, game.SKY)

func map_info(index: int) -> Dictionary:
	if index >= 0 and index < MAPS.size():
		return MAPS[index]
	return {"name": "%s %d" % [kind_name(is_world(index)), index + 1], "about": ""}

# "OPEN WORLD  •  CITY TO MOON"
func map_label(index: int) -> String:
	return "%s  •  %s" % [kind_name(is_world(index)), map_info(index).name]

# The next or previous map of the same kind.
func _step_map(index: int, step: int) -> int:
	var list := maps_of(is_world(index))
	return list[posmod(list.find(index) + step, list.size())]

func _remembered(world: bool) -> int:
	var index: int = game.settings.last_world if world else game.settings.last_arena
	return index if maps_of(world).has(index) else maps_of(world)[0]

# Switches the real arena to this kind (if it isn't already) and shows its play page.
func _play_kind(world: bool) -> void:
	if is_world(game.arena_choice) == world:
		open("play")
	else:
		game._choose_arena(_remembered(world))

# A box with a picture and words, used for the two main choices and for the chosen map.
func _card(parent: Control, id: String, index: int, kicker: String, title: String, about: String, action: Callable, height: float) -> Button:
	var world := is_world(index)
	var accent := kind_color(world)
	var button := _button(parent, "", action, height)
	button.name = id
	button.add_theme_stylebox_override("normal", _style(Color(accent, 0.09), accent, 6))
	button.add_theme_stylebox_override("disabled", _style(Color(accent, 0.07), accent, 6))
	for state in ["hover", "focus", "pressed"]:
		button.add_theme_stylebox_override(state, _lit(Color(accent, 0.26), accent))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -10
	row.offset_top = 6
	row.offset_bottom = -6
	row.add_theme_constant_override("separation", 14)
	button.add_child(row)
	var picture := Preview.new()
	picture.index = index
	picture.world = world
	picture.accent = accent
	picture.custom_minimum_size = Vector2((height - 12.0) * 1.35, height - 12.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	if not kicker.is_empty():
		_label(words, kicker, 12, accent.lightened(0.2), true)
	_label(words, title, 21, BONE, true)
	var text := _label(words, about, 13, DIM.lightened(0.2))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button

# Two side by side buttons: which kind of map.
func _kind_tabs(world: bool, choose: Callable, enabled: bool = true) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for wanted in [false, true]:
		var button := _button(row, "OPEN WORLD" if wanted else "ARENA", func(): choose.call(wanted), 38, 17)
		button.name = "kind_world" if wanted else "kind_arena"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.disabled = not enabled
		if wanted == world:
			var accent := kind_color(wanted)
			for state in ["normal", "disabled", "hover"]:
				button.add_theme_stylebox_override(state, _style(Color(accent, 0.55), accent.lightened(0.35), 8))
			for state in ["font_color", "font_disabled_color"]:
				button.add_theme_color_override(state, Color.WHITE)

# The neon scrap round the edges of every menu.
class Trim extends Control:
	func _draw() -> void:
		draw_line(Vector2(28, 28), Vector2(28, size.y - 52), Color(0.72, 1.0, 0.25, 0.35), 1.0)
		draw_line(Vector2(28, size.y - 52), Vector2(44, size.y - 36), Color(0.72, 1.0, 0.25, 0.35), 1.0)
		draw_rect(Rect2(26, 28, 5, 46), Color(0.72, 1.0, 0.25))
		for i in 5:
			var x := 28.0 + i * 11.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 5, size.y - 18), Vector2(x + 11, size.y - 18), Vector2(x + 6, size.y - 10), Vector2(x, size.y - 10)]), Color(1.0, 0.16, 0.38, 0.8 - i * 0.14))

# A little drawing of a map: arenas are walled floors seen from above, open worlds are
# seen from the side and run out of the frame. Plain 2D lines, so no new shaders.
class Preview extends Control:
	var index := 0
	var world := false
	var accent := Color.WHITE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.75))
		var ink := Color(0.72, 0.68, 0.6)
		match index:
			0:  # two ends joined by bridges
				_walls()
				for x in [0.12, 0.68]:
					_box(x, 0.2, 0.2, 0.6, ink)
				for y in [0.27, 0.47, 0.67]:
					_box(0.32, y, 0.36, 0.07, accent)
			1:  # a floor round a reactor
				_walls()
				draw_arc(size * 0.5, size.y * 0.24, 0, TAU, 24, ink, 3.0)
				draw_circle(size * 0.5, size.y * 0.11, accent)
				for corner in [Vector2(0.12, 0.14), Vector2(0.72, 0.14), Vector2(0.12, 0.68), Vector2(0.72, 0.68)]:
					_box(corner.x, corner.y, 0.16, 0.18, ink)
			2:  # decks in orbit
				_stars()
				for r in [[0.1, 0.6, 0.3], [0.36, 0.4, 0.28], [0.62, 0.24, 0.28]]:
					_box(r[0], r[1], r[2], 0.07, ink)
				_line(0.4, 0.64, 0.5, 0.44, accent)
				_line(0.64, 0.42, 0.76, 0.28, accent)
			3:  # a rig on legs
				_stars()
				_box(0.14, 0.44, 0.72, 0.07, ink)
				_box(0.3, 0.2, 0.4, 0.06, accent)
				for x in [0.2, 0.4, 0.6, 0.8]:
					_line(x, 0.5, x, 0.94, ink)
				_line(0.2, 0.5, 0.4, 0.94, Color(ink, 0.5))
				_line(0.8, 0.5, 0.6, 0.94, Color(ink, 0.5))
			4:  # rooms and corridors
				_walls()
				for r in [[0.1, 0.12, 0.3, 0.32], [0.58, 0.1, 0.3, 0.26], [0.12, 0.62, 0.24, 0.26], [0.5, 0.52, 0.38, 0.36]]:
					draw_rect(_rect(r[0], r[1], r[2], r[3]), ink, false, 2.0)
				_box(0.58, 0.62, 0.2, 0.14, accent)
				_line(0.4, 0.28, 0.58, 0.22, ink)
				_line(0.24, 0.44, 0.24, 0.62, ink)
			5:  # towers, taller than the frame
				_stars()
				var tops := [0.55, 0.3, 0.68, -0.05, 0.42, 0.22, 0.6]
				for i in tops.size():
					_box(0.04 + i * 0.138, tops[i], 0.1, 1.0 - tops[i], Color(0.2, 0.16, 0.25))
					_box(0.04 + i * 0.138, maxf(tops[i], 0.0), 0.1, 0.035, accent if i % 2 == 0 else Color(0.35, 0.95, 0.3))
				_line(0.28, 0.5, 0.45, 0.5, ink)
				_you(0.37, 0.46)
			10:  # the compact city under the moon
				_stars()
				draw_circle(Vector2(0.5, 0.12) * size, size.y * 0.07, Color(0.85, 0.85, 0.75))
				for i in 7:
					var x := 0.06 + i * 0.13
					var top := 0.42 + (i % 3) * 0.08
					_box(x, top, 0.1, 1.0 - top, Color(0.18, 0.15, 0.22))
					_box(x, top, 0.1, 0.03, accent if i % 2 == 0 else Color(0.2, 0.9, 0.9))
				_box(0.46, 0.2, 0.08, 0.72, accent)
				_you(0.5, 0.9)
			_:  # one huge tree
				_stars()
				_box(0.42, 0.0, 0.16, 1.0, Color(0.3, 0.19, 0.12))
				for i in 6:
					var y := 0.12 + i * 0.15
					var out := 0.1 if i % 2 == 0 else 0.9
					_line(0.5, y + 0.04, out, y, Color(0.55, 0.36, 0.2))
					_box(out - 0.09, y - 0.03, 0.18, 0.055, Color(0.35, 0.95, 0.3) if i % 3 else accent)
				_you(0.88, 0.36)
		draw_rect(Rect2(Vector2.ZERO, size), Color(accent, 0.6), false, 1.0)

	func _rect(x: float, y: float, w: float, h: float) -> Rect2:
		return Rect2(Vector2(x, y) * size, Vector2(w, h) * size)

	func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
		draw_rect(_rect(x, y, w, h).intersection(Rect2(Vector2.ZERO, size)), color)

	func _line(x: float, y: float, x2: float, y2: float, color: Color) -> void:
		draw_line(Vector2(x, y) * size, Vector2(x2, y2) * size, color, 2.0)

	func _walls() -> void:
		draw_rect(_rect(0.04, 0.05, 0.92, 0.9), Color(0.55, 0.52, 0.46, 0.7), false, 2.0)

	func _stars() -> void:
		for i in 14:
			draw_rect(Rect2(Vector2(fmod(i * 0.37 + 0.05, 1.0), fmod(i * 0.23 + 0.03, 0.9)) * size, Vector2(1.5, 1.5)), Color(1, 1, 1, 0.35))

	# A speck for the player, to give the size of the thing.
	func _you(x: float, y: float) -> void:
		draw_circle(Vector2(x, y) * size, 1.8, Color.WHITE)

# ---------------------------------------------------------------- pages

func _main_page() -> void:
	_title("STOOGE\nWARS", 80, "", ARENA)
	if not note.is_empty():
		_label(column, note, 15, DIM)
	var arenas := _card(column, "ARENAS", _remembered(false), "SMALL MAPS  •  QUICK MATCHES", "ARENA MATCH",
		"%d tight arenas. Fight bots or friends." % maps_of(false).size(), func(): _play_kind(false), 104)
	_card(column, "OPEN WORLD", _remembered(true), "COMPACT  •  DENSE  •  NO ENEMIES YET", "OPEN WORLD",
		"%d designed place to explore, drive and climb." % maps_of(true).size(), func(): _play_kind(true), 104)
	(find_child("OPEN WORLD", true, false) if is_world(game.arena_choice) else arenas).grab_focus()
	_gap(6)
	_button(column, "MULTIPLAYER", func(): open("multiplayer"))
	_button(column, "OPTIONS", func(): open("options"))
	# A web page can't close itself.
	if not OS.has_feature("web"):
		_button(column, "QUIT", func(): get_tree().quit(), 38, 17)

func _play_page() -> void:
	var mp = game.mp
	var host: bool = mp.authority()
	var index: int = game.arena_choice
	var world := is_world(index)
	var accent := kind_color(world)
	if mp.connected():
		_title("ROOM " + mp.room.to_upper(), 34, "%d %s HERE  •  %s" % [mp.player_count(), "PLAYER" if mp.player_count() == 1 else "PLAYERS", "YOU HOST" if host else "THE HOST SETS THE MATCH"], accent)
		if host:
			_kind_tabs(world, func(wanted):
				if wanted != world:
					game._choose_arena(_remembered(wanted)))
		else:
			_label(column, "YOU ARE IN AN %s" % kind_name(world), 17, accent.lightened(0.2), true)
	else:
		_title("OPEN WORLD" if world else "ARENA MATCH", 40,
			"No finish line. Climb, grapple, glide and see how far it goes." if world else "You against the Stooges. Teams play to 20, free for all to 10.", accent)
	var apply := func(teams: bool, count: int, level: int):
		mp.configure(teams, count, level)
		game.settings.save()
		open("play")
	_card(column, "map_card", index, kind_name(world), map_info(index).name, map_info(index).about, func():
		game._choose_arena(_step_map(index, 1)), 92).disabled = not host
	_choice("arena", "WORLD" if world else "ARENA", "%d OF %d" % [maps_of(world).find(index) + 1, maps_of(world).size()], func(step):
		game._choose_arena(_step_map(index, step)), host)
	# Alone in an open world there is nobody to take sides with.
	var teams_matter: bool = not world or mp.connected()
	if teams_matter:
		_choice("mode", "MODE", "TEAMS" if mp.teams_mode else "FREE FOR ALL", func(_step):
			apply.call(not mp.teams_mode, mp.bot_count, mp.skill), host)
		if mp.teams_mode:
			_choice("team", "YOUR TEAM", mp.TEAM_NAMES[mp.my_team], func(_step):
				mp.set_team(1 - mp.my_team)
				game.settings.save()
				open("play"), true, mp.TEAM_COLORS[mp.my_team])
	if world:
		_label(column, "OPEN-WORLD CREATURES.%s" % ("" if mp.connected() else "  Bring friends through Multiplayer."), 14, DIM)
	else:
		_choice("bots", "BOTS", str(mp.bot_count), func(step):
			apply.call(mp.teams_mode, posmod(mp.bot_count + step, mp.MAX_BOTS + 1), mp.skill), host)
		_choice("skill", "BOT SKILL", mp.Bot.SKILLS[mp.skill].name, func(step):
			apply.call(mp.teams_mode, mp.bot_count, posmod(mp.skill + step, mp.Bot.SKILLS.size())), host and mp.bot_count > 0)
	if not world and mp.teams_mode and mp.bot_count > 0:
		_label(column, "CLICK A BOT TO SWAP ITS TEAM", 13, DIM, true)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		column.add_child(grid)
		for i in range(mp.bot_count):
			var team: int = mp.bot_teams[i]
			var color: Color = mp.TEAM_COLORS[team]
			var button := _button(grid, mp.BOT_NAMES[i], func():
				mp.set_bot_team(i, 1 - mp.bot_teams[i])
				game.settings.save()
				open("play"), 28, 12)
			button.name = "bot%d" % i
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.clip_text = true
			button.disabled = not host
			for state in ["font_color", "font_disabled_color"]:
				button.add_theme_color_override(state, color)
			# Green is barred underneath and purple on top, so colour is not the only clue.
			for state in ["normal", "disabled", "hover", "focus", "pressed"]:
				var box := _style(Color(color, 0.1 if state in ["normal", "disabled"] else 0.28), Color.WHITE if state == "focus" else color, 0)
				box.content_margin_left = 2
				box.content_margin_right = 2
				if team == 0:
					box.border_width_bottom = 3
				else:
					box.border_width_top = 3
				if state == "focus":
					box.set_border_width_all(2)
				button.add_theme_stylebox_override(state, box)
	_gap(2)
	var go := _primary(("ENTER WORLD" if world else "START MATCH"), game._start_match, accent)
	go.name = "start"
	go.grab_focus()
	_button(column, "LEAVE ROOM" if mp.connected() else "BACK", func():
		if mp.connected():
			mp.leave()
		open("main"), 34, 17)

func _multiplayer_page() -> void:
	_title("MULTIPLAYER", 40)
	if not game.mp.problem.is_empty():
		_label(column, game.mp.problem, 16, ARENA, true)
	_label(column, "ROOMS OPEN NOW", 14, DIM, true)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 150
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	room_list = VBoxContainer.new()
	room_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(room_list)
	if last_rooms is Array:
		show_rooms(last_rooms)
	else:
		_label(room_list, "Looking…", 16, DIM)
	_gap(4)
	_label(column, "MAKE A ROOM, OR TYPE ONE TO JOIN", 14, DIM, true)
	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", 6)
	column.add_child(fields)
	room_input = _field(fields, "room", "ROOM NAME", 24)
	room_input.text = typed_room if not typed_room.is_empty() else (game.mp.room if not game.mp.room.is_empty() else game._room_from_address())
	room_input.text_changed.connect(func(text): typed_room = text)
	password_input = _field(fields, "password", "PASSWORD (OPTIONAL)", 64)
	password_input.secret = true
	password_input.text = typed_password
	password_input.text_changed.connect(func(text): typed_password = text)
	# What a new room will play. Joining a room that has people in it uses theirs.
	if new_map < 0 or new_map > game.LAST_ARENA:
		new_map = game.arena_choice
	var world := is_world(new_map)
	_label(column, "IF YOU ARE MAKING IT, IT PLAYS", 13, DIM, true)
	_kind_tabs(world, func(wanted):
		if wanted != world:
			new_map = _remembered(wanted)
			open("multiplayer"))
	_choice("new_map", "WORLD" if world else "ARENA", map_info(new_map).name, func(step):
		new_map = _step_map(new_map, step)
		open("multiplayer"), true, kind_color(world).lightened(0.3))
	_gap(4)
	_primary("GO", func(): _join(room_input.text))
	_button(column, "BACK", func():
		game.mp.leave()
		open("main"), 36, 17)
	room_input.grab_focus()
	_ask_for_rooms()

func _field(parent: Control, id: String, hint: String, longest: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = id
	field.placeholder_text = hint
	field.max_length = longest
	field.custom_minimum_size.y = 40
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 17)
	field.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.07), DIM))
	field.add_theme_stylebox_override("focus", _lit(Color(ACID, 0.08), ACID))
	field.text_submitted.connect(func(_text): _join(room_input.text))
	parent.add_child(field)
	return field

func _ask_for_rooms() -> void:
	list_wait = 3.0
	if lister == null:
		lister = HTTPRequest.new()
		lister.timeout = 6.0
		game.add_child(lister)
		lister.request_completed.connect(_rooms_arrived)
	if lister.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		lister.request(game.mp.rooms_url())

func _rooms_arrived(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if page != "multiplayer" or not is_instance_valid(room_list):
		return
	var data = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	show_rooms(data.get("rooms") if data is Dictionary else null)

# null means the list could not be fetched.
func show_rooms(rooms) -> void:
	last_rooms = rooms
	var owner_now := get_viewport().gui_get_focus_owner()
	var focused := String(owner_now.name) if owner_now and room_list.is_ancestor_of(owner_now) else ""
	for child in room_list.get_children():
		room_list.remove_child(child)
		child.queue_free()
	if not rooms is Array:
		_label(room_list, "Couldn't get the list. You can still type a name.", 15, DIM)
		return
	if rooms.is_empty():
		_label(room_list, "Nobody is playing yet. Make a room!", 15, DIM)
		return
	for entry in rooms:
		if entry is Dictionary:
			_room_row(entry)
	if not focused.is_empty():
		var again := room_list.find_child(focused, false, false)
		if again is Control:
			again.grab_focus()

# One room: what kind of map, which one, its name and how full it is.
func _room_row(entry: Dictionary) -> void:
	var room_name := str(entry.get("name", "")).left(24)
	var locked := bool(entry.get("locked", false))
	var here := int(entry.get("n", 0))
	var most := int(entry.get("max", 6))
	# An older server doesn't say, and a room made a moment ago hasn't yet.
	var index := int(entry.get("arena", -1))
	var known: bool = index >= 0 and index <= game.LAST_ARENA
	var accent := kind_color(is_world(index)) if known else DIM
	var button := _button(room_list, "", func():
		room_input.text = room_name
		typed_room = room_name
		if locked and password_input.text.is_empty():
			password_input.placeholder_text = "PASSWORD FOR " + room_name.to_upper()
			password_input.grab_focus()
		else:
			_join(room_name), 46)
	button.name = "row_" + room_name
	button.disabled = here >= most
	button.add_theme_stylebox_override("normal", _style(Color(accent, 0.09), accent, 6))
	button.add_theme_stylebox_override("hover", _lit(Color(accent, 0.26), accent))
	button.add_theme_stylebox_override("focus", _lit(Color(accent, 0.22), Color.WHITE))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -12
	row.add_theme_constant_override("separation", 12)
	button.add_child(row)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -2)
	row.add_child(words)
	var title := _label(words, room_name.to_upper(), 17, DIM if button.disabled else BONE, true)
	title.clip_text = true
	_label(words, map_label(index) if known else "MAP NOT KNOWN", 12, accent.lightened(0.25), true)
	var count := _label(row, "%s%d / %d%s" % ["PASSWORD    " if locked else "", here, most, "  FULL" if here >= most else ""], 14, DIM.lightened(0.2), true)
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _process(delta: float) -> void:
	if visible and page == "multiplayer" and not game.mp.connected():
		list_wait -= delta
		if list_wait <= 0.0:
			_ask_for_rooms()

func _join(room_name: String) -> void:
	typed_room = room_name
	game.mp.join(room_name, password_input.text if is_instance_valid(password_input) else "", new_map)
	if is_instance_valid(room_input) and game.mp.problem.is_empty():
		room_input.editable = false
		room_input.text = "CONNECTING…"

func _options_page() -> void:
	_title("OPTIONS", 40)
	var settings = game.settings
	_slider("MOUSE SENSITIVITY", 0.0005, 0.006, 0.0001, game.mouse_sensitivity, func(v): game.mouse_sensitivity = v)
	_slider("HELL LIGHTNING FLASH",0,1,0.05,settings.hell_flashes,func(v): settings.hell_flashes = v)
	_slider("HELL EDGE DISTORTION",0,1,0.05,settings.hell_distortion,func(v): settings.hell_distortion = v)
	_slider("MASTER VOLUME", 0.0, 1.0, 0.05, game.master_volume, game._set_volume)
	_slider("MUSIC VOLUME", 0.0, 1.0, 0.05, settings.music_volume, func(v):
		settings.music_volume = v
		game._set_volume(game.master_volume))
	_gap(8)
	_label(column, "CONTROLS — click one, then press the new key. ESC cancels.", 14, DIM, true)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	column.add_child(grid)
	for action in settings.ACTIONS:
		var id: String = action[0]
		var label := _label(grid, action[1], 14, DIM, true)
		label.custom_minimum_size.x = 170
		var button := _button(grid, settings.key_name(id), func(): pass, 32, 15)
		button.name = "bind_" + id
		button.custom_minimum_size.x = 180
		button.pressed.connect(func():
			capturing = id
			button.text = "PRESS A KEY…")
	_gap(10)
	_button(column, "RESET CONTROLS", func():
		settings.reset_keys()
		open("options"), 36, 16)
	_primary("DONE", _leave_options).grab_focus()

func _leave_options() -> void:
	if came_from == "pause":
		open("pause")
	else:
		open("main")

func _pause_page() -> void:
	var world := is_world(game.arena_choice)
	_title("PAUSED", 56, note)
	_label(column, ("ROOM %s  •  " % game.mp.room.to_upper() if game.mp.connected() else "") + map_label(game.arena_choice), 15, kind_color(world).lightened(0.25), true)
	if is_instance_valid(game.player):
		var position: Vector3 = game.player.global_position
		_label(column, "XYZ   X %0.1f   Y %0.1f   Z %0.1f" % [position.x, position.y, position.z], 14, DIM, true)
	_gap(6)
	_primary("RESUME", game._overlay_primary).grab_focus()
	if not game.mp.connected():
		_button(column, "BACK TO THE START" if world else "RESTART MATCH", game._start_match)
	_button(column, "OPTIONS", func(): open("options"))
	_button(column, "MAIN MENU", game._go_to_menu)
	if not OS.has_feature("web"):
		_button(column, "QUIT", func(): get_tree().quit())

func _finished_page() -> void:
	_title(heading, 80, note)
	_primary("PLAY AGAIN", game._play_again).grab_focus()
	_button(column, "MAIN MENU", game._go_to_menu)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	if not pressed:
		return
	var escape: bool = event is InputEventKey and event.keycode == KEY_ESCAPE
	if not capturing.is_empty():
		get_viewport().set_input_as_handled()
		if not escape:
			if event is InputEventMouseButton:
				game.settings.bind(capturing, "m", event.button_index)
			else:
				game.settings.bind(capturing, "k", event.physical_keycode if event.physical_keycode != 0 else event.keycode)
		open("options")
	elif escape and page in ["play", "multiplayer", "options"]:
		get_viewport().set_input_as_handled()
		if page == "options":
			_leave_options()
		else:
			game.mp.leave()
			open("main")
