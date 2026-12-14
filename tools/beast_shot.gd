extends SceneTree
# The creatures of Crawling Out of Hell, one by one and together, in a real window (diagnostic, no pass/fail):
#   godot --path . --resolution 1280x720 --script res://tools/beast_shot.gd -- <output folder> [name filter]
# Each is spawned for real (critters.spawn), taken out of the fight so it holds still, and posed with the
# animation code at rest or at the height of its wind-up. Shown in the lit hall and in the dark tunnel,
# at fighting distance, under the world's own lighting. Says nothing about how they move or fight.

const Beasts = preload("res://sky/hell_beasts.gd")

var game: Node
var w
var camera: Camera3D
var folder := "user://beastshots"
var wake_elapsed := 0.0
var built := false
var settle := 0
var index := -1
var shots: Array = []
var only := ""
var held: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _place(kind: String, at: Vector3, yaw: float, wind: float = 0.0, strike: float = 0.0) -> Dictionary:
	var entry: Dictionary = w.critters.spawn(kind, at + Vector3(0, w.critters.KINDS[kind].size, 0))
	w.critters.alive.erase(entry)
	entry.node.rotation.y = yaw + PI   # faces the camera, which is south of it
	entry.pose = [wind, strike]
	held.append(entry)
	return entry

func _clear() -> void:
	for entry in held:
		if is_instance_valid(entry.node):
			entry.node.queue_free()
	held.clear()

func _next() -> void:
	index += 1
	settle = 0
	_clear()
	var shot: Dictionary = shots[index]
	game.player.global_position = shot.cam - Vector3(0, 1.7, 0)
	game.player.velocity = Vector3.ZERO
	w.peak = game.player.global_position.y
	w._stream(game.player.global_position, 10000)
	shot["make"].call()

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
		var hall: Vector3 = l.at(0, 0.06, -6)     # lit hall floor, south of the middle
		var dark: Vector3 = l.at(0, 0.0, -62)     # the meat tunnel
		# [name, kind, camera distance, wind-up, height to look at]. The insects are small and low, so the
		# camera looks at their own height and not at a person's chest.
		var looks := [["imp", "hell_imp", 3.6, 0.0], ["crawler", "hell_crawler", 4.6, 0.0], ["flayed", "flayed", 4.6, 0.0],
			["abomination", "abomination", 7.0, 0.0], ["spitter", "spitter", 5.5, 0.0], ["stalker", "stalker", 4.5, 0.0],
			["hound", "hound", 5.0, 0.0], ["mourner", "mourner", 4.8, 0.0], ["priest", "priest", 4.8, 0.0],
			["skitter", "skitter", 2.6, 0.0, 0.35], ["harvestman", "harvestman", 4.2, 0.0, 0.9],
			["mantis", "mantis", 4.4, 0.0, 1.1], ["centipede", "centipede", 4.0, 0.0, 0.5],
			["deathmoth", "deathmoth", 3.2, 0.0, 1.0]]
		shots = []
		for item in looks:
			var name: String = item[0]
			var kind: String = item[1]
			var d: float = item[2]
			var eye: float = item[4] if item.size() > 4 else 1.5
			for where in [["hall", hall, l.at(0, 1.7, 0) - hall + Vector3(0, 0, 0)], ["dark", dark, Vector3.ZERO]]:
				var spot: Vector3 = where[1]
				var cam := spot + Vector3(0.5, maxf(0.7, eye + 0.5), d)
				shots.append({"name": "%s_%s" % [name, where[0]], "cam": cam, "look": spot + Vector3(0, eye, 0), "wait": 50,
					"make": func(): _place(kind, spot, 0.0)})
			var spot2: Vector3 = hall
			shots.append({"name": "%s_windup" % name, "cam": spot2 + Vector3(2.5, maxf(0.7, eye + 0.5), d * 0.9), "look": spot2 + Vector3(0, minf(1.0, eye), 0), "wait": 50,
				"make": func(): _place(kind, spot2, 0.0, 1.0, 0.0)})
		shots.append({"name": "group", "cam": hall + Vector3(0, 2.2, 17.0), "look": hall + Vector3(0, 1.4, 0), "wait": 50,
			"make": func():
				_place("hell_imp", hall + Vector3(-6, 0, 2), 0.3)
				_place("hell_crawler", hall + Vector3(-2.5, 0, 5), -0.2, 0.5)
				_place("flayed", hall + Vector3(1, 0, -3), 0.1)
				_place("abomination", hall + Vector3(5, 0, 1), -0.3)
				_place("spitter", hall + Vector3(-9, 0, -4), 0.5, 0.8)
				_place("stalker", hall + Vector3(8, 0, 6), -0.6)
				_place("hound", hall + Vector3(3, 0, 8), -0.7)
				_place("priest", hall + Vector3(-5, 0, -5), 0.2)
				_place("mourner", hall + Vector3(-1.5, 0, -6), 0.0)})
		var boss_at: Vector3 = l.at(0, 12, -330) if l.encounters.filter(func(e): return e.boss).is_empty() else l.encounters.filter(func(e): return e.boss)[0].center + Vector3(0, 12, 0)
		shots.append({"name": "archfiend", "cam": boss_at + Vector3(0, 1.0, 26.0), "look": boss_at + Vector3(0, 1.5, 0), "wait": 50,
			"make": func(): _place("archfiend", boss_at - Vector3(0, 5.5, 0), 0.0)})
		shots.append({"name": "archfiend_windup", "cam": boss_at + Vector3(-7, 1.0, 24.0), "look": boss_at + Vector3(0, 1.5, 0), "wait": 50,
			"make": func(): _place("archfiend", boss_at - Vector3(0, 5.5, 0), 0.0, 1.0, 0.0)})
		# The real encounters, as the campaign places them and the creatures move (not held still).
		shots.append({"name": "enc_chainworks", "cam": l.at(104, 12, 0), "look": l.at(150, 11, 0), "wait": 260, "live": true, "make": func(): pass})
		shots.append({"name": "enc_guardian", "cam": l.at(0, 4, 138), "look": l.at(0, 12, 172), "wait": 900, "live": true, "make": func(): pass})
		if only != "":
			shots = shots.filter(func(s): return only in s.name)
		_next()
		settle = -260      # the world fades in from black
		return false
	wake_elapsed += _delta
	camera.make_current()
	settle += 1
	var shot: Dictionary = shots[index]
	camera.global_position = shot.cam
	camera.look_at(shot.look)
	game.camera.rotation.x = 0.0
	game.health = 100
	game.game_state = "playing"
	for i in 3:
		w._blend_air(0.5)
	for entry in held:
		if is_instance_valid(entry.node) and not shot.has("live"):
			Beasts.animate(entry.kind.rig, entry.parts, 0.0, 0.0, entry.pose[0], entry.pose[1], 1.7, 0.0)
	if wake_elapsed < 6.2 or settle < int(shot.get("wait", 40)):
		return false
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var path: String = folder.path_join("%s.png" % shot.name)
	image.save_png(path)
	# The middle of the frame at twice the size: the creature, at gameplay distance, in detail.
	var crop := image.get_region(Rect2i(image.get_width() / 4, image.get_height() / 6, image.get_width() / 2, image.get_height() * 2 / 3))
	crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_LANCZOS)
	crop.save_png(path.replace(".png", "_zoom.png"))
	print("%s  %s" % [shot.name, path])
	if index + 1 >= shots.size():
		quit()
		return true
	_next()
	return false
