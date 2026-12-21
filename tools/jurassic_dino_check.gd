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
		check(node and node.get_child_count()>0 and not node.find_children("*","CollisionShape3D",true,false).is_empty(),name)
	check(c.states.size()>=8 and c.states.values().filter(func(s):return s in ["open","breached"]).size()>c.states.size()/2,"containment failure")
	for i in c.gates.size():
		check((c.gates[i].collision_layer==1)==(c.INITIAL[i] in ["intact","unpowered"]),"physical shutter "+str(i))
	var space=game.get_world_3d().direct_space_state
	var packs={}
	var starts=[]
	for a in d.animals:
		starts.append(a.position)
		if a.number<47: continue
		packs[a.herd.id]=true
		var ground=space.intersect_ray(PhysicsRayQueryParameters3D.create(a.home+Vector3.UP*.45,a.home-Vector3.UP*1.3,1,[a.get_rid()]))
		check(not ground.is_empty() and ground.normal.y>.75 and absf(ground.position.y-a.home.y)<.65,"footing "+str(a.number)+" "+str(a.home))
	check(packs.size()==4 and d.animals.size()==59,"pack and population cap")
	check(d.herds.can_move(d.animals[49],Vector3(0,33,9)) and d.herds.can_move(d.animals[50],Vector3(526,48,518)) and d.herds.can_move(d.animals[47],Vector3(-56,32,29)),"rotunda, service tunnel and shelter routing")
	for i in 150: await physics_frame
	var roaming={}
	for a in d.animals:
		if a.number>=47 and a.position.distance_to(starts[a.number])>1.5: roaming[a.herd.id]=true
	check(roaming.size()>=2,"multiple regions roam")
	d.time=111
	c.tick()
	check(not c.gates[3].visible and not c.gates[6].visible,"breach releases")
	var snap=JSON.parse_string(JSON.stringify(d.snapshot()))
	game.mp.my_id=2
	game.mp.host_id=1
	c.reset()
	snap.from=1
	game.mp._receive(snap)
	check(c.states.NorthHolding=="breached" and c.gates[6].collision_layer==0 and d.animals.size()==59,"client breach and population")
	game.mp.my_id=0
	game.mp.host_id=0
	game._set_arena(MapCatalog.BRIDGEWORKS)
	await process_frame
	print("RESULT jurassic_dino_check failed=",failures)
	quit(int(failures>0))
