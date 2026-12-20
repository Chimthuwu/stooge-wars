extends "res://vault/layout.gd"
static func build(s) -> Dictionary:
	var tile = s.m(Color("44bdb9"))
	var faded = s.m(Color("e4ded2"))
	var asphalt = s.m(Color("363346"))
	var plum = s.m(Color("812c75"))
	var lime = s.m(Color("dafa35"),0.1,0.8,0.3)
	var flame = s.m(Color("f54931"))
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
	signboard(s,"OFF   THE   DEEP   END",Vector3(82,10,40),3,Color.WHITE)
	s.ramp_x("Launch",Vector3(0,0,55),Vector3(34,12,55),12,lime)
	s.box(34,37,49,61,11,12,lime)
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
		for j in 14:
			var x := -175+j*27
			var h := 13+((j*17)%24)
			s.trim(x,x+23,side*165,side*197,-2,h,plum if j%3==0 else asphalt)
			for y in range(5,h-1,5):
				s.trim(x+2,x+20,side*164.8,side*165,y,y+0.7,flame if j%3 else faded)
		for x in [-134,135]:
			drum(s,Vector3(x,12,side*95),0.28,0.5,24,asphalt)
			for j in 5: s.trim(x-5+j*2,x-3.2+j*2,side*95-1,side*95+1,22,24,lime)
	circuit(s,150,116,asphalt,lime)
	bounds(s,195,160,plum)
	s.spots.append_array([Vector3(-76,16.8,-66),Vector3(-35,-7.2,0),Vector3(77,3.8,59),Vector3(-66,0.8,68),Vector3(80,7.8,-46)])
	route(s,{"rim":Vector3(-105,0,-23),"west":Vector3(-79,-8,-23),"deep":Vector3(14,-8,-23),"exit":Vector3(40,0,-23),"end":Vector3(144,0,-23)})
	s.chain(["-1E","rim"])
	s.chain(["end","1E"])
	return {"portal_spot":Vector3(-4,-7.2,10)}
