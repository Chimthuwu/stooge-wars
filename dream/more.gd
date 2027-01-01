extends Node3D
# What fills the sky between the cities, on top of the ways up in dream/layout.res: more ways, out of every
# gate and round the sides of the cities; belts from one way to another; fields of trampolines; floors that
# turn; long beams that go round, to ride or to jump; and flights: a door that throws you across the sky into
# another door, and that one into the next, a hundred metres up in four throws. Where it all stands was found by
# tools/dream_more.gd in the finished world, clear of everything, and is kept in dream/more.res.
# After any new layout, or a move of anything large, run that tool again.

const FILE := "res://dream/more.res"
const BELTS := [6.0, 8.0, 9.5]

const Gates := preload("res://dream/gates.gd")
const OVER := 5.0                  # how far over the next door a throw goes

var world
var parts
var dress
var saved := {"hauls": [], "routes": [], "belts": [], "fields": [], "mills": [], "beams": [], "shafts": [], "flights": []}
var turning: Array = []            # [body, speed]
var spots: Array = []              # where somebody could stand, for dream/foes.gd

func read() -> void:
	if not ResourceLoader.exists(FILE): return
	var from: Resource = load(FILE)
	for key in saved: saved[key] = from.get_meta(key, [])

func setup(owner_world) -> void:
	world = owner_world
	parts = world.parts
	dress = world.Dress.new()
	dress.set_meta("whole", true)
	add_child(dress)
	dress.ready_for(world)
	dress.rng.seed = 5150
	for route in saved.routes:
		for i in route.steps.size():
			var step: Dictionary = route.steps[i]
			if not step.kind in ["mover", "spin", "phase", "crumble"]: dress._step(step, String(world.Plan.band_at(step.at.y).name), i)
	for i in saved.belts.size(): _belt(saved.belts[i][0], saved.belts[i][1], i)
	for i in saved.fields.size(): _field(saved.fields[i], i)
	for i in saved.mills.size(): _mill(saved.mills[i], i)
	for i in saved.beams.size(): _beam(saved.beams[i], i)
	for i in saved.flights.size(): _flight(saved.flights[i], i)
	dress._close(self)
	world.wear(self)

func _hue(y: float) -> Color: return world._style(y).rim
func _floor(y: float) -> Material:
	var name_: String = world.Plan.band_at(y).name
	return parts._stone(Color(world._style(y).deck).lightened(0.12), world.GROUND[name_], 0.35, 0.3)

# From one way to another: a belt as long as it needs to be.
func _belt(a: Vector3, b: Vector3, i: int) -> void:
	var node := Node3D.new()
	node.transform = Transform3D(Basis.looking_at(a - b, Vector3.UP), (a + b) * 0.5)
	add_child(node)
	var long := a.distance_to(b)
	var hue := _hue(a.y)
	world.play._strip(node, Vector3.ZERO, 3.6, long, BELTS[i % 3], hue)
	var frame := node.transform
	for k in int(long / 9.0) + 1:
		var z := -long * 0.5 + 1.0 + k * (long - 2.0) / maxf(1.0, int(long / 9.0))
		for s in [-1.0, 1.0]: dress.rod(frame * Vector3(s * 1.9, -0.9, z), frame * Vector3(s * 1.9, 0.75, z), 0.09, Color(0.26, 0.24, 0.23))
		dress.rod(frame * Vector3(-1.9, -1.0, z), frame * Vector3(1.9, -1.0, z), 0.2, Color(0.3, 0.22, 0.17))
	for s in [-1.0, 1.0]: dress.rod(frame * Vector3(s * 1.9, 0.75, -long * 0.5 + 1.0), frame * Vector3(s * 1.9, 0.75, long * 0.5 - 1.0), 0.07, Color(0.34, 0.30, 0.27))
	dress.lantern(frame * Vector3(1.9, 1.3, -long * 0.5 + 1.0), 0.7, hue)
	dress.lantern(frame * Vector3(-1.9, 1.3, long * 0.5 - 1.0), 0.7, hue)

# Seven trampolines, no two at one height: bounce about, or bounce off the top one to somewhere better.
func _field(at: Vector3, i: int) -> void:
	var hue := _hue(at.y)
	for k in 7:
		var a := k * TAU / 6.0 + i
		var here := at + (Vector3.ZERO if k == 6 else Vector3(sin(a) * 6.4, [0.0, 1.5, 3.0, 4.5, 3.0, 1.5][k], cos(a) * 6.4))
		var body: StaticBody3D = parts._block(self, here - Vector3(0, 0.35, 0), Vector3(4.0, 0.7, 4.0), _floor(at.y), Vector3(0, a, 0))
		if at.y < world.Plan.WALL_FROM: body.remove_meta("slick")
		world.plate(self, here, (i + k) % 4, null, 1.7)
		parts._mesh(self, here - Vector3(0, 0.1, 0), world.box_mesh(Vector3(4.1, 0.1, 4.1)), parts._glow(hue * 0.8)).rotation.y = a
		dress.put("cone", here + Vector3(0, -2.1, 0), Vector3(3.4, -2.8, 3.4), Color(0.30, 0.26, 0.25), a, false, true)
		if k < 6: dress.rod(here - Vector3(0, 0.6, 0), at - Vector3(0, 0.6, 0), 0.12, Color(0.3, 0.27, 0.25))

# Three floors that turn against each other. The middle one is somewhere to stand, and somebody does.
func _mill(at: Vector3, i: int) -> void:
	for k in 3:
		var r: float = [4.6, 3.6, 3.6][k]
		var here: Vector3 = at + [Vector3.ZERO, Vector3(8.8, 1.3, 1.0), Vector3(-8.6, -1.1, -1.4)][k].rotated(Vector3.UP, i * 1.1)
		var shape := CylinderShape3D.new()
		shape.radius = r
		shape.height = 0.8
		var body: AnimatableBody3D = world.orbit.moving_body(shape, Vector3(0, -0.4, 0))
		body.position = here
		var top: Material = world.orbit.skin(Color(world._style(at.y).deck).lightened(0.2), world.GROUND[world.Plan.band_at(at.y).name], 0.3, 0.3)
		parts._mesh(body, Vector3(0, -0.4, 0), world.orbit._drum(r - 0.05, 0.8), top)
		parts._mesh(body, Vector3(0, -0.08, 0), world.orbit._hoop(r, 0.12, 48), parts._glow(_hue(at.y) * 0.9))
		for j in 4: parts._mesh(body, Vector3(sin(j * PI * 0.5), 0.01, cos(j * PI * 0.5)) * Vector3(r * 0.6, 1, r * 0.6), world.box_mesh(Vector3(0.14, 0.05, r * 0.7)), parts._glow(_hue(at.y) * 0.7)).rotation.y = j * PI * 0.5
		dress.rod(here - Vector3(0, 0.8, 0), here - Vector3(0, 6.0, 0), 0.7, Color(0.27, 0.24, 0.23), false, true)
		dress.put("cone", here - Vector3(0, 7.0, 0), Vector3(2.6, -2.4, 2.6), Color(0.25, 0.22, 0.21), 0.0, false, true)
		turning.append([body, [0.5, -0.8, 0.8][k]])
	spots.append(at)

# A beam 22 m long going round on a post, and a stone at each quarter.
func _beam(at: Vector3, i: int) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 0.8, 22.0)
	var body: AnimatableBody3D = world.orbit.moving_body(shape, Vector3(0, -0.4, 0))
	body.position = at
	parts._mesh(body, Vector3(0, -0.4, 0), world.box_mesh(shape.size), world.orbit.skin(Color(0.42, 0.31, 0.22), "weathered_planks", 0.35, 0.2))
	for z in [-10.4, -5.0, 0.0, 5.0, 10.4]: parts._mesh(body, Vector3(0, -0.4, z), world.box_mesh(Vector3(2.02, 0.92, 0.3)), parts._iron())
	for s in [-1.0, 1.0]: parts._ball(body, Vector3(0, -0.4, s * 11.1), 0.3, parts._glow(_hue(at.y)))
	dress.rod(at - Vector3(0, 0.8, 0), at - Vector3(0, 7.0, 0), 0.8, Color(0.27, 0.24, 0.23), false, true)
	turning.append([body, 0.42 if i % 2 else -0.42])
	for k in 4:
		var a := k * PI * 0.5 + 0.4
		var here := at + Vector3(sin(a) * 14.4, [0.4, 1.6, 0.4, 2.4][k], cos(a) * 14.4)
		parts._block(self, here - Vector3(0, 0.4, 0), Vector3(3.6, 0.8, 3.6), _floor(at.y), Vector3(0, a, 0))
		parts._mesh(self, here - Vector3(0, 0.1, 0), world.box_mesh(Vector3(3.7, 0.1, 3.7)), parts._glow(_hue(at.y) * 0.8)).rotation.y = a
		if k == 3: world.plate(self, here, i % 4, null, 1.4)

# {base, way, catches: [where each throw is caught], throws: [where each starts], goal}
func _flight(f: Dictionary, i: int) -> void:
	var gates = world.gates
	var hue := _hue(f.base.y)
	var way: Vector3 = f.way
	var shape: int = [Gates.ROUND, Gates.STAR, Gates.HEX, Gates.FLOWER][i % 4]
	parts._block(self, f.base - Vector3(0, 0.4, 0), Vector3(6.0, 0.8, 6.0), _floor(f.base.y), Vector3(0, atan2(way.x, way.z), 0))
	dress.put("cone", f.base + Vector3(0, -3.0, 0), Vector3(5.0, -4.2, 5.0), Color(0.30, 0.26, 0.25), 0.0, false, true)
	world._sign(self, f.base + Vector3(0, 5.4, 0), "WALK IN", hue.lightened(0.4), 56)
	var from: Gates.Gate = gates.gate(Gates.facing(f.base + way * 1.8 + Vector3(0, 2.1, 0), -way), Vector2(1.7, 2.0), shape)
	for k in f.throws.size():
		var start: Vector3 = f.throws[k]
		var last: bool = k == f.throws.size() - 1
		var aim: Vector3 = f.goal + Vector3(0, 0.9, 0) if last else f.catches[k] - Vector3(0, 0.9, 0)
		var speed: Vector3 = world.orbit._speed(start, func(_s: float) -> Vector3: return aim, OVER, _pull(start))[0]
		var out: Gates.Gate = gates.gate(Gates.facing(start + Vector3(0, 0.9, 0), speed), Vector2(2.4, 2.4), shape)
		from.to = out                # and back in by it, to the start
		out.to = from
		from.through = _thrown.bind(aim)
		if last: break
		# The door that catches you faces the way you come in.
		var g := _pull(start)
		var time: float = world.orbit._speed(start, func(_s: float) -> Vector3: return aim, OVER, g)[1]
		var coming := speed - Vector3(0, g * time, 0)
		from = gates.gate(Gates.facing(f.catches[k], -Vector3(coming.x, coming.y * 0.35, coming.z)), Vector2(3.4, 3.4), shape)
		from.sight = 110.0

func _pull(at: Vector3) -> float: return float(world.game.arena_gravity) * float(world.game.gravity_scale(at))

# Out of a door and off to the next. The keys steer; leave them alone and it takes you there (dream/orbit.gd).
func _thrown(_gate, aim: Vector3) -> void:
	var player: CharacterBody3D = world.game.player
	player.velocity = world.orbit._speed(player.global_position, func(_s: float) -> Vector3: return aim, OVER, _pull(player.global_position))[0]
	world.game.left_speed = Vector2(player.velocity.x, player.velocity.z).length()
	world.orbit.flight = {"aim": func(_s: float) -> Vector3: return aim, "flown": 0.0}
	world.game._play_cue_3d("boing2", player.global_position)

func update(player: CharacterBody3D) -> void:
	var t: float = world.Orbit.clock()
	for entry in turning:
		if entry[0].position.distance_squared_to(player.global_position) < 40000.0: entry[0].rotation.y = fposmod(t * entry[1], TAU)

func loot(guns: Array) -> Array:
	var out: Array = []
	for i in saved.fields.size(): out.append({"pos": saved.fields[i] + Vector3(0, 9.0, 0), "kind": ["leap", "fury", "health", guns[(i * 3) % guns.size()]][i % 4], "fixed": true})
	for i in saved.mills.size(): out.append({"pos": saved.mills[i] + Vector3(0, 0.8, 0), "kind": guns[(i * 7 + 2) % guns.size()], "fixed": true})
	for i in saved.beams.size(): out.append({"pos": saved.beams[i] + Vector3(0, 0.9, 0), "kind": ["health", "ammo"][i % 2], "fixed": true})
	return out
