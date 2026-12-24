extends RefCounted

const Site = preload("res://arena_site.gd")
const Routes = preload("routes.gd")
const Terrain = preload("terrain.gd")
const Forest = preload("forest.gd")
const Park = preload("park.gd")

static func grade():
	return {"identity":1,"ambient":Color("9ebfd1"),"fog":Color("b6dbdc"),"fog_density":.00155,
		"fog_dark":0,"light_energy":3.35,"light_a":Color("ffebbf"),"light_rotation":Vector3(-43,-38,0),
		"exposure":1.14,"sky_mul":1,"sky_energy":1.0}

static func sky():
	var im = Image.create(1024,512,false,Image.FORMAT_RGB8)
	var n = FastNoiseLite.new()
	n.frequency=.017
	for y in 512:
		for x in 1024:
			var c = Color("2476b4").lerp(Color("d4eeec"),smoothstep(84,255,y))
			var cloud = smoothstep(.08,.46,n.get_noise_2d(x,y*2.6))
			im.set_pixel(x,y,c.lerp(Color("fff9ed"),cloud*.83))
	return ImageTexture.create_from_image(im)

static func build(root):
	var s=Site.new()
	s.root=root
	var t=Terrain.new()
	t.build(root)
	var idx=0
	for route in Routes.ROADS:
		var ids=[]
		for p in route:
			p.y=29. if p.z==64 and abs(p.x-640)<40 else t.y(p.x,p.z)
			var id=str(Vector2i(roundi(p.x),roundi(p.z)))
			ids.append(id)
			s.node(id,p)
			s.vnode(id,p)
			if idx%10==0:
				s.spots.append(p+Vector3.UP*.85)
			if idx%25==12:      # between the gun spots, never on one
				s.pickups.append({"kind":"health","pos":p+Vector3.UP*.8})
			idx+=1
		s.chain(ids)
		s.vchain(ids)
	for p in [Vector3(0,32,224),Vector3(30,32,64),Vector3(-40,32,64),Vector3(0,32,112),
			Vector3(420,32,64),Vector3(-320,32,64),Vector3(0,32,-440),Vector3(500,48,580),
			Vector3(1180,4,200),Vector3(-780,54,280),Vector3(-750,90,-280),Vector3(0,32,310)]:
		p.y=t.y(p.x,p.z)
		s.spawns.append(p+Vector3(.3,.35,0))
		if p.x==0 and p.z in [112.,310.]: continue
		var north = p.x==0 and p.z>100
		s.vspawns.append({"kind":"car","pos":p+Vector3(4,0,-4),"yaw":0 if north else PI/2})
		s.vspawns.append({"kind":"bike","pos":p+Vector3(-4,0,4),"yaw":0 if north else PI/2})
	for z in [36,20,0,-22]:
		s.node(str(z),Vector3(0,32 if z==36 else 33.2,z))
	s.chain([str(Vector2i(0,64)),"36","20","0","-22"])
	s.spots.append(Vector3(0,34,0))
	var containment=Park.new().build(s,t)
	Forest.new().build(root,t)
	var director=preload("director.gd").new()
	root.add_child(director)
	director.containment=containment
	containment.director=director
	director.setup(root.get_parent(),t)
	return s.info(-2,{"arrival":s.spawns[0],"wildlife":director,"road_only":false,"terrain":t})
