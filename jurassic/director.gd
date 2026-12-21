extends Node3D

const Animal=preload("animal.gd")
var game
var animals=[]
var candidates=[]
var time=0.
var send_wait=0.
var sounds={}
var rain
var last_flash=-1
var last_bird=-1
var storm=0.
var barrier
var sealed=false
const PANEL=Vector3(-6,33,171)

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
	for row in [[0,414,43],[0,525,-135],[1,-320,13],[1,-316,9],[1,-327,14],[1,-278,13],[1,-262,21],
		[2,-45,-501],[2,-78,-511],[2,-108,-485],[3,4,-510],[3,17,-505],[3,29,-497],
		[4,-8,-486],[4,-27,-495],[4,488,-108],[4,479,-99],[4,-244,15],
		[5,-190,-516],[5,-205,-512],[6,80,-496],[6,94,-480],[7,-750,-280],[7,-742,-305],[7,20,-502]]:
		var a=Animal.new()
		add_child(a)
		a.setup(self,animals.size(),row[0],Vector3(row[1],t.y(row[1],row[2])+(.18 if row[0]!=7 else 48.),row[2]))
		animals.append(a)
	for key in ["bellow","chirp","step","birds","falls","hum","thunder"]:
		sounds[key]=voice(key)
	for p in [Vector3(-778,60,234),Vector3(1250,4,211),Vector3(638,6,68)]: sound("falls",p,100)
	for p in [Vector3(500,52,530),Vector3(440,36,46),Vector3(-298,36,31)]: sound("hum",p,35)
	rain=CPUParticles3D.new()
	rain.emitting=false
	rain.amount=1300
	rain.lifetime=1.
	rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents=Vector3(21,10,21)
	rain.gravity=Vector3(4,-42,0)
	rain.mesh=BoxMesh.new()
	rain.mesh.size=Vector3(.015,.65,.015)
	add_child(rain)

func reset():
	time=0.
	sealed=false
	if game.riding.active():
		for vehicle in game.riding.manager.all():
			if not vehicle.surfaces.has("body"): continue
			var slot=vehicle.surfaces.body
			var paint=vehicle.skin.mesh.surface_get_material(slot).duplicate()
			paint.albedo_color=Color("ffb02e") if vehicle.kind=="car" else Color("6ab969")
			vehicle.skin.set_surface_override_material(slot,paint)
	for a in animals: a.reset()

func clear(at):
	for id in game.mp.fighters():
		var b=game.mp.body_of(id)
		if b and at.distance_to(b.global_position)<82: return false
	return true

func _physics_process(dt):
	if not is_instance_valid(game) or game.warming: return
	if game.game_state!="playing" and not (game.mp.connected() and game.game_state=="paused"): return
	time+=dt
	barrier.position.y=move_toward(barrier.position.y,34 if sealed else 29,dt*3)
	candidates=animals.duplicate()
	for id in game.mp.fighters():
		var b=game.mp.body_of(id)
		if b: candidates.append(b)
	if game.riding.active():
		for v in game.riding.manager.all():
			if v.alive and v.velocity.length()>3: candidates.append(v)
	for a in animals: a.step(dt)
	send_wait-=dt
	if send_wait<=0:
		send_wait=.1
		if game.mp.connected() and game.mp.authority():
			game.mp.send(snapshot())
		weather()

func weather():
	var phase=fmod(time,540.)
	storm=smoothstep(250,285,phase)*(1-smoothstep(370,396,phase))
	var night=smoothstep(300,390,phase)*(1-smoothstep(472,536,phase))
	var env=game.world_environment.environment
	var light=game.arena_key_light
	var dim=maxf(storm*.67,night)
	light.light_energy=lerpf(1.83,.16,dim)
	light.light_color=Color("ffebbf").lerp(Color("ffa354"),smoothstep(165,230,phase)*(1-smoothstep(235,276,phase))).lerp(Color("8da9eb"),dim)
	env.ambient_light_energy=lerpf(.98,.29,dim)
	env.fog_light_color=Color("afcfd3").lerp(Color("183053"),dim)
	env.fog_density=.00155+storm*.005
	game.arena_sky_material.energy_multiplier=lerpf(.78,.045,dim)
	rain.position=game.player.position+Vector3.UP*10
	rain.emitting=storm>.28 and not (abs(game.player.position.x)<44 and abs(game.player.position.z)<18)
	if storm>.5 and fmod(phase,17)<.2:
		light.light_energy=4.
		if last_flash!=floori(time/17):
			last_flash=floori(time/17)
			sound("thunder",game.player.position+Vector3.UP*30,250)
	if last_bird!=floori(time/9):
		last_bird=floori(time/9)
		sound("birds",game.player.position+Vector3(16*sin(time),9,16*cos(time)),55)

func noise(at):
	for a in animals: a.notice(at)

func splash(p,r,damage,direct=null):
	for a in animals:
		if not a.alive: continue
		var d=0. if a==direct else a.civil_distance(p)
		if d<r: a.civilian_hurt(damage*(1-.7*d/r),p)

# Use the relay's host creature bundle and client hit envelopes. Island packets
# are explicitly marked and dispatched separately from an invasion.
func snapshot():
	var rows=[]
	for a in animals:
		var p=a.position
		rows.append([a.number,a.kind,roundi(p.x*100),roundi(p.y*100),roundi(p.z*100),
			roundi(a.rotation.y*1000),ceili(a.health),a.state,roundi(a.swing*100),roundi(a.respawn*10)])
	return {"t":"ia","park":rows,"sealed":sealed,"mid":game.mp.match_id,"clock":snappedf(time,.01)}

func receive(m,from):
	if int(m.get("mid",-1))!=game.mp.match_id: return
	if game.mp.authority():
		if m.t!="ih" or from==game.mp.me(): return
		if m.get("gate",false):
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
	for row in m.park:
		if not row is Array or row.size()!=10 or int(row[0])<0 or int(row[0])>=animals.size(): continue
		var a=animals[int(row[0])]
		if a.kind!=int(row[1]): continue
		if row[6]>0 and not a.alive: a.reset()
		a.net_pos=Vector3(row[2],row[3],row[4])*.01
		a.net_yaw=row[5]*.001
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
	if p.distance_to(PANEL)>3.4: return false
	if game.mp.authority():
		sealed=not sealed
		sound("chirp",PANEL,48,.48)
	else:
		game.mp.send({"t":"ih","park":true,"gate":true,"mid":game.mp.match_id,"to":game.mp.host_id})
	return true
