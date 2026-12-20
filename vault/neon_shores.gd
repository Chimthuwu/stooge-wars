extends "res://vault/night_city.gd"
static func build(s) -> Dictionary:
	var sea = s.m(Color("124753"),0.32,0.24,0.03)
	var coral = surface("Concrete_Barricade_Texture","76546b",7)
	var sand = surface("Concrete_Floor_Texture","beb2a4",6)
	var glass = surface("Shed_Plate_Texture","293948",5)
	var mint = s.m(Color("10ffdc"),0.12,0.48,0.62)
	var pink = s.m(Color("ff2871"),0.1,0.5,0.52)
	var road = surface("Concrete_Barricade_Texture","343649",7)
	s.box(-340,340,-240,153,-6,0,road)
	s.box(-500,500,153,520,-7,-4,sea)
	for x in range(-290,300,20):
		var end := 165+0.00068*x*x
		s.box(x-10,x+10,153,end,-4,0,coral)
		s.trim(x-10,x+10,end,end+0.3,-1,0,mint)
		for j in 5:
			s.trim(x,x+6+j*2,end+20+j*9,end+20.3+j*9,-4,-3.95,sea if j%2 else mint)
	for d in [-1,1]:
		s.box(d*330,d*332,-240,150,0,4,glass)
		s.box(d*78,d*192,-55,22,15,16,coral)
		s.box(d*90,d*176,-50,7,16,62,glass)
		for y in range(18,63,4):
			s.trim(d*88,d*178,-52,9,y,y+0.6,glass)
			s.trim(d*88,d*178,9,9.3,y,y+0.12,mint if y%3 else pink)
		for x in [84,115,154,187]:
			for z in [-51,18]: drum(s,Vector3(d*x,8,z),1.4,2,16,sand)
		s.ramp_x("Bypass up",Vector3(d*46,0,-86),Vector3(d*93,14,-86),21,road)
		s.box(d*93,d*197,-98,-74,13,14,road)
		s.ramp_x("Bypass down",Vector3(d*244,0,-86),Vector3(d*197,14,-86),21,road)
		for x in range(96,197,22):
			s.box(d*x-1,d*x+1,-95,-79,0,13,glass)
			s.trim(d*x-1.1,d*x+1.1,-95,-79,10,12,pink)
		for i in 4:
			var x: float = d*(75+i*44)
			drum(s,Vector3(x,11,-206),16,38,27,coral)
			drum(s,Vector3(x,47,-206),0.2,2,48,glass)
			for j in 4: drum(s,Vector3(x,40+j*10,-206),1,1,1,pink)
		for i in 10:
			var x: float = d*(38+i*24)
			drum(s,Vector3(x,7,148),0.5,0.9,14,coral)
			for j in 7:
				B.add_detail(s.root,"Frond",Vector3(x,14,148)+Vector3(sin(j),0,cos(j))*3,Vector3(1.7,0.4,7),sea,Vector3(0.3,j,0))
	s.box(-340,340,-240,-239,0,5,coral)
	# Pier and ferry deck with a water gap, plus a beach ramp on both sides.
	s.box(-130,-24,164,213,-4,0,glass)
	s.box(0,112,160,212,-4,4,coral)
	s.ramp_x("Ferry",Vector3(-57,0,193),Vector3(-29,8,193),16,mint)
	s.box(-29,-26,185,201,7,8,mint)
	s.ramp_x("Pier",Vector3(126,0,157),Vector3(110,4,157),10,sand)
	s.box(80,110,151,160,3,4,coral)
	for i in 8:
		B.add_detail(s.root,"Splinter",Vector3(-25,-0.5,174+i*4),Vector3(8,1,1.5),sand,Vector3(0,i*0.1,-i*0.12))
	# Aquarium, pool terrace, service corridor and dance floor.
	for z in [15,72.5]:
		B.add_wall(s.root,"Aquarium","z",z,z+0.5,-44,44,0,12,[{"lo":-10,"hi":10,"top":5}],glass)
	for x in [-44,43.5]: s.box(x,x+0.5,15,73,0,12,glass)
	s.box(-44,44,15,73,12,12.4,glass)
	var tank_water = s.m(Color("1a8b99"),0.12,0.2)
	tank_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tank_water.albedo_color = Color(0.08,0.42,0.52,0.36)
	for d in [-1,1]:
		drum(s,Vector3(22*d,5,55),8,8,10,tank_water)
		for j in 5: ring(s,Vector3(22*d,1+2*j,55),8,0.25,0.15,mint)
		s.box(d*10,d*38,32,33,0,8,coral)
		for j in 6: s.trim(d*(12+j*4),d*(14+j*4),25,28,0,2,sand)
	s.trim(-33,33,24,64,12.4,12.5,sea)
	s.ramp_x("Pool",Vector3(82,0,43),Vector3(44,12.4,43),8,coral)
	signboard(s,"MANTA   /   MARINE",Vector3(0,10,74),4,Color("50ffee"))
	s.room(-185,-111,53,91,11,"s",-148,8,glass)
	for i in 14:
		s.trim(-182+i*5,-178+i*5,54,55,0,3+sin(i)*2+3,pink if i%2 else mint)
	signboard(s,"02 : 45",Vector3(-148,8,92),3,Color("ff5090"))
	s.room(102,146,-37,-3,9,"s",120,10,coral,62)
	B.add_grapple_box(s.root,"Aerial",Vector3(119,77,-6),Vector3(18,1,2),mint)
	signboard(s,"FM  99",Vector3(125,69,-2),4,Color.WHITE)
	for d in [-1,1]:
		for i in 10:
			var px: float = d*(20+i*28)
			s.trim(px,px+0.4,89,109,0,0.05,coral)
			s.trim(px,px+0.4,-145,-133,0,0.05,coral)
		for i in 4:
			var x: float = d*(150+i*26)
			s.box(x-2,x+2,174,229,-4,0,glass)
			s.trim(x-2,x+2,174,229,0,0.1,mint)
			drum(s,Vector3(x+9,-1.9,219),6,4,4,sand).scale.z = 1.8
			drum(s,Vector3(x+9,9,219),0.15,0.28,22,glass)
			for j in 8: s.trim(x+9,x+10+j*0.72,219,219.2,17-j*2,19-j*2,coral if j==5 else sand)
		for j in 12:
			var x: float = d*(92+j*7)
			s.trim(x,x+0.35,7,10,16,62,coral)
		s.trim(d*82,d*191,21,22,15,15.5,mint)
		s.trim(d*84,d*188,21,22,13,15,glass)
		signboard(s,"PACIFIC    /    CONVENTION",Vector3(d*135,14.4,22.2),2.8,Color("6bffee"))
	for i in 7:
		s.trim(-37+i*11,-36+i*11,73,73.6,0,12,coral)
		s.trim(-37+i*11,-27+i*11,73.2,73.6,7,7.25,mint)
	circuit(s,271,121,road,sand)
	_dress(s,sand,glass,mint,pink,coral,sea)
	_quarantine(s,glass,road,mint,pink,sand)
	s.spots.append_array([Vector3(0,0.8,42),Vector3(145,14.8,-86),Vector3(-145,14.8,-86),Vector3(123,62.8,-20),Vector3(-140,0.8,67)])
	route(s,{"west":Vector3(-244,0,-86),"w1":Vector3(-197,14,-86),"w2":Vector3(-93,14,-86),"w3":Vector3(-46,0,-86),"e3":Vector3(46,0,-86),"e2":Vector3(93,14,-86),"e1":Vector3(197,14,-86),"east":Vector3(244,0,-86)},true)
	s.chain(["-1F","west"])
	s.chain(["east","1F"])
	s.vchain(["-1F","west"])
	s.vchain(["east","1F"])
	return {"portal_spot":Vector3(41,4.8,185)}

static func _dress(s,sand,glass,mint,pink,coral,sea):
	var white = s.m(Color("ffe3ae"))
	var iron = s.m(Color("23313d"))
	# Both coastal approaches get pavements, shopfronts and useful silhouettes between the hotels and road.
	road_paint(s,271,121,sand,coral)
	# A continuous pedestrian line links the aquarium, crossing and pier instead of empty sand.
	for z in range(74,165,4):
		if z>108 and z<134: continue
		s.trim(-2.2,2.2,z,z+3.8,0.035,0.055,sand)
	for x in range(-7,8,2): s.trim(x,x+0.8,109,133,0.06,0.075,white)
	var palette := [Color("ff7878"),Color("41c9c1"),Color("ffc45f"),Color("b77bb8"),Color("f4dfbd")]
	shop_row(s,Vector3(-232,0,69),PI/2,9,["TIDE CAFE","SURF REPAIR","MARINA BAR","NEON ARCADE","HOTEL MANTA","FERRY TICKETS"],palette,1)
	shop_row(s,Vector3(247,0,64),PI/2,8,["SUNSET RADIO","24H MOTEL","PACIFIC MART","POOL SUPPLIES","NIGHT SYNTH"],palette,4)
	shop_row(s,Vector3(-76,0,8),0,2,["TIDE CAFE","SURF REPAIR"],palette,1)
	shop_row(s,Vector3(44,0,8),0,2,["PACIFIC MART","FERRY TICKETS"],palette,3)
	for d in [-1,1]:
		for z in [-84,-36,12,60]: street_light(s,d*250,z,Color("10ffdc"))
		for x in [-220,-148,-76,0,76,148,220]: street_light(s,x,d*104,Color("ff2871") if x%3 else Color("10ffdc"))
		for z in [42,-104]: vehicle(s,"Car_1_R" if z>0 else "Van_1",Vector3(d*214,0,z),d*1.5)
		for x in [60,90]:
			var stall_x: float = d*x
			s.box(stall_x-7,stall_x+7,91,99,0,3.6,coral)
			s.trim(stall_x-7.5,stall_x+7.5,90.5,99.5,3.6,4.1,pink if x==60 else mint)
			signboard(s,"SURF CLUB" if x==60 else "TIDE BITES",Vector3(stall_x,2.7,99.3),1.35,Color("ffe3ae"))
			for dx in [-4,3]: s.trim(stall_x+dx,stall_x+dx+1.2,100,103,0,1.8,sand)
		for x in [70,110,190,230]:
			var px: float = d*x
			drum(s,Vector3(px,1.8,137),0.07,0.09,3.6,coral)
			drum(s,Vector3(px,3.7,137),0.15,3.4,0.65,pink if x%2 else mint)
			s.trim(px-2.3,px+2.3,141,145,0.035,0.06,coral if x%2 else sand)
		for i in 4:
			var bx: float = d*(150+i*26)+9
			s.trim(bx-3,bx+3,216,222,0.1,1.25,coral)
			s.trim(bx-2.4,bx+2.4,215.7,216.1,0.65,1.05,glass)
			B.add_detail(s.root,"Sail",Vector3(bx+2.2,10.5,219),Vector3(0.1,10,6.5),sand,Vector3(0,0.15*d,0.08*d))
		for x in [38,96,154,212]:
			var px: float = d*x
			drum(s,Vector3(px,-2.7,174),0.65,0.9,1.8,coral)
			drum(s,Vector3(px,-1.65,174),0.72,0.72,0.3,white)
		for x in [128,164,200]:
			var px: float = d*x
			s.trim(px-3,px+3,24,28,0,0.65,coral)
			s.trim(px-2.6,px+2.6,24.4,27.6,0.65,1.6,sea)
		signboard(s,"HOTEL DRIVE / RECEPTION",Vector3(d*135,4.2,24),2.2,Color("10ffdc"))
	# Aquarium: real exhibits, benches and ceiling strips instead of a bare cylinder in a dark room.
	for d in [-1,1]:
		for i in 12:
			var a := i*2.399
			var p := Vector3(d*22+sin(a)*(3.2+(i%3)),2.3+(i%5)*1.05,55+cos(a)*(3.2+(i%3)))
			var mat = pink if i%4==0 else (mint if i%3 else sand)
			B.add_detail(s.root,"Fish",p,Vector3(0.85,0.3,0.22),mat,Vector3(0,-a,0))
			B.add_detail(s.root,"Tail",p-Vector3(sin(a),0,cos(a))*0.48,Vector3(0.3,0.42,0.28),mat,Vector3(0,-a,0))
		for z in [35,45,65]:
			s.trim(d*10-3,d*10+3,z-1,z+1,0.55,0.75,coral)
			for x in [d*10-2.5,d*10+2.5]: s.trim(x-0.15,x+0.15,z-0.8,z+0.8,0,0.55,iron)
		signboard(s,"TIDEPOOL / LOCAL SPECIES",Vector3(d*22,10.4,64),1.3,Color("10ffdc"))
	for x in range(-36,37,12): s.trim(x-2,x+2,29,66,11.75,11.85,mint)
	signboard(s,"AQUARIUM -> / <- POOL DECK",Vector3(0,8.2,72.8),1.7,Color("ffe3ae"))
	# The after-hours club has an abandoned dance floor, DJ booth and bar.
	for x in range(-180,-114,6):
		for z in range(60,84,6):
			s.trim(x,x+5.86,z,z+5.86,0.035,0.065,pink if posmod((x+z)/6,2)==0 else glass)
	s.trim(-158,-138,55,59,0,1.35,iron)
	s.trim(-157,-139,56,58,1.35,1.65,mint)
	for x in [-179,-117]:
		for y in [1.2,3.5,5.8]:
			s.box(x-1.4,x+1.4,55,58,y-1.2,y+1.2,iron)
			drum(s,Vector3(x,y,58.2),0.75,0.75,0.3,pink,Vector3(PI/2,0,0))
	s.trim(-184,-181,66,86,0,1.3,coral)
	for z in range(68,86,3): drum(s,Vector3(-182.5,1.7,z),0.13,0.13,0.8,mint)
	signboard(s,"AFTER HOURS / SYNTH 02:45",Vector3(-148,8.5,90.8),2.1,Color("ff2871"))
	signboard(s,"FERRY / PIER 03",Vector3(-60,3.2,164),2.0,Color("ffe3ae"))

static func _quarantine(s,glass,road,mint,pink,sand):
	var iron = s.m(Color("162238"))
	var hazard = s.m(Color("ff993c"),0,0.7,0.8)
	var rust = surface("Shed_Corrugated_Texture","b35746",3)
	var pane = surface("building_02.jpg","5494a6",8)
	skyline(s,344,246,true)
	viaduct(s,-156,24,332,[-298,-218,-110,-35,35,110,218,298],mint)
	# Mooring cranes, hotels with occupied rooms, walkable colonnades and service entrances.
	for d in [-1,1]:
		for i in range(10):
			var x: float = d*(92+i*8)
			s.trim(x,x+d*7.85,7,7.18,16,62,pane)
			for y in range(19,60,4):
				if (int(x)+y*7)%13<3: s.trim(x,x+d*3,7.19,7.24,y,y+1.8,hazard if i%3 else mint)
		for z in range(-50,4,8): s.trim(d*176,d*176.2,z,z+7.9,16,62,pane)
		s.box(d*99,d*161,-33,-11,0,15,glass)
		for x in [105,121,137,153]:
			frame_window(s,d*x,1.2,-11,12,7,iron,pane)
			s.trim(d*x-6,d*x+6,-11,-6,9,9.4,mint)
		signboard(s,"HEALTH  SCREENING     /     GATE  07",Vector3(d*130,11,-5.8),2.3,Color("ffc45a"))
		for i in range(4):
			var x: float = d*(103+i*20)
			cargo(s,x,39,rust if i%2 else road,iron,hazard)
			cargo(s,x+d*7,52,glass,iron,mint)
		for z in [-74,-23,26,76]:
			cargo(s,d*302,z,glass,iron,hazard)
			s.box(d*317,d*321,z-6,z+6,0,35,iron)
			truss(s,Vector3(d*319,31,z),Vector3(d*292,44,z),1.1,glass)
			truss(s,Vector3(d*319,31,z),Vector3(d*335,44,z),1.1,glass)
			s.trim(d*284,d*338,z-1,z+1,43,46,rust)
			for dx in [291,295]: s.trim(d*dx,d*dx+0.12,z,z+0.12,24,43,iron)
			s.trim(d*289,d*297,z-1,z+1,23,24,hazard)
		# Radio relays over the coastal road, with a sheltered lane underneath.
		for x in [62,205]:
			var anchor: float = x*d
			for z in [103,139]:
				s.box(anchor-0.7,anchor+0.7,z-1,z+1,0,15,iron)
				s.trim(anchor-0.8,anchor+0.8,z-1.1,z+1.1,2,3,hazard)
			s.box(anchor-1,anchor+1,102,140,14,15,iron)
			for z in range(104,138,4):
				truss(s,Vector3(anchor,15,z),Vector3(anchor,18,z+2),0.26,glass)
				truss(s,Vector3(anchor,18,z+2),Vector3(anchor,15,z+4),0.26,glass)
			s.trim(anchor-0.5,anchor+0.5,103,139,17.8,18,mint)
			s.trim(anchor-1.3,anchor+1.3,111,131,10,14,glass)
			for facing in [-1,1]:
				signboard(s,"PIER  /  CLOSED" if x==62 else "EVAC   >   07",Vector3(anchor+facing*1.4,12,121),1.9,Color("ff915c"),facing*PI/2)
	# Storm wall, lookout tower and a makeshift checkpoint on the pier.
	for x in [9,91]:
		s.box(x-4,x+4,176,180,4,7,rust)
		for z in [165,205]: s.box(x,x+1,z,z+1,4,15,glass)
		s.trim(x-0.45,x+1.45,165,206,14.8,15.2,mint)
	for i in range(10):
		s.trim(i*10,i*10+5,190,190.22,4,4.1,hazard)
	# Upper concourse joins dry land to the aquarium and two hotel observation decks.
	for d in [-1,1]:
		s.box(d*36,d*116,64,71,11.4,12.4,glass)
		s.box(d*108,d*116,19,64,11.4,12.4,glass)
		if d>0:
			s.ramp_x("Hotel service",Vector3(158,0,67),Vector3(116,12.4,67),7,road)
		else:
			var base := Vector3(-103,0,104)
			var top := Vector3(-103,12.4,71)
			B.add_ramp(s.root,"Club stairs",base,top,7,road)
			s.ramps.append({"entry":base,"landing":top})
			signboard(s,"HOTEL   /   WALK",Vector3(-102,14,71.5),1.08,Color("4cffe6"))
		# Canopy ribs frame the exposed crossing.
		for j in range(50,110,18):
			var column: float = j*d
			for z in [64,71]:
				s.trim(column,column+0.34,z,z+0.26,12.4,17,iron)
			s.trim(column,column+0.34,64,71,17,17.32,iron)
			s.trim(column,column+0.36,64.6,70.4,16.85,17,mint)
		# Light wells and painted hazard stripes at each landing.
		for j in range(6):
			var x: float = (44+j*10)*d
			s.trim(x,x+2,67,67.22,12.4,12.46,sand)
		for x in [52,83,111]:
			var p: float = d*x
			s.box(p-0.8,p+0.8,66,68,0,11.4,glass)
			s.trim(p-1,p+1,65.75,68.25,8,9,hazard)
		for z in [64,71]:
			for j in range(47,108,6):
				var x: float = d*j
				if not (d<0 and z==71 and j>=95): s.trim(x,x+0.12,z,z+0.12,12.4,13.8,iron)
				if not (d<0 and z==71 and j>=95): s.trim(x,x+d*6,z,z+0.1,13.7,13.8,mint)
		s.trim(d*46,d*114,71,71.3,11.45,11.68,mint)
		s.spots.append(Vector3(d*88,13.2,67))
		# Gantry above an open checkpoint.
		for j in range(3):
			var x: float = d*(124+j*24)
			s.box(x-6,x+6,83,88,0,4,glass)
			frame_window(s,x,1.25,88,10,1.9,iron,pane)
			s.trim(x-7,x+7,82,90,4,4.34,iron)
			s.trim(x-7,x+7,89.9,90.2,3.8,4,pink)
			signboard(s,"SCAN  /  0"+str(j+1),Vector3(x,3.57,89.7),0.9,Color("fcb065"))
			vehicle(s,"Van_1",Vector3(x+9,0,93),0.37)
	for x in [-32,32]:
		for z in [18,69]:
			s.box(x-0.8,x+0.8,z-0.8,z+0.8,0,12,iron)
			s.trim(x-0.9,x+0.9,z-0.9,z+0.9,8.4,8.6,mint)
	for x in [-35,35]:
		cargo(s,x,87,glass,iron,mint)
		s.box(x-4,x+4,94,96,0,1.4,road)
	route(s,{"gate":Vector3(0,0,88),"fish":Vector3(0,0,43),"rear":Vector3(0,0,0)})
	s.chain(["1B","gate"])
	s.chain(["rear","-1B"])
	route(s,{"clubFoot":Vector3(-103,0,104),"clubTop":Vector3(-103,12.4,67),"cross":Vector3(0,12.4,67),"manta":Vector3(116,12.4,67),"hotelFoot":Vector3(158,0,67),"eastDrop":Vector3(159,0,77),"lane":Vector3(159,0,121)})
	s.node("westDrop",Vector3(-103,0,121))
	s.chain(["1B","westDrop","clubFoot"])
	s.chain(["lane","1B"])
	s.node("deck",Vector3(0,12.4,43))
	s.chain(["cross","deck"])
	s.pickups.append({"kind":"health","pos":Vector3(0,0.8,23)})
