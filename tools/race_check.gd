extends SceneTree
# RACING: the rules on their own (no skipped checkpoints, laps, places, recovery), then a real
# combat race on the island with computer drivers: the grid, the countdown, flight switched off,
# weapons and wrecks, laps run to the finish, the results, a restart, and everything put back.

var game: Node
var passes := 0
var fails := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("CHECK PASS ", what)
	else:
		fails += 1
		print("CHECK FAIL ", what)

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
	print("RESULT race_check passed=%d failed=%d" % [passes, fails])
	quit(1 if fails > 0 or passes == 0 else 0)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

# Game seconds, not wall seconds: waits for `done` and says whether it happened.
func _until(done: Callable, seconds: float) -> bool:
	var left := int(seconds * 60.0)
	while left > 0:
		if done.call():
			return true
		await physics_frame
		left -= 1
	return done.call()

func _fast(times: int) -> void:
	Engine.time_scale = times
	Engine.physics_ticks_per_second = 60 * times
	Engine.max_physics_steps_per_frame = 64

func _rules() -> void:
	var State = load("res://racing/state.gd")
	var track = game.race.track
	var state = State.new()
	state.setup(track, 2)
	_check(track.length > 2500.0 and state.gates.size() >= 15, "the lap is long (%.0f m) with %d checkpoints" % [track.length, state.gates.size()])
	state.add(1, track.at(track.length - 20.0))
	state.add(2, track.at(track.length - 30.0))
	var clock := [0.0]
	var seen: Array = []
	var at := func(s: float, id: int) -> String:
		return state.advance(id, track.at(s), clock[0])
	# Drive from where the racer is up to `to`, the way a car gets there: a little at a time.
	var drive := func(to: float, id: int) -> void:
		var s: float = state.racers[id].s
		var left: float = fposmod(to - s, track.length)
		while left > 0.01:
			var step := minf(20.0, left)
			s = fposmod(s + step, track.length)
			left -= step
			clock[0] += 0.4
			seen.append(state.advance(id, track.at(s), clock[0]))
	at.call(2.0, 1)
	_check(state.racers[1].lap == 0, "crossing the line off the grid starts lap one")
	# A short cut: from the first checkpoint across the island to most of the way round, then on over the line.
	drive.call(state.gates[1] + 1.0, 1)
	at.call(state.gates[10], 1)
	drive.call(3.0, 1)
	_check(state.racers[1].lap == 0 and state.racers[1].next == 2, "skipping checkpoints earns no lap")
	# Go back to the gate that was missed and do it properly.
	at.call(state.gates[1] + 1.0, 1)
	seen.clear()
	drive.call(3.0, 1)
	drive.call(track.length - 1.0, 1)
	drive.call(3.0, 1)
	_check("final" in seen and "finish" in seen and state.racers[1].finish > 0.0, "two clean laps: a final lap, then the finish")
	_check(state.racers[1].best > 0.0 and state.racers[1].best <= state.racers[1].finish, "a best lap is kept")
	at.call(2.0, 2)
	drive.call(state.gates[1] + 40.0, 2)
	_check(state.place(1) == 1 and state.place(2) == 2, "places follow laps and checkpoints")
	var before: float = state.progress(2)
	var back: float = state.recover_s(2)
	state.recovered(2)
	state.advance(2, track.at(back), clock[0])
	_check(state.progress(2) <= before + 0.5, "being put back never gains ground (%.0f then %.0f m)" % [before, state.progress(2)])

func _run() -> void:
	await _until(func(): return not game.warming and game.game_state == "title", 600.0)
	var race = game.race
	var ai_bots: int = game.mp.bot_count
	var teams: bool = game.mp.teams_mode
	race.config = {"laps": 2, "bots": 5, "skill": 2, "combat": true, "track": 3}
	race.kind = "car"
	race.armed = true
	game._start_match()
	_check(await _until(func(): return race.active and race.phase == "countdown", 60.0), "a race starts on the island")
	if not race.active:
		_finish()
		return
	_rules()
	var vehicles = game.riding.manager
	var me: int = game.mp.me()
	_check(race.field.size() == 6 and vehicles.vehicles.size() == 6, "six cars for six racers")
	_check(game.riding.riding() and game.riding.ride == race.my_car(), "you are in your car")
	# Paint: cosmetic only. Computer racers are all different, each car wears its field entry's look, and a
	# machine that only hears the people's choices works out the same field (also through JSON, as it travels).
	var worn := {}
	for e in race.field:
		worn[str(e[2][0])] = true
	_check(worn.size() >= 5 and race.field.all(func(e): return e.size() > 2), "the grid is painted: %d liveries on six cars" % worn.size())
	var all_wear := true
	for slot in race.field.size():
		all_wear = all_wear and vehicles.by_id(slot).look == race.field[slot][2]
	_check(all_wear, "every car wears the look its grid slot was given")
	var human := {}
	for pair in JSON.parse_string(JSON.stringify(race._looks_list())):
		human[int(pair[0])] = pair[1]
	var rebuilt: Array = race.field.map(func(e): return [e[0], e[1]])
	race._give_looks(rebuilt, human)
	var same_paint := true
	for i in rebuilt.size():
		same_paint = same_paint and rebuilt[i][2] == race.field[i][2]
	_check(same_paint, "a client rebuilds the same paint from the people's choices alone")
	var apart := true
	for a in race.field.size():
		for b in range(a + 1, race.field.size()):
			apart = apart and vehicles.by_id(a).global_position.distance_to(vehicles.by_id(b).global_position) > 4.0
	_check(apart, "the grid slots are apart")
	await _ticks(90)
	_check(not game.pickup_nodes.any(func(n): return n.visible), "the island's guns are off the road")
	var grid: Vector3 = race.my_car().global_position
	Input.action_press("move_forward")
	await _ticks(60)
	_check(Vector2(race.my_car().global_position.x - grid.x, race.my_car().global_position.z - grid.z).length() < 0.6, "nobody moves before the lights")
	_check(await _until(func(): return race.phase == "racing", 8.0), "the countdown ends in a start")

	# Flight: hold the flight button and it stays on the road.
	var car = race.my_car()
	Input.action_press("alt_fire")
	var highest := 0.0
	for i in 120:
		await physics_frame
		highest = maxf(highest, car.global_position.y - race.track.at(race.track.project(car.global_position).s).y)
	Input.action_release("alt_fire")
	Input.action_release("move_forward")
	_check(highest < 2.5 and vehicles.no_flight, "flight is off in a race (never more than %.1f m up)" % highest)
	_check(car.velocity.length() > 8.0, "the car drives")
	var guest = race.drivers.values()[0]
	_check(guest != null, "computer racers have drivers")

	# Weapons and wrecks. The computer racers are held clear of this by distance, not by trust.
	var victim_id: int = race.field[0][0]
	var victim = race.car(victim_id)
	var health: float = victim.health
	game.riding.hit(victim, 40, me, victim.global_position)
	_check(victim.health < health, "cars take damage")
	race.cars[victim_id].shield = 5.0
	health = victim.health
	game.riding.hit(victim, 40, me, victim.global_position)
	_check(is_equal_approx(victim.health, health), "a shield stops it")
	race.cars[victim_id].shield = 0.0
	race.cars[me].rockets = 2
	race._fire_rocket(me)
	_check(race.rockets.size() == 1 and race.cars[me].rockets == 1, "a rocket is fired and spent")
	var progress: float = race.state.progress(victim_id)
	var kills: int = game.mp.scores.get(me, 0)
	game.riding.hit(victim, 5000, me, victim.global_position)
	_check(not victim.alive and race.cars[victim_id].pending > 0.0, "a wrecked car waits to be recovered")
	_check(game.mp.scores.get(me, 0) == kills and not race.state.racers[victim_id].out, "nobody dies or is put out of the race")
	_check(await _until(func(): return victim.alive, 8.0), "the car comes back")
	_check(race.state.progress(victim_id) <= progress + 1.0 and int(victim.seats[0].occupant) == victim_id, "no further on than it was, driver aboard")

	var me_before: float = race.state.progress(me)
	game.riding.use()
	_check(race.cars[me].pending > 0.0 and game.riding.riding(), "the use key asks to be put back, it does not get out")
	await _ticks(180)
	_check(race.cars[me].pending == 0.0 and race.state.progress(me) <= me_before + 1.0, "put back on the road")

	# Run it to the end with a driver in your seat too.
	var Driver = load("res://racing/driver.gd")
	var mine = Driver.new()
	mine.setup(race.track, 2, 4, 44.0)
	race.drivers[me] = mine
	var items: int = race.items.size()
	var taken := [false]
	_fast(5)
	var done: bool = await _until(func():
		taken[0] = taken[0] or race.items.any(func(i): return i.off > 0.0)
		if mine.stranded > 3.5:
			mine.stranded = 0.0
			race.request_recover(me)
		return race.phase == "over", 520.0)
	_fast(1)
	_check(items > 10 and taken[0], "pickups on the road are there to be taken (%d)" % items)
	var finished := 0
	var two_laps := 0
	var recoveries := 0
	for entry in race.field:
		var r: Dictionary = race.state.racers[entry[0]]
		finished += int(r.finish >= 0.0)
		two_laps += int(r.lap >= 2)
		recoveries += int(race.cars[entry[0]].rec_n)
	_check(done and finished >= 5 and two_laps == finished, "%d of 6 finish two laps (%d recoveries)" % [finished, recoveries])
	_check(game.game_state == "finished" and game.screen.page == "race_results", "the results are shown")
	var rows: Array = race.results()
	_check(rows.size() == 6 and rows[0][0] == "1ST" and rows[0][3] != "--:--.--", "results have places, times and best laps")

	game._play_again()
	_check(await _until(func(): return race.phase == "countdown" and game.game_state == "playing", 60.0), "race again starts a fresh grid")
	_check(race.state.racers[me].lap == -1 and game.riding.manager.vehicles.size() == 6, "with fresh laps and the same field")

	game._go_to_menu()
	await _ticks(30)
	_check(not race.active and game.arena_root.get_node_or_null("RaceDressing") == null, "leaving takes the circuit down")
	_check(game.mp.bot_count == ai_bots and game.mp.teams_mode == teams, "bot and team settings are put back")

	# The same island as an ordinary arena: cars fly again.
	game.arena_choice = load("res://map_catalog.gd").JURASSIC
	game._set_arena(game.arena_choice)
	game.mp.vehicles_on = true
	game.mp.bot_count = 0
	game._start_match()
	await _until(func(): return game.game_state == "playing", 90.0)
	var manager = game.riding.manager
	_check(manager != null and not manager.no_flight and not manager.hold and manager.auto_respawn != false, "an arena match on the island has flight and respawns as before")
	if manager != null and not manager.vehicles.is_empty():
		var free = manager.vehicles[0]
		manager.occupy(free.vid, 0, me)
		game.riding._occupancy_changed()
		await _ticks(10)
		var ground: float = free.global_position.y
		Input.action_press("alt_fire")
		Input.action_press("move_forward")
		await _ticks(150)
		Input.action_release("alt_fire")
		Input.action_release("move_forward")
		_check(free.global_position.y - ground > 3.0, "and the flight button lifts off (%.1f m)" % (free.global_position.y - ground))
	else:
		_check(false, "no vehicle on the island to try flight with")
	_finish()
