extends Node3D

const B=preload("arena_builder.gd")
class Breakable extends AnimatableBody3D:
	var alive=true
	var health=45
	var district
	var building=false
	func setup(key,p,size,solid):
		name=key
		building=solid
		sync_to_physics=false
		var shape=CollisionShape3D.new()
		shape.shape=BoxShape3D.new()
		shape.shape.size=size
		shape.position=p
		add_child(shape)
		restore()
	func restore():
		health=420 if building else 45
		alive=true
		visible=true
		collision_layer=1 if building else 1<<11
		collision_mask=0
	func civilian_hurt(amount,_origin,_head=false):
		if alive and district: district.hit(self,amount)
	func collapse():
		alive=false
		visible=false
		collision_layer=0
		district.game._play_cue_3d("blast",get_child(0).global_position)

var objects={}
var game
var event
var timer=0.
var refresh=false
var surface
var sync_wait=0.

func setup(g,life):
	game=g
	for obj in life.shops:
		objects[str(obj.name)]=obj
	for d in life.drones: objects[str(d.node.name)]=d.node
	for obj in objects.values(): obj.district=self
	# An emergency divider descends alongside the strip. Keep its centre open.
	event=B.add_box(self,"Checkpoint",Vector3(7,1.3,0),Vector3(5,2.6,.6),B.create_material(Color("dc792c")))
	for i in 6:
		B.add_detail(event,"Hazard",Vector3(i*.8-2,0,0),Vector3(.34,2.55,.65),B.create_material(Color("24232b")),Vector3(0,0,-.3))
	restore()

func hit(body,amount):
	var mp=game.mp
	if not mp.authority():
		mp.send({"t":"ih","zd":str(body.name),"d":amount,"mid":mp.match_id,"to":mp.host_id})
		return
	body.health-=clampi(int(amount),0,500)
	if body.health<=0:
		body.collapse()
		if body.building: refresh=true
		sync_wait=0.

func begin():
	restore()
	timer=45.

func restore():
	for body in objects.values():
		if not body.alive and body.building: refresh=true
		body.restore()
	net_apply(false)

func net_apply(on):
	event.visible=on
	event.collision_layer=1 if on else 0

func receive(m,from):
	if int(m.get("mid",-1))!=game.mp.match_id: return
	if game.mp.authority():
		if m.t=="ih" and game.mp.peers.has(from) and objects.has(m.zd):
			hit(objects[m.zd],m.get("d",0))
	elif from==game.mp.host_id and m.t=="ia":
		for key in m.zd:
			if objects.has(key) and objects[key].alive: objects[key].collapse()
		net_apply(m.event)

func _physics_process(dt):
	if not is_instance_valid(game) or game.game_state!="playing" or not game.mp.authority(): return
	if refresh:
		refresh=false
		if not surface:
			surface=preload("walk_surface.gd").new()
			add_child(surface)
		surface.build(get_parent())
		game.arena_info.walk_surface=surface
	timer-=dt
	if timer<=0:
		var clear=true
		for id in game.mp.fighters():
			var b=game.mp.body_of(id)
			if b and b.position.distance_to(event.position)<5: clear=false
		if event.visible or clear:
			net_apply(not event.visible)
			timer=16. if event.visible else 55.
			sync_wait=0.
	sync_wait-=dt
	if sync_wait<=0 and game.mp.connected():
		sync_wait=1.
		var gone=objects.keys().filter(func(k): return not objects[k].alive)
		game.mp.send({"t":"ia","zd":gone,"event":event.visible,"mid":game.mp.match_id})
