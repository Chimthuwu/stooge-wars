extends Node3D
# The second city, under the first. Fall through a plaza (dream/weave.gd) and this is what you land in:
# three storeys of streets on three rings, with houses on top of them and more hung upside down beneath.
# While the clocks stand still it is a small city that fits together. Then the clocks turn: the rings wheel
# against each other, blocks climb and sink past one another from storey to storey, whoever is on them goes
# with them, and it all locks into another city.
#
# Everything is worked out from the time of day, so it is the same for everybody in a room. Nothing can
# meet: a ring turns as one piece, and each of its six columns holds two blocks for three storeys, so there
# is always an empty place to move into and the upper block stays the upper one (LEVELS).

const Lotus := preload("res://dream/lotus.gd")
const Dress := preload("res://dream/dress.gd")

const STILL := 14.0
const TURN := 10.0
const CYCLE := STILL + TURN        # 7200 s of clock is 300 of these, which 4 and 6 both go into: no seam
const STOREYS := [-11.5, -19.5, -27.5]
const RINGS := [[6.3, 12.6], [13.0, 19.6], [20.0, 26.8]]
const WAY := [1.0, -1.0, 1.0]
const COLUMNS := 6
const THICK := 0.9
# [the upper block's storey, the lower one's] as a column goes round.
const LEVELS := [[0, 2], [1, 2], [0, 2], [0, 1]]
const NEAR := 75.0

var weave
var world
var game
var parts
var towns: Array = []              # {frame, back, at, blocks: [{body, ring, column, which}], wheels, dial}
var slabs: Array = []              # one mesh to a ring
var hulls: Array = []
var last := -1
var told := -1

static func ease_(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)

# [which city it is in, how far into the change 0..1]
static func when(t: float) -> Array:
	var e := floori(t / CYCLE)
	return [e, maxf(0.0, t - e * CYCLE - STILL) / TURN]

# Where a block is: [angle, height], in the plaza's own space.
static func pose(ring: int, column: int, which: int, t: float) -> Array:
	var w := when(t)
	var round_ := ease_((w[1] - 0.1 * ring) / 0.75)
	var lift := ease_((w[1] - 0.15 - 0.05 * (column % 3)) / 0.6)
	var k: int = (int(w[0]) + column + ring * 2) % 4
	return [(WAY[ring] * (w[0] + round_) + column) * TAU / COLUMNS, lerpf(STOREYS[LEVELS[k][which]], STOREYS[LEVELS[(k + 1) % 4][which]], lift)]

func setup(owner_weave) -> void:
	weave = owner_weave
	world = weave.world
	game = world.game
	parts = weave.parts
	for ring in 3:
		slabs.append(_slab(ring))
		hulls.append(_hulls(ring))

# ---------------------------------------------------------------- one block of streets

static func _on(ring: int, degrees: float, r: float, y := 0.0) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(sin(a) * r, y, cos(a) * r)

# Half a block's angle at a radius: the gap between two is as wide at the middle as at the rim.
static func _half(r: float) -> float: return PI / COLUMNS - 0.22 / r

func _slab(ring: int) -> ArrayMesh:
	var r0: float = RINGS[ring][0]
	var r1: float = RINGS[ring][1]
	var many := 6 + ring * 4
	var made := ArrayMesh.new()
	var p := func(s: float, r: float, y: float) -> Vector3:
		var a := s * _half(r)
		return Vector3(sin(a) * r, y, cos(a) * r)
	var quad := func(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3):
		for v in [a, c, b, a, d, c]:
			tool.set_normal(n)
			tool.add_vertex(v)
	# The paving, what is under it, and a brass edge let in all the way round.
	for part in 3:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in many:
			var s0 := -1.0 + 2.0 * k / many
			var s1 := -1.0 + 2.0 * (k + 1) / many
			match part:
				0: quad.call(tool, p.call(s0, r0, 0.0), p.call(s1, r0, 0.0), p.call(s1, r1, 0.0), p.call(s0, r1, 0.0), Vector3.UP)
				1:
					quad.call(tool, p.call(s0, r0 + 0.5, -THICK), p.call(s0, r1 - 0.5, -THICK), p.call(s1, r1 - 0.5, -THICK), p.call(s1, r0 + 0.5, -THICK), Vector3.DOWN)
					var out: Vector3 = (p.call((s0 + s1) * 0.5, 1.0, 0.0) as Vector3).normalized()
					quad.call(tool, p.call(s0, r1, 0.0), p.call(s1, r1, 0.0), p.call(s1, r1 - 0.5, -THICK), p.call(s0, r1 - 0.5, -THICK), out)
					quad.call(tool, p.call(s1, r0, 0.0), p.call(s0, r0, 0.0), p.call(s0, r0 + 0.5, -THICK), p.call(s1, r0 + 0.5, -THICK), -out)
				2:
					quad.call(tool, p.call(s0, r0, 0.02), p.call(s1, r0, 0.02), p.call(s1, r0 + 0.22, 0.02), p.call(s0, r0 + 0.22, 0.02), Vector3.UP)
					quad.call(tool, p.call(s0, r1 - 0.22, 0.02), p.call(s1, r1 - 0.22, 0.02), p.call(s1, r1, 0.02), p.call(s0, r1, 0.02), Vector3.UP)
		for side in [-1.0, 1.0]:
			var a: Vector3 = p.call(side, r0, 0.0)
			var b: Vector3 = p.call(side, r1, 0.0)
			var across: Vector3 = Vector3.UP.cross((b - a).normalized()) * side
			if part == 1:
				var low := [p.call(side, r0 + 0.5, -THICK), p.call(side, r1 - 0.5, -THICK)]
				if side > 0.0: quad.call(tool, b, a, low[0], low[1], across)
				else: quad.call(tool, a, b, low[1], low[0], across)
			elif part == 2:
				var up := Vector3(0, 0.02, 0)
				if side > 0.0: quad.call(tool, a + up - across * 0.22, a + up, b + up, b + up - across * 0.22, Vector3.UP)
				else: quad.call(tool, a + up, a + up - across * 0.22, b + up - across * 0.22, b + up, Vector3.UP)
		tool.commit(made)
	return made

func _hulls(ring: int) -> Array:
	var out: Array = []
	var many := 3
	for k in many:
		var points := PackedVector3Array()
		for s in [-1.0 + 2.0 * k / many, -1.0 + 2.0 * (k + 0.5) / many, -1.0 + 2.0 * (k + 1) / many]:
			for r in RINGS[ring]:
				for y in [0.0, -THICK]: points.append(Vector3(sin(s * _half(r)) * r, y, cos(s * _half(r)) * r))
		var hull := ConvexPolygonShape3D.new()
		hull.points = points
		out.append(hull)
	return out

# A photographed surface that travels with what it is on.
func _skin(tint: Color, tex: String, scale_: float, gloss: float) -> Material:
	return parts._once(["carried", tint, tex, scale_], func():
		var made: StandardMaterial3D = parts._stone(tint, tex, scale_, gloss).duplicate()
		made.uv1_world_triplanar = false
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		return made)

# What stands on a block and what hangs under it. Two to a ring for the upper blocks and two for the lower.
# Houses keep to one side of the block and what hangs to the other, so no roof ever meets a chimney pot.
func _design(city: Dictionary, index: int, ring: int, which: int, kind: int) -> Dictionary:
	var hand: Lotus = Lotus.new()          # borrowed for its palette, its houses and their roofs
	hand.world = world
	hand.entry = city
	hand.fold = int(city.fold)
	hand.look = Lotus.LOOKS[int(city.look)]
	hand.rng.seed = hash([90417, "under", index, ring, which, kind])
	hand.dress = Dress.new()
	hand.dress.ready_for(world)
	hand.dress.rng.seed = hand.rng.seed
	hand.solid = StaticBody3D.new()
	var rng: RandomNumberGenerator = hand.rng
	var dress = hand.dress
	var r0: float = RINGS[ring][0]
	var r1: float = RINGS[ring][1]
	var hard: Array = []
	var side := -1.0 if kind == 0 else 1.0
	var glow: Color = hand.colour("light")
	var iron := Color(0.17, 0.15, 0.14)
	# Houses: along the outer edge, the street on the inside.
	var many: int = [1, 2, 3][ring]
	for k in many:
		var wide: float = [3.2, 3.5, 3.6][ring]
		var deep: float = [2.8, 2.9, 3.0][ring]
		var r := r1 - deep * 0.5 - 0.35
		var degrees: float = side * [13.0, 7.0 + k * 13.5, 5.5 + k * 8.6][ring]
		var tall := 4.3 + 0.55 * ((k + kind + index) % 3) * 0.5
		var turn := Basis(Vector3.UP, deg_to_rad(degrees) + PI)
		hand.tower(_on(ring, degrees, r, 0.0), turn, Vector3(wide, tall, deep), k + kind * 2 + ring, [0.1, 0.5, 0.8][(k + ring) % 3], 0.75)
		if k == many - 1:
			# A way up on to the roofs: crates of the same stone, a jump apart.
			for step in 2:
				var at := _on(ring, degrees + side * ([-15.0, -11.0, -8.0][ring] if many == 1 else 0.0), r - deep * 0.5 - 0.75 - 0.0 * step)
				at += turn * Vector3((0.55 - step * 1.45) * side, 0, 0)
				var size := Vector3(1.35, 1.5 * (step + 1), 1.35)
				dress._put("box", Transform3D(turn * Basis.from_scale(size), at + Vector3(0, size.y * 0.5, 0)), hand.colour("walls", 2 + step) * 0.5)
				dress._put("box", Transform3D(turn * Basis.from_scale(Vector3(1.5, 0.12, 1.5)), at + Vector3(0, size.y, 0)), hand.colour("roof") * 0.9)
				hard.append([size, Transform3D(turn, at + Vector3(0, size.y * 0.5, 0))])
	# Under the upper blocks the same street again, for whoever lives the other way up.
	if which == 0:
		var down := Basis(Vector3.RIGHT, PI)
		for k in many + 1:
			var degrees: float = -side * [8.0 + k * 11.0, 5.0 + k * 9.0, 5.0 + k * 7.0][ring]
			var turn := Basis(Vector3.UP, deg_to_rad(degrees)) * down
			var size := Vector3([1.9, 2.4, 2.6][ring], 2.3 + 0.6 * ((k + index) % 3) * 0.5, [1.9, 2.4, 2.6][ring])
			var at := _on(ring, degrees, (r0 + r1) * 0.5 + (1.4 if k % 2 else -1.0), -THICK + 0.05)
			hand.tower(at, turn, size, k + 3, 0.1, 0.8, false)
			dress._put("spire", Transform3D(turn * Basis.from_scale(Vector3(size.x * 1.15, 1.1, size.z * 1.15)), at - Vector3(0, size.y + 0.55, 0)), hand.colour("roof") * 1.2)
	else:
		# And under the lower ones, roots and lamps on chains.
		for k in 4 + ring * 2:
			var at := _on(ring, rng.randf_range(-24.0, 24.0), rng.randf_range(r0 + 0.8, r1 - 0.8), -THICK)
			var long := rng.randf_range(0.7, 2.2)
			dress.rod(at, at - Vector3(0, long, 0), 0.05, iron)
			dress.lantern(at - Vector3(0, long + 0.2, 0), 0.34, glow)
	# The open side: a tree, lamps, somewhere to sit.
	var tree := _on(ring, -side * [15.0, 15.0, 18.0][ring], r1 - 1.6)
	dress._put("drum", Transform3D(Basis.from_scale(Vector3(1.9, 0.5, 1.9)), tree + Vector3(0, 0.25, 0)), hand.colour("stone", 1) * 0.55)
	hard.append([Vector3(1.4, 0.5, 1.4), Transform3D(Basis(), tree + Vector3(0, 0.25, 0))])
	dress.rod(tree, tree + Vector3(0.15, 2.0, 0.1), 0.2, Color(0.24, 0.16, 0.11))
	for k in 5:
		var a := k * 2.4
		dress._put("leaf", Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(1.5, 1.2, 1.5)), tree + Vector3(cos(a) * 0.65, 2.4 + 0.25 * (k % 3), sin(a) * 0.65)), hand.colour("leaf", k))
	for k in 2 + ring:
		var at := _on(ring, lerpf(-23.0, 23.0, float(k) / (1 + ring)), r0 + 0.65)
		dress.rod(at, at + Vector3(0, 2.7, 0), 0.075, iron)
		dress.lantern(at + Vector3(0, 2.75, 0), 0.42, glow)
	if ring > 0:
		var at := _on(ring, -side * 6.0, r1 - 1.0)
		var turn := Basis(Vector3.UP, deg_to_rad(-side * 6.0))
		for slat in 3: dress._put("box", Transform3D(turn * Basis.from_scale(Vector3(1.8, 0.05, 0.15)), at + turn * Vector3(0, 0.46, (slat - 1) * 0.19)), Color(0.36, 0.23, 0.14))
		for x in [-0.75, 0.75]: dress._put("box", Transform3D(turn * Basis.from_scale(Vector3(0.08, 0.45, 0.5)), at + turn * Vector3(x, 0.22, 0)), iron)
	# Kept as meshes: each design is worn by three blocks.
	var kept := Node3D.new()
	dress._close(kept)
	var houses := MultiMesh.new()
	houses.transform_format = MultiMesh.TRANSFORM_3D
	houses.use_colors = true
	houses.use_custom_data = true
	houses.mesh = world.box_mesh(Vector3.ONE)
	houses.instance_count = hand.towers.size()
	for i in hand.towers.size():
		houses.set_instance_transform(i, hand.towers[i][0])
		houses.set_instance_color(i, hand.towers[i][1])
		houses.set_instance_custom_data(i, hand.towers[i][2])
	var show := MultiMeshInstance3D.new()
	show.multimesh = houses
	show.material_override = _wall(city, hand)
	show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kept.add_child(show)
	for shape in hand.solid.get_children(): hard.append([shape.shape.size, shape.transform])
	hand.solid.free()
	hand.dress.free()
	hand.free()
	return {"look": kept, "hard": hard}

# The houses are drawn by the city's own wall shader, at a bit over half size: small streets, not cut-off ones.
func _wall(city: Dictionary, hand) -> ShaderMaterial:
	return world._shared(["under wall", city.look], func():
		var made := ShaderMaterial.new()
		made.shader = world._shared(["under wall code"], func():
			var code := Shader.new()
			code.code = Lotus.WALL.replace("length(MODEL_MATRIX[2].xyz));", "length(MODEL_MATRIX[2].xyz)) * 1.75;")
			return code)
		made.set_shader_parameter("grain", load("res://art/surface/%s_a.jpg" % hand.look.tex))
		made.set_shader_parameter("grain_n", load("res://art/surface/%s_n.jpg" % hand.look.tex))
		for key in ["trim", "light", "roof"]: made.set_shader_parameter(key, hand.colour(key))
		return made)

# ---------------------------------------------------------------- one town

func town(frame: Transform3D, city: Dictionary, index: int) -> void:
	var c: Array = parts._colours(city)
	var paved := _skin(Color(0.66, 0.61, 0.55).lerp(c[2], 0.3), ["rectangular_paving", "hexagonal_concrete_paving", "herringbone_pavement"][index % 3], 0.24, 0.4)
	var under := _skin(Color(0.5, 0.45, 0.42).lerp(c[3], 0.35), ["old_stone_wall", "castle_brick_07", "dark_rock"][index % 3], 0.3, 0.25)
	var brass := _skin(Color(0.78, 0.60, 0.34), "metal_plate", 0.6, 0.6)
	var holder := Node3D.new()
	holder.transform = frame
	holder.set_meta("whole", true)
	add_child(holder)
	var made := {"frame": frame, "back": frame.affine_inverse(), "at": frame * Vector3(0, -20, 0), "holder": holder, "blocks": [], "wheels": [], "dials": [], "city": index}
	for ring in 3:
		for which in 2:
			var designs := [_design(city, index, ring, which, 0), _design(city, index, ring, which, 1)]
			for column in COLUMNS:
				var design: Dictionary = designs[column % 2]
				var body := AnimatableBody3D.new()
				body.collision_layer = 3
				body.collision_mask = 0
				body.sync_to_physics = false
				body.set_meta("slick", true)
				for hull in hulls[ring]:
					var shape := CollisionShape3D.new()
					shape.shape = hull
					body.add_child(shape)
				for box in design.hard:
					var shape := CollisionShape3D.new()
					shape.shape = parts._once(["shape", box[0]], func():
						var it := BoxShape3D.new()
						it.size = box[0]
						return it)
					shape.transform = box[1]
					body.add_child(shape)
				var floor_: MeshInstance3D = parts._mesh(body, Vector3.ZERO, slabs[ring], null)
				for s in 3: floor_.set_surface_override_material(s, [paved, under, brass][s])
				body.add_child(design.look if column < 2 else design.look.duplicate())
				holder.add_child(body)
				made.blocks.append({"body": body, "ring": ring, "column": column, "which": which})
	_clockwork(holder, made, c)
	towns.append(made)
	_place(made, weave.clock())

const DIAL := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform vec3 face : source_color;
uniform vec3 ink : source_color;
uniform vec3 light : source_color;
uniform sampler2D worn : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 hands;          // hour and minute, in turns
uniform float awake;
float band(float d, float w) { float f = fwidth(d) + 0.0005; return 1.0 - smoothstep(w - f, w + f, abs(d)); }
float hand(vec2 q, float turn, float from, float to, float w) {
	float a = turn * 6.28318;
	float along = q.x * sin(a) + q.y * cos(a);
	float off = q.x * cos(a) - q.y * sin(a);
	float taper = w * (1.0 - 0.75 * smoothstep(from, to, along)) + w * 1.6 * exp(-pow((along - to * 0.62) * 14.0, 2.0));
	return band(off, taper) * step(from, along) * step(along, to);
}
void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(q);
	if (r > 1.0) discard;
	float a = atan(q.x, q.y) / 6.28318;
	float hour = abs(fract(a * 12.0 + 0.5) - 0.5) / 12.0 * 6.28318 * r;
	float minute = abs(fract(a * 60.0 + 0.5) - 0.5) / 60.0 * 6.28318 * r;
	float mark = band(hour, 0.020) * step(0.70, r) * step(r, 0.86);
	mark = max(mark, band(hour, 0.007) * step(0.60, r) * step(r, 0.69));
	mark = max(mark, band(minute, 0.005) * step(0.885, r) * step(r, 0.93));
	mark = max(mark, max(band(r - 0.88, 0.004), band(r - 0.935, 0.004)));
	mark = max(mark, max(band(r - 0.57, 0.003), band(r - 0.30, 0.003)));
	// A rose of petals in the middle, as in the square above.
	float petal = cos(a * 6.28318 * 6.0) * 0.12 + 0.42;
	mark = max(mark, band(r - petal, 0.004) * step(0.30, r));
	float n = texture(worn, q * 0.6).g;
	vec3 col = face * (0.55 + 0.75 * n) * (1.0 - 0.25 * smoothstep(0.5, 1.0, r));
	col = mix(col, ink, mark * 0.92);
	float h = max(hand(q, hands.x, -0.12, 0.52, 0.032), hand(q, hands.y, -0.16, 0.80, 0.020));
	h = max(h, 1.0 - smoothstep(0.050, 0.056, r));
	float rim = smoothstep(0.945, 0.955, r);
	col = mix(col, ink * 0.4, h);
	col = mix(col, vec3(0.42, 0.31, 0.17) * (0.6 + 0.8 * n), rim);
	ALBEDO = col;
	EMISSION = light * face * (1.0 - max(max(h, mark * 0.9), rim)) * (0.38 + 0.5 * awake) * (0.6 + 0.5 * n);
	ROUGHNESS = mix(0.75, 0.35, rim);
}
"""

# The clocks, and what they are geared to. A great one looks down from under the square; four more stand
# round the walls among the wheels.
func _clockwork(holder: Node3D, made: Dictionary, c: Array) -> void:
	var look: ShaderMaterial = parts._code("under dial", DIAL)
	for pair in [["face", Color(0.86, 0.80, 0.66).lerp(c[2], 0.25)], ["ink", Color(0.06, 0.045, 0.04)], ["light", (c[0] as Color).lerp(Color(1.0, 0.86, 0.6), 0.4)]]: look.set_shader_parameter(pair[0], pair[1])
	look.set_shader_parameter("worn", load("res://art/surface/painted_plaster_wall_a.jpg"))
	made.dials.append(look)
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * 2.0
	var rust: Material = _skin(Color(0.60, 0.48, 0.38), "rusty_metal_02", 0.35, 0.35)
	var brass: Material = _skin(Color(0.74, 0.58, 0.34), "metal_plate", 0.45, 0.55)
	var over: MeshInstance3D = parts._mesh(holder, Vector3(0, -2.1, 0), sheet, look)
	over.rotation.x = PI * 0.5
	over.scale = Vector3(9.4, 9.4, 1.0)
	var around: MeshInstance3D = parts._mesh(holder, Vector3(0, -2.1, 0), _wheel(9.3, 48, 0.8, 0.9), rust)
	around.rotation.x = PI * 0.5
	made.wheels.append([around, 1.0 / 6.0])
	for k in 4:
		# Between the columns, facing in.
		var angle := TAU * (k * 3 + 1) / 12.0
		var turn := Basis(Vector3.UP, angle + PI)
		var at := Vector3(sin(angle), 0, cos(angle)) * 34.6 + Vector3(0, -17.5 - 3.0 * (k % 2), 0)
		var dial: MeshInstance3D = parts._mesh(holder, at, sheet, look)
		dial.basis = turn * Basis.from_scale(Vector3(5.2, 5.2, 1.0))
		# The train of wheels behind it: teeth meet, so a small one goes round faster and the other way.
		var last_r := 5.6
		var last_at := Vector2.ZERO
		var rate := -1.0 / 3.0
		for j in 4:
			var r: float = [5.6, 3.1, 4.2, 2.2][j]
			if j > 0:
				var way: float = [0.0, 0.35, -0.9, 0.7][j] + (PI if k % 2 else 0.0)
				last_at += Vector2(cos(way), sin(way)) * (last_r + r + 0.15)
				rate *= -last_r / r
			last_r = r
			var wheel: MeshInstance3D = parts._mesh(holder, at + turn * Vector3(last_at.x, last_at.y, -0.7 - 0.25 * (j % 2)), _wheel(r, roundi(r * 5.0), 0.45, 0.5), [rust, brass, rust, brass][j])
			wheel.basis = turn
			made.wheels.append([wheel, rate, turn])

# A cog, standing: rim, spokes and teeth, round its own z.
func _wheel(r: float, teeth: int, thick: float, tooth: float) -> ArrayMesh:
	return parts._once(["cog", r, teeth], func():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p := func(a: float, d: float, z: float) -> Vector3: return Vector3(cos(a) * d, sin(a) * d, z)
		var quad := func(a: Vector3, b: Vector3, e: Vector3, d: Vector3, n: Vector3):
			for v in [a, b, e, a, e, d]:
				tool.set_normal(n)
				tool.add_vertex(v)
		var h := thick * 0.5
		for k in teeth:
			var a0 := TAU * k / teeth
			var step := TAU / teeth
			for half in 2:
				var a := a0 + step * 0.5 * half
				var b := a + step * 0.5
				var out := r + (tooth * 0.5 if half == 0 else -tooth * 0.5)
				var inner := r * 0.78
				for z in [-1.0, 1.0]: quad.call(p.call(a, inner, h * z), p.call(b, inner, h * z), p.call(b, out, h * z), p.call(a, out, h * z), Vector3(0, 0, z))
				var n: Vector3 = p.call((a + b) * 0.5, 1.0, 0.0)
				quad.call(p.call(a, out, -h), p.call(b, out, -h), p.call(b, out, h), p.call(a, out, h), n)
				quad.call(p.call(a, inner, -h), p.call(b, inner, -h), p.call(b, inner, h), p.call(a, inner, h), -n)
				var side := Vector3(-sin(a), cos(a), 0) * (1.0 if half else -1.0)
				quad.call(p.call(a, r - tooth * 0.5, -h), p.call(a, r + tooth * 0.5, -h), p.call(a, r + tooth * 0.5, h), p.call(a, r - tooth * 0.5, h), side)
		for k in 6:
			var a := TAU * k / 6.0
			var x := Vector3(cos(a), sin(a), 0)
			var y := Vector3(-sin(a), cos(a), 0)
			var w := r * 0.05
			for z in [-1.0, 1.0]: quad.call(-y * w + Vector3(0, 0, h * 0.7 * z), x * r * 0.8 - y * w + Vector3(0, 0, h * 0.7 * z), x * r * 0.8 + y * w + Vector3(0, 0, h * 0.7 * z), y * w + Vector3(0, 0, h * 0.7 * z), Vector3(0, 0, z))
			for s in [-1.0, 1.0]: quad.call(y * w * s + Vector3(0, 0, -h * 0.7), x * r * 0.8 + y * w * s + Vector3(0, 0, -h * 0.7), x * r * 0.8 + y * w * s + Vector3(0, 0, h * 0.7), y * w * s + Vector3(0, 0, h * 0.7), y * s)
		return tool.commit())

# ---------------------------------------------------------------- the clocks turn

func _place(made: Dictionary, t: float) -> void:
	# While the clocks stand still so does everything: it is put in its place once and left there.
	var turn := when(t)
	var stood: int = int(turn[0]) if turn[1] <= 0.0 else -1
	if stood < 0 or made.get("stood", -2) != stood:
		_blocks(made, t)
		made.stood = stood
	_hands(made, t)

func _blocks(made: Dictionary, t: float) -> void:
	for block in made.blocks:
		var at := pose(block.ring, block.column, block.which, t)
		(block.body as AnimatableBody3D).transform = Transform3D(Basis(Vector3.UP, at[0]), Vector3(0, at[1], 0))

func _hands(made: Dictionary, t: float) -> void:
	var w := when(t)
	var gone: float = w[0] + ease_(w[1] / 0.95)
	for wheel in made.wheels:
		var by: float = gone * TAU * wheel[1]
		if wheel.size() > 2: wheel[0].basis = wheel[2] * Basis(Vector3.BACK, by)
		else: wheel[0].basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, by)
	var twitch := 0.0
	var left: float = STILL - (t - w[0] * CYCLE)
	# The hands stand still, then tremble, then go.
	if left > 0.0 and left < 3.0: twitch = 0.004 * sin(t * 40.0) * (3.0 - left)
	for dial in made.dials:
		dial.set_shader_parameter("hands", Vector2(gone / 12.0, gone * 2.0 + 1.0 / 60.0 + twitch))
		dial.set_shader_parameter("awake", clampf(sin(PI * w[1]) * 1.6, 0.0, 1.0))

func update(player: CharacterBody3D) -> void:
	var t: float = weave.clock()
	var here := player.global_position
	for made in towns:
		var far := here.distance_to(made.at)
		var seen: bool = far < 170.0
		if made.holder.visible != seen: made.holder.visible = seen
		if far > NEAR: continue
		_place(made, t)
		var at: Vector3 = made.back * here
		if at.y > -3.0 or at.y < -33.0 or Vector2(at.x, at.z).length() > 34.0: continue
		var w := when(t)
		var left := ceili(STILL - (t - w[0] * CYCLE))
		if w[1] <= 0.0 and left <= 3 and left > 0 and told != int(w[0]) * 4 + left:
			told = int(w[0]) * 4 + left
			game._play_cue_3d("impact", made.at)
		if w[1] > 0.0 and last != int(w[0]):
			last = int(w[0])
			game._play_cue_3d("portal_open", made.at)
			game._narrate("THE CLOCKS ARE TURNING", 1.8, 1)
