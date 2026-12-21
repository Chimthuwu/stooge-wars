extends RefCounted

const B=preload("res://arena_builder.gd")
const Site=preload("res://arena_site.gd")
var site
var r
var stone
var thatch
var dark
var wood
var red
var aqua
var gold
var lamp
var ivory
var ink

func build(s,t):
	site=s
	s.root.set_meta("grain",t.grain)
	r=Node3D.new()
	s.root.add_child(r)
	stone=skin("b9a887",t)
	thatch=skin("c4934e",t)
	wood=skin("874225",t)
	dark=skin("29413f",t)
	red=skin("bc3620",t)
	ivory=s.m(Color("fbecc6"))
	ink=s.m(Color("132224"))
	gold=s.m(Color("edaa31"))
	aqua=s.m(Color("2fd7c0"),.3,.4,1.3)
	lamp=s.m(Color("ff9e30"),.1,.5,3.)
	landmark("MainGate")
	gates()
	landmark("VisitorCenter")
	centre()
	landmark("TyrannosaurPaddock")
	fence(420,-65,111,10,"01   /   TYRANNOSAUR")
	landmark("RaptorPen")
	fence(-320,0,31,7,"04   /   RAPTORS")
	landmark("EastDock")
	coast()
	landmark("MaintenanceTunnel")
	passages()
	landmark("TourStation")
	var p=Vector3(-29,32,42)
	roof(p+Vector3.UP*5,11,5)
	for i in 8:
		var radial=Vector3.RIGHT.rotated(Vector3.UP,(i+.5)*PI/4)
		var q=p+radial*9
		box(q+Vector3.UP*2.5,Vector3(.4,5,.4),wood,true)
		tube(q+Vector3.UP*.4,.4,.53,.9,stone)
		tube(q+Vector3.UP*3.55,.34,.34,.16,lamp)
		rod(q+Vector3.UP*3.7,p+radial*6+Vector3.UP*5,.24,wood)
		rod(q+Vector3.UP*4.7,p+radial.rotated(Vector3.UP,PI/4)*9+Vector3.UP*4.7,.31,dark)
	tube(p+Vector3.DOWN*.09,9.8,10,.28,stone)
	sign_at(p+Vector3(0,4,9),"ISLAND TOURS",.95)
	for d in [-1,1]:
		# Ticket counter, departure board and waiting seats flank the through aisle.
		var counter=p+Vector3(d*4.8,.6,2)
		box(counter,Vector3(4,1.15,1.2),wood,true)
		box(counter+Vector3.UP*.61,Vector3(4.35,.13,1.45),gold)
		box(counter+Vector3(0,1.,0),Vector3(.94,.72,.34),dark)
		box(counter+Vector3(0,1.,.18),Vector3(.73,.44,.03),aqua)
		sign_at(counter+Vector3(0,2.,.1),"01  VALLEY" if d<0 else "02  EAST DOCK",.45)
		for j in 3:
			var seat=p+Vector3(d*5,.54,-1.4-j*1.72)
			box(seat,Vector3(3,.25,.7),wood,true)
			box(seat+Vector3(0,.46,-.3),Vector3(3,.7,.14),dark)
			for k in [-1,1]:
				box(seat+Vector3(k,-.23,0),Vector3(.14,.53,.55),ink)
	landmark("EmergencyBunker")
	p=Vector3(-56,32,29)
	for d in [-1,1]:
		box(p+Vector3(5*d,2,0),Vector3(.6,5,13),stone,true)
	box(p+Vector3.UP*4.6,Vector3(11,.7,14),stone,true)
	for side in [-1,1]:
		var wall=p+Vector3(4.4*side,0,0)
		box(wall+Vector3.UP*2.6,Vector3(.82,.36,13.4),red)
		for j in [-5,0,5]:
			box(wall+Vector3(0,2.1,j),Vector3(.94,4.2,.56),dark,true)
			box(wall+Vector3(0,3.6,j),Vector3(1,.22,.65),lamp)
		for j in 4:
			var locker=wall+Vector3(-.19*side,1.,j-3.9)
			box(locker,Vector3(.89,2,.92),ink,true)
			box(locker-Vector3.RIGHT*side*.46,Vector3(.05,1.9,.85),dark)
			for k in 3:
				box(locker+Vector3(-side*.51,.57+k*.09,0),Vector3(.04,.04,.57),gold)
		var jamb=p+Vector3(side*3.7,2,6.5)
		box(jamb,Vector3(2.65,4.5,.8),dark,true)
		for k in 7:
			box(jamb+Vector3(0,k*.48-1.55,.43),Vector3(1.95,.19,.1),ink)
		box(jamb+Vector3(-side*1.24,.12,.46),Vector3(.13,3.9,.12),lamp)
		for j in [-3,3]:
			box(p+Vector3(side*1.8,4.19,j),Vector3(.19,.14,3),lamp)
	box(p+Vector3(0,3.94,6.58),Vector3(5,.78,.67),dark,true)
	box(p+Vector3(0,4.95,0),Vector3(10,.17,13),dark)
	for i in 3:
		tube(p+Vector3(-3.5+i*1.32,5.32,-2),.46,.46,.76,ink)
		tube(p+Vector3(-3.5+i*1.32,5.77,-2),.64,.64,.17,dark)
	rod(p+Vector3(4,4,4),p+Vector3(4,9,4),.14,dark)
	tube(p+Vector3(4,9,4),.17,.17,.42,lamp)
	sign_at(p+Vector3(0,3.7,7),"SHELTER   02",.55)
	var containment=preload("containment.gd").new()
	s.root.add_child(containment)
	containment.build(self,t)
	Site.join_static(r)
	return containment

func landmark(label):
	Site.join_static(r)
	r=Node3D.new()
	r.name=label
	site.root.add_child(r)

func skin(hex,_t):
	var m=StandardMaterial3D.new()
	var assets={"b9a887":"sandstone_blocks_05","c4934e":"reed_roof_04","874225":"weathered_brown_planks","29413f":"blue_metal_plate","bc3620":"weathered_brown_planks"}
	m.albedo_color=Color(hex).lightened(.19) if hex!="bc3620" else Color("fa5423")
	m.albedo_texture=load("res://jurassic/"+assets[hex]+".jpg")
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE*.18 if hex!="c4934e" else Vector3(.2,.16,.2)
	return m

func box(p,size,m,solid=false,yaw=0.):
	if solid: return B.add_box(r,"Structure",p,size,m,Vector3(0,yaw,0))
	return B.add_detail(r,"Trim",p,size,m,Vector3(0,yaw,0))

func tube(p,a,b,h,m):
	return B.add_detail_cylinder(r,"Ring",p,a,b,h,m)

func rod(a,b,w,m):
	var v=b-a
	if v.length_squared()<.00001: return
	var piece=box((a+b)/2,Vector3(w,w,v.length()),m)
	piece.basis=Basis.looking_at(v,Vector3.RIGHT if abs(v.normalized().y)>.99 else Vector3.UP)

func sign_at(p,text,height,yaw=0.):
	var f=Site.Facade.new(r,p,yaw)
	f.panel(0,0,0,height*(text.length()*.61+1),height*1.65,.23,dark)
	f.panel(0,-height*.77,.14,height*(text.length()*.61+1),height*.095,.06,gold)
	f.sign_text(text,Vector3(0,0,.14),height,Color("fff1ba"))

func flight(a,b,w):
	B.add_stairs(r,"Flight",a,b,w,stone)
	site.stairs.append({"entry":a,"landing":b})

func gates():
	var c=Vector3(0,32,180)
	for side in [-1,1]:
		var p=c+Vector3.RIGHT*side*9
		for i in 12:
			box(p+Vector3.UP*(i*1.42+.69),Vector3(5-i*.18,1.39,6-i*.22),stone,true)
		for y in [2,9,15,17]:
			box(p+Vector3.UP*y,Vector3(5.3-y*.09,.48,6.15-y*.1),dark)
		for y in [4,8,12,16]:
			var q=p+Vector3(0,y,3.2-y*.052)
			tube(q,.84,.3,1.2,ink)
			tube(q+Vector3.UP*1.15,.04,.61,1.65,lamp)
			var light=OmniLight3D.new()
			light.position=q+Vector3.UP
			light.light_color=Color("ff8622")
			light.omni_range=6
			r.add_child(light)
		for j in 9:
			box(c+Vector3(side*(6.55+j*.15),6,-j*.75),Vector3(.42,12-j*.23,.72),wood,true,-side*.2)
		for y in [1,5,10]:
			box(c+Vector3(side*7.2,y,-3),Vector3(.64,.48,7),ink,false,-side*.2)
		for j in 16:
			box(c+Vector3(side*(12+j),2.8,0),Vector3(.95,6+sin(j),.6),wood,true)
	box(c+Vector3.UP*13,Vector3(18,2.8,2),red,true)
	sign_at(c+Vector3(0,13,1.14),"JURASSIC ISLAND",1.68)
	sign_at(c+Vector3(0,13,-1.14),"LIFE FINDS A WAY",1.4,PI)
	sign_at(Vector3(-10,35,77),"WEST FALLS   /   EAST DOCK",.79)

func roof(p,radius,height):
	for i in 8:
		var a=i/8.
		var b=(i+1)/8.
		tube(p+Vector3.UP*(a+.0625)*height,radius*(1.-b*.91),radius*(1.-a*.91)+.64,height/8.+.07,thatch)
		tube(p+Vector3.UP*(a*height-.07),radius*(1.-a*.91)+.58,radius*(1.-a*.91)+.58,.18,wood)
	tube(p+Vector3.UP*(height+1),.12,2,3,dark)
	for j in 24:
		rod(p+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/24)*radius,p+Vector3.UP*height,.21,wood)

func centre():
	var c=Vector3(0,33.2,0)
	box(c+Vector3.DOWN*.64,Vector3(88,1.28,48),stone,true)
	for d in [-1,1]:
		flight(Vector3(0,32,30*d),Vector3(0,33.2,24*d),14)
		for i in 5:
			box(c+Vector3(0,.02,d*(6+i*3)),Vector3(10,.045,2.96),red)
	roof(c+Vector3.UP*10,24,13)
	for j in 32:
		var yaw=j*TAU/32
		var dir=Vector3.BACK.rotated(Vector3.UP,yaw)
		var p=c+dir*20
		tube(p+Vector3.UP*5,.39,.66,10,wood)
		for y in [.4,6,9.5]:
			tube(p+Vector3.UP*y,.69,.72,.35,gold)
		if j%8 in [0,1,7]: continue
		box(p+Vector3.UP*2,Vector3(4.05,4,.48),stone,true,yaw)
		box(p+Vector3.UP*8,Vector3(4.05,.5,.48),dark,false,yaw)
		if j%8 in [2,3,4,5,6]:
			box(c+dir*17+Vector3.UP*5,Vector3(3.7,.36,6),wood,true,yaw)
			for y in [5.45,6.25]:
				box(c+dir*14+Vector3.UP*y,Vector3(2.95,.12,.12),gold,false,yaw)
			box(c+dir*14+Vector3.UP*5.7,Vector3(.1,1.1,.1),wood)
	for d in [-1,1]:
		var p=c+Vector3(32*d,0,0)
		roof(p+Vector3.UP*6,16,8)
		for z in [-13,13]:
			box(p+Vector3(0,3,z),Vector3(24,6,.44),stone,true)
			for x in [-11,-6,6,11]:
				box(p+Vector3(x,3,z+.35),Vector3(.52,6,.55),wood)
		for x in [-12,12]:
			for z in [-8,8]:
				box(p+Vector3(x,3,z),Vector3(.4,6,10),stone,true)
		for x in [8*d]:
			box(p+Vector3(x,2,0),Vector3(7,4,.32),dark,true)
		sign_at(p+Vector3(0,4.5,13.32),"GENETICS" if d>0 else "CANOPY CAFE",.95)
		sign_at(p+Vector3(-11.8*d,4.65,0),"LAB   /   CONTROL" if d>0 else "CAFE   /   KITCHEN",.53,-d*PI/2)
		for x in [-7,0,7]:
			for z in [-8,8]:
				var q=p+Vector3(x,0,z)
				tube(q+Vector3.UP*.5,.3,.45,1,ink)
				box(q+Vector3.UP*5.5,Vector3(3,.16,.5),aqua if d>0 else lamp)
				if d>0:
					box(q+Vector3.UP,Vector3(5,.17,2),ivory,true)
					for i in [-1,0,1]:
						var a=q+Vector3(i*1.48,1.69,0)
						if z>0:
							tube(a,.49,.49,1.2,dark)
							for h in [-.42,0,.42]:
								tube(a+Vector3.UP*h,.5,.5,.11,aqua)
							box(a+Vector3(0,.17,.49),Vector3(.4,.17,.06),gold)
							for h in [-.62,.62]: tube(a+Vector3.UP*h,.56,.56,.14,ink)
							tube(a+Vector3.UP*.87,.16,.37,.42,ivory)
						else:
							box(a,Vector3(1.37,1,.24),ink)
							box(a+Vector3.BACK*.13,Vector3(1.2,.81,.04),aqua)
							for j in 4:
								box(a+Vector3(-.2,.22-j*.14,.16),Vector3(.52+sin(j)*.23,.06,.03),dark)
				elif z>0:
					tube(q+Vector3.UP,1.47,1.5,.16,wood)
					for i in 5:
						var v=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5)
						tube(q+v*1.95+Vector3.UP*.36,.45,.29,.72,dark)
						tube(q+v+Vector3.UP*1.1,.22,.21,.04,ivory)
				else:
					box(q+Vector3.UP*.6,Vector3(5,1.2,2),ink,true)
					for i in [-1,1]: tube(q+Vector3(i,1.5,0),.62,.55,.6,stone)
		for z in [-6,6]:
			box(c+Vector3(5.3*d,4,20+z*.03),Vector3(1.2,8,1),wood,true)
		flight(c+Vector3(d*9,0,-2),c+Vector3(d*9,5.18,-16),2.8)
		box(c+Vector3(d*11,5,-18),Vector3(8,.36,4),wood,true)
	sign_at(c+Vector3(0,7.3,21),"VISITOR CENTRE",1.14)
	var art=StandardMaterial3D.new()
	art.albedo_texture=load("res://jurassic/poster.png")
	for x in [-9,9]:
		box(c+Vector3(x,3,19.4),Vector3(5.4,3.6,.12),art)
	for d in [-1,1]:
		for i in 5:
			var q=c+Vector3(32*d-9+i*4.5,0,12.4)
			box(q+Vector3.UP*1.1,Vector3(4.3,2,1),dark,true)
			box(q+Vector3.UP*2.12,Vector3(4.4,.12,1.3),ivory)
			for j in 3:
				box(q+Vector3(0,.6+j*.52,-.53),Vector3(4,.04,.05),gold)
			box(q+Vector3.UP*4.5,Vector3(4,.2,.6),wood)
		sign_at(c+Vector3(32*d,3.6,11.7),"COLD STORE  /  -196 C" if d>0 else "ISLAND KITCHEN",.52,PI)
	var credits=Site.Facade.new(r,c+Vector3(-32,3.1,-12.6))
	credits.sign_text("FIELD COLLECTION   /   MODELS BY VINISH.DEV\nvinish.dev/free-3d-models/dinosaurs\nCC BY 4.0   /   adapted rigs and animation\ncreativecommons.org/licenses/by/4.0/",Vector3.ZERO,.31,Color.WHITE)
	# Suspended fossil mount, articulated rib pairs narrowing into the tail.
	for j in 31:
		var p=c+Vector3((j-15)*.55,7.2+sin(j*.24),0)
		var size=sin(j*.11)*1.4
		tube(p,.31,.24,.47,ivory).rotation.z=PI/2
		if j%6==0: rod(p,p+Vector3.UP*7,.025,ink)
		if j>10 and j<24:
			for d in [-1,1]:
				var q=p+Vector3(0,-.62,d*size)
				rod(p,q,.125,ivory)
				rod(q,p+Vector3(.25,-2.1,d*size*.4),.11,ivory)
	for d in [-1,1]:
		rod(c+Vector3(8,8,d*.66),c+Vector3(10,7.4,d*.48),.45,ivory)
		rod(c+Vector3(8,7,d*.66),c+Vector3(10,6.65,d*.48),.24,ivory)
		for i in 9:
			tube(c+Vector3(8.3+i*.19,7.62-i*.06,d*.54),.11,.01,.46,ivory)

func fence(x,z,radius,h,title):
	var c=Vector3(x,32,z)
	var count=roundi(radius/5.)
	for side in 4:
		var yaw=side*PI/2
		for j in count:
			var q=c+Vector3((j+.5-count*.5)*radius*2/count,0,radius).rotated(Vector3.UP,yaw)
			if abs(j-count*.5)<1.1 and side in [0,3]:
				rod(q,q+Vector3(4,h*.48,0),.38,dark)
				continue
			var span=radius*2/count
			box(q+Vector3.UP*.7,Vector3(span,1.4,.72),stone,true,yaw)
			box(q+Vector3.UP*h*.5,Vector3(.47,h,.52),dark,true,yaw)
			for k in 9:
				box(q+Vector3.UP*(1.5+k*(h-1.5)/8),Vector3(span,.094,.11),ink,k%3==0,yaw)
			for y in [2,h-.35]:
				tube(q+Vector3.UP*y,.39,.39,.25,gold)
			if j%4==0:
				tube(q+Vector3.UP*h,.17,.17,.44,lamp)
	var base=c+Vector3(-39 if h>8 else -16,0,radius+6)
	for d in [-4,4]:
		box(base+Vector3(d,h*.5,0),Vector3(.58,h,.58),ink,true)
	box(base+Vector3.UP*h,Vector3(11,.5,5),stone,true)
	flight(base+Vector3(-h*2.6-5,0,0),base+Vector3(-5.5,h+.25,0),2.3)
	sign_at(base+Vector3(0,h-1,2.6),title,.8)
	rod(base+Vector3.UP*(h+3),base+Vector3(0,h+3,-17),.43,gold)
	rod(base+Vector3(0,h+3,-17),base+Vector3(0,2,-17),.1,ink)
	if h<8:
		for d in [-1,1]:
			var p=c+Vector3(d*18,0,-14)
			for k in 5:
				box(p+Vector3(0,k+.5,0),Vector3(10,1,8),stone,true)
			box(p+Vector3(0,5.2,0),Vector3(11,.4,9),gold,true)
			for i in 6:
				box(p+Vector3(i*1.5-4,2.6,4.2),Vector3(.31,5,.4),ink)
			rod(p+Vector3(0,8,0),c+Vector3(0,9,4),.28,ink)
			sign_at(p+Vector3(0,3.2,4.5),"CLEVER GIRL" if d>0 else "HOLDING   /   01",.62)
	for i in [-1,1]:
		var p=c+Vector3(-16+i*5,0,radius+9) if h>8 else c+Vector3(18+i*5,0,radius+9)
		box(p+Vector3.UP,Vector3(2.6,1.1,5),gold,true)
		box(p+Vector3.UP*1.88,Vector3(2.3,.87,3.4),ink,true)
		box(p+Vector3.UP*2.36,Vector3(2.45,.17,3.6),red)
		for a in [-1,1]:
			box(p+Vector3(a*1.31,1,0),Vector3(.06,.28,5),red)
			for b in [-1,1]:
				tube(p+Vector3(a*1.21,.57,b*1.62),.57,.57,.39,ink).rotation.z=PI/2

func coast():
	var dock=Vector3(1180,4,200)
	for i in [-1,1]:
		var p=dock+Vector3(59,0,i*36)
		box(p-Vector3.UP,Vector3(108,2,24),wood,true)
		for j in 12:
			tube(p+Vector3(j*9-48,-5,i*11),.7,.7,13,dark)
		box(p+Vector3(15,12,0),Vector3(3,24,3),gold,true)
		rod(p+Vector3(15,24,0),p+Vector3(52,35,0),1.4,gold)
		rod(p+Vector3(52,35,0),p+Vector3(52,7,0),.15,ink)
		rod(p+Vector3(15,14,0),p+Vector3(42,32,0),.56,dark)
		for j in 8:
			var q=p+Vector3(-48+j*5,1.8,i*4)
			box(q,Vector3(4,3.6,10),[red,dark,gold][j%3],true)
			for k in 10:
				box(q+Vector3(.4*k-1.8,0,-5),Vector3(.13,3.52,.16),ink)
	for side in [-1,1]:
		var hull=dock+Vector3(82,-3,side*58)
		box(hull,Vector3(26,3,8),dark,true)
		box(hull+Vector3(-5,3,0),Vector3(9,4,6),ivory,true)
		box(hull+Vector3(-5,4,0),Vector3(9.2,1,6.2),ink)
		tube(hull+Vector3(-7,8,0),.12,.24,9,red)
		for j in 6:
			tube(hull+Vector3(j*4-11,1,side*4),.75,.75,.47,ink).rotation.x=PI/2
	sign_at(dock+Vector3(0,5,-12),"EAST DOCK   /   02",1.6)
	for data in [[Vector3(1146,4,165),"CARGO"],[Vector3(500,48,528),"SUBSTATION"],[Vector3(-810,54,257),"FLIGHT OPS"],[Vector3(-369,32,5),"RANGER"]]:
		var p=data[0]
		for d in [-1,1]:
			box(p+Vector3(12*d,4,0),Vector3(.6,8,20),dark,true)
			box(p+Vector3(8*d,4,10),Vector3(8,8,.6),stone,true)
			for j in 4:
				var q=p+Vector3(d*8,0,j*4-6)
				tube(q+Vector3.UP*2,1.65,1.65,4,wood)
				for k in 5: tube(q+Vector3.UP*(1+k*.52),1.76,1.76,.16,ink)
				rod(q+Vector3.UP*4,q+Vector3(0,6,4),.23,gold)
		box(p+Vector3.UP*8,Vector3(26,.7,23),red,true)
		box(p+Vector3(0,4,-10),Vector3(24,8,.6),stone,true)
		sign_at(p+Vector3(0,6,10.5),data[1],1.1)
	var pad=Vector3(-780,54,304)
	tube(pad,16,16,.18,ink)
	for i in [-1,1]:
		box(pad+Vector3(i*4,.12,0),Vector3(1,.06,12),ivory)
	box(pad+Vector3.UP*.12,Vector3(8,.06,1),ivory)
	for j in 32:
		var v=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/32)
		tube(pad+v*15,.26,.26,.49,lamp)
		var p=Vector3(-750,90,-280)
		var q=p+v*38
		for k in 8:
			var a=(k+1)*PI/16
			var next=p+v*38*cos(a)+Vector3.UP*40*sin(a)
			rod(q,next,.36,dark)
			rod(next,p+v.rotated(Vector3.UP,TAU/32)*38*cos(a)+Vector3.UP*40*sin(a),.16,stone)
			q=next
	sign_at(Vector3(-750,96,-242),"CLOUD FOREST   /   AVIARY",1.3)
	var cliff=StandardMaterial3D.new()
	cliff.albedo_color=Color("536452")
	cliff.albedo_texture=load("res://jurassic/rock_pitted_mossy.jpg")
	cliff.uv1_world_triplanar=true
	cliff.uv1_triplanar=true
	cliff.uv1_scale=Vector3.ONE*.08
	var falls=ShaderMaterial.new()
	falls.shader=load("res://jurassic/falls.gdshader")
	falls.set_shader_parameter("grain",site.root.get_meta("grain"))
	for j in 24:
		var p=Vector3(-821+j*3,54,222+sin(j)*3)
		for layer in 5:
			var q=p+Vector3(sin(3*j+layer)*2,layer*11,cos(j+layer)*2)
			crag(q,Vector3(8+2*sin(j),11+4*cos(j*2+layer),8),cliff,7*j+layer)
		if j%3==0:
			box(p+Vector3.UP*23,Vector3(9,55,10),cliff,true)
		if j in range(8,16):
			for k in 6:
				var stream=tube(p+Vector3(k*.62,22,10.6+sin(k)),.48,.95,45+4*cos(j),ivory)
				stream.rotation.x=-.074
				stream.material_override=falls
			tube(p+Vector3(0,.3,14),6,8,1,ivory)
	for i in range(600,680,4):
		var p=Vector3(i+2,29,64)
		box(p-Vector3.UP*.57,Vector3(4.02,1.14,16),dark,true).rotation.z=0
		for d in [-1,1]:
			box(p+Vector3(0,.63,d*7.8),Vector3(4,.2,.23),gold,true)
			box(p+Vector3(0,0,d*7.8),Vector3(.28,2,.28),ink)
			if i%20==0: box(p+Vector3(0,-17,d*6),Vector3(2,34,2),stone,true)

func passages():
	box(Vector3(-6,33,171),Vector3(.6,2,.6),ink,true)
	box(Vector3(-6,33.5,171.34),Vector3(.47,.56,.16),aqua)
	sign_at(Vector3(-6,34.6,171),"USE   /   MAGIC WORD",.32)
	# A rock gallery over the service road between the paddock and the estuary.
	var cliff=StandardMaterial3D.new()
	cliff.albedo_color=Color("536452")
	cliff.albedo_texture=load("res://jurassic/rock_pitted_mossy.jpg")
	cliff.uv1_world_triplanar=true
	cliff.uv1_triplanar=true
	cliff.uv1_scale=Vector3.ONE*.12
	for i in 10:
		var x=538+i*6
		for side in [-1,1]:
			var p=Vector3(x,32,64+side*10)
			box(p,Vector3(6,15,2),cliff,true)
			crag(p+Vector3(0,2,side*10),Vector3(14,14+7*sin(i),10),cliff,i+side)
			crag(p+Vector3(0,9,side*5),Vector3(8,9+5*sin(i),6),cliff,i*23+side)
			rod(p+Vector3(0,4,0),p+Vector3(0,7,-side*5),.67,wood)
		box(Vector3(x,40,64),Vector3(6,2,23),cliff,true)
		crag(Vector3(x,45,64),Vector3(8,5+sin(i)*2,14),cliff,i+27)
		box(Vector3(x,38.8,64),Vector3(.4,.2,4),lamp)
	# Buried substation bypass. Earth and switchgear sit above a walk-through duct.
	for i in 12:
		var z=502+i*4
		box(Vector3(526,52,z),Vector3(9,1,4),stone,true)
		for side in [-1,1]:
			box(Vector3(526+side*4,50,z),Vector3(.6,5,4),stone,true)
			tube(Vector3(526+side*9,50,z),4,5,8,cliff)
			rod(Vector3(526+side*3.5,51,z-2),Vector3(526+side*3.5,51,z+2),.33,gold)
		tube(Vector3(526,54,z),3,6,4,cliff)
		if i%3==0: box(Vector3(526,51.37,z),Vector3(2,.2,.4),lamp)
	sign_at(Vector3(526,51,550.4),"NO EXPENSE SPARED",.58)
	for i in 8:
		var p=Vector3(481,48,518+i*8)
		tube(p+Vector3.UP*5,.2,.36,10,wood)
		box(p+Vector3.UP*9,Vector3(5,.32,.4),ink)
		for side in [-2,0,2]:
			rod(p+Vector3(side,9,0),p+Vector3(side,8.5,4),.08,ink)
			rod(p+Vector3(side,8.5,4),p+Vector3(side,9,8),.08,ink)

# Faceted fractured basalt, built in horizontal bands with individual fault lines.
func crag(center,size,material,seed_value):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value+477
	var last=[]
	for layer in 5:
		var ring=[]
		for i in 9:
			var radius=[.48,.94,1.,.77,.15][layer]*rng.randf_range(.75,1.2)
			var v=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/9.+layer*.08)*radius
			v.y=layer*.5-1.+rng.randf_range(-.17,.17)
			ring.append(v*size)
		if layer>0:
			for i in 9:
				var j=(i+1)%9
				for point in [last[i],ring[i],ring[j],last[i],ring[j],last[j]]:
					st.add_vertex(point)
		last=ring
	st.generate_normals()
	var mesh=MeshInstance3D.new()
	mesh.mesh=st.commit()
	mesh.material_override=material
	mesh.position=center
	r.add_child(mesh)
