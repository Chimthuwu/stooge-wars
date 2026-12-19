extends SceneTree
# Commuters must board, ride and alight without ever teleporting back onto the
# platform (the vanish-and-respawn bug). Pure schedule check: no scene needed.

const TOL := 0.15         # metres a visible person may move in one step
const STEP := 0.05        # seconds per sample
const END_T := 130.0      # covers five full 24 s services plus change

var transit_s: GDScript = preload("res://transit.gd")
var civilians_s: GDScript = preload("res://civilians.gd")
var train: Node3D
var people: Array = []    # {station, number, a, b, prev_at, prev_visible, near_b}
var fails: Array = []
var checks := 0
var rode := [false, false]
var alit := [false, false]

func _initialize() -> void:
	train = transit_s.new()
	train.stops = [-100.0, 100.0]
	for s in 2:
		var x: float = train.stops[s]
		for k in 7:
			var a := Vector3(x - 8.0 + k * 2.6, -16.0, -8.0)
			var b := Vector3(x + (-5.0 if k < 4 else 5.0), -16.0, -13.4)
			people.append({"station": s, "number": 40 + k, "a": a, "b": b,
				"prev_at": Vector3.INF, "prev_visible": false, "near_b": false})

func _process(_delta: float) -> bool:
	var t := 0.0
	while t < END_T:
		t += STEP
		var now: Dictionary = train.state(t)
		for p in people:
			var pose: Dictionary = civilians_s._commute_pose(now, p.a, p.b, p.station, p.number, train.stops)
			var at: Vector3 = pose.at
			var vis: bool = pose.visible
			if p.prev_at == Vector3.INF:      # prime: no history to check against
				p.prev_at = at
				p.prev_visible = vis
				continue
			checks += 1
			# Seen people move like walkers, never teleport.
			if vis and p.prev_visible and at.distance_to(p.prev_at) > TOL:
				_fail(p, t, "visible teleport %.2f m" % at.distance_to(p.prev_at))
			# Nobody reappears while the train is out in the tunnel.
			if vis and not p.prev_visible and now.station == -1 and now.open <= 0.0:
				_fail(p, t, "reappeared while the train was away")
			# The reported bug: vanished while the doors stood open.
			if p.station == now.station and now.open > 0.9 and now.waited > 5.0 \
					and absf(at.x - now.x) < 10.0 and not vis:
				_fail(p, t, "vanished from an open carriage")
			# A hidden rider travels with the carriage, not in the tunnel.
			if not vis and now.station == -1 \
					and absf(at.x - (now.x + p.b.x - train.stops[p.station])) > TOL:
				_fail(p, t, "rider left behind by the train")
			# The alternation really boards and really alights.
			var mine: bool = now.station == p.station
			if vis and mine and at.distance_to(p.b) < 0.25:
				p.near_b = true
				if now.waited > 5.0:
					rode[p.station] = true
			if vis and mine and at.distance_to(p.a) < 0.25 and now.waited > 5.0 and p.near_b:
				alit[p.station] = true
				p.near_b = false
			if not mine:
				p.near_b = p.near_b and vis   # aboard elsewhere: still counts
			p.prev_at = at
			p.prev_visible = vis
	for s in 2:
		if not rode[s]:
			fails.append("station %d: nobody ever stood aboard" % s)
		if not alit[s]:
			fails.append("station %d: nobody ever alighted" % s)
	if fails.is_empty():
		print("PASS commute_check: %d samples, board + ride + alight verified on both stations" % checks)
		train.free()
		quit(0)
	else:
		for f in fails.slice(0, 8):
			print("FAIL commute_check: " + f)
		train.free()
		quit(1)
	return true

func _fail(p: Dictionary, t: float, what: String) -> void:
	var key := "s%d #%d @%.1f %s" % [p.station, p.number, t, what]
	if not fails.has(key):
		fails.append(key)
