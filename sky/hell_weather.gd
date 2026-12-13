extends Node
# The storm over Crawling Out of Hell, and everything heard in it. One controller, one tick:
#   - a slow storm swell (calm, building, violent) that decides how often it strikes;
#   - lightning of four kinds, each lighting the world for real (the key light swings to the bolt's side,
#     ambient and fog lift) so that architecture and creatures are shown, not just the screen whitened:
#       "far"   cloud-glow, no bolt, the thunder a long time after
#       "bolt"  a branching bolt on the horizon
#       "near"  a bolt close by, thunder almost at once, everything lit hard
#       "rare"  the big one: called for by the campaign at a boss, two bolts and a long white-out
#   - thunder delayed by distance (sound is slow here), played from the bolt's direction;
#   - ash, embers and a thin blood-dark rain on three small particle emitters that ride with the player;
#   - the bed: a drone and wind that swell with the storm and with a fight, and scattered events
#     (screams, chains, collapses, calls, something dragged) at random, from places you cannot see.
# Cost: a few dozen floats per frame, three particle nodes, one bolt mesh built per strike. No scene
# searches, no per-frame allocation outside a strike.

const Audio = preload("res://sky/hell_audio.gd")

enum Profile { UNDERCRYPT, HELL_REVEAL, OPEN_HELL, ASCENT }
var last_sound := ""
var crypt_cues := 0
var profile := Profile.UNDERCRYPT

var world
var game
var age := 0.0
var storm := 0.5               # 0 calm .. 1 violent
var flash := 0.0               # how much light the sky is giving this frame
var flash_dir := Vector3(0.3, -0.8, 0.5)   # the way the light travels
var flash_tint := Color(0.72, 0.8, 1.0)
var next_strike := 6.0
var next_event := 18.0
var strikes := 0
var pulses: Array = []         # [time, height] of the flickers of a strike in progress
var pulse_clock := 0.0
var thunder: Array = []        # [time left, name, variant, volume_db, position or Vector3.INF]
var bolts: Array = []          # [mesh node, time left]
var ash: CPUParticles3D
var embers: CPUParticles3D
var rain: CPUParticles3D
var drone: AudioStreamPlayer
var wind: AudioStreamPlayer
var voices: Array[AudioStreamPlayer3D] = []
var voice_at := 0
var bolt_material: StandardMaterial3D
var combat := 0.0              # 0 quiet .. 1 a fight is on (smoothed)
var base_key_energy := 0.9
var base_key_colour := Color.WHITE
var base_key_rotation := Vector3.ZERO
var has_base := false
var last_strike_kind := ""

func setup(owner_world) -> void:
	world = owner_world
	game = world.game
	name = "HellWeather"
	world.add_child(self)
	bolt_material = StandardMaterial3D.new()
	bolt_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt_material.albedo_color = Color(0.85, 0.9, 1.0)
	bolt_material.emission_enabled = true
	bolt_material.emission = Color(0.7, 0.8, 1.0)
	bolt_material.emission_energy_multiplier = 3.0
	bolt_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	bolt_material.disable_fog = true
	bolt_material.no_depth_test = false
	ash = _emitter(260, Color(0.32, 0.3, 0.3, 0.7), 0.05, Vector3(0, -0.6, 0), 3.0, 9.0, 0.6)
	embers = _emitter(70, Color(0.4, 1.0, 0.8, 0.8), 0.05, Vector3(0, 1.2, 0), 2.5, 6.0, 0.4)
	embers.mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain = _rain()
	var dust := _emitter(24, Color(0.50,0.52,0.44,0.23),0.025,Vector3(0.06,-0.09,0),2.6,0.65,0.03)
	dust.position = world.level.at(-4,2.9,-30)
	dust.initial_velocity_min = 0.035
	dust.initial_velocity_max = 0.16
	drone = _loop("drone", -17.0)
	wind = _loop("wind", -22.0)
	for i in 6:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = "Ambient"
		voice.max_distance = 700.0
		voice.unit_size = 22.0
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(voice)
		voices.append(voice)
	set_profile(Profile.UNDERCRYPT)

func set_profile(next: Profile) -> void:
	profile = next
	var exposed := next != Profile.UNDERCRYPT
	for emitter in [ash, embers, rain]:
		emitter.visible = exposed
		emitter.emitting = exposed
	wind.volume_db = -24 if exposed else -65
	next_strike = 12
	next_event = 3.5


func _emitter(amount: int, colour: Color, size: float, gravity: Vector3, life: float, spread: float, wobble: float) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	node.amount = maxi(8, int(amount * game_effects()))
	node.lifetime = life * 2.0
	node.local_coords = false
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	node.emission_box_extents = Vector3(spread * 3.0, spread * 1.6, spread * 3.0)
	node.gravity = gravity
	node.direction = Vector3(1, 0, 0.3)
	node.spread = 40.0
	node.initial_velocity_min = 0.5
	node.initial_velocity_max = 2.0 + wobble * 4.0
	node.angle_max = 360.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = colour
	material.disable_fog = false
	quad.material = material
	node.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_aabb = AABB(Vector3(-200, -100, -200), Vector3(400, 200, 400))
	node.emitting = true
	add_child(node)
	return node

func _rain() -> CPUParticles3D:
	var node := _emitter(420, Color(0.3, 0.34, 0.5, 0.45), 0.02, Vector3(1.5, -32.0, 0.6), 0.8, 12.0, 0.0)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.012, 0.55, 0.012)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.4, 0.44, 0.62, 0.4)
	streak.material = material
	node.mesh = streak
	node.initial_velocity_min = 0.0
	node.initial_velocity_max = 0.0
	node.spread = 0.0
	node.emission_box_extents = Vector3(34, 18, 34)
	node.lifetime = 1.1
	return node

func _loop(sound: String, db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = Audio.get_sound(sound)
	player.volume_db = db
	player.bus = "Ambient"
	add_child(player)
	return player

# ---------------------------------------------------------------- the strikes

# kind: far, bolt, near, rare. `from` is a direction (horizontal) the bolt lies in; random when zero.
func strike(kind: String, from: Vector3 = Vector3.ZERO) -> void:
	if profile == Profile.UNDERCRYPT or not is_instance_valid(game.player):
		return
	strikes += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.SEED if "SEED" in world else 1, strikes])
	var player_at: Vector3 = game.player.global_position
	var angle := rng.randf() * TAU if from == Vector3.ZERO else atan2(from.z, from.x)
	var distance: float = {"far": rng.randf_range(900.0, 2200.0), "bolt": rng.randf_range(260.0, 700.0), "near": rng.randf_range(60.0, 140.0), "rare": rng.randf_range(160.0, 320.0)}[kind]
	var at := player_at + Vector3(cos(angle) * distance, 0, sin(angle) * distance)
	last_strike_kind = kind
	# The light comes from the bolt's side, from above.
	flash_dir = (player_at - at - Vector3(0, 200.0, 0)).normalized() if kind != "far" else Vector3(cos(angle + PI), -0.5, sin(angle + PI)).normalized()
	flash_tint = Color(0.66, 0.74, 1.0).lerp(Color(0.72, 0.55, 1.0), rng.randf() * 0.6)
	var peak: float = {"far": 0.35, "bolt": 0.7, "near": 1.0, "rare": 1.5}[kind]
	pulses.clear()
	var t := 0.0
	for i in rng.randi_range(2, 4 if kind != "rare" else 6):
		pulses.append([t, peak * rng.randf_range(0.55, 1.0) * (1.0 if i == 0 else 0.7)])
		t += rng.randf_range(0.05, 0.16)
	pulse_clock = 0.0
	if kind != "far" and game.settings.hell_flashes > 0:
		_make_bolt(at, player_at, kind == "near", rng)
		if kind == "rare":
			_make_bolt(at + Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)), player_at, false, rng)
	# Sound is slow: the further the bolt, the longer the wait.
	var delay: float = clampf(distance / 330.0, 0.25, 6.5)
	var sound: String = {"far": "thunder_far", "bolt": "thunder_roll", "near": "thunder_crack", "rare": "thunder_crack"}[kind]
	thunder.append([delay, sound, rng.randi_range(0, 2), {"far": -14.0, "bolt": -8.0, "near": -1.0, "rare": 2.0}[kind], Vector3(at.x, player_at.y + 30.0, at.z)])
	if kind == "rare":
		thunder.append([delay + 1.4, "thunder_roll", rng.randi_range(0, 2), -3.0, Vector3(at.x, player_at.y + 30.0, at.z)])

func _make_bolt(at: Vector3, player_at: Vector3, thick: bool, rng: RandomNumberGenerator) -> void:
	var top := Vector3(at.x, player_at.y + 700.0, at.z)
	var bottom := Vector3(at.x + rng.randf_range(-30, 30), player_at.y - 60.0, at.z + rng.randf_range(-30, 30))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var side := (top - player_at).cross(Vector3.UP).normalized()
	var width := 1.6 if not thick else 0.7
	var branch_list: Array = [[top, bottom, width, 0]]
	var depth_guard := 0
	while not branch_list.is_empty() and depth_guard < 40:
		depth_guard += 1
		var branch: Array = branch_list.pop_back()
		var a: Vector3 = branch[0]
		var b: Vector3 = branch[1]
		var w: float = branch[2]
		var steps := 14 if branch[3] == 0 else 7
		var last := a
		for i in range(1, steps + 1):
			var u := float(i) / steps
			var p := a.lerp(b, u) + side * rng.randf_range(-1.0, 1.0) * (a.distance_to(b) * 0.035) + Vector3(0, 0, 0)
			if i == steps:
				p = b
			# a ribbon, facing the player
			var face := (player_at - (last + p) * 0.5).normalized()
			var across := (p - last).cross(face).normalized() * w * (1.0 - u * 0.3)
			points.append_array([last - across, last + across, p + across, last - across, p + across, p - across])
			for k in 6:
				normals.append(face)
			if branch[3] < 2 and rng.randf() < 0.14:
				var out := p + Vector3(rng.randf_range(-1, 1), -rng.randf_range(0.2, 0.7), rng.randf_range(-1, 1)).normalized() * a.distance_to(b) * rng.randf_range(0.12, 0.3)
				branch_list.append([p, out, w * 0.5, branch[3] + 1])
			last = p
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = bolt_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-4000, -4000, -4000), Vector3(8000, 8000, 8000))
	node.top_level = true
	add_child(node)
	bolts.append([node, 0.55])

# ---------------------------------------------------------------- the tick

func tick(delta: float) -> void:
	if not is_instance_valid(game.player) or game.camera == null:
		return
	age += delta
	var player_at: Vector3 = game.player.global_position
	var sheltered: bool = world.level.indoors(player_at)
	if profile == Profile.UNDERCRYPT:
		if not drone.playing:
			drone.play()
		next_event -= delta
		if next_event <= 0:
			var cue: String = ["water","whisper","skitter","drag","footfall","whisper","breath","heartbeat","skitter","groan"][crypt_cues % 10]
			var angle := crypt_cues * 2.39
			sound_at(cue, player_at + Vector3(cos(angle)*8,3,sin(angle)*8), -22,crypt_cues%3)
			crypt_cues += 1
			next_event = 4 + (crypt_cues * 7 % 9)
		return
	ash.visible = not sheltered
	embers.visible = not sheltered
	rain.visible = not sheltered
	ash.emitting = not sheltered
	embers.emitting = not sheltered
	_follow(player_at)
	var fighting := 0.0
	if world.critters and not world.critters.alive.is_empty():
		fighting = 1.0 if not world.critters.boss.is_empty() else 0.6
	combat = lerpf(combat, fighting, minf(1.0, delta * 0.6))
	# The swell: a slow wave with a slower one under it, so no two stretches are alike.
	storm = clampf(0.5 + 0.32 * sin(age * 0.021) + 0.22 * sin(age * 0.0073 + 1.7) + combat * 0.25, 0.1, 1.0)
	next_strike -= delta * lerpf(0.4, 1.8, storm)
	if next_strike <= 0.0 and game.game_state == "playing":
		var roll := randf()
		var kind := "far" if roll < 0.52 else ("bolt" if roll < 0.88 else "near")
		strike(kind)
		next_strike = randf_range(5.0, 22.0)
	_flicker(delta)
	_thunder(delta, player_at)
	_bolts(delta)
	if not sheltered or profile == Profile.HELL_REVEAL:
		_apply_light()
	_ambience(delta, player_at, sheltered)
	# Weather particles follow the storm.
	# CPU particles have no density dial: the rain comes and goes with the storm, in whole spells.
	if sheltered:
		rain.emitting = false
	elif storm > 0.62 and not rain.emitting:
		rain.emitting = true
	elif storm < 0.45 and rain.emitting:
		rain.emitting = false
	var gust := Vector3(1.2 + sin(age * 0.31) * 1.2, 0, 0.5 + cos(age * 0.23) * 0.8) * (0.6 + storm)
	ash.gravity = Vector3(gust.x, -0.5, gust.z)
	embers.gravity = Vector3(gust.x * 0.7, 1.0, gust.z * 0.7)

func _follow(player_at: Vector3) -> void:
	ash.global_position = player_at + Vector3(0, 6, 0)
	embers.global_position = player_at + Vector3(0, 0, 0)
	rain.global_position = player_at + Vector3(0, 14, 0)

func _flicker(delta: float) -> void:
	pulse_clock += delta
	var level := 0.0
	for pulse in pulses:
		var since: float = pulse_clock - pulse[0]
		if since >= 0.0:
			level = maxf(level, pulse[1] * exp(-since * 9.0))
	# A slow afterglow in the cloud, longer than the strike itself.
	flash = maxf(level, flash - delta * 0.9) if level > flash else maxf(level, flash - delta * 2.2)

func _thunder(delta: float, player_at: Vector3) -> void:
	for i in range(thunder.size() - 1, -1, -1):
		thunder[i][0] -= delta
		if thunder[i][0] <= 0.0:
			var item: Array = thunder[i]
			thunder.remove_at(i)
			_play(item[1], item[2], item[3], item[4])

func _play(sound: String, variant: int, db: float, at: Vector3) -> void:
	last_sound = sound
	var player := voices[voice_at]
	voice_at = (voice_at + 1) % voices.size()
	player.stop()
	player.stream = Audio.get_sound(sound, variant)
	player.volume_db = db
	player.pitch_scale = randf_range(0.9, 1.1)
	if at == Vector3.INF:
		at = game.player.global_position
	player.global_position = at
	player.play()

# A sound from nowhere in particular, for the creatures too (hell_beasts voices): `at` is its place.
func sound_at(sound: String, at: Vector3, db: float = -4.0, variant: int = 0) -> void:
	if not is_inside_tree():
		return
	_play(sound, variant, db, at)

func _bolts(delta: float) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		bolts[i][1] -= delta
		var node: MeshInstance3D = bolts[i][0]
		if bolts[i][1] <= 0.0:
			node.queue_free()
			bolts.remove_at(i)
		else:
			# Flickers with the strike, then fades.
			var life: float = bolts[i][1]
			bolt_material.albedo_color.a = 1.0
			bolt_material.emission_energy_multiplier = 3.0 * game.settings.hell_flashes * clampf(life * 3.0, 0.0, 1.0) * (0.6 + 0.4 * sin(life * 90.0))
			node.visible = game.settings.hell_flashes > 0.0

# The flash lights the world: the key light turns to the bolt's side, ambient and fog lift.
func _apply_light() -> void:
	var environment: Environment = game.world_environment.environment
	var key: DirectionalLight3D = game.arena_key_light
	if flash * game.settings.hell_flashes > 0.002:
		if not has_base:
			has_base = true
			base_key_rotation = key.rotation
		var f: float = flash * game.settings.hell_flashes * (0.62 if profile == Profile.ASCENT else 1.0)
		key.light_color = flash_tint
		key.light_energy = 0.9 + f * 3.4
		key.global_basis = Basis.looking_at(flash_dir, Vector3.UP)
		environment.ambient_light_energy += f * 1.4
		environment.ambient_light_color = environment.ambient_light_color.lerp(flash_tint * 0.7, clampf(f * 0.5, 0.0, 0.5))
		environment.fog_light_color = environment.fog_light_color.lerp(flash_tint * 0.55, clampf(f * 0.6, 0.0, 0.6))
		environment.fog_density *= 1.0 - clampf(f * 0.45, 0.0, 0.55)
	elif has_base:
		has_base = false
		key.rotation = base_key_rotation

# ---------------------------------------------------------------- the bed and the scattered sounds

func _ambience(delta: float, player_at: Vector3, sheltered: bool) -> void:
	if not drone.playing:
		drone.play()
	if not wind.playing:
		wind.play()
	drone.volume_db = lerpf(drone.volume_db, -19.0 + storm * 4.0 + combat * 5.0, minf(1.0, delta))
	wind.volume_db = lerpf(wind.volume_db, -54.0 if sheltered else -26.0 + storm * 12.0 - combat * 4.0, minf(1.0, delta))
	next_event -= delta
	if next_event > 0.0 or game.game_state != "playing":
		return
	next_event = randf_range(9.0, 34.0) * lerpf(1.3, 0.6, storm)
	var roll := randf()
	var angle := randf() * TAU
	var far := randf_range(60.0, 240.0)
	var at := player_at + Vector3(cos(angle) * far, randf_range(-20.0, 40.0), sin(angle) * far)
	if roll < 0.28:
		# A whisper, right behind your ear.
		_play("whisper", randi() % 3, -8.0, player_at - game.camera.global_basis.z * -2.5 + Vector3(randf_range(-1.5, 1.5), 1.0, 0))
	elif roll < 0.52:
		_play("chain", randi() % 3, -9.0, at)
	elif roll < 0.66:
		_play("collapse", randi() % 2, -7.0, player_at + Vector3(cos(angle) * 400.0, 0, sin(angle) * 400.0))
	elif roll < 0.84:
		_play("skitter", randi() % 3, -9.0, player_at + Vector3(cos(angle) * 9.0, -1.0, sin(angle) * 9.0))
	else:
		# Something dragged, close: where you cannot see it.
		_play("drag", randi() % 2, -13.0, player_at + Vector3(cos(angle) * 14.0, -1.0, sin(angle) * 14.0))

# How much of its particles an effect keeps, from the Graphics options.
func game_effects() -> float:
	return world.game.settings.effects_scale() if world and world.game else 1.0
