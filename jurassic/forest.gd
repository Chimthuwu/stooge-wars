extends RefCounted
# Whole trees share a mesh. Smaller plants are culled in 160 m patches.
var rng = RandomNumberGenerator.new()
var st:SurfaceTool
var groups = {}
var models = []
var leaf = StandardMaterial3D.new()

func tri(a,b,c,tint):
	st.set_color(tint)
	st.set_normal(((c-a).cross(b-a)).normalized().lerp(Vector3.UP,.56).normalized())
	for p in [a,b,c]:
		st.add_vertex(p)

func stem(a,b,r,t):
	for j in 6:
		var v = Vector3.RIGHT.rotated(Vector3.UP,j*TAU/6)
		var w = v.rotated(Vector3.UP,TAU/6)
		tri(a+v*r,b+v*r*.6,b+w*r*.6,t)
		tri(a+v*r,b+w*r*.6,a+w*r,t.darkened(.14))

func plant(kind):
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(leaf)
	var palm = kind == 1
	var bush = kind == 2
	var top = Vector3(1,14,0) if palm else Vector3(0,11,0)
	var bark = Color("694931")
	if not bush:
		stem(Vector3.DOWN*2,top,.39 if palm else .72,bark)
		for j in 5:
			stem(Vector3.RIGHT.rotated(Vector3.UP,j*1.25)*1.6-Vector3.UP,Vector3.UP*2,.32,bark)
	if not palm and not bush:
		for j in 9:
			var center = top+Vector3(4.2,rng.randf_range(-3,3),0).rotated(Vector3.UP,j*2.4)
			stem(top*.55,center,.27,bark)
			var green = Color("246037").lerp(Color("8ba63a"),rng.randf()*.65)
			for k in 7:
				var a = Vector3.RIGHT.rotated(Vector3.UP,k*TAU/7)
				var b = a.rotated(Vector3.UP,TAU/7)
				var v = center+a*(3.1+sin(k*8)*.65)
				var w = center+b*(3.1+sin((k+1)*8)*.65)
				tri(v,w,center+Vector3.UP*2.3,green.darkened(rng.randf()*.25))
				tri(w,v,center-Vector3.UP*1.55,green.darkened(.44))
				tri(v,w,(v+w)/2+a*1.15-Vector3.UP*rng.randf()*2,green)
			if j%3==0:
				stem(center-Vector3.UP*6,center,.065,Color("374620"))
		# Hanging vines and epiphytes under the crown.
		for j in 7:
			var start=top+Vector3(rng.randf_range(-4,4),rng.randf_range(-1,1),rng.randf_range(-4,4))
			var end=start-Vector3(0,rng.randf_range(3,9),0)
			stem(start,end,.05,Color("2f5423"))
			for k in 3:
				var q=start.lerp(end,(k+1)/4.)
				tri(q,q+Vector3(rng.randf_range(-.4,.4),.2,rng.randf_range(-.4,.4)),q-Vector3(0,.4,0),Color("3f7a32"))
	else:
		var origin = Vector3.ZERO if bush else top
		for j in 17:
			var d = Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
			var side = d.cross(Vector3.UP)
			var green = Color("1a522e").lerp(Color("a9bd34"),rng.randf()*.66)
			var prev = origin
			for k in range(1,7):
				var f=k/6.0
				var at=origin+d*f*5.5+Vector3.UP*f*(6+sin(j*4)*2-7*f)
				var w=side*(1.15*sin(f*2.7))
				for s in [-1,1]:
					var tip=at+w*s-Vector3.UP*.45
					tri(prev,at,tip,green)
					tri(prev,tip,tip-d*.75,green.darkened(.17))
				prev=at
	var out=st.commit()
	if kind==0:
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var crown=StandardMaterial3D.new()
		crown.albedo_texture=preload("res://sky/batch.gd").leaves()
		crown.albedo_color=Color("529343")
		crown.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		crown.cull_mode=BaseMaterial3D.CULL_DISABLED
		st.set_material(crown)
		for j in 24:
			var d=Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
			var c=top+d*5.8+Vector3.UP*sin(j*2.4)*2.5
			for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
				st.set_uv(uv)
				st.set_normal((d+Vector3.UP).normalized())
				st.add_vertex(c+d.cross(Vector3.UP)*(uv.x-.5)*7+(Vector3.DOWN+d*.58)*(uv.y-.5)*6)
		st.commit(out)
	return out

func build(root,t):
	rng.seed = 711
	leaf.vertex_color_use_as_albedo=true
	leaf.cull_mode=BaseMaterial3D.CULL_DISABLED
	models=[plant(0),plant(1),plant(2)]
	var fern = load("res://jurassic/cycad.glb").instantiate()
	models.append(fern.find_children("*","MeshInstance3D",true,false)[0].mesh)
	fern.free()
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(leaf)
	for i in 5:
		var a=Vector3(7,11,0).rotated(Vector3.UP,i*TAU/5)
		var b=a.rotated(Vector3.UP,TAU/5)
		tri(a,b,Vector3.UP*16,Color("335e2d"))
		tri(b,a,Vector3.UP*4,Color("214723"))
	models.append(st.commit())
	var patch = FastNoiseLite.new()
	patch.frequency=.011
	for i in 136000:
		var x = rng.randf_range(-1450,1450)
		var z = rng.randf_range(-1480,1480)
		var idx=t.index(x,z)
		if t.heights[idx]<2 or t.road[idx]<10: continue
		var p=Vector2(x,z)
		if abs(x-549)<28 and abs(z+92)<43 or abs(x+310)<23 and abs(z+100)<26: continue
		if abs(x+56)<11 and abs(z-29)<13: continue
		if p.distance_to(Vector2(-60,-542))<244 and rng.randf()>.026: continue
		if abs(x)<56 and abs(z)<57 or abs(x-1180)<76 and abs(z-200)<75: continue
		if abs(x+780)<46 and abs(z-280)<60 or abs(x-510)<46 and abs(z-528)<37: continue
		if abs(x+320)<32 and abs(z)<32 or abs(x+750)<42 and abs(z+280)<42: continue
		if abs(x-420)<92 and abs(z+56)<92 and rng.randf()>.17: continue
		var kind=0 if rng.randf()>.35 else 1
		if i>61000: kind=2 if rng.randf()>.13 else 3
		if patch.get_noise_2d(x,z)<-.24 and rng.randf()>.3: continue
		put(kind,Vector3(x,t.y(x,z)-.2,z),rng.randf_range(.67,1.55))
	for i in 40:
		var x=rng.randf_range(8,28)*(1 if i%2 else -1)
		var z=rng.randf_range(-4,28)
		put(i%2,Vector3(x-320,31.9,z),rng.randf_range(.5,.9))
	for i in 320:
		var x=rng.randf_range(-30,30)
		var z=rng.randf_range(1,28)
		if abs(x)>6:
			put(2,Vector3(x-320,31.9,z),rng.randf_range(.36,1.05))
	for i in 160:
		var p=Vector3(rng.randf_range(11,27)*(1 if i%2 else -1),32,rng.randf_range(182,211))
		put(3,p,rng.randf_range(.8,1.43))
	# Tree proxies take over at the same distance as the original grove.
	var game = root.get_parent()
	var modest: bool = game != null and "settings" in game and game.settings != null and game.settings.effects <= 1
	var reach := [240,210,115,75] if modest else [430,360,165,95]
	for key in groups:
		var batch=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=models[key.z]
		mm.instance_count=groups[key].size()
		for j in mm.instance_count:
			mm.set_instance_transform(j,groups[key][j])
		batch.multimesh=mm
		if key.z<2:
			trunks(root,groups[key],key.z)
			var far=MultiMeshInstance3D.new()
			var copies=MultiMesh.new()
			copies.transform_format=MultiMesh.TRANSFORM_3D
			copies.mesh=models[4]
			copies.instance_count=mm.instance_count
			for j in copies.instance_count:
				copies.set_instance_transform(j,groups[key][j])
			far.multimesh=copies
			far.visibility_range_begin=reach[key.z] - 8
			far.visibility_range_end=1200 if modest else 3000
			far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(far)
		batch.visibility_range_end=reach[key.z]
		if modest: batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(batch)

func put(k,p,scale_factor):
	var key=Vector3i(floori(p.x/160),floori(p.z/160),k)
	if not groups.has(key): groups[key]=[]
	var scale=scale_factor*(.33 if k==2 else 1.)
	groups[key].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),p))

# One collision mesh per forest patch keeps the trunks solid for rays, cars and animals.
func trunks(root,transforms,kind):
	var faces=PackedVector3Array()
	var radius=.56 if kind==0 else .32
	for frame in transforms:
		var axis=Vector3(0,10,0) if kind==0 else Vector3(1,13,0)
		for j in 4:
			var a=Vector3.RIGHT.rotated(Vector3.UP,j*PI/2)*radius
			var b=a.rotated(Vector3.UP,PI/2)
			var bottom=frame*(a-Vector3.UP)
			var top=frame*(a+axis)
			var end=frame*(b+axis)
			faces.append_array(PackedVector3Array([bottom,top,end,bottom,end,frame*(b-Vector3.UP)]))
	var body=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=ConcavePolygonShape3D.new()
	shape.shape.set_faces(faces)
	body.add_child(shape)
	root.add_child(body)
