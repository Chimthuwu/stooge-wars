extends SceneTree
# The fighters, in a real window (diagnostic, no pass/fail):
#   godot --path . --audio-driver Dummy --resolution 1280x720 --script res://tools/fighter_shot.gd -- <output folder>
# A line-up of the bots' looks, every head and back, and the CHARACTER menu page.

const Fighter = preload("res://fighter.gd")

const NAMES := ["bots_a", "bots_b", "bodies_male", "bodies_feminine", "figures", "figures_near", "heads", "backs",
	"female_front", "female_side", "female_rear", "menu_main", "menu_character", "menu_play", "bridgeworks"]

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

func _line(looks: Array, gap: float, turn := 0.35) -> void:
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
		Fighter.build(at, looks[i], paint)

func _setup() -> void:
	settle = 0
	step += 1
	if is_instance_valid(camera):
		camera.position = Vector3(0, 501.2, -4.2 if step == 5 else (-11.0 if step == 6 else -7.0))
	match step:
		0, 1:
			var looks := []
			for i in 5:
				looks.append(Fighter.bot_look(i + step * 5))
			_line(looks, 1.25)
		2:
			# The five original bodies.
			_line([[0, 0, 1, 6, 12, 0, 0], [1, 4, 0, 4, 13, 3, 0], [2, 7, 5, 3, 11, 1, 0], [3, 2, 6, 14, 13, 5, 0], [4, 3, 2, 1, 4, 9, 0]], 1.5)
		3:
			# The five feminine bodies, at their natural figure.
			_line([[5, 10, 3, 5, 14, 0, 0], [6, 9, 5, 4, 12, 3, 0], [7, 12, 2, 8, 14, 1, 0], [8, 11, 1, 7, 13, 2, 0], [9, 9, 6, 10, 14, 0, 0]], 1.5)
		4:
			# One body through every figure.
			_line([[8, 11, 1, 7, 13, 2, 0], [8, 11, 1, 7, 13, 2, 1], [8, 11, 1, 7, 13, 2, 2], [8, 11, 1, 7, 13, 2, 3], [8, 11, 1, 7, 13, 2, 4]], 1.5)
		5:
			# Near enough to judge the proportions: natural, curvy, ample.
			_line([[9, 11, 1, 5, 14, 0, 0], [9, 11, 1, 5, 14, 0, 3], [9, 11, 1, 5, 14, 0, 4]], 1.1, 0.0)
		6:
			var looks := []
			for i in Fighter.HEADS.size():
				looks.append([7, i, 1, 6, 14, i % 8, 3])
			_line(looks, 1.05)
		7:
			var looks := []
			for i in Fighter.BACKS.size():
				looks.append([6, 9, i, 6, 14, 3, 2])
			_line(looks, 1.05, PI - 0.45)
		8, 9, 10:
			var turn: float = [0.0, PI * 0.5, PI][step - 8]
			_line([[9, 13, 1, 6, 14, 3, 0]], 1.0, turn)
		11:
			camera.queue_free()
			stage.queue_free()
			game.screen.open("main")
		12:
			game.screen.open("character")
		13:
			game.screen.open_named("singleplayer_arena")

		14:
			game.arena_choice = MapCatalog.BRIDGEWORKS
			game.mp.bot_count = 0
			game._build_arena()
			game.screen.visible = false
			game.game_state = "playing"
			for i in 4:
				var rig := Node3D.new()
				game.add_child(rig)
				rig.position = Vector3(-8 + i * 1.7, 0.04, -35 + i)
				var look := Fighter.clean([[0, 0, 0, 6, 12, 0, 0], [5, 9, 0, 5, 14, 3, 0], [1, 4, 0, 4, 13, 1, 0], [7, 12, 0, 8, 14, 1, 0]][i])
				Fighter.build(rig, look, game.mp.material(Fighter.glow_of(look)))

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
	if step == 14:
		game.player.global_position = Vector3(-5, 0.1, -43)
		game.camera.look_at(Vector3(-5, 1, -34), Vector3.UP)
	if step < 11:
		camera.make_current()
		game.screen.visible = false
	settle += 1
	if settle < 40:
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
