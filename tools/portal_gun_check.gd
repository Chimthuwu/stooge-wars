extends SceneTree
# Picks up the portal gun in arena 0 and places each portal with its own mouse button.
#   godot --headless --path . --script res://tools/portal_gun_check.gd

var game: Node
var frame := 0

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
		print("CHECK selected=", game.selected_weapon, " owned=", game.owned[game.PORTAL_GUN], " ready=", game.portal_ready(), " model=", game.viewmodel_portal.visible, " rifle=", game.viewmodel_rifle.visible)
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
		print("CHECK left=", pair[0] != null, " right=", pair[1] != null, " notice=", game.notice_label.text)
		game.player.global_position += Vector3(0, 0, -20)
		game.camera.rotation.x = -1.4
		var before: Vector3 = pair[0].pos
		game._shoot_portal(0)
		print("CHECK left from ", before, " to ", game.portals.mine()[0].pos)
	elif frame == 180:
		var pair: Array = game.portals.mine()
		print("CHECK left moved=", pair[0] != null, " right kept=", pair[1] != null)
		game._reset_weapons()
		print("CHECK after reset owned=", game.owned[game.PORTAL_GUN], " has=", game.has_portal, " selected=", game.selected_weapon)
		quit()
	return false
