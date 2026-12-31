extends Node3D
# A passenger train you can actually ride: a rigid consist of walk-through carriages on a straight line
# along X, running back and forth between two turnarounds and stopping at each station on the way.
#
# Where it is, how fast, and whether its doors are open is a pure function of the match clock
# (state()), so every machine in a room runs the same train and nothing is sent. Each machine carries
# the bodies it owns (you, and the bots it runs), the way transit.gd does, because the player ignores
# moving floors. The train is one AnimatableBody3D: collision is real, doors included.
#
# Cosmetic and cabin details come from rail/car.gd. Platforms, signs and the rails come from
# rail/station.gd. A line's numbers live in rail/lines.gd.

const Car := preload("res://rail/car.gd")
const Sound := preload("res://rail/sound.gd")
const Seating := preload("res://rail/seating.gd")
const Builder := preload("res://arena_builder.gd")

const CAR_LEN := Car.LENGTH
const GAP := Car.GAP
const WIDTH := Car.WIDTH
const HEIGHT := Car.HEIGHT
const SIT_REACH := 1.7

var game
var cfg: Dictionary
var body: AnimatableBody3D
var cars := 3
var stops: Array = []            # {x, name, side (+1, -1 or 0 for both), jp}
var turn := [0.0, 0.0]           # where it reverses (x min, x max)
var floor_y := 0.0
var track_z := 0.0
var vmax := 28.0
var accel := 2.6
var dwell := 20.0
var hold := 5.0
var segments: Array = []         # the timetable, one cycle
var period := 1.0
var length := 0.0                # whole consist, nose to nose

var seats: Array = []            # {pos: Vector3 (local), yaw: float, who: int}
var doors: Array = []            # {car, x, side, leaves: [{shape, mesh, base}]}
var boards: Array = []           # Label3D lists the station files register: {label, stop, kind}
var dest_labels: Array = []      # destination displays inside
var clock_override := -1.0
var far_off := false
var far_turn := 0
var last_x := 0.0
var _open_shown := -1.0
var _side_shown := 0
var _phase_shown := ""
var _board_second := -1
var _motor: AudioStreamPlayer3D
var _track: AudioStreamPlayer3D
var _chime: AudioStreamPlayer3D
var _squeal: AudioStreamPlayer3D
var _chime_flags := {}  # one-shots already played, by cycle and stop
var seating                      # rail/seating.gd: the local player's seat
var seated: int:
	get:
		return seating.seated if seating != null else -1
var _seat_hint := ""
var aboard_flag := false
var last_message := ""
var station_info := {}

func setup(game_ref, config: Dictionary) -> void:
	game = game_ref
	cfg = config
	cars = int(cfg.get("cars", 3))
	stops = cfg.stops
	turn = cfg.turn
	floor_y = float(cfg.y)
	track_z = float(cfg.z)
	vmax = float(cfg.get("vmax", 28.0))
	accel = float(cfg.get("accel", 2.6))
	dwell = float(cfg.get("dwell", 20.0))
	hold = float(cfg.get("hold", 5.0))
	length = cars * CAR_LEN + (cars - 1) * GAP
	_timetable()
	body = AnimatableBody3D.new()
	body.name = "Train"
	body.collision_layer = 3
	body.collision_mask = 0
	body.sync_to_physics = false
	add_child(body)
	Car.build(self, cfg.get("style", {}))
	_audio()
	seating = Seating.new()
	seating.attach(game, body, seats, Callable(self, "is_aboard"))
	body.add_child(seating)
	var now := state(_clock())
	body.position = Vector3(now.x, height(now.x), track_z)
	last_x = now.x

# The floor's height at x. A line may change level once: cfg.rise = [[x, y], [x, y]].
func height(x: float) -> float:
	if not cfg.has("rise"): return floor_y
	var from: Array = cfg.rise[0]
	var to: Array = cfg.rise[1]
	return lerpf(from[1], to[1], smoothstep(from[0], to[0], x))

# ------------------------------------------------------------------ the timetable

# Points the train visits in order, out and back. At each it rests: a station for `dwell` seconds, a
# turnaround for `hold`. Between two points it speeds up, cruises and brakes as one smooth leg.
func _timetable() -> void:
	var points: Array = [{"x": float(turn[0]), "stop": -1, "rest": hold}]
	var ordered := stops.duplicate()
	ordered.sort_custom(func(a, b): return a.x < b.x)
	stops = ordered
	for i in stops.size():
		points.append({"x": float(stops[i].x), "stop": i, "rest": dwell})
	points.append({"x": float(turn[1]), "stop": -1, "rest": hold})
	var back := points.duplicate()
	back.reverse()
	var run: Array = points.duplicate()
	run.append_array(back.slice(1, back.size() - 1))      # the turnarounds are not repeated
	segments.clear()
	var t := 0.0
	for i in run.size():
		var here: Dictionary = run[i]
		var there: Dictionary = run[(i + 1) % run.size()]
		var rest: float = here.rest
		segments.append({"kind": "rest", "t0": t, "t1": t + rest, "x": here.x, "stop": here.stop, "dir": (1.0 if there.x >= here.x else -1.0)})
		t += rest
		var d: float = absf(there.x - here.x)
		var leg := _leg(d)
		segments.append({"kind": "leg", "t0": t, "t1": t + leg.time, "from": here.x, "to": there.x, "d": d, "v": leg.peak, "ta": leg.ta, "stop": there.stop})
		t += leg.time
	period = t

func _leg(d: float) -> Dictionary:
	var ramp := vmax * vmax / accel
	if d >= ramp:
		return {"time": d / vmax + vmax / accel, "peak": vmax, "ta": vmax / accel}
	var peak := sqrt(d * accel)
	return {"time": 2.0 * peak / accel, "peak": peak, "ta": peak / accel}

func _clock() -> float:
	if clock_override >= 0.0:
		return clock_override
	return game.mp.match_clock if game != null else 0.0

# {x, v (signed), stop (index while resting at a station, else -1), at (-1 or turnaround), u (seconds
#  into the rest), open (0..1), side, braking, next (index of the stop it is heading for, or -1)}
func state(t: float) -> Dictionary:
	var u := fposmod(t, period)
	for seg in segments:
		if u >= seg.t1:
			continue
		if seg.kind == "rest":
			var into: float = u - seg.t0
			var open := 0.0
			var side := 0
			if seg.stop >= 0:
				var rise := clampf((into - 1.2) / 1.0, 0.0, 1.0)
				var fall := clampf((dwell - 3.2 - into) / 1.0, 0.0, 1.0)
				open = minf(rise, fall)
				side = int(stops[seg.stop].side)
			return {"x": seg.x, "v": 0.0, "stop": seg.stop, "u": into, "open": open, "side": side, "braking": false, "next": -1, "rest": true, "len": seg.t1 - seg.t0}
		var k: float = u - seg.t0
		var s := 0.0
		var v := 0.0
		var ta: float = seg.ta
		var cruise: float = seg.d - 2.0 * (0.5 * accel * ta * ta)
		var cruise_t: float = maxf(cruise, 0.0) / maxf(seg.v, 0.001)
		var total: float = seg.t1 - seg.t0
		if k < ta:
			s = 0.5 * accel * k * k
			v = accel * k
		elif k < ta + cruise_t:
			s = 0.5 * accel * ta * ta + seg.v * (k - ta)
			v = seg.v
		else:
			var left := maxf(total - k, 0.0)
			s = seg.d - 0.5 * accel * left * left
			v = accel * left
		var dir := signf(seg.to - seg.from)
		return {"x": seg.from + dir * s, "v": dir * v, "stop": -1, "u": 0.0, "open": 0.0, "side": 0, "braking": k >= ta + cruise_t, "next": seg.stop, "rest": false, "len": total, "k": k, "to": seg.to}
	return {"x": float(turn[0]), "v": 0.0, "stop": -1, "u": 0.0, "open": 0.0, "side": 0, "braking": false, "next": -1, "rest": true, "len": 1.0}

# Seconds until the train next stands at `stop` with doors about to open (0 while it is in).
func eta(t: float, stop: int) -> float:
	var u := fposmod(t, period)
	var best := period
	for seg in segments:
		if seg.kind == "rest" and seg.stop == stop:
			var wait := fposmod(seg.t0 - u, period)
			if u >= seg.t0 and u < seg.t1 - 3.0:
				return 0.0
			best = minf(best, wait)
	return best

# Which way it leaves `stop` next: +1 (towards larger x) or -1.
func heading_after(t: float, stop: int) -> float:
	var u := fposmod(t, period)
	var best := period
	var dir := 1.0
	for seg in segments:
		if seg.kind == "rest" and seg.stop == stop:
			var wait := fposmod(seg.t0 - u, period)
			if (u >= seg.t0 and u < seg.t1) or wait < best:
				best = 0.0 if (u >= seg.t0 and u < seg.t1) else wait
				dir = seg.dir
	return dir

# ------------------------------------------------------------------ running

func _physics_process(delta: float) -> void:
	if body == null or game == null:
		return
	# Where a train is comes from the clock, so one that nobody is near can miss steps and lose nothing.
	far_turn += 1
	if far_off and far_turn % 6 != 0 and clock_override < 0.0:
		return
	var now := state(_clock())
	far_off = _nobody_near(now.x)
	var step: float = now.x - body.position.x
	var lift := height(now.x) - body.position.y
	if cfg.has("rise"):      # on the slope the whole train leans with it, and everyone aboard goes where their bit of floor goes
		var was: Transform3D = body.global_transform
		var lean := atan2(height(now.x + 16.0) - height(now.x - 16.0), 32.0)
		body.transform = Transform3D(Basis(Vector3.BACK, lean), Vector3(now.x, body.position.y + lift, body.position.z))
		var moved: Transform3D = body.global_transform * was.affine_inverse()
		if not moved.is_equal_approx(Transform3D()): _carry(step, _seated_body(), lift, moved, was)
	else:
		_carry(step, _seated_body(), lift)
		body.position.x = now.x
		body.position.y += lift
	last_x = now.x
	_doors(now)
	_sounds(now)
	_displays(now)
	_clear_thresholds(now)

const NOTICED := 260.0
func _nobody_near(x: float) -> bool:
	var at: Vector3 = body.get_parent().global_transform * Vector3(x, body.position.y, body.position.z)
	var eye := get_viewport().get_camera_3d()
	if eye and eye.global_position.distance_squared_to(at) < NOTICED * NOTICED: return false
	for id in game.mp.fighters():
		var who = game.mp.body_of(id)
		if who and who.global_position.distance_squared_to(at) < NOTICED * NOTICED: return false
	return true

# The bodies this machine moves: you and the bots it runs.
func _local_bodies() -> Array:
	var out: Array = []
	if game.player != null and is_instance_valid(game.player):
		out.append(game.player)
	if game.mp != null:
		for id in game.mp.bots:
			var bot = game.mp.bots[id]
			if is_instance_valid(bot) and bot.get("bot") != null and is_instance_valid(bot.bot):
				out.append(bot.bot)
	return out

func _seated_body():
	return game.player if seated >= 0 else null

func inside(point: Vector3, margin := 0.0) -> bool:
	var local: Vector3 = body.to_local(point)
	return absf(local.x) < length * 0.5 + margin and absf(local.z) < WIDTH * 0.5 + margin * 0.3 and local.y > -0.35 and local.y < HEIGHT + 0.2

func _carry(step: float, skip, lift := 0.0, moved = null, was = null) -> void:
	if step == 0.0 and lift == 0.0:
		return
	var any := false
	for b in _local_bodies():
		if not is_instance_valid(b) or b == skip:
			continue
		if moved != null:
			var spot: Vector3 = (was as Transform3D).affine_inverse() * b.global_position
			if absf(spot.x) < length * 0.5 and absf(spot.z) < WIDTH * 0.5 and spot.y > -0.35 and spot.y < HEIGHT + 0.2:
				b.global_position = (moved as Transform3D) * b.global_position
				any = true
		elif inside(b.global_position, 0.0):
			b.global_position += global_basis.x * step + Vector3.UP * lift      # a line may lie any way round
			any = true
	aboard_flag = any or seated >= 0

func is_aboard(point: Vector3) -> bool:
	return body != null and inside(point, 0.0)

# ------------------------------------------------------------------ doors

func _doors(now: Dictionary) -> void:
	var open: float = now.open
	var side: int = now.side
	if is_equal_approx(open, _open_shown) and side == _side_shown:
		return
	_open_shown = open
	_side_shown = side
	for door in doors:
		var f := 0.0
		if now.stop >= 0 and (side == 0 or int(door.side) == side):
			f = open
		for leaf in door.leaves:
			var shift: float = leaf.dir * Car.DOOR_TRAVEL * f
			leaf.shape.position.x = leaf.x + shift
			leaf.mesh.position.x = leaf.x + shift
			leaf.shape.disabled = f > 0.97

# Something stood in a door opening as it closes is put out onto the platform.
func _clear_thresholds(now: Dictionary) -> void:
	if now.open > 0.55 or now.stop < 0 or now.u < 3.0:
		return
	var side: float = float(now.side)
	if side == 0.0:
		return
	for b in _local_bodies():
		if not is_instance_valid(b) or b == _seated_body():
			continue
		var local: Vector3 = body.to_local(b.global_position)
		if local.y < -0.3 or local.y > HEIGHT:
			continue
		if absf(local.z - side * (WIDTH * 0.5)) < 0.55:
			for door in doors:
				if int(door.side) == int(side) and absf(local.x - door.x) < Car.DOOR_WIDTH * 0.5 + 0.35:
					b.global_position = body.to_global(Vector3(local.x, local.y, side * (WIDTH * 0.5 + 0.6)))
					break

# ------------------------------------------------------------------ sound and announcements

func _audio() -> void:
	_motor = _player(Sound.motor(), -12.0, 55.0)
	_track = _player(Sound.clatter(), -16.0, 60.0)
	_chime = _player(Sound.chime(), -4.0, 70.0)
	_squeal = _player(Sound.squeal(), -10.0, 70.0)
	for p in [_motor, _track]:
		p.play()

func _player(stream: AudioStream, volume: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume
	p.unit_size = 12.0
	p.max_distance = reach
	p.bus = "SFX"
	body.add_child(p)
	return p

func _sounds(now: Dictionary) -> void:
	var speed := absf(now.v)
	var f := clampf(speed / vmax, 0.0, 1.0)
	_motor.pitch_scale = 0.55 + f * 1.35
	_motor.volume_db = -34.0 + f * 24.0 if speed > 0.2 else -60.0
	_track.pitch_scale = 0.45 + f * 1.05
	_track.volume_db = -42.0 + f * 28.0 if speed > 0.2 else -60.0
	var cycle := int(floor(_clock() / period))
	if now.rest and now.stop >= 0:
		var phase := "%d:%d" % [cycle, now.stop]
		if now.u > 0.9 and now.u < 2.5 and not _chime_flags.has("open" + phase):
			_chime_flags["open" + phase] = true
			_chime.stream = Sound.chime()
			_chime.play()
		if now.u > dwell - 3.6 and not _chime_flags.has("close" + phase):
			_chime_flags["close" + phase] = true
			_chime.stream = Sound.chime(true)
			_chime.play()
			_announce("DOORS CLOSING  •  STAND CLEAR", 2.4)
		if _phase_shown != "stop" + phase:
			_phase_shown = "stop" + phase
			_announce("%s  •  MIND THE GAP" % stops[now.stop].name, 3.0)
	elif not now.rest and now.next >= 0:
		if now.braking and speed > 3.0 and _phase_shown != "app%d:%d" % [cycle, now.next]:
			_phase_shown = "app%d:%d" % [cycle, now.next]
			_announce("APPROACHING  %s" % stops[now.next].name, 3.0)
			_chime.stream = Sound.jingle()
			_chime.play()
			_squeal.play()
		elif not now.braking and now.get("k", 0.0) < 1.0 and _phase_shown != "next%d:%d" % [cycle, now.next]:
			_phase_shown = "next%d:%d" % [cycle, now.next]
			_announce("NEXT STOP  •  %s" % stops[now.next].name, 3.0)

func _announce(text: String, seconds: float) -> void:
	last_message = text
	if game == null or not is_instance_valid(game.player):
		return
	if is_aboard(game.player.global_position) and game.has_method("_feedback"):
		game._feedback(text, seconds, 1)

# ------------------------------------------------------------------ boards

func _displays(now: Dictionary) -> void:
	var second := int(floor(_clock()))
	if second == _board_second:
		return
	_board_second = second
	var t := _clock()
	var head := ""
	if now.rest and now.stop >= 0:
		head = "NOW STOPPING  %s" % stops[now.stop].name
	elif now.next >= 0:
		head = "NEXT  %s" % stops[now.next].name
	else:
		head = "NOT IN SERVICE"
	for label in dest_labels:
		label.text = head
	for board in boards:
		var label: Label3D = board.label
		if not is_instance_valid(label):
			continue
		match board.kind:
			"eta":
				var wait := eta(t, int(board.stop))
				var dir: float = heading_after(t, int(board.stop))
				var to: String = str(cfg.get("ends", ["WEST", "EAST"])[1 if dir > 0.0 else 0])
				label.text = "%s\n%s" % [("TRAIN NOW BOARDING" if wait <= 0.0 else "NEXT TRAIN  %d:%02d" % [int(wait) / 60, int(wait) % 60]), "FOR  " + to]
			"clock":
				label.text = "%02d:%02d" % [int(t / 60.0) % 24, int(t) % 60]

# ------------------------------------------------------------------ sitting (rail/seating.gd)

func sit(index: int) -> void:
	seating.sit(index)

func stand(reposition := true) -> void:
	seating.stand(reposition)
