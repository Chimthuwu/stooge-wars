extends SceneTree
var game
var failures=0
func check(ok,label):
	if not ok: failures+=1
	print("CHECK ","PASS " if ok else "FAIL ",label)
func _initialize():
	game=load("res://Main.tscn").instantiate()
	game.menu_city=false
	root.add_child(game)
	run.call_deferred()
func run():
	await process_frame
	await process_frame
	game.mp.vehicles_on=true
	game._set_arena(MapCatalog.VICE_DISTRICT)
	await game._start_match()
	for i in 6: await physics_frame
	var crowd=game.arena_info.zombie_life.crowd
	var gore=game.riding.gore
	check("persistent" in gore and "persistent" in crowd,"persistence enabled")
	for i in 8: crowd.kill(i)
	check(crowd.fallen.size()>=8,"past civilian limit")
	check(game.arena_info.has("district"),"destruction and events")
	check(game.arena_info.has("traffic"),"road traffic")
	check(game.arena_info.has("wrecks"),"wrecks")
	if failures==0:
		for i in gore.MAX_STAINS+3: gore.stain(Vector3.ZERO,Vector3.UP,1.)
		check(gore._next_stain==gore.MAX_STAINS,"no overwrite")
		var district=game.arena_info.district
		for id in ["vice_drone_0","vice_drone_8","kiosk_0"]:
			var body=district.objects[id]
			body.civilian_hurt(999,Vector3.ZERO)
			check(not body.alive and body.collision_layer==0,id+" disabled")
		district.net_apply(true)
		check(district.event.visible,"event active")
		district.restore()
		check(not district.event.visible and district.objects.vice_drone_0.alive,"restore")
		var traffic=game.arena_info.traffic
		check(traffic.drivers.size()>=2,"bike and car")
		var v=traffic.drivers[0].vehicle
		var initial=v.position
		for i in 100: await physics_frame
		check(v.position.distance_to(initial)>1.,"moving NPC")
		game.player.position=v.seat_point(0)
		game.riding.use()
		check(game.riding.riding() and not traffic.drivers[0].npc,"steal driver seat")
		game.riding.leave_now()
		traffic.panic(traffic.drivers[1].vehicle.position)
		check(not traffic.drivers[1].npc,"driver abandons")
		game.arena_info.wrecks.add(Vector3(0,0,10),0.)
		check(game.arena_info.wrecks.get_child_count()>0,"solid wreck")
		var scrap=game.arena_info.wrecks
		var cover=scrap.get_child(0)
		cover.set_meta("age",60.)
		scrap._physics_process(.1)
		check(cover.scale.x>1 and cover.collision_layer==1,"thickened cover")
		game.player.position=cover.position+Vector3.RIGHT*1.7
		game.owned[2]=false
		game._toggle_vehicle()
		check(game.owned[2] and not scrap.use(),"one interaction grant")
		scrap.add(Vector3(0,0,20),0.)
		var second=scrap.get_child(1)
		check(game.weapon_in_sight(second.position,[])==second.position and game.bot_take_weapon(second.position,[])==2,"bot contest")
		game._reset_vehicles()
		await process_frame
		check(game.arena_info.wrecks.get_child_count()==0 and gore._next_stain==0,"match cleanup")
	print("RESULT living_vice_check failed=",failures)
	quit(int(failures>0))
