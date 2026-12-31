extends SceneTree
# Run with --headless --fixed-fps 60. Uses the game's own physics input.
var g
var failed := 0
var cfg := "user://settings.cfg"

func check(ok, label):
	if not ok: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _initialize():
	run.call_deferred()

func ticks(n):
	for i in n: await physics_frame

func run():
	var existed := FileAccess.file_exists(cfg)
	var previous := FileAccess.get_file_as_bytes(cfg) if existed else PackedByteArray()
	var file := ConfigFile.new()
	file.set_value("match","map_catalog",6)
	file.set_value("match","last_world",12)
	file.set_value("match","arena",0)
	file.set_value("match","last_arena",0)
	file.save(cfg)
	g = load("res://Main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	check(MapCatalog.migrate(11,6)==MapCatalog.CITY_TO_MOON and g.settings.last_world==MapCatalog.JOURNEY and g.settings.last_arena==0,"v6 preferences")
	var menu = g.screen
	for old in range(11):
		check(MapCatalog.migrate(old,6)==old,"legacy arena "+str(old))
	var count: int = g.arena_builds
	menu.open_named("singleplayer_arena")
	for i in 30:
		menu.find_child("arena_forward",true,false).pressed.emit()
		await process_frame
	check(g.arena_builds==count and g.arena_choice==0,"30 selections leave active world alone")
	check(menu.find_child("collection_forward",true,false)==null,"no collection filter on the arena page")
	check(menu._step_map(11,1)==MapCatalog.KICKFLIP_DISTRICT and menu._step_map(MapCatalog.BRIDGEWORKS,-1)==MapCatalog.Z_HOG and menu.maps_of(false).size()==MapCatalog.ARENA_COUNT-1 and not menu.maps_of(false).has(MapCatalog.METRO),"the arena list runs through every arena, not the big city")
	g._start_match()
	menu.open("main")
	await ticks(5)
	check(g.arena_builds==count and not g.loading_match,"cancel before build")
	g.mp.configure(false,3,1)
	g._choose_arena(MapCatalog.ORBITAL_SIEGE)
	menu.open("character")
	menu.open("play")
	check(menu.selection() == MapCatalog.ORBITAL_SIEGE, "character return keeps selection")
	g._start_match()
	g._start_match()
	# The build takes as long as the machine needs; a second start would show up as a second build.
	for i in 300:
		if g.game_state=="playing" and not g.loading_match: break
		await physics_frame
	await ticks(12)
	check(g.arena_builds==count+1 and g.game_state=="playing" and g.mp.bots.size()==3,"one match with bots")
	check(not g.arena_info.portal_spot in g.arena_info.weapon_spots, "portal has its own spot")
	var vault = g.arena_root.get_node("Vault")
	check(not vault.connected({"a":1,"b":2},[]) and not vault.connected({"a":1},[["a","b"]]),"bad graph rejected")
	var malformed = load("res://vault/orbital_siege.tscn").instantiate()
	var duplicate = malformed.get_node("spawn_0").duplicate()
	malformed.add_child(duplicate)
	check(not vault.read_markers(malformed,11), "duplicate marker rejected")
	malformed.free()
	g.player.position = Vector3(-24,0.25,-35)
	g.player.velocity = Vector3.ZERO
	var high := 0.0
	for i in 300:
		await physics_frame
		if g.player.is_on_floor(): high = maxf(high,g.player.position.y)
	check(high>7.9,"lift grounded height "+str(high))
	g.player.position = Vector3(0,0.2,-14)
	g.player.velocity = Vector3.ZERO
	await ticks(125)
	check(g.player.position.y>7.9 and g.player.is_on_floor(),"pad landing "+str(g.player.position))
	g.mp.configure(false,1,1)
	await ticks(5)
	seed(8128)
	var fighter = g.mp.bots.values()[0]
	fighter.respawn(Vector3(48,0.2,-35))
	fighter.hook_cooldown = 60
	var bot = fighter.bot
	bot.velocity = Vector3.ZERO
	g.player.position = Vector3(0,8.1,-35)
	g.player.velocity = Vector3.ZERO
	var climbed := false
	var returned := false
	for i in 1800:
		await physics_frame
		g.health = 100
		g.player.velocity = Vector3.ZERO
		g.player.position = Vector3(48,0.2,-35) if climbed else Vector3(0,8.1,-35)
		if not climbed and bot.position.y >= 7.9 and bot.position.x < 19:
			climbed = true
		if climbed and bot.position.y < 1 and bot.position.x > 40:
			returned = true
			break
	check(climbed and returned, "bot uses gallery both ways "+str(bot.position))
	g._go_to_menu()
	g.mp.configure(false,0,1)
	g._choose_arena(MapCatalog.BRIDGEWORKS)
	await g._start_match()
	check(g.built_choice==MapCatalog.BRIDGEWORKS and g.mp.bots.is_empty(),"return to base roster")
	g._go_to_menu()
	g.settings.retro = 511
	g.mp.configure(true,3,1)
	g._choose_arena(MapCatalog.ORBITAL_SIEGE)
	await g._start_match()
	check(g.built_choice==MapCatalog.ORBITAL_SIEGE and g.mp.bots.size()==3 and not g.riding.active(),"teams on return")
	check(is_instance_valid(g.retro_layer),"retro active")
	g._go_to_menu()
	check(g.retro_layer == null and is_equal_approx(root.scaling_3d_scale,g.settings.render_scale),"retro restored")
	g.mp.configure(false,0,1)
	for old in range(12,16):
		check(MapCatalog.migrate(old,8)==old-1,"v8 migration "+str(old))
	check(MapCatalog.migrate(16,8)==MapCatalog.CITY_TO_MOON and MapCatalog.migrate(17,8)==MapCatalog.JOURNEY,"v8 migration worlds")
	g._choose_arena(MapCatalog.FOGBOUND)
	await g._start_match()
	var town = g.arena_root.get_node("Vault/Live")
	await ticks(3)
	var bodies = g.arena_root.find_children("*","StaticBody3D",true,false).size()
	var space = town.get_world_3d().direct_space_state
	for z in [38.0,44.75,51.5]:
		var cast := PhysicsRayQueryParameters3D.create(Vector3(-69,12,z),Vector3(-69,5,z),1)
		var hit = space.intersect_ray(cast)
		var height := 9.24-absf(z-44.75)*tan(0.22)
		check(not hit.is_empty() and absf(hit.position.y-height)<0.1,"walkable motel roof at %s" % z)
	g.mp.match_clock = 32
	await ticks(2)
	check(town.phase==1 and town.screens[0].text!=town.screens[2].text,"delayed forecast")
	check(town.ferry.position.z<120 and town.passenger.visible,"last ferry arrives")
	g.mp.match_clock = 58
	await ticks(2)
	check(town.ferry.position.z>145 and not town.passenger.visible,"last ferry departs")
	check(bodies==g.arena_root.find_children("*","StaticBody3D",true,false).size(),"inversion keeps collision")
	if existed:
		var out := FileAccess.open(cfg, FileAccess.WRITE)
		out.store_buffer(previous)
		out.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
	print("RESULT vault failed=",failed)
	quit(1 if failed else 0)
