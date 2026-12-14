extends RefCounted
# The colour journey, in one place (ART_DIRECTION.md). Colour is earned: the start is
# drained, one accent arrives at a time as you go further out or higher, each biome has
# one signature colour, the depths drain to dread, and only the moon and the planets get
# full neon. Anything that wants a colour or a strength asks here.

# Grounded colours of the world itself.
const RUST := Color(0.46, 0.25, 0.12)
const BONE := Color(0.6, 0.57, 0.48)
const BARK := Color(0.19, 0.135, 0.085)
const MOSS := Color(0.14, 0.21, 0.08)
# The jungle city's canopy. Several greens rather than one: deep forest for the mass of the crown,
# emerald for the leaves that catch the light, olive for the older ones and a dark teal for the
# wet side of a tree, so a forest of them has depth instead of one flat green.
const CANOPY := Color(0.045, 0.135, 0.048)
const EMERALD := Color(0.075, 0.255, 0.095)
const OLIVE := Color(0.20, 0.225, 0.062)
const LEAF_TEAL := Color(0.038, 0.155, 0.125)
const MOSS_WET := Color(0.075, 0.16, 0.06)
const CONCRETE := Color(0.24, 0.23, 0.21)
const BLOOD := Color(0.22, 0.012, 0.01)
const FLESH := Color(0.36, 0.12, 0.1)

# Accents in the order they are met: how far along (0..1) each one first appears.
const ACCENTS := [
	[0.0, Color(0.72, 0.46, 0.16)],   # tired sodium lamps
	[0.2, Color(0.46, 0.6, 0.18)],    # sick green
	[0.42, Color(0.56, 0.2, 0.52)],   # bruise
	[0.65, Color(0.24, 0.68, 0.6)],   # cold verdigris
]
# One signature each: plain, jungle, rave, glitch.
const SIGNATURE := [Color(0.72, 0.46, 0.16), Color(0.4, 0.6, 0.14), Color(0.68, 0.14, 0.5), Color(0.58, 0.74, 0.7), Color(0.34, 0.54, 0.78), Color(0.7, 0.85, 0.95), Color(0.9, 0.3, 0.85), Color(0.1, 0.85, 0.5), Color(0.6, 0.06, 0.08)]
const SKY_MOST := 0.45       # the most colour the open sky ever gets
const FAR_OUT := 800.0       # metres from home, sideways, to the end of the road
const FAR_UP := 600.0        # or this far above it
# The picture's own range. The start is grey, but grey enough to see the stone: at 0.68 the whole
# city read as pale lavender and the concrete lost what little colour it had.
const DRAINED := 0.86
const EARNED := 1.12

static var best := 0.0       # the furthest you have been this visit

static func reset() -> void:
	best = 0.0

# 0 at the start, 1 a long way out or up. The same for everyone at the same place.
static func along(at: Vector3, home: Vector3) -> float:
	var out := (Vector2(at.x - home.x, at.z - home.z).length() - 60.0) / FAR_OUT
	return clampf(maxf(out, (at.y - home.y - 30.0) / FAR_UP), 0.0, 1.0)

# The newest accent open at this point of the road.
static func accent(t: float) -> Color:
	var found: Color = ACCENTS[0][1]
	for entry in ACCENTS:
		if t >= entry[0]:
			found = entry[1]
	return found

# A platform's lip: mostly worn metal, sometimes one of the accents met by there.
static func trim(at: Vector3, home: Vector3, biome: int, rng: RandomNumberGenerator) -> Color:
	var t := along(at, home)
	var roll := rng.randf()
	if biome != 0:
		return SIGNATURE[biome] * (0.5 + 0.3 * t) if roll < 0.45 else CONCRETE * 1.3
	if roll < 0.55:
		return RUST if roll < 0.3 else CONCRETE * 1.4
	var open: Array = ACCENTS.filter(func(a): return t >= a[0])
	# The newest one is the one you notice.
	var pick: Color = open[-1][1] if roll > 0.75 else open[rng.randi() % open.size()][1]
	return pick * (0.6 + 0.35 * t)

# How much colour and strangeness the whole picture may have where you are: 0 drained,
# 1 full psychedelia. earned: on the moon or a planet.
static func vivid(at: Vector3, home: Vector3, earned: bool) -> float:
	if earned:
		return 1.0
	if at.y < 14.0:
		return 0.06
	var here := along(at, home)
	best = maxf(best, here)
	return SKY_MOST * maxf(here, best * 0.6)

static func saturation(v: float) -> float:
	return lerpf(DRAINED, EARNED, v)
