extends "res://vault/streets.gd"
static func build(s) -> Dictionary:
	var sea = s.m(Color("148b99"),0.32,0.24,0.16)
	var coral = s.m(Color("fc9574"))
	var sand = s.m(Color("fed391"))
	var glass = s.m(Color("233751"),0.38)
	var mint = s.m(Color("10ffdc"),0.12,0.48,1.4)
	var pink = s.m(Color("ff2871"),0.1,0.5,1.1)
	var road = s.m(Color("454053"))
	s.box(-340,340,-240,153,-6,0,sand)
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
			s.trim(d*88,d*178,-52,9,y,y+0.6,sand)
			s.trim(d*88,d*178,9,9.3,y,y+0.24,mint if y%3 else pink)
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
	s.room(-44,44,15,73,12,"s",0,20,glass)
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
			var h := 24+(i*37)%52
			s.trim(px,px+19,-246,-215,0,h,glass)
			for y in range(6,h-1,6):
				s.trim(px+1,px+18,-215,-214.6,y,y+1,mint if i%2 else pink)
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
	shop_row(s,Vector3(-232,0,-100),PI/2,9,["TIDE CAFE","SURF REPAIR","MARINA BAR","NEON ARCADE","HOTEL MANTA","FERRY TICKETS"],palette,1)
	shop_row(s,Vector3(232,0,-20),-PI/2,5,["SUNSET RADIO","24H MOTEL","PACIFIC MART","POOL SUPPLIES","NIGHT SYNTH"],palette,4)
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
	# The after-hours club has a readable dance floor, DJ booth, bar and low-poly crowd.
	for x in range(-180,-114,6):
		for z in range(60,84,6):
			s.trim(x,x+5.86,z,z+5.86,0.035,0.065,pink if posmod((x+z)/6,2)==0 else glass)
	s.trim(-158,-138,55,59,0,1.35,iron)
	s.trim(-157,-139,56,58,1.35,1.65,mint)
	for x in [-179,-117]:
		for y in [1.2,3.5,5.8]:
			s.box(x-1.4,x+1.4,55,58,y-1.2,y+1.2,iron)
			drum(s,Vector3(x,y,58.2),0.75,0.75,0.3,pink,Vector3(PI/2,0,0))
	for i in 7:
		var p := Vector3(-174+i*8.3,1.05,70+(i%2)*6)
		B.add_detail(s.root,"Dancer",p,Vector3(0.68,1.2,0.48),s.m(palette[i%palette.size()]))
		B.add_detail(s.root,"DancerHead",p+Vector3.UP*0.85,Vector3(0.5,0.5,0.5),sand)
		B.add_detail(s.root,"DancerArm",p+Vector3(0.46,0.6,0),Vector3(0.2,1.0,0.2),mint,Vector3(0,0,-0.6 if i%2 else 0.6))
	s.trim(-184,-181,66,86,0,1.3,coral)
	for z in range(68,86,3): drum(s,Vector3(-182.5,1.7,z),0.13,0.13,0.8,mint)
	signboard(s,"AFTER HOURS / SYNTH 02:45",Vector3(-148,8.5,90.8),2.1,Color("ff2871"))
	signboard(s,"FERRY / PIER 03",Vector3(-60,3.2,164),2.0,Color("ffe3ae"))
