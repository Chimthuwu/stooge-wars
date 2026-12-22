extends SceneTree
# Start two instances against a local test relay. The first to join hosts.
var g

func _initialize():
	g=load("res://Main.tscn").instantiate()
	g.menu_city=false
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	if not OS.get_environment("STOOGE_SERVER").begins_with("ws://127.0.0.1:"):
		quit(2)
		return
	var mp=g.mp
	var id=g.zombie.Maps.enabled_ids()[0]
	var park=OS.get_environment("STOOGE_TEST_PARK")=="1"
	var map=MapCatalog.JURASSIC if park else g.zombie.Maps.provider_for(id).catalog_index
	g._set_arena(map)
	mp.join("outbreak-test","",map)
	mp.zombie=not park
	while not mp.connected() or mp.peers.is_empty(): await process_frame
	g.screen.open("play")
	while not mp.can_start(): await process_frame
	if park:
		g.screen.pending_map=map
		await g._start_match()
		while g.loading_match: await physics_frame
		var d=g.arena_info.wildlife
		while d.time<1.: await physics_frame
		if mp.authority():
			d.time=112.
			d.containment.tick()
			d.animals[57].civilian_hurt(999,Vector3.ZERO)
		while d.animals[57].alive or d.containment.gates[6].visible: await physics_frame
		for i in 90: await physics_frame
		var ok=d.animals.size()==59 and d.containment.states.NorthHolding=="breached" and d.containment.gates[6].collision_layer==0
		print("RESULT island_room_check ",mp.me()," dead 57, breach mirrored ",ok)
		quit(int(not ok))
		return
	g.zombie.start(id)
	while g.loading_match: await process_frame
	while not g.zombie.active or g.zombie.actors.is_empty(): await physics_frame
	print("PLAY ",mp.me()," ",g.zombie.actors.size())
	var drone=g.arena_info.district.objects.vice_drone_0
	if mp.authority():
		drone.civilian_hurt(999,Vector3.ZERO)
	else:
		g._player_damage(999)
	while drone.alive: await physics_frame
	# Survivors stay human on both ends; the horde is a third faction of its own.
	var ok=g.health>0 and g.viewmodel_container.visible and mp.hostile(1,2) and drone.collision_layer==0
	if mp.authority():
		for i in 100: await physics_frame
		g.end_match_now()
	while not mp.match_over: await physics_frame
	ok=ok and g.game_state=="finished" and not g.zombie.overrun
	print("RESULT zombie_room_check ",mp.me()," survivors, faction, destruction and end ",ok)
	for i in 20: await physics_frame
	quit(int(not ok))
