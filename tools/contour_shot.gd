extends "res://tools/beauty_shot.gd"
# Use -- <directory> adult for the optional local detail matrix.
func studio_only() -> bool:
	return true

func _setup() -> void:
	step += 1
	settle = 0
	var looks := []
	for i in range(4, -1, -1):
		var look := _look(5 + i, 0, 13, {2: 1, 16: 1, 17: 3, 32: 8, 22: 3})
		if step in [3, 4] and look.size() > 37:
			for slot in range(37, 42):
				look[slot] = i * 2
		if step >= 5:
			look[16] = 11
			look[17] = 8
			if look.size() > 37:
				for slot in [44, 46, 47]:
					look[slot] = i * 2
				look[45] = i % 3
				look[48] = i
				look[49] = i % 2
				look[50] = 1
		looks.append(look)
	view.size = Vector2i(1350, 540)
	_line(looks, 0.74, [0.0, 0.8, 1.57, 0.0, 1.57, 0.0, 0.7][step], 0, 5.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.5
	camera.position.y = 1.05

func _process(_dt: float) -> bool:
	if step < 0:
		_setup()
	settle += 1
	if settle == 4:
		if view.get_texture().get_image().save_png(folder.path_join("view%d.png" % step)) != OK:
			quit(1)
			return true
		if step == (6 if OS.get_cmdline_user_args().has("adult") else 4):
			quit()
			return true
		_setup()
	return false
