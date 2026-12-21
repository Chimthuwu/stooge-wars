extends CharacterBody3D

const Fighter=preload("fighter.gd")
const Builder=preload("arena_builder.gd")
var director
var number: int
var health=85
var alive=true
var state="WANDER"
var goal=Vector3.ZERO
var wait=0.
var memory=0.
var think=0.
var windup=0.
var victim=0
var parts={}
var pose={}
var net=Vector3.ZERO
var next=Vector3.ZERO

func setup(d,id,point):
	director=d
	number=id
	position=point
	net=point
	goal=point
	collision_layer=1<<11
	collision_mask=1
	floor_snap_length=.45
	var shape=CollisionShape3D.new()
	shape.shape=CapsuleShape3D.new()
	shape.shape.radius=.4
	shape.shape.height=1.8
	shape.position.y=.9
	add_child(shape)
	var rig=Node3D.new()
	add_child(rig)
	rig.rotation.x=-.22
	var look=d.rules.looks[id%d.rules.looks.size()]
	parts=Fighter.build(rig,look,Builder.create_material(Color("842015"),.1,.6,Color("e94215"),1.3))
	parts.gun.visible=false
	for mesh in rig.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end=135
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if id%3==0: health=140

func hear(at,radius):
	if alive and windup<=0 and position.distance_to(at)<radius:
		goal=at
		state="INVESTIGATE"
		memory=6.
		think=0.

func civilian_hurt(amount,origin,head=false):
	if not alive: return
	if not director.game.mp.authority():
		director.request(number,amount,head)
		return
	health-=amount*(3 if head else 1)
	director.game.riding.gore.hit(position+Vector3.UP,(position-origin).normalized(),amount)
	hear(origin,180.)
	if health<=0: die()

func die():
	state="DEAD"
	alive=false
	collision_layer=0
	director.game.riding.gore.death(position+Vector3.UP,Vector3.UP)
	var gore=director.game.riding.gore
	if gore.persistent and position.y>director.game.void_y:
		var rig=parts.gun
		while rig.get_parent()!=self: rig=rig.get_parent()
		rig.reparent(gore)
		gore.corpses.append({"body":rig,"age":0.,"floor":position.y})

func animate(dt):
	if position.distance_squared_to(director.game.player.position)<11000:
		Fighter.animate(parts,pose,velocity,dt,0.)
		var swing=sin(director.elapsed*5+number)
		var reach=1.55 if state in ["ATTACK","LUNGE"] else .98
		parts.l_shoulder.rotation.x=reach+swing*.18
		parts.r_shoulder.rotation.x=reach-.32-swing*.21
		parts.head.rotation.z=.19*sin(number*1.8)+swing*.07
		parts.gun.visible=false

func step(dt):
	if not alive: return
	var mp=director.game.mp
	if not mp.authority():
		velocity=(net-position)*12
		position=position.lerp(net,minf(1,dt*14))
		animate(dt)
		return
	wait-=dt
	memory-=dt
	think-=dt
	if windup>0:
		windup-=dt
		if windup<=0:
			director.bite(self,victim)
			wait=1.3
			state="CHASE"
			think=0.
	elif think<=0:
		think=.24+number%7*.02
		var target=director.prey(position)
		if target and director.line(position,target.position):
			goal=target.position
			memory=5.
			state="CHASE"
			if wait<=0 and position.distance_to(goal)<(4.1 if number%3==1 else 1.95):
				victim=mp.id_of(target) if not target.has_method("civilian_hurt") else -target.number-1
				state="LUNGE" if number%3==1 else "ATTACK"
				windup=.36
		elif memory<=0 and not director.entries.is_empty():
			state="WANDER"
			goal=director.entries[(number+int(director.elapsed/8))%director.entries.size()].route
		next=director.hop(position,goal)
	var dir=next-position
	dir.y=0
	var speed=1.45 if state=="WANDER" else [3.6,6.,4.8][number%3]+minf(2.,director.elapsed/100.)
	speed*=director.rules.get("speed",1.)
	if windup>0: speed=7. if state=="LUNGE" else 0.
	if dir.length()>.25:
		rotation.y=atan2(-dir.x,-dir.z)
		dir=dir.normalized()*speed
	else: dir=Vector3.ZERO
	velocity=Vector3(dir.x,velocity.y-19*dt,dir.z)
	move_and_slide()
	if not director.game.sky_world and position.y<director.game.void_y: die()
	animate(dt)
