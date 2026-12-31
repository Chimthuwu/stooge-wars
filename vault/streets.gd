extends "res://vault/layout.gd"
# Offline dressing shared between the three street maps.
const Props := preload("res://destruction/props.gd")
const SOURCE = "res://vault/sources/"

# While the big city borrows Fogbound and the bayou (tools/metro_bake.gd) they are the places they were
# before the Hogpocalypse: sound walls and fresh paint, no boards, no wrecks, trees in leaf.
static var living := false
static var unfenced := false      # the horror as it was, but with a city round it: no flood fences
const SOUND := {"Concrete_Barricade_Texture": ["asphalt_02", "c4c6c8"], "Shed_Corrugated_Texture": ["corrugated_iron_02", "a9b4ae"], "Concrete_Floor_Texture": ["painted_plaster_wall", "d9cdb6"],
	"Shed_Plate_Texture": ["corrugated_iron_02", "8a9ea6"], "Pallet-Texture": ["weathered_planks", "c4ab86"]}

static func surface(texture: String, tint: String, metres := 0.0):
	if living and SOUND.has(texture):
		var fresh := StandardMaterial3D.new()
		var kind: Array = SOUND[texture]
		fresh.albedo_texture = load("res://art/surface/%s_a.jpg" % kind[0])
		fresh.normal_enabled = true
		fresh.normal_texture = load("res://art/surface/%s_n.jpg" % kind[0])
		fresh.albedo_color = Color(kind[1])
		fresh.roughness = 0.84
		fresh.set_meta("tile", metres if metres > 0 else 3.0)
		return fresh
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(SOURCE+texture+("" if "." in texture else ".png"))
	m.albedo_color = Color(tint)
	m.roughness = 0.84
	if metres > 0: m.set_meta("tile",metres)
	return m

# Bake box UVs at a consistent world scale before the static geometry is joined.
static func tile_boxes(root):
	for part in root.find_children("*","MeshInstance3D",true,false):
		var m = part.material_override
		if not part.mesh is BoxMesh or not m or not m.has_meta("tile"): continue
		var a = part.mesh.surface_get_arrays(0)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			var v: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
			var offset := Vector2(0.5,0.5)
			if abs(n.y)>0.5: offset += Vector2(v.x,v.z)/float(m.get_meta("tile"))
			elif abs(n.x)>0.5: offset += Vector2(-v.z*n.x,-v.y)/float(m.get_meta("tile"))
			else: offset += Vector2(v.x*n.z,-v.y)/float(m.get_meta("tile"))
			uv[i] = offset
		a[Mesh.ARRAY_TEX_UV] = uv
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		part.mesh = mesh

static func vehicle(s, model: String, pos: Vector3, angle: float):
	var src = load(SOURCE+model+".fbx").instantiate()
	var part = src.find_children("*","MeshInstance3D",true,false)[0]
	var turn := Basis(Vector3.UP,angle)
	var bounds3: AABB = part.transform*part.get_aabb()
	var scale_factor := 1.0 if model=="Car_1_R" else 0.83
	var center := bounds3.get_center()
	center.y = bounds3.position.y
	var car := MeshInstance3D.new()
	car.mesh = part.mesh
	car.transform = Transform3D(turn.scaled(Vector3.ONE*scale_factor),pos-turn*center*scale_factor)*part.transform
	var key = "paint_"+model
	if not s.mats.has(key): s.mats[key] = surface(model+"_128x128_Color","c8d4dc")
	car.material_override = s.mats[key]
	s.root.add_child(car)
	src.free()
	var size := bounds3.size*scale_factor
	var body := StaticBody3D.new()
	body.rotation.y = angle
	body.position = pos
	s.root.add_child(body)
	for high in [false,true]:
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size*Vector3(0.96,0.48,0.52 if high else 0.96)
		col.position.y = size.y*(0.72 if high else 0.24)
		col.shape = box
		body.add_child(col)

static func wire(s,a: Vector3,b: Vector3,mat,slack := 1.4):
	var prev := a
	for j in range(1,9):
		var t := j/8.0
		var p := a.lerp(b,t)-Vector3.UP*slack*4*t*(1-t)
		var line = B.add_detail(s.root,"Cable",(p+prev)/2,Vector3(0.048,0.048,p.distance_to(prev)+0.03),mat)
		line.basis = Basis.looking_at(p-prev)
		prev = p

static func frame_window(s,x,y,z,w,h,frame,pane):
	s.trim(x-w/2-0.13,x+w/2+0.13,z,z+0.16,y-0.16,y+h+0.16,frame)
	s.trim(x-w/2,x+w/2,z+0.16,z+0.18,y,y+h,pane)
	for dx in [-0.23,0.23]:
		s.trim(x+w*dx-0.04,x+w*dx+0.04,z+0.18,z+0.24,y,y+h,frame)
	s.trim(x-w/2,x+w/2,z+0.18,z+0.24,y+h*0.7,y+h*0.7+0.07,frame)
	s.trim(x-w/2-0.2,x+w/2+0.2,z,z+0.42,y-0.22,y-0.1,frame)

static func road_paint(s,x,z,concrete,paint):
	var lane = surface("stooge_asphalt","fedee2")
	for d in [-1,1]:
		for i in range(-x,x,16):
			var end := mini(i+16,x)
			for half in [-1,1]:
				s.trim(i,end,d*z,d*z+half*11,0.036,0.052,lane)
		for i in range(-z+11,z-11,16):
			var end := mini(i+16,z-11)
			for half in [-1,1]:
				var mid := Vector3(d*x+half*5.5,0.044,(end+i)*0.5)
				B.add_detail(s.root,"Road",mid,Vector3(end-i,0.016,11),lane,Vector3(0,PI/2,0))
		for side in [-1,1]:
			s.trim(-x+12,x-12,d*z+side*11,d*z+side*11.5,0,0.18,concrete)
			s.trim(d*x+side*11,d*x+side*11.5,-z+12,z-12,0,0.18,concrete)
			for j in 10:
				s.trim(side*(x-18),side*(x-23),d*z-10+j*2,d*z-9+j*2,0.053,0.07,paint)

static func shop_row(s,at: Vector3,yaw: float,count: int,names: Array,colors: Array,style: int):
	var facade := Node3D.new()
	s.root.add_child(facade)
	facade.transform = Transform3D(Basis(Vector3.UP,yaw),at)
	var b = Site.new()
	b.root = facade
	var wall = s.m(Color("223446"))
	var window = s.m(Color("162939"),0.56,0.23)
	var stone = s.m(Color("b8b3a6"))
	var faced = [surface("building.jpg","eee1c6"),surface("building_04.jpg","d6cbd9"),surface("building_02.jpg","b1c3db")]
	var frame = s.m(Color("2b2835"))
	for i in count:
		var n := i+style
		var x := i*16
		var depth := 10+n%4
		var floors := 1+posmod(n*7,3)
		var c: Color = colors[n%colors.size()]
		var accent = s.m(c,0.2,0.72,0.12)
		var neon = s.m(c,0.3,0.6,0.72)
		var h := floors*12+5
		b.box(x,x+15.9,-depth,0,0,h,wall)
		for j in floors:
			b.trim(x,x+15.9,0,0.19,5+j*12,17+j*12,faced[n%3])
			b.trim(x+15.9,x+16,-depth,0,5+j*12,17+j*12,faced[n%3])
			b.trim(x,x+15.9,-depth-0.1,-depth,5+j*12,17+j*12,faced[n%3])
			b.trim(x,x+16,0,0.55,5+j*12,5.32+j*12,stone)
		b.trim(x-0.15,x+16,-depth-0.3,0.54,h,h+0.65,frame)
		b.trim(x+2,x+9,-8,-3,h,h+2,stone)
		b.trim(x+10,x+10.12,-4,-3.9,h,h+6,frame)
		b.trim(x+10.01,x+10.2,-4,-3.8,h+5.9,h+6.1,neon)
		b.trim(x,x+15.9,0,0.45,0,4.95,accent)
		for j in 2:
			frame_window(b,x+3.6+j*8.6,0.48,0.5,5.9,2.5,frame,window)
			for k in 5:
				var xx := x+1.2+j*8.6+k
				b.trim(xx,xx+0.79,0.7,0.76,0.57,0.84+0.53*absf(sin(n+k*3)),neon if k==j else stone)
		b.trim(x+6.8,x+9,0.5,0.76,0,3.16,window)
		b.trim(x+8.4,x+8.5,0.76,0.86,1,1.6,stone)
		if n%2:
			for k in 16:
				B.add_detail(facade,"Canvas",Vector3(x+k+0.5,3.42,1.29),Vector3(1,0.14,2.23),stone if k%2 else accent,Vector3(0.28,0,0))
		else:
			b.trim(x,x+16,0,2.1,3.2,3.5,frame)
			b.trim(x,x+16,2.1,2.2,3.3,3.44,neon)
		b.trim(x+0.15,x+15.72,0.52,0.79,3.68,5.04,frame)
		signboard(b,names[n%names.size()],Vector3(x+8,4.39,0.86),1.03,c.lightened(0.37))
		for dx in [0,15.5]: b.trim(x+dx,x+dx+0.42,0,1,0,5.1,stone)

static func street_light(s,x,z,tint):
	var mark := Props.begin(s)
	var pole = s.m(Color("343442"))
	var bulb = s.m(tint,0,0.8,1.35)
	drum(s,Vector3(x,5,z),0.09,0.18,10,pole)
	drum(s,Vector3(x,0.5,z),0.27,0.4,1,pole)
	s.trim(x-2.7,x+2.7,z-0.28,z+0.28,9.7,10.1,pole)
	for d in [-1,1]: s.trim(x+d*1.1,x+d*2.6,z-0.23,z+0.23,9.56,9.7,bulb)
	Props.end(mark, "lamp")
