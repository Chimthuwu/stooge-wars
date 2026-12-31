extends Node3D
# What turns. Round each city goes a belt of small islands, each with a tree or a lamp or a bed on it; a
# brass plate at the gate throws you on to the next one passing, and one on the island throws you back.
# Three great wheels stand beside the climb: step on as a car goes by, step off at the top, and the plate
# there throws you on to the way up. Small moons go round the planets. All of it runs on the clock, so it
# is in the same place for everybody, and all of it carries you.

const Gates := preload("res://dream/gates.gd")
const Weave := preload("res://dream/weave.gd")
const Folds := preload("res://dream/folds.gd")

# How far out and how high, by city: measured clear of the ways up, the railway, the rails and the shafts
# (tools/dream_orbit_check.gd). A new layout needs measuring again.
const BELTS := [[194.0, -18.0], [200.0, -20.0], [236.0, 48.0], [242.0, -24.0], [266.0, -18.0], [230.0, 12.0]]
const ISLES := 10
const PACE := 3.6                  # metres a second
const WHEELS := [165.0, 372.0, 585.0]
const R := 26.0
const CARS := 8
const SPIN := 0.095

var world
var game
var parts
var dress
var belts: Array = []              # {city, r, y, isles: [{body, a}]}
var wheels: Array = []             # {at, u, axis, cars, rim, nest}
var moons: Array = []              # {node, at, r, tilt, rate, a}
var plates: Array = []             # {where: Callable, aim: Callable(seconds), wait}
var rings: Array = []              # [body, speed]: floors that turn on the spot
var flight: Dictionary = {}
var solid: Array = []              # [place, radius] of what is in the way, for finding room
var riding: Array = []
var counted := -1
var beat := 0

static func clock() -> float: return fposmod(Weave.held if Weave.held >= 0.0 else Time.get_unix_time_from_system(), 86400.0)

func setup(owner_world) -> void:
	world = owner_world
	game = world.game
	parts = world.parts
	dress = world.Dress.new()
	add_child(dress)
	dress.ready_for(world)
	dress.rng.seed = 4242
	_survey()
	var cities: Array = world.plan.islands.filter(func(i): return i.piece == "#lotus" and not i.flip)
	for i in cities.size():
		_belt(cities[i], i)
		for k in 90: solid.append([cities[i].at + Vector3(sin(TAU * k / 90.0) * BELTS[i][0], BELTS[i][1], cos(TAU * k / 90.0) * BELTS[i][0]), 8.0])
	for i in WHEELS.size(): _great_wheel(WHEELS[i], i)
	for island in world.plan.islands:
		if island.piece == "#planet": _moons(island)
	_place(clock())

# ---------------------------------------------------------------- finding room

func _survey() -> void:
	var plan = world.plan
	for route in plan.routes:
		for s in route.steps: solid.append([s.at, float(s.half) * 1.3 + 1.0])
	for g in plan.grinds:
		for p in g: solid.append([p, 1.5])
	for p in plan.rail.pts: solid.append([p, 7.0])
	for s in plan.stones: solid.append([s.at, 13.0])
	for r in world.ruins.places: solid.append([r.at, float(r.half) + 4.0])
	for p in world.folds.porches: solid.append([p.at, 11.0])
	var polar := func(v: Vector3) -> Vector3: return Vector3(sin(deg_to_rad(v.x)) * v.y, v.z, cos(deg_to_rad(v.x)) * v.y)
	for v in Folds.PLACES.gardens: solid.append([polar.call(v), 28.0])
	solid.append([polar.call(Folds.PLACES.stair), 30.0])
	solid.append([polar.call(Folds.PLACES.desk), 50.0])
	var last := Vector3.INF
	for v in Folds.PLACES.skips:
		var here: Vector3 = polar.call(v)
		solid.append([here, 18.0])
		if last.is_finite():
			for t in 6: solid.append([last.lerp(here, t / 6.0) + Vector3(0, 14, 0), 14.0])
		last = here

func clear(at: Vector3, half: float, tall := 4.0, but = null) -> bool:
	for thing in solid:
		var d: Vector3 = thing[0] - at
		var reach: float = half + thing[1]
		if absf(d.x) > reach or absf(d.z) > reach or absf(d.y) > tall + thing[1] * 0.6: continue
		if d.x * d.x + d.z * d.z < reach * reach and not (but != null and (thing[0] as Vector3).is_equal_approx(but)): return false
	for s in world.plan.shafts:
		if Vector2(s.x - at.x, s.y - at.z).length() < half + 9.0: return false
	return not world.plan._taken(at, half)

# Beside a resting step near this height, somewhere for something this wide: {at, out, step}. `fits` says so.
func beside(height: float, away: float, fits: Callable) -> Dictionary:
	var rests: Array = []
	for route in world.plan.routes:
		if route.hard: continue
		for step in route.steps:
			if step.kind == "rest" and absf(step.at.y - height) < 55.0: rests.append(step)
	rests.sort_custom(func(a, b): return absf(a.at.y - height) < absf(b.at.y - height))
	for step in rests:
		for k in 8:
			var out := Vector3(sin(k * PI / 4.0 + 0.2), 0, cos(k * PI / 4.0 + 0.2))
			var at: Vector3 = step.at + out * (float(step.half) + 11.0 + away) - Vector3(0, 0.5, 0)
			if fits.call(at, out, step): return {"at": at, "out": out, "step": step}
	return {}

# Two stones across the gap from a step.
func crossing(spot: Dictionary, away: float, skin: Material) -> void:
	var from: Vector3 = spot.step.at + spot.out * float(spot.step.half)
	var to: Vector3 = spot.at - spot.out * away
	for t in [0.28, 0.72]:
		parts._block(self, from.lerp(to, t) - Vector3(0, 0.45, 0), Vector3(3.0, 0.9, 3.0), skin, Vector3(0, atan2(spot.out.x, spot.out.z) + (t - 0.5) * 0.5, 0))
		solid.append([from.lerp(to, t), 3.0])

func moving_body(shape: Shape3D, at := Vector3.ZERO) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 0
	body.sync_to_physics = false
	body.set_meta("slick", true)
	body.set_meta("whole", true)
	var held := CollisionShape3D.new()
	held.shape = shape
	held.position = at
	body.add_child(held)
	add_child(body)
	return body

func _drum(r: float, thick: float, sides := 40) -> CylinderMesh:
	return parts._once(["orbit drum", r, thick, sides], func():
		var made := CylinderMesh.new()
		made.top_radius = r
		made.bottom_radius = r
		made.height = thick
		made.radial_segments = sides
		made.rings = 1
		return made)

func _hoop(r: float, thick: float, sides := 72) -> TorusMesh:
	return parts._once(["orbit hoop", r, thick], func():
		var made := TorusMesh.new()
		made.inner_radius = r - thick
		made.outer_radius = r + thick
		made.rings = sides
		made.ring_segments = 10
		return made)

func skin(tint: Color, tex: String, scale_ := 0.3, gloss := 0.3) -> Material: return world.weave.town._skin(tint, tex, scale_, gloss)

# ---------------------------------------------------------------- plates that throw you

# aim(from): a list of places to come down, each a Callable(seconds from now).
func plate(parent: Node3D, local: Vector3, aim: Callable, tint: Color) -> void:
	var brass := skin(Color(0.80, 0.62, 0.34), "metal_plate", 0.6, 0.6)
	parts._mesh(parent, local + Vector3(0, 0.05, 0), _drum(1.25, 0.12), brass)
	parts._mesh(parent, local + Vector3(0, 0.10, 0), _drum(0.95, 0.06), parts._glow(tint * 0.75))
	parts._mesh(parent, local + Vector3(0, 0.13, 0), _drum(0.55, 0.06), brass)
	for k in 3: parts._mesh(parent, local + Vector3(0, 0.7 + k * 0.75, 0), _hoop(0.85 - k * 0.16, 0.035, 36), parts._glow(tint)).visibility_range_end = 90.0
	plates.append({"node": parent, "local": local, "aim": aim, "wait": 0.0})

# aims: where it may set you down, the likeliest first: Callable(from) gives a list of Callable(seconds).
func _throw(player: CharacterBody3D, aims: Callable) -> bool:
	var g: float = world.play._pull(player)
	var from := player.global_position
	var best := Vector3.ZERO
	var goal := Callable()
	# Over whatever hangs in the way: the lowest throw that misses it all.
	for aim in aims.call(from):
		var found := false
		for over in [9.0, 16.0, 25.0, 36.0, 5.0]:
			var speed := _speed(from, aim, over, g)
			found = Vector2(speed[0].x, speed[0].z).length() < 48.0 and _open(from, speed[0], speed[1], g)
			if found:
				best = speed[0]
				goal = aim
				break
		if found: break
	if goal.is_null(): return false       # nothing clear just now: it tries again as the island goes round
	player.velocity = best
	game.left_speed = Vector2(player.velocity.x, player.velocity.z).length()
	flight = {"aim": goal, "flown": 0.0}
	game._play_cue_3d("boing2", from)
	return true

# [how to leave, how long it takes], going `over` metres higher than both ends.
func _speed(from: Vector3, aim: Callable, over: float, g: float) -> Array:
	var time := 3.0
	var up := 20.0
	for i in 5:
		# Where it will be when you get there.
		var to: Vector3 = aim.call(time)
		var top := maxf(from.y, to.y) + over
		up = sqrt(2.0 * g * (top - from.y))
		time = up / g + sqrt(2.0 * (top - to.y) / g)
	var land: Vector3 = aim.call(time)
	return [Vector3((land.x - from.x) / time, up, (land.z - from.z) / time), time]

func _open(from: Vector3, speed: Vector3, time: float, g: float) -> bool:
	var space := get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	var body := SphereShape3D.new()
	body.radius = 1.05
	ask.shape = body
	ask.collision_mask = game.player.collision_mask
	ask.exclude = [game.player.get_rid()]
	var steps := int(time * speed.length() / 1.6)
	for i in range(1, steps):
		var t := time * i / steps
		var at := from + Vector3(speed.x * t, speed.y * t - g * t * t * 0.5 + 1.0, speed.z * t)
		if at.distance_to(from) < 2.4: continue
		if t > time * 0.75 and at.y < from.y + speed.y * time - g * time * time * 0.5 + 3.2: break      # coming in
		ask.transform.origin = at
		if not space.intersect_shape(ask, 1).is_empty(): return false
	return true

func _flying(delta: float, player: CharacterBody3D) -> void:
	flight.flown += delta
	world.grind_wait = 0.4                 # no rail takes you on the way
	var g: float = world.play._pull(player)
	var here := player.global_position
	var to: Vector3 = flight.aim.call(0.0)
	var left := (player.velocity.y + sqrt(maxf(0.0, player.velocity.y * player.velocity.y + 2.0 * g * maxf(0.0, here.y - to.y)))) / g
	if (flight.flown > 0.3 and player.is_on_floor()) or (player.velocity.y < 0.0 and here.y < to.y - 8.0) or flight.flown > 12.0:
		flight = {}
		return
	# Leave the keys alone and it takes you all the way.
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2: return
	to = flight.aim.call(left)
	var blend := 1.0 - exp(-9.0 * delta)
	var want := (Vector2(to.x - here.x, to.z - here.z) / maxf(left, 0.08)).limit_length(55.0)
	player.velocity.x = lerpf(player.velocity.x, want.x, blend)
	player.velocity.z = lerpf(player.velocity.z, want.y, blend)

# ---------------------------------------------------------------- the belts

func _isle_at(belt: Dictionary, k: int, t: float) -> Transform3D:
	var way: float = 1.0 if belt.index % 2 == 0 else -1.0
	var a: float = TAU * k / ISLES + way * t * PACE / belt.r
	return Transform3D(Basis(Vector3.UP, a + way * t * 0.03 * (1.0 + k % 3)), belt.city.at + Vector3(sin(a) * belt.r, belt.y + sin(t * 0.21 + k * 1.7) * 1.6, cos(a) * belt.r))

func _next_isles(belt: Dictionary, from: Vector3) -> Array:
	var t := clock()
	var order: Array = range(ISLES)
	order.sort_custom(func(a, b): return _isle_at(belt, a, t + 4.0).origin.distance_squared_to(from) < _isle_at(belt, b, t + 4.0).origin.distance_squared_to(from))
	return order.slice(0, 3).map(func(k): return func(s: float) -> Vector3: return _isle_at(belt, k, clock() + s).origin + Vector3(0, 0.9, 0))

func _belt(city: Dictionary, index: int) -> void:
	var belt := {"city": city, "index": index, "r": BELTS[index][0], "y": BELTS[index][1], "isles": [], "gates": []}
	var c: Array = parts._colours(city)
	var glow: Color = Color(world.Lotus.LOOKS[int(city.look)].light)
	var shape := CylinderShape3D.new()
	shape.radius = 4.6
	shape.height = 1.0
	var turf := skin(Color(0.52, 0.60, 0.36) if index in [0, 2, 3] else Color(0.60, 0.56, 0.52).lerp(c[2], 0.3), "forest_leaves_02" if index in [0, 2, 3] else "hexagonal_concrete_paving", 0.3, 0.2)
	var kerb := skin(Color(0.62, 0.57, 0.5), "old_stone_wall", 0.3, 0.25)
	for k in ISLES:
		var body := moving_body(shape, Vector3(0, -0.5, 0))
		parts._mesh(body, Vector3(0, -0.45, 0), _drum(4.5, 0.9), turf)
		parts._mesh(body, Vector3(0, -0.12, 0), _hoop(4.5, 0.17, 48), kerb)
		if k < 5: _crag(body, k, index)
		else:
			var same: MeshInstance3D = belt.isles[k - 5].body.get_meta("crag")
			parts._mesh(body, Vector3.ZERO, same.mesh, same.material_override)
		_on_isle(body, k, glow)
		var doors: Array = city.doors
		plate(body, Vector3(2.6, 0, 0), func(from: Vector3) -> Array:
			# The gates of the city it goes round, the near ones first.
			var near: Array = doors.map(func(d): return d[0])
			near.sort_custom(func(a, b): return a.distance_squared_to(from) < b.distance_squared_to(from))
			var out: Array = []
			for best in near.slice(0, 5):
				var inward: Vector3 = (Vector3(city.at.x, 0, city.at.z) - Vector3(best.x, 0, best.z)).normalized()
				for deep in [7.0, 16.0]:
					var to: Vector3 = Vector3(best.x, city.at.y + 1.0, best.z) + inward * deep
					out.append(func(_s: float) -> Vector3: return to)
			# Nothing clear from here: on to the next island, and try from that.
			out.append_array(_next_isles(belt, from).slice(1))
			return out, glow)
		belt.isles.append({"body": body, "k": k})
	belts.append(belt)
	# And from every other gate, out to them.
	for k in range(0, city.doors.size(), 2):
		var door: Array = city.doors[k]
		var inward: Vector3 = (Vector3(city.at.x, 0, city.at.z) - Vector3(door[0].x, 0, door[0].z)).normalized()
		var foot := Node3D.new()
		foot.position = Vector3(door[0].x, city.at.y + 0.05, door[0].z) + inward * 9.0 + inward.cross(Vector3.UP) * 4.4
		add_child(foot)
		plate(foot, Vector3.ZERO, func(from: Vector3) -> Array: return _next_isles(belt, from), glow)
		belt.gates.append(foot)

# The torn rock an island hangs by.
func _crag(body: Node3D, k: int, index: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = index * 31 + k
	noise.frequency = 0.16
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deep := 5.0 + 1.3 * k
	var point := func(r: int, j: int) -> Vector3:
		var t := r / 7.0
		var a := TAU * (j % 20) / 20.0
		var wide := 4.45 * (1.0 - pow(t, 1.4)) + 0.02
		var p := Vector3(sin(a) * wide, -0.6 - deep * pow(t, 0.9), cos(a) * wide)
		return p + (Vector3(sin(a), 0.3, cos(a)) * noise.get_noise_3dv(p) * 2.2 if r > 0 and r < 7 else Vector3.ZERO)
	for r in 7:
		for j in 20:
			for v in [[r, j], [r + 1, j + 1], [r, j + 1], [r, j], [r + 1, j], [r + 1, j + 1]]:
				tool.set_color(Color(0.34, 0.29, 0.26).darkened(0.07 * v[0]))
				tool.add_vertex(point.call(v[0], v[1]))
	tool.generate_normals()
	var made := skin(Color(0.62, 0.54, 0.48), "rock_face", 0.2, 0.15)
	body.set_meta("crag", parts._mesh(body, Vector3.ZERO, tool.commit(), made))

func _on_isle(body: Node3D, k: int, glow: Color) -> void:
	var wood := Color(0.30, 0.19, 0.12)
	match k % 5:
		0:
			dress._tree(Vector3(-1.6, 0, 0), 5.2, k * 1.3)
			dress.rod(Vector3(-2.6, 3.4, 1.0), Vector3(-2.6, 0.55, 1.0), 0.04, Color(0.5, 0.4, 0.28))
			dress.rod(Vector3(-1.4, 3.4, 1.0), Vector3(-1.4, 0.55, 1.0), 0.04, Color(0.5, 0.4, 0.28))
			dress.put("box", Vector3(-2.0, 0.55, 1.0), Vector3(1.4, 0.07, 0.4), wood)
		1:
			# A bed, made, under a street lamp.
			dress.put("box", Vector3(-1.4, 0.3, 0), Vector3(1.7, 0.5, 2.5), wood, 0.4)
			dress.put("box", Vector3(-1.4, 0.62, 0.1), Vector3(1.6, 0.22, 2.2), Color(0.72, 0.66, 0.58), 0.4)
			dress.put("box", Vector3(-1.75, 0.78, -0.75), Vector3(1.0, 0.16, 0.45), Color(0.86, 0.82, 0.76), 0.4)
			dress.put("box", Vector3(-1.2, 0.75, 0.5), Vector3(1.66, 0.08, 1.4), Color(0.36, 0.12, 0.11), 0.4)
			dress._lamp(Vector3(-3.1, 0, 1.6), 3.6, glow)
		2:
			# Standing stones round a fire that has not gone out.
			for j in 5:
				var a := j * TAU / 5.0 + 0.5
				dress.put("rock", Vector3(-1.0 + cos(a) * 2.2, 0.7, sin(a) * 2.2), Vector3(0.7, 1.9, 0.6), Color(0.42, 0.4, 0.38), a)
			world.weave._fire(body, Vector3(-1.0, -0.6, 0), Color(1.0, 0.55, 0.2))
		3:
			# A door in a wall, and no house.
			dress.put("box", Vector3(-1.6, 1.5, -1.0), Vector3(3.0, 3.0, 0.35), Color(0.42, 0.25, 0.2), 0.7)
			dress.put("box", Vector3(-1.47, 1.1, -0.85), Vector3(1.05, 2.2, 0.36), Color(0.14, 0.22, 0.2), 0.7)
			dress.lantern(Vector3(-0.4, 2.6, -1.6), 0.45, glow)
			dress._tree(Vector3(-2.6, 0, 1.8), 3.0, 1.0)
		4:
			dress.rod(Vector3(-1.5, 0, 0), Vector3(-1.5, 3.8, 0), 0.12, Color(0.2, 0.18, 0.17))
			dress.lantern(Vector3(-1.5, 3.9, 0), 0.7, glow)
			for j in 3:
				var a := j * TAU / 3.0
				dress.put("box", Vector3(-1.5 + cos(a) * 1.5, 0.45, sin(a) * 1.5), Vector3(1.5, 0.08, 0.45), wood, -a + PI * 0.5)
				dress.put("box", Vector3(-1.5 + cos(a) * 1.5, 0.2, sin(a) * 1.5), Vector3(0.2, 0.4, 0.35), Color(0.2, 0.18, 0.17), -a)
	for j in 9:
		var a := j * 2.4 + k
		dress.put("tuft", Vector3(cos(a) * 3.8, 0, sin(a) * 3.8), Vector3.ONE * (0.5 + 0.1 * (j % 4)), Color(0.24, 0.36, 0.12), a)
	dress._close(body)

# ---------------------------------------------------------------- the great wheels

func _car_at(wheel: Dictionary, k: int, t: float) -> Vector3:
	var a := TAU * k / CARS + t * SPIN
	return wheel.at + wheel.u * cos(a) * R + Vector3.UP * sin(a) * R

func _great_wheel(height: float, index: int) -> void:
	var pier := 3.2 + 0.5 + 4.4                    # half a car, the gap, the landing
	var fits := func(at: Vector3, out: Vector3, step: Dictionary) -> bool:
		# at: the landing's near edge is over the crossing; the wheel is beyond it.
		var hub: Vector3 = at + out * (2.2 + 0.5 + 3.2 + R)
		var axis := out.cross(Vector3.UP)
		if not clear(at, 3.5, 5.0, step.at): return false
		for k in 16:
			var a := TAU * k / 16.0
			if not clear(hub + out * cos(a) * R + Vector3.UP * sin(a) * R, 6.0, 5.0, step.at): return false
		for y in [-18.0, 0.0, 18.0]:
			if not clear(hub + Vector3(0, y, 0), 14.0, 6.0, step.at): return false
		return clear(hub + axis * 9.0 + Vector3(0, R - 2.0, 0), 6.0, 6.0)
	var spot := beside(height, 2.2, fits)
	if spot.is_empty(): return
	var out: Vector3 = spot.out
	var hub: Vector3 = spot.at + out * (2.2 + 0.5 + 3.2 + R)
	var axis := out.cross(Vector3.UP)
	var c: Array = parts._colours(world.plan.islands[mini(index * 2 + 1, 5)])
	var iron: Material = parts._iron()
	var paint := skin(Color(0.46, 0.16, 0.13).lerp(c[1], 0.35), "metal_plate", 0.4, 0.45)
	var stone := skin(Color(0.62, 0.57, 0.5), "old_stone_wall", 0.25, 0.25)
	var floor_ := skin(Color(0.52, 0.38, 0.26), "weathered_planks", 0.4, 0.3)
	var wheel := {"at": hub, "u": -out, "axis": axis, "cars": [], "index": index, "landing": spot.at, "way": -1.0}
	crossing(spot, 2.2, stone)
	var first := get_child_count()
	# The landing.
	parts._block(self, spot.at - Vector3(0, 0.45, 0), Vector3(4.4, 0.9, 5.4), floor_, Vector3(0, atan2(out.x, out.z), 0))
	# Two rims, spokes and the lamps on them, turning together.
	var rim := Node3D.new()
	rim.set_meta("whole", true)
	add_child(rim)
	var turned := Basis(axis, Vector3.UP, axis.cross(Vector3.UP))     # x along the axle
	wheel.turned = turned
	wheel.rim = rim
	rim.transform = Transform3D(turned, hub)
	var bulbs: Array = []
	for s in [-3.7, 3.7]:
		for hoop in [[R - 2.4, 0.22], [R - 4.6, 0.13], [6.0, 0.16]]:
			parts._mesh(rim, Vector3(s, 0, 0), _hoop(hoop[0], hoop[1], 96), paint).rotation.z = PI * 0.5
		for k in 16:
			var a := TAU * k / 16.0
			var way := Vector3(0, sin(a), cos(a))
			world.folds._tube(rim, Vector3(s, 0, 0) + way * 0.6, Vector3(s, 0, 0) + way * (R - 2.4), 0.09, iron)
			for j in 5: bulbs.append(Vector3(s * 1.03, 0, 0) + way * (R - 2.4 - j * 3.6))
	for k in 16:
		var a := TAU * k / 16.0
		world.folds._tube(rim, Vector3(-3.7, sin(a) * (R - 2.4), cos(a) * (R - 2.4)), Vector3(3.7, sin(a) * (R - 2.4), cos(a) * (R - 2.4)), 0.08, iron)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = parts._once(["bulb"], func():
		var made := SphereMesh.new()
		made.radius = 0.17
		made.height = 0.34
		made.radial_segments = 8
		made.rings = 4
		return made)
	many.instance_count = bulbs.size()
	for k in bulbs.size(): many.set_instance_transform(k, Transform3D(Basis(), bulbs[k]))
	var lights := MultiMeshInstance3D.new()
	lights.multimesh = many
	lights.material_override = parts._glow(Color(1.0, 0.82, 0.5))
	rim.add_child(lights)
	# What holds it: two legs a side down to a foot of rock, and the axle.
	world.folds._tube(self, hub - axis * 6.4, hub + axis * 6.4, 0.7, iron)
	for s in [-1.0, 1.0]:
		for f in [-1.0, 1.0]: world.folds._tube(self, hub + axis * s * 5.6, hub + axis * s * 6.6 + out * f * 11.0 - Vector3(0, R + 7.0, 0), 0.5, paint)
		world.folds._tube(self, hub + axis * s * 6.1 + out * 5.6 - Vector3(0, 17.0, 0), hub + axis * s * 6.1 - out * 5.6 - Vector3(0, 17.0, 0), 0.25, paint)
	parts._block(self, hub - Vector3(0, R + 7.6, 0), Vector3(16.0, 1.4, 28.0), stone, Vector3(0, atan2(out.x, out.z), 0))
	var foot := Node3D.new()
	foot.position = hub - Vector3(0, R + 7.0, 0)
	add_child(foot)
	world._root(foot, {"id": 790 + index, "piece": "ruin", "band": "wild", "half": 11.0, "at": foot.position})
	# The cars: a floor, a rail, a striped roof gone grey.
	var shape := CylinderShape3D.new()
	shape.radius = 3.2
	shape.height = 0.5
	var tent: ArrayMesh = parts._once(["tent"], func(): return world.folds._lathe([Vector2(0.05, 1.5), Vector2(1.3, 0.75), Vector2(2.9, 0.0), Vector2(2.9, -0.35), Vector2(2.8, -0.35)], 24))
	for k in CARS:
		var car := moving_body(shape, Vector3(0, -0.25, 0))
		parts._mesh(car, Vector3(0, -0.25, 0), _drum(3.1, 0.5), floor_)
		parts._mesh(car, Vector3(0, -0.2, 0), _hoop(3.12, 0.16, 48), paint)
		parts._mesh(car, Vector3(0, 3.1, 0), tent, skin([Color(0.44, 0.15, 0.13), Color(0.62, 0.56, 0.44), Color(0.17, 0.26, 0.28), Color(0.55, 0.38, 0.16)][k % 4], "painted_plaster_wall", 0.4, 0.15))
		for j in 4:
			var a := TAU * (j + 0.5) / 4.0
			world.folds._tube(car, Vector3(cos(a) * 2.75, 0, sin(a) * 2.75), Vector3(cos(a) * 2.75, 3.0, sin(a) * 2.75), 0.06, iron)
		dress.lantern(Vector3(0, 2.7, 0), 0.5, Color(1.0, 0.8, 0.5))
		dress._close(car)
		wheel.cars.append(car)
	# The nest beside the top of it.
	var nest := hub + axis * 8.9 + Vector3(0, R - 1.6, 0)
	wheel.nest = nest
	world.folds._drum(self, nest, 4.4, 0.7, floor_)
	parts._mesh(self, nest, _hoop(4.4, 0.14, 48), paint)
	world.folds._tube(self, nest - Vector3(0, 0.7, 0), hub + axis * 6.2, 0.35, paint)
	var next := _further(nest)
	var stand := Node3D.new()
	stand.position = nest
	add_child(stand)
	if next.is_finite(): plate(stand, axis * 2.4, func(_from: Vector3) -> Array: return [func(_s: float) -> Vector3: return next], Color(1.0, 0.8, 0.45))
	wheel.next = next
	wheel.nodes = get_children().slice(first)          # for tools/dream_kit.gd
	solid.append([hub, R + 6.0])
	wheels.append(wheel)

# A step of the way up that can be thrown to from here: as high as there is, with nothing in between.
func _further(from: Vector3) -> Vector3:
	var best := Vector3.INF
	var most := -INF
	for route in world.plan.routes:
		if route.hard: continue
		for step in route.steps:
			if not step.kind in ["rest", "biome"]: continue
			var to: Vector3 = step.at
			var flat := Vector2(to.x - from.x, to.z - from.z).length()
			if flat < 24.0 or flat > 120.0 or to.y < from.y - 25.0 or to.y > from.y + 14.0 or to.y <= most: continue
			var open := true
			var top := maxf(from.y, to.y) + 9.0
			for i in range(1, 10):
				var t := i / 10.0
				var at := from.lerp(to, t)
				at.y = lerpf(lerpf(from.y, top, t * 2.0) if t < 0.5 else lerpf(top, to.y, t * 2.0 - 1.0), top, 0.25)
				if world.plan._taken(at, 2.0):
					open = false
					break
			if open:
				most = to.y
				best = to + Vector3(0, 0.9, 0)
	return best

# ---------------------------------------------------------------- the small moons

func _moons(island: Dictionary) -> void:
	for k in 2:
		var r := 36.0 + k * 11.0
		var y := -15.0 + k * 4.0
		var ok := true
		for j in 40:
			var a := TAU * j / 40.0
			if not clear(island.at + Vector3(sin(a) * r, y, cos(a) * r), 4.5, 4.0): ok = false
		var size := 2.6 + k * 0.8
		var ball := SphereShape3D.new()
		ball.radius = size
		var body: Node3D = moving_body(ball) if ok else Node3D.new()
		if not ok: add_child(body)
		var mesh: MeshInstance3D = parts._mesh(body, Vector3.ZERO, parts._ball(self, Vector3(0, -9999, 0), size, null).mesh, world.planet_look(island.id * 3 + k + 40, size))
		mesh.scale = Vector3.ONE
		moons.append({"node": body, "at": island.at, "r": r, "y": y, "rate": 2.4 / r * (1.0 if k else -1.0), "a": k * 2.0 + island.id, "tilt": 0.0 if ok else 0.35})

# ---------------------------------------------------------------- keeping it going

func _place(t: float) -> void:
	beat += 1
	var here: Vector3 = game.player.global_position if is_instance_valid(game.player) else Vector3.ZERO
	for belt in belts:
		var near: bool = here.distance_to(belt.city.at) < 520.0
		for isle in belt.isles:
			isle.body.visible = near
			# Far off, one in six at a time: nobody sees the difference.
			if near and ((isle.k + beat) % 6 == 0 or here.distance_squared_to(isle.body.position) < 8100.0): isle.body.transform = _isle_at(belt, isle.k, t)
	for wheel in wheels:
		if here.distance_to(wheel.at) > 420.0: continue
		if beat % 3 and here.distance_to(wheel.at) > 140.0: continue
		wheel.rim.basis = wheel.turned * Basis(Vector3.RIGHT, t * SPIN * wheel.way)
		for k in CARS: wheel.cars[k].position = _car_at(wheel, k, t)
	for moon in moons:
		if here.distance_to(moon.at) > 500.0: continue
		var a: float = moon.a + t * moon.rate
		moon.node.transform = Transform3D(Basis(Vector3(0.2, 1, 0.1).normalized(), t * 0.05), moon.at + Vector3(sin(a) * moon.r, moon.y + sin(a * 2.0) * moon.tilt * moon.r, cos(a) * moon.r))
	for ring in rings:
		if here.distance_to(ring[0].global_position) < 200.0: ring[0].rotation.y = fposmod(t * ring[1], TAU)

func update(delta: float, player: CharacterBody3D) -> void:
	_place(clock())
	# Loot that rides on something.
	if counted != game.pickups.size():
		counted = game.pickups.size()
		riding = game.pickups.filter(func(p): return p.has("ride"))
	for p in riding:
		if is_instance_valid(p.node):
			p.node.position = p.ride.call()
			p.origin = p.node.position
	var here := player.global_position
	for plate_ in plates:
		plate_.wait = maxf(0.0, plate_.wait - delta)
		if plate_.wait > 0.0 or not flight.is_empty() or not player.is_on_floor(): continue
		var at: Vector3 = plate_.node.global_transform * plate_.local
		if absf(here.x - at.x) < 1.3 and absf(here.z - at.z) < 1.3 and absf(here.y - at.y) < 1.4:
			plate_.wait = 1.5 if _throw(player, plate_.aim) else 0.3
	if not flight.is_empty(): _flying(delta, player)

# Guns and gifts that go round with it all.
func loot(guns: Array) -> Array:
	var out: Array = []
	var gifts := ["fury", "health", "leap", "energy", "health"]
	for belt in belts:
		for isle in belt.isles:
			var body: Node3D = isle.body
			var kind: String = guns[(belt.index * 5 + isle.k * 3) % guns.size()] if isle.k % 2 == 0 else gifts[(isle.k / 2 + belt.index) % 5]
			out.append({"pos": body.position, "kind": kind, "fixed": true, "ride": func() -> Vector3: return body.global_transform * Vector3(0.8, 0.8, -2.6)})
	for wheel in wheels:
		out.append({"pos": wheel.nest - wheel.axis * 0.2 + Vector3(0, 0.8, 0), "kind": ["plasma", "rail", "beam"][wheel.index], "fixed": true})
		out.append({"pos": wheel.nest + wheel.u * 2.6 + Vector3(0, 0.8, 0), "kind": "health"})
		for k in [1, 5]:
			var car: Node3D = wheel.cars[k]
			out.append({"pos": car.position, "kind": ["leap", "fury"][k / 4], "fixed": true, "ride": func() -> Vector3: return car.global_position + Vector3(0, 0.8, 0)})
	# And on the blocks of the cities under the cities.
	for town in world.weave.town.towns:
		for i in range(0, town.blocks.size(), 5):
			var block: Dictionary = town.blocks[i]
			var ring: Array = Weave.Under.RINGS[block.ring]
			var body: Node3D = block.body
			out.append({"pos": body.global_position, "kind": guns[(town.city * 4 + i) % guns.size()] if i % 2 == 0 else gifts[i % 5], "fixed": true, "ride": func() -> Vector3: return body.global_transform * Vector3(0, 0.8, ring[0] + 1.7)})
	return out
