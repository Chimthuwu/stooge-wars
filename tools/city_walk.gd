extends SceneTree
# Natural-input traversal of City to Moon's towers, with the real player controller (face the
# way, hold forward): the player is never moved across a gap or through a wall.
#   1. skybridges: from the near end of each of several bridges (core and transition ring),
#      walk the span to its far end, in both directions;
#   2. the same walks again with the jungle forest switched on, to prove the trees are only
#      decoration and block nothing;
#   3. a hall: from the balcony outside the way in, walk through the doorway into the lobby.
# WHAT THIS DOES NOT PROVE: the player starts on the bridge's near end or on the balcony, not
# on the home roof. Getting from home to those places is still untested by natural input.
# Any failed check or timeout fails the run: the process exits 1, and 0 only when all pass.
#   godot --headless --path . --script res://tools/city_walk.gd
var game: Node
var w
var frame := 0
var stage := "wait"
var tries := 0
var began := 0             # the physics frame a stage began at: timeouts are game time, not render frames
var passed := 0
var failed := 0
var jobs: Array = []       # [label, from, to, along, bridge_height, forest]
var job := 0
var hall: Dictionary = {}

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok:
		passed += 1
	else:
		failed += 1

func _finish() -> void:
	_release()
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
	print("RESULT city_walk passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

# Bridges between built towers, a few of each: the core, then the transition ring.
func _plan_bridges() -> void:
	var picked := {"core": 0, "ring": 0}
	for x in range(-w.EDGE, w.EDGE):
		for z in range(-w.EDGE, w.EDGE):
			for step in [Vector2i(1, 0), Vector2i(0, 1)]:
				for level in 3:
					var span: Dictionary = w.bridge(x, z, step, level)
					if span.is_empty():
						continue
					var kind := "core" if w._ring(x, z) <= w.CORE and w._ring(x + step.x, z + step.y) <= w.CORE else "ring"
					if int(picked[kind]) >= 2 or (kind == "ring" and w._ring(x, z) > w.EDGE):
						continue
					picked[kind] += 1
					var along := Vector3(step.x, 0, step.y)
					var length: float = span.size.x if step.x else span.size.z
					for way in [1.0, -1.0]:
						var from: Vector3 = span.at - along * way * (length * 0.5 - 1.5)
						jobs.append({"label": "%s bridge (%d,%d) level %d, %s" % [kind, x, z, level, "forward" if way > 0 else "back"],
							"from": from + Vector3(0, 1.4, 0), "along": along * way, "length": length - 3.0, "height": span.at.y, "forest": false})
	# The same crossings with the forest on.
	var first := jobs.duplicate()
	for entry in first:
		var again: Dictionary = entry.duplicate()
		again.label = entry.label + " (jungle on)"
		again.forest = true
		jobs.append(again)

func _plan_hall() -> void:
	for x in range(-w.CORE, w.CORE + 1):
		for z in range(-w.CORE, w.CORE + 1):
			var here: Dictionary = w.tower(x, z)
			if not here.has("hall") or (x == 0 and z == 0):
				continue
			var middle := Vector3((x + 0.5) * w.BLOCK, 0, (z + 0.5) * w.BLOCK)
			for row in range(int(w.ROOM_FROM / w.CHUNK.y), int(here.top / w.CHUNK.y)):
				var y: float = row * w.CHUNK.y + 1.0
				var step: Vector2i = w.entrance_step(x, z, y)
				if step == Vector2i.ZERO:
					continue
				var out := Vector3(step.x, 0, step.y)
				hall = {"middle": middle, "out": out, "width": float(here.width), "y": y, "x": x, "z": z}
				return

func _elapsed() -> float:
	return float(Engine.get_physics_frames() - began) / Engine.physics_ticks_per_second

func _under() -> bool:
	var p: CharacterBody3D = game.player
	return p.is_on_floor()

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.mp.bot_count = 0
		game.arena_choice = game.CITY
		game._build_arena()
		game._start_match()
		return false
	if frame < 30:
		return false
	var p: CharacterBody3D = game.player
	if frame == 30:
		w = game.sky_world
		game.game_state = "playing"
		_plan_bridges()
		_plan_hall()
		print("INFO bridge walks=", jobs.size(), " hall=", hall.get("x", "none"), ",", hall.get("z", "none"))
		_check(jobs.size() >= 6, "found bridges to walk (%d walks)" % jobs.size())
		_check(not hall.is_empty(), "found a hall with an open way in")
		stage = "bridge_start"
		job = 0
		return false
	match stage:
		"bridge_start":
			if job >= jobs.size():
				stage = "hall_start"
				return false
			var entry: Dictionary = jobs[job]
			if OS.get_environment("ONLY") != "" and not OS.get_environment("ONLY") in entry.label:
				job += 1
				return false
			w.Batch.set_look(Vector4(1, 0, 0, 0) if entry.forest else Vector4.ZERO, Vector3.ONE, game.get_tree(), Vector4.ZERO)
			_put(entry.from)
			began = Engine.get_physics_frames()
			stage = "bridge_walk"
		"bridge_walk":
			var entry: Dictionary = jobs[job]
			if _elapsed() < 0.4:
				return false   # let it settle on the deck
			_face(p.global_position + entry.along)
			Input.action_press("move_forward")
			var walked: float = (p.global_position - (entry.from - Vector3(0, 1.4, 0))).dot(entry.along)
			if walked >= entry.length - 1.5 and p.is_on_floor():
				_release()
				_check(true, "%s: walked the span (%.1f m)" % [entry.label, walked])
				job += 1
				stage = "bridge_start"
			elif _elapsed() > 12.0 or p.global_position.y < entry.height - 4.0:
				_release()
				var blockers: Array = []
				for k in p.get_slide_collision_count():
					var hit := p.get_slide_collision(k)
					blockers.append("%s normal %s" % [hit.get_collider().name, hit.get_normal().snappedf(0.01)])
				_check(false, "%s: walking the span (%s after %.1f of %.1f m, at %s, velocity %s, touching %s)" % [entry.label, "fell" if _elapsed() <= 12.0 else "timed out", walked, entry.length, p.global_position.snappedf(0.1), p.velocity.snappedf(0.1), blockers])
				job += 1
				stage = "bridge_start"
		"hall_start":
			w.Batch.set_look(Vector4(1, 0, 0, 0), Vector3.ONE, game.get_tree(), Vector4.ZERO)   # through the forest, too
			if hall.is_empty():
				_finish()
				return true
			var out: Vector3 = hall.out
			# On the balcony outside the way in, level with the lobby floor.
			_put(hall.middle + out * (hall.width * 0.5 + 2.0) + Vector3(0, hall.y + 1.5, 0))
			began = Engine.get_physics_frames()
			stage = "hall_walk"
		"hall_walk":
			if _elapsed() < 0.4:
				return false
			_face(hall.middle + Vector3(0, p.global_position.y, 0))
			Input.action_press("move_forward")
			var inside: float = hall.width * 0.5 - 3.0
			var offset: Vector3 = p.global_position - hall.middle
			if p.is_on_floor() and maxf(absf(offset.x), absf(offset.z)) < inside and absf(p.global_position.y - hall.y) < 3.0:
				_release()
				_check(true, "hall (%d,%d): walked in through the doorway to %.1f m from its middle" % [hall.x, hall.z, Vector2(offset.x, offset.z).length()])
				_finish()
				return true
			elif _elapsed() > 15.0 or p.global_position.y < hall.y - 6.0:
				_release()
				_check(false, "hall (%d,%d): walking in through the doorway (%s at %s)" % [hall.x, hall.z, "fell" if _elapsed() <= 15.0 else "timed out", p.global_position.snappedf(0.1)])
				_finish()
				return true
	return false

func _put(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO

func _face(target: Vector3) -> void:
	var d: Vector3 = target - game.player.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)

func _release() -> void:
	Input.action_release("move_forward")
	Input.action_release("jump")
