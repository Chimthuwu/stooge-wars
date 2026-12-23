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

	print("RESULT handling_check passed=%d failed=%d" % [passed, failed])
	if OS.get_environment("FORCE_FAIL") == "1":
		failed += 1
	quit(1 if failed > 0 or passed == 0 else 0)
