extends "res://sky/layer.gd"
# The strange and the playful, over everything else in a sky world. Looks only, never a
# body. Thin on purpose (ART_DIRECTION.md): worn stains and the odd ring or singing stone
# in the sky, remains and eyes in the depths, and full colour only on the moon and planets.
# Everything is batched: one draw per chunk per kind, plus one each for life and bursts.

const Biomes = preload("res://sky/biomes.gd")
const Moon = preload("res://sky/moon.gd")
const Air = preload("res://sky/air.gd")
const Journey = preload("res://sky/journey.gd")

const ART_FAR := 1200.0      # keep distant surface markings visible across the open sky
const RING := 4.2            # radius of a ring to fly through
const PETALS := [Color(0.3, 1.0, 0.12), Color(0.75, 0.15, 1.0), Color(1.0, 0.1, 0.55), Color(0.85, 1.0, 0.1), Color(1.0, 0.3, 0.05)]
const NOTES := [220.0, 261.6, 293.7, 329.6, 392.0, 440.0, 523.3, 587.3]
const LIFE := 36             # the neon drifters round the camera: fewer, so the ones you see count
const BURSTS := 10
const SPARKS := 28
const EVENT_EVERY := 55.0
const EVENT_LASTS := 16.0
const EVENT_NAMES := ["THE SKY OPENS ITS EYE", "STARFALL", "THE BLOOM", "THE SKY IS BREATHING"]

# Paint on a surface. kind: custom.x; custom.y seeds it; custom.z 1 lets it move and
# change colour (moon and planets only). Only the lines are drawn.
const ART_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying flat vec4 data;
varying vec3 tint;
void vertex() { data = INSTANCE_CUSTOM; tint = COLOR.rgb; }
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = TIME * data.z + data.y * 40.0;
	float lit = 0.0;
	float other = 0.0;
	int kind = int(data.x + 0.5);
	if (kind == 0) {  // a mandala that breathes
		float petals = 5.0 + floor(data.y * 5.0);
		float wob = sin(a * petals + t * 0.5) * 0.09 * (0.5 + 0.5 * sin(t * 0.8));
		lit = step(abs(r - 0.9), 0.025) + step(abs(r - 0.62 - wob), 0.022) + step(abs(r - 0.3 + wob), 0.02);
		lit += step(0.93, cos(a * petals * 2.0 - t * 0.3)) * step(0.66, r) * step(r, 0.86);
		other = step(abs(r - fract(t * 0.16)), 0.03) * step(r, 0.9);
	} else if (kind == 1) {  // circuitry with a pulse running through it
		vec2 g = p * 4.0;
		vec2 c = floor(g);
		vec2 f = fract(g) - 0.5;
		float way = step(0.5, h(c + data.y * 9.0));
		float line = mix(abs(f.x), abs(f.y), way);
		lit = step(line, 0.045) * step(0.3, h(c * 1.7 + data.y)) + step(length(f), 0.13) * step(0.82, h(c + 3.1));
		lit *= step(max(abs(p.x), abs(p.y)), 0.94);
		other = lit * step(0.8, fract((c.x + c.y) * 0.13 - t * 0.35));
	} else if (kind == 2) {  // veins, crawling
		vec2 q = p * 2.4 + vec2(sin(p.y * 3.0 + t * 0.4), cos(p.x * 3.0 - t * 0.3)) * 0.35;
		float v = sin(q.x * 2.1 + sin(q.y * 2.7)) + sin(q.y * 2.3 + sin(q.x * 1.9 + data.y * 6.0));
		lit = step(abs(v), 0.11) * step(r, 0.98);
		other = lit * step(0.6, sin(r * 9.0 - t * 2.0));
	} else if (kind == 3) {  // a spiral that pulls
		lit = step(0.86, sin(a * 3.0 + log(r + 0.04) * 9.0 - t * 1.4)) * step(r, 0.92) * step(0.1, r);
		other = step(abs(r - 0.96), 0.025);
	} else if (kind == 4) {  // an eye that opens and shuts
		float open = clamp(sin(t * 0.45) * 3.0 + 2.2, 0.04, 1.0);
		float lid = (1.0 - p.x * p.x) * 0.5 * open;
		lit = step(abs(abs(p.y) - lid), 0.035) * step(abs(p.x), 0.98);
		vec2 look = p - vec2(sin(t * 0.7) * 0.16, 0.0);
		float inside = step(abs(p.y), lid);
		lit += inside * step(abs(length(look) - 0.24), 0.04);
		other = inside * step(abs(look.x), 0.035) * step(abs(look.y), 0.2);
		lit += step(0.9, cos(a * 11.0)) * step(0.72, r) * step(r, 0.95) * step(lid + 0.08, abs(p.y));
	} else if (kind == 6) {  // an old stain: a pool, a drag and spatter
		vec2 c = floor(p * 18.0);
		float edge = 0.45 + 0.16 * sin(a * 3.0 + data.y * 20.0) + 0.1 * sin(a * 7.0 + data.y * 50.0) + (h(c) - 0.5) * 0.18;
		lit = step(r, edge) + step(0.955, h(c + data.y * 9.0)) * step(r, 0.97);
		lit += step(abs(p.y - sin(p.x * 3.0 + data.y * 6.0) * 0.12), 0.07 * (1.0 - p.x)) * step(0.0, p.x) * step(r, 0.95);
	} else {  // a column of unreadable writing
		vec2 g = vec2(p.x * 3.0, p.y * 9.0 + t * 0.35);
		vec2 c = floor(g);
		vec2 f = fract(g);
		vec2 s = floor(f * vec2(3.0, 4.0));
		lit = step(0.52, h(s + c * 7.3 + data.y)) * step(0.15, f.x) * step(f.x, 0.85) * step(0.2, f.y) * step(f.y, 0.85);
		lit *= step(0.35, h(c + data.y));
		other = lit * step(0.86, h(c + floor(t * 1.3)));
	}
	if (lit + other < 0.5) discard;
	vec3 turned = tint.g > tint.r ? vec3(0.95, 0.08, 0.5) : vec3(0.6, 0.95, 0.08);
	float shift = 0.5 + 0.5 * sin(t * 0.35 + r * 2.0);
	vec3 col = mix(tint, turned, shift * 0.7 * data.z);
	col = mix(col, vec3(1.0, 0.85, 0.8), min(other, 1.0) * 0.35 * data.z);
	float grit = 0.75 + 0.5 * h(floor(UV * 40.0));
	ALBEDO = col * mix(0.8 * grit, 0.46 + 0.18 * sin(t * 1.3 - r * 4.0) + min(other, 1.0) * 0.3, data.z);
}
"""

# Solid glowing shapes that turn and breathe: rings, blooms, singers, shards.
# custom: x spin speed, y phase, z how much it breathes, w when it was last set off.
const SPIN_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 tint;
varying float band;
varying float hit;
uniform float now = 0.0;
void vertex() {
	vec4 d = INSTANCE_CUSTOM;
	float age = now - d.w;
	hit = d.w > 0.0 ? clamp(1.0 - age / 1.2, 0.0, 1.0) : 0.0;
	float turn = TIME * d.x + d.y;
	float c = cos(turn), s = sin(turn);
	VERTEX.xz = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xz;
	float breath = 1.0 + d.z * sin(TIME * 1.4 + d.y * 3.0) + hit * 0.35;
	VERTEX *= breath;
	VERTEX += NORMAL * sin(VERTEX.x * 7.0 + VERTEX.z * 5.0 + TIME * 3.0) * d.z * 0.25;
	band = atan(VERTEX.z, VERTEX.x) * 3.0 + VERTEX.y * 4.0;
	tint = COLOR.rgb;
}
void fragment() {
	float wave = smoothstep(-0.5, 0.5, sin(band - TIME * 0.8));
	ALBEDO = mix(tint * (0.7 + 0.35 * wave), vec3(0.9, 0.88, 0.8), hit * 0.5);
}
"""

# Ghost life drifting round the camera, wrapped so there is always some about.
const LIFE_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 one;
uniform vec3 two;
uniform float kind = 0.0;
uniform float strength = 1.0;
const float BOX = 130.0;
varying float seed;
varying float fade;
void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.6180339);
	vec3 home = MODEL_MATRIX[3].xyz;
	home += vec3(sin(TIME * 0.11 + seed * 40.0) * 9.0, TIME * (seed - 0.35) * 1.6 + sin(TIME * 0.7 + seed * 20.0), cos(TIME * 0.09 + seed * 31.0) * 9.0);
	vec3 at = CAMERA_POSITION_WORLD + mod(home - CAMERA_POSITION_WORLD + BOX * 0.5, BOX) - BOX * 0.5;
	float away = distance(at, CAMERA_POSITION_WORLD);
	fade = smoothstep(9.0, 22.0, away) * (1.0 - smoothstep(45.0, 64.0, away)) * strength;
	float size = 0.5 + seed * seed * 2.6;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = at + (right * VERTEX.x + up * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float t = TIME * (1.0 + seed) + seed * 50.0;
	float lit = 0.0;
	float r = length(p);
	int k = int(kind + 0.5);
	if (k == 0 && seed > 0.8) k = 4;  // among the drifters, an eye
	if (k == 0 || k == 1) {  // jellyfish
		float pump = 0.08 * sin(t * 2.4);
		vec2 q = vec2(p.x / (0.62 + pump), (p.y - 0.25) / 0.5);
		float dome = length(q);
		lit = step(-0.15, q.y) * (smoothstep(1.0, 0.8, dome) * 0.35 + smoothstep(0.12, 0.0, abs(dome - 0.9)));
		float strand = abs(fract((p.x + sin(p.y * 6.0 - t * 3.0) * 0.08) * 4.0) - 0.5);
		lit += step(p.y, 0.15) * step(abs(p.x), 0.55) * smoothstep(0.14, 0.0, strand) * smoothstep(-1.0, 0.1, p.y);
	} else if (k == 2) {  // rave: pulsing polygons
		float a = atan(p.y, p.x) + t * 0.6;
		float n = 3.0 + floor(seed * 4.0);
		float d = r * cos(mod(a, 6.28318 / n) - 3.14159 / n);
		lit = smoothstep(0.06, 0.0, abs(d - 0.62)) + smoothstep(0.05, 0.0, abs(d - 0.32 - 0.12 * sin(t * 0.9)));
	} else if (k == 3) {  // glitch: torn blocks
		float row = floor(p.y * 6.0);
		float slip = fract(sin(row * 12.9) * 4375.8 + t * 0.08) - 0.5;
		lit = step(abs(p.x + slip * 0.7), 0.45) * step(abs(p.y), 0.55) * step(0.35, fract(sin(row * 7.0 + seed * 9.0) * 91.0 ));
	} else {  // an eye, watching
		float open = clamp(sin(t * 0.5) * 3.0 + 2.2, 0.03, 1.0);
		float lid = (1.0 - p.x * p.x) * 0.55 * open;
		lit = smoothstep(0.07, 0.0, abs(abs(p.y) - lid)) * step(abs(p.x), 1.0);
		lit += step(abs(p.y), lid) * (smoothstep(0.07, 0.0, abs(length(p) - 0.26)) + step(abs(p.x), 0.05) * step(abs(p.y), 0.2));
	}
	if (lit * fade < 0.02) discard;
	ALBEDO = mix(one, two, 0.5 + 0.5 * sin(t * 0.8 + p.y * 2.0)) * lit * fade * 0.75;
}
"""

# Weather drifting round the camera: leaves, confetti or torn glitch. One kind per biome.
# custom: none. Each instance wraps in a box round the camera.
const WEATHER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 one;
uniform vec3 two;
uniform float kind = 0.0;
uniform float density = 1.0;
const float BOX = 70.0;
varying float seed;
varying float turn;
void vertex() {
	seed = fract(float(INSTANCE_ID) * 0.6180339);
	vec3 home = MODEL_MATRIX[3].xyz;
	bool streak = abs(kind - 4.0) < 0.5 || abs(kind - 8.0) < 0.5;   // rain, and the horror's red drip
	float fall = TIME * (streak ? (kind > 6.0 ? 11.0 : 19.0) : (abs(kind - 5.0) < 0.5 ? 1.1 + seed * 1.2 : 2.4 + seed * 2.6));
	home.y = mod(home.y - fall - CAMERA_POSITION_WORLD.y + BOX * 0.5, BOX) - BOX * 0.5 + CAMERA_POSITION_WORLD.y;
	home.x = mod(home.x + sin(TIME * 0.4 + seed * 20.0) * 1.5 - CAMERA_POSITION_WORLD.x + BOX * 0.5, BOX) - BOX * 0.5 + CAMERA_POSITION_WORLD.x;
	home.z = mod(home.z - CAMERA_POSITION_WORLD.z + BOX * 0.5, BOX) - BOX * 0.5 + CAMERA_POSITION_WORLD.z;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = home + (right * VERTEX.x + up * VERTEX.y) * (0.1 + seed * 0.18);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	turn = streak ? 0.12 : seed * 6.28 + TIME * (1.0 + seed * 3.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float c = cos(turn);
	float s = sin(turn);
	p = mat2(vec2(c, s), vec2(-s, c)) * p;
	float lit = 0.0;
	int k = int(kind + 0.5);
	if (k == 1) {        // a leaf
		lit = smoothstep(0.95, 0.15, length(p * vec2(1.0, 2.4)));
	} else if (k == 2) { // confetti
		lit = step(abs(p.x), 0.4) * step(abs(p.y), 0.65);
	} else if (k == 4 || k == 8) {
		lit = step(abs(p.x), 0.09) * step(abs(p.y), 0.98);
	} else if (k == 5) { // a snowflake
		lit = smoothstep(1.0, 0.3, length(p));
	} else if (k == 6) { // a drifting ring of colour
		lit = smoothstep(0.1, 0.0, abs(length(p) - 0.7));
	} else if (k == 7) { // a square pixel
		lit = step(abs(p.x), 0.6) * step(abs(p.y), 0.6);
	} else {            // a torn glitch shard
		lit = step(abs(p.x), 0.5) * step(abs(p.y), 0.18 + 0.3 * step(0.5, fract(p.x * 4.0 + seed * 7.0)));
	}
	if (lit * density < 0.02) discard;
	ALBEDO = mix(one, two, 0.5 + 0.5 * sin(seed * 30.0)) * lit * density;
}
"""

# Sparks and a ripple. custom: xyz where each spark is headed (zero: the ripple), w born.
const BURST_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform float now = 0.0;
varying vec3 tint;
varying float left;
varying float ripple;
void vertex() {
	float age = now - INSTANCE_CUSTOM.w;
	vec3 way = INSTANCE_CUSTOM.xyz;
	ripple = step(length(way), 0.001);
	left = (age < 0.0 || age > 1.1) ? 0.0 : 1.0 - age / 1.1;
	tint = COLOR.rgb;
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = COLOR.a * 10.0;
	vec3 world;
	if (ripple > 0.5) {
		world = at + vec3(VERTEX.x, 0.0, -VERTEX.y) * size * (0.4 + age * 4.5);
	} else {
		at += way * size * (1.0 - exp(-age * 3.5)) * 2.4 + vec3(0.0, -age * age * 2.0, 0.0);
		world = at + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * 0.16 * size * left;
	}
	POSITION = left > 0.0 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float lit = ripple > 0.5 ? smoothstep(0.1, 0.0, abs(r - 0.85)) + smoothstep(0.06, 0.0, abs(r - 0.55)) * 0.5 : smoothstep(1.0, 0.1, r) * 1.4;
	if (lit < 0.02) discard;
	ALBEDO = tint * lit * left * 0.8;
}
"""

static var materials: Dictionary = {}
static var meshes: Dictionary = {}

var life: MultiMeshInstance3D
var weather: MultiMeshInstance3D
var burst_pool: MultiMesh
var next_burst := 0
var clock := 0.0
var rings: Array = []        # {at, normal, many, i, done, owner, note}
var singers: Array = []      # {at, many, i, done, owner, note}
var chain := 0
var chain_left := 0.0
var fall := 0.0
var voices: Array = []
var notes: Array = []
var event_shown := -1

static func _material(kind: String) -> ShaderMaterial:
	if not materials.has(kind):
		var shader := Shader.new()
		shader.code = {"art": ART_CODE, "spin": SPIN_CODE, "life": LIFE_CODE, "weather": WEATHER_CODE, "burst": BURST_CODE}[kind]
		var made := ShaderMaterial.new()
		made.shader = shader
		materials[kind] = made
	return materials[kind]

static func _mesh(kind: String) -> Mesh:
	if not meshes.has(kind):
		var made: PrimitiveMesh
		match kind:
			"flat":
				var plane := PlaneMesh.new()
				plane.size = Vector2.ONE
				made = plane
			"quad":
				var quad := QuadMesh.new()
				quad.size = Vector2.ONE * 2.0
				made = quad
			"ring", "petal":
				var torus := TorusMesh.new()
				torus.inner_radius = 0.9 if kind == "ring" else 0.93
				torus.outer_radius = 1.0
				torus.rings = 28
				torus.ring_segments = 5
				made = torus
			_:  # a long diamond
				var gem := SphereMesh.new()
				gem.radius = 0.5
				gem.height = 2.0
				gem.radial_segments = 5
				gem.rings = 1
				made = gem
		meshes[kind] = made
	return meshes[kind]

# list entries: [transform, colour, custom]
static func _batch(parent: Node3D, mesh: String, material: String, list: Array, far: float = 0.0) -> MultiMesh:
	if list.is_empty():
		return null
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = _mesh(mesh)
	many.instance_count = list.size()
	for i in list.size():
		many.set_instance_transform(i, list[i][0])
		many.set_instance_color(i, list[i][1])
		many.set_instance_custom_data(i, list[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _material(material)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if far > 0.0:
		node.visibility_range_end = far
	parent.add_child(node)
	return many

# Flat paint lying on a surface at `at`, or standing on a wall facing `face`.
static func paint(at: Vector3, size: Vector2, colour: Color, kind: int, seed: float, turn: float = 0.0, face := Vector3.UP, wild: float = 0.0) -> Array:
	colour = Color(colour.r * 0.45, colour.g * 0.45, colour.b * 0.45, colour.a * 0.8)  # graffiti, worn
	var basis: Basis
	if face == Vector3.UP:
		basis = Basis(Vector3.UP, turn)
	else:
		var up := Vector3.UP - face * face.y
		up = up.normalized() if up.length() > 0.01 else Vector3.FORWARD
		basis = Basis(up.cross(face).normalized(), face, -up)
	return [Transform3D(basis * Basis.from_scale(Vector3(size.x, 1.0, size.y)), at), colour, Color(kind, seed, wild, 0)]

static func warm(sample: Node3D, near: Vector3) -> void:
	var small := Transform3D(Basis.from_scale(Vector3.ONE * 0.2), near)
	_batch(sample, "flat", "art", [paint(near, Vector2.ONE * 0.3, PETALS[0], 0, 0.5)])
	for mesh in ["ring", "petal", "gem"]:
		_batch(sample, mesh, "spin", [[small, PETALS[1], Color(1, 0, 0.1, 0)]])
	_batch(sample, "quad", "life", [[small, PETALS[2], Color(0, 0, 0, 0)]])
	_batch(sample, "quad", "burst", [[small, Color(1, 0, 1, 0.05), Color(0, 0, 0, 0)]])

# ---------------------------------------------------------------- setting up

func setup(owner_world) -> void:
	super.setup(owner_world)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.SEED, "wonder", world.look_index])
	_build_life(rng)
	_build_weather(rng)
	_build_bursts()
	_build_home(rng)
	_dress_depths(rng)
	_dress_moon(rng)
	if space:
		for planet in space.planets:
			_dress_planet(planet, rng)
	for note in NOTES:
		notes.append(game._tone_sound(note, 0.9))
	for i in 4:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -9.0
		add_child(voice)
		voices.append(voice)

var space:
	get:
		return world.space

func _build_life(rng: RandomNumberGenerator) -> void:
	var list: Array = []
	for i in LIFE:
		list.append([Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf()) * 130.0), Color.WHITE, Color(0, 0, 0, 0)])
	_batch(self, "quad", "life", list)
	life = get_child(get_child_count() - 1)
	life.custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)

func _build_weather(rng: RandomNumberGenerator) -> void:
	var list: Array = []
	for i in 110:
		list.append([Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf()) * 70.0), Color.WHITE, Color(0, 0, 0, 0)])
	_batch(self, "quad", "weather", list)
	weather = get_child(get_child_count() - 1)
	weather.custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)
	weather.visible = false

func _build_bursts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var list: Array = []
	for b in BURSTS:
		for i in SPARKS:
			var way := Vector3.ZERO
			if i > 0:
				way = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.5, 1.0)
			list.append([Transform3D(), Color(1, 1, 1, 0.1), Color(way.x, way.y, way.z, -100.0)])
	burst_pool = _batch(self, "quad", "burst", list)
	get_child(get_child_count() - 1).custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)

# Colour thrown out from a place. size 1 is a monkey; several for a boss.
func burst(at: Vector3, colour: Color, size: float = 1.0) -> void:
	var b := next_burst
	next_burst = (next_burst + 1) % BURSTS
	colour.a = clampf(size, 0.3, 6.0) / 10.0
	for i in SPARKS:
		var n := b * SPARKS + i
		var data := burst_pool.get_instance_custom_data(n)
		data.a = clock
		burst_pool.set_instance_custom_data(n, data)
		burst_pool.set_instance_color(n, colour)
		burst_pool.set_instance_transform(n, Transform3D(Basis(), at))

# Something to greet you, quietly: a stain on your own ground, three rings off the edge
# and three stones that sing. The first and only colour here is the sodium accent.
func _build_home(rng: RandomNumberGenerator) -> void:
	var home: Vector3 = world.home
	var first: Color = Journey.ACCENTS[0][1]
	_batch(self, "flat", "art", [paint(home + Vector3(2.5, 0.025, -4.0), Vector2.ONE * 5.0, Journey.BLOOD * 2.0, 6, rng.randf(), rng.randf() * TAU)])
	var hoops: Array = []
	var start := home + Vector3(-16, 1.0, -14)
	for i in 3:
		var at := start + Vector3(-i * 11.0, -i * 3.5, -i * 5.0 + sin(i * 1.7) * 5.0)
		_ring_at(hoops, at, Vector3(-11.0, -3.5, -5.0).normalized(), i, first * 0.8)
	_close_rings(self, hoops)
	var stones: Array = []
	for i in 3:
		_singer_at(stones, home + Vector3((i - 1) * 5.5, 2.6, -9.0), i * 2, first)
	_close_singers(self, stones)

func _ring_at(list: Array, at: Vector3, normal: Vector3, i: int, _colour: Color) -> void:
	# The torus lies flat; stand it up facing along the way you fly.
	var basis := Basis(Quaternion(Vector3.UP, normal)) * Basis.from_scale(Vector3.ONE * RING)
	var fate := 1 + posmod(i, 4)
	list.append([[Transform3D(basis, at), Journey.SIGNATURE[fate], Color(0.4 if i % 2 else -0.4, i * 1.3, 0.02, 0)], at, normal, i])

func _close_rings(owner_node: Node3D, hoops: Array) -> void:
	if hoops.is_empty():
		return
	var many := _batch(owner_node, "ring", "spin", hoops.map(func(h): return h[0]))
	for i in hoops.size():
		rings.append({"at": hoops[i][1], "normal": hoops[i][2], "note": hoops[i][3], "many": many, "i": i, "done": -100.0, "owner": owner_node, "side": 0.0})

func _singer_at(list: Array, at: Vector3, note: int, colour: Color) -> void:
	list.append([[Transform3D(Basis.from_scale(Vector3(0.55, 0.75, 0.55)), at), colour, Color(0.5, note * 0.9, 0.03, 0)], at, note])

func _close_singers(owner_node: Node3D, stones: Array) -> void:
	if stones.is_empty():
		return
	var many := _batch(owner_node, "gem", "spin", stones.map(func(s): return s[0]))
	for i in stones.size():
		singers.append({"at": stones[i][1], "note": stones[i][2], "many": many, "i": i, "done": -100.0, "owner": owner_node})

# Hoops one inside another, turning against each other.
func _bloom_at(list: Array, at: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var colour: int = rng.randi() % PETALS.size()
	for k in 5:
		var tilt := Basis(Vector3(1, 0, 0.3 * k).normalized(), 0.5 + k * 0.62)
		list.append([Transform3D(tilt * Basis.from_scale(Vector3.ONE * size * (1.0 - k * 0.17)), at), PETALS[(colour + k) % PETALS.size()],
			Color((0.35 + k * 0.12) * (1.0 if k % 2 else -1.0), k * 1.7, 0.12, 0)])

# ---------------------------------------------------------------- the streamed sky

# Called by sky/base.gd for every chunk, after the platforms and before batching.
func dress_chunk(root: Node3D, corner: Vector3, key: Vector3i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.SEED, "paint", key.x, key.y, key.z])
	var art: Array = []
	for body in root.get_children():
		if not body is StaticBody3D:
			continue
		var top := 0.0
		var half := Vector2.ZERO
		if body.has_meta("path"):
			# Ruins give way under you; paint would be left hanging.
			if body.get_meta("path") == 4:
				continue
			var shape: Shape3D = body.get_child(0).shape
			top = 0.4
			half = Vector2(shape.radius, shape.radius) * 0.72 if shape is CylinderShape3D else Vector2(shape.size.x, shape.size.z) * 0.5
		elif body.has_meta("deck"):
			var deck: Vector3 = body.get_meta("deck")
			top = deck.x
			half = Vector2(deck.y, deck.z)
		else:
			continue
		_paint_deck(art, body, top, half, rng)
	if world.layer_at(corner + world.CHUNK * 0.5) == null and corner.y >= world.SURFACE_FROM and corner.y <= world.TOP:
		_play_things(root, corner, rng)
	_batch(root, "flat", "art", art, ART_FAR)

func _paint_deck(art: Array, body: Node3D, top: float, half: Vector2, rng: RandomNumberGenerator) -> void:
	var short := minf(half.x, half.y)
	if short < 1.0:
		return
	# Here and there, something happened on this one.
	if rng.randf() > 0.09:
		return
	var old_blood := rng.randf() < 0.45
	var colour: Color = Journey.BLOOD * 2.0 if old_blood else Journey.RUST * 0.8
	var at := body.position + body.basis * Vector3(rng.randf_range(-0.4, 0.4) * half.x, 0, rng.randf_range(-0.4, 0.4) * half.y)
	art.append(paint(at + Vector3(0, top + 0.02, 0), Vector2.ONE * short * 1.1, colour, 6 if old_blood else 2, rng.randf(), rng.randf() * TAU))

# Rings and singing stones, few enough to be worth going to, the same for everyone.
func _play_things(root: Node3D, corner: Vector3, rng: RandomNumberGenerator) -> void:
	var size: Vector3 = world.CHUNK
	var at := corner + Vector3(rng.randf_range(10, size.x - 10), rng.randf_range(2, size.y - 2), rng.randf_range(10, size.z - 10))
	var roll := rng.randf()
	var clear: bool = not world.climb.near(at) and not world.blocked(at, RING + 2.0)
	var colour: Color = Journey.accent(Journey.along(at, world.home))
	if roll < 0.012 and clear:
		var heading := rng.randf() * TAU
		var step := Vector3(sin(heading) * 12.0, -3.0, cos(heading) * 12.0)
		var hoops: Array = []
		for i in 3:
			_ring_at(hoops, at + step * i, step.normalized(), i + rng.randi() % 4, colour)
		_close_rings(root, hoops)
	var stones: Array = []
	for body in root.get_children():
		if body is StaticBody3D and body.has_meta("deck") and rng.randf() < 0.01:
			var deck: Vector3 = body.get_meta("deck")
			_singer_at(stones, body.position + body.basis * Vector3(deck.y * 0.7, 0, -deck.z * 0.7) + Vector3(0, deck.x + 2.4, 0), rng.randi() % NOTES.size(), colour)
	_close_singers(root, stones)

# ---------------------------------------------------------------- below, and beyond

# What is left of the others: stains underfoot, bones, shapes hung on chains, growths of
# flesh, and eyes in the dark. More of it, and worse, the further down.
func _dress_depths(rng: RandomNumberGenerator) -> void:
	var depths = world.depths
	var sections: Dictionary = {}   # one batch per stretch, so distance culls it
	for i in depths.route.size():
		var step: Dictionary = depths.route[i]
		if step.mover:
			continue
		var part: int = step.batch
		if not sections.has(part):
			sections[part] = {"art": [], "box": [], "sack": [], "eye": []}
		var into: Dictionary = sections[part]
		var at: Vector3 = step.at
		var dread := clampf(-at.y / 1400.0, 0.0, 1.0)
		var half: float = step.half
		if rng.randf() < 0.25 + dread * 0.5:
			into.art.append(paint(at + Vector3(rng.randf_range(-0.4, 0.4) * half, 0.03, rng.randf_range(-0.4, 0.4) * half), Vector2.ONE * half * rng.randf_range(0.9, 1.5), Journey.BLOOD * 2.0, 6, rng.randf(), rng.randf() * TAU))
		# Bones at the edge.
		if rng.randf() < 0.2 + dread * 0.4:
			var heap := at + Vector3(half * 0.7, 0.08, 0).rotated(Vector3.UP, rng.randf() * TAU)
			for k in 7:
				into.box.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(rng.randf_range(0.5, 1.1), 0.09, 0.09)),
					heap + Vector3(rng.randf_range(-0.5, 0.5), k * 0.03, rng.randf_range(-0.5, 0.5))), Journey.BONE])
			into.sack.append([Transform3D(Basis.from_scale(Vector3(0.34, 0.3, 0.38)), heap + Vector3(0, 0.3, 0)), Journey.BONE])
		# Shapes hanging on chains out in the gloom.
		for k in 2:
			if rng.randf() > 0.2 + dread * 0.6:
				continue
			var angle := rng.randf() * TAU
			var spot := at + Vector3(sin(angle), 0, cos(angle)) * rng.randf_range(7.0, 15.0) + Vector3(0, rng.randf_range(-1.0, 6.0), 0)
			var chain_long := rng.randf_range(8.0, 22.0)
			var lean := Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12))
			into.box.append([Transform3D(Basis.from_scale(Vector3(0.08, chain_long, 0.08)), spot + Vector3(0, chain_long * 0.5 + 1.2, 0)), Journey.RUST * 0.6])
			var skin: Color = Journey.FLESH if rng.randf() < dread else Journey.BONE * 0.6
			into.sack.append([Transform3D(lean * Basis.from_scale(Vector3(0.75, 2.1, 0.6)), spot), skin])
			into.sack.append([Transform3D(Basis.from_scale(Vector3(0.45, 0.5, 0.45)), spot + Vector3(0.12, 1.25, 0)), skin * 0.85])
			if rng.randf() < dread:
				into.art.append(paint(spot + Vector3(0, -6.0, 0), Vector2.ONE * 3.0, Journey.BLOOD * 2.0, 6, rng.randf()))
		# Eyes, in pairs, well out of reach.
		if rng.randf() < 0.15 + dread * 0.45:
			var angle := rng.randf() * TAU
			var away := Vector3(sin(angle), 0, cos(angle))
			var spot := at + away * rng.randf_range(18.0, 34.0) + Vector3(0, rng.randf_range(-6.0, 8.0), 0)
			var across := away.cross(Vector3.UP)
			for side in [-0.26, 0.26]:
				into.eye.append([Transform3D(Basis.from_scale(Vector3(0.14, 0.09, 0.14)), spot + across * side), Color(0.85, 0.62, 0.25) if dread < 0.35 else Color(0.8, 0.06, 0.02)])
	for part in sections:
		var had := get_child_count()
		_batch(self, "flat", "art", sections[part].art, 220.0)
		_solid_batch("box", sections[part].box, false)
		_solid_batch("sack", sections[part].sack, false)
		_solid_batch("sack", sections[part].eye, true)
		# Hidden until its batch of steps has been made.
		depths.dressing[part] = get_children().slice(had)
		for dressed: Node3D in depths.dressing[part]:
			dressed.visible = false

# Plain coloured shapes, lit like everything else unless they are eyes. list: [transform, colour].
func _solid_batch(shape: String, list: Array, unlit: bool) -> void:
	if list.is_empty():
		return
	var key := "solid%s" % unlit
	if not materials.has(key):
		var made := StandardMaterial3D.new()
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.roughness = 1.0
		if unlit:
			made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materials[key] = made
	if not meshes.has("solid" + shape):
		if shape == "box":
			meshes["solidbox"] = BoxMesh.new()
		else:
			var ball := SphereMesh.new()
			ball.radius = 0.5
			ball.height = 1.0
			ball.radial_segments = 7
			ball.rings = 4
			meshes["solidsack"] = ball
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = meshes["solid" + shape]
	many.instance_count = list.size()
	for i in list.size():
		many.set_instance_transform(i, list[i][0])
		many.set_instance_color(i, list[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = materials[key]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 220.0
	add_child(node)

func _dress_moon(rng: RandomNumberGenerator) -> void:
	var art: Array = []
	var shards: Array = []
	for i in 46:
		var angle := rng.randf() * TAU
		var out := rng.randf_range(8.0, Moon.RADIUS * 0.86)
		var x := sin(angle) * out
		var z := cos(angle) * out
		var size := rng.randf_range(5.0, 11.0)
		var normal := Vector3(Moon.ground(x - 1.5, z).x - Moon.ground(x + 1.5, z).x, 3.0, Moon.ground(x, z - 1.5).x - Moon.ground(x, z + 1.5).x).normalized()
		art.append(paint(Moon.on(world.moon, x, z) + normal * 0.3, Vector2.ONE * size, [Color(0.55, 0.0, 0.8), Color(0.85, 0.0, 0.35), Color(0.15, 0.55, 0.0)][i % 3], [4, 0, 2, 3][i % 4], rng.randf(), 0.0, normal, 1.0))
	for i in 90:
		var angle := rng.randf() * TAU
		var out := rng.randf_range(10.0, Moon.RADIUS * 0.92)
		var tall := rng.randf_range(0.6, 2.4)
		shards.append([Transform3D(Basis.from_scale(Vector3(tall * 0.3, tall, tall * 0.3)), Moon.on(world.moon, sin(angle) * out, cos(angle) * out, tall * 0.5)),
			PETALS[i % 4], Color(0.0, rng.randf() * TAU, 0.05, 0)])
	_batch(self, "flat", "art", art, 260.0)
	_batch(self, "gem", "spin", shards, 260.0)

# Each world's own writing on its ground, growths, and something wheeling overhead.
func _dress_planet(planet: Dictionary, rng: RandomNumberGenerator) -> void:
	var names := ["MARS", "JUPITER", "SATURN", "THE ROT", "OSIS"]
	var i := names.find(planet.name)
	var kinds: Array = [[1, 5], [3, 3], [0, 0], [2, 2], [4, 0]][i]
	var colours: Array = [[PETALS[4], PETALS[3]], [PETALS[3], PETALS[2]], [PETALS[3], PETALS[1]], [PETALS[0], PETALS[3]], [PETALS[2], PETALS[0]]][i]
	var art: Array = []
	var growths: Array = []
	var radius: float = planet.radius
	for n in int(radius * 0.7):
		var at: Vector2 = space._spot(planet, rng, 0.08, 0.86)
		var normal := Vector3(space._height(planet, at.x - 2, at.y) - space._height(planet, at.x + 2, at.y), 4.0,
			space._height(planet, at.x, at.y - 2) - space._height(planet, at.x, at.y + 2)).normalized()
		art.append(paint(space._on(planet, at.x, at.y) + normal * 0.35, Vector2.ONE * rng.randf_range(3.5, 8.0), colours[n % 2], kinds[n % 2], rng.randf(), 0.0, normal, 1.0))
	for n in int(radius * 0.6):
		var at: Vector2 = space._spot(planet, rng, 0.1, 0.9)
		var tall := rng.randf_range(0.5, 2.6)
		var shape := Vector3(tall * 0.55, tall, tall * 0.55)
		# Jupiter's are squat, the Rot's are bladders, Osis's float.
		if i == 1:
			shape = Vector3(tall, tall * 0.3, tall)
		elif i == 3:
			shape = Vector3(tall * 0.8, tall * 0.5, tall * 0.8)
		var lift := tall * 0.3 + (rng.randf_range(2.0, 14.0) if i == 4 else 0.0)
		growths.append([Transform3D(Basis.from_scale(shape), space._on(planet, at.x, at.y, lift)), colours[n % 2].darkened(0.25),
			Color(rng.randf_range(-1, 1) * (1.5 if i == 4 else 0.2), rng.randf() * TAU, 0.18 if i >= 3 else 0.05, 0)])
	_batch(planet.small, "flat", "art", art)
	_batch(planet.small, "gem", "spin", growths)
	var crown: Array = []
	_bloom_at(crown, planet.apex + Vector3(0, 120.0 + radius * 0.3, 0), radius * 0.5, rng)
	_batch(planet.node, "petal", "spin", crown)

# ---------------------------------------------------------------- while playing

func _sing(note: int, pitch: float = 1.0) -> void:
	for voice in voices:
		if not voice.playing:
			voice.stream = notes[posmod(note, notes.size())]
			voice.pitch_scale = pitch
			voice.play()
			return

func _light(thing: Dictionary) -> void:
	thing.done = clock
	var data: Color = thing.many.get_instance_custom_data(thing.i)
	data.a = clock
	thing.many.set_instance_custom_data(thing.i, data)

func update(delta: float, player_at: Vector3) -> void:
	clock = fmod(Time.get_ticks_msec() * 0.001, 3600.0)
	_material("spin").set_shader_parameter("now", clock)
	_material("burst").set_shader_parameter("now", clock)
	var eye: Vector3 = game.camera.global_position
	_dress_air(eye, delta)
	_sky_event(eye)
	rings = rings.filter(func(r): return is_instance_valid(r.owner) and not r.owner.is_queued_for_deletion())
	singers = singers.filter(func(s): return is_instance_valid(s.owner) and not s.owner.is_queued_for_deletion())
	if game.game_state != "playing" or not is_instance_valid(game.player):
		return
	var player: CharacterBody3D = game.player
	var body := player_at + Vector3(0, 1.0, 0)
	chain_left -= delta
	if chain_left <= 0.0:
		chain = 0
	for ring in rings:
		var off: Vector3 = body - ring.at
		if off.length_squared() > 400.0:
			ring.side = 0.0
			continue
		var side: float = off.dot(ring.normal)
		# Through the middle: the side changed while inside the hoop.
		if side * ring.side < 0.0 and (off - ring.normal * side).length() < RING and clock - ring.done > 8.0:
			_light(ring)
			if world.layer_at(body) == null and not world.on_moon:
				world.enter(1 + posmod(int(ring.note), 4))
			chain += 1
			chain_left = 7.0
			burst(ring.at, Journey.accent(Journey.along(ring.at, world.home)), 2.2)
			_sing(chain - 1)
			game._narrate("THROUGH" if chain == 1 else "THROUGH x%d" % chain, 1.2, 2)
			if chain % 3 == 0:
				game.health = mini(100, game.health + 10)
		if absf(side) > 0.05:
			ring.side = side
	for stone in singers:
		var off: Vector3 = body - stone.at
		if Vector2(off.x, off.z).length() < 1.3 and absf(off.y) < 2.6 and clock - stone.done > 1.5:
			_ring_stone(stone)
	# Colour where you come down, more the further you fell.
	if player.is_on_floor():
		if fall > 9.0:
			var strength := clampf(fall / 22.0, 0.5, 2.0)
			burst(player_at + Vector3(0, 0.15, 0), Journey.BONE * 0.55, strength)
			_sing(randi() % 3, 0.5)
		fall = 0.0
	else:
		fall = maxf(0.0, -player.velocity.y)

func _ring_stone(stone: Dictionary) -> void:
	_light(stone)
	_sing(stone.note)
	burst(stone.at, Journey.accent(Journey.along(stone.at, world.home)), 0.9)

# A shot that lands near a stone makes it sing.
func shot(at: Vector3, radius: float) -> void:
	for stone in singers:
		if stone.at.distance_to(at) < maxf(1.4, radius) and clock - stone.done > 0.25:
			_ring_stone(stone)

# What drifts about, by where you are: nothing at the start, a few pale things far out,
# eyes below, and a crowd of colour only on the moon and the planets.
func _dress_air(eye: Vector3, _delta: float) -> void:
	var kind := 0
	var one := Journey.BONE * 0.5
	var two := Journey.accent(Journey.along(eye, world.home))
	var strength := maxf(0.0, Journey.along(eye, world.home) - 0.15) * 0.8
	var layer = world.layer_at(eye)
	if layer == world.depths:
		var zone: Dictionary = world.depths._zone(eye)
		var hell: bool = eye.y < world.height_of(world.HELL_FROM)
		one = zone.rim
		two = Color(1.0, 0.08, 0.02) if hell else Journey.BLOOD * 2.0
		kind = 4
		strength = 0.7
	elif world.space and layer == world.space:
		var planet: Dictionary = world.space._near(eye)
		if not planet.is_empty():
			one = planet.glow
			two = planet.crust[2]
			kind = {"MARS": 3, "JUPITER": 2, "SATURN": 2, "THE ROT": 1, "OSIS": 4}[planet.name]
			strength = 1.5
	elif world.on_moon:
		kind = 4
		one = Color(0.55, 0.12, 0.85)
		two = Color(0.25, 0.8, 0.15)
		strength = 0.9
	elif world.biome != Biomes.PLAIN:
		kind = world.biome
		one = Journey.SIGNATURE[world.biome]
		two = one * 0.5
		strength = 0.35
	var material := _material("life")
	material.set_shader_parameter("kind", float(kind))
	material.set_shader_parameter("one", Vector3(one.r, one.g, one.b))
	material.set_shader_parameter("two", Vector3(two.r, two.g, two.b))
	material.set_shader_parameter("strength", strength)
	if life:
		life.visible = strength > 0.0
	# Weather: dead leaves in the jungle, paper at the rave, ash in the glitch.
	var weather_kind := 0
	if layer == null and not world.on_moon:
		weather_kind = world.biome
	var weather_one: Color = [Color.BLACK, Journey.MOSS, Journey.SIGNATURE[2] * 0.4, Journey.BONE * 0.4, Journey.SIGNATURE[4], Color(0.9, 0.95, 1.0) * 0.8, Journey.SIGNATURE[6] * 0.5, Journey.SIGNATURE[7] * 0.7, Color(0.7, 0.03, 0.04)][weather_kind]
	var weather_two: Color = [Color.BLACK, Journey.RUST * 0.5, Journey.BONE * 0.25, Journey.CONCRETE, Journey.BONE, Color(0.6, 0.75, 0.95) * 0.7, Color(0.3, 0.9, 0.9) * 0.5, Color(1.0, 0.9, 0.1) * 0.6, Color(0.3, 0.0, 0.02)][weather_kind]
	var weather_material := _material("weather")
	weather_material.set_shader_parameter("kind", float(weather_kind))
	weather_material.set_shader_parameter("one", Vector3(weather_one.r, weather_one.g, weather_one.b))
	weather_material.set_shader_parameter("two", Vector3(weather_two.r, weather_two.g, weather_two.b))
	weather_material.set_shader_parameter("density", 0.0 if weather_kind == 0 else 1.0)
	if weather:
		weather.visible = weather_kind != 0

# Now and then the sky does something. Timed by the clock, so a room sees it together.
func _sky_event(eye: Vector3) -> void:
	var now: float = Time.get_unix_time_from_system() + world.look_index * 17.0
	var turn := int(now / EVENT_EVERY)
	var into := fmod(now, EVENT_EVERY)
	var amount := 0.0
	if into < EVENT_LASTS:
		amount = smoothstep(0.0, 3.0, into) * (1.0 - smoothstep(EVENT_LASTS - 4.0, EVENT_LASTS, into))
	var kind := posmod(turn, EVENT_NAMES.size())
	# The eye may open anywhere; the colourful ones are only seen once colour is earned.
	var earned := Journey.vivid(eye, world.home, world.on_moon or world.layer_at(eye) == world.space)
	if kind != 0:
		amount *= smoothstep(0.2, 1.0, earned)
	var sky: ShaderMaterial = Air.sky_material(world.look_index)
	sky.set_shader_parameter("event_kind", float(kind))
	sky.set_shader_parameter("event_amount", amount)
	sky.set_shader_parameter("event_time", into)
	if amount > 0.2 and event_shown != turn and eye.y > 0.0 and game.game_state == "playing":
		event_shown = turn
		game._narrate(EVENT_NAMES[kind], 2.5, 2)
		_sing(0, 0.45)
		_sing(2, 0.45)

func reset() -> void:
	chain = 0
	fall = 0.0
