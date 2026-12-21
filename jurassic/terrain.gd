extends RefCounted

const SIZE = 801
var heights := PackedFloat32Array()
var road := PackedFloat32Array()
var grain := NoiseTexture2D.new()

func index(x,z):
	return clampi(roundi(x/4.0)+400,0,800)+SIZE*clampi(roundi(z/4.0)+400,0,800)

func y(x,z):
	# Force float division: the spawn tables pass ints, and GDScript's int/int
	# division truncates toward zero, which used to sample the cell one step
	# north-east of the real one for every negative, off-grid coordinate.
	var fx = floorf(x / 4.0)
	var fz = floorf(z / 4.0)
	var i = index(fx * 4.0, fz * 4.0)
	var u = x / 4.0 - fx
	var v = z / 4.0 - fz
	return lerpf(lerpf(heights[i],heights[i+1],u),lerpf(heights[i+SIZE],heights[i+SIZE+1],u),v)

func build(root):
	var survey = load("res://jurassic/survey.png").get_image()
	survey.convert(Image.FORMAT_RGB8)
	var data = survey.get_data()
	heights.resize(SIZE*SIZE)
	road.resize(SIZE*SIZE)
	for i in heights.size():
		heights[i] = (data[i*3]*256+data[i*3+1])*0.01-50
		road[i] = data[i*3+2]/6.0
	var body = StaticBody3D.new()
	var col = CollisionShape3D.new()
	var shape = HeightMapShape3D.new()
	shape.map_width = SIZE
	shape.map_depth = SIZE
	var scaled = heights.duplicate()
	for i in scaled.size():
		scaled[i] *= .25
	shape.map_data = scaled
	col.shape = shape
	body.scale = Vector3.ONE*4
	body.add_child(col)
	root.add_child(body)
	var noise = FastNoiseLite.new()
	noise.frequency = .035
	noise.fractal_octaves = 6
	grain.noise = noise
	grain.seamless = true
	var mat = material("ground")
	mat.set_shader_parameter("grass_tex",load("res://jurassic/leafy_grass.jpg"))
	mat.set_shader_parameter("loam_tex",load("res://jurassic/forest_ground_04.jpg"))
	mat.set_shader_parameter("cliff_tex",load("res://jurassic/rock_pitted_mossy.jpg"))
	var plane = PlaneMesh.new()
	plane.size = Vector2(400,400)
	plane.subdivide_width = 99
	plane.subdivide_depth = 99
	for tx in 8:
		for tz in 8:
			var a = plane.get_mesh_arrays()
			var vs:PackedVector3Array = a[0]
			var ns:PackedVector3Array = a[1]
			var uv:PackedVector2Array = a[4]
			for k in vs.size():
				var p = vs[k]+Vector3(tx*400-1400,0,tz*400-1400)
				var i = index(p.x,p.z)
				p.y = heights[i]
				vs[k] = p
				uv[k] = Vector2(road[i],0)
				ns[k] = Vector3(heights[maxi(0,i-1)]-heights[mini(i+1,641600)],8,heights[maxi(0,i-801)]-heights[mini(i+801,641600)]).normalized()
			a[0] = vs
			a[1] = ns
			a[4] = uv
			var mesh = ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			mesh.surface_set_material(0,mat)
			var piece = MeshInstance3D.new()
			piece.mesh = mesh
			root.add_child(piece)
	for spec in [[Vector3.ZERO,9000],[Vector3(-80,29,-665),350]]:
		var sea = MeshInstance3D.new()
		sea.mesh = PlaneMesh.new()
		sea.mesh.size = Vector2.ONE*spec[1]
		sea.mesh.material = material("water")
		sea.position = spec[0]
		root.add_child(sea)

func material(kind):
	var mat = ShaderMaterial.new()
	mat.shader = load("res://jurassic/"+kind+".gdshader")
	mat.set_shader_parameter("grain",grain)
	return mat
