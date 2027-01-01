extends Node3D
# A lotus city: one round district laid out as a mandala. A plaza with something impossible in the middle,
# avenues out of it, the pieces of the real levels set round it as its blocks, streets of new buildings
# between them all in one palette, and round the rim whole streets that curl up like petals, so from inside
# there is city in every direction and no edge. Under it hangs its reflection; round it lies mist.
# Everything is n-fold symmetrical: what makes it a place and not a heap.
# Local space: the ground is y 0, block k is out along angle k * TAU / n from +z, avenues run between.
# plan.gd uses the numbers here to keep routes out of the way.

const Dress := preload("res://dream/dress.gd")
const REACH := 174.0          # where the avenues end: the gates
const RING := 100.0           # the middle of the blocks
const PLAZA := 34.0
const PETAL := 156.0          # where the ground starts to curl
const CURL := 46.0            # how tightly
const SWEEP := 1.85           # and how far round, radians
const LANE := 6.0             # half an avenue

const LOOKS := [
	# The last hour before dark: terracotta, cream, a green like old copper.
	{"name": "THE LAST HOUR", "walls": ["b8603f", "e4c596", "8a3c34", "d99a5b", "3f7a72"], "roof": "5a2c26", "trim": "f3e2bd", "light": "ffc266", "leaf": ["c8542c", "e39a3a", "a83a2c"], "stone": ["8d6450", "d9b98c", "3f7a72"], "tex": "red_brick_plaster_patch_02"},
	# Under a moon that is not there: indigo, bone, moss.
	{"name": "THE DROWNED QUARTER", "walls": ["3b4a78", "cfd2c4", "2b3557", "6a86a0", "4f6b52"], "roof": "1f2742", "trim": "e6ead8", "light": "9fe8d8", "leaf": ["4f8f86", "7fb8a0", "39566e"], "stone": ["39456c", "a8b4ae", "4f8f86"], "tex": "painted_plaster_wall"},
	# A garden that won: ivory, jade, rose.
	{"name": "THE GARDEN THAT WON", "walls": ["efe6cf", "7fae86", "d8c9a4", "e2a3a0", "4e7d5d"], "roof": "3d6b4c", "trim": "fff6e0", "light": "ffe39a", "leaf": ["3f8a3c", "f09ab4", "7fbf4d"], "stone": ["cbbf9c", "5f9468", "e2a3a0"], "tex": "old_stone_wall"},
	# Noon for ever: apricot, coral, white, turquoise.
	{"name": "NOON FOR EVER", "walls": ["f0b27a", "e2725b", "f7ead2", "c9803f", "3fa7a3"], "roof": "a34e36", "trim": "fff4dc", "light": "ffd36b", "leaf": ["3fa77a", "e0b040", "3f8f8a"], "stone": ["e0a870", "f3e0bf", "3fa7a3"], "tex": "concrete_slab_wall"},
	# Sold out and still open: plum, magenta, cyan.
	{"name": "OPEN ALL NIGHT", "walls": ["4a2464", "8c2f7a", "2a1a48", "c04a86", "245a78"], "roof": "1c1030", "trim": "ff9ad8", "light": "ff5ac0", "leaf": ["ff6ab8", "8a5aff", "40d8e0"], "stone": ["3a2058", "a03a80", "2f9ab0"], "tex": "concrete_tile_facade"},
	# Midnight, properly dressed: navy, gold, white.
	{"name": "MIDNIGHT, PROPERLY DRESSED", "walls": ["1c2c58", "f0ead8", "14203f", "33508c", "c89a3c"], "roof": "0e1730", "trim": "e8bc58", "light": "ffd98a", "leaf": ["f4f0ff", "a8b8f0", "e8bc58"], "stone": ["22356a", "e0d6bc", "c89a3c"], "tex": "rectangular_facade_tiles"},
	# The one the wrong way up: ash, paper, one red.
	{"name": "THE UPSIDE DOWN", "walls": ["8f8c98", "dcd6d8", "5c5868", "b8b0bc", "b02c3c"], "roof": "3a3644", "trim": "f2ecec", "light": "fff0d8", "leaf": ["d8d0d8", "b02c3c", "a49cac"], "stone": ["6c6878", "c8c0c8", "b02c3c"], "tex": "concrete_slab_wall"},
]

var world
var entry: Dictionary
var fold := 6
var look: Dictionary
var dress
var rng := RandomNumberGenerator.new()
var towers: Array = []        # [transform, size, colour, custom]
var solid: StaticBody3D
var feet: Array = []           # [where a house stands, how far it reaches]
var turning: Array = []       # [node, axis, speed]

# Half the angle a petal takes up, this far along its curl (0 at the foot, 1 at the tip).
static func petal_half(n: int, t: float) -> float:
	return (PI / n) * 0.84 * sqrt(maxf(0.0, 1.0 - pow(clampf(t, 0.0, 1.0), 2.4)))

# Whether something this wide, in local space (y up, not flipped), is inside the city.
static func fills(n: int, at: Vector3, half: float) -> bool:
	if at.y < -36.0 or at.y > 74.0: return false
	var out := Vector2(at.x, at.z).length()
	if at.y < -5.0: return out < REACH * clampf(1.04 + (at.y + 5.0) / 46.0, 0.35, 1.0) + half
	if out < REACH - 1.6 + half: return true
	if out > PETAL + CURL + 4.0 + half: return false
	var t := asin(clampf((out - half - PETAL) / CURL, 0.0, 1.0)) / SWEEP
	var sector := TAU / n
	var off := absf(fposmod(atan2(at.x, at.z) + sector * 0.5, sector) - sector * 0.5)
	return off * out < petal_half(n, t) * out + half + 3.0

static func title(which: int) -> String: return LOOKS[which % LOOKS.size()].name

var hush := 0.0          # how far the one that hangs is greyed: it is background, and must not read as way on
func colour(key: String, i := 0) -> Color:
	var v = look[key]
	var c := v[posmod(i, v.size())] as String if v is Array else v as String
	var out := Color(c) if key == "light" else real(c, 0.42 if key == "leaf" else 0.34)
	var grey := out.get_luminance() * 0.72
	return out.lerp(Color(grey * 0.97, grey, grey * 1.06), hush)

# A colour as it is after thirty years outdoors: greyer, and a little darker.
static func real(c, how := 0.34) -> Color:
	var clean := Color(c)
	var l := clean.get_luminance()
	return clean.lerp(Color(l * 1.02, l, l * 0.96), how) * Color(0.94, 0.94, 0.94)

func out_at(angle: float, r: float, y := 0.0) -> Vector3: return Vector3(sin(angle) * r, y, cos(angle) * r)

func build(owner_world, it: Dictionary, pieces: Array) -> void:
	world = owner_world
	entry = it
	fold = int(it.fold)
	look = LOOKS[int(it.look)]
	rng.seed = hash([90417, "lotus", int(it.look)])
	dress = Dress.new()
	add_child(dress)
	dress.ready_for(world)
	dress.rng.seed = rng.seed
	solid = StaticBody3D.new()
	if it.flip: solid.set_meta("slick", true)
	add_child(solid)
	_fill(pieces)
	if not it.flip: entry.loose = _loose(pieces)
	_ground(pieces)
	_petals()
	if it.flip: _back()
	else: _beneath()
	_avenues()
	_heart()
	_raise()
	dress._close()
	if not it.flip: _mist()

func _process(delta: float) -> void:
	for t in turning: (t[0] as Node3D).rotate_object_local(t[1], delta * t[2])

# ---------------------------------------------------------------- the ground

const FLOOR := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D slab : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slab_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D small : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D small_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tar : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 a : source_color;
uniform vec3 b : source_color;
uniform vec3 c : source_color;
uniform vec3 trim : source_color;
uniform vec3 light : source_color;
uniform float n = 6.0;
uniform sampler2D loose : filter_nearest, hint_default_black;   // which hexagons move, by their two numbers + 128
uniform float gone = 0.0;   // 1: the hexagons that move are left out (dream/weave.gd lays them)
varying vec2 polar;     // angle from +z, distance along the ground from the middle
void vertex() { polar = UV2; }
float line(float d, float w) { float f = fwidth(d) + 0.0001; return 1.0 - smoothstep(w, w + f * 1.5, abs(d)); }
bool moves(vec2 p) {
	vec2 h = vec2(p.x / 2.625, p.y / 3.031089 - p.x / 5.25);
	vec3 q = vec3(h, -h.x - h.y);
	vec3 s = floor(q + 0.5);
	vec3 d = abs(s - q);
	if (d.x > d.y && d.x > d.z) s.x = -s.y - s.z; else if (d.y > d.z) s.y = -s.x - s.z;
	return texelFetch(loose, ivec2(s.xy) + 128, 0).r > 0.5;
}
float grey(vec3 v) { return dot(v, vec3(0.3, 0.5, 0.2)); }
void fragment() {
	float r = polar.y;
	if (gone > 0.5 && r < 156.0 && moves(UV)) discard;
	float sector = 6.28318 / n;
	float w = abs(mod(polar.x + sector * 0.5, sector) - sector * 0.5) / (sector * 0.5);   // 0 at a block, 1 at an avenue
	float road = (1.0 - w) * sector * 0.5 * r;                 // metres from the middle of an avenue
	// Rings of petals, each ring turned half a petal from the last.
	float k = floor(r / 11.0);
	float many = n * (2.0 + min(k, 5.0));
	float turn = polar.x / 6.28318 * many + mod(k, 2.0) * 0.5;
	float u = fract(turn) * 2.0 - 1.0;
	float v = fract(r / 11.0);
	float leaf = (1.0 - v) * 1.02 - pow(abs(u), 1.6);
	float in_leaf = smoothstep(0.0, 0.02, leaf);
	float heart = smoothstep(0.42, 0.44, leaf);
	// Polished slabs in the petals, small setts between them.
	vec3 big = texture(slab, UV * 0.24).rgb;
	vec3 sett = texture(small, UV * 0.30).rgb;
	float g_big = 0.55 + 0.9 * grey(big);
	float g_sett = 0.35 + 1.25 * grey(sett);
	float broad = 0.88 + 0.24 * texture(slab, UV * 0.019).g;      // no two metres quite alike
	vec3 col = b * g_sett;
	// The stone's own colour as much as the tint: a mosaic, not a print.
	col = mix(col, sett * 0.9 * (0.4 + 0.6 * grey(b)), 0.4);
	vec3 own = big * 0.95;
	col = mix(col, mix(a * g_big, own * (0.35 + 0.8 * grey(a)), 0.4), in_leaf);
	col = mix(col, mix(c * g_big, own * (0.35 + 0.8 * grey(c)), 0.35), heart);
	// Dirt gathers in the hollows, and dries in patches.
	float grime = smoothstep(0.35, 0.75, texture(small, UV * 0.013 + 0.3).g + 0.25 * texture(slab, UV * 0.05).g - 0.1);
	col *= mix(1.0, 0.68, grime);
	vec3 bump = mix(texture(small_n, UV * 0.30).rgb, texture(slab_n, UV * 0.24).rgb, in_leaf);
	float gloss = mix(0.12, 0.42, in_leaf) + 0.08 * heart;
	// Brass let into the edges, with a vein up the middle of each petal.
	float brass = max(line(leaf, 0.028), line((v - 0.5) * 11.0 - 5.4, 0.10));
	brass = max(brass, line(leaf - 0.43, 0.014));
	float vein = line(u * 0.6, 0.008) * step(0.05, leaf) * step(leaf, 0.42);
	brass = max(brass, vein);
	float metal = 0.0;
	float glow = 0.0;
	if (r > 30.0) {
		float street = 1.0 - smoothstep(4.5, 4.55, road);
		vec3 t = texture(tar, UV * 0.17).rgb;
		vec3 asphalt = vec3(0.115, 0.11, 0.125) * (0.45 + 1.7 * grey(t));
		// Worn paler where the wheels go.
		asphalt *= 1.0 + 0.35 * exp(-pow(abs(road - 2.2) - 0.8, 2.0) * 5.0);
		col = mix(col, asphalt, street);
		bump = mix(bump, vec3(0.5, 0.5, 1.0), street);
		gloss = mix(gloss, 0.28, street);
		brass *= 1.0 - street;
		float kerb = line(road - 4.85, 0.24);
		col = mix(col, trim * 0.62 * g_big, kerb);
		float worn = 0.65 + 0.5 * grey(texture(tar, UV * 0.6).rgb);
		float paint = line(road, 0.07) * step(0.45, fract(r / 5.0));
		paint = max(paint, line(road - 4.1, 0.05));
		// Zebras where the street meets the plaza and half way out.
		float zebra = max(step(abs(r - 34.5), 1.6), step(abs(r - 128.0), 1.6)) * step(0.5, fract(road / 1.1)) * step(road, 4.0);
		paint = mix(paint, zebra, max(step(abs(r - 34.5), 1.9), step(abs(r - 128.0), 1.9)));
		col = mix(col, vec3(0.78, 0.75, 0.68) * worn, paint * street * 0.85);
		// Under each lamp, its light.
		float along = mod(r - 52.5 + 8.5, 17.0) - 8.5;
		glow += exp(-(along * along + pow(road - 6.9, 2.0)) * 0.06) * 0.20;
	}
	vec3 gold = vec3(0.36, 0.27, 0.15) * (0.6 + 0.8 * grey(big));
	col = mix(col, gold, brass);
	metal = brass * 0.15;
	gloss = mix(gloss, 0.72, brass);
	col *= broad;
	vec3 nt = bump * 2.0 - 1.0;
	float near = 1.0 - smoothstep(25.0, 110.0, length(VERTEX));
	vec3 ln = normalize(vec3(nt.x * near, 1.6, -nt.y * near));
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * ln, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	ALBEDO = col * 0.92;
	EMISSION = light * glow * (0.35 + col);
	METALLIC = metal;
	ROUGHNESS = 1.0 - gloss;
	SPECULAR = 0.55;
}
"""

func _floor_look() -> ShaderMaterial:
	return world._shared(["lotus floor", entry.look], func():
		var made := ShaderMaterial.new()
		made.shader = world._shared(["lotus floor code"], func():
			var code := Shader.new()
			code.code = FLOOR
			return code)
		var laid: Array = [["marble_tiles", "herringbone_pavement"], ["terrazzo_tiles", "rectangular_paving"], ["marble_tiles", "hexagonal_concrete_paving"], ["interior_tiles", "herringbone_pavement"], ["terrazzo_tiles", "hexagonal_concrete_paving"], ["marble_tiles", "rectangular_paving"], ["marble_tiles", "concrete_pavement"]][int(entry.look) % 7]
		for pair in [["slab", laid[0] + "_a"], ["slab_n", laid[0] + "_n"], ["small", laid[1] + "_a"], ["small_n", laid[1] + "_n"], ["tar", "worn_asphalt_a"]]: made.set_shader_parameter(pair[0], load("res://art/surface/%s.jpg" % pair[1]))
		for pair in [["a", colour("stone", 0)], ["b", colour("stone", 1)], ["c", colour("stone", 2)], ["trim", colour("trim")], ["light", colour("light")]]: made.set_shader_parameter(pair[0], pair[1])
		made.set_shader_parameter("n", float(fold))
		if not entry.flip:
			var map := Image.create(256, 256, false, Image.FORMAT_L8)
			for cell in world.weave_plaza(fold).keys() + entry.loose.keys(): map.set_pixel(cell.x + 128, cell.y + 128, Color.WHITE)
			made.set_shader_parameter("loose", ImageTexture.create_from_image(map))
			made.set_shader_parameter("gone", 1.0)
		return made)

func _in_block(at: Vector3, pieces: Array, more: float) -> bool:
	for k in pieces.size():
		var local := Basis(Vector3.UP, -TAU * k / fold) * at - Vector3(0, 0, RING)
		if maxf(absf(local.x), absf(local.z)) < float(pieces[k].half) + more: return true
	return false

# The paving that will not stay where it is (dream/weave.gd): all of it. Every street and square of a city is
# hexagons from the plaza out to the gates, and every one of them goes sooner or later. Only what lies wholly
# under a house or belongs to a block is left alone, since nobody can stand on it.
const SIDE := 1.75
const LOOSE_FROM := 30.6
const LOOSE_TO := REACH - 1.5
static func hex(cell: Vector2i) -> Vector2: return Vector2(SIDE * 1.5 * cell.x, SIDE * sqrt(3.0) * (cell.y + cell.x * 0.5))

func _loose(pieces: Array) -> Dictionary:
	var out := {}
	var sector := TAU / fold
	var held: Array = world.weave_keeps(fold)
	var housed := {}
	for f in feet:
		var middle: Vector2i = world.weave_cell(Vector2(f[0].x, f[0].z))
		var way: Basis = f[2].inverse()
		for q in range(-6, 7):
			for r in range(-6, 7):
				var p := hex(middle + Vector2i(q, r))
				var local: Vector3 = way * Vector3(p.x - f[0].x, 0, p.y - f[0].z)
				if absf(local.x) < f[3].x * 0.5 - SIDE and absf(local.z) < f[3].z * 0.5 - SIDE: housed[middle + Vector2i(q, r)] = true
	for q in range(-67, 68):
		for r in range(-92, 93):
			var cell := Vector2i(q, r)
			var p := hex(cell)
			var far := p.length()
			if far < LOOSE_FROM or far > LOOSE_TO or housed.has(cell): continue
			# Past the feet of the petals only the avenues go on.
			if far > PETAL - 2.0 and sin(sector * 0.5 - absf(fposmod(atan2(p.x, p.y) + sector * 0.5, sector) - sector * 0.5)) * far > 9.6: continue
			if _in_block(Vector3(p.x, 0, p.y), pieces, -1.2): continue
			if far < 36.0 and held.any(func(k): return Vector2(k.x - p.x, k.y - p.y).length() < k.z): continue
			out[cell] = p
	return out

static func _round_about(cells: Dictionary, reach: int) -> Dictionary:
	var out := {}
	for cell in cells:
		for q in range(-reach, reach + 1):
			for r in range(maxi(-reach, -q - reach), mini(reach, -q + reach) + 1): out[cell + Vector2i(q, r)] = true
	return out

# A disc, less the blocks (they bring their own ground, and some of it goes down a long way).
func _ground(pieces: Array) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := fold * 32
	var step := 4.0
	var rings := int(REACH / step)
	var edge := REACH / rings
	for r in rings:
		var r0 := r * edge
		var r1 := (r + 1) * edge
		for k in around:
			var a0 := TAU * k / around
			var a1 := TAU * (k + 1) / around
			var mid := (a0 + a1) * 0.5
			# Past the feet of the petals only the avenues go on.
			if r0 > PETAL - 1.0:
				var sector := TAU / fold
				var from_lane := (sector * 0.5 - absf(fposmod(mid + sector * 0.5, sector) - sector * 0.5)) * r0
				if from_lane > 11.0: continue
			var quad := [out_at(a0, r0), out_at(a1, r0), out_at(a1, r1), out_at(a0, r1)]
			if quad.all(func(p): return _in_block(p, pieces, -0.6)): continue
			for i in ([0, 1, 2, 0, 2, 3] if r > 0 else [0, 1, 2, 0, 2, 3]):
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(quad[i].x, quad[i].z))
				tool.set_uv2(Vector2([a0, a1, a1, a0][i], [r0, r0, r1, r1][i]))
				tool.add_vertex(quad[i] - Vector3(0, 0.05, 0))
	_sheet(tool.commit(), not entry.flip, pieces)

func _sheet(mesh: ArrayMesh, plaza := false, pieces: Array = []) -> void:
	var shown: MeshInstance3D = world.decoration(self, Vector3.ZERO, mesh, _floor_look())
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.skin.ground(shown, _floor_look().get_shader_parameter("loose"), Transform3D(Basis(Vector3.UP, entry.turn), entry.at).affine_inverse())
	var shape := CollisionShape3D.new()
	var faces := ConcavePolygonShape3D.new()
	faces.backface_collision = true
	var all := mesh.get_faces()
	if plaza:
		# The middle is stood on hexagon by hexagon, less those that move.
		var kept := PackedVector3Array()
		var rim := {}
		for cell in entry.loose:
			for way in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
				if not entry.loose.has(cell + way):
					rim[cell] = true
					break
		var beside := _round_about(rim, 2)
		beside.merge(entry.loose)
		for i in range(0, all.size(), 3):
			var gone := false
			for w in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5)]:
				var on: Vector3 = all[i] * w.x + all[i + 1] * w.y + all[i + 2] * w.z
				if beside.has(world.weave_cell(Vector2(on.x, on.z))):
					gone = true
					break
			if gone: continue
			if maxf(Vector2(all[i].x, all[i].z).length(), maxf(Vector2(all[i + 1].x, all[i + 1].z).length(), Vector2(all[i + 2].x, all[i + 2].z).length())) > 36.5: kept.append_array(all.slice(i, i + 3))
		kept.append_array(world.weave_ground(fold, entry.loose))
		for cell in _round_about(rim, 5):
			var p := hex(cell)
			if entry.loose.has(cell) or p.length() < 37.0 or p.length() > REACH or _in_block(Vector3(p.x, 0, p.y), pieces, -1.5): continue
			for k in 6:
				kept.append(Vector3(p.x, -0.05, p.y))
				for a in [k * PI / 3.0, (k + 1) * PI / 3.0]: kept.append(Vector3(p.x + cos(a) * SIDE, -0.05, p.y + sin(a) * SIDE))
		all = kept
	faces.set_faces(all)
	shape.shape = faces
	solid.add_child(shape)

# ---------------------------------------------------------------- buildings

# One shader draws every building: storeys, windows, a shop at the foot and a cornice, from its size.
const WALL := """
shader_type spatial;
render_mode shadows_disabled;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 trim : source_color;
uniform vec3 light : source_color;
uniform vec3 roof : source_color;
varying vec3 size;
varying vec3 p;
varying vec3 nn;
varying vec3 wall;
varying vec4 mark;      // seed, style, how lit, accent
varying vec3 eye;       // from the eye to here, along the building's own axes
void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	p = (VERTEX + vec3(0.0, 0.5, 0.0)) * size;
	nn = NORMAL;
	wall = COLOR.rgb;
	mark = INSTANCE_CUSTOM;
	vec3 to = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	eye = vec3(dot(to, MODEL_MATRIX[0].xyz / size.x), dot(to, MODEL_MATRIX[1].xyz / size.y), dot(to, MODEL_MATRIX[2].xyz / size.z));
}
float h(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float box(vec2 q, vec2 b) { vec2 d = abs(q) - b; return max(d.x, d.y); }
void fragment() {
	bool side = abs(nn.x) > 0.5;
	float across = side ? p.z : p.x;
	float wide = side ? size.z : size.x;
	vec2 uv = abs(nn.y) > 0.5 ? p.xz : vec2(across, -p.y);
	vec3 g = texture(grain, uv * 0.28 + mark.x).rgb;
	float tone = dot(g, vec3(0.333)) * 1.35 + 0.36;
	// Weather: broad stains, and streaks down from the top.
	float stain = texture(grain, uv * vec2(0.021, 0.013) + mark.x * 3.0).g;
	tone *= 0.74 + 0.46 * stain;
	vec3 col = mix(wall * tone, g * (0.35 + 0.9 * dot(wall, vec3(0.333))), 0.45);
	// Rain has run down it for years, and soot sits under every ledge.
	float run = texture(grain, vec2(uv.x * 0.35 + mark.x * 7.0, uv.y * 0.012)).g;
	col *= mix(1.0, 0.62 + 0.55 * run, 0.55);
	vec3 lit = vec3(0.0);
	float rough = 0.9;
	float metal = 0.0;
	float bumpy = 1.0;
	float away = length(eye);
	if (nn.y > 0.5) {
		vec2 e = size.xz * 0.5 - abs(p.xz);
		col = mix(roof * tone, trim * 0.8, step(min(e.x, e.y), 0.5));
	} else if (abs(nn.y) < 0.5) {
		// The eye's line, with x along this wall, y up it and z into it.
		vec3 ray = side ? vec3(eye.z, eye.y, -eye.x * sign(nn.x)) : vec3(eye.x, eye.y, -eye.z * sign(nn.z));
		ray /= max(ray.z, 0.02 * away);
		float bay = mark.y < 0.33 ? 2.3 : (mark.y < 0.66 ? 3.1 : 1.7);
		float floors = mark.y < 0.66 ? 3.3 : 2.8;
		float bays = max(1.0, floor((wide - 1.0) / bay));
		float bw = (wide - 1.0) / bays;
		float x = across / bw;
		if (mod(bays, 2.0) > 0.5) x += 0.5;
		float y = (p.y - 4.4) / floors;
		vec2 cell = vec2(floor(x), floor(y));
		vec2 q = vec2(fract(x) - 0.5, fract(y) - 0.5);
		vec2 m = q * vec2(bw, floors);                         // metres from the middle of the window
		float aa = fwidth(uv.y) * 0.9 + 0.01;
		col *= mix(0.62, 1.0, smoothstep(0.0, 9.0, p.y));
		if (p.y > 4.4 && p.y < size.y - 1.3 && abs(across) < wide * 0.5 - 0.5) {
			vec2 b = (mark.y < 0.33 ? vec2(0.25, 0.33) : (mark.y < 0.66 ? vec2(0.36, 0.27) : vec2(0.22, 0.38))) * vec2(bw, floors);
			float d = box(m, b);
			if (mark.y < 0.33 && m.y > b.y - b.x) d = length(m - vec2(0.0, b.y - b.x)) - b.x;   // round-headed
			// The wall is 25 cm thick: what you see past the edge of the hole is the side of it.
			vec2 set = m + ray.xy * 0.25;
			float ds = box(set, b);
			if (mark.y < 0.33 && set.y > b.y - b.x) ds = length(set - vec2(0.0, b.y - b.x)) - b.x;
			float hole = 1.0 - smoothstep(-aa, 0.0, d);
			float glass = hole * (1.0 - smoothstep(-0.07 - aa, -0.07, ds));
			// A string course along each storey, piers between the bays.
			float course = smoothstep(0.10, 0.09, abs(m.y + floors * 0.5 - 0.12));
			col = mix(col, trim * 0.7 * tone, course);
			col *= 1.0 - 0.35 * smoothstep(0.45, 0.0, floors * 0.5 - m.y) * (1.0 - course);
			float pier = step(0.44 * bw, abs(m.x));
			col *= 1.0 + 0.10 * pier;
			// Dressed stone round it, a keystone, a sill, and the shadow it throws.
			float frame = 1.0 - smoothstep(0.17, 0.17 + aa, d);
			col = mix(col, trim * (0.45 + 0.42 * tone), frame);
			float key = step(abs(m.x), 0.13) * step(b.y - 0.02, m.y) * step(m.y, b.y + 0.3);
			col = mix(col, trim * 0.85, key);
			float sill = step(abs(m.x), b.x + 0.24) * step(abs(m.y + b.y + 0.10), 0.09);
			float under = step(abs(m.x), b.x + 0.24) * smoothstep(0.45, 0.0, -m.y - b.y - 0.19) * step(m.y, -b.y - 0.19);
			col *= 1.0 - 0.45 * under;
			vec3 cheek = wall * tone * (m.y > 0.0 ? 0.28 : 0.42);
			col = mix(col, cheek, hole);
			float who = h(cell + mark.x * 91.0 + floor(nn.x * 2.0 + nn.z * 5.0));
			float on = step(1.0 - mark.z, who);
			// A room behind it, 2.4 m deep: whichever of its walls the line meets first.
			vec2 room = vec2(bw, floors) * 0.5;
			vec2 far = (sign(ray.xy) * room - m) / (abs(ray.xy) + 0.0001) * sign(ray.xy) * sign(ray.xy);
			far = abs((sign(ray.xy) * room - m) / (ray.xy + sign(ray.xy) * 0.0001 + 0.00001));
			float t = min(2.4, min(far.x, far.y));
			vec2 hit = m + ray.xy * t;
			float back = step(2.39, t);
			vec3 warm = mix(light, vec3(1.0, 0.84, 0.58), h(cell * 3.1 + mark.x));
			vec3 paper = 0.55 + 0.45 * cos(6.28 * (h(cell + 7.7 + mark.x) + vec3(0.0, 0.1, 0.2)));
			vec3 inside = warm * mix(vec3(0.8), paper, 0.55);
			inside *= mix(hit.y > 0.0 && far.y < far.x ? 0.95 : 0.5, 0.8, back);
			float lampy = exp(-dot(hit - vec2(0.0, room.y * 0.45), hit - vec2(0.0, room.y * 0.45)) * 0.9);
			inside *= 0.45 + 1.0 * lampy;
			// What is against the back wall: shelves, a picture, somebody.
			float pick = h(cell * 1.9 + 3.0);
			if (back > 0.5) {
				if (pick < 0.35) inside *= mix(1.0, 0.35, step(abs(hit.x - 0.3), 0.55) * step(hit.y, 0.35) * step(0.12, fract(hit.y * 2.6)));
				else if (pick < 0.6) inside = mix(inside, paper.bgr * 0.5, step(box(hit - vec2(-0.2, 0.25), vec2(0.42, 0.3)), 0.0));
				else if (pick < 0.75) inside *= 1.0 - 0.8 * smoothstep(0.03, 0.0, min(length(hit - vec2(0.1, 0.15)) - 0.19, max(abs(hit.x - 0.1) - 0.27, hit.y + 0.02)));
			}
			float drawn = step(0.72, h(cell * 1.7 + 4.0)) * step(abs(abs(set.x) - b.x * 0.8), b.x * 0.38);
			inside *= mix(1.0, 0.55 + 0.25 * sin(set.x * 34.0), drawn);
			vec3 sky = mix(vec3(0.05, 0.06, 0.10), light * 0.22 + vec3(0.07, 0.09, 0.14), clamp(0.5 - ray.y * 0.35 + 0.15 * sin(ray.x * 3.0 + cell.x), 0.0, 1.0));
			float bars = max(1.0 - smoothstep(0.03, 0.03 + aa, abs(set.x)), 1.0 - smoothstep(0.03, 0.03 + aa, abs(set.y - b.y * 0.2)));
			vec3 pane = mix(sky, inside * 0.35, on);
			pane = mix(pane, trim * 0.5, bars);
			col = mix(col, pane, glass);
			col = mix(col, trim * 0.8, sill * (1.0 - hole));
			lit = (inside * on * 0.75 + sky * 0.25) * glass * (1.0 - bars);
			rough = mix(rough, 0.15, glass);
			bumpy = 1.0 - max(hole, frame);
			// Every so often a balcony: a slab, and rails you can see the window through.
			if (mark.y >= 0.33 && mark.y < 0.66 && h(cell + mark.x * 13.0) > 0.55) {
				float slab = step(abs(m.x), b.x + 0.3) * step(abs(m.y + b.y - 0.02), 0.07);
				float rail = step(abs(m.x), b.x + 0.3) * step(-b.y, m.y) * step(m.y, -b.y + 0.95);
				float iron = max(step(0.72, fract(m.x * 6.0)), step(-b.y + 0.86, m.y)) * rail;
				col = mix(col, roof * 0.5, max(iron, slab));
				lit *= 1.0 - max(iron, slab);
			}
		} else if (p.y <= 4.4) {
			float s = across / 3.4 + 0.5;
			vec2 f = vec2((fract(s) - 0.5) * 3.4, p.y);
			float shop = h(vec2(floor(s), mark.x * 57.0));
			vec2 set = vec2(f.x, f.y) + ray.xy * 0.35;
			float hole = step(abs(f.x), 1.4) * step(0.55, f.y) * step(f.y, 2.9);
			float glass = hole * step(abs(set.x), 1.36) * step(0.6, set.y) * step(set.y, 2.86);
			vec3 accent = mix(light, 0.5 + 0.5 * cos(6.28 * (shop + vec3(0.0, 0.12, 0.25))), 0.45);
			// A shop with things on its shelves, and a floor to it.
			vec2 deep = f + ray.xy * 1.8;
			float shelf = step(0.14, fract(deep.y * 2.4));
			float goods = step(0.25, h(floor(vec2(deep.x * 9.0, deep.y * 2.4)))) * step(fract(deep.y * 2.4), 0.35 + 0.5 * h(floor(vec2(deep.x * 9.0, deep.y * 2.4)) + 3.0)) * shelf;
			vec3 ware = 0.5 + 0.5 * cos(6.28 * (h(floor(vec2(deep.x * 9.0, deep.y * 2.4)) + 9.0) + vec3(0.0, 0.15, 0.3)));
			vec3 inside = accent * (0.55 + 0.25 * shelf);
			ware = mix(ware, vec3(dot(ware, vec3(0.333))), 0.55) * (0.6 + 0.5 * sin(fract(deep.x * 9.0) * 3.14));
			inside = mix(inside * vec3(0.75, 0.68, 0.6), ware * 0.45, goods);
			inside *= 0.6 + 0.5 * smoothstep(0.4, 2.8, deep.y);
			float open = step(0.25, shop);
			col = mix(trim * 0.5 * tone, col * 0.7, step(0.45, f.y) * step(1.5, abs(f.x)));
			col = mix(col, mix(roof * 0.5, vec3(0.03), hole), hole);
			float shutter = 0.55 + 0.45 * step(0.3, fract(f.y * 5.0));
			col = mix(col, mix(roof * shutter, inside * 0.4, open), glass);
			lit = inside * open * glass * 0.6;
			float mullion = step(abs(abs(f.x) - 0.48), 0.035) * hole;
			col = mix(col, trim * 0.45, mullion);
			lit *= 1.0 - mullion;
			rough = mix(rough, 0.15, glass * open);
			// The board over it, and a canvas awning: one faded colour, seamed, sagging and rained on.
			float drop = 3.02 + 0.035 * sin(f.x * 2.1 + shop * 20.0) + 0.012 * sin(f.x * 17.0);
			float blind = step(abs(f.x), 1.58) * step(drop, p.y) * step(p.y, 3.72) * step(0.22, fract(shop * 7.7));
			float pick = fract(shop * 13.3);
			vec3 cloth = pick < 0.3 ? vec3(0.17, 0.21, 0.18) : (pick < 0.55 ? vec3(0.30, 0.13, 0.11) : (pick < 0.8 ? vec3(0.42, 0.38, 0.31) : vec3(0.14, 0.17, 0.23)));
			vec3 worn_ = texture(grain, vec2(f.x * 0.5 + shop * 9.0, p.y * 0.35)).rgb;
			cloth *= 0.55 + 0.9 * worn_.g;
			cloth *= mix(1.0, 0.66, step(p.y, 3.2));                                     // the flap hangs, the rest catches the sky
			cloth *= 1.0 - 0.35 * smoothstep(0.025, 0.0, abs(p.y - 3.2));
			cloth *= 1.0 - 0.22 * smoothstep(0.03, 0.0, abs(fract(f.x / 0.79) - 0.5) * 0.79);
			cloth *= 0.8 + 0.35 * smoothstep(3.2, 3.72, p.y);
			col = mix(col, cloth, blind);
			col *= 1.0 - 0.55 * (1.0 - blind) * smoothstep(2.35, 3.05, p.y) * step(p.y, 3.1) * step(abs(f.x), 1.6);
			lit *= 1.0 - blind;
			float board = step(abs(f.x), 1.5) * step(3.76, p.y) * step(p.y, 4.12);
			col = mix(col, roof * 0.6, board);
			float word = step(abs(f.x), 0.4 + 0.7 * shop) * step(3.86, p.y) * step(p.y, 4.04) * step(0.35, h(floor(vec2(f.x * 9.0, shop * 40.0))));
			lit += light * word * board * open * 0.9;
			col = mix(col, trim * 0.78, step(4.18, p.y));
			bumpy = 1.0 - hole;
		} else if (p.y >= size.y - 1.3) {
			// Cornice: brackets, a shadow, a lip.
			float t = size.y - p.y;
			float teeth = step(0.5, fract(across * 1.1));
			col = mix(trim * 0.88, trim * 0.42, teeth * step(0.55, t) * step(t, 1.0));
			col *= t > 1.0 ? 0.7 : 1.0;
			bumpy = 0.0;
		}
		float corner = step(wide * 0.5 - abs(across), 0.45 + 0.22 * step(0.5, fract(p.y * 0.7)));
		float bed = smoothstep(0.03, 0.05, abs(fract(p.y * 1.4) - 0.5) * 0.7);
		col = mix(col, trim * 0.62 * tone * (0.7 + 0.3 * bed), corner * step(mark.y, 0.66) * step(4.4, p.y) * 0.8);
	}
	vec3 nt = texture(grain_n, uv * 0.28 + mark.x).rgb * 2.0 - 1.0;
	float near = (1.0 - smoothstep(20.0, 90.0, away)) * bumpy;
	vec3 along_ = side ? vec3(0.0, 0.0, 1.0) : (abs(nn.y) > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(1.0, 0.0, 0.0));
	vec3 up_ = abs(nn.y) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec3 tilt = (along_ * nt.x + up_ * nt.y) * near * 0.6;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(MODEL_MATRIX[0].xyz / size.x * tilt.x + MODEL_MATRIX[1].xyz / size.y * tilt.y + MODEL_MATRIX[2].xyz / size.z * tilt.z, 0.0)).xyz);
	ALBEDO = col;
	EMISSION = lit;
	ROUGHNESS = rough;
	METALLIC = metal;
}
"""

# at: the middle of its foot. basis: which way is up and which way it faces.
func tower(at: Vector3, basis: Basis, size: Vector3, tint: int, style: float, lit := 0.4, hard := true) -> void:
	towers.append([Transform3D(basis * Basis.from_scale(size), at + basis.y * size.y * 0.5), colour("walls", tint) * rng.randf_range(0.94, 1.06), Color(rng.randf(), style, lit, 0.0)])
	if hard:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		shape.transform = Transform3D(basis, at + basis.y * size.y * 0.5)
		solid.add_child(shape)

# What stands on a roof, by kind; the same on every one of a ring.
func crown(at: Vector3, basis: Basis, size: Vector3, kind: int) -> void:
	var top := at + basis.y * size.y
	var small := minf(size.x, size.z)
	var put := func(mesh: String, off: Vector3, s: Vector3, c: Color, lit := false): dress._put({"ball": "dome", "cone": "spire", "tube": "drum"}.get(mesh, mesh), Transform3D(basis * Basis.from_scale(s), top + basis * off), c, lit, true)
	match kind:
		0:   # a dome and its lantern
			put.call("tube", Vector3(0, 0.7, 0), Vector3(small * 0.72, 1.4, small * 0.72), colour("trim") * 0.9)
			put.call("ball", Vector3(0, 1.4, 0), Vector3(small * 0.7, small * 0.8, small * 0.7), colour("walls", 4))
			put.call("tube", Vector3(0, 1.4 + small * 0.42, 0), Vector3(0.7, 1.6, 0.7), colour("trim"))
			put.call("cone", Vector3(0, 2.7 + small * 0.42, 0), Vector3(0.7, 1.6, 0.7), colour("roof") * 0.7)
		1:   # a steep hat
			put.call("cone", Vector3(0, small * 0.55, 0), Vector3(small * 1.25, small * 1.1, small * 1.25), colour("roof") * 1.3)
			put.call("cone", Vector3(0, small * 1.16, 0), Vector3(0.4, 1.3, 0.4), colour("roof") * 0.6)
		2:   # a garden
			for k in 5:
				var a := TAU * k / 5.0
				put.call("leaf", Vector3(cos(a) * small * 0.28, 1.2, sin(a) * small * 0.28), Vector3(1.0, 0.9, 1.0) * small * 0.32, colour("leaf", k))
			put.call("box", Vector3(0, 0.25, 0), Vector3(size.x * 0.86, 0.5, size.z * 0.86), colour("trim") * 0.7)
		3:   # stepped back, twice
			put.call("box", Vector3(0, 1.5, 0), Vector3(size.x * 0.7, 3.0, size.z * 0.7), colour("walls", 1))
			put.call("box", Vector3(0, 4.0, 0), Vector3(size.x * 0.42, 2.2, size.z * 0.42), colour("walls", 0))
			put.call("cone", Vector3(0, 7.4, 0), Vector3(0.9, 4.8, 0.9), colour("trim"))
		4:   # a water tank on legs
			for x in [-1.0, 1.0]:
				for z in [-1.0, 1.0]: put.call("box", Vector3(x, 1.0, z), Vector3(0.18, 2.0, 0.18), colour("roof"))
			put.call("tube", Vector3(0, 3.2, 0), Vector3(3.2, 2.6, 3.2), colour("walls", 3) * 0.8)
			put.call("cone", Vector3(0, 5.1, 0), Vector3(3.6, 1.3, 3.6), colour("roof"))

func _free(at: Vector3, turn: float, w: float, d: float, pieces: Array) -> bool:
	var b := Basis(Vector3.UP, turn)
	for x in [-0.5, 0.0, 0.5]:
		for z in [-0.5, 0.0, 0.5]:
			var p := at + b * Vector3(x * w, 0, z * d)
			if _in_block(p, pieces, 1.2): return false
			var sector := TAU / fold
			var angle := atan2(p.x, p.z)
			var from_block := absf(fposmod(angle + sector * 0.5, sector) - sector * 0.5)
			if sin(sector * 0.5 - from_block) * Vector2(p.x, p.z).length() < LANE + 1.6: return false
	return true

# Worked out for one side of one block and mirrored, then repeated all round.
func _fill(pieces: Array) -> void:
	var sector := TAU / fold
	var placed: Array = []     # [r, angle, w, d, h, tint, style, crown]
	# The plaza's own ring: low, arcaded, a gap where each block's front door is.
	var tries: Array = []
	for r in [51.0, 57.0]:
		for off in [11.0, 13.0, 15.0, 17.0, 19.0]: tries.append([r, off / r, 13.0, 12.0, 12.0])
	# The wedges between the blocks, taller as they go out.
	for r in [80.0, 90.0, 101.0, 112.0, 123.0, 131.0]:
		for from_lane in [14.0, 17.0, 20.0, 24.0]:
			for w in [14.0, 10.0]: tries.append([r, sector * 0.5 - from_lane / r, w, w, 13.0 + r * 0.12])
	# The wall of the city: a terrace all the way round, highest behind the middle of a block.
	for k in 5:
		var off := (k + 0.5) * 13.2
		tries.append([146.0, off / 146.0, 12.6, 13.0, 21.0 - k * 1.7 + (2.5 if k % 2 else 0.0)])
	for t in tries:
		var r: float = t[0]
		var a: float = t[1]
		var ok := true
		for side in [-1.0, 1.0]:
			for k in fold:
				# Every copy must fit, or none is built: the pieces are not all one size.
				if not _free(out_at(k * sector + a * side, r), k * sector + a * side, t[2], t[3], pieces): ok = false
				if not ok: break
			if not ok: break
		if not ok: continue
		var here := out_at(a, r)
		if placed.any(func(o): return out_at(o[1], o[0]).distance_to(here) < (float(o[2]) + float(t[2])) * 0.54): continue
		placed.append([r, a, t[2], t[3], t[4], placed.size() * 2 + int(entry.look), fposmod(placed.size() * 0.37, 1.0), (placed.size() * 3 + int(entry.look)) % 5])
	for o in placed:
		for k in fold:
			for side in [-1.0, 1.0]:
				var angle: float = k * sector + float(o[1]) * side
				var size := Vector3(o[2], o[4], o[3])
				var b := Basis(Vector3.UP, angle)
				var at := out_at(angle, o[0])
				# The wall leans out a little, so the street opens to the sky.
				tower(at, b, size, o[5] + (k % 2), o[6], 0.42)
				feet.append([at, Vector2(o[2], o[3]).length() * 0.5, b, size])
				crown(at, b, size, o[7])

# ---------------------------------------------------------------- the petals

func _on_petal(k: int, s: float, across: float) -> Transform3D:
	# s: metres up the petal; across: metres from its middle.
	var phi := s / CURL
	var r := PETAL + CURL * sin(phi)
	var angle := TAU * k / fold + across / maxf(r, 1.0)
	var out := out_at(angle, 1.0)
	var up := (Vector3.UP * cos(phi) - out * sin(phi)).normalized()
	var along := (out * cos(phi) + Vector3.UP * sin(phi)).normalized()
	return Transform3D(Basis(up.cross(along), up, along), out * r + Vector3(0, CURL * (1.0 - cos(phi)), 0))

func _petals() -> void:
	var long := CURL * SWEEP
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var cols := 14
	for k in fold:
		for i in rows:
			for j in cols:
				var at: Array = []
				for c in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
					var t: float = float(c[0]) / rows
					var angle: float = petal_half(fold, t) * (float(c[1]) / cols * 2.0 - 1.0)
					var r := PETAL + CURL * sin(t * SWEEP)
					var place := _on_petal(k, t * long, angle * r)
					at.append([place.origin - Vector3(0, 0.05, 0), place.basis.y, Vector2(TAU * k / fold + angle, PETAL + t * long)])
				for q in [0, 1, 2, 0, 2, 3]:
					tool.set_normal(at[q][1])
					tool.set_uv(Vector2(sin(at[q][2].x), cos(at[q][2].x)) * at[q][2].y)
					tool.set_uv2(at[q][2])
					tool.add_vertex(at[q][0])
		# A lit edge, and one light at the tip.
		var before := [Vector3.INF, Vector3.INF]
		for i in 25:
			var t := i / 24.0
			var r := PETAL + CURL * sin(t * SWEEP)
			for side in 2:
				var place := _on_petal(k, t * long, petal_half(fold, t) * r * (1.0 if side else -1.0))
				if before[side] != Vector3.INF: dress.rod(before[side], place.origin, 0.42, colour("trim") * (1.0 if i % 8 == 0 else 0.7), i % 8 == 0, true)
				before[side] = place.origin
		var tip := _on_petal(k, long, 0.0)
		dress.lantern(tip.origin + tip.basis.y * 1.2, 1.9, colour("light"), true)
		# Its street goes on up it, both sides.
		for row in 6:
			var s := 9.0 + row * 13.0
			var room := petal_half(fold, s / long) * (PETAL + CURL * sin(s / CURL))
			var lanes := int((room - 4.0) / 12.5)
			for lane in lanes:
				for side in [-1.0, 1.0]:
					var place := _on_petal(k, s, side * (9.5 + lane * 12.5))
					var size := Vector3(10.0, 14.0 - row * 1.5 + 2.5 * float((lane + row) % 2), 9.0)
					tower(place.origin, place.basis, size, row + lane + int(entry.look), fposmod(0.2 + row * 0.33 + lane * 0.2, 1.0), 0.5)
					crown(place.origin, place.basis, size, [1, 2, 0, 1][(row + lane) % 4])
			for side in [-1.0, 1.0]: _tree(_on_petal(k, s + 5.5, side * 2.8), 4.2, row)
	_sheet(tool.commit())

# ---------------------------------------------------------------- under it

# Its reflection: a second city, upside down and shorter towards the rim, lit.
func _beneath() -> void:
	hush = 0.62
	var down := Basis(Vector3.RIGHT, PI)
	for ring in range(1, 7):      # inside these hang the halls: dream/weave.gd
		var r := 16.0 + ring * 24.0
		var many := fold * (1 + ring)
		for k in many:
			var angle := TAU * (k + 0.5 * (ring % 2)) / many
			var tall := lerpf(33.0, 9.0, ring / 6.0) * (1.0 if k % 2 else 0.78)
			var size := Vector3(11.0 - ring * 0.4, tall, 11.0 - ring * 0.4)
			# From under the lower street (dream/weave.gd), not from under this one.
			size.y *= 0.65
			tower(out_at(angle, r, -12.6), Basis(Vector3.UP, angle) * down, size, ring + k % 2, fposmod(ring * 0.31, 1.0), 0.55, ring > 4)
			crown(out_at(angle, r, -12.6), Basis(Vector3.UP, angle) * down, size, 1 if k % 2 else 0)
	hush = 0.0

# The back of the one that hangs: gardens on somebody's foundations.
func _back() -> void:
	var down := Basis(Vector3.RIGHT, PI)
	for ring in 4:
		for k in fold * (2 + ring):
			var angle := TAU * (k + 0.5) / (fold * (2 + ring))
			_tree(Transform3D(Basis(Vector3.UP, angle) * down, out_at(angle, 42.0 + ring * 36.0, -0.1)), 7.0 - ring * 0.7, ring + k)

# ---------------------------------------------------------------- the streets

func _tree(place: Transform3D, tall: float, which: int) -> void:
	var at := place.origin
	var up := place.basis.y
	# The earth it stands in stays with it when the paving goes.
	dress._put("rock", Transform3D(place.basis * Basis.from_scale(Vector3(1.9, 1.5, 1.9)), at - up * 0.42), Color(0.20, 0.15, 0.11), false, true)
	for k in 5:
		var a := TAU * k / 5.0 + which
		var out := place.basis * Vector3(cos(a), 0, sin(a))
		dress.rod(at + out * 0.45 - up * 0.7, at + out * 0.75 - up * (1.7 + 0.3 * (k % 3)), 0.09, Color(0.21, 0.16, 0.12), false, true)
	var bark := Color(0.25, 0.19, 0.15)
	var fork := at + up * tall * 0.42 + place.basis.x * sin(which * 2.1) * tall * 0.05
	dress.rod(at - up * 0.2, fork, tall * 0.062, bark, false, true)
	var leaf := colour("leaf", which)
	for k in 4:
		var a := TAU * k / 4.0 + which * 1.3
		var out := place.basis * Vector3(cos(a), 0, sin(a))
		var end := at + up * tall * (0.68 + 0.07 * ((k + which) % 3)) + out * tall * 0.23
		dress.rod(fork, end, tall * 0.03, bark, false, true)
		dress._put("leaf", Transform3D(place.basis * Basis(Vector3.UP, a) * Basis.from_scale(Vector3(1.0, 0.8, 1.0) * tall * (0.56 + 0.05 * ((k * 2 + which) % 3))), end), leaf * (0.86 + 0.08 * float(k % 3)), false, true)
	dress._put("leaf", Transform3D(place.basis * Basis(Vector3.UP, which * 0.7) * Basis.from_scale(Vector3(1.0, 0.85, 1.0) * tall * 0.66), at + up * tall * 0.93), leaf * 1.1, false, true)

func _avenues() -> void:
	var sector := TAU / fold
	for k in fold:
		var angle := (k + 0.5) * sector
		var b := Basis(Vector3.UP, angle)
		var n := 0
		var r := 44.0
		while r < REACH - 5.0:
			for side in [-1.0, 1.0]:
				var foot := out_at(angle, r) + b * Vector3(side * 6.9, 0, 0)
				if n % 2 == 0: _tree(Transform3D(b, foot), 6.4, n / 2)
				else:
					# An iron post with an arm out over the road, and a lantern hung off it.
					var iron := Color(0.15, 0.15, 0.15)
					var over := b * Vector3(-side, 0, 0)
					var top := foot + Vector3(0, 6.1, 0)
					dress.rod(foot, foot + Vector3(0, 1.1, 0), 0.26, iron, false, true)
					dress.put("tube", foot - Vector3(0, 0.62, 0), Vector3(0.8, 1.1, 0.8), Color(0.33, 0.31, 0.29), 0.0, false, true)
					dress.rod(foot, top, 0.14, iron, false, true)
					dress.put("tube", foot + Vector3(0, 0.1, 0), Vector3(0.55, 0.24, 0.55), iron, 0.0, false, true)
					dress.put("tube", foot + Vector3(0, 1.12, 0), Vector3(0.36, 0.09, 0.36), iron, 0.0, false, true)
					dress.put("cone", top + Vector3(0, 0.14, 0), Vector3(0.24, 0.32, 0.24), iron, 0.0, false, true)
					dress.rod(top - Vector3(0, 0.2, 0), top - Vector3(0, 0.1, 0) + over * 1.35, 0.08, iron, false, true)
					dress.rod(top - Vector3(0, 0.95, 0), top - Vector3(0, 0.16, 0) + over * 0.85, 0.055, iron, false, true)
					dress.lantern(top + over * 1.25 - Vector3(0, 0.72, 0), 0.72, colour("light"), true)
			if n % 2 == 1:
				# Lights across the street from lamp to lamp.
				var from := out_at(angle, r, 5.3) + b * Vector3(-6.9, 0, 0)
				var to := out_at(angle, r, 5.3) + b * Vector3(6.9, 0, 0)
				for j in 6:      # the wire they hang on
					var t0 := j / 6.0
					var t1 := (j + 1) / 6.0
					dress.rod(from.lerp(to, t0) - Vector3(0, sin(t0 * PI) * 1.1 - 0.12, 0), from.lerp(to, t1) - Vector3(0, sin(t1 * PI) * 1.1 - 0.12, 0), 0.025, Color(0.1, 0.1, 0.1), false, true)
				for j in 9:
					var t := (j + 0.5) / 9.0
					dress.put("ball", from.lerp(to, t) - Vector3(0, sin(t * PI) * 1.1, 0), Vector3.ONE * 0.19, colour("light") if j % 2 else colour("trim"), 0.0, true)
			n += 1
			r += 8.5
		# The gate at the end: two posts and an arch.
		for side in [-1.0, 1.0]:
			var foot := out_at(angle, REACH - 3.0) + b * Vector3(side * 7.6, 0, 0)
			dress.put("box", foot + Vector3(0, 5.0, 0), Vector3(1.8, 10.0, 1.8), colour("walls", 1), angle, false, true)
			dress.lantern(foot + Vector3(0, 11.2, 0), 1.8, colour("light"), true)
		for j in 14:
			var a0 := PI * j / 14.0
			var a1 := PI * (j + 1) / 14.0
			var mid := out_at(angle, REACH - 3.0, 9.4)
			dress.rod(mid + b * Vector3(cos(a0) * 7.6, sin(a0) * 6.0, 0), mid + b * Vector3(cos(a1) * 7.6, sin(a1) * 6.0, 0), 0.8, colour("trim"), j % 2 == 0, true)

# ---------------------------------------------------------------- the middle of it

func _spin(at: Vector3, axis: Vector3, speed: float) -> Node3D:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	turning.append([node, axis, speed])
	return node

func _hoop(parent: Node3D, radius: float, thick: float, material: Material, turn := Vector3.ZERO) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - thick
	ring.outer_radius = radius
	ring.rings = 56
	ring.ring_segments = 8
	world.decoration(parent, Vector3.ZERO, ring, material).rotation = turn

func _heart() -> void:
	# Water round it, with steps down, and four ways over.
	for step in 3:
		var tread := CylinderMesh.new()
		tread.top_radius = 13.0 - step * 1.5
		tread.bottom_radius = tread.top_radius
		tread.height = 0.34
		tread.radial_segments = 72
		world.decoration(self, Vector3(0, 0.15 + step * 0.3, 0), tread, world._shared(["lotus tread", entry.look], func():
			var made := StandardMaterial3D.new()
			made.albedo_color = colour("stone", 1) * 1.5
			made.albedo_texture = load("res://art/surface/marble_tiles_a.jpg")
			made.normal_enabled = true
			made.normal_texture = load("res://art/surface/marble_tiles_n.jpg")
			made.roughness = 0.45
			made.uv1_triplanar = true
			made.uv1_world_triplanar = true
			made.uv1_scale = Vector3.ONE * 0.3
			return made))
	var base := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = 10.0
	drum.height = 1.0
	base.shape = drum
	base.position.y = 0.45
	solid.add_child(base)
	var stone: Material = world.matte_of(colour("walls", 1))
	var gold: Material = world.parts_iron()
	var shine: Material = world.glow_of(colour("light"))
	var top := Vector3(0, 1.0, 0)
	match int(entry.look):
		0:   # an hourglass as tall as a church, and the sand goes up
			_hourglass(gold, stone)
		1:   # a whirlpool stood on end, and a bell in it
			for k in 9: _hoop(_spin(top + Vector3(0, 15, 0), Vector3(0.3, 1, 0.1 * k).normalized(), 0.1 + k * 0.035), 14.0 - k * 1.4, 0.5, shine if k % 3 == 0 else gold, Vector3(k * 0.35, 0, k * 0.2))
			for j in 6: dress.put("tube", Vector3(0, 16.5 - j * 0.8, 0), Vector3(1.6 + j * 0.55, 0.85, 1.6 + j * 0.55), colour("trim"), 0.0, false, true)
		2:   # the tree
			var lean := Vector3.ZERO
			for j in 9:
				var next := lean + Vector3(sin(j * 0.9) * 1.1, 2.6, cos(j * 0.8) * 1.1)
				dress.rod(top + lean, top + next, 4.6 - j * 0.38, Color(0.36, 0.24, 0.18), false, true)
				lean = next
			for ring in 4:
				for k in 9 - ring:
					var a := TAU * k / (9 - ring) + ring * 0.4
					var at := top + lean + out_at(a, 13.0 - ring * 3.4, -6.0 + ring * 3.4)
					dress.rod(top + lean * 0.75, at, 0.7, Color(0.36, 0.24, 0.18), false, true)
					dress.put("leaf", at, Vector3(8.2, 5.4, 8.2) * (1.0 - ring * 0.08), colour("leaf", ring + k % 2), a, false, true)
					dress.rod(at, at - Vector3(0, 5.5 + (k % 3), 0), 0.07, colour("trim"), false, true)
					dress.lantern(at - Vector3(0, 5.9 + (k % 3), 0), 0.9, colour("light"), true)
		3:   # a sun that came down to have a look
			var sun := _spin(top + Vector3(0, 16, 0), Vector3.UP, 0.12)
			var ball := SphereMesh.new()
			ball.radius = 6.0
			ball.height = 12.0
			world.decoration(sun, Vector3.ZERO, ball, _look_of("lotus star", STAR))
			for k in 4: _hoop(_spin(top + Vector3(0, 16, 0), Vector3(1.0 - k * 0.3, 0.4, 0.25 * k).normalized(), 0.12 + 0.06 * k), 8.4 + k * 0.9, 0.34, world.parts_iron(), Vector3(k * 0.8, 0, k * 0.5))
			dress.put("cone", top + Vector3(0, 4.0, 0), Vector3(6, 9, 6), colour("walls", 4), 0.0, false, true)
		4:   # the eye the whole street is looking at
			var eye := _spin(top + Vector3(0, 17, 0), Vector3.UP, 0.18)
			var white := SphereMesh.new()
			white.radius = 7.0
			white.height = 14.0
			white.radial_segments = 64
			white.rings = 32
			world.decoration(eye, Vector3.ZERO, white, _look_of("lotus eyeball", EYEBALL))
			for k in 3: _hoop(_spin(top + Vector3(0, 17, 0), Vector3(1, 0.4 * k, 0.3).normalized(), 0.2 + 0.08 * k), 10.0 + k * 2.2, 0.35, shine if k == 1 else gold, Vector3(k * 1.1, 0, 0))
			dress.put("cone", top + Vector3(0, 4.5, 0), Vector3(8, 10, 8), colour("walls", 2), 0.0, false, true)
		5:   # stairs that go round until they are the moon
			for j in 46:
				var a := j * 0.36
				var r := 8.4 - j * 0.09
				dress.put("box", top + out_at(a, r, j * 0.52), Vector3(3.4, 0.4, 1.9), colour("trim") if j % 4 == 0 else colour("walls", 1), a + PI * 0.5, j % 4 == 0, true)
			dress.put("tube", top + Vector3(0, 11, 0), Vector3(2.4, 22, 2.4), colour("walls", 0), 0.0, false, true)
			var small := _spin(top + Vector3(0, 28, 0), Vector3.UP, 0.15)
			var ball := SphereMesh.new()
			ball.radius = 4.6
			ball.height = 9.2
			world.decoration(small, Vector3.ZERO, ball, world._shared(["lotus moon"], func():
				var made := StandardMaterial3D.new()
				made.albedo_color = Color(1.5, 1.45, 1.35)
				made.albedo_texture = load("res://art/surface/moon_dusted_02_a.jpg")
				made.normal_enabled = true
				made.normal_texture = load("res://art/surface/moon_dusted_02_n.jpg")
				made.emission_enabled = true
				made.emission = Color(0.16, 0.15, 0.13)
				made.uv1_triplanar = true
				made.uv1_scale = Vector3.ONE * 0.12
				return made))
			_hoop(small, 8.0, 1.0, gold, Vector3(0.4, 0, 0))
		_:   # a head, asleep, hung by the neck of the city
			var skull := SphereMesh.new()
			skull.radius = 7.0
			skull.height = 17.0
			world.decoration(self, top + Vector3(0, 13, 0), skull, stone)
			for side in [-1.0, 1.0]:
				dress.put("ball", top + Vector3(side * 2.7, 14.0, 5.7), Vector3(3.2, 1.5, 2.0), colour("walls", 0), 0.0, false, true)
				dress.put("box", top + Vector3(side * 2.7, 13.7, 6.7), Vector3(2.8, 0.16, 0.3), colour("walls", 2), 0.0, false, true)
			dress.put("cone", top + Vector3(0, 12.0, 7.4), Vector3(1.9, 4.2, 2.4), colour("walls", 1), 0.0, false, true)
			dress.put("ball", top + Vector3(0, 8.4, 6.2), Vector3(3.3, 0.9, 1.4), colour("walls", 4), 0.0, false, true)

func _look_of(key: String, code: String) -> ShaderMaterial:
	return world._shared([key], func():
		var made := ShaderMaterial.new()
		made.shader = Shader.new()
		made.shader.code = code
		return made)

const NOISE3 := """
float h(vec3 q) { return fract(sin(dot(q, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n(vec3 q) { vec3 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y), mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
"""
const STAR := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
""" + NOISE3 + """
void fragment() {
	float t = TIME * 0.12;
	vec3 w = vec3(n(p * 3.0 + t), n(p * 3.0 + 9.0 - t), n(p * 3.0 + 21.0 + t));
	float v = n(p * 5.0 + w * 2.2) * 0.5 + n(p * 14.0 + w * 3.0 - t) * 0.3 + n(p * 38.0 + w * 4.0) * 0.2;
	float spot = smoothstep(0.30, 0.22, n(p * 2.2 + w * 0.4 + 5.0));
	float limb = pow(clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 0.55);
	vec3 c = mix(vec3(0.55, 0.07, 0.01), vec3(1.0, 0.42, 0.08), smoothstep(0.25, 0.5, v));
	c = mix(c, vec3(1.0, 0.86, 0.55), smoothstep(0.5, 0.72, v));
	ALBEDO = c * mix(0.35, 1.1, limb) * (1.0 - spot * 0.75);
}
"""
const EYEBALL := """
shader_type spatial;
render_mode shadows_disabled;
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
""" + NOISE3 + """
void fragment() {
	// The same face front and back, so no street is left out.
	vec3 q = vec3(p.x * sign(p.z), p.y, abs(p.z));
	float a = atan(q.y, q.x);
	float r = acos(clamp(q.z, -1.0, 1.0));
	vec3 col = vec3(0.70, 0.63, 0.57) * (0.85 + 0.25 * n(p * 6.0));
	float branch = abs(n(p * 7.0 + n(p * 15.0) * 1.2) - 0.5) * 2.0;
	float fine = abs(n(p * 19.0 + n(p * 30.0)) - 0.5) * 2.0;
	float blood = smoothstep(0.10, 0.0, branch) * 0.8 + smoothstep(0.08, 0.0, fine) * 0.4;
	col = mix(col, vec3(0.42, 0.05, 0.04), blood * smoothstep(0.5, 1.25, r));
	float iris = smoothstep(0.62, 0.59, r);
	float fibre = n(vec3(cos(a) * 14.0, sin(a) * 14.0, r * 3.0)) * 0.6 + n(vec3(cos(a) * 40.0, sin(a) * 40.0, r * 6.0)) * 0.4;
	vec3 in_ = mix(vec3(0.05, 0.13, 0.15), vec3(0.32, 0.48, 0.42), fibre);
	in_ = mix(in_, vec3(0.52, 0.34, 0.12), smoothstep(0.40, 0.24, r) * 0.75);
	in_ *= mix(1.0, 0.18, smoothstep(0.47, 0.61, r));
	col = mix(col, in_, iris);
	float wide = 0.19 + 0.035 * sin(TIME * 0.5);
	col = mix(col, vec3(0.004), smoothstep(wide + 0.015, wide, r));
	ALBEDO = col;
	EMISSION = col * 0.10;
	ROUGHNESS = 0.10;
	SPECULAR = 0.7;
}
"""

# A smooth shape turned on a lathe: points of (radius, height).
func _lathe(profile: Array, sides := 48) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for j in profile.size() - 1:
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var p: Array = [out_at(a0, profile[j].x, profile[j].y), out_at(a1, profile[j].x, profile[j].y), out_at(a1, profile[j + 1].x, profile[j + 1].y), out_at(a0, profile[j + 1].x, profile[j + 1].y)]
			var uv := [Vector2(k, j), Vector2(k + 1, j), Vector2(k + 1, j + 1), Vector2(k, j + 1)]
			for q in [0, 2, 1, 0, 3, 2]:
				tool.set_uv(Vector2(uv[q].x / sides, uv[q].y / (profile.size() - 1)))
				tool.add_vertex(p[q])
	tool.index()
	tool.generate_normals()
	return tool.commit()

const GLASS := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float shine = smoothstep(0.93, 0.97, sin(UV.x * 6.28318 * 2.0 + UV.y * 0.8)) * smoothstep(0.05, 0.3, UV.y) * smoothstep(0.95, 0.7, UV.y);
	ALBEDO = mix(tint, vec3(1.0), 0.4);
	EMISSION = tint * edge * 0.45 + vec3(1.0, 0.95, 0.85) * shine * 0.35;
	ALPHA = clamp(0.07 + edge * 0.6 + shine * 0.3, 0.0, 0.85);
	ROUGHNESS = 0.05;
}
"""
const SAND := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform vec3 pale : source_color;
uniform vec3 deep : source_color;
uniform float rush = 0.0;
varying vec3 p;
float h(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 q) { vec2 i = floor(q), f = fract(q); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { p = VERTEX; }
void fragment() {
	float a = atan(p.x, p.z);
	// It runs up, not down.
	float y = p.y - TIME * (0.5 + rush * 9.0);
	float ripple = sin(y * 3.2 + n(vec2(a * 6.0, y * 0.6)) * 5.0) * 0.5 + 0.5;
	float streak = n(vec2(a * 22.0, y * (0.5 + rush)));
	vec3 c = mix(deep, pale, 0.35 + 0.4 * ripple + 0.35 * (streak - 0.5));
	float glint = step(0.994, h(floor(vec2(a * 260.0, y * 40.0))));
	ALBEDO = c;
	EMISSION = c * (0.05 + rush * 0.2) + pale * glint * 0.35;
	ROUGHNESS = 0.85;
}
"""
func _hourglass(gold: Material, stone: Material) -> void:
	var shader := func(key: String, code: String) -> ShaderMaterial:
		var made := ShaderMaterial.new()
		made.shader = world._shared([key], func():
			var one := Shader.new()
			one.code = code
			return one)
		return made
	var mid := 14.6
	var bulb: Array = []
	for j in 41:
		var t := j / 40.0 * 2.0 - 1.0           # -1 the foot, 1 the head
		var s := absf(t)
		bulb.append(Vector2(0.75 + 6.3 * pow(sin(PI * 0.5 * smoothstep(0.02, 0.62, s)), 1.25) * (1.0 - 0.22 * smoothstep(0.7, 1.0, s)), mid + t * 11.6))
	var glass: ShaderMaterial = shader.call("lotus glass", GLASS)
	glass.set_shader_parameter("tint", colour("light").lerp(Color(0.75, 0.9, 1.0), 0.5))
	var sand: ShaderMaterial = shader.call("lotus sand", SAND)
	sand.set_shader_parameter("pale", Color(0.80, 0.68, 0.50))
	sand.set_shader_parameter("deep", Color(0.52, 0.37, 0.24))
	var flow: ShaderMaterial = sand.duplicate()
	flow.set_shader_parameter("rush", 1.0)
	# What is left at the bottom, with a dip where it is being drawn off, and what has gathered under the lid.
	var low: Array = [Vector2(0.0, 3.2)]
	for j in 13: low.append(Vector2(bulb[j].x - 0.22, bulb[j].y + 0.1))
	for j in 9: low.append(Vector2((bulb[12].x - 0.22) * (1.0 - (j + 1) / 9.0), bulb[12].y + 0.1 + 1.7 * sin((j + 1) / 9.0 * PI * 0.5)))
	var high: Array = [Vector2(0.0, 26.0)]
	for j in 11: high.append(Vector2(bulb[40 - j].x - 0.22, bulb[40 - j].y - 0.1))
	for j in 9: high.append(Vector2((bulb[30].x - 0.22) * (1.0 - (j + 1) / 9.0), bulb[30].y - 0.1 - 2.6 * sin((j + 1) / 9.0 * PI * 0.5)))
	world.decoration(self, Vector3.ZERO, _lathe(low), sand)
	world.decoration(self, Vector3.ZERO, _lathe(high), sand)
	world.decoration(self, Vector3.ZERO, _lathe([Vector2(0.9, 7.6), Vector2(0.34, 10.0), Vector2(0.28, 14.6), Vector2(0.34, 19.0), Vector2(0.9, 21.4)], 20), flow)
	world.decoration(self, Vector3.ZERO, _lathe(bulb, 64), glass)
	# Head and foot: turned mouldings, dark wood between two bands of gold.
	var wood: Material = world.matte_of(colour("walls", 2) * 0.8)
	var moulding := [Vector2(0.0, 0.0), Vector2(8.6, 0.0), Vector2(8.9, 0.25), Vector2(8.6, 0.55), Vector2(8.0, 0.75), Vector2(7.7, 1.1), Vector2(7.9, 1.4), Vector2(7.4, 1.7), Vector2(0.0, 1.7)]
	for end in [[1.0, 1.0], [28.2, -1.0]]:
		var shape: Array = moulding.map(func(v): return Vector2(v.x, float(end[0]) + v.y * float(end[1])))
		if end[1] < 0.0: shape.reverse()
		world.decoration(self, Vector3.ZERO, _lathe(shape, 64), wood)
		_hoop(_spin(Vector3(0, float(end[0]) + 0.28 * float(end[1]), 0), Vector3.UP, 0.0), 9.05, 0.35, gold)
		_hoop(_spin(Vector3(0, float(end[0]) + 1.42 * float(end[1]), 0), Vector3.UP, 0.0), 8.05, 0.28, gold)
	# Six turned columns.
	var column: Array = []
	for j in 41:
		var t := j / 40.0
		column.append(Vector2(0.30 + 0.16 * absf(sin(t * PI * 5.0)) + 0.16 * (1.0 - smoothstep(0.0, 0.05, minf(t, 1.0 - t))), 2.7 + t * 23.8))
	var turned := _lathe(column, 16)
	for k in 6: world.decoration(self, out_at(TAU * k / 6.0, 7.55), turned, gold if k % 2 else wood)

func _float_box(at: Vector3, r: float, k: int) -> Node3D:
	var node := Node3D.new()
	node.position = at + Vector3(0, (k - 6) * 1.7, 0)
	node.rotation.y = k * 1.3
	add_child(node)
	world.decoration(node, Vector3(r + 2.5, 0, 0), world.box_mesh(Vector3(0.7, 0.7, 0.7)), world.glow_of(colour("light")))
	return node

# ---------------------------------------------------------------- drawing it

func _raise() -> void:
	var made := ShaderMaterial.new()
	made.shader = world._shared(["lotus wall code"], func():
		var code := Shader.new()
		code.code = WALL
		return code)
	made.set_shader_parameter("grain", load("res://art/surface/%s_a.jpg" % look.tex))
	made.set_shader_parameter("grain_n", load("res://art/surface/%s_n.jpg" % look.tex))
	for key in ["trim", "light", "roof"]: made.set_shader_parameter(key, colour(key))
	# By sector and above or below, so half a city can be out of sight.
	var bags := {}
	for t in towers:
		var at: Vector3 = t[0].origin
		var key := [int(fposmod(atan2(at.x, at.z), TAU) / (TAU / 6.0)), at.y > 0.0]
		if not bags.has(key): bags[key] = []
		bags[key].append(t)
	for key in bags:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		many.mesh = world.box_mesh(Vector3.ONE)
		many.instance_count = bags[key].size()
		for i in bags[key].size():
			many.set_instance_transform(i, bags[key][i][0])
			many.set_instance_color(i, bags[key][i][1])
			many.set_instance_custom_data(i, bags[key][i][2])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = made
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

const MIST := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
varying vec3 at;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { at = VERTEX; }
void fragment() {
	float r = length(at.xz);
	vec2 q = at.xz * 0.018;
	float a = atan(at.x, at.z);
	q += vec2(sin(a * 3.0 + TIME * 0.03), cos(a * 3.0 - TIME * 0.03)) * 0.4 + TIME * 0.012;
	float m = n(q) * 0.55 + n(q * 2.3 + TIME * 0.02) * 0.3 + n(q * 5.1) * 0.15;
	float ring = smoothstep(120.0, 176.0, r) * smoothstep(345.0, 215.0, r);
	ALBEDO = tint * (0.7 + 0.5 * m);
	ALPHA = ring * smoothstep(0.18, 0.62, m) * 0.9;
}
"""

# A lake of cloud at its feet: past the gates the streets go into weather, not over a drop.
func _mist() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 700)
	for y in ([-19.0, -27.0] if int(entry.look) in [0, 5] else [-9.0, -16.0]):   # under the ring roads, where there is one
		var made := ShaderMaterial.new()
		made.shader = world._shared(["lotus mist code"], func():
			var code := Shader.new()
			code.code = MIST
			return code)
		made.set_shader_parameter("tint", colour("light").lerp(colour("walls", 0), 0.45).lerp(Color(0.7, 0.66, 0.74), 0.45) * (0.9 if y > -10.0 else 0.7))
		var sheet: MeshInstance3D = world.decoration(self, Vector3(0, y, 0), plane, made)
		sheet.rotation.y = y
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.set_meta("mist", true)
		world.mists.append([made, made.get_shader_parameter("tint")])
