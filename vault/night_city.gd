extends "res://vault/streets.gd"
# Buildings beyond the boundary are a single set of baked surfaces. Window
# patterns use a separate seed so baking a skyline never changes weapon rolls.
static func skyline(s,half_x,half_z,coast):
	var rng := RandomNumberGenerator.new()
	rng.seed = 930 if coast else 164
	var wall = surface("building_04.jpg","41536e" if coast else "735b4b",18)
	var concrete = surface("Concrete_Barricade_Texture","506277" if coast else "655956",7)
	var dark = s.m(Color("101626"))
	var panes = [s.m(Color("6f9ba2"),0,1,0.42),s.m(Color("dda874"),0,1,0.62),s.m(Color("7d899e"),0,1,0.18)]
	var accent = s.m(Color("ec3065" if coast else "ff562a"),0,1,0.83)
	for side in range(3 if coast else 4):
		var row = Site.new()
		row.root = Node3D.new()
		s.root.add_child(row.root)
		var width: int = half_x if side in [0,3] else half_z
		row.root.position = [Vector3(0,0,-half_z),Vector3(half_x,0,0),Vector3(-half_x,0,0),Vector3(0,0,half_z)][side]
		row.root.rotation.y = [0,-PI/2,PI/2,PI][side]
		for i in range(-width,width,31):
			var x := i+rng.randi_range(-3,3)
			var w := rng.randi_range(17,27)
			var h := rng.randi_range(7,30 if coast else 21)*4
			var z := -rng.randi_range(1,26)
			row.trim(x,x+w,z-22,z,-5,h,wall if i%3 else concrete)
			row.trim(x-0.5,x+w+0.5,z-22,z+0.7,h,h+1.3,dark)
			row.trim(x+3,x+11,z-14,z-4,h,h+5,concrete)
			for j in range(4,h,4):
				for k in range(1,w-2,3):
					if rng.randf()<0.23:
						row.trim(x+k,x+k+1.6,z,z+0.12,j,j+1.68,panes[rng.randi_range(0,2)])
			if i%3:
				row.trim(x+4,x+4.35,z-4,z-3.65,h,h+13,dark)
				row.trim(x+3.9,x+4.45,z-4.1,z-3.55,h+13,h+13.8,accent)
			if i%4==0:
				for dx in [0,w-1]:
					row.trim(x+dx,x+dx+0.32,z,z+0.28,6,h,accent)
			if i%2==0:
				row.trim(x-3,x+w+3,z-8,z-1,h-3,h,concrete)
				for y in range(8,h,12):
					row.trim(x,x+w,z,z+0.35,y,y+0.35,dark)

static func truss(s,a: Vector3,b: Vector3,width: float,mat):
	var beam = B.add_detail(s.root,"Brace",(a+b)/2,Vector3(width,width,a.distance_to(b)),mat)
	beam.basis = Basis.looking_at(b-a,Vector3.RIGHT if absf((b-a).normalized().y)>0.98 else Vector3.UP)

static func viaduct(s,z,h,half,columns,paint):
	var stone = surface("Concrete_Floor_Texture","7d7e80",6)
	var iron = s.m(Color("232831"))
	s.box(-half,half,z-5,z+5,h-1,h,stone)
	for x in columns:
		s.box(x-1.8,x+1.8,z-2,z+2,0,h-1,stone)
		for d in [-1,1]:
			truss(s,Vector3(x,h-8,z),Vector3(x+d*8,h-1,z),2.4,stone)
			s.trim(x-1.85,x+1.85,z-2.05,z+2.05,3,3.6,paint)
	for d in [-1,1]:
		s.trim(-half,half,z+4*d,z+4.8*d,h-2.4,h-1,iron)
		s.trim(-half,half,z+4.96*d,z+5.1*d,h-0.86,h-0.62,paint)
		s.trim(-half,half,z+4.5*d,z+4.65*d,h+0.9,h+1.06,iron)
		for x in range(-half,half,6):
			s.trim(x,x+0.18,z+4.48*d,z+4.7*d,h,h+1.12,iron)
			s.trim(x,x+4,z+2*d,z+2.2*d,h,h+0.12,iron)
	for x in range(-half,half,28):
		s.trim(x,x+0.3,z-4,z-3.7,h,h+6,iron)
		s.trim(x,x+0.3,z-4,z+4,h+5.7,h+6,iron)
		s.trim(x,x+0.34,z-2,z+2,h+5.45,h+5.7,paint)

static func cargo(s,x,z,mat,ink,light):
	s.box(x-5,x+5,z-2,z+2,0,3.6,mat)
	for d in [-1,1]:
		for j in 12:
			var xx: float = x-4.8+j*0.86
			s.trim(xx,xx+0.12,z+1.99*d,z+2.1*d,0,3.6,ink)
		s.trim(x-5,x+5,z+2*d,z+2.15*d,3.45,3.6,ink)
		s.trim(x-4,x-1,z+2.11*d,z+2.14*d,2.6,2.85,light)

# Where a viaduct along x goes into a building: a tower standing over the end of the track, open to
# it, dark inside. `side` is which end of the line it is; the coaches are put out inside it.
static func portal(s,side,x,z,h,wall,stone):
	var dark = s.m(Color("0b0d12"),0,1)
	var out: float = side*(x+34)
	var near: float = side*x
	s.box(near,out,z-11,z-5.6,0,h+20,wall)
	s.box(near,out,z+5.6,z+11,0,h+20,wall)
	s.box(near,out,z-5.6,z+5.6,h+8,h+20,wall)
	s.box(near,out,z-5.6,z+5.6,0,h-1,wall)
	s.box(out-side*0.6,out,z-5.6,z+5.6,h-1,h+8,dark)
	s.trim(near+side*4,out,z-5.6,z-5.5,h-1,h+8,dark)
	s.trim(near+side*4,out,z+5.5,z+5.6,h-1,h+8,dark)
	s.trim(near+side*4,out,z-5.5,z+5.5,h+7.9,h+8,dark)
	for d in [-1,1]:
		s.trim(near-side*0.5,near+side*0.6,z+5.6*d,z+6.8*d,h-1,h+9.2,stone)
	s.trim(near-side*0.5,near+side*0.6,z-6.8,z+6.8,h+8,h+9.2,stone)
	s.trim(near-side*0.3,out+side*0.3,z-11.3,z+11.3,h+20,h+20.9,stone)
	for d in [-1,1]:
		for y in range(5,h+18,5):
			for i in 5:
				var wx: float = near+side*(4+i*6)
				s.trim(wx,wx+side*3,z+11*d,z+11.06*d,y,y+2.4,s.m(Color("e9b578") if (y+i*3)%4==0 else Color("202b3d"),0,0.6,0.5 if (y+i*3)%4==0 else 0.0))
