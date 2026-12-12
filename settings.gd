extends RefCounted
# Keys, sound, mouse and match choices, remembered between sessions.

const PATH := "user://settings.cfg"
# id, name shown in Options, default ("k" key or "m" mouse button)
const ACTIONS := [
	["move_forward", "FORWARD", "k", KEY_W],
	["move_back", "BACK", "k", KEY_S],
	["move_left", "LEFT / DODGE", "k", KEY_A],
	["move_right", "RIGHT / DODGE", "k", KEY_D],
	["jump", "JUMP / GLIDE", "k", KEY_SPACE],
	["sprint", "SPRINT", "k", KEY_SHIFT],
	["crouch", "CROUCH / SLIDE", "k", KEY_C],
	["grapple", "GRAPPLE (HOLD)", "k", KEY_Q],
	["fire", "FIRE", "m", MOUSE_BUTTON_LEFT],
	["aim", "AIM", "m", MOUSE_BUTTON_RIGHT],
	["flashlight", "FLASHLIGHT", "k", KEY_F],
	["weapon_1", "RIFLE", "k", KEY_1],
	["weapon_2", "LAUNCHER", "k", KEY_2],
	["weapon_3", "FLAK", "k", KEY_3],
	["weapon_4", "SNIPER", "k", KEY_4],
	["weapon_5", "LASER", "k", KEY_5],
	["weapon_6", "RAILGUN", "k", KEY_6],
	["weapon_7", "NAILER", "k", KEY_7],
	["weapon_8", "ARC RIFLE", "k", KEY_8],
	["weapon_9", "GRENADIER", "k", KEY_9],
	["weapon_10", "PLASMA CANNON", "k", KEY_0],
	["weapon_11", "SAWBLADE", "k", KEY_Z],
	["weapon_12", "STICKY MINES", "k", KEY_X],
	["weapon_13", "GLAIVE", "k", KEY_B],
	["weapon_14", "THUMPER", "k", KEY_G],
	["weapon_15", "PORTAL GUN", "k", KEY_V],
	["weapon_16", "FRED'S GRENADE LAUNCHER", "k", KEY_N],
	["weapon_next", "NEXT WEAPON", "m", MOUSE_BUTTON_WHEEL_DOWN],
	["weapon_prev", "LAST WEAPON", "m", MOUSE_BUTTON_WHEEL_UP],
]

var game
var bindings := {}  # id -> [kind, code]
var hell_flashes := 1.0
var hell_distortion := 0.55
var music_volume := 0.5
var last_arena := 0      # the arena and the open world you picked last
var last_world := -1

func _init(owner_game) -> void:
	game = owner_game
	_default_keys()

func _default_keys() -> void:
	for action in ACTIONS:
		bindings[action[0]] = [action[2], action[3]]

func apply_keys() -> void:
	for id in bindings:
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		InputMap.action_erase_events(id)
		var event: InputEvent
		if bindings[id][0] == "m":
			event = InputEventMouseButton.new()
			event.button_index = bindings[id][1]
		else:
			event = InputEventKey.new()
			event.physical_keycode = bindings[id][1]
		InputMap.action_add_event(id, event)

# Whoever already had that key takes the old one, so nothing ends up doubled.
func bind(id: String, kind: String, code: int) -> void:
	for other in bindings:
		if other != id and bindings[other] == [kind, code]:
			bindings[other] = bindings[id]
	bindings[id] = [kind, code]
	apply_keys()
	save()

func reset_keys() -> void:
	_default_keys()
	apply_keys()
	save()

func key_name(id: String) -> String:
	var code: int = bindings[id][1]
	if bindings[id][0] == "m":
		var names := {MOUSE_BUTTON_LEFT: "LEFT CLICK", MOUSE_BUTTON_RIGHT: "RIGHT CLICK", MOUSE_BUTTON_MIDDLE: "MIDDLE CLICK",
			MOUSE_BUTTON_WHEEL_UP: "WHEEL UP", MOUSE_BUTTON_WHEEL_DOWN: "WHEEL DOWN"}
		return names.get(code, "MOUSE %d" % code)
	return OS.get_keycode_string(code).to_upper()

func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		for id in bindings:
			var saved = file.get_value("keys", id, 0)  # a null default would log an error
			if saved is Array and saved.size() == 2:
				bindings[id] = [str(saved[0]), int(saved[1])]
		game.master_volume = clampf(float(file.get_value("audio", "master", game.master_volume)), 0.0, 1.0)
		music_volume = clampf(float(file.get_value("audio", "music", music_volume)), 0.0, 1.0)
		hell_flashes = clampf(file.get_value("presentation","hell_flashes",hell_flashes),0,1)
		hell_distortion = clampf(file.get_value("presentation","hell_distortion",hell_distortion),0,1)
		game.mouse_sensitivity = clampf(float(file.get_value("mouse", "sensitivity", game.mouse_sensitivity)), 0.0005, 0.006)
	apply_keys()

func load_match() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	var mp = game.mp
	mp.teams_mode = bool(file.get_value("match", "teams", mp.teams_mode))
	mp.my_team = clampi(int(file.get_value("match", "my_team", mp.my_team)), 0, 1)
	mp.bot_count = clampi(int(file.get_value("match", "bots", mp.bot_count)), 0, mp.MAX_BOTS)
	mp.skill = clampi(int(file.get_value("match", "skill", mp.skill)), 0, mp.Bot.SKILLS.size() - 1)
	mp._take_bot_teams(file.get_value("match", "bot_teams", []))
	game.arena_choice = clampi(int(file.get_value("match", "arena", 0)), 0, game.LAST_ARENA)
	last_arena = int(file.get_value("match", "last_arena", last_arena))
	last_world = int(file.get_value("match", "last_world", last_world))
	_note_arena()

func _note_arena() -> void:
	if game.arena_choice >= game.SKY:
		last_world = game.arena_choice
	else:
		last_arena = game.arena_choice

func save() -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	for id in bindings:
		file.set_value("keys", id, bindings[id])
	file.set_value("audio", "master", game.master_volume)
	file.set_value("audio", "music", music_volume)
	file.set_value("presentation","hell_flashes",hell_flashes)
	file.set_value("presentation","hell_distortion",hell_distortion)
	file.set_value("mouse", "sensitivity", game.mouse_sensitivity)
	var mp = game.mp
	# A room's settings belong to its host, not to your own saved match.
	if mp and not mp.connected():
		file.set_value("match", "teams", mp.teams_mode)
		file.set_value("match", "my_team", mp.my_team)
		file.set_value("match", "bots", mp.bot_count)
		file.set_value("match", "skill", mp.skill)
		file.set_value("match", "bot_teams", mp.bot_teams)
		file.set_value("match", "arena", game.arena_choice)
		_note_arena()
		file.set_value("match", "last_arena", last_arena)
		file.set_value("match", "last_world", last_world)
	file.save(PATH)
