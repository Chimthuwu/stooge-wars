extends RefCounted
# Reconstructions of classic Unreal Tournament arenas, built in the same shape as
# DeadhallLevel and ExtraLevels: original geometry, materials and light, but the route
# structure, sightlines and landmarks of the maps they are named after.
#
# Reference editions (see UT_MAPS.md for the evidence):
#   FACE    CTF-Face, UT99 retail, Cedric "Inoxx" Fiorentino
#   DECK    DM-Deck16][, UT99 GOTY, Elliot "Myscha" Cannon
#   PHOBOS  DM-Phobos, UT99 retail, Cedric "Inoxx" Fiorentino
#
# Each returns the arena_info dictionary game.gd expects (spawns, pickups, pads, ramps,
# teleports, nav graph), so the existing selection, spawning, bot and multiplayer code
# work unchanged.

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

# A kerb is a rail you can jump: it marks the drop without walling the route off.
static func _kerb(root: Node3D, label: String, x0: float, x1: float, z: float, y: float, mat: StandardMaterial3D) -> void:
	Builder.add_detail(root, label, Vector3((x0 + x1) * 0.5, y + 0.14, z), Vector3(absf(x1 - x0), 0.28, 0.2), mat)

static func _kerb_z(root: Node3D, label: String, x: float, z0: float, z1: float, y: float, mat: StandardMaterial3D) -> void:
	Builder.add_detail(root, label, Vector3(x, y + 0.14, (z0 + z1) * 0.5), Vector3(0.2, 0.28, absf(z1 - z0)), mat)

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

# A teleport pad. The original maps use teleporters for their vertical routes; game.gd
# moves the player between pos and target, while bots use the ramps built beside them.
static func _teleport(root: Node3D, at: Vector3, target: Vector3, color: Color, pad: StandardMaterial3D) -> Dictionary:
	var ring := Builder.neon_material(color, 1.8)
	Builder.add_detail_cylinder(root, "TeleportRing", at + Vector3(0, 0.05, 0), 1.45, 1.6, 0.1, ring)
	Builder.add_detail_cylinder(root, "TeleportDisc", at + Vector3(0, 0.12, 0), 1.1, 1.1, 0.06, pad)
	for i in range(4):
		var a := TAU * i / 4.0
		Builder.add_detail(root, "TeleportPost", at + Vector3(sin(a) * 1.65, 1.0, cos(a) * 1.65), Vector3(0.18, 2.0, 0.18), ring)
	_light(root, at + Vector3(0, 1.6, 0), color, 1.4, 7.0)
	return {"pos": at, "target": target, "radius": 1.7}

# =========================================================================== Facing Worlds
#
# CTF-Face (UT99): two identical towers on a walkable asteroid, joined by a two-lane
# bridge with a gap down the middle. Each tower's lowest floor holds the flag, a shock
# rifle and a rocket launcher, with three teleporters: one to the Redeemer chamber, one
# to the middle sniping nest, one to the top of the tower. The Big Keg o' Health waits at
# the centre of the asteroid.
# Stooge Wars has no CTF mode, so this is a documented deathmatch adaptation: the flag
# room is built as the landmark it is, without flag capture rules.

static func build_face(root: Node3D) -> Dictionary:
	var rock := Builder.quake_material("stone", Color(0.74, 0.70, 0.66))
	var warm := Builder.quake_material("stone", WARM)
	var cold := Builder.quake_material("stone", COLD)
	var deck := Builder.quake_material("floor")
	var trim := Builder.quake_material("trim")
	var rust := Builder.quake_material("rust")
	var hazard := Builder.palette_material("hazard")
	var cyan := Builder.neon_material(CYAN_LIGHT, 1.8)
	var amber := Builder.neon_material(SODIUM, 2.0)
	var violet := Builder.neon_material(VIOLET_LIGHT, 2.0)
	var ramps: Array = []
	var pads: Array = []
	var teleports: Array = []

	# ---- the asteroid: walkable ground between the towers, not a void
	_slab(root, "Asteroid", -36.0, 36.0, -96.0, 96.0, 0.0, 2.0, rock)
	for side: float in [-1.0, 1.0]:
		for z: float in [-52.0, -22.0, 22.0, 52.0]:
			Builder.add_box(root, "Ridge", Vector3(side * 31.0, 0.7, z), Vector3(4.0, 1.4, 9.0), rock)
			Builder.add_detail(root, "RidgeCap", Vector3(side * 31.0, 1.42, z), Vector3(3.4, 0.1, 8.4), rust)
		_light(root, Vector3(side * 26.0, 4.0, 0.0), CYAN_LIGHT, 0.8, 26.0)
		# Low ledges outside the towers, where the original scatters weapons and ammo.
		_slab(root, "FieldLedge", side * 24.0 - 3.0, side * 24.0 + 3.0, 28.0, 34.0, 1.0, 0.6, trim)
		_slab(root, "FieldLedge", side * 24.0 - 3.0, side * 24.0 + 3.0, -34.0, -28.0, 1.0, 0.6, trim)
	# The keg dais at the exact middle of the asteroid.
	_slab(root, "KegDais", -2.6, 2.6, -2.6, 2.6, 0.5, 0.5, trim)
	Builder.add_detail(root, "KegRing", Vector3(0, 0.52, 0), Vector3(5.6, 0.08, 5.6), cyan)

	# ---- two mirrored towers
	for side: float in [1.0, -1.0]:
		var warm_side := side > 0.0
		var hull := warm if warm_side else cold
		var glow := amber if warm_side else violet
		var lamp := SODIUM if warm_side else VIOLET_LIGHT
		var tag := "N" if warm_side else "S"
		var zf := 56.0 * side
		var zb := 84.0 * side
		var zmin := minf(zf, zb)
		var zmax := maxf(zf, zb)
		var zfront := zf - 0.5 * side
		var zback := zb + 0.5 * side
		var zr := 74.0 * side
		var zn := 66.0 * side
		var zarm := 76.0 * side
		var zterr := 94.0 * side

		# Shell: floor, sides, front (ground door and bridge arch), back (balcony door).
		_slab(root, "TowerFloor" + tag, -20.0, 20.0, zmin, zmax, 0.0, 1.0, Builder.quake_material("floor", WARM if warm_side else COLD))
		_wall_x(root, "TowerSide" + tag, -20.5, zmin, zmax, 0.0, 20.0, hull, 1.0)
		_wall_x(root, "TowerSide" + tag, 20.5, zmin, zmax, 0.0, 20.0, hull, 1.0)
		Builder.add_wall(root, "TowerFront" + tag, "z", zfront - 0.5, zfront + 0.5, -20.0, 20.0, 0.0, 14.0, [
			{"lo": -5.0, "hi": 5.0, "sill": 0.0, "top": 6.0},
		], hull)
		Builder.add_wall(root, "TowerFront" + tag, "z", zfront - 0.5, zfront + 0.5, -20.0, 20.0, 14.0, 20.0, [
			{"lo": -8.0, "hi": 8.0, "sill": 14.0, "top": 18.0},
		], hull)
		Builder.add_wall(root, "TowerBack" + tag, "z", zback - 0.5, zback + 0.5, -20.0, 20.0, 0.0, 14.0, [], hull)
		Builder.add_wall(root, "TowerBack" + tag, "z", zback - 0.5, zback + 0.5, -20.0, 20.0, 14.0, 20.0, [
			{"lo": -4.0, "hi": 4.0, "sill": 15.0, "top": 18.0},
		], hull)
		_slab(root, "Roof" + tag, -20.5, 20.5, zmin - 0.5, zmax + 0.5, 20.0, 0.8, hull)
		for edge: float in [-1.0, 1.0]:
			Builder.add_detail(root, "Parapet" + tag, Vector3(edge * 20.0, 20.6, (zmin + zmax) * 0.5), Vector3(0.5, 0.8, absf(zmax - zmin)), trim)
		Builder.add_detail(root, "Parapet" + tag, Vector3(0, 20.6, zmin), Vector3(41.0, 0.8, 0.5), trim)
		Builder.add_detail(root, "Parapet" + tag, Vector3(0, 20.6, zmax), Vector3(41.0, 0.8, 0.5), trim)

		# Level one: the mezzanine ring (back, front and east strips).
		_slab(root, "MezzBack" + tag, -20.0, 20.0, minf(zr, zb), maxf(zr, zb), 8.0, 0.7, deck)
		_slab(root, "MezzFront" + tag, -20.0, 20.0, minf(zf, 61.0 * side), maxf(zf, 61.0 * side), 8.0, 0.7, deck)
		_slab(root, "MezzEast" + tag, 14.0, 20.0, minf(zf, zr), maxf(zf, zr), 8.0, 0.7, deck)
		ramps.append(_ramp(root, "HallRamp" + tag, Vector3(-16.0, 0.0, 62.0 * side), Vector3(-16.0, 8.0, 74.0 * side), 5.0,
			Builder.quake_material("floor", WARM if warm_side else COLD), hazard))
		_kerb(root, "MezzKerb" + tag, -20.0, 20.0, 61.0 * side, 8.0, trim)
		_kerb_z(root, "MezzKerb" + tag, 14.0, minf(zf, zr), maxf(zf, zr), 8.0, trim)

		# Level two: the middle sniping nest, its side arms and the rear balcony.
		_slab(root, "Nest" + tag, -18.0, 18.0, minf(zf, zn), maxf(zf, zn), 15.0, 0.7, deck)
		_slab(root, "NestArm" + tag, -18.0, -14.0, minf(zn, zarm), maxf(zn, zarm), 15.0, 0.7, deck)
		_slab(root, "NestArm" + tag, 14.0, 18.0, minf(zn, zarm), maxf(zn, zarm), 15.0, 0.7, deck)
		_slab(root, "BackBalcony" + tag, -18.0, 18.0, minf(zarm, zb), maxf(zarm, zb), 15.0, 0.7, deck)
		ramps.append(_ramp(root, "NestRamp" + tag, Vector3(16.0, 8.0, 66.0 * side), Vector3(16.0, 15.0, 76.0 * side), 3.0,
			Builder.quake_material("floor", WARM if warm_side else COLD), hazard))
		for px: float in [-16.0, -10.0, 10.0, 16.0]:
			Builder.add_box(root, "NestPillar" + tag, Vector3(px, 16.5, 57.0 * side), Vector3(0.9, 3.0, 0.9), hull)
		_kerb(root, "NestKerb" + tag, -18.0, 18.0, 66.0 * side, 15.0, trim)

		# The Redeemer chamber, above the entrance and open to the drop.
		_slab(root, "RedeemerFloor" + tag, 4.0, 13.0, minf(zf, 64.0 * side), maxf(zf, 64.0 * side), 12.0, 0.6, trim)
		_wall_x(root, "RedeemerWall" + tag, 13.5, minf(zf, 64.0 * side), maxf(zf, 64.0 * side), 12.0, 15.0, hull, 0.6)
		_wall_z(root, "RedeemerWall" + tag, 64.5 * side, 4.0, 13.0, 12.0, 15.0, hull, 0.6)
		_kerb_z(root, "RedeemerKerb" + tag, 4.0, minf(zf, 64.0 * side), maxf(zf, 64.0 * side), 12.0, trim)

		# The rear terrace and its stair to the roof: the tower top is an outside climb.
		_slab(root, "RearTerrace" + tag, -8.0, 8.0, minf(zb, zterr), maxf(zb, zterr), 15.0, 0.7, trim)
		for px: float in [-6.5, 6.5]:
			Builder.add_box(root, "TerracePost" + tag, Vector3(px, 7.5, 89.0 * side), Vector3(0.6, 15.0, 0.6), rust)
		ramps.append(_ramp(root, "RoofStair" + tag, Vector3(0.0, 15.0, 92.0 * side), Vector3(0.0, 20.0, 84.0 * side), 4.0, trim, hazard))
		_rail(root, "TerraceRail" + tag, -8.0, 8.0, 94.0 * side, 15.0, trim, 0.9)
		_rail_z(root, "TerraceRail" + tag, -8.0, minf(zb, zterr), maxf(zb, zterr), 15.0, trim, 0.9)
		_rail_z(root, "TerraceRail" + tag, 8.0, minf(zb, zterr), maxf(zb, zterr), 15.0, trim, 0.9)

		# The flag room: a dais at the back of the lowest floor, with the pole and banner.
		_slab(root, "FlagDais" + tag, -6.0, 6.0, minf(78.0 * side, zb), maxf(78.0 * side, zb), 1.0, 1.0, trim)
		Builder.add_detail_cylinder(root, "FlagPole" + tag, Vector3(0, 4.0, 81.0 * side), 0.12, 0.12, 6.0, rust)
		Builder.add_detail(root, "Flag" + tag, Vector3(2.0, 6.0, 81.0 * side), Vector3(4.0, 2.4, 0.12), glow)
		Builder.add_detail(root, "FlagStripe" + tag, Vector3(0, 1.06, 81.0 * side), Vector3(11.0, 0.1, 1.0), hazard)

		# The three teleporters of the lowest floor.
		teleports.append(_teleport(root, Vector3(-10.0, 0.1, 66.0 * side), Vector3(8.0, 12.2, 60.0 * side), lamp, Builder.palette_material("steel")))
		teleports.append(_teleport(root, Vector3(0.0, 0.1, 66.0 * side), Vector3(0.0, 20.2, 70.0 * side), lamp, Builder.palette_material("steel")))
		teleports.append(_teleport(root, Vector3(10.0, 0.1, 66.0 * side), Vector3(0.0, 15.2, 62.0 * side), lamp, Builder.palette_material("steel")))

		# Interior columns, lamps and banners.
		for px: float in [-18.0, 18.0]:
			Builder.add_box(root, "HallColumn" + tag, Vector3(px, 4.0, 70.0 * side), Vector3(1.2, 8.0, 1.2), hull)
			Builder.add_detail(root, "HallColumnLamp" + tag, Vector3(px, 7.6, 70.0 * side), Vector3(1.4, 0.2, 1.4), glow)
		_light(root, Vector3(0, 6.0, 70.0 * side), lamp, 1.4, 18.0)
		_light(root, Vector3(0, 12.0, 60.0 * side), lamp, 1.1, 14.0)
		_light(root, Vector3(0, 18.0, 70.0 * side), lamp, 1.2, 16.0)
		_light(root, Vector3(0, 22.0, 70.0 * side), lamp, 1.0, 14.0)
		var kit = Builder._kit(root, 71 + int(side))
		kit.sign(Vector3(0, 11.0, 56.2 * side), Vector3(0, 0, -side), "TOWER " + ("ONE" if warm_side else "TWO"), lamp, 1.1)
		kit.sign(Vector3(0, 3.2, 56.2 * side), Vector3(0, 0, -side), "FLAG", lamp.darkened(0.35), 0.7)
		kit.grime(Vector3(0.0, 0.01, 74.0 * side), Vector2(14.0, 8.0), Vector3.UP)
		kit.commit()

	# ---- the bridge: two lanes with a gap down the middle
	for lane: float in [-5.0, 5.0]:
		_slab(root, "Bridge", lane - 2.0, lane + 2.0, -56.0, 56.0, 15.0, 0.7, deck)
		Builder.add_detail(root, "BridgeEdge", Vector3(lane, 15.06, 0), Vector3(0.16, 0.1, 112.0), cyan)
		for z in range(-52, 53, 8):
			Builder.add_detail(root, "BridgeRib", Vector3(lane, 14.6, float(z)), Vector3(3.6, 0.3, 0.4), trim)
		for edge: float in [-1.0, 1.0]:
			_kerb_z(root, "BridgeKerb", lane + edge * 2.0, -56.0, 56.0, 15.0, trim)
	for z: float in [-24.0, 24.0]:
		for lane: float in [-5.0, 5.0]:
			Builder.add_box(root, "BridgePylon", Vector3(lane, 7.5, z), Vector3(1.0, 15.0, 1.0), rust)
			Builder.add_detail(root, "BridgePylonLamp", Vector3(lane, 14.4, z), Vector3(1.3, 0.2, 1.3), cyan)
	_light(root, Vector3(0, 18.0, 0), CYAN_LIGHT, 0.9, 34.0)

	_fence(root, Vector2(36.0, 96.0), [3.0, 10.0, 18.0, 26.0], 40.0)

	# ---- metadata
	var spawns: Array = [
		Vector3(0, 1, 88), Vector3(-26, 1, 88), Vector3(26, 1, 88), Vector3(-14, 1, 88), Vector3(14, 1, 88),
		Vector3(0, 1, -88), Vector3(-26, 1, -88), Vector3(26, 1, -88), Vector3(-14, 1, -88), Vector3(14, 1, -88),
	]
	var pickups: Array = [
		{"pos": Vector3(0, 1.4, 0), "kind": "health"},
		{"pos": Vector3(-24, 1.8, 31), "kind": "rail"},
		{"pos": Vector3(24, 1.8, -31), "kind": "rail"},
		{"pos": Vector3(-24, 1.8, -31), "kind": "shotgun"},
		{"pos": Vector3(24, 1.8, 31), "kind": "shotgun"},
		{"pos": Vector3(0, 0.8, 31), "kind": "ammo"},
		{"pos": Vector3(0, 0.8, -31), "kind": "ammo"},
	]
	var spots: Array = [
		Vector3(-10, 0.8, 70), Vector3(10, 0.8, 74), Vector3(-16, 0.8, 80),
		Vector3(0, 8.8, 80), Vector3(17, 8.8, 60), Vector3(0, 8.8, 59),
		Vector3(-14, 15.8, 62), Vector3(14, 15.8, 62),
		Vector3(0, 20.8, 70), Vector3(-14, 20.8, 70),
		Vector3(24, 1.8, 31), Vector3(-24, 1.8, -31),
	]
	for side: float in [1.0, -1.0]:
		var tag := "N" if side > 0.0 else "S"
		pickups.append_array([
			{"pos": Vector3(-10, 0.9, 68.0 * side), "kind": "arc"},
			{"pos": Vector3(10, 0.9, 76.0 * side), "kind": "launcher"},
			{"pos": Vector3(-15, 0.9, 80.0 * side), "kind": "health"},
			{"pos": Vector3(15, 0.9, 80.0 * side), "kind": "health"},
			{"pos": Vector3(0, 1.9, 81.0 * side), "kind": "ammo"},
			{"pos": Vector3(-16, 0.9, 78.0 * side), "kind": "nailer"},
			{"pos": Vector3(0, 8.9, 59.0 * side), "kind": "ammo"},
			{"pos": Vector3(0, 8.9, 80.0 * side), "kind": "health"},
			{"pos": Vector3(17, 8.9, 60.0 * side), "kind": "ammo"},
			{"pos": Vector3(0, 15.9, 58.0 * side), "kind": "sniper"},
			{"pos": Vector3(-14, 15.9, 62.0 * side), "kind": "ammo"},
			{"pos": Vector3(14, 15.9, 62.0 * side), "kind": "ammo"},
			{"pos": Vector3(8, 12.6, 60.0 * side), "kind": "plasma"},
			{"pos": Vector3(0, 20.9, 58.0 * side), "kind": "sniper"},
			{"pos": Vector3(0, 20.9, 80.0 * side), "kind": "health"},
		])
		spots.append_array([
			Vector3(-10, 0.8, 68.0 * side), Vector3(10, 0.8, 76.0 * side),
			Vector3(0, 15.8, 58.0 * side), Vector3(8, 12.6, 60.0 * side),
			Vector3(0, 20.8, 58.0 * side), Vector3(0, 20.8, 80.0 * side),
		])
	return {
		"player_spawn": Vector3(0, 1, 88), "bot_spawn": Vector3(0, 1, -88),
		"spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": pads, "ramps": ramps, "teleports": teleports,
		"pickups": pickups, "weapon_spots": spots,
		"portal_spot": Vector3(5, 15.8, 0),
		"nav_nodes": {
			# Asteroid and the two aprons behind the towers.
			"n_apron": Vector3(0, 0.2, 88), "n_apron_w": Vector3(-26, 0.2, 88), "n_apron_e": Vector3(26, 0.2, 88),
			"n_west": Vector3(-30, 0.2, 70), "n_east": Vector3(30, 0.2, 70),
			"n_field_w": Vector3(-28, 0.2, 20), "n_field_e": Vector3(28, 0.2, 20), "keg": Vector3(4, 0.2, 0),
			# North tower: ground floor, mezzanine, nest, balcony, terrace, roof.
			"n_door": Vector3(0, 0.2, 60), "n_floor": Vector3(0, 0.2, 70), "n_dais": Vector3(0, 0.2, 76),
			"n_ramp_foot": Vector3(-16, 0.2, 60), "n_ramp_head": Vector3(-16, 8.2, 74),
			"n_mezz_back": Vector3(0, 8.2, 80), "n_mezz_e": Vector3(17, 8.2, 70), "n_mezz_front": Vector3(0, 8.2, 59),
			"n_ramp_b": Vector3(16, 8.2, 66), "n_balcony": Vector3(0, 15.2, 80),
			"n_arm_e": Vector3(16, 15.2, 70), "n_arm_w": Vector3(-16, 15.2, 70),
			"n_nest": Vector3(0, 15.2, 62), "n_nest_w": Vector3(-14, 15.2, 62), "n_nest_e": Vector3(14, 15.2, 62),
			"n_terrace": Vector3(0, 15.2, 87), "n_stair_foot": Vector3(0, 15.2, 93.5),
			"n_roof": Vector3(0, 20.2, 70), "n_roof_front": Vector3(0, 20.2, 60), "n_roof_back": Vector3(0, 20.2, 82),
			# The bridge, one lane.
			"n_bridge_n": Vector3(5, 15.2, 50), "n_bridge_mid": Vector3(5, 15.2, 0), "n_bridge_s": Vector3(5, 15.2, -50),
			# South tower, mirrored, with its own apron and field nodes.
			"s_apron": Vector3(0, 0.2, -88), "s_apron_w": Vector3(-26, 0.2, -88), "s_apron_e": Vector3(26, 0.2, -88),
			"s_west": Vector3(-30, 0.2, -70), "s_east": Vector3(30, 0.2, -70),
			"s_field_w": Vector3(-28, 0.2, -20), "s_field_e": Vector3(28, 0.2, -20),
			"s_door": Vector3(0, 0.2, -60), "s_floor": Vector3(0, 0.2, -70), "s_dais": Vector3(0, 0.2, -76),
			"s_ramp_foot": Vector3(-16, 0.2, -60), "s_ramp_head": Vector3(-16, 8.2, -74),
			"s_mezz_back": Vector3(0, 8.2, -80), "s_mezz_e": Vector3(17, 8.2, -70), "s_mezz_front": Vector3(0, 8.2, -59),
			"s_ramp_b": Vector3(16, 8.2, -66), "s_balcony": Vector3(0, 15.2, -80),
			"s_arm_e": Vector3(16, 15.2, -70), "s_arm_w": Vector3(-16, 15.2, -70),
			"s_nest": Vector3(0, 15.2, -62), "s_nest_w": Vector3(-14, 15.2, -62), "s_nest_e": Vector3(14, 15.2, -62),
			"s_terrace": Vector3(0, 15.2, -87), "s_stair_foot": Vector3(0, 15.2, -93.5),
			"s_roof": Vector3(0, 20.2, -70), "s_roof_front": Vector3(0, 20.2, -60), "s_roof_back": Vector3(0, 20.2, -82),
		},
		"nav_edges": [
			["n_apron", "n_apron_w"], ["n_apron_w", "n_west"], ["n_west", "n_field_w"],
			["n_apron", "n_apron_e"], ["n_apron_e", "n_east"], ["n_east", "n_field_e"],
			["n_field_w", "keg"], ["keg", "n_field_e"],
			["n_field_w", "n_door"], ["n_field_e", "n_door"],
			["n_door", "n_floor"], ["n_floor", "n_dais"],
			["n_floor", "n_ramp_foot"], ["n_ramp_foot", "n_ramp_head"], ["n_ramp_head", "n_mezz_back"],
			["n_mezz_back", "n_mezz_e"], ["n_mezz_e", "n_mezz_front"], ["n_mezz_front", "n_ramp_b"],
			["n_ramp_b", "n_balcony"], ["n_balcony", "n_arm_e"], ["n_arm_e", "n_nest_e"],
			["n_balcony", "n_arm_w"], ["n_arm_w", "n_nest_w"], ["n_nest_w", "n_nest"], ["n_nest_e", "n_nest"],
			["n_nest", "n_bridge_n"], ["n_bridge_n", "n_bridge_mid"], ["n_bridge_mid", "n_bridge_s"],
			["n_balcony", "n_terrace"], ["n_terrace", "n_stair_foot"], ["n_stair_foot", "n_roof_back"],
			["n_roof_back", "n_roof"], ["n_roof", "n_roof_front"],
			["s_apron", "s_apron_w"], ["s_apron_w", "s_west"], ["s_west", "s_field_w"],
			["s_apron", "s_apron_e"], ["s_apron_e", "s_east"], ["s_east", "s_field_e"],
			["s_field_w", "keg"], ["keg", "s_field_e"],
			["s_field_w", "s_door"], ["s_field_e", "s_door"],
			["s_door", "s_floor"], ["s_floor", "s_dais"],
			["s_floor", "s_ramp_foot"], ["s_ramp_foot", "s_ramp_head"], ["s_ramp_head", "s_mezz_back"],
			["s_mezz_back", "s_mezz_e"], ["s_mezz_e", "s_mezz_front"], ["s_mezz_front", "s_ramp_b"],
			["s_ramp_b", "s_balcony"], ["s_balcony", "s_arm_e"], ["s_arm_e", "s_nest_e"],
			["s_balcony", "s_arm_w"], ["s_arm_w", "s_nest_w"], ["s_nest_w", "s_nest"], ["s_nest_e", "s_nest"],
			["s_nest", "n_bridge_s"], ["n_bridge_s", "n_bridge_mid"],
			["s_balcony", "s_terrace"], ["s_terrace", "s_stair_foot"], ["s_stair_foot", "s_roof_back"],
			["s_roof_back", "s_roof"], ["s_roof", "s_roof_front"],
		],
		"nav_reach": 1.4,
	}

# =============================================================================== Deck 16
#
# DM-Deck16][ (UT99): the slime-pool hall with three levels joined by slopes, wrapped by
# the U-shaped corridor. The northwest chamber holds the flak cannon on its isle, the
# western hallway the rocket launcher in its blue alcove, the eastern hallway the flak
# dead end and the bridge over the southeast slime, and the south elevator area the
# platforms up to the Redeemer chamber. The shield belt's narrow catwalk hangs under the
# slopes over the pool.

static func build_deck(root: Node3D) -> Dictionary:
	var deck := Builder.quake_material("floor")
	var plate := Builder.quake_material("tech")
	var rust := Builder.quake_material("rust")
	var brick := Builder.quake_material("brick")
	var trim := Builder.quake_material("trim")
	var hazard := Builder.palette_material("hazard")
	var cyan := Builder.neon_material(CYAN_LIGHT, 1.4)
	var amber := Builder.neon_material(SODIUM, 1.8)
	var slime := Builder.neon_material(Color(0.42, 0.80, 0.12), 0.9)
	var ramps: Array = []
	var pads: Array = []

	# ---- floor, cut around the three slime pools
	_slab(root, "FloorWest", -38.0, -12.0, -30.0, -26.0, 0.0, 1.2, deck)
	_slab(root, "FloorWest", -38.0, -12.0, -22.0, 30.0, 0.0, 1.2, deck)
	_slab(root, "FloorWest", -38.0, -36.0, -26.0, -22.0, 0.0, 1.2, deck)
	_slab(root, "FloorWest", -30.0, -12.0, -26.0, -22.0, 0.0, 1.2, deck)
	_slab(root, "FloorEast", 12.0, 38.0, -30.0, 16.0, 0.0, 1.2, deck)
	_slab(root, "FloorEast", 12.0, 38.0, 24.0, 30.0, 0.0, 1.2, deck)
	_slab(root, "FloorEast", 12.0, 28.0, 16.0, 24.0, 0.0, 1.2, deck)
	_slab(root, "FloorEast", 36.0, 38.0, 16.0, 24.0, 0.0, 1.2, deck)
	_slab(root, "FloorNorth", -12.0, 12.0, -30.0, -7.0, 0.0, 1.2, deck)
	_slab(root, "FloorSouth", -12.0, 12.0, 7.0, 30.0, 0.0, 1.2, deck)

	# The main slime pool.
	_slab(root, "SumpFloor", -12.0, 12.0, -7.0, 7.0, -4.0, 1.0, brick)
	Builder.add_detail(root, "Slime", Vector3(0, -2.95, 0), Vector3(23.6, 0.1, 13.6), slime)
	_wall_x(root, "SumpWall", -12.4, -7.0, 7.0, -4.0, 0.0, brick, 0.8)
	_wall_x(root, "SumpWall", 12.4, -7.0, 7.0, -4.0, 0.0, brick, 0.8)
	_wall_z(root, "SumpWall", -7.4, -12.0, 12.0, -4.0, 0.0, brick, 0.8)
	_wall_z(root, "SumpWall", 7.4, -12.0, 12.0, -4.0, 0.0, brick, 0.8)
	Builder.add_detail(root, "SumpLip", Vector3(0, 0.02, -7.1), Vector3(24.0, 0.1, 0.3), hazard)
	Builder.add_detail(root, "SumpLip", Vector3(0, 0.02, 7.1), Vector3(24.0, 0.1, 0.3), hazard)
	_light(root, Vector3(0, -1.4, 0), Color(0.36, 0.9, 0.22), 1.1, 18.0)

	# Northwest chamber pool and its flak isle.
	_slab(root, "NWPoolFloor", -36.0, -30.0, -26.0, -22.0, -3.0, 1.0, brick)
	Builder.add_detail(root, "NWSlime", Vector3(-33.0, -2.55, -24.0), Vector3(5.6, 0.1, 3.6), slime)
	_wall_x(root, "NWPoolWall", -36.2, -26.0, -22.0, -3.0, 0.0, brick, 0.5)
	_wall_x(root, "NWPoolWall", -29.8, -26.0, -22.0, -3.0, 0.0, brick, 0.5)
	_wall_z(root, "NWPoolWall", -26.2, -36.0, -30.0, -3.0, 0.0, brick, 0.5)
	_wall_z(root, "NWPoolWall", -21.8, -36.0, -30.0, -3.0, 0.0, brick, 0.5)
	_slab(root, "FlakIsle", -35.0, -31.0, -25.0, -23.0, 0.8, 0.8, trim)
	ramps.append(_ramp(root, "IsleRamp", Vector3(-30.0, 0.0, -24.0), Vector3(-31.0, 0.8, -24.0), 3.0, trim, hazard))

	# Southeast pool and the flat bridge over it.
	_slab(root, "SEPoolFloor", 28.0, 36.0, 16.0, 24.0, -3.0, 1.0, brick)
	Builder.add_detail(root, "SESlime", Vector3(32.0, -2.55, 20.0), Vector3(7.6, 0.1, 7.6), slime)
	_wall_x(root, "SEPoolWall", 28.2, 16.0, 24.0, -3.0, 0.0, brick, 0.5)
	_wall_x(root, "SEPoolWall", 35.8, 16.0, 24.0, -3.0, 0.0, brick, 0.5)
	_wall_z(root, "SEPoolWall", 16.2, 28.0, 36.0, -3.0, 0.0, brick, 0.5)
	_wall_z(root, "SEPoolWall", 23.8, 28.0, 36.0, -3.0, 0.0, brick, 0.5)
	_slab(root, "SEBridge", 30.0, 34.0, 14.0, 26.0, 0.0, 0.3, plate)
	_kerb_z(root, "SEBridgeKerb", 30.0, 14.0, 26.0, 0.0, hazard)
	_kerb_z(root, "SEBridgeKerb", 34.0, 14.0, 26.0, 0.0, hazard)

	# ---- shell
	_wall_x(root, "WallWest", -38.5, -30.5, 30.5, 0.0, 14.0, plate, 1.0)
	_wall_x(root, "WallEast", 38.5, -30.5, 30.5, 0.0, 14.0, plate, 1.0)
	_wall_z(root, "WallNorth", -30.5, -38.5, 38.5, 0.0, 14.0, plate, 1.0)
	_wall_z(root, "WallSouth", 30.5, -38.5, 38.5, 0.0, 14.0, plate, 1.0)
	_slab(root, "Roof", -38.5, 38.5, -30.5, 30.5, 14.0, 0.8, plate)
	for z: float in [-20.0, 0.0, 20.0]:
		Builder.add_box(root, "RoofBeam", Vector3(0, 13.4, z), Vector3(77.0, 1.0, 0.9), rust)
	for x: float in [-28.0, -10.0, 8.0, 26.0]:
		Builder.add_detail(root, "RoofTruss", Vector3(x, 12.8, 0), Vector3(0.5, 2.0, 60.0), rust)
	_cable(root, Vector3(-37.0, 12.4, -24.0), Vector3(37.0, 12.4, -12.0), 2.2, 0.06)
	_cable(root, Vector3(-37.0, 12.4, 12.0), Vector3(37.0, 12.4, 24.0), 2.4, 0.06)

	# ---- hall walls, with the doors the routes need
	Builder.add_wall(root, "HallWest", "x", -24.5, -23.5, -18.0, 18.0, 0.0, 9.0, [
		{"lo": -4.0, "hi": 4.0, "sill": 0.0, "top": 6.0},
	], plate)
	_wall_x(root, "HallWest", -24.5, -18.0, 18.0, 9.0, 14.0, plate, 1.0)
	Builder.add_wall(root, "HallEast", "x", 23.5, 24.5, -18.0, 18.0, 0.0, 9.0, [
		{"lo": -4.0, "hi": 4.0, "sill": 0.0, "top": 6.0},
	], plate)
	Builder.add_wall(root, "HallEast", "x", 23.5, 24.5, -18.0, 18.0, 9.0, 14.0, [
		{"lo": 4.0, "hi": 8.0, "sill": 9.0, "top": 12.0},
	], plate)
	Builder.add_wall(root, "HallNorth", "z", -18.5, -17.5, -24.0, 24.0, 0.0, 9.0, [
		{"lo": -4.0, "hi": 4.0, "sill": 0.0, "top": 6.0},
	], plate)
	Builder.add_wall(root, "HallNorth", "z", -18.5, -17.5, -24.0, 24.0, 9.0, 14.0, [
		{"lo": -8.0, "hi": -2.0, "sill": 9.0, "top": 12.0},
	], plate)
	Builder.add_wall(root, "HallSouth", "z", 17.5, 18.5, -24.0, 24.0, 0.0, 9.0, [
		{"lo": -4.0, "hi": 4.0, "sill": 0.0, "top": 6.0},
	], plate)
	_wall_z(root, "HallSouth", 18.5, -24.0, 24.0, 9.0, 14.0, plate, 1.0)
	# Northwest chamber wall, with its doorway to the north hallway.
	Builder.add_wall(root, "NWWall", "x", -24.5, -23.5, -30.0, -18.0, 0.0, 10.0, [
		{"lo": -25.0, "hi": -20.0, "sill": 0.0, "top": 6.0},
	], plate)

	# ---- middle level: the ring around the pool
	_slab(root, "MidNorth", -24.0, 24.0, -18.0, -13.0, 4.5, 0.7, deck)
	_slab(root, "MidSouth", -24.0, 24.0, 13.0, 18.0, 4.5, 0.7, deck)
	_slab(root, "MidWest", -24.0, -19.0, -13.0, 2.0, 4.5, 0.7, deck)
	_slab(root, "MidEast", 19.0, 24.0, -13.0, 2.0, 4.5, 0.7, deck)
	_slab(root, "MidIsle", 2.0, 10.0, -14.0, -6.0, 4.5, 0.7, deck)
	ramps.append(_ramp(root, "SlopeWest", Vector3(-21.0, 0.0, 14.0), Vector3(-21.0, 4.5, 2.0), 4.0, deck, hazard))
	ramps.append(_ramp(root, "SlopeNorth", Vector3(-23.0, 4.5, 0.0), Vector3(-23.0, 9.0, -10.0), 2.0, deck, hazard))
	for z: float in [-13.0, 2.0]:
		_kerb(root, "MidKerb", -24.0, -19.0, z, 4.5, hazard)
		_kerb(root, "MidKerb", 19.0, 24.0, z, 4.5, hazard)
	_kerb(root, "MidKerb", -24.0, 24.0, -13.0, 4.5, hazard)
	_kerb(root, "MidKerb", -24.0, 24.0, 13.0, 4.5, hazard)

	# ---- upper level: the north ledge, the catwalk and the southeast sniper ledge
	_slab(root, "UpperLedge", -24.0, -2.0, -18.0, -10.0, 9.0, 0.7, deck)
	_slab(root, "NorthCatwalk", -10.0, 14.0, -30.0, -18.0, 9.0, 0.7, deck)
	_slab(root, "SELedge", 14.0, 24.0, 2.0, 10.0, 9.0, 0.7, deck)
	_slab(root, "EastLanding", 26.0, 34.0, 0.0, 6.0, 9.0, 0.7, deck)
	ramps.append(_ramp(root, "SlopeEast", Vector3(31.0, 0.0, 14.0), Vector3(31.0, 9.0, 2.0), 3.5, deck, hazard))
	_kerb(root, "UpperKerb", -24.0, -2.0, -10.0, 9.0, hazard)
	_kerb(root, "CatwalkKerb", -10.0, 14.0, -24.0, 9.0, hazard)
	_kerb(root, "SELedgeKerb", 14.0, 24.0, 2.0, 9.0, hazard)
	for x: float in [16.0, 22.0]:
		Builder.add_box(root, "SELedgePost", Vector3(x, 4.5, 6.0), Vector3(0.7, 9.0, 0.7), rust)
	for x: float in [-8.0, 2.0, 12.0]:
		Builder.add_box(root, "CatwalkPost", Vector3(x, 4.5, -24.0), Vector3(0.6, 9.0, 0.6), rust)

	# ---- the shield-belt catwalk under the slopes, over the pool
	_slab(root, "BeltCatwalk", -11.6, -10.2, -6.0, 6.0, 1.2, 0.3, trim)
	_kerb_z(root, "BeltKerb", -11.6, -6.0, 6.0, 1.2, hazard)
	_kerb_z(root, "BeltKerb", -10.2, -6.0, 6.0, 1.2, hazard)
	for z: float in [-4.0, 4.0]:
		Builder.add_detail_cylinder(root, "BeltPost", Vector3(-10.9, -1.4, z), 0.1, 0.1, 5.2, rust)
	pads.append(_pad(root, Vector3(-10.9, 1.3, 5.2), Vector3(-21.0, 4.5, 0.0), 12.0, cyan, Builder.palette_material("steel"), CYAN_LIGHT, 1.2))

	# ---- south elevator area and the Redeemer chamber above it
	_slab(root, "RedeemerFloor", -8.0, 8.0, 22.0, 28.0, 11.0, 0.7, plate)
	_wall_x(root, "RedeemerWall", -8.5, 22.0, 28.0, 11.0, 14.0, plate, 0.7)
	_wall_x(root, "RedeemerWall", 8.5, 22.0, 28.0, 11.0, 14.0, plate, 0.7)
	_wall_z(root, "RedeemerWall", 28.5, -8.0, 8.0, 11.0, 14.0, plate, 0.7)
	_kerb(root, "RedeemerKerb", -8.0, 8.0, 22.0, 11.0, hazard)
	for x: float in [-6.0, 6.0]:
		pads.append(_pad(root, Vector3(x, 0.1, 22.0), Vector3(x, 4.5, 15.0), 13.5, cyan, Builder.palette_material("steel"), CYAN_LIGHT, 1.8))
	pads.append(_pad(root, Vector3(0.0, 4.6, 16.0), Vector3(0.0, 11.1, 25.0), 16.0, amber, Builder.palette_material("steel"), SODIUM, 1.6))
	for x: float in [-12.0, 12.0]:
		Builder.add_box(root, "ElevatorCrate", Vector3(x, 1.2, 26.0), Vector3(3.0, 2.4, 3.0), rust)
		Builder.add_detail(root, "ElevatorCrateTop", Vector3(x, 2.5, 26.0), Vector3(3.1, 0.2, 3.1), hazard)

	# ---- the western blue rocket chamber
	_slab(root, "BlueRoof", -38.0, -34.0, 2.0, 8.0, 8.0, 0.7, plate)
	_wall_z(root, "BlueWall", 2.5, -38.0, -34.0, 0.0, 8.0, plate, 0.7)
	_wall_z(root, "BlueWall", 7.5, -38.0, -34.0, 0.0, 8.0, plate, 0.7)
	Builder.add_wall(root, "BlueDoor", "x", -34.5, -33.5, 2.0, 8.0, 0.0, 8.0, [
		{"lo": 4.0, "hi": 6.0, "sill": 0.0, "top": 5.0},
	], plate)
	Builder.add_detail(root, "BlueGlow", Vector3(-36.0, 6.6, 5.0), Vector3(3.0, 0.2, 4.0), cyan)

	# ---- the northwest flak chamber ledge and the eastern dead end
	for x: float in [-37.0, -25.0]:
		Builder.add_box(root, "NWCrate", Vector3(x, 1.1, -28.0), Vector3(2.4, 2.2, 2.4), rust)
	for x: float in [30.0, 36.0]:
		Builder.add_box(root, "EastCrate", Vector3(x, 1.1, -27.0), Vector3(2.6, 2.2, 2.6), rust)
		Builder.add_detail(root, "EastCrateTop", Vector3(x, 2.3, -27.0), Vector3(2.7, 0.2, 2.7), hazard)
	# The damage amplifier crate in the north hallway.
	Builder.add_box(root, "AmpCrate", Vector3(8.0, 1.0, -22.0), Vector3(3.0, 2.0, 3.0), rust)
	Builder.add_detail(root, "AmpCrateTop", Vector3(8.0, 2.1, -22.0), Vector3(3.1, 0.2, 3.1), amber)

	# ---- dressing and light
	var kit = Builder._kit(root, 916)
	for x: float in [-34.0, -26.0, 26.0, 34.0]:
		for z: float in [-26.0, 26.0]:
			kit.box(Vector3(x, 1.1, z), Vector3(2.4, 2.2, 2.4), "rust")
			kit.box(Vector3(x, 2.3, z), Vector3(2.5, 0.2, 2.5), "hazard")
	kit.fan(Vector3(0, 9.0, -29.4), Vector3(0, 0, 1), 3.4)
	kit.sign(Vector3(0, 12.0, -29.2), Vector3(0, 0, 1), "DECK 16", SODIUM, 1.3)
	kit.sign(Vector3(-20.0, 8.0, 29.2), Vector3(0, 0, -1), "TOXIC SUMP", Builder.ACID, 0.9)
	kit.sign(Vector3(28.0, 9.4, 29.2), Vector3(0, 0, -1), "BAY 4", SODIUM, 0.7)
	kit.grime(Vector3(-8.0, 0.01, 14.0), Vector2(10.0, 8.0), Vector3.UP)
	kit.grime(Vector3(16.0, 0.01, -16.0), Vector2(12.0, 10.0), Vector3.UP)
	kit.commit()
	for x: float in [-34.0, 34.0]:
		_light(root, Vector3(x, 11.0, 0), SODIUM, 1.2, 22.0)
	_light(root, Vector3(0, 12.0, 18), SODIUM, 0.9, 18.0)
	_light(root, Vector3(0, 12.0, -18), SODIUM, 0.9, 18.0)
	_light(root, Vector3(0, 6.0, 0), Color(0.5, 0.9, 0.4), 0.8, 20.0)

	_fence(root, Vector2(42.0, 34.0), [14.0, 22.0], 26.0)

	var spawns: Array = [
		Vector3(-34, 1, -24), Vector3(34, 1, -24), Vector3(-34, 1, 10), Vector3(34, 1, 10),
		Vector3(-20, 1, 24), Vector3(20, 1, 24), Vector3(-21, 5.5, -16), Vector3(21, 5.5, -16),
		Vector3(-8, 10.0, -14), Vector3(0, 1, 24),
	]
	var pickups: Array = [
		{"pos": Vector3(-36, 0.9, 5), "kind": "launcher"},
		{"pos": Vector3(-33, 1.5, -24), "kind": "flak"},
		{"pos": Vector3(34, 0.9, -27), "kind": "flak"},
		{"pos": Vector3(20, 9.9, 6), "kind": "sniper"},
		{"pos": Vector3(0, 9.9, -26), "kind": "sniper"},
		{"pos": Vector3(-10.9, 2.0, 0), "kind": "health"},
		{"pos": Vector3(-34, 0.9, 24), "kind": "health"},
		{"pos": Vector3(34, 0.9, 24), "kind": "health"},
		{"pos": Vector3(0, 0.9, 24), "kind": "health"},
		{"pos": Vector3(8, 2.9, -22), "kind": "ammo"},
		{"pos": Vector3(0, 4.8, 15), "kind": "ammo"},
		{"pos": Vector3(-8, 9.8, -14), "kind": "ammo"},
		{"pos": Vector3(-20.5, 4.8, -4), "kind": "ammo"},
		{"pos": Vector3(21, 4.8, -4), "kind": "ammo"},
		{"pos": Vector3(-30, 0.9, 24), "kind": "nailer"},
		{"pos": Vector3(0, 0.9, -24), "kind": "shotgun"},
		{"pos": Vector3(0, 11.7, 25), "kind": "plasma"},
		{"pos": Vector3(0, 11.7, 27), "kind": "health"},
	]
	var spots: Array = [
		Vector3(-16, 0.8, 14), Vector3(16, 0.8, 14), Vector3(0, 0.8, -15),
		Vector3(-34, 0.8, -24), Vector3(34, 0.8, -24), Vector3(-21, 4.8, -4),
		Vector3(21, 4.8, -4), Vector3(0, 4.8, 15), Vector3(-8, 9.8, -14),
		Vector3(20, 9.8, 6), Vector3(0, 9.8, -26), Vector3(0, 11.7, 25),
	]
	return {
		"player_spawn": Vector3(0, 1, 26), "bot_spawn": Vector3(0, 1, -27),
		"spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": pads, "ramps": ramps, "teleports": [],
		"pickups": pickups, "weapon_spots": spots,
		"portal_spot": Vector3(0, 0.8, 15),
		"nav_nodes": {
			"hall_w": Vector3(-16, 0.2, 14), "hall_nw": Vector3(-16, 0.2, -14), "hall_n": Vector3(0, 0.2, -15),
			"hall_ne": Vector3(16, 0.2, -14), "hall_e": Vector3(16, 0.2, 14), "hall_s": Vector3(0, 0.2, 15),
			"west_door": Vector3(-26, 0.2, 0), "east_door": Vector3(26, 0.2, 0),
			"ramp_a_foot": Vector3(-21, 0.2, 16), "ramp_a_head": Vector3(-21, 4.7, 1),
			"mid_w": Vector3(-20.5, 4.7, -4), "mid_n": Vector3(0, 4.7, -15), "mid_e": Vector3(21, 4.7, -4), "mid_s": Vector3(0, 4.7, 15),
			"ramp_b_foot": Vector3(-23, 4.7, 0), "ramp_b_head": Vector3(-23, 9.2, -12),
			"upper_w": Vector3(-20, 9.2, -14), "upper_e": Vector3(-8, 9.2, -14), "catwalk": Vector3(2, 9.2, -26),
			"ramp_c_foot": Vector3(31, 0.2, 15), "ramp_c_head": Vector3(31, 9.2, 2),
			"upper_east": Vector3(30, 9.2, 3), "sniper_se": Vector3(20, 9.2, 6),
			"elev": Vector3(0, 0.2, 24), "nw_ledge": Vector3(-28, 0.2, -24), "nw_isle": Vector3(-33, 1.2, -24),
			"north_hall": Vector3(0, 0.2, -24), "ne_corner": Vector3(30, 0.2, -24),
			"east_dead": Vector3(34, 0.2, -27), "east_s": Vector3(32, 0.2, 20), "east_sw": Vector3(32, 0.2, 28),
			"east_n": Vector3(32, 0.2, -10), "west_blue": Vector3(-36, 0.2, 5), "sw_curve": Vector3(-30, 0.2, 24),
		},
		"nav_edges": [
			["hall_w", "hall_nw"], ["hall_nw", "hall_n"], ["hall_n", "hall_ne"], ["hall_ne", "hall_e"],
			["hall_e", "hall_s"], ["hall_s", "hall_w"],
			["hall_w", "west_door"], ["hall_e", "east_door"],
			["west_door", "sw_curve"], ["west_door", "west_blue"], ["west_door", "nw_ledge"],
			["nw_ledge", "nw_isle"], ["nw_ledge", "north_hall"], ["north_hall", "hall_n"],
			["north_hall", "ne_corner"], ["ne_corner", "east_n"], ["east_n", "east_door"],
			["east_door", "east_s"], ["east_s", "east_sw"], ["east_s", "east_dead"], ["east_s", "ramp_c_foot"],
			["ramp_c_foot", "ramp_c_head"], ["ramp_c_head", "upper_east"], ["upper_east", "sniper_se"],
			["hall_s", "elev"], ["elev", "sw_curve"], ["hall_s", "ramp_a_foot"],
			["ramp_a_foot", "ramp_a_head"], ["ramp_a_head", "mid_w"],
			["mid_w", "mid_n"], ["mid_n", "mid_e"], ["mid_e", "mid_s"], ["mid_s", "mid_w"],
			["mid_w", "ramp_b_foot"], ["ramp_b_foot", "ramp_b_head"], ["ramp_b_head", "upper_w"],
			["upper_w", "upper_e"], ["upper_e", "catwalk"], ["mid_s", "ramp_a_head"],
		],
		"nav_reach": 1.4,
	}

# =============================================================================== Phobos
#
# DM-Phobos (UT99): a satellite interior of three connected levels around a central
# atrium, with the southeast stair corridor, the northeast flak corridor and its secret,
# and Lift 1 in the southwest up to the sniper tower. The roof is the Outer Space area:
# two wings, a thin west ledge holding the Redeemer, and low gravity.

static func build_phobos(root: Node3D) -> Dictionary:
	var floor_mat := Builder.quake_material("floor")
	var plate := Builder.quake_material("tech", Color(0.86, 0.90, 1.0))
	var white := Builder.quake_material("trim", Color(0.92, 0.95, 1.0))
	var rust := Builder.quake_material("rust")
	var trim := Builder.quake_material("trim")
	var cyan := Builder.neon_material(CYAN_LIGHT, 1.9)
	var amber := Builder.neon_material(SODIUM, 1.6)
	var glass := Builder.create_material(Color(0.02, 0.05, 0.10), 0.2, 0.12, Color(0.10, 0.22, 0.38), 0.55)
	var hazard := Builder.palette_material("hazard")
	var ramps: Array = []
	var pads: Array = []

	# ---- the station floor and shell
	_slab(root, "StationFloor", -30.0, 30.0, -30.0, 30.0, 0.0, 1.2, floor_mat)
	_wall_x(root, "Hull", -30.5, -30.5, 30.5, 0.0, 12.0, plate, 1.0)
	_wall_x(root, "Hull", 30.5, -30.5, 30.5, 0.0, 12.0, plate, 1.0)
	_wall_z(root, "Hull", -30.5, -30.5, 30.5, 0.0, 12.0, plate, 1.0)
	_wall_z(root, "Hull", 30.5, -30.5, 30.5, 0.0, 12.0, plate, 1.0)
	# Window bands: the station is looking at Phobos, not at a wall.
	for side: float in [-1.0, 1.0]:
		Builder.add_detail(root, "HullGlass", Vector3(side * 30.0, 6.0, 0), Vector3(0.2, 3.2, 44.0), glass)
		Builder.add_detail(root, "HullGlass", Vector3(0, 6.0, side * 30.0), Vector3(44.0, 3.2, 0.2), glass)
		for z: float in [-18.0, -6.0, 6.0, 18.0]:
			Builder.add_detail(root, "HullRib", Vector3(side * 30.2, 6.0, z), Vector3(0.4, 12.0, 0.6), white)
	# The west hull door to the sniper tower.
	Builder.add_wall(root, "HullWest", "x", -31.0, -30.0, -30.0, 30.0, 0.0, 12.0, [
		{"lo": 19.0, "hi": 25.0, "sill": 0.0, "top": 6.0},
	], plate)

	# ---- central room: lower floor, middle ring, upper ledges
	Builder.add_wall(root, "CoreNorth", "z", -15.0, -14.0, -14.0, 14.0, 0.0, 9.0, [
		{"lo": -4.0, "hi": 4.0, "sill": 0.0, "top": 8.0},
	], plate)
	Builder.add_wall(root, "CoreNorth", "z", -15.0, -14.0, -14.0, 14.0, 9.0, 12.0, [
		{"lo": -4.0, "hi": 4.0, "sill": 9.6, "top": 12.0},
	], plate)
	Builder.add_wall(root, "CoreSouth", "z", 14.0, 15.0, -14.0, 14.0, 0.0, 5.0, [
		{"lo": -4.0, "hi": 4.0, "sill": 0.0, "top": 4.6},
	], plate)
	Builder.add_wall(root, "CoreSouth", "z", 14.0, 15.0, -14.0, 14.0, 5.0, 12.0, [
		{"lo": 6.0, "hi": 10.0, "sill": 5.0, "top": 8.0},
	], plate)
	for side: float in [-1.0, 1.0]:
		var xa := minf(side * 14.0, side * 15.0)
		var xb := maxf(side * 14.0, side * 15.0)
		Builder.add_wall(root, "CoreSide", "x", xa, xb, -14.0, 14.0, 0.0, 5.0, [
			{"lo": -4.0, "hi": 4.0, "sill": 0.0, "top": 4.6},
		], plate)
		Builder.add_wall(root, "CoreSide", "x", xa, xb, -14.0, 14.0, 5.0, 12.0, [
			{"lo": 6.0, "hi": 10.0, "sill": 5.0, "top": 8.0},
		], plate)

	# Middle ring at five metres.
	_slab(root, "MidNorth", -14.0, 14.0, -14.0, -9.0, 5.0, 0.7, plate)
	_slab(root, "MidSouth", -14.0, 14.0, 9.0, 14.0, 5.0, 0.7, plate)
	_slab(root, "MidWest", -14.0, -9.0, -9.0, 9.0, 5.0, 0.7, plate)
	_slab(root, "MidEast", 9.0, 14.0, -9.0, 9.0, 5.0, 0.7, plate)
	ramps.append(_ramp(root, "StairRamp", Vector3(10.0, 0.0, 24.0), Vector3(10.0, 5.0, 14.0), 4.0, floor_mat, hazard))
	for z: float in [-9.0, 9.0]:
		_kerb(root, "MidKerb", -14.0, -9.0, z, 5.0, hazard)
		_kerb(root, "MidKerb", 9.0, 14.0, z, 5.0, hazard)
	_kerb(root, "MidKerb", -14.0, 14.0, -9.0, 5.0, hazard)
	_kerb(root, "MidKerb", -14.0, 14.0, 9.0, 5.0, hazard)

	# Upper ledges at ten metres: the north strip runs out onto the roof.
	_slab(root, "UpperNorth", -14.0, 14.0, -14.0, -9.0, 10.0, 0.7, plate)
	_slab(root, "UpperWest", -14.0, -9.0, -9.0, 2.0, 10.0, 0.7, plate)
	ramps.append(_ramp(root, "UpperRamp", Vector3(-11.0, 5.0, 8.0), Vector3(-11.0, 10.0, 2.0), 3.0, plate, hazard))
	_kerb(root, "UpperKerb", -14.0, 14.0, -9.0, 10.0, hazard)
	_kerb_z(root, "UpperKerb", -9.0, -9.0, 2.0, 10.0, hazard)

	# ---- the roof: Outer Space, with the atrium open in the middle
	_slab(root, "RoofNorth", -30.0, 30.0, -30.0, -14.0, 10.0, 0.8, plate)
	_slab(root, "RoofSouth", -30.0, 30.0, 14.0, 30.0, 10.0, 0.8, plate)
	_slab(root, "RoofWest", -30.0, -14.0, -14.0, 14.0, 10.0, 0.8, plate)
	_slab(root, "RoofEast", 14.0, 30.0, -14.0, 14.0, 10.0, 0.8, plate)
	# Railings around the atrium, broken where the upper ledge comes out.
	for side: float in [-1.0, 1.0]:
		_rail(root, "RoofRail", side * 14.0 - 0.1, side * 14.0 + 0.1, -14.0, 10.0, cyan, 0.9)
		_rail(root, "RoofRail", side * 14.0 - 0.1, side * 14.0 + 0.1, 14.0, 10.0, cyan, 0.9)
	_rail(root, "RoofRail", -14.0, -4.0, -14.0, 10.0, cyan, 0.9)
	_rail(root, "RoofRail", 4.0, 14.0, -14.0, 10.0, cyan, 0.9)
	_rail(root, "RoofRail", -14.0, 14.0, 14.0, 10.0, cyan, 0.9)
	# Wing markings and the low-gravity lift from the upper ledge.
	for x: float in [-24.0, 24.0]:
		Builder.add_detail(root, "WingStripe", Vector3(x, 10.02, 0), Vector3(0.4, 0.04, 28.0), amber)
	for z: float in [-24.0, 24.0]:
		Builder.add_detail(root, "WingStripe", Vector3(0, 10.02, z), Vector3(56.0, 0.04, 0.4), amber)
	pads.append(_pad(root, Vector3(0.0, 10.1, -10.0), Vector3(0.0, 10.1, -22.0), 12.5, cyan, Builder.palette_material("steel"), CYAN_LIGHT, 1.6))

	# The thin west ledge and the Redeemer above the west wing.
	_slab(root, "ThinLedge", -30.0, -28.0, -2.0, 2.0, 14.0, 0.6, trim)
	ramps.append(_ramp(root, "LedgeRamp", Vector3(-24.0, 10.0, 6.0), Vector3(-28.0, 14.0, 0.0), 2.5, trim, hazard))
	_rail(root, "LedgeRail", -30.0, -28.0, 2.0, 14.0, cyan, 0.8)
	_rail_z(root, "LedgeRail", -28.0, -2.0, 2.0, 14.0, cyan, 0.8)

	# ---- Lift 1 and the sniper tower, southwest
	_slab(root, "TowerDeck", -38.0, -30.0, 18.0, 26.0, 6.0, 0.8, plate)
	ramps.append(_ramp(root, "TowerRamp", Vector3(-26.0, 0.0, 22.0), Vector3(-30.0, 6.0, 22.0), 3.5, plate, hazard))
	pads.append(_pad(root, Vector3(-24.0, 0.1, 22.0), Vector3(-34.0, 6.0, 22.0), 15.0, cyan, Builder.palette_material("steel"), CYAN_LIGHT, 1.6))
	for edge: float in [-1.0, 1.0]:
		_rail(root, "TowerRail", -38.0, -30.0, 18.0 if edge < 0.0 else 26.0, 6.0, cyan, 0.9)
		_rail_z(root, "TowerRail", -38.0 if edge < 0.0 else -30.0, 18.0, 26.0, 6.0, cyan, 0.9)
	Builder.add_box(root, "TowerMast", Vector3(-37.0, 9.0, 25.0), Vector3(0.5, 6.0, 0.5), rust)
	Builder.add_detail(root, "TowerBeacon", Vector3(-37.0, 12.2, 25.0), Vector3(0.8, 0.8, 0.8), amber)
	_light(root, Vector3(-37.0, 11.0, 25.0), SODIUM, 1.4, 16.0)

	# ---- the flak corridor and its secret, northeast
	Builder.add_wall(root, "FlakWall", "z", -14.5, -13.5, 14.0, 30.0, 0.0, 8.0, [
		{"lo": 18.0, "hi": 22.0, "sill": 0.0, "top": 5.0},
	], plate)
	Builder.add_wall(root, "SecretWall", "x", 26.0, 27.0, -30.0, -24.0, 0.0, 8.0, [
		{"lo": -28.0, "hi": -26.0, "sill": 0.0, "top": 4.0},
	], plate)
	_slab(root, "SecretRoof", 26.0, 30.0, -30.0, -24.0, 8.0, 0.7, plate)
	Builder.add_detail(root, "SecretGlow", Vector3(28.0, 7.4, -27.0), Vector3(3.0, 0.2, 4.0), cyan)

	# ---- dressing and light
	var kit = Builder._kit(root, 44)
	for x: float in [-22.0, 22.0]:
		kit.box(Vector3(x, 1.0, -22.0), Vector3(2.0, 2.0, 2.0), "rust")
		kit.box(Vector3(x, 0.7, 22.0), Vector3(1.6, 1.4, 1.6), "hazard")
	kit.sign(Vector3(0, 8.0, -29.2), Vector3(0, 0, 1), "PHOBOS", Color(0.92, 0.96, 1.0), 1.2)
	kit.sign(Vector3(-29.2, 4.0, 0), Vector3(1, 0, 0), "LIFT 1", SODIUM, 0.8)
	kit.sign(Vector3(29.2, 4.0, 0), Vector3(-1, 0, 0), "FLAK BAY", CYAN_LIGHT, 0.8)
	kit.sign(Vector3(0, 4.0, 29.2), Vector3(0, 0, -1), "STAIRS", SODIUM, 0.8)
	kit.grime(Vector3(0, 0.01, -20.0), Vector2(12.0, 8.0), Vector3.UP)
	kit.grime(Vector3(18.0, 0.01, 18.0), Vector2(9.0, 9.0), Vector3.UP)
	kit.commit()
	_light(root, Vector3(-20.0, 8.0, -20.0), CYAN_LIGHT, 0.9, 20.0)
	_light(root, Vector3(20.0, 8.0, 20.0), CYAN_LIGHT, 0.9, 20.0)
	_light(root, Vector3(0, 8.0, 0), Color(0.5, 0.85, 1.0), 0.8, 30.0)
	_light(root, Vector3(0, 13.0, -22.0), Color(0.55, 0.7, 1.0), 0.7, 26.0)
	_light(root, Vector3(0, 13.0, 22.0), Color(0.55, 0.7, 1.0), 0.7, 26.0)

	_fence(root, Vector2(40.0, 34.0), [10.0, 18.0, 26.0], 30.0)

	var spawns: Array = [
		Vector3(-20, 1, 24), Vector3(20, 1, 24), Vector3(0, 1, 22),
		Vector3(-24, 1, -24), Vector3(24, 1, -24), Vector3(0, 1, -24),
		Vector3(-20, 11, -22), Vector3(20, 11, -22), Vector3(-20, 11, 22), Vector3(20, 11, 22),
	]
	var pickups: Array = [
		{"pos": Vector3(0, 0.9, 10), "kind": "arc"},
		{"pos": Vector3(11, 0.9, 0), "kind": "launcher"},
		{"pos": Vector3(22, 0.9, -20), "kind": "nailer"},
		{"pos": Vector3(-24, 0.9, 24), "kind": "flak"},
		{"pos": Vector3(-33, 6.9, 22), "kind": "sniper"},
		{"pos": Vector3(0, 10.9, -26), "kind": "sniper"},
		{"pos": Vector3(16, 10.9, 26), "kind": "laser"},
		{"pos": Vector3(-29, 14.9, 0), "kind": "plasma"},
		{"pos": Vector3(0, 0.9, 0), "kind": "health"},
		{"pos": Vector3(-20, 0.9, 20), "kind": "health"},
		{"pos": Vector3(20, 0.9, 20), "kind": "health"},
		{"pos": Vector3(0, 5.8, 11), "kind": "ammo"},
		{"pos": Vector3(0, 10.8, -11), "kind": "ammo"},
		{"pos": Vector3(-26, 10.9, 0), "kind": "health"},
		{"pos": Vector3(26, 10.9, 0), "kind": "ammo"},
		{"pos": Vector3(0, 10.9, 28), "kind": "health"},
		{"pos": Vector3(-16, 10.9, -26), "kind": "ammo"},
		{"pos": Vector3(-35, 6.9, 24), "kind": "ammo"},
		{"pos": Vector3(28, 0.9, -26), "kind": "health"},
		{"pos": Vector3(10, 5.8, 12), "kind": "ammo"},
	]
	var spots: Array = [
		Vector3(0, 0.8, 10), Vector3(11, 0.8, 0), Vector3(-11, 0.8, 0), Vector3(0, 0.8, -10),
		Vector3(22, 0.8, -20), Vector3(-24, 0.8, 24), Vector3(0, 5.8, 11), Vector3(11, 5.8, 0),
		Vector3(0, 10.8, -11), Vector3(-33, 6.8, 22), Vector3(26, 10.8, 0), Vector3(-29, 14.8, 0),
	]
	return {
		"player_spawn": Vector3(0, 1, 24), "bot_spawn": Vector3(0, 1, -24),
		"spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"gravity_at": func(at: Vector3) -> float: return 0.42 if at.y > 9.5 else 1.0,
		"jump_pads": pads, "ramps": ramps, "teleports": [],
		"pickups": pickups, "weapon_spots": spots,
		"portal_spot": Vector3(0, 0.8, 6),
		"nav_nodes": {
			"core": Vector3(0, 0.2, 0), "south": Vector3(0, 0.2, 22), "sw": Vector3(-22, 0.2, 22),
			"west": Vector3(-22, 0.2, 0), "nw": Vector3(-22, 0.2, -22), "north": Vector3(0, 0.2, -22),
			"ne": Vector3(22, 0.2, -22), "east": Vector3(22, 0.2, 0), "se": Vector3(22, 0.2, 22),
			"lift1": Vector3(-24, 0.2, 24), "stairs_foot": Vector3(10, 0.2, 26),
			"flak": Vector3(22, 0.2, -20), "secret": Vector3(28, 0.2, -26),
			"mid_s": Vector3(0, 5.2, 11), "mid_sw": Vector3(-11, 5.2, 11), "mid_w": Vector3(-11, 5.2, 0),
			"mid_nw": Vector3(-11, 5.2, -11), "mid_n": Vector3(0, 5.2, -11), "mid_ne": Vector3(11, 5.2, -11),
			"mid_e": Vector3(11, 5.2, 0), "mid_se": Vector3(11, 5.2, 11), "stairs_head": Vector3(10, 5.2, 12),
			"up_ramp_foot": Vector3(-11, 5.2, 8), "up_ramp_head": Vector3(-11, 10.2, 2),
			"up_w": Vector3(-11, 10.2, -4), "up_n": Vector3(0, 10.2, -11),
			"roof_n": Vector3(0, 10.2, -24), "roof_nw": Vector3(-22, 10.2, -22), "roof_w": Vector3(-22, 10.2, 0),
			"roof_sw": Vector3(-22, 10.2, 22), "roof_s": Vector3(0, 10.2, 24), "roof_se": Vector3(22, 10.2, 22),
			"roof_e": Vector3(22, 10.2, 0), "roof_ne": Vector3(22, 10.2, -22),
		},
		"nav_edges": [
			["core", "south"], ["core", "west"], ["core", "north"], ["core", "east"],
			["south", "sw"], ["sw", "west"], ["west", "nw"], ["nw", "north"],
			["north", "ne"], ["ne", "east"], ["east", "se"], ["se", "south"],
			["west", "lift1"], ["south", "stairs_foot"], ["stairs_foot", "stairs_head"], ["stairs_head", "mid_s"],
			["east", "flak"], ["flak", "secret"],
			["mid_s", "mid_sw"], ["mid_sw", "mid_w"], ["mid_w", "mid_nw"], ["mid_nw", "mid_n"],
			["mid_n", "mid_ne"], ["mid_ne", "mid_e"], ["mid_e", "mid_se"], ["mid_se", "mid_s"],
			["mid_w", "up_ramp_foot"], ["up_ramp_foot", "up_ramp_head"], ["up_ramp_head", "up_w"],
			["up_w", "up_n"], ["up_n", "roof_n"],
			["roof_n", "roof_nw"], ["roof_nw", "roof_w"], ["roof_w", "roof_sw"], ["roof_sw", "roof_s"],
			["roof_s", "roof_se"], ["roof_se", "roof_e"], ["roof_e", "roof_ne"], ["roof_ne", "roof_n"],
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
