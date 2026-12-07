extends Control
# Every menu: a column down the left with the arena showing behind it.

const BONE := Color(0.87, 0.83, 0.74)
const DIM := Color(0.55, 0.52, 0.46)
const RUST := Color(0.86, 0.33, 0.08)
const INK := Color(0.025, 0.022, 0.02)
const ARENAS := ["BRIDGEWORKS", "REACTOR FOUNDRY", "ORBITAL SCAFFOLD", "SKYRIG", "DEADHALL"]

var game
var page := ""
var note := ""
var heading := ""
var came_from := "main"
var capturing := ""
var room_input: LineEdit
var column: VBoxContainer
var heavy: FontVariation

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heavy = FontVariation.new()
	heavy.base_font = ThemeDB.fallback_font
	heavy.variation_embolden = 1.1
	heavy.spacing_glyph = 2
	theme = Theme.new()

func open(next_page: String, message: String = "", title: String = "") -> void:
	var focused := ""
	var owner_now := get_viewport().gui_get_focus_owner()
	if next_page == page and owner_now and is_ancestor_of(owner_now):
		focused = owner_now.name
	if next_page == "options" and page != "options":
		came_from = page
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
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	margin.offset_right = width
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	column = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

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

func _title(text: String, font_size: int, under: String = "") -> void:
	var title := _label(column, text, font_size, BONE, true)
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	var line := ColorRect.new()
	line.color = RUST
	line.custom_minimum_size = Vector2(110, 5)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(line)
	if not under.is_empty():
		_label(column, under, 15, DIM)
	_gap(12)

func _style(fill: Color, edge: Color, edge_width: int = 4) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.border_width_left = edge_width
	box.content_margin_left = 18
	box.content_margin_right = 14
	return box

func _button(parent: Control, text: String, action: Callable, height: float = 44.0, font_size: int = 20) -> Button:
	var button := Button.new()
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
	button.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.035), Color(DIM, 0.35)))
	button.add_theme_stylebox_override("disabled", _style(Color(1, 1, 1, 0.015), Color(DIM, 0.15)))
	button.add_theme_stylebox_override("hover", _style(Color(RUST, 0.22), RUST, 8))
	button.add_theme_stylebox_override("pressed", _style(Color(RUST, 0.4), RUST, 8))
	button.add_theme_stylebox_override("focus", _style(Color(RUST, 0.14), RUST, 8))
	button.pressed.connect(func():
		game._play_cue("switch")
		action.call())
	parent.add_child(button)
	return button

func _primary(text: String, action: Callable) -> Button:
	var button := _button(column, text, action, 54, 24)
	button.add_theme_stylebox_override("normal", _style(Color(RUST, 0.62), Color(1, 0.62, 0.25), 8))
	button.add_theme_stylebox_override("hover", _style(Color(RUST, 0.9), Color.WHITE, 8))
	button.add_theme_stylebox_override("focus", _style(Color(RUST, 0.8), Color.WHITE, 8))
	return button

# A setting with arrows either side of its value.
func _choice(id: String, label: String, value: String, change: Callable, enabled: bool = true, color: Color = BONE) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	column.add_child(row)
	var name_label := _label(row, label, 15, DIM, true)
	name_label.custom_minimum_size.x = 150
	var back := _button(row, "‹", func(): change.call(-1), 38, 22)
	back.name = id + "_back"
	back.custom_minimum_size.x = 44
	var shown := _label(row, value, 19, color if enabled else DIM, true)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var forward := _button(row, "›", func(): change.call(1), 38, 22)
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

# ---------------------------------------------------------------- pages

func _main_page() -> void:
	_title("STOOGE\nWARS", 92)
	if not note.is_empty():
		_label(column, note, 15, DIM)
	_primary("PLAY", func(): open("play")).grab_focus()
	_button(column, "MULTIPLAYER", func(): open("multiplayer"))
	_button(column, "OPTIONS", func(): open("options"))
	# A web page can't close itself.
	if not OS.has_feature("web"):
		_button(column, "QUIT", func(): get_tree().quit())

func _play_page() -> void:
	var mp = game.mp
	var host: bool = mp.authority()
	if mp.connected():
		_title("ROOM " + mp.room.to_upper(), 40, "%d %s HERE  •  %s" % [mp.player_count(), "PLAYER" if mp.player_count() == 1 else "PLAYERS", "YOU HOST" if host else "THE HOST SETS THE MATCH"])
	else:
		_title("PLAY", 48, "You against the Stooges. Teams play to 20, free for all to 10.")
	var apply := func(teams: bool, count: int, level: int):
		mp.configure(teams, count, level)
		game.settings.save()
		open("play")
	_choice("arena", "ARENA", ARENAS[game.arena_choice], func(step):
		game._choose_arena(posmod(game.arena_choice + step, ARENAS.size())), host)
	_choice("mode", "MODE", "TEAMS" if mp.teams_mode else "FREE FOR ALL", func(_step):
		apply.call(not mp.teams_mode, mp.bot_count, mp.skill), host)
	if mp.teams_mode:
		_choice("team", "YOUR TEAM", mp.TEAM_NAMES[mp.my_team], func(_step):
			mp.set_team(1 - mp.my_team)
			game.settings.save()
			open("play"), true, mp.TEAM_COLORS[mp.my_team])
	_choice("bots", "BOTS", str(mp.bot_count), func(step):
		apply.call(mp.teams_mode, posmod(mp.bot_count + step, mp.MAX_BOTS + 1), mp.skill), host)
	_choice("skill", "BOT SKILL", mp.Bot.SKILLS[mp.skill].name, func(step):
		apply.call(mp.teams_mode, mp.bot_count, posmod(mp.skill + step, mp.Bot.SKILLS.size())), host and mp.bot_count > 0)
	if mp.teams_mode and mp.bot_count > 0:
		_gap(4)
		_label(column, "CLICK A BOT TO SWAP ITS TEAM", 13, DIM, true)
		var grid := GridContainer.new()
		grid.columns = 2
		column.add_child(grid)
		for i in range(mp.bot_count):
			var team: int = mp.bot_teams[i]
			var button := _button(grid, "%s  —  %s" % [mp.BOT_NAMES[i], "GREEN" if team == 0 else "PURPLE"], func():
				mp.set_bot_team(i, 1 - mp.bot_teams[i])
				game.settings.save()
				open("play"), 32, 15)
			button.name = "bot%d" % i
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.disabled = not host
			for state in ["font_color", "font_disabled_color"]:
				button.add_theme_color_override(state, mp.TEAM_COLORS[team])
			button.add_theme_stylebox_override("normal", _style(Color(mp.TEAM_COLORS[team], 0.1), mp.TEAM_COLORS[team]))
	_gap(10)
	_primary("START MATCH", game._start_match).grab_focus()
	_button(column, "LEAVE ROOM" if mp.connected() else "BACK", func():
		if mp.connected():
			mp.leave()
		open("main"), 38, 17)

func _multiplayer_page() -> void:
	_title("MULTIPLAYER", 48, "Everyone who types the same room name plays together. Six people at most.")
	if not game.mp.problem.is_empty():
		_label(column, game.mp.problem, 16, RUST, true)
	room_input = LineEdit.new()
	room_input.name = "room"
	room_input.placeholder_text = "ROOM NAME"
	room_input.text = game.mp.room if not game.mp.room.is_empty() else game._room_from_address()
	room_input.max_length = 24
	room_input.custom_minimum_size.y = 52
	room_input.add_theme_font_size_override("font_size", 22)
	room_input.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.07), DIM))
	room_input.add_theme_stylebox_override("focus", _style(Color(RUST, 0.1), RUST, 8))
	room_input.text_submitted.connect(func(text): _join(text))
	column.add_child(room_input)
	_primary("JOIN ROOM", func(): _join(room_input.text))
	_button(column, "BACK", func():
		game.mp.leave()
		open("main"), 38, 17)
	room_input.grab_focus()

func _join(room_name: String) -> void:
	game.mp.join(room_name)
	if is_instance_valid(room_input) and game.mp.problem.is_empty():
		room_input.editable = false
		room_input.text = "CONNECTING…"

func _options_page() -> void:
	_title("OPTIONS", 40)
	var settings = game.settings
	_slider("MOUSE SENSITIVITY", 0.0005, 0.006, 0.0001, game.mouse_sensitivity, func(v): game.mouse_sensitivity = v)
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
	_title("PAUSED", 56, note)
	_primary("RESUME", game._overlay_primary).grab_focus()
	if not game.mp.connected():
		_button(column, "RESTART MATCH", game._start_match)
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
