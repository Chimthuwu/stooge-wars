extends "res://vault/layout.gd"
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
	for d in [-1,1]:
		drum(s,Vector3(22*d,5,55),8,8,10,sea)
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
	s.spots.append_array([Vector3(0,0.8,42),Vector3(145,14.8,-86),Vector3(-145,14.8,-86),Vector3(123,62.8,-20),Vector3(-140,0.8,67)])
	route(s,{"west":Vector3(-244,0,-86),"w1":Vector3(-197,14,-86),"w2":Vector3(-93,14,-86),"w3":Vector3(-46,0,-86),"e3":Vector3(46,0,-86),"e2":Vector3(93,14,-86),"e1":Vector3(197,14,-86),"east":Vector3(244,0,-86)},true)
	s.chain(["-1F","west"])
	s.chain(["east","1F"])
	s.vchain(["-1F","west"])
	s.vchain(["east","1F"])
	return {"portal_spot":Vector3(41,4.8,185)}
