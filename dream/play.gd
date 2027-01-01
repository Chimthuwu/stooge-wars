extends Node3D
# What the city squares do while you stand in them. All of it is out in the open: no portal here shuts you in.
#   THE FLOOR   is dream/weave.gd: hexagons that turn and part, with a hall and a crypt under them.
#               under each, so what you fall into is somewhere else.
#   THE LOOP    a well, and its other end on a tower beside it. Fall in, fly out of the top, fall in again:
#               each time round you have fallen further than you climbed, so each time you come out faster.
#               Let it build and it throws you onto a ring of stone 34 m up, with a door on it one city on.
#   THE FALL    a hole in the paving and its other end straight above it: cars have been falling through the
#               two of them for ever. Step in and fall with it; lean, and you are out.
#   THE BELT    somebody's furniture, going from city to city through a hole at each end. Ride it: it only
#               ever goes down.
# Everything runs off the clock, so everyone in a room sees the same floor open.

const Gates := preload("res://dream/gates.gd")
const Parts := preload("res://dream/parts.gd")
const Autos := preload("res://sky/autos.gd")
const RISE := 7.0              # how much higher the top end of a loop is
const NEST := 34.0             # the ring over a loop
const BELT_LONG := 14.0
const BELT_SPEED := 3.2
const GAP := 7.0               # between things on a belt
# What goes along the belts: [surface, tint, size]
const FREIGHT := [["weathered_planks", "a58a68", Vector3(1.9, 1.7, 2.1)], ["rusty_metal_02", "8a8f92", Vector3(1.6, 2.0, 1.6)], ["corrugated_iron_02", "5d7280", Vector3(2.0, 1.9, 2.5)], ["weathered_planks", "8c7452", Vector3(1.5, 1.2, 1.5)], ["box_profile_metal_sheet", "8c4a38", Vector3(1.9, 2.1, 2.4)], ["blue_metal_plate", "9aa4a8", Vector3(1.8, 1.3, 2.2)], ["old_stone_wall", "a8a298", Vector3(1.6, 1.6, 1.6)]]

const BELT := """
shader_type spatial;
uniform vec3 tint : source_color;
uniform float speed;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float z = p.z - TIME * speed;
	float slat = smoothstep(0.0, 0.10, abs(fract(z * 1.6) - 0.5));
	float arrow = fract((z - abs(p.x) * 0.8 * -sign(speed)) * 0.34);
	float on = smoothstep(0.0, 0.03, arrow) * smoothstep(0.26, 0.22, arrow) * step(abs(p.x), 0.95);
	ALBEDO = mix(vec3(0.03), vec3(0.11, 0.105, 0.12), slat);
	EMISSION = tint * on * 0.8;
	ROUGHNESS = 0.55;
}
"""

var world
var game
var gates
var parts
var loops: Array = []             # {a, b, middle, rings, best}
var falls: Array = []             # {low, high, things, frame}
var falling := false
var belts: Array = []             # the line of them: {frame, long, things: {index: body}}
var riding := -1                  # the loop you are in
var turns := 0
var cities: Array = []

func setup(owner_world, owner_gates, owner_parts) -> void:
	world = owner_world
	game = world.game
	gates = owner_gates
	parts = owner_parts
	cities = world.plan.islands.filter(func(i): return i.piece == "#lotus" and not i.flip)
	for i in cities.size():
		var fold := int(cities[i].fold)
		# The arches have squares 2, 4 and 5 round the plaza: what is left is for the loop and the belt.
		var free: Array = range(fold).filter(func(k): return not k in [2 % fold, 4 % fold, 5 % fold])
		_loop(self, _square(cities[i], float(free[0]) if not free.is_empty() else 0.5, 21.5), parts._colours(cities[i]), parts.outs[mini(i, parts.outs.size() - 1)])
		_fall(_square(cities[i], float(free[2]) if free.size() > 2 else 2.5, 21.0), parts._colours(cities[i]), i)
		_belt(i, _square(cities[i], float(free[1]) if free.size() > 1 else 3.5, 23.0), parts._colours(cities[i]))
	for i in belts.size():
		if i > 0: Gates.join(belts[i].out, belts[i - 1].into)
	if not belts.is_empty():
		# The bottom of the line drops what it carries out of the sky over its own plaza.
		var end := Gates.Gate.new()
		end.half = Vector2(1.55, 1.55)
		end.frame = Gates.facing(belts[0].frame.origin + Vector3(0, 24, 0), Vector3.DOWN)
		belts[0].out.to = end
		belts[-1].into.to = end

# A frame on a city's plaza: -z towards the middle, x along the ring.
func _square(city: Dictionary, k: float, r: float) -> Transform3D:
	var angle := k * TAU / int(city.fold)
	return Transform3D(Basis(Vector3.UP, city.turn + angle), parts._in_city(city, angle, r, 0.0))

func _holder(parent: Node3D, frame: Transform3D) -> Node3D:
	var node := Node3D.new()
	node.set_meta("whole", true)
	node.transform = frame
	parent.add_child(node)
	return node

func _shader(key: String, code: String) -> ShaderMaterial: return parts._code(key, code)

# ---------------------------------------------------------------- the loop

func _loop(parent: Node3D, frame: Transform3D, c: Array, out, big := 1.0) -> Dictionary:
	var node := _holder(parent, frame)
	var whole: Transform3D = parent.global_transform * frame if parent.is_inside_tree() else parent.transform * frame
	var half := 2.7
	var a: Gates.Gate = gates.gate(whole * Gates.facing(Vector3(-4.6, 0.09, 0), Vector3.UP, Vector3.RIGHT), Vector2(half, half), Gates.ROUND, c[0], c[1], 0.35)
	a.wet = true
	var b: Gates.Gate = gates.gate(whole * Gates.facing(Vector3(4.6, RISE + 0.1, 0), Vector3.UP, Vector3.LEFT), Vector2(half, half), Gates.ROUND, c[1].lightened(0.25), c[0], 0.35)
	Gates.join(a, b)
	b.wet = true
	var pale: Material = parts._stone(c[2], "concrete_slab_wall", 0.22, 0.3)
	var dark: Material = parts._stone(c[3], "concrete_slab_wall", 0.22, 0.3)
	var brass: Material = parts._iron()
	# The tower the top end sits on, narrower in the middle.
	for part in [[0.4, 6.8, 0.8], [RISE * 0.5, 4.4, RISE - 1.6], [RISE - 0.42, 6.8, 0.8]]:
		var body: StaticBody3D = parts._block(node, Vector3(4.6, part[0], 0), Vector3(part[1] * 0.92, part[2], part[1] * 0.92), null)
		var drum := CylinderMesh.new()
		drum.top_radius = part[1] * 0.5
		drum.bottom_radius = part[1] * 0.5
		drum.height = part[2]
		drum.radial_segments = 40
		parts._mesh(body, Vector3.ZERO, drum, dark if part[1] < 5.0 else pale)
	for at in [Vector3(-4.6, 0.06, 0), Vector3(4.6, RISE + 0.02, 0)]:
		var lip := TorusMesh.new()
		lip.inner_radius = half + 0.1
		lip.outer_radius = half + 0.5
		lip.rings = 56
		lip.ring_segments = 10
		parts._mesh(node, at, lip, brass).scale.y = 0.45
	# Hoops to be thrown through, and the ring at the top.
	var hoops: Array = []
	for y in [12.5, 19.0, 25.5]:
		var hoop := TorusMesh.new()
		hoop.inner_radius = 7.6
		hoop.outer_radius = 7.9
		hoop.rings = 72
		hoop.ring_segments = 8
		hoops.append(parts._mesh(node, Vector3(0, y, 0), hoop, parts._plain((c[1] as Color).darkened(0.2), 0.7)))
	var many := 16
	for k in many:
		if k == 4: continue       # one piece short, so you can see it is not a lid
		var way := Basis(Vector3.UP, TAU * k / many)
		parts._block(node, way * Vector3(0, 0, -10.2) + Vector3(0, NEST - 0.4, 0), Vector3(4.35, 0.8, 4.4), parts._stone(Color(0.58, 0.52, 0.45), "weathered_planks", 0.3) if k % 4 else parts._rust(), Vector3(0, TAU * k / many, 0))
		parts._ball(node, way * Vector3(0, 0, -12.2) + Vector3(0, NEST + 0.55, 0), 0.3, parts._glow(c[0]))
	var arch: Gates.Gate = gates.gate(whole * Gates.facing(Vector3(0, NEST + 2.3, 11.3), Vector3.FORWARD), Vector2(1.7, 2.2), Gates.ARCH, c[0], c[1], 0.3)
	if out is Transform3D:
		var end := Gates.Gate.new()
		end.frame = out
		end.half = Vector2(2.0, 2.55)
		arch.to = end
		arch.through = func(_g): game._narrate("ONE CITY ON", 2.6, 3)
	var made := {"a": a, "b": b, "middle": whole.origin, "hoops": hoops, "arch": arch, "lit": (c[0] as Color), "dim": (c[1] as Color).darkened(0.2)}
	loops.append(made)
	var index := loops.size() - 1
	a.through = func(_g): _round(index)
	return made

func _round(index: int) -> void:
	var player: CharacterBody3D = game.player
	turns = turns + 1 if riding == index else 1
	riding = index
	# All of what you have fallen, even where the game stops you falling faster; never more than the ring needs.
	var g := _pull(player)
	var earned := sqrt(121.0 + 2.0 * g * RISE * (turns - 1))
	player.velocity.y = clampf(maxf(player.velocity.y, earned), 11.0, sqrt(2.0 * g * (NEST + 3.5 - RISE)))
	if turns > 1: game._feedback("ROUND %d" % turns, 1.0, 2)

func _pull(player: CharacterBody3D) -> float: return float(game.arena_gravity) * float(game.gravity_scale(player.global_position))

func _looping(delta: float, player: CharacterBody3D) -> void:
	if riding < 0: return
	var l: Dictionary = loops[riding]
	var here := player.global_position
	if player.is_on_floor() and gates.since > 0.2 or here.distance_to(l.middle) > 90.0:
		for hoop in l.hoops: hoop.material_override = parts._plain(l.dim, 0.7)
		riding = -1
		turns = 0
		return
	for hoop in l.hoops:
		if here.y > l.middle.y + hoop.position.y - 0.5 and player.velocity.y > 0.0: hoop.material_override = parts._glow(l.lit)
	# Leave the keys alone and you fall back where you came from; lean, and you are off.
	if Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2: return
	var to: Vector3 = l.a.frame.origin
	var g := _pull(player)
	var left := (player.velocity.y + sqrt(maxf(0.0, player.velocity.y * player.velocity.y + 2.0 * g * maxf(0.0, here.y - to.y)))) / g
	var want := Vector3(to.x - here.x, 0, to.z - here.z) / maxf(left, 0.08)
	var blend := 1.0 - exp(-9.0 * delta)
	player.velocity.x = lerpf(player.velocity.x, want.x, blend)
	player.velocity.z = lerpf(player.velocity.z, want.z, blend)

# ---------------------------------------------------------------- the endless fall

const TALL_FALL := 27.0
const FALLING := 13.0          # how fast the furniture goes

func _fall(frame: Transform3D, c: Array, city: int) -> void:
	var node := _holder(self, frame)
	var half := Vector2(3.4, 3.4)
	var shape: int = [Gates.FLOWER, Gates.HEX, Gates.STAR, Gates.ROUND, Gates.EYE, Gates.HEX][city % 6]
	var low: Gates.Gate = gates.gate(frame * Gates.facing(Vector3(0, 0.09, 0), Vector3.UP, Vector3.FORWARD), half, shape)
	var high: Gates.Gate = gates.gate(frame * Gates.facing(Vector3(0, TALL_FALL, 0), Vector3.DOWN, Vector3.FORWARD), half, shape)
	Gates.join(low, high)
	low.wet = true
	# Four thin posts hold the top one up, with rings between that turn against each other.
	var brass: Material = parts._iron()
	for k in 4:
		var way := Basis(Vector3.UP, PI * 0.25 + PI * 0.5 * k)
		var post := CylinderMesh.new()
		post.top_radius = 0.16
		post.bottom_radius = 0.26
		post.height = TALL_FALL + 0.6
		var body: StaticBody3D = parts._block(node, way * Vector3(0, 0, 5.2) + Vector3(0, TALL_FALL * 0.5, 0), Vector3(0.4, TALL_FALL, 0.4), null)
		parts._mesh(body, Vector3.ZERO, post, brass)
	for y in [0.06, 9.0, 18.0, TALL_FALL]:
		var ring := TorusMesh.new()
		ring.inner_radius = 5.0
		ring.outer_radius = 5.4
		ring.rings = 64
		ring.ring_segments = 8
		parts._mesh(node, Vector3(0, y, 0), ring, brass if y > 1.0 else parts._stone(c[2], "concrete_slab_wall", 0.22, 0.3))
	# Drawn only: you fall among them, not into them.
	var things: Array = []
	for k in 4:
		var one: MeshInstance3D = Autos.single((k * 3 + city) % 8, Autos.PAINTS[(k * 5 + city * 2) % Autos.PAINTS.size()])
		node.add_child(one)
		things.append(one)
	falls.append({"low": low, "high": high, "things": things, "frame": frame})

func _falls_run(now: float, delta: float, player: CharacterBody3D) -> void:
	var here := player.global_position
	falling = false
	for f in falls:
		var at: Vector3 = f.frame.origin
		if here.distance_squared_to(at) > 14400.0: continue
		for k: int in f.things.size():
			var y: float = TALL_FALL + 2.5 - fposmod(now * FALLING + k * (TALL_FALL + 5.0) / f.things.size(), TALL_FALL + 5.0)
			var a := k * 2.4
			f.things[k].transform = Transform3D(Basis.from_euler(Vector3(-PI * 0.5 + 0.35 * sin(now * 0.8 + k), now * 0.5 + k * 1.7, 0.3 * sin(now * 0.6 + k * 2.0))), Vector3(cos(a) * 0.9, y, sin(a) * 0.9))
			# Half through the floor is through the floor: nothing of it is seen below the paving or over the top.
			f.things[k].visible = y > -2.2 and y < TALL_FALL + 2.2
		var off: Vector2 = Vector2(at.x - here.x, at.z - here.z)
		if off.length() > 4.0 or here.y < at.y - 1.0 or here.y > at.y + TALL_FALL or player.is_on_floor() or player.velocity.y > -8.0: continue
		falling = true
		if Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2: continue
		var blend := 1.0 - exp(-6.0 * delta)
		player.velocity.x = lerpf(player.velocity.x, off.x * 2.0, blend)
		player.velocity.z = lerpf(player.velocity.z, off.y * 2.0, blend)

# ---------------------------------------------------------------- the belt

# A box round the back of a gate, for things to be inside of on their way through.
func _housing(node: Node3D, frame: Transform3D, half: Vector2, skin: Material, trim: Material, deep := 3.4) -> void:
	var h := _holder(node, frame)
	for s in [-1.0, 1.0]: parts._block(h, Vector3(s * (half.x + 0.3), 0, -deep * 0.5 + 0.1), Vector3(0.6, half.y * 2.0 + 1.2, deep + 0.2), skin)
	parts._block(h, Vector3(0, half.y + 0.3, -deep * 0.5 + 0.1), Vector3(half.x * 2.0, 0.6, deep + 0.2), skin)
	parts._block(h, Vector3(0, 0, -deep - 0.1), Vector3(half.x * 2.0 + 1.2, half.y * 2.0 + 1.2, 0.4), skin)
	for s in [-1.0, 1.0]: parts._mesh(h, Vector3(s * (half.x + 0.12), 0, 0.24), world.box_mesh(Vector3(0.24, half.y * 2.0 + 0.4, 0.12)), trim)
	parts._mesh(h, Vector3(0, half.y + 0.12, 0.24), world.box_mesh(Vector3(half.x * 2.0 + 0.48, 0.24, 0.12)), trim)
	_dress_housing(h, half, trim, deep)

# A barrel roof with hoops on it, a chimney, and portholes with something going round behind them.
func _dress_housing(h: Node3D, half: Vector2, trim: Material, deep: float) -> void:
	# Its lower half is inside the box's own roof, and stops short of the hole.
	parts._mesh(h, Vector3(0, half.y + 0.55, -deep * 0.5 - 0.3), _half_barrel(half.x + 0.75, deep + 0.4), parts._both(parts._rust()))
	for k in range(1, 4):
		parts._mesh(h, Vector3(0, half.y + 0.55, 0.3 - k * (deep + 0.2) / 3.2), _half_barrel(half.x + 0.84, 0.16), parts._both(trim))
	var stack := CylinderMesh.new()
	stack.top_radius = 0.42
	stack.bottom_radius = 0.28
	stack.height = 2.0
	parts._mesh(h, Vector3(half.x * 0.4, half.y + 2.2, -deep * 0.7), stack, trim)
	for s in [-1.0, 1.0]:
		for k in 2:
			var port := TorusMesh.new()
			port.inner_radius = 0.42
			port.outer_radius = 0.62
			port.rings = 32
			var spot := Vector3(s * (half.x + 0.62), 0.2, -deep * (0.28 + 0.44 * k))
			parts._mesh(h, spot, port, trim).rotation.z = PI * 0.5
			var pane := CylinderMesh.new()
			pane.top_radius = 0.46
			pane.bottom_radius = 0.46
			pane.height = 0.04
			parts._mesh(h, spot, pane, parts._glow(Color(1.0, 0.72, 0.36))).rotation.z = PI * 0.5
			var wheel: MeshInstance3D = parts._mesh(h, spot + Vector3(s * 0.05, 0, 0), world.box_mesh(Vector3(0.04, 0.8, 0.12)), parts._plain(Color(0.10, 0.08, 0.08)))
			parts.spinners.append([wheel, Vector3.RIGHT, 1.6])
			parts._mesh(wheel, Vector3.ZERO, world.box_mesh(Vector3(0.04, 0.12, 0.8)), parts._plain(Color(0.10, 0.08, 0.08)))

# The top half of a barrel lying along z, 0.6 as tall as it is wide, with its ends closed.
func _half_barrel(r: float, long: float) -> ArrayMesh:
	return parts._once(["barrel", r, long], func():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 20:
			var a := [Vector3(cos(PI * k / 20.0) * r, sin(PI * k / 20.0) * r * 0.6, long * 0.5), Vector3(cos(PI * (k + 1) / 20.0) * r, sin(PI * (k + 1) / 20.0) * r * 0.6, long * 0.5)]
			var back := Vector3(0, 0, -long)
			for tri in [[a[0], a[0] + back, a[1]], [a[1], a[0] + back, a[1] + back], [a[0], a[1], Vector3(0, 0, long * 0.5)], [a[1] + back, a[0] + back, Vector3(0, 0, -long * 0.5)]]:
				for p in tri: tool.add_vertex(p)
		tool.generate_normals()
		return tool.commit())

func _strip(node: Node3D, at: Vector3, wide: float, long: float, speed: float, hue: Color, thick := 0.9) -> StaticBody3D:
	var body: StaticBody3D = parts._block(node, at - Vector3(0, thick * 0.5, 0), Vector3(wide, thick, long), parts._stone(Color(0.16, 0.16, 0.17), "rusty_metal_02", 0.5))
	body.collision_layer = 3          # only what is on layer 2 carries you (sky/base.gd)
	body.constant_linear_velocity = node.global_basis * Vector3(0, 0, speed) if node.is_inside_tree() else node.basis * Vector3(0, 0, speed)
	var look := _shader("freight belt", BELT)
	look.set_shader_parameter("tint", hue)
	look.set_shader_parameter("speed", speed)
	parts._mesh(node, at + Vector3(0, 0.005, 0), world.box_mesh(Vector3(wide - 0.5, 0.03, long)), look)
	for s in [-1.0, 1.0]: parts._mesh(node, at + Vector3(s * (wide * 0.5 - 0.12), 0.04, 0), world.box_mesh(Vector3(0.24, 0.14, long)), parts._iron())
	return body

func _belt(i: int, frame: Transform3D, c: Array) -> void:
	# Along the ring: its own +z is the way things go.
	var along := Transform3D(frame.basis * Basis(Vector3.UP, PI * 0.5), frame.origin)
	var node := _holder(self, along)
	var top := 0.8
	_strip(node, Vector3(0, top, 0), 3.4, BELT_LONG + 6.4, BELT_SPEED, c[0], top)
	var half := Vector2(1.55, 1.55)
	var skin: Material = parts._stone(Color(0.55, 0.54, 0.52), "corrugated_iron_02", 0.35)
	var into := Gates.facing(Vector3(0, top + half.y, -BELT_LONG * 0.5), Vector3.BACK)
	var out := Gates.facing(Vector3(0, top + half.y, BELT_LONG * 0.5), Vector3.FORWARD)
	for f in [into, out]: _housing(node, f, half, skin, parts._iron())
	belts.append({"frame": along, "node": node, "top": top, "things": {},
		"into": gates.gate(along * into, half, Gates.RECT, c[0], c[1], 0.08), "out": gates.gate(along * out, half, Gates.RECT, c[1], c[0], 0.08)})

func _thing(parent: Node3D, which: int) -> AnimatableBody3D:
	var spec: Array = FREIGHT[which % FREIGHT.size()]
	var size: Vector3 = spec[2]
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 3
	body.collision_mask = 0
	body.set_meta("slick", true)
	var shape := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = size
	shape.shape = hull
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	# It moves, so its surface must move with it: laid on by the box's own faces, not by where it is.
	var skin: StandardMaterial3D = parts._once(["freight", which % FREIGHT.size()], func():
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(spec[1]) * 1.5
		made.albedo_texture = load("res://art/surface/%s_a.jpg" % spec[0])
		made.normal_enabled = true
		made.normal_texture = load("res://art/surface/%s_n.jpg" % spec[0])
		made.roughness = 0.8
		made.uv1_triplanar = true
		made.uv1_scale = Vector3.ONE * 0.45
		return made)
	parts._mesh(body, Vector3(0, size.y * 0.5, 0), world.box_mesh(size * 0.96), skin)
	# Battens or angle iron along every edge, and two bands round it.
	var edge: StandardMaterial3D = parts._once(["freight edge"], func():
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(0.62, 0.58, 0.54)
		made.albedo_texture = load("res://art/surface/rusty_metal_02_a.jpg")
		made.roughness = 0.6
		made.uv1_triplanar = true
		return made)
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			parts._mesh(body, Vector3(a * (size.x * 0.5 - 0.06), size.y * 0.5, b * (size.z * 0.5 - 0.06)), world.box_mesh(Vector3(0.13, size.y, 0.13)), edge)
			parts._mesh(body, Vector3(a * (size.x * 0.5 - 0.06), size.y * (0.5 + 0.5 * b) - 0.06 * b, 0), world.box_mesh(Vector3(0.13, 0.13, size.z)), edge)
			parts._mesh(body, Vector3(0, size.y * (0.5 + 0.5 * b) - 0.06 * b, a * (size.z * 0.5 - 0.06)), world.box_mesh(Vector3(size.x, 0.13, 0.13)), edge)
	parent.add_child(body)
	return body

func _freight(now: float, here: Vector3) -> void:
	var count := int(BELT_LONG * belts.size() / GAP)
	var total := count * GAP
	if count == 0: return
	for i in belts.size():
		var belt: Dictionary = belts[i]
		var near: bool = here.distance_squared_to(belt.frame.origin) < 8100.0 or (i + 1 < belts.size() and here.distance_squared_to(belts[i + 1].frame.origin) < 1600.0) or (i > 0 and here.distance_squared_to(belts[i - 1].frame.origin) < 1600.0)
		# The line runs from the top city down, so a belt's place along it counts from the other end.
		var start := (belts.size() - 1 - i) * BELT_LONG
		for k in count:
			var s := fposmod(k * GAP + now * BELT_SPEED - start + 3.0, total) - 3.0
			var shown := near and s < BELT_LONG + 3.0
			var body = belt.things.get(k)
			if not shown:
				if body and body.visible:
					body.visible = false
					body.collision_layer = 0
				continue
			if body == null:
				body = _thing(belt.node, k)
				belt.things[k] = body
			if not body.visible:
				body.visible = true
				body.collision_layer = 3
			body.position = Vector3(0, belt.top + 0.03, s - BELT_LONG * 0.5)

func update(delta: float, player: CharacterBody3D) -> void:
	var now := fmod(Time.get_unix_time_from_system(), 100000.0)
	var here := player.global_position
	_looping(delta, player)
	_falls_run(now, delta, player)
	_freight(now, here)
