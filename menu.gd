extends Control
# Every menu: a column down the left with the arena showing behind it. The arena and multiplayer pages
# put the player's own fighter down the right, with the way into the creator under it.

const Fighter := preload("res://fighter.gd")
const Forecast := preload("res://weather/forecast.gd")
const Watchers := preload("res://watchers.gd")
const BONE := Color(0.9, 0.93, 0.88)
const DIM := Color(0.56, 0.56, 0.6)
const ACID := Color(0.72, 1.0, 0.25)    # whatever you are about to press
const ARENA := Color(1.0, 0.16, 0.38)   # arenas and their pages
const INK := Color(0.018, 0.012, 0.024)
const WORLD := Color(0.72, 0.28, 1.0)   # open worlds
var pending_map := -1
var pictures := {}

func selection() -> int:
	return pending_map if MapCatalog.valid(pending_map) else game.arena_choice

func _picture(index: int) -> Texture2D:
	if not pictures.has(index):
		var path := MapCatalog.preview_of(index)
		pictures[index] = load(path) if not path.is_empty() and ResourceLoader.exists(path) else load("res://art/menu_city.jpg")
	return pictures[index]

var game
var page := ""
var note := ""
var heading := ""
var came_from := "main"
var creator_from := "main"  # the page the creator was opened from, to go back to
var keep_rooms := false      # coming back from the creator: the room browser is left as it was
var last_view := Vector2.ZERO
var capturing := ""
var room_input: LineEdit
var password_input: LineEdit
var room_list: VBoxContainer
var lister: HTTPRequest
var list_wait := 0.0
var typed_room := ""
var typed_password := ""
var new_map := -1         # what a room you make from the multiplayer page will play
var zombie_map_id := "vice_district"
var mp_kind := "arena"    # "arena" or "roam": which of the two multiplayer entries is open
var swarm_online := false # the SWARMS page: false under SINGLEPLAYER, true under MULTIPLAYER
var controls_tab := "keys"   # "keys" or "pad"
var capturing_pad := ""
var pending := {}         # a rebind waiting on what to do with the action that already held it
const JOURNEY := MapCatalog.JOURNEY   # Crawling Out of Hell: its own entry, never in a room
var last_rooms = null
var turntable: Node3D      # the character preview, while that page is open
var preview_parts := {}    # its joints, so the preview can breathe and wobble
var preview_walk := {}
var preview_action := "IDLE"
var preview_mode := "NEUTRAL"   # NEUTRAL (relaxed, no weapon), COMBAT (weapon stance), ANIMATION
var preview_time := 0.0
var creator_undo: Array = []
var creator_redo: Array = []
var show_surface := false
var preview_camera: Camera3D
var preview_yaw := 0.45
var preview_zoom := 1.0
var preview_bounds := AABB(Vector3(-0.35, 0, -0.2), Vector3(0.7, 1.9, 0.4))
var preview_points := PackedVector2Array()   # each vertex as (out from the turn axis, from the model's middle)
var preview_fit_size := Vector2.ZERO          # the panel shape the framing distance was worked out for
var preview_fit_distance := 4.0
var preview_view_size := Vector2.ZERO
var preview_mouse_mode_before_drag := Input.MOUSE_MODE_VISIBLE
var preview_drag := false
var preview_manual := false   # the player has taken the turn by hand; stop the idle spin
var preview_light := 0
var preview_lights: Array = []
var creator_tab := "body"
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
	if next_page.begins_with("options") and not page.begins_with("options"):
		came_from = page
	if next_page == "multiplayer" and page != "multiplayer":
		# Coming back from the creator keeps whatever the player had already typed and chosen.
		if not keep_rooms:
			new_map = -1
			last_rooms = null
		keep_rooms = false
	elif next_page != "character":
		keep_rooms = false
	if next_page == "main":
		pending_map = -1
	# Return to the live city only when the player enabled it.
	if next_page == "main" and game.menu_city and game.arena_choice != game.CITY and not game.mp.connected():
		game._set_arena(game.CITY)
	var scrolled := scroller.scroll_vertical if next_page == page and is_instance_valid(scroller) else 0
	page = next_page
	note = message
	heading = title
	capturing = ""
	if not next_page.begins_with("options_controls"):
		capturing_pad = ""
		pending = {}
	room_input = null
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_backdrop()
	match page:
		"main":
			_main_page()
			_watching_eye()
		"swarms": _swarms_page()
		"outbreak_modes": _outbreak_modes_page()
		"zombie": _zombie_page()
		"invasion": _invasion_page()
		"racing": _race_page()
		"race_results": _race_results_page()
		"play": _play_page()
		"multiplayer": _multiplayer_page()
		"options_sound": _sound_page()
		"options_graphics": _graphics_page()
		"options_controls": _controls_page()
		"loading": _loading_page()
		"exit": _exit_page()
		"character": _character_page()
		"pause": _pause_page()
		"finished": _finished_page()
		"match": _match_page()
	if not focused.is_empty():
		var again := find_child(focused, true, false)
		if again is Control:
			again.grab_focus()
	if scrolled > 0:
		scroller.set_deferred("scroll_vertical", scrolled)
	# The city flight shows behind every page of the front end, not behind the pause menu.
	if is_instance_valid(game.flyover):
		game.flyover.set_active(game.game_state == "title" and game.arena_choice == game.CITY and not page in ["pause", "finished", "match", "race_results"])

# For tests and screenshots: a page by name, with the choices that lead to it.
func open_named(name: String) -> void:
	match name:
		"multiplayer_arena":
			mp_kind = "arena"
			open("multiplayer")
		"multiplayer_roam":
			mp_kind = "roam"
			open("multiplayer")
		"multiplayer_city":
			mp_kind = "city"
			open("multiplayer")
		"singleplayer_city":
			_singleplayer_city()
		"multiplayer_race":
			mp_kind = "race"
			open("multiplayer")
		"multiplayer_coop":
			mp_kind = "coop"
			open("multiplayer")
		"singleplayer_arena":
			_singleplayer_arena()
		"singleplayer_jurassic":
			if game.mp.connected():
				game.mp.leave()
			game._choose_arena(MapCatalog.JURASSIC)
		"options_controls_pad":
			controls_tab = "pad"
			open("options_controls")
		_:
			open(name)

# ---------------------------------------------------------------- pieces

# How wide the left column is. Pages that show the fighter on the right take a little less room, and
# everything narrows together in a small window so the two never overlap.
func _left_width() -> float:
	if page.begins_with("options"):
		return 880.0
	if page in ["play", "multiplayer", "character"]:
		return clampf(size.x * 0.56, 400.0, 620.0)
	return 600.0

var still: TextureRect

# True while the front end is covered by the picture of the city rather than a live scene.
func still_showing() -> bool:
	return visible and is_instance_valid(still) and still.is_inside_tree()

func _backdrop() -> void:
	still = null
	var outbreak := page in ["outbreak_modes", "zombie"]
	if not outbreak and game.game_state == "title" and not game.menu_city and not page in ["play", "invasion", "pause", "finished", "match"] and DisplayServer.get_name() != "headless":
		still = TextureRect.new()
		still.texture = load("res://art/menu_city.jpg")
		still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(still)
	# The play page over a map that is chosen but not built yet (browsing never builds):
	# the map's own picture stands in for the live arena behind the shade.
	if DisplayServer.get_name() != "headless" and (outbreak or page == "invasion" or (page == "play" and (not is_world(selection()) or game.built_choice != selection()))):
		still = TextureRect.new()
		if outbreak:
			still.texture = _picture(MapCatalog.Z_HOG)
			still.modulate = Color(1.0, 0.78, 0.74)
		elif page == "play" and is_world(selection()) and MapCatalog.preview_of(selection()).is_empty():
			still.texture = load("res://art/menu_city.jpg")
		else:
			still.texture = _picture(MapCatalog.FOGBOUND if page == "invasion" else selection())
		still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		still.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(still)
		if page == "play" and not is_world(selection()):
			for step in [-1, 1]:
				_picture(_step_map(selection(), step))
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.22 if page == "main" or outbreak else (0.38 if is_instance_valid(game.flyover) and game.flyover.active else 0.62))
	add_child(shade)
	var width := _left_width()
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
	# A hint that runs the width of the page wraps instead of pushing the column wider than the panel
	# it scrolls in. A label inside a row keeps its one line: its row has its own columns to share.
	if parent == column:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	var back := _button(row, "‹", func(): change.call(-1), 30, 22)
	back.name = id + "_back"
	back.custom_minimum_size.x = 44
	var shown := _label(row, value, 19, color if enabled else DIM, true)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var forward := _button(row, "›", func(): change.call(1), 30, 22)
	forward.name = id + "_forward"
	forward.custom_minimum_size.x = 44
	back.disabled = not enabled
	forward.disabled = not enabled

func _slider(label: String, low: float, high: float, step: float, value: float, change: Callable) -> HSlider:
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
	return slider

# ---------------------------------------------------------------- arenas and open worlds

func is_world(index: int) -> bool:
	return MapCatalog.is_open_world(index)

func kind_color(world: bool) -> Color:
	return WORLD if world else ARENA

func kind_name(world: bool) -> String:
	return "OPEN WORLD" if world else "ARENA"

# The city is the open world; the climbs to the moon are the platformers.
func kind_of(index: int) -> String:
	return "PLATFORMER" if MapCatalog.is_platformer(index) else kind_name(is_world(index))

# Every map a page showing this one steps through.
func maps_like(index: int) -> Array:
	return [MapCatalog.METRO] if index == MapCatalog.METRO else maps_of(is_world(index))

func maps_of(world: bool) -> Array:
	# Journey is launched from its own entry and is not a place a room can be in.
	if world:
		return MapCatalog.worlds()
	return MapCatalog.arenas()

func map_info(index: int) -> Dictionary:
	if MapCatalog.valid(index):
		return {"name": MapCatalog.name_of(index), "about": MapCatalog.about_of(index)}
	return {"name": "%s %d" % [kind_of(index), index + 1], "about": ""}

# "OPEN WORLD  •  CITY TO MOON"
func map_label(index: int) -> String:
	return "%s  •  %s" % [kind_of(index), map_info(index).name]

# The next or previous map of the same kind.
func _step_map(index: int, step: int) -> int:
	var list := maps_like(index)
	return list[posmod(list.find(index) + step, list.size())]

# The next or previous arena the swarm knows, for co-op rooms.
func _step_inv_map(index: int, step: int) -> int:
	var list: Array = InvasionDirector.MAPS.keys()
	list.erase(MapCatalog.BAYOU)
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
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # never stretched taller than the card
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
	# Up to three lines of description, which is what the card has room for; never spilling below it.
	var text := _label(words, about, 12, DIM.lightened(0.2))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.max_lines_visible = 3
	text.add_theme_constant_override("line_spacing", -2)
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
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
			MapCatalog.METRO:  # a skyline, a viaduct with a train on it, the sea
				_box(0.0, 0.0, 1.0, 0.62, Color(0.36, 0.24, 0.34))
				draw_circle(Vector2(0.76, 0.40) * size, size.y * 0.13, Color(1.0, 0.72, 0.42))
				for i in 12:
					var high := 0.22 + fmod(i * 0.37, 0.34) + (0.22 if i == 5 else 0.0)
					_box(i * 0.083, 0.74 - high, 0.07, high, Color(0.13, 0.13, 0.20).lightened(fmod(i * 0.21, 0.12)))
					for j in 4: _box(i * 0.083 + 0.015 + (j % 2) * 0.03, 0.74 - high + 0.05 + (j / 2) * 0.09, 0.012, 0.035, Color(1.0, 0.82, 0.5))
				_box(0.0, 0.70, 1.0, 0.035, Color(0.5, 0.46, 0.44))
				for i in 9: _box(0.03 + i * 0.115, 0.735, 0.02, 0.12, Color(0.42, 0.38, 0.37))
				_box(0.28, 0.645, 0.34, 0.055, accent)
				_box(0.0, 0.855, 1.0, 0.145, Color(0.08, 0.34, 0.40))
			MapCatalog.CITY_TO_MOON, MapCatalog.OPEN_WORLD:  # the moon over the city, Hell under it
				_stars()
				draw_circle(Vector2(0.5, 0.13) * size, size.y * 0.09, Color(0.85, 0.85, 0.75))
				for i in 7:
					var x := 0.06 + i * 0.13
					var top := 0.38 + (i % 3) * 0.08
					_box(x, top, 0.1, 0.72 - top, Color(0.2, 0.16, 0.25))
					_box(x, top, 0.1, 0.03, accent if i % 2 == 0 else Color(0.2, 0.9, 0.9))
				_box(0.0, 0.86, 1.0, 0.14, Color(0.45, 0.06, 0.08))
				for i in 9:
					_box(0.03 + i * 0.11, 0.8 + (i % 2) * 0.03, 0.04, 0.08, Color(0.9, 0.25, 0.08))
				_line(0.5, 0.24, 0.5, 0.82, Color(accent, 0.8))
				_you(0.5, 0.56)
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

func _section(text: String, accent: Color) -> void:
	_gap(4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(16, 3)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	_label(row, text, 13, accent.lightened(0.15), true)

# One line of the main menu: the name, and in smaller type on the right what it is.
func _entry(text: String, about: String, action: Callable, accent: Color, enabled: bool = true) -> Button:
	var button := _button(column, text, action, 40, 21)
	button.disabled = not enabled
	for state in ["hover", "focus", "pressed"]:
		button.add_theme_stylebox_override(state, _lit(Color(accent, 0.2 if state != "pressed" else 0.36), accent))
	var tag := _label(button, about, 12, DIM if enabled else Color(DIM, 0.55), true)
	tag.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	tag.offset_left = -300
	tag.offset_right = -14
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button

# One row per mode: the name plays it alone, ONLINE beside it opens its rooms. The open world, the big
# city, stands under them on a card of its own.
func _main_page() -> void:
	_title("STOOGE WARS", 58, "", ARENA)
	if not note.is_empty():
		_label(column, note, 15, DIM)
	var journey := _entry("JOURNEY", "ALONE", func(): _launch("JOURNEY", _start_journey), ACID)
	journey.visible = false  # hidden from the menu (owner's call); its routing and code stay
	_section("MODES", ARENA)
	var first := _mode_row("ARENA", "AGAINST BOTS", _singleplayer_arena, func():
		mp_kind = "arena"
		open("multiplayer"))
	# Both Swarms buttons use the same size selection for solo games and rooms.
	_mode_row("SWARMS", "HOGS OR ALIENS", func():
		if game.mp.connected():
			game.mp.leave()
		swarm_online = false
		open("swarms"), func():
		swarm_online = true
		open("swarms"))
	_mode_row("RACING", "COMBAT  •  SEVEN TRACKS", func():
		if game.mp.connected():
			game.mp.leave()
		open("racing"), func():
		mp_kind = "race"
		open("multiplayer"))
	_mode_row("PLATFORMER", "UP AND DOWN FOREVER", _singleplayer_world, func():
		mp_kind = "roam"
		open("multiplayer"))
	_section("OPEN WORLD", WORLD)
	var world_row := HBoxContainer.new()
	world_row.add_theme_constant_override("separation", 6)
	column.add_child(world_row)
	var world := _card(world_row, "OPEN_WORLD", MapCatalog.METRO, "", MapCatalog.name_of(MapCatalog.METRO),
		"One huge city. Every district joined up, by road and by rail.", _singleplayer_city, 96)
	world.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_button(world_row, "OPEN_WORLD_ONLINE", 96, func():
		mp_kind = "city"
		open("multiplayer"), WORLD)
	_section("OPTIONS", DIM.lightened(0.2))
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 6)
	column.add_child(options)
	for entry in [["SOUND", "options_sound"], ["GRAPHICS", "options_graphics"], ["CONTROLS", "options_controls"]]:
		var target: String = entry[1]
		var b := _button(options, entry[0], func(): open(target), 36, 16)
		b.name = "OPT_" + entry[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var character := _button(options, "CHARACTER", func():
		creator_from = "main"
		open("character"), 36, 16)
	character.name = "CHARACTER"
	character.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not OS.has_feature("web"):
		_gap(4)
		var leave := _button(column, "EXIT", func(): open("exit"), 36, 16)
		leave.name = "EXIT"
	first.grab_focus()

# The square button at the end of a main menu row: the same thing, with other people.
func _online_button(parent: Control, id: String, height: float, action: Callable, accent: Color = ARENA) -> Button:
	var button := _button(parent, "ONLINE", action, height, 16)
	button.name = id
	button.custom_minimum_size.x = 112
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_stylebox_override("normal", _style(Color(accent, 0.09), Color(accent, 0.7)))
	for state in ["hover", "focus", "pressed"]:
		button.add_theme_stylebox_override(state, _lit(Color(accent, 0.2 if state != "pressed" else 0.36), accent))
	return button

func _mode_row(text: String, about: String, alone: Callable, online: Callable) -> Button:
	var button := _entry(text, about, alone, ACID)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	button.reparent(row, false)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 46
	_online_button(row, text + "_ONLINE", 46, online)
	return button

# SWARMS: the two wave modes. Alone, each opens its own setup; together, the room list for that mode.
func _swarms_page() -> void:
	_title("SWARMS", 54, "Together: one room, 1-6 players. Pick the swarm." if swarm_online else "Alone. Hold out for as long as you can.", ACID if not swarm_online else ARENA)
	var accent := ARENA if swarm_online else ACID
	var hordes := _entry("ZOMBIE HOGPOCALYPSE", "UNDEAD", func(): open("outbreak_modes"), accent)
	hordes.name = "HORDES_ONLINE" if swarm_online else "HOGPOCALYPSE"
	var aliens := _entry("INVASION", "ALIENS", func():
		if swarm_online:
			if new_map == MapCatalog.BAYOU:
				new_map = -1
			mp_kind = "coop"
			open("multiplayer")
		else:
			open("invasion"), accent)
	aliens.name = "CO-OP" if swarm_online else "INVASION"
	_gap(8)
	_button(column, "BACK", func(): open("main"), 36, 17)
	hordes.grab_focus()

func _outbreak_modes_page() -> void:
	var accent := ARENA if swarm_online else ACID
	_title("ZOMBIE HOGPOCALYPSE", 36, "Choose where to hold out.", accent)
	var level := _entry("SINGLE LEVEL", "SMALLER MAPS", _open_outbreak.bind("fogbound"), accent)
	level.name = "hog_level"
	_entry("HOGPOCALYPSE NOW", "OPEN WORLD", _open_outbreak.bind("hogpocalypse"), accent).name = "hog_world"
	_entry("STOOGE CITY", "DOWNTOWN, FALLEN", _open_outbreak.bind("stooge_city"), accent).name = "hog_city"
	_label(column, "Travel between Fogbound, Downtown and Bayou Butchery in one continuous world. Or go back to the big city, after the hogs did.", 16, BONE, true)
	_gap(8)
	_button(column, "BACK", func(): open("swarms"), 36, 17)
	level.grab_focus()

# The two worlds you explore list their own rooms; the single levels share one list.
func _hog_list(id: String) -> String: return id if id in ["hogpocalypse", "stooge_city"] else ""

func _open_outbreak(id: String) -> void:
	zombie_map_id = id
	if swarm_online:
		mp_kind = "zombie"
		open("multiplayer")
	else:
		open("zombie")

# Something over the city, looking at whoever is at the menu.
func _watching_eye() -> void:
	var side := 620.0
	var lid := Watchers.ScreenEye.new(side, Color(0.55, 0.95, 0.8), 0.82)
	lid.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	lid.offset_left = -side - 90.0
	lid.offset_right = -90.0
	lid.offset_top = -side * 0.62
	lid.offset_bottom = side * 0.38
	lid.wait = 1.2
	add_child(lid)

# The creator: gender first, then a tab per part of the character, with the fighter turning on the
# right and saved as you go. DONE goes back to whichever page opened it.
func _character_page() -> void:
	_title("CHARACTER", 46, "Build them. Nothing here changes how they play.", ARENA)
	# A look loaded from an older save, or set by a test, may still be six or seven values.
	game.settings.look = Fighter.clean(game.settings.look)
	var look: Array = game.settings.look
	# GENDER is the first decision, and it keeps everything else so a player can compare.
	_label(column, "GENDER", 13, DIM, true)
	var gender_row := HBoxContainer.new()
	gender_row.add_theme_constant_override("separation", 6)
	column.add_child(gender_row)
	for entry in [[true, "FEMALE"], [false, "MALE"]]:
		var want_female: bool = entry[0]
		var label: String = entry[1]
		var button := _button(gender_row, label, func():
			game.settings.look = Fighter.with_gender(game.settings.look, want_female)
			game.settings.save()
			open("character"), 38, 17)
		button.name = "gender_" + label.to_lower()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if Fighter.is_female(look) == want_female:
			for state in ["normal", "hover", "focus", "pressed"]:
				button.add_theme_stylebox_override(state, _style(Color(ARENA, 0.42), Color.WHITE, 8))
	_label(column, "%s  •  %s" % [Fighter.gender_name(look), Fighter.option_name(0, look[0])], 14, DIM)
	_creator_tabs()
	_creator_history_bar()
	_gap(4)
	match creator_tab:
		"body": _creator_body(look)
		"species": _creator_species(look)
		"head": _creator_head(look)
		"wardrobe": _creator_wardrobe(look)
		"saved": _creator_saved(look)
	_gap(6)
	# SURPRISE ME sits under the fighter on the right, the same button the arena and lobby pages show.
	var done := _primary("DONE", func(): open(creator_from))
	done.name = "DONE"
	var first: Button = find_child("body_forward", true, false)
	if first != null:
		first.grab_focus()
	_fighter_panel(false, true)

func _creator_tabs() -> void:
	var row := GridContainer.new()
	row.columns = 5
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	column.add_child(row)
	for entry in [["BODY", "body"], ["SPECIES", "species"], ["HEAD", "head"], ["OUTFIT", "wardrobe"], ["SAVED", "saved"]]:
		var tab_id: String = entry[1]
		var button := _button(row, entry[0], func():
			scroller.scroll_vertical = 0
			creator_tab = tab_id
			open("character"), 30, 11)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.clip_text = true
		button.add_theme_stylebox_override("hover", _style(Color(1, 1, 1, 0.14), BONE))
		if creator_tab == tab_id:
			for state in ["normal", "hover", "focus", "pressed"]:
				button.add_theme_stylebox_override(state, _style(Color(ACID, 0.36), Color.WHITE, 6))

# One row for a slot that steps one option at a time.
func _creator_choice(slot: int, label: String, colour: Color = BONE, enabled: bool = true) -> void:
	var shown := Fighter.option_name(slot, game.settings.look[slot])
	_choice(Fighter.KEYS[slot], label, shown, func(step):
		var limits: Array = Fighter.counts()
		game.settings.look[slot] = posmod(game.settings.look[slot] + step, limits[slot])
		game.settings.save()
		open("character"), enabled, colour if colour.get_luminance() > 0.62 else BONE)

# A body or face choice that also makes sure the rest of the look can draw it.
func _creator_body(look: Array) -> void:
	var female: bool = Fighter.is_female(look)
	_choice("body", "BODY", Fighter.option_name(0, look[0]), func(step):
		var wanted: bool = Fighter.is_female(game.settings.look)
		var list: Array = [5, 6, 7, 8, 9] if wanted else [0, 1, 2, 3, 4]
		var at: int = list.find(game.settings.look[0])
		at = 0 if at < 0 else at
		game.settings.look[0] = list[posmod(at + step, list.size())]
		game.settings.save()
		open("character"))
	_creator_choice(6, "FIGURE", BONE, female)
	_creator_physics(look)
	if not female:
		_label(column, "MATERIALS", 13, ACID, true)
		_creator_colour(3, 56, "SUIT", Fighter.COLOURS)
		_creator_colour(4, 57, "ARMOUR", Fighter.COLOURS)
		_creator_colour(5, 66, "GLOW", Fighter.GLOWS)
		_creator_proportion(68, "GLOW EMISSION")
	if female:
		_label(column, "CHEST", 13, ACID, true)
		_creator_proportion(24, "BUST")
		for slot in range(37, 42):
			_creator_proportion(slot, ["PROJECTION", "SPACING", "FULLNESS", "POSITION", "FIRMNESS"][slot - 37])
		_button(column, ("- " if show_surface else "+ ") + "ADVANCED DETAIL", func():
			show_surface = not show_surface
			open("character"), 28, 13)
		if show_surface:
			if look[16] in [9, 11]:
				_creator_choice(71, "CHEST CHAIN")
				if look[71] or (look[16] == 11 and look[49]):
					_creator_colour(-1, 67, "JEWELLERY", Fighter.COLOURS, Color("d5deea"))
					_creator_proportion(95, "JEWEL SIZE")
					_creator_choice(96, "METAL")
				if look[71]:
					_creator_proportion(72, "CHAIN LENGTH")
			if look[16] == 11:
				_creator_proportion(44, "AREOLA SIZE")
				_creator_choice(45, "SHAPE")
				_creator_proportion(46, "NIPPLE SIZE")
				_creator_proportion(47, "RELIEF")
				_creator_choice(48, "PIGMENT")
				_creator_choice(49, "PIERCING")
			else:
				_label(column, "Choose a BARE top in Wardrobe for surface details.", 13, DIM)
	_label(column, "SILHOUETTE", 13, DIM, true)
	var silhouettes := GridContainer.new()
	silhouettes.columns = 4
	silhouettes.add_theme_constant_override("h_separation", 4)
	silhouettes.add_theme_constant_override("v_separation", 4)
	column.add_child(silhouettes)
	for i in Fighter.FIGURES.size():
		var figure_index: int = i
		var button := _button(silhouettes, Fighter.FIGURES[i], func():
			_push_undo()
			game.settings.look[6] = figure_index
			for slot in range(24, 32):
				game.settings.look[slot] = 4
			for slot in range(97, 105):
				if slot < game.settings.look.size():
					game.settings.look[slot] = 0
			for slot in range(37, 42):
				game.settings.look[slot] = 4
			game.settings.save()
			open("character"), 27, 11)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.clip_text = true
		button.disabled = not female
		if look[6] == i:
			button.add_theme_stylebox_override("normal", _style(Color(ACID, 0.36), ACID, 5))
	_label(column, "PROPORTIONS", 13, DIM, true)
	_creator_proportion(25, "WAIST", female)
	_creator_proportion(26, "HIPS", female)
	_creator_proportion(27, "GLUTES", female)
	_creator_proportion(28, "THIGHS", female)
	_creator_proportion(29, "HEIGHT")
	_creator_proportion(30, "SHOULDERS")
	_creator_proportion(31, "MUSCLE")
	_label(column, "The figure is a preset; the sliders then shape it. TINY to MAX.", 13, DIM)
	_label(column, "Height stays inside the walk cycle; the hit capsule never changes.", 13, DIM)

func _creator_history_bar() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	column.add_child(bar)
	var undo_btn := _button(bar, "UNDO", func(): _undo_look(), 26, 11)
	undo_btn.name = "creator_undo"
	undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	undo_btn.disabled = creator_undo.is_empty()
	var redo_btn := _button(bar, "REDO", func(): _redo_look(), 26, 11)
	redo_btn.name = "creator_redo"
	redo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	redo_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	redo_btn.disabled = creator_redo.is_empty()
	if creator_tab in ["body", "species", "head", "wardrobe"]:
		var reset_btn := _button(bar, "RESET TAB", func(): _reset_creator_tab(), 26, 11)
		reset_btn.name = "creator_reset_tab"
		reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reset_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER

func _push_undo() -> void:
	var snap: Array = Fighter.clean(game.settings.look).duplicate()
	if not creator_undo.is_empty() and creator_undo.back() == snap:
		return
	creator_undo.append(snap)
	if creator_undo.size() > 40:
		creator_undo.pop_front()
	creator_redo.clear()

func _undo_look() -> void:
	if creator_undo.is_empty():
		return
	creator_redo.append(Fighter.clean(game.settings.look).duplicate())
	game.settings.look = creator_undo.pop_back()
	game.settings.save()
	open("character")

func _redo_look() -> void:
	if creator_redo.is_empty():
		return
	creator_undo.append(Fighter.clean(game.settings.look).duplicate())
	game.settings.look = creator_redo.pop_back()
	game.settings.save()
	open("character")

func _reset_creator_tab() -> void:
	var def := Fighter.default_look()
	var s: Array = Fighter.clean(game.settings.look)
	_push_undo()
	match creator_tab:
		"body":
			s[6] = def[6]
			for slot in range(24, 33): s[slot] = def[slot]
			for slot in range(37, 44): s[slot] = def[slot]
			for slot in range(97, 105): s[slot] = def[slot]
		"species":
			for slot in [22, 23, 33, 34, 35, 36, 61, 86, 87, 88, 89, 90, 91, 92]:
				s[slot] = def[slot]
		"head":
			for slot in [8, 9, 10, 11, 12, 13, 14, 15, 20, 62, 63, 64, 65, 69]:
				s[slot] = def[slot]
			for slot in range(76, 86): s[slot] = def[slot]
		"wardrobe":
			for slot in [16, 17, 18, 19, 21, 51, 52, 53, 54, 55, 58, 59, 60, 70, 71, 72, 73, 74, 75, 93, 94]:
				s[slot] = def[slot]
	game.settings.look = Fighter.clean(s)
	game.settings.save()
	open("character")

func _creator_proportion(slot: int, label: String, enabled: bool = true) -> void:
	if not enabled:
		_label(column, label + "  —", 14, Color(DIM, 0.6))
		return
	# Core body proportion sliders (24..31) use smooth 1% fine steps backed by append-only slots 97..104.
	if slot >= 24 and slot <= 31:
		var fine_slot := 97 + (slot - 24)
		var look: Array = game.settings.look
		var cur_pct := roundf(Fighter._slider_t(look, slot, fine_slot) * 100.0)
		var slider := _slider(label, 0, 100, 1, cur_pct, func(value: float):
			var pct := clampi(roundi(value), 0, 100)
			game.settings.look[fine_slot] = pct + 1
			game.settings.look[slot] = clampi(roundi(float(pct) / 100.0 * 8.0), 0, 8)
			_refresh_preview())
		slider.editable = true
		slider.drag_started.connect(func(): _push_undo())
		slider.name = Fighter.KEYS[slot] + "_slider"
		return
	var slider := _slider(label, 0, 8, 1, game.settings.look[slot], func(value: float):
		game.settings.look[slot] = int(value)
		_refresh_preview())
	slider.editable = true
	slider.drag_started.connect(func(): _push_undo())
	slider.name = Fighter.KEYS[slot] + "_slider"

# Keep slider, swatch, hex and the mounted preview in sync during a drag.
var editing_colour := -1
var colour_work := {}
var colour_swatch: ColorRect = null
var colour_hex: LineEdit = null

func _creator_colour(pal_slot: int, custom_slot: int, label: String, palette: Array, fallback := Color(0.82, 0.84, 0.88)) -> void:
	var look: Array = game.settings.look
	var base: Color = palette[look[pal_slot]][1] if pal_slot >= 0 else fallback
	var cur: Color = Fighter.custom_colour(look, custom_slot, base)
	colour_work[custom_slot] = cur
	var is_custom: bool = look[custom_slot] > 0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	column.add_child(row)
	var name_label := _label(row, label, 15, DIM, true)
	name_label.custom_minimum_size.x = 150
	var shown := _label(row, "CUSTOM" if is_custom else (palette[look[pal_slot]][0] if pal_slot >= 0 else "DEFAULT"), 17, BONE, true)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var swatch := ColorRect.new()
	swatch.name = Fighter.KEYS[custom_slot] + "_swatch"
	swatch.color = cur
	swatch.custom_minimum_size = Vector2(36, 20)
	row.add_child(swatch)
	if pal_slot >= 0:
		var step_preset := func(step: int):
			var s: Array = game.settings.look
			s[pal_slot] = posmod(s[pal_slot] + step, palette.size())
			s[custom_slot] = 0
			game.settings.save()
			open("character")
		var back := _button(row, "‹", func(): step_preset.call(-1), 30, 22)
		back.name = Fighter.KEYS[pal_slot] + "_back"
		var fwd := _button(row, "›", func(): step_preset.call(1), 30, 22)
		fwd.name = Fighter.KEYS[pal_slot] + "_forward"
	var hsv_btn := _button(row, "HSV", func():
		editing_colour = custom_slot if editing_colour != custom_slot else -1
		open("character"), 30, 13)
	hsv_btn.name = Fighter.KEYS[custom_slot] + "_hsv"
	if editing_colour == custom_slot:
		colour_swatch = swatch
		var work: Color = colour_work.get(custom_slot, cur)
		var commit := func():
			game.settings.look[custom_slot] = Fighter.pack_colour(colour_work[custom_slot])
			game.settings.save()
			_refresh_preview()
		var tracks := []
		var redraw := func(c: Color):
			for item in tracks:
				var gradient := Gradient.new()
				gradient.colors = PackedColorArray([Color.from_hsv(c.h, 0, c.v), Color.from_hsv(c.h, 1, c.v)])
				if item[0] == "HUE":
					gradient.colors = PackedColorArray([Color.RED, Color.YELLOW, Color.GREEN, Color.CYAN, Color.BLUE, Color.MAGENTA, Color.RED])
					gradient.offsets = PackedFloat32Array([0, 1.0/6, 2.0/6, 0.5, 4.0/6, 5.0/6, 1])
				elif item[0] == "VAL":
					gradient.colors = PackedColorArray([Color.BLACK, Color.from_hsv(c.h, c.s, 1)])
				item[1].gradient = gradient
		var mk_slider := func(slabel: String, hi: float, val: float, apply: Callable) -> HSlider:
			var srow := HBoxContainer.new()
			column.add_child(srow)
			var lab := _label(srow, slabel, 14, DIM, true)
			lab.custom_minimum_size.x = 60
			var sl := HSlider.new()
			sl.min_value = 0.0
			sl.max_value = hi
			sl.step = 1.0
			sl.value = val
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			srow.add_child(sl)
			var texture := GradientTexture1D.new()
			tracks.append([slabel, texture])
			var track := StyleBoxTexture.new()
			track.texture = texture
			track.content_margin_top = 4
			track.content_margin_bottom = 4
			sl.add_theme_stylebox_override("slider", track)
			redraw.call(work)
			var pct := _label(srow, "%d" % int(val), 13, BONE)
			pct.custom_minimum_size.x = 40
			sl.value_changed.connect(func(v: float):
				pct.text = "%d" % int(v)
				apply.call(v)
				var w: Color = colour_work[custom_slot]
				redraw.call(w)
				game.settings.look[custom_slot] = Fighter.pack_colour(w)
				_refresh_preview()
				if is_instance_valid(swatch):
					swatch.color = w
				if is_instance_valid(colour_hex):
					colour_hex.text = "#" + w.to_html(false))
			sl.drag_ended.connect(func(_changed: bool): commit.call())
			return sl
		mk_slider.call("HUE", 360.0, work.h * 360.0, func(v: float):
			var w: Color = colour_work[custom_slot]
			colour_work[custom_slot] = Color.from_hsv(v / 360.0, w.s, w.v))
		mk_slider.call("SAT", 100.0, work.s * 100.0, func(v: float):
			var w2: Color = colour_work[custom_slot]
			colour_work[custom_slot] = Color.from_hsv(w2.h, v / 100.0, w2.v))
		mk_slider.call("VAL", 100.0, work.v * 100.0, func(v: float):
			var w3: Color = colour_work[custom_slot]
			colour_work[custom_slot] = Color.from_hsv(w3.h, w3.s, v / 100.0))
		var hex_row := HBoxContainer.new()
		column.add_child(hex_row)
		_label(hex_row, "HEX", 14, DIM, true).custom_minimum_size.x = 60
		var hex := LineEdit.new()
		hex.name = Fighter.KEYS[custom_slot] + "_hex"
		hex.text = "#" + work.to_html(false)
		hex.custom_minimum_size.x = 110
		hex_row.add_child(hex)
		colour_hex = hex
		hex.text_submitted.connect(func(txt: String):
			if not Color.html_is_valid(txt.strip_edges()):
				return
			var c := Color.html(txt.strip_edges())
			if c != Color(0, 0, 0, 0) or txt.strip_edges() in ["000000", "#000000"]:
				colour_work[custom_slot] = Color(c.r, c.g, c.b)
				commit.call()
				open("character"))
		var reset_btn := _button(hex_row, "RESET", func():
			game.settings.look[custom_slot] = 0
			game.settings.save()
			open("character"), 30, 13)
		reset_btn.name = Fighter.KEYS[custom_slot] + "_reset"

var forgetting := -1   # the saved design whose DELETE was pressed once

# Designs you keep: save what you are wearing, put an old one back on, or throw one away.
func _creator_saved(look: Array) -> void:
	_label(column, "SAVE THIS CHARACTER", 13, ACID, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	var field := LineEdit.new()
	field.name = "design_name"
	field.placeholder_text = "NAME THIS DESIGN"
	field.max_length = 16
	field.custom_minimum_size.y = 40
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 17)
	field.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.07), DIM))
	field.add_theme_stylebox_override("focus", _lit(Color(ACID, 0.08), ACID))
	row.add_child(field)
	var keep := func() -> void:
		forgetting = -1
		var full: bool = not game.settings.keep_character(field.text)
		open("character", "That's %d saved. Delete one to make room." % game.settings.MAX_CHARACTERS if full else "")
	field.text_submitted.connect(func(_text: String): keep.call())
	_button(row, "SAVE", keep, 40, 17).name = "design_save"
	if not note.is_empty():
		_label(column, note, 14, BONE)
	_label(column, "YOUR CHARACTERS" if not game.settings.characters.is_empty() else "Nothing saved yet.", 13, DIM, true)
	for i in game.settings.characters.size():
		var entry: Dictionary = game.settings.characters[i]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		column.add_child(line)
		var worn: bool = entry.look == look
		var wear := _button(line, "%s%s" % [entry.name, "  •  WEARING" if worn else ""], func():
			forgetting = -1
			game.settings.wear_character(i)
			open("character"), 38, 16)
		wear.name = "design_wear_%d" % i
		wear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wear.clip_text = true
		if worn:
			wear.add_theme_stylebox_override("normal", _style(Color(ACID, 0.3), ACID, 6))
		var gone := _button(line, "SURE?" if forgetting == i else "DELETE", func():
			if forgetting == i:
				forgetting = -1
				game.settings.forget_character(i)
			else:
				forgetting = i
			open("character"), 38, 14)
		gone.name = "design_delete_%d" % i

func _creator_species(look: Array) -> void:
	_label(column, "SKIN & INK", 13, ACID, true)
	_creator_colour(22, 61, "SKIN", Fighter.SKINS)
	_creator_choice(23, "MARKINGS", Fighter.SKINS[look[22]][1].lightened(0.15))
	if look[23] and Fighter.is_female(look):
		_creator_choice(92, "PLACEMENT")
		_creator_colour(-1, 86, "INK", Fighter.COLOURS, Color("321735"))
		_creator_proportion(87, "OPACITY")
		_creator_proportion(88, "PATTERN SCALE")
		_creator_proportion(89, "INTENSITY")
		_creator_proportion(91, "INK EMISSION")
		if look[91] or look[23] == 3:
			_creator_colour(-1, 90, "INK GLOW", Fighter.COLOURS, Color("32e3fc"))
	_label(column, "FEATURES", 13, ACID, true)
	_creator_choice(33, "EARS", Fighter.SKINS[look[22]][1].lightened(0.15))
	_creator_choice(34, "TAIL", Fighter.HAIR_COLOURS[look[9]][1].lightened(0.15))
	_creator_choice(35, "HORNS", Color(0.86, 0.8, 0.68))
	_label(column, "DETAILS", 13, ACID, true)
	var whiskers := CheckButton.new()
	whiskers.name = "whiskers_toggle"
	whiskers.text = "Whiskers"
	whiskers.button_pressed = look[36] == 1
	whiskers.toggled.connect(func(on: bool):
		game.settings.look[36] = int(on)
		game.settings.save()
		_refresh_preview())
	column.add_child(whiskers)

func _creator_head(look: Array) -> void:
	_label(column, "HAIR", 13, ACID, true)
	_choice("hair", "HAIR", Fighter.option_name(8, look[8]), func(step):
		var s: Array = game.settings.look
		s[8] = posmod(s[8] + step, Fighter.HAIRS.size())
		# A separate hairstyle replaces the hair a face head already carries.
		if s[8] != 0 and s[1] in [9, 10, 11, 12]:
			s[1] = 13
		game.settings.save()
		open("character"))
	_creator_colour(9, 62, "HAIR COLOUR", Fighter.HAIR_COLOURS)
	_creator_colour(10, 63, "HIGHLIGHT", Fighter.HAIR_COLOURS)
	_label(column, "FACE", 13, ACID, true)
	_creator_colour(11, 64, "EYE COLOUR", Fighter.EYE_COLOURS)
	_creator_choice(12, "EYE SHAPE")
	_creator_choice(13, "EXPRESSION", Color(1.0, 0.55, 0.7))
	if Fighter.is_feminine(game.settings.look[0]):
		_creator_choice(76, "FACE STYLE")
		for slot in range(77, 86):
			_creator_proportion(slot, Fighter.KEYS[slot].replace("_", " ").to_upper())
	_creator_choice(69, "PERSONALITY", Color(1.0, 0.75, 0.45))
	_label(column, "In play the face reacts by personality; this tab holds the manual expression.", 13, DIM)
	_creator_choice(14, "MAKEUP", Color(0.9, 0.5, 0.8))
	_creator_colour(15, 65, "LIP COLOUR", Fighter.LIP_COLOURS)
	_label(column, "HEADWEAR", 13, ACID, true)
	_creator_choice(1, "HEAD STYLE")
	_creator_choice(20, "HEAD ACCESSORY")
	if look[1] not in [5, 9, 10, 12, 13]:
		_label(column, "Select FACE under HEAD STYLE to uncover the face.", 13, BONE)

var wardrobe_open := {}

func _wardrobe_section(title: String, key: String) -> bool:
	var open_now: bool = wardrobe_open.get(key, true)
	var btn := _button(column, ("- " if open_now else "+ ") + title, func():
		wardrobe_open[key] = not open_now
		open("character"), 30, 13)
	btn.name = "wardrobe_section_" + key
	return open_now

func _creator_wardrobe(look: Array) -> void:
	if not Fighter.is_female(look):
		_label(column, "Masculine bodies keep their built-in kit. Armour colours live under BODY; these attachments still apply.", 13, Color(1.0, 0.6, 0.35))
		_creator_choice(2, "BACK")
		_creator_choice(21, "NECK ACCESSORY")
		if look[21] in [1, 5, 6, 8, 9, 10]:
			_creator_colour(-1, 93, "STRAP", Fighter.COLOURS, Color("191722"))
			_creator_colour(-1, 94, "HARDWARE", Fighter.COLOURS, Color("ccd5e2"))
		if look[21] == 7:
			_creator_colour(-1, 67, "NECKLACE", Fighter.COLOURS, Color(0.82, 0.84, 0.88))
		return
	_label(column, "OUTFIT", 13, DIM, true)
	var presets := [
		["GLAMOUR", {16: 3, 17: 2, 18: 2, 19: 2, 20: 0, 21: 3}],
		["CYBERPUNK", {16: 5, 17: 3, 18: 4, 19: 3, 20: 5, 21: 1}],
		["FANTASY", {16: 3, 17: 7, 18: 3, 19: 0, 20: 6, 21: 3}],
		["CASUAL", {16: 4, 17: 3, 18: 4, 19: 4, 20: 7, 21: 4}],
		["FELINE", {16: 9, 17: 1, 18: 3, 19: 0, 20: 1, 21: 2}],
		["LINGERIE", {16: 10, 17: 1, 18: 2, 19: 1, 20: 0, 21: 1}],
		["NAKED", {16: 11, 17: 8, 18: 5, 19: 0, 20: 0, 21: 0}],
		["Y2K CLUB", {16: 4, 17: 9, 18: 2, 19: 2, 51: 3, 52: 3, 53: 2, 54: 0, 70: 2}],
		["GOTH LATEX", {16: 13, 17: 12, 18: 3, 19: 2, 21: 5, 53: 5, 54: 5}],
	]
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	column.add_child(grid)
	for entry in presets:
		var preset: Dictionary = entry[1]
		var button := _button(grid, entry[0], func():
			var s: Array = game.settings.look
			for k in preset:
				s[int(k)] = preset[k]
			game.settings.save()
			open("character"), 28, 12)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.clip_text = true
	if Fighter.is_female(look):
		_label(column, "Advanced details are in Body → ADVANCED DETAIL.", 13, DIM)
	var suit_now: Color = Fighter.custom_colour(look, 56, Fighter.COLOURS[look[3]][1])
	var trim_now: Color = Fighter.custom_colour(look, 57, Fighter.COLOURS[look[4]][1])
	if _wardrobe_section("UNDERGARMENTS", "under"):
		_creator_choice(51, "UNDER TOP")
		_creator_choice(52, "UNDER BOTTOM")
		if look[52]:
			_creator_proportion(73, "UNDER RISE")
			_creator_proportion(74, "STRAP WIDTH")
			_creator_proportion(75, "STRAP POSITION")
		if look[51] or look[52]:
			_creator_colour(-1, 60, "UNDER COLOUR", Fighter.COLOURS, suit_now.darkened(0.15))
		_label(column, "Straps and waistbands show where the outer piece is low or revealing.", 13, DIM)
	if _wardrobe_section("TOPS", "tops"):
		_creator_choice(16, "TOP", Fighter.COLOURS[look[3]][1].lightened(0.2))
		if look[16] == 9 and look[21] not in [1, 5, 6, 8, 9, 10]:
			_creator_colour(-1, 94, "HARDWARE", Fighter.COLOURS, Color("ccd5e2"))
		if look[16] != 11:
			_creator_choice(53, "FABRIC")
			_creator_colour(-1, 58, "TOP COLOUR", Fighter.COLOURS, suit_now)
	if _wardrobe_section("BOTTOMS", "bottoms"):
		_creator_choice(17, "BOTTOM", Fighter.COLOURS[look[3]][1].lightened(0.2))
		if look[17] != 8:
			_creator_choice(54, "FABRIC")
			_creator_colour(-1, 59, "BOTTOM COLOUR", Fighter.COLOURS, suit_now)
			_creator_proportion(70, "WAIST HEIGHT")
	if _wardrobe_section("FOOTWEAR", "footwear"):
		_creator_choice(18, "FOOTWEAR", Fighter.COLOURS[look[4]][1].lightened(0.2))
	if _wardrobe_section("LEGWEAR", "legwear"):
		_creator_choice(19, "LEGWEAR", Fighter.COLOURS[look[4]][1].lightened(0.2))
	if _wardrobe_section("NECK ACCESSORIES", "neck"):
		_creator_choice(21, "NECK ACCESSORY")
		if look[21] in [1, 5, 6, 8, 9, 10]:
			_creator_colour(-1, 93, "STRAP", Fighter.COLOURS, Color("191722"))
			_creator_colour(-1, 94, "HARDWARE", Fighter.COLOURS, Color("ccd5e2"))
		if look[21] == 7:
			_creator_colour(-1, 67, "NECKLACE", Fighter.COLOURS, Color(0.82, 0.84, 0.88))
	if _wardrobe_section("MATERIALS", "materials"):
		if look[51] or look[52]:
			_creator_choice(55, "UNDER FABRIC")
		_creator_choice(2, "BACK")
		_creator_colour(3, 56, "SUIT", Fighter.COLOURS)
		_creator_colour(4, 57, "ARMOUR", Fighter.COLOURS)
		_creator_colour(5, 66, "GLOW", Fighter.GLOWS)
		_creator_proportion(68, "GLOW EMISSION")
		_label(column, "SUIT and ARMOUR are the base cloth colours; TOP/BOTTOM/UNDER override their layer. GLOW is the lit trim.", 13, DIM)
	var toggle := _button(column, "ADULT DETAIL   " + ("ON" if game.settings.adult_detail else "OFF"), func():
		game.settings.adult_detail = not game.settings.adult_detail
		game.settings.save()
		open("character"), 32, 14)
	toggle.name = "adult_detail"
	_label(column, "BARE on top and bottom is the naked option. Every piece is separate.", 13, DIM)

func _creator_physics(look: Array) -> void:
	_label(column, "SECONDARY MOTION", 13, ACID, true)
	var bounce := _slider("BOUNCE", 0, 8, 1, look[32], func(value: float):
		game.settings.look[32] = int(value)
		Fighter.set_motion(preview_parts, int(value)))
	bounce.name = "bounce_slider"
	if Fighter.is_female(look):
		for slot in [42, 43]:
			var control: int = slot
			var slider := _slider("STIFFNESS" if slot == 42 else "DAMPING", 0, 8, 1, look[slot], func(value: float):
				game.settings.look[control] = int(value)
				preview_parts.anatomy.get_meta("motion").configure(game.settings.look))
			slider.name = Fighter.KEYS[slot] + "_slider"
	var row := GridContainer.new()
	row.columns = 4
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	column.add_child(row)
	var group := ButtonGroup.new()
	for action in ["IDLE", "WALK", "RUN", "SPRINT", "JUMP", "LAND", "TURN"]:
		var mode: String = action
		var button := _button(row, mode, func():
			preview_mode = "ANIMATION"
			preview_action = mode
			preview_time = 0.0, 28, 11)
		button.name = "preview_" + mode
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.clip_text = true
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = mode == preview_action
		button.add_theme_stylebox_override("pressed", _style(Color(ACID, 0.36), ACID, 5))

func _animate_preview(delta: float) -> void:
	preview_time = fmod(preview_time + delta, 2.2)
	var velocity := Vector3.ZERO
	turntable.position.y = 0.0
	var is_neutral := preview_mode == "NEUTRAL"
	if preview_mode == "ANIMATION":
		match preview_action:
			"WALK": velocity.z = -3.0
			"RUN": velocity.z = -6.0
			"SPRINT": velocity.z = -game.SPRINT_SPEED
			"JUMP":
				var air_t: float = 2.0 * game.JUMP / game.GRAVITY
				if preview_time < air_t:
					velocity.y = game.JUMP - game.GRAVITY * preview_time
					turntable.position.y = 0.04 * preview_time * (game.JUMP - game.GRAVITY * preview_time * 0.5)
			"LAND":
				if preview_time < 0.35:
					velocity.y = -6.5
				else:
					velocity.y = 0.0
			"TURN":
				var angle := preview_time / 2.2 * TAU
				turntable.rotation.y = angle
				velocity.z = -4.2
	preview_walk["neutral_pose"] = is_neutral
	preview_walk["hold_expression"] = creator_tab == "head"
	Fighter.animate(preview_parts, preview_walk, turntable.basis.orthonormalized() * velocity, delta)

# Rebuilds only the fighter in the preview, so a slider can move without losing the drag.
func _refresh_preview() -> void:
	if not is_instance_valid(turntable):
		return
	for child in turntable.get_children():
		turntable.remove_child(child)
		child.queue_free()
	var shown_look := _shown_look()
	preview_parts = Fighter.build(turntable, shown_look, game.mp.material(Fighter.glow_of(shown_look), Fighter.emission_of(shown_look)), game.settings.adult_detail)
	_measure_preview()
	_place_preview_camera()


# The turning fighter, mounted into whatever holder a page gives it. One builder for both the creator and
# the panels on the match pages, so nobody is ever shown a second, different version of themselves.
func _mount_preview(holder: Control, interactive: bool = false, poses: bool = false) -> void:
	# A plain control with a screen on it, not a SubViewportContainer: that one reports its viewport's size
	# as its own minimum, so in a column that expands it grows a little every layout pass and pushes the
	# last row of the panel out of the window.
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	holder.add_child(view)
	var screen := TextureRect.new()
	screen.name = "fighter_screen"
	screen.texture = view.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(screen)
	var fit := func() -> void:
		var want := Vector2i(maxi(2, int(holder.size.x)), maxi(2, int(holder.size.y)))
		if view.size != want:
			view.size = want
			_place_preview_camera()
	fit.call()
	holder.resized.connect(fit)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.52, 0.52, 0.55)
	environment.ambient_light_energy = 0.95
	var holder_world := WorldEnvironment.new()
	holder_world.environment = environment
	view.add_child(holder_world)
	# A neutral studio backdrop, so a dark outfit and a pale skin tone both read against the page.
	var back_mesh := QuadMesh.new()
	# Large enough to fill the view at every zoom on every page; a small one showed as a card on the match pages.
	back_mesh.size = Vector2(14.0, 14.0)
	var back_material := StandardMaterial3D.new()
	back_material.albedo_color = Color(0.115, 0.12, 0.145)
	back_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var backdrop := MeshInstance3D.new()
	backdrop.mesh = back_mesh
	backdrop.material_override = back_material
	backdrop.position = Vector3(0, 1.15, 1.4)
	backdrop.rotation.y = PI
	view.add_child(backdrop)
	preview_lights = []
	for spec in [[Vector3(-0.7, -0.5, 0), 1.3, Color(1.0, 0.95, 0.88)],
		[Vector3(-0.2, 2.6, 0), 1.1, Color(0.8, 0.82, 0.95)],
		[Vector3(0.1, -0.4, 2.4), 0.7, Color(1.0, 0.35, 0.6)],
		[Vector3(0.1, -0.15, 0), 0.65, Color(1.0, 0.94, 0.9)]]:
		var light := DirectionalLight3D.new()
		light.rotation = spec[0]
		light.light_energy = spec[1]
		light.light_color = spec[2]
		view.add_child(light)
		preview_lights.append(light)
	_preview_lighting()
	var camera := Camera3D.new()
	camera.fov = 34.0
	view.add_child(camera)
	preview_camera = camera
	_place_preview_camera()
	turntable = Node3D.new()
	view.add_child(turntable)
	turntable.rotation.y = preview_yaw
	if not interactive:
		preview_walk = {}
	var shown_look := _shown_look()
	preview_parts = Fighter.build(turntable, shown_look, game.mp.material(Fighter.glow_of(shown_look), Fighter.emission_of(shown_look)), game.settings.adult_detail)
	# Measure the finished fighter once. It is rebuilt whenever the look changes (the page reopens), so
	# the camera can frame the real model rather than the standing default.
	_measure_preview()
	_place_preview_camera()
	if not interactive:
		return
	# The same showroom on every page: drag to turn it, wheel to zoom, and the hint line. Only the creator
	# adds its poses and camera views below (poses), since those belong to customizing.
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.gui_input.connect(_preview_input)
	var hint := _label(holder, "DRAG TO TURN   •   WHEEL TO ZOOM", 11, Color(BONE, 0.72), true)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.offset_top = 6
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not poses:
		return
	var mode_bar := HBoxContainer.new()
	mode_bar.add_theme_constant_override("separation", 3)
	mode_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	mode_bar.offset_left = 6
	mode_bar.offset_right = -6
	mode_bar.offset_top = -66
	mode_bar.offset_bottom = -36
	holder.add_child(mode_bar)
	var mode_group := ButtonGroup.new()
	for m_entry in [["NEUTRAL", "NEUTRAL"], ["COMBAT", "COMBAT"], ["MOTION", "ANIMATION"]]:
		var m_id: String = m_entry[1]
		var mb := _button(mode_bar, m_entry[0], func():
			preview_mode = m_id
			preview_time = 0.0
			if m_id == "ANIMATION" and preview_action == "IDLE":
				preview_action = "WALK", 26, 11)
		mb.name = "preview_mode_" + m_id.to_lower()
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		mb.toggle_mode = true
		mb.button_group = mode_group
		mb.button_pressed = preview_mode == m_id
		mb.add_theme_stylebox_override("pressed", _style(Color(ACID, 0.36), ACID, 5))
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 3)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_left = 6
	controls.offset_right = -6
	controls.offset_top = -34
	controls.offset_bottom = -4
	holder.add_child(controls)
	for entry in [["FRONT", 0.0], ["3/4", 0.55], ["SIDE", PI * 0.5], ["REAR", PI]]:
		var angle: float = entry[1]
		var choose := func() -> void:
			preview_yaw = angle
			preview_manual = true
		var b := _button(controls, entry[0], choose, 28, 11)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.clip_text = true
	_zoom_button(controls, "−", 0.12)
	_zoom_button(controls, "+", -0.12)
	var spin := _button(controls, "SPIN", func(): preview_manual = false, 28, 11)
	spin.alignment = HORIZONTAL_ALIGNMENT_CENTER
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var relight := func() -> void:
		preview_light = (preview_light + 1) % 3
		_preview_lighting()
	var light_button := _button(controls, "LIGHT", relight, 28, 11)
	light_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	light_button.alignment = HORIZONTAL_ALIGNMENT_CENTER

func _zoom_button(parent: Control, text: String, amount: float) -> void:
	var zoom := func() -> void:
		preview_zoom = clampf(preview_zoom + amount, 0.62, 1.55)
		preview_manual = true
		_place_preview_camera()
	var b := _button(parent, text, zoom, 28, 13)
	b.custom_minimum_size.x = 34
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER

func _place_preview_camera() -> void:
	# A page being rebuilt can resize the new holder while the previous page's camera is still the
	# only one on this menu, so the camera must be in the tree and have its own viewport before use.
	if not is_instance_valid(preview_camera) or not preview_camera.is_inside_tree():
		return
	var viewport := preview_camera.get_viewport()
	if viewport == null:
		return
	var center := preview_bounds.get_center()
	# The model spins around the turntable's vertical axis, so the camera frames that axis: the figure
	# stays the same size and in the same place at every angle, and nothing pokes out as it turns.
	center.x = 0.0
	center.z = 0.0
	var viewport_size := Vector2(viewport.get_visible_rect().size)
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = Vector2(1, 1)
	preview_view_size = viewport_size
	# A holder being laid out can be a pixel or two wide for a moment; frame for the first real size.
	if viewport_size.x >= 32.0 and viewport_size.y >= 32.0 and preview_fit_size != viewport_size:
		preview_fit_size = viewport_size
		preview_fit_distance = _preview_fit_distance(viewport_size)
	var distance := maxf(preview_fit_distance, 0.6) * preview_zoom
	preview_camera.position = center + Vector3(0, 0, -distance)
	preview_camera.look_at(center, Vector3.UP)

# The nearest distance at which every vertex of the fighter, turned to any angle, stays inside the part
# of the panel the hint line and the button row do not cover. Worked out once per panel shape.
func _preview_fit_distance(viewport_size: Vector2) -> float:
	var framed := Vector2(maxf(viewport_size.x - 28.0, 80.0), maxf(viewport_size.y - 118.0, 80.0))
	var vertical_fov := deg_to_rad(preview_camera.fov)
	var horizontal_fov := 2.0 * atan(tan(vertical_fov * 0.5) * viewport_size.x / viewport_size.y)
	var tan_v: float = maxf(tan(vertical_fov * 0.5) * framed.y / viewport_size.y, 0.01)
	var tan_h: float = maxf(tan(horizontal_fov * 0.5) * framed.x / viewport_size.x, 0.01)
	var clearance := 1.10   # clean air around head/ears/horns and footwear so nothing ever crops
	var need := 0.6
	for point in preview_points:
		# `point.x` is the vertex's distance out from the turn axis and `point.y` its distance above or
		# below the model's middle. Turned toward the camera the vertex is `x` closer, so the frame has
		# to start that much further back; turned sideways it is `x` off the axis.
		need = maxf(need, maxf(point.y * clearance / tan_v + point.x, point.x * clearance / tan_h))
	return need

func _measure_preview() -> void:
	# Every vertex of the built fighter, in the turntable's own space, as (distance out from the turn
	# axis, distance from the model's middle). The bounds and the framing both come from this one walk,
	# which only runs when the look is rebuilt, never per frame.
	preview_points = PackedVector2Array()
	preview_fit_size = Vector2.ZERO
	var bounds := AABB(Vector3(-0.35, 0.0, -0.2), Vector3(0.7, 1.9, 0.4))
	if not is_instance_valid(turntable):
		preview_bounds = bounds
		return
	var found := false
	var root_scale := turntable.scale
	var points := PackedVector2Array()
	for node in turntable.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var relative := mesh_node.transform
		var ancestor := mesh_node.get_parent()
		while ancestor != null and ancestor != turntable:
			relative = ancestor.transform * relative
			ancestor = ancestor.get_parent()
		for surface in mesh_node.mesh.get_surface_count():
			var arrays := mesh_node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var palette: Array[Transform3D] = []
			if mesh_node.skin != null and mesh_node.get_parent() is Skeleton3D:
				var skeleton := mesh_node.get_parent() as Skeleton3D
				for bind in mesh_node.skin.get_bind_count():
					var bone := mesh_node.skin.get_bind_bone(bind)
					palette.append(skeleton.get_bone_pose(bone) * mesh_node.skin.get_bind_pose(bind))
			var count := vertices.size()
			for i in range(0, count, maxi(1, count / 400)):
				var vertex := vertices[i]
				if not palette.is_empty():
					vertex = Vector3.ZERO
					for k in 4:
						var weight: float = arrays[Mesh.ARRAY_WEIGHTS][i * 4 + k]
						if weight > 0:
							vertex += (palette[arrays[Mesh.ARRAY_BONES][i * 4 + k]] * vertices[i]) * weight
				var point: Vector3 = relative * vertex
				point *= root_scale
				points.append(Vector2(sqrt(point.x * point.x + point.z * point.z), point.y))
				if not found:
					bounds = AABB(point, Vector3.ZERO)
					found = true
				else:
					bounds = bounds.expand(point)
	if found:
		preview_bounds = bounds
		var middle := bounds.get_center().y
		for point in points:
			preview_points.append(Vector2(point.x, absf(point.y - middle)))
	else:
		preview_bounds = AABB(Vector3(-0.35, 0.0, -0.2), Vector3(0.7, 1.9, 0.4))

func _preview_model_bounds() -> AABB:
	_measure_preview()
	return preview_bounds

func _stop_preview_drag() -> void:
	if not preview_drag:
		return
	preview_drag = false
	Input.mouse_mode = preview_mouse_mode_before_drag

func _preview_lighting() -> void:
	var moods := [[1.3, 1.1, 0.7, 0.65], [1.7, 0.7, 0.45, 0.4], [0.85, 0.95, 1.35, 0.8]]
	var energies: Array = moods[preview_light % moods.size()]
	for i in preview_lights.size():
		if is_instance_valid(preview_lights[i]):
			preview_lights[i].light_energy = energies[i] if i < energies.size() else 0.5

func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not preview_drag:
				preview_mouse_mode_before_drag = Input.mouse_mode
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				preview_drag = true
				preview_manual = true
			elif not event.pressed:
				_stop_preview_drag()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			preview_zoom = clampf(preview_zoom - 0.12, 0.62, 1.55)
			preview_manual = true
			_place_preview_camera()
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			preview_zoom = clampf(preview_zoom + 0.12, 0.62, 1.55)
			preview_manual = true
			_place_preview_camera()
			get_viewport().set_input_as_handled()
	# Captured motion is handled by _input so it continues outside the preview Control.


# The right-hand column of the arena and multiplayer pages: the player's own fighter, and the way in.
func _fighter_panel(with_actions: bool = true, interactive_preview: bool = true) -> void:
	var accent := ARENA if not is_world(selection()) else WORLD
	# A plate of shade behind it, fading out at the bottom, so the fighter reads against the lit city
	# instead of into it.
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	fade.colors = PackedColorArray([Color(INK, 0.62), Color(INK, 0.42), Color(INK, 0.0)])
	var shade := GradientTexture2D.new()
	shade.gradient = fade
	shade.fill_from = Vector2(0, 0)
	shade.fill_to = Vector2(0, 1)
	var plate := TextureRect.new()
	plate.texture = shade
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.offset_left = _left_width() + 2.0
	plate.offset_right = -8.0
	plate.offset_top = 0.0
	plate.offset_bottom = 0.0
	add_child(plate)
	var panel := VBoxContainer.new()
	panel.name = "fighter_panel"
	# Full-rect anchors, then absolute offsets: a right-edge anchor would make these negative offsets.
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = _left_width() + 10.0
	panel.offset_right = -20.0
	panel.offset_top = 26.0
	panel.offset_bottom = -22.0
	panel.add_theme_constant_override("separation", 6)
	add_child(panel)
	var heading := _label(panel, "YOUR FIGHTER", 22, BONE)
	heading.add_theme_font_override("font", slanted)
	heading.add_theme_color_override("font_shadow_color", Color(accent, 0.7))
	heading.add_theme_constant_override("shadow_offset_x", 2)
	heading.add_theme_constant_override("shadow_offset_y", 2)
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(120, 2)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.add_child(bar)
	if with_actions:
		_name_box(panel, accent)
	var holder := Control.new()
	holder.name = "fighter_view"
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size = Vector2(0, 200 if with_actions else 280)
	var look: Array = _shown_look()
	_label(panel, "%s  •  %s" % [Fighter.option_name(0, look[0]), Fighter.option_name(1, look[1])], 14, DIM.lightened(0.2), true)
	panel.add_child(holder)
	# The creator passes with_actions false: its poses and camera views are added, and no CUSTOMIZE button.
	_mount_preview(holder, interactive_preview, not with_actions)
	if with_actions and page == "play" and selection() == MapCatalog.JURASSIC and game.settings.park_role != 0:
		_label(panel, "ISLAND KIT    /    Select MY FIGHTER to customize", 14, DIM, true)
		return
	if with_actions:
		var customize := _button(panel, "CUSTOMIZE CHARACTER", func():
			creator_from = page
			keep_rooms = true
			open("character"), 48, 18)
		customize.name = "CUSTOMIZE"
		customize.add_theme_font_override("font", slanted)
		customize.add_theme_stylebox_override("normal", _style(Color(accent, 0.3), accent, 8))
		customize.add_theme_stylebox_override("hover", _lit(Color(accent, 0.55), Color.WHITE))
		customize.add_theme_stylebox_override("focus", _lit(Color(accent, 0.45), Color.WHITE))
		customize.add_theme_stylebox_override("pressed", _lit(Color(accent, 0.65), Color.WHITE))
	var surprise := _button(panel, "SURPRISE ME", func(): _surprise_me(not with_actions), 36, 16)
	surprise.name = "SURPRISE"
	surprise.alignment = HORIZONTAL_ALIGNMENT_CENTER
	surprise.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.05), Color(DIM, 0.5), 6))
	if with_actions:
		_label(panel, "Make them yours. Nothing about it changes how they play.", 12, DIM)

# SURPRISE ME: a random look, kept on the same gender. In the creator it can be undone, and it keeps the
# player's place in the creator; on the match pages it is a plain re-roll, as before.
func _surprise_me(creator: bool) -> void:
	if creator:
		_push_undo()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var made: Array = Fighter.random_look(rng)
	if creator:
		made = Fighter.with_gender(made, Fighter.is_female(game.settings.look))
	game.settings.look = made
	game.settings.save()
	if not creator:
		keep_rooms = true
	open(page)

# The name over your head, typed above your fighter and kept with the settings.
func _name_box(panel: Control, accent: Color) -> void:
	var field := LineEdit.new()
	field.name = "player_name"
	field.placeholder_text = "TYPE YOUR NAME"
	field.text = game.settings.player_name
	field.max_length = 16
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size.y = 42
	field.add_theme_font_override("font", slanted)
	field.add_theme_font_size_override("font_size", 20)
	field.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.07), Color(accent, 0.8)))
	field.add_theme_stylebox_override("focus", _lit(Color(accent, 0.16), accent))
	field.text_changed.connect(func(text: String) -> void:
		game.settings.player_name = game.settings.clean_name(text)
		game.settings.save())
	field.text_submitted.connect(func(_text: String) -> void: field.release_focus())
	panel.add_child(field)

func _exit_page() -> void:
	_title("LEAVE\nSTOOGE WARS?", 48, "", ARENA)
	_gap(8)
	var stay := _primary("STAY", func(): open("main"))
	_button(column, "EXIT TO DESKTOP", func(): get_tree().quit()).name = "QUIT_YES"
	stay.grab_focus()

func _loading_page() -> void:
	_title("LOADING", 56, heading, ACID)
	_label(column, "Building the place. A moment.", 16, DIM)

# Shows the loading page for a frame or two (the build can take a second), then does the thing.
func _launch(label: String, what: Callable) -> void:
	open("loading", "", label)
	await get_tree().process_frame
	await get_tree().process_frame
	what.call()

# Singleplayer Journey: the Hell campaign, alone, on the existing path (nothing of it is changed).
func _start_journey() -> void:
	if game.mp.connected():
		game.mp.leave()
	game.mp.bot_count = 0
	game._set_arena(JOURNEY)
	game._start_match()

func _invasion_page() -> void:
	var mp = game.mp
	_title("INVASION", 54, "SOLO SURVIVAL", ACID)
	_label(column, "Clear each wave. If you fall, you return after 30 seconds.", 16, DIM)
	_choice("inv_difficulty", "DIFFICULTY", ["STANDARD", "HARD", "BRUTAL"][game.settings.invasion_difficulty], func(step):
		game.settings.invasion_difficulty = posmod(game.settings.invasion_difficulty + step, 3)
		game.settings.save()
		open("invasion"), true, ACID)
	_choice("inv_grapple", "GRAPPLE", "ON" if mp.park_grapple else "OFF", func(step):
		mp.set_park_rules(false, not mp.park_grapple)
		game.settings.save()
		open("invasion"), true, ACID)
	_gap(4)
	_section("CHOOSE A MAP", ACID)
	for id in InvasionDirector.MAPS:
		if id == MapCatalog.BAYOU:
			continue
		var name_text := MapCatalog.name_of(id)
		var button := _entry(name_text, InvasionDirector.MAPS[id], _launch.bind(name_text, _start_invasion.bind(id)), ACID)
		button.name = "inv_%s" % id
		if still:
			var preview := func(): still.texture = _picture(id)
			button.focus_entered.connect(preview)
			button.mouse_entered.connect(preview)
		if id == MapCatalog.FOGBOUND:
			button.grab_focus()
	_gap(8)
	_button(column, "BACK", func():
		swarm_online = false
		open("swarms"))

func _start_invasion(id: int) -> void:
	if not InvasionDirector.MAPS.has(id):
		return
	if game.mp.connected():
		game.mp.leave()
	game.invasion.saved_bots = game.mp.bot_count
	game.mp.bot_count = 0
	game.invasion.difficulty = game.settings.invasion_difficulty
	game.invasion.armed = true
	game.invasion.selection = id
	game._start_match()

# ---------------------------------------------------------------- racing

const RaceDriver := preload("res://racing/driver.gd")
const RaceTracks := preload("res://racing/circuits.gd")
const RaceVehicles := preload("res://arena_vehicles.gd")
const Garage := preload("res://livery/garage.gd")

# The race setup, alone or in a room. In a room the host sets the rules and each picks a vehicle.
func _race_page() -> void:
	var mp = game.mp
	var race = game.race
	var host: bool = not mp.connected() or mp.authority()
	if mp.connected():
		_title("ROOM " + mp.room.to_upper(), 34, "%d %s HERE  •  %s" % [mp.player_count(), "PLAYER" if mp.player_count() == 1 else "PLAYERS", "YOU HOST" if host else "THE HOST SETS THE RACE"], ARENA)
	else:
		_title("RACING", 48, "Flight is switched off.", ACID)
	if not note.is_empty():
		_label(column, note, 16, ARENA)
	var config: Dictionary = race.config
	var chosen: Dictionary = RaceTracks.entry(int(config.track))
	_card(column, "map_card", chosen.map, "TRACK", chosen.name, chosen.about, func(): pass, 92)
	var change := func(key: String, value):
		race.config[key] = value
		open(page)
	_choice("race_track", "TRACK", chosen.name, func(step):
		change.call("track", posmod(int(config.track) + step, RaceTracks.LIST.size())), host, ARENA)
	var kinds: Array = RaceVehicles.SPECS.keys()
	_choice("race_car", "YOUR VEHICLE", RaceVehicles.SPECS[race.kind].name + ("  (CAR)" if race.kind == "car" else "  (BIKE)"), func(step):
		race.kind = kinds[posmod(kinds.find(race.kind) + step, kinds.size())]
		open(page))
	# The livery for that vehicle: paint only, saved per vehicle (livery/garage.gd).
	Garage.rows(self, race.kind, func(): open(page))
	_choice("race_laps", "LAPS", str(config.laps), func(step):
		change.call("laps", 1 + posmod(int(config.laps) - 1 + step, 9)), host)
	var least := 0 if mp.connected() else 1
	_choice("race_bots", "COMPUTER RACERS", str(config.bots), func(step):
		change.call("bots", least + posmod(int(config.bots) + step - least, 10 - least)), host)
	_choice("race_skill", "DIFFICULTY", RaceDriver.LEVELS[config.skill].name, func(step):
		change.call("skill", posmod(int(config.skill) + step, RaceDriver.LEVELS.size())), host and int(config.bots) > 0)
	_label(column, "Cannon on FIRE, rockets on RIGHT CLICK. Grab rockets, shields, repairs and boost off the road. Ram and run down whatever is in the way.", 14, DIM, true)
	_gap(2)
	if host:
		var go := _primary("START RACE", func():
			race.armed = true
			_launch(chosen.name, game._start_match), ARENA)
		go.name = "start"
		go.disabled = mp.connected() and not mp.can_start()
		go.grab_focus()
	else:
		_label(column, "THE HOST STARTS THE RACE", 16, GOLD_WAIT, true)
	Garage.panel(self, race.kind)
	_button(column, "LEAVE ROOM" if mp.connected() else "BACK", func():
		if mp.connected():
			mp.leave()
		open("main"), 34, 17)

const GOLD_WAIT := Color(1.0, 0.82, 0.2)

func _race_results_page() -> void:
	var race = game.race
	_title("RESULTS", 56, RaceTracks.entry(int(race.config.track)).name + "  •  COMBAT RACE", GOLD_WAIT)
	_label(column, "PLACE    RACER    TIME    /    BEST LAP", 13, DIM, true)
	for row in race.results():
		_label(column, "%s    %s    %s    /    %s" % [row[0], row[1], row[2], row[3]], 18, GOLD_WAIT if row[4] else BONE, true)
	_gap(6)
	if game.mp.can_control_match():
		_primary("RACE AGAIN", game._play_again).grab_focus()
	else:
		_label(column, "THE HOST STARTS THE NEXT RACE", 15, DIM, true)
	_button(column, "MAIN MENU", game._go_to_menu)

# Singleplayer Arena: bots only. No room, no human slots.
func _singleplayer_arena() -> void:
	if game.mp.connected():
		game.mp.leave()
	if game.mp.bot_count < 1:
		game.mp.configure(game.mp.teams_mode, 3, game.mp.skill)
	game._choose_arena(_remembered(false))

# Alone on a platformer or in the open world: its own setup page, with your fighter and ENTER WORLD.
func _singleplayer_world() -> void:
	if game.mp.connected():
		game.mp.leave()
	game._choose_arena(_remembered(true))

func _singleplayer_city() -> void:
	if game.mp.connected():
		game.mp.leave()
	game._choose_arena(MapCatalog.METRO)

const ParkRules = preload("res://jurassic/rules.gd")

func _shown_look() -> Array:
	if page == "play" and selection() == MapCatalog.JURASSIC:
		return ParkRules.look(game.settings.look, game.settings.park_role)
	return game.settings.look

# The grapple switch, on every arena alike (it was Jurassic Island's alone). Jurassic's survival rules and
# park roles are off the menu (owner's call: confusing, and no other map had them); their code stays.
func _grapple_option(host: bool, destination := "play") -> void:
	var mp = game.mp
	_choice("grapple", "GRAPPLE", "ON" if mp.park_grapple else "OFF", func(_step):
		mp.set_park_rules(false, not mp.park_grapple)
		game.settings.save()
		open(destination), host)

# The map is picked on its own card, with the arrows either side of it at the top of the page, so the
# rows under it can come and go (vehicles, weather) without the arrows moving under the pointer.
func _map_picker(index: int, host: bool) -> void:
	var world := is_world(index)
	var maps := maps_like(index)
	# There is one open world to enter, so nothing to step through.
	if world and maps.size() < 2:
		_card(column, "map_card", index, kind_of(index), map_info(index).name, map_info(index).about, func(): pass, 106).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(column.get_node("map_card") as Button).focus_mode = Control.FOCUS_NONE
		return
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 4)
	column.add_child(pick)
	var back := _button(pick, "‹", func(): game._choose_arena(_step_map(index, -1)), 106, 30)
	back.name = "arena_back"
	back.custom_minimum_size.x = 40
	back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	back.disabled = not host or maps.size() < 2
	var card := _card(pick, "map_card", index, "%s  •  %d OF %d" % [kind_of(index), maps.find(index) + 1, maps.size()],
		map_info(index).name, map_info(index).about, func(): pass, 106)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.focus_mode = Control.FOCUS_NONE
	var forward := _button(pick, "›", func(): game._choose_arena(_step_map(index, 1)), 106, 30)
	forward.name = "arena_forward"
	forward.custom_minimum_size.x = 40
	forward.alignment = HORIZONTAL_ALIGNMENT_CENTER
	forward.disabled = back.disabled

# Preserve the map id on the wire. A connected room keeps its host's map.
func _outbreak_picker(locked: bool) -> void:
	var maps := preload("res://zombie_maps.gd")
	if zombie_map_id == "hogpocalypse":
		_label(column, "HOGPOCALYPSE NOW   /   OPEN WORLD", 17, ACID)
		return
	if zombie_map_id == "stooge_city":
		_label(column, "STOOGE CITY   /   DOWNTOWN, FALLEN", 17, ACID)
		return
	var ids := ["fogbound", "bayou_butchery"]
	for id in maps.enabled_ids():
		if not id in ["hogpocalypse", "stooge_city"] and not id in ids: ids.append(id)
	var index: int = maps.provider_for(zombie_map_id).catalog_index
	_choice("outbreak", "MAP", MapCatalog.NAMES[index], func(step):
		zombie_map_id = ids[posmod(ids.find(zombie_map_id) + step, ids.size())]
		open(page), not locked)

func _zombie_page() -> void:
	var mp = game.mp
	if mp.connected(): zombie_map_id = mp.zombie_id
	if not preload("res://zombie_maps.gd").supports(zombie_map_id): zombie_map_id = "hogpocalypse"
	_title("ZOMBIE HOGPOCALYPSE", 36, "Survive the night. Listen for the supper bell.", ACID)
	_outbreak_picker(mp.connected())
	_grapple_option(mp.authority(), page)
	_choice("outbreak_level","DIFFICULTY",["STANDARD","HARD","BRUTAL"][clampi(mp.difficulty,0,2)],func(step):
		mp.set_difficulty(posmod(mp.difficulty+step,3))
		open(page),mp.authority())
	_choice("factions","ROSTER","TEAMS" if mp.teams_mode else "FREE FOR ALL",func(_step):
		mp.configure(not mp.teams_mode,mp.bot_count,mp.skill)
		open(page),mp.authority())
	_choice("outbreak_gore","GORE",["REDUCED","FULL","EXTREME"][game.settings.zombie_gore],func(step):
		game.settings.zombie_gore=posmod(game.settings.zombie_gore+step,3)
		game.settings.save()
		open(page))
	_choice("outbreak_dread","HALLUCINATIONS",["OFF","NO BLACKOUTS","ALL"][game.settings.zombie_dread],func(step):
		game.settings.zombie_dread=posmod(game.settings.zombie_dread+step,3)
		game.settings.save()
		open(page))
	_label(column, ("Explore at your own pace. Check [%s] for supplies and stations. Cleared streets stay clear." if zombie_map_id in ["hogpocalypse", "stooge_city"] else "Ammo runs dry. Resupply between waves. Check the map [%s] for errands and help fallen teammates.") % game.settings.key_name("map"), 16, BONE, true)
	_primary("ENTER OUTBREAK",func(): game.zombie.start(zombie_map_id)).name="enter_outbreak"
	_button(column,"LEAVE ROOM" if mp.connected() else "BACK",func():
		var was_room: bool = mp.connected()
		mp.leave()
		if was_room:
			open("main")
		else:
			swarm_online = false
			open("outbreak_modes"),36,17)

func _play_page() -> void:
	if game.mp.connected() and game.mp.zombie:
		_zombie_page()
		return
	var mp = game.mp
	if mp.connected() and mp.racing:
		_race_page()
		return
	# An Invasion co-op room has its own setup: the swarm's maps and a difficulty, people only.
	if mp.connected() and mp.coop:
		_coop_play_page()
		return
	var host: bool = mp.authority()
	var index: int = selection()
	var world := is_world(index)
	var accent := kind_color(world)
	if mp.connected():
		_title("ROOM " + mp.room.to_upper(), 34, "%d %s HERE  •  %s" % [mp.player_count(), "PLAYER" if mp.player_count() == 1 else "PLAYERS", "YOU HOST" if host else "THE HOST SETS THE MATCH"], accent)
		_label(column, "%s  •  UP TO %d PLAYERS" % [kind_of(index) if world else "MULTIPLAYER ARENA", 6], 15, accent.lightened(0.2), true)
	else:
		_title(kind_of(index), 40, "" if not world else "Walk it, drive it, ride the trains." if index == MapCatalog.METRO
			else "Climb to the moon or fall into Hell. Grapple, glide, see how far it goes.", accent)
	if not note.is_empty(): _label(column, note, 16, ARENA)
	var apply := func(teams: bool, count: int, level: int):
		mp.configure(teams, count, level)
		game.settings.save()
		open("play")
	_map_picker(index, host)
	# Alone in an open world there is nobody to take sides with.
	var survival: bool = index == MapCatalog.JURASSIC and mp.park_survival
	if not world: _grapple_option(host)
	var teams_matter: bool = (not world or mp.connected()) and not survival
	if teams_matter:
		_choice("mode", "MODE", "TEAMS" if mp.teams_mode else "FREE FOR ALL", func(_step):
			apply.call(not mp.teams_mode, mp.bot_count, mp.skill), host)
		if mp.teams_mode:
			_choice("team", "YOUR TEAM", mp.TEAM_NAMES[mp.my_team], func(_step):
				mp.set_team(1 - mp.my_team)
				game.settings.save()
				open("play"), true, mp.TEAM_COLORS[mp.my_team])
	if world:
		_label(column, "NO FINISH LINE.%s" % ("" if mp.connected() else "  Bring friends through ONLINE."), 14, DIM)
	elif survival:
		_label(column, ParkRules.objective(), 17, BONE, true)
		_label(column, "COOPERATIVE    /    NO BOTS    /    VEHICLES " + ("ON" if mp.vehicles_on else "OFF"), 14, DIM, true)
	else:
		_choice("bots", "BOTS", str(mp.bot_count), func(step):
			# The park stays populated even on a solo drive.
			var least := 0 if mp.connected() or index == MapCatalog.JURASSIC else 1
			apply.call(mp.teams_mode, least + posmod(mp.bot_count + step - least, mp.MAX_BOTS + 1 - least), mp.skill), host)
		_choice("skill", "BOT SKILL", mp.Bot.SKILLS[mp.skill].name, func(step):
			apply.call(mp.teams_mode, mp.bot_count, posmod(mp.skill + step, mp.Bot.SKILLS.size())), host and mp.bot_count > 0)
		# Match rules: unlimited by default, so a match runs until you stop it.
		var rules := func(frags: int, minutes: int, vehicles: bool):
			mp.set_rules(frags, minutes, vehicles)
			game.settings.save()
			open("play")
		_choice("frag_limit", "FRAG LIMIT", frag_label(mp.frag_cap), func(step):
			rules.call(_step_in(mp.FRAG_LIMITS, mp.frag_cap, step), mp.time_cap, mp.vehicles_on), host)
		_choice("time_limit", "TIME LIMIT", time_label(mp.time_cap), func(step):
			rules.call(mp.frag_cap, _step_in(mp.TIME_LIMITS, mp.time_cap, step), mp.vehicles_on), host)
		if game.map_has_vehicles(index):
			_choice("vehicles", "VEHICLES", "ON" if mp.vehicles_on else "OFF", func(_step):
				rules.call(mp.frag_cap, mp.time_cap, not mp.vehicles_on), host)
	# Jurassic Island keeps its own day and rain (jurassic/climate.gd) but takes the same two settings.
	# Every other arena has its one sky, and SHADOW FOG to lay over it.
	if not world:
		var air := func(time_choice: int, weather_choice: int):
			mp.set_air(time_choice, weather_choice)
			game.settings.save()
			open("play")
		_air_rows("", index, air, host)
	if not world and not survival and mp.teams_mode and mp.bot_count > 0:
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
	var go := _primary("START SURVIVAL" if survival else ("ENTER WORLD" if world else "START MATCH"), game._start_match, accent)
	go.name = "start"
	go.disabled = not mp.can_start()
	if go.disabled:
		go.text = "MAP LIST MISMATCH" if mp.catalog_mismatch else "WAITING FOR HOST"
	go.grab_focus()
	_fighter_panel()
	_button(column, "LEAVE ROOM" if mp.connected() else "BACK", func():
		if mp.connected():
			mp.leave()
		open("main"), 34, 17)

# The room setup for an Invasion co-op room: which map the swarm takes and how hard it bites.
func _coop_play_page() -> void:
	var mp = game.mp
	var host: bool = mp.authority()
	var index: int = selection()
	if not InvasionDirector.MAPS.has(index):
		index = InvasionDirector.MAPS.keys()[0]
	if mp.connected():
		_title("ROOM " + mp.room.to_upper(), 34, "%d %s HERE  •  %s" % [mp.player_count(), "PLAYER" if mp.player_count() == 1 else "PLAYERS", "YOU HOST" if host else "THE HOST SETS THE MATCH"], ACID)
	else:
		_title("ZOMBIE HOGPOCALYPSE" if index == MapCatalog.BAYOU else "INVASION", 40, "Survive the waves together.", ACID)
	if not note.is_empty():
		_label(column, note, 16, ARENA)
	_label(column, "INVASION CO-OP  •  WAVES THAT ONLY GROW  •  DOWN 30 SECONDS", 15, ACID.lightened(0.2), true)
	_card(column, "map_card", index, "MAP", map_info(index).name, InvasionDirector.MAPS.get(index, ""), func():
		game._choose_arena(_step_inv_map(index, 1)), 92).disabled = not host
	_choice("map", "MAP", "%d OF %d" % [InvasionDirector.MAPS.keys().find(index) + 1, InvasionDirector.MAPS.size()], func(step):
		game._choose_arena(_step_inv_map(index, step)), host)
	var names := ["STANDARD", "HARD", "BRUTAL"]
	_choice("difficulty", "DIFFICULTY", names[mp.difficulty], func(step):
		mp.set_difficulty(posmod(mp.difficulty + step, names.size()))
		game.settings.save()
		open("play"), host)
	_grapple_option(host)
	_label(column, "EVERYONE NEEDS THE SAME BUILD  •  HOLD OUT TOGETHER", 13, DIM)
	_gap(2)
	var go := _primary("START MATCH", game._start_match, ACID)
	go.name = "start"
	go.disabled = not mp.can_start()
	if go.disabled:
		go.text = "MAP LIST MISMATCH" if mp.catalog_mismatch else "WAITING FOR HOST"
	go.grab_focus()
	_fighter_panel()
	_button(column, "LEAVE ROOM" if mp.connected() else "BACK", func():
		if mp.connected():
			mp.leave()
		open("main"), 34, 17)

func _multiplayer_page() -> void:
	var city: bool = mp_kind == "city"
	var roam: bool = mp_kind == "roam" or city
	var cooping: bool = mp_kind == "coop"
	var racing: bool = mp_kind == "race"
	_title("RACING" if racing else "ZOMBIE HOGPOCALYPSE" if mp_kind=="zombie" else "INVASION" if cooping else ("OPEN WORLD" if city else "PLATFORMER" if roam else "MULTIPLAYER ARENA"), 40,
		"Race with friends. Up to 6 players, plus computer racers." if racing else "Survive the waves together. Up to 6 players." if cooping else "Explore the county together. Up to 6 players." if mp_kind == "zombie" and zombie_map_id == "hogpocalypse" else "Hold out against the dead together. Up to 6 players." if mp_kind == "zombie" else (("The city, together." if city else "Up and Down Forever, together.") + " Teams or free for all. Up to 6 players." if roam else "Friends and bots, in teams or free for all. Up to 6 players."),
		ACID if cooping else kind_color(roam))
	if not game.mp.problem.is_empty():
		_label(column, game.mp.problem, 16, ARENA, true)
	_label(column, "ROOMS OPEN NOW", 14, DIM, true)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 115 if mp_kind == "zombie" else 150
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
	if cooping:
		if not InvasionDirector.MAPS.has(new_map):
			new_map = InvasionDirector.MAPS.keys()[0]
	else:
		if new_map < 0 or new_map == JOURNEY or is_world(new_map) != roam:
			new_map = _remembered(roam)
		if city: new_map = MapCatalog.METRO
		elif new_map == MapCatalog.METRO: new_map = _remembered(true)
	var world := roam
	_label(column, "IF YOU ARE MAKING IT, IT PLAYS", 13, DIM, true)
	if racing:
		new_map = RaceTracks.entry(int(game.race.config.track)).map
		_label(column, "REDLINE CITY  +  MIDNIGHT INTERCHANGE  +  JURASSIC ISLAND  •  THE HOST PICKS THE TRACK", 15, ACID)
	elif mp_kind=="zombie":
		_outbreak_picker(false)
		new_map = preload("zombie_maps.gd").provider_for(zombie_map_id).catalog_index
	elif cooping:
		_choice("new_map", "MAP", map_info(new_map).name, func(step):
			new_map = _step_inv_map(new_map, step)
			open("multiplayer"), true, ACID.lightened(0.3))
	elif maps_like(new_map).size() == 1:      # one world of its kind: named, with nothing to step through
		_label(column, map_info(new_map).name, 22, kind_color(world).lightened(0.3), true).name = "only_map"
	else:
		_choice("new_map", "WORLD" if world else "ARENA", map_info(new_map).name, func(step):
			new_map = _step_map(new_map, step)
			open("multiplayer"), maps_like(new_map).size() > 1, kind_color(world).lightened(0.3))
	_gap(4)
	_primary("GO", func(): _join(room_input.text))
	_button(column, "BACK", func():
		game.mp.leave()
		# A swarm's rooms were reached through MULTIPLAYER > SWARMS: go back to that choice.
		if mp_kind in ["zombie", "coop"]:
			swarm_online = true
			open("outbreak_modes" if mp_kind == "zombie" else "swarms")
		else:
			open("main"), 36, 17)
	room_input.grab_focus()
	_ask_for_rooms()
	_fighter_panel()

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
	var shown := 0
	for entry in rooms:
		if entry is Dictionary:
			# This entry's own kind of room only, and never a Journey.
			var kind := int(entry.get("arena", -1))
			if int(entry.get("cv", MapCatalog.VERSION)) != MapCatalog.VERSION: continue
			if kind >= 0 and mp_kind != "zombie" and (is_world(kind) != (mp_kind in ["roam", "city"]) or (kind == MapCatalog.METRO) != (mp_kind == "city") or kind == JOURNEY):
				continue
			# Invasion co-op rooms are their own list, and stay out of the arena and roam lists.
			var outbreak := str(entry.get("zm", ""))
			if (outbreak != "") != (mp_kind == "zombie"): continue
			if mp_kind == "zombie" and _hog_list(outbreak) != _hog_list(zombie_map_id): continue
			if (int(entry.get("iv", 0)) == 2) != (mp_kind == "race"):
				continue
			var room_coop := int(entry.get("iv", 0)) == 1
			if room_coop != (mp_kind == "coop"):
				continue
			_room_row(entry)
			shown += 1
	if shown == 0:
		_label(room_list, "Nobody is playing yet. Make a room!", 15, DIM)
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
	if int(entry.get("iv", 0)) == 1:
		title.text = "INVASION  •  " + room_name.to_upper()
	elif int(entry.get("iv", 0)) == 2:
		title.text = "RACING  •  " + room_name.to_upper()

func _process(delta: float) -> void:
	# The fighter turns on every page that shows one. In the creator it can be dragged, and it breathes
	# and runs the selected movement through the gameplay rig.
	if page in ["character", "play", "multiplayer"] and visible and is_instance_valid(turntable):
		# One turn for every page: dragging or the creator's camera views set preview_yaw, which the
		# other pages keep, so the fighter keeps its angle and zoom when you move between screens.
		if not preview_drag and not preview_manual:
			preview_yaw += delta * 0.35
		if not (preview_mode == "ANIMATION" and preview_action == "TURN"):
			turntable.rotation.y = preview_yaw
		_place_preview_camera()
		if page == "character" and not preview_parts.is_empty():
			_animate_preview(delta)
	# The right-hand panel is laid out from the window's width; a resized window gets the page rebuilt.
	if not last_view.is_equal_approx(size) and size.x > 1.0:
		var reflow: bool = last_view != Vector2.ZERO and absf(size.x - last_view.x) > 24.0 and page in ["character", "play", "multiplayer"]
		last_view = size
		if reflow:
			open(page)
	if visible and page == "multiplayer" and not game.mp.connected():
		list_wait -= delta
		if list_wait <= 0.0:
			_ask_for_rooms()

func _join(room_name: String) -> void:
	typed_room = room_name
	game.mp.join(room_name, password_input.text if is_instance_valid(password_input) else "", new_map)
	# A room made from the Co-op page plays the Invasion together. The host carries the
	# flag themselves: it only ever arrives as a message otherwise, so their own room
	# would start as an Arena.
	game.mp.coop = mp_kind == "coop"
	game.mp.racing = mp_kind == "race"
	game.mp.zombie = mp_kind == "zombie"
	game.mp.zombie_id = zombie_map_id
	if is_instance_valid(room_input) and game.mp.problem.is_empty():
		room_input.editable = false
		room_input.text = "CONNECTING…"

# ---------------------------------------------------------------- options

func _options_header(current: String) -> void:
	_title("OPTIONS", 40)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for entry in [["SOUND", "options_sound"], ["GRAPHICS", "options_graphics"], ["CONTROLS", "options_controls"]]:
		var target: String = entry[1]
		var b := _button(row, entry[0], func(): open(target), 36, 16)
		b.name = "TAB_" + entry[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if target == current:
			for state in ["normal", "hover", "focus", "pressed"]:
				b.add_theme_stylebox_override(state, _style(Color(ACID, 0.4), ACID, 8))
	_gap(8)

func _options_done() -> void:
	_gap(8)
	var done := _primary("DONE", _leave_options)
	done.name = "DONE"

func _leave_options() -> void:
	if game.game_state == "paused" and game.settings.retro: game._refresh_retro()
	game.settings.save()
	if came_from == "pause":
		open("pause")
	else:
		open("main")

func _sound_page() -> void:
	_options_header("options_sound")
	var settings = game.settings
	var first := _slider("MASTER VOLUME", 0.0, 1.0, 0.05, game.master_volume, game._set_volume)
	first.name = "master"
	_slider("MUSIC", 0.0, 1.0, 0.05, settings.music_volume, func(v):
		settings.music_volume = v
		game._set_volume(game.master_volume)).name = "music"
	_slider("SOUND EFFECTS", 0.0, 1.0, 0.05, settings.sfx_volume, func(v):
		settings.sfx_volume = v
		settings.apply_audio()).name = "sfx"
	_slider("AMBIENT AND WEATHER", 0.0, 1.0, 0.05, settings.ambient_volume, func(v):
		settings.ambient_volume = v
		settings.apply_audio()).name = "ambient"
	_gap(6)
	_label(column, "Master is everything. Music, effects (guns, footsteps, hits) and ambient (wind, thunder, the Depths) each have their own bus.", 13, DIM)
	_button(column, "PLAY A TEST SOUND", func(): game._play_cue("rocket_hit"), 34, 15)
	_options_done()
	first.grab_focus()

# Cycles a list. `choices` are the words; `index` the current; `change` gets the new index.
func _cycle(id: String, label: String, choices: Array, index: int, change: Callable, enabled: bool = true) -> void:
	_choice(id, label, str(choices[clampi(index, 0, choices.size() - 1)]), func(step):
		change.call(posmod(index + step, choices.size()))
		game.settings.save()
		open("options_graphics"), enabled)

const Retro = preload("res://vault/retro.gd")

func _graphics_page() -> void:
	_options_header("options_graphics")
	var settings = game.settings
	if OS.has_feature("web"):
		_label(column, "In the browser the window and its frame rate belong to the page. Quality settings below still apply.", 13, DIM)
	else:
		_cycle("display", "DISPLAY MODE", settings.DISPLAY_MODES, settings.display_mode, func(i):
			settings.display_mode = i
			settings.apply_display())
		_cycle("resolution", "RESOLUTION", settings.RESOLUTIONS.map(func(r): return "%d x %d" % [r.x, r.y]), settings.resolution, func(i):
			settings.resolution = i
			settings.apply_display(), settings.display_mode == 0)
		_cycle("vsync", "V-SYNC", ["OFF", "ON"], 1 if settings.vsync else 0, func(i):
			settings.vsync = i == 1
			settings.apply_display())
		_cycle("fps", "FRAME LIMIT", settings.FPS_CAPS.map(func(f): return "UNLIMITED" if f == 0 else "%d FPS" % f), settings.fps_cap, func(i):
			settings.fps_cap = i
			settings.apply_display())
	if not OS.has_feature("web"):
		_cycle("menu_city", "MENU BACKGROUND (NEXT LAUNCH)", ["PICTURE (FAST)", "LIVE CITY (SLOW)"], 1 if settings.menu_live_city else 0, func(i):
			settings.menu_live_city = i == 1)
	_gap(6)
	_label(column, "ALL MAPS   /   CYCLE IN PLAY WITH " + settings.key_name("retro_cycle"), 13, DIM)
	_cycle("retro","RETRO PROFILE",Retro.PRESETS,settings.retro_preset,func(i):
		game.set_retro_profile(i))
	for n in Retro.OPTIONS.size():
		var bit := 1 << n
		_cycle("retro_"+str(n),Retro.OPTIONS[n].to_upper(),["OFF","ON"],int(bool(settings.retro & bit)),func(_i):
			settings.retro ^= bit
			if game.game_state == "paused": game._refresh_retro())
	_gap(6)
	_cycle("preset", "QUALITY PRESET", settings.PRESETS, settings.quality, func(i):
		settings.set_preset(mini(i, 3)))
	_cycle("shadows", "SHADOWS", settings.LEVELS, settings.shadows, func(i):
		settings.shadows = i
		settings.touch_quality())
	_cycle("effects", "EFFECTS", settings.LEVELS, settings.effects, func(i):
		settings.effects = i
		settings.touch_quality())
	_cycle("lighting", "LIGHTING", settings.LEVELS, settings.lighting, func(i):
		settings.lighting = i
		settings.touch_quality())
	_cycle("textures", "TEXTURES", settings.LEVELS, settings.textures, func(i):
		settings.textures = i
		settings.touch_quality())
	_cycle("msaa", "ANTI-ALIASING", settings.MSAA, settings.msaa, func(i):
		settings.msaa = i
		settings.touch_quality())
	_cycle("view_distance", "VIEW DISTANCE", settings.DISTANCES, settings.view_distance, func(i):
		settings.view_distance = i
		settings.touch_quality())
	_cycle("detail_distance", "CITY DETAIL", settings.DISTANCES, settings.detail_distance, func(i):
		settings.detail_distance = i
		settings.touch_quality())
	var scale := _slider("RENDER SCALE", 0.5, 1.0, 0.05, settings.render_scale, func(v):
		settings.render_scale = v
		settings.touch_quality())
	scale.name = "scale"
	_label(column, "Shadows: shadow map size and softness. Effects: how many particles rain, ash and sparks keep. Lighting: glow and soft light shadows. Textures: filtering. View distance: how far the open world's skyline reaches. City detail: how many fully built blocks stand round you. Render scale: the 3D resolution.", 12, DIM)
	_options_done()
	find_child("display_forward" if not OS.has_feature("web") else "preset_forward", true, false).grab_focus()

func _controls_page() -> void:
	_options_header("options_controls")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	for entry in [["KEYBOARD AND MOUSE", "keys"], ["CONTROLLER", "pad"]]:
		var which: String = entry[1]
		var b := _button(row, entry[0], func():
			controls_tab = which
			open("options_controls"), 32, 14)
		b.name = "tab_" + which
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if which == controls_tab:
			for state in ["normal", "hover", "focus", "pressed"]:
				b.add_theme_stylebox_override(state, _style(Color(ARENA, 0.35), ARENA, 8))
	_gap(6)
	var settings = game.settings
	if not pending.is_empty():
		_resolve_prompt()
	if controls_tab == "keys":
		_keys_tab()
	else:
		_pad_tab()
	_options_done()

func _resolve_prompt() -> void:
	var settings = game.settings
	var other: String = pending.other
	var what: String = pending.shown
	var other_name := _action_name(other)
	_label(column, "%s IS ALREADY %s" % [what, other_name], 17, ARENA, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	var choose := func(how: String):
		if pending.pad:
			settings.bind_pad(pending.id, pending.binding, how)
		else:
			settings.bind(pending.id, pending.kind, pending.code, how)
		pending = {}
		open("options_controls")
	var swap := _button(row, "SWAP", func(): choose.call("swap"), 36, 16)
	swap.name = "resolve_swap"
	_button(row, "UNBIND " + other_name, func(): choose.call("clear"), 36, 15).name = "resolve_clear"
	_button(row, "CANCEL", func():
		pending = {}
		open("options_controls"), 36, 16).name = "resolve_cancel"
	swap.grab_focus()
	_gap(6)

func _action_name(id: String) -> String:
	for action in game.settings.ACTIONS:
		if action[0] == id:
			return action[1]
	return id.to_upper()

func _keys_tab() -> void:
	var settings = game.settings
	_slider("MOUSE SENSITIVITY", 0.0005, 0.006, 0.0001, game.mouse_sensitivity, func(v): game.mouse_sensitivity = v).name = "mouse_sensitivity"
	_label(column, "Click one, then press the new key or mouse button. ESC cancels. A key someone else holds asks you what to do.", 13, DIM)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	column.add_child(grid)
	for action in settings.ACTIONS:
		var id: String = action[0]
		var label := _label(grid, action[1], 13, DIM, true)
		label.custom_minimum_size.x = 170
		var button := _button(grid, settings.key_name(id), func(): pass, 30, 14)
		button.name = "bind_" + id
		button.custom_minimum_size.x = 180
		button.pressed.connect(func():
			capturing = id
			button.text = "PRESS A KEY…")
	_gap(6)
	_button(column, "RESET KEYS TO DEFAULTS", func():
		settings.reset_keys()
		open("options_controls"), 34, 15).name = "reset_keys"

func _pad_tab() -> void:
	var settings = game.settings
	if Input.get_connected_joypads().is_empty():
		_label(column, "NO CONTROLLER FOUND. Plug one in; these settings still save.", 14, ARENA, true)
	else:
		_label(column, "CONTROLLER: %s" % Input.get_joy_name(Input.get_connected_joypads()[0]).to_upper(), 14, ACID, true)
	_slider("STICK SENSITIVITY", 0.5, 6.0, 0.1, settings.controller_sensitivity, func(v): settings.controller_sensitivity = v).name = "pad_sensitivity"
	_slider("DEADZONE", 0.05, 0.6, 0.01, settings.deadzone, func(v):
		settings.deadzone = v
		settings.apply_keys()).name = "pad_deadzone"
	_choice("vibration", "VIBRATION", "ON" if settings.vibration else "OFF", func(_step):
		settings.vibration = not settings.vibration
		settings.save()
		open("options_controls"))
	_label(column, "Click one, then move the stick or press the button or trigger. ESC cancels. The right stick looks round.", 13, DIM)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	column.add_child(grid)
	for id in settings.PAD_DEFAULTS:
		var label := _label(grid, _action_name(id), 13, DIM, true)
		label.custom_minimum_size.x = 170
		var button := _button(grid, settings.pad_name(id), func(): pass, 30, 13)
		button.name = "pad_" + id
		button.custom_minimum_size.x = 180
		button.pressed.connect(func():
			capturing_pad = id
			button.text = "PRESS…")
	_gap(6)
	_button(column, "RESET CONTROLLER TO DEFAULTS", func():
		settings.reset_pad()
		open("options_controls"), 34, 15).name = "reset_pad"

static func frag_label(frags: int) -> String:
	return "UNLIMITED" if frags <= 0 else str(frags)

static func time_label(minutes: int) -> String:
	return "UNLIMITED" if minutes <= 0 else "%d MIN" % minutes

# The next value of a list of choices, wrapping; a value not in the list starts from the first.
static func _step_in(list: Array, value: int, step: int) -> int:
	var at := list.find(value)
	return list[posmod((0 if at < 0 else at) + step, list.size())]

func _pause_page() -> void:
	var world := is_world(game.arena_choice)
	var mp = game.mp
	_title("PAUSED", 56, note)
	_label(column, ("ROOM %s  •  " % mp.room.to_upper() if mp.connected() else "") + map_label(game.arena_choice), 15, kind_color(world).lightened(0.25), true)
	if game.race.active:
		_label(column, "%s   /   %s   /   %d %s" % ["COMBAT RACE", RaceTracks.entry(int(game.race.config.track)).name, int(game.race.config.laps), "LAP" if int(game.race.config.laps) == 1 else "LAPS"], 16, ACID, true)
	elif game.invasion.active:
		_label(column, "INVASION   /   WAVE %d   /   %d KILLS" % [maxi(1, game.invasion.wave), game.invasion.kills], 16, ACID, true)
	elif not world:
		_label(column, mp.rules_text() + "  •  " + game._clock_text(mp.match_clock) + " PLAYED", 14, DIM, true)
	if is_instance_valid(game.player):
		var position: Vector3 = game.player.global_position
		_label(column, "XYZ   X %0.1f   Y %0.1f   Z %0.1f" % [position.x, position.y, position.z], 14, DIM, true)
	_gap(6)
	_primary("RESUME", game._overlay_primary).grab_focus()
	if not world and not game.zombie.active and mp.can_admin():
		var plain: bool = not game.race.active and not game.invasion.active
		_button(column, "MATCH CONTROLS  •  " + ("MAP, BOTS, RULES, WEATHER" if plain else "WEATHER"), func(): open("match")).name = "match_controls"
	# Only the host (or a player alone) restarts or ends a match; everyone else follows.
	if mp.can_control_match():
		if world:
			if not mp.connected():
				_button(column, "BACK TO THE START", game._start_match)
		else:
			_button(column, "RESTART RACE" if game.race.active else "RESTART MATCH", game._play_again).name = "restart_match"
			if not game.invasion.active and not game.race.active:
				_button(column, "END MATCH", game.end_match_now).name = "end_match"
	_button(column, "OPTIONS", func(): open("options_sound"))
	_button(column, "MAIN MENU", game._go_to_menu)
	if not OS.has_feature("web"):
		_button(column, "QUIT", func(): get_tree().quit())

# TIME OF DAY and WEATHER where the arena has its own sky to change, SHADOW FOG alone where it has not.
func _air_rows(prefix: String, index: int, apply: Callable, host: bool) -> void:
	var mp = game.mp
	if Forecast.has(index) or index == MapCatalog.JURASSIC:
		_choice(prefix + "time_of_day", "TIME OF DAY", Forecast.TIMES[mp.env_time], func(step):
			apply.call(posmod(mp.env_time + step, Forecast.TIMES.size()), mp.env_weather), host)
		_choice(prefix + "weather", "WEATHER", Forecast.WEATHERS[mp.env_weather], func(step):
			apply.call(mp.env_time, posmod(mp.env_weather + step, Forecast.WEATHERS.size())), host)
	else:
		_choice(prefix + "weather", "WEATHER", "SHADOW FOG" if mp.env_weather == Forecast.SHADOW else "THE ARENA'S OWN", func(_step):
			apply.call(mp.env_time, 0 if mp.env_weather == Forecast.SHADOW else Forecast.SHADOW), host)

# The running match, changed from inside it: for the host and anyone the host has given controls.
func _match_page() -> void:
	var mp = game.mp
	if not mp.can_admin():
		page = "pause"
		_pause_page()
		return
	if not mp.changed.is_connected(_match_changed):
		mp.changed.connect(_match_changed)
	_title("MATCH CONTROLS", 38, "You are the host." if mp.authority() else "The host has given you these.")
	var air := func(time_choice: int, weather_choice: int):
		mp.admin("air", [time_choice, weather_choice])   # for this sitting: saving here would keep a race's map and bots
	# A race and an invasion run by their own rules: their weather is all that changes under way.
	if game.race.active or game.invasion.active:
		_air_rows("match_", game.arena_choice, air, true)
		_gap(4)
		_button(column, "BACK", func(): open("pause"), 34, 16).grab_focus()
		return
	_air_rows("match_", game.arena_choice, air, true)
	_gap(4)
	_label(column, "MAP  •  PICKING ONE MOVES EVERYBODY AND STARTS OVER", 13, DIM, true)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for index in maps_of(false):
		var choice: int = index
		var b := _button(grid, map_info(choice).name, func():
			game._overlay_primary()
			mp.admin("map", choice), 32, 15)
		b.name = "match_map_%d" % choice
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if choice == game.arena_choice:
			for state in ["normal", "hover", "focus", "pressed"]:
				b.add_theme_stylebox_override(state, _style(Color(ARENA, 0.35), ARENA, 8))
	_gap(4)
	_choice("match_bots", "BOTS", str(mp.bot_count), func(step):
		mp.admin("bots", posmod(mp.bot_count + step, mp.MAX_BOTS + 1)))
	_choice("match_skill", "BOT SKILL", mp.Bot.SKILLS[mp.skill].name, func(step):
		mp.admin("skill", posmod(mp.skill + step, mp.Bot.SKILLS.size())))
	_choice("match_teams", "MODE", "TEAMS" if mp.teams_mode else "FREE FOR ALL", func(_step):
		mp.admin("teams", not mp.teams_mode))
	_choice("match_frags", "FRAG LIMIT", frag_label(mp.frag_cap), func(step):
		mp.admin("frags", _step_in(mp.FRAG_LIMITS, mp.frag_cap, step)))
	_choice("match_time", "TIME LIMIT", time_label(mp.time_cap), func(step):
		mp.admin("time", _step_in(mp.TIME_LIMITS, mp.time_cap, step)))
	_choice("match_vehicles", "VEHICLES", "ON" if mp.vehicles_on else "OFF", func(_step):
		mp.admin("vehicles", not mp.vehicles_on))
	if mp.connected():
		_choice("match_cheats", "CONSOLE CHEATS", "ON" if mp.cheats_on else "OFF", func(_step):
			mp.admin("cheats", not mp.cheats_on))
	if mp.connected() and mp.authority():
		_gap(4)
		_label(column, "WHO ELSE CAN USE THESE", 13, DIM, true)
		if mp.humans().is_empty():
			_label(column, "Nobody else is in the room yet.", 14, DIM)
		for other in mp.humans():
			var id: int = other
			var has: bool = id in mp.admins
			_button(column, "%s  •  %s" % [mp.name_of(id), "HAS CONTROLS  (TAKE BACK)" if has else "GIVE CONTROLS"], func():
				mp.set_admin(id, not has), 32, 15).name = "match_grant_%d" % id
	_gap(4)
	_button(column, "RESTART MATCH", func():
		game._overlay_primary()
		mp.admin("restart"), 34, 16)
	_button(column, "BACK", func(): open("pause"), 34, 16).grab_focus()
	_label(column, "Press ` or F1 in a match for the console.", 12, DIM)

func _match_changed() -> void:
	if visible and page == "match":
		open.call_deferred("match")

func _finished_page() -> void:
	_title(heading, 80, note)
	if game.mp.can_control_match():
		_primary("PLAY AGAIN", game._play_again).grab_focus()
	elif game.mp.can_admin():
		_primary("PLAY AGAIN", func(): game.mp.admin("restart")).grab_focus()
	else:
		_label(column, "THE HOST STARTS THE NEXT MATCH", 15, DIM, true)
	_button(column, "MAIN MENU", game._go_to_menu)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_stop_preview_drag()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not capturing_pad.is_empty():
		var binding := _pad_binding(event)
		if binding.is_empty():
			if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				capturing_pad = ""
				open("options_controls")
			return
		get_viewport().set_input_as_handled()
		var id := capturing_pad
		capturing_pad = ""
		var other: String = game.settings.pad_conflict(id, binding)
		if other != "":
			pending = {"pad": true, "id": id, "binding": binding, "other": other, "shown": _name_of(binding)}
		else:
			game.settings.bind_pad(id, binding)
		open("options_controls")
		return
	var pressed: bool = (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and not event.is_echo()
	if preview_drag and event is InputEventMouseMotion:
		preview_yaw += event.relative.x * 0.012
		if is_instance_valid(turntable):
			turntable.rotation.y = preview_yaw
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_stop_preview_drag()
	if not pressed:
		return
	var escape: bool = event is InputEventKey and event.keycode == KEY_ESCAPE
	if not capturing.is_empty():
		get_viewport().set_input_as_handled()
		if not escape:
			var kind := "m" if event is InputEventMouseButton else "k"
			var code: int = event.button_index if event is InputEventMouseButton else (event.physical_keycode if event.physical_keycode != 0 else event.keycode)
			var id := capturing
			var other: String = game.settings.conflict(id, kind, code)
			if other != "":
				# Someone else has it: ask, rather than quietly taking it from them.
				pending = {"pad": false, "id": id, "kind": kind, "code": code, "other": other, "shown": _key_label(kind, code)}
			else:
				game.settings.bind(id, kind, code)
		open("options_controls")
	elif escape and not pending.is_empty():
		get_viewport().set_input_as_handled()
		pending = {}
		open("options_controls")
	elif escape and page in ["invasion", "play", "multiplayer", "options_sound", "options_graphics", "options_controls", "exit"]:
		get_viewport().set_input_as_handled()
		if page.begins_with("options"):
			_leave_options()
		elif page == "exit":
			open("main")
		else:
			game.mp.leave()
			open("main")

func _key_label(kind: String, code: int) -> String:
	if kind == "m":
		return {MOUSE_BUTTON_LEFT: "LEFT CLICK", MOUSE_BUTTON_RIGHT: "RIGHT CLICK", MOUSE_BUTTON_MIDDLE: "MIDDLE CLICK", MOUSE_BUTTON_WHEEL_UP: "WHEEL UP", MOUSE_BUTTON_WHEEL_DOWN: "WHEEL DOWN"}.get(code, "MOUSE %d" % code)
	return OS.get_keycode_string(code).to_upper()

func _name_of(binding: Array) -> String:
	var held: Dictionary = game.settings.pad
	for id in held:
		if held[id] == binding:
			return game.settings.pad_name(id)
	return game.settings.pad_name("__none") if binding.is_empty() else str(binding)

# A joypad press or a firm stick or trigger push, as a binding. Empty for anything else.
func _pad_binding(event: InputEvent) -> Array:
	if event is InputEventJoypadButton and event.pressed:
		return ["jb", event.button_index, 0]
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.6:
		return ["ja", event.axis, 1 if event.axis_value > 0.0 else -1]
	return []
