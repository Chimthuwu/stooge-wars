extends SceneTree
# The bodies and minds of the Zombie Apocalypse: a shot lands on the part it was aimed at, limbs come
# off and stay off, a legless zombie crawls and can be hit where it lies, armour covers what it covers,
# a client's body follows the host's mask, a zombie loses you and looks where you were, climbs what is
# in its way, reaches you in a car, and ammunition runs out.
#   godot_console --headless --fixed-fps 60 --path . --script res://tools/zombie_body_check.gd
const Anatomy := preload("res://zombie/anatomy.gd")
const Kinds := preload("res://zombie/kinds.gd")
var g
var z
var passed := 0
var failures := 0
var n := 91000

func check(ok, label: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", label)
	if ok: passed += 1
	else: failures += 1

func _initialize() -> void:
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func clear() -> void:
	for a in z.actors.values():
		a.get_parent().remove_child(a)
		a.free()
	z.actors.clear()
	g.health = 100

func put(kind: String, at: Vector3, facing := Vector3.ZERO):
	n += 1
	var a = z.create(n, at, kind, "ambient")
	if facing != Vector3.ZERO: a.rotation.y = atan2(-facing.x, -facing.z)
	return a

# Aims the player's own eye at a bone and puts a shot where it meets the hull.
func shoot(a, bone: String, amount: int) -> String:
	var at: Vector3 = a.body.at_bone(bone)
	if bone == "Head": at += (at - a.body.at_bone("Neck")).normalized() * 0.12
	var eye: Vector3 = g.camera.global_position
	g.camera.look_at(at)
	var hit: Dictionary = g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + (at - eye).normalized() * 60.0, 1 << 11))
	if hit.is_empty(): return "missed"
	var zone: String = a.body.zone_along(eye, hit.position)
	g.mp.hurt(g.mp.me(), hit.collider, amount, hit.position, true)
	return zone

func open_ground() -> Array:
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for spot in g.arena_info.spawn_points:
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP, spot + Vector3.DOWN * 4.0, 1))
		if down.is_empty(): continue
		var at: Vector3 = down.position
		for k in 16:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 16.0)
			var side := way.cross(Vector3.UP)
			var good := true
			for lane in [-2.4, -1.2, 0.0, 1.2, 2.4]:
				var from: Vector3 = at + side * lane
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.4, from + way * 11.0 + Vector3.UP * 0.4, 1)).is_empty() or not space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.5, from + way * 11.0 + Vector3.UP * 1.5, 1)).is_empty(): good = false
				for d in [1.0, 4.0, 7.0, 10.0]:
					var f := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + way * d + Vector3.UP, from + way * d + Vector3.DOWN, 1))
					if f.is_empty() or absf(f.position.y - at.y) > 0.1: good = false
				if not good: break
			if good: return [at + Vector3.UP * 0.05, way]
	return []

func run() -> void:
	await process_frame
	await process_frame
	z = g.zombie
	await z.start("bridgeworks")
	while g.loading_match: await process_frame
	for i in 5: await physics_frame
	check(z.active, "the outbreak runs")
	z.set_physics_process(false)
	clear()
	# A spawn with eleven metres of open, level floor in front of it, so the place never decides a result.
	var ground := open_ground()
	check(not ground.is_empty(), "there is open ground to test on")
	if ground.is_empty(): return finish()
	var here: Vector3 = ground[0]
	var front: Vector3 = ground[1]
	g.player.global_position = here
	g.player.velocity = Vector3.ZERO
	g.player.rotation = Vector3(0, atan2(-front.x, -front.z), 0)
	await physics_frame
	await physics_frame
	here = g.player.global_position
	# ---- where shots land
	var a = put("shambler", here + front * 5.0, -front)
	for i in 3: await physics_frame
	a.animate(0.1)
	var zones := {"head": "Head", "larm": "LeftForeArm", "rarm": "RightForeArm", "lleg": "LeftLeg", "rleg": "RightLeg", "torso": "Spine1"}
	for zone in zones:
		var got := shoot(a, zones[zone], 0)
		check(got == zone, "a shot at the %s lands there (%s)" % [zone, got])
	# ---- arms
	a.health = 500.0
	a.max_health = 75.0
	a.body.hp.larm = 30.0
	shoot(a, "LeftForeArm", 22)
	check(not a.body.has(Anatomy.LARM) and a.alive, "one rifle shot does not take an arm")
	shoot(a, "LeftForeArm", 22)
	var b: int = a.body.bone(Anatomy.BONES[a.body.cut_of("larm")])
	check(a.body.has(Anatomy.LARM) and a.alive, "the second does, and it lives")
	for i in 5:
		a.animate(0.2)
		await physics_frame
	check(a.body.skeleton.get_bone_pose_scale(b).x < 0.01, "and the arm stays gone while it moves")
	check(z.limbs.size() == 1, "the arm is on the floor (%d)" % z.limbs.size())
	check(a.swing().damage < Kinds.KINDS.shambler.attack.damage and a.swing().clip == "attack", "one arm swings weaker")
	a.body.sever("rarm", Vector3.UP)
	check(a.swing().clip == "headbutt", "no arms: it butts")
	for i in 90: z._tumble(1.0 / 60.0)
	check(z.limbs.all(func(l): return l.rest), "limbs come to rest")
	# ---- legs
	a.body.hp.lleg = 10.0
	shoot(a, "LeftLeg", 22)
	check(a.alive and a.kind.get("low", false) and a.hull != null and a.collision_layer == 0, "a leg gone: it is down and crawls")
	a.state = "CHASE"
	for i in 6:
		a.animate(0.2)
		await physics_frame
	check(a.clip == a.clip_of("crawl"), "in the crawl clip (%s)" % a.clip)
	var got := shoot(a, "Head", 5)
	check(got != "missed", "and can be shot where it lies (%s)" % got)
	var was: float = a._pace()
	a.body.sever("rleg", Vector3.UP)
	check(a._pace() < was, "slower with neither leg")
	# ---- the head
	var c = put("shambler", here + front * 6.0, -front)
	for i in 3: await physics_frame
	c.animate(0.1)
	shoot(c, "Head", 22)
	var after_one: bool = c.alive
	shoot(c, "Head", 22)
	check(after_one and not c.alive and c.body.has(Anatomy.HEAD), "two rifle shots to the head end it")
	var d = put("shambler", here + front * 7.0, -front)
	d.take(74.0, here, "torso")
	check(d.alive and not d.body.has(Anatomy.HEAD), "the body takes most of a magazine")
	# ---- armour
	clear()
	var cop = put("armoured", here + front * 5.0, -front)
	for i in 3: await physics_frame
	cop.animate(0.1)
	var full: float = cop.health
	shoot(cop, "Spine1", 22)
	check(full - cop.health < 5.0, "the vest takes it (%.1f)" % (full - cop.health))
	cop.health = full
	shoot(cop, "LeftLeg", 22)
	check(full - cop.health > 8.0, "the legs are bare (%.1f)" % (full - cop.health))
	cop.health = 500.0
	for i in 6: cop.take(22.0, here, "head")
	check(cop.body.has(Anatomy.HELMET) and not cop.body.gear.has("head") and cop.alive, "the helmet is shot off before the head")
	# ---- a blast, and bile
	var e = put("shambler", here + front * 6.0, -front)
	e.max_health = 75.0
	e.health = 200.0
	e.blasted(70.0, e.position + Vector3(0.3, 0.1, 0))
	check(e.alive and (e.body.legs() < 2 or e.state == "FALL"), "a blast at its feet takes a leg or its feet from under it")
	clear()
	var bloat = put("bloater", here + front * 2.5, -front)
	bloat.take(9999.0, here, "torso")
	for i in 60:
		if bloat.model != null: bloat.step(0.02)
	check(g.health < 100 and g.health > 40, "a bloater bursts on whoever is near (%d)" % g.health)
	# ---- the wire
	clear()
	var one = put("shambler", here + front * 9.0)
	one.body.sever("larm", Vector3.UP)
	one.body.sever("rleg", Vector3.UP)
	var row: Array = z.snapshot().za[0]
	var mirror = put("shambler", here + front * 10.0)
	mirror.mirror_body(int(row[9]))
	check(mirror.body.lost == one.body.lost and mirror.kind.get("low", false), "a client's zombie loses what the host's has")
	# ---- senses
	clear()
	var blind = put("shambler", here + front * 10.0, front)
	blind.state = "WANDER"
	blind._decide()
	check(blind.state != "CHASE", "it does not see behind it")
	blind.rotation.y = atan2(front.x, front.z)
	blind._decide()
	check(blind.state == "CHASE", "it sees ahead of it")
	var known: Vector3 = blind.goal
	g.player.global_position = here + Vector3(0, 200, 0)
	await physics_frame
	blind._decide()
	check(blind.goal.distance_to(known) < 1.0, "out of sight, it goes to where you were")
	g.player.global_position = here
	# ---- over a ledge, and round a wall
	clear()
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(30, 1.1, 1.2)
	block.add_child(shape)
	g.arena_root.add_child(block)
	block.global_position = here + front * 6.0 + Vector3.UP * 0.5
	block.rotation.y = atan2(front.x, front.z)
	await physics_frame
	await physics_frame
	var climber = put("shambler", here + front * 8.5, -front)
	var climbed := false
	for i in 60 * 14:
		climber.think = 9.0
		climber.state = "CHASE" if climber.state != "CLIMB" else "CLIMB"
		climber.goal = here + front
		climber.next = climber.goal
		climber.step(1.0 / 60.0)
		if climber.state == "CLIMB": climbed = true
		if climber.position.distance_to(here) < 5.0: break
		if i % 4 == 0: await physics_frame
	check(climbed and climber.position.distance_to(here) < 5.2, "it climbs what is in its way (%.1f m off, %s at %s)" % [climber.position.distance_to(here), climber.state, climber.position - here])
	block.queue_free()
	# ---- ammunition
	z.tick(0.001)
	g._reset_weapons()
	g.give_weapon(1)
	check(g.ammo[1] == g.WEAPON_AMMO[1], "a gun holds what it holds (%d)" % g.ammo[1])
	g._spend(1, 3)
	check(g.give_ammo() and g.ammo[1] > g.WEAPON_AMMO[1] - 3, "an ammunition box tops it up")
	check(z.caches.size() >= 4, "caches about the map (%d)" % z.caches.size())
	var index: int = g.pickup_nodes.find(z.caches[0])
	g._take_pickup(index)
	check(g.pickups[index].timer == INF, "a cache taken stays taken")
	z._restock()
	check(g.pickups[index].timer <= 0.0 and z.caches[0].visible, "until the wave is over")
	# ---- nothing dead is left on its feet, whatever came off it in the same burst
	clear()
	var upright := []
	var dying := []
	for kind in Kinds.KINDS:
		if Kinds.KINDS[kind].get("bursts", false): continue
		for how in 3:
			var it = put(kind, here + front * (3.0 + how * 1.6) + front.cross(Vector3.UP) * (dying.size() / 3 - 3) * 1.1)
			it.state = "CHASE"
			it.animate(0.3)
			dying.append([it, it.model, "%s %d" % [kind, how], how])
	for one_dying in dying:
		var it = one_dying[0]
		if one_dying[3] == 0: it.take(9999.0, here, "torso")
		else:
			it._wound("lleg", 999.0, Vector3.UP)
			for i in (0 if one_dying[3] == 1 else 8 if one_dying[2].begins_with("r") else 70): it.step(1.0 / 60.0)
			it.health = 1.0
			it.take(9999.0, here, "torso")
	for i in 60 * 4:
		for one_dying in dying:
			if is_instance_valid(one_dying[0]) and one_dying[0].model != null: one_dying[0].step(1.0 / 60.0)
	for one_dying in dying:
		var rig: Skeleton3D = one_dying[1].find_children("*", "Skeleton3D", true, false)[0]
		var high := -9.0
		for bone in ["Hips", "Neck"]: high = maxf(high, (rig.global_transform * rig.get_bone_global_pose(rig.find_bone("mixamorig_" + bone))).origin.y - one_dying[0].position.y)
		# Measure the giant in model space. A prone double-size torso is
		# thicker than 48 cm. Its neck must still be level with its hips.
		if one_dying[0].kind_name == "giant":
			var neck: Vector3 = one_dying[0].body.at_bone("Neck")
			var hips: Vector3 = one_dying[0].body.at_bone("Hips")
			high = maxf(high, absf(neck.y - hips.y)) / one_dying[0].size
		if one_dying[0].alive or high > 0.48: upright.append("%s %.2f" % [one_dying[2], high])
	check(upright.is_empty(), "nothing dead is left standing %s" % [upright])
	# ---- the burning dead light the living, not their own horde
	clear()
	var torch = put("burning", here + front * 5.0)
	var mate = put("shambler", here + front * 5.0 + Vector3(0.7, 0, 0))
	for i in 3: await physics_frame
	g.burning.ignite(torch, 0, 3.0)
	for i in 6: g.burning.update(0.11)
	check(g.burning.is_burning(torch) and not g.burning.is_burning(mate), "the burning dead do not light the horde round them")
	g.burning.reset()
	g.burning.ignite(torch, g.mp.me(), 3.0)
	for i in 6: g.burning.update(0.11)
	check(g.burning.is_burning(mate), "your fire does pass from one to the next")
	g.burning.reset()
	# ---- going down, the errands, the map
	clear()
	check(not z.fall() and not z.down, "alone there is nobody to wait for: no lying down")
	var dress = z.provider.dressing
	check(dress.occult.sites.size() > 0, "there are ritual circles (%d)" % dress.occult.sites.size())
	var errands := {}
	for wave in range(2, 30):
		z.task.open(wave)
		if z.task.state != 1 or errands.has(z.task.kind): continue
		var kind: String = z.task.kind
		var ok: bool = z.reachable(z.task.at)
		var lives: int = z.lives_total
		var drops: int = z.drops.size()
		g.player.global_position = z.task.at + Vector3.UP * 0.95
		await physics_frame
		g.player.velocity = Vector3.ZERO
		for i in 600:
			g.player.global_position = z.task.at + Vector3.UP * 0.95
			z.task.tick(0.05)
			if z.task.state != 1: break
		ok = ok and z.task.state == 2 and z.drops.size() > drops
		if kind == "signal": ok = ok and z.lives_total == lives + 1
		if kind == "power": ok = ok and dress.powered
		if kind == "ritual": ok = ok and not z.task.site.lit
		errands[kind] = ok
	for kind in z.task.KINDS: check(errands.get(kind, false), "the errand can be done and pays: " + kind)
	for i in 4000:
		if z.chart.ready_at: break
		z.chart.tick(0.016)
		await process_frame
	check(z.chart.ready_at, "the map is drawn")
	var key := InputEventAction.new()
	key.action = "map"
	key.pressed = true
	z.chart._press(key)
	check(z.chart.open, "and its key opens it")
	z.chart._press(key)
	var chart = z.chart
	g.player.global_position = here
	g._go_to_menu()
	await process_frame
	await process_frame
	check(not is_instance_valid(chart) and not z.down and g.notice_plate.position.y < 100.0, "nothing of the mode is left on the screen")
	g.arena_choice = MapCatalog.BRIDGEWORKS
	g._reset_weapons()
	g.give_weapon(1)
	check(g.ammo[1] == -1, "and an ordinary match keeps its unlimited guns")
	finish()

func finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1": check(false, "forced failure")
	print("RESULT zombie_body_check passed=", passed, " failed=", failures)
	quit(int(failures > 0))
