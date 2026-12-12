extends SceneTree
# The front end. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/menu_check.gd
# Proves (headless, against the real game and its real menu): the main menu's grouping and entries, the
# old Open World entry gone, Co-op shown but disabled, routing of Journey (Crawling Out of Hell, alone,
# grapple locked) and of the two Arenas and Free Roam (the normal city, never Hell), the audio buses and
# that each volume drives its own, that graphics choices reach the renderer, that the display choices
# persist, key conflicts that ask instead of stealing, controller bindings in the InputMap, the exit
# confirmation and the pause menu. It saves and restores the player's settings file around itself.
# It says nothing about how the flyover looks (see tools/menu_shot.gd) or about real windows and monitors.

var game: Node
var passed := 0
var failed := 0
var frame := 0
var started := false
var saved_settings: PackedByteArray = PackedByteArray()
var had_settings := false

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if had_settings:
		var out := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		out.store_buffer(saved_settings)
		out.close()
	elif FileAccess.file_exists("user://settings.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT menu_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	had_settings = FileAccess.file_exists("user://settings.cfg")
	if had_settings:
		saved_settings = FileAccess.get_file_as_bytes("user://settings.cfg")
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _buttons(node: Node, found: Array) -> Array:
	for child in node.get_children():
		if child is Button:
			found.append(child)
		_buttons(child, found)
	return found

func _labels(node: Node, found: Array) -> Array:
	for child in node.get_children():
		if child is Label:
			found.append(child.text)
		elif child is Button:
			found.append(child.text)
		_labels(child, found)
	return found

func _texts(menu: Node) -> Array:
	return _labels(menu, [])

func _button_named(menu: Node, wanted: String) -> Button:
	for b in _buttons(menu, []):
		if b.text == wanted or b.name == wanted:
			return b
	return null

func _process(_delta: float) -> bool:
	frame += 1
	if frame > 60 * 120:
		_check("finished in time", false)
		_finish()
		return true
	if started or game.warming or game.game_state != "title" or frame < 5:
		return false
	started = true
	_run()   # a coroutine: it waits for the match to load, and quits itself in _finish()
	return false

func _run() -> void:
	var menu = game.screen
	var s = game.settings
	# ---------------------------------------------------------------- the main menu
	menu.open("main")
	var all: Array = _texts(menu)
	for wanted in ["SINGLEPLAYER", "MULTIPLAYER", "OPTIONS", "JOURNEY", "ARENA", "CO-OP", "FREE ROAM", "SOUND", "GRAPHICS", "CONTROLS", "EXIT"]:
		_check("main menu has %s" % wanted, all.has(wanted))
	_check("the old OPEN WORLD entry is gone", not all.has("OPEN WORLD") and not all.has("ARENA MATCH"))
	_check("ARENA appears twice (singleplayer and multiplayer)", all.count("ARENA") == 2)
	var coop := _button_named(menu, "CO-OP")
	_check("Co-op is shown but disabled, and says it is not built", coop != null and coop.disabled and all.any(func(t): return t.contains("NOT BUILT")))
	var journey := _button_named(menu, "JOURNEY")
	_check("Journey is focused first and enabled", journey != null and not journey.disabled and menu.get_viewport().gui_get_focus_owner() == journey)
	# ---------------------------------------------------------------- the exit confirmation
	_button_named(menu, "EXIT").pressed.emit()
	_check("EXIT asks first", menu.page == "exit" and _button_named(menu, "QUIT_YES") != null and _button_named(menu, "STAY") != null)
	_button_named(menu, "STAY").pressed.emit()
	_check("STAY goes back to the main menu", menu.page == "main")
	# ---------------------------------------------------------------- multiplayer entries
	menu.open_named("multiplayer_arena")
	_check("Multiplayer Arena is the room page for arenas", menu.page == "multiplayer" and menu.mp_kind == "arena" and menu.new_map >= 0 and not menu.is_world(menu.new_map))
	menu.open_named("multiplayer_roam")
	_check("Free Roam is the room page for the city (City to Moon, not Hell)", menu.page == "multiplayer" and menu.mp_kind == "roam" and menu.new_map == 10)
	_check("no multiplayer choice can reach Crawling Out of Hell", not menu.maps_of(true).has(11) and not menu.maps_of(false).has(11))
	menu.open_named("multiplayer_arena")
	menu.show_rooms([{"name": "hellroom", "arena": 11, "n": 1, "max": 6}, {"name": "cityroom", "arena": 10, "n": 1, "max": 6}, {"name": "pitroom", "arena": 4, "n": 2, "max": 6}])
	var rows: Array = menu.room_list.get_children().map(func(c): return String(c.name))
	_check("the Arena room list shows arena rooms only (no Journey, no city)", rows.has("row_pitroom") and not rows.has("row_hellroom") and not rows.has("row_cityroom"))
	menu.open_named("multiplayer_roam")
	menu.show_rooms([{"name": "cityroom", "arena": 10, "n": 1, "max": 6}, {"name": "pitroom", "arena": 4, "n": 2, "max": 6}])
	rows = menu.room_list.get_children().map(func(c): return String(c.name))
	_check("the Free Roam list shows city rooms only", rows.has("row_cityroom") and not rows.has("row_pitroom"))
	# ---------------------------------------------------------------- singleplayer arena: bots only
	game.mp.bot_count = 0
	menu.open_named("singleplayer_arena")
	_check("Singleplayer Arena has bots, no room", game.mp.bot_count >= 1 and not game.mp.connected() and game.arena_choice < game.SKY)
	_check("its page is the arena setup (not a world)", menu.page == "play" and not menu.is_world(game.arena_choice))
	# ---------------------------------------------------------------- the options pages
	menu.open("options_sound")
	for slider_name in ["master", "music", "sfx", "ambient"]:
		_check("Sound has a %s slider" % slider_name, menu.find_child(slider_name, true, false) is HSlider)
	for bus_name in ["Master", "Music", "SFX", "Ambient"]:
		_check("audio bus %s exists" % bus_name, AudioServer.get_bus_index(bus_name) >= 0)
	for pair in [["master", "Master", "master_volume"], ["music", "Music", "music_volume"], ["sfx", "SFX", "sfx_volume"], ["ambient", "Ambient", "ambient_volume"]]:
		var slider: HSlider = menu.find_child(pair[0], true, false)
		slider.value = 0.3
		var linear := db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(pair[1])))
		_check("the %s slider drives the %s bus (%.2f)" % [pair[0], pair[1], linear], absf(linear - 0.3) < 0.02)
	_check("game sound effects play on the SFX bus", game.audio_players[0].bus == "SFX" and game.audio_players_3d[0].bus == "SFX")
	menu.open("options_graphics")
	for wanted in ["DISPLAY MODE", "RESOLUTION", "V-SYNC", "FRAME LIMIT", "QUALITY PRESET", "SHADOWS", "EFFECTS", "LIGHTING", "TEXTURES", "ANTI-ALIASING", "RENDER SCALE"]:
		_check("Graphics has %s" % wanted, _texts(menu).has(wanted))
	# graphics choices reach the renderer
	s.set_preset(0)
	var viewport: Viewport = game.get_viewport()
	_check("LOW preset: no shadows, no glow, 75% render scale, no MSAA", not game.arena_key_light.shadow_enabled and not game.world_environment.environment.glow_enabled and absf(viewport.scaling_3d_scale - 0.75) < 0.001 and viewport.msaa_3d == Viewport.MSAA_DISABLED)
	s.set_preset(3)
	_check("ULTRA preset: 4x MSAA, full scale, 16x filtering", viewport.msaa_3d == Viewport.MSAA_4X and viewport.scaling_3d_scale == 1.0 and viewport.anisotropic_filtering_level == Viewport.ANISOTROPY_16X)
	s.effects = 0
	s.touch_quality()
	_check("one changed choice makes the preset CUSTOM, and effects scale particles down", s.quality == 4 and s.effects_scale() < 0.3)
	s.fps_cap = 2
	s.apply_display()
	_check("the frame limit is applied to the engine", Engine.max_fps == 60)
	s.fps_cap = 0
	s.apply_display()
	# persistence: another Settings reads back what was saved
	s.display_mode = 1
	s.resolution = 3
	s.vsync = false
	s.fps_cap = 3
	s.sfx_volume = 0.4
	s.ambient_volume = 0.6
	s.controller_sensitivity = 3.3
	s.deadzone = 0.31
	s.vibration = false
	s.shadows = 1
	s.save()
	var again = load("res://settings.gd").new(game)
	again.load_file()
	_check("display, quality, audio and controller settings persist", again.display_mode == 1 and again.resolution == 3 and not again.vsync and again.fps_cap == 3 and absf(again.sfx_volume - 0.4) < 0.001 and absf(again.ambient_volume - 0.6) < 0.001 and absf(again.controller_sensitivity - 3.3) < 0.001 and absf(again.deadzone - 0.31) < 0.001 and not again.vibration and again.shadows == 1)
	again.free() if again is Node else null
	# ---------------------------------------------------------------- controls: conflicts ask
	s.reset_keys()
	_check("W is Forward by default and in the InputMap", s.key_name("move_forward") == "W" and InputMap.action_has_event("move_forward", _key(KEY_W)))
	_check("binding S to Forward finds the conflict with Back", s.conflict("move_forward", "k", KEY_S) == "move_back")
	s.bind("move_forward", "k", KEY_S, "swap")
	_check("SWAP gives Back the old key", s.bindings["move_forward"][1] == KEY_S and s.bindings["move_back"][1] == KEY_W)
	s.reset_keys()
	s.bind("move_forward", "k", KEY_S, "clear")
	_check("UNBIND leaves Back unbound, and unbound has no event", s.key_name("move_back") == "UNBOUND" and not InputMap.action_has_event("move_back", _key(KEY_S)) and InputMap.action_get_events("move_back").filter(func(e): return e is InputEventKey).is_empty())
	s.reset_keys()
	menu.open("options_controls")
	_check("the key list has FORWARD and a reset button", menu.find_child("bind_move_forward", true, false) != null and menu.find_child("reset_keys", true, false) != null)
	menu.pending = {"pad": false, "id": "move_forward", "kind": "k", "code": KEY_S, "other": "move_back", "shown": "S"}
	menu.open("options_controls")
	_check("a pending conflict shows SWAP, UNBIND and CANCEL", menu.find_child("resolve_swap", true, false) != null and menu.find_child("resolve_clear", true, false) != null and menu.find_child("resolve_cancel", true, false) != null)
	menu.pending = {}
	# controller: bindings are in the InputMap, the look stick has its own actions
	_check("jump is on button A and fire on the right trigger", InputMap.action_get_events("jump").any(func(e): return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A) and InputMap.action_get_events("fire").any(func(e): return e is InputEventJoypadMotion and e.axis == JOY_AXIS_TRIGGER_RIGHT))
	_check("the right stick has look actions", InputMap.has_action("look_left") and InputMap.has_action("look_up"))
	s.deadzone = 0.4
	s.apply_keys()
	_check("the deadzone setting reaches the actions", absf(InputMap.action_get_deadzone("move_forward") - 0.4) < 0.001 and absf(InputMap.action_get_deadzone("look_left") - 0.4) < 0.001)
	s.bind_pad("jump", ["jb", JOY_BUTTON_Y, 0])
	_check("a controller rebind takes the button and swaps the other", s.pad["jump"][1] == JOY_BUTTON_Y and s.pad["weapon_prev"][1] == JOY_BUTTON_A)
	s.reset_pad()
	menu.controls_tab = "pad"
	menu.open("options_controls")
	_check("the controller tab lists its bindings and a reset", menu.find_child("pad_jump", true, false) != null and menu.find_child("reset_pad", true, false) != null)
	menu.controls_tab = "keys"
	# ---------------------------------------------------------------- Journey routing
	# As in the real game, the city is what stands behind the main menu when Journey is pressed.
	game._set_arena(10)
	menu.open("main")
	_button_named(menu, "JOURNEY").pressed.emit()
	_check("pressing Journey shows the loading page first", menu.page == "loading")
	var waited := 0
	while waited < 900 and (game.game_state != "playing" or game.warming):
		await process_frame
		waited += 1
	_check("the Journey button gets into the match (%d frames)" % waited, game.game_state == "playing" and not game.warming)
	_check("Journey starts Crawling Out of Hell, alone", game.arena_choice == 11 and game.sky_world != null and game.sky_world.get_script().resource_path == "res://sky/hell_world.gd" and not game.mp.connected() and game.mp.bot_count == 0)
	# The city behind the menu is replaced by the new world: it must not "recover" the player to
	# the sky first (they fell for a minute and landed in the fire).
	for i in 90:
		await physics_frame
	var start: Vector3 = game.arena_info.hell_start
	_check("after Journey starts the player stands on the start platform, not falling from the sky (y %.1f, start %.1f)" % [game.player.position.y, start.y], absf(game.player.position.y - start.y) < 3.0 and Vector2(game.player.position.x - start.x, game.player.position.z - start.z).length() < 5.0)
	_check("the grapple is locked in Journey (the campaign's rule is untouched)", not game.grapple_unlocked)
	# ---------------------------------------------------------------- the pause menu still works
	game.game_state = "paused"
	menu.open("pause")
	_check("the pause menu has Resume, Options and Main Menu", _button_named(menu, "RESUME") != null and _button_named(menu, "OPTIONS") != null and _button_named(menu, "MAIN MENU") != null)
	_button_named(menu, "OPTIONS").pressed.emit()
	_check("pause Options opens the same Sound page, and Done goes back to pause", menu.page == "options_sound" and menu.came_from == "pause")
	menu._leave_options()
	_check("back from options returns to the pause menu", menu.page == "pause")
	# ---------------------------------------------------------------- free roam builds the normal city
	game.game_state = "title"
	game._set_arena(10)
	_check("Free Roam's world is the normal city, not Hell", game.sky_world != null and game.sky_world.get_script().resource_path != "res://sky/hell_world.gd" and game.arena_choice == 10)
	_finish()

func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event
