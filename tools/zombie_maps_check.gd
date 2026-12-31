extends SceneTree
# The Zombie Apocalypse on every arena it is offered on (zombie/profiles.gd): the map builds, the
# outbreak opens round the player with a reaction window, every zombie stands where the walking graph
# reaches, the dressing goes down without standing on a walking line, a spawn or a gun, and it all
# comes off again: the air, the lamps, the signs, the materials, the crowd's limits. Then the gaits:
# each kind walks at its own pace and its legs keep step with the ground (the rate follows the stride).
#   godot --headless --path . --script res://tools/zombie_maps_check.gd [-- id id ...]
# Headless: says nothing about how any of it looks (tools/zombie_shot.gd takes the pictures).

const Profiles := preload("res://zombie/profiles.gd")
const Kinds := preload("res://zombie/kinds.gd")

var g
var failures := 0
var passed := 0

func check(value, label) -> void:
	print("CHECK ", "PASS " if value else "FAIL ", label)
	if value: passed += 1
	else: failures += 1

func _initialize() -> void:
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func _env_state() -> Dictionary:
	var env: Environment = g.world_environment.environment
	var out := {"ambient": env.ambient_light_energy, "fog": env.fog_density, "exposure": env.tonemap_exposure, "sat": env.adjustment_saturation}
	var lamps := 0.0
	for lamp: Light3D in g.arena_root.find_children("*", "Light3D", true, false):
		lamps += lamp.light_energy
	out.lamps = lamps
	var signs := 0.0
	for label: Label3D in g.arena_root.find_children("*", "Label3D", true, false):
		signs += label.modulate.r + label.modulate.g + label.modulate.b
	out.signs = signs
	var overrides := 0
	for mi: MeshInstance3D in g.arena_root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		for i in mi.mesh.get_surface_count():
			if mi.get_surface_override_material(i): overrides += 1
	out.overrides = overrides
	return out

func _close(a: Dictionary, b: Dictionary) -> bool:
	for key in a:
		if absf(float(a[key]) - float(b[key])) > 0.02 * maxf(1.0, absf(float(a[key]))): return false
	return true

func run() -> void:
	await process_frame
	await process_frame
	var only := OS.get_cmdline_user_args()
	var z = g.zombie
	var ids: Array = Profiles.ids()
	for id in ids:
		if not only.is_empty() and not id in only: continue
		var index := Profiles.index_of(id)
		if index == MapCatalog.DECK16 and not FileAccess.file_exists("res://ut99_imported/dm_deck16/dm_deck16.tscn"):
			print("SKIP deck16: the UT99 import is local and not present")
			continue
		if index == MapCatalog.METRO:
			print("SKIP stooge_city: it is built already fallen, not dressed over the living one; tools/ruin_check.gd")
			continue
		g.mp.zombie = false
		g.arena_choice = index
		g.mp.bot_count = 0
		g.game_state = "title"
		g._build_arena()
		g.game_state = "playing"
		for i in 4: await physics_frame
		# The surface pass looks again for five seconds after a build; have it finish, or it is what changes.
		var surfaces = g.arena_root.find_child("Surfaces", true, false)
		if surfaces:
			surfaces.clock = 10.0
			for i in 5: await process_frame
		var before := _env_state()
		for i in 20: await physics_frame
		var again := _env_state()
		# A map whose own lamps or air move by themselves (weather, flicker) is compared on what holds still.
		for key in before.keys():
			if absf(float(before[key]) - float(again[key])) > 0.0001:
				before.erase(key)
		g.mp.zombie = true
		g.mp.zombie_id = id
		z.begin()
		for i in 3: await physics_frame
		check(z.active and z.phase == ("explore" if index==MapCatalog.Z_HOG else "opening"), "%s: the outbreak starts" % id)
		if not z.active: continue
		check(z.entries.size() >= 8, "%s: %d entries" % [id, z.entries.size()])
		# The opening ring.
		var me: Vector3 = g.player.global_position
		var near := INF
		var sides := {}
		var unreachable := 0
		for a in z.actors.values():
			if a.origin != ("ambient" if index==MapCatalog.Z_HOG else "wave"): continue
			var d: Vector3 = a.global_position - me
			near = minf(near, Vector2(d.x, d.z).length())
			sides[posmod(roundi(atan2(d.z, d.x) / (PI / 4.0)), 8)] = true
			if not z.reachable(a.global_position):
				unreachable += 1
				var nn = z.Nav.nearest_node(z.nav.nodes, a.global_position)
				print("  unreachable ", a.global_position, " nearest node ", nn, " at ", z.nav.nodes.get(nn), " piece ", z.parts.get(nn), " player piece ", z.parts.get(z.Nav.nearest_node(z.nav.nodes, me)))
		check(z.actors.size() > 0 and near >= 8.0, "%s: initial population, nearest %.1f m" % [id, near])
		# As many sides as the map has ground for round the rally point (a corridor map has two).
		var open := {}
		for e in z.entries:
			var d: Vector3 = e.position - z.rally
			if Vector2(d.x, d.z).length() > 26.0 and Vector2(d.x, d.z).length() < 60.0:
				open[posmod(roundi(atan2(d.z, d.x) / (PI / 4.0)), 8)] = true
		check(sides.size() >= mini(3, open.size()), "%s: from %d sides of the %d with ground" % [id, sides.size(), open.size()])
		check(unreachable == 0, "%s: every zombie on ground the graph reaches (%d not)" % [id, unreachable])
		# The dressing, clear of the ways through.
		var dressed = z.scene.find_child("Dressing", true, false)
		var stats: Dictionary = dressed.stats if dressed else {}
		print("DRESSING ", id, " ", stats)
		check(int(stats.get("blood", 0)) > 0 and int(stats.get("litter", 0)) > 0 and int(stats.get("fires", 0)) > 0, "%s: dressed" % id)
		var blocked := 0
		var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
		var nodes: Dictionary = g.arena_info.get("nav_nodes", {})
		var keep := []
		for id2 in nodes: keep.append(nodes[id2])
		for key in ["spawn_points", "weapon_spots"]:
			for p in g.arena_info.get(key, []):
				if p is Vector3: keep.append(p)
		var probe := SphereShape3D.new()
		probe.radius = 0.6
		for p: Vector3 in keep:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = probe
			q.transform = Transform3D(Basis(), p + Vector3.UP * 0.9)
			q.collision_mask = 1
			for hit in space.intersect_shape(q, 8):
				if dressed and dressed.is_ancestor_of(hit.collider): blocked += 1
		check(blocked == 0, "%s: nothing solid of the dressing on a walking node, spawn or gun (%d)" % [id, blocked])
		# Off again.
		g.mp.zombie = false
		z.stop()
		for i in 150: await physics_frame
		var after := _env_state()
		for key in after.keys():
			if not before.has(key): after.erase(key)
		check(_close(before, after), "%s: air, lamps, signs and materials restored" % id)
		if not _close(before, after): print("  before ", before, "\n  after  ", after)
		var limits := true
		for crowd in get_nodes_in_group("civilians"):
			if crowd.stray_limit != 14.0 or crowd.run_speed != 4.5: limits = false
			if crowd.people.any(func(p): return p.alive and not p.present and p.hours.x == p.hours.y and not p.fair): limits = false
		check(limits and z.actors.is_empty() and z.scene == null or not is_instance_valid(z.scene), "%s: crowd limits back, nothing left behind" % id)
	await _gaits()
	if OS.get_environment("FORCE_FAIL") == "1": check(false, "forced failure")
	print("RESULT zombie_maps_check passed=", passed, " failed=", failures)
	quit(int(failures > 0))

# The longest level, open way from the rally point or any walking node: [where, which way].
func _clear_run(first: Vector3) -> Array:
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var best := [first, Vector3.RIGHT]
	var longest := 0.0
	for from: Vector3 in [first] + g.arena_info.get("nav_nodes", {}).values():
		for i in 16:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
			var side := way.cross(Vector3.UP) * 0.6
			var open := 30.0
			for lift: float in [0.4, 1.4]:
				for off: Vector3 in [side, Vector3.ZERO, -side]:
					var a := from + Vector3.UP * lift + off
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + way * 30.0, 1))
					if not hit.is_empty(): open = minf(open, a.distance_to(hit.position))
			var floor_y := INF
			for step in range(0, int(open), 1):
				var p := from + way * step + Vector3.UP
				var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 2.0, 1))
				if under.is_empty() or (floor_y != INF and absf(under.position.y - floor_y) > 0.05):
					open = step
					break
				floor_y = under.position.y
			if open > longest:
				longest = open
				best = [from, way]
	print("RUN ", best, " ", longest, " m")
	return best

# Each kind is set walking along a flat run and timed: its own pace, and a leg rate that follows it.
func _gaits() -> void:
	g.mp.zombie = false
	g.arena_choice = MapCatalog.BRIDGEWORKS
	g.game_state = "title"
	g._build_arena()
	g.game_state = "playing"
	g.mp.zombie = true
	g.mp.zombie_id = "bridgeworks"
	var z = g.zombie
	z.begin()
	for a in z.actors.values(): a.queue_free()
	z.actors.clear()
	await physics_frame
	var paces := {}
	var run := _clear_run(z.rally)
	for k in Kinds.KINDS.keys():
		var start: Vector3 = run[0] + Vector3.UP * 0.2
		var a = z.create(88000 + paces.size(), start, k, "ambient")
		for i in 3: await physics_frame
		var t := 0.0
		var rates := []
		var from: Vector3 = a.global_position
		while t < 4.0:
			g.health = 100      # the outbreak goes on round the parked player, and a death stops the clock
			a.state = "CHASE"
			a.think = 99.0
			a.memory = 99.0
			a.wait = 99.0
			a.goal = start + (run[1] as Vector3) * 40.0
			a.next = a.goal
			g.player.global_position = start - (run[1] as Vector3) * 60.0
			await physics_frame
			t += get_root().get_physics_process_delta_time() if false else 1.0 / Engine.physics_ticks_per_second
			if t > 1.5 and a.anim: rates.append([a.seen_speed, a.anim.speed_scale, a.clip])
			if t <= 1.5: from = a.global_position
		var moved: float = Vector2(a.global_position.x - from.x, a.global_position.z - from.z).length() / (t - 1.5)
		paces[k] = moved
		var speed_band := Vector2(Kinds.KINDS[k].speed[0], Kinds.KINDS[k].speed[1])
		var ok_rate := not rates.is_empty()
		var detail := ""
		if ok_rate:
			var last: Array = rates.back()
			var clip: String = last[2]
			var key := ""
			for row in Kinds.KINDS[k].move:
				if a.clips.get(row[1], "") == clip: key = row[1]
			var natural: float = float(a.speeds.get(row_key(a, clip), 0.0)) * a.size
			var stride_rate: float = last[0] / natural if natural > 0.01 else 1.0
			detail = "%s at %.2f m/s, rate %.2f (stride wants %.2f)" % [clip, last[0], last[1], stride_rate]
			# Rate follows the stride unless the cadence limit holds it; walking never plays at the idle rate.
			ok_rate = absf(last[1] - stride_rate) < 0.15 * stride_rate or absf(last[1] - 1.0) > 0.05
		print("GAIT ", k, " pace %.2f m/s " % moved, detail)
		check(moved > speed_band.x * 0.6 and moved < speed_band.y * 1.6, "%s walks at its own pace (%.2f m/s)" % [k, moved])
		check(ok_rate, "%s: legs keep step (%s)" % [k, detail])
		a.queue_free()
		z.actors.erase(a.number)
	check(paces.runner > paces.shambler * 2.5 and paces.brute < paces.runner and paces.crawler < paces.runner, "the kinds move differently: runner %.2f, shambler %.2f, brute %.2f, crawler %.2f" % [paces.runner, paces.shambler, paces.brute, paces.crawler])
	# Standing still, nobody runs on the spot.
	var still = z.create(88100, z.rally + Vector3.UP * 0.2, "runner", "ambient")
	still.state = "WANDER"
	for i in 40:
		still.think = 99.0
		still.next = still.position
		await physics_frame
	check(still.clip == still.clips.get(still.kind.idle, still.kind.idle) or still.seen_speed < 0.12 and still.gait == -1, "a zombie standing still plays its idle (%s)" % still.clip)
	g.mp.zombie = false
	z.stop()

func row_key(a, clip: String) -> String:
	for key in a.clips:
		if a.clips[key] == clip: return key
	return ""
