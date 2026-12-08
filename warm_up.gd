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

static var kept: Dictionary = {}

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
	for gun in [game.viewmodel_rifle, game.viewmodel_launcher, game.viewmodel_flak, game.viewmodel_sniper, game.viewmodel_laser]:
		gun.visible = true
	game.viewmodel_container.visible = true
	game.flashlight.visible = true
	game._spawn_tracer_beam(eye.origin + forward, near)
	game._impact_effect(near, false)
	game._impact_effect(near + eye.basis.x, true)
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
	var beam: Node3D = game._make_beam()
	game._stretch_beam(beam, near + eye.basis.x * 0.5, near)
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
	beam.queue_free()
	game.landing_marker.visible = false
	game.viewmodel_container.visible = false
	sky.queue_free()
	layer.queue_free()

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

# Deadhall and the foundry in miniature: their surfaces and lamps froze a browser for
# seconds the first time they were seen.
static func _arena_samples(game, parent: Node3D, near: Vector3) -> void:
	for arena in [1, 4]:
		var model := Node3D.new()
		parent.add_child(model)
		model.position = near + Vector3(-1.0 if arena == 1 else 1.0, -1.0, 0)
		model.scale = Vector3.ONE * 0.02
		if arena == 1:
			game.ArenaBuilder.build_foundry(model)
		else:
			game.DeadhallLevel.build(model)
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
	for material in found:
		if material:
			kept[material.get_instance_id()] = material
	for child in node.get_children(true):
		_keep(child)
