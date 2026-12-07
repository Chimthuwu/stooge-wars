extends RefCounted
# A browser builds a shader the first time something is drawn with it, which can take
# seconds, and Godot throws it away again once nothing uses it. So at start-up fire
# everything once behind a loading screen and hold on to every material that appeared.

const SECONDS := 1.6
const SkyBase = preload("res://sky/base.gd")
const Lava = preload("res://lava.gd")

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
	for gun in [game.viewmodel_rifle, game.viewmodel_launcher, game.viewmodel_flak]:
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
	wall.collider.free()
	var sky := _sky_samples(game, near, eye.basis.x)

	var until := Time.get_ticks_msec() + int(SECONDS * 1000.0)
	var frames := 0
	# A stalled first frame can use up all the time, so ask for frames as well.
	while Time.get_ticks_msec() < until or frames < 45:
		frames += 1
		_keep(game)
		await game.get_tree().process_frame

	game.flashlight.visible = false
	game.viewmodel_rifle.visible = true
	game.viewmodel_launcher.visible = false
	game.viewmodel_flak.visible = false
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
	return sample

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
