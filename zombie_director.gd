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

const Rally := preload("res://swarm/rally.gd")
const Maps = preload("zombie_maps.gd")
const Actor = preload("zombie_actor.gd")
const Feral := preload("res://zombie/feral.gd")
const Supper := preload("res://swarm/supper.gd")
var supper: Supper
var charger: Feral
var charge_wait := 0.0
var herd_sent := 0
const Kinds = preload("res://zombie/kinds.gd")
const Sound = preload("res://zombie/soundscape.gd")
const Nav = preload("arena_navigation.gd")
const Voices = preload("res://zombie/voices.gd")
const Anatomy = preload("res://zombie/anatomy.gd")
const Score = preload("res://zombie/score.gd")
const Haunt = preload("res://zombie/haunt.gd")
const Objective = preload("res://zombie/objective.gd")
const Chart = preload("res://zombie/survival_map.gd")
const Population = preload("res://swarm/population.gd")
const Loot = preload("res://swarm/loot.gd")
const Armoury = preload("res://swarm/armoury.gd")

const OPENING := 6.0         # seconds before the first wave's main body arrives
const PREP := 25.0           # seconds between waves on a middling map
var prep := PREP             # this map's
var readied := false         # in a room: this machine has said it is ready
const MAX_CONVERTED := 10    # risen people alive at once
const CONVERT_PER_WAVE := 12
const CORPSES := 40          # zombie bodies kept lying about
const POINTS := {"shambler": 10, "runner": 15, "crawler": 12, "brute": 60, "burning": 20, "wretch": 18, "bloater": 50, "armoured": 35, "kid": 25, "giant": 120}
const PHASES := ["opening", "wave", "prep", "explore"]
var county: RefCounted
const ORIGINS := ["wave", "ambient", "converted"]
const LIVES := 3
const LIMBS := 60            # pieces lying about
const GUN_WAIT := 40.0       # a gun taken in an outbreak is not back for a while
const DOWN := 30.0           # seconds on the ground before you are gone, if somebody is left to reach you
const RAISE := 3.5           # and how long it takes them
const SURVIVORS := 26        # how many of a city's people are still about
const HUNT_LIMIT := 30.0     # the last few get this long to arrive before they are brought round
const BRING_AGAIN := 8.0     # and again this often until they have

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
var wave_giants := 0         # giants already sent this wave, so the rare one stays rare
var send_wait := 0.0
var serial := 0
var scene: Node3D
var groan: AudioStreamPlayer3D
var scream: AudioStreamPlayer3D
var sound
var _models: Dictionary[String, PackedScene] = {}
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
const EMPTY_CELL := []
var _grid := {}
var _grid_wait := 0.0
var _sector_count := {}
var voices
var stars := []              # AStar3D per temper: the same graph, each with its own idea of the short way
var star_id := {}            # nav node -> point id
const FOOTHOLD_RANGE := 40.0
var _foot_cells := {}
var star_node := []          # point id -> nav node
var mood := ""               # the wave's lean (Kinds.MOODS)
var limbs := []              # [{node, v, spin, rest, low}]
var caches := []             # health and ammunition put about the map; restocked between waves
var strain := 0.0            # how hard pressed the players are, 0..1
var relief := 0.0            # seconds of let-up left
var _last_health := 100
var _anchor := Vector3.INF   # where the players have settled, and for how long
var camped := 0.0
var _engine_wait := 0.0
var hunt_clock := 0.0
var surge := 3               # groups still to come in this surge
var _sides := []             # and the bearings they come from
var music                    # the layered score (zombie/score.gd)
var haunt                    # what happens when nothing is attacking you
var task                     # the wave's errand
var chart                    # the survival map
var down := false            # this player, on the ground
var down_left := 0.0
var raise := 0.0
var helping := 0             # who this player is getting back up
var grace := 0.0
var _task_wave := 0
var _crowd := {}             # 16 m cells of the living, for prey()
var _bodies := []            # what a line of sight passes through
var _turn := 0
var _away := []              # the people put away for the outbreak: [person, hours, fair]
var _ease := 1.0
var _supplied := 0           # a client: the wave its drop was put down for
var loot                     # what the dead leave behind (swarm/loot.gd)
var armoury                  # the guns and supplies laid out round the stand (swarm/armoury.gd)

func start(id):
	if not id in Maps.enabled_ids(): return
	game.mp.zombie = true
	game.mp.zombie_id = id
	await game._start_match()
	if not active and not game.mp.connected(): game.mp.zombie = false

func stop():
	county = null
	if active and is_instance_valid(game.flashlight):
		game.flashlight.visible = false
	active = false
	_partial.clear()
	supper = null
	charger = null
	charge_wait = 0.0
	herd_sent = 0
	if provider and provider.has_method("cleanup"): provider.cleanup()
	for crowd in _crowds():
		crowd.stray_limit = 14.0
		crowd.run_speed = 4.5
	_crowd_back()
	_clear_drops()
	if loot: loot.clear()
	loot = null
	if armoury: armoury.clear()
	armoury = null
	for body in corpses:
		if is_instance_valid(body): body.queue_free()
	corpses.clear()
	limbs.clear()
	caches.clear()
	voices = null
	stars.clear()
	star_id.clear()
	star_node.clear()
	_foot_cells.clear()
	if is_instance_valid(chart):
		chart.queue_free()
		if is_instance_valid(game.notice_plate): game.notice_plate.position.y = 78.0
	chart = null
	music = null
	haunt = null
	task = null
	if down: _stand_up()
	helping = 0
	grace = 0.0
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
	_models.clear()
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
	loot = Loot.new(game)
	armoury = Armoury.new(game)
	prep = Rally.rest_time(game, PREP)
	readied = false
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
	if game.arena_choice in [MapCatalog.Z_HOG, MapCatalog.BAYOU]:
		var live = game.arena_root.find_child("Live", true, false)
		if live:
			supper = Supper.new()
			scene.add_child(supper)
			supper.build(live.halo, game.arena_choice == MapCatalog.Z_HOG, game.settings.effects > 0)
	for crowd in _crowds():
		crowd.stray_limit = 38.0
		crowd.run_speed = 5.2
	groan = AudioStreamPlayer3D.new()
	groan.bus = "Ambient"
	groan.max_distance = 52.
	groan.unit_size = 11.
	groan.stream = voice()
	groan.pitch_scale = Voices.DEEP
	scene.add_child(groan)
	scream = AudioStreamPlayer3D.new()
	scream.bus = "Ambient"
	scream.max_distance = 160.
	scream.unit_size = 16.
	scream.stream = shriek()
	scene.add_child(scream)
	voices = Voices.new()
	scene.add_child(voices)
	music = Score.new()
	scene.add_child(music)
	music.setup(self)
	haunt = Haunt.new()
	scene.add_child(haunt)
	haunt.setup(self, provider.dressing)
	task = Objective.new()
	scene.add_child(task)
	task.setup(self, provider.dressing)
	_task_wave = 0
	for id in game.mp.peers: game.mp.peers[id].down = false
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
	wave_giants = 0
	wave_killed = 0
	hunting = false
	mood = ""
	strain = 0.0
	relief = 0.0
	camped = 0.0
	_anchor = Vector3.INF
	converted_this_wave = 0
	kills.clear()
	score.clear()
	lives_total = LIVES + 2 * maxi(0, game.mp.fighters().size() - 1)
	lives_left = lives_total
	_fallen_base = _fallen_now()
	active = true
	build_graph()
	rally = _rally_point()
	if preload("res://zombie/profiles.gd").explored(game.arena_choice):
		county = preload("res://zombie/county_population.gd").new()
		phase = "explore"
		phase_left = 0.0
	else:
		_thin_crowd()
	chart = Chart.new()
	game.hud_ui.add_child(chart)
	chart.setup(self)
	_place_player()
	if county:
		county.setup(self)
		game._feedback("UNION SQUARE   /   THE LAST PEOPLE DOWNTOWN" if game.arena_choice == MapCatalog.METRO else "DOWNTOWN   /   COUNTY LINE TO THE NORTH", 4.0, 3)
		return
	game._feedback("OUTBREAK — SURVIVE", 4.0, 3)
	if not game.mp.authority(): return
	_open_outbreak()

# Most of the city has already fled or fallen: a handful of the living are left, some near the rally
# point and the rest scattered. The others are only put away, and come back when the mode ends.
# Worked out from the map alone, because a room names people by their place in `civilians`.
func _thin_crowd() -> void:
	var rows := []
	for i in civilians.size(): rows.append([civilians[i].position.distance_to(rally), i])
	rows.sort()
	var keep := {}
	for k in mini(9, rows.size()): keep[rows[k][1]] = true
	var every := maxi(1, ceili((rows.size() - 9) / float(SURVIVORS - 9)))
	for k in range(9, rows.size(), every): keep[rows[k][1]] = true
	var left := {}
	var kept := []
	for i in civilians.size():
		if keep.has(i):
			kept.append(civilians[i])
			left[civilians[i].person] = true
	civilians = kept
	for crowd in _crowds():
		for p in crowd.people:
			if left.has(p) or not p.present: continue
			_away.append([p, p.hours, p.fair])
			p.hours = Vector2.ZERO
			p.fair = false
			p.present = false
			p.visible = false
			p.collision_layer = 0

func _crowd_back() -> void:
	for row in _away:
		if not is_instance_valid(row[0]): continue
		row[0].hours = row[1]
		row[0].fair = row[2]
		row[0].present = true
	_away.clear()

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
		if e[0] != e[1] and graph.has(e[0]) and graph.has(e[1]):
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
		if e.get("node") == null: e.node = Nav.nearest_node(nav.nodes, e.position) if not nav.nodes.is_empty() else null
		if e.node != null:
			var to: Vector3 = nav.nodes[e.node]
			if to.distance_to(e.position) > 22.0: continue
			var ray := PhysicsRayQueryParameters3D.create(e.position + Vector3.UP * 0.9, to + Vector3.UP * 0.9, 1)
			if not space.intersect_ray(ray).is_empty() and to.distance_to(e.position) > 4.0: continue
		kept.append(e)
	if not kept.is_empty(): entries = kept
	_build_stars()

# Three tempers: the same graph with each node's cost a little different, so a crowd splits over the
# streets rather than filing down one.
func _build_stars() -> void:
	stars.clear()
	star_id.clear()
	star_node.clear()
	_foot_cells.clear()
	for id in nav.nodes:
		star_id[id] = star_node.size()
		star_node.append(id)
		var cell := _foot_cell(nav.nodes[id])
		if not _foot_cells.has(cell): _foot_cells[cell] = []
		_foot_cells[cell].append(id)
	for temper in 3:
		var star := AStar3D.new()
		star.reserve_space(maxi(1, star_node.size()))
		for i in star_node.size():
			star.add_point(i, nav.nodes[star_node[i]], 1.0 + (0.0 if temper == 0 else float(hash([i, temper]) % 100) / 70.0))
		for id in graph:
			for other in graph[id]:
				if star_id[id] < star_id[other]: star.connect_points(star_id[id], star_id[other])
		stars.append(star)

# ---------------------------------------------------------------- scaling

func difficulty() -> int:
	return clampi(int(game.mp.difficulty), 0, 2)

# Health hardly grows: later waves are harder by who comes, how many and from where.
func hp_scale() -> float:
	return 1.0 + minf(0.25, 0.02 * maxi(0, wave - 1))

func pace_scale() -> float:
	return (1.0 + minf(0.25, 0.025 * maxi(0, wave - 1))) * [1.0, 1.06, 1.12][difficulty()] * (1.3 if hunting else 1.0)

func harm_scale() -> float:
	return [1.0, 1.15, 1.3][difficulty()]

func _players() -> Array:
	var out := []
	for id in game.mp.fighters():
		if _fighter_dead(id) or _is_down(id): continue
		var b = game.mp.body_of(id)
		if b: out.append(b)
	return out

func wave_size(n: int) -> int:
	var people: int = Armoury.people(game)
	var base := 24.0 + 10.0 * n + 1.1 * n * n
	var k: float = [1.0, 1.3, 1.65][difficulty()]
	k *= float(Kinds.MOODS[Kinds.mood(n, int(game.mp.match_id))].get("size", 1.0))
	return Population.wave(base * k, int(rules.index), people)

func alive_cap() -> int:
	var people: int = Armoury.people(game)
	var room := 48.0 * minf(1.6, 0.8 + 0.1 * maxi(1, wave)) * float(Kinds.MOODS[mood].get("cap", 1.0))
	# A machine that is falling behind gets the same wave in smaller helpings.
	var pace := Engine.get_frames_per_second()
	if DisplayServer.get_name() != "headless" and elapsed > 12.0 and pace > 0.0: _ease = move_toward(_ease, clampf(pace / 40.0, 0.55, 1.0), 0.002)
	return maxi(4, roundi(Population.at_once(room, int(rules.index), people, Population.ZOMBIES_AT_ONCE) * _ease))

func wave_left() -> int:
	return maxi(0, wave_total - wave_killed)

# ---------------------------------------------------------------- the opening

# Somewhere to make a stand, shared with the other swarm (swarm/rally.gd).
func _rally_point() -> Vector3:
	if game.arena_info.has("open_world_spawn"): return game.arena_info.open_world_spawn
	return Rally.point(game)

func _place_player() -> void:
	Rally.place(game, rally)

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
	wave_giants = 0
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
	_seed_sleepers(_ambient_most())
	phase = "opening"
	phase_left = OPENING

# The infected who were here already: on their feet in the dark, in rooms, under the streets, where
# nobody is looking. They wake to noise or to someone walking up to them, and hold no wave open.
func _seed_sleepers(count: int) -> void:
	var places := entries.filter(func(e): return e.position.distance_to(rally) > 24.0 and not _seen_from_player(e.position) and reachable(e.position))
	var players := _players()
	places = places.filter(func(e): return players.all(func(b): return b.global_position.distance_to(e.position) > 24.0))
	var most := _ambient_most()
	var held := {}
	for a in actors.values():
		if a.alive and a.origin == "ambient": held[_district(a.position)] = true
	for k in count:
		if places.is_empty() or _asleep() >= most: return
		# Twice out of three, somewhere under a roof or below ground, if the map has any.
		var pick = places[rng.randi() % places.size()]
		if k % 3 != 0:
			for tries in 6:
				if str(pick.get("zone", "")) in ["interior", "underground"]: break
				pick = places[rng.randi() % places.size()]
		# A district with nobody in it gets the next pack, so a big map is not all in one corner.
		for tries in 10:
			if not held.has(_district(pick.position)): break
			pick = places[rng.randi() % places.size()]
		held[_district(pick.position)] = true
		places.erase(pick)
		for n in 1 + rng.randi() % 3:
			var at: Vector3 = pick.position + Vector3(rng.randf_range(-1.5, 1.5), 0.1, rng.randf_range(-1.5, 1.5)) * float(n > 0)
			if n > 0 and not clear_walk(pick.position, at): continue
			var roll := rng.randf()
			var a = create(serial + 1, at, "crawler" if roll < 0.22 else "wretch" if roll > 0.9 and wave > 1 else "shambler", "ambient")
			a.state = "DORMANT"

func _ambient_most() -> int:
	return roundi(int(rules.get("ambient", 4)) * 3 * Population.size(int(rules.index)))

func _district(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / 80.0), floori(at.z / 80.0))

func _asleep() -> int:
	var n := 0
	for a in actors.values():
		if a.alive and a.origin == "ambient": n += 1
	return n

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
# Nav.nearest_node by the cells round it: a big map asks this of thousands of places at once.
func _near_node(p: Vector3):
	var best = null
	var least := FOOTHOLD_RANGE * FOOTHOLD_RANGE
	var cell := _foot_cell(p)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for id in _foot_cells.get(cell + Vector2i(x, z), EMPTY_CELL):
				var d: Vector3 = nav.nodes[id] - p
				d.y *= 2.0
				if d.length_squared() < least:
					least = d.length_squared()
					best = id
	return best if best != null else Nav.nearest_node(nav.nodes, p)

func reachable(p: Vector3) -> bool:
	if nav.nodes.is_empty(): return true
	var node = _near_node(p)
	if node == null or (nav.nodes[node] as Vector3).distance_to(p) > 24.0: return false
	var players := _players()
	if players.is_empty(): return true
	return parts.get(node, -1) == parts.get(_near_node(players[0].global_position), -2)

# The dead of this place: a map may name who its shamblers and runners were.
func cast_for(kind: String) -> Array:
	var folk: Array = rules.get("folk", [])
	if folk.is_empty() or not kind in ["shambler", "crawler", "burning"]: return Kinds.KINDS[kind].models
	return folk

# Instances keep their meshes and animations alive, but not the packed
# scene itself. Keep one copy per look until this outbreak ends.
func new_model(pick: String) -> Node3D:
	if not _models.has(pick):
		_models[pick] = load(Kinds.scene_of(pick))
	return _models[pick].instantiate()

func armour_look() -> String:
	return str(rules.get("armour", "riot"))

func stampede() -> bool:
	return game.arena_choice in [MapCatalog.Z_HOG, MapCatalog.BAYOU] and Feral.HogFolk.stampede(wave)

func create(id, p, kind := "shambler", tag := "wave"):
	var a = Feral.new() if kind == "hog_feral" else Actor.new()
	scene.add_child(a)
	a.add_to_group("zombies")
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
	var piece = parts.get(_near_node(focus), -1) if not nav.nodes.is_empty() else -1
	var best = null
	var cost := INF
	var players := _players()
	for e in entries:
		var at: Vector3 = e.position
		var gap := at.distance_to(focus)
		if gap < near or gap > far * 1.6: continue
		if absf(at.y - focus.y) > maxf(9.0, gap * 0.5): continue
		if piece != -1 and e.node != null and parts.get(e.node, -2) != piece: continue
		var bearing := posmod(int(round(atan2(at.z - focus.z, at.x - focus.x) / (PI / 4))), 8)
		if strict and bearing != sector: continue
		var too_close := false
		for b in players:
			if b.global_position.distance_to(at) < near * 0.8:
				too_close = true
				break
		if too_close: continue
		var seen := _seen_from_player(at)
		if seen and not (allow_seen and gap > 26.0): continue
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
		if gap < 75. and (forward.dot(to.normalized()) > 0.2 or gap < 7.):
			var eye: Vector3 = body.global_position + Vector3.UP * 1.6
			var ray := PhysicsRayQueryParameters3D.create(eye, at + Vector3.UP * 1.2, 1)
			if space.intersect_ray(ray).is_empty(): return true
	return false

# The bearings that have sent the fewest so far.
func _quiet_sides(count: int) -> Array:
	var rows := []
	for s in 8: rows.append([float(_sector_count.get(s, 0)) + rng.randf(), s])
	rows.sort()
	return rows.slice(0, count).map(func(r): return r[1])

# The next zombie of the wave, for one of the players in turn, from the side that has had fewest.
func spawn():
	var players := _players()
	if players.is_empty() or wave_spawned >= wave_total: return
	var focus: Node3D = players[serial % players.size()]
	if _sides.is_empty(): _sides = _quiet_sides(3)
	var sector: int = _sides[surge % _sides.size()]
	# Running from them is not a way out: from the third wave, some come in where you are headed.
	var run: Vector3 = focus.velocity if "velocity" in focus else Vector3.ZERO
	if wave >= 3 and Vector2(run.x, run.z).length() > 3.0 and rng.randf() < minf(0.45, 0.15 + 0.05 * (wave - 3)):
		sector = posmod(int(round(atan2(run.z, run.x) / (PI / 4))), 8)
	# And they come in closer as the waves go on.
	var closer := minf(1.0, (wave - 1) / 8.0)
	var spot = _spawn_spot(focus.global_position, float(rules.get("near", 24.0)) - 6.0 * closer, float(rules.get("far", 62.0)) - 16.0 * closer, sector, false)
	if spot == null:
		spot = _spawn_spot(focus.global_position, 18.0, 110.0, sector, false)
	if spot == null and serial % 4 == 0:
		spot = _spawn_spot(focus.global_position, 46.0, 95.0, sector, true)
	if spot == null: return
	_sector_count[sector] = int(_sector_count.get(sector, 0)) + 1
	# A wave comes in knots: two to five from the same side together.
	var knot := 2 + rng.randi_range(0, 2 + mini(4, wave / 2))
	for k in knot:
		if wave_spawned >= wave_total or _loose() >= alive_cap(): break
		var at: Vector3 = spot + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6)) * float(k > 0)
		if k > 0 and _seen_from_player(at): at = spot
		# Mostly the wave is the plain mix. Now and then the street surprises you: one of a group
		# breaks away small and fast, and from the third wave something enormous can stalk in -
		# once a wave at most, so it stays an event and not wallpaper.
		var kind := Kinds.pick(wave, rng.randf(), mood)
		# A solitary scout follows the slow opening ring. Every third
		# wave the herd breaks through between groups of infected.
		var herd := stampede()
		if game.arena_choice in [MapCatalog.Z_HOG, MapCatalog.BAYOU] and (herd_sent == 0 or (herd and wave_spawned % 6 == 0)):
			kind = "hog_feral"
			herd_sent += 1
		elif kind == "shambler" and rng.randf() < 0.03:
			kind = "kid"
		elif wave >= 3 and wave_giants < mini(2, 1 + wave / 8) and rng.randf() < 0.012:
			kind = "giant"
			wave_giants += 1
		var a = create(serial + 1, at, kind, "wave")
		wave_spawned += 1
		a.goal = rumour(a)
		a.memory = 14.0
		a.state = "INVESTIGATE"

# A wave zombie that has not got any closer for a long while, out of everyone's sight, or that is far
# from everyone, comes back in somewhere the players will meet it.
func _relocate(a) -> void:
	var players := _players()
	if players.is_empty(): return
	var focus: Node3D = players[a.number % players.size()]
	var spot = _spawn_spot(focus.global_position, 20.0, 50.0, a.number % 8, false)
	if spot == null: return
	a.position = spot
	a.fall_start = -INF
	a.velocity = Vector3.ZERO
	a.progress = 0.0
	a.best_gap = INF
	a.blocked = 0.0
	a.node_wait = 0.0
	a.state = "INVESTIGATE"
	a.goal = focus.global_position
	a.memory = 14.0
	a.think = 0.0

func _far_from_players(at: Vector3, gap: float) -> bool:
	for b in _players():
		if at.distance_to(b.global_position) < gap: return false
	return true

# One that fell off the map is put back. It is not a kill.
func recover(a) -> void:
	_relocate(a)
	if a.position.y < game.void_y:
		a.position = rally + Vector3.UP * 0.3
		a.velocity = Vector3.ZERO

# For the map and compass (zombie/survival_map.gd).
func map_enemies() -> Array:
	var out := []
	for a in actors.values():
		if a.alive and a.state != "DORMANT": out.append([a.position, a.kind_name in ["brute", "bloater", "armoured", "giant"]])
	return out

func map_supplies() -> Array:
	return drops.filter(func(node): return is_instance_valid(node) and not node in caches)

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

func _is_down(id: int) -> bool:
	if id == game.mp.me(): return down
	return game.mp.peers.has(id) and game.mp.peers[id].get("down", false)

# ---------------------------------------------------------------- down, and up again

# Somebody of the team on their feet, within `reach` of this player.
func _mate(reach: float) -> int:
	for id in game.mp.fighters():
		if id == game.mp.me() or not game.mp.peers.has(id) or game.mp.peers[id].bot: continue
		if _fighter_dead(id) or _is_down(id): continue
		var body = game.mp.body_of(id)
		if body and body.global_position.distance_to(game.player.global_position) < reach: return id
	return 0

# This player's health has run out. With somebody left standing they go down rather than die; alone
# there is nobody to wait for, and it is a life. True when they are down.
func fall() -> bool:
	if down: return true
	if _mate(INF) == 0: return false
	down = true
	down_left = DOWN
	raise = 0.0
	game.health = 1
	game._leave_vehicle_now()
	game._reset_movement()
	game.aim_toggled = false
	game.rifle_burst_left = 0
	game.queued_rocket_fire = false
	game._feedback("YOU ARE DOWN", 3.0, 3)
	return true

# Each tick on the ground, on the machine of whoever is lying there.
func lie(dt: float) -> void:
	var player = game.player
	player.velocity = Vector3(0, player.velocity.y - 19.0 * dt, 0)
	player.move_and_slide()
	game.camera.position.y = move_toward(game.camera.position.y, 0.4, dt * 3.0)
	game.camera.rotation.z = move_toward(game.camera.rotation.z, 0.42, dt * 1.2)
	down_left -= dt
	raise = raise + dt if _mate(2.4) != 0 else maxf(0.0, raise - dt * 0.6)
	if raise >= RAISE:
		_stand_up()
		game.health = 45
		grace = 2.5
		game._feedback("BACK ON YOUR FEET", 2.0, 2)
		game._update_hud()
	elif down_left <= 0.0 or _mate(INF) == 0:
		var at: Vector3 = player.global_position
		_stand_up()
		game._restore_player_spawn()
		game._feedback("YOU BLED OUT", 2.0, 3)
		game.mp.died(game.mp.me(), 0, false, at)

func _stand_up() -> void:
	down = false
	raise = 0.0
	if is_instance_valid(game.camera): game.camera.rotation.z = 0.0

func _fallen_now() -> int:
	var n := 0
	for id in game.mp.fallen:
		if int(id) < game.mp.FIRST_BOT: n += int(game.mp.fallen[id])
	return n

func line(a, b):
	var ray = PhysicsRayQueryParameters3D.create(a + Vector3.UP, b + Vector3.UP, 1, _bodies)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

# Whether a body can walk straight from `a` to `b`: nothing at shin or chest height, and floor under it.
func clear_walk(a: Vector3, b: Vector3, victim = null) -> bool:
	var gap := a.distance_to(b)
	if gap > 45.0: return false
	if absf(a.y - b.y) > 0.6 + gap * 0.55: return false
	var space := get_world_3d().direct_space_state
	# The player's capsule shares layer 1 with walls. Its own endpoint
	# must not make a clear road look blocked at chest or ankle height.
	var ray := PhysicsRayQueryParameters3D.create(a, b, 1)
	if victim is CollisionObject3D: ray.exclude = [victim.get_rid()]
	for lift: float in [0.45, 1.2]:
		ray.from = a + Vector3.UP * lift
		ray.to = b + Vector3.UP * lift
		if not space.intersect_ray(ray).is_empty(): return false
	var steps := mini(7, int(gap / 2.5))
	for i in steps:
		var p := a.lerp(b, float(i + 1) / (steps + 1)) + Vector3.UP * 0.5
		ray.from = p
		ray.to = p + Vector3.DOWN * 1.7
		if space.intersect_ray(ray).is_empty(): return false
	return true

static func _foot_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / FOOTHOLD_RANGE), floori(p.z / FOOTHOLD_RANGE))

# The search radius is one cell. Only these nine cells can supply one
# of the five nearest approaches, even across a negative coordinate seam.
func _foothold(p: Vector3):
	var rows := []
	var cell := _foot_cell(p)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for id in _foot_cells.get(cell + Vector2i(x, z), EMPTY_CELL):
				var d: Vector3 = nav.nodes[id] - p
				d.y *= 2.5
				var far := d.length_squared()
				if far < FOOTHOLD_RANGE * FOOTHOLD_RANGE: rows.append([far, id])
	if rows.is_empty(): return Nav.nearest_node(nav.nodes, p) if not nav.nodes.is_empty() else null
	rows.sort_custom(func(a, b): return star_id[a[1]] < star_id[b[1]] if a[0] == b[0] else a[0] < b[0])
	for k in mini(5, rows.size()):
		if clear_walk(p, nav.nodes[rows[k][1]]): return rows[k][1]
	return rows[0][1]

# Where `a` should put its feet next to reach `goal`: straight there when it can, otherwise along the
# graph by its own temper's way, cutting every corner it can see past.
func way_for(a, goal: Vector3, victim = null) -> Vector3:
	if star_node.is_empty() or clear_walk(a.position, goal, victim):
		a.leg = Vector3.INF
		return goal
	# A corner that looked open from one step can look shut from the next. It keeps to the one it chose, or
	# it would stand there changing its mind.
	if a.leg != Vector3.INF:
		if elapsed < a.leg_until and a.blocked < 0.4 and Vector2(a.leg.x - a.position.x, a.leg.z - a.position.z).length() > 1.0: return a.leg
		a.leg = Vector3.INF
	if a.node_near == null or a.node_wait <= 0.0:
		a.node_near = _foothold(a.position)
		a.node_wait = 1.6
	if a.node_near == null: return goal
	var star: AStar3D = stars[a.number % stars.size()]
	var path := star.get_point_path(star_id[a.node_near], star.get_closest_point(goal))
	if path.is_empty(): return goal
	for k in range(mini(3, path.size() - 1), 0, -1):
		if clear_walk(a.position, path[k]):
			a.leg = path[k]
			a.leg_until = elapsed + 4.0
			return path[k]
	var first := path[0]
	if Vector2(first.x - a.position.x, first.z - a.position.z).length() < 0.9:
		a.node_wait = 0.0
		return path[1] if path.size() > 1 else goal
	return first

func hop(p, goal):
	if star_node.is_empty() or clear_walk(p, goal): return goal
	var from = _foothold(p)
	if from == null: return goal
	var path: PackedVector3Array = stars[0].get_point_path(star_id[from], stars[0].get_closest_point(goal))
	if path.is_empty(): return goal
	if path.size() > 1 and (path[0].distance_to(p) < 1.2 or clear_walk(p, path[1])): return path[1]
	return path[0]

# Who `a` can sense: the nearest player it sees (a sleeper only feels the near ones), or a person much
# nearer than any player. The last of a wave need no eyes.
func prey(a):
	var target = null
	var gap := INF
	var sleeping: bool = a.state == "DORMANT"
	var sure: bool = hunting and a.origin == "wave"
	for b in _players():
		var d: float = a.position.distance_to(b.global_position)
		if d >= gap: continue
		if sleeping:
			if d > 10.0: continue
		elif not a.sees(b):
			if not sure or d > 9.0: continue
		gap = d
		target = b
	if _crowd.is_empty(): return target
	var people_reach := minf(14.0, gap * 0.6) if target != null else 16.0
	# The living about it, nearest first, and only the nearest few are worth looking for.
	var close := []
	var key := Vector2i(floori(a.position.x / 16.0), floori(a.position.z / 16.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for p in _crowd.get(key + Vector2i(dx, dz), EMPTY_CELL):
				if not is_instance_valid(p) or not p.alive or not p.visible: continue
				var d: float = a.position.distance_to(p.global_position)
				if d < people_reach: close.append([d, p])
	close.sort_custom(func(x, y): return x[0] < y[0])
	for row in close.slice(0, 3):
		if sleeping or a.sees(row[1]): return row[1]
	return target

func _rebuild_crowd() -> void:
	_crowd.clear()
	_bodies = game.mp.bodies().map(func(body): return body.get_rid())
	for c in civilians:
		var p = c.person
		if not is_instance_valid(p) or not p.alive or not p.visible: continue
		var key := Vector2i(floori(p.global_position.x / 16.0), floori(p.global_position.z / 16.0))
		if not _crowd.has(key): _crowd[key] = []
		_crowd[key].append(p)

# One of them has found somebody: those about it turn the same way, and theirs after them.
func found(a, at: Vector3) -> void:
	var key := Vector2i(floori(a.position.x / 3.0), floori(a.position.z / 3.0))
	for dx in range(-4, 5):
		for dz in range(-4, 5):
			for other in _grid.get(key + Vector2i(dx, dz), EMPTY_CELL):
				if other != a and is_instance_valid(other) and other.alive and other.state != "CHASE": other.hear(at, 90.0, true)

# What the wave as a whole knows: roughly where one of the players is, better the longer it goes on.
func rumour(a) -> Vector3:
	var players := _players()
	if players.is_empty(): return wander_goal(a)
	var at: Vector3 = players[a.number % players.size()].global_position
	if hunting: return at
	var wide := clampf(9.0 - wave_clock * 0.08 - camped * 0.1, 1.5, 9.0)
	at += Vector3(rng.randf_range(-wide, wide), 0, rng.randf_range(-wide, wide))
	return star_position(at)

func star_position(at: Vector3) -> Vector3:
	return at if star_node.is_empty() else stars[0].get_point_position(stars[0].get_closest_point(at))

func look_about(a) -> Vector3:
	var turn := rng.randf() * TAU
	var spot: Vector3 = a.position + Vector3(cos(turn), 0, sin(turn)) * rng.randf_range(4.0, 11.0)
	return spot if clear_walk(a.position, spot) else star_position(spot)

func crowd_round(a) -> int:
	var key := Vector2i(floori(a.position.x / 3.0), floori(a.position.z / 3.0))
	var n := 0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for other in _grid.get(key + Vector2i(dx, dz), EMPTY_CELL):
				if is_instance_valid(other) and other.alive and other.position.distance_to(a.position) < 3.0: n += 1
	return n

# ---- somebody in a vehicle: the dead go for the hull

func ride_of(target):
	if game.riding == null or game.riding.manager == null: return null
	var id: int = game.mp.id_of(target)
	if id == 0: return null
	var where: Array = game.riding.manager.seat_of(id)
	return null if where.is_empty() else game.riding.manager.by_id(int(where[0]))

# How far `a` is from being able to lay hands on `target`.
func gap_to(a, target) -> float:
	var ride = ride_of(target)
	if ride == null: return a.position.distance_to(target.global_position)
	return _hull_gap(a.position, ride)

func _hull_gap(at: Vector3, ride) -> float:
	var local: Vector3 = ride.global_transform.affine_inverse() * (at + Vector3.UP * 0.8)
	var half: Vector3 = ride.spec["half"]
	return Vector3(maxf(0.0, absf(local.x) - half.x), maxf(0.0, absf(local.y) - half.y - 0.5), maxf(0.0, absf(local.z) - half.z)).length() + 0.4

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
		var ride = ride_of(b) if b else null
		if ride != null:
			# Fists on metal, and a hand through the window.
			if _hull_gap(a.position, ride) < float(a.swing().reach) + 0.6:
				game.riding.hit(ride, damage * 0.9, 0, a.position)
				game._play_cue_3d("impact", a.position + Vector3.UP)
				if ride.velocity.length() < 4.0: game.mp.hurt(0, b, maxi(2, damage / 4), a.position, true, false)
		elif b and b.global_position.distance_to(a.position) < float(a.swing().reach) + 0.9 and line(a.position, b.global_position):
			game.mp.hurt(0, b, damage, a.position, true, false)
			if shove > 0.0 and id == game.mp.me():
				var away: Vector3 = b.global_position - a.position
				away.y = 0.0
				game.player.velocity += away.normalized() * shove + Vector3.UP * 3.0

func died(a, head := false) -> void:
	if county and county.residents.has(a.number): county.residents[a.number].dead = true
	# Every machine sees the body fall, and works out for itself what it leaves.
	if loot: loot.fell(a.number, a.position, a.kind_name in ["brute", "bloater", "armoured", "giant"], Loot.ZOMBIE_TABLE, wave, Armoury.people(game))
	if not game.mp.authority(): return
	if a.origin == "wave": wave_killed += 1
	var by: int = a.credit
	if by != 0:
		kills[by] = int(kills.get(by, 0)) + 1
		score[by] = int(score.get(by, 0)) + roundi(POINTS.get(a.kind_name, 10) * (1.5 if head else 1.0))

func screamed(a) -> void:
	if voices: voices.say("runner", a.position + Vector3.UP * 1.6, 1.0, 1.0, 2.0)
	if scream and _scream_wait <= 0.0:
		_scream_wait = 2.0
		scream.position = a.position + Vector3.UP * 1.6
		scream.pitch_scale = (0.55 + 0.1 * (a.number % 4)) * Voices.DEEP
		scream.play()
	report_noise(a.position, 18.0)

# A piece of somebody, thrown from where it came off: it tumbles, lands, bleeds and lies there.
func shed(node: Node3D, where: Transform3D, fly: Vector3, thick: float) -> void:
	if scene == null or game.settings.zombie_gore == 0 and limbs.size() > 12:
		node.free()
		return
	scene.add_child(node)
	node.global_transform = where
	for mesh in ([node] if node is MeshInstance3D else []) + node.get_children():
		if mesh is MeshInstance3D:
			mesh.visibility_range_end = 70.0
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	limbs.append({"node": node, "v": fly, "spin": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(4.0, 11.0), "rest": false, "low": thick, "age": 0.0})
	while limbs.size() > LIMBS:
		var old: Dictionary = limbs.pop_front()
		if is_instance_valid(old.node): old.node.queue_free()

func _tumble(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	for row in limbs:
		if row.rest or not is_instance_valid(row.node): continue
		var node: Node3D = row.node
		row.age += dt
		row.v += Vector3.DOWN * 15.0 * dt
		var to: Vector3 = node.global_position + row.v * dt
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(node.global_position, to + (row.v as Vector3).normalized() * float(row.low), 1))
		node.rotate(Vector3(row.spin).normalized(), Vector3(row.spin).length() * dt)
		if hit.is_empty():
			node.global_position = to
		elif hit.normal.y > 0.6 and row.v.length() < 5.5 or row.age > 5.0:
			node.global_position = hit.position + hit.normal * float(row.low)
			row.rest = true
			# Flat on the floor, whatever way it landed: its long axis is the bone's own.
			var long: Vector3 = node.global_basis.y
			long = (long - hit.normal * long.dot(hit.normal))
			if long.length() > 0.02:
				long = long.normalized()
				var grown: Vector3 = node.global_basis.get_scale()
				var side := long.cross(hit.normal).normalized()
				node.global_basis = Basis(side, long, side.cross(long)).scaled_local(grown)
			if game.riding and game.riding.gore: game.riding.gore.drip(hit.position + Vector3.UP * 0.3, 0.9)
		else:
			row.v = (row.v as Vector3).bounce(hit.normal) * 0.35
			if game.riding and game.riding.gore: game.riding.gore.stain(hit.position, hit.normal, 0.6)

# A bloater goes off: whoever is near is hurt, the dead beside it are torn about.
func burst(a) -> void:
	var at: Vector3 = a.position + Vector3.UP
	if voices: voices.say("burst", at, 1.0, 1.0, 3.0)
	if game.riding and game.riding.gore: game.riding.gore.death(at - Vector3.UP * 0.4, Vector3.UP)
	if not game.mp.authority(): return
	for id in game.mp.fighters():
		var b = game.mp.body_of(id)
		if b == null or _fighter_dead(id): continue
		var gap: float = b.global_position.distance_to(a.position)
		if gap < 4.8 and line(a.position, b.global_position): game.mp.hurt(0, b, roundi(34.0 * harm_scale() * (1.0 - gap / 6.0)), at, true, false)
	for other in actors.values():
		if other != a and other.alive and other.position.distance_to(a.position) < 4.5: other.blasted(70.0 * (1.0 - other.position.distance_to(a.position) / 6.0), at)

func keep_corpse(body: Node) -> void:
	corpses.append(body)
	while corpses.size() > CORPSES:
		var old = corpses.pop_front()
		if is_instance_valid(old): old.queue_free()

func wander_goal(a) -> Vector3:
	if county and county.residents.has(a.number): return county.patrol(self,a)
	if entries.is_empty(): return a.position
	return entries[(a.number + int(elapsed / 8)) % entries.size()].route

# Keep a crowd from walking through itself: a push away from neighbours closer than a shoulder.
func separation(a) -> Vector3:
	var key := Vector2i(floori(a.position.x / 3.0), floori(a.position.z / 3.0))
	var push := Vector3.ZERO
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for other in _grid.get(key + Vector2i(dx, dz), EMPTY_CELL):
				if other == a or not is_instance_valid(other) or not other.alive: continue
				var d: Vector3 = a.position - other.position
				d.y = 0.0
				var gap_sq := d.length_squared()
				var room: float = float(a.kind.radius) + float(other.kind.radius) + 0.25
				if gap_sq < room * room and gap_sq > 0.000001:
					var gap := sqrt(gap_sq)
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
		if gap < r and a.alive:
			a.credit = game.mp.me() if a.credit == 0 or not game.mp.connected() else a.credit
			a.blasted(damage * (1. - gap / r), p)

# ---------------------------------------------------------------- the loop

func _physics_process(dt):
	if not active or game.mp.match_over or game.warming or (game.game_state != "playing" and not (game.mp.connected() and game.game_state == "paused")): return
	tick(dt)

func tick(dt):
	charge_wait = maxf(0.0, charge_wait - dt)
	elapsed += dt
	_panic_wait -= dt
	_scream_wait -= dt
	_grid_wait -= dt
	if _grid_wait <= 0.0:
		_grid_wait = 0.2
		_rebuild_grid()
		_rebuild_crowd()
	if _panic_wait <= 0.0:
		_panic_wait = 0.5
		_panic_people()
	if supper: supper.tick(dt, wave if phase == "wave" else 0, stampede())
	if sound: sound.tick(dt)
	if loot: loot.tick(dt)
	if armoury: armoury.tick(rally, [], ["health", "ammo"])
	if phase != "prep":
		readied = false
	elif game.mp.connected() and game.mp.authority():
		var said := Rally.tally(game, readied)
		if said.x >= said.y:
			phase_left = minf(phase_left, 0.5)
	_tumble(dt)
	grace = maxf(0.0, grace - dt)
	helping = 0
	if not down and game.mp.connected():
		for id in game.mp.peers:
			if _is_down(id) and game.mp.body_of(id) and game.mp.body_of(id).global_position.distance_to(game.player.global_position) < 2.4: helping = id
	if provider.dressing:
		provider.dressing.dark = phase == "wave" and Kinds.MOODS[mood].has("dark") and not provider.dressing.powered
		provider.dressing.omen = 1.0 if phase == "wave" and mood == "horde" else 0.0
	if music: music.tick(dt)
	if haunt: haunt.tick(dt)
	if task: task.tick(dt)
	if chart: chart.tick(dt)
	# The notices give way to the wave and the errand above them.
	if is_instance_valid(game.notice_plate): game.notice_plate.position.y = 140.0
	# The map lays its own pickups a moment after it is built, and again if the room fills: go after it.
	if game.pickups_wait <= 0 and (caches.is_empty() or not is_instance_valid(caches[0])): _lay_caches()
	if not game.mp.authority():
		# A client only animates what the host already sent; no thinking.
		for id in actors.keys():
			var a = actors[id]
			a.step(dt)
			if not a.alive and a.model == null:
				actors.erase(id)
				a.queue_free()
		return
	_pressure(dt)
	if graph.is_empty(): build_graph()
	if county: county.update(self,dt)
	else: _run_waves(dt)
	for p in pending.duplicate():
		p.left -= dt
		if p.left <= 0.0:
			pending.erase(p)
			if _converted_alive() < MAX_CONVERTED and converted_this_wave < CONVERT_PER_WAVE:
				converted_this_wave += 1
				turn_civilian(p.index)
	# Those further off take their turn every second, third or fourth tick and coast between.
	_turn += 1
	# Relocation uses one roster for this tick. Targeting and damage still check live bodies.
	var watchers := _players()
	for id in actors.keys():
		var a = actors[id]
		var share := 1 if not a.alive or a.busy() or a.far < 8.0 else 2 if a.far < 17.0 else 4 if a.far < 32.0 else 6
		if share > 1 and (_turn + int(id)) % share != 0: a.coast(dt)
		else: a.step(dt + a.idle_since)
		if a.alive:
			a.progress += dt
			_watch(a, watchers)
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
		_send_swarm(snapshot())

# Everyone about who is not asleep.
func _loose() -> int:
	var n := 0
	for a in actors.values():
		if a.alive and a.state != "DORMANT": n += 1
	return n

func _converted_alive() -> int:
	var n := 0
	for a in actors.values():
		if a.alive and a.origin == "converted": n += 1
	return n

func _watch(a, watchers: Array) -> void:
	if a.origin != "wave" or watchers.is_empty() or a.state == "CLIMB": return
	var stuck: bool = a.progress > (7.0 if hunting else 14.0) or a.blocked > 5.0
	var limit := 14.0 if stuck else float(rules.get("far", 62.0)) * 1.8
	for b in watchers:
		if a.position.distance_squared_to(b.global_position) <= limit * limit: return
	if not _seen_from_player(a.position):
		_relocate(a)

# How hard pressed the players are, and whether they have dug in. Pressure rises with every bite and
# with the dead close by; past the top of it the wave eases for a few seconds, then comes on again.
func _pressure(dt: float) -> void:
	var near := 0
	var players := _players()
	for b in players:
		var key := Vector2i(floori(b.global_position.x / 3.0), floori(b.global_position.z / 3.0))
		for dx in range(-3, 4):
			for dz in range(-3, 4): near += _grid.get(key + Vector2i(dx, dz), EMPTY_CELL).size()
	if game.health < _last_health: strain = minf(1.0, strain + (_last_health - game.health) * 0.012)
	_last_health = game.health
	strain = move_toward(strain, clampf(near / 22.0, 0.0, 0.75), dt * 0.08)
	relief = maxf(0.0, relief - dt)
	if strain > 0.86 and relief <= 0.0 and not hunting:
		relief = 9.0
		strain = 0.45
	if not players.is_empty():
		var at: Vector3 = players[0].global_position
		if not _anchor.is_finite() or at.distance_to(_anchor) > 13.0:
			_anchor = at
			camped = maxf(0.0, camped - 30.0)
		elif phase == "wave": camped = minf(90.0, camped + dt)
	_engine_wait -= dt
	if _engine_wait <= 0.0 and game.riding and game.riding.manager:
		_engine_wait = 0.7
		for ride in game.riding.manager.all():
			if ride.alive and int(ride.seats[0]["occupant"]) != 0:
				report_noise(ride.global_position, 38.0 + 2.0 * ride.velocity.length())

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
			if wave >= 2 and _task_wave != wave and wave_clock > 7.0:
				_task_wave = wave
				task.open(wave)
			surge_left = 1.0 if wave_spawned < wave_total else 0.0
			spawn_wait -= dt
			if wave_spawned < wave_total and _loose() < alive_cap() and spawn_wait <= 0.0:
				# In surges: a good part of the wave at once, from two or three sides, and then a gap that
				# lets the players feel it coming and shoot their way clear before the next.
				if surge > 0:
					surge -= 1
					spawn_wait = 0.18
					spawn()
				else:
					surge = 2 + mini(5, wave / 2) + rng.randi() % 2
					if mood == "horde": surge += 3
					var gap := maxf(4.5, 11.0 - wave * 0.6) * float(Kinds.MOODS[mood].get("rate", 1.0))
					# Longer when they are hard pressed; shorter for anyone who has dug in.
					if relief > 0.0: gap += 7.0
					elif camped > 25.0: gap *= 0.65
					# Nobody left near: no point in waiting.
					if strain < 0.12: gap = minf(gap, 3.0)
					spawn_wait = gap
					_sides = _quiet_sides(3 + int(wave > 2) + int(wave > 5))
			# The last of a wave stop wandering and come for you.
			hunting = wave_spawned >= wave_total and wave_left() <= maxi(4, wave_total / 6)
			hunt_clock = hunt_clock + dt if hunting else 0.0
			if hunting and int(wave_clock) % 3 == 0:
				var players := _players()
				for a in actors.values():
					if a.alive and a.origin == "wave" and not players.is_empty() and a.state in ["WANDER", "DORMANT"]:
						a.hear(players[a.number % players.size()].global_position, INF)
			# Nobody goes looking for the last one: whoever has not arrived in a while is brought round,
			# out of sight, to where the players are. A wave is never called while any of it is alive.
			if hunting and hunt_clock > HUNT_LIMIT:
				hunt_clock = HUNT_LIMIT - BRING_AGAIN
				for a in actors.values():
					if a.alive and a.origin == "wave" and a.state != "CLIMB" and _far_from_players(a.position, 25.0) and not _seen_from_player(a.position):
						_relocate(a)
			if wave_left() <= 0:
				_end_wave()
		"prep":
			surge_left = 0.0
			if phase_left <= 0.0:
				wave += 1
				wave_total = wave_size(wave)
				wave_spawned = 0
				wave_giants = 0
				herd_sent = 0
				wave_killed = 0
				wave_clock = 0.0
				converted_this_wave = 0
				_sector_count.clear()
				used.clear()
				mood = Kinds.mood(wave, int(game.mp.match_id))
				phase = "wave"
				_announce_wave()

# The prep time is for getting ready. Whoever runs the outbreak can call the next wave early.
## Enter between waves: on your own the next one comes now; in a room it comes when everyone is ready.
func hurry() -> void:
	if not active or phase != "prep":
		return
	if not game.mp.connected():
		phase_left = minf(phase_left, 0.5)
		return
	readied = not readied
	var said := Rally.tally(game, readied)
	game._feedback("%s  —  %d OF %d" % ["READY" if readied else "NOT READY", said.x, said.y], 2.0, 2)

func _announce_wave() -> void:
	var from := ""
	var zones := {}
	for e in entries:
		zones[str(e.get("zone", ""))] = int(zones.get(str(e.get("zone", "")), 0)) + 1
	var line_text := "WAVE %d" % wave
	var said: Array = rules.get("calls", [])
	if stampede(): from = "STAMPEDE — DODGE THE TUSKS"
	elif mood != "": from = Kinds.MOODS[mood].call
	elif not said.is_empty(): from = said[(wave - 1) % said.size()]
	game._feedback(line_text + ("  —  " + from if from != "" else ""), 3.5, 3)
	if sound: sound.wave_starts(wave)
	if not entries.is_empty() and not cues.is_empty(): game._play_cue_3d(cues[0].cue, entries.front().position)

func _end_wave() -> void:
	phase = "prep"
	phase_left = prep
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
	_restock()
	_seed_sleepers(roundi((4 + wave) * Population.size(int(rules.index))))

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
	# A health pack and a box of rounds for a player or two, more for a fuller room.
	var specs := []
	for i in mini(Armoury.helpings(Armoury.people(game)) * 2, picks.size()):
		specs.append({"pos": picks[i] + Vector3.UP * 0.9, "kind": "health" if i % 2 == 0 else "ammo", "fixed": true})
	if wave % 2 == 0 and picks.size() > 2:
		var guns: Array = rules.get("drop_guns", ["shotgun", "launcher", "flame", "sniper"])
		specs.append({"pos": picks[picks.size() / 2] + Vector3.UP * 0.9, "kind": guns[(wave / 2) % guns.size()], "fixed": true})
	var before: int = game.pickup_nodes.size()
	game._spawn_pickups(specs)
	for i in range(before, game.pickup_nodes.size()):
		drops.append(game.pickup_nodes[i])

# Health and ammunition in rooms, cellars and corners about the map, worked out from the match alone, so
# a room agrees on where they are. They, and the map's own packs, are filled again between waves and
# not before: to stay supplied you have to move.
func _lay_caches() -> void:
	caches.clear()
	drops = drops.filter(func(node): return is_instance_valid(node))
	var pick := RandomNumberGenerator.new()
	pick.seed = hash([int(game.mp.match_id), provider.catalog_index, 77])
	var places := entries.filter(func(e): return reachable(e.position))
	if places.is_empty(): return
	var want := roundi(clampi(entries.size() / 12, 4, 16) * (1.0 + 0.25 * (Armoury.people(game) - 1)))
	var specs := []
	var placed := []
	for tries in want * 14:
		if specs.size() >= want: break
		var e: Dictionary = places[pick.randi() % places.size()]
		var at: Vector3 = e.position
		if str(e.get("zone", "")) == "street" and tries % 3 != 0: continue
		if placed.any(func(p): return p.distance_to(at) < 17.0): continue
		placed.append(at)
		specs.append({"pos": at + Vector3.UP * 0.9, "kind": "health" if specs.size() % 3 == 1 else "ammo", "fixed": true})
	var before: int = game.pickup_nodes.size()
	game._spawn_pickups(specs)
	for i in range(before, game.pickup_nodes.size()):
		drops.append(game.pickup_nodes[i])
		caches.append(game.pickup_nodes[i])

func _restock() -> void:
	for i in game.pickups.size():
		var data: Dictionary = game.pickups[i]
		if data.kind in ["health", "ammo"] and data.timer > 0.0:
			data.timer = 0.0
			game.pickup_nodes[i].visible = true
			game.pickups[i] = data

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
				for a in _grid.get(key + Vector2i(dx, dz), EMPTY_CELL):
					if is_instance_valid(a) and a.alive and a.state != "DORMANT" and a.position.distance_to(at) < 12.0:
						threat = a
						break
				if threat: break
			if threat: break
		if threat == null: continue
		if p.has_meta("watch") and p.position.distance_squared_to(threat.position)>25: continue
		if p.crowd.panic(p, threat.position) and _scream_wait <= 0.0 and scream:
			_scream_wait = 2.5
			scream.position = at + Vector3.UP * 1.6
			scream.pitch_scale = 0.9 + 0.3 * ((p.number * 37) % 10) / 10.0
			scream.play()

# ---------------------------------------------------------------- the wire

# The room drops a message over 4096 characters. In a busy street even
# the opening ring can exceed that. Apply only complete, ordered frames:
# a missing row normally means the actor was killed.
const ROWS_PER_PACKET := 56
var _partial := []
var _partial_clock := -1.0

func _send_swarm(frame: Dictionary) -> void:
	var rows: Array = frame.za
	if rows.size() <= ROWS_PER_PACKET:
		game.mp.send(frame)
		return
	frame.total = rows.size()
	for start in range(0, rows.size(), ROWS_PER_PACKET):
		frame.offset = start
		frame.za = rows.slice(start, start + ROWS_PER_PACKET)
		game.mp.send(frame)

func _assembled(frame: Dictionary) -> bool:
	if not frame.has("offset"):
		_partial.clear()
		return true
	var offset := int(frame.offset)
	if offset == 0:
		_partial.clear()
		_partial_clock = frame.clock
	if _partial_clock != frame.clock or offset != _partial.size() or int(frame.total) > 512:
		return false
	_partial.append_array(frame.za)
	if _partial.size() != int(frame.total):
		return false
	frame.za = _partial
	_partial = []
	return true

func snapshot():
	var rows = []
	for a in actors.values():
		if not a.alive: continue
		var p = a.position
		# Existing rooms see a runner if they do not read the optional
		# herd fields. Regular infected retain the original ten fields.
		var row := [a.number, roundi(p.x * 100), roundi(p.y * 100), roundi(p.z * 100), roundi(a.rotation.y * 100), roundi(a.health), a.code(), Kinds.KINDS.keys().find("runner" if a is Feral else a.kind_name), ORIGINS.find(a.origin), a.body.lost]
		if a is Feral:
			row.append_array(["hog_feral", a.charge.stage, a.charge.victim])
		elif a.crawl_left > 0.0:
			row.append("spill")
		rows.append(row)
	var board := {}
	for id in kills: board[str(id)] = [kills[id], int(score.get(id, 0))]
	var frame := {"t": "ia", "za": rows, "mid": game.mp.match_id, "zc": conversions, "clock": elapsed, "surge": surge_left,
		"zw": [PHASES.find(phase), wave, wave_left(), roundi(phase_left * 10), lives_left, lives_total, wave_total], "zk": board, "zo": task.wire() if task else []}
	if county and not county.retired.is_empty(): frame["sleep"] = county.retired.keys()
	return frame

func request(id, damage, zone: String):
	game.mp.send({"t": "ih", "za": id, "d": snappedf(damage, 0.1), "h": Anatomy.ZONES.find(zone), "to": game.mp.host_id, "mid": game.mp.match_id})

func receive(m, from):
	if not active or game.mp.match_over or int(m.get("mid", -1)) != game.mp.match_id: return
	if game.mp.authority():
		if m.t != "ih" or not game.mp.peers.has(from) or not game.mp.peers[from].playing: return
		var id = int(m.za)
		if actors.has(id) and m.has("d") and m.has("h"):
			var body = game.mp.body_of(from)
			actors[id].credit = from
			var zone: String = Anatomy.ZONES[clampi(int(m.h), 0, Anatomy.ZONES.size() - 1)]
			actors[id].take(clampf(float(m.d), 0.0, 300.0), body.global_position if body else actors[id].position, zone)
		return
	if from != game.mp.host_id or m.t != "ia" or not _assembled(m): return
	elapsed = m.clock
	surge_left = m.surge
	if m.has("zw"):
		var w: Array = m.zw
		var was := wave
		phase = "explore" if county else PHASES[clampi(int(w[0]), 0, 2)]
		wave = int(w[1])
		mood = "" if county else Kinds.mood(wave, int(game.mp.match_id))
		wave_total = maxi(int(w[6]) if w.size() > 6 else int(w[2]), int(w[2]))
		wave_killed = wave_total - int(w[2])
		phase_left = float(w[3]) * 0.1
		lives_left = int(w[4])
		lives_total = int(w[5])
		if wave != was and was != 0 and phase == "wave":
			_announce_wave()
		if phase == "prep" and was == wave and phase_left > prep - 1.0 and _supplied != wave:
			_supplied = wave
			supply_drop()
			_restock()
	if task and m.get("zo") is Array: task.read(m.zo)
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
		if game.arena_choice in [MapCatalog.Z_HOG, MapCatalog.BAYOU, MapCatalog.METRO] and row.size() >= 13 and row[10] == "hog_feral":
			kind_name = "hog_feral"
		var a = actors[id] if actors.has(id) else create(id, p, kind_name, ORIGINS[clampi(int(row[8]), 0, 2)] if row.size() > 8 else "wave")
		if not a.alive: continue
		if a is Feral and row.size() >= 13:
			a.net_flags = int(row[11])
			a.charge.victim = int(row[12])
		a.net = p
		a.rotation.y = row[4] * .01
		a.health = row[5]
		if row.size() > 9: a.mirror_body(int(row[9]))
		if row.size() > 10 and row[10] == "spill":
			if a.crawl_left <= 0.0: a.start_spill()
		elif a.crawl_left > 0.0:
			a.end_spill()
		var st = row[6]
		a.state = Actor.STATES[clampi(int(st), 0, Actor.STATES.size() - 1)] if st is float or st is int else str(st)
	for id in actors.keys():
		if not seen.has(id) and actors[id].alive:
			if county and id in m.get("sleep", []):
				actors[id].queue_free()
				actors.erase(id)
			else: actors[id].die()
