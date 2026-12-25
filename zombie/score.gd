extends Node
# The music of an outbreak: four layers of one piece (zombie/audio/mus_*.wav), started together and
# never stopped, their loudness following how much trouble you are in. The game's own soundtrack is
# held while it plays and picks up where it was afterwards.
const Voices := preload("res://zombie/voices.gd")
const LAYERS := ["mus_explore", "mus_threat", "mus_combat", "mus_horde"]
const LEVEL := [0.85, 0.8, 0.75, 0.85]
var director
var layers: Array[AudioStreamPlayer] = []
var gain := [0.0, 0.0, 0.0, 0.0]
var heat := 0.0              # 0 alone .. 1 overrun: rises fast, falls slowly
var held: AudioStreamPlayer

func setup(d) -> void:
	director = d
	if DisplayServer.get_name() == "headless": return
	for name in LAYERS:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		var clip: AudioStreamWAV = Voices.clip(name)
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_begin = 0
		clip.loop_end = int(clip.get_length() * clip.mix_rate)
		p.stream = clip
		p.volume_linear = 0.0
		add_child(p)
		layers.append(p)
	for p in layers: p.play()
	held = director.game.music.speaker if director.game.music else null
	if held: held.stream_paused = true

func _exit_tree() -> void:
	if is_instance_valid(held): held.stream_paused = false

func tick(dt: float) -> void:
	if layers.is_empty(): return
	var near := 0
	var me: Vector3 = director.game.player.global_position
	for a in director.actors.values():
		if a.alive and a.state != "DORMANT":
			var gap: float = a.position.distance_to(me)
			if gap < 10.0: near += 2
			elif gap < 24.0: near += 1
	var want := clampf(near / 16.0 + director.strain * 0.35, 0.0, 1.0)
	if director.phase != "wave": want = minf(want, 0.3)
	heat = move_toward(heat, want, dt * (0.35 if want > heat else 0.07))
	var horde: bool = director.phase == "wave" and (director.mood == "horde" or heat > 0.85)
	var aim := [1.0 - smoothstep(0.2, 0.55, heat), smoothstep(0.06, 0.2, heat) * (1.0 - smoothstep(0.6, 0.85, heat) * 0.6),
		smoothstep(0.32, 0.55, heat) * (0.35 if horde else 1.0), smoothstep(0.3, 0.6, heat) if horde else 0.0]
	for i in layers.size():
		gain[i] = move_toward(gain[i], aim[i], dt * 0.4)
		layers[i].volume_linear = gain[i] * LEVEL[i]
