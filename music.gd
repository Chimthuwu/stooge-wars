extends Node
# The soundtrack (the author's own songs), shuffled and looping.
# The desktop game carries the files. The web version streams them one at a time
# from music/ beside the page, because they are too big to ship inside the game.

const TRACKS := [1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
const BUS := "Music"

var order: Array = []
var index := -1
var speaker: AudioStreamPlayer

func _ready() -> void:
	order = TRACKS.duplicate()
	order.shuffle()
	if OS.has_feature("web"):
		var files := order.map(func(n): return "music/track%02d.mp3" % n)
		JavaScriptBridge.eval("""(() => {
			const files = %s; let i = 0;
			const a = window.swMusic = new Audio(files[0]);
			a.onended = () => { i = (i + 1) %% files.length; a.src = files[i]; a.play().catch(() => {}); };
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

func _next() -> void:
	index = (index + 1) % order.size()
	var path := "res://music/track%02d.mp3" % order[index]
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
