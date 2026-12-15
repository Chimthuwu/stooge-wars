extends SceneTree
# Vertical visibility in City to Moon, seen through the player's own camera, in a real window:
#   godot --path . --resolution 1280x720 --script res://tools/vertical_shot.gd -- <output folder> [filter]
# Beside the tallest core tower: at its foot looking up, from its roof looking down its facade,
# from mid height looking up and down, and a fall alongside it looking down (the player is moved
# down at falling speed with a falling velocity, so the world streams as it does for a real fall).
# Each picture is saved with the frame's draw calls and objects, and the chunk rows kept.
# A diagnostic: it passes or fails nothing; read the pictures.

var game: Node
var w
var folder := "user://verticalshots"
var only := ""
var built := false
var shots: Array = []
var index := -1
var settle := 0
var tower_key := Vector2i.ZERO
var tower_info: Dictionary = {}
var log_lines: PackedStringArray = []
var frame_times: Array = []
var draws_seen: Array = []
var last_tick := 0
var process_ms: Array = []
var physics_ms: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _wall_spot(height: float, gap: float) -> Vector3:
	# Just outside the tower's south face, `gap` metres from the wall, at `height`.
	var middle := Vector3((tower_key.x + 0.5) * w.BLOCK, 0, (tower_key.y + 0.5) * w.BLOCK)
	var half: float = float(w._width_at(tower_info, height)) * 0.5
	return middle + Vector3(0, height, half + gap)

func _physics_process(_delta: float) -> bool:
	if game.warming:
		return false
	if not built:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		# DETAIL=0..3 and VIEW=0..3 measure one level of CITY DETAIL / VIEW DISTANCE (the saved settings are not written).
		if OS.get_environment("DETAIL") != "":
			game.settings.detail_distance = int(OS.get_environment("DETAIL"))
		if OS.get_environment("VIEW") != "":
			game.settings.view_distance = int(OS.get_environment("VIEW"))
		game.arena_choice = game.CITY
		game._build_arena()
		game._start_match()
		built = true
		return false
	if shots.is_empty():
		w = game.sky_world
		var best := 0.0
		for x in range(-3, 4):
			for z in range(-3, 4):
				var here: Dictionary = w.tower(x, z)
				if here.top > best and not here.has("giant") and not here.has("landmark"):
					best = here.top
					tower_key = Vector2i(x, z)
					tower_info = here
		print("tower ", tower_key, " top ", best, " width ", tower_info.width)
		var top: float = tower_info.top
		shots = [
			{"name": "foot_up", "at": _wall_spot(30.0, 2.5), "pitch": 1.45},
			{"name": "foot_level", "at": _wall_spot(30.0, 6.0), "pitch": 0.0, "turn": PI * 0.5},
			{"name": "mid_up", "at": _wall_spot(top * 0.5, 3.0), "pitch": 1.45},
			{"name": "mid_down", "at": _wall_spot(top * 0.5, 3.0), "pitch": -1.45},
			{"name": "mid_up_nofar", "at": _wall_spot(top * 0.5, 3.0), "pitch": 1.45, "hide": "far"},
			{"name": "mid_up_onlyfar", "at": _wall_spot(top * 0.5, 3.0), "pitch": 1.45, "hide": "near"},
			{"name": "side_view", "at": _wall_spot(top * 0.5, 3.0), "pitch": 0.0, "outside": Vector3(260, 0, 260)},
			{"name": "mid_up_far", "at": _wall_spot(top * 0.5, 18.0), "pitch": 1.2},
			{"name": "roof_edge_down", "at": _wall_spot(top - 2.0, 1.2), "pitch": -1.5},
			{"name": "fall_down_a", "at": _wall_spot(top - 20.0, 4.0), "pitch": -1.45, "fall": 1.6},
			{"name": "fall_down_b", "at": _wall_spot(top - 20.0, 4.0), "pitch": -1.45, "fall": 3.2},
			{"name": "fall_up", "at": _wall_spot(top - 20.0, 4.0), "pitch": 1.4, "fall": 3.0},
			{"name": "fall_across", "at": _wall_spot(top - 20.0, 4.0), "pitch": 0.1, "fall": 3.0, "turn": PI},
			{"name": "fall_perf", "at": _wall_spot(top - 10.0, 4.0), "pitch": -1.2, "fall": 8.0, "perf": true},
			{"name": "fall_spin", "at": _wall_spot(top - 20.0, 4.0), "pitch": -0.9, "fall": 2.4, "spin": 6.0},
		]
		if only != "":
			shots = shots.filter(func(s): return only in s.name)
		_next()
		return false
	var shot: Dictionary = shots[index]
	var p: CharacterBody3D = game.player
	settle += 1
	game.camera.rotation.x = float(shot.pitch)
	if not shot.has("spin"):
		p.rotation.y = float(shot.get("turn", 0.0))
	var t := settle / 60.0
	var speed := 55.0
	if shot.has("fall"):
		# Held at the top while the world streams in, then dropped at falling speed.
		var falling := maxf(t - 1.0, 0.0)
		p.global_position = shot.at - Vector3(0, speed * falling, 0)
		p.velocity = Vector3(0, -speed if falling > 0.0 else 0.0, 0)
		if shot.has("spin"):
			p.rotation.y = PI + falling * float(shot.spin)
		if shot.has("perf") and OS.get_environment("HIDEFAR") != "" and w.far_walls:
			w.far_walls.visible = false
		if shot.has("perf") and falling > 0.0:
			var tick := Time.get_ticks_usec()
			if last_tick > 0:
				frame_times.append((tick - last_tick) / 1000.0)
				draws_seen.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
				process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
				physics_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			last_tick = tick
		if falling >= float(shot.fall):
			_shoot(shot)
		return false
	p.global_position = shot.at
	p.velocity = Vector3.ZERO
	if settle >= 150:
		_shoot(shot)
	return false

func _shoot(shot: Dictionary) -> void:
	var hide: String = shot.get("hide", "")
	if w.far_walls:
		w.far_walls.visible = hide != "far"
	for key in w.chunks:
		w.chunks[key].visible = hide != "near"
	var eye: Camera3D = null
	if shot.has("outside"):
		# A camera well off to the side, looking at the tower: what is built round the player.
		eye = Camera3D.new()
		eye.far = 6000.0
		root.add_child(eye)
		eye.look_at_from_position(shot.at + shot.outside + Vector3(0, 40, 0), shot.at, Vector3.UP)
		eye.make_current()
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var path: String = folder.path_join("%02d_%s.png" % [index, shot.name])
	image.save_png(path)
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	# Holes: chunk cells inside the far layer's cut box (where the silhouettes are thrown away)
	# that have no real chunk built. Nothing at all is drawn there.
	var lo: Vector3 = w.far_material.get_shader_parameter("near_min")
	var hi: Vector3 = w.far_material.get_shader_parameter("near_max")
	var holes := 0
	var near_holes := 0
	var here: Vector3i = Vector3i((game.player.global_position / w.CHUNK).floor())
	for x in range(floori(lo.x / w.CHUNK.x), ceili(hi.x / w.CHUNK.x)):
		for y in range(floori(lo.y / w.CHUNK.y), ceili(hi.y / w.CHUNK.y)):
			for z in range(floori(lo.z / w.CHUNK.z), ceili(hi.z / w.CHUNK.z)):
				var key := Vector3i(x, y, z)
				var corner: Vector3 = Vector3(key) * w.CHUNK
				if corner.y < w.SURFACE_FROM or corner.y > w.TOP:
					continue
				if not w.chunks.has(key):
					holes += 1
					if (key - here).abs().x <= 1 and (key - here).abs().z <= 1 and absi(key.y - here.y) <= 4:
						near_holes += 1
	if shot.has("perf") and not frame_times.is_empty():
		var sorted := frame_times.duplicate()
		sorted.sort()
		var total := 0.0
		for t in frame_times:
			total += t
		var spikes := frame_times.filter(func(t): return t > 33.4).size()
		var line_perf := "PERF fall 8 s at 55 m/s (physics ticks %d, fps %d): frames %d avg %.2f ms p95 %.2f ms max %.2f ms over_33ms %d draws avg %d max %d" % [Engine.get_physics_frames(), Engine.get_frames_per_second(), frame_times.size(), total / frame_times.size(), sorted[int(sorted.size() * 0.95)], sorted[-1], spikes, int(draws_seen.reduce(func(a, b): return a + b, 0) / draws_seen.size()), draws_seen.max()]
		var proc_sorted := process_ms.duplicate()
		proc_sorted.sort()
		line_perf += " | script process avg %.2f ms max %.2f ms | video mem %d MB | objects %d" % [process_ms.reduce(func(a, b): return a + b, 0.0) / process_ms.size(), proc_sorted[-1], int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), int(Performance.get_monitor(Performance.OBJECT_COUNT))]
		line_perf += " | physics avg %.2f ms max %.2f ms" % [physics_ms.reduce(func(a, b): return a + b, 0.0) / physics_ms.size(), physics_ms.max()]
		print(line_perf)
		log_lines.append(line_perf)
	var line := "%s draws %d objects %d at %s rows_below %d chunks %d waiting %d cut %s..%s holes %d near_holes %d" % [shot.name, draws, objects, game.player.global_position, w.last_down, w.chunks.size(), w.waiting.size(), lo, hi, holes, near_holes]
	print(line)
	log_lines.append(line)
	if eye:
		eye.queue_free()
		game.camera.make_current()
	if w.far_walls:
		w.far_walls.visible = true
	for key in w.chunks:
		w.chunks[key].visible = true
	if index + 1 >= shots.size():
		var f := FileAccess.open(folder.path_join("log.txt"), FileAccess.WRITE)
		f.store_string("\n".join(log_lines))
		quit()
		return
	_next()

func _next() -> void:
	index += 1
	settle = 0
	var shot: Dictionary = shots[index]
	game.game_state = "playing"
	game.screen.visible = false
	var p: CharacterBody3D = game.player
	p.global_position = shot.at
	p.velocity = Vector3.ZERO
	# Facing the wall (north), or along it.
	p.rotation.y = float(shot.get("turn", 0.0))
	game.camera.rotation.x = float(shot.pitch)
