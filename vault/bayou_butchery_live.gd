extends "res://vault/live.gd"
# The bayou at night: fog lying on the water, lamps that bloom in it, fireflies, frogs, something
# squealing a long way off and the radio nobody switched off.

var lamps: Array = []          # [light, halo, energy, flicker]
var banks: Array = []
var halo: GradientTexture2D
var flies: CPUParticles3D
var squeal_in := 6.0
var rng := RandomNumberGenerator.new()
var squeals: Array = []
const Supper := preload("res://swarm/supper.gd")
const Forecast := preload("res://weather/forecast.gd")
var hunt: Supper
var hunt_air: Environment
var previous_air: Environment
var pickup_tags := {}
var alarm := 0.0

static func grade() -> Dictionary:
	return {"horizon": Color("56634f"), "sky": Color("070c0b"), "identity": 1.0, "ambient": Color("8ca08a"), "fog": Color("2b382d"),
		"fog_density": 0.019, "sky_mul": 0.55, "exposure": 1.0, "ambient_mul": 0.55, "light_a": Color("a9c0c4"), "light_energy": 0.75,
		"light_rotation": Vector3(-42, 34, 0)}

func setup():
	rng.seed = 6161
	halo = GradientTexture2D.new()
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1, 0.5)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0, 0.16, 0.5, 1])
	halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.09), Color(1, 1, 1, 0)])
	var amber := Color("ffa24a")
	var sodium := Color("ffc56e")
	var sick := Color("a8e06a")
	var red := Color("ff4a28")
	# Last Poopies Standing: floodlights outside, what is left of the tubes inside, the signs.
	for spot: Vector3 in [Vector3(-20, 7, 12), Vector3(20, 7, 12), Vector3(-30, 6, -20), Vector3(34, 6, -8)]:
		lamp(spot, sodium, 20, 2.6)
	lamp(Vector3(-9, 3.6, 1), amber, 12, 1.5, 0.5)
	lamp(Vector3(-11, 3.6, -10), sick, 11, 1.3, 0.2)
	lamp(Vector3(12, 3.5, -12), Color("9fd4d8"), 7, 1.2, 0.7)
	lamp(Vector3(12, 3.4, 2), amber, 8, 1.0, 0.15)
	lamp(Vector3(0, 8.0, 7), Color("ff8a1e"), 14, 2.2, 0.25)
	lamp(Vector3(-31, 14, 31), Color("ff7a14"), 22, 2.6, 0.12)
	lamp(Vector3(-24, 2.6, -4.8), sick, 6, 1.0)
	lamp(Vector3(35, 3.0, 14), amber, 9, 1.2)
	lamp(Vector3(-36, 2.9, -18), red, 9, 1.6, 0.3)
	# The house.
	lamp(Vector3(-67, 4.4, -26), amber, 13, 1.8, 0.08)
	lamp(Vector3(-76, 4.6, -27), sodium, 10, 1.4, 0.05)
	lamp(Vector3(-85, 4.2, -30), red, 7, 1.0)
	# Porkatory: cold tubes that will not hold.
	lamp(Vector3(69, 4.6, -30), sick, 15, 1.9, 0.6)
	lamp(Vector3(84, 4.6, -40), sick, 14, 1.6, 0.35)
	lamp(Vector3(77, 3.4, -53), Color("bfe4ee"), 11, 1.4, 0.2)
	lamp(Vector3(57, 5.0, -37), red, 12, 2.0, 0.1)
	lamp(Vector3(69, 2.6, -61), amber, 8, 1.0)
	# The Gospel, by candle.
	lamp(Vector3(-76, 2.6, 87), amber, 14, 2.0, 0.3)
	lamp(Vector3(-76, 3.6, 72), Color("ff7aa0"), 12, 1.0, 0.1)
	lamp(Vector3(-76, 4.2, 60), sodium, 12, 1.5)
	# The camp, the station, the diner, the tower, the camps on the hill.
	for spot: Vector3 in [Vector3(62, 5.2, 70), Vector3(69, 3.0, 88), Vector3(88, 3.2, 74), Vector3(-39, 3.9, 54), Vector3(31, 3.4, 57)]:
		lamp(spot, amber, 12, 1.7, 0.06)
	lamp(Vector3(28, 14, -46), red, 14, 1.4, 0.0)
	for x in [-30.0, 28.0, -60.0, 60.0]:
		lamp(Vector3(x, 6.0, -102), Color("ff6a1c"), 8, 1.2, 0.5)
	for x in [-38.0, -18.0, 18.0, 38.0]:
		lamp(Vector3(x, 2.5, 75.8), amber, 8, 1.1, 0.1)
	for x in [-105.0, -70.0, 76.0, 105.0]:
		lamp(Vector3(x, 6.5, 40), sodium, 14, 1.3, 0.15 if x < 0 else 0.0)
	_fog_banks()
	if game.settings.effects > 0:
		_fireflies()
	for v in 3:
		squeals.append(_squeal(v))
	_bed(Vector3(0, 3, 58), 0)
	_bed(Vector3(-60, 3, -70), 1)
	_bed(Vector3(70, 3, 40), 2)
	_bed(Vector3(-72, 3, 40), 0)
	_radio(Vector3(-13, 1.4, 3.6))
	eye(Vector3(28.0, 18.4, -59.75), 5.4, Color("b4d24a"), PI)

func lamp(p: Vector3, tint: Color, radius: float, power: float, flicker := 0.0):
	var light := OmniLight3D.new()
	light.light_color = tint
	light.omni_range = radius
	light.light_energy = power * 1.5
	light.omni_attenuation = 0.6
	light.position = p
	light.distance_fade_enabled = true
	light.distance_fade_begin = 46
	light.distance_fade_length = 24
	add_child(light)
	var glow := Sprite3D.new()
	glow.texture = halo
	glow.position = p
	glow.pixel_size = 0.07 + power * 0.022
	glow.modulate = Color(tint, 0.42)
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(glow)
	lamps.append([light, glow, light.light_energy, flicker, rng.randf() * 20.0, tint])

# Low sheets of mist that drift over the water.
func _fog_banks():
	for i in 70:
		var bank := Sprite3D.new()
		bank.texture = halo
		bank.pixel_size = rng.randf_range(0.6, 1.5)
		bank.modulate = Color(0.55, 0.66, 0.54, rng.randf_range(0.10, 0.20))
		bank.scale.y = 0.13
		bank.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		bank.position = Vector3(rng.randf_range(-135, 135), rng.randf_range(0.2, 1.2), rng.randf_range(-130, 130))
		add_child(bank)
		banks.append([bank, bank.position.x, rng.randf() * TAU])

func _fireflies():
	flies = CPUParticles3D.new()
	flies.amount = 50 * game.settings.effects
	flies.lifetime = 7.0
	flies.preprocess = 7.0
	flies.local_coords = false
	flies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flies.emission_box_extents = Vector3(24, 2.2, 24)
	flies.direction = Vector3(1, 0, 0)
	flies.spread = 180
	flies.initial_velocity_min = 0.1
	flies.initial_velocity_max = 0.7
	flies.gravity = Vector3.ZERO
	var dot := SphereMesh.new()
	dot.radius = 0.025
	dot.height = 0.05
	dot.radial_segments = 5
	dot.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.85, 1.0, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(0.85, 1.0, 0.35)
	mat.emission_energy_multiplier = 3.0
	dot.material = mat
	flies.mesh = dot
	flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flies)

func _speaker(stream: AudioStream, at: Vector3, size: float, reach: float, volume: float) -> AudioStreamPlayer3D:
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.position = at
	audio.unit_size = size
	audio.max_distance = reach
	audio.volume_db = volume
	audio.bus = "Ambient"
	add_child(audio)
	return audio

# A six second loop of the night: cicadas, peepers and the odd bullfrog.
func _bed(at: Vector3, seed_value: int):
	var local := RandomNumberGenerator.new()
	local.seed = 900 + seed_value
	var peeps := []
	for i in 16:
		peeps.append([local.randf_range(0.0, 5.7), local.randf_range(2100, 3100), local.randf_range(0.2, 0.55)])
	var croaks := [local.randf_range(0.4, 2.0), local.randf_range(3.2, 5.0)]
	var wave := Supper._wave(6.0, func(t: float) -> float:
		var out := sin(TAU * 4300.0 * t) * sin(TAU * 61.0 * t) * (0.55 + 0.45 * sin(TAU * t / 3.0)) * 0.05
		for p: Array in peeps:
			var u: float = t - p[0]
			if u > 0.0 and u < 0.22:
				out += sin(TAU * p[1] * u * (1.0 + u)) * sin(PI * u / 0.22) * 0.16 * p[2]
		for c: float in croaks:
			var u := t - c
			if u > 0.0 and u < 0.5:
				out += signf(sin(TAU * 96.0 * u)) * sin(PI * u / 0.5) * (0.5 + 0.5 * sin(TAU * 24.0 * u)) * 0.13
		return out)
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = wave.data.size() / 2
	_speaker(wave, at, 22.0, 150.0, -8.0).play()

func _squeal(variant: int) -> AudioStreamWAV:
	var local := RandomNumberGenerator.new()
	local.seed = 40 + variant
	var long := 0.9 + variant * 0.35
	var base := 620.0 + variant * 140.0
	var phase := [0.0]
	return Supper._wave(long, func(t: float) -> float:
		var k := t / long
		var pitch := base * (1.0 + 0.9 * sin(PI * minf(k * 1.7, 1.0))) * (1.0 + 0.05 * sin(TAU * 31.0 * t))
		phase[0] += TAU * pitch / 16000.0
		var v: float = sin(phase[0]) + 0.5 * sin(phase[0] * 2.0) + 0.35 * sin(phase[0] * 3.01) + local.randf_range(-0.6, 0.6) * (0.4 + k)
		return v * 0.34 * sin(PI * pow(k, 0.6)))

# W-HOG, all pork all night: a waltz on a bad speaker, through static.
func _radio(at: Vector3):
	var local := RandomNumberGenerator.new()
	local.seed = 1959
	var tune := [220, 262, 330, 196, 247, 294, 175, 220, 262, 165, 208, 247]
	var wave := Supper._wave(tune.size() * 0.9, func(t: float) -> float:
		var beat := fposmod(t, 0.9)
		var note: float = tune[int(t / 0.9) % tune.size()]
		var out := sin(TAU * note * (t + 0.0016 * sin(TAU * 5.0 * t))) * exp(-beat * 2.4) * 0.4
		if beat > 0.3:
			out += sin(TAU * note * 1.5 * t) * exp(-fposmod(beat, 0.3) * 9.0) * 0.14
		return signf(out) * sqrt(absf(out)) * 0.35 + local.randf_range(-0.035, 0.035))
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = wave.data.size() / 2
	_speaker(wave, at, 4.0, 38.0, -10.0).play()

# Matches can reuse a built arena. Keep this dressing outside its collision,
# baked paths and ordinary weather, and hand the camera back on stop.
func set_hunt(on: bool) -> void:
	if on:
		if hunt and hunt.visible:
			return
		if not hunt:
			hunt = Supper.new()
			hunt.name = "Supper"
			add_child(hunt)
			hunt.build(halo, false)
		hunt.visible = true
		game.map_pickups_replaced.connect(_fit_map_labels)
		_fit_map_labels()
		previous_air = game.camera.environment
		hunt_air = game.world_environment.environment.duplicate()
		hunt_air.ambient_light_color = Color("79929b")
		hunt_air.ambient_light_energy = 0.66
		hunt_air.fog_light_color = Color("304147")
		hunt_air.fog_sky_affect = 0.32
		hunt_air.fog_density = 0.026
		hunt_air.adjustment_saturation = 0.76
		hunt_air.adjustment_contrast = 1.07
		_hunt_weather()
		_tint_lamps()
	elif hunt and hunt.visible:
		hunt.visible = false
		game.map_pickups_replaced.disconnect(_fit_map_labels)
		for tag in pickup_tags:
			if is_instance_valid(tag):
				var saved: Array = pickup_tags[tag]
				tag.pixel_size = saved[0]
				tag.position.y = saved[1]
				tag.modulate = saved[2]
		pickup_tags.clear()
		game.camera.environment = previous_air
		hunt_air = null
		alarm = 0.0
		hunt.tick(0.0, 0, false)
		for entry: Array in lamps:
			entry[0].light_color = entry[5]
			entry[0].light_energy = entry[2]
			entry[1].modulate = Color(entry[5], 0.42)

# The first physics ticks and player-count changes replace the whole set.
# Rally guns are added separately by the armoury after this signal.
func _fit_map_labels() -> void:
	pickup_tags.clear()
	# Near the rally, several labels cross the same sight line. Keep
	# the coloured pedestals and bring their text closer to the guns.
	for pickup in game.pickup_nodes:
		for tag in pickup.get_children():
			if tag is Label3D:
				pickup_tags[tag] = [tag.pixel_size, tag.position.y, tag.modulate]
				tag.pixel_size *= 0.68
				tag.position.y -= 0.22
				tag.modulate = tag.modulate.lerp(Color("ffe1bb"), 0.62)

func _tint_lamps() -> void:
	for entry: Array in lamps:
		var tint: Color = entry[5].lerp(Color("ff481d"), 0.38 + alarm * 0.58)
		entry[0].light_color = tint
		entry[1].modulate = Color(tint, 0.42)

func _hunt_weather() -> void:
	var air := previous_air if game.mp.env_weather == Forecast.SHADOW else hunt_air
	if game.camera.environment != air:
		game.camera.environment = air

func _process(delta):
	super(delta)
	var hunting := hunt != null and hunt.visible
	var last_alarm := alarm
	if hunting:
		_hunt_weather()
		if game.game_state == "playing":
			var inv = game.invasion
			hunt.tick(delta, inv.wave if inv.phase == "fight" else 0, inv.stampede())
			alarm = hunt.alarm
		if last_alarm != alarm:
			_tint_lamps()
	for entry: Array in lamps:
		if entry[3] > 0.0 or alarm > 0.0 or last_alarm > 0.0:
			var t: float = elapsed + entry[4]
			var dip: float = 1.0 - entry[3] * maxf(0.0, sin(t * 13.0) * sin(t * 3.7) * sin(t * 0.9) * 3.0)
			entry[0].light_energy = entry[2] * clampf(dip, 0.08, 1.0) * (1.0 + alarm * 0.58)
			entry[1].modulate.a = (0.42 + alarm * 0.31) * clampf(dip, 0.1, 1.0)
	for bank: Array in banks:
		bank[0].position.x = bank[1] + sin(elapsed * 0.07 + bank[2]) * 9.0
	var camera := get_viewport().get_camera_3d()
	if camera and flies:
		flies.global_position = camera.global_position + Vector3(0, -0.2, 0)
	squeal_in -= delta
	if squeal_in <= 0.0 and camera:
		squeal_in = rng.randf_range(9.0, 24.0)
		var away := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 70.0)
		var voice := _speaker(squeals[rng.randi() % squeals.size()], camera.global_position + Vector3(away.x, 1.0, away.y), 16.0, 130.0, -7.0)
		voice.pitch_scale = rng.randf_range(0.7, 1.15)
		voice.finished.connect(voice.queue_free)
		voice.play()

func light_probe() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.65, 22))
