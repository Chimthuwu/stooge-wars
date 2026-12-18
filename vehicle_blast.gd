extends RefCounted
## A vehicle going up: fireball, shockwave, flying panels and a burning smoke column. Local and
## cosmetic (the damage is arena_riding.gd's). Lives beside the vehicle, so hiding the wreck or
## bringing it back does not cut it off.

const MAX_ACTIVE := 6
const LIFE := 7.0
const GROUP := "vehicle_blasts"

static func burst(vehicle: Node3D, bike: bool) -> void:
	if not vehicle.is_inside_tree() or vehicle.get_tree().get_nodes_in_group(GROUP).size() >= MAX_ACTIVE:
		return
	var root := Node3D.new()
	root.name = "VehicleBlast"
	root.add_to_group(GROUP)
	vehicle.get_parent().add_child(root)
	root.global_position = vehicle.global_position + Vector3.UP * 0.6
	var k := 0.7 if bike else 1.0

	var fire := _cloud(root, 70, 0.9, _paint(true), [Color(1, 0.95, 0.7), Color(1, 0.5, 0.08), Color(0.6, 0.1, 0.0, 0.7), Color(0.1, 0.0, 0.0, 0.0)])
	fire.spread = 180.0
	fire.initial_velocity_min = 3.0 * k
	fire.initial_velocity_max = 13.0 * k
	fire.damping_min = 9.0
	fire.damping_max = 14.0
	fire.scale_amount_min = 1.2 * k
	fire.scale_amount_max = 3.2 * k

	var embers := _cloud(root, 90, 1.8, _paint(true), [Color(1, 0.9, 0.5), Color(1, 0.4, 0.05), Color(0.5, 0.05, 0.0, 0.0)])
	embers.spread = 120.0
	embers.initial_velocity_min = 8.0
	embers.initial_velocity_max = 24.0 * k
	embers.gravity = Vector3(0, -16, 0)
	embers.scale_amount_min = 0.06
	embers.scale_amount_max = 0.18

	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.09, 0.08, 0.08)
	iron.metallic = 0.6
	iron.roughness = 0.45
	var panel := BoxMesh.new()
	panel.size = Vector3(0.7, 0.12, 0.45)
	panel.material = iron
	var parts := CPUParticles3D.new()
	parts.mesh = panel
	parts.amount = 18 if not bike else 10
	parts.lifetime = 2.6
	parts.one_shot = true
	parts.explosiveness = 1.0
	parts.direction = Vector3.UP
	parts.spread = 75.0
	parts.initial_velocity_min = 7.0
	parts.initial_velocity_max = 17.0 * k
	parts.gravity = Vector3(0, -18, 0)
	parts.particle_flag_rotate_y = true
	parts.angle_min = -180.0
	parts.angle_max = 180.0
	parts.angular_velocity_min = -600.0
	parts.angular_velocity_max = 600.0
	parts.scale_amount_min = 0.5 * k
	parts.scale_amount_max = 1.6 * k
	root.add_child(parts)
	parts.emitting = true

	# What keeps burning where it blew.
	var smoke := _cloud(root, 50, 3.5, _paint(false), [Color(0.08, 0.07, 0.07, 0.85), Color(0.16, 0.14, 0.13, 0.55), Color(0.25, 0.23, 0.22, 0.0)])
	smoke.one_shot = false
	smoke.explosiveness = 0.0
	smoke.spread = 16.0
	smoke.initial_velocity_min = 1.5
	smoke.initial_velocity_max = 3.5
	smoke.gravity = Vector3(0, 1.2, 0)
	smoke.scale_amount_min = 1.0 * k
	smoke.scale_amount_max = 2.6 * k
	var flames := _cloud(root, 30, 0.7, _paint(true), [Color(1, 0.8, 0.3), Color(1, 0.3, 0.02, 0.8), Color(0.3, 0.0, 0.0, 0.0)])
	flames.one_shot = false
	flames.explosiveness = 0.0
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flames.emission_box_extents = Vector3(0.9, 0.1, 1.5) * k
	flames.spread = 12.0
	flames.initial_velocity_min = 1.0
	flames.initial_velocity_max = 2.8
	flames.gravity = Vector3(0, 2, 0)
	flames.scale_amount_min = 0.3
	flames.scale_amount_max = 0.9

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.0
	var wave := _paint(true)
	wave.vertex_color_use_as_albedo = false
	wave.albedo_color = Color(1.0, 0.7, 0.35, 0.75)
	torus.material = wave
	ring.mesh = torus
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 16.0
	light.omni_range = 28.0 * k
	light.position.y = 1.5
	root.add_child(light)

	var tween := root.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(11.0, 3.0, 11.0) * k, 0.45).from(Vector3.ONE * 0.5)
	tween.tween_property(wave, "albedo_color:a", 0.0, 0.45)
	tween.tween_property(light, "light_energy", 2.0, 0.9)
	tween.tween_property(light, "light_energy", 0.0, 4.0).set_delay(0.9)
	tween.tween_callback(func() -> void:
		smoke.emitting = false
		flames.emitting = false).set_delay(3.5)
	tween.tween_callback(root.queue_free).set_delay(LIFE)

static func _paint(glowing: bool) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	if glowing:
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return paint

static func _cloud(root: Node3D, amount: int, life: float, paint: Material, colors: Array) -> CPUParticles3D:
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 8
	puff.rings = 4
	puff.material = paint
	var cloud := CPUParticles3D.new()
	cloud.mesh = puff
	cloud.amount = amount
	cloud.lifetime = life
	cloud.one_shot = true
	cloud.explosiveness = 1.0
	cloud.direction = Vector3.UP
	cloud.gravity = Vector3.ZERO
	var fade := Gradient.new()
	var stops := PackedFloat32Array()
	for i in colors.size():
		stops.append(float(i) / (colors.size() - 1))
	fade.offsets = stops
	fade.colors = PackedColorArray(colors)
	cloud.color_ramp = fade
	root.add_child(cloud)
	cloud.emitting = true
	return cloud
