extends SceneTree
# Climbs the open world with the real controls: from waking stones, step by step, only keys and turning round.
#   godot --headless --path . --script res://tools/dream_climb.gd
# Hook swings are not attempted (it starts again past one). It measures; a strict floor keeps it honest.
var game
var w
var p: CharacterBody3D
var going := false
var made := {}
var missed := {}
var where: Array = []

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_d: float) -> bool:
	if not going and not game.warming and game.game_state == "title":
		going = true
		_run()
	return false

func _keys(on: bool, jump := false) -> void:
	if on: Input.action_press("move_forward")
	else: Input.action_release("move_forward")
	if jump: Input.action_press("jump")
	else: Input.action_release("jump")

func _face(at: Vector3) -> void:
	var d := at - p.global_position
	p.rotation.y = atan2(-d.x, -d.z)

func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

# The step's body now: moving ones are not where they were drawn.
func _place(step: Dictionary) -> Vector3:
	if step.kind == "mover":
		for m in w.near_movers:
			if m.kind == "mover" and _flat(m.at, step.at) < 0.2 and absf(m.at.y - step.at.y) < 2.0: return Vector3(m.body.position.x, step.at.y, m.body.position.z)
	return step.at

# One step to the next, from standing. True when it is stood on.
func _go(from: Dictionary, to: Dictionary) -> bool:
	var ticks := 0
	var left := false
	var second := false
	while ticks < 60 * 9:
		ticks += 1
		var target := _place(to)
		var gap := _flat(p.global_position, target)
		var up: float = target.y - p.global_position.y
		_face(target)
		var on: bool = p.is_on_floor()
		if on and left and gap < float(to.half) + 0.9 and absf(up) < 1.6:
			_keys(false)
			return true
		# There is a jump pad on it and it has thrown you: you were there.
		if left and to.get("pad_on", false) and gap < float(to.half) + 1.0 and p.velocity.y > 20.0:
			_keys(false)
			return true
		# Its next step up is warm air: you are there, and already leaving.
		if left and to.kind != "lift" and gap < float(to.half) and up < 0.6 and w.lifts.any(func(l): return _flat(l.foot, to.at) < 1.0 and absf(l.foot.y - to.at.y) < 1.0):
			_keys(false)
			return true
		if p.global_position.y < minf(from.at.y, target.y) - 9.0: break
		if to.kind == "lift":
			# The warm air rises from the step you are on: stand in the middle of it, step off at the top.
			left = true
			var rising: bool = p.global_position.y < to.at.y + 1.2
			if rising: _face(from.at)
			_keys(_flat(p.global_position, from.at) > 0.5 if rising else true)
		elif on:
			# Wait for one that is away.
			var there := true
			if to.kind == "phase":
				for m in w.near_movers:
					if m.kind == "phase" and _flat(m.at, to.at) < 0.2 and absf(m.at.y - to.at.y) < 2.0:
						var u := fposmod(fmod(Time.get_unix_time_from_system(), 10000.0) + m.phase * 5.1, 5.1)
						there = u < 1.6
			var room := float(from.half) - _flat(p.global_position, _place(from))
			var go: bool = there and (room < 0.75 or gap < float(to.half) + 3.0)
			_keys(there or room > 1.6, go)
			if go: left = true
			second = false
		else:
			left = true
			var again: bool = not second and p.velocity.y < 1.0 and (up > -0.4 or gap > float(to.half) + 2.0)
			if again: second = true
			_keys(gap > 0.35, again)
		await physics_frame
	_keys(false)
	return false

func _run() -> void:
	game.mp.bot_count = 0
	game.arena_choice = preload("res://map_catalog.gd").OPEN_WORLD
	game._build_arena()
	game._start_match()
	w = game.sky_world
	p = game.player
	for i in 30: await physics_frame
	var began := Time.get_ticks_msec()
	for r in w.plan.routes:
		for k in r.steps.size() - 1:
			if r.steps[k + 1].kind == "pad": r.steps[k].pad_on = true
	var starts: Array = w.plan.routes.filter(func(r): return r.steps.size() > 8)
	var hard: Array = starts.filter(func(r): return r.hard)
	var easy: Array = starts.filter(func(r): return not r.hard)
	var turn := 0
	while Time.get_ticks_msec() - began < 70000:
		var route: Dictionary = easy[(turn * 13) % easy.size()] if turn % 3 else hard[(turn * 5) % hard.size()]
		var i: int = 0 if turn % 3 else (turn * 17) % (route.steps.size() - 6)
		turn += 1
		var tries := 0
		var stop := i + 9
		while i < mini(stop, route.steps.size() - 1) and Time.get_ticks_msec() - began < 70000:
			var from: Dictionary = route.steps[i]
			var to: Dictionary = route.steps[i + 1]
			if from.kind in ["knot", "crumble", "phase"] or to.kind == "knot" or from.kind == "pad":
				i += 1
				continue
			if p.global_position.distance_to(_place(from)) > float(from.half) + 2.0 or not p.is_on_floor():
				w.stop_ride()
				w.shaft = Vector2.ZERO
				p.global_position = _place(from) + Vector3(0, 1.2, 0)
				p.velocity = Vector3.ZERO
				for k in 14: await physics_frame
			game.health = 100
			game.energy = 100.0
			var ok: bool = await _go(from, to)
			var key: String = to.kind
			if ok: made[key] = int(made.get(key, 0)) + 1
			else:
				tries += 1
				if tries < 3: continue
				missed[key] = int(missed.get(key, 0)) + 1
				where.append([from.kind, to.kind, (to.at - from.at).snapped(Vector3.ONE * 0.1), p.global_position.y - from.at.y])
			tries = 0
			i += 1
	var good := 0
	var bad := 0
	for k in made: good += made[k]
	for k in missed: bad += missed[k]
	print("INFO made ", made, " missed ", missed)
	for m in where.slice(0, 14): print("INFO miss ", m)
	var ok := good >= 18 and good >= (good + bad) * 0.85
	print("RESULT dream_climb passed=%d failed=%d  (%d steps climbed, %d not in three tries)" % [1 if ok else 0, 0 if ok else 1, good, bad])
	quit(0 if ok else 1)
