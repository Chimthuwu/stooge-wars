extends Node3D
# FURTHER OUT: the moon is not the end of it. From its edge a way goes on, not up any more but along: nine
# places hung in the dark, planets and pieces of the world below that got this far, a kilometre and a half
# of them, with a different way across between each two. There is half the weight out here, so a jump goes
# a long way. Miss, and you are brought back to the last place you stood. At the end there is a large
# planet, and a door home which then stays open on the moon too.

const Gates := preload("res://dream/gates.gd")
const Moon := preload("res://sky/moon.gd")
const OFF := 150.0                 # how far from the middle of the moon the way starts
const HIGH := -34.0                # and how far under the top of it
const LOST := 70.0                 # this far under the way, you are fetched
const BACK := 2.6                  # seconds
# What stands there, how far on from the last, how the way bends, how much higher, what is laid across.
const PLACES := [
	{"what": "#planet", "gap": 95.0, "bend": 0.0, "rise": -2.0, "way": "rocks", "name": "THE FIRST ONE OUT", "fate": 6},
	{"what": "hog_church", "gap": 130.0, "bend": 0.35, "rise": 4.0, "way": "belts", "name": "NOBODY CAME TO THE SERVICE", "fate": 8},
	{"what": "#planet", "gap": 120.0, "bend": -0.45, "rise": 9.0, "way": "tramps", "name": "THE ORCHARD", "fate": 1},
	{"what": "fog_motel", "gap": 125.0, "bend": -0.35, "rise": -3.0, "way": "movers", "name": "VACANCY", "fate": 7},
	{"what": "#planet", "gap": 150.0, "bend": 0.5, "rise": 3.0, "way": "doors", "name": "THE COLD ONE", "fate": 5},
	{"what": "helix", "gap": 170.0, "bend": 0.4, "rise": -16.0, "way": "rail", "name": "SOMEBODY LEFT THE LIGHTS ON", "fate": 2},
	{"what": "#planet", "gap": 125.0, "bend": -0.5, "rise": 6.0, "way": "ghosts", "name": "THE ONE THAT TURNS", "fate": 3},
	{"what": "jungle_a", "gap": 140.0, "bend": -0.3, "rise": 5.0, "way": "wheels", "name": "IT GREW HERE BY ITSELF", "fate": 1},
	{"what": "#last", "gap": 210.0, "bend": 0.3, "rise": 10.0, "way": "long", "name": "AS FAR AS THERE IS", "fate": 4},
]

var world
var game
var parts
var gates
var dress
var places: Array = []             # {at, half, name, spots, fate}
var ways: Array = []               # [from, to, kind, way]
var stones: Array = []             # [place, half its width, which way across]
var turning: Array = []            # [body, speed]
var freight: Array = []            # [body, line, k]
var sliding: Array = []            # [gate, middle, side, phase, facing]
var safe := Vector3.ZERO
var reached := -1
var fetched: Array = []            # the curve that brings you back
var fetch := 0.0
var home_gate: Gates.Gate
var rng := RandomNumberGenerator.new()

func setup(owner_world) -> void:
	world = owner_world
	game = world.game
	parts = world.parts
	gates = world.gates
	rng.seed = 90211
	dress = world.Dress.new()
	dress.set_meta("whole", true)
	add_child(dress)
	dress.ready_for(world)
	var way := _heading()
	var edge: Vector3 = world.moon + way * OFF + Vector3(0, HIGH, 0)
	safe = Moon.on(world.moon, way.x * 118.0, way.z * 118.0, 0.6)
	_slab(edge, 4.2, 6)
	_slab(edge - way * 9.5 + Vector3(0, 1.4, 0), 2.6, 6)
	world._sign(self, edge + Vector3(0, 4.6, 0), "FURTHER OUT", Color(0.7, 0.95, 1.0), 72)
	for k in 9:
		var t: Vector3 = Moon.on(world.moon, way.x * (30.0 + k * 11.0), way.z * (30.0 + k * 11.0))
		for s in [-1.0, 1.0]: dress.lantern(t + way.cross(Vector3.UP) * 2.4 * s + Vector3(0, 0.6, 0), 0.8, Color(0.6, 0.9, 1.0), true)
	var from := edge + way * 4.2
	for i in PLACES.size():
		var spec: Dictionary = PLACES[i]
		way = way.rotated(Vector3.UP, spec.bend)
		var to: Vector3 = from + way * float(spec.gap) + Vector3(0, spec.rise, 0)
		_way(spec.way, from, to, way, i)
		ways.append([from, to, spec.way, way])
		from = _place_(spec, to, way, i)
	_home()
	dress._close(self)

# The way that keeps clear of where people fall past.
func _heading() -> Vector3:
	var best := Vector3.RIGHT
	var most := -INF
	for k in 72:
		var way := Vector3(sin(TAU * k / 72.0), 0, cos(TAU * k / 72.0))
		var room := INF
		for s in world.plan.shafts:
			var p := Vector2(s.x, s.y)
			for d in range(140, 480, 20): room = minf(room, p.distance_to(Vector2(way.x, way.z) * d))
		if room > most:
			most = room
			best = way
	return best

func out_there(at: Vector3) -> bool: return at.y > 1450.0 and Vector2(at.x - world.moon.x, at.z - world.moon.z).length() > OFF - 2.0

# ---------------------------------------------------------------- the places

func _place_(spec: Dictionary, near: Vector3, way: Vector3, i: int) -> Vector3:
	var place := {"name": spec.name, "fate": spec.fate, "spots": [], "i": i}
	var side := way.cross(Vector3.UP)
	var on: Vector3
	match spec.what:
		"#planet":
			place.half = 24.0
			place.at = near + way * 21.0 + Vector3(0, 5.3, 0)
			on = place.at + way * 21.0 - Vector3(0, 5.3, 0)
			for k in 9:
				var a := k * 2.4
				place.spots.append(place.at + Vector3(sin(a), 0, cos(a)) * (3.0 + k * 1.7) - Vector3(0, 6.94 * pow((3.0 + k * 1.7) / 24.0, 2.0), 0))
			var first: int = world.solids.get_child_count()
			world._planet({"at": place.at, "id": 60 + i, "spots": [], "half": 24.0, "piece": "#planet"})
			world.solids.get_child(first).set_meta("fate", spec.fate)
			world.orbit._moons({"at": place.at, "id": 60 + i})
			_planted(place, i)
		"#last":
			place.half = 70.0
			place.at = near + way * 62.0 + Vector3(0, 15.6, 0)
			on = place.at
			for k in 16:
				var a := k * 2.4
				var r := 8.0 + k * 3.0
				place.spots.append(place.at + Vector3(sin(a), 0, cos(a)) * r - Vector3(0, 20.2 * r * r / 4900.0, 0))
			var first: int = world.solids.get_child_count()
			Moon.globe(world.solids, place.at, 70.0, 61.0, func(x: float, z: float) -> float: return -20.2 * (x * x + z * z) / 4900.0,
				func(_x: float, _z: float) -> Color: return Color.WHITE, func(_n: Vector3, _a: float) -> Color: return Color.WHITE)
			var globe: Node3D = world.solids.get_child(first)
			globe.set_meta("fate", spec.fate)
			var look: Material = world.Skies.planet_look(64, 70.0, Vector3(0, -58, 0))
			for part in globe.get_children():
				if part is MeshInstance3D: part.material_override = look
			var sheet := PlaneMesh.new()
			sheet.size = Vector2.ONE * 330.0
			var rings: ShaderMaterial = world.Skies._made("rings", world.Skies.RINGS)
			rings.set_shader_parameter("one", Color(0.62, 0.55, 0.46))
			rings.set_shader_parameter("two", Color(0.26, 0.30, 0.36))
			rings.set_shader_parameter("seed", 5.0)
			parts._mesh(self, place.at - Vector3(0, 58, 0), sheet, rings).rotation = Vector3(0.3, 0, 0.18)
			_planted(place, i)
		_:
			var half: float = world.plan._half(spec.what)
			place.half = half
			place.at = near + way * (half - 1.6)
			var entry := {"id": 860 + i, "piece": spec.what, "band": "space", "at": place.at, "turn": atan2(-way.z, way.x), "half": half, "flip": false, "doors": [], "spots": []}
			world.plan._openings(entry)
			world._island(entry)
			place.spots = entry.spots
			on = place.at + way * (half - 1.6)
	for s in [-1.0, 1.0]:
		for deep in [2.0]:
			var post: Vector3 = near + side * s * 3.2 - way * deep
			dress.rod(post - Vector3(0, 1.0, 0), post + Vector3(0, 3.4, 0), 0.14, Color(0.26, 0.24, 0.28))
			dress.lantern(post + Vector3(0, 3.8, 0), 0.8, Color(0.75, 0.9, 1.0), true)
	places.append(place)
	return on

# What somebody has done with a planet.
func _planted(place: Dictionary, i: int) -> void:
	var big: bool = place.half > 40.0
	for k in place.spots.size():
		var at: Vector3 = place.spots[k] + Vector3(sin(k * 5.0), 0, cos(k * 5.0)) * 2.2
		match (k + i) % 5:
			0, 3: dress._tree(at - Vector3(0, 0.3, 0), 4.0 + (k % 3) * 1.6 + (3.0 if big else 0.0), k * 1.7)
			1: for j in 4: dress.put("rock", at + Vector3(sin(j * 1.57) * 1.8, 0.8, cos(j * 1.57) * 1.8), Vector3(0.8, 2.4, 0.7), Color(0.40, 0.37, 0.42), j * 1.57, false, true)
			2: dress._lamp(at, 4.0, Color(1.0, 0.8, 0.5))
			4: dress.put("crystal", at, Vector3.ONE * 2.2, Color(0.5, 0.8, 0.95), k * 1.0, false, true)

# ---------------------------------------------------------------- what is laid across

func _slab(at: Vector3, r: float, look := 0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.set_meta("slick", true)
	var held := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = r
	disc.height = 1.0
	held.shape = disc
	held.position.y = -0.5
	body.add_child(held)
	add_child(body)
	parts._mesh(body, Vector3(0, -0.45, 0), world.orbit._drum(4.5, 0.9), world.orbit.skin(Color(0.46, 0.44, 0.52), "moon_dusted_02", 0.3, 0.2)).scale = Vector3(r / 4.5, 1, r / 4.5)
	var same: MeshInstance3D = world.orbit.belts[look % 5].isles[absi(look) % 5].body.get_meta("crag")
	parts._mesh(body, Vector3.ZERO, same.mesh, same.material_override).scale = Vector3.ONE * r / 4.5
	return body

func _moving(at: Vector3, half: float, kind: String, way: Vector3) -> void:
	world._moving({"at": at, "half": half, "kind": kind, "dir": way, "phase": rng.randf()}, atan2(way.x, way.z), true, world._style(at.y))

# Stones from one edge to the other: `gap` between them, `wander` off the straight line.
func _stones(from: Vector3, to: Vector3, way: Vector3, sizes: Vector2, gap: float, wander: float, put: Callable) -> void:
	var side := way.cross(Vector3.UP)
	var long := Vector2(to.x - from.x, to.z - from.z).length()
	var many := maxi(1, int((long - gap) / (sizes.x + sizes.y + gap)))
	var pitch := (long - gap) / many
	for k in many:
		var t := (gap * 0.5 + pitch * (k + 0.5)) / long
		var half := minf(rng.randf_range(sizes.x, sizes.y), (pitch - 2.0) * 0.5)
		var at := from.lerp(to, t) + side * sin(k * 1.35) * wander + Vector3(0, sin(k * 2.1) * 0.9, 0)
		stones.append([at, half, ways.size()])
		put.call(at, half, k)

func _way(kind: String, from: Vector3, to: Vector3, way: Vector3, i: int) -> void:
	var side := way.cross(Vector3.UP)
	match kind:
		"rocks": _stones(from, to, way, Vector2(2.4, 4.4), 6.0, 5.0, func(at: Vector3, r: float, k: int) -> void: _slab(at, r, k + i))
		"tramps":
			_stones(from, to, way, Vector2(2.6, 3.2), 9.5, 4.0, func(at: Vector3, r: float, k: int) -> void:
				_slab(at, r, k)
				world.plate(self, at, k % 4, null, 1.9)
				# And something hung over every other one, worth the bounce.
				if k % 2: _slab(at + side * 7.0 + Vector3(0, 10.0, 0), 1.9, k + 2))
		"movers": _stones(from, to, way, Vector2(2.4, 2.8), 5.4, 2.0, func(at: Vector3, r: float, k: int) -> void:
			if k % 4 == 3: _slab(at, 3.0, k)
			else: _moving(at, r, ["mover", "spin", "mover"][k % 4], way))
		"ghosts": _stones(from, to, way, Vector2(2.3, 2.7), 5.0, 3.0, func(at: Vector3, r: float, k: int) -> void:
			if k % 3 == 2: _slab(at, 2.8, k)
			else: _moving(at, r, ["phase", "crumble"][k % 3], way))
		"wheels": _stones(from, to, way, Vector2(5.4, 6.4), 4.4, 3.0, func(at: Vector3, r: float, k: int) -> void: _turntable(at, r, 0.55 if k % 2 else -0.55))
		"belts", "long": _belts(from, to, way, i)
		"doors": _doors(from, to, way)
		"rail":
			# A rail to ride, with stones under it for whoever comes off.
			var points := PackedVector3Array()
			for k in 61:
				var t := k / 60.0
				points.append(from.lerp(to, t) + side * sin(t * TAU * 1.5) * 13.0 * sin(t * PI) + Vector3(0, 0.9 + sin(t * PI) * 9.0, 0))
			world.plan.grinds.append(points)
			world._grind_rail(points)
			_stones(from, to, way, Vector2(2.2, 3.0), 6.6, 2.0, func(at: Vector3, r: float, k: int) -> void: _slab(at - Vector3(0, 1.0, 0), r, k))

func _turntable(at: Vector3, r: float, fast: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = 0.9
	var body: AnimatableBody3D = world.orbit.moving_body(shape, Vector3(0, -0.45, 0))
	body.position = at
	parts._mesh(body, Vector3(0, -0.45, 0), world.orbit._drum(r, 0.9), world.orbit.skin(Color(0.42, 0.40, 0.46), "metal_plate", 0.3, 0.4))
	parts._mesh(body, Vector3(0, -0.1, 0), world.orbit._hoop(r, 0.13, 48), parts._glow(Color(0.35, 0.8, 0.95)))
	for j in 3: parts._mesh(body, Vector3(sin(j * TAU / 3.0), 0, cos(j * TAU / 3.0)) * r * 0.55 + Vector3(0, 0.6, 0), world.box_mesh(Vector3(0.5, 1.2, r * 0.6)), parts._iron()).rotation.y = j * TAU / 3.0
	for j in 3:
		var held := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.5, 1.2, r * 0.6)
		held.shape = box
		held.position = Vector3(sin(j * TAU / 3.0), 0, cos(j * TAU / 3.0)) * r * 0.55 + Vector3(0, 0.6, 0)
		held.rotation.y = j * TAU / 3.0
		body.add_child(held)
	turning.append([body, fast])

# Two of them side by side, one going your way and one not, with things on both.
func _belts(from: Vector3, to: Vector3, way: Vector3, i: int) -> void:
	var a := from + way * 3.0
	var b := to - way * 3.0
	var long := a.distance_to(b)
	var node := Node3D.new()
	node.transform = Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)
	add_child(node)
	for lane in [[-2.5, 9.0, Color(0.4, 0.9, 1.0)], [2.5, -9.0, Color(1.0, 0.5, 0.35)]]:
		world.play._strip(node, Vector3(lane[0], 0, 0), 4.2, long, lane[1], lane[2])
		var line := {"long": long, "speed": lane[1], "x": lane[0]}
		for k in int(long / 19.0): freight.append([world.play._thing(node, k + i), line, k])
	for k in int(long / 16.0):
		var z := -long * 0.5 + 8.0 + k * 16.0
		var f := node.transform
		dress.rod(f * Vector3(-5.2, -1.2, z), f * Vector3(5.2, -1.2, z), 0.3, Color(0.28, 0.25, 0.25), false, true)
		for s in [-1.0, 1.0]:
			dress.rod(f * Vector3(s * 5.2, -1.3, z), f * Vector3(s * 5.2, 4.6, z), 0.18, Color(0.28, 0.25, 0.25), false, true)
			dress.lantern(f * Vector3(s * 5.2, 5.0, z), 0.7, Color(0.7, 0.9, 1.0), true)

# Too far to jump: a door slides about at the edge of each stretch of nothing, and its other end over the next stone.
func _doors(from: Vector3, to: Vector3, way: Vector3) -> void:
	var side := way.cross(Vector3.UP)
	var stands: Array = []
	for t in [0.06, 0.36, 0.66, 0.95]:
		var at := from.lerp(to, t)
		_slab(at, 5.4, int(t * 10.0))
		stands.append(at)
	for k in 3:
		var shape: int = [Gates.ROUND, Gates.STAR, Gates.HEX][k]
		var a: Gates.Gate = gates.gate(Gates.facing(stands[k], -way), Vector2(1.6, 2.0), shape)
		var b: Gates.Gate = gates.gate(Gates.facing(stands[k + 1], way), Vector2(1.6, 2.0), shape)
		Gates.join(a, b)
		sliding.append([a, stands[k] + way * 2.4 + Vector3(0, 2.1, 0), side, k * 1.7, -way])
		sliding.append([b, stands[k + 1] - way * 2.4 + Vector3(0, 2.1, 0), side, k * 1.7 + 2.0, way])

func _home() -> void:
	var last: Dictionary = places[-1]
	var half := Vector2(2.0, 2.6)
	var back: Vector3 = ways[-1][3]
	var there: Gates.Gate = gates.gate(Gates.facing(last.at + Vector3(0, half.y, 0), -back), half, Gates.ARCH)
	var top := Moon.on(world.moon, 9.0, 0.0)
	home_gate = gates.gate(Gates.facing(top + Vector3(0, half.y - 0.1, 0), Vector3.RIGHT), half, Gates.ARCH)
	Gates.join(there, home_gate)
	gates.switch(home_gate, false)
	world._sign(self, last.at + Vector3(0, 6.4, 0), "HOME", Color(1.0, 0.9, 0.7), 72)

# ---------------------------------------------------------------- keeping it going

func update(delta: float, player: CharacterBody3D) -> void:
	var here := player.global_position
	if here.y < 1380.0: return
	var t: float = world.Orbit.clock()
	for s in sliding: gates.move(s[0], Gates.facing(s[1] + s[2] * sin(t * 0.7 + s[3]) * 2.6, s[4]))
	for entry in turning: entry[0].rotation.y = fposmod(t * entry[1], TAU)
	for f in freight:
		var line: Dictionary = f[1]
		var span: float = int(line.long / 19.0) * 19.0
		var z := fposmod(f[2] * 19.0 + t * float(line.speed), span) - span * 0.5
		f[0].position = Vector3(float(line.x) + (1.0 if int(f[2]) % 2 else -1.0), 0.03, z)
	if not fetched.is_empty():
		fetch = minf(1.0, fetch + delta / BACK)
		gates.forget()
		player.velocity = Vector3.ZERO
		player.global_position = (fetched[0] as Vector3).bezier_interpolate(fetched[1], fetched[2], fetched[3], smoothstep(0.0, 1.0, fetch))
		world.peak = player.global_position.y
		if fetch >= 1.0: fetched = []
		return
	if not out_there(here): return
	if player.is_on_floor():
		for place in places:
			if here.distance_to(place.at) > float(place.half) * 1.05 + 4.0: continue
			safe = here
			if place.i <= reached: break
			reached = place.i
			game._narrate(place.name, 3.2, 3)
			if place.i == places.size() - 1: gates.switch(home_gate, true)
			break
	# Under all of it, and nothing to land on.
	var low := INF
	for w_ in ways:
		var near := Geometry3D.get_closest_point_to_segment(here, w_[0], w_[1])
		if Vector2(near.x - here.x, near.z - here.z).length() < 260.0: low = minf(low, minf(w_[0].y, w_[1].y))
	if low == INF: low = world.moon.y + HIGH
	if here.y < low - LOST:
		if game.grapple_attached: game._release_grapple(false)
		fetched = [here, here + Vector3(0, 30, 0), safe + Vector3(0, 34, 0), safe + Vector3(0, 1.2, 0)]
		fetch = 0.0
		game._narrate("NOT YET", 1.6, 2)

func loot(guns: Array) -> Array:
	var out: Array = []
	for place in places:
		for k in range(0, place.spots.size(), 2): out.append({"pos": place.spots[k] + Vector3(0, 0.9, 0), "kind": ["health", guns[(place.i * 5 + k) % guns.size()], "ammo", guns[(place.i * 3 + k * 7) % guns.size()], "fury"][(k / 2) % 5], "fixed": true})
	return out
