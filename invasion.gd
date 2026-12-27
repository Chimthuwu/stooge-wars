class_name InvasionDirector
extends Node
# ALIEN INVASION: the survival mode. Waves of aliens that only ever get bigger; a dead player is out
# for RESPAWN seconds and comes back to the same fight. No points, no shop, no end: the score is the
# wave you reached. It runs beside the arena (an arena map is only the ground), owns its aliens, and is
# off unless the menu armed it, so Arena and Journey behave exactly as before.
#
# Online co-op follows shared.gd's pattern: the host runs the whole swarm (waves, paths, bites and
# health) and sends one bundled state at 20 Hz (`ia` via mp.gd: id, kind, position, yaw, flags).
# Clients mirror it — they spawn, interpolate and animate from speed, and their shots go to the host
# (`ih`/`is`) instead of touching health. Down and respawn stay on each player's own machine.

const Navigation := preload("res://arena_navigation.gd")
const Population := preload("res://swarm/population.gd")
const Loot := preload("res://swarm/loot.gd")
const Armoury := preload("res://swarm/armoury.gd")
const Rally := preload("res://swarm/rally.gd")
const Chart := preload("res://zombie/survival_map.gd")
const HogFolk := preload("res://swarm/hog_folk.gd")
const MAPS := {
	MapCatalog.FOGBOUND: "MOTEL AND PIER",
	MapCatalog.YARD: "CONTAINER LANES",
	MapCatalog.FOUNDRY: "CLOSE QUARTERS",
	MapCatalog.DUSTBOWL: "OPEN GROUND",
	MapCatalog.BAYOU: "HOGPOCALYPSE NOW!",   # its own entry on the Swarms page
}
var selection := -1
var saved_bots := -1
var grace := 0.0
var shooter: InvasionAlien
var aim_point := Vector3.ZERO
var shot_wait := 0.0

func restore_bots() -> void:
	if saved_bots >= 0:
		game.mp.bot_count = saved_bots
		saved_bots = -1
		game.mp.refresh()

const RESPAWN := 30.0
const FIRST_WAIT := 6.0
const BREAK := 20.0          # time to restock and move on a middling map; Enter brings the next wave early
var readied := false          # in a room: this machine has said it is ready for the next one
const ART := "res://invasion_art/"

# Native sizes were measured in the lab (tools/invasion_asset_gallery.gd): `scale` brings the model to
# `height`, `lift` stands it on the ground. `length` is the attack clip, `windup` how far in it bites.
const Roster := preload("res://invasion_roster.gd")
const BASE := {
	"drone": {"path": ART + "psx_drone/glb/psx_drone.glb", "scale": 0.952, "lift": 0.0, "height": 1.7, "radius": 0.5,
		"hp": 55.0, "speed": 5.2, "walk_speed": 3.0, "run_above": 4.0, "damage": 12, "reach": 1.9,
		"length": 1.6, "windup": 0.6, "rest": 0.5,
		"clips": {"idle": "idle", "walk": "walk", "run": "run", "attack": "attack", "death": "death", "hit": "hit"}},
	"spider": {"path": ART + "qspider.glb", "scale": 0.45, "lift": 0.0, "height": 0.9, "radius": 0.55,
		"hp": 35.0, "speed": 7.4, "walk_speed": 5.0, "run_above": 99.0, "damage": 8, "reach": 1.6,
		"length": 0.75, "windup": 0.47, "rest": 0.35,
		"clips": {"idle": "SpiderArmature|Spider_Idle", "walk": "SpiderArmature|Spider_Walk",
			"attack": "SpiderArmature|Spider_Attack", "death": "SpiderArmature|Spider_Death"}},
	"brute": {"path": ART + "giant_mutant.glb", "scale": 0.521, "lift": 0.046, "height": 3.0, "radius": 0.9,
		"hp": 520.0, "speed": 4.4, "walk_speed": 4.4, "run_above": 0.0, "damage": 40, "reach": 2.6,
		"length": 1.96, "windup": 1.2, "rest": 0.9,
		"clips": {"idle": "idle", "walk": "Giant Run", "run": "Giant Run", "attack": "Left Punch", "death": "Death"}},
}

static var KINDS := Roster.build(BASE)
var roster              # deals each wave: the alien Roster, or HogFolk on the bayou
var game
var active := false
var armed := false          # set by the menu; _start_match turns it into a running Invasion
var down := false
var down_left := 0.0
var loot                     # what the dead leave behind (swarm/loot.gd)
var supplied := 0            # the wave whose supplies are down
var armoury                   # the guns laid out round the stand (swarm/armoury.gd)
var wave := 0
var to_spawn := 0
var phase := "ready"        # ready (before wave 1), fight, break
var phase_left := 0.0
var spawn_left := 0.0
var wave_mix: Array = []
var saddled := false
var rush := 0                 # how many of this wave's first rush are still to come
var rally := Vector3.ZERO     # where the players stand and the swarm closes in
var chart                     # the map and compass
var _bitten := 0              # when a bite last landed (ms)          # "saddle up" has been shouted this wave
var aliens: Array = []
var kills := 0
var deaths := 0
var best_wave := 0
var eye_y := 0.0
var difficulty := 0         # 0 STANDARD, 1 HARD, 2 BRUTAL (the co-op host's choice)

var swarm_map := RID()
var region := RID()
var mesh: NavigationMesh
var nodes: Dictionary = {}
var adjacent: Dictionary = {}
var dist: Dictionary = {}
var parent_of: Dictionary = {}
var goal_node := ""
var field_left := 0.0
var live_cap := 8
var no_spot := 0           # spawns that found nowhere to stand (a count for the tests)
var spawn_sector := 0      # round-robin: successive aliens arrive from different sides
const SECTORS := 8

# ---- online co-op. The host owns the swarm; clients mirror it.
# One flow field per targeted player (solo keeps the original single field in dist/parent_of).
var fields := {}           # mp id -> {"dist": {}, "parent_of": {}, "goal": ""}
var next_net_id := 1
var net_id_of := {}        # alien (host) -> id sent in the bundle
var by_net_id := {}        # id -> alien (client mirror)
var net_wait := 0.0        # bundle cadence on the host
var net_lock := 0.0        # client: a drone is locked on ME (HUD warning)
var charger: InvasionAlien
var charge_wait := 0.0
var bayou: Node
var announced_wave := 0    # client: to announce waves the host started before I joined
var seen_dead := {}        # client: net ids whose death I have already played

func begin() -> void:
	stop()
	armed = false
	# No bots in a swarm, however the match was started (a map already built may have them standing).
	if not game.mp.bots.is_empty():
		if saved_bots < 0:
			saved_bots = game.mp.bot_count
		game.mp.bot_count = 0
		game.mp.refresh()
	active = true
	wave = 0
	kills = 0
	deaths = 0
	best_wave = 0
	phase = "ready"
	phase_left = FIRST_WAIT
	roster = HogFolk.new() if hogs() else Roster.new(KINDS)
	loot = Loot.new(game)
	armoury = Armoury.new(game)
	supplied = 0
	if hogs():
		HogFolk.prepare(self)
		bayou = game.arena_root.find_child("Live", true, false)
		if bayou and bayou.has_method("set_hunt"):
			bayou.set_hunt(true)
	no_spot = 0
	field_left = 0.0
	grace = 0.0
	announced_wave = 0
	seen_dead.clear()
	# A fresh invasion: nobody is down and nobody carries old protection.
	for id in game.mp.peers:
		game.mp.peers[id].down = false
		game.mp.peers[id].grace = 0.0
	# Clients mirror the host's swarm: no navigation of their own is baked.
	var mirrored: bool = game.mp.connected() and not game.mp.authority()
	if not mirrored:
		_graph()
		_bake_paths()
	rally = Rally.point(game)
	Rally.place(game, rally)
	if is_instance_valid(game.hud_ui):
		chart = Chart.new()
		game.hud_ui.add_child(chart)
		chart.setup(self)
	if is_instance_valid(game.hud_ui):
		game.hud_ui.announce("HOGPOCALYPSE NOW!" if hogs() else "ALIEN INVASION", true)
	game._feedback("THE BELL CALLS THEM TO FEED" if hogs() else "THEY ARE COMING — HOLD OUT", 3.0, 3)

# Bayou Butchery sends hogs and hogfolk instead of aliens.
func hogs() -> bool:
	return game.arena_choice == MapCatalog.BAYOU

func stampede() -> bool:
	return hogs() and HogFolk.stampede(wave)

func kind_of(name: String) -> Dictionary:
	return HogFolk.info(name) if HogFolk.KINDS.has(name) else KINDS[name]

var _turn := 0
var grid_wait := 0.0
var _grid := {}

func _rebuild_grid() -> void:
	_grid.clear()
	for alien in aliens:
		if is_instance_valid(alien) and alien.alive and not alien.mounted:
			var key := Vector2i(floori(alien.position.x / 3.0), floori(alien.position.z / 3.0))
			if not _grid.has(key):
				_grid[key] = []
			_grid[key].append(alien)

## The shove that keeps a crowd from standing in one another, without their bodies colliding.
func separation(a: InvasionAlien) -> Vector3:
	var key := Vector2i(floori(a.position.x / 3.0), floori(a.position.z / 3.0))
	var push := Vector3.ZERO
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for other in _grid.get(key + Vector2i(dx, dz), []):
				if other == a or not is_instance_valid(other) or not other.alive:
					continue
				var d: Vector3 = a.position - other.position
				d.y = 0.0
				var gap := d.length()
				var room: float = float(a.kind.radius) + float(other.kind.radius) + 0.25
				if gap < room and gap > 0.001:
					push += d / gap * (room - gap) / room
	return push.limit_length(1.0)

# For the map and compass (zombie/survival_map.gd).
func map_enemies() -> Array:
	var out := []
	for alien in aliens:
		if is_instance_valid(alien) and alien.alive and not alien.mounted:
			out.append([alien.global_position, alien.kind.get("heavy", false)])
	return out

# The packs put down between waves.
func map_supplies() -> Array:
	return loot.lying.map(func(drop): return drop.node) if loot and phase == "break" else []

func stop() -> void:
	if is_instance_valid(bayou) and bayou.has_method("set_hunt"):
		bayou.set_hunt(false)
	bayou = null
	if is_instance_valid(chart):
		chart.queue_free()
	chart = null
	if loot: loot.clear()
	if armoury: armoury.clear()
	loot = null
	active = false
	charger = null
	charge_wait = 0.0
	_bitten = 0
	shooter = null
	shot_wait = 0.0
	if down:
		game.camera.position.y = eye_y
		game.camera.rotation.z = 0.0
	down = false
	for alien in aliens:
		if is_instance_valid(alien):
			alien.queue_free()
	aliens.clear()
	_free_paths()
	nodes.clear()
	adjacent.clear()
	dist.clear()
	parent_of.clear()
	fields.clear()
	net_id_of.clear()
	by_net_id.clear()
	seen_dead.clear()
	net_lock = 0.0
	to_spawn = 0

func _exit_tree() -> void:
	_free_paths()

func _free_paths() -> void:
	if region.is_valid():
		NavigationServer3D.free_rid(region)
		NavigationServer3D.free_rid(swarm_map)
		region = RID()
		swarm_map = RID()
		mesh = null

# Build from static collision once per match. Only the invasion uses this
# private navigation map. Arena bots retain their authored routes.
func _bake_paths() -> void:
	# A restart retains the same static collision. Reuse only on this arena root.
	if game.arena_root.has_meta("swarm_mesh"):
		mesh = game.arena_root.get_meta("swarm_mesh")
	else:
		_build_mesh()
		game.arena_root.set_meta("swarm_mesh", mesh)
	_attach_mesh()

func _build_mesh() -> void:
	var start := Time.get_ticks_msec()
	mesh = NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1
	mesh.cell_size = 0.35
	mesh.cell_height = 0.2
	mesh.agent_radius = 0.7
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.4
	mesh.agent_max_slope = 43.0
	mesh.edge_max_error = 0.7
	mesh.region_min_size = 2
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, game.arena_root)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	print("Invasion navigation ", mesh.get_polygon_count(), " polygons in ", Time.get_ticks_msec()-start, " ms")

func _attach_mesh() -> void:
	swarm_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(swarm_map, mesh.cell_size)
	NavigationServer3D.map_set_cell_height(swarm_map, mesh.cell_height)
	NavigationServer3D.map_set_active(swarm_map, true)
	region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	NavigationServer3D.region_set_map(region, swarm_map)

func path_step(at: Vector3, target: Vector3, target_id: int = 0) -> Vector3:
	if NavigationServer3D.map_get_iteration_id(swarm_map) > 0:
		var path := NavigationServer3D.map_get_path(swarm_map, at, target, true)
		for p in path:
			if Vector2(p.x-at.x,p.z-at.z).length() > 0.55:
				return p
	return next_hop(at, target_id)

func _graph() -> void:
	# Own a copy. Stopping or restarting must never empty the arena's bot graph.
	nodes = game.arena_info.get("nav_nodes", {}).duplicate()
	if game.arena_choice == MapCatalog.FOUNDRY:
		# The original outer ring runs along the centre of the lava troughs.
		for id in nodes:
			var p: Vector3 = nodes[id]
			if absf(p.x) == 32: p.x *= 1.25
			if absf(p.z) == 32: p.z *= 1.25
			nodes[id] = p
	adjacent.clear()
	for edge in game.arena_info.get("nav_edges", []):
		var a := str(edge[0])
		var b := str(edge[1])
		if not nodes.has(a) or not nodes.has(b):
			continue
		var cost: float = (nodes[a] as Vector3).distance_to(nodes[b])
		adjacent[a] = adjacent.get(a, []) + [[b, cost]]
		adjacent[b] = adjacent.get(b, []) + [[a, cost]]
	# Ways only the swarm uses, waded in from out in the water (the Bayou's).
	var lane := 0
	for walk: Array in game.arena_info.get("wade", []):
		var shore := ""
		var gap := INF
		for id: String in game.arena_info.get("nav_nodes", {}):
			var away: float = nodes.get(id, Vector3.INF).distance_to(walk[-1])
			if away < gap:
				gap = away
				shore = id
		var previous := ""
		for i in walk.size():
			var id := "wade%d_%d" % [lane, i]
			nodes[id] = walk[i]
			if previous != "":
				_join(previous, id)
			previous = id
		if shore != "":
			_join(previous, shore)
		lane += 1

func _join(a: String, b: String) -> void:
	var cost: float = nodes[a].distance_to(nodes[b])
	adjacent[a] = adjacent.get(a, []) + [[b, cost]]
	adjacent[b] = adjacent.get(b, []) + [[a, cost]]

## The shortest way to each chased player from every node, in one pass per player: a swarm shares it.
## Solo keeps the original single field in dist/parent_of; co-op builds one per targeted player.
func _field() -> void:
	field_left = 0.5
	if nodes.is_empty() or down:
		return
	var targets := _chased_players()
	if targets.is_empty():
		return
	if targets.size() == 1 and int(targets[0]) == 0:
		# Exactly the old single field, towards this machine's player.
		_build_field(game.player.global_position, dist, parent_of)
		goal_node = Navigation.nearest_node(nodes, game.player.global_position)
		fields.clear()
		return
	# Co-op: one field per player that living aliens are actually chasing.
	var wanted := {}
	for alien in aliens:
		if is_instance_valid(alien) and alien.alive and alien.target_id != 0:
			wanted[int(alien.target_id)] = true
	var keep := {}
	for id in wanted:
		var spot := _player_pos(id)
		if spot == Vector3.INF:
			continue
		keep[int(id)] = true
		var field: Dictionary = fields.get(int(id), {"dist": {}, "parent_of": {}, "goal": ""})
		_build_field(spot, field.dist, field.parent_of)
		field.goal = Navigation.nearest_node(nodes, spot)
		fields[int(id)] = field
	fields = keep
	# The solo field stays warm for anything that still addresses it (spawn spots fall back to it).
	if dist.is_empty() and not fields.is_empty():
		var first: Dictionary = fields[fields.keys()[0]]
		dist = first.dist
		parent_of = first.parent_of
		goal_node = first.goal

func _build_field(goal: Vector3, into_dist: Dictionary, into_parent: Dictionary) -> void:
	into_dist.clear()
	into_parent.clear()
	var start := Navigation.nearest_node(nodes, goal)
	into_dist[start] = 0.0
	var open: Array = [start]
	while not open.is_empty():
		var best := 0
		for i in range(1, open.size()):
			if into_dist[open[i]] < into_dist[open[best]]:
				best = i
		var here: String = open.pop_at(best)
		for link in adjacent.get(here, []):
			var next: String = link[0]
			var cost: float = into_dist[here] + link[1]
			if not into_dist.has(next) or cost < into_dist[next]:
				into_dist[next] = cost
				into_parent[next] = here
				if not open.has(next):
					open.append(next)

## The players the swarm may chase: this machine's player (id 0) plus everyone in the match
## who is standing (a downed player is left alone until they are back).
func _chased_players() -> Array:
	var out := [0]
	if game.mp.connected():
		for id in game.mp.peers:
			var p: Dictionary = game.mp.peers[id]
			if p.playing and not p.get("down", false):
				out.append(int(id))
	return out

func _player_pos(id: int) -> Vector3:
	if id == 0 or not game.mp.connected():
		return game.player.global_position if is_instance_valid(game.player) else Vector3.INF
	var p: Dictionary = game.mp.peers.get(id, {})
	if p.is_empty() or not p.get("playing", false) or p.get("down", false):
		return Vector3.INF
	return p.position

## The flow field towards one alien's target.
func field_for(target_id: int) -> Dictionary:
	if fields.is_empty():
		return {"dist": dist, "parent_of": parent_of, "goal": goal_node}
	return fields.get(int(target_id), {"dist": dist, "parent_of": parent_of, "goal": goal_node})

func target_point() -> Vector3:
	if down or not is_instance_valid(game.player):
		return Vector3.INF
	return game.player.global_position

## Where one alien is headed: its own assigned player, or this machine's player alone.
func target_point_for(alien: InvasionAlien) -> Vector3:
	var pos := _player_pos(alien.target_id) if game.mp.connected() else target_point()
	if pos == Vector3.INF or (game.mp.connected() and alien.target_id == 0):
		pos = target_point()
	return pos

func next_hop(at: Vector3, target_id: int = 0) -> Vector3:
	if nodes.is_empty():
		return Vector3.INF
	var field := field_for(target_id)
	var id := Navigation.nearest_node(nodes, at)
	if id == field.goal or not field.parent_of.has(id):
		return Vector3.INF
	var next: String = field.parent_of[id]
	var spot: Vector3 = nodes[next]
	# Already past the nearest node's far side: skip ahead to the one after.
	if Vector2(spot.x - at.x, spot.z - at.z).length() < 1.2 and field.parent_of.has(next):
		spot = nodes[field.parent_of[next]]
	return spot

func can_see(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to + Vector3.UP * 0.8, 1)
	var skip: Array[RID] = [game.player.get_rid()]
	# Nobody's fighter body may shadow the sight line, theirs least of all.
	for id in game.mp.peers:
		var body = game.mp.peers[id].get("body")
		if body != null and is_instance_valid(body):
			skip.append(body.get_rid())
	query.exclude = skip
	return game.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func alive_count() -> int:
	var n := 0
	for alien in aliens:
		if is_instance_valid(alien) and alien.alive:
			n += 1
	return n

# ---- the match

func tick(delta: float) -> void:
	if not active:
		return
	grace = maxf(0, grace - delta)
	if loot: loot.tick(delta)
	# You start with the glaive and the laser already, so they are not laid out.
	if armoury: armoury.tick(rally, ["glaive", "laser"], [])
	if is_instance_valid(chart): chart.tick(delta)
	if hogs():
		charge_wait = maxf(0.0, charge_wait - delta)
		HogFolk.chatter(self, delta)
	if phase == "break" and supplied != wave:
		supplied = wave
		_resupply()
	net_lock = maxf(0.0, net_lock - delta)
	aliens = aliens.filter(func(a): return is_instance_valid(a))
	# Drop the net ids of aliens this tick removed, so the id map cannot grow forever.
	if game.mp.connected():
		for alien in net_id_of.keys():
			if not is_instance_valid(alien):
				net_id_of.erase(alien)
	if down:
		down_left -= delta
		_down_view(delta)
		if down_left <= 0.0:
			_respawn()
	if phase != "break":
		readied = false
	elif game.mp.connected() and game.mp.authority():
		var said := Rally.tally(game, readied)
		if said.x >= said.y:
			phase_left = minf(phase_left, 0.5)
	if game.mp.connected() and not game.mp.authority():
		_mirror_tick(delta)
		return
	field_left -= delta
	if field_left <= 0.0:
		_field()
		for alien in aliens:
			if is_instance_valid(alien) and alien.alive and alien.target_id != 0 and _player_pos(alien.target_id) == Vector3.INF:
				alien.target_id = _pick_target()
				if alien.target_id != 0 and not fields.has(alien.target_id):
					field_left = 0.0
	_turn += 1
	grid_wait -= delta
	if grid_wait <= 0.0:
		grid_wait = 0.2
		_rebuild_grid()
	for alien in aliens:
		if alien.alive and alien.global_position.y < game.void_y:
			# Requeue a fall without giving the player a kill or losing a wave slot.
			alien.alive = false
			alien.queue_free()
			if to_spawn < wave_mix.size():
				wave_mix[to_spawn] = alien.kind.id
			else:
				wave_mix.append(alien.kind.id)
			to_spawn += 1
			continue
		# Those further off take their turn every second, third or fourth tick and coast between.
		var share := 1 if not alien.alive or alien.mounted or alien.mode == "attack" or (alien.charge and alien.charge.stage) or alien.far < 10.0 else 2 if alien.far < 20.0 else 3 if alien.far < 36.0 else 4
		if share > 1 and (_turn + alien.get_index()) % share != 0:
			alien.coast(delta)
		else:
			alien.step(delta + alien.idle_since)
			alien.idle_since = 0.0
	if not down:
		_cover_high_ground(delta)
	match phase:
		"ready", "break":
			phase_left -= delta
			if phase_left <= 0.0:
				_start_wave()
		"fight":
			spawn_left -= delta
			if to_spawn > 0 and spawn_left <= 0.0 and alive_count() < live_cap:
				# The wave opens with a rush, then keeps the pressure on by replacing the fallen.
				if rush > 0:
					rush -= 1
					spawn_left = 0.06
				else:
					spawn_left = maxf(0.12, 0.5 - wave * 0.04) / maxf(1.0, Population.size(game.arena_choice) * _people())
				_spawn_one()
			if to_spawn == 0 and alive_count() == 0:
				phase = "break"
				phase_left = Rally.rest_time(game, BREAK)
				if is_instance_valid(game.hud_ui):
					game.hud_ui.announce("WAVE %d CLEARED" % wave, false)
	# The host tells the room what the swarm is doing, twenty times a second.
	if game.mp.connected():
		net_wait -= delta
		if net_wait <= 0.0:
			net_wait = 0.05
			game.mp.send(_bundle())

# Grapple-only perches have no walking route. One drone at a time locks on
# to a fixed point. Breaking sight, moving or killing it cancels the damage.
# In co-op it may lock on any standing player it can see.
func _cover_high_ground(delta: float) -> void:
	shot_wait -= delta
	if shooter != null and (not is_instance_valid(shooter) or not shooter.alive):
		shooter = null
	if shot_wait > 0 or grace > 0:
		return
	var lock_target := 0
	var target: Vector3 = game.player.global_position
	if game.mp.connected():
		# The nearest standing player the shooter can still reach keeps the lock.
		if is_instance_valid(shooter) and shooter.lock_id != 0:
			lock_target = shooter.lock_id
		var best := INF
		for id in _chased_players():
			var spot := _player_pos(id)
			if spot == Vector3.INF:
				continue
			var gap: float = (shooter.global_position if is_instance_valid(shooter) else game.player.global_position).distance_to(spot)
			if gap < best:
				best = gap
				lock_target = id
				target = spot
		if lock_target == 0:
			target = game.player.global_position
	if is_instance_valid(shooter):
		var start := shooter.global_position + Vector3.UP * 1.2
		if can_see(start, aim_point):
			game._spawn_tracer_beam(start, aim_point + Vector3.UP * 0.8, true)
			_fire_beam_at(start, aim_point + Vector3.UP * 0.8, lock_target)
		shooter = null
		shot_wait = 3.5
		return
	shot_wait = 0.35
	# This machine's player being airborne only stops a lock aimed at them.
	if lock_target == 0 and not game.player.is_on_floor():
		return
	for alien in aliens:
		if not is_instance_valid(alien) or not alien.alive or not alien.kind.get("ranged",false): continue
		var aim := target
		if game.mp.connected():
			var spot := _player_pos(lock_target)
			if spot != Vector3.INF:
				aim = spot
		var diff: Vector3 = aim - alien.global_position
		if diff.y < 3.5 or diff.length() > 38: continue
		if not can_see(alien.global_position + Vector3.UP * 1.2, aim): continue
		shooter = alien
		shooter.lock_id = lock_target
		aim_point = aim
		shot_wait = 1.4
		game._play_cue_3d("growl", alien.global_position)
		return

## One beam tick: it only bites someone still standing where the drone locked on.
## The local player feels it directly; a remote one through the room's hit message.
func _fire_beam_at(start: Vector3, end: Vector3, target_id: int) -> void:
	if target_id == 0 or not game.mp.connected() or target_id == game.mp.me():
		if is_instance_valid(shooter) and game.player.global_position.distance_to(aim_point) < 1.6:
			hit_player(shooter, 10)
		return
	var p: Dictionary = game.mp.peers.get(target_id, {})
	if p.is_empty() or p.get("down", false) or float(p.get("grace", 0.0)) > 0.0:
		return
	if not is_instance_valid(shooter) or p.position.distance_to(aim_point) >= 1.6:
		return
	game.mp.send({"t": "hit", "to": target_id, "v": target_id, "by": 0, "d": 10, "o": _packed3(shooter.global_position)})
	game.mp.send({"t": "ie", "e": "beam", "o": _packed3(start), "at": _packed3(end)})

func _start_wave() -> void:
	wave += 1
	best_wave = wave
	phase = "fight"
	to_spawn = wave_size(wave)
	live_cap = at_once(wave)
	spawn_left = 0.3
	rush = live_cap * 2 / 3
	saddled = false
	wave_mix = roster.wave(wave, to_spawn)
	if is_instance_valid(game.hud_ui):
		game.hud_ui.announce("DODGE THE TUSKS" if stampede() else "WAVE %d" % wave, true)
	game._play_cue("growl")

# How many are playing, for the size of the swarm: this machine and everyone in the match, down or not.
func _people() -> int:
	return Armoury.people(game)

func wave_size(n: int) -> int:
	return Population.wave((20.0 + 8.0 * n + 0.6 * n * n) * [1.0, 1.3, 1.65][difficulty], game.arena_choice, _people())

func at_once(n: int) -> int:
	return Population.at_once(mini(22 + n * 6, 70), game.arena_choice, _people(), Population.ALIENS_AT_ONCE)

# Between waves: the health about the map comes back, and a pack and a little more is put down nearby.
# Pickups are each machine's own, so everyone gets theirs.
func _resupply() -> void:
	for i in game.pickups.size():
		if game.pickups[i].kind == "health" and game.pickups[i].timer > 0.0:
			game.pickups[i].timer = 0.0
			game.pickup_nodes[i].visible = true
	var me: Vector3 = game.player.global_position
	var near: Array = game.arena_info.get("nav_nodes", {}).values().filter(func(p):
		var gap: float = p.distance_to(me)
		return gap > 6.0 and gap < 30.0 and absf(p.y - me.y) < 3.0)
	near.sort_custom(func(a, b): return a.distance_to(me) < b.distance_to(me))
	var kinds: Array = []
	for i in Armoury.helpings(_people()):
		kinds.append_array(["health", "tonic"])
	if wave % 2 == 0:
		kinds.append(Loot.POWERS[(wave / 2) % Loot.POWERS.size()])
	var next := 0
	for kind in kinds:
		while next < near.size():
			next += 1
			if loot.put(kind, near[next - 1]):
				break

# The break is for getting ready. Whoever runs the swarm can call the next wave early.
## Enter between waves: on your own the next one comes now; in a room it comes when everyone is ready.
func hurry() -> void:
	if not active or phase != "break":
		return
	if not game.mp.connected():
		phase_left = minf(phase_left, 0.5)
		return
	readied = not readied
	var said := Rally.tally(game, readied)
	game._feedback("%s  —  %d OF %d" % ["READY" if readied else "NOT READY", said.x, said.y], 2.0, 2)

func _spawn_one() -> void:
	var kind_name: String = wave_mix[to_spawn - 1]
	var target := _pick_target()
	# A rider needs the room its steed needs.
	var first: Dictionary = kind_of(kind_name)
	var at := _spawn_spot(kind_of(first.get("rides", kind_name)), target, spawn_sector)
	spawn_sector = (spawn_sector + 1) % SECTORS
	if at == Vector3.INF:
		spawn_left = 1.0
		no_spot += 1
		return
	to_spawn -= 1
	# Later waves are harder by their numbers and who is in them, not by soaking up more fire.
	var growth := (1.0 + 0.025 * (wave - 1)) * (1.0 + 0.15 * difficulty)
	var quick := minf((1.0 + 0.02 * (wave - 1)) * (1.0 + 0.08 * difficulty), 1.3)
	var kind := kind_of(kind_name)
	if not kind.has("rides"):
		_add(kind, at, growth, quick, target)
		return
	# The steed goes in first, so the rider follows where it has just moved to.
	var steed := _add(kind_of(kind.rides), at, growth, quick, target)
	_add(kind, at + Vector3.UP * InvasionAlien.SADDLE, growth, quick, target).ride(steed)
	if not saddled:
		saddled = true
		game._feedback("SADDLE UP, BOYS!", 2.5, 3)

func _add(kind: Dictionary, at: Vector3, growth: float, quick: float, target: int) -> InvasionAlien:
	if HogFolk.KINDS.has(kind.get("id", "")) and not kind.has("look") and game.mp.connected():
		kind = kind.duplicate()
		kind.look = next_net_id
	var alien := InvasionAlien.new()
	game.arena_root.add_child(alien)
	alien.setup(kind, self, at, growth, quick)
	alien.target_id = target
	if game.mp.connected():
		net_id_of[alien] = next_net_id
		next_net_id += 1
	aliens.append(alien)
	return alien

## Who this new alien chases: the standing player with the fewest aliens after them, nearest first.
func _pick_target() -> int:
	if not game.mp.connected():
		return 0
	var chased := _chased_players()
	if chased.size() <= 1:
		return 0
	var best := 0
	var best_load := -1
	var best_gap := INF
	for id in chased:
		var load := 0
		for alien in aliens:
			if is_instance_valid(alien) and alien.alive and alien.target_id == id:
				load += 1
		var gap: float = _player_pos(id).distance_to(game.player.global_position) if id != 0 else 0.0
		if load < best_load or (load == best_load and gap < best_gap):
			best = id
			best_load = load
			best_gap = gap
	return best

## A walkable node well away from the player that the swarm's own paths can reach the player from.
func _spawn_spot(kind: Dictionary, target_id: int = 0, sector: int = -1) -> Vector3:
	var player_at: Vector3 = _player_pos(target_id)
	if player_at == Vector3.INF:
		player_at = game.player.global_position
	var field := field_for(target_id)
	var ids: Array = field.dist.keys()
	ids.shuffle()
	if sector >= 0:
		# The wave pours in from every side: this spawn's eighth of the ring round the
		# player and its two neighbours first; a side that is all wall or void falls
		# back to the whole map, so a spawn never fails for lack of a direction.
		var wanted := {}
		for near in 3:
			wanted[posmod(sector + near - 1, SECTORS)] = true
		var side: Array = ids.filter(func(id):
			var point: Vector3 = nodes[id]
			return wanted.has(int(wrapf(atan2(point.z - player_at.z, point.x - player_at.x), 0.0, TAU) / (TAU / SECTORS))))
		if side.size() >= 3:
			ids = side
	var best := Vector3.INF
	var score := -INF
	var shape := CapsuleShape3D.new()
	shape.radius = kind.radius
	shape.height = maxf(kind.height, kind.radius * 2)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1 | InvasionAlien.LAYER
	var space = game.get_world_3d().direct_space_state
	var ideal := 28.0 if game.arena_choice in [MapCatalog.YARD, MapCatalog.FOUNDRY] else 34.0
	# Not where the player is looking: a body appearing in plain view breaks the spell.
	var facing := Vector3.ZERO
	if target_id == 0 or target_id == game.mp.me():
		facing = -game.camera.global_transform.basis.z
	for id in ids:
		var point: Vector3 = nodes[id]
		var d := Vector2(point.x-player_at.x, point.z-player_at.z).length()
		if d < 17 or field.dist[id] > 140 and best != Vector3.INF:
			continue
		var value: float = randf_range(0, 22) - absf(d - ideal) - 0.22 * field.dist[id]
		for other in aliens:
			if is_instance_valid(other) and other.alive and point.distance_squared_to(other.global_position) < 100:
				value -= 35
		if value + 14 <= score:
			continue
		var floor_hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, point - Vector3.UP * 2, 1))
		if floor_hit.is_empty() or floor_hit.normal.y < 0.65:
			continue
		var at: Vector3 = floor_hit.position + Vector3.UP * 0.15
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * shape.height * 0.5)
		if not space.intersect_shape(query, 1).is_empty():
			continue
		if not can_see(at + Vector3.UP, player_at):
			value += 14
		elif facing != Vector3.ZERO and Vector2(facing.x, facing.z).normalized().dot(Vector2(at.x - player_at.x, at.z - player_at.z).normalized()) > 0.45:
			value -= 25
		if value > score:
			best = at
			score = value
	return best

func note_hit(_alien, _head: bool) -> void:
	game._trigger_hitmarker()

func note_death(alien) -> void:
	kills += 1
	game._play_cue("gore")
	leave_loot(alien)

# Every machine works out for itself what a dead alien leaves (the number is the room's own for it).
func leave_loot(alien) -> void:
	if loot == null:
		return
	var number: int = alien.get_instance_id()
	if game.mp.connected():
		number = int(net_id_of.get(alien, alien.net_id))
	loot.fell(number, alien.global_position, float(alien.kind.hp) >= 150.0, Loot.ALIEN_TABLE, wave, _people())

func hit_player(alien: InvasionAlien, amount: int) -> void:
	# The bite lands on the player this alien chases. Each machine owns its own down and
	# grace, so a remote target is only asked through the room's hit message.
	var target: int = alien.target_id
	if game.mp.connected() and target != 0 and target != game.mp.me():
		var p: Dictionary = game.mp.peers.get(target, {})
		if p.is_empty() or not p.get("playing", false) or p.get("down", false) or float(p.get("grace", 0.0)) > 0.0:
			return
		var at: Vector3 = p.position
		if not can_see(alien.global_position + Vector3.UP * minf(1.4, alien.kind.height * 0.65), at):
			return
		game.mp.send({"t": "hit", "to": target, "v": target, "by": 0, "d": amount, "o": _packed3(alien.global_position)})
		return
	if down or grace > 0 or not can_see(alien.global_position + Vector3.UP * minf(1.4, alien.kind.height * 0.65), game.player.global_position):
		return
	# A crowd cannot all get a full bite in at once: right after one lands, the next count for less.
	var now := Time.get_ticks_msec()
	if now - _bitten < 450:
		amount = maxi(1, amount / 4)
	else:
		_bitten = now
	game._player_damage(amount, alien.global_position, true, 0, false)

## Explosions: every living alien in the blast takes damage falling off with distance.
## Online, the host decides what a blast hurts; a client hands its explosion over.
func splash(at: Vector3, radius: float, damage: float) -> void:
	if not active:
		return
	if game.mp.connected() and not game.mp.authority():
		game.mp.send({"t": "is", "to": game.mp.host_id, "o": _packed3(at), "r": snappedf(radius, 0.1), "d": snappedf(damage, 0.1)})
		return
	for alien in aliens:
		if not is_instance_valid(alien) or not alien.alive:
			continue
		var d: float = alien.global_position.distance_to(at)
		if d <= radius + float(alien.kind.radius):
			alien.civilian_hurt(damage * clampf(1.0 - d / (radius * 1.2), 0.25, 1.0), at, false)

# ---- the player's side

func player_fell(at: Vector3) -> void:
	if down:
		return
	game._leave_vehicle_now()
	game._reset_movement()
	game.aim_toggled = false
	game.rifle_burst_left = 0
	game.queued_rocket_fire = false
	down = true
	down_left = RESPAWN
	deaths += 1
	eye_y = game.camera.position.y
	game.player.velocity = Vector3.ZERO
	shooter = null

func _down_view(delta: float) -> void:
	# The view settles to the ground and rolls over, and the gun is put away.
	game.camera.position.y = move_toward(game.camera.position.y, 0.35, delta * 2.2)
	game.camera.rotation.z = move_toward(game.camera.rotation.z, 0.7, delta * 1.5)
	game.player.velocity = Vector3.ZERO

func safer_spawn(at: Vector3) -> Vector3:
	# Back beside the others (or at the stand), on the side with the most room.
	var home := rally
	for id in game.mp.peers:
		var p: Dictionary = game.mp.peers[id]
		if p.get("playing", false) and not p.get("down", false) and not p.get("bot", false) and int(id) != game.mp.me():
			home = p.position
			break
	var points := [Rally.floor_at(game, home, home)]
	for k in 8:
		points.append(Rally.floor_at(game, home + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 8.0) * 7.0, home))
	points.append_array(game.arena_info.get("spawn_points", []))
	var safest := at
	var score := -INF
	for point: Vector3 in points:
		if game.Lava.contains(game.arena_choice, point):
			continue
		var nearest := 14.0
		for alien in aliens:
			if is_instance_valid(alien) and alien.alive:
				nearest = minf(nearest, point.distance_to(alien.global_position))
		var value := nearest - 0.3 * point.distance_to(home)
		if value > score:
			score = value
			safest = point
	return safest

func _respawn() -> void:
	down = false
	game.camera.position.y = eye_y
	game._restore_player_spawn()
	grace = 2.0
	_field()
	game._feedback("BACK IN THE FIGHT", 2.0, 3)

# ---------------------------------------------------------------- online co-op

func _packed3(at: Vector3) -> Array:
	return [snappedf(at.x, 0.05), snappedf(at.y, 0.05), snappedf(at.z, 0.05)]

## The host's whole swarm in one message: the wave state and every alien.
func _bundle() -> Dictionary:
	var list := []
	for alien in aliens:
		if not is_instance_valid(alien):
			continue
		var flags := 0
		if alien.mode == "attack":
			flags |= 1
		if not alien.alive:
			flags |= 2
		if alien.mounted:
			flags |= 4
		var row := [int(net_id_of.get(alien, 0)), str(alien.kind.id), _packed3(alien.global_position),
			snappedf(alien.rotation.y, 0.05), flags]
		if alien.charge and alien.charge.stage:
			row[4] |= alien.charge.stage
			row.append(alien.charge.victim)
		list.append(row)
	return {"t": "ia", "w": wave, "p": phase, "pl": snappedf(phase_left, 0.1), "ts": to_spawn,
		"k": kills, "l": list}

## A client takes the host's swarm: spawn the new, move the living, drop the gone.
func net_apply(m: Dictionary, stamp_ms: int) -> void:
	if not active:
		return
	var new_wave := maxi(0 if m.get("p") == "ready" else 1, int(m.get("w", wave)))
	if new_wave != wave:
		wave = new_wave
		best_wave = maxi(best_wave, wave)
		if announced_wave != wave and is_instance_valid(game.hud_ui):
			announced_wave = wave
			game.hud_ui.announce("DODGE THE TUSKS" if stampede() else "WAVE %d" % wave, true)
			game._play_cue("growl")
	var new_phase := str(m.get("p", phase))
	if new_phase != phase:
		phase = new_phase
		if phase == "break" and is_instance_valid(game.hud_ui):
			game.hud_ui.announce("WAVE %d CLEARED" % wave, false)
	phase_left = maxf(0.0, float(m.get("pl", phase_left)))
	to_spawn = maxi(0, int(m.get("ts", to_spawn)))
	kills = maxi(kills, int(m.get("k", kills)))
	var seen := {}
	for entry in m.get("l", []):
		if not (entry is Array and entry.size() >= 5):
			continue
		var id := int(entry[0])
		if id <= 0:
			continue
		seen[id] = true
		var kind_name := str(entry[1])
		var alien = by_net_id.get(id)
		if alien == null or not is_instance_valid(alien):
			if not seen_dead.has(id):
				alien = _net_spawn(id, kind_name, entry[2])
			continue
		alien.net_seen = 1.0
		alien.net_pos = mp_vector(entry[2])
		alien.net_yaw = float(entry[3])
		var flags := int(entry[4])
		alien.net_flags = flags
		if alien.charge and entry.size() > 5:
			alien.charge.victim = int(entry[5])
		if (flags & 2) and not seen_dead.has(id):
			seen_dead[id] = true
			alien.net_die()
	# An alien missing from the bundle is gone; hold it briefly against a lost packet.
	for id in by_net_id.keys():
		if seen.has(id):
			continue
		var alien = by_net_id[id]
		if is_instance_valid(alien):
			alien.net_seen -= 0.05
			if alien.net_seen <= 0.0:
				alien.queue_free()
				by_net_id.erase(id)
		else:
			by_net_id.erase(id)

func _net_spawn(id: int, kind_name: String, packed) -> InvasionAlien:
	var kind: Dictionary = HogFolk.info(kind_name) if HogFolk.KINDS.has(kind_name) else KINDS.get(kind_name, _fallback_kind(kind_name))
	if HogFolk.KINDS.has(kind_name):
		kind.look = id
	var alien := InvasionAlien.new()
	game.arena_root.add_child(alien)
	alien.setup(kind, self, mp_vector(packed), 1.0, 1.0)
	alien.net_id = id
	alien.net_pos = mp_vector(packed)
	alien.net_seen = 1.0
	by_net_id[id] = alien
	aliens.append(alien)
	return alien

## A kind this machine does not ship (the host has a local-only model): stand in with
## a committed model of the same role, so the wave still plays.
func _fallback_kind(kind_name: String) -> Dictionary:
	var role: String = ""
	for id in Roster.TYPES:
		if id == kind_name:
			role = Roster.TYPES[id][0]
			break
	var stand_in: String = {"crawler": "alien_bug", "hunter": "raptor", "hover": "enemy_flying",
		"infantry": "grey_a", "guard": "enemy_large", "heavy": "forest_monster"}.get(role, "drone")
	var kind: Dictionary = KINDS.get(stand_in, KINDS.drone).duplicate()
	kind.id = kind_name
	return kind

func mp_vector(packed) -> Vector3:
	if packed is Array and packed.size() == 3:
		return Vector3(float(packed[0]), float(packed[1]), float(packed[2]))
	return Vector3.ZERO

## The mirror: walk the copied aliens towards where the host says they are.
func _mirror_tick(delta: float) -> void:
	for alien in aliens:
		if is_instance_valid(alien):
			alien.net_step(delta)

## A client's shot: the host applies it to the real health and echoes nothing back —
## the hitmarker the shooter saw was drawn by their own gun.
func net_shot(_from: int, alien_id: int, amount: float, head: bool, origin: Vector3) -> void:
	var alien = by_net_id.get(alien_id)
	if alien != null and is_instance_valid(alien) and alien.alive:
		alien.civilian_hurt(amount, origin, head)

## A client's own alien body was shot: tell the host, keep the local feedback.
func client_hit(alien: InvasionAlien, amount: float, head: bool) -> void:
	game._trigger_hitmarker()
	if alien.net_id <= 0:
		return
	game.mp.send({"t": "ih", "to": game.mp.host_id, "a": alien.net_id, "d": snappedf(amount, 0.1), "h": head, "o": _packed3(alien.global_position)})

## One-off host events: the drone's lock-on beam is drawn and warned about where it lands.
func net_event(m: Dictionary) -> void:
	if str(m.get("e", "")) != "beam":
		return
	var from := mp_vector(m.get("o"))
	var to := mp_vector(m.get("at"))
	game._spawn_tracer_beam(from, to, true)
	if to.distance_to(game.player.global_position) < 12.0:
		net_lock = 1.2

## A late joiner is told which wave the room is on before the first bundle arrives.
func net_room(wave_now: int, kills_now: int) -> void:
	wave = maxi(1, int(wave_now))
	best_wave = maxi(best_wave, wave)
	kills = maxi(kills, int(kills_now))
	announced_wave = wave

## The host left; this machine now owns the swarm it never had. Restart the current
## wave cleanly: the mirrored bodies go, the wave respawns at full strength.
func host_migration() -> void:
	_graph()
	_bake_paths()
	for alien in aliens:
		if is_instance_valid(alien):
			alien.queue_free()
	aliens.clear()
	by_net_id.clear()
	net_id_of.clear()
	seen_dead.clear()
	to_spawn = wave_size(wave)
	live_cap = at_once(wave)
	spawn_left = 0.5
	wave_mix = roster.wave(wave, to_spawn)
	phase = "fight"
	field_left = 0.0
	if is_instance_valid(game.hud_ui):
		game.hud_ui.announce("THE SWARM REGROUPS", false)
	game._feedback("A NEW HOST CARRIES THE INVASION — WAVE %d AGAIN" % wave, 4.0, 3)
