extends SceneTree
# Renders City to Moon from a set of inspection cameras, in a real window:
#   godot --path . --resolution 1280x720 --script res://tools/city_shot.gd -- <output folder>
# The player is parked at each viewpoint (the city streams round the player), the match is
# held still, and a free camera takes the picture after the frame has been drawn.

var game: Node
var w
var camera: Camera3D
var folder := "user://cityshots"
var built := false
var settle := 0
var index := -1
var shots: Array = []
var only := ""   # optional second argument: only shots whose name contains this

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

# Up to `count` hall interiors in the core: inside the lit way in of a stack, looking in.
func _halls(count: int) -> Array:
	var found: Array = []
	for x in range(-3, 4):
		for z in range(-3, 4):
			var here: Dictionary = w.tower(x, z)
			if not here.has("hall"):
				continue
			var middle := Vector3((x + 0.5) * w.BLOCK, 0, (z + 0.5) * w.BLOCK)
			for row in range(int(w.ROOM_FROM / w.CHUNK.y), int(here.top / w.CHUNK.y)):
				var y: float = row * w.CHUNK.y + 1.0
				var step: Vector2i = w.entrance_step(x, z, y)
				if step == Vector2i.ZERO:
					continue
				var out := Vector3(step.x, 0, step.y)
				var eye := middle + out * (float(here.width) * 0.5 - 2.0) + Vector3(0, y + 1.6, 0)
				found.append({"pos": eye, "look": middle + Vector3(0, y + 1.0, 0), "name": "interior_%d" % (found.size() + 1)})
				break
			if found.size() >= count:
				return found
	return found

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if not built:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		game.arena_choice = game.CITY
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
		var home: Vector3 = w.home
		var moon: Vector3 = w.moon
		var sites: Dictionary = w.Landmarks.SITES
		shots = [
			{"pos": home + Vector3(-260, 260, 380), "look": home + Vector3(0, -40, 0), "name": "city_overview"},
			{"pos": home + Vector3(0, 6, 9), "look": home + Vector3(-60, 10, -120), "name": "start_roof"},
			{"pos": home + Vector3(0, 3, 0), "look": moon, "name": "start_moon_overhead"},
			{"pos": home + Vector3(60, -20, 40), "look": home + Vector3(-80, -10, -60), "name": "street_between_towers"},
		]
		shots.append_array(_halls(3))
		for key in sites:
			var at: Vector2 = sites[key].at
			var toward := (Vector2(home.x, home.z) - at).normalized()
			var eye := at + toward * (float(sites[key].foot) + 120.0)
			shots.append({"pos": Vector3(eye.x, 640, eye.y), "look": Vector3(at.x, 560, at.y), "name": "landmark_" + key})
		var bay: Vector3 = w.bay_spot
		shots.append({"pos": Vector3(0, 900, 0), "look": Vector3(0, 540, 1), "name": "highways_above"})
		shots.append({"pos": bay + Vector3(0, 2.2, 0) - w.bay_to_road() * 4.0 - Vector3(cos(w.bay_heading), 0, -sin(w.bay_heading)) * 22.0, "look": bay + Vector3(cos(w.bay_heading), 0, -sin(w.bay_heading)) * 40.0, "name": "highway_road_level"})
		# The road and the sky above it, in the jungle: the traffic should be animals there.
		shots.append({"pos": Vector3(0, 900, 0), "look": Vector3(0, 540, 1), "name": "jungle_highways_above", "biome": 1})
		shots.append({"pos": bay + Vector3(0, 2.2, 0) - w.bay_to_road() * 4.0 - Vector3(cos(w.bay_heading), 0, -sin(w.bay_heading)) * 22.0, "look": bay + Vector3(cos(w.bay_heading), 0, -sin(w.bay_heading)) * 40.0, "name": "jungle_highway_road_level", "biome": 1})
		for sx in w.train.line.stations:
			var outward := -signf(sx)
			shots.append({"pos": Vector3(sx + outward * 26.0, w.TRACK_Y + 6, w.TRACK_Z + 4), "look": Vector3(sx, w.TRACK_Y + 1.5, w.TRACK_Z + 3), "name": "station_%d" % int(sx)})
		shots.append({"pos": Vector3(-60, w.TRACK_Y + 3, w.TRACK_Z + 10), "look": Vector3(40, w.TRACK_Y + 1, w.TRACK_Z), "name": "rail_through_towers"})
		shots.append({"pos": home + Vector3(30, 6, 30), "look": home + Vector3(0, 300, 0), "name": "ascent_from_start"})
		shots.append({"pos": home + Vector3(60, 2, 60), "look": home + Vector3(30, -200, 20), "name": "look_down_from_home"})
		shots.append({"pos": home + Vector3(150, 60, 150), "look": home + Vector3(0, -520, 0), "name": "city_look_down_far"})
		shots.append({"pos": Vector3(moon.x + 40, 1180, moon.z + 40), "look": Vector3(moon.x, 700, moon.z), "name": "ascent_looking_down"})
		shots.append({"pos": Vector3(moon.x + 118, moon.y + 6, moon.z + 30), "look": Vector3(moon.x + 60, moon.y - 10, moon.z), "name": "moon_arrival"})
		# The same views, plain and then jungle: the whole city should change, not one tree in it.
		var views := [
			["overview", home + Vector3(-260, 260, 380), home + Vector3(0, -40, 0)],
			["core_close", home + Vector3(40, 90, 90), home + Vector3(-40, 60, -60)],
			["street_up", home + Vector3(60, -20, 40), home + Vector3(-80, 160, -60)],
			["far_forest", home + Vector3(0, 60, 0), home + Vector3(420, 140, -120)],
		]
		var rooms := _halls(1)
		if not rooms.is_empty():
			views.append(["hall", rooms[0].pos, rooms[0].look])
		# A tower's top against the sky, where a leaning crown should show: the dark cities bend the
		# whole body of a tower, not just its facade.
		var tall := Vector2i.ZERO
		var peak_height := 0.0
		for x in range(-3, 4):
			for z in range(-3, 4):
				var here: Dictionary = w.tower(x, z)
				if here.top > peak_height and not here.has("hall") and not here.has("giant") and not here.has("landmark"):
					peak_height = here.top
					tall = Vector2i(x, z)
		if peak_height > 240.0:
			var peak := Vector3((tall.x + 0.5) * w.BLOCK, peak_height, (tall.y + 0.5) * w.BLOCK)
			views.append(["tops", peak + Vector3(110, 40, 110), peak + Vector3(0, -35, 0)])
		# The same views in every look the city has: a transformation has to be comparable, not a
		# different set of camera angles per biome.
		var looks := {"plain": 0, "jungle": 1, "psych": 6, "hell": 8}
		for view in views:
			for look in looks:
				shots.append({"pos": view[1], "look": view[2], "name": "%s_%s" % [look, view[0]], "biome": looks[look]})
		var pad := Vector3((w.DESCENT_BLOCK.x + 0.5) * w.BLOCK, w.HOME_HEIGHT, (w.DESCENT_BLOCK.y + 0.5) * w.BLOCK)
		shots.append({"pos": pad + Vector3(16, 8, 14), "look": pad, "name": "descent_pad"})
		var zero: Vector3 = w.depths.zeros[0]
		shots.append({"pos": zero + Vector3(0, 3, 0), "look": zero + Vector3(30, -4, 0), "name": "depths_platform_0"})
		shots.append({"pos": zero + Vector3(0, 8, 0), "look": zero + Vector3(24, -300, 0), "name": "depths_shaft_look_down"})
		if only != "":
			shots = shots.filter(func(s): return only in s.name)
		_next()
		return false
	camera.make_current()
	settle += 1
	# The streaming follows the player's own view; a downward shot points it down too.
	game.camera.rotation.x = -1.4 if str(shots[index].name).contains("look_down") else 0.0
	# A lookup view is held in its biome (the blend would otherwise ease a held look back out).
	var biome: int = int(shots[index].get("biome", -1))
	if biome >= 0 and (settle == 1 or biome != w.biome):
		w.biome = biome
		# The world's own blend moves every number that matters, so ask it rather than setting them.
		for i in 60:
			w._blend_air(0.5)
		if w.far_material:
			w.far_material.set_shader_parameter("mixes", w.look_mix)
	w.far_look(w.look_mix.x > 0.001)
	if settle < 40:
		return false
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var shot: Dictionary = shots[index]
	var path: String = folder.path_join("%02d_%s.png" % [index, shot.name])
	image.save_png(path)
	print("%s  %s" % [shot.name, path])
	if index + 1 >= shots.size():
		quit()
		return true
	_next()
	return false

func _next() -> void:
	index += 1
	settle = 0
	var shot: Dictionary = shots[index]
	# Park the player there, held still, so the chunks round the view are built.
	game.game_state = "paused"
	game.player.global_position = shot.pos
	game.player.velocity = Vector3.ZERO
	var up := Vector3.UP
	if absf((shot.look - shot.pos).normalized().dot(Vector3.UP)) > 0.98:
		up = Vector3.FORWARD
	camera.look_at_from_position(shot.pos, shot.look, up)
