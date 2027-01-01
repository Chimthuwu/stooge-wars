extends Node3D
# The floors that move. Each city's plaza is laid in hexagons: they turn, shrink away and come back in slow patterns (arms of a spiral, rings running out, two sets of strips that
# cross, petals turning against each other, one thin thread), and every so often the whole floor is there
# for three seconds. Under the plaza hangs a second city that rearranges itself (dream/undercity.gd), and
# under that a solid crypt with something in it; doors of light on both take you back up. Nobody falls out of the bottom of a city by accident.
#
# One rule moves them, written twice: field() here for what you stand on, the same words in RULE for what
# you see. A tile is there while field > 0. The tiles are drawn by the card; only the few round your feet
# are solid.

const Lotus := preload("res://dream/lotus.gd")
const Gates := preload("res://dream/gates.gd")
const Plan := preload("res://dream/plan.gd")
const Under := preload("res://dream/undercity.gd")

const SIDE := 1.75                 # middle to corner
const INNER := 14.4                # the plaza's moving part: from here
const OUTER := 30.6                # to here
const HALL := Under.STOREYS[0]      # the top storey of the city under it, and the gallery round that
const CRYPT := -36.0
const HALL_OUT := 27.7
const YOURS := 76                  # and of those, yours
const SOLID := 260                 # tiles that can be stood on at once, by you and by what is after you

enum { SPIRAL, RINGS, STRIPS, PETALS, THREAD, WHOLE, WILD, CALM }
# How far down each floor of a city is, from its streets: the streets under those, and the lace under them.
const DEEP := -24.0
# The streets: no pattern to learn. Hollows open and wander about, and here and there a single stone goes.
const STREET := [[WILD, 100000.0]]
# The street under that one is kinder: the same, with smaller hollows, or you would go through both.
const BELOW := [[CALM, 100000.0]]
# What each floor does, and for how long. The first of each pair is easiest in the lowest city.
const PLAZA := [
	[[RINGS, 11.0], [WHOLE, 4.0], [SPIRAL, 11.0], [WHOLE, 3.6]],
	[[STRIPS, 12.0], [WHOLE, 3.6], [RINGS, 10.0], [WHOLE, 3.6]],
	[[SPIRAL, 12.0], [WHOLE, 3.4], [PETALS, 12.0], [WHOLE, 3.4]],
	[[PETALS, 13.0], [STRIPS, 9.0], [WHOLE, 3.3]],
	[[RINGS, 9.0], [THREAD, 13.0], [WHOLE, 3.2]],
	[[THREAD, 14.0], [PETALS, 9.0], [WHOLE, 3.1]],
]
# The lace: bands that run and cross, and every so often all of it at once. Run for the middle.
const LACE := [[[RINGS, 12.0], [WHOLE, 4.0], [STRIPS, 12.0], [WHOLE, 3.4]], [[STRIPS, 11.0], [WHOLE, 3.6], [SPIRAL, 12.0], [WHOLE, 3.6]]]
const CHANGE := 1.3                # seconds from one pattern into the next

const RULE := """
uniform float now;
uniform float folds = 6.0;
uniform sampler2D coat : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 coat_tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 alarm : source_color = vec3(1.0, 0.45, 0.08);   // what a tile turns before it goes
uniform ivec2 mode;
uniform float blend;
uniform ivec2 mode_soon;
uniform float blend_soon;
// Paving of its own instead of the city's mosaic, and what the biomes are made of, nine in a row.
uniform float paved = 0.0;
uniform sampler2D bed : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bed_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 bed_tint : source_color = vec3(1.0);
uniform sampler2DArray makes : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 own_tint[9];
uniform vec3 own_rim[9];
float one(int m, vec2 p, float t, float lot) {
	if (m == 6 || m == 7) {
		float g = sin(p.x * 0.13 + t * 0.23 + 1.9 * sin(p.y * 0.071 - t * 0.05)) * sin(p.y * 0.15 - t * 0.19 + 1.9 * sin(p.x * 0.083 + t * 0.04));
		float s = fract(t * (0.030 + 0.018 * lot) + lot * 7.31);
		return min(1.6, min(((m == 7 ? 0.80 : 0.60) - g) * 2.4, (abs(s - 0.9) - 0.05) * 25.0));
	}
	float r = length(p);
	float angle = atan(p.x, p.y);
	if (m == 0) return sin(3.0 * angle + r * 0.42 - t * 0.85) + 0.22;
	if (m == 1) return sin(r * 0.82 - t * 1.05 + 1.1 * sin(folds * angle)) + 0.30;
	if (m == 2) return max(sin(p.x * 0.50 + t * 0.75), sin(p.y * 0.50 - t * 0.75)) - 0.34;
	if (m == 3) return sin(folds * angle + t * 0.8 * (mod(floor(r / 4.6), 2.0) * 2.0 - 1.0)) + 0.18;
	if (m == 4) return (cos(3.0 * angle - r * 0.27 + t * 0.42) - 0.60 - 0.010 * r) * 1.8;
	return 1.6;
}
float field(ivec2 m, float part, vec2 p, float t, float lot) { return mix(one(m.x, p, t, lot), one(m.y, p, t, lot), part); }
"""

const TILE := """
	hex_at = INSTANCE_CUSTOM.xy;
	fate_ = INSTANCE_CUSTOM.w;
	float f = field(mode, blend, hex_at, now, INSTANCE_CUSTOM.z);
	float soon = field(mode_soon, blend_soon, hex_at, now + 0.9, INSTANCE_CUSTOM.z);
	open = 1.0 - smoothstep(-0.32, 0.12, f);
	warn = (1.0 - smoothstep(-0.1, 0.35, soon)) * (1.0 - open);
	whole = mode.x == 5 && blend < 0.01 ? 1.0 : 0.0;
	flat_ = hex_at + VERTEX.xz;
	inside = length(VERTEX.xz) / 1.75;
	edge_ = UV.x;
	top_ = NORMAL.y;
	// It shivers, tips to one side and drops; it comes back up the way it went.
	float turn = open * open * 0.7 * (mod(hex_at.x * 0.57 + 100.0, 2.0) > 1.0 ? 1.0 : -1.0);
	float less = 1.0 - smoothstep(0.78, 1.0, open);
	vec2 lean = vec2(sin(hex_at.x * 1.7 + hex_at.y), cos(hex_at.y * 2.3 - hex_at.x));
	float tip = dot(VERTEX.xz, lean) * smoothstep(0.35, 0.9, open) * 0.75;
	float drop_ = max(0.0, open - 0.45);
	float shiver = warn * (sin(now * 47.0 + hex_at.x * 3.0) * 0.022 + VERTEX.x * sin(now * 39.0 + hex_at.y) * 0.012);
	vec2 v = VERTEX.xz * less;
	VERTEX = vec3(v.x * cos(turn) - v.y * sin(turn), VERTEX.y * max(less, 0.05) - open * 1.0 - open * open * 2.2 - drop_ * drop_ * 16.0 + tip + shiver, v.x * sin(turn) + v.y * cos(turn));
"""

var world
var game
var gates
var parts
var floors: Array = []             # {at, basis, back, cells: {Vector2i: Vector2}, plan, look, fold, y, city, name}
var pool: Array = []
var last_whole := -1.0
var crofts: Array = []             # places on the streets under the streets
var crypts: Array = []             # {at, city, half, spots}: what lives under a city
var town                           # the city under the city (dream/undercity.gd)
var under := -1                    # the city you are under, or -1

static func place(cell: Vector2i) -> Vector2: return Vector2(SIDE * 1.5 * cell.x, SIDE * sqrt(3.0) * (cell.y + cell.x * 0.5))

static func cell_at(p: Vector2) -> Vector2i:
	var q := p.x / (SIDE * 1.5)
	var r := p.y / (SIDE * sqrt(3.0)) - q * 0.5
	var s := -q - r
	var a := roundf(q)
	var b := roundf(r)
	var c := roundf(s)
	if absf(a - q) > absf(b - r) and absf(a - q) > absf(c - s): a = -b - c
	elif absf(b - r) > absf(c - s): b = -a - c
	return Vector2i(int(a), int(b))

# What stands on a plaza stays put, and the paving round it: x, z and how wide.
static func keeps(fold: int) -> Array:
	var out: Array = []
	var free: Array = range(fold).filter(func(k): return not k in [2 % fold, 4 % fold, 5 % fold])
	var on := func(k: float, r: float, wide: float): out.append(Vector3(sin(k * TAU / fold) * r, cos(k * TAU / fold) * r, wide))
	on.call(float(free[0]) if not free.is_empty() else 0.5, 21.5, 7.9)                   # the loop
	on.call(float(free[2]) if free.size() > 2 else 2.5, 21.0, 5.9)                       # the endless fall
	var belt := (float(free[1]) if free.size() > 1 else 3.5) * TAU / fold
	for along in [-9.0, 0.0, 9.0]: out.append(Vector3(sin(belt) * 23.0 + cos(belt) * along, cos(belt) * 23.0 - sin(belt) * along, 3.9))
	on.call(2.0, 29.0, 5.2)                                                               # the plaza's own door
	on.call(4.0, 29.0, 5.2)
	on.call(5.0, 28.0, 4.6)                                                               # the puddle, and where it drops you
	on.call(5.0, 21.0, 3.2)
	return out

static func moves(p: Vector2, held: Array) -> bool:
	var r := p.length()
	return r > INNER and r < OUTER and not held.any(func(k): return Vector2(k.x - p.x, k.y - p.y).length() < k.z)

static func plaza(fold: int) -> Dictionary:
	var out := {}
	var kept := keeps(fold)
	for q in range(-14, 15):
		for r in range(-16, 17):
			var p := place(Vector2i(q, r))
			if moves(p, kept): out[Vector2i(q, r)] = p
	return out

# A tile's own number, 0 to 1, for what each does by itself.
static func lot_of(p: Vector2) -> float: return snappedf(fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0), 1.0 / 512.0)

# The rule, for what you stand on.
static func one(m: int, p: Vector2, t: float, folds: float) -> float:
	var r := p.length()
	var a := atan2(p.x, p.y)
	match m:
		WILD, CALM:
			var g := sin(p.x * 0.13 + t * 0.23 + 1.9 * sin(p.y * 0.071 - t * 0.05)) * sin(p.y * 0.15 - t * 0.19 + 1.9 * sin(p.x * 0.083 + t * 0.04))
			var lot := lot_of(p)
			var s := fposmod(t * (0.030 + 0.018 * lot) + lot * 7.31, 1.0)
			return minf(1.6, minf(((0.80 if m == CALM else 0.60) - g) * 2.4, (absf(s - 0.9) - 0.05) * 25.0))
		SPIRAL: return sin(3.0 * a + r * 0.42 - t * 0.85) + 0.22
		RINGS: return sin(r * 0.82 - t * 1.05 + 1.1 * sin(folds * a)) + 0.30
		STRIPS: return maxf(sin(p.x * 0.50 + t * 0.75), sin(p.y * 0.50 - t * 0.75)) - 0.34
		PETALS: return sin(folds * a + t * 0.8 * (fposmod(floorf(r / 4.6), 2.0) * 2.0 - 1.0)) + 0.18
		THREAD: return (cos(3.0 * a - r * 0.27 + t * 0.42) - 0.60 - 0.010 * r) * 1.8
	return 1.6

# Which pattern it is in at a moment: [this, the next, how far into the change, seconds left].
static func when(list: Array, t: float) -> Array:
	var total := 0.0
	for part in list: total += part[1]
	var s := fposmod(t, total)
	for i in list.size():
		if s < list[i][1]:
			var left: float = list[i][1] - s
			return [list[i][0], list[(i + 1) % list.size()][0], smoothstep(CHANGE, 0.0, left), left]
		s -= list[i][1]
	return [WHOLE, WHOLE, 0.0, 1.0]

static var held := -1.0             # a check may tell the time itself
static func clock() -> float: return fposmod(held if held >= 0.0 else Time.get_unix_time_from_system(), 7200.0)

# One tile in two dozen belongs to another biome, whatever the world is wearing, and landing on it brings that
# one: no two near each other alike. Counted from 1; 0 is a plain tile.
static func fate_of(cell: Vector2i, city: int, name_: String) -> int:
	var block := Vector2i(floori(cell.x / 5.0), floori(cell.y / 5.0))
	var level := ["plaza", "street", "croft", "lace"].find(name_)
	var h := absi(hash([block, city, level]))
	if Vector2i(posmod(cell.x, 5), posmod(cell.y, 5)) != Vector2i(1 + h % 3, 1 + (h / 7) % 3): return 0
	return 1 + posmod(block.x * 2 + block.y * 5 + city + level * 4, 9)

static var _made: Texture2DArray
func _makes() -> Texture2DArray:
	if _made == null:
		var all: Array[Image] = []
		for i in 9:
			var image: Image = (load("res://art/surface/%s_a.jpg" % world.OWN[i][0]) as Texture2D).get_image()
			if image.is_compressed(): image.decompress()
			image.convert(Image.FORMAT_RGB8)
			image.resize(512, 512, Image.INTERPOLATE_LANCZOS)
			image.generate_mipmaps()
			all.append(image)
		_made = Texture2DArray.new()
		_made.create_from_images(all)
	return _made

func open_at(floor_: Dictionary, p: Vector2, t: float) -> float:
	t += floor_.get("shift", 0.0)
	var w := when(floor_.plan, t)
	var f := lerpf(one(w[0], p, t, floor_.fold), one(w[1], p, t, floor_.fold), w[2])
	return 1.0 - smoothstep(-0.32, 0.12, f)

# ---------------------------------------------------------------- building them

func setup(owner_world, owner_gates, owner_parts) -> void:
	world = owner_world
	game = world.game
	gates = owner_gates
	parts = owner_parts
	town = Under.new()
	add_child(town)
	town.setup(self)
	var cities: Array = world.plan.islands.filter(func(i): return i.piece == "#lotus" and not i.flip)
	for i in cities.size():
		var city: Dictionary = cities[i]
		var frame := Transform3D(Basis(Vector3.UP, city.turn), city.at)
		_lay(frame, plaza(int(city.fold)), PLAZA[i % PLAZA.size()], city, i, "plaza")
		# A sheet to an avenue, so that only what you look at is drawn.
		for k in int(city.fold):
			var part := {}
			for cell in city.loose:
				var p: Vector2 = city.loose[cell]
				if int(fposmod(atan2(p.x, p.y), TAU) / TAU * int(city.fold)) == k: part[cell] = p
			if not part.is_empty(): _lay(frame, part, STREET, city, i, "street")
		_under(frame, city, i)
		_croft(frame, city, i)
		town.town(frame, city, i)
	var shape := CylinderShape3D.new()
	shape.radius = SIDE * 0.985
	shape.height = 0.7
	for k in SOLID:
		# Static, though it moves: an animatable body handed to another tile counts as a platform going a
		# thousand metres a second, and takes whoever stands on it along.
		var body := StaticBody3D.new()
		body.collision_layer = 3
		body.collision_mask = 0
		body.set_meta("slick", true)
		var hull := CollisionShape3D.new()
		hull.shape = shape
		hull.position.y = -0.35
		body.add_child(hull)
		body.position = Vector3(0, -9000 - k * 5, 0)
		add_child(body)
		pool.append(body)

static func _prism() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(r: float, y: float) -> Array: return range(6).map(func(k): return Vector3(cos(k * PI / 3.0) * r, y, sin(k * PI / 3.0) * r))
	var a: Array = ring.call(SIDE * 0.968, 0.0)
	var b: Array = ring.call(SIDE * 0.992, -0.05)
	var c: Array = ring.call(SIDE * 0.90, -0.7)
	var e := func(p: Vector3, n: Vector3, u: float):
		tool.set_normal(n)
		tool.set_uv(Vector2(u, 0))
		tool.add_vertex(p)
	for k in 6:
		var n := (k + 1) % 6
		var out: Vector3 = (a[k] + a[n]).normalized()
		for v in [[Vector3.ZERO, 0.0], [a[k], 1.0], [a[n], 1.0]]: e.call(v[0], Vector3.UP, v[1])
		for v in [a[k], b[k], b[n], a[k], b[n], a[n]]: e.call(v, (out + Vector3.UP).normalized(), 1.0)
		for v in [b[k], c[k], c[n], b[k], c[n], b[n]]: e.call(v, out, 0.0)
		for v in [Vector3(0, -0.7, 0), c[n], c[k]]: e.call(v, Vector3.DOWN, 0.0)
	tool.index()
	return tool.commit()

func _lay(frame: Transform3D, cells: Dictionary, list: Array, city: Dictionary, index: int, name_: String, shift := 0.0, bed := "") -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = world._shared(["weave tile"], _prism)
	many.instance_count = cells.size()
	var k := 0
	for cell in cells:
		var p: Vector2 = cells[cell]
		many.set_instance_transform(k, Transform3D(Basis(), Vector3(p.x, -0.05, p.y)))
		many.set_instance_custom_data(k, Color(p.x, p.y, lot_of(p), fate_of(cell, index, name_)))
		k += 1
	var look := ShaderMaterial.new()
	look.shader = world._shared(["weave code"], func():
		var made := Shader.new()
		# The city's own mosaic, drawn from where a tile belongs: whole, the floor is one picture.
		made.code = Lotus.FLOOR.replace("uniform float n = 6.0;", "uniform float n = 6.0;\n" + RULE + "varying flat float fate_; varying vec2 hex_at; varying vec2 flat_; varying float open; varying float warn; varying float whole; varying float inside; varying float edge_; varying float top_;") \
			.replace("varying vec2 polar;     // angle from +z, distance along the ground from the middle", "") \
			.replace("void vertex() { polar = UV2; }", "void vertex() {" + TILE + "}") \
			.replace("void fragment() {", "void fragment() {\n\tvec2 polar = vec2(atan(flat_.x, flat_.y), length(flat_));\n\tif (open > 0.985) discard;") \
			.replace("UV * ", "flat_ * ") \
			.replace("	ALBEDO = col * 0.92;", """
	if (paved > 0.5) {
		col = texture(bed, flat_ * 0.24).rgb * bed_tint;
		vec3 b_ = texture(bed_n, flat_ * 0.24).rgb * 2.0 - 1.0;
		if (top_ > 0.5) NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(b_.x * 0.7, 1.0, b_.y * 0.7)), 0.0)).xyz);
		glow = 0.0;
		gloss = 0.35;
	}
	vec3 over = texture(coat, flat_ * 0.21).rgb;
	// Whatever has come down on the floor lies in the middle of a tile and never over its rim: one can always
	// count the tiles, and see which are going.
	float up_ = step(0.5, top_ + 0.2);
	float drift = 1.0 - smoothstep(0.52, 0.80, edge_ + (texture(slab, flat_ * 0.11).g - 0.5) * 0.35);
	float shade_ = 0.80 + 0.40 * fract(sin(dot(floor(hex_at * 2.0), vec2(12.99, 78.23))) * 43758.5);
	vec3 bare = mix(col, vec3(0.30, 0.29, 0.27) * g_big, 0.55 * step(0.01, coat_tint.a));
	col = mix(bare, coat_tint.rgb * (0.25 + 1.7 * dot(over, vec3(0.33))) * mix(vec3(1.0), over * 2.0, 0.5), coat_tint.a * mix(1.0, drift, up_)) * shade_;
	float lip = smoothstep(0.885, 0.90, edge_) * (1.0 - smoothstep(0.965, 0.975, edge_)) * up_;
	col = mix(col, vec3(0.42, 0.40, 0.36) * g_big, lip * 0.35);
	col *= 1.0 - 0.6 * smoothstep(0.972, 0.982, edge_) * up_;
	if (top_ < 0.3) { col = vec3(0.30, 0.27, 0.24) * (0.45 + g_big) * (0.55 + 0.45 * step(0.0, inside)); gloss = 0.2; NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))) * -1.0; if (dot(NORMAL, VIEW) < 0.0) NORMAL = -NORMAL; }
	// A tile of somewhere else: its own ground, laid in, with its own light round it.
	int fate = int(fate_ + 0.5) - 1;
	float ours = 0.0;
	vec3 own_glow = vec3(0.0);
	if (fate >= 0 && top_ > 0.3) {
		vec3 own_ = texture(makes, vec3(flat_ * 0.30, float(fate))).rgb;
		vec3 laid = own_tint[fate].rgb * (0.3 + 1.9 * dot(own_, vec3(0.33))) * mix(vec3(1.0), own_ * 2.0, 0.5);
		float in_ = 1.0 - smoothstep(0.80, 0.815, edge_);
		float metal = smoothstep(0.80, 0.815, edge_) * (1.0 - smoothstep(0.90, 0.915, edge_));
		col = mix(mix(vec3(0.05), vec3(0.42, 0.33, 0.18) * (0.5 + g_big), metal), laid, in_);
		ours = smoothstep(0.900, 0.915, edge_) * (1.0 - smoothstep(0.962, 0.972, edge_));
		glow = 0.0;
		// Quiet: a bright rim is for one that is about to go.
		own_glow = own_rim[fate] * (ours * (0.34 + 0.06 * sin(now * 1.8 + hex_at.x)) + in_ * 0.03);
	}
	float beat = 0.5 + 0.5 * sin(now * 11.0);
	float ring_ = smoothstep(0.80, 0.97, edge_) * step(0.3, top_);
	glow += ring_ * whole * 0.7 * (1.0 - ours);
	float going = clamp(warn * (0.55 + 0.45 * beat) + open * 0.8, 0.0, 1.0) * step(0.3, top_);
	// The heat comes in from the joints, through the cracks, and last of all across the middle.
	float hot_ = smoothstep(0.95 - 0.55 * open, 1.0, edge_ + (texture(slab, flat_ * 0.16).g - 0.5) * 0.5);
	going *= max(hot_, ring_);
	col = mix(col, alarm * (0.3 + 0.5 * hot_), going * 0.85);
	ALBEDO = col * 0.92;""") \
			.replace("EMISSION = ", "EMISSION = own_glow * (1.0 - going) + alarm * going * (0.25 + 0.9 * ring_) + ")
		return made)
	var paint: ShaderMaterial = city_look(city)
	for key in ["slab", "slab_n", "small", "small_n", "tar", "a", "b", "c", "trim", "light", "n"]: look.set_shader_parameter(key, paint.get_shader_parameter(key))
	look.set_shader_parameter("folds", float(city.fold))
	look.set_shader_parameter("makes", _makes())
	look.set_shader_parameter("own_tint", range(9).map(func(i): return Vector4(world.OWN[i][1].r, world.OWN[i][1].g, world.OWN[i][1].b, 1.0) * (1.25 if i in [1, 2, 7] else (0.62 if i == 0 else 1.0))))
	look.set_shader_parameter("own_rim", PackedVector3Array(range(9).map(func(i): return Vector3(world.OWN[i][4].r, world.OWN[i][4].g, world.OWN[i][4].b))))
	if bed != "":
		look.set_shader_parameter("paved", 1.0)
		look.set_shader_parameter("bed", load("res://art/surface/%s_a.jpg" % bed))
		look.set_shader_parameter("bed_n", load("res://art/surface/%s_n.jpg" % bed))
		look.set_shader_parameter("bed_tint", Color(0.92, 0.86, 0.80).lerp(parts._colours(city)[2], 0.25))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = look
	node.transform = frame
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 420.0 if bed == "" else 230.0
	node.set_meta("whole", true)
	# Tiles sink below where the box round them says.
	node.extra_cull_margin = 9.0
	add_child(node)
	if bed == "": _lips(frame, cells, city)
	floors.append({"frame": frame, "back": frame.affine_inverse(), "cells": cells, "plan": list, "look": look, "node": node, "fold": float(city.fold), "city": index, "name": name_, "shift": shift})

# The cut edge of the ground that stays, all round every hollow: an opening has sides, and can be seen to be one.
func _lips(frame: Transform3D, cells: Dictionary, city: Dictionary) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for cell in cells:
		var p: Vector2 = cells[cell]
		for k in 6:
			var a := k * PI / 3.0
			var b := (k + 1) * PI / 3.0
			var m := (a + b) * 0.5
			var other := cell_at(p + Vector2(cos(m), sin(m)) * SIDE * sqrt(3.0))
			if cells.has(other) or city.loose.has(other): continue
			any = true
			var from := Vector3(p.x + cos(a) * SIDE, -0.05, p.y + sin(a) * SIDE)
			var to := Vector3(p.x + cos(b) * SIDE, -0.05, p.y + sin(b) * SIDE)
			var down := Vector3(0, -1.0, 0)
			tool.set_normal(Vector3(-cos(m), 0, -sin(m)))
			for v in [from, to + down, to, from, from + down, to + down]: tool.add_vertex(v)
	if not any: return
	var node: MeshInstance3D = parts._mesh(self, Vector3.ZERO, tool.commit(), parts._both(parts._stone(Color(0.52, 0.48, 0.43), "old_stone_wall", 0.35, 0.2)))
	node.transform = frame
	node.visibility_range_end = 260.0
	node.set_meta("whole", true)

func city_look(city: Dictionary) -> ShaderMaterial: return world._shared(["lotus floor", city.look], func(): return ShaderMaterial.new())

# ---------------------------------------------------------------- what is under a city

# The street under the street: the way the avenues go, eleven metres down, from the gallery of the second city
# out to nearly the edge. Whoever goes through the paving lands here, on columns and lamplight, and follows
# the light in the floor to a door back up, or in to the clockwork.
const CROFT_OUT := 152.0
func _croft(frame: Transform3D, city: Dictionary, index: int) -> void:
	var node := Node3D.new()
	node.transform = frame
	node.set_meta("whole", true)
	add_child(node)
	var c: Array = parts._colours(city)
	var stone: Material = parts._stone(Color(0.62, 0.56, 0.5).lerp(c[3], 0.35), ["old_stone_wall", "castle_brick_07", "dark_rock"][index % 3], 0.2, 0.25)
	var fold := int(city.fold)
	var sector := TAU / fold
	var blocks: Array = world.plan.blocks.filter(func(b): return b.city == city.id)
	var back := frame.affine_inverse()
	# Ways up from below that come through here keep their hole.
	var through: Array = []
	for route in world.plan.routes:
		for step in route.steps:
			var at: Vector3 = back * step.at
			if absf(at.y - HALL) < 7.0 and Vector2(at.x, at.z).length() < CROFT_OUT + 6.0: through.append([Vector2(at.x, at.z), float(step.half) + 3.5])
	var open := func(p: Vector3) -> bool:
		for k in blocks.size():
			var local := Basis(Vector3.UP, -k * sector) * p - Vector3(0, 0, Lotus.RING)
			if maxf(absf(local.x), absf(local.z)) < float(blocks[k].half) + 1.0: return false
		return not through.any(func(t): return t[0].distance_to(Vector2(p.x, p.z)) < t[1])
	var at := func(a: float, r: float, y: float) -> Vector3: return Vector3(sin(a) * r, HALL + y, cos(a) * r)
	# It goes from under you as the one above does, though not at the same time; and so does the lace beneath it.
	var tiles := {}
	var lace := {}
	for q in range(-59, 60):
		for r in range(-81, 82):
			var p := place(Vector2i(q, r))
			var far := p.length()
			if far > CROFT_OUT or far < 31.4: continue
			var here := Vector3(p.x, 0, p.y)
			var off := fposmod(atan2(p.x, p.y), sector) - sector * 0.5
			if far > 34.0 and open.call(here): tiles[Vector2i(q, r)] = p
			# Down here only the ways in to the middle, and one round.
			if absf(sin(off) * far) < 7.5 or absf(far - 96.0) < 6.0:
				if not through.any(func(t): return t[0].distance_to(p) < t[1]): lace[Vector2i(q, r)] = p
	var beds := ["rectangular_paving", "hexagonal_concrete_paving", "herringbone_pavement"]
	for half_ in fold:
		var some := {}
		var few := {}
		for cell in tiles: if int(fposmod(atan2(tiles[cell].x, tiles[cell].y), TAU) / TAU * fold) == half_: some[cell] = tiles[cell]
		for cell in lace: if int(fposmod(atan2(lace[cell].x, lace[cell].y), TAU) / TAU * fold) == half_: few[cell] = lace[cell]
		if not some.is_empty(): _lay(frame * Transform3D(Basis(), Vector3(0, HALL, 0)), some, BELOW, city, index, "croft", 1311.0, beds[index % 3])
		if not few.is_empty(): _lay(frame * Transform3D(Basis(), Vector3(0, DEEP, 0)), few, LACE[index % 2], city, index, "lace", 37.0, beds[(index + 1) % 3])
	var body := StaticBody3D.new()
	body.set_meta("slick", true)
	node.add_child(body)
	var tall := absf(HALL) - 0.3
	var post := CylinderShape3D.new()
	post.radius = 0.75
	post.height = tall
	var bags := {"column": [], "foot": [], "beam": [], "chain": [], "lamp": []}
	var light: Color = [Color(1.0, 0.72, 0.42), Color(0.55, 0.95, 0.80), Color(1.0, 0.62, 0.35), Color(0.75, 0.62, 1.0), Color(1.0, 0.50, 0.30), Color(0.60, 0.80, 1.0)][index % 6]
	for k in fold:
		var angle := (k + 0.5) * sector
		var turn := Basis(Vector3.UP, angle)
		var n := 0
		var r := 44.0
		while r < CROFT_OUT - 3.0:
			var middle: Vector3 = at.call(angle, r, 0.0)
			var held := true
			for s in [-1.0, 1.0]:
				var foot: Vector3 = middle + turn * Vector3(s * 8.6, 0, 0)
				if not open.call(foot):
					held = false
					continue
				bags.column.append(Transform3D(Basis.from_scale(Vector3(1.2, tall, 1.2)), foot + Vector3(0, tall * 0.5, 0)))
				for y in [0.35, tall - 0.4]: bags.foot.append(Transform3D(turn * Basis.from_scale(Vector3(2.1, 0.7, 2.1)), foot + Vector3(0, y, 0)))
				var hull := CollisionShape3D.new()
				hull.shape = post
				hull.position = foot + Vector3(0, tall * 0.5, 0)
				body.add_child(hull)
			if held and open.call(middle):
				# A rib from one to the other, in five straight pieces, and a lamp under the middle of it.
				for j in 5:
					var a0 := PI * j / 5.0
					var a1 := PI * (j + 1) / 5.0
					var from := Vector3(cos(a0) * 8.6, sin(a0) * 3.6, 0)
					var to := Vector3(cos(a1) * 8.6, sin(a1) * 3.6, 0)
					bags.beam.append(Transform3D(turn * Basis(Vector3.BACK, (to - from).angle_to(Vector3.LEFT) * signf(from.y - to.y)) * Basis.from_scale(Vector3(from.distance_to(to) + 0.25, 0.7, 0.9)), middle + Vector3(0, 6.9, 0) + turn * (from + to) * 0.5))
				bags.chain.append(Transform3D(Basis.from_scale(Vector3(0.05, 4.4, 0.05)), middle + Vector3(0, 8.0, 0)))
				bags.lamp.append(Transform3D(Basis.from_scale(Vector3.ONE * 1.1), middle + Vector3(0, 5.6, 0)))
				if n % 3 == 1:
					var glow := OmniLight3D.new()
					glow.light_color = light
					glow.light_energy = 2.2
					glow.omni_range = 21.0
					glow.distance_fade_enabled = true
					glow.distance_fade_begin = 55.0
					glow.distance_fade_length = 20.0
					glow.position = middle + Vector3(0, 5.4, 0)
					node.add_child(glow)
				if n in [3, 8]: crofts.append(frame * (middle + turn * Vector3(4.6, 0.05, 2.0)))
			n += 1
			r += 8.5
		# At the end of every other one, a door up into the daylight.
		var end_: Vector3 = at.call(angle, 146.5, 2.5)
		if k % 2 == 0 and open.call(end_):
			var inward := Vector3(-sin(angle), 0, -cos(angle))
			var made: Gates.Gate = gates.gate(frame * Gates.facing(end_, inward), Vector2(1.6, 2.4), Gates.ARCH)
			var side := out_side(angle) * (2.6 if k % 2 else -2.6)
			var up := Gates.Gate.new()
			up.half = Vector2(1.6, 2.4)
			up.frame = frame * Gates.facing(Vector3(sin(angle) * 137.0, 2.5, cos(angle) * 137.0) + side, inward)
			made.to = up
			made.through = _landed
	var shapes := {"column": world._shared(["croft column"], func():
		var made := CylinderMesh.new()
		made.top_radius = 0.5
		made.bottom_radius = 0.62
		made.height = 1.0
		made.radial_segments = 14
		made.rings = 1
		return made), "lamp": world._shared(["croft lamp"], func():
		var made := SphereMesh.new()
		made.radius = 0.5
		made.height = 1.2
		made.radial_segments = 14
		made.rings = 7
		return made)}
	for key in bags:
		if bags[key].is_empty(): continue
		var set_ := MultiMesh.new()
		set_.transform_format = MultiMesh.TRANSFORM_3D
		set_.mesh = shapes.get(key, world.box_mesh(Vector3.ONE))
		set_.instance_count = bags[key].size()
		for i in bags[key].size(): set_.set_instance_transform(i, bags[key][i])
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = set_
		drawn.material_override = parts._glow(light) if key == "lamp" else (parts._rust() if key == "chain" else stone)
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drawn.visibility_range_end = 260.0
		node.add_child(drawn)
	world.wear(node)

static func out_side(angle: float) -> Vector3: return Vector3(sin(angle), 0, cos(angle)).cross(Vector3.UP)

# What holds the second city: a gallery round its top storey, a crypt for its floor, and a ramp up the middle.
func _under(frame: Transform3D, city: Dictionary, index: int) -> void:
	var node := Node3D.new()
	node.transform = frame
	node.set_meta("whole", true)
	add_child(node)
	var c: Array = parts._colours(city)
	var stone: Material = parts._stone(Color(0.62, 0.56, 0.5).lerp(c[3], 0.35), ["old_stone_wall", "castle_brick_07", "dark_rock"][index % 3], 0.2, 0.25)
	var paved: Material = parts._stone(Color(0.6, 0.55, 0.5).lerp(c[2], 0.3), ["rectangular_paving", "hexagonal_concrete_paving", "herringbone_pavement"][index % 3], 0.22, 0.3)
	var iron: Material = parts._rust()
	# The gallery round the hall, the island in the middle of it, and the crypt.
	_ring(node, HALL, HALL_OUT, 33.2, 1.5, paved, stone)
	_drum(node, Vector3(0, CRYPT, 0), 30.0, 1.4, paved)
	for k in 3: _drum(node, Vector3(0, CRYPT - 1.4 - k * 0.9, 0), 26.0 - k * 7.0, 0.9, stone, false)
	_ramp(node, paved, stone, iron)
	for k in 12:
		var angle := TAU * (k + 0.5) / 12.0
		var out := Vector3(sin(angle), 0, cos(angle))
		# Columns between the floors, with a band of iron at each end.
		_column(node, out * 31.6 + Vector3(0, HALL * 0.5 - 0.4, 0), 0.95, absf(HALL) - 0.9, stone, iron)
		_column(node, out * 28.6 + Vector3(0, (HALL + CRYPT) * 0.5 - 0.8, 0), 1.15, HALL - CRYPT - 1.5, stone, iron)
		# A low wall between them on the crypt, a gap every third.
		if k % 3 != 0: parts._block(node, out.rotated(Vector3.UP, PI / 12.0) * 29.0 + Vector3(0, CRYPT + 0.6, 0), Vector3(12.0, 1.2, 0.7), stone, Vector3(0, angle + PI / 12.0, 0))
	# Bowls of fire, so it can be seen; every other city's burns the wrong colour.
	var flame: Color = [Color(1.0, 0.55, 0.18), Color(0.45, 0.9, 0.6), Color(1.0, 0.5, 0.2), Color(0.75, 0.35, 1.0), Color(1.0, 0.3, 0.12), Color(0.5, 0.7, 1.0)][index % 6]
	for level in [HALL, CRYPT]:
		for k in 6:
			var angle := TAU * k / 6.0 + 0.26
			var at := Vector3(sin(angle) * (30.6 if level == HALL else 23.5), level, cos(angle) * (30.6 if level == HALL else 23.5))
			_fire(node, at, flame)
		for k in 3:
			var lamp := OmniLight3D.new()
			lamp.light_color = flame.lerp(Color.WHITE, 0.25)
			lamp.light_energy = 2.4
			lamp.omni_range = 24.0
			lamp.omni_attenuation = 0.8
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 70.0
			lamp.distance_fade_length = 20.0
			lamp.position = Vector3(sin(TAU * k / 3.0) * 15.0, level + 6.0, cos(TAU * k / 3.0) * 15.0)
			node.add_child(lamp)
	_altar(node, index, stone, iron, flame)
	# Two doors on each level, back up into the square.
	for level in [HALL, CRYPT]:
		for k in 2:
			var angle := (k * 3 + 0.5) * TAU / 6.0
			var at := Vector3(sin(angle) * (31.6 if level == HALL else 25.5), level + 2.5, cos(angle) * (31.6 if level == HALL else 25.5))
			var made: Gates.Gate = gates.gate(frame * Gates.facing(at, Vector3(-at.x, 0, -at.z).normalized()), Vector2(1.6, 2.4), Gates.ARCH if level == HALL else Gates.KEY)
			var end := Gates.Gate.new()
			end.half = Vector2(1.6, 2.4)
			var a := (k * 3 + 0.5) * TAU / float(city.fold)
			var rim := Vector3(sin(a) * 32.4, 2.5, cos(a) * 32.4)
			end.frame = frame * Gates.facing(rim, Vector3(-rim.x, 0, -rim.z).normalized())
			made.to = end
			made.through = _landed
	var spots: Array = []
	for k in 10: spots.append(frame * Vector3(sin(k * 0.63) * (13.0 + 8.0 * (k % 2)), CRYPT + 0.05, cos(k * 0.63) * (13.0 + 8.0 * (k % 2))))
	world.wear(node)
	crypts.append({"at": frame * Vector3(0, CRYPT, 0), "city": index, "half": 30.0, "spots": spots, "wait": 0.0})

func _drum(node: Node3D, at: Vector3, r: float, thick: float, skin: Material, hard := true) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = thick
	mesh.radial_segments = 48
	mesh.rings = 1
	parts._mesh(node, at - Vector3(0, thick * 0.5, 0), mesh, skin)
	if not hard: return
	var body := StaticBody3D.new()
	body.set_meta("slick", true)
	var shape := CollisionShape3D.new()
	var hull := CylinderShape3D.new()
	hull.radius = r
	hull.height = thick
	shape.shape = hull
	body.position = at - Vector3(0, thick * 0.5, 0)
	body.add_child(shape)
	node.add_child(body)

func _ring(node: Node3D, y: float, from: float, to: float, thick: float, top: Material, side: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many := 72
	for k in many:
		var a0 := TAU * k / many
		var a1 := TAU * (k + 1) / many
		var p := func(a: float, r: float, h: float) -> Vector3: return Vector3(sin(a) * r, y + h, cos(a) * r)
		for face in [[p.call(a0, from, 0.0), p.call(a1, from, 0.0), p.call(a1, to, 0.0), p.call(a0, to, 0.0), Vector3.UP],
			[p.call(a0, from, -thick), p.call(a0, to, -thick), p.call(a1, to, -thick), p.call(a1, from, -thick), Vector3.DOWN],
			[p.call(a0, to, 0.0), p.call(a1, to, 0.0), p.call(a1, to, -thick), p.call(a0, to, -thick), Vector3(sin(a0), 0, cos(a0))],
			[p.call(a1, from, 0.0), p.call(a0, from, 0.0), p.call(a0, from, -thick), p.call(a1, from, -thick), -Vector3(sin(a0), 0, cos(a0))]]:
			for i in [0, 2, 1, 0, 3, 2]:
				tool.set_normal(face[4])
				tool.add_vertex(face[i])
	var mesh := tool.commit()
	parts._mesh(node, Vector3.ZERO, mesh, parts._both(top))
	var body := StaticBody3D.new()
	body.set_meta("slick", true)
	var shape := CollisionShape3D.new()
	var faces := ConcavePolygonShape3D.new()
	faces.backface_collision = true
	faces.set_faces(mesh.get_faces())
	shape.shape = faces
	body.add_child(shape)
	node.add_child(body)

# Up the middle of it all, round a drum of stone: from the crypt to the top storey, meeting each on the way.
const RAMP_IN := 2.9
const RAMP_OUT := 6.0
const RAMP_TURNS := 4.0
func _ramp(node: Node3D, top: Material, side: Material, iron: Material) -> void:
	var tall := HALL - CRYPT
	var core := CylinderMesh.new()
	core.top_radius = RAMP_IN
	core.bottom_radius = RAMP_IN
	core.height = tall - 7.5
	core.radial_segments = 40
	var y := HALL - core.height * 0.5
	parts._mesh(node, Vector3(0, y, 0), core, side)
	var body := StaticBody3D.new()
	body.set_meta("slick", true)
	var hull := CylinderShape3D.new()
	hull.radius = RAMP_IN
	hull.height = core.height
	var held := CollisionShape3D.new()
	held.shape = hull
	held.position.y = y
	body.add_child(held)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var many := int(RAMP_TURNS * 40)
	var p := func(k: int, r: float, h: float) -> Vector3:
		var a := TAU * RAMP_TURNS * k / many
		return Vector3(sin(a) * r, CRYPT + tall * minf(1.0, float(k) / many) + h, cos(a) * r)
	# At the top it goes on level most of the way round, for somewhere to arrive.
	var flat := func(k: int, r: float, h: float) -> Vector3:
		var a := TAU * k / 40.0
		return Vector3(sin(a) * r, HALL + h, cos(a) * r)
	for part in [[many, p], [18, flat]]:
		var at: Callable = part[1]
		for k in int(part[0]):
			for face in [[at.call(k, RAMP_IN, 0.0), at.call(k + 1, RAMP_IN, 0.0), at.call(k + 1, RAMP_OUT, 0.0), at.call(k, RAMP_OUT, 0.0)],
				[at.call(k, RAMP_IN, -0.4), at.call(k, RAMP_OUT, -0.4), at.call(k + 1, RAMP_OUT, -0.4), at.call(k + 1, RAMP_IN, -0.4)],
				[at.call(k, RAMP_OUT, 0.0), at.call(k + 1, RAMP_OUT, 0.0), at.call(k + 1, RAMP_OUT, -0.4), at.call(k, RAMP_OUT, -0.4)]]:
				for i in [0, 2, 1, 0, 3, 2]: tool.add_vertex(face[i])
	tool.generate_normals()
	var mesh := tool.commit()
	parts._mesh(node, Vector3.ZERO, mesh, parts._both(top))
	var faces := ConcavePolygonShape3D.new()
	faces.backface_collision = true
	faces.set_faces(mesh.get_faces())
	var way := CollisionShape3D.new()
	way.shape = faces
	body.add_child(way)
	node.add_child(body)
	# A post at every eighth of a turn, and a chain of small lights to follow.
	for k in range(4, many, 10):
		var foot: Vector3 = p.call(k, RAMP_OUT - 0.12, 0.0)
		parts._mesh(node, foot + Vector3(0, 0.5, 0), world.box_mesh(Vector3(0.09, 1.0, 0.09)), iron)
		parts._ball(node, foot + Vector3(0, 1.08, 0), 0.11, parts._glow(Color(1.0, 0.8, 0.5)))

func _column(node: Node3D, at: Vector3, r: float, tall: float, skin: Material, band: Material) -> void:
	var body: StaticBody3D = parts._block(node, at, Vector3(r * 1.6, tall, r * 1.6), null)
	var mesh := CylinderMesh.new()
	mesh.top_radius = r * 0.82
	mesh.bottom_radius = r
	mesh.height = tall
	mesh.radial_segments = 14
	parts._mesh(body, Vector3.ZERO, mesh, skin)
	for s in [-1.0, 1.0]:
		var ring := CylinderMesh.new()
		ring.top_radius = r * 1.3
		ring.bottom_radius = r * 1.3
		ring.height = 0.55
		ring.radial_segments = 14
		parts._mesh(body, Vector3(0, s * (tall * 0.5 - 0.27), 0), ring, band)

const FIRE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
uniform sampler2D rag : repeat_enable, filter_linear_mipmap;
void vertex() {
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	VERTEX = side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(MODEL_MATRIX[3].xyz + VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 q = vec2(UV.x * 0.5, UV.y * 0.45 + TIME * 0.55);
	float n = texture(rag, q).g * 0.6 + texture(rag, q * 2.3 + 0.3).g * 0.5;
	float x = abs(UV.x - 0.5) * 2.0;
	float body = (1.0 - smoothstep(0.0, 0.85 * sqrt(UV.y), x)) * smoothstep(0.0, 0.8, UV.y) * smoothstep(1.0, 0.86, UV.y);
	float f = smoothstep(0.25, 0.8, body * 1.25 - (1.0 - UV.y) * 0.45 + n - 0.42);
	ALBEDO = mix(tint * 0.8, vec3(1.0, 0.9, 0.7), smoothstep(0.55, 1.0, f)) * f;
	ALPHA = f;
}
"""
func _fire(node: Node3D, at: Vector3, tint: Color) -> void:
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.75
	bowl.bottom_radius = 0.3
	bowl.height = 0.5
	bowl.radial_segments = 14
	parts._block(node, at + Vector3(0, 0.7, 0), Vector3(0.4, 1.4, 0.4), parts._iron())
	parts._mesh(node, at + Vector3(0, 1.6, 0), bowl, parts._rust())
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.5, 2.3)
	sheet.center_offset = Vector3(0, 1.05, 0)
	var look: ShaderMaterial = world._shared(["weave fire", tint], func():
		var made: ShaderMaterial = parts._code("weave fire", FIRE)
		made.set_shader_parameter("tint", tint)
		made.set_shader_parameter("rag", load("res://art/surface/rock_face_a.jpg"))
		return made)
	parts._mesh(node, at + Vector3(0, 1.7, 0), sheet, look).visibility_range_end = 190.0

# What the crypt is for: a different thing in each.
func _altar(node: Node3D, index: int, stone: Material, iron: Material, flame: Color) -> void:
	var y := CRYPT
	for k in 3: _drum(node, Vector3(0, y + 0.35 * (k + 1), 0), 3.4 - k * 0.6, 0.36, stone)
	var bone: Material = parts._stone(Color(0.8, 0.74, 0.6), "painted_plaster_wall", 0.6, 0.35)
	match index % 3:
		0:   # tombs in two rows, one of them open
			for k in 8:
				var angle := TAU * (k + 0.5) / 8.0
				var at := Vector3(sin(angle) * 17.0, y + 0.55, cos(angle) * 17.0)
				parts._block(node, at, Vector3(1.6, 1.1, 3.2), stone, Vector3(0, angle, 0))
				parts._block(node, at + Vector3(0, 0.68, 0) + Basis(Vector3.UP, angle) * Vector3(0.9 if k == 3 else 0.0, 0, 0.3 if k == 3 else 0.0), Vector3(1.9, 0.26, 3.5), iron if k % 4 == 1 else stone, Vector3(0, angle + (0.3 if k == 3 else 0.0), 0))
		1:   # ribs of something that did not get out
			for k in 9:
				for s in [-1.0, 1.0]:
					var z := (k - 4) * 2.3
					var r := 5.4 - absf(k - 4) * 0.55
					for j in 5:
						var a0 := j * 0.30
						var a1 := (j + 1) * 0.30
						var p0 := Vector3(s * sin(a0 + 0.15) * r, y + 6.2 - (1.0 - cos(a0)) * r * 1.5, z + 12.0)
						var p1 := Vector3(s * sin(a1 + 0.15) * r, y + 6.2 - (1.0 - cos(a1)) * r * 1.5, z + 12.0)
						_bone(node, p0, p1, 0.42 - j * 0.05, bone)
			for k in 22: _bone(node, Vector3(0, y + 6.2 + 0.4 * sin(k * 0.4), k * 1.0 + 1.5), Vector3(0, y + 6.2 + 0.4 * sin((k + 1) * 0.4), k * 1.0 + 2.2), 0.62, bone)
		2:   # standing stones, leaning in to listen
			for k in 11:
				var angle := TAU * k / 11.0
				parts._block(node, Vector3(sin(angle) * 14.0, y + 2.3, cos(angle) * 14.0), Vector3(1.7, 5.0 + (k % 3), 0.9), stone, Vector3(-0.14, angle, 0.05 * ((k % 3) - 1)))
	# What they have been looking at.
	var idol := _holder(node, Transform3D(Basis(), Vector3(0, y + 1.4, 0)))
	_bone(idol, Vector3.ZERO, Vector3(0, 2.4, 0), 0.34, iron)
	var ball := SphereMesh.new()
	ball.radius = 0.8
	ball.height = 1.6
	parts._mesh(idol, Vector3(0, 3.1, 0), ball, parts._glow(flame.lightened(0.2)))
	for k in 3:
		var hoop := TorusMesh.new()
		hoop.inner_radius = 1.05 + k * 0.28
		hoop.outer_radius = 1.17 + k * 0.28
		var turning: MeshInstance3D = parts._mesh(idol, Vector3(0, 3.1, 0), hoop, parts._iron())
		turning.rotation = Vector3(k * 0.9, 0, k * 0.5)
		parts.spinners.append([turning, Vector3(0.3, 0.2, 1.0).normalized(), 0.5 + 0.3 * k])

func _holder(parent: Node3D, frame: Transform3D) -> Node3D:
	var made := Node3D.new()
	made.transform = frame
	parent.add_child(made)
	return made

func _bone(node: Node3D, a: Vector3, b: Vector3, r: float, skin: Material) -> void:
	var mesh: CylinderMesh = parts._once(["bone", r], func():
		var made := CylinderMesh.new()
		made.top_radius = r
		made.bottom_radius = r
		made.height = 1.0
		made.radial_segments = 9
		return made)
	var shown: MeshInstance3D = parts._mesh(node, (a + b) * 0.5, mesh, skin)
	var way := b - a
	var up := way.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	shown.transform.basis = Basis(side, up, side.cross(up)) * Basis.from_scale(Vector3(1, way.length() * 1.12, 1))

# ---------------------------------------------------------------- keeping them going

func update(delta: float, player: CharacterBody3D) -> void:
	var t := clock()
	var here := player.global_position
	var used := 0
	under = -1
	for f in floors:
		var at: Vector3 = f.back * here
		if absf(at.y) < 60.0 and Vector2(at.x, at.z).length() < 34.0 and f.name == "plaza" and at.y < -2.0: under = f.city
		if absf(at.y) > 330.0 or Vector2(at.x, at.z).length() > 330.0: continue
		if at.y < -70.0 and f.name != "plaza": continue
		var w := when(f.plan, t + f.shift)
		var soon := when(f.plan, t + f.shift + 0.9)
		f.look.set_shader_parameter("now", t + f.shift)
		f.look.set_shader_parameter("mode", Vector2i(w[0], w[1]))
		f.look.set_shader_parameter("blend", w[2])
		f.look.set_shader_parameter("mode_soon", Vector2i(soon[0], soon[1]))
		f.look.set_shader_parameter("blend_soon", soon[2])
		if at.y < -4.0 or at.y > 9.0: continue
		# It has all come together: go.
		if w[0] == WHOLE and at.y < 3.0 and absf(last_whole - t) > 5.0:
			last_whole = t
			game._play_cue_3d("grapple_attach", here)
			game._feedback("NOW", 0.8, 2)
		used = _under_foot(f, cell_at(Vector2(at.x + player.velocity.x * 0.03, at.z + player.velocity.z * 0.03)), 2, t, used)
	# And for whoever is after you: they are not let through the paving that you see under them.
	# Theirs are laid anew one tick in three, from YOURS on, and no stone twice: a crowd stands close together.
	turn_ += 1
	if turn_ % 3 == 0 or delta == 0.0:
		var theirs := YOURS
		laid.clear()
		for who in _others(here):
			for f in floors:
				var at: Vector3 = f.back * who
				if at.y > -2.0 and at.y < 5.0 and Vector2(at.x, at.z).length() < Lotus.LOOSE_TO + 4.0: theirs = _under_foot(f, cell_at(Vector2(at.x, at.z)), 1, t, theirs, true)
		for k in range(theirs, SOLID):
			if pool[k].position.y > -8000.0: pool[k].position = Vector3(0, -9000 - k * 5, 0)
	_mind(t, here)
	for k in range(used, YOURS):
		if pool[k].position.y > -8000.0: pool[k].position = Vector3(0, -9000 - k * 5, 0)
	town.update(player)
	for crypt in crypts:
		crypt.wait = maxf(0.0, crypt.wait - delta)

func _under_foot(f: Dictionary, middle: Vector2i, reach: int, t: float, used: int, once := false) -> int:
	for q in range(-reach, reach + 1):
		for r in range(maxi(-reach, -q - reach), mini(reach, -q + reach) + 1):
			var cell := middle + Vector2i(q, r)
			if used >= (SOLID if once else YOURS) or not f.cells.has(cell): continue
			if once:
				var key := Vector4i(cell.x, cell.y, f.city, hash(f.name))
				if laid.has(key): continue
				laid[key] = true
			var p: Vector2 = f.cells[cell]
			var open := open_at(f, p, t)
			if open > 0.45: continue
			(pool[used] as StaticBody3D).global_transform = f.frame * Transform3D(Basis(), Vector3(p.x, -0.05 - open - open * open * 2.2, p.y))
			var fate := fate_of(cell, f.city, f.name)
			if fate > 0: pool[used].set_meta("fate", fate - 1)
			elif pool[used].has_meta("fate"): pool[used].remove_meta("fate")
			used += 1
	return used

# The people of a city stand on the same paving as you. When theirs is about to go they walk to one that is
# going to stay a while; if it goes all the same, down they go.
var minded := 0
var turn_ := 0
var laid := {}                     # the stones somebody already stands on
func _mind(t: float, here: Vector3) -> void:
	if world.folk == null or world.folk.people.is_empty(): return
	var all: Array = world.folk.people
	for n in mini(12, all.size()):
		minded = (minded + 1) % all.size()
		var p = all[minded]
		if not p.alive or p.global_position.distance_to(here) > 110.0: continue
		if not p.has_meta("floor"): _find_floor(p)
		var f = p.get_meta("floor")
		if f.is_empty(): continue
		p.stood = true
		p.hurry = 3.4
		var at: Vector3 = f.back * (world.folk.global_transform * p.home)
		var cell := cell_at(Vector2(at.x, at.z))
		if f.cells.has(cell) and _stays(f, f.cells[cell], t, 4.5): continue
		var best := Vector2i.ZERO
		var near := INF
		for q in range(-6, 7):
			for r in range(maxi(-6, -q - 6), mini(6, -q + 6) + 1):
				var to := cell + Vector2i(q, r)
				if not f.cells.has(to) or taken.get([f.city, to], p) != p: continue
				var far: float = f.cells[to].distance_to(Vector2(at.x, at.z))
				if far < near and _stays(f, f.cells[to], t, 10.0):
					near = far
					best = to
		if near == INF: continue
		taken.erase([f.city, p.get_meta("tile", cell)])
		taken[[f.city, best]] = p
		p.set_meta("tile", best)
		var spot: Vector2 = f.cells[best]
		var home: Vector3 = world.folk.global_transform.affine_inverse() * (f.frame * Vector3(spot.x, -0.05, spot.y))
		p.strayed += p.home - home
		p.home = home

# Out of a door onto the streets: onto the nearest paving that will hold long enough to look about.
func _landed(_gate) -> void:
	var player: CharacterBody3D = game.player
	var t := clock()
	for f in floors:
		if f.name != "street": continue
		var at: Vector3 = f.back * player.global_position
		if absf(at.y) > 6.0 or Vector2(at.x, at.z).length() > Lotus.REACH: continue
		var here := Vector2(at.x, at.z)
		var best := Vector2.INF
		for q in range(-4, 5):
			for r in range(maxi(-4, -q - 4), mini(4, -q + 4) + 1):
				var cell := cell_at(here) + Vector2i(q, r)
				if not f.cells.has(cell): continue
				var p: Vector2 = f.cells[cell]
				if p.distance_to(here) < best.distance_to(here) and _stays(f, p, t, 4.0): best = p
		if best == Vector2.INF: continue
		player.global_position += f.frame.basis * Vector3(best.x - here.x, 0, best.y - here.y)
		update(0.0, player)
		return

var taken := {}                    # [city, tile] -> who has it
func _stays(f: Dictionary, p: Vector2, t: float, long: float) -> bool:
	for k in 6: if open_at(f, p, t + long * k / 5.0) > 0.02: return false
	return true

func _find_floor(p) -> void:
	p.set_meta("floor", {})
	var at: Vector3 = world.folk.global_transform * p.home
	for f in floors:
		if f.name != "street" and f.name != "plaza": continue
		var on: Vector3 = f.back * at
		if absf(on.y) < 1.5 and f.cells.has(cell_at(Vector2(on.x, on.z))):
			p.set_meta("floor", f)
			return

func _others(here: Vector3) -> Array:
	var out: Array = []
	for beast in world.beasts:
		if is_instance_valid(beast) and beast.alive and beast.global_position.distance_to(here) < 70.0: out.append(beast.global_position)
	if world.critters:
		for entry in world.critters.alive:
			if is_instance_valid(entry.node) and entry.node.position.distance_to(here) < 70.0: out.append(entry.node.position)
	if out.size() > 32:
		out.sort_custom(func(a, b): return a.distance_squared_to(here) < b.distance_squared_to(here))
		out.resize(32)
	return out

# What the paving is doing there: 1 a stone that stays for a while, 0 a hole or about to be one, -1 no loose paving.
func firm(at: Vector3) -> int:
	for f in floors:
		var on: Vector3 = f.back * at
		if absf(on.y) > 1.5: continue
		var cell := cell_at(Vector2(on.x, on.z))
		if f.cells.has(cell): return 1 if _stays(f, f.cells[cell], clock(), 4.0) else 0
	return -1

# The tiles take the biome with everything else.
const COATS := [Vector4(1, 1, 1, 0), Vector4(0.13, 0.17, 0.07, 0.8), Vector4(0.055, 0.05, 0.085, 0.80), Vector4(0.25, 0.29, 0.30, 0.55), Vector4(0.06, 0.08, 0.09, 0.7), Vector4(0.80, 0.86, 0.94, 0.88), Vector4(0.15, 0.085, 0.15, 0.82), Vector4(0.055, 0.060, 0.085, 0.82), Vector4(0.19, 0.17, 0.165, 0.9)]
# Never a colour the biome has already.
const ALARMS := [Color(1.0, 0.42, 0.06), Color(1.0, 0.32, 0.04), Color(1.0, 0.9, 0.2), Color(1.0, 0.08, 0.2), Color(1.0, 0.6, 0.1), Color(1.0, 0.25, 0.05), Color(0.3, 1.0, 0.7), Color(1.0, 0.85, 0.1), Color(0.35, 0.9, 1.0)]
func turn(kind: int) -> void:
	for f in floors:
		f.look.set_shader_parameter("coat", world.SkinWave.photo(kind))
		f.look.set_shader_parameter("coat_tint", COATS[kind])
		f.look.set_shader_parameter("alarm", ALARMS[kind])

# What lives in the crypt of the city you are under wakes when you come down.
func wake() -> void:
	if under < 0: return
	var crypt: Dictionary = crypts[under]
	if crypt.wait > 0.0 or game.player.global_position.y > crypt.at.y + 11.0: return
	crypt.wait = 150.0
	var kinds: Array = [["cultist", "skitter", "cultist"], ["mantis", "harvestman", "skitter"], ["cultist", "deathmoth", "cultist"], ["centipede", "mantis", "deathmoth"], ["cultist", "cultist", "harvestman", "cultist"], ["mantis", "centipede", "harvestman", "mantis"]][under % 6]
	for i in kinds.size():
		var free: Array = crypt.spots.filter(func(s): return s.distance_to(game.player.global_position) > 10.0)
		if free.is_empty(): return
		world.request_creature(kinds[i], free[(i * 3) % free.size()] + Vector3(0, 1.6, 0))
	if under in [2, 5]: world.request_creature("mantis", crypt.spots[7] + Vector3(0, 1.6, 0))
