extends SceneTree
var game
var failures=0

func check(ok,label):
	print("CHECK ","PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

func _initialize():
	game=load("res://Main.tscn").instantiate()
	game.menu_city=false
	root.add_child(game)
	run.call_deferred()

func run():
	await process_frame
	await process_frame
	game.mp.park_survival=false
	game.mp.bot_count=0
	game._set_arena(MapCatalog.JURASSIC)
	await game._start_match()
	for i in 4: await physics_frame
	var d=game.arena_info.wildlife
	var c=d.containment
	check(MapCatalog.is_arena(MapCatalog.JURASSIC) and not game.mp.surviving(),"standard arena")
	for name in ["MainGate","VisitorCenter","RaptorPen","TyrannosaurPaddock","ValleyReserve","NorthHolding","TourStation","MaintenanceTunnel","EmergencyBunker","Aviary"]:
		var node=game.arena_root.get_node_or_null(name)
		check(node and node.get_child_count()>0,name)
	check(game.arena_root.get_node("ValleyReserve").find_children("*","CollisionShape3D",true,false).is_empty(),"valley has no perimeter")
	check(c.states.size()>=8 and c.states.values().filter(func(s):return s in ["open","breached"]).size()>c.states.size()/2,"containment failure")
	for i in c.gates.size():
		if i in c.OPEN:
			check(c.gates[i]==null and c.states[c.SITES[i][0]]=="open","open range "+str(i))
			continue
		check((c.gates[i].collision_layer==1)==(c.INITIAL[i] in ["intact","unpowered"]),"physical shutter "+str(i))
	var space=game.get_world_3d().direct_space_state
	var packs={}
	var starts=[]
	var exclude:Array[RID]=[]
	for a in d.animals: exclude.append(a.get_rid())
	var counts=[0,0,0,0,0,0,0,0]
	check(d.climate.DAY_SECONDS==900.,"15 minute day")
	for a in d.animals:
		starts.append(a.position)
		if a.number<47: counts[a.kind]+=1
		elif a.number<59: packs[a.herd.id]=true
		var base=a.home-Vector3.UP*(47.82 if a.kind==7 else 0.)
		var ground=space.intersect_ray(PhysicsRayQueryParameters3D.create(base+Vector3.UP*.45,base-Vector3.UP*1.3,1,exclude))
		var probe=PhysicsShapeQueryParameters3D.new()
		probe.collision_mask=1
		probe.exclude=exclude
		probe.shape=SphereShape3D.new()
		probe.shape.radius=a.spec[3]*a.spec[1]
		probe.transform=Transform3D(Basis.IDENTITY,a.home+Vector3.UP*a.spec[2])
		var clear=space.intersect_shape(probe,1).is_empty()
		if ground.is_empty() or ground.normal.y<.77 or absf(ground.position.y-base.y)>=.65: print("ground ",a.number,ground)
		check(a.alive and clear and not ground.is_empty() and ground.normal.y>=.77 and absf(ground.position.y-base.y)<.65,"footing "+str(a.number)+" "+str(a.home)+" clear "+str(clear))
	check(counts==[3,8,6,8,10,4,3,5],"base species counts "+str(counts))
	check(packs.size()==4 and d.animals.size()>=110 and d.animals.size()<=140,"pack and population "+str(d.animals.size()))
	var rexes=0
	var quadrants={}
	for a in d.animals:
		if a.kind==0: rexes+=1
		quadrants[("%s%s" % ["E" if a.home.x>150 else "W" if a.home.x<-150 else "C", "S" if a.home.z>150 else "N" if a.home.z<-150 else "M"])]=true
	check(rexes>=12 and rexes<=20,"rex territories "+str(rexes))
	check(quadrants.size()>=7,"animals span the island "+str(quadrants.keys()))
	check(d.herds.can_move(d.animals[49],Vector3(0,33,9)) and d.herds.can_move(d.animals[50],Vector3(526,48,518)) and d.herds.can_move(d.animals[47],Vector3(-56,32,29)),"rotunda, service tunnel and shelter routing")
	for i in 150: await physics_frame
	var roaming={}
	for a in d.animals:
		if a.number>=47 and a.position.distance_to(starts[a.number])>1.5: roaming[a.herd.id]=true
	check(roaming.size()>=2,"multiple regions roam")
	d.time=111
	c.tick()
	check(not c.gates[3].visible and not c.gates[6].visible,"breach releases")
	for i in [3,6]:
		check(c.wreckage[i].visible and c.gates[i].collision_layer==0,"physical breach "+str(i))
		var p=c.routes[i]+Vector3.UP*1.2
		check(space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.BACK*2,p+Vector3.FORWARD*2,1,exclude)).is_empty(),"clear exit "+str(i))
	# The breaker cuts power, then the dead shutter is winched open.
	c.apply(7,"intact")
	c.power(7)
	check(c.states.Aviary=="unpowered" and c.gates[7].collision_layer==1,"breaker cuts power")
	c.power(7)
	check(c.states.Aviary=="open" and c.gates[7].collision_layer==0,"manual release opens")
	c.power(7)
	check(c.states.Aviary=="intact" and c.gates[7].collision_layer==1,"power restored")
	var slices=d.packets()
	var biggest=0
	for packet in slices: biggest=maxi(biggest,JSON.stringify(packet).length())
	check(slices.size()>=3 and biggest<4096,"bounded relay slices "+str(biggest))
	var snap=JSON.parse_string(JSON.stringify(slices[0]))
	game.mp.my_id=2
	game.mp.host_id=1
	c.reset()
	snap.from=1
	game.mp._receive(snap)
	check(c.states.NorthHolding=="breached" and c.gates[6].collision_layer==0 and d.animals.size()>=110,"client breach and population")
	game.mp.my_id=0
	game.mp.host_id=0
	game._set_arena(MapCatalog.BRIDGEWORKS)
	await process_frame
	print("RESULT jurassic_dino_check failed=",failures)
	quit(int(failures>0))
