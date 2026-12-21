extends Node

# The island's own score: the original 1993 Jurassic Park soundtrack, played
# only on this map (music/jurassic/jp01-16.mp3, not committed to the repo).
# The cue follows where you are, the hour and the weather, the way the film's
# music follows its scenes: awe on the tour roads, the gate fanfare under the
# entrance, the brachiosaurus theme at the lake, raptor music in the compound,
# and the storm-rescue cue when the rain closes in. music.gd returns to the
# game's own shuffle when the island is left.

const TRACKS := ["res://music/jurassic/jp%02d.mp3"]
# Track numbers in the film's album order.
const OPENING := 1        # Opening Titles — the drive in
const THEME := 2          # Theme From Jurassic Park — the visitor centre
const INCIDENT := 3       # Incident At Isla Nublar — the rex country
const JOURNEY := 4        # Journey To The Island — the helicopter approach
const RAPTORS := 5        # The Raptor Attack — hunters close in
const HATCHING := 6       # Hatching Baby Raptor — the holding compound
const WELCOME := 7        # Welcome To Jurassic Park — the reveal, here the lake
const BRACHIO := 8        # My Friend, The Brachiosaurus — the herd valley
const EMBRYO := 9         # Dennis Steals The Embryo — the east dock
const TREE := 10          # A Tree For My Bed — a gentle night
const HIGHWIRE := 11      # High-Wire Stunts — the aviary
const LANE := 12          # Remembering Petticoat Lane — night over the island
const GATE := 13          # Jurassic Park Gate — under the entrance itself
const EYE := 14           # Eye To Eye — face to face with the rex
const RESCUE := 15        # T-Rex Rescue & Finale — the storm
const CREDITS := 16       # End Credits — the match is decided

# Named places as metres east and south, with a day and a night cue each.
# Coordinates are the landmark centres from docs/jurassic/README.md.
const ZONES := [
	{"name": "gate", "at": Vector2(0, 200), "reach": 70.0, "day": GATE, "night": GATE},
	{"name": "centre", "at": Vector2(0, 0), "reach": 95.0, "day": THEME, "night": TREE},
	{"name": "compound", "at": Vector2(-320, 0), "reach": 140.0, "day": HATCHING, "night": RAPTORS},
	{"name": "paddock", "at": Vector2(420, -65), "reach": 175.0, "day": INCIDENT, "night": EYE},
	{"name": "dock", "at": Vector2(1180, 200), "reach": 175.0, "day": EMBRYO, "night": EMBRYO},
	{"name": "falls", "at": Vector2(-780, 280), "reach": 170.0, "day": JOURNEY, "night": JOURNEY},
	{"name": "aviary", "at": Vector2(-750, -280), "reach": 165.0, "day": HIGHWIRE, "night": HIGHWIRE},
	{"name": "lake", "at": Vector2(-80, -665), "reach": 225.0, "day": BRACHIO, "night": WELCOME},
]
const STORM_CUE := RESCUE       # heavy rain takes the film's own storm cue
const HUNT_CUE := RAPTORS       # a hunter within reach, day or night
const OVER_CUE := CREDITS       # the match has been decided
const HOLD := 5.0               # a cue must hold this long before it takes over
const DAYLIGHT := 0.35

var director
var game
var current := 0
var pending := 0
var pending_wait := 0.0
var wait := 0.0

func setup(owner) -> void:
	director = owner
	game = director.game
	name = "IslandOst"
	wait = 1.0

func _exit_tree() -> void:
	if is_instance_valid(game) and game.music:
		game.music.play_cues([])

func _physics_process(dt: float) -> void:
	if not is_instance_valid(game) or game.warming or game.game_state != "playing":
		return
	wait -= dt
	if wait > 0.0:
		return
	wait = 0.5
	decide()

func decide() -> void:
	var wanted := _cue()
	if wanted == current:
		pending = 0
		pending_wait = 0.0
		return
	if wanted == pending:
		pending_wait += 0.5
		if pending_wait < HOLD:
			return
	else:
		pending = wanted
		pending_wait = 0.0
		return
	current = wanted
	pending = 0
	pending_wait = 0.0
	if game.music:
		game.music.play_cues([TRACKS[0] % current])

func _cue() -> int:
	if game.mp.match_over:
		return OVER_CUE
	var at: Vector3 = game.player.position
	var place := Vector2(at.x, at.z)
	var sky: Vector3 = director.climate.sample(director.time)
	# The storm takes the whole island the way the rain took the tour.
	if sky.z >= 0.35:
		return STORM_CUE
	var hunt := 0
	var rex_near := false
	for a in director.animals:
		if not a.alive or a.spec[10] != "hunt":
			continue
		var d: float = a.position.distance_to(at)
		if d < 60.0 and (hunt == 0 or d < hunt):
			hunt = d
			rex_near = a.kind == 0
	if hunt > 0:
		# In the survival hunt the raptor score follows the stalkers.
		if game.mp.surviving():
			return HUNT_CUE
		# After dark, close to a rex, the film's eye-to-eye cue; raptors at night
		# get the raptor attack.
		if sky.x < DAYLIGHT:
			return EYE if rex_near else RAPTORS
	var night := sky.x < DAYLIGHT
	for zone in ZONES:
		if place.distance_to(zone.at) <= zone.reach:
			return zone.night if night else zone.day
	# The open roads: the arrival theme by day, the quiet night theme after dark.
	return LANE if night else OPENING
