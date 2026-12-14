extends RefCounted
# The sound of Crawling Out of Hell, made in code (nothing is sampled or borrowed): a looping drone and
# wind bed, thunder of three kinds, distant screams, chains, collapses, and a voice for each creature.
# Every sound is built once, the first time it is asked for, then kept. 22 kHz mono: it is rumble and
# breath, not hi-fi. Positions and delays are the weather controller's and the creatures' business.

const RATE := 22050

static var cache: Dictionary = {}

static func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = RATE
	made.stereo = false
	made.data = bytes
	if loop:
		made.loop_mode = AudioStreamWAV.LOOP_FORWARD
		made.loop_begin = 0
		made.loop_end = samples.size()
	return made

# Pass-through for names: the same sound every time for the same (name, variant).
static func get_sound(name: String, variant: int = 0) -> AudioStreamWAV:
	var key := "%s:%d" % [name, variant]
	if not cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(key)
		cache[key] = _make(name, rng)
	return cache[key]

static func _make(name: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match name:
		"drone": return _drone()
		"water", "blood", "footfall", "breath", "groan": return _crypt_sound(name,rng)
		"wind": return _wind(rng)
		"thunder_far": return _thunder(rng, 4.5, 0.0)
		"thunder_roll": return _thunder(rng, 6.5, 0.25)
		"thunder_crack": return _thunder(rng, 3.8, 1.0)
		"scream": return _scream(rng)
		"chain": return _chain(rng)
		"collapse": return _collapse(rng)
		"call": return _call(rng)
		"drag": return _drag(rng)
		"whisper": return _whisper(rng)
		"skitter": return _skitter(rng)
		"heartbeat": return _heartbeat()
		"heart": return _heart()
		"cymbal": return _cymbal(rng)
		"clockwork": return _clockwork(rng)
		"chitter": return _chitter(rng)
		"chant": return _chant(rng)
		"imp_screech": return _voice(rng, 0.7, 520.0, 1500.0, 0.55, 0.5)
		"imp_death": return _voice(rng, 0.9, 700.0, 160.0, 0.6, 0.4)
		"crawler_hiss": return _voice(rng, 0.5, 2800.0, 1900.0, 0.9, 0.2)
		"crawler_death": return _voice(rng, 0.7, 900.0, 200.0, 0.8, 0.3)
		"flayed_moan": return _voice(rng, 1.4, 150.0, 230.0, 0.35, 0.9)
		"flayed_death": return _voice(rng, 1.2, 260.0, 70.0, 0.4, 0.7)
		"abom_roar": return _voice(rng, 1.3, 95.0, 55.0, 0.5, 0.8)
		"abom_death": return _voice(rng, 1.8, 120.0, 38.0, 0.5, 0.9)
		"spitter_gurgle": return _gurgle(rng)
		"spitter_death": return _voice(rng, 1.0, 300.0, 90.0, 0.7, 0.6)
		"stalker_rattle": return _voice(rng, 1.0, 420.0, 380.0, 0.85, 0.5)
		"stalker_death": return _voice(rng, 0.8, 500.0, 120.0, 0.8, 0.4)
		"boss_roar": return _voice(rng, 2.4, 70.0, 42.0, 0.45, 0.9)
		"boss_death": return _voice(rng, 3.2, 90.0, 30.0, 0.5, 0.95)
	return _wav(PackedFloat32Array([0.0]))

# One-pole low-pass of noise, the building block of nearly everything here.
static func _noise(rng: RandomNumberGenerator, count: int, smooth: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	var last := 0.0
	for i in count:
		last += (rng.randf_range(-1.0, 1.0) - last) * smooth
		out[i] = last
	return out

# Blends the end into the start, so a loop has no click.
static func _seam(samples: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var n := samples.size() - fade
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = samples[i]
	for i in fade:
		var u := float(i) / fade
		out[i] = samples[i] * u + samples[n + i] * (1.0 - u)
	return out

static func _drone() -> AudioStreamWAV:
	var seconds := 8
	var n := RATE * seconds
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var beat := 0.65 + 0.35 * sin(TAU * t / seconds * 2.0)
		var s := sin(TAU * 36.0 * t) * 0.5 + sin(TAU * 54.0 * t + sin(TAU * t / seconds) * 2.0) * 0.32 + sin(TAU * 81.0 * t) * 0.18 * beat
		s += sin(TAU * 109.0 * t + 1.0) * 0.07 * (0.5 + 0.5 * sin(TAU * t * 3.0 / seconds))
		out[i] = s * 0.5
	return _wav(out, true)

static func _wind(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 10
	var fade := RATE
	var n := RATE * seconds + fade
	var raw := _noise(rng, n, 0.06)
	var hiss := _noise(rng, n, 0.3)
	for i in n:
		var t := float(i) / RATE
		var gust := 0.35 + 0.65 * pow(0.5 + 0.5 * sin(TAU * t / seconds * 3.0 + sin(TAU * t / seconds) * 2.0), 1.5)
		raw[i] = (raw[i] * 1.6 + (hiss[i] - raw[i] * 0.3) * 0.25 * gust) * gust
	return _wav(_seam(raw, fade), true)

# `crack` 0 is all roll, 1 begins with a hard crack.
static func _thunder(rng: RandomNumberGenerator, seconds: float, crack: float) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var low := _noise(rng, n, 0.025)
	var mid := _noise(rng, n, 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	var rolls := rng.randi_range(3, 6)
	var starts: Array = []
	for r in rolls:
		starts.append([rng.randf_range(0.0, seconds * 0.7), rng.randf_range(0.9, 1.6)])
	for i in n:
		var t := float(i) / RATE
		var env := 0.0
		for st in starts:
			if t > st[0]:
				env = maxf(env, exp(-(t - st[0]) * st[1]) * (0.4 + 0.6 * crack))
		env = maxf(env, exp(-t * 0.9) * 0.6)
		var s := low[i] * 3.2 * env + mid[i] * 0.9 * env * exp(-t * 1.5)
		if crack > 0.0 and t < 0.35:
			s += (rng.randf_range(-1.0, 1.0)) * exp(-t * 14.0) * crack * 0.9
		out[i] = s * smoothstep(0.0, 0.03, t) * 0.55
	return _wav(out)

# A scream a long way off: a falling, wavering voice, filtered dull and left to die in an echo.
static func _scream(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 3.6
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var f0 := rng.randf_range(260.0, 520.0)
	var breath := _noise(rng, n, 0.2)
	var smooth := 0.0
	for i in n:
		var t := float(i) / RATE
		var life := smoothstep(0.0, 0.25, t) * exp(-maxf(0.0, t - 1.1) * 1.5)
		var f := f0 * (1.0 - 0.45 * minf(1.0, t / 1.6)) * (1.0 + 0.04 * sin(t * 38.0))
		phase += TAU * f / RATE
		var voice := (fposmod(phase / TAU, 1.0) * 2.0 - 1.0) * 0.7 + sin(phase * 2.0) * 0.2
		var s := (voice + breath[i] * 0.6) * life
		smooth += (s - smooth) * 0.16
		out[i] = smooth * 0.5
	# the echo
	var delay := int(RATE * 0.37)
	for i in range(delay, n):
		out[i] += out[i - delay] * 0.38
	return _wav(out)

static func _chain(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 2.4
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var hits := rng.randi_range(4, 8)
	for h in hits:
		var st := rng.randf_range(0.0, seconds * 0.6)
		var pitch := rng.randf_range(0.8, 1.3)
		var vol := rng.randf_range(0.3, 0.8)
		for i in int(RATE * 0.5):
			var idx := int(st * RATE) + i
			if idx >= n:
				break
			var t := float(i) / RATE
			var s := sin(TAU * 740.0 * pitch * t) * 0.5 + sin(TAU * 1310.0 * pitch * t) * 0.35 + sin(TAU * 2190.0 * pitch * t) * 0.2
			out[idx] += s * exp(-t * 14.0) * vol * 0.22
	return _wav(out)

static func _collapse(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 5.0
	var n := int(RATE * seconds)
	var low := _noise(rng, n, 0.03)
	var grit := _noise(rng, n, 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := smoothstep(0.0, 0.4, t) * exp(-maxf(0.0, t - 0.8) * 0.8)
		var crackle := 1.0 if rng.randf() < 0.0015 * env * 60.0 else 0.0
		out[i] = (low[i] * 3.0 + grit[i] * 0.35 * (0.3 + crackle)) * env * 0.45
	return _wav(out)

# A creature's call, far off: wavers, drops, ends in a gasp.
static func _call(rng: RandomNumberGenerator) -> AudioStreamWAV:
	return _voice(rng, 1.8, rng.randf_range(120.0, 260.0), rng.randf_range(70.0, 140.0), 0.45, 0.8)

# Breath shaped into syllables that are nearly words.
static func _skitter(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(RATE * 0.9)
	var out := PackedFloat32Array()
	out.resize(n)
	var at := 0
	while at < n - 200:
		var loud := rng.randf_range(0.25, 0.8) * sin(PI * float(at) / n)
		var pitch := rng.randf_range(0.5, 1.0)
		for i in 160:
			out[at + i] += rng.randf_range(-1.0, 1.0) * loud * exp(-i * 0.035 * pitch)
		at += rng.randi_range(int(RATE * 0.012), int(RATE * 0.045))
	return _wav(out)

static func _heartbeat() -> AudioStreamWAV:
	var n := int(RATE * 2.4)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := fposmod(float(i) / RATE, 1.2)
		var beat := 0.0
		for start in [0.0, 0.24]:
			var u: float = t - start
			if u >= 0.0:
				beat += sin(TAU * 52.0 * u) * exp(-u * 18.0)
		out[i] = beat * 0.8
	return _wav(out)

static func _drag(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 2.2
	var n := int(RATE * seconds)
	var wet := _noise(rng, n, 0.08)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var env := smoothstep(0.0, 0.3, t) * smoothstep(seconds, seconds - 0.6, t)
		var slap := 0.6 + 0.4 * sin(t * 17.0 + sin(t * 3.0) * 2.0)
		out[i] = wet[i] * 2.4 * env * slap * 0.4
	return _wav(out)

# A voice: a buzzing source falling from f_start to f_end, with a breath of noise, a body envelope
# and a rasp. `rasp` 0..1 makes it ragged; `weight` lowers and slows it.
static func _voice(rng: RandomNumberGenerator, seconds: float, f_start: float, f_end: float, rasp: float, weight: float) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var breath := _noise(rng, n, 0.35)
	var phase := 0.0
	var smooth := 0.0
	var cut := lerpf(0.5, 0.12, weight)
	for i in n:
		var t := float(i) / RATE
		var u := t / seconds
		var f := lerpf(f_start, f_end, pow(u, 0.7)) * (1.0 + 0.03 * sin(t * 24.0) + rasp * 0.05 * rng.randf_range(-1.0, 1.0))
		phase += TAU * f / RATE
		var buzz := fposmod(phase / TAU, 1.0) * 2.0 - 1.0
		var env := smoothstep(0.0, 0.06 + 0.1 * weight, u) * pow(1.0 - u, 0.8)
		var s := (buzz * (1.0 - rasp * 0.4) + breath[i] * rasp * 1.4) * env
		smooth += (s - smooth) * cut
		out[i] = smooth * 0.8
	return _wav(out)

static func _gurgle(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 1.2
	var n := int(RATE * seconds)
	var wet := _noise(rng, n, 0.12)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var bubble := 0.5 + 0.5 * sin(TAU * (9.0 + 7.0 * t) * t)
		var env := smoothstep(0.0, 0.1, t) * pow(1.0 - t / seconds, 0.7)
		out[i] = (wet[i] * 2.2 * bubble + sin(TAU * 110.0 * t) * 0.15) * env * 0.5
	return _wav(out)

static func _crypt_sound(kind: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 2.6 if kind in ["breath","groan"] else 1.1
	var data := _noise(rng,int(RATE * seconds),0.12)
	var pitch := rng.randf_range(0.88,1.13)
	for i in data.size():
		var t := float(i)/RATE
		match kind:
			"water","blood":
				var tone := 720.0 if kind == "water" else 270.0
				data[i] = 0.31*sin(TAU*t*pitch*(tone+140*exp(-t*25)))*exp(-t*16)*minf(1,t*240)
			"footfall":
				var step := t if t<0.54 else t-0.54
				data[i] = (sin(step*306)*0.28 + data[i]*1.4)*exp(-step*19)*minf(1,step*80)
			"groan":
				data[i] = sin(t*TAU*(52+1.6*t)*pitch + 0.6*sin(t*29))*0.26*pow(sin(PI*t/seconds),2)
			"breath":
				data[i] *= 2.4*pow(sin(PI*t/seconds),2)
	return _wav(data)

# ---------------------------------------------------------------- what is only in your head

# Words with no words in them: breath through a moving mouth, in syllables.
# Two cheap brass plates: a handful of partials that do not agree, under a splash of noise.
static func _cymbal(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(RATE * 0.55))
	var tones: Array = []
	for k in 9:
		tones.append([rng.randf_range(900.0, 6400.0), rng.randf_range(0.4, 1.0), rng.randf_range(5.0, 13.0)])
	var last := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		var hiss := n - last
		last = n
		var s := hiss * 0.5 * exp(-t * 16.0)
		for tone in tones:
			s += sin(TAU * tone[0] * t) * tone[1] * 0.11 * exp(-t * tone[2])
		out[i] = clampf(s * 0.8 * minf(1.0, t * 900.0), -1.0, 1.0)
	return _wav(out)

# The spring and the ratchet, running unevenly.
static func _clockwork(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(RATE * 1.6))
	var at := 0.02
	while at < 1.5:
		var start := int(at * RATE)
		var pitch := rng.randf_range(1700.0, 2600.0)
		for i in mini(int(RATE * 0.03), out.size() - start):
			var t := float(i) / RATE
			out[start + i] += (sin(TAU * pitch * t) * 0.35 + rng.randf_range(-0.4, 0.4)) * exp(-t * 180.0)
		at += rng.randf_range(0.04, 0.075) * (1.0 + at * 0.5)
	return _wav(out)

# A monkey's laugh, from something with no breath in it: short rising barks, too even.
static func _chitter(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(RATE * 1.0))
	var base := rng.randf_range(520.0, 760.0)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var bark := fposmod(t * 9.0, 1.0)
		var f := base * (1.0 + 0.7 * bark + 0.35 * t)
		phase += f / RATE
		var throat := 2.0 * fposmod(phase, 1.0) - 1.0
		var env := exp(-bark * 4.5) * minf(1.0, bark * 30.0) * minf(1.0, (1.0 - t) * 6.0)
		out[i] = clampf((throat * 0.5 + sin(TAU * phase * 2.0) * 0.3 + rng.randf_range(-0.25, 0.25)) * env, -1.0, 1.0)
	return _wav(out)

static func _whisper(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 2.8
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var beats: Array = []
	var t0 := 0.1
	while t0 < seconds - 0.4:
		var l := rng.randf_range(0.09, 0.24)
		beats.append([t0, l, rng.randf_range(900.0, 2900.0), rng.randf_range(0.4, 1.0)])
		t0 += l + (rng.randf_range(0.16, 0.4) if rng.randf() < 0.22 else 0.02)
	var low := 0.0
	var band := 0.0
	var at := 0
	var tone := 1500.0
	for i in n:
		var t := float(i) / RATE
		while at < beats.size() - 1 and t > beats[at + 1][0]:
			at += 1
		var b: Array = beats[at]
		var u := clampf((t - b[0]) / b[1], 0.0, 1.0)
		tone += (b[2] - tone) * 0.003
		# A two-pole band, its middle sliding from vowel to vowel.
		var f := 2.0 * sin(PI * tone / RATE)
		var high := rng.randf_range(-1.0, 1.0) - low - 0.28 * band
		band += f * high
		low += f * band
		out[i] = band * sin(PI * u) * b[3] * 0.42
	return _wav(out)

static func _heart() -> AudioStreamWAV:
	var n := int(RATE * 0.75)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for beat in [[0.02, 1.0], [0.27, 0.7]]:
			var u: float = t - beat[0]
			if u > 0.0:
				s += sin(TAU * (54.0 * u + 1.1 * (1.0 - exp(-u * 30.0)))) * exp(-u * 17.0) * beat[1] * minf(1.0, u * 200.0)
		out[i] = s * 0.85
	return _wav(out)

# Men's voices, low, several rooms away, on one note and the one a devil's fifth above it.
static func _chant(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var seconds := 7.0
	var n := int(RATE * seconds)
	var out := PackedFloat32Array()
	out.resize(n)
	var voices: Array = []
	for k in 7:
		voices.append([[73.4, 73.4, 103.8, 73.4, 69.3, 103.8, 36.7][k] * rng.randf_range(0.992, 1.008), rng.randf() * TAU, rng.randf_range(4.2, 5.6)])
	var smooth := 0.0
	var second := 0.0
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for v in voices:
			v[1] += TAU * v[0] * (1.0 + 0.006 * sin(TAU * v[2] * t)) / RATE
			s += sin(v[1]) + 0.55 * sin(v[1] * 2.0) + 0.5 * sin(v[1] * 5.0) + 0.3 * sin(v[1] * 6.0) + 0.12 * sin(v[1] * 9.0)
		var mouth := 0.14 + 0.07 * sin(TAU * 0.43 * t)
		smooth += (s / 7.0 - smooth) * mouth
		second += (smooth - second) * 0.4
		out[i] = second * smoothstep(0.0, 1.2, t) * smoothstep(seconds, seconds - 2.0, t) * (0.75 + 0.25 * sin(TAU * 0.57 * t)) * 0.8
	return _wav(out)
