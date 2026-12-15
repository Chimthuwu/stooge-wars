extends "res://tools/menu_shot.gd"
# Capture only in-memory looks. Never drive a settings-writing button.
const Fighter = preload("res://fighter.gd")

var delay := 0.0

func _process(_dt: float) -> bool:
	if game.warming or game.game_state != "title":
		return false
	delay += minf(_dt, 0.05)
	if delay < 5.0:
		return false
	if steps.is_empty():
		for tab in ["body", "species", "head", "wardrobe"]:
			steps.append([tab, tab, "IDLE", 8, 0.36, 4])
		for mode in ["WALK", "RUN", "JUMP"]:
			steps.append([mode, "body", mode, 8, 1.15, 4])
		steps.append(["male", "head", "IDLE", 0, 0.0, 4])
		steps.append(["maximum", "body", "IDLE", 6, 0.0, 8])
		steps.append(["minimum", "body", "IDLE", 6, 0.0, 0])
		if size_override != Vector2i.ZERO:
			root.size = size_override
			DisplayServer.window_set_size(size_override)
	var shot: Array = steps[step]
	var menu = game.screen
	if frame == 0:
		var look := Fighter.clean([shot[3], 13, 0, 5, 14, 1, 0])
		look[8] = 2 if shot[3] > 4 else 0
		look[16] = 1
		look[17] = 3
		look[30] = shot[5]
		look[31] = shot[5]
		if shot[1] == "species":
			look[33] = 6
			look[34] = 5
			look[35] = 6
			look[23] = 7
		game.settings.look = look
		menu.creator_tab = shot[1]
		menu.preview_manual = true
		menu.preview_yaw = shot[4]
		menu.preview_action = shot[2]
		menu.preview_time = 0.0
		menu.open("character")
	if frame == 3 and shot[0] in ["maximum", "minimum", "head"]:
		menu.scroller.scroll_vertical = 999
	frame += 1
	if frame >= 7 and (shot[2] == "IDLE" or menu.preview_time > 0.26):
		var file := folder.path_join(str(shot[0]) + ".png")
		if root.get_texture().get_image().save_png(file) != OK:
			quit(1)
			return true
		print(file)
		frame = 0
		step += 1
		if step == steps.size():
			quit()
			return true
	return false
