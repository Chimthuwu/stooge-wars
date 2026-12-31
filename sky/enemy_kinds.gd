extends RefCounted
# Every creature of the open worlds. rank: 0 swarmer, 1 fodder, 2 fighter, 3 elite, 4 boss.
# hp is in rifle hits (sniper 7, rocket 6, a flak pellet 0.6, a laser bite 0.9) before the distance bonus.
# act: what it does. size: how big a target. big: how much the mesh is scaled.
# hurt: damage. shove: push speed. Layers may request any of these names.

const KINDS := {
	# ---- tiny swarmers, in packs
	"mite": {"rank": 0, "act": "swarm", "shape": "bat", "size": 0.45, "big": 0.45, "hp": 1, "hurt": 3, "one": Color(0.15, 0.0, 0.1), "two": Color(1.0, 0.1, 0.55), "flap": 0.9},
	"gnat": {"rank": 0, "act": "swarm", "shape": "wasp", "size": 0.45, "big": 0.45, "hp": 1, "hurt": 3, "one": Color(0.05, 0.1, 0.0), "two": Color(0.5, 1.0, 0.05), "flap": 1.0},
	"spark": {"rank": 0, "act": "swarm", "shape": "cubes", "size": 0.45, "big": 0.45, "hp": 1, "hurt": 3, "speed": 1.2, "one": Color(0.9, 0.9, 1.0), "two": Color(0.8, 0.1, 1.0)},
	"ember": {"rank": 0, "act": "swarm", "shape": "spiky", "size": 0.5, "big": 0.4, "hp": 2, "hurt": 4, "speed": 1.3, "one": Color(0.4, 0.02, 0.0), "two": Color(1.0, 0.55, 0.02)},
	# ---- easy
	"manta": {"rank": 1, "act": "drift", "shape": "manta", "size": 1.6, "hp": 4, "one": Color(0.07, 0.01, 0.1), "two": Color(1.0, 0.1, 0.55), "flap": 0.35},
	"pilgrim": {"rank": 1, "act": "speak", "shape": "pilgrim", "size": 1.0, "hp": 5, "one": Color(0.05, 0.02, 0.04), "two": Color(0.5, 0.16, 0.6)},
	"puff": {"rank": 1, "act": "ram", "shape": "spiky", "size": 1.1, "hp": 2, "shove": 11.0, "one": Color(0.2, 0.0, 0.3), "two": Color(0.4, 1.0, 0.2)},
	"moth": {"rank": 1, "act": "follow", "shape": "moth", "size": 0.8, "hp": 1, "one": Color(0.3, 0.05, 0.4), "two": Color(1.0, 0.85, 0.2), "flap": 1.0},
	"jelly": {"rank": 1, "act": "dance", "shape": "jelly", "size": 1.2, "hp": 3, "one": Color(0.5, 0.0, 0.4), "two": Color(0.95, 0.95, 0.1), "breathe": 0.14},
	"worm": {"rank": 1, "act": "dance", "shape": "worm", "size": 1.5, "hp": 4, "one": Color(0.1, 0.9, 0.2), "two": Color(1.0, 0.1, 0.6), "flap": 0.25},
	"deadfish": {"rank": 1, "act": "drift", "shape": "fish", "size": 1.1, "hp": 3, "one": Color(0.03, 0.09, 0.08), "two": Color(0.2, 1.0, 0.65)},
	"eyebat": {"rank": 1, "act": "dive", "shape": "bat", "size": 0.8, "hp": 3, "hurt": 8, "one": Color(0.12, 0.0, 0.03), "two": Color(1.0, 0.3, 0.02), "flap": 0.8},
	"wasp": {"rank": 1, "act": "dive", "shape": "wasp", "size": 0.8, "hp": 3, "hurt": 7, "one": Color(0.08, 0.05, 0.0), "two": Color(0.8, 1.0, 0.05), "flap": 0.7},
	# ---- fighters
	"gazer": {"rank": 2, "act": "spit", "shape": "eye", "size": 1.1, "hp": 6, "hurt": 7, "one": Color(0.14, 0.02, 0.12), "two": Color(0.75, 0.1, 0.9)},
	"butt": {"rank": 2, "act": "ram", "shape": "skull", "size": 1.0, "hp": 7, "shove": 14.0, "one": Color(0.12, 0.1, 0.07), "two": Color(0.9, 0.75, 0.3)},
	"maw": {"rank": 2, "act": "stalk", "shape": "maw", "size": 1.2, "hp": 8, "hurt": 10, "one": Color(0.04, 0.12, 0.02), "two": Color(1.0, 0.05, 0.4)},
	"bass": {"rank": 2, "act": "ram", "shape": "speaker", "size": 1.2, "hp": 9, "shove": 17.0, "one": Color(0.06, 0.0, 0.08), "two": Color(1.0, 0.05, 0.75), "breathe": 0.1},
	"dj": {"rank": 2, "act": "spit", "shape": "imp", "size": 1.0, "hp": 6, "hurt": 7, "one": Color(0.15, 0.0, 0.2), "two": Color(0.2, 1.0, 0.3)},
	"watcher": {"rank": 2, "act": "watch", "shape": "mask", "size": 1.2, "hp": 10, "hurt": 14, "one": Color(0.5, 0.52, 0.48), "two": Color(0.85, 0.9, 0.85)},
	"static": {"rank": 2, "act": "blink", "shape": "cubes", "size": 1.0, "hp": 5, "hurt": 6, "one": Color(0.9, 0.95, 0.9), "two": Color(0.95, 0.02, 0.25)},
	"crawler": {"rank": 2, "act": "stalk", "shape": "spiky", "size": 1.1, "hp": 8, "hurt": 9, "speed": 1.3, "one": Color(0.03, 0.02, 0.06), "two": Color(0.45, 1.0, 0.1)},
	"imp": {"rank": 2, "act": "spit", "shape": "imp", "size": 1.1, "big": 1.1, "hp": 9, "hurt": 10, "burst": 2, "one": Color(0.25, 0.0, 0.0), "two": Color(1.0, 0.45, 0.02)},
	"voidling": {"rank": 2, "act": "dive", "shape": "jelly", "size": 1.2, "hp": 9, "hurt": 10, "one": Color(0.01, 0.0, 0.03), "two": Color(0.75, 0.15, 1.0), "breathe": 0.18},
	# ---- elites: large, with a health bar when you hit them
	"brute": {"rank": 3, "act": "ram", "shape": "skull", "size": 2.2, "big": 2.2, "hp": 32, "hurt": 14, "shove": 18.0, "title": "BONE BRUTE", "one": Color(0.15, 0.08, 0.05), "two": Color(1.0, 0.2, 0.45)},
	"overseer": {"rank": 3, "act": "spit", "shape": "eye", "size": 2.0, "big": 2.4, "hp": 28, "hurt": 9, "burst": 3, "title": "OVERSEER", "one": Color(0.1, 0.0, 0.14), "two": Color(0.5, 1.0, 0.1)},
	"devourer": {"rank": 3, "act": "stalk", "shape": "maw", "size": 2.3, "big": 2.0, "hp": 36, "hurt": 18, "speed": 1.25, "title": "DEVOURER", "one": Color(0.1, 0.0, 0.04), "two": Color(0.55, 1.0, 0.05)},
	"woofer": {"rank": 3, "act": "ram", "shape": "speaker", "size": 2.1, "big": 1.9, "hp": 34, "hurt": 12, "shove": 22.0, "title": "WALL OF SOUND", "one": Color(0.08, 0.0, 0.1), "two": Color(0.3, 1.0, 0.2), "breathe": 0.12},
	"reaper": {"rank": 3, "act": "watch", "shape": "mask", "size": 2.0, "big": 2.0, "hp": 30, "hurt": 22, "title": "THE UNSEEN", "one": Color(0.05, 0.03, 0.06), "two": Color(0.9, 0.05, 0.5)},
	"fiend": {"rank": 3, "act": "spit", "shape": "imp", "size": 2.0, "big": 2.4, "hp": 40, "hurt": 13, "burst": 4, "title": "PIT FIEND", "one": Color(0.3, 0.0, 0.0), "two": Color(1.0, 0.5, 0.0)},
	# ---- bosses: moves are taken in turn. brood is what "summon" calls.
	"boss_skull": {"rank": 4, "act": "boss", "shape": "skull", "size": 4.5, "big": 4.8, "hp": 110, "hurt": 10, "brood": "mite", "title": "THE CARRION KING", "moves": ["volley", "charge", "summon"], "one": Color(0.12, 0.02, 0.1), "two": Color(1.0, 0.35, 0.05)},
	"boss_maw": {"rank": 4, "act": "boss", "shape": "maw", "size": 4.5, "big": 4.2, "hp": 130, "hurt": 11, "brood": "gnat", "title": "THE GULLET", "moves": ["charge", "slam", "summon", "volley"], "one": Color(0.03, 0.12, 0.0), "two": Color(1.0, 0.03, 0.55)},
	"boss_bass": {"rank": 4, "act": "boss", "shape": "speaker", "size": 4.5, "big": 4.0, "hp": 130, "hurt": 10, "brood": "spark", "title": "SUBWOOFER GOD", "moves": ["ring", "slam", "ring", "summon"], "breathe": 0.12, "one": Color(0.08, 0.0, 0.1), "two": Color(1.0, 0.05, 0.75)},
	"boss_mask": {"rank": 4, "act": "boss", "shape": "mask", "size": 4.5, "big": 4.2, "hp": 120, "hurt": 12, "brood": "static", "title": "THE NULL SAINT", "moves": ["rain", "volley", "summon", "ring"], "one": Color(0.5, 0.55, 0.5), "two": Color(0.95, 0.02, 0.3)},
	"boss_warden": {"rank": 4, "act": "boss", "shape": "eye", "size": 4.0, "big": 4.8, "hp": 140, "hurt": 11, "brood": "mite", "title": "THE WARDEN BELOW", "moves": ["volley", "rain", "summon", "ring"], "one": Color(0.04, 0.0, 0.08), "two": Color(0.45, 1.0, 0.05)},
	"boss_hell": {"rank": 4, "act": "boss", "shape": "skull", "size": 5.5, "big": 6.0, "hp": 190, "hurt": 13, "brood": "ember", "title": "THE MOTHER OF EYES", "moves": ["rain", "charge", "ring", "summon", "slam"], "one": Color(0.25, 0.0, 0.0), "two": Color(1.0, 0.55, 0.0)},
	"boss_moon": {"rank": 4, "act": "boss", "shape": "jelly", "size": 4.5, "big": 4.6, "hp": 130, "hurt": 10, "brood": "spark", "title": "THE PALE LANTERN", "moves": ["rain", "ring", "summon"], "breathe": 0.14, "one": Color(0.25, 0.2, 0.3), "two": Color(0.75, 1.0, 0.2)},
	"boss_void": {"rank": 4, "act": "boss", "shape": "fish", "size": 5.0, "big": 5.5, "hp": 180, "hurt": 13, "brood": "voidling", "title": "THE VOID LEVIATHAN", "moves": ["charge", "ring", "volley", "rain", "summon"], "one": Color(0.01, 0.0, 0.03), "two": Color(1.0, 0.1, 0.8)},
	"flurry": {"rank": 0, "act": "swarm", "shape": "shard", "size": 0.45, "big": 0.45, "hp": 1, "hurt": 3, "speed": 1.2, "one": Color(0.6, 0.85, 1.0), "two": Color(1.0, 1.0, 1.0)},
	"yeti": {"rank": 2, "act": "ram", "shape": "yeti", "size": 1.5, "hp": 9, "shove": 16.0, "one": Color(0.85, 0.9, 1.0), "two": Color(0.3, 0.7, 1.0)},
	"shard": {"rank": 1, "act": "dive", "shape": "shard", "size": 0.9, "hp": 3, "hurt": 8, "one": Color(0.55, 0.8, 1.0), "two": Color(1.0, 1.0, 1.0)},
	"winter_giant": {"rank": 3, "act": "ram", "shape": "yeti", "size": 2.6, "big": 2.6, "hp": 34, "hurt": 14, "shove": 22.0, "title": "THE WINTER GIANT", "one": Color(0.75, 0.85, 1.0), "two": Color(0.2, 0.6, 1.0)},
	"glimmer": {"rank": 0, "act": "swarm", "shape": "orb", "size": 0.45, "big": 0.45, "hp": 1, "hurt": 3, "speed": 1.3, "one": Color(1.0, 0.3, 0.8), "two": Color(0.2, 1.0, 0.9)},
	"prism": {"rank": 2, "act": "spit", "shape": "prism", "size": 1.1, "hp": 6, "hurt": 8, "burst": 2, "one": Color(0.9, 0.2, 0.8), "two": Color(0.2, 0.9, 0.9)},
	"mandala": {"rank": 1, "act": "drift", "shape": "mandala", "size": 1.4, "hp": 4, "one": Color(0.8, 0.2, 0.9), "two": Color(1.0, 0.9, 0.2)},
	"pixelbug": {"rank": 0, "act": "swarm", "shape": "pixelbug", "size": 0.5, "big": 0.5, "hp": 1, "hurt": 3, "speed": 1.2, "one": Color(0.1, 1.0, 0.4), "two": Color(1.0, 0.9, 0.1)},
	"sprite": {"rank": 1, "act": "dive", "shape": "pixelbug", "size": 0.95, "hp": 3, "hurt": 8, "one": Color(0.1, 0.5, 1.0), "two": Color(1.0, 0.2, 0.7)},
	"golem": {"rank": 2, "act": "ram", "shape": "golem", "size": 1.4, "hp": 10, "shove": 18.0, "one": Color(0.05, 0.25, 0.7), "two": Color(1.0, 0.9, 0.1)},
	"stage_guardian": {"rank": 3, "act": "ram", "shape": "golem", "size": 2.6, "big": 2.6, "hp": 34, "hurt": 14, "shove": 22.0, "title": "STAGE GUARDIAN", "one": Color(0.1, 0.3, 0.8), "two": Color(1.0, 0.2, 0.5)},
	"crow": {"rank": 0, "act": "swarm", "shape": "crow", "size": 0.5, "big": 0.5, "hp": 1, "hurt": 3, "speed": 1.2, "flap": 0.9, "one": Color(0.04, 0.03, 0.04), "two": Color(1.0, 0.1, 0.05)},
	"doll": {"rank": 1, "act": "follow", "shape": "doll", "size": 0.95, "hp": 4, "one": Color(0.7, 0.55, 0.5), "two": Color(1.0, 0.1, 0.05)},
	"lanky": {"rank": 2, "act": "stalk", "shape": "lanky", "size": 1.4, "hp": 9, "hurt": 11, "speed": 1.2, "one": Color(0.05, 0.04, 0.05), "two": Color(1.0, 1.0, 1.0)},
	"tall_one": {"rank": 3, "act": "stalk", "shape": "lanky", "size": 2.8, "big": 2.8, "hp": 36, "hurt": 18, "speed": 1.2, "title": "THE TALL ONE", "one": Color(0.03, 0.02, 0.03), "two": Color(1.0, 0.1, 0.1)},
	"lancer": {"rank": 2, "act": "dive", "shape": "lancer", "size": 1.2, "hp": 8, "hurt": 12, "one": Color(0.55, 0.57, 0.62), "two": Color(1.0, 0.7, 0.1)},
	"bomber": {"rank": 1, "act": "ram", "shape": "bomber", "size": 1.0, "hp": 3, "shove": 20.0, "one": Color(0.12, 0.1, 0.1), "two": Color(1.0, 0.5, 0.05)},
	# ---- Crawling Out of Hell only (hand-built bodies, see hell_beasts.gd). Not in any zone pool.
	"skitter": {"rank": 1, "act": "skitter", "rig": "skitter", "size": 0.38, "hp": 2, "hurt": 4, "speed": 1.0, "one": Color(0.08, 0.06, 0.12), "two": Color(0.3, 1.0, 0.75)},
	"harvestman": {"rank": 2, "act": "hang", "rig": "harvestman", "size": 0.9, "hp": 9, "hurt": 10, "speed": 1.0, "one": Color(0.08, 0.06, 0.12), "two": Color(0.3, 1.0, 0.75)},
	"mantis": {"rank": 2, "act": "still", "rig": "mantis", "size": 1.1, "hp": 14, "hurt": 13, "speed": 1.0, "one": Color(0.08, 0.06, 0.12), "two": Color(0.3, 1.0, 0.75)},
	"centipede": {"rank": 2, "act": "coil", "rig": "centipede", "size": 0.55, "hp": 16, "hurt": 9, "speed": 1.0, "one": Color(0.08, 0.06, 0.12), "two": Color(0.6, 0.3, 1.0)},
	"deathmoth": {"rank": 1, "act": "flit", "rig": "deathmoth", "size": 0.6, "hp": 3, "hurt": 6, "speed": 1.0, "one": Color(0.2, 0.18, 0.3), "two": Color(0.3, 1.0, 0.75)},
	"hell_imp": {"rank": 2, "act": "imp", "rig": "hell_imp", "size": 1.0, "hp": 9, "hurt": 10, "burst": 2, "speed": 1.0, "one": Color(0.24, 0.1, 0.08), "two": Color(1.0, 0.3, 0.05)},
	"hell_crawler": {"rank": 2, "act": "crawl", "rig": "hell_crawler", "size": 1.1, "big": 1.3, "hp": 8, "hurt": 9, "speed": 1.0, "one": Color(0.13, 0.08, 0.08), "two": Color(1.0, 0.3, 0.05)},
	"flayed": {"rank": 2, "act": "flay", "rig": "flayed", "size": 1.45, "hp": 10, "hurt": 12, "speed": 1.0, "title": "THE FLAYED", "one": Color(0.38, 0.24, 0.2), "two": Color(1.0, 0.3, 0.05)},
	"abomination": {"rank": 3, "act": "stomp", "rig": "abomination", "size": 2.25, "hp": 40, "hurt": 16, "shove": 6.0, "speed": 1.0, "title": "THE ABOMINATION", "one": Color(0.24, 0.1, 0.08), "two": Color(1.0, 0.3, 0.05)},
	"spitter": {"rank": 2, "act": "gob", "rig": "spitter", "size": 1.2, "hp": 8, "hurt": 9, "burst": 1, "speed": 1.0, "one": Color(0.24, 0.1, 0.08), "two": Color(0.55, 0.62, 0.18)},
	"stalker": {"rank": 2, "act": "lurk", "rig": "stalker", "size": 1.2, "hp": 8, "hurt": 13, "speed": 1.0, "one": Color(0.07, 0.06, 0.07), "two": Color(0.55, 0.12, 0.05)},
	"hound": {"rank": 2, "act": "crawl", "rig": "hound", "size": 1.4, "big": 1.28, "hp": 9, "hurt": 11, "speed": 1.2, "one": Color(0.1, 0.06, 0.06), "two": Color(1.0, 0.3, 0.05)},
	# The hooded made flesh (sky/hell_beasts._cultist): slow, unstoppable, in groups. "steady": a hit does
	# not stagger it or knock it back.
	"cultist": {"rank": 2, "act": "cult", "rig": "cultist", "size": 1.1, "hp": 30, "hurt": 22, "speed": 1.0, "steady": true, "one": Color(0.035, 0.03, 0.06), "two": Color(0.5, 1.0, 0.85)},
	"mourner": {"rank": 2, "act": "lurk", "rig": "mourner", "size": 1.3, "hp": 12, "hurt": 14, "speed": 0.8, "one": Color(0.06, 0.05, 0.07), "two": Color(0.8, 0.12, 0.05)},
	"priest": {"rank": 3, "act": "gob", "rig": "priest", "size": 1.3, "hp": 14, "hurt": 10, "speed": 0.9, "one": Color(0.3, 0.04, 0.05), "two": Color(1.0, 0.4, 0.05)},
	"archfiend": {"rank": 4, "act": "boss", "rig": "archfiend", "size": 5.5, "hp": 190, "hurt": 13, "brood": "skitter", "title": "THE MOTHER OF EYES", "moves": ["rain", "charge", "ring", "summon", "slam"], "one": Color(0.25, 0.0, 0.0), "two": Color(1.0, 0.55, 0.0)},
	# The Hive's own (dream/foes.gd): the mantis, as big as a house.
	"queen": {"rank": 3, "act": "still", "rig": "mantis", "size": 2.9, "big": 2.6, "hp": 62, "hurt": 20, "speed": 1.0, "steady": true, "title": "THE QUEEN", "one": Color(0.08, 0.06, 0.12), "two": Color(1.0, 0.7, 0.2)},
	"jester": {"rank": 2, "act": "ride", "shape": "jester", "size": 1.35, "hp": 7, "hurt": 6, "one": Color(0.31,0.16,0.18), "two": Color(0.55,0.46,0.27)},
}

const SKY := ["plain", "jungle", "rave", "glitch", "rain", "snow", "psych", "arcade", "horror"]   # in the order of Biomes

const ZONES := {
	"rain": {"swarm": ["deadfish"], "usual": ["deadfish", "lancer", "bomber"], "elite": ["overseer"]},
	"snow": {"swarm": ["flurry"], "usual": ["yeti", "yeti", "shard", "shard", "manta", "moth"], "elite": ["winter_giant", "overseer"]},
	"psych": {"swarm": ["glimmer"], "usual": ["prism", "prism", "mandala", "jelly", "worm", "moth"], "elite": ["woofer", "overseer"]},
	"arcade": {"swarm": ["pixelbug"], "usual": ["golem", "sprite", "sprite", "static", "bomber"], "elite": ["stage_guardian", "brute"]},
	"horror": {"swarm": ["crow"], "usual": ["doll", "doll", "lanky", "lanky", "maw", "watcher"], "elite": ["tall_one", "reaper"]},
	"plain": {"swarm": ["mite"], "usual": ["manta", "manta", "eyebat", "eyebat", "gazer", "butt", "lancer", "bomber"], "elite": ["brute", "overseer"]},
	"jungle": {"swarm": ["gnat"], "usual": ["wasp", "wasp", "maw", "maw", "puff", "moth", "moth"], "elite": ["devourer", "overseer"]},
	"rave": {"swarm": ["spark"], "usual": ["jelly", "jelly", "bass", "worm", "dj", "dj", "moth"], "elite": ["woofer", "overseer"]},
	"glitch": {"swarm": ["spark"], "usual": ["watcher", "static", "static", "deadfish", "gazer", "lancer"], "elite": ["reaper", "brute"]},
	"caves": {"swarm": ["mite", "gnat"], "usual": ["crawler", "crawler", "gazer", "maw", "eyebat", "deadfish", "watcher"], "elite": ["devourer", "reaper", "overseer"]},
	"hell": {"swarm": ["ember"], "usual": ["imp", "imp", "butt", "eyebat", "crawler"], "elite": ["fiend", "brute", "devourer"]},
	"moon": {"swarm": ["spark"], "usual": ["jelly", "static", "gazer", "voidling"], "elite": ["overseer", "reaper"]},
	"space": {"swarm": ["spark", "mite"], "usual": ["voidling", "voidling", "static", "gazer", "deadfish"], "elite": ["overseer", "reaper", "brute"]},
}

# Added to a layer's own pool, so each zone keeps its own faces.
const NATIVES := {"caves": ["crawler"], "hell": ["imp", "imp"], "space": ["voidling"]}

const BOSS := {"rain": "boss_mask", "plain": "boss_skull", "jungle": "boss_maw", "rave": "boss_bass", "glitch": "boss_mask",
	"caves": "boss_warden", "hell": "boss_hell", "moon": "boss_moon", "space": "boss_void",
	"snow": "boss_moon", "psych": "boss_bass", "arcade": "boss_skull", "horror": "boss_warden"}
