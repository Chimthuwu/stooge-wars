extends RefCounted
# A browser builds a shader the first time something is drawn with it, which can take
# seconds, and Godot throws it away again once nothing uses it. So at start-up fire
# everything once behind a loading screen and hold on to every material that appeared.

const SECONDS := 1.6
const SkyBase = preload("res://sky/base.gd")
const Lava = preload("res://lava.gd")
const Air = preload("res://sky/air.gd")
const Far = preload("res://sky/far.gd")
const Moon = preload("res://sky/moon.gd")
const Climb = preload("res://sky/climb.gd")
const Trip = preload("res://sky/trip.gd")
const Critters = preload("res://sky/critters.gd")
const Paths = preload("res://sky/paths.gd")
const Depths = preload("res://sky/depths.gd")
const Space = preload("res://sky/space.gd")
const Wonder = preload("res://sky/wonder.gd")
const Biomes = preload("res://sky/biomes.gd")
const Portals = preload("res://portals.gd")

static var kept: Dictionary = {}
static var seen: Dictionary = {}      # ways of drawing already shown to the browser
static var visited: Dictionary = {}   # maps already got ready

static func run(game) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var cover := ColorRect.new()
	cover.color = Color(0.025, 0.022, 0.02)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cover)
	var label := Label.new()
	label.text = "LOADING…"
	label.add_theme_font_size_override("font_size", 32)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cover.add_child(label)
	game.add_child(layer)
	await game.get_tree().process_frame
	await game.get_tree().process_frame

	var eye: Transform3D = game.camera.global_transform
	var forward := -eye.basis.z
	var near := eye.origin + forward * 4.0
	for gun in [game.viewmodel_rifle, game.viewmodel_launcher, game.viewmodel_flak, game.viewmodel_sniper, game.viewmodel_laser, game.viewmodel_cannon]:
		gun.visible = true
	game.viewmodel_container.visible = true
	game.flashlight.visible = true
	game._spawn_tracer_beam(eye.origin + forward, near)
	game._impact_effect(near, false)
	game._impact_effect(near + eye.basis.x, true)
	preload("res://blast_fx.gd").spawn(game, near + forward * 3.0, 0.5)   # the Grenadier's explosion shader
	game._spawn_elimination_burst(near - eye.basis.x, true)
	game._spawn_double_jump_burst(near - Vector3.UP)
	game._spawn_rocket_exhaust(near)
	var wall := {"position": near, "normal": -forward, "collider": StaticBody3D.new()}
	game._place_impact_mark(wall, false)
	game._place_impact_mark(wall, true)
	game._remote_bolt(near, -forward)
	game._trigger_weapon_recoil(0)
	game.fire_wait = 0.0
	game._fire_rocket()
	game._fire_flak()
	game._spawn_sniper_trail(near - eye.basis.x * 0.5, near)
	game.arms.warm(near + eye.basis.x * 0.5, near)
	game.landing_marker.global_position = near - Vector3.UP * 0.6
	game.landing_marker.visible = true
	wall.collider.free()
	var sky := _sky_samples(game, near, eye.basis.x)

	var until := Time.get_ticks_msec() + int(SECONDS * 1000.0)
	var frames := 0
	# A stalled first frame can use up all the time, so ask for frames as well.
	while Time.get_ticks_msec() < until or frames < 45:
		frames += 1
		_keep(game)
		# Each sky world's air for a few frames, and everything again with the
		# flashlight off: both are different shaders to a browser.
		match frames:
			8, 32:
				Air.apply(game, game.SKY)
			16:
				Air.apply(game, game.SKY + 1)
			24:
				game.flashlight.visible = false
			40:
				game._apply_arena_grade(game.arena_choice)
		await game.get_tree().process_frame

	game.flashlight.visible = false
	game.viewmodel_rifle.visible = true
	game.viewmodel_launcher.visible = false
	game.viewmodel_flak.visible = false
	game.viewmodel_sniper.visible = false
	game.viewmodel_laser.visible = false
	game.landing_marker.visible = false
	game.viewmodel_container.visible = false
	sky.queue_free()
	layer.queue_free()

# Only a browser stalls badly enough to be worth it.
static func needed(game) -> bool:
	return OS.has_feature("web") and not visited.has(game.arena_choice)

# A browser also builds another version of each shader for every mix of fog, lamp and
# flashlight it is drawn under. So the first time a map is played, draw one of each kind
# of surface it holds, with and without each light, behind a cover. Doing all seven at
# start-up made the game take minutes to open.
static func map(game) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var cover := ColorRect.new()
	cover.color = Color(0.025, 0.022, 0.02)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cover)
	var label := Label.new()
	label.text = "PREPARING MAP…"
	label.add_theme_font_size_override("font_size", 32)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cover.add_child(label)
	game.add_child(layer)
	var tree: SceneTree = game.get_tree()
	var choice: int = game.arena_choice
	var stood: Vector3 = game.player.position
	visited[choice] = true
	var lamp := OmniLight3D.new()
	lamp.omni_range = 20.0
	# Or you fall, faster and faster, away from what is being shown to you.
	game.set_physics_process(false)
	await tree.process_frame
	game.arena_root.process_mode = Node.PROCESS_MODE_DISABLED
	# Illuminate the actual spawn deck before collecting isolated material samples.
	game.player.position = game.arena_info.player_spawn
	var facing: Transform3D = game.camera.transform
	var target := Vector3.ZERO
	if game.sky_world:
		target = game.sky_world.home
	game.camera.look_at(target, Vector3.UP)
	game.flashlight.visible = true
	await RenderingServer.frame_post_draw
	game.flashlight.visible = false
	var made: Array = _passing_things(game)
	game._cue_sound("rifle")
	await RenderingServer.frame_post_draw
	game.camera.transform = facing
	# Now, not later: a tracer is gone again within a slow frame.
	_keep(game)
	game.player.position = Vector3(0, 3000, 0)
	var eye: Transform3D = game.camera.global_transform
	var table := Node3D.new()
	game.add_child(table)
	var air: Environment = game.camera.get_environment() if game.camera.environment else game.get_world_3d().environment
	var fog: bool = air != null and air.fog_enabled
	var found: Array = []
	# Fog and a sun that casts shadows each mean different shaders again.
	var sun: DirectionalLight3D = game.arena_key_light
	_gather(game, [fog, sun.visible, sun.shadow_enabled], seen, found)
	for i in found.size():
		var spot := eye.origin - eye.basis.z * 5.0 + eye.basis.x * ((i % 12) - 5.5) * 0.3 + eye.basis.y * ((i / 12 % 9) - 4.0) * 0.3
		_show(table, found[i], spot)
	table.add_child(lamp)
	lamp.global_position = eye.origin - eye.basis.z * 3.0
	for state in 4:
		game.flashlight.visible = state % 2 == 1
		lamp.visible = state >= 2
		for i in 2:
			await tree.process_frame
	_keep(game)
	table.remove_child(lamp)
	table.queue_free()
	for node in made:
		if is_instance_valid(node):
			node.queue_free()
	lamp.free()
	game.flashlight.visible = false
	game._build_arena()
	game.player.position = stood
	game.set_physics_process(true)
	await tree.process_frame
	layer.queue_free()

# Things that are only there once something happens.
static func _passing_things(game) -> Array:
	var made: Array = []
	var before: Array = game.get_children()
	var eye: Transform3D = game.camera.global_transform
	var near := eye.origin - eye.basis.z * 4.0
	var wall := {"position": near, "normal": eye.basis.z, "collider": StaticBody3D.new()}
	game._spawn_tracer_beam(eye.origin, near)
	game._impact_effect(near, false, Vector3.UP, false)
	game._impact_effect(near, true, Vector3.UP, false)
	game._spawn_elimination_burst(near, true)
	game._spawn_double_jump_burst(near)
	game._spawn_rocket_exhaust(near)
	game._spawn_sniper_trail(eye.origin, near)
	game._place_impact_mark(wall, false)
	game._place_impact_mark(wall, true)
	wall.collider.free()
	for node in game.get_children():
		if not before.has(node):
			made.append(node)
	for slot in 2:
		var portal := Portals.art(slot)
		game.add_child(portal)
		made.append(portal)
	var world = game.sky_world
	if world:
		var rng := RandomNumberGenerator.new()
		for biome in Biomes.DATA.size():
			var deck := Node3D.new()
			world.add_child(deck)
			deck.position = world.home + Vector3(0, 20, 0)
			Biomes.dress(world, deck, biome, 0.5, Vector2(5, 5), rng)
		var kinds: Dictionary = {}
		for name in Critters.KINDS:
			var kind: Dictionary = Critters.KINDS[name]
			var key := [kind.rank, Critters.hostile(kind)]
			if not kinds.has(key):
				kinds[key] = true
				var entry: Dictionary = world.critters.spawn(name, near)
				world.splash(entry.node.position, 2.0)
	return made

# The first node found for each way of drawing that has not been drawn yet.
static func _gather(node: Node, air: Array, seen: Dictionary, found: Array) -> void:
	# An empty batch has nothing to draw yet.
	if node is GeometryInstance3D and node.get_viewport() == node.get_tree().root and not (node is MultiMeshInstance3D and not node.multimesh):
		var materials: Array = []
		var mesh: Mesh = null
		var kind := node.get_class()
		if node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
			kind += str(node.multimesh.use_colors, node.multimesh.use_custom_data)
		elif node is MeshInstance3D or node is CPUParticles3D:
			mesh = node.mesh
		if node.material_override:
			materials.append(node.material_override)
		elif mesh:
			for i in mesh.get_surface_count():
				var own: Material = node.get_surface_override_material(i) if node is MeshInstance3D else null
				materials.append(own if own else mesh.surface_get_material(i))
		var fresh := false
		for material in materials:
			var key := [kind, air, _way(material)]
			if not seen.has(key):
				seen[key] = true
				fresh = true
		if fresh or (node is Label3D and not seen.has(["label", air])):
			if node is Label3D:
				seen[["label", air]] = true
			found.append(node)
	for child in node.get_children():
		_gather(child, air, seen, found)

static func _way(material: Material) -> Variant:
	if material is ShaderMaterial:
		return material.shader
	if not material is BaseMaterial3D:
		return null
	var way: Array = []
	for property in material.get_property_list():
		if not property.usage & PROPERTY_USAGE_STORAGE:
			continue
		# Switches and modes pick the shader; colours and amounts do not.
		if property.type == TYPE_BOOL or property.type == TYPE_INT and property.name != "render_priority":
			way.append(material.get(property.name))
		elif property.type == TYPE_OBJECT and property.name.ends_with("texture"):
			way.append(material.get(property.name) != null)
	return way

static func _show(table: Node3D, source: GeometryInstance3D, spot: Vector3) -> void:
	var copy: GeometryInstance3D
	if source is MultiMeshInstance3D:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = source.multimesh.use_colors
		many.use_custom_data = source.multimesh.use_custom_data
		many.mesh = source.multimesh.mesh
		many.instance_count = 1
		many.set_instance_transform(0, Transform3D())
		if many.use_colors:
			many.set_instance_color(0, Color.WHITE)
		copy = MultiMeshInstance3D.new()
		copy.multimesh = many
		copy.material_override = source.material_override
		copy.cast_shadow = source.cast_shadow
	else:
		copy = source.duplicate(0)
		for child in copy.get_children():
			child.free()
	table.add_child(copy)
	var size := maxf(copy.get_aabb().get_longest_axis_size(), 0.01)
	copy.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.25 / size), spot)
	copy.visible = true
	copy.visibility_range_begin = 0.0
	copy.visibility_range_end = 0.0
	copy.custom_aabb = AABB(Vector3.ONE * -0.5 * size, Vector3.ONE * size)
	if copy is CPUParticles3D:
		copy.emitting = true

# One of each kind of thing the sky worlds are built from.
static func _sky_samples(game, near: Vector3, across: Vector3) -> Node3D:
	var sample = SkyBase.new()
	sample.set_process(false)
	sample.game = game
	game.add_child(sample)
	sample.dark = game.ArenaBuilder.palette_material("deck")
	sample.rims = [SkyBase.glow(SkyBase.NEON[0])]
	var slab: StaticBody3D = sample.block(sample, near - across, Vector3.ONE, SkyBase.matte(Color(0.2, 0.2, 0.2)), 0)
	sample.block(sample, near, Vector3.ONE, sample.dark, 0)
	sample.disc(sample, near + across, 0.5, 0.3, sample.rims[0], 0)
	sample.number(slab, 0.5, SkyBase.NEON[0])
	sample.decoration(sample, near + Vector3.UP, sample.box_mesh(Vector3.ONE * 0.5), Lava.material())
	Lava._embers(sample, near - Vector3.UP, Vector3.ONE * 0.2, 8)
	# The far silhouettes, the cloud sea, the moon's ground and the climb's lights.
	var silhouette := Far.batch(sample, Far.box(), Far.material())
	Far.fill(silhouette, [Far.item(near + Vector3.UP * 0.5, Vector3.ONE * 0.4, Color(0.2, 0.2, 0.2))])
	var puff := PlaneMesh.new()
	puff.size = Vector2.ONE
	for world in 2:
		sample.decoration(sample, near - Vector3.UP * 0.5, puff, Air.cloud_material(world))
		Air.sky_material(world)
	var arrays := BoxMesh.new().get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(Color.GRAY)
	arrays[Mesh.ARRAY_COLOR] = colors
	var pebble := ArrayMesh.new()
	pebble.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	sample.decoration(sample, near + across, pebble, Moon.material())
	var way = Climb.new()
	way.set_physics_process(false)
	sample.add_child(way)
	way._beacons([[near - Vector3.UP, 0.3, SkyBase.NEON[0]]])
	sample.decoration(sample, near + Vector3.UP * 0.8, sample.box_mesh(Vector3.ONE * 0.3), Trip.material(SkyBase.NEON[0], SkyBase.NEON[1], 0.2))
	# Creature skin, alone and batched, and the motes.
	var hide := Critters.skin(Color.BLACK, SkyBase.NEON[0], Color.BLACK)
	sample.decoration(sample, near + across * 0.5, Critters.shape("orb"), hide)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Critters.shape("spiky")
	many.instance_count = 1
	many.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.3), near - across * 0.5))
	var batched := MultiMeshInstance3D.new()
	batched.multimesh = many
	batched.material_override = hide
	sample.add_child(batched)
	sample.add_child(Critters.motes())
	# The still pieces of a sky world are drawn in batches (sky/batch.gd).
	var still := Node3D.new()
	sample.add_child(still)
	for material in [sample.glow(Color.GRAY), sample.matte(Color.GRAY), game.ArenaBuilder.palette_material("deck"), Trip.material(SkyBase.NEON[0], SkyBase.NEON[1], 0.2)]:
		for i in 2:
			sample.decoration(still, near + across * (0.2 * i), sample.box_mesh(Vector3.ONE * 0.2), material)
	SkyBase.Batch.merge(still)
	for layer in [Paths, Depths, Space, Wonder]:
		layer.warm(sample, near)
	_arena_samples(game, sample, near)
	return sample

# The foundry in miniature: its molten surfaces and lamps froze a browser for seconds the first
# time they were seen.
static func _arena_samples(game, parent: Node3D, near: Vector3) -> void:
	for arena in [1]:
		var model := Node3D.new()
		parent.add_child(model)
		model.position = near + Vector3(-1.0, -1.0, 0)
		model.scale = Vector3.ONE * 0.02
		game.ArenaBuilder.build_foundry(model)
		Lava.dress(model, arena, game.ArenaBuilder.quake_material("lava"))

static func _keep(node: Node) -> void:
	var found: Array = []
	if node is GeometryInstance3D:
		found.append(node.material_override)
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			found.append(node.mesh.surface_get_material(i))
	if node is CPUParticles3D and node.mesh:
		for i in node.mesh.get_surface_count():
			found.append(node.mesh.surface_get_material(i))
	if node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
		for i in node.multimesh.mesh.get_surface_count():
			found.append(node.multimesh.mesh.surface_get_material(i))
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			found.append(node.get_surface_override_material(i))
	for material in found:
		if material:
			kept[material.get_instance_id()] = material
	for child in node.get_children(true):
		_keep(child)

# The first frame of a big world uploads all of it, and stands still for a second or more. So it is looked at
# from the spots in `sky_world.views()` behind the loading screen, and is ready when you first see it.
static func look(game) -> void:
	var views: Array = game.sky_world.views()
	var layer := CanvasLayer.new()
	layer.layer = 100
	var cover := ColorRect.new()
	cover.color = Color(0.025, 0.022, 0.02)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cover)
	var label := Label.new()
	label.text = "LOADING…"
	label.add_theme_font_size_override("font_size", 32)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cover.add_child(label)
	game.add_child(layer)
	var stood: Transform3D = game.player.transform
	game.set_physics_process(false)
	game.sky_world.set_physics_process(false)
	for view in views:
		game.player.global_position = view[0]
		game.player.rotation.y = view[1]
		for i in 2: await game.get_tree().process_frame
	game.player.transform = stood
	game.player.velocity = Vector3.ZERO
	game.player.reset_physics_interpolation()
	game.sky_world.set_physics_process(true)
	game.set_physics_process(true)
	await game.get_tree().process_frame
	layer.queue_free()
