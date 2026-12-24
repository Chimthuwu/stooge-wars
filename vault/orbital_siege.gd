extends RefCounted
const B = preload("res://arena_builder.gd")
const Site = preload("res://arena_site.gd")

static func build(s) -> Dictionary:
	var iron = s.m(Color("263348"), 0.48)
	var deck = B.quake_material("floor",Color("c2dbff"))
	var ice = s.m(Color("5f6e79"), 0.28)
	var copper = B.quake_material("brick",Color("ffab70"))
	var amber = s.m(Color("ff8a24"), 0.2, 0.5, 0.75)
	var blue = s.m(Color("1f9fc4"), 0.2, 0.5, 0.6)
	# Two concourses flanking a recessed cable trench.
	for side in [-1,1]:
		s.box(-81,81,side*10,side*68,-2,0,deck)
		s.box(side*30,side*81,-10,10,-2,0,deck)
		s.ramp_x("Trench",Vector3(side*14,-6,0),Vector3(side*30,0,0),10,iron)
		for x in range(-80,81,8):
			s.trim(x,x+0.09,side*10,side*68,0,0.025,iron)
		for z in range(12,67,8):
			s.trim(-81,81,side*z,side*z+0.08,0,0.02,iron)
		s.trim(-80,80,side*10,side*10.4,0,0.07,blue)
		for i in 6:
			var x: float = side*(36+i*7)
			var h: float = 10 + (i*7)%15
			var z: float = 18 + (i%3)*6
			s.box(x-1,x+1,z-5,z+5,0,h,iron)
			for y in range(2,int(h),3):
				s.trim(x-1.08,x+1.08,z-5.1,z+5.1,y,y+0.25,amber)
		for z in [-54,46]:
			s.box(side*43,side*68,z-7,z+7,6,7,ice)
			for x in [44,67]:
				s.box(side*x-1,side*x+1,z-7,z+7,0,6,iron)
			s.trim(side*43,side*68,z+7,z+7.1,6,6.5,blue)
	s.box(-30,30,-10,10,-8,-6,iron)
	for x in range(-28,29,4):
		s.trim(x,x+0.22,-9,9,-6,-5.94,amber)
	# Broadcast hall, freight shaft on the west and maintenance ramp on the east.
	s.box(-20,20,-50,-22,7,8,copper)
	s.ramp_x("Gallery",Vector3(44,0,-35),Vector3(20,8,-35),16,deck)
	for z in [-43,-27]:
		var roll := Vector3(0,0,-atan(1.0/3.0))
		B.add_box(s.root,"Gallery rail",Vector3(32,5,z),Vector3(25.3,2.6,0.5),iron,roll)
		B.add_detail(s.root,"Guide",Vector3(32,6.35,z),Vector3(25.3,0.16,0.5),amber,roll)
	for x in [-19,-10,10,19]:
		s.box(x-0.7,x+0.7,-46,-44,0,8,iron)
		s.box(x-0.6,x+0.6,-24,-23,0,8,copper)
		s.trim(x-0.3,x+0.3,-23,-22.9,1,7,blue)
	for x in [-7,7]:
		s.box(x-0.6,x+0.6,-27,-25,8,25,iron)
		s.trim(x-0.4,x+0.4,-25,-24.8,10,25,amber)
	s.box(-29,-20,-41,-29,13,14,copper)
	for z in [-40,-30]:
		s.box(-29,-28,z-0.4,z+0.4,0,13,iron)
		s.trim(-28,-27.9,z-0.3,z+0.3,0,13,amber)
	Site.Facade.new(s.root,Vector3(0,5,-22)).sign_text("RELAY   /   09",Vector3.ZERO,1.6,Color("ffbb60"))
	Site.Facade.new(s.root,Vector3(-24,12,-28.9)).sign_text("FREIGHT",Vector3.ZERO,1.1,Color.WHITE)
	B.add_detail_cylinder(s.root,"Pad",Vector3(0,0.08,-14),2.4,2.4,0.15,blue)
	# Suspended relay, hookable crossbar and a staggered array of vanes.
	B.add_grapple_box(s.root,"RelayHook",Vector3(0,37,0),Vector3(74,2,4),iron)
	for x in [-36,36]:
		s.box(x-1,x+1,-2,2,0,38,copper)
		s.trim(x-0.4,x+0.4,2,2.1,1,37,blue)
	for i in 40:
		var a := TAU*i/40.0
		var p := Vector3(sin(a),cos(a),0)
		B.add_detail(s.root,"Vane", Vector3(0,23,0)+p*12,Vector3(1.7,4 if i%2 else 6,3),copper if i%2 else iron,Vector3(0,0,-a))
		B.add_detail(s.root,"Arc",Vector3(0,23,1.65)+p*10,Vector3(1.4,0.6,0.5),blue,Vector3(0,0,-a))
	B.add_detail_cylinder(s.root,"Back",Vector3(0,23,0),11,11,2,iron,Vector3(PI/2,0,0))
	for x in [-20,20]:
		s.box(x-2,x+2,23,32,0,5,copper)
	s.box(-16,16,43,58,5,6,ice)
	for x in [-14,14]:
		s.box(x-1,x+1,43,58,0,5,ice)
	B.add_detail_cylinder(s.root,"Dome",Vector3(0,10,50),6,12,8,ice)
	B.add_detail_cylinder(s.root,"Band",Vector3(0,10,50),9,9.5,0.6,blue)
	# Windowed baffles frame the iris from the hall.
	for side in [-1,1]:
		for z in [-45,-25]:
			s.box(side*16-0.6,side*16+0.6,z-0.6,z+0.6,8,16,iron)
		s.box(side*15,side*17,-45,-23,16,17,copper)
		s.box(side*10,side*16,-24,-23,8,10,iron)
		s.box(side*10,side*16,-24,-23,14,16,copper)
		s.trim(side*10,side*16,-24.1,-22.9,13.7,14,blue)
		for i in 12:
			var x: float = side*(82+i*4)
			var z: float = -80+i*13
			var y: float = -22+sin(i*3.7)*18
			B.add_detail(s.root,"Satellite",Vector3(x,y,z),Vector3(2,48,2),iron)
			B.add_detail(s.root,"Beacon",Vector3(x,y+24,z),Vector3(1,1,1),amber)
			for j in 4:
				B.add_detail(s.root,"Solar",Vector3(x,y+10-j*4,z),Vector3(2.4,2.8,9),deck)
	# A cantilever beside the relay. Health sits in the shadow of the arm.
	s.box(20,28,-31,-7,7,8,copper)
	s.box(20,28,-9,-4,7,8,deck)
	for side in [-1,1]:
		for i in 4:
			var z := -46+i*7
			s.box(side*18-1,side*18+1,z,z+1,8,17,copper)
			s.trim(side*18-1.1,side*18+1.1,z-0.1,z+1.1,15,15.25,blue)
		s.box(side*10,side*20,-50,-22,17,18,iron)
		s.box(side*9,side*20,-50,-49,8,17,copper)
		s.box(side*9,side*20,-25,-23,15,17,copper)
		for i in 6:
			s.trim(side*11,side*17,-49,-48.8,10+i,10.2+i,amber)
		# Ribbed observatory drum with a clear central entrance.
		for j in 7:
			var a: float = side*(0.42+j*0.38)
			var p := Vector3(13*sin(a),2.5,50-10*cos(a))
			B.add_box(s.root,"Pillar",p,Vector3(1,5,1),ice)
			B.add_detail(s.root,"Rib",p+Vector3.UP*5,Vector3(0.65,5,0.65),iron)
		for j in 5:
			B.add_detail(s.root,"Sheared fin",Vector3(side*(42+j*7),17+j%3,24+j%3*6),Vector3(1,9,9),copper,Vector3(0,0,side*(0.16+j*0.11)))
	B.add_detail_cylinder(s.root,"Lens",Vector3(0,13,43),2,2.7,14,iron,Vector3(1.1,0,0))
	B.add_detail_cylinder(s.root,"Glass",Vector3(0,16.3,49.4),1.9,1.9,0.5,blue,Vector3(1.1,0,0))
	s.spawns = [Vector3(0,0.2,40),Vector3(0,0.2,-56),Vector3(-55,0.2,-36),Vector3(55,0.2,-36),Vector3(-30,0.2,36),Vector3(30,0.2,36)]
	s.spots = [Vector3(0,8.8,-30),Vector3(0,0.8,24),Vector3(-45,0.8,0),Vector3(45,0.8,0)]
	for x in [-64,-26,26,64]:
		for z in [-12,14,56]:
			s.spots.append(Vector3(x,0.8,z))
	s.spots.append(Vector3(0,-5.2,6))
	s.pickups = [{"pos":Vector3(24,8.8,-6),"kind":"sniper"},{"pos":Vector3(24,-5.2,-6),"kind":"health"},{"pos":Vector3(0,-5.2,0),"kind":"health"}]
	s.nav = {"west":Vector3(-48,0,0),"east":Vector3(48,0,0),"nw":Vector3(-48,0,-35),"ne":Vector3(44,0,-35),"sw":Vector3(-48,0,12),"se":Vector3(48,0,12),"south":Vector3(0,0,12),"dome":Vector3(0,0,40),"north":Vector3(0,0,-35),"detour":Vector3(10,0,-18),"base":Vector3(44,0,-18),"top":Vector3(20,8,-35),"high":Vector3(0,8,-35),"low":Vector3(0,-6,0),"a":Vector3(-14,-6,0),"b":Vector3(14,-6,0),"c":Vector3(-30,0,0),"d":Vector3(30,0,0)}
	s.chain(["west","nw","north","detour","base","ne","east","se","south","sw","west"])
	s.chain(["south","dome"])
	s.chain(["ne","top","high"])
	s.chain(["c","a","low","b","d"])
	s.chain(["c","sw"])
	s.chain(["d","se"])
	return {"portal_spot":Vector3(-10,8.8,-36),"large":false,"road_only":false,"jump_pads":[{"pos":Vector3(0,0,-14),"target_deck":Vector3(0,8,-32),"impulse":18.0}]}
