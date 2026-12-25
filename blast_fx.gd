extends Node3D
# An explosion you can believe in: a white-hot flash, a ball of fire that churns outward and cools from
# yellow to a smoky dark red, a column of smoke that rolls up and hangs, sparks and bits thrown out,
# dust rushing along the ground, a moment of orange light on everything near, and a scorch left behind.
# Picture only: no collision, no damage (the caller does that). Used by the Grenadier (extras.gd _blast).
#   BlastFx.spawn(parent, where, size)   size 1.0 is a fireball about 3.5 m across at its widest (the Grenadier uses 1.3).

const SHADER := preload("res://blast_fx.gdshader")
const LIFE := 3.4
const SCORCH_LIFE := 14.0

var age := 0.0
var size := 1.0
var parts: Array = []        # {node, mat, delay, life, from, to, grow, drift, rise}
var light: OmniLight3D
static var _quad: QuadMesh

static func spawn(parent: Node, at: Vector3, blast_size := 1.0) -> Node3D:
	var fx: Node3D = (load("res://blast_fx.gd") as GDScript).new()
	fx.name = "BlastFx"
	fx.set("size", blast_size)
	parent.add_child(fx)
	fx.global_position = at
	fx.call("_build")
	return fx

func _part(kind: int, offset: Vector3, from: float, to: float, life: float, delay: float, drift: Vector3, opacity := 1.0, flat := false) -> void:
	if _quad == null:
		_quad = QuadMesh.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _quad
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 8.0 * size
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("seed", randf() * 10.0)
	mat.set_shader_parameter("opacity", opacity)
	mat.set_shader_parameter("billboard", not flat)
	mat.set_shader_parameter("lift", 0.0 if flat else 0.45)
	# Fire draws over its own smoke; the flash over everything.
	mat.render_priority = {0: 3, 1: 2, 2: 0, 3: -1, 4: -2}[kind]
	mesh.material_override = mat
	mesh.position = offset
	if flat:
		mesh.rotation.x = -PI * 0.5
	mesh.scale = Vector3.ONE * from * size
	mesh.visible = delay <= 0.0
	add_child(mesh)
	parts.append({"node": mesh, "mat": mat, "delay": delay, "life": life, "from": from, "to": to, "drift": drift, "kind": kind})

func _build() -> void:
	var ground := _ground()
	var floor_y: float = ground.y if ground != Vector3.INF else -INF
	var low := -INF if floor_y == -INF else floor_y - global_position.y
	# The flash: one burst, larger than the fire and gone almost at once.
	_part(0, Vector3.UP * 1.0 * size, 2.0, 3.6, 0.12, 0.0, Vector3.ZERO)   # high enough that the floor does not cut it
	# The fireball: several lumps that bloom outward and a little up, each on its own timing.
	for i in 8:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.2, 1.0), randf_range(-1, 1)).normalized()
		var at := dir * randf_range(0.2, 0.8) * size
		at.y = maxf(at.y, low + 0.6 * size)
		_part(1, at, randf_range(0.8, 1.3), randf_range(2.2, 3.2), randf_range(0.55, 0.95), randf_range(0.0, 0.07),
			(dir * randf_range(1.2, 3.0) + Vector3.UP * 1.2) * size)
	# The smoke: born inside the fire, rolling up and out, slow to go.
	for i in 9:
		var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 1.0), randf_range(-1, 1)).normalized()
		var at := dir * randf_range(0.3, 1.0) * size
		at.y = maxf(at.y, low + 0.9 * size)
		_part(2, at, randf_range(1.4, 2.0), randf_range(3.6, 5.2), randf_range(2.2, 3.2), randf_range(0.06, 0.3),
			(dir * randf_range(0.5, 1.4) + Vector3.UP * randf_range(1.4, 2.6)) * size, randf_range(0.55, 0.85))
	if floor_y != -INF and low > -2.5 * size:
		var foot := Vector3(0, low + 0.05, 0)
		# Dust thrown out along the ground, and the scorch it leaves.
		_part(3, foot, 1.0, 9.0, 0.6, 0.02, Vector3.ZERO, 0.8, true)
		var scorch := Node3D.new()
		scorch.name = "BlastScorch"
		get_parent().add_child(scorch)
		scorch.global_position = global_position + foot + Vector3.UP * 0.02
		var mesh := MeshInstance3D.new()
		mesh.mesh = _quad
		mesh.rotation.x = -PI * 0.5
		mesh.scale = Vector3.ONE * 3.2 * size
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("kind", 4)
		mat.set_shader_parameter("seed", randf() * 10.0)
		mat.set_shader_parameter("billboard", false)
		mat.render_priority = -2
		mesh.material_override = mat
		scorch.add_child(mesh)
		var fade := scorch.create_tween()
		fade.tween_interval(SCORCH_LIFE * 0.75)
		fade.tween_method(func(v: float): mat.set_shader_parameter("age", v), 0.0, 1.0, SCORCH_LIFE * 0.25)
		fade.tween_callback(scorch.queue_free)
	_sparks()
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.6, 0.28)
	light.omni_range = 9.0 * size
	light.light_energy = 7.0
	light.shadow_enabled = false
	light.position = Vector3.UP * 0.8 * size
	add_child(light)

# Hot streaks that arc and fall, and dark bits of whatever was there.
func _sparks() -> void:
	for spec in [[56, Vector3(0.02, 0.02, 0.17), true, 0.75], [10, Vector3(0.07, 0.05, 0.06), false, 1.3]]:
		var burst := CPUParticles3D.new()
		burst.one_shot = true
		burst.explosiveness = 0.95
		burst.amount = spec[0]
		burst.lifetime = spec[3]
		burst.direction = Vector3.UP
		burst.spread = 85.0
		burst.initial_velocity_min = 9.0 * size if spec[2] else 5.0 * size
		burst.initial_velocity_max = 22.0 * size if spec[2] else 11.0 * size
		burst.gravity = Vector3(0, -16.0, 0)
		burst.particle_flag_align_y = spec[2]
		burst.angular_velocity_min = 0.0 if spec[2] else -400.0
		burst.angular_velocity_max = 0.0 if spec[2] else 400.0
		burst.scale_amount_min = 0.6
		burst.scale_amount_max = 1.3
		var box := BoxMesh.new()
		box.size = Vector3(spec[1].x, spec[1].z, spec[1].y) if spec[2] else spec[1]
		var mat := StandardMaterial3D.new()
		if spec[2]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(1.0, 0.7, 0.3)
			var ramp := Gradient.new()
			ramp.set_color(0, Color(1.0, 0.72, 0.3))
			ramp.set_color(1, Color(0.85, 0.22, 0.04, 0.0))
			burst.color_ramp = ramp
			mat.vertex_color_use_as_albedo = true
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD   # hot streaks glow, never a solid stick
		else:
			mat.albedo_color = Color(0.08, 0.07, 0.065)
			mat.roughness = 0.9
		box.material = mat
		burst.mesh = box
		burst.position = Vector3.UP * 0.4 * size
		add_child(burst)
		burst.emitting = true

# What is under the blast, if anything close: the dust and the scorch lie on it.
func _ground() -> Vector3:
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position - Vector3.UP * 3.0 * size, 1)
	var hit := space.intersect_ray(ray)
	return hit.position if not hit.is_empty() else Vector3.INF

func _process(delta: float) -> void:
	age += delta
	for part: Dictionary in parts:
		var t: float = age - part.delay
		var node: MeshInstance3D = part.node
		if t < 0.0:
			continue
		var k := clampf(t / part.life, 0.0, 1.0)
		node.visible = k < 1.0
		if not node.visible:
			continue
		# Fast out, slow to settle: an explosion spends most of its growth in the first instant.
		var grow := 1.0 - pow(1.0 - k, 3.0)
		node.scale = Vector3.ONE * lerpf(part.from, part.to, grow) * size
		node.position += part.drift * delta * (1.0 - k * 0.8)
		var mat: ShaderMaterial = part.mat
		mat.set_shader_parameter("age", k)
		if part.kind == 2:
			mat.set_shader_parameter("glow", clampf(1.0 - age / 0.9, 0.0, 1.0))
	if light:
		light.light_energy = 7.0 * pow(clampf(1.0 - age / 0.45, 0.0, 1.0), 2.0)
	if age > LIFE:
		queue_free()
