extends SceneTree

const Pursuit = preload("res://swarm/pursuit.gd")
var g
var failed := 0
var passed := 0
const SETTINGS := "user://settings.cfg"
var saved_settings

func _initialize() -> void:
	if FileAccess.file_exists(SETTINGS):
		saved_settings = FileAccess.get_file_as_bytes(SETTINGS)
	run.call_deferred()
	create_timer(150).timeout.connect(func(): finish(1))

func finish(code: int) -> void:
	if saved_settings != null:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_buffer(saved_settings)
		file.close()
	elif FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	quit(code)

func check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok: passed += 1
	else: failed += 1

func press(key: String) -> void:
	g.screen.find_child(key, true, false).pressed.emit()

func launch(world: bool) -> void:
	g.screen.open("swarms")
	press("HOGPOCALYPSE")
	press("hog_world" if world else "hog_level")
	if not world:
		press("outbreak_forward")
		check(g.screen.zombie_map_id == "bayou_butchery", "Bayou follows Fogbound in smaller levels")
	if g.mp.park_grapple != world: press("grapple_forward")
	press("enter_outbreak")
	while g.loading_match or not g.zombie.active: await physics_frame
	for i in 6: await physics_frame
	check(g.grapple_unlocked == world, "grapple selection applied in game " + str(world))
	check(g.arena_choice == (MapCatalog.Z_HOG if world else MapCatalog.BAYOU) and g.zombie.supper != null, "correct outbreak and bell")

func run() -> void:
	var atlas = preload("res://art/bayou/lettering.res")
	check(atlas.get_meta("boards").size() == 42 and atlas.get_size() == Vector2(2560,2112), "all painted sign faces and dimensions")
	for file in ["bayou_kit", "bayou_butchery", "bayou_poopies", "bayou_places", "hogpocalypse"]:
		var source := FileAccess.get_file_as_string("res://vault/" + file + ".gd")
		if file == "hogpocalypse": source = source.get_slice(".causeway(s.root", 1)
		check(not source.is_empty() and not "Label3D.new(" in source and not "sign_text(" in source and not "signboard(" in source, file + " avoids floating type")
	var dest := Vector3(0,0,-12)
	var left := Pursuit.intercept(Vector3.ZERO, dest, Vector3(0,0,-6), -2)
	var right := Pursuit.intercept(Vector3.ZERO, dest, Vector3(0,0,-6), 2)
	check(left.x*right.x < 0 and left.z < dest.z and right.z < dest.z, "flanks lead on opposite sides")
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	current_scene = g
	await process_frame
	while g.warming: await process_frame
	await launch(false)
	g._go_to_menu()
	await process_frame
	check(not g.zombie.active, "single level torn down")
	await launch(true)
	var z = g.zombie
	z.county.wait = 999.0
	z.county.guard_wait = 999.0
	for a in z.actors.values(): a.queue_free()
	z.actors.clear()
	var roof := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	slab.shape.size = Vector3(4,0.4,4)
	roof.add_child(slab)
	g.arena_root.add_child(roof)
	roof.global_position = Vector3(0,7.8,-235)
	g.player.global_position = Vector3(0,0.15,-244)
	g.player.velocity = Vector3.ZERO
	await physics_frame
	var actor = z.create(9001, Vector3(0,8.04,-235))
	actor.state = "CHASE"
	actor.memory = 10.0
	actor.goal = g.player.global_position
	actor.think = 0.12
	actor.cruise = 3.5
	actor.stumble = 60.0
	var hp: float = actor.health
	var down := false
	var landing := Vector3.ZERO
	for i in 420:
		await physics_frame
		if not is_instance_valid(actor): break
		if actor.crawl_left > 0 and not down:
			down = actor.hull != null and actor.position.y < 1 and actor.health < hp
			landing = actor.position
		if down and actor.crawl_left <= 0: break
	check(down, "real roof pursuit lands hurt on a crawling hull")
	check(down and actor.position.distance_to(g.player.position) < landing.distance_to(g.player.position), "crawls toward target")
	check(down and actor.hull == null and not actor.kind.get("low", false), "legs intact, stands up again")
	g._go_to_menu()
	await process_frame
	g.screen._start_invasion(MapCatalog.FOGBOUND)
	while g.loading_match or not g.invasion.active: await physics_frame
	for i in 10: await physics_frame
	var live
	for node in g.arena_root.find_children("*", "", true, false):
		if node.get_script() == preload("res://vault/fogbound_live.gd"):
			live = node
			break
	check(live != null and live.lamps.size() > 0, "Fogbound invasion lights available")
	if live != null:
		var fog: Color = g.world_environment.environment.fog_light_color
		var before := []
		for item in live.lamps: before.append([item[0].light_color, item[2].modulate])
		g.mp.match_clock = 31.0
		await physics_frame
		await physics_frame
		var after := []
		for item in live.lamps: after.append([item[0].light_color, item[2].modulate])
		check(live.phase == 1 and before == after, "ferry phase changes without flashing the street lights")
		check(fog == g.world_environment.environment.fog_light_color, "swarm fog retains its colour")
	g._go_to_menu()
	g.queue_free()
	await process_frame
	await process_frame
	print("RESULT redesign_check passed=%d failed=%d" % [passed,failed])
	finish(1 if failed else 0)
