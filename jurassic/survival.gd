extends Node3D

# The host owns one field kit per participant. Snapshots use fixed slots to fit
# the existing animal envelope, even when a whole room builds campfires.
var kits := {}
var fires := {}
var pressure_wait := 0.
var terrain
var marked := false

func build(t):
	name = "FieldCamp"
	terrain = t

func reset(enabled: bool):
	for f in fires.values(): f.queue_free()
	fires.clear()
	kits.clear()
	visible = enabled
	pressure_wait = 4.
	marked = false
	if enabled: get_parent().game.flashlight.visible = false

func kit(id):
	if not kits.has(id):
		kits[id] = {"food":85., "water":90., "battery":100., "light":false,
			"meals":3, "drinks":2, "wood":2, "next":0.}
	return kits[id]

func recovery(id):
	var k = kit(id)
	return .25 + .75 * clampf(minf(k.food,k.water)/55.,0.,1.)

func near_fire(p):
	for f in fires.values():
		if f.position.distance_to(p)<4.: return true
	return false

func request(action):
	var mp = get_parent().game.mp
	if mp.authority(): act(mp.me(),action)
	else: mp.send({"t":"ih","park":true,"field":action,"mid":mp.match_id,"to":mp.host_id})

func act(id, action):
	var d = get_parent()
	var mp = d.game.mp
	if not mp.authority() or not mp.surviving() or mp.match_over or not id in mp.fighters(): return
	var body = mp.body_of(id)
	if not body: return
	var k = kit(id)
	var p = body.global_position
	if d.time < k.next: return
	match action:
		"flashlight":
			k.light = not k.light and k.battery >= 3.
		"camp":
			if k.wood<=0 or near_fire(p): return
			var at = p - body.global_basis.z * 1.8
			var ray = PhysicsRayQueryParameters3D.create(p+Vector3.UP,at+Vector3.UP,1,[body.get_rid()])
			var space = get_world_3d().direct_space_state
			if not space.intersect_ray(ray).is_empty(): return
			ray.from = ray.to
			ray.to -= Vector3.UP*2.4
			var hit = space.intersect_ray(ray)
			if hit.is_empty() or hit.normal.y<.8 or hit.position.y<1 or not hit.collider is StaticBody3D: return
			k.wood -= 1
			light_fire(id,hit.position)
		"eat":
			if k.meals<=0: return
			k.meals -= 1
			k.food = minf(100.,k.food+(58. if near_fire(p) else 21.))
		"drink":
			if k.drinks<=0: return
			k.drinks -= 1
			k.water = minf(100.,k.water+55.)
		_: return
	k.next = d.time+.35

func light_fire(id,p):
	if fires.has(id):
		if fires[id].position.distance_to(p)<.05: return
		fires[id].queue_free()
	var f = Node3D.new()
	add_child(f)
	f.position=p
	fires[id]=f
	var bark = StandardMaterial3D.new()
	bark.albedo_color=Color("4b2518")
	for i in 5:
		var log_piece = MeshInstance3D.new()
		log_piece.mesh=CylinderMesh.new()
		log_piece.mesh.top_radius=.078
		log_piece.mesh.bottom_radius=.1
		log_piece.mesh.height=.98
		log_piece.mesh.material=bark
		log_piece.rotation=Vector3(1.42,i*2.4,0)
		log_piece.position.y=.1+i*.038
		f.add_child(log_piece)
	var light = OmniLight3D.new()
	light.name="Embers"
	light.light_color=Color("ff8026")
	light.omni_range=9.
	light.position.y=.8
	f.add_child(light)
	var flames = CPUParticles3D.new()
	flames.amount=65
	flames.lifetime=.66
	flames.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius=.21
	flames.gravity=Vector3(.2,3.,0)
	flames.position.y=.29
	flames.mesh=SphereMesh.new()
	flames.mesh.radius=.104
	flames.mesh.height=.35
	flames.mesh.radial_segments=6
	flames.mesh.rings=3
	var glow = StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo=true
	flames.mesh.material=glow
	flames.color_ramp=Gradient.new()
	flames.color_ramp.colors=PackedColorArray([Color("fff377"),Color("ef4815")])
	flames.scale_amount_curve=Curve.new()
	flames.scale_amount_curve.add_point(Vector2(0,1))
	flames.scale_amount_curve.add_point(Vector2(1,0))
	f.add_child(flames)

func pack():
	var rows=[]
	for id in kits:
		var k=kits[id]
		var row=[id,snappedf(k.food,.1),snappedf(k.water,.1),snappedf(k.battery,.1),k.light,k.meals,k.drinks,k.wood]
		if fires.has(id):
			var p=fires[id].position
			row.append_array([snappedf(p.x,.01),snappedf(p.y,.01),snappedf(p.z,.01)])
		rows.append(row)
	return rows

func mirror(rows):
	var keep=[]
	for row in rows:
		if not row is Array or row.size() not in [8,11]: continue
		var id=int(row[0])
		keep.append(id)
		var k=kit(id)
		k.food=row[1]
		k.water=row[2]
		k.battery=row[3]
		k.light=row[4]
		k.meals=row[5]
		k.drinks=row[6]
		k.wood=row[7]
		if row.size()==11: light_fire(id,Vector3(row[8],row[9],row[10]))
	prune(keep)

func prune(ids):
	for id in kits.keys():
		if id in ids: continue
		kits.erase(id)
		if fires.has(id):
			fires[id].queue_free()
			fires.erase(id)

func tick(director, dt):
	var game = director.game
	var mp = game.mp
	if not mp.surviving() or mp.match_over: return
	if not marked:
		game._feedback("RESCUE IN 3 MINUTES   /   KEEP MOVING   /   RAIN REFILLS WATER",4,3)
		marked = true
	for f in fires.values():
		f.get_node("Embers").light_energy=3.5+.43*sin(director.time*22.)+.31*cos(director.time*13.)
	var ids=mp.fighters()
	if mp.authority():
		prune(ids)
		for id in ids:
			var k=kit(id)
			k.food=maxf(0.,k.food-dt*.72)
			k.water=maxf(0.,k.water-dt*1.05)
			if director.storm>.7: k.drinks=2
			k.battery=clampf(k.battery+dt*(-2.5 if k.light else .85),0.,100.)
			if k.battery<=0: k.light=false
	game.flashlight.visible=kit(mp.me()).light
	if not mp.authority(): return
	pressure_wait -= dt
	if pressure_wait <= 0:
		pressure_wait = 4.
		for a in director.animals:
			if not a.alive or a.kind!=1 or a.target: continue
			# Raptors inside the holding pen pass through its open south bay.
			if absf(a.position.x+320)<31 and a.position.z<32 and a.position.z > -31:
				a.goal = Vector3(-320,32,38)
			else:
				var b = mp.body_of(ids[a.number%ids.size()])
				if b: a.goal = b.global_position
			a.memory = 5.
