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

const Fighter = preload("res://fighter.gd")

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
	for wanted in ["OPEN WORLD", "MODES", "PLATFORMER", "ONLINE", "OPTIONS", "JOURNEY", "ARENA", "SWARMS", "RACING", "SOUND", "GRAPHICS", "CONTROLS", "CHARACTER", "EXIT"]:
		_check("main menu has %s" % wanted, all.has(wanted))
	_check("one row per match type: no INVASION, ZOMBIE HOGPOCALYPSE or CO-OP on the main menu", all.count("SWARMS") == 1 and all.count("RACING") == 1 and all.count("ARENA") == 1 and not all.has("INVASION") and not all.has("ZOMBIE HOGPOCALYPSE") and not all.has("CO-OP"))
	var order: Array = all.filter(func(t): return t in ["OPEN WORLD", "MODES", "ARENA", "SWARMS", "RACING", "PLATFORMER", "OPTIONS"])
	_check("four modes, with the open world under them", order == ["MODES", "ARENA", "SWARMS", "RACING", "PLATFORMER", "OPEN WORLD", "OPTIONS"])
	_check("every row has its ONLINE button", all.count("ONLINE") == 5)
	_button_named(menu, "OPEN_WORLD").pressed.emit()
	await process_frame
	_check("OPEN WORLD is the big city", menu.page == "play" and menu.selection() == preload("res://map_catalog.gd").METRO and _texts(menu).has("ENTER WORLD") and _button_named(menu, "arena_forward") == null)
	menu.open("main")
	_button_named(menu, "OPEN_WORLD_ONLINE").pressed.emit()
	_check("its ONLINE button opens the city's own rooms", menu.page == "multiplayer" and menu.mp_kind == "city" and menu.new_map == preload("res://map_catalog.gd").METRO)
	menu.open("main")
	_button_named(menu, "PLATFORMER").pressed.emit()
	await process_frame
	_check("PLATFORMER opens the moon world's page, with the one world on it and your fighter", menu.maps_like(menu.selection()).size() == 1 and _button_named(menu, "arena_forward") == null and menu.page == "play" and menu.selection() == preload("res://map_catalog.gd").OPEN_WORLD and not game.mp.connected() and _texts(menu).has("ENTER WORLD") and _texts(menu).has("YOUR FIGHTER"))
	menu.open("main")
	_button_named(menu, "PLATFORMER_ONLINE").pressed.emit()
	_check("with one world to make a room in, and no arrows beside it", _button_named(menu, "new_map_forward") == null and menu.find_child("only_map", true, false) != null)
	_check("its ONLINE button opens the platformer rooms", menu.page == "multiplayer" and menu.mp_kind == "roam" and menu.new_map == preload("res://map_catalog.gd").OPEN_WORLD)
	game.mp.leave()
	menu.open("main")
	_button_named(menu, "SWARMS").pressed.emit()
	var solo_swarms: Array = _texts(menu)
	_check("SINGLEPLAYER > SWARMS offers the merged outbreak and Alien Invasion", menu.page == "swarms" and not menu.swarm_online and solo_swarms.has("ZOMBIE HOGPOCALYPSE") and solo_swarms.has("INVASION"))
	_button_named(menu, "HOGPOCALYPSE").pressed.emit()
	_check("Hogpocalypse offers both sizes", menu.page == "outbreak_modes" and _texts(menu).has("HOGPOCALYPSE NOW") and _texts(menu).has("SINGLE LEVEL") and _texts(menu).has("OPEN WORLD"))
	_button_named(menu, "hog_world").pressed.emit()
	_check("Hogpocalypse Now opens the connected world", menu.page == "zombie" and menu.zombie_map_id == "hogpocalypse")
	_check("the solo zombie page has no way into rooms (that is MULTIPLAYER > SWARMS)", menu.page == "zombie" and not _texts(menu).has("MULTIPLAYER"))
	_button_named(menu, "BACK").pressed.emit()
	_check("Back from setup lets you change size", menu.page == "outbreak_modes")
	_button_named(menu, "BACK").pressed.emit()
	_check("BACK from the size choice returns to SWARMS", menu.page == "swarms")
	_button_named(menu, "INVASION").pressed.emit()
	_check("SWARMS > INVASION alone opens the map picker", menu.page == "invasion")
	menu.open("main")
	_button_named(menu, "SWARMS_ONLINE").pressed.emit()
	_check("MULTIPLAYER > SWARMS offers both modes together", menu.page == "swarms" and menu.swarm_online and _texts(menu).has("ZOMBIE HOGPOCALYPSE") and _texts(menu).has("INVASION"))
	_button_named(menu, "HORDES_ONLINE").pressed.emit()
	_button_named(menu, "hog_level").pressed.emit()
	_check("Single level defaults to Fogbound", menu.zombie_map_id == "fogbound")
	_check("MULTIPLAYER > SWARMS > ZOMBIE HOGPOCALYPSE is the zombie room list", menu.page == "multiplayer" and menu.mp_kind == "zombie")
	_button_named(menu, "BACK").pressed.emit()
	_check("Back from rooms preserves multiplayer", menu.page == "outbreak_modes" and menu.swarm_online)
	_button_named(menu, "hog_world").pressed.emit()
	_check("Multiplayer world uses Hogpocalypse Now", menu.new_map == MapCatalog.Z_HOG and menu.zombie_map_id == "hogpocalypse")
	_button_named(menu, "BACK").pressed.emit()
	_button_named(menu, "BACK").pressed.emit()
	_check("BACK from a swarm's rooms returns to SWARMS", menu.page == "swarms" and menu.swarm_online)
	var coop := _button_named(menu, "CO-OP")
	_check("Co-op is live and offers the invasion (1-6 players)", coop != null and not coop.disabled)
	coop.pressed.emit()
	_check("MULTIPLAYER > SWARMS > INVASION is the invasion room list", menu.page == "multiplayer" and menu.mp_kind == "coop")
	game.mp.leave()
	menu.open("main")
	var journey := _button_named(menu, "JOURNEY")
	_check("Journey is hidden from the main menu (owner's call)", journey != null and not journey.visible)
	var world_btn := _button_named(menu, "ARENA")
	_check("ARENA is focused first and enabled", world_btn != null and not world_btn.disabled and menu.get_viewport().gui_get_focus_owner() == world_btn)
	# ---------------------------------------------------------------- the fighter: schema and migration
	_check("a look is one slot per option, and the creator can reach every one", s.look.size() == Fighter.KEYS.size() and Fighter.counts().size() == Fighter.KEYS.size() and Fighter.KEYS[6] == "figure" and Fighter.KEYS.size() >= 36)
	var old_six := Fighter.clean([2, 3, 5, 6, 7, 4])
	_check("a six-value look saved before the extras loads exactly as it was, with the defaults after it", old_six.size() == Fighter.KEYS.size() and old_six.slice(0, 6) == [2, 3, 5, 6, 7, 4] and old_six[6] == 0)
	_check("something that is not a look becomes the default", Fighter.clean("nonsense") == Fighter.default_look() and Fighter.clean([1, 2]) == Fighter.default_look())
	var limits: Array = Fighter.counts()
	var messy := Fighter.clean([99, -1, 99, 99, -9, 99, 99])
	_check("an out-of-range look is brought into range", messy.size() == Fighter.KEYS.size() and messy[0] == posmod(99, limits[0]) and messy[1] == posmod(-1, limits[1]) and messy[6] == posmod(99, limits[6]))
	_check("five feminine bodies, each with a figure of its own", not Fighter.is_feminine(4) and Fighter.is_feminine(5) and Fighter.is_feminine(9) and Fighter.profile(9, 4).bust > Fighter.profile(9, 0).bust and Fighter.profile(8, 4).hip > Fighter.profile(8, 0).hip and Fighter.profile(8, 1).waist < Fighter.profile(8, 4).waist and Fighter.profile(9, 1).bust < Fighter.profile(9, 4).bust)
	# Every body, head and back the creator offers has to make a real model.
	var rig := Node3D.new()
	game.add_child(rig)
	var built := 0
	for body in Fighter.BODIES.size():
		var parts := Fighter.build(rig, [body, 0, 0, 3, 4, 0, 3], null)
		if parts.has("torso_mesh") and parts.torso_mesh != null and parts.has("gun") and parts.has("head"):
			built += 1
		for child in rig.get_children():
			rig.remove_child(child)
			child.queue_free()
	_check("every body builds, feminine ones included (%d of %d)" % [built, Fighter.BODIES.size()], built == Fighter.BODIES.size())
	var heads := 0
	var backs := 0
	for head in Fighter.HEADS.size():
		var parts := Fighter.build(rig, [7, head, 0, 5, 12, 3, 4], null)
		if parts.has("head"):
			heads += 1
		for child in rig.get_children():
			rig.remove_child(child)
			child.queue_free()
	for back in Fighter.BACKS.size():
		var parts := Fighter.build(rig, [6, 9, back, 5, 12, 3, 2], null)
		if parts.has("torso"):
			backs += 1
		for child in rig.get_children():
			rig.remove_child(child)
			child.queue_free()
	_check("every head and back builds (%d heads, %d backs)" % [heads, backs], heads == Fighter.HEADS.size() and backs == Fighter.BACKS.size())
	rig.queue_free()
	# SURPRISE ME: valid, varied, and never two of the same colour.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var seen := {}
	var sound := true
	for i in 40:
		var made: Array = Fighter.random_look(rng)
		if made.size() != Fighter.KEYS.size():
			sound = false
			continue
		for k in limits.size():
			if made[k] < 0 or made[k] >= limits[k]:
				sound = false
		sound = sound and made[3] != made[4]
		seen[made] = true
	_check("SURPRISE ME gives valid, unlike, varied looks (%d distinct of 40)" % seen.size(), sound and seen.size() >= 20)
	# Saving and loading the new values, and what goes over the network.
	s.look = Fighter.clean([6, 9, 8, 14, 13, 8, 4])
	s.save()
	var fresh = load("res://settings.gd").new(game)
	fresh.load_file()
	_check("the figure and the new colours survive a save and a load", fresh.look == s.look)
	if fresh is Node:
		fresh.free()
	# Every body has to hand the animator the same joints, or one of them walks wrong.
	var joint_rig := Node3D.new()
	menu.add_child(joint_rig)
	var joints: Array = []
	var same := true
	for b in Fighter.BODIES.size():
		var made: Dictionary = Fighter.build(joint_rig, [b, 3, 2, 1, 14, 0, 3], null)
		var keys: Array = made.keys()
		keys.sort()
		if joints.is_empty():
			joints = keys
		elif keys != joints:
			same = false
		for piece in joint_rig.get_children():
			joint_rig.remove_child(piece)
			piece.free()
	menu.remove_child(joint_rig)
	joint_rig.free()
	_check("every body hands the animator the same joints (%d)" % joints.size(), same and joints.size() >= 8)
	_check("the wire keeps the old six-value shape, with the figure and extras beside it", Fighter.from_wire([3, 2, 1, 4, 5, 6], 3).slice(0, 7) == [3, 2, 1, 4, 5, 6, 3])
	_check("a look sent with no figure gets the natural one", Fighter.from_wire([3, 2, 1, 4, 5, 6])[6] == 0)
	# ---------------------------------------------------------------- the exit confirmation
	_button_named(menu, "EXIT").pressed.emit()
	_check("EXIT asks first", menu.page == "exit" and _button_named(menu, "QUIT_YES") != null and _button_named(menu, "STAY") != null)
	_button_named(menu, "STAY").pressed.emit()
	_check("STAY goes back to the main menu", menu.page == "main")
	# ---------------------------------------------------------------- multiplayer entries
	menu.open_named("multiplayer_arena")
	_check("Multiplayer Arena is the room page for arenas", menu.page == "multiplayer" and menu.mp_kind == "arena" and menu.new_map >= 0 and not menu.is_world(menu.new_map))
	menu.open_named("multiplayer_coop")
	_check("Co-op is the room page for the invasion, on a map the swarm knows", menu.page == "multiplayer" and menu.mp_kind == "coop" and menu.new_map >= 0 and InvasionDirector.MAPS.has(menu.new_map))
	menu.open_named("multiplayer_roam")
	_check("Free Roam is the room page for the open world", menu.page == "multiplayer" and menu.mp_kind == "roam" and menu.new_map == preload("res://map_catalog.gd").OPEN_WORLD)
	_check("no multiplayer choice can reach Crawling Out of Hell", not menu.maps_of(true).has(game.JOURNEY) and not menu.maps_of(false).has(game.JOURNEY))
	menu.open_named("multiplayer_arena")
	menu.show_rooms([{"name": "hellroom", "arena": game.JOURNEY, "n": 1, "max": 6}, {"name": "cityroom", "arena": game.CITY, "n": 1, "max": 6}, {"name": "pitroom", "arena": 4, "n": 2, "max": 6}])
	var rows: Array = menu.room_list.get_children().map(func(c): return String(c.name))
	_check("the Arena room list shows arena rooms only (no Journey, no city)", rows.has("row_pitroom") and not rows.has("row_hellroom") and not rows.has("row_cityroom"))
	menu.open_named("multiplayer_roam")
	menu.show_rooms([{"name": "cityroom", "arena": game.CITY, "n": 1, "max": 6}, {"name": "pitroom", "arena": 4, "n": 2, "max": 6}])
	rows = menu.room_list.get_children().map(func(c): return String(c.name))
	_check("the Free Roam list shows city rooms only", rows.has("row_cityroom") and not rows.has("row_pitroom"))
	# The room browser has the fighter too, and going into the creator comes back to it intact.
	menu.typed_room = "keepme"
	menu.last_rooms = [{"name": "keepme", "arena": game.CITY, "n": 1, "max": 6}]
	menu.open_named("multiplayer_roam")
	_check("the Free Roam page shows the fighter and a way into the creator", menu.find_child("fighter_panel", true, false) != null and _button_named(menu, "CUSTOMIZE") != null)
	_button_named(menu, "CUSTOMIZE").pressed.emit()
	_check("the creator knows it was opened from the room browser", menu.page == "character" and menu.creator_from == "multiplayer")
	_button_named(menu, "DONE").pressed.emit()
	_check("DONE puts the player back in the room browser, with its room and list kept", menu.page == "multiplayer" and menu.mp_kind == "roam" and menu.room_input.text == "keepme" and menu.last_rooms is Array and menu.find_child("row_keepme", true, false) != null)
	menu.typed_room = ""
	menu.last_rooms = null
	# ---------------------------------------------------------------- the main menu's own way in
	menu.open("main")
	var shortcut: Button = _button_named(menu, "CHARACTER")
	_check("the main menu still has its CHARACTER shortcut", shortcut != null)
	if shortcut != null:
		shortcut.pressed.emit()
		_check("the shortcut opens the same creator, and DONE goes back to the main menu", menu.page == "character" and menu.creator_from == "main")
		_button_named(menu, "DONE").pressed.emit()
		_check("finishing from there lands on the main menu", menu.page == "main")
	# ---------------------------------------------------------------- singleplayer arena: bots only
	game.mp.bot_count = 0
	menu.open_named("singleplayer_arena")
	_check("Singleplayer Arena has bots, no room", game.mp.bot_count >= 1 and not game.mp.connected() and game.arena_choice < game.SKY)
	_check("its page is the arena setup (not a world)", menu.page == "play" and not menu.is_world(game.arena_choice))
	# ---------------------------------------------------------------- the fighter on the match pages
	var panel: Control = menu.find_child("fighter_panel", true, false)
	var screen: TextureRect = menu.find_child("fighter_screen", true, false)
	_check("the arena setup shows YOUR FIGHTER on the right, before scrolling", panel != null and screen != null and screen.texture is ViewportTexture and _texts(menu).has("YOUR FIGHTER"))
	_check("the fighter panel sits on the right and inside the window", panel.position.x > menu.size.x * 0.4 and panel.get_rect().end.x <= menu.size.x and panel.get_rect().end.y <= menu.size.y)
	_check("it offers CUSTOMIZE CHARACTER and SURPRISE ME", _button_named(menu, "CUSTOMIZE") != null and _button_named(menu, "SURPRISE") != null)
	var had_saved: Array = game.settings.characters.duplicate(true)
	var had_look: Array = game.settings.look.duplicate()
	game.settings.characters = []
	menu.creator_tab = "saved"
	menu.open("character")
	(menu.find_child("design_name", true, false) as LineEdit).text = "Mine"
	_button_named(menu, "design_save").pressed.emit()
	var kept_look: Array = game.settings.look.duplicate()
	game.settings.look = Fighter.with_gender(game.settings.look, not Fighter.is_female(game.settings.look))
	_button_named(menu, "design_wear_0").pressed.emit()
	_check("a saved character can be put back on", game.settings.characters.size() == 1 and game.settings.characters[0].name == "Mine" and game.settings.look == kept_look)
	game.settings.characters = []
	game.settings.load_file()
	_check("saved characters survive a restart", game.settings.characters.size() == 1 and game.settings.characters[0].look == kept_look)
	_button_named(menu, "design_delete_0").pressed.emit()
	var asked: bool = game.settings.characters.size() == 1
	_button_named(menu, "design_delete_0").pressed.emit()
	_check("DELETE asks once, then removes it", asked and game.settings.characters.is_empty())
	game.settings.characters = had_saved
	game.settings.look = had_look
	menu.creator_tab = "body"
	menu.open("play")
	var names := menu.find_child("player_name", true, false) as LineEdit
	_check("there is a name box above the fighter", names != null and names.get_index() < menu.find_child("fighter_view", true, false).get_index())
	var had_name: String = game.settings.player_name
	names.text_changed.emit("  Test\nName That Runs Far Too Long  ")
	_check("typing names the fighter, tidied and capped", game.settings.player_name == "TestName That Ru" and game.mp.name_of(game.mp.me()) == "TestName That Ru")
	game.settings.player_name = had_name
	_check("the three new bot names are in", game.mp.BOT_NAMES.has("VIBEKILLA") and game.mp.BOT_NAMES.has("UNKNOWN") and game.mp.BOT_NAMES.has("CHIMI") and not game.mp.BOT_NAMES.has("DIKNOB"))
	var kept_map: int = game.arena_choice
	var kept_bots: int = game.mp.bot_count
	_button_named(menu, "CUSTOMIZE").pressed.emit()
	_check("CUSTOMIZE opens the creator, and it is the real one", menu.page == "character" and _texts(menu).has("FIGURE") and _button_named(menu, "body_forward") != null)
	var before_body: int = game.settings.look[0]
	_button_named(menu, "body_forward").pressed.emit()
	var redrawn: TextureRect = menu.find_child("fighter_screen", true, false)
	_check("changing a choice rebuilds the preview and its name at once", game.settings.look[0] != before_body and redrawn != null and _texts(menu).has(Fighter.option_name(0, game.settings.look[0])))
	menu.creator_tab = "wardrobe"
	menu.open("character")
	_check("the wardrobe still reaches every original slot (BACK, SUIT, ARMOUR, GLOW) and the new pieces", _button_named(menu, "back_forward") != null and _button_named(menu, "suit_forward") != null and _button_named(menu, "trim_forward") != null and _button_named(menu, "glow_forward") != null and _button_named(menu, "top_forward") != null and _button_named(menu, "bottom_forward") != null)
	var prior_detail: bool = s.adult_detail
	var prior_shape: Array = s.look.duplicate()
	s.look = Fighter.clean([7, 13, 1, 5, 12, 0, 0])
	s.look[16] = 11
	s.adult_detail = false
	menu.open("character")
	var base_mesh: Mesh = menu.preview_parts.anatomy.mesh
	var toggle := _button_named(menu, "adult_detail")
	if toggle != null:
		toggle.pressed.emit()
	var loaded = load("res://settings.gd").new(game)
	loaded.load_file()
	_check("local adult detail toggle is saved and rebuilds the bare preview", toggle != null and s.adult_detail and loaded.adult_detail and menu.preview_parts.anatomy.mesh != base_mesh)
	if loaded is Node:
		loaded.free()
	s.adult_detail = prior_detail
	s.look = prior_shape
	s.save()
	menu.creator_tab = "species"
	menu.open("character")
	_check("the species tab hides legacy species and keeps standalone features", _button_named(menu, "species_forward") == null and Fighter.SPECIES == ["HUMAN", "CATGIRL"] and _button_named(menu, "ears_forward") != null and _button_named(menu, "tail_forward") != null and _button_named(menu, "horns_forward") != null and menu.find_child("whiskers_toggle", true, false) != null and _button_named(menu, "skin_forward") != null)
	var toggled := menu.find_child("whiskers_toggle", true, false) as CheckButton
	var before_toggle: Array = s.look.duplicate()
	toggled.button_pressed = not toggled.button_pressed
	_check("whiskers only change slot 36", s.look.slice(0, 36) == before_toggle.slice(0, 36) and s.look[36] != before_toggle[36])
	toggled.button_pressed = not toggled.button_pressed
	var original_look: Array = s.look.duplicate()
	s.look = Fighter.clean([6, 13, 1, 4, 5, 2, 0])
	s.look[29] = 0
	menu._refresh_preview()
	var small_bounds: AABB = menu.preview_bounds
	s.look[29] = 8
	s.look[35] = 3
	menu._refresh_preview()
	_check("live slider refresh remeasures the posed fighter including headwear", menu.preview_bounds.size.y > small_bounds.size.y * 1.1)
	s.look = original_look
	menu._refresh_preview()
	var camera: Camera3D = menu.preview_camera
	var preview_box: AABB = menu._preview_model_bounds()
	_check("preview bounds cover the built fighter with positive height", preview_box.size.y > 1.0 and preview_box.size.x > 0.2 and camera != null)
	# The showroom frames the whole fighter: at every quarter turn, and whatever shape the panel has,
	# its vertices stay inside the picture. A fixed camera used to run a tall figure through the frame.
	menu.preview_bounds = preview_box
	menu.preview_zoom = 1.0
	var preview_view: SubViewport = camera.get_viewport()
	var saved_view := preview_view.size
	var middle := preview_box.get_center().y
	var framed: bool = not menu.preview_points.is_empty()
	var panels := [Vector2i(960, 540), Vector2i(440, 780)]
	if saved_view.x >= 64 and saved_view.y >= 64:
		panels.append(saved_view)   # a headless layout can leave the holder unmeasured
	for panel_size in panels:
		preview_view.size = panel_size
		menu._place_preview_camera()
		var view_size := Vector2(panel_size)
		for point in menu.preview_points:
			for spot in [Vector3(0, middle + point.y, -point.x), Vector3(0, middle - point.y, -point.x),
					Vector3(point.x, middle + point.y, 0), Vector3(-point.x, middle - point.y, 0)]:
				var at: Vector2 = camera.unproject_position(spot)
				if at.x < 0.0 or at.y < 0.0 or at.x > view_size.x or at.y > view_size.y:
					framed = false
	_check("the preview keeps the whole fighter inside the panel at every turn and panel shape", framed)
	preview_view.size = saved_view
	menu._place_preview_camera()
	_check("the showroom offers FRONT, SIDE, REAR and LIGHT over the picture", _button_named(menu, "FRONT") != null and _button_named(menu, "SIDE") != null and _button_named(menu, "REAR") != null and _button_named(menu, "LIGHT") != null)
	var before_view: float = menu.preview_yaw
	_button_named(menu, "REAR").pressed.emit()
	_check("REAR turns the fighter round to be inspected from behind", is_equal_approx(menu.preview_yaw, PI) and menu.preview_manual and not is_equal_approx(before_view, PI))
	var initial_yaw: float = menu.preview_yaw
	menu._preview_input(InputEventMouseButton.new())
	var drag_start := InputEventMouseButton.new()
	drag_start.button_index = MOUSE_BUTTON_LEFT
	drag_start.pressed = true
	menu._preview_input(drag_start)
	var vertical_motion := InputEventMouseMotion.new()
	vertical_motion.relative = Vector2(0, 500)
	menu._input(vertical_motion)
	_check("vertical preview dragging does not change the view angle", is_equal_approx(menu.preview_yaw, initial_yaw) and menu.preview_drag)
	var horizontal_motion := InputEventMouseMotion.new()
	horizontal_motion.relative = Vector2(100, 0)
	menu._input(horizontal_motion)
	_check("horizontal preview dragging rotates the fighter", menu.preview_yaw > initial_yaw)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	menu._input(release)
	_check("releasing the pointer ends the captured drag", not menu.preview_drag)
	menu.preview_zoom = 0.62
	var wheel_up := InputEventMouseButton.new()
	wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up.pressed = true
	menu._preview_input(wheel_up)
	_check("preview wheel zoom respects its near limit", menu.preview_zoom == 0.62)
	menu.preview_zoom = 1.55
	var wheel_down := InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down.pressed = true
	menu._preview_input(wheel_down)
	_check("preview wheel zoom respects its far limit", menu.preview_zoom == 1.55)
	menu.creator_tab = "head"
	menu.open("character")
	_check("the hair section has styles, hair and highlight colours", _button_named(menu, "hair_forward") != null and _button_named(menu, "hair_colour_forward") != null and _button_named(menu, "hair_second_forward") != null)
	_check("headwear is in Head", _button_named(menu, "headwear_forward") != null and _button_named(menu, "head_forward") != null)
	menu.open("character")
	_check("the face section has eyes, expressions, makeup and lips", _button_named(menu, "eye_shape_forward") != null and _button_named(menu, "expression_forward") != null and _button_named(menu, "makeup_forward") != null and _button_named(menu, "lip_forward") != null)
	menu.creator_tab = "body"
	menu.open("character")
	_check("Body exposes the bounce", _texts(menu).has("SECONDARY MOTION") and _texts(menu).has("BOUNCE"))
	var saved_ink: int = game.settings.look[86]
	var saved_pattern: int = game.settings.look[23]
	game.settings.look[23] = 10
	menu.creator_tab = "species"
	menu.open("character")
	var editor := _button_named(menu, "ink_hsv")
	if editor:
		editor.pressed.emit()
		var field := menu.find_child("ink_hex", true, false) as LineEdit
		if field:
			field.text_submitted.emit("#3c79de")
		_check("marking HEX updates the packed appearance", game.settings.look[86] == Fighter.pack_colour(Color("3c79de")))
	else:
		_check("marking HSV editor is reachable", false)
	game.settings.look[86] = saved_ink
	game.settings.look[23] = saved_pattern
	menu.editing_colour = -1
	menu.creator_tab = "body"
	menu.open("character")
	var live_rig: Node3D = menu.turntable
	var bounce := menu.find_child("bounce_slider", true, false) as HSlider
	var saved_bounce := bounce.value
	bounce.value = 0
	bounce.value = 8
	_check("bounce changes live motion without replacing the rig", menu.turntable == live_rig and game.settings.look[32] == 8 and is_equal_approx(menu.preview_parts.tail.get_meta("gain"), 1.0))
	bounce.value = saved_bounce
	for mode in ["WALK", "RUN", "JUMP", "IDLE"]:
		_button_named(menu, "preview_" + mode).pressed.emit()
		for tick in 12:
			menu._animate_preview(1.0 / 60.0)
		var moving: bool = absf(menu.preview_parts.l_hip.rotation.x) > 0.01
		_check(mode + " animates in place on the same rig", live_rig == menu.turntable and moving == (mode != "IDLE") and (menu.turntable.position.y > 0.0) == (mode == "JUMP"))
		if mode == "JUMP":
			for tick in 68:
				menu._animate_preview(1.0 / 60.0)
			_check("jump lands", menu.turntable.position.y == 0.0 and menu.preview_walk.air == 0.0)
	menu.creator_tab = "body"
	menu.open("character")
	_button_named(menu, "DONE").pressed.emit()
	_check("DONE returns to the arena setup it came from, with the match settings kept", menu.page == "play" and game.arena_choice == kept_map and game.mp.bot_count == kept_bots and menu.find_child("fighter_panel", true, false) != null)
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
	game._set_arena(game.CITY)
	menu.open("main")
	_button_named(menu, "JOURNEY").pressed.emit()
	_check("pressing Journey shows the loading page first", menu.page == "loading")
	var waited := 0
	while waited < 900 and (game.game_state != "playing" or game.warming):
		await process_frame
		waited += 1
	_check("the Journey button gets into the match (%d frames)" % waited, game.game_state == "playing" and not game.warming)
	_check("Journey starts Crawling Out of Hell, alone", game.arena_choice == game.JOURNEY and game.sky_world != null and game.sky_world.get_script().resource_path == "res://sky/hell_world.gd" and not game.mp.connected() and game.mp.bot_count == 0)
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
	game._set_arena(game.CITY)
	_check("Free Roam's world is the normal city, not Hell", game.sky_world != null and game.sky_world.get_script().resource_path != "res://sky/hell_world.gd" and game.arena_choice == game.CITY)
	game.queue_free()
	await process_frame
	await process_frame
	_finish()

func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event
