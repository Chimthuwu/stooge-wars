extends SceneTree
# Strict: how the car and the bike handle, measured through drive() on the fixed physics step.
#   godot --headless --path . --script res://tools/handling_check.gd
# A flat test floor of its own, so no map's furniture gets in the way. It proves the numbers
# (spin, drift angle, momentum, flips, landing); it cannot say whether it feels good.

const Vehicles := preload("res://arena_vehicles.gd")

var manager
var car
var bike
var passed := 0
var failed := 0

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("CHECK PASS ", what)
	else:
		failed += 1
		print("CHECK FAIL ", what)

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	root.add_child(body)
	return body

func _initialize() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(3000, 1, 3000))
	manager = Vehicles.new()
	root.add_child(manager)
	manager.setup(null, {"vehicle_spawns": [{"kind": "car", "pos": Vector3.ZERO}, {"kind": "bike", "pos": Vector3(12, 0, 0)}]})
	car = manager.by_id(0)
	bike = manager.by_id(1)
	_run.call_deferred()

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func seconds(s: float) -> int:
	return int(s * Engine.physics_ticks_per_second)

# Puts a vehicle somewhere, heading -Z at a speed.
func place(v, at: Vector3, speed: float) -> void:
	v.revive(Transform3D(Basis.IDENTITY, at))
	v.velocity = Vector3(0, 0, -speed)

# Holds the controls for a time. `watch` is called every tick.
func hold(v, s: float, steer: float, throttle: float, brake := false, lift := false, trick := false, altitude := 1.0, watch := Callable()) -> void:
	for i in seconds(s):
		v.drive(1.0 / Engine.physics_ticks_per_second, Vector2(steer, -throttle), false, brake, lift, altitude, trick)
		await physics_frame
		if watch.is_valid():
			watch.call()

func flat_speed(v) -> float:
	return Vector2(v.velocity.x, v.velocity.z).length()

# Degrees between where it points and where it is going.
func slip(v) -> float:
	var nose: Vector3 = -v.global_transform.basis.z
	return rad_to_deg(Vector2(v.velocity.x, v.velocity.z).angle_to(Vector2(nose.x, nose.z)))

func nose_of(v) -> float:
	var nose: Vector3 = -v.global_transform.basis.z
	return atan2(nose.x, nose.z)

func way_of(v) -> float:
	return atan2(v.velocity.x, v.velocity.z)

# Adds up how far the nose and the path turn, and the worst change in one tick.
func track(v) -> Dictionary:
	var got := {"nose": 0.0, "path": 0.0, "slip_jump": 0.0, "speed_jump": 0.0, "least": 999.0, "most": 0.0, "up": 1.0,
		"last_nose": nose_of(v), "last_way": way_of(v), "last_slip": slip(v), "last_speed": flat_speed(v)}
	got["watch"] = func():
		got.nose += rad_to_deg(wrapf(nose_of(v) - got.last_nose, -PI, PI))
		got.last_nose = nose_of(v)
		if flat_speed(v) > 5.0:
			got.path += rad_to_deg(wrapf(way_of(v) - got.last_way, -PI, PI))
			got.last_way = way_of(v)
			got.slip_jump = maxf(got.slip_jump, absf(wrapf(deg_to_rad(slip(v) - got.last_slip), -PI, PI)) * 180.0 / PI)
		got.last_slip = slip(v)
		got.speed_jump = maxf(got.speed_jump, absf(flat_speed(v) - got.last_speed))
		got.last_speed = flat_speed(v)
		got.least = minf(got.least, absf(slip(v)))
		got.most = maxf(got.most, absf(slip(v)))
		got.up = minf(got.up, v.global_transform.basis.y.dot(Vector3.UP))
	return got

# The handbrake as a driving control, on the ground. Positive steer is a right turn.
func _ground(v, label: String) -> void:
	var floor_at := Vector3(0, v.spec.ride, 700)

	place(v, floor_at, 24.0)
	await ticks(5)
	var t := track(v)
	await hold(v, 0.6, 1.0, 0.0, true, false, false, 1.0, t.watch)
	var after := flat_speed(v)
	await hold(v, 2.0, 0.0, 1.0, false, false, false, 1.0, t.watch)
	check(absf(t.nose) > 65.0 and absf(t.nose) < 120.0 and absf(t.path) > 65.0 and absf(t.path) < 120.0,
		"%s: a tap of handbrake turns a right angle (nose %.0f, path %.0f deg)" % [label, t.nose, t.path])
	check(after > 24.0 * 0.6 and absf(slip(v)) < 8.0, "%s: keeps its speed through it and straightens (%.0f m/s, %.0f deg)" % [label, after, slip(v)])
	check(t.slip_jump < 7.0 and t.speed_jump < 1.5, "%s: with no snap on release (%.1f deg, %.1f m/s in a tick)" % [label, t.slip_jump, t.speed_jump])

	place(v, floor_at, 24.0)
	await ticks(5)
	t = track(v)
	await hold(v, 1.6, 1.0, 0.0, true, false, false, 1.0, t.watch)
	await hold(v, 0.6, 0.0, 0.0, false, false, false, 1.0, t.watch)
	check(absf(t.nose) > 150.0 and absf(t.nose) < 230.0 and absf(t.path) < 80.0 and t.up > 0.95,
		"%s: held with no throttle it swings right round, still travelling (nose %.0f, path %.0f deg)" % [label, t.nose, t.path])

	place(v, floor_at, 26.0)
	await ticks(5)
	await hold(v, 0.5, 1.0, 1.0, true)
	t = track(v)
	await hold(v, 4.0, 1.0, 1.0, false, false, false, 1.0, t.watch)
	check(v.sliding and t.least > 20.0 and t.most < 75.0, "%s: the throttle holds a drift after the handbrake is let go (%.0f to %.0f deg)" % [label, t.least, t.most])
	check(absf(t.path) > 180.0 and flat_speed(v) > 18.0 and t.up > 0.95, "%s: going round a corner and keeping up speed (%.0f deg, %.0f m/s)" % [label, t.path, flat_speed(v)])
	var side := slip(v)
	await hold(v, 1.2, -1.0, 1.0)
	check(slip(v) * side < 0.0 and absf(slip(v)) > 20.0, "%s: opposite lock flicks it into the other half of an S (%.0f -> %.0f deg)" % [label, side, slip(v)])
	t = track(v)
	await hold(v, 1.5, 0.0, 1.0, false, false, false, 1.0, t.watch)
	check(absf(slip(v)) < 8.0 and not v.sliding, "%s: centring the wheel recovers from it (%.0f deg)" % [label, slip(v)])
	check(t.slip_jump < 7.0, "%s: and it comes back into line gradually (%.1f deg in a tick)" % [label, t.slip_jump])

	place(v, floor_at, 0.0)
	await ticks(10)
	var start: Vector3 = v.global_position
	t = track(v)
	var far := {"d": 0.0}
	var around := func():
		t.watch.call()
		far.d = maxf(far.d, Vector2(v.global_position.x - start.x, v.global_position.z - start.z).length())
	await hold(v, 3.0, 1.0, 1.0, true, false, false, 1.0, around)
	check(absf(t.nose) > 360.0 and far.d < 14.0 and t.up > 0.95, "%s: handbrake, throttle and lock makes a donut on the spot (%.0f deg within %.1f m)" % [label, t.nose, far.d])

	for speed in [12.0, 24.0, 40.0]:
		place(v, floor_at, speed)
		await ticks(5)
		t = track(v)
		await hold(v, 0.4, 1.0, 1.0, true, false, false, 1.0, t.watch)
		await hold(v, 1.8, 0.0, 1.0, false, false, false, 1.0, t.watch)
		check(t.most > 20.0 and t.most < 100.0 and absf(slip(v)) < 8.0 and t.up > 0.95 and flat_speed(v) > speed * 0.7,
			"%s: a flick of the handbrake at %.0f m/s (%.0f deg, out at %.0f m/s)" % [label, speed, t.most, flat_speed(v)])

	place(v, floor_at, 30.0)
	await ticks(5)
	t = track(v)
	await hold(v, 0.8, 0.0, -1.0, false, false, false, 1.0, t.watch)
	check(t.most < 2.0 and not v.sliding and flat_speed(v) < 12.0, "%s: the brake pedal still stops it straight (%.0f m/s, %.1f deg)" % [label, flat_speed(v), t.most])
	place(v, floor_at, 20.0)
	await ticks(5)
	t = track(v)
	await hold(v, 1.5, 0.6, 1.0, false, false, false, 1.0, t.watch)
	check(t.most < 20.0 and not v.sliding and v.slip_amount < 0.2, "%s: ordinary cornering does not slide or smoke (%.0f deg)" % [label, t.most])

	# A good long drift pays out as a push once it is straight.
	place(v, floor_at, 26.0)
	await ticks(5)
	await hold(v, 2.0, 1.0, 1.0, true)
	var charged: float = v.drift_charge
	t = track(v)
	var paid := {"any": false}
	var pay := func():
		t.watch.call()
		paid.any = paid.any or v._surge > 0.0
	await hold(v, 1.5, 0.0, 1.0, false, false, false, 1.0, pay)
	check(charged > 0.6 and paid.any and v.drift_charge == 0.0 and t.speed_jump < 1.5,
		"%s: a held drift pays out as a smooth push (%.1f s charged, %.1f m/s in a tick)" % [label, charged, t.speed_jump])

func _run() -> void:
	await ticks(30)
	for v in [car, bike]:
		var label: String = v.kind
		# RMB, then Space, then let go, then land and drive on.
		place(v, Vector3(0, v.spec.ride, 400), 30.0)
		await hold(v, 1.0, 0.0, 1.0, false, true)
		check(v.flying and v.global_position.y > 3.0, "%s: RMB lifts it off (%.1f m)" % [label, v.global_position.y])
		var entry := flat_speed(v)
		var seen := {"yaw": 0.0, "slip": 0.0}
		var watch := func():
			seen.yaw = maxf(seen.yaw, absf(v.yaw_rate))
			seen.slip = maxf(seen.slip, absf(slip(v)))
		await hold(v, 1.6, 1.0, 1.0, true, true, false, 1.0, watch)
		check(v.drifting and v.flying, "%s: Space in flight drifts" % label)
		check(seen.yaw < 4.0, "%s: the nose never whips round faster than 4 rad/s (%.1f)" % [label, seen.yaw])
		check(absf(slip(v)) > 25.0 and seen.slip < 80.0, "%s: it holds a drift angle without spinning out (%.0f, most %.0f deg)" % [label, absf(slip(v)), seen.slip])
		check(flat_speed(v) > entry * 0.85, "%s: the drift keeps its momentum (%.0f -> %.0f m/s)" % [label, entry, flat_speed(v)])
		var held := slip(v)
		await hold(v, 0.8, 0.0, 1.0, true, true)
		check(slip(v) * held > 0.0 and absf(slip(v)) > absf(held) * 0.6, "%s: with the stick centred the angle is sustained (%.0f -> %.0f deg)" % [label, held, slip(v)])
		await hold(v, 1.2, -1.0, 1.0, true, true)
		check(slip(v) * held < 0.0, "%s: opposite lock swings the drift the other way (%.0f deg)" % [label, slip(v)])
		# Let go: it comes back gradually.
		var before := slip(v)
		var worst := {"jump": 0.0, "last": before}
		var smooth := func():
			worst.jump = maxf(worst.jump, absf(slip(v) - worst.last))
			worst.last = slip(v)
		await hold(v, 2.0, 0.0, 1.0, false, true, false, 1.0, smooth)
		check(absf(slip(v)) < 8.0, "%s: released, it flies straight again (%.0f -> %.0f deg)" % [label, before, slip(v)])
		check(worst.jump < 4.0, "%s: and never snaps into line (most %.1f deg in a tick)" % [label, worst.jump])
		# Land out of a drift and carry on.
		await hold(v, 0.8, 0.8, 1.0, true, true)
		var falling := flat_speed(v)
		var steep := {"up": 1.0}
		var tilt := func(): steep.up = minf(steep.up, v.global_transform.basis.y.dot(Vector3.UP))
		for i in 8:
			if v.grounded and not v.flying:
				break
			await hold(v, 0.5, 0.0, 1.0, false, false, false, 1.0, tilt)
		await hold(v, 0.6, 0.0, 1.0, false, false, false, 1.0, tilt)
		check(v.grounded and not v.tumbling and steep.up > 0.9, "%s: lands a drift on its feet (most tilt %.2f)" % [label, steep.up])
		check(flat_speed(v) > falling * 0.75 and absf(slip(v)) < 12.0, "%s: and drives on (%.0f of %.0f m/s, %.0f deg)" % [label, flat_speed(v), falling, slip(v)])

		# Crouch held as the ground handbrake, then a bump: no flip.
		place(v, Vector3(0, v.spec.ride, 400), 25.0)
		await hold(v, 0.5, 0.5, 1.0, true, false, true)
		v.velocity.y = 8.0
		v.global_position.y += 3.5
		await hold(v, 0.8, 0.5, 1.0, false, false, true)
		check(not v.tumbling, "%s: crouch held from the ground over a bump does not flip it" % label)
		# A fresh press well off the ground still does the trick.
		place(v, Vector3(0, 30, 400), 25.0)
		await hold(v, 0.5, 0.0, 1.0)
		await hold(v, 0.2, 0.0, 1.0, false, false, true)
		check(v.tumbling, "%s: crouch pressed in mid-air still flips" % label)

		# The stabilising must not take the stunts or the ground drift away.
		for trick in [["a barrel roll", 1.0, 0.0], ["a front flip", 0.0, 1.0]]:
			place(v, Vector3(0, 30, 400), 25.0)
			var landed: int = v.flips_landed
			await hold(v, 0.4, 0.0, 0.0)
			await hold(v, 1.0, trick[1], trick[2], false, false, true)
			await hold(v, 3.0, 0.0, 1.0)
			check(v.flips_landed > landed, "%s: %s can be thrown and landed" % [label, trick[0]])
		place(v, Vector3(0, v.spec.ride, 400), 30.0)
		await hold(v, 0.45, 1.0, 1.0, true)
		check(absf(slip(v)) > 25.0, "%s: the ground handbrake breaks into a drift inside half a second (%.0f deg)" % [label, absf(slip(v))])
		await hold(v, 1.5, 0.0, 1.0)
		check(absf(slip(v)) < 8.0, "%s: and grips up again when let go (%.0f deg)" % [label, absf(slip(v))])

		# Full lock at top speed stays on its feet and under control.
		place(v, Vector3(0, v.spec.ride, 700), float(v.spec.top))
		var turn := {"yaw": 0.0, "up": 1.0}
		var corner := func():
			turn.yaw = maxf(turn.yaw, absf(v.yaw_rate))
			turn.up = minf(turn.up, v.global_transform.basis.y.dot(Vector3.UP))
		await hold(v, 1.5, 1.0, 1.0, false, false, false, 1.0, corner)
		check(turn.up > 0.95 and turn.yaw < 1.9 and not v.tumbling, "%s: full lock at speed is stable (%.2f rad/s)" % [label, turn.yaw])
		for i in 6:
			await hold(v, 0.25, 1.0 if i % 2 else -1.0, 1.0, i % 3 == 0)
		check(not v.tumbling and v.global_transform.basis.y.dot(Vector3.UP) > 0.95, "%s: stays upright through fast weaving with the handbrake" % label)

		# A kerb under one side.
		place(v, Vector3(40, v.spec.ride, 0), 14.0)
		var kerb := _box(Vector3(40 + 0.9, 0.1, -12), Vector3(1.6, 0.2, 6))
		var lean := {"up": 1.0}
		var over := func(): lean.up = minf(lean.up, v.global_transform.basis.y.dot(Vector3.UP))
		await hold(v, 1.8, 0.0, 0.6, false, false, false, 1.0, over)
		check(lean.up > (0.975 if label == "bike" else 0.96) and not v.tumbling, "%s: a kerb under one side barely tips it (%.1f deg)" % [label, rad_to_deg(acos(clampf(lean.up, -1, 1)))])
		kerb.free()

		await _ground(v, label)

	print("RESULT handling_check passed=%d failed=%d" % [passed, failed])
	if OS.get_environment("FORCE_FAIL") == "1":
		failed += 1
	quit(1 if failed > 0 or passed == 0 else 0)
