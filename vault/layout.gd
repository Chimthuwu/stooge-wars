extends RefCounted
const B = preload("res://arena_builder.gd")
const Site = preload("res://arena_site.gd")

static func signboard(s, text, pos, size, color, yaw := 0.0):
	Site.Facade.new(s.root,pos,yaw).sign_text(text,Vector3.ZERO,size,color)

static func drum(s, pos, top, bottom, h, mat, rotation := Vector3.ZERO):
	return B.add_detail_cylinder(s.root,"Drum",pos,top,bottom,h,mat,rotation)

static func ring(s, pos, r, thickness, height, mat, count := 32):
	for i in count:
		var a := TAU*i/count
		B.add_detail(s.root,"Band",pos+Vector3(sin(a),0,cos(a))*r,Vector3(r*TAU/count+0.08,height,thickness),mat,Vector3(0,a,0))

static func route(s, points, roads := false):
	var chain := []
	for key in points:
		s.node(key, points[key])
		if roads: s.vnode(key,points[key])
		chain.append(key)
	s.chain(chain)
	if roads: s.vchain(chain)

static func circuit(s,x,z,tar,paint):
	var pts := {}
	for d in [-1,1]:
		s.trim(-x-12,x+12,z*d-12,z*d+12,0,0.035,tar)
		s.trim(d*x-12,d*x+12,-z+12,z-12,0,0.035,tar)
		for i in range(-x+20,x-10,12):
			s.trim(i,i+5,z*d-0.15,z*d+0.15,0.04,0.07,paint)
		for i in range(-z+20,z-10,12):
			s.trim(d*x-0.15,d*x+0.15,i,i+5,0.04,0.07,paint)
		for kind in ["car","bike"]:
			s.vspawns.append({"kind":kind,"pos":Vector3(-d*(x-40),0,d*z+(5 if kind=="bike" else -5)),"yaw":-d*PI/2})
	for d in [1,-1]:
		pts[str(d)+"A"] = Vector3(-d*(x-12),0,d*z)
		pts[str(d)+"B"] = Vector3(0,0,d*z)
		pts[str(d)+"C"] = Vector3(d*(x-12),0,d*z)
		pts[str(d)+"D"] = Vector3(d*x,0,d*(z-12))
		pts[str(d)+"E"] = Vector3(d*x,0,0)
		pts[str(d)+"F"] = Vector3(d*x,0,-d*(z-12))
	var dense := {}
	var last := ""
	for key in pts:
		if last:
			var steps := ceili(pts[last].distance_to(pts[key])/20)
			for i in range(1,steps):
				dense[last+"_"+str(i)] = pts[last].lerp(pts[key],float(i)/steps)
		dense[key] = pts[key]
		last = key
	route(s,dense,true)
	s.chain(["-1F","1A"])
	s.vchain(["-1F","1A"])
	s.spawns = [Vector3(-x+20,0.2,z),Vector3(x-20,0.2,-z),Vector3(x,0.2,24),Vector3(-x,0.2,-24),Vector3(40,0.2,z),Vector3(-40,0.2,-z)]
	for pt in pts.values(): s.spots.append(pt+Vector3.UP*0.8)

static func bounds(s,x,z,mat):
	for d in [-1,1]:
		s.box(d*x,d*(x+1),-z,z,0,3,mat)
		s.box(-x,x,d*z,d*(z+1),0,3,mat)
