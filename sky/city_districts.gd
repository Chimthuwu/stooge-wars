extends RefCounted

const Paths = preload("res://sky/paths.gd")
const B = preload("res://sky/biomes.gd")
const NAMES := {1:"RAIN CATHEDRAL", 3:"THE CORRUPTION", 5:"WHITEOUT", 6:"THE FRACTURE", 7:"THE CARTRIDGE", 8:"THE PROFANE"}
const ACCENTS := {1:"9bec54", 3:"27ffe2", 5:"94dfff", 6:"ff8567", 7:"ffce37", 8:"ff4417"}
const STONE := {1:"59442b", 3:"172745", 5:"519ab0", 6:"514451", 7:"492193", 8:"35242a"}
var sites := []
var street := []
var transfers := []
var launches: Array[Dictionary] = []
var perches := []
var origin: Vector3
var movers := []
var world
var clock := 0.0
var art := SurfaceTool.new()
var seedling := RandomNumberGenerator.new()
var accent: Color
var stone: Color

func build(city) -> void:
	world = city
	var taken := {}
	for entry in city.special_platforms:
		var pos: Vector3 = entry[1]
		taken[Vector2i(floori(pos.x / city.BLOCK), floori(pos.z / city.BLOCK))] = true
		_hub(pos, entry[0])
	for entry in [[B.ARCADE,Vector2i(2,-2)], [B.SNOW,Vector2i(-3,-2)], [B.GLITCH,Vector2i(3,3)]]:
		var best := INF
		var choice := Vector2i.ZERO
		for x in range(-5, 6):
			for z in range(-5, 6):
				var key := Vector2i(x,z)
				var score := key.distance_to(entry[1])
				if score < best and not taken.has(key) and city._fit_for_a_special(city.tower(x,z)):
					best = score
					choice = key
		if best == INF:
			continue
		taken[choice] = true
		var roof := Vector3((choice.x+0.5)*city.BLOCK, city.tower(choice.x,choice.y).top, (choice.y+0.5)*city.BLOCK)
		var gate = city.block(city, roof+Vector3.UP*0.3, Vector3(18,0.6,18), city.dark, 1, 0, true)
		gate.set_meta("fate",entry[0])
		_hub(roof+Vector3.UP*0.6, entry[0])
	_crossings(taken)

# Cross at the height of the higher roof. Keep the last gap above the lower
# parapet within one double jump. Never run a span through a third block.
func _crossings(taken: Dictionary) -> void:
	var used := {}
	for site in sites:
		var center: Vector3 = site.base
		var key := Vector2i(floori(center.x/world.BLOCK),floori(center.z/world.BLOCK))
		for side in [-1,1]:
			var dst := key+Vector2i(side,0)
			if taken.has(dst) or used.has(dst):
				continue
			var roof: Dictionary = world.tower(dst.x,dst.y)
			if not world._fit_for_a_special(roof) or absf(roof.top-center.y-4.5)>6.5:
				continue
			var a := center+Vector3(14*side,4.5,0)
			var b := Vector3(center.x+side*(world.BLOCK-6.0),roof.top+0.5,center.z)
			for i in range(1,7):
				var point := a.lerp(b,i/6.0)
				var deck = world.block(world,point-Vector3.UP*0.24,Vector3(3.7,0.48,3.1),world.matte(Color(STONE[site.kind])),1,0,true)
				deck.set_meta("fate",site.kind if i<6 else B.PLAIN)
				if i == 4:
					world.add_loot(point+Vector3.UP,"ammo",true)
			used[dst]=true
			world._label(a+Vector3.UP*2.7,"ROOF CROSSING",Color(ACCENTS[site.kind]))
			break

# Each side has nine fixed jumps. The lift is optional and its swept volume
# stays inside the half circle, clear of both routes.
func _hub(base: Vector3, kind: int) -> void:
	origin = base
	seedling.seed = hash(base)
	accent = Color(ACCENTS[kind])
	stone = Color(STONE[kind])
	art = SurfaceTool.new()
	art.begin(Mesh.PRIMITIVE_TRIANGLES)
	var group := Node3D.new()
	group.name = "District%d" % sites.size()
	group.position = base
	world.add_child(group)
	var finish := Vector3(0,9,-14)
	var routes := []
	for side in [-1,1]:
		var route := []
		for i in range(1,10):
			var a := PI*i/10.0
			var p := Vector3(side*14*sin(a),0.9*i,14*cos(a))
			# Preserve both approach jumps and crossing anchors. The right fork
			# follows a different contour in each district.
			if side == 1 and i > 1 and i != 5:
				match kind:
					B.ARCADE: p.x = roundf(p.x / 3.0) * 3.0
					B.GLITCH: p.x += 1.7 if i % 2 else -1.1
					B.SNOW: p.x += sin(2*a) * 1.8
					B.JUNGLE: p.x += sin(a*4) * 1.55
					B.PSYCH: p.x += sin(a*5) * 2.0
					B.HORROR: p.x = minf(15, p.x * 1.24)
			var size := Vector3(4.4 if i%3 else 5.2,0.65,3.6)
			if side == 1 and i in [2,4,7]:
				size = Vector3(2.4,0.65,4.2) if kind != B.ARCADE else Vector3(3.4,0.65,3.4)
			var deck: StaticBody3D
			if kind == B.JUNGLE:
				deck = world.disc(group,p-Vector3.UP*0.325,2.35,0.65,world.matte(stone))
			else:
				deck = world.block(group,p-Vector3.UP*0.325,size,world.matte(stone),-1,side*a,true)
			deck.set_meta("fate",kind)
			if side == 1 and i in [3,6,8] and kind in [B.PSYCH,B.ARCADE,B.HORROR]:
				deck.set_meta("path",{B.PSYCH:Paths.PSYCHE,B.ARCADE:Paths.FLESH,B.HORROR:Paths.RUINS}[kind])
				deck.set_meta("whole",true)
				world.decoration(deck,Vector3(0,0.33,0),world.box_mesh(Vector3(3.7,0.035,0.32)),world.glow(accent))
			if kind == B.SNOW:
				deck.set_meta("path",Paths.FROST if side==1 else Paths.VINE)
				if side==-1:
					deck.set_meta("snow_grip",true)
					deck.get_child(1).material_override=world.matte(Color("d3eeee"))
			route.append(base+p)
			var out := Vector3(side*sin(a),0,cos(a))
			_beam(p-out*1.6-Vector3.UP*0.13,p+out*1.6-Vector3.UP*0.13,0.09,accent,6)
			_beam(p-Vector3.UP*0.55,p-out*2.6-Vector3.UP*2.2,0.23,stone.lightened(0.1))
			if kind == B.JUNGLE:
				_frond(p+out*1.8,out,2.4)
				_vine(p+out*1.7,4.0+i*0.6)
			if kind == B.SNOW:
				for j in 5:
					var q := p + out*(j-2)*0.65
					_tube(q-Vector3.UP*0.5,q-Vector3.UP*seedling.randf_range(1.5,4.8),0.26,0.02,accent,5)
			if i == 5:
				world.add_loot(base+p+Vector3.UP, "ammo" if side==1 else "health",true)
		routes.append(route)
	var landing = world.block(group,finish-Vector3.UP*0.5,Vector3(12,1,9),world.matte(stone),1,0,true)
	landing.set_meta("fate",kind)
	world.add_loot(base+finish+Vector3.UP, {1:"nailer",3:"arc",5:"rail",6:"glaive",7:"plasma",8:"thump"}[kind],true)
	var start := Vector3(0,0.4,-7.1)
	var lift := AnimatableBody3D.new()
	group.add_child(lift)
	lift.position = start
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4,0.45,3.6)
	shape.shape = box
	lift.add_child(shape)
	world.decoration(lift, Vector3.ZERO,world.box_mesh(box.size),world.matte(stone))
	world.decoration(lift,Vector3(0,0.18,1.8),world.box_mesh(Vector3(4,0.1,0.1)),world.glow(accent))
	lift.set_meta("fate",kind)
	movers.append([lift,start,kind])
	_landmark(finish,kind)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	art.generate_normals()
	world.decoration(group,Vector3.ZERO,art.commit(),mat)
	world._label(base+finish+Vector3.UP*5,NAMES[kind],accent)
	sites.append({"base":base,"finish":base+finish,"routes":routes,"kind":kind})

func tick(dt: float) -> void:
	clock += dt
	for row in movers:
		var phase := clock*0.85
		var f := smoothstep(0.06,0.94,0.5-0.5*cos(phase))
		var dx := 1.6*sin(phase) if row[2] in [B.GLITCH,B.ARCADE] else 0.0
		row[0].position = row[1]+Vector3(dx,8.35*f,0)

func _beam(a: Vector3,b: Vector3,r: float,c: Color,n:=6) -> void:
	_tube(a,b,r,r,c,n)

func _tube(a: Vector3,b: Vector3,r: float,t: float,c: Color,n:=7) -> void:
	var y := (b-a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x)<0.9 else Vector3.UP).normalized()
	var z := x.cross(y)
	for i in n:
		var u := x*cos(TAU*i/n)+z*sin(TAU*i/n)
		var v := x*cos(TAU*(i+1)/n)+z*sin(TAU*(i+1)/n)
		_quad(a+u*r,a+v*r,b+v*t,b+u*t,c)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color) -> void:
	art.set_color(color)
	for p in [a,b,c,a,c,d]:
		art.add_vertex(p)

func _box(at: Vector3, size: Vector3, color: Color) -> void:
	var h := size*0.5
	for axis in 3:
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		var c := Vector3.ZERO
		a[axis] = h[axis]
		b[(axis+1)%3] = h[(axis+1)%3]
		c[(axis+2)%3] = h[(axis+2)%3]
		for sign_x in [-1,1]:
			var p: Vector3 = at+a*sign_x
			_quad(p-b-c,p+b-c,p+b+c,p-b+c,color)

func _vine(p:Vector3,length:float) -> void:
	var prev := p
	for i in range(1,9):
		var q := p+Vector3(0.36*sin(i*0.9),-length*i/8.0,0.25*cos(i))
		_beam(prev,q,0.08,Color("456627"),4)
		var tip := q+Vector3(0.48*(-1 if i%2 else 1),-0.62,0.1)
		_quad(q,q.lerp(tip,0.5)+Vector3.UP*0.24,tip,q.lerp(tip,0.5)-Vector3.UP*0.24,Color("84bb39"))
		prev=q

func _frond(p:Vector3,out:Vector3,length:float) -> void:
	var cross := out.cross(Vector3.UP)
	var prev := p
	for j in range(1,8):
		var f := j/7.0
		var q := p+length*(out*f+Vector3.UP*(0.42*sin(f*PI)-0.16*f))
		for side in [-1,1]:
			var edge: Vector3 = length*(cross*side*0.19*sin(PI*(f-0.07))+out*0.12-Vector3.UP*0.09)
			_quad(prev,q,q+edge,prev+edge*0.83,Color("65a837") if side==1 else Color("389054"))
		prev=q

func _landmark(p:Vector3,k:int) -> void:
	var up := Vector3.UP
	var rear := p+Vector3(0,0,-3)
	match k:
		B.JUNGLE:
			for i in 12:
				var d := Vector3(cos(i*TAU/12),0,sin(i*TAU/12))
				var foot := rear+d*3
				var elbow := foot+up*(10+i%4)+d*0.8
				var fork := elbow+d*(6+i%5)+up*4
				_tube(foot-up*10,elbow,1.33,0.83,stone.darkened(0.1*(i%3)),9)
				_tube(foot-up*10,foot+d*1.7-up*25,1.25,0.05,stone)
				for j in 3:
					var shoot := elbow.lerp(fork,j*0.33)
					_frond(shoot,d.rotated(up,1.7*j),3.7)
					_tube(shoot,shoot+up*1.2,0.35,0.02,Color("f46460"),5)
				_tube(elbow,fork,0.94,0.24,stone,9)
				_tube(foot+up*3,foot+d*5-up*8,0.85,0.15,stone)
				_vine(fork,8+i%6)
				if i in [2,3,4]:
					perches.append(origin+fork)
				for j in 12:
					_frond(fork,d.rotated(up,j*TAU/12),seedling.randf_range(4,8))
		B.ARCADE:
			_box(rear+up*6,Vector3(10,12,3),stone)
			_box(rear+up*7+Vector3.BACK*1.6,Vector3(9,7,0.4),Color("100c2d"))
			var pixels := ["00100100","01111110","11011011","11111111","01011010","10000001"]
			for i in 6:
				for j in 8:
					if pixels[i][j]=="1":
						_box(rear+Vector3(j-3.5,9.5-i,1.95),Vector3.ONE*0.96,accent if i<4 else Color("ff499e"))
			for j in 7:
				_box(rear+Vector3(j-3,12.5,1),Vector3.ONE,Color("61faff"))
		B.SNOW:
			for i in 17:
				var a := i*PI/16
				var q := rear+Vector3(cos(a)*6,0,-sin(a)*4)
				_tube(q-up*2,q+Vector3(cos(a)*2,4+sin(a)*14,0),1.12,0.05,accent.lerp(Color.WHITE,i%4*0.22),5)
		B.GLITCH:
			for i in 48:
				var q := rear+Vector3(seedling.randf_range(-5,5),i*0.36,seedling.randf_range(-2,0))
				_box(q,Vector3(seedling.randf_range(1,6),0.44,1.2),[accent,stone,Color("fa2796"),stone][i%4])
		B.PSYCH:
			for i in 10:
				var frame := rear+Vector3(sin(i)*0.8,5,-i*1.35)
				var right := Vector3.RIGHT.rotated(Vector3.BACK,i*0.12)*4
				var high := up.rotated(Vector3.BACK,i*0.12)*5
				for side in [-1,1]:
					_beam(frame+right*side-high,frame+right*side+high,0.37,stone)
					_beam(frame+high*side-right,frame+high*side+right,0.28,accent)
			var eye := rear+Vector3(0,5,-12)
			for i in 24:
				var angle := i*TAU/24
				_beam(eye,eye+Vector3(2*cos(angle),1.1*sin(angle),0),0.18,Color("fff6ca"))
			_box(eye+Vector3.BACK*0.25,Vector3(0.56,1.86,0.4),Color("1c1222"))
		B.HORROR:
			for side in [-1,1]:
				var tower := rear+Vector3(side*4,0,0)
				_tube(tower-up*7,tower+up*12,1.4,1.1,stone,8)
				_tube(tower+up*12,tower+up*21,1.45,0.02,stone,8)
				for i in 4:
					var a := tower+Vector3(0,6+i,-i)
					_beam(a,rear+Vector3(0,12+i,-i),0.36,accent if i==0 else stone)
				for i in 8:
					var a := tower+Vector3(0,1+i,1.3)
					_box(a,Vector3(0.32,0.84,0.2),accent)
				for j in 16:
					var center := tower+Vector3(side*j*0.61,8-j*0.68,0)
					var long_axis := Vector3(side*0.48,-0.55,0)
					var short_axis := Vector3.BACK*0.26 if j%2 else Vector3(0.18,side*0.18,0)
					var prev := center+long_axis
					for link in range(1,13):
						var angle := link*TAU/12
						var point := center+long_axis*cos(angle)+short_axis*sin(angle)
						_beam(prev,point,0.082,Color("926857"),5)
						prev=point
			for i in 32:
				var d := Vector3(cos(i*TAU/32),0,sin(i*TAU/32))
				_beam(p+d*3+up*0.04,p+d.rotated(up,-TAU/32)*3+up*0.04,0.07,accent)

# Platform zero meets the road along z=0, then the block deliberately reserved
# for the descent gate. The ordinary City spawn and the Journey exit share it.
func build_interchange(journey: bool) -> void:
	var zero: Vector3 = world.depths.zero
	var root := Node3D.new()
	root.name = "The Interchange"
	world.add_child(root)
	var metal = world.matte(Color("39364c"))
	var light = world.glow(Color("51cbb4"))
	var edge := zero.x - 15.0
	if not journey:
		world.block(root,zero+Vector3(-9,-0.6,0),Vector3(12,1.2,4),metal,2,0,true)
	street.append(Vector3(edge+1,0,zero.z))
	for i in range(1,11):
		var at := Vector3(lerpf(edge,-22,i/10.0),i*1.22,zero.z+sin(i*PI*0.5)*1.5)
		street.append(at)
		var width := 5.0 if i in [4,8,10] else 3.6
		world.block(root,at-Vector3.UP*0.6,Vector3(width,1.2,4.3),metal,2,0,true)
		if i in [4,8,10]:
			for s in [-1,1]:
				world.block(root,at+Vector3(0,2.8,s*2.4),Vector3(1,6,0.5),metal,-1,0,true)
			world.block(root,at+Vector3.UP*5.8,Vector3(1,0.5,5.3),metal,2,0,true)
	# The lower walk catches misses and returns to the foot of the broken stair.
	for i in 10:
		var p: Vector3 = street[i].lerp(street[i+1],0.5)
		p.z = zero.z
		world.block(root,p-Vector3.UP*5.8,Vector3(5.62,1,9),metal,-1,0,true)
	var first: Vector3 = street[0]
	for i in 3:
		world.block(root,first+Vector3(-2, -4.1+i*1.55, 5.5-i*1.7),Vector3(3,0.7,1.6),metal,2,0,true)
	var start := Vector3(-22,12.2,8)
	world.block(root,start-Vector3.UP,Vector3(9,2,8),metal,2,0,true)
	var origin := start
	for tier in 4:
		var y := lerpf(start.y,600.0,(tier+1)/4.0)
		var target := Vector3(-30,y,35) if tier%2==0 else Vector3(-14,y,8)
		if tier==3:
			target = Vector3(-22,y,17.5)
		launches.append({"pos":origin+Vector3.UP*0.1,"radius":2.15,"impulse":sqrt(60*(y-origin.y+35)),"quiet":true})
		world.decoration(root,origin+Vector3.UP*0.08,world.box_mesh(Vector3(3,0.14,3)),light,PI/4)
		var run := [target]
		if tier<3:
			var dir: int = 1 if tier%2==0 else -1
			for j in 4:
				var at := target+Vector3(dir*j*5.4,j*0.94,1.4*sin(j*PI*0.5))
				if j>0:
					run.append(at)
				var size := 3.5 if j in [1,2] else 6.8
				world.block(root,at-Vector3.UP,Vector3(size,2,size),metal,2,0,true)
				if j in [0,3]:
					world.block(root,at-Vector3.UP*6,Vector3(1.5,9,1.5),metal,2,0,true)
			origin=run.back()
		transfers.append(run)
	world._label(start+Vector3.UP*3.8,"ROOFTOPS   ↑",Color("80ded3"))
	world.Batch.merge(root)
