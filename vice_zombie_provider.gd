extends RefCounted

const catalog_index = MapCatalog.VICE_DISTRICT
const Life = preload("vice_life.gd")
const Builder = preload("arena_builder.gd")
var data: Dictionary

func bind(g):
	data=g.arena_info

static func configure(info, life):
	info.zombie_life = life
	info.zombie_spawns = info.spawn_points.duplicate()
	info.zombie_conversion_points = []
	for person in life.crowd.people:
		if person.role=="walk":
			info.zombie_conversion_points.append({"person":person,"position":person.home})
	info.zombie_nav = {"nodes":info.nav_nodes,"edges":info.nav_edges}
	var roads = info.vehicle_ai_nodes
	var entries = []
	for edge in info.vehicle_ai_edges:
		var a = roads[edge[0]]
		var b = roads[edge[1]]
		if a.y>3 or a.y< -1 or a.distance_to(b)<3: continue
		entries.append({"position":a,"route":b,"weight":1,"sector":posmod(roundi(atan2(a.z,a.x)*2/PI),4)})
	info.zombie_horde_entries = entries

func spawn_points() -> Array[Vector3]:
	var points: Array[Vector3]=[]
	points.assign(data.zombie_spawns)
	return points

func horde_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary]=[]
	entries.assign(data.zombie_horde_entries)
	return entries

func conversion_points() -> Array[Dictionary]:
	var points: Array[Dictionary]=[]
	points.assign(data.zombie_conversion_points)
	return points

func navigation_data() -> Dictionary:
	return data.zombie_nav

func tuning() -> Dictionary:
	var rng=RandomNumberGenerator.new()
	rng.seed=812
	var looks=[]
	for i in 6:
		var look=Life._look(rng,i%2==0,false)
		look[0]=4 if i%3==0 else 3
		look[1]=[7,1,2][i%3]
		look[3]=[2,8,12][i%3]
		look[5]=1
		looks.append(look)
	return {"looks":looks,"cap":46,"interval":50.,"initial":16}

func audio_events() -> Array[Dictionary]:
	return [{"cue":"damage","radius":25},{"cue":"impact","radius":45}]

func dress(root: Node3D, life) -> void:
	var site=preload("arena_site.gd").new()
	site.root=root
	var blood=Builder.create_material(Color("480d13"),0,.74)
	var paint=Builder.create_material(Color("e0841b"))
	var dark=Builder.create_material(Color("15161b"))
	var red=Builder.create_material(Color.RED,.1,.6,Color.RED,3)
	var rng=RandomNumberGenerator.new()
	rng.seed=12
	var i=0
	for entry in data.zombie_horde_entries:
		i+=1
		if i%4!=1: continue
		var unit=Node3D.new()
		root.add_child(unit)
		unit.position=entry.position
		unit.position.y=.025
		unit.rotation.y=atan2(entry.route.x-entry.position.x,entry.route.z-entry.position.z)
		for j in 15:
			var width=rng.randf_range(.04,.43)
			Builder.add_detail_cylinder(unit,"Drag",Vector3(rng.randf_range(-.34,.34),0,j*.24),width,width,.016,blood)
		var side=Vector3(3.4,0,0)
		if i%8==1:
			var screen=Node3D.new()
			unit.add_child(screen)
			site.root=screen
			preload("vice_architecture.gd").screen(site,side+Vector3.UP*2.6,0,Vector2(4.5,1.7),3,"QUARANTINE","EVACUATION SUSPENDED")
			var cycle=screen.create_tween().set_loops()
			cycle.tween_interval(1.5+rng.randf()*3)
			cycle.tween_callback(screen.hide)
			cycle.tween_interval(.12)
			cycle.tween_callback(screen.show)
			var body=Node3D.new()
			unit.add_child(body)
			body.position=Vector3(0,.26,3.4)
			body.rotation.x=PI/2
			var rig=preload("fighter.gd").build(body,Life._look(rng,false,false),dark)
			rig.gun.visible=false
			for j in 9:
				Builder.add_detail(unit,"Glass",side+Vector3(rng.randf_range(-1.,1.),.05,rng.randf_range(-2.,2.)),Vector3(.14,.035,.27),paint,Vector3(0,j,.2))
			Builder.add_detail(unit,"PoliceBarrier",side+Vector3.UP*.82,Vector3(2.8,.46,.15),paint)
			for x in [-1.,1.]:
				Builder.add_detail(unit,"Foot",side+Vector3(x,.47,0),Vector3(.11,.94,.18),dark)
				Builder.add_detail(unit,"Flare",side+Vector3(x,1.16,0),Vector3(.14,.24,.14),red)
			continue
		var wreck=Node3D.new()
		unit.add_child(wreck)
		wreck.position=side
		wreck.rotation.y=.34
		Builder.add_detail(wreck,"Hull",Vector3.UP*.61,Vector3(2,.63,4.5),dark)
		Builder.add_detail(wreck,"Cabin",Vector3.UP*1.1,Vector3(1.72,.6,2.4),blood)
		for x in [-1.,1.]:
			for z in [-1.45,1.45]:
				Builder.add_detail_cylinder(wreck,"Wheel",Vector3(x,.38,z),.39,.39,.22,dark,Vector3(0,0,PI/2))
		var fire=CPUParticles3D.new()
		fire.amount=32
		fire.lifetime=2
		fire.position=Vector3(0,1,1.6)
		fire.gravity=Vector3(.5,2,0)
		fire.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
		fire.emission_sphere_radius=.42
		fire.mesh=BoxMesh.new()
		fire.mesh.size=Vector3(.19,.39,.19)
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		fire.mesh.material=mat
		fire.color_ramp=Gradient.new()
		fire.color_ramp.set_color(0,Color.YELLOW)
		fire.color_ramp.set_color(1,Color(.2,.19,.2,0))
		fire.color_ramp.add_point(.32,Color.ORANGE_RED)
		fire.color_ramp.add_point(.5,Color(.1,.09,.1,.8))
		wreck.add_child(fire)
		var lamp=OmniLight3D.new()
		lamp.position=Vector3(0,2,2)
		lamp.light_color=Color.ORANGE_RED
		lamp.omni_range=9
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=45
		wreck.add_child(lamp)
		root.tree_exiting.connect(func(): life.pulses = life.pulses.filter(func(p): return p.node != lamp))
		life.pulses.append({"node":lamp,"base":5.,"speed":19.,"phase":float(i)})
