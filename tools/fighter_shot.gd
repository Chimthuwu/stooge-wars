extends SceneTree
# The fighters, in a real window (diagnostic, no pass/fail):
#   godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/fighter_shot.gd -- <output folder>
# A line-up of the bots' looks, every head and back, and the CHARACTER menu page.

const Fighter = preload("res://fighter.gd")

var game: Node
var folder := "user://fightershots"
var step := -1
var settle := 0
var stage: Node3D
var camera: Camera3D

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _line(looks: Array, gap: float) -> void:
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	for i in looks.size():
		var at := Node3D.new()
		at.position = Vector3((i - (looks.size() - 1) * 0.5) * gap, 0, 0)
		at.rotation.y = 0.35
		stage.add_child(at)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Fighter.glow_of(looks[i])
		paint.emission_enabled = true
		paint.emission = paint.albedo_color
		paint.emission_energy_multiplier = 1.0
		Fighter.build(at, looks[i], paint)

func _setup() -> void:
	settle = 0
	step += 1
	match step:
		0, 1:
			var looks := []
			for i in 5:
				looks.append(Fighter.bot_look(i + step * 5))
			_line(looks, 1.25)
		2:
			var looks := []
			for i in 8:
				looks.append([i % 5, i, 1, i % 5 + 1, 12, i % 8])
			_line(looks, 1.0)
		3:
			var looks := []
			for i in 7:
				looks.append([0, 0, i, 6, 12, i % 8])
			_line(looks, 1.15)
			for child in stage.get_children():
				child.rotation.y = PI - 0.45
		4:
			camera.queue_free()
			stage.queue_free()
			game.screen.open("main")
		5:
			game.screen.open("character")

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if step < 0:
		if game.game_state != "title":
			return false
		var room := Node3D.new()
		root.add_child(room)
		stage = Node3D.new()
		stage.position = Vector3(0, 500, 0)
		room.add_child(stage)
		camera = Camera3D.new()
		camera.fov = 40.0
		camera.position = Vector3(0, 501.2, -7.0)
		camera.rotation = Vector3(-0.04, PI, 0)
		room.add_child(camera)
		var light := DirectionalLight3D.new()
		light.rotation = Vector3(-0.7, -2.6, 0)
		room.add_child(light)
		_setup()
		return false
	if step < 4:
		camera.make_current()
		game.screen.visible = false
	settle += 1
	if settle < 40:
		return false
	RenderingServer.force_draw(false)
	var path := folder.path_join(["bots_a", "bots_b", "heads", "backs", "menu_main", "menu_character"][step] + ".png")
	root.get_texture().get_image().save_png(path)
	print(path)
	if step >= 5:
		quit()
		return true
	_setup()
	return false
