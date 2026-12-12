extends SceneTree
# Crawling Out of Hell from eight inspection cameras, in a real window (diagnostic, no pass/fail):
#   godot --path . --resolution 1280x720 --script res://tools/hell_shot.gd -- <output folder> [name filter]
# The player is parked beside each viewpoint (the world and its creatures stream round the player),
# a free camera takes the picture. Views 6 to 8 first put the campaign in the state they show
# (guardian down, ascent raised): that is set directly, not played, so say so when quoting them.

var game: Node
var w
var camera: Camera3D
var folder := "user://hellshots"
var built := false
var settle := 0
var index := -1
var shots: Array = []
var only := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _next() -> void:
	index += 1
	settle = 0
	var shot: Dictionary = shots[index]
	game.player.global_position = shot.pos - Vector3(0, 1.7, 0) + shot.get("park", Vector3.ZERO)
	game.player.velocity = Vector3.ZERO
	w.peak = game.player.global_position.y
	w._stream(game.player.global_position, 10000)
	if shot.has("do"):
		shot["do"].call()

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if not built:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		game.arena_choice = 11
		game._build_arena()
		game._start_match()
		built = true
		return false
	if camera == null:
		w = game.sky_world
		camera = Camera3D.new()
		camera.fov = 74.0
		camera.near = 0.06
		camera.far = 4000.0
		root.add_child(camera)
		var l = w.level
		var c = w.campaign
		var ascent_state := func():
			if not c.guardian_down:
				c.guardian_down = true
				c.stage = "ascent"
				c.raise_ascent()
		var all_stages := func():
			ascent_state.call()
			for i in range(1, l.STAGES + 1):
				c._raise_stage(i)
		shots = [
			{"name": "0a_spawn_south", "pos": l.at(0, 1.7, -4), "look": l.at(0, 3, 40), "wait": 30},
			{"name": "0b_spawn_gallery", "pos": l.at(2, 1.7, 8), "look": l.at(-18, 4, -16), "wait": 30},
			{"name": "0c_spawn_north_door", "pos": l.at(0, 1.7, 14), "look": l.at(0, 4, -40), "wait": 30},
			{"name": "1_opening", "pos": l.at(0, 1.7, -28), "look": l.at(0, 2.5, -75), "wait": 30},
			{"name": "2_first_encounter", "pos": l.at(0, 1.7, -58), "look": l.at(0, 1.5, -88), "wait": 160},
			{"name": "3_revelation", "pos": l.at(0, 6, 112), "look": l.at(0, 8, 175), "wait": 40},
			{"name": "4_major_region_chainworks", "pos": l.at(92, 14, 0), "look": l.at(150, 12, 0), "wait": 120},
			{"name": "5_boss_arena", "pos": l.at(0, 4, 140), "look": l.at(0, 12, 170), "wait": 200},
			{"name": "6_boss_aftermath", "pos": l.at(0, 4, 150), "look": l.at(20, 50, 190), "wait": 420, "do": ascent_state},
			{"name": "7_ascent_route", "pos": l.stages[1].top + Vector3(18, 5, 18), "look": l.stages[2].top + Vector3(0, -40, 0), "wait": 120, "do": all_stages},
			{"name": "8_platform_zero", "pos": l.stages[-1].top + Vector3(16, 5, 16), "look": l.stages[-1].top + Vector3(0, 1, 0), "wait": 120, "do": all_stages},
		]
		if only != "":
			shots = shots.filter(func(s): return only in s.name)
		_next()
		return false
	camera.make_current()
	settle += 1
	var shot: Dictionary = shots[index]
	camera.global_position = shot.pos
	camera.look_at(shot.look)
	game.camera.rotation.x = 0.0
	game.health = 100
	game.game_state = "playing"
	for i in 3:
		w._blend_air(0.5)
	if settle < int(shot.get("wait", 40)):
		return false
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var path: String = folder.path_join("%s.png" % shot.name)
	image.save_png(path)
	print("%s  %s" % [shot.name, path])
	if index + 1 >= shots.size():
		quit()
		return true
	_next()
	return false
