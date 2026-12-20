extends SceneTree
# Deck16 release validation (strict: exits 1 on a failed check or when nothing ran):
#   godot --headless --path . --script res://tools/deck16_import_check.gd
#
# The imported UT99 assets live in the gitignored res://ut99_imported/dm_deck16/ and are NOT shared
# between git worktrees. When they are missing, ut99_arena.gd falls back to a stub arena so a build
# still starts. That is fine for an unrelated build, but it must never pass release validation:
# this test fails explicitly when the import is missing or when the stub is what gets built.
#
# It also launches Deck16 through the real singleplayer menu (main menu ARENA -> DECK 16 -> START
# MATCH) and checks the multiplayer menu routes DECK 16 to a new room, then proves the built arena is
# the genuine imported map (original geometry, collision, spawns, lifts, teleporters, slime, pickups
# and directed ReachSpec graph), not the fallback.

const SCENE_PATH := "res://ut99_imported/dm_deck16/deck16.scn"
const META_PATH := "res://ut99_imported/dm_deck16/deck16_arena.json"

var game: Node
var frame := 0
var started := false
var passed := 0
var failed := 0
var saved_settings: PackedByteArray = PackedByteArray()
var had_settings := false

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s%s" % ["PASS" if ok else "FAIL", name, (" (" + detail + ")") if not detail.is_empty() else ""])

func _finish() -> void:
	if had_settings:
		var out := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		out.store_buffer(saved_settings)
		out.close()
	elif FileAccess.file_exists("user://settings.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))
	game.mp.leave()
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT deck16_import_check passed=%d failed=%d" % [passed, failed])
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
	_run()
	return false

func _run() -> void:
	var menu = game.screen
	# ------------------------------------------------------------ the local import exists and loads
	_check("Deck16 imported scene exists at res://ut99_imported/dm_deck16/deck16.scn", ResourceLoader.exists(SCENE_PATH),
		"missing - copy ut99_imported/dm_deck16 from a worktree that has it, or run tools/ut99_convert.py and tools/ut99_import.gd")
	_check("Deck16 arena metadata exists at res://ut99_imported/dm_deck16/deck16_arena.json", FileAccess.file_exists(META_PATH),
		"missing - see AGENTS.md for the local UT99 import steps")
	if not ResourceLoader.exists(SCENE_PATH) or not FileAccess.file_exists(META_PATH):
		_finish()
		return
	var packed = ResourceLoader.load(SCENE_PATH)
	_check("Deck16 scene loads as a PackedScene", packed is PackedScene)
	var meta_text := FileAccess.get_file_as_string(META_PATH)
	var data = JSON.parse_string(meta_text)
	_check("Deck16 metadata parses as JSON", data is Dictionary)
	if not (packed is PackedScene) or not (data is Dictionary):
		_finish()
		return
	_check("Deck16 metadata has the original spawns (%d)" % data.get("spawns", []).size(), data.get("spawns", []).size() >= 10)
	_check("Deck16 metadata has the twin lifts (%d)" % data.get("movers", []).size(), data.get("movers", []).size() >= 2)
	_check("Deck16 metadata has the teleporters (%d)" % data.get("teleporters", []).size(), data.get("teleporters", []).size() >= 2)
	_check("Deck16 metadata has the slime zones (%d)" % data.get("zones", []).size(), data.get("zones", []).size() >= 1)
	_check("Deck16 metadata has the ReachSpec graph (%d nodes, %d edges)" % [data.get("nav_nodes", {}).size(), data.get("directed_edges", []).size()],
		data.get("nav_nodes", {}).size() >= 100 and data.get("directed_edges", []).size() >= 100)
	_check("Deck16 metadata has the original pickups (%d)" % data.get("pickups", []).size(), data.get("pickups", []).size() >= 10)

	# ------------------------------------------------------------ singleplayer menu launch
	menu.open("main")
	var arena_entries: Array = []
	for b in _buttons(menu, []):
		if b.text == "ARENA":
			arena_entries.append(b)
	_check("the main menu has both ARENA entries", arena_entries.size() == 2, "found %d" % arena_entries.size())
	if arena_entries.size() < 2:
		_finish()
		return
	arena_entries[0].pressed.emit()   # SINGLEPLAYER -> ARENA
	_check("singleplayer ARENA opens the arena setup page", menu.page == "play", "page is " + str(menu.page))
	var steps := 0
	while menu.selection() != MapCatalog.DECK16 and steps < MapCatalog.ARENA_COUNT:
		var forward: Button = _button_named(menu, "arena_forward")
		if forward == null:
			break
		forward.pressed.emit()
		steps += 1
	_check("the singleplayer map chooser reaches DECK 16", menu.selection() == MapCatalog.DECK16, "choices stepped: %d, index %d" % [steps, menu.selection()])
	_check("the setup page names DECK 16", _labels(menu, []).has("DECK 16"))
	var start: Button = _button_named(menu, "start")
	_check("the arena setup has START MATCH", start != null)
	if start == null:
		_finish()
		return
	start.pressed.emit()
	var waited := 0
	while waited < 900 and (game.game_state != "playing" or game.warming):
		await process_frame
		waited += 1
	_check("START MATCH launches DECK 16 (%d frames)" % waited, game.game_state == "playing" and not game.warming and game.arena_choice == MapCatalog.DECK16)
	_check("singleplayer DECK 16 is against bots with no room", not game.mp.connected() and game.mp.bot_count >= 1)
	_check_genuine_arena("singleplayer")

	# ------------------------------------------------------------ multiplayer menu routing
	game.game_state = "title"
	game.mp.leave()
	menu.open("main")
	var mp_entries: Array = []
	for b in _buttons(menu, []):
		if b.text == "ARENA":
			mp_entries.append(b)
	mp_entries[1].pressed.emit()   # MULTIPLAYER -> ARENA
	_check("multiplayer ARENA opens the room page", menu.page == "multiplayer" and menu.mp_kind == "arena")
	_check("the arena room list offers six maps, DECK 16 included", menu.maps_of(false).size() == MapCatalog.ARENA_COUNT and menu.maps_of(false).has(MapCatalog.DECK16))
	var mp_steps := 0
	while menu.new_map != MapCatalog.DECK16 and mp_steps < 12:
		var forward: Button = _button_named(menu, "new_map_forward")
		if forward == null:
			break
		forward.pressed.emit()
		mp_steps += 1
	_check("the multiplayer room chooser reaches DECK 16", menu.new_map == MapCatalog.DECK16, "choices stepped: %d, index %d" % [mp_steps, menu.new_map])
	_check("the room page names DECK 16", _labels(menu, []).has("DECK 16"))
	menu._join("deck16_import_check")
	_check("GO passes DECK 16 to the new room", game.mp.wanted_arena == MapCatalog.DECK16)
	game.mp.leave()
	# The host moving a room to DECK 16 rebuilds the genuine arena.
	game._set_arena(MapCatalog.BRIDGEWORKS)
	game._set_arena(MapCatalog.DECK16)
	_check("the room arena path selects DECK 16", game.arena_choice == MapCatalog.DECK16)
	_check_genuine_arena("multiplayer room")
	_finish()

func _check_genuine_arena(who: String) -> void:
	var info: Dictionary = game.arena_info
	_check(who + ": DECK 16 builds the genuine imported map, not the stub",
		bool(info.get("strict_nav_graph", false)) and info.get("nav_lifts", {}).size() > 0 and
		info.get("spawn_points", []).size() >= 10 and info.get("teleports", []).size() >= 1 and
		info.get("hazard_boxes", []).size() >= 1 and info.get("pickups", []).size() >= 10 and
		info.get("nav_directed_edges", []).size() >= 100,
		"spawns %d, lifts %d, teleports %d, hazards %d, pickups %d, directed edges %d" % [
			info.get("spawn_points", []).size(), info.get("nav_lifts", {}).size(),
			info.get("teleports", []).size(), info.get("hazard_boxes", []).size(),
			info.get("pickups", []).size(), info.get("nav_directed_edges", []).size()])
	_check(who + ": the imported scene and its geometry/collision are in the arena",
		game.arena_root.find_child("Deck16", true, false) != null and
		game.arena_root.find_child("WorldGeometry", true, false) != null and
		game.arena_root.find_child("StubFloor", true, false) == null and
		game.arena_root.find_children("*", "CollisionShape3D", true, false).size() >= 1 and
		game.arena_root.find_children("*", "MeshInstance3D", true, false).size() >= 10,
		"collision shapes: %d, mesh instances: %d" % [
			game.arena_root.find_children("*", "CollisionShape3D", true, false).size(),
			game.arena_root.find_children("*", "MeshInstance3D", true, false).size()])
	_check(who + ": the twin-lift controller is wired", game.arena_root.find_child("Deck16Lifts", false, false) != null)
