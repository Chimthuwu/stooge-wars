extends RefCounted
# The sounds of a train, made from sine waves and noise at load: no files, nothing to license.

const RATE := 22050

static func _wave(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.mix_rate = RATE
	w.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		pcm.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
	w.data = pcm
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

# A traction motor: a low hum with the harmonics of an inverter. Pitch is set from the speed.
static func motor() -> AudioStreamWAV:
	var n := RATE * 2
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.5 * sin(TAU * 110.0 * t) + 0.28 * sin(TAU * 220.0 * t + 0.4) + 0.16 * sin(TAU * 330.0 * t) + 0.1 * sin(TAU * 660.0 * t)
		v *= 0.85 + 0.15 * sin(TAU * 4.0 * t)
		out[i] = v * 0.5
	return _wave(out, true)

# Wheels over rail joints: a double clack, noise burst each.
static func clatter() -> AudioStreamWAV:
	var n := int(RATE * 0.6)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	var low := 0.0
	for hit in [0.0, 0.11, 0.3, 0.41]:
		var start := int(hit * RATE)
		for j in int(RATE * 0.09):
			if start + j >= n:
				break
			var env := exp(-float(j) / (RATE * 0.018))
			low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.45)
			out[start + j] += low * env * 0.9
	return _wave(out, true)

# Two bell tones for the doors; the closing warning is a faster, higher pair.
static func chime(closing := false) -> AudioStreamWAV:
	var notes := [1046.5, 784.0] if not closing else [1318.5, 1318.5, 1318.5]
	var step := 0.34 if not closing else 0.16
	var n := int(RATE * (step * notes.size() + 0.7))
	var out := PackedFloat32Array()
	out.resize(n)
	for k in notes.size():
		var start := int(k * step * RATE)
		for j in int(RATE * 0.9):
			if start + j >= n:
				break
			var t := float(j) / RATE
			var env := exp(-t * 4.2) * minf(1.0, t * 400.0)
			out[start + j] += (sin(TAU * notes[k] * t) * 0.6 + sin(TAU * notes[k] * 2.0 * t) * 0.18) * env * 0.5
	return _wave(out)

# The jingle before an announcement.
static func jingle() -> AudioStreamWAV:
	var notes := [659.3, 523.3, 587.3, 392.0]
	var n := int(RATE * 2.2)
	var out := PackedFloat32Array()
	out.resize(n)
	for k in notes.size():
		var start := int(k * 0.42 * RATE)
		for j in int(RATE * 0.8):
			if start + j >= n:
				break
			var t := float(j) / RATE
			out[start + j] += sin(TAU * notes[k] * t) * exp(-t * 3.0) * 0.45 * minf(1.0, t * 300.0)
	return _wave(out)

# Brakes: a filtered noise sweep that falls in pitch.
static func squeal() -> AudioStreamWAV:
	var n := int(RATE * 1.4)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var low := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.2)
		phase += TAU * lerpf(2300.0, 900.0, t) / RATE
		var env := sin(PI * t) * 0.8
		out[i] = (sin(phase) * 0.35 + low * 0.35) * env * 0.5
	return _wave(out)
