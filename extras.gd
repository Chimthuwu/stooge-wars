extends RefCounted
# Nine more guns, slots 6 to 14 (indices 5 to 13):
#   NAILGUN        a quick stream of nails. The separate SUPER NAILGUN fires a piercing three-nail burst.
#   NAILER         a fast stream of light hits, held down
#   ARC RIFLE      a violet beam that arcs on to a second target near the first
#   GRENADIER      bouncing grenades on a fuse
#   PLASMA CANNON  one huge slow ball and a very big blast. Rare.
#   SAWBLADE       a spinning disc that ricochets off walls up to four times: bank it round corners
#   STICKY MINES   lobbed charges that stick where they land and blow when someone comes near. Four at most
#   GLAIVE         a blade that flies out and comes back, cutting everyone it passes, both ways
#   THUMPER        a short cone of force: hurts what is in front and throws you the other way
# Slot 15 (index 14) is the portal gun, which lives in game.gd; its place here is a blank.
# Slots 11 to 15 (kinds 16 to 20) are the five guns added after it:
#   PUMP SHOTGUN   a pump-action fan of eight pellets, short reach, a slow pump between shots
#   FLAMETHROWER   hold to fire: a cone of six flame lines, close range, quick
#   LIGHTNING GUN  a jagged hitscan bolt that chains to up to three fighters near the first
#   SHRINKER       rare. A hit shrinks the fighter to 40% for 8 s; it takes 1.5x damage while small
#   FREEZER        rare. A hit slows the fighter to 35% speed for 4 s, with a frost veil
# game.gd calls into this through a handful of hooks; the rest lives here.

const Kit := preload("res://gun_kit.gd")
const BlastFx := preload("res://blast_fx.gd")

const FIRST := 5
const COUNT := 16
const NAMES := ["NAILGUN", "NAILER", "ARC RIFLE", "GRENADIER", "PLASMA CANNON", "SAWBLADE", "STICKY MINES", "GLAIVE", "THUMPER", "PORTAL GUN", "SUPER NAILGUN",
	"PUMP SHOTGUN", "FLAMETHROWER", "LIGHTNING GUN", "SHRINKER", "FREEZER"]
const KINDS := {"supernail": 15, "rail": 5, "nailer": 6, "arc": 7, "grenade": 8, "plasma": 9, "plasma_bolt": 9, "saw": 10, "saw_denial": 10, "sticky": 11, "glaive": 12, "thump": 13,
	"pump": 16, "flame": 17, "lightning": 18, "shrink": 19, "freeze": 20}
const AMMO := [60, 60, 14, 8, 3, 10, 6, 12, 8, 0, 40, 8, 240, 12, 6, 6]            # what one pickup gives in the open worlds
const AMMO_MAX := [180, 180, 42, 24, 9, 30, 18, 36, 24, 0, 120, 24, 480, 36, 18, 18]
const WAIT := [0.12, 0.075, 0.5, 0.75, 2.1, 0.55, 0.6, 0.3, 0.9, 0.0, 0.9, 0.85, 0.1, 0.2, 0.9, 0.9]
const COLOURS := Kit.EXTRA_COLOURS
const CUES := ["sniper", "rifle", "laser", "rocket", "flak", "laser", "rocket", "rifle", "flak", "portal_fire", "rifle",
	"rifle", "rocket", "portal_fire", "laser", "laser"]
const REMOTE := 10   # on the wire, slot i is sent as REMOTE + i: the five new guns are 21 to 25
# Slots with no alternate fire: the nailgun, the portal gun, the super nailgun and the five new guns.
const NO_ALT := [0, 9, 10, 11, 12, 13, 14, 15]

# What shows up as pickups. Plasma is the rare one and is picked apart from these; so are the
# shrinker and the freezer, which swap() hands out one time in a hundred each.
const POOL := ["rail", "nailer", "arc", "grenade", "saw", "sticky", "glaive", "thump", "supernail", "pump", "flame", "lightning"]

const PUMP_PELLETS := 8
const PUMP_DAMAGE := 5
const PUMP_SPREAD := 0.07    # radians either side of where you look
const PUMP_REACH := 22.0     # metres
const FLAME_LINES := 6
const FLAME_DAMAGE := 3
const FLAME_SPREAD := 0.22   # radians: the cone's rim
const FLAME_REACH := 7.0
const FLAME_HISS := 0.3      # seconds between the flame's sound, so a held trigger does not drone
const ZAP_DAMAGE := 20
const ZAP_CHAIN := 3         # fighters it can jump on to after the first
const ZAP_CHAIN_DAMAGE := 14
const ZAP_REACH := 9.0       # metres between one hit and the next
const SHRINK_TIME := 8.0     # seconds a shrunk fighter stays small (a second hit refreshes it)
const FREEZE_TIME := 4.0     # seconds a frozen fighter stays slowed

const GRENADE_BOUNCE := 0.85   # share of speed a grenadier grenade keeps per bounce (was 0.55)
const GRENADE_FUSE := 2.4      # seconds (was 1.7): long enough to see the bouncing
const NAIL_DAMAGE := 16      # a stream of these, one nail per shot
const SUPER_NAIL_DAMAGE := 48   # each of the three nails in a super burst
const SUPER_NAIL_PIERCE := 4
const SAW_SPEED := 34.0
const SAW_BOUNCES := 4
const SAW_DAMAGE := 55
const SAW_SELF := 30         # what your own blade does to you when it ricochets back
const STICKY_MOST := 4       # a fifth one sets off the oldest
const STICKY_REACH := 3.5    # how near someone has to come
const STICKY_ARM := 0.6
const GLAIVE_SPEED := 22.0   # was 32: it was far too quick to dodge
const GLAIVE_OUT := 24.0     # metres before it turns back
const GLAIVE_DAMAGE := 55
const GLAIVE_MAX := 3        # outbound blades at once, per fighter
const THUMP_REACH := 9.0
const THUMP_CONE := 0.85     # radians either side of where you look
const THUMP_DAMAGE := 80
const THUMP_PUSH := 15.0
const ALT_REMOTE := 40     # alternate-fire codes on the wire: ALT_REMOTE + weapon index
# Alt-fire waits and ammo costs, by extras slot (rail, nailer, arc, grenade, plasma, saw, sticky, glaive, thump, portal).
const ALT_WAIT := [1.1, 0.055, 0.95, 0.7, 0.16, 0.8, 0.0, 0.25, 1.4, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const ALT_COST := [3, 1, 2, 1, 1, 1, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0]

var game
var models: Array = []
var waits: Array = []
var bolts: Array = []     # everything in flight: grenades, balls, saws, mines and glaives
var glows: Dictionary = {}
var beams: Dictionary = {}
var ball_meshes: Dictionary = {}
var flame_hiss := 0.0    # seconds until the flamethrower may sound again

# ---------------------------------------------------------------- setup and looks

func setup(owner_game) -> void:
	game = owner_game
	waits.resize(COUNT)
	waits.fill(0.0)
	for i in COUNT:
		var model := Node3D.new()
		model.name = "Viewmodel" + NAMES[i].replace(" ", "")
		model.visible = false
		game.viewmodel_container.add_child(model)
		if FIRST + i != 14: # game owns the portal gun and its two live colours
			var kit := Kit.new()
			kit.extra(model, FIRST + i)
			kit.build(model)
		models.append(model)

func show(kind: int) -> void:
	for i in models.size():
		if is_instance_valid(models[i]):
			models[i].visible = (kind == FIRST + i)

func glow(kind: int) -> StandardMaterial3D:
	var colour: Color = COLOURS[clampi(kind - FIRST, 0, COUNT - 1)]
	if not glows.has(colour):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = colour
		glows[colour] = material
	return glows[colour]

func art(item: Node3D, kind: int) -> void:
	var slot := kind - FIRST
	var art_node := Node3D.new()
	item.add_child(art_node)
	Kit.build_world(art_node, kind)
	art_node.position.z = 0.28
	art_node.scale = Vector3.ONE * 1.25
	var tag := Label3D.new()
	tag.text = NAMES[slot]
	tag.modulate = COLOURS[slot]
	tag.position = Vector3(0, 0.85, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.pixel_size = 0.006
	item.add_child(tag)

# Pickup kinds: a share of the usual guns become one of these, the same one every time at a place.
func swap(kind: String, at: Vector3) -> String:
	if not kind in ["launcher", "shotgun", "sniper", "laser"]:
		return kind
	var roll := absi(hash(Vector3i(at.round()))) % 100
	if roll >= 55:
		return kind
	if roll < 4:
		return "plasma"
	# Rare: the shrinker and the freezer are not in POOL. One swapped pickup in a hundred each,
	# against roughly four in a hundred for each common gun (about four times rarer).
	if roll == 6 and game.arena_choice >= game.SKY:
		return "beam"   # the open worlds; arenas give the cannon its own spot (game._spread_guns)
	if roll == 4:
		return "shrink"
	if roll == 5:
		return "freeze"
	return POOL[posmod(roll * 7 + int(at.x + at.z), POOL.size())]

# ---------------------------------------------------------------- firing

func update(delta: float) -> void:
	for i in COUNT:
		waits[i] = maxf(0.0, waits[i] - delta)
	flame_hiss = maxf(0.0, flame_hiss - delta)
	for i in range(bolts.size() - 1, -1, -1):
		if not _step(bolts[i], delta):
			var node: Node3D = bolts[i].node
			if is_instance_valid(node):
				node.queue_free()
			bolts.remove_at(i)

func reset() -> void:
	for b in bolts:
		if is_instance_valid(b.node):
			b.node.queue_free()
	bolts.clear()
	waits.fill(0.0)

# The super nailgun: three nails fanned a little, each going through up to four fighters.
func _super_burst(from: Vector3, basis: Basis, muzzle: Vector3, mine: bool) -> void:
	var forward := -basis.z
	for k in 3:
		var fan := 0.03
		var aim: Vector3 = (forward + basis.x * randf_range(-fan, fan) + basis.y * randf_range(-fan, fan)).normalized()
		_hitscan(from, aim, muzzle, SUPER_NAIL_DAMAGE, SUPER_NAIL_PIERCE, COLOURS[10], 0.03, 0.4)

# What other players see of a super burst: three lines, no damage.
func _super_visual(from: Vector3, forward: Vector3) -> void:
	for k in 3:
		var aim: Vector3 = (forward + Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03), 0.0)).normalized()
		var query := PhysicsRayQueryParameters3D.create(from + aim * 0.8, from + aim * 400.0)
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
		var end: Vector3 = from + aim * 400.0 if hit.is_empty() else hit.position
		_beam(from + aim * 0.8, end, COLOURS[10], 0.03, 0.4)

func fire(kind: int) -> void:
	var slot := kind - FIRST
	if game.switch_state != game.SwitchState.NONE or waits[slot] > 0.0 or not (game.owned[kind] or game.warming):
		return
	# Up to three glaives out at once; a returning blade has already freed its slot.
	if slot == 7 and bolts.filter(func(b): return b.kind == "glaive" and int(b.get("owner", -1)) == game.mp.me() and not b.back).size() >= GLAIVE_MAX:
		return
	waits[slot] = WAIT[slot] * game._fire_rate()
	game._share_shot(REMOTE + slot)
	if slot != 12:
		game._play_cue(CUES[slot])
	elif flame_hiss <= 0.0:
		game._play_cue(CUES[slot])
		flame_hiss = FLAME_HISS
	_recoil(slot)
	game._spend(kind)
	var camera: Camera3D = game.camera
	var basis := camera.global_transform.basis
	var from := camera.global_position
	var forward := -basis.z
	var muzzle: Vector3 = models[slot].to_global(Kit.MUZZLES[kind])
	match slot:
		0:
			var nail_spread := 0.02
			forward = (forward + basis.x * randf_range(-nail_spread, nail_spread) + basis.y * randf_range(-nail_spread, nail_spread)).normalized()
			_hitscan(from, forward, muzzle, NAIL_DAMAGE, 1, COLOURS[0], 0.014, 0.1)
		1:
			var spread := 0.025
			forward = (forward + basis.x * randf_range(-spread, spread) + basis.y * randf_range(-spread, spread)).normalized()
			_hitscan(from, forward, muzzle, 11, 1, COLOURS[1], 0.012, 0.09)
		2:
			var struck := _hitscan(from, forward, muzzle, 48, 1, COLOURS[2], 0.03, 0.12)
			_arc_on(struck, from)
		8:
			_thump(from, forward, true)
		10:
			_super_burst(from, basis, muzzle, true)
		11:
			_pump_shot(from, forward, muzzle)
		12:
			game.shot_art.flame(game.mp.me(), muzzle, forward)
			var aims := _spray_aims(forward, FLAME_LINES, FLAME_SPREAD, true)
			for i in aims.size():
				_hitscan(from, aims[i], muzzle, FLAME_DAMAGE, 2, _flame_colour(i), 0.0, 0.0, FLAME_REACH)
		13:
			var zap := _hitscan(from, forward, muzzle, ZAP_DAMAGE, 1, COLOURS[13], 0.02, 0.15, 400.0, true)
			_arc_on(zap, from, ZAP_CHAIN, ZAP_REACH, ZAP_CHAIN_DAMAGE, COLOURS[13], true)
		14:
			_ray_effect(from, forward, muzzle, COLOURS[14], 0.03, 0.4, "shrink")
		15:
			_ray_effect(from, forward, muzzle, COLOURS[15], 0.03, 0.4, "freeze")
		_:
			_throw(slot, from, forward, true)
	game._update_hud()

# The directions a spray of shots goes in. Random inside a square of `spread` (a fan), or,
# with `ring`, round the rim of a cone so the lines fan out evenly rather than bunching.
func _spray_aims(forward: Vector3, count: int, spread: float, ring: bool) -> Array:
	var side := forward.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = forward.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(forward).normalized()
	var aims: Array = []
	for k in count:
		var offset: Vector3
		if ring:
			var a := k * TAU / count + randf_range(-0.4, 0.4)
			offset = (side * cos(a) + up * sin(a)) * randf_range(0.2, 1.0) * spread
		else:
			offset = side * randf_range(-spread, spread) + up * randf_range(-spread, spread)
		aims.append((forward + offset).normalized())
	return aims

# Flame lines alternate orange and yellow, so the fan reads as fire.
func _flame_colour(i: int) -> Color:
	return COLOURS[12] if i % 2 == 0 else Color(1.0, 0.85, 0.25)

# What other players see of the new guns: the same pictures, never their damage.
func _new_visual(slot: int, from: Vector3, forward: Vector3) -> void:
	match slot:
		11:
			game.shot_art.blast(from + forward * 0.8, forward)
			for aim in _spray_aims(forward, PUMP_PELLETS, PUMP_SPREAD, false):
				var query := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + aim * PUMP_REACH)
				var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
				game.shot_art.tracer(from + forward * 0.8, from + aim * PUMP_REACH if hit.is_empty() else hit.position, COLOURS[11])
				if not hit.is_empty():
					game._impact_effect(hit.position, false, hit.get("normal", Vector3.UP))
		12:
			game.shot_art.flame("remote", from + forward * 0.8, forward)
		13:
			_ray_effect(from, forward, from + forward * 0.8, COLOURS[13], 0.02, 0.15, "", true)
		14:
			_ray_effect(from, forward, from + forward * 0.8, COLOURS[14], 0.03, 0.4, "")
		15:
			_ray_effect(from, forward, from + forward * 0.8, COLOURS[15], 0.03, 0.4, "")

# A ray to the first thing in its way. The beam is drawn from `muzzle`. With an effect name
# ("shrink" or "freeze") and a fighter struck, that fighter gets the effect. Bots only: a
# remote player's body is driven by their own machine, so there it is the picture alone.
func _ray_effect(from: Vector3, forward: Vector3, muzzle: Vector3, colour: Color, width: float, life: float, effect: String = "", jag: bool = false, reach: float = 400.0) -> void:
	var query := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + forward * reach)
	query.exclude = game.own_rids()
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = from + forward * reach if hit.is_empty() else hit.position
	_line(muzzle, end, colour, width, life, jag)
	if hit.is_empty():
		return
	game._impact_effect(end, false, hit.get("normal", Vector3.UP))
	if effect == "" or not game._is_enemy(hit.collider):
		return
	if effect == "shrink":
		game.shrinking.hit(game.mp.me(), hit.collider)   # bots and players alike
		return
	var victim = game.mp.bots.get(game.mp.id_of(hit.collider))
	if victim == null:
		return
	if effect == "freeze":
		victim.freeze(FREEZE_TIME)

# A spray of lines for the pump and the flame, as the others see them.
func _spray_visual(from: Vector3, forward: Vector3, count: int, spread: float, reach: float, width: float, life: float, ring: bool, colours: Array) -> void:
	var aims := _spray_aims(forward, count, spread, ring)
	for i in aims.size():
		_ray_effect(from, aims[i], from + aims[i] * 0.8, colours[i % colours.size()], width, life, "", false, reach)

# The pump's eight pellets. Each is its own line; the first fighter in a line takes the pellet.
func _pump_shot(from: Vector3, forward: Vector3, muzzle: Vector3) -> void:
	game.shot_art.blast(muzzle, forward)
	for aim in _spray_aims(forward, PUMP_PELLETS, PUMP_SPREAD, false):
		var struck := _hitscan(from, aim, muzzle, PUMP_DAMAGE, 1, COLOURS[11], 0.0, 0.0, PUMP_REACH)
		# _hitscan goes quiet at width 0, so the pellet and its strike are drawn here.
		var end: Vector3 = struck.position if not struck.is_empty() else from + aim * PUMP_REACH
		game.shot_art.tracer(muzzle, end, COLOURS[11])
		if not struck.is_empty():
			game._impact_effect(end, false, struck.get("normal", Vector3.UP))

# Everything that flies, from where and which way it was fired. Shared by your own shots and others'.
func _throw(slot: int, from: Vector3, forward: Vector3, mine: bool, alt: bool = false, owner: int = -1) -> void:
	match slot:
		3:
			if alt:
				_launch(from + forward * 0.9, forward * 22.0 + Vector3.UP * 2.0, "grenade", mine, 1.05, owner)
			else:
				_launch(from + forward * 0.9, forward * 17.0 + Vector3.UP * 4.5, "grenade", mine, 0.0, owner)
		4:
			if alt:
				_launch(from + forward * 1.1, forward * 30.0, "plasma_bolt", mine, 0.0, owner)
			else:
				_launch(from + forward * 1.1, forward * 15.0, "plasma", mine, 0.0, owner)
		5:
			if alt:
				_launch(from + forward * 0.9, forward * 20.0, "saw_denial", mine, 3.5, owner)
			else:
				_launch(from + forward * 0.9, forward * SAW_SPEED, "saw", mine, 0.0, owner)
		6:
			if mine:
				var laid: Array = bolts.filter(func(b): return b.kind == "sticky" and b.mine)
				if laid.size() >= STICKY_MOST:
					_blast(laid[0].node.global_position, laid[0])
					laid[0].node.queue_free()
					bolts.erase(laid[0])
			_launch(from + forward * 0.9, forward * 15.0 + Vector3.UP * 3.0, "sticky", mine, 0.0, owner)
		7:
			_launch(from + forward * 0.9, forward * GLAIVE_SPEED, "glaive", mine, 0.0, owner)
			bolts[-1].merge({"start": from, "back": false, "hits": {}})

# A cone of force. Yours hurts what is in front of you and pushes you away from where you look:
# aimed at the floor, that is a jump.
func _thump(from: Vector3, forward: Vector3, mine: bool) -> void:
	var colour: Color = COLOURS[8]
	var side := forward.cross(Vector3.UP if absf(forward.y) < 0.95 else Vector3.RIGHT).normalized()
	var up := side.cross(forward).normalized()
	for i in 8:
		var a := i * TAU / 8.0
		var ray := (forward + (side * cos(a) + up * sin(a)) * tan(THUMP_CONE) * 0.8).normalized()
		_beam(from + forward * 0.8, from + ray * THUMP_REACH * 0.7, colour, 0.05, 0.18)
	game._impact_effect(from + forward * 2.0, true, -forward, mine)
	if not mine:
		return
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var bodies: Array = game.mp.bodies().map(func(body): return body.get_rid())
	for enemy in game._foes():
		if not is_instance_valid(enemy):
			continue
		var chest: Vector3 = enemy.global_position + Vector3.UP * 0.8
		var d: float = from.distance_to(chest)
		if d > THUMP_REACH or d < 0.01 or forward.angle_to(chest - from) > THUMP_CONE:
			continue
		var query := PhysicsRayQueryParameters3D.create(from, chest)
		query.exclude = bodies + [enemy.get_rid()]
		if game.zombie.active or game.invasion.active: query.collision_mask = 1    # one of a horde is no cover for the next
		if not space.intersect_ray(query).is_empty():
			continue
		game._damage_enemy(enemy, int(THUMP_DAMAGE * (1.0 - 0.6 * d / THUMP_REACH)), from, true)
		game._trigger_hitmarker()
	game.player.velocity += -forward * THUMP_PUSH

func _recoil(slot: int, alt := false) -> void:
	Kit.cycle(models[slot], alt)
	var heavy: float = [0.22, 0.04, 0.08, 0.14, 0.24, 0.1, 0.1, 0.08, 0.3, 0.0, 0.14, 0.3, 0.02, 0.1, 0.12, 0.12][slot]
	game.viewmodel_recoil_pos = Vector3(randf_range(-0.01, 0.01), heavy * 0.09, heavy * 0.32)
	game.viewmodel_recoil_rot = heavy * 0.38
	if is_instance_valid(game.viewmodel_flash_light):
		game.viewmodel_flash_light.light_color = COLOURS[slot]
		game.viewmodel_flash_light.light_energy = 2.5 + heavy * 6.0

# A line that can go through several fighters. Returns where it ended and the last body hit.
func _hitscan(from: Vector3, forward: Vector3, muzzle: Vector3, damage: int, pierce: int, colour: Color, width: float, life: float, reach: float = 400.0, jag: bool = false) -> Dictionary:
	var quiet := width <= 0.0
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var skip: Array = game.own_rids()
	var end := from + forward * reach
	var last := {}
	var hits := 0
	var start := from
	for step in pierce + 2:
		var query := PhysicsRayQueryParameters3D.create(start, from + forward * reach)
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			end = from + forward * reach
			break
		end = hit.position
		last = hit
		if game._is_enemy(hit.collider):
			game._damage_enemy(hit.collider, damage, end, true)
			game._trigger_hitmarker()
			if quiet and colour != Color(0, 0, 0, 0) and damage == FLAME_DAMAGE:
				game.burning.ignite(hit.collider, game.mp.me())
			if not quiet:
				game._impact_effect(end, false, hit.get("normal", Vector3.UP))
			hits += 1
			if hits >= pierce:
				break
			skip.append(hit.collider.get_rid())
			start = end + forward * 0.1
			continue
		if quiet:
			break
		game._impact_effect(end, false, hit.get("normal", Vector3.UP))
		if game.mp.id_of(hit.collider) == 0:
			game._place_impact_mark(hit, damage > 60)
			game._play_cue_3d("impact", end)
		break
	_line(muzzle, end, colour, width, life, jag)
	return last

# The arc rifle's beam jumps on to the nearest other fighter within reach of where it landed.
# The lightning gun's chain is the same jump, drawn jagged.
func _arc_on(struck: Dictionary, from: Vector3, count: int = 1, reach: float = 9.0, dmg: int = 26, colour: Color = Color(0.72, 0.35, 1.0), jag: bool = false) -> void:
	if struck.is_empty() or not game._is_enemy(struck.collider):
		return
	var at: Vector3 = struck.position
	var done := {struck.collider.get_instance_id(): true}
	for jump in count:
		var best = null
		var best_d := reach
		for enemy in game._foes():
			if not is_instance_valid(enemy) or done.has(enemy.get_instance_id()):
				continue
			var d: float = at.distance_to(enemy.global_position + Vector3.UP * 0.8)
			if d < best_d:
				best_d = d
				best = enemy
		if not best:
			return
		var to: Vector3 = best.global_position + Vector3.UP * 0.8
		game._damage_enemy(best, dmg, to, true)
		_line(at, to, colour, 0.022, 0.14, jag)
		done[best.get_instance_id()] = true
		at = to

# A line for a beam or a bolt of lightning: straight, or (jag) broken into short pieces with a
# little random kink at each joint, so it crackles rather than laser-points.
func _line(a: Vector3, b: Vector3, colour: Color, width: float, life: float, jag: bool = false) -> void:
	if width <= 0.0:
		return
	if not jag:
		if width < 0.025 and life < 0.2:
			game.shot_art.tracer(a, b, colour, width, true)   # nails and pellets travel
		elif width < 0.04 and life < 0.2:
			# The arc rifle: a fat crackling bolt, two strands of it.
			_line(a, b, colour, width * 1.6, 0.24, true)
			_line(a, b, colour.lightened(0.6), width * 0.5, 0.24, true)
			game.arms.flash(b, (a - b).normalized(), colour)
		else:
			_beam(a, b, colour, width, life)
		return
	var along := b - a
	var side := along.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = along.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(along).normalized()
	var points: Array = [a]
	for i in range(1, 6):
		points.append(a + along * (float(i) / 6.0) + side * randf_range(-0.12, 0.12) + up * randf_range(-0.12, 0.12))
	points.append(b)
	for i in range(points.size() - 1):
		_beam(points[i], points[i + 1], colour, width, life)

func _launch(at: Vector3, velocity: Vector3, kind: String, mine: bool = true, life_override: float = 0.0, owner: int = -1) -> void:
	var node: Node3D = game.shot_art.thrown(kind)
	node.position = at
	game.add_child(node)
	var life: float = life_override if life_override > 0.0 else {"plasma": 4.0, "plasma_bolt": 2.5, "saw": 2.6, "saw_denial": 3.5, "sticky": 25.0, "glaive": 4.0}.get(kind, GRENADE_FUSE)
	bolts.append({"node": node, "v": velocity, "kind": kind, "life": life, "mine": mine, "bounces": 0, "stuck": false, "arm": STICKY_ARM, "hits": {}, "owner": owner if owner >= 0 else (game.mp.me() if mine else -1)})

# One step of anything in flight. False when it is spent.
func _step(b: Dictionary, delta: float) -> bool:
	var node: Node3D = b.node
	if not is_instance_valid(node) or game.game_state != "playing":
		return false
	b.life -= delta
	if b.life <= 0.0 and b.kind in ["saw", "saw_denial", "glaive"]:
		return false
	match b.kind:
		"saw":
			return _step_saw(b, node, delta)
		"saw_denial":
			return _step_saw_denial(b, node, delta)
		"sticky":
			if b.stuck:
				return _step_mine(b, node, delta)
		"glaive":
			return _step_glaive(b, node, delta)
	var plasma: bool = b.kind in ["plasma", "plasma_bolt"]
	if not plasma:
		b.v.y -= 18.0 * delta
	var start := node.global_position
	var finish: Vector3 = start + b.v * delta
	var hit := _ray(start, finish)
	if hit.is_empty():
		node.global_position = finish
	else:
		var body = hit.collider
		if plasma or game._is_enemy(body):
			_blast(hit.position + hit.normal * 0.2, b)
			return false
		if b.kind == "sticky":
			# It sticks where it lands, and waits.
			node.global_position = hit.position + hit.normal * 0.12
			b.stuck = true
			b.v = Vector3.ZERO
			b.life = 25.0
			return true
		# A grenade bounces, rubbery: it keeps most of its speed each time.
		node.global_position = hit.position + hit.normal * 0.2
		b.v = b.v.bounce(hit.normal) * GRENADE_BOUNCE
	if b.life <= 0.0:
		_blast(node.global_position, b)
		return false
	return true

func _ray(start: Vector3, finish: Vector3, hits_player: bool = false) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	if not hits_player:
		query.exclude = game.own_rids()
	return game.get_world_3d().direct_space_state.intersect_ray(query)

# Straight on, off every wall, until it bites someone or runs out of bounces.
func _step_saw(b: Dictionary, node: Node3D, delta: float) -> bool:
	game.shot_art.aim_disc(node, b.v)
	var start := node.global_position
	# Your own blade can come back at you once it has bounced, like flak; never on the way out.
	var hit := _ray(start, start + b.v * delta, b.bounces > 0 or not b.mine)
	if hit.is_empty():
		node.global_position = start + b.v * delta
		return true
	if hit.collider == game.player:
		if b.mine:
			game._player_damage(SAW_SELF, hit.position, true, game.mp.me())
		game._impact_effect(hit.position, false, hit.get("normal", Vector3.UP), b.mine)
		return false
	if game._is_enemy(hit.collider):
		if b.mine:
			game._damage_enemy(hit.collider, SAW_DAMAGE, hit.position, true)
			game._trigger_hitmarker()
		game._impact_effect(hit.position, false, hit.get("normal", Vector3.UP), b.mine)
		return false
	b.bounces += 1
	game._impact_effect(hit.position, false, hit.normal, b.mine)
	game._play_cue_3d("impact", hit.position)
	if b.bounces > SAW_BOUNCES:
		return false
	node.global_position = hit.position + hit.normal * 0.15
	b.v = b.v.bounce(hit.normal)
	return true

# A laid mine: armed after a moment, then it waits for someone to come close.
func _step_mine(b: Dictionary, node: Node3D, delta: float) -> bool:
	b.arm -= delta
	var lit: float = 0.6 + 0.4 * sin(b.life * (14.0 if b.arm <= 0.0 else 4.0))
	node.scale = Vector3.ONE * (0.9 + 0.2 * lit)   # it breathes while it waits
	if b.life <= 0.0:
		_blast(node.global_position, b)
		return false
	if b.arm > 0.0:
		return true
	var at := node.global_position
	# Yours watch for your enemies. Someone else's only matters when it is you who walks up to it.
	var near: Array = game._foes() if b.mine else [game.player]
	for body in near:
		if is_instance_valid(body) and at.distance_to(body.global_position + Vector3.UP * 0.8) < STICKY_REACH:
			_blast(at, b)
			return false
	return true

# Everything a spinning blade that passes through bodies can cut: fighters and the dead, and the
# people who live in the map (they are not in _foes()).
func _cuttable() -> Array:
	var list: Array = game._foes()
	for crowd in game.get_tree().get_nodes_in_group("civilians"):
		list.append_array(crowd.people)
	return list

# A blade cuts what it passes: for a creature that says how big it is, anywhere on its body, so the big
# ones are not missed by a blade at head height; for everyone else, within `reach` of the chest.
func _blade_near(blade: Vector3, body, reach: float) -> bool:
	var feet: Vector3 = body.global_position
	var kind = body.get("kind")
	if not (kind is Dictionary and kind.has("height")):
		return blade.distance_to(feet + Vector3.UP * 0.8) < reach
	var spine := Vector3(feet.x, clampf(blade.y, feet.y + 0.3, feet.y + float(kind.height)), feet.z)
	return blade.distance_to(spine) < reach - 0.4 + float(kind.get("radius", 0.4))

# Out to its full reach or the first wall, then home again through anything. It cuts each
# fighter once on the way out and once on the way back.
func _step_glaive(b: Dictionary, node: Node3D, delta: float) -> bool:
	game.shot_art.aim_disc(node, b.v)
	var at := node.global_position
	var home: Vector3 = b.start
	if b.mine:
		home = game.player.global_position + Vector3.UP * 0.8
	elif int(b.get("owner", -1)) >= 0 and is_instance_valid(game.mp.body_of(int(b.get("owner", -1)))):
		home = game.mp.body_of(int(b.get("owner", -1))).global_position + Vector3.UP * 0.8
	if b.back:
		if at.distance_to(home) < 1.6:
			return false
		b.v = (home - at).normalized() * GLAIVE_SPEED
		node.global_position = at + b.v * delta
	else:
		var hit := _ray(at, at + b.v * delta)
		if not hit.is_empty() and not game._is_enemy(hit.collider):
			game._impact_effect(hit.position, false, hit.normal, b.mine)
			b.back = true
			b.hits = {}
		else:
			node.global_position = at + b.v * delta
		if node.global_position.distance_to(b.start) > GLAIVE_OUT:
			b.back = true
			b.hits = {}
	if b.mine:
		for enemy in _cuttable():
			if not is_instance_valid(enemy) or enemy.get("alive") == false or b.hits.has(enemy.get_instance_id()):
				continue
			var chest: Vector3 = enemy.global_position + Vector3.UP * 0.8
			if _blade_near(node.global_position, enemy, 1.3):
				b.hits[enemy.get_instance_id()] = true
				game._damage_enemy(enemy, GLAIVE_DAMAGE, chest, true)
				game._trigger_hitmarker()
				game._impact_effect(chest, false, Vector3.UP)
	return true

func _blast(at: Vector3, b: Dictionary) -> void:
	var plasma: bool = b.kind == "plasma"
	var radius: float = {"plasma": 7.0, "plasma_bolt": 3.5, "sticky": 4.5, "grenade": 9.5}.get(b.kind, 5.5)
	var damage: float = {"plasma": 120.0, "plasma_bolt": 38.0, "sticky": 100.0, "grenade": 150.0}.get(b.kind, 85.0)
	if b.kind == "grenade":
		# A proper bang (blast_fx.gd): flash, fireball, smoke, sparks, dust, light and a scorch, and a
		# second thump under the first. The creatures of an open world still feel it as before.
		if b.mine and game.sky_world and is_instance_valid(game.sky_world):
			game.sky_world.splash(at, 5.0)
		BlastFx.spawn(game.arena_root if is_instance_valid(game.arena_root) else game, at, 1.3)
		game._play_cue_3d("flak", at)
	else:
		game._impact_effect(at, true, Vector3.UP, b.mine)
	game._play_cue_3d("blast", at)
	if plasma:
		game._play_cue_3d("flak", at)
		_beam(at - Vector3.UP * radius * 0.3, at + Vector3.UP * radius * 0.3, COLOURS[4], 0.5, 0.35)
	# Someone else's blast is only a picture here: the one who fired it deals the damage.
	if not b.mine:
		return
	if plasma and game.sky_world and is_instance_valid(game.sky_world):
		game.sky_world.splash(at, radius)   # the open worlds' creatures feel the whole of it
	if game.zombie.active: game.zombie.splash(at,radius,damage)
	game.invasion.splash(at, radius, damage)
	if game.arena_info.has("wildlife"): game.arena_info.wildlife.splash(at, radius, damage)
	if game.arena_info.has("traffic"): game.arena_info.traffic.panic(at)
	game.riding.splash(at, radius, damage, game.mp.me())
	for crowd in game.get_tree().get_nodes_in_group("civilians"):
		crowd.splash(at, radius, int(damage))
	for enemy in game._enemies():
		if not is_instance_valid(enemy):
			continue
		var d: float = at.distance_to(enemy.global_position + Vector3.UP * 0.8)
		if d < radius:
			game._damage_enemy(enemy, int(damage * (1.0 - 0.7 * d / radius)), at, true)
			game._trigger_hitmarker()
	var chest: Vector3 = game.player.global_position + Vector3.UP * 0.8
	var d: float = at.distance_to(chest)
	if d < radius and game.game_state == "playing":
		var fall := 1.0 - d / radius
		game._player_damage(int(damage * 0.35 * fall), at, true)
		# The push is the point: a blast at your feet is a way up.
		game.player.velocity += (chest - at).normalized() * 16.0 * fall


# ---------------------------------------------------------------- alternate fire

# Right-click attacks. Each has a distinct job and price (ALT_WAIT / ALT_COST):
# rail overcharge pierce, nailer focused stream, arc double-chain, grenadier short-fuse
# grenade, plasma rapid bolts, saw area-denial disc, sticky manual detonation,
# glaive recall-all, thumper radial pulse.
func alt_fire(kind: int) -> void:
	var slot := kind - FIRST
	if slot < 0 or slot >= COUNT or slot in NO_ALT:
		return   # the nailgun, the super nailgun and the five new guns have no alternate fire
	if game.switch_state != game.SwitchState.NONE or waits[slot] > 0.0 or not (game.owned[kind] or game.warming):
		return
	var me: int = game.mp.me()
	if slot == 6:
		var laid: Array = bolts.filter(func(b): return b.kind == "sticky" and int(b.get("owner", -1)) == me)
		if laid.is_empty():
			return
		waits[slot] = 0.5 * game._fire_rate()
		Kit.cycle(models[slot], true)
		game._share_shot(ALT_REMOTE + kind)
		game._play_cue(CUES[slot])
		for mine_b in laid.duplicate():
			_blast(mine_b.node.global_position, mine_b)
			if is_instance_valid(mine_b.node):
				mine_b.node.queue_free()
			bolts.erase(mine_b)
		return
	if slot == 7:
		if not bolts.any(func(b): return b.kind == "glaive" and int(b.get("owner", -1)) == me and not b.back):
			return
		waits[slot] = ALT_WAIT[slot] * game._fire_rate()
		Kit.cycle(models[slot], true)
		game._share_shot(ALT_REMOTE + kind)
		game._play_cue(CUES[slot])
		recall(me)
		return
	waits[slot] = ALT_WAIT[slot] * game._fire_rate()
	game._share_shot(ALT_REMOTE + kind)
	game._play_cue(CUES[slot])
	_recoil(slot, true)
	game._spend(kind, ALT_COST[slot])
	var camera: Camera3D = game.camera
	var basis := camera.global_transform.basis
	var from := camera.global_position
	var forward := -basis.z
	var muzzle: Vector3 = models[slot].to_global(Kit.MUZZLES[kind])
	match slot:
		1:
			var spread := 0.006
			forward = (forward + basis.x * randf_range(-spread, spread) + basis.y * randf_range(-spread, spread)).normalized()
			_hitscan(from, forward, muzzle, 9, 1, COLOURS[1], 0.012, 0.09)
		2:
			var struck := _hitscan(from, forward, muzzle, 52, 1, COLOURS[2], 0.03, 0.12)
			_arc_on(struck, from, 2, 12.0, 30)
		8:
			_thump_radial(from, true)
		_:
			_throw(slot, from, forward, true, true, me)
	game._update_hud()

# Send every outbound blade of one fighter home now. Returning blades deal damage on
# the way back and free their slot the moment they turn.
func recall(owner: int) -> void:
	for b in bolts:
		if b.kind == "glaive" and int(b.get("owner", -1)) == owner and not b.back:
			b.back = true
			b.hits = {}

# Three HUD slots for the local glaive: outbound, returning, free.
func glaive_slots() -> Array:
	var states: Array = []
	var out_n := 0
	var back_n := 0
	var me: int = game.mp.me() if is_instance_valid(game) and game.mp else -1
	for b in bolts:
		if b.kind == "glaive" and int(b.get("owner", -1)) == me:
			if b.back:
				back_n += 1
			else:
				out_n += 1
	for i in out_n:
		states.append("out")
	for i in back_n:
		states.append("back")
	while states.size() < GLAIVE_MAX:
		states.append("free")
	return states.slice(0, GLAIVE_MAX)

# Drop one fighter's glaives outright (death / disconnect cleanup).
func clear_owner(owner: int) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		if b.kind == "glaive" and int(b.get("owner", -1)) == owner:
			if is_instance_valid(b.node):
				b.node.queue_free()
			bolts.remove_at(i)

# Thumper alt: a radial pulse. Hurts all round you and shoves you upward.
func _thump_radial(from: Vector3, mine: bool) -> void:
	var colour: Color = COLOURS[8]
	for i in 10:
		var a := i * TAU / 10.0
		var ray := (Vector3(cos(a), 0.25, sin(a))).normalized()
		_beam(from + ray * 0.8, from + ray * 6.0, colour, 0.05, 0.18)
	game._impact_effect(from + Vector3.UP * 0.8, true, Vector3.UP, mine)
	if not mine:
		return
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var bodies: Array = game.mp.bodies().map(func(body): return body.get_rid())
	for enemy in game._foes():
		if not is_instance_valid(enemy):
			continue
		var chest: Vector3 = enemy.global_position + Vector3.UP * 0.8
		var d: float = from.distance_to(chest)
		if d > 7.0 or d < 0.01:
			continue
		var query := PhysicsRayQueryParameters3D.create(from, chest)
		query.exclude = bodies + [enemy.get_rid()]
		if game.zombie.active or game.invasion.active: query.collision_mask = 1    # one of a horde is no cover for the next
		if not space.intersect_ray(query).is_empty():
			continue
		game._damage_enemy(enemy, int(45.0 * (1.0 - 0.55 * d / 7.0)), from, true)
		game._trigger_hitmarker()
	game.player.velocity += Vector3.UP * 11.0

# Sawblade alt: a disc that lodges spinning where it lands and cuts whoever comes
# near it, once each, until it runs down. The owner is not safe either.
func _step_saw_denial(b: Dictionary, node: Node3D, delta: float) -> bool:
	game.shot_art.aim_disc(node, b.v)
	var at := node.global_position
	if not b.stuck:
		var hit := _ray(at, at + b.v * delta)
		if hit.is_empty():
			node.global_position = at + b.v * delta
		else:
			if game._is_enemy(hit.collider):
				if b.mine:
					game._damage_enemy(hit.collider, SAW_DAMAGE, hit.position, true)
					game._trigger_hitmarker()
				game._impact_effect(hit.position, false, hit.get("normal", Vector3.UP), b.mine)
				return false
			node.global_position = hit.position + hit.normal * 0.3
			b.stuck = true
			b.v = Vector3.ZERO
			b.hits = {}
			game._impact_effect(hit.position, false, hit.normal, b.mine)
			game._play_cue_3d("impact", hit.position)
		return true
	var pulse: float = 1.0 + 0.12 * sin(b.life * 18.0)
	node.scale = Vector3.ONE * pulse
	if b.mine:
		for enemy in _cuttable():
			if not is_instance_valid(enemy) or enemy.get("alive") == false or b.hits.has(enemy.get_instance_id()):
				continue
			var chest: Vector3 = enemy.global_position + Vector3.UP * 0.8
			if _blade_near(node.global_position, enemy, 1.7):
				b.hits[enemy.get_instance_id()] = true
				game._damage_enemy(enemy, SAW_DAMAGE, chest, true)
				game._trigger_hitmarker()
		if not b.hits.has("self") and at.distance_to(game.player.global_position + Vector3.UP * 0.8) < 1.3:
			b.hits["self"] = true
			game._player_damage(SAW_SELF, at, true, game.mp.me())
	return true

# Someone else's alternate fire: the same pictures, never their damage.
func remote_alt(kind: int, from: Vector3, forward: Vector3, owner: int = -1) -> void:
	var slot := kind - FIRST
	if slot < 0 or slot >= 11:
		return   # the five new guns have no alternate fire to show
	game._play_cue_3d(CUES[slot], from)
	if slot == 6:
		for i in range(bolts.size() - 1, -1, -1):
			var b: Dictionary = bolts[i]
			if b.kind == "sticky" and int(b.get("owner", -1)) == owner:
				_blast(b.node.global_position, b)
				if is_instance_valid(b.node):
					b.node.queue_free()
				bolts.remove_at(i)
		return
	if slot == 7:
		recall(owner)
		return
	if slot == 8:
		_thump_radial(from, false)
		return
	if slot == 10:
		_super_visual(from, forward)
		return
	if slot >= 3:
		_throw(slot, from, forward, false, true, owner)
		return
	var query := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + forward * 400.0)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = from + forward * 400.0 if hit.is_empty() else hit.position
	_beam(from + forward * 0.8, end, COLOURS[slot], [0.05, 0.012, 0.03][slot], [0.5, 0.09, 0.12][slot])

# ---------------------------------------------------------------- what other players see

func remote(id: int, from: Vector3, forward: Vector3, owner: int = -1) -> void:
	var slot := id - REMOTE
	if slot < 0 or slot >= COUNT:
		return
	if slot != 12 or flame_hiss <= 0.0:
		game._play_cue_3d(CUES[slot], from)
		if slot == 12:
			flame_hiss = FLAME_HISS
	if slot == 8:
		_thump(from, forward, false)
		return
	if slot == 10:
		_super_visual(from, forward)
		return
	if slot >= 11:
		_new_visual(slot, from, forward)
		return
	if slot >= 3:
		_throw(slot, from, forward, false, false, owner)
		return
	var query := PhysicsRayQueryParameters3D.create(from + forward * 0.8, from + forward * 400.0)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = from + forward * 400.0 if hit.is_empty() else hit.position
	_beam(from + forward * 0.8, end, COLOURS[slot], [0.035, 0.012, 0.03][slot], [0.5, 0.09, 0.12][slot])

# A glowing line that thins away.
func _beam(a: Vector3, b: Vector3, colour: Color, width: float, life: float) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	if not beams.has(colour):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color = colour
		beams[colour] = material
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = width
	mesh.bottom_radius = width
	mesh.height = length
	mesh.radial_segments = 6
	mesh.rings = 1
	node.mesh = mesh
	node.material_override = beams[colour]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(node)
	var direction := (b - a) / length
	var axis := Vector3.UP.cross(direction)
	node.global_position = (a + b) * 0.5
	if axis.length_squared() > 0.0001:
		node.global_basis = Basis(axis.normalized(), Vector3.UP.angle_to(direction))
	elif direction.y < 0.0:
		node.global_basis = Basis(Vector3.RIGHT, PI)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector3(0.05, 1.0, 0.05), life)
	tween.tween_callback(node.queue_free)
