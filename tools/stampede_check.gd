extends SceneTree
# Real Bayou road, real director. Hold the rest of the wave back while one
# animal winds up, misses and recovers, then let the next charge connect.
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
	g.screen._start_invasion(MapCatalog.BAYOU)
	while not g.invasion.active or g.loading_match:
		await physics_frame
	var inv = g.invasion
	var live = g.arena_root.find_child("Live", true, false)
	var home := Vector3(-70, 0.2, 40)
	g.player.global_position = home
	g.player.velocity = Vector3.ZERO
	g.player.rotation.y = -PI / 2
	g.camera.rotation.x = -0.10
	for i in 12:
		await physics_frame
	check(live.hunt.visible and g.camera.environment == live.hunt_air and not live.pickup_tags.is_empty(), "hunt changes spawn, air and pickup labels")
	# Exercise a relayout even if the opening one finished before the hunt.
	var old_pickup = g.pickup_nodes[0]
	g._place_pickups()
	for i in 3: await physics_frame
	check(not is_instance_valid(old_pickup) and live.pickup_tags.keys().all(func(t): return is_instance_valid(t)), "replacement labels are tracked")
	var rally_gun = inv.armoury.nodes[0]
	var nameplate = rally_gun.find_children("*", "Label3D", false, false)[0]
	check(nameplate.pixel_size < 0.004 and nameplate.position.y < 0.6, "rally labels leave the silhouettes clear")
	var original = live.previous_air
	var tag = live.pickup_tags.keys()[0]
	var saved: Array = live.pickup_tags[tag]
	g.mp.env_weather = live.Forecast.SHADOW
	await process_frame
	await process_frame
	check(g.camera.environment == original, "host shadow fog overrides hunt air")
	g.mp.env_weather = 0
	inv.wave = 2
	inv._start_wave()
	inv.spawn_left = 999
	check(inv.stampede() and inv.wave_mix.has("hog_tusker") and inv.wave_mix.size() == inv.to_spawn, "third wave has a tusker and respects budget")
	check(not inv.HogFolk.stampede(1) and not inv.HogFolk.stampede(2), "normal opening waves")
	var at := home + Vector3.RIGHT * 9
	var a = inv._add(inv.kind_of("hog_tusker"), at, 1, 1, 0)
	for i in 30:
		await physics_frame
	check(a.charge.stage == a.HogCharge.BRACE and inv.charger == a, "audible windup before movement")
	check(live.hunt.toll_wave == 3 and live.alarm > 0 and live.hunt.bell != null, "supper bell and alarm")
	var packet: Dictionary = inv._bundle()
	check(packet.l[0].size() == 6 and packet.l[0][4] & a.HogCharge.BRACE != 0, "charge tell in host snapshot")
	var replica = inv._add(inv.kind_of("hog_feral"), at + Vector3.BACK * 2, 1, 1, 0)
	replica.net_flags = packet.l[0][4]
	replica.net_pos = replica.position
	replica.net_step(0.05)
	check(replica.charge.stage == a.HogCharge.BRACE, "client plays windup")
	replica.queue_free()
	inv.charger = a
	var hp: int = g.health
	g.player.position.z += 3.0
	for i in 90:
		await physics_frame
	check(g.health == hp and a.position.x < home.x, "sidestep evades a committed lane")
	check(a.charge.stage == a.HogCharge.STUN and live.hunt.doubled, "miss leaves an opening and stampede tolls twice")
	var before: float = a.health
	a.civilian_hurt(10.0, g.player.position)
	check(is_equal_approx(before - a.health, 15.0), "exposed boar takes bonus damage")
	a.queue_free()
	await physics_frame
	g.player.global_position = home
	g.player.velocity = Vector3.ZERO
	inv.grace = 0.0
	inv.charge_wait = 0
	var second = inv._add(inv.kind_of("hog_feral"), at, 1, 1, 0)
	for i in 115:
		await physics_frame
	check(g.health == hp - 15 and second.charge.stage == second.HogCharge.STUN, "standing still takes one charge hit")
	second.queue_free()
	await physics_frame
	inv.charge_wait = 0
	var blocked = inv._add(inv.kind_of("hog_feral"), at, 1, 1, 0)
	for i in 12:
		await physics_frame
	# Drop cover after the aim is locked. It must stop the body and the hit.
	var wall := StaticBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	hull.shape.size = Vector3(0.25, 4.0, 4.0)
	wall.add_child(hull)
	wall.position = home + Vector3.RIGHT * 4
	g.arena_root.add_child(wall)
	for i in 80:
		await physics_frame
	check(blocked.charge.stage == blocked.HogCharge.STUN and blocked.global_position.x > wall.global_position.x and g.health == hp - 15, "wall stops a rush and leaves the hog stunned")
	inv.stop()
	await process_frame
	await process_frame
	check(live.alarm == 0 and live.hunt.toll_wave == 0 and not live.hunt.bell.playing, "stop silences bell and restores lights")
	check(not live.hunt.visible and g.camera.environment == original and live.lamps[0][0].light_color == live.lamps[0][5], "ordinary Bayou gets its own lighting back")
	check(tag.pixel_size == saved[0] and tag.position.y == saved[1] and tag.modulate == saved[2], "pickup size, position and colour restored")
	check(not is_instance_valid(rally_gun) and not is_instance_valid(nameplate), "rally guns and labels retire together")
	var dressing = live.hunt
	inv.begin()
	check(live.hunt == dressing and live.hunt.visible and g.camera.environment == live.hunt_air, "restarting reuses one set of props")
	inv.stop()
	g.queue_free()
	await process_frame
	await process_frame
	print("RESULT stampede_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
