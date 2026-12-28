extends Node3D
## The body of a hellhog: all built in code, nose towards -Z, hooves on y 0. The meshes are made once
## and shared by every hog. It reads its parent's velocity to gallop, and toss() is the goring swing.

const DETAIL := 24.0    # metres within which a hog has moving parts
const HIDE := 0      # skin and bristle
const HORN := 1      # tusk, hoof, iron: hard and shiny
const GLOW := 2      # eyes and the cracks in the hide
const EYE := 3       # a swamp hog's: wet, and only just catching the light

# The swamp's hogs.
const BOAR := 1
const SICK := 2
const ROTBACK := 3
const TUSKER := 4
const MOTHER := 5
const WRONG := 6     # something about its face is a person's
const SQUEALER := 7
const PELT: Array = [Color(0.16, 0.11, 0.075), Color(0.42, 0.29, 0.24), Color(0.24, 0.24, 0.16), Color(0.09, 0.065, 0.05),
	Color(0.44, 0.34, 0.26), Color(0.56, 0.40, 0.34), Color(0.27, 0.13, 0.085)]

const SKIN := Color(0.20, 0.085, 0.075)
const BACK := Color(0.075, 0.035, 0.035)
const BELLY := Color(0.34, 0.17, 0.14)
const BRISTLE := Color(0.05, 0.025, 0.025)
const IVORY := Color(0.86, 0.79, 0.62)
const GORE_RED := Color(0.40, 0.02, 0.02)
const IRON := Color(0.16, 0.14, 0.13)
const EMBER := Color(1.0, 0.33, 0.04)
# The swamp's own hogs (variants 1 to 3): caked in mud, mangy, one eye gone milky, a tusk snapped.
const MUD := Color(0.20, 0.145, 0.075)
const HAM := Color(0.47, 0.33, 0.25)
const MANGE := Color(0.55, 0.28, 0.26)
const SORE := Color(0.34, 0.03, 0.03)

# A wild boar's: heavy over the shoulders, mean at the rear.
const BOAR_SPINE: Array = [
	Vector3(0.96, 0.78, 0.01), Vector3(0.86, 0.80, 0.19), Vector3(0.60, 0.79, 0.34), Vector3(0.22, 0.73, 0.34),
	Vector3(-0.14, 0.84, 0.48), Vector3(-0.42, 0.97, 0.56), Vector3(-0.68, 0.92, 0.42), Vector3(-0.82, 0.85, 0.01),
]
static var spine: Array = []     # of the hog being built
static var squash := Vector2(0.92, 1.06)

# The trunk's spine: z, height, radius.
const SPINE: Array = [
	Vector3(0.96, 0.78, 0.01), Vector3(0.86, 0.82, 0.24), Vector3(0.60, 0.82, 0.43), Vector3(0.22, 0.75, 0.37),
	Vector3(-0.14, 0.82, 0.49), Vector3(-0.42, 0.93, 0.56), Vector3(-0.68, 0.89, 0.41), Vector3(-0.82, 0.85, 0.01),
]

static var cache := {}
static var making := 0        # the variant whose meshes are being built
static var making_at := 0.0   # how high the part being built hangs, for the mud line
static var _blot: FastNoiseLite

var head: Node3D
var jaw: Node3D
var legs: Array = []        # [hip, knee, phase, rear]
var stride := 0.0
var clock := 0.0
var tossing := 0.0
# Layer a committed charge over the stride, after the physics step.
var pitch_bias := 0.0
var roll_bias := 0.0
var variant := 0      # 0 the hellhog, with fire in its hide; 1 up, the bayou's (BOAR and the rest)
var saddled := false
var struck := 0.0
var dead := 0.0       # seconds since it died
var jerk := 0.0
var next_jerk := 1.0

func _ready() -> void:
	if not cache.has("v%d" % variant):
		_make(variant)
	clock = randf() * TAU
	# Past DETAIL metres a herd is one still mesh each: a tenth of the draw calls, and no galloping.
	var distant := MeshInstance3D.new()
	distant.mesh = cache["v%d" % variant]["distant"]
	distant.visibility_range_begin = DETAIL
	add_child(distant)
	_show(self, "trunk")
	if saddled:
		_show(self, "saddle")
	head = _pivot(self, Vector3(0, 0.94, -0.70))
	_show(head, "head")
	jaw = _pivot(head, Vector3(0, -0.16, -0.10))
	_show(jaw, "jaw")
	for spec in [[-0.31, -0.40, 0.0, false], [0.31, -0.40, 0.7, false], [-0.29, 0.58, 3.1, true], [0.29, 0.58, 3.8, true]]:
		var hip := _pivot(self, Vector3(spec[0], 0.62, spec[1]))
		_show(hip, "thigh_rear" if spec[3] else "thigh_front")
		var knee := _pivot(hip, Vector3(0, -0.30, 0.10 if spec[3] else -0.03))
		_show(knee, "shin_rear" if spec[3] else "shin_front")
		legs.append([hip, knee, spec[2], spec[3]])
	if variant == 0:
		_breath()

func toss() -> void:
	tossing = 0.45

## It goes down kicking.
func die() -> void:
	dead = 0.001

func _process(delta: float) -> void:
	if dead > 0.0:
		_dying(delta)
		return
	var body := get_parent() as CharacterBody3D
	var speed := Vector2(body.velocity.x, body.velocity.z).length() if body else 0.0
	var run := clampf(speed / 6.0, 0.0, 1.0)
	clock += delta
	stride += delta * speed * 1.7
	tossing = maxf(0.0, tossing - delta)
	for leg in legs:
		var at: float = stride + float(leg[2])
		(leg[0] as Node3D).rotation.x = sin(at) * 0.66 * run
		var bend: float = maxf(0.0, sin(at + 1.7)) * 1.05 * run
		(leg[1] as Node3D).rotation.x = bend if leg[3] else -bend
	struck = maxf(0.0, struck - delta)
	# Standing, it shifts its weight and now and then its head snaps round at nothing.
	next_jerk -= delta
	if next_jerk <= 0.0:
		next_jerk = randf_range(1.2, 4.5)
		jerk = randf_range(-0.5, 0.5)
	jerk = move_toward(jerk, 0.0, delta * 0.8)
	var still := 1.0 - run
	rotation.z = roll_bias + sin(struck * 42.0) * struck * 0.55 + sin(clock * 0.6) * 0.02 * still
	position.y = absf(sin(stride)) * 0.11 * run + sin(clock * 2.3) * 0.014
	# Head down and weight forward when it charges.
	rotation.x = pitch_bias + sin(stride) * 0.09 * run - 0.05 * run
	var toss_now := sin(PI * (1.0 - tossing / 0.45)) if tossing > 0.0 else 0.0
	head.rotation.x = -0.36 * run + struck * 1.4 + toss_now * 0.95 + sin(clock * 1.7) * 0.05 * still
	head.rotation.y = (sin(clock * 0.9) * 0.14 + jerk) * still
	head.rotation.z = jerk * 0.5 * still
	jaw.rotation.x = -(0.10 + absf(sin(clock * (9.0 if run > 0.5 else 2.0))) * (0.28 if run > 0.5 else 0.10) + toss_now * 0.45)
	jaw.rotation.y = sin(clock * 3.1) * 0.09 * still

func _dying(delta: float) -> void:
	dead += delta
	var left := clampf(1.0 - dead / 1.4, 0.0, 1.0)
	for i in legs.size():
		var leg: Array = legs[i]
		var kick := sin(dead * 19.0 + i * 2.1) * 0.7 * left * left
		(leg[0] as Node3D).rotation.x = lerpf((leg[0] as Node3D).rotation.x, (0.7 if leg[3] else -0.7) + kick, clampf(delta * 8.0, 0.0, 1.0))
		(leg[1] as Node3D).rotation.x = lerpf((leg[1] as Node3D).rotation.x, 0.6 if leg[3] else -0.9, clampf(delta * 4.0, 0.0, 1.0))
	head.rotation.x = lerpf(head.rotation.x, -0.5, clampf(delta * 3.0, 0.0, 1.0))
	jaw.rotation.x = lerpf(jaw.rotation.x, -0.55, clampf(delta * 3.0, 0.0, 1.0))
	if left <= 0.0:
		set_process(false)

## Hit: the whole hog shudders and its head jerks up.
func flinch() -> void:
	struck = 0.28

func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node

func _show(parent: Node3D, part: String) -> void:
	var node := MeshInstance3D.new()
	node.mesh = cache["v%d" % variant][part]
	node.visibility_range_end = DETAIL
	parent.add_child(node)

# Sparks snorted out of the nose.
func _breath() -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 5
	puff.rings = 3
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(1.0, 0.36, 0.05, 0.7)
	puff.material = paint
	var sparks := CPUParticles3D.new()
	sparks.mesh = puff
	sparks.amount = 14
	sparks.lifetime = 0.55
	sparks.local_coords = false
	sparks.position = Vector3(0, -0.15, -0.72)
	sparks.direction = Vector3(0, -0.2, -1)
	sparks.spread = 22.0
	sparks.gravity = Vector3(0, 1.6, 0)
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 2.0
	sparks.scale_amount_min = 0.015
	sparks.scale_amount_max = 0.06
	sparks.visibility_range_end = DETAIL * 0.7
	head.add_child(sparks)

# ---------------------------------------------------------------- the meshes

static func _make(which: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 666 + which * 97
	making = which
	spine = SPINE
	squash = Vector2(0.92, 1.06)
	if which > 0:
		squash = Vector2(0.82, 1.12)
		spine = []
		for i in BOAR_SPINE.size():
			var s: Vector3 = BOAR_SPINE[i]
			if which == ROTBACK and i in [3, 4, 5]:
				s.y += [0.07, 0.11, 0.13][i - 3]
				s.z *= 0.9
			elif which == MOTHER and i in [2, 3, 4]:
				s.z *= 1.3
				s.y -= 0.07
			elif which == SQUEALER:
				s.z *= 0.8
			elif which == TUSKER and i >= 4:
				s.z *= 1.1
			spine.append(s)
	if _blot == null:
		_blot = FastNoiseLite.new()
		_blot.frequency = 2.6
	_blot.seed = 11 + which
	var set := {}
	making_at = 0.0
	set["trunk"] = _trunk(rng)
	making_at = 0.94
	set["head"] = _head(rng)
	making_at = 0.78
	set["jaw"] = _jaw()
	for rear in [false, true]:
		var tag := "rear" if rear else "front"
		making_at = 0.62
		set["thigh_" + tag] = _thigh(rng, rear)
		making_at = 0.32
		set["shin_" + tag] = _shin(rear)
	if which > 0:
		making_at = 0.0
		set["saddle"] = _saddle()
	set["distant"] = _standing(set)
	cache["v%d" % which] = set
	making = 0

# What a swamp hog's colour really is at `p`: its own pelt, muddy from the floor up and in splashes,
# raw where the bristle has fallen out.
static func _swamp(colour: Color, p: Vector3, kind: int) -> Color:
	if kind == HORN:
		return colour.lerp(Color(0.36, 0.25, 0.11), 0.55) if colour.r > 0.5 else colour
	if colour.r > 0.3 and colour.g < 0.1:
		return colour   # sores and tongue stay raw
	var pelt: Color = PELT[making - 1]
	var skin := colour.lerp(pelt, 0.8)
	var mangy: float = 0.34 if making in [SICK, ROTBACK, MOTHER] else 0.62
	if _blot.get_noise_3d(p.x + 9.0, p.y, p.z) > mangy:
		skin = MANGE.darkened(_blot.get_noise_3d(p.z * 4.0, p.x * 4.0, p.y) * 0.3 + 0.1)
	skin = skin.darkened(clampf(_blot.get_noise_3d(p.x * 7.0, p.y * 3.0, p.z * 7.0) * 0.7, 0.0, 0.4))
	var height := p.y + making_at
	var caked := clampf((0.72 - height) / 0.3 + _blot.get_noise_3d(p.x * 1.7, p.y * 1.7, p.z * 1.7) * 1.6, 0.0, 0.92)
	return skin.lerp(MUD.darkened(0.25), caked * (0.4 if making == WRONG else 1.0))

# The whole hog at rest in one mesh, one surface to a paint.
static func _standing(set: Dictionary) -> ArrayMesh:
	var parts := [["trunk", Vector3.ZERO], ["head", Vector3(0, 0.94, -0.70)], ["jaw", Vector3(0, 0.78, -0.80)]]
	for spec in [[-0.31, -0.40, false], [0.31, -0.40, false], [-0.29, 0.58, true], [0.29, 0.58, true]]:
		var tag := "rear" if spec[2] else "front"
		var hip := Vector3(spec[0], 0.62, spec[1])
		parts.append(["thigh_" + tag, hip])
		parts.append(["shin_" + tag, hip + Vector3(0, -0.30, 0.10 if spec[2] else -0.03)])
	var whole := ArrayMesh.new()
	for kind in 4:
		var paint := _paint(kind)
		var st := SurfaceTool.new()
		var any := false
		for part in parts:
			var mesh: ArrayMesh = set[part[0]]
			for i in mesh.get_surface_count():
				if mesh.surface_get_material(i) == paint:
					if not any:
						st.begin(Mesh.PRIMITIVE_TRIANGLES)
						any = true
					st.append_from(mesh, i, Transform3D(Basis.IDENTITY, part[1]))
		if any:
			st.commit(whole)
			whole.surface_set_material(whole.get_surface_count() - 1, paint)
	return whole

static func _begin() -> Array:
	var tools: Array = []
	for i in 4:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append({"st": st, "count": 0})
	return tools

static func _end(tools: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i in 4:
		if int(tools[i].count) == 0:
			continue
		var st: SurfaceTool = tools[i].st
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _paint(i))
	return mesh

static func _paint(kind: int) -> StandardMaterial3D:
	var key := "paint%d" % kind
	if cache.has(key):
		return cache[key]
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	if kind == EYE:
		paint.roughness = 0.05
		paint.emission_enabled = true
		paint.emission = Color(0.55, 0.44, 0.22)
		paint.emission_energy_multiplier = 0.2
	elif kind == HIDE:
		paint.roughness = 0.7
		var noise := FastNoiseLite.new()
		noise.frequency = 0.06
		noise.fractal_octaves = 4
		var bumps := NoiseTexture2D.new()
		bumps.noise = noise
		bumps.seamless = true
		bumps.as_normal_map = true
		bumps.bump_strength = 14.0
		paint.normal_enabled = true
		paint.normal_texture = bumps
		paint.uv1_triplanar = true
		paint.uv1_scale = Vector3.ONE * 2.2
		paint.rim_enabled = true
		paint.rim = 0.35
	elif kind == HORN:
		paint.roughness = 0.24
		paint.metallic = 0.2
	else:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cache[key] = paint
	return paint

# A tube through `points`, `radii` thick at each; thin ends close it. `tints` is one colour or one
# for each point, `squash` flattens it sideways and up, `lumps` roughens the skin.
static func _tube(tools: Array, kind: int, points: Array, radii: Array, tints: Variant, sides: int = 8,
		squash: Vector2 = Vector2.ONE, lumps: float = 0.0, rng: RandomNumberGenerator = null) -> void:
	var st: SurfaceTool = tools[kind].st
	var base: int = tools[kind].count
	var n := points.size()
	for i in n:
		var t: Vector3 = ((points[mini(i + 1, n - 1)] as Vector3) - (points[maxi(i - 1, 0)] as Vector3)).normalized()
		var ref := Vector3.UP if absf(t.y) < 0.95 else Vector3.RIGHT
		var u := t.cross(ref).normalized()
		var v := u.cross(t)
		var tint: Color = tints[i] if tints is Array else tints
		for j in sides:
			var a := TAU * j / sides
			var r: float = radii[i]
			var colour := tint
			if rng != null:
				r *= 1.0 + rng.randf_range(-lumps, lumps)
				colour = tint.darkened(rng.randf() * 0.3).lightened(rng.randf() * 0.06)
			if making > 0 and kind != GLOW:
				colour = _swamp(colour, points[i] + (u * cos(a) + v * sin(a)) * r, kind)
			st.set_color(colour)
			st.add_vertex((points[i] as Vector3) + (u * cos(a) * squash.x + v * sin(a) * squash.y) * r)
	for i in n - 1:
		for j in sides:
			var a := base + i * sides + j
			var b := base + i * sides + (j + 1) % sides
			for index in [a, b, a + sides, b, b + sides, a + sides]:
				st.add_index(index)
	tools[kind].count = base + n * sides

# A curve smoothed through control points, so trunks and tusks bend rather than kink.
static func _smooth(points: Array, radii: Array, steps: int) -> Array:
	var out: Array = []
	var thick: Array = []
	var n := points.size()
	for i in n - 1:
		for s in steps:
			var w := float(s) / steps
			out.append((points[i] as Vector3).cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, n - 1)], w))
			thick.append(lerpf(radii[i], radii[i + 1], w))
	out.append(points[n - 1])
	thick.append(radii[n - 1])
	return [out, thick]

static func _horn(tools: Array, kind: int, points: Array, radii: Array, from: Color, to: Color, sides: int = 7) -> void:
	var curve := _smooth(points, radii, 4)
	var tints: Array = []
	for i in (curve[0] as Array).size():
		tints.append(from.lerp(to, pow(float(i) / ((curve[0] as Array).size() - 1), 2.2)))
	_tube(tools, kind, curve[0], curve[1], tints, sides)

static func _ball(tools: Array, kind: int, at: Vector3, r: float, tint: Color, sides: int = 8) -> void:
	_tube(tools, kind, [at + Vector3(0, -r, 0), at + Vector3(0, -r * 0.7, 0), at, at + Vector3(0, r * 0.7, 0), at + Vector3(0, r, 0)],
		[0.001, r * 0.72, r, r * 0.72, 0.001], tint, sides)

# A point on the trunk's skin: `a` is the angle from straight up, positive towards +X.
static func _on_trunk(z: float, a: float, out: float = 1.0) -> Vector3:
	var y := 0.8
	var r := 0.01
	for i in spine.size() - 1:
		var from: Vector3 = spine[i]
		var to: Vector3 = spine[i + 1]
		if z <= from.x and z >= to.x:
			var w := (from.x - z) / (from.x - to.x)
			y = lerpf(from.y, to.y, w)
			r = lerpf(from.z, to.z, w)
	return Vector3(sin(a) * r * squash.x * out, y + cos(a) * r * squash.y * out, z)

static func _trunk(rng: RandomNumberGenerator) -> ArrayMesh:
	var tools := _begin()
	var points: Array = []
	var radii: Array = []
	for s: Vector3 in spine:
		points.append(Vector3(0, s.y, s.x))
		radii.append(s.z)
	var curve := _smooth(points, radii, 5)
	_tube(tools, HIDE, curve[0], curve[1], SKIN, 22, squash, 0.1 if making > 0 else 0.06, rng)
	# Haunch and shoulder muscle standing out of the barrel.
	for side in [-1.0, 1.0]:
		for slab in [[Vector3(0.26, 0.80, -0.40), 0.29], [Vector3(0.22, 0.76, 0.60), 0.27], [Vector3(0.18, 0.60, -0.18), 0.22]]:
			var at: Vector3 = slab[0]
			at.x *= side
			var r: float = slab[1]
			_tube(tools, HIDE, [at + Vector3(0, r, 0.02), at + Vector3(0, r * 0.6, 0), at, at - Vector3(0, r * 0.7, 0), at - Vector3(0, r * 1.05, 0)],
				[0.001, r * 0.75, r, r * 0.7, 0.001], [BACK, SKIN, SKIN, BELLY, BELLY], 12, Vector2(0.85, 1.0), 0.07, rng)
	# Dugs and belly folds.
	for i in (0 if making in [BOAR, TUSKER, SQUEALER] else 5):
		_tube(tools, HIDE, [_on_trunk(0.5 - i * 0.2, PI - 0.28, 0.9), _on_trunk(0.5 - i * 0.2, PI, 1.04), _on_trunk(0.5 - i * 0.2, PI + 0.28, 0.9)],
			[0.004, 0.035, 0.004], BELLY, 6)
	# The mane: longest over the hump, swept back. Then stubble down the flanks.
	var bristles := 520 if making == 0 else 180 if making == WRONG else 540
	for i in bristles:
		var mane := i < bristles / 2
		var z := rng.randf_range(-0.74, 0.80)
		var a := rng.randf_range(-0.5, 0.5) if mane else rng.randf_range(0.5, 2.3) * (1.0 if i % 2 == 0 else -1.0)
		var root := _on_trunk(z, a, 0.96)
		var hump := clampf(1.0 - absf(z + 0.42) / 0.9, 0.15, 1.0)
		if making > 0 and _blot.get_noise_3d(root.x + 9.0, root.y, root.z) > 0.28:
			continue   # mange: nothing grows there
		var reach := (0.10 + 0.34 * hump * (1.0 - absf(a))) if mane else 0.09 if making == 0 else 0.13
		reach *= rng.randf_range(0.6, 1.3)
		var way := Vector3(sin(a), cos(a), rng.randf_range(0.5, 1.2)).normalized()
		_tube(tools, HIDE, [root, root + way * reach * 0.6, root + way * reach + Vector3(0, -reach * 0.1, reach * 0.3)],
			[0.014, 0.008, 0.0008] if making == 0 else [0.019, 0.01, 0.0008], [BRISTLE, BRISTLE, Color(0.28, 0.11, 0.06) if making == 0 else Color(0.2, 0.15, 0.09)], 3)
	# Bone pushing out along the spine.
	for i in (6 if making in [0, ROTBACK, MOTHER] else 0):
		var z := -0.58 + i * 0.22
		var tall: float = [0.24, 0.34, 0.28, 0.20, 0.16, 0.14][i]
		var root := _on_trunk(z, 0.0, 0.9)
		_horn(tools, HORN, [root, root + Vector3(0, tall * 0.75, tall * 0.15), root + Vector3(0, tall, tall * 0.7)],
			[0.055, 0.03, 0.001], Color(0.34, 0.24, 0.18), IVORY, 6)
	# Split hide with the fire showing through, and old pale scars.
	for i in (0 if making == WRONG else 5 if making in [BOAR, TUSKER, SQUEALER] else 16):
		var side := 1.0 if i % 2 == 0 else -1.0
		var scar := i >= 11 or making in [BOAR, TUSKER, SQUEALER]
		var z := rng.randf_range(-0.45, 0.70)
		var a := rng.randf_range(0.6, 2.0) * side
		var line: Array = []
		var thick: Array = []
		for step in 7:
			line.append(_on_trunk(z, a, 1.035))
			thick.append(0.001 if step == 0 or step == 6 else (0.009 if scar else rng.randf_range(0.009, 0.022)))
			z -= rng.randf_range(0.02, 0.09)
			a += rng.randf_range(-0.22, 0.22)
		if making > 0:
			_tube(tools, HIDE, line, thick, Color(0.60, 0.40, 0.36) if scar else SORE, 4)
		else:
			_tube(tools, HIDE if scar else GLOW, line, thick, Color(0.55, 0.30, 0.28) if scar else EMBER, 4)
	if making == MOTHER:
		for i in 14:
			var at := _on_trunk(-0.5 + (i / 2) * 0.17, PI + (0.42 if i % 2 == 0 else -0.42), 0.96)
			_tube(tools, HIDE, [at, at + Vector3(0, -0.09, 0), at + Vector3(0, -0.17 - rng.randf() * 0.05, 0.01)], [0.07, 0.045, 0.012], Color(0.5, 0.2, 0.2), 7)
	if making == BOAR or making == TUSKER or making == SQUEALER or making == WRONG:
		return _tail(tools, rng)
	if making > 0:
		# Growths down one flank only, weeping.
		var sick := 1.0 if making != SICK else -1.0
		for i in (11 if making == MOTHER else 5):
			var at := _on_trunk(rng.randf_range(-0.5, 0.55), sick * rng.randf_range(0.9, 1.9), 0.98)
			_ball(tools, HIDE, at, rng.randf_range(0.05, 0.13), MANGE, 8)
			_ball(tools, HIDE, at + Vector3(sick * 0.07, 0.02, 0), 0.028, SORE, 6)
		if making != SICK:
			return _tail(tools, rng)   # only the one that got out of a pen wears a collar
	# A broken iron collar, spiked, its chain still hanging.
	var ring: Array = []
	var width: Array = []
	for i in 29:
		var a := TAU * i / 28.0
		ring.append(_on_trunk(-0.62, a, 1.08))
		width.append(0.04)
	_tube(tools, HORN, ring, width, IRON, 6)
	for i in 9:
		var a := -2.0 + i * 0.5
		var root := _on_trunk(-0.62, a, 1.1)
		var way := Vector3(sin(a), cos(a), 0)
		_horn(tools, HORN, [root, root + way * 0.07, root + way * 0.15], [0.032, 0.018, 0.001], IRON, IVORY, 5)
	var hang := _on_trunk(-0.62, 2.55, 1.12)
	for i in 5:
		var centre := hang + Vector3(0.01 * i, -0.085 * i, 0.02 * i)
		var link: Array = []
		var gauge: Array = []
		for j in 11:
			var a := TAU * j / 10.0
			var across := Vector3(cos(a) * 0.032, 0, 0) if i % 2 == 0 else Vector3(0, 0, cos(a) * 0.032)
			link.append(centre + across + Vector3(0, sin(a) * 0.055, 0))
			gauge.append(0.012)
		_tube(tools, HORN, link, gauge, IRON, 5)
	return _tail(tools, rng)

static func _tail(tools: Array, rng: RandomNumberGenerator) -> ArrayMesh:
	# A curled tail with a ragged tuft.
	_horn(tools, HIDE, [Vector3(0, 0.90, 0.88), Vector3(0, 1.08, 1.04), Vector3(0.05, 1.04, 1.18), Vector3(0.02, 0.90, 1.14)],
		[0.055, 0.035, 0.024, 0.014], SKIN, BACK, 6)
	for i in 24:
		var way := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-1.0, 0.1), rng.randf_range(-0.5, 0.6)).normalized()
		_tube(tools, HIDE, [Vector3(0.02, 0.90, 1.14), Vector3(0.02, 0.90, 1.14) + way * rng.randf_range(0.08, 0.2)], [0.012, 0.001], BRISTLE, 3)
	return _end(tools)

static func _head(rng: RandomNumberGenerator) -> ArrayMesh:
	if making > 0:
		return _boar_head(rng)
	var tools := _begin()
	var curve := _smooth([Vector3(0, 0.0, 0.12), Vector3(0, 0.0, -0.02), Vector3(0, -0.03, -0.24), Vector3(0, -0.11, -0.46), Vector3(0, -0.14, -0.62), Vector3(0, -0.14, -0.70)],
		[0.01, 0.35, 0.31, 0.18, 0.145, 0.15], 4)
	_tube(tools, HIDE, curve[0], curve[1], SKIN, 18, Vector2(1.0, 1.0), 0.05, rng)
	# The flat of the snout and two wet nostrils.
	_tube(tools, HIDE, [Vector3(0, -0.14, -0.70), Vector3(0, -0.14, -0.735), Vector3(0, -0.14, -0.74)],
		[0.152, 0.125, 0.001], Color(0.36, 0.17, 0.17), 18, Vector2(1.08, 0.88))
	for side in [-1.0, 1.0]:
		_ball(tools, HIDE, Vector3(0.058 * side, -0.14, -0.728), 0.033, Color(0.03, 0.0, 0.0))
		# Heavy brow, and a burning eye sunk under it with a slit in it.
		_horn(tools, HIDE, [Vector3(0.06 * side, 0.13, -0.40), Vector3(0.20 * side, 0.20, -0.30), Vector3(0.33 * side, 0.09, -0.10)],
			[0.045, 0.085, 0.02], SKIN, BACK)
		_ball(tools, HIDE, Vector3(0.20 * side, 0.08, -0.335), 0.075, Color(0.04, 0.01, 0.01))
		var odd := 1.0 if making == 2 else -1.0   # which side went wrong
		var milky: bool = making > 0 and side == odd
		var iris := Color(1.0, 0.55, 0.08) if making == 0 else Color(0.62, 0.70, 0.52) if milky else Color(0.75, 0.07, 0.03)
		_ball(tools, GLOW, Vector3(0.222 * side, 0.085, -0.372), 0.058 if milky else 0.047, iris)
		if not milky:
			_tube(tools, HIDE, [Vector3(0.232 * side, 0.125, -0.418), Vector3(0.232 * side, 0.085, -0.425), Vector3(0.232 * side, 0.045, -0.418)],
				[0.001, 0.009, 0.001], Color(0.02, 0.0, 0.0), 4)
		# Cheek boss and warts.
		_ball(tools, HIDE, Vector3(0.24 * side, -0.08, -0.22), 0.12, SKIN)
		for i in 6:
			_ball(tools, HIDE, Vector3(rng.randf_range(0.17, 0.30) * side, rng.randf_range(-0.10, 0.02), rng.randf_range(-0.42, -0.14)), rng.randf_range(0.018, 0.04), BELLY, 6)
		# Torn ears.
		_tube(tools, HIDE, [Vector3(0.22 * side, 0.18, 0.0), Vector3(0.34 * side, 0.36, 0.05), Vector3(0.40 * side, 0.46, 0.14), Vector3(0.41 * side, 0.54, 0.22)],
			[0.09, 0.10, 0.055, 0.001], [SKIN, BELLY, SKIN, BACK], 8, Vector2(1.0, 0.28))
		_tube(tools, HIDE, [Vector3(0.36 * side, 0.34, 0.08), Vector3(0.48 * side, 0.40, 0.14)], [0.035, 0.001], BACK, 4, Vector2(1.0, 0.3))
		# The great tusks, red at the points, and the little ones above.
		if milky:
			# Snapped off short.
			_horn(tools, HORN, [Vector3(0.11 * side, -0.24, -0.42), Vector3(0.25 * side, -0.31, -0.60), Vector3(0.31 * side, -0.27, -0.67)],
				[0.078, 0.066, 0.044], IVORY, Color(0.35, 0.24, 0.12), 9)
		else:
			_horn(tools, HORN, [Vector3(0.11 * side, -0.24, -0.42), Vector3(0.25 * side, -0.31, -0.60), Vector3(0.37 * side, -0.22, -0.74), Vector3(0.43 * side, -0.01, -0.76), Vector3(0.38 * side, 0.17, -0.66)],
				[0.078, 0.070, 0.054, 0.032, 0.001], IVORY, GORE_RED, 9)
		_horn(tools, HORN, [Vector3(0.12 * side, -0.16, -0.56), Vector3(0.22 * side, -0.15, -0.68), Vector3(0.27 * side, -0.03, -0.69)],
			[0.04, 0.028, 0.001], IVORY, GORE_RED, 7)
		# Upper teeth.
		for i in 5:
			var z := -0.30 - i * 0.085
			var x: float = (0.15 - i * 0.016) * side
			_horn(tools, HORN, [Vector3(x, -0.19 - i * 0.012, z), Vector3(x * 1.06, -0.25 - i * 0.008, z - 0.01), Vector3(x * 1.05, -0.29, z)],
				[0.022, 0.012, 0.001], IVORY, IVORY, 5)
	# Bristles over the crown and cheeks.
	for i in 130:
		var a := rng.randf_range(-1.9, 1.9)
		var z := rng.randf_range(-0.30, 0.04)
		var root := Vector3(sin(a) * 0.30, cos(a) * 0.30 - 0.02, z)
		var reach := rng.randf_range(0.07, 0.2) * (1.2 - absf(a) * 0.4)
		_tube(tools, HIDE, [root, root + Vector3(sin(a), cos(a), 1.1).normalized() * reach], [0.012, 0.0008], BRISTLE, 3)
	return _end(tools)

# A wild boar's head: a long snout, small eyes sunk deep, tusks curling up out of the lip.
static func _boar_head(rng: RandomNumberGenerator) -> ArrayMesh:
	var tools := _begin()
	var wrong := making == WRONG
	var long := -0.62 if wrong else -0.74 if making == SQUEALER else -0.86
	var curve := _smooth([Vector3(0, 0.0, 0.12), Vector3(0, 0.0, -0.02), Vector3(0, -0.03, -0.24), Vector3(0, -0.085, long * 0.57), Vector3(0, -0.115, long * 0.85), Vector3(0, -0.115, long)],
		[0.01, 0.34, 0.31 if wrong else 0.29, 0.2 if wrong else 0.155, 0.13 if wrong else 0.108, 0.12], 5)
	_tube(tools, HIDE, curve[0], curve[1], SKIN, 20, Vector2(0.9, 1.0), 0.09, rng)
	var flat := Color(0.30, 0.14, 0.13)
	_tube(tools, HIDE, [Vector3(0, -0.115, long), Vector3(0, -0.115, long - 0.035), Vector3(0, -0.115, long - 0.04)], [0.122, 0.102, 0.001], flat, 16, Vector2(1.1, 0.9))
	for side in [-1.0, 1.0]:
		_ball(tools, HIDE, Vector3(0.047 * side, -0.108, long - 0.028), 0.027, Color(0.03, 0.0, 0.0))
	var odd := 1.0 if making == SICK else -1.0
	for side in [-1.0, 1.0]:
		var sick: bool = making in [SICK, ROTBACK, MOTHER] and side == odd
		_horn(tools, HIDE, [Vector3(0.07 * side, 0.11, -0.42), Vector3(0.19 * side, 0.165, -0.32), Vector3(0.29 * side, 0.1, -0.14)], [0.022, 0.046, 0.012], SKIN, BACK)
		if wrong:
			# A person's eyes, both to the front.
			var at := Vector3(0.115 * side, 0.075, -0.425)
			_ball(tools, HIDE, at + Vector3(0, 0, 0.035), 0.07, Color(0.16, 0.07, 0.06))
			_ball(tools, EYE, at, 0.042, Color(0.80, 0.74, 0.64), 12)
			_ball(tools, EYE, at + Vector3(0, 0, -0.035), 0.017, Color(0.16, 0.26, 0.30), 8)
			_ball(tools, HIDE, at + Vector3(0, 0, -0.05), 0.0075, Color(0.01, 0.01, 0.01), 6)
			_horn(tools, HIDE, [at + Vector3(-0.045 * side, 0.05, -0.02), at + Vector3(0, 0.066, -0.035), at + Vector3(0.05 * side, 0.045, -0.01)], [0.006, 0.011, 0.004], BRISTLE, BRISTLE, 5)
		else:
			var r := 0.046 if making == SQUEALER else 0.036 if sick else 0.025
			_ball(tools, HIDE, Vector3(0.195 * side, 0.07, -0.335), 0.066, Color(0.05, 0.015, 0.012))
			_ball(tools, EYE, Vector3(0.222 * side, 0.075, -0.378), r, Color(0.62, 0.66, 0.5) if sick else Color(0.52, 0.24, 0.04), 10)
			if not sick:
				_ball(tools, HIDE, Vector3(0.232 * side, 0.075, -0.378 - r * 0.86), r * 0.34, Color(0.015, 0.0, 0.0), 6)
			# The lid, heavy and wet.
			_horn(tools, HIDE, [Vector3(0.165 * side, 0.085, -0.385), Vector3(0.225 * side, 0.1 + r * 0.7, -0.4), Vector3(0.275 * side, 0.08, -0.36)], [0.006, 0.02, 0.006], SKIN, BACK, 6)
		_tube(tools, HIDE, [Vector3(0.2 * side, -0.01, -0.06), Vector3(0.24 * side, -0.08, -0.2), Vector3(0.16 * side, -0.11, -0.42)], [0.02, 0.095, 0.012], SKIN, 9)
		for i in (8 if making in [SICK, ROTBACK, MOTHER] else 3):
			_ball(tools, HIDE, Vector3(rng.randf_range(0.15, 0.29) * side, rng.randf_range(-0.12, 0.06), rng.randf_range(-0.48, -0.1)), rng.randf_range(0.015, 0.04), BELLY, 6)
		# Upright, pointed, hairy ears, one of them ragged.
		var tall: float = 0.66 if making == SQUEALER else 0.56 if side != odd else 0.44
		_tube(tools, HIDE, [Vector3(0.19 * side, 0.2, -0.02), Vector3(0.28 * side, 0.34, 0.03), Vector3(0.33 * side, 0.45, 0.08), Vector3(0.35 * side, tall, 0.13)],
			[0.08, 0.085, 0.05, 0.001], [SKIN, SKIN, BACK, BACK], 8, Vector2(1.0, 0.3))
		for i in 14:
			var from := Vector3(rng.randf_range(0.27, 0.36) * side, rng.randf_range(0.36, tall), rng.randf_range(0.05, 0.13))
			_tube(tools, HIDE, [from, from + Vector3(0.05 * side, rng.randf_range(0.04, 0.11), rng.randf_range(0.0, 0.06))], [0.006, 0.0006], BRISTLE, 3)
		if not wrong:
			var size: float = 1.6 if making == TUSKER else 0.55 if making == SQUEALER else 0.8 if making == MOTHER else 1.0
			var root := Vector3(0.095 * side, -0.215, long * 0.66)
			if sick:
				# Grown wrong: back in towards its own face.
				_horn(tools, HORN, [root, root + Vector3(0.1 * side, -0.05, -0.1), root + Vector3(0.16 * side, 0.08, -0.08), root + Vector3(0.1 * side, 0.2, 0.04), root + Vector3(0.0, 0.2, 0.12)],
					[0.05, 0.044, 0.032, 0.018, 0.001], IVORY, Color(0.3, 0.18, 0.08), 8)
			else:
				var points: Array = [root]
				for p: Vector3 in [Vector3(0.11, -0.04, -0.09), Vector3(0.19, 0.06, -0.11), Vector3(0.22, 0.2, -0.05), Vector3(0.18, 0.29, 0.04)]:
					points.append(root + Vector3(p.x * side, p.y, p.z) * size)
				_horn(tools, HORN, points, [0.052 * size, 0.046 * size, 0.034 * size, 0.019 * size, 0.001], IVORY, Color(0.45, 0.3, 0.14), 8)
			_horn(tools, HORN, [Vector3(0.1 * side, -0.13, long * 0.78), Vector3(0.19 * side, -0.12, long * 0.86), Vector3(0.23 * side, -0.01, long * 0.82)],
				[0.03, 0.02, 0.001], IVORY, Color(0.4, 0.26, 0.12), 6)
			for i in 6:
				var z := -0.34 - i * (0.075 if long < -0.8 else 0.055)
				var x: float = (0.14 - i * 0.012) * side
				var drop := rng.randf_range(0.03, 0.09)
				_horn(tools, HORN, [Vector3(x, -0.18 - i * 0.006, z), Vector3(x * 1.05, -0.18 - drop * 0.6, z - 0.008), Vector3(x * 1.04, -0.18 - drop, z + 0.004)],
					[0.017, 0.01, 0.001], IVORY, Color(0.4, 0.28, 0.14), 5)
	if wrong:
		# A person's grin, too wide, under the snout.
		var lips: Array = []
		var thick: Array = []
		for i in 11:
			var x := lerpf(-0.165, 0.165, i / 10.0)
			lips.append(Vector3(x, -0.215 + x * x * 2.6, -0.5 + x * x * 4.0))
			thick.append(0.042 * (0.12 + 0.88 * sin(PI * i / 10.0)))
		_tube(tools, HIDE, lips, thick, Color(0.36, 0.06, 0.06), 8)
		for i in 14:
			var x := lerpf(-0.135, 0.135, i / 13.0)
			var z := -0.52 + x * x * 4.0
			_tube(tools, HORN, [Vector3(x, -0.218, z - 0.012), Vector3(x, -0.262 - rng.randf() * 0.012, z - 0.016), Vector3(x, -0.268, z - 0.012)], [0.0105, 0.01, 0.002], Color(0.78, 0.7, 0.5), 5)
		for i in 90:
			var root := Vector3(rng.randf_range(-0.24, 0.24), rng.randf_range(0.18, 0.3), rng.randf_range(-0.2, 0.06))
			_tube(tools, HIDE, [root, root + Vector3(root.x * 0.5, 0.02, 0.1), root + Vector3(root.x * 0.9, -rng.randf_range(0.12, 0.4), 0.14)], [0.0055, 0.004, 0.0006], Color(0.10, 0.07, 0.04), 3)
		return _end(tools)
	for i in 130:
		var a := rng.randf_range(-1.9, 1.9)
		var z := rng.randf_range(-0.40, 0.04)
		var wide := 0.3 - clampf(-z - 0.24, 0.0, 0.2) * 0.5
		var root := Vector3(sin(a) * wide * 0.9, cos(a) * wide - 0.03, z)
		var reach := rng.randf_range(0.07, 0.22) * (1.2 - absf(a) * 0.4)
		_tube(tools, HIDE, [root, root + Vector3(sin(a), cos(a), 1.1).normalized() * reach], [0.012, 0.0008], BRISTLE, 3)
	return _end(tools)

# A rider's rig: a filthy blanket, a seat tied on with rope, and reins back from the snout.
static func _saddle() -> ArrayMesh:
	var tools := _begin()
	var kept := making
	making = 0
	var leather := Color(0.12, 0.06, 0.03)
	var rope := Color(0.16, 0.115, 0.06)
	for layer in [[Color(0.16, 0.05, 0.04), 1.07, 1.25, -0.26, 0.42], [leather, 1.12, 0.75, -0.16, 0.3]]:
		var across: float = layer[2]
		for i in 6:
			var z := lerpf(layer[3], layer[4], i / 5.0)
			var line: Array = []
			var thick: Array = []
			for j in 13:
				line.append(_on_trunk(z, lerpf(-across, across, j / 12.0), layer[1]))
				thick.append(0.052 * (0.12 + 0.88 * sin(PI * j / 12.0)))
			_tube(tools, HIDE, line, thick, layer[0], 6)
	for z: float in [-0.14, 0.24]:
		var ring: Array = []
		var width: Array = []
		for i in 29:
			ring.append(_on_trunk(z, TAU * i / 28.0, 1.07))
			width.append(0.013)
		_tube(tools, HIDE, ring, width, rope, 5)
	# The pommel and cantle.
	for spec in [[-0.18, 0.1], [0.32, 0.14]]:
		var root := _on_trunk(spec[0], 0.0, 1.1)
		_tube(tools, HIDE, [root, root + Vector3(0, spec[1], 0)], [0.05, 0.028], leather, 7)
	for side in [-1.0, 1.0]:
		var hand := Vector3(0.14 * side, _on_trunk(-0.3, 0.0).y + 0.22, -0.3)
		_tube(tools, HIDE, [Vector3(0.1 * side, 0.86, -1.24), Vector3(0.3 * side, 1.0, -0.85), hand], [0.014, 0.014, 0.014], rope, 4)
		_tube(tools, HIDE, [_on_trunk(0.04, 1.4 * side, 1.1), _on_trunk(0.04, 1.95 * side, 1.22), _on_trunk(0.04, 2.15 * side, 1.24)], [0.016, 0.016, 0.016], rope, 4)
	making = kept
	return _end(tools)

static func _jaw() -> ArrayMesh:
	var tools := _begin()
	var tip := -0.52 if making == 0 else -0.42 if making == WRONG else -0.66
	var curve := _smooth([Vector3(0, 0.0, 0.06), Vector3(0, -0.07, -0.10), Vector3(0, -0.085, tip * 0.65), Vector3(0, -0.08, tip), Vector3(0, -0.075, tip - 0.03)],
		[0.01, 0.18, 0.11, 0.01, 0.001] if making == 0 else [0.01, 0.17, 0.11, 0.062, 0.001], 4)
	_tube(tools, HIDE, curve[0], curve[1], BELLY, 14, Vector2(1.0, 0.62))
	_tube(tools, HIDE, [Vector3(0, -0.02, -0.04), Vector3(0, -0.01, -0.24), Vector3(0.02, -0.03, -0.46), Vector3(0.04, -0.10, -0.56)],
		[0.05, 0.075, 0.04, 0.001], Color(0.55, 0.05, 0.08), 8, Vector2(1.0, 0.35))
	for side in [-1.0, 1.0]:
		for i in 5:
			var z := -0.18 - i * 0.07
			var x: float = (0.13 - i * 0.015) * side
			_horn(tools, HORN, [Vector3(x, -0.04, z), Vector3(x * 1.08, 0.02, z - 0.008), Vector3(x * 1.05, 0.055 + (0.035 if i == 4 else 0.0), z)],
				[0.022, 0.012, 0.001] if making == 0 else [0.013, 0.008, 0.0008], IVORY, GORE_RED if i == 4 else IVORY, 5)
	# A rope of slaver off the chin.
	_tube(tools, HORN, [Vector3(0.05, -0.13, -0.40), Vector3(0.06, -0.22, -0.41), Vector3(0.06, -0.30, -0.40)], [0.014, 0.006, 0.016], Color(0.72, 0.55, 0.52), 5)
	return _end(tools)

static func _thigh(rng: RandomNumberGenerator, rear: bool) -> ArrayMesh:
	var tools := _begin()
	var back := 0.10 if rear else -0.03
	var curve := _smooth([Vector3(0, 0.14, 0), Vector3(0, 0.02, -0.01), Vector3(0, -0.14, back * 0.3), Vector3(0, -0.30, back), Vector3(0, -0.34, back)],
		[0.01, 0.20 if rear else 0.18, 0.15, 0.085, 0.01], 4)
	_tube(tools, HIDE, curve[0], curve[1], SKIN, 12, Vector2(0.85, 1.1), 0.06, rng)
	for i in 26:
		var y := rng.randf_range(-0.22, 0.02)
		var root := Vector3(rng.randf_range(-0.1, 0.1), y, 0.11 + y * 0.1)
		_tube(tools, HIDE, [root, root + Vector3(0, -0.06, 0.09)], [0.011, 0.0008], BRISTLE, 3)
	return _end(tools)

static func _shin(rear: bool) -> ArrayMesh:
	var tools := _begin()
	# From the knee down to a cloven hoof on the floor (the knee is 0.32 m up).
	var end := -0.10 if rear else 0.03
	var curve := _smooth([Vector3(0, 0.05, 0), Vector3(0, 0.0, 0), Vector3(0, -0.14, end * 0.7), Vector3(0, -0.23, end), Vector3(0, -0.26, end)],
		[0.01, 0.092, 0.055, 0.072, 0.01], 4)
	_tube(tools, HIDE, curve[0], curve[1], SKIN.darkened(0.2), 10)
	for side in [-1.0, 1.0]:
		_tube(tools, HORN, [Vector3(0.030 * side, -0.21, end + 0.01), Vector3(0.042 * side, -0.27, end - 0.01), Vector3(0.050 * side, -0.32, end - 0.045), Vector3(0.050 * side, -0.321, end - 0.055)],
			[0.035, 0.058, 0.052, 0.001], Color(0.07, 0.055, 0.05), 8, Vector2(0.75, 1.15))
		_horn(tools, HORN, [Vector3(0.05 * side, -0.16, end + 0.05), Vector3(0.07 * side, -0.20, end + 0.085), Vector3(0.075 * side, -0.245, end + 0.08)],
			[0.022, 0.014, 0.001], Color(0.1, 0.08, 0.07), Color(0.2, 0.17, 0.14), 5)
	return _end(tools)
