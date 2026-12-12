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

const ROCK := Color(0.11, 0.075, 0.07)
const BONE := Color(0.42, 0.37, 0.3)
const RIM := Color(0.55, 0.07, 0.03)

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
var rock_material: StandardMaterial3D
var bone_material: StandardMaterial3D
var edge_material: StandardMaterial3D

func at(x: float, y: float, z: float) -> Vector3:
	return start + Vector3(x, y, z)

func build(owner_world, throne_top: Vector3) -> void:
	world = owner_world
	depths = world.depths
	start = throne_top
	rock_material = world.matte(ROCK)
	bone_material = world.matte(BONE)
	edge_material = world.glow(RIM)
	root = Node3D.new()
	root.name = "HellLevel"
	world.add_child(root)
	_tunnel()
	_ossuary()
	_chainworks()
	_drowned()
	_domain()
	_ascent()
	world.Batch.merge(root, [ascent_root])

# ---------------------------------------------------------------- pieces

# A walkable slab: `top` is the middle of its upper face.
func _slab(parent: Node3D, label: String, top: Vector3, size: Vector2, thick: float = 2.0) -> Node3D:
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	var middle := top - Vector3(0, thick * 0.5, 0)
	var box := Vector3(size.x, thick, size.y)
	depths._solid(node, middle, box)
	world.decoration(node, middle, world.box_mesh(box), rock_material)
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

# ---------------------------------------------------------------- the north

func _tunnel() -> void:
	var node := Node3D.new()
	node.name = "MeatTunnel"
	root.add_child(node)
	_slab(node, "tunnel floor", at(0, 0, -68.5), Vector2(14, 89))
	# Walls and roof: 9 m high. The west wall has a doorway into a nook.
	_block(node, at(8, 4.5, -68.5), Vector3(2, 9, 89), bone_material)
	_block(node, at(-8, 4.5, -87.5), Vector3(2, 9, 51), bone_material)
	_block(node, at(-8, 4.5, -37), Vector3(2, 9, 26), bone_material)
	_block(node, at(0, 9.5, -68.5), Vector3(18, 1, 89))
	_slab(node, "tunnel nook", at(-22, 0, -56), Vector2(16, 16))
	_block(node, at(-30.5, 4.5, -56), Vector3(1, 9, 16), bone_material)
	_block(node, at(-22, 4.5, -48.5), Vector3(16, 9, 1), bone_material)
	_block(node, at(-22, 4.5, -63.5), Vector3(16, 9, 1), bone_material)
	_loot(at(-24, 0, -56), "health")
	_loot(at(-20, 0, -56), "ammo")
	routes["north"] = [at(0, 0, -28), at(0, 0, -60), at(0, 0, -100), at(0, 0, -125)]
	_encounter("tunnel", at(0, 0, -62), 40.0, [["doll", Vector3(-3, 1.5, -20)], ["doll", Vector3(3, 1.5, -26)]])

func _ossuary() -> void:
	var node := Node3D.new()
	node.name = "Ossuary"
	root.add_child(node)
	_slab(node, "ossuary floor", at(0, 0, -135), Vector2(44, 44))
	_block(node, at(0, 6, -158), Vector3(46, 12, 2), bone_material)
	_block(node, at(-23, 6, -135), Vector3(2, 12, 44), bone_material)
	_block(node, at(23, 6, -135), Vector3(2, 12, 44), bone_material)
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
	_encounter("ossuary", at(0, 0, -135), 45.0, [["lanky", Vector3(-12, 3, -13)], ["lanky", Vector3(12, 3, -15)], ["bomber", Vector3(0, 5, -5)]])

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
	_encounter("chainworks", island, 55.0, [["tall_one", Vector3(0, 5, 0)], ["lancer", Vector3(-8, 8, 6)], ["lancer", Vector3(8, 8, 6)]], false, true)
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
	_encounter("drowned", island, 50.0, [["crow", Vector3(-6, 6, 0)], ["crow", Vector3(6, 7, 2)], ["crow", Vector3(0, 8, -6)], ["crow", Vector3(-4, 9, 6)], ["crow", Vector3(5, 6, -5)]])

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
	_encounter("guardian", floor_top, 48.0, [["boss_hell", Vector3(0, 14, 0)]], true)
	# The first thing that finds you: two things in the dark near the start.
	_encounter("waking", start, 70.0, [["mite", Vector3(-40, 5, 0)], ["mite", Vector3(38, 6, 6)]])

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
		var node := _slab(ascent_root, "ascent %d" % i, top, size)
		node.visible = false
		depths._set_collisions_enabled(node, false)
		ascent.append({"node": node, "top": top, "size": size})
		if rest:
			_loot(top, "health")
	var angle_end := 40 * 0.5 + 0.35
	var summit := centre + Vector3(cos(angle_end) * 20.0, 82.0, sin(angle_end) * 20.0)
	var node := _slab(ascent_root, "ascent summit", summit, Vector2(14, 14))
	node.visible = false
	depths._set_collisions_enabled(node, false)
	ascent.append({"node": node, "top": summit, "size": Vector2(14, 14)})
	# A pale column up the middle of it, to see from the domain once it is raised.
	world.decoration(ascent_root, centre + Vector3(0, 45, 0), world.box_mesh(Vector3(1.2, 90, 1.2)), world.glow(Color(0.5, 0.09, 0.05)))
