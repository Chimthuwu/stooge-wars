class_name InvasionDirector
extends Node
# ALIEN INVASION: the survival mode. Waves of aliens that only ever get bigger; a dead player is out
# for RESPAWN seconds and comes back to the same fight. No points, no shop, no end: the score is the
# wave you reached. It runs beside the arena (an arena map is only the ground), owns its aliens, and is
# off unless the menu armed it, so Arena and Journey behave exactly as before.
#
# Offline first. Online play will follow shared.gd's pattern (the host runs the aliens and sends
# id/kind/position/health; clients animate from speed): see docs/invasion/INTEGRATION_RESEARCH.md.

const Navigation := preload("res://arena_navigation.gd")
const MAPS := {
	MapCatalog.FOGBOUND: "MOTEL AND PIER",
	MapCatalog.YARD: "CONTAINER LANES",
	MapCatalog.FOUNDRY: "CLOSE QUARTERS",
	MapCatalog.DUSTBOWL: "OPEN GROUND",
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
const BREAK := 7.0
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
var roster: Roster
var game
var active := false
var armed := false          # set by the menu; _start_match turns it into a running Invasion
var down := false
var down_left := 0.0
var wave := 0
var to_spawn := 0
var phase := "ready"        # ready (before wave 1), fight, break
var phase_left := 0.0
var spawn_left := 0.0
var wave_mix: Array = []
var aliens: Array = []
var kills := 0
var deaths := 0
var best_wave := 0
var eye_y := 0.0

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

func begin() -> void:
	stop()
	active = true
	armed = false
	wave = 0
	kills = 0
	deaths = 0
	best_wave = 0
	phase = "ready"
	phase_left = FIRST_WAIT
	roster = Roster.new(KINDS)
	no_spot = 0
	field_left = 0.0
	grace = 0.0
	_graph()
	_bake_paths()
	if is_instance_valid(game.hud_ui):
		game.hud_ui.announce("ALIEN INVASION", true)
	game._feedback("THEY ARE COMING — HOLD OUT", 3.0, 3)

func stop() -> void:
	active = false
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

func path_step(at: Vector3, target: Vector3) -> Vector3:
	if NavigationServer3D.map_get_iteration_id(swarm_map) > 0:
		var path := NavigationServer3D.map_get_path(swarm_map, at, target, true)
		for p in path:
			if Vector2(p.x-at.x,p.z-at.z).length() > 0.55:
				return p
	return next_hop(at)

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

## The shortest way to the player from every node, in one pass: a swarm shares it.
func _field() -> void:
	field_left = 0.5
	if nodes.is_empty() or down:
		return
	goal_node = Navigation.nearest_node(nodes, game.player.global_position)
	dist = {goal_node: 0.0}
	parent_of = {}
	var open: Array = [goal_node]
	while not open.is_empty():
		var best := 0
		for i in range(1, open.size()):
			if dist[open[i]] < dist[open[best]]:
				best = i
		var here: String = open.pop_at(best)
		for link in adjacent.get(here, []):
			var next: String = link[0]
			var cost: float = dist[here] + link[1]
			if not dist.has(next) or cost < dist[next]:
				dist[next] = cost
				parent_of[next] = here
				if not open.has(next):
					open.append(next)

func target_point() -> Vector3:
	if down or not is_instance_valid(game.player):
		return Vector3.INF
	return game.player.global_position

func next_hop(at: Vector3) -> Vector3:
	if nodes.is_empty():
		return Vector3.INF
	var id := Navigation.nearest_node(nodes, at)
	if id == goal_node or not parent_of.has(id):
		return Vector3.INF
	var next: String = parent_of[id]
	var spot: Vector3 = nodes[next]
	# Already past the nearest node's far side: skip ahead to the one after.
	if Vector2(spot.x - at.x, spot.z - at.z).length() < 1.2 and parent_of.has(next):
		spot = nodes[parent_of[next]]
	return spot

func can_see(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to + Vector3.UP * 0.8, 1)
	query.exclude = [game.player.get_rid()]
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
	field_left -= delta
	if field_left <= 0.0:
		_field()
	aliens = aliens.filter(func(a): return is_instance_valid(a))
	for alien in aliens:
		if alien.alive and alien.global_position.y < game.void_y:
			# Requeue a fall without giving the player a kill or losing a wave slot.
			alien.alive = false
			alien.queue_free()
			wave_mix[to_spawn] = alien.kind.id
			to_spawn += 1
			continue
		alien.step(delta)
	if down:
		down_left -= delta
		_down_view(delta)
		if down_left <= 0.0:
			_respawn()
	else:
		_cover_high_ground(delta)
	match phase:
		"ready", "break":
			phase_left -= delta
			if phase_left <= 0.0:
				_start_wave()
		"fight":
			spawn_left -= delta
			if to_spawn > 0 and spawn_left <= 0.0 and alive_count() < live_cap:
				spawn_left = maxf(0.35, 1.2 - wave * 0.07)
				_spawn_one()
			if to_spawn == 0 and alive_count() == 0:
				phase = "break"
				phase_left = BREAK
				if is_instance_valid(game.hud_ui):
					game.hud_ui.announce("WAVE %d CLEARED" % wave, false)

# Grapple-only perches have no walking route. One drone at a time locks on
# to a fixed point. Breaking sight, moving or killing it cancels the damage.
func _cover_high_ground(delta: float) -> void:
	shot_wait -= delta
	if shooter != null and (not is_instance_valid(shooter) or not shooter.alive):
		shooter = null
	if shot_wait > 0 or grace > 0:
		return
	var target: Vector3 = game.player.global_position
	if is_instance_valid(shooter):
		var start := shooter.global_position + Vector3.UP * 1.2
		if can_see(start, aim_point):
			game._spawn_tracer_beam(start, aim_point + Vector3.UP * 0.8, true)
			if target.distance_to(aim_point) < 1.6:
				hit_player(shooter, 10)
		shooter = null
		shot_wait = 3.5
		return
	shot_wait = 0.35
	if not game.player.is_on_floor():
		return
	for alien in aliens:
		if not alien.alive or not alien.kind.get("ranged",false): continue
		var diff: Vector3 = target - alien.global_position
		if diff.y < 3.5 or diff.length() > 38: continue
		if not can_see(alien.global_position + Vector3.UP * 1.2, target): continue
		shooter = alien
		aim_point = target
		shot_wait = 1.4
		game._play_cue_3d("growl", alien.global_position)
		return

func _start_wave() -> void:
	wave += 1
	best_wave = wave
	phase = "fight"
	to_spawn = 6 + wave * 3
	live_cap = mini(8 + wave * 2, 30)
	spawn_left = 0.5
	wave_mix = roster.wave(wave, to_spawn)
	if is_instance_valid(game.hud_ui):
		game.hud_ui.announce("WAVE %d" % wave, true)
	game._play_cue("growl")

func _spawn_one() -> void:
	var kind_name: String = wave_mix[to_spawn - 1]
	var at := _spawn_spot(KINDS[kind_name])
	if at == Vector3.INF:
		spawn_left = 1.0
		no_spot += 1
		return
	to_spawn -= 1
	var alien := InvasionAlien.new()
	game.arena_root.add_child(alien)
	var growth := 1.0 + 0.07 * (wave - 1)
	alien.setup(KINDS[kind_name], self, at, growth, minf(1.0 + 0.02 * (wave - 1), 1.3))
	aliens.append(alien)

## A walkable node well away from the player that the swarm's own paths can reach the player from.
func _spawn_spot(kind: Dictionary) -> Vector3:
	var player_at: Vector3 = game.player.global_position
	var ids := dist.keys()
	ids.shuffle()
	var best := Vector3.INF
	var score := -INF
	var shape := CapsuleShape3D.new()
	shape.radius = kind.radius
	shape.height = maxf(kind.height, kind.radius * 2)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1 | InvasionAlien.LAYER
	var space = game.get_world_3d().direct_space_state
	var ideal := 40.0 if game.arena_choice in [MapCatalog.YARD, MapCatalog.FOUNDRY] else 56.0
	for id in ids:
		var point: Vector3 = nodes[id]
		var d := Vector2(point.x-player_at.x, point.z-player_at.z).length()
		if d < 20 or dist[id] > 180 and best != Vector3.INF:
			continue
		var value: float = randf_range(0, 22) - absf(d - ideal) - 0.22 * dist[id]
		for other in aliens:
			if other.alive and point.distance_squared_to(other.global_position) < 100:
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
		if value > score:
			best = at
			score = value
	return best

func note_hit(_alien, _head: bool) -> void:
	game._trigger_hitmarker()

func note_death(_alien) -> void:
	kills += 1
	game._play_cue("gore")

func hit_player(alien: InvasionAlien, amount: int) -> void:
	if down or grace > 0 or not can_see(alien.global_position + Vector3.UP * minf(1.4, alien.kind.height * 0.65), game.player.global_position):
		return
	game._player_damage(amount, alien.global_position, true, 0, false)

## Explosions: every living alien in the blast takes damage falling off with distance.
func splash(at: Vector3, radius: float, damage: float) -> void:
	if not active:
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
	var safest := at
	var clearance := -1.0
	for point in [at] + game.arena_info.get("spawn_points", []):
		if game.Lava.contains(game.arena_choice, point):
			continue
		var nearest := 45.0
		for alien in aliens:
			if is_instance_valid(alien) and alien.alive:
				nearest = minf(nearest, point.distance_to(alien.global_position))
		if nearest > clearance:
			clearance = nearest
			safest = point
	return safest

func _respawn() -> void:
	down = false
	game.camera.position.y = eye_y
	game._restore_player_spawn()
	grace = 2.0
	_field()
	game._feedback("BACK IN THE FIGHT", 2.0, 3)
