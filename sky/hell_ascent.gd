extends Node3D
# The spiral is not a staircase.
#
# Forty steps round the Guardian's Domain used to be one jump repeated forty times. Now the same jacket
# of stone is a pattern the player can read from the floor and time against: steps sink and breathe,
# steps drift in and out from the centre, and here and there a step lets go of the world and comes back.
# The pattern repeats every eight steps, so the wave climbs the spiral rather than sitting on it.
#
# Everything is a function of a clock and the step's index: no random numbers, no state that could differ
# between machines, and the same wave for anyone who raises it. Collision is only ever *taken away* from
# a step while it is gone (GATE) and handed back when it returns; the campaign has already made every
# step solid before the wave starts, and a step is only ever moved down from its own top, never up, so a
# sinking step cannot put the next one out of reach.

const STILL := 0
const SINK := 1
const DRIFT := 2
const GATE := 3

const CYCLE := 6.4           # seconds for one full breath of the wave
const SINK_DEPTH := 1.4      # how far under its own top a sinking step goes
const DRIFT_REACH := 2.4     # metres in and out from the spiral's centre
const GATE_DROP := 7.0       # how far a step falls away when it lets go
const GATE_AWAY := 0.30      # the fraction of the cycle a step is gone for

var steps: Array = []        # {node, home, radial, kind, phase, open}
var clock := 0.0

func add_step(node: Node3D, radial: Vector3, kind: int, index: int) -> void:
	steps.append({"node": node, "radial": radial, "kind": kind,
		"phase": float(index) * 0.137, "open": true})

func _physics_process(delta: float) -> void:
	if steps.is_empty():
		return
	clock += delta
	for s in steps:
		var node: Node3D = s.node
		# Not until the campaign has finished raising it: the rise is its own little tween.
		if node == null or not is_instance_valid(node) or not node.get_meta("risen", false):
			continue
		var t: float = clock / CYCLE + s.phase
		match s.kind:
			SINK:
				node.position = Vector3(0, -SINK_DEPTH * (0.5 - 0.5 * cos(TAU * t)), 0)
			DRIFT:
				node.position = s.radial * (DRIFT_REACH * sin(TAU * t))
			GATE:
				var turn := fposmod(t, 1.0)
				# Away and back again, eased at both ends, once every cycle.
				var away := smoothstep(0.0, 0.05, turn) * (1.0 - smoothstep(GATE_AWAY - 0.05, GATE_AWAY, turn))
				node.position = Vector3(0, -GATE_DROP * away, 0)
				var open := away < 0.5
				if open != s.open:
					s.open = open
					node.set_meta("open", open)
					for shape: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
						shape.set_deferred("disabled", not open)
