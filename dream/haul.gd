extends Node3D
# THE HAUL: five lines, 420 m each, strung out in the empty sky between one city and the next. Each has a belt
# that goes up the world, a broken one that comes down it, and a railway, and all three run into one portal
# the size of a building at each end, which is the start of the next line. So it is one line two kilometres
# long: stay on and you ride from the lowest city to the highest, or walk off and see where you are.
#
# Portals travel on it too. Two slide across the belt and pass you up and down the line. One comes along the
# broken belt at you, and its other end is standing on a wagon of the train, or, when there is no train,
# hangs over the belt. All of it runs on the clock, so a room sees the same.
#
# Where the lines are was measured by tools/dream_more.gd, and is kept in dream/more.res.

const Gates := preload("res://dream/gates.gd")
const Orbit := preload("res://dream/orbit.gd")
const HALF := 210.0
const LONG := HALF * 2.0
const UP_X := 0.0
const UP_WIDE := 6.4
const UP_SPEED := 8.0
const DOWN_X := -9.0
const DOWN_WIDE := 5.0
const DOWN_SPEED := 7.0
const PIECE := 34.0                # the broken belt: this much belt, then a gap
const RAIL_X := 8.4
const DECK := 1.35                 # a wagon's floor, over the sleepers
const TRAIN_SPEED := 21.0
const TRAINS := 3
const WAGONS := ["loco", "flat", "gate", "tank", "box", "hopper", "flat", "box"]
const PITCH := 14.6
const CAR := 13.4
const CRATES := 20.0               # between things on the belt
const DOCKS := [-150.0, 150.0]
const DOCK_X := -17.5

var world
var game
var gates
var parts
var dress
var lines: Array = []
var aboard = null                  # [line, wagon] you are riding
var struck := 0.0
var clock_override := -1.0
var total := 0.0

func clock() -> float: return clock_override if clock_override >= 0.0 else Orbit.clock()

func setup(owner_world, frames: Array) -> void:
	world = owner_world
	game = world.game
	gates = world.gates
	parts = world.parts
	dress = world.Dress.new()
	dress.set_meta("whole", true)
	add_child(dress)
	dress.ready_for(world)
	total = LONG * frames.size()
	var cities: Array = world.plan.islands.filter(func(i): return i.piece == "#lotus" and not i.flip)
	for i in frames.size(): _line(i, frames[i], cities)
	for i in lines.size(): Gates.join(lines[i].out, lines[(i + 1) % lines.size()].into)
	dress._close(self)
	world.wear(self)
	_run(0.0, null, true)

# ---------------------------------------------------------------- building one

func _line(i: int, frame: Transform3D, cities: Array) -> void:
	var c: Array = parts._colours(cities[i])
	var next: Array = parts._colours(cities[mini(i + 1, cities.size() - 1)])
	var node := Node3D.new()
	node.transform = frame
	node.set_meta("whole", true)
	add_child(node)
	var line := {"i": i, "frame": frame, "node": node, "crates": {}, "cars": [], "docks": [], "shown": true}
	var steel: Material = parts._iron()
	var rust: Material = parts._rust()
	var walls: Material = parts._stone([Color(0.52, 0.42, 0.36), Color(0.40, 0.45, 0.42), Color(0.50, 0.48, 0.42), Color(0.40, 0.38, 0.46), Color(0.44, 0.38, 0.44)][i % 5], ["corrugated_iron_02", "factory_brick", "rusty_corrugated_iron", "box_profile_metal_sheet", "concrete_tile_facade"][i % 5], 0.3)
	# The long one, unbroken from portal to portal.
	world.play._strip(node, Vector3(UP_X, 0, 0), UP_WIDE, LONG + 2.0, UP_SPEED, c[0])
	# The broken one, the other way: gaps to jump, and no two pieces at one height.
	var many := int(LONG / (PIECE + 5.0))
	var pitch := LONG / many
	for k in many:
		var ends: bool = k == 0 or k == many - 1
		var y: float = 0.0 if ends else [0.0, 1.1, 1.9, 0.7, -0.6][(k * 3 + i) % 5]
		var from := -HALF + k * pitch
		world.play._strip(node, Vector3(DOWN_X, y, from + PIECE * 0.5 + (pitch - PIECE if k == many - 1 else 0.0)), DOWN_WIDE, PIECE, -DOWN_SPEED, c[1])
	_track(node, steel, rust)
	_frames(node, i, c)
	for s in [-1.0, 1.0]: _terminal(node, s, walls, steel, c[0] if s < 0.0 else next[0])
	# The ends. Facing inwards, as tall as the building.
	var half := Vector2(12.0, 4.6)
	var mid := Vector3(-0.8, half.y - 1.55, 0)
	line.into = gates.gate(frame * Gates.facing(mid + Vector3(0, 0, -HALF), Vector3.BACK), half, Gates.RECT)
	line.out = gates.gate(frame * Gates.facing(mid + Vector3(0, 0, HALF), Vector3.FORWARD), half, Gates.RECT)
	for g in [line.into, line.out]:
		g.sight = 150.0
		g.far = 460.0
	# What slides across the belt.
	line.slide = [gates.gate(frame, Vector2(1.45, 1.75), Gates.HEX), gates.gate(frame, Vector2(1.45, 1.75), Gates.HEX)]
	Gates.join(line.slide[0], line.slide[1])
	# What comes at you, where it goes with a train here, and where it goes without.
	line.runner = gates.gate(frame, Vector2(1.6, 1.9), Gates.ROUND)
	line.wagon = gates.gate(frame, Vector2(1.45, 1.9), Gates.ROUND)
	line.hang = gates.gate(frame * Gates.facing(Vector3(UP_X - 0.8, 13.0, 60.0), Vector3.DOWN, Vector3.FORWARD), Vector2(2.0, 2.0), Gates.ROUND)
	line.wagon.to = line.runner
	line.hang.to = line.runner
	line.runner.to = line.hang
	gates.switch(line.wagon, false)
	for k in 2: _dock(line, k, cities[mini(i + k, cities.size() - 1)], c if k == 0 else next, steel)
	for k in WAGONS.size(): line.cars.append(_wagon(line, k, WAGONS[k], steel, rust, i))
	lines.append(line)
	for z in range(-10, 11): world.orbit.solid.append([frame * Vector3(-2, 2, z * 21.0), 24.0])

func _track(node: Node3D, steel: Material, rust: Material) -> void:
	var y := -DECK
	parts._block(node, Vector3(RAIL_X, y - 0.45, 0), Vector3(3.6, 0.5, LONG + 34.0), rust)
	for s in [-0.75, 0.75]: parts._mesh(node, Vector3(RAIL_X + s, y - 0.04, 0), world.box_mesh(Vector3(0.12, 0.2, LONG + 34.0)), steel)
	var ties := MultiMesh.new()
	ties.transform_format = MultiMesh.TRANSFORM_3D
	ties.mesh = world.box_mesh(Vector3(2.9, 0.14, 0.42))
	ties.instance_count = int(LONG / 1.6)
	for k in ties.instance_count: ties.set_instance_transform(k, Transform3D(Basis(), Vector3(RAIL_X, y - 0.16, -HALF + 0.8 + k * 1.6)))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = ties
	shown.material_override = parts._stone(Color(0.40, 0.31, 0.24), "weathered_planks", 0.4)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(shown)

# A trestle under all three, and a gantry over them, every so often.
func _frames(node: Node3D, i: int, c: Array) -> void:
	var iron := Color(0.30, 0.27, 0.25)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = world.box_mesh(Vector3.ONE)
	var set_: Array = []
	var bar := func(a: Vector3, b: Vector3, thick: float) -> void:
		var way := b - a
		var up := Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
		set_.append(Transform3D(Basis.looking_at(way, up) * Basis.from_scale(Vector3(thick, thick, way.length())), (a + b) * 0.5))
	for x in [-11.0, -7.0, -2.6, 2.6]: bar.call(Vector3(x, -1.75, -HALF), Vector3(x, -1.75, HALF), 0.34)
	for x in [-11.0, 10.0]: bar.call(Vector3(x, -4.6, -HALF), Vector3(x, -4.6, HALF), 0.3)
	for k in 31:
		var z := -HALF + k * 14.0
		bar.call(Vector3(-11.6, -2.05, z), Vector3(10.4, -2.05, z), 0.36)
		bar.call(Vector3(-11.0, -2.0, z), Vector3(-11.0, -4.6, z), 0.22)
		bar.call(Vector3(10.0, -2.0, z), Vector3(10.0, -4.6, z), 0.22)
		if k < 30:
			for x in [-11.0, 10.0]: bar.call(Vector3(x, -4.6, z), Vector3(x, -1.9, z + 14.0), 0.16)
		if k % 3 == 0 and k > 0 and k < 30:
			for x in [-12.4, 11.2]: bar.call(Vector3(x, -2.1, z), Vector3(x, 8.4, z), 0.42)
			for x in [-12.4, 11.2]: bar.call(Vector3(x, 5.6, z), Vector3(x + (3.0 if x < 0.0 else -3.0), 8.2, z), 0.2)
			bar.call(Vector3(-12.8, 8.3, z), Vector3(11.6, 8.3, z), 0.5)
			bar.call(Vector3(-12.4, 9.5, z), Vector3(11.2, 9.5, z), 0.22)
			for x in range(-12, 11, 3): bar.call(Vector3(x, 8.4, z), Vector3(x + 1.5, 9.5, z), 0.13)
			for x in [DOWN_X, UP_X, RAIL_X]: dress.lantern(node.transform * Vector3(x, 7.5, z), 0.9, Color(c[0]).lerp(Color(1.0, 0.78, 0.5), 0.6), true)
	many.instance_count = set_.size()
	for k in set_.size(): many.set_instance_transform(k, set_[k])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = parts._stone(iron * 1.6, "rusty_metal_02", 0.5, 0.3)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(shown)
	parts._words(node, ["UP, EVENTUALLY", "STAND ON THE LEFT", "THIS IS NOT YOUR LUGGAGE", "NEARLY THE NEXT ONE", "LAST BELT BEFORE HEAVEN"][i % 5], Vector3(UP_X, 10.6, -HALF + 42.0), 1.5, Color(1.0, 0.86, 0.6), PI)

# What a train is inside of while it is on its way through.
func _terminal(node: Node3D, s: float, walls: Material, steel: Material, light: Color) -> void:
	var deep := 17.0
	var z := s * (HALF + deep * 0.5 + 0.3)
	for x in [-14.0, 12.4]: parts._block(node, Vector3(x, 2.6, z), Vector3(2.0, 13.0, deep), walls)
	parts._block(node, Vector3(-0.8, 8.4, z), Vector3(24.4, 1.4, deep), walls)
	parts._block(node, Vector3(-0.8, 2.6, s * (HALF + deep + 0.6)), Vector3(28.4, 13.0, 0.8), walls)
	parts._block(node, Vector3(-0.8, -3.2, z), Vector3(28.4, 1.4, deep), walls)
	parts._mesh(node, Vector3(-0.8, 9.1, z), world.play._half_barrel(14.2, deep + 0.6), parts._both(parts._rust()))
	for k in 3: parts._mesh(node, Vector3(-0.8, 9.1, z + (k - 1) * deep * 0.45), world.play._half_barrel(14.5, 0.5), parts._both(steel))
	for x in [-13.2, 11.6]: parts._mesh(node, Vector3(x, 3.0, s * (HALF - 0.1)), world.box_mesh(Vector3(0.5, 10.6, 0.5)), steel)
	parts._mesh(node, Vector3(-0.8, 8.0, s * (HALF - 0.1)), world.box_mesh(Vector3(25.2, 0.5, 0.5)), steel)
	for k in 9: parts._ball(node, Vector3(-12.0 + k * 2.8, 8.6, s * (HALF - 0.35)), 0.2, parts._glow(light))

# A platform at the side with a door to a city on it, and somebody waiting.
func _dock(line: Dictionary, k: int, city: Dictionary, c: Array, steel: Material) -> void:
	var node: Node3D = line.node
	var at := Vector3(DOCK_X, 0, DOCKS[k])
	parts._block(node, at - Vector3(0, 0.6, 0), Vector3(10.0, 1.2, 24.0), parts._stone(Color(0.52, 0.49, 0.45), "rectangular_paving", 0.3))
	for x in [-5.0, 5.0]: parts._mesh(node, at + Vector3(x, -0.1, 0), world.box_mesh(Vector3(0.2, 0.34, 24.2)), steel)
	var half := Vector2(1.6, 2.1)
	var here: Gates.Gate = gates.gate(line.frame * Gates.facing(at + Vector3(-3.6, half.y + 0.05, 0), Vector3.RIGHT), half, Gates.ARCH)
	# At the city: a stone of its own by a gate, clear of the brass plates, which have every other one.
	var door: Array = city.doors[(1 if k == 0 else 3) % city.doors.size()]
	var inward: Vector3 = (Vector3(city.at.x, 0, city.at.z) - Vector3(door[0].x, 0, door[0].z)).normalized()
	var foot: Vector3 = Vector3(door[0].x, city.at.y, door[0].z) + inward * 10.0 - inward.cross(Vector3.UP) * 5.0
	var stand := Transform3D(Basis.looking_at(-inward, Vector3.UP), foot)
	parts._block(self, stand * Vector3(0, 0.02, -1.6), Vector3(4.4, 0.36, 5.4), parts._stone(Color(0.50, 0.47, 0.43), "rectangular_paving", 0.3), stand.basis.get_euler())
	var there: Gates.Gate = gates.gate(stand * Gates.facing(Vector3(0, half.y + 0.22, 0), Vector3.FORWARD), half, Gates.ARCH)
	Gates.join(here, there)
	line.docks.append({"at": line.frame * at, "gate": here, "city": there})
	# Two trampolines, a lamp and what somebody left.
	for s in [-1.0, 1.0]: world.plate(node, at + Vector3(-1.0, 0, s * 8.6), (line.i + k) % 4, line.frame * (at + Vector3(-1.0, 0, s * 8.6)), 1.8)
	for s in [-1.0, 1.0]:
		var post: Vector3 = at + Vector3(-4.4, 0, s * 5.0)
		dress.rod(line.frame * post, line.frame * (post + Vector3(0, 4.0, 0)), 0.16, Color(0.2, 0.18, 0.17))
		dress.lantern(line.frame * (post + Vector3(0, 4.4, 0)), 0.8, c[0])

# ---------------------------------------------------------------- the train

# Its own +z is the way it goes; its floor is at 0.
func _wagon(line: Dictionary, k: int, kind: String, steel: Material, rust: Material, seed_: int) -> Dictionary:
	var body := AnimatableBody3D.new()
	body.collision_layer = 1       # not the layer that carries you: _carry() does it, at any speed
	body.collision_mask = 0
	body.sync_to_physics = false
	body.set_meta("slick", true)
	body.set_meta("whole", true)
	line.node.add_child(body)
	var paint: Material = world.orbit.skin([Color(0.50, 0.20, 0.14), Color(0.22, 0.36, 0.38), Color(0.52, 0.42, 0.20), Color(0.34, 0.36, 0.40)][(k + seed_) % 4], "corrugated_iron_02", 0.3, 0.3)
	var dark: Material = world.orbit.skin(Color(0.16, 0.15, 0.15), "rusty_metal_02", 0.4, 0.4)
	var wood: Material = world.orbit.skin(Color(0.46, 0.36, 0.27), "weathered_planks", 0.35, 0.15)
	var solid := func(at: Vector3, size: Vector3, skin: Material) -> void:
		var held := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		held.shape = box
		held.position = at
		body.add_child(held)
		if skin: parts._mesh(body, at, world.box_mesh(size), skin)
	solid.call(Vector3(0, -0.2, 0), Vector3(3.1, 0.4, CAR), wood if kind in ["flat", "gate"] else dark)
	for x in [-1.45, 1.45]: parts._mesh(body, Vector3(x, -0.32, 0), world.box_mesh(Vector3(0.18, 0.5, CAR)), dark)
	for z in [-4.4, 4.4]:
		parts._mesh(body, Vector3(0, -0.75, z), world.box_mesh(Vector3(2.0, 0.35, 2.8)), dark)
		for x in [-0.8, 0.8]:
			for e in [-0.95, 0.95]:
				var wheel := parts._mesh(body, Vector3(x, -0.88, z + e), world.orbit._drum(0.46, 0.16, 20), steel) as MeshInstance3D
				wheel.rotation.z = PI * 0.5
	for z in [-CAR * 0.5, CAR * 0.5]:
		for x in [-0.95, 0.95]: (parts._mesh(body, Vector3(x, -0.35, z), world.orbit._drum(0.24, 0.5, 16), steel) as MeshInstance3D).rotation.x = PI * 0.5
	match kind:
		"loco":
			solid.call(Vector3(0, 1.15, 1.2), Vector3(2.1, 2.3, 9.4), paint)
			solid.call(Vector3(0, 1.6, -4.8), Vector3(3.0, 3.2, 3.0), paint)
			parts._mesh(body, Vector3(0, 3.3, -4.8), world.box_mesh(Vector3(3.3, 0.2, 3.4)), dark)
			for s in [-1.0, 1.0]: parts._mesh(body, Vector3(s * 0.8, 2.2, -3.27), world.box_mesh(Vector3(1.1, 0.9, 0.06)), parts._glow(Color(1.0, 0.76, 0.42)))
			for z in 5: for s in [-1.0, 1.0]: parts._mesh(body, Vector3(s * 1.07, 1.2, -2.0 + z * 1.6), world.box_mesh(Vector3(0.06, 1.5, 1.1)), dark)
			parts._mesh(body, Vector3(0, 2.7, 2.6), world.orbit._drum(0.34, 0.9, 20), dark)
			for s in [-1.0, 1.0]: parts._ball(body, Vector3(s * 0.7, 1.7, 5.95), 0.24, parts._glow(Color(1.0, 0.93, 0.74)))
			parts._mesh(body, Vector3(0, -0.45, 6.75), world.box_mesh(Vector3(3.0, 0.8, 0.16)), steel)
		"box":
			solid.call(Vector3(0, 1.45, 0), Vector3(2.9, 2.9, CAR - 0.6), paint)
			parts._mesh(body, Vector3(0, 2.95, 0), world.box_mesh(Vector3(3.1, 0.12, CAR - 0.4)), dark)
			for s in [-1.0, 1.0]:
				parts._mesh(body, Vector3(s * 1.48, 1.4, 0), world.box_mesh(Vector3(0.1, 2.5, 3.0)), rust)
				for z in [-5.6, -3.6, 3.6, 5.6]: parts._mesh(body, Vector3(s * 1.48, 1.45, z), world.box_mesh(Vector3(0.1, 2.8, 0.14)), dark)
		"tank":
			var held := CollisionShape3D.new()
			var tube := CylinderShape3D.new()
			tube.radius = 1.3
			tube.height = CAR - 1.6
			held.shape = tube
			held.position.y = 1.25
			held.rotation.x = PI * 0.5
			body.add_child(held)
			(parts._mesh(body, Vector3(0, 1.25, 0), world.orbit._drum(1.3, CAR - 1.6), paint) as MeshInstance3D).rotation.x = PI * 0.5
			for z in [-4.0, 0.0, 4.0]: (parts._mesh(body, Vector3(0, 1.25, z), world.orbit._hoop(1.31, 0.06, 40), dark) as MeshInstance3D).rotation.x = PI * 0.5
			parts._mesh(body, Vector3(0, 2.7, 0), world.orbit._drum(0.45, 0.4, 20), dark)
		"hopper":
			for s in [-1.0, 1.0]: solid.call(Vector3(s * 1.4, 0.75, 0), Vector3(0.16, 1.5, CAR - 0.4), paint)
			for s in [-1.0, 1.0]: solid.call(Vector3(0, 0.75, s * (CAR * 0.5 - 0.3)), Vector3(2.9, 1.5, 0.16), paint)
			solid.call(Vector3(0, 0.45, 0), Vector3(2.7, 0.9, CAR - 0.7), world.orbit.skin(Color(0.20, 0.19, 0.19), "gravel_floor", 0.5, 0.2))
		"flat":
			solid.call(Vector3(0, 0.65, 4.2), Vector3(1.9, 1.3, 2.4), wood)
			solid.call(Vector3(-0.2, 0.45, -4.4), Vector3(1.5, 0.9, 1.7), paint)
	return {"body": body, "kind": kind, "k": k, "was": Transform3D(), "here": false}

# Where a wagon is on a line, as metres from its middle: nearest of the trains, which is the only one that can be here.
func _along(i: int, k: int, t: float) -> float:
	var best := INF
	for n in TRAINS:
		var s := t * TRAIN_SPEED + n * total / TRAINS - k * PITCH - (i + 0.5) * LONG
		var z := fposmod(s + total * 0.5, total) - total * 0.5
		if absf(z) < absf(best): best = z
	return best

func _run(delta: float, player, first := false) -> void:
	var t := clock()
	var here: Vector3 = player.global_position if player else Vector3(0, -9999, 0)
	struck = maxf(0.0, struck - delta)
	var before = aboard
	aboard = null
	for line in lines:
		var frame: Transform3D = line.frame
		var local := frame.affine_inverse() * here
		# From the next line you see this one through the end of it.
		var near := first or (absf(local.y) < 150.0 and local.length() < 620.0)
		if near != line.shown:
			line.shown = near
			line.node.visible = near
		if not near and not _through_from(line, here): 
			for car in line.cars: car.here = false
			continue
		_crates(line, t, local, first)
		_portals(line, t, first)
		var hooked := false
		for car in line.cars:
			var z := _along(line.i, car.k, t)
			var on := absf(z) < HALF + CAR * 0.5 + 0.6
			var to := Transform3D(Basis(), Vector3(RAIL_X, 0, z))
			var whole := frame * to
			var body: AnimatableBody3D = car.body
			if on != body.visible or first:
				body.visible = on
				body.collision_layer = 1 if on else 0
			if on:
				var jumped: bool = not car.here or car.was.origin.distance_to(whole.origin) > 4.0
				body.transform = to
				if player and not jumped: _carry(line, car, whole, player, before)
				car.was = whole
				if car.kind == "gate":
					hooked = absf(z) < HALF - 4.0
					gates.move(line.wagon, whole * Gates.facing(Vector3(0, 1.95, 4.6), Vector3.FORWARD), jumped)
			car.here = on
		if hooked != line.wagon.on or first:
			gates.switch(line.wagon, hooked)
			line.runner.to = line.wagon if hooked else line.hang
	if before != null and aboard == null and player:
		# You keep what the train gave you.
		var way: Vector3 = lines[before[0]].frame.basis.z
		if gates.since > 0.1:
			player.velocity += way * TRAIN_SPEED * 0.8
			game.air_momentum = true
			game.left_speed = Vector2(player.velocity.x, player.velocity.z).length()

func _through_from(line: Dictionary, here: Vector3) -> bool:
	for g: Gates.Gate in [line.into, line.out]:
		if g.to and here.distance_to(g.to.frame.origin) < g.sight + 12.0:
			line.node.visible = true
			line.shown = true
			return true
	return false

func _carry(line: Dictionary, car: Dictionary, to: Transform3D, player: CharacterBody3D, before) -> void:
	var at: Vector3 = car.was.affine_inverse() * player.global_position
	var was_on: bool = before != null and before[0] == line.i
	# Standing on it, or in the air over it since you last stood on it.
	if absf(at.x) < 1.9 and absf(at.z) < PITCH * 0.5 and at.y > -0.3 and at.y < (7.5 if was_on else 3.6):
		if was_on or player.is_on_floor() or player.velocity.y <= 0.5:
			player.global_position += to.origin - car.was.origin
			aboard = [line.i, car.k]
			return
	var local := to.affine_inverse() * player.global_position
	if struck <= 0.0 and absf(local.x) < 1.9 and absf(local.z) < CAR * 0.5 + 0.7 and local.y > -1.9 and local.y < -0.3:
		struck = 1.5
		game._player_damage(45, to.origin, true)
		player.velocity = to.basis.z * 20.0 + to.basis.x * signf(local.x + 0.01) * 13.0 + Vector3.UP * 11.0

func _portals(line: Dictionary, t: float, first: bool) -> void:
	var frame: Transform3D = line.frame
	var a: float = t * 0.55 + line.i * 1.3
	gates.move(line.slide[0], frame * Gates.facing(Vector3(-0.9 + sin(a) * 1.5, 1.85, -118.0), Vector3.FORWARD), first)
	gates.move(line.slide[1], frame * Gates.facing(Vector3(-0.9 - sin(a) * 1.5, 1.85, 44.0), Vector3.BACK), first)
	var run := 330.0
	var z: float = fposmod(t * 5.0 + line.i * 61.0, run) - run * 0.5
	gates.move(line.runner, frame * Gates.facing(Vector3(DOWN_X + sin(t * 0.8) * 0.7, 3.3 + sin(t * 1.1) * 0.5, z), Vector3.BACK), first or z < -run * 0.5 + 0.3)

func _crates(line: Dictionary, t: float, local: Vector3, first: bool) -> void:
	var count := int(LONG / CRATES)
	for k in count:
		# Which of them this is, all the way along the line, so it is the same thing on both sides of a portal.
		var s := fposmod(k * CRATES + fposmod(t * UP_SPEED, LONG), LONG)
		var z := s - HALF
		var body = line.crates.get(k)
		var shown := first or absf(z - local.z) < 170.0
		if not shown:
			if body and body.visible:
				body.visible = false
				body.collision_layer = 0
			continue
		if body == null:
			body = world.play._thing(line.node, k)
			line.crates[k] = body
		if not body.visible:
			body.visible = true
			body.collision_layer = 3
		body.position = Vector3(UP_X + 2.0, 0.03, z)

func update(delta: float, player: CharacterBody3D) -> void: _run(delta, player)

func loot(guns: Array) -> Array:
	var out: Array = []
	for line in lines:
		for k in 2: out.append({"pos": line.docks[k].at + line.frame.basis * Vector3(1.5, 0.7, 0), "kind": guns[(line.i * 7 + k * 3) % guns.size()], "fixed": true})
		for k in 5: out.append({"pos": line.frame * Vector3(-10.2, 3.2, -150.0 + k * 75.0), "kind": ["health", "ammo", "fury", "energy", "leap"][(k + line.i) % 5], "fixed": true})
		var ride: Node3D = line.cars[4].body
		out.append({"pos": ride.global_position, "kind": guns[(line.i * 11 + 5) % guns.size()], "fixed": true, "ride": func() -> Vector3: return ride.global_transform * Vector3(0, 3.7, 0)})
	return out
