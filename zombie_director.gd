extends Node3D
class_name ZombieDirector

const Maps=preload("zombie_maps.gd")
const Actor=preload("zombie_actor.gd")
const Nav=preload("arena_navigation.gd")
var game
var active=false
var overrun=false
var provider
var rules={}
var actors={}
var entries=[]
var used={}
var infected={}
var conversions=[]
var civilians=[]
var elapsed=0.
var surge_left=0.
var spawn_wait=0.
var send_wait=0.
var serial=0
var cooldown={}
var scene
var groan
var nav={}
var graph={}
var routes={}
var cues=[]

func start(id):
	if not id in Maps.enabled_ids(): return
	game.mp.zombie=true
	game.mp.zombie_id=id
	await game._start_match()
	if not active and not game.mp.connected(): game.mp.zombie=false

func stop():
	active=false
	if is_instance_valid(scene):
		scene.visible=false
		scene.queue_free()
	scene=null
	groan=null
	entries=[]
	nav={}
	actors.clear()
	infected.clear()
	cooldown.clear()
	used.clear()
	conversions.clear()
	graph.clear()
	routes.clear()
	civilians.clear()
	provider=null

func begin():
	stop()
	provider=Maps.provider_for(game.mp.zombie_id)
	if not provider or game.arena_choice!=provider.catalog_index: return
	provider.bind(game)
	entries=provider.horde_entries()
	civilians=provider.conversion_points()
	rules=provider.tuning()
	cues=provider.audio_events()
	scene=Node3D.new()
	add_child(scene)
	provider.dress(scene,game.arena_info.get("zombie_life"))
	groan=AudioStreamPlayer3D.new()
	groan.bus="Ambient"
	groan.max_distance=52.
	groan.unit_size=11.
	groan.stream=voice()
	scene.add_child(groan)
	overrun=false
	serial=0
	elapsed=0.
	surge_left=0.
	send_wait=0.
	spawn_wait=0.
	active=true
	if game.mp.authority(): build_graph()
	else: return
	for i in mini(4,civilians.size()): turn_civilian(i)
	for i in rules.initial: spawn()

func build_graph():
	graph.clear()
	routes.clear()
	nav=provider.navigation_data()
	for id in nav.nodes: graph[id]=[]
	for e in nav.edges:
		graph[e[0]].append(e[1])
		graph[e[1]].append(e[0])

func local_infected():
	return active and infected.has(game.mp.me())

func infect(id):
	if infected.has(id): return
	infected[id]=true
	if id==game.mp.me():
		game._leave_vehicle_now()
		game._release_grapple()
		game.viewmodel_container.visible=false
		game._feedback("INFECTED   /   FIRE TO BITE SURVIVORS",4.,3)
	elif game.mp.peers.has(id):
		game.mp._dress_peer(id,rules.looks[0])

func turn_civilian(i):
	if i<0 or i>=civilians.size() or i in conversions: return
	var p=civilians[i].person
	if not p.alive: return
	p.crowd.infect(p)
	conversions.append(i)
	if game.mp.authority() and actors.size()<rules.cap: create(serial+1,p.global_position)

func create(id,p):
	var a=Actor.new()
	scene.add_child(a)
	a.setup(self,id,p)
	actors[id]=a
	serial=maxi(serial,id)
	return a

func spawn():
	if entries.is_empty(): return
	var players=[]
	for id in game.mp.fighters():
		var b=game.mp.body_of(id)
		if b and not infected.has(id): players.append(b.position)
	var focus=players[serial%players.size()] if not players.is_empty() else game.player.position
	var best=null
	var cost=INF
	for e in entries:
		if e.position.distance_to(game.player.position)<12: continue
		if players.any(func(p):return p.distance_to(e.position)<12): continue
		if actors.values().any(func(a):return a.position.distance_to(e.position)<1.4): continue
		var score=absf(e.position.distance_to(focus)-32)+randf()*20
		if e.sector!=serial%4: score+=200
		if score<cost:
			best=e
			cost=score
	if not best: return
	var a=create(serial+1,best.position+Vector3.UP*.3)
	used[best.sector]=true
	if not players.is_empty(): a.hear(focus,INF)

func survivors():
	for id in game.mp.fighters():
		if not infected.has(id): return true
	return civilians.any(func(c):return c.person.alive)

func line(a,b):
	var ray=PhysicsRayQueryParameters3D.create(a+Vector3.UP,b+Vector3.UP,1,game.mp.bodies().map(func(body):return body.get_rid()))
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func hop(p,goal):
	if graph.is_empty() or line(p,goal): return goal
	var a=Nav.nearest_node(nav.nodes,p)
	var b=Nav.nearest_node(nav.nodes,goal)
	if a==b or not graph.has(a) or not graph.has(b): return goal
	if not routes.has(b):
		var path={b:b}
		var queue=[b]
		var index=0
		while index<queue.size():
			var current=queue[index]
			index+=1
			for n in graph[current]:
				if not path.has(n):
					path[n]=current
					queue.append(n)
		if routes.size()>=24: routes.clear()
		routes[b]=path
	return nav.nodes[routes[b].get(a,a)]

func prey(p):
	var target=null
	var gap=minf(120,54+elapsed*.3)
	for id in game.mp.fighters():
		if infected.has(id): continue
		var b=game.mp.body_of(id)
		if b and p.distance_to(b.position)<gap:
			gap=p.distance_to(b.position)
			target=b
	for c in civilians:
		if c.person.alive and p.distance_to(c.person.position)<minf(12,gap):
			target=c.person
			gap=p.distance_to(target.position)
	return target

func bite(a,id):
	if id<0:
		for i in civilians.size():
			var p=civilians[i].person
			if p.number==-id-1 and p.position.distance_to(a.position)<2.6 and line(a.position,p.position):
				turn_civilian(i)
				return
	elif not infected.has(id):
		var b=game.mp.body_of(id)
		if b and b.position.distance_to(a.position)<2.7 and line(a.position,b.position):
			game.mp.hurt(0,b,24,a.position,true,false)

func melee(id):
	if not infected.has(id) or elapsed<cooldown.get(id,0.): return
	if not game.mp.authority():
		request(-1,0,false)
		cooldown[id]=elapsed+.5
		return
	cooldown[id]=elapsed+.65
	var b=game.mp.body_of(id)
	if not b: return
	game._play_cue_3d(cues[1].cue,b.position)
	var target=prey(b.position)
	if target and b.position.distance_to(target.position)<2.8 and line(b.position,target.position):
		if target.has_method("civilian_hurt"):
			bite(b,-target.number-1)
		else:
			game.mp.hurt(id,target,45,b.position,true)

func voice():
	var clip=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=16000
	var data=PackedByteArray()
	data.resize(64000)
	var rng=RandomNumberGenerator.new()
	rng.seed=108
	var pressure=0.
	for i in 32000:
		var t=i/16000.
		var angle= t*490.+14.*sin(t*4)+.6*sin(t*73)
		pressure=.87*pressure+.13*rng.randf_range(-1,1)
		var throat=sin(angle)+.5*sin(angle*2.01)+.24*sin(angle*4.08)
		data.encode_s16(i*2,int(9300*sin(PI*t/2)*(throat*(.75+pressure)+pressure)))
	clip.data=data
	return clip

func report_noise(p,r):
	if active and game.mp.authority():
		for a in actors.values(): a.hear(p,r)

func splash(p,r,damage):
	report_noise(p,135)
	for a in actors.values():
		var gap=a.position.distance_to(p)
		if gap<r: a.civilian_hurt(int(damage*(1.-gap/r)),p)

func _physics_process(dt):
	if not active or game.mp.match_over or game.warming or (game.game_state!="playing" and not (game.mp.connected() and game.game_state=="paused")): return
	tick(dt)

func tick(dt):
	elapsed+=dt
	if int(elapsed/4.)!=int((elapsed-dt)/4.) and not actors.is_empty():
		var nearest=actors.values()[0]
		for a in actors.values():
			if a.position.distance_to(game.player.position)<nearest.position.distance_to(game.player.position): nearest=a
		groan.position=nearest.position+Vector3.UP
		groan.pitch_scale=.8+.15*(nearest.number%4)
		groan.play()
	if local_infected(): game.viewmodel_container.visible=false
	if game.mp.authority():
		if graph.is_empty(): build_graph()
		if int(elapsed/rules.interval)>int((elapsed-dt)/rules.interval):
			surge_left=12.
			game._feedback("HORDE INBOUND",3.,3)
			if not entries.is_empty(): game._play_cue_3d(cues[0].cue,entries.front().position)
		surge_left=maxf(0,surge_left-dt)
		spawn_wait-=dt
		var cap=mini(rules.cap,rules.initial+4+int(elapsed/8)+(16 if surge_left>0 else 0))
		if actors.size()<cap and spawn_wait<=0:
			spawn_wait=.13 if surge_left>0 else .7
			spawn()
	for id in actors.keys():
		var a=actors[id]
		a.step(dt)
		if not a.alive:
			actors.erase(id)
			a.queue_free()
	if game.mp.authority() and not survivors():
		game._check_end()
		return
	send_wait-=dt
	if game.mp.connected() and game.mp.authority() and send_wait<=0:
		send_wait=.05
		game.mp.send(snapshot())

func snapshot():
	var rows=[]
	for a in actors.values():
		var p=a.position
		rows.append([a.number,roundi(p.x*100),roundi(p.y*100),roundi(p.z*100),roundi(a.rotation.y*100),a.health,a.state])
	return {"t":"ia","za":rows,"mid":game.mp.match_id,"zi":infected.keys(),"zc":conversions,"clock":elapsed,"surge":surge_left}

func request(id,damage,head):
	game.mp.send({"t":"ih","za":id,"d":damage,"h":head,"to":game.mp.host_id,"mid":game.mp.match_id})

func receive(m,from):
	if not active or game.mp.match_over or int(m.get("mid",-1))!=game.mp.match_id: return
	if game.mp.authority():
		if m.t!="ih" or not game.mp.peers.has(from) or not game.mp.peers[from].playing: return
		var id=int(m.za)
		if id==-1: melee(from)
		elif actors.has(id) and not infected.has(from) and m.has("d") and m.has("h"):
			actors[id].civilian_hurt(clampi(int(m.d),0,300),game.mp.body_of(from).position,bool(m.h))
		return
	if from!=game.mp.host_id or m.t!="ia": return
	elapsed=m.clock
	surge_left=m.surge
	for id in m.zi: infect(int(id))
	for i in m.zc: turn_civilian(int(i))
	var seen={}
	for row in m.za:
		var id=int(row[0])
		seen[id]=true
		var p=Vector3(row[1],row[2],row[3])*.01
		var a=actors[id] if actors.has(id) else create(id,p)
		a.net=p
		a.rotation.y=row[4]*.01
		a.health=row[5]
		a.state=row[6]
	for id in actors.keys():
		if not seen.has(id):
			actors[id].die()
			actors[id].queue_free()
			actors.erase(id)
