extends RefCounted
# The infected of the Zombie Apocalypse: one table, read by zombie_actor.gd. Every speed is in m/s and
# every locomotion clip is played at (speed / the speed it was animated for), which the bake measured
# from the planted foot (zombie_art/*.scn "motion".speeds), so a foot on the ground stays put.
#
# move: [speed, clip] rows, slowest first; the actor picks the row nearest its speed and plays it at the
#   stride-matched rate, limited by CYCLE so a stride is never sped into a blur or slowed into a mime.
# attack: clip, the fraction of the clip where the blow lands, damage, reach (m), recovery (s).

const RATE := Vector2(0.3, 4.0)       # playback-rate bounds, whatever the clip
const CYCLE := Vector2(0.42, 3.2)      # seconds a full stride may take, fastest and slowest

const SHAMBLERS := ["zombie_ragged", "zombie_cop", "zombie_overalls", "zombie_green_sweater",
	"zombie_rotten_suit", "zombie_office_clerk", "zombie_grocer", "zombie_chef",
	"zombie_bathrobe", "zombie_red_dress", "zombie_yellow_hoodie", "zombie_red_hoodie"]
const RUNNERS := ["zombie_runner", "zombie_red_hoodie", "zombie_yellow_hoodie", "zombie_green_sweater", "zombie_cop"]
const BRUTES := ["zombie_brute", "zombie_bloater", "zombie_butcher"]
const BURNERS := ["zombie_overalls", "zombie_chef", "zombie_rotten_suit", "zombie_butcher", "zombie_grocer"]

const KINDS := {
	"shambler": {
		"hp": 75, "speed": [0.85, 1.35], "wander": 0.45, "scale": [0.94, 1.06],
		"models": SHAMBLERS, "radius": 0.38, "height": 1.75,
		"idle": "idle", "move": [[0.3, "walk"], [0.9, "lurch"], [1.2, "stride"]],
		"attack": {"clip": "attack", "at": 0.55, "damage": 18, "reach": 1.65, "rest": 1.1, "rate": 1.15},
		"hit": "hit", "death": ["death", "death_b"], "stagger": 18, "sense": 26.0,
	},
	"runner": {
		"hp": 55, "speed": [4.0, 4.9], "wander": 1.1, "scale": [0.92, 1.0],
		"models": RUNNERS, "radius": 0.36, "height": 1.72,
		"idle": "idle", "move": [[0.6, "lurch_b"], [2.4, "run"]],
		"attack": {"clip": "attack", "at": 0.5, "damage": 14, "reach": 1.9, "rest": 0.75, "rate": 1.5},
		"hit": "hit", "death": ["death", "death_b"], "stagger": 14, "sense": 40.0,
		"scream": "scream",
	},
	"brute": {
		"hp": 340, "speed": [1.25, 1.55], "wander": 0.55, "scale": [1.2, 1.3],
		"models": BRUTES, "radius": 0.55, "height": 2.1,
		"idle": "idle", "move": [[0.3, "drag"], [1.0, "lurch"]],
		"attack": {"clip": "headbutt", "at": 0.42, "damage": 36, "reach": 2.3, "rest": 1.5, "rate": 1.25, "shove": 9.0},
		"hit": "", "death": ["death_b"], "stagger": 90, "sense": 30.0,
		"scream": "scream",
	},
	"crawler": {
		"hp": 42, "speed": [0.75, 1.0], "lunge": 2.6, "wander": 0.25, "scale": [0.96, 1.04],
		"models": SHAMBLERS, "radius": 0.34, "height": 0.75, "low": true,
		"idle": "crawl", "idle_rate": 0.0, "move": [[0.2, "crawl"], [1.6, "crawl_fast"]],
		"attack": {"clip": "crawl_bite", "at": 0.12, "damage": 12, "reach": 1.45, "rest": 0.9, "rate": 1.6, "span": 0.25},
		"hit": "", "death": ["crawl"], "stagger": 999, "sense": 18.0,
	},
	"burning": {
		"hp": 60, "speed": [1.9, 2.3], "wander": 0.6, "scale": [0.96, 1.04],
		"models": BURNERS, "radius": 0.38, "height": 1.75, "fire": true,
		"idle": "idle", "move": [[0.4, "lurch_b"], [1.4, "lurch_b"]],
		"attack": {"clip": "attack", "at": 0.55, "damage": 16, "reach": 1.7, "rest": 1.0, "rate": 1.25},
		"hit": "hit", "death": ["death"], "stagger": 20, "sense": 30.0,
	},
}

# Which kind each wave sends, as weights. Shamblers are always the body of a wave; the others arrive
# one by one and grow, so a later wave is a different mix and not merely a faster one.
static func mix(wave: int) -> Dictionary:
	var w := maxi(1, wave)
	return {
		"shambler": 1.0,
		"runner": 0.0 if w < 2 else minf(0.55, 0.12 + 0.06 * (w - 2)),
		"crawler": 0.0 if w < 2 else minf(0.22, 0.1 + 0.02 * (w - 2)),
		"brute": 0.0 if w < 3 else minf(0.12, 0.035 + 0.012 * (w - 3)),
		"burning": 0.0 if w < 4 else minf(0.14, 0.05 + 0.015 * (w - 4)),
	}

static func pick(wave: int, roll: float) -> String:
	var weights := mix(wave)
	var total := 0.0
	for k in weights:
		total += weights[k]
	var at := roll * total
	for k in weights:
		at -= weights[k]
		if at <= 0.0:
			return k
	return "shambler"

static func scene_of(model: String) -> String:
	return "res://zombie_art/%s.scn" % model
