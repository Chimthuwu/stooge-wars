extends Node3D
# The stones breathe, and nothing else.
#
# This used to be a six-second wave: stones sank, drifted sideways and now and then let go of the world
# entirely, their collision switched off and put back under the player. Two of those could leave the
# player standing inside a stone, and a player inside a box has no way out of it: the next frame of
# movement finds nowhere to separate to and they fall straight through. So:
#
#   * A stone's collision is never taken away. Not one step in the level switches a shape off now.
#   * A stone is never moved while a player is standing on it. Checked every physics frame, against the
#     stone's own collision box, before anything is written.
#   * A breathing stone sinks at most SINK_DEPTH into its own thickness, so even a player who lands on it
#     halfway through the breath is standing on a shape that comes back up under them at 0.4 m, not 7.
#   * A stone that is not marked to breathe never moves at all.
#
# The drift is kept only for the ferries out on the level stretches, which are crossed on the move.
# Everything is a function of a clock and the stone's index: no random numbers, no state that could differ
# between machines.

const STILL := 0
const SINK := 1
const DRIFT := 2
const GATE := 3          # no longer authored anywhere; kept so old kinds stay readable

const CYCLE := 6.4           # seconds for one full breath
const SINK_DEPTH := 0.4      # how far under its own top a breathing stone goes
const DRIFT_REACH := 2.4     # metres in and out, for a ferry

var world                     # sky/hell_world.gd, for the player
var steps: Array = []         # {node, home, shape, radial, kind, phase}
var clock := 0.0

func add_step(node: Node3D, radial: Vector3, kind: int, index: int) -> void:
	var shape: CollisionShape3D = null
	if node != null:
		for found: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
			if found.shape is BoxShape3D:
				shape = found
				break
	steps.append({"node": node, "home": node.position if node else Vector3.ZERO, "shape": shape,
		"radial": radial, "kind": kind, "phase": float(index) * 0.137})

func _physics_process(delta: float) -> void:
	if steps.is_empty():
		return
	clock += delta
	var player := _player()
	for s in steps:
		var node: Node3D = s.node
		# Not until the campaign has finished raising it: the rise is its own little tween.
		if node == null or not is_instance_valid(node) or not node.get_meta("risen", false):
			continue
		# Never move a stone someone is standing on: that is how a player ends up inside it.
		if _stood_on(s, player):
			continue
		var t: float = clock / CYCLE + s.phase
		match s.kind:
			SINK:
				node.position = s.home + Vector3(0, -SINK_DEPTH * (0.5 - 0.5 * cos(TAU * t)), 0)
			DRIFT:
				var tangent: Vector3 = (s.radial as Vector3).cross(Vector3.UP)
				node.position = s.home + s.radial * (DRIFT_REACH * sin(TAU * t)) + tangent * (1.3 * sin(2.0 * TAU * t))
			_:
				if node.position != s.home:
					node.position = s.home

func _player() -> Node3D:
	if world == null or not is_instance_valid(world) or world.game == null:
		return null
	var p: Node3D = world.game.player
	return p if is_instance_valid(p) else null

# Is a player standing on this stone right now? Their feet, against the stone's own collision box.
func _stood_on(s: Dictionary, player: Node3D) -> bool:
	if player == null or not (player is CharacterBody3D) or not player.is_on_floor():
		return false
	var shape: CollisionShape3D = s.shape
	if shape == null or not is_instance_valid(shape):
		return false
	var box := shape.shape as BoxShape3D
	if box == null:
		return false
	var half := box.size * 0.5
	var local: Vector3 = player.global_position - shape.global_position
	return absf(local.x) < half.x + 0.5 and absf(local.z) < half.z + 0.5 \
		and local.y > half.y - 0.35 and local.y < half.y + 2.2
