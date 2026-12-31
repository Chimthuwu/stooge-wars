extends RefCounted
# Keys, sound, mouse and match choices, remembered between sessions.

const PATH := "user://settings.cfg"
const Fighter := preload("res://fighter.gd")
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
	["alt_fire", "ALT FIRE", "m", MOUSE_BUTTON_RIGHT],
	["aim", "AIM (TOGGLE)", "m", MOUSE_BUTTON_MIDDLE],
	["flashlight", "FLASHLIGHT", "k", KEY_F],
	["next_wave", "CALL THE NEXT WAVE", "k", KEY_ENTER],
	["camp", "SURVIVAL / BUILD FIRE", "k", KEY_H],
	["eat", "SURVIVAL / EAT OR COOK", "k", KEY_J],
	["drink", "SURVIVAL / DRINK", "k", KEY_K],
	["retro_cycle", "CYCLE RETRO PROFILE", "k", KEY_F8],
	["use", "ENTER / LEAVE VEHICLE", "k", KEY_E],
	["seat", "CHANGE SEAT", "k", KEY_R],
	["camera", "VEHICLE CAMERA", "k", KEY_T],
	["third_person", "THIRD PERSON CAMERA", "k", KEY_F5],
	["map", "SWARM MAP", "k", KEY_M],
	["weapon_1", "RIFLE", "k", KEY_1],
	["weapon_2", "LAUNCHER", "k", KEY_2],
	["weapon_3", "FLAK", "k", KEY_3],
	["weapon_4", "SNIPER", "k", KEY_4],
	["weapon_5", "LASER", "k", KEY_5],
	["weapon_6", "NAILGUN", "k", KEY_6],
	["weapon_7", "NAILER", "k", KEY_7],
	["weapon_8", "ARC RIFLE", "k", KEY_8],
	["weapon_9", "GRENADIER", "k", KEY_9],
	["weapon_10", "PLASMA CANNON", "k", KEY_0],
	["weapon_11", "SAWBLADE", "k", KEY_Z],
	["weapon_12", "STICKY MINES", "k", KEY_X],
	["weapon_13", "GLAIVE", "k", KEY_B],
	["weapon_14", "THUMPER", "k", KEY_G],
	["weapon_15", "PORTAL GUN", "k", KEY_V],
	["weapon_next", "NEXT WEAPON", "m", MOUSE_BUTTON_WHEEL_DOWN],
	["weapon_prev", "LAST WEAPON", "m", MOUSE_BUTTON_WHEEL_UP],
]

# Display and quality choices, in the order the Options screens step through them.
const DISPLAY_MODES := ["WINDOWED", "BORDERLESS", "FULLSCREEN"]
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const FPS_CAPS := [0, 30, 60, 120, 144, 240]
const LEVELS := ["OFF", "LOW", "MEDIUM", "HIGH"]
const PRESETS := ["LOW", "MEDIUM", "HIGH", "ULTRA", "CUSTOM"]
const MSAA := ["OFF", "2X", "4X"]
# A preset sets shadows, effects, lighting, textures, MSAA index and render scale together.
const PRESET_VALUES := [
	{"shadows": 0, "effects": 1, "lighting": 1, "textures": 1, "msaa": 0, "scale": 0.75, "view": 0, "detail": 0},
	{"shadows": 1, "effects": 2, "lighting": 2, "textures": 2, "msaa": 0, "scale": 1.0, "view": 1, "detail": 1},
	{"shadows": 2, "effects": 3, "lighting": 3, "textures": 3, "msaa": 1, "scale": 1.0, "view": 2, "detail": 2},
	{"shadows": 3, "effects": 3, "lighting": 3, "textures": 3, "msaa": 2, "scale": 1.0, "view": 3, "detail": 3},
]
# The open world's distances. VIEW DISTANCE: how far the silhouettes reach and the camera sees.
# CITY DETAIL: how many fully built chunks stand round you. Even the lowest keeps every wall near
# you (sky/base.gd only ever cuts silhouettes away over chunks that are built).
const DISTANCES := ["NEAR", "MEDIUM", "FAR", "EXTREME"]
const VIEW_FAR := [4000.0, 6000.0, 10000.0, 14000.0]
# Shadow reach of the key light, by SHADOWS: a longer reach for a sharper map.
const SHADOW_REACH := [60.0, 110.0, 150.0, 240.0]
# Joypad defaults. "jb" is a button, "ja" an axis with a sign (+1 or -1): [kind, index, sign].
const PAD_DEFAULTS := {
	"move_forward": ["ja", JOY_AXIS_LEFT_Y, -1], "move_back": ["ja", JOY_AXIS_LEFT_Y, 1],
	"move_left": ["ja", JOY_AXIS_LEFT_X, -1], "move_right": ["ja", JOY_AXIS_LEFT_X, 1],
	"jump": ["jb", JOY_BUTTON_A, 0], "sprint": ["jb", JOY_BUTTON_LEFT_STICK, 0], "crouch": ["jb", JOY_BUTTON_B, 0],
	"grapple": ["jb", JOY_BUTTON_LEFT_SHOULDER, 0], "fire": ["ja", JOY_AXIS_TRIGGER_RIGHT, 1], "aim": ["ja", JOY_AXIS_TRIGGER_LEFT, 1], "alt_fire": ["jb", JOY_BUTTON_RIGHT_STICK, 0],
	"flashlight": ["jb", JOY_BUTTON_X, 0], "weapon_next": ["jb", JOY_BUTTON_RIGHT_SHOULDER, 0], "weapon_prev": ["jb", JOY_BUTTON_Y, 0],
	"use": ["jb", JOY_BUTTON_DPAD_UP, 0], "seat": ["jb", JOY_BUTTON_DPAD_RIGHT, 0], "camera": ["jb", JOY_BUTTON_DPAD_DOWN, 0],
	"third_person": ["jb", JOY_BUTTON_DPAD_LEFT, 0],
}
# Right stick look: its own actions, so the game reads one input system for everything.
const LOOK := {"look_left": [JOY_AXIS_RIGHT_X, -1], "look_right": [JOY_AXIS_RIGHT_X, 1], "look_up": [JOY_AXIS_RIGHT_Y, -1], "look_down": [JOY_AXIS_RIGHT_Y, 1]}

var game
var bindings := {}  # id -> [kind, code]; kind "n" is unbound
var pad := {}       # id -> [kind, index, sign]
var sfx_volume := 1.0
var ambient_volume := 1.0
var display_mode := 0
var resolution := 0
var vsync := true
# Off by default: the live city costs tens of seconds to load and a full 3D scene to sit in.
var menu_live_city := false
var fps_cap := 0
var quality := 2          # an index into PRESETS; 4 once a single choice is changed
var shadows := 2
var effects := 3
var lighting := 3
var textures := 3
var msaa := 0
var retro := 0
var retro_preset := 0
var render_scale := 1.0
var view_distance := 2    # an index into DISTANCES
var detail_distance := 2  # an index into DISTANCES
var controller_sensitivity := 2.6
var deadzone := 0.2
var vibration := true
var hell_flashes := 1.0
var zombie_gore := 1          # 0 reduced, 1 full, 2 extreme
var zombie_dread := 2         # 0 no apparitions or flicker, 1 no flashing, 2 everything
var hell_distortion := 0.55
var music_volume := 0.5
var last_arena := 0      # the arena and the open world you picked last
var last_world := -1
var adult_detail := false
var look: Array = Fighter.default_look()   # your character, see fighter.gd
var player_name := ""       # what the others see over your head; empty means YOU / P2
var characters: Array = []  # designs the player has saved: {"name", "look"}
const MAX_CHARACTERS := 24

# Keeps what you are wearing under a name; the same name again replaces it.
func keep_character(called: String) -> bool:
	var tidy := clean_name(called)
	if tidy == "":
		tidy = "DESIGN %d" % (characters.size() + 1)
	var entry := {"name": tidy, "look": Fighter.clean(look).duplicate()}
	for i in characters.size():
		if characters[i].name == tidy:
			characters[i] = entry
			save()
			return true
	if characters.size() >= MAX_CHARACTERS:
		return false
	characters.append(entry)
	save()
	return true

func wear_character(index: int) -> void:
	look = Fighter.clean(characters[index].look).duplicate()
	save()

func forget_character(index: int) -> void:
	characters.remove_at(index)
	save()

# Also used on names that arrive from other machines.
static func clean_name(text: String) -> String:
	var out := ""
	for i in text.length():
		if text.unicode_at(i) >= 32 and text.unicode_at(i) != 127:
			out += text[i]
	return out.strip_edges().left(16).strip_edges()

func _init(owner_game) -> void:
	game = owner_game
	_default_keys()
	_default_pad()
	ensure_buses()

# Master is the game's; Music is made by music.gd; these two split everything else.
static func ensure_buses() -> void:
	for bus_name in ["Music", "SFX", "Ambient"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")

func apply_audio() -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Master"), game.master_volume)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Music"), music_volume)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("SFX"), sfx_volume)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Ambient"), ambient_volume)

func _default_pad() -> void:
	pad = PAD_DEFAULTS.duplicate(true)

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
		if bindings[id][0] != "n":
			InputMap.action_add_event(id, event)
		if pad.has(id) and pad[id][0] != "n":
			InputMap.action_add_event(id, _pad_event(pad[id]))
		InputMap.action_set_deadzone(id, deadzone)
	for id in LOOK:
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		InputMap.action_erase_events(id)
		var stick := InputEventJoypadMotion.new()
		stick.axis = LOOK[id][0]
		stick.axis_value = LOOK[id][1]
		InputMap.action_add_event(id, stick)
		InputMap.action_set_deadzone(id, deadzone)

func _pad_event(binding: Array) -> InputEvent:
	if binding[0] == "jb":
		var button := InputEventJoypadButton.new()
		button.button_index = binding[1]
		return button
	var motion := InputEventJoypadMotion.new()
	motion.axis = binding[1]
	motion.axis_value = float(binding[2])
	return motion

# The action another binding already holds this input, if any.
func conflict(id: String, kind: String, code: int) -> String:
	for other in bindings:
		if other != id and bindings[other] == [kind, code]:
			return other
	return ""

func pad_conflict(id: String, binding: Array) -> String:
	for other in pad:
		if other != id and pad[other] == binding:
			return other
	return ""

func bind_pad(id: String, binding: Array, resolve: String = "swap") -> void:
	var other := pad_conflict(id, binding)
	if other != "":
		pad[other] = pad[id] if resolve == "swap" and pad.has(id) else ["n", 0, 0]
	pad[id] = binding
	apply_keys()
	save()

func pad_name(id: String) -> String:
	var binding: Array = pad.get(id, ["n", 0, 0])
	if binding[0] == "jb":
		var buttons := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LEFT BUMPER",
			JOY_BUTTON_RIGHT_SHOULDER: "RIGHT BUMPER", JOY_BUTTON_LEFT_STICK: "LEFT STICK CLICK", JOY_BUTTON_RIGHT_STICK: "RIGHT STICK CLICK",
			JOY_BUTTON_BACK: "BACK", JOY_BUTTON_START: "START", JOY_BUTTON_DPAD_UP: "D-PAD UP", JOY_BUTTON_DPAD_DOWN: "D-PAD DOWN",
			JOY_BUTTON_DPAD_LEFT: "D-PAD LEFT", JOY_BUTTON_DPAD_RIGHT: "D-PAD RIGHT"}
		return buttons.get(binding[1], "BUTTON %d" % binding[1])
	if binding[0] == "ja":
		var axes := {JOY_AXIS_LEFT_X: "LEFT STICK", JOY_AXIS_LEFT_Y: "LEFT STICK", JOY_AXIS_RIGHT_X: "RIGHT STICK", JOY_AXIS_RIGHT_Y: "RIGHT STICK",
			JOY_AXIS_TRIGGER_LEFT: "LEFT TRIGGER", JOY_AXIS_TRIGGER_RIGHT: "RIGHT TRIGGER"}
		var dir := {JOY_AXIS_LEFT_X: ["LEFT", "RIGHT"], JOY_AXIS_LEFT_Y: ["UP", "DOWN"], JOY_AXIS_RIGHT_X: ["LEFT", "RIGHT"], JOY_AXIS_RIGHT_Y: ["UP", "DOWN"]}
		var base: String = axes.get(binding[1], "AXIS %d" % binding[1])
		return base if not dir.has(binding[1]) else "%s %s" % [base, dir[binding[1]][0 if binding[2] < 0 else 1]]
	return "UNBOUND"

func reset_pad() -> void:
	_default_pad()
	apply_keys()
	save()

# ---- graphics ----------------------------------------------------------------------------------

func set_preset(index: int) -> void:
	quality = index
	if index < PRESET_VALUES.size():
		var values: Dictionary = PRESET_VALUES[index]
		shadows = values.shadows
		effects = values.effects
		lighting = values.lighting
		textures = values.textures
		msaa = values.msaa
		render_scale = values.scale
		view_distance = values.view
		detail_distance = values.detail
	apply_graphics()

# Changing one choice leaves the preset as CUSTOM.
func touch_quality() -> void:
	quality = PRESETS.size() - 1
	apply_graphics()

# Fraction of its particles an effect should keep: 0.35, 0.6, 0.8, 1.
func effects_scale() -> float:
	return [0.2, 0.4, 0.7, 1.0][clampi(effects, 0, 3)]

func apply_display() -> void:
	if OS.has_feature("web"):
		return
	Engine.max_fps = FPS_CAPS[clampi(fps_cap, 0, FPS_CAPS.size() - 1)]
	if DisplayServer.get_name() == "headless":
		return
	var window: Window = game.get_window()
	match display_mode:
		0:
			window.mode = Window.MODE_WINDOWED
			window.borderless = false
			window.size = RESOLUTIONS[clampi(resolution, 0, RESOLUTIONS.size() - 1)]
			var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
			window.position = screen.position + (screen.size - window.size) / 2
		1:
			window.mode = Window.MODE_FULLSCREEN
		2:
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

# What each quality choice really changes: shadow maps and filtering, glow, 3D render scale,
# anti-aliasing, texture filtering, and how many particles effects keep.
func apply_graphics() -> void:
	if not is_instance_valid(game) or not game.is_inside_tree():
		return
	var viewport: Viewport = game.get_viewport()
	var sizes := [1024, 1024, 2048, 4096]
	RenderingServer.directional_shadow_atlas_set_size(sizes[clampi(shadows, 0, 3)], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][clampi(shadows, 0, 3)])
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][clampi(lighting, 0, 3)])
	if is_instance_valid(game.arena_key_light):
		game.arena_key_light.shadow_enabled = shadows > 0 and game.arena_choice < game.SKY
	var environment: Environment = game.world_environment.environment if game.world_environment else null
	if environment:
		if lighting <= 1:
			environment.glow_enabled = false
		elif lighting >= 2:
			environment.glow_enabled = true
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(msaa, 0, 2)]
	viewport.scaling_3d_scale = clampf(render_scale, 0.5, 1.0)
	viewport.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][clampi(textures, 0, 3)]
	if is_instance_valid(game.arena_key_light):
		game.arena_key_light.directional_shadow_max_distance = SHADOW_REACH[clampi(shadows, 0, 3)]
	# The open world reads these when it builds; one already built takes them now.
	var world = game.get("sky_world")
	if is_instance_valid(world) and world.has_method("_apply_detail"):
		world._apply_detail()
		world.centre = Vector3i(99999, 0, 0)   # refill the queue round you with the new rings
		if world.has_method("set_view_distance"):
			world.set_view_distance()
	viewport.texture_mipmap_bias = [1.0, 0.5, 0.0, 0.0][clampi(textures, 0, 3)]

# The game decides what vibrates: a hit on you, a landing.
func rumble(weak: float, strong: float, seconds: float) -> void:
	if vibration and not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(Input.get_connected_joypads()[0], weak, strong, seconds)

# Whoever already had that key takes the old one, so nothing ends up doubled.
# `resolve` says what the one that held it loses: "swap" gives it this action's old input, "clear" unbinds it.
func bind(id: String, kind: String, code: int, resolve: String = "swap") -> void:
	for other in bindings:
		if other != id and bindings[other] == [kind, code]:
			bindings[other] = bindings[id] if resolve == "swap" else ["n", 0]
	bindings[id] = [kind, code]
	apply_keys()
	save()

func reset_keys() -> void:
	_default_keys()
	apply_keys()
	save()

func key_name(id: String) -> String:
	var code: int = bindings[id][1]
	if bindings[id][0] == "n":
		return "UNBOUND"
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
		# Weapons overhaul: aim moved from right-click to middle-click, so a saved
		# right-click aim becomes middle-click and right-click is free for ALT FIRE.
		if bindings.get("aim") == ["m", MOUSE_BUTTON_RIGHT]:
			bindings["aim"] = ["m", MOUSE_BUTTON_MIDDLE]
		game.master_volume = clampf(float(file.get_value("audio", "master", game.master_volume)), 0.0, 1.0)
		music_volume = clampf(float(file.get_value("audio", "music", music_volume)), 0.0, 1.0)
		hell_flashes = clampf(file.get_value("presentation","hell_flashes",hell_flashes),0,1)
		zombie_gore = clampi(int(file.get_value("presentation", "zombie_gore", zombie_gore)), 0, 2)
		zombie_dread = clampi(int(file.get_value("presentation", "zombie_dread", zombie_dread)), 0, 2)
		hell_distortion = clampf(file.get_value("presentation","hell_distortion",hell_distortion),0,1)
		game.mouse_sensitivity = clampf(float(file.get_value("mouse", "sensitivity", game.mouse_sensitivity)), 0.0005, 0.006)
		sfx_volume = clampf(float(file.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
		ambient_volume = clampf(float(file.get_value("audio", "ambient", ambient_volume)), 0.0, 1.0)
		display_mode = clampi(int(file.get_value("graphics", "display_mode", display_mode)), 0, DISPLAY_MODES.size() - 1)
		resolution = clampi(int(file.get_value("graphics", "resolution", resolution)), 0, RESOLUTIONS.size() - 1)
		vsync = bool(file.get_value("graphics", "vsync", vsync))
		menu_live_city = bool(file.get_value("graphics", "menu_live_city", menu_live_city))
		fps_cap = clampi(int(file.get_value("graphics", "fps_cap", fps_cap)), 0, FPS_CAPS.size() - 1)
		quality = clampi(int(file.get_value("graphics", "quality", quality)), 0, PRESETS.size() - 1)
		shadows = clampi(int(file.get_value("graphics", "shadows", shadows)), 0, 3)
		effects = clampi(int(file.get_value("graphics", "effects", effects)), 0, 3)
		lighting = clampi(int(file.get_value("graphics", "lighting", lighting)), 0, 3)
		textures = clampi(int(file.get_value("graphics", "textures", textures)), 0, 3)
		msaa = clampi(int(file.get_value("graphics", "msaa", msaa)), 0, 2)
		retro = int(file.get_value("graphics","retro",0)) & 511
		retro_preset = clampi(int(file.get_value("graphics","retro_preset",0)),0,3)
		render_scale = clampf(float(file.get_value("graphics", "render_scale", render_scale)), 0.5, 1.0)
		view_distance = clampi(int(file.get_value("graphics", "view_distance", view_distance)), 0, DISTANCES.size() - 1)
		detail_distance = clampi(int(file.get_value("graphics", "detail_distance", detail_distance)), 0, DISTANCES.size() - 1)
		controller_sensitivity = clampf(float(file.get_value("controller", "sensitivity", controller_sensitivity)), 0.5, 6.0)
		deadzone = clampf(float(file.get_value("controller", "deadzone", deadzone)), 0.05, 0.6)
		vibration = bool(file.get_value("controller", "vibration", vibration))
		adult_detail = bool(file.get_value("display", "adult_detail", false))
		look = Fighter.clean(file.get_value("look", "fighter", look))
		player_name = clean_name(str(file.get_value("look", "name", "")))
		characters = []
		var kept = file.get_value("look", "saved", [])
		if kept is Array:
			for entry in kept:
				if entry is Dictionary and entry.get("look") is Array and characters.size() < MAX_CHARACTERS:
					characters.append({"name": clean_name(str(entry.get("name", ""))), "look": Fighter.clean(entry.look)})
		for id in pad:
			var saved = file.get_value("pad", id, 0)
			if saved is Array and saved.size() == 3:
				pad[id] = [str(saved[0]), int(saved[1]), int(saved[2])]
	apply_keys()

var park_grapple := true     # the arena page's GRAPPLE switch, for every arena (once Jurassic's alone)
var park_survival := false   # Jurassic's survival rules: off the menu (owner's call), always off
var invasion_difficulty := 0 # the invasion page's DIFFICULTY, for solo (a room keeps the host's)
var park_role := 0

func match_look() -> Array:
	if game.arena_choice == MapCatalog.JURASSIC:
		return preload("res://jurassic/rules.gd").look(look, park_role)
	return look

func load_match() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	var mp = game.mp
	park_grapple = bool(file.get_value("match", "grapple", true))
	invasion_difficulty = clampi(int(file.get_value("match", "invasion_difficulty", invasion_difficulty)), 0, 2)
	# Survival and the park roles are off the menu (owner's call): a saved choice comes back as plain arena, your own fighter.
	park_survival = false
	park_role = 0
	mp.park_grapple = park_grapple
	mp.park_survival = park_survival
	mp.teams_mode = bool(file.get_value("match", "teams", mp.teams_mode))
	mp.my_team = clampi(int(file.get_value("match", "my_team", mp.my_team)), 0, 1)
	mp.bot_count = clampi(int(file.get_value("match", "bots", mp.bot_count)), 0, mp.MAX_BOTS)
	mp.skill = clampi(int(file.get_value("match", "skill", mp.skill)), 0, mp.Bot.SKILLS.size() - 1)
	mp._take_bot_teams(file.get_value("match", "bot_teams", []))
	# Unlimited unless you chose otherwise: a value no longer offered falls back to no limit.
	mp.set_rules(int(file.get_value("match", "frag_limit", 0)), int(file.get_value("match", "time_limit", 0)),
		bool(file.get_value("match", "vehicles", true)), false)
	mp.set_air(int(file.get_value("match", "env_time", mp.env_time)), int(file.get_value("match", "env_weather", mp.env_weather)), false)
	# A saved index is only meaningful with the map list it was written against. A file from before
	# the catalog (or from any older numbering) is migrated by name, never clamped into whatever
	# now sits at that number: the arenas that were removed fall back to Bridgeworks.
	var schema := int(file.get_value("match", "map_catalog", 1))
	var saved_map := int(file.get_value("match", "arena", 0))
	var saved_last_arena := int(file.get_value("match", "last_arena", last_arena))
	var saved_last_world := int(file.get_value("match", "last_world", last_world))
	if schema < MapCatalog.VERSION:
		saved_map = MapCatalog.migrate(saved_map, schema)
		saved_last_arena = MapCatalog.migrate(saved_last_arena, schema)
		if saved_last_world != -1:
			saved_last_world = MapCatalog.migrate(saved_last_world, schema)
	game.arena_choice = saved_map if (MapCatalog.is_arena(saved_map) or MapCatalog.is_open_world(saved_map)) else MapCatalog.BRIDGEWORKS
	last_arena = saved_last_arena if MapCatalog.is_arena(saved_last_arena) else MapCatalog.BRIDGEWORKS
	last_world = saved_last_world if (saved_last_world == -1 or MapCatalog.is_open_world(saved_last_world)) else MapCatalog.OPEN_WORLD
	game.arena_choice = MapCatalog.current(game.arena_choice)
	last_world = MapCatalog.current(last_world)
	_note_arena()
	# Write the migrated values straight back, so a second run has nothing to migrate.
	if schema < MapCatalog.VERSION:
		save()

func _preferred_map() -> int:
	if is_instance_valid(game.screen) and game.game_state == "title":
		return game.screen.selection()
	return game.arena_choice

func _note_arena() -> void:
	var chosen := _preferred_map()
	if MapCatalog.is_open_world(chosen):
		last_world = chosen
	else:
		last_arena = chosen

# A live shortcut must not persist temporary match rules (including the
# zero-bot roster and map selection used during solo Invasion).
func save_retro() -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	_write_retro(file)
	file.save(PATH)

func _write_retro(file: ConfigFile) -> void:
	file.set_value("graphics","retro",retro)
	file.set_value("graphics","retro_preset",retro_preset)

func save() -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	for id in bindings:
		file.set_value("keys", id, bindings[id])
	file.set_value("audio", "master", game.master_volume)
	file.set_value("audio", "music", music_volume)
	file.set_value("audio", "sfx", sfx_volume)
	file.set_value("audio", "ambient", ambient_volume)
	file.set_value("graphics", "display_mode", display_mode)
	file.set_value("graphics", "resolution", resolution)
	file.set_value("graphics", "vsync", vsync)
	file.set_value("graphics", "menu_live_city", menu_live_city)
	file.set_value("graphics", "fps_cap", fps_cap)
	file.set_value("graphics", "quality", quality)
	file.set_value("graphics", "shadows", shadows)
	file.set_value("graphics", "effects", effects)
	file.set_value("graphics", "lighting", lighting)
	file.set_value("graphics", "textures", textures)
	file.set_value("graphics", "msaa", msaa)
	_write_retro(file)
	file.set_value("graphics", "render_scale", render_scale)
	file.set_value("graphics", "view_distance", view_distance)
	file.set_value("graphics", "detail_distance", detail_distance)
	file.set_value("match", "arena", _preferred_map())
	file.set_value("match", "last_arena", last_arena)
	file.set_value("match", "last_world", last_world)
	file.set_value("match", "map_catalog", MapCatalog.VERSION)
	file.set_value("controller", "sensitivity", controller_sensitivity)
	file.set_value("controller", "deadzone", deadzone)
	file.set_value("controller", "vibration", vibration)
	for id in pad:
		file.set_value("pad", id, pad[id])
	file.set_value("display", "adult_detail", adult_detail)
	file.set_value("look", "fighter", look)
	file.set_value("look", "name", player_name)
	file.set_value("look", "saved", characters)
	file.set_value("presentation","hell_flashes",hell_flashes)
	file.set_value("presentation", "zombie_gore", zombie_gore)
	file.set_value("presentation", "zombie_dread", zombie_dread)
	file.set_value("presentation","hell_distortion",hell_distortion)
	file.set_value("mouse", "sensitivity", game.mouse_sensitivity)
	var mp = game.mp
	file.set_value("jurassic", "role", park_role)
	# A room's settings belong to its host, not to your own saved match.
	if mp and not mp.connected():
		park_grapple = mp.park_grapple
		park_survival = mp.park_survival
		file.set_value("match", "grapple", park_grapple)
		file.set_value("match", "invasion_difficulty", invasion_difficulty)
		file.set_value("jurassic", "survival", park_survival)
		file.set_value("match", "teams", mp.teams_mode)
		file.set_value("match", "my_team", mp.my_team)
		file.set_value("match", "bots", mp.bot_count)
		file.set_value("match", "skill", mp.skill)
		file.set_value("match", "bot_teams", mp.bot_teams)
		file.set_value("match", "frag_limit", mp.frag_cap)
		file.set_value("match", "time_limit", mp.time_cap)
		file.set_value("match", "vehicles", mp.vehicles_on)
		file.set_value("match", "env_time", mp.env_time)
		file.set_value("match", "env_weather", mp.env_weather)
		file.set_value("match", "arena", _preferred_map())
		_note_arena()
		file.set_value("match", "last_arena", last_arena)
		file.set_value("match", "last_world", last_world)
	file.save(PATH)
