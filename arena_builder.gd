extends RefCounted

const TextureFactory := preload("res://texture_factory.gd")

# Shared industrial palette. Materials are created per use so animated fades
# and heat never mutate another object.
const CARBON := Color(0.199, 0.191, 0.178)
const STEEL := Color(0.31, 0.30, 0.28)
const LIGHT_STEEL := Color(0.43, 0.41, 0.37)
const DECK := Color(0.344, 0.33, 0.307)
# The accent colour. It was cyan; the name stays so every use follows it.
const CYAN := Color(0.55, 0.52, 0.45)
const AMBER := Color(0.78, 0.36, 0.13)
const HEALTH := Color(0.22, 0.95, 0.30)
const FLAK := Color(1.0, 0.14, 0.055)
static var quake_materials: Dictionary = {}

# Neon of the high platforms and the arena fence.
const ACID := Color(0.42, 0.85, 0.10)
const VIOLET := Color(0.50, 0.10, 0.72)
static var neon_materials: Dictionary = {}

static func neon_material(color: Color, energy: float) -> StandardMaterial3D:
	var key := "%s:%s" % [color.to_html(), energy]
	if not neon_materials.has(key):
		neon_materials[key] = create_material(color.darkened(0.5), 0.2, 0.6, color, energy)
	return neon_materials[key]

# Holds fighters inside the arena without any physics body, so rays, rockets and
# the grapple never meet an unseen wall. Over a void, a net throws you back up.
class Fence extends Node3D:
	const NET_DAMAGE := 15
	var half := Vector2(50, 50)
	var top := 44.0
	var net_y := -INF
	var net_lift := 13.0
	var net_wait := 0.0

	func _ready() -> void:
		# After the game has moved everyone.
		process_physics_priority = 100

	func hold(body: Node3D) -> void:
		var at := body.global_position
		var inside := Vector3(clampf(at.x, -half.x, half.x), minf(at.y, top), clampf(at.z, -half.y, half.y))
		if inside.is_equal_approx(at):
			return
		body.global_position = inside
		if body is CharacterBody3D:
			if inside.x != at.x:
				body.velocity.x = 0.0
			if inside.z != at.z:
				body.velocity.z = 0.0
			if inside.y != at.y:
				body.velocity.y = minf(body.velocity.y, 0.0)

	func _physics_process(delta: float) -> void:
		var game := get_parent().get_parent()
		var player = game.get("player") if game else null
		if not is_instance_valid(player):
			return
		hold(player)
		var mp = game.get("mp")
		if mp:
			for body in mp.bodies():
				if body != player and is_instance_valid(body) and body.is_inside_tree():
					hold(body)
		net_wait = maxf(0.0, net_wait - delta)
		if net_wait <= 0.0 and player.global_position.y < net_y and game.get("game_state") == "playing":
			net_wait = 0.6
			game._release_grapple()
			player.velocity.y = net_lift
			game.jumps_used = 1
			game.air_momentum = true
			game._play_cue("jump_pad")
			game._player_damage(NET_DAMAGE)

static func _add_fence(root: Node3D, half: Vector2, line_heights: Array, gravity: float = 15.0, net: bool = false) -> void:
	var fence := Fence.new()
	fence.name = "Fence"
	fence.half = half
	if net:
		fence.net_y = -3.0
		fence.net_lift = sqrt(2.0 * gravity * 13.0)
	root.add_child(fence)
	# Thin lines show where the edge is. They are only looks.
	var line := neon_material(VIOLET, 1.4)
	var edge := half + Vector2(0.45, 0.45)
	for side: float in [-1.0, 1.0]:
		for y: float in line_heights:
			add_detail(root, "FenceLineX", Vector3(side * edge.x, y, 0), Vector3(0.08, 0.08, edge.y * 2.0), line)
			add_detail(root, "FenceLineZ", Vector3(0, y, side * edge.y), Vector3(edge.x * 2.0, 0.08, 0.08), line)
		for other: float in [-1.0, 1.0]:
			var high: float = line_heights.back()
			var low: float = -3.0 if net else 14.0
			add_detail(root, "FencePost", Vector3(side * edge.x, (low + high) * 0.5, other * edge.y), Vector3(0.18, high - low, 0.18), line)
	if net:
		var mesh_line := neon_material(ACID, 0.7)
		for i in range(-4, 5):
			add_detail(root, "NetX", Vector3(half.x * i / 4.0, -3.4, 0), Vector3(0.07, 0.05, half.y * 2.0), mesh_line)
		for i in range(-6, 7):
			add_detail(root, "NetZ", Vector3(0, -3.4, half.y * i / 6.0), Vector3(half.x * 2.0, 0.05, 0.07), mesh_line)

# A floating slab (`top` is its walking surface) with a hook mast on the side away
# from the middle: hook the lit head, let go, and drop onto the deck.
# `built` is a platform that something holds up (the map's works file builds what): painted edges, no
# neon and no keel.
static func _add_float(root: Node3D, top: Vector3, size: Vector2, built := false) -> void:
	_note_deck(root, top, size)
	var rock := palette_material("carbon")
	var acid := palette_material("hazard") if built else neon_material(ACID, 1.6)
	var violet := dress_material("amber") if built else neon_material(VIOLET, 2.2)
	add_box(root, "FloatDeck", top - Vector3(0, 0.3, 0), Vector3(size.x, 0.6, size.y), rock)
	add_detail(root, "FloatPanel", top + Vector3(0, 0.01, 0), Vector3(size.x - 1.2, 0.02, size.y - 1.2), palette_material("deck"))
	for side: float in [-1.0, 1.0]:
		add_detail(root, "FloatEdgeX", top + Vector3(side * size.x * 0.5, -0.05, 0), Vector3(0.14, 0.16, size.y + 0.14), acid)
		add_detail(root, "FloatEdgeZ", top + Vector3(0, -0.05, side * size.y * 0.5), Vector3(size.x + 0.14, 0.16, 0.14), acid)
	if not built:
		add_detail_cylinder(root, "FloatKeel", top - Vector3(0, 1.5, 0), minf(size.x, size.y) * 0.3, 0.15, 1.8, rock)
		add_detail_cylinder(root, "FloatCore", top - Vector3(0, 2.55, 0), 0.3, 0.05, 0.5, violet)
	var out := Vector3(0, 0, 1)
	if absf(top.x) > absf(top.z):
		out = Vector3(signf(top.x), 0, 0)
	elif top.z < 0.0:
		out = Vector3(0, 0, -1)
	var foot := top + out * ((size.x if out.x != 0.0 else size.y) * 0.5 - 0.3)
	add_box(root, "HookMast", foot + Vector3(0, 2.25, 0), Vector3(0.3, 4.5, 0.3), palette_material("steel"))
	add_box(root, "HookHead", foot + Vector3(0, 5.0, 0), Vector3(1.1, 1.1, 1.1), violet)

static func _guns(kind: String, spots: Array) -> Array:
	return spots.map(func(at: Vector3) -> Dictionary: return {"pos": at, "kind": kind})

static func quake_material(kind: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key := "%s:%s" % [kind, tint.to_html()]
	if quake_materials.has(key):
		return quake_materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = TextureFactory.quake_surface(kind)
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.metallic = 0.0
	mat.roughness = 1.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.5
	mat.uv1_triplanar_sharpness = 32.0
	if kind in ["stone", "floor", "brick"]:
		var maps := TextureFactory.masonry(kind)
		mat.normal_enabled = true
		mat.normal_texture = maps[0]
		mat.roughness_texture = maps[1]
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.uv1_scale = Vector3.ONE * (0.25 if kind == "brick" else 0.32)
		mat.albedo_color = tint.lightened(0.18)
	if kind == "lava":
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = 0.9
	quake_materials[key] = mat
	return mat

static func add_brush(parent: Node3D, label: String, corner_min: Vector3, corner_max: Vector3, mat: StandardMaterial3D, collide: bool = true) -> void:
	var size := corner_max - corner_min
	var center := (corner_min + corner_max) * 0.5
	if collide:
		add_box(parent, label, center, size, mat)
	else:
		add_detail(parent, label, center, size, mat)

static func add_wall(parent: Node3D, label: String, axis: String, fixed_min: float, fixed_max: float, span_min: float, span_max: float, y_min: float, y_max: float, openings: Array, mat: StandardMaterial3D) -> void:
	var spans: Array = []
	for opening in openings:
		var lo: float = opening.lo
		var hi: float = opening.hi
		if lo > span_min:
			spans.append([span_min, minf(lo, span_max), y_min, y_max])
		var sill: float = opening.get("sill", 0.0)
		if sill > y_min:
			spans.append([maxf(lo, span_min), minf(hi, span_max), y_min, sill])
		if opening.top < y_max:
			spans.append([maxf(lo, span_min), minf(hi, span_max), opening.top, y_max])
		span_min = maxf(span_min, hi)
	if span_min < span_max:
		spans.append([span_min, span_max, y_min, y_max])
	for index in range(spans.size()):
		var part: Array = spans[index]
		if part[1] <= part[0] or part[3] <= part[2]:
			continue
		if axis == "x":
			add_brush(parent, label + str(index), Vector3(fixed_min, part[2], part[0]), Vector3(fixed_max, part[3], part[1]), mat)
		else:
			add_brush(parent, label + str(index), Vector3(part[0], part[2], fixed_min), Vector3(part[1], part[3], fixed_max), mat)

# Ramps are walked, not climbed. These are the numbers every arena's flights are held to, and
# `tools/ramp_check.gd` walks each one with the real controller and fails it if it cannot be run up
# without jumping. The player's floor_max_angle is 45 degrees, so this is a design rule, not the
# engine's limit: steeper than this stops feeling like a floor and starts feeling like a wall.
const RAMP_MAX_DEGREES := 25.0
# How far a ramp's slab carries on past its foot. Buried under the floor, it turns the foot into a
# slope leaving level ground instead of a wall the player has to jump.
const APRON := 0.8
const RAMP_COMFORT_DEGREES := 18.0
const RAMP_MIN_WIDTH := 4.0

# The incline of a flight, in degrees, both ways round.
static func ramp_degrees(entry: Vector3, landing: Vector3) -> float:
	var delta := landing - entry
	return rad_to_deg(atan(absf(delta.y) / maxf(Vector2(delta.x, delta.z).length(), 0.01)))

static func _warn_ramp(label: String, entry: Vector3, landing: Vector3) -> void:
	var degrees := ramp_degrees(entry, landing)
	if degrees > RAMP_MAX_DEGREES:
		push_warning("%s is %.1f degrees, over the %.0f degree limit" % [label, degrees, RAMP_MAX_DEGREES])

static func add_ramp_x(parent: Node3D, label: String, entry: Vector3, landing: Vector3, width: float, mat: StandardMaterial3D) -> void:
	_warn_ramp(label, entry, landing)
	var delta := landing - entry
	var angle := atan(delta.y / delta.x)
	var normal := Vector3(-sin(angle), cos(angle), 0)
	var run := Vector2(delta.x, delta.y)
	# The slab runs on past the foot and is buried under the floor there, so the foot is a slope
	# meeting a floor and not a 0.2 m lip at the end of a slab. It stops dead at the landing.
	var length := run.length() + APRON
	var center := (entry + landing) * 0.5 - normal * 0.2 - Vector3(run.normalized().x, run.normalized().y, 0) * (APRON * 0.5 - 0.05)
	add_box(parent, label, center, Vector3(length, 0.4, width), mat, Vector3(0, 0, angle))

static func add_stairs(parent: Node3D, label: String, bottom: Vector3, top: Vector3, width: float, mat: StandardMaterial3D) -> void:
	_warn_ramp(label, bottom, top)
	var rise := top.y - bottom.y
	var count := maxi(1, roundi(rise / 0.25))
	var along_x := absf(top.x - bottom.x) > absf(top.z - bottom.z)
	var run := absf(top.x - bottom.x) if along_x else absf(top.z - bottom.z)
	for k in range(1, count + 1):
		var progress := float(k) / count
		var height := rise * progress
		var end := bottom.lerp(top, progress)
		var start := bottom.lerp(top, float(k - 1) / count)
		var center := (start + end) * 0.5
		var depth := run / count
		var size := Vector3(depth, height, width) if along_x else Vector3(width, height, depth)
		center.y = bottom.y + height * 0.5
		add_brush(parent, label + "Tread", center - size * 0.5, center + size * 0.5, mat, false)
	var slope_angle := atan(rise / maxf(run, 0.01))
	var slope_center := (bottom + top) * 0.5 - Vector3.UP * 0.2
	var slope_size := Vector3(sqrt(run * run + rise * rise), 0.4, width) if along_x else Vector3(width, 0.4, sqrt(run * run + rise * rise))
	# The hidden ramp has to rise the way the stairs go, so its tilt is taken from the direction of
	# travel: a flight running back down the -x or -z axis is the same stairs reflected, and a fixed
	# sign leaves its collider leaning the wrong way.
	var tilt := Vector3(0, 0, slope_angle * signf(top.x - bottom.x)) if along_x else Vector3(-slope_angle * signf(top.z - bottom.z), 0, 0)
	var slope := add_box(parent, label + "RampCollision", slope_center, slope_size, mat, tilt)
	slope.get_child(0).visible = false
	# What is drawn under the treads is solid stone, so it is solid: without this you walked in at the side.
	var away := Vector3(0, 0, width * 0.5) if along_x else Vector3(width * 0.5, 0, 0)
	var foot := Vector3(top.x, bottom.y, top.z)
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = PackedVector3Array([bottom - away, bottom + away, foot - away, foot + away, top - away - Vector3.UP * 0.05, top + away - Vector3.UP * 0.05])
	var mass := CollisionShape3D.new()
	mass.shape = wedge
	var under := StaticBody3D.new()
	under.name = label + "Mass"
	under.add_child(mass)
	parent.add_child(under)

static func palette_material(family: String) -> StandardMaterial3D:
	match family:
		"carbon": return _textured(create_material(CARBON, 0.55, 0.7), "panel")
		"steel": return _textured(create_material(STEEL, 0.65, 0.55), "bronze")
		"light_steel": return _textured(create_material(LIGHT_STEEL, 0.65, 0.5), "bronze")
		"deck": return _textured(create_material(DECK, 0.55, 0.65), "tread")
		"hazard": return _textured(create_material(Color(0.85, 0.72, 0.53), 0.35, 0.7), "hazard")
		"cyan": return create_material(CYAN.darkened(0.35), 0.7, 0.55, CYAN, 0.18)
		"amber": return create_material(AMBER.darkened(0.45), 0.3, 0.55, AMBER, 0.4)
		"health": return create_material(HEALTH, 0.2, 0.25, HEALTH, 2.8)
		"flak": return create_material(FLAK, 0.2, 0.3, FLAK, 2.6)
	return create_material(CARBON)

static func _textured(mat: StandardMaterial3D, kind: String) -> StandardMaterial3D:
	var textures := TextureFactory.surface(kind)
	mat.albedo_texture = textures.albedo
	mat.normal_enabled = true
	mat.normal_texture = textures.normal
	mat.normal_scale = 0.62
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	return mat

# Shared material creation helper
static func create_material(color: Color, metallic: float = 0.6, roughness: float = 0.4, emission_color: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_energy > 0.0 and emission_color != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = emission_color
		mat.emission_energy_multiplier = emission_energy
	elif metallic >= 0.35:
		_textured(mat, "brushed")
	return mat

# Solid box with BoxShape3D collision
static func add_box(parent: Node3D, label: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos
	body.rotation = rot
	
	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)
	
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	
	parent.add_child(body)
	return body

# A slab whose top face passes through both walkable endpoints. Extend it
# slightly into each adjoining floor so the collision surfaces have no gap.
static func add_ramp(parent: Node3D, label: String, entry: Vector3, landing: Vector3, width: float, mat: StandardMaterial3D, trim: StandardMaterial3D = null) -> void:
	_warn_ramp(label, entry, landing)
	var delta := landing - entry
	var angle := atan(-delta.y / delta.z)
	var normal := Vector3(0, cos(angle), sin(angle))
	var length := Vector2(delta.y, delta.z).length() + APRON
	var center := (entry + landing) * 0.5 - normal * 0.2 - Vector3(0, delta.y, delta.z).normalized() * (APRON * 0.5 - 0.05)
	var rotation := Vector3(angle, 0, 0)
	add_box(parent, label, center, Vector3(width, 0.4, length), mat, rotation)
	if trim != null:
		for side in [-1.0, 1.0]:
			add_detail(parent, label + "Hazard", center + normal * 0.25 + Vector3(side * (width * 0.5 - 0.25), 0, 0), Vector3(0.5, 0.1, length), trim, rotation)
			for step in range(-3, 4):
				var along := Vector3(0, -sin(angle), cos(angle)) * (float(step) * length / 8.0)
				var stripe_mat := palette_material("carbon")
				add_detail(parent, label + "Stripe", center + normal * 0.31 + along + Vector3(side * (width * 0.5 - 0.25), 0, 0), Vector3(0.48, 0.03, 0.28), stripe_mat, rotation)

# Support walls under a ramp's two long edges, from its slab down to the ground: a body cannot slide
# in under an open slab and be pinned there. The walls go from the foot to the landing, under the
# slab's own angle, and reach a little past the ground at the foot (buried, so nothing to step on).
static func add_ramp_skirts(parent: Node3D, label: String, entry: Vector3, landing: Vector3, width: float, mat: StandardMaterial3D) -> void:
	var delta := landing - entry
	var angle := atan(-delta.y / delta.z)
	var normal := Vector3(0, cos(angle), sin(angle))
	var slope := Vector3(0, delta.y, delta.z).normalized()
	var run := delta.length()
	# From 3 m up the slope to the landing: the foot stays open, and the underside is high enough
	# to stand under only past that point, so the walls close the gap a body could be pinned in.
	var start := 3.0
	var mid := entry + slope * ((start + run) * 0.5)
	var rotation := Vector3(angle, 0, 0)
	for side in [-1.0, 1.0]:
		var at := mid + Vector3(side * (width * 0.5 - 0.15), 0, 0) - normal * 1.2
		add_box(parent, label + "Skirt", at, Vector3(0.3, 2.6, run - start), mat, rotation)

# Visual-only detail box (no collision)
# Overhead metal that is meant to be hooked, not walked into. It lives on a layer of its own: the
# grapple ray looks at it, players, bots, bullets and pickups never collide with it. The visible
# beam and the collider are the same box, so there is no target floating beside the geometry.
const GRAPPLE_LAYER := 1 << 9

static func add_grapple_box(parent: Node3D, label: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = GRAPPLE_LAYER
	body.collision_mask = 0
	body.set_meta("grapple", true)
	body.position = pos
	body.rotation_degrees = rot
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	body.add_child(node)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	return body

static func add_detail(parent: Node3D, label: String, pos: Vector3, size: Vector3, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = label
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	mesh_inst.rotation = rot
	parent.add_child(mesh_inst)
	return mesh_inst

# Visual-only cylinder detail
static func add_detail_cylinder(parent: Node3D, label: String, pos: Vector3, top_rad: float, bot_rad: float, height: float, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = label
	var cyl_mesh := CylinderMesh.new()
	cyl_mesh.top_radius = top_rad
	cyl_mesh.bottom_radius = bot_rad
	cyl_mesh.height = height
	# Straight sides need only the two end rings. Keep broad rims smooth,
	# but spend fewer segments on cables, chains and narrow prop details.
	cyl_mesh.rings = 0
	var radius := maxf(top_rad, bot_rad)
	if radius <= 0.12:
		cyl_mesh.radial_segments = 12
	elif radius <= 0.5:
		cyl_mesh.radial_segments = 24
	mesh_inst.mesh = cyl_mesh
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	mesh_inst.rotation = rot
	parent.add_child(mesh_inst)
	return mesh_inst

# Broad shadowless pools supplement the existing small accent lights.
static func add_arena_fill(parent: Node3D, pos: Vector3, color: Color, radius: float) -> void:
	var light := OmniLight3D.new()
	light.name = "ArenaFill"
	light.position = pos
	light.light_color = color.lerp(Color(0.82, 0.83, 0.8), 0.85)
	light.light_energy = 1.1
	light.omni_range = radius
	light.shadow_enabled = false
	parent.add_child(light)

# Hanging fixtures are decorative only; they never become hook or movement targets.
static func add_fixture(parent: Node3D, pos: Vector3, color_family: String) -> void:
	var housing := palette_material("carbon")
	var glow := palette_material(color_family)
	add_detail(parent, "FixtureHousing", pos, Vector3(2.4, 0.32, 0.8), housing)
	add_detail(parent, "FixtureLens", pos + Vector3(0, -0.19, 0), Vector3(1.9, 0.08, 0.5), glow)
	add_arena_fill(parent, pos + Vector3(0, -0.5, 0), AMBER if color_family == "amber" else CYAN, 10.0)

# Silhouettes are deliberately visual-only, keeping all traversal and hook targets unchanged.
static func add_landmarks(root: Node3D, choice: int) -> void:
	var metal := palette_material("carbon")
	var trim := palette_material("hazard")
	var beacon := palette_material("amber" if choice == 1 else "cyan")
	for side: float in [-1.0, 1.0]:
		var x := side * (46.0 if choice < 2 else 34.0)
		var z := -40.0 if choice < 2 else -26.0
		add_detail(root, "BeaconPylon", Vector3(x, 7, z), Vector3(2.4, 14, 2.4), metal)
		add_detail(root, "BeaconFoot", Vector3(x, 0.7, z), Vector3(3.2, 1.0, 3.2), trim)
		add_detail(root, "BeaconLens", Vector3(x, 13.8, z), Vector3(3.1, 0.5, 3.1), beacon)
		add_detail(root, "BeaconMast", Vector3(x, 16, z), Vector3(0.45, 4, 0.45), metal)
		add_arena_fill(root, Vector3(x, 12, z), AMBER if choice == 1 else CYAN, 17.0)

# Builds the 108x108m Bridgeworks Complex
static func build_bridgeworks(root: Node3D) -> Dictionary:
	var dark_carbon := palette_material("carbon")
	var brushed_steel := palette_material("steel")
	var light_steel := palette_material("light_steel")
	var cyan_conduit := palette_material("cyan")
	var hazard_orange := palette_material("hazard")
	var catwalk_metal := palette_material("deck")

	# 1. Main Ground Floor (108x108m at y=0)
	add_box(root, "Floor", Vector3(0, -0.5, 0), Vector3(108, 1, 108), dark_carbon)
	
	# Floor recessed panels and perimeter steel borders
	for x in [-48.0, -24.0, 0.0, 24.0, 48.0]:
		add_detail(root, "FloorGridX", Vector3(x, 0.02, 0), Vector3(0.35, 0.04, 106), light_steel)
	for z in [-48.0, -24.0, 0.0, 24.0, 48.0]:
		add_detail(root, "FloorGridZ", Vector3(0, 0.025, z), Vector3(106, 0.04, 0.35), light_steel)
	for x in [-36.0, -12.0, 12.0, 36.0]:
		for z in [-36.0, -12.0, 12.0, 36.0]:
			add_detail(root, "FloorPlate", Vector3(x, 0.008, z), Vector3(18, 0.016, 18), catwalk_metal)
		
	# Cyan floor energy conduits (emission energy >= 2.0)
	for x in [-12.0, 12.0]:
		add_detail(root, "FloorCyanConduit", Vector3(x, 0.03, 0), Vector3(0.5, 0.05, 96), cyan_conduit)
	for z in [-36.0, 36.0]:
		add_detail(root, "FloorCyanCrossConduit", Vector3(0, 0.035, z), Vector3(72, 0.05, 0.5), cyan_conduit)

	# 2. 14m High Enclosure Walls (Footprint 108x108m)
	# Walls at x = +-54 and z = +-54, 14m tall
	for x_side in [-54.0, 54.0]:
		add_box(root, "WallX", Vector3(x_side, 7.0, 0), Vector3(2.0, 14.0, 108.0), dark_carbon)
		# Structural buttresses along outer walls
		for z in [-42.0, -28.0, -14.0, 0.0, 14.0, 28.0, 42.0]:
			add_detail(root, "WallButtressX", Vector3(x_side * 0.98, 7.0, z), Vector3(1.2, 14.0, 2.2), light_steel)
			add_detail(root, "WallConduitStripX", Vector3(x_side * 0.965, 7.0, z), Vector3(0.3, 13.0, 0.35), cyan_conduit)
	for z_side in [-54.0, 54.0]:
		add_box(root, "WallZ", Vector3(0, 7.0, z_side), Vector3(108.0, 14.0, 2.0), dark_carbon)
		for x in [-42.0, -28.0, -14.0, 0.0, 14.0, 28.0, 42.0]:
			add_detail(root, "WallButtressZ", Vector3(x, 7.0, z_side * 0.98), Vector3(2.2, 14.0, 1.2), light_steel)
			add_detail(root, "WallConduitStripZ", Vector3(x, 7.0, z_side * 0.965), Vector3(0.35, 13.0, 0.3), cyan_conduit)

	# Wall base hazard trim
	for x_side in [-52.8, 52.8]:
		add_detail(root, "WallHazardTrimX", Vector3(x_side, 0.15, 0), Vector3(0.2, 0.3, 104), hazard_orange)
	for z_side in [-52.8, 52.8]:
		add_detail(root, "WallHazardTrimZ", Vector3(0, 0.15, z_side), Vector3(104, 0.3, 0.2), hazard_orange)
	for side in [-1.0, 1.0]:
		add_detail(root, "WallSkirtX", Vector3(side * 52.85, 0.8, 0), Vector3(0.25, 1.2, 104), brushed_steel)
		add_detail(root, "WallSkirtZ", Vector3(0, 0.8, side * 52.85), Vector3(104, 1.2, 0.25), brushed_steel)
		for other in [-1.0, 1.0]:
			add_detail(root, "CornerBracket", Vector3(side * 51.8, 3, other * 51.8), Vector3(1.4, 6, 1.4), light_steel)

	# 3. Mid-Deck Flanking Catwalks (y = 3.5m)
	# West Catwalk platform: top at y=3.5m (center at y=3.25, thickness 0.5m)
	add_box(root, "WestCatwalk", Vector3(-22.0, 3.25, 0), Vector3(14.0, 0.5, 36.0), catwalk_metal)
	add_detail(root, "WestCatwalkBorderL", Vector3(-28.8, 3.65, 0), Vector3(0.4, 0.4, 36.0), brushed_steel)
	add_detail(root, "WestCatwalkBorderR", Vector3(-15.2, 3.65, 0), Vector3(0.4, 0.4, 36.0), brushed_steel)
	add_detail(root, "WestCatwalkCyanStrip", Vector3(-22.0, 3.52, 0), Vector3(0.4, 0.04, 34.0), cyan_conduit)
	# Support pillars for West Catwalk
	for z in [-14.0, 0.0, 14.0]:
		add_box(root, "WestCatwalkPillar", Vector3(-22.0, 1.5, z), Vector3(1.2, 3.0, 1.2), light_steel)

	# East Catwalk platform: top at y=3.5m
	add_box(root, "EastCatwalk", Vector3(22.0, 3.25, 0), Vector3(14.0, 0.5, 36.0), catwalk_metal)
	add_detail(root, "EastCatwalkBorderL", Vector3(15.2, 3.65, 0), Vector3(0.4, 0.4, 36.0), brushed_steel)
	add_detail(root, "EastCatwalkBorderR", Vector3(28.8, 3.65, 0), Vector3(0.4, 0.4, 36.0), brushed_steel)
	add_detail(root, "EastCatwalkCyanStrip", Vector3(22.0, 3.52, 0), Vector3(0.4, 0.04, 34.0), cyan_conduit)
	for x in [-22.0, 22.0]:
		for z in [-12.0, -4.0, 4.0, 12.0]:
			for side in [-1.0, 1.0]:
				add_detail(root, "CatwalkPlate", Vector3(x + side * 3.3, 3.51, z), Vector3(5.4, 0.02, 6.8), light_steel)
		for side in [-1.0, 1.0]:
			add_detail(root, "CatwalkLip", Vector3(x + side * 6.8, 3.42, 0), Vector3(0.45, 0.3, 36), light_steel)
	# Support pillars for East Catwalk
	for z in [-14.0, 0.0, 14.0]:
		add_box(root, "EastCatwalkPillar", Vector3(22.0, 1.5, z), Vector3(1.2, 3.0, 1.2), light_steel)

	# Approach the catwalk ends from outside their footprint (3.5m over 11m).
	add_ramp(root, "WestServiceRamp", Vector3(-22, 0, -29), Vector3(-22, 3.5, -18), 5.0, brushed_steel, hazard_orange)
	add_ramp(root, "EastServiceRamp", Vector3(22, 0, 29), Vector3(22, 3.5, 18), 5.0, brushed_steel, hazard_orange)
	# The slabs are open underneath: a bot walking across the ground beside one slid under its
	# edge and was pinned against the underside. Support walls close both sides from the ground up.
	add_ramp_skirts(root, "WestServiceRamp", Vector3(-22, 0, -29), Vector3(-22, 3.5, -18), 5.0, brushed_steel)
	add_ramp_skirts(root, "EastServiceRamp", Vector3(22, 0, 29), Vector3(22, 3.5, 18), 5.0, brushed_steel)

	# 4. Elevated Transit Bridge (y = 7.0m) with High Vantage Perches (y = 9.0m)
	# Central Bridge Deck: top surface at y=7.0m (center y=6.65, thickness 0.7m)
	add_box(root, "ElevatedTransitBridge", Vector3(0, 6.65, 0), Vector3(14.0, 0.7, 56.0), brushed_steel)
	add_detail(root, "BridgeCenterCyanConduit", Vector3(0, 7.02, 0), Vector3(0.8, 0.05, 54.0), cyan_conduit)
	add_detail(root, "BridgeEdgeL", Vector3(-6.8, 7.35, 0), Vector3(0.4, 0.7, 56.0), dark_carbon)
	add_detail(root, "BridgeEdgeR", Vector3(6.8, 7.35, 0), Vector3(0.4, 0.7, 56.0), dark_carbon)
	for z in [-18.0, -6.0, 6.0, 18.0]:
		for side in [-1.0, 1.0]:
			add_detail(root, "BridgePlate", Vector3(side * 3.4, 7.01, z), Vector3(5.4, 0.02, 10), light_steel)
	for side in [-1.0, 1.0]:
		add_detail(root, "BridgeLip", Vector3(side * 6.8, 7.72, 0), Vector3(0.5, 0.12, 56), cyan_conduit)
		add_detail(root, "BridgeRail", Vector3(side * 6.9, 8.05, 0), Vector3(0.12, 0.12, 48), brushed_steel)
		for z in [-20.0, -10.0, 0.0, 10.0, 20.0]:
			add_detail(root, "BridgeRailPost", Vector3(side * 6.9, 7.72, z), Vector3(0.15, 0.7, 0.15), light_steel)
	
	# Massive chamfered structural bridge piers supporting the bridge
	for z in [-20.0, 0.0, 20.0]:
		for x in [-6.5, 6.5]:
			add_box(root, "BridgePillar", Vector3(x, 3.15, z), Vector3(1.8, 6.3, 1.8), light_steel)
			add_detail(root, "PillarCyanGlow", Vector3(x * 1.05, 3.15, z), Vector3(0.3, 5.8, 0.3), cyan_conduit)

	# High Vantage Perches (y = 9.0m) at both ends of the bridge
	# North Perch: Vector3(0, 8.6, -24), size 10x0.8x8 (top at y=9.0m)
	add_box(root, "NorthVantagePerch", Vector3(0, 8.6, -24.0), Vector3(10.0, 0.8, 8.0), light_steel)
	add_ramp(root, "NorthPerchRamp", Vector3(0, 7, -14), Vector3(0, 9, -20), 6.0, brushed_steel)
	add_detail(root, "NorthPerchCyan", Vector3(0, 9.02, -24.0), Vector3(8.0, 0.05, 0.5), cyan_conduit)

	# South Perch: Vector3(0, 8.6, 24.0), size 10x0.8x8 (top at y=9.0m)
	add_box(root, "SouthVantagePerch", Vector3(0, 8.6, 24.0), Vector3(10.0, 0.8, 8.0), light_steel)
	add_ramp(root, "SouthPerchRamp", Vector3(0, 7, 14), Vector3(0, 9, 20), 6.0, brushed_steel)
	add_detail(root, "SouthPerchCyan", Vector3(0, 9.02, 24.0), Vector3(8.0, 0.05, 0.5), cyan_conduit)
	for z in [-24.0, 24.0]:
		for side in [-1.0, 1.0]:
			add_detail(root, "PerchLip", Vector3(side * 4.8, 9.08, z), Vector3(0.4, 0.16, 8), brushed_steel)

	# 5. Overhead trusses, hookable. They were drawn with add_detail() and so had no collider at all:
	# from underneath they looked like the strongest steel in the map and the hook went straight
	# through them. Each beam is now a grapple-only body on its own layer, so the thing you see is
	# the thing you hook, and nothing new blocks a jump, a shot or a player.
	for z in [-22.0, -11.0, 0.0, 11.0, 22.0]:
		add_grapple_box(root, "OverheadTruss", Vector3(0, 12.5, z), Vector3(64.0, 0.8, 0.8), dark_carbon)

	# 6. Tactical Ground Cover
	for pos in [
		Vector3(-12.0, 1.25, -28.0), Vector3(12.0, 1.25, -28.0),
		Vector3(-12.0, 1.25, 28.0), Vector3(12.0, 1.25, 28.0),
		Vector3(-28.0, 1.25, -12.0), Vector3(-28.0, 1.25, 12.0),
		Vector3(28.0, 1.25, -12.0), Vector3(28.0, 1.25, 12.0),
		Vector3(-38.0, 1.25, -14.0), Vector3(-38.0, 1.25, 14.0),
		Vector3(38.0, 1.25, -14.0), Vector3(38.0, 1.25, 14.0)
	]:
		add_box(root, "TacticalCover", pos, Vector3(3.2, 2.5, 3.2), brushed_steel)
		add_detail(root, "CoverTrim", pos + Vector3(0, 1.28, 0), Vector3(3.3, 0.06, 3.3), cyan_conduit)
		for side in [-1.0, 1.0]:
			add_detail(root, "CoverFrame", pos + Vector3(side * 1.5, 0, -1.63), Vector3(0.22, 2.5, 0.12), light_steel)

	# 7. Jump Pads: 2 gravity jump pads at Vector3(-32, 0.1, 0) and Vector3(32, 0.1, 0)
	var pad_data := [
		{"pos": Vector3(-32.0, 0.1, 0.0), "dir": Vector3(1, 0, 0)},
		{"pos": Vector3(32.0, 0.1, 0.0), "dir": Vector3(-1, 0, 0)}
	]
	for pad in pad_data:
		_build_jump_pad_mesh(root, pad.pos, cyan_conduit, brushed_steel, CYAN)

	# 8. Localized Point Beacons
	for pos in [Vector3(-22, 6.0, 0), Vector3(22, 6.0, 0), Vector3(0, 9.5, -24), Vector3(0, 9.5, 24)]:
		var beacon := OmniLight3D.new()
		beacon.position = pos
		beacon.light_color = Color(0.38, 0.76, 1.0) if pos.z == 0 else Color(1.0, 0.55, 0.22)
		beacon.light_energy = 2.8
		beacon.omni_range = 14.0
		root.add_child(beacon)
	for pos in [Vector3(-22, 11, -12), Vector3(22, 11, 12), Vector3(0, 14, 0)]:
		add_arena_fill(root, pos, CYAN, 24.0)
	for pos in [Vector3(-18, 12, -11), Vector3(18, 12, 11)]:
		add_fixture(root, pos, "cyan")

	# High ground: floating decks to hook up to.
	_add_float(root, Vector3(-34, 15, -30), Vector2(9, 9), true)
	_add_float(root, Vector3(34, 15, 30), Vector2(9, 9), true)
	_add_float(root, Vector3(-34, 15, 30), Vector2(9, 9), true)
	_add_float(root, Vector3(34, 15, -30), Vector2(9, 9), true)
	_add_float(root, Vector3(-18, 21, 0), Vector2(8, 8), true)
	_add_float(root, Vector3(18, 21, 0), Vector2(8, 8), true)
	_add_float(root, Vector3(0, 28, 0), Vector2(7, 7), true)
	_add_fence(root, Vector2(52.4, 52.4), [20.0, 30.0])
	_dress_bridgeworks(root)
	var works: Array = load("res://bridgeworks_works.gd").build(root)

	# Return metadata
	return {
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(-32.0, 0.1, 0.0), "target_deck": Vector3(-5.0, 7.0, 0.0), "impulse": 16.0},
			{"pos": Vector3(32.0, 0.1, 0.0), "target_deck": Vector3(5.0, 7.0, 0.0), "impulse": 16.0}
		],
		"ramps": [
			{"entry": Vector3(-22, 0, -29), "landing": Vector3(-22, 3.5, -18)},
			{"entry": Vector3(22, 0, 29), "landing": Vector3(22, 3.5, 18)},
			{"entry": Vector3(0, 7, -14), "landing": Vector3(0, 9, -20)},
			{"entry": Vector3(0, 7, 14), "landing": Vector3(0, 9, 20)}
		] + works,
		# Placed on purpose, so none of these is swapped for another gun. Long guns up on the steel, close
		# ones in the anchorages, the pulse rifle in the open middle of the bridge.
		"pickups": [
			{"pos": Vector3(0, 7.8, 0), "kind": "laser", "fixed": true},
			{"pos": Vector3(0, 28.7, 0), "kind": "sniper", "fixed": true},
			{"pos": Vector3(-18, 21.7, 0), "kind": "rail", "fixed": true},
			{"pos": Vector3(7, 7.1, 47), "kind": "launcher", "fixed": true},
			{"pos": Vector3(-7, 7.1, -47), "kind": "grenade", "fixed": true},
			{"pos": Vector3(5, 0.7, -47), "kind": "shotgun", "fixed": true},
			{"pos": Vector3(-5, 0.7, 47), "kind": "nailer", "fixed": true},
			{"pos": Vector3(-45, 0.7, 24), "kind": "pump", "fixed": true},
			{"pos": Vector3(46.4, 0.7, -28), "kind": "sticky", "fixed": true},
			{"pos": Vector3(-5, 0.7, -47), "kind": "health"},
			{"pos": Vector3(5, 0.7, 47), "kind": "health"},
			{"pos": Vector3(-22, 4.2, -12), "kind": "health"},
			{"pos": Vector3(22, 4.2, 12), "kind": "health"},
			{"pos": Vector3(-22, 4.2, 8), "kind": "flak"},
			{"pos": Vector3(22, 4.2, -8), "kind": "flak"}
		],
		"portal_spot": Vector3(-34, 15.7, -30),
		"weapon_spots": [Vector3(18, 21.7, 0), Vector3(34, 15.7, 30), Vector3(0, 9.7, -24), Vector3(-44, 0.7, -38), Vector3(44, 0.7, 38), Vector3(-34, 15.7, 30), Vector3(34, 15.7, -30), Vector3(-34, 0.7, 6), Vector3(34, 0.7, -6), Vector3(0, 0.7, -20), Vector3(0, 0.7, 20)],
		"player_spawn": Vector3(-38, 1, 0),
		"bot_spawn": Vector3(38, 1, 0),
		"spawn_points": [Vector3(-38, 1, 0), Vector3(38, 1, 0), Vector3(0, 1, -38), Vector3(0, 1, 38),
			Vector3(-30, 1, -30), Vector3(30, 1, 30), Vector3(-30, 1, 30), Vector3(30, 1, -30)],
		# The floor, the two flank catwalks, the anchorages and the bridge. The high platforms are not
		# in here: there is no ramp to them, so they are a grapple's business, not a walk.
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": {
			"fc": Vector3(0, 0, 0), "fn": Vector3(0, 0, -32), "fs": Vector3(0, 0, 32),
			"fw": Vector3(-32, 0, 0), "fe": Vector3(32, 0, 0),
			"fwn": Vector3(-32, 0, -32), "fws": Vector3(-32, 0, 32),
			"fen": Vector3(32, 0, -32), "fes": Vector3(32, 0, 32),
			"wc0": Vector3(-22, 0, -29), "wc1": Vector3(-22, 3.5, -18), "wc2": Vector3(-22, 3.5, 0),
			"wc3": Vector3(-22, 3.5, 18), "wc4": Vector3(-22, 0, 29),
			"ec0": Vector3(22, 0, 29), "ec1": Vector3(22, 3.5, 18), "ec2": Vector3(22, 3.5, 0),
			"ec3": Vector3(22, 3.5, -18), "ec4": Vector3(22, 0, -29),
			# Up an anchorage and along the approach to the bridge, at either end.
			"an0": Vector3(-30.5, 0, -47), "an1": Vector3(-12, 6.3, -47), "an2": Vector3(0, 6.3, -45), "an3": Vector3(0, 9, -26),
			"as0": Vector3(30.5, 0, 47), "as1": Vector3(12, 6.3, 47), "as2": Vector3(0, 6.3, 45), "as3": Vector3(0, 9, 26),
			"bn": Vector3(0, 7, -13), "bs": Vector3(0, 7, 13), "rn": Vector3(0, 0, -47), "rs": Vector3(0, 0, 47), "gn": Vector3(0, 0, -39), "gs": Vector3(0, 0, 39)
		},
		"nav_edges": [["fc", "fn"], ["fc", "fs"], ["fc", "fw"], ["fc", "fe"],
			["fw", "fwn"], ["fw", "fws"], ["fe", "fen"], ["fe", "fes"],
			["fwn", "fn"], ["fws", "fs"], ["fen", "fn"], ["fes", "fs"],
			["fw", "wc0"], ["wc0", "wc1"], ["wc1", "wc2"], ["wc2", "wc3"], ["wc3", "wc4"], ["wc4", "fw"],
			["fe", "ec0"], ["ec0", "ec1"], ["ec1", "ec2"], ["ec2", "ec3"], ["ec3", "ec4"], ["ec4", "fe"],
			["fwn", "an0"], ["an0", "an1"], ["an1", "an2"], ["an2", "an3"], ["an3", "bn"], ["bn", "bs"],
			["fes", "as0"], ["as0", "as1"], ["as1", "as2"], ["as2", "as3"], ["as3", "bs"],
			["fn", "gn"], ["gn", "rn"], ["fs", "gs"], ["gs", "rs"]],
		"bridge_deck_center": Vector3(0, 7.0, 0)
	}

# Builds the 104x104m Reactor Foundry
static func build_foundry(root: Node3D) -> Dictionary:
	var dark_carbon := palette_material("carbon")
	var industrial_slate := palette_material("deck")
	var heavy_steel := palette_material("light_steel")
	var amber_core := palette_material("amber")
	var hazard_stripe := palette_material("hazard")
	var cyan_accent := palette_material("cyan")

	# 1. Main Ground Floor (104x104m at y=0). The floor itself, the slag troughs cut
	# into it and what runs in them are made by lava.gd's dress(), called after this.
	for x in [-42.0, -21.0, 0.0, 21.0, 42.0]:
		for z in [-42.0, -21.0, 0.0, 21.0, 42.0]:
			add_detail(root, "FoundryFloorPlate", Vector3(x, 0.008, z), Vector3(16, 0.016, 16), industrial_slate)

	# 2. 14m High Enclosure Walls (104x104m footprint)
	for x_side in [-52.0, 52.0]:
		add_box(root, "FoundryWallX", Vector3(x_side, 7.0, 0), Vector3(2.0, 14.0, 104.0), dark_carbon)
		for z in [-38.0, -24.0, -10.0, 10.0, 24.0, 38.0]:
			add_detail(root, "WallPillarX", Vector3(x_side * 0.98, 7.0, z), Vector3(1.4, 14.0, 2.4), industrial_slate)
			add_detail(root, "WallAmberStripX", Vector3(x_side * 0.965, 7.0, z), Vector3(0.25, 13.0, 0.35), amber_core)
	for z_side in [-52.0, 52.0]:
		add_box(root, "FoundryWallZ", Vector3(0, 7.0, z_side), Vector3(104.0, 14.0, 2.0), dark_carbon)
		for x in [-38.0, -24.0, -10.0, 10.0, 24.0, 38.0]:
			add_detail(root, "WallPillarZ", Vector3(x, 7.0, z_side * 0.98), Vector3(2.4, 14.0, 1.4), industrial_slate)
			add_detail(root, "WallAmberStripZ", Vector3(x, 7.0, z_side * 0.965), Vector3(0.35, 13.0, 0.25), amber_core)
	for side in [-1.0, 1.0]:
		add_detail(root, "FoundrySkirtX", Vector3(side * 50.85, 0.8, 0), Vector3(0.3, 1.4, 100), industrial_slate)
		add_detail(root, "FoundrySkirtZ", Vector3(0, 0.8, side * 50.85), Vector3(100, 1.4, 0.3), industrial_slate)
		for other in [-1.0, 1.0]:
			add_detail(root, "FoundryCornerBracket", Vector3(side * 50, 3, other * 50), Vector3(1.5, 6, 1.5), heavy_steel)

	# 3. Elevated Perimeter Cooling Ring (y = 4.0m)
	# Circular/Octagonal Catwalk loop at y=4.0m (center y=3.75, thickness 0.5m)
	# North Catwalk Section
	add_box(root, "CoolingRingNorth", Vector3(0, 3.75, -18.0), Vector3(32.0, 0.5, 8.0), industrial_slate)
	add_detail(root, "RingNorthHazard", Vector3(0, 4.02, -14.2), Vector3(32.0, 0.05, 0.4), hazard_stripe)
	# South Catwalk Section
	add_box(root, "CoolingRingSouth", Vector3(0, 3.75, 18.0), Vector3(32.0, 0.5, 8.0), industrial_slate)
	add_detail(root, "RingSouthHazard", Vector3(0, 4.02, 14.2), Vector3(32.0, 0.05, 0.4), hazard_stripe)
	# Flanking Catwalk Sections
	add_box(root, "CoolingRingWest", Vector3(-18.0, 3.75, 0), Vector3(8.0, 0.5, 36.0), industrial_slate)
	add_detail(root, "RingWestHazard", Vector3(-14.2, 4.02, 0), Vector3(0.4, 0.05, 36.0), hazard_stripe)
	add_box(root, "CoolingRingEast", Vector3(18.0, 3.75, 0), Vector3(8.0, 0.5, 36.0), industrial_slate)
	add_detail(root, "RingEastHazard", Vector3(14.2, 4.02, 0), Vector3(0.4, 0.05, 36.0), hazard_stripe)
	for side in [-1.0, 1.0]:
		for offset in [-10.0, 0.0, 10.0]:
			add_detail(root, "RingPlate", Vector3(offset, 4.01, side * 18), Vector3(8, 0.02, 6), heavy_steel)
			add_detail(root, "RingPlate", Vector3(side * 18, 4.01, offset), Vector3(6, 0.02, 8), heavy_steel)
		add_detail(root, "RingLipX", Vector3(side * 21.8, 3.92, 0), Vector3(0.4, 0.25, 36), heavy_steel)
		add_detail(root, "RingLipZ", Vector3(0, 3.92, side * 21.8), Vector3(32, 0.25, 0.4), heavy_steel)
		add_detail(root, "CoolingRail", Vector3(side * 21.8, 4.8, 0), Vector3(0.12, 0.12, 28), heavy_steel)
		for z in [-12.0, 0.0, 12.0]:
			add_detail(root, "CoolingRailPost", Vector3(side * 21.8, 4.4, z), Vector3(0.15, 0.8, 0.15), heavy_steel)
	
	# Heavy support columns under the cooling ring
	for pos in [
		Vector3(-18, 1.8, -18), Vector3(18, 1.8, -18),
		Vector3(-18, 1.8, 18), Vector3(18, 1.8, 18)
	]:
		add_box(root, "RingSupportPillar", pos, Vector3(2.2, 3.6, 2.2), heavy_steel)
		add_detail(root, "RingPillarAccent", pos, Vector3(2.4, 0.4, 2.4), hazard_stripe)

	# Approach the ends of the west and east ring sections (4m over 16m).
	add_ramp(root, "WestStairRamp", Vector3(-18, 0, -34), Vector3(-18, 4, -18), 4.5, heavy_steel, hazard_stripe)
	add_ramp(root, "EastStairRamp", Vector3(18, 0, 34), Vector3(18, 4, 18), 4.5, heavy_steel, hazard_stripe)

	# 4. Central Containment Reactor Platform (y = 8.0m) with Core Dais
	# Elevated Core Platform: top at y=8.0m (center at y=7.6, thickness 0.8m)
	add_box(root, "CentralReactorPlatform", Vector3(0, 7.6, 0), Vector3(16.0, 0.8, 16.0), heavy_steel)
	add_detail(root, "PlatformHazardBorder", Vector3(0, 8.02, 0), Vector3(15.6, 0.05, 15.6), hazard_stripe)
	
	# Massive support pylons for the Reactor Platform
	for x in [-6.5, 6.5]:
		for z in [-6.5, 6.5]:
			add_box(root, "ReactorPlinthPillar", Vector3(x, 3.6, z), Vector3(2.4, 7.2, 2.4), industrial_slate)
			add_detail(root, "PillarAmberBand", Vector3(x, 4.0, z), Vector3(2.6, 0.5, 2.6), amber_core)

	# Reactor Core Dais & Containment Structure:
	# Core dais at y=8.3m
	add_box(root, "ReactorCoreDais", Vector3(0, 8.2, 0), Vector3(6.0, 0.4, 6.0), dark_carbon)
	# Towering Containment Core (glowing amber)
	add_detail_cylinder(root, "GlowingCoreCylinder", Vector3(0, 9.8, 0), 1.6, 1.6, 2.8, neon_material(Color(1.0, 0.32, 0.045), 2.8))
	# Magnetic Containment Rings
	add_detail_cylinder(root, "MagneticRing1", Vector3(0, 9.1, 0), 2.2, 2.4, 0.35, heavy_steel)
	add_detail_cylinder(root, "MagneticRing2", Vector3(0, 10.5, 0), 2.2, 2.4, 0.35, heavy_steel)
	# Core Vertical Pylons
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var px := cos(angle) * 2.8
		var pz := sin(angle) * 2.8
		add_detail(root, "CorePylon", Vector3(px, 10.2, pz), Vector3(0.5, 4.0, 0.5), industrial_slate)

	# Core OmniLight3D (energy >= 2.5 with 10m radius)
	var core_light := OmniLight3D.new()
	core_light.name = "ReactorCoreLight"
	core_light.position = Vector3(0, 10.2, 0)
	core_light.light_color = AMBER
	core_light.light_energy = 3.2
	core_light.omni_range = 18.0
	core_light.shadow_enabled = false
	root.add_child(core_light)

	# 5. Jump Pads: 2 thermal updraft jump pads at Vector3(0, 0.1, -26) and Vector3(0, 0.1, 26)
	var pad_data := [
		{"pos": Vector3(0.0, 0.1, -26.0), "dir": Vector3(0, 0, 1)},
		{"pos": Vector3(0.0, 0.1, 26.0), "dir": Vector3(0, 0, -1)}
	]
	for pad in pad_data:
		_build_jump_pad_mesh(root, pad.pos, cyan_accent, heavy_steel, CYAN)

	# 6. Industrial Machinery & Slag Hoppers for Ground Cover
	for pos in [
		Vector3(-28.0, 1.25, -28.0), Vector3(28.0, 1.25, -28.0),
		Vector3(-28.0, 1.25, 28.0), Vector3(28.0, 1.25, 28.0),
		Vector3(-38.0, 1.25, 7.5), Vector3(38.0, 1.25, -7.5),
		Vector3(0.0, 1.25, -42.0), Vector3(0.0, 1.25, 42.0),
		Vector3(-14.0, 1.25, 0.0), Vector3(14.0, 1.25, 0.0)
	]:
		add_box(root, "MachineryCover", pos, Vector3(3.6, 2.5, 3.6), industrial_slate)
		add_detail(root, "MachineryTrim", pos + Vector3(0, 1.28, 0), Vector3(3.8, 0.06, 3.8), hazard_stripe)
		for side in [-1.0, 1.0]:
			add_detail(root, "MachineryFrame", pos + Vector3(side * 1.65, 0, -1.83), Vector3(0.25, 2.5, 0.12), heavy_steel)

	# Overhead high-voltage trusses
	for z in [-28.0, 0.0, 28.0]:
		add_detail(root, "FoundryOverheadTruss", Vector3(0, 12.8, z), Vector3(64.0, 0.8, 0.8), dark_carbon)
		add_detail(root, "FoundryTrussAmber", Vector3(0, 12.35, z), Vector3(50.0, 0.15, 0.25), amber_core)

	for pos in [Vector3(-18, 11, -14), Vector3(18, 11, 14), Vector3(0, 14, 0)]:
		add_arena_fill(root, pos, AMBER, 24.0)
	for pos in [Vector3(-18, 12, -28), Vector3(18, 12, 28)]:
		add_fixture(root, pos, "amber")

	# High ground: floating decks to hook up to.
	_add_float(root, Vector3(-30, 15, -30), Vector2(9, 9), true)
	_add_float(root, Vector3(30, 15, 30), Vector2(9, 9), true)
	_add_float(root, Vector3(-30, 15, 30), Vector2(9, 9), true)
	_add_float(root, Vector3(30, 15, -30), Vector2(9, 9), true)
	_add_float(root, Vector3(-17, 21, 0), Vector2(8, 8), true)
	_add_float(root, Vector3(17, 21, 0), Vector2(8, 8), true)
	_add_float(root, Vector3(0, 28, 0), Vector2(7, 7), true)
	_add_fence(root, Vector2(50.4, 50.4), [20.0, 30.0])
	_dress_foundry(root)
	load("res://foundry_works.gd").build(root)

	# Return metadata
	return {
		"dodge_speed": 9.5, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [
			{"pos": Vector3(0.0, 0.1, -26.0), "target_deck": Vector3(0.0, 8.0, -8.0), "impulse": 16.0},
			{"pos": Vector3(0.0, 0.1, 26.0), "target_deck": Vector3(0.0, 8.0, 8.0), "impulse": 16.0}
		],
		"ramps": [
			{"entry": Vector3(-18, 0, -34), "landing": Vector3(-18, 4, -18)},
			{"entry": Vector3(18, 0, 34), "landing": Vector3(18, 4, 18)}
		],
		# Placed on purpose, so none of these is swapped. Heat on the casting side (east), beams and coils
		# on the coolant side (west), the big gun under the vessel.
		"pickups": [
			{"pos": Vector3(0, 9.2, 6.2), "kind": "plasma", "fixed": true},
			{"pos": Vector3(0, 28.7, 0), "kind": "sniper", "fixed": true},
			{"pos": Vector3(17, 21.7, 0), "kind": "launcher", "fixed": true},
			{"pos": Vector3(47, 0.7, 0), "kind": "flame", "fixed": true},
			{"pos": Vector3(44, 0.7, 28), "kind": "grenade", "fixed": true},
			{"pos": Vector3(-46.5, 0.9, 1.5), "kind": "laser", "fixed": true},
			{"pos": Vector3(-44, 0.7, -28), "kind": "arc", "fixed": true},
			{"pos": Vector3(0, 0.7, 7), "kind": "shotgun", "fixed": true},
			{"pos": Vector3(18, 4.7, -12), "kind": "nailer", "fixed": true},
			{"pos": Vector3(6, 0.7, -39), "kind": "saw", "fixed": true},
			{"pos": Vector3(-6, 0.7, 39), "kind": "sticky", "fixed": true},
			{"pos": Vector3(-24, 0.7, 0), "kind": "health"},
			{"pos": Vector3(24, 0.7, 0), "kind": "health"},
			{"pos": Vector3(0, 4.7, 18), "kind": "health"},
			{"pos": Vector3(-44, 0.7, 28), "kind": "health"},
			{"pos": Vector3(44, 0.7, -28), "kind": "health"},
			{"pos": Vector3(-18, 4.7, -8), "kind": "flak"},
			{"pos": Vector3(18, 4.7, 8), "kind": "flak"}
		],
		"portal_spot": Vector3(-30, 15.7, 30),
		"weapon_spots": [Vector3(-17, 21.7, 0), Vector3(30, 15.7, -30), Vector3(-30, 15.7, -30), Vector3(30, 15.7, 30), Vector3(-44, 0.7, -44), Vector3(44, 0.7, 44), Vector3(-44, 0.7, 44), Vector3(44, 0.7, -44), Vector3(0, 0.7, -24), Vector3(0, 0.7, 24), Vector3(0, 4.7, -18)],
		"player_spawn": Vector3(0, 1, -36),
		"bot_spawn": Vector3(0, 1, 36),
		"spawn_points": [Vector3(0, 1, -36), Vector3(0, 1, 36), Vector3(-36, 1, 0), Vector3(36, 1, 0),
			Vector3(-26, 1, -26), Vector3(26, 1, 26), Vector3(-26, 1, 26), Vector3(26, 1, -26)],
		"nav_reach": 1.2, "nav_replan": 0.5,
		"nav_nodes": {
			"cn": Vector3(0, 0, -32), "cs": Vector3(0, 0, 32), "cw": Vector3(-32, 0, 0), "ce": Vector3(32, 0, 0),
			"nw": Vector3(-32, 0, -32), "ne": Vector3(32, 0, -32), "sw": Vector3(-32, 0, 32), "se": Vector3(32, 0, 32),
			"in_n": Vector3(0, 0, -16), "in_s": Vector3(0, 0, 16), "in_w": Vector3(-16, 0, 0), "in_e": Vector3(16, 0, 0)
		},
		"nav_edges": [["cn", "in_n"], ["in_n", "in_w"], ["in_n", "in_e"],
			["cs", "in_s"], ["in_s", "in_w"], ["in_s", "in_e"],
			["cw", "in_w"], ["ce", "in_e"],
			["cn", "nw"], ["cn", "ne"], ["cs", "sw"], ["cs", "se"],
			["cw", "nw"], ["cw", "sw"], ["ce", "ne"], ["ce", "se"]],
		"reactor_deck_center": Vector3(0, 8.0, 0)
	}

# Helper to construct a stylized sci-fi jump pad
static func _build_jump_pad_mesh(parent: Node3D, pos: Vector3, glow_mat: StandardMaterial3D, base_mat: StandardMaterial3D, light_color: Color) -> void:
	var pad_node := Node3D.new()
	pad_node.name = "JumpPadBase"
	pad_node.position = pos
	parent.add_child(pad_node)
	
	# Base cylinder rim
	add_detail_cylinder(pad_node, "Rim", Vector3(0, 0.05, 0), 1.9, 2.1, 0.12, base_mat)
	var rim_ring := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 1.65
	rim_mesh.outer_radius = 1.88
	rim_ring.mesh = rim_mesh
	rim_ring.position.y = 0.12
	rim_ring.material_override = glow_mat
	pad_node.add_child(rim_ring)
	# Center glowing launch dais
	add_detail_cylinder(pad_node, "LaunchDais", Vector3(0, 0.08, 0), 1.4, 1.5, 0.08, glow_mat)
	
	# Directional launch arrows / chevrons
	for rot_deg in [0.0, 90.0, 180.0, 270.0]:
		var chevron := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.7, 0.75, 0.08)
		chevron.mesh = prism
		chevron.material_override = base_mat
		chevron.position = Vector3(0, 0.14, 0)
		chevron.rotation_degrees = Vector3(90, rot_deg, 0)
		pad_node.add_child(chevron)

	# Localized uplight
	var light := OmniLight3D.new()
	light.name = "PadGlow"
	light.position = Vector3(0, 0.7, 0)
	light.light_color = light_color
	light.light_energy = 2.0
	light.omni_range = 5.0
	pad_node.add_child(light)

# --- Dressing: looks only, no bodies. Everything of one material in one patch of ground
# is a single mesh, so a few hundred small parts cost a few dozen draws. ---

static var dress_materials: Dictionary = {}

static func _note_deck(root: Node3D, top: Vector3, size: Vector2) -> void:
	var decks: Array = root.get_meta("decks", [])
	decks.append([top, size])
	root.set_meta("decks", decks)

static func dress_material(kind: String) -> StandardMaterial3D:
	if dress_materials.has(kind):
		return dress_materials[kind]
	var mat: StandardMaterial3D
	match kind:
		"dark": mat = palette_material("carbon")
		"metal": mat = palette_material("light_steel")
		"hazard": mat = palette_material("hazard")
		"rust": mat = _textured(create_material(Color(0.36, 0.17, 0.09), 0.5, 0.6), "bronze")
		"olive": mat = _textured(create_material(Color(0.2, 0.25, 0.13), 0.4, 0.65), "panel")
		"cable": mat = create_material(Color(0.035, 0.032, 0.03), 0.0, 0.85)
		"amber": mat = create_material(Color(0.3, 0.12, 0.03), 0.0, 0.6, Color(1.0, 0.48, 0.1), 1.7)
		"acid": mat = create_material(Color(0.12, 0.22, 0.02), 0.0, 0.6, ACID, 1.3)
		"violet": mat = create_material(Color(0.16, 0.03, 0.22), 0.0, 0.6, VIOLET, 2.2)
		"blink": mat = create_material(Color(0.25, 0.02, 0.01), 0.0, 0.6, FLAK, 2.6)
		"flicker": mat = create_material(Color(0.2, 0.18, 0.12), 0.0, 0.6, Color(0.9, 0.86, 0.6), 1.6)
		"magenta": mat = create_material(Color(0.28, 0.01, 0.15), 0.0, 0.6, Color(1.0, 0.1, 0.6), 2.6)
		"cyan": mat = create_material(Color(0.01, 0.2, 0.24), 0.0, 0.6, Color(0.05, 0.9, 1.0), 2.2)
		"puddle": mat = create_material(Color(0.012, 0.012, 0.022), 0.85, 0.06)
		"tower", "window", "window_cold":
			mat = StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = {"tower": Color(0.05, 0.04, 0.052), "window": Color(0.55, 0.24, 0.07), "window_cold": Color(0.34, 0.12, 0.45)}[kind]
			mat.disable_fog = kind != "tower"
		"grime":
			mat = StandardMaterial3D.new()
			mat.albedo_texture = TextureFactory.grime()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 1.0
	dress_materials[kind] = mat
	return mat

# The few things that move: fans turn, one lamp blinks, one tube stutters.
class Life extends Node3D:
	var fans: Array = []
	var clock := 0.0

	func _process(delta: float) -> void:
		clock += delta
		for fan in fans:
			fan.rotate_object_local(Vector3.BACK, delta * 2.6)
		var blink = get_meta("blink")
		blink.emission_energy_multiplier = 2.8 if fmod(clock, 1.6) < 0.5 else 0.25
		var tube = get_meta("flicker")
		tube.emission_energy_multiplier = 0.3 if sin(clock * 31.0) * sin(clock * 7.3) > 0.55 else 1.5

class Kit extends RefCounted:
	const PATCH := 64.0
	var builder
	var root: Node3D
	var tools: Dictionary = {}
	var shapes: Dictionary = {}
	var life: Node3D
	var rng := RandomNumberGenerator.new()

	func _tool(at: Vector3, kind: String) -> SurfaceTool:
		# The far city is unlit, so one mesh of each does for all of it.
		var far := kind == "tower" or kind.begins_with("window")
		var key := [0, 0, kind] if far else [floori(at.x / PATCH), floori(at.z / PATCH), kind]
		if not tools.has(key):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = tool
		return tools[key]

	func box(at: Vector3, size: Vector3, kind: String, rot := Vector3.ZERO) -> void:
		if not shapes.has(size):
			var mesh := BoxMesh.new()
			mesh.size = size
			shapes[size] = mesh
		_tool(at, kind).append_from(shapes[size], 0, Transform3D(Basis.from_euler(rot), at))

	# A round bar from one point to another.
	func tube(from: Vector3, to: Vector3, radius: float, kind: String) -> void:
		var along := to - from
		var length := along.length()
		if length < 0.01:
			return
		var key := Vector2(radius, snappedf(length, 0.01))
		if not shapes.has(key):
			var mesh := CylinderMesh.new()
			mesh.top_radius = radius
			mesh.bottom_radius = radius
			mesh.height = length
			mesh.radial_segments = 7
			mesh.rings = 0
			shapes[key] = mesh
		var up := along / length
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
		_tool((from + to) * 0.5, kind).append_from(shapes[key], 0, Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5))

	func cable(from: Vector3, to: Vector3, sag: float, radius := 0.05) -> void:
		var last := from
		for i in range(1, 8):
			var t := i / 7.0
			var next := from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
			tube(last, next, radius, "cable")
			last = next

	# A dirty patch lying on a face whose outward direction is `out`.
	func grime(at: Vector3, size: Vector2, out: Vector3) -> void:
		var up := Vector3.BACK if absf(out.y) > 0.9 else Vector3.UP
		var side := up.cross(out).normalized()
		var tall := out.cross(side)
		if absf(out.y) > 0.9:
			var turn := rng.randf() * TAU
			side = side.rotated(out, turn)
			tall = tall.rotated(out, turn)
		var tool := _tool(at, "grime")
		var corners := [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
		for i in [0, 1, 2, 0, 2, 3]:
			var c: Vector2 = corners[i]
			tool.set_normal(out)
			tool.set_uv(Vector2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5))
			tool.add_vertex(at + side * c.x * size.x * 0.5 + tall * c.y * size.y * 0.5)

	func sign(at: Vector3, out: Vector3, text: String, color: Color, tall := 0.8) -> void:
		var yaw := atan2(out.x, out.z)
		var wide := tall * 0.62 * text.length() + 0.6
		var turn := Basis(Vector3.UP, yaw)
		var flat := Vector3(0, yaw, 0)
		box(at, Vector3(wide, tall * 1.5, 0.1), "cable", flat)
		for end in [-1.0, 1.0]:
			box(at + turn * Vector3(end * wide * 0.5, 0, 0.05), Vector3(0.09, tall * 1.6, 0.14), "hazard", flat)
			box(at + turn * Vector3(0, end * tall * 0.75, 0.05), Vector3(wide, 0.07, 0.14), "metal", flat)
		var label := Label3D.new()
		label.text = text
		label.modulate = color
		label.font_size = 64
		label.pixel_size = tall / 66.0
		label.outline_size = 0
		label.double_sided = false
		label.position = at + out * 0.07
		label.rotation.y = yaw
		label.visibility_range_end = 70.0
		root.add_child(label)

	func fan(at: Vector3, out: Vector3, radius: float) -> void:
		var yaw := atan2(out.x, out.z)
		var turn := Basis(Vector3.UP, yaw)
		var flat := Vector3(0, yaw, 0)
		for side in [-1.0, 1.0]:
			box(at + turn * Vector3(side * radius * 1.15, 0, 0.12), Vector3(0.14, radius * 2.44, 0.3), "metal", flat)
			box(at + turn * Vector3(0, side * radius * 1.15, 0.12), Vector3(radius * 2.3, 0.14, 0.3), "metal", flat)
		box(at, Vector3(radius * 2.2, radius * 2.2, 0.06), "cable", flat)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var blade := BoxMesh.new()
		blade.size = Vector3(radius * 0.38, radius * 0.9, 0.05)
		for i in 5:
			var spin := Basis(Vector3.BACK, TAU * i / 5.0)
			tool.append_from(blade, 0, Transform3D(spin * Basis(Vector3.UP, 0.35), spin * Vector3(0, radius * 0.55, 0)))
		var rotor := MeshInstance3D.new()
		rotor.mesh = tool.commit()
		rotor.material_override = builder.dress_material("metal")
		rotor.position = at + out * 0.14
		rotor.rotation.y = yaw
		rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rotor.visibility_range_end = 80.0
		life.add_child(rotor)
		life.fans.append(rotor)

	func commit() -> void:
		builder.join_details(root)
		for key in tools:
			var node := MeshInstance3D.new()
			node.name = "Dressing"
			node.mesh = tools[key].commit()
			node.material_override = builder.dress_material(key[2])
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(node)

# The levels' own loose trim was one draw a piece, hundreds of them. Join the pieces that
# look alike, patch by patch, which pays for the dressing several times over.
static func join_details(root: Node3D) -> void:
	var groups: Dictionary = {}
	var pieces: Array = root.get_children()
	for child in root.get_children():
		if child.name.begins_with("JumpPadBase") or child.name.begins_with("@Node3D"):
			pieces.append_array(child.get_children())
	var lava := quake_material("lava")
	for piece in pieces:
		if not piece is MeshInstance3D or piece.get_child_count() > 0 or not piece.visible:
			continue
		var mat = piece.material_override
		if not mat is StandardMaterial3D or mat == lava or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var at: Transform3D = piece.transform
		if piece.get_parent() != root:
			at = piece.get_parent().transform * at
		var key := [floori(at.origin.x / Kit.PATCH), floori(at.origin.z / Kit.PATCH), mat.albedo_color, mat.albedo_texture, mat.emission_enabled, mat.emission, mat.emission_energy_multiplier, mat.metallic, mat.roughness]
		if not groups.has(key):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = [tool, mat]
		groups[key][0].append_from(piece.mesh, 0, at)
		piece.get_parent().remove_child(piece)
		piece.free()
	for key in groups:
		var node := MeshInstance3D.new()
		node.name = "JoinedTrim"
		node.mesh = groups[key][0].commit()
		node.material_override = groups[key][1]
		root.add_child(node)

# The same for a floor laid in many small tiles: their bodies stay, their looks are joined.
static func join_tiles(root: Node3D, mat: Material, patch: float) -> void:
	var tools: Dictionary = {}
	for body in root.get_children():
		if not body is StaticBody3D or body.get_child_count() < 2:
			continue
		var skin = body.get_child(0)
		if not skin is MeshInstance3D or skin.material_override != mat:
			continue
		var key := Vector2i(floori(body.position.x / patch), floori(body.position.z / patch))
		if not tools.has(key):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = tool
		tools[key].append_from(skin.mesh, 0, body.transform * skin.transform)
		body.remove_child(skin)
		skin.free()
	for key in tools:
		var node := MeshInstance3D.new()
		node.name = "JoinedFloor"
		node.mesh = tools[key].commit()
		node.material_override = mat
		root.add_child(node)

static func _kit(root: Node3D, seed_value: int) -> Kit:
	var kit := Kit.new()
	kit.builder = load("res://arena_builder.gd")
	kit.root = root
	kit.rng.seed = seed_value
	var life := Life.new()
	life.name = "DressingLife"
	life.set_meta("blink", dress_material("blink"))
	life.set_meta("flicker", dress_material("flicker"))
	root.add_child(life)
	kit.life = life
	return kit

# One stretch of wall between two buttresses. `mid` is on the wall face at floor level.
static func _wall_bay(kit: Kit, mid: Vector3, out: Vector3, wide: float, tall: float, bay: int) -> void:
	var side := Vector3(absf(out.z), 0, absf(out.x))
	var yaw := atan2(out.x, out.z)
	var at := func(u: float, y: float, d: float) -> Vector3: return mid + side * u + Vector3(0, y, 0) + out * d
	var flat := Vector3(0, yaw, 0)
	var half := wide * 0.5
	# Raised plates with seams, and rivet rows.
	for u in [-half * 0.5, half * 0.5]:
		kit.box(at.call(u, tall * 0.34, 0.05), Vector3(half - 0.35, tall * 0.36, 0.1), "olive" if bay % 3 == 1 else "dark", flat)
		for i in 5:
			for y in [tall * 0.17, tall * 0.51]:
				kit.box(at.call(u + (i - 2) * (half - 0.9) / 4.0, y, 0.12), Vector3(0.11, 0.11, 0.05), "metal", flat)
	kit.box(at.call(0, tall * 0.56, 0.1), Vector3(wide, 0.18, 0.2), "metal", flat)
	# Pipe run with collars, and cables looping above it.
	for pipe in [[tall * 0.66, 0.22, "rust"], [tall * 0.72, 0.12, "metal"]]:
		kit.tube(at.call(-half, pipe[0], 0.45), at.call(half, pipe[0], 0.45), pipe[1], pipe[2])
		for u in [-half * 0.6, 0.0, half * 0.6]:
			kit.tube(at.call(u - 0.08, pipe[0], 0.45), at.call(u + 0.08, pipe[0], 0.45), pipe[1] + 0.06, "dark")
			kit.box(at.call(u, pipe[0], 0.22), Vector3(0.1, 0.1, 0.45), "dark", flat)
	kit.cable(at.call(-half, tall * 0.9, 0.3), at.call(half, tall * 0.86, 0.3), tall * 0.07)
	kit.cable(at.call(-half, tall * 0.84, 0.2), at.call(half, tall * 0.93, 0.2), tall * 0.12, 0.035)
	kit.box(at.call(0, tall * 0.6, 0.22), Vector3(1.7, 0.16, 0.12), "amber" if bay % 2 == 0 else "acid", flat)
	kit.box(at.call(0, tall * 0.62, 0.24), Vector3(2.0, 0.1, 0.3), "dark", flat)
	match bay % 4:
		0:
			# Vent grille with a drip stain under it.
			kit.box(at.call(0, tall * 0.34, 0.13), Vector3(2.6, 1.7, 0.1), "cable", flat)
			for i in 6:
				kit.box(at.call(0, tall * 0.34 - 0.7 + i * 0.28, 0.2), Vector3(2.4, 0.09, 0.1), "metal", flat)
			kit.grime(at.call(0.3, tall * 0.18, 0.2), Vector2(2.2, 3.4), out)
		1:
			# Breaker cabinets with status lamps.
			for u in [-1.1, 0.35]:
				kit.box(at.call(u, 2.5, 0.28), Vector3(1.2, 1.9, 0.36), "metal", flat)
				kit.box(at.call(u, 2.2, 0.48), Vector3(0.9, 0.8, 0.06), "dark", flat)
				kit.box(at.call(u - 0.25, 3.15, 0.48), Vector3(0.16, 0.16, 0.05), "acid", flat)
				kit.box(at.call(u + 0.15, 3.15, 0.48), Vector3(0.16, 0.16, 0.05), "blink" if u < 0.0 else "amber", flat)
				kit.tube(at.call(u, 3.45, 0.3), at.call(u, tall * 0.66, 0.3), 0.07, "cable")
		2:
			kit.fan(at.call(0, tall * 0.36, 0.12), out, 1.35)
		3:
			# A drop pipe with a valve wheel, and a bad tube light.
			kit.tube(at.call(-1.0, 0.0, 0.4), at.call(-1.0, tall * 0.66, 0.4), 0.17, "rust")
			for i in 6:
				var a := TAU * i / 6.0
				var b := TAU * (i + 1) / 6.0
				kit.tube(at.call(-1.0 + cos(a) * 0.4, 1.7 + sin(a) * 0.4, 0.75), at.call(-1.0 + cos(b) * 0.4, 1.7 + sin(b) * 0.4, 0.75), 0.05, "hazard")
			kit.box(at.call(1.2, 2.4, 0.13), Vector3(0.14, 3.2, 0.1), "flicker", flat)
			for y in [0.75, 4.05]:
				kit.box(at.call(1.2, y, 0.16), Vector3(0.4, 0.14, 0.18), "dark", flat)
	for i in 3:
		kit.grime(at.call(kit.rng.randf_range(-half, half) * 0.8, kit.rng.randf_range(1.0, tall * 0.5), 0.14 + i * 0.004), Vector2(kit.rng.randf_range(1.5, 3.0), kit.rng.randf_range(2.0, 4.5)), out)

# Dirt and drains trodden into a flat floor. All of it flat enough to walk through.
static func _floor_wear(kit: Kit, half: float, count: int, skip: Callable) -> void:
	var made := 0
	while made < count:
		var at := Vector3(kit.rng.randf_range(-half, half), 0.035 + kit.rng.randf() * 0.012, kit.rng.randf_range(-half, half))
		if skip.call(at):
			continue
		made += 1
		kit.grime(at, Vector2.ONE * kit.rng.randf_range(2.5, 7.0), Vector3.UP)
		if made % 5 == 0:
			var spot := Vector3(at.x, 0.03, at.z)
			kit.box(spot, Vector3(1.7, 0.03, 1.1), "cable")
			for i in 6:
				kit.box(spot + Vector3(-0.7 + i * 0.28, 0.025, 0), Vector3(0.09, 0.03, 1.0), "metal")

static func _crate_face(kit: Kit, pos: Vector3, width: float, lamp: String) -> void:
	for out in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var side := Vector3(absf(out.z), 0, absf(out.x))
		var yaw := atan2(out.x, out.z)
		var flat := Vector3(0, yaw, 0)
		var face: Vector3 = pos + out * (width * 0.5 + 0.03)
		kit.box(face + Vector3(0, 0.05, 0), Vector3(width * 0.72, 1.7, 0.05), "olive", flat)
		for y in [-1.05, 1.05]:
			kit.box(face + Vector3(0, y, 0.0), Vector3(width * 0.96, 0.16, 0.09), "metal", flat)
		for i in 4:
			kit.box(face - side * (width * 0.22 - i * 0.2) + Vector3(0, -0.35, 0) + out * 0.04, Vector3(0.08, 0.6, 0.04), "cable", flat)
		kit.box(face + side * width * 0.2 + Vector3(0, 0.6, 0) + out * 0.04, Vector3(0.8, 0.1, 0.04), lamp, flat)
		kit.box(face - side * width * 0.18 + Vector3(0, 0.5, 0) + out * 0.04, Vector3(0.8, 0.34, 0.03), "hazard", flat)
		kit.grime(face + out * 0.07 + Vector3(0, -0.4, 0), Vector2(width, 1.8), out)

# Lattice, hanging cable and lamps on the roof trusses.
static func _truss_work(kit: Kit, z: float, y: float) -> void:
	kit.tube(Vector3(-32, y + 1.1, z), Vector3(32, y + 1.1, z), 0.09, "metal")
	for i in 32:
		var x := -32.0 + i * 2.0
		kit.tube(Vector3(x, y + (0.3 if i % 2 == 0 else 1.1), z), Vector3(x + 2.0, y + (1.1 if i % 2 == 0 else 0.3), z), 0.06, "metal")
	for x in [-28.0, -10.0, 8.0, 22.0]:
		kit.cable(Vector3(x, y - 0.3, z), Vector3(x + 9.0, y - 0.3, z), 1.1 + kit.rng.randf(), 0.045)
		kit.box(Vector3(x + 2.0, y - 0.55, z), Vector3(0.5, 0.35, 0.5), "dark")
		kit.box(Vector3(x + 2.0, y - 0.76, z), Vector3(0.3, 0.08, 0.3), "amber")

# Towers beyond the walls, from `floor_y` up, with lit windows.
static func _skyline(kit: Kit, inner: float, floor_y: float, top: Vector2, count: int, stacks: bool) -> void:
	for i in count:
		var angle := TAU * (i + kit.rng.randf() * 0.7) / count
		var reach := inner + kit.rng.randf_range(4.0, 40.0)
		var at := Vector3(cos(angle), 0, sin(angle)) * reach
		var high := kit.rng.randf_range(top.x, top.y)
		var wide := kit.rng.randf_range(6.0, 13.0)
		var yaw := -angle
		var turn := Basis(Vector3.UP, yaw)
		var flat := Vector3(0, yaw, 0)
		kit.box(at + Vector3(0, (floor_y + high) * 0.5, 0), Vector3(wide, high - floor_y, wide), "tower", flat)
		kit.box(at + Vector3(0, high + 1.2, 0), Vector3(wide * 0.55, 2.4, wide * 0.55), "tower", flat)
		var glass := "window" if i % 3 != 0 else "window_cold"
		for row in 14:
			for column in 4:
				if kit.rng.randf() < 0.2:
					kit.box(at + turn * Vector3(-wide * 0.5 - 0.1, 0, (column - 1.5) * wide * 0.22) + Vector3(0, high - 1.5 - row * 2.1, 0), Vector3(0.1, 0.6, wide * 0.11), glass, flat)
		if i % 3 == 0:
			kit.tube(at + Vector3(0, high + 2.0, 0), at + Vector3(0, high + 9.0, 0), 0.25, "tower")
			kit.box(at + Vector3(0, high + 9.2, 0), Vector3.ONE * 0.7, "blink")
		elif stacks and i % 3 == 1:
			kit.tube(at + Vector3(3, high, 0), at + Vector3(3, high + 7.0, 0), 1.3, "tower")
			kit.tube(at + Vector3(3, high + 6.8, 0), at + Vector3(3, high + 7.3, 0), 1.45, "window")

# Recessed running lights. The marks face uphill and share the dressing
# batches. They never change the ramp collider or the landing height.
static func _ramp_lights(kit: Kit, foot: Vector3, top: Vector3, width: float) -> void:
	var along := (top - foot).normalized()
	var across := along.cross(Vector3.UP).normalized()
	var normal := across.cross(along)
	var turn := Basis(across, normal, -along)
	var length := foot.distance_to(top)
	for side: int in [-1, 1]:
		var edge := across * side * (width * 0.5 - 0.62)
		var mid := foot.lerp(top, 0.5) + edge
		kit.box(mid + normal * 0.015, Vector3(0.22, 0.03, length), "dark", turn.get_euler())
		for i in 6:
			var at := foot.lerp(top, (i + 0.5) / 6.0) + edge
			kit.box(at + normal * 0.04, Vector3(0.11, 0.04, length * 0.1), "amber", turn.get_euler())
		for i in 2:
			var at := foot + along * (1.15 + i * 0.72) + normal * 0.05
			var wing := across * side * 0.48
			kit.box(at + wing * 0.5, Vector3(0.59, 0.03, 0.13), "amber", turn.rotated(normal, -0.6 * side).get_euler())

static func _dress_bridgeworks(root: Node3D) -> void:
	var kit := _kit(root, 11)
	var bay := 0
	var wall := 1
	for out in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var side := Vector3(absf(out.z), 0, absf(out.x))
		for u in [-35.0, -21.0, -7.0, 7.0, 21.0, 35.0, 47.5]:
			_wall_bay(kit, -out * 53.0 + side * u, out, 11.6 if u < 40.0 else 8.0, 14.0, bay)
			bay += 1
		kit.sign(-out * 52.2 + Vector3(0, 11.6, 0), out, "BRIDGEWORKS", Color(0.95, 0.90, 0.78), 1.5)
		kit.sign(-out * 52.3 + side * 21.0 + Vector3(0, 6.2, 0), out, "SECTOR %d" % wall, Color(0.95, 0.55, 0.2), 0.8)
		wall += 1
	# Wall coping with marker lamps.
	for side in [-1.0, 1.0]:
		kit.box(Vector3(side * 53.4, 14.15, 0), Vector3(1.6, 0.3, 108), "metal")
		kit.box(Vector3(0, 14.15, side * 53.4), Vector3(108, 0.3, 1.6), "metal")
		for i in 12:
			var u := -49.5 + i * 9.0
			kit.box(Vector3(side * 53.0, 14.5, u), Vector3(0.3, 0.35, 0.3), "amber")
			kit.box(Vector3(u, 14.5, side * 53.0), Vector3(0.3, 0.35, 0.3), "amber")
	for end in [-1, 1]:
		_ramp_lights(kit, Vector3(end * 22, 0, end * 29), Vector3(end * 22, 3.5, end * 18), 5)
		_ramp_lights(kit, Vector3(0, 7, end * 14), Vector3(0, 9, end * 20), 6)
		_ramp_lights(kit, Vector3(0, 6.3, end * 43), Vector3(0, 9, end * 28), 4.6)
		_ramp_lights(kit, Vector3(end * 28.8, 0, end * 47), Vector3(end * 13, 6.3, end * 47), 4.2)
	# Box girders seat on pairs of bolted saddles. Keep the rail in the
	# existing kerb footprint and the attachment plates on the grapple span.
	for side in [-1.0, 1.0]:
		var x: float = side * 6.8
		kit.box(Vector3(x, 7.71, 0), Vector3(0.44, 0.08, 56), "metal")
		kit.box(Vector3(x + side * 0.24, 6.32, 0), Vector3(0.1, 0.14, 56), "rust")
		for joint in range(-24, 25, 4):
			kit.box(Vector3(x, 7.13, joint), Vector3(0.5, 1.26, 0.28), "metal")
			kit.box(Vector3(x, 7.56, joint), Vector3(0.54, 0.11, 0.33), "cyan")
			for height in [6.7, 7.2]:
				kit.tube(Vector3(x-0.3, height, joint), Vector3(x+0.3, height, joint), 0.064, "dark")
		for z in [-22.0, -11.0, 0.0, 11.0, 22.0]:
			for span in [5.0, 18.0, 31.0]:
				kit.box(Vector3(side * span, 12.86, z), Vector3(1.7, 1.16, 0.73), "metal")
				# Wrap both faces and the soffit so the mark is visible from the floor.
				var x_mark: float = side * span
				kit.box(Vector3(x_mark, 12.52, z), Vector3(1.4, 0.16, 0.84), "cyan")
				kit.box(Vector3(x_mark, 12.08, z), Vector3(1.4, 0.08, 0.36), "cyan")
				for off in [-0.9, 0.9]:
					kit.box(Vector3(x_mark + off, 12.47, z), Vector3(0.1, 0.84, 0.86), "cyan")
	# Under the catwalks and the bridge.
	for x in [-22.0, 22.0]:
		for off in [-4.5, -3.8, 4.2]:
			kit.tube(Vector3(x + off, 2.8, -18), Vector3(x + off, 2.8, 18), 0.16 if off < -4.0 else 0.1, "rust" if off < -4.0 else "metal")
		for i in 7:
			var z := -16.5 + i * 5.5
			kit.box(Vector3(x, 2.88, z), Vector3(13.6, 0.22, 0.3), "dark")
			for side in [-1.0, 1.0]:
				kit.box(Vector3(x + side * 7.04, 3.25, z), Vector3(0.1, 0.34, 1.5), "hazard")
				kit.box(Vector3(x + side * 7.06, 3.2, z + 2.0), Vector3(0.08, 0.1, 0.5), "amber")
		for z in [-14.0, 0.0, 14.0]:
			for y in [0.25, 2.75]:
				kit.box(Vector3(x, y, z), Vector3(1.6, 0.3, 1.6), "hazard" if y < 1.0 else "metal")
	for i in 11:
		var z := -25.0 + i * 5.0
		kit.box(Vector3(0, 6.18, z), Vector3(13.6, 0.24, 0.35), "metal")
		for side in [-1.0, 1.0]:
			kit.box(Vector3(side * 7.04, 6.65, z), Vector3(0.1, 0.5, 1.8), "olive")
			kit.box(Vector3(side * 7.1, 6.65, z), Vector3(0.06, 0.12, 0.5), "violet")
	for off in [-3.0, -2.4, 3.0]:
		kit.tube(Vector3(off, 6.0, -27), Vector3(off, 6.0, 27), 0.18, "rust" if off < 0.0 else "olive")
	for z in [-20.0, 0.0, 20.0]:
		for x in [-6.5, 6.5]:
			for y in [0.3, 5.9]:
				kit.box(Vector3(x, y, z), Vector3(2.3, 0.35, 2.3), "metal")
			if z < 20.0:
				kit.cable(Vector3(x, 5.8, z), Vector3(x, 5.8, z + 20.0), 1.4)
	for z in [-22.0, -11.0, 0.0, 11.0, 22.0]:
		_truss_work(kit, z, 12.6)
		for i in 5:
			kit.box(Vector3((i - 2) * 13, 12.08, z), Vector3(7.8, 0.06, 0.11), "cyan")
	for spot in [Vector2(-12, -28), Vector2(12, -28), Vector2(-12, 28), Vector2(12, 28), Vector2(-28, -12), Vector2(-28, 12), Vector2(28, -12), Vector2(28, 12), Vector2(-38, -14), Vector2(-38, 14), Vector2(38, -14), Vector2(38, 14)]:
		_crate_face(kit, Vector3(spot.x, 1.25, spot.y), 3.2, "acid" if spot.x * spot.y > 0.0 else "amber")
	_floor_wear(kit, 50.0, 90, func(at: Vector3) -> bool: return absf(at.x) < 8.0 and absf(at.z) < 3.0)
	_skyline(kit, 66.0, -2.0, Vector2(22.0, 54.0), 34, false)
	kit.commit()

static func _dress_foundry(root: Node3D) -> void:
	var kit := _kit(root, 23)
	var bay := 2
	for out in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var side := Vector3(absf(out.z), 0, absf(out.x))
		for u in [-44.5, -31.0, -17.0, 0.0, 17.0, 31.0, 44.5]:
			_wall_bay(kit, -out * 51.0 + side * u, out, 11.0 if u != 0.0 else 17.0, 14.0, bay)
			bay += 1
		kit.sign(-out * 50.0 + Vector3(0, 11.4, 0), out, {Vector3.LEFT: "CASTING HALL", Vector3.RIGHT: "COOLANT PLANT"}.get(out, "REACTOR FOUNDRY"), Color(1.0, 0.5, 0.12), 1.4)
		kit.sign(-out * 50.3 + side * -31.0 + Vector3(0, 6.2, 0), out, "MOLTEN HAZARD", Color(0.95, 0.9, 0.35), 0.75)
		# A fat flue along each wall.
		kit.tube(-out * 49.6 + side * -49.6 + Vector3(0, 13.1, 0), -out * 49.6 + side * 49.6 + Vector3(0, 13.1, 0), 0.55, "rust")
		for i in 12:
			var c: Vector3 = -out * 49.6 + side * (-45.0 + i * 8.2) + Vector3(0, 13.1, 0)
			kit.tube(c - side * 0.15, c + side * 0.15, 0.68, "dark")
	for side in [-1.0, 1.0]:
		kit.box(Vector3(side * 51.4, 14.15, 0), Vector3(1.6, 0.3, 104), "metal")
		kit.box(Vector3(0, 14.15, side * 51.4), Vector3(104, 0.3, 1.6), "metal")
	for z in [-28.0, 0.0, 28.0]:
		_truss_work(kit, z, 12.9)
	# Ceramic insulators and a slotted copper heat exchanger above the core.
	for i in 16:
		var angle := TAU * i / 16.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		for h in [8.58, 9.8, 11.05]:
			kit.box(radial * 1.91 + Vector3.UP * h, Vector3(0.19, 0.52, 0.46), "rust", Vector3(0, angle, 0))
		if i % 4 == 0:
			kit.box(radial * 2.8 + Vector3.UP * 11.8, Vector3(0.72, 0.18, 0.72), "amber")
			kit.tube(radial * 2.8 + Vector3.UP * 11.6, radial * 1.7 + Vector3.UP * 11.1, 0.16, "metal")
	# Pipes feeding the core, and ribs under the ring and platform.
	for x in [-6.5, 6.5]:
		for z in [-6.5, 6.5]:
			var lean := Vector3(signf(x), 0, signf(z))
			kit.tube(Vector3(x, 0.0, z) + lean * 1.5, Vector3(x, 6.8, z) + lean * 1.5, 0.28, "rust")
			kit.tube(Vector3(x, 6.8, z) + lean * 1.5, Vector3(x, 7.4, z), 0.28, "rust")
			for y in [0.4, 2.2, 5.6]:
				kit.box(Vector3(x, y, z), Vector3(2.65, 0.28, 2.65), "metal")
			kit.cable(Vector3(x, 7.0, z), Vector3(-x, 7.0, z), 1.0, 0.07)
	for i in 8:
		var a := TAU * i / 8.0
		var spot := Vector3(cos(a) * 1.68, 9.8, sin(a) * 1.68)
		kit.tube(spot - Vector3(0, 1.4, 0), spot + Vector3(0, 1.4, 0), 0.11, "dark")
	for side in [-1.0, 1.0]:
		for i in 7:
			var u := -15.0 + i * 5.0
			kit.box(Vector3(u, 3.4, side * 18), Vector3(0.3, 0.2, 7.8), "dark")
			kit.box(Vector3(side * 18, 3.4, u), Vector3(7.8, 0.2, 0.3), "dark")
		kit.tube(Vector3(-15, 3.15, side * 20.5), Vector3(15, 3.15, side * 20.5), 0.2, "olive")
		kit.tube(Vector3(side * 20.5, 3.15, -17), Vector3(side * 20.5, 3.15, 17), 0.2, "olive")
		for i in 6:
			var u := -13.0 + i * 5.2
			kit.box(Vector3(u, 3.75, side * 22.05), Vector3(1.4, 0.3, 0.08), "hazard")
			kit.box(Vector3(side * 22.05, 3.75, u), Vector3(0.08, 0.3, 1.4), "hazard")
	for spot in [Vector2(-28, -28), Vector2(28, -28), Vector2(-28, 28), Vector2(28, 28), Vector2(0, -42), Vector2(0, 42), Vector2(-14, 0), Vector2(14, 0)]:
		_crate_face(kit, Vector3(spot.x, 1.25, spot.y), 3.6, "amber")
	_floor_wear(kit, 48.0, 80, func(at: Vector3) -> bool: return absf(absf(at.x) - 32.0) < 6.0 or absf(absf(at.z) - 32.0) < 6.0)
	_skyline(kit, 64.0, -2.0, Vector2(20.0, 48.0), 32, true)
	kit.commit()

static func dress_yard(root: Node3D) -> void:
	var kit := _kit(root, 37)
	var signs := ["ORGANS BOUGHT", "SCRAP  CASH", "NO REFUNDS", "STOOGE CORP", "OBEY", "CHROME DOC", "NOODLES 24H", "DEBT IS LOVE"]
	var lit := [Color(1.0, 0.2, 0.7), Color(0.15, 0.95, 1.0), Color(0.75, 1.0, 0.2), Color(1.0, 0.5, 0.1)]
	var bay := 0
	for out in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var side := Vector3(absf(out.z), 0, absf(out.x))
		for i in 8:
			var u := -49.0 + i * 14.0
			_wall_bay(kit, -out * 59.5 + side * u, out, 11.6, 7.0, bay)
			if i % 4 != 3:
				kit.sign(-out * 58.8 + side * u + Vector3(0, 5.6, 0), out, signs[bay % signs.size()], lit[bay % lit.size()], 0.75)
			bay += 1
		# A strip of neon along the top of the fence, and a billboard standing over it.
		kit.box(-out * 59.4 + Vector3(0, 7.08, 0), side * 119.0 + Vector3(0.12, 0.12, 0.12), "magenta" if out.x != 0.0 else "cyan")
		var board: Vector3 = -out * 61.5 + side * 16.0 + Vector3(0, 15.5, 0)
		kit.sign(board, out, ["STOOGE CORP", "ORGANS BOUGHT", "OBEY", "NOODLES 24H"][bay / 8 - 1], lit[bay / 8 - 1], 4.2)
		for leg in [-9.0, 9.0]:
			kit.tube(board + side * leg + Vector3(0, -16.5, -0.0) - out * 0.4, board + side * leg - out * 0.4, 0.3, "dark")
	# Cables slung across the lanes, high enough to stay out of the fight, with lamps hanging off them.
	for i in 9:
		var x := -48.0 + i * 12.0
		for pair in [[-58.0, -20.0], [-20.0, 20.0], [20.0, 58.0]]:
			kit.cable(Vector3(x, 16.5, pair[0]), Vector3(x + 5.0, 16.0, pair[1]), 2.2, 0.05)
			var mid := Vector3(x + 2.5, 13.55, (pair[0] + pair[1]) * 0.5)
			kit.box(mid, Vector3(0.14, 0.9, 0.14), ["magenta", "cyan", "amber"][i % 3])
	# Container corner castings and end-door locking rods. These follow the
	# actual stacks so omitted ramp crossings stay clear.
	for body in root.get_children():
		if body is StaticBody3D and body.has_meta("freight"):
			var p: Vector3 = body.position
			for side in [-1, 1]:
				for edge in [-1, 1]:
					kit.box(p + Vector3(side*5.86, 0, edge*1.3), Vector3(0.24, 2.58, 0.13), "rust")
					kit.box(p + Vector3(side*6.02, 0, edge*0.66), Vector3(0.08, 2.36, 0.08), "metal")
					kit.box(p + Vector3(0, side*1.2, edge*1.3), Vector3(11.6, 0.14, 0.09), "dark")
	_floor_wear(kit, 56.0, 110, func(_at: Vector3) -> bool: return false)
	_skyline(kit, 76.0, -2.0, Vector2(28.0, 78.0), 46, true)
	kit.commit()

# The two arenas over nothing: what holds the decks up, markings on them, and a city far below.
static func _dress_sky(root: Node3D, choice: int) -> void:
	var kit := _kit(root, 40 + choice)
	var number := 1
	for deck in root.get_meta("decks", []):
		var top: Vector3 = deck[0]
		var size: Vector2 = deck[1]
		var under := top.y - 0.85
		var low := under - 1.1
		var half := size * 0.5 - Vector2(0.5, 0.5)
		for x in [-half.x, half.x]:
			kit.tube(Vector3(top.x + x, low, top.z - half.y), Vector3(top.x + x, low, top.z + half.y), 0.12, "metal")
			var steps := maxi(1, int(size.y / 3.0))
			for i in steps + 1:
				var z := -half.y + i * half.y * 2.0 / steps
				kit.tube(Vector3(top.x + x, under, top.z + z), Vector3(top.x + x, low, top.z + z), 0.08, "metal")
				if i < steps:
					kit.tube(Vector3(top.x + x, low, top.z + z), Vector3(top.x + x, under, top.z + z + half.y * 2.0 / steps), 0.06, "dark")
		for z in [-half.y, half.y]:
			kit.tube(Vector3(top.x - half.x, low, top.z + z), Vector3(top.x + half.x, low, top.z + z), 0.12, "metal")
		kit.tube(Vector3(top.x - half.x * 0.4, under - 0.35, top.z - half.y), Vector3(top.x - half.x * 0.4, under - 0.35, top.z + half.y), 0.24, "rust")
		kit.box(Vector3(top.x + half.x * 0.35, under - 0.4, top.z), Vector3(1.6, 0.8, 2.2), "olive")
		kit.box(Vector3(top.x + half.x * 0.35, under - 0.85, top.z), Vector3(0.9, 0.1, 1.4), "amber" if number % 2 == 0 else "violet")
		kit.cable(Vector3(top.x - half.x, low, top.z - half.y), Vector3(top.x + half.x, low, top.z + half.y), 1.6)
		# Skirt plates and tick lights below the walking edge.
		for out in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var side := Vector3(absf(out.z), 0, absf(out.x))
			var length := size.y if out.x != 0.0 else size.x
			var face: Vector3 = top + out * ((size.x if out.x != 0.0 else size.y) * 0.5 + 0.03)
			var yaw := atan2(out.x, out.z)
			for i in int(length / 2.6):
				var u := -length * 0.5 + 1.3 + i * 2.6
				kit.box(face + side * u + Vector3(0, -0.5, 0), Vector3(1.9, 0.42, 0.06), "metal" if i % 2 == 0 else "olive", Vector3(0, yaw, 0))
				kit.box(face + side * (u + 0.7) + Vector3(0, -0.5, 0) + out * 0.04, Vector3(0.16, 0.12, 0.04), "blink" if i == 0 else "amber", Vector3(0, yaw, 0))
		# Flat seams, a hatch and stains on top.
		var seams := int(size.y / 4.0)
		for i in range(1, seams):
			kit.box(top + Vector3(0, 0.026, -size.y * 0.5 + i * size.y / seams), Vector3(size.x - 1.4, 0.008, 0.08), "cable")
		kit.box(top + Vector3(size.x * 0.22, 0.027, -size.y * 0.2), Vector3(1.5, 0.01, 1.1), "cable")
		for i in 4:
			kit.box(top + Vector3(size.x * 0.22 - 0.5 + i * 0.33, 0.036, -size.y * 0.2), Vector3(0.1, 0.01, 0.95), "metal")
		for i in maxi(1, int(size.x * size.y / 45.0)):
			kit.grime(top + Vector3(kit.rng.randf_range(-half.x, half.x) * 0.7, 0.04 + i * 0.001, kit.rng.randf_range(-half.y, half.y) * 0.7), Vector2.ONE * kit.rng.randf_range(2.0, 4.5), Vector3.UP)
		number += 1
	var edge := Vector2(25.0, 40.0) if choice == 2 else Vector2(27.5, 48.0)
	var title := "ORBITAL SCAFFOLD" if choice == 2 else "SKY RIG"
	for z in [-1.0, 1.0]:
		var board := Vector3(0, 9, z * (edge.y + 5.0))
		kit.sign(board, Vector3(0, 0, -z), title, Color(0.8, 1.0, 0.35) if choice == 2 else Color(0.85, 0.45, 1.0), 1.8)
		for x in [-11.0, 11.0]:
			kit.tube(board + Vector3(x, -40, 0), board + Vector3(x, 3, 0), 0.4, "rust")
	# Great fans and gantries outside the fence.
	for side in [-1.0, 1.0]:
		for z in [-24.0, 8.0, 30.0]:
			var at := Vector3(side * (edge.x + 9.0), -1.0, z)
			kit.box(at + Vector3(side * 1.0, 0, 0), Vector3(1.8, 8.4, 8.4), "olive")
			kit.fan(at, Vector3(-side, 0, 0), 3.2)
			kit.tube(at + Vector3(side, -30, 0), at + Vector3(side, -4, 0), 0.8, "rust")
			kit.box(at + Vector3(side, 4.7, 0), Vector3(0.5, 0.5, 0.5), "blink")
		kit.tube(Vector3(side * (edge.x + 10.0), -6, -edge.y - 8.0), Vector3(side * (edge.x + 10.0), -6, edge.y + 8.0), 0.6, "rust")
		for i in 7:
			kit.cable(Vector3(side * (edge.x + 10.0), 6, -edge.y + i * edge.y * 0.28), Vector3(side * (edge.x + 10.0), 6, -edge.y + (i + 1) * edge.y * 0.28), 2.5, 0.09)
	_skyline(kit, edge.y + 16.0, -70.0, Vector2(-12.0, 20.0), 44, choice == 3)
	kit.commit()
