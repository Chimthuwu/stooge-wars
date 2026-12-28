extends Node3D
# What was done here before you came, laid over the outbreak's own ruin (zombie/dressing.gd): hands and
# runs of blood on the walls, days counted off beside doors, the marks things were dragged by, places
# where somebody drew a circle and lit candles round it, and the posts where the evacuation stopped.
# Wall and floor marks are flat quads cut to surfaces that were checked first: one draw a picture.
const Builder := preload("res://arena_builder.gd")
const Kinds := preload("res://zombie/kinds.gd")
const ART := "res://zombie/art/%s.png"
var dressing
var game
var rng := RandomNumberGenerator.new()
var sites := []              # [{at, node, lamp, flames, lit}]
var stats := {"hands": 0, "drips": 0, "tallies": 0, "smears": 0, "rituals": 0, "posts": 0}
var _marks := {}             # picture -> [Transform3D]
var ash: CPUParticles3D
var _t := 0.0

func build(from) -> void:
	dressing = from
	game = from.game
	name = "Occult"
	rng.seed = int(from.rng.seed) + 666
	var profile: Dictionary = from.profile
	var how: float = profile.get("occult", 1.0)
	var spread: float = from.stats.get("spread", 1.0)
	_walls(roundi(46 * how * spread))
	_floors(roundi(16 * how * spread))
	_rituals(clampi(roundi(2.0 * how * spread), 1, 7))
	_posts(clampi(roundi(float(profile.get("posts", 1.0)) * spread), 0, 4))
	for key in _marks: _lay(key, _marks[key])
	_ash(float(profile.get("ash", 1.0)))

# ---------------------------------------------------------------- marks

# A wall within reach of a place people walk, flat and unbroken over `wide` by `tall`.
func _wall(at: Vector3, wide: float, tall: float, lift: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := at + Vector3.UP * lift
	var turn := rng.randf() * TAU
	for k in 5:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn + TAU * k / 5.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 6.5, 1))
		if hit.is_empty() or absf(hit.normal.y) > 0.05 or hit.normal.length() < 0.5: continue
		var n: Vector3 = hit.normal
		var side := n.cross(Vector3.UP).normalized()
		var flat := true
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 1), Vector2(0, -1)]:
			var p: Vector3 = hit.position + side * c.x * wide * 0.5 + Vector3.UP * c.y * tall * 0.5
			var probe := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + n * 0.4, p - n * 0.12, 1))
			if probe.is_empty() or (probe.normal as Vector3).dot(n) < 0.99 or absf((probe.position - hit.position).dot(n)) > 0.03:
				flat = false
				break
		if flat: return hit
	return {}

func _mark(key: String, at: Vector3, n: Vector3, wide: float, tall: float, roll := 0.0) -> void:
	if not _marks.has(key): _marks[key] = []
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD.rotated(Vector3.UP, roll)
	var basis := Basis.looking_at(-n, up)
	if absf(n.y) < 0.9: basis = basis * Basis(Vector3.BACK, roll)
	_marks[key].append(Transform3D(basis.scaled_local(Vector3(wide, tall, 1.0)), at + n * (0.018 + 0.004 * (_marks[key].size() % 4))))

func _lay(key: String, rows: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(ART % key)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	# No highlight: a torch held on it would turn dark blood white.
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = mat
	mm.mesh = quad
	mm.instance_count = rows.size()
	for i in rows.size():
		mm.set_instance_transform(i, rows[i])
		var dry := rng.randf_range(0.45, 0.95)
		mm.set_instance_color(i, Color(dry, dry * 0.92, dry * 0.9, rng.randf_range(0.8, 1.0)))
	var node := MultiMeshInstance3D.new()
	node.name = "Marks_" + key
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _walls(count: int) -> void:
	var made := 0
	var placed := []
	for p in dressing._points:
		if made >= count: break
		if placed.any(func(o): return o.distance_to(p.at) < 5.0): continue
		var roll := rng.randf()
		if roll < 0.45:
			var hit := _wall(p.at, 0.9, 0.9, 1.35)
			if hit.is_empty(): continue
			# A person, or several, along the same wall.
			var side: Vector3 = (hit.normal as Vector3).cross(Vector3.UP).normalized()
			for k in rng.randi_range(1, 4):
				var at: Vector3 = hit.position + side * (k * 0.62 * rng.randf_range(0.8, 1.2)) + Vector3.UP * rng.randf_range(-0.25, 0.2)
				if k > 0 and not _backed(at, hit.normal, 0.4): break
				var tall := rng.randf_range(0.7, 0.95)
				_mark("hand", at, hit.normal, tall, tall, rng.randf_range(-0.3, 0.3))
				stats.hands += 1
		elif roll < 0.8:
			var size := rng.randf_range(1.1, 2.2)
			var hit := _wall(p.at, size, size, 1.6)
			if hit.is_empty(): continue
			_mark("drip" if rng.randf() < 0.55 else "spray", hit.position, hit.normal, size, size)
			stats.drips += 1
		else:
			var hit := _wall(p.at, 1.1, 1.1, 1.4)
			if hit.is_empty(): continue
			_mark("scrawl", hit.position, hit.normal, 1.1, 1.1, rng.randf_range(-0.05, 0.05))
			stats.tallies += 1
		placed.append(p.at)
		made += 1

func _backed(at: Vector3, n: Vector3, half: float) -> bool:
	var side := n.cross(Vector3.UP).normalized()
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p: Vector3 = at + side * c.x * half + Vector3.UP * c.y * half
		var probe := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + n * 0.3, p - n * 0.1, 1))
		if probe.is_empty() or (probe.normal as Vector3).dot(n) < 0.99: return false
	return true

# Level, unbroken floor for a circle of `reach`.
func _floor(at: Vector3, reach: float) -> bool:
	var space := get_world_3d().direct_space_state
	for ring in [0.5, 1.0]:
		for k in 8:
			var p: Vector3 = at + Vector3(reach * ring, 0, 0).rotated(Vector3.UP, TAU * k / 8.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p + Vector3.DOWN * 0.4, 1))
			if hit.is_empty() or absf(hit.position.y - at.y) > 0.03 or hit.normal.y < 0.998: return false
	return true

func _floors(count: int) -> void:
	var made := 0
	for p in dressing._points:
		if made >= count: break
		if rng.randf() < 0.6 or not _floor(p.at, 1.5): continue
		_mark("smear", p.at, Vector3.UP, 1.1, rng.randf_range(2.2, 3.0), rng.randf() * TAU)
		stats.smears += 1
		made += 1

# ---------------------------------------------------------------- the circles

func _rituals(count: int) -> void:
	# Indoors and out of the way first: whoever did this did not want to be seen.
	var picks: Array = dressing._points.filter(func(p): return p.covered and p.edge > 1.0 and not p.get("used", false))
	picks.append_array(dressing._points.filter(func(p): return not p.covered and p.edge > 2.4 and not p.get("used", false)))
	var people := []
	for crowd in game.get_tree().get_nodes_in_group("civilians"):
		if game.arena_root.is_ancestor_of(crowd):
			for person in crowd.people: people.append(person.global_position)
	var bodies := 0
	for p in picks:
		if sites.size() >= count: break
		if sites.any(func(s): return s.at.distance_to(p.at) < 26.0): continue
		if not dressing._clear_of_keep(p.at, 4.5) or not _floor(p.at, 2.3): continue
		if people.any(func(q): return q.distance_to(p.at) < 9.0): continue
		if not dressing._room(p.at, Vector3(1.7, 0.8, 1.7), 0.0): continue
		p.used = true
		_circle(p.at, bodies < 10)
		bodies += 2

func _circle(at: Vector3, with_dead: bool) -> void:
	var node := Node3D.new()
	node.name = "Ritual"
	node.position = at
	node.rotation.y = rng.randf() * TAU
	add_child(node)
	var sign := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(4.2, 4.2)
	quad.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(ART % "sigil")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.emission_enabled = true
	mat.emission_texture = mat.albedo_texture
	mat.emission = Color(1.0, 0.12, 0.04)
	mat.emission_energy_multiplier = 0.9
	quad.material = mat
	sign.mesh = quad
	sign.position.y = 0.035
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(sign)
	# Candles at the points and between them, burnt down by different amounts, standing in their own wax.
	var wax := StandardMaterial3D.new()
	wax.albedo_color = Color(0.62, 0.55, 0.42)
	wax.roughness = 0.6
	wax.emission_enabled = true
	wax.emission = Color(0.5, 0.2, 0.05)
	wax.emission_energy_multiplier = 0.35
	var flames := MultiMeshInstance3D.new()
	flames.multimesh = MultiMesh.new()
	flames.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	flames.multimesh.mesh = _flame_mesh()
	flames.multimesh.instance_count = 15
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 15:
		var a := TAU * i / 15.0 + rng.randf_range(-0.06, 0.06)
		var spot := Vector3(sin(a), 0, cos(a)) * (2.05 + rng.randf_range(-0.1, 0.14))
		var tall := rng.randf_range(0.07, 0.34)
		var thick := rng.randf_range(0.03, 0.05)
		Builder.add_detail_cylinder(node, "Candle", spot + Vector3.UP * tall * 0.5, thick, thick, tall, wax)
		Builder.add_detail_cylinder(node, "Wax", spot + Vector3.UP * 0.008, thick * 1.4, thick * 2.3, 0.016, wax)
		flames.multimesh.set_instance_transform(i, Transform3D(Basis(), spot + Vector3.UP * (tall + 0.06)))
	node.add_child(flames)
	var lamp: OmniLight3D = dressing._lamp(at + Vector3.UP * 0.9, Color(1.0, 0.34, 0.12), 3.4, 8.5, "fire", 7.0)
	# What was offered: a bowl in the middle, and whoever stayed to the end of it.
	var iron := Builder.create_material(Color("1a1412"), 0.5, 0.6)
	Builder.add_detail_cylinder(node, "Bowl", Vector3(0, 0.11, 0), 0.34, 0.2, 0.2, iron)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.16, 0.004, 0.008)
	red.roughness = 0.08
	Builder.add_detail_cylinder(node, "Blood", Vector3(0, 0.205, 0), 0.3, 0.3, 0.012, red)
	dressing._fire(at + Vector3.UP * 0.2, 0.42)
	dressing.batch_prop(node)
	flames.visibility_range_end = 115.0
	if with_dead:
		var many := rng.randi_range(1, 2)
		for k in many: _dead(node, rng.randf() * TAU + k * 2.4)
	stats.rituals += 1
	sites.append({"at": at, "node": node, "sign": mat, "lamp": lamp, "flames": flames, "lit": true})
	if dressing.sound: dressing.sound.place_loop(at + Vector3.UP * 0.5, "ritual", 17.0)

# One of the infected who died here, on their back, feet to the circle.
func _dead(node: Node3D, a: float) -> void:
	var names := ["zombie_red_hoodie", "zombie_ragged", "zombie_bathrobe", "zombie_office_clerk"]
	var body: Node3D = load(Kinds.scene_of(names[rng.randi() % names.size()])).instantiate()
	node.add_child(body)
	body.position = Vector3(sin(a), 0, cos(a)) * 3.0
	body.rotation.y = a + PI + rng.randf_range(-0.4, 0.4)
	var anim: AnimationPlayer = body.find_child("AnimationPlayer", true, false)
	if anim == null: return
	for name in anim.get_animation_list():
		if name.ends_with("death"):
			anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			anim.play(name)
			anim.advance(anim.get_animation(name).length - 0.02)
			break

static var _flame: Mesh
static func _flame_mesh() -> Mesh:
	if _flame: return _flame
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.17)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
varying float seed;
void vertex() {
	seed = float(INSTANCE_ID) * 1.7 + MODEL_MATRIX[3].x;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float sway = sin(TIME * 9.0 + seed * 5.0) * 0.16 + sin(TIME * 23.0 + seed) * 0.07;
	p.x += sway * p.y * p.y;
	float body = 1.0 - abs(p.x) / max(0.02, 0.62 * sqrt(p.y) * (1.0 - p.y) * 2.0);
	float on = smoothstep(0.0, 0.5, body) * smoothstep(0.0, 0.06, p.y);
	ALBEDO = mix(vec3(1.0, 0.36, 0.05), vec3(1.0, 0.86, 0.5), smoothstep(0.3, 0.9, body)) * 1.6;
	ALPHA = on;
}
"""
	quad.material = mat
	_flame = quad
	return _flame

# Put out: nothing burns, and the sign is only paint.
func quench(site: Dictionary) -> void:
	if not site.lit: return
	site.lit = false
	site.flames.visible = false
	site.sign.emission_enabled = false
	if is_instance_valid(site.lamp): site.lamp.visible = false

# ---------------------------------------------------------------- where the evacuation stopped

func _posts(count: int) -> void:
	var made := []
	for p in dressing._points:
		if made.size() >= count: break
		if p.covered or p.get("used", false) or p.edge < 3.2: continue
		if made.any(func(o): return o.distance_to(p.at) < 40.0): continue
		if not dressing._clear_of_keep(p.at, 5.0): continue
		var yaw: float = dressing._edge_yaw(p.at)
		if not dressing._room(p.at, Vector3(2.6, 1.2, 1.9), yaw): continue
		_post(p.at, yaw)
		p.used = true
		made.append(p.at)

func _post(at: Vector3, yaw: float) -> void:
	var node := Node3D.new()
	node.name = "EvacuationPost"
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	# The ones they had time to cover, in a row.
	var sheet := StandardMaterial3D.new()
	sheet.albedo_color = Color(0.055, 0.058, 0.062)
	sheet.roughness = 0.35
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.5, 0.49, 0.45)
	white.roughness = 0.95
	var zip := Builder.create_material(Color("55585a"), 0.6, 0.5)
	for i in rng.randi_range(3, 5):
		var bag := MeshInstance3D.new()
		var shape := CapsuleMesh.new()
		shape.radius = 0.27
		shape.height = rng.randf_range(1.7, 1.95)
		shape.radial_segments = 14
		shape.rings = 4
		bag.mesh = shape
		bag.material_override = white if rng.randf() < 0.3 else sheet
		bag.position = Vector3(-2.0 + i * 0.86, 0.15, rng.randf_range(-0.12, 0.12))
		bag.rotation = Vector3(PI * 0.5, rng.randf_range(-0.12, 0.12), 0)
		bag.scale = Vector3(1.0, 1.0, 0.62)
		node.add_child(bag)
		Builder.add_detail(node, "Zip", bag.position + Vector3(0, 0.168, 0), Vector3(0.018, 0.01, 1.3), zip, Vector3(0, bag.rotation.y, 0))
	# The table it was run from: papers, a lamp still on, a crate of masks.
	var steel := Builder.create_material(Color("4a4f52"), 0.5, 0.5)
	Builder.add_detail(node, "Table", Vector3(-0.4, 0.78, 1.55), Vector3(1.9, 0.05, 0.75), steel)
	for x in [-1.25, 0.45]:
		for z in [1.25, 1.85]: Builder.add_detail(node, "Leg", Vector3(x, 0.39, z), Vector3(0.05, 0.78, 0.05), steel)
	var paper := Builder.create_material(Color("a39e90"), 0.0, 0.9)
	for k in 6: Builder.add_detail(node, "Paper", Vector3(rng.randf_range(-1.2, 0.4), 0.808 + k * 0.001, rng.randf_range(1.3, 1.8)), Vector3(0.21, 0.003, 0.29), paper, Vector3(0, rng.randf() * TAU, 0))
	var crate := Builder.create_material(Color("39452f"), 0.1, 0.8)
	Builder.add_detail(node, "Crate", Vector3(1.2, 0.25, 1.6), Vector3(0.9, 0.5, 0.6), crate)
	var band := Builder.create_material(Color("20261b"), 0.3, 0.7)
	for x in [0.88, 1.52]: Builder.add_detail(node, "Band", Vector3(x, 0.25, 1.6), Vector3(0.06, 0.515, 0.615), band)
	var mask := Builder.create_material(Color("8fa7a0"), 0.0, 0.9)
	for k in 7: Builder.add_detail(node, "Mask", Vector3(1.2 + rng.randf_range(-0.34, 0.34), 0.515, 1.6 + rng.randf_range(-0.2, 0.2)), Vector3(0.18, 0.02, 0.1), mask, Vector3(0, rng.randf() * TAU, 0))
	Builder.add_detail(node, "Lid", Vector3(1.35, 0.3, 1.18), Vector3(0.9, 0.05, 0.6), crate, Vector3(1.1, 0.2, 0))
	dressing._solid(node, at + Basis(Vector3.UP, yaw) * Vector3(0.1, 0.4, 1.55), Vector3(2.9, 0.8, 0.8), Basis(Vector3.UP, yaw))
	dressing._lamp(at + Basis(Vector3.UP, yaw) * Vector3(-0.4, 1.5, 1.4), Color(0.75, 0.9, 1.0), 1.8, 7.0, "tube", 10.0)
	dressing.batch_prop(node)
	stats.posts += 1

# ---------------------------------------------------------------- what falls

func _ash(amount: float) -> void:
	if amount <= 0.0: return
	ash = CPUParticles3D.new()
	ash.name = "Ash"
	ash.amount = int(130 * amount)
	ash.lifetime = 7.0
	ash.preprocess = 7.0
	ash.local_coords = false
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(15, 5, 15)
	ash.gravity = Vector3(0.12, -0.10, 0.05)
	ash.direction = Vector3(0.4, -1, 0.2)
	ash.spread = 40.0
	ash.initial_velocity_min = 0.15
	ash.initial_velocity_max = 0.5
	ash.scale_amount_min = 0.4
	ash.scale_amount_max = 1.2
	ash.angular_velocity_min = -90.0
	ash.angular_velocity_max = 90.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.028, 0.02)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.30, 0.29, 0.28, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = mat
	ash.mesh = quad
	ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ash)

func _process(dt: float) -> void:
	_t += dt
	var cam := get_viewport().get_camera_3d()
	if ash and cam: ash.global_position = cam.global_position + Vector3.UP * 3.0
	for s in sites:
		if s.lit: s.sign.emission_energy_multiplier = 0.75 + 0.3 * sin(_t * 1.3 + s.at.x)
