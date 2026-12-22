extends SceneTree
# Side-by-side record of Vice District before and after the outbreak, plus a zombie close-up.
#   godot --path . --script res://tools/zombie_shot.gd -- Z:/Temp/opencode/zombie_shots
# Diagnostic, not a test. Frames go to the path given as the first user argument.

# name, camera position, look-at, label
const SHOTS := [
	["street", Vector3(0, 2.2, 40), Vector3(0, 6, -60), "the strip"],
	["market", Vector3(-112, 3.6, 30), Vector3(-96, 1.4, 62), "Lantern Row night market"],
	["metro", Vector3(-122, -13.5, -2), Vector3(-92, -15, -13), "the metro platform"],
	["interior", Vector3(-64, 0.6, 30), Vector3(-78, 1, 18), "the pachinko parlour"],
	["club", Vector3(35.9, 0.8, -112), Vector3(48, 0.6, -110), "the Velvet Room"],
	["zombie", Vector3.ZERO, Vector3.ZERO, "a zombie close-up"],
]

var game
var frame := 0
var shot := 0
var wait := 0
var prepared := ""
var apoc := false
var path := "user://zombie_shots"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		path = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if frame < 2:
		return false
	if frame == 2:
		_build()
		return false
	if wait > 0:
		wait -= 1
		return false
	if shot < SHOTS.size():
		var view: Array = SHOTS[shot]
		var pose: Array = [view[1], view[2]]
		if view[0] == "zombie" and apoc and not game.zombie.actors.is_empty():
			var z = game.zombie.actors.values()[0]
			var at: Vector3 = z.position
			pose = [at + Vector3(-2.2, 1.6, 2.4), at + Vector3.UP * 1.1]
		game.player.global_position = pose[0]
		game.player.velocity = Vector3.ZERO
		game.camera.look_at(pose[1], Vector3.UP)
		game.health = 100.0
		if prepared != view[0]:
			prepared = view[0]
			return false
		if frame % 3 != 0:
			return false
		var image: Image = root.get_viewport().get_texture().get_image()
		var slug: String = ("apoc" if apoc else "normal") + "_" + str(view[0])
		image.save_png("%s/%s.png" % [path, slug])
		print("SHOT %s — %s" % [slug, view[3]])
		shot += 1
		wait = 6
		return false
	if not apoc:
		apoc = true
		shot = 0
		prepared = ""
		_outbreak()
		wait = 20
		return false
	quit(0)
	return true

func _build() -> void:
	game.arena_choice = MapCatalog.VICE_DISTRICT
	game.viewmodel_container.visible = false
	game.mp.bot_count = 0
	game.mp.vehicles_on = false
	game.game_state = "title"
	game._build_arena()
	game.game_state = "playing"
	if is_instance_valid(game.screen):
		game.screen.visible = false
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false
	wait = 30

func _outbreak() -> void:
	game.mp.zombie = true
	game.mp.zombie_id = "vice_district"
	game.zombie.begin()
