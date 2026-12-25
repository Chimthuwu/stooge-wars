extends RefCounted
# The breaking and skidding noises, made here so they need no files. All original.

const RATE := 22050
static var _made := {}

# "wood", "metal", "glass", "thud", "plastic" (one hit) or "squeal" (a tyre loop).
static func of(kind: String) -> AudioStreamWAV:
	if _made.has(kind):
		return _made[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var seconds: float = {"wood": 0.45, "metal": 0.9, "glass": 0.8, "thud": 0.4, "plastic": 0.25, "squeal": 1.0}.get(kind, 0.4)
	var count := int(RATE * seconds)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var low := 0.0
	var band := 0.0
	for i in count:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		match kind:
			"wood":
				low += (noise - low) * 0.22
				s = low * 1.6 * exp(-t * 11.0)
				for k in 3:   # splinters letting go one after another
					var after := t - 0.04 - 0.07 * k
					if after > 0.0:
						s += noise * 0.55 * exp(-after * 55.0)
				s += sin(TAU * 140.0 * t) * 0.5 * exp(-t * 18.0)
			"metal":
				for part: Array in [[212.0, 1.0, 5.0], [587.0, 0.7, 6.0], [1043.0, 0.5, 8.0], [1690.0, 0.35, 11.0], [2410.0, 0.2, 14.0]]:
					s += sin(TAU * part[0] * t) * part[1] * exp(-t * part[2])
				s = s * 0.42 + noise * 0.8 * exp(-t * 26.0)
			"glass":
				for part: Array in [[2350.0, 0.00], [3170.0, 0.03], [4100.0, 0.07], [2780.0, 0.12], [3650.0, 0.18], [4700.0, 0.24], [3300.0, 0.31]]:
					var after: float = t - part[1]
					if after > 0.0:
						s += sin(TAU * part[0] * after) * 0.22 * exp(-after * 16.0)
				band = noise - low
				low += (noise - low) * 0.6
				s += band * 0.7 * exp(-t * 14.0)
			"thud":
				low += (noise - low) * 0.06
				s = low * 3.2 * exp(-t * 13.0) + sin(TAU * 72.0 * t) * 0.8 * exp(-t * 14.0)
			"plastic":
				low += (noise - low) * 0.4
				s = low * exp(-t * 30.0) + sin(TAU * 430.0 * t) * 0.35 * exp(-t * 32.0)
			"squeal":
				# Two close tones that waver, over a rasp of noise. Whole cycles, so it loops.
				var wobble := sin(TAU * 7.0 * t) * 0.9 + sin(TAU * 3.0 * t) * 0.6
				low += (noise - low) * 0.5
				s = sin(TAU * 940.0 * t + wobble * 2.2) * 0.34 + sin(TAU * 1215.0 * t + wobble * 3.0) * 0.2 \
					+ sin(TAU * 1873.0 * t + wobble) * 0.1 + (noise - low) * 0.22
		pcm.encode_s16(i * 2, int(clampf(s * 0.7, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = pcm
	if kind == "squeal":
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	_made[kind] = wav
	return wav
