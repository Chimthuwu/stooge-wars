extends CharacterBody3D

# model, scale, trunk height, breadth radius, speed, turn, sense, reach, hp, harm, temperament
const TYPES=[
	["tyrannosaurus-rex",1.36,3.2,.85,9.,.87,108.,6.7,800,62,"hunt"],
	["velociraptor",1.85,.54,.18,12.,3.6,65.,2.4,95,18,"hunt"],
	["brachiosaurus",1.42,4.65,1.4,5.,.46,65.,0.,1100,0,"graze"],
	["triceratops",1.13,1.57,1.,9.,1.35,35.,4.6,450,50,"guard"],
	["parasaurolophus",1.05,1.94,.7,9.,1.86,60.,0.,270,0,"graze"],
	["stegosaurus",1.3,1.8,.82,5.,1.,27.,4.8,520,45,"guard"],
	["ankylosaurus",1.25,1.25,1.,4.,1.2,20.,4.,610,42,"guard"],
	["pteranodon",1.6,2.,.4,15.,.57,0.,0.,80,0,"fly"]]
var director
var herd = {}
var kind
var spec
var number
var model
var skeleton
var anim
var home
var goal
var target
var health
var alive=true
var think=0.
var memory=0.
var anger=0.
var swing=0.
var cooldown=0.
var respawn=0.
var state="Idle"
var sound_wait=0.
var feet=0.
var detour=0.
var hit_parts=[]
var net_pos
var net_yaw=0.
var rng=RandomNumberGenerator.new()

func setup(d,id,k,p):
	director=d
	number=id
	kind=k
	spec=TYPES[k].duplicate()
	# Keep the skeleton, trunk colliders and bite distance in proportion.
	for slot in [1,2,7]: spec[slot] *= 1.09
	home=p
	rng.seed=747+number
	model=load("res://jurassic/"+spec[0]+".glb").instantiate()
	add_child(model)
	model.scale=Vector3.ONE*spec[1]
	skeleton=model.find_children("*","Skeleton3D",true,false)[0]
	anim=model.find_children("*","AnimationPlayer",true,false)[0]
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		mesh.extra_cull_margin=24
		mesh.visibility_range_end=420
	for clip in anim.get_animation_list():
		if clip not in ["Death","Attack"]: anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	add_to_group("dinosaurs")
	collision_mask=1
	var w=spec[3]*spec[1]
	region(Vector3(0,spec[2],0),Vector3(w*1.67,w*1.62,w*3.1))
	if k!=7:
		for side in [-1,1]:
			region(Vector3(side*w*.43,spec[2]*.4,0),Vector3(w*.57,spec[2]*.8,w*.92))
	for joint in ["Neck","Neck_2","Head","Tail_1","Tail_2","Tail_3"]:
		var i=skeleton.find_bone(joint)
		if i>=0:
			var size=w*(1.27 if joint=="Head" else .83)
			if kind==2 and joint in ["Neck","Neck_2"]: size=1.51
			hit_parts.append([region(Vector3.ZERO,Vector3(size,size,size*1.6)),i])
	reset()

func region(p,size):
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=size
	shape.position=p
	add_child(shape)
	return shape

func reset():
	health=spec[8]
	alive=true
	collision_layer=1 if kind!=7 else 1<<17
	position=home
	net_pos=home
	goal=home
	rotation.y=rng.randf()*TAU
	model.rotation=Vector3.ZERO
	model.position=Vector3.ZERO
	target=null
	velocity=Vector3.ZERO
	detour=0.
	think=rng.randf()
	anger=0.
	swing=0.
	memory=0.
	cooldown=0.
	respawn=0.
	visible=true
	play("Flap" if kind==7 else "Idle")
	anim.advance(rng.randf())
	pose()

func play(clip,rate=1.):
	if anim.current_animation!=clip:
		anim.play(clip,.21)
	state=clip
	anim.speed_scale=rate

func civil_distance(p):
	var d=INF
	for part in get_children():
		if part is CollisionShape3D:
			d=minf(d,part.global_position.distance_to(p))
	return d

func civilian_hurt(amount,origin,_head=false):
	if not alive: return
	if not director.game.mp.authority():
		director.request_hit(number,amount,origin)
		return
	anger=11.
	goal=origin
	memory=5.
	think=0.
	health-=amount
	if health<=0: die()

func die():
	health=0
	alive=false
	respawn=65.
	collision_layer=0
	play("Death")
	velocity=Vector3.ZERO

func pose():
	if not anim.active: return
	for pair in hit_parts:
		pair[0].global_transform=(skeleton.global_transform*skeleton.get_bone_global_pose(pair[1])).orthonormalized()

func notice(p):
	if position.distance_to(p)>spec[6]*1.3: return
	if spec[10]=="hunt":
		goal=p
		memory=9. if kind==0 else 5.
	elif spec[10]=="graze":
		goal=position+(position-p).normalized()*34
		memory=5.
		anger=4.

func pursuing_fighter() -> bool:
	return kind == 0 and is_instance_valid(target) and not target.is_in_group("dinosaurs")

func select_target():
	if director.game.race.active:
		target=null
		return
	var best=spec[6]
	var tracking := pursuing_fighter()
	var previous = target
	target=null
	var hunt=spec[10]=="hunt"
	var guard=spec[10]=="guard"
	for other in director.candidates:
		if not is_instance_valid(other) or other==self: continue
		var animal=other.is_in_group("dinosaurs")
		if animal:
			if not other.alive or other.kind in [kind,7]: continue
			if not hunt and other.spec[10]!="hunt": continue
			if kind==1 and other.kind in [0,2]: continue
		var d=position.distance_to(other.global_position)
		# A visible runner outranks nearby grazers. Give a fleeing vehicle
		# room to break contact once it outruns the original sight radius.
		if kind == 0 and not animal:
			var reach: float = 165.0 if tracking and other == previous else spec[6]
			if d >= reach or (pursuing_fighter() and d >= best): continue
		elif d >= best or pursuing_fighter(): continue
		if not animal and not hunt and anger<=0 and d>9: continue
		var a=position+Vector3.UP*spec[2]
		var b=other.global_position+Vector3.UP*(other.spec[2] if animal else 1.)
		var ray=PhysicsRayQueryParameters3D.create(a,b,1,[get_rid()])
		var hit=get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider!=other: continue
		best=d
		target=other
	if target:
		if guard and (best<5 or target.is_in_group("dinosaurs")): anger=6.
		if not hunt and not guard:
			goal=position+(position-target.global_position).normalized()*35
			anger=4.
			target=null
		else: goal=target.global_position
		memory=8. if kind==0 else 4.
	if pursuing_fighter(): return
	if herd.centre.distance_to(position)>herd.radius*.89:
		goal=herd.centre
		target=null
		memory=6.
	elif position.distance_to(home)>165:
		goal=home
		target=null
		memory=9.
	elif memory<=0 and (goal.distance_to(position)<3 or rng.randf()<.053):
		var dir=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
		# A rex patrols a wide territory; grazers browse close and drift to water.
		goal=home+dir*rng.randf_range(24,95) if kind==0 else home+dir*rng.randf_range(6,42)
		memory=rng.randf_range(2,7)
		if spec[10]=="graze":
			var lake=Vector3(-80,30,-665)
			if rng.randf()<.14 and position.distance_to(lake)>90 and position.distance_to(lake)<430:
				goal=position.move_toward(lake,55)
		if spec[10]!="hunt":
			# Stragglers rejoin their nearest herd before taking another browse break.
			for peer in director.animals:
				if peer==self or peer.kind!=kind or not peer.alive: continue
				var gap=position.distance_to(peer.position)
				if gap>35 and gap<100:
					goal=peer.position+dir*9
					return
			if position.z<-450 and rng.randf()<.24:
				goal=Vector3(-80,30,-665)+(position-Vector3(-80,30,-665)).normalized()*149
		if rng.randf()<.46: goal=position

func step(dt):
	if not alive:
		respawn-=dt
		model.position.y=smoothstep(0,1.3,65-respawn)*spec[3]*spec[1]*.6
		if kind==7: position.y=move_toward(position.y,home.y-38,dt*19)
		visible=respawn>50
		if respawn<=0: director.herds.restore(self)
		return
	if not director.game.mp.authority():
		position=position.lerp(net_pos,minf(1,dt*14))
		rotation.y=lerp_angle(rotation.y,net_yaw,minf(1,dt*14))
		pose()
		return
	if not position.is_finite() or position.y < -3 or (kind != 0 and position.distance_to(home)>320):
		position=home
		die()
		respawn=50.
		visible=false
		return
	if director.herds.drive(self,dt):
		pose()
		return
	if kind==7:
		rotation.y+=dt*.39
		position+=basis.z*dt*spec[4]
		play("Glide" if sin(director.time+number)<0 else "Flap")
		pose()
		return
	memory-=dt
	anger-=dt
	cooldown-=dt
	sound_wait-=dt
	think-=dt
	detour-=dt
	if think<=0 and swing<=0 and detour<=0:
		think=.28+rng.randf()*.15
		select_target()
	if not is_instance_valid(target): target=null
	if target and target.is_in_group("dinosaurs") and not target.alive: target=null
	var to=(target.global_position if target else goal)-position
	to.y=0
	var distance=to.length()
	var aggressive=spec[10]=="hunt" or anger>0
	var tail=kind in [5,6] and target and distance<spec[7]*1.3
	if kind==1 and target and distance>8:
		to+=to.normalized().cross(Vector3.UP)*minf(12,distance*.55)*(number%3-1)
	if tail: to=-to
	var yaw=atan2(to.x,to.z)
	var desired=0.
	var clip="Idle"
	if swing>0:
		var old=swing
		swing-=dt
		clip="Roar"
		if old>.49 and swing<=.49 and target and position.distance_to(target.global_position)<spec[7]+.8:
			if target.is_in_group("dinosaurs"): director.herds.trigger(target.herd,position)
			director.game.mp.hurt(0,target,spec[9],global_position,true,false)
	elif target and not aggressive:
		clip="Roar"
	elif distance>1. or target:
		rotation.y=rotate_toward(rotation.y,yaw,dt*spec[5])
		if abs(angle_difference(rotation.y,yaw))<.52:
			if target and distance<=spec[7]:
				if cooldown<=0:
					swing=1.1
					cooldown=2.15
					clip="Roar"
			else:
				var sprint=anger>0 or target and (kind!=1 or distance<26)
				clip="Run" if sprint else "Walk"
				desired=spec[4]*(1. if sprint else .28)
	if sound_wait<=0 and (clip=="Roar" or kind==0 or rng.randf()<.002):
		director.call_at(self)
		sound_wait=rng.randf_range(6,13)
	var moved=advance_ground(desired,dt)
	if not moved and desired>0:
		detour=1.4
		goal=position+basis.x*(9 if number%2 else -9)
		target=null
		rotation.y+=dt*spec[5]
	if desired>0 and not moved: clip="Idle"
	if swing>0: clip="Attack"
	elif clip=="Idle" and spec[10]!="hunt": clip="Graze"
	play(clip)
	if kind==0 and desired>0:
		feet+=dt
		if feet>.67:
			director.footfall(position)
			feet=0
	pose()

# Keep the anatomical shot regions and solid vehicle obstacle independent from
# steering. Sweeping every animated bone against the height field on every
# physics tick used to consume the whole frame and snag tails on the ground.
func advance_ground(speed,dt):
	if speed==0 and velocity==Vector3.ZERO and position.y!=home.y: return true
	var space=get_world_3d().direct_space_state
	var width=spec[1]*spec[3]
	var forward=basis.z
	var next=position+forward*speed*dt
	if not director.herds.can_move(self,next): return false
	var query=PhysicsRayQueryParameters3D.create(next+Vector3.UP*.68,next-Vector3.UP*1.6,1,[get_rid()])
	var ground=space.intersect_ray(query)
	velocity=Vector3.ZERO
	if ground.is_empty() or ground.normal.y<.77 or ground.position.y<1: return false
	if speed>0:
		# A low nose probe catches fence plinths. Shoulder probes require a gap
		# wide enough for this species, and a brow probe checks overhead cover.
		for offset in [Vector2(0,.56),Vector2(-width,spec[2]),Vector2(width,spec[2]),Vector2(0,spec[2]*1.45)]:
			query.from=position+basis.x*offset.x+Vector3.UP*offset.y
			query.to=query.from+forward*(speed*dt+maxf(.46,width*1.43))
			if not space.intersect_ray(query).is_empty(): return false
	velocity=forward*speed
	position=ground.position
	model.rotation.x=lerp_angle(model.rotation.x,asin(clampf(forward.dot(ground.normal),-.5,.5)),dt*6)
	return true
