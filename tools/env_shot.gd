extends SceneTree
# Pictures of chosen spots, with people killed there on request, in a real window:
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/env_shot.gd -- <views.json> <folder>
# views.json: [{"map": 12, "name": "nyuk", "from": [x,y,z], "at": [x,y,z], "clock": 8.5, "time": 4,
#   "weather": 1, "bodies": [[x,y,z], ...], "kill": radius, "wait": frames}]
#   time/weather are the room settings (0 leaves them); bodies are fighters who die at that point;
#   kill shoots every civilian within that many metres of "at".
#   "meta": a camera the map left on its root as [stand, look at], in place of from/at.
# Diagnostic, not a test: it is how the maps are looked at.

const Fighter := preload("res://fighter.gd")
const Builder := preload("res://arena_builder.gd")

var game: Node
var views: Array = []
var folder := ""
var at := -1
var built := -1
var wait := 0
var staged := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	views = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	folder = args[1]
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false      # quicker: no city behind the menu
	root.add_child(game)

static func spot(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if at < 0:
		_next()
		return false
	for part in game.viewmodel_container.find_children("*", "VisualInstance3D", true, false):
		part.layers = 0      # the game shows the gun again every frame
	if at >= views.size():
		quit()
		return true
	var view: Dictionary = views[at]
	if view.has("meta") and not view.has("from"):
		var pair: Array = game.arena_root.get_meta(view.meta)
		view["from"] = [pair[0].x, pair[0].y + 1.6, pair[0].z]
		view["at"] = [pair[1].x, pair[1].y, pair[1].z]
	if view.has("time"):
		game.mp.env_time = int(view.time)
	if view.has("weather"):
		game.mp.env_weather = int(view.weather)
	game.mp.match_clock = view.get("clock", 8.5)
	game.player.global_position = spot(view.from) - Vector3.UP * (game.camera.global_position.y - game.player.global_position.y)
	game.player.velocity = Vector3.ZERO
	game.camera.look_at(spot(view["at"]), Vector3.UP)
	game.health = 100
	wait -= 1
	if wait > 0:
		return false
	if not staged:
		staged = true
		wait = 0
		if view.has("bodies"):
			var n := 0
			for place in view.bodies:
				var look: Array = Fighter.bot_look(n)
				game.riding.gore.fallen(spot(place), look, Builder.create_material(Color.CYAN, 0.3, 0.5, Color.CYAN, 0.75), Vector3(sin(n * 2.0), 0, cos(n * 2.0)), false)
				n += 1
			wait = 150
		if view.has("kill"):
			for crowd in get_nodes_in_group("civilians"):
				for p in crowd.people:
					if p.global_position.distance_to(spot(view["at"])) < view.kill:
						crowd.kill(p.number)
			wait = 150
		if wait > 0:
			return false
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, view.name])
	print("SHOT ", view.name)
	_next()
	return false

func _next() -> void:
	at += 1
	staged = false
	if at >= views.size():
		return
	wait = int(views[at].get("wait", 25))
	if int(views[at].map) == built:
		return
	built = int(views[at].map)
	game.arena_choice = built
	game.viewmodel_container.visible = false
	game.mp.bot_count = 0
	game.game_state = "title"
	game._build_arena()
	game.game_state = "playing"
	if is_instance_valid(game.screen):
		game.screen.visible = false
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false
	wait = 60
