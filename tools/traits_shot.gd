extends "res://tools/beauty_shot.gd"

func studio_only() -> bool:
	return true

func _setup() -> void:
	step += 1
	settle = 0
	var looks := []
	for i in range(2 if step in [1, 5] else 4, -1, -1):
		var look := _look(5, 0, 13, {2: 0, 9: 4, 10: 2, 16: 1, 17: 3})
		if step < 6:
			var slot: int = [34, 34, 35, 35, 33, 33][step]
			look[slot] = mini(Fighter.counts()[slot] - 1, i + 4 * (step % 2))
		elif step == 6:
			look[0] = i
		elif step == 7:
			look[23] = 5 + i
		else:
			look[0] = step - 8
			look[30] = i * 2
			look[31] = i * 2
		looks.append(look)
	var portrait := step in [2, 3, 4, 5, 6]
	view.size = Vector2i(1200, 480)
	_line(looks, 0.57 if portrait else 1.12, 1.05 if step < 2 else 0.0, 0, 5.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.18 if portrait else 2.36
	camera.position.y = 1.51 if portrait else 0.91

func _process(_dt: float) -> bool:
	if step < 0:
		_setup()
	settle += 1
	if settle == 4:
		var file := folder.path_join("traits%02d.png" % step)
		if view.get_texture().get_image().save_png(file) != OK:
			quit(1)
			return true
		print(file)
		if step == 17:
			quit()
			return true
		_setup()
	return false
