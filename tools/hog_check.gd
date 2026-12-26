extends SceneTree
# HOGPOCALYPSE NOW!'s cavalry, in the real bayou: a rider and its steed are two enemies with their own
# health, the survivor carries on, nothing is scored twice. Headless: nothing about how it looks.
var g
var passed := 0
var failed := 0

func _initialize():
	call_deferred("run")

func check(ok: bool, what: String):
	if ok: passed += 1
	else: failed += 1
	print("CHECK PASS " if ok else "CHECK FAIL ", what)

func finish():
	print("RESULT hog_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 or OS.get_environment("FORCE_FAIL") == "1" else 0)

func frames(n: int):
	for i in n:
		await physics_frame
		g.health = 100

# One rider on one steed, set down near the player.
func pair(inv, rider_kind: String) -> Array:
	var kind: Dictionary = inv.kind_of(rider_kind)
	var at: Vector3 = inv._spawn_spot(inv.kind_of(kind.rides))
	var steed = inv._add(inv.kind_of(kind.rides), at, 1.0, 1.0, 0)
	var rider = inv._add(kind, at + Vector3.UP * InvasionAlien.SADDLE, 1.0, 1.0, 0)
	rider.ride(steed)
	return [steed, rider]

func run():
	get_root().get_tree().create_timer(600.0).timeout.connect(func():
		check(false, "finished in time")
		finish())
	g = load("res://Main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await process_frame
	while g.warming: await process_frame
	g.menu_city = false
	g.screen._start_invasion(MapCatalog.BAYOU)
	while not g.invasion.active: await physics_frame
	await frames(30)
	var inv = g.invasion
	check(inv.hogs(), "the bayou runs hogs")
	inv.phase_left = 9999.0

	var first: Array = inv.roster.wave(1, 12)
	check(not first.any(func(k): return inv.kind_of(k).has("rides")), "nobody rides in the first wave")
	var fifth: Array = inv.roster.wave(5, 40)
	check(fifth.any(func(k): return inv.kind_of(k).has("rides")) and fifth.has("hog_boss_rider"), "riders, and an armoured pair, by wave five")

	# Steed shot first: the rider is thrown and fights on.
	var two := pair(inv, "hog_raider")
	var steed = two[0]
	var rider = two[1]
	await frames(30)
	check(rider.mounted and rider.global_position.distance_to(steed.global_position + Vector3.UP * InvasionAlien.SADDLE) < 0.3, "the rider stays in the saddle as the steed moves")
	var rider_health: float = rider.health
	var kills: int = inv.kills
	steed.civilian_hurt(9999.0, g.player.position)
	await frames(60)
	check(not steed.alive and rider.alive and not rider.mounted, "shooting the steed throws the rider, who lives")
	check(rider.health == rider_health, "the rider took none of the steed's damage")
	check(inv.kills == kills + 1, "one kill scored for the steed (%d)" % (inv.kills - kills))
	check((rider.hull.shape as CapsuleShape3D).height > 1.5, "on foot the whole body can be hit")
	var was: Vector3 = rider.global_position
	await frames(90)
	check(rider.global_position.distance_to(was) > 0.5 or rider.global_position.distance_to(g.player.global_position) < 3.0, "the thrown rider goes on after the player")
	rider.civilian_hurt(9999.0, g.player.position)
	check(inv.kills == kills + 2, "and scores once")
	rider.civilian_hurt(9999.0, g.player.position)
	check(inv.kills == kills + 2, "a dead one cannot be scored again")

	# Rider shot first: the steed charges on alone.
	two = pair(inv, "hog_lantern")
	steed = two[0]
	rider = two[1]
	await frames(20)
	var steed_health: float = steed.health
	rider.civilian_hurt(9999.0, g.player.position)
	await frames(20)
	check(not rider.alive and steed.alive and steed.health == steed_health, "shooting the rider leaves the steed unhurt")
	was = steed.global_position
	await frames(90)
	check(steed.global_position.distance_to(was) > 0.5 or steed.global_position.distance_to(g.player.global_position) < 3.5, "the riderless hog keeps coming")

	# A ray at saddle height hits the rider; one at belly height hits the steed.
	two = pair(inv, "hog_boss_rider")
	await frames(20)
	steed = two[0]
	rider = two[1]
	var space = g.get_world_3d().direct_space_state
	var hits := {}
	for height in [["rider", 2.15], ["steed", 0.8]]:
		var centre: Vector3 = steed.global_position + Vector3.UP * height[1]
		var side: Vector3 = steed.global_transform.basis.x
		var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(centre + side * 3.0, centre - side * 3.0, InvasionAlien.LAYER))
		hits[height[0]] = hit.get("collider")
	check(hits.rider == rider and hits.steed == steed, "each can be shot on its own")
	# The swamp is poison to people and nothing to hogs, and they wade in through it.
	for a in inv.aliens:
		if is_instance_valid(a) and a.alive:
			a.civilian_hurt(99999.0, g.player.position)
	inv.to_spawn = 0
	inv.phase = "ready"
	var info: Dictionary = g.arena_info
	var lane: Array = info.wade[3]
	check(inv.nodes.has("wade3_0"), "the swarm knows the ways through the water")
	g.player.global_position = Vector3(-90, -0.7, 26)
	g.player.velocity = Vector3.ZERO
	g.health = 100
	inv.grace = 0.0
	for i in 120:
		await physics_frame
	var lost: int = 100 - g.health
	check(g.player.global_position.y < info.toxic_y and lost >= 36 and lost <= 54, "two seconds in the water takes about half your health (%d)" % lost)
	g.player.global_position = Vector3(-70, 0.3, 40)
	g.player.velocity = Vector3.ZERO
	await frames(10)
	g.health = 100
	for i in 90:
		await physics_frame
	check(g.health == 100 and not g.invasion.down, "and it stops as soon as you are out")
	g.player.global_position = Vector3(-33, 0.2, 40)
	var wader = inv._add(inv.kind_of("hog_feral"), lane[0] + Vector3.UP * 0.1, 1.0, 1.0, 0)
	wader.cooldown = 99.0
	var health: float = wader.health
	var deepest := 0.0
	for i in 1500:
		await physics_frame
		g.health = 100
		inv.grace = 99.0
		deepest = minf(deepest, wader.global_position.y)
		if wader.global_position.distance_to(g.player.global_position) < 4.0:
			break
	check(deepest < info.toxic_y and wader.health == health, "a hog wades in unharmed")
	check(wader.global_position.distance_to(g.player.global_position) < 4.0, "and reaches you (%.1f m short, at %v)" % [wader.global_position.distance_to(g.player.global_position), wader.global_position])
	check(g.riding.manager == null, "no vehicles in the hogpocalypse")
	# Wherever the water shows, standing in it hurts: sweep the whole map for its floor.
	var dry_in_water := 0
	var shallow := Vector3.INF
	var x := -118.0
	while x <= 118.0:
		var z := -114.0
		while z <= 114.0:
			var down = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 3.0, z), Vector3(x, -3.0, z), 1))
			if down and down.position.y < -0.33:
				if down.position.y >= info.toxic_y:
					dry_in_water += 1
				if down.position.y > -0.4 and shallow == Vector3.INF:
					shallow = down.position
			z += 4.0
		x += 4.0
	check(dry_in_water == 0 and shallow != Vector3.INF, "no stretch of visible water is safe (%d spots)" % dry_in_water)
	wader.civilian_hurt(99999.0, g.player.position)
	g.player.global_position = shallow + Vector3.UP * 0.05
	g.player.velocity = Vector3.ZERO
	g.health = 100
	inv.grace = 0.0
	for i in 60:
		await physics_frame
	check(g.health < 100, "the ankle-deep edge hurts too (%d at %v)" % [g.health, g.player.global_position])
	g.health = 100
	# Weapons that look for bodies, rather than tracing a ray, find the swarm too.
	wader.civilian_hurt(99999.0, g.player.position)
	g.player.global_position = Vector3(-70, 0.3, 40)
	g.player.velocity = Vector3.ZERO
	await frames(60)
	var ahead: Vector3 = -g.camera.global_transform.basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var spot: Vector3 = g.player.global_position + ahead * 8.0
	spot.y = g.player.global_position.y
	for kind_name: String in ["hog_feral", "hog_tusker"]:
		var target = inv._add(inv.kind_of(kind_name), spot, 1.0, 1.0, 0)
		target.cooldown = 99.0
		var before: float = target.health
		g.owned[12] = true
		g.extras.waits[7] = 0.0
		g.extras.fire(12)
		for i in 90:
			await physics_frame
			g.health = 100
			inv.grace = 99.0
			if target.alive and i < 40:
				target.global_position = spot
		check(target.health < before, "the glaive cuts a %s (%d -> %d)" % [kind_name, int(before), int(target.health)])
		target.civilian_hurt(99999.0, g.player.position)
	var blown = inv._add(inv.kind_of("hog_tusker"), spot, 1.0, 1.0, 0)
	var whole: float = blown.health
	g.extras._blast(spot + Vector3.UP, {"kind": "grenade", "mine": true})
	check(blown.health < whole, "a grenade's blast reaches a hog (%d -> %d)" % [int(whole), int(blown.health)])
	for kind_name: String in ["hog_feral", "hog_walker"]:
		var gore = g.riding.gore
		var hit = inv._add(inv.kind_of(kind_name), spot, 1.0, 1.0, 0)
		var stains: int = gore.stain_count
		hit.civilian_hurt(20.0, spot + Vector3.UP)
		await physics_frame
		var coated: bool = hit.model.find_children("*", "MeshInstance3D", true, false).any(func(m): return m.material_overlay != null)
		check(gore.stain_count > stains and coated, "a shot %s bleeds on the ground and on itself" % kind_name)
		stains = gore.stain_count
		hit.civilian_hurt(99999.0, spot)
		await physics_frame
		check(gore.stain_count >= stains + 8, "a killed %s leaves a pool (%d splashes)" % [kind_name, gore.stain_count - stains])
	g._go_to_menu()
	await physics_frame
	check(g._vehicles_wanted(MapCatalog.BAYOU), "the arena match on the bayou keeps its vehicles")
	finish()
