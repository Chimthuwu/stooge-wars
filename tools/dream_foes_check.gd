extends SceneTree
# Who is in the way and what turns (dream/foes.gd, dream/orbit.gd). PART: camps, lairs, ride, belts, or all.
#   godot --headless --fixed-fps 60 --path . --script res://tools/dream_foes_check.gd
const Weave := preload("res://dream/weave.gd")
var game
var w
var p: CharacterBody3D
var passed := 0
var failed := 0
var going := false
func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok: passed += 1
	else: failed += 1
func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
func _physics_process(_d: float) -> bool:
	if Weave.held >= 0.0: Weave.held += 1.0 / 60.0
	return false
func _process(_d: float) -> bool:
	if not going and not game.warming and game.game_state == "title":
		going = true
		_run()
	return false
func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	while game.game_state != "playing" or game.warming: await process_frame
	w = game.sky_world
	p = game.player
	Weave.held = 480.0
	var part := OS.get_environment("PART")
	if part in ["", "camps"]: await _camps()
	if part in ["", "lairs"]: await _lairs()
	if part in ["", "ride"]: await _ride()
	if part in ["", "belts"]: await _belts()
	print("RESULT dream_foes passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
func _put(at: Vector3, ticks := 1) -> void:
	w.gates.forget()
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100
	for i in ticks: await physics_frame
func _clear() -> void:
	for e in w.critters.alive.duplicate(): e.node.queue_free()
	w.critters.alive.clear()
	await physics_frame

func _camps() -> void:
	var foes = w.foes
	_check(foes.camps.size() > 60, "%d camps" % foes.camps.size())
	for kind in foes.CAST.size():
		for role in ["walk", "fly", "lead"]:
			for n in 4:
				if not w.critters.KINDS.has(foes.who(kind, [role, n])): _check(false, "nobody called " + foes.who(kind, [role, n]))
	var close: int = foes.camps.filter(func(c): return w.plan.stones.any(func(s): return s.at.distance_to(c.at) < 34.0)).size()
	_check(close == 0, "nobody waits where you wake up")
	var woke := 0
	var fell := 0
	var made := 0
	for k in range(5, foes.camps.size(), 14):
		await _clear()
		var camp: Dictionary = foes.camps[k]
		for i in 40: await _put(camp.at + Vector3(0, 20, 0))      # until the floor there is solid
		await _clear()
		foes._wake(camp)
		# Over a hole in the street: they come when it closes.
		for i in 40:
			if camp.live > 0: break
			for q in 15: await _put(camp.at + Vector3(0, 20, 0))
			if camp.live <= 0: foes._wake(camp)
		if camp.live > 0: woke += 1
		await _put(camp.at + Vector3(0, 25, 0))
		for i in 70:
			await _put(camp.at + Vector3(0, 20, 0))
		for e in w.critters.alive:
			if not e.has("camp") or not is_same(e.camp, camp): continue      # the next one along may be up too
			made += 1
			if e.node.position.y < camp.at.y - 6.0:
				fell += 1
				print("INFO fell: ", e.name, " camp ", k, " ", camp.at.round(), " half ", camp.half, " of ", camp.slots.size(), " by ", (e.node.position - camp.at).round())
	var all := range(5, foes.camps.size(), 14).size()
	_check(woke == all, "%d of %d camps wake" % [woke, all])
	_check(fell <= 1, "%d of %d creatures fell off where they stand" % [fell, made])
	# The world changes and so do they.
	await _clear()
	var camp: Dictionary = foes.camps.filter(func(c): return c.slots.size() >= 3)[0]
	foes.biome = w.biome
	foes._wake(camp)
	var before: Array = w.critters.alive.filter(func(e): return e.has("camp")).map(func(e): return e.name)
	for e in w.critters.alive: e.hp = e.full * 0.5
	w.enter((w.biome + 5) % 9)
	for i in 90: await _put(camp.at + Vector3(0, 16, 0))
	var after: Array = w.critters.alive.filter(func(e): return e.has("camp"))
	var names: Array = after.map(func(e): return e.name)
	_check(names != before and after.size() == before.size() and after.all(func(e): return e.hp <= e.full * 0.51), "%s become %s and stay hurt (world %d)" % [before, names, w.biome])

func _lairs() -> void:
	_check(w.foes.lairs.size() == 2, "both lairs found room")
	for lair in w.foes.lairs:
		await _clear()
		var seen: Array = []
		var got := false
		for i in 60 * 40:
			game.health = 100
			if i % 6 == 0: await _put(lair.at + Vector3(4.6, 1.2, 3.0))
			else: await physics_frame
			for e in w.critters.alive.duplicate():
				if e.has("lair"):
					if not e.name in seen: seen.append(e.name)
					if i % 30 == 0 and w.critters.alive.has(e): w.critters._damage(e, 9999.0)
			if lair.wave < 0 and lair.wait > 100.0:
				got = true
				break
		var last: String = lair.spec.waves[-1][0]
		_check(got and last in seen, "%s: %s, and then it is over (%s)" % [lair.spec.name, seen, got])

func _ride() -> void:
	_check(w.orbit.wheels.size() == 3, "%d great wheels" % w.orbit.wheels.size())
	for wheel in w.orbit.wheels:
		_check(wheel.next.is_finite() and wheel.nest.is_finite(), "wheel %d: the nest throws you on to %s" % [wheel.index, wheel.next.round()])
		# A car level with the landing, then all the way up.
		var best := 9.0
		var car: Node3D
		for i in 60 * 12:
			await _put(wheel.landing + Vector3(0, 1.0, 0))
			for c in wheel.cars:
				var d: Vector3 = c.global_position - wheel.landing
				if absf(d.y) < 0.25 and Vector2(d.x, d.z).length() < best:
					best = Vector2(d.x, d.z).length()
					car = c
			if car: break
		_check(car != null and best < 6.8, "wheel %d: a car comes level %.1f m from the landing's middle" % [wheel.index, best])
		if car == null: continue
		var up: bool = false
		await _put(car.global_position + Vector3(0, 0.3, 0), 3)
		var low: float = p.global_position.y
		var top: float = low
		var off := 0
		for i in 60 * 40:
			game.health = 100
			await physics_frame
			if not p.is_on_floor(): off += 1
			if p.global_position.distance_to(car.global_position) > 5.0: break
			top = maxf(top, p.global_position.y)
			if p.global_position.y > wheel.at.y + 25.0:
				up = true
				break
		_check(up, "wheel %d: it carries you up %.0f m (%d ticks in the air)" % [wheel.index, top - low, off])
		await _fly(wheel.nest + wheel.axis * 2.4, "wheel %d's nest" % wheel.index, func(): return wheel.next)

func _fly(from: Vector3, what: String, goal: Callable) -> bool:
	w.orbit.flight = {}
	w.falling_in = false
	for q in w.orbit.plates: q.wait = 0.0
	# A city is solid only once you have been near it for half a second: nobody walks there faster than that, but a test does.
	for i in 120:
		await _put(from + Vector3(0, 1.5, 0))
		if i > 5 and w.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 1, 0), from - Vector3(0, 1, 0))): break
	await _put(from + Vector3(0, 0.15, 0))
	var flown := false
	var up := false
	var high: float = -999.0
	for i in 60 * 45:
		game.health = 100
		high = maxf(high, p.global_position.y)
		await physics_frame
		if not w.orbit.flight.is_empty(): flown = true
		if flown and not w.orbit.flight.is_empty():
			for q in p.get_slide_collision_count(): print("INFO hit ", p.get_slide_collision(q).get_collider().get_path().get_concatenated_names().right(70), " at ", p.global_position.round()) if randf() < 0.1 else null
		if OS.get_environment("TRACE") != "" and i % 15 == 0 and i < 260: print("INFO t", i, " ", p.global_position.round(), " v ", p.velocity.round(), " fly ", not w.orbit.flight.is_empty(), " floor ", p.is_on_floor(), " pull ", w.pull, " grind ", w.grind, " in ", w.falling_in)
		if flown and not p.is_on_floor(): up = true
		if up and p.is_on_floor(): break
	var miss: float = p.global_position.distance_to(goal.call())
	if miss >= 6.0: print("INFO from ", from.round(), " ended ", p.global_position.round(), " goal ", goal.call().round(), " thrown ", flown, " highest ", high)
	_check(flown and miss < 6.0, "%s throws you there (%.1f m out)" % [what, miss])
	return flown and miss < 6.0

func _belts() -> void:
	for belt in w.orbit.belts:
		if OS.get_environment("CITY") != "" and not str(belt.index) in OS.get_environment("CITY"): continue
		var gate: Node3D = belt.gates[0]
		var near := func() -> Vector3:
			var best := Vector3.INF
			for isle in belt.isles:
				if isle.body.global_position.distance_to(p.global_position) < best.distance_to(p.global_position): best = isle.body.global_position
			return best
		if not await _fly(gate.position, "city %d: the gate" % belt.index, near): continue
		var from := p.global_position
		for i in 240:
			game.health = 100
			await physics_frame
		_check(p.is_on_floor() and p.global_position.distance_to(from) > 8.0, "city %d: the island takes you along (%.0f m)" % [belt.index, p.global_position.distance_to(from)])
		if p.global_position.distance_to(from) > 30.0: print("INFO from ", from, " to ", p.global_position, " flight ", w.orbit.flight, " speed ", p.velocity)
		var body: Node3D = belt.isles[3].body
		await _put(body.global_position + Vector3(0, 3, 0), 3)
		var city: Vector3 = belt.city.at
		await _fly(body.global_transform * Vector3(2.6, 0, 0), "city %d: the island" % belt.index, func():
			var flat := Vector3(p.global_position.x - city.x, 0, p.global_position.z - city.z)
			if belt.isles.any(func(q): return q.body != body and q.body.global_position.distance_to(p.global_position) < 5.5):
				print("INFO on to the next island")
				return p.global_position
			return p.global_position if absf(p.global_position.y - city.y) < 3.0 and flat.length() < 180.0 else city)
