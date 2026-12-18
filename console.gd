extends CanvasLayer
# The console: ` or F1 in a match. Match commands go through mp.admin(), so they work for the host
# and for anyone the host has given controls to. Cheats work alone, or in a room once cheats are on.

const FLY_SPEED := 22.0
const MapCatalog := preload("res://map_catalog.gd")

var game
var mp
var panel: PanelContainer
var output: RichTextLabel
var line: LineEdit
var was_playing := false
var god := false
var fly := false
var history: Array[String] = []
var history_at := 0

func _init(owner_game) -> void:
	game = owner_game
	mp = owner_game.mp
	name = "Console"
	layer = 90

func _ready() -> void:
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_bottom = 330
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.03, 0.03, 0.88)
	style.border_width_bottom = 2
	style.border_color = Color(0.3, 0.95, 0.5)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	output = RichTextLabel.new()
	output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	output.scroll_following = true
	output.selection_enabled = true
	output.add_theme_color_override("default_color", Color(0.75, 1.0, 0.8))
	box.add_child(output)
	line = LineEdit.new()
	line.placeholder_text = "type a command  (help)"
	line.keep_editing_on_text_submit = true
	line.text_submitted.connect(_submitted)
	box.add_child(line)
	visible = false
	say("STOOGE CONSOLE  •  type help  •  ` or Esc closes")

func say(text: String) -> void:
	output.add_text(text + "\n")

func cheats_allowed() -> bool:
	return not mp.connected() or mp.cheats_on

func god_on() -> bool:
	return god and cheats_allowed()

func open() -> void:
	if visible or not game.game_state in ["playing", "paused"]:
		return
	was_playing = game.game_state == "playing"
	game.game_state = "paused"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	line.clear()
	line.grab_focus()
	line.edit()

func close() -> void:
	if not visible:
		return
	visible = false
	line.release_focus()
	if was_playing and game.game_state == "paused" and not game.screen.visible:
		game.game_state = "playing"
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_QUOTELEFT or key == KEY_F1:
		if not event.echo:
			if visible:
				close()
			else:
				open()
		get_viewport().set_input_as_handled()
	elif visible and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
	elif visible and event.keycode in [KEY_UP, KEY_DOWN] and not history.is_empty():
		history_at = clampi(history_at + (-1 if event.keycode == KEY_UP else 1), 0, history.size())
		line.text = history[history_at] if history_at < history.size() else ""
		line.caret_column = line.text.length()
		get_viewport().set_input_as_handled()

# Every physics tick while playing. True means flying, and the normal movement does not run.
func physics(delta: float) -> bool:
	if not fly:
		return false
	if not cheats_allowed():
		fly = false
		return false
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move: Vector3 = game.camera.global_transform.basis * Vector3(input.x, 0, input.y)
	if Input.is_action_pressed("jump"):
		move += Vector3.UP
	if Input.is_action_pressed("crouch"):
		move += Vector3.DOWN
	var pace := FLY_SPEED * (2.5 if Input.is_action_pressed("sprint") else 1.0)
	game.player.velocity = Vector3.ZERO
	game.player.global_position += move * pace * delta
	return true

func _submitted(text: String) -> void:
	line.clear()
	text = text.strip_edges()
	if text.is_empty():
		return
	history.append(text)
	history_at = history.size()
	say("> " + text)
	run(text)

func _admin(op: String, value = null) -> void:
	if not mp.can_admin():
		say("only the host, or someone the host has given controls to, can do that")
		return
	mp.admin(op, value)
	say("ok" if mp.authority() else "sent to the host")

func _cheat() -> bool:
	if not cheats_allowed():
		say("cheats are off in this room. the host can type: cheats on")
		return false
	return true

static func _on(word: String, now: bool) -> bool:
	match word:
		"on", "1", "true": return true
		"off", "0", "false": return false
	return not now

func run(text: String) -> void:
	var words := text.to_lower().split(" ", false)
	var arg: String = words[1] if words.size() > 1 else ""
	match words[0]:
		"help":
			say("""MATCH (host, or given controls)
  map <name>        change map, e.g. map quarry      (maps lists them)
  bots <0-10>       skill <chill|normal|nasty|nightmare>
  teams on|off      vehicles on|off
  frags <0|10|20|30|50|100>      time <0|5|10|15|20|30>   (0 = unlimited)
  restart           end
  cheats on|off     let everyone in the room use the cheats
ROOM (host)
  players           grant <p2>      revoke <p2>
CHEATS (alone, or with cheats on)
  god               fly  (noclip: WASD, jump up, crouch down, sprint fast)
  give              every gun, endless ammo
  heal
  dusttime <seconds|live>   preview Dustbowl lighting locally""")
		"maps":
			for i in game.SKY:
				say("  " + MapCatalog.name_of(i))
		"dusttime":
			var sky = game.arena_root.get_node_or_null("DustbowlSky") if is_instance_valid(game.arena_root) else null
			if sky == null:
				say("dusttime is available in Dustbowl Divide")
			elif arg == "live":
				sky.frozen = false
				say("Dustbowl clock resumed")
			elif arg.is_valid_float():
				sky.clock = fposmod(float(arg), sky.cycle_seconds)
				sky.frozen = true
				say("Dustbowl preview frozen at %.1f seconds (local only)" % sky.clock)
			else:
				say("dusttime <seconds|live>")
		"map":
			var wanted := " ".join(words.slice(1))
			for i in game.SKY:
				if not wanted.is_empty() and MapCatalog.name_of(i).to_lower().contains(wanted):
					_admin("map", i)
					return
			say("no map called that. type: maps")
		"bots":
			if arg.is_valid_int():
				_admin("bots", int(arg))
			else:
				say("bots <0-10>")
		"skill":
			for i in mp.Bot.SKILLS.size():
				if not arg.is_empty() and String(mp.Bot.SKILLS[i].name).to_lower().begins_with(arg):
					_admin("skill", i)
					return
			say("skill <chill|normal|nasty|nightmare>")
		"teams":
			_admin("teams", _on(arg, mp.teams_mode))
		"vehicles":
			_admin("vehicles", _on(arg, mp.vehicles_on))
		"frags":
			if arg.is_valid_int() and int(arg) in mp.FRAG_LIMITS:
				_admin("frags", int(arg))
			else:
				say("frags <0|10|20|30|50|100>")
		"time":
			if arg.is_valid_int() and int(arg) in mp.TIME_LIMITS:
				_admin("time", int(arg))
			else:
				say("time <0|5|10|15|20|30>")
		"restart":
			_admin("restart")
		"end":
			_admin("end")
		"cheats":
			_admin("cheats", _on(arg, mp.cheats_on))
		"players":
			say("  YOU%s" % ("  (host)" if mp.authority() else ""))
			for id in mp.humans():
				say("  %s%s%s" % [mp.name_of(id), "  (host)" if id == mp.host_id else "", "  (has controls)" if id in mp.admins else ""])
		"grant", "revoke":
			if not mp.authority():
				say("only the host can do that")
				return
			for id in mp.humans():
				if mp.name_of(id).to_lower() == arg:
					mp.set_admin(id, words[0] == "grant")
					say("ok")
					return
			say("no player called that. type: players")
		"god":
			if _cheat():
				god = not god
				say("god mode " + ("on" if god else "off"))
		"fly", "noclip":
			if _cheat():
				fly = not fly
				say("fly " + ("on" if fly else "off"))
		"give":
			if _cheat():
				game._grant_dev_loadout()
				say("armed")
		"heal":
			if _cheat():
				game._refill()
				game._update_hud()
				say("healed")
		"clear":
			output.clear()
		_:
			say("no such command. type help")
