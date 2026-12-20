extends "res://vault/night_city.gd"
static func build(s) -> Dictionary:
	var tile = surface("Concrete_Floor_Texture","518587",4.0)
	var faded = surface("Concrete_Barricade_Texture","a89f8b",4)
	var asphalt = surface("Concrete_Floor_Texture","585863",6)
	var plum = surface("Shed_Corrugated_Texture","854034",3)
	var lime = s.m(Color("dcb652"),0.1,0.8,0.18)
	var flame = surface("Shed_Plate_Texture","9b5439",4)
	# The basin and the open drain share a floor. Both lips are continuous slopes.
	s.box(-195,195,-160,-35,-11,0,asphalt)
	s.box(-195,195,35,160,-11,0,asphalt)
	s.box(-195,-105,-35,35,-11,0,asphalt)
	s.box(40,195,-35,35,-11,0,asphalt)
	s.box(-105,40,-35,35,-11,-8,tile)
	for d in [-1,1]:
		var lip := -105 if d<0 else 40
		var base: float = lip-d*26
		s.ramp_x("Pool access",Vector3(base,-8,-23),Vector3(lip,0,-23),20,faded)
		for i in 12:
			var u := i/12.0
			var v := (i+1)/12.0
			var p := Vector3(lerpf(base,lip,u),-8+8*u*u,11)
			var q := Vector3(lerpf(base,lip,v),-8+8*v*v,11)
			var angle := atan((q.y-p.y)/(q.x-p.x))
			var n := Vector3(-sin(angle),cos(angle),0)
			B.add_box(s.root,"Transition",(p+q)*0.5-n*0.25,Vector3(p.distance_to(q)+0.04,0.5,48),faded if i==11 else tile,Vector3(0,0,angle))
		for z in [-28,-17,-6,5,16,27]:
			s.trim(-79,14,z,z+0.45,-8,-7.95,faded)
	for j in 5:
		drum(s,Vector3(-56+j*12,-5,-34),4.5,4.5,2,asphalt,Vector3(PI/2,0,0))
		for i in range(-4,5,2):
			s.trim(-56+j*12+i,-55.8+j*12+i,-33,-32.8,-8,-1,faded)
	# Decks above the parking lanes.
	for floor in [8,16]:
		s.box(-108,-34,-94,-51,floor-1,floor,faded) if floor==8 else s.box(-108,-58,-94,-51,floor-1,floor,faded)
		for x in [-105,-74,-37]:
			for z in [-90,-54]:
				s.box(x-1,x+1,z-1,z+1,floor-8,floor,faded)
				s.trim(x-1.1,x+1.1,z-1.1,z+1.1,floor-5,floor-4,flame)
		s.trim(-108,-34,-51,-50.7,floor-0.9,floor-0.15,lime)
	s.ramp_x("Garage",Vector3(-10,0,-63),Vector3(-34,8,-63),13,plum)
	s.ramp_x("Upper deck",Vector3(-37,8,-81),Vector3(-58,16,-81),10,plum)

	s.room(-99,-43,49,89,7,"s",-70,14,tile)
	for i in 10:
		var x := -95+5*i
		s.trim(x,x+4.5,50,53,0,6,plum if i%2 else flame)
		s.trim(x+1,x+3,53,53.1,4,4.5,faded)
	s.box(55,110,36,70,0,3,plum)
	s.ramp_x("Stage",Vector3(43,0,53),Vector3(55,3,53),12,flame)
	for x in [57,108]:
		s.box(x-1,x+1,37,40,3,14,asphalt)
		for j in 3:
			s.box(x-3,x+3,63,68,3+j*3,6+j*3,asphalt)
			drum(s,Vector3(x,4.5+j*3,68.3),1.35,1.35,0.5,plum,Vector3(PI/2,0,0))
	s.box(52,113,34,71,13,14,flame)
	s.box(58,106,38,39,3,13,asphalt)
	for i in 20:
		s.trim(60+i*2.2,61+i*2.2,39,39.2,3,5+sin(i*2.3)*3+3,lime)
	signboard(s,"DEEP END",Vector3(79,12.2,42),2.6,Color.WHITE)
	s.ramp_x("Launch",Vector3(0,0,55),Vector3(34,12,55),12,faded)
	s.box(34,37,49,61,11,12,plum)
	for j in 6:
		s.box(58+j*9,65+j*9,79,80,0,1.2,faded)
	s.room(50,108,-89,-52,9,"s",76,14,plum)
	s.box(51,102,-51,-43,6,7,flame)
	s.ramp_x("Screen walk",Vector3(123,0,-47),Vector3(102,7,-47),7,faded)
	for i in 9:
		var x := 51+i*6
		s.trim(x,x+5,-52,-51.8,1,6,faded if i%2 else flame)
		signboard(s,["X","03","BASS"][i%3],Vector3(x+2,4,-51.5),1.6,Color("342363"))
	signboard(s,"SHRED // REPEAT",Vector3(82,8,-51.5),3.5,Color("baed00"))
	for x in [-65,-38,-11]:
		s.box(x-1,x+1,36,39,0,10,plum)
		s.box(x-2,x+2,24,39,9,10,lime)
	# Highlight skating lines with worn stripes, repeated advert panels and a crowd rail.
	for j in 12:
		var x := -97+j*12
		s.trim(x,x+0.21,-117,-100,0.04,0.08,faded)
		s.trim(x,x+0.21,92,104,0.04,0.08,faded)
		s.trim(x,x+0.25,-35,35,-7.99,-7.94,faded)
	for j in 8:
		var x := -105+j*14
		s.box(x,x+0.4,-40,-39,0,7,asphalt)
		s.trim(x,x+12,-40,-39.6,2,7,faded if j%2 else plum)
		signboard(s,["LATE PASS","98.2 FM","NO DIVING","REPLAY"][j%4],Vector3(x+6,4.4,-39.4),1.8,Color("ec4849") if j%2 else Color.WHITE)
		for k in 4:
			B.add_detail(s.root,"Tag",Vector3(x+1+k,2.9,-39.3),Vector3(0.4,2,0.1),lime,Vector3(0,0,0.45 if k%2 else -0.45))
	for side in [-1,1]:
		for x in [-134,135]:
			drum(s,Vector3(x,12,side*95),0.28,0.5,24,asphalt)
			for j in 5: s.trim(x-5+j*2,x-3.2+j*2,side*95-1,side*95+1,22,24,lime)
	circuit(s,150,116,asphalt,lime)
	bounds(s,195,160,plum)
	_dress(s,faded,tile,plum,lime,flame)
	_spillway(s,faded,plum,lime)
	s.spots.append_array([Vector3(-76,16.8,-66),Vector3(-35,-7.2,0),Vector3(77,3.8,59),Vector3(-66,0.8,68),Vector3(80,7.8,-46)])
	route(s,{"rim":Vector3(-105,0,-23),"west":Vector3(-79,-8,-23),"deep":Vector3(14,-8,-23),"exit":Vector3(40,0,-23),"end":Vector3(144,0,-23)})
	s.chain(["-1E","rim"])
	s.chain(["end","1E"])
	return {"portal_spot":Vector3(-4,-7.2,10)}

static func _dress(s,faded,tile,plum,lime,flame):
	var iron = s.m(Color("242737"))
	var white = s.m(Color("f3eddc"))
	# The outer circuit reads as a real municipal street before the player reaches the pool.
	road_paint(s,150,116,faded,lime)
	var palette := [Color("ef596f"),Color("42c9bc"),Color("f0b94a"),Color("9463b5"),Color("e7dfcf")]
	shop_row(s,Vector3(-166,0,96),PI/2,11,["GRIND SUPPLY","VHS REPLAY","TATTOO","SODA STOP","SKATE REPAIR","LATE PASS"],palette,0)
	shop_row(s,Vector3(166,0,-96),-PI/2,11,["LOCALS ONLY","BASS 03","NO DIVING","VIDEO CLUB","POOL CAFE","98.2 FM"],palette,3)
	shop_row(s,Vector3(-2,0,-47),0,4,["GRIND SUPPLY","VHS REPLAY","SODA STOP","SKATE REPAIR"],palette,2)
	shop_row(s,Vector3(-128,0,-18),PI/2,4,["LATE PASS","TATTOO","VIDEO CLUB","POOL CAFE"],palette,1)
	for d in [-1,1]:
		for z in [-82,-34,14,62]: street_light(s,d*135,z,Color("dafa35"))
		for x in [-112,-56,0,56,112]: street_light(s,x,d*101,Color("f54931"))
	# Garage: stall paint, parked cars, level markers and a roof sign visible over the pool.
	for level in [8,16]:
		for x in range(-101,-37,13):
			for z in [-88,-68]:
				s.trim(x-5,x+5,z,z+0.16,level+0.035,level+0.055,faded)
		signboard(s,"P / 0"+str(level/8)+"  /  ROOF",Vector3(-72,level+2.2,-50.4),2.4,Color("dafa35"))
	vehicle(s,"Car_1_R",Vector3(-91,8,-77),0.12)
	vehicle(s,"Van_1",Vector3(-67,8,-66),-0.08)
	vehicle(s,"Pick_Up_1",Vector3(-83,16,-75),0.1)
	vehicle(s,"Car_1_R",Vector3(128,0,86),1.4)
	vehicle(s,"Van_1",Vector3(-128,0,-86),1.7)
	# Pool hardware and readable depth notices; all sit clear of the two rideable transitions.
	signboard(s,"DEEP END / 3.8 M",Vector3(-31,-2.8,-34.2),1.8,Color("f3eddc"))
	signboard(s,"NO RUNNING",Vector3(-31,-2.4,34.2),1.5,Color("dafa35"),PI)
	for x in [-99,34]:
		for dx in [-0.45,0.45]:
			drum(s,Vector3(x+dx,-4.2,25),0.075,0.075,7.6,iron)
		s.trim(x-0.55,x+0.55,24.6,25.4,-0.55,-0.42,iron)
		s.trim(x-0.55,x+0.55,25,29,-7.6,-7.48,iron)
	drum(s,Vector3(-34,-7.93,10),2.1,2.1,0.06,iron)
	for i in 8:
		s.trim(-35.4+i*0.4,-35.2+i*0.4,8.4,11.6,-7.88,-7.84,faded)
	for z in [-24,24]:
		s.trim(-119,-111,z-1.2,z+1.2,0.75,0.95,faded)
		for x in [-118,-112]: s.trim(x,x+0.35,z-1,z+1,0,0.75,iron)
	# A side rail and bench make the basin read as a skate place, not a swimming pool.
	s.trim(-48,-18,19.7,20.3,-6.55,-6.4,iron)
	for x in [-46,-32,-20]: s.trim(x,x+0.25,19.8,20.2,-8,-6.55,iron)

static func _spillway(s,concrete,rust,ochre):
	var light = s.m(Color("ff7125"),0,0.8,1.3)
	var warning = s.m(Color("dcee72"),0,1,0.9)
	var iron = s.m(Color("212529"))
	var skin = surface("Shed_Plate_Texture","76554c",2.5)
	skyline(s,200,168,false)
	viaduct(s,92,23,182,[-126,-81,-19,27,72,119],light)
	# Pump station above the drain. Keep the bowl and the stage jump open.
	for x in [-61,-37,-13]:
		s.box(x-7,x+7,-36,-34,0,8,concrete)
		drum(s,Vector3(x,5,-33.75),5.2,5.2,1.1,iron,Vector3(PI/2,0,0))
		for j in 16:
			var a := TAU*j/16
			B.add_detail(s.root,"Flange",Vector3(x+5.4*sin(a),5+5.4*cos(a),-33),Vector3(1.96,0.76,0.9),rust,Vector3(0,0,-a))
		for j in range(-4,5):
			s.trim(x+j,x+j+0.13,-32.9,-32.65,1,9,iron)
		for dx in [-6,6]: s.trim(x+dx-0.15,x+dx+0.15,-33.6,-33.3,1,8,light)
		drum(s,Vector3(x,15,-35),2.3,2.7,15,skin)
		for y in [10,18,21]: drum(s,Vector3(x,y,-35),2.9,2.9,0.47,ochre)
		s.trim(x-4,x+4,-35,-31,11,13,iron)
		signboard(s,"OUTFALL  0"+str(1+(x+61)/24),Vector3(x,12,-30.9),1.03,Color("ffbb63"))
	# Service pipes follow the old spillway. The line down the centre remains free.
	for z in [-31.2,32.7]:
		for y in [-6.7,-5.5]:
			drum(s,Vector3(-32,y,z),0.48,0.48,90,rust,Vector3(0,0,PI/2))
			for x in range(-74,12,7): drum(s,Vector3(x,y,z),0.62,0.62,0.35,iron,Vector3(0,0,PI/2))
	for x in [-62,-37,-13]:
		for d in [-1,1]:
			wire(s,Vector3(x,20,-35),Vector3(x+d*10,3,-34),iron,2)
	for d in [-1,1]:
		for x in range(-120,115,26):
			s.box(x,x+1.3,d*146,d*146+1.3,0,12,iron)
			s.trim(x-1,x+2,d*146-0.1,d*146+1.4,9,10,light)
			wire(s,Vector3(x,11,d*146),Vector3(x+26,11,d*146),iron,1.7)
	for x in [56,108]:
		for dx in [-1.2,1.2]: s.trim(x+dx,x+dx+0.3,69,69.35,3,18,iron)
		for i in 7:
			truss(s,Vector3(x-1,3+i*2,69),Vector3(x+1,5+i*2,69),0.22,iron)
			truss(s,Vector3(x+1,3+i*2,69),Vector3(x-1,5+i*2,69),0.22,iron)
		for y in [6,10,14,17]: drum(s,Vector3(x, y,69.5),0.58,0.58,0.3,light,Vector3(PI/2,0,0))
	s.trim(54,110,69,70,13,14.4,iron)
	for x in range(58,107,3): s.trim(x,x+1.9,70,70.1,13.4,13.7,warning)
	for x in [48,112]:
		for z in [79,85]: cargo(s,x,z,rust,iron,warning)
	for x in [-107,-34,22,87]:
		cargo(s,x,-139,skin,iron,light)
		cargo(s,x+7,141,rust,iron,light)
		vehicle(s,"Van_1",Vector3(x-6,0,135),0.26)
	for x in [-101,-73,-45]:
		frame_window(s,x+3,1.2,89,5,3,iron,warning)
		s.trim(x,x+18,89,92,5,5.35,iron)
	signboard(s,"LOCKERS    /    03",Vector3(-70,5.9,89.5),1.25,Color("ffe583"))
	for x in range(-118,119,39):
		s.box(x-1,x+1,97,99,0,1.5,concrete)
	# Access from the changing rooms to a spectator walk above the basin.
	s.ramp_x("Bleachers",Vector3(-36,0,82),Vector3(-12,7,82),6,concrete)
	s.box(-12,-4,39,85,6.4,7,concrete)
	s.box(-40,-4,38,44,6.4,7,concrete)
	for x in [-39,-18,-6]: s.box(x,x+0.8,40,41,0,6.4,iron)
	s.spots.append(Vector3(-28,7.8,41))
	for x in [-98,-80,-62,-44]:
		s.trim(x,x+10,48,48.5,0.8,4.45,skin)
		signboard(s,"DEEP  END" if x==-80 else "S W I M",Vector3(x+5,2.4,47.8),1.1,Color("eff1cb"),PI)
	for z in [97,-99]:
		for x in [-93,-62,30,98]:
			s.box(x,x+6,z,z+2,0,1.25,concrete)
			for j in 4:
				s.trim(x+j*1.5,x+0.8+j*1.5,z-0.07,z+2.07,0.82,1.1,ochre)
	# The closed pool becomes a second infantry line into the garages.
	s.ramp_x("Upper concourse",Vector3(-5,0,-93),Vector3(-31,8,-93),6,concrete)
	s.box(-37,-31,-96,-89,7,8,concrete)
	s.pickups.append({"kind":"health","pos":Vector3(-89,8.8,-63)})
