extends SceneTree
# The feminine creator, in a real window (diagnostic, no pass/fail):
#   godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/beauty_shot.gd -- <output folder>
# A line-up of the new bodies, figures, species, outfits and faces, plus the CHARACTER page itself.
# The last five shots are the one named body at each figure preset, shoulders at 0, 25, 50, 75 and
# 100 per cent, front, side and rear, so the shoulder slider can be judged on its own.
# The model shots render through their own SubViewport on a neutral background, not over the city.

const Fighter = preload("res://fighter.gd")

const NAMES := ["bodies", "figures", "front", "side", "rear", "catgirl", "horns", "outfits", "naked", "faces", "menu_character", "menu_body", "menu_wardrobe", "shoulders_natural", "shoulders_athletic", "shoulders_curvy", "shoulders_hourglass", "shoulders_bombshell"]

# The shoulder sweep: FIGURES indices for NATURAL, ATHLETIC, CURVY, HOURGLASS and BOMBSHELL, and the
# three views each is shown from.
const SWEEP_FIGURES := [0, 2, 3, 5, 9]
const SWEEP_VIEWS := ["front", "side", "rear"]

var game: Node
var folder := "user://beautyshots"
var step := -1
var settle := 0
var sweep_part := 0
var view: SubViewport
var stage: Node3D
var camera: Camera3D

func studio_only() -> bool:
	return false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	folder = ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	if not studio_only():
		game = (load("res://Main.tscn") as PackedScene).instantiate()
		root.add_child(game)
	view = SubViewport.new()
	view.size = Vector2i(900, 760)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.105, 0.11, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.6)
	env.ambient_light_energy = 1.0
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	stage = Node3D.new()
	view.add_child(stage)
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.position = Vector3(0, 1.05, -5.4)
	camera.rotation = Vector3(-0.03, PI, 0)
	view.add_child(camera)
	for spec in [[Vector3(-0.7, -0.5, 0), 1.5, Color(1.0, 0.95, 0.88)],
		[Vector3(-0.2, 2.6, 0), 1.0, Color(0.8, 0.82, 0.95)],
		[Vector3(0.1, -0.4, 2.4), 0.8, Color(1.0, 0.35, 0.6)]]:
		var light := DirectionalLight3D.new()
		light.rotation = spec[0]
		light.light_energy = spec[1]
		light.light_color = spec[2]
		view.add_child(light)

func _look(body: int, figure: int, head: int, extra := {}) -> Array:
	var look := Fighter.default_look()
	look[0] = body
	look[6] = figure
	look[1] = head
	for k in extra:
		look[int(k)] = extra[k]
	return Fighter.clean(look)

func _line(looks: Array, gap: float, turn := 0.5, pitch := -0.04, distance := 7.0) -> void:
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	for i in looks.size():
		var at := Node3D.new()
		at.position = Vector3((i - (looks.size() - 1) * 0.5) * gap, 0, 0)
		at.rotation.y = turn
		stage.add_child(at)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Fighter.glow_of(looks[i])
		paint.emission_enabled = true
		paint.emission = paint.albedo_color
		paint.emission_energy_multiplier = 1.0
		var parts := Fighter.build(at, looks[i], paint, OS.get_cmdline_user_args().has("adult"))
		_pose(parts, i)
	camera.position = Vector3(0, 1.05, -distance)
	camera.rotation = Vector3(pitch, PI, 0)
	camera.fov = [38.0, 38.0, 34.0, 34.0, 34.0, 34.0, 34.0, 34.0, 30.0][clampi(step, 0, 8)]

func _pose(_parts: Dictionary, _index: int) -> void:
	pass

func _setup() -> void:
	settle = 0
	step += 1
	match step:
		0:
			_line([
				_look(5, 0, 13, {16: 1, 17: 1, 18: 2, 19: 0}),
				_look(6, 2, 13, {16: 4, 17: 3, 18: 1, 19: 2}),
				_look(7, 4, 13, {16: 3, 17: 2, 18: 2, 19: 2}),
				_look(8, 8, 13, {16: 5, 17: 1, 18: 3, 19: 1}),
				_look(9, 9, 13, {16: 11, 17: 8, 18: 5, 19: 0}),
			], 1.3, 0.4, -0.04, 9.2)
		1:
			var looks := []
			for figure in Fighter.FIGURES.size():
				looks.append(_look(9, figure, 13, {16: 1, 17: 1, 18: 2, 19: 0}))
			_line(looks, 1.1, 0.3, -0.05, 11.5)
		2:
			_line([_look(9, 9, 13, {16: 11, 17: 8, 18: 5})], 1.0, 0.0, -0.02, 4.2)
		3:
			_line([_look(9, 9, 13, {16: 11, 17: 8, 18: 5, 8: 1})], 1.0, PI * 0.5, -0.02, 4.2)
		4:
			_line([_look(9, 9, 13, {16: 11, 17: 8, 18: 5, 8: 1})], 1.0, PI, -0.02, 4.2)
		5:
			_line([_look(9, 6, 13, {7: 1, 33: 1, 34: 1, 16: 1, 17: 1, 18: 3, 19: 0, 13: 7}),
				_look(7, 5, 13, {7: 1, 33: 3, 34: 5, 8: 12, 16: 10, 17: 1, 18: 2, 19: 2})], 1.4, 0.25, -0.03, 5.0)
		6:
			_line([_look(8, 4, 13, {7: 0, 22: 10, 35: 1, 11: 8, 16: 5, 17: 3, 18: 3, 23: 3}),
				_look(6, 3, 13, {7: 0, 22: 13, 35: 5, 11: 7, 16: 9, 17: 1, 18: 5, 23: 5})], 1.5, 0.3, -0.03, 5.0)
		7:
			_line([
				_look(9, 7, 13, {16: 3, 17: 2, 18: 2, 19: 2, 14: 3}),
				_look(8, 6, 13, {16: 5, 17: 3, 18: 4, 19: 3, 20: 5}),
				_look(7, 5, 13, {16: 10, 17: 1, 18: 2, 19: 1, 21: 1}),
				_look(6, 4, 13, {16: 9, 17: 1, 18: 3, 20: 1, 21: 2}),
				_look(5, 3, 13, {16: 6, 17: 4, 18: 1, 20: 6}),
			], 1.25, 0.3, -0.03, 9.4)
		8:
			_line([_look(9, 9, 13, {16: 0, 17: 0, 18: 0}), _look(9, 4, 13, {16: 11, 17: 8, 18: 5}),
				_look(8, 6, 13, {16: 10, 17: 1, 18: 2, 19: 1})], 1.25, 0.2, -0.03, 7.6)
		9:
			_line([_look(9, 4, 13, {13: 1}), _look(9, 4, 13, {13: 3}), _look(9, 4, 13, {13: 6}),
				_look(9, 4, 13, {13: 7}), _look(9, 4, 13, {13: 10})], 0.5, 0.0, 0.0, 4.8)
			camera.position.y = 1.46
		10:
			game.screen.open("character")
		11:
			game.screen.creator_tab = "body"
			game.screen.open("character")
		12:
			game.screen.creator_tab = "wardrobe"
			game.screen.open("character")
		13, 14, 15, 16, 17:
			sweep_part = 0
			_sweep_lineup()

# The shoulder slider on its own: the same body, head, outfit and lights at 0, 25, 50, 75 and 100 per
# cent, left to right, from the front, the side and behind. The shoulder line is the only variable.
func _sweep_lineup() -> void:
	# The camera looks back at the stage, so the highest index lands on the left: the list is built
	# widest first, which puts 0 per cent on the left and 100 per cent on the right in the picture.
	var looks := []
	for shoulder in [8, 6, 4, 2, 0]:
		looks.append(_look(9, SWEEP_FIGURES[step - 13], 13, {8: 0, 16: 0, 17: 0, 18: 0, 30: shoulder}))
	_line(looks, 1.15, [0.0, PI * 0.5, PI][sweep_part], -0.04, 8.8)
	camera.fov = 34.0

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if step < 0:
		if game.game_state != "title":
			return false
		_setup()
		return false
	if step < 10 or step >= 13:
		game.screen.visible = false
		settle += 1
		if settle < 30:
			return false
		RenderingServer.force_draw(false)
		var suffix: String = "" if step < 10 else "_" + SWEEP_VIEWS[sweep_part]
		var path := folder.path_join(NAMES[step] + suffix + ".png")
		var image := view.get_texture().get_image()
		print("viewport ", view.size, " image ", image.get_width(), "x", image.get_height())
		image.save_png(path)
		print(path)
		if step >= 13 and sweep_part < SWEEP_VIEWS.size() - 1:
			sweep_part += 1
			settle = 0
			_sweep_lineup()
			return false
	else:
		game.screen.visible = true
		settle += 1
		if settle < 30:
			return false
		RenderingServer.force_draw(false)
		var path := folder.path_join(NAMES[step] + ".png")
		root.get_texture().get_image().save_png(path)
		print(path)
	if step >= NAMES.size() - 1:
		quit()
		return true
	_setup()
	return false
