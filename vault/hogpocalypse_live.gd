extends "res://vault/fogbound_live.gd"
# The merged world's life: the town keeps everything Fogbound had - the ferry schedule, the lamps,
# the people - and the south adds its own. The city hums its one working sign; the causeway breathes
# mist off the water; the butchery's fryer sign still buzzes, though nobody answers it.

var city_screens: Array[Label3D] = []
var sign_wait := 0.0
var swamp_mist: CPUParticles3D

static func grade() -> Dictionary:
	# Same contract as fogbound's grade: a colder, wetter read, the far swamp swallowed by haze.
	return {"panorama": "res://vault/fogbound_sky.png", "sky": Color("0b1a24"), "horizon": Color("6f8291"),
		"identity": 1.0, "ambient": Color("8a94a6"), "fog": Color("31454c"), "fog_density": 0.012,
		"sky_mul": 0.52, "exposure": 0.86, "ambient_mul": 0.36, "light_a": Color("aeb9c8"), "light_energy": 0.4}

# CPU particles supply their own vertex colour. A soft alpha texture and
# gravity set per emitter keep the mist low and let the embers rise.
func _plume(size: Vector2) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = halo
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.billboard_keep_scale = true
	quad.material = mat
	return quad

func _city() -> void:
	# The few signs that still draw power, and the fires nobody came back to put out.
	var words := [
		["LIQUOR", Vector3(-66, 4.1, -196.28), Color("ff5a3c")],
		["PAWN", Vector3(12.5, 4.1, -196.28), Color("ffd23c")],
		["DINER", Vector3(-13.5, 4.1, -196.28), Color("8dff4a")],
		["MOTEL", Vector3(52.5, 4.1, -236.28), Color("2fe6ff")],
	]
	for w: Array in words:
		var board: Label3D = Label3D.new()
		board.text = w[0]
		board.font_size = 96
		board.pixel_size = 0.012
		board.modulate = w[2]
		board.outline_size = 18
		board.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		board.position = w[1]
		board.visibility_range_end = 90.0
		add_child(board)
		city_screens.append(board)
	for f in [Vector3(-20, 0.6, -196), Vector3(40, 0.6, -248), Vector3(8, 0.6, -528)]:
		var fire := OmniLight3D.new()
		fire.light_color = Color("ff7a2a")
		fire.light_energy = 2.4
		fire.omni_range = 16.0
		fire.position = f + Vector3(0, 1.6, 0)
		add_child(fire)
		if game.settings.effects == 0: continue
		var glow := CPUParticles3D.new()
		glow.amount = 14
		glow.lifetime = 1.1
		glow.emitting = true
		glow.mesh = _plume(Vector2(0.9, 1.8))
		glow.gravity = Vector3.ZERO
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
	swamp_mist.gravity = Vector3.ZERO
	swamp_mist.mesh = _plume(Vector2(1.7, 0.32))
	swamp_mist.color = Color(0.55, 0.68, 0.71, 0.18)
	add_child(swamp_mist)

func _ready() -> void:
	super._ready()
	preload("res://vault/hog_county.gd").railway(self,game)
	_survivors()
	_holdouts()
	_city()
	if game.settings.effects > 0:
		_mist()
		_stacks()

# The last people in the county (vault/hog_places.gd holdouts): round the fire, on the gate, asleep on
# their feet. Added after the others, so nobody's number changes.
func _holdouts() -> void:
	var crowd = get_node("MistLakeCivilians")
	var rng := RandomNumberGenerator.new()
	rng.seed = 90211
	var places = preload("res://vault/kickflip_places.gd")
	var fire := Vector3(310, 0.1, -330)
	for i in 5:
		var a := i * 1.25
		var at := fire + Vector3(cos(a) * 3.9, 0, sin(a) * 3.9)
		places.person(null, crowd, rng, ["talk", "smoke", "idle"][i % 3], at, atan2(at.x - fire.x, at.z - fire.z))
	for side in [-1, 1]:
		var guard = crowd.add("idle", places.face(rng, false, false), Vector3(310 + side * 5.2, 0.1, -350), PI)
		guard.set_meta("watch", true)
		guard.parts.gun.visible = true

# Something is still being burned.
func _stacks() -> void:
	for at in [Vector3(-319.5, 40, -551), Vector3(-300.5, 32, -551)]:
		var smoke := CPUParticles3D.new()
		smoke.amount = 26
		smoke.lifetime = 9.0
		smoke.preprocess = 9.0
		smoke.mesh = _plume(Vector2(1.0, 1.0))
		smoke.direction = Vector3(0.4, 1, 0.1)
		smoke.spread = 9.0
		smoke.gravity = Vector3(0.35, 0.05, 0)
		smoke.initial_velocity_min = 2.4
		smoke.initial_velocity_max = 3.8
		smoke.scale_amount_min = 4.0
		smoke.scale_amount_max = 9.0
		smoke.color = Color(0.10, 0.075, 0.07, 0.42)
		smoke.position = at
		add_child(smoke)

# Reuse Fogbound's crowd and its stable person numbers for room sync.
# The two debug settings affect the whole local session. Keep room rosters identical.
func _survivors() -> void:
	var crowd = get_node("MistLakeCivilians")
	var rng := RandomNumberGenerator.new()
	rng.seed = 59713
	var places = preload("res://vault/kickflip_places.gd")
	var density := 1.0
	var armed := 0.5
	if not game.mp.connected():
		density = clampf(ProjectSettings.get_setting("debug/hogpocalypse/civilian_density",1.0),0,1)
		armed = clampf(ProjectSettings.get_setting("debug/hogpocalypse/guard_ratio",0.5),0,1)
	for side in [-1,1]:
		for row in [[36,-224],[92,-265],[183,9],[282,9],[413,-90],[310,-284],[210,-504],[410,172],[210,-384],[310,-504],[210,172]]:
			var at := Vector3(row[0]*side,0.1,row[1])
			if rng.randf() > density: continue
			var lookout = crowd.add("idle",places.face(rng,false,false),at,0)
			if rng.randf() < armed or (armed>0 and row[0]==36):
				lookout.set_meta("watch",true)
				lookout.parts.gun.visible = true
			if row[0] == 36 or row[0] == 92:
				places.person(null,crowd,rng,"smoke",at+Vector3(3*side,0,0),PI)
			elif row[1] == 9:
				places.person(null,crowd,rng,"walk",at,0,{"b":at+Vector3(49*side,0,0),"speed":1.35})
			else:
				places.person(null,crowd,rng,"work",at+Vector3(4,0,0),PI)

func _process(delta: float) -> void:
	super._process(delta)
	# Label3D rebuilds its geometry on modulate changes. Stutter at
	# neon-starter speed and leave signs outside the haze alone.
	sign_wait -= delta
	if sign_wait > 0.0: return
	sign_wait = 0.08
	var t := Time.get_ticks_msec() / 1000.0
	for i in city_screens.size():
		# Each sign flickers on its own beat, and one of them is dying.
		var board := city_screens[i]
		if game.camera.global_position.distance_squared_to(board.global_position) > 90.0 * 90.0: continue
		var seedf := float(i) * 2.399
		var flick := 0.75 + 0.25 * sin(t * (2.0 + 0.37 * i) + seedf)
		if i == 2 and fmod(t + seedf, 4.0) > 3.4:
			flick *= 0.15
		board.modulate.a = snappedf(flick, 0.05)
