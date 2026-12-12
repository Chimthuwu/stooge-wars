extends RefCounted
# The authored ground of Crawling Out of Hell: every platform, wall and passage is placed by hand
# round the Furnace Throne (platform -1000), all with real collision. Nothing here is random.
#
#   THE WAKING PIT      the throne platform (sky/depths.gd) and the four ways off it
#   THE MEAT TUNNEL     north: a walled, roofed passage with a side nook, into
#   THE OSSUARY         a bone chamber with two upper ledges (west and east) reached by hops
#   THE CHAINWORKS      east: a chain of platforms over the void to an island held by an elite;
#                       from it a long chain runs down to the guardian's domain (a second way in)
#   THE DROWNED CHAMBER west: a chain stepping down to a low island (a dead end with rewards)
#   THE GUARDIAN'S DOMAIN south: a chain of platforms to a wide floor with four pillars
#   THE ASCENT          a spiral of platforms round the domain, hidden and without collision
#                       until the guardian is dead (sky/hell_campaign.gd raises it)
#
# Distances are set for the player's jump: a single jump rises 2.2 m and a double jump about 4 m,
# so no step up is more than 2 m and no gap more than about 6 m edge to edge.

const ROCK := Color(0.075, 0.075, 0.08)       # charcoal stone
const BONE := Color(0.3, 0.27, 0.22)           # dull bone
const CONCRETE := Color(0.082, 0.08, 0.083)     # dirty concrete walls
const RIM := Color(0.55, 0.07, 0.03)

const Gore = preload("res://sky/hell_gore.gd")
const Sculpt = preload("res://sky/sculpt.gd")

var world
var depths
var start := Vector3.ZERO          # the middle of the top of the throne platform
var root: Node3D
var ascent_root: Node3D
var ascent: Array = []             # [{node, top, size}] from the lowest up
var pickups: Array = []
var encounters: Array = []         # {id, center, radius, defs: [[kind, offset]], boss, elite}
var platforms: Array = []          # {name, top, size}: the walkable places, for tests and maps
var routes: Dictionary = {}        # name -> Array of top-middle points to walk, in order
var stages: Array = []             # the climb above the spiral: {node, top, size, region, pad}
var stage_nodes: Array = []
var pads: Array = []               # jump pads for arena_info
var seals := Node3D.new()
var threshold := Area3D.new()
var gate := Node3D.new()
var gore_spiral: Array[MeshInstance3D] = []
var gore_stages: Array[MeshInstance3D] = []
var lights: Array = []
var climb_stone: ShaderMaterial
var rock_material: StandardMaterial3D
var bone_material: StandardMaterial3D
var wall_material: StandardMaterial3D
var edge_material: StandardMaterial3D

func at(x: float, y: float, z: float) -> Vector3:
	return start + Vector3(x, y, z)

func build(owner_world, throne_top: Vector3) -> void:
	world = owner_world
	depths = world.depths
	start = throne_top
	rock_material = world.matte(ROCK)
	climb_stone = _cut_stone()
	bone_material = world.matte(BONE)
	wall_material = world.matte(CONCRETE)
	edge_material = world.glow(RIM)
	root = Node3D.new()
	root.name = "HellLevel"
	world.add_child(root)
	_awakening()
	_tunnel()
	_drain_loop()
	_ossuary()
	root.add_child(seals)
	for x in [-23.5, 23.5]:
		_block(seals, at(x, 4.5, 0), Vector3(2, 9, 15))
	_block(seals, at(0, 4.5, 23.5), Vector3(15, 9, 2))
	_slab(root,"north sill",at(0,0,-23),Vector2(14,4))
	_threshold()
	_chainworks()
	_drowned()
	_domain()
	_ascent()
	_stages()
	_landmarks()
	_storytelling()
	_gore()
	world.Batch.merge(root, [ascent_root, seals, gate] + stage_nodes)

# ---------------------------------------------------------------- pieces

# A walkable slab: `top` is the middle of its upper face.
func _cut_stone() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
float hash2(vec2 q) { return fract(sin(dot(q,vec2(21.71,81.37)))*4713.27); }
void fragment() {
	// Select a projection from world derivatives, so blocks
	// keep their bedding as the player turns.
	vec3 n = abs(normalize(cross(dFdx(p),dFdy(p))));
	vec2 q = n.y>0.7 ? p.xz : (n.x>n.z ? p.zy : p.xy);
	q *= vec2(0.27,0.49);
	q.x += 0.5*mod(floor(q.y),2.0);
	vec2 brick = floor(q);
	vec2 edge = 0.5-abs(fract(q)-0.5);
	float grain = hash2(floor(p.xz*9.0)+floor(p.y*9.0));
	float mortar = smoothstep(0.012,0.035,min(edge.x,edge.y)+grain*0.014);
	float mineral = 0.78+0.21*hash2(brick)+0.11*grain;
	float veins = smoothstep(0.55,0.93,sin(q.x*2.8+sin(q.y*1.6))*cos(q.y*3.2+q.x));
	vec3 stone = mix(vec3(0.123,0.114,0.119),vec3(0.128,0.052,0.048),veins*0.68)*mineral;
	ALBEDO = stone*mix(0.42,1.0,mortar);
	ROUGHNESS = 0.91-veins*0.14;
	EMISSION = stone*0.16;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _slab(parent: Node3D, label: String, top: Vector3, size: Vector2, thick: float = 2.0, surface: Material = null) -> Node3D:
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	var middle := top - Vector3(0, thick * 0.5, 0)
	var box := Vector3(size.x, thick, size.y)
	depths._solid(node, middle, box)
	world.decoration(node, middle, world.box_mesh(box), surface if surface else rock_material)
	world.decoration(node, middle, world._edge_mesh(box), edge_material)
	platforms.append({"name": label, "top": top, "size": size})
	return node

# A wall, roof or pillar: solid, with no lit edge.
func _block(parent: Node3D, middle: Vector3, size: Vector3, material: Material = null) -> void:
	depths._solid(parent, middle, size)
	world.decoration(parent, middle, world.box_mesh(size), material if material else rock_material)

# Platforms in a line from one point towards another, no more than `gap` apart.
func _chain(parent: Node3D, label: String, from: Vector3, to: Vector3, size: float) -> Array:
	var d := to - from
	var length := Vector2(d.x, d.z).length()
	var count := maxi(1, roundi(length / (size + 3.2)))
	var tops: Array = []
	for i in range(1, count + 1):
		var top := from + d * (float(i) / count)
		_slab(parent, "%s %d" % [label, i], top, Vector2(size, size))
		tops.append(top)
	return tops

func _loot(top: Vector3, kind: String) -> void:
	pickups.append({"pos": top + Vector3(0, 0.7, 0), "kind": kind, "fixed": true})

func _encounter(id: String, centre: Vector3, radius: float, defs: Array, boss := false, elite := false) -> void:
	encounters.append({"id": id, "center": centre, "radius": radius, "defs": defs, "boss": boss, "elite": elite})

# ---------------------------------------------------------------- the awakening

# Burial vault inside the throne deck. Three blocked exits become shortcuts
# after the eastern Ossuary gate opens. The fourth leads into the drain.
func _awakening() -> void:
	var node := Node3D.new()
	node.name = "Awakening"
	root.add_child(node)
	var wall := 23.5
	var high := 14.0
	var door := 7.0                      # half width of a doorway
	var dark = world.matte(Color(0.03, 0.03, 0.035))
	# A charcoal floor laid just over the throne step, whose own surface is the furnace.
	_slab(node, "hall floor", at(0, 0.06, 0), Vector2(44, 44), 0.3)
	# Roof, and the four walls each in two pieces round a door.
	_block(node, at(0, high + 0.5, 0), Vector3(wall * 2 + 4, 1, wall * 2 + 4), dark)
	for side in [-1.0, 1.0]:
		var span := wall - door
		var centre := door + span * 0.5
		for part in [-1.0, 1.0]:
			_block(node, at(side * wall, high * 0.5, part * centre), Vector3(2, high, span), wall_material)   # east, west
			if not (side == 1.0 and part == -1.0):   # the south-west piece has the alcove's gap in it
				_block(node, at(part * centre, high * 0.5, side * wall), Vector3(span, high, 2), wall_material)   # south, north
		# Lintels over the doors.
		_block(node, at(side * wall, high - 2.5, 0), Vector3(2, 5, door * 2), wall_material)
		_block(node, at(0, high - 2.5, side * wall), Vector3(door * 2, 5, 2), wall_material)
	# Thresholds: the platform's edge (22 m) to the first slab of each way out.
	_slab(node, "east threshold", at(24.5, 0, 0), Vector2(6, 14), 2.0)
	_slab(node, "west threshold", at(-24.5, 0, 0), Vector2(6, 14), 2.0)
	_slab(node, "south threshold", at(0, 0, 24.5), Vector2(14, 6), 2.0)
	# A crushed burial vault divides the waking cell from the service gallery.
	# The low soffit ends abruptly over a tall well at the mouth of the north aisle.
	_block(node, at(1,5.7,4), Vector3(21,3,18))
	_block(node, at(7,5,-9), Vector3(9,10,6))
	_block(node, at(-6,4,-3), Vector3(3,8,19))
	_block(node, at(15,5,9), Vector3(9,10,7))
	_block(node, at(-14,2,5), Vector3(9,4,8))
	for i in 5:
		_block(node,at(4+i*0.9,3.7+i*0.45,-3),Vector3(1,1.2,9))
	_loot(at(14,0,-17),"energy")
	# A stair up the west wall to a gallery: six steps, 0.75 m each, then a 6 m ledge.
	for i in 6:
		_block(node, at(-9.0 - i * 1.0, 0.375 * (i + 1), -16.0), Vector3(1.0, 0.75 * (i + 1), 4.0), rock_material)
	var gallery := _slab(node, "gallery", at(-18.5, 4.5, -16), Vector2(8, 8), 1.0)
	_block(node, at(-23, 6.5, -16), Vector3(0.6, 4, 8), wall_material)
	_loot(at(-18.5, 4.5, -16), "health")
	_loot(at(-18.5, 4.5, -13), "ammo")
	# The alcove: a gap in the south wall's west half (6 m wide, 4 m high) into a dark side room that
	# is not on the way to anything. It holds the first gun.
	_block(node, at(-21.25, high * 0.5, wall), Vector3(4.5, high, 2), wall_material)
	_block(node, at(-10.0, high * 0.5, wall), Vector3(6.0, high, 2), wall_material)
	_block(node, at(-16, 4 + (high - 4) * 0.5, wall), Vector3(6.4, high - 4, 2), wall_material)
	_slab(node, "alcove", at(-16, 0, 28), Vector2(9, 12), 2.0)
	_block(node, at(-16, 5, 34.5), Vector3(9, 10, 1), wall_material)
	_block(node, at(-20.8, 5, 28.5), Vector3(1, 10, 12), wall_material)
	_block(node, at(-11.2, 5, 28.5), Vector3(1, 10, 12), wall_material)
	_block(node, at(-16, 9.5, 28.5), Vector3(10, 1, 12), dark)
	_loot(at(-16, 0, 31), "shotgun")
	# Four dim lamps, low in the corners; the campaign gutters them.
	for p in [at(-17, 4, 17), at(17, 4, 17), at(17, 4, -17), at(-17, 8, 0)]:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color(0.63, 0.76, 0.64)
		lamp.light_energy = 1.2
		lamp.omni_range = 20.0
		root.add_child(lamp)
		lights.append(lamp)
	routes["awakening_gallery"] = [at(-7, 0, -16), at(-18.5, 4.5, -16)]
	routes["awakening_alcove"] = [at(-16, 0, 15), at(-16, 0, 31)]

# ---------------------------------------------------------------- the north

func _tunnel() -> void:
	var node := Node3D.new()
	node.name = "MeatTunnel"
	root.add_child(node)
	_slab(node, "tunnel floor", at(0, 0, -68.5), Vector2(14, 89))
	# Walls and roof: 9 m high. The west wall has a doorway into a nook.
	for span in [[-24,-47],[-54,-78],[-85,-113]]:
		var z: float = (span[0]+span[1])*0.5
		_block(node,at(8,4.5,z),Vector3(2,9,absf(span[0]-span[1])),wall_material)
	_block(node, at(-8, 4.5, -87.5), Vector3(2, 9, 51), wall_material)
	_block(node, at(-8, 4.5, -37), Vector3(2, 9, 26), wall_material)
	_block(node, at(0, 9.5, -68.5), Vector3(18, 1, 89))
	_slab(node, "tunnel nook", at(-22, 0, -56), Vector2(16, 16))
	_block(node, at(-30.5, 4.5, -56), Vector3(1, 9, 16), wall_material)
	_block(node, at(-22, 4.5, -48.5), Vector3(16, 9, 1), wall_material)
	_block(node, at(-22, 4.5, -63.5), Vector3(16, 9, 1), wall_material)
	_block(node, at(-15,9.5,-56),Vector3(32,1,16))
	_slab(node,"nook entry",at(-11,0,-56),Vector2(7,14))
	for z in [-49,-63]:
		_block(node,at(-11,4.5,z),Vector3(7,9,1))
	_loot(at(-24, 0, -56), "health")
	_loot(at(-20, 0, -56), "ammo")
	# Two rock falls on opposite sides force a switchback. At the third fall,
	# the excavated pocket splits round a central pier and rejoins the drain.
	_block(node, at(3.5,4.5,-37), Vector3(8,9,9))
	_block(node, at(-3.4,4.5,-68), Vector3(8,9,8))
	_block(node, at(0,4.5,-90), Vector3(3.2,9,11))
	_block(node, at(0,6.5,-37), Vector3(14,4,13))
	_block(node, at(0,6.8,-70), Vector3(14,3,16))
	for i in 5:
		_block(node,at(6.8-i*0.65,0.55+i*0.45,-43),Vector3(1,1+i*0.8,3))
	routes["north"] = [at(0,0,-19),at(-4,0,-29),at(-4,0,-44),at(3.8,0,-56),at(4,0,-76),at(4.5,0,-98),at(0,0,-109),at(0,0,-125)]
	_encounter("tunnel", at(-2,0,-46), 19.0, [["hound", Vector3(-2,1.5,-1)], ["hell_crawler",Vector3(5,1.5,-12)]])

# A lower drain skirts the blocked gallery. Two openings feed a tall blind
# ventilation shaft. Its sump is reachable by broken steps and holds a cache.
func _drain_loop() -> void:
	var node := Node3D.new()
	node.name = "Sluice"
	root.add_child(node)
	_block(node,at(15,6,-66),Vector3(16,1,40))
	for z in [-46.5,-85.5]:
		_block(node,at(15,2,z),Vector3(16,8,1))
	_block(node,at(23,2,-57),Vector3(1,8,22))
	_block(node,at(23,2,-81),Vector3(1,8,10))
	_block(node,at(23,4,-72),Vector3(1,4,8))
	_slab(node,"upper sluice",at(14,-0.1,-66),Vector2(14,40))
	_slab(node,"shaft sill",at(22,-0.1,-72),Vector2(4,8))
	for i in 4:
		_slab(node,"broken drain stair",at(25+i*1.5,-0.6-i*0.7,-72),Vector2(1.7,6),1.1)
	_slab(node,"sump",at(34,-3.0,-72),Vector2(9,10))
	for z in [-77.5,-66.5]:
		_block(node,at(31,8,z),Vector3(16,24,1))
	_block(node,at(39,8,-72),Vector3(1,24,12))
	_block(node,at(31,20,-72),Vector3(17,1,13))
	_block(node,at(23,13,-72),Vector3(1,15,12))
	_loot(at(35,-3,-72),"energy")
	var masonry = Sculpt.new(871)
	# Arch voussoirs are individual wedges in a single mesh. A shared static
	# trimesh gives their irregular stone faces the same collision silhouette.
	for z in [-22,-32,-53,-79,-102]:
		for j in 9:
			var a := PI*j/8
			var centre := at(cos(a)*6.8,2.1+sin(a)*4.8,z)
			masonry.plate(centre,Vector3(1.45,2.65,1.7),Color(0.16,0.17,0.145),0.085,Vector3(0,0,a))
		for side in [-1,1]:
			masonry.plate(at(side*6.8,1.05,z),Vector3(1.5,2.3,1.8),Color(0.18,0.18,0.15),0.06)
	# Four blind loculi cut into the burial vault: side jambs, capstones,
	# recessed effigies and a run of marker slabs under the low ceiling.
	for k in 4:
		var z := -2.0 + k*2.7
		var loculus := at(-4.35,1.3,z)
		masonry.plate(loculus+Vector3(0,0,-1),Vector3(0.9,2.4,0.3),Gore.SLAB,0.08)
		masonry.plate(loculus+Vector3(0,1.25,0),Vector3(1.1,0.3,2.4),Gore.SLAB,0.08)
		masonry.plate(loculus+Vector3(0,-0.95,0),Vector3(1.2,0.4,2.35),Gore.SLAB,0.1)
		masonry.blob(loculus+Vector3(0.1,-0.55,-0.62),Vector3(0.25,0.23,0.28),Gore.BONE)
		masonry.blob(loculus+Vector3(0.1,-0.52,0.2),Vector3(0.25,0.19,0.55),Gore.OLD)
	var arch := Gore.node_for(masonry,"Burial arches")
	node.add_child(arch)
	arch.create_trimesh_collision()
	var residue = Sculpt.new(98)
	Gore.growth(residue,at(22.4,2,-60),Vector3.LEFT,1.4)
	Gore.trail(residue,[at(10,0,-50),at(16,0,-58),at(19,0,-71)],0.9)
	Gore.pool(residue,at(33,-2.95,-74),1.6)
	Gore.cage(residue,at(33,19.5,-72),9)
	node.add_child(Gore.node_for(residue,"Sump remains"))
	for p in [at(2,2.6,-11),at(-4.7,3.2,-31),at(14,3,-57),at(34,8,-72),at(2.7,3.1,-90),at(20,4.1,-137)]:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color(0.68,0.78,0.66)
		lamp.omni_range = 12
		node.add_child(lamp)
		lights.append(lamp)
		world.decoration(node,p,world.box_mesh(Vector3(0.16,0.38,0.14)),world.glow(Color(0.47,0.57,0.41)))

func _ossuary() -> void:
	var node := Node3D.new()
	node.name = "Ossuary"
	root.add_child(node)
	_slab(node, "ossuary floor", at(0, 0, -135), Vector2(44, 44))
	_block(node, at(0, 6, -158), Vector3(46, 12, 2), bone_material)
	_block(node, at(-23, 6, -135), Vector3(2, 12, 44), bone_material)
	_block(node, at(0, 12.5, -135), Vector3(48, 1, 47))
	for x in [-15.0,15.0]:
		_block(node, at(x,6,-113),Vector3(16,12,2))
	_block(node, at(0,10.5,-113),Vector3(14,3,2))
	for z in [-150.0,-122.0]:
		_block(node, at(23,6,z), Vector3(2,12,16), bone_material)
	_block(node, at(23,10,-136), Vector3(2,4,14), bone_material)
	for x in [-10.0, 10.0]:
		for z in [-128.0, -143.0]:
			_block(node, at(x, 5, z), Vector3(3, 10, 3), bone_material)
	# Two upper ledges, each by three hops up the wall.
	for side in [-1.0, 1.0]:
		for i in 3:
			_slab(node, "ossuary hop %d" % i, at(side * 17.0, 1.8 + 1.8 * i, -118.0 - 8.0 * i), Vector2(5, 5))
		_slab(node, "ossuary ledge", at(side * 17.0, 5.4, -145), Vector2(12, 12))
	_loot(at(-17, 5.4, -145), "shotgun")
	_loot(at(-14, 5.4, -143), "health")
	_loot(at(17, 5.4, -145), "energy")
	_loot(at(14, 5.4, -143), "ammo")
	_loot(at(0, 0, -150), "health")
	routes["ossuary_west_ledge"] = [at(-17, 1.8, -118), at(-17, 3.6, -126), at(-17, 5.4, -134), at(-17, 5.4, -145)]
	_encounter("ossuary", at(0, 0, -135), 45.0, [["flayed", Vector3(-12, 3, -13)], ["mourner", Vector3(12, 3, -15)], ["spitter", Vector3(0, 5, -5)]])

# A portcullis in the eastern transept opens onto a broken viaduct.
func _threshold() -> void:
	root.add_child(gate)
	_block(gate, at(23,4,-136), Vector3(2.1,8.1,14))
	for z in [-141,-138,-135,-132]:
		_block(gate, at(21.85,4,z), Vector3(0.3,8,0.45), bone_material)
	# A chained wheel covers the stone seam. The relief rises with the shutter.
	var relief = Sculpt.new(661)
	var hub := at(21.52,3.9,-136)
	var wheel: Array = []
	for i in 25:
		var a := TAU*i/24
		var p := hub + Vector3(0,cos(a),sin(a))*2.6
		wheel.append([p,0.15,0.15])
		if i%3 == 0:
			relief.tube([[hub,0.18,0.2],[p,0.09,0.11]],Gore.IRON)
	relief.tube(wheel,Gore.BONE,6,0.08)
	for i in 11:
		var z := -142+i*1.2
		relief.spike(at(21.7,7.7,z),Vector3(-0.1,-1.2-0.35*(i%4),0),0.27,Gore.BONE)
	Gore.bleed(relief,hub+Vector3.UP*0.4,Vector3.BACK,Vector3.LEFT,7,3.2)
	gate.add_child(Gore.node_for(relief,"Seal of the wheel"))
	threshold.position = at(18,4,-136)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(6,8,12)
	threshold.add_child(shape)
	root.add_child(threshold)
	_slab(root,"Processional overlook",at(33,0,-136),Vector2(24,15))
	var relics = Sculpt.new(403)
	for side in [-1,1]:
		var z: float = -136 + side*7
		for i in 3:
			var x := 26.0 + i*6.0
			_block(root,at(x,0.65,z),Vector3(4.7,1.3,0.7),wall_material)
			Gore.bleed(relics,at(x,1.26,z-side*0.37),Vector3.RIGHT,Vector3.FORWARD*side,4,0.96)
			if i != 1:
				Gore.stake(relics,at(x,1.3,z),2.4+i*0.4)
	Gore.trail(relics,[at(23,0.035,-139),at(28,0.035,-138),at(38,0.035,-137.5),at(43,0.035,-132)],0.48)
	root.add_child(Gore.node_for(relics,"Processional remains"))
	var bridge := _chain(root,"Fractured viaduct",at(41,0,-136),at(150,9,-17),10)
	routes["viaduct"] = [at(18,0,-136),at(37,0,-136)] + bridge + [at(150,9,0)]

func indoors(p: Vector3) -> bool:
	var rel := p - start
	if rel.y < -5: return false
	if rel.z <= -113:
		return rel.z >= -159 and absf(rel.x) <= 23 and rel.y < 12.5
	if rel.z <= -24:
		var gallery := absf(rel.x)<8 or (rel.z>=-64 and rel.z<=-48 and rel.x>=-31 and rel.x<0)
		var drain := rel.z>=-86 and rel.z<=-46 and rel.x>=8 and rel.x<=23
		var shaft := absf(rel.z+72)<6 and rel.x>=23 and rel.x<40
		return ((gallery or drain) and rel.y<9.5) or (shaft and rel.y<20)
	return rel.y < 14 and (absf(rel.x)<24 and absf(rel.z)<24 or absf(rel.x+16)<5 and rel.z<35 and rel.z>23)

# ---------------------------------------------------------------- the east

func _chainworks() -> void:
	var node := Node3D.new()
	node.name = "Chainworks"
	root.add_child(node)
	_slab(node, "chainworks first", at(31, 0, 0), Vector2(9, 9))
	var tops := [at(31, 0, 0)] + _chain(node, "chainworks link", at(31, 0, 0), at(126, 9, 0), 9.0)
	var island := at(150, 9, 0)
	_slab(node, "chainworks island", island, Vector2(34, 34))
	for corner in [Vector2(-15, -15), Vector2(15, -15), Vector2(-15, 15), Vector2(15, 15)]:
		_block(node, island + Vector3(corner.x, 6, corner.y), Vector3(2, 12, 2), bone_material)
	_loot(island + Vector3(0, 0, -8), "launcher")
	_loot(island + Vector3(5, 0, 8), "ammo")
	_loot(island + Vector3(-5, 0, 8), "health")
	routes["east"] = tops + [island]
	_encounter("chainworks", island, 55.0, [["abomination", Vector3(0, 5, 0)], ["hell_imp", Vector3(-8, 4, 6)], ["hell_imp", Vector3(8, 4, 6)]], false, true)
	# The long way down to the guardian: a second way into the domain.
	var back := _chain(node, "chain to the domain", island + Vector3(0, 0, 17), at(46, 0.5, 150), 9.0)
	routes["east_to_domain"] = [island] + back

# ---------------------------------------------------------------- the west

func _drowned() -> void:
	var node := Node3D.new()
	node.name = "DrownedChamber"
	root.add_child(node)
	_slab(node, "drowned first", at(-31, 0, 0), Vector2(10, 10))
	var tops := [at(-31, 0, 0)] + _chain(node, "drowned step", at(-31, 0, 0), at(-116, -5, 0), 10.0)
	var island := at(-150, -5, 0)
	_slab(node, "drowned island", island, Vector2(34, 34))
	_loot(island + Vector3(0, 0, 8), "health")
	_loot(island + Vector3(0, 0, -8), "health")
	_loot(island + Vector3(-6, 0, 0), "energy")
	_loot(island + Vector3(6, 0, 4), "ammo")
	routes["west"] = tops + [island]
	_encounter("drowned", island, 50.0, [["stalker", Vector3(-6, 3, 0)], ["stalker", Vector3(6, 3, 2)], ["priest", Vector3(0, 3, -8)], ["hell_imp", Vector3(-4, 4, 6)], ["hell_imp", Vector3(5, 4, -5)]])

# ---------------------------------------------------------------- the south

func _domain() -> void:
	var node := Node3D.new()
	node.name = "GuardianDomain"
	root.add_child(node)
	_slab(node, "approach first", at(0, 0, 31), Vector2(9, 9))
	var tops := [at(0, 0, 31)] + _chain(node, "approach", at(0, 0, 31), at(0, 0, 126), 9.0)
	var floor_top := at(0, 0, 170)
	_slab(node, "domain floor", floor_top, Vector2(80, 80))
	for corner in [Vector2(-34, -34), Vector2(34, -34), Vector2(-34, 34), Vector2(34, 34)]:
		_block(node, floor_top + Vector3(corner.x, 8, corner.y), Vector3(5, 16, 5), bone_material)
	_loot(floor_top + Vector3(-30, 0, -30), "health")
	_loot(floor_top + Vector3(30, 0, -30), "ammo")
	routes["south"] = tops + [floor_top]
	routes["domain"] = floor_top
	_encounter("guardian", floor_top, 48.0, [["archfiend", Vector3(0, 14, 0)]], true)
	
# ---------------------------------------------------------------- the way up

# A spiral of platforms round the domain, one step 2 m above the last, a rest every tenth.
func _ascent() -> void:
	ascent_root = Node3D.new()
	ascent_root.name = "Ascent"
	ascent_root.visible = false
	root.add_child(ascent_root)
	var centre := at(0, 0, 170)
	for i in 40:
		var angle := i * 0.5
		var rest := i % 10 == 9
		var top := centre + Vector3(cos(angle) * 20.0, 2.0 * (i + 1), sin(angle) * 20.0)
		var size := Vector2(10, 10) if rest else Vector2(7, 7)
		var node := _slab(ascent_root, "ascent %d" % i, top, size, 2.0, climb_stone)
		node.visible = false
		depths._set_collisions_enabled(node, false)
		ascent.append({"node": node, "top": top, "size": size})
		if rest:
			_loot(top, "health")
	var angle_end := 40 * 0.5 + 0.35
	var summit := centre + Vector3(cos(angle_end) * 20.0, 82.0, sin(angle_end) * 20.0)
	var node := _slab(ascent_root, "ascent summit", summit, Vector2(14, 14), 2.0, climb_stone)
	node.visible = false
	depths._set_collisions_enabled(node, false)
	ascent.append({"node": node, "top": summit, "size": Vector2(14, 14)})
	# A pale column up the middle of it, to see from the domain once it is raised.
	world.decoration(ascent_root, centre + Vector3(0, 45, 0), world.box_mesh(Vector3(1.2, 90, 1.2)), world.glow(Color(0.5, 0.09, 0.05)))


# ---------------------------------------------------------------- the climb to platform zero

const PAD_RISE := 146.0     # metres between landings; a pad throws you PAD_RISE + 42 up
const STAGES := 20
const REGIONS := [[1, 6, "THE CHAINWORKS"], [7, 13, "THE BLOOD CITADEL"], [14, 20, "THE BONE HEIGHTS"]]

func region_of(i: int) -> String:
	for r in REGIONS:
		if i >= r[0] and i <= r[1]:
			return r[2]
	return ""

# A fixed small wobble from the stage number: the same for everyone.
func _jitter(i: int, salt: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([i, salt, 5150])
	return rng.randf_range(-1.0, 1.0)

func _pad(parent: Node3D, top: Vector3, rise: float) -> void:
	var v := sqrt(2.0 * 30.0 * (rise + 42.0))
	pads.append({"pos": top + Vector3(0, 0.1, 0), "impulse": v, "radius": 2.6, "authored": true, "quiet": true})
	var node := Node3D.new()
	parent.add_child(node)
	var channels = Sculpt.new(302)
	for k in 7:
		var outward := Vector3.RIGHT.rotated(Vector3.UP,k*TAU/7)
		Gore.trail(channels,[outward*2.5,outward*3.2,outward*4.1],0.27)
		channels.spike(outward*3.0,outward*0.54+Vector3.UP*0.18,0.17,Gore.BONE)
	var surround := Gore.node_for(channels,"Carved pad surround")
	surround.position = top + Vector3.UP*0.04
	node.add_child(surround)
	world.decoration(node, top + Vector3(0, 0.12, 0), world._shared(["pad", 1], func():
		var m := CylinderMesh.new()
		m.top_radius = 2.4
		m.bottom_radius = 2.4
		m.height = 0.2
		return m), world.glow(Color(1.0, 0.45, 0.08)))
	world.decoration(node, top + Vector3(0, 0.3, 0), world._shared(["pad ring", 1], func():
		var m := CylinderMesh.new()
		m.top_radius = 1.2
		m.bottom_radius = 1.6
		m.height = 0.25
		return m), world.glow(Color(1.0, 0.85, 0.5)))

# Twenty landings, each 146 m above the last, ending on platform 0. Each rises when the one below
# is reached (sky/hell_campaign.gd). A pad on every landing throws you 42 m above the next, which sits
# to one side: rise clear of it, then fly across and come down on it.
func _stages() -> void:
	var from: Vector3 = ascent[-1].top
	var goal: Vector3 = depths.zero
	_pad(ascent[-1].node, from, PAD_RISE)
	var last := from
	for i in range(1, STAGES + 1):
		var t := float(i) / STAGES
		# A ring of landings round the climb's line, each far enough from the last (36 m and more
		# apart) that the throw rises beside it and not through its underside.
		var ring := 20.0
		var phase := 2.1
		var top := from + (goal - from) * t + Vector3(cos(phase * i) - 1.0, 0, sin(phase * i)) * ring
		top.y = from.y + PAD_RISE * i
		if i == STAGES:
			top = goal
		var node := Node3D.new()
		node.name = "Stage %d" % i
		node.visible = false
		root.add_child(node)
		stage_nodes.append(node)
		# The last is platform 0 itself: its own deck is 7 m wide, too little to land a throw on, so the
		# way up ends on a stone dais laid over it, level with its top.
		var size := Vector2(34, 34) if i < STAGES else Vector2(30, 30)
		_slab(node, "stage %d" % i if i < STAGES else "platform 0 dais", top, size, 3.0, climb_stone)
		_dress(node, top, i)
		if i < STAGES:
			_troop(node, top, i, size)
			_pad(node, top + Vector3(cos(_jitter(i, 3) * PI), 0, sin(_jitter(i, 3) * PI)) * 10.0, PAD_RISE)   # off the middle, where you land
		depths._set_collisions_enabled(node, false)
		var entry := {"node": node, "top": top, "size": size, "region": region_of(i), "index": i}
		stages.append(entry)
		last = top
		# Each landing holds a fight and a reward.
		if i < STAGES:
			var defs: Array = _fight_for(i)
			_encounter("stage %d" % i, top + Vector3(0, 2, 0), 55.0, defs, false, i % 5 == 0)
			_loot(top + Vector3(-11, 0, 11), "health")
			_loot(top + Vector3(11, 0, 11), "ammo" if i % 2 == 0 else "energy")
			if i % 4 == 0:
				_loot(top + Vector3(0, 0, 12), ["sniper", "laser", "shotgun", "launcher"][(i / 4) % 4])

# The climb's own shovers: a troop of hell monkeys on every landing, more of them the higher you
# go. They keep to the landing and go for you from every side, to push you off it.
func _troop(node: Node3D, top: Vector3, i: int, size: Vector2) -> void:
	var count := mini(2 + i / 3, 8)
	var deck := Node3D.new()
	deck.name = "Troop %d" % i
	deck.position = top
	node.add_child(deck)
	for k in count:
		var ape = world.Creature.new()
		deck.add_child(ape)
		ape.setup(world.game, world, ape.HELL, 0.0, size * 0.5, k)
		var a := _jitter(i, 40 + k) * PI + k * 1.7
		ape.position = Vector3(cos(a), 0, sin(a)) * (9.0 + 3.0 * (k % 3))

# What lives on each landing: lighter below, heavier and more mixed above. Imps, crawlers, the flayed,
# spitters and stalkers walk and fight on the landing; an abomination comes from the Blood Citadel up.
func _fight_for(i: int) -> Array:
	var table := [
		[["hell_imp", Vector3(-8, 4, 4)], ["hell_imp", Vector3(8, 4, 4)]],
		[["hound", Vector3(-6, 2, 0)], ["hound", Vector3(6, 2, 3)], ["hell_crawler", Vector3(0, 2, -6)]],
		[["flayed", Vector3(-12, 3, -10)], ["flayed", Vector3(12, 3, -12)]],
		[["spitter", Vector3(-10, 5, 0)], ["spitter", Vector3(10, 5, 0)], ["hell_crawler", Vector3(0, 2, -10)]],
		[["abomination", Vector3(0, 6, -14)], ["hell_imp", Vector3(-6, 4, 2)], ["hell_imp", Vector3(6, 4, 2)]],
		[["stalker", Vector3(-9, 3, -8)], ["stalker", Vector3(9, 3, -8)], ["hell_imp", Vector3(0, 4, 5)]],
		[["flayed", Vector3(-12, 3, -9)], ["hound", Vector3(12, 2, -9)], ["priest", Vector3(0, 5, -14)], ["hell_imp", Vector3(0, 4, 4)]],
	]
	var defs: Array = table[(i - 1) % table.size()].duplicate(true)
	if i >= 8:
		defs.append(["abomination", Vector3(10 * _jitter(i, 7), 6, -12)])
	if i >= 14:
		defs.append(["stalker", Vector3(-10, 3, 6)])
	return defs

# The marks of what happened here, set into the rooms (sky/hell_gore.gd): one mesh per room.
func _gore() -> void:
	for i in ascent.size():
		var step: Dictionary = ascent[i]
		var skin := Gore.landing(i, step.size.x * 0.5, 2.0, false)
		step.node.add_child(skin)
		skin.position = step.top
		gore_spiral.append(skin)
	for entry in stages:
		var skin := Gore.landing(entry.index, entry.size.x * 0.5, 3.0, true)
		entry.node.add_child(skin)
		skin.position = entry.top
		gore_stages.append(skin)
	var hall = Sculpt.new(3.0)
	Gore.pool(hall, at(-11, 0.07, -11), 1.6)                       # at the foot of the stair
	Gore.trail(hall, [at(-11, 0.07, -10), at(-13, 0.07, 0), at(-15, 0.07, 10), at(-16, 0.07, 20), at(-16, 0.07, 31)], 0.5)   # dragged into the alcove
	Gore.pool(hall, at(-16, 0.07, 31), 1.4)
	Gore.bones(hall, at(16, 0.07, -15), 2.2)
	Gore.stake(hall, at(19.5, 0.07, 6), 3.2)
	Gore.bleed(hall, at(1, 13.5, 22.3), Vector3(1, 0, 0), Vector3(0, 0, -1), 8, 6.0)
	Gore.bleed(hall, at(-22.3, 13.5, -4), Vector3(0, 0, 1), Vector3(1, 0, 0), 6, 5.0)
	Gore.growth(hall, at(22.2, 3.0, -8), Vector3(-1, 0, 0), 1.2)
	Gore.growth(hall, at(-22.2, 6.0, 8), Vector3(1, 0, 0), 1.6)
	Gore.cage(hall, at(8, 13.5, 8), 5.0)
	Gore.cage(hall, at(-6, 13.5, -14), 7.0)
	root.add_child(Gore.node_for(hall, "HallGore"))
	var tunnel = Sculpt.new(4.0)
	Gore.trail(tunnel, [at(2, 0.07, -26), at(-1, 0.07, -45), at(1.5, 0.07, -62), at(-1, 0.07, -80), at(0, 0.07, -100), at(0, 0.07, -112)], 0.7)
	Gore.pool(tunnel, at(1, 0.07, -50), 1.2)
	Gore.pool(tunnel, at(-2, 0.07, -92), 1.5)
	for k in 5:
		Gore.growth(tunnel, at(7.1, 2.5 + (k % 3) * 2.0, -34 - k * 15), Vector3(-1, 0, 0), 0.9 + 0.3 * (k % 2))
		Gore.growth(tunnel, at(-7.1, 3.0 + (k % 2) * 3.0, -42 - k * 14), Vector3(1, 0, 0), 0.8)
	for k in 4:
		Gore.bleed(tunnel, at(7.0, 8.5, -30 - k * 22), Vector3(0, 0, 1), Vector3(-1, 0, 0), 5, 5.0)
	Gore.cage(tunnel, at(0, 9.0, -48), 3.0)
	Gore.cage(tunnel, at(1, 9.0, -78), 4.0)
	Gore.stake(tunnel, at(5.5, 0.07, -66), 3.0)
	Gore.bones(tunnel, at(-5.5, 0.07, -104), 1.6)
	Gore.trail(tunnel,[at(-4,0.08,-46),at(-5,0.08,-53),at(-12,0.08,-56),at(-21,0.08,-58)],0.8)
	Gore.bones(tunnel,at(-23,0.07,-60),2.1)
	Gore.growth(tunnel,at(-0.6,1.4,-38),Vector3.LEFT,1.6)
	root.add_child(Gore.node_for(tunnel, "TunnelGore"))
	var ossuary = Sculpt.new(5.0)
	for p in [Vector2(-16, -125), Vector2(15, -127), Vector2(-14, -150), Vector2(12, -148), Vector2(0, -140)]:
		Gore.bones(ossuary, at(p.x, 0.07, p.y), 3.0)
	for p in [Vector2(-6, -126), Vector2(7, -147), Vector2(-20, -136)]:
		Gore.stake(ossuary, at(p.x, 0.07, p.y), 3.6)
	Gore.bleed(ossuary, at(0, 11.5, -156.9), Vector3(1, 0, 0), Vector3(0, 0, 1), 12, 8.0)
	Gore.cage(ossuary, at(-3, 11.5, -135), 4.0)
	Gore.cage(ossuary, at(5, 11.5, -140), 6.0)
	root.add_child(Gore.node_for(ossuary, "OssuaryGore"))
	var island = Sculpt.new(6.0)
	Gore.bones(island, at(143, 9.07, 3), 2.4)
	Gore.stake(island, at(156, 9.07, -5), 3.2)
	Gore.pool(island, at(150, 9.07, 2), 2.0)
	root.add_child(Gore.node_for(island, "IslandGore"))
	var domain = Sculpt.new(7.0)
	var floor_top := at(0, 0, 170)
	Gore.altar(domain, floor_top + Vector3(0, 0.0, 18))
	for k in 6:
		var a := k * TAU / 6.0 + 0.3
		Gore.stake(domain, floor_top + Vector3(cos(a) * 30.0, 0.0, sin(a) * 30.0), 4.0 + 0.5 * (k % 2))
	Gore.pool(domain, floor_top + Vector3(0, 0.0, 22), 3.0)
	root.add_child(Gore.node_for(domain, "DomainGore"))

# The landings pass beside the ruins. All meshes are outside the descent
# axis or attached beneath the deck, leaving the launch and approach clear.
func _dress(node: Node3D, top: Vector3, i: int) -> void:
	var side := -1.0 if i % 2 else 1.0
	var design: String
	var detail = Sculpt.new(312+i)
	if i <= 6:
		design = "bloodworks" if i % 3 else "bridge"
		for k in 2:
			var anchor := Vector3(side*15,-3,-9+k*17)
			for link in 11:
				var p := anchor + Vector3.DOWN * link * 2.3
				var axis := Vector3.RIGHT if link % 2 else Vector3.FORWARD
				detail.tube([[p,0.32,0.32],[p+axis+Vector3.DOWN,0.32,0.32],[p+Vector3.DOWN*2.9,0.32,0.32],[p-axis+Vector3.DOWN,0.32,0.32],[p,0.32,0.32]],Gore.IRON,5)
			Gore.cage(detail,anchor+Vector3.DOWN*26,6)
	elif i <= 13:
		design = ["citadel","gate","cathedral"][i%3]
		for k in 3:
			var p := Vector3(side*16.4,-1.5,-10+k*8)
			detail.spike(p,Vector3(side*3,-18-k*3,0),2.1,Gore.SLAB)
			Gore.bleed(detail,p,Vector3.BACK,Vector3.RIGHT*side,4,7)
	else:
		design = "ribs"
		for k in 5:
			var p := Vector3(side*15.5,-4,-12+k*5)
			detail.tube([[p,1.5,1.2],[p+Vector3(side*5,2,1),1.1,0.9],[p+Vector3(side*8,8+k,1.6),0.7,0.5],[p+Vector3(side*5,13+k,2),0.04,0.04]],Gore.BONE,6,0.15)
	var ruin := MeshInstance3D.new()
	ruin.mesh = preload("res://sky/hell_castles.gd").mesh_for(design)
	ruin.material_override = Gore.Beasts.material()
	ruin.position = top + Vector3(25*_jitter(i,24),-18,side*(102+20*_jitter(i,5)))
	ruin.scale = Vector3.ONE*(0.26 + absf(_jitter(i,9))*0.13)
	ruin.rotation.y = _jitter(i,14)*PI
	node.add_child(ruin)
	var fittings := Gore.node_for(detail,"Deck supports")
	fittings.position = top
	node.add_child(fittings)

# ---------------------------------------------------------------- landmarks

# Far structures that say where you are: colossal, off the route, never solid. A ring of spires,
# ribs and a fortress wall round the whole climb, at heights that put one always in view.
func _landmarks() -> void:
	var node := Node3D.new()
	node.name = "Landmarks"
	root.add_child(node)
	var axis := Vector3(start.x, 0, start.z).lerp(Vector3(depths.zero.x, 0, depths.zero.z), 0.5)
	var spire = world._shared(["spire", 1], func():
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = 1.0
		m.height = 1.0
		m.radial_segments = 6
		return m)
	var dark = world.matte(Color(0.05, 0.04, 0.045))
	var old_bone = world.matte(Color(0.34, 0.3, 0.24))
	var ember = world.glow(Color(0.9, 0.22, 0.04))
	for i in 56:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([i, 8128])
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(160.0, 320.0)
		var y := rng.randf_range(-3030.0, -60.0)
		var height := rng.randf_range(120.0, 420.0)
		var width := height * rng.randf_range(0.08, 0.16)
		var at := Vector3(axis.x + cos(angle) * radius, y + height * 0.5, axis.z + sin(angle) * radius)
		var visual = world.decoration(node, at, spire, old_bone if i % 3 == 0 else dark, rng.randf() * TAU)
		visual.scale = Vector3(width, height, width)
		if i % 4 == 0:
			var lamp = world.decoration(node, at + Vector3(0, height * 0.5 + 6, 0), world.box_mesh(Vector3(3, 3, 3)), ember)
# ---------------------------------------------------------------- the opening, told in what is left

# Remains and marks in the first rooms, in the order they are met, from the ordinary to the wrong.
func _storytelling() -> void:
	var node := Node3D.new()
	node.name = "Remains"
	root.add_child(node)
	var bone := bone_material
	var dark = world.matte(Color(0.03, 0.025, 0.03))
	var stain = world.matte(Color(0.22, 0.02, 0.02))
	var mark = world.glow(Color(0.6, 0.1, 0.05))
	# The tunnel: dropped crates and a broken cart (ordinary), then handprints and a trail up the wall.
	for k in 6:
		var z := -20.0 - k * 9.0
		var side := -1.0 if k % 2 == 0 else 1.0
		world.decoration(node, at(side * 5.0, 0.6, z), world.box_mesh(Vector3(1.6, 1.2, 1.2)), dark, 0.3 * k)
	for k in 5:
		world.decoration(node, at(-7.7, 2.5 + 0.4 * k, -50.0 - 3.0 * k), world.box_mesh(Vector3(0.1, 0.5, 0.4)), stain)
	# Further in: bones in heaps, ribs arching over the floor, a symbol burned onto the north wall.
	for k in 14:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([k, 77])
		var p := at(rng.randf_range(-17, 17), 0.3, rng.randf_range(-155, -118))
		world.decoration(node, p, world.box_mesh(Vector3(rng.randf_range(0.6, 2.2), 0.5, 0.5)), bone, rng.randf() * TAU)
	for k in 5:
		var z := -125.0 - k * 6.0
		for side in [-1.0, 1.0]:
			world.decoration(node, at(side * 10.0, 5.0, z), world.box_mesh(Vector3(0.5, 10, 0.7)), bone)
		world.decoration(node, at(0, 10.2, z), world.box_mesh(Vector3(20.5, 0.5, 0.7)), bone)
	world.decoration(node, at(0, 5.0, -156.8), world.box_mesh(Vector3(0.6, 7, 0.2)), mark)
	world.decoration(node, at(0, 5.0, -156.8), world.box_mesh(Vector3(7, 0.6, 0.2)), mark)
	world.decoration(node, at(0, 5.0, -156.8), world.box_mesh(Vector3(4.5, 4.5, 0.2)), mark, 0.785)
	# Lights: a few, low and local, so the dark has edges. Each is flickered by the campaign.
	for p in [at(0, 6, -35), at(0, 6, -85), at(-22, 5, -56), at(-17, 9, -140), at(17, 9, -140), at(0, 4, -150)]:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color(0.67, 0.76, 0.64)
		lamp.light_energy = 1.4
		lamp.omni_range = 16.0
		lamp.shadow_enabled = false
		root.add_child(lamp)
		lights.append(lamp)
