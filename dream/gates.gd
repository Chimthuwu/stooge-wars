extends Node3D
# The portal gun's portals (portals.gd: the same edge, the same view through, the same momentum), fixed
# to the open world: any shape, any size, on a wall, in a floor or standing in the
# middle of a street. Unlike the gun's (portals.gd) nobody places them, they need not be the same size at
# both ends, they can lead one way only, and where one leads can change behind your back.
#
# A gate's frame: x to the right as you face it, y up it, z out of it towards you; its origin is its middle.
# You go through when you cross its plane from the front, inside its opening; nothing stops or slows you, so
# what is behind a gate must be empty for a metre (for a well: two).
# One that stands upright is a door from behind as well (`back`): the same opening turned about, leading to
# the same place. Wells, ceilings and seams have only the one side.

const Edge := preload("res://portal_edge.gd")
const LAYER := 1 << 18         # as the gun's: the view through one leaves them all out
const SIGHT := 62.0            # farther off than this one shows only its colours
const FAR := 260.0             # and through it you see this far
const VIEWS := 3               # how many keep a live picture
const TALL := 640              # pixels, the longer side of a picture
const FASTEST := 62.0
enum {RECT, ROUND, ARCH, KEY, TRIANGLE, STAR, EYE, FLOWER, HEX}

const SHAPES := """
uniform vec2 half_size = vec2(1.0);
uniform float margin = 0.4;
uniform int shape = 0;
float box(vec2 p, vec2 b) { vec2 d = abs(p) - b; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
float oval(vec2 p, vec2 b) { float k = length(p / b); return (k - 1.0) * min(b.x, b.y) * mix(1.0, k, 0.0); }
// How far outside the opening a point is, in metres; less than nothing inside.
float edge(vec2 p, vec2 b) {
	if (shape == 1) return oval(p, b);
	if (shape == 2) {
		float spring = b.y - b.x;
		return p.y > spring ? length(p - vec2(0.0, spring)) - b.x : max(abs(p.x) - b.x, -b.y - p.y);
	}
	if (shape == 3) {
		float r = b.x;
		float head = length(p - vec2(0.0, b.y - r)) - r;
		float w = mix(b.x * 0.95, b.x * 0.45, clamp((p.y + b.y) / (b.y * 2.0 - r), 0.0, 1.0));
		return min(head, max(abs(p.x) - w, max(-b.y - p.y, p.y - (b.y - r))));
	}
	if (shape == 4) return max(-b.y - p.y, (abs(p.x) / b.x - (b.y - p.y) / (2.0 * b.y)) * b.x * 0.9);
	if (shape == 5 || shape == 7) {
		float a = atan(p.x, p.y);
		float r = length(p / b);
		if (shape == 7) return (r - (0.80 + 0.20 * cos(a * 6.0))) * min(b.x, b.y);
		float k = abs(fract(a / 6.28318 * 5.0) - 0.5) * 2.0;     // 1 on a point, 0 between two
		return (r - mix(0.52, 1.0, pow(k, 1.35))) * min(b.x, b.y) * 0.7;
	}
	if (shape == 6) return (abs(p.y) - (1.0 - pow(abs(p.x) / b.x, 2.0)) * b.y) * 0.75 + max(0.0, abs(p.x) - b.x);
	if (shape == 8) { vec2 q = abs(p / b); return (max(q.x * 0.866 + q.y * 0.5, q.y) - 0.92) * min(b.x, b.y); }
	return box(p, b);
}
"""
const LOOK := """
uniform sampler2D view : filter_linear, repeat_disable;
uniform float seeing = 0.0;
uniform bool seam = false;      // an edge nobody should notice
void fragment() {
	vec2 p = (vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0) * (half_size + margin);
	float d = edge(p, half_size);
	if (d > (seam ? 0.0 : 0.055)) discard;
	vec2 uv = vec2(p.x, -p.y) / half_size * 0.5 + 0.5;
	float turn = atan(p.x, p.y) / 6.28318 + 0.5;
	// Too far off to be shown the other side: down a well of its own colours.
	float deep = log(max(-d, 0.02) + 0.05);
	float rings = pow(0.5 + 0.5 * sin(deep * 9.0 - TIME * 2.2 + turn * 6.28318), 6.0);
	vec3 well = rim_hue(turn + deep * 0.2 - TIME * 0.05) * (0.03 + 0.30 * rings) * exp(-max(-d, 0.0) * 0.55);
	if (seam) ALBEDO = mix(well * 0.4, texture(view, uv).rgb, seeing);
	else {
		// Glass at the lip: it bends, and splits the light.
		float bend = exp(-max(-d, 0.0) * 6.0);
		vec2 off = normalize(p / half_size + 0.0001) * bend * 0.035;
		vec3 through = vec3(texture(view, uv - off * 1.35).r, texture(view, uv - off).g, texture(view, uv - off * 0.65).b);
		vec4 light = rim_light(d, turn, TIME);
		ALBEDO = mix(well, through, seeing) * (1.0 - light.a * 0.75) + light.rgb;
	}
}
"""
const GLOW := """
void fragment() {
	vec2 p = (vec2(UV.x, 1.0 - UV.y) * 2.0 - 1.0) * (half_size + margin);
	float d = edge(p, half_size);
	float turn = atan(p.x, p.y) / 6.28318 + 0.5;
	float out_ = exp(-max(d, 0.0) * 4.2) * 0.42 + exp(-max(d, 0.0) * 13.0) * 0.5;
	ALBEDO = rim_hue(turn + TIME * 0.10) * out_ * step(0.0, d) * smoothstep(margin, margin * 0.5, d) * (0.85 + 0.15 * sin(TIME * 2.6));
}
"""

class Gate:
	var frame: Transform3D
	var was: Transform3D          # where it stood a tick ago: only a moving one differs (move())
	var half: Vector2
	var sight := SIGHT
	var far := FAR
	var shape := 0
	var to: Gate = null
	var on := true
	var skin := 0.0               # hung on a wall: how far off it your middle is when you touch it
	var wet := false              # lies on a solid floor: standing in it is going through it
	var seam := false             # the two ends are meant to be taken for one place
	var node: MeshInstance3D
	var look: ShaderMaterial
	var through := Callable()     # told when somebody goes in: func(gate)
	var view := -1                # which picture it holds
	var name := ""
	var back: Gate = null         # its other side
	var front: Gate = null        # and on that one, the gate it is the other side of

	# Where it leads. The other side always leads where the front does, whatever that is by now.
	func goal() -> Gate: return front.to if front else to

static var _shader: Shader
static var _halo: Shader

var world
var game
var gates: Array = []
var pairs := 0                    # gates made, not counting their other sides: whose turn it is for which colours
var pictures: Array = []          # {screen, eye, gate, age}
var last := Vector3.INF           # where your feet were
var passed := 0                   # how many times you have been through one
var since := 9.0
var speed_was := Vector3.ZERO     # before you hit the floor a well lies on

func setup(owner_world) -> void:
	world = owner_world
	game = world.game
	process_priority = 101        # after the camera, like the gun's
	for i in VIEWS:
		var screen := SubViewport.new()
		screen.size = Vector2i(16, 16)
		screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(screen)
		var eye := Camera3D.new()
		eye.cull_mask = 0xFFFFF & ~(LAYER | game.VIEWMODEL_LAYER)
		eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		screen.add_child(eye)
		pictures.append({"screen": screen, "eye": eye, "gate": null, "age": 0})

# A frame from where its middle is, which way it faces and which way is up it.
static func facing(at: Vector3, normal: Vector3, up := Vector3.UP) -> Transform3D:
	var z := normal.normalized()
	var y := (up - z * up.dot(z)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), at)

# size: half width, half height. `rim` 0 makes a seam.
func gate(frame: Transform3D, half: Vector2, shape := RECT, _warm := Color.WHITE, _cool := Color.WHITE, rim := 0.24) -> Gate:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type spatial;\nrender_mode unshaded, cull_back, fog_disabled, shadows_disabled;\n" + Edge.CODE + SHAPES + LOOK
		_halo = Shader.new()
		_halo.code = Edge.HALO + Edge.CODE + SHAPES + GLOW
	var made := _face(frame, half, shape, rim <= 0.0)
	if not made.seam and absf(frame.basis.z.y) < 0.7:
		made.back = _face(frame * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), half, shape, false)
		made.back.front = made
	pairs += 1
	return made

func _face(frame: Transform3D, half: Vector2, shape: int, seam: bool) -> Gate:
	var made := Gate.new()
	made.frame = frame
	made.was = frame
	made.half = half
	made.shape = shape
	made.seam = seam
	made.look = ShaderMaterial.new()
	made.look.shader = _shader
	var margin := 0.0 if made.seam else 0.9
	for pair in [["half_size", half], ["margin", margin], ["shape", shape], ["seam", made.seam], ["seeing", 0.0]]: made.look.set_shader_parameter(pair[0], pair[1])
	# The two ends of a pair are made one after the other, and wear two different sets of colours.
	Edge.dress(made.look, pairs)
	var quad := QuadMesh.new()
	quad.size = (half + Vector2.ONE * margin) * 2.0
	made.node = MeshInstance3D.new()
	made.node.mesh = quad
	made.node.material_override = made.look
	made.node.layers = LAYER
	made.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.node.transform = frame
	made.node.set_meta("whole", true)
	add_child(made.node)
	if not made.seam:
		var glow := ShaderMaterial.new()
		glow.shader = _halo
		for pair in [["half_size", half], ["margin", margin], ["shape", shape]]: glow.set_shader_parameter(pair[0], pair[1])
		Edge.dress(glow, pairs)
		var halo := MeshInstance3D.new()
		halo.mesh = quad
		halo.material_override = glow
		halo.layers = LAYER
		halo.position.z = 0.012
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.node.add_child(halo)
	gates.append(made)
	return made

static func join(a: Gate, b: Gate) -> void:
	a.to = b
	b.to = a

# For one that travels: call it every physics tick, before update(), even while it stands still. A gate
# that sweeps over you takes you as surely as one you walk into.
func move(which: Gate, frame: Transform3D, jump := false) -> void:
	for side: Gate in [which, which.back]:
		if side == null: continue
		var to := frame if side == which else frame * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		side.was = to if jump else side.frame
		side.frame = to
		side.node.transform = to

func switch(which: Gate, on: bool) -> void:
	for side: Gate in [which, which.back]:
		if side == null: continue
		side.on = on
		side.node.visible = on

# From the space in front of one gate to the space behind the other, at the other's scale.
static func across(a: Gate, b: Gate) -> Transform3D:
	var s := b.half.y / a.half.y
	return b.frame * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * s), Vector3.ZERO) * a.frame.affine_inverse()

# ---------------------------------------------------------------- going through

func forget() -> void: last = Vector3.INF

# Every physics tick. The line your feet drew since the last one is what is tested, so no speed is too fast.
func update(delta: float, player: CharacterBody3D) -> void:
	since += delta
	var feet := player.global_position
	var from := last
	last = feet
	var before := speed_was
	speed_was = player.velocity
	if from == Vector3.INF or from.distance_to(feet) > 6.0: return
	for g: Gate in gates:
		if not g.on or g.goal() == null or feet.distance_squared_to(g.frame.origin) > pow(g.half.length() + 9.0, 2.0): continue
		var level := absf(g.frame.basis.z.y) > 0.7
		# By the middle of you through a door, by the soles through a floor.
		var up := Vector3.UP * (0.0 if g.frame.basis.z.y > 0.7 else (1.8 if level else 0.9))
		var back := g.frame.affine_inverse()
		var a := g.was.affine_inverse() * (from + up) - Vector3(0, 0, g.skin)
		var b := back * (feet + up) - Vector3(0, 0, g.skin)
		var hit := b
		if g.wet and since > 0.35 and b.z > -0.4 and b.z < 0.12 and Vector2(b.x / g.half.x, b.y / g.half.y).length() < 0.86 and player.velocity.y < 1.0: pass
		elif a.z < 0.0 or b.z >= 0.0: continue
		else: hit = a.lerp(b, a.z / maxf(a.z - b.z, 0.00001))
		if absf(hit.x) > g.half.x * (0.96 if g.shape != TRIANGLE else 0.8) or absf(hit.y) > g.half.y + (0.0 if level else 0.3): continue
		# The floor under it took your speed a moment too soon: you get it back.
		if level and before.length() > player.velocity.length(): player.velocity = before
		_go(g, player, feet)
		speed_was = player.velocity
		return

func _go(g: Gate, player: CharacterBody3D, feet: Vector3) -> void:
	var out: Gate = g.goal()
	var whole := across(g, out)
	var turn := out.frame.basis * Basis(Vector3.UP, PI) * g.frame.basis.inverse()
	var speed: Vector3 = turn * player.velocity
	var n := out.frame.basis.z
	var upright := turn.y.y > 0.98
	var to := whole * feet
	if not upright or absf(n.y) > 0.7 != (absf(g.frame.basis.z.y) > 0.7):
		# Tipped over on the way: you are set on your feet at the far side.
		var spot := (whole * (feet + Vector3.UP * 0.9)) - out.frame.origin
		var x := clampf(spot.dot(out.frame.basis.x), -out.half.x * 0.6, out.half.x * 0.6)
		var y := clampf(spot.dot(out.frame.basis.y), -out.half.y * 0.6, out.half.y * 0.6)
		if n.y > 0.7:
			to = out.frame * Vector3(x, y, 0.1)
			speed = Vector3(speed.x, maxf(speed.y, 10.5), speed.z)
			# And off to one side, or you would drop straight back in.
			speed += out.frame.basis.y * maxf(0.0, 5.5 - speed.dot(out.frame.basis.y))
		elif n.y < -0.7: to = out.frame * Vector3(x, y, 0.0) - Vector3.UP * 1.9
		else:
			to = out.frame * Vector3(x, 0, 0.45) - Vector3.UP * 0.9
			speed += n * maxf(0.0, 6.0 - speed.dot(n))
		if absf(n.y) < 0.7: player.rotation.y = atan2(-n.x, -n.z)
		else:
			var ahead: Vector3 = turn * -player.global_basis.z
			if Vector2(ahead.x, ahead.z).length() > 0.3: player.rotation.y = atan2(-ahead.x, -ahead.z)
	else:
		var was := g.frame.basis * Vector3.BACK if absf(n.y) < 0.7 else -player.global_basis.z
		var now := turn * was
		player.rotation.y += wrapf(atan2(now.x, now.z) - atan2(was.x, was.z), -PI, PI)
		if not g.seam:
			speed += n * maxf(0.0, (3.0 if n.y > -0.7 else 0.0) - speed.dot(n))
			# Well clear of it: a belt you were on still pushes you its own way for a moment, which may be back in.
			if absf(n.y) < 0.7: to += n * 0.3
	speed = speed.limit_length(FASTEST)
	if game.grapple_attached: game._release_grapple(false)
	player.global_position = to
	player.velocity = speed
	player.reset_physics_interpolation()
	game.air_momentum = true
	game.left_speed = Vector2(speed.x, speed.z).length()
	game.sky_pad_side = 0.0
	if not g.seam:
		game._end_slide()
		game.air_time = 0.0
		game.jumps_used = 1
		game.coyote_left = 0.0
		game.dodge_time_left = 0.0
		game._play_cue("portal_through")
	since = 0.0
	passed += 1
	var told: Gate = g.front if g.front else g
	if told.through.is_valid(): told.through.call(told)
	# Take the first step now, or the game still thinks you are on the floor you left and stops you there.
	if player.is_on_floor(): player.move_and_slide()
	world.peak = player.global_position.y
	last = player.global_position

# ---------------------------------------------------------------- seeing through

func _process(_delta: float) -> void:
	if game == null or not is_instance_valid(game.camera): return
	var camera: Camera3D = game.camera
	var from := camera.global_position
	var planes := camera.get_frustum()
	var wanted: Array = []
	for g: Gate in gates:
		if not g.on or g.goal() == null or not g.node.is_visible_in_tree(): continue
		var away := from.distance_to(g.frame.origin)
		if away > g.sight + g.half.length(): continue
		var ahead := (from - g.frame.origin).dot(g.frame.basis.z)
		if ahead < 0.01 or not _seen(planes, g): continue
		wanted.append([g.half.length_squared() * ahead / maxf(away * away * away, 0.01) * (4.0 if g.seam else 1.0), g])
	wanted.sort_custom(func(a, b): return a[0] > b[0])
	wanted.resize(mini(wanted.size(), VIEWS))
	# Whoever is still in view keeps the picture they had.
	for p in pictures:
		if p.gate != null and not wanted.any(func(w): return w[1] == p.gate):
			p.gate.look.set_shader_parameter("seeing", 0.0)
			p.gate.view = -1
			p.gate = null
	for k in wanted.size():
		var g: Gate = wanted[k][1]
		if g.view < 0:
			for i in pictures.size():
				if pictures[i].gate != null: continue
				g.view = i
				pictures[i].gate = g
				pictures[i].age = 99
				var tall := TALL if k == 0 else TALL * 2 / 3
				var size := Vector2i(tall, tall)
				if g.half.x < g.half.y: size.x = maxi(64, int(tall * g.half.x / g.half.y))
				else: size.y = maxi(64, int(tall * g.half.y / g.half.x))
				if pictures[i].screen.size != size: pictures[i].screen.size = size
				break
	for i in pictures.size():
		var p: Dictionary = pictures[i]
		p.age += 1
		# The one that fills most of your eye is drawn every frame, the others take turns.
		var first: bool = not wanted.is_empty() and p.gate == wanted[0][1]
		if p.gate == null or not (first or p.age >= 3):
			p.screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
			continue
		p.age = 0
		_draw(p, camera)

func _draw(p: Dictionary, camera: Camera3D) -> void:
	var g: Gate = p.gate
	var out: Gate = g.goal()
	var s := out.half.y / g.half.y
	var local := Basis(Vector3.UP, PI) * (g.frame.affine_inverse() * camera.global_position) * s
	var depth := maxf(0.03, -local.z)
	var b := out.frame.basis
	# Square on to the opening, with what stands between the eye and the far gate cut away.
	p.eye.global_transform = Transform3D(Basis(-b.x, b.y, -b.z), out.frame * Vector3(local.x, local.y, -depth))
	p.eye.set_frustum(out.half.y * 2.0, Vector2(local.x, -local.y), depth, depth + g.far)
	p.eye.current = true
	p.screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	g.look.set_shader_parameter("view", p.screen.get_texture())
	g.look.set_shader_parameter("seeing", 1.0)

func _seen(planes: Array, g: Gate) -> bool:
	for plane: Plane in planes:
		var out := true
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				if not plane.is_point_over(g.frame * Vector3(x * g.half.x, y * g.half.y, 0)): out = false
		if out: return false
	return true
