extends SceneTree
# Stooge City after the outbreak: one city in two states. Started from the menu, walked, left, and the
# living city built again after it with nothing of the ruin left on it.
var g
var failed := 0
var passed := 0
func _initialize() -> void:
	_run.call_deferred()
	create_timer(100.0).timeout.connect(func():
		print("RESULT ruin_check TIMED OUT passed=%d failed=%d" % [passed, failed + 1])
		quit(1))
func check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok: passed += 1
	else: failed += 1
func _run() -> void:
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	current_scene = g
	await process_frame
	while g.warming: await process_frame
	g.screen.open("swarms")
	g.screen.find_child("HOGPOCALYPSE", true, false).pressed.emit()
	g.screen.find_child("hog_city", true, false).pressed.emit()
	g.screen.find_child("enter_outbreak", true, false).pressed.emit()
	while g.loading_match or not g.zombie.active: await physics_frame
	var z = g.zombie
	var city = g.arena_root.get_node("Metro")
	var info: Dictionary = g.arena_info
	check(g.arena_choice == MapCatalog.METRO and city.ruined and g.arena_built(), "the menu opens the fallen city")
	check(not info.has("civil_traffic") and get_nodes_in_group("civilians").all(func(c): return c.people.all(func(p): return p.role == "commute")), "no traffic and nobody on the streets")
	check(z.phase == "explore" and z.county.residents.size() > 900, "the dead are all over it: %d" % z.county.residents.size())
	check(z.county.residents.values().all(func(r): return r.home.distance_to(z.rally) > 45.0), "none start at the camp")
	check(z.rally.distance_to(g.player.global_position) < 4.0, "you start at the camp")
	var plan = load("res://metro/plan.gd")
	var home = z.parts[z._near_node(z.rally)]
	var reach := {}
	for id: String in z.nav.nodes:
		if id.begins_with("ruin") and z.parts[id] == home: reach[plan.district(z.nav.nodes[id])] = true
	check(["UNION SQUARE", "GREAT PARK", "MERIDIAN", "CITY HALL", "FINANCE DISTRICT", "MUSEUM ROW", "FLAMINGO"].all(func(n): return reach.has(n)), "they can walk to you from every part of downtown")
	for quarter: String in plan.RUINS:
		var ours: Array = z.nav.nodes.keys().filter(func(id): return id.begins_with(quarter))
		var joined: int = ours.filter(func(id): return z.parts[id] == home).size()
		check(ours.size() > 200 and joined > ours.size() * 0.9, "%s is joined to the rest: %d of %d places" % [quarter, joined, ours.size()])
	check(z.nav.nodes.keys().any(func(id): return id.begins_with("streets") and z.parts[id] == home), "and in from the streets beyond")
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	var stuck: Array = []
	var zones: Array = load("res://metro/ruin.gd").ZONES.values()
	for p in info.pickups:
		if not zones.any(func(r): return r.area.has_point(Vector2(p.pos.x, p.pos.z))) or p.pos.y < 0.0 or p.pos.y > 2.0: continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.transform.origin = p.pos + Vector3.UP * 0.3
		q.collision_mask = 1
		if not space.intersect_shape(q, 1).is_empty(): stuck.append([p.kind, p.pos])
	check(stuck.is_empty(), "every gun and medkit in the ruins can be reached %s" % [stuck.slice(0, 4)])
	check(info.pickups.filter(func(p): return p.pos.distance_to(z.rally) < 26.0 and p.kind in ["shotgun", "nailer", "sniper", "saw", "launcher"]).size() >= 3, "guns laid out at the camp")
	var blocked: Array = []
	for at: Vector3 in plan.STARTS:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.transform.origin = at + Vector3.UP * 0.9
		q.collision_mask = 1
		if not space.intersect_shape(q, 1).is_empty(): blocked.append(at)
	check(blocked.is_empty(), "nothing fell on a place you can start %s" % [blocked])
	# A sleeper woken in the next street finds its way to you.
	z.county.wait = 999.0
	for a in z.actors.values(): a.queue_free()
	z.actors.clear()
	var from: Array = []
	for id: String in z.nav.nodes:
		var off: float = z.nav.nodes[id].distance_to(g.player.global_position)
		if id.begins_with("ruin") and z.parts[id] == home and off > 24.0 and off < 34.0: from.append(z.nav.nodes[id])
	var pack: Array = []
	for i in 6:
		var a = z.create(77000 + i, from[i * from.size() / 6] + Vector3.UP * 0.1, "runner", "ambient")
		a.hear(g.player.global_position, 90.0, true)
		pack.append(a)
	var came := {}
	# PART=1 stops after the chase and PART=2 leaves it out, so that two runs side by side take half as long.
	var part := OS.get_environment("PART")
	for i in (0 if part == "2" else 1500):      # each has its own idea of the short way (_build_stars), and some come the long way round
		g.health = 100
		await physics_frame
		for a in pack: if a.position.distance_to(g.player.global_position) < 6.0: came[a] = true
		if came.size() > 3: break
	if part != "2": check(came.size() > 3, "runners from all round find their way in to you: %d of 6" % came.size())
	if part == "1":
		print("RESULT ruin_check passed=%d failed=%d" % [passed, failed])
		quit(1 if failed else 0)
		return
	var moved := {}
	for t in city.trains: moved[t] = t.body.global_position
	g.mp.match_clock += 31.0      # they stand up to 24 s at a platform
	for i in 20: await physics_frame
	check(city.trains.size() == 10 and city.trains.all(func(t): return t.body.global_position.distance_to(moved[t]) > 5.0), "the trains still run, all ten")
	var rails = load("res://metro/lines.gd")
	var stations: int = rails.BAY.size()
	for line in rails.LINES: stations += line.stops.size()
	check(z.chart.stops.size() == stations, "every station is on the map: %d" % stations)
	var rotten: Material = city.gone_off.values().filter(func(m): return m is ShaderMaterial and m.get_shader_parameter("rot") == 1.0)[0]
	check(rotten != null, "the walls have gone off")
	# The living city, straight after.
	z.stop()
	g.mp.zombie = false
	check(not g.arena_built(), "the ruin does not pass for the living city")
	g._build_arena()
	for i in 5: await physics_frame
	city = g.arena_root.get_node("Metro")
	check(not city.ruined and g.arena_built() and g.arena_info.has("civil_traffic") and not city.tiles.any(func(t): return t.id.begins_with("ruin")), "the living city comes back whole")
	check(city.mats.all(func(m): return not (m is ShaderMaterial) or m.get_shader_parameter("rot") != 1.0 or m.shader.resource_path != "res://vault/city_wall.gdshader"), "and none of its walls are rotten")
	print("RESULT ruin_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
