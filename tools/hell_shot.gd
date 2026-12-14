extends SceneTree
# Staged art inspection. Free camera and parked player in every image.
# godot --path . --script res://tools/hell_shot.gd -- <output folder> [filter]
# Ascent views explicitly raise the landings. hell_play records the playable transition.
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
		game.arena_choice = game.JOURNEY
		game._build_arena()
		game._start_match()
		game.sky_world.woke = true   # before its first frame, or the wake-up fade hides the shots
		built = true
		return false
	if camera == null:
		w = game.sky_world
		w.woke = true   # no wake-up fade over the pictures
		camera = Camera3D.new()
		camera.fov = 74.0
		camera.near = 0.06
		camera.far = 4000.0
		root.add_child(camera)
		var l = w.level
		var c = w.campaign
		var outdoor_state := func():
			if c.state == c.State.UNDERCRYPT:
				c._threshold_entered(game.player)
		var ascent_state := func():
			if not c.guardian_down:
				if not w.horizon.visible:
					c._threshold_entered(game.player)
					c.reveal_hell()
				c.state = c.State.ASCENT
				w.weather.set_profile(w.weather.Profile.ASCENT)
				c.guardian_down = true
				c.stage = "ascent"
				c.raise_ascent()
		var all_stages := func():
			ascent_state.call()
			for i in range(c.raised_stage+1, l.STAGES + 1):
				c._raise_stage(i)
		shots = [
			{"name":"01_burial_vault","pos":l.at(1,1.7,3),"look":l.at(-3,2,-27)},
			{"name":"02_corner","pos":l.at(-4,1.7,-32),"look":l.at(-4,1.5,-49),"wait":45},
			{"name":"03_drain_remains","pos":l.at(-9,2,-55),"look":l.at(-24,0.5,-59)},
			{"name":"04_gate","pos":l.at(9,2,-136),"look":l.at(23,3,-136)},
			{"name":"05_open_gate","pos":l.at(33,2,-136),"look":l.at(480,75,-135),"wait":220,"do":outdoor_state},
			{"name":"06_archfiend","pos":l.at(0,3,140),"look":l.at(0,8,170),"wait":100,"do":outdoor_state},
			{"name":"07_spiral","pos":l.ascent[10].top+Vector3(4,3,5),"look":l.ascent[10].top,"do":ascent_state,"wait":420},
			{"name":"08_underside","pos":l.ascent[10].top+Vector3(-6,-4,3),"look":l.ascent[10].top+Vector3(-3,-2,0),"do":ascent_state,"wait":150},
			{"name":"09_pad","pos":l.pads[4].pos+Vector3(-4,3,5),"look":l.pads[4].pos,"do":all_stages,"wait":100},
			{"name":"10_chainworks","do":all_stages,"wait":100,"pos":l.stages[3].top+Vector3(0,5,-15),"look":l.stages[3].top+Vector3(0,12,85)},
			{"name":"11_blood_citadel","do":all_stages,"wait":100,"pos":l.stages[8].top+Vector3(1,6,18),"look":l.stages[8].top+Vector3(0,15,-100)},
			{"name":"12_bone_heights","do":all_stages,"wait":100,"pos":l.stages[15].top+Vector3(-2,5,-18),"look":l.stages[15].top+Vector3(0,10,95)},
			{"name":"13_zero","pos":l.stages[-1].top+Vector3(-19,7,-18),"look":l.stages[-1].top,"park":Vector3(19,-4,18),"do":all_stages,"wait":150}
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

	if settle < int(shot.get("wait", 40)):
		return false
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var path: String = folder.path_join("%s.png" % shot.name)
	if image.save_png(path) != OK:
		quit(1)
		return true
	print("rendered draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("%s  %s" % [shot.name, path])
	if index + 1 >= shots.size():
		quit()
		return true
	_next()
	return false
