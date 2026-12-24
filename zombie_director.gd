extends Node3D
class_name ZombieDirector

# The Zombie Apocalypse. Waves that only grow: an opening outbreak round the players, a wave, the last
# of it hunting them down, a short breath to resupply and move, the next wave. Who comes changes as
# much as how many (zombie/kinds.gd mix). The people of the map panic, run, are caught and some get up
# again, under a cap. The host thinks for every zombie and sends one bundle at 20 Hz; clients mirror.
#
# Zombies come in three kinds of origin and only one holds a wave open:
#   wave       sent by the wave; the wave is over when every one of them is dead
#   ambient    dormant infected left in the dark when the outbreak starts (they wake on noise)
#   converted  a person bitten to death who got up again
# Neither ambient nor converted zombies can keep the next wave from starting, and any of them far from
# everyone when a wave ends is put away. A wave zombie that cannot get closer, or is far from everyone,
# is brought back in somewhere the players will meet it, so a wave can always end.

const Maps = preload("zombie_maps.gd")
const Actor = preload("zombie_actor.gd")
const Kinds = preload("res://zombie/kinds.gd")
const Sound = preload("res://zombie/soundscape.gd")
const Nav = preload("arena_navigation.gd")

const OPENING := 6.0         # seconds before the first wave's main body arrives
const PREP := 20.0           # seconds between waves
const MAX_CONVERTED := 10    # risen people alive at once
const CONVERT_PER_WAVE := 12
const CORPSES := 36          # zombie bodies kept lying about
const POINTS := {"shambler": 10, "runner": 15, "crawler": 12, "brute": 60, "burning": 20}
const PHASES := ["opening", "wave", "prep"]
const ORIGINS := ["wave", "ambient", "converted"]
const LIVES := 4

var game
var active := false
var overrun := false
var provider
var rules := {}
var actors := {}
var entries := []
var used := {}
var conversions := []        # indices into `civilians` that got up again
var civilians := []          # [{person, position}]
var elapsed := 0.0
var surge_left := 0.0        # kept for the HUD and old callers: > 0 while a wave is pouring in
var spawn_wait := 0.0
var send_wait := 0.0
var serial := 0
var scene: Node3D
var groan: AudioStreamPlayer3D
var scream: AudioStreamPlayer3D
var sound
var nav := {}
var graph := {}
var routes := {}
var parts := {}              # nav node -> connected piece
var cues := []
var rng := RandomNumberGenerator.new()

# The wave loop.
var phase := "opening"
var phase_left := OPENING
var wave := 0
var wave_total := 0
var wave_spawned := 0
var wave_killed := 0
var wave_clock := 0.0
var hunting := false
var kills := {}              # fighter id -> kills
var score := {}              # fighter id -> points
var lives_total := LIVES
var lives_left := LIVES
var _fallen_base := 0
var rally := Vector3.ZERO
var converted_this_wave := 0
var pending := []            # [{index, left}] people bitten to death, about to get up
var corpses := []
var drops := []              # supply-drop pickup nodes
var _panic_wait := 0.0
var _scream_wait := 0.0
var _grid := {}
var _grid_wait := 0.0
var _sector_count := {}
var _announced := ""

func start(id):
	if not id in Maps.enabled_ids(): return
	game.mp.zombie = true
	game.mp.zombie_id = id
	await game._start_match()
	if not active and not game.mp.connected(): game.mp.zombie = false

func stop():
	if active and is_instance_valid(game.flashlight):
		game.flashlight.visible = false
	active = false
	if provider and provider.has_method("cleanup"): provider.cleanup()
	for crowd in _crowds():
		crowd.stray_limit = 14.0
		crowd.run_speed = 4.5
	_clear_drops()
	for body in corpses:
		if is_instance_valid(body): body.queue_free()
	corpses.clear()
	if is_instance_valid(scene):
		scene.visible = false
		scene.queue_free()
	scene = null
	groan = null
	scream = null
	sound = null
	entries = []
	nav = {}
	for a in actors.values():
		if is_instance_valid(a) and a.get_parent() == null: a.free()
	actors.clear()
	used.clear()
	conversions.clear()
	graph.clear()
	routes.clear()
	parts.clear()
	civilians.clear()
	pending.clear()
	kills.clear()
	score.clear()
	provider = null
	phase = "opening"
	wave = 0

func begin():
	stop()
	provider = Maps.provider_for(game.mp.zombie_id)
	if not provider or game.arena_choice != provider.catalog_index: return
	provider.bind(game)
	# The streets have gone dark: you come in with your torch on (F still puts it out).
	if is_instance_valid(game.flashlight):
		game.flashlight.visible = true
	entries = provider.horde_entries()
	civilians = provider.conversion_points()
	rules = provider.tuning()
	cues = provider.audio_events()
	rng.seed = hash(game.mp.match_id) ^ provider.catalog_index
	scene = Node3D.new()
	scene.name = "ZombieApocalypse"
	add_child(scene)
	sound = Sound.new()
	sound.name = "Soundscape"
	scene.add_child(sound)
	sound.setup(self, rules.get("sound", {}))
	provider.dress(scene, game.arena_info.get("zombie_life"))
	for crowd in _crowds():
		crowd.stray_limit = 38.0
		crowd.run_speed = 5.2
	groan = AudioStreamPlayer3D.new()
	groan.bus = "Ambient"
	groan.max_distance = 52.
	groan.unit_size = 11.
	groan.stream = voice()
	scene.add_child(groan)
	scream = AudioStreamPlayer3D.new()
	scream.bus = "Ambient"
	scream.max_distance = 160.
	scream.unit_size = 16.
	scream.stream = shriek()
	scene.add_child(scream)
	overrun = false
	serial = 0
	elapsed = 0.
	surge_left = 0.
	send_wait = 0.
	spawn_wait = 0.
	phase = "opening"
	phase_left = OPENING
	wave = 0
	wave_total = 0
	wave_spawned = 0
	wave_killed = 0
	hunting = false
	converted_this_wave = 0
	kills.clear()
	score.clear()
	lives_total = LIVES + 2 * maxi(0, game.mp.fighters().size() - 1)
	lives_left = lives_total
	_fallen_base = _fallen_now()
	active = true
	build_graph()
	rally = _rally_point()
	_place_player()
	game._feedback("OUTBREAK — SURVIVE", 4.0, 3)
	if not game.mp.authority(): return
	_open_outbreak()

func _crowds() -> Array:
	var out := []
	if game == null or not is_instance_valid(game.arena_root): return out
	for crowd in game.get_tree().get_nodes_in_group("civilians"):
		if is_instance_valid(crowd) and game.arena_root.is_ancestor_of(crowd) and "stray_limit" in crowd:
			out.append(crowd)
	return out

func build_graph():
	graph.clear()
	routes.clear()
	parts.clear()
	nav = provider.navigation_data()
	for id in nav.nodes: graph[id] = []
	for e in nav.edges:
		if graph.has(e[0]) and graph.has(e[1]):
			graph[e[0]].append(e[1])
			graph[e[1]].append(e[0])
	var piece := 0
	for id in graph:
		if parts.has(id): continue
		var queue := [id]
		parts[id] = piece
		while not queue.is_empty():
			var c = queue.pop_back()
			for n in graph[c]:
				if not parts.has(n):
					parts[n] = piece
					queue.append(n)
		piece += 1
	# An entry is only any use if a zombie there can get onto the walking graph: a node near enough,
	# and nothing solid between the two. The rest are dropped, so nobody is brought in where they can
	# only stand.
	var space := get_world_3d().direct_space_state
	var kept: Array[Dictionary] = []
	for e in entries:
		e.node = Nav.nearest_node(nav.nodes, e.position) if not nav.nodes.is_empty() else null
		if e.node != null:
			var to: Vector3 = nav.nodes[e.node]
			if to.distance_to(e.position) > 22.0: continue
			var ray := PhysicsRayQueryParameters3D.create(e.position + Vector3.UP * 0.9, to + Vector3.UP * 0.9, 1)
			if not space.intersect_ray(ray).is_empty() and to.distance_to(e.position) > 4.0: continue
		kept.append(e)
	if not kept.is_empty(): entries = kept

# ---------------------------------------------------------------- scaling

func difficulty() -> int:
	return clampi(int(game.mp.difficulty), 0, 2)

func hp_scale() -> float:
	return 1.0 + minf(0.6, 0.05 * maxi(0, wave - 1))

func pace_scale() -> float:
	return 1.0 + minf(0.18, 0.02 * maxi(0, wave - 1))

func harm_scale() -> float:
	return [1.0, 1.15, 1.3][difficulty()]

func _players() -> Array:
	var out := []
	for id in game.mp.fighters():
		if _fighter_dead(id): continue
		var b = game.mp.body_of(id)
		if b: out.append(b)
	return out

func wave_size(n: int) -> int:
	var people: int = maxi(1, game.mp.fighters().size())
	var base := 8.0 + 5.0 * n + 0.55 * n * n
	var k: float = float(rules.get("scale", 1.0)) * (1.0 + 0.5 * (people - 1)) * [1.0, 1.3, 1.65][difficulty()]
	return maxi(4, roundi(base * k))

func alive_cap() -> int:
	var people: int = maxi(1, game.mp.fighters().size())
	return mini(64, int(rules.cap) + 4 * (people - 1))

func wave_left() -> int:
	return maxi(0, wave_total - wave_killed)

# ---------------------------------------------------------------- the opening

# Somewhere to make a stand: a spawn with many ways in and out, guns near it and room round it.
# Every machine works it out from the map alone, so a room agrees without being told.
func _rally_point() -> Vector3:
	var spawns: Array = game.arena_info.get("spawn_points", [])
	if spawns.is_empty(): return game.player.global_position
	var guns: Array = game.arena_info.get("weapon_spots", [])
	var best: Vector3 = spawns[0]
	var cost := -INF
	for s: Vector3 in spawns:
		var score_here := 0.0
		if not nav.nodes.is_empty():
			var n = Nav.nearest_node(nav.nodes, s)
			score_here += graph.get(n, []).size() * 3.0
			# Ways out: graph nodes within 30 m on distinct bearings.
			var bearings := {}
			for id in nav.nodes:
				var d: Vector3 = nav.nodes[id] - s
				if d.length() < 30.0 and d.length() > 6.0 and absf(d.y) < 4.0:
					bearings[int(round(atan2(d.z, d.x) / (PI / 4)))] = true
			score_here += bearings.size() * 4.0
		for g: Vector3 in guns:
			if g.distance_to(s) < 22.0: score_here += 3.0
		# Not out on the very edge of the map.
		score_here -= s.length() * 0.02
		if score_here > cost:
			cost = score_here
			best = s
	return best

func _place_player() -> void:
	if game.player == null: return
	var slot: int = maxi(0, game.mp.fighters().find(game.mp.me()))
	var offset := Vector3(1.6, 0, 0).rotated(Vector3.UP, slot * 1.3) * (0.0 if slot == 0 else 1.0)
	var at := rally + offset
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 4.0, 1))
	if not hit.is_empty(): at = hit.position + Vector3.UP * 0.1
	else: at = rally
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO

# The first sight of it: people being caught near you, a loose ring of the dead closing from several
# streets at once, and a few more asleep in the dark. Nothing nearer than 18 m, so the first bite is
# fifteen seconds of shambling away: time to look round, pick a gun and choose a way out.
func _open_outbreak() -> void:
	var near_people := []
	for i in civilians.size():
		var p = civilians[i].person
		if p.alive: near_people.append([p.global_position.distance_to(rally), i])
	near_people.sort()
	for k in mini(2, near_people.size()):
		if near_people[k][0] > 20.0: turn_civilian(near_people[k][1])
	wave = 1
	wave_total = wave_size(1)
	wave_spawned = 0
	wave_killed = 0
	var ring := mini(alive_cap() - actors.size(), maxi(6, roundi(wave_total * 0.6)))
	# First one on every side that has ground for it, so you are surrounded; then the rest anywhere round.
	var first := []
	for sector in 8:
		var spot = _spawn_spot(rally, 16.0, 40.0, sector, true, "", true)
		if spot != null: first.append(spot)
	for i in ring:
		var spot = first[i] if i < first.size() else _spawn_spot(rally, 18.0, 38.0, i % 8, true)
		if spot == null: continue
		var a = create(serial + 1, spot, "shambler", "wave")
		wave_spawned += 1
		a.state = "WANDER"
		a.goal = rally + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
		a.memory = 3.0
	for i in int(rules.get("ambient", 4)):
		var spot = _spawn_spot(rally, 30.0, 90.0, i, false, "interior")
		if spot == null: break
		var a = create(serial + 1, spot, "shambler" if i % 3 else "crawler", "ambient")
		a.state = "DORMANT"
	phase = "opening"
	phase_left = OPENING

# ---------------------------------------------------------------- spawning

func turn_civilian(i):
	if i < 0 or i >= civilians.size() or i in conversions: return
	var p = civilians[i].person
	if not is_instance_valid(p): return
	# A person may be alive (bitten in the opening) or lying dead (killed by the dead).
	var crowd = p.crowd
	if p.alive:
		crowd.infect(p)
	else:
		crowd.converted[p.number] = true
		p.visible = false
		p.collision_layer = 0
	conversions.append(i)
	if game.mp.authority() and actors.size() < alive_cap() + 8:
		var a = create(serial + 1, p.global_position, "runner" if i % 4 == 0 else "shambler", "converted")
		a.state = "RISE"
		a.windup = 1.5
		a._play("scream", 1.0, 0.05, true)
		if game.riding and game.riding.gore: game.riding.gore.death(p.global_position + Vector3.UP, Vector3.UP)

# Whether ground at `p` joins the walking graph the players stand on: a node near it, and that node in
# the same connected piece as the node nearest the first living player.
func reachable(p: Vector3) -> bool:
	if nav.nodes.is_empty(): return true
	var node = Nav.nearest_node(nav.nodes, p)
	if node == null or (nav.nodes[node] as Vector3).distance_to(p) > 24.0: return false
	var players := _players()
	if players.is_empty(): return true
	return parts.get(node, -1) == parts.get(Nav.nearest_node(nav.nodes, players[0].global_position), -2)

func create(id, p, kind := "shambler", tag := "wave"):
	var a = Actor.new()
	scene.add_child(a)
	a.setup(self, id, p, kind, tag)
	a.rotation.y = rng.randf() * TAU if game.mp.authority() else 0.0
	actors[id] = a
	serial = maxi(serial, id)
	return a

# A place to bring a zombie in for `focus`: between `near` and `far` from it, walkable, joined to the
# focus by the walking graph, not in anyone's view (unless `allow_seen` and it is far), not on top of
# another zombie. `sector` (0-7, by bearing round the focus) is preferred, so a wave comes from all
# round. `zone` prefers entries of that kind (interior, street, underground...).
func _spawn_spot(focus: Vector3, near: float, far: float, sector: int, allow_seen: bool, zone := "", strict := false):
	if entries.is_empty(): return null
	var piece = parts.get(Nav.nearest_node(nav.nodes, focus), -1) if not nav.nodes.is_empty() else -1
	var best = null
	var cost := INF
	for e in entries:
		var at: Vector3 = e.position
		var gap := at.distance_to(focus)
		if gap < near or gap > far * 1.6: continue
		if absf(at.y - focus.y) > maxf(9.0, gap * 0.5): continue
		if piece != -1 and e.node != null and parts.get(e.node, -2) != piece: continue
		var too_close := false
		for b in _players():
			if b.global_position.distance_to(at) < near * 0.8: too_close = true
		if too_close: continue
		var seen := _seen_from_player(at)
		if seen and not (allow_seen and gap > 26.0): continue
		var bearing := posmod(int(round(atan2(at.z - focus.z, at.x - focus.x) / (PI / 4))), 8)
		if strict and bearing != sector: continue
		var score_here := absf(gap - (near + far) * 0.5) + rng.randf() * 10.0
		score_here += 0.0 if bearing == sector else 18.0 + 4.0 * mini(posmod(bearing - sector, 8), posmod(sector - bearing, 8))
		if gap > far: score_here += (gap - far) * 2.0
		if seen: score_here += 30.0
		if zone != "" and str(e.get("zone", "")) != zone: score_here += 25.0
		score_here += float(used.get(e.position, 0)) * 6.0
		if score_here < cost:
			cost = score_here
			best = e
	if best == null: return null
	used[best.position] = int(used.get(best.position, 0)) + 1
	# A little apart from whoever came in here last.
	var space := get_world_3d().direct_space_state
	for tries in 4:
		var at: Vector3 = best.position + Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.4, 1.4))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 3.0, 1))
		if hit.is_empty(): continue
		var free := true
		for a in actors.values():
			if a.alive and a.position.distance_to(hit.position) < 1.0: free = false
		if free: return hit.position + Vector3.UP * 0.05
	return best.position + Vector3.UP * 0.2

# A spawn that would pop into sight breaks the illusion: skip entries a player can see.
func _seen_from_player(at: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for id in game.mp.fighters():
		var body = game.mp.body_of(id)
		if body == null: continue
		var cam = game.camera if id == game.mp.me() else null
		var forward: Vector3
		if cam: forward = -cam.global_transform.basis.z
		else: forward = -body.global_transform.basis.z
		forward.y = 0
		if forward.length_squared() < 0.01: continue
		forward = forward.normalized()
		var to = at - body.global_position
		to.y = 0
		var gap = to.length()
		if gap < 60. and forward.dot(to.normalized()) > 0.35:
			var eye: Vector3 = body.global_position + Vector3.UP * 1.6
			var ray := PhysicsRayQueryParameters3D.create(eye, at + Vector3.UP * 1.2, 1)
			if space.intersect_ray(ray).is_empty(): return true
	return false

# The next zombie of the wave, for one of the players in turn, from the side that has had fewest.
func spawn():
	var players := _players()
	if players.is_empty() or wave_spawned >= wave_total: return
	var focus: Node3D = players[serial % players.size()]
	var sector := 0
	var fewest := INF
	for s in 8:
		var c := float(_sector_count.get(s, 0)) + rng.randf() * 0.5
		if c < fewest:
			fewest = c
			sector = s
	var spot = _spawn_spot(focus.global_position, float(rules.get("near", 24.0)), float(rules.get("far", 62.0)), sector, false)
	if spot == null:
		spot = _spawn_spot(focus.global_position, 16.0, 90.0, sector, true)
	if spot == null: return
	_sector_count[sector] = int(_sector_count.get(sector, 0)) + 1
	# A wave comes in knots: two to five from the same side together.
	var knot := 1 + rng.randi_range(0, 2 + mini(2, wave / 3))
	for k in knot:
		if wave_spawned >= wave_total or actors.size() >= alive_cap(): break
		var at: Vector3 = spot + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6)) * float(k > 0)
		var a = create(serial + 1, at, Kinds.pick(wave, rng.randf()), "wave")
		wave_spawned += 1
		a.hear(focus.global_position, INF)

# A wave zombie that has not got any closer for a long while, out of everyone's sight, or that is far
# from everyone, comes back in somewhere the players will meet it.
func _relocate(a) -> void:
	var players := _players()
	if players.is_empty(): return
	var focus: Node3D = players[a.number % players.size()]
	var spot = _spawn_spot(focus.global_position, 20.0, 50.0, a.number % 8, false)
	if spot == null: return
	a.position = spot
	a.velocity = Vector3.ZERO
	a.progress = 0.0
	a.best_gap = INF
	a.hear(focus.global_position, INF)

func safe_spawn(id: int):
	var spawns: Array = game.arena_info.get("spawn_points", [])
	if spawns.is_empty() or actors.is_empty(): return null
	var best = null
	var margin := -INF
	for s: Vector3 in spawns:
		var nearest := INF
		for a in actors.values():
			if a.alive: nearest = minf(nearest, a.position.distance_to(s))
		var others := 0.0
		for b in _players():
			if game.mp.id_of(b) != id: others += maxf(0.0, 60.0 - b.global_position.distance_to(s)) * 0.3
		if minf(nearest, 45.0) + others > margin:
			margin = minf(nearest, 45.0) + others
			best = s
	return best

# ---------------------------------------------------------------- senses and harm

func survivors():
	for id in game.mp.fighters():
		if not _fighter_dead(id): return true
	return civilians.any(func(c): return c.person.alive)

# The outbreak is lost when nobody is left standing, or the lives are spent.
func lost() -> bool:
	return not survivors() or lives_left < 0

func _fighter_dead(id: int) -> bool:
	var body = game.mp.body_of(id)
	if body == null: return true
	if id == game.mp.me(): return game.health <= 0
	return body.get_meta("health", 100) <= 0

func _fallen_now() -> int:
	var n := 0
	for id in game.mp.fallen:
		if int(id) < game.mp.FIRST_BOT: n += int(game.mp.fallen[id])
	return n

func line(a, b):
	var ray = PhysicsRayQueryParameters3D.create(a + Vector3.UP, b + Vector3.UP, 1, game.mp.bodies().map(func(body): return body.get_rid()))
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func hop(p, goal):
	if graph.is_empty() or line(p, goal): return goal
	var a = Nav.nearest_node(nav.nodes, p)
	var b = Nav.nearest_node(nav.nodes, goal)
	if a == b or not graph.has(a) or not graph.has(b): return goal
	if not routes.has(b):
		var path = {b: b}
		var queue = [b]
		var index = 0
		while index < queue.size():
			var current = queue[index]
			index += 1
			for n in graph[current]:
				if not path.has(n):
					path[n] = current
					queue.append(n)
		if routes.size() >= 32: routes.clear()
		routes[b] = path
	var step = routes[b].get(a, a)
	# Already at its node: head for the one after, so it never stalls on a corner.
	if nav.nodes[step].distance_to(p) < 1.2 and routes[b].has(step): step = routes[b][step]
	return nav.nodes[step]

# Who `a` goes for: the nearest player it can sense, or a person much nearer than any player.
func prey(a):
	var target = null
	var reach: float = float(a.kind.sense) + minf(40.0, wave * 3.0)
	if hunting and a.origin == "wave": reach = INF
	var gap := reach
	for b in _players():
		var d: float = a.position.distance_to(b.global_position)
		if d < gap:
			gap = d
			target = b
	var people_reach := minf(14.0, gap * 0.6) if target != null else 16.0
	for c in civilians:
		var p = c.person
		if not p.alive or not p.visible: continue
		var d: float = a.position.distance_to(p.global_position)
		if d < people_reach:
			people_reach = d
			target = p
	return target

func victim_id(target) -> int:
	if target.has_method("civilian_hurt"):
		for i in civilians.size():
			if civilians[i].person == target: return -i - 1
		return 0
	return game.mp.id_of(target)

func bite(a, id, damage := 24, shove := 0.0):
	if id < 0:
		var i: int = -id - 1
		if i >= civilians.size(): return
		var p = civilians[i].person
		if p.alive and p.global_position.distance_to(a.position) < 2.6 and line(a.position, p.global_position):
			p.civilian_hurt(damage, a.position)
			if not p.alive and converted_this_wave < CONVERT_PER_WAVE:
				pending.append({"index": i, "left": 5.0 + (i % 5) * 0.8})
	elif id > 0 and not _fighter_dead(id):
		var b = game.mp.body_of(id)
		if b and b.global_position.distance_to(a.position) < float(a.kind.attack.reach) + 0.9 and line(a.position, b.global_position):
			game.mp.hurt(0, b, damage, a.position, true, false)
			if shove > 0.0 and id == game.mp.me():
				var away: Vector3 = b.global_position - a.position
				away.y = 0.0
				game.player.velocity += away.normalized() * shove + Vector3.UP * 3.0

func died(a, head := false) -> void:
	if not game.mp.authority(): return
	if a.origin == "wave": wave_killed += 1
	var by: int = a.credit
	if by != 0:
		kills[by] = int(kills.get(by, 0)) + 1
		score[by] = int(score.get(by, 0)) + roundi(POINTS.get(a.kind_name, 10) * (1.5 if head else 1.0))

func screamed(a) -> void:
	if scream and _scream_wait <= 0.0:
		_scream_wait = 2.0
		scream.position = a.position + Vector3.UP * 1.6
		scream.pitch_scale = 0.55 + 0.1 * (a.number % 4)
		scream.play()
	report_noise(a.position, 18.0)

func keep_corpse(body: Node) -> void:
	corpses.append(body)
	while corpses.size() > CORPSES:
		var old = corpses.pop_front()
		if is_instance_valid(old): old.queue_free()

func wander_goal(a) -> Vector3:
	if entries.is_empty(): return a.position
	return entries[(a.number + int(elapsed / 8)) % entries.size()].route

# Keep a crowd from walking through itself: a push away from neighbours closer than a shoulder.
func separation(a) -> Vector3:
	var key := Vector2i(floori(a.position.x / 3.0), floori(a.position.z / 3.0))
	var push := Vector3.ZERO
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for other in _grid.get(key + Vector2i(dx, dz), []):
				if other == a or not is_instance_valid(other) or not other.alive: continue
				var d: Vector3 = a.position - other.position
				d.y = 0.0
				var gap := d.length()
				var room: float = float(a.kind.radius) + float(other.kind.radius) + 0.25
				if gap < room and gap > 0.001:
					push += d / gap * (room - gap) / room
	return push.limit_length(1.0)

func _rebuild_grid() -> void:
	_grid.clear()
	for a in actors.values():
		if not a.alive: continue
		var key := Vector2i(floori(a.position.x / 3.0), floori(a.position.z / 3.0))
		if not _grid.has(key): _grid[key] = []
		_grid[key].append(a)

func voice():
	var clip = AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	var data = PackedByteArray()
	data.resize(64000)
	var noise = RandomNumberGenerator.new()
	noise.seed = 108
	var pressure = 0.
	for i in 32000:
		var t = i / 16000.
		var angle = t * 490. + 14. * sin(t * 4) + .6 * sin(t * 73)
		pressure = .87 * pressure + .13 * noise.randf_range(-1, 1)
		var throat = sin(angle) + .5 * sin(angle * 2.01) + .24 * sin(angle * 4.08)
		data.encode_s16(i * 2, int(9300 * sin(PI * t / 2) * (throat * (.75 + pressure) + pressure)))
	clip.data = data
	return clip

# A distant human scream: a rising, breaking wail on top of breathy noise.
func shriek():
	var clip = AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 16000
	var data = PackedByteArray()
	data.resize(48000)
	var noise = RandomNumberGenerator.new()
	noise.seed = 211
	var pressure = 0.
	for i in 24000:
		var t = i / 16000.
		var rise = 1. + t * 1.4
		var pitch = 340. * rise + 60. * sin(t * 22)
		pressure = .9 * pressure + .1 * noise.randf_range(-1, 1)
		var v = sin(t * pitch * TAU) + .4 * sin(t * pitch * 2.02 * TAU)
		var env = sin(PI * minf(1., t / 1.5)) * pow(1. - minf(1., t / 1.5), 1.5)
		data.encode_s16(i * 2, int(6500 * env * (v * .6 + pressure * .5)))
	clip.data = data
	return clip

func report_noise(p, r):
	if active and game.mp.authority():
		for a in actors.values(): a.hear(p, r)

func splash(p, r, damage):
	report_noise(p, 135)
	for a in actors.values():
		var gap = a.position.distance_to(p)
		if gap < r: a.civilian_hurt(int(damage * (1. - gap / r)), p)

# ---------------------------------------------------------------- the loop

func _physics_process(dt):
	if not active or game.mp.match_over or game.warming or (game.game_state != "playing" and not (game.mp.connected() and game.game_state == "paused")): return
	tick(dt)

func tick(dt):
	elapsed += dt
	_panic_wait -= dt
	_scream_wait -= dt
	_grid_wait -= dt
	if _grid_wait <= 0.0:
		_grid_wait = 0.2
		_rebuild_grid()
	if _panic_wait <= 0.0:
		_panic_wait = 0.5
		_panic_people()
	if sound: sound.tick(dt)
	if not game.mp.authority():
		# A client only animates what the host already sent; no thinking.
		for id in actors.keys():
			var a = actors[id]
			a.step(dt)
			if not a.alive and a.model == null:
				actors.erase(id)
				a.queue_free()
		return
	_groans()
	if graph.is_empty(): build_graph()
	_run_waves(dt)
	for p in pending.duplicate():
		p.left -= dt
		if p.left <= 0.0:
			pending.erase(p)
			if _converted_alive() < MAX_CONVERTED and converted_this_wave < CONVERT_PER_WAVE:
				converted_this_wave += 1
				turn_civilian(p.index)
	for id in actors.keys():
		var a = actors[id]
		a.step(dt)
		if a.alive:
			a.progress += dt
			_watch(a, dt)
		elif a.model == null:
			actors.erase(id)
			a.queue_free()
	lives_left = lives_total - (_fallen_now() - _fallen_base)
	if lost():
		game._check_end()
		return
	send_wait -= dt
	if game.mp.connected() and send_wait <= 0:
		send_wait = .05
		game.mp.send(snapshot())

func _converted_alive() -> int:
	var n := 0
	for a in actors.values():
		if a.alive and a.origin == "converted": n += 1
	return n

func _watch(a, dt) -> void:
	if a.origin != "wave": return
	var nearest := INF
	for b in _players():
		nearest = minf(nearest, a.position.distance_to(b.global_position))
	if nearest == INF: return
	var stuck: bool = a.progress > 14.0 and nearest > 18.0
	var lost_far: bool = nearest > float(rules.get("far", 62.0)) * 1.8
	if (stuck or lost_far) and not _seen_from_player(a.position):
		_relocate(a)

func _run_waves(dt) -> void:
	phase_left -= dt
	match phase:
		"opening":
			if phase_left <= 0.0:
				phase = "wave"
				wave_clock = 0.0
				_announce_wave()
		"wave":
			wave_clock += dt
			surge_left = 1.0 if wave_spawned < wave_total else 0.0
			spawn_wait -= dt
			if wave_spawned < wave_total and actors.size() < alive_cap() and spawn_wait <= 0.0:
				spawn_wait = maxf(0.35, 1.6 - wave * 0.08)
				spawn()
			# The last of a wave stop wandering and come for you.
			hunting = wave_spawned >= wave_total and wave_left() <= maxi(4, wave_total / 8)
			if hunting and int(wave_clock) % 3 == 0:
				var players := _players()
				for a in actors.values():
					if a.alive and a.origin == "wave" and not players.is_empty() and a.state in ["WANDER", "DORMANT"]:
						a.hear(players[a.number % players.size()].global_position, INF)
			if wave_left() <= 0:
				_end_wave()
		"prep":
			surge_left = 0.0
			if phase_left <= 0.0:
				wave += 1
				wave_total = wave_size(wave)
				wave_spawned = 0
				wave_killed = 0
				wave_clock = 0.0
				converted_this_wave = 0
				_sector_count.clear()
				used.clear()
				phase = "wave"
				_announce_wave()

func _announce_wave() -> void:
	var from := ""
	var zones := {}
	for e in entries:
		zones[str(e.get("zone", ""))] = int(zones.get(str(e.get("zone", "")), 0)) + 1
	var line_text := "WAVE %d" % wave
	var said: Array = rules.get("calls", [])
	if not said.is_empty(): from = said[(wave - 1) % said.size()]
	game._feedback(line_text + ("  —  " + from if from != "" else ""), 3.5, 3)
	if sound: sound.wave_starts(wave)
	if not entries.is_empty() and not cues.is_empty(): game._play_cue_3d(cues[0].cue, entries.front().position)

func _end_wave() -> void:
	phase = "prep"
	phase_left = PREP
	hunting = false
	game._feedback("WAVE %d SURVIVED  —  RESUPPLY" % wave, 3.5, 3)
	if sound: sound.wave_ends(wave)
	# Whoever is left of the ambient and the risen, far off and unseen, is put away.
	for id in actors.keys():
		var a = actors[id]
		if not a.alive: continue
		var nearest := INF
		for b in _players():
			nearest = minf(nearest, a.position.distance_to(b.global_position))
		if nearest > 70.0 and not _seen_from_player(a.position):
			a.queue_free()
			actors.erase(id)
	supply_drop()

# ---------------------------------------------------------------- supplies

# Between waves a health pack (and every other wave a gun) is put down a short walk from you. Pickups
# are each machine's own, so every player gets their own drop and nothing is sent.
func supply_drop() -> void:
	if game.player == null or nav.nodes.is_empty(): return
	var me: Vector3 = game.player.global_position
	var picks := []
	for id in nav.nodes:
		var p: Vector3 = nav.nodes[id]
		var d := p.distance_to(me)
		if d > 7.0 and d < 26.0 and absf(p.y - me.y) < 3.0: picks.append(p)
	if picks.is_empty(): return
	picks.sort_custom(func(a, b): return a.distance_to(me) < b.distance_to(me))
	var specs := [{"pos": picks[0] + Vector3.UP * 0.9, "kind": "health", "fixed": true}]
	if wave % 2 == 0 and picks.size() > 2:
		var guns: Array = rules.get("drop_guns", ["shotgun", "launcher", "flame", "sniper"])
		specs.append({"pos": picks[picks.size() / 2] + Vector3.UP * 0.9, "kind": guns[(wave / 2) % guns.size()], "fixed": true})
	var before: int = game.pickup_nodes.size()
	game._spawn_pickups(specs)
	for i in range(before, game.pickup_nodes.size()):
		drops.append(game.pickup_nodes[i])

func _clear_drops() -> void:
	if game == null: return
	for node in drops:
		if not is_instance_valid(node): continue
		var i: int = game.pickup_nodes.find(node)
		if i >= 0: game.pickup_nodes.remove_at(i)
		for k in range(game.pickups.size() - 1, -1, -1):
			if game.pickups[k].node == node: game.pickups.remove_at(k)
		node.queue_free()
	drops.clear()

# ---------------------------------------------------------------- the people

# Anyone with the dead close by runs, and screams; the dead nearest them notice.
func _panic_people() -> void:
	if civilians.is_empty() or actors.is_empty(): return
	for c in civilians:
		var p = c.person
		if not p.alive or not p.visible: continue
		var at: Vector3 = p.global_position
		var key := Vector2i(floori(at.x / 3.0), floori(at.z / 3.0))
		var threat = null
		for dx in range(-4, 5):
			for dz in range(-4, 5):
				for a in _grid.get(key + Vector2i(dx, dz), []):
					if is_instance_valid(a) and a.alive and a.state != "DORMANT" and a.position.distance_to(at) < 12.0:
						threat = a
						break
				if threat: break
			if threat: break
		if threat == null: continue
		if p.crowd.panic(p, threat.position) and _scream_wait <= 0.0 and scream:
			_scream_wait = 2.5
			scream.position = at + Vector3.UP * 1.6
			scream.pitch_scale = 0.9 + 0.3 * ((p.number * 37) % 10) / 10.0
			scream.play()

func _groans() -> void:
	if not (int(elapsed / 4.) != int((elapsed - get_physics_process_delta_time()) / 4.)) or actors.is_empty() or groan == null: return
	var nearest = null
	for a in actors.values():
		if a.alive and (nearest == null or a.position.distance_to(game.player.position) < nearest.position.distance_to(game.player.position)): nearest = a
	if nearest == null: return
	groan.position = nearest.position + Vector3.UP
	groan.pitch_scale = .8 + .15 * (nearest.number % 4) + (0.25 if nearest.kind_name == "runner" else -0.2 if nearest.kind_name == "brute" else 0.0)
	groan.play()

# ---------------------------------------------------------------- the wire

func snapshot():
	var rows = []
	for a in actors.values():
		if not a.alive: continue
		var p = a.position
		rows.append([a.number, roundi(p.x * 100), roundi(p.y * 100), roundi(p.z * 100), roundi(a.rotation.y * 100), roundi(a.health), a.code(), Kinds.KINDS.keys().find(a.kind_name), ORIGINS.find(a.origin)])
	var board := {}
	for id in kills: board[str(id)] = [kills[id], int(score.get(id, 0))]
	return {"t": "ia", "za": rows, "mid": game.mp.match_id, "zc": conversions, "clock": elapsed, "surge": surge_left,
		"zw": [PHASES.find(phase), wave, wave_left(), roundi(phase_left * 10), lives_left, lives_total], "zk": board}

func request(id, damage, head):
	game.mp.send({"t": "ih", "za": id, "d": damage, "h": head, "to": game.mp.host_id, "mid": game.mp.match_id})

func receive(m, from):
	if not active or game.mp.match_over or int(m.get("mid", -1)) != game.mp.match_id: return
	if game.mp.authority():
		if m.t != "ih" or not game.mp.peers.has(from) or not game.mp.peers[from].playing: return
		var id = int(m.za)
		if actors.has(id) and m.has("d") and m.has("h"):
			var body = game.mp.body_of(from)
			actors[id].credit = from
			actors[id].civilian_hurt(clampi(int(m.d), 0, 300), body.global_position if body else actors[id].position, bool(m.h))
		return
	if from != game.mp.host_id or m.t != "ia": return
	elapsed = m.clock
	surge_left = m.surge
	if m.has("zw"):
		var w: Array = m.zw
		var was := wave
		phase = PHASES[clampi(int(w[0]), 0, 2)]
		wave = int(w[1])
		wave_total = int(w[2])
		wave_killed = 0
		phase_left = float(w[3]) * 0.1
		lives_left = int(w[4])
		lives_total = int(w[5])
		if wave != was and was != 0 and phase == "wave":
			_announce_wave()
		if phase == "prep" and was == wave and drops.is_empty() and phase_left > PREP - 1.0:
			supply_drop()
	if m.has("zk"):
		kills.clear()
		score.clear()
		for key in m.zk:
			kills[int(key)] = int(m.zk[key][0])
			score[int(key)] = int(m.zk[key][1])
	for i in m.zc: turn_civilian(int(i))
	var seen = {}
	for row in m.za:
		var id = int(row[0])
		seen[id] = true
		var p = Vector3(row[1], row[2], row[3]) * .01
		var kind_name: String = Kinds.KINDS.keys()[clampi(int(row[7]), 0, Kinds.KINDS.size() - 1)] if row.size() > 7 else "shambler"
		var a = actors[id] if actors.has(id) else create(id, p, kind_name, ORIGINS[clampi(int(row[8]), 0, 2)] if row.size() > 8 else "wave")
		if not a.alive: continue
		a.net = p
		a.rotation.y = row[4] * .01
		a.health = row[5]
		var st = row[6]
		a.state = Actor.STATES[clampi(int(st), 0, Actor.STATES.size() - 1)] if st is float or st is int else str(st)
	for id in actors.keys():
		if not seen.has(id) and actors[id].alive:
			actors[id].die()
