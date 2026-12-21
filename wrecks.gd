extends Node3D
const B=preload("arena_builder.gd")
var game
var serial=0
var bodies={}
const LOOT=[2,3,4,1]

func reset():
	serial=0
	bodies.clear()
	for body in get_children():
		body.collision_layer=0
		body.queue_free()

func add(at,yaw):
	if not game.mp.authority(): return
	var query=PhysicsRayQueryParameters3D.create(at+Vector3.UP*2,at-Vector3.UP*12,1)
	var hit=get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): return
	var pos=hit.position
	for child in get_children():
		if child.position.distance_to(pos)<3: return
	serial+=1
	build(serial,pos,yaw)
	share_one(serial)

func build(id,pos,yaw):
	var soot=B.create_material(Color("362f30"))
	var body=B.add_box(self,"BurntChassis",pos+Vector3.UP*.58,Vector3(1.95,1.16,3.9),soot,Vector3(0,yaw,0))
	B.add_detail(body,"CrushedCabin",Vector3(0,.74,.35),Vector3(1.65,.41,1.9),soot,Vector3(.1,0,.07))
	for side in [-1,1]:
		for z in [-1.2,1.2]:
			B.add_detail_cylinder(body,"Rim",Vector3(side,-.1,z),.43,.43,.22,soot,Vector3(0,0,PI/2))
	body.set_meta("salvage",true)

	body.set_meta("serial",id)
	body.set_meta("age",0.)
	bodies[id]=body
	serial=maxi(serial,id)
	var ember=B.create_material(Color("ae3512"),.1,.6,Color("ff590b"),2.3)
	for x in [-.45,.2,.55]:
		B.add_detail_cylinder(body,"Ember",Vector3(x,.69,-1.25),.03,.24,.84,ember)

func share_one(id,to=0,grant=0,weapon=0):
	if not game.mp.connected(): return
	var body=bodies[id]
	var p=body.position-Vector3.UP*.58
	var m={"t":"ia","scrap":id,"mid":game.mp.match_id,"p":[p.x,p.y,p.z],"yaw":body.rotation.y,
		"age":body.get_meta("age"),"loot":body.get_meta("salvage"),"grant":grant,"gun":weapon}
	if to: m.to=to
	game.mp.send(m)

func receive(m,from):
	if int(m.get("mid",-1))!=game.mp.match_id: return
	var id=int(m.scrap)
	if game.mp.authority():
		if m.t!="ih" or not game.mp.peers.has(from) or not bodies.has(id): return
		var player=game.mp.body_of(from)
		var gun=int(m.get("gun",0))
		if player and gun in LOOT and player.position.distance_to(bodies[id].position)<2.6:
			claim(id,from,gun)
	elif from==game.mp.host_id and m.t=="ia":
		if not bodies.has(id): build(id,game.mp._vector(m.p),m.yaw)
		var body=bodies[id]
		if int(m.grant)==game.mp.me() and body.get_meta("salvage"): game.give_weapon(int(m.gun))
		body.set_meta("salvage",m.loot)
		body.set_meta("age",float(m.age))

func claim(id,player,gun):
	if not bodies[id].get_meta("salvage") or game.zombie.infected.has(player): return false
	if not game.mp.authority():
		game.mp.send({"t":"ih","scrap":id,"mid":game.mp.match_id,"gun":gun,"to":game.mp.host_id})
		return true
	bodies[id].set_meta("salvage",false)
	if player==game.mp.me(): game.give_weapon(gun)
	share_one(id,0,player,gun)
	return true

func use():
	for body in bodies.values():
		if body.get_meta("salvage") and body.position.distance_to(game.player.position)<=2.:
			for gun in LOOT:
				if not game.owned[gun]: return claim(body.get_meta("serial"),game.mp.me(),gun)
	return false

func bot_loot(at,owned,take):
	for body in bodies.values():
		if not body.get_meta("salvage") or absf(body.position.y-at.y)>2.: continue
		if body.position.distance_to(at)>(2.1 if take else 16.): continue
		for gun in LOOT:
			if gun in owned: continue
			if not take: return body.position
			if claim(body.get_meta("serial"),0,gun): return gun
	return 0 if take else Vector3.INF

func _physics_process(dt):
	if not game or game.game_state!="playing": return
	for body in bodies.values():
		var age=body.get_meta("age")+dt
		body.set_meta("age",age)
		if age>=60 and body.scale.x<1.05: body.scale=Vector3.ONE*1.08
		for node in body.get_children():
			if "Ember" in node.name: node.scale.y=.85+.38*sin(age*14+node.position.x*7)
