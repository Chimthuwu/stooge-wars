extends Node3D
# The portal module's portals. Everyone has their own pair (pale first, rust second)
# and anyone can walk through any complete pair. Only the owner places or clears a pair;
# mp.gd tells the others. You can see through your own pair.

const COLORS := [Color(0.62, 0.74, 0.66), Color(0.72, 0.34, 0.14)]
# Bone to sea-green to deep teal; ember to rust to bruised plum.
const FAMILIES := [
	[Color(0.88, 0.83, 0.69), Color(0.32, 0.63, 0.50), Color(0.03, 0.24, 0.28)],
	[Color(0.97, 0.55, 0.16), Color(0.60, 0.22, 0.08), Color(0.27, 0.07, 0.25)],
]
const HALF := Vector2(1.5, 2.1)
const RANGE := 110.0
const SPAN := [150.0, 90.0]   # farthest two may be apart: [arena, open world]
const CEILING := 950.0        # open worlds: none higher, so the climb cannot be skipped
const FASTEST := 60.0
const CHAIN := 3              # passes allowed before you must touch ground again
const GunKit := preload("res://gun_kit.gd")
const MARGIN := 1.25          # the drawn sheet is this much larger than the opening
const LAYER := 1 << 18        # portal surfaces: the view through one leaves them out
const SIGHT := [45.0, 24.0]   # farthest you see through one: [desktop, web]
const VIEW := [Vector2i(400, 560), Vector2i(220, 308)]

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;

uniform vec3 pale;     // the family: lightest, middle, deepest
uniform vec3 mid;
uniform vec3 deep;
uniform sampler2D view : filter_linear, repeat_disable;
uniform float seeing = 0.0;   // 1 while the view through is being drawn
uniform float linked = 0.0;   // 0 while it has no partner
uniform float margin = 1.25;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Deep through middle to pale, with the middle bent a little warm or cool.
vec3 shade(float k) {
	k = clamp(k, 0.0, 1.0);
	vec3 c = mix(deep, mid, smoothstep(0.08, 0.55, k));
	return mix(c, pale, smoothstep(0.5, 0.95, k));
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0) * margin;
	float t = TIME * (0.15 + 0.2 * linked);
	float slow = noise(q * 3.5 + vec2(t, -t));
	float fine = noise(q * 11.0 - vec2(t * 1.7, t));
	float r = length(q) + (slow - 0.5) * 0.17 + (fine - 0.5) * 0.09;
	if (r > 1.13 || (r > 1.02 && noise(q * 7.0 + 3.0) < 0.52)) {
		discard;
	}
	// Two slow layers drifting against each other choose the shade.
	float turn = atan(q.y, q.x);
	vec2 ring = vec2(cos(turn - t * 0.35), sin(turn - t * 0.35));
	float wash = noise(ring * 1.6 + r * 1.3 + vec2(t * 0.3, 0.0));
	float drift = noise(q * 2.2 + vec2(-t * 0.5, t * 0.35) + wash * 1.5);
	float tone = (wash * 0.55 + drift * 0.75 - 0.15) + (fine - 0.5) * 0.22;
	tone = (tone - 0.5) * 1.8 + 0.5;
	vec3 rim = shade(tone);
	vec3 colour;
	if (r < 0.91) {
		float swirl = noise(vec2(cos(turn + r * 4.0 - t * 2.0), sin(turn + r * 4.0 - t * 2.0)) * 2.5 + r * 3.0);
		vec3 depth = shade(swirl * 0.7 + drift * 0.5 - 0.1);
		if (seeing > 0.5) {
			float bend = smoothstep(0.55, 0.91, r);
			vec2 ripple = q * sin(r * 26.0 - TIME * 2.2) * 0.012 * bend;
			colour = texture(view, vec2(q.x + 1.0, 1.0 - q.y) * 0.5 + ripple).rgb;
			colour = mix(colour, depth * 0.55, bend * bend * (0.35 + 0.45 * swirl));
		} else {
			colour = vec3(0.012, 0.011, 0.012) + depth * (0.04 + (0.08 + linked * 0.4) * swirl * swirl) * smoothstep(0.05, 0.9, r);
		}
	} else {
		// A worn lip, then bands of the deeper shades out to a charred, torn edge.
		float lip = 1.0 - smoothstep(0.0, 0.075, abs(r - 0.95));
		float vein = smoothstep(0.5, 0.82, fine);
		float out_to = smoothstep(0.96, 1.12, r);
		colour = mix(shade(tone * 0.8 - out_to * 0.45) * (0.55 + 0.3 * vein), deep * 0.22, out_to);
		colour = mix(colour, shade(tone + 0.22) * (0.8 + 0.35 * slow), lip * (0.45 + 0.55 * linked));
	}
	ALBEDO = colour;
}
"""

static var shader: Shader
static var lamps: Array = []

var game
var pairs: Dictionary = {}    # owner id -> [portal or null, portal or null]
var next := 0                 # which of yours the next shot places
var came_out = null           # the portal you left by: shut to you until you are clear of it
var out_time := 0.0
var wait := 0.0
var told := 0.0               # so a refusal on the way in is not repeated every frame
var chain := 0
var screen: SubViewport       # the view through whichever of yours you are looking at
var eye: Camera3D
var slow_time := 0.0
var blind := false            # a slow browser gives up the view through

# The gun's indicator and the pickup: the same family of shades, drifting slowly.
const LAMP := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 pale;
uniform vec3 mid;
uniform vec3 deep;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float k = 0.5 + 0.28 * sin(at.x * 70.0 + at.z * 45.0 - TIME * 0.9) + 0.22 * sin(at.y * 23.0 - at.z * 120.0 + TIME * 0.55);
	vec3 c = mix(deep, mid, smoothstep(0.1, 0.55, k));
	ALBEDO = mix(c, pale, smoothstep(0.5, 0.95, k)) * 0.82;
}
"""

static func _shades(material: ShaderMaterial, slot: int) -> void:
	for i in 3:
		var colour: Color = FAMILIES[slot][i]
		material.set_shader_parameter(["pale", "mid", "deep"][i], Vector3(colour.r, colour.g, colour.b))

static func _paint(slot: int, _solid_paint: bool = true) -> ShaderMaterial:
	if lamps.is_empty():
		var code := Shader.new()
		code.code = LAMP
		for i in 2:
			var material := ShaderMaterial.new()
			material.shader = code
			_shades(material, i)
			lamps.append(material)
	return lamps[slot]

static func art(slot: int) -> Node3D:
	if shader == null:
		shader = Shader.new()
		shader.code = SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	_shades(material, slot)
	material.set_shader_parameter("margin", MARGIN)
	var quad := QuadMesh.new()
	quad.size = HALF * 2.0 * MARGIN
	var visual := MeshInstance3D.new()
	visual.mesh = quad
	visual.material_override = material
	visual.layers = LAYER
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var root := Node3D.new()
	root.add_child(visual)
	return root

# The module clamped beside the barrel: machined housing, emitter and one small lamp,
# which is returned and shows which portal is next.
static func module(parent: Node3D) -> MeshInstance3D:
	var kit := GunKit.new()
	var metal := GunKit.surface("metal")
	var steel := GunKit.surface("steel")
	var rubber := GunKit.surface("grip")
	kit.plate(metal, [Vector2(-0.08, -0.046), Vector2(-0.08, 0.008), Vector2(-0.098, 0.022), Vector2(-0.25, 0.022), Vector2(-0.27, 0.004), Vector2(-0.262, -0.046)], 0.046, GunKit.PARKER, -0.074)
	for z in [-0.235, -0.105]:
		kit.block(steel, Vector3(-0.056, -0.012, z), Vector3(0.088, 0.07, 0.016), GunKit.BLUED)
		kit.screw(Vector3(-0.101, 0.004, z), 0.006)
		kit.screw(Vector3(-0.101, -0.03, z), 0.006)
	for z in [-0.19, -0.17, -0.15]:
		kit.block(rubber, Vector3(-0.097, -0.012, z), Vector3(0.004, 0.034, 0.007), GunKit.SOOT, 0.0015)
	kit.lathe(steel, Vector3(-0.076, -0.014, -0.262), [Vector2(0, 0.022), Vector2(0.016, 0.022), Vector2(0.02, 0.016), Vector2(0.04, 0.016), Vector2(0.044, 0.021), Vector2(0.058, 0.021), Vector2(0.062, 0.017), Vector2(0.062, 0.011), Vector2(0.05, 0.01)], GunKit.BARE)
	kit.rod(rubber, Vector3(-0.07, -0.046, -0.09), Vector3(-0.052, -0.058, -0.02), 0.007, GunKit.SOOT, 8)
	kit.rod(steel, Vector3(-0.074, 0.019, -0.115), Vector3(-0.074, 0.027, -0.115), 0.012, GunKit.BARE, 14)
	kit.build(parent)
	var dome := SphereMesh.new()
	dome.radius = 0.0085
	dome.height = 0.012
	dome.radial_segments = 12
	dome.rings = 6
	var light := MeshInstance3D.new()
	light.name = "Lamp"
	light.mesh = dome
	light.position = Vector3(-0.074, 0.029, -0.115)
	light.material_override = _paint(0)
	parent.add_child(light)
	return light

# ---------------------------------------------------------------- seeing through

func _ready() -> void:
	process_priority = 100   # after the camera has moved
	screen = SubViewport.new()
	screen.size = VIEW[1 if OS.has_feature("web") else 0]
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(screen)
	eye = Camera3D.new()
	eye.cull_mask = 0xFFFFF & ~(LAYER | game.VIEWMODEL_LAYER)
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	screen.add_child(eye)

static func _frame(portal: Dictionary) -> Transform3D:
	return Transform3D(Basis(portal.up.cross(portal.normal), portal.up, portal.normal), portal.pos)

func _process(delta: float) -> void:
	var web := 1 if OS.has_feature("web") else 0
	var camera: Camera3D = game.camera
	var pair: Array = mine()
	var linked_now := {}
	for id in pairs:
		var whole: bool = pairs[id][0] != null and pairs[id][1] != null
		for portal in pairs[id]:
			if portal != null:
				var material: ShaderMaterial = portal.node.get_child(0).material_override
				material.set_shader_parameter("linked", 1.0 if whole else 0.0)
				material.set_shader_parameter("seeing", 0.0)
	var best := -1
	var closest: float = SIGHT[web]
	if camera != null and pair[0] != null and pair[1] != null and not blind:
		var from: Vector3 = camera.global_position
		for slot in 2:
			var portal: Dictionary = pair[slot]
			var away: float = from.distance_to(portal.pos)
			if away < closest and (from - portal.pos).dot(portal.normal) > 0.02 and _on_screen(camera, portal):
				best = slot
				closest = away
	if best < 0:
		screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
		slow_time = 0.0
		return
	# A browser that cannot keep up while drawing it goes back to the swirl.
	if web == 1:
		slow_time = slow_time + delta if delta > 1.0 / 28.0 else maxf(0.0, slow_time - delta)
		blind = slow_time > 3.0
	var entry := _frame(pair[best])
	var exit := _frame(pair[1 - best])
	# Where your eye would be behind the way out, looking square through the opening.
	var local := Basis(Vector3.UP, PI) * (entry.affine_inverse() * camera.global_position)
	var depth := maxf(0.05, -local.z)
	var look := Basis(-exit.basis.x, exit.basis.y, -exit.basis.z)
	eye.global_transform = Transform3D(look, exit * Vector3(local.x, local.y, -depth))
	eye.set_frustum(HALF.y * 2.0, Vector2(local.x, -local.y), depth, depth + 400.0)
	eye.current = true
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	var shown: ShaderMaterial = pair[best].node.get_child(0).material_override
	shown.set_shader_parameter("view", screen.get_texture())
	shown.set_shader_parameter("seeing", 1.0)

func _on_screen(camera: Camera3D, portal: Dictionary) -> bool:
	var frame := _frame(portal)
	var points: Array = []
	for x in [-1.0, 0.0, 1.0]:
		for y in [-1.0, 0.0, 1.0]:
			points.append(frame * Vector3(x * HALF.x, y * HALF.y, 0))
	# Off screen only when every point is beyond the same side.
	for plane in camera.get_frustum():
		if points.all(func(point): return plane.is_point_over(point)):
			return false
	return true

func mine() -> Array:
	return pairs.get(game.mp.me(), [null, null])

# ---------------------------------------------------------------- placing

func shoot(which: int = -1) -> void:
	if wait > 0.0:
		return
	wait = 0.25
	var open := 1 if game.arena_choice >= game.SKY else 0
	var from: Vector3 = game.camera.global_position
	var forward: Vector3 = -game.camera.global_transform.basis.z
	var hit := _ray(from, from + forward * RANGE)
	game._play_cue("portal_fire")
	if hit.is_empty() or not _solid(hit.collider):
		_refuse("NO PORTAL HERE")
		return
	var normal: Vector3 = hit.normal.normalized()
	if open == 1 and (hit.position.y > CEILING or (is_instance_valid(game.sky_world) and game.sky_world.on_moon)):
		_refuse("TOO HIGH FOR PORTALS")
		return
	var up := Vector3.UP
	if absf(normal.y) > 0.9:
		up = Vector3(forward.x, 0, forward.z)
		if up.length() < 0.01:
			up = -game.player.global_transform.basis.z
	up = (up - normal * up.dot(normal)).normalized()
	var right := up.cross(normal)
	# Near an edge the portal slides along until all of it is on the surface.
	var at := Vector3.INF
	for shift in [Vector2.ZERO, Vector2(0, 0.5), Vector2(0, -0.5), Vector2(0.45, 0), Vector2(-0.45, 0), Vector2(0, 1.0), Vector2(0, -1.0), Vector2(0.8, 0), Vector2(-0.8, 0), Vector2(0, 1.6), Vector2(0, -1.6), Vector2(1.3, 0), Vector2(-1.3, 0)]:
		var spot: Vector3 = hit.position + right * shift.x + up * shift.y
		if _flat(spot, normal, right, up):
			at = spot
			break
	if at == Vector3.INF:
		_refuse("NOT ENOUGH ROOM")
		return
	var portal := {"pos": at + normal * 0.04, "normal": normal, "up": up}
	if _exit_spot(portal) == Vector3.INF:
		_refuse("NOT ENOUGH ROOM")
		return
	var slot := next if which < 0 else which
	for id in pairs:
		for i in 2:
			var other = pairs[id][i]
			if other != null and not (id == game.mp.me() and i == slot) and other.pos.distance_to(portal.pos) < 3.2:
				_refuse("TOO CLOSE TO A PORTAL")
				return
	var partner = mine()[1 - slot]
	if partner != null and partner.pos.distance_to(portal.pos) > SPAN[open]:
		remove(game.mp.me(), 1 - slot)
		game.mp.send({"t": "portal", "i": 1 - slot, "a": game.arena_choice})
		game._feedback("TOO FAR: OTHER PORTAL CLOSED", 1.6, 2)
	place(game.mp.me(), slot, portal.pos, normal, up)
	share(slot)
	next = 1 - slot

func _refuse(why: String) -> void:
	game._play_cue("portal_fail")
	game._feedback(why, 0.9, 2)

func share(slot: int, to: int = 0) -> void:
	var portal = mine()[slot]
	if portal == null:
		return
	var message := {"t": "portal", "i": slot, "a": game.arena_choice, "p": game.mp._packed(portal.pos),
		"n": game.mp._packed(portal.normal), "u": game.mp._packed(portal.up)}
	if to > 0:
		message.to = to
	game.mp.send(message)

func place(id: int, slot: int, pos: Vector3, normal: Vector3, up: Vector3) -> void:
	normal = normal.normalized()
	up = (up - normal * up.dot(normal)).normalized()
	if normal.length() < 0.9 or up.length() < 0.9:
		return
	remove(id, slot)
	if not pairs.has(id):
		pairs[id] = [null, null]
	var node := art(slot)
	add_child(node)
	node.global_transform = Transform3D(Basis(up.cross(normal), up, normal), pos)
	pairs[id][slot] = {"pos": pos, "normal": normal, "up": up, "node": node}
	game._play_cue_3d("portal_open", pos)

func remove(id: int, slot: int) -> void:
	if not pairs.has(id) or pairs[id][slot] == null:
		return
	pairs[id][slot].node.queue_free()
	pairs[id][slot] = null

func drop(id: int) -> void:
	remove(id, 0)
	remove(id, 1)
	pairs.erase(id)

# Yours only, and tell the room.
func drop_mine() -> void:
	next = 0
	var id: int = game.mp.me()
	if pairs.has(id):
		drop(id)
		game.mp.send({"t": "portal_clear"})

func clear_all() -> void:
	for id in pairs.keys():
		drop(id)
	next = 0
	came_out = null
	chain = 0

# ---------------------------------------------------------------- surfaces

# A bounce pad under a working portal stays quiet, so you go in and are not thrown off.
func covers(pad_at: Vector3, reach: float) -> bool:
	for id in pairs:
		if pairs[id][0] == null or pairs[id][1] == null:
			continue
		for portal in pairs[id]:
			var away: Vector3 = portal.pos - pad_at
			if Vector2(away.x, away.z).length() < reach + HALF.x * 0.8 and absf(away.y) < 2.2:
				return true
	return false

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return game._movement_ray(from, to)

# Still things only: not moving platforms, grapple knots, the climb or the moon.
func _solid(body) -> bool:
	return body is StaticBody3D and not body is AnimatableBody3D and not body.has_meta("knot") and not body.has_meta("slick")

func _flat(at: Vector3, normal: Vector3, right: Vector3, up: Vector3) -> bool:
	for corner in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var point: Vector3 = at + right * corner.x * HALF.x * 0.75 + up * corner.y * HALF.y * 0.75
		var hit := _ray(point + normal * 0.25, point - normal * 0.2)
		if hit.is_empty() or not _solid(hit.collider) or absf((hit.position - at).dot(normal)) > 0.08 or hit.normal.dot(normal) < 0.97:
			return false
	return true

# Where your feet go when you come out, with room for all of you. INF when there is none.
func _exit_spot(portal: Dictionary) -> Vector3:
	var normal: Vector3 = portal.normal
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = game.STAND_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.exclude = game.mp.bodies().map(func(body): return body.get_rid())
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var tries: Array = []
	var up: Vector3 = portal.up
	var right := up.cross(normal)
	var aside: Array = [Vector3.ZERO]
	if absf(normal.y) > 0.7:
		aside.append_array([right * 0.7, -right * 0.7, up * 0.8, -up * 0.8])
	for out in [0.0, 0.3, 0.7]:
		if normal.y > 0.7:
			for side in aside:
				tries.append(portal.pos + side + normal * (0.15 + out))
		elif normal.y < -0.7:
			for side in aside:
				tries.append(portal.pos + side + normal * (0.2 + out) + Vector3.DOWN * game.STAND_HEIGHT)
		else:
			for drop_by in [-0.9, -0.6, -0.3, 0.0, 0.3]:
				tries.append(portal.pos + normal * (0.55 + out) + Vector3.UP * drop_by)
	for feet in tries:
		var middle: Vector3 = feet + Vector3.UP * (game.STAND_HEIGHT * 0.5 + 0.02)
		query.transform = Transform3D(Basis(), middle)
		# Not through the surface or anything else, and nothing in the way.
		if space.intersect_shape(query, 1).is_empty() and _ray(portal.pos + normal * 0.1, middle).is_empty():
			# Arenas have an outside to fall into; the sky loops you back.
			if game.arena_choice >= game.SKY or not _ray(middle, middle + Vector3.DOWN * 80.0).is_empty():
				return feet
	return Vector3.INF

# ---------------------------------------------------------------- going through

func _near(portal: Dictionary, reach: float) -> bool:
	var normal: Vector3 = portal.normal
	var up: Vector3 = portal.up
	var from: Vector3 = game.player.global_position + Vector3.UP * 0.9 - portal.pos
	var depth := from.dot(normal)
	var extent := 0.38 + 0.52 * absf(normal.y)
	return depth > -0.3 and depth - extent < reach and absf(from.dot(up.cross(normal))) < HALF.x + 0.25 and absf(from.dot(up)) < HALF.y + 0.25

# Called every physics frame, before the player moves, so no speed is lost to the wall.
func travel(delta: float, wish: Vector3) -> void:
	wait = maxf(0.0, wait - delta)
	var player: CharacterBody3D = game.player
	if player.is_on_floor() and came_out == null:
		chain = 0
	out_time += delta
	told = maxf(0.0, told - delta)
	if came_out != null and not _near(came_out, 0.5):
		came_out = null
	if game.mantle_time > 0.0:
		return
	for id in pairs:
		for slot in 2:
			var entry = pairs[id][slot]
			var exit = pairs[id][1 - slot]
			if entry == null or exit == null:
				continue
			var normal: Vector3 = entry.normal
			var pushing := absf(normal.y) < 0.7 and wish.dot(normal) < -0.3
			# The way you came out stays shut until you are clear, unless you turn and walk back in.
			if came_out != null and is_same(entry, came_out) and not (pushing and out_time > 0.4):
				continue
			var closing := -player.velocity.dot(normal)
			if not _near(entry, 0.12 + maxf(0.0, closing) * delta * 1.2):
				continue
			var standing := normal.y > 0.7 and player.is_on_floor()
			if closing > 0.5 or standing or pushing:
				if chain < CHAIN:
					_go(entry, exit)
				elif told <= 0.0:
					told = 1.0
					_refuse("LAND FIRST")
				return

func _go(entry: Dictionary, exit: Dictionary) -> void:
	var feet := _exit_spot(exit)
	if feet == Vector3.INF:
		if told <= 0.0:
			told = 1.0
			_refuse("THE WAY OUT IS BLOCKED")
		return
	var player: CharacterBody3D = game.player
	var from := Basis(entry.up.cross(entry.normal), entry.up, entry.normal)
	var to := Basis(exit.up.cross(exit.normal), exit.up, exit.normal)
	var inside := from.inverse() * player.velocity
	var velocity := to * Vector3(-inside.x, inside.y, -inside.z)
	var normal: Vector3 = exit.normal
	# Always enough to carry you clear of the way out.
	var least := 8.0 if normal.y > 0.7 else 4.0
	var along := velocity.dot(normal)
	if along < least:
		velocity += normal * (least - along)
	velocity = velocity.limit_length(FASTEST)
	if absf(normal.y) < 0.7:
		if absf(entry.normal.y) < 0.7:
			var before := atan2(entry.normal.x, entry.normal.z) + PI
			player.rotation.y += atan2(normal.x, normal.z) - before
		else:
			player.rotation.y = atan2(-normal.x, -normal.z)
	game._release_grapple(false)
	game._end_slide()
	game._play_cue_3d("portal_through", entry.pos)
	player.global_position = feet
	player.velocity = velocity
	player.reset_physics_interpolation()
	game.air_momentum = true
	game.air_time = 0.0
	game.left_speed = Vector2(velocity.x, velocity.z).length()
	game.dodge_time_left = 0.0
	game.sky_pad_side = 0.0
	game.jumps_used = 1
	game.coyote_left = 0.0
	if is_instance_valid(game.sky_world):
		# Build what you arrive in at once, or you could drop through it.
		game.sky_world.peak = feet.y
		game.sky_world._stream(feet, 10000)
		game.sky_world._cut_far()
	game._play_cue("portal_through")
	came_out = exit
	out_time = 0.0
	chain += 1
