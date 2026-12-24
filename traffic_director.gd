extends Node
# A driver occupies a separate NPC role until the seat table grants a fighter
# seat zero. This keeps NPCs out of the fighter list and the kill feed.
var drivers=[]
var game
var roads={}
var links={}
var wait=0.
var civil          # civil_traffic.gd, on maps that have it

func prepare(g,info):
	game=g
	var config=info
	config.vehicle_spawns=info.vehicle_spawns.filter(func(s):return not s.get("npc",false))
	roads=info.get("vehicle_ai_nodes",info.get("vehicle_nodes",{}))
	var edges=info.get("vehicle_ai_edges",info.get("vehicle_edges",[]))
	for key in roads: links[key]=[]
	for edge in edges:
		if not links.has(edge[0]) or not links.has(edge[1]): continue
		links[edge[0]].append(edge[1])
		links[edge[1]].append(edge[0])
	# A map with civilian traffic of its own (civil_traffic.gd) keeps every playable vehicle for players.
	for edge in edges if not info.has("civil_traffic") else []:
		if drivers.size()>=2: break
		if not roads.has(edge[0]) or not roads.has(edge[1]): continue
		var p=roads[edge[0]]
		var dir=roads[edge[1]]-p
		if dir.length()<18 or absf(dir.y)>3: continue
		var start=p+dir*.25
		if config.vehicle_spawns.any(func(entry): return entry.pos.distance_to(start)<18): continue
		var yaw=atan2(-dir.x,-dir.z)
		drivers.append({"id":config.vehicle_spawns.size(),"origin":edge,"npc":true})
		config.vehicle_spawns.append({"pos":start,"npc":true,"kind":"car" if drivers.size()==1 else "bike","yaw":yaw})
	return config

func attach(manager):
	for d in drivers:
		d.vehicle=manager.by_id(d.id)
		d.vehicle.set_meta("civilian_car",true)
		d.rig=Node3D.new()
		d.vehicle.add_child(d.rig)
		var look=preload("fighter.gd").bot_look(d.id)
		var parts=preload("fighter.gd").build(d.rig,look,preload("arena_builder.gd").palette_material("amber"))
		parts.gun.visible=false
		d.rig.global_transform=d.vehicle.seat_transform(0)
		d.rig.position.y-=.55
	reset()

func reset():
	if civil: civil.reset()
	for d in drivers:
		d.npc=true
		d.rig.visible=true
		d.last=d.origin[0]
		d.next=d.origin[1]
		d.blocked=0.
	wait=0.

func abandon(id):
	for d in drivers:
		if d.id==id:
			d.npc=false
			d.rig.visible=false
			wait=0.

func panic(at):
	if civil: civil.panic(at)
	if not game.mp.authority(): return
	for d in drivers:
		if d.vehicle.position.distance_to(at)<24: abandon(d.id)

func receive(m,from):
	if m.has("tc"):
		if civil: civil.receive(m,from)
		return
	if from!=game.mp.host_id or int(m.mid)!=game.mp.match_id: return
	for d in drivers:
		d.npc=d.id in m.zt and d.vehicle.seats[0].occupant==0
		d.rig.visible=d.npc

func _physics_process(dt):
	if game.game_state!="playing" or not game.mp.authority(): return
	for d in drivers:
		if not d.npc: continue
		var v=d.vehicle
		if not v.alive or v.seats[0].occupant!=0:
			abandon(d.id)
			continue
		var aim=roads[d.next]-v.position
		if aim.length()<7:
			var choices=links[d.next].duplicate()
			if choices.size()>1: choices.erase(d.last)
			d.last=d.next
			d.next=choices.pick_random()
			aim=roads[d.next]-v.position
		var forward=-v.global_basis.z
		aim.y=0
		var turn=forward.signed_angle_to(aim.normalized(),Vector3.UP)
		var p=v.position+Vector3.UP*.48
		var ray=PhysicsRayQueryParameters3D.create(p,p+forward*maxf(8,v.velocity.length()*.85),1|v.collision_layer,[v.get_rid()])
		var blocked=not v.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		d.blocked=d.blocked+dt if blocked else 0.
		if d.blocked>7: abandon(d.id)
		var throttle=.66 if v.velocity.length()<12 and not blocked else 0.
		v.drive(dt,Vector2(clampf(-turn*1.5,-1,1),-throttle),false,blocked)
	wait-=dt
	if wait<=0 and game.mp.connected() and not drivers.is_empty():
		wait=.5
		game.mp.send({"t":"ia","mid":game.mp.match_id,"zt":drivers.filter(func(d):return d.npc).map(func(d):return d.id)})
