extends SceneTree
# Match controls and permissions, with two real clients through a real relay:
#   (in server/)  npx wrangler dev --port 8799
#   STOOGE_SERVER=ws://127.0.0.1:8799/ws ROLE=host  godot --headless --path . --script res://tools/match_controls_check.gd
#   STOOGE_SERVER=ws://127.0.0.1:8799/ws ROLE=guest godot --headless --path . --script res://tools/match_controls_check.gd
# Start the guest a few seconds after the host, each with its own APPDATA. Both print a RESULT line.
#
# The guest tries to change the bots before it has controls (refused), is given controls, changes
# the bots and the map (both machines follow), then loses them and tries again (refused).

var game: Node
var role := OS.get_environment("ROLE")
var phase := 0
var clock := 0.0
var total := 0.0
var passed := 0
var failed := 0
var guest_id := 0
var target_map := 2

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s [%s] %s" % ["PASS" if ok else "FAIL", role, name])

func _finish() -> void:
	print("RESULT match_controls_check %s passed=%d failed=%d" % [role, passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _go(next: int) -> void:
	phase = next
	clock = 0.0

func _process(delta: float) -> bool:
	if phase == 0 and (game.warming or game.game_state != "title"):
		return false
	clock += delta
	total += delta
	if total > 150.0:
		_check("finished in time (stuck in phase %d)" % phase, false)
		_finish()
		return true
	if role == "host":
		_host(game.mp)
	else:
		_guest(game.mp)
	return false

func _host(mp) -> void:
	match phase:
		0:
			mp.configure(false, 1, 0, false)
			mp.join("controls-check", "", MapCatalog.BRIDGEWORKS)
			_go(1)
		1:
			if mp.connected() and clock > 1.0:
				game._start_match()
				_go(2)
		2:
			if not mp.humans().is_empty():
				guest_id = mp.humans()[0]
				_go(3)
		3:
			if clock > 7.0:
				_check("a guest without controls changed nothing", mp.bot_count == 1)
				mp.set_admin(guest_id, true)
				_check("the guest is on the list", guest_id in mp.admins)
				_go(4)
		4:
			if mp.bot_count == 4:
				_check("the guest changed the bots", true)
				_go(5)
		5:
			if game.arena_choice == target_map:
				_check("the guest changed the map", true)
				_go(6)
		6:
			if clock > 8.0:
				_check("the match is running on the new map", game.game_state in ["playing", "paused"])
				mp.set_admin(guest_id, false)
				_check("controls taken back", not guest_id in mp.admins)
				_go(7)
		7:
			if clock > 9.0:
				_check("after losing controls the guest changed nothing", mp.bot_count == 4)
				_go(8)
		8:
			if clock > 3.0:
				_finish()

func _guest(mp) -> void:
	match phase:
		0:
			mp.join("controls-check")
			_go(1)
		1:
			if mp.connected() and clock > 2.0:
				_check("joined as a guest", not mp.authority())
				game._start_match()
				_check("no controls to begin with", not mp.can_admin())
				mp.send({"t": "adm", "to": mp.host_id, "op": "bots", "v": 9})
				_go(2)
		2:
			if mp.can_admin():
				_check("was given controls", true)
				mp.admin("bots", 4)
				_go(3)
		3:
			if mp.bot_count == 4:
				_check("the bot change came back from the host", true)
				mp.admin("map", target_map)
				_go(4)
		4:
			if game.arena_choice == target_map:
				_check("moved to the new map with the host", true)
				_go(5)
		5:
			if not mp.can_admin():
				_check("was told controls were taken back", true)
				mp.send({"t": "adm", "to": mp.host_id, "op": "bots", "v": 7})
				_go(6)
		6:
			if clock > 6.0:
				_check("a forged request was ignored", mp.bot_count == 4)
				_finish()
