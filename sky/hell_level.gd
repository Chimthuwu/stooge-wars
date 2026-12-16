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
#   THE HOLLOW MARCH    the way up: five long galleries, each a storey above and turned ninety
#                       degrees from the last, hidden and without collision until the guardian is
#                       dead (sky/hell_campaign.gd raises it)
#
# Distances are set for the player's jump: a single jump rises 2.2 m and a double jump about 4 m,
# so no step up is more than 2 m and no gap more than about 6 m edge to edge.

const ROCK := Color(0.075, 0.075, 0.08)       # charcoal stone
const BONE := Color(0.3, 0.27, 0.22)           # dull bone
const CONCRETE := Color(0.082, 0.08, 0.083)     # dirty concrete walls
const WITCH := Color(0.25, 1.0, 0.72)      # witch-fire
const VIOLET := Color(0.55, 0.28, 1.0)
const Eyes = preload("res://sky/eyes.gd")
const Bugs = preload("res://sky/hell_bugs.gd")
var sleepers: Array = []            # {node, phase}: hung in wrappings, they turn to face you
const RIM := Color(0.55, 0.07, 0.03)

const Places = preload("res://sky/hell_climb_places.gd")
const Ascent = preload("res://sky/hell_ascent.gd")
const Gore = preload("res://sky/hell_gore.gd")
const Sculpt = preload("res://sky/sculpt.gd")
const Profane = preload("res://sky/hell_profane.gd")
const Stone = preload("res://sky/hell_stone.gd")
const Build = preload("res://sky/hell_build.gd")

var world
var depths
var start := Vector3.ZERO          # the middle of the top of the throne platform
var root: Node3D
var ascent_root: Node3D
var ascent_shell: Node3D           # the march's still stonework: walls, ceilings, columns (batched)
var ascent_watch: Node3D           # the eyes in it, which move (never batched)
var ascent: Array = []             # [{node, top, size}] from the lowest up
var pickups: Array = []
var encounters: Array = []         # {id, center, radius, defs: [[kind, offset]], boss, elite}
var platforms: Array = []          # {name, top, size}: the walkable places, for tests and maps
var routes: Dictionary = {}        # name -> Array of top-middle points to walk, in order
var stages: Array = []             # the climb above the spiral: {node, top, size, region, pad}
var stage_nodes: Array = []
var rests: Array = []              # decks out on the level stretches: {top, half}, each a place to come back to
var pads: Array = []               # jump pads for arena_info
var seals := Node3D.new()
var threshold := Area3D.new()
var gate := Node3D.new()
var gore_spiral: Array[MeshInstance3D] = []
var gore_stages: Array[MeshInstance3D] = []
var lights: Array = []
var watch := Node3D.new()          # eyes and circles: not merged, they move
var eyes: Array = []               # {node, at, open}: the ones in the walls, which shut when stared at
var swarm_spots: Array = []        # floors where beetles sit until you come near
const Expanse = preload("res://sky/hell_expanse.gd")
const Reality = preload("res://sky/hell_reality.gd")
var alternatives
var expanse                        # the built world outside the crypt (sky/hell_expanse.gd)
var reality                        # the parts of it that can be rearranged (sky/hell_reality.gd)
var graph := {"nodes": {}, "edges": [], "goals": []}   # places and the ways between them
var climb_stone: ShaderMaterial
var rock_material: StandardMaterial3D
var bone_material: ShaderMaterial
var wall_material: ShaderMaterial
var edge_material: StandardMaterial3D

func at(x: float, y: float, z: float) -> Vector3:
	return start + Vector3(x, y, z)

func build(owner_world, throne_top: Vector3) -> void:
	world = owner_world
	depths = world.depths
	start = throne_top
	rock_material = world.matte(ROCK)
	climb_stone = _cut_stone()
	bone_material = Stone.stone_of(Vector3(0.25, 0.215, 0.175))
	wall_material = Stone.stone_of(Vector3(0.25, 0.23, 0.21))
	edge_material = world.glow(RIM)
	root = Node3D.new()
	root.name = "HellLevel"
	world.add_child(root)
	_awakening()
	_tunnel()
	_drain_loop()
	_ossuary()
	root.add_child(seals)
	_slab(root,"north sill",at(0,0,-23),Vector2(14,4))
	_threshold()
	_chainworks()
	_drowned()
	_domain()
	reality = Reality.new(self, root)
	expanse = Expanse.new()
	expanse.build(self)
	_ascent()
	_stages()
	alternatives = preload("res://sky/hell_routes.gd").new()
	alternatives.build(self)
	_landmarks()
	_storytelling()
	_gore()
	_witchery()
	_watchers()
	_horrors()
	world.Batch.merge(root, [ascent_root, seals, gate, watch, reality.root, expanse.b.root, alternatives.root] + stage_nodes)

# ---------------------------------------------------------------- pieces

# A walkable slab: `top` is the middle of its upper face.
func _cut_stone() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 p;
void vertex() { p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
float hash2(vec2 q) { return fract(sin(dot(q,vec2(21.71,81.37)))*4713.27); }
float noise2(vec2 q) {
	vec2 i = floor(q); vec2 f = fract(q); f = f*f*(3.0-2.0*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),f.x),f.y);
}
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
	float grit = noise2(q*13.0+vec2(p.y*7.0,0.0));
	float mortar = smoothstep(0.012,0.035,min(edge.x,edge.y)+grain*0.014);
	float mineral = 0.76+0.23*hash2(brick)+0.11*grain;
	float veins = smoothstep(0.55,0.93,sin(q.x*2.8+sin(q.y*1.6))*cos(q.y*3.2+q.x));
	vec3 stone = mix(vec3(0.105,0.108,0.135),vec3(0.085,0.055,0.155),veins*0.68)*mineral;
	// Courses were laid in damp, and the damp is still in them: wide beds of unlike stone.
	stone *= 0.8+0.32*noise2(vec2(q.x*0.55,q.y*2.6));
	// Mould creeps out of the joints, and water has stood in the low places long enough to stay.
	float damp = smoothstep(0.06,0.0,min(edge.x,edge.y))*smoothstep(0.25,0.72,noise2(p.xz*0.6+p.y*0.35));
	stone = mix(stone,vec3(0.05,0.066,0.055),damp*0.75);
	stone *= 1.0-0.3*smoothstep(0.58,0.9,noise2(p.xz*0.16+vec2(p.y*0.04,0.0)));
	// Salt bloom, and a speckle fine enough to hold up close.
	stone += vec3(0.022,0.024,0.028)*smoothstep(0.7,0.96,grit);
	ALBEDO = stone*mix(0.38,1.0,mortar);
	ROUGHNESS = mix(0.58,0.95,mortar)-veins*0.05;
	EMISSION = stone*0.14;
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
	world.decoration(node, middle, world._edge_mesh(box), world.glow(Color(0.32,0.57,0.51)) if surface == climb_stone else edge_material)
	platforms.append({"name": label, "top": top, "size": size})
	return node

# A step that moves: the same stone as the others, on a body that carries whoever is standing on it.
# Its origin stays at the level's own, its children are placed where the stone is, so the campaign's
# rise tween and the wave (sky/hell_ascent.gd) can both move it by moving the node.
func _drifting_slab(parent: Node3D, label: String, top: Vector3, size: Vector2, thick: float, surface: Material) -> AnimatableBody3D:
	var node := AnimatableBody3D.new()
	node.name = label
	node.sync_to_physics = true
	parent.add_child(node)
	var middle := top - Vector3(0, thick * 0.5, 0)
	var box := Vector3(size.x, thick, size.y)
	var shape := CollisionShape3D.new()
	shape.position = middle
	shape.shape = world._shared(["box_shape", box], func():
		var made := BoxShape3D.new()
		made.size = box
		return made)
	node.add_child(shape)
	world.decoration(node, middle, world.box_mesh(box), surface if surface else rock_material)
	world.decoration(node, middle, world._edge_mesh(box), world.glow(Color(0.32,0.57,0.51)) if surface == climb_stone else edge_material)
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

# The throne deck is where you come to, and it is open ground: no room round it. The Furnace Throne's own
# deck (sky/depths.gd lays its collision, 44 m square, its top at `start`) is the first platform of the
# world. Stone thresholds carry it out to the ways the Expanse leaves by, four cold lamps stand on the
# piers that mark its court, and an eye is set into its floor, the one thing here that watches you.
func _awakening() -> void:
	var deck = Build.new(self, root, "Throne deck")
	# The deck's edge is 22 m out; each way out starts at 25 m, so each threshold bridges the gap.
	deck.deck("throne east", at(24, 0, 0), Vector2(5, 14), 2.0)
	deck.deck("throne west", at(-24, 0, 0), Vector2(5, 14), 2.0)
	deck.deck("throne south", at(0, 0, 24), Vector2(14, 5), 2.0)
	# Piers at the corners of the court, two whole and two broken, so the middle of the deck is open to
	# every way out and to the sky.
	var piers := [[-15.0, -15.0, 9.0], [15.0, -15.0, 4.2], [-15.0, 15.0, 4.6], [15.0, 15.0, 9.5]]
	for p in piers:
		deck.wall("throne piers", at(p[0], p[2] * 0.5, p[1]), Vector3(2.4, p[2], 2.4), 0.0, Build.CUT)
		deck.ornament("throne piers", at(p[0], p[2] + 0.35, p[1]), Vector3(3.0, 0.7, 3.0), 0.0, Build.CUT)
		_throne_lamp(at(p[0], p[2] + 1.6, p[1]))
	deck.finish()
	# The eye in the floor, the court's well (sky/eyes.gd sigil), and a lidded eye over it.
	var well := Eyes.sigil(9.0, Color(0.55, 0.28, 1.0), 0.85)
	well.position = at(0, 0.08, 0)
	well.set_meta("whole", true)   # the watched eye below is not to be merged into the batches
	root.add_child(well)
	var eye := Eyes.eye(2.6, Color(0.25, 1.0, 0.72), 1.0)
	eye.set_meta("whole", true)
	root.add_child(eye)
	eye.position = at(0, 0.2, 0)
	eye.rotation.y = 0.0
	eyes.append({"node": eye, "open": 1.0})

# A cold lamp on a pier top, hung from an iron cage with a flame in it. Not fire: witch-light.
func _throne_lamp(p: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_color = WITCH
	lamp.light_energy = 2.2
	lamp.omni_range = 16.0
	lamp.shadow_enabled = false
	lamp.set_meta("energy", 2.2)
	root.add_child(lamp)
	lights.append(lamp)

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
	_block(node, at(0, 9.5, -68.5), Vector3(18, 1, 89),wall_material)
	_slab(node, "tunnel nook", at(-22, 0, -56), Vector2(16, 16))
	_block(node, at(-30.5, 4.5, -56), Vector3(1, 9, 16), wall_material)
	_block(node, at(-22, 4.5, -48.5), Vector3(16, 9, 1), wall_material)
	_block(node, at(-22, 4.5, -63.5), Vector3(16, 9, 1), wall_material)
	_block(node, at(-15,9.5,-56),Vector3(32,1,16),wall_material)
	_slab(node,"nook entry",at(-11,0,-56),Vector2(7,14))
	for z in [-49,-63]:
		_block(node,at(-11,4.5,z),Vector3(7,9,1),wall_material)
	_loot(at(-24, 0, -56), "health")
	_loot(at(-20, 0, -56), "ammo")
	_loot(at(-22, 0, -61), "nailer")
	# Two rock falls on opposite sides force a switchback. At the third fall,
	# the excavated pocket splits round a central pier and rejoins the drain.
	_block(node, at(3.5,4.5,-37), Vector3(8,9,9),wall_material)
	_block(node, at(-3.4,4.5,-68), Vector3(8,9,8),wall_material)
	_block(node, at(0,4.5,-90), Vector3(3.2,9,11),wall_material)
	_block(node, at(0,6.5,-37), Vector3(14,4,13),wall_material)
	_block(node, at(0,6.8,-70), Vector3(14,3,16),wall_material)
	for i in 5:
		_block(node,at(6.8-i*0.65,0.55+i*0.45,-43),Vector3(1,1+i*0.8,3),wall_material)
	routes["north"] = [at(0,0,-19),at(-4,0,-29),at(-4,0,-44),at(3.8,0,-56),at(4,0,-76),at(4.5,0,-98),at(0,0,-109),at(0,0,-125)]
	# One of each sits on the wall (the third entry is "wall": it is put on the brick, holding it, and comes
	# down at you across it).
	_encounter("tunnel", at(-2,0,-46), 19.0, [["skitter", Vector3(-3,1.5,-2)], ["skitter", Vector3(8.3,3.2,2.0), "wall"], ["skitter", Vector3(3,1.5,-7)], ["hell_crawler",Vector3(5,1.5,-12)]])
	_encounter("nest", at(-21,0,-56), 13.0, [["skitter", Vector3(-2,1,-4)], ["skitter", Vector3(-8.6,3.0,1.0), "wall"], ["skitter", Vector3(1,1,4)], ["skitter", Vector3(-6,1,0)]])
	_encounter("gallery", at(2,0,-92), 18.0, [["harvestman", Vector3(-4,6,-6)], ["skitter", Vector3(4,1,-10)], ["skitter", Vector3(-3,1,-14)]])

# A lower drain skirts the blocked gallery. Two openings feed a tall blind
# ventilation shaft. Its sump is reachable by broken steps and holds a cache.
func _drain_loop() -> void:
	var node := Node3D.new()
	node.name = "Sluice"
	root.add_child(node)
	_block(node,at(15,6,-66),Vector3(16,1,40),wall_material)
	for z in [-46.5,-85.5]:
		_block(node,at(15,2,z),Vector3(16,8,1),wall_material)
	_block(node,at(23,2,-57),Vector3(1,8,22),wall_material)
	_block(node,at(23,2,-81),Vector3(1,8,10),wall_material)
	_block(node,at(23,4,-72),Vector3(1,4,8),wall_material)
	_slab(node,"upper sluice",at(14,-0.1,-66),Vector2(14,40))
	_slab(node,"shaft sill",at(22,-0.1,-72),Vector2(4,8))
	for i in 4:
		_slab(node,"broken drain stair",at(25+i*1.5,-0.6-i*0.7,-72),Vector2(1.7,6),1.1)
	_slab(node,"sump",at(34,-3.0,-72),Vector2(9,10))
	for z in [-77.5,-66.5]:
		_block(node,at(31,8,z),Vector3(16,24,1),wall_material)
	_block(node,at(39,8,-72),Vector3(1,24,12),wall_material)
	_block(node,at(31,20,-72),Vector3(17,1,13),wall_material)
	_block(node,at(23,13,-72),Vector3(1,15,12),wall_material)
	_loot(at(35,-3,-72),"energy")
	_sigil_prize(at(33,-3,-69))
	var masonry = Sculpt.new(871)
	# Arch voussoirs are individual wedges in a single mesh. A shared static
	# trimesh gives their irregular stone faces the same collision silhouette.
	for z in [-32,-53,-79,-102]:
		for j in 9:
			var a := PI*j/8
			var centre := at(cos(a)*6.8,2.1+sin(a)*4.8,z)
			masonry.plate(centre,Vector3(1.45,2.65,1.7),Color(0.24,0.215,0.185),0.085,Vector3(0,0,a))
		for side in [-1,1]:
			masonry.plate(at(side*6.8,1.05,z),Vector3(1.5,2.3,1.8),Color(0.25,0.225,0.195),0.06)
	var arch := Gore.node_for(masonry,"Burial arches")
	node.add_child(arch)
	arch.material_override = Stone.masonry()
	arch.create_trimesh_collision()
	var residue = Sculpt.new(98)
	Gore.growth(residue,at(22.4,2,-60),Vector3.LEFT,1.4)
	Gore.trail(residue,[at(10,0,-50),at(16,0,-58),at(19,0,-71)],0.9)
	Gore.pool(residue,at(33,-2.95,-74),1.6)
	Gore.cage(residue,at(33,19.5,-72),9)
	node.add_child(Gore.node_for(residue,"Sump remains"))
	for p in [at(-4.7,3.2,-31),at(14,3,-57),at(34,8,-72),at(2.7,3.1,-90),at(20,4.1,-137)]:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color(0.8,0.78,0.6)
		lamp.set_meta("energy", 2.2)
		lamp.omni_range = 13
		node.add_child(lamp)
		lights.append(lamp)
		world.decoration(node,p,world.box_mesh(Vector3(0.16,0.38,0.14)),world.glow(Color(0.42,0.48,0.82)))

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
	_loot(at(0, 0, -154), "grenade")
	routes["ossuary_west_ledge"] = [at(-17, 1.8, -118), at(-17, 3.6, -126), at(-17, 5.4, -134), at(-17, 5.4, -145)]
	_encounter("ossuary", at(0, 0, -135), 45.0, [["mantis", Vector3(0, 2, -16)], ["harvestman", Vector3(-6, 6, -4)], ["mourner", Vector3(12, 3, -15)], ["skitter", Vector3(-12, 1, -13)], ["skitter", Vector3(-14, 1, -9)], ["skitter", Vector3(14, 1, 6)]])
	_encounter("sump", at(33,-3,-72), 8.0, [["skitter", Vector3(1,1,-2)], ["skitter", Vector3(2,1,2)], ["skitter", Vector3(-1,1,3)], ["skitter", Vector3(3,1,0)]])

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
	# The way on from here is the processional span to the Watching Spire (sky/hell_expanse.gd).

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
	# The throne deck and everything out from it is open air: there is no room to be indoors in.
	return false

# ---------------------------------------------------------------- the east

func _chainworks() -> void:
	var node := Node3D.new()
	node.name = "Chainworks"
	root.add_child(node)
	# Reached by the chain bridge from the Shattered Cloister (sky/hell_expanse.gd), which sets routes.east.
	var island := at(150, 9, 0)
	_slab(node, "chainworks island", island, Vector2(34, 34))
	for corner in [Vector2(-15, -15), Vector2(15, -15), Vector2(-15, 15), Vector2(15, 15)]:
		_block(node, island + Vector3(corner.x, 6, corner.y), Vector3(2, 12, 2), bone_material)
	_loot(island + Vector3(0, 0, -8), "launcher")
	_loot(island + Vector3(5, 0, 8), "ammo")
	_loot(island + Vector3(-5, 0, 8), "health")
	_sigil_prize(island + Vector3(0, 0, 4))
	# One skitter waits on a corner pillar (a wall to come down from) and a harvestman hangs over the middle
	# of the island, out of the dark, to drop when you look away.
	_encounter("chainworks", island, 55.0, [["centipede", Vector3(0, 2, -4)], ["deathmoth", Vector3(-8, 5, 6)], ["deathmoth", Vector3(8, 5, 6)], ["skitter", Vector3(-10, 1, -8)], ["skitter", Vector3(13.5, 6, 15), "wall"], ["harvestman", Vector3(2, 5, -4)]], false, true)
	# The long way down to the guardian is now through the Turning Choir (sky/hell_expanse.gd).

# ---------------------------------------------------------------- the west

func _drowned() -> void:
	var node := Node3D.new()
	node.name = "DrownedChamber"
	root.add_child(node)
	# Reached from the Hanging Brood: its hung line, or the stepping stones round its south (sky/hell_expanse.gd).
	var island := at(-150, -5, 0)
	_slab(node, "drowned island", island, Vector2(34, 34))
	# A drowned gate at the far edge: two pillars, the far one broken, and the lintel across them. Real stone,
	# so it is a wall for a skitter to wait on and a ceiling for a harvestman to hang under.
	_block(node, island + Vector3(-11, 3.0, -4), Vector3(2.2, 6.0, 2.2), wall_material)
	_block(node, island + Vector3(-11, 2.0, 5), Vector3(2.2, 4.0, 2.2), wall_material)
	_block(node, island + Vector3(-11, 6.4, 0.5), Vector3(2.0, 0.8, 8.0), wall_material)
	_loot(island + Vector3(0, 0, 8), "health")
	_loot(island + Vector3(0, 0, -8), "health")
	_loot(island + Vector3(-6, 0, 0), "energy")
	_loot(island + Vector3(6, 0, 4), "ammo")
	_loot(island + Vector3(0, 0, -12), "sniper")
	_sigil_prize(island)
	_encounter("drowned", island, 50.0, [["harvestman", Vector3(-11, 1, 0.5)], ["harvestman", Vector3(6, 6, 2)], ["priest", Vector3(0, 3, -8)], ["mantis", Vector3(-4, 2, 9)], ["skitter", Vector3(-9.2, 3, -4), "wall"], ["deathmoth", Vector3(5, 5, -5)], ["deathmoth", Vector3(-8, 5, -8)]])

# ---------------------------------------------------------------- the south

func _domain() -> void:
	var node := Node3D.new()
	node.name = "GuardianDomain"
	root.add_child(node)
	# Reached by the processional causeway and the gatehouse (sky/hell_expanse.gd), which sets routes.south.
	var floor_top := at(0, 0, 170)
	_slab(node, "domain floor", floor_top, Vector2(80, 80))
	for corner in [Vector2(-34, -34), Vector2(34, -34), Vector2(-34, 34), Vector2(34, 34)]:
		_block(node, floor_top + Vector3(corner.x, 8, corner.y), Vector3(5, 16, 5), bone_material)
	_loot(floor_top + Vector3(-30, 0, -30), "health")
	_loot(floor_top + Vector3(30, 0, -30), "ammo")
	_loot(floor_top + Vector3(0, 0, -34), "rail")
	routes["domain"] = floor_top
	_encounter("guardian", floor_top, 48.0, [["archfiend", Vector3(0, 14, 0)]], true)
	
# ---------------------------------------------------------------- the way up

# THE HOLLOW MARCH. The way up is not a spiral. It is five long galleries, each turned ninety degrees
# from the last and a storey above it, so the climb is walked out across the dark instead of round and
# round a column. A hall is a building of its own -- two walls with the void showing between the bays, a
# ceiling on beams, columns, a doorway at each end, a great eye over the far one -- and its floor is three
# level stones and then a stair of five, so a storey costs four short flights between long walks.
#
# Heights are set for the player's jump: a stair stone is 2 m above the one behind it and no gap is more
# than 1.4 m edge to edge. Nothing here moves but the stones marked to breathe, and those dip 0.4 m into
# their own thickness and come back, never while someone is standing on them (sky/hell_ascent.gd).
const MARCH_DIRS := [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)]
const MARCH_STONES := 8                                          # stones to a hall
const MARCH_PITCH := 10.0                                        # metres between stone middles
const MARCH_RISE := [0.0, 0.0, 0.0, 2.0, 4.0, 6.0, 8.0, 10.0]    # each stone above its hall's floor
const MARCH_BREATHING := [1, 5]                                  # the stones of a hall that dip

func _ascent() -> void:
	ascent_root = Node3D.new()
	ascent_root.name = "Ascent"
	ascent_root.visible = false
	root.add_child(ascent_root)
	var beat := Ascent.new()
	beat.name = "Steps"
	beat.world = world
	ascent_root.add_child(beat)
	ascent_shell = Node3D.new()
	ascent_shell.name = "March"
	ascent_root.add_child(ascent_shell)
	ascent_watch = Node3D.new()
	ascent_watch.name = "Watching"
	ascent_root.add_child(ascent_watch)
	var stones := Node3D.new()
	stones.name = "Stones"
	ascent_root.add_child(stones)

	# The plan first: a rib is cut to a stone that has not been laid yet.
	var plan: Array = []
	var halls: Array = []
	var here: Vector3 = at(0, 0, 170) + Vector3(46.0, 2.0, 0.0)
	for hall in MARCH_DIRS.size():
		var d: Vector3 = MARCH_DIRS[hall]
		if hall > 0:
			here += d * MARCH_PITCH
		halls.append({"from": here, "dir": d})
		for n in MARCH_STONES:
			plan.append({"top": here + d * (n * MARCH_PITCH) + Vector3.UP * MARCH_RISE[n], "hall": hall, "n": n, "dir": d})
		here += d * ((MARCH_STONES - 1) * MARCH_PITCH) + Vector3.UP * MARCH_RISE[MARCH_STONES - 1]

	var size := Vector2(9, 9)
	for i in plan.size():
		var step: Dictionary = plan[i]
		var top: Vector3 = step.top
		var d: Vector3 = step.dir
		var breathing: bool = MARCH_BREATHING.has(step.n)
		var kind: int = Ascent.SINK if breathing else Ascent.STILL
		var node: Node3D
		if breathing:
			node = _drifting_slab(stones, "march %d" % i, top, size, 2.0, climb_stone)
		else:
			node = _slab(stones, "march %d" % i, top, size, 2.0, climb_stone)
		node.visible = false
		node.set_meta("open", true)
		beat.add_step(node, d, kind, i)
		depths._set_collisions_enabled(node, false)
		ascent.append({"node": node, "top": top, "size": size, "kind": kind})
		if step.n == 2:
			_loot(top, "health" if int(step.hall) % 2 == 0 else "ammo")
	for hall in halls.size():
		_march_hall(hall, halls[hall].from, halls[hall].dir)

	# The summit, one pitch on from the last stone of the last hall.
	var summit: Vector3 = here + MARCH_DIRS[MARCH_DIRS.size() - 1] * MARCH_PITCH + Vector3.UP * 2.0
	var cap := _slab(stones, "march summit", summit, Vector2(16, 16), 2.0, climb_stone)
	cap.visible = false
	depths._set_collisions_enabled(cap, false)
	ascent.append({"node": cap, "top": summit, "size": Vector2(16, 16)})
	# A pale column up the middle of the domain, so the way up is seen from the floor.
	world.decoration(ascent_root, at(0, 45, 170), world.box_mesh(Vector3(1.2, 90, 1.2)), world.glow(Color(0.3, 0.16, 0.7)))
	# The march's still stonework is batched here, under the ascent: hidden with it, and a handful of
	# draws when it is up instead of two hundred.
	world.Batch.merge(ascent_root, [stones, ascent_watch])
	depths._set_collisions_enabled(ascent_shell, false)

# One hall: walls with the void showing through them, a ceiling on beams, columns at the bays, a doorway
# at each end, a lamp of its own, and the eye over the far door that it is walked toward.
func _march_hall(hall: int, from: Vector3, d: Vector3) -> void:
	var side: Vector3 = d.cross(Vector3.UP)
	var span: Vector3 = d * ((MARCH_STONES - 1) * MARCH_PITCH)
	var far: Vector3 = from + span
	var bays := 6
	var bay: float = span.length() / bays
	var climb: float = MARCH_RISE[MARCH_STONES - 1]
	for b in bays:
		var f := (b + 0.5) / bays
		var p: Vector3 = from.lerp(far, f)
		var high: float = climb * f
		for s in [-1.0, 1.0]:
			if (b + (1 if s > 0.0 else 0)) % 3 == 2:
				continue      # the void shows through here
			_block(ascent_shell, p + side * s * 6.2 + Vector3(0, high + 4.6, 0),
				d.abs() * (bay * 0.92) + side.abs() * 0.9 + Vector3.UP * 9.2, wall_material)
		_block(ascent_shell, p + Vector3(0, high + 8.5, 0),
			d.abs() * (bay * 0.96) + side.abs() * 14.0 + Vector3.UP * 0.7, wall_material)
		_block(ascent_shell, p + Vector3(0, high + 7.8, 0),
			d.abs() * (bay * 0.8) + side.abs() * 12.6 + Vector3.UP * 0.5, climb_stone)
	# Never at the two ends: a column there stands on the line the next hall is walked along, which is
	# exactly the corner the march turns.
	for b in range(1, bays):
		var f := float(b) / bays
		var p: Vector3 = from.lerp(far, f)
		var high: float = climb * f
		for s in [-1.0, 1.0]:
			var foot: Vector3 = p + side * s * 5.7 + Vector3(0, high + 4.2, 0)
			_block(ascent_shell, foot, Vector3(1.3, 8.4, 1.3), wall_material)
			if (b + hall) % 3 == 0:
				# A broken parapet, standing on the ceiling line above the wall.
				_block(ascent_shell, foot + Vector3(0, 5.9, 0) + side * s * 0.7,
					d.abs() * 2.4 + side.abs() * 1.0 + Vector3.UP * 2.6, wall_material)
	for end in [0.0, 1.0]:
		var p: Vector3 = from.lerp(far, end) + d * (4.5 if end == 0.0 else -4.5)
		var high: float = climb * end
		for s in [-1.0, 1.0]:
			_block(ascent_shell, p + side * s * 4.4 + Vector3(0, high + 2.8, 0),
				d.abs() * 0.9 + side.abs() * 2.2 + Vector3.UP * 5.6, wall_material)
		_block(ascent_shell, p + Vector3(0, high + 6.0, 0),
			d.abs() * 0.9 + side.abs() * 11.0 + Vector3.UP * 1.4, wall_material)
	# A lamp, low, so a hall reads by its own walls.
	var lamp := OmniLight3D.new()
	lamp.position = from.lerp(far, 0.5) + Vector3(0, 6.0, 0)
	lamp.light_color = [Color(0.42, 0.85, 0.72), Color(0.62, 0.45, 0.95), Color(0.56, 0.62, 0.68)][hall % 3]
	lamp.light_energy = 2.2
	lamp.omni_range = 30.0
	lamp.shadow_enabled = false
	lamp.set_meta("energy", 2.2)
	lamp.set_meta("steady", true)
	ascent_shell.add_child(lamp)
	lights.append(lamp)
	# The eye over the far doorway: the hall is walked toward it.
	var eye := Eyes.eye(3.2, VIOLET if hall % 2 else WITCH, 1.0)
	eye.position = far + d * 3.0 + side * (3.0 if hall % 2 else -3.0) + Vector3(0, climb + 5.4, 0)
	ascent_watch.add_child(eye)
	eyes.append({"node": eye, "open": 1.0})


# ---------------------------------------------------------------- the climb to platform zero

const PAD_RISE := 146.0     # metres between landings; a pad throws you PAD_RISE + 42 up
const STAGES := 20
const REGIONS := [[1, 6, "THE HANGING THREADS"], [7, 13, "THE SLEEPLESS CHOIR"], [14, 20, "THE PALE REACH"]]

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
	var circle := Eyes.sigil(7.4, Color(0.3, 0.95, 0.8), 0.95)
	circle.position = top + Vector3(0, 0.36, 0)
	node.add_child(circle)
	world.decoration(node, top + Vector3(0, 0.12, 0), world._shared(["pad", 1], func():
		var m := CylinderMesh.new()
		m.top_radius = 2.4
		m.bottom_radius = 2.4
		m.height = 0.2
		return m), world.glow(Color(0.16, 0.08, 0.36)))
	world.decoration(node, top + Vector3(0, 0.3, 0), world._shared(["pad ring", 1], func():
		var m := CylinderMesh.new()
		m.top_radius = 1.2
		m.bottom_radius = 1.6
		m.height = 0.25
		return m), world.glow(Color(0.55, 0.95, 0.85)))

# The level stretches: the landing each leaves from, and which way. They cancel out, so the climb
# still ends over platform 0. The pad to the next landing is at the far end of the stretch.
const COURSES := {2: Vector3(1, 0, 0), 5: Vector3(0, 0, 1), 8: Vector3(-1, 0, 0), 11: Vector3(0, 0, -1), 14: Vector3(1, 0, 0), 17: Vector3(-1, 0, 0)}
const COURSE_LENGTH := 112.0
const HOOK_STAGE := 17             # the hook and the portal gun lie here; the stretch beyond needs the hook

# Guns in the order you come to them on the climb.
const CLIMB_GUNS := {1: "shotgun", 3: "grenade", 4: "sniper", 6: "nailer", 7: "arc", 9: "rail", 10: "plasma", 12: "launcher", 13: "sticky", 15: "thump", 16: "glaive", 18: "laser", 19: "saw"}

# An eye for your weapon: one-off, and every one of them makes you hit harder.
func _sigil_prize(top: Vector3) -> void:
	_loot(top, "sigil")

const COURSE_FLOORS := {
	2: [[27,0,0,20,4],[48,0,0,18,3],[68,0,0,18,14],[88,0,0,18,2.6],[101,0,0,8,4]],
	5: [[27,0,0,22,8],[47,0,0,16,8],[64,0,0,18,14],[83,0,0,18,7],[99,0,0,12,6]],
	8: [[24,-3,1,9,7],[36,-7,2,10,5],[49,-9,3,10,4],[63,-8,3,14,14],[78,-6,2,10,4],[90,-3,1,9,4],[101,0,0,8,6]],
	11: [[25,5,0,16,7],[40,9,1,11,8],[52,5,2,9,7],[65,0,1,13,14],[79,-5,0,10,6],[91,-9,0,10,7],[101,-5,0,8,7]],
	14: [[26,-3,0,12,7],[40,-7,1,8,5],[53,-9,2,8,5],[67,-9,2,13,14],[82,-7,1,8,5],[95,-4,0,10,5],[103,0,0,5,5]]
}
const LOWER_GALLERY := [[25,13,-3,18,9],[43,18,-5,18,10],[61,21,-5,18,11],[78,19,-4,14,10],[90,14,-3,9,9],[99,9,-1.5,8,8],[105,5,0,6,7]]

func _course(node: Node3D, i: int, top: Vector3, ahead: Vector3) -> Vector3:
	var side := ahead.cross(Vector3.UP)
	var spot := func(along: float, across: float, high: float) -> Vector3:
		return top + ahead * along + side * across + Vector3.UP * high
	var piece := func(label: String, p: Vector3, long: float, wide: float):
		var size := Vector2(long, wide) if absf(ahead.x) > 0.5 else Vector2(wide, long)
		_slab(node, "course %d %s" % [i, label], p, size, 1.2, climb_stone)
	var path: Array = [spot.call(14.0, 0.0, 0.0)]
	if i == HOOK_STAGE:
		# Too far to jump. Past each deck stands a stone with an eye in it, high up, to hook and ride.
		var from := 17.0
		for k in 3:
			var long := 16.0 if k == 2 else 14.0
			var along := from + 22.0 + long * 0.5
			var centre: Vector3 = spot.call(along, 0.0, 0.0)
			var post: Vector3 = spot.call(from + 22.0 + long + 2.0, 0.0, 9.0)
			var tall := 24.0 if k == 2 else 6.0
			_block(node, post, Vector3(3, tall, 8) if absf(ahead.x) > 0.5 else Vector3(8, tall, 3), wall_material)
			var lidded := Eyes.eye(3.2, WITCH)
			lidded.position = post - ahead * 2.2
			node.add_child(lidded)
			path.append(centre)
			if k < 2:
				piece.call("hook deck %d" % k, centre, long, 14.0)
				rests.append({"top": centre, "half": 7.0})
			from += 22.0 + long
		return path[-1]   # the last is the far deck, which the caller lays
	# Each tuple describes a floor by longitudinal and transverse centre, elevation,
	# length and width. Route waypoints come from the same authored centres.
	var deck: Vector3
	for row in COURSE_FLOORS[i]:
		var centre: Vector3 = spot.call(row[0], row[1], row[2])
		if i == 11 and int(row[0]) in [40, 52, 79, 91]:
			var extent: Vector3 = ahead.abs()*row[3] + side.abs()*row[4]
			var ferry := _drifting_slab(node, "Choir shuttle", centre, Vector2(extent.x, extent.z), 1.4, climb_stone)
			var wall_side: Vector3 = side * (row[4]*0.5+0.4)
			var shoulder: Vector3 = centre + wall_side + Vector3.UP*2.4
			var panel: Vector3 = ahead.abs()*(row[3]-3.5)+side.abs()*0.8+Vector3.UP*4.8
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = panel
			shape.shape = box
			shape.position = shoulder
			ferry.add_child(shape)
			world.decoration(ferry,shoulder,world.box_mesh(panel),wall_material)
			var beat := Ascent.new()
			node.add_child(beat)
			beat.add_step(ferry, side, Ascent.DRIFT, path.size()*4)
			ferry.set_meta("risen", true)
		elif i in [8,14]:
			Places.crown(self,node,centre,ahead,row[3],row[4],i == 8)
		else:
			piece.call("span %d" % path.size(), centre, row[3], row[4])
		path.append(centre)
		if row[4] >= 12:
			deck = centre
			rests.append({"top": deck, "half": 5.0})
			_loot(deck + side * 4.0, "health")
			_loot(deck - side * 4.0, "ammo")
		if i == 5 and row[4] < 12:
			# Three sides enclose the suspended passage. Openings frame the next bay.
			for flank in [-1, 1]:
				if flank == 1 and row[0] in [27,83]:
					continue
				var wall: Vector3 = centre + side * flank * (row[4] * 0.5 + 0.4) + Vector3.UP * 3.0
				_block(node, wall, ahead.abs() * (row[3]-3.0) + side.abs() * 0.8 + Vector3.UP * 6, wall_material)
			_block(node, centre + Vector3.UP * 6.4, ahead.abs()*row[3] + side.abs()*(row[4]+1.6) + Vector3.UP*0.8, wall_material)
	if i in [5,8,14]:
		var lower: Array = [top + ahead * 14.0 + side * 10.0]
		var gallery := LOWER_GALLERY
		if i == 5:
			gallery = [[25,12,-1.5,19,6],[43,15,-2,16,5],[61,16,-2,17,5],[80,15,-2,17,6],[97,12,-1,14,6],[105,6,0,7,7]]
		for row in gallery:
			var centre: Vector3 = spot.call(row[0], row[1], row[2])
			piece.call("lower gallery %d" % lower.size(), centre, row[3], row[4])
			lower.append(centre)
		_loot(lower[3], "energy")
		lower.append(spot.call(COURSE_LENGTH, 0, 0))
		routes["lower %d" % i] = lower
	var eye := Eyes.eye(4.0, WITCH)
	eye.position = deck + side * 7 + Vector3.UP * 3
	node.add_child(eye)
	_encounter("course %d" % i, deck + Vector3.UP * 2.0, 24.0, [["deathmoth", Vector3(0, 4, 0)], ["skitter", Vector3(-3, 0, 3)], ["skitter", Vector3(3, 0, -3)]] if i < 8 else
		[["harvestman", Vector3(0, 4, 0)], ["deathmoth", Vector3(4, 4, 3)], ["skitter", Vector3(-3, 0, 3)], ["skitter", Vector3(3, 0, -3)]])
	return spot.call(COURSE_LENGTH, 0.0, 0.0)

# The recovery galleries run along the outside of the flight lane. The low
# gallery projects past the upper one so its lift has clear space overhead.
var recovery: Array = []

# Cut a real opening wherever a gallery crosses the incoming flight shaft.
func _gallery_span(parent: Node3D, centre: Vector3, size: Vector3, launch: Vector3) -> void:
	var near := Vector2(centre.x-size.x*0.5, centre.z-size.z*0.5)
	var footprint := Rect2(near,Vector2(size.x,size.z))
	var shaft := Rect2(Vector2(launch.x,launch.z)-Vector2(12,12),Vector2(24,24))
	var hole := footprint.intersection(shaft)
	var pieces: Array[Rect2] = [footprint]
	if hole.has_area():
		pieces = [
			Rect2(near,Vector2(hole.position.x-near.x,size.z)),
			Rect2(Vector2(hole.end.x,near.y),Vector2(footprint.end.x-hole.end.x,size.z)),
			Rect2(Vector2(hole.position.x,near.y),Vector2(hole.size.x,hole.position.y-near.y)),
			Rect2(Vector2(hole.position.x,hole.end.y),Vector2(hole.size.x,footprint.end.y-hole.end.y))]
	for piece in pieces:
		if minf(piece.size.x,piece.size.y) < 1.5:
			continue
		var at := piece.get_center()
		_slab(parent,"return arcade",Vector3(at.x,centre.y,at.y),piece.size,2.4,climb_stone)

func _galleries(stage_entry: Dictionary, approach: Vector3) -> void:
	var i: int = stage_entry.index
	var top: Vector3 = stage_entry.top
	var along: Vector3 = COURSES.get(i, Vector3.FORWARD if absf(top.x-approach.x) > absf(top.z-approach.z) else Vector3.RIGHT)
	var side := along.cross(Vector3.UP)
	if side.dot(top-approach) < 0:
		side = -side
	var length := COURSE_LENGTH + 32.0 if COURSES.has(i) else 60.0
	var mid := top + along * (COURSE_LENGTH * 0.5 if COURSES.has(i) else 0.0)
	var levels: Array = []
	stage_entry.recovery_pads = []
	for tier in 2:
		var width := 31.0 if tier == 0 else 42.0
		var offset := 24.0 if tier == 0 else 42.0
		var centre := mid + side * offset - Vector3.UP * (45.0 if tier == 0 else 99.0)
		var box := along.abs() * length + side.abs() * width
		_slab(stage_entry.node, "underside gallery %d" % tier, centre, Vector2(box.x,box.z), 2.4, climb_stone)
		# Cross galleries extend under the gaps. Leave the launch shaft from the
		# preceding landing open, even where a course doubles back across it.
		var bays := [34.0, 69.0, 100.0] if COURSES.has(i) else [-19.0, 19.0]
		if tier == 0:
			for bay: float in bays:
				var reach := 32.0 if i <= 6 else 41.0
				var sill := top + along*bay - Vector3.UP*45.0 - side*(reach*0.5-9.0)
				var span := along.abs()*(9.0 if i < 14 else 13.0) + side.abs()*reach
				var delta := (approach-sill).abs() - span*0.5
				if maxf(delta.x,delta.z) > 10.0:
					_slab(stage_entry.node, "cross gallery", sill, Vector2(span.x,span.z), 2.4, climb_stone)
			# A second arcade picks up shoves off the opposite rim. Two end
			# walks connect it to the lift gallery around the incoming shaft.
			var outer := mid - side*34.0 - Vector3.UP*45.0
			_gallery_span(stage_entry.node,outer,along.abs()*length + side.abs()*26.0,approach)
			for end: int in [-1,1]:
				var walk := mid + along*(length*0.5-4)*end - side*5 - Vector3.UP*45
				_gallery_span(stage_entry.node,walk,along.abs()*8.0 + side.abs()*70.0,approach)
		var lift := top + side * (26.0 if tier == 0 else 46.0) + Vector3.UP * (centre.y-top.y)
		_pad(stage_entry.node, lift, 45.0 if tier == 0 else 54.0)
		stage_entry.recovery_pads.append(pads.pop_back())
		var lifts: Array[Vector3] = [lift]
		if tier == 0:
			# The opposing arcade has its own lift, clear of both the incoming
			# launch shaft and the upper deck. It returns to the near landing.
			for distance: float in [0.0, -10.0, 10.0, 18.0]:
				var mirror := top - side*32.0 + along*distance - Vector3.UP*45.0
				var shaft_delta := (mirror-approach).abs()
				if maxf(shaft_delta.x,shaft_delta.z) < 16.0:
					continue
				_pad(stage_entry.node, mirror, 45.0)
				stage_entry.recovery_pads.append(pads.pop_back())
				lifts.append(mirror)
				break
		levels.append({"top":centre,"lift":lift,"size":Vector2(box.x,box.z),"lifts":lifts})
	Places.new().lower_storey(self,stage_entry.node,i,top,along,side,COURSES.has(i))
	if i in [4,10,16]:
		Places.new().shaft(self,stage_entry.node,i,stages[i-2].top,levels[1].top,along,pads[i-2].pos)
	recovery.append(levels)

# Twenty landings, each 146 m above the last, ending on platform 0. Each rises when the one below
# is reached (sky/hell_campaign.gd). A pad on every landing throws you 42 m above the next, which sits
# to one side: rise clear of it, then fly across and come down on it.
func _stages() -> void:
	var from: Vector3 = ascent[-1].top
	var goal: Vector3 = depths.zero
	_pad(ascent[-1].node, from, PAD_RISE)
	var drift := Vector3.ZERO      # how far the level stretches so far have carried the climb
	for i in range(1, STAGES + 1):
		var t := float(i) / STAGES
		# A ring of landings round the climb's line, each far enough from the last (36 m and more
		# apart) that the throw rises beside it and not through its underside.
		var ring := 20.0
		var phase := 2.1
		var top := from + (goal - from) * t + Vector3(cos(phase * i) - 1.0, 0, sin(phase * i)) * ring
		top.y = from.y + PAD_RISE * i
		top += drift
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
		if i in [3,6,10,13,16,19]:
			size = Vector2(34,42)
		elif i in [4,7,9,12,15,18]:
			size = Vector2(30,42) if i in [9,15] else Vector2(42,30)
		_slab(node, "stage %d" % i if i < STAGES else "platform 0 dais", top, size, 3.0, climb_stone)
		if i in [3, 6, 10, 13, 16, 19]:
			# Offset side chambers leave the central troop arena and its four entries clear.
			var wing := top + Vector3(21 if i == 6 else -21, 1.6, 0)
			_slab(node, "side balcony", wing, Vector2(8,18), 3.6, climb_stone)
			for z in [-7,7]:
				_block(node, wing + Vector3(3 if i == 6 else -3,2.5,z), Vector3(2,5,3), wall_material)
			_loot(wing, "health")
		_dress(node, top, i)
		if i < STAGES:
			var offset := Vector3(cos(_jitter(i, 3) * PI), 0, sin(_jitter(i, 3) * PI))
			if COURSES.has(i):
				# The throw is at the far end of the level stretch.
				var ahead: Vector3 = COURSES[i]
				var far: Vector3 = _course(node, i, top, ahead)
				Places.new().build(self,root,i,top,ahead)
				_slab(node, "course %d far deck" % i, far, Vector2(16, 16), 2.0, climb_stone)
				rests.append({"top": far, "half": 8.0})
				# Off to the side where the hook drops you, or you would be thrown before you had landed.
				_pad(node, far + (ahead.cross(Vector3.UP) * 5.5 if i == HOOK_STAGE else Vector3(-5,0,-3)), PAD_RISE)
				routes["course %d" % i] = _course_route(i, top, ahead, far)
				drift += far - top
			else:
				# The final shaft emerges between towers, west of the street.
				var launch := offset*10.0
				if i == 4:
					launch = Vector3.RIGHT*15.0
				elif i == 19:
					launch = Vector3(13,0,-17)
				_pad(node, top + launch, PAD_RISE)
		depths._set_collisions_enabled(node, false)
		var entry := {"node": node, "top": top, "size": size, "region": region_of(i), "index": i}
		stages.append(entry)
		# Each landing holds a fight and a reward.
		if i < STAGES:
			var defs: Array = _fight_for(i)
			_encounter("stage %d" % i, top + Vector3(0, 2, 0), 55.0, defs, false, i % 5 == 0)
			_loot(top + Vector3(-11, 0, 11), "health")
			_loot(top + Vector3(11, 0, 11), "ammo" if i % 2 == 0 else "energy")
			if CLIMB_GUNS.has(i):
				_loot(top + Vector3(0, 0, 12), CLIMB_GUNS[i])
			if i % 4 == 0 or i == 19:
				_sigil_prize(top + Vector3(0, 0, -12))
			if i == HOOK_STAGE:
				_loot(top + Vector3(-5, 0, -5), "hook")
				_loot(top + Vector3(5, 0, -5), "portal")
				var mark := Eyes.sigil(9.0, VIOLET)
				mark.position = top + Vector3(0, 0.1, -5)
				node.add_child(mark)

	# Build galleries after all approach positions are known.
	for idx in stages.size():
		_galleries(stages[idx], pads[idx].pos)
		if idx > 0:
			_pad_apron(idx)
		depths._set_collisions_enabled(stages[idx].node, false)

# The galleries leave each landing's incoming shaft open, so a fall off the shaft side of a landing went
# down the shaft; where the deck below did not reach under all of it (landing 19's east rim is a metre
# from landing 18's west one), nothing caught the fall short of the crypt floor 2.8 km down. An apron at
# the launching deck's own height fills the rest of the shaft round the pad: a throw starts from the pad
# and only goes up, a fall down the shaft lands beside the pad that throws you back. It keeps clear of
# the shaft that brings you up to that deck, which must stay open from below.
func _pad_apron(idx: int) -> void:
	var pad: Vector3 = pads[idx].pos
	var below: Dictionary = stages[idx - 1]
	# Only round a pad on a landing's own deck: a course's far deck has the course's stones at its edge.
	if absf(pad.x - below.top.x) > below.size.x * 0.5 or absf(pad.z - below.top.z) > below.size.y * 0.5:
		return
	var shaft := Rect2(Vector2(pad.x, pad.z) - Vector2(12, 12), Vector2(24, 24))
	var pieces: Array[Rect2] = [shaft]
	var holes: Array[Rect2] = []
	var deck_y: float = pad.y - 0.1
	for stage in stages:
		if absf(stage.top.y - deck_y) < 0.5:
			holes.append(Rect2(Vector2(stage.top.x, stage.top.z) - stage.size * 0.5, stage.size))
	for rest in rests:
		if absf(rest.top.y - deck_y) < 0.5:
			holes.append(Rect2(Vector2(rest.top.x - rest.half, rest.top.z - rest.half), Vector2(rest.half, rest.half) * 2.0))
	var incoming: Vector3 = pads[idx - 1].pos
	holes.append(Rect2(Vector2(incoming.x, incoming.z) - Vector2(13, 13), Vector2(26, 26)))
	for hole in holes:
		var next: Array[Rect2] = []
		for piece in pieces:
			next.append_array(_rect_minus(piece, hole))
		pieces = next
	for piece in pieces:
		if minf(piece.size.x, piece.size.y) < 1.5:
			continue
		var at := piece.get_center()
		_slab(below.node, "pad apron", Vector3(at.x, deck_y, at.y), piece.size, 2.0, climb_stone)

func _rect_minus(a: Rect2, hole: Rect2) -> Array[Rect2]:
	var cut := a.intersection(hole)
	if not cut.has_area():
		return [a]
	var out: Array[Rect2] = []
	if cut.position.x > a.position.x:
		out.append(Rect2(a.position, Vector2(cut.position.x - a.position.x, a.size.y)))
	if cut.end.x < a.end.x:
		out.append(Rect2(Vector2(cut.end.x, a.position.y), Vector2(a.end.x - cut.end.x, a.size.y)))
	if cut.position.y > a.position.y:
		out.append(Rect2(Vector2(cut.position.x, a.position.y), Vector2(cut.size.x, cut.position.y - a.position.y)))
	if cut.end.y < a.end.y:
		out.append(Rect2(Vector2(cut.position.x, cut.end.y), Vector2(cut.size.x, a.end.y - cut.end.y)))
	return out

# The places to walk, in order, from the landing to the far deck (tests use this).
func _course_route(i: int, top: Vector3, ahead: Vector3, far: Vector3) -> Array:
	var side := ahead.cross(Vector3.UP)
	var out: Array = []
	if i == HOOK_STAGE:
		# Deck centres, and what to aim the hook at from the one before.
		var from := 17.0
		for k in 3:
			var long := 16.0 if k == 2 else 14.0
			out.append({"deck": top + ahead * (from + 22.0 + long * 0.5), "hook": top + ahead * (from + 22.0 + long + 0.6) + Vector3.UP * 9.0, "ahead": ahead})
			from += 22.0 + long
		return out
	out.append(top + ahead * 14.0)
	for s in COURSE_FLOORS[i]:
		out.append(top + ahead * s[0] + side * s[1] + Vector3.UP * s[2])
	out.append(far)
	return out

# The climb's own shovers: which monkeys landing `i` holds, true for an alpha. Two on the low landings,
# three in the middle, four at the top; an alpha now and then from the fourth, always from the fourteenth,
# two on the last two. sky/hell_campaign.gd brings them over the rim when you arrive.
static func troop_for(i: int) -> Array:
	if i < 1 or i >= STAGES:
		return []
	var size := 2 if i <= 6 else (3 if i <= 13 else 4)
	var alphas := 2 if i >= 18 else (1 if i >= 14 or (i >= 4 and i % 3 == 1) else 0)
	var out: Array = []
	for k in size:
		out.append(k < alphas)
	return out

# What lives on each landing: lighter below, heavier and more mixed above. Imps, crawlers, the flayed,
# spitters and stalkers walk and fight on the landing; an abomination comes from the Blood Citadel up.
func _fight_for(i: int) -> Array:
	var table := [
		[["skitter", Vector3(-8, 1, 4)], ["skitter", Vector3(8, 1, 4)], ["skitter", Vector3(0, 1, -9)], ["deathmoth", Vector3(0, 5, -12)]],
		[["harvestman", Vector3(0, 6, -8)], ["skitter", Vector3(-7, 1, 2)], ["skitter", Vector3(7, 1, 2)], ["deathmoth", Vector3(4, 5, 6)]],
		[["centipede", Vector3(-9, 1, -10)], ["deathmoth", Vector3(10, 5, -8)], ["deathmoth", Vector3(-10, 5, 8)]],
		[["mantis", Vector3(0, 2, -13)], ["centipede", Vector3(-9, 2, -6)], ["skitter", Vector3(9, 1, -6)]],
		[["harvestman", Vector3(-10, 6, -10)], ["harvestman", Vector3(10, 6, -10)], ["mantis", Vector3(0, 2, -16)]],
		[["centipede", Vector3(-9, 3, -8)], ["mantis", Vector3(9, 2, -8)], ["skitter", Vector3(0, 1, 9)], ["skitter", Vector3(-9, 1, 9)]],
		[["priest", Vector3(0, 5, -14)], ["centipede", Vector3(10, 1, 6)], ["deathmoth", Vector3(-8, 5, -4)], ["harvestman", Vector3(12, 6, -9)]],
	]
	var defs: Array = table[(i - 1) % table.size()].duplicate(true)
	if i >= 8:
		defs.append(["abomination" if i % 3 == 0 else "harvestman", Vector3(10 * _jitter(i, 7), 6, -12)])
	if i >= 14:
		defs.append(["skitter", Vector3(-12, 1, 6)])
		defs.append(["mantis", Vector3(-10, 2, -6)])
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
	var tunnel = Sculpt.new(4.0)
	Profane.smear(tunnel, [at(2, 0.07, -26), at(-1, 0.07, -45), at(1.5, 0.07, -62), at(-1, 0.07, -80), at(0, 0.07, -100), at(0, 0.07, -112)], 0.7)
	Gore.pool(tunnel, at(1, 0.07, -50), 1.2)
	Gore.pool(tunnel, at(-2, 0.07, -92), 1.5)
	for k in 3:
		Gore.growth(tunnel, at(7.1, 2.5 + (k % 3) * 2.0, -34 - k * 20), Vector3(-1, 0, 0), 0.9 + 0.3 * (k % 2))
		Gore.growth(tunnel, at(-7.1, 3.0 + (k % 2) * 3.0, -42 - k * 20), Vector3(1, 0, 0), 0.8)
	for k in 2:
		Gore.bleed(tunnel, at(7.0, 8.5, -34 - k * 40), Vector3(0, 0, 1), Vector3(-1, 0, 0), 5, 5.0)
	Gore.cage(tunnel, at(0, 9.0, -48), 3.0)
	Gore.cage(tunnel, at(1, 9.0, -78), 4.0)
	Gore.stake(tunnel, at(5.5, 0.07, -66), 3.0)
	Gore.bones(tunnel, at(-5.5, 0.07, -104), 1.6)
	Profane.smear(tunnel,[at(-4,0.08,-46),at(-5,0.08,-53),at(-12,0.08,-56),at(-21,0.08,-58)],0.8)
	Gore.bones(tunnel,at(-23,0.07,-60),2.1)
	Gore.growth(tunnel,at(-0.6,1.4,-38),Vector3.LEFT,1.6)
	# Written on the east wall itself (its face is at x = 7): `out` is the wall's normal and `right` runs
	# along it, so the strokes sit on the brick instead of hanging across the passage.
	Profane.words(tunnel, "LIE DOWN", at(7.0, 3.0, -27.6), Vector3.BACK, Vector3.LEFT, 0.8, Profane.FRESH)
	Profane.words(tunnel, "HE IS IN YOU", at(7.0, 3.2, -61.5), Vector3.BACK, Vector3.LEFT, 0.8, Profane.SETTLED)
	# Three hanging over the whole passage, not one over every arch: the writing and the growths carry
	# the walls, and the space between them is what makes either read.
	for h in [[5.2, -30.5, 3.4, 1.0], [-5.4, -50.5, 4.0, 2.4], [4.6, -107.0, 3.2, 5.2]]:
		Profane.hanged(tunnel, at(h[0], 8.9, h[1]), h[2], h[3], h[0])
	Profane.crucified(tunnel, at(-6.4, 0.02, -38.0), Vector3(1, 0, 0.25).normalized(), 3.0, -38.0)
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
	for k in 3:
		var a := k * TAU / 3.0 + 0.3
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
			if COURSES.has(i) and p.normalized().dot(COURSES[i]) > 0.5:
				continue
			detail.tube([[p,1.5,1.2],[p+Vector3(side*5,2,1),1.1,0.9],[p+Vector3(side*8,8+k,1.6),0.7,0.5],[p+Vector3(side*5,13+k,2),0.04,0.04]],Gore.BONE,6,0.15)
	var ruin := MeshInstance3D.new()
	ruin.mesh = preload("res://sky/hell_castles.gd").mesh_for(design)
	ruin.material_override = Gore.Beasts.material()
	ruin.position = top + Vector3(25*_jitter(i,24),-18,side*(102+20*_jitter(i,5)))
	ruin.scale = Vector3.ONE*(0.26 + absf(_jitter(i,9))*0.13)
	ruin.rotation.y = _jitter(i,14)*PI
	node.add_child(ruin)
	_rim(detail, i, 400 + i)
	var fittings := Gore.node_for(detail,"Deck supports")
	fittings.position = top
	node.add_child(fittings)

# The rim of a landing: what is left of a parapet, and what hangs from it into the dark. Everything
# sits within two metres of the edge (and the hangings under it), so the middle of the deck and the
# pad's throw stay clear, and none of it is solid.
func _rim(sc, i: int, seed_of: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_of, 8817])
	var metal: Color = Gore.BONE if i >= 14 else Gore.IRON
	var standing: Array = []
	for k in 12:
		var a := TAU * k / 12.0 + rng.randf_range(-0.12, 0.12)
		var out := Vector3(cos(a), 0, sin(a))
		if rng.randf() > 0.74:
			continue
		var tall := rng.randf_range(0.5, 1.55)
		# A post, leaning out over the drop, its foot still in the stone.
		sc.tube([[out*15.3-Vector3.UP*0.9,0.1,0.1],[out*15.3+out*0.26+Vector3.UP*tall*0.45,0.062,0.062],[out*15.3+out*0.42+Vector3.UP*tall,0.042,0.042]],metal,5,0.14)
		standing.append([out*15.6+Vector3.UP*tall,k])
		# Somebody has grown an eye on one since it was put up.
		if rng.randf() < 0.26:
			_eye_growth(sc, out*15.6+Vector3.UP*(0.3+tall*0.45), (out+Vector3.UP*0.8).normalized(), 0.5+0.3*rng.randf(), seed_of+k)
	# A rail of links strung between the posts that still stand, sagging in the middle.
	for j in maxi(0, standing.size()-1):
		if standing[j+1][1]-standing[j][1] != 1 or rng.randf() < 0.3:
			continue
		var from: Vector3 = standing[j][0]
		var to: Vector3 = standing[j+1][0]
		for link in 7:
			var t := (link+0.5)/7.0
			var p := from.lerp(to,t) + Vector3.DOWN*sin(t*PI)*0.38
			var side := Vector3(0.075,0,0) if link % 2 else Vector3(0,0,0.075)
			sc.tube([[p+Vector3.UP*0.08,0.02,0.02],[p+side,0.02,0.02],[p-Vector3.UP*0.08,0.02,0.02],[p-side,0.02,0.02],[p+Vector3.UP*0.08,0.02,0.02]],metal,3,0.0)
	# What hangs off the edge: threads with something on the end of them, chains with a cage, or ribs
	# where the reach has gone pale.
	var roots: Array = []
	for k in standing.size():
		roots.append(standing[k][0])
	for k in 2:
		var root: Vector3 = roots[(k*4) % roots.size()] if not roots.is_empty() else Vector3(cos(k*2.4),0,sin(k*2.4))*15.5
		if i <= 6:
			# THE HANGING THREADS: a strand from the rail down into the dark, and a knot of eyes on it.
			var drop := 24.0+26.0*rng.randf()
			var sway := Vector3(rng.randf_range(-3.5,3.5),0,rng.randf_range(-3.5,3.5))
			sc.tube([[root,0.018,0.018],[root+Vector3.DOWN*drop*0.5+sway*0.4,0.011,0.011],[root+Vector3.DOWN*drop+sway,0.007,0.007]],Bugs.WEB,3)
			_eye_growth(sc, root+Vector3.DOWN*drop+sway, Vector3.DOWN, 0.85, seed_of*3+k)
		elif i <= 13:
			# THE SLEEPLESS CHOIR: iron, and a cage that has been hanging there since before you came.
			Gore.cage(sc, root+Vector3.UP*0.4, 20.0+16.0*rng.randf())
		else:
			# THE PALE REACH: ribs, rising out of the edge with nothing left inside them.
			var out := Vector3(root.x,0,root.z).normalized()
			if COURSES.has(i) and out.dot(COURSES[i]) > 0.65:
				continue
			sc.tube([[root-Vector3.UP*0.5,1.0,0.85],[root+out*1.9+Vector3.UP*3.6,0.72,0.6],[root+out*2.7+Vector3.UP*8.2,0.4,0.32],[root+out*1.5+Vector3.UP*12.0,0.0,0.0]],Gore.BONE,5,0.2)

# ---------------------------------------------------------------- the craft, and what watches

# A ring of candles: wax, and a cold flame on each.
func _candles(sc, centre: Vector3, radius: float, count: int) -> void:
	for i in count:
		var a := i * TAU / count
		var p := centre + Vector3(cos(a), 0, sin(a)) * radius
		var high := 0.18 + 0.3 * fposmod(sin(i * 12.9 + radius), 1.0)
		sc.tube([[p, 0.07, 0.07], [p + Vector3(0, high, 0), 0.055, 0.055]], Gore.BONE, 6, 0.1)
		sc.spike(p + Vector3(0, high, 0), Vector3(0, 0.2, 0), 0.045, Color(0.55, 0.95, 0.8, 0.0))

# A figure of bound sticks, hung or planted.
func _effigy(sc, base: Vector3, high: float) -> void:
	var wood := Color(0.1, 0.075, 0.07, 1.0)
	var hip := base + Vector3(0, high * 0.45, 0)
	var neck := base + Vector3(0, high * 0.8, 0)
	for side in [-1.0, 1.0]:
		sc.tube([[base + Vector3(side * high * 0.2, 0, 0), 0.05, 0.05], [hip, 0.06, 0.06]], wood, 4, 0.25)
		sc.tube([[neck, 0.05, 0.05], [neck + Vector3(side * high * 0.36, -high * 0.14, 0), 0.03, 0.03]], wood, 4, 0.25)
	sc.tube([[hip, 0.08, 0.08], [neck, 0.06, 0.06]], wood, 4, 0.2)
	var loop: Array = []
	for i in 9:
		var a := i * TAU / 8.0
		loop.append([neck + Vector3(cos(a) * high * 0.13, high * 0.15 + sin(a) * high * 0.13, 0), 0.028, 0.028])
	sc.tube(loop, wood, 4, 0.2)
	sc.blob(neck + Vector3(0, high * 0.15, 0), Vector3.ONE * high * 0.035, Color(0.3, 1.0, 0.75, 0.0), 0.0, 3, 6)

# A bare tree, twisted, with charms hanging from it.
func _tree(sc, base: Vector3, high: float, seed_of: int) -> void:
	var bark := Color(0.06, 0.05, 0.085, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_of, 4021])
	var top := base + Vector3(rng.randf_range(-1, 1), high, rng.randf_range(-1, 1))
	sc.tube([[base, high * 0.075, high * 0.075], [base.lerp(top, 0.5) + Vector3(0.7, 0, -0.4), high * 0.045, high * 0.045], [top, 0.04, 0.04]], bark, 7, 0.2)
	for i in 7:
		var from := base.lerp(top, rng.randf_range(0.45, 0.9))
		var a := rng.randf() * TAU
		var out := from + Vector3(cos(a) * high * 0.3, rng.randf_range(0.0, high * 0.25), sin(a) * high * 0.3)
		var bend := from.lerp(out, 0.5) + Vector3(0, high * 0.12, 0)
		sc.tube([[from, high * 0.028, high * 0.028], [bend, high * 0.018, high * 0.018], [out, 0.0, 0.0]], bark, 5, 0.2)
		if i % 2 == 0:
			var charm := bend + Vector3(0, -rng.randf_range(1.0, 2.4), 0)
			sc.tube([[bend, 0.012, 0.012], [charm, 0.012, 0.012]], Gore.BONE, 3)
			_effigy(sc, charm + Vector3(0, -0.6, 0), 0.7)

func _stone(sc, base: Vector3, high: float, turn: float) -> void:
	sc.plate(base + Vector3(0, high * 0.5, 0), Vector3(high * 0.32, high, high * 0.18), Color(0.13, 0.13, 0.18, 1.0), 0.14, Vector3(0, turn, 0.07 * sin(turn * 3.0)))
	var face := Basis(Vector3.UP, turn) * Vector3(0, 0, high * 0.11)
	for side in [-1.0, 1.0]:   # an open eye cut into it, both sides
		var mid: Vector3 = base + Vector3(0, high * 0.66, 0) + face * side
		var across := Basis(Vector3.UP, turn) * Vector3(high * 0.11, 0, 0)
		for lid in [-1.0, 1.0]:
			sc.tube([[mid - across, 0.02, 0.02], [mid + Vector3(0, lid * high * 0.055, 0), 0.035, 0.035], [mid + across, 0.02, 0.02]], Color(0.35, 0.85, 0.75, 0.0), 4)
		sc.blob(mid, Vector3.ONE * high * 0.025, Color(0.6, 0.35, 1.0, 0.0), 0.0, 3, 6)

func _witchery() -> void:
	root.add_child(watch)
	# Circles on the floors: where you woke, where the bones are, where she waits.
	for spot in [[at(-11, 0.1, -6), 7.0, VIOLET], [at(1.5, 0.1, -18), 6.0, WITCH], [at(-22, 0.1, -56), 9.0, VIOLET], [at(0, 0.1, -135), 17.0, VIOLET],
			[at(150, 9.1, 0), 20.0, WITCH], [at(-150, -4.9, 0), 18.0, VIOLET], [at(0, 0.1, 170), 56.0, VIOLET], [at(34, -2.9, -72), 7.0, WITCH]]:
		var circle := Eyes.sigil(spot[1], spot[2], 0.75)
		circle.position = spot[0]
		watch.add_child(circle)
	var things = Sculpt.new(909)
	_candles(things, at(-11, 0.07, -6), 3.1, 13)
	_candles(things, at(0, 0.07, -135), 7.4, 17)
	_candles(things, at(-22, 0.07, -56), 3.9, 11)
	_candles(things, at(150, 9.07, 0), 8.8, 21)
	for spot in [at(-3, 0.07, -26), at(5, 0.07, -79), at(-20, 0.07, -126), at(20, 0.07, -150)]:
		_effigy(things, spot, 1.7)
	for k in 6:
		_effigy(things, at(sin(k * 2.2) * 3.0, 5.6 + sin(k * 3.7), -30.0 - k * 13.0), 0.9)
		things.tube([[at(sin(k * 2.2) * 3.0, 6.3 + sin(k * 3.7), -30.0 - k * 13.0), 0.012, 0.012], [at(sin(k * 2.2) * 3.0, 9.0, -30.0 - k * 13.0), 0.012, 0.012]], Gore.BONE, 3)
	for k in 9:
		var a := k * TAU / 9.0 + 0.2
		_stone(things, at(cos(a) * 33.0, 0.0, 170 + sin(a) * 33.0), 5.0 + 1.6 * (k % 3), -a + PI / 2)
	for k in 5:
		var a := k * TAU / 5.0
		_tree(things, at(150 + cos(a) * 13.0, 9.0, sin(a) * 13.0), 9.0, k)
		_tree(things, at(-150 + cos(a + 0.6) * 13.0, -5.0, sin(a + 0.6) * 13.0), 8.0, k + 20)
	root.add_child(Gore.node_for(things, "Craft"))
	for entry in stages:
		if entry.index < STAGES:
			var made = Sculpt.new(1200.0 + entry.index)
			_tree(made, entry.top + Vector3(-13, 0, -13), 8.0, entry.index)
			_stone(made, entry.top + Vector3(13, 0, -13), 4.0, _jitter(entry.index, 50) * PI)
			_candles(made, entry.top, 4.2, 9)
			entry.node.add_child(Gore.node_for(made, "Craft"))
			var circle := Eyes.sigil(11.0, WITCH if entry.index % 2 else VIOLET, 0.7)
			circle.position = entry.top + Vector3(0, 0.09, 0)
			entry.node.add_child(circle)

# Eyes. In the walls of the first rooms (psychosis closes the ones you stare at) and huge ones far off.
func _watchers() -> void:
	for spot in [[-22.3, 7.5, -9, 2.6], [22.3, 9.0, 11, 3.2], [-9, 10.5, -22.3, 2.0], [12, 7.0, 22.3, 2.4],
			[6.8, 5.4, -30, 1.2], [-6.8, 3.6, -52, 0.8], [6.8, 6.2, -63, 1.5], [-6.8, 5.8, -84, 1.3], [-6.8, 2.4, -96, 0.7], [6.8, 4.4, -108, 1.1],
			[-29.8, 3.5, -56, 2.2], [0, 9.4, -156.6, 3.4], [-12, 7.5, -156.6, 1.4], [13, 4.0, -156.6, 1.1], [-21.8, 6.0, -130, 1.8], [-21.8, 8.5, -148, 1.0],
			[38.3, 13.0, -72, 3.4], [38.3, 4.0, -69, 1.2]]:
		var lidded := Eyes.eye(spot[3], WITCH if eyes.size() % 3 else VIOLET, 1.0)
		lidded.position = at(spot[0], spot[1], spot[2])
		watch.add_child(lidded)
		eyes.append({"node": lidded, "open": 1.0})
	# Over the domain and beside the climb, too large to be anything.
	for spot in [[at(-130, 60, 250), 46.0], [at(120, 34, 290), 30.0]]:
		var far := Eyes.eye(spot[1], VIOLET)
		far.position = spot[0]
		watch.add_child(far)
	for entry in stages:
		if entry.index % 2 == 0:
			var far := Eyes.eye(18.0 + entry.index, WITCH if entry.index % 4 == 0 else VIOLET)
			far.position = entry.top + Vector3(_jitter(entry.index, 60) * 40.0, 24.0, (70.0 + 30.0 * _jitter(entry.index, 61)) * (1.0 if entry.index % 4 else -1.0))
			entry.node.add_child(far)
	# None in the guardian's domain: two swarms of beetles on an 80 m open floor only read as a scatter
	# of eyes on the ground, and she is the eyes there. The arena's watching is on its piers.
	swarm_spots = [at(0, 0.08, -15), at(-3, 0.08, -34), at(2, 0.08, -60), at(-22, 0.08, -58), at(0, 0.08, -102), at(-8, 0.08, -133), at(9, 0.08, -146),
		at(34, -2.92, -72), at(68, 0.08, -10), at(150, 9.08, 6), at(-63, 0.08, 10)]

# ---------------------------------------------------------------- the horrors of the first rooms

# A swelling of flesh out of a surface, crowded with eyes. `out` points away from the surface.
func _eye_growth(sc, centre: Vector3, out: Vector3, size: float, seed_of: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_of, 909090])
	var side := out.cross(Vector3.UP).normalized()
	var up := side.cross(out).normalized()
	sc.blob(centre, side.abs() * size + up.abs() * size * 0.85 + out.abs() * size * 0.4, Gore.FLESH, 0.3, 6, 10)
	for i in 9:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.85) * size
		var p := centre + side * cos(a) * r + up * sin(a) * r * 0.8 + out * size * (0.42 - 0.2 * r / size)
		var looks := (out + side * rng.randf_range(-0.5, 0.5) + up * rng.randf_range(-0.5, 0.5)).normalized()
		Bugs._eye(sc, p, size * rng.randf_range(0.11, 0.26), looks, Bugs.IRIS if i % 3 else Bugs.VIOLET)
	for i in 7:
		var a := i * TAU / 7.0 + rng.randf()
		var from := centre + (side * cos(a) + up * sin(a)) * size * 0.8
		var to := from + (side * cos(a) + up * sin(a)) * size * rng.randf_range(0.6, 1.4) - out * size * 0.12
		sc.tube([[from, size * 0.1, size * 0.1], [from.lerp(to, 0.5) + out * size * 0.1, size * 0.06, size * 0.06], [to, 0.0, 0.0]], Gore.FLESH, 5, 0.25)

# Somebody, wrapped and hung by the feet of the roof, with one eye left open in the wrapping.
func _sleeper(top: Vector3, drop: float, seed_of: int) -> void:
	var sc = Sculpt.new(1500.0 + seed_of)
	var silk := Color(0.33, 0.33, 0.42, 1.0)
	var head := Vector3(0, -drop - 1.9, 0)
	sc.tube([[Vector3.ZERO, 0.02, 0.02], [Vector3(0, -drop, 0), 0.03, 0.03]], silk, 4)
	sc.tube([[Vector3(0, -drop, 0), 0.08, 0.08], [Vector3(0, -drop - 0.5, 0), 0.24, 0.2], [Vector3(0.05, -drop - 1.05, 0), 0.34, 0.27], [Vector3(-0.04, -drop - 1.6, 0), 0.2, 0.17], [head, 0.26, 0.24], [head - Vector3(0, 0.3, 0), 0.06, 0.06]], silk, 9, 0.2)
	for i in 6:
		var y := -drop - 0.35 - i * 0.27
		var loop: Array = []
		for k in 11:
			var a := k * TAU / 10.0
			loop.append([Vector3(cos(a) * 0.31, y + sin(a + i) * 0.09, sin(a) * 0.25), 0.018, 0.018])
		sc.tube(loop, silk.lightened(0.15), 3, 0.3)
	Bugs._eye(sc, head + Vector3(0.06, -0.02, -0.2), 0.085, Vector3(0, 0, -1), Bugs.IRIS)
	var node := Gore.node_for(sc, "Sleeper")
	node.position = top
	watch.add_child(node)
	sleepers.append({"node": node, "phase": seed_of * 1.7})

func _horrors() -> void:
	var sc = Sculpt.new(6161)
	var n := 0
	for spot in [
			[at(-22.3, 3.2, -12), Vector3.RIGHT, 1.5], [at(22.3, 5.0, -15), Vector3.LEFT, 1.9], [at(-13, 8.0, -22.3), Vector3.BACK, 1.6], [at(14, 3.0, -22.3), Vector3.BACK, 1.0],
			[at(6.9, 3.0, -38), Vector3.LEFT, 0.8], [at(-6.9, 5.0, -47), Vector3.RIGHT, 1.2], [at(6.9, 2.2, -58), Vector3.LEFT, 0.7], [at(-6.9, 3.4, -78), Vector3.RIGHT, 1.3],
			[at(6.9, 5.4, -92), Vector3.LEFT, 1.1], [at(-6.9, 2.0, -104), Vector3.RIGHT, 0.9], [at(-30, 5.0, -52), Vector3.RIGHT, 1.4],
			[at(-21.9, 3.0, -124), Vector3.RIGHT, 1.5], [at(-10, 8.0, -156.9), Vector3.BACK, 2.0], [at(11, 6.5, -156.9), Vector3.BACK, 1.4]]:
		n += 1
		_eye_growth(sc, spot[0], spot[1], spot[2], n)
	root.add_child(Gore.node_for(sc, "Watching growths"))
	var k := 0
	for spot in [[at(-17, 14, -14), 7.5], [at(18, 14, -17), 6.5], [at(4.8, 9, -31), 3.4], [at(-5.2, 9, -53), 3.8], [at(5.6, 9, -64), 3.2], [at(-5.0, 9, -74), 3.6],
			[at(5.0, 9, -83), 3.0], [at(-5.6, 9, -101), 3.3], [at(-18, 12, -132), 5.0], [at(17, 12, -125), 4.2], [at(6, 12, -152), 5.6]]:
		k += 1
		_sleeper(spot[0], spot[1], k)

# ---------------------------------------------------------------- landmarks

# Far structures that say where you are: colossal, off the route, never solid. A ring of spires,
# ribs and a fortress wall round the whole climb, at heights that put one always in view.
func _landmarks() -> void:
	var node := Node3D.new()
	node.name = "Landmarks"
	root.add_child(node)
	var axis := Vector3(start.x, 0, start.z).lerp(Vector3(depths.zero.x, 0, depths.zero.z), 0.5)
	var shapes := [_colossus(0), _colossus(1), _colossus(2), _colossus(3)]
	for i in 44:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([i, 8128])
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(170.0, 330.0)
		var y := rng.randf_range(-2960.0, -60.0)
		var kind: int = [0, 2, 1, 3][i % 4]
		var one := MeshInstance3D.new()
		one.mesh = shapes[kind]
		one.material_override = Gore.material()
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.position = Vector3(axis.x + cos(angle) * radius, y, axis.z + sin(angle) * radius)
		# The dead face the climb. The rock lies as it likes.
		one.rotation = Vector3(rng.randf_range(-0.07, 0.07), PI / 2.0 - angle + PI, rng.randf_range(-0.07, 0.07)) if kind < 2 else Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
		one.scale = Vector3.ONE * rng.randf_range(26.0, 48.0)
		node.add_child(one)
		if i % 4 == 0:
			# Something on top of it, looking at the climb.
			var lidded := Eyes.eye(rng.randf_range(14.0, 30.0), WITCH if i % 8 == 0 else VIOLET)
			lidded.position = one.position + Vector3(0, one.scale.y * 1.9, 0)
			watch.add_child(lidded)

# The shapes that hang in the dark round the climb, about three metres tall before they are scaled up:
# a giant head down on a cross, a giant hung by the feet, and two splinters of black rock, pointed at
# both ends (the cones they replace were sawn off flat underneath, which is all you saw from below).
func _colossus(kind: int) -> ArrayMesh:
	var sc = Sculpt.new(70 + kind)
	if kind == 0:
		Profane.crucified(sc, Vector3.DOWN * 1.5, Vector3.BACK, 3.2, 3.0, false)
		# Torn out of something, and still chained to it.
		for s in [-1.0, 1.0]:
			_links(sc, Vector3(s * 0.85, -0.45, 0), Vector3(s * 0.5, 3.2, -0.3))
	elif kind == 1:
		Profane.hanged(sc, Vector3.UP * 3.4, 2.6, 0.0, 6.0)
		_links(sc, Vector3(0.05, 0.8, 0), Vector3(0.0, 3.6, 0.0))
	else:
		for k in 4 if kind == 2 else 6:
			var a := k * 2.39996
			var foot := Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else 0.24 + 0.05 * k)
			var tall := 1.9 if k == 0 else 1.2 - 0.12 * k
			var lean := Vector3(cos(a) * 0.12, 0, sin(a) * 0.12)
			var wide := tall * 0.14
			sc.tube([[foot - Vector3.UP * tall - lean, 0.0, 0.0], [foot - Vector3.UP * tall * 0.55 + lean * 0.5, wide * 0.55, wide * 0.4], [foot - Vector3.UP * tall * 0.1, wide, wide * 0.8], [foot + Vector3.UP * tall * 0.25 - lean * 0.4, wide * 0.8, wide * 0.9], [foot + Vector3.UP * tall * 0.7 + lean, wide * 0.35, wide * 0.3], [foot + Vector3.UP * tall * 1.1 + lean * 2.0, 0.0, 0.0]], Gore.SLAB, 6, 0.3)
		if kind == 3:     # something was run through on it
			Gore.bleed(sc, Vector3(0, 0.5, 0.2), Vector3.RIGHT, Vector3.BACK, 4, 1.1)
			Profane.man(sc, Transform3D(Basis(Vector3.BACK, PI * 0.5).scaled(Vector3.ONE * 0.55), Vector3(0.5, 0.45, 0.22)), {}, true, 4.0)
	return sc.to_mesh()

func _links(sc, from: Vector3, to: Vector3) -> void:
	var count := int(from.distance_to(to) / 0.17)
	var d := (to - from).normalized()
	for k in count:
		var p := from.lerp(to, (k + 0.5) / count)
		var w := (Vector3.RIGHT if k % 2 else Vector3.BACK) * 0.055
		sc.tube([[p + d * 0.11, 0.022, 0.022], [p + w, 0.022, 0.022], [p - d * 0.11, 0.022, 0.022], [p - w, 0.022, 0.022], [p + d * 0.11, 0.022, 0.022]], Gore.IRON, 3, 0.0)

# ---------------------------------------------------------------- the opening, told in what is left

# Remains and marks in the first rooms, in the order they are met, from the ordinary to the wrong.
func _storytelling() -> void:
	var node := Node3D.new()
	node.name = "Remains"
	root.add_child(node)
	var bone := bone_material
	var dark = world.matte(Color(0.03, 0.025, 0.03))
	var stain = world.matte(Color(0.22, 0.02, 0.02))
	# The tunnel: dropped crates and a broken cart (ordinary), then handprints and a trail up the wall.
	for k in range(1, 6):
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
	# The north wall: the star on its point, and a cross under it the wrong way up.
	var rite = Sculpt.new(666)
	var heart := at(0, 6.2, -156.94)
	for i in 5:
		var a := -PI / 2.0 + i * TAU / 5.0
		var b := a + 2.0 * TAU / 5.0
		var p := heart + Vector3(cos(a), sin(a), 0) * 3.1
		var q := heart + Vector3(cos(b), sin(b), 0) * 3.1
		Profane._line(rite, p, q, (q - p).cross(Vector3.BACK), 0.28, Profane.FRESH)
		Profane.runs(rite, p, Vector3.RIGHT, Vector3.BACK, 0.5, 3.0, 7)
	for k in 44:
		var a := k * TAU / 44.0
		var b := (k + 1) * TAU / 44.0
		Profane._line(rite, heart + Vector3(cos(a), sin(a), 0) * 3.35, heart + Vector3(cos(b), sin(b), 0) * 3.35, Vector3(cos(a), sin(a), 0), 0.2, Profane.SETTLED)
	Profane.words(rite, "HE IS RISEN", at(0, 10.6, -156.94), Vector3.RIGHT, Vector3.BACK, 1.1, Profane.SETTLED)
	for side in [-1.0, 1.0]:
		Profane.crucified(rite, at(side * 5.6, 0.02, -156.4), Vector3.BACK, 4.0, side)
		Profane.crucified(rite, at(side * 10.0, 0.02, -126.2), Vector3.BACK, 3.2, side + 5.0)
	Profane.sacrifice(rite, at(0, 0.0, -152.4), Vector3.RIGHT)
	depths._solid(node, at(0, 0.55, -152.4), Vector3(2.4, 1.1, 1.2))
	Profane.seal(rite, at(0, 0.03, -138), 4.2, Vector3.BACK, Profane.SETTLED, 0.16)
	for h in [[-5, -127, 2.6, 0.5], [4, -132, 3.4, 2.0], [-13, -137, 2.2, 3.7], [13, -121, 3.0, 1.1]]:
		Profane.hanged(rite, at(h[0], 11.9, h[1]), h[2] + 2.0, h[3], h[0])
	node.add_child(Gore.node_for(rite, "Rite"))
	# The altar is the one thing in there that is lit on purpose.
	var red := OmniLight3D.new()
	red.position = at(0, 3.4, -150)
	red.light_color = Color(1.0, 0.16, 0.06)
	red.omni_range = 15.0
	red.set_meta("energy", 5.0)
	red.set_meta("steady", true)
	root.add_child(red)
	lights.append(red)
	# Lights: a few, low and local, so the dark has edges. Each is flickered by the campaign.
	for p in [at(0, 6, -35), at(0, 6, -85), at(-22, 5, -56), at(-17, 9, -140), at(17, 9, -140), at(0, 4, -150)]:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color(1.0, 0.5, 0.26)
		lamp.set_meta("energy", 3.2)
		lamp.omni_range = 19.0
		lamp.shadow_enabled = false
		root.add_child(lamp)
		lights.append(lamp)
