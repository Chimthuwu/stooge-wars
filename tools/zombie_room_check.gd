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
	# The wave is the host's, and the client sees the same one; a client's kill is the host's to count,
	# and comes back as the client's score.
	var z=g.zombie
	for i in 40: await physics_frame
	var waves_ok:bool=z.wave==1 and z.phase in ["opening","wave"] and z.wave_total>0 and z.wave_left()>0
	print("WAVE ",mp.me()," ",z.phase," ",z.wave," ",z.wave_total)
	var credited:=true
	if not mp.authority():
		var target=null
		for a in z.actors.values():
			if a.alive: target=a
		if target:
			target.civilian_hurt(9999,target.position+Vector3.UP*4.0)
			credited=false
			for i in 300:
				await physics_frame
				if int(z.kills.get(mp.me(),0))>=1 and int(z.score.get(mp.me(),0))>0:
					credited=true
					break
		print("CREDIT ",mp.me()," ",z.kills," ",z.score)
	var drone=g.arena_info.district.objects.vice_drone_0
	if mp.authority():
		drone.civilian_hurt(999,Vector3.ZERO)
	else:
		g._player_damage(999)
	while drone.alive: await physics_frame
	# Survivors stay human on both ends; the horde is a third faction of its own.
	print("PARTS ",mp.me()," health ",g.health," view ",g.viewmodel_container.visible," hostile ",mp.hostile(1,2)," drone ",drone.collision_layer," waves ",waves_ok," credit ",credited)
	var ok=g.health>0 and g.viewmodel_container.visible and mp.hostile(1,2) and drone.collision_layer==0 and waves_ok and credited
	if mp.authority():
		for i in 100: await physics_frame
		g.end_match_now()
	while not mp.match_over: await physics_frame
	print("END ",mp.me()," ",g.game_state," overrun ",g.zombie.overrun)
	ok=ok and g.game_state=="finished" and not g.zombie.overrun
	print("RESULT zombie_room_check ",mp.me()," survivors, faction, destruction, waves, credit and end ",ok)
	for i in 20: await physics_frame
	quit(int(not ok))
