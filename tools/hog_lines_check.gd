extends SceneTree
# The county's railways meet: every train opens on to its platform and carries you, whichever way its line
# lies, and every platform can be walked to from every other and from the street, by the paths drawn for it.
#   godot --headless --path . --script res://tools/hog_lines_check.gd
const Lines := preload("res://vault/hog_lines.gd")
var g
var passed := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(110.0).timeout.connect(func():
		print("RESULT hog_lines_check TIMED OUT passed=%d failed=%d" % [passed, failed])
		quit(1))

func check(ok: bool, what: String, more := "") -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what, "" if ok else "   " + more)
	if ok: passed += 1
	else: failed += 1

func _run() -> void:
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	current_scene = g
	await process_frame
	while g.warming: await process_frame
	g.screen._open_outbreak("hogpocalypse")
	g.screen.find_child("enter_outbreak", true, false).pressed.emit()
	while g.loading_match or not g.zombie.active: await physics_frame
	g.zombie.county.wait = 9999.0
	for a in g.zombie.actors.values(): a.queue_free()
	g.zombie.actors.clear()
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var trains := {}
	for node in g.arena_root.find_children("Railway_*", "", true, false): trains[str(node.name).trim_prefix("Railway_")] = node
	check(trains.size() == 5, "five lines run", str(trains.keys()))
	for line: Dictionary in Lines.LINES:
		var train = trains[line.id]
		var good := 0
		var why := ""
		for i in train.stops.size():
			for seg in train.segments:
				if seg.kind == "rest" and seg.stop == i:
					train.clock_override = seg.t0 + 5.0
					break
			for f in 3: await physics_frame
			var u: float = train.stops[i].x
			var from: Vector3 = Lines.world(line, u + 4.8, line.y + 1.0, 4.0)
			var to: Vector3 = Lines.world(line, u + 4.8, line.y + 1.0, 0.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
			if hit.is_empty() and train.inside(to): good += 1
			else: why += "%s %s inside=%s; " % [train.stops[i].name, hit.get("collider", "clear"), train.inside(to)]
		check(good == train.stops.size(), "%s: doors open on every platform" % line.name, why)
		# Ride it: aboard as it leaves, still in the same place in the car half a line later.
		var leg: Dictionary = train.segments.filter(func(q): return q.kind == "leg" and q.stop >= 0 and q.d > 100.0)[0]
		train.clock_override = leg.t0 - 1.0
		await physics_frame
		await physics_frame
		g.player.global_position = train.body.to_global(Vector3(1.0, 0.12, 0.0))
		g.player.velocity = Vector3.ZERO
		var began: Vector3 = g.player.global_position
		for f in 180:
			train.clock_override += 1.0 / 30.0
			await physics_frame
		var moved: float = g.player.global_position.distance_to(began)
		check(moved > 25.0 and train.is_aboard(g.player.global_position), "%s: carries you" % line.name, "moved %.1f" % moved)
		train.clock_override = -1.0
	# Every drawn path up, down and between: a fighter's body slid along it, on its feet.
	var nav: Dictionary = g.arena_info.nav_nodes
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	var bad := []
	var next := {}
	for e in g.arena_info.nav_edges:
		for pair in [[e[0], e[1]], [e[1], e[0]]]:
			if not next.has(pair[0]): next[pair[0]] = []
			next[pair[0]].append(pair[1])
		if (str(e[0]) + str(e[1])).contains("lake_pool"): continue
		if not (str(e[0]) + str(e[1])).contains("way_") and not Lines.LINES.any(func(l): return str(e[0]).begins_with(l.id + "_") or str(e[1]).begins_with(l.id + "_")): continue
		var a: Vector3 = nav[e[0]]
		var b: Vector3 = nav[e[1]]
		var steps := maxi(2, int(a.distance_to(b) / 1.0))
		for i in steps + 1:
			var p := a.lerp(b, float(i) / steps)
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.3, p - Vector3.UP * 1.6, 1))
			if down.is_empty():
				bad.append("%s>%s no floor %s" % [e[0], e[1], p.round()])
				break
			q.transform.origin = down.position + Vector3.UP * 1.25
			var into := space.intersect_shape(q, 4).filter(func(h): return not str(h.collider.name).begins_with("Civil"))      # traffic moves on
			if not into.is_empty():
				bad.append("%s>%s %s at %s" % [e[0], e[1], into[0].collider.name, p.round()])
				break
	check(bad.is_empty(), "every way in, stair and interchange is clear to walk", "%d: " % bad.size() + " | ".join(bad.slice(0, 30)))
	var seen := {"stop_-44board": true}
	var queue := ["stop_-44board"]
	while not queue.is_empty():
		for n in next.get(queue.pop_back(), []):
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	var cut := []
	for line: Dictionary in Lines.LINES:
		for stop: Array in line.stops:
			if not seen.has("%s_%d" % [line.id, stop[0]]): cut.append(stop[1])
	check(cut.is_empty(), "every station can be walked to from Central", str(cut))
	print("RESULT hog_lines_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
