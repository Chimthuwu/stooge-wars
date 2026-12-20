extends "res://vault/streets.gd"
static func build(s) -> Dictionary:
	var tar = surface("Concrete_Barricade_Texture","64717a",6.0)
	var rust = surface("Shed_Corrugated_Texture","ab7961",4.0)
	var tile = surface("Concrete_Floor_Texture","b8ad95",5.0)
	var cold = s.m(Color("84c8be"),0.1,0.6,0.52)
	var amber = s.m(Color("ff933b"),0.1,0.6,1.5)
	var lake = s.m(Color("0b222d"),0.4,0.25)
	s.box(-125,125,-105,86,-4,0,tar)
	s.box(-125,125,86,265,-5,-1,lake)
	bounds(s,125,105,rust)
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
		s.room(x,x+15,33,56,6,"s",x+6,4,tile)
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
	for j in 7:
		s.box(-39+j*9,-36+j*9,-58,-55,0,3,tar)
		s.trim(-39+j*9,-36+j*9,-55,-54.9,1.4,2.7,cold)
	s.spawns = [Vector3(-106,0.2,0),Vector3(100,0.2,0),Vector3(-64,0.2,68),Vector3(35,0.2,68),Vector3(-45,8.5,-79),Vector3(71,8.5,-79)]
	route(s,{"w":Vector3(-106,0,0),"sw":Vector3(-106,0,68),"s":Vector3(0,0,68),"se":Vector3(104,0,68),"e":Vector3(104,0,0),"ne":Vector3(102,0,-79),"a":Vector3(78,8,-79),"b":Vector3(-78,8,-79),"nw":Vector3(-102,0,-79)})
	s.chain(["nw","w"])
	route(s,{"center":Vector3(0,0,0),"arcade":Vector3(-9,0,-36)})
	s.chain(["w","center","e"])
	s.chain(["center","s"])
	route(s,{"entrance":Vector3(-9,0,-12),"crossing":Vector3(-9,0,-42),"alley":Vector3(-9,0,-67)})
	s.chain(["center","entrance","arcade","crossing"])
	route(s,{"ticket":Vector3(67,0,5),"hall":Vector3(67,0,37),"pier":Vector3(67,0,68)})
	s.chain(["center","ticket","e"])
	s.chain(["s","pier","se"])
	_scenery(s,tar,rust,tile,amber)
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
			if x!=91: wire(s,Vector3(x,10.7,z),Vector3(poles[poles.find(x)+1],10.7,z),iron,1.1+z*0.03)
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
		s.trim(x+4,x+8,59,59.42,5.25,5.5,amber if j!=3 else tar)
		s.box(x+1,x+6,35,42,0,0.8,wood)
		s.trim(x+1,x+6,35,36.4,0.8,1.12,tile)
		s.box(x+9,x+14,41,46,0,1.28,rust)
		s.trim(x,x+15,35,35.45,2,4.9,tar)
		frame_window(s,x+9,2,35.5,5,2,iron,cold)
		B.add_detail(s.root,"Pitch",Vector3(x+7.5,7.55,38),Vector3(15.2,0.36,14),rust,Vector3(-0.22,0,0))
		B.add_detail(s.root,"Pitch",Vector3(x+7.5,7.55,51.5),Vector3(15.2,0.36,14),rust,Vector3(0.22,0,0))
		s.trim(x+2,x+3.4,40,41.5,7,11,tar)
		s.trim(x+1.8,x+3.6,39.8,41.7,10.9,11.2,iron)
		if j in [0,2,4]: vehicle(s,["Car_1_R","Van_1","Pick_Up_1"][j/2],Vector3(x+8,0,63),0.18*j)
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
		signboard(s,"NO  SAILINGS",Vector3(x+5,2.1,33.1),0.82,Color("ffa464"))
	for x in range(-110,115,5):
		if x>15 and x<40: continue
		s.trim(x,x+0.35,84,84.35,-1,1.5,iron)
		s.trim(x,x+5,84,84.18,1.1,1.25,iron)
	for i in 25: s.trim(18,36,72+i,72.93+i,0.18,0.22,wood)
	for x in [18,35]:
		for z in [73,80,87,94]:
			s.box(x,x+0.65,z,z+0.65,-1,1.2,tar)
			s.trim(x,x+0.7,z,z+0.7,1.2,1.38,amber)

static func _scenery(s,tar,rust,tile,amber):
	var rng := RandomNumberGenerator.new()
	rng.seed = 8721
	var pine = s.m(Color("142929"))
	var branch = s.m(Color("233733"))
	for i in 220:
		var d := -1 if i%2 else 1
		var x := rng.randf_range(-148,148) if i%4<2 else d*rng.randf_range(118,146)
		var z := d*rng.randf_range(101,124) if i%4<2 else rng.randf_range(-96,96)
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
	for y in [6,13,20,25,33]:
		ring(s,Vector3(-83,y,-50),11.9 if y>=25 else 9.9,0.42,0.45,tar,24)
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
