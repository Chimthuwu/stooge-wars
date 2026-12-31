extends RefCounted
# The two energy guns. PULSE RIFLE (slot 4, pickup kind "laser"): quick amber pulses that fly and
# flash. HELLION BEAM CANNON (slot 21, kind "beam"): one held crimson beam that bites on a fixed
# clock, run on heat instead of ammunition. game.gd owns selection and pickups; the rest is here.

const PULSE := 4
const CANNON := 21

const PULSE_WAIT := 0.11       # nine a second
const PULSE_DAMAGE := 11       # about the rifle's 100 a second, but it has to fly there
const PULSE_SPEED := 150.0
const PULSE_REACH := 170.0
const AMBER := Color(1.0, 0.6, 0.1)

const BEAM_TICK := 0.1
const BEAM_DAMAGE := 12        # 120 a second
const BEAM_REACH := 48.0
const BEAM_HEAT_TIME := 3.6    # seconds of fire from cold to overheat
const BEAM_COOL := 0.55        # heat lost per second off the trigger
const BEAM_READY := 0.35       # an overheated cannon fires again below this
const OVERLOAD_TIME := 0.8     # alternate fire: a short fat beam, then the full cool-down
const OVERLOAD_DAMAGE := 17
const OVERLOAD_HEAT := 0.3     # only from a cannon at least this cool
const CRIMSON := Color(1.0, 0.07, 0.36)

# On the wire, as "fx" codes: a pulse, the beam, the overload.
const WIRE_PULSE := 5
const WIRE_BEAM := 8
const WIRE_OVERLOAD := 9

const ENVELOPE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
uniform float length_m = 1.0;
void vertex() {
	float along = (VERTEX.y + 0.5) * length_m;
	float ripple = sin(along * 7.0 - TIME * 38.0) * 0.22 + sin(along * 17.0 + TIME * 23.0) * 0.12;
	VERTEX.xz *= (1.0 + ripple) * mix(0.18, 1.0, smoothstep(0.0, 2.5, along));
}
void fragment() {
	float along = UV.y * length_m;
	float bands = 0.55 + 0.45 * sin(along * 5.0 - TIME * 30.0 + sin(UV.x * 18.85 + TIME * 9.0) * 2.0);
	float rim = pow(abs(dot(NORMAL, VIEW)), 1.6);
	ALBEDO = tint;
	ALPHA = clamp(0.2 + rim * 0.35 + 0.45 * bands * rim, 0.0, 0.85);
}
"""

var game
var pulses: Array = []
var heat := 0.0
var overheated := false
var overload_left := 0.0
var firing := false            # the beam is out this frame
var hits := 0                  # beam bites so far, for the tests
var forced := false            # tests hold the trigger with this: there is no mouse to capture
var glow := {}                 # slot -> the emissive material on its viewmodel
var _bank := 0.0
var _wait := 0.0
var _share := 0.0
var _flash := 0.0              # the pulse rifle's emissive kick, fading
var _spin := 0.0
var _beam: Node3D
var _hum: AudioStreamPlayer
var _remote := {}              # sender -> {node, at, way, from, dir, left, wide}

func setup(owner) -> void:
	game = owner

# The glowing parts of a viewmodel: kept so firing can brighten them.
func material(slot: int) -> StandardMaterial3D:
	if not glow.has(slot):
		var m := StandardMaterial3D.new()
		var colour := AMBER if slot == PULSE else CRIMSON
		m.albedo_color = colour.darkened(0.72)
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = 0.8
		m.set_meta("own_glow", true)
		glow[slot] = m
	return glow[slot]

func reset() -> void:
	for p in pulses:
		if is_instance_valid(p.node):
			p.node.queue_free()
	pulses.clear()
	for data in _remote.values():
		if is_instance_valid(data.node):
			data.node.queue_free()
	_remote.clear()
	heat = 0.0
	overheated = false
	overload_left = 0.0
	_bank = 0.0
	firing = false
	_stop()

# ---------------------------------------------------------------- firing

func fire_pulse() -> void:
	if game.switch_state != game.SwitchState.NONE or _wait > 0.0 or not (game.owned[PULSE] or game.warming):
		return
	_wait = PULSE_WAIT * game._fire_rate()
	game._share_shot(WIRE_PULSE)
	game._play_cue("pulse")
	game._trigger_weapon_recoil(PULSE)
	_flash = 1.0
	game._spend(PULSE)
	var eye: Transform3D = game.camera.global_transform
	var muzzle := _muzzle(PULSE)
	# Aim from the eye, fly from the muzzle.
	var target := _cast(eye.origin, eye.origin - eye.basis.z * PULSE_REACH, game.own_rids())
	var aim: Vector3 = eye.origin - eye.basis.z * PULSE_REACH if target.is_empty() else target.position
	if eye.origin.distance_to(aim) < 1.6:
		muzzle = eye.origin
	_launch(muzzle, (aim - muzzle).normalized(), true)

# Alternate fire on the cannon.
func overload() -> void:
	if overheated or overload_left > 0.0 or heat > OVERLOAD_HEAT or game.switch_state != game.SwitchState.NONE or not game.owned[CANNON]:
		return
	overload_left = OVERLOAD_TIME
	_bank = BEAM_TICK
	game._play_cue("overload")

# ---------------------------------------------------------------- every frame

func update(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	_flash = maxf(0.0, _flash - delta * 7.0)
	_step_pulses(delta)
	var playing: bool = game.game_state == "playing"
	var holding: bool = forced or (Input.is_action_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	var held: bool = playing and game.selected_weapon == CANNON and game.owned[CANNON] and game.switch_state == game.SwitchState.NONE \
		and not game.driving and not game.riding.driver_controls() and not game.laid_low()
	if not held:
		overload_left = 0.0
	tick_beam(delta, held and (holding or overload_left > 0.0))
	_step_remote(delta)
	_animate(delta)

# The beam's clock and heat. Damage follows time, never frames.
func tick_beam(delta: float, wanted: bool) -> void:
	var was := firing
	firing = wanted and not overheated
	var wide := overload_left > 0.0
	if firing:
		if not was:
			_bank = BEAM_TICK   # the first bite is at once
		var step := minf(delta, overload_left) if wide else delta
		_bank += step
		var tick: float = BEAM_TICK * game._fire_rate()
		while _bank >= tick - 0.00001:
			_bank -= tick
			_bite(OVERLOAD_DAMAGE if wide else BEAM_DAMAGE)
		if wide:
			overload_left -= step
			if overload_left <= 0.00001:
				overload_left = 0.0
				heat = 1.0
		else:
			heat = minf(1.0, heat + delta / BEAM_HEAT_TIME)
		if heat >= 1.0:
			heat = 1.0
			overheated = true
			firing = false
			game._feedback("OVERHEATED", 1.0, 2)
			game._play_cue("overheat")
	else:
		heat = maxf(0.0, heat - BEAM_COOL * delta)
		if overheated and heat <= BEAM_READY:
			overheated = false
	if firing:
		_show_beam(wide, delta)
	else:
		_stop()

func _bite(amount: int) -> void:
	var eye: Transform3D = game.camera.global_transform
	var hit := _cast(eye.origin, eye.origin - eye.basis.z * BEAM_REACH, game.own_rids())
	hits += 1
	if hit.is_empty():
		return
	var at: Vector3 = hit.position
	if game.sky_world and is_instance_valid(game.sky_world):
		game.sky_world.splash(at, 1.0)
	if game._is_enemy(hit.collider):
		game._damage_enemy(hit.collider, amount, at, true)
		game._trigger_hitmarker()

func _stop() -> void:
	if is_instance_valid(_beam):
		_beam.visible = false
		(_beam.get_node("Sparks") as CPUParticles3D).emitting = false
	if is_instance_valid(_hum) and _hum.playing:
		_hum.stop()

func _show_beam(wide: bool, delta: float) -> void:
	if not is_instance_valid(_beam):
		_beam = _make_beam()
	_beam.visible = true
	var eye: Transform3D = game.camera.global_transform
	var hit := _cast(eye.origin, eye.origin - eye.basis.z * BEAM_REACH, game.own_rids())
	var end: Vector3 = eye.origin - eye.basis.z * BEAM_REACH if hit.is_empty() else hit.position
	_stretch(_beam, _muzzle(CANNON), end, 1.9 if wide else 1.0, not hit.is_empty())
	if not is_instance_valid(_hum):
		_hum = AudioStreamPlayer.new()
		_hum.bus = "SFX"
		_hum.stream = beam_sound()
		game.add_child(_hum)
	_hum.volume_db = linear_to_db(0.5 if wide else 0.34)
	_hum.pitch_scale = (0.8 if wide else 1.0) + 0.25 * heat
	if not _hum.playing:
		_hum.play()
	_share -= delta
	if _share <= 0.0:
		_share = 0.12
		game._share_shot(WIRE_OVERLOAD if wide else WIRE_BEAM)
	game.viewmodel_recoil_pos = Vector3(randf_range(-0.004, 0.004), randf_range(-0.004, 0.004), 0.02 if wide else 0.012)

func _animate(delta: float) -> void:
	var pulse: StandardMaterial3D = material(PULSE)
	var charge: float = game.laser_charge
	pulse.emission_energy_multiplier = 0.8 + 3.0 * _flash + 3.0 * charge
	var cannon: StandardMaterial3D = material(CANNON)
	cannon.emission_energy_multiplier = 0.7 + 2.6 * heat + (1.6 + sin(Time.get_ticks_msec() * 0.03) * 0.6 if firing else 0.0)
	cannon.emission = CRIMSON.lerp(Color(1.0, 0.5, 0.15), heat * heat)
	_spin = move_toward(_spin, 22.0 if firing else 0.0, delta * (60.0 if firing else 18.0))
	var model: Node3D = game.viewmodel_cannon
	if is_instance_valid(model):
		var rotor := model.get_node_or_null("Rotor") as Node3D
		if rotor:
			rotor.rotate_z(_spin * delta)

# ---------------------------------------------------------------- pulses

func _launch(from: Vector3, way: Vector3, mine: bool) -> void:
	var node := Node3D.new()
	node.name = "EnergyPulse"
	for spec in [[0.055, 1.3, Color(1.0, 0.92, 0.65, 1.0)], [0.15, 2.1, Color(AMBER, 0.5)]]:
		var mesh := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = spec[0]
		ball.height = spec[0] * 2.0
		ball.radial_segments = 8
		ball.rings = 4
		mesh.mesh = ball
		mesh.scale = Vector3(1, 1, spec[1] / (spec[0] * 2.0))
		mesh.material_override = _additive(spec[2])
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mesh)
	var halo: MeshInstance3D = game._sprite_quad(node, "glow", Vector2.ONE * 0.95)
	(halo.material_override as StandardMaterial3D).albedo_color = Color(AMBER, 0.8)
	game.add_child(node)
	node.global_position = from
	node.look_at(from + way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
	pulses.append({"node": node, "way": way, "left": PULSE_REACH, "mine": mine})

func _step_pulses(delta: float) -> void:
	for i in range(pulses.size() - 1, -1, -1):
		var p: Dictionary = pulses[i]
		if not is_instance_valid(p.node) or game.game_state == "title":
			pulses.remove_at(i)
			continue
		var from: Vector3 = p.node.global_position
		var step := minf(PULSE_SPEED * delta, p.left)
		var to: Vector3 = from + p.way * step
		var hit := _cast(from, to, game.own_rids() if p.mine else [])
		if hit.is_empty():
			p.node.global_position = to
			p.left -= step
			if p.left > 0.01:
				continue
		else:
			flash(hit.position, hit.get("normal", Vector3.UP), AMBER)
			if p.mine:
				if game.sky_world and is_instance_valid(game.sky_world):
					game.sky_world.splash(hit.position, 1.0)
				if game._is_enemy(hit.collider):
					game._damage_enemy(hit.collider, PULSE_DAMAGE, hit.position, true)
					game._trigger_hitmarker()
		p.node.queue_free()
		pulses.remove_at(i)

# The burst where energy lands.
func flash(at: Vector3, normal: Vector3, colour: Color) -> void:
	game._spawn_impact_sparks(at, normal, false)
	var quad: MeshInstance3D = game._sprite_quad(game, "glow", Vector2.ONE * 1.1)
	quad.name = "ImpactEffect"
	(quad.material_override as StandardMaterial3D).albedo_color = Color(colour, 0.95)
	quad.global_position = at + normal * 0.12
	var fade: Tween = quad.create_tween()
	fade.tween_property(quad, "scale", Vector3.ONE * 0.2, 0.14)
	fade.tween_callback(quad.queue_free)

# ---------------------------------------------------------------- other players

func remote_pulse(from: Vector3, forward: Vector3) -> void:
	game._play_cue_3d("pulse", from)
	_launch(from + forward * 0.8, forward, false)

func remote_beam(sender: int, from: Vector3, forward: Vector3, wide: bool) -> void:
	if not _remote.has(sender):
		_remote[sender] = {"node": _make_beam(), "at": from, "way": forward}
	var data: Dictionary = _remote[sender]
	if randf() < 0.4:
		game._play_cue_3d("beam", from)
	data.from = from
	data.dir = forward
	data.wide = wide
	data.left = 0.3

func _step_remote(delta: float) -> void:
	for id in _remote.keys():
		var data: Dictionary = _remote[id]
		data.left -= delta
		if data.left <= 0.0 or game.game_state == "title" or not is_instance_valid(data.node):
			if is_instance_valid(data.node):
				data.node.queue_free()
			_remote.erase(id)
			continue
		data.at = data.at.lerp(data.from, minf(1.0, delta * 18.0))
		data.way = data.way.lerp(data.dir, minf(1.0, delta * 18.0)).normalized()
		var start: Vector3 = data.at + data.way * 0.8
		var hit := _cast(start, start + data.way * BEAM_REACH, [])
		data.node.visible = true
		_stretch(data.node, start, start + data.way * BEAM_REACH if hit.is_empty() else hit.position, 2.4 if data.wide else 1.0, not hit.is_empty())

# warm_up.gd: draw a beam, a pulse and its flash once, so the first real ones do not stall.
func warm(from: Vector3, to: Vector3) -> void:
	var beam := _make_beam()
	_stretch(beam, from, to, 1.0, true)
	_launch(from, from.direction_to(to), false)
	flash(to, Vector3.UP, AMBER)
	beam.create_tween().tween_callback(beam.queue_free).set_delay(2.0)

# ---------------------------------------------------------------- pieces

func _cast(from: Vector3, to: Vector3, skip: Array) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = skip
	return game.get_world_3d().direct_space_state.intersect_ray(query)

func _muzzle(slot: int) -> Vector3:
	var model: Node3D = game.viewmodel_laser if slot == PULSE else game.viewmodel_cannon
	if is_instance_valid(model):
		var marker := model.get_node_or_null("EnergyMuzzle") as Node3D
		if marker:
			return marker.global_position
	var eye: Transform3D = game.camera.global_transform
	return eye.origin + eye.basis * Vector3(0.2, -0.19, -0.75)

func _additive(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = colour
	return m

# A white-hot core, a rippling envelope, two crackling strands, and sparks and light at the far end.
func _make_beam() -> Node3D:
	var beam := Node3D.new()
	beam.name = "HellionBeam"
	for spec in [["Core", 0.016], ["Envelope", 0.13]]:
		var mesh := MeshInstance3D.new()
		mesh.name = spec[0]
		var tube := CylinderMesh.new()
		tube.top_radius = spec[1]
		tube.bottom_radius = spec[1]
		tube.height = 1.0
		tube.radial_segments = 10
		tube.rings = 24 if spec[0] == "Envelope" else 1
		tube.cap_top = false
		tube.cap_bottom = false
		mesh.mesh = tube
		if spec[0] == "Core":
			mesh.material_override = _additive(Color(1.0, 0.5, 0.66, 1.0))
		else:
			var shader := Shader.new()
			shader.code = ENVELOPE
			var m := ShaderMaterial.new()
			m.shader = shader
			m.set_shader_parameter("tint", CRIMSON)
			mesh.material_override = m
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.add_child(mesh)
	var arcs := MeshInstance3D.new()
	arcs.name = "Arcs"
	arcs.mesh = ImmediateMesh.new()
	arcs.material_override = _additive(Color(1.0, 0.45, 0.75, 0.85))
	arcs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.add_child(arcs)
	var end := Node3D.new()
	end.name = "End"
	beam.add_child(end)
	var halo: MeshInstance3D = game._sprite_quad(end, "glow", Vector2.ONE * 0.9)
	(halo.material_override as StandardMaterial3D).albedo_color = Color(CRIMSON, 0.95)
	var light := OmniLight3D.new()
	light.light_color = CRIMSON
	light.light_energy = 2.4
	light.omni_range = 5.5
	end.add_child(light)
	var sparks := CPUParticles3D.new()
	sparks.name = "Sparks"
	var chip := BoxMesh.new()
	chip.size = Vector3(0.03, 0.03, 0.03)
	chip.material = _additive(Color(1.0, 0.55, 0.7, 1.0))
	sparks.mesh = chip
	sparks.amount = 36
	sparks.lifetime = 0.3
	sparks.local_coords = false
	sparks.spread = 180.0
	sparks.initial_velocity_min = 2.0
	sparks.initial_velocity_max = 6.0
	sparks.gravity = Vector3(0, -12, 0)
	sparks.emitting = false
	beam.add_child(sparks)
	game.add_child(beam)
	return beam

func _stretch(beam: Node3D, from: Vector3, to: Vector3, width: float, struck: bool) -> void:
	var length := maxf(0.1, from.distance_to(to))
	var along := (to - from).normalized()
	beam.global_position = from
	beam.look_at(from + along, Vector3.UP if absf(along.y) < 0.98 else Vector3.RIGHT)
	var throb := width * (1.0 + 0.14 * sin(Time.get_ticks_msec() * 0.05))
	for name in ["Core", "Envelope"]:
		var mesh: MeshInstance3D = beam.get_node(name)
		mesh.position = Vector3(0, 0, -length * 0.5)
		mesh.basis = Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(Vector3(throb, length, throb))
	((beam.get_node("Envelope") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("length_m", length)
	var arcs: ImmediateMesh = (beam.get_node("Arcs") as MeshInstance3D).mesh
	arcs.clear_surfaces()
	var steps := clampi(int(length * 2.5), 4, 60)
	for strand in 2:
		arcs.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		var turn := Time.get_ticks_msec() * 0.02 + strand * PI
		for i in steps + 1:
			var t := float(i) / steps
			var r := (0.085 * width + randf_range(-0.035, 0.045)) * sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0))
			var a := turn + t * length * 2.1
			arcs.surface_add_vertex(Vector3(cos(a) * r, sin(a) * r, -length * t))
		arcs.surface_end()
	var end: Node3D = beam.get_node("End")
	end.position = Vector3(0, 0, -length + 0.12)
	end.scale = Vector3.ONE * (throb if struck else 0.4)
	var sparks: CPUParticles3D = beam.get_node("Sparks")
	sparks.position = end.position
	sparks.direction = Vector3(0, 0, 1)
	sparks.emitting = struck

# A low electrical roar that loops cleanly: whole cycles of every partial in half a second.
static func beam_sound() -> AudioStreamWAV:
	const RATE := 22050
	var count := RATE / 2
	var data := PackedByteArray()
	data.resize(count * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 9
	var rough := 0.0
	for i in count:
		var t := float(i) / RATE
		rough = lerpf(rough, noise.randf_range(-1.0, 1.0), 0.35)
		var buzz := sin(TAU * 62.0 * t) * 0.6 + sin(TAU * 186.0 * t + sin(TAU * 30.0 * t) * 3.0) * 0.4 + sin(TAU * 1480.0 * t) * 0.09 * (0.5 + 0.5 * sin(TAU * 46.0 * t))
		var sample := tanh((buzz + rough * 0.45) * (0.85 + 0.15 * sin(TAU * 12.0 * t)) * 1.5)
		data.encode_s16(i * 2, int(sample * 13000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream
