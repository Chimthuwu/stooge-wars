extends SceneTree
# Plays the open world's portals (dream/gates.gd, parts.gd, play.gd) with real key presses and real physics.
#   godot --headless --path . --script res://tools/dream_gates_check.gd
const Plan := preload("res://dream/plan.gd")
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

func _process(_d: float) -> bool:
	if not going and not game.warming and game.game_state == "title":
		going = true
		_run()
	return false

func _ticks(n: int) -> void:
	for i in n: await physics_frame

func _let_go() -> void:
	for key in ["move_forward", "move_back", "move_left", "move_right", "jump"]: Input.action_release(key)

func _put(at: Vector3, face := Vector3.ZERO) -> void:
	_let_go()
	w.gates.forget()
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100
	if face != Vector3.ZERO: p.rotation.y = atan2(-face.x, -face.z)
	await _ticks(2)

func _turn_to(at: Vector3) -> void:
	var to := at - p.global_position
	if Vector2(to.x, to.z).length() > 0.05: p.rotation.y = atan2(-to.x, -to.z)

# Until it is true, or this many ticks.
func _until(what: Callable, most: int) -> bool:
	for i in most:
		await physics_frame
		game.health = 100
		if what.call(): return true
	return false

# Runs to a place on foot, jumping when it is higher or the ground stops.
func _hop(to: Vector3, most := 150) -> bool:
	var wait := 0
	for i in most:
		_turn_to(to)
		Input.action_press("move_forward")
		var flat := Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length()
		if flat < 0.7: Input.action_release("move_forward")
		wait = maxi(0, wait - 1)
		if p.is_on_floor() and flat > 1.5 and wait == 0 and (to.y > p.global_position.y + 0.3 or i > 4):
			Input.action_press("jump")
			wait = 20
		elif not p.is_on_floor() and game.jumps_used == 1 and p.velocity.y < 0.5 and wait == 0 and (flat > 2.0 or p.global_position.y < to.y):
			Input.action_press("jump")
			wait = 20
		await physics_frame
		game.health = 100
		if wait < 17: Input.action_release("jump")
		if p.is_on_floor() and flat < 1.6 and absf(p.global_position.y - to.y) < 0.6: 
			_let_go()
			return true
	_let_go()
	return false

func _city_of(at: Vector3) -> int:
	var cities: Array = w.plan.islands.filter(func(i): return i.piece == "#lotus")
	for i in cities.size():
		if absf(at.y - cities[i].at.y - 20.0) < 45.0 and Vector2(at.x - cities[i].at.x, at.z - cities[i].at.z).length() < 176.0: return i
	return -1

func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	w = game.sky_world
	w.foes.tick = 1e9                 # nobody knocks you about while this is measured: tools/dream_foes_check.gd has them
	p = game.player
	await _ticks(20)
	await _play()
	print("RESULT dream_gates passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func _play() -> void:
	var play = w.play
	var high := -INF
	for g in w.gates.gates:
		if g.to and g.to.frame.origin.x < 2500.0 and g.to.frame.origin.y < 1450.0: high = maxf(high, g.to.frame.origin.y)
	_check(high < Plan.WALL_FROM + 60.0 and high > 0.0, "no portal under the moon lets out above the wall's foot: the highest is at %.0f" % high)
	# The loop: hands off, it throws you higher each time round.
	for which in [0, 2]:
		var l: Dictionary = play.loops[which]
		await _put(l.a.frame.origin + Vector3(0.4, 3.0, 0.3))
		var peaks: Array = []
		var top := -INF
		var before := 0
		for i in 1100:
			await physics_frame
			top = maxf(top, p.global_position.y - l.middle.y)
			if play.turns != before:
				before = play.turns
				if before > 1: peaks.append(snappedf(top, 0.1))
				top = -INF
			if p.global_position.y > l.middle.y + play.NEST + 1.0 and p.velocity.y < 6.0: break
			if p.is_on_floor() and i > 40:
				print("INFO loop %d ended on %s at %s" % [which, p.get_slide_collision(0).get_collider() if p.get_slide_collision_count() else null, l.a.frame.affine_inverse() * p.global_position])
				break
		var rising := peaks.size() >= 2
		for k in range(1, peaks.size()): rising = rising and peaks[k] > peaks[k - 1] + 2.0
		_check(rising and p.global_position.y > l.middle.y + play.NEST, "loop %d builds: %s, then over the ring" % [which, peaks])
		# At the top, lean.
		var arch: Vector3 = l.arch.frame.origin
		_turn_to(arch)
		Input.action_press("move_forward")
		var landed: bool = await _until(func(): return p.is_on_floor() or p.global_position.y < l.middle.y + play.NEST - 6.0, 200)
		_check(landed and p.global_position.y > l.middle.y + play.NEST - 1.0, "and you can land on it (%.1f)" % (p.global_position.y - l.middle.y))
		var gone: bool = await _until(func(): return _city_of(p.global_position) == which + 1 and p.global_position.distance_to(arch) > 60.0, 120)
		_let_go()
		_check(gone, "its door is one city on")
	# The endless fall in the square: in at the bottom, still falling, until you lean out of it.
	var drop: Dictionary = play.falls[1]
	await _put(drop.low.frame.origin + Vector3(0.6, 4.0, 0.2))
	var count: int = w.gates.passed
	await _ticks(300)
	_check(w.gates.passed - count >= 4 and p.velocity.y < -28.0 and Vector2(p.global_position.x - drop.low.frame.origin.x, p.global_position.z - drop.low.frame.origin.z).length() < 1.6, "you fall for ever with the furniture: %d times round, %.0f m a second" % [w.gates.passed - count, -p.velocity.y])
	Input.action_press("move_forward")
	_check(await _until(func(): return p.is_on_floor(), 240), "and lean out of it onto the paving")
	_let_go()
	# The belt: stand on it.
	var belt: Dictionary = play.belts[2]
	await _put(belt.frame * Vector3(0.0, belt.top + 0.2, -2.0))
	var things := 0
	await _ticks(5)
	for k in belt.things: if belt.things[k].visible: things += 1
	var rode: bool = await _until(func(): return _city_of(p.global_position) == 1, 420)
	_check(rode and things > 0, "a belt carries you to the city below, in company (%d things on it)" % things)
	# The one on each plaza: it lets you out in the open, and never higher.
	var let := 0
	for i in w.parts.doors.size():
		var door = w.parts.doors[i]
		var n: Vector3 = door.frame.basis.z
		await _put(door.frame.origin + n * 2.4 - Vector3(0, door.half.y - 0.15, 0), -n)
		var before: int = w.gates.passed
		Input.action_press("move_forward")
		await _until(func(): return w.gates.passed > before, 80)
		_let_go()
		var high_: float = door.frame.origin.y
		await _until(func(): return p.is_on_floor(), 300)
		if w.gates.passed > before and p.is_on_floor() and p.global_position.y < high_ + 1.0: let += 1
		else: print("INFO door %d left you at %s" % [i, p.global_position])
	_check(let == w.parts.doors.size(), "every plaza's portal lets you out in the open, no higher: %d of %d" % [let, w.parts.doors.size()])
	# And from behind: seen there, and the same way through (owner, 2027-01-01: "if you walk behind the portal, you can't see it").
	var upright: Array = w.gates.gates.filter(func(g): return not g.front and not g.seam and absf(g.frame.basis.z.y) < 0.7)
	_check(not upright.is_empty() and upright.all(func(g): return g.back and g.back.node.visible == g.node.visible and g.back.goal() == g.to), "every upright portal has another side: %d" % upright.size())
	var streets: Array = upright.filter(func(g): return g.to and g.to.to == g and is_equal_approx(g.half.x, 4.2))
	var behind := 0
	var tried: Array = w.parts.doors + streets
	for g in tried:
		var n: Vector3 = g.frame.basis.z
		# The paving moves by the clock, and may be on its way when you set off: up to three goes at it.
		for go in 3:
			await _put(g.frame.origin - n * 2.4 - Vector3(0, g.half.y - 0.15, 0), n)
			w.gates._process(0.0)
			var shown: bool = g.back.view >= 0
			var before: int = w.gates.passed
			Input.action_press("move_forward")
			var gone: bool = await _until(func(): return w.gates.passed > before, 80)
			_let_go()
			await _ticks(3)
			if shown and gone and w.gates.passed == before + 1 and p.global_position.distance_to(g.to.frame.origin) < 12.0:
				behind += 1
				break
			print("INFO from behind %s, go %d: shown %s, gone %s, %d times, now %s from it, on the floor %s" % [g.frame.origin, go, shown, gone, w.gates.passed - before, g.back.frame.affine_inverse() * p.global_position, p.is_on_floor()])
			await _ticks(240)
	_check(behind == tried.size() and not streets.is_empty(), "portals are seen and walked through from behind: %d of %d" % [behind, tried.size()])
	_check(not w.gates.gates.any(func(g): return g.to and absf(g.to.frame.origin.x) > 1500.0 and g.to.frame.origin.y < 1450.0), "no portal leads out of the world into a room")
