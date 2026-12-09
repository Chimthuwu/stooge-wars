extends RefCounted
# Five more guns, slots 6 to 10 (indices 5 to 9). The classic arena-shooter kit, in this game's own dress:
#   RAILGUN        a slow, hard hitscan that goes through up to three fighters
#   NAILER         a fast stream of light hits, held down
#   ARC RIFLE      a violet beam that arcs on to a second target near the first
#   GRENADIER      bouncing grenades on a fuse
#   PLASMA CANNON  one huge slow ball and a very big blast. Rare.
# game.gd calls into this through a handful of hooks; the rest lives here.

const Kit := preload("res://gun_kit.gd")

const FIRST := 5
const COUNT := 5
const NAMES := ["RAILGUN", "NAILER", "ARC RIFLE", "GRENADIER", "PLASMA CANNON"]
const KINDS := {"rail": 5, "nailer": 6, "arc": 7, "grenade": 8, "plasma": 9}
const AMMO := [6, 60, 14, 8, 3]            # what one pickup gives in the open worlds
const AMMO_MAX := [18, 180, 42, 24, 9]
const WAIT := [1.45, 0.075, 0.5, 0.75, 2.1]
const COLOURS := [Color(0.55, 0.95, 1.0), Color(1.0, 0.6, 0.15), Color(0.72, 0.35, 1.0), Color(0.45, 0.95, 0.3), Color(0.6, 1.0, 0.2)]
const REMOTE := 10   # on the wire, slot i is sent as REMOTE + i - FIRST

# What shows up as pickups: plasma is the rare one.
const POOL := ["rail", "nailer", "arc", "grenade", "rail", "nailer", "arc", "grenade", "plasma"]

var game
var models: Array = []
var waits := [0.0, 0.0, 0.0, 0.0, 0.0]
var bolts: Array = []     # grenades and plasma balls in flight
var glows: Dictionary = {}
var beams: Dictionary = {}
var ball_meshes: Dictionary = {}

# ---------------------------------------------------------------- setup and looks

func setup(owner_game) -> void:
	game = owner_game
	for i in COUNT:
		var model := Node3D.new()
		model.name = "Viewmodel" + NAMES[i].replace(" ", "")
		model.visible = false
		game.viewmodel_container.add_child(model)
		var kit := Kit.new()
		call(["_rail", "_nailer", "_arc", "_grenadier", "_plasma"][i], kit, COLOURS[i])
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

# The gun floating over its plate: a body, and what marks each one out.
func art(item: Node3D, kind: int) -> void:
	var slot := kind - FIRST
	var art_node := Node3D.new()
	item.add_child(art_node)
	var dark := ArenaBuilderRef.palette_material("carbon")
	var steel := ArenaBuilderRef.palette_material("light_steel")
	var lit := glow(kind)
	match slot:
		0:
			game._pickup_part(art_node, Vector3(0, 0.05, -0.05), Vector3(0.12, 0.12, 1.3), steel)
			for z in [-0.5, -0.3, -0.1, 0.1]:
				game._pickup_part(art_node, Vector3(0, 0.05, z), Vector3(0.24, 0.24, 0.04), lit)
			game._pickup_part(art_node, Vector3(0, -0.02, 0.5), Vector3(0.14, 0.22, 0.34), dark)
		1:
			for p in [Vector2(-0.07, 0.07), Vector2(0.07, 0.07), Vector2(-0.07, -0.07), Vector2(0.07, -0.07)]:
				game._pickup_part(art_node, Vector3(p.x, 0.05 + p.y, -0.2), Vector3(0.06, 0.06, 0.8), steel)
			game._pickup_part(art_node, Vector3(0, 0.05, 0.2), Vector3(0.24, 0.24, 0.4), dark)
			game._pickup_part(art_node, Vector3(0, 0.25, 0.15), Vector3(0.14, 0.2, 0.3), lit)
		2:
			game._pickup_part(art_node, Vector3(0, 0.05, 0.1), Vector3(0.18, 0.2, 0.5), dark)
			game._pickup_part(art_node, Vector3(0, 0.07, -0.35), Vector3(0.07, 0.07, 0.6), lit)
			for x in [-0.12, 0.12]:
				game._pickup_part(art_node, Vector3(x, 0.07, -0.5), Vector3(0.04, 0.2, 0.3), steel)
		3:
			game._pickup_part(art_node, Vector3(0, 0.05, -0.15), Vector3(0.2, 0.2, 0.7), steel)
			game._pickup_part(art_node, Vector3(0, 0.0, 0.1), Vector3(0.32, 0.32, 0.26), lit)
			game._pickup_part(art_node, Vector3(0, -0.1, 0.4), Vector3(0.14, 0.2, 0.2), dark)
		_:
			game._pickup_part(art_node, Vector3(0, 0.05, 0.0), Vector3(0.34, 0.34, 0.9), dark)
			game._pickup_part(art_node, Vector3(0, 0.05, -0.5), Vector3(0.28, 0.28, 0.2), lit)
			game._pickup_part(art_node, Vector3(0, 0.3, 0.1), Vector3(0.16, 0.14, 0.5), steel)
	game._merge_parts(art_node)
	var tag := Label3D.new()
	tag.text = NAMES[slot]
	tag.modulate = COLOURS[slot]
	tag.position = Vector3(0, 0.85, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.pixel_size = 0.006
	item.add_child(tag)

const ArenaBuilderRef := preload("res://arena_builder.gd")

# Pickup kinds: a share of the usual guns become one of these, the same one every time at a place.
func swap(kind: String, at: Vector3) -> String:
	if not kind in ["launcher", "shotgun", "sniper", "laser"]:
		return kind
	var roll := absi(hash(Vector3i(at.round()))) % 100
	if roll >= 48:
		return kind
	return POOL[posmod(roll * 7 + int(at.x + at.z), POOL.size())] if roll < 44 else "plasma" if int(at.y) % 3 == 0 else POOL[roll % 8]

# ---------------------------------------------------------------- the models

func _rail(kit, colour: Color) -> void:
	var metal := Kit.surface("metal")
	var steel := Kit.surface("steel")
	var rubber := Kit.surface("grip")
	kit.block(metal, Vector3(0, 0.0, 0.12), Vector3(0.095, 0.13, 0.36), Kit.BLUED)
	kit.block(metal, Vector3(0, 0.07, 0.0), Vector3(0.07, 0.04, 0.5), Kit.PARKER)
	for x in [-0.034, 0.034]:
		kit.rod(steel, Vector3(x, 0.02, 0.0), Vector3(x, 0.02, -0.66), 0.011, Kit.BARE, 10)
	for i in 5:
		kit.block(metal, Vector3(0, 0.02, -0.08 - i * 0.11), Vector3(0.11, 0.1, 0.022), Kit.SOOT)
		kit.lamp(Vector3(0, 0.02, -0.108 - i * 0.11), Vector3(0.05, 0.05, 0.012), colour)
	kit.grip(-0.065, 0.2, rubber, Kit.RUBBER)
	kit.block(steel, Vector3(0, 0.1, -0.2), Vector3(0.03, 0.03, 0.2), Kit.BLUED)

func _nailer(kit, colour: Color) -> void:
	var metal := Kit.surface("metal")
	var steel := Kit.surface("steel")
	var rubber := Kit.surface("grip")
	kit.block(metal, Vector3(0, 0.0, 0.15), Vector3(0.11, 0.12, 0.34), Kit.OLIVE)
	for p in [Vector2(-0.032, 0.032), Vector2(0.032, 0.032), Vector2(-0.032, -0.032), Vector2(0.032, -0.032)]:
		kit.rod(steel, Vector3(p.x, p.y, 0.0), Vector3(p.x, p.y, -0.46), 0.013, Kit.BLUED, 10)
	for z in [-0.12, -0.26, -0.4]:
		kit.block(metal, Vector3(0, 0.0, z), Vector3(0.1, 0.1, 0.022), Kit.SOOT)
	kit.block(metal, Vector3(0, 0.1, 0.12), Vector3(0.08, 0.08, 0.2), Kit.TAN)
	kit.lamp(Vector3(0, 0.145, 0.12), Vector3(0.05, 0.006, 0.14), colour)
	kit.grip(-0.06, 0.2, rubber, Kit.RUBBER)

func _arc(kit, colour: Color) -> void:
	var metal := Kit.surface("metal")
	var steel := Kit.surface("steel")
	var rubber := Kit.surface("grip")
	kit.block(metal, Vector3(0, 0.0, 0.14), Vector3(0.1, 0.12, 0.32), Kit.BLUED)
	kit.block(metal, Vector3(0, 0.02, -0.12), Vector3(0.07, 0.08, 0.22), Kit.PARKER)
	kit.lamp(Vector3(0, 0.025, -0.3), Vector3(0.035, 0.045, 0.3), colour)
	for x in [-1.0, 1.0]:
		kit.rod(steel, Vector3(x * 0.05, 0.03, -0.12), Vector3(x * 0.032, 0.03, -0.52), 0.009, Kit.BARE, 8)
		kit.rod(steel, Vector3(x * 0.032, 0.03, -0.52), Vector3(x * 0.02, 0.03, -0.58), 0.007, Kit.BARE, 8)
	for z in [-0.2, -0.32, -0.44]:
		kit.block(steel, Vector3(0, 0.03, z), Vector3(0.12, 0.012, 0.012), Kit.BARE, 0.001)
	kit.grip(-0.065, 0.2, rubber, Kit.RUBBER)
	kit.lamp(Vector3(-0.052, 0.01, 0.14), Vector3(0.002, 0.05, 0.14), colour.darkened(0.2))

func _grenadier(kit, colour: Color) -> void:
	var metal := Kit.surface("metal")
	var steel := Kit.surface("steel")
	var rubber := Kit.surface("grip")
	kit.rod(metal, Vector3(0, 0.02, 0.2), Vector3(0, 0.02, -0.46), 0.05, Kit.OLIVE, 16)
	kit.rod(steel, Vector3(0, 0.02, -0.46), Vector3(0, 0.02, -0.52), 0.058, Kit.BLUED, 16)
	# The drum.
	kit.rod(metal, Vector3(0, -0.02, 0.06), Vector3(0, -0.02, -0.08), 0.075, Kit.OXIDE, 14)
	for i in 6:
		var a := i * TAU / 6.0
		kit.lamp(Vector3(sin(a) * 0.076, -0.02 + cos(a) * 0.076, -0.01), Vector3(0.012, 0.012, 0.05), colour)
	kit.block(metal, Vector3(0, 0.09, 0.0), Vector3(0.03, 0.04, 0.4), Kit.SOOT)
	kit.grip(-0.04, 0.2, rubber, Kit.RUBBER)

func _plasma(kit, colour: Color) -> void:
	var metal := Kit.surface("metal")
	var steel := Kit.surface("steel")
	var rubber := Kit.surface("grip")
	kit.block(metal, Vector3(0, 0.0, 0.12), Vector3(0.17, 0.17, 0.42), Kit.OLIVE)
	kit.rod(metal, Vector3(0, 0.02, -0.02), Vector3(0, 0.02, -0.5), 0.07, Kit.PARKER, 16)
	for z in [-0.1, -0.2, -0.3, -0.4]:
		kit.rod(steel, Vector3(0, 0.02, z), Vector3(0, 0.02, z - 0.025), 0.09, Kit.BLUED, 16)
	kit.lamp(Vector3(0, 0.02, -0.53), Vector3(0.09, 0.09, 0.05), colour)
	kit.block(metal, Vector3(0, 0.12, 0.1), Vector3(0.1, 0.06, 0.3), Kit.TAN)
	kit.lamp(Vector3(0, 0.155, 0.1), Vector3(0.06, 0.006, 0.2), colour)
	kit.grip(-0.085, 0.22, rubber, Kit.RUBBER)

# ---------------------------------------------------------------- firing

func update(delta: float) -> void:
	for i in COUNT:
		waits[i] = maxf(0.0, waits[i] - delta)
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
	waits = [0.0, 0.0, 0.0, 0.0, 0.0]

func fire(kind: int) -> void:
	var slot := kind - FIRST
	if game.switch_state != game.SwitchState.NONE or waits[slot] > 0.0 or not (game.owned[kind] or game.warming):
		return
	waits[slot] = WAIT[slot] * game._fire_rate()
	game._share_shot(REMOTE + slot)
	game._play_cue(["sniper", "rifle", "laser", "rocket", "flak"][slot])
	_recoil(slot)
	game._spend(kind)
	var camera: Camera3D = game.camera
	var basis := camera.global_transform.basis
	var from := camera.global_position
	var forward := -basis.z
	var muzzle := from + basis * Vector3(0.2 * (1.0 - game.aim_blend), -0.18, -0.9)
	match slot:
		0:
			_hitscan(from, forward, muzzle, 110, 3, COLOURS[0], 0.035, 0.5)
		1:
			var spread := 0.025
			forward = (forward + basis.x * randf_range(-spread, spread) + basis.y * randf_range(-spread, spread)).normalized()
			_hitscan(from, forward, muzzle, 11, 1, COLOURS[1], 0.012, 0.09)
		2:
			var struck := _hitscan(from, forward, muzzle, 48, 1, COLOURS[2], 0.03, 0.12)
			_arc_on(struck, from)
		3:
			_launch(from + forward * 0.9, forward * 17.0 + Vector3.UP * 4.5, "grenade")
		_:
			_launch(from + forward * 1.1, forward * 15.0, "plasma")
	game._update_hud()

func _recoil(slot: int) -> void:
	var heavy: float = [0.22, 0.04, 0.08, 0.14, 0.24][slot]
	game.viewmodel_recoil_pos = Vector3(randf_range(-0.01, 0.01), heavy * 0.25, heavy)
	game.viewmodel_recoil_rot = heavy * 1.2
	if is_instance_valid(game.viewmodel_flash_light):
		game.viewmodel_flash_light.light_color = COLOURS[slot]
		game.viewmodel_flash_light.light_energy = 2.5 + heavy * 6.0

# A line that can go through several fighters. Returns where it ended and the last body hit.
func _hitscan(from: Vector3, forward: Vector3, muzzle: Vector3, damage: int, pierce: int, colour: Color, width: float, life: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var skip := [game.player.get_rid()]
	var end := from + forward * 400.0
	var last := {}
	var hits := 0
	var start := from
	for step in pierce + 2:
		var query := PhysicsRayQueryParameters3D.create(start, from + forward * 400.0)
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			end = from + forward * 400.0
			break
		end = hit.position
		last = hit
		if game._is_enemy(hit.collider):
			game._damage_enemy(hit.collider, damage, end, true)
			game._trigger_hitmarker()
			game._impact_effect(end, false, hit.get("normal", Vector3.UP))
			hits += 1
			if hits >= pierce:
				break
			skip.append(hit.collider.get_rid())
			start = end + forward * 0.1
			continue
		game._impact_effect(end, false, hit.get("normal", Vector3.UP))
		if game.mp.id_of(hit.collider) == 0:
			game._place_impact_mark(hit, damage > 60)
			game._play_cue_3d("impact", end)
		break
	_beam(muzzle, end, colour, width, life)
	return last

# The arc rifle's beam jumps on to the nearest other fighter within reach of where it landed.
func _arc_on(struck: Dictionary, from: Vector3) -> void:
	if struck.is_empty() or not game._is_enemy(struck.collider):
		return
	var at: Vector3 = struck.position
	var best = null
	var best_d := 9.0
	for enemy in game._enemies():
		if enemy == struck.collider or not is_instance_valid(enemy):
			continue
		var d: float = at.distance_to(enemy.global_position + Vector3.UP * 0.8)
		if d < best_d:
			best_d = d
			best = enemy
	if best:
		var to: Vector3 = best.global_position + Vector3.UP * 0.8
		game._damage_enemy(best, 26, to, true)
		_beam(at, to, COLOURS[2], 0.022, 0.14)

func _launch(at: Vector3, velocity: Vector3, kind: String) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	var plasma := kind == "plasma"
	mesh.radius = 0.55 if plasma else 0.16
	mesh.height = mesh.radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	node.mesh = mesh
	node.material_override = glow(9 if plasma else 8)
	node.position = at
	game.add_child(node)
	bolts.append({"node": node, "v": velocity, "kind": kind, "life": 4.0 if plasma else 1.7, "mine": true})

# One step of a grenade or ball. False when it is spent.
func _step(b: Dictionary, delta: float) -> bool:
	var node: Node3D = b.node
	if not is_instance_valid(node) or game.game_state != "playing":
		return false
	b.life -= delta
	var plasma: bool = b.kind == "plasma"
	if not plasma:
		b.v.y -= 18.0 * delta
	var start := node.global_position
	var finish: Vector3 = start + b.v * delta
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [game.player.get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		node.global_position = finish
	else:
		var body = hit.collider
		if plasma or game._is_enemy(body):
			_blast(hit.position + hit.normal * 0.2, b)
			return false
		# A grenade bounces and loses a little each time.
		node.global_position = hit.position + hit.normal * 0.2
		b.v = b.v.bounce(hit.normal) * 0.55
	if b.life <= 0.0:
		_blast(node.global_position, b)
		return false
	return true

func _blast(at: Vector3, b: Dictionary) -> void:
	var plasma: bool = b.kind == "plasma"
	var radius := 10.0 if plasma else 5.5
	var damage := 170.0 if plasma else 85.0
	game._impact_effect(at, true, Vector3.UP)
	game._play_cue_3d("blast", at)
	if plasma and game.sky_world and is_instance_valid(game.sky_world):
		game.sky_world.splash(at, radius)   # the open worlds' creatures feel the whole of it
	if plasma:
		game._play_cue_3d("flak", at)
		_beam(at - Vector3.UP * radius * 0.3, at + Vector3.UP * radius * 0.3, COLOURS[4], 0.5, 0.35)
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

# ---------------------------------------------------------------- what other players see

func remote(id: int, from: Vector3, forward: Vector3) -> void:
	var slot := id - REMOTE
	if slot < 0 or slot >= COUNT:
		return
	game._play_cue_3d(["sniper", "rifle", "laser", "rocket", "flak"][slot], from)
	if slot >= 3:
		var plasma := slot == 4
		_launch(from + forward * 1.0, forward * (15.0 if plasma else 17.0) + (Vector3.ZERO if plasma else Vector3.UP * 4.5), "plasma" if plasma else "grenade")
		bolts[-1].mine = false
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
