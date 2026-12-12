extends SceneTree
# Picks up the portal gun in arena 0 and places each portal with its own mouse button.
#   godot --headless --path . --script res://tools/portal_gun_check.gd

var game: Node
var frame := 0
var passed := 0
var left_before := Vector3.ZERO
var failed := 0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		game.mp.bot_count = 0
		game.arena_choice = 0
		game._build_arena()
	elif frame == 4:
		game._start_match()
	elif frame == 30:
		game._set_portal_module(true)
		game._request_weapon_switch(game.PORTAL_GUN)
	elif frame == 90:
		_check("portal gun owned", game.owned[game.PORTAL_GUN])
		_check("portal gun selected", game.selected_weapon == game.PORTAL_GUN)
		_check("portal gun ready", game.portal_ready())
		_check("portal viewmodel shown, rifle hidden", game.viewmodel_portal.visible and not game.viewmodel_rifle.visible)
		game.player.rotation.y = 0.0
		game.camera.rotation.x = -0.6
		game._fire_selected()
	elif frame == 130:
		game.player.global_position += Vector3(0, 0, 10)
		game.player.rotation.y = PI
		game.camera.rotation.x = -1.4
		game._shoot_portal(1)
	elif frame == 140:
		var pair: Array = game.portals.mine()
		_check("first shot placed the left portal", pair[0] != null)
		_check("second shot placed the right portal", pair[1] != null)
		game.player.global_position += Vector3(0, 0, -20)
		game.camera.rotation.x = -1.4
		left_before = pair[0].pos
	elif frame == 170:
		# The gun waits a quarter of a second between shots.
		game._shoot_portal(0)
	elif frame == 200:
		var pair: Array = game.portals.mine()
		_check("left portal still placed", pair[0] != null)
		_check("left portal replaced and moved", pair[0] != null and pair[0].pos.distance_to(left_before) > 1.0)
		_check("right portal kept", pair[1] != null)
		game._reset_weapons()
		_check("reset: portal gun no longer owned", not game.owned[game.PORTAL_GUN])
		_check("reset: portal module off", not game.has_portal)
		_check("reset: portal gun not selected", game.selected_weapon != game.PORTAL_GUN)
		if OS.get_environment("FORCE_FAIL") == "1":
			_check("FORCE_FAIL deliberate failure", false)
		print("RESULT portal_gun_check passed=%d failed=%d" % [passed, failed])
		quit(1 if failed > 0 or passed == 0 else 0)
	return false
