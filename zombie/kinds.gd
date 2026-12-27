extends RefCounted
# The infected of the Zombie Apocalypse: one table, read by zombie_actor.gd. Every speed is in m/s and
# every locomotion clip is played at (speed / the speed it was animated for), which the bake measured
# from the planted foot (zombie_art/*.scn "motion".speeds), so a foot on the ground stays put.
#
# move: [speed, clip] rows, slowest first; the actor picks the row nearest its speed and plays it at the
#   stride-matched rate, limited by CYCLE so a stride is never sped into a blur or slowed into a mime.
# hp is a body's; its head, arms and legs take shares of it (zombie/anatomy.gd). New kinds go at the END:
# the order is the index a room sends.
# attack: clip, the fraction of the clip where the blow lands, damage, reach (m), recovery (s).

const RATE := Vector2(0.3, 4.0)       # playback-rate bounds, whatever the clip
const CYCLE := Vector2(0.42, 3.2)      # seconds a full stride may take, fastest and slowest

const SHAMBLERS := ["zombie_ragged", "zombie_cop", "zombie_overalls", "zombie_green_sweater",
	"zombie_rotten_suit", "zombie_office_clerk", "zombie_grocer", "zombie_chef",
	"zombie_bathrobe", "zombie_red_dress", "zombie_yellow_hoodie", "zombie_red_hoodie"]
const RUNNERS := ["zombie_runner", "zombie_red_hoodie", "zombie_yellow_hoodie", "zombie_green_sweater", "zombie_cop"]
const BRUTES := ["zombie_brute", "zombie_butcher"]
const WASTED := ["zombie_ragged", "zombie_red_dress", "zombie_bathrobe"]
const BURNERS := ["zombie_overalls", "zombie_chef", "zombie_rotten_suit", "zombie_butcher", "zombie_grocer"]

const KINDS := {
	"shambler": {
		"hp": 75, "speed": [1.25, 2.1], "wander": 0.5, "scale": [0.94, 1.06],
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
		"hp": 340, "speed": [1.7, 2.1], "wander": 0.55, "scale": [1.2, 1.3],
		"models": BRUTES, "radius": 0.55, "height": 2.1,
		"idle": "idle", "move": [[0.3, "drag"], [1.0, "lurch"]],
		"attack": {"clip": "headbutt", "at": 0.42, "damage": 36, "reach": 2.3, "rest": 1.5, "rate": 1.25, "shove": 9.0},
		"hit": "", "death": ["death_b"], "stagger": 90, "sense": 30.0,
		"scream": "scream",
	},
	"crawler": {
		"hp": 42, "speed": [0.95, 1.3], "lunge": 2.8, "wander": 0.25, "scale": [0.96, 1.04],
		"models": SHAMBLERS, "radius": 0.34, "height": 0.75, "low": true,
		"idle": "crawl", "idle_rate": 0.0, "move": [[0.2, "crawl"], [1.6, "crawl_fast"]],
		"attack": {"clip": "crawl_bite", "at": 0.12, "damage": 12, "reach": 1.45, "rest": 0.9, "rate": 1.6, "span": 0.25},
		"hit": "", "death": ["crawl"], "stagger": 999, "sense": 18.0,
	},
	"burning": {
		"hp": 60, "speed": [2.2, 2.8], "wander": 0.6, "scale": [0.96, 1.04],
		"models": BURNERS, "radius": 0.38, "height": 1.75, "fire": true,
		"idle": "idle", "move": [[0.4, "lurch_b"], [1.4, "lurch_b"]],
		"attack": {"clip": "attack", "at": 0.55, "damage": 16, "reach": 1.7, "rest": 1.0, "rate": 1.25},
		"hit": "hit", "death": ["death"], "stagger": 20, "sense": 30.0,
	},
	# Starved to string: thin, quick, never coming in a straight line, and it climbs to you.
	"wretch": {
		"hp": 38, "speed": [2.7, 3.5], "wander": 0.9, "scale": [0.98, 1.08], "build": Vector3(0.76, 1.05, 0.78), "tint": Color(0.72, 0.74, 0.7),
		"models": WASTED, "radius": 0.3, "height": 1.75, "weave": 1.0, "climb": 7.0,
		"idle": "idle", "idle_rate": 1.7, "move": [[0.5, "lurch_b"], [2.0, "run"]],
		"attack": {"clip": "attack", "at": 0.5, "damage": 9, "reach": 1.7, "rest": 0.5, "rate": 1.9},
		"hit": "hit", "death": ["death", "death_b"], "stagger": 10, "sense": 34.0, "voice": "wretch",
	},
	# Swollen with its own rot. It takes a great deal, comes slowly, and goes off when it dies.
	"bloater": {
		"hp": 230, "speed": [1.0, 1.25], "wander": 0.4, "scale": [1.08, 1.16], "build": Vector3(1.28, 1.0, 1.32), "tint": Color(0.82, 0.86, 0.6),
		"models": ["zombie_bloater"], "radius": 0.6, "height": 1.95, "bursts": true,
		"idle": "idle", "idle_rate": 0.7, "move": [[0.2, "drag"]],
		"attack": {"clip": "headbutt", "at": 0.42, "damage": 26, "reach": 2.2, "rest": 1.7, "rate": 1.0, "shove": 5.0},
		"hit": "", "death": ["death_b"], "stagger": 120, "sense": 24.0, "voice": "bloat",
	},
	# Whoever was sent to stop it. The helmet and the vest soak shots until they are shot away; the arms
	# and legs were never covered.
	"armoured": {
		"hp": 95, "speed": [1.4, 1.9], "wander": 0.5, "scale": [1.0, 1.08], "plates": {"head": 110.0, "torso": 170.0},
		"models": ["zombie_cop", "zombie_overalls", "zombie_green_sweater"], "radius": 0.42, "height": 1.8,
		"idle": "idle", "move": [[0.3, "walk"], [0.9, "lurch"]],
		"attack": {"clip": "attack", "at": 0.55, "damage": 22, "reach": 1.7, "rest": 1.2, "rate": 1.1},
		"hit": "hit", "death": ["death_b"], "stagger": 34, "sense": 28.0,
	},
	# A kid, small and quick, that was hiding with the rest. It does not walk with the pack: once in a
	# while one just breaks from a group and runs at you. It goes down easy and is worth taking seriously
	# all the same, because it arrives before you expect anything to.
	"kid": {
		"hp": 35, "speed": [5.2, 6.0], "wander": 1.5, "scale": [0.66, 0.72],
		"models": RUNNERS, "radius": 0.3, "height": 1.78, "weave": 1.2,
		"idle": "idle", "move": [[0.7, "lurch_b"], [2.4, "run"]],
		"attack": {"clip": "attack", "at": 0.5, "damage": 10, "reach": 1.5, "rest": 0.6, "rate": 1.9},
		"hit": "hit", "death": ["death", "death_b"], "stagger": 10, "sense": 44.0,
		"scream": "scream",
	},
	# Something that was already enormous and is now worse: near twice your height, it comes slowly and
	# takes a whole magazine to put down. Not quite a boss; more a problem the street has now.
	"giant": {
		"hp": 800, "speed": [1.5, 1.85], "wander": 0.45, "scale": [1.85, 2.0],
		"models": BRUTES, "radius": 0.75, "height": 1.85,
		"idle": "idle", "move": [[0.3, "drag"], [0.9, "lurch"]],
		"attack": {"clip": "headbutt", "at": 0.42, "damage": 60, "reach": 3.6, "rest": 2.0, "rate": 1.1, "shove": 15.0},
		"hit": "", "death": ["death_b"], "stagger": 220, "sense": 34.0,
		"scream": "scream",
	},
}

# What a zombie becomes when a leg is gone, whatever it was: it drags itself.
const DOWNED := {"low": true, "idle": "crawl", "idle_rate": 0.0, "move": [[0.2, "crawl"], [1.6, "crawl_fast"]], "hit": "", "death": ["crawl"],
	"stagger": 9999, "height": 0.75, "radius": 0.34}

# Named waves. Most are the plain mix; some lean hard one way and are announced as what they are.
const MOODS := {
	"": {},
	"horde": {"size": 1.45, "rate": 0.45, "cap": 1.2, "call": "THE HORDE"},
	"rush": {"size": 0.8, "rate": 0.7, "mix": {"runner": 5.0, "wretch": 3.0}, "call": "THEY'RE RUNNING"},
	"low": {"size": 1.0, "rate": 0.8, "mix": {"crawler": 6.0, "wretch": 2.0}, "call": "WATCH THE GROUND"},
	"blackout": {"size": 0.95, "rate": 0.9, "mix": {"wretch": 2.5}, "dark": true, "call": "THE POWER IS GONE"},
	"rot": {"size": 0.75, "rate": 1.0, "mix": {"bloater": 5.0, "brute": 2.0}, "call": "SOMETHING HEAVY"},
	"line": {"size": 0.85, "rate": 0.9, "mix": {"armoured": 6.0}, "call": "THE LAST POLICE LINE"},
}

# The first wave is plain, every fifth is a horde, and about half of the others have a mood.
static func mood(wave: int, seed_value: int) -> String:
	if wave < 3: return ""
	if wave % 5 == 0: return "horde"
	var roll := hash([seed_value, wave]) % 100
	if roll < 45: return ""
	var ways := ["rush", "low", "blackout"]
	if wave >= 4: ways.append_array(["rot", "line"])
	return ways[(hash([wave, seed_value, 7]) & 0xffff) % ways.size()]

# Which kind each wave sends, as weights. Shamblers are always the body of a wave; the others arrive
# one by one and grow, so a later wave is a different mix and not merely a faster one.
static func mix(wave: int, mood_name := "") -> Dictionary:
	var w := maxi(1, wave)
	var out := {
		"shambler": 1.0,
		"runner": minf(0.6, 0.1 + 0.07 * (w - 1)),
		"crawler": 0.05 if w < 2 else minf(0.2, 0.1 + 0.02 * (w - 2)),
		"wretch": 0.0 if w < 2 else minf(0.32, 0.12 + 0.04 * (w - 2)),
		"brute": 0.0 if w < 3 else minf(0.1, 0.03 + 0.012 * (w - 3)),
		"bloater": 0.0 if w < 3 else minf(0.1, 0.04 + 0.012 * (w - 3)),
		"armoured": 0.0 if w < 4 else minf(0.22, 0.06 + 0.025 * (w - 4)),
		"burning": 0.0 if w < 4 else minf(0.12, 0.04 + 0.015 * (w - 4)),
	}
	var lean: Dictionary = MOODS.get(mood_name, {}).get("mix", {})
	for k in lean: out[k] = maxf(float(out[k]), 0.08) * float(lean[k])
	return out

static func pick(wave: int, roll: float, mood_name := "") -> String:
	var weights := mix(wave, mood_name)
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
