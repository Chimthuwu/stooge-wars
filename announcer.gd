class_name Announcer
extends Node
# The arena announcer. UT-style calls over the frag feed, worked out on every
# machine from the same death messages, so everyone hears the same match.
# Priority when one kill could earn several calls: first blood, then the
# headshot call, then a multi-kill, then a streak. One call per kill.

const WINDOW := 4.0          # seconds a multi-kill chain stays open
const STREAKS := [5, 10, 15, 20]
const STREAK_CALLS := ["KILLING SPREE", "RAMPAGE", "UNSTOPPABLE", "GODLIKE"]
const MULTI_CALLS := ["", "", "DOUBLE KILL", "TRIPLE KILL", "MULTI KILL"]
const COLOR := Color(1.0, 0.85, 0.25)

var game
var first_blood := false
# id -> [kills in the window, when the chain opened, last kill]
var multis: Dictionary = {}
# id -> kills without dying
var sprees: Dictionary = {}
# The voice clips (voice/*.mp3, made by tools/voice_gen.py); the horn sounds under them.
var voice: AudioStreamPlayer
var clips: Dictionary = {}

func _ready() -> void:
	voice = AudioStreamPlayer.new()
	voice.bus = "SFX"
	add_child(voice)
	for slug in ["first_blood", "double_kill", "triple_kill", "multi_kill", "killing_spree",
			"rampage", "unstoppable", "godlike", "skullfucked", "hellhogs", "hogged"]:
		var path := "res://voice/%s.mp3" % slug
		if ResourceLoader.exists(path):
			clips[slug] = load(path)

func reset() -> void:
	if is_instance_valid(voice):
		voice.stop()
	first_blood = false
	multis.clear()
	sprees.clear()

# A fighter fell. Called for every death the score sees, on every machine.
func on_kill(by: int, victim: int, head: bool) -> void:
	sprees[victim] = 0
	if game.match_state_over() or by == 0:
		# A hellhog got them (by 0): the victim's machine calls it.
		if by == 0:
			on_hogged(victim)
		return
	if not game.mp.fighters().has(by) or not game.mp.hostile(by, victim):
		return
	var streak := int(sprees.get(by, 0)) + 1
	sprees[by] = streak
	var now: float = game.mp.match_clock
	var chain: Array = multis.get(by, [0, 0.0, 0.0])
	chain[0] = chain[0] + 1 if now - float(chain[2]) <= WINDOW else 1
	chain[2] = now
	multis[by] = chain
	var text := ""
	var big := false
	var slug := ""
	if not first_blood:
		first_blood = true
		text = "FIRST BLOOD"
		slug = "first_blood"
		big = true
	elif head:
		# Every headshot kill gets its call, ahead of the multi-kill ladder.
		text = "SKULLFUCKED"
		slug = "skullfucked"
		big = true
	elif int(chain[0]) >= 2:
		text = MULTI_CALLS[mini(int(chain[0]), MULTI_CALLS.size() - 1)]
		slug = ["", "", "double_kill", "triple_kill", "multi_kill"][mini(int(chain[0]), MULTI_CALLS.size() - 1)]
	for i in STREAKS.size():
		if streak == int(STREAKS[i]):
			text = str(STREAK_CALLS[i])
			slug = ["killing_spree", "rampage", "unstoppable", "godlike"][i]
			big = true
	if text.is_empty():
		return
	_call(slug, text, big)
	if by == game.mp.me() and game.arena_choice < game.SKY:
		game._feedback(text, 2.0, 3)

# A hog kill says its own word.
func on_hogged(victim: int) -> void:
	if victim == game.mp.me():
		_call("hogged", "HOGGED", false)

func _call(slug: String, text: String, big: bool) -> void:
	if is_instance_valid(game.hud_ui):
		game.hud_ui.announce(text, big)
	play_slug(slug)
	game._play_cue("announce_big" if big else "announce")

# Says one word in the announcer's voice, for the other systems (the hogs, the skull).
func play_slug(slug: String) -> void:
	if clips.has(slug):
		voice.stream = clips[slug]
		voice.play()
