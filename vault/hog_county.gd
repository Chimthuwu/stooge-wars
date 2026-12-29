extends "res://vault/streets.gd"
# Continuous collision under the entire county, including the shallow water.
# Only the population and visibility of detail depend on where players are.
const Traffic := preload("res://civil_traffic.gd")
const Paint := preload("res://graffiti.gd")
const Rail := preload("res://rail/lines.gd")
const SPAWN := Vector3(0, 0.2, -230)
const BOUNDS := Rect2(-560, -740, 1120, 1020)
const STOPS := {-390: "DRY DOCK", -211: "ST JUDE", -44: "CENTRAL", 211: "MERCY", 390: "EASTGATE"}
const TRACK := -177.0
const DECK := 10.0
const AVENUES := [-610, -490, -370, -270, -230, -190, -100, 0, 94, 186]
const STREETS := [160, 260, 360, 460]
const DISTRICTS := {
	"FOGBOUND": Vector2(0, 30), "DOWNTOWN": Vector2(0, -235),
	"DRY DOCK": Vector2(-397, -86), "MERCY ROW": Vector2(293, -81),
	"THE LEVEE": Vector2(0, -385), "BAYOU BUTCHERY": Vector2(0, -510),
	"ASH MILL": Vector2(-324, -418), "EASTGATE": Vector2(370, -402),
	"LAKE ROAD": Vector2(0, 190), "SALT FLATS": Vector2(0, -647)}
const SHOPS := ["MERCY RX", "LAST CALL", "PAWN", "AM RADIO", "FISH & ICE", "HUSH MOTEL", "OPEN 24H", "GUN REPAIR", "HOT PLATES"]
const COLOURS := [Color("ce5331"), Color("6a948d"), Color("c29a54"), Color("476781"), Color("904945")]

static func district(at: Vector3) -> String:
	var best := INF
	var label := ""
	for name in DISTRICTS:
		var dist := Vector2(at.x, at.z).distance_squared_to(DISTRICTS[name])
		if dist < best:
			best = dist
			label = name
	return label

static func build(s) -> Dictionary:
	var asphalt = surface("Concrete_Barricade_Texture", "444b53", 7.0)
	var brick = surface("Shed_Corrugated_Texture", "824f43", 5.0)
	var cement = surface("Concrete_Floor_Texture", "978d7d", 5.0)
	var earth = surface("Concrete_Floor_Texture", "45493b", 10.0)
	var yellow = s.m(Color("ceb26b"),0,0.8)
	var chalk = s.m(Color("a7a99d"))
	var glass = s.m(Color("122230"),0.36,0.32)
	var lamps = s.m(Color("ffb669"),0,0.7,1.35)
	# A shelf beneath the marsh gives the outer coast a shallow, walkable bed.
	s.box(-710,710,-890,430,-6,-2.15,s.m(Color("142625")))
	s.box(-540,540,105,260,-3,-0.08,earth)
	s.box(-540,540,-720,-555,-3,-0.08,earth)
	for d in [-1,1]:
		s.box(140*d,540*d,-555,105,-3,-0.08,earth)
		s.box(125*d,140*d,-105,105,-3,-0.08,earth)
		for z in [-370,-428]:
			s.ramp_x("Flood bank",Vector3(d*131,-1.8,z),Vector3(d*140,-0.06,z),12,cement)
		s.ramp_x("Mill bank",Vector3(d*132,-0.6,-490),Vector3(d*140,-0.06,-490),14,cement)
		# Fogbound's high street now continues through both old fence lines.
		for z in AVENUES:
			var start := 0 if z in [-610,186] else 125 if z == 0 else 95 if z in [-270,-230,-190] else 149
			s.box(d*start,d*479,z-8,z+8,-0.4,0,asphalt)
			for x in range(start+3,475,10):
				if posmod(x-160+10,100)<20: continue
				s.trim(d*x,d*(x+5),z-0.12,z+0.12,0.021,0.032,yellow)
		for x in STREETS:
			var cx: int = d*x
			s.box(cx-8,cx+8,-636,212,-0.45,0.012,asphalt)
			for z in range(-630,210,10):
				s.trim(cx-0.11,cx+0.11,z,z+4,0.026,0.034,yellow)
			for z in AVENUES:
				if z in [-230,0,94,-490]:
					for k in 7:
						s.trim(cx-6.5+k*2,cx-5.5+k*2,z+5,z+8,0.03,0.047,chalk)
				if z in [0,-190,-270,-490,186]:
					street_light(s,cx+10,z+10,Color("f7ac6a") if d<0 else Color("8cd6d2"))
				var id := _id(cx,z)
				var p := Vector3(cx,0.02,z)
				s.node(id,p)
				s.vnode(id,p)
				if z != AVENUES[0]: _connect(s,_id(cx,AVENUES[AVENUES.find(z)-1]),id)
				if x > 160: _connect(s,_id(cx-100*d,z),id)
				elif z in [-610,186] and d == 1: _connect(s,_id(-160,z),id)
		var suffix := "w" if d < 0 else "e"
		for row in [[suffix,0],["c1"+suffix,-190],["c2"+suffix,-230],["c3"+suffix,-270]]:
			s.chain([row[0],_id(d*160,row[1])])
		for z in [-610,-490,-270,0,186]:
			s.vspawns.append({"kind":"car" if z in [0,-270,-610] else "bike","pos":Vector3(d*172,0,z+5),"yaw":PI*0.5*d})
			s.pickups.append({"kind":"health","pos":Vector3(d*180,0.9,z+9)})
		s.spawns.append(Vector3(d*180,0.22,4))
		s.spots.append(Vector3(d*183,0.8,-224))
		_blocks(s,d,cement,brick,glass,lamps)
	# The back of the killing floor opens onto the refinery highway.
	s.box(-8,8,-610,-555,-0.4,0,asphalt)
	s.node("salt",Vector3(0,0,-610))
	s.chain(["back","salt",_id(-160,-610)])
	# The new shore is reachable from the ferry pier without a jump.
	s.box(20,34,97,186,-1.5,0.015,cement)
	s.node("lake_road",Vector3(27,0,186))
	s.node("lake_pier",Vector3(27,0,68))
	s.chain(["s","lake_pier","lake_road",_id(160,186)])
	_lake_motor_pool(s, asphalt, cement, brick, glass, lamps)
	_viaduct(s,cement,brick,lamps)
	_treeline(s)
	s.vspawns.append({"kind":"bike","pos":Vector3(12,0,-226),"yaw":PI*0.5})
	s.vspawns.append({"kind":"car","pos":Vector3(-15,0,-226),"yaw":PI*0.5})
	var spawn := Marker3D.new()
	spawn.name = "OpenWorldSpawn"
	spawn.position = SPAWN
	s.root.add_child(spawn)
	s.spawns.push_front(SPAWN)
	return {"large":true,"road_only":false,"portal_spot":Vector3(0,0.8,81),
		"open_world_spawn":SPAWN,"county_bounds":BOUNDS,"districts":DISTRICTS,
		"civil_traffic":_traffic(),"void_y":-12.0}

# A roadside refuge north of Fogbound, with working vehicles and a clear exit
# onto Lake Road. The repair bay and stores give the northern shore a reason to visit.
static func _lake_motor_pool(s, asphalt, cement, brick, glass, lamps) -> void:
	var steel = s.m(Color("343a3b"))
	s.box(27,106,202,214,-0.4,0.015,asphalt)
	s.box(64,110,214,251,-0.4,0.02,asphalt)
	s.box(27,33,186,214,-0.4,0.02,asphalt)
	s.node("lake_pool_turn",Vector3(30,0,208))
	s.node("lake_pool",Vector3(82,0,208))
	s.chain(["lake_road","lake_pool_turn","lake_pool"])
	s.vnode("lake_road",Vector3(27,0,186))
	s.vnode("lake_pool_turn",Vector3(30,0,208))
	s.vnode("lake_pool",Vector3(82,0,208))
	s.vchain([_id(160,186),"lake_road","lake_pool_turn","lake_pool"])
	_depot(s,Vector3(88,0,236),"LAKE ROAD MOTOR POOL",brick,steel,glass,lamps,2)
	s.node("lake_pool_bay",Vector3(88,0,236))
	s.chain(["lake_pool","lake_pool_bay"])
	s.pickups.append({"kind":"health","pos":Vector3(82,0.9,236)})
	s.pickups.append({"kind":"ammo","pos":Vector3(94,0.9,236),"fixed":true})
	s.vspawns.append({"kind":"car","pos":Vector3(74,0,218),"yaw":PI})
	s.vspawns.append({"kind":"bike","pos":Vector3(82,0,218),"yaw":PI})

static func _id(x: int,z: int) -> String:
	return "county_%d_%d" % [x,z]

static func _connect(s,a: String,b: String) -> void:
	var ids := [a]
	var p: Vector3 = s.nav[a]
	var q: Vector3 = s.nav[b]
	var count := ceili(p.distance_to(q)/28.0)
	for i in range(1,count):
		var id := a+"_"+b+"_"+str(i)
		var at := p.lerp(q,float(i)/count)
		s.node(id,at)
		s.vnode(id,at)
		ids.append(id)
	ids.append(b)
	s.chain(ids)
	s.vchain(ids)

static func _traffic() -> Dictionary:
	var routes := []
	var crossings := []
	for side in [-1,1]:
		for row in [[160,360,-610,0],[260,460,-270,186],[160,460,-490,-230]]:
			var x0: float = side*row[0]
			var x1: float = side*row[1]
			var z0: float = row[2]
			var z1: float = row[3]
			routes.append(Traffic.lane([Vector3(x0+side*3,0.04,z0+3),Vector3(x1-side*3,0.04,z0+3),
				Vector3(x1-side*3,0.04,z1-3),Vector3(x0+side*3,0.04,z1-3)],8.0))
		for x in STREETS:
			for z in [-490,-270,-230,0]:
				crossings.append([Vector3(x*side,0,z),13.0])
	return {"routes":routes,"crossings":crossings,"cars":32,"speed":13.0,"night":0.86}

static func _blocks(s,d: int,cement,brick,glass,lamps) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 811 + d
	var walls := [surface("building_02.jpg","a1a4ac"),surface("building_04.jpg","b7aba1"),surface("building.jpg","a7aaa4")]
	var steel = s.m(Color("262931"))
	for col in 3:
		var x := d*(210+100*col)
		for i in range(AVENUES.size()-1):
			var lo: int = AVENUES[i]
			var hi: int = AVENUES[i+1]
			var mid := (lo+hi)*0.5
			var gap := hi-lo
			# Pavements and service lanes behind the shopfronts.
			s.box(x-41,x+41,lo+9,hi-9,-0.3,0.08,cement)
			if hi == -100: mid += 7
			if gap < 50:
				# The rail corridor sits immediately behind these blocks.
				_tower(s,x,mid,31,8,rng.randf_range(23,71),walls[(i+col)%3],steel,lamps)
				continue
			if hi == -190: continue
			var yard := lo < -300 or hi == 186
			if not yard:
				shop_row(s,Vector3(x-32,0.08,hi-15),0,4,SHOPS,COLOURS,posmod(i+col+d,9))
				_tower(s,x-17,lo+25,13,11,rng.randf_range(38,89),walls[col],steel,lamps)
				_tower(s,x+17,lo+26,13,12,rng.randf_range(19,51),walls[(col+1)%3],steel,lamps)
				continue
			var shed := Vector3(x,0,hi-23)
			var name: String = ["SALT PACKING","RENDERING","ICE WORKS","LAKE PATROL"][i if i<3 else 3]
			if d > 0: name = ["COUNTY FEED","LIVESTOCK","COLD STORE","MARINA"][i if i<3 else 3]
			_depot(s,shed,name,brick if d<0 else cement,steel,glass,lamps,col+i)
			var entry := "depot_%d_%d" % [x,hi]
			s.node(entry,shed+Vector3(0,0,15))
			s.node(entry+"in",shed)
			s.node(entry+"steps",shed+Vector3(30,0,6))
			s.node(entry+"roof",shed+Vector3(30,7, -14))
			s.chain([_id(d*(160+col*100),hi),entry,entry+"in"])
			s.chain([entry,entry+"steps",entry+"roof"])
			s.pickups.append({"kind":"ammo","pos":shed+Vector3(6,0.9,0),"fixed":true})
			s.spots.append(shed+Vector3(5,7.8,-4))
			if hi == 186: continue
			if (col+i)%2 == 0:
				# Silos, service ladders and obstruction lights over the mill.
				for j in 3:
					var px := x-24+j*21
					var h := 22+5*col
					B.add_box(s.root,"Silo",Vector3(px,h*0.5,lo+28),Vector3(10,h,10),steel).get_child(0).visible = false
					drum(s,Vector3(px,h*0.5,lo+28),7.2,7.2,h,cement)
					for y in [3,h-4,h]: drum(s,Vector3(px,y,lo+28),7.4,7.4,0.4,brick)
					drum(s,Vector3(px,h+1.3,lo+28),0.2,7.3,2.6,steel)
					drum(s,Vector3(px,h+2.7,lo+28),0.3,0.3,0.65,lamps)
			else:
				for j in 4:
					var px := x-34+j*18
					for k in 1+(j+col)%3:
						s.box(px,px+12,lo+18,lo+24,k*3,k*3+3,brick if (k+j)%2 else steel)
					s.box(px,px+12,lo+34,lo+40,0,3,cement)
	# The rail district is dense but leaves a straight walk beneath the line.
	for i in 5:
		var x := d*(186+i*59)
		_tower(s,x,-128,17,13,rng.randf_range(30,83),walls[i%3],steel,lamps)
	# Fences end at a flood shelter and a marked road, not a wall.
	var post := 129*d
	for z in [-10,10]:
		s.box(post-0.22,post+0.22,z-0.2,z+0.2,0,7,steel)
	s.box(post-0.25,post+0.25,-10,10,5,7,steel)
	s.trim(post-0.31,post+0.31,-10,10,5,5.12,lamps)
	signboard(s,"DRY DOCK   /   ST JUDE" if d<0 else "MERCY ROW   /   EASTGATE",Vector3(post-0.29*d,6,0),0.82,Color("ffd693"),-d*PI/2)
	signboard(s,"FOGBOUND   /   FERRY",Vector3(post+0.29*d,6,0),0.84,Color("b5efe0"),d*PI/2)

static func _tower(s,x: float,z: float,w: float,r: float,h: float,wall,steel,lamps) -> void:
	s.box(x-w,x+w,z-r,z+r,0,h,steel)
	for j in ceili(h/13.0):
		var y := 13.0*j
		for d in [-1,1]:
			s.trim(x-w,x+w,z+r*d,z+(r+0.12)*d,y,minf(y+12.85,h),wall)
			s.trim(x+w*d,x+(w+0.12)*d,z-r,z+r,y,minf(y+12.85,h),wall)
			if y+6<h:
				s.trim(x-w*0.78,x-w*0.4,z+(r+0.13)*d,z+(r+0.16)*d,y+4.5,y+5.8,lamps)
	s.box(x-w,x+w,z-r,z+r,h,h+0.36,steel)
	s.box(x-3,x+3,z-3,z+3,h,h+4,steel)
	drum(s,Vector3(x,h+8,z),0.09,0.23,8,steel)
	drum(s,Vector3(x,h+12,z),0.25,0.25,0.48,lamps)

static func _depot(s,p: Vector3,title: String,wall,steel,glass,lamps,style: int) -> void:
	var x := p.x
	var z := p.z
	s.room(x-23,x+23,z-12,z+11,6.6,"s",x,6,wall)
	s.trim(x-23,x+23,z+11,z+11.3,3.8,6.45,steel)
	signboard(s,title,p+Vector3(0,5.1,11.36),1.4,Color("ffcb7c"))
	for side in [-1,1]:
		var c: float = x+side*13
		frame_window(s,c,0.62,z+11,12,2.45,steel,glass)
		s.trim(c-6,c+6,z+11.25,z+11.6,3.3,3.45,lamps)
		s.box(c-6,c+6,z-2,z,0,1.1,steel)
		s.box(c-6,c+6,z-8,z-7,0,3.2,wall)
		for j in 4:
			drum(s,Vector3(c-4+j*2,1.49,z-1),0.29,0.29,0.8,wall)
	Paint.spray(s.root,Paint.piece(style),p+Vector3(0,3,-12.03),Vector3.FORWARD,Vector2(16,5))
	s.flight("Fire escape",p+Vector3(30,0,6),p+Vector3(30,7,-14),4.0,steel)
	s.box(x+19,x+32,z-18,z-14,6.6,7,steel)
	s.box(x+19,x+23,z-14,z-12,6.6,7,steel)
	s.box(x-23,x+18,z-12,z-11.6,7,7.8,steel)
	s.box(x-23,x+23,z+10.6,z+11,7,7.8,steel)
	s.box(x-23,x-22.6,z-12,z+11,7,7.8,steel)
	s.box(x+22.6,x+23,z-12,z+11,7,7.8,steel)

static func _viaduct(s,cement,steel,lamps) -> void:
	s.box(-508,508,TRACK-2,TRACK+2,DECK-2.1,DECK-1.32,cement)
	for x in range(-484,490,40):
		if abs(x)<12 or abs(x)%100 in range(49,72): continue
		s.box(x-0.8,x+0.8,TRACK-1,TRACK+1,0,DECK-2,cement)
		s.trim(x-1,x+1,TRACK+1,TRACK+1.15,5,5.5,lamps)
	for x in STOPS:
		var edge := TRACK+2.02
		s.box(x-28,x+26,edge,TRACK+7,DECK-0.9,DECK,cement)
		s.box(x-28,x-23,TRACK+7,TRACK+11,DECK-0.9,DECK,steel)
		s.flight("County Line",Vector3(x+10,0,TRACK+9),Vector3(x-23,DECK,TRACK+9),4.0,cement)
		s.box(x-26,x-25,TRACK+3,TRACK+4,0,DECK-0.6,cement)
		var id := "stop_"+str(x)
		s.node(id,Vector3(x+10,0,TRACK+9))
		s.node(id+"up",Vector3(x-25,DECK,TRACK+9))
		s.node(id+"board",Vector3(x,DECK,TRACK+4))
		var street := "c_n" if x==-44 else _id(signi(x)*(360 if absi(x)>300 else 260),-190)
		s.chain([street,id,id+"up",id+"board"])
		s.pickups.append({"kind":"health","pos":Vector3(x-8,DECK+0.9,TRACK+4)})
		signboard(s,STOPS[x]+"   /   RAIL",Vector3(x,DECK-0.5,TRACK+7.1),0.61,Color("ffe6aa"))

static func railway(parent,game):
	var cfg: Dictionary = Rail.KICKFLIP.duplicate(true)
	cfg.merge({"name":"county","y":DECK,"z":TRACK,"turn":[-476.0,476.0],"track":[-508.0,508.0],
		"ends":["DRY DOCK","EASTGATE"],"stops":[],"stations":[],"vmax":34.0,"dwell":12.0},true)
	cfg.style.merge({"stripe":Color("9e3921"),"shell":Color("b7ac90"),"wear":0.65,"number":"09","line":"COUNTY LINE",
		"ads":[["KEEP THE GATES SHUT",Color("f99b65")],["LAST FERRY 02 AM",Color("acdfcf")],["PORKATORY",Color("f7c466")]]},true)
	for x in STOPS:
		cfg.stops.append({"x":float(x),"name":STOPS[x],"side":1})
		cfg.stations.append({"x0":x-26,"x1":x+26,"edge":TRACK+2.02,"back":TRACK+7,"side":1,
			"canopy":true,"benches":true,"wall":false,"room":false,"machines_x":x+16,"accent":Color("b54b27"),"sign":Color("ffce76"),"line":"COUNTY LINE"})
	return Rail.install_config(parent,game,cfg)

static func _treeline(s) -> void:
	# Group the forest into independently culled stands. No per-tree process or light.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3812
	var chunks := {}
	for i in 5000:
		var x := rng.randf_range(-605,605)
		var z := rng.randf_range(-781,324)
		if absf(x)<482 and z>-636 and z<209:
			if absf(x)>139 or (z<105 and z>-555) or absf(x)<40 or absf(z-186)<13 or absf(z+610)<13: continue
		var key := Vector2i(floori(x/90),floori(z/90))
		if not chunks.has(key): chunks[key] = []
		var scale := rng.randf_range(0.6,1.6)
		chunks[key].append(Transform3D(Basis(Vector3.UP,x).scaled(Vector3.ONE*scale),Vector3(x,-2.3,z)))
	for stage in 4:
		var crown := CylinderMesh.new()
		crown.radial_segments = 7
		crown.rings = 0
		crown.top_radius = 0.23
		crown.bottom_radius = 0.44 if stage==0 else 5.0-stage*0.7
		crown.height = 11 if stage==0 else 8
		crown.material = s.m(Color("453830") if stage==0 else Color("182d2a") if stage%2 else Color("24382d"))
		for key in chunks:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = crown
			batch.instance_count = chunks[key].size()
			for i in batch.instance_count:
				batch.set_instance_transform(i,chunks[key][i].translated_local(Vector3.UP*(5.5 if stage==0 else 5+stage*3.2)))
			var grove := MultiMeshInstance3D.new()
			grove.multimesh = batch
			grove.visibility_range_end = 260
			grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			s.root.add_child(grove)
