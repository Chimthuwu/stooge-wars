extends CharacterBody3D

# One zombie of the Apocalypse. A capsule drives movement, hits and bites; an imported,
# rigged and textured model supplies the look and the five Polyy.AI clips. Guns find it
# through `civilian_hurt` and `alive`, so every weapon, blast and vehicle already works.
# The model root is kept explicit so `die()` can hand a persistent corpse to the gore layer.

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
var net=Vector3.ZERO
var next=Vector3.ZERO
var model: Node3D
var anim: AnimationPlayer
var clips: Dictionary = {}
var clip: String = ""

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
	var conf: Dictionary = d.rules.models[id % d.rules.models.size()]
	model=(load(conf.scene) as PackedScene).instantiate()
	model.scale=Vector3.ONE*float(conf.get("scale",1.0))
	add_child(model)
	if model.has_meta("motion"):
		var motion: Dictionary = model.get_meta("motion")
		clips=motion.get("clips",{})
		for key in ["idle","walk","drag","reach"]:
			var name: String = clips.get(key,"")
			if anim_has(name): anim_get(name).loop_mode=Animation.LOOP_LINEAR
	var players=model.find_children("*","AnimationPlayer",true,false)
	anim=players.front() if not players.is_empty() else null
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_end=135
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if id%3==0: health=140
	_play("idle")

func anim_has(name: String) -> bool:
	return anim!=null and not name.is_empty() and anim.has_animation(name)

func anim_get(name: String) -> Animation:
	return anim.get_animation(name)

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
	if not alive: return
	state="DEAD"
	alive=false
	collision_layer=0
	director.game.riding.gore.death(position+Vector3.UP,Vector3.UP)
	var gore=director.game.riding.gore
	if gore.persistent and position.y>director.game.void_y and is_instance_valid(model):
		model.reparent(gore)
		gore.corpses.append({"body":model,"age":0.,"floor":position.y})

func _play(key,rate=1.0):
	if anim==null: return
	var name: String = clips.get(key,"")
	if name.is_empty() or not anim.has_animation(name): return
	if clip!=name:
		clip=name
		anim.play(name,0.15)
	anim.speed_scale=rate

func animate(dt):
	if not alive or anim==null: return
	if windup>0 and state in ["ATTACK","LUNGE"]:
		_play("attack",1.4)
		return
	var flat=Vector3(velocity.x,0,velocity.z)
	if flat.length()>.3:
		if number%3==0 and not clips.get("drag","").is_empty():
			_play("drag",clampf(flat.length()/1.1,0.5,3.0))
		else:
			_play("walk",clampf(flat.length()/1.5,0.6,4.0))
	else:
		_play("idle")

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
