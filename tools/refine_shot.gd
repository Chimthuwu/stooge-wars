extends "res://tools/beauty_shot.gd"

var rigs := []
var frame := -1

func studio_only() -> bool:
	return true

func _pose(parts: Dictionary, index: int) -> void:
	rigs.append([parts, {}])
	if step == 4:
		parts.hips.get_parent().rotation.y = index * 0.78

func _process(_dt: float) -> bool:
	if settle == 0:
		step += 1
		rigs.clear()
		var looks := []
		var mode := OS.get_cmdline_user_args()[-1]
		var portrait := mode == "face"
		for i in (3 if step == 4 else (9 if portrait else 7)):
			var look := _look(5 + i % 5, 0, 13, {16:1,17:8,52:i+1,30:8})
			if mode == "hardware":
				look[16] = 9
				look[21] = [1, 5, 6, 7, 8, 9, 10][i]
				look[71] = i % 4
				look[72] = i
				look[94] = Fighter.pack_colour(Color("c7a577"))
			if mode == "layers":
				look[17] = [9, 3, 2, 12][step]
				look[73] = 8
			if portrait:
				look[76] = i
				look[21] = [1, 5, 6, 8, 9, 10, 2, 3, 7][i]
			if mode == "ink":
				look[23] = 1 + i + 7 * (step % 2)
				look[22] = i
				look[91] = 3
			looks.append(look)
		view.size = Vector2i(2400 if portrait else 1400,600)
		_line(looks,0.36 if portrait else 0.75,[0.0,0.78,1.57,PI,0.0][step],0,5)
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 0.84 if portrait else 2.35
		camera.position.y = 1.43 if portrait else 1.0
		if mode == "hardware":
			view.size = Vector2i(2100, 440)
			camera.size = 1.12
			camera.position.y = 1.08
	settle += 1
	if settle < 4:
		return false
	if step < 4:
		view.get_texture().get_image().save_png(folder.path_join("fit%d.png" % step))
		settle = 0
		if step == 3 and OS.get_cmdline_user_args().size() > 1:
			quit()
			return true
	else:
		if frame >= 0:
			view.get_texture().get_image().save_png(folder.path_join("j%d.png" % frame))
		frame += 1
		if frame == 40:
			quit()
			return true
		var t := (frame - 5) / 24.0
		for rig in rigs:
			Fighter.animate(rig[0],rig[1],Vector3.UP * (7.6 - 15*t if t >= 0 and t < 1.013 else 0.0),1.0/24)
	return false
