extends SceneTree
# What the player sees, through the player's own camera with the HUD on: the Undercrypt opening and the
# hell monkeys on the climb. A diagnostic with no pass or fail; it needs a window.
#   godot --audio-driver Dummy --path . --script res://tools/journey_shot.gd -- <output folder> [filter]
# The "hall" views stand in the room as it is after waking. The "climb" views raise the landings
# directly and put the player on one, then let the encounter run live for a moment before the picture.
var game: Node
var w
var folder := "user://journeyshots"
var only := ""
var shots: Array = []
var index := -1
var settle := 0
var wake_seconds := 0.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else folder
	only = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(folder)
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _hall(name: String, x: float, z: float, yaw: float, pitch := 0.0, y := 0.1) -> void:
	shots.append({"name": name, "pos": w.level.at(x, y, z), "yaw": yaw, "pitch": pitch, "wait": 40})

func _climb(name: String, stage: int, wait: int) -> void:
	shots.append({"name": name, "stage": stage, "wait": wait})

func _plan() -> void:
	_hall("hall_01_waking", 0, 0, 0)
	_hall("hall_02_left", 0, 0, 80)
	_hall("hall_03_right", 0, 0, -80)
	_hall("hall_04_behind", 0, 0, 180)
	_hall("hall_05_from_south", 0, 16, 0, 4)
	_hall("hall_06_north_door", 0, -11, 0, 4)
	_hall("hall_07_alcove", -8, 10, 230)
	_hall("hall_08_gallery", -2, -10, 60, 6)
	_hall("hall_09_corner", 19, -19, -135, 4)
	_hall("hall_10_from_gallery", -17, -13, -130, -8, 4.6)
	_hall("hall_11_look_back", 0, -27, 180, 2)
	_hall("hall_12_tunnel", 0, -21, 0, 0)
	# Hallucinations, each started on purpose and caught a moment later.
	for v in [["vision_01_ring", "ring", 0, 0, 0, 60], ["vision_02_writing", "writing", -12, 10, 60, 50], ["vision_03_behind", "behind", 0, -8, 0, 30], ["vision_04_blackout", "blackout", 0, 8, 0, 103], ["vision_05_rush", "rush", 0, 6, 0, 45], ["toy_01_wakes", "cymbal", 0, -8, 0, 70], ["toy_02_claps", "cymbal", 0, -8, 0, 260], ["toy_03_troop", "troop", 0, -9, 0, 200], ["toy_04_stick", "stick", 0, 2, 0, 150], ["toy_05_stick_near", "stick", 0, 4, 0, 330]]:
		_hall(v[0], v[2], v[3], v[4])
		shots[-1]["vision"] = v[1]
		shots[-1].wait = v[5]
	_hall("vision_06_eyes", -10, 0, 90, 6)
	shots[-1]["vision"] = "eyes"
	_hall("eye_01_grate", 0, 1.2, 0, 74)
	_hall("eye_02_star", 0, -147, 0, 18)
	_hall("ossuary_01", 0, -116, 0, 4)
	_hall("ossuary_02", -4, -143, 0, 6)
	_hall("tunnel_01", -3, -44, 0, 2)
	_hall("tunnel_02", 0, -26, 0, 2)
	_hall("hall_13_idol", 4.5, 4.5, -135, 3)
	_hall("hall_14_crucified", 1.5, -8.5, -38, 0)
	_hall("hall_15_seal", 0, 4.6, 0, -32)
	_hall("hall_16_cell", -17, 26, 180, 0)
	_climb("climb_01_first", 1, 190)
	_climb("climb_02_middle", 10, 230)
	_climb("climb_03_upper_alpha", 16, 230)
	_climb("climb_04_top", 19, 230)
	for e in [["eye_great_02", 2], ["eye_great_09", 9], ["eye_great_17", 17], ["sky_04", 4], ["sky_12", 12], ["sky_18", 18]]:
		_climb(e[0], e[1], 70)
		shots[-1]["great" if e[0].begins_with("eye") else "sky"] = true
	_climb("route_spiral", 1, 440)
	shots[-1]["spiral"] = true
	for i in w.level.COURSES:
		_climb("route_%02d" % i, i, 100)
		shots[-1]["course"] = true
	_climb("route_gallery", 17, 100)
	shots[-1]["gallery"] = true
	if only != "":
		shots = shots.filter(func(s): return only in s.name)

func _next() -> void:
	index += 1
	settle = 0
	var shot: Dictionary = shots[index]
	var p: CharacterBody3D = game.player
	p.velocity = Vector3.ZERO
	if shot.has("stage"):
		var c = w.campaign
		if not c.guardian_down:
			if not w.horizon.visible:
				c._threshold_entered(p)
				c.reveal_hell()
			c.stage = "ascent"
			c.guardian_down = true
			c.state = c.State.ASCENT
			w.weather.set_profile(w.weather.Profile.ASCENT)
		for i in range(c.raised_stage + 1, shot.stage + 1):
			c._raise_stage(i)
		c.reached = shot.stage
		if shot.has("spiral"):
			c.raise_ascent()
		p.global_position = w.level.stages[shot.stage - 1].top + Vector3(0, 0.3, 14)
		if shot.has("course"):
			p.global_position = w.level.stages[shot.stage-1].top + w.level.COURSES[shot.stage]*12 + Vector3.UP*0.3
		elif shot.has("gallery"):
			p.global_position = w.level.recovery[shot.stage-1][0].top + Vector3.UP*0.3
		p.rotation.y = 0.0
	else:
		p.global_position = shot.pos
		p.rotation.y = deg_to_rad(shot.yaw)
		game.camera.rotation.x = deg_to_rad(shot.pitch)
	w.peak = p.global_position.y
	w.visions.clear()
	w.visions.next = 999.0
	if shot.has("vision"):
		w.visions.dread = 0.85

# Looks at the middle of the monkeys, as a player under attack would.
func _face() -> void:
	var sum := Vector3.ZERO
	var n := 0
	for ape in get_nodes_in_group("sky_creatures"):
		if ape.is_visible_in_tree() and ape.global_position.distance_to(game.player.global_position) < 40.0:
			sum += ape.global_position + Vector3.UP * 1.2
			n += 1
	if n == 0:
		return
	var d: Vector3 = sum / n - game.camera.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)
	game.camera.rotation.x = asin(clampf(d.y / d.length(), -0.5, 0.5))

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if w == null:
		if game.game_state != "title":
			return false
		game.mp.bot_count = 0
		game.arena_choice = game.JOURNEY
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		game.game_state = "playing"
		game.screen.visible = false
		w = game.sky_world
		return false
	game.game_state = "playing"
	game.health = 100
	settle += 1
	if index < 0:
		wake_seconds += _delta
		if wake_seconds > 6.0:   # past the waking fade
			_plan()
			if shots.is_empty():
				quit(1)
				return true
			_next()
		return false
	var shot: Dictionary = shots[index]
	if shot.has("spiral") and settle == 422:
		game.player.global_position = w.level.ascent[9].top + Vector3.UP*0.1
		game.player.velocity = Vector3.ZERO
	if (shot.has("course") or shot.has("gallery")) and settle == 82:
		var top: Vector3 = w.level.stages[shot.stage-1].top
		var direction: Vector3 = w.level.COURSES[shot.stage]
		game.player.global_position = top + direction*16.2 + Vector3.UP*0.3 if shot.has("course") else w.level.recovery[shot.stage-1][0].top + Vector3.UP*0.3
		game.player.velocity = Vector3.ZERO
	if shot.has("great"):
		var d: Vector3 = w.eyes.global_position - game.camera.global_position
		game.player.rotation.y = atan2(-d.x, -d.z)
		game.camera.rotation.x = asin(clampf(d.y / d.length(), -1.0, 1.0))
	elif shot.has("spiral"):
		var d: Vector3 = w.level.ascent[11].top - game.camera.global_position
		game.player.rotation.y = atan2(-d.x,-d.z)
		game.camera.rotation.x = asin(clampf(d.normalized().y,-1.0,1.0))
	elif shot.has("course") or shot.has("gallery"):
		var dir: Vector3 = w.level.COURSES[shot.stage]
		if shot.has("gallery"):
			dir = w.level.recovery[shot.stage-1][0].lift - game.camera.global_position
		game.player.rotation.y = atan2(-dir.x,-dir.z)
		game.camera.rotation.x = -0.12
	elif shot.has("sky"):
		game.player.rotation.y = shot.stage * 1.1
		game.camera.rotation.x = 0.42
	elif shot.has("stage"):
		_face()
	if shot.has("vision"):
		w.visions.dread = maxf(w.visions.dread, 0.8)
		if settle == 8 and shot.vision != "eyes":
			print("vision ", shot.vision, " ", w.visions.begin(shot.vision))
		if shot.vision == "behind" and settle == 22:
			game.player.rotation.y += PI
	if settle < shot.wait:
		return false
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(folder.path_join("%s.png" % shot.name))
	print("%s  draws %d  fps %d" % [shot.name, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Engine.get_frames_per_second()])
	if index + 1 >= shots.size():
		quit()
		return true
	_next()
	return false
