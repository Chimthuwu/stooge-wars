extends RefCounted
# The body of every fighter that is not the first-person view: bots, other people and the preview in
# the menu. Nothing about a look changes how anyone plays, and everyone's hit capsule stays the same.
#
# THE SCHEMA IS APPEND-ONLY. The first seven slots are the original ones and keep their meaning:
#   [body, head, back, suit, trim, glow, figure]
# Everything after them is optional, so a six- or seven-value save, and a client that predates the
# extras, loads unchanged with the defaults. The extra slots are:
#   7 species  8 hair  9 hair colour  10 hair highlight  11 eye colour  12 eye shape
#   13 expression  14 makeup  15 lip colour
#   16 top  17 bottom  18 footwear  19 legwear  20 headwear  21 neckwear
#   22 skin  23 markings
#   24 bust  25 waist  26 hips  27 glutes  28 thighs  29 height  30 shoulders  31 muscle
#   32 bounce  33 ears  34 tail  35 horns  36 whiskers
# All of them are small integers into the lists below, so `clean()` validates them the same way, and
# `from_wire()` can carry them beside the original six without breaking an older client.
#
# Each joint carries at most two meshes: "suit" (vertex colours on one shared material) and "glow" (the
# team or chosen colour, on a material the owner can swap). Meshes are built once per look and shared.
# It faces -z and stands with its feet at 0. Feminine geometry lives in sky/beauty.gd.

const Sculpt = preload("res://sky/sculpt.gd")
const BodyMotion = preload("res://sky/body_motion.gd")
const Figure = preload("res://sky/figure_mesh.gd")
const Beauty = preload("res://sky/beauty.gd")

const KEYS := ["body", "head", "back", "suit", "trim", "glow", "figure",
	"species", "hair", "hair_colour", "hair_second", "eye_colour", "eye_shape", "expression", "makeup", "lip",
	"top", "bottom", "footwear", "legwear", "headwear", "neckwear", "skin", "markings",
	"bust", "waist", "hips", "glutes", "thighs", "height", "shoulders", "muscle", "bounce",
	"ears", "tail", "horns", "whiskers"]
const BODIES := ["TROOPER", "HEAVY", "SCOUT", "COVEN COAT", "BONES", "VALKYRIE", "AMAZON", "SIREN", "VENUS", "BOMBSHELL"]
const HEADS := ["VISOR HELM", "GAS MASK", "HOOD", "SKULL", "HORNED HELM", "MOHAWK", "LANTERN", "BUCKET", "WATCHER", "PLAITS", "SHORN", "MASQUE", "VEIL", "FACE"]
const BACKS := ["POWER PACK", "NOTHING", "CAPE", "MOTH WINGS", "BLADES", "ANTENNA", "CANDLE FRAME", "BONE WINGS", "BANNER", "JET VANES"]
const FIGURES := ["NATURAL", "SLIM", "ATHLETIC", "CURVY", "AMPLE", "HOURGLASS", "VOLUPTUOUS", "DANCER", "ABEGAO", "BOMBSHELL"]
const COLOURS := [["GRAPHITE", Color(0.19, 0.2, 0.24)], ["BONE", Color(0.74, 0.7, 0.6)], ["SOOT", Color(0.07, 0.065, 0.08)],
	["OLIVE", Color(0.29, 0.34, 0.16)], ["RUST", Color(0.46, 0.19, 0.09)], ["NAVY", Color(0.1, 0.17, 0.42)],
	["PLUM", Color(0.3, 0.1, 0.38)], ["CRIMSON", Color(0.5, 0.06, 0.1)], ["TEAL", Color(0.06, 0.33, 0.35)],
	["MUSTARD", Color(0.66, 0.5, 0.08)], ["ROSE", Color(0.75, 0.28, 0.48)], ["SNOW", Color(0.86, 0.88, 0.92)],
	["STEEL", Color(0.46, 0.5, 0.56)], ["CHAMPAGNE", Color(0.82, 0.72, 0.5)], ["ULTRAVIOLET", Color(0.36, 0.12, 0.62)],
	["JADE", Color(0.16, 0.5, 0.38)]]
const GLOWS := [["LIME", Color(0.45, 1.0, 0.12)], ["CYAN", Color(0.1, 0.85, 1.0)], ["MAGENTA", Color(1.0, 0.15, 0.75)],
	["AMBER", Color(1.0, 0.6, 0.05)], ["RED", Color(1.0, 0.1, 0.08)], ["VIOLET", Color(0.6, 0.25, 1.0)],
	["WHITE", Color(0.92, 0.96, 1.0)], ["SEAFOAM", Color(0.25, 1.0, 0.7)], ["GOLD", Color(1.0, 0.78, 0.2)],
	["ICE", Color(0.6, 0.9, 1.0)]]
const SPECIES := ["HUMAN", "CATGIRL"]
const HAIRS := ["BUILT IN", "LONG FLOW", "BOB", "PONYTAIL", "HIGH TAIL", "TWIN TAILS", "BRAIDS", "MESSY",
	"FRINGE", "SIDE SWEEP", "BUNS", "FUTURE", "CAT RUFF", "BOY CUT"]
const EYE_SHAPES := ["ROUND", "ALMOND", "CAT", "SHARP", "WIDE", "SLEEPY", "UPTURNED", "DOWNTURN", "HOODED", "DOE", "PHOENIX", "DRAGON", "STAR"]
const EXPRESSIONS := ["NEUTRAL", "UwU", "BLUSH", "WINK", "SMUG", "TEASE", "HEART EYES", "CAT", "CONFIDENT", "GRIN", "SEDUCE", "INVITE"]
const MAKEUPS := ["NONE", "LIGHT", "HEAVY", "SEDUCTIVE", "GOTH", "GLITTER", "NEON"]
const TOPS := ["BUILT IN", "BIKINI", "HALTER", "CORSET", "CROP TOP", "BODYSUIT", "ARMOUR BRA", "TANK", "OFF SHOULDER", "HARNESS", "SHEER", "BARE"]
const BOTTOMS := ["BUILT IN", "BIKINI", "MICRO SKIRT", "SHORTS", "ARMOUR SKIRT", "BELTED", "LEGGINGS", "SARONG", "BARE"]
const FOOTWEAR := ["BUILT IN", "COMBAT BOOTS", "HEELS", "THIGH BOOTS", "SNEAKERS", "BAREFOOT"]
const LEGWEAR := ["NONE", "STOCKINGS", "THIGH HIGHS", "FISHNETS", "KNEE HIGHS"]
const HEADWEAR := ["NONE", "CAT EARS", "HORNS", "ANTENNAE", "HALO", "VISOR", "CROWN", "BEANIE", "GLASSES", "FLOWER"]
const NECKWEAR := ["NONE", "CHOKER", "BELL", "PENDANT", "SCARF"]
const MARKINGS := ["NONE", "STRIPES", "SPOTS", "GLOW VEINS", "GRADIENT", "SCALES", "FRECKLES", "INK BANDS", "SUNBURST", "CHEVRONS"]
const EARS := ["HUMAN", "CAT", "FOLDED", "TUFTED", "ELF", "FINNED", "HARE"]
const TAILS := ["NONE", "CAT", "LONG CAT", "TIGER", "SPADE", "PLUME", "RINGTAIL"]
const HORNS := ["NONE", "CURLED", "STRAIGHT", "RAM", "ANTLER", "AERIAL", "LANCE", "IBEX", "CROWN"]
const WHISKERS := ["OFF", "ON"]
const STEPS := ["TINY", "PETITE", "SMALL", "SLIM", "AVERAGE", "FULL", "LARGE", "HUGE", "MAX"]
const SKINS := [["PORCELAIN", Color(0.95, 0.87, 0.83)], ["IVORY", Color(0.9, 0.8, 0.72)], ["FAIR", Color(0.83, 0.69, 0.6)],
	["WARM", Color(0.72, 0.54, 0.42)], ["HONEY", Color(0.64, 0.45, 0.32)], ["TAN", Color(0.56, 0.38, 0.28)],
	["BRONZE", Color(0.48, 0.31, 0.22)], ["UMBER", Color(0.4, 0.25, 0.17)], ["EBONY", Color(0.27, 0.16, 0.12)],
	["ROSE", Color(0.88, 0.62, 0.6)], ["LAVENDER", Color(0.72, 0.6, 0.82)], ["MINT", Color(0.6, 0.84, 0.74)],
	["PLUM", Color(0.5, 0.3, 0.55)], ["CYAN", Color(0.48, 0.72, 0.82)], ["PALE BLUE", Color(0.62, 0.72, 0.88)],
	["ASH", Color(0.52, 0.52, 0.56)]]
const HAIR_COLOURS := [["BLACK", Color(0.06, 0.05, 0.06)], ["ESPRESSO", Color(0.16, 0.1, 0.07)], ["CHESTNUT", Color(0.3, 0.16, 0.08)],
	["AUBURN", Color(0.42, 0.15, 0.07)], ["GOLD", Color(0.68, 0.48, 0.14)], ["PLATINUM", Color(0.86, 0.84, 0.78)],
	["SILVER", Color(0.62, 0.63, 0.68)], ["ROSE", Color(0.82, 0.35, 0.52)], ["CRIMSON", Color(0.62, 0.08, 0.18)],
	["VIOLET", Color(0.55, 0.25, 0.78)], ["CYAN", Color(0.2, 0.75, 0.9)], ["MINT", Color(0.35, 0.9, 0.6)],
	["BLUE", Color(0.15, 0.3, 0.72)], ["COPPER", Color(0.72, 0.32, 0.12)], ["WHITE", Color(0.94, 0.94, 0.96)],
	["NEON", Color(1.0, 0.2, 0.6)]]
const EYE_COLOURS := [["HAZEL", Color(0.42, 0.32, 0.14)], ["BROWN", Color(0.25, 0.15, 0.08)], ["GREEN", Color(0.2, 0.5, 0.25)],
	["BLUE", Color(0.2, 0.45, 0.75)], ["GREY", Color(0.5, 0.55, 0.58)], ["AMBER", Color(0.8, 0.5, 0.1)],
	["VIOLET", Color(0.55, 0.3, 0.75)], ["CRIMSON", Color(0.7, 0.1, 0.15)], ["CYAN", Color(0.2, 0.8, 0.9)],
	["GOLD", Color(0.9, 0.75, 0.2)], ["PINK", Color(0.9, 0.35, 0.6)], ["BLACK", Color(0.05, 0.05, 0.06)]]
const LIP_COLOURS := [["NUDE", Color(0.62, 0.38, 0.34)], ["ROSE", Color(0.72, 0.28, 0.34)], ["RED", Color(0.72, 0.08, 0.12)],
	["BERRY", Color(0.45, 0.08, 0.2)], ["PINK", Color(0.88, 0.4, 0.55)], ["PLUM", Color(0.36, 0.1, 0.3)],
	["CORAL", Color(0.85, 0.35, 0.28)], ["GOLD", Color(0.85, 0.68, 0.25)], ["BLACK", Color(0.08, 0.06, 0.08)],
	["GLOW", Color(0.3, 0.9, 0.9)]]
const SKIN := Color(0.56, 0.38, 0.28)
const HAIR := Color(0.13, 0.09, 0.075)
const LIP := Color(0.52, 0.12, 0.16)
const BLACK := Color(0.035, 0.032, 0.04)
const IVORY := Color(0.78, 0.73, 0.6)

static var cache: Dictionary = {}
static var suit_material_shared: StandardMaterial3D

static func suit_material() -> StandardMaterial3D:
	if not suit_material_shared:
		var made := StandardMaterial3D.new()
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.roughness = 0.62
		made.metallic = 0.18
		made.rim_enabled = true
		made.rim = 0.55
		made.rim_tint = 0.35
		# A little of its own light, so a dark suit is still a person in a dark room.
		made.emission_enabled = true
		made.emission = Color(0.035, 0.037, 0.045)
		suit_material_shared = made
	return suit_material_shared

static func counts() -> Array:
	return [BODIES.size(), HEADS.size(), BACKS.size(), COLOURS.size(), COLOURS.size(), GLOWS.size(), FIGURES.size(),
		SPECIES.size(), HAIRS.size(), HAIR_COLOURS.size(), HAIR_COLOURS.size(), EYE_COLOURS.size(), EYE_SHAPES.size(),
		EXPRESSIONS.size(), MAKEUPS.size(), LIP_COLOURS.size(),
		TOPS.size(), BOTTOMS.size(), FOOTWEAR.size(), LEGWEAR.size(), HEADWEAR.size(), NECKWEAR.size(),
		SKINS.size(), MARKINGS.size(),
		9, 9, 9, 9, 9, 9, 9, 9, 9,
		EARS.size(), TAILS.size(), HORNS.size(), WHISKERS.size()]

static func option_name(slot: int, value: int) -> String:
	match slot:
		0: return BODIES[value]
		1: return HEADS[value]
		2: return BACKS[value]
		3, 4: return COLOURS[value][0]
		5: return GLOWS[value][0]
		6: return FIGURES[value]
		7: return SPECIES[value]
		8: return HAIRS[value]
		9, 10: return HAIR_COLOURS[value][0]
		11: return EYE_COLOURS[value][0]
		12: return EYE_SHAPES[value]
		13: return EXPRESSIONS[value]
		14: return MAKEUPS[value]
		15: return LIP_COLOURS[value][0]
		16: return TOPS[value]
		17: return BOTTOMS[value]
		18: return FOOTWEAR[value]
		19: return LEGWEAR[value]
		20: return HEADWEAR[value]
		21: return NECKWEAR[value]
		22: return SKINS[value][0]
		23: return MARKINGS[value]
		24, 25, 26, 27, 28, 29, 30, 31, 32: return STEPS[clampi(value, 0, 8)]
		33: return EARS[value]
		34: return TAILS[value]
		35: return HORNS[value]
		36: return WHISKERS[value]
	return "?"

static func glow_of(look: Array) -> Color:
	return GLOWS[clean(look)[5]][1]

# The five feminine silhouettes take a figure; the rest are what they were.
static func is_feminine(body: int) -> bool:
	return body >= 5 and body <= 9

static func default_look() -> Array:
	return [0, 0, 0, 0, 12, 0, 0,
		0, 0, 1, 1, 0, 0, 0, 0, 1,
		0, 0, 0, 0, 0, 0, 5, 0,
		4, 4, 4, 4, 4, 4, 4, 4, 3,
		0, 0, 0, 0]

# Anything from a file or another machine is brought into range. Six or seven values is a look saved
# before the extras existed: it loads exactly as it was, and every extra takes its default.
static func clean(look) -> Array:
	var out := default_look()
	if look is Array and look.size() >= 6:
		var limits := counts()
		for i in mini(look.size(), out.size()):
			if look[i] is int or look[i] is float:
				out[i] = posmod(int(look[i]), limits[i])
	if not is_feminine(out[0]) and out[7] == 1:
		out[7] = 0
	return out

# What arrives over the network. `lk` is always the original six values, `lf` the figure, and `lx` the
# optional extras from slot 7 on. An older client sends no `lx` and still reads `lk` and `lf`; a newer
# one that receives no `lx` fills in the defaults, which draw the same character it always did.
static func from_wire(lk, lf = 0, lx = null) -> Array:
	var out := clean(lk)
	if lf is int or lf is float:
		out[6] = posmod(int(lf), FIGURES.size())
	if lx is Array or lx is PackedInt32Array or lx is PackedFloat32Array:
		var limits := counts()
		for i in mini(lx.size(), out.size() - 7):
			if lx[i] is int or lx[i] is float:
				out[7 + i] = posmod(int(lx[i]), limits[7 + i])
	return clean(out)

# Coherent rather than merely varied: a head that suits the silhouette, a free back, and two unlike
# colours. Feminine looks get a whole wardrobe, species and face worth looking through.
static func random_look(rng: RandomNumberGenerator) -> Array:
	var look := default_look()
	look[0] = rng.randi() % BODIES.size()
	if is_feminine(look[0]):
		# Mostly a face, so the surprise shows off the face, hair and expressions rather than a helmet.
		look[1] = [13, 9, 10, 12, 11, 5][rng.randi() % 6] if rng.randf() < 0.78 else rng.randi() % HEADS.size()
		look[6] = rng.randi() % FIGURES.size()
	else:
		look[1] = [0, 1, 4][rng.randi() % 3] if look[0] <= 1 else [2, 3, 4, 5, 6][rng.randi() % 5]
	look[2] = rng.randi() % BACKS.size()
	look[3] = rng.randi() % COLOURS.size()
	look[4] = rng.randi() % COLOURS.size()
	while look[4] == look[3]:
		look[4] = rng.randi() % COLOURS.size()
	look[5] = rng.randi() % GLOWS.size()
	look[7] = rng.randi_range(0, 1) if is_feminine(look[0]) else 0
	look[8] = rng.randi() % HAIRS.size()
	look[9] = rng.randi() % HAIR_COLOURS.size()
	look[10] = rng.randi() % HAIR_COLOURS.size()
	look[11] = rng.randi() % EYE_COLOURS.size()
	look[12] = rng.randi() % EYE_SHAPES.size()
	look[13] = rng.randi() % EXPRESSIONS.size()
	look[14] = rng.randi() % MAKEUPS.size()
	look[15] = rng.randi() % LIP_COLOURS.size()
	look[16] = rng.randi() % TOPS.size()
	look[17] = rng.randi() % BOTTOMS.size()
	look[18] = rng.randi() % FOOTWEAR.size()
	look[19] = rng.randi() % LEGWEAR.size()
	look[20] = rng.randi() % HEADWEAR.size()
	look[21] = rng.randi() % NECKWEAR.size()
	look[22] = rng.randi() % SKINS.size()
	look[23] = rng.randi() % MARKINGS.size()
	for i in range(24, 33):
		look[i] = rng.randi() % 9
	look[33] = rng.randi() % EARS.size()
	look[34] = rng.randi() % TAILS.size()
	look[35] = rng.randi() % HORNS.size()
	if look[7] == 1:
		look[33] = 1 + rng.randi() % 3
		look[34] = 1 + rng.randi() % 5
	look[36] = 1 if look[7] == 1 or look[33] in [1, 2, 3] or look[34] in [1, 2, 3] else 0
	# A separate hairstyle replaces the hair a face head already carries.
	if look[8] != 0 and look[1] in [9, 10, 11, 12]:
		look[1] = 13
	return look

# A bot's look comes from its place in the list, so every machine in a room sees the same one.
static func bot_look(index: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([index, 4177])
	var look := random_look(rng)
	look[0] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9][posmod(index, 10)]
	look[1] = [1, 0, 2, 3, 4, 5, 6, 7, 9, 12][posmod(index, 10)]
	look[6] = posmod(index * 3, FIGURES.size()) if is_feminine(look[0]) else 0
	if look[8] != 0 and look[1] in [9, 10, 11, 12]:
		look[1] = 13
	return look

# How a body is put together. Feminine bodies take the figure; the first five ignore it.
static func profile(body: int, figure: int) -> Dictionary:
	match body:
		0: return {"wide": 1.0, "thick": 1.0, "hip": 1.0, "waist": 1.0, "bust": 0.0}
		1: return {"wide": 1.22, "thick": 1.38, "hip": 1.05, "waist": 1.0, "bust": 0.0}
		2: return {"wide": 0.86, "thick": 0.8, "hip": 0.94, "waist": 0.95, "bust": 0.0}
		3: return {"wide": 0.95, "thick": 0.95, "hip": 1.0, "waist": 1.0, "bust": 0.0}
		4: return {"wide": 0.9, "thick": 0.55, "hip": 0.85, "waist": 0.9, "bust": 0.0}
	# VALKYRIE, AMAZON, SIREN, VENUS, BOMBSHELL: wide, thick, hip, waist, bust.
	# The bust is a size, not a hint: at 0.6 it is slight, at 2.2 it is deliberately over the top.
	var base: Array = [[1.0, 0.92, 1.1, 0.88, 0.6], [1.08, 1.14, 1.04, 0.92, 0.75],
		[0.97, 0.9, 1.24, 0.8, 0.95], [0.94, 0.88, 1.3, 0.72, 1.2],
		[1.0, 0.93, 1.26, 0.76, 1.5]][clampi(body - 5, 0, 4)]
	# hip, waist, bust. The first five are the original silhouettes, so an old save keeps its shape.
	var shape: Array = [[1.0, 1.0, 1.0], [0.92, 0.88, 0.86], [0.98, 1.0, 1.05], [1.06, 1.08, 1.3],
		[1.15, 1.2, 1.55], [1.16, 0.86, 1.45], [1.26, 1.04, 1.95], [1.02, 0.82, 1.08],
		[1.4, 0.9, 1.25], [1.32, 0.8, 2.15]][clampi(figure, 0, FIGURES.size() - 1)]
	var out := {"wide": base[0], "thick": base[1], "hip": base[2], "waist": base[3], "bust": base[4],
		"glute": base[2], "thigh": base[1], "shoulder": base[0], "muscle": 1.0, "height": 1.0}
	if figure > 0:
		out.hip *= shape[0]
		out.waist *= shape[1]
		out.bust *= shape[2]
	# How much of the hip width is carried at the back. ABEGAO is deliberately the glute-focused preset.
	var glute_f: float = [1.0, 0.9, 1.0, 1.05, 1.15, 1.2, 1.3, 1.05, 1.6, 1.35][clampi(figure, 0, FIGURES.size() - 1)]
	out.glute = out.hip * glute_f
	out.thigh = out.thick
	return out

# The independent proportion steps (slots 24-31) on top of the figure preset. Every slider is a step
# from TINY to MAX, so the same character is reproduced exactly on every machine.
static func proportions(look_in: Array) -> Dictionary:
	var look := clean(look_in)
	var out := profile(look[0], look[6])
	# The masculine bodies take the short return in profile(); fill in the keys the proportions use.
	if not out.has("glute"):
		out.glute = out.hip
	if not out.has("thigh"):
		out.thigh = out.thick
	if not out.has("shoulder"):
		out.shoulder = out.wide
	out.muscle = out.get("muscle", 1.0)
	out.height = out.get("height", 1.0)
	var female: bool = is_feminine(look[0])
	var bust_m: float = [0.45, 0.6, 0.75, 0.88, 1.0, 1.16, 1.36, 1.62, 1.9][clampi(look[24], 0, 8)]
	var waist_m: float = [1.26, 1.17, 1.09, 1.035, 1.0, 0.95, 0.89, 0.83, 0.77][clampi(look[25], 0, 8)]
	var hip_m: float = [0.82, 0.88, 0.94, 0.97, 1.0, 1.07, 1.15, 1.24, 1.34][clampi(look[26], 0, 8)]
	var glute_m: float = [0.66, 0.76, 0.86, 0.93, 1.0, 1.11, 1.24, 1.4, 1.56][clampi(look[27], 0, 8)]
	var thigh_m: float = [0.72, 0.8, 0.88, 0.94, 1.0, 1.09, 1.2, 1.34, 1.5][clampi(look[28], 0, 8)]
	var height_m: float = [0.92, 0.94, 0.96, 0.98, 1.0, 1.02, 1.04, 1.06, 1.09][clampi(look[29], 0, 8)]
	# Shoulders. The masculine bodies keep the frame multiplier they have always had: their shoulder
	# slider widens the whole upper body, and their geometry is not to change. A feminine body gets a
	# shoulder breadth of its own instead, so the slider moves the shoulder line without widening the
	# waist, pelvis or legs: `wide` is the archetype and figure width, and stays the width those are
	# built from. 1.0 sits at the middle of the slider.
	var shoulder_m: float = [0.82, 0.88, 0.94, 0.97, 1.0, 1.035, 1.064, 1.086, 1.10][clampi(look[30], 0, 8)]
	var female_shoulder_m: float = [0.90, 0.93, 0.96, 0.98, 1.0, 1.026, 1.048, 1.066, 1.080][clampi(look[30], 0, 8)]
	var muscle_m: float = [0.82, 0.88, 0.93, 0.97, 1.0, 1.045, 1.081, 1.11, 1.13][clampi(look[31], 0, 8)]
	out.height = height_m
	out.muscle = muscle_m
	out.thick *= muscle_m
	if female:
		out.shoulder = female_shoulder_m
		out.bust *= bust_m
		out.waist *= waist_m
		out.hip *= hip_m
		out.glute *= glute_m
		out.thigh *= thigh_m
	else:
		out.shoulder = shoulder_m
		out.wide *= shoulder_m
		out.hip *= hip_m
		out.thigh *= thigh_m
	return out

static func height_of(look: Array) -> float:
	return proportions(look).height

# Colours resolved from the palette slots. Skin and hair are vertex colours on the shared material;
# eyes and lips are drawn rather than lit, so they survive a dark arena.
static func palette(look_in: Array) -> Dictionary:
	var look := clean(look_in)
	var skin: Color = SKINS[look[22]][1]
	var hair: Color = HAIR_COLOURS[look[9]][1]
	return {
		"skin": skin,
		"hair": hair,
		"hair2": HAIR_COLOURS[look[10]][1],
		"hair_dark": hair.darkened(0.28),
		"eye": EYE_COLOURS[look[11]][1],
		"lip": LIP_COLOURS[look[15]][1],
		"horn": Color(0.86, 0.8, 0.68),
		"mark": skin.darkened(0.3),
		"light": skin.lightened(0.2),
	}

# ---------------------------------------------------------------- gender

static func is_female(look_in: Array) -> bool:
	if look_in is Array and not look_in.is_empty() and (look_in[0] is int or look_in[0] is float):
		return is_feminine(posmod(int(look_in[0]), BODIES.size()))
	return is_feminine(clean(look_in)[0])

static func gender_name(look_in: Array) -> String:
	return "FEMALE" if is_female(look_in) else "MALE"

# Switching gender keeps the rest of the look, so a player does not lose a face or outfit when comparing.
static func with_gender(look_in: Array, female: bool) -> Array:
	var out := clean(look_in)
	if female and not is_feminine(out[0]):
		out[0] = 9
		# A helmet hides the new face and hair; a first look at the feminine catalogue should show them.
		if out[1] in [0, 1, 2, 3, 4, 6, 7, 8]:
			out[1] = 9
	elif not female:
		if is_feminine(out[0]):
			out[0] = 0
		out[7] = 0
	return clean(out)

# ---------------------------------------------------------------- assembly

static func _joint(parent: Node3D, label: String, at: Vector3, turn: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = at
	node.rotation = turn
	parent.add_child(node)
	return node

# Hangs the two meshes a joint has under it. Returns the suit mesh (or null).
static func _dress(parent: Node3D, key: String, look: Array, paint: Material, build: Callable) -> MeshInstance3D:
	# Rigid parts are independent of the weighted torso. Keep them cached
	# across slider changes, especially the high-detail hair and face.
	var shape := look
	if key == "back":
		shape = look.slice(2, 5)
	elif key == "hair":
		shape = [look[2], look[8], look[9], look[10]]
	elif key == "head":
		shape = look.slice(0, 24) + look.slice(33)
	elif is_feminine(look[0]):
		match key:
			"l_fore", "r_fore":
				shape = [look[0], look[22]]
			"l_boot", "r_boot":
				shape = [look[0], look[3], look[4], look[6], look[18], look[22], look[28]]
	var id := "%s:%s" % [key, shape]
	if not cache.has(id):
		# A long session in the creator builds a new body for every click. Keep the cache useful but
		# bounded, so it cannot grow without end while nobody is closing the menu.
		if cache.size() > 700:
			cache.clear()
		var suit = Sculpt.new(float(hash(key) % 997))
		var glow = Sculpt.new(float(hash(key) % 991) + 1.0)
		build.call(suit, glow)
		var smooth_skin: bool = (key == "head" and look[1] in [5, 9, 10, 11, 12, 13]) or key == "hair" or (
			is_feminine(look[0]) and key in ["l_fore","r_fore","l_boot","r_boot"])
		cache[id] = [suit.to_mesh(Vector3.ZERO, smooth_skin) if suit.points.size() else null, glow.to_mesh() if glow.points.size() else null]
	var made: MeshInstance3D = null
	for i in 2:
		if cache[id][i] == null:
			continue
		var node := MeshInstance3D.new()
		node.name = key + ("Suit" if i == 0 else "Glow")
		node.mesh = cache[id][i]
		node.material_override = suit_material() if i == 0 else paint
		if i == 1:
			node.set_meta("team_colour", true)
		else:
			made = node
		parent.add_child(node)
	return made

# Builds the whole fighter under `rig` and returns its joints by name. Every body gets the same joints,
# so a feminine body and a masculine one hand the animator the same skeleton; the flexible ones are
# simply empty on a body that does not use them.
static func build(rig: Node3D, look_in: Array, paint: Material, adult_detail := false) -> Dictionary:
	var look := clean(look_in)
	var body: int = look[0]
	var female: bool = is_feminine(body)
	var suit: Color = COLOURS[look[3]][1]
	var trim: Color = COLOURS[look[4]][1]
	var p := proportions(look)
	var pa := palette(look)
	var wide: float = p.wide
	var parts := {}
	rig.scale = Vector3(1, p.height, 1)

	var torso := _joint(rig, "TorsoPivot", Vector3(0, 0.88, 0))
	parts.torso = torso
	parts.anatomy = null
	parts.torso_mesh = _dress(torso, "torso", look, paint, func(s, g): _torso(s, g, look, p, pa, suit, trim))
	_dress(torso, "back", look, paint, func(s, g): _back(s, g, look[2], suit, trim))
	var head := _joint(torso, "HeadPivot", Vector3(0, 0.46, 0))
	head.scale.y = 1.0 / p.height
	parts.head = head
	_dress(head, "head", look, paint, func(s, g): _head(s, g, look, p, pa, suit, trim))
	var hair := _joint(head, "HairPivot", Vector3.ZERO)
	hair.set_meta("flex", "hair")

	parts.hair = hair
	if look[8] != 0:
		_dress(hair, "hair", look, paint, func(s, g): Beauty.hair(s, g, look, pa))

	var hips := _joint(rig, "HipsPivot", Vector3.ZERO)
	parts.hips = hips
	if not female:
		_dress(hips, "hips", look, paint, func(s, g): _hips(s, g, look, p, pa, suit, trim))

	# Local spring pivots feed partial weights on the connected mesh.
	for side in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		var centre := Figure.chest(p)
		var bust := _joint(torso, ("Left" if side < 0.0 else "Right") + "BustPivot", Vector3(side * centre.x, centre.y, -0.055))
		parts[key + "_bust"] = bust


		var gx: float = 0.064 * wide * p.hip
		var glute := _joint(rig, ("Left" if side < 0.0 else "Right") + "GlutePivot", Vector3(side * gx, 0.7, 0.082))
		parts[key + "_glute"] = glute
		# The pelvis and glutes are fused into the connected base surface above.

	var tail := _joint(rig, "TailPivot", Vector3(0, 0.7, 0.12))
	tail.set_meta("flex", "tail")

	parts.tail = tail
	if look[34] != 0:
		_dress(tail, "tail", look, paint, func(s, g): Beauty.tail(s, g, look, pa))

	for side in [-1.0, 1.0]:
		var key := "l" if side < 0.0 else "r"
		# The surface generator and animation use the same shoulder measurement.
		var shoulder_x := Figure.socket(p)
		var shoulder := _joint(torso, ("Left" if side < 0.0 else "Right") + "ShoulderPivot", Vector3(side * shoulder_x, 0.34, 0))
		parts[key + "_shoulder"] = shoulder
		if female:
			shoulder.rotation.z = side * maxf(0.018, (Figure.hip(p) * 2.08 + 0.032 - shoulder_x) * 2.0)
		# A fixed bend under the joint the animation turns: the gun arm carries, the other hangs loose.
		# Small outboard offsets keep both masculine arms attached to their own shoulder sockets.
		var hold_offset := Vector3.ZERO if female else (Vector3(-0.08, 0, -0.13) if side < 0.0 else Vector3(0.08, 0, 0.02))
		var hold := _joint(shoulder, "Hold", hold_offset)
		if not female:
			_dress(hold, key + "_upper", look, paint, func(s, g): _upper_arm(s, g, look, p, pa, side, suit, trim))
		var elbow := _joint(hold, "ElbowPivot", Vector3(0, -0.24, 0), Vector3(0.45, 0, 0.05) if side < 0.0 else Vector3(1.25, 0, 0))
		parts[key + "_elbow"] = elbow
		_dress(elbow, key + "_fore", look, paint, func(s, g): _forearm(s, g, look, p, pa, suit, trim))

		var hip := _joint(rig, ("Left" if side < 0.0 else "Right") + "HipPivot", Vector3(side * (Figure.hip(p) if female else 0.11 * wide), 0.72, 0))
		parts[key + "_hip"] = hip
		if not female:
			_dress(hip, key + "_thigh", look, paint, func(s, g): _thigh(s, g, look, p, pa, suit, trim))
		var knee := _joint(hip, "KneePivot", Vector3(0, -0.32, 0))
		parts[key + "_knee"] = knee
		if not female:
			_dress(knee, key + "_shin", look, paint, func(s, g): _shin(s, g, look, p, pa, side, suit, trim))
		var foot := _joint(knee, "FootPivot", Vector3(0, -0.32, 0))
		parts[key + "_foot"] = foot
		_dress(foot, key + "_boot", look, paint, func(s, g): _boot(s, g, look, p, pa, suit, trim))

	# The gun, held level: it undoes the bend of the arm it hangs from.
	var gun := _joint(parts.r_elbow, "BotIonCarbine", Vector3(-0.04, -0.24, 0.0), Vector3(-1.55, 0, 0))
	parts.gun = gun
	_dress(gun, "gun", [0], paint, func(s, g): _gun(s, g))
	var muzzle := Marker3D.new()
	muzzle.name = "CarbineMuzzle"
	muzzle.position = Vector3(0, 0.01, -0.42)
	gun.add_child(muzzle)
	parts.muzzle = muzzle
	if female:
		Figure.attach(rig, parts, look, p, pa.skin, suit, trim, suit_material(), adult_detail)
		parts.anatomy.set_meta("motion", BodyMotion.new(parts, look))
	set_motion(parts, look[32])
	return parts

static func set_motion(parts: Dictionary, level: int) -> void:
	parts.hair.set_meta("gain", 0.35 + 0.08 * level)
	parts.tail.set_meta("gain", 0.6 + 0.05 * level)
	if parts.anatomy != null:
		parts.anatomy.get_meta("motion").influence = level / 8.0


# A simple walk for people driven by the network (bots have their own, in bot.gd). The secondary
# motion rides on top of it, so a remote body bounces exactly as a local one does.
static func animate(parts: Dictionary, state: Dictionary, velocity: Vector3, delta: float, detail: float = 1.0) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	var air := 1.0 if absf(velocity.y) > 2.5 else 0.0
	state.air = move_toward(state.get("air", 0.0), air, delta * 6.0)
	state.phase = state.get("phase", 0.0) + delta * speed * 2.2
	var swing: float = sin(state.phase) * 0.52 * clampf(speed / 6.0, 0.0, 1.0)
	for side in ["l", "r"]:
		var s := swing if side == "l" else -swing
		parts[side + "_hip"].rotation.x = lerpf(s, -0.4, state.air)
		parts[side + "_knee"].rotation.x = lerpf(maxf(0.0, -s), 0.8, state.air)
		parts[side + "_foot"].rotation.x = lerpf(-s * 0.25, 0.3, state.air)
		parts[side + "_shoulder"].rotation.x = -s * 0.2
	secondary(parts, state, velocity, delta, detail)

# Spring-driven secondary motion for the bust, the glutes, the hair and a tail. Each pivot is driven
# towards a small target by a damped spring and integrated with a capped step, so it is stable at any
# frame rate and settles instead of oscillating. `detail` lets a distant peer run at a cheaper setting.
static func secondary(parts: Dictionary, state: Dictionary, velocity: Vector3, delta_in: float, detail: float = 1.0) -> void:
	if parts.get("anatomy") != null:
		parts.anatomy.get_meta("motion").advance(parts, velocity, delta_in, detail)
	if detail <= 0.0:
		if parts.get("anatomy") != null:
			Figure.sync(parts)
		return
	var delta := clampf(delta_in, 1.0 / 240.0, 1.0 / 30.0)
	state.flex_time = state.get("flex_time", 0.0) + delta
	var t: float = state.flex_time
	var speed := Vector2(velocity.x, velocity.z).length()
	var prev: Vector3 = state.get("flex_prev", velocity)
	var accel := (velocity - prev) / delta
	state.flex_prev = velocity
	var drive := clampf(speed / 9.0, 0.0, 1.0)
	var bob := sin(t * 9.5) * drive * 0.11 * detail
	var lift := (clampf(-accel.y * 0.0014, -0.24, 0.34) + clampf(-velocity.y * 0.006, -0.16, 0.16)) * detail
	var sway := sin(t * 4.5) * drive * 0.07 * detail
	for key in ["hair", "tail"]:
		var node: Node3D = parts.get(key, null)
		if not is_instance_valid(node):
			continue
		var kind: String = node.get_meta("flex", "")
		if kind == "":
			continue
		var gain: float = node.get_meta("gain", 1.0)
		var target := Vector3.ZERO
		match kind:
			"hair":
				target = Vector3(lift * 0.4 - bob * 0.25, 0.0, sway)
			"tail":
				target = Vector3(bob * 0.15, 0.0, sin(t * 2.2) * 0.12 * detail)
		target *= gain
		var a: Vector3 = state.get(key + "a", Vector3.ZERO)
		var w: Vector3 = state.get(key + "w", Vector3.ZERO)
		# stiffness 110, damping 9: underdamped enough to jiggle, damped enough to settle in ~1 s.
		w += (-110.0 * a - 9.0 * w + target * 110.0) * delta
		a += w * delta
		if not (is_finite(a.x) and is_finite(a.y) and is_finite(a.z) and is_finite(w.x)):
			a = Vector3.ZERO
			w = Vector3.ZERO
		a = a.limit_length(0.7)
		w = w.limit_length(20.0)
		state[key + "a"] = a
		state[key + "w"] = w
		node.rotation.x = a.x
		node.rotation.z = a.z
	if parts.get("anatomy") != null:
		Figure.sync(parts)

# ---------------------------------------------------------------- the pieces

static func v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)

static func _limb(s, from: Vector3, to: Vector3, a: float, b: float, colour: Color) -> void:
	s.tube([[from, a, a], [from.lerp(to, 0.45), (a + b) * 0.55, (a + b) * 0.55], [to, b, b]], colour, 7)

static func _torso(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var body: int = look[0]
	var w: float = p.wide
	var dark := suit.darkened(0.45)
	if is_feminine(body):
		Beauty.markings(g, look, p)
		return
	if body == 4:   # bones: a spine, ribs and a heart that shines
		s.tube([[v(0, -0.14, 0.04), 0.05, 0.05], [v(0, 0.2, 0.08), 0.045, 0.045], [v(0, 0.48, 0.02), 0.04, 0.04]], IVORY, 6)
		for i in 5:
			var y := 0.05 + i * 0.075
			var r := 0.21 + 0.025 * sin(i * 0.9)
			for side in [-1.0, 1.0]:
				s.tube([[v(0, y + 0.02, 0.09), 0.022, 0.022], [v(side * r, y, 0.02), 0.022, 0.022], [v(side * r * 0.7, y - 0.03, -0.13), 0.018, 0.018], [v(side * 0.03, y - 0.04, -0.15), 0.012, 0.012]], IVORY, 5)
		s.loft([[v(0, 0.40, -0.121), 0.046, 0.026], [v(0, 0.30, -0.15), 0.033, 0.023],
			[v(0, 0.11, -0.15), 0.024, 0.02], [v(0, 0.015, -0.135), 0.01, 0.014]], IVORY, 8)
		for i in 6:
			s.loft([[v(0, -0.093 + i * 0.077, 0.048), 0.064, 0.053],
				[v(0, -0.065 + i * 0.077, 0.054), 0.051, 0.06]], IVORY.darkened(0.13), 7)
		for side in [-1.0, 1.0]:
			s.tube([[v(0, 0.42, -0.04), 0.025, 0.025], [v(side * 0.3, 0.36, 0), 0.03, 0.03]], IVORY, 5)
		g.blob(v(-0.04, 0.2, -0.03), v(0.07, 0.085, 0.06), Color.WHITE, 0.15, 3, 6)
		return
	# Waist to shoulders: a proper taper, broad at the top.
	s.tube([[v(0, -0.14, 0.01), 0.17 * w, 0.12 * w], [v(0, 0.08, 0.0), 0.19 * w, 0.13 * w], [v(0, 0.27, -0.01), 0.27 * w, 0.165 * w], [v(0, 0.4, 0.0), 0.28 * w, 0.15 * w], [v(0, 0.48, 0.0), 0.11, 0.09]], suit, 10)
	s.tube([[v(0, -0.1, 0.01), 0.182 * w, 0.132 * w], [v(0, -0.03, 0.01), 0.185 * w, 0.135 * w]], dark, 10)   # belt
	g.plate(v(0, -0.065, -0.135 * w), v(0.075, 0.045, 0.02), Color.WHITE, 0.0)
	match body:
		0:
			s.tube([[v(0, 0.406, 0), 0.213 * w, 0.155], [v(0, 0.36, -0.01), 0.284 * w, 0.18],
				[v(0, 0.244, -0.018), 0.254 * w, 0.178], [v(0, 0.162, -0.01), 0.22 * w, 0.154]], trim, 12)
			for i in 2:
				var y := 0.15 - i * 0.08
				s.tube([[v(0, y, 0), 0.222 * w, 0.161], [v(0, y - 0.067, 0), 0.196 * w, 0.148]], trim.darkened(0.18 + i * 0.16), 12)
			for side in [-1, 1]:
				g.tube([[v(0, 0.24, -0.199), 0.014, 0.012], [v(side * 0.11, 0.32, -0.175), 0.012, 0.012],
					[v(side * 0.16, 0.33, -0.15), 0.009, 0.009]], Color.WHITE, 5)
		1:
			s.loft([[v(0, 0.415, 0), 0.24 * w, 0.203], [v(0, 0.36, -0.02), 0.287 * w, 0.236],
				[v(0, 0.20, -0.017), 0.26 * w, 0.235], [v(0, 0.146, 0), 0.219 * w, 0.2, trim.darkened(0.24)]], trim, 10)
			s.loft([[v(0, 0.136, 0), 0.222 * w, 0.19], [v(0, 0.012, 0), 0.188 * w, 0.177]], trim.darkened(0.32), 10)
			s.tube([[v(0, 0.44, 0), 0.2, 0.16], [v(0, 0.53, 0.01), 0.17, 0.14]], trim.darkened(0.15), 9)   # gorget
			for i in 3:
				g.plate(v(-0.08 + i * 0.08, 0.27, -0.252), v(0.03, 0.14, 0.012), Color.WHITE, 0.0)
		2:
			for side in [-1.0, 1.0]:
				s.plate(v(side * 0.02, 0.21, -0.17 * w), v(0.055, 0.5, 0.03), trim, 0.03, v(-0.08, 0, side * 0.62))
			for i in 4:
				s.plate(v(-0.11 + i * 0.075, 0.12 + i * 0.055, -0.18), v(0.05, 0.075, 0.035), trim.darkened(0.35), 0.05, v(0, 0, -0.62))
			g.blob(v(0.0, 0.23, -0.175), v(0.035, 0.035, 0.02), Color.WHITE, 0.0, 3, 6)
		3:
			for side in [-1.0, 1.0]:
				s.plate(v(side * 0.1, 0.27, -0.16), v(0.09, 0.4, 0.025), trim, 0.04, v(-0.05, 0, side * -0.2))   # lapels
				s.spike(v(side * 0.12, 0.42, 0.04), v(side * 0.13, 0.2, 0.1), 0.06, suit.darkened(0.2), v(0, 0, 0.04), 4, 0.35)   # collar
			for i in 4:
				g.blob(v(0, 0.3 - i * 0.085, -0.17 + i * 0.008), v(0.018, 0.018, 0.012), Color.WHITE, 0.0, 2, 6)

static func _hips(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var body: int = look[0]
	var w: float = p.wide
	var dark := suit.darkened(0.45)
	if body == 4:
		s.tube([[v(0, 0.68, 0.02), 0.11, 0.06], [v(0, 0.76, 0.02), 0.19, 0.08], [v(0, 0.82, 0.03), 0.07, 0.05]], IVORY, 8)
		return
	if is_feminine(body):
		return
	s.tube([[v(0, 0.66, 0.01), 0.13 * w, 0.1 * w], [v(0, 0.74, 0.01), 0.18 * w, 0.125 * w], [v(0, 0.8, 0.01), 0.17 * w, 0.12 * w]], dark, 10)
	if body == 3:   # the coat's skirt, open at the front
		var last_top := Vector3.ZERO
		var last_hem := Vector3.ZERO
		for i in 19:
			var a := 0.55 + i * (TAU - 1.1) / 18.0
			var out := v(sin(a), 0, -cos(a))
			var top := v(out.x * 0.19 * w, 0.80, out.z * 0.14)
			var hem := v(out.x * 0.355 * w, 0.205 + 0.09 * cos(a), out.z * 0.325)
			hem += out * (0.024 if i % 2 == 0 else 0.0)
			if i > 0:
				var cloth := suit.darkened(0.13 * (i % 2))
				s._tri(last_top, top, hem, cloth, cloth, cloth, v(0, 0.5, 0))
				s._tri(last_top, hem, last_hem, cloth, cloth, cloth, v(0, 0.5, 0))
				s.tube([[last_hem, 0.009, 0.009], [hem, 0.009, 0.009]], trim, 4)
			if i in [0, 18]:
				s.tube([[top, 0.02, 0.02], [hem, 0.016, 0.016]], trim, 6)
				g.blob(hem, Vector3.ONE * 0.022, Color.WHITE, 0, 4, 6)
			last_top = top
			last_hem = hem
	elif body == 0 or body == 1:
		for side in [-1.0, 1.0]:
			s.plate(v(side * 0.18 * w, 0.71, -0.02), v(0.08, 0.15, 0.17), trim.darkened(0.2), 0.08, v(0, 0, side * 0.2))
	elif body == 2:
		s.plate(v(0.2, 0.7, 0.02), v(0.07, 0.12, 0.13), trim.darkened(0.3), 0.08)

static func _upper_arm(s, g, look: Array, p: Dictionary, pa: Dictionary, side: float, suit: Color, trim: Color) -> void:
	var body: int = look[0]
	var t: float = p.thick
	if body == 4:
		_limb(s, v(0, 0, 0), v(0, -0.24, 0), 0.035, 0.028, IVORY)
		s.blob(v(0, 0, 0), v(0.055, 0.055, 0.055), IVORY, 0.1, 3, 6)
		_limb(s, Vector3.ZERO, v(-side * 0.095, 0.025, 0.13 if side < 0 else -0.02), 0.031, 0.026, IVORY)
		return
	if is_feminine(body):
		return
	# Bridge the fixed outboard hold back to its moving socket, including the carry offset.
	var carry := Vector3(-side * 0.08, 0, 0.13 if side < 0 else -0.02)
	s.tube([[carry, 0.062 * t, 0.06 * t], [carry * 0.5, 0.076 * t, 0.072 * t], [Vector3.ZERO, 0.07 * t, 0.074 * t]], suit.darkened(0.24), 9)
	s.loft([[v(0, 0.03, 0), 0.068 * t, 0.071 * t], [v(0, -0.073, 0), 0.081 * t, 0.084 * t],
		[v(0, -0.15, 0), 0.07 * t, 0.076 * t], [v(0, -0.24, 0), 0.054 * t, 0.06 * t]], suit, 10)
	s.blob(v(0, -0.24, 0), v(0.055, 0.057, 0.057) * t, BLACK, 0.0, 5, 9)
	if body == 0 or body == 1:
		var big := 1.0 if body == 0 else 1.55
		s.tube([[v(0, 0.094 * big, 0), 0.064 * big, 0.068 * big], [v(0, 0.055, 0), 0.113 * big, 0.132 * big],
			[v(side * 0.015, -0.025, 0), 0.11 * big, 0.13 * big], [v(side * 0.015, -0.043, 0), 0.10 * big, 0.116 * big, trim.darkened(0.33)]], trim, 10)
		g.plate(v(side * 0.025, 0.094 * big, 0), v(0.05 * big, 0.015, 0.12 * big), Color.WHITE, 0.0, v(0, 0, side * -0.25))
		if body == 1:
			for i in 3:
				s.spike(v(side * 0.1, 0.11, -0.09 + i * 0.09), v(side * 0.1, 0.11, 0), 0.028, IVORY)
	else:
		if body == 2:
			s.loft([[v(0, 0.08, 0), 0.033, 0.052], [v(0, 0.04, 0), 0.087, 0.097],
				[v(0, -0.021, 0), 0.087, 0.083], [v(0, -0.047, 0), 0.07, 0.07]], trim, 8)
		else:
			s.loft([[v(0, 0.10, 0), 0.048, 0.067], [v(0, 0.04, 0), 0.105, 0.118],
				[v(0, -0.084, 0), 0.119, 0.113, trim]], suit, 9)
		g.tube([[v(0, -0.1, 0), 0.068 * t, 0.068 * t], [v(0, -0.13, 0), 0.067 * t, 0.067 * t]], Color.WHITE, 8)

static func _forearm(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var body: int = look[0]
	var t: float = p.thick
	if body == 4:
		_limb(s, v(0.02, 0, 0), v(0.01, -0.22, 0), 0.02, 0.018, IVORY)
		_limb(s, v(-0.02, 0, 0), v(-0.01, -0.22, 0), 0.018, 0.016, IVORY)
		s.blob(v(0, -0.25, 0), v(0.04, 0.045, 0.035), IVORY, 0.2, 3, 6)
		return
	if is_feminine(body):
		Beauty.hand(s, pa.skin)
		return
	_limb(s, v(0, 0.01, 0), v(0, -0.2, 0), 0.056 * t, 0.042 * t, suit.darkened(0.2))
	if body == 3:
		s.tube([[v(0, -0.02, 0), 0.06, 0.06], [v(0, -0.19, 0), 0.095, 0.095]], suit, 8)   # wide sleeve
	else:
		s.tube([[v(0, -0.07, 0), 0.066 * t, 0.066 * t], [v(0, -0.18, 0), 0.058 * t, 0.058 * t]], trim, 8)
		g.plate(v(0, -0.12, -0.064 * t), v(0.025, 0.07, 0.012), Color.WHITE, 0.0)
	Beauty.hand(s, BLACK)

static func _thigh(s, _g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var body: int = look[0]
	var t: float = p.thick
	if body == 4:
		_limb(s, v(0, 0, 0), v(0, -0.32, 0), 0.042, 0.032, IVORY)
		return
	if is_feminine(body):
		return
	s.loft([[v(0, 0.036, 0), 0.087 * t, 0.095 * t], [v(0, -0.066, 0), 0.102 * t, 0.109 * t],
		[v(0, -0.19, -0.006), 0.091 * t, 0.096 * t], [v(0, -0.32, 0), 0.062 * t, 0.069 * t]], suit.darkened(0.12), 10)
	if body == 1:
		s.loft([[v(0, -0.065, -0.01), 0.11 * t, 0.119 * t], [v(0, -0.115, -0.012), 0.114 * t, 0.121 * t],
			[v(0, -0.235, -0.015), 0.091 * t, 0.10 * t, trim.darkened(0.26)]], trim, 9)
	elif body == 2:
		s.tube([[v(0, -0.17, 0), 0.09 * t, 0.09 * t], [v(0, -0.21, 0), 0.088 * t, 0.088 * t]], trim.darkened(0.3), 8)

static func _shin(s, g, look: Array, p: Dictionary, pa: Dictionary, side: float, suit: Color, trim: Color) -> void:
	var body: int = look[0]
	var t: float = p.thick
	if body == 4:
		_limb(s, v(0, 0, 0), v(0, -0.32, 0), 0.034, 0.024, IVORY)
		s.blob(v(0, 0, -0.01), v(0.05, 0.05, 0.05), IVORY, 0.15, 3, 6)
		return
	if is_feminine(body):
		return
	s.loft([[v(0, 0.023, 0), 0.066 * t, 0.073 * t], [v(0, -0.10, 0.012), 0.074 * t, 0.081 * t],
		[v(0, -0.21, 0.005), 0.06 * t, 0.064 * t], [v(0, -0.34, 0), 0.046 * t, 0.047 * t]], suit.darkened(0.25), 10)
	if body == 0 or body == 1:
		s.tube([[v(0, -0.06, -0.008), 0.08 * t, 0.084 * t], [v(0, -0.2, -0.006), 0.082 * t, 0.09 * t], [v(0, -0.31, 0), 0.062 * t, 0.064 * t]], trim, 8)
		s.blob(v(0, -0.005, -0.055 * t), v(0.058, 0.062, 0.042), trim.darkened(0.3), 0.08, 3, 7)
		g.plate(v(side * 0.02, -0.17, -0.094 * t), v(0.02, 0.11, 0.012), Color.WHITE, 0.0, v(0, 0, side * 0.18))
	else:
		for i in 3:
			s.tube([[v(0, -0.12 - i * 0.065, 0), 0.066 * t + 0.008, 0.066 * t + 0.008], [v(0, -0.14 - i * 0.065, 0), 0.064 * t + 0.008, 0.064 * t + 0.008]], trim, 8)

static func _boot(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var body: int = look[0]
	var t: float = p.thick
	if body == 4:
		for i in 3:
			s.tube([[v(0, -0.01, 0.02), 0.022, 0.022], [v((i - 1) * 0.05, -0.06, -0.16), 0.012, 0.012]], IVORY, 5)
		return
	if is_feminine(body):
		Beauty.boot(s, g, look, p, pa, suit, trim)
		return
	s.tube([[v(0, -0.035, 0.07), 0.062 * t, 0.042], [v(0, -0.025, -0.01), 0.074 * t, 0.056], [v(0, -0.043, -0.12), 0.07 * t, 0.038], [v(0, -0.055, -0.175), 0.035, 0.022]], BLACK, 8)
	s.plate(v(0, -0.078, -0.045), v(0.14 * t, 0.022, 0.26), trim.darkened(0.55), 0.03)
	g.plate(v(0, -0.02, 0.078), v(0.05, 0.018, 0.012), Color.WHITE, 0.0)

static func _head(s, g, look: Array, p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var kind: int = look[1]
	var neck_colour: Color = pa.skin if is_feminine(look[0]) else BLACK
	s.tube([[v(0, -0.02, 0), 0.062, 0.062], [v(0, 0.07, 0), 0.056, 0.056]], neck_colour, 8)   # neck
	if kind == 13:
		Beauty.head(s, g, look, p, pa, suit, trim)
		_head_extras(s, g, look, p, pa, suit, trim)
		return
	match kind:
		0:   # visor helm
			s.loft([[v(0, 0.32, 0), 0.065, 0.084], [v(0, 0.28, 0), 0.135, 0.14],
				[v(0, 0.225, 0), 0.155, 0.17], [v(0, 0.12, 0.018), 0.14, 0.143],
				[v(0, 0.046, 0), 0.10, 0.093]], trim, 12)
			s.plate(v(0, 0.165, -0.135), v(0.21, 0.085, 0.07), BLACK, 0.04)
			g.plate(v(0, 0.175, -0.172), v(0.17, 0.028, 0.012), Color.WHITE, 0.0)
			s.plate(v(0, 0.085, -0.12), v(0.13, 0.06, 0.08), suit.darkened(0.2), 0.08)
			s.plate(v(0, 0.33, 0.02), v(0.03, 0.035, 0.2), suit, 0.05)
		1:   # gas mask
			s.blob(v(0, 0.17, 0.015), v(0.14, 0.16, 0.15), suit.darkened(0.3), 0.04, 5, 10)
			s.blob(v(0, 0.14, -0.09), v(0.105, 0.115, 0.08), BLACK, 0.03, 4, 9)
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.058, 0.18, -0.15), v(0.045, 0.045, 0.022), trim.darkened(0.2), 0.0, 3, 8)
				g.blob(v(side * 0.058, 0.18, -0.168), v(0.028, 0.028, 0.012), Color.WHITE, 0.0, 3, 8)
				s.tube([[v(side * 0.06, 0.075, -0.13), 0.042, 0.042], [v(side * 0.11, 0.04, -0.175), 0.048, 0.048]], trim, 8)
		2:   # hood over a shadow
			s.blob(v(0, 0.18, 0.045), v(0.165, 0.185, 0.17), suit, 0.08, 5, 10)
			s.spike(v(0, 0.29, 0.08), v(0, 0.02, 0.2), 0.09, suit, v(0, -0.08, 0), 6)
			for side in [-1.0, 1.0]:
				s.tube([[v(0, 0.34, -0.07), 0.035, 0.035], [v(side * 0.13, 0.25, -0.1), 0.04, 0.04], [v(side * 0.12, 0.08, -0.09), 0.035, 0.035], [v(side * 0.03, 0.01, -0.08), 0.02, 0.02]], trim.darkened(0.15), 6)
			s.blob(v(0, 0.17, -0.06), v(0.11, 0.13, 0.08), Color(0.01, 0.008, 0.014), 0.0, 4, 9)
			for side in [-1.0, 1.0]:
				g.blob(v(side * 0.042, 0.19, -0.142), v(0.019, 0.011, 0.008), Color.WHITE, 0.0, 2, 6)
		3:   # skull
			s.loft([[v(0, 0.1, -0.03), 0.078, 0.102], [v(0, 0.178, -0.006), 0.132, 0.147],
				[v(0, 0.242, 0), 0.13, 0.142], [v(0, 0.309, 0.014), 0.094, 0.095],
				[v(0, 0.334, 0.02), 0.046, 0.063]], IVORY, 12)
			s.blob(v(0, 0.11, -0.07), v(0.085, 0.07, 0.075), IVORY, 0.08, 4, 8)
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.052, 0.19, -0.128), v(0.042, 0.036, 0.022), BLACK, 0.06, 3, 7)
				g.blob(v(side * 0.052, 0.19, -0.148), v(0.016, 0.016, 0.008), Color.WHITE, 0.0, 2, 6)
			s.blob(v(0, 0.135, -0.146), v(0.016, 0.022, 0.01), BLACK, 0.0, 2, 5)
			for i in 6:
				s.plate(v(-0.045 + i * 0.018, 0.082, -0.14), v(0.012, 0.032, 0.012), IVORY.lightened(0.1), 0.02)
		4:   # horned helm
			s.blob(v(0, 0.18, 0.005), v(0.148, 0.155, 0.16), trim.darkened(0.25), 0.05, 5, 9)
			s.plate(v(0, 0.14, -0.14), v(0.19, 0.11, 0.05), BLACK, 0.05)
			s.plate(v(0, 0.2, -0.158), v(0.022, 0.19, 0.03), trim, 0.03)
			for side in [-1.0, 1.0]:
				s.tube([[v(side * 0.12, 0.23, 0), 0.045, 0.045], [v(side * 0.25, 0.27, -0.01), 0.033, 0.033], [v(side * 0.29, 0.38, -0.04), 0.018, 0.018], [v(side * 0.26, 0.47, -0.09), 0.0, 0.0]], IVORY, 6)
				g.plate(v(side * 0.055, 0.15, -0.172), v(0.052, 0.016, 0.01), Color.WHITE, 0.0, v(0, 0, side * 0.28))
		5:   # mohawk, bare face
			Beauty.skull(s, look, pa)
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.128, 0.16, 0), v(0.022, 0.034, 0.024), pa.skin, 0.05, 3, 6)
			for i in 7:
				var a := -1.0 + i * 0.36
				var from := v(0, 0.17 + cos(a) * 0.14, sin(a) * 0.12)
				g.spike(from, v(0, cos(a), sin(a)) * (0.14 - 0.008 * absi(i - 3)), 0.032, Color.WHITE, v(0, 0, 0.03), 4, 0.45)
		6:   # lantern
			for side in [-1.0, 1.0]:
				for front in [-1.0, 1.0]:
					s.tube([[v(side * 0.11, 0.07, front * 0.11), 0.016, 0.016], [v(side * 0.11, 0.3, front * 0.11), 0.016, 0.016]], trim.darkened(0.3), 5)
			s.plate(v(0, 0.065, 0), v(0.27, 0.035, 0.27), trim.darkened(0.3), 0.02)
			s.plate(v(0, 0.315, 0), v(0.29, 0.04, 0.29), trim.darkened(0.3), 0.02)
			s.spike(v(0, 0.33, 0), v(0, 0.14, 0), 0.14, trim.darkened(0.4), Vector3.ZERO, 4)
			g.blob(v(0, 0.19, 0), v(0.07, 0.1, 0.07), Color.WHITE, 0.2, 4, 7)
		7:   # bucket
			s.blob(v(0, 0.15, 0.0), v(0.11, 0.13, 0.12), pa.skin, 0.04, 4, 9)
			s.tube([[v(0, 0.12, 0), 0.162, 0.162], [v(0, 0.36, 0), 0.128, 0.128]], trim, 10)
			s.tube([[v(0, 0.115, 0), 0.172, 0.172], [v(0, 0.14, 0), 0.17, 0.17]], trim.lightened(0.15), 10)
			s.tube([[v(-0.155, 0.2, 0), 0.01, 0.01], [v(-0.16, 0.02, -0.12), 0.01, 0.01], [v(0, -0.01, -0.15), 0.01, 0.01], [v(0.16, 0.02, -0.12), 0.01, 0.01], [v(0.155, 0.2, 0), 0.01, 0.01]], BLACK, 5)
			g.plate(v(0, 0.2, -0.158), v(0.15, 0.022, 0.012), Color.WHITE, 0.0)

		8:   # watcher: one great eye in a socket of dark plates
			s.blob(v(0, 0.18, 0.02), v(0.15, 0.16, 0.14), suit.darkened(0.35), 0.1, 4, 9)
			s.blob(v(0, 0.18, -0.07), v(0.118, 0.11, 0.09), IVORY.lightened(0.2), 0.0, 6, 12)
			g.blob(v(0, 0.18, -0.152), v(0.052, 0.052, 0.014), Color.WHITE, 0.0, 4, 12)
			s.blob(v(0, 0.18, -0.166), v(0.015, 0.042, 0.006), BLACK, 0.0, 4, 8)
			for side in [-1.0, 1.0]:
				s.tube([[v(-0.14, 0.18, -0.09), 0.012, 0.012], [v(-0.07, 0.18 + side * 0.1, -0.14), 0.03, 0.02], [v(0.07, 0.18 + side * 0.1, -0.14), 0.03, 0.02], [v(0.14, 0.18, -0.09), 0.012, 0.012]], trim.darkened(0.2), 6)
			for i in 5:
				var a := -0.9 + i * 0.45
				s.spike(v(sin(a) * 0.13, 0.18 + cos(a) * 0.14, -0.03), v(sin(a) * 0.09, cos(a) * 0.09, 0.0), 0.016, BLACK)
		9:   # plaits: a heavy fringe, a face, and a braid down either side of it
			Beauty.skull(s, look, pa)
			s.blob(v(0, 0.29, 0.03), v(0.145, 0.1, 0.14), pa.hair, 0.08, 4, 9)
			s.loft([[v(0, 0.31, -0.03), 0.112, 0.101], [v(0, 0.249, -0.05), 0.127, 0.103]], pa.hair, 14)
			for side in [-1.0, 1.0]:
				s.blob(v(side * 0.127, 0.17, 0.0), v(0.022, 0.033, 0.024), pa.skin, 0.05, 3, 6)
				# The braid, banded with the trim colour.
				s.tube([[v(side * 0.115, 0.23, 0.04), 0.045, 0.03], [v(side * 0.165, 0.05, 0.02), 0.05, 0.035], [v(side * 0.145, -0.15, -0.02), 0.042, 0.03], [v(side * 0.12, -0.27, -0.04), 0.02, 0.015]], pa.hair, 6, 0.1)
				for k in 3:
					s.tube([[v(side * 0.157, 0.13 - k * 0.09, 0.012), 0.05, 0.034], [v(side * 0.154, 0.12 - k * 0.09, 0.012), 0.048, 0.033]], trim, 6)
		10:   # shorn: close-cropped, the scalp showing through, one lit ring in an ear
			Beauty.skull(s, look, pa)
			s.blob(v(0, 0.245, 0.03), v(0.132, 0.085, 0.13), pa.hair, 0.12, 4, 9)
			for i in 9:
				var a := -1.25 + i * 0.31
				s.spike(v(sin(a) * 0.115, 0.3, cos(a) * 0.115 + 0.02), v(sin(a) * 0.025, 0.055, cos(a) * 0.025), 0.017, pa.hair.darkened(0.2))
			for side in [-1.0, 1.0]:
				g.blob(v(side * 0.125, 0.135, -0.01), v(0.016, 0.016, 0.006), Color.WHITE, 0.0, 2, 6)
		11:   # masque: a bare face behind a band of black, and painted lips
			Beauty.skull(s, look, pa)
			s.blob(v(0, 0.28, 0.04), v(0.14, 0.1, 0.135), pa.hair, 0.09, 4, 9)   # hair drawn up
			s.tube([[v(-0.125, 0.2, -0.06), 0.048, 0.032], [v(0, 0.2, -0.135), 0.058, 0.03], [v(0.125, 0.2, -0.06), 0.048, 0.032]], BLACK, 6)
			for side in [-1.0, 1.0]:
				g.blob(v(side * 0.052, 0.202, -0.142), v(0.026, 0.014, 0.008), Color.WHITE, 0.0, 3, 7)
				s.blob(v(side * 0.052, 0.202, -0.15), v(0.006, 0.011, 0.004), BLACK, 0.0, 2, 5)
				s.spike(v(side * 0.03, 0.14, -0.12), v(side * 0.028, -0.004, -0.01), 0.012, pa.lip, Vector3.ZERO, 4)   # a painted point at each corner
			s.tube([[v(-0.035, 0.132, -0.127), 0.017, 0.008], [v(0.035, 0.132, -0.127), 0.017, 0.008]], pa.lip, 5)
		12:   # veil: a circlet, and a fall of cloth at either side of the face
			Beauty.skull(s, look, pa)
			s.blob(v(0, 0.27, 0.03), v(0.14, 0.1, 0.135), pa.hair, 0.08, 4, 9)
			s.tube([[v(-0.14, 0.31, 0.02), 0.018, 0.018], [v(0, 0.35, -0.05), 0.018, 0.018], [v(0.14, 0.31, 0.02), 0.018, 0.018]], trim, 5)
			g.blob(v(0, 0.35, -0.05), v(0.017, 0.017, 0.012), Color.WHITE, 0.0, 2, 6)
			for side in [-1.0, 1.0]:
				s.sheet(v(side * 0.125, 0.3, 0.0), [v(side * 0.17, 0.14, -0.06), v(side * 0.2, 0.0, 0.04), v(side * 0.15, -0.12, 0.08)], suit.lightened(0.08), 0.008)

	# A face with drawn eyes, brows and lips, shared by every bare-faced head, so eye colour,
	# expression and makeup mean the same thing whichever face a player starts from.
	if kind in [5, 9, 10, 12]:
		Beauty.face(s, g, look, pa)
	_head_extras(s, g, look, p, pa, suit, trim)

# Ears, horns, a hat, a collar and whiskers sit on every head, helmet or not, so a catgirl in a visor
# still has her ears. The head itself is drawn by the case above.
static func _head_extras(s, g, look: Array, _p: Dictionary, pa: Dictionary, suit: Color, trim: Color) -> void:
	var kind: int = look[1]
	if look[33] == 0 and kind in [5, 9, 10, 11, 12, 13]:
		for side in [-1.0, 1.0]:
			s.blob(v(side * 0.115, 0.175, 0.005), v(0.018, 0.03, 0.022), pa.skin, 0.04, 3, 6)
	Beauty.ears(s, g, look, pa)
	Beauty.horns(s, g, look, pa)
	Beauty.headwear(s, g, look, pa, suit, trim)
	Beauty.neckwear(s, g, look, pa, suit, trim)
	Beauty.whiskers(s, look, pa)

static func _back(s, g, kind: int, suit: Color, trim: Color) -> void:
	match kind:
		0:
			# Tapered spine, two armoured cells and exposed vent slots.
			s.loft([[v(0, 0.385, 0.14), 0.078, 0.07], [v(0, 0.31, 0.146), 0.128, 0.09],
				[v(0, 0.153, 0.142), 0.107, 0.082], [v(0, 0.082, 0.127), 0.066, 0.056]], suit.darkened(0.4), 8)
			for side in [-1.0, 1.0]:
				var x: float = side * 0.10
				s.loft([[v(x * 0.82, 0.368, 0.169), 0.033, 0.043], [v(x, 0.325, 0.18), 0.051, 0.058],
					[v(x * 0.96, 0.194, 0.172), 0.044, 0.055], [v(x * 0.77, 0.123, 0.158), 0.027, 0.042]], trim, 8)
				s.plate(v(x, 0.252, 0.229), v(0.057, 0.102, 0.014), suit.darkened(0.52), 0.005)
				for i in 3:
					s.plate(v(x, 0.222 + i * 0.03, 0.237), v(0.054, 0.011, 0.01), trim, 0.003)
				g.blob(v(x * 0.77, 0.125, 0.164), v(0.024, 0.015, 0.03), Color.WHITE, 0.0, 2, 8)
			s.plate(v(0, 0.26, 0.232), v(0.076, 0.14, 0.02), trim.darkened(0.46), 0.014)
			g.plate(v(0, 0.26, 0.245), v(0.023, 0.087, 0.012), Color.WHITE, 0.003)
		2:   # cape: ragged strips off the shoulders
			for i in 6:
				var x := -0.22 + i * 0.088
				var drop := 0.95 + 0.22 * fposmod(sin(i * 5.3), 1.0)
				s.tube([[v(x * 0.8, 0.43, 0.13), 0.055, 0.012], [v(x, 0.0, 0.25), 0.062, 0.012], [v(x * 1.35, 0.43 - drop, 0.31), 0.04, 0.008]], suit.darkened(0.12 * (i % 2)), 4)
			g.blob(v(-0.19, 0.43, 0.14), v(0.028, 0.028, 0.028), Color.WHITE, 0.0, 3, 6)
			g.blob(v(0.19, 0.43, 0.14), v(0.028, 0.028, 0.028), Color.WHITE, 0.0, 3, 6)
		3:   # moth wings, folded back
			for side in [-1.0, 1.0]:
				var root := v(side * 0.07, 0.34, 0.17)
				var edge: Array = [v(side * 0.5, 0.82, 0.32), v(side * 0.72, 0.5, 0.36), v(side * 0.55, 0.2, 0.33), v(side * 0.62, -0.12, 0.34), v(side * 0.25, -0.3, 0.28), v(side * 0.1, 0.06, 0.22)]
				s.sheet(root, edge, suit.lightened(0.12), 0.008)
				for tip in [edge[0], edge[1], edge[3], edge[4]]:
					s.tube([[root, 0.018, 0.018], [tip, 0.004, 0.004]], trim.darkened(0.3), 4)
				g.blob(v(side * 0.46, 0.5, 0.33), v(0.05, 0.065, 0.012), Color.WHITE, 0.0, 3, 8)
				g.blob(v(side * 0.4, 0.02, 0.325), v(0.026, 0.026, 0.01), Color.WHITE, 0.0, 3, 8)
		4:   # crossed blades
			for side in [-1.0, 1.0]:
				var from := v(side * -0.24, -0.02, 0.19 + side * 0.02)
				var to := v(side * 0.27, 0.66, 0.19 + side * 0.02)
				s.tube([[from, 0.032, 0.012], [from.lerp(to, 0.62), 0.042, 0.012]], trim.lightened(0.2), 4)
				s.tube([[from.lerp(to, 0.64), 0.022, 0.022], [to, 0.022, 0.022]], BLACK, 6)
				s.tube([[from.lerp(to, 0.63) + v(side * 0.06, -0.05, 0), 0.016, 0.016], [from.lerp(to, 0.63) - v(side * 0.06, -0.05, 0), 0.016, 0.016]], trim, 5)
				g.blob(to, v(0.028, 0.028, 0.028), Color.WHITE, 0.0, 3, 6)
		5:   # antenna mast
			s.plate(v(0, 0.22, 0.19), v(0.24, 0.26, 0.09), trim.darkened(0.35), 0.07)
			s.tube([[v(0.08, 0.3, 0.22), 0.014, 0.014], [v(0.11, 1.02, 0.25), 0.007, 0.007]], BLACK, 5)
			s.tube([[v(-0.07, 0.34, 0.22), 0.012, 0.012], [v(-0.13, 0.72, 0.27), 0.006, 0.006]], BLACK, 5)
			g.blob(v(0.11, 1.04, 0.25), v(0.028, 0.028, 0.028), Color.WHITE, 0.0, 3, 6)
			g.blob(v(-0.13, 0.74, 0.27), v(0.018, 0.018, 0.018), Color.WHITE, 0.0, 3, 6)
		6:   # a frame of lit candles, as a pilgrim carries them
			s.tube([[v(-0.2, -0.02, 0.2), 0.02, 0.02], [v(-0.2, 0.5, 0.21), 0.02, 0.02]], trim.darkened(0.45), 6)
			s.tube([[v(0.2, -0.02, 0.2), 0.02, 0.02], [v(0.2, 0.5, 0.21), 0.02, 0.02]], trim.darkened(0.45), 6)
			for y in [0.06, 0.45]:
				s.tube([[v(-0.3, y, 0.22), 0.018, 0.018], [v(0.3, y, 0.22), 0.018, 0.018]], trim.darkened(0.45), 6)
			for i in 5:
				var x := -0.27 + i * 0.135
				var high := 0.09 + 0.07 * fposmod(sin(i * 8.1), 1.0)
				s.tube([[v(x, 0.47, 0.22), 0.024, 0.024], [v(x, 0.47 + high, 0.22), 0.021, 0.021]], IVORY, 7)
				g.spike(v(x, 0.485 + high, 0.22), v(0, 0.07, 0), 0.019, Color.WHITE)
		7:   # bone wings: fans of spars, with nothing stretched over them
			for side in [-1.0, 1.0]:
				var root := v(side * 0.1, 0.34, 0.16)
				for k in 4:
					var a := 0.3 + k * 0.3
					var tip := v(side * (0.34 + 0.3 * sin(a)), 0.52 + 0.5 * cos(a), 0.3 + 0.09 * k)
					s.tube([[root, 0.032, 0.024], [root.lerp(tip, 0.55) + v(0, 0.05, 0), 0.022, 0.016], [tip, 0.0, 0.0]], IVORY, 5)
					s.spike(tip, (tip - root).normalized() * 0.12, 0.014, IVORY)
				g.blob(root, v(0.026, 0.026, 0.026), Color.WHITE, 0.0, 3, 6)
		8:   # banner: a standard, and the rag of it
			s.tube([[v(0, -0.15, 0.2), 0.022, 0.022], [v(0, 1.15, 0.24), 0.018, 0.018]], trim.darkened(0.4), 6)
			for i in 5:
				var y := 0.42 + i * 0.15
				s.sheet(v(0, y, 0.235), [v(0.03, y + 0.02, 0.235), v(0.23 - 0.02 * i, y - 0.02, 0.28), v(0.12, y - 0.11, 0.25)], suit.darkened(0.05 * (i % 3)), 0.008)
			g.plate(v(0, 1.16, 0.24), v(0.05, 0.03, 0.02), Color.WHITE, 0.0)
		9:   # jet vanes: two slanted blocks, lit at the bottom
			for side in [-1.0, 1.0]:
				s.plate(v(side * 0.16, 0.3, 0.24), v(0.11, 0.34, 0.09), trim.darkened(0.3), 0.06, v(0.12, 0, side * 0.18))
				g.plate(v(side * 0.16, 0.13, 0.235), v(0.07, 0.03, 0.02), Color.WHITE, 0.0)

static func _gun(s, g) -> void:
	var steel := Color(0.17, 0.18, 0.21)
	s.plate(v(0, 0.0, 0.01), v(0.07, 0.1, 0.34), steel, 0.04)
	s.plate(v(0, -0.02, 0.21), v(0.055, 0.08, 0.12), steel.darkened(0.3), 0.05)   # stock
	s.plate(v(0, -0.09, 0.07), v(0.04, 0.1, 0.055), BLACK, 0.05, v(0.25, 0, 0))   # grip
	s.plate(v(0, -0.085, -0.07), v(0.045, 0.11, 0.065), steel.lightened(0.15), 0.04, v(-0.2, 0, 0))
	s.tube([[v(0, 0.012, -0.15), 0.026, 0.026], [v(0, 0.012, -0.4), 0.02, 0.02]], steel.lightened(0.25), 8)
	for z in [-0.36, -0.3, -0.24]:
		s.tube([[v(0, 0.012, z), 0.037, 0.037], [v(0, 0.012, z + 0.018), 0.037, 0.037]], steel, 8)
	g.plate(v(0, 0.056, -0.04), v(0.022, 0.014, 0.22), Color.WHITE, 0.0)
	g.blob(v(0, 0.012, -0.405), v(0.012, 0.012, 0.012), Color.WHITE, 0.0, 2, 6)
