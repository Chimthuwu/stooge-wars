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
	root.add_child(g)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	check(MapCatalog.is_arena(MapCatalog.JURASSIC) and MapCatalog.has_vehicles(MapCatalog.JURASSIC),"arena catalog")
	check(MapCatalog.migrate(16,8)==MapCatalog.CITY_TO_MOON and MapCatalog.migrate(17,8)==MapCatalog.JOURNEY and MapCatalog.migrate(15,9)==MapCatalog.CITY_TO_MOON and MapCatalog.migrate(16,9)==MapCatalog.JOURNEY,"saved worlds")
	var saved=FileAccess.get_file_as_bytes("user://settings.cfg") if FileAccess.file_exists("user://settings.cfg") else null
	var builds=g.arena_builds
	g.mp.bot_count=1
	g.screen.pending_map=MapCatalog.JURASSIC
	g.screen.open("play")
	g.screen.find_child("bots_back",true,false).pressed.emit()
	check(g.mp.bot_count==0 and g.arena_builds==builds,"solo menu allows zero without building")
	g._choose_arena(MapCatalog.BRIDGEWORKS)
	check(g.mp.bot_count>0,"ordinary solo arenas still have bots")
	if saved!=null:
		var f=FileAccess.open("user://settings.cfg",FileAccess.WRITE)
		f.store_buffer(saved)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.cfg"))
	g.screen.open("main")
	g.mp.park_survival=false
	g.mp.bot_count=0
	g.mp.vehicles_on=true
	var before=Time.get_ticks_msec()
	g._set_arena(MapCatalog.JURASSIC)
	print("BUILD ms ",Time.get_ticks_msec()-before)
	await g._start_match()
	for i in 72: await physics_frame
	var d=g.arena_info.wildlife
	var info=g.arena_info
	check(g.game_state=="playing" and g.mp.bots.is_empty() and g.player.position.distance_to(info.arrival)<2,"solo gate arrival")
	check(g.riding.active() and g.riding.manager.all().size()>=12,"vehicle fleet")
	var space=g.get_world_3d().direct_space_state
	var car=g.riding.manager.all()[0]
	g.player.position=car.safe_exit(0)
	g._toggle_vehicle()
	check(g.riding.riding() and g.riding.ride==car,"driver enters tour car")
	var practice=d.animals[0]
	practice.position=car.position+Vector3(0,0,-16)
	practice.pose()
	await physics_frame
	await physics_frame
	g.camera.global_position=car.position+Vector3.UP*2.5
	g.camera.look_at(practice.position+Vector3.UP*3.2)
	Input.action_press("fire")
	g.riding.fire_cannon(.1)
	Input.action_release("fire")
	check(practice.health<practice.spec[8],"vehicle cannon")
	practice.reset()
	var small=d.animals[2]
	small.position=car.position+Vector3(0,0,-2.5)
	g.riding._run_down(car,small,g.mp.me(),30)
	check(small.health==small.spec[8]-30,"vehicle contact damage")
	small.reset()
	var start_drive=Time.get_ticks_msec()
	Input.action_press("move_forward")
	for i in 180: await physics_frame
	Input.action_release("move_forward")
	print("Drive frame ms ",(Time.get_ticks_msec()-start_drive)/180.)
	check(car.position.z<170,"drive through entrance "+str(car.position))
	g.riding.leave_now()
	g.player.position=d.PANEL+Vector3.BACK
	g._toggle_vehicle()
	for i in 110: await physics_frame
	var gate_ray=PhysicsRayQueryParameters3D.create(Vector3(0,33,177),Vector3(0,33,170))
	check(d.sealed and space.intersect_ray(gate_ray).get("collider")==d.barrier,"gate closes across lane")
	g._toggle_vehicle()
	check(not d.sealed,"gate reopens")
	g.player.position=info.arrival
	d.reset()
	for i in 72: await physics_frame
	var misses=[]
	for p in info.nav_nodes.values()+info.weapon_spots:
		var ray=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.4,p-Vector3.UP*2,1)
		if space.intersect_ray(ray).is_empty(): misses.append(p)
	check(misses.is_empty(),"nav and pickups supported "+str(misses.slice(0,4)))
	for x in [-32,0,32]:
		var ray=PhysicsRayQueryParameters3D.create(Vector3(0,35,36),Vector3(0,35,0),1)
		var side=PhysicsRayQueryParameters3D.create(Vector3(0,35,0),Vector3(x,35,0),1)
		if not space.intersect_ray(side).is_empty(): print(space.intersect_ray(side))
		check(space.intersect_ray(ray).is_empty() and space.intersect_ray(side).is_empty(),"foyer to wing "+str(x))
	check(JSON.stringify(d.packets()[0]).length()<4096,"relay budget")
	var types={}
	for a in d.animals:
		if types.has(a.kind): continue
		types[a.kind]=true
		# A predator may have reached the first of this species; reset it so the
		# gait check reads the authored clips, not a death or a stampede.
		if not a.alive: a.reset()
		var bone=a.skeleton.find_bone("Wing_L" if a.kind==7 else "Leg_HL")
		var ap=a.anim
		var moved=true
		for clip in (["Flap"] if a.kind==7 else ["Walk","Run"]):
			ap.play(clip,0)
			ap.advance(0)
			var start=a.skeleton.get_bone_pose_rotation(bone)
			ap.advance(ap.current_animation_length*.31)
			moved=moved and start.angle_to(a.skeleton.get_bone_pose_rotation(bone))>.04
		check(moved and a.skeleton.get_bone_count()>=10 and a.hit_parts.size()>=2,a.spec[0]+" joints and gait")
	var rex=d.animals[0]
	var grazer=d.animals[7]
	var horns=d.animals[10]
	d.animals[1].select_target()
	check(d.animals[1].target!=null and d.animals[1].target.is_in_group("dinosaurs"),"wild hunt away from player")
	g.player.position=grazer.position+Vector3(5,0,0)
	grazer.select_target()
	check(not grazer.target and grazer.anger>0,"peaceful grazer flees")
	g.player.position=horns.position+Vector3(7,0,0)
	horns.select_target()
	check(horns.target==g.player and horns.anger<=0,"defender warning")
	horns.civilian_hurt(5,g.player.position)
	check(horns.anger>0,"defender provoked")
	g.player.position=rex.position+Vector3(0,.2,13)
	for i in 3: await physics_frame
	rex.select_target()
	check(rex.target==g.player,"rex sees player")
	g.camera.look_at(rex.position+Vector3.UP*3.2)
	var hp=rex.health
	g._rifle_shot()
	check(rex.health<hp,"rifle damage")
	var bolt=Node3D.new()
	g.add_child(bolt)
	bolt.position=rex.position+Vector3(0,3,8)
	g.bot_projectiles.append({"node":bolt,"velocity":Vector3(0,0,-30),"life":2.,"owner":0,"damage":13})
	hp=rex.health
	g._update_bot_projectiles(.31)
	check(rex.health==hp-13,"bot bolt hits torso")
	var scores=g.mp.scores.duplicate()
	var victim=d.animals[2]
	g._resolve_rocket_impact(victim.position,{"collider":victim,"position":victim.position,"normal":Vector3.UP},null,5,150)
	check(not victim.alive and scores==g.mp.scores,"rocket kill without a frag")
	victim.respawn=.01
	await physics_frame
	await physics_frame
	check(victim.alive,"population recovery")
	g.player.position=rex.position+rex.basis.z*5.3
	g.health=100
	rex.target=g.player
	rex.swing=1.1
	rex.step(.05)
	check(g.health==100,"no damage during windup")
	rex.swing=.5
	rex.step(.03)
	check(g.health<100,"contact damage")
	var packet=JSON.parse_string(JSON.stringify(d.snapshot()))
	g.mp.my_id=5
	g.mp.host_id=3
	packet.from=3
	packet.park[0][6]=69
	packet.park[0][2]=45600
	g.mp._receive(packet)
	check(rex.health==69 and rex.net_pos.x==456,"client accepts host pose and health")
	rex.civilian_hurt(20,Vector3.ZERO)
	check(rex.health==69,"client shot awaits host")
	packet.from=4
	packet.park[0][6]=0
	g.mp._receive(packet)
	check(rex.alive,"reject nonhost")
	packet.from=3
	g.mp._receive(packet)
	check(not rex.alive,"client mirrors death")
	packet.park[0][6]=800
	g.mp._receive(packet)
	check(rex.alive and rex.health==800,"client mirrors recovery")
	g.mp.my_id=3
	g.mp._receive({"from":5,"t":"ih","park":true,"a":0,"mid":g.mp.match_id,"d":35,"o":[0,0,0]})
	check(rex.health==765,"host takes peer shot")
	g.mp.my_id=0
	g.mp.host_id=0
	g.mp.bot_count=1
	g.mp.teams_mode=true
	g.mp.refresh()
	await physics_frame
	var bot=g.mp.bots.values()[0].bot
	bot.position=rex.position+rex.basis.z*5
	bot.set_meta("health",100)
	rex.target=bot
	rex.swing=.5
	rex.step(.03)
	check(bot.get_meta("health")==38,"wildlife damages a team bot")
	g.mp.park_survival=false
	g.mp.bot_count=0
	g._set_arena(MapCatalog.BRIDGEWORKS)
	await process_frame
	await process_frame
	check(get_nodes_in_group("dinosaurs").is_empty() and not g.arena_info.has("wildlife"),"arena cleanup")
	if OS.get_environment("FORCE_FAIL")=="1": check(false,"FORCE_FAIL")
	print("RESULT jurassic_check passed=",passed," failed=",failed)
	quit(1 if failed else 0)
