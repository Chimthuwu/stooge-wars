extends Node3D

# One complete revolution from midday to midday: fifteen minutes, so nightfall
# is an event and a rain window lasts a couple of minutes instead of seconds.
# Rain windows are in fractions of a day.
const DAY_SECONDS := 900.0
const Routes = preload("routes.gd")
const Forecast = preload("res://weather/forecast.gd")
var lamps: Array[OmniLight3D] = []
var downpour: CPUParticles3D
var rain_audio: AudioStreamPlayer
var storm := 0.0
var last_flash := -1
var last_bird := -1

func build(audio: AudioStreamWAV) -> void:
	name = "IslandClimate"
	add_to_group("island_climate")
	downpour = CPUParticles3D.new()
	downpour.emitting = false
	downpour.amount = 1450
	downpour.lifetime = 1.05
	downpour.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	downpour.emission_box_extents = Vector3(18, 8, 18)
	downpour.gravity = Vector3(6, -42, 0)
	var streak := BoxMesh.new()
	streak.size = Vector3(.014, .5, .014)
	var mist := StandardMaterial3D.new()
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.albedo_color = Color(.63, .8, .96, .54)
	streak.material = mist
	downpour.mesh = streak
	add_child(downpour)
	rain_audio = AudioStreamPlayer.new()
	rain_audio.stream = audio
	rain_audio.bus = "Ambient"
	rain_audio.volume_db = -80
	add_child(rain_audio)
	for p in [Vector3(-7,39,183), Vector3(7,39,183), Vector3(0,39,23),
			Vector3(0,42,1), Vector3(-31,38,2), Vector3(31,38,1),
			Vector3(-321,39,37), Vector3(-370,39,19), Vector3(-320,38,64),
			Vector3(420,40,49), Vector3(490,56,543), Vector3(1180,12,190),
			Vector3(-780,61,302), Vector3(570,36,64)]:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color("ffb555")
		lamp.omni_range = 26
		lamp.light_energy = 0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 120
		lamps.append(lamp)
		add_child(lamp)
	var marker := StandardMaterial3D.new()
	marker.emission_enabled = true
	marker.emission = Color("ffb132")
	marker.emission_energy_multiplier = 2
	var mesh := BoxMesh.new()
	mesh.material = marker
	mesh.size = Vector3(.22, .65, .22)
	var transforms: Array[Transform3D] = []
	for route in Routes.ROADS:
		for i in range(1, route.size()):
			var p: Vector3 = route[i]
			var tangent: Vector3 = p - route[i-1]
			var side := tangent.cross(Vector3.UP).normalized()
			for sign_side in [-1,1]:
				transforms.append(Transform3D(Basis.IDENTITY, p + side * sign_side * 6.8 + Vector3.UP * .48))
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = mesh
	batch.multimesh.instance_count = transforms.size()
	for i in transforms.size(): batch.multimesh.set_instance_transform(i, transforms[i])
	batch.visibility_range_end = 360
	add_child(batch)

static func sample(seconds: float) -> Vector3:
	var phase := fposmod(seconds / DAY_SECONDS, 1.0)
	var sun := cos(TAU * phase)
	var day := smoothstep(-.43, .46, sun)
	var twilight := 1.0 - smoothstep(.02, .52, absf(sun))
	var rain := smoothstep(.11,.15,phase) * (1.0 - smoothstep(.195,.225,phase))
	rain += smoothstep(.58,.62,phase) * (1.0 - smoothstep(.68,.72,phase))
	return Vector3(day, twilight, rain)

func update(director) -> void:
	var game = director.game
	var seconds: float = director.time
	# The room's TIME OF DAY and WEATHER (the same two settings as the districts'): DYNAMIC keeps the
	# island's own clock and rain windows, anything else holds the hour or the sky.
	var mp = game.mp
	var sky_seconds := seconds
	if mp.env_time > 0 and mp.env_time < Forecast.HOURS.size():
		sky_seconds = fposmod((Forecast.HOURS[mp.env_time] - 12.0) / 24.0, 1.0) * DAY_SECONDS
	var phase := TAU * sky_seconds / DAY_SECONDS
	var state := sample(sky_seconds)
	storm = sample(seconds).z
	var cloud := 0.0
	var mist := 0.0
	match mp.env_weather:
		1: storm = 0.0
		2:
			storm = 0.0
			cloud = 1.0
		3: storm = 0.55          # rain, not yet thunder (that comes over 0.6)
		4: storm = 1.0
		5:
			storm = 0.0
			mist = 1.0
	var daylight := state.x * (1.0 - .6 * maxf(storm, cloud * .55))
	var env: Environment = game.world_environment.environment
	var sun: DirectionalLight3D = game.arena_key_light
	sun.rotation_degrees = Vector3(-21.0 - 23.0 * absf(cos(phase)), -38.0 + 68.0 * sin(phase), 0)
	sun.light_color = Color("8da9eb").lerp(Color("ffebbf"), state.x).lerp(Color("ff8740"), state.y)
	sun.light_energy = lerpf(.24, 1.83, daylight)
	env.ambient_light_color = Color("8799c3").lerp(Color("9ebfd1"), state.x)
	env.ambient_light_energy = lerpf(.43, .98, daylight)
	env.fog_light_color = Color("182947").lerp(Color("afcfd3"), daylight).lerp(Color("e39a6d"), state.y*.66)
	env.fog_density = .00155 + storm*.003 + cloud*.0012 + mist*.011
	game.arena_sky_material.energy_multiplier = lerpf(.055,.78,daylight)
	for lamp in lamps: lamp.light_energy = (1.0-daylight)*3.4
	var at: Vector3 = game.player.position
	downpour.position = at + Vector3.UP*10
	var sheltered := (absf(at.x)<44 and absf(at.z)<18) or (absf(at.x+369)<12 and absf(at.z-5)<10)
	downpour.emitting = storm > .08 and not sheltered
	downpour.mesh.material.albedo_color.a = .54 * storm
	if storm > .01 and not rain_audio.playing: rain_audio.play()
	if storm <= .01: rain_audio.stop()
	rain_audio.volume_db = linear_to_db(maxf(.0001, storm * (.14 if sheltered else .54)))
	var pulse := fposmod(seconds, 11.0)
	if storm > .6 and pulse < 1.1:
		sun.light_energy += 1.1 * sin(PI*pulse/1.1)
		if last_flash != floori(seconds/11):
			last_flash = floori(seconds/11)
			director.sound("thunder",at+Vector3.UP*30,250)
	if last_bird != floori(seconds/9) and daylight > .5:
		last_bird = floori(seconds/9)
		director.sound("birds",at+Vector3(16*sin(seconds),9,16*cos(seconds)),55)
