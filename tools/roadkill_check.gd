extends SceneTree
# Townspeople go under the wheels the same way in a race as in an ordinary match, and the race goes on.
#   godot --headless --path . --script res://tools/roadkill_check.gd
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
	print("RESULT roadkill_check passed=%d failed=%d" % [passes, fails])
	quit(1 if fails > 0 or passes == 0 else 0)

func _ticks(n: int) -> void:
	for i in n:
		game.health = 100000
		await physics_frame

func _until(done: Callable, seconds: float) -> bool:
	var left := int(seconds * 60.0)
	while left > 0 and not done.call():
		await physics_frame
		left -= 1
	return done.call()

func _crowd() -> Array:
	var out: Array = []
	for crowd in get_nodes_in_group("civilians"):
		for person in crowd.people:
			if person.alive and person.present:
				out.append([crowd, person])
	return out

# Stands a townsperson on the road ahead of the car and drives into them. Returns [died, car kept going].
func _drive_into(car, speed: float) -> Array:
	var people := _crowd()
	if people.is_empty():
		return [false, false]
	var person = people[0][1]
	var forward: Vector3 = -car.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var spot: Vector3 = car.global_position + forward * 9.0
	for i in 40:
		# Held there, or their own round would walk them out of the way.
		if person.alive:
			person.global_position = Vector3(spot.x, car.global_position.y - float(car.spec["half"].y), spot.z)
			person.visible = true
		car.velocity = forward * speed
		game.health = 100000
		await physics_frame
	return [not person.alive, car.velocity.length() > speed * 0.4]

func _run() -> void:
	await _until(func(): return not game.warming and game.game_state == "title", 900.0)
	# A race through Redline City.
	var race = game.race
	race.config = {"laps": 2, "bots": 1, "skill": 1, "track": 0}
	race.kind = "car"
	race.armed = true
	game._start_match()
	_check(await _until(func(): return race.active and race.phase == "racing", 120.0), "a race is under way")
	_check(not _crowd().is_empty(), "there are townspeople about during a race (%d)" % _crowd().size())
	var car = race.my_car()
	var lap_before: int = race.state.racers[game.mp.me()].lap
	var got: Array = await _drive_into(car, 24.0)
	_check(got[0], "a racing car runs a townsperson over")
	_check(got[1], "and keeps going")
	_check(race.active and race.phase == "racing" and race.state.racers[game.mp.me()].lap >= lap_before and not race.state.racers[game.mp.me()].out, "the race is untouched by it")
	_check(car.alive, "the car is not wrecked by it")
	# Someone on foot is still safe from guns in a race: only the cars take damage.
	var health_before: int = game.health
	game.mp.hurt(1, game.player, 50, car.global_position)
	_check(game.health == health_before, "no racer is hurt on foot")
	var people := _crowd()
	var target = people[1][1]
	game.mp.hurt(game.mp.me(), target, 500, car.global_position)
	_check(not target.alive, "a shot in a race hurts a townsperson too")
	await _island()
	_finish()

# The island's animals stay where they are for a race, and can be run down like anyone else.
func _island() -> void:
	var race = game.race
	game._go_to_menu()
	await _ticks(30)
	race.config = {"laps": 2, "bots": 1, "skill": 1, "track": 3}
	race.armed = true
	game._start_match()
	_check(await _until(func(): return race.active and race.phase == "racing", 180.0), "a race is under way on the island")
	var animals: Array = game.arena_info.wildlife.animals.filter(func(a): return a.alive)
	_check(not animals.is_empty() and animals.all(func(a): return a.visible and a.collision_layer != 0), "every animal is still there during the race")
	animals.sort_custom(func(a, b): return a.spec[1] * a.spec[3] < b.spec[1] * b.spec[3])
	var animal = animals[0]
	var car = race.my_car()
	var forward: Vector3 = -car.global_transform.basis.z
	forward = Vector3(forward.x, 0, forward.z).normalized()
	var spot: Vector3 = car.global_position + forward * 12.0
	var health: float = animal.health
	for i in 60:
		if animal.health >= health:
			animal.global_position = Vector3(spot.x, car.global_position.y - float(car.spec["half"].y), spot.z)
		car.velocity = forward * 26.0
		game.health = 100000
		await physics_frame
		if animal.health < health:
			break
	_check(animal.health < health, "a racing car runs an animal down (%d -> %d)" % [int(health), int(animal.health)])
	_check(race.active and race.phase == "racing" and car.alive, "and the race goes on")
