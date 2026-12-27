extends SceneTree
# Builds every Arena Match map and checks the things a layout can actually be wrong about:
#   godot --headless --path . --script res://tools/arena_check.gd
#
# For each map: spawns stand on floor with headroom and are far apart, pickups and weapon spots
# are on surfaces, jump-pad targets land on something, ramp landings are supported, every nav node
# stands on floor, the nav graph is connected from the player spawn, and the lethal line is below
# every walkable node.
#
# Then the two map-specific contracts: Helix Station's pit is a room you survive and can walk out
# of, and Bridgeworks' overhead trusses are real grapple targets on the grapple-only layer while
# the decoration around them is still not hookable.
#
# Pickups are measured as the game really puts them down (after swaps, fills and dropped ammo boxes), not
# as the builder lists them: kinds, overlaps, things stuck in walls, and how far a fighter goes from each
# spawn to the first gun. That distance is along the navigation graph plus the straight bit at each end,
# an approximation: nobody walks it here. A pickup with no graph node beside it is reported as "off the
# graph" (a jump, a grapple or a ride), which is not a failure and not proof it can be reached.
#   ONLY=0,3   just those maps        REPORT=<file.json>   everything measured, for the audit
#
# This is geometry and physics, not a claim about how a map plays: `tools/arena_play.gd` is the
# bot playtest, and neither of them replaces watching a match.

const Navigation := preload("res://arena_navigation.gd")

const MAPS := MapCatalog.ARENA_COUNT

var game: Node
var frame := 0
var index := MapCatalog.ORBITAL_SIEGE if "vault" in OS.get_cmdline_user_args() else 0
var wait := 0
var phase := "build"
var passed := 0
var failed := 0
var only: Array = Array(OS.get_environment("ONLY").split(",", false)).map(func(s): return int(s))
var report := {}

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s%s" % ["PASS" if ok else "FAIL", name, (" (" + detail + ")") if not detail.is_empty() else ""])

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.arena_choice = MapCatalog.BRIDGEWORKS

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if game.game_state != "title":
		# A menu launch would fight the build, so stay on the title screen for the whole run.
		game.game_state = "title"
	frame += 1
	if wait > 0:
		wait -= 1
		return false
	if phase == "build":
		if index >= MAPS:
			_finish()
			return true
		if not only.is_empty() and not only.has(index):
			index += 1
			return false
		if not MapCatalog.is_arena(index):
			_check("reserved map %d is not offered" % index, not MapCatalog.arenas().has(index))
			index += 1
			return false
		game.arena_choice = index
		game.mp.bot_count = 0
		game._build_arena()
		wait = 10
		phase = "check"
		return false
	_check_map(index)
	index += 1
	phase = "build"
	return false

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	if OS.get_environment("REPORT") != "":
		FileAccess.open(OS.get_environment("REPORT"), FileAccess.WRITE).store_string(JSON.stringify(report))
	print("RESULT arena_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _world() -> PhysicsDirectSpaceState3D:
	return game.get_world_3d().direct_space_state

func _ray(from: Vector3, to: Vector3, mask: int = 1) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = mask
	return _world().intersect_ray(query)

# Something solid within `drop` metres under a point.
func _floor_below(at: Vector3, drop: float = 3.0, mask: int = 1) -> float:
	# From just above, so a point resting on a surface does not start inside the shape.
	var hit := _ray(at + Vector3.UP * 0.4, at - Vector3.UP * drop, mask)
	if hit.is_empty():
		return INF
	return at.y - float(hit.position.y)

func _check_map(map_index: int) -> void:
	var name: String = MapCatalog.name_of(map_index)
	var info: Dictionary = game.arena_info
	_check("%s builds and returns arena info" % name, not info.is_empty() and info.has("player_spawn"))
	if info.is_empty():
		return
	var spawns: Array = info.get("spawn_points", [])
	_check("%s has at least six spawn points" % name, spawns.size() >= 6, "has %d" % spawns.size())

	var spawn_fail := ""
	var closest := INF
	for i in spawns.size():
		var at: Vector3 = spawns[i]
		var drop := _floor_below(at, 3.0)
		if drop == INF or drop > 2.0:
			spawn_fail = "spawn %d has nothing under it" % i
			break
		var head := _ray(at + Vector3.UP * 0.6, at + Vector3.UP * 3.0)
		if not head.is_empty():
			spawn_fail = "spawn %d has no headroom" % i
			break
		for j in range(i + 1, spawns.size()):
			closest = minf(closest, at.distance_to(spawns[j]))
	_check("%s spawns stand on floor with headroom" % name, spawn_fail.is_empty(), spawn_fail)
	_check("%s spawn points are not on top of each other" % name, closest == INF or closest >= 8.0, "closest %.1f m" % closest)

	var pickup_fail := ""
	for pickup in info.get("pickups", []):
		var at: Vector3 = pickup.pos
		if _floor_below(at, 5.0) == INF:
			pickup_fail = "pickup %s at %s has no surface" % [pickup.kind, at]
			break
	_check("%s pickups sit over a surface" % name, pickup_fail.is_empty(), pickup_fail)

	var spot_fail := ""
	for spot in info.get("weapon_spots", []):
		if _floor_below(spot, 6.0) == INF:
			spot_fail = "weapon spot at %s has no surface" % str(spot)
			break
	_check("%s weapon spots sit over a surface" % name, spot_fail.is_empty(), spot_fail)

	var pad_fail := ""
	for pad in info.get("jump_pads", []):
		var target: Vector3 = pad.get("target_deck", pad.pos)
		if _floor_below(target, 4.0) == INF:
			pad_fail = "pad at %s lands over nothing at %s" % [str(pad.pos), str(target)]
			break
	_check("%s jump-pad targets land on something" % name, pad_fail.is_empty(), pad_fail)

	var ramp_fail := ""
	for ramp in info.get("ramps", []):
		if _floor_below(ramp.landing, 4.0) == INF:
			ramp_fail = "ramp landing at %s is unsupported" % str(ramp.landing)
			break
	_check("%s ramp landings are supported" % name, ramp_fail.is_empty(), ramp_fail)

	var nodes: Dictionary = info.get("nav_nodes", {})
	var edges: Array = info.get("nav_edges", [])
	var node_fail := ""
	var lowest := INF
	for id in nodes:
		var at: Vector3 = nodes[id]
		lowest = minf(lowest, at.y)
		if _floor_below(at, 2.0) == INF:
			node_fail = "node %s at %s stands on nothing" % [id, str(at)]
			break
	_check("%s every navigation node stands on a surface" % name, node_fail.is_empty(), node_fail)
	_check("%s publishes a navigation graph" % name, nodes.size() >= 8 and edges.size() >= 8,
		"%d nodes, %d edges" % [nodes.size(), edges.size()])

	if not nodes.is_empty() and not edges.is_empty():
		var start := Navigation.nearest_node(nodes, spawns[0] if not spawns.is_empty() else Vector3.ZERO)
		var seen := Navigation.reachable(nodes, edges, start)
		# Every spawn and every platform has to be reachable from the first spawn, or a bot is
		# born somewhere it can never leave.
		var unreachable: Array = []
		for id in nodes:
			if not seen.has(id):
				unreachable.append(id)
		_check("%s the navigation graph is connected" % name, unreachable.is_empty(), str(unreachable.slice(0, 4)))

	var void_y: float = float(info.get("void_y", game.void_y))
	_check("%s the lethal line is below everything you can stand on" % name, lowest == INF or void_y < lowest - 0.5,
		"void_y %.1f, lowest node %.1f" % [void_y, lowest])
	_check("%s uses the arena's own lethal line" % name, is_equal_approx(void_y, game.void_y))

	_check_pickups(map_index, name)
	if map_index == MapCatalog.HELIX:
		_check_helix_pit()
	if map_index == MapCatalog.BRIDGEWORKS:
		_check_bridgeworks_grapple()

const KNOWN := ["health", "flak", "fury", "leap", "portal"]
const ZONES := 3      # the ground plan in squares, ZONES a side

func _check_pickups(map_index: int, name: String) -> void:
	var info: Dictionary = game.arena_info
	var nodes: Dictionary = info.get("nav_nodes", {})
	var got: Array = game.pickups
	var kinds := {}
	var bad: Array = []
	var stuck: Array = []
	var hanging: Array = []
	var pairs: Array = []
	var off_graph: Array = []
	var guns: Array = []
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = ball
	probe.collision_mask = 1
	var rows: Array = []
	for i in got.size():
		var kind: String = got[i].kind
		var at: Vector3 = got[i].origin
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		var gun: bool = game.WEAPON_KINDS.has(kind)
		if not gun and not kind in KNOWN:
			bad.append(kind)
		probe.transform.origin = at + Vector3.UP * 0.35
		# Fixed things only: a dinosaur or a parked car standing there moves on.
		if _world().intersect_shape(probe, 8).any(func(hit): return not hit.collider is CharacterBody3D):
			stuck.append("%s %s" % [kind, at])
		if _floor_below(at, 3.0) == INF:
			hanging.append("%s %s" % [kind, at])
		for j in range(i + 1, got.size()):
			# The imported level lays its small health out in rows, as the original does.
			var row: bool = map_index == MapCatalog.DECK16 and kind == "health" and got[j].kind == "health"
			if at.distance_to(got[j].origin) < 1.2 and not row:
				pairs.append("%s/%s %s" % [kind, got[j].kind, at])
		var near := INF
		for id in nodes:
			var d: Vector3 = nodes[id] - at
			if absf(d.y) < 2.5:
				near = minf(near, Vector2(d.x, d.z).length())
		if near > 12.0:
			off_graph.append("%s %s" % [kind, at])
		if gun:
			guns.append(at)
		rows.append([kind, at.x, at.y, at.z])
	_check("%s every pickup is of a known kind" % name, bad.is_empty(), str(bad))
	_check("%s no pickup is stuck in something solid" % name, stuck.is_empty(), str(stuck.slice(0, 5)))
	_check("%s every spawned pickup has a floor" % name, hanging.is_empty(), str(hanging.slice(0, 5)))
	_check("%s no two pickups share a spot" % name, pairs.is_empty(), str(pairs.slice(0, 5)))
	_check("%s has guns and health to find" % name, guns.size() >= 6 and int(kinds.get("health", 0)) >= 2, str(kinds))
	var walks: Array = []
	for at: Vector3 in info.get("spawn_points", []):
		walks.append(_nearest_gun(at, guns, nodes, info.get("nav_edges", [])))
	# Which squares of the plan that people walk in have a gun and a health pack.
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for id in nodes:
		low = low.min(Vector2(nodes[id].x, nodes[id].z))
		high = high.max(Vector2(nodes[id].x, nodes[id].z))
	var square := func(p: Vector3) -> int:
		var u := (Vector2(p.x, p.z) - low) / (high - low).max(Vector2.ONE) * ZONES
		return clampi(int(u.x), 0, ZONES - 1) + ZONES * clampi(int(u.y), 0, ZONES - 1)
	var zones: Array = []
	for i in ZONES * ZONES:
		zones.append([0, 0, 0])
	for id in nodes:
		zones[square.call(nodes[id])][0] += 1
	for row in rows:
		if game.WEAPON_KINDS.has(row[0]):
			zones[square.call(Vector3(row[1], row[2], row[3]))][1] += 1
		elif row[0] == "health":
			zones[square.call(Vector3(row[1], row[2], row[3]))][2] += 1
	var bare := zones.filter(func(z): return z[0] >= maxi(2, nodes.size() / 40) and z[1] == 0).size()
	_check("%s a gun in every part people walk in" % name, bare == 0, "%d of %d squares without" % [bare, ZONES * ZONES])
	print("PICKUPS %s: %d guns of %d kinds, %s; spawn to gun (approx.) %s m; off the graph %d; squares [nodes, guns, health] %s" % [name, guns.size(),
		kinds.keys().filter(func(k): return game.WEAPON_KINDS.has(k)).size(), str(kinds), str(walks.map(func(w): return roundi(w))), off_graph.size(), str(zones)])
	report[str(map_index)] = {"name": name, "kinds": kinds, "rows": rows, "walks": walks, "off_graph": off_graph, "zones": zones, "pairs": pairs, "stuck": stuck,
		"authored": info.get("pickups", []).map(func(s): return [s.kind, s.pos.x, s.pos.y, s.pos.z, s.get("fixed", false)]),
		"nodes": nodes.values().map(func(p): return [p.x, p.y, p.z]), "spawns": info.get("spawn_points", []).map(func(p): return [p.x, p.y, p.z]),
		"bodies": game.arena_root.find_children("*", "CollisionShape3D", true, false).size(), "meshes": game.arena_root.find_children("*", "MeshInstance3D", true, false).size()}

# Along the graph to the node beside a gun, plus the straight bits at either end. All guns at once.
func _nearest_gun(from: Vector3, guns: Array, nodes: Dictionary, edges: Array) -> float:
	var best := INF
	for g: Vector3 in guns:
		if absf(g.y - from.y) < 1.5:
			var clear := _ray(from + Vector3.UP * 0.8, g + Vector3.UP * 0.8)
			if clear.is_empty():
				best = minf(best, from.distance_to(g))
	if nodes.is_empty():
		return best
	var start := Navigation.nearest_node(nodes, from)
	var links: Dictionary = Navigation._links(edges)
	var beside := {}
	for g: Vector3 in guns:
		var id := Navigation.nearest_node(nodes, g)
		beside[id] = minf(float(beside.get(id, INF)), g.distance_to(nodes[id]))
	var costs := {start: from.distance_to(nodes[start])}
	var open := {start: true}
	while not open.is_empty():
		var here := ""
		for id in open:
			if here == "" or costs[id] < costs[here]:
				here = id
		open.erase(here)
		if costs[here] >= best:
			break
		if beside.has(here):
			best = minf(best, costs[here] + beside[here])
		for next in links.get(here, []):
			var cost: float = costs[here] + nodes[here].distance_to(nodes[next])
			if cost < float(costs.get(next, INF)):
				costs[next] = cost
				open[next] = true
	return best

# The pit is a room: there is a floor at the bottom, you survive standing on it, and the ramp
# chain climbs out of it without a teleport.
func _check_helix_pit() -> void:
	var pit_drop := _ray(Vector3(-4.0, 2.0, 3.0), Vector3(-4.0, -20.0, 3.0))
	_check("HELIX the pit has a floor", not pit_drop.is_empty())
	if pit_drop.is_empty():
		return
	var floor_y := float(pit_drop.position.y)
	_check("HELIX the pit floor is solid ground, not decoration", floor_y < -8.0 and floor_y > -10.0, "floor at %.1f" % floor_y)
	_check("HELIX the lethal line is under the pit floor", game.void_y < floor_y - 1.0, "void_y %.1f" % game.void_y)
	# Stand the player down there and let the game run its own kill rules over them.
	game.player.global_position = Vector3(6.0, floor_y + 1.2, 6.0)
	game.player.velocity = Vector3.ZERO
	game.health = 100.0
	for i in 20:
		game._physics_process(1.0 / 60.0)
	_check("HELIX standing in the lower chamber does not kill you", game.health >= 99.0, "health %.0f" % game.health)
	# The way out is a chain of ramps from the pit floor to the main floor.
	var ramps: Array = game.arena_info.get("ramps", [])
	var pit_ramps: Array = ramps.filter(func(r): return float(r.entry.y) < 1.0)
	_check("HELIX the pit has a ramp chain out", pit_ramps.size() >= 2, "%d ramps" % pit_ramps.size())
	var top := -INF
	for ramp in pit_ramps:
		top = maxf(top, float(ramp.landing.y))
	for ramp in pit_ramps:
		if float(ramp.landing.y) > -1.0:
			top = maxf(top, float(ramp.landing.y))
	_check("HELIX the pit ramps reach the main floor", top >= -0.5, "highest ramp landing %.1f" % top)

# The three overhead trusses over the middle of Bridgeworks are hookable; the glow strips and the
# rest of the decoration are not.
func _check_bridgeworks_grapple() -> void:
	var hooks := 0
	var report := ""
	# From just under the beam, out at x = 24 where the bridge and the perches do not intervene.
	for z in [-22.0, -11.0, 0.0, 11.0, 22.0]:
		var hit := _ray(Vector3(24.0, 11.2, z), Vector3(24.0, 13.6, z), 1 | game.ArenaBuilder.GRAPPLE_LAYER)
		if hit.is_empty():
			report = "no beam above z %.0f" % z
			continue
		var collider = hit.collider
		if collider is StaticBody3D and collider.has_meta("grapple"):
			hooks += 1
		else:
			report = "the beam at z %.0f is not a grapple target" % z
	_check("BRIDGEWORKS every overhead truss is a grapple target", hooks >= 5, "%d hookable, %s" % [hooks, report])
	# Nothing else up there answers the hook: the cyan glow strip beside the beam has no collider.
	var deco := _ray(Vector3(0, 11.6, 0), Vector3(0, 11.9, 0), 1 | game.ArenaBuilder.GRAPPLE_LAYER)
	_check("BRIDGEWORKS the glow under a beam is not a grapple target", deco.is_empty())
	# Under the bridge, the deck is closer than the automatic release radius.
	game.grapple_unlocked = true
	game.player.global_position = Vector3(0, 4.0, -6.0)
	game.player.velocity = Vector3.ZERO
	game.camera.look_at(Vector3(0, 12.5, -6.0), Vector3.RIGHT)
	game.grapple_cooldown_left = 0.0
	game.grapple_attached = false
	game._toggle_grapple()
	_check("BRIDGEWORKS a close deck cannot give an instant release boost", not game.grapple_attached and game._hook_target().get("blocked") == "TOO CLOSE")
	game.player.global_position = Vector3(24, 3.6, -6)
	game.camera.look_at(Vector3(24, 12.5, 0))
	game.grapple_cooldown_left = 0.0
	game._update_hook_request()
	var target: Dictionary = game._hook_target()
	_check("BRIDGEWORKS the sight picks the grapple-only beam", game.hook_ready and target.has("collider") and target.collider.has_meta("grapple"))
	game._toggle_grapple()
	_check("BRIDGEWORKS the hook attaches exactly where previewed", game.grapple_attached and game.grapple_anchor.is_equal_approx(target.position))
	if game.grapple_attached:
		game._release_grapple()
		_check("BRIDGEWORKS releasing the hook lets go", not game.grapple_attached)
		Input.action_press("grapple")
		game.grapple_requested = true
		game._update_hook_request()
		_check("a press too early in recovery is dropped", not game.grapple_requested)
		game.grapple_cooldown_left = game.HOOK_BUFFER * 0.5
		game.grapple_requested = true
		game._update_hook_request()
		_check("a late press waits for recovery", game.grapple_requested and not game.grapple_attached)
		Input.action_release("grapple")
		game._update_hook_request()
		_check("releasing cancels a buffered press", not game.grapple_requested)
		Input.action_press("grapple")
		game.grapple_requested = true
		game._update_hook_request()
		game.grapple_cooldown_left = 0.0
		game._update_hook_request()
		_check("a held late press fires at recovery", game.grapple_attached and not game.grapple_requested)
		Input.action_release("grapple")
		game._release_grapple()
		game._reset_movement()
