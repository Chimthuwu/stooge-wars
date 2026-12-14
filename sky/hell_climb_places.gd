extends RefCounted
# The platform builders supply the walking surfaces. These sections build their
# bearing walls, vaults and lower storeys in course coordinates (forward is -Z).
const Sculpt = preload("res://sky/sculpt.gd")
const Gore = preload("res://sky/hell_gore.gd")
const Eyes = preload("res://sky/eyes.gd")
const ASH := Color(0.34,0.33,0.37)
const IRON := Color(0.16,0.22,0.24,0.7)
const HUSK := Color(0.22,0.28,0.26,0.72)
const SILK := Color(0.51,0.65,0.63,0.6)
const IVORY := Color(0.57,0.54,0.46)
const MARROW := Color(0.22,0.19,0.24,0.68)
const TITLES := {2:"The Chain Cloister",5:"The Flooded Scriptorium",8:"The Brood Vault",11:"The Inverted Choir",14:"The Vertebral Bridge",17:"The Last Orbit"}

var level
var shell := Node3D.new()
var masonry
var fabric
var stage: int

func build(owner, parent: Node3D, i: int, top: Vector3, forward: Vector3) -> void:
	level = owner
	stage = i
	shell.name = TITLES[i]
	shell.set_meta("whole",true)
	parent.add_child(shell)
	shell.position = top
	shell.basis = Basis(forward.cross(Vector3.UP),Vector3.UP,-forward)
	masonry = Sculpt.new(400+i)
	fabric = Sculpt.new(660+i)
	match i:
		2: _cloister()
		5: _scriptorium()
		8: _brood_vault()
		11: _inverted_choir()
		14: _vertebral_bridge()
		17: _last_orbit()
	if not masonry.points.is_empty():
		var structure := Gore.node_for(masonry,"Bearing structure")
		if i == 17:
			structure.material_override = _broken_stone()
		shell.add_child(structure)
		# One static concave shape per place. Arches, piers and ribs have the
		# same physical outline as the sculpture, including their openings.
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		collision.shape = structure.mesh.create_trimesh_shape()
		body.add_child(collision)
		shell.add_child(body)
	if not fabric.points.is_empty():
		shell.add_child(Gore.node_for(fabric,"Weave"))

static func p(s: float, x: float, y: float) -> Vector3:
	return Vector3(x,y,-s)

func _eye(at: Vector3, width: float, tint: Color) -> void:
	var eye := Eyes.eye(width,tint)
	eye.position = at
	shell.add_child(eye)
	var light := OmniLight3D.new()
	light.position = at + Vector3.BACK*2
	light.light_color = tint
	light.light_energy = 1.8
	light.omni_range = width*3
	light.distance_fade_enabled = true
	light.distance_fade_begin = 85
	shell.add_child(light)

# A pointed arcade assembled from separate voussoirs. The two jambs extend
# down to the lower walk, so the same elevation reads from either storey.
func _arch(s: float, x: float, floor_y: float, width: float, spring: float, crown: float) -> void:
	var half := width*0.5
	for flank: int in [-1,1]:
		var foot := p(s,x+flank*half,floor_y)
		var shoulder := p(s,x+flank*half,spring)
		masonry.tube([[foot,1.6,1.4],[foot+Vector3.UP*2,1.6,1.4],[foot+Vector3.UP*2.5,1.05,1.05],[shoulder,1.05,1.05]],ASH,8)
		for j in 7:
			var u := j/7.0
			var v := (j+0.97)/7.0
			var a := p(s,x+flank*half*(1-u*u),lerpf(spring,crown,u))
			var b := p(s,x+flank*half*(1-v*v),lerpf(spring,crown,v))
			masonry.tube([[a,1.12,1.35],[b,1.12,1.35]],ASH.lightened(0.025*(j%3)),6)

func _cloister() -> void:
	for s: int in [28,67,99]:
		_arch(s,0,-46,19,10,20)
		for flank: int in [-1,1]:
			var high := p(s,flank*9.5,15)
			var saddle := p(s+11,flank*2,-2.5)
			fabric.tube([[high,0.25,0.25],[high.lerp(saddle,0.52)+Vector3.DOWN*1.8,0.22,0.22],[saddle,0.25,0.25]],IRON,6)
			masonry.plate(p(s,flank*9.5,-43),Vector3(5,3,8),ASH,0.03)
	# One silent occupant looms over the final arch. Its hood repeats
	# the figure at the awakening, now on the scale of a bell tower.
	var vigil := preload("res://sky/hell_tricks.gd")._hooded(202)
	vigil.scale = Vector3.ONE*5.0
	vigil.rotation.y = PI
	vigil.position = p(99,0,20)
	shell.add_child(vigil)
	_eye(p(99,0,18),5.8,Color(0.44,0.83,0.69))

func _scriptorium() -> void:
	# The inside passage runs through stacks. A lower exterior reading gallery
	# skirts the water and rejoins beyond the final bay.
	for s: int in [26,47,66,85,99]:
		_arch(s,0,-45,17,7,14)
		for flank: int in [-1,1]:
			for shelf in 3:
				masonry.plate(p(s,flank*8.5,0.6+shelf*2.3),Vector3(2.6,0.5,9),ASH,0.03)
		var surface := MeshInstance3D.new()
		var water := PlaneMesh.new()
		water.size = Vector2(14,14)
		surface.mesh = water
		surface.material_override = Eyes.mire()
		surface.position = p(s,16,-4.0)
		shell.add_child(surface)
	_eye(p(98,-7,5.8),4.8,Color(0.42,0.67,0.8))

func _brood_vault() -> void:
	# A split exoskeleton straddles the two routes. Its low right-hand row
	# encloses the sunken brood passage. The exposed left-hand lip is broken.
	for j in 6:
		var s := 27.0 + j*14.5
		var h := 11.0+sin(j*PI/5)*9.0
		for flank: int in [-1,1]:
			var foot := p(s,flank*22+4,-45)
			var knee := p(s-1,flank*21+4,1)
			var tip := p(s+3,4+flank*2,h)
			masonry.tube([[foot,1.5,1.1],[knee,2.1,1.6],[p(s+1,4+flank*16,h*0.78),1.8,1.1],[tip,0.45,0.4]],HUSK,8,0.08)
		if j in [1,2,4]:
			var sac := p(s,11,h-5)
			fabric.blob(sac,Vector3(2.3,4,2.2),HUSK,0.12,6,9)
			for k in 5:
				fabric.tube([[p(s+k-2,5+k,h-1),0.07,0.07],[sac+Vector3.UP*1.5,0.055,0.055]],SILK,4)
	_eye(p(82,3,13),6,Color(0.53,0.83,0.57))

func _inverted_choir() -> void:
	# Staircases on the ceiling face the moving room fragments. Empty
	# window frames reveal the same room upside down on the next crossing.
	for s: int in [31,63,96]:
		_arch(s,0,-46,32,12,22)
		for k in 7:
			masonry.plate(p(s+k*1.5-5,6-k*1.8,13+k*0.9),Vector3(7,1.25,2.6),ASH,0.03)
	_eye(p(65,0,18),7,Color(0.67,0.51,0.89))

func _vertebral_bridge() -> void:
	for j in 7:
		var s := 23.0 + j*12.0
		var x := -6.0-sin(j*PI/6)*4
		var socket := p(s,x,-3.3)
		masonry.blob(socket,Vector3(3.5,2.1,5),IVORY,0.12,5,9)
		for flank: int in [-1,1]:
			var hip := p(s+1,x+flank*6,-12)
			var bow := p(s+3,x+flank*(12+j%2*3),6+j%3)
			var tip := p(s+4,x+flank*8,15+j%3)
			masonry.tube([[socket,1.4,1.8],[hip,2.0,2.4],[bow,1,1.4],[tip,0.06,0.1]],IVORY,8,0.065)
		fabric.tube([[socket,1.1,1.1],[p(s+6,x,-6),0.75,0.75],[p(s+12,x,-3.3),1.1,1.1]],MARROW,7,0.12)
	_eye(p(92,-17,10),5.2,Color(0.7,0.77,0.91))

func _last_orbit() -> void:
	# Each anchor sits inside a fractured orbital socket. Leave the centre
	# of each ring empty along the line the player fires and releases.
	for j in 3:
		var s := 55.0+j*36
		for flank: int in [-1,1]:
			var arc: Array = []
			for k in 12:
				var a := lerpf(-1.1,1.38,k/11.0)
				arc.append([p(s+sin(a)*2,flank*cos(a)*(9+j),9+sin(a)*(12+j)),0.9,1.4])
			masonry.tube(arc,IVORY,6,0.04)
			for fragment in 3:
				var centre := p(s+fragment*1.2,flank*(10+j+fragment),-11-fragment*4)
				fabric.plate(centre,Vector3(1.6,2.7,1.8),ASH,0.04)
# The upper hive lip and the spinal route have octagonal, load-bearing crowns.
# Mesh and convex collision are generated from the same three rings of points.
static func crown(level, node: Node3D, top: Vector3, ahead: Vector3, length: float, width: float, hive: bool) -> void:
	var sc := Sculpt.new(length+width)
	var silhouette := [Vector2(-0.72,-1),Vector2(0.72,-1),Vector2(1,-0.68),Vector2(1,0.66),Vector2(0.72,1),Vector2(-0.72,1),Vector2(-1,0.66),Vector2(-1,-0.68)]
	var rings: Array = []
	var hull := PackedVector3Array()
	var side := ahead.cross(Vector3.UP)
	for tier in 3:
		var rim := PackedVector3Array()
		for corner: Vector2 in silhouette:
			var scale: float = [1.0,1.02,0.52][tier]
			var depth: float = [0.0,0.8,3.4][tier]
			var pt := (ahead*corner.y*length + side*corner.x*width)*0.5*scale - Vector3.UP*depth
			rim.append(pt)
			hull.append(pt)
		rings.append(rim)
	var colour := HUSK if hive else IVORY
	var inside := Vector3.DOWN*1.5
	for j in 8:
		var next := (j+1)%8
		sc._tri(Vector3.ZERO,rings[0][j],rings[0][next],colour,colour,colour,inside)
		for tier in 2:
			var c := SILK if hive and tier == 0 else colour.darkened(0.18*tier)
			sc._tri(rings[tier][j],rings[tier][next],rings[tier+1][next],c,c,c,inside)
			sc._tri(rings[tier][j],rings[tier+1][next],rings[tier+1][j],c,c,c,inside)
		sc._tri(Vector3.DOWN*3.4,rings[2][next],rings[2][j],colour,colour,colour,inside)
	var body := StaticBody3D.new()
	body.name = "Carapace" if hive else "Vertebra"
	node.add_child(body)
	body.position = top
	body.add_child(Gore.node_for(sc,"Crown"))
	var shape := ConvexPolygonShape3D.new()
	shape.points = hull
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var extent := ahead.abs()*length+side.abs()*width
	level.platforms.append({"name":body.name,"top":top,"size":Vector2(extent.x,extent.z)})
# The undercroft is centred on the long return walk. All its jambs stand
# away from the lift column at s=0. A short colonnade frames the approach
# from the far end, with light on the actual stone where a player must turn.
func lower_storey(owner, parent: Node3D, i: int, top: Vector3, ahead: Vector3, side: Vector3, long_course: bool) -> void:
	level = owner
	shell.name = "Lower storey"
	parent.add_child(shell)
	shell.position = top
	shell.basis = Basis(ahead.cross(Vector3.UP),Vector3.UP,-ahead)
	var sign_x := signf(ahead.cross(Vector3.UP).dot(side))
	masonry = Sculpt.new(701+i)
	var stations := [32,59,88] if long_course else [-20,20]
	for station: int in stations:
		var x := sign_x * 25
		if i <= 6:
			_arch(station,x,-48,18,-38,-30)
			# A second arcade is visible through the ravine below the floor.
			_arch(station,sign_x*45,-100,14,-89,-83)
		elif i <= 13:
			var root := p(station,sign_x*36,-99)
			var split := p(station+2,sign_x*38,-65)
			for finger: int in [-1,1]:
				var seat := p(station+finger*8,sign_x*34,-45)
				masonry.tube([[root,2.8,2.0],[split,2.2,1.7],[seat,1.4,1.0],[seat+Vector3.UP*10,0.22,0.34]],HUSK,7,0.09)
				masonry.blob(seat+Vector3.DOWN*3,Vector3(2.3,3.5,1.5),HUSK,0.12,4,7)
		else:
			var socket := p(station,sign_x*39,-99)
			var ridge := p(station+3,sign_x*39,-45)
			masonry.tube([[socket,2.0,1.6],[p(station-6,sign_x*47,-72),1.5,2.8],[ridge,2.1,2.8],[p(station+5,sign_x*29,-34),0.09,0.1]],IVORY,8,0.07)
	var walls := Gore.node_for(masonry,"Undercroft")
	shell.add_child(walls)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = walls.mesh.create_trimesh_shape()
	body.add_child(shape)
	shell.add_child(body)
	# Set the eye just behind the plate. From the far gallery its light
	# marks the turn, while the full column above the plate stays clear.
	_eye(p(-5.5,sign_x*26,-40),3.4,Color(0.43,0.79,0.74))

static var broken: ShaderMaterial

static func _broken_stone() -> ShaderMaterial:
	if broken:
		return broken
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec2 uv=vec2(local.z+local.x,local.y)*2.8;
	vec2 cell=floor(uv);
	vec2 pixel=floor(fract(uv)*vec2(5.0,7.0));
	float glyph=mod(abs(cell.x+3.0*cell.y),4.0);
	float ink=0.0;
	if(glyph<1.0){ink=float(pixel.y==3.0 || pixel.x==2.0);}
	else if(glyph<2.0){ink=float(pixel.x==1.0 || pixel.y==1.0 || pixel.y==5.0);}
	else if(glyph<3.0){ink=float(pixel.x==mod(pixel.y,4.0));}
	else{ink=float(pixel.y==1.0 || pixel.y==4.0);}
	ink*=float(pixel.x<4.0 && pixel.y<6.0);
	float band=smoothstep(0.1,0.8,sin(local.y*0.6+local.z*0.14));
	vec3 stone=mix(vec3(0.2,0.22,0.27),vec3(0.55,0.65,0.69),band*ink);
	ALBEDO=stone; EMISSION=stone*(0.2+0.55*band*ink); ROUGHNESS=0.83;
}
"""
	broken = ShaderMaterial.new()
	broken.shader = shader
	return broken
# Climb the hollow shaft from the preceding landing to the bottom gallery.
# Sloping wall walks use a single oriented box for both the tread and the
# drawn surface. Later shafts have interrupted treads and require jumping.
static func _walkway(owner, parent: Node3D, a: Vector3, b: Vector3, width: float, gap: float, surface: Material) -> void:
	var run := b-a
	var side := Vector3.UP.cross(run).normalized()
	var normal := run.normalized().cross(side)
	var box := Vector3(width,1.0,run.length()-gap)
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.transform = Transform3D(Basis(side,normal,run.normalized()),(a+b)*0.5-normal*0.5)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box
	collision.shape = shape
	body.add_child(collision)
	owner.world.decoration(body,Vector3.ZERO,owner.world.box_mesh(box),surface)
	owner.world.decoration(body,Vector3.ZERO,owner.world._edge_mesh(box),owner.world.glow(Color(0.25,0.46,0.44)))

func shaft(owner, parent: Node3D, i: int, lower: Vector3, gallery: Vector3, along: Vector3, incoming: Vector3) -> void:
	var radius := 11.0
	var exit := gallery + along*36
	var centre := exit + along*radius
	var entrance := Vector3(exit.x,lower.y,exit.z)
	var from := lower.direction_to(entrance)
	var edge := lower + from*(17.0/maxf(absf(from.x),absf(from.z)))
	var width := 4.0 if i == 4 else 3.4
	var route: Array = [edge]
	var shaft_centre := Vector3(incoming.x,edge.y,incoming.z)
	var near := Geometry3D.get_closest_point_to_segment(shaft_centre,edge,entrance)
	if near.distance_to(shaft_centre) < 12:
		var sideways := from.cross(Vector3.UP)
		if sideways.dot(near-shaft_centre)<0:
			sideways = -sideways
		route.append(shaft_centre+sideways*17-from*7)
		route.append(shaft_centre+sideways*17+from*7)
	route.append(entrance)
	for k in range(1,route.size()):
		_walkway(owner,parent,route[k-1],route[k],5.2,-1.2,owner.climb_stone)
	var previous := entrance
	for k in range(1,25):
		var fraction := k/24.0
		# Wound the other way round the shaft: clockwise, the second step's width hung over the
		# walkway in at head height and walled the way up off a few metres before the first ramp.
		var tangent := (-along).rotated(Vector3.UP,-TAU*2*fraction)
		var pt := centre + tangent*radius
		pt.y = lerpf(lower.y,gallery.y,fraction)
		var gap := 2.6 if i != 4 and k%4 == 2 else -0.65
		_walkway(owner,parent,previous,pt,width,gap,owner.bone_material if i == 16 else owner.climb_stone)
		route.append((previous+pt)*0.5)
		previous = pt
	var sill := gallery + along*26
	_walkway(owner,parent,exit,sill,5.0,-0.5,owner.climb_stone)
	route.append(sill)
	owner.routes["shaft %d" % i] = route
	var spire = Sculpt.new(514+i)
	for k in 6:
		var out := along.rotated(Vector3.UP,k*TAU/6)
		var foot := Vector3(centre.x,lower.y,centre.z)+out*(radius+3)
		var head := foot+Vector3.UP*(gallery.y-lower.y+9)
		var colour := ASH if i == 4 else (HUSK if i == 10 else IVORY)
		spire.tube([[foot,1.5,1.8],[foot.lerp(head,0.38)+out*1.6,1.2,1.3],[head-out*0.4,0.8,0.9],[head-out*4+Vector3.UP*5,0.2,0.4]],colour,8,0.05)
		if i == 4:
			for high: int in [14,36]:
				var start := foot+Vector3.UP*high
				var end := start+(out.rotated(Vector3.UP,TAU/6)-out)*(radius+3)
				spire.tube([[start,0.75,0.8],[start.lerp(end,0.5)+Vector3.UP*4,0.6,0.7],[end,0.75,0.8]],ASH,6)
	parent.add_child(Gore.node_for(spire,"Shaft piers"))
