extends RefCounted
# The deliberate cult world that the waking pit opens into. Unlike the old run of corridors this is a
# set of authored places: a crossing, a trial dais, a nave, a ceiling choir and a court, each with its
# own silhouette and its own way onward. Nothing is scattered at random and nothing here is decoration
# pretending to be a route.
#
# Two exit sets are built over the same crossing. The quiet one leads to the elite island; the broken
# one leads straight to the guardian. Shooting the percussion monkey before its fifth clap leaves the
# quiet set standing. Letting it finish swaps the visible and solid set, the routes, the encounters and
# the navigation graph together: no invisible wall, no collision switched off under the player.
#
# The last three approaches to platform zero are owned here too: the last throw, a broad processional
# bridge and a narrow shelf walk. They are revealed by the campaign as the climb reaches them.

const Sculpt = preload("res://sky/sculpt.gd")
const Eyes = preload("res://sky/eyes.gd")
const Gore = preload("res://sky/hell_gore.gd")
const Tricks = preload("res://sky/hell_tricks.gd")

const STONE := Color(0.09, 0.095, 0.13)
const VEIL := Color(0.13, 0.11, 0.17)
const IRON := Color(0.035, 0.04, 0.05)

var level
var root: Node3D
var static_root: Node3D
var watch_root: Node3D
var dynamic_root: Node3D
var stable_root: Node3D
var fractured_root: Node3D

var layout := 0
var trial_center := Vector3.ZERO
var trial_radius := 12.0
var trial_won := false
var hooded: Array = []

var stable_nodes: Array = []
var fractured_nodes: Array = []
var stable_route: Array = []
var fractured_route: Array = []

var zero_approaches: Array = []
var zero_roots: Array = []


func _at(x: float, y: float, z: float) -> Vector3:
	return level.at(x, y, z)


func build(owner_level) -> void:
	level = owner_level
	root = Node3D.new()
	root.name = "CultWorld"
	level.root.add_child(root)
	static_root = Node3D.new()
	static_root.name = "Stonework"
	root.add_child(static_root)
	# Eyes and vigil figures keep their own materials and must never be swallowed by the batcher.
	watch_root = Node3D.new()
	watch_root.name = "Watching"
	root.add_child(watch_root)
	dynamic_root = Node3D.new()
	dynamic_root.name = "ChangingWays"
	root.add_child(dynamic_root)
	stable_root = Node3D.new()
	stable_root.name = "TheQuietWay"
	dynamic_root.add_child(stable_root)
	fractured_root = Node3D.new()
	fractured_root.name = "TheBrokenWay"
	dynamic_root.add_child(fractured_root)
	fractured_root.visible = false
	_build_crossing()
	_build_trial()
	_build_nave()
	_build_choir()
	_build_court()
	_build_exits()


func build_zero() -> void:
	_build_zero_approaches()


# ---------------------------------------------------------------- pieces

func _plank(parent: Node3D, label: String, top: Vector3, size: Vector2) -> Node3D:
	return level._slab(parent, label, top, size, 2.0, level.climb_stone)


func _planks(parent: Node3D, label: String, from: Vector3, to: Vector3, size: float, nodes: Array) -> Array:
	var before: int = parent.get_child_count()
	var tops: Array = level._chain(parent, label, from, to, size)
	for i in range(before, parent.get_child_count()):
		var child: Node3D = parent.get_child(i) as Node3D
		if child:
			child.set_meta("cult_node", "%s %d" % [label, i])
			nodes.append(child)
	return tops


func _segmented(parent: Node3D, label: String, points: Array, size: float, nodes: Array) -> Array:
	var route: Array = [points[0]]
	for i in range(points.size() - 1):
		var part: Array = _planks(parent, "%s %d" % [label, i], points[i], points[i + 1], size, nodes)
		if i > 0 and not part.is_empty():
			part = part.slice(1)
		route.append_array(part)
	route.append(points[-1])
	return route


func _block(parent: Node3D, middle: Vector3, size: Vector3, material: Material = null) -> void:
	level._block(parent, middle, size, material if material else level.wall_material)


func _arch(parent: Node3D, centre: Vector3, side: Vector3, high: float, seed: int) -> void:
	var sc := Sculpt.new(seed)
	var across: Vector3 = side.normalized()
	for k in range(-2, 3):
		var foot: Vector3 = centre + across * (k * 3.1)
		var crown: Vector3 = foot + Vector3.UP * (high - absf(k) * 0.65)
		sc.tube([[foot - Vector3.UP * 2.0, 0.36, 0.36], [foot, 0.42, 0.42],
				[foot + Vector3.UP * high * 0.45 + across * 0.25, 0.34, 0.34],
				[crown, 0.24, 0.24]], STONE, 7, 0.2)
	var lintel: Array = []
	for k in range(-4, 5):
		lintel.append([centre + across * (k * 3.1) + Vector3.UP * (high - absf(k) * 0.65), 0.22, 0.22])
	sc.tube(lintel, STONE, 7, 0.15)
	parent.add_child(Gore.node_for(sc, "Ribbed arch"))


func _eye(parent: Node3D, at: Vector3, size: float, colour: Color, turn: float = 0.0) -> void:
	var one = Eyes.eye(size, colour, 1.0)
	one.position = at
	one.rotation.y = turn
	parent.add_child(one)
	level.eyes.append({"node": one, "open": 1.0})


func _lamp(parent: Node3D, at: Vector3, colour: Color, energy := 2.0, range_m := 22.0) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = colour
	lamp.light_energy = energy
	lamp.omni_range = range_m
	lamp.shadow_enabled = false
	lamp.set_meta("energy", energy)
	lamp.set_meta("steady", true)
	parent.add_child(lamp)
	level.lights.append(lamp)
	level.world.decoration(parent, at, level.world.box_mesh(Vector3(0.18, 0.42, 0.18)), level.world.glow(colour * 0.6))


func _hooded(parent: Node3D, at: Vector3, seed: float, scale_to := 1.25) -> Node3D:
	var shape := Tricks._hooded(seed)
	parent.add_child(shape)
	shape.global_position = at
	shape.scale = Vector3.ONE * scale_to
	return shape


func _show_nodes(nodes: Array, on: bool) -> void:
	for node in nodes:
		if not is_instance_valid(node):
			continue
		node.visible = on
		level.depths._set_collisions_enabled(node, on)


# ---------------------------------------------------------------- the five places

# A breach in the tunnel's east wall, where the passage begins to lie about how far east it goes.
func _build_crossing() -> void:
	var points := [_at(8, 0, -82), _at(16, 0.8, -82), _at(24, 1.6, -79),
			_at(32, 2.4, -75), _at(40, 3.2, -72), _at(50, 4.0, -70)]
	for i in points.size():
		_plank(static_root, "cult crossing %d" % i, points[i], Vector2(9, 9))
	for i in [1, 3, 5]:
		var side := Vector3.RIGHT.rotated(Vector3.UP, i * 1.9)
		_arch(static_root, points[i] + Vector3.UP * 4.0, side, 5.2, 700 + i)
	_eye(watch_root, points[2] + Vector3(5, 5.4, -4), 2.4, Color(0.55, 0.28, 1.0), -PI * 0.5)
	_lamp(static_root, points[3] + Vector3(0, 4.2, 0), Color(0.62, 0.85, 0.74), 1.8, 18)
	level.routes["cult_trial"] = points.duplicate()


# The trial dais. The hooded figures are not jump-scares: they stand round the count, watch the toy,
# and can be shot to put the count back. The toy itself is the thing that has to die before clap five.
func _build_trial() -> void:
	trial_center = _at(50, 4, -70)
	_plank(static_root, "the counting floor", trial_center, Vector2(22, 22))
	var circle = Eyes.sigil(8.5, Color(0.4, 0.85, 0.72), 0.7)
	circle.position = trial_center + Vector3.UP * 0.1
	static_root.add_child(circle)
	_arch(static_root, trial_center + Vector3.UP * 3.5, Vector3.FORWARD, 7.5, 742)
	_arch(static_root, trial_center + Vector3.UP * 3.5, Vector3.RIGHT, 7.5, 743)
	_lamp(static_root, trial_center + Vector3.UP * 6.0, Color(0.72, 0.52, 0.95), 2.2, 26)
	for i in 6:
		var a := i * TAU / 6.0
		var at: Vector3 = trial_center + Vector3(cos(a) * 8.5, 0, sin(a) * 8.5)
		hooded.append(_hooded(watch_root, at, 1700 + i, 1.35))
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		_eye(watch_root, trial_center + Vector3(cos(a) * 11.0, 5.0, sin(a) * 11.0), 1.6,
				Color(0.55, 0.95, 0.8) if i % 2 else Color(0.55, 0.28, 1.0), -a)


# A raised room of shelves and watching faces. Its route is not a corridor: it turns, climbs and comes
# out above where it went in.
func _build_nave() -> void:
	var points := [trial_center, _at(62, 5.4, -78), _at(70, 6.8, -86), _at(80, 8.2, -88)]
	for i in range(1, points.size()):
		_plank(static_root, "nave step %d" % i, points[i], Vector2(6.5, 6.5))
	_plank(static_root, "the nave of eyes", points[-1], Vector2(22, 20))
	for side in [-1.0, 1.0]:
		_block(static_root, points[-1] + Vector3(side * 11.5, 5, 0), Vector3(1, 10, 20))
	for x in [-8.0, 0.0, 8.0]:
		_block(static_root, points[-1] + Vector3(x, 9.5, -10), Vector3(2, 19, 2), level.bone_material)
	_arch(static_root, points[-1] + Vector3.UP * 7.0, Vector3.FORWARD, 8.0, 810)
	for i in 5:
		var a := i * TAU / 5.0
		_eye(watch_root, points[-1] + Vector3(cos(a) * 9.0, 6.0, sin(a) * 9.0), 2.0,
				Color(0.4, 0.9, 0.78) if i % 2 else Color(0.5, 0.3, 0.95), -a)
	_lamp(static_root, points[-1] + Vector3.UP * 6, Color(0.45, 0.82, 0.7), 1.9, 24)
	level._loot(points[-1] + Vector3(0, 0, 5), "health")
	level.routes["cult_nave"] = points.duplicate()


# Floating stalls above the nave: to reach the court you go up through a ceiling that is only a route
# once you have found its steps.
func _build_choir() -> void:
	var points := [points_nave_end(), _at(86, 9.6, -78), _at(92, 11.2, -70),
			_at(98, 12.8, -62), _at(104, 14.4, -56)]
	for i in range(1, points.size()):
		_plank(static_root, "choir stall %d" % i, points[i], Vector2(5.5, 5.5))
	_arch(static_root, points[3] + Vector3.UP * 5.0, Vector3.FORWARD, 6.0, 833)
	_arch(static_root, points[4] + Vector3.UP * 5.0, Vector3.RIGHT, 6.0, 834)
	for i in 4:
		var p: Vector3 = points[1 + i]
		_eye(watch_root, p + Vector3(3.2, 4.4, 0), 1.3, Color(0.62, 0.45, 0.95), -PI * 0.5)
	_lamp(static_root, points[4] + Vector3.UP * 5, Color(0.58, 0.46, 0.9), 1.6, 20)
	level.routes["cult_choir"] = points.duplicate()


func points_nave_end() -> Vector3:
	return _at(80, 8.2, -88)


# A small insect court, deliberately finite: four piers, one eye, one way in from the choir and one way
# out through either changing exit. No endless scenery.
func _build_court() -> void:
	var centre := _at(116, 6, -106)
	_plank(static_root, "the court of watched eyes", centre, Vector2(30, 30))
	for corner in [Vector2(-12, -12), Vector2(12, -12), Vector2(-12, 12), Vector2(12, 12)]:
		_block(static_root, centre + Vector3(corner.x, 6, corner.y), Vector3(2, 12, 2), level.bone_material)
	_arch(static_root, centre + Vector3.UP * 4.0, Vector3.RIGHT, 9.0, 861)
	_eye(watch_root, centre + Vector3.UP * 11, 5.0, Color(0.55, 0.95, 0.8), PI)
	_lamp(static_root, centre + Vector3.UP * 7, Color(0.5, 0.75, 0.82), 2.0, 28)
	for i in 4:
		var a := i * TAU / 4.0 + 0.7
		hooded.append(_hooded(watch_root, centre + Vector3(cos(a) * 11, 0, sin(a) * 11), 1800 + i, 1.15))
	level._loot(centre + Vector3(0, 0, 7), "energy")
	level._encounter("cult_court", centre, 24.0, [
			["skitter", Vector3(-6, 1, -4)], ["skitter", Vector3(6, 1, 3)],
			["mantis", Vector3(0, 2, 8)], ["harvestman", Vector3(-8, 6, -7)],
			["deathmoth", Vector3(8, 5, -6)]])
	level.routes["cult_court"] = [points_choir_end(), _at(110, 7, -98), centre]
	level.routes["cult_court_return"] = [centre, _at(104, 14.4, -56), points_choir_end()]


func points_choir_end() -> Vector3:
	return _at(104, 14.4, -56)


# The two exit sets. Both are real slabs with real collision; the one not in use is hidden and has its
# shapes disabled. The route names are updated with the set so navigation follows what can be stood on.
func _build_exits() -> void:
	var island := _at(150, 9, 0)
	var quiet := _planks(stable_root, "quiet processional", trial_center, island, 9.0, stable_nodes)
	stable_route = [trial_center] + quiet
	var broken_points := [trial_center, _at(70, 5, -38), _at(60, 4, 8),
			_at(40, 3, 62), _at(18, 1, 106), _at(0, 0, 126)]
	fractured_route = _segmented(fractured_root, "broken processional", broken_points, 9.0, fractured_nodes)
	_show_nodes(stable_nodes, true)
	_show_nodes(fractured_nodes, false)
	level.routes["cult_exit"] = stable_route.duplicate()
	level.routes["cult_exit_broken"] = fractured_route.duplicate()
	var mid: Vector3 = stable_route[mini(3, stable_route.size() - 1)]
	level._encounter("cult_exit", mid, 30.0, [
			["harvestman", Vector3(0, 5, -3)], ["skitter", Vector3(-4, 1, 4)],
			["skitter", Vector3(4, 1, 4)]])
	_eye(fractured_root, _at(60, 12, 8), 4.0, Color(0.55, 0.28, 1.0), PI)
	_lamp(fractured_root, _at(40, 8, 62), Color(0.55, 0.4, 0.9), 1.7, 24)


# Failure is a state change, not a camera trick. Geometry, solid shapes, routes, encounters and the
# campaign's own layout flag all move together, and they move back on a fresh build.
func reorganise(campaign) -> void:
	if layout == 1:
		return
	layout = 1
	_show_nodes(stable_nodes, false)
	_show_nodes(fractured_nodes, true)
	level.routes["cult_exit"] = fractured_route.duplicate()
	level.routes["cult_exit_quiet"] = stable_route.duplicate()
	var e = campaign.encounter("cult_exit")
	if not e.is_empty():
		e.center = _at(40, 3, 62)
		e.radius = 34.0
		for def in e.defs:
			def.dead = false
			def.entry = null
	var broken := {"id": "cult_reorganisation", "center": _at(60, 4, 8), "radius": 26.0,
			"defs": [["skitter", Vector3(-3, 1, 3)], ["skitter", Vector3(3, 1, -2)],
					["harvestman", Vector3(0, 6, 5)]]}
	level.encounters.append(broken)
	var made: Array = []
	for def in broken.defs:
		made.append({"kind": def[0], "offset": def[1], "wall": false, "entry": null, "dead": false})
	campaign.encounters.append({"id": broken.id, "center": broken.center, "radius": broken.radius,
			"defs": made, "boss": false, "elite": false, "done": false})
	level.world.weather.set_profile(level.world.Weather.Profile.HELL_REVEAL)
	level.world.game._narrate("THE WAY REMEMBERS ANOTHER WAY", 3.5, 3)


func trial_success() -> void:
	trial_won = true
	level.world.game._narrate("IT STOPPED BEFORE THE FIFTH", 2.6, 3)


# ---------------------------------------------------------------- platform zero

func _build_zero_approaches() -> void:
	var final: Vector3 = level.stages[level.STAGES - 1].top
	var s17: Vector3 = level.stages[16].top
	var s18: Vector3 = level.stages[17].top
	# The throw you already know: stage twenty's pad, one wide dais, platform zero.
	zero_approaches.append({"id": "last_throw", "name": "THE LAST THROW", "difficulty": 1,
			"required_stage": level.STAGES, "from": final, "to": level.depths.zero,
			"route": [final, level.depths.zero], "nodes": [], "revealed": true})
	var bridge := Node3D.new()
	bridge.name = "Zero approach bridge"
	dynamic_root.add_child(bridge)
	zero_roots.append(bridge)
	var bridge_nodes: Array = []
	var bridge_route := _segmented(bridge, "zero bridge", [s18, s18 + Vector3(34, 1, -8),
			final + Vector3(34, 0, -8), final], 8.0, bridge_nodes)
	_show_nodes(bridge_nodes, false)
	zero_approaches.append({"id": "processional", "name": "THE PROCESSIONAL", "difficulty": 2,
			"required_stage": 18, "from": s18, "to": final,
			"route": bridge_route, "nodes": bridge_nodes, "revealed": false})
	var shelves := Node3D.new()
	shelves.name = "Zero approach shelves"
	dynamic_root.add_child(shelves)
	zero_roots.append(shelves)
	var shelf_nodes: Array = []
	var shelf_route := _segmented(shelves, "zero shelf", [s17, s17 + Vector3(-30, 0, -12),
			level.depths.zero + Vector3(-38, 0, -18), level.depths.zero + Vector3(-16, 0, -8),
			level.depths.zero], 4.6, shelf_nodes)
	_show_nodes(shelf_nodes, false)
	zero_approaches.append({"id": "narrow_shelves", "name": "THE NARROW SHELVES", "difficulty": 3,
			"required_stage": 17, "from": s17, "to": level.depths.zero,
			"route": shelf_route, "nodes": shelf_nodes, "revealed": false})
	level.zero_approaches = zero_approaches


func reveal_zero(stage_index: int) -> void:
	for approach in zero_approaches:
		if int(approach.required_stage) > stage_index or bool(approach.revealed):
			continue
		approach.revealed = true
		_show_nodes(approach.nodes, true)


func on_zero(player: Node3D) -> bool:
	if not player or not player.is_on_floor():
		return false
	var p: Vector3 = player.global_position
	var z: Vector3 = level.depths.zero
	return absf(p.y - z.y) < 2.0 and Vector2(p.x - z.x, p.z - z.z).length() < 22.0


func dynamic_nodes() -> Array:
	var out: Array = [dynamic_root]
	out.append_array(zero_roots)
	return out
