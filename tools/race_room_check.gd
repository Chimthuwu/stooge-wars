extends SceneTree
# One side of tools/race_room_check.py: two of these join a room on a local relay and race.
# The first to join hosts. Each checks what it can see and prints the facts the other must match.

var g: Node
var passes := 0
var fails := 0

func _initialize():
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
		print("CHECK PASS ", what)
	else:
		fails += 1
		print("CHECK FAIL ", what)

func _until(done: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await physics_frame
	return true

func _wait(seconds: float) -> void:
	await _until(func(): return false, seconds)

func _end() -> void:
	print("RESULT race_room_check passed=%d failed=%d" % [passes, fails])
	quit(1 if fails > 0 or passes == 0 else 0)

func run():
	await process_frame
	await process_frame
	if not OS.get_environment("STOOGE_SERVER").begins_with("ws://127.0.0.1:"):
		quit(2)
		return
	var mp = g.mp
	var race = g.race
	var chosen := int(OS.get_environment("TRACK")) if OS.has_environment("TRACK") else 3
	var room_map: int = preload("res://racing/circuits.gd").entry(chosen).map
	g._set_arena(room_map)
	mp.join("race-test", "", room_map)
	mp.racing = true
	if not await _until(func(): return mp.connected() and not mp.peers.is_empty(), 120.0):
		_check(false, "both joined")
		_end()
		return
	var host: bool = mp.authority()
	var tag := "HOST" if host else "GUEST"
	g.screen.open("play")
	if host:
		race.config = {"laps": 1, "bots": 2, "skill": 1, "combat": true, "track": chosen}
		await _wait(4.0)
		_check(race.picks.values().has("bike"), "the host hears the other player's vehicle")
		race.armed = true
		g._start_match()
	else:
		race.kind = "bike"
	if not await _until(func(): return race.active and race.phase == "countdown" and not race.field.is_empty() and not g.loading_match, 240.0):
		_check(false, "%s reaches the grid (phase %s)" % [tag, race.phase])
		_end()
		return
	_check(true, "%s is on the grid" % tag)
	var me: int = mp.me()
	var other: int = mp.peers.keys().filter(func(id): return not mp.peers[id].bot)[0]
	print("FIELD ", race.field, " LAPS ", race.state.laps)
	_check(race.field.size() == 4 and race.slot_of(me) >= 0 and race.slot_of(other) >= 0, "%s sees a field of four" % tag)
	_check(race.config.combat and race.state.laps == 1, "%s has the host's rules" % tag)
	_check(g.riding.riding() and g.riding.manager.no_flight and race.my_car() != null, "%s is in a car that cannot fly" % tag)
	var guest_id: int = other if host else me
	_check(race.car(guest_id).spec.name == "WRAITH", "%s sees the guest on the bike" % tag)
	if not await _until(func(): return race.phase == "racing", 30.0):
		_check(false, "the lights go out")
		_end()
		return
	var Driver = load("res://racing/driver.gd")
	var mine = Driver.new()
	mine.setup(race.track, 1, 3, 44.0)
	race.drivers[me] = mine
	var theirs_at: Vector3 = race.car(other).global_position
	await _wait(8.0)
	_check(race.car(other).global_position.distance_to(theirs_at) > 40.0, "%s sees the other car driving" % tag)
	_check(race.state.progress(other) > 40.0 and race.state.progress(me) > 40.0, "%s has both racers' progress" % tag)

	# The guest's car is shot, wrecked and brought back, all by the host's word.
	if host:
		var v = race.car(other)
		race.cars[other].shield = 0.0
		g.riding.hit(v, 60, me, v.global_position)
		await _wait(3.0)
		print("PROGRESS_AT_WRECK ", int(race.state.progress(other)))
		g.riding.hit(v, 5000, me, v.global_position)
		_check(not v.alive, "the host wrecks the guest's car")
		_check(await _until(func(): return v.alive, 10.0), "and it comes back")
	else:
		var v = race.my_car()
		var full: float = v.max_health
		_check(await _until(func(): return v.health < full - 30.0, 6.0), "the guest's car takes the host's damage")
		_check(await _until(func(): return not v.alive, 12.0), "the guest sees their car wrecked")
		_check(await _until(func(): return v.alive, 12.0), "and gets it back")
		_check(g.health > 0 and g.riding.riding(), "still alive and seated")
	await _wait(10.0)
	# The guest fires a rocket and asks to be put back; only the host can grant either.
	if host:
		race.cars[other].rockets = 3
		_check(await _until(func(): return race.cars[other].rockets < 3, 12.0), "the guest's rocket is fired on the host")
		var n: int = race.cars[other].rec_n
		_check(await _until(func(): return race.cars[other].rec_n > n, 20.0), "the guest's recovery is granted")
	else:
		_check(await _until(func(): return race.cars[me].rockets >= 3, 8.0), "the guest is told it has rockets")
		race._fire_wait = 0.0
		g.mp.send({"t": "ih", "race": "fire", "rid": race.rid})
		await _wait(9.0)
		var n: int = race.cars[me].rec_n
		race.request_recover(me)
		_check(await _until(func(): return race.cars[me].rec_n > n and race.cars[me].pending == 0.0, 12.0), "the guest is put back")

	if not await _until(func():
		if mine.stranded > 3.5:
			mine.stranded = 0.0
			race.request_recover(me)
		return race.phase == "over", 260.0):
		_check(false, "the race ends (phase %s)" % race.phase)
		_end()
		return
	await _wait(2.0)
	_check(g.game_state == "finished" and g.screen.page == "race_results", "%s sees the results" % tag)
	var lines: Array = []
	for id in race.state.standings():
		lines.append("%d:%.2f" % [id, race.state.racers[id].finish])
	print("STANDINGS ", ",".join(lines))
	_check(race.state.racers[me].finish > 0.0 and race.state.racers[other].finish > 0.0, "%s: both players finished" % tag)
	await _wait(3.0)
	_end()
