extends RefCounted
# Raised highways through the city, with traffic on them. Each is a closed loop that
# winds over the rooftops, so it never starts or stops: one smooth ribbon of tarmac and
# walls, with its collision laid along it. Cars keep a timetable by the wall clock, so
# everyone in a room sees the same ones, and the same ones can run you over.

const Batch = preload("res://sky/batch.gd")
const Autos = preload("res://sky/autos.gd")
const RoadDress = preload("res://sky/road_dress.gd")

const WIDTH := 15.0
const THICK := 1.4
const PERIOD := 3600.0          # the timetable repeats hourly
const SPEED := 36.0             # metres a second, before each lane's own pace
const LANES := [-5.4, -2.8, 2.8, 5.4]   # across the road; the median is in the middle
const PACES := [0.9, 1.2, 1.2, 0.9]     # one pace to a lane, so cars never overtake
const CAR_GAP := 80.0           # about this far between cars in a lane
const PYLON_EVERY := 150.0
const STATIONS := 110           # points round each loop
const CLEAR := 3.0              # towers keep this far from the edge of the deck
const LAMP_GAP := 27.0          # about this far between lamps; each loop has a whole number of them

# Tarmac and lane lines come from where on the deck a point is (UV.x along it, UV.y across),
# so there is no loose paint geometry to flicker against the road.
const ROAD_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint = vec3(1.0);
uniform float migration = 0.0;
uniform float lamp_gap = 27.0;
uniform vec3 lamp : source_color;
uniform vec3 belly : source_color;
uniform vec3 second : source_color;
uniform sampler2D aggregate : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 facing;
varying vec2 where;
void vertex() {
	facing = NORMAL;
	where = UV;
}
float line(float d, float w) { float f = fwidth(d) + 0.0001; return 1.0 - smoothstep(w, w + f * 1.5, abs(d)); }
void fragment() {
	float up = step(0.9, facing.y);
	float across = abs(where.y);
	float far = length(VERTEX);
	if (facing.y < -0.5) {
		// From underneath: coffers between the ribs, each with a flower in it.
		vec2 c = vec2(fract(where.x / 4.5) - 0.5, fract(where.y / 3.75) - 0.5);
		float edge = max(abs(c.x), abs(c.y));
		float a = atan(c.x, c.y);
		float flower = length(c) - 0.26 - 0.1 * cos(a * 6.0);
		vec3 col = mix(belly * 0.75, belly * 0.4, smoothstep(0.40, 0.43, edge));
		col = mix(col, second, 1.0 - smoothstep(0.0, 0.02 + fwidth(flower), flower));
		ALBEDO = col * tint;
		EMISSION = lamp * (1.0 - smoothstep(0.06, 0.09, length(c))) * 0.7 * tint;
		ROUGHNESS = 0.9;
	} else {
		float stain = texture(aggregate, where * vec2(0.024, 0.14)).r;
		float grit = texture(aggregate, where * 0.45).r;
		vec3 tar = texture(stone, where * 0.24).rgb;
		// A second, larger look at the same stone, so it does not repeat down the road.
		tar = mix(tar, texture(stone, where * 0.071 + 0.37).rgb, 0.4);
		float wear = clamp(stain * 0.65 + grit * 0.35, 0.0, 1.0);
		float dash = step(fract(where.x / 9.0), 0.42);
		float lane = line(across - 4.1, 0.075) * dash;
		float edge = line(across - 6.62, 0.08);
		float median = max(line(across - 0.98, 0.05), line(across - 1.22, 0.05));
		float worn = 0.5 + 0.5 * smoothstep(0.22, 0.5, wear);
		// Arrows, one to a lane, every hundred metres or so, pointing the way it runs.
		vec2 q = vec2(mod(where.x, 108.0) - 54.0, abs(across - 4.1) - 1.3);
		if (where.y < 0.0) q.x = -q.x;
		float shaft = step(abs(q.y), 0.09) * step(abs(q.x + 0.8), 1.4);
		float head = step(abs(q.y), (2.2 - q.x) * 0.26) * step(0.6, q.x) * step(q.x, 2.2);
		float arrow = max(shaft, head);
		// Cat's eyes on the lane line, awake when somebody looks along them.
		float eye = (1.0 - smoothstep(0.05, 0.10, length(vec2((fract(where.x / 9.0 + 0.29) - 0.5) * 9.0, across - 4.1))));
		float paint = max(max(max(lane, edge), median), arrow) * up * worn;
		float offset = min(abs(across - 5.4), abs(across - 2.8));
		float rubber = (1.0 - smoothstep(0.08, 0.42, abs(offset - 0.75 + (stain - 0.5) * 0.2))) * up;
		float gutter = (1.0 - smoothstep(0.4, 1.0, across)) + smoothstep(6.6, 7.2, across);
		float near = 1.0 - smoothstep(45.0, 185.0, far);
		float joint = (1.0 - smoothstep(0.03, 0.08, abs(fract(where.x / 27.0) - 0.5) * 27.0)) * near;
		// Tar run into the cracks.
		float crack = (1.0 - smoothstep(0.0, 0.035, abs(texture(aggregate, where * vec2(0.021, 0.047) + 0.3).r - 0.5))) * near * step(0.52, stain);
		vec3 tarmac = tar * vec3(0.36, 0.37, 0.42) * (0.62 + stain * 0.7);
		tarmac *= (1.0 - rubber * 0.32) * (1.0 - gutter * 0.4 * up) * (1.0 - crack * 0.6);
		vec3 stripe = mix(vec3(0.80, 0.79, 0.74), vec3(0.96, 0.58, 0.10), median);
		vec3 col = mix(tarmac, stripe, paint * 0.9) * (1.0 - joint * 0.7);
		// The light each lamp lays on it.
		float s = (fract(where.x / lamp_gap) - 0.5) * lamp_gap;
		float pool = exp(-(s * s / 46.0 + (across - 3.6) * (across - 3.6) / 11.0)) * up;
		float verge = smoothstep(4.5, 7.2, across + sin(where.x * 0.4) * 0.58 + wear);
		float tracks = abs(sin(where.y * 1.3 + sin(where.x * 0.14) * 0.4));
		vec3 soil = mix(vec3(0.18, 0.082, 0.032), vec3(0.37, 0.21, 0.086), wear * 0.46 + tracks * 0.43);
		col = mix(col, mix(soil, vec3(0.066, 0.19, 0.023), verge), migration);
		ALBEDO = col * tint;
		vec3 bump = texture(relief, where * 0.24).xyz * 2.0 - 1.0;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump.x, 0.0, bump.y, 0.0)).xyz * near * up * 0.55);
		ROUGHNESS = mix(0.78 - rubber * 0.3 - paint * 0.2, 0.95, migration);
		EMISSION = (col * 1.5 + 0.02) * lamp * pool * 1.05 + (stripe * paint * 0.08 + lamp * eye * up * 0.9) * (1.0 - migration);
	}
}
"""

# The walls along it: panels with a row of petals on them, a coping, and a seam of light at the foot.
const WALL_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint = vec3(1.0);
uniform vec3 base : source_color;
uniform vec3 second : source_color;
uniform vec3 trim : source_color;
uniform vec3 lamp : source_color;
uniform sampler2D aggregate : filter_linear_mipmap, repeat_enable;
varying vec3 facing;
varying vec2 where;
void vertex() { facing = NORMAL; where = UV; }
void fragment() {
	float grit = texture(aggregate, where * vec2(0.3, 0.5)).r * 0.5 + texture(aggregate, where * vec2(0.03, 0.2)).r * 0.5;
	float tone = 0.62 + 0.66 * grit;
	vec3 col = trim * 0.85;
	float lit = 0.0;
	if (abs(facing.y) < 0.5) {
		float v = (where.y - 0.7) / 1.1;
		float u = abs(fract(where.x / 1.5) * 2.0 - 1.0);
		float leaf = (1.0 - (v - 0.18) / 0.62) - pow(u, 1.7);
		float inside = step(0.18, v) * step(v, 0.80);
		float f = fwidth(leaf) + 0.001;
		col = base;
		col = mix(col, second, smoothstep(0.0, f * 1.5, leaf) * inside);
		col = mix(col, trim, (1.0 - smoothstep(0.04, 0.04 + f, abs(leaf - 0.4))) * inside);
		col = mix(col, trim, step(0.84, v));
		// A pier every fourth petal.
		col = mix(col, trim * 0.8, step(abs(fract(where.x / 6.0) - 0.5) * 6.0, 0.16));
		lit = step(0.06, v) * step(v, 0.13);
		tone *= mix(0.6, 1.0, smoothstep(0.0, 0.45, v));
	}
	ALBEDO = col * tone * tint;
	EMISSION = lamp * lit * 0.85 * tint;
	ROUGHNESS = 0.85;
}
"""

# The loops. y is the height of the middle of the deck; the points run round in order.
static var loops: Array = []
static var reach := 1.0          # a world can draw the loops in closer (City to Moon: 0.6)
static var bays: Array = []      # [loop, station] pairs: a lay-by off the inner side, no wall there

# Set before anything asks where the roads are: the size of the loops and where the lay-bys are.
static func configure(scale: float, lay_bys: Array) -> void:
	reach = scale
	bays = lay_bys
	loops = []
	_near_cache = {}

static func _make_loops() -> void:
	if not loops.is_empty():
		return
	var specs := [
		{"y": 548.0, "point": func(t: float) -> Vector2: return Vector2(cos(t), sin(t)) * (430.0 + 70.0 * sin(3.0 * t + 0.6))},
		{"y": 572.0, "point": func(t: float) -> Vector2: return Vector2(180.0 + 460.0 * cos(t) + 40.0 * sin(2.0 * t), -40.0 + 300.0 * sin(t) + 35.0 * cos(3.0 * t))},
	]
	for spec in specs:
		var pts := PackedVector2Array()
		for k in STATIONS:
			pts.append(spec.point.call(TAU * k / STATIONS) * reach)
		var cum := PackedFloat32Array()
		var norms := PackedVector2Array()
		var total := 0.0
		for k in STATIONS:
			cum.append(total)
			total += pts[k].distance_to(pts[(k + 1) % STATIONS])
		for k in STATIONS:
			var along := (pts[(k + 1) % STATIONS] - pts[(k + STATIONS - 1) % STATIONS]).normalized()
			norms.append(Vector2(-along.y, along.x))
		loops.append({"y": spec.y, "pts": pts, "cum": cum, "norms": norms, "total": total})

static var _near_cache: Dictionary = {}

# How far a point is from a loop's middle line, across the ground.
static func _across(loop: Dictionary, at: Vector2) -> float:
	var best := INF
	var pts: PackedVector2Array = loop.pts
	for k in STATIONS:
		var a := pts[k]
		var b := pts[(k + 1) % STATIONS]
		var ab := b - a
		var t := clampf((at - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, at.distance_to(a + ab * t))
	return best

# Whether a box (its middle and half sizes) is in the way of a road or its traffic.
static func hits(at: Vector3, half: Vector3) -> bool:
	_make_loops()
	var reach := maxf(half.x, half.z)
	for loop in loops:
		if absf(at.y - float(loop.y)) < 9.0 + half.y and _across(loop, Vector2(at.x, at.z)) < WIDTH * 0.5 + 3.0 + reach:
			return true
	return false

# A tower on a block this close to a road would stand in it: where the roads pass, the
# tower is cut short below the deck, so the road runs over its roof. INF if no road is near.
static func cap_at(middle: Vector2, tower_reach: float) -> float:
	_make_loops()
	var key := Vector3i(roundi(middle.x), roundi(middle.y), roundi(tower_reach))
	if _near_cache.has(key):
		return _near_cache[key]
	var cap := INF
	for loop in loops:
		if _across(loop, middle) < WIDTH * 0.5 + CLEAR + tower_reach:
			cap = minf(cap, float(loop.y) - 40.0)
	_near_cache[key] = cap
	return cap

# Where along a loop a distance is: the point on the ground, and which way it heads.
static func sample(loop: Dictionary, s: float) -> Dictionary:
	var cum: PackedFloat32Array = loop.cum
	var lo := 0
	var hi := STATIONS - 1
	while lo < hi:
		var mid := (lo + hi + 1) >> 1
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid - 1
	var pts: PackedVector2Array = loop.pts
	var norms: PackedVector2Array = loop.norms
	var a := pts[lo]
	var b := pts[(lo + 1) % STATIONS]
	var seg := maxf(a.distance_to(b), 0.001)
	var t := clampf((s - cum[lo]) / seg, 0.0, 1.0)
	var n := norms[lo].lerp(norms[(lo + 1) % STATIONS], t).normalized()
	return {"at": a.lerp(b, t), "side": n, "dir": (b - a) / seg}

# ---------------------------------------------------------------- building

var world
var cars: Array = []            # per loop: every car, {lane, offset, pace, forward, mm, i, pos}
static var aggregate: ImageTexture
var road_material: ShaderMaterial
var road_materials: Array = []   # the tarmac and the walls of every loop
var clock := 0.0
var cooldown := 0.0
var verges: Node3D               # the long grass a Jungle grows along the walls
var herd := false                # the Jungle look has turned the traffic into animals
var animal_meshes: Array = []    # 0 boar, 1 deer, 2 ox
var gallop := false              # the herd bounds along (a world that brings its own animals)

func build(owner_world) -> void:
	world = owner_world
	_make_loops()
	if not aggregate:
		var noise := FastNoiseLite.new()
		noise.seed = 433
		noise.frequency = 0.33
		noise.fractal_octaves = 3
		var grain := noise.get_seamless_image(128, 128)
		grain.generate_mipmaps()
		aggregate = ImageTexture.create_from_image(grain)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	for r in loops.size():
		var theme := _theme(r)
		var gap: float = float(loops[r].total) / roundf(float(loops[r].total) / LAMP_GAP)
		var tarmac := _surface(ROAD_CODE, theme)
		tarmac.set_shader_parameter("lamp_gap", gap)
		tarmac.set_shader_parameter("stone", load("res://art/surface/asphalt_02_a.jpg"))
		tarmac.set_shader_parameter("relief", load("res://art/surface/asphalt_02_n.jpg"))
		if r == 0: road_material = tarmac
		_build_road(loops[r], r, tarmac, _surface(WALL_CODE, theme))
		cars.append(_build_traffic(loops[r], rng))
		RoadDress.new().build(world, loops[r], r, theme, gap, bays.any(func(b): return b[0] == r))
	_build_verges()

# What a road is made of. A world can give each loop its own (road_theme).
func _theme(index: int) -> Dictionary:
	if world.has_method("road_theme"): return world.road_theme(index)
	return [{"base": Color("3b4660"), "second": Color("a8506a"), "trim": Color("dccba6"), "light": Color("ffc88a"), "leaf": [Color("3f7a48"), Color("6a9a4a"), Color("e88aa8")],
			"signs": ["THE MOON\nSTRAIGHT UP", "CITY\nALL LANES", "HELL\nEXIT BELOW", "HOME ROOF\nYOU KNOW THE WAY"]},
		{"base": Color("4a3a5c"), "second": Color("3f8a8c"), "trim": Color("e6d2b8"), "light": Color("9fe0ff"), "leaf": [Color("2f6a5a"), Color("b06ad0"), Color("4a8a6a")],
			"signs": ["RING ROAD\nAGAIN", "NO STOPPING\nTHERE IS NO REASON TO", "ORBIT\nKEEP CLIMBING", "SKY HARBOUR\nNEXT LEFT"]}][index % 2]

static var _codes := {}
func _surface(code: String, theme: Dictionary) -> ShaderMaterial:
	if not _codes.has(code):
		var shader := Shader.new()
		shader.code = code
		_codes[code] = shader
	var made := ShaderMaterial.new()
	made.shader = _codes[code]
	made.set_shader_parameter("aggregate", aggregate)
	for pair in [["base", "base"], ["belly", "base"], ["second", "second"], ["trim", "trim"], ["lamp", "light"]]:
		made.set_shader_parameter(pair[0], theme[pair[1]])
	road_materials.append(made)
	return made

func _build_verges() -> void:
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = RoadDress.grass()
	grass.instance_count = loops.size()*800
	var index := 0
	for loop in loops:
		for i in 400:
			var mark := sample(loop, loop.total*i/400.0)
			for side in [-1,1]:
				var at: Vector2 = mark.at+mark.side*side*7.28
				var size := 1.6+sin(i*1.72)*0.68
				var rot := Basis(Vector3.UP,atan2(-mark.dir.y,mark.dir.x))*Basis(Vector3.RIGHT,side*0.32)
				grass.set_instance_transform(index,Transform3D(rot*Basis.from_scale(Vector3(2.2,size,1.1)),Vector3(at.x,loop.y+THICK*0.5,at.y)))
				index+=1
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = grass
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Hidden inside a holder of its own: the worlds show and hide their direct children as you move.
	var holder := Node3D.new()
	holder.set_meta("whole", true)
	world.add_child(holder)
	verges = Node3D.new()
	verges.visible = false
	verges.add_child(shown)
	holder.add_child(verges)

# One station's cross-section point in the world.
static func _at(loop: Dictionary, k: int, across: float, up: float) -> Vector3:
	var p: Vector2 = loop.pts[k % STATIONS] + (loop.norms[k % STATIONS] as Vector2) * across
	return Vector3(p.x, up, p.y)

# A quad as two triangles that faces `outward`, at the given along-distances and offsets.
static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, uvs: Array) -> void:
	var order := [0, 1, 2, 0, 2, 3]
	if (b - a).cross(d - a).dot(outward) > 0.0:
		order = [0, 3, 2, 0, 2, 1]
	var corners := [a, b, c, d]
	tool.set_smooth_group(-1)
	for i in order:
		tool.set_uv(uvs[i])
		tool.add_vertex(corners[i])

# A long box along the road between two offsets and two heights: top and both sides.
static func _beam(tool: SurfaceTool, loop: Dictionary, k: int, s0: float, s1: float, across0: float, across1: float, y0: float, y1: float, underside := false) -> void:
	var j := k + 1
	var up := Vector3.UP
	var out: Vector3 = Vector3(loop.norms[k % STATIONS].x, 0.0, loop.norms[k % STATIONS].y)
	_quad(tool, _at(loop, k, across0, y1), _at(loop, j, across0, y1), _at(loop, j, across1, y1), _at(loop, k, across1, y1), up,
		[Vector2(s0, across0), Vector2(s1, across0), Vector2(s1, across1), Vector2(s0, across1)])
	_quad(tool, _at(loop, k, across1, y0), _at(loop, j, across1, y0), _at(loop, j, across1, y1), _at(loop, k, across1, y1), out,
		[Vector2(s0, y0), Vector2(s1, y0), Vector2(s1, y1), Vector2(s0, y1)])
	_quad(tool, _at(loop, k, across0, y0), _at(loop, j, across0, y0), _at(loop, j, across0, y1), _at(loop, k, across0, y1), -out,
		[Vector2(s0, y0), Vector2(s1, y0), Vector2(s1, y1), Vector2(s0, y1)])
	if underside:
		# Without this the cars show through the road from below.	
		_quad(tool, _at(loop, k, across0, y0), _at(loop, j, across0, y0), _at(loop, j, across1, y0), _at(loop, k, across1, y0), -up,
			[Vector2(s0, across0), Vector2(s1, across0), Vector2(s1, across1), Vector2(s0, across1)])

func _build_road(loop: Dictionary, index: int, tarmac: Material, wall_material: Material) -> void:
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := WIDTH * 0.5
	var body := StaticBody3D.new()
	body.set_meta("road", true)
	body.position = Vector3(0, loop.y, 0)
	for k in STATIONS:
		var s0: float = loop.cum[k]
		var s1: float = s0 + (loop.pts[k] as Vector2).distance_to(loop.pts[(k + 1) % STATIONS])
		_beam(deck, loop, k, s0, s1, -half, half, -THICK * 0.5, THICK * 0.5, true)
		var top := THICK * 0.5
		_beam(walls, loop, k, s0, s1, -0.4, 0.4, top, top + 1.0)
		var bay := [index, k] in bays
		if not bay:
			_beam(walls, loop, k, s0, s1, half - 0.5, half, top, top + 1.1)
		_beam(walls, loop, k, s0, s1, -half, -half + 0.5, top, top + 1.1)
		# Collision: a box along this stretch, a little long so bends leave no cracks.
		var a: Vector2 = loop.pts[k]
		var b: Vector2 = loop.pts[(k + 1) % STATIONS]
		var middle := (a + b) * 0.5
		var heading := atan2(-(b - a).y, (b - a).x)
		var length := a.distance_to(b) + 3.0
		# The deck runs a little long so bends leave no cracks underfoot.
		var deck_shape := CollisionShape3D.new()
		var deck_box := BoxShape3D.new()
		deck_box.size = Vector3(length, THICK, WIDTH)
		deck_shape.shape = deck_box
		deck_shape.position = Vector3(middle.x, 0.0, middle.y)
		deck_shape.rotation.y = heading
		body.add_child(deck_shape)
		# The walls and median run exactly between their own points at the two stations (each
		# station's own across-direction), so on a bend no piece ends out in a lane for a car to
		# hit head-on; a short post at each joint closes the gap on the outside of the bend.
		var lines := [[0.0, 0.8, 1.0, top + 0.5], [-half + 0.25, 0.5, 1.1, top + 0.55]]
		if not bay:
			lines.append([half - 0.25, 0.5, 1.1, top + 0.55])
		var k1 := (k + 1) % STATIONS
		for line in lines:
			var from: Vector2 = a + (loop.norms[k] as Vector2) * line[0]
			var to: Vector2 = b + (loop.norms[k1] as Vector2) * line[0]
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(from.distance_to(to), line[2], line[1])
			shape.shape = box
			shape.position = Vector3((from.x + to.x) * 0.5, line[3], (from.y + to.y) * 0.5)
			shape.rotation.y = atan2(-(to - from).y, (to - from).x)
			body.add_child(shape)
			var post := CollisionShape3D.new()
			var post_shape := CylinderShape3D.new()
			post_shape.radius = line[1] * 0.5
			post_shape.height = line[2]
			post.shape = post_shape
			post.position = Vector3(to.x, line[3], to.y)
			body.add_child(post)
	deck.generate_normals()
	walls.generate_normals()
	var mesh := ArrayMesh.new()
	deck.commit(mesh)
	walls.commit(mesh)
	mesh.surface_set_material(0, tarmac)
	mesh.surface_set_material(1, wall_material)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.set_meta("whole", true)
	visual.custom_aabb = AABB(Vector3(-1200, -10, -1200), Vector3(2400, 40, 2400))
	body.add_child(visual)
	world.add_child(body)
	if world.has_method("floating_roads"): return   # the open world's roads stand on nothing
	# Piers down to the ground, spaced far apart: strong shapes, not a forest of them.
	var drop: float = float(loop.y) - THICK * 0.5
	var s := PYLON_EVERY * 0.5
	while s < float(loop.total):
		var spot := sample(loop, s)
		var at := Vector3(spot.at.x, drop * 0.5, spot.at.y)
		if _pier_ok(Vector2(at.x, at.z), index):
			var pier: StaticBody3D = world._body(world, at, 0.0, _box_shape(Vector3(6.0, drop, 6.0)), world.box_mesh(Vector3(6.0, drop, 6.0)), world.concrete)
			pier.set_meta("road", true)
		s += PYLON_EVERY

func _box_shape(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape

# A pier must not stand in another road, the railway, or a landmark.
func _pier_ok(at: Vector2, index: int) -> bool:
	for j in loops.size():
		if j != index and _across(loops[j], at) < WIDTH * 0.5 + 12.0:
			return false
	if absf(at.y - world.TRACK_Z) < 14.0 and absf(at.x) < world.TRACK_REACH + 14.0:
		return false
	return not world.Landmarks.blocks(Vector3(at.x, 0.0, at.y), 10.0)

# ---------------------------------------------------------------- traffic

# Every vehicle is one of Autos.LIST, all of a sort in one batch, each with its own paint.
func _build_traffic(loop: Dictionary, rng: RandomNumberGenerator) -> Array:
	var batches: Array = []
	var list: Array = []
	var per_lane := maxi(4, roundi(float(loop.total) / CAR_GAP))
	var counts: Array = []
	counts.resize(Autos.LIST.size())
	counts.fill(0)
	for l in LANES.size():
		for k in per_lane:
			# Most are cars; about one in five is a truck and one in eight a bus.
			var roll := rng.randf()
			var kind := 0 if roll < 0.67 else (1 if roll < 0.87 else 2)
			var look := Autos.pick(rng, kind)
			list.append({"migration": (k - k % 4) * float(loop.total) / per_lane + (k % 4)*10.5 + l*4.5, "lane": LANES[l], "offset": (k + rng.randf_range(0.1, 0.9)) * float(loop.total) / per_lane,
				"seg": 0, "pace": PACES[l], "forward": LANES[l] > 0.0, "colour": Autos.PAINTS[rng.randi() % Autos.PAINTS.size()], "pos": Vector3.ZERO,
				"kind": kind, "look": look, "half": Autos.HALF[kind], "i": counts[look]})
			counts[look] += 1
	for c in counts.size():
		if counts[c] == 0:
			batches.append(null)
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true          # white; without it this renderer hands the shader black
		many.use_custom_data = true
		many.mesh = Autos.mesh(c)
		many.instance_count = counts[c]
		var holder := MultiMeshInstance3D.new()
		holder.multimesh = many
		holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.custom_aabb = AABB(Vector3(-1200, float(loop.y) - 10.0, -1200), Vector3(2400, 30, 2400))
		world.add_child(holder)
		batches.append(many)
	for car in list:
		car.mm = batches[car.look]
		# Remembered so the same instances can be turned into animals and back again.
		car.mesh = car.mm.mesh
		car.mm.set_instance_color(car.i, Color.WHITE)
		car.mm.set_instance_custom_data(car.i, Autos.custom(car.colour))
	return list

# ---------------------------------------------------------------- the stampede

# A herd animal for the Jungle: an ox, a boar or a deer, one merged mesh each so a whole herd is
# one draw call per kind. Built from boxes, but proportioned like the animal: heavy shoulders, a real
# neck and head, four legs under it and the horns, tusks or antlers that name it.
func _animal_mesh(kind: int) -> ArrayMesh:
	var colours := [Color(0.16, 0.13, 0.11), Color(0.22, 0.16, 0.11), Color(0.14, 0.12, 0.105)]
	var scale: float = [1.0, 1.15, 1.35][kind]
	var parts: Array = []
	if kind == 0:
		parts = [[Vector3(1.9, 1.0, 1.0), Vector3(0, 0.95, 0), Vector3.ZERO],
			[Vector3(0.9, 0.8, 0.8), Vector3(0, 0.85, 0.9), Vector3(0.2, 0, 0)],
			[Vector3(0.5, 0.4, 0.45), Vector3(0, 0.78, 1.25), Vector3.ZERO],
			[Vector3(0.12, 0.3, 0.12), Vector3(-0.25, 0.65, 1.3), Vector3(-0.5, 0, 0)],
			[Vector3(0.12, 0.3, 0.12), Vector3(0.25, 0.65, 1.3), Vector3(0.5, 0, 0)],
			[Vector3(0.12, 0.2, 0.7), Vector3(0, 1.05, -0.85), Vector3(0.5, 0, 0)]]
	elif kind == 1:
		parts = [[Vector3(1.5, 0.9, 0.8), Vector3(0, 1.5, 0), Vector3.ZERO],
			[Vector3(0.5, 0.9, 0.5), Vector3(0, 2.0, 0.6), Vector3(0.25, 0, 0)],
			[Vector3(0.42, 0.36, 0.7), Vector3(0, 2.35, 1.0), Vector3.ZERO],
			[Vector3(0.1, 0.9, 0.1), Vector3(-0.18, 2.85, 0.95), Vector3(-0.3, 0, -0.4)],
			[Vector3(0.1, 0.9, 0.1), Vector3(0.18, 2.85, 0.95), Vector3(0.3, 0, 0.4)],
			[Vector3(0.1, 0.6, 0.1), Vector3(0, 2.7, 0.8), Vector3(0, 0, 0.3)],
			[Vector3(0.14, 0.24, 0.7), Vector3(0, 1.75, -0.7), Vector3(0.4, 0, 0)]]
	else:
		parts = [[Vector3(2.3, 1.4, 1.3), Vector3(0, 1.35, 0), Vector3.ZERO],
			[Vector3(1.0, 1.0, 0.9), Vector3(0, 1.2, 1.0), Vector3(0.15, 0, 0)],
			[Vector3(0.6, 0.5, 0.6), Vector3(0, 1.15, 1.5), Vector3.ZERO],
			[Vector3(0.16, 0.5, 0.16), Vector3(-0.4, 1.5, 1.45), Vector3(-0.6, 0, 0)],
			[Vector3(0.16, 0.5, 0.16), Vector3(0.4, 1.5, 1.45), Vector3(0.6, 0, 0)],
			[Vector3(0.16, 0.3, 0.8), Vector3(0, 1.55, -0.9), Vector3(0.35, 0, 0)]]
	# Four legs under every body, from the shoulder down to the road.
	for lx in [-0.55, 0.55]:
		for lz in [-0.55, 0.7]:
			parts.append([Vector3(0.31, 1.3, 0.35), Vector3(lx * scale*0.73, 0.58 * scale, lz * scale*0.84), Vector3.ZERO])
	var mesh := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var form := SphereMesh.new()
		form.radial_segments = 8
		form.rings = 4
		form.radius = 0.5
		form.height = 1
		var size: Vector3 = part[0]
		if part == parts[0]:
			size = Vector3(size.z*1.25,size.y*1.18,size.x)
		var turn: Vector3 = part[2]
		tool.append_from(form,0,Transform3D(Basis(Vector3.RIGHT,turn.x)*Basis(Vector3.FORWARD,turn.z)*Basis.from_scale(size*scale),part[1]))
	tool.commit(mesh)
	var coat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform vec3 coat : source_color;
void vertex(){
	float stride = TIME*13.0+float(INSTANCE_ID)*2.4;
	float hoof = 1.0-smoothstep(0.08,0.78,VERTEX.y);
	float beat = sin(stride+2.1*sign(VERTEX.x)+1.6*sign(VERTEX.z));
	VERTEX.z += hoof*beat*0.54;
	VERTEX.y += hoof*max(0.0,cos(stride+sign(VERTEX.x)*2.1))*0.25+abs(sin(stride))*0.128;
}
void fragment(){ ALBEDO=coat; ROUGHNESS=0.86; }
"""
	coat.shader = shader
	coat.set_shader_parameter("coat",colours[kind].lightened(0.12))
	mesh.surface_set_material(0,coat)
	return mesh

# Swap every instance between its car and its animal. The MultiMeshes are kept: only the mesh they
# draw changes, so nothing is added to the world and nothing is freed.
func _dress_traffic(as_herd: bool) -> void:
	herd = as_herd
	if verges:
		verges.visible = herd
	if animal_meshes.is_empty() and world.has_method("herd_meshes"):
		animal_meshes = world.herd_meshes()
		gallop = true
	if animal_meshes.is_empty():
		for kind in 3:
			animal_meshes.append(_animal_mesh(kind))
	for list in cars:
		for car in list:
			var many: MultiMesh = car.mm
			if many == null:
				continue
			many.mesh = animal_meshes[int(car.kind)] if as_herd else car.mesh
			car.half = [2.8, 3.4, 3.8][int(car.kind)] if as_herd else Autos.HALF[int(car.kind)]

# ---------------------------------------------------------------- every frame

func update(delta: float, game) -> void:
	clock = fposmod(Time.get_unix_time_from_system(), PERIOD)
	# When the city turns to jungle, its traffic turns to herds on the same roads. Only the instanced
	# meshes change, so driving, hijacking and the bay are untouched.
	if world:
		var jungle: float = float(world.get("look_mix").x) if world.get("look_mix") != null else 0.0
		for made in road_materials: made.set_shader_parameter("migration", jungle)
		if (jungle > (0.32 if herd else 0.44)) != herd:
			_dress_traffic(jungle > 0.45)
	if world and "tint_now" in world:
		var tint: Color = world.tint_now
		for made in road_materials: made.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	cooldown = maxf(0.0, cooldown - delta)
	var feet := Vector3.INF
	var playing: bool = game != null and game.player != null and game.game_state == "playing" and cooldown <= 0.0 and game.get("driving") == null
	var drives: Array = []
	if world and world.get("vehicles") and world.vehicles:
		for body in world.vehicles.drivable:
			if is_instance_valid(body):
				drives.append(body.global_position)
	if playing:
		feet = game.player.global_position
	for r in loops.size():
		var loop: Dictionary = loops[r]
		var total: float = loop.total
		var near_deck: bool = playing and feet.y > float(loop.y) - 2.0 and feet.y < float(loop.y) + 6.0
		var cum: PackedFloat32Array = loop.cum
		var lpts: PackedVector2Array = loop.pts
		var lnorms: PackedVector2Array = loop.norms
		var deck_y: float = float(loop.y) + THICK * 0.5
		for car in cars[r]:
			if float(car.get("gone", 0.0)) > 0.0:
				car.gone = float(car.gone) - delta
				(car.mm as MultiMesh).set_instance_transform(car.i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -1000, 0)))
				continue
			var s := fposmod(float(car.migration if herd else car.offset) + clock * SPEED * float(car.pace), total)
			var fwd: bool = car.forward
			var d := s if fwd else total - s
			# Walk the remembered segment to where this distance is (it moves little per frame).
			var lo: int = car.seg
			while lo < STATIONS - 1 and cum[lo + 1] <= d:
				lo += 1
			while lo > 0 and cum[lo] > d:
				lo -= 1
			car.seg = lo
			var nx := (lo + 1) % STATIONS
			var a := lpts[lo]
			var ab := lpts[nx] - a
			var seg := maxf(ab.length(), 0.001)
			var t := clampf((d - cum[lo]) / seg, 0.0, 1.0)
			var side := lnorms[lo].lerp(lnorms[nx], t).normalized()
			var dir := ab / seg
			if not fwd:
				dir = -dir
			var ground: Vector2 = a + ab * t + side * float(car.lane)
			var pos := Vector3(ground.x, deck_y - (0.4 if herd else 0.0), ground.y)
			car.pos = pos
			car.dir = Vector3(dir.x, 0.0, dir.y)
			# Timetabled traffic cannot brake, so where a drivable car stands in its lane it
			# leaves the road for that stretch rather than drive through it.
			var basis := Basis(Vector3.UP, atan2(-dir.y, dir.x) + (PI*0.5 if herd else 0.0))
			for body in drives:
				if absf(body.y - pos.y) < 3.0 and Vector2(body.x - pos.x, body.z - pos.z).length() < float(car.half) + 3.0:
					basis = basis.scaled(Vector3.ZERO)
			if herd and gallop:
				var beat: float = clock * (7.0 if int(car.kind) else 10.0) + car.i * 1.7
				pos.y += absf(sin(beat)) * 0.55
				basis = basis * Basis(Vector3.RIGHT, cos(beat) * 0.09)
			(car.mm as MultiMesh).set_instance_transform(car.i, Transform3D(basis, pos))
			var rel := Vector2(feet.x, feet.z) - ground
			if near_deck and absf(rel.dot(dir)) < float(car.half) and absf(rel.dot(Vector2(-dir.y, dir.x))) < 2.0:
				var heading := Vector3(dir.x, 0.0, dir.y)
				game._player_damage(30, feet, true, 0)
				game.player.velocity = heading * 20.0 + Vector3(0.0, 11.0, 0.0)
				cooldown = 1.2
				near_deck = false
				playing = false

# The traffic car nearest a point within reach (on its deck), taken off the road for a while:
# its place, heading and kind, for a drivable car to be made in its stead. Empty if none.
func take_near(at: Vector3, within: float, away_for: float) -> Dictionary:
	var best := near(at, within)
	if best.is_empty():
		return {}
	best.gone = away_for
	return {"pos": best.pos, "dir": best.dir, "kind": best.kind, "colour": best.colour, "look": best.look, "speed": SPEED * float(best.pace)}

# The prompt and the actual handoff must agree, including during Jungle.
func near(at: Vector3, within: float) -> Dictionary:
	var best := {}
	if herd:
		return best   # an animal is not a car to get into
	var best_d := within
	for list in cars:
		for car in list:
			if float(car.get("gone", 0.0)) > 0.0 or not car.has("dir"):
				continue
			var d: float = (car.pos as Vector3).distance_to(at)
			if d < best_d:
				best = car
				best_d = d
	return best
