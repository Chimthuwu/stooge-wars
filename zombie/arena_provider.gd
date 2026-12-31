extends RefCounted
# The Zombie Apocalypse on any arena with a walking graph: where the dead come in from, who lives there
# to be caught, and the dressing. Vice District has its own provider (vice_zombie_provider.gd) on top
# of the same dressing; every other supported map (zombie/profiles.gd) uses this one as it is.

const Profiles := preload("res://zombie/profiles.gd")
const Dressing := preload("res://zombie/dressing.gd")

var catalog_index := -1
var profile := {}
var data: Dictionary
var game = null
var dressing

func _init(index := -1) -> void:
	catalog_index = index
	profile = Profiles.of(index)

func bind(g) -> void:
	game = g
	data = g.arena_info

# Every point of the walking graph, labelled by what kind of place it is, so a wave can come out of
# the dark interiors, up from below or down from the roofs as well as along the streets.
func horde_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var nodes: Dictionary = data.get("nav_nodes", {})
	var edges: Array = data.get("nav_edges", [])
	var next := {}
	for e in edges:
		if nodes.has(e[0]) and nodes.has(e[1]):
			next[e[0]] = e[1]
			if not next.has(e[1]): next[e[1]] = e[0]
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var low := INF
	for id in nodes: low = minf(low, (nodes[id] as Vector3).y)
	for id in nodes:
		var p: Vector3 = nodes[id]
		var zone := "street"
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.UP * 12.0, 1))
		if p.y < -1.0: zone = "underground"
		elif not up.is_empty(): zone = "interior"
		elif p.y > low + 6.0: zone = "rooftop"
		var route: Vector3 = nodes[next[id]] if next.has(id) else p
		out.append({"node": id, "position": p, "route": route, "weight": 1, "sector": posmod(roundi(atan2(p.z, p.x) * 2 / PI), 4), "zone": zone})
	return out

# The people of the map, if it has any: anyone not riding a train.
func conversion_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if game == null or not is_instance_valid(game.arena_root): return out
	for crowd in game.get_tree().get_nodes_in_group("civilians"):
		if not game.arena_root.is_ancestor_of(crowd): continue
		for person in crowd.people:
			if person.role != "commute":
				out.append({"person": person, "position": person.home})
	return out

func navigation_data() -> Dictionary:
	return {"nodes": data.get("nav_nodes", {}), "edges": data.get("nav_edges", [])}

# How far out a wave comes in, from the size of the map.
func tuning() -> Dictionary:
	var nodes: Dictionary = data.get("nav_nodes", {})
	var box := AABB()
	var first := true
	for id in nodes:
		var p: Vector3 = nodes[id]
		if first:
			box = AABB(p, Vector3.ZERO)
			first = false
		else:
			box = box.expand(p)
	var span := maxf(box.size.x, box.size.z)
	var out := profile.duplicate(true)
	out.near = clampf(span * 0.15, 12.0, 20.0)
	out.far = clampf(span * 0.32, 26.0, 46.0)
	out.interval = 40.0
	out.initial = 0
	out.speed = 1.0
	return out

func audio_events() -> Array[Dictionary]:
	return [{"cue": "damage", "radius": 25}, {"cue": "impact", "radius": 45}]

func dress(root: Node3D, _life) -> void:
	dressing = Dressing.new()
	root.add_child(dressing)
	var sound = root.get_node_or_null("Soundscape")
	dressing.build(game, profile, sound)

func cleanup() -> void:
	if dressing and is_instance_valid(dressing):
		dressing.cleanup()
	dressing = null
