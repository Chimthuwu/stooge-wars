extends Node3D
# What a biome GROWS. A new coat of paint is skin.gd; this is the rest of it: trunks that break up through
# the rooftops, drifts and ice, gallows and dead trees, wrecked monitors, mushrooms as tall as the houses.
# Every spot is chosen once and is the same for everyone. The meshes for a biome are made the first time it
# comes, one patch at a time, nearest first; the card makes them rise as the wave passes and sink when the
# next one does.

const Plan := preload("res://dream/plan.gd")
const Lotus := preload("res://dream/lotus.gd")
const Dress := preload("res://dream/dress.gd")
const CELL := 150.0

const CODE := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform vec3 origin;
uniform float reach = 5000.0;
uniform int kind = 0;
uniform int was = 0;
uniform int own = 1;
uniform sampler2D skin : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D frond : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bough : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float grain = 0.35;
uniform float gloss = 0.15;
uniform float lift = 1.9;
uniform float sway = 0.0;
varying vec3 at;
varying vec3 n;
varying float up;
varying vec4 tint;
void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float passed = smoothstep(0.0, 26.0, reach - distance(foot, origin));
	float now = own == kind ? 1.0 : 0.0;
	float before = own == was ? 1.0 : 0.0;
	float g = mix(before, now, passed);
	// Up past its height, and back.
	up = g * (1.0 + 0.22 * sin(g * 3.14159) * step(before, now));
	if (up < 0.004) { VERTEX = vec3(0.0); up = 0.0; }
	float high = length(MODEL_MATRIX[1].xyz) * VERTEX.y;
	VERTEX *= vec3(mix(0.35, 1.0, up), 1.0, mix(0.35, 1.0, up)) * up;
	VERTEX.x += sin(TIME * 0.9 + foot.x * 0.3 + high * 0.12) * high * high * 0.0022 * sway / max(length(MODEL_MATRIX[0].xyz), 0.1);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = COLOR;
}
void fragment() {
	if (up < 0.01) discard;
	vec3 col;
	float lit = UV2.y;
	if (UV2.x > 0.5) {
		vec4 t = UV2.x > 2.5 ? texture(bough, UV) : (UV2.x > 1.5 ? texture(frond, UV) : texture(leaf, UV));
		// Far off the picture blurs, and would thin the tree out.
		if (t.a < mix(0.42, 0.2, smoothstep(15.0, 90.0, length(VERTEX)))) discard;
		col = tint.rgb * (0.35 + t.rgb) * 0.95;
		ROUGHNESS = 0.8;
		if (own == 5 && UV2.x > 2.5) col = mix(col, vec3(0.80, 0.86, 0.95), 0.92 * smoothstep(0.42, 0.60, texture(skin, at.xz * 0.45).g * 0.7 + t.g * 0.35 + 0.12 * n.y));
	} else {
		vec3 k = pow(abs(n), vec3(5.0)); k /= k.x + k.y + k.z;
		vec3 q = at * grain;
		vec3 t = texture(skin, q.zy).rgb * k.x + texture(skin, q.xz).rgb * k.y + texture(skin, q.xy).rgb * k.z;
		vec3 b = (texture(skin_n, q.zy).rgb * k.x + texture(skin_n, q.xz).rgb * k.y + texture(skin_n, q.xy).rgb * k.z) * 2.0 - 1.0;
		col = tint.rgb * mix(vec3(dot(t, vec3(0.333))), t, own == 5 ? 0.1 : 0.6) * lift;
		vec3 bent = normalize(n + vec3(b.x, 0.0, b.y) * 0.45);
		NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
		ROUGHNESS = clamp(1.0 - gloss - (0.6 - t.g) * 0.2, 0.05, 1.0);
	}
	ALBEDO = col;
	EMISSION = tint.rgb * lit * (0.85 + 0.15 * sin(TIME * 3.0 + at.x));
	SPECULAR = 0.2 + gloss * 0.6;
}
"""
# [surface, how fine, wet, lift, sways]
const SKINS := {
	1: ["weathered_planks", 0.35, 0.18, 2.0, 1.0], 2: ["metal_plate", 0.5, 0.55, 2.0, 0.0], 3: ["concrete_slab_wall", 0.3, 0.2, 1.9, 0.0],
	4: ["concrete_moss", 0.35, 0.75, 1.9, 1.0], 5: ["coast_sand_01", 0.16, 0.4, 1.45, 0.0], 6: ["brown_mud_02", 0.22, 0.5, 2.3, 1.0],
	7: ["box_profile_metal_sheet", 0.3, 0.45, 1.8, 0.0], 8: ["burned_ground_01", 0.3, 0.42, 2.2, 0.4],
}
# How far off each sort of thing is still drawn.
const SEEN := {"giant": 620.0, "arch": 330.0, "verge": 210.0, "deck": 170.0, "under": 230.0, "ground": 150.0}

var world
var skin
var sites := {}                  # cell -> {sort: [Transform3D]}
var looks := {}                  # biome -> material
var meshes := {}                 # [biome, sort, which] -> mesh
var made := {}                   # biome -> {cell: Node3D}
var queue: Array = []
var rng := RandomNumberGenerator.new()
var tool: SurfaceTool

func setup(owner_world) -> void:
	world = owner_world
	skin = world.skin
	rng.seed = 7717
	for city in world.plan.islands:
		if city.piece == "#lotus" and not city.flip: _city(city)
		elif city.piece != "#lotus" and not city.flip and city.piece != "#planet":
			for spot in city.spots: _site("verge", spot, rng.randf() * TAU, rng.randf_range(0.8, 1.2))
	for block in world.plan.blocks:
		if block.flip: continue
		var i := 0
		for spot in block.spots:
			_site("verge" if i % 2 else "ground", spot + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), rng.randf() * TAU, rng.randf_range(0.8, 1.25))
			i += 1
		for s in [Vector3(-1, 0, -1), Vector3(1, 0, 1)]: _site("giant", block.at + Basis(Vector3.UP, block.turn) * (s * (float(block.half) - 3.0)), rng.randf() * TAU, rng.randf_range(0.6, 0.9))
	for route in world.plan.routes:
		for step in route.steps:
			if not step.kind in ["hop", "rest", "biome", "ledge"] or float(step.half) < 1.5: continue
			var half := float(step.half)
			var d := Vector3(step.dir.x, 0, step.dir.z).normalized() if step.has("dir") else Vector3.BACK
			var side := d.cross(Vector3.UP)
			# A step that has a biome of its own has what grows in it, whatever the world is wearing.
			if int(step.get("fate", 0)) > 0:
				_keep(int(step.fate), "deck", step.at + side * (half - 0.35) * (1.0 if hash(step.at.round()) % 2 else -1.0) - d * half * 0.4, rng.randf() * TAU, clampf(half / 3.0, 0.55, 1.2))
				_keep(int(step.fate), "under", step.at - Vector3(0, 0.7, 0) + side * rng.randf_range(-0.6, 0.6) * half, rng.randf() * TAU, clampf(half / 3.0, 0.5, 1.3))
				continue
			# On the edge, off the line you jump along.
			_site("deck", step.at + side * (half - 0.35) * (1.0 if hash(step.at.round()) % 2 else -1.0) - d * half * 0.4, rng.randf() * TAU, clampf(half / 3.2, 0.5, 1.1))
			_site("under", step.at - Vector3(0, 0.7, 0) + side * rng.randf_range(-0.6, 0.6) * half, rng.randf() * TAU, clampf(half / 3.0, 0.5, 1.3))
	for entry in world.plan.stones:
		for k in 3:
			var a := k * 2.1 + 0.6
			_site("deck", entry.at + Vector3(cos(a), 0, sin(a)) * 3.7, a, 1.0)
			_site("under", entry.at + Vector3(cos(a), 0, sin(a)) * 2.0 - Vector3(0, 1.6, 0), a, 1.4)
	_plant_kept()

var kept := {}                   # [cell, biome, sort] -> [Transform3D], for good
func _keep(kind: int, sort: String, at: Vector3, turn: float, size: float) -> void:
	kept.get_or_add([Vector3i((at / (CELL * 2.0)).floor()), kind, sort], []).append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * size), at))

func _plant_kept() -> void:
	var own := {}
	for key in kept:
		var kind: int = key[1]
		if not own.has(kind):
			own[kind] = _look(kind).duplicate()
			for pair in [["kind", kind], ["was", kind], ["reach", 5000.0]]: own[kind].set_shader_parameter(pair[0], pair[1])
		var mesh := _mesh(kind, key[2], (key[0].x + key[0].y + key[0].z) & 1)
		if mesh == null: continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = kept[key].size()
		for i in many.instance_count: many.set_instance_transform(i, kept[key][i])
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.material_override = own[kind]
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.visibility_range_end = float(SEEN[key[2]]) + CELL
		add_child(shown)

func _city(city: Dictionary) -> void:
	var b := Basis(Vector3.UP, city.turn)
	var fold := int(city.fold)
	for k in fold:
		var angle := (k + 0.5) * TAU / fold
		var out := Vector3(sin(angle), 0, cos(angle))
		var side := out.cross(Vector3.UP)
		var n := 0
		var r := 40.0
		while r < Lotus.REACH - 8.0:
			for s in [-1.0, 1.0]:
				_site("verge", city.at + b * (out * r + side * s * 8.6), city.turn + angle + (PI * 0.5 if s > 0 else -PI * 0.5), rng.randf_range(0.8, 1.25))
				if n % 2 == 0:
					# Nothing grows on paving that may go from under it.
					var on: Vector3 = out * (r + 3.0) + side * s * rng.randf_range(1.0, 4.0)
					if not city.loose.has(world.weave_cell(Vector2(on.x, on.z))) and on.length() < Lotus.PETAL: _site("ground", city.at + b * on, rng.randf() * TAU, rng.randf_range(0.8, 1.6))
				# Through the roofs of the houses along the street.
				if n % 4 == 1: _site("giant", city.at + b * (out * r + side * s * rng.randf_range(15.0, 19.0)), rng.randf() * TAU, rng.randf_range(0.75, 1.15))
			if n % 4 == 2: _site("arch", city.at + b * (out * r) + Vector3(0, 9.5, 0), city.turn + angle, 1.0)
			n += 1
			r += 8.5
	for k in fold * 3:
		var angle := (k + 0.5) * TAU / (fold * 3)
		if k % 3 == 1: continue      # the mouth of an avenue
		_site("verge", city.at + b * Vector3(sin(angle) * 32.6, 0, cos(angle) * 32.6), city.turn + angle + PI, 0.9)
	for k in fold * 2:
		var angle := (k + 0.5) * TAU / (fold * 2)
		_site("under", city.at + b * Vector3(sin(angle) * 30.0, -1.6, cos(angle) * 30.0), angle, 1.6)
		_site("deck", city.at + b * Vector3(sin(angle) * 26.0, -27.0, cos(angle) * 26.0), angle, 1.5)

func _site(sort: String, at: Vector3, turn: float, size: float) -> void:
	var cell := Vector3i((at / CELL).floor())
	if not sites.has(cell): sites[cell] = {}
	if not sites[cell].has(sort): sites[cell][sort] = []
	sites[cell][sort].append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * size), at))

# ---------------------------------------------------------------- when one comes

func change(next: int, from: Vector3) -> void:
	queue.clear()
	if SKINS.has(next):
		var done: Dictionary = made.get_or_add(next, {})
		var cells: Array = sites.keys().filter(func(c): return not done.has(c))
		cells.sort_custom(func(a, b): return _middle(a).distance_squared_to(from) < _middle(b).distance_squared_to(from))
		for cell in cells: queue.append([next, cell])
		# What is round you is there at once.
		for i in mini(3, queue.size()): _patch(queue.pop_front())
	_tell()
	for kind in made:
		for cell in made[kind]: made[kind][cell].visible = kind == next or kind == skin.was

func _middle(cell: Vector3i) -> Vector3: return (Vector3(cell) + Vector3.ONE * 0.5) * CELL

func _tell() -> void:
	for kind in looks:
		for pair in [["origin", skin.origin], ["kind", skin.kind], ["was", skin.was], ["reach", skin.reach if skin.reach > 0.0 else 5000.0]]: looks[kind].set_shader_parameter(pair[0], pair[1])

func update() -> void:
	if skin.reach > 0.0 or not queue.is_empty(): _tell()
	if not queue.is_empty(): _patch(queue.pop_front())
	elif skin.reach <= 0.0:
		for kind in made:
			if kind != skin.kind:
				for cell in made[kind]: made[kind][cell].visible = false

func _look(kind: int) -> ShaderMaterial:
	if not looks.has(kind):
		var look := ShaderMaterial.new()
		look.shader = world._shared(["bloom code"], func():
			var code := Shader.new()
			code.code = CODE
			return code)
		var s: Array = SKINS[kind]
		for pair in [["own", kind], ["skin", load("res://art/surface/%s_a.jpg" % s[0])], ["skin_n", load("res://art/surface/%s_n.jpg" % s[0])], ["leaf", load("res://art/tex/leaf_spray.png")], ["frond", load("res://art/tex/frond.png")], ["bough", load("res://art/tex/bough.png")], ["grain", s[1]], ["gloss", s[2]], ["lift", s[3]], ["sway", s[4]]]: look.set_shader_parameter(pair[0], pair[1])
		looks[kind] = look
		_tell()
	return looks[kind]

func _patch(job: Array) -> void:
	var kind: int = job[0]
	var cell: Vector3i = job[1]
	if made[kind].has(cell): return
	var node := Node3D.new()
	add_child(node)
	made[kind][cell] = node
	for sort in sites[cell]:
		var all: Array = sites[cell][sort]
		for which in 2:
			var mine: Array = range(all.size()).filter(func(i): return (hash([cell, i, kind]) & 1) == which).map(func(i): return all[i])
			var mesh := _mesh(kind, sort, which)
			if mine.is_empty() or mesh == null: continue
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = mesh
			many.instance_count = mine.size()
			for i in mine.size(): many.set_instance_transform(i, mine[i])
			var shown := MultiMeshInstance3D.new()
			shown.multimesh = many
			shown.material_override = _look(kind)
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shown.visibility_range_end = float(SEEN[sort]) + CELL * 0.6
			node.add_child(shown)

# ---------------------------------------------------------------- how things are made

func _v(p: Vector3, nrm: Vector3, uv := Vector2.ZERO, card := 0.0, lit := 0.0) -> void:
	tool.set_normal(nrm)
	tool.set_uv(uv)
	tool.set_uv2(Vector2(card, lit))
	tool.add_vertex(p)

# A tapering length of something: bark, bone, pipe.
func _limb(a: Vector3, b: Vector3, r0: float, r1: float, colour: Color, sides := 7, lit := 0.0) -> void:
	var way := (b - a).normalized()
	var x := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.BACK).normalized()
	var z := x.cross(way)
	tool.set_color(colour)
	for k in sides:
		var d0 := x * cos(TAU * k / sides) + z * sin(TAU * k / sides)
		var d1 := x * cos(TAU * (k + 1) / sides) + z * sin(TAU * (k + 1) / sides)
		for v in [[a + d0 * r0, d0], [b + d1 * r1, d1], [a + d1 * r0, d1], [a + d0 * r0, d0], [b + d0 * r1, d0], [b + d1 * r1, d1]]: _v(v[0], v[1], Vector2.ZERO, 0.0, lit)

func _path(points: Array, r0: float, r1: float, colour: Color, sides := 7, lit := 0.0) -> void:
	for i in points.size() - 1:
		_limb(points[i], points[i + 1], lerpf(r0, r1, float(i) / (points.size() - 1)), lerpf(r0, r1, float(i + 1) / (points.size() - 1)), colour, sides, lit)

# A lump, knocked out of round.
func _lump(at: Vector3, size: Vector3, colour: Color, rough := 0.15, lit := 0.0, rows := 7, cols := 10) -> void:
	tool.set_color(colour)
	var spot := func(i: int, j: int) -> Vector3:
		var a := PI * i / rows
		var b := TAU * (j % cols) / cols
		var d := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
		return d * (1.0 + rough * sin(d.x * 5.1 + at.x) * cos(d.z * 4.3 + at.z) + rough * 0.6 * sin(d.y * 7.0 + d.x * 3.0))
	for i in rows:
		for j in cols:
			for c in [[i, j], [i + 1, j + 1], [i + 1, j], [i, j], [i, j + 1], [i + 1, j + 1]]:
				var d: Vector3 = spot.call(c[0], c[1])
				_v(at + d * size * 0.5, (d / size).normalized(), Vector2.ZERO, 0.0, lit)

func _box(at: Vector3, size: Vector3, colour: Color, turn := Basis(), lit := 0.0) -> void:
	tool.set_color(colour)
	for axis in 3:
		for s in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var w := nn.cross(u)
			for c in [[-1, -1], [1, 1], [1, -1], [-1, -1], [-1, 1], [1, 1]]:
				_v(at + turn * ((nn + u * c[0] + w * c[1]) * size * 0.5), turn * nn, Vector2.ZERO, 0.0, lit)

# A sheet of leaves from its stalk outwards.
func _card(at: Vector3, way: Vector3, face: Vector3, long: float, wide: float, colour: Color) -> void:
	tool.set_color(colour)
	var side := way.cross(face).normalized() * wide * 0.5
	var nn := side.cross(way).normalized()
	if nn.y < 0.0: nn = -nn
	var c := [at - side, at + side, at + side + way * long, at - side + way * long]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]: _v(c[i], (nn + Vector3.UP * 0.6).normalized(), uv[i], 1.0)

func _spike(at: Vector3, tip: Vector3, r: float, colour: Color, sides := 6, lit := 0.0) -> void: _limb(at, tip, r, 0.01, colour, sides, lit)

# Something flat lying about: a drift, a puddle, blood.
func _spill(r: float, high: float, colour: Color, lobes: float, lit := 0.0) -> void:
	tool.set_color(colour)
	var edge := func(k: int) -> Vector3:
		var a := TAU * (k % 20) / 20.0
		var q := r * (0.72 + 0.28 * sin(a * lobes + 1.0) + 0.12 * sin(a * 5.0))
		return Vector3(cos(a) * q, 0.03, sin(a) * q)
	for k in 20:
		var a: Vector3 = edge.call(k)
		var b: Vector3 = edge.call(k + 1)
		var top := Vector3(0, high + 0.03, 0)
		var ma := a * 0.55 + top * Vector3(0, 0.78, 0)
		var mb := b * 0.55 + top * Vector3(0, 0.78, 0)
		for v in [[top, Vector3.UP], [mb, (Vector3.UP + b * 0.1).normalized()], [ma, (Vector3.UP + a * 0.1).normalized()], [ma, (Vector3.UP + a * 0.1).normalized()], [mb, (Vector3.UP + b * 0.1).normalized()], [b, (Vector3.UP + b * 0.2).normalized()], [ma, (Vector3.UP + a * 0.1).normalized()], [b, (Vector3.UP + b * 0.2).normalized()], [a, (Vector3.UP + a * 0.2).normalized()]]: _v(v[0], v[1], Vector2.ZERO, 0.0, lit)

# A bare tree, limb out of limb. Returns the ends.
func _branch(at: Vector3, way: Vector3, long: float, r: float, deep: int, colour: Color, bend: float, ends: Array) -> void:
	var p := at
	var d := way
	for i in 3:
		var next := p + d * long / 3.0
		_limb(p, next, r * (1.0 - i * 0.14), r * (0.86 - i * 0.14), colour, 7 if deep > 1 else 4)
		p = next
		d = (d + Vector3(rng.randf_range(-bend, bend), rng.randf_range(-bend * 0.4, bend * 0.5), rng.randf_range(-bend, bend))).normalized()
	if deep <= 0:
		ends.append([p, d])
		return
	var many := 3 if deep > 1 else 2
	for k in many:
		var a := TAU * k / many + rng.randf()
		var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized().rotated(d, a)
		_branch(p, (d * 0.75 + side * rng.randf_range(0.6, 0.95)).normalized(), long * rng.randf_range(0.6, 0.78), r * 0.56, deep - 1, colour, bend, ends)

# A body in a sack, hung by its feet from `at`.
func _hung(at: Vector3, drop: float) -> void:
	_limb(at, at - Vector3(0, drop, 0), 0.03, 0.03, Color(0.2, 0.17, 0.14), 4)
	var top := at - Vector3(0, drop, 0)
	_lump(top - Vector3(0, 0.55, 0), Vector3(0.42, 1.2, 0.4), Color(0.44, 0.34, 0.26), 0.12)
	_lump(top - Vector3(0, 1.35, 0), Vector3(0.66, 1.0, 0.5), Color(0.40, 0.29, 0.22), 0.14)
	_lump(top - Vector3(0, 1.95, 0), Vector3(0.36, 0.46, 0.38), Color(0.32, 0.12, 0.10), 0.12)
	for k in 3: _limb(top - Vector3(0, 0.35 + k * 0.55, 0), top - Vector3(0, 0.42 + k * 0.55, 0), 0.30 + 0.05 * k, 0.30 + 0.05 * k, Color(0.16, 0.12, 0.09), 9)

func _candle(at: Vector3, tall: float) -> void:
	_limb(at, at + Vector3(0, tall, 0), 0.07, 0.06, Color(0.85, 0.77, 0.6), 7)
	_lump(at + Vector3(0, tall + 0.09, 0), Vector3(0.07, 0.2, 0.07), Color(1.0, 0.55, 0.15), 0.0, 1.6, 4, 5)

func _skull(at: Vector3, s: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var bone := Color(0.78, 0.72, 0.58)
	_lump(at + Vector3(0, 0.2, 0) * s, Vector3(0.36, 0.36, 0.44) * s, bone, 0.05)
	_box(at + b * Vector3(0, 0.05, 0.13) * s, Vector3(0.2, 0.12, 0.18) * s, bone * 0.9, b)
	for x in [-0.075, 0.075]: _lump(at + b * Vector3(x, 0.21, 0.19) * s, Vector3(0.1, 0.1, 0.08) * s, Color(0.03, 0.02, 0.02), 0.0, 0.0, 4, 6)

func _mushroom(at: Vector3, tall: float, wide: float, cap: Color, lean: Vector3) -> void:
	var top := at + Vector3(0, tall, 0) + lean
	var stalk := Color(0.72, 0.62, 0.52)
	_path([at, at.lerp(top, 0.35) - lean * 0.25, at.lerp(top, 0.7) - lean * 0.15, top], wide * 0.15, wide * 0.10, stalk, 9)
	_limb(at.lerp(top, 0.68), at.lerp(top, 0.62) - Vector3(0, wide * 0.05, 0), wide * 0.11, wide * 0.24, stalk * 0.85, 12)
	var rings := [[0.0, 0.34], [0.34, 0.30], [0.7, 0.17], [0.94, 0.02], [1.0, -0.10]]
	tool.set_color(cap)
	for i in rings.size() - 1:
		tool.set_color(cap.lerp(cap.darkened(0.45), float(i) / 3.0))
		for k in 16:
			var p := func(q: Array, j: int) -> Vector3:
				var a := TAU * j / 16.0
				return top + Vector3(cos(a) * q[0], q[1], sin(a) * q[0]) * wide * 0.5 * Vector3(1, 1.4, 1)
			for c in [[i, k], [i + 1, k + 1], [i + 1, k], [i, k], [i, k + 1], [i + 1, k + 1]]:
				var v: Vector3 = p.call(rings[c[0]], c[1])
				_v(v, (v - top + Vector3(0, wide * 0.25, 0)).normalized())
	# Gills, lit from somewhere inside.
	for k in 22:
		var a := TAU * k / 22.0
		var d := Vector3(cos(a), 0, sin(a))
		tool.set_color(cap.lightened(0.35))
		var q := [top + d * wide * 0.05 - Vector3(0, wide * 0.02, 0), top + d * wide * 0.49 - Vector3(0, wide * 0.075, 0), top + d * wide * 0.45 + Vector3(0, wide * 0.02, 0), top + d * wide * 0.05 + Vector3(0, wide * 0.12, 0)]
		for i in [0, 1, 2, 0, 2, 3]: _v(q[i], d.cross(Vector3.UP), Vector2.ZERO, 0.0, 0.28)

func _eye(at: Vector3, r: float, look: Vector3) -> void:
	_lump(at, Vector3.ONE * r * 2.0, Color(0.88, 0.82, 0.74), 0.0, 0.05, 8, 14)
	_lump(at + look * r * 0.52, Vector3.ONE * r * 1.16, Color(0.34, 0.52, 0.12), 0.0, 0.1, 6, 12)
	_lump(at + look * r * 0.80, Vector3.ONE * r * 0.68, Color(0.01, 0.01, 0.02), 0.0, 0.0, 6, 10)

func _monitor(at: Vector3, w: float, turn: Basis, glow: Color) -> void:
	var h := w * 0.78
	_box(at, Vector3(w, h, w * 0.32), Color(0.34, 0.33, 0.30), turn)
	_box(at - turn.z * w * 0.36, Vector3(w * 0.66, h * 0.66, w * 0.46), Color(0.24, 0.235, 0.22), turn)
	_box(at + turn.z * w * 0.163, Vector3(w * 0.82, h * 0.76, 0.02), Color(0.03, 0.03, 0.035), turn)
	# Whatever it was playing, still going.
	for k in 5: _box(at + turn * Vector3(((k * 37) % 7 - 3) * w * 0.05, (k - 2) * h * 0.13, w * 0.176), Vector3(w * (0.25 + 0.1 * (k % 3)), h * 0.05, 0.012), glow, turn, 1.3)

func _cabinet(at: Vector3, turn: Basis, glow: Color, body: Color) -> void:
	_box(at + turn * Vector3(0, 0.5, 0), Vector3(0.82, 1.0, 0.85), body, turn)
	_box(at + turn * Vector3(0, 1.45, -0.14), Vector3(0.82, 0.95, 0.56), body, turn)
	_box(at + turn * Vector3(0, 2.05, 0.02), Vector3(0.82, 0.3, 0.8), body, turn)
	_box(at + turn * Vector3(0, 2.05, 0.43), Vector3(0.74, 0.24, 0.02), glow, turn, 1.2)
	_box(at + turn * Vector3(0, 1.45, 0.15), Vector3(0.66, 0.62, 0.02), Color(0.02, 0.03, 0.05), turn * Basis(Vector3.RIGHT, -0.22))
	for k in 4: _box(at + turn * Vector3((k % 2 - 0.5) * 0.26, 1.28 + k * 0.11, 0.19 - k * 0.022), Vector3(0.18, 0.05, 0.01), glow if k % 2 else Color(1.0, 0.85, 0.3), turn, 1.4)
	_box(at + turn * Vector3(0, 1.04, 0.36), Vector3(0.82, 0.08, 0.42), Color(0.10, 0.10, 0.11), turn * Basis(Vector3.RIGHT, 0.2))
	_limb(at + turn * Vector3(-0.2, 1.08, 0.36), at + turn * Vector3(-0.2, 1.24, 0.36), 0.014, 0.014, Color(0.6, 0.6, 0.6), 5)
	_lump(at + turn * Vector3(-0.2, 1.27, 0.36), Vector3.ONE * 0.07, Color(0.6, 0.05, 0.04), 0.0, 0.0, 5, 7)

# ---------------------------------------------------------------- the things themselves

func _mesh(kind: int, sort: String, which: int) -> ArrayMesh:
	var key := [kind, sort, which]
	if not meshes.has(key):
		tool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		rng.seed = hash(key)
		match kind:
			1: _jungle(sort, which)
			2: _rave(sort, which)
			3: _glitch(sort, which)
			4: _flood(sort, which)
			5: _snow(sort, which)
			6: _trip(sort, which)
			7: _arcade(sort, which)
			8: _horror(sort, which)
		# Its own ball of earth and roots, for when the paving goes from round it (dream/weave.gd).
		if sort == "verge":
			_lump(Vector3(0, -0.72, 0), Vector3(1.9, 1.25, 1.9), Color(0.17, 0.125, 0.09), 0.2, 0.0, 6, 11)
			for k in 7:
				var a := TAU * k / 7.0
				_path([Vector3(cos(a) * 0.5, -0.8, sin(a) * 0.5), Vector3(cos(a) * 0.8, -1.5, sin(a) * 0.8), Vector3(cos(a + 0.4) * 0.7, -2.0 - 0.25 * (k % 3), sin(a + 0.4) * 0.7)], 0.07, 0.015, Color(0.20, 0.15, 0.11), 5)
		tool.index()
		meshes[key] = tool.commit()
	return meshes[key] if meshes[key].get_surface_count() > 0 else null

func _fern(at: Vector3, many: int, long: float, green: Color) -> void:
	for k in many: Dress.frond(tool, at, k * 2.4 + rng.randf_range(-0.2, 0.2), long * rng.randf_range(0.85, 1.12), rng.randf_range(0.75, 1.25), green * rng.randf_range(1.7, 2.6), Vector2(2, 0))

func _liana(at: Vector3, long: float, green: Color) -> void:
	var p := at
	for i in 5:
		var next := p + Vector3(rng.randf_range(-0.25, 0.25), -long / 5.0, rng.randf_range(-0.25, 0.25))
		_limb(p, next, 0.05, 0.045, Color(0.24, 0.19, 0.12), 4)
		if i % 2 == 0: _card(next, Vector3(rng.randf_range(-1, 1), -0.7, rng.randf_range(-1, 1)).normalized(), Vector3.UP, 0.9, 0.8, green * rng.randf_range(0.7, 1.2))
		p = next

func _jungle(sort: String, which: int) -> void:
	var green := Color(0.105, 0.17, 0.055)
	var bark := Color(0.36, 0.28, 0.19)
	match sort:
		"giant":
			# A forest giant: fins at the foot, a clean trunk, the crown over the rooftops.
			var tall := 34.0 if which == 0 else 27.0
			for k in 6:
				var a := TAU * k / 6.0 + 0.3
				var d := Vector3(cos(a), 0, sin(a))
				_path([d * 4.6, d * 2.7 + Vector3(0, 1.6, 0), d * 1.5 + Vector3(0, 5.0, 0), d * 0.7 + Vector3(0, 9.5, 0)], 0.35, 0.55, bark, 6)
			_path([Vector3.ZERO, Vector3(0.4, tall * 0.3, 0.2), Vector3(-0.3, tall * 0.55, 0.5), Vector3(0.2, tall * 0.74, 0)], 1.9, 0.95, bark, 11)
			var ends: Array = []
			for k in 6:
				var a := TAU * k / 6.0
				_branch(Vector3(0.1, tall * (0.62 + 0.02 * k), 0), Vector3(cos(a), 0.55, sin(a)).normalized(), 7.5, 0.55, 1, bark, 0.25, ends)
			for e in ends:
				for k in 9: _card(e[0] + Vector3(rng.randf_range(-2, 2), rng.randf_range(-0.8, 1.2), rng.randf_range(-2, 2)), Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 0.7), rng.randf_range(-1, 1)).normalized(), Vector3.UP, 4.2, 3.8, green * rng.randf_range(0.6, 1.3))
				_liana(e[0], rng.randf_range(5.0, 12.0), green)
		"arch":
			# Lianas slung across the street, with a curtain on them.
			for j in 3:
				var points: Array = []
				for i in 11: points.append(Vector3(-9.0 + 1.8 * i, -sin(PI * i / 10.0) * (1.2 + j * 0.7) + j * 0.5 + rng.randf_range(-0.2, 0.2), (j - 1) * 0.7))
				_path(points, 0.17, 0.14, bark, 6)
				for i in range(1, 10): if (i + j) % 2: _liana(points[i], rng.randf_range(1.5, 4.4), green)
		"verge":
			if which == 0: _fern(Vector3.ZERO, 13, 2.6, green)
			else:
				# A tree fern.
				_path([Vector3.ZERO, Vector3(0.2, 1.7, 0), Vector3(0.1, 3.6, 0.2)], 0.26, 0.17, bark * 0.8, 8)
				_fern(Vector3(0.1, 3.5, 0.2), 14, 2.9, green * 1.1)
		"deck": _fern(Vector3.ZERO, 8 if which else 10, 1.0 + 0.3 * which, green)
		"under":
			for k in 6: _liana(Vector3(rng.randf_range(-1.4, 1.4), 0.3, rng.randf_range(-1.4, 1.4)), rng.randf_range(3.0, 9.0), green)
		"ground":
			_fern(Vector3.ZERO, 6, 0.8, green * 0.9)
			if which: _path([Vector3(-1.6, 0.0, 0), Vector3(-0.6, 0.28, 0.3), Vector3(0.6, 0.2, -0.2), Vector3(1.7, -0.05, 0.3)], 0.16, 0.1, bark, 6)

func _rave(sort: String, which: int) -> void:
	var iron := Color(0.30, 0.30, 0.33)
	var hues := [Color(1.0, 0.08, 0.6), Color(0.1, 0.8, 1.0), Color(0.5, 0.15, 1.0)]
	match sort:
		"giant":
			# A lighting tower: four legs, cross braces, heads on top and their beams.
			var tall := 30.0
			for x in [-0.9, 0.9]:
				for z in [-0.9, 0.9]: _limb(Vector3(x, 0, z), Vector3(x, tall, z), 0.09, 0.09, iron, 6)
			for i in 15:
				var y := i * 2.0
				for s in [[Vector3(-0.9, 0, -0.9), Vector3(0.9, 2, -0.9)], [Vector3(0.9, 0, -0.9), Vector3(0.9, 2, 0.9)], [Vector3(0.9, 0, 0.9), Vector3(-0.9, 2, 0.9)], [Vector3(-0.9, 0, 0.9), Vector3(-0.9, 2, -0.9)]]:
					_limb(s[0] + Vector3(0, y, 0), s[1] + Vector3(0, y, 0), 0.045, 0.045, iron, 4)
				if i % 3 == 1: _box(Vector3(0, y, 0), Vector3(2.1, 0.12, 2.1), hues[i % 2 + which % 2], Basis(), 1.2)
			for k in 5:
				var a := TAU * k / 5.0 + which
				var d := Vector3(cos(a), 0.75, sin(a)).normalized()
				_limb(Vector3(0, tall, 0) + d * 0.8, Vector3(0, tall, 0) + d * 1.9, 0.42, 0.52, Color(0.07, 0.07, 0.08), 9)
				_limb(Vector3(0, tall, 0) + d * 1.9, Vector3(0, tall, 0) + d * 34.0, 0.10, 0.12, hues[k % 3], 4, 1.5)
		"arch":
			for z in [-0.4, 0.4]: _limb(Vector3(-8.6, 0.0, z), Vector3(8.6, 0.0, z), 0.07, 0.07, iron, 5)
			for i in 16: _limb(Vector3(-8.4 + i * 1.1, 0, -0.4 if i % 2 else 0.4), Vector3(-7.3 + i * 1.1, 0, 0.4 if i % 2 else -0.4), 0.04, 0.04, iron, 4)
			for s in [-8.6, 8.6]: _limb(Vector3(s, 0.3, 0), Vector3(s, -9.5, 0), 0.13, 0.13, iron, 6)
			for i in 6:
				var x := -7.0 + i * 2.8
				_limb(Vector3(x, -0.1, 0), Vector3(x, -0.8, 0.2), 0.24, 0.3, Color(0.06, 0.06, 0.07), 9)
				_limb(Vector3(x, -0.8, 0.2), Vector3(x, -0.84, 0.21), 0.27, 0.27, hues[(i + which) % 3], 9, 2.0)
			if which:
				_lump(Vector3(0, -1.6, 0), Vector3.ONE * 1.8, Color(0.8, 0.8, 0.9), 0.0, 0.25, 10, 16)
		"verge":
			if which == 0:
				# A stack: cones, grilles, castors.
				for k in 3:
					var y := 0.85 + k * 1.55
					_box(Vector3(0, y, 0), Vector3(1.9, 1.5, 1.3), Color(0.055, 0.055, 0.065))
					for x in ([-0.45, 0.45] if k == 2 else [0.0]):
						var r := 0.58 if k < 2 else 0.36
						_limb(Vector3(x, y, 0.64), Vector3(x, y, 0.70), r + 0.07, r + 0.05, Color(0.32, 0.32, 0.34), 18)
						_limb(Vector3(x, y, 0.69), Vector3(x, y, 0.60), r, r * 0.35, Color(0.10, 0.10, 0.11), 18)
						_lump(Vector3(x, y, 0.62), Vector3(0.36, 0.36, 0.2) * r * 1.6, Color(0.16, 0.16, 0.17), 0.0)
					_box(Vector3(0, y - 0.73, 0.66), Vector3(1.7, 0.035, 0.02), hues[k], Basis(), 1.6)
			else:
				for k in 5: _limb(Vector3((k - 2) * 0.42, 0, 0), Vector3((k - 2) * 0.42, 3.2 + sin(k * 1.9), 0), 0.055, 0.055, hues[k % 3], 7, 1.5)
				_box(Vector3(0, 0.12, 0), Vector3(2.4, 0.24, 0.5), Color(0.08, 0.08, 0.09))
		"deck": _limb(Vector3(-0.8, 0.09, 0), Vector3(0.8, 0.09, 0), 0.06, 0.06, hues[which], 7, 1.7)
		"under":
			for k in 4: _limb(Vector3(sin(k * 1.6) * 1.1, 0.0, cos(k * 1.6) * 1.1), Vector3(sin(k * 1.6) * 1.1, -2.0 - k * 1.1, cos(k * 1.6) * 1.1), 0.05, 0.05, hues[(k + which) % 3], 6, 1.6)
		"ground": _path([Vector3(-1.8, 0.05, -0.4), Vector3(-0.6, 0.05, 0.4), Vector3(0.5, 0.05, -0.3), Vector3(1.8, 0.05, 0.3)], 0.05, 0.05, Color(0.04, 0.04, 0.05), 5)

func _glitch(sort: String, which: int) -> void:
	var grey := Color(0.15, 0.21, 0.24)
	match sort:
		"giant":
			# A piece of building that saved wrongly: the same storey again and again, never in quite the same place.
			for i in 13:
				var off := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * (0.3 if i % 4 else 3.2)
				var size := Vector3(5.0 - (i % 3) * 0.9, 1.7, 4.4)
				_box(off + Vector3(0, i * 2.6 + 0.9, 0), size, grey * rng.randf_range(0.6, 1.1), Basis(Vector3.UP, 0.0 if i % 5 else 0.6))
				_box(off + Vector3(0, i * 2.6 + 0.9, 0), size * Vector3(1.01, 0.05, 1.01), Color(1.0, 0.05, 0.28) if i % 2 else Color(0.1, 1.0, 0.8), Basis(Vector3.UP, 0.0 if i % 5 else 0.6), 1.1)
		"arch":
			for i in 22: _box(Vector3(-8.6 + i * 0.82, rng.randf_range(-1.6, 1.0) if i % 3 == 0 else 0.0, rng.randf_range(-0.5, 0.5)), Vector3(rng.randf_range(0.4, 1.2), rng.randf_range(0.3, 1.0), 0.8), grey * rng.randf_range(0.5, 1.1))
			for i in 5: _box(Vector3(-7 + i * 3.4, -1.6 - (i % 2), 0), Vector3(2.4, 0.07, 0.07), Color(0.1, 1.0, 0.8) if i % 2 else Color(1.0, 0.05, 0.28), Basis(), 1.5)
		"verge":
			if which == 0:
				for i in 14: _box(Vector3(rng.randf_range(-1.2, 1.2), 0.2 + i * 0.32, rng.randf_range(-1.0, 1.0)), Vector3.ONE * rng.randf_range(0.18, 0.75) * Vector3(1, 0.7, 1), grey * rng.randf_range(0.4, 1.2))
				_box(Vector3(0.2, 2.2, 0), Vector3(1.9, 0.05, 0.05), Color(1.0, 0.05, 0.28), Basis(), 1.5)
			else:
				# The same lamp post four times, each fallen a little further.
				for k in 4:
					var b := Basis(Vector3.BACK, k * 0.42)
					_limb(Vector3.ZERO, b * Vector3(0, 5.2, 0), 0.1, 0.07, Color(0.2, 0.21, 0.21) * (1.0 + k * 0.4), 6)
					_box(b * Vector3(0, 5.4, 0), Vector3(0.45, 0.6, 0.45), Color(0.75, 1.0, 0.95), b, 0.9 - k * 0.2)
		"deck":
			for i in 5: _box(Vector3(rng.randf_range(-0.4, 0.4), 0.2 + i * 0.33, rng.randf_range(-0.4, 0.4)), Vector3.ONE * rng.randf_range(0.14, 0.42), grey * rng.randf_range(0.5, 1.2))
		"under":
			for i in 16: _box(Vector3(rng.randf_range(-1.5, 1.5), -0.4 - i * rng.randf_range(0.2, 0.55), rng.randf_range(-1.5, 1.5)), Vector3.ONE * rng.randf_range(0.2, 0.9) * (1.0 - i * 0.05), grey * rng.randf_range(0.4, 1.0))
		"ground":
			for i in 5: _box(Vector3(rng.randf_range(-1.8, 1.8), 0.02 + 0.012 * i, rng.randf_range(-1.8, 1.8)), Vector3(rng.randf_range(0.5, 2.4), 0.03, rng.randf_range(0.2, 0.8)), [Color(0.03, 0.03, 0.03), grey, Color(0.1, 1.0, 0.8)][i % 3], Basis(), 0.7 if i % 3 == 2 else 0.0)

func _flood(sort: String, which: int) -> void:
	var weed := Color(0.16, 0.24, 0.12)
	var wood := Color(0.34, 0.31, 0.27)
	match sort:
		"giant":
			if which == 0:
				# The front half of a ship, stood on its broken end.
				var keel: Array = []
				for i in 9: keel.append(Vector3(0, i * 3.0, 3.6 * pow(i / 8.0, 2.0) - 1.0))
				_path(keel, 0.4, 0.3, Color(0.3, 0.2, 0.16), 6)
				for i in 8:
					var w := 4.6 * sqrt(1.0 - pow(i / 8.6, 2.0))
					for s in [-1.0, 1.0]:
						var ribs: Array = []
						for j in 6: ribs.append(keel[i] + Vector3(s * sin(j * 0.3) * w, 0.2 * j, -(1.0 - cos(j * 0.3)) * w * 1.9))
						_path(ribs, 0.24, 0.17, Color(0.32, 0.23, 0.18), 5)
						if i < 7:
							var w2 := 4.6 * sqrt(1.0 - pow((i + 1) / 8.6, 2.0))
							for j in 5:
								if (i * 5 + j * 3) % 7 == 0: continue
								var p0: Vector3 = ribs[j]
								var p1: Vector3 = keel[i + 1] + Vector3(s * sin(j * 0.3) * w2, 0.2 * j, -(1.0 - cos(j * 0.3)) * w2 * 1.9)
								_limb(p0, p1, 0.42, 0.42, Color(0.36, 0.22, 0.15) * rng.randf_range(0.7, 1.1), 4)
			else:
				# Kelp, up out of the houses as if they were on the sea bed.
				for k in 7:
					var foot := Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
					var points: Array = []
					for i in 9: points.append(foot + Vector3(sin(i * 0.8 + k) * 0.8, i * 3.1, cos(i * 0.7 + k) * 0.8))
					_path(points, 0.16, 0.07, weed, 5)
					for i in range(1, 9):
						for s in 2: _card(points[i], Vector3(cos(i * 2.0 + s * 3.0), 0.45, sin(i * 2.0 + s * 3.0)).normalized(), Vector3.UP, 2.6, 1.5, weed * rng.randf_range(0.8, 1.6))
		"arch":
			# Nets hung up to dry in the rain.
			_path(range(11).map(func(i): return Vector3(-9.0 + i * 1.8, -sin(PI * i / 10.0) * 1.0, 0)), 0.08, 0.08, wood, 5)
			for i in 15:
				var x := -7.6 + i * 1.08
				var y0 := -sin(PI * (x + 9.0) / 18.0)
				for s in [-0.6, 0.6]: _limb(Vector3(x, y0, 0), Vector3(x + s * 3.0, y0 - 2.6, 0.1), 0.022, 0.022, Color(0.36, 0.33, 0.25), 3)
			for i in 5: _lump(Vector3(-6 + i * 3.0, -3.1, 0.1), Vector3(0.36, 0.36, 0.36), Color(0.62, 0.30, 0.12), 0.05)
		"verge":
			if which == 0:
				for k in 26:
					var a := rng.randf() * TAU
					var r := rng.randf() * 1.1
					var foot := Vector3(cos(a) * r, 0, sin(a) * r)
					var tip := foot + Vector3(cos(a) * 0.4, rng.randf_range(1.6, 3.1), sin(a) * 0.4)
					_spike(foot, tip, 0.035, weed * rng.randf_range(0.9, 1.7), 3)
					if k % 4 == 0: _lump(tip - Vector3(0, 0.25, 0), Vector3(0.11, 0.42, 0.11), Color(0.25, 0.15, 0.08), 0.0, 0.0, 4, 6)
			else:
				# Mooring posts, one gone over, with rope.
				for k in 3:
					var b := Basis(Vector3.BACK, [0.03, -0.08, 0.5][k])
					var foot := Vector3((k - 1) * 1.1, 0, (k % 2) * 0.5)
					_limb(foot, foot + b * Vector3(0, 3.0 - k * 0.4, 0), 0.24, 0.21, wood, 9)
					for j in 3: _limb(foot + b * Vector3(0, 1.2 + j * 0.11, 0), foot + b * Vector3(0, 1.3 + j * 0.11, 0), 0.28, 0.28, Color(0.52, 0.46, 0.33), 9)
		"deck":
			for k in 9: _spike(Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.7, 1.5), rng.randf_range(-0.6, 0.6)), 0.025, weed * 1.4, 3)
		"under":
			for k in 5:
				var x := Vector3(rng.randf_range(-1.4, 1.4), 0.2, rng.randf_range(-1.4, 1.4))
				_path([x, x + Vector3(0.1, -2.5, 0), x + Vector3(-0.1, -5.0 - k * 0.6, 0.1)], 0.04, 0.03, Color(0.42, 0.38, 0.28), 4)
				_card(x + Vector3(0, -3.4, 0), Vector3(0.3, -1, 0.1).normalized(), Vector3.BACK, 2.0, 1.0, weed * 1.3)
		"ground": _spill(2.6, 0.0, Color(0.05, 0.07, 0.085), 3.0 + which)

func _snow(sort: String, which: int) -> void:
	var white := Color(0.92, 0.95, 1.0)
	var ice := Color(0.55, 0.74, 0.88)
	match sort:
		"giant":
			if which == 0:
				for k in 9:
					var a := k * 2.4
					var r := 0.6 + k * 0.42
					var d := Vector3(cos(a), 0, sin(a))
					_limb(d * r, d * r * 1.25 + Vector3(0, 14.0 - k * 1.1, 0), 1.6 - k * 0.09, 1.0 - k * 0.05, ice * rng.randf_range(0.8, 1.1), 5, 0.05)
					_spike(d * r * 1.25 + Vector3(0, 14.0 - k * 1.1, 0), d * r * 1.55 + Vector3(0, 22.0 - k * 1.5, 0), 1.0 - k * 0.05, ice * 1.15, 5, 0.08)
			else: _pine(24.0, white)
		"arch":
			_path(range(11).map(func(i): return Vector3(-9.0 + i * 1.8, -sin(PI * i / 10.0) * 0.8, 0)), 0.16, 0.16, white, 7)
			for i in 34:
				var x := -8.4 + i * 0.51
				_spike(Vector3(x, -sin(PI * (x + 9.0) / 18.0) * 0.8, rng.randf_range(-0.1, 0.1)), Vector3(x, -1.4 - rng.randf() * 2.6, 0), 0.11, ice, 5, 0.06)
		"verge":
			if which == 0:
				_spill(2.1, 0.95, white, 2.0)
				for k in 3: _limb(Vector3(-0.6 + k * 0.5, 0.3, 0.2 * k), Vector3(-0.9 + k * 0.75, 1.7 - k * 0.2, 0.3 * k), 0.03, 0.02, Color(0.2, 0.16, 0.13), 4)
			else: _pine(5.0, white)
		"deck": _spill(1.1, 0.34, white, 2.0 + which)
		"under":
			for k in 12:
				var at := Vector3(rng.randf_range(-1.6, 1.6), 0.25, rng.randf_range(-1.6, 1.6))
				_spike(at, at - Vector3(0, rng.randf_range(0.9, 3.8), 0), 0.17, ice, 6, 0.06)
		"ground": _spill(2.7, 0.22, white, 3.0 + which)

# A spruce, from its lowest boughs up, each hanging a little and carrying its snow.
func _pine(tall: float, white: Color) -> void:
	_limb(Vector3.ZERO, Vector3(0, tall, 0), tall * 0.024, 0.03, Color(0.22, 0.17, 0.13), 8)
	var rows := 16
	for i in rows:
		var t := float(i) / rows
		var y := tall * (0.09 + 0.86 * t)
		var r := tall * 0.27 * pow(1.0 - t, 0.85) + 0.15
		for k in 8:
			var a := TAU * k / 8.0 + i * 0.41 + rng.randf_range(-0.15, 0.15)
			var out := Vector3(cos(a), 0, sin(a))
			var long := r * rng.randf_range(0.85, 1.12)
			var side := out.cross(Vector3.UP) * long * 0.36
			var from := Vector3(0, y, 0)
			var mid := from + out * long * 0.55 - Vector3(0, long * 0.10, 0)
			var tip := from + out * long - Vector3(0, long * 0.34, 0)
			tool.set_color(Color(0.10, 0.16, 0.12) * rng.randf_range(0.85, 1.25))
			for part in [[from, mid, 1.0, 0.45], [mid, tip, 0.45, 0.0]]:
				for s in [-1.0, 1.0]:
					var drop := Vector3(0, -long * 0.07, 0)
					var q := [[part[0], 0.5, part[2]], [part[1], 0.5, part[3]], [part[1] + side * s + drop, 0.5 + 0.5 * s, part[3]], [part[0] + side * s + drop, 0.5 + 0.5 * s, part[2]]]
					for c in [0, 1, 2, 0, 2, 3]: _v(q[c][0], (Vector3.UP + out * 0.5).normalized(), Vector2(q[c][1], q[c][2]), 3.0)
	# The leader.
	for k in 3:
		var side := Vector3(cos(k * 1.05), 0, sin(k * 1.05)) * tall * 0.028
		var q := [[Vector3(0, tall * 0.90, 0) - side, 0, 1], [Vector3(0, tall * 0.90, 0) + side, 1, 1], [Vector3(0, tall * 1.04, 0) + side, 1, 0], [Vector3(0, tall * 1.04, 0) - side, 0, 0]]
		for c in [0, 1, 2, 0, 2, 3]: _v(q[c][0], Vector3.UP, Vector2(q[c][1], q[c][2]), 3.0)

func _trip(sort: String, which: int) -> void:
	var caps := [Color(0.42, 0.10, 0.34), Color(0.20, 0.34, 0.30), Color(0.55, 0.22, 0.10)]
	var flesh := Color(0.44, 0.22, 0.38)
	match sort:
		"giant":
			if which == 0:
				_mushroom(Vector3.ZERO, 25.0, 17.0, caps[0], Vector3(2.6, 0, 1.0))
				_mushroom(Vector3(3.4, 0, -2.0), 14.0, 9.0, caps[2], Vector3(2.0, 0, -1.6))
				_mushroom(Vector3(-2.6, 0, 2.4), 9.0, 6.0, caps[1], Vector3(-1.4, 0, 1.0))
			else:
				# Something with eyes, that has come up to see.
				for k in 5:
					var a := TAU * k / 5.0
					var points: Array = []
					for i in 9: points.append(Vector3(cos(a + i * 0.24) * (1.2 + i * 0.55), i * (2.5 + 0.35 * (k % 3)), sin(a + i * 0.24) * (1.2 + i * 0.55)))
					_path(points, 0.95, 0.34, flesh, 9)
					_eye(points[-1] + Vector3(0, 0.9, 0), 1.35, Vector3(cos(a), -0.45, sin(a)).normalized())
		"arch":
			for j in 2:
				var points: Array = range(12).map(func(i): return Vector3(-9.0 + i * 1.64, -sin(PI * i / 11.0) * 1.5 + sin(i * 1.7 + j) * 0.4, sin(i * 1.1 + j * 2.0) * 0.7))
				_path(points, 0.28, 0.2, flesh, 8)
				for i in range(2, 10, 3):
					var p: Vector3 = points[i]
					_limb(p, p - Vector3(0, 1.3, 0), 0.08, 0.05, flesh, 6)
					_eye(p - Vector3(0, 1.6, 0), 0.38, Vector3(0, -0.5, 1.0 if j else -1.0).normalized())
		"verge":
			if which == 0:
				for k in 5: _mushroom(Vector3(cos(k * 2.2) * 0.8, 0, sin(k * 2.2) * 0.8), 1.2 + (k * 7 % 5) * 0.55, 1.3 + (k % 3) * 0.4, caps[k % 3], Vector3(cos(k * 2.2), 0, sin(k * 2.2)) * 0.35)
			else:
				_path([Vector3.ZERO, Vector3(0.3, 1.2, 0), Vector3(-0.1, 2.4, 0.2), Vector3(0.1, 3.4, 0.5)], 0.26, 0.13, flesh, 8)
				_eye(Vector3(0.1, 3.75, 0.6), 0.5, Vector3(0, -0.15, 1).normalized())
		"deck":
			for k in 3: _mushroom(Vector3(cos(k * 2.1) * 0.28, 0, sin(k * 2.1) * 0.28), 0.5 + 0.25 * k, 0.55, caps[(k + which) % 3], Vector3(0.08, 0, 0.05))
		"under":
			for k in 5:
				var a := TAU * k / 5.0
				var points: Array = range(6).map(func(i): return Vector3(cos(a + i * 0.6) * 1.1, 0.2 - i * 1.1, sin(a + i * 0.6) * 1.1))
				_path(points, 0.2, 0.03, flesh, 6)
		"ground":
			_path([Vector3(-2.0, 0.0, 0.2), Vector3(-0.9, 0.12, -0.4), Vector3(0.3, 0.05, 0.4), Vector3(1.9, -0.02, -0.2)], 0.17, 0.08, flesh, 7)
			if which: _mushroom(Vector3(0.4, 0, -0.6), 0.6, 0.7, caps[2], Vector3(0.05, 0, 0))

func _arcade(sort: String, which: int) -> void:
	var glows := [Color(0.1, 0.8, 1.0), Color(1.0, 0.25, 0.35), Color(0.35, 1.0, 0.35), Color(1.0, 0.7, 0.1)]
	match sort:
		"giant":
			if which == 0:
				# Every television anybody threw out.
				for i in 9:
					for k in (3 if i < 6 else 2 if i < 8 else 1):
						var b := Basis(Vector3.UP, k * 2.1 + i * 0.5)
						_monitor(b * Vector3(0, 0, 1.5 - i * 0.12) + Vector3(0, 1.1 + i * 2.35, 0), 2.7 - i * 0.12, b * Basis(Vector3.BACK, rng.randf_range(-0.09, 0.09)), glows[(i + k) % 4])
				_limb(Vector3(0, 21, 0), Vector3(0.6, 27, 0.3), 0.07, 0.03, Color(0.5, 0.5, 0.52), 5)
			else:
				# A claw, come down for whoever is next.
				_limb(Vector3(0, 34, 0), Vector3(0, 19, 0), 0.16, 0.16, Color(0.4, 0.4, 0.42), 6)
				_limb(Vector3(0, 19.2, 0), Vector3(0, 17.4, 0), 1.0, 1.5, Color(0.52, 0.50, 0.46), 14)
				for k in 3:
					var a := TAU * k / 3.0
					var d := Vector3(cos(a), 0, sin(a))
					_path([Vector3(0, 17.6, 0) + d * 1.2, Vector3(0, 15.6, 0) + d * 4.2, Vector3(0, 11.8, 0) + d * 4.4, Vector3(0, 9.6, 0) + d * 2.0], 0.4, 0.2, Color(0.56, 0.54, 0.50), 7)
					_limb(Vector3(0, 17.35, 0) + d * 0.7, Vector3(0, 17.3, 0) + d * 0.7, 0.24, 0.24, glows[k], 9, 1.6)
		"arch":
			for s in [-8.6, 8.6]: _limb(Vector3(s, 1.5, 0), Vector3(s, -9.5, 0), 0.14, 0.14, Color(0.3, 0.3, 0.32), 6)
			_box(Vector3(0, 0.6, 0), Vector3(17.4, 1.9, 0.35), Color(0.09, 0.09, 0.11))
			for s in [-0.2, 0.2]:
				_box(Vector3(0, 1.46, s), Vector3(17.0, 0.07, 0.07), glows[which], Basis(), 1.7)
				_box(Vector3(0, -0.26, s), Vector3(17.0, 0.07, 0.07), glows[which + 1], Basis(), 1.7)
				# Arrows, all of them to the same place.
				for i in 7:
					for m in [-1.0, 1.0]: _box(Vector3(-6.6 + i * 2.2, 0.6 + m * 0.26, s), Vector3(0.8, 0.1, 0.05), glows[(i + 1) % 4], Basis(Vector3.BACK, -m * 0.75), 1.7)
		"verge":
			if which == 0: _cabinet(Vector3.ZERO, Basis(), glows[0], Color(0.16, 0.12, 0.13))
			else:
				_cabinet(Vector3(-0.5, 0, 0), Basis(), glows[1], Color(0.12, 0.14, 0.18))
				_cabinet(Vector3(0.6, 0, 0.1), Basis(Vector3.UP, -0.2) * Basis(Vector3.BACK, 0.05), glows[2], Color(0.18, 0.14, 0.10))
		"deck":
			var coin := Color(0.62, 0.47, 0.20)
			for k in 3:
				for i in 5 + k * 3: _limb(Vector3(cos(k * 2.1) * 0.3, i * 0.075, sin(k * 2.1) * 0.3) + Vector3(sin(i * 2.0) * 0.02, 0, 0), Vector3(cos(k * 2.1) * 0.3, i * 0.075 + 0.06, sin(k * 2.1) * 0.3), 0.2, 0.2, coin, 12)
		"under":
			for k in 4:
				var x := Vector3(rng.randf_range(-1.2, 1.2), 0.2, rng.randf_range(-1.2, 1.2))
				_path([x, x + Vector3(0.2, -1.5, 0.1), x + Vector3(0, -3.0 - k, 0)], 0.035, 0.035, Color(0.06, 0.06, 0.07), 4)
				if k % 2 == which: _monitor(x + Vector3(0, -3.5 - k, 0), 0.9, Basis(Vector3.UP, k * 1.9) * Basis(Vector3.BACK, 0.2), glows[k])
		"ground": _path([Vector3(-1.9, 0.04, 0), Vector3(-0.7, 0.04, 0.5), Vector3(0.6, 0.04, -0.4), Vector3(1.9, 0.04, 0.1)], 0.04, 0.04, Color(0.05, 0.05, 0.06), 5)

func _horror(sort: String, which: int) -> void:
	var dead := Color(0.17, 0.13, 0.11)
	var meat := Color(0.36, 0.09, 0.08)
	var bone := Color(0.76, 0.69, 0.55)
	match sort:
		"giant":
			var ends: Array = []
			if which == 0:
				# The hanging tree.
				for k in 7:
					var a := TAU * k / 7.0
					_path([Vector3(cos(a), -0.06, sin(a)) * 3.6, Vector3(cos(a) * 1.6, 0.7, sin(a) * 1.6), Vector3(cos(a) * 0.5, 2.6, sin(a) * 0.5)], 0.22, 0.45, dead, 6)
				_branch(Vector3.ZERO, Vector3(0.12, 1, 0.05).normalized(), 12.0, 1.35, 3, dead, 0.42, ends)
				for i in ends.size(): if i % 5 == 0: _hung(ends[i][0], rng.randf_range(1.5, 4.0))
			else:
				# It grew. Nobody planted it.
				for i in 7: _lump(Vector3(sin(i * 1.3) * 1.1, 1.6 + i * 2.5, cos(i * 1.7) * 1.1), Vector3(5.6 - i * 0.5, 4.2, 5.4 - i * 0.5), meat * rng.randf_range(0.6, 1.0), 0.22, 0.0, 9, 14)
				for k in 9:
					var a := TAU * k / 9.0
					var y := 3.0 + (k % 4) * 3.6
					_path([Vector3(cos(a) * 2.0, y, sin(a) * 2.0), Vector3(cos(a) * 4.4, y + 1.6, sin(a) * 4.4), Vector3(cos(a + 0.2) * 5.4, y + 4.6, sin(a + 0.2) * 5.4), Vector3(cos(a + 0.3) * 4.4, y + 7.4, sin(a + 0.3) * 4.4)], 0.42, 0.06, bone, 6)
				_eye(Vector3(0.4, 17.6, 1.6), 1.5, Vector3(0.1, -0.3, 1).normalized())
		"arch":
			# Chains across the street, and what is on the hooks.
			_path(range(11).map(func(i): return Vector3(-9.0 + i * 1.8, -sin(PI * i / 10.0) * 1.3, 0)), 0.09, 0.09, Color(0.22, 0.15, 0.12), 5)
			for i in 5:
				var x := -6.4 + i * 3.2
				var y := -sin(PI * (x + 9.0) / 18.0) * 1.3
				if (i + which) % 2: _hung(Vector3(x, y, 0), 0.9 + (i % 3) * 0.6)
				else:
					_limb(Vector3(x, y, 0), Vector3(x, y - 1.8, 0), 0.04, 0.04, Color(0.24, 0.17, 0.14), 4)
					_path([Vector3(x, y - 1.8, 0), Vector3(x + 0.2, y - 2.2, 0), Vector3(x, y - 2.45, 0), Vector3(x - 0.2, y - 2.2, 0)], 0.05, 0.015, Color(0.35, 0.32, 0.3), 5)
		"verge":
			if which == 0:
				# A gibbet.
				_limb(Vector3.ZERO, Vector3(0, 5.2, 0), 0.16, 0.13, dead, 6)
				_limb(Vector3(0, 5.0, 0), Vector3(0, 5.0, 2.3), 0.12, 0.1, dead, 6)
				_limb(Vector3(0, 3.8, 0), Vector3(0, 5.0, 1.2), 0.07, 0.07, dead, 5)
				_hung(Vector3(0, 5.0, 2.0), 0.7)
				_skull(Vector3(0.4, 0, 0.5), 1.0, 0.4)
				for k in 4: _candle(Vector3(cos(k * 1.4) * 0.6, 0, sin(k * 1.4) * 0.6), 0.2 + 0.12 * k)
			else:
				# Somebody has been praying here.
				_box(Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 0.8), Color(0.24, 0.2, 0.18))
				_limb(Vector3(0, 1.0, -0.2), Vector3(0, 3.4, -0.35), 0.09, 0.07, dead, 6)
				_limb(Vector3(-0.8, 1.7, -0.25), Vector3(0.8, 1.55, -0.25), 0.07, 0.07, dead, 6)
				_skull(Vector3(0, 1.0, 0.1), 1.25, 0.0)
				for k in 7: _candle(Vector3(-0.7 + k * 0.23, 1.0 if k % 2 else 0.0, 0.25 + 0.4 * ((k + 1) % 2)), 0.16 + 0.09 * (k % 4))
				_spill(1.7, 0.0, Color(0.10, 0.006, 0.006), 4.0)
		"deck":
			_skull(Vector3.ZERO, 0.9, which * 2.0)
			for k in 3: _candle(Vector3(cos(k * 2.0) * 0.36, 0, sin(k * 2.0) * 0.36), 0.14 + 0.1 * k)
		"under":
			for k in 5:
				var a := TAU * k / 5.0
				_path([Vector3(cos(a) * 1.2, 0.3, sin(a) * 1.2), Vector3(cos(a) * 1.3, -1.4, sin(a) * 1.3), Vector3(cos(a) * 0.8, -3.4 - k * 0.5, sin(a) * 0.8)], 0.17, 0.03, meat if k % 2 else dead, 6)
			if which: _hung(Vector3(0, 0.2, 0), 1.6)
		"ground":
			_spill(2.2, 0.0, Color(0.11, 0.005, 0.005), 3.0 + which)
			for k in 3: _limb(Vector3(rng.randf_range(-1.2, 1.2), 0.07, rng.randf_range(-1.2, 1.2)), Vector3(rng.randf_range(-1.2, 1.2), 0.09, rng.randf_range(-1.2, 1.2)), 0.06, 0.045, bone, 6)
