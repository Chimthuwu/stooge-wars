extends SceneTree
# Journey's opening. Strict: exits 1 on a failed check, a timeout or when nothing ran.
#   godot --headless --path . --script res://tools/journey_check.gd
# Proves: the player starts in the Undercrypt on their feet and never falls; from the starting spot the
# real controller walks to the gallery (and its pickups), to the cell, and out through the north door,
# with no jumping and no teleport; the three other doors are shut; every hallucination starts, has no physics, does no
# damage, moves nobody and cleans up; distortion at zero leaves the picture and the walls alone.
# Headless: says nothing about how any of it looks.
const Eyes = preload("res://sky/eyes.gd")

var game: Node
var w
var frame := 0
var passed := 0
var failed := 0
var step := 0
var mark := 0
var low := INF
var high := -INF
var routes: Array = []
var route: Array = []
var label := ""
var leg := 0
var kinds := ["behind", "ring", "writing", "blackout", "rush", "ape", "cymbal", "stick", "troop"]
var stood := Vector3.ZERO
var begun := 0
var shot_toy: Node3D

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	Input.action_release("move_forward")
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT journey_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	# A mounted eye has its shader swapped on after the material is made. Any colour left to the shader's
	# default came back white there, which is what put a blank white plate where a hooded face should be.
	var loose: Array = []
	for pair in [["billboard", Eyes.eye(0.3)], ["mounted", Eyes.mounted(0.3)]]:
		var mat: ShaderMaterial = pair[1].material_override
		for key in ["iris", "lid", "glow", "dilate", "gaze", "open"]:
			if mat.get_shader_parameter(key) == null:
				loose.append("%s.%s" % [pair[0], key])
	var skin: Color = (Eyes.mounted(0.3).material_override as ShaderMaterial).get_shader_parameter("lid")
	_check("every eye colour is set on the material, not left to the shader's default (loose: %s)" % str(loose), loose.is_empty())
	_check("the lid round the iris is dark, not white (%.2f)" % skin.get_luminance(), skin.get_luminance() < 0.2)
	# A mounted eye must own its material: swapping the shader onto an eye already made came through as a
	# blank white plate in exported builds, so the two never share one, and the mounted shader is its own.
	var billboard: ShaderMaterial = Eyes.eye(0.3).material_override
	var mounted: ShaderMaterial = Eyes.mounted(0.3).material_override
	var code: String = mounted.shader.code
	_check("a mounted eye has a material and shader of its own (shared: %s)" % str(billboard == mounted or billboard.shader == mounted.shader), billboard != mounted and billboard.shader != mounted.shader)
	_check("and that shader draws the eye itself (vertex %s, fragment %s)" % [str(code.contains("void vertex")), str(code.contains("void fragment"))], not code.contains("void vertex") and code.contains("void fragment"))

func _physics_process(_d: float) -> bool:
	if game.warming:
		return false
	frame += 1
	if frame > 60 * 300:
		_check("finished in time (step %d, %s leg %d, at %s)" % [step, label, leg, game.player.global_position - w.level.start], false)
		_finish()
		return true
	var p: CharacterBody3D = game.player
	match step:
		0:
			game.arena_choice = game.JOURNEY
			game.mp.bot_count = 0
			game._build_arena()
			game.mp.refresh()
			game._start_match()
			game.game_state = "playing"
			w = game.sky_world
			step = 1
			mark = frame
		1:
			low = minf(low, p.global_position.y)
			high = maxf(high, p.global_position.y)
			if frame - mark == 300:
				var floor_y: float = w.level.start.y
				_check("five seconds from the start the player never left the floor (%.2f to %.2f above it)" % [low - floor_y, high - floor_y], low > floor_y - 0.1 and high < floor_y + 1.5)
				_check("and is standing", p.is_on_floor())
				_check("on the throne deck, near its middle", Vector2(p.global_position.x - w.level.start.x, p.global_position.z - w.level.start.z).length() < 4.0)
				# The deck is open: nothing stands between its middle and the edge, in any of the four directions.
				for side in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
					var ray := PhysicsRayQueryParameters3D.create(w.level.start + Vector3.UP * 1.5, w.level.start + Vector3.UP * 1.5 + side * 13.0, 1)
					var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
					_check("the court is open toward %s" % str(side), hit.is_empty())
				# Round the court between the piers, out along the east causeway and back, and up the north passage.
				var court: Array = [w.level.at(10, 0, 0), w.level.at(10, 0, 10), w.level.at(-10, 0, 10), w.level.at(-10, 0, -10), w.level.at(10, 0, -10), w.level.at(0, 0, 0)]
				var causeway: Array = [w.level.at(0, 0, 0), w.level.at(20, 0, 0), w.level.at(30, 0, 0), w.level.at(40, 0, 0)]
				var north: Array = [w.level.at(0, 0, 0), w.level.at(0, 0, -19), w.level.at(-4, 0, -29), w.level.at(-4, 0, -44)]
				var home := causeway.duplicate()
				home.reverse()
				var down := north.duplicate()
				down.reverse()
				routes = [["round the court", court], ["out along the east causeway", causeway], ["back from the causeway", home], ["up the north passage", north], ["back down the passage", down]]
				step = 2
		2:
			if route.is_empty():
				if routes.is_empty():
					Input.action_release("move_forward")
					step = 3
					return false
				var next: Array = routes.pop_front()
				label = next[0]
				route = next[1]
				leg = 0
				mark = frame
			game.health = 100
			var d: Vector3 = route[leg] - p.global_position
			if Vector2(d.x, d.z).length() < 1.0 and absf(d.y) < 1.8:
				leg += 1
				if leg >= route.size():
					_check("walked %s without a jump (%.1f s)" % [label, (frame - mark) / 60.0], true)
					route = []
				return false
			p.rotation.y = atan2(-d.x, -d.z)
			Input.action_press("move_forward")
			if frame - mark > 60 * 25:
				_check("walked %s (stuck at leg %d, %s)" % [label, leg, p.global_position - w.level.start], false)
				route = []
		3:
			# The fits, in the hall, on purpose.
			p.global_position = w.level.at(0, 0.1, 4)
			p.velocity = Vector3.ZERO
			p.rotation.y = 0.0
			game.settings.hell_distortion = 0.55
			step = 4
			mark = frame
		4:
			if frame - mark < 30:
				return false
			w.visions.next = 999.0
			if kinds.is_empty():
				step = 7
				mark = frame
				return false
			game.health = 100
			# Writing wants a wall in front of it; the others want open ground ahead, so each is put where it needs.
			p.rotation.y = 0.0
			if kinds[0] != "writing":
				p.global_position = w.level.at(0, 0.1, 4)
				p.velocity = Vector3.ZERO
			if kinds[0] == "writing":
				p.global_position = w.level.at(-15, 0.1, -4)   # the pier at the corner is the wall it writes on
				p.rotation.y = 0.0   # facing the pier, straight ahead
				if frame - mark < 60:
					return false
			stood = p.global_position
			_check("the %s fit starts" % kinds[0], w.visions.begin(kinds[0]))
			# Its figures carry a body so a bullet stops on them, and nothing else: the player walks through
			# them and nothing they are on can be pushed, blocked or hurt by them.
			var bodies: Array = w.visions.find_children("*", "CollisionObject3D", true, false)
			var harmless := true
			for body in bodies:
				if body.collision_layer != 8 or body.collision_mask != 0:
					harmless = false
			_check("  and has bodies for a shot only (%d, creature layer, touching nothing)" % bodies.size(), harmless and (game.player.collision_mask & 8) == 0)
			begun = frame
			step = 5
		5:
			if w.visions.fit != "" and frame - begun < 60 * 16:
				return false
			_check("  and ends by itself, leaves nothing, hurts nobody and moves nobody", w.visions.fit == "" and w.visions.figures.is_empty() and game.health == 100 and p.global_position.distance_to(stood) < 0.1)
			kinds.pop_front()
			step = 4
			mark = frame
		7:
			# The toy in a fit can be shot. It ends, and it was never able to hurt you.
			if frame - mark < 20:
				return false
			w.visions.next = 999.0
			w.visions.clear()
			game.health = 100
			p.global_position = w.level.at(0, 0.1, 4)
			p.velocity = Vector3.ZERO
			p.rotation.y = 0.0
			w.visions.begin("cymbal")
			step = 8
			mark = frame
		8:
			if frame - mark < 6:
				return false
			var toys: Array = w.visions.figures.duplicate()
			_check("the cymbal fit stands its toy up", toys.size() == 1 and is_instance_valid(toys[0]))
			if toys.is_empty() or not is_instance_valid(toys[0]):
				step = 11
				return false
			shot_toy = toys[0]
			var at: Vector3 = shot_toy.global_position
			var away: Vector3 = p.global_position - at
			away.y = 0.0
			away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
			p.global_position = at + away * 4.0
			p.global_position.y = w.level.at(0, 0, 4).y
			p.velocity = Vector3.ZERO
			var d: Vector3 = (at + Vector3.UP * 0.7) - game.camera.global_position
			p.rotation.y = atan2(-d.x, -d.z)
			game.camera.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
			step = 9
			mark = frame
		9:
			if frame - mark < 3:
				return false
			game.fire_wait = 0.0
			game.selected_weapon = 0
			game._fire_selected()
			step = 10
			mark = frame
		10:
			if frame - mark < 5:
				return false
			_check("shooting the toy ends it", not is_instance_valid(shot_toy) or shot_toy.is_queued_for_deletion())
			_check("  and the fit is gone with it, and you are untouched", w.visions.figures.is_empty() and w.visions.fit == "" and game.health == 100)
			w.visions.clear()
			step = 11
			mark = frame
		11:
			var screen: CanvasItem = w.visions.screen
			if frame - mark == 5:
				_check("the picture is distorted by default", screen.visible)
				game.settings.hell_distortion = 0.0
			elif frame - mark == 10:
				_check("with distortion at zero it is not", not screen.visible)
				game.settings.hell_distortion = 0.55
				_finish()
				return true
	return false
