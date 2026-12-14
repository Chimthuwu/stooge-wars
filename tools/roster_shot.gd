extends "res://tools/beauty_shot.gd"
# Same camera, poses and lighting for comparing two revisions. No settings writes.
const VIEWS := ["front", "side", "rear"]
const SETS := ["proof", "armour", "wardrobe", "proportions", "motion", "portrait", "cuts", "skirts"]

func studio_only() -> bool:
	return true

func _setup() -> void:
	settle = 0
	step += 1
	var group: String = SETS[step / 3]
	var angle: float = [0.0, PI / 2, PI][step % 3]
	var looks := []
	for i in range(4, -1, -1):
		var look := _look(5 + i, 0, 13, {2: 0, 3: [5, 4, 8, 7, 10][i], 4: [14, 12, 14, 13, 14][i],
			8: [6, 4, 1, 2, 9][i], 9: [4, 1, 7, 2, 0][i], 10: [3, 2, 8, 4, 6][i], 13: [8, 0, 4, 2, 3][i], 22: [2, 7, 4, 3, 5][i]})
		match group:
			"proof":
				if i > 1:
					continue
				look = _look(0, 0, 0, {2: 0, 3: 6}) if i == 0 else _look(5, 0, 13, {2: 0, 3: 5, 16: 4, 17: 3, 8: 4, 22: 2})
			"armour":
				look = _look(i, 0, [0, 4, 7, 2, 3][i], {2: 0, 3: [6, 4, 3, 14, 1][i], 4: [12, 13, 11, 13, 4][i]})
			"proportions":
				look = _look(9, [0, 3, 4, 0, 9][i], 13, {2: 0, 16: 7, 17: 6, 3: 6, 8: 3})
				for k in range(24, 32):
					look[k] = [0, 4, 4, 8, 8 if k % 2 == 0 else 0][i]
				look[30] = [0, 2, 4, 8, 0][i]
			"cuts":
				look[8] = [7, 8, 10, 11, 13][i]
			"skirts":
				look[16] = [1, 2, 3, 6, 10][i]
				look[17] = [1, 2, 4, 5, 7][i]
			"motion":
				look[16] = [4, 5, 7, 8, 9][i]
				look[17] = [3, 6, 1, 3, 6][i]
		looks.append(look)
	var close := group in ["portrait", "cuts"]
	view.size = Vector2i(1100, 440) if close else Vector2i(1200, 590)
	_line(looks, 0.47 if close else 1.02, angle, 0, 5.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0 if close else (2.16 if group == "proof" else 2.55)
	camera.position.y = 1.47 if close else 0.91

func _process(_delta: float) -> bool:
	if step < 0:
		_setup()
	settle += 1
	if settle < 4:
		return false
	var path := folder.path_join(SETS[step / 3] + "_" + VIEWS[step % 3] + ".png")
	if view.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return true
	print(path)
	if step + 1 == SETS.size() * 3 or (step == 2 and OS.get_cmdline_user_args().has("proof")):
		quit()
		return true
	_setup()
	return false

func _pose(parts: Dictionary, index: int) -> void:
	if SETS[step / 3] == "motion":
		var state := {}
		for tick in 32:
			var jump := index in [1, 2] and tick < (32 if index == 1 else 28)
			Fighter.animate(parts, state, Vector3(2 + index * 2, 6 if jump else 0, 0), 1.0 / 60)
