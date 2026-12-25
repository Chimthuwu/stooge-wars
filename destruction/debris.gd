extends Node3D
# What is left of a broken prop, in motion: the prop's own geometry, falling over, flung or in
# pieces, with whatever flies out of it. Nothing here collides or is sent over the network.

const Sounds := preload("res://destruction/sounds.gd")
const KEEP := 60            # broken props lying about at once; the oldest goes first
const LIFE := 30.0          # seconds before one shrinks away
const GRAVITY := 18.0

var live: Array = []        # {node, mode, vel, spin, axis, angle, omega, floor, rest, age, still}
var _paints := {}
var _rng := RandomNumberGenerator.new()

func clear() -> void:
	for d: Dictionary in live:
		if is_instance_valid(d.node):
			d.node.queue_free()
	live.clear()
	for child in get_children():
		child.queue_free()

# A thing that goes over about its foot, `high` metres tall, pushed along `dir`.
func topple(node: Node3D, dir: Vector3, power: float, high: float) -> void:
	var axis := Vector3.UP.cross(dir).normalized()
	if axis.length_squared() < 0.5:
		axis = Vector3.RIGHT
	_add({"node": node, "mode": "topple", "axis": axis, "angle": 0.05, "omega": clampf(power / maxf(high, 1.0), 0.4, 5.0),
		"high": maxf(high, 0.8), "vel": dir * minf(power * 0.12, 4.0), "floor": node.position.y})

# A thing thrown clear. Its node sits at its middle; `rest` is how high that middle lies on the ground.
func fling(node: Node3D, vel: Vector3, floor_y: float, rest: float) -> void:
	_add({"node": node, "mode": "fling", "vel": vel, "floor": floor_y, "rest": rest,
		"spin": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(2.0, 9.0)})

func _add(d: Dictionary) -> void:
	d.age = 0.0
	d.still = false
	live.append(d)
	while live.size() > KEEP:
		var old: Dictionary = live.pop_front()
		if is_instance_valid(old.node):
			old.node.queue_free()

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	for i in range(live.size() - 1, -1, -1):
		var d: Dictionary = live[i]
		var node: Node3D = d.node
		if not is_instance_valid(node):
			live.remove_at(i)
			continue
		d.age += dt
		if d.age > LIFE:
			node.scale = Vector3.ONE * maxf(0.001, 1.0 - (d.age - LIFE))
			if d.age > LIFE + 1.0:
				node.queue_free()
				live.remove_at(i)
			continue
		if d.still:
			continue
		if d.mode == "topple":
			d.omega += 1.5 * GRAVITY / d.high * sin(d.angle) * dt
			d.angle += d.omega * dt
			if d.angle >= 1.5:
				d.angle = 1.5
				if d.omega > 1.4:
					d.omega = -d.omega * 0.2
					burst("dust", node.position + Vector3.UP.cross(d.axis) * -d.high * 0.7, Vector3.UP, 0.8)
				else:
					d.still = true
			node.basis = Basis(d.axis, d.angle)
			d.vel = (d.vel as Vector3).move_toward(Vector3.ZERO, 6.0 * dt)
			node.position += d.vel * dt
		else:
			d.vel.y -= GRAVITY * dt
			node.position += d.vel * dt
			var spin: Vector3 = d.spin
			if spin.length_squared() > 0.01:
				node.basis = Basis(spin.normalized(), spin.length() * dt) * node.basis
			var low: float = d.floor + d.rest
			if node.position.y < low and d.vel.y < 0.0:
				node.position.y = low
				d.vel.y *= -0.3
				d.vel.x *= 0.6
				d.vel.z *= 0.6
				d.spin *= 0.55
				if (d.vel as Vector3).length() < 0.8:
					d.still = true

# ---------------------------------------------------------------- what flies out

const FX := {
	# colour, count, size, speed, gravity, life, glow
	"wood": [Color(0.55, 0.38, 0.2), 26, Vector3(0.06, 0.05, 0.34), 7.0, -16.0, 1.2, false],
	"spark": [Color(1.0, 0.78, 0.35), 36, Vector3(0.025, 0.025, 0.2), 10.0, -18.0, 0.55, true],
	"glass": [Color(0.75, 0.92, 1.0, 0.75), 40, Vector3(0.09, 0.012, 0.07), 6.0, -18.0, 1.0, false],
	"leaves": [Color(0.24, 0.45, 0.2), 46, Vector3(0.16, 0.012, 0.11), 4.5, -3.0, 2.2, false],
	"rubbish": [Color(0.78, 0.75, 0.68), 24, Vector3(0.14, 0.02, 0.2), 5.0, -9.0, 1.7, false],
	"cloth": [Color(0.7, 0.3, 0.24), 16, Vector3(0.34, 0.014, 0.28), 4.0, -5.0, 1.9, false],
	"dust": [Color(0.66, 0.6, 0.52, 0.35), 18, Vector3(0.55, 0.55, 0.55), 2.2, 0.4, 1.1, false],
}

func burst(kind: String, at: Vector3, dir: Vector3, strength := 1.0) -> void:
	if not FX.has(kind):
		return
	var spec: Array = FX[kind]
	var bits := CPUParticles3D.new()
	if kind == "dust":
		var puff := QuadMesh.new()
		puff.size = Vector2(spec[2].x, spec[2].y)
		puff.material = _paint(kind, spec)
		bits.mesh = puff
		bits.scale_amount_min = 0.7
		bits.scale_amount_max = 2.6
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color(1, 1, 1, 0))
		bits.color_ramp = fade
	else:
		var chip := BoxMesh.new()
		chip.size = spec[2]
		chip.material = _paint(kind, spec)
		bits.mesh = chip
		bits.angle_min = -180.0
		bits.angle_max = 180.0
		bits.angular_velocity_min = -600.0
		bits.angular_velocity_max = 600.0
		bits.particle_flag_rotate_y = true
		bits.scale_amount_min = 0.5
		bits.scale_amount_max = 1.4
	bits.amount = maxi(4, int(spec[1] * clampf(strength, 0.3, 1.6)))
	bits.lifetime = spec[5]
	bits.one_shot = true
	bits.explosiveness = 0.95
	bits.direction = (dir * 0.7 + Vector3.UP).normalized()
	bits.spread = 62.0
	bits.gravity = Vector3(0, spec[4], 0)
	bits.initial_velocity_min = spec[3] * 0.4
	bits.initial_velocity_max = spec[3] * clampf(strength, 0.6, 1.8)
	bits.position = at
	add_child(bits)
	bits.emitting = true
	get_tree().create_timer(spec[5] + 0.6, false).timeout.connect(bits.queue_free)

func _paint(kind: String, spec: Array) -> StandardMaterial3D:
	if _paints.has(kind):
		return _paints[kind]
	var m := StandardMaterial3D.new()
	m.albedo_color = spec[0]
	m.vertex_color_use_as_albedo = true
	if (spec[0] as Color).a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if spec[6] or kind == "dust":
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if kind == "dust":
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		var round_fade := GradientTexture2D.new()
		round_fade.fill = GradientTexture2D.FILL_RADIAL
		round_fade.fill_from = Vector2(0.5, 0.5)
		round_fade.fill_to = Vector2(1.0, 0.5)
		var ramp := Gradient.new()
		ramp.set_color(0, Color.WHITE)
		ramp.set_color(1, Color(1, 1, 1, 0))
		round_fade.gradient = ramp
		m.albedo_texture = round_fade
	_paints[kind] = m
	return m

# A live wire: it spits for a moment after it comes down.
func sparking(at: Vector3) -> void:
	for wait: float in [0.12, 0.55, 0.8, 1.5]:
		get_tree().create_timer(wait, false).timeout.connect(func():
			burst("spark", at, Vector3.UP, 0.7)
			var flash := OmniLight3D.new()
			flash.light_color = Color(0.6, 0.75, 1.0)
			flash.light_energy = 2.5
			flash.omni_range = 6.0
			flash.position = at
			add_child(flash)
			get_tree().create_timer(0.08, false).timeout.connect(flash.queue_free))

func sound(kind: String, at: Vector3, power: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var voice := AudioStreamPlayer3D.new()
	voice.stream = Sounds.of(kind)
	voice.bus = "SFX"
	voice.unit_size = 9.0
	voice.max_distance = 120.0
	voice.volume_db = linear_to_db(clampf(0.35 + power * 0.025, 0.35, 1.0))
	voice.pitch_scale = _rng.randf_range(0.86, 1.14)
	voice.position = at
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
