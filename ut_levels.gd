extends RefCounted
# Reconstructions of classic Unreal Tournament arenas, built in the same shape as
# DeadhallLevel and ExtraLevels: original geometry, materials and light, but the route
# structure, sightlines and landmarks of the maps they are named after.
#
#   FACE    (CTF-Face / Facing Worlds)  two towers, one high bridge, a void between
#   DECK    (DM-Deck16)                 industrial hall, toxic sump, catwalk ring
#   PHOBOS  (DM-Phobos)                 station atrium round a reactor well
#
# Each returns the arena_info dictionary game.gd expects (spawns, pickups, pads, ramps,
# nav graph), so the existing selection, spawning, bot and multiplayer code work unchanged.

const Builder := preload("res://arena_builder.gd")

const FACE := 7
const DECK := 8
const PHOBOS := 9
const FIRST := FACE
const COUNT := 3

# Colour is a way to tell one end of a map from the other, so it stays restrained:
# sodium on one side, a cold violet on the other, and the shared space in between.
const WARM := Color(1.0, 0.86, 0.68)
const COLD := Color(0.74, 0.80, 1.0)
const SODIUM := Color(1.0, 0.63, 0.30)
const VIOLET_LIGHT := Color(0.62, 0.47, 1.0)
const CYAN_LIGHT := Color(0.42, 0.82, 1.0)

# ------------------------------------------------------------------------- small parts

static func _slab(root: Node3D, label: String, x0: float, x1: float, z0: float, z1: float, top: float, thick: float, mat: StandardMaterial3D) -> StaticBody3D:
	return Builder.add_box(root, label, Vector3((x0 + x1) * 0.5, top - thick * 0.5, (z0 + z1) * 0.5), Vector3(absf(x1 - x0), thick, absf(z1 - z0)), mat)

static func _wall_x(root: Node3D, label: String, x: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D, thick := 1.0) -> StaticBody3D:
	return Builder.add_box(root, label, Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(thick, y1 - y0, absf(z1 - z0)), mat)

static func _wall_z(root: Node3D, label: String, z: float, x0: float, x1: float, y0: float, y1: float, mat: StandardMaterial3D, thick := 1.0) -> StaticBody3D:
	return Builder.add_box(root, label, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z), Vector3(absf(x1 - x0), y1 - y0, thick), mat)

static func _post(root: Node3D, label: String, at: Vector3, wide: float, tall: float, mat: StandardMaterial3D) -> StaticBody3D:
	return Builder.add_box(root, label, at + Vector3(0, tall * 0.5, 0), Vector3(wide, tall, wide), mat)

# A walkable ramp: the slab's top face passes through both points, so it lands flush with
# the decks it joins. Add to arena_info.ramps so bots know it as a route.
static func _ramp(root: Node3D, label: String, entry: Vector3, landing: Vector3, width: float, mat: StandardMaterial3D, trim: StandardMaterial3D = null) -> Dictionary:
	if absf(landing.x - entry.x) > absf(landing.z - entry.z):
		Builder.add_ramp_x(root, label, entry, landing, width, mat)
	else:
		Builder.add_ramp(root, label, entry, landing, width, mat, trim)
	return {"entry": entry, "landing": landing}

static func _pad(root: Node3D, at: Vector3, target: Vector3, impulse: float, glow: StandardMaterial3D, base: StandardMaterial3D, light_color: Color, radius := 2.0) -> Dictionary:
	Builder._build_jump_pad_mesh(root, at, glow, base, light_color)
	return {"pos": at, "target_deck": target, "impulse": impulse, "radius": radius}

static func _light(root: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	root.add_child(lamp)

static func _rail(root: Node3D, label: String, x0: float, x1: float, z: float, y: float, mat: StandardMaterial3D, tall := 1.0) -> void:
	Builder.add_box(root, label, Vector3((x0 + x1) * 0.5, y + tall * 0.5, z), Vector3(absf(x1 - x0), tall, 0.22), mat)

static func _rail_z(root: Node3D, label: String, x: float, z0: float, z1: float, y: float, mat: StandardMaterial3D, tall := 1.0) -> void:
	Builder.add_box(root, label, Vector3(x, y + tall * 0.5, (z0 + z1) * 0.5), Vector3(0.22, tall, absf(z1 - z0)), mat)

static func _fence(root: Node3D, half: Vector2, heights: Array, top: float, net := false) -> void:
	Builder._add_fence(root, half, heights, 15.0, net)
	var fence := root.get_node_or_null("Fence")
	if fence:
		fence.set("top", top)

# A hanging cable run between two points, at a given sag: the cheapest way to make a
# ceiling feel used.
static func _cable(root: Node3D, from: Vector3, to: Vector3, sag: float, radius := 0.06) -> void:
	var last := from
	for i in range(1, 9):
		var t := i / 8.0
		var next := from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var mesh := Builder.add_detail_cylinder(root, "Cable", (last + next) * 0.5, radius, radius, last.distance_to(next), Builder.dress_material("cable"))
		var along := next - last
		if along.length() > 0.01:
			var up := along.normalized()
			var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
			mesh.transform = Transform3D(Basis(side, up, side.cross(up)), (last + next) * 0.5)
		last = next

# =========================================================================== Facing Worlds
#
# CTF-Face read as a deathmatch arena: two towers facing each other over open space, a
# single long bridge at mid height, and a thin lower causeway under it. The towers are
# mirrors, each with a ground hall, a mid deck at the bridge, and a top floor whose
# balcony looks straight down the bridge at the far tower's balcony.

static func build_face(root: Node3D) -> Dictionary:
	var steel_warm := Builder.quake_material("tech", WARM)
	var steel_cold := Builder.quake_material("tech", COLD)
	var deck := Builder.quake_material("floor")
	var brick := Builder.quake_material("stone")
	var trim := Builder.quake_material("trim")
	var slit := Builder.quake_material("rust")
	var neon_cyan := Builder.neon_material(CYAN_LIGHT, 1.8)
	var neon_amber := Builder.neon_material(SODIUM, 2.0)
	var neon_violet := Builder.neon_material(VIOLET_LIGHT, 2.0)
	var hazard := Builder.palette_material("hazard")

	var ramps: Array = []
	var pads: Array = []

	# ---- the bridge: one deck from tower to tower, a raised centre platform, a void below
	_slab(root, "Bridge", -4.0, 4.0, -46.0, 46.0, 10.0, 0.7, deck)
	Builder.add_detail(root, "BridgeEdgeW", Vector3(-4.12, 9.6, 0), Vector3(0.2, 0.5, 92.0), neon_cyan)
	Builder.add_detail(root, "BridgeEdgeE", Vector3(4.12, 9.6, 0), Vector3(0.2, 0.5, 92.0), neon_cyan)
	for z in range(-44, 45, 8):
		Builder.add_detail(root, "BridgeRib", Vector3(0, 9.25, float(z)), Vector3(7.4, 0.3, 0.4), trim)
	# Low parapets, broken at the centre platform so the bridge can be fought across.
	for side: float in [-1.0, 1.0]:
		_rail_z(root, "BridgeRail", side * 4.25, 6.0, 45.6, 10.0, trim, 0.95)
		_rail_z(root, "BridgeRail", side * 4.25, -45.6, -6.0, 10.0, trim, 0.95)
		Builder.add_detail(root, "BridgeRailGlow", Vector3(side * 4.36, 11.02, 25.8), Vector3(0.1, 0.08, 39.0), neon_cyan)
		Builder.add_detail(root, "BridgeRailGlow", Vector3(side * 4.36, 11.02, -25.8), Vector3(0.1, 0.08, 39.0), neon_cyan)

	# Centre platform: the contested high point, with cover and the portal module.
	_slab(root, "BridgeCentre", -6.0, 6.0, -5.0, 5.0, 10.7, 0.6, trim)
	for x: float in [-5.4, 5.4]:
		for z: float in [-4.4, 4.4]:
			Builder.add_box(root, "CentrePylon", Vector3(x, 4.6, z), Vector3(0.8, 11.6, 0.8), steel_warm if x > 0 else steel_cold)
			Builder.add_detail(root, "CentrePylonLamp", Vector3(x, 10.4, z), Vector3(0.9, 0.25, 0.9), neon_amber if x > 0 else neon_violet)
	for side: float in [-1.0, 1.0]:
		_rail_z(root, "CentreRail", side * 6.0, -4.6, 4.6, 10.7, hazard, 0.9)
	Builder.add_detail(root, "CentreStripe", Vector3(0, 10.74, 0), Vector3(11.2, 0.06, 1.2), hazard)

	# ---- the lower causeway: a thin, railless deck under the bridge. Falling is death.
	_slab(root, "Causeway", -2.6, 2.6, -46.0, 46.0, 0.0, 0.8, Builder.quake_material("floor", COLD))
	Builder.add_detail(root, "CausewayEdgeW", Vector3(-2.7, -0.1, 0), Vector3(0.14, 0.14, 92.0), hazard)
	Builder.add_detail(root, "CausewayEdgeE", Vector3(2.7, -0.1, 0), Vector3(0.14, 0.14, 92.0), hazard)
	# Cover on the low route: crates and ducting a player can work along.
	for z: float in [-30.0, -14.0, 16.0, 32.0]:
		var flip := 1.0 if z > 0 else -1.0
		Builder.add_box(root, "CausewayCrate", Vector3(1.5 * flip, 1.0, z), Vector3(2.0, 2.0, 2.0), Builder.quake_material("crate"))
		Builder.add_box(root, "CausewayBox", Vector3(-1.5 * flip, 0.6, z + 3.0), Vector3(1.4, 1.2, 1.2), slit)
	# Keel wedges under the causeway, so it reads as built, not placed.
	for z in range(-40, 41, 10):
		Builder.add_detail_cylinder(root, "CausewayKeel", Vector3(0, -1.6, float(z)), 0.2, 1.7, 2.6, steel_cold)
		Builder.add_detail(root, "CausewayLamp", Vector3(0, -0.35, float(z)), Vector3(1.2, 0.12, 0.5), neon_cyan)

	# ---- two mirrored towers
	for side: float in [1.0, -1.0]:
		var warm := side > 0
		var hull := steel_warm if warm else steel_cold
		var glow := neon_amber if warm else neon_violet
		var lamp := SODIUM if warm else VIOLET_LIGHT
		var z0 := 46.0 * side
		var z1 := 70.0 * side
		var zmin := minf(z0, z1)
		var zmax := maxf(z0, z1)
		var z_bal := 40.0 * side
		var z_balr := 42.0 * side
		var z_gal := 44.0 * side
		var z_grail := 47.0 * side
		var z_rampb := 48.0 * side
		var z_padland := 50.0 * side
		var z_cable2 := 52.0 * side
		var z_mid := 56.0 * side
		var z_spire := 58.0 * side
		var z_grime := 60.0 * side
		var z_top := 62.0 * side
		var z_pad := 64.0 * side
		var z_bunks := 66.0 * side
		var z_halle := 68.0 * side
		var tag := "N" if warm else "S"

		# Floors and walls.
		_slab(root, "TowerFloor" + tag, -20.0, 20.0, zmin, zmax, 0.0, 1.0, Builder.quake_material("floor", WARM if warm else COLD))
		_wall_x(root, "TowerSide" + tag, -20.5, zmin - 0.5, zmax + 0.5, 0.0, 26.0, hull, 1.0)
		_wall_x(root, "TowerSide" + tag, 20.5, zmin - 0.5, zmax + 0.5, 0.0, 26.0, hull, 1.0)
		_wall_z(root, "TowerBack" + tag, z1 + 0.5 * side, -21.0, 21.0, 0.0, 26.0, hull, 1.0)
		# Front wall: a ground arch onto the causeway, a mid arch onto the bridge, and a
		# wide top window onto the balcony. The far tower is visible through all three.
		Builder.add_wall(root, "TowerFront" + tag, "z", z0 - 0.6, z0 + 0.6, -20.0, 20.0, 0.0, 26.0, [
			{"lo": -5.0, "hi": 5.0, "sill": 0.0, "top": 4.6},
			{"lo": -14.0, "hi": 14.0, "sill": 9.6, "top": 13.2},
			{"lo": -18.0, "hi": 12.0, "sill": 20.0, "top": 23.4},
		], hull)
		# Buttresses: the vertical ribs that give the tower its silhouette from outside.
		for x: float in [-17.0, -10.0, -3.0, 4.0, 11.0, 18.0]:
			Builder.add_box(root, "Buttress" + tag, Vector3(x, 13.0, z0 - 0.55 * side), Vector3(1.3, 26.0, 1.1), slit)
			Builder.add_detail(root, "ButtressLamp" + tag, Vector3(x, 24.5, z0 - 1.2 * side), Vector3(0.5, 0.3, 0.15), glow)
		# A recessed band at each level, in the tower's own colour.
		for y: float in [4.8, 14.0]:
			Builder.add_detail(root, "Band" + tag, Vector3(0, y, z0 - 0.75 * side), Vector3(35.0, 0.16, 0.16), glow)

		# Interior levels.
		_slab(root, "MidDeck" + tag, -20.0, 20.0, minf(z0, z_mid), maxf(z0, z_mid), 10.0, 0.6, deck)
		_slab(root, "TopDeck" + tag, -20.0, 20.0, minf(z_top, z1), maxf(z_top, z1), 20.0, 0.6, deck)
		_slab(root, "Gallery" + tag, -20.0, -16.0, minf(z_bal, z1), maxf(z_bal, z1), 20.0, 0.6, deck)
		_slab(root, "Balcony" + tag, -16.0, 16.0, minf(z_bal, z0), maxf(z_bal, z0), 20.0, 0.6, trim)
		for bx: float in [-12.0, -4.0, 4.0, 12.0]:
			Builder.add_detail(root, "BalconyBrace" + tag, Vector3(bx, 17.9, 43.25 * side),
				Vector3(0.38, 6.7, 0.38), trim, Vector3(-0.967 * side, 0.0, 0.0))
		for x: float in [-12.0, 0.0, 12.0]:
			Builder.add_detail(root, "BalconyBracket" + tag, Vector3(x, 18.4, z0 - 3.0 * side), Vector3(1.0, 3.2, 0.8), slit)

		# Underside structure, columns and lamps.
		for x: float in [-10.0, 10.0]:
			Builder.add_box(root, "HallColumn" + tag, Vector3(x, 5.0, z_padland), Vector3(1.5, 10.0, 1.5), hull)
			Builder.add_detail(root, "HallColumnLamp" + tag, Vector3(x, 9.4, z_padland), Vector3(1.7, 0.2, 1.7), glow)
		Builder.add_detail(root, "MidKerb" + tag, Vector3(0, 9.78, z_mid), Vector3(40.0, 0.44, 0.5), trim)
		Builder.add_detail(root, "TopKerb" + tag, Vector3(0, 19.78, z_top), Vector3(40.0, 0.44, 0.5), trim)

		# Roof and spire: the landmark seen from the other end.
		_slab(root, "Roof" + tag, -20.5, 20.5, zmin - 0.5, zmax + 0.5, 26.0, 0.8, hull)
		Builder.add_box(root, "Spire" + tag, Vector3(0, 30.0, z_spire), Vector3(1.0, 8.0, 1.0), slit)
		Builder.add_detail(root, "SpireBeacon" + tag, Vector3(0, 34.4, z_spire), Vector3(1.4, 1.4, 1.4), glow)
		_light(root, Vector3(0, 33.5, z_spire), lamp, 2.2, 22.0)
		for x: float in [-18.0, 18.0]:
			Builder.add_box(root, "RoofMast" + tag, Vector3(x, 28.5, z_rampb), Vector3(0.5, 5.0, 0.5), slit)
			Builder.add_detail(root, "RoofMastLamp" + tag, Vector3(x, 31.2, z_rampb), Vector3(0.6, 0.6, 0.6), glow)

		# Rails where a deck meets the drop.
		_rail(root, "BalconyRail" + tag, -16.0, -3.0, z_bal, 20.0, trim)
		_rail(root, "BalconyRail" + tag, 3.0, 16.0, z_bal, 20.0, trim)
		_rail_z(root, "BalconyRail" + tag, 16.0, minf(z_bal, z0), maxf(z_bal, z0), 20.0, trim)
		# Only along the open edge, from the tower wall to the top deck — not across either end.
		_rail_z(root, "GalleryRail" + tag, -16.0, minf(z0, z_top), maxf(z0, z_top), 20.0, trim)
		_rail(root, "MidRail" + tag, -11.0, 20.0, z_mid, 10.0, trim)
		_rail(root, "TopRail" + tag, -16.0, 10.5, z_top, 20.0, trim)
		_rail(root, "TopRail" + tag, 17.5, 20.0, z_top, 20.0, trim)

		# The way up: a ramp from the hall to the mid deck, another from the mid deck to
		# the top floor, and a lift pad for a fast climb.
		ramps.append(_ramp(root, "HallRamp" + tag, Vector3(-14.0, 0.0, z_halle), Vector3(-14.0, 10.0, z_mid), 6.0,
			Builder.quake_material("floor", WARM if warm else COLD), hazard))
		ramps.append(_ramp(root, "TopRamp" + tag, Vector3(14.0, 10.0, z_rampb), Vector3(14.0, 20.0, z_top), 6.0,
			Builder.quake_material("floor", WARM if warm else COLD), hazard))
		pads.append(_pad(root, Vector3(0.0, 0.1, z_pad), Vector3(0.0, 10.0, z_padland), 20.0,
			neon_amber if warm else neon_violet, Builder.palette_material("steel"), lamp, 1.8))

		# Base furniture: benches, lockers, cable runs, banners.
		var kit = Builder._kit(root, 71 + side)
		for x: float in [-16.0, 16.0]:
			kit.box(Vector3(x, 1.2, z_bunks), Vector3(2.2, 2.4, 1.4), "metal")
			kit.box(Vector3(x, 2.5, z_bunks), Vector3(2.4, 0.2, 1.6), "hazard")
		kit.box(Vector3(0, 0.55, z_rampb), Vector3(4.0, 1.1, 1.6), "dark")
		kit.box(Vector3(0, 1.15, z_rampb), Vector3(3.4, 0.2, 1.2), "hazard")
		kit.grime(Vector3(6.0, 0.01, z_grime), Vector2(8.0, 9.0), Vector3.UP)
		kit.cable(Vector3(-18.0, 18.6, z_rampb), Vector3(18.0, 18.6, z_rampb), 2.2, 0.07)
		kit.cable(Vector3(-18.0, 18.6, z_cable2), Vector3(18.0, 18.6, z_cable2), 2.8, 0.05)
		kit.sign(Vector3(0, 15.6, z0 - 0.75 * side), Vector3(0, 0, -side), "TOWER " + ("ONE" if warm else "TWO"), lamp, 1.1)
		kit.sign(Vector3(0, 3.2, z0 - 0.75 * side), Vector3(0, 0, -side), "DECK", lamp.darkened(0.35), 0.7)
		kit.commit()

		# Light: one pool per level, warm in one tower and cold in the other.
		_light(root, Vector3(0, 7.5, z_mid), lamp, 1.5, 20.0)
		_light(root, Vector3(0, 15.5, z_padland), lamp, 1.2, 15.0)
		_light(root, Vector3(0, 24.0, z_pad), lamp, 1.2, 14.0)
		_light(root, Vector3(0, 21.5, z_balr), lamp, 1.0, 10.0)

	# Wide, empty space wants a cool fill, not more lamps.
	_light(root, Vector3(0, 14.0, 0), CYAN_LIGHT, 0.7, 40.0)
	_light(root, Vector3(0, 12.0, 34), CYAN_LIGHT, 0.5, 26.0)
	_light(root, Vector3(0, 12.0, -34), CYAN_LIGHT, 0.5, 26.0)

	_fence(root, Vector2(44.0, 82.0), [22.0, 30.0], 40.0)

	# ---- metadata
	var spawns: Array = [
		Vector3(0, 11, 50), Vector3(0, 11, -50),
		Vector3(0, 21, 66), Vector3(0, 21, -66),
		Vector3(0, 21, 43), Vector3(0, 21, -43),
		Vector3(0, 1, 40), Vector3(0, 1, -40),
		Vector3(-14, 1, 62), Vector3(14, 1, -62),
	]
	var pickups: Array = [
		{"pos": Vector3(-8, 10.8, 52), "kind": "flak"},
		{"pos": Vector3(8, 10.8, -52), "kind": "flak"},
		{"pos": Vector3(8, 0.8, 62), "kind": "shotgun"},
		{"pos": Vector3(-8, 0.8, -62), "kind": "shotgun"},
		{"pos": Vector3(-18, 0.8, 58), "kind": "health"},
		{"pos": Vector3(18, 0.8, -58), "kind": "health"},
		{"pos": Vector3(-15, 10.8, 48), "kind": "health"},
		{"pos": Vector3(15, 10.8, -48), "kind": "health"},
		{"pos": Vector3(0, 11.5, 0), "kind": "ammo"},
		{"pos": Vector3(0, 0.8, 26), "kind": "ammo"},
		{"pos": Vector3(0, 0.8, -26), "kind": "ammo"},
		{"pos": Vector3(-18, 20.8, 64), "kind": "ammo"},
		{"pos": Vector3(18, 20.8, -64), "kind": "ammo"},
		{"pos": Vector3(0, 20.8, 67), "kind": "health"},
		{"pos": Vector3(0, 20.8, -67), "kind": "health"},
	] + Builder._guns("sniper", [Vector3(0, 20.8, 43), Vector3(0, 20.8, -43)]) \
		+ Builder._guns("launcher", [Vector3(-8, 20.8, 66), Vector3(8, 20.8, -66)])
	var spots: Array = [
		Vector3(-18, 20.8, 66), Vector3(18, 20.8, -66),
		Vector3(12, 0.8, 68), Vector3(-12, 0.8, -68),
		Vector3(-18, 10.8, 50), Vector3(18, 10.8, -50),
		Vector3(0, 10.8, 20), Vector3(0, 10.8, -20),
		Vector3(-1.2, 0.8, 12), Vector3(1.2, 0.8, -12),
		Vector3(13, 0.8, 66), Vector3(-13, 0.8, -58),
	]
	return {
		"player_spawn": Vector3(0, 11, 50), "bot_spawn": Vector3(0, 11, -50),
		"spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": pads, "ramps": ramps, "pickups": pickups, "weapon_spots": spots,
		"portal_spot": Vector3(0, 11.5, -2.6),
		"nav_nodes": {
			# North tower: ground corridor, hall ramp, mid deck, top ramp, top deck,
			# the gallery along the west wall, and the balcony it feeds.
			"n_causeway": Vector3(0, 0.2, 30), "n_door": Vector3(0, 0.2, 47),
			"n_ground": Vector3(4, 0.2, 69), "n_hallfoot": Vector3(-14, 0.2, 69),
			"n_halltop": Vector3(-14, 10.2, 55), "n_mid": Vector3(0, 10.2, 50),
			"n_midtop": Vector3(14, 10.2, 48), "n_topramp": Vector3(14, 20.2, 62),
			"n_top": Vector3(0, 20.2, 66), "n_galtop": Vector3(-18, 20.2, 64),
			"n_gal": Vector3(-18, 20.2, 45), "n_balw": Vector3(-13, 20.2, 45),
			"n_bal": Vector3(0, 20.2, 43),
			# The middle: low causeway on the floor, the long bridge at mid height.
			"mid": Vector3(0, 11.4, 0), "low_mid": Vector3(0, 0.2, 0),
			# South tower, mirrored.
			"s_causeway": Vector3(0, 0.2, -30), "s_door": Vector3(0, 0.2, -47),
			"s_ground": Vector3(4, 0.2, -69), "s_hallfoot": Vector3(-14, 0.2, -69),
			"s_halltop": Vector3(-14, 10.2, -55), "s_mid": Vector3(0, 10.2, -50),
			"s_midtop": Vector3(14, 10.2, -48), "s_topramp": Vector3(14, 20.2, -62),
			"s_top": Vector3(0, 20.2, -66), "s_galtop": Vector3(-18, 20.2, -64),
			"s_gal": Vector3(-18, 20.2, -45), "s_balw": Vector3(-13, 20.2, -45),
			"s_bal": Vector3(0, 20.2, -43),
		},
		"nav_edges": [
			["n_causeway", "n_door"], ["n_door", "n_ground"], ["n_ground", "n_hallfoot"],
			["n_hallfoot", "n_halltop"], ["n_halltop", "n_mid"], ["n_mid", "n_midtop"],
			["n_midtop", "n_topramp"], ["n_topramp", "n_top"], ["n_top", "n_galtop"],
			["n_galtop", "n_gal"], ["n_gal", "n_balw"], ["n_balw", "n_bal"],
			["n_causeway", "low_mid"], ["low_mid", "s_causeway"],
			["n_mid", "mid"], ["mid", "s_mid"],
			["s_causeway", "s_door"], ["s_door", "s_ground"], ["s_ground", "s_hallfoot"],
			["s_hallfoot", "s_halltop"], ["s_halltop", "s_mid"], ["s_mid", "s_midtop"],
			["s_midtop", "s_topramp"], ["s_topramp", "s_top"], ["s_top", "s_galtop"],
			["s_galtop", "s_gal"], ["s_gal", "s_balw"], ["s_balw", "s_bal"],
		],
		"nav_reach": 1.4,
	}

# =============================================================================== Deck 16
#
# DM-Deck16's shape: a long industrial hall with a toxic sump down the middle, two
# ground lanes either side, a catwalk ring at mid height with a bridge over the sump,
# and a maintenance gantry up in the roof. The sump is the risk: it hurts, and the only
# ways out are the ramps at each end.

static func build_deck(root: Node3D) -> Dictionary:
	var deck := Builder.quake_material("floor")
	var plate := Builder.quake_material("tech")
	var rust := Builder.quake_material("rust")
	var brick := Builder.quake_material("brick")
	var crate := Builder.quake_material("crate")
	var trim := Builder.quake_material("trim")
	var slime := Builder.quake_material("slime")
	var hazard := Builder.palette_material("hazard")
	var acid := Builder.neon_material(Builder.ACID, 1.2)
	var amber := Builder.neon_material(SODIUM, 1.8)
	var cyan := Builder.neon_material(CYAN_LIGHT, 1.4)

	var ramps: Array = []
	var pads: Array = []

	# ---- shell: floor, walls, roof
	_slab(root, "LaneNorth", -44.0, 44.0, -30.0, -8.0, 0.0, 1.2, deck)
	_slab(root, "LaneSouth", -44.0, 44.0, 8.0, 30.0, 0.0, 1.2, deck)
	_slab(root, "EndWest", -44.0, -30.0, -8.0, 8.0, 0.0, 1.2, deck)
	_slab(root, "EndEast", 30.0, 44.0, -8.0, 8.0, 0.0, 1.2, deck)
	_wall_x(root, "WallWest", -44.5, -30.5, 30.5, 0.0, 18.0, plate, 1.0)
	_wall_x(root, "WallEast", 44.5, -30.5, 30.5, 0.0, 18.0, plate, 1.0)
	_wall_z(root, "WallNorth", -30.5, -45.0, 45.0, 0.0, 18.0, plate, 1.0)
	_wall_z(root, "WallSouth", 30.5, -45.0, 45.0, 0.0, 18.0, plate, 1.0)
	# Roof with two long skylight slots over the lanes: the only daylight in the place.
	for band: Vector2 in [Vector2(-28.0, -14.0), Vector2(14.0, 28.0)]:
		_slab(root, "Roof", -44.5, 44.5, -30.5, band.x, 18.0, 0.8, plate)
		_slab(root, "Roof", -44.5, 44.5, band.y, 30.5, 18.0, 0.8, plate)
		_slab(root, "Roof", -44.5, -24.0, band.x, band.y, 18.0, 0.8, plate)
		_slab(root, "Roof", 24.0, 44.5, band.x, band.y, 18.0, 0.8, plate)
	for z: float in [-21.0, 0.0, 21.0]:
		Builder.add_box(root, "RoofBeam", Vector3(0, 17.4, z), Vector3(89.0, 1.2, 1.0), rust)
	for x: float in [-30.0, -12.0, 6.0, 24.0]:
		Builder.add_detail(root, "RoofTruss", Vector3(x, 16.6, 0), Vector3(0.5, 2.4, 60.0), rust)
	_cable(root, Vector3(-43.0, 16.0, -24.0), Vector3(43.0, 16.0, -12.0), 2.4, 0.07)
	_cable(root, Vector3(-43.0, 16.0, 12.0), Vector3(43.0, 16.0, 24.0), 2.6, 0.07)

	# ---- the sump
	_slab(root, "SumpFloor", -30.0, 30.0, -8.0, 8.0, -3.6, 1.0, brick)
	Builder.add_detail(root, "Slime", Vector3(0, -3.48, 0), Vector3(59.0, 0.1, 15.0), Builder.neon_material(Color(0.42, 0.80, 0.12), 0.9))
	_wall_z(root, "SumpWall", -8.0, -30.0, 30.0, -3.6, 0.0, brick, 0.9)
	_wall_z(root, "SumpWall", 8.0, -30.0, 30.0, -3.6, 0.0, brick, 0.9)
	for side: float in [-1.0, 1.0]:
		_wall_x(root, "SumpEnd", side * 30.0, -8.0, -3.0, -3.6, 0.0, brick, 0.9)
		_wall_x(root, "SumpEnd", side * 30.0, 3.0, 8.0, -3.6, 0.0, brick, 0.9)
		ramps.append(_ramp(root, "SumpRamp", Vector3(side * 40.0, 0.0, 0.0), Vector3(side * 30.0, -3.6, 0.0), 6.0, brick, hazard))
		# Sump warning stripes along the lip.
		Builder.add_detail(root, "SumpLip", Vector3(side * 15.0, -0.08, side * 8.2), Vector3(30.0, 0.12, 0.3), hazard)
	# Ground crossings over the pit.
	for x: float in [-14.0, 14.0]:
		_slab(root, "Crossing", x - 2.0, x + 2.0, -8.2, 8.2, 0.0, 0.7, trim)
		Builder.add_detail(root, "CrossingGlow", Vector3(x, 0.02, 0), Vector3(0.18, 0.08, 16.0), cyan)
	# Sump lights: the green shoal under the bridge.
	for z: float in [-4.0, 4.0]:
		_light(root, Vector3(0, -1.6, z), Color(0.36, 0.9, 0.22), 1.0, 15.0)

	# ---- the catwalk ring
	_slab(root, "GalleryNorth", -44.0, 44.0, -30.0, -20.0, 6.5, 0.7, deck)
	_slab(root, "GallerySouth", -44.0, 44.0, 20.0, 30.0, 6.5, 0.7, deck)
	_slab(root, "CatwalkWest", -44.0, -40.0, -20.0, 20.0, 6.5, 0.7, deck)
	_slab(root, "CatwalkEast", 40.0, 44.0, -20.0, 20.0, 6.5, 0.7, deck)
	_slab(root, "RingBridge", -2.5, 2.5, -20.0, 20.0, 6.5, 0.7, trim)
	Builder.add_detail(root, "RingBridgeGlow", Vector3(0, 6.14, 0), Vector3(5.2, 0.2, 40.0), amber)
	for x: float in [-36.0, -24.0, -12.0, 0.0, 12.0, 24.0, 36.0]:
		Builder.add_box(root, "RingPost", Vector3(x, 3.25, -20.2), Vector3(0.5, 6.5, 0.5), rust)
		Builder.add_box(root, "RingPost", Vector3(x, 3.25, 20.2), Vector3(0.5, 6.5, 0.5), rust)
	for z: float in [-10.0, 10.0]:
		Builder.add_box(root, "RingPost", Vector3(-40.2, 3.25, z), Vector3(0.5, 6.5, 0.5), rust)
		Builder.add_box(root, "RingPost", Vector3(40.2, 3.25, z), Vector3(0.5, 6.5, 0.5), rust)
	# Rails on the drop side of the galleries, broken at the bridge and the ramps.
	_rail(root, "RingRail", -39.0, -3.0, -20.0, 6.5, trim)
	_rail(root, "RingRail", 3.0, 39.0, -20.0, 6.5, trim)
	_rail(root, "RingRail", -39.0, -3.0, 20.0, 6.5, trim)
	_rail(root, "RingRail", 3.0, 39.0, 20.0, 6.5, trim)
	_rail_z(root, "BridgeRail", -2.6, -20.0, 20.0, 6.5, trim)
	_rail_z(root, "BridgeRail", 2.6, -20.0, 20.0, 6.5, trim)
	Builder.add_detail(root, "RingRailGlow", Vector3(0, 7.6, -21.0), Vector3(72.0, 0.08, 0.08), cyan)
	Builder.add_detail(root, "RingRailGlow", Vector3(0, 7.6, 21.0), Vector3(72.0, 0.08, 0.08), cyan)

	# Ground-to-ring ramps at each end, and lift pads for the fast route.
	ramps.append(_ramp(root, "RingRampWest", Vector3(-42.0, 0.0, -18.0), Vector3(-42.0, 6.5, -8.0), 4.0, deck, hazard))
	ramps.append(_ramp(root, "RingRampEast", Vector3(42.0, 0.0, 18.0), Vector3(42.0, 6.5, 8.0), 4.0, deck, hazard))
	for pad: Vector2 in [Vector2(-30.0, 14.0), Vector2(30.0, -14.0)]:
		var side := signf(pad.x)
		pads.append(_pad(root, Vector3(pad.x, 0.1, pad.y), Vector3(side * 41.5, 6.5, pad.y * 0.8), 15.5, cyan, Builder.palette_material("steel"), CYAN_LIGHT, 1.8))

	# ---- the two end rooms on the ring
	for east: bool in [true, false]:
		var x0 := 20.0 if east else -44.0
		var x1 := 44.0 if east else -20.0
		var z0 := 20.0 if east else -30.0
		var z1 := 30.0 if east else -20.0
		var door_x := 20.0 if east else -20.0
		var tag := "Control" if east else "Server"
		# Side walls, back wall, roof; the hall-side wall has the doorway and windows.
		_wall_x(root, tag + "Wall", door_x, z0, z1, 6.5, 13.0, plate, 0.8)
		_wall_z(root, tag + "Wall", z0 if not east else z1, x0, x1, 6.5, 13.0, plate, 0.8)
		_slab(root, tag + "Roof", x0, x1, z0, z1, 13.0, 0.7, plate)
		# Doorway and window cut into the hall-facing wall.
		Builder.add_wall(root, tag + "Face", "x", door_x - 0.45, door_x + 0.45, z0, z1, 6.5, 13.0, [
			{"lo": -15.0 if east else 0.0, "hi": 15.0 if east else 15.0, "sill": 6.5, "top": 10.0},
		], plate)
		for z in range(int(z0) + 2, int(z1), 3):
			Builder.add_detail(root, tag + "Window", Vector3(door_x + (0.5 if east else -0.5), 9.4, float(z)), Vector3(0.06, 2.4, 1.5), cyan)
		Builder.add_detail(root, tag + "Sign", Vector3((x0 + x1) * 0.5, 12.4, z0 if east else z1), Vector3(4.0, 0.8, 0.15), amber)
		_light(root, Vector3((x0 + x1) * 0.5, 10.6, (z0 + z1) * 0.5), SODIUM, 1.1, 9.0)

	# ---- the roof gantry: a grapple route with the long sightline
	_slab(root, "GantryX", -40.0, 40.0, -1.4, 1.4, 13.0, 0.5, rust)
	_slab(root, "GantryZ", -26.0, -24.0, -26.0, 26.0, 13.0, 0.5, rust)
	_slab(root, "GantryZ", 24.0, 26.0, -26.0, 26.0, 13.0, 0.5, rust)
	for x: float in [-36.0, -20.0, 20.0, 36.0]:
		Builder.add_detail(root, "GantryLamp", Vector3(x, 13.4, 0), Vector3(0.4, 0.2, 0.4), amber)
	for z: float in [-22.0, 22.0]:
		Builder.add_box(root, "GantryDrop", Vector3(-26.0, 15.5, z), Vector3(0.3, 5.0, 0.3), rust)
		Builder.add_box(root, "GantryDrop", Vector3(26.0, 15.5, z), Vector3(0.3, 5.0, 0.3), rust)

	# ---- dressing
	var kit = Builder._kit(root, 916)
	for x: float in [-38.0, -26.0, 26.0, 38.0]:
		for z: float in [-26.0, 26.0]:
			kit.box(Vector3(x, 1.1, z), Vector3(2.4, 2.2, 2.4), "rust")
			kit.box(Vector3(x, 2.3, z), Vector3(2.5, 0.2, 2.5), "hazard")
	for x: float in [-30.0, -10.0, 10.0, 30.0]:
		kit.box(Vector3(x, 1.5, -8.8), Vector3(3.0, 3.0, 1.2), "dark")
		kit.box(Vector3(x, 3.1, -8.8), Vector3(3.1, 0.18, 1.3), "hazard")
	# Pipe runs along both end walls.
	for z: float in [-5.0, 0.0, 5.0]:
		kit.tube(Vector3(-44.0, 3.2, z), Vector3(-30.0, 3.2, z), 0.22, "metal")
		kit.tube(Vector3(30.0, 3.2, z), Vector3(44.0, 3.2, z), 0.22, "metal")
	# The big extraction fan on the north wall.
	kit.fan(Vector3(0, 9.0, -29.4), Vector3(0, 0, 1), 3.4)
	kit.box(Vector3(0, 14.6, -29.4), Vector3(8.0, 0.3, 0.4), "hazard")
	kit.sign(Vector3(0, 12.0, -29.2), Vector3(0, 0, 1), "DECK 16", SODIUM, 1.3)
	kit.sign(Vector3(-20.0, 8.0, 29.2), Vector3(0, 0, -1), "TOXIC SUMP", Builder.ACID, 0.9)
	kit.sign(Vector3(28.0, 9.4, 29.2), Vector3(0, 0, -1), "BAY 4", SODIUM, 0.7)
	kit.grime(Vector3(-8.0, 0.01, 14.0), Vector2(10.0, 8.0), Vector3.UP)
	kit.grime(Vector3(16.0, 0.01, -16.0), Vector2(12.0, 10.0), Vector3.UP)
	for x in range(-40, 41, 10):
		kit.box(Vector3(float(x), 0.02, 7.4), Vector3(6.0, 0.03, 0.4), "hazard")
	kit.commit()
	for x: float in [-34.0, 34.0]:
		_light(root, Vector3(x, 12.0, 0), SODIUM, 1.2, 20.0)
	_light(root, Vector3(0, 14.0, 18), SODIUM, 0.9, 18.0)
	_light(root, Vector3(0, 14.0, -18), SODIUM, 0.9, 18.0)

	_fence(root, Vector2(46.0, 32.0), [18.0, 26.0], 26.0)

	var spawns: Array = [
		Vector3(-36, 1, -22), Vector3(36, 1, 22),
		Vector3(-24, 1, 26), Vector3(24, 1, -26),
		Vector3(0, 7.5, -25), Vector3(0, 7.5, 25),
		Vector3(-42, 7.5, 0), Vector3(42, 7.5, 0),
		Vector3(0, 7.5, 0), Vector3(32, 7.5, 25),
	]
	var pickups: Array = [
		{"pos": Vector3(-34, 7.3, 25), "kind": "launcher"},
		{"pos": Vector3(34, 7.3, -25), "kind": "launcher"},
		{"pos": Vector3(-6, -2.7, 0), "kind": "flak"},
		{"pos": Vector3(8, -2.7, 0), "kind": "flak"},
		{"pos": Vector3(-40, 7.3, -6), "kind": "shotgun"},
		{"pos": Vector3(40, 7.3, 6), "kind": "shotgun"},
		{"pos": Vector3(-42, 0.8, 24), "kind": "health"},
		{"pos": Vector3(42, 0.8, -24), "kind": "health"},
		{"pos": Vector3(-14, 0.8, 0), "kind": "health"},
		{"pos": Vector3(14, 0.8, 0), "kind": "health"},
		{"pos": Vector3(0, 7.3, -26), "kind": "ammo"},
		{"pos": Vector3(0, 7.3, 26), "kind": "ammo"},
		{"pos": Vector3(-28, -2.7, 0), "kind": "health"},
		{"pos": Vector3(28, -2.7, 0), "kind": "health"},
		{"pos": Vector3(32, 7.5, 29), "kind": "ammo"},
		{"pos": Vector3(-32, 7.5, -29), "kind": "ammo"},
	] + Builder._guns("sniper", [Vector3(0, 13.8, 0), Vector3(-25.0, 13.8, 14)])
	var spots: Array = [
		Vector3(-30, 0.8, -22), Vector3(30, 0.8, 22),
		Vector3(-8, 0.8, -26), Vector3(8, 0.8, 26),
		Vector3(-21.5, 7.3, -25), Vector3(21.5, 7.3, 25),
		Vector3(0, 7.3, -10), Vector3(0, 7.3, 10),
		Vector3(-42, 7.5, 14), Vector3(42, 7.5, -14),
		Vector3(0, 13.6, 0.6), Vector3(-25.0, 13.6, -14),
	]
	return {
		"player_spawn": Vector3(0, 7.5, 25), "bot_spawn": Vector3(0, 7.5, -25),
		"spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": pads, "ramps": ramps, "pickups": pickups, "weapon_spots": spots,
		"portal_spot": Vector3(0, 7.2, 0),
		"nav_nodes": {
			"floor_n": Vector3(0, 0.2, -16), "floor_s": Vector3(0, 0.2, 16),
			"cross_w": Vector3(-14, 0.2, 0), "cross_e": Vector3(14, 0.2, 0),
			"sump_w": Vector3(-26, -3.4, 0), "sump_e": Vector3(26, -3.4, 0),
			"ring_n": Vector3(0, 6.7, -25), "ring_s": Vector3(0, 6.7, 25),
			"ring_w": Vector3(-42, 6.7, 0), "ring_e": Vector3(42, 6.7, 0),
			# The ground-to-catwalk ramps, so routes climb them instead of cutting the corner.
			"ramp_w_foot": Vector3(-42, 0.2, -18), "ramp_w_head": Vector3(-42, 6.7, -8),
			"ramp_e_foot": Vector3(42, 0.2, 18), "ramp_e_head": Vector3(42, 6.7, 8),
			"bridge": Vector3(0, 6.7, 0), "control": Vector3(32, 6.7, 25),
			"server": Vector3(-32, 6.7, -25),
		},
		"nav_edges": [
			["floor_n", "cross_w"], ["cross_w", "floor_s"], ["floor_n", "cross_e"], ["cross_e", "floor_s"],
			["cross_w", "sump_w"], ["cross_e", "sump_e"],
			["floor_n", "ramp_w_foot"], ["ramp_w_foot", "ramp_w_head"], ["ramp_w_head", "ring_w"],
			["floor_s", "ramp_e_foot"], ["ramp_e_foot", "ramp_e_head"], ["ramp_e_head", "ring_e"],
			["ring_w", "ring_n"], ["ring_n", "ring_e"],
			["ring_e", "ring_s"], ["ring_s", "ring_w"], ["ring_n", "bridge"], ["bridge", "ring_s"],
			["ring_s", "control"], ["ring_n", "server"],
		],
		"nav_reach": 1.4,
	}

# =============================================================================== Phobos
#
# DM-Phobos read as a space station: an octagonal atrium round a reactor well, a central
# platform on four bridges, a catwalk ring at eight metres, and cupolas looking out into
# space. The well is the hazard; the spire is the reward for the grapple.

static func build_phobos(root: Node3D) -> Dictionary:
	var floor_mat := Builder.quake_material("floor")
	var plate := Builder.quake_material("tech", Color(0.86, 0.90, 1.0))
	var white := Builder.quake_material("trim", Color(0.92, 0.95, 1.0))
	var rust := Builder.quake_material("rust")
	var crate := Builder.quake_material("crate")
	var trim := Builder.quake_material("trim")
	var cyan := Builder.neon_material(CYAN_LIGHT, 1.9)
	var amber := Builder.neon_material(SODIUM, 1.6)
	var glass := Builder.create_material(Color(0.02, 0.05, 0.10), 0.2, 0.12, Color(0.10, 0.22, 0.38), 0.55)
	var hazard := Builder.palette_material("hazard")

	var ramps: Array = []
	var pads: Array = []

	# ---- atrium floor with the reactor well cut out of the middle
	_slab(root, "AtriumFloor", -30.0, -12.0, -30.0, 30.0, 0.0, 1.0, floor_mat)
	_slab(root, "AtriumFloor", 12.0, 30.0, -30.0, 30.0, 0.0, 1.0, floor_mat)
	_slab(root, "AtriumFloor", -12.0, 12.0, -30.0, -12.0, 0.0, 1.0, floor_mat)
	_slab(root, "AtriumFloor", -12.0, 12.0, 12.0, 30.0, 0.0, 1.0, floor_mat)
	_slab(root, "WellFloor", -12.0, 12.0, -12.0, 12.0, -10.0, 1.0, rust)
	Builder.add_detail(root, "Plasma", Vector3(0, -9.45, 0), Vector3(23.6, 0.1, 23.6), Builder.neon_material(Color(0.28, 0.86, 0.52), 1.0))
	_wall_x(root, "WellWall", -12.4, -12.0, 12.0, -10.0, 0.0, rust, 0.8)
	_wall_x(root, "WellWall", 12.4, -12.0, 12.0, -10.0, 0.0, rust, 0.8)
	_wall_z(root, "WellWall", -12.4, -12.0, 12.0, -10.0, 0.0, rust, 0.8)
	_wall_z(root, "WellWall", 12.4, -12.0, 12.0, -10.0, 0.0, rust, 0.8)
	for y: float in [-8.5, -5.5, -2.5]:
		Builder.add_detail(root, "WellSeam", Vector3(0, y, -11.9), Vector3(23.0, 0.22, 0.2), cyan)
		Builder.add_detail(root, "WellSeam", Vector3(0, y, 11.9), Vector3(23.0, 0.22, 0.2), cyan)
		Builder.add_detail(root, "WellSeam", Vector3(-11.9, y, 0), Vector3(0.2, 0.22, 23.0), cyan)
		Builder.add_detail(root, "WellSeam", Vector3(11.9, y, 0), Vector3(0.2, 0.22, 23.0), cyan)
	for side: float in [-1.0, 1.0]:
		Builder.add_detail(root, "WellLip", Vector3(side * 11.2, -0.1, 0), Vector3(1.4, 0.14, 24.4), hazard)
		Builder.add_detail(root, "WellLip", Vector3(0, -0.1, side * 11.2), Vector3(24.4, 0.14, 1.4), hazard)
	for i in range(8):
		var turn := TAU * i / 8.0
		var dir := Vector3(sin(turn), 0, cos(turn))
		Builder.add_detail_cylinder(root, "WellPipe", Vector3(dir.x * 11.4, -5.0, dir.z * 11.4), 0.16, 0.16, 9.8, rust)
		Builder.add_detail(root, "WellBrace", Vector3(dir.x * 9.0, -5.2, dir.z * 9.0), Vector3(4.6, 0.22, 0.3), rust, Vector3(0, turn, 0))
	Builder.add_box(root, "WellBeam", Vector3(0, -4.4, 0), Vector3(23.0, 0.4, 0.5), rust)
	Builder.add_box(root, "WellBeam", Vector3(0, -4.4, 0), Vector3(0.5, 0.4, 23.0), rust)
	Builder.add_box(root, "WellGrate", Vector3(0, -6.8, 0), Vector3(24.4, 0.2, 1.8), trim)
	Builder.add_box(root, "WellGrate", Vector3(0, -6.8, 0), Vector3(1.8, 0.2, 24.4), trim)
	Builder.add_detail(root, "WellGrateGlow", Vector3(0, -6.66, 0), Vector3(24.4, 0.06, 0.2), cyan)
	# Coolant light spilling up the shaft, so the drop reads from the rim and not just from above.
	_light(root, Vector3(0, -3.2, 0), Color(0.30, 0.88, 0.56), 6.0, 22.0)
	_light(root, Vector3(0, -8.4, 0), Color(0.30, 0.88, 0.56), 4.0, 15.0)
	for side: float in [-1.0, 1.0]:
		Builder.add_detail(root, "WellGlow", Vector3(side * 11.85, -5.0, 0), Vector3(0.12, 9.6, 0.55), cyan)
		Builder.add_detail(root, "WellGlow", Vector3(0, -5.0, side * 11.85), Vector3(0.55, 9.6, 0.12), cyan)
	_light(root, Vector3(0, -7.0, 0), Color(0.35, 0.85, 0.95), 2.4, 34.0)
	_light(root, Vector3(0, -4.0, 0), Color(0.30, 0.80, 0.95), 1.2, 20.0)

	# ---- reactor column and the central platform on four bridges
	Builder.add_box(root, "ReactorColumn", Vector3(0, -3.5, 0), Vector3(3.0, 13.0, 3.0), white)
	for y: float in [-8.0, -4.0, 0.0, 2.2]:
		Builder.add_detail(root, "ReactorBand", Vector3(0, y, 0), Vector3(3.4, 0.5, 3.4), cyan)
	_slab(root, "CorePlatform", -4.5, 4.5, -4.5, 4.5, 3.0, 0.7, plate)
	for i in range(4):
		var turn := PI * 0.5 * i + PI * 0.25
		var dir := Vector3(sin(turn), 0, cos(turn))
		# Corner beams under the platform, angled out toward the lip of the well.
		Builder.add_box(root, "PlatformStrut", Vector3(dir.x * 3.6, 1.6, dir.z * 3.6), Vector3(0.7, 3.2, 6.4), rust, Vector3(0, turn, 0))
	for i in range(4):
		var turn := PI * 0.5 * i
		var dir := Vector3(sin(turn), 0, cos(turn))
		var ring_at := dir * 4.35
		Builder.add_detail(root, "PlatformRail", Vector3(ring_at.x, 3.55, ring_at.z), Vector3(3.6 if absf(dir.z) > 0.5 else 0.15, 0.1, 3.6 if absf(dir.x) > 0.5 else 0.15), cyan)
		# A 2.8m bridge from the platform edge to the lip of the well.
		if absf(dir.z) > 0.5:
			_slab(root, "CoreBridge", -1.4, 1.4, minf(dir.z * 4.4, dir.z * 12.3), maxf(dir.z * 4.4, dir.z * 12.3), 3.0, 0.5, plate)
		else:
			_slab(root, "CoreBridge", minf(dir.x * 4.4, dir.x * 12.3), maxf(dir.x * 4.4, dir.x * 12.3), -1.4, 1.4, 3.0, 0.5, plate)
		var entry := dir * 17.5
		var landing := dir * 12.0
		ramps.append(_ramp(root, "CoreRamp", Vector3(entry.x, 0.0, entry.z), Vector3(landing.x, 3.0, landing.z), 3.2, floor_mat, amber))

	# One pad on the platform, to the spire deck straight above it.
	pads.append(_pad(root, Vector3(3.4, 3.1, 0.0), Vector3(2.2, 16.0, 0.0), 21.0, cyan, Builder.palette_material("steel"), CYAN_LIGHT, 1.3))
	# The spire, straight up the middle of the well: the long view.
	Builder.add_box(root, "Spire", Vector3(0, 12.0, 0), Vector3(0.9, 20.0, 0.9), plate)
	for y: float in [5.0, 8.0, 11.0, 14.0, 19.0]:
		Builder.add_detail(root, "SpireRing", Vector3(0, y, 0), Vector3(1.3, 0.28, 1.3), cyan)
	_slab(root, "SpireDeck", -3.0, 3.0, -3.0, 3.0, 16.0, 0.6, plate)
	for side: float in [-1.0, 1.0]:
		_rail(root, "SpireRail", -3.0, 3.0, side * 2.9, 16.0, cyan, 0.8)
		_rail_z(root, "SpireRail", side * 2.9, -3.0, 3.0, 16.0, cyan, 0.8)
	_light(root, Vector3(0, 17.4, 0), CYAN_LIGHT, 1.4, 14.0)

	# ---- shell: walls, chamfered corners, ceiling with a hole over the well
	# Doorways: the cupola and the pod open off the ring at eight metres, the ground
	# bays open off the atrium floor. Without these the side rooms are sealed boxes.
	for side_z: float in [-1.0, 1.0]:
		Builder.add_wall(root, "AtriumWall", "z", side_z * 30.0, side_z * 31.0, -30.5, 30.5, 0.0, 20.0, [
			{"lo": -5.0, "hi": 5.0, "sill": 0.0, "top": 13.4},
		], plate)
	for side_x: float in [-1.0, 1.0]:
		Builder.add_wall(root, "AtriumWall", "x", side_x * 30.0, side_x * 31.0, -30.5, 30.5, 0.0, 20.0, [
			{"lo": -4.5, "hi": 4.5, "sill": 0.0, "top": 4.6},
		], plate)
	for corner: Vector2 in [Vector2(-27.0, -27.0), Vector2(27.0, -27.0), Vector2(-27.0, 27.0), Vector2(27.0, 27.0)]:
		# Set into the wall, not across the ring: these used to cut the catwalk corners off.
		Builder.add_box(root, "CornerWedge", Vector3(corner.x * 1.13, 10.0, corner.y * 1.13), Vector3(4.2, 20.0, 0.8), plate, Vector3(0, PI * 0.25, 0))
	_slab(root, "Ceiling", -31.0, -11.0, -31.0, 31.0, 20.0, 0.8, plate)
	_slab(root, "Ceiling", 11.0, 31.0, -31.0, 31.0, 20.0, 0.8, plate)
	_slab(root, "Ceiling", -11.0, 11.0, -31.0, -11.0, 20.0, 0.8, plate)
	_slab(root, "Ceiling", -11.0, 11.0, 11.0, 31.0, 20.0, 0.8, plate)
	for i in range(8):
		var turn := TAU * i / 8.0
		var dir := Vector3(sin(turn), 0, cos(turn))
		Builder.add_box(root, "CeilingRib", Vector3(dir.x * 14.0, 19.3, dir.z * 14.0), Vector3(2.4, 1.4, 26.0), rust, Vector3(0, turn, 0))

	# ---- the catwalk ring at eight metres, with gaps where its ramps climb
	_slab(root, "RingNorth", -30.0, 30.0, -30.0, -27.0, 8.0, 0.7, plate)
	_slab(root, "RingSouth", -30.0, 30.0, 27.0, 30.0, 8.0, 0.7, plate)
	_slab(root, "RingWest", -30.0, -27.0, -27.0, 6.0, 8.0, 0.7, plate)
	_slab(root, "RingWest", -30.0, -27.0, 18.0, 27.0, 8.0, 0.7, plate)
	_slab(root, "RingEast", 27.0, 30.0, -27.0, -18.0, 8.0, 0.7, plate)
	_slab(root, "RingEast", 27.0, 30.0, -8.0, 27.0, 8.0, 0.7, plate)
	for z: float in [-13.0, -4.0, 4.0, 13.0]:
		Builder.add_box(root, "RingPost", Vector3(-27.2, 4.0, z), Vector3(0.5, 8.0, 0.5), rust)
		Builder.add_box(root, "RingPost", Vector3(27.2, 4.0, z), Vector3(0.5, 8.0, 0.5), rust)
	_rail_z(root, "RingRail", -27.0, -27.0, 6.0, 8.0, cyan, 0.9)
	_rail_z(root, "RingRail", -27.0, 18.0, 27.0, 8.0, cyan, 0.9)
	_rail_z(root, "RingRail", 27.0, -27.0, -8.0, 8.0, cyan, 0.9)
	_rail_z(root, "RingRail", 27.0, 18.0, 27.0, 8.0, cyan, 0.9)
	_rail(root, "RingRail", -30.0, -12.0, -27.0, 8.0, cyan, 0.9)
	_rail(root, "RingRail", 12.0, 30.0, -27.0, 8.0, cyan, 0.9)
	_rail(root, "RingRail", -30.0, -12.0, 27.0, 8.0, cyan, 0.9)
	_rail(root, "RingRail", 12.0, 30.0, 27.0, 8.0, cyan, 0.9)
	ramps.append(_ramp(root, "RingRampWest", Vector3(-28.5, 0.0, 6.0), Vector3(-28.5, 8.0, 18.0), 2.8, floor_mat, amber))
	ramps.append(_ramp(root, "RingRampEast", Vector3(28.5, 0.0, -18.0), Vector3(28.5, 8.0, -8.0), 2.8, floor_mat, amber))
	pads.append(_pad(root, Vector3(-18.0, 0.1, -20.0), Vector3(-20.0, 8.0, -28.5), 17.0, cyan, Builder.palette_material("steel"), CYAN_LIGHT, 1.8))
	pads.append(_pad(root, Vector3(18.0, 0.1, 20.0), Vector3(20.0, 8.0, 28.5), 17.0, cyan, Builder.palette_material("steel"), CYAN_LIGHT, 1.8))

	# ---- the cupola (north, at eight metres) and the control pod (south)
	for north: bool in [true, false]:
		var z_outer := -40.0 if north else 40.0
		var z_inner := -30.0 if north else 30.0
		var tag := "Cupola" if north else "ControlPod"
		_slab(root, tag + "Floor", -12.0, 12.0, minf(z_outer, z_inner), maxf(z_outer, z_inner), 8.0, 0.7, plate)
		_wall_z(root, tag + "Outer", z_outer + (0.5 if north else -0.5), -12.0, 12.0, 8.0, 13.5, plate, 1.0)
		_wall_x(root, tag + "Side", -12.0, minf(z_outer, z_inner), maxf(z_outer, z_inner), 8.0, 13.5, plate, 0.8)
		_wall_x(root, tag + "Side", 12.0, minf(z_outer, z_inner), maxf(z_outer, z_inner), 8.0, 13.5, plate, 0.8)
		_slab(root, tag + "Roof", -12.5, 12.5, minf(z_outer, z_inner) - 0.5, maxf(z_outer, z_inner) + 0.5, 13.5, 0.7, plate)
		# The window: dark glass with a lit frame, looking out at nothing in particular.
		Builder.add_detail(root, tag + "Glass", Vector3(0, 10.6, z_outer + (0.15 if north else -0.15)), Vector3(20.0, 4.2, 0.2), glass)
		for x: float in [-9.0, -4.5, 0.0, 4.5, 9.0]:
			Builder.add_detail(root, tag + "Mullion", Vector3(x, 10.6, z_outer + (0.3 if north else -0.3)), Vector3(0.18, 4.4, 0.28), white)
		Builder.add_detail(root, tag + "Sill", Vector3(0, 8.5, z_outer + (0.3 if north else -0.3)), Vector3(21.0, 0.4, 0.5), cyan)
		# Ground room below the module, open to the atrium through the doorway.
		_slab(root, tag + "UnderFloor", -12.0, 12.0, minf(z_outer, z_inner), maxf(z_outer, z_inner), 0.0, 1.0, floor_mat)
		_light(root, Vector3(0, 10.8, (z_outer + z_inner) * 0.5), CYAN_LIGHT, 1.0, 12.0)
		_light(root, Vector3(0, 3.0, (z_outer + z_inner) * 0.5), SODIUM, 0.8, 10.0)

	# ---- ground bays east and west
	for east: bool in [true, false]:
		var x_inner := 30.0 if east else -30.0
		var x_outer := 44.0 if east else -44.0
		var tag := "MachineBay" if east else "CryoBay"
		_slab(root, tag + "Floor", minf(x_inner, x_outer), maxf(x_inner, x_outer), -8.0, 8.0, 0.0, 1.0, floor_mat)
		_wall_x(root, tag + "Outer", x_outer + (0.5 if east else -0.5), -8.0, 8.0, 0.0, 10.0, plate, 1.0)
		_wall_z(root, tag + "Side", -8.0, minf(x_inner, x_outer), maxf(x_inner, x_outer), 0.0, 10.0, plate, 0.8)
		_wall_z(root, tag + "Side", 8.0, minf(x_inner, x_outer), maxf(x_inner, x_outer), 0.0, 10.0, plate, 0.8)
		_slab(root, tag + "Roof", minf(x_inner, x_outer) - 0.5, maxf(x_inner, x_outer) + 0.5, -8.5, 8.5, 10.0, 0.7, plate)
		Builder.add_wall(root, tag + "Door", "x", x_inner - 0.5, x_inner + 0.5, -8.0, 8.0, 0.0, 10.0, [
			{"lo": -3.0, "hi": 3.0, "sill": 0.0, "top": 4.4},
		], plate)
		Builder.add_detail(root, tag + "Light", Vector3((x_inner + x_outer) * 0.5, 9.4, 0), Vector3(12.0, 0.2, 0.8), cyan if east else amber)
		_light(root, Vector3((x_inner + x_outer) * 0.5, 6.0, 0), CYAN_LIGHT if east else SODIUM, 1.0, 12.0)
		# Inside: crates and one piece of machinery that says what the bay is for.
		var kit = Builder._kit(root, 3 if east else 5)
		kit.box(Vector3((x_inner + x_outer) * 0.5, 1.2, -4.0), Vector3(2.6, 2.4, 2.6), "rust")
		kit.box(Vector3((x_inner + x_outer) * 0.5, 0.8, 4.0), Vector3(3.0, 1.6, 1.6), "hazard")
		if east:
			kit.fan(Vector3(x_outer - 0.3, 5.0, 0), Vector3(-1, 0, 0), 2.4)
		else:
			kit.tube(Vector3(x_inner, 3.0, -6.0), Vector3(x_outer, 3.0, -6.0), 0.3, "metal")
			kit.tube(Vector3(x_inner, 3.4, 6.0), Vector3(x_outer, 3.4, 6.0), 0.3, "metal")
		kit.commit()

	# ---- dressing
	var kit = Builder._kit(root, 44)
	for x: float in [-22.0, 22.0]:
		kit.box(Vector3(x, 1.0, -22.0), Vector3(2.0, 2.0, 2.0), "rust")
		kit.box(Vector3(x, 0.7, 22.0), Vector3(1.6, 1.4, 1.6), "hazard")
	for i in range(8):
		var turn := TAU * i / 8.0 + 0.39
		var dir := Vector3(sin(turn), 0, cos(turn))
		kit.tube(Vector3(dir.x * 29.0, 12.0, dir.z * 29.0), Vector3(dir.x * 20.0, 12.0, dir.z * 20.0), 0.18, "metal")
	kit.sign(Vector3(0, 12.0, -29.2), Vector3(0, 0, 1), "PHOBOS", Color(0.92, 0.96, 1.0), 1.2)
	kit.sign(Vector3(-29.2, 6.0, 0), Vector3(1, 0, 0), "CRYO", SODIUM, 0.8)
	kit.sign(Vector3(29.2, 6.0, 0), Vector3(-1, 0, 0), "MACHINE BAY", CYAN_LIGHT, 0.8)
	kit.sign(Vector3(0, 6.0, 29.2), Vector3(0, 0, -1), "REACTOR", SODIUM, 0.9)
	kit.grime(Vector3(0, 0.01, -20.0), Vector2(12.0, 8.0), Vector3.UP)
	kit.grime(Vector3(18.0, 0.01, 18.0), Vector2(9.0, 9.0), Vector3.UP)
	for z: float in [-24.0, 24.0]:
		kit.cable(Vector3(-28.0, 18.0, z), Vector3(28.0, 18.0, z), 2.4, 0.06)
	kit.commit()
	_light(root, Vector3(-20.0, 14.0, -20.0), CYAN_LIGHT, 0.9, 20.0)
	_light(root, Vector3(20.0, 14.0, 20.0), CYAN_LIGHT, 0.9, 20.0)
	_light(root, Vector3(0, 14.0, 0), Color(0.5, 0.85, 1.0), 0.8, 30.0)

	_fence(root, Vector2(45.5, 41.5), [20.0, 26.0], 30.0)

	var spawns: Array = [
		Vector3(-20, 1, -20), Vector3(20, 1, 20),
		Vector3(0, 9, -28.5), Vector3(0, 9, 28.5),
		Vector3(-28.5, 9, 0), Vector3(28.5, 9, 0),
		Vector3(0, 9, -35), Vector3(0, 9, 35),
		Vector3(-38, 1, 0), Vector3(38, 1, 0),
	]
	var pickups: Array = [
		{"pos": Vector3(0, 16.8, 2.0), "kind": "sniper"},
		{"pos": Vector3(0, 8.8, -34), "kind": "launcher"},
		{"pos": Vector3(-38, 0.8, 0), "kind": "rail"},
		{"pos": Vector3(38, 0.8, 0), "kind": "shotgun"},
		{"pos": Vector3(-2.6, 3.8, 2.6), "kind": "health"},
		{"pos": Vector3(-20, 0.8, -20), "kind": "health"},
		{"pos": Vector3(20, 0.8, 20), "kind": "health"},
		{"pos": Vector3(0, 8.8, 35), "kind": "flak"},
		{"pos": Vector3(-28.5, 8.8, -2.0), "kind": "flak"},
		{"pos": Vector3(0, 0.8, -26), "kind": "ammo"},
		{"pos": Vector3(0, 0.8, 26), "kind": "ammo"},
		{"pos": Vector3(-26, 0.8, 0), "kind": "ammo"},
		{"pos": Vector3(26, 0.8, 0), "kind": "ammo"},
		{"pos": Vector3(0, 8.8, -35), "kind": "health"},
		{"pos": Vector3(-28.5, 8.8, -22), "kind": "ammo"},
		{"pos": Vector3(28.5, 8.8, 22), "kind": "ammo"},
	] + Builder._guns("launcher", [Vector3(0, 8.8, 35)]) + Builder._guns("sniper", [Vector3(-20, 8.8, -28.5)])
	var spots: Array = [
		Vector3(-16, 0.8, 16), Vector3(16, 0.8, -16),
		Vector3(-24, 0.8, -6), Vector3(24, 0.8, 6),
		Vector3(-2.2, 3.2, -2.2), Vector3(2.2, 3.2, 2.2),
		Vector3(0, 8.2, -28.5), Vector3(0, 8.2, 28.5),
		Vector3(-36, 0.8, 4), Vector3(36, 0.8, -4),
		Vector3(10, 8.2, -28.5), Vector3(-10, 8.2, 28.5),
	]
	return {
		"player_spawn": Vector3(-20, 1, -20), "bot_spawn": Vector3(20, 1, 20),
		"spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": pads, "ramps": ramps, "pickups": pickups, "weapon_spots": spots,
		"portal_spot": Vector3(0, 3.8, -2.8),
		"nav_nodes": {
			"floor_nw": Vector3(-20, 0.2, -20), "floor_ne": Vector3(20, 0.2, -20),
			"floor_sw": Vector3(-20, 0.2, 20), "floor_se": Vector3(20, 0.2, 20),
			"core": Vector3(2.6, 3.2, -2.6), "cryo": Vector3(-38, 0.2, 0), "machine": Vector3(38, 0.2, 0),
			"under_n": Vector3(0, 0.2, -36), "under_s": Vector3(0, 0.2, 36),
			# Ring corners, then the four side runs.
			"corner_nw": Vector3(-28.5, 8.2, -28.5), "corner_ne": Vector3(28.5, 8.2, -28.5),
			"corner_sw": Vector3(-28.5, 8.2, 28.5), "corner_se": Vector3(28.5, 8.2, 28.5),
			"ring_n": Vector3(0, 8.2, -28.5), "ring_s": Vector3(0, 8.2, 28.5),
			"ring_w": Vector3(-28.5, 8.2, -12), "ring_e": Vector3(28.5, 8.2, 12),
			# Rings to the floor: two ramps, one at each end of the long axis.
			"ramp_w_foot": Vector3(-28.5, 0.2, 6), "ramp_w_head": Vector3(-28.5, 8.2, 18),
			"ramp_e_foot": Vector3(28.5, 0.2, -18), "ramp_e_head": Vector3(28.5, 8.2, -8),
			"cupola": Vector3(0, 8.2, -35), "pod": Vector3(0, 8.2, 35),
		},
		"nav_edges": [
			["floor_nw", "core"], ["core", "floor_se"], ["floor_ne", "core"], ["core", "floor_sw"],
			["floor_nw", "floor_ne"], ["floor_sw", "floor_se"], ["floor_nw", "floor_sw"], ["floor_ne", "floor_se"],
			["floor_nw", "under_n"], ["floor_ne", "under_n"], ["floor_sw", "under_s"], ["floor_se", "under_s"],
			["floor_nw", "cryo"], ["floor_se", "machine"],
			["floor_sw", "ramp_w_foot"], ["floor_se", "ramp_e_foot"],
			["ramp_w_foot", "ramp_w_head"], ["ramp_e_foot", "ramp_e_head"],
			["ramp_w_head", "corner_sw"], ["ramp_w_head", "ring_w"], ["ramp_e_head", "corner_se"], ["ramp_e_head", "ring_e"],
			["corner_nw", "ring_w"], ["ring_w", "corner_sw"], ["corner_ne", "ring_e"], ["ring_e", "corner_se"],
			["corner_nw", "ring_n"], ["ring_n", "corner_ne"], ["corner_sw", "ring_s"], ["ring_s", "corner_se"],
			["ring_n", "cupola"], ["ring_s", "pod"],
		],
		"nav_reach": 1.4,
	}

# ----------------------------------------------------------------------------- shared

static func grade(choice: int) -> Dictionary:
	if choice == FACE:
		# Open space: a cold, very thin air over a starfield.
		return {
			"sky_energy": 0.9, "ambient": Color(0.40, 0.43, 0.52),
			"fog": Color(0.045, 0.05, 0.075), "fog_density": 0.0012,
			"light_a": Color(0.82, 0.86, 1.0), "light_energy": 1.3, "exposure": 1.18,
		}
	if choice == DECK:
		# Indoors, sodium light and dust.
		return {
			"sky_energy": 0.35, "ambient": Color(0.46, 0.44, 0.40),
			"fog": Color(0.06, 0.065, 0.055), "fog_density": 0.004,
			"light_a": Color(1.0, 0.9, 0.72), "light_energy": 1.2, "exposure": 1.15,
		}
	# Station: cold white panels and a blue underglow.
	return {
		"sky_energy": 0.5, "ambient": Color(0.44, 0.47, 0.53),
		"fog": Color(0.05, 0.06, 0.08), "fog_density": 0.0025,
		"light_a": Color(0.78, 0.86, 1.0), "light_energy": 1.2, "exposure": 1.15,
	}

static func build(choice: int, root: Node3D) -> Dictionary:
	match choice:
		FACE:
			return build_face(root)
		DECK:
			return build_deck(root)
		PHOBOS:
			return build_phobos(root)
	return {}
