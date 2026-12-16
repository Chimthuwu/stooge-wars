extends SceneTree
# Windowed Bridgeworks take. Five peer rigs on scripted tracks at 30 fps.
const Fighter = preload("res://fighter.gd")
var game: Node
var folder: String
var tick := -1
var camera: Camera3D
var cast := []

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_dt: float) -> bool:
	if game.warming:
		return false
	if tick < 0:
		if game.game_state != "title":
			return false
		game.arena_choice = MapCatalog.BRIDGEWORKS
		game.mp.bot_count = 0
		game._build_arena()
		game.screen.visible = false
		game.game_state = "playing"
		camera = Camera3D.new()
		camera.fov = 32
		game.add_child(camera)
		for i in 5:
			var rig := Node3D.new()
			game.add_child(rig)
			var look := Fighter.clean([5 + i, 13, 1, [5, 4, 8, 7, 10][i], 12, 0, 0])
			look[16] = [4, 5, 7, 8, 3][i]
			look[17] = 6
			look[32] = 8
			look[8] = 10
			var parts := Fighter.build(rig, look, game.mp.material(Fighter.glow_of(look)))
			cast.append([rig, parts, {}])
		tick = 0
		return false
	game.player.global_position = Vector3(-5, 0.1, -43)
	var t := tick / 30.0
	var speed := 2.0 * smoothstep(0.3, 0.7, t) + 5.0 * smoothstep(1.0, 1.4, t)
	speed *= 1.0 - smoothstep(4.1, 4.6, t)
	var jump := clampf(t - 2.0, 0.0, 0.7)
	var turn := PI * smoothstep(3.1, 3.7, t)
	var y := 4.0 * jump * (0.7 - jump)
	var vy := 2.8 - 8.0 * jump if t >= 2 and t < 2.7 else 0.0
	var centre := Vector3(-5, 0.04 + y, -36)
	for i in 5:
		var rig: Node3D = cast[i][0]
		rig.position = centre + Vector3((2 - i) * 0.93, 0, 0)
		rig.rotation.y = turn + 1.15 * smoothstep(0.6, 1.9, t) - 1.15 * smoothstep(2.4, 3.1, t)
		var velocity := rig.basis * Vector3(0, 0, -speed) + Vector3.UP * vy
		Fighter.animate(cast[i][1], cast[i][2], velocity, 1.0 / 30)
	camera.make_current()
	camera.position = centre + Vector3(0, 1.05, -5.1)
	camera.look_at(centre + Vector3.UP * 0.88)
	RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	frame.resize(960, 540)
	if frame.save_jpg(folder.path_join("%03d.jpg" % tick), 0.96) != OK:
		quit(1)
		return true
	tick += 1
	if tick == 165:
		quit()
		return true
	return false
