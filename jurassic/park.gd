extends RefCounted

const Props := preload("res://destruction/props.gd")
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
var terrain

# Beside the road from the south gate, not on it.
const SUBSTATION=Vector3(521,47.3,528)

func build(s,t):
	site=s
	terrain=t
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
	# Scenic pull-offs beside the ring roads, clear of the traffic lanes.
	_overlook(Vector3(-380,0,558),"WEST RIDGE")
	_overlook(Vector3(-735,0,-258),"CLOUD FOREST")
	_overlook(Vector3(392,0,-505),"EAST HIGHLANDS")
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

# A small timber pull-off beside a road: level deck, rail, bench and a sign.
func _overlook(at,label):
	var p=Vector3(at.x,terrain.y(at.x,at.z),at.z)
	for dx in [-2.6,2.6]:
		for dz in [-1.6,1.6]:
			box(p+Vector3(dx,-1.0,dz),Vector3(.4,2.2,.4),stone,true)
	box(p+Vector3(0,.06,0),Vector3(7.2,.3,4.4),wood,true)
	for i in 5:
		box(p+Vector3(-2.8+i*1.4,.65,-2.0),Vector3(.12,1.1,.12),wood)
	box(p+Vector3(0,.7,-2.0),Vector3(6.4,.12,.12),gold)
	box(p+Vector3(0,.45,-1.0),Vector3(3,.2,.55),wood,true)
	sign_at(p+Vector3(0,1.3,1.5),label,.5)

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
		var p=c+Vector3.RIGHT*side*10.5
		# Battered stone tower: twelve courses shrinking as it rises.
		for i in 12:
			var y=i*1.42+.69
			box(p+Vector3.UP*y,Vector3(7.0-i*.22,1.39,8.0-i*.26),stone,true)
			if i%3==0:
				box(p+Vector3(0,y,side*(4.05-i*.13)),Vector3(7.2-i*.22,.28,.4),dark)
		for z in [-1,1]:
			box(p+Vector3(0,1.4,z*4.6),Vector3(6.0,2.8,1.2),stone,true)
		# Torch niches on the inner faces, and a stone fossil relief.
		for y in [4,8,12,16]:
			var q=p+Vector3(-side*3.5,y,3.2-y*.052)
			tube(q,.84,.3,1.2,ink)
			tube(q+Vector3.UP*1.15,.04,.61,1.65,lamp)
			var light=OmniLight3D.new()
			light.position=q+Vector3.UP
			light.light_color=Color("ff8622")
			light.omni_range=7
			r.add_child(light)
		_flame(r,p+Vector3(0,18.6,0),1.2)
		# The gate leaves, thrown open against the towers.
		for leaf in 2:
			var hinge=p+Vector3(-side*2.4,0,-1.8+leaf*3.6)
			var open=side*.5
			for k in 6:
				var q=hinge+Vector3(-side*1.05,1.5+k*2.1,0).rotated(Vector3.UP,open)
				box(q,Vector3(2.0,1.9,.32),wood,false,open)
				box(q+Vector3(0,0,.19),Vector3(1.8,.15,.06),gold,false,open)
	# Lintel and the two signs.
	box(c+Vector3.UP*13,Vector3(21,2.8,2),red,true)
	sign_at(c+Vector3(0,13,1.14),"JURASSIC ISLAND",1.05)
	sign_at(c+Vector3(0,13,-1.14),"LIFE FINDS A WAY",.92,PI)
	sign_at(Vector3(-10,35,77),"WEST FALLS   /   EAST DOCK",.79)
	# Dense jungle pressing in on both sides of the approach.
	for i in 18:
		var x=(14+i*2.4)*(1 if i%2 else -1)
		var z=164+(i%7)*5.2
		_palm(Vector3(x,32,z),2.6+(i%4)*.8)
	for i in 12:
		var x=(11+i*1.7)*(1 if i%2 else -1)
		var z=181+(i%5)*3.1
		box(Vector3(x,32,z)+Vector3.UP*.7,Vector3(2.4,1.4,2.4),site.m(Color("246037"),0,.88))
	# Torches down the approach.
	for i in 6:
		for side in [-1,1]:
			var q=Vector3(side*10.5,32,148+i*6)
			tube(q+Vector3.UP*1.3,.12,.18,2.6,wood)
			_flame(r,q+Vector3.UP*2.8,.45)

# Animated flame particles with a small pool of light. Decorative.
func _flame(parent,at,scale=1.):
	var fire=CPUParticles3D.new()
	fire.amount=int(26*scale)
	fire.lifetime=1.4
	fire.position=at
	fire.gravity=Vector3(0,2.2,0)
	fire.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius=.28*scale
	var fmesh=BoxMesh.new()
	fmesh.size=Vector3(.14,.38,.14)*scale
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fmesh.material=mat
	fire.mesh=fmesh
	fire.color_ramp=Gradient.new()
	fire.color_ramp.set_color(0,Color.YELLOW)
	fire.color_ramp.set_color(1,Color(0.2,0.19,0.2,0))
	fire.color_ramp.add_point(.32,Color.ORANGE_RED)
	fire.color_ramp.add_point(.55,Color(0.1,0.09,0.1,.8))
	parent.add_child(fire)
	var glow=OmniLight3D.new()
	glow.position=at+Vector3.UP*.4
	glow.light_color=Color.ORANGE_RED
	glow.light_energy=1.5*scale
	glow.omni_range=6.0*scale
	parent.add_child(glow)

func roof(p,radius,height,finial=true):
	for i in 8:
		var a=i/8.
		var b=(i+1)/8.
		tube(p+Vector3.UP*(a+.0625)*height,radius*(1.-b*.91),radius*(1.-a*.91)+.64,height/8.+.07,thatch)
		tube(p+Vector3.UP*(a*height-.07),radius*(1.-a*.91)+.58,radius*(1.-a*.91)+.58,.18,wood)
	if finial: tube(p+Vector3.UP*(height+1),.12,2,3,dark)
	for j in 24:
		rod(p+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/24)*radius,p+Vector3.UP*height,.21,wood)

func centre():
	var c=Vector3(0,33.2,0)
	# The visitor hub: a stone terrace and grand south approach, a timber-and-stone
	# rotunda under layered thatch, and two long exhibit wings either side.
	box(c+Vector3.DOWN*.64,Vector3(88,1.28,48),stone,true)
	flight(Vector3(0,32,32),Vector3(0,33.2,24),20)
	flight(Vector3(0,32,-30),Vector3(0,33.2,-24),12)
	for i in 5:
		box(c+Vector3(0,.03,-8+i*3.4),Vector3(26,.06,3.2),red if i%2 else ivory)
	for i in 11:
		box(c+Vector3(0,.03,10.5),Vector3(26-i*1.9,.06,.4),gold)
	# Tropical planting along the terrace edges and the approach.
	for j in 8:
		_palm(c+Vector3(-28+j*8,0,19.2),2.8+(j%3)*.9)
	for j in 5:
		_palm(c+Vector3(-24+j*12,0,-22.5),3.4+(j%2)*1.1)
	# Rotunda drum: stone footing, timber posts, a glazed clerestory and solid piers
	# kept off the four axes so the foyer and cross-aisle stay open.
	var ring=22.0
	var glass=_glass()
	for j in 32:
		var yaw=j*TAU/32
		var dir=Vector3.BACK.rotated(Vector3.UP,yaw)
		var p=c+dir*ring
		tube(p+Vector3.UP*.45,.9,1.05,.9,stone)
		tube(p+Vector3.UP*5.2,.36,.5,8.6,wood)
		tube(p+Vector3.UP*9.55,.7,.5,.32,gold)
		if j%8 in [0,1,7]: continue
		box(p+Vector3.UP*2,Vector3(4.05,4,.48),stone,true,yaw)
		box(p+Vector3.UP*7.1,Vector3(3.9,2.3,.3),glass,false,yaw)
		box(p+Vector3.UP*8.55,Vector3(4.05,.5,.48),dark,false,yaw)
		box(p+Vector3.UP*6.15,Vector3(4.05,.16,.52),gold,false,yaw)
		box(p+Vector3.UP*4.1,Vector3(4.05,.24,.56),wood,false,yaw)
	# A ring beam ties the posts together.
	for j in 32:
		var a=c+Vector3.BACK.rotated(Vector3.UP,j*TAU/32)*ring+Vector3.UP*10
		var b=c+Vector3.BACK.rotated(Vector3.UP,(j+1)*TAU/32)*ring+Vector3.UP*10
		rod(a,b,.23,wood)
	# Layered thatch roofs, steeper than plates, with a lantern cupola.
	roof(c+Vector3.UP*10,27,9,false)
	roof(c+Vector3.UP*18,18,9,false)
	roof(c+Vector3.UP*26,8,6,false)
	tube(c+Vector3.UP*32,.1,.36,3.4,dark)
	tube(c+Vector3.UP*33.4,.7,.4,.5,gold)
	_centre_interior(c)
	_centre_fossil(c)
	_centre_wings(c)
	# Cold store and island kitchen flank the south terrace.
	for d in [-1,1]:
		for i in 5:
			var q=c+Vector3(32*d-9+i*4.5,0,12.4)
			box(q+Vector3.UP*1.1,Vector3(4.3,2,1),dark,true)
			box(q+Vector3.UP*2.12,Vector3(4.4,.12,1.3),ivory)
			for j in 3:
				box(q+Vector3(0,.6+j*.52,-.53),Vector3(4,.04,.05),gold)
			box(q+Vector3.UP*4.5,Vector3(4,.2,.6),wood)
		sign_at(c+Vector3(32*d,3.6,11.7),"COLD STORE  /  -196 C" if d>0 else "ISLAND KITCHEN",.52,PI)
		if d>0:
			# Cold store: hanging stock, a thermometer and frosted racks.
			for i in 3:
				rod(c+Vector3(28+i*4,4.6,12.4),c+Vector3(28+i*4,2.6,12.4),.06,ink)
				box(c+Vector3(28+i*4,2.0,12.4),Vector3(.5,1.2,.5),red)
			tube(c+Vector3(32,4.2,12.4),.3,.3,.6,aqua)
		else:
			# The kitchen: a steel pass, hanging pans and a stove line.
			for i in 4:
				tube(c+Vector3(-41+i*5,2.6,12.4),.3,.4,.5,ink)
			box(c+Vector3(-32,4.0,12.4),Vector3(20,.3,1.6),dark)
			for i in 3:
				box(c+Vector3(-39+i*4,1.2,12.9),Vector3(3,1.1,1.0),ink,true)
				box(c+Vector3(-39+i*4,1.8,12.9),Vector3(2.8,.12,.9),gold)
	# A fossil arch frames the entrance above the full width of the steps.
	var arch_mark := Props.begin(r)
	for side in [-1,1]:
		var pier = c + Vector3(side*10.8,0,23.6)
		tube(pier+Vector3.UP*3.55,.54,.82,7.1,stone)
		for y in [0.55,5.65,6.8]:
			tube(pier+Vector3.UP*y,.85,.85,.26,gold)
		box(pier+Vector3(0,3.2,.77),Vector3(1.14,4.42,.11),red)
		for j in 3:
			rod(pier+Vector3(-.45,4.5-j*.82,.86),pier+Vector3(.45,3.8-j*.82,.86),.105,ivory)
		var last = pier+Vector3.UP*6.8
		for j in 9:
			var t = (j+1)/9.0
			var bone = c+Vector3(side*10.8*(1-t),6.8+3.8*sin(t*PI*.5),23.6)
			rod(last,bone,.36,ivory)
			rod(bone,bone+Vector3(-side*.34,-.72,.16),.17,ivory)
			last = bone
		rod(pier+Vector3.UP*6.8,c+Vector3(side*5.9,7.6,23.65),.38,wood)
	Props.end(arch_mark, "entrance", [], true)
	sign_at(c+Vector3(0,7.6,24.2),"VISITOR CENTRE",1.3)
	var credits=Site.Facade.new(r,c+Vector3(-32,3.1,-12.6))
	credits.sign_text("FIELD COLLECTION   /   MODELS BY VINISH.DEV\nvinish.dev/free-3d-models/dinosaurs\nCC BY 4.0   /   adapted rigs and animation\ncreativecommons.org/licenses/by/4.0/",Vector3.ZERO,.31,Color.WHITE)

func _glass():
	var glass=StandardMaterial3D.new()
	glass.albedo_color=Color(.42,.62,.58,.42)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic=.35
	glass.roughness=.18
	glass.emission_enabled=true
	glass.emission=Color("2fd7c0")
	glass.emission_energy_multiplier=.35
	return glass

# A stylised palm: a leaning trunk and seven drooping fronds. Purely decorative.
func _palm(at,h):
	var mark := Props.begin(r)
	var leaf=site.m(Color("2f6b33"),0,.86)
	var leaf2=site.m(Color("24532a"),0,.88)
	var base: Vector3 = at
	for i in 4:
		var u := (i + 1) * 0.25
		var tip: Vector3 = at + Vector3(0.62*u*u, h*u, 0.39*u*u)
		var axis := tip - base
		var trunk = tube((base+tip)*0.5, .235-i*.032, .267-i*.032, axis.length()+.04, wood)
		trunk.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
		base = tip
	var top=base
	for j in 7:
		var dir=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/7)
		var arch = top + dir*1.45 + Vector3.UP*(.37 if j%2 else .12)
		rod(top,arch,.32,leaf)
		rod(arch,top+dir*3.25+Vector3.DOWN*(.7+.24*(j%3)),.23,leaf2 if j%2 else leaf)
	tube(top,.12,.2,.34,wood)
	Props.end(mark, "tree", [], true)

func _centre_interior(c):
	# Upper gallery, railings and the twin staircases up from the rotunda floor.
	for j in 32:
		var yaw=j*TAU/32
		var dir=Vector3.BACK.rotated(Vector3.UP,yaw)
		box(c+dir*18+Vector3.UP*5.5,Vector3(3.7,.28,3.2),wood,true,yaw)
		box(c+dir*16.35+Vector3.UP*6.15,Vector3(3.6,.1,.12),gold,false,yaw)
		box(c+dir*16.35+Vector3.UP*5.92,Vector3(.1,1.2,.1),dark,false,yaw)
	for d in [-1,1]:
		flight(c+Vector3(d*9,0,-2),c+Vector3(d*9,5.18,-16),2.8)
		box(c+Vector3(d*11,5.36,-18),Vector3(8,.36,4),wood,true)
		for i in 8:
			box(c+Vector3(d*(7.2+i*.5),5.9,-16.4+i*.42),Vector3(.08,1.1,.08),dark)
	# Murals between the posts: the island's own poster art, lit from the wall.
	var art=StandardMaterial3D.new()
	art.albedo_texture=load("res://jurassic/poster.png")
	art.emission_enabled=true
	art.emission=Color(.16,.12,.08)
	art.emission_energy_multiplier=.35
	for j in 8:
		var yaw=j*TAU/8+PI/8
		var dir=Vector3.BACK.rotated(Vector3.UP,yaw)
		var f=Site.Facade.new(r,c+dir*21.2+Vector3.UP*6.3,yaw+PI)
		f.panel(0,0,0,7.4,3.4,.1,dark)
		f.panel(0,0,.12,6.9,3.0,.06,art)
	# The rotunda's banner, hung high on the north side.
	var banner=Site.Facade.new(r,c+Vector3(0,12.2,-10))
	banner.panel(0,0,0,16,1.8,.1,red)
	banner.sign_text("WHEN DINOSAURS RULED THE EARTH",Vector3(0,0,.09),.5,Color("ffe9b8"))
	# Ceiling ribs and a lantern ring break up the underside of the thatch.
	for j in 16:
		var dir=Vector3.BACK.rotated(Vector3.UP,j*TAU/16)
		rod(c+dir*20+Vector3.UP*10.2,c+dir*7.5+Vector3.UP*13.1,.17,wood)
	for j in 8:
		var a=c+Vector3.BACK.rotated(Vector3.UP,j*TAU/8)*6.6+Vector3.UP*12.8
		var b=c+Vector3.BACK.rotated(Vector3.UP,(j+1)*TAU/8)*6.6+Vector3.UP*12.8
		rod(a,b,.2,dark)
	tube(c+Vector3.UP*12.6,3.4,4.2,.42,dark)
	tube(c+Vector3.UP*12.3,2.8,3.4,.22,aqua)
	# Warm interior light, and a colder pool over the fossil.
	for p in [Vector3(0,6,6),Vector3(0,7,-10),Vector3(-14,6,0),Vector3(14,6,0)]:
		var light=OmniLight3D.new()
		light.position=c+p
		light.light_color=Color("ffd9a0")
		light.light_energy=2.0
		light.omni_range=26
		r.add_child(light)
	var fossil_light=OmniLight3D.new()
	fossil_light.position=c+Vector3(0,8,0)
	fossil_light.light_color=Color("cfe9e4")
	fossil_light.light_energy=1.6
	fossil_light.omni_range=18
	r.add_child(fossil_light)

# A complete T-rex mount, suspended over the rotunda: skull, jaw, teeth, neck,
# dorsal spine, nine rib pairs, pelvis, hind limbs, forelimbs and tail.
func _centre_fossil(c):
	var y=c.y+9.3
	for i in 12:
		var p=Vector3(7.4-i*.82,y+sin(i*.4)*.12,0)
		tube(p,.17,.21,.3,ivory)
		rod(p,p+Vector3(-.05,.5,0),.055,ivory)
	var prev=Vector3(8.1,y+.25,0)
	for i in 5:
		var nxt=Vector3(8.7+i*.42,y+.55+i*.2,0)
		_bone(prev,nxt,.13,ivory)
		tube(nxt,.12,.15,.18,ivory)
		prev=nxt
	_skull(prev+Vector3(.45,.15,0))
	for i in 9:
		var x=6.4-i*.78
		for side in [-1,1]:
			var a=Vector3(x,y-.05,0)
			var b=a+Vector3(-.25,-1.12,side*.78)
			var d=b+Vector3(-.42,-1.05,side*.62)
			var e=d+Vector3(-.5,-.42,side*.2)
			_bone(a,b,.1,ivory)
			_bone(b,d,.09,ivory)
			_bone(d,e,.07,ivory)
	box(Vector3(-2.5,y-.2,0),Vector3(1.5,.9,1.5),ivory)
	for side in [-1,1]:
		var hip=Vector3(-2.3,y-.5,side*.62)
		var knee=hip+Vector3(-1.05,-2.3,side*.28)
		var ankle=knee+Vector3(.55,-2.15,-side*.12)
		var foot=ankle+Vector3(1.15,-.3,0)
		_bone(hip,knee,.24,ivory)
		_bone(knee,ankle,.17,ivory)
		_bone(ankle,foot,.11,ivory)
		for toe in 3:
			_bone(foot,foot+Vector3(1.15,-.06,(toe-1)*.32),.055,ivory)
		var shoulder=Vector3(4.6,y-.15,side*.55)
		var elbow=shoulder+Vector3(.55,-.62,side*.16)
		var wrist=elbow+Vector3(.42,-.52,0)
		_bone(shoulder,elbow,.09,ivory)
		_bone(elbow,wrist,.06,ivory)
		_bone(wrist,wrist+Vector3(.3,-.16,side*.08),.035,ivory)
	var tail=Vector3(-3.1,y-.1,0)
	for i in 14:
		var nxt=tail+Vector3(-.82,.04-i*.035,0)
		_bone(tail,nxt,.14*(1.-i/16.),ivory)
		tail=nxt
	for anchor in [Vector3(10.2,y+1.2,0),Vector3(6.2,y+.5,0),Vector3(-2.4,y+.2,0),Vector3(-9.,y-.1,0)]:
		rod(anchor,anchor+Vector3(0,3.0,0),.022,ink)

func _skull(at):
	# Cranium, brow and the tapering snout, with the jaw below.
	box(at+Vector3(.55,.15,0),Vector3(1.35,1.0,.95),ivory)
	box(at+Vector3(1.2,.35,0),Vector3(.9,.42,.82),ivory)
	box(at+Vector3(1.1,-.18,0),Vector3(.8,.5,.72),ink)
	box(at+Vector3(1.75,.02,0),Vector3(1.0,.55,.6),ivory)
	box(at+Vector3(2.45,-.05,0),Vector3(.9,.45,.5),ivory)
	box(at+Vector3(3.05,-.1,0),Vector3(.6,.36,.4),ivory)
	box(at+Vector3(3.4,-.16,0),Vector3(.3,.26,.3),ivory)
	box(at+Vector3(2.4,-.62,0),Vector3(1.6,.24,.5),ivory)
	box(at+Vector3(3.2,-.52,0),Vector3(.5,.18,.36),ivory)
	for i in 7:
		for side in [-1,1]:
			box(at+Vector3(1.6+i*.24,-.3,side*.24),Vector3(.07,.32,.07),ivory)
			box(at+Vector3(1.65+i*.24,-.5,side*.2),Vector3(.06,.22,.06),ivory)
	for side in [-1,1]:
		var eye=tube(at+Vector3(.95,.42,side*.5),.2,.2,.07,ink)
		eye.rotation.x=PI/2
	box(at+Vector3(3.35,.02,0),Vector3(.22,.16,.22),ink)

# One fossil bone: a tapered cylinder between two points.
func _bone(a,b,rad,m):
	var v=b-a
	if v.length_squared()<.0001: return
	var piece=tube((a+b)/2,rad*.82,rad,v.length(),m)
	piece.basis=Basis.looking_at(v,Vector3.RIGHT if absf(v.normalized().y)>.99 else Vector3.UP)*Basis(Vector3.RIGHT,-PI/2)

func _centre_wings(c):
	var glass=_glass()
	for d in [-1,1]:
		var p=c+Vector3(32*d,0,0)
		# A pitched thatch roof with a timber ridge, rather than a round hut cap.
		for side in [-1,1]:
			var slope=box(p+Vector3(0,8.4,side*7.2),Vector3(30.5,.4,16.2),thatch)
			slope.rotation.x=side*.5
		box(p+Vector3(0,12.4,0),Vector3(31,.5,.7),wood)
		box(p+Vector3(0,12.0,0),Vector3(30.6,.3,1.4),dark)
		box(p+Vector3.UP*.2,Vector3(30,.4,26),stone,true)
		for z in [-13,13]:
			box(p+Vector3(0,3,z),Vector3(24,6,.44),stone,true)
			for x in [-11,-6,6,11]:
				box(p+Vector3(x,3,z+.35),Vector3(.52,6,.55),wood)
			for x in [-8.5,-3,2.5,8]:
				box(p+Vector3(x,4.4,z+.24),Vector3(2.2,1.8,.1),glass,false)
				box(p+Vector3(x,4.4,z+.3),Vector3(2.4,.12,.12),wood,false)
		for x in [-12,12]:
			for z in [-8,8]:
				box(p+Vector3(x,3,z),Vector3(.4,6,10),stone,true)
		for x in [8*d]:
			box(p+Vector3(x,2,0),Vector3(7,4,.32),dark,true)
		sign_at(p+Vector3(0,4.5,13.32),"GENETICS" if d>0 else "CANOPY CAFE",.95)
		sign_at(p+Vector3(-11.8*d,4.65,0),"LAB   /   CONTROL" if d>0 else "CAFE   /   KITCHEN",.53,-d*PI/2)
		if d>0:
			# Genetics: incubation tanks, a control desk and specimen cases.
			for z in [-7,6]:
				for x in [-5,1,7]:
					box(p+Vector3(x,1.05,z),Vector3(2.6,1.6,1.1),ink,true)
					tube(p+Vector3(x,2.15,z),.42,.5,.9,aqua)
					box(p+Vector3(x,1.92,z),Vector3(2.4,.1,.9),aqua)
			box(p+Vector3(-9,2.4,-10.5),Vector3(2.2,4.8,.5),dark,true)
			for k in 4:
				box(p+Vector3(-9,1.2+k*.9,-10.2),Vector3(1.8,.42,.08),aqua)
			box(p+Vector3(5,1.2,10.5),Vector3(8,2.4,1.1),dark,true)
			box(p+Vector3(5,2.5,10.5),Vector3(8.2,.12,1.3),ivory)
		else:
			# The cafe: tables, seating, a long counter and the kitchen pass.
			for z in [-7,-1,5]:
				for x in [-6,1,7]:
					tube(p+Vector3(x,0,z),.55,.62,.9,stone)
					tube(p+Vector3(x,1.0,z),1.1,1.1,.12,wood)
					for sg in [-1,1]:
						box(p+Vector3(x+sg*1.5,.45,z),Vector3(.5,.9,.5),wood,true)
			box(p+Vector3(0,1.0,10.2),Vector3(18,2,1.4),dark,true)
			box(p+Vector3(0,2.06,10.2),Vector3(18.4,.12,1.6),ivory)
			for k in 6:
				tube(p+Vector3(-7.5+k*3,.5,9.4),.28,.34,.8,wood)
			for i in 5:
				tube(p+Vector3(-3+i*1.5,4.6,10.2),.34,.2,.62,lamp)
func fence(x,z,radius,h,title):
	var c=Vector3(x,32,z)
	var raptor=h<8
	var count=maxi(8,roundi(radius/5.))
	var span=radius*2/count
	for side in 4:
		var yaw=side*PI/2
		for j in count:
			var q=c+Vector3((j+.5-count*.5)*span,0,radius).rotated(Vector3.UP,yaw)
			if abs(j-count*.5)<1.1 and side in [0,3]:
				rod(q,q+Vector3(4,h*.48,0),.38,dark)
				continue
			# Concrete footing, steel post, horizontal cables and powered strands.
			box(q+Vector3.UP*.7,Vector3(span,1.4,.72),stone,true,yaw)
			box(q+Vector3.UP*(h*.5+.7),Vector3(.47,h-.7,.52),dark,true,yaw)
			for k in 9:
				box(q+Vector3.UP*(1.5+k*(h-1.5)/8),Vector3(span,.094,.11),ink,k%3==0,yaw)
			for y in [2,h-.35]:
				tube(q+Vector3.UP*y,.39,.39,.25,gold)
			if j%4==0:
				tube(q+Vector3.UP*(h+.2),.17,.17,.44,lamp)
				box(q+Vector3.UP*(h+.5),Vector3(span*.7,.16,.16),gold,false,yaw)
			# A torn section on the west run, with the mesh peeled back.
			if raptor and side==1 and j==2:
				box(q+Vector3.UP*(h*.5),Vector3(span,.9,.08),ink,false,yaw)
				for k in 5:
					rod(q+Vector3.UP*(1.6+k*.8),q+Vector3(span*.15,2.2+k*.7,1.0),.05,gold)
	var base=c+Vector3(-39 if h>8 else -16,0,radius+6)
	for d in [-4,4]:
		box(base+Vector3(d,h*.5,0),Vector3(.58,h,.58),ink,true)
	box(base+Vector3.UP*h,Vector3(11,.5,5),stone,true)
	flight(base+Vector3(-h*2.6-5,0,0),base+Vector3(-5.5,h+.25,0),2.3)
	sign_at(base+Vector3(0,h-1,2.6),title,.8)
	# Powered warning arm over the gate.
	rod(base+Vector3.UP*(h+3),base+Vector3(0,h+3,-17),.43,gold)
	rod(base+Vector3(0,h+3,-17),base+Vector3(0,2,-17),.1,ink)
	box(base+Vector3(0,h+2.4,-17),Vector3(1.1,.5,.3),lamp)
	# Observation deck on its own stair.
	var tower=c+Vector3(14,0,radius+14)
	for dx in [-2.2,2.2]:
		for dz in [-2.2,2.2]:
			box(tower+Vector3(dx,1.8,dz),Vector3(.4,3.6,.4),dark,true)
	box(tower+Vector3(0,3.6,0),Vector3(5.4,.34,5.4),stone,true)
	for j in 12:
		var a=j*TAU/12
		box(tower+Vector3(sin(a)*2.55,4.6,cos(a)*2.55),Vector3(.1,.8,.1),gold,false)
	box(tower+Vector3(0,4.6,0),Vector3(4.2,.1,.1),gold)
	for dx in [-2.5,2.5]:
		for dz in [-2.5,2.5]:
			box(tower+Vector3(dx,5.0,dz),Vector3(.22,2.8,.22),dark)
	roof(tower+Vector3.UP*6.3,3.6,2.2)
	flight(tower+Vector3(-14,0,0),tower+Vector3(-3.2,3.6,0),2.0)
	sign_at(tower+Vector3(0,6.9,2.7),"OBSERVATION",.42)
	# Feeding gantry over the pen, and the hanging carcass.
	var gantry=c+Vector3(0,0,-radius*.45)
	for dx in [-7,7]:
		box(gantry+Vector3(dx,h*.5+1.4,0),Vector3(.44,h+2.8,.44),dark,true)
		box(gantry+Vector3(dx,.2,0),Vector3(1.2,.4,1.2),stone,true)
	box(gantry+Vector3(0,h+1.55,0),Vector3(15,.34,.5),gold,true)
	rod(gantry+Vector3(0,h+1.4,0),gantry+Vector3(0,h*.5,0),.07,ink)
	box(gantry+Vector3(0,h*.5-.4,0),Vector3(.8,1.3,.8),red,false)
	tube(gantry+Vector3(0,h*.5+1.15,0),.12,.3,.5,ink)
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
	# Wrecked service vehicle, from the night containment failed.
	var jeep=c+Vector3(-24,0,radius+13)
	var hull=box(jeep+Vector3(0,.56,0),Vector3(2.0,.62,4.0),dark,true)
	hull.rotation=Vector3(0,.5,.06)
	var cab=box(jeep+Vector3(0,1.1,0),Vector3(1.6,.56,2.0),ink,true)
	cab.rotation=Vector3(.1,.5,0)
	for sx in [-1,1]:
		for sz in [-1.4,1.4]:
			var wheel=tube(jeep+Vector3(sx*.95,.36,sz),.36,.36,.22,ink)
			wheel.rotation.z=PI/2
	var tarp=box(jeep+Vector3(0,.1,2.4),Vector3(1.6,.2,.9),red,false)
	tarp.rotation=Vector3(.4,.5,0)
	for i in 4:
		box(jeep+Vector3(-1.1+i*.5,.75,.35),Vector3(.06,.5,.08),gold,false,i*.3)
	for i in [-1,1]:
		var p=c+Vector3(-16+i*5,0,radius+9)
		box(p+Vector3.UP,Vector3(2.6,1.1,5),gold,true)
		box(p+Vector3.UP*1.88,Vector3(2.3,.87,3.4),ink,true)
		box(p+Vector3.UP*2.36,Vector3(2.45,.17,3.6),red)
		for a in [-1,1]:
			box(p+Vector3(a*1.31,1,0),Vector3(.06,.28,5),red)
			for b in [-1,1]:
				tube(p+Vector3(a*1.21,.57,b*1.62),.57,.57,.39,ink).rotation.z=PI/2

func coast():
	var dock=Vector3(1180,4,200)
	# Two long piers on pilings, with bollards, fenders and rusted cargo cranes.
	for i in [-1,1]:
		var p=dock+Vector3(59,0,i*36)
		box(p-Vector3.UP,Vector3(108,2,24),wood,true)
		for j in 12:
			tube(p+Vector3(j*9-48,-5,i*11),.7,.7,13,dark)
		for j in 10:
			tube(p+Vector3(j*10-45,1.3,i*9),.2,.3,.8,ink)
			var tyre=tube(p+Vector3(j*10-45,.8,i*9),.45,.45,.3,red)
			tyre.rotation.x=PI/2
		# The quay crane on its gantry.
		box(p+Vector3(15,4,0),Vector3(3,8,3),gold,true)
		rod(p+Vector3(15,8,0),p+Vector3(52,20,0),1.4,gold)
		rod(p+Vector3(52,20,0),p+Vector3(52,7,0),.15,ink)
		rod(p+Vector3(15,14,0),p+Vector3(42,17,0),.56,dark)
		tube(p+Vector3(52,5,0),.5,.75,1.4,ink)
		# Stacked containers along the quay.
		for j in 8:
			var q=p+Vector3(-48+j*5,1.8,i*4)
			box(q,Vector3(4,3.6,10),[red,dark,gold][j%3],true)
			for k in 10:
				box(q+Vector3(.4*k-1.8,0,-5),Vector3(.13,3.52,.16),ink)
	# Warehouses and the fuel farm behind the quay.
	for i in [-1,1]:
		var w=dock+Vector3(4,0,i*52)
		box(w+Vector3(0,4,0),Vector3(34,8,18),stone,true)
		roof(w+Vector3(0,8.2,0),20,4)
		box(w+Vector3(0,2,i*9.2),Vector3(8,4,.3),dark,true)
		sign_at(w+Vector3(0,5.4,i*9.5),"HARBOUR STORES" if i<0 else "FUEL   /   COLD",.62)
		for j in 5:
			tube(w+Vector3(-12+j*6,1.2,-i*2),1.1,1.1,2.4,dark)
	# Moored ships, listing and half unloaded.
	for side in [-1,1]:
		var hull=dock+Vector3(82,-3,side*58)
		box(hull,Vector3(26,3,8),dark,true)
		box(hull+Vector3(-5,3,0),Vector3(9,4,6),ivory,true)
		box(hull+Vector3(-5,4,0),Vector3(9.2,1,6.2),ink)
		tube(hull+Vector3(-7,8,0),.12,.24,9,red)
		for j in 6:
			var wheel=tube(hull+Vector3(j*4-11,1,side*4),.75,.75,.47,ink)
			wheel.rotation.x=PI/2
		for j in 4:
			box(hull+Vector3(j*4-6,1.6,side*1.6),Vector3(2.2,1.6,1.6),[gold,red,ivory,dark][j],true)
	# Abandoned crates, barrels and a forklift on the apron.
	for i in 14:
		var q=dock+Vector3(-30+(i%7)*4.2,0.6,-20+floori(i/7.)*7)
		box(q,Vector3(1.4,1.2,1.4),[gold,dark,red][i%3],true,float([0,PI/4,PI/2][i%3]))
	for i in 8:
		tube(dock+Vector3(-18+(i%4)*2.4,.7,18+floori(i/4.)*3),.42,.5,1.4,red)
	var fork=dock+Vector3(-26,0,8)
	box(fork+Vector3(0,.7,0),Vector3(1.6,1.2,2.4),gold,true)
	box(fork+Vector3(0,1.9,-.6),Vector3(1.2,1.2,1.2),dark,true)
	for sx in [-1,1]:
		for sz in [-1,1]:
			var fw=tube(fork+Vector3(sx*.7,.3,sz*.8),.3,.3,.2,ink)
			fw.rotation.z=PI/2
	rod(fork+Vector3(0,.8,1.3),fork+Vector3(0,2.6,2.8),.1,ink)
	rod(fork+Vector3(0,2.6,2.8),fork+Vector3(0,.4,3.4),.08,ink)
	sign_at(dock+Vector3(0,5,-12),"EAST DOCK   /   02",1.6)
	# Ranger, cargo, substation and flight operations.
	for data in [[Vector3(1146,4,165),"CARGO"],[SUBSTATION,"SUBSTATION"],[Vector3(-829,54.4,268),"FLIGHT OPS"],[Vector3(-369,32,5),"RANGER"]]:
		var p=data[0]
		# The footing: these stand on slopes.
		box(p+Vector3.DOWN*1.7,Vector3(25,3.4,22),stone,true)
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
	# The substation's transformers, insulators and pylons.
	var sub=SUBSTATION
	for i in 4:
		var q=sub+Vector3(-15+i*10,0,-14)
		tube(q+Vector3.UP*1.1,2.1,2.5,2.2,dark)
		for k in 3:
			tube(q+Vector3.UP*(.55+k*.5),2.35,2.35,.1,gold)
		tube(q+Vector3.UP*2.6,.7,.7,1.4,ink)
		tube(q+Vector3.UP*3.5,.28,.28,1.2,aqua)
	for dx in [-20,20]:
		box(sub+Vector3(dx,6,14),Vector3(.5,12,.5),dark,true)
		rod(sub+Vector3(dx,12,14),sub+Vector3(dx*1.2,17,16),.3,gold)
		box(sub+Vector3(dx*1.2,16.4,16),Vector3(1.4,.5,.5),lamp)
		for k in 3: rod(sub+Vector3(dx,10+k*2,14),sub+Vector3(dx*1.2,15+k*2,16),.08,ink)
	sign_at(sub+Vector3(0,5.2,-5),"DANGER   /   HIGH VOLTAGE",.55)
	# Helipad.
	var pad=Vector3(-780,54,304)
	tube(pad,16,16,.18,ink)
	for i in [-1,1]:
		box(pad+Vector3(i*4,.12,0),Vector3(1,.06,12),ivory)
	box(pad+Vector3(0,.12,0),Vector3(8,.06,1),ivory)
	for j in 32:
		var v=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/32)
		tube(pad+v*15,.26,.26,.49,lamp)
	# Cloud Forest aviary: a steel-and-stone flight cage over a jungle floor,
	# with an elevated walkway and a switchback stair from the tour road.
	var av=Vector3(-750,90,-280)
	var cage_r=38.
	for j in 32:
		var yaw=j*TAU/32
		var dir=Vector3.RIGHT.rotated(Vector3.UP,yaw)
		var foot=av+dir*cage_r
		box(foot+Vector3.DOWN*2,Vector3(3,6,3),stone,true)
		rod(foot,foot-dir*6+Vector3.UP*30,.34,dark)
		rod(foot,foot+dir*cage_r*.16+Vector3.UP*32,.2,dark)
		for h in [10,20,30]:
			var rad=cage_r-h*.2
			var a=av+dir*rad+Vector3.UP*h
			var b=av+Vector3.RIGHT.rotated(Vector3.UP,yaw+TAU/32)*rad+Vector3.UP*h
			rod(a,b,.15,dark)
			if j%2==0: rod(a,av+dir*rad+Vector3.UP*(h-10),.07,gold)
		# Wire mesh: thin verticals between every pair of posts.
		for k in 3:
			var aa=dir.rotated(Vector3.UP,(k+1)*TAU/128.)
			rod(av+aa*cage_r,av+aa*cage_r*.84+Vector3.UP*30,.035,ink)
	# A domed crown closes the cage above the top ring.
	for j in 32:
		var dir=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/32)
		var a=av+dir*32+Vector3.UP*30
		var b=av+dir*23+Vector3.UP*34
		rod(a,b,.12,dark)
		rod(b,av+dir*11+Vector3.UP*37,.09,dark)
	for ring in [[34.,23.],[37.,11.]]:
		for j in 32:
			var a=av+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/32)*ring[1]+Vector3.UP*ring[0]
			var b=av+Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/32)*ring[1]+Vector3.UP*ring[0]
			rod(a,b,.1,dark)
	tube(av+Vector3.UP*38,.4,1.2,1.4,dark)
	for j in 32:
		var yaw=j*TAU/32
		var dir=Vector3.RIGHT.rotated(Vector3.UP,yaw)
		var p=av+dir*(cage_r-6)+Vector3.UP*10
		box(p,Vector3(6.4,.26,3.2),wood,true,yaw)
		box(p+dir*-1.5+Vector3.UP*.7,Vector3(6.2,.12,.12),gold,false,yaw)
		box(p+dir*-1.5+Vector3.UP*.4,Vector3(.1,.9,.1),dark,false,yaw)
	flight(av+Vector3(0,0,cage_r+14),av+Vector3(0,5,cage_r+3),2.4)
	flight(av+Vector3(0,5,cage_r+3),av+Vector3(9,10,cage_r-5),2.4)
	for i in 34:
		var yaw=i*2.39
		var dir=Vector3.RIGHT.rotated(Vector3.UP,yaw)
		_palm(av+dir*(6+(i*7)%26)+Vector3.DOWN*.2,2.2+(i%4)*.9)
	for i in 20:
		var yaw=i*1.73
		var dir=Vector3.RIGHT.rotated(Vector3.UP,yaw)
		box(av+dir*(8+(i*5)%24)+Vector3.UP*.5,Vector3(2.2,1.2,2.2),site.m(Color("246037"),0,.88))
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
		var p=Vector3(-793+j*3,54-j*.12,222+sin(j)*3)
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
			tube(p+Vector3(0,-1.6,14),6,8,4.6,ivory)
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
	# Staff checkpoint before the service road: booth, boom and a warning board.
	var cp=Vector3(-14,32,156)
	box(cp+Vector3(0,2.4,0),Vector3(4.2,4.8,3.4),dark,true)
	box(cp+Vector3(0,2.4,1.75),Vector3(3.4,3.4,.12),aqua)
	box(cp+Vector3(0,5.0,0),Vector3(5.0,.3,4.0),red,true)
	sign_at(cp+Vector3(0,6.0,0),"STAFF   /   AUTHORIZED",.5)
	for i in 2:
		box(cp+Vector3(5+i*2,.45,0),Vector3(.3,1.1,.3),ink,true)
	var boom=box(cp+Vector3(6.2,1.15,0),Vector3(8,.2,.2),red)
	boom.rotation.z=.08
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
			rod(p+Vector3(0,12,0),p+Vector3(-3,10,-side*4),.2,dark)
			if i%2==0:
				var pipe=tube(p+Vector3(0,7.5,side*3),.16,.16,9,ink)
				pipe.rotation.x=PI/2
		box(Vector3(x,40,64),Vector3(6,2,23),cliff,true)
		crag(Vector3(x,45,64),Vector3(8,5+sin(i)*2,14),cliff,i+27)
		box(Vector3(x,38.8,64),Vector3(.4,.2,4),lamp)
		if i%3==0: tube(Vector3(x,34.2,54),.2,.26,6,ink)
	# Buried substation bypass: switchgear above a walk-through duct.
	for i in 12:
		var z=502+i*4
		box(Vector3(526,52,z),Vector3(9,1,4),stone,true)
		for side in [-1,1]:
			box(Vector3(526+side*4,50,z),Vector3(.6,5,4),stone,true)
			tube(Vector3(526+side*9,50,z),4,5,8,cliff)
			rod(Vector3(526+side*3.5,51,z-2),Vector3(526+side*3.5,51,z+2),.33,gold)
			box(Vector3(526+side*3.7,51.4,z+1.6),Vector3(.2,.3,.2),lamp)
		tube(Vector3(526,54,z),3,6,4,cliff)
		if i%3==0: box(Vector3(526,51.37,z),Vector3(2,.2,.4),lamp)
	sign_at(Vector3(526,51,550.4),"NO EXPENSE SPARED",.58)
	# Generator room and tool lockers beside the bypass entrance.
	var gen=Vector3(514,48,494)
	box(gen+Vector3(0,1.6,0),Vector3(5,3.2,4),dark,true)
	box(gen+Vector3(0,3.3,0),Vector3(5.4,.2,4.4),red,true)
	tube(gen+Vector3(-1.2,1.4,2.1),.5,.5,1.4,ink)
	tube(gen+Vector3(1.2,1.4,2.1),.5,.5,1.4,ink)
	for i in 4:
		box(gen+Vector3(3.4+i*.8,.9,0),Vector3(.7,1.8,1.2),ink,true)
		box(gen+Vector3(3.4+i*.8,1.6,.62),Vector3(.5,.5,.05),gold)
	# Caged lamps down the service road.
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
