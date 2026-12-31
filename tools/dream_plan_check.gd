extends SceneTree
# The open world's layout keeps its promises (dream/plan.gd, dream/layout.res). No nodes, no physics.
#   godot --headless --path . --script res://tools/dream_plan_check.gd
const Plan := preload("res://dream/plan.gd")
var passed := 0
var failed := 0

func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok: passed += 1
	else: failed += 1

func _initialize() -> void:
	var p := Plan.new()
	p.load_or_make()
	_check(ResourceLoader.exists(Plan.FILE) and load(Plan.FILE).get_meta("source", "") == Plan.source(), "the saved layout is up to date (else run tools/dream_layout.gd)")
	_check(p.islands.size() >= 18 and p.blocks.size() >= 40, "%d cities and islands, %d blocks" % [p.islands.size(), p.blocks.size()])
	_check(p.rail.stations.size() >= 4 and p.rail.tunnels.size() >= 2, "%d stations, %d tunnels" % [p.rail.stations.size(), p.rail.tunnels.size()])
	# Any way up is the way up.
	var up := {}
	for route in p.routes:
		if not up.has(route.from): up[route.from] = []
		up[route.from].append(route.to)
	var stuck: Array = []
	for island in p.islands:
		var seen := {island.id: true}
		var queue: Array = [island.id]
		var out := false
		while not queue.is_empty():
			for next in up.get(queue.pop_front(), []):
				if next == -1: out = true
				elif not seen.has(next):
					seen[next] = true
					queue.append(next)
		if not out: stuck.append(island.id)
	_check(stuck.is_empty(), "from every island there is a way up to the space line (stuck: %s)" % [stuck])
	_check(p.stones.size() >= 20, "%d places to wake" % p.stones.size())
	_check(p.stones.all(func(s): return p.routes.any(func(r): return r.start == s.at and r.to >= 0)), "every waking stone has a way on")
	_check(p.stones.all(func(s): return s.at.y < Plan.WALL_FROM - 100.0), "no waking stone is near the top")
	# Every step can be made: a jump gives 3.8 m of height at full gravity.
	var bad: Array = []
	for route in p.routes:
		var last := {"at": route.start, "half": route.start_half}
		for step in route.steps:
			var rise: float = step.at.y - last.at.y
			var gap: float = Vector2(step.at.x - last.at.x, step.at.z - last.at.z).length() - float(step.half) - float(last.half)
			var g := pow(1.0 / Plan.thin(last.at.y), 0.7)
			var most := {"pad": 11.6, "lift": 32.5, "knot": 11.6 * g}.get(step.kind, 2.5 * g) as float
			var far := {"knot": 21.0 * g, "pad": 6.0 * g}.get(step.kind, 6.3 * g) as float
			if rise > most or gap > far: bad.append([step.kind, snappedf(rise, 0.1), snappedf(gap, 0.1), step.at.round()])
			last = step
		if route.to >= 0:
			var gap: float = Vector2(route.goal.x - last.at.x, route.goal.z - last.at.z).length() - float(last.half)
			if gap > 6.0 or absf(route.goal.y - last.at.y) > 2.8: bad.append(["arrive", gap, route.goal.y - last.at.y])
	_check(bad.is_empty(), "every step is within a jump, a pad, a lift or a hook (%d are not: %s)" % [bad.size(), bad.slice(0, 5)])
	var bumped: Array = []
	for route in p.routes:
		for step in route.steps:
			if step.kind != "pad": continue
			for other in p.routes:
				for s in other.steps:
					if s != step and Plan._over_pad(step.foot, s.at, float(s.half)): bumped.append([route.from, step.foot.round(), s.kind])
	_check(bumped.is_empty(), "nothing hangs over a jump pad (%d do: %s)" % [bumped.size(), bumped.slice(0, 4)])
	var kinds := {}
	var crossings := 0
	for route in p.routes:
		if not route.hard: continue
		crossings += 1
		for step in route.steps: kinds[step.kind] = int(kinds.get(step.kind, 0)) + 1
	_check(crossings >= 4, "%d different climbs through the wall" % crossings)
	_check(not kinds.has("lift") and not kinds.has("pad"), "nothing in the wall lifts you")
	_check(["mover", "crumble", "phase", "ledge", "spin"].all(func(k): return kinds.get(k, 0) >= 20) and kinds.get("knot", 0) > 0, "the wall keeps changing what it asks: %s" % [kinds])
	_check(p.shafts.size() >= 6, "%d clear ways down from space" % p.shafts.size())
	_check(p.shafts.all(func(at): return p._clear_down(at, 12.0)), "nothing stands in a way down")
	var steep := 0.0
	for i in 200:
		steep = maxf(steep, absf(p.rail_frame(p.rail.total * i / 200.0).basis.x.y))
	_check(steep < 0.4, "the railway is never too steep to stand in (%.2f)" % steep)
	print("RESULT dream_plan_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)
