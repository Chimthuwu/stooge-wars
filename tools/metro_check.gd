extends SceneTree
# The big city holds together: every train stops at a platform with its doors open and carries you on, every
# way up to one can be walked, the lanes are clear, and wherever you may start there is ground and room.
#   godot --headless --path . --script res://tools/metro_check.gd
const Lines := preload("res://metro/lines.gd")
const Plan := preload("res://metro/plan.gd")
var g
var passed := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(110.0).timeout.connect(func():
		print("RESULT metro_check TIMED OUT passed=%d failed=%d" % [passed, failed])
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
	var catalog = load("res://map_catalog.gd")
	g._choose_arena(catalog.METRO)
	var t0 := Time.get_ticks_msec()
	await g._start_match()
	for f in 200:
		await physics_frame
		if g.game_state == "playing" and not g.loading_match: break
	check(Time.get_ticks_msec() - t0 < 25000, "the city is up in good time", "%d ms" % (Time.get_ticks_msec() - t0))
	check(g.game_state == "playing" and g.arena_info.has("civil_traffic"), "you walk out into it", g.game_state)
	check(g.mp.bots.is_empty(), "no bots are out hunting", str(g.mp.bots))
	# The rain, the weather and the sun all run on the match clock. It once stood still here, and so did the rain.
	var air = g.arena_root.find_child("DistrictWeather", true, false)
	g.mp.env_weather = load("res://weather/forecast.gd").FIXED.find("rain")
	for f in 400:
		if air.ready_to_rain and air.rain_drops.visible: break
		await physics_frame
	var fell: float = air.rain_drops.material_override.get_shader_parameter("clock")
	var hour_was: float = air.look.hour
	for f in 60: await process_frame
	check(air.rain_drops.visible and air.rain_drops.material_override.get_shader_parameter("clock") > fell and air.look.hour != hour_was, "the rain falls and the day goes by", "clock %s then %s" % [fell, air.rain_drops.material_override.get_shader_parameter("clock")])
	g.mp.env_weather = 0
	var cap: int = g.mp.time_cap
	g.mp.time_cap = 1
	g.mp.match_clock = 61.0
	for f in 5: await process_frame
	check(g.game_state == "playing" and not g.mp.match_over, "and no time limit ends the walk")
	g.mp.time_cap = cap
	var city = g.arena_root.get_node("Metro")
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var bad: Array = []
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 1
	q.exclude = [g.player.get_rid()]      # you start on one of them
	for at: Vector3 in Plan.STARTS:
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 3.0, 1, [g.player.get_rid()]))
		q.transform.origin = at + Vector3.UP * 1.3
		if down.is_empty() or absf(down.position.y) > 0.6 or not space.intersect_shape(q, 1).is_empty(): bad.append([at, space.intersect_shape(q, 2).map(func(h): return str(h.collider.get_path()).right(70) + " " + h.collider.get_class())])
	check(bad.is_empty(), "every place you may start has ground and room", str(bad))
	# Whichever way it is walked, there is a floor underfoot and nothing in the way.
	bad = []
	for way: Array in Lines.ways():
		for i in way[1].size() - 1:
			var a: Vector3 = way[1][i]
			var b: Vector3 = way[1][i + 1]
			var steps := maxi(2, int(a.distance_to(b)))
			var trouble := ""
			for j in steps + 1:
				var p := a.lerp(b, float(j) / steps)
				var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p - Vector3.UP * 1.5, 1))
				if down.is_empty():
					trouble = "no floor at %s" % p.round()
					break
				q.transform.origin = down.position + Vector3.UP * 1.25
				var into := space.intersect_shape(q, 4).filter(func(h): return not str(h.collider.name).begins_with("Civil"))
				if not into.is_empty():
					trouble = "%s at %s" % [into[0].collider.name, p.snapped(Vector3.ONE * 0.1)]
					break
			if trouble != "":
				bad.append("%s: %s" % [way[0], trouble])
				break
	check(bad.is_empty(), "%d ways up and across are clear to walk" % Lines.ways().size(), "%d: " % bad.size() + " | ".join(bad))
	# The lanes.
	bad = []
	var car := BoxShape3D.new()
	car.size = Vector3(1.9, 1.2, 1.9)
	q.shape = car
	var looked := 0
	for route: PackedVector3Array in g.arena_info.civil_traffic.routes:
		for i in range(0, route.size(), 5):
			looked += 1
			q.transform.origin = route[i] + Vector3.UP * 1.1
			var into := space.intersect_shape(q, 6).filter(func(h): return not (str(h.collider.name).begins_with("Civil") or h.collider is CharacterBody3D or h.collider is RigidBody3D or h.collider.get_parent().name == "Vehicles"))
			if not into.is_empty(): bad.append("%s %s@%s" % [route[i].round(), into[0].collider.name, into[0].collider.global_position.round()])
	check(bad.is_empty(), "nothing stands in the lanes (%d places)" % looked, "%d: %s" % [bad.size(), str(bad.slice(0, 40))])
	# The trains.
	check(city.trains.size() == 10, "ten lines run", str(city.trains.size()))
	# PART=0, 1 or 2 rides a third of the lines, so that three runs side by side do them all in a minute.
	var part := OS.get_environment("PART")
	for train in city.trains:
		if part != "" and city.trains.find(train) % 3 != int(part): continue
		var good := 0
		var why := ""
		for i in train.stops.size():
			var side: float = train.stops[i].side
			for seg in train.segments:
				if seg.kind == "rest" and seg.stop == i:
					train.clock_override = seg.t0 + 5.0
					break
			for f in 2: await physics_frame
			var to: Vector3 = train.body.to_global(Vector3(_door(train, side), 1.0, 0.0))
			var from: Vector3 = train.body.to_global(Vector3(_door(train, side), 1.0, side * 3.4))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
			var floor_ := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6, 1))
			if hit.is_empty() and not floor_.is_empty(): good += 1
			else: why += "%s %s floor=%s; " % [train.stops[i].name, hit.get("collider", "clear"), not floor_.is_empty()]
		check(good == train.stops.size(), "%s: doors open on to all %d platforms" % [train.name, train.stops.size()], why)
		var leg: Dictionary = train.segments.filter(func(s): return s.kind == "leg" and s.d > 100.0)[0]
		for s in train.segments:      # the longest run, so the slopes are ridden too
			if s.kind == "leg" and s.d > leg.d: leg = s
		train.clock_override = leg.t0 - 0.5
		for f in 2: await physics_frame
		g.player.global_position = train.body.to_global(Vector3(1.0, 0.12, 0.0))
		g.player.velocity = Vector3.ZERO
		var began: Vector3 = g.player.global_position
		var lost := ""
		for f in 400:
			train.clock_override += 1.0 / 14.0
			await physics_frame
			if train.clock_override > leg.t0 + 0.5 and not train.is_aboard(g.player.global_position):
				lost = "fell off at %s, train %s" % [g.player.global_position.round(), train.body.global_position.round()]
				break
		check(lost == "" and g.player.global_position.distance_to(began) > 60.0, "%s: carries you along its longest run" % train.name, lost + " moved %.0f" % g.player.global_position.distance_to(began))
		train.clock_override = -1.0
	print("RESULT metro_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func _door(train, side: float) -> float:
	for door in train.doors:
		if int(door.side) == int(side): return door.x
	return 4.8
