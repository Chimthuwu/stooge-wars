extends RefCounted
# THE EXPANSE: what the Undercrypt is the inside of. Every way out of the crypt used to be a chain of
# bare 9 m slabs over the void; now each is a built place in the crypt's own stone (sky/hell_build.gd),
# and the places join up, so the outside reads as one enormous ruin you can see across and walk across.
#
#   THE SHATTERED CLOISTER   east: a causeway under broken arches to a roofless cloister, a gathering in
#                            its court; a ramped bridge on to the Chain Court (the elite's island)
#   THE WATCHING SPIRE       north of the cloister on a tall aqueduct: a tower climbed by the stones set
#                            round its faces, a lookout over everything; the processional span joins it to
#                            the Ossuary's gate, so the first way out arrives here
#   THE TURNING CHOIR        south-east: a hub whose two great spans turn (sky/hell_reality.gd). Each span
#                            meets one of two landing stubs; which ones is the world's layout, and the
#                            percussion monkey's fifth clap changes it
#   THE HANGING BROOD        west: a silk-furred bridge to a hollow tower full of the wrapped, then a line
#                            of hung stones down to the Drowned Chamber, which can be hauled up to the
#                            Brood Crown instead; a fixed way of stepping stones always remains
#   THE WATCHING EXPANSE     south: the processional causeway to the Guardian's Domain through a gatehouse
#                            of hooded colossi, statues all along it, and one figure standing at the far end
#
# Every walkable surface is a box of collision with the drawn stone laid exactly over it, and every edge
# of the topology is listed in `graph` (nodes are places, edges carry what they need), which the reality
# module validates for each layout and the tests walk.
#
# Coordinates are the level's own (level.at): x east, z south, 0 the crypt's floor.

const Build = preload("res://sky/hell_build.gd")
const Eyes = preload("res://sky/eyes.gd")
const Tricks = preload("res://sky/hell_tricks.gd")
const Reality = preload("res://sky/hell_reality.gd")
const Gore = preload("res://sky/hell_gore.gd")
const Bugs = preload("res://sky/hell_bugs.gd")

const WITCH := Color(0.25, 1.0, 0.72)
const VIOLET := Color(0.55, 0.28, 1.0)

var level
var world
var b                         # the stone builder
var figures: Array = []       # watching figures: {node, mode, home, gone, seen}
var reality                   # sky/hell_reality.gd, owned by the level
var choir_center := Vector3.ZERO

func P(x: float, y: float, z: float) -> Vector3:
	return level.at(x, y, z)

func build(owner_level) -> void:
	level = owner_level
	world = level.world
	b = Build.new(level, level.root, "Expanse")
	reality = level.reality
	_east()
	_cloister()
	_bell_walk()
	_spire()
	_processional()
	_chain_bridge()
	_choir()
	_brood()
	_south()
	_graph()
	b.finish()

# ---------------------------------------------------------------- small things

func _lamp(at: Vector3, colour: Color, energy := 2.4, reach := 18.0, key := "lamps") -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = colour
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	lamp.set_meta("energy", energy)
	b.root.add_child(lamp)
	level.lights.append(lamp)
	# What the light hangs from: an iron cage with a cold flame in it.
	var s = b.sc(key)
	s.tube([[at + Vector3(0, 0.5, 0), 0.03, 0.03], [at + Vector3(0, 3.0, 0), 0.03, 0.03]], Build.IRON, 4)
	for k in 4:
		var a := k * TAU / 4.0
		s.tube([[at + Vector3(0, 0.45, 0), 0.02, 0.02], [at + Vector3(cos(a) * 0.22, 0.0, sin(a) * 0.22), 0.02, 0.02], [at + Vector3(0, -0.35, 0), 0.02, 0.02]], Build.IRON, 3)
	s.blob(at, Vector3(0.1, 0.16, 0.1), Color(colour.r, colour.g, colour.b, 0.0), 0.0, 3, 6)

# A figure in a robe, standing somewhere it should not be able to be: no collision, nothing to shoot.
# mode: "still" watches and stays; "vanish" is gone when you come within `near`; "unseen" turns to face
# you only when you are not looking at it.
func _figure(foot: Vector3, facing: Vector3, mode: String, near := 12.0, grow := 1.0) -> Node3D:
	var node := Tricks._hooded(foot.x * 0.37 + foot.z * 0.11)
	b.root.add_child(node)
	node.position = foot
	node.scale = Vector3.ONE * grow
	node.rotation.y = atan2(-facing.x, -facing.z)
	figures.append({"node": node, "mode": mode, "near": near, "gone": false})
	return node

func _eye(at: Vector3, wide: float, facing: Vector3, tint := WITCH) -> void:
	var eye := Eyes.eye(wide, tint, 1.0)
	b.root.add_child(eye)
	eye.position = at
	eye.rotation.y = atan2(facing.x, facing.z)
	level.eyes.append({"node": eye, "open": 1.0})

# Under a deck, the bridge's own: piers down into the dark at `every` metres and the arches between them.
func _underside(key: String, a: Vector3, c: Vector3, width: float, depth: float, every := 12.0, salt := 1.0) -> void:
	var run := Vector3(c.x - a.x, 0, c.z - a.z)
	var count := maxi(1, int(run.length() / every))
	var side := run.normalized().cross(Vector3.UP)
	var tops: Array = []
	for i in range(1, count):
		var t := float(i) / count
		var top := a.lerp(c, t) - Vector3(0, 1.7, 0)
		tops.append(top)
		b.pier(key, top, depth * (0.8 + 0.4 * Build.rand(i, salt)), 1.1)
	# Arches between the piers, both faces, their crowns just under the deck.
	var ends: Array = [a - Vector3(0, 1.7, 0)] + tops + [c - Vector3(0, 1.7, 0)]
	for i in ends.size() - 1:
		var p: Vector3 = ends[i]
		var q: Vector3 = ends[i + 1]
		var span := p.distance_to(q)
		for s in [-1.0, 1.0]:
			var o: Vector3 = side * s * (width * 0.5 - 0.3)
			b.arch(key, p + o - Vector3(0, span * 0.45, 0), q + o - Vector3(0, span * 0.45, 0), span * 0.45, 0.6, 0.7, salt + i * 3.0 + s)

# A bridge: the walk, its parapets (with their falls), and its underside.
func _bridge(key: String, a: Vector3, c: Vector3, width: float, label: String, depth := 40.0, salt := 1.0, rails := true) -> void:
	b.walk(key, a, c, width, 1.6, label)
	var run := Vector3(c.x - a.x, 0, c.z - a.z)
	var side := run.normalized().cross(Vector3.UP)
	var inset := run.normalized() * 1.2
	if rails:
		for s in [-1.0, 1.0]:
			var o: Vector3 = side * s * (width * 0.5 - 0.28)
			b.parapet(key, a + inset + o, c - inset + o, salt + s * 7.0)
	_underside(key, a, c, width, depth, 12.0, salt)

# ---------------------------------------------------------------- east: the cloister

func _east() -> void:
	# The causeway from the crypt's east door, under two arches still standing.
	_bridge("east causeway", P(25, 0, 0), P(60, 0, 0), 10.0, "east causeway", 46.0, 3.0)
	for x in [38.0, 51.0]:
		for s in [-1.0, 1.0]:
			b.wall("east causeway", P(x, 2.6, s * 4.2), Vector3(1.2, 5.2, 1.2), 0.0, Build.STONE)
		b.arch("east causeway", P(x, 5.2, -4.2), P(x, 5.2, 4.2), 2.6, 1.3, 0.55, x)
	_lamp(P(44.5, 4.6, 0), Color(0.42, 0.85, 0.72), 2.0, 16.0, "east causeway")

func _cloister() -> void:
	var key := "cloister"
	b.deck(key, P(80, 0, 0), Vector2(40, 40), 2.4, "cloister floor")
	_underside("cloister under", P(62, 0, 0), P(98, 0, 0), 30.0, 70.0, 12.0, 9.0)
	# The arcade: piers every eight metres round a square, the middle of each side open, and the arches
	# between them. No roof: it fell in.
	var ring: Array = []
	for i in 5:
		var u := -16.0 + 8.0 * i
		ring.append([u, -16.0])
		ring.append([u, 16.0])
		if i > 0 and i < 4:
			ring.append([-16.0, u])
			ring.append([16.0, u])
	for p in ring:
		if absf(p[0]) < 1.0 or absf(p[1]) < 1.0:
			continue          # the four ways in
		b.wall(key, P(80 + p[0], 3.0, p[1]), Vector3(1.4, 6.0, 1.4), 0.0, Build.STONE)
	for side in 4:
		for i in 4:
			var u0 := -16.0 + 8.0 * i
			var u1 := u0 + 8.0
			if (i == 1 and true) or i == 2:
				if absf(u1) < 1.0 or absf(u0) < 1.0:
					continue
			var at := func(u: float) -> Vector3:
				match side:
					0: return P(80 + u, 6.0, -16)
					1: return P(80 + u, 6.0, 16)
					2: return P(64, 6.0, u)
				return P(96, 6.0, u)
			b.arch(key, at.call(u0), at.call(u1), 3.0, 1.4, 0.6, side * 11.0 + i)
			# What is left of the wall that stood on the arches, here and there.
			if Build.rand(side, i) < 0.45:
				var mid: Vector3 = (at.call(u0) + at.call(u1)) * 0.5 + Vector3(0, 4.4, 0)
				b.ornament(key, mid, Vector3(7.6 if side < 2 else 1.3, 2.6 * (0.4 + Build.rand(i, side + 3)), 1.3 if side < 2 else 7.6))
	# The court: a gathering, kneeling round an eye in the floor. They are not there when you reach them.
	var well := Eyes.sigil(9.0, VIOLET, 0.85)
	well.position = P(80, 0.08, 0)
	b.root.add_child(well)
	_eye(P(80, 0.2, 0) + Vector3(0, 0.01, 0), 2.6, Vector3.UP)
	for k in 5:
		var a := k * TAU / 5.0 + 0.4
		var foot := P(80 + cos(a) * 4.6, 0.02, sin(a) * 4.6)
		var f := _figure(foot, P(80, 0, 0) - foot, "vanish", 7.0, 0.92)
		f.rotation.x = 0.0
	for s in [-1.0, 1.0]:
		b.hooded(key, P(97.5, 0, s * 5.0), Vector3(1, 0, 0), 3.4)
	_lamp(P(80, 5.5, -10), Color(0.62, 0.45, 0.95), 2.4, 20.0, key)
	_lamp(P(80, 5.5, 10), Color(0.42, 0.85, 0.72), 2.0, 18.0, key)
	level._loot(P(66, 0, 14), "health")
	level._loot(P(94, 0, -14), "ammo")
	level._encounter("cloister", P(80, 0, 0), 26.0, [["cultist", Vector3(0, 1.2, -13)], ["cultist", Vector3(-5, 1.2, -12)], ["cultist", Vector3(5, 1.2, -12)]])

# ---------------------------------------------------------------- north: the watching spire

func _spire() -> void:
	var key := "spire"
	# The aqueduct from the cloister's north side: tall piers, the deepest in the expanse.
	_bridge("aqueduct", P(80, 0, -19), P(80, 0, -62), 8.0, "aqueduct", 90.0, 21.0)
	b.deck(key, P(80, 0, -75), Vector2(28, 28), 2.4, "spire base")
	_underside("spire under", P(68, 0, -75), P(92, 0, -75), 22.0, 60.0, 12.0, 23.0)
	# The tower: solid, 19.5 m, climbed by the stones round its faces, each a jump above the last.
	b.wall(key, P(80, 9.75, -75), Vector3(12, 19.5, 12))
	var steps: Array = []
	var h := 1.5
	for face in 4:
		for n in 3:
			var c: Vector3
			match face:
				0: c = P(72.5, 0, -71 - 4 * n)        # west face, going north
				1: c = P(75 + 4 * n, 0, -82.5)        # north face, going east
				2: c = P(87.5, 0, -79 + 4 * n)        # east face, going south
				_: c = P(83 - 4 * n, 0, -67.5)        # south face, going west
			var size := Vector2(3.0, 3.4) if face % 2 == 0 else Vector2(3.4, 3.0)
			b.deck(key, c + Vector3(0, h, 0), size, 1.0, "spire step %d" % steps.size())
			steps.append(c + Vector3(0, h, 0))
			h += 1.5
	var top := P(80, 19.5, -75)
	level.platforms.append({"name": "spire lookout", "top": top, "size": Vector2(12, 12)})
	for s in 4:
		var out: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][s]
		var along := Vector3(out.z, 0, out.x)
		if s == 2:
			continue          # the side the stones come up
		b.parapet(key, top + out * 5.7 - along * 5.0, top + out * 5.7 + along * 5.0, 40.0 + s, 1.0, 0.18)
	_figure(top + Vector3(3.5, 0, 3.5), Vector3(-0.3, 0, 1), "still")
	_eye(top + Vector3(0, 6.0, 0), 4.5, Vector3(-0.5, 0, 1), VIOLET)
	level._loot(top + Vector3(-2, 0, -2), "energy")
	level._loot(top + Vector3(2, 0, -2), "health")
	level._sigil_prize(top + Vector3(-3, 0, 2))
	level.routes["spire_climb"] = [P(68, 0, -70)] + steps + [top]
	_lamp(P(80, 21.5, -75), Color(0.42, 0.85, 0.72), 2.6, 22.0, key)
	# Skitters wait on the tower's own walls; a moth keeps the lookout.
	level._encounter("spire", P(80, 0, -75), 24.0, [["skitter", Vector3(-6.4, 4, 2), "wall"], ["skitter", Vector3(6.4, 7, -2), "wall"], ["deathmoth", Vector3(0, 22, 4)]])

# The processional span: from the Ossuary's gate, across the dark, to the spire's base. This is the first
# thing you walk out on, so it is the first thing that shows you how far the place goes.
func _processional() -> void:
	_bridge("processional", P(40, 0, -133), P(70, 0, -86), 8.0, "processional span", 70.0, 31.0)
	# At the far end, standing where the span meets the spire, one of them, watching you come out.
	_figure(P(67.5, 0.02, -88.5), P(40, 0, -133) - P(67.5, 0, -88.5), "vanish", 14.0, 1.05)
	b.hooded("processional", P(43.5, 0, -127.0), Vector3(0.53, 0, 0.85), 3.0)
	level.routes["viaduct"] = [P(18, 0, -136), P(37, 0, -136), P(43, 0, -131), P(55, 0, -110), P(68, 0, -88), P(68, 0, -64), P(80, 0, -60),
		P(80, 0, -30), P(80, 0, -8), P(90, 0, 0), P(102, 0.5, 0), P(132, 9, 0), P(150, 9, 0)]

# ---------------------------------------------------------------- the chain court bridge

func _chain_bridge() -> void:
	_bridge("chain bridge", P(100, 0, 0), P(133, 9, 0), 9.0, "chain bridge", 50.0, 41.0)
	level.routes["east"] = [P(26, 0, 0), P(45, 0, 0), P(62, 0, 0), P(80, 0, 0), P(98, 0, 0), P(116, 4.5, 0), P(133, 9, 0), P(150, 9, 0)]

# ---------------------------------------------------------------- south-east: the turning choir

const CHOIR := Vector3(100, 2, 58)
const SPAN := 22.0

func _choir() -> void:
	var key := "choir"
	var hub := P(CHOIR.x, CHOIR.y, CHOIR.z)
	choir_center = hub
	b.deck(key, hub, Vector2(24, 24), 2.4, "turning choir")
	_underside("choir under", hub + Vector3(-10, 0, 0), hub + Vector3(10, 0, 0), 20.0, 60.0, 10.0, 51.0)
	# Its impossible half: a stair hung upside down over the hub, climbing into nothing, and another the
	# right way up beside it that ends in the air. Drawn only, all of it well over your head.
	var s = b.sc("choir above")
	for n in 10:
		var p := hub + Vector3(-8 + n * 1.6, 14.0 - n * 0.9, -4)
		s.plate(p, Vector3(1.5, 0.3, 4.0), Build.shade(Build.CUT, 0.8 + 0.2 * Build.rand(n, 2.0)), 0.01)
		s.plate(p + Vector3(0, 0.45, 0), Vector3(1.5, 0.6, 4.0), Build.shade(Build.STONE, 0.7), 0.01)
		var q := hub + Vector3(8 - n * 1.6, 7.0 + n * 0.9, 5)
		s.plate(q, Vector3(1.5, 0.3, 4.0), Build.shade(Build.CUT, 0.8 + 0.2 * Build.rand(n, 3.0)), 0.01)
	for c in [Vector3(-11, 0, -11), Vector3(11, 0, -11), Vector3(-11, 0, 11), Vector3(11, 0, 11)]:
		b.wall(key, hub + c + Vector3(0, 3.5, 0), Vector3(1.4, 7.0, 1.4))
	b.hooded(key, hub + Vector3(0, 0, 9.5), Vector3(0, 0, -1), 4.2)
	_eye(hub + Vector3(0, 9.0, 11.5), 5.0, Vector3(0, 0, -1), VIOLET)
	_lamp(hub + Vector3(0, 6.0, 0), Color(0.62, 0.45, 0.95), 2.6, 22.0, key)

	# The two spans and their four stubs. A stub is a short landing with its own fixed way on; a span reaches
	# one stub at a time.
	var pivot_a := hub + Vector3(0, 0, -12)          # north edge
	var pivot_b := hub + Vector3(-12, 0, 0)          # west edge
	var to_n := (P(80, 0, 20) - pivot_a)
	var to_ne := (P(150, 0, 17) - pivot_a)
	var to_w := (P(12, 0, 72) - pivot_b)
	var to_sw := (P(36, 0, 132) - pivot_b)
	var heading := func(v: Vector3) -> float: return atan2(v.x, v.z)
	var stub := func(pivot: Vector3, dir: Vector3, label: String) -> Vector3:
		var d := Vector3(dir.x, 0, dir.z).normalized()
		var c: Vector3 = pivot + d * (SPAN + 3.0)
		b.deck(key + " stubs", c, Vector2(6, 6), 2.0, label, atan2(d.x, d.z))
		b.pier(key + " stubs", c - Vector3(0, 2.0, 0), 50.0, 1.2)
		return c
	var n_stub: Vector3 = stub.call(pivot_a, to_n, "choir stub north")
	var ne_stub: Vector3 = stub.call(pivot_a, to_ne, "choir stub east")
	var w_stub: Vector3 = stub.call(pivot_b, to_w, "choir stub west")
	var sw_stub: Vector3 = stub.call(pivot_b, to_sw, "choir stub south")
	# Their fixed ways on.
	var edge := func(from: Vector3, to: Vector3) -> Vector3:
		var d := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
		return from + d * 2.6
	_bridge("choir ways", edge.call(n_stub, P(80, 0, 18)), P(80, 0, 18), 6.0, "choir way to the cloister", 40.0, 61.0)
	_bridge("choir ways", edge.call(ne_stub, P(146, 9, 16)), P(146, 9, 16), 6.0, "choir way to the chain court", 40.0, 62.0)
	_bridge("choir ways 2", edge.call(w_stub, P(12, 0, 72)), P(12, 0, 72), 6.0, "choir way to the gatehouse", 50.0, 63.0)
	_bridge("choir ways 2", edge.call(sw_stub, P(22, 0, 133)), P(22, 0, 133), 6.0, "choir way to the domain", 50.0, 64.0)
	level.routes["east_to_domain"] = [P(150, 9, 0), P(146, 9, 16), ne_stub]
	# The spans themselves belong to the reality module: it owns their bodies and turns them.
	var sector: Dictionary = reality.sector("choir", "THE TURNING CHOIR", hub, 70.0)
	reality.pivot(sector, "span north", pivot_a, SPAN, 6.0, [heading.call(to_n), heading.call(to_ne)])
	reality.pivot(sector, "span west", pivot_b, SPAN, 6.0, [heading.call(to_sw), heading.call(to_w)])
	# Four arrangements: [north span, west span] = which stub each meets.
	reality.layouts(sector, [[0, 0], [1, 1], [1, 0], [0, 1]])
	# Where a monkey may stand: on the hub, clear of both spans, in view of anyone near.
	sector.stages = [hub + Vector3(6, 0, 6), hub + Vector3(-6, 0, 6), hub + Vector3(6, 0, -5), n_stub, w_stub]
	level.routes["choir_hub"] = [P(80, 0, 14), n_stub, pivot_a + (n_stub - pivot_a) * 0.5, hub]
	level.routes["choir_n"] = n_stub
	level.routes["choir_ne"] = ne_stub
	level.routes["choir_w"] = w_stub
	level.routes["choir_sw"] = sw_stub
	level._encounter("choir", hub, 22.0, [["cultist", Vector3(-6, 1.2, 8)], ["cultist", Vector3(6, 1.2, 8)], ["deathmoth", Vector3(0, 8, 0)]])

# ---------------------------------------------------------------- west: the hanging brood

const LINE_X := [-92.0, -101.0, -110.0, -119.0, -128.0]
const LINE_LOW := [-0.8, -1.8, -2.8, -3.8, -4.4]
const LINE_HIGH := [1.2, 3.0, 4.8, 6.6, 8.4]

func _brood() -> void:
	var key := "brood"
	_bridge("silk bridge", P(-25, 0, 0), P(-58, 0, 0), 5.0, "silk bridge", 40.0, 71.0)
	# Silk, over everything on it: strands between the posts, and from the rails down into the dark.
	var s = b.sc("silk")
	for i in 9:
		var x := -28.0 - i * 3.6
		for side in [-1.0, 1.0]:
			var post := P(x, 1.6 + 0.4 * Build.rand(i, side), side * 2.3)
			s.tube([[post - Vector3(0, 1.6, 0), 0.05, 0.05], [post, 0.04, 0.04]], Build.SILK, 4)
			var next := P(x - 3.6, 1.6, side * 2.3)
			s.tube([[post, 0.012, 0.012], [(post + next) * 0.5 + Vector3(0, -0.45, 0), 0.01, 0.01], [next, 0.012, 0.012]], Build.SILK, 3)
			if i % 3 == 1:
				var hang := post + Vector3(0, -1.8 - 8.0 * Build.rand(i, 4.0), side * 0.6)
				s.tube([[post - Vector3(0, 1.6, 0), 0.01, 0.01], [hang, 0.008, 0.008]], Build.SILK, 3)
				s.blob(hang, Vector3(0.35, 0.6, 0.35), Build.SILK, 0.2, 4, 7)
	b.deck(key, P(-72, 0, 0), Vector2(28, 28), 2.4, "brood base")
	_underside("brood under", P(-84, 0, 0), P(-60, 0, 0), 22.0, 70.0, 12.0, 73.0)
	# The hollow tower: four walls, a door through each of the east and west sides, open to the sky.
	for face in 4:
		var out: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][face]
		var c := P(-72, 0, 0) + out * 7.4
		if face < 2:
			for z in [-5.25, 5.25]:
				b.wall(key, c + Vector3(0, 8, z), Vector3(1.2, 16, 5.5))
			b.wall(key, c + Vector3(0, 11.5, 0), Vector3(1.2, 9.0, 5.0))
			b.arch(key, c + Vector3(0, 4.0, -2.5), c + Vector3(0, 4.0, 2.5), 2.6, 1.6, 0.5, face * 3.0)
		else:
			b.wall(key, c + Vector3(0, 8, 0), Vector3(16, 16, 1.2))
	# The wrapped, hung from the top of the walls.
	for k in 5:
		var a := k * 1.3
		level._sleeper(P(-72 + cos(a) * 4.0, 16.0, sin(a) * 4.0), 4.0 + 3.0 * Build.rand(k, 9.0), 40 + k)
	var web = b.sc("silk")
	for k in 7:
		var a := k * TAU / 7.0
		var rim := P(-72 + cos(a) * 7.0, 15.8, sin(a) * 7.0)
		web.tube([[rim, 0.02, 0.02], [P(-72, 12.0, 0), 0.02, 0.02]], Build.SILK, 3)
		web.blob(rim + Vector3(0, -2.0 - 3.0 * Build.rand(k, 1.0), 0), Vector3(0.5, 0.9, 0.5), Build.SILK, 0.25, 4, 7)
	_lamp(P(-72, 4.5, 0), Color(0.42, 0.85, 0.72), 1.8, 14.0, key)
	level._loot(P(-66, 0, 9), "health")
	level._encounter("brood", P(-72, 0, 0), 18.0, [["skitter", Vector3(6.2, 3, -3), "wall"], ["skitter", Vector3(-6.2, 4, 3), "wall"], ["harvestman", Vector3(0, 9, 0)], ["centipede", Vector3(0, 1.2, 10)]])

	# The hung line: five stones on cables from nothing. Low, they step down to the Drowned Chamber; hauled
	# up, they climb to the Brood Crown. The reality module owns their bodies and their heights.
	var sector: Dictionary = reality.sector("brood", "THE HANGING BROOD", P(-105, 0, 0), 55.0)
	for i in LINE_X.size():
		reality.lift(sector, "hung stone %d" % i, P(LINE_X[i], 0, 0), Vector2(6, 6), [LINE_LOW[i], LINE_HIGH[i]])
	reality.layouts(sector, [[0, 0, 0, 0, 0], [1, 1, 1, 1, 1]])
	sector.stages = [P(-66, 0, -8), P(-66, 0, 8), P(-78, 0, 10)]
	# The crown: a nest ledge hung over the island's east edge, with what the brood kept.
	b.deck("crown", P(-137, 10, 0), Vector2(8, 8), 1.4, "brood crown")
	var nest = b.sc("crown")
	for k in 9:
		var a := k * TAU / 9.0
		nest.tube([[P(-137 + cos(a) * 3.8, 9.0, sin(a) * 3.8), 0.03, 0.03], [P(-137 + cos(a) * 1.0, 40.0, sin(a) * 1.0), 0.02, 0.02]], Build.SILK, 3)
	level._sigil_prize(P(-137, 10, 1.5))
	level._loot(P(-138.5, 10, -2), "health")
	# The way that is always there: stepping stones round the south, down to the island.
	var stones := [[-77, -0.8, 18], [-84, -1.6, 22], [-92, -2.4, 25], [-100, -3.1, 27], [-108, -3.7, 27], [-116, -4.2, 25], [-123, -4.6, 21], [-129, -5.0, 16]]
	var walk: Array = [P(-72, 0, 10)]
	for i in stones.size():
		var st: Array = stones[i]
		b.deck("brood stones", P(st[0], st[1], st[2]), Vector2(4.6, 4.6), 1.6, "brood stone %d" % i)
		b.pier("brood stones", P(st[0], st[1] - 1.6, st[2]), 30.0 + 10.0 * Build.rand(i, 2.0), 0.8)
		walk.append(P(st[0], st[1], st[2]))
	walk.append(P(-140, -5, 8))
	level.routes["brood_stones"] = walk
	var line: Array = [P(-25, 0, 0), P(-58, 0, 0), P(-72, 0, 0), P(-85, 0, 0)]
	for i in LINE_X.size():
		line.append(P(LINE_X[i], LINE_LOW[i], 0))
	line.append(P(-140, -5, 0))
	level.routes["west"] = line
	var up: Array = [P(-85, 0, 0)]
	for i in LINE_X.size():
		up.append(P(LINE_X[i], LINE_HIGH[i], 0))
	up.append(P(-136, 10, 0))
	level.routes["brood_crown"] = up

# ---------------------------------------------------------------- south: the way to the guardian

func _south() -> void:
	_bridge("causeway", P(0, 0, 25), P(0, 0, 61), 12.0, "processional causeway", 60.0, 81.0)
	# The gatehouse: two gates, each an arch between towers, and between them the colossi.
	var key := "gatehouse"
	b.deck(key, P(0, 0, 72), Vector2(24, 24), 2.4, "gatehouse")
	_underside("gatehouse under", P(0, 0, 62), P(0, 0, 82), 22.0, 70.0, 10.0, 83.0)
	for z in [61.0, 83.0]:
		for s in [-1.0, 1.0]:
			b.wall(key, P(s * 8.5, 5.0, z), Vector3(5.0, 10.0, 3.0))
			# Carry the lintel on corbelled shoulders, with a dark course below each cap.
			b.ornament(key, P(s * 8.5, 10.85, z), Vector3(4.9, 1.8, 2.94), 0.0, Build.STONE)
			for y in [6.8, 11.56]:
				b.ornament(key, P(s * 8.5, y - 0.3, z), Vector3(5.24, 0.18, 3.24), 0.0, Build.IRON)
				b.ornament(key, P(s * 8.5, y, z), Vector3(5.55, 0.46, 3.55))
			for dx in [-1.75, 1.75]:
				b.ornament(key, P(s * 8.5 + dx, 4.72, z), Vector3(0.54, 3.6, 3.36))
		b.arch(key, P(-6.0, 7.0, z), P(6.0, 7.0, z), 4.2, 3.0, 0.9, z)
		b.ornament(key, P(0, 12.6, z), Vector3(22.0, 1.6, 3.2))
		b.ornament(key, P(0, 13.55, z), Vector3(22.8, 0.36, 3.66))
		# Hang the lanterns off the inside shoulders, well above the walk.
		var side := 1.0 if z < 72.0 else -1.0
		for s in [-1.0, 1.0]:
			b.ornament(key, P(s * 6.2, 6.55, z + side * 2.0), Vector3(0.24, 0.25, 2.4), 0.0, Build.IRON)
			b.ornament(key, P(s * 5.7, 6.55, z + side * 3.0), Vector3(1.2, 0.23, 0.24), 0.0, Build.IRON)
			_lamp(P(s * 5.2, 3.6, z + side * 3.0), Color(0.64, 0.86, 1.0), 3.6, 11.0, key)
			level.lights.back().set_meta("steady", true)
	b.wall(key, P(-11.4, 1.6, 72), Vector3(1.2, 3.2, 18.0))
	for z in [65.5, 78.5]:
		b.wall(key, P(11.4, 1.6, z), Vector3(1.2, 3.2, 5.0))
	for s in [-1.0, 1.0]:
		b.hooded(key, P(s * 8.0, 0, 79.0), Vector3(0, 0, 1), 7.5)
	_lamp(P(0, 6.5, 72), Color(0.42, 0.85, 0.72), 2.6, 20.0, key)
	# The long span to the domain, with the faithful in stone all down both sides.
	_bridge("causeway 2", P(0, 0, 83), P(0, 0, 131), 10.0, "domain causeway", 80.0, 85.0)
	for k in 5:
		var z := 90.0 + k * 9.0
		for s in [-1.0, 1.0]:
			b.deck("causeway 2", P(s * 6.6, 0, z), Vector2(2.2, 2.2), 1.2, "")
			b.hooded("causeway 2", P(s * 6.6, 0, z), Vector3(-s, 0, 0.35), 3.2, false)
	# One of them is not stone, and is there only until you are close.
	_figure(P(0, 0.02, 128), Vector3(0, 0, -1), "vanish", 16.0, 1.1)
	level.routes["south"] = [P(0, 0, 20), P(0, 0, 40), P(0, 0, 72), P(0, 0, 100), P(0, 0, 128), P(0, 0, 150), P(0, 0, 170)]
	level._encounter("causeway", P(0, 0, 105), 30.0, [["cultist", Vector3(0, 1.2, 20)], ["cultist", Vector3(-3, 1.2, 23)], ["cultist", Vector3(3, 1.2, 23)]])
	# Over the far side of the domain, a hooded colossus looking down at the floor she waits on.
	var far := P(0, -40, 232)
	b.hooded("colossus", far, Vector3(0, 0, -1), 64.0, false)
	b.solid("colossus", far + Vector3(0, 20, 0), Vector3(18, 40, 14))

# ---------------------------------------------------------------- the topology

# The places, and what joins them. Edges are [a, b, needs, oneway]: needs is {} (always) or
# {"sector": id, "element": index, "state": n} for a connection that exists in one arrangement only.
func _graph() -> void:
	var g: Dictionary = level.graph
	var node := func(name: String, at: Vector3, half: Vector3) -> void:
		g.nodes[name] = {"at": at, "half": half}
	node.call("crypt", P(0, 0, 0), Vector3(24, 6, 24))
	node.call("ossuary", P(0, 0, -135), Vector3(22, 6, 22))
	node.call("overlook", P(33, 0, -136), Vector3(12, 4, 8))
	node.call("spire", P(80, 0, -75), Vector3(14, 4, 14))
	node.call("lookout", P(80, 19.5, -75), Vector3(6, 4, 6))
	node.call("cloister", P(80, 0, 0), Vector3(20, 4, 20))
	node.call("east causeway", P(42, 0, 0), Vector3(17, 4, 5))
	node.call("chain court", P(150, 9, 0), Vector3(17, 4, 17))
	node.call("choir", choir_center, Vector3(12, 4, 12))
	node.call("stub n", level.routes["choir_n"], Vector3(3.5, 4, 3.5))
	node.call("stub ne", level.routes["choir_ne"], Vector3(3.5, 4, 3.5))
	node.call("stub w", level.routes["choir_w"], Vector3(3.5, 4, 3.5))
	node.call("stub sw", level.routes["choir_sw"], Vector3(3.5, 4, 3.5))
	node.call("gatehouse", P(0, 0, 72), Vector3(12, 4, 12))
	node.call("causeway", P(0, 0, 107), Vector3(6, 4, 24))
	node.call("domain", P(0, 0, 170), Vector3(40, 6, 40))
	node.call("brood", P(-72, 0, 0), Vector3(14, 4, 14))
	node.call("crown", P(-137, 10, 0), Vector3(4, 4, 4))
	node.call("drowned", P(-150, -5, 0), Vector3(17, 4, 17))
	var always := {}
	var edge := func(a: String, c: String, needs: Dictionary = {}, oneway := false) -> void:
		g.edges.append({"a": a, "b": c, "needs": needs, "oneway": oneway})
	edge.call("crypt", "ossuary")
	edge.call("ossuary", "overlook")
	edge.call("overlook", "spire")
	edge.call("spire", "lookout")
	edge.call("spire", "cloister")
	edge.call("crypt", "east causeway")
	edge.call("east causeway", "cloister")
	edge.call("cloister", "chain court")
	edge.call("cloister", "stub n")
	edge.call("chain court", "stub ne")
	edge.call("stub n", "choir", {"sector": "choir", "element": 0, "state": 0})
	edge.call("stub ne", "choir", {"sector": "choir", "element": 0, "state": 1})
	edge.call("choir", "stub sw", {"sector": "choir", "element": 1, "state": 0})
	edge.call("choir", "stub w", {"sector": "choir", "element": 1, "state": 1})
	edge.call("stub sw", "domain")
	edge.call("stub w", "gatehouse")
	edge.call("crypt", "gatehouse")
	edge.call("gatehouse", "causeway")
	edge.call("causeway", "domain")
	edge.call("crypt", "brood")
	edge.call("brood", "drowned", {"sector": "brood", "element": 0, "state": 0})
	edge.call("brood", "crown", {"sector": "brood", "element": 0, "state": 1})
	edge.call("crown", "drowned", always, true)
	edge.call("brood", "drowned", always)      # the stepping stones round the south
	g.goals.append("domain")

# ---------------------------------------------------------------- the watchers

func tick(delta: float) -> void:
	var game = world.game
	if not is_instance_valid(game.player) or not game.camera:
		return
	var eye: Vector3 = game.camera.global_position
	var ahead: Vector3 = -game.camera.global_basis.z
	for f in figures:
		if f.gone:
			continue
		var node: Node3D = f.node
		var to: Vector3 = node.global_position + Vector3.UP * 1.6 - eye
		var far := to.length()
		if far > 160.0:
			continue
		match f.mode:
			"vanish":
				# There until you are close enough to be sure of it.
				if far < f.near:
					f.gone = true
					node.visible = false
					world.weather.sound_at("whisper", node.global_position + Vector3.UP * 1.6, -9.0)
			"unseen":
				if ahead.dot(to / maxf(far, 0.01)) < 0.6:
					var flat := Vector3(-to.x, 0, -to.z)
					node.rotation.y = atan2(-flat.x, -flat.z)
			_:
				pass

# Start between the two arches. A broken bell gallery crosses the empty
# quarter northwest of the cloister and comes back to the aqueduct.
func _bell_walk() -> void:
	var key := "Bell gallery"
	var course := [P(44,0,-3)]
	var stones := [
		[44,1.3,-9,5], [47,2.6,-14,3.6], [45,4,-20,4],
		[49,5.4,-25,3.4], [54,6.9,-29,5], [60,8.2,-29,3.2],
		[66,9.6,-32,7], [70,7.5,-39,4], [74,5,-44,3.8],
		[73,2.7,-50,4], [80,0,-52,0]]
	for i in stones.size():
		var r: Array = stones[i]
		var top := P(r[0],r[1],r[2])
		course.append(top)
		if r[3] == 0:
			continue
		b.deck(key,top,Vector2(r[3],r[3]),1.4)
		b.pier(key,top-Vector3.UP*1.4,9.0+1.4*i,r[3]*0.3)
		if i in [0,4,6,9]:
			_lamp(top+Vector3.UP*1.6,WITCH,1.3,7.5,key)
	var crown: Vector3 = course[7]
	for side in [-1,1]:
		b.wall(key,crown+Vector3(side*2.9,3,2.8),Vector3(1,6,1))
	b.arch(key,crown+Vector3(-2.9,6,2.8),crown+Vector3(2.9,6,2.8),2.8,1.2,0.55,31)
	_eye(crown+Vector3(0,6,2.8),1.85,Vector3(-1,0,0.2))
	b.hooded(key,crown+Vector3(2,0,1.3),Vector3(-1,0,0.1),2.5)
	level._sigil_prize(crown)
	level.routes["bells"] = course
	# The return undercroft is wide enough to catch a missed jump.
	var low := "Bell undercroft"
	var path := [P(44,-5,-9),P(45,-5,-22),P(54,-5,-29),P(66,-5,-32),P(73,-5,-43),P(73,-5,-51)]
	for i in range(1,path.size()):
		b.walk(low,path[i-1],path[i],9,1.2)
	for i in 4:
		b.deck(low,P(39,-4+i*1.25,-12+i*2),Vector2(3,2),1.0)
	b.ramp(low,P(72,-5,-54),P(79,0,-59),3.2)
	level._loot(P(60,-5,-29),"health")
