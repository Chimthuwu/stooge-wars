extends SceneTree
# Screenshots the first-person view holding each listed gun, in arena 0, in a real window:
#   godot --path . --resolution 1280x720 --script res://tools/gun_shot.gd -- <folder> [gun numbers...]
var game: Node
var folder := "user://gunshots"
var guns: Array = [14, 0, 5, 12]
var index := 0
var settle := 0
var built := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
	if args.size() > 1:
		guns = Array(args.slice(1)).map(func(a): return int(a))
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _process(_d: float) -> bool:
	if game.warming:
		return false
	if not built:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		game.arena_choice = 0
		game._build_arena()
		game._start_match()
		built = true
		_hold(guns[0])
		return false
	settle += 1
	if settle < 50:
		return false
	RenderingServer.force_draw(false)
	var path: String = folder.path_join("gun_%02d_%s.png" % [guns[index], game.WEAPON_NAMES[guns[index]].replace(" ", "_")])
	root.get_texture().get_image().save_png(path)
	print("SHOT ", path)
	index += 1
	if index >= guns.size():
		quit()
		return true
	_hold(guns[index])
	return false

func _hold(kind: int) -> void:
	settle = 0
	game.game_state = "playing"
	game.owned[kind] = true
	game.ammo[kind] = -1
	game._request_weapon_switch(kind)
