extends SceneTree
# Climbs the Tree Park in City to Moon with the real player controller: face the next tread,
# hold forward, tap jump. Then walks out along a bridge-bough onto a neighbouring roof.
#   godot --headless --path . --script res://tools/park_climb.gd
var game: Node
var w
var frame := 0
var steps: Array = []
var i := 0
var tries := 0
var stage := "wait"
var clock := 0.0
var worst := 0
var bridge: Array = []

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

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
	if frame == 30:
		w = game.sky_world
		game.game_state = "playing"
		var route: Array = w.park_route()
		steps = route.filter(func(s): return s[0] == "step")
		var bridges: Array = route.filter(func(s): return s[0] == "bridge")
		print("CHECK park centre=", w.park_centre(), " steps=", steps.size(), " boughs=", route.filter(func(s): return s[0] == "bough").size(), " leaves=", route.filter(func(s): return s[0] == "leaf").size(), " bridges to roofs=", bridges.size())
		for b in bridges:
			print("CHECK   bridge at y ", snappedf(b[1].y, 0.1), " length ", snappedf(b[2].z, 0.1))
		if not bridges.is_empty():
			bridge = bridges[0]
		_put(steps[0][1] + Vector3(0, 1.0, 0))
		stage = "climb"
		return false
	var p: CharacterBody3D = game.player
	match stage:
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
					print("CHECK climbed all ", steps.size(), " treads in ", snappedf(clock, 0.1), " s of play, to y ", snappedf(p.global_position.y, 0.1))
					stage = "crown"
					_put(p.global_position)
					return false
			tries += 1
			if p.global_position.y < steps[i][1].y - 4.0 or tries > 240:
				_release()
				print("CHECK FAIL climb stuck or fell at tread ", i, " of ", steps.size(), " (y ", snappedf(p.global_position.y, 0.1), ")")
				stage = "bridge_start"
		"crown":
			# Up onto the crown leaf from the last tread.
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
				print("CHECK reached the crown at ", p.global_position.snappedf(0.1))
				stage = "bridge_start"
			elif tries > 400:
				_release()
				print("CHECK FAIL could not get onto the crown from the top tread (at ", p.global_position.snappedf(0.1), ")")
				stage = "bridge_start"
		"bridge_start":
			if bridge.is_empty():
				print("CHECK no bridge to test")
				quit()
				return true
			var half: float = bridge[2].z * 0.5
			var along := Vector3(sin(bridge[3]), 0, cos(bridge[3]))
			_put(bridge[1] - along * (half - 1.0) + Vector3(0, 1.5, 0))
			bridge.append(bridge[1] + along * (half + 6.0))
			tries = 0
			stage = "bridge"
		"bridge":
			var goal: Vector3 = bridge[4]
			_face(goal)
			Input.action_press("move_forward")
			tries += 1
			var past: float = (p.global_position - bridge[1]).dot(Vector3(sin(bridge[3]), 0, cos(bridge[3]))) - bridge[2].z * 0.5
			if tries > 1200 or (past > 3.0 and p.is_on_floor()):
				_release()
				for k in (p.get_slide_collision_count() if past < 3.0 else 0):
					var hit = p.get_slide_collision(k)
					var c = hit.get_collider()
					var cs = c.shape_owner_get_owner(c.shape_find_owner(hit.get_collider_shape_index())) if c is CollisionObject3D else null
					print("CHECK   bridge walk touching ", c.get_parent().name if c else "?", " normal ", hit.get_normal().snappedf(0.01), " body at ", c.global_position.snappedf(0.1) if c else "", " size ", cs.shape.size if cs and cs.shape is BoxShape3D else "")
				var space = game.get_world_3d().direct_space_state
				var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP, p.global_position + Vector3.DOWN * 3.0)
				q.exclude = [p.get_rid()]
				var under: Dictionary = space.intersect_ray(q)
				print("CHECK walked the bridge onto the roof: at ", p.global_position.snappedf(0.1), " on floor=", p.is_on_floor(), " standing on ", under.collider.get_parent().name if not under.is_empty() else "nothing", ", past the bridge end by ", snappedf((p.global_position - bridge[1]).dot(Vector3(sin(bridge[3]), 0, cos(bridge[3]))) - bridge[2].z * 0.5, 0.1), " m")
				quit()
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
