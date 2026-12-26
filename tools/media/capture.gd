extends SceneTree
# Promotional stills and clip frames, taken from real matches.
#   godot --path <copy of the project> --screen 1 --resolution 1920x1080 --fixed-fps 30 \
#         --audio-driver Dummy --script res://tools/media/capture.gd -- <jobs.json> <folder>
# Run it from a copy of the project (tools/media/README.md): it drives the player and never saves the mouse.
#
# jobs.json is a list. Each job:
#   name      file prefix
#   map       MapCatalog index
#   kind      "arena" (default) | "zombie" | "invasion" | "race"
#   bots      computer fighters (arena)
#   view      "fixed"  camera from/at, gliding to from2/at2 over the clip
#             "chase"  follows a fighter or racer from behind
#             "fps"    the player's own eyes, steered by the script
#             "street" looks down one of the longest open runs of the walking graph ("pick": 0, 1, 2...)
#             "gun"    the player's eyes, still, holding "weapon" (a game.WEAPON_NAMES index) and firing
#   frames    how many to keep (1 = a still)
#   settle    frames to let the match run first
#   hud, gun  keep the interface / the weapon in view
#   track     race track number; zombie: map id string
#   time, weather   the room settings (0 leaves them)
# A job whose first picture already exists is skipped, so a stopped run can simply be started again.

var game: Node
var jobs: Array = []
var folder := ""
var index := -1
var loaded := ""          # the map and mode that are already built
var job := {}
var clock := 0
var kept := 0
var started := false
var cam: Camera3D
var subject: Node3D
var chase_at := Vector3.ZERO
var aim_at := Vector3.ZERO
var lost := 0            # frames with nobody in sight

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	jobs = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	folder = args[1]
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)

static func v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _release() -> void:
	for action in ["fire", "alt_fire", "move_forward", "move_left", "move_right", "jump"]:
		Input.action_release(action)

func _next() -> bool:
	_release()
	index += 1
	while index < jobs.size() and (FileAccess.file_exists("%s/%s.jpg" % [folder, jobs[index].name])
			or FileAccess.file_exists("%s/%s_%04d.jpg" % [folder, jobs[index].name, int(jobs[index].get("frames", 1)) - 1])):
		index += 1
	if index >= jobs.size():
		quit()
		return true
	job = jobs[index]
	clock = 0
	kept = 0
	started = false
	subject = null
	print("JOB ", job.name)
	return false

func _start() -> void:
	started = true
	var mp = game.mp
	game.invasion.stop()
	game.zombie.stop()
	game.race.stop()
	mp.zombie = false
	mp.vehicles_on = job.get("vehicles", false)
	mp.bot_count = int(job.get("bots", 0))
	mp.env_time = int(job.get("time", 0))
	mp.env_weather = int(job.get("weather", 0))
	game.game_state = "title"
	game.screen.page = ""
	game.arena_choice = int(job.map)
	var key := "%d %s %d %d" % [int(job.map), job.get("kind", "arena"), int(job.get("time", 0)), int(job.get("weather", 0))]
	if key != loaded:
		game.built_choice = -1
		loaded = key
	match job.get("kind", "arena"):
		"zombie":
			mp.bot_count = 0
			mp.zombie = true
			mp.zombie_id = job.track
		"invasion":
			mp.bot_count = 0
			game.invasion.armed = true
			game.invasion.selection = int(job.map)
		"race":
			game.race.armed = true
			game.race.config.track = int(job.track)
			game.race.config.bots = int(job.get("bots", 5))
			game.race.config.laps = 2
			game.race.config.combat = true
	game._start_match()

func _others() -> Array:
	var found := []
	for body in game.find_children("*", "CharacterBody3D", true, false):
		if body != game.player and body.is_visible_in_tree():
			found.append(body)
	return found

func _nearest(from: Vector3) -> Node3D:
	var best: Node3D = null
	var reach := 1.0e9
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for body in _others():
		var d: float = from.distance_to(body.global_position)
		# Something in plain sight beats something nearer behind a wall.
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, body.global_position + Vector3.UP, 1))
		if not hit.is_empty():
			d += 1000.0
		if d < reach:
			reach = d
			best = body
	return best

func _busiest() -> Node3D:
	# The fighter with the most company close by: that is where the fight is.
	var all := _others()
	var best: Node3D = null
	var score := -1.0
	for a in all:
		var s := 0.0
		for b in all:
			if a != b:
				s += maxf(0.0, 30.0 - a.global_position.distance_to(b.global_position))
		if s > score:
			score = s
			best = a
	return best

func _interface(shown: bool) -> void:
	for layer in game.find_children("*", "CanvasLayer", true, false):
		if not shown:
			layer.visible = false
	if is_instance_valid(game.screen):
		game.screen.visible = false

func _clear(a: Vector3, b: Vector3) -> bool:
	return game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

# Stands the player a few metres from the thick of the fight, in plain sight of it.
func _join_fight() -> void:
	var target := _busiest()
	if target == null:
		return
	var head: Vector3 = target.global_position + Vector3.UP * 1.3
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for reach in [8.0, 6.0, 11.0, 15.0]:
		for k in 16:
			var spot: Vector3 = target.global_position + Vector3(reach, 0, 0).rotated(Vector3.UP, k * TAU / 16.0)
			var floor_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 3.0, 1))
			if floor_hit.is_empty() or not _clear(floor_hit.position + Vector3.UP * 1.6, head):
				continue
			game.player.global_position = floor_hit.position + Vector3.UP * 0.1
			game.player.velocity = Vector3.ZERO
			subject = target
			aim_at = head
			return

func _street(pick: int) -> Array:
	var nodes: Dictionary = game.arena_info.get("nav_nodes", {})
	var runs := []
	for e in game.arena_info.get("nav_edges", []):
		if nodes.has(e[0]) and nodes.has(e[1]):
			var a: Vector3 = nodes[e[0]]
			var b: Vector3 = nodes[e[1]]
			if absf(a.y - b.y) < 1.0 and _clear(a + Vector3.UP * 1.7, b + Vector3.UP * 1.7):
				runs.append([a.distance_to(b), a, b])
	runs.sort_custom(func(x, y): return x[0] > y[0])
	var chosen := []
	for r in runs:
		if not chosen.any(func(q): return q[1].distance_to(r[1]) < 40.0):
			chosen.append(r)
	if chosen.is_empty():
		return [Vector3(30, 20, 30), Vector3.ZERO]
	var run: Array = chosen[pick % chosen.size()]
	return [run[1] + Vector3.UP * 2.4, run[2] + Vector3.UP * 1.2]

func _steer_player(delta: float) -> void:
	var eye: Vector3 = game.camera.global_position
	if subject == null or not is_instance_valid(subject) or not subject.is_visible_in_tree() or clock % 45 == 0:
		subject = _nearest(eye)
	var sighted: bool = subject != null and eye.distance_to(subject.global_position) < 30.0 and _clear(eye, subject.global_position + Vector3.UP)
	lost = 0 if sighted else lost + 1
	if lost > 20:
		lost = 0
		_join_fight()
		return
	if subject == null:
		Input.action_press("move_forward")
		return
	var want: Vector3 = subject.global_position + Vector3.UP * 1.0
	aim_at = want if aim_at == Vector3.ZERO else aim_at.lerp(want, minf(1.0, delta * 9.0))
	var to := aim_at - eye
	game.player.rotation.y = atan2(-to.x, -to.z)
	game.camera.rotation.x = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 1.2)
	var far := to.length()
	if far > 9.0 and _clear(eye, want): Input.action_press("move_forward")
	else: Input.action_release("move_forward")
	var side := "move_left" if (clock / 40) % 2 == 0 else "move_right"
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_press(side)
	if far < 60.0 and clock % 18 < 11: Input.action_press("fire")
	else: Input.action_release("fire")

func _process(delta: float) -> bool:
	if game.warming:
		return false
	if index < 0:
		return _next()
	if not started:
		_start()
		return false
	if game.loading_match or game.game_state != "playing":
		clock += 1
		if clock > 1800:
			print("GAVE UP ", job.name, " state=", game.game_state)
			return _next()
		# A death or a match end leaves the playing state; put it back.
		if game.game_state != "playing" and not game.loading_match and clock > 120:
			game.game_state = "playing"
		return false
	clock += 1
	game.health = 100
	if job.get("kind", "") == "zombie":
		game.zombie.lives_total = 999
	var view: String = job.get("view", "fixed")
	var settle := int(job.get("settle", 90))
	var frames := int(job.get("frames", 1))
	var progress := clampf(float(clock - settle) / maxf(1.0, frames - 1), 0.0, 1.0)

	if view == "gun":
		if clock == maxi(3, settle - 30):
			var run := _street(int(job.get("pick", 0)))
			var floor_hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(run[0], run[0] + Vector3.DOWN * 8.0, 1))
			game.player.global_position = floor_hit.get("position", run[0]) + Vector3.UP * 0.1
			var to: Vector3 = run[1] - run[0]
			game.player.rotation.y = atan2(-to.x, -to.z)
			game.camera.rotation.x = 0.0
			var kind := int(job.weapon)
			game.ammo[kind] = -1     # unlimited, as in an arena; only the rifle starts that way
			game.owned[kind] = true
			game.target_weapon = kind
			game.selected_weapon = kind
			game._switch_weapon_model(kind)
		game.player.velocity = Vector3.ZERO
		if clock >= settle - 6: Input.action_press("fire")
	elif view == "fps":
		if clock == maxi(1, settle - 25):
			_join_fight()
		_steer_player(delta)
	else:
		if cam == null or not is_instance_valid(cam):
			cam = Camera3D.new()
			game.add_child(cam)
		cam.far = game.camera.far
		cam.fov = job.get("fov", 75.0)
		cam.current = true
		cam.cull_mask = game.camera.cull_mask & ~game.VIEWMODEL_LAYER
		game.viewmodel_container.visible = false
		var from: Vector3
		var at: Vector3
		if view == "chase":
			if subject == null or not is_instance_valid(subject) or not subject.is_visible_in_tree():
				subject = _busiest()
				chase_at = Vector3.ZERO
			if subject != null:
				var head: Vector3 = subject.global_position + Vector3.UP * 1.4
				var back: Vector3 = subject.global_transform.basis.z.normalized()
				var want: Vector3 = head + back * job.get("back", 4.5) + Vector3.UP * job.get("up", 1.2)
				var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(head, want, 1))
				if not hit.is_empty():
					want = hit.position.lerp(head, 0.12)
				chase_at = want if chase_at == Vector3.ZERO else chase_at.lerp(want, minf(1.0, delta * 6.0))
				cam.global_position = chase_at
				cam.look_at(head - back * 3.0, Vector3.UP)
		else:
			if view == "street" and not job.has("from") and clock > 2:
				var run := _street(int(job.get("pick", 0)))
				job["from"] = [run[0].x, run[0].y, run[0].z]
				job["at"] = [run[1].x, run[1].y, run[1].z]
			if not job.has("from"):
				return false
			var ease_t := progress * progress * (3.0 - 2.0 * progress)
			from = v(job.from).lerp(v(job.get("from2", job.from)), ease_t)
			at = v(job["at"]).lerp(v(job.get("at2", job["at"])), ease_t)
			cam.global_position = from
			cam.look_at(at, Vector3.UP)
			if job.get("kind", "arena") != "race":
				game.player.global_position = from - Vector3.UP * 1.6
				game.player.velocity = Vector3.ZERO
	if job.get("kind", "") == "race":
		Input.action_press("move_forward")
	_interface(job.get("hud", false))

	if clock >= settle:
		var image: Image = root.get_viewport().get_texture().get_image()
		var file := "%s/%s.jpg" % [folder, job.name] if frames == 1 else "%s/%s_%04d.jpg" % [folder, job.name, kept]
		image.save_jpg(file, 0.93)
		kept += 1
		if kept >= frames:
			print("SHOT ", job.name, " ", kept)
			if cam != null and is_instance_valid(cam):
				cam.current = false
			game.camera.current = true
			return _next()
	return false
