extends SceneTree
var g
var failed=0
var passed=0

func check(ok,label):
	if ok: passed+=1
	else: failed+=1
	print("CHECK ", "PASS " if ok else "FAIL ",label)

func _initialize():
	g=load("res://Main.tscn").instantiate()
	g.menu_city=false
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	var mp=g.mp
	# The declared defaults, not whatever this machine's saved preference says.
	var defaults=preload("res://settings.gd").new(g)
	check(defaults.park_grapple and not defaults.park_survival,"default arena: grapple on (the switch every arena shares), no survival")
	mp.park_survival=false
	mp.park_grapple=false
	mp.bot_count=0
	g._set_arena(MapCatalog.JURASSIC)
	await g._start_match()
	for i in 6: await physics_frame
	g._toggle_grapple()
	check(not g.grapple_unlocked and not g.grapple_attached,"hook locked in standard island match")
	var d=g.arena_info.wildlife
	var c=d.climate
	var energies=[]
	for quarter in 5:
		d.time=c.DAY_SECONDS*.25*quarter
		d.weather()
		energies.append(g.arena_key_light.light_energy)
		if quarter==2: check(c.lamps[0].light_energy>2 and g.world_environment.environment.ambient_light_energy>.3,"night emergency lights")
	check(energies[0]>energies[1] and energies[1]>energies[2] and energies[2]<energies[3] and energies[3]<energies[4] and is_equal_approx(energies[0],energies[4]),"day dusk night dawn day")
	check(c.sample(c.DAY_SECONDS*.17).z>.9 and c.sample(c.DAY_SECONDS*.65).z>.9 and c.sample(0).z==0,"intermittent rain")
	var continuous=true
	for i in 1800:
		if c.sample(i*.1).distance_to(c.sample(i*.1+.1))>.06: continuous=false
	check(continuous,"smooth climate curve")
	mp.park_survival=true
	mp.bot_count=2
	mp.park_grapple=true
	await g._start_match()
	for i in 6: await physics_frame
	d.set_physics_process(false)
	check(mp.surviving() and mp.bots.is_empty() and mp.park_losses==0,"cooperative restart")
	check(get_nodes_in_group("island_climate").size()==1 and d.time<1,"one cycle on restart")
	g.player.position=Vector3(9,32.5,192)
	g.camera.look_at(Vector3(9,42,180))
	g.grapple_cooldown_left=0
	g._toggle_grapple()
	check(g.grapple_attached,"enabled hook grabs gate")
	g._release_grapple()
	var camp=d.rescue
	var k=camp.kit(mp.me())
	var hp=g.health
	camp.request("flashlight")
	camp.tick(d,41.)
	check(g.health==hp and k.food<60 and k.water<50,"exploration costs supplies and never zone health")
	check(k.battery==0 and not g.flashlight.visible,"empty battery switches off")
	camp.tick(d,5.)
	check(k.battery>0,"battery recharges")
	k.food=0
	g.energy=0
	g.energy_wait=0
	g._update_energy(1.,Vector2.ZERO)
	var slow=g.energy
	d.time+=1
	camp.request("eat")
	check(k.food==21 and k.meals==2,"raw ration")
	d.time+=1
	camp.request("camp")
	check(camp.near_fire(g.player.position) and k.wood==1,"place fire on walkable road")
	d.time+=1
	camp.request("eat")
	check(k.food==79 and k.meals==1,"cooking bonus")
	d.time+=1
	camp.request("drink")
	g.energy=0
	g._update_energy(1.,Vector2.ZERO)
	check(k.water>85 and g.energy>slow*3,"nutrition restores energy regeneration")
	var a=d.animals[7]
	var h=a.herd
	var herds=d.herds
	check(h.members==[7,8,9,25,26,42] and d.animals[8].herd==h and h!=d.animals[10].herd,"distinct valley herds")
	check(not herds.can_move(a,h.centre+Vector3.RIGHT*200) and not herds.can_move(d.animals[2],Vector3(-369,32,5)),"habitat and building exclusions")
	check(not herds.trigger(h,Vector3.ZERO) and herds.trigger(h,h.centre-Vector3.BACK*8),"nearby disturbance only")
	var start=a.position
	a.rotation.y=0
	g.player.position=start+Vector3.BACK*.7
	herds.drive(a,.05)
	check(h.direction.z>.9 and start==a.position and g.health==hp,"directional warning before contact")
	d.time+=herds.WARN+.05
	herds.drive(a,.02)
	herds.drive(a,.02)
	check(g.health==hp-32,"single stampede hit")
	d.time+=herds.RUN+1
	check(not herds.trigger(h,h.centre),"stampede cooldown")
	a.die()
	var b=d.animals[8]
	b.die()
	herds.restore(a)
	check(not a.alive and a.respawn==65,"death cooldown")
	a.respawn=0
	b.respawn=0
	herds.restore(a)
	check(not a.alive,"no respawn near observer")
	g.player.position=Vector3(9,32.5,192)
	herds.restore(a)
	herds.restore(b)
	check(a.alive and not b.alive,"one offscreen replacement at a time")
	d.time+=herds.STAGGER+1
	herds.restore(b)
	var msg=JSON.parse_string(JSON.stringify(d.packets()[0]))
	check(b.alive and JSON.stringify(msg).length()<4096,"recovered population fits relay")
	mp.my_id=5
	mp.host_id=3
	msg.from=3
	mp._receive(msg)
	mp._receive(msg)
	check(d.animals.size()>=110 and d.animals[8].alive and camp.fires.size()==1,"duplicate frames preserve slots and fires")
	mp.my_id=0
	mp.host_id=0
	mp.match_clock=179.
	mp.tick_match(.99)
	check(not mp.match_over,"still playing before rescue")
	mp.tick_match(.02)
	check(mp.match_over and g.screen.heading=="VICTORY","rescue at 180 seconds")
	await g._start_match()
	check(mp.park_losses==0 and camp.fires.is_empty(),"clean restart")
	for i in 3:
		g._player_damage(999)
		check(mp.park_losses==i+1 and mp.match_over==(i==2),"shared death "+str(i+1))
	check(g.screen.heading=="DEFEAT","third death loses")
	g._set_arena(MapCatalog.BRIDGEWORKS)
	await process_frame
	await process_frame
	check(not mp.surviving() and g.grapple_unlocked and get_nodes_in_group("island_climate").is_empty(),"normal map hook and climate cleanup")
	print("RESULT jurassic_survival_check passed=",passed," failed=",failed)
	quit(1 if failed else 0)
