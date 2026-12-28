extends Node3D

const Animal=preload("animal.gd")
var game
var containment
var animals=[]
var candidates=[]
var time=0.
var send_wait=0.
var sounds={}
var climate = preload("climate.gd").new()
var herds = preload("herds.gd").new()
var rescue = preload("survival.gd").new()
var storm=0.
var barrier
var sealed=false
var herd_tags={}
var send_slice=0
const PANEL=Vector3(-6,33,171)
# Extra roamers, appended after the original roster and the raptor packs so every
# existing animal ID (herds.GROUPS, containment's quarantine set) stays stable.
# kind, x, z, herd tag. Spread across the whole island, not just the valley.
const ROAMERS=[
	[0,610,-740,"rex_east"],[0,-640,430,"rex_west"],[0,-180,920,"rex_south"],
	[1,-750,-262,"raptor_aviary"],[1,-742,-305,"raptor_aviary"],
	[1,500,580,"raptor_substation"],[1,488,560,"raptor_substation"],
	[2,-80,-665,"lake"],[4,-96,-676,"lake"],[7,-60,-648,"lake"],
	[3,-40,-470,"valley"],[4,-110,-480,"valley"],
	[5,-189,-540,"west"],[6,-210,-520,"west"],
	[2,-780,300,"falls"],[7,-770,240,"falls"],
	[4,300,315,"east_road"],[3,330,285,"east_road"],
	[5,500,560,"substation"],[6,1200,180,"dock"],[7,1150,240,"dock"],
	[2,850,-460,"east_wild"],[4,800,-400,"east_wild"],[3,520,-675,"east_wild"],
	[5,-400,540,"west_road"],[6,-450,520,"west_road"],
	[4,-180,920,"south"],[3,270,800,"south"],
	# More predators across the whole island: rexes hold separate territories,
	# raptors run in packs along the roads and in the wild.
	[0,0,300,"rex_south_road"],[0,-420,560,"rex_west_road"],[0,-506,65,"rex_west_crossing"],
	[0,-320,-400,"rex_northwest"],[0,360,-510,"rex_east_road"],[0,840,-470,"rex_far_east"],
	[0,750,-140,"rex_northeast"],[0,-560,-460,"rex_west_valley"],[0,1190,220,"rex_dock"],
	[0,-360,720,"rex_south_coast"],
	[1,0,320,"raptor_south"],[1,-8,312,"raptor_south"],
	[1,-180,500,"raptor_west"],[1,-188,492,"raptor_west"],
	[1,-630,430,"raptor_west2"],[1,-620,422,"raptor_west2"],[1,-640,440,"raptor_west2"],
	[1,-320,-400,"raptor_northwest"],[1,-312,-410,"raptor_northwest"],[1,-330,-392,"raptor_northwest"],
	[1,360,-510,"raptor_east"],[1,352,-502,"raptor_east"],[1,368,-518,"raptor_east"],
	[1,750,-140,"raptor_northeast"],[1,742,-132,"raptor_northeast"],
	[1,1180,200,"raptor_dock"],[1,1172,208,"raptor_dock"],
	[1,-320,64,"raptor_compound2"],[1,-312,56,"raptor_compound2"],
	[1,-758,-272,"raptor_aviary"],[1,-744,-292,"raptor_aviary"]]

func setup(g,t):
	game=g
	barrier=StaticBody3D.new()
	add_child(barrier)
	barrier.position=Vector3(0,29,173)
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(12,4,.4)
	barrier.add_child(shape)
	var mesh=MeshInstance3D.new()
	mesh.mesh=BoxMesh.new()
	mesh.mesh.size=shape.shape.size
	var finish=StandardMaterial3D.new()
	finish.albedo_color=Color("a83828")
	finish.albedo_texture=load("res://jurassic/blue_metal_plate.jpg")
	mesh.mesh.material=finish
	barrier.add_child(mesh)
	for y in [-1.65,1.65]:
		var stripe=MeshInstance3D.new()
		stripe.mesh=BoxMesh.new()
		stripe.mesh.size=Vector3(12,.36,.45)
		stripe.position.y=y
		barrier.add_child(stripe)
	for row in [[0,414,43],[0,549,-103],[1,-320,13],[1,-316,9],[1,-327,14],[1,-278,13],[1,-262,21],
		[2,-54,-490],[2,-78,-498],[2,-108,-485],[3,4,-510],[3,17,-505],[3,29,-497],
		[4,-8,-486],[4,-27,-495],[4,488,-108],[4,479,-99],[4,-244,15],
		[5,-190,-516],[5,-205,-512],[6,80,-496],[6,94,-480],[7,-750,-280],[7,-742,-305],[7,20,-502],
		[2,-62,-478],[2,-95,-475],[3,-15,-520],[3,40,-515],[4,-35,-505],
		[4,500,-95],[5,-175,-500],[5,-220,-525],[6,65,-510],[1,-690,240],[1,-668,249],
		[0,612,166],[4,-180,180],[4,-247,162],[3,300,300],[3,330,285],[7,-760,-260],
		[2,-120,-500],[1,-300,-8],[3,49,-490],[7,-40,-640],[4,-230,35]]:
		var a=Animal.new()
		add_child(a)
		a.setup(self,animals.size(),row[0],Vector3(row[1],t.y(row[1],row[2])+(.18 if row[0]!=7 else 48.),row[2]))
		animals.append(a)
	for pack in containment.PACKS:
		for point in pack:
			var a=Animal.new()
			add_child(a)
			if point.y==32 or point.x>500: point.y=t.y(point.x,point.z)+.2
			a.setup(self,animals.size(),1,point)
			animals.append(a)
	for row in ROAMERS:
		var a=Animal.new()
		add_child(a)
		a.setup(self,animals.size(),row[0],Vector3(row[1],t.y(row[1],row[2])+(.18 if row[0]!=7 else 48.),row[2]))
		herd_tags[a.number]=row[3]
		animals.append(a)
	for key in ["bellow","chirp","step","birds","falls","hum","thunder"]:
		sounds[key]=voice(key)
	if containment: containment.attach_audio(self)
	for p in [Vector3(-778,60,234),Vector3(1250,4,211),Vector3(638,6,68)]: sound("falls",p,100)
	for p in [Vector3(500,52,530),Vector3(440,36,46),Vector3(-298,36,31)]: sound("hum",p,35)
	add_child(climate)
	climate.build(sounds.falls)
	add_child(rescue)
	rescue.build(t)
	herds.reset(self)
	# The island takes the music over with the film's own score (jurassic/ost.gd).
	var score=preload("ost.gd").new()
	add_child(score)
	score.setup(self)

func reset():
	containment.reset()
	time=0.
	sealed=false
	send_slice=0
	if game.riding.active():
		for vehicle in game.riding.manager.all():
			if not vehicle.surfaces.has("body"): continue
			var slot=vehicle.surfaces.body
			var paint=vehicle.skin.mesh.surface_get_material(slot).duplicate()
			paint.albedo_color=Color("ffb02e") if vehicle.kind=="car" else Color("6ab969")
			vehicle.skin.set_surface_override_material(slot,paint)
	for a in animals: a.reset()
	herds.reset(self)
	rescue.reset(game.mp.surviving())
	climate.last_bird=-1
	climate.last_flash=-1
	weather()

func _physics_process(dt):
	if not is_instance_valid(game) or game.warming: return
	if game.game_state!="playing" and not (game.mp.connected() and game.game_state=="paused"): return
	time+=dt
	if game.mp.authority():
		herds.tick()
		if not game.race.active: containment.tick()
	rescue.tick(self,dt)
	if game.mp.match_over: return
	barrier.position.y=move_toward(barrier.position.y,34 if sealed else 29,dt*3)
	candidates.assign(animals)
	for id in game.mp.fighters():
		var b=game.mp.body_of(id)
		if b: candidates.append(b)
	if game.riding.active():
		for v in game.riding.manager.all():
			if v.alive and v.velocity.length()>3: candidates.append(v)
	var eye: Vector3 = game.camera.global_position
	for a in animals:
		# Meshes disappear at 420 m. Leave simulation running on both peers.
		var range_sq: float = a.global_position.distance_squared_to(eye)
		if a.anim.active and range_sq > 460.0*460.0:
			a.anim.active = false
		elif not a.anim.active and range_sq < 435.0*435.0:
			a.anim.active = true
		a.step(dt)
	send_wait-=dt
	if send_wait<=0:
		send_wait=.1
		if game.mp.connected() and game.mp.authority():
			# The relay carries small messages: send one bounded slice per tick and
			# let the client merge them, instead of a snapshot that outgrows it.
			var slices=packets()
			if not slices.is_empty():
				game.mp.send(slices[send_slice % slices.size()])
				send_slice+=1
		weather()

func weather():
	climate.update(self)
	storm=climate.storm

func noise(at):
	if not game.mp.authority(): return
	for a in animals:
		if a.alive: a.notice(at)
	for h in herds.groups: herds.trigger(h,at)

func splash(p,r,damage,direct=null):
	noise(p)
	for a in animals:
		if not a.alive: continue
		var d=0. if a==direct else a.civil_distance(p)
		if d<r: a.civilian_hurt(damage*(1-.7*d/r),p)

# Use the relay's host creature bundle and client hit envelopes. Island packets
# are explicitly marked and dispatched separately from an invasion.
const MAX_ROWS=24
func _rows():
	var rows=[]
	for a in animals:
		var p=a.position
		rows.append([a.number,a.kind,roundi(p.x*100),roundi(p.y*100),roundi(p.z*100),
			roundi(a.rotation.y*1000),ceili(a.health),a.state,roundi(a.swing*100),roundi(a.respawn*10)])
	return rows

func _envelope(rows):
	return {"t":"ia","park":rows,"breach":containment.states.values(),"field":rescue.pack(),"herds":herds.events(),"sealed":sealed,"mid":game.mp.match_id,"clock":snappedf(time,.01)}

func snapshot():
	return _envelope(_rows())

# Bounded slices of the same bundle, each under the relay's message budget.
func packets() -> Array:
	var rows=_rows()
	var out=[]
	for i in range(0,rows.size(),MAX_ROWS):
		var packet=_envelope(rows.slice(i,i+MAX_ROWS))
		packet.part=out.size()
		out.append(packet)
	return out

func receive(m,from):
	if int(m.get("mid",-1))!=game.mp.match_id: return
	if game.mp.authority():
		if m.t!="ih" or from==game.mp.me(): return
		if m.has("field"):
			rescue.act(from,m.field)
			return
		if m.get("gate",false):
			var b=game.mp.body_of(from)
			if b: use_panel(b.global_position)
			return
		if m.has("power"):
			var b=game.mp.body_of(from)
			if b: use_panel(b.global_position)
			return
		var id=int(m.get("a",-1))
		if id>=0 and id<animals.size():
			animals[id].civilian_hurt(clampf(float(m.get("d",0)),0,400),game.mp._vector(m.get("o")))
		return
	if from!=game.mp.host_id or m.t!="ia" or not m.park is Array: return
	sealed=bool(m.get("sealed",false))
	time=float(m.clock)
	if m.get("breach",[]).size()==containment.SITES.size():
		for i in m.breach.size(): containment.apply(i,m.breach[i])
	herds.mirror(m.get("herds",[]))
	if game.mp.surviving(): rescue.mirror(m.get("field",[]))
	for row in m.park:
		if not row is Array or row.size()!=10 or int(row[0])<0 or int(row[0])>=animals.size(): continue
		var a=animals[int(row[0])]
		if a.kind!=int(row[1]): continue
		var restored=row[6]>0 and not a.alive
		if restored: a.reset()
		a.net_pos=Vector3(row[2],row[3],row[4])*.01
		a.net_yaw=row[5]*.001
		if restored or a.position.distance_to(a.net_pos)>40:
			a.position=a.net_pos
			a.rotation.y=a.net_yaw
		a.health=row[6]
		if a.health<=0 and a.alive: a.die()
		a.respawn=row[9]*.1
		if a.alive and a.anim.has_animation(row[7]):
			if row[8]>0 and a.swing<=0: call_at(a)
			a.swing=row[8]*.01
			a.play(row[7])

func request_hit(id,damage,p):
	game.mp.send({"t":"ih","park":true,"a":id,"mid":game.mp.match_id,"to":game.mp.host_id,"d":damage,"o":[p.x,p.y,p.z]})

func footfall(p):
	sound("step",p,92)

func call_at(a):
	sound("chirp" if a.kind==1 else "bellow",a.position,260 if a.kind==0 else 78,.78+.085*a.kind)

func sound(key,p,reach,pitch=1.):
	var voice_node=AudioStreamPlayer3D.new()
	voice_node.stream=sounds[key]
	voice_node.bus="Ambient"
	voice_node.max_distance=reach
	voice_node.unit_size=reach*.18
	voice_node.position=p
	voice_node.pitch_scale=pitch
	add_child(voice_node)
	voice_node.finished.connect(voice_node.queue_free)
	voice_node.play()

func voice(key):
	var stream=AudioStreamWAV.new()
	stream.mix_rate=16000
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	var data=PackedByteArray()
	var n=48000
	data.resize(n*2)
	var rng=RandomNumberGenerator.new()
	rng.seed=133
	var lp=0.
	for i in n:
		var t=i/16000.
		var white=rng.randf_range(-1,1)
		lp=lp*.91+white*.09
		var sample=0.
		match key:
			"step": sample=(sin(t*310)+lp*3)*exp(-t*14)*.56
			"bellow": sample=(sin(410*t+13*sin(13*t)+lp)+sin(823*t+17*sin(t*11))+lp*4)*sin(t*PI/3)*.23
			"chirp": sample=sin(t*3840+80*sin(t*17)+lp)*sin(t*7)*exp(-t*2)*.55
			"birds": sample=sin(t*15400+22*sin(t*65))*pow(maxf(0,sin(t*12)),8)*.11
			"falls": sample=lp*.73+white*.066
			"hum": sample=(sin(t*377)+white*.23)*.12
			"thunder": sample=lp*2*sin(t*190)*exp(-t*.7)
		data.encode_s16(i*2,int(clampf(sample,-1,1)*31000))
	stream.data=data
	if key in ["falls","hum"]:
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=n
	return stream

func use_panel(p):
	# A breaker box beside a powered gate: cut the power, then raise the dead shutter.
	for panel in containment.panels:
		if p.distance_to(panel.at)>3.4: continue
		if game.mp.authority():
			containment.power(panel.site)
			sound("hum",panel.at,26)
		else:
			game.mp.send({"t":"ih","park":true,"power":panel.site,"mid":game.mp.match_id,"to":game.mp.host_id})
		return true
	if p.distance_to(PANEL)>3.4: return false
	if game.mp.authority():
		sealed=not sealed
		sound("chirp",PANEL,48,.48)
	else:
		game.mp.send({"t":"ih","park":true,"gate":true,"mid":game.mp.match_id,"to":game.mp.host_id})
	return true
