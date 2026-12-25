extends RefCounted
# How hard each kind of prop is to break and how it goes.
#   ram     momentum a hull needs: its mass times the speed it closes at (car mass 1.0, bike 0.45)
#   health  damage from guns and blasts
#   fall    "fling" (knocked away whole), "topple" (goes over about its foot), "shatter" (comes apart)
#   fx      what flies out of it; sound: what it sounds like
# Anything not listed here (walls, bridges, buildings, pillars) is never registered and never breaks.

const KINDS := {
	# Lightweight: a car goes straight through.
	"cone": {"ram": 0.8, "health": 10.0, "fall": "fling", "fx": ["dust"], "sound": "plastic"},
	"bin": {"ram": 2.0, "health": 30.0, "fall": "fling", "fx": ["rubbish"], "sound": "metal"},
	"crate": {"ram": 2.5, "health": 30.0, "fall": "shatter", "fx": ["wood"], "sound": "wood"},
	"pot": {"ram": 1.8, "health": 20.0, "fall": "shatter", "fx": ["leaves", "dust"], "sound": "thud"},
	"sign_board": {"ram": 1.5, "health": 20.0, "fall": "fling", "fx": ["wood"], "sound": "wood"},
	"furniture": {"ram": 3.0, "health": 40.0, "fall": "shatter", "fx": ["wood"], "sound": "wood"},
	"bikes": {"ram": 3.0, "health": 40.0, "fall": "fling", "fx": ["spark"], "sound": "metal"},
	"tyres": {"ram": 2.0, "health": 60.0, "fall": "shatter", "fx": ["dust"], "sound": "thud"},
	"drum": {"ram": 4.0, "health": 40.0, "fall": "fling", "fx": ["spark"], "sound": "metal"},
	"fence": {"ram": 4.0, "health": 60.0, "fall": "shatter", "fx": ["spark"], "sound": "metal"},
	"stall": {"ram": 5.0, "health": 90.0, "fall": "shatter", "fx": ["wood", "cloth"], "sound": "wood"},
	# Medium: stands up to a nudge, goes down to a real hit.
	"bollard": {"ram": 8.0, "health": 120.0, "fall": "topple", "fx": ["dust", "spark"], "sound": "metal"},
	"road_sign": {"ram": 8.0, "health": 80.0, "fall": "topple", "fx": ["spark"], "sound": "metal"},
	"bench": {"ram": 9.0, "health": 90.0, "fall": "shatter", "fx": ["wood"], "sound": "wood"},
	"vending": {"ram": 10.0, "health": 100.0, "fall": "topple", "fx": ["glass", "spark", "rubbish"], "sound": "glass", "powered": true},
	"lamp": {"ram": 12.0, "health": 120.0, "fall": "topple", "fx": ["spark", "glass", "dust"], "sound": "metal", "powered": true},
	"flood": {"ram": 13.0, "health": 140.0, "fall": "topple", "fx": ["spark", "glass"], "sound": "metal", "powered": true},
	"shelter": {"ram": 13.0, "health": 140.0, "fall": "shatter", "fx": ["glass", "dust"], "sound": "glass"},
	"tree": {"ram": 14.0, "health": 150.0, "fall": "topple", "fx": ["leaves", "wood", "dust"], "sound": "wood"},
	"pole": {"ram": 15.0, "health": 160.0, "fall": "topple", "fx": ["wood", "spark"], "sound": "wood", "powered": true},
	"planter": {"ram": 16.0, "health": 220.0, "fall": "shatter", "fx": ["dust", "leaves"], "sound": "thud"},
	"skip": {"ram": 16.0, "health": 220.0, "fall": "fling", "fx": ["spark", "rubbish"], "sound": "metal"},
	"barrier": {"ram": 18.0, "health": 260.0, "fall": "shatter", "fx": ["dust"], "sound": "thud"},
	# Heavy: only a car flat out on boost, or a lot of fire, brings it down.
	"tree_big": {"ram": 46.0, "health": 500.0, "fall": "topple", "fx": ["leaves", "wood", "dust"], "sound": "wood"},
}

static func of(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS.crate)
