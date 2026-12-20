extends SceneTree
# Match rules: frag and time limits (unlimited by default), manual end and restart, who may do
# either in a room, and that repeated, stale or foreign messages never change the score:
#   godot --headless --path . --script res://tools/match_rules_check.gd
# Strict: CHECK PASS / CHECK FAIL, then RESULT; exits 1 on any failure, on a timeout or if nothing ran.

var game: Node
var frame := 0
var phase := 0
var wait := 0
var passed := 0
var failed := 0
var saved_settings := ""
var had_settings := false
var bot_id := 0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	_restore_settings()
	print("RESULT match_rules_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	had_settings = FileAccess.file_exists("user://settings.cfg")
	if had_settings:
		saved_settings = FileAccess.get_file_as_string("user://settings.cfg")
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _restore_settings() -> void:
	if had_settings:
		var file := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		file.store_string(saved_settings)
		file.close()
	elif FileAccess.file_exists("user://settings.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))

# Kills the bot `count` times, credited to you, the way a real kill is recorded.
func _kill_bot(count: int) -> void:
	for i in count:
		game.mp.died(bot_id, game.mp.me())

func _score() -> int:
	return int(game.mp.scores.get(game.mp.me(), 0))

func _restart() -> void:
	game._play_again()

func _process(_delta: float) -> bool:
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	if frame > 20000:
		_check("finished in time", false)
		_finish()
		return true
	if wait > 0:
		wait -= 1
		return false
	var mp = game.mp
	match phase:
		0:
			game.arena_choice = MapCatalog.BRIDGEWORKS
			mp.bot_count = 1
			mp.skill = 0
			mp.teams_mode = false
			mp.set_rules(0, 0, true, false)
			game._build_arena()
			mp.refresh()
			wait = 3
			phase = 1
		1:
			game._start_match()
			wait = 30
			phase = 2
		2:
			if mp.bots.is_empty():
				return false
			bot_id = mp.bots.keys()[0]
			_check("unlimited is the default: no frag limit", mp.frag_limit() == 0)
			_check("unlimited is the default: no time limit", mp.time_left() < 0.0)
			_check("rules text says unlimited", mp.rules_text().contains("NO FRAG LIMIT") and mp.rules_text().contains("NO TIME LIMIT"))
			_kill_bot(120)
			_check("an unlimited match goes on past 100 kills", game.game_state == "playing" and not mp.match_over)
			_check("every one of the 120 kills counted", _score() == 120)
			# Time passing changes nothing either.
			mp.match_clock = 60.0 * 120.0
			wait = 5
			phase = 3
		3:
			_check("an unlimited match runs past two hours", game.game_state == "playing" and not mp.match_over)
			# Manual end, by a player alone (the host of their own game).
			game.end_match_now()
			_check("END MATCH ends an unlimited match", game.game_state == "finished" and mp.match_over)
			_check("the result is shown", game.screen.visible and game.screen.page == "finished")
			_kill_bot(3)
			_check("no score after the match is over", _score() == 120)
			# Frag limit 10.
			mp.set_rules(10, 0, true, false)
			var before: int = mp.match_id
			_restart()
			_check("restart starts a new match id", mp.match_id == before + 1)
			_check("restart clears the scores and the clock", _score() == 0 and mp.match_clock < 1.0 and not mp.match_over)
			wait = 5
			phase = 4
		4:
			_kill_bot(9)
			_check("9 of 10 frags: still playing", game.game_state == "playing")
			_kill_bot(1)
			_check("10 of 10 frags ends the match", game.game_state == "finished" and mp.match_over)
			_check("the winner is told VICTORY", game.screen.heading == "VICTORY")
			# Frag limit 100.
			mp.set_rules(100, 0, true, false)
			_restart()
			wait = 5
			phase = 5
		5:
			_kill_bot(99)
			_check("99 of 100: still playing", game.game_state == "playing")
			_kill_bot(1)
			_check("100 of 100 ends the match", mp.match_over and _score() == 100)
			# Teams, to 20, counted by team.
			mp.teams_mode = true
			mp.set_team(0)
			mp.bot_teams[0] = 1
			mp.refresh()
			mp.set_rules(20, 0, true, false)
			_restart()
			wait = 10
			phase = 6
		6:
			bot_id = mp.bots.keys()[0]
			_kill_bot(19)
			_check("team 19 of 20: still playing", game.game_state == "playing" and mp.team_scores[0] == 19)
			_kill_bot(1)
			_check("team 20 of 20 ends the match", mp.match_over and mp.team_scores[0] == 20)
			mp.teams_mode = false
			mp.refresh()
			# Time limit 5 minutes.
			mp.set_rules(0, 5, true, false)
			_restart()
			wait = 5
			phase = 7
		7:
			bot_id = mp.bots.keys()[0]
			_check("the time limit counts down", absf(mp.time_left() - 300.0) < 2.0)
			mp.match_clock = 299.0
			wait = 10
			phase = 8
		8:
			if not mp.match_over and mp.match_clock < 302.0:
				return false
			_check("the time limit ends the match", mp.match_over and game.game_state == "finished")
			_check("a 0-0 timed match is a draw", game.screen.heading == "DRAW")
			# Pausing alone stops the clock.
			mp.set_rules(0, 0, true, false)
			_restart()
			wait = 5
			phase = 9
		9:
			game.game_state = "paused"
			var stopped: float = mp.match_clock
			wait = 20
			set_meta("stopped", stopped)
			phase = 10
		10:
			_check("a pause alone stops the match clock", absf(mp.match_clock - float(get_meta("stopped"))) < 0.001)
			game.game_state = "playing"
			_room_checks()
			_menu_checks()
			_settings_checks()
			_finish()
			return true
	return false

# A room seen from the host, then from a client, with messages passed in by hand.
func _room_checks() -> void:
	var mp = game.mp
	mp.set_rules(0, 0, true, false)
	_restart()
	mp.my_id = 1
	mp.host_id = 1
	mp._add_peer(2, 1, false)
	mp.peers[2].playing = true
	var start := _score()
	var mid: int = mp.match_id
	mp._receive({"t": "dead", "from": 2, "v": 2, "by": 1, "n": 1, "mid": mid})
	_check("a peer's death credited to you counts", _score() == start + 1)
	mp._receive({"t": "dead", "from": 2, "v": 2, "by": 1, "n": 1, "mid": mid})
	_check("the same death told twice counts once", _score() == start + 1)
	mp._receive({"t": "dead", "from": 2, "v": 2, "by": 1, "n": 2, "mid": mid - 1})
	_check("a death from an earlier match counts nothing", _score() == start + 1)
	mp._receive({"t": "dead", "from": 2, "v": 2, "by": 1, "n": 2, "mid": mid})
	_check("the next death counts", _score() == start + 2)
	mp._receive({"t": "dead", "from": 2, "v": 1, "by": 2, "n": 9, "mid": mid})
	_check("a peer cannot report someone else's death", int(mp.scores.get(2, 0)) == 0)
	mp._receive({"t": "restart", "from": 2, "cv": MapCatalog.VERSION, "a": game.arena_choice, "mid": mid + 5})
	_check("a non-host restart is ignored", mp.match_id == mid and _score() == start + 2)
	mp._receive({"t": "end", "from": 2, "mid": mid, "scores": [[2, 99]], "ts": [0, 0], "clk": 1.0})
	_check("a non-host end is ignored", not mp.match_over and game.game_state == "playing")
	mp._receive({"t": "rules", "from": 2, "fl": 10, "tl": 5, "vh": false})
	_check("a non-host cannot change the rules", mp.frag_cap == 0 and mp.time_cap == 0 and mp.vehicles_on)
	# Now this machine is a client and peer 2 the host.
	mp.host_id = 2
	mp.room_map = game.arena_choice
	_check("a client may not control the match", not mp.can_control_match())
	mp._receive({"t": "rules", "from": 2, "fl": 30, "tl": 15, "vh": true})
	_check("the host's rules arrive", mp.frag_cap == 30 and mp.time_cap == 15)
	mp._receive({"t": "sc", "from": 2, "mid": mid, "scores": [[1, 7], [2, 4]], "ts": [0, 0], "clk": 42.0})
	_check("the host's scores and clock replace the client's", _score() == 7 and absf(mp.match_clock - 42.0) < 0.5)
	_kill_bot_as_client()
	_check("a client's own kills never end the match", not mp.match_over)
	mp._receive({"t": "end", "from": 2, "mid": mid - 1, "scores": [[1, 0]], "ts": [0, 0], "clk": 1.0})
	_check("a stale end from an earlier match is ignored", not mp.match_over and game.game_state == "playing")
	game._play_again()
	_check("a client's play again does not restart the room", mp.match_id == mid and _score() >= 7)
	mp._receive({"t": "end", "from": 2, "mid": mid, "scores": [[1, 12], [2, 30]], "ts": [0, 0], "clk": 600.0})
	_check("the host's end finishes the client's match with the host's scores", mp.match_over and game.game_state == "finished" and int(mp.scores.get(2, 0)) == 30)
	_check("the client is told DEFEAT", game.screen.heading == "DEFEAT")
	game.screen.open("finished")
	_check("a client's result page has no PLAY AGAIN", game.screen.find_child("PLAY AGAIN", true, false) == null and not _has_button(game.screen, "PLAY AGAIN"))
	game.game_state = "paused"
	game.screen.open("pause")
	_check("a client's pause menu has no END MATCH or RESTART", game.screen.find_child("end_match", true, false) == null and game.screen.find_child("restart_match", true, false) == null)
	# A host restart reaches the client.
	mp._receive({"t": "restart", "from": 2, "cv": MapCatalog.VERSION, "a": game.arena_choice, "mid": mid + 1})
	_check("the host's restart starts the client's next match", mp.match_id == mid + 1 and not mp.match_over and _score() == 0 and game.game_state == "playing")
	# Host migration: the bots' death numbers carry on.
	mp.deaths_seen[101] = 40
	mp._receive({"t": "host", "from": 0, "id": 1})
	_check("a new host carries on the bots' death numbers", int(mp.deaths.get(101, 0)) >= 40)
	mp._remove_peer(2)
	mp.scores.erase(2)
	mp.my_id = 0
	mp.host_id = 0

func _kill_bot_as_client() -> void:
	game.mp._record(2, game.mp.me())
	game.mp._record(2, game.mp.me())

func _has_button(node: Node, text: String) -> bool:
	for child in node.find_children("*", "Button", true, false):
		if (child as Button).text == text:
			return true
	return false

func _menu_checks() -> void:
	var mp = game.mp
	game.game_state = "paused"
	game.screen.open("pause")
	_check("alone, the pause menu has END MATCH and RESTART MATCH", game.screen.find_child("end_match", true, false) != null and game.screen.find_child("restart_match", true, false) != null)
	game.game_state = "title"
	game.screen.open("play")
	_check("the arena page offers FRAG LIMIT and TIME LIMIT", game.screen.find_child("frag_limit_forward", true, false) != null and game.screen.find_child("time_limit_forward", true, false) != null)
	mp.set_rules(0, 0, true, false)
	game.screen.open("play")
	_check("the arena page shows UNLIMITED, never 0", _has_label(game.screen, "UNLIMITED") and not _has_label(game.screen, "0"))
	game.screen.find_child("frag_limit_forward", true, false).pressed.emit()
	_check("FRAG LIMIT steps from unlimited to 10", mp.frag_cap == 10)
	game.screen.find_child("frag_limit_back", true, false).pressed.emit()
	game.screen.find_child("frag_limit_back", true, false).pressed.emit()
	_check("FRAG LIMIT wraps from unlimited back to 100", mp.frag_cap == 100)
	game.screen.find_child("time_limit_forward", true, false).pressed.emit()
	_check("TIME LIMIT steps to 5 minutes", mp.time_cap == 5)
	game.arena_choice = MapCatalog.QUARRY
	game.screen.open("play")
	_check("a vehicle arena offers VEHICLES ON/OFF", game.screen.find_child("vehicles_forward", true, false) != null)
	game.arena_choice = MapCatalog.BRIDGEWORKS
	game.screen.open("play")
	_check("a small arena does not offer VEHICLES", game.screen.find_child("vehicles_forward", true, false) == null)

func _has_label(node: Node, text: String) -> bool:
	for child in node.find_children("*", "Label", true, false):
		if (child as Label).text == text:
			return true
	return false

func _settings_checks() -> void:
	var mp = game.mp
	mp.set_rules(30, 15, false, false)
	game.settings.save()
	mp.set_rules(0, 0, true, false)
	game.settings.load_match()
	_check("the rules are remembered between sessions", mp.frag_cap == 30 and mp.time_cap == 15 and not mp.vehicles_on)
	var file := ConfigFile.new()
	file.load("user://settings.cfg")
	file.set_value("match", "frag_limit", 7)
	file.set_value("match", "time_limit", -3)
	file.save("user://settings.cfg")
	game.settings.load_match()
	_check("a value not offered loads as unlimited", mp.frag_cap == 0 and mp.time_cap == 0)
	_check("the vehicle keys are bound and rebindable", InputMap.has_action("use") and InputMap.has_action("seat") and InputMap.has_action("camera"))
	_check("the startup arena index is a real map", MapCatalog.valid(game.arena_choice))
	_check("old saves migrate onto the new catalog", MapCatalog.migrate(7, 4) == MapCatalog.CITY_TO_MOON and MapCatalog.migrate(8, 4) == MapCatalog.JOURNEY and MapCatalog.migrate(6, 4) == MapCatalog.QUARRY)
	mp.set_rules(0, 0, true, false)
