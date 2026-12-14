extends SceneTree
# Crawling Out of Hell's horizon, weather and lightning from the player's own places, in a real window
# (diagnostic, no pass/fail):
#   godot --path . --resolution 1280x720 --script res://tools/storm_shot.gd -- <output folder> [name filter]
# A shot with "strike" has that kind of lightning called, and is taken the first frame the flash is bright.

var game: Node
var w
var camera: Camera3D
var folder := "user://stormshots"
var built := false
var settle := 0
var index := -1
var shots: Array = []
var only := ""
var struck := false
var waited := 0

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
	struck = false
	waited = 0
	var shot: Dictionary = shots[index]
	game.player.global_position = shot.cam - Vector3(0, 1.7, 0)
	game.player.velocity = Vector3.ZERO
	w.peak = game.player.global_position.y
	w._stream(game.player.global_position, 10000)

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
		# From the open places at the bottom: the guardian's domain and the island; free camera lifted 30 m
		# to clear the pillars at the edge (a player on the floor sees less).
		# Diagnostic cameras below can start outside. Stage the threshold sequence
		# for the outdoor series; natural-input evidence is captured by hell_play.
		var dom: Vector3 = l.at(0, 24, 175)
		var isl: Vector3 = l.at(150, 30, 0)
		shots = [
			{"name": "gore_hall_stair", "cam": l.at(6, 1.7, 14), "look": l.at(-12, 1.0, -8), "wait": 60},
			{"name": "gore_hall_stake_cages", "cam": l.at(-8, 1.7, 14), "look": l.at(14, 5.0, 2), "wait": 60},
			{"name": "gore_tunnel", "cam": l.at(0, 1.7, -30), "look": l.at(0, 2.5, -90), "wait": 60},
			{"name": "gore_tunnel_wall", "cam": l.at(-5, 1.7, -50), "look": l.at(7, 3.5, -60), "wait": 60},
			{"name": "gore_ossuary", "cam": l.at(0, 1.7, -118), "look": l.at(0, 3.0, -150), "wait": 60},
			{"name": "gore_domain_altar", "cam": l.at(0, 1.7, 150), "look": l.at(0, 2.0, 188), "wait": 80},
			{"name": "gore_domain_altar_lightning", "cam": l.at(0, 1.7, 150), "look": l.at(0, 2.0, 188), "wait": 80, "strike": "near", "from": Vector3(0, 0, 300)},
			{"name": "storm_rain_ash", "cam": l.at(0, 1.7, 150), "look": l.at(100, 20, 300), "wait": 260, "storm": 1.0},
			{"name": "landmarks_castle_row", "cam": l.at(0, 24, 175), "look": l.at(-520, 110, 260), "wait": 100, "strike": "far", "from": Vector3(-1, 0, 0)},
			{"name": "landmarks_bolt_over_fire", "cam": l.at(0, 24, 175), "look": l.at(300, 60, 600), "wait": 100, "strike": "bolt", "from": Vector3(300, 0, 600)},
			{"name": "landmarks_bridge_gate", "cam": l.at(0, 24, 175), "look": l.at(250, 100, 560), "wait": 100, "strike": "rare", "from": Vector3(250, 0, 560)},
		]
		if only != "":
			shots = shots.filter(func(s): return only in s.name)
		_next()
		return false
	if "gore_domain" in shots[index].name or "storm_" in shots[index].name or "landmarks_" in shots[index].name:
		if w.campaign.state == w.campaign.State.UNDERCRYPT:
			w.campaign._threshold_entered(game.player)
	camera.make_current()
	settle += 1
	var shot: Dictionary = shots[index]
	camera.global_position = shot.cam
	camera.look_at(shot.look)
	game.camera.rotation.x = 0.0
	game.health = 100
	game.game_state = "playing"

	if shot.has("storm"):
		w.weather.age = 0.0
		w.weather.storm = shot.storm
	if settle < int(shot.get("wait", 40)):
		return false
	if shot.has("strike"):
		if not struck:
			struck = true
			w.weather.pulses.clear()
			w.weather.strike(shot.strike, shot.get("from", Vector3.ZERO))
			return false
		waited += 1
		if w.weather.flash < 0.35 and waited < 90:
			return false
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var path: String = folder.path_join("%s.png" % shot.name)
	image.save_png(path)
	print("%s  %s flash %.2f" % [shot.name, path, w.weather.flash])
	if index + 1 >= shots.size():
		quit()
		return true
	_next()
	return false
