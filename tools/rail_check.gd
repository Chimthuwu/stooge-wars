extends SceneTree
# The rideable trains, with the real controller. Neon Shores' Bayside monorail:
#   - the timetable obeys its own physics (continuous, bounded acceleration, stops exactly at its platform,
#     doors only open at rest and closed before it moves, repeats every cycle, stays on the viaduct);
#   - you walk in through an open door, ride with it without sliding, sit, stand, and step out again;
#   - a closed door stops you, the far side's doors stay shut, a death while aboard puts everything right;
#   - the train is freed with its map.
#   godot --headless --path . --script res://tools/rail_check.gd           (Neon Shores, the Bayside line)
#   LINE=kickflip godot --headless --path . --script res://tools/rail_check.gd

# One entry per line: the map, the train node's key, and where its platform is relative to the track.
const LINES := {
	"neon": {"map": 13, "name": "Railway_neon", "side": -1.0, "offset": 5.1},
	"kickflip": {"map": 12, "name": "Railway_kickflip", "side": 1.0, "offset": 3.4},
}
var line: Dictionary
var game: Node
var side := -1.0
var fail := 0
var checks := 0

func check(ok: bool, text: String) -> void:
	checks += 1
	print("CHECK ", "PASS " if ok else "FAIL ", text)
	if not ok:
		fail += 1

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func place(p: Vector3, yaw: float) -> void:
	game.player.global_position = p
	game.player.velocity = Vector3.ZERO
	game.player.rotation.y = yaw
	game.camera.rotation = Vector3.ZERO

func run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	var only := OS.get_environment("LINE")
	for key in LINES:
		if only == "" or only == key:
			print("--- ", key)
			await run_line(key)
	if only == "" or only == "lowline":
		print("--- lowline (the older shuttle, fitted out)")
		await lowline()
	print("RESULT rail_check passed=", checks - fail, " failed=", fail)
	quit(1 if fail or checks == 0 else 0)

func run_line(key: String) -> void:
	line = LINES[key]
	side = line.side
	game.arena_choice = line.map
	game.mp.bot_count = 0
	game._build_arena()
	game._start_match()
	game.game_state = "playing"
	game.health = 100
	await frames(3)
	var train = game.arena_root.find_child(line.name, true, false)
	check(train != null, "%s: the train is built" % key)
	if train == null:
		return
	await timetable(train)
	await structure(train)
	await ride(train)
	await doors_and_death(train)
	game.arena_choice = MapCatalog.BRIDGEWORKS
	game._build_arena()
	await frames(2)
	check(not is_instance_valid(train), "%s: the train is freed when the map changes" % key)

# ------------------------------------------------------------------ the timetable

func timetable(train) -> void:
	var dt := 0.05
	var prev: Dictionary = train.state(0.0)
	var worst_step := 0.0
	var worst_accel := 0.0
	var moved_open := 0
	var moved_with_doors := 0
	var stop_error := 0.0
	var min_x := 1e9
	var max_x := -1e9
	var closed_before := true
	var t := dt
	while t < train.period * 2.0:
		var now: Dictionary = train.state(t)
		worst_step = maxf(worst_step, absf(now.x - prev.x) - absf(prev.v) * dt - 0.5 * train.accel * dt * dt)
		worst_accel = maxf(worst_accel, absf(now.v - prev.v) / dt)
		if absf(now.v) > 0.01 and now.open > 0.0:
			moved_open += 1
		if now.stop >= 0:
			stop_error = maxf(stop_error, absf(now.x - float(train.stops[now.stop].x)))
			if now.u > train.dwell - 2.0 and now.open > 0.0:
				closed_before = false
		min_x = minf(min_x, now.x)
		max_x = maxf(max_x, now.x)
		prev = now
		t += dt
	check(worst_step < 0.2, "position is continuous (worst jump beyond its own speed %.3f m)" % worst_step)
	check(worst_accel <= train.accel * 1.15 + 0.05, "acceleration stays within %.1f m/s² (worst %.2f)" % [train.accel, worst_accel])
	check(moved_open == 0, "the doors are never open while it moves")
	check(closed_before, "the doors have closed at least two seconds before it leaves")
	check(stop_error < 0.001, "it stops exactly at its platform mark (%.4f m)" % stop_error)
	var a: Dictionary = train.state(37.3)
	var b: Dictionary = train.state(37.3 + train.period)
	check(is_equal_approx(a.x, b.x) and is_equal_approx(a.v, b.v) and a.open == b.open, "the timetable repeats every %.1f s" % train.period)
	var reach: float = train.length * 0.5 + 1.8
	var limit: float = float(train.cfg.get("track", [-272.0, 272.0])[1]) + 4.0
	check(min_x - reach > -limit and max_x + reach < limit, "it never leaves its track (%.0f to %.0f, nose to %.0f)" % [min_x, max_x, max_x + reach])
	var top := 0.0
	for seg in train.segments:
		if seg.kind == "leg":
			top = maxf(top, seg.v)
	check(top <= train.vmax + 0.01, "top speed %.1f m/s is within its limit" % top)

func structure(train) -> void:
	check(train.cars == 3 and train.doors.size() == 12, "three carriages with twelve doors (%d)" % train.doors.size())
	check(train.seats.size() >= 40, "%d passenger seats" % train.seats.size())
	check(train.dest_labels.size() >= 8, "destination displays inside and on the noses (%d)" % train.dest_labels.size())
	check(train.boards.size() >= 2, "the platform shows when the next train comes (%d boards)" % train.boards.size())
	check(train.station_info.has("cache") and train.station_info.seats >= 0, "the platform is fitted out")
	var collision := 0
	for child in train.body.get_children():
		if child is CollisionShape3D:
			collision += 1
	var leaves := 0
	for door in train.doors:
		for leaf in door.leaves:
			if is_instance_valid(leaf.shape) and leaf.shape.get_parent() == train.body:
				leaves += 1
	check(leaves == 24 and collision >= 24 + 3 * 4, "every door leaf is solid, and so are the walls, floors and roofs (%d leaves, %d shapes)" % [leaves, collision])

# ------------------------------------------------------------------ riding

func ride(train) -> void:
	var stop_x := float(train.stops[0].x)
	game.mp.match_clock = 30.0                       # at Bayside, doors open
	await frames(4)
	var now: Dictionary = train.state(game.mp.match_clock)
	check(now.stop == 0 and now.open > 0.9, "at the station with the doors open (open %.2f)" % now.open)
	# Walk in through the middle carriage's door on the platform side.
	var door_x := stop_x + 4.8
	var floor_y: float = train.floor_y
	var plat_z: float = train.track_z + side * float(line.offset)
	place(Vector3(door_x, floor_y + 0.05, plat_z), 0.0 if side > 0.0 else PI)     # facing the train
	await frames(12)
	Input.action_press("move_forward")
	await frames(70)
	Input.action_release("move_forward")
	var local: Vector3 = game.player.global_position - train.body.global_position
	check(absf(local.z) < 1.6 and absf(local.x - 4.8) < 1.5 and local.y > -0.2, "you walk in through the open door (%s)" % local)
	check(train.is_aboard(game.player.global_position), "the train knows you are aboard")
	# Stand still in the aisle and let it carry you a whole journey out and back.
	game.player.rotation.y = 0.0
	var start_local: Vector3 = game.player.global_position - train.body.global_position
	var visits: Array = train.segments.filter(func(seg): return seg.kind == "rest" and seg.stop == 0)
	var back_at: float = float(visits[1].t0) + 2.5          # back at the station for the second time, doors opening
	var worst_slide := 0.0
	var moving_frames := 0
	var top_speed := 0.0
	var seated_checked := false
	var sit_error := 0.0
	var announced := false
	var frame := 0
	var guard := 0
	while guard < int(train.period * 60.0) + 600:
		guard += 1
		await physics_frame
		var s: Dictionary = train.state(game.mp.match_clock)
		if not s.rest:
			moving_frames += 1
			top_speed = maxf(top_speed, absf(s.v))
		if train.seated < 0:
			var d: Vector3 = game.player.global_position - train.body.global_position - start_local
			if seated_checked and train.seated < 0 and guard > 0:
				pass
			worst_slide = maxf(worst_slide, Vector2(d.x, d.z).length())
		# Once it is well on its way, sit in the nearest seat the natural way.
		if not seated_checked and not s.rest and absf(s.v) > 12.0 and train.seated < 0:
			seated_checked = true
			var seat_index := _seat_near(train, game.player.global_position)
			var seat: Dictionary = train.seats[seat_index]
			place(train.body.to_global(seat.pos + Vector3(0, 0.0, -signf(seat.pos.z) * 0.6)), 0.0 if seat.pos.z > 0.0 else PI)
			await frames(4)
			check(train.is_aboard(game.player.global_position), "still aboard beside a seat at %.0f m/s" % absf(s.v))
			Input.action_press("use")
			await frames(2)
			Input.action_release("use")
			await frames(2)
			check(train.seated == seat_index or train.seated >= 0, "pressing use sits you down (seat %d)" % train.seated)
			for k in 120:
				await physics_frame
				if train.seated >= 0:
					var want: Vector3 = train.body.to_global(train.seats[train.seated].pos + Vector3(0, 0.2, 0))
					sit_error = maxf(sit_error, game.player.global_position.distance_to(want))
			check(sit_error < 0.03, "a seated passenger stays on the seat at speed (%.3f m)" % sit_error)
			check(game.crouching, "the seated body is lowered")
			Input.action_press("jump")
			await frames(2)
			Input.action_release("jump")
			await frames(3)
			check(train.seated < 0, "jump stands you up")
			check(game.player.collision_mask == 1, "your collision is back after standing")
			check(train.is_aboard(game.player.global_position), "you stand in the aisle, still aboard")
			start_local = game.player.global_position - train.body.global_position
			worst_slide = 0.0
		if game.mp.match_clock > back_at:
			break
	check(moving_frames > 1500, "the train completed a full out-and-back run (%d moving ticks)" % moving_frames)
	check(top_speed > 20.0, "it reached cruising speed (%.1f m/s)" % top_speed)
	check(worst_slide < 0.12, "you do not slide or jitter against the floor over the whole ride (worst %.3f m)" % worst_slide)
	check(seated_checked, "the sitting test ran")
	# Back at Bayside: the doors open again and you walk out onto the platform.
	var s2: Dictionary = train.state(game.mp.match_clock)
	check(s2.stop == 0, "it is back at the station (stop %d)" % s2.stop)
	await frames(100)
	var out: Vector3 = game.player.global_position - train.body.global_position
	place(train.body.to_global(Vector3(4.8, 0.05, -side * 0.9)), 0.0 if side < 0.0 else PI)    # at the door, facing the platform
	await frames(6)
	Input.action_press("move_forward")
	await frames(90)
	Input.action_release("move_forward")
	check((game.player.global_position.z - train.track_z) * side > 2.3 and game.player.global_position.y > floor_y - 0.1, "you step out onto the platform (%s)" % game.player.global_position)
	# Every other station on the line: in through the door from its platform, and out again.
	for i in range(1, train.stops.size()):
		var here := float(train.stops[i].x)
		var rest: Dictionary = train.segments.filter(func(seg): return seg.kind == "rest" and seg.stop == i)[0]
		game.mp.match_clock = rest.t0 + 3.0
		await frames(4)
		place(Vector3(here + 4.8, floor_y + 0.05, train.track_z + side * float(line.offset)), 0.0 if side > 0.0 else PI)
		await frames(12)
		check(game.player.global_position.y > floor_y - 0.2, "%s: there is a platform to stand on" % train.stops[i].name)
		Input.action_press("move_forward")
		await frames(70)
		Input.action_release("move_forward")
		check(train.is_aboard(game.player.global_position), "%s: you board there" % train.stops[i].name)
		game.player.rotation.y += PI
		Input.action_press("move_forward")
		await frames(90)
		Input.action_release("move_forward")
		check((game.player.global_position.z - train.track_z) * side > 2.3 and game.player.global_position.y > floor_y - 0.1, "%s: and you get off there" % train.stops[i].name)

func _seat_near(train, point: Vector3) -> int:
	var best := 0
	var best_d := 1e9
	for i in train.seats.size():
		var d: float = train.body.to_global(train.seats[i].pos).distance_to(point)
		if d < best_d and train.seats[i].pos.z > 0.0:
			best_d = d
			best = i
	return best

# ------------------------------------------------------------------ doors and death

func doors_and_death(train) -> void:
	var stop_x := float(train.stops[0].x)
	# A closed door stops you. Just before it leaves, the doors have been shut for a while.
	var t_next := float(train.period) * 2.0
	var base := 0.0
	for seg in train.segments:
		if seg.kind == "rest" and seg.stop == 0:
			base = seg.t0
			break
	game.mp.match_clock = base + train.period * 2.0 + train.dwell - 1.2
	await frames(10)
	var s: Dictionary = train.state(game.mp.match_clock)
	check(s.stop == 0 and s.open == 0.0, "the doors are shut before departure (open %.2f)" % s.open)
	place(Vector3(stop_x + 4.8, float(train.floor_y) + 0.05, train.track_z + side * 3.0), 0.0 if side > 0.0 else PI)
	await frames(10)
	Input.action_press("move_forward")
	await frames(30)
	Input.action_release("move_forward")
	var local: Vector3 = game.player.global_position - train.body.global_position
	check(local.z * side > 1.7, "a closed door keeps you out (%.2f)" % local.z)
	# The doors on the far side stay shut even while the platform side is open.
	game.mp.match_clock = base + train.period * 3.0 + 10.0
	await frames(4)
	var far_open := false
	for door in train.doors:
		if door.side == -int(side):
			for leaf in door.leaves:
				if leaf.shape.disabled:
					far_open = true
	check(not far_open, "the far side's doors stay shut at the platform")
	var near_open := true
	for door in train.doors:
		if door.side == int(side):
			for leaf in door.leaves:
				if not leaf.shape.disabled:
					near_open = false
	check(near_open, "the platform side's doors are open")
	# Sit, then die aboard: the seat lets go and the body is not left with its collision switched off.
	var seat_index := _seat_near(train, train.body.global_position)
	place(train.body.to_global(train.seats[seat_index].pos + Vector3(0, 0.0, -0.6)), 0.0)
	await frames(4)
	train.sit(seat_index)
	await frames(6)
	check(train.seated == seat_index, "seated again for the death test")
	game.health = 1
	game._player_damage(60)
	await frames(30)
	check(train.seated < 0, "dying lets go of the seat")
	check(game.player.collision_mask == 1, "the player's collision is intact after dying seated")
	# Respawn puts you somewhere safe, and the train goes on without errors.
	for i in 300:
		await physics_frame
	check(is_instance_valid(train.body) and train.seated < 0, "the train carries on after a death aboard")

# ------------------------------------------------------------------ Lowline's shuttle

func lowline() -> void:
	game.arena_choice = MapCatalog.LOWLINE
	game.mp.bot_count = 0
	game._build_arena()
	game._start_match()
	game.game_state = "playing"
	game.health = 100
	await frames(3)
	var metro = game.arena_root.find_child("LowlineMetro", true, false)
	check(metro != null and metro.carriage != null, "lowline: the shuttle is built")
	if metro == null:
		return
	var fit = metro.carriage.get_node_or_null("Fitout")
	check(fit != null and fit.seats.size() == 8, "lowline: the carriage is fitted out with eight seats")
	if fit == null:
		return
	game.mp.match_clock = 5.0                                    # at the first station, doors open
	await frames(6)
	var now: Dictionary = metro.state(game.mp.match_clock)
	check(now.station == 0 and now.open > 0.9, "lowline: doors open at the first station")
	var seat: Dictionary = fit.seats[3]
	place(metro.carriage.to_global(seat.pos + Vector3(0, 0.0, -signf(seat.pos.z) * 0.6)), 0.0 if seat.pos.z > 0.0 else PI)
	await frames(4)
	Input.action_press("use")
	await frames(2)
	Input.action_release("use")
	await frames(3)
	check(fit.seating.seated == 3, "lowline: the use key sits you on the bench (%d)" % fit.seating.seated)
	var worst := 0.0
	var moved := 0.0
	var from_x: float = metro.carriage.global_position.x
	for i in 600:                                                # the clock runs on: doors close, it pulls out
		await physics_frame
		if fit.seating.seated >= 0:
			var off: float = game.player.global_position.distance_to(metro.carriage.to_global(seat.pos + Vector3(0, 0.2, 0)))
			if off > 0.01 and OS.get_environment("RAIL_DEBUG") != "":
				print("  off ", snappedf(off, 0.001), " at frame ", i, " clock ", snappedf(game.mp.match_clock, 0.01), " x ", snappedf(metro.carriage.global_position.x, 0.01))
			worst = maxf(worst, off)
		moved = maxf(moved, absf(metro.carriage.global_position.x - from_x))
	check(moved > 4.0, "lowline: the shuttle pulled out with you aboard (%.1f m)" % moved)
	check(fit.seating.seated == 3 and worst < 0.05, "lowline: you stay on your seat while it runs (%.3f m)" % worst)
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	await frames(3)
	check(fit.seating.seated < 0 and game.player.collision_mask == 1, "lowline: jump stands you up")
