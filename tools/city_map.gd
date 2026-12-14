extends SceneTree
# Writes City to Moon's layout as JSON, for tools/city_map.py to draw as a top-down map:
#   godot --headless --path . --script res://tools/city_map.gd -- <out.json>
var game
var f := 0
func _initialize():
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)
func _process(_d) -> bool:
	f += 1
	if f == 3:
		game.mp.bot_count = 0
		game.arena_choice = game.CITY
		game._build_arena()
	elif f == 10:
		var w = game.sky_world
		var out := {"block": w.BLOCK, "core": w.CORE, "edge": w.EDGE, "home": [w.home.x, w.home.z], "moon": [w.moon.x, w.moon.z], "towers": [], "loops": [], "landmarks": [], "rewards": w.starter.filter(func(s): return s.get("fixed", false)).map(func(s): return [s.kind, s.pos.x, s.pos.z]), "rail": {"z": w.TRACK_Z, "reach": w.TRACK_REACH, "stations": w.train.line.stations}, "pad": [(w.DESCENT_BLOCK.x + 0.5) * w.BLOCK, (w.DESCENT_BLOCK.y + 0.5) * w.BLOCK], "bay": [w.bay_spot.x, w.bay_spot.z], "climb": []}
		for x in range(-14, 14):
			for z in range(-14, 14):
				var t: Dictionary = w.tower(x, z)
				if t.top > 0.0:
					# ... and the radius its jungle trunk stands at (half way up): the forest's footprint.
					out.towers.append([x, z, t.top, t.width, t.has("hall"), w._ring(x, z), w._trunk_radius(t, t.top * 0.5, 0.0)])
		for loop in w.Highways.loops:
			out.loops.append({"y": loop.y, "pts": Array(loop.pts).map(func(p): return [p.x, p.y])})
		for key in w.Landmarks.SITES:
			var site = w.Landmarks.SITES[key]
			out.landmarks.append([key, site.at.x, site.at.y, site.foot])
		for step in w.climb.steps:
			out.climb.append([step.at.x, step.at.z, step.at.y])
		var path: String = OS.get_cmdline_user_args()[0]
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(out))
		file.close()
		print("MAP written ", path, " towers=", out.towers.size())
		quit()
	return false
