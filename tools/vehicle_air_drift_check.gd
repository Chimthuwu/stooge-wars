extends SceneTree

# The handbrake (Space) held mid-air: the hull should break into a slide, swing
# its nose off the line of travel and carry its speed (tools/handling_check.gd has the rest) — driven
# through the car's own drive() while ballistic (no lift, no boost).
const MapCatalog := preload("res://map_catalog.gd")

var game
var car
var phase := 0
var frame := 0
var passed := 0
var failed := 0
var start: Transform3D
var start_fwd := Vector3.ZERO
var start_speed := 0.0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _check(label: String, ok: bool) -> void:
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", label])
	if ok:
		passed += 1
	else:
		failed += 1

func _finish() -> void:
	print("RESULT vehicle_air_drift_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _drive(x: float, forward: float, brake := false) -> void:
	car.drive(1.0 / Engine.physics_ticks_per_second, Vector2(x, -forward), false, brake, false, 1.0, false)

func _physics_process(_delta: float) -> bool:
	if phase == 0:
		if game == null or game.warming or game.game_state != "title":
			return false
		game.arena_choice = MapCatalog.DUSTBOWL
		game.mp.vehicles_on = true
		game.mp.configure(false, 0, 0, false)
		game._build_arena()
		game._start_match()
		phase = 1
		return false
	frame += 1
	if car == null:
		for v in game.riding.manager.all():
			if v.kind == "car":
				car = v
				break
		if car == null:
			return false
		start = car.global_transform
	match phase:
		1:
			# Launched: high up, already doing 30 m/s, no lift held — plain ballistic air.
			car.global_transform = Transform3D(start.basis, start.origin + Vector3.UP * 60.0)
			start_fwd = -start.basis.z
			start_fwd.y = 0.0
			start_fwd = start_fwd.normalized()
			car.velocity = start_fwd * 30.0 + Vector3.UP * 2.0
			start_speed = Vector2(car.velocity.x, car.velocity.z).length()
			phase = 2
			frame = 0
		2:
			# Handbrake held, throttle on, steering hard over — for one second.
			_drive(0.8, 1.0, true)
			if frame == 1:
				_check("holding the handbrake in the air starts a slide at once", car.drifting)
			if frame == 60:
				_check("still sliding mid-air a second later", car.drifting and not car.grounded)
				var speed := Vector2(car.velocity.x, car.velocity.z).length()
				_check("the drift keeps its momentum (%.1f -> %.1f m/s)" % [start_speed, speed], speed > start_speed * 0.85)
				var fwd: Vector3 = -car.global_transform.basis.z
				fwd.y = 0.0
				var turned := rad_to_deg(acos(clampf(fwd.normalized().dot(start_fwd), -1.0, 1.0)))
				_check("and swings the nose round without spinning (%.0f degrees)" % turned, turned > 45.0 and turned < 130.0)
				var off := rad_to_deg(acos(clampf(fwd.normalized().dot(Vector3(car.velocity.x, 0, car.velocity.z).normalized()), -1.0, 1.0)))
				_check("the nose stays off the line of travel (%.0f degrees of drift)" % off, off > 20.0 and off < 70.0)
				phase = 3
				frame = 0
		3:
			# Let go: the slide ends while still airborne.
			_drive(0.0, 1.0, false)
			if frame == 30:
				_check("letting go ends the slide in the air too", not car.drifting)
				_finish()
				return true
	return false
