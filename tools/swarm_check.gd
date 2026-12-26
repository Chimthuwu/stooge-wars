extends SceneTree
# The swarm modes' shared rules: bigger maps and fuller rooms get more enemies, the dead sometimes
# leave something, drops go away again, and an alien wave ends in a break with supplies.
#   godot --headless --path . --script res://tools/swarm_check.gd
const Population := preload("res://swarm/population.gd")
const Loot := preload("res://swarm/loot.gd")
const Armoury := preload("res://swarm/armoury.gd")
var game: Node
var passes := 0
var fails := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	passes += int(ok)
	fails += int(not ok)
	print("CHECK PASS " if ok else "CHECK FAIL ", what)

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
	print("RESULT swarm_check passed=%d failed=%d" % [passes, fails])
	quit(1 if fails > 0 or passes == 0 else 0)

func _ticks(n: int) -> void:
	for i in n:
		game.health = 100
		await physics_frame

func _until(done: Callable, seconds: float) -> bool:
	var left := int(seconds * 60.0)
	while left > 0 and not done.call():
		game.health = 100
		await physics_frame
		left -= 1
	return done.call()

func _run() -> void:
	var bridge := MapCatalog.BRIDGEWORKS
	var vice := MapCatalog.VICE_DISTRICT
	var red := MapCatalog.REDLINE_CITY
	_check(Population.size(bridge) < 1.0 and Population.size(MapCatalog.FOGBOUND) > 1.0 and Population.size(vice) > Population.size(MapCatalog.FOGBOUND) and Population.size(red) > Population.size(vice), "bigger maps hold more (%.2f %.2f %.2f %.2f)" % [Population.size(bridge), Population.size(MapCatalog.FOGBOUND), Population.size(vice), Population.size(red)])
	_check(Population.size(red) <= Population.LARGEST and Population.size(MapCatalog.PSYCHOSIS_BASIN) >= Population.SMALLEST, "within its limits")
	var solo := Population.wave(18.0, vice, 1)
	for people in [2, 3, 4]:
		var full := Population.wave(18.0, vice, people)
		_check(absi(full - solo * people) <= people, "%d players, about %d times the wave (%d against %d)" % [people, people, full, solo])
	_check(Population.at_once(60.0, red, 6, Population.ZOMBIES_AT_ONCE) == Population.ZOMBIES_AT_ONCE, "what is up at once has a ceiling")
	_check(Population.at_once(20.0, vice, 2, 200) > Population.at_once(20.0, vice, 1, 200), "two players are pressed harder than one")

	await _until(func(): return not game.warming and game.game_state == "title", 900.0)
	game.arena_choice = MapCatalog.DUSTBOWL
	game.invasion.armed = true
	game._start_match()
	var inv = game.invasion
	_check(await _until(func(): return inv.active, 120.0), "an invasion starts on a big map")
	_check(inv.wave_size(1) > 9, "its first wave is more than a small map's (%d)" % inv.wave_size(1))

	# The stand is stocked, and a fuller room finds more of everything.
	_check(await _until(func(): return not inv.armoury.nodes.is_empty(), 20.0), "guns are laid out at the start")
	var armoury = inv.armoury
	_check(armoury.nodes.size() == Armoury.guns_for(1), "one player, %d guns within reach" % armoury.nodes.size())
	_check(armoury.nodes.all(func(node): return node.position.distance_to(inv.rally) < Armoury.FARTHEST + 1.0), "all of them round the stand")
	var alone: int = armoury.nodes.size()
	var alone_wave: int = inv.wave_size(1)
	var alone_up: int = inv.at_once(1)
	# A room of four: the host's side of it, three others in the match.
	game.mp.my_id = 3
	game.mp.host_id = 3
	for id in [4, 5, 6]:
		game.mp.peers[id] = {"playing": true, "bot": false, "down": false, "grace": 0.0}
	_check(inv._people() == 4 and inv.wave_size(1) >= alone_wave * 4 - 4 and inv.at_once(1) > alone_up * 2, "four players: waves of %d for %d, %d at once for %d" % [inv.wave_size(1), alone_wave, inv.at_once(1), alone_up])
	armoury.tick(inv.rally, ["glaive", "laser"], [])
	_check(armoury.nodes.size() == Armoury.guns_for(4) and armoury.nodes.size() > alone, "and %d guns for them" % armoury.nodes.size())
	_check(Armoury.helpings(4) > Armoury.helpings(1), "and more helpings of supplies")
	game.mp.peers.clear()
	game.mp.my_id = 0
	game.mp.host_id = 0

	# Loot: decided by the enemy's number alone, never everything, never nothing, never far away.
	var loot = inv.loot
	var same := true
	var got := 0
	var kinds := {}
	for number in 600:
		var kind: String = loot.roll(number, false, Loot.ALIEN_TABLE, 1, 1)
		same = same and kind == loot.roll(number, false, Loot.ALIEN_TABLE, 1, 1)
		if kind != "":
			got += 1
			kinds[kind] = true
	_check(same, "the same enemy leaves the same thing on every machine")
	_check(got > 20 and got < 90, "an ordinary enemy drops now and then (%d in 600)" % got)
	_check(kinds.size() >= 4, "of several kinds %s" % str(kinds.keys()))
	var tough := 0
	for number in 600:
		tough += int(loot.roll(number, true, Loot.ALIEN_TABLE, 1, 1) != "")
	_check(tough > got * 2, "a big one far more often (%d)" % tough)
	await _ticks(30)
	var here: Vector3 = game.player.global_position
	var before: int = game.pickup_nodes.size()
	for number in 400:
		loot.fell(number, here + Vector3(200, 0, 0), true, Loot.ALIEN_TABLE, 1, 1)
	_check(game.pickup_nodes.size() == before, "nothing is left out of sight")
	var put := 0
	for i in 40:
		var at := here + Vector3(cos(i) * (5.0 + i * 0.4), 0.3, sin(i) * (5.0 + i * 0.4))
		put += int(loot.put("health", at))
	_check(put > 3 and loot.lying.size() == put, "drops land on the floor (%d)" % put)
	for number in 400:
		loot.fell(number, here + Vector3(8, 0, 0), true, Loot.ALIEN_TABLE, 1, 1)
	_check(loot.lying.size() <= maxi(put, Loot.MOST), "and there are never too many of them")
	var count: int = game.pickups.size()
	var lying: int = loot.lying.size()
	for drop in loot.lying:
		drop.life = 0.0
	await _ticks(3)
	_check(loot.lying.is_empty() and game.pickups.size() == count - lying and game.pickup_nodes.size() == game.pickups.size(), "left alone, they go")

	# A wave cleared: a break, supplies, and the next wave when you say so.
	_check(await _until(func(): return inv.phase == "fight", 60.0), "the first wave comes")
	inv.to_spawn = 0
	for alien in inv.aliens:
		if is_instance_valid(alien) and alien.alive:
			alien.civilian_hurt(100000.0, alien.global_position, false)
	_check(await _until(func(): return inv.phase == "break" and inv.supplied == inv.wave, 30.0), "cleared: a break, and supplies are put down")
	_check(not inv.loot.lying.is_empty(), "something to collect (%d)" % inv.loot.lying.size())
	_check(inv.phase_left > 10.0, "with time to do it")
	var wave: int = inv.wave
	inv.hurry()
	_check(await _until(func(): return inv.wave == wave + 1, 5.0), "Enter brings the next wave")
	_finish()
