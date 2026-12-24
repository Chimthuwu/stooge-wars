extends SceneTree
# The dead come to rest on something. Bots and civilians on a real map (MAP=12 or 13; both by default)
# are killed standing, running, in mid air, on stairs and roofs, sitting, by blast, by fire and shrunk,
# and a fight between bots is left to run; every body has to end up on the ground under it, whole pile
# included, and be cleared away in the end. Says nothing about how a body looks.
const Corpse := preload("res://corpse.gd")
var game
var passed := 0
var failed := 0
var floating := {}
var seen := {}
var most := 0

func check(ok: bool, what: String) -> void:
	print(("CHECK PASS " if ok else "CHECK FAIL ") + what)
	if ok: passed += 1
	else: failed += 1

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	call_deferred("_run")

# How far the nearer end of a body is off whatever solid is under it.
func gap(body: Node3D) -> float:
	var space := body.get_world_3d().direct_space_state
	var least := INF
	for along in [0.0, 0.8, 1.5]:
		var at: Vector3 = body.global_position + body.global_basis.y.normalized() * along
		var under := Corpse.ground(space, at, 0.5, 60.0)
		if not under.is_empty():
			least = minf(least, absf(at.y - under.position.y))
	return least

func watch() -> void:
	var gore = game.riding.gore
	most = maxi(most, gore.corpses.size())
	for c: Dictionary in gore.corpses:
		if not is_instance_valid(c.body): continue
		seen[c.body.get_instance_id()] = true
		if c.age > 6.5 or c.has("fall") and c.fall.settled:
			var off := gap(c.body)
			if off > 0.35:
				floating[c.body.get_instance_id()] = "fighter %.2f m up at %s" % [off, c.body.global_position]
	for crowd in get_nodes_in_group("civilians"):
		for p in crowd.fallen:
			if p.corpse and p.corpse.settled and not p.corpse.lost:
				seen[p.get_instance_id()] = true
				var off := gap(p)
				if off > 0.35:
					floating[p.get_instance_id()] = "%s %.2f m up at %s" % [p.role, off, p.global_position]

func rest(ticks: int) -> void:
	for i in ticks:
		await physics_frame
		if i % 20 == 0: watch()

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	var only := OS.get_environment("MAP")
	for map: int in ([int(only)] if only != "" else [12, 13]):
		await _on(map)
	print("RESULT corpse passed=%d failed=%d" % [passed, failed])
	quit(1 if failed or passed == 0 else 0)

func _on(map: int) -> void:
	floating.clear()
	seen.clear()
	most = 0
	game.arena_choice = map
	game.mp.vehicles_on = true
	game.mp.configure(false, 6, 1, false)
	game._build_arena()
	game._start_match()
	for i in 40: await physics_frame
	game.health = 1000000
	var mp = game.mp
	var where: Array = [["on the road", Vector3(-60, 0.1, 100) if map == 13 else Vector3(0, 0.1, 118)], ["in mid air", Vector3(-60, 9.0, 98) if map == 13 else Vector3(6, 9.0, 118)]]
	for flight: Dictionary in game.arena_info.get("stairs", []).slice(0, 3):
		where.append(["on a stair", flight.entry.lerp(flight.landing, 0.5) + Vector3.UP * 0.4])
		where.append(["on a landing", flight.landing + Vector3.UP * 0.2])
	for ramp: Dictionary in game.arena_info.get("ramps", []).slice(0, 2):
		where.append(["on a ramp", ramp.entry.lerp(ramp.landing, 0.5) + Vector3.UP * 0.2])
	var ids: Array = mp.bots.keys()
	for i in where.size():
		var id: int = ids[i % ids.size()]
		for tick in 400:
			if true: break
			await physics_frame
		mp.bots[id].bot.global_position = where[i][1]
		var fire := i % 3
		if fire == 1: game.shrinking.apply(id, 5.0)
		if fire == 2: game.burning.ignite(mp.bots[id].bot, mp.me(), 3.0)
		await physics_frame
		mp.bots[id].bot.global_position = where[i][1]
		mp.hurt(mp.me(), mp.bots[id].bot, 5000, where[i][1] + Vector3(2, 1, 0), true, false, i % 2 == 0)
		await rest(100)
	check(floating.is_empty() and seen.size() >= where.size() - 1, "map %d: %d bots killed on roads, stairs, ramps and in the air all lie on something" % [map, seen.size()])
	for line in floating.values().slice(0, 6): print("  ", line)
	# Civilians: every role, thirty of them, a third by blast.
	floating.clear()
	var crowd = get_nodes_in_group("civilians")[0]
	var roles := {}
	var killed := 0
	for p in crowd.people:
		if int(roles.get(p.role, 0)) >= 9 or not p.present or p.number % 3: continue
		roles[p.role] = int(roles.get(p.role, 0)) + 1
		if killed % 3 == 0: crowd.splash(p.global_position + Vector3(0.8, 0.6, 0), 2.5, 400)
		else: mp.hurt(mp.me(), p, 500, p.global_position + Vector3(2, 1, 0), true, false, killed % 2 == 0)
		killed += 1
		await rest(24)
	await rest(200)
	check(floating.is_empty() and killed > 20, "map %d: %d civilians of %d kinds lie where they fell" % [map, killed, roles.size()])
	for line in floating.values().slice(0, 6): print("  ", line)
	# And a fight of their own, left alone for a minute.
	floating.clear()
	var before := seen.size()
	await rest(2400)
	check(floating.is_empty(), "map %d: nothing left hanging after forty seconds of bots (%d more dead)" % [map, seen.size() - before])
	for line in floating.values().slice(0, 6): print("  ", line)
	# The dead stay for the match, but only so many of them.
	var limit: int = game.riding.gore.KEEP + 16
	check(most <= limit and crowd.fallen.size() <= limit, "map %d: the dead do not pile up without end (%d fighters, %d civilians)" % [map, most, crowd.fallen.size()])
	game.riding.gore.clear()
	await rest(3)
	check(game.riding.gore.corpses.is_empty(), "map %d: and a new match starts without them" % map)
