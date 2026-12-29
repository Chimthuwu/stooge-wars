extends SceneTree
# Merged outbreak. Real map, rally, spawning, charge, scoring and cleanup.
var g
var failed := 0
var passed := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(150.0).timeout.connect(func(): quit(1))

func check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok:
		passed += 1
	else:
		failed += 1

func _run() -> void:
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	current_scene = g
	await process_frame
	while g.warming:
		await process_frame
	g.screen.open("swarms")
	g.screen.find_child("HOGPOCALYPSE", true, false).pressed.emit()
	g.screen.find_child("hog_world", true, false).pressed.emit()
	g.screen.find_child("enter_outbreak", true, false).pressed.emit()
	while g.loading_match or not g.zombie.active:
		await physics_frame
	var z = g.zombie
	check(z.active and g.arena_choice == MapCatalog.Z_HOG and z.supper != null, "merged outbreak and meat rails")
	var pool_vehicles: Array = g.arena_info.get("vehicle_spawns", []).filter(func(v): return v.pos.z > 215 and v.pos.z < 221 and v.pos.x > 70 and v.pos.x < 85)
	check(pool_vehicles.size() == 2 and pool_vehicles.any(func(v): return v.kind == "car") and pool_vehicles.any(func(v): return v.kind == "bike"), "Lake Road motor pool has a car and a bike")
	for i in 10: await physics_frame
	check(not z._models.is_empty() and not z._foot_cells.is_empty(), "opening uses the model cache and local navigation cells")
	check(z.supper.slick != null if g.settings.effects > 0 else z.supper.slick == null, "rain reflections follow effects quality")
	var banks = g.arena_root.find_child("FloodedBanks", true, false)
	check(banks != null and banks.get_child_count() > 0, "causeway forest is built")
	var space = g.get_world_3d().direct_space_state
	var facade := PhysicsRayQueryParameters3D.create(Vector3(9, 6, -190), Vector3(9, 6, -200), 1)
	check(not space.intersect_ray(facade).is_empty(), "solid downtown facade beside the rally")
	for ends in [Vector2(-69, -125), Vector2(-307, -454), Vector2(-482, -527)]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(0, 0.3, ends.x), Vector3(0, 0.3, ends.y), 1)
		check(space.intersect_ray(query).is_empty(), "road clear at shin height %s" % ends)
	check(z.phase=="explore" and z.wave==0 and z.county.residents.size()>250,"whole county is populated without waves")
	check(z.actors.size()>0 and z.actors.size()<=60 and z.actors.values().all(func(a): return a.origin=="ambient"),"local residents only")
	check(z.rally==g.arena_info.open_world_spawn and z.rally.distance_to(g.player.global_position)<2,"fixed downtown start")
	check(z.snapshot().zw[0]==3 and z.snapshot().zw[1]==0,"room snapshot carries exploration")
	var chart = z.chart
	var central := Vector3(-44, chart.County.DECK, chart.County.TRACK + 4.5)
	var far_tile = chart._tile(Vector3(-44, 0, -610))
	check(not chart.explored.has(far_tile), "distant refinery road starts uncharted")
	chart._station_survey(central, 2.0)
	chart._station_survey(central - Vector3.UP * chart.County.DECK, 3.0)
	chart._station_survey(central, 1.5)
	check(chart.surveyed.is_empty() and chart.tuning == 1.5, "street below the platform interrupts survey")
	chart._station_survey(Vector3(central.x, central.y, chart.County.TRACK), 4.0)
	check(chart.tuning == 0 and chart.surveyed.is_empty(), "riding the train does not survey a platform")
	g.player.global_position = central + Vector3.UP * 0.12
	g.player.velocity = Vector3.ZERO
	for i in 10: await physics_frame
	check(chart.station == -44 and chart.tuning > 0, "standing on the actual platform starts mapping")
	chart.open = true
	await process_frame
	await process_frame
	chart.open = false
	chart._station_survey(central, 3.0)
	check(chart.surveyed.size() == 1 and chart.explored.has(far_tile) and chart._nearest_stop(-44, true) != -44, "Central reveals its strip and advances the guide")
	check(not chart.explored.has(chart._tile(Vector3(390, 0, -610))), "Eastgate stays uncharted")
	for x in chart.County.STOPS:
		chart._station_survey(Vector3(x, central.y, central.z), 3.0)
	var covered := true
	for x in ceili(chart.wide * chart.step / chart.TILE):
		for y in ceili(chart.tall * chart.step / chart.TILE):
			covered = covered and chart.explored.has(Vector2i(x, y))
	check(covered and chart.surveyed.size() == 5 and chart._nearest_stop(0, true) == 0, "all five stops complete the county without duplicate credit")
	z.county.wait = 999.0
	z.county.guard_wait = 999.0
	for a in z.actors.values(): a.queue_free()
	z.actors.clear()
	var home := Vector3(0, 0.15, -348)
	g.player.global_position = home
	g.player.velocity = Vector3.ZERO
	g.player.rotation.y = 0
	var hog = z.create(9000, home + Vector3.FORWARD * 9, "hog_feral","ambient")
	hog.rotation.y = PI
	hog.state = "CHASE"
	for i in 24: await physics_frame
	check(hog.charge.stage == hog.HogCharge.BRACE and z.charger == hog, "feral warns before charging")
	var row: Array = z.snapshot().za[0]
	check(row.size() == 13 and row[10] == "hog_feral" and row[11] == hog.HogCharge.BRACE and row[12] == g.mp.me(), "herd snapshot includes target and pose")
	var chunk := {"offset": 0, "total": 2, "clock": 2.0, "za": [row]}
	check(not z._assembled(chunk), "partial frame never retires unseen actors")
	chunk.offset = 1
	check(z._assembled(chunk) and chunk.za.size() == 2, "complete frame is assembled in order")
	var hp: int = g.health
	g.player.position.x += 3.5
	for i in 92: await physics_frame
	check(hog.charge.stage == hog.HogCharge.STUN and g.health == hp , "sidestep and missed rush during exploration")
	var before: float = hog.health
	hog.civilian_hurt(10.0, home)
	check(is_equal_approx(hog.health, before - 15.0), "bonus damage during recovery")
	hog.credit = g.mp.me()
	hog.blasted(100, home)
	hog.blasted(100, home)
	check(z.wave_killed == 0 and z.kills.get(g.mp.me(), 0) == 1, "one credited kill without a wave counter")
	var supper = z.supper
	z.stop()
	await process_frame
	await process_frame
	check(z._models.is_empty() and z._foot_cells.is_empty(), "stop releases models and navigation cells")
	check(not is_instance_valid(supper) and z.charger == null and z.charge_wait == 0, "stop clears herd, lamps and bell")
	g.queue_free()
	await process_frame
	await process_frame
	print("RESULT hogpocalypse_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
