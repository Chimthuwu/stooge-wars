extends "res://vault/layout.gd"
static func build(s) -> Dictionary:
	var tar = s.m(Color("3d4146"))
	var rust = s.m(Color("783e2e"))
	var tile = s.m(Color("b9af97"))
	var cold = s.m(Color("90decb"),0.1,0.6,1.2)
	var amber = s.m(Color("ff933b"),0.1,0.6,1.5)
	var lake = s.m(Color("203640"),0.4,0.25)
	s.box(-125,125,-105,86,-4,0,tar)
	s.box(-125,125,86,265,-5,-1,lake)
	bounds(s,125,105,rust)
	for x in range(-99,100,11):
		s.trim(x,x+6,1,1.25,0,0.04,tile)
		s.trim(x,x+0.65,-85,-73,8,8.2,rust)
	for d in [-1,1]:
		s.ramp_x("Railway",Vector3(d*102,0,-79),Vector3(d*78,8,-79),12,rust)
		s.trim(-78,78,-79+d*2,-78.7+d*2,8,8.4,tar)
		for x in range(-90,91,30):
			var z: int = 15*d
			drum(s,Vector3(x,4,z),0.12,0.26,8,rust)
			drum(s,Vector3(x,8,z),1,1.6,0.65,amber)
			drum(s,Vector3(x,0.04,z),4,4,0.04,tar)
	s.box(-78,78,-85,-73,7,8,tar)
	for x in range(-70,71,20): s.box(x-1,x+1,-84,-74,0,7,rust)
	s.room(-45,32,-61,-24,10,"s",-9,14,rust)
	s.box(-46,33,-24,-16,7,8,tile)
	for i in range(9):
		var x := -43+i*8
		if abs(x+9)<10: continue
		for j in 12: s.trim(x,x+7,-24,-23.8,j*0.5,j*0.5+0.42,tar)
	signboard(s,"LAST CREDIT",Vector3(-8,9,-23),3,Color("f3934f"))
	for x in [-90,-76]:
		for z in [-57,-43]: s.box(x,x+1,z,z+1,0,25,rust)
	drum(s,Vector3(-83,30,-50),12,11,13,tile)
	drum(s,Vector3(-83,39,-50),0.3,14,6,rust)
	signboard(s,"MIST LAKE",Vector3(-83,30,-37),2.7,Color("8b3515"))
	s.room(40,94,19,53,13,"s",67,16,tile)
	for j in 6:
		s.trim(41+j*9,48+j*9,53,53.1,6,11,cold)
	signboard(s,"FERRY   06:20",Vector3(67,12,54),2,Color.WHITE)
	for i in 6:
		var x := -96+i*15
		s.room(x,x+15,33,56,6,"s",x+6,4,tile)
		s.trim(x+10,x+14,56,56.2,2,4,tar)
		signboard(s,str(11+i),Vector3(x+6,4.8,56.2),1,Color.RED)
	s.box(-98,-4,56,63,5.5,6.2,rust)
	signboard(s,"VACANCY",Vector3(-54,9,63),4,Color("ff644e"))
	for j in 6:
		var x := -96+j*15
		s.box(x,x+0.4,62,62.4,0,6,rust)
		s.trim(x+10,x+14,56.2,56.3,2.8,3,tile)
		s.trim(x+11.8,x+12,56.2,56.3,2,4,tile)
		for i in 5: s.trim(x+i*3,x+i*3+0.25,64,72,0,0.05,tile)
	for j in 24:
		var x := -118+j*10
		drum(s,Vector3(x,8,-101),0.2,6,17+sin(j)*8,tar)
		drum(s,Vector3(x,12,138),0.2,8,28+cos(j)*12,tar)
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
	for pt in s.nav.values(): s.spots.append(pt+Vector3.UP*0.8)
	s.spots.append_array([Vector3(65,0.8,35),Vector3(-90,0.8,45),Vector3(0,8.8,-79),Vector3(-42,0.8,0),Vector3(37,0.8,0)])
	return {"large":false,"road_only":false,"portal_spot":Vector3(0,0.8,81)}
