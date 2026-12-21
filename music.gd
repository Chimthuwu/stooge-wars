extends Node
# The soundtrack (the author's own songs), shuffled and looping.
# The desktop game carries the files. The web version streams them one at a time
# from music/ beside the page, because they are too big to ship inside the game.
# A map may take the music over with play_cues(): its own ordered list of
# tracks (Jurassic Island's film score), and hand the shuffle back with [].

const TRACKS := [1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
const BUS := "Music"
const FADE := 1.6

var order: Array = []
var index := -1
var speaker: AudioStreamPlayer
var cues: PackedStringArray = []
var cue_index := 0
var fade: Tween

func _ready() -> void:
	order = TRACKS.duplicate()
	order.shuffle()
	if OS.has_feature("web"):
		var files := order.map(func(n): return "music/track%02d.mp3" % n)
		JavaScriptBridge.eval("""(() => {
			const files = %s; let i = 0;
			const a = window.swMusic = new Audio(files[0]);
			a.cues = null;
			a.onended = () => {
				if (a.cues) { i = (i + 1) %% a.cues.length; a.src = a.cues[i]; }
				else { i = (i + 1) %% files.length; a.src = files[i]; }
				a.play().catch(() => {});
			};
			// Browsers only allow sound after a click or key press.
			const go = () => { if (a.paused) a.play().catch(() => {}); };
			addEventListener('pointerdown', go); addEventListener('keydown', go);
			go();
		})()""" % JSON.stringify(files), true)
		return
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	speaker = AudioStreamPlayer.new()
	speaker.bus = BUS
	add_child(speaker)
	speaker.finished.connect(_next)
	if DisplayServer.get_name() != "headless":
		_next()

# Hand the music to a list of track paths (played in order, looping), or take it
# back with an empty list. A changed list restarts from its first track with a
# short fade; the same list keeps playing through.
func play_cues(paths: Array) -> void:
	var list := PackedStringArray(paths)
	if list == cues:
		return
	cues = list
	cue_index = 0
	if OS.has_feature("web"):
		if cues.is_empty():
			JavaScriptBridge.eval("if (window.swMusic) window.swMusic.cues = null;", true)
		else:
			JavaScriptBridge.eval("if (window.swMusic) { window.swMusic.cues = %s; window.swMusic.src = %s; window.swMusic.play().catch(() => {}); }"
				% [JSON.stringify(Array(cues)), JSON.stringify(cues[0])], true)
		return
	if speaker == null:
		return
	var playing := speaker.playing
	_swap(0 if not playing or cues.is_empty() else -1)

func _swap(then: int) -> void:
	# then 0 starts the first cue now; -1 fades the old song out first.
	if fade: fade.kill()
	if then < 0 and speaker.playing:
		fade = create_tween()
		fade.tween_property(speaker, "volume_db", -42.0, FADE)
		fade.tween_callback(func(): _swap(0))
		fade.tween_callback(func(): speaker.volume_db = 0.0)
		return
	speaker.volume_db = 0.0
	_next()

func _next() -> void:
	var path := ""
	if not cues.is_empty():
		cue_index = cue_index % cues.size()
		path = cues[cue_index]
		cue_index += 1
	else:
		index = (index + 1) % order.size()
		path = "res://music/track%02d.mp3" % order[index]
	if ResourceLoader.exists(path):
		speaker.stream = load(path)
		speaker.play()

func set_volume(master: float, music: float) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.swMusic) window.swMusic.volume = %f;" % clampf(master * music, 0.0, 1.0), true)
	else:
		var bus := AudioServer.get_bus_index(BUS)
		if bus >= 0:
			AudioServer.set_bus_volume_linear(bus, music)
