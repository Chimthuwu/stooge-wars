extends Node3D
# The eye: the one image that runs through all of Journey, from the grate over the place you wake to
# platform zero. Two things:
#   cluster()     wet eyes of all sizes grown out of stone. Each turns to follow you and blinks in its
#                 own time; it is all in one shader, so a cluster is one draw call and no script.
#   the Great Eye hung in a cage of broken rings out past the climb. It is there once Hell is open, it
#                 never looks away, and it is never where you left it: it only moves when you are not
#                 looking at it.
# Nothing here is solid, lit or a threat. Positions come from fixed numbers, so it is always the same.

const EYE := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
uniform float dread = 0.2;
uniform vec3 iris : source_color = vec3(0.86, 0.2, 0.03);
uniform float glow = 1.0;
uniform float great = 0.0;        // the one out there: slower to blink, never shut for long
varying vec3 centre;
varying vec3 out_n;
varying float salt;
float h(float n) { return fract(sin(n) * 43758.5453); }
void vertex() {
	centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	out_n = (MODEL_MATRIX * vec4(VERTEX, 0.0)).xyz;
	salt = h(dot(floor(centre * 8.0), vec3(1.31, 2.17, 0.73)) * (1.0 - great));
}
void fragment() {
	vec3 n = normalize(out_n);
	vec3 look = normalize(CAMERA_POSITION_WORLD - centre);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), look) + vec3(0.0001, 0.0, 0.0));
	vec3 up = cross(look, right);
	// Small quick starts, as a living eye has.
	float tick = floor(TIME * (1.1 + salt) + salt * 9.0);
	vec2 start = (vec2(h(tick + salt * 7.0), h(tick * 1.7 + salt * 3.0)) - 0.5) * 0.12 * (1.0 - great * 0.7);
	vec2 p = vec2(dot(n, right), dot(n, up));
	vec2 q = p - start;
	float r = length(q);
	float a = atan(q.y, q.x);
	vec3 white = mix(vec3(0.8, 0.76, 0.6), vec3(0.55, 0.12, 0.08), smoothstep(0.45, 0.95, length(p)));
	// Burst vessels, running in from the rim.
	float vein = abs(sin(a * 9.0 + salt * 20.0 + sin(r * 13.0 + salt * 5.0) * 0.9));
	white = mix(white, vec3(0.5, 0.02, 0.02), (1.0 - smoothstep(0.02, 0.16, vein)) * smoothstep(0.42, 0.7, r));
	float ring = 0.46;
	vec3 colour = mix(iris * (0.55 + 0.75 * abs(sin(a * 21.0 + salt * 9.0))), iris * vec3(1.5, 2.2, 2.0), smoothstep(0.3, 0.1, r) * 0.6);
	colour = mix(colour, vec3(0.05, 0.0, 0.0), smoothstep(ring - 0.1, ring, r));
	vec3 c = mix(colour, white, smoothstep(ring - 0.015, ring + 0.015, r));
	// A slit, wider the worse you are.
	float wide = mix(0.07, 0.2, dread);
	c *= smoothstep(0.0, 0.04, length(q / vec2(wide, 0.36)) - 1.0);
	c += vec3(0.8) * (1.0 - smoothstep(0.05, 0.075, length(p - vec2(-0.2, 0.26)))) * 0.7;
	// Lids.
	float cycle = fract(TIME * mix(0.16, 0.07, great) * (0.6 + salt) + salt);
	float open = smoothstep(0.0, 0.03, cycle) * (1.0 - smoothstep(0.955, 0.985, cycle));
	float gape = mix(0.62, 0.95, dread) * open * (1.0 - p.x * p.x * 1.15);
	float lid = smoothstep(gape - 0.03, gape + 0.02, abs(p.y));
	vec3 skin = vec3(0.13, 0.035, 0.03) * (0.5 + 0.5 * n.y + 0.35 * sin(p.y * 34.0 + salt * 6.0));
	c = mix(c, max(skin, vec3(0.012)), lid);
	c *= mix(1.0, 0.35, smoothstep(gape * 0.4, gape, abs(p.y)));
	ALBEDO = c * glow;
}
"""
# The cage is lit by what is in it and by nothing else.
const CAGE := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
varying vec3 at;
varying vec3 facing;
varying vec3 middle;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	middle = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}
void fragment() {
	vec3 to = normalize(middle - at);
	float lit = max(0.0, dot(facing, to));
	float edge = 0.12 * max(0.0, facing.y);
	float grain = 0.75 + 0.25 * sin(at.y * 0.9 + at.x * 1.7);
	ALBEDO = (vec3(0.035, 0.014, 0.012) * (0.6 + 0.4 * facing.y + 0.3 * facing.x) + vec3(0.6, 0.22, 0.09) * (lit * lit + edge) * grain) * COLOR.rgb;
}
"""

# What the cage is seen against: a haze of its own light, wide enough to read from the far end of the
# climb. Additive, behind the eye, so it never washes the eye itself out.
const HALO := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, blend_add;
uniform float glow = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float halo = pow(max(0.0, 1.0 - r), 2.8);
	// Faint rings in the haze: light has been going round this thing a long time.
	float ring = smoothstep(0.025, 0.0, abs(r - 0.34)) + smoothstep(0.025, 0.0, abs(r - 0.62)) * 0.55 + smoothstep(0.025, 0.0, abs(r - 0.86)) * 0.3;
	vec3 tint = mix(vec3(0.55, 0.14, 0.05), vec3(0.32, 0.1, 0.42), smoothstep(0.1, 0.9, r));
	ALBEDO = tint * (halo * 0.42 + ring * 0.18 * (1.0 - r)) * glow;
	ALPHA = clamp(halo + ring * 0.45 * (1.0 - r), 0.0, 1.0) * glow;
}
"""

static var shader: Shader
static var small: ShaderMaterial
static var ball: SphereMesh

static func material() -> ShaderMaterial:
	if small == null:
		shader = Shader.new()
		shader.code = EYE
		small = ShaderMaterial.new()
		small.shader = shader
		small.set_shader_parameter("glow", 0.5)
		ball = SphereMesh.new()
		ball.radial_segments = 20
		ball.rings = 10
	return small

# A clutch of them on a face: `out` is the way the stone faces. Bigger ones in the middle, half sunk.
static func cluster(parent: Node, at: Vector3, out: Vector3, spread: float, count: int, biggest: float, salt: float) -> MultiMeshInstance3D:
	material()
	var n := out.normalized()
	var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var over := side.cross(n)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = ball
	many.instance_count = count
	for i in count:
		var a := i * 2.39996 + salt
		var r := spread * sqrt(float(i) / maxi(1, count))
		var wild := fposmod(sin(i * 12.9898 + salt * 78.233) * 43758.5453, 1.0)
		var size := biggest * (1.0 if i == 0 else lerpf(0.22, 0.6, wild))
		var where := at + (side * cos(a) + over * sin(a)) * r - n * size * 0.25
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size * 2.0), where))
	var node := MultiMeshInstance3D.new()
	node.name = "Eyes"
	node.multimesh = many
	node.material_override = small
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 170.0
	node.set_meta("whole", true)
	node.add_to_group("hell_eyes")
	parent.add_child(node)
	return node

# ---------------------------------------------------------------- where they are

# In the level, on their way up with you: few and hidden below, thick and unhidden at the top.
static func place(level, root: Node3D) -> void:
	# The eye over the throne deck, in the dark where you wake: nothing stands between it and you.
	cluster(root, level.at(0, 14.35, 0), Vector3.DOWN, 0.1, 1, 1.25, 1.0)
	# The tunnel: in the corners, at knee height and over your head.
	for e in [[-6.9, 2.2, -33.0, 1.0, 5], [6.9, 5.2, -50.0, -1.0, 7], [-6.9, 4.4, -72.0, 1.0, 9], [6.9, 1.4, -82.0, -1.0, 6], [-6.9, 5.8, -101.0, 1.0, 13]]:
		cluster(root, level.at(e[0], e[1], e[2]), Vector3(e[3], 0, 0), 1.1, e[4], 0.34, e[2])
	# The ossuary: in the middle of the star.
	cluster(root, level.at(0, 6.2, -156.95), Vector3.BACK, 0.1, 1, 1.15, 5.0)
	for x in [-1.0, 1.0]:
		cluster(root, level.at(x * 21.9, 8.0, -150), Vector3(-x, 0, 0), 2.0, 15, 0.45, 8.0 + x)
	# The islands, and the domain: one on every corner, facing in.
	for c in [Vector2(-15, -15), Vector2(15, -15), Vector2(-15, 15), Vector2(15, 15)]:
		cluster(root, level.at(150 + c.x, 21.9, c.y), Vector3.UP, 0.1, 1, 1.1, c.x + c.y * 2.0)
	for c in [Vector2(-34, -34), Vector2(34, -34), Vector2(-34, 34), Vector2(34, 34)]:
		# Set the eyes into the inward-facing vertical faces of the corner pillars, not flat on top.
		var inward := Vector3(-signf(c.x), 0, -signf(c.y)).normalized()
		var face: Vector3 = level.at(c.x, 8.5, 170 + c.y) + inward * 2.55
		cluster(root, face, inward, 0.1, 3, 1.25, c.x + c.y * 2.0)
	# Every landing: grown over its rim, more of them each time, on the sides the ruins leave free.
	for entry in level.stages:
		var i: int = entry.index
		var half: float = entry.size.x * 0.5
		var turn := Vector3(0, 0, -1.0 if i % 2 else 1.0)
		for k in 1 + i / 5:
			var along: float = (level._jitter(i, 60 + k)) * half * 0.8
			var way := turn if k % 2 == 0 else Vector3(1.0 if i % 2 else -1.0, 0, 0)
			var across := Vector3(way.z, 0, way.x)
			# Low enough on the rim to step past, high enough to see from the middle.
			cluster(entry.node, entry.top + way * (half - 0.15) + across * along + Vector3.UP * 0.1, (way * -0.25 + Vector3.UP).normalized(), 1.0 + i * 0.05, 4 + i / 2, 0.32 + 0.018 * i, i * 3.0 + k)

# ---------------------------------------------------------------- the Great Eye

const FAR := 300.0
const RADIUS := 34.0
var world
var rings: Array = []          # [node, axis, speed]
var great: MeshInstance3D
var halo: MeshInstance3D
var stare: ShaderMaterial
var bearing := 2.0
var moves := 0
var unseen := 0.0
var shown := false

func setup(owner_world) -> void:
	world = owner_world
	world.add_child(self)
	name = "GreatEye"
	material()
	stare = ShaderMaterial.new()
	stare.shader = shader
	stare.set_shader_parameter("great", 1.0)
	stare.set_shader_parameter("glow", 0.8)
	stare.set_shader_parameter("iris", Color(0.95, 0.3, 0.04))
	great = MeshInstance3D.new()
	var globe := SphereMesh.new()
	globe.radius = RADIUS
	globe.height = RADIUS * 2.0
	globe.radial_segments = 40
	globe.rings = 20
	great.mesh = globe
	great.material_override = stare
	great.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(great)
	halo = MeshInstance3D.new()
	var wide := QuadMesh.new()
	wide.size = Vector2(RADIUS * 7.0, RADIUS * 7.0)
	halo.mesh = wide
	var haze := ShaderMaterial.new()
	var haze_code := Shader.new()
	haze_code.code = HALO
	haze.shader = haze_code
	halo.material_override = haze
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	var cage := ShaderMaterial.new()
	var code := Shader.new()
	code.code = CAGE
	cage.shader = code
	# Seven frames, none round, none the same, each missing some of itself.
	for i in 7:
		var ring := MeshInstance3D.new()
		ring.mesh = _frame(4 + (i * 2) % 7, RADIUS * (1.22 + i * 0.2), 3.2 + (i % 3) * 1.5, i)
		ring.material_override = cage
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation = Vector3(i * 0.7, i * 1.3, i * 0.4)
		add_child(ring)
		rings.append([ring, Vector3(sin(i * 2.1), cos(i * 1.7), sin(i * 0.9) + 0.2).normalized(), (0.05 + 0.02 * (i % 3)) * (1.0 if i % 2 else -1.0)])
	visible = false

# A polygon of square beams round the origin, with one beam in four fallen out.
static func _frame(sides: int, radius: float, thick: float, salt: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color(1, 1, 1) if salt % 3 else Color(1.0, 0.35, 0.4)
	for k in sides:
		if (k + salt) % 5 == 4:
			continue
		var a := k * TAU / sides
		var b := (k + 1) * TAU / sides
		var p := Vector3(cos(a), sin(a), 0) * radius
		var q := Vector3(cos(b), sin(b), 0) * radius
		var d := (q - p).normalized()
		var out := ((p + q) * 0.5).normalized()
		var basis := Basis(d * ((q - p).length() + thick * 0.7), out * thick, d.cross(out) * thick)
		var box := BoxMesh.new()
		var arrays := box.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index in arrays[Mesh.ARRAY_INDEX]:
			st.set_color(tint)
			st.set_normal((basis.x.normalized() * normals[index].x + basis.y.normalized() * normals[index].y + basis.z.normalized() * normals[index].z))
			st.add_vertex((p + q) * 0.5 + basis * points[index])
	return st.commit()

func tick(delta: float) -> void:
	var dread: float = world.visions.dread if world.visions else 0.3
	small.set_shader_parameter("dread", dread)
	stare.set_shader_parameter("dread", dread)
	var camera: Camera3D = world.game.camera
	var c = world.campaign
	var up: bool = c.state >= c.State.REVEALED and not world.level.indoors(camera.global_position)
	visible = up
	halo.visible = up
	if not up:
		return
	# The haze faces you from just behind the cage, wherever you have got to by now.
	var away: Vector3 = (global_position - camera.global_position).normalized()
	halo.global_basis = camera.global_basis
	halo.global_position = global_position + away * RADIUS * 2.4
	for r in rings:
		r[0].rotate(r[1], r[2] * delta)
	var eye := camera.global_position
	if not shown:
		shown = true
		_move(eye, camera)
		return
	var to := global_position - eye
	if to.length() > 390.0:
		_move(eye, camera)      # a pad has thrown you clean past it
	elif (-camera.global_basis.z).dot(to.normalized()) > 0.35:
		unseen = 0.0      # looked at: it stays exactly where it is
	else:
		unseen += delta
		# Turned away from, or climbed past: it is somewhere else, level with you again, and nearer the way
		# you will look next.
		if unseen > 2.5 and (unseen > 9.0 or absf(to.y) > 130.0):
			_move(eye, camera)

func _move(eye: Vector3, _camera: Camera3D) -> void:
	unseen = 0.0
	moves += 1
	bearing += 2.39996
	var spot := eye + Vector3(cos(bearing), 0.0, sin(bearing)) * FAR
	spot.y = maxf(eye.y + 34.0 + 22.0 * sin(moves * 1.7), world.depths.LAKE + 90.0)
	global_position = spot
	var d := eye - spot
	rotation.y = atan2(-d.x, -d.z)
