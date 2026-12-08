extends Node3D
# The portal module's portals. Everyone has their own pair (green first, purple second)
# and anyone can walk through any complete pair. Only the owner places or clears a pair;
# mp.gd tells the others.

const COLORS := [Color(0.22, 1.0, 0.12), Color(0.68, 0.16, 1.0)]
const HALF := Vector2(1.5, 2.1)
const RANGE := 110.0
const SPAN := [150.0, 90.0]   # farthest two may be apart: [arena, open world]
const CEILING := 950.0        # open worlds: none higher, so the climb cannot be skipped
const FASTEST := 60.0
const CHAIN := 3              # passes allowed before you must touch ground again

static var rings: Array = []
static var fills: Array = []

var game
var pairs: Dictionary = {}    # owner id -> [portal or null, portal or null]
var next := 0                 # which of yours the next shot places
var came_out = null           # the portal you left by: shut to you until you are clear of it
var wait := 0.0
var chain := 0

static func _paint(slot: int, solid: bool) -> StandardMaterial3D:
	if rings.is_empty():
		for color in COLORS:
			rings.append(_flat_colour(Color(color, 1.0)))
			fills.append(_flat_colour(Color(color, 0.5)))
	return rings[slot] if solid else fills[slot]

static func _flat_colour(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material

static func art(slot: int) -> Node3D:
	var root := Node3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.04
	torus.rings = 28
	torus.ring_segments = 5
	var disc := CylinderMesh.new()
	disc.top_radius = 0.9
	disc.bottom_radius = 0.9
	disc.height = 0.01
	disc.radial_segments = 28
	disc.rings = 1
	for spec in [[torus, _paint(slot, true)], [disc, _paint(slot, false)]]:
		var visual := MeshInstance3D.new()
		visual.mesh = spec[0]
		visual.material_override = spec[1]
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.transform = Transform3D(Basis.from_scale(Vector3(HALF.x, HALF.y, 0.4)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
		root.add_child(visual)
	return root

func mine() -> Array:
	return pairs.get(game.mp.me(), [null, null])

# ---------------------------------------------------------------- placing

func shoot() -> void:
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
	var slot := next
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
	for out in [0.0, 0.3, 0.7]:
		if normal.y > 0.7:
			tries.append(portal.pos + normal * (0.15 + out))
		elif normal.y < -0.7:
			tries.append(portal.pos + normal * (0.2 + out) + Vector3.DOWN * game.STAND_HEIGHT)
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
	if came_out != null and not _near(came_out, 0.5):
		came_out = null
	if chain >= CHAIN or game.mantle_time > 0.0:
		return
	for id in pairs:
		for slot in 2:
			var entry = pairs[id][slot]
			var exit = pairs[id][1 - slot]
			if entry == null or exit == null or (came_out != null and is_same(entry, came_out)):
				continue
			var normal: Vector3 = entry.normal
			var closing := -player.velocity.dot(normal)
			if not _near(entry, 0.12 + maxf(0.0, closing) * delta * 1.2):
				continue
			var standing := normal.y > 0.7 and player.is_on_floor()
			var pushing := absf(normal.y) < 0.7 and wish.dot(normal) < -0.3
			if closing > 0.5 or standing or pushing:
				_go(entry, exit)
				return

func _go(entry: Dictionary, exit: Dictionary) -> void:
	var feet := _exit_spot(exit)
	if feet == Vector3.INF:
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
	chain += 1
