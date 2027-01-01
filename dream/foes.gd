extends Node3D
# Who is in the way. Journey's insects and hooded ones, camped on the resting steps, in the cities
# and among the planets. What a camp is made of is the biome's to say: change the world and they change
# where they stand, hurt as much as they were. Clear a camp and it leaves you something.
# Two places belong to them for good: the Hive, low down, and the Altar, high up. Each goes in waves and
# ends in something large; what it was guarding is yours.
#
# The creatures are sky/critters.gd's, so a room shares them: only the host keeps camps, guests ask.

const Under := preload("res://dream/undercity.gd")

# By biome: who stands, who flies or hangs, who leads. The hooded ones of the Journey and its insects, nobody
# else: the owner does not want the skinless, the demons or the hounds up here.
const CAST := [
	{"walk": ["cultist", "skitter", "cultist", "mantis"], "fly": ["deathmoth", "harvestman"], "lead": "mantis"},
	{"walk": ["mantis", "centipede", "skitter"], "fly": ["harvestman", "deathmoth"], "lead": "mantis"},
	{"walk": ["skitter", "cultist", "mantis"], "fly": ["deathmoth"], "lead": "centipede"},
	{"walk": ["centipede", "cultist", "skitter"], "fly": ["harvestman"], "lead": "mantis"},
	{"walk": ["cultist", "centipede", "cultist"], "fly": ["harvestman"], "lead": "centipede"},
	{"walk": ["mantis", "skitter", "cultist"], "fly": ["deathmoth"], "lead": "mantis"},
	{"walk": ["centipede", "mantis"], "fly": ["deathmoth", "harvestman"], "lead": "mantis"},
	{"walk": ["skitter", "mantis", "skitter"], "fly": ["deathmoth"], "lead": "centipede"},
	{"walk": ["cultist"], "fly": ["harvestman"], "lead": "cultist"},
]
const SOFT := 0.5                  # a hooded one was made for Journey's first guns: half of it is enough here
const WAKE := 52.0
const AT_ONCE := 24                # of ours, alive: the far ones think one tick in three (sky/critters.gd)
const HORDE := 18                  # of the dead, up at once
const HORDES := 46.0               # and how near you come before they are
const GIFTS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 16, 17, 18, 20, 21]     # guns, by number
const LAIRS := [
	{"name": "THE HIVE", "height": 262.0, "fate": 1, "waves": [["skitter", "skitter", "skitter", "deathmoth", "deathmoth", "skitter"], ["mantis", "centipede", "harvestman", "deathmoth"], ["queen", "skitter", "skitter"]],
		"last": "THE HIVE IS QUIET"},
	{"name": "THE ALTAR", "height": 560.0, "fate": 8, "waves": [["cultist", "cultist", "cultist", "cultist"], ["cultist", "cultist", "harvestman", "cultist", "cultist"], ["archfiend"]],
		"last": "NOBODY IS LISTENING NOW"},
]
const FLOOR := 15.0                # the still part of a lair
const REACH := 21.5                # and the ring that goes round it

var world
var game
var parts
var orbit
var critters
var camps: Array = []              # {at, half, slots, wait, live, met}
var lairs: Array = []              # {spec, at, wave, live, wait, busy}
var tick := 0.0
var biome := 0
var hordes: Array = []            # {at, spots, half, wait}: where the dead walk, whatever the world is wearing
var dead: Array = []              # the same eighteen, sent to whichever is nearest
var walking = null                # the horde that is up
var changing: Array = []           # [seconds, entry, camp, slot]
var rng := RandomNumberGenerator.new()

func setup(owner_world, owner_orbit) -> void:
	world = owner_world
	game = world.game
	parts = world.parts
	orbit = owner_orbit
	rng.seed = 77001
	_camps()
	for i in LAIRS.size(): _lair(LAIRS[i], i)
	world.wear(self)

func ready_() -> void:
	critters = world.critters
	critters.died.connect(_fell)

func _camps() -> void:
	var plan = world.plan
	_rests(0)
	for island in plan.islands:
		if island.spots.is_empty() or island.piece == "#cloud": continue
		# In a city, all the way along every street, and half of them round the plaza.
		var lots: Array = range(18) + [19, 21, 23] if island.piece == "#lotus" else [2, 6]
		for k in lots:
			if k >= island.spots.size(): continue
			var at: Vector3 = island.spots[k]
			if _calm(at): continue
			var slots := _band(5 if island.piece == "#lotus" else 4, 1 + k % 2)
			if k == 15 or island.band == "space": slots.append(["lead", 0])
			camps.append({"at": at, "half": 5.0 if island.piece == "#lotus" else 4.0, "slots": slots})
	for i in world.weave.crofts.size():
		if i % 2: camps.append({"at": world.weave.crofts[i], "half": 3.0, "low": true, "slots": _band(4, 0)})
	# The dead: two crowds to a city, in the blocks, away from where you wake.
	for block in plan.blocks:
		if block.flip or block.spots.size() < 5 or int(block.id) % 3 == 2: continue
		hordes.append({"at": block.at, "spots": block.spots, "half": float(block.half), "wait": 0.0})
	for camp in camps: _fresh(camp)
	_quiet()

# So many on foot and so many over them.
func _band(walk: int, fly: int) -> Array:
	var out: Array = []
	for k in walk: out.append(["walk", rng.randi() % 4])
	for k in fly: out.append(["fly", rng.randi() % 4])
	return out

func _calm(at: Vector3) -> bool: return world.plan.stones.any(func(s): return s.at.distance_to(at) < 34.0)

# Two resting steps in three, on every way from the `first` on.
func _rests(first: int) -> void:
	var plan = world.plan
	for r in range(first, plan.routes.size()):
		var n: int = r % 3
		for step in plan.routes[r].steps:
			if step.kind != "rest": continue
			n += 1
			if n % 3 == 0 or _calm(step.at): continue
			camps.append(_fresh({"at": step.at, "half": 3.0, "slots": _band(3 if step.at.y < 380.0 else 4, 1 + n % 2)}))

func _fresh(camp: Dictionary) -> Dictionary:
	camp.merge({"wait": 0.0, "live": 0, "won": false})
	return camp

# Whoever is on what was laid later (dream_world.gd _more()).
func crowd(first: int) -> void:
	_rests(first)
	for at in world.more.spots: camps.append(_fresh({"at": at, "half": 3.4, "slots": _band(4, 2)}))
	for line in world.haul.lines:
		for dock in line.docks: camps.append(_fresh({"at": dock.at + line.frame.basis * Vector3(1.0, 0, -4.0), "half": 3.4, "slots": _band(6, 2)}))
	for place in world.outer.places:
		for k in [1, 4, 7, 11, 14]:
			if k >= place.spots.size(): continue
			camps.append(_fresh({"at": place.spots[k], "half": 4.0, "slots": _band(5, 2) + ([["lead", 0]] if k == 7 else [])}))
		if place.spots.size() > 6: hordes.append({"at": place.at, "spots": place.spots, "half": float(place.half), "wait": 0.0})
	_quiet()

# Nobody waits where you wake up.
func _quiet() -> void: camps = camps.filter(func(c): return not _calm(c.at))

static func who(kind: int, slot: Array) -> String:
	var cast: Dictionary = CAST[kind]
	if slot[0] == "lead": return cast.lead
	var from: Array = cast[slot[0]]
	return from[int(slot[1]) % from.size()]

# In a room, whoever has the lowest number of those standing near looks after a place, so nobody asks twice.
func _mine(at: Vector3) -> bool:
	if not critters.net.on(): return true
	for id in game.mp.peers:
		var peer: Dictionary = game.mp.peers[id]
		if int(id) < game.mp.my_id and not peer.get("bot", false) and peer.get("playing", false) and (peer.position as Vector3).distance_to(at) < 70.0: return false
	return true

func _about(at: Vector3, reach: float) -> int:
	return critters.alive.filter(func(e): return is_instance_valid(e.node) and e.node.position.distance_to(at) < reach).size()

func _soften(made: Dictionary) -> void:
	if made.name != "cultist": return
	made.full *= SOFT
	made.hp = made.full

func _stand(name_: String, at: Vector3) -> Vector3:
	var kind: Dictionary = critters.KINDS[name_]
	return at + Vector3(0, {"deathmoth": 3.5, "harvestman": 5.5, "archfiend": 15.0}.get(name_, float(kind.size) + 0.15), 0)

func _wake(camp: Dictionary) -> void:
	camp.live = 0
	# A city is solid only near you, and a moment after you come: nobody is stood where there is nothing yet, or in a wall.
	var spots: Array = []
	for i in camp.slots.size():
		var spot := _footing(camp, TAU * (i + 0.3) / camp.slots.size())
		if spot.is_finite(): spots.append(spot)
	if spots.size() * 2 < camp.slots.size():
		camp.wait = 0.4
		return
	camp.wait = 150.0
	for i in camp.slots.size():
		var name_ := who(biome, camp.slots[i])
		var made: Dictionary = world.request_creature(name_, _stand(name_, spots[i % spots.size()] + Vector3(0, 0, 0.5) * float(i / spots.size())))
		if made.is_empty(): continue
		_soften(made)
		made.camp = camp
		made.slot = camp.slots[i]
		camp.live += 1

func _footing(camp: Dictionary, a: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	for turn in [0.0, 0.5, -0.5, 1.1, -1.1]:
		for far in [0.6, 0.35]:
			var at: Vector3 = camp.at + Vector3(sin(a + turn), 0, cos(a + turn)) * float(camp.half) * far
			# The stones of a street are solid only under somebody: ask the rule that moves them.
			var stone: int = world.weave.firm(at)
			if stone == 0: continue
			var ask := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5, 0), at - Vector3(0, 2.5, 0), 3)
			ask.hit_from_inside = true
			var hit := space.intersect_ray(ask)
			if stone == 1:
				if not hit or hit.normal != Vector3.ZERO: return at
			elif hit and hit.normal.y > 0.6: return at
	return Vector3.INF

func _fell(entry: Dictionary) -> void:
	if entry.has("camp"):
		var camp: Dictionary = entry.camp
		camp.live -= 1
		if camp.live <= 0:
			camp.wait = 240.0
			critters._drop(entry.node.position + Vector3.UP, "ammo", GIFTS[randi() % GIFTS.size()])
			critters._drop(entry.node.position + Vector3.UP * 1.6, "health", 25)
	elif entry.has("lair"): entry.lair.live -= 1

# The world has changed: so do they, the near ones first.
func change(kind: int) -> void:
	if kind == biome: return
	biome = kind
	if critters == null or critters.net.on(): return
	changing.clear()
	var from: Vector3 = game.player.global_position
	for entry in critters.alive:
		if entry.has("camp") and is_instance_valid(entry.node): changing.append([entry.node.position.distance_to(from) / 55.0 + 0.15, entry])

func _become(entry: Dictionary) -> void:
	if not critters.alive.has(entry) or not is_instance_valid(entry.node): return
	var name_ := who(biome, entry.slot)
	if name_ == entry.name: return
	var at: Vector3 = entry.node.position
	var was: Dictionary = entry.kind
	critters._gore(at, Vector3.UP, 16, 7.0)
	critters.alive.erase(entry)
	entry.node.queue_free()
	var made: Dictionary = critters.spawn(name_, at + Vector3(0, float(critters.KINDS[name_].size) - float(was.size) + 0.1, 0))
	_soften(made)
	made.hp = made.full * clampf(entry.hp / entry.full, 0.05, 1.0)
	made.camp = entry.camp
	made.slot = entry.slot
	made.home = entry.home
	game._play_cue_3d("gore", at)

func update(delta: float, player: CharacterBody3D) -> void:
	for i in range(changing.size() - 1, -1, -1):
		changing[i][0] -= delta
		if changing[i][0] <= 0.0:
			_become(changing[i][1])
			changing.remove_at(i)
	tick -= delta
	if tick > 0.0: return
	tick = 0.25
	for entry in critters.alive:
		if entry.has("parts") and is_instance_valid(entry.node): critters.Beasts.dress(entry.parts, entry.lair.spec.fate if entry.has("lair") else world.coat_at(entry.node.position))
	if world.biome != biome: change(world.biome)
	var here := player.global_position
	for lair in lairs: _run(lair, here)
	_dead(here, player)
	# Never on top of you, never while you are only falling past, and not too many.
	if critters.alive.size() + (dead.size() / 2 if walking != null else 0) >= AT_ONCE or world.falling_in or world.on_moon or player.velocity.y < -14.0: return
	for camp in camps:
		if camp.wait > 0.0:
			camp.wait -= 0.25
			continue
		var far: float = camp.at.distance_to(here)
		if far < 13.0 or far > WAKE or absf(camp.at.y - here.y) > (6.0 if camp.has("low") else 22.0) or not _mine(camp.at): continue
		if critters.net.on() and _about(camp.at, 12.0) > 0:
			camp.wait = 60.0
			continue
		_wake(camp)
		return

# ---------------------------------------------------------------- the dead

# One crowd at a time, always the same bodies: a new one costs most of a frame, so they are made one a beat.
func _dead(here: Vector3, player: CharacterBody3D) -> void:
	if walking != null:
		if here.distance_to(walking.at) < walking.half + HORDES * 1.8:
			var up := 0
			for one in dead: if one.alive: up += 1
			if dead.size() < HORDE and not walking.done: _rise(here)
			elif up == 0:
				walking.wait = 200.0
				critters._drop(here + Vector3(0, 1.0, 0), "ammo", GIFTS[randi() % GIFTS.size()])
				critters._drop(here + Vector3(0, 1.6, 0), "health", 50)
				_lie()
			return
		walking.wait = 30.0
		_lie()
	for horde in hordes: horde.wait = maxf(0.0, horde.wait - 0.25)
	if world.falling_in or world.on_moon or player.velocity.y < -14.0: return
	for horde in hordes:
		if horde.wait > 0.0 or absf(horde.at.y - here.y) > 14.0 or here.distance_to(horde.at) > horde.half + HORDES or _calm(here): continue
		walking = horde
		walking.done = dead.size() >= HORDE
		for i in dead.size(): _send(dead[i], i, here)
		return

func _rise(here: Vector3) -> void:
	var one = world.Beast.new()
	one.set_meta("whole", true)
	one.set_meta("horde", true)
	world.add_child(one)
	one.setup(game, "dead" if dead.size() % 6 else "drowned", walking.at, walking.spots, walking.half)
	world.beasts.append(one)
	dead.append(one)
	_send(one, dead.size() - 1, here)
	if dead.size() >= HORDE: walking.done = true

func _send(one, i: int, here: Vector3) -> void:
	# Never on top of you, and not two in one place.
	var from: Array = walking.spots.filter(func(s): return s.distance_to(here) > 11.0)
	if from.is_empty(): from = walking.spots
	var spot: Vector3 = from[(i * 3) % from.size()]
	one.spots = walking.spots
	one.ground = walking.half + 12.0
	one.home = spot
	one.goal = spot
	one.visible = true
	one.process_mode = Node.PROCESS_MODE_INHERIT
	one.rouse(spot + Vector3(sin(i * 2.4), 0.4, cos(i * 2.4)) * Vector3(1.6, 1, 1.6))

func _lie() -> void:
	for one in dead:
		one.alive = false
		one.visible = false
		one.collision_layer = 0
		one.gone = 0.0
		one.process_mode = Node.PROCESS_MODE_DISABLED
	walking = null

# ---------------------------------------------------------------- the two lairs

func _run(lair: Dictionary, here: Vector3) -> void:
	lair.wait = maxf(0.0, lair.wait - 0.25)
	if critters.net.on(): lair.live = _about(lair.at, 45.0)
	var off: Vector3 = here - lair.at
	var inside := Vector2(off.x, off.z).length() < FLOOR and absf(off.y) < 7.0
	if lair.wave < 0:
		if inside and lair.wait <= 0.0 and critters.boss.is_empty() and _mine(lair.at):
			lair.wave = 0
			lair.wait = 1.5
			lair.live = 0
			game._narrate(lair.spec.name, 2.6, 3)
			game._play_cue_3d("growl", lair.at)
		return
	# Left, or fallen off: it all goes back to how it was.
	if off.length() > 95.0:
		lair.wave = -1
		lair.wait = 20.0
		for entry in critters.alive.duplicate():
			if entry.has("lair") and is_same(entry.lair, lair) and not critters.net.on():
				entry.node.queue_free()
				critters.alive.erase(entry)
		return
	if lair.live > 0 or lair.wait > 0.0: return
	if lair.wave < lair.spec.waves.size():
		var wave: Array = lair.spec.waves[lair.wave]
		lair.wave += 1
		lair.wait = 3.0
		for i in wave.size():
			var a: float = TAU * (i + 0.5) / wave.size() + lair.wave
			var at: Vector3 = lair.at + Vector3(sin(a), 0, cos(a)) * (10.5 if wave[i] != "queen" else 6.0)
			if at.distance_to(here) < 5.0: at = lair.at * 2.0 - at
			var made: Dictionary = world.request_creature(wave[i], _stand(wave[i], at))
			if made.is_empty(): continue
			_soften(made)
			made.lair = lair
			lair.live += 1
		return
	# It is over.
	lair.wave = -1
	lair.wait = 300.0
	game._narrate(lair.spec.last, 3.5, 3)
	game.fury_time = 30.0
	game.boost_time = maxf(game.boost_time, 30.0)
	for i in 4: critters._drop(lair.at + Vector3(cos(i * PI * 0.5) * 3.0, 3.0, sin(i * PI * 0.5) * 3.0), "ammo", GIFTS[(i * 5 + randi()) % GIFTS.size()])
	critters._drop(lair.at + Vector3(0, 4.0, 0), "health", 100)

func _lair(spec: Dictionary, index: int) -> void:
	var fits := func(at: Vector3, _out: Vector3, step: Dictionary) -> bool:
		for y in [-10.0, 0.0, 10.0, 21.0]:
			if not orbit.clear(at + Vector3(0, y, 0), REACH + 3.0 if y >= 0.0 else 14.0, 6.0, step.at): return false
		return true
	var spot: Dictionary = orbit.beside(spec.height, REACH, fits)
	if spot.is_empty(): return
	var at: Vector3 = spot.at
	orbit.solid.append([at, REACH + 4.0])
	var stone: Material = parts._stone([Color(0.40, 0.33, 0.24), Color(0.26, 0.23, 0.25)][index], ["mud_cracked_dry_03", "dark_rock"][index], 0.2, [0.45, 0.35][index])
	var carried: Material = orbit.skin([Color(0.40, 0.33, 0.24), Color(0.26, 0.23, 0.25)][index], ["mud_cracked_dry_03", "dark_rock"][index], 0.2, 0.4)
	var edge: Material = orbit.skin([Color(0.72, 0.48, 0.16), Color(0.50, 0.14, 0.10)][index], "metal_plate", 0.5, 0.6)
	orbit.crossing(spot, REACH, stone)
	var node := Node3D.new()
	node.position = at
	node.set_meta("whole", true)
	add_child(node)
	world.weave._drum(node, Vector3.ZERO, FLOOR, 1.6, stone)
	node.get_child(node.get_child_count() - 1).set_meta("fate", spec.fate)
	parts._mesh(node, Vector3(0, -0.02, 0), orbit._hoop(FLOOR, 0.14), edge)
	var foot := Node3D.new()
	foot.position = Vector3(0, -1.2, 0)
	node.add_child(foot)
	world._root(foot, {"id": 800 + index, "piece": "ruin", "band": "wild", "half": 11.5, "at": at})
	_ring(node, at, carried, edge, index)
	if index == 0: _hive(node, edge)
	else: _altar(node, edge)
	lairs.append({"spec": spec, "at": at, "wave": -1, "live": 0, "wait": 0.0, "node": node, "ring": orbit.rings[-1][0]})

# The floor round the floor, going slowly by, in six pieces with a stride between them.
func _ring(node: Node3D, at: Vector3, stone: Material, edge: Material, index: int) -> void:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 0
	body.sync_to_physics = false
	body.set_meta("slick", true)
	body.set_meta("whole", true)
	body.position = at
	add_child(body)
	var from := FLOOR + 0.5
	for k in 6:
		for part in 2:
			var points := PackedVector3Array()
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			var a0 := (k + part * 0.44 + 0.03) * TAU / 6.0
			var row: Array = []
			for j in 5:
				var a := a0 + j / 4.0 * 0.44 * TAU / 6.0
				var p := func(r: float, y: float) -> Vector3: return Vector3(sin(a) * r, y, cos(a) * r)
				row.append([p.call(from, 0.0), p.call(REACH, 0.0), p.call(REACH - 0.7, -1.3), p.call(from + 0.5, -1.3)])
				points.append_array(PackedVector3Array(row[-1]))
			for j in 4:
				for side in 4:
					var n := (side + 1) % 4
					for v in [row[j][side], row[j + 1][n], row[j + 1][side], row[j][side], row[j][n], row[j + 1][n]]: tool.add_vertex(v)
			for cap in [row[0], row[4]]:
				for v in [cap[0], cap[1], cap[2], cap[0], cap[2], cap[3]]: tool.add_vertex(v)
			tool.generate_normals()
			parts._mesh(body, Vector3.ZERO, tool.commit(), stone)
			var hull := ConvexPolygonShape3D.new()
			hull.points = points
			var held := CollisionShape3D.new()
			held.shape = hull
			body.add_child(held)
		# A post on each, with a light.
		var way := Vector3(sin((k + 0.47) * TAU / 6.0), 0, cos((k + 0.47) * TAU / 6.0))
		parts._mesh(body, way * (REACH - 0.9) + Vector3(0, 1.3, 0), world.box_mesh(Vector3(0.35, 2.6, 0.35)), edge)
		parts._ball(body, way * (REACH - 0.9) + Vector3(0, 2.9, 0), 0.36, parts._glow([Color(1.0, 0.7, 0.2), Color(1.0, 0.25, 0.1)][index]))
	orbit.rings.append([body, [0.07, -0.09][index]])

const COMB := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 p;
varying float seed;
void vertex() { p = VERTEX; seed = INSTANCE_CUSTOM.x; }
void fragment() {
	float n = texture(grain, UV * 0.7 + seed).g;
	float deep = smoothstep(0.35, -0.5, p.y);
	float full = step(0.55, seed);
	vec3 wax = mix(vec3(0.46, 0.28, 0.08), vec3(0.20, 0.10, 0.03), deep) * (0.5 + 0.9 * n);
	vec3 honey = vec3(1.0, 0.52, 0.08) * (0.35 + 0.65 * n) * (0.75 + 0.25 * sin(TIME * 0.7 + seed * 40.0));
	ALBEDO = mix(wax, honey * 0.4, full * step(0.5, COLOR.r));
	EMISSION = honey * full * step(0.5, COLOR.r) * 0.55 + wax * 0.05;
	ROUGHNESS = mix(0.65, 0.12, step(0.5, COLOR.r));
	SPECULAR = 0.6;
}
"""
func _hive(node: Node3D, _edge: Material) -> void:
	# A cell of comb: six walls, and a skin over the honey a little way in.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var a := Vector3(cos(k * PI / 3.0), 0, sin(k * PI / 3.0))
		var b := Vector3(cos((k + 1) * PI / 3.0), 0, sin((k + 1) * PI / 3.0))
		for ring in [[a * 1.0, b * 1.0, 0.5, 0.5, 0.80], [a * 0.80, b * 0.80, 0.5, -0.5, 0.80]]:
			var v: Array = [ring[0] + Vector3(0, ring[2], 0), ring[1] + Vector3(0, ring[2], 0), ring[1] * (0.8 if ring[3] == 0.5 else 1.0) + Vector3(0, ring[3], 0), ring[0] * (0.8 if ring[3] == 0.5 else 1.0) + Vector3(0, ring[3], 0)]
			for i in [0, 1, 2, 0, 2, 3]:
				tool.set_color(Color(0, 0, 0))
				tool.set_uv(Vector2(v[i].x, v[i].z + v[i].y))
				tool.add_vertex(v[i])
		for w in [Vector3.ZERO, a * 0.8, b * 0.8]:
			tool.set_color(Color(1, 0, 0))
			tool.set_uv(Vector2(w.x, w.z) * 0.6)
			tool.add_vertex(w + Vector3(0, 0.12, 0))
	tool.generate_normals()
	var cells: Array = []
	# A great shell of it standing behind, open to the way you came and to the sky.
	for i in range(-15, 16):
		for j in range(0, 12):
			var up := j * 1.52 + 0.4
			var bend := deg_to_rad(up * 3.1)
			var r := 25.2 * cos(bend * 0.62)
			var a := (i + 0.5 * (j % 2)) * 1.76 / 25.2
			var ragged := absf(a) > 0.86 - 0.02 * j + 0.10 * sin(j * 2.3 + signf(a)) or (j > 8 and rng.randf() < 0.35)
			if ragged or rng.randf() < 0.05: continue
			var at := Vector3(sin(a) * r, up, cos(a) * r)
			var inward := -Vector3(sin(a), bend * 0.55, cos(a)).normalized()
			var side := Vector3.UP.cross(inward).normalized()
			cells.append([Transform3D(Basis(side, inward, side.cross(inward)).rotated(inward, PI / 6.0) * Basis.from_scale(Vector3(1.0, rng.randf_range(1.6, 3.2), 1.0)), at), rng.randf()])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = tool.commit()
	many.instance_count = cells.size()
	for i in cells.size():
		many.set_instance_transform(i, cells[i][0])
		many.set_instance_custom_data(i, Color(cells[i][1], 0, 0, 0))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	var look: ShaderMaterial = parts._code("comb", COMB)
	look.set_shader_parameter("grain", load("res://art/surface/painted_plaster_wall_a.jpg"))
	shown.material_override = look
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(shown)
	# Something laid them. They are warm.
	var shell: StandardMaterial3D = parts._once(["egg"], func():
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(0.72, 0.60, 0.42)
		made.albedo_texture = load("res://art/surface/painted_plaster_wall_a.jpg")
		made.roughness = 0.18
		made.emission_enabled = true
		made.emission = Color(0.5, 0.20, 0.03)
		made.emission_energy_multiplier = 0.5
		return made)
	for k in 26:
		var a := rng.randf() * TAU
		var r := FLOOR - 1.0 - rng.randf() * 1.8
		if absf(angle_difference(a, 0.0)) > 2.2: continue
		var egg: MeshInstance3D = parts._ball(node, Vector3(sin(a) * r, 0.45, cos(a) * r), 0.5, shell)
		egg.scale = Vector3(1.0, 1.5, 1.0) * rng.randf_range(0.6, 1.25)
		egg.rotation = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	world.folds._lamp(node, Vector3(0, 7, 6), Color(1.0, 0.66, 0.28), 30.0, 2.2)

const SUN := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D rag : repeat_enable, filter_linear_mipmap;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.x, q.y) / 6.28318;
	float n = texture(rag, vec2(a * 3.0, r * 0.35 - TIME * 0.03)).g * 0.6 + texture(rag, vec2(a * 7.0, r * 0.8 - TIME * 0.05)).g * 0.4;
	float ring = smoothstep(0.30, 0.335, r) * exp(-(r - 0.33) * 5.5) * (0.35 + 1.3 * n);
	float rays = pow(n, 3.0) * smoothstep(1.0, 0.33, r) * smoothstep(0.30, 0.34, r);
	ALBEDO = mix(vec3(1.0, 0.16, 0.05), vec3(1.0, 0.72, 0.42), ring) * (ring + rays * 1.4) * smoothstep(1.0, 0.7, r);
}
"""
func _altar(node: Node3D, edge: Material) -> void:
	var dark: Material = parts._stone(Color(0.22, 0.20, 0.23), "dark_rock", 0.3, 0.4)
	# Steps to a table that has been used.
	for k in 2: world.weave._drum(node, Vector3(0, 0.3 * (k + 1), 0), 3.4 - k * 0.8, 0.3, dark)
	parts._block(node, Vector3(0, 1.1, 0), Vector3(3.2, 1.0, 1.5), dark)
	parts._mesh(node, Vector3(0, 1.62, 0), world.box_mesh(Vector3(3.5, 0.14, 1.8)), edge)
	for k in 9: world._candle(node, Vector3(-1.45 + k * 0.36, 1.69, 0.5 * (1.0 if k % 2 else -1.0)), 0.25 + 0.12 * (k % 3))
	# A circle of candles, and the stones that lean over it.
	for k in 28:
		var a := TAU * k / 28.0
		world._candle(node, Vector3(sin(a) * 8.0, 0, cos(a) * 8.0), 0.3 + 0.14 * (k % 4))
	for k in 9:
		var a := TAU * (k + 0.5) / 9.0
		var tall := 6.5 + 1.8 * (k % 3)
		parts._block(node, Vector3(sin(a) * 13.3, tall * 0.5 - 0.4, cos(a) * 13.3), Vector3(1.9, tall, 1.0), dark, Vector3(-0.15, a, 0.04 * (k % 3 - 1)))
		parts._mesh(node, Vector3(sin(a) * 12.75, tall * 0.55, cos(a) * 12.75), world.box_mesh(Vector3(0.22, tall * 0.5, 0.06)), parts._glow(Color(0.9, 0.14, 0.05))).rotation = Vector3(-0.15, a, 0.0)
	# What they look up at: a sun that has gone out, in three hoops of iron.
	var up := Vector3(0, 27, 0)
	parts._ball(node, up, 3.9, parts._glow(Color(0.01, 0.0, 0.01)))
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * 24.0
	var look: ShaderMaterial = parts._code("dead sun", SUN)
	look.set_shader_parameter("rag", load("res://art/surface/rock_face_a.jpg"))
	parts._mesh(node, up, sheet, look)
	for k in 3:
		var hoop: MeshInstance3D = parts._mesh(node, up, orbit._hoop(7.0 + k * 2.6, 0.24, 96), edge)
		hoop.rotation = Vector3(k * 0.8, 0, k * 0.6)
		parts.spinners.append([hoop, Vector3(0.4, 0.15 + k * 0.3, 1.0).normalized(), 0.16 + 0.07 * k])
	world.folds._lamp(node, Vector3(0, 8, 0), Color(1.0, 0.32, 0.16), 30.0, 2.8)

func loot() -> Array:
	var out: Array = []
	for i in lairs.size():
		for k in 3:
			var a := TAU * (k + 0.2) / 3.0
			out.append({"pos": lairs[i].at + Vector3(sin(a) * 11.5, 0.8, cos(a) * 11.5), "kind": [["flame", "freeze", "health"], ["lightning", "plasma", "health"]][i][k], "fixed": true})
	return out
