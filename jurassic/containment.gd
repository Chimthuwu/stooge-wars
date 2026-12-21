extends Node3D
# Existing paddocks have two torn sections. The other runs have one
# service opening and one powered shutter on the south side.
const INITIAL=["breached","breached","open","intact","open","breached","unpowered","open"]
const SITES=[
	["TyrannosaurPaddock",420,-65,111],["RaptorPen",-320,0,31],
	["ValleyReserve",-68,-486,24],["NorthHolding",549,-103,16],
	["EastMeadow",76,-507,21],["WestMarsh",-189,-510,22],
	["ForestQuarantine",-310,-100,20],["Aviary",-750,-280,37]]
const PACKS=[
	[Vector3(-4,32.2,36),Vector3(3,32.2,31),Vector3(0,33.4,14)],
	[Vector3(526,48.2,510),Vector3(526,48.2,523),Vector3(526,48.2,545)],
	[Vector3(540,32.2,64),Vector3(555,32.2,60),Vector3(584,32.2,68)],
	[Vector3(-306,32,-100),Vector3(-311,32,-98),Vector3(-316,32,-103)]]
var states={}
var gates=[]
var next_call=0.
var routes=[]
var flash=[]
var wreckage=[]
const LABELS=["REX RANGE","RAPTORS","VALLEY RESERVE","NORTH HOLDING","EAST MEADOW","WEST MARSH","QUARANTINE","AVIARY"]
var director

func build(park,t):
	name="Containment"
	for i in SITES.size():
		var site=SITES[i]
		var x=site[1]
		var z=site[2]
		var radius=site[3]
		var at=Vector3(x,t.y(x,z+radius),z+radius)
		if i>=2:
			park.landmark(site[0])
			for side in 4:
				var yaw=side*PI/2
				for j in range(-4,5):
					var p=Vector3(x,0,z)+Vector3(j*radius*2./9.,0,radius).rotated(Vector3.UP,yaw)
					p.y=t.y(p.x,p.z)
					if side==0 and abs(j)<=1: continue
					if t.road[t.index(p.x,p.z)]<10: continue
					var width=radius*2./9.
					park.box(p+Vector3.UP*2,Vector3(.33,6,.38),park.dark,true,yaw)
					park.box(p,Vector3(width+.1,2.4,.7),park.stone,true,yaw)
					for h in [1.5,2.,2.5,3.,3.5,4.,4.5]:
						park.box(p+Vector3.UP*h,Vector3(width+.1,.08,.11),park.ink,h in [2.,3.5],yaw)
					park.tube(p+Vector3.UP*4.8,.19,.21,.34,park.gold)
			park.sign_at(at+Vector3(0,5.8,.3),"%02d  /  "%(i+1)+LABELS[i],.64)
			park.box(at+Vector3.UP*5.3,Vector3(radius*.74,.3,.6),park.dark)
		# Closed leaves take the whole service opening. Torn steel stays on the
		# jambs after a breach, clear of the path through the opening.
		var half=radius*.34 if i>=2 else radius*3./roundi(radius/5.)
		var shutter=park.B.add_box(self,"Shutter"+str(i),at+Vector3.UP*2.,Vector3(half*2,6,.44),park.dark)
		var torn=Node3D.new()
		add_child(torn)
		torn.position=at
		wreckage.append(torn)
		for side in [-1,1]:
			for y in [-1.6,0.,1.6]:
				park.B.add_detail(shutter,"Beam",Vector3(half*.5*side,y,0),Vector3(half,.21,.62),park.gold)
				var rail=park.B.add_detail(torn,"BrokenRail",Vector3(side*(half-.71),y+2,.15),Vector3(1.72,.21,.34),park.gold)
				rail.rotation.z=side*(.44+y*.31)
			park.B.add_detail(shutter,"Lock",Vector3(.23*side,0,0),Vector3(.35,6,.7),park.red)
			for j in 6:
				var rib=park.B.add_detail(shutter,"Louver",Vector3(half*.51*side,-2.4+j*.94,0),Vector3(half*.92,.28,.53),park.ink)
				rib.rotation.x=.28
			var end=torn.position+Vector3(half*side,0,0)
			park.B.add_box(self,"Gatepost",end+Vector3.UP*2.6,Vector3(.85,5.4,.9),park.dark)
			for j in 4:
				park.B.add_detail(self,"Stripe",end+Vector3.UP*(.5+j*.43),Vector3(.91,.22,.96),park.gold)
			park.B.add_detail_cylinder(self,"Beacon",end+Vector3.UP*5.46,.26,.26,.32,park.lamp)
		gates.append(shutter)
		var indicator=park.B.add_detail(self,"Power",at+Vector3(0,5,.36),Vector3(4,.28,.3),park.lamp)
		flash.append([indicator,park.aqua,park.lamp,park.ink])
		routes.append(at)
	reset()

func apply(i,state):
	if state not in ["open","breached","intact","unpowered"]: return
	states[SITES[i][0]]=state
	var closed=state in ["intact","unpowered"]
	gates[i].visible=closed
	wreckage[i].visible=state=="breached"
	gates[i].collision_layer=1 if closed else 0
	flash[i][0].material_override=flash[i][3 if state=="unpowered" else 2 if state=="breached" else 1]

func reset():
	next_call=6.
	for i in SITES.size(): apply(i,INITIAL[i])

func tick():
	var time=director.time
	if time<next_call: return
	next_call=time+maxf(3.,11.-time/35.)
	for pair in [[3,60],[6,105]]:
		if time>=pair[1] and gates[pair[0]].visible:
			apply(pair[0],"breached")
			director.sound("thunder",routes[pair[0]],145)
	for id in director.game.mp.fighters():
		var player=director.game.mp.body_of(id)
		if not player: continue
		for a in director.animals:
			if not a.alive or a.kind!=1 or a.target: continue
			if a.number>=56 and gates[6].visible: continue
			var p=player.position
			if p.distance_to(a.position)>minf(145.,58.+time*.45): continue
			# Lead through the rotunda's broad south stair and the service duct.
			if absf(p.x)<42 and absf(p.z)<23 and a.position.z>24:
				p=Vector3(0,32,28 if absf(a.position.x)>5 else 15)
			elif absf(p.x-526)<4 and p.z>500 and p.z<550:
				p.x=526.
			a.goal=p+Vector3.RIGHT*(a.number%3-1)*2.
			a.memory=9.
