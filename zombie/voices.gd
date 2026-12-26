extends Node3D
# What the dead sound like. A small pool of positional players shared by the whole horde: the nearest
# and most urgent win, the far ones are left to the distant-horde loop. Each kind has its own voice, so
# you can tell by ear what is behind you. Sounds: tools/make_zombie_audio.py.
const POOL := 14
const DEEP := 0.46     # the recordings played low: a little over an octave down
const SETS := {
	"idle": ["groan1", "groan2", "groan3", "groan4", "groan5"], "chase": ["snarl1", "snarl2", "groan4", "groan2"],
	"attack": ["snarl1", "snarl2", "snarl3"], "pain": ["pain1", "pain2"], "death": ["death1", "death2", "death3"],
	"runner": ["runner1", "runner2"], "wretch": ["wretch1", "wretch2"], "bloat": ["bloat1", "bloat2"],
	"drag": ["drag"], "tear": ["tear1", "tear2"], "headpop": ["headpop"], "burst": ["burst"], "thud": ["thud"], "clank": ["clank"],
}
static var _clips := {}
var pool: Array[AudioStreamPlayer3D] = []
var weight: Array[float] = []
var rng := RandomNumberGenerator.new()

static func clip(name: String) -> AudioStream:
	if not _clips.has(name): _clips[name] = load("res://zombie/audio/%s.wav" % name)
	return _clips[name]

func _ready() -> void:
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		p.attenuation_filter_cutoff_hz = 6000.0
		add_child(p)
		pool.append(p)
		weight.append(0.0)

# `loud` 0..1 scales how far it carries.
func say(kind: String, at: Vector3, loud := 0.5, pitch := 1.0, urgent := 0.0) -> void:
	if pool.is_empty() or DisplayServer.get_name() == "headless": return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var reach := lerpf(22.0, 95.0, loud)
	var gap := cam.global_position.distance_to(at)
	if gap > reach: return
	var worth := urgent + 1.0 - gap / reach
	var slot := -1
	var least := worth
	for i in pool.size():
		if not pool[i].playing:
			slot = i
			break
		if weight[i] < least:
			least = weight[i]
			slot = i
	if slot < 0: return
	var names: Array = SETS[kind]
	var p := pool[slot]
	weight[slot] = worth
	p.stream = clip(names[rng.randi() % names.size()])
	p.unit_size = lerpf(3.0, 14.0, loud)
	p.max_distance = reach
	var deep := 1.0 if kind in ["clank", "thud"] else DEEP      # throats, not ironwork
	p.pitch_scale = clampf(pitch * deep * rng.randf_range(0.92, 1.08), 0.2, 2.0)
	p.global_position = at
	p.play()
