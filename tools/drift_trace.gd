extends SceneTree
# Diagnostic (no pass/fail): drives the car and bike through scripted handbrake manoeuvres on a
# flat floor, prints what each did and draws the paths to a PNG, so two builds can be compared.
#   godot --headless --path . --script res://tools/drift_trace.gd -- <out.png> [kind]
# Each line: how far the nose got from the path, how far the path turned, speed kept, and the
# biggest jumps between ticks (a snap shows up there).

const Vehicles := preload("res://arena_vehicles.gd")

# [name, entry speed, [[seconds, steer, throttle, handbrake], ...]]
const RUNS := [
	["90 handbrake turn", 24.0, [[0.6, 1.0, 0.0, true], [2.0, 0.0, 1.0, false]]],
	["180 handbrake turn", 24.0, [[1.6, 1.0, 0.0, true], [1.5, 0.0, 0.0, false]]],
	["powered drift", 26.0, [[0.5, 1.0, 1.0, true], [3.0, 1.0, 1.0, false]]],
	["s-bend", 28.0, [[0.45, 1.0, 1.0, true], [1.1, 1.0, 1.0, false], [1.4, -1.0, 1.0, false], [1.0, 0.0, 1.0, false]]],
	["donut", 0.0, [[2.0, 1.0, 1.0, true], [2.0, 1.0, 1.0, false]]],
	["low speed", 10.0, [[0.7, 1.0, 0.0, true], [1.0, 0.0, 1.0, false]]],
	["high speed tap", 40.0, [[0.35, 1.0, 1.0, true], [2.0, 0.0, 1.0, false]]],
]
const COLOURS := [Color(1, 0.3, 0.3), Color(0.3, 1, 0.4), Color(0.35, 0.6, 1), Color(1, 0.85, 0.2), Color(1, 0.4, 1), Color(0.3, 1, 1), Color(1, 0.6, 0.2)]

var manager
var out := "drift_trace.png"
var kind := "car"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1:
		kind = args[1]
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3000, 1, 3000)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.5, 0)
	root.add_child(body)
	manager = Vehicles.new()
	root.add_child(manager)
	manager.setup(null, {"vehicle_spawns": [{"kind": kind, "pos": Vector3.ZERO}]})
	_run.call_deferred()

func _run() -> void:
	for i in 20:
		await physics_frame
	var v = manager.by_id(0)
	var sheet := Image.create(1400, 700, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.07, 0.07, 0.09))
	var dt := 1.0 / Engine.physics_ticks_per_second
	var n := 0
	for run: Array in RUNS:
		v.revive(Transform3D(Basis.IDENTITY, Vector3(0, v.spec.ride, 500)))
		v.velocity = Vector3(0, 0, -float(run[1]))
		var origin: Vector3 = v.global_position
		var cell := Vector2(175 + (n % 4) * 350, 260 + (n / 4) * 350)
		var most := 0.0
		var turned := 0.0
		var jump_slip := 0.0
		var jump_speed := 0.0
		var last_slip := 0.0
		var last_speed: float = run[1]
		var last_way := Vector2(0, -1)
		var slide_time := 0.0
		var tick := 0
		for step: Array in run[2]:
			if tick > 0:
				print("   step ends: nose %4.0f deg, speed %4.1f, angle %4.0f" % [rad_to_deg(wrapf(v.global_rotation.y, -PI, PI)), last_speed, last_slip])
			for i in int(float(step[0]) / dt):
				v.drive(dt, Vector2(step[1], -float(step[2])), false, step[3])
				await physics_frame
				var way := Vector2(v.velocity.x, v.velocity.z)
				var nose := Vector2(-v.global_transform.basis.z.x, -v.global_transform.basis.z.z)
				var speed := way.length()
				var slip := rad_to_deg(way.angle_to(nose)) if speed > 3.0 else 0.0
				most = maxf(most, absf(slip))
				if absf(slip) > 15.0:
					slide_time += dt
				if speed > 5.0 and tick > 0:
					turned += rad_to_deg(last_way.angle_to(way))
					last_way = way.normalized()
					if absf(slip - last_slip) < 180.0 and speed > 8.0:
						jump_slip = maxf(jump_slip, absf(slip - last_slip))
				jump_speed = maxf(jump_speed, absf(speed - last_speed))
				last_slip = slip
				last_speed = speed
				var at: Vector3 = v.global_position - origin
				var p := cell + Vector2(at.x, at.z) * 2.6
				_dot(sheet, p, COLOURS[n % COLOURS.size()] if not step[3] else Color.WHITE)
				if tick % 12 == 0:
					for k in 16:
						_dot(sheet, p + nose.normalized() * k, COLOURS[n % COLOURS.size()].darkened(0.35))
				tick += 1
		print("%-20s entry %4.0f  end %4.1f m/s  most angle %4.0f deg  path turned %5.0f deg  sliding %.1f s  end angle %4.0f  jumps: angle %.1f deg, speed %.1f m/s  end nose yaw %4.0f deg" % [
			run[0], run[1], last_speed, most, turned, slide_time, last_slip, jump_slip, jump_speed,
			rad_to_deg(wrapf(v.global_rotation.y, -PI, PI))])
		n += 1
	sheet.save_png(out)
	print("RESULT drift_trace wrote ", out)
	quit(0)

func _dot(sheet: Image, p: Vector2, colour: Color) -> void:
	var x := int(p.x)
	var y := int(p.y)
	if x >= 0 and y >= 0 and x < sheet.get_width() - 1 and y < sheet.get_height() - 1:
		sheet.fill_rect(Rect2i(x, y, 2, 2), colour)
