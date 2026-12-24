extends RefCounted
# The rules of a circuit race, with no scene: checkpoints taken in order, laps, times and places.
# Only the host (or a player alone) advances it; everyone else is sent the results.

const CP_EVERY := 150.0      # metres between checkpoints
const CP_HALF_WIDTH := 30.0  # how far off the line still counts as through the gate
const CP_WINDOW := 60.0      # a gate is only crossed by driving through it, never by jumping past
const FINISH_GRACE := 45.0   # seconds the rest have once somebody has finished

var track
var laps := 3
var gates := PackedFloat32Array()   # gates[0] is the start line
var racers := {}                    # id -> record
var first_finish := -1.0

func setup(circuit, lap_count: int) -> void:
	track = circuit
	laps = maxi(1, lap_count)
	var count := maxi(4, int(track.length / CP_EVERY))
	gates.clear()
	for i in count:
		gates.append(track.length * i / count)
	racers.clear()
	first_finish = -1.0

# Racers start behind the line: lap -1 until they cross it.
func add(id: int, pos: Vector3) -> void:
	var s: float = track.project(pos).s
	racers[id] = {"lap": -1, "next": 0, "s": s, "lapped_at": 0.0, "best": 0.0, "last": 0.0, "finish": -1.0, "out": false}

func lap_of(id: int) -> int:
	return clampi(int(racers[id].lap) + 1, 1, laps)

# Feed a racer's position once a step. Returns "", "gate", "lap", "final" or "finish".
func advance(id: int, pos: Vector3, clock: float) -> String:
	var r: Dictionary = racers.get(id, {})
	if r.is_empty() or r.finish >= 0.0 or r.out:
		return ""
	var here: Dictionary = track.project(pos, r.s)
	var gate: float = gates[r.next]
	var before: float = track.gap(gate, r.s)
	var after: float = track.gap(gate, here.s)
	r.s = here.s
	if not (before < 0.0 and after >= 0.0 and after - before < CP_WINDOW and absf(here.lateral) < CP_HALF_WIDTH and absf(pos.y - track.at(here.s).y) < 8.0):
		return ""
	var event := "gate"
	if r.next == 0:
		r.lap += 1
		if r.lap > 0:
			r.last = clock - r.lapped_at
			r.best = r.last if r.best <= 0.0 else minf(r.best, r.last)
			r.lapped_at = clock
			event = "lap"
			if r.lap >= laps:
				r.finish = clock
				if first_finish < 0.0:
					first_finish = clock
				event = "finish"
			elif r.lap == laps - 1:
				event = "final"
	r.next = (r.next + 1) % gates.size()
	return event

# Metres of the race really covered: never more than the next gate allows, so cutting gains nothing.
func progress(id: int) -> float:
	var r: Dictionary = racers[id]
	var prev := (int(r.next) - 1 + gates.size()) % gates.size()
	var lo: float = gates[prev]
	var span: float = fposmod(gates[r.next] - lo, track.length)
	var into: float = clampf(track.gap(lo, r.s), 0.0, span)
	var lap: int = r.lap
	return lap * track.length + lo + into

# Ids, first place first.
func standings() -> Array:
	var order: Array = racers.keys()
	order.sort_custom(func(a, b):
		var x: Dictionary = racers[a]
		var y: Dictionary = racers[b]
		if (x.finish >= 0.0) != (y.finish >= 0.0):
			return x.finish >= 0.0
		if x.finish >= 0.0:
			return x.finish < y.finish
		var p := progress(a)
		var q := progress(b)
		return a < b if is_equal_approx(p, q) else p > q)
	return order

func place(id: int) -> int:
	return standings().find(id) + 1

# Where a recovered car goes: the last gate it really took (the grid before the first).
func recover_s(id: int) -> float:
	var r: Dictionary = racers[id]
	if r.lap < 0 and r.next == 0:
		return track.length - 30.0
	return gates[(int(r.next) - 1 + gates.size()) % gates.size()] + 4.0

# Puts a racer back at its recovery point without giving it any progress.
func recovered(id: int) -> void:
	racers[id].s = recover_s(id)

func over(clock: float) -> bool:
	var waiting := false
	for r in racers.values():
		if r.finish < 0.0 and not r.out:
			waiting = true
	return not waiting or (first_finish >= 0.0 and clock - first_finish > FINISH_GRACE)

static func time_text(seconds: float) -> String:
	if seconds <= 0.0:
		return "--:--.--"
	return "%d:%05.2f" % [int(seconds / 60.0), fmod(seconds, 60.0)]
