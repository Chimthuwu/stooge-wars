extends "res://vault/layout.gd"

static func build(s) -> Dictionary:
	var moss = s.m(Color("79ba42"))
	var turf = s.m(Color("99cf4d"))
	var dirt = s.m(Color("ae6336"))
	var gold = s.m(Color("ffb128"),0.4,0.38,0.18)
	var teal = s.m(Color("107d9d"))
	var red = s.m(Color("d43e30"))
	var cream = s.m(Color("fff1bb"))
	s.box(-105,105,-90,90,-3,0,moss)
	bounds(s,105,90,dirt)
	for i in range(-10,11):
		var x := i*10
		var z := 32+sin(i*0.5)*5
		s.trim(x-5,x+5,z-6,z+6,0,0.06,teal)
		for side in [-1,1]:
			var p := Vector3(x,0,side*(71+cos(i)*5))
			drum(s,p+Vector3.UP*2,0.6,1,5,dirt)
			drum(s,p+Vector3.UP*6,2.5,4,5,turf)
			for j in 3: drum(s,p+Vector3(j-1,6,3.4),0.55,0.35,1,red)
	# Hollow terraced hill around the brass clock room.
	for d in [-1,1]:
		for i in 5:
			var x: float = d*(16+i*3)
			s.box(x-2,x+2,-31,6,0,11-i*2,dirt)
			s.box(x-2,x+2,-31,6,11-i*2,12-i*2,turf)
		for j in 5:
			drum(s,Vector3(d*10,4,-5-j*5),1.3,1.3,8,gold)
	s.box(-16,16,-31,6,11,12,turf)
	for i in 12:
		var a := TAU*i/12
		B.add_detail(s.root,"Clock",Vector3(sin(a)*4,5+cos(a)*4,-24),Vector3(1,1.8,1),gold,Vector3(0,0,-a))
	drum(s,Vector3(0,5,-24),4,4,0.6,teal,Vector3(PI/2,0,0))
	s.ramp_x("Orchard",Vector3(-76,0,19),Vector3(-48,9,19),10,dirt)
	s.box(-48,48,13,25,8,9,turf)
	s.box(38,50,-18,14,8,9,turf)
	s.ramp_x("Switchback",Vector3(38,9,-12),Vector3(12,18,-12),10,dirt)
	s.box(-13,12,-19,-5,17,18,cream)
	s.box(-12,12,-5,19,17,18,turf)
	for x in [-24,0,24]:
		s.box(x-6,x+6,12,24,17,18,gold)
		s.box(x-6,x+6,12,24,18,18.1,turf)
		for d in [-1,1]: s.box(x+d*5-0.3,x+d*5+0.3,17,19,18,27,red)
		s.box(x-6,x+6,17,19,27,28,red)
		drum(s,Vector3(x,24,18),1.7,3.2,5,gold)
		drum(s,Vector3(x,21.5,18),3.6,3.6,0.6,gold)
		drum(s,Vector3(x,21,18),0.5,0.6,1,dirt)
		drum(s,Vector3(x,18.2,13.7),1.7,1.7,0.15,teal)
	s.box(-24,24,16,20,17,18,cream)
	drum(s,Vector3(0,23,-15),6,8,10,red)
	drum(s,Vector3(0,31,-15),0.3,10,7,teal)
	drum(s,Vector3(0,25,-7),3,2,10,cream,Vector3(PI/2,0,0))
	s.box(-9,9,-40,-19,17,18,cream)
	B.add_grapple_box(s.root,"Weather vane",Vector3(0,36,-15),Vector3(7,1,1),gold)
	for i in 23:
		var a := i*0.28
		var x := sin(a)*(67+i)
		var z := cos(a)*(54+i*0.25)
		drum(s,Vector3(x,0.06,z),4,4,0.1,dirt)
		drum(s,Vector3(x,3,z),0.5,0.8,6,dirt)
		drum(s,Vector3(x,8,z),2,4,6,turf)
		drum(s,Vector3(x,11,z),0.3,2.8,4,moss)
		for j in 3: drum(s,Vector3(x+sin(j*2)*3.4,7,z+cos(j*2)*3.4),0.6,0.5,1,red)
	for i in 30:
		var a := TAU*i/30
		var p := Vector3(125*sin(a),0,112*cos(a))
		drum(s,p,5,22,34+cos(i)*22,teal if i%2 else moss)
		drum(s,p+Vector3.UP*(17+cos(i)*11),0,7,8,cream)
	for x in [-24,0,24]:
		for j in 3: ring(s,Vector3(x,22+j*1.9,18),3.3-j*0.55,0.22,0.28,dirt,16)
		drum(s,Vector3(x,16.2,18),6.5,2,3,dirt)
	for x in range(-40,46,14):
		s.box(x,x+1.4,17,20,0,8,dirt)
	s.spawns = [Vector3(-85,0.2,19),Vector3(78,0.2,-19),Vector3(0,0.2,52),Vector3(-50,0.2,-44),Vector3(50,0.2,48),Vector3(0,0.2,-55)]
	route(s,{"a":Vector3(-76,0,19),"b":Vector3(-48,9,19),"c":Vector3(44,9,19),"d":Vector3(44,9,-12),"e":Vector3(38,9,-12),"f":Vector3(12,18,-12),"g":Vector3(0,18,0),"h":Vector3(0,18,18)})
	route(s,{"i":Vector3(-76,0,-52),"j":Vector3(0,0,-52),"k":Vector3(78,0,-52),"l":Vector3(78,0,52),"m":Vector3(0,0,52),"n":Vector3(-76,0,52)})
	s.chain(["n","a","i"])
	s.node("core",Vector3(0,0,0))
	s.chain(["m","core"])
	for pos in s.nav.values(): s.spots.append(pos+Vector3.UP*0.8)
	s.pickups = [{"pos":Vector3(0,0.8,33),"kind":"health"}]
	var pads := []
	for x in [-24,0]:
		pads.append({"pos":Vector3(x,18.1,13.7),"target_deck":Vector3(x+24,18.1,13.7),"impulse":19.6,"radius":1.45})
	return {"large":false,"road_only":false,"portal_spot":Vector3(0,18.8,-33),"jump_pads":pads}
