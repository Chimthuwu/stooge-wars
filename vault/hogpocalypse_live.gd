extends "res://vault/fogbound_live.gd"
# The merged world's life: the town keeps everything Fogbound had - the ferry schedule, the lamps,
# the people - and the south adds its own. The city hums its one working sign; the causeway breathes
# mist off the water; the butchery's fryer sign still buzzes, though nobody answers it.

var city_screens: Array = []
var swamp_mist: CPUParticles3D

static func grade() -> Dictionary:
	# Same contract as fogbound's grade: a colder, wetter read, the far swamp swallowed by haze.
	return {"panorama": "res://vault/fogbound_sky.png", "sky": Color("0b1a24"), "horizon": Color("6f8291"),
		"identity": 1.0, "ambient": Color("8a94a6"), "fog": Color("31454c"), "fog_density": 0.019,
		"sky_mul": 0.52, "exposure": 0.86, "ambient_mul": 0.36, "light_a": Color("aeb9c8"), "light_energy": 0.4}

func _city() -> void:
	# The few signs that still draw power, and the fires nobody came back to put out.
	var words := [
		["LIQUOR", Vector3(-62, 3.4, -215.4), Color("ff5a3c")],
		["PAWN", Vector3(14, 3.2, -215.4), Color("ffd23c")],
		["DINER", Vector3(-46, 3.4, -255.4), Color("8dff4a")],
		["MOTEL", Vector3(58, 3.2, -255.4), Color("2fe6ff")],
	]
	for w: Array in words:
		var board: Label3D = Label3D.new()
		board.text = w[0]
		board.font_size = 96
		board.modulate = w[2]
		board.outline_size = 18
		board.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		board.position = w[1]
		add_child(board)
		city_screens.append(board)
	for f in [Vector3(-20, 0.6, -196), Vector3(40, 0.6, -248), Vector3(8, 0.6, -528)]:
		var fire := OmniLight3D.new()
		fire.light_color = Color("ff7a2a")
		fire.light_energy = 2.4
		fire.omni_range = 16.0
		fire.position = f + Vector3(0, 1.6, 0)
		add_child(fire)
		var glow := CPUParticles3D.new()
		glow.amount = 14
		glow.lifetime = 1.1
		glow.emitting = true
		glow.mesh = QuadMesh.new()
		glow.mesh.size = Vector2(0.5, 0.5)
		glow.direction = Vector3.UP
		glow.initial_velocity_min = 1.4
		glow.initial_velocity_max = 2.6
		glow.color = Color(1.0, 0.45, 0.15, 0.6)
		glow.position = f
		add_child(glow)

func _mist() -> void:
	swamp_mist = CPUParticles3D.new()
	swamp_mist.amount = 60
	swamp_mist.lifetime = 7.0
	swamp_mist.preprocess = 6.0
	swamp_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	swamp_mist.emission_box_extents = Vector3(120, 1.0, 60)
	swamp_mist.position = Vector3(0, -0.6, -380)
	swamp_mist.direction = Vector3(0, 0.2, 0)
	swamp_mist.initial_velocity_min = 0.2
	swamp_mist.initial_velocity_max = 0.7
	swamp_mist.scale_amount_min = 14.0
	swamp_mist.scale_amount_max = 26.0
	swamp_mist.mesh = QuadMesh.new()
	swamp_mist.mesh.size = Vector2(1, 1)
	swamp_mist.color = Color(0.65, 0.72, 0.68, 0.06)
	add_child(swamp_mist)

func _ready() -> void:
	super._ready()
	_city()
	_mist()

func _process(delta: float) -> void:
	super._process(delta)
	var t := Time.get_ticks_msec() / 1000.0
	for i in city_screens.size():
		# Each sign flickers on its own beat, and one of them is dying.
		var seedf := float(i) * 2.399
		var flick := 0.75 + 0.25 * sin(t * (2.0 + 0.37 * i) + seedf)
		if i == 2 and fmod(t + seedf, 4.0) > 3.4:
			flick *= 0.15
		(city_screens[i] as Label3D).modulate.a = flick
