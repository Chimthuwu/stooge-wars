extends SceneTree
# Acceptance test for the Tree Park in City to Moon, with the real player controller (face the
# way, hold forward, tap jump), and no teleport onto the tree itself:
#   1. for every bridge: stand on its roof, walk in over the bridge onto its landing ring;
#   2. from the lowest roof: walk in, round the landing to where the spiral passes through it,
#      then climb the spiral tread by tread to the crown;
#   3. for every bridge: walk from its landing ring out over the bridge onto the roof.
# The player is only ever placed on a roof (the way in) or on a landing (the way out).
# Any failed check or timeout fails the run: the process exits 1, and 0 only when all pass.
#   godot --headless --path . --script res://tools/park_climb.gd
var game: Node
var w
var frame := 0
var steps: Array = []
var bridges: Array = []
var i := 0
var tries := 0
var stage := "wait"
var clock := 0.0
var b := 0                 # the bridge under test
var ring_path: Array = []
var passed := 0
var failed := 0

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
	print("RESULT park_climb passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _along(bridge: Array) -> Vector3:
	return Vector3(sin(bridge[3]), 0, cos(bridge[3]))   # from the trunk out to the roof

# How far past the roof end of the bridge (positive: onto the roof).
func _past_roof_end(bridge: Array) -> float:
	return (game.player.global_position - bridge[1]).dot(_along(bridge)) - bridge[2].z * 0.5

# What the player stands on: "tree", "roof" (any other static body) or "" for nothing.
func _under() -> String:
	var p: CharacterBody3D = game.player
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP, p.global_position + Vector3.DOWN * 3.0)
	q.exclude = [p.get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return ""
	var node: Node = hit.collider
	while node != null:
		if node.name == "TreePark":
			return "tree"
		node = node.get_parent()
	return "roof"

func _process(delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.mp.bot_count = 0
		game.arena_choice = 10
		game._build_arena()
		game._start_match()
		return false
	if frame < 30:
		return false
	var p: CharacterBody3D = game.player
	if frame == 30:
		w = game.sky_world
		game.game_state = "playing"
		var route: Array = w.park_route()
		steps = route.filter(func(s): return s[0] == "step")
		bridges = route.filter(func(s): return s[0] == "bridge")
		bridges.sort_custom(func(x, y): return x[1].y < y[1].y)
		print("INFO park centre=", w.park_centre(), " steps=", steps.size(), " boughs=", route.filter(func(s): return s[0] == "bough").size(), " leaves=", route.filter(func(s): return s[0] == "leaf").size(), " bridges=", bridges.size())
		_check(steps.size() > 100, "the spiral has its treads (%d)" % steps.size())
		_check(bridges.size() >= 2, "at least two roofs bridge to the tree (%d)" % bridges.size())
		if bridges.is_empty():
			_finish()
			return true
		b = 0
		stage = "in_start"
		return false
	match stage:
		# 1. In from each roof.
		"in_start":
			var bridge: Array = bridges[b]
			_put(bridge[1] + _along(bridge) * (bridge[2].z * 0.5 + 3.0) + Vector3(0, 1.5, 0))
			tries = 0
			stage = "in_settle"
		"in_settle":
			tries += 1
			var settled: bool = tries > 10 and p.is_on_floor() and _under() == "roof"
			if settled or tries > 60:
				var bridge: Array = bridges[b]
				_check(settled, "bridge %d (y %.1f): the start spot is on its roof" % [b, bridge[1].y])
				tries = 0
				stage = "in_walk"
		"in_walk":
			var bridge: Array = bridges[b]
			_face(bridge[1] - _along(bridge) * bridge[2].z * 0.5)
			Input.action_press("move_forward")
			tries += 1
			var from_trunk: float = Vector2(p.global_position.x - w.park_centre().x, p.global_position.z - w.park_centre().z).length()
			if p.is_on_floor() and _under() == "tree" and from_trunk < w.PARK_LANDING_OUT:
				_release()
				_check(true, "bridge %d: walked in from the roof onto its landing at y %.1f" % [b, p.global_position.y])
				_next_bridge("in_start", "climb_start")
			elif tries > 900 or p.global_position.y < bridge[1].y - 6.0:
				_release()
				_check(false, "bridge %d: walking in from the roof (%s at %s, %d frames)" % [b, "fell" if tries <= 900 else "timed out", p.global_position.snappedf(0.1), tries])
				_next_bridge("in_start", "climb_start")
		# 2. Climb from where the lowest bridge lands.
		"climb_start":
			var low: Array = bridges[0]
			_put(low[1] + _along(low) * (low[2].z * 0.5 + 3.0) + Vector3(0, 1.5, 0))
			tries = 0
			stage = "climb_walk_in"
		"climb_walk_in":
			var low: Array = bridges[0]
			_face(low[1] - _along(low) * low[2].z * 0.5)
			Input.action_press("move_forward")
			tries += 1
			var from_trunk: float = Vector2(p.global_position.x - w.park_centre().x, p.global_position.z - w.park_centre().z).length()
			if p.is_on_floor() and _under() == "tree" and from_trunk < w.PARK_LANDING_OUT:
				_release()
				# Round the landing (the way the spiral turns) to just short of the opening where
				# the spiral passes through, then climb from the tread below the landing.
				var top: float = low[1].y + 0.7
				# The first tread inside the opening: the lowest one the landing is left open over.
				var j := 0
				while j < steps.size() - 1 and steps[j][1].y + 0.3 <= top - w.PARK_LANDING_BELOW:
					j += 1
				i = maxi(0, j - 1)
				var here := atan2(p.global_position.x - w.park_centre().x, p.global_position.z - w.park_centre().z)
				var goal: float = j * w.PARK_STEP_TURN - 0.55
				var turn := fposmod(goal - here, TAU)
				ring_path.clear()
				var n := ceili(turn / 0.25)
				for m in range(1, n + 1):
					var a := here + turn * m / n
					ring_path.append(w.park_centre() + Vector3(sin(a), 0, cos(a)) * (w.PARK_TRUNK + 2.25) + Vector3(0, top, 0))
				print("INFO on the lowest landing (y %.1f); walking %.0f degrees round it to tread %d, then climbing" % [top, rad_to_deg(turn), j])
				tries = 0
				stage = "ring"
			elif tries > 900:
				_check(false, "getting onto the tree from the lowest roof for the climb")
				_finish()
				return true
		"ring":
			if ring_path.is_empty():
				tries = 0
				clock = 0.0
				stage = "climb"
				return false
			var to: Vector3 = ring_path[0]
			_face(to)
			Input.action_press("move_forward")
			tries += 1
			if Vector2(p.global_position.x - to.x, p.global_position.z - to.z).length() < 1.2:
				ring_path.pop_front()
				tries = 0
			elif tries > 300 or p.global_position.y < to.y - 3.0:
				_check(false, "walking round the landing (at %s)" % p.global_position.snappedf(0.1))
				_finish()
				return true
		"climb":
			clock += delta
			var target: Vector3 = steps[mini(i + 1, steps.size() - 1)][1]
			_face(target)
			Input.action_press("move_forward")
			# Tap jump when standing; let go in the air so the next tap is a fresh press.
			if p.is_on_floor() and frame % 6 == 0:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			var top: float = target.y + 0.3
			if p.is_on_floor() and p.global_position.y > top - 0.2 and Vector2(p.global_position.x - target.x, p.global_position.z - target.z).length() < 2.6:
				i += 1
				tries = 0
				if i >= steps.size() - 1:
					_release()
					_check(true, "climbed to the last of %d treads in %.1f s of play (y %.1f)" % [steps.size(), clock, p.global_position.y])
					stage = "crown"
					return false
			tries += 1
			if p.global_position.y < steps[i][1].y - 4.0 or tries > 240:
				_check(false, "climb %s at tread %d of %d (y %.1f)" % ["fell" if tries <= 240 else "stuck", i, steps.size(), p.global_position.y])
				_finish()
				return true
		"crown":
			var crown: Vector3 = w.park_centre() + Vector3(0, w.PARK_CROWN + 0.4, 0)
			_face(crown)
			Input.action_press("move_forward")
			if p.is_on_floor() and frame % 6 == 0:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			tries += 1
			if p.is_on_floor() and p.global_position.y > w.PARK_CROWN and Vector2(p.global_position.x - crown.x, p.global_position.z - crown.z).length() < w.PARK_TRUNK + 0.5:
				_release()
				_check(true, "got onto the crown at %s" % p.global_position.snappedf(0.1))
				b = 0
				stage = "out_start"
			elif tries > 400:
				_check(false, "getting onto the crown from the top tread (at %s)" % p.global_position.snappedf(0.1))
				_finish()
				return true
		# 3. Out over each bridge.
		"out_start":
			var bridge: Array = bridges[b]
			_put(w.park_centre() + _along(bridge) * (w.PARK_TRUNK + 2.25) + Vector3(0, bridge[1].y + 1.5, 0))
			tries = 0
			stage = "out_walk"
		"out_walk":
			var bridge: Array = bridges[b]
			_face(bridge[1] + _along(bridge) * (bridge[2].z * 0.5 + 6.0))
			Input.action_press("move_forward")
			tries += 1
			var past := _past_roof_end(bridge)
			if past > 3.0 and p.is_on_floor() and _under() == "roof":
				_release()
				_check(true, "bridge %d: walked out onto the roof, %.1f m past the bridge end" % [b, past])
				_next_bridge("out_start", "done")
			elif tries > 1200 or p.global_position.y < bridge[1].y - 6.0:
				_release()
				_check(false, "bridge %d: walking out onto the roof (%s at %s, %.1f m past the end)" % [b, "fell" if tries <= 1200 else "timed out", p.global_position.snappedf(0.1), past])
				_next_bridge("out_start", "done")
		"done":
			_finish()
			return true
	return false

func _next_bridge(again: String, after: String) -> void:
	b += 1
	stage = again if b < bridges.size() else after
	if stage == after:
		b = 0

func _put(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO

func _face(target: Vector3) -> void:
	var d: Vector3 = target - game.player.global_position
	game.player.rotation.y = atan2(-d.x, -d.z)

func _release() -> void:
	Input.action_release("move_forward")
	Input.action_release("jump")
