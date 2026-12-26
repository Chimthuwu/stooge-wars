extends Node3D
# The outbreak's sound: wind under everything, distant sirens, a public-address chime and a voice too
# broken to make out, electrical buzz at the failing lights, fire, metal giving way somewhere, and the
# occasional far scream. All synthesized here (no recordings to license), all on the Ambient bus, and
# scheduled so no two of the long sounds start on top of each other.

const RATE := 16000
const Voices := preload("res://zombie/voices.gd")

static var _cache := {}

var director
var wind: AudioStreamPlayer
var far: AudioStreamPlayer3D       # sirens, announcements, metal: one at a time
var cry: AudioStreamPlayer3D
var loops: Array = []              # positional hums and fires placed by the dressing
var _next_far := 9.0
var _next_cry := 5.0
var _turn := 0
var rng := RandomNumberGenerator.new()
var calls: Array = []

func setup(d, profile: Dictionary) -> void:
	director = d
	rng.seed = 0x50D
	calls = profile.get("announcements", ["SHELTER IN PLACE", "STAY INDOORS", "EVACUATION ROUTES ARE CLOSED", "AVOID ALL CONTACT WITH THE INFECTED"])
	wind = AudioStreamPlayer.new()
	wind.bus = "Ambient"
	wind.stream = wind_loop()
	wind.volume_db = float(profile.get("wind_db", -15.0))
	add_child(wind)
	wind.play()
	far = AudioStreamPlayer3D.new()
	far.bus = "Ambient"
	far.unit_size = 60.0
	far.max_distance = 900.0
	far.attenuation_model = AudioStreamPlayer3D.ATTENUATION_LOGARITHMIC
	add_child(far)
	cry = AudioStreamPlayer3D.new()
	cry.bus = "Ambient"
	cry.unit_size = 22.0
	cry.max_distance = 260.0
	cry.stream = director.shriek() if director else null
	add_child(cry)

# A hum or fire that stays put. The dressing calls this for some of its lights and fires.
func place_loop(at: Vector3, what: String, reach := 14.0) -> void:
	if loops.size() >= 14:
		return
	var p := AudioStreamPlayer3D.new()
	p.bus = "Ambient"
	p.stream = buzz_loop() if what == "buzz" else (_looped("ritual") if what == "ritual" else crackle_loop())
	p.unit_size = 2.5 if what == "buzz" else 4.0
	p.max_distance = reach
	p.volume_db = -8.0 if what == "buzz" else -4.0
	p.position = at
	p.autoplay = true
	add_child(p)
	loops.append(p)

static func _looped(name: String) -> AudioStream:
	var clip: AudioStreamWAV = Voices.clip(name)
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = int(clip.get_length() * clip.mix_rate)
	return clip

func once(name: String) -> void:
	far.stop()
	far.stream = Voices.clip(name)
	far.position = _listener() + Vector3(0, 6, 0)
	far.volume_db = 0.0
	far.pitch_scale = 1.0
	far.play()
	_next_far = 12.0

func _listener() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam else Vector3.ZERO

func tick(dt: float) -> void:
	_next_far -= dt
	_next_cry -= dt
	var here := _listener()
	if _next_far <= 0.0 and not far.playing:
		_turn += 1
		var bearing := rng.randf() * TAU
		var what := _turn % 3
		if what == 0:
			far.stream = siren()
			far.position = here + Vector3(cos(bearing), 0.4, sin(bearing)) * 220.0
			far.volume_db = -6.0
			far.pitch_scale = rng.randf_range(0.94, 1.06)
		elif what == 1:
			far.stream = announcement()
			far.position = here + Vector3(cos(bearing), 0.3, sin(bearing)) * 60.0
			far.volume_db = -2.0
			far.pitch_scale = 1.0
			if director and director.game and not calls.is_empty():
				director.game._feedback("EMERGENCY BROADCAST: " + str(calls[(_turn / 3) % calls.size()]), 3.0, 1)
		else:
			far.stream = metal()
			far.position = here + Vector3(cos(bearing), 0.0, sin(bearing)) * 45.0
			far.volume_db = -3.0
			far.pitch_scale = rng.randf_range(0.8, 1.15)
		far.play()
		_next_far = rng.randf_range(16.0, 30.0)
	if _next_cry <= 0.0:
		_next_cry = rng.randf_range(7.0, 15.0)
		var bearing := rng.randf() * TAU
		cry.position = here + Vector3(cos(bearing), 1.5, sin(bearing)) * rng.randf_range(40.0, 90.0)
		cry.stream = [director.shriek(), Voices.clip("cry1"), Voices.clip("cry2"), Voices.clip("horde_far")][rng.randi() % 4]
		cry.pitch_scale = rng.randf_range(0.8, 1.15) * Voices.DEEP
		cry.play()

func wave_starts(_n: int) -> void:
	far.stop()
	far.stream = siren()
	far.position = _listener() + Vector3(80, 10, 0)
	far.volume_db = 0.0
	far.play()
	_next_far = 20.0

func wave_ends(_n: int) -> void:
	far.stop()
	far.stream = announcement()
	far.position = _listener() + Vector3(0, 20, 30)
	far.volume_db = -1.0
	far.play()
	_next_far = 22.0

# ---------------------------------------------------------------- synthesis

static func _clip(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	clip.data = data
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = samples.size()
	return clip

static func _cached(key: String, make: Callable) -> AudioStreamWAV:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]

# Gusting wind: brown noise through a slowly wandering low-pass, faded at the seam so it loops.
static func wind_loop() -> AudioStreamWAV:
	return _cached("wind", func():
		var n := RATE * 6
		var s := PackedFloat32Array()
		s.resize(n)
		var r := RandomNumberGenerator.new()
		r.seed = 31
		var brown := 0.0
		var lp := 0.0
		for i in n:
			var t := float(i) / RATE
			brown = clampf(brown + r.randf_range(-0.02, 0.02), -1.0, 1.0)
			var cut := 0.02 + 0.05 * (0.5 + 0.5 * sin(TAU * t / 6.0)) * (0.6 + 0.4 * sin(TAU * t / 1.5))
			lp += (brown - lp) * cut
			s[i] = lp * 2.2
		for i in 800:
			var k := float(i) / 800.0
			s[i] = s[i] * k + s[n - 800 + i] * (1.0 - k)
		return _clip(s, true))

# Two-tone civil-defence wail rising and falling, far off.
static func siren() -> AudioStreamWAV:
	return _cached("siren", func():
		var n := RATE * 9
		var s := PackedFloat32Array()
		s.resize(n)
		var phase := 0.0
		for i in n:
			var t := float(i) / RATE
			var sweep := 0.5 - 0.5 * cos(TAU * t / 4.5)
			var f := 420.0 + 360.0 * sweep
			phase += TAU * f / RATE
			var env := minf(1.0, t / 1.2) * minf(1.0, (9.0 - t) / 1.5)
			s[i] = env * 0.42 * (sin(phase) + 0.35 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0))
		return _clip(s, false))

# A three-note chime, then a voice through a bad speaker: formant babble, nothing you can make out.
static func announcement() -> AudioStreamWAV:
	return _cached("pa", func():
		var n := RATE * 6
		var s := PackedFloat32Array()
		s.resize(n)
		var r := RandomNumberGenerator.new()
		r.seed = 77
		var notes := [[0.0, 659.0], [0.45, 523.0], [0.9, 392.0]]
		for i in n:
			var t := float(i) / RATE
			var v := 0.0
			for note in notes:
				var dt: float = t - note[0]
				if dt >= 0.0 and dt < 1.4:
					v += 0.3 * exp(-dt * 3.0) * (sin(TAU * note[1] * dt) + 0.3 * sin(TAU * note[1] * 2.0 * dt))
			if t > 1.7 and t < 5.6:
				var syll := fmod(t * 4.3, 1.0)
				var open := sin(PI * syll) * (0.6 + 0.4 * sin(t * 1.7))
				var pitch := 130.0 + 18.0 * sin(t * 2.3)
				var buzz := fmod(t * pitch, 1.0) * 2.0 - 1.0
				var formant := sin(TAU * (500.0 + 300.0 * sin(t * 7.0)) * t) * 0.6 + sin(TAU * 1500.0 * t) * 0.25
				v += 0.35 * open * buzz * (0.5 + 0.5 * formant) + r.randf_range(-0.04, 0.04)
			# The speaker: clipped and thin.
			s[i] = clampf(v * 1.6, -0.7, 0.7)
		return _clip(s, false))

# Mains hum with a crackle that comes and goes: the failing lights.
static func buzz_loop() -> AudioStreamWAV:
	return _cached("buzz", func():
		var n := RATE * 2
		var s := PackedFloat32Array()
		s.resize(n)
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in n:
			var t := float(i) / RATE
			var hum := sin(TAU * 100.0 * t) * 0.5 + sin(TAU * 200.0 * t) * 0.25 + sin(TAU * 300.0 * t) * 0.12
			var crackle := r.randf_range(-1, 1) * (0.5 if fmod(t * 7.0, 1.0) < 0.06 else 0.03)
			s[i] = 0.35 * hum + crackle
		return _clip(s, true))

# Fire: low roar and random pops.
static func crackle_loop() -> AudioStreamWAV:
	return _cached("fire", func():
		var n := RATE * 3
		var s := PackedFloat32Array()
		s.resize(n)
		var r := RandomNumberGenerator.new()
		r.seed = 9
		var lp := 0.0
		var pop := 0.0
		for i in n:
			lp += (r.randf_range(-1, 1) - lp) * 0.08
			if r.randf() < 0.0012:
				pop = r.randf_range(0.5, 1.0)
			pop *= 0.985
			s[i] = lp * 0.6 + pop * r.randf_range(-1, 1)
		for i in 600:
			var k := float(i) / 600.0
			s[i] = s[i] * k + s[n - 600 + i] * (1.0 - k)
		return _clip(s, true))

# Something heavy giving way somewhere: a groan of metal and a crash.
static func metal() -> AudioStreamWAV:
	return _cached("metal", func():
		var n := RATE * 3
		var s := PackedFloat32Array()
		s.resize(n)
		var r := RandomNumberGenerator.new()
		r.seed = 13
		var phase := 0.0
		for i in n:
			var t := float(i) / RATE
			var f := 70.0 + 25.0 * sin(t * 1.3) + 8.0 * sin(t * 13.0)
			phase += TAU * f / RATE
			var groan := sin(phase) * 0.5 + sin(phase * 2.7) * 0.25 + sin(phase * 4.1) * 0.12
			var env := minf(1.0, t / 0.6) * (1.0 if t < 1.8 else 0.0)
			var crash := 0.0
			if t >= 1.8:
				crash = r.randf_range(-1, 1) * exp(-(t - 1.8) * 4.0)
			s[i] = 0.4 * groan * env + 0.6 * crash
		return _clip(s, false))
