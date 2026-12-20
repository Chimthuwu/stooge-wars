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
const RESPAWN := 30.0
const FIRST_WAIT := 6.0
const BREAK := 7.0
const ART := "res://invasion_art/"

# Native sizes were measured in the lab (tools/invasion_asset_gallery.gd): `scale` brings the model to
# `height`, `lift` stands it on the ground. `length` is the attack clip, `windup` how far in it bites.
const KINDS := {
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
	_graph()
	if is_instance_valid(game.hud_ui):
		game.hud_ui.announce("ALIEN INVASION", true)
	game._feedback("THEY ARE COMING — HOLD OUT", 3.0, 3)

func stop() -> void:
	active = false
	down = false
	for alien in aliens:
		if is_instance_valid(alien):
			alien.queue_free()
	aliens.clear()
	nodes.clear()
	adjacent.clear()
	dist.clear()
	parent_of.clear()
	to_spawn = 0

func _graph() -> void:
	nodes = game.arena_info.get("nav_nodes", {})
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
	field_left -= delta
	if field_left <= 0.0:
		_field()
	aliens = aliens.filter(func(a): return is_instance_valid(a))
	for alien in aliens:
		alien.step(delta)
	if down:
		down_left -= delta
		_down_view(delta)
		if down_left <= 0.0:
			_respawn()
	match phase:
		"ready", "break":
			phase_left -= delta
			if phase_left <= 0.0:
				_start_wave()
		"fight":
			spawn_left -= delta
			if to_spawn > 0 and spawn_left <= 0.0 and alive_count() < live_cap:
				_spawn_one()
				spawn_left = maxf(0.25, 1.5 - wave * 0.07)
			if to_spawn == 0 and alive_count() == 0:
				phase = "break"
				phase_left = BREAK
				if is_instance_valid(game.hud_ui):
					game.hud_ui.announce("WAVE %d CLEARED" % wave, false)

func _start_wave() -> void:
	wave += 1
	best_wave = wave
	phase = "fight"
	to_spawn = 6 + wave * 3
	live_cap = mini(8 + wave * 2, 30)
	spawn_left = 0.5
	# Spiders from wave 2, a brute from wave 4 and one more every fourth wave after.
	wave_mix = []
	for i in to_spawn:
		wave_mix.append("spider" if wave >= 2 and randf() < minf(0.5, 0.15 + wave * 0.04) else "drone")
	for i in (wave / 4 if wave >= 4 else 0):
		wave_mix[randi() % wave_mix.size()] = "brute"
	if is_instance_valid(game.hud_ui):
		game.hud_ui.announce("WAVE %d" % wave, true)
	game._play_cue("growl")

func _spawn_one() -> void:
	var kind_name: String = wave_mix[to_spawn - 1]
	var at := _spawn_spot()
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
func _spawn_spot() -> Vector3:
	if nodes.is_empty():
		return Vector3.INF
	var player_at: Vector3 = game.player.global_position
	var ids := nodes.keys()
	ids.shuffle()
	var fallback := Vector3.INF
	for id in ids:
		var spot: Vector3 = nodes[id]
		if not dist.is_empty() and not dist.has(str(id)):
			continue
		var d := Vector2(spot.x - player_at.x, spot.z - player_at.z).length()
		if d >= 45.0 and d <= 170.0:
			return spot + Vector3.UP * 0.5
		if d >= 20.0 and fallback == Vector3.INF:
			fallback = spot + Vector3.UP * 0.5
	return fallback

func note_hit(_alien, _head: bool) -> void:
	game._trigger_hitmarker()

func note_death(_alien) -> void:
	kills += 1
	game._play_cue("gore")

func hit_player(alien: InvasionAlien, amount: int) -> void:
	if down:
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
	down = true
	down_left = RESPAWN
	deaths += 1
	eye_y = game.camera.position.y
	game.player.velocity = Vector3.ZERO
	game._feedback("DOWN — BACK IN %d" % int(RESPAWN), 2.0, 3)

func _down_view(delta: float) -> void:
	# The view settles to the ground and rolls over, and the gun is put away.
	game.camera.position.y = move_toward(game.camera.position.y, 0.35, delta * 2.2)
	game.camera.rotation.z = move_toward(game.camera.rotation.z, 0.7, delta * 1.5)
	game.player.velocity = Vector3.ZERO

func _respawn() -> void:
	down = false
	game.camera.position.y = eye_y
	game._restore_player_spawn()
	_field()
	game._feedback("BACK IN THE FIGHT", 2.0, 3)
