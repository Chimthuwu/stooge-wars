extends "res://vault/streets.gd"
static func build(s, highway := false) -> Dictionary:
	var tar = surface("Concrete_Barricade_Texture","64717a",6.0)
	var rust = surface("Shed_Corrugated_Texture","ab7961",4.0)
	var tile = surface("Concrete_Floor_Texture","b8ad95",5.0)
	var cold = s.m(Color("84c8be"),0.1,0.6,0.52)
	var amber = s.m(Color("ff933b"),0.1,0.6,1.5)
	var lake = s.m(Color("0b222d"),0.4,0.25)
	s.box(-125,125,-105,86,-4,0,tar)
	s.box(-125,125,86,105,-5,-1,lake)
	for d in [] if living or unfenced else [-1,1]:      # the flood fences
		if highway:
			s.box(d*125,d*126,-105,-14,-1,3,rust)
			s.box(d*125,d*126,14,58,-1,3,rust)
			s.box(d*125,d*126,78,105,-1,3,rust)
		else: s.box(d*125,d*126,-105,105,-1,3,rust)
	if living or unfenced: pass
	elif highway:
		s.box(-125,-9,-106,-105,0,3,rust)
		s.box(9,125,-106,-105,0,3,rust)
	else:
		s.box(-125,125,-106,-105,0,3,rust)
	# A net below the surface and low floating booms keep the far shore in view.
	s.box(-125,125,104,105,-2,0.1,tar)
	if not highway: s.trim(-180,180,185,236,-2,1.0,tar)
	for x in range(-120,125,8): drum(s,Vector3(x,0.35,104),0.24,0.65,0.82,rust)
	for x in range(-99,100,11):
		s.trim(x,x+0.65,-85,-73,8,8.2,rust)
	for d in [-1,1]:
		s.ramp_x("Railway",Vector3(d*102,0,-79),Vector3(d*78,8,-79),12,rust)
		s.trim(-78,78,-79+d*2,-78.7+d*2,8,8.4,tar)
		for x in range(-90,91,30):
			var z: int = 15*d
			drum(s,Vector3(x,4,z),0.12,0.26,8,rust)
			drum(s,Vector3(x,8,z),0.4,0.9,0.35,tar)
			drum(s,Vector3(x,7.75,z),0.6,0.36,0.24,amber)
			drum(s,Vector3(x,0.04,z),4,4,0.04,tar)
	s.box(-78,78,-85,-73,7,8,tar)
	for x in range(-70,71,20): s.box(x-1,x+1,-84,-74,0,7,rust)
	for z in [-61,-24]:
		B.add_wall(s.root,"Arcade","z",z,z+0.5,-45,32,0,9,[{"lo":-14,"hi":-4,"top":4.2}],rust)
	for x in [-45,31.5]:
		B.add_wall(s.root,"SideExit","x",x,x+0.5,-61,-24,0,9,[{"lo":-45,"hi":-39,"top":3.6}],tile)
	s.box(-45,32,-61,-23.5,9,10,tar)
	s.box(-46,33,-24,-16,7,8,tile)
	for i in range(9):
		var x := -43+i*8
		if abs(x+9)<10: continue
		for j in 12: s.trim(x,x+7,-23.5,-23.3,j*0.5,j*0.5+0.42,tar)
	_high_street(s,tar,rust,tile,cold,amber)
	for x in [-90,-76]:
		for z in [-57,-43]: s.box(x,x+1,z,z+1,0,25,rust)
	drum(s,Vector3(-83,30,-50),12,11,13,tile)
	drum(s,Vector3(-83,39,-50),0.3,14,6,rust)
	signboard(s,"MIST LAKE",Vector3(-83,30,-37),2.7,Color("8b3515"))
	for z in [19,52.5]:
		B.add_wall(s.root,"Terminal","z",z,z+0.5,40,94,0,12,[{"lo":62,"hi":72,"top":5}],tile)
	for x in [40,93.5]: s.box(x,x+0.5,19,53,0,12,tile)
	s.box(39,95,18,54,12,13,tar)
	for j in 6:
		frame_window(s,44+j*9,5.6,53,6.8,4.6,tar,cold)
	signboard(s,"FERRY   06:20",Vector3(67,12,54),2,Color.WHITE)
	for i in 6:
		var x := -96+i*15
		for z in [33,55.5]:
			var openings := [{"lo":x+4,"hi":x+8,"top":3.2}] if z>50 or i in [1,3,5] else []
			B.add_wall(s.root,"Motel","z",z,z+0.5,x,x+15,0,6,openings,tile)
		for end in [x,x+14.6]:
			B.add_wall(s.root,"Suite","x",end,end+0.4,33,56,0,6,[{"lo":47,"hi":50,"top":3.25}],tile)
		s.box(x,x+15,33,56,5.65,6,tile)
		s.trim(x+10,x+14,56,56.2,2,4,tar)
		signboard(s,str(11+i),Vector3(x+6,4.8,56.2),1,Color.RED)
	s.box(-98,-4,56,63,5.5,6.2,rust)
	_waterfront(s,tar,rust,tile,cold,amber)
	for j in 6:
		var x := -96+j*15
		s.box(x,x+0.4,62,62.4,0,6,rust)
		s.trim(x+10,x+14,56.2,56.3,2.8,3,tile)
		s.trim(x+11.8,x+12,56.2,56.3,2,4,tile)
		for i in 5: s.trim(x+i*3,x+i*3+0.25,64,72,0,0.05,tile)
	for j in 24:
		var x := -118+j*10
		s.trim(x,x+1,85,86,-1,2,rust)
		s.trim(x,x+8,91+j%3*3,92+j%3*3,-1,-0.98,tar)
	for j in 4:
		s.box(20+j*4,21+j*4,72,97,-1,0.1,rust)
	s.box(18,36,72,97,0.1,0.18,rust)
	for j in [0,1,2,4,5,6]:
		s.box(-39+j*9,-36+j*9,-58,-55,0,3,tar)
		s.trim(-39+j*9,-36+j*9,-55,-54.9,1.4,2.7,cold)
	s.spawns = [Vector3(-106,0.2,0),Vector3(100,0.2,0),Vector3(-64,0.2,68),Vector3(35,0.2,68),Vector3(-45,8.5,-79),Vector3(71,8.5,-79)]
	route(s,{"w":Vector3(-106,0,0),"sw":Vector3(-106,0,68),"s":Vector3(0,0,68),"se":Vector3(104,0,68),"e":Vector3(104,0,0),"ne":Vector3(102,0,-79),"a":Vector3(78,8,-79),"b":Vector3(-78,8,-79),"nw":Vector3(-102,0,-79)})
	s.chain(["nw","w"])
	route(s,{"center":Vector3(0,0,0),"arcade":Vector3(-9,0,-36)})
	s.chain(["w","center","e"])
	s.chain(["center","s"])
	route(s,{"rear":Vector3(-30,0,16),"room":Vector3(-30,0,48.5),"porch":Vector3(-30,0,68)})
	s.chain(["center","rear"])
	s.chain(["sw","porch","s"])
	route(s,{"suite":Vector3(-75,0,48.5),"office":Vector3(-75,0,28)})
	s.chain(["suite","room"])
	route(s,{"entrance":Vector3(-9,0,-12),"crossing":Vector3(-9,0,-42),"alley":Vector3(-9,0,-67)})
	s.chain(["center","entrance","arcade","crossing"])
	route(s,{"ticket":Vector3(67,0,5),"hall":Vector3(67,0,37),"pier":Vector3(67,0,68)})
	s.chain(["center","ticket","e"])
	s.chain(["s","pier","se"])
	_scenery(s,tar,rust,tile,amber,highway)
	_station(s,tar,rust,tile,amber,cold)
	for pt in s.nav.values(): s.spots.append(pt+Vector3.UP*0.8)
	s.spots.append_array([Vector3(65,0.8,35),Vector3(-90,0.8,45),Vector3(0,8.8,-79),Vector3(-42,0.8,0),Vector3(37,0.8,0)])
	return {"large":false,"road_only":false,"portal_spot":Vector3(0,0.8,81)}

static func _high_street(s,tar,rust,tile,cold,amber):
	var iron = s.m(Color("19232b"))
	var trim = s.m(Color("9da7a0"))
	var red = s.m(Color("ed291f"),0.1,0.7,1.9)
	var road = surface("stooge_asphalt","ffffff")
	var shutter = surface("Shed_Plate_Texture","8f9ba1",2.5)
	for x in range(-120,120,12):
		for d in [-1,1]:
			s.trim(x,x+12,0,d*10,0,0.025,road)
			s.trim(x,x+12,d*10,d*10.38,0,0.14,tile)
			s.trim(x,x+12,d*10.38,d*14,0,0.09,tar)
			s.trim(x,x+0.08,d*10,d*14,0.09,0.1,iron)
		s.trim(x,x+6,-0.11,0.11,0.026,0.032,s.m(Color("c69136")))
		if x in [-72,24]:
			for j in 12: s.trim(x,x+3,-9+j*1.5,-8.4+j*1.5,0.026,0.035,trim)
	for x in [-100,-58,-30,12,56,91]:
		s.box(x-0.16,x+0.16,-12,-11.6,0,12,rust)
		s.trim(x-0.2,x+0.2,-14,-9.6,10,10.3,iron)
		for z in [-13,-12,-10]:
			drum(s,Vector3(x,10.5,z),0.13,0.16,0.5,tile)
			var poles := [-100,-58,-30,12,56,91]
			if x==-100:
				# Storm damage has severed the span in front of the tank.
				for end in [-100,-58]:
					var offset := 3.0 if end==-100 else -3.0
					wire(s,Vector3(end,10.7,z),Vector3(end+offset,5+(z+13),z+0.6),iron,0.8)
			elif x!=91:
				wire(s,Vector3(x,10.7,z),Vector3(poles[poles.find(x)+1],10.7,z),iron,1.1+z*0.03)
	# Broken marquee, ticket booth and shutter bays.
	s.trim(-46,33,-16.3,-16,5.6,8,iron)
	for y in [5.65,7.8]: s.trim(-46,33,-16.4,-16.3,y,y+0.14,red)
	for x in range(-44,32,4):
		for y in [5.95,7.53]:
			drum(s,Vector3(x,y,-16.45),0.09,0.09,0.13,amber if x%12 else tile,Vector3(PI/2,0,0))
	s.trim(-23,5,-17,-16.5,6,11,shutter)
	signboard(s,"LAST  CREDIT",Vector3(-9,9.1,-15.8),2.65,Color("ff623a"))
	signboard(s,"A R C A D E     /     24 H",Vector3(-9,6.8,-15.8),1.05,Color("ffdc8d"))
	for x in [-43,-35,-26,-16,-2,8,17,29]:
		s.box(x,x+0.48,-18,-17.54,0,7,iron)
		s.trim(x-0.07,x+0.56,-18.1,-17.44,0,1.25,tile)
		s.trim(x-0.1,x+0.58,-18.08,-17.42,1.25,1.5,red)
		s.trim(x-0.1,x+0.6,-23,-18,5.1,5.25,amber)
	for x in [-39,-31,3,13,23]:
		s.trim(x-3,x+3,-23.3,-23.18,0,4.8,shutter)
		for j in 13: s.trim(x-3,x+3,-23.17,-23.1,0.36*j,0.36*j+0.055,iron)
	for x in [-31,-19,4,17]:
		for z in [-51,-33]:
			for j in 4:
				var p := Vector3(x+j*1.65,0,z)
				s.box(p.x,p.x+1.45,z,z+1.6,0,2.55,iron)
				s.trim(p.x+0.1,p.x+1.35,z+1.6,z+1.66,1.05,2.12,cold if j%3==1 else shutter)
				s.trim(p.x,p.x+1.45,z+1.6,z+2.0,0.8,1,red if j%3==2 else tar)
				s.trim(p.x,p.x+1.45,z+1.6,z+1.95,2.25,2.58,amber if j==0 else rust)
	for x in [-33,-9,14]:
		for z in [-56,-42,-30]:
			s.trim(x-2,x+2,z,z+0.34,6.2,6.4,cold)
			for dx in [-2,2]: s.trim(x+dx,x+dx+0.05,z,z+0.05,6.4,9,iron)
	# Closed shops beside a covered bus stop.
	for x in [38,55,72]:
		var h := 7+posmod(x,5)
		s.box(x,x+16,-59,-26,0,h,tile)
		s.trim(x-0.4,x+16.4,-60,-25,h,h+0.6,iron)
		s.trim(x,x+16,-26,-25.5,0,3.7,shutter)
		frame_window(s,x+5,0.85,-25.45,8,2.25,iron,cold if x==55 else tar)
		for j in 4: frame_window(s,x+2+j*4,5,-26,2,1.7,iron,amber if (j+x)%5==0 else tar)
		s.trim(x,x+16,-27,-23,3.85,4.25,rust)
		signboard(s,{38:"BAIT   &   ICE",55:"PHARMACY",72:"VIDEO  RENTAL"}[x],Vector3(x+8,4.56,-22.8),1.2,Color("ffcc81"))
	s.box(-61,-51,13,13.4,0,3.4,shutter)
	s.box(-62,-50,10,14,3.4,3.65,rust)
	for x in [-61,-51]: s.box(x,x+0.15,10,10.16,0,3.4,iron)
	s.box(-59,-53,11.5,12.4,0,0.6,tile)
	for x in [-88,-33,19,47,87]:
		s.box(x-1.8,x+1.8,8,8.85,0,1.08,tile)
		for dx in [-1,0,1]: s.trim(x+dx,x+dx+0.4,7.95,8.9,0.72,0.9,amber)
	vehicle(s,"Van_1",Vector3(-43,0,-6),1.83)
	vehicle(s,"Car_1_R",Vector3(-20,0,6),1.48)
	vehicle(s,"Pick_Up_1",Vector3(20,0,-5),1.12)
	vehicle(s,"Car_1_R",Vector3(76,0,-6),1.58)

static func _waterfront(s,tar,rust,tile,cold,amber):
	var iron = s.m(Color("17202a"))
	var red = s.m(Color("fe3621"),0,0.8,2.4)
	var door = surface("stooge_motel_door","d3c6ab")
	var wood = surface("Pallet-Texture","ac8e65")
	s.trim(-98,-4,62.8,63.14,5.18,6.28,iron)
	s.trim(-98,-4,63.14,63.24,5.9,6.12,red)
	for j in 6:
		var x := -96+j*15
		frame_window(s,x+12,1.35,56.27,4.25,2.9,iron,amber if j in [1,4] else cold)
		for i in range(1,7): s.trim(x+9.85,x+14.15,56.55,56.59,1.3+i*0.4,1.39+i*0.4,iron)
		s.trim(x+3.85,x+4.15,56,56.18,0,3.36,iron)
		s.trim(x+8,x+8.26,56,56.18,0,3.36,iron)
		s.trim(x+4,x+8,56,56.18,3.2,3.4,iron)
		s.trim(x+8,x+10.1,53.5,53.7,0,3.2,door)
		# Former interconnecting suites. Frame both sides of the continuous sightline.
		for end in [x+0.2,x+14.8]:
			for z in [46.88,50.12]: s.trim(end-0.35,end+0.35,z-0.12,z+0.12,0,3.48,wood)
			s.trim(end-0.38,end+0.38,46.75,50.25,3.25,3.53,wood)
			s.trim(end-0.4,end+0.4,47.65,49.35,3.65,4.14,iron)
			signboard(s,"0"+str(j+11),Vector3(end-0.42,3.9,48.5),0.36,Color("ffbf77"),-PI/2)
			signboard(s,"0"+str(j+11),Vector3(end+0.42,3.9,48.5),0.36,Color("ffbf77"),PI/2)
			for start in [33,50]:
				var stop := 47 if start==33 else 56
				s.trim(end-0.29,end+0.29,start,stop,0,1.16,wood)
				s.trim(end-0.33,end+0.33,start,stop,1.14,1.22,iron)
		s.trim(x,x+15,46.6,50.4,0,0.03,rust)
		for z in [46.72,50.18]: s.trim(x,x+15,z,z+0.09,0.03,0.045,tile)
		s.trim(x+6.8,x+8.2,48,48.8,5.25,5.56,iron)
		s.trim(x+7,x+8,48.1,48.7,5.18,5.25,amber if j%2 else cold)
		s.trim(x+9.25,x+12.1,42.2,44.9,1.28,3.23,iron)
		s.trim(x+9.5,x+11.63,44.91,44.95,1.55,2.97,tar)
		for y in [1.75,2.2,2.65]: drum(s,Vector3(x+11.87,y,44.94),0.1,0.1,0.09,tile,Vector3(PI/2,0,0))
		s.trim(x+1,x+3.5,37,41.8,0.8,0.97,red if j==2 else tar)
		s.trim(x+1,x+3.5,36.5,37.45,0.81,1.08,tile)
		s.trim(x+4,x+8,59,59.42,5.25,5.5,amber if j!=3 else tar)
		s.box(x+0.6,x+3.8,35,42,0,0.8,wood)
		s.trim(x+0.6,x+3.8,35,36.4,0.8,1.12,tile)
		s.box(x+9,x+14,41,45,0,1.28,rust)
		s.trim(x+8,x+15,35,35.45,2,4.9,tar)
		frame_window(s,x+9,2,35.5,5,2,iron,cold)
		s.box(x+2,x+3.4,40,41.5,7,11,tar)
		s.trim(x+1.8,x+3.6,39.8,41.7,10.9,11.2,iron)
		if j in [0,2,4]: vehicle(s,["Car_1_R","Van_1","Pick_Up_1"][j/2],Vector3(x+10,0,63),0.18*j)
	# Continuous walkable slopes, with no seams between the six rooms.
	for side in [-1,1]:
		B.add_box(s.root,"Motel pitch",Vector3(-51,7.55,44.75+side*6.75),Vector3(92,0.36,14),rust,Vector3(side*0.22,0,0))
	s.trim(-97,-5,44.48,45.02,9.12,9.3,iron)
	for x in [-68,-50]: s.trim(x,x+0.32,61,61.5,6,13,iron)
	s.trim(-69,-49,61,62,8,13,iron)
	for y in [8.1,12.8]: s.trim(-69,-49,62,62.1,y,y+0.14,red)
	signboard(s,"M I S T   L A K E",Vector3(-59,11.5,62.2),1.66,Color("76eddf"))
	signboard(s,"M O T E L",Vector3(-59,9.42,62.2),1.9,Color("ff593b"))
	for x in [-26,-24]: s.box(x,x+0.25,74,74.4,0,12,iron)
	s.trim(-27,-22.75,74,74.6,4,14,rust)
	signboard(s,"M
O
T
E
L",Vector3(-25,9,74.7),1.43,Color("ffb567"))
	s.trim(-30,-20,74.5,74.9,2.8,4.8,iron)
	signboard(s,"VACANCY",Vector3(-25,3.85,75),1.4,Color("ff4c2b"))
	for x in [47,55,78,86]:
		for z in [27,33,40,46]:
			s.box(x-2.6,x+2.6,z,z+1,0,0.56,wood)
			s.box(x-2.6,x+2.6,z,z+0.2,0.56,1.32,wood)
	s.trim(39,95,53,58,5,5.4,rust)
	for x in range(41,95,8):
		s.box(x,x+0.38,57,57.4,0,5,tar)
		s.trim(x,x+3.5,55,55.5,4.7,5,cold)
	for x in [45,78]:
		s.box(x,x+10,32,33,0,3,iron)
		signboard(s,"SAILING  TODAY" if living else "NO  SAILINGS",Vector3(x+5,2.1,33.1),0.82,Color("ffa464"))
	for x in range(-110,115,5):
		if x>15 and x<40: continue
		s.trim(x,x+0.35,84,84.35,-1,1.5,iron)
		s.trim(x,x+5,84,84.18,1.1,1.25,iron)
	for i in 25: s.trim(18,36,72+i,72.93+i,0.18,0.22,wood)
	for x in [18,35]:
		for z in [73,80,87,94]:
			s.box(x,x+0.65,z,z+0.65,-1,1.2,tar)
			s.trim(x,x+0.7,z,z+0.7,1.2,1.38,amber)

static func _scenery(s,tar,rust,tile,amber,highway):
	var rng := RandomNumberGenerator.new()
	rng.seed = 8721
	var pine = s.m(Color("142929"))
	var branch = s.m(Color("233733"))
	for i in 0 if living else 220:
		var d := -1 if i%2 else 1
		var x := rng.randf_range(-148,148) if i%4<2 else d*rng.randf_range(118,146)
		var z := d*rng.randf_range(101,124) if i%4<2 else rng.randf_range(-96,96)
		if z>86: z+=94
		if highway and (absf(z)<17 or absf(z-68)<14 or z>110 or (z < -88 and absf(x)<15)): continue
		# The houses stand here (fogbound_works.gd): keep the branches out of their rooms.
		if i%4>=2 and z>6 and z<60 and absf(x)<132: x = d*(132+absf(x)*0.05)
		var h := rng.randf_range(10,32)
		drum(s,Vector3(x,h/2,z),0.13,0.67,h,rust)
		for j in 5:
			var tree = drum(s,Vector3(x,h*(0.24+j*0.16),z),0.1,(6-j)*h*0.04,h*0.37,pine if j%2 else branch)
			tree.mesh.radial_segments = 7
			tree.rotation.y = rng.randf_range(0,PI)
			tree.rotation.z = rng.randf_range(-0.14,0.14)
		if i%7==0:
			for j in 12:
				var a := j*2.4
				var arm := Vector3(sin(a),0,cos(a))
				var stem := Vector3(x,h*(0.24+j*0.043),z)
				var limb = B.add_detail(s.root,"Bough",stem+arm*h*0.085,Vector3(0.9,0.68,h*0.21),pine)
				limb.rotation = Vector3(0.3,a,0)
	for z in [-55,-34]:
		for x in [-112,-65]:
			s.box(x-5,x+5,z-4,z+4,0,4,tile)
			s.trim(x-5.5,x+5.5,z-4.5,z+4.5,4,4.4,rust)
			frame_window(s,x-2,1,z+4,4,2,tar,amber)
	for x in [-93,-56,-18,39,92]:
		for i in 3:
			var p := Vector3(x+i*1.4,0.65,12)
			var barrel = B.add_box(s.root,"Barrel",p,Vector3(1,1.3,1),rust)
			barrel.get_child(0).free()
			drum(s,p,0.57,0.57,1.3,rust)
			for h in [-0.46,0.46]: drum(s,p+Vector3.UP*h,0.6,0.6,0.1,tar)
	for y in [6,13,20,23.6,33]:
		ring(s,Vector3(-83,y,-50),11.9 if y>=23 else 9.9,0.42,0.45,tar,24)
	for x in [-90,-76]:
		for j in 3:
			for d in [-1,1]:
				B.add_detail(s.root,"Crossbrace",Vector3(x+0.5,4+j*7,-49.5),Vector3(0.4,0.4,16),tar,Vector3(d*0.46,0,0))
	drum(s,Vector3(-83,43,-50),0.5,0.6,1,amber)
	for z in [-81,-77]: s.trim(-78,78,z,z+0.18,8,8.13,tar)
	for x in range(-76,77,2): s.trim(x,x+0.28,-82,-76,8,8.05,rust)
	for x in [-54,11,45]:
		s.box(x-9,x+9,-72,-69,0,3.7,rust)
		for j in range(-8,9,2): s.trim(x+j,x+j+0.1,-69,-68.9,0,3.8,tar)
	for x in [-77,-39,17,78]:
		s.box(x-3,x+3,22,25,0,2.45,rust)
		s.trim(x-3.3,x+3.3,21.7,25.3,2.45,2.68,tar)

static func _station(s,tar,rust,tile,amber,cold):
	var metal = s.m(Color("17212a"))
	var red = s.m(Color("d73224"),0,0.8,0.85)
	var boards = surface("Pallet-Texture","88765b")
	# Outbound gate. Walk up the outside stairs to the signal box, then
	# cross the covered link to the old ferry terminal roof.
	s.box(7,20,36,55,6,6.5,tar)
	B.add_ramp(s.root,"Signal box",Vector3(11,0,14),Vector3(11,6.5,36),6,tile)
	s.ramps.append({"entry":Vector3(11,0,14),"landing":Vector3(11,6.5,36)})
	s.ramp_x("Ferry roof",Vector3(20,6.5,44),Vector3(39,13,44),6,tile)
	for x in [7.4,19]:
		for z in [37,54]: s.box(x-0.38,x+0.38,z-0.38,z+0.38,0,6,metal)
		s.box(x-0.28,x+0.28,46,55,6.5,11,rust)
	s.box(7,20,54.5,55,6.5,11,rust)
	s.box(6,21,45,56,11,11.45,metal)
	frame_window(s,13.5,7.6,55,10,2.5,metal,amber)
	s.box(8,19,50,51,6.5,7.8,metal)
	signboard(s,"SIGNAL   06",Vector3(13.5,6.9,55.2),1.05,Color("fff3bd"))
	s.spots.append(Vector3(13,7.3,47))
	s.spots.append(Vector3(59,13.8,43))
	s.pickups.append({"kind":"health","pos":Vector3(13,0.8,49)})
	route(s,{"base":Vector3(11,0,14),"steps":Vector3(11,6.5,36),"radio":Vector3(20,6.5,44),"roofEdge":Vector3(39,13,44),"roof":Vector3(65,13,44)})
	# Cross the motel rooms through their adjoining doors.
	s.node("door",Vector3(-15,0,48.5))
	s.chain(["room","door"])
	s.chain(["center","base"])
	for x in [52,79]:
		s.box(x,x+6,23,30,13,15.5,rust)
		for j in 5: s.trim(x+0.5,x+5.5,30,30.14,13.2+j*0.38,13.35+j*0.38,metal)
	for z in [20,51]: s.trim(43,93,z,z+0.2,13,13.44,metal)
	for i in 12:
		var h := i*1.6
		for d in [-1,1]:
			s.trim(85+d-0.1,85+d+0.1,37,37.25,13+h,14.6+h,metal)
			B.add_detail(s.root,"Antenna",Vector3(85,13.8+h,37.1),Vector3(2.55,0.09,0.09),metal,Vector3(0,0,d*0.67))
	drum(s,Vector3(85,33,37),0.2,0.52,1.8,red)
	B.add_grapple_box(s.root,"Array",Vector3(85,30,37),Vector3(6,0.45,1),metal)
	# One surviving timber walkway, two abandoned customs sheds.
	for x in [51,85]:
		s.box(x-5,x+5,75,82,0,3.7,rust)
		s.trim(x-6,x+6,74,83,3.7,4.05,metal)
		frame_window(s,x,1.1,74.5,6,1.7,metal,cold)
		for j in [-3,0,3]: s.trim(x+j,x+j+0.08,74.5,75,0,3.7,tile)
		signboard(s,"BAG DROP" if x==51 else "CUSTOMS",Vector3(x,3.17,73.8),0.92,Color("9edfbd"),PI)
		frame_window(s,x,1.2,82,7,1.7,metal,cold)
	for x in [18,35]:
		for z in [78,93]:
			s.trim(x,x+0.23,z,z+0.23,0,5.3,metal)
			s.trim(x-0.35,x+0.58,z-0.36,z+0.55,5,5.4,amber)
	for i in range(5):
		var x := 2+i*2
		s.box(x,x+1.9,87,89,-1,0.2,boards)
		s.trim(x,x+1.9,88,88.8,0.2,0.3,red if i==1 else metal)
	# A derelict inspection lane guides arrivals past the pier, leaving the centre open.
	for x in [40,57,76,94]:
		s.box(x,x+0.25,60,60.25,0,5.9,metal)
		s.trim(x-0.25,x+0.5,59.72,60.48,5.8,6.12,cold)
		for i in 3:
			s.trim(x-0.9,x+0.9,59.9,60.35,0.6+i*0.87,1.34+i*0.87,boards)
		s.trim(x-1,x+1,60.35,60.48,2.68,3.03,red)
	for x in [40,76]:
		for j in 8:
			s.trim(x+j*2,x+1.5+j*2,60,60.45,4.45,4.85,red if j%2 else tile)
	for i in 3:
		var x := 5+i*4
		for z in [61,65]: s.box(x,x+1.8,z,z+1.9,0,1.65,boards)
		if i==1: s.box(x,x+1.8,61,62.9,1.65,3.3,boards)
	for d in [-1,1]:
		var x: float = 28+d*8
		for z in [76,91]:
			s.box(x-0.16,x+0.16,z,z+0.32,0,5.8,metal)
			s.trim(x-0.24,x+0.24,z-0.04,z+0.36,5,5.76,red)
		wire(s,Vector3(x,5,76),Vector3(x,5,91),metal,1.5)
		for j in 7:
			var p := Vector3(x,4.85-1.5*sin(PI*j/6),76+j*2.5)
			drum(s,p,0.17,0.18,0.43,amber)
	for x in [8,19]:
		for z in [40,53]:
			B.add_detail(s.root,"Brace",Vector3(x,5,z),Vector3(0.26,4.4,0.26),metal,Vector3(0.75,0,0))
	for i in 4:
		var x := 9+i*3
		s.trim(x,x+2.5,50,50.7,7.8,8.8,metal)
		for j in [0,1]: s.trim(x+0.16+j*1.15,x+1.1+j*1.15,49.97,50.1,7.92,8.64,cold if (i+j)%3 else red)
	for x in [-94,-64,-34]:
		for j in 3:
			s.trim(x+j*0.72,x+0.4+j*0.72,56.65,57,1,1.6,red if j==1 else boards)
		s.box(x,x+2,57.1,58.4,0,0.74,boards)
	# Signal lines sag between the terminal, boathouse and weather mast.
	for z in [46,52]:
		wire(s,Vector3(19,11.4,z),Vector3(46,16,z),metal,2)
		s.trim(46,46.15,z,z+0.15,13,16,metal)
	for x in [20.2,38.7]:
		s.trim(x,x+0.2,40.9,41.1,0,5.8,metal)
	for z in [41,47]:
		B.add_detail(s.root,"Stringer",Vector3(29.5,9.03,z),Vector3(20.1,0.45,0.36),metal,Vector3(0,0,0.33))
		B.add_detail(s.root,"Guide",Vector3(29.5,10.94,z),Vector3(20.1,0.13,0.15),amber,Vector3(0,0,0.33))
		for i in 6:
			var y := 6.3+1.3*i
			s.trim(20+i*3.8,20.1+i*3.8,z-0.12,z+0.12,y-0.5,y+1.45,metal)
	wire(s,Vector3(-76,23.6,-42),Vector3(-58,10,-12),metal,3)
	wire(s,Vector3(-58,10,-12),Vector3(-51,13,61),metal,4)
	for x in [7.25,19.25]:
		s.trim(x,x+0.19,35.96,55,6.5,6.78,red)
		s.trim(x,x+0.19,46,55,10.4,10.62,cold)
	# Weather station beside the western tower.
	for x in [-100,-68]:
		drum(s,Vector3(x,5,-19),2.8,2.8,10,rust)
		for h in [1,8,10]: drum(s,Vector3(x,h,-19),2.95,2.95,0.36,metal)
		s.box(x-1.95,x+1.95,-20.95,-17.05,0,10,metal)
		s.trim(x-3,x+3,-16.4,-16.1,3,5,metal)
		signboard(s,"WATER  /  06",Vector3(x,4,-16),0.83,Color("e0d2ad"))
	for x in range(-108,-55,4):
		if -89<x and x<-79: continue
		s.trim(x,x+0.2,-28,-27.8,0,2.4,metal)
		for y in [1,1.85]: s.trim(x,x+4,-28,-27.9,y,y+0.13,rust)
