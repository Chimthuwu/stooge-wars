extends SceneTree
# The open world as it plays (dream/dream_world.gd): waking, falling, the moon, biomes, the train, the depths.
#   godot --headless --path . --script res://tools/dream_check.gd
# Real time, on the physics tick. The layout itself is tools/dream_plan_check.gd.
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

func _put(at: Vector3) -> void:
	w.stop_ride()
	p.global_position = at
	p.velocity = Vector3.ZERO
	game.health = 100

func _until(seconds: float, test: Callable) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if test.call(): return true
		await physics_frame
	return test.call()

func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	w = game.sky_world
	p = game.player
	_check(w != null and w.plan != null and w.get_script().resource_path == "res://dream/dream_world.gd", "OPEN WORLD builds the new world")
	await _ticks(60)
	# Waking.
	_check(w.plan.stones.any(func(s): return s.at.distance_to(p.global_position) < 8.0) and p.is_on_floor(), "you wake standing on one of the stones")
	var seen := {}
	var before := Vector3.INF
	var again := 0
	var near := 0
	for i in 60:
		var died: Vector3 = p.global_position
		var at: Vector3 = w.waking(game.mp.me())
		if before != Vector3.INF and at.distance_to(before) < 3.0: again += 1
		if at.distance_to(died) < 100.0: near += 1
		seen[at.round()] = true
		before = at
		p.global_position = at
	_check(seen.size() >= 15, "60 deaths wake you in %d different places" % seen.size())
	_check(again == 0 and near == 0, "never the same place twice running, never where you died (%d, %d)" % [again, near])
	# Up from anywhere is the moon.
	for spot in [Vector3(430, 1398, 0), Vector3(-300, 1398, 320), Vector3(20, 1398, -10)]:
		_put(spot)
		p.velocity = Vector3(0, 25, 0)
		var landed: bool = await _until(12.0, func(): return w.on_moon and p.is_on_floor())
		_check(landed, "going up at %s ends on the moon" % spot)
	# Falling past the bottom.
	game.grapple_unlocked = true
	game.has_portal = true
	_put(Vector3(300, -120, 330))
	w.depths.opened = false
	var fell: bool = await _until(12.0, func(): return w.falling_in)
	_check(fell, "past platform 0 you come in again from the top")
	_check(p.global_position.y > 900.0, "from high up (%d m)" % p.global_position.y)
	_check(not game.grapple_unlocked and not game.has_portal, "with no hook and no portals")
	var stopped := false
	var moon := false
	var top: float = p.global_position.y
	var last: float = top
	var rose := false
	var end := Time.get_ticks_msec() + 45000
	while w.falling_in and Time.get_ticks_msec() < end:
		if p.global_position.y > 270.0:
			Input.action_press("jump") if randf() < 0.3 else Input.action_release("jump")
			stopped = stopped or p.is_on_floor()
			moon = moon or w.on_moon or not w.pull.is_empty()
			rose = rose or p.global_position.y > last + 0.5
			last = p.global_position.y
		await physics_frame
	Input.action_release("jump")
	_check(not w.falling_in and not stopped and not moon and not rose, "you cannot stop, climb or reach the moon on the way (stopped %s, moon %s, rose %s)" % [stopped, moon, rose])
	_check(game.grapple_unlocked and game.has_portal and p.global_position.y < 300.0, "and your hands work again low down (%d m)" % p.global_position.y)
	# Biomes.
	var island = w.plan.places().filter(func(i): return i.piece == "kick_plaza")[0]
	_put(island.spots[0] + Vector3.UP)
	await _ticks(20)
	var person = null
	for other in w.folk.people:
		if other.global_position.distance_to(p.global_position) < 60.0: person = other
	game._ensure_tp_body()
	var mine = game.tp_parts
	w.enter(1)
	var turned: bool = await _until(8.0, func(): return person != null and person.get_meta("biome") == 1)
	_check(turned, "the people near you turn with the biome")
	_check(w.skin.nodes.size() > 100 and w.skin.nodes.filter(func(n): return is_instance_valid(n) and n.material_overlay != null).size() > 100, "so does the ground (%d surfaces)" % w.skin.nodes.size())
	var me: bool = await _until(8.0, func(): return w.self_biome == 1)
	_check(me and game.tp_parts != mine, "and so do you")
	w.enter(0)
	# The train carries you.
	var car = w.line.trains[0][1]
	_put(car.global_transform * Vector3(0, 1.2, 0))
	await _ticks(50)
	var from: Vector3 = p.global_position
	var inside := await _until(40.0, func(): return p.global_position.distance_to(from) > 60.0)   # it may be standing at a station
	var where: Vector3 = car.global_transform.affine_inverse() * p.global_position
	_check(inside and absf(where.x) < 12.0 and absf(where.z) < 12.0 and absf(where.y) < 4.0, "the train carries you (%d m, %s from the middle of the car)" % [p.global_position.distance_to(from), where.snapped(Vector3.ONE * 0.1)])
	# Lifts.
	var lift = w.lifts[0]
	_put(lift.foot + Vector3(0, 0.8, 0))
	_check(await _until(8.0, func(): return p.global_position.y > lift.foot.y + 12.0), "warm air lifts you")
	# Steps that give way.
	var weak = w.movers.filter(func(m): return m.kind == "crumble")[0]
	_put(weak.at + Vector3(0, 1.4, 0))
	_check(await _until(6.0, func(): return weak.shape.disabled), "a crumbling step gives way")
	_put(w.plan.stones[0].at + Vector3.UP)
	await _ticks(5)
	_check(await _until(6.0, func(): return not weak.shape.disabled), "and comes back")
	# The depths.
	w.depths.opened = true
	w.depths.unlocked = w.depths.batches.size()
	var bad: Array = []
	for place in w.deep_sets:
		_put(place.spots[0] + w.depths.shift + Vector3(0, 1.0, 0))
		game.camera.global_position = p.global_position
		w._show_deep()
		await _ticks(25)
		if not p.is_on_floor() or p.global_position.distance_to(place.spots[0] + w.depths.shift) > 7.0: bad.append([place.at.round(), p.global_position.round()])
	_check(bad.is_empty(), "%d places in the depths hold you up (%s)" % [w.deep_sets.size(), bad])
	_check(w.critters.alive.size() + w.beasts.filter(func(b): return b.has_meta("deep")).size() > 0, "and somebody lives there")
	var names: Array = []
	for n in [-30, -100, -300, -650, -750, -900]:
		_put(Vector3(200, w.height_of(n), 0))
		names.append(w.region_name())
	_check(names.size() == 6 and names[2] == "THE PURPLE HELL" and names[5] == "THE FIRE", "down is worse: %s" % [names])
	print("RESULT dream_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
