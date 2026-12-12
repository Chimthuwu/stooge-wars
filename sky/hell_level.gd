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
const CONCRETE := Color(0.15, 0.145, 0.14)     # dirty concrete walls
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
var lights: Array = []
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
	bone_material = world.matte(BONE)
	wall_material = world.matte(CONCRETE)
	edge_material = world.glow(RIM)
	root = Node3D.new()
	root.name = "HellLevel"
	world.add_child(root)
	_awakening()
	_tunnel()
	_ossuary()
	_chainworks()
	_drowned()
	_domain()
	_ascent()
	_stages()
	_landmarks()
	_storytelling()
	_gore()
	world.Batch.merge(root, [ascent_root] + stage_nodes)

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

# ---------------------------------------------------------------- the awakening

# The throne platform is not open sky here: it is the floor of a sealed hall (50 m, roofed, 14 m
# high) so the player wakes with no view of the Depths or the head that sits in them. Four doors, each
# onto a threshold slab that meets the chain or tunnel beyond. Inside: four pillars, wrecked
# machinery, a stair up to a gallery on the west wall with a cache on it, and a low hidden alcove
# behind a gap in the south wall (a crawl, ledge-high).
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
	# Pillars, broken machinery and a fallen beam to break the room up and block straight lines.
	for corner in [Vector2(-10, -10), Vector2(10, -10), Vector2(-10, 10), Vector2(10, 10)]:
		_block(node, at(corner.x, high * 0.5, corner.y), Vector3(2.6, high, 2.6), wall_material)
		world.decoration(node, at(corner.x, 0.9, corner.y), world.box_mesh(Vector3(3.6, 1.8, 3.6)), rock_material)
	_block(node, at(-12, 0.9, 8), Vector3(4, 1.8, 2.5), rock_material)   # nothing solid within 12 m of the middle: that is where you wake
	_block(node, at(12, 1.1, -6), Vector3(2.2, 2.2, 3), rock_material)
	_block(node, at(14, 0.5, 6), Vector3(6, 1.0, 1.2), bone_material)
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
		lamp.light_color = Color(0.9, 0.62, 0.38)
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
	_block(node, at(8, 4.5, -68.5), Vector3(2, 9, 89), wall_material)
	_block(node, at(-8, 4.5, -87.5), Vector3(2, 9, 51), wall_material)
	_block(node, at(-8, 4.5, -37), Vector3(2, 9, 26), wall_material)
	_block(node, at(0, 9.5, -68.5), Vector3(18, 1, 89))
	_slab(node, "tunnel nook", at(-22, 0, -56), Vector2(16, 16))
	_block(node, at(-30.5, 4.5, -56), Vector3(1, 9, 16), wall_material)
	_block(node, at(-22, 4.5, -48.5), Vector3(16, 9, 1), wall_material)
	_block(node, at(-22, 4.5, -63.5), Vector3(16, 9, 1), wall_material)
	_loot(at(-24, 0, -56), "health")
	_loot(at(-20, 0, -56), "ammo")
	routes["north"] = [at(0, 0, -28), at(0, 0, -60), at(0, 0, -100), at(0, 0, -125)]
	_encounter("tunnel", at(0, 0, -62), 40.0, [["hound", Vector3(-3, 1.5, -20)], ["hell_crawler", Vector3(3, 1.5, -26)]])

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
	_encounter("ossuary", at(0, 0, -135), 45.0, [["flayed", Vector3(-12, 3, -13)], ["mourner", Vector3(12, 3, -15)], ["spitter", Vector3(0, 5, -5)]])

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
	# The first thing that finds you: two things in the dark near the start.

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

func _pad(top: Vector3, rise: float) -> void:
	var v := sqrt(2.0 * 30.0 * (rise + 42.0))
	pads.append({"pos": top + Vector3(0, 0.1, 0), "impulse": v, "radius": 2.6, "authored": true, "quiet": true})
	var node := Node3D.new()
	root.add_child(node)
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
	_pad(from, PAD_RISE)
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
		_slab(node, "stage %d" % i if i < STAGES else "platform 0 dais", top, size, 3.0)
		_dress(node, top, i)
		if i < STAGES:
			_pad(top + Vector3(cos(_jitter(i, 3) * PI), 0, sin(_jitter(i, 3) * PI)) * 10.0, PAD_RISE)   # off the middle, where you land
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

# Medium-scale structure round a landing, by region: towers at the corners, a ring with lit slits,
# chains hanging into the dark. None of it is on the flight line, and the towers are solid.
func _dress(node: Node3D, top: Vector3, i: int) -> void:
	var region := region_of(i)
	var stone := rock_material
	var trim := edge_material
	if region == "THE BLOOD CITADEL":
		stone = world.matte(Color(0.07, 0.05, 0.055))
		trim = world.glow(Color(0.8, 0.05, 0.03))
	elif region == "THE BONE HEIGHTS":
		stone = bone_material
		trim = world.glow(Color(0.75, 0.62, 0.3))
	else:
		stone = world.matte(Color(0.09, 0.085, 0.09))
		trim = world.glow(Color(1.0, 0.4, 0.05))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var h := 10.0 + 6.0 * absf(_jitter(i, 10 + int(corner.x * 2 + corner.y)))
		var at := top + Vector3(corner.x * 19.5, h * 0.5 - 12.0, corner.y * 19.5)   # beyond the edge, never on the deck
		var size := Vector3(3, h, 3)
		depths._solid(node, at, size)
		world.decoration(node, at, world.box_mesh(size), stone)
		world.decoration(node, at + Vector3(0, h * 0.5, 0), world.box_mesh(Vector3(3.8, 0.5, 3.8)), trim)
	# Chains: thin dark lines hanging below the platform, with a lit link now and then.
	for k in 4:
		var x := (k - 1.5) * 8.0
		world.decoration(node, top + Vector3(x, -22, 16.5), world.box_mesh(Vector3(0.35, 40, 0.35)), world.matte(Color(0.05, 0.05, 0.05)))
		world.decoration(node, top + Vector3(x, -6, 16.5), world.box_mesh(Vector3(0.6, 0.6, 0.6)), trim)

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
	# A fortress wall: long slabs with a lit slit, one in the south and one in the west of the climb.
	for k in 6:
		var y := -2900.0 + k * 520.0
		for side in [-1.0, 1.0]:
			var at := Vector3(axis.x + side * 210.0, y, axis.z + 40.0 * _jitter(k, 21))
			world.decoration(node, at, world.box_mesh(Vector3(14, 260, 150)), dark)
			world.decoration(node, at - Vector3(side * 7.3, 0, 0), world.box_mesh(Vector3(0.6, 200, 3)), ember)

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
		lamp.light_color = Color(1.0, 0.62, 0.32)
		lamp.light_energy = 1.4
		lamp.omni_range = 16.0
		lamp.shadow_enabled = false
		root.add_child(lamp)
		lights.append(lamp)
