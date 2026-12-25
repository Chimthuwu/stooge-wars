extends SceneTree

# Drift charge and its kick, skid marks, tossing and self-righting, and the air flip, driven through
# the car's own drive() on a real vehicle map. Says nothing about how it feels.
const MapCatalog := preload("res://map_catalog.gd")

var game
var car
var phase := 0
var frame := 0
var at := 0
var passed := 0
var failed := 0
var start: Transform3D
var paid := false
var worst_gain := 0.0
var last_speed := 0.0
var speed_before := 0.0
var turned := 0.0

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
	print("RESULT stunt_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _drive(x: float, forward: float, brake := false, lift := false, altitude := 1.0, trick := false) -> void:
	car.drive(1.0 / Engine.physics_ticks_per_second, Vector2(x, -forward), false, brake, lift, altitude, trick)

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
	at += 1
	if car == null:
		for v in game.riding.manager.all():
			if v.kind == "car":
				car = v
				break
		start = car.global_transform
	match phase:
		1:
			# Out in the open, high enough that nothing is in the way.
			car.global_transform = Transform3D(start.basis, start.origin + Vector3.UP * 60.0)
			car.velocity = Vector3.ZERO
			phase = 2
			at = 0
		2:
			_drive(0.0, 0.0, false, true, 0.0, false)
			if at > 5:
				_drive(0.0, -1.0, false, false, 1.0, true)
				phase = 3
				at = 0
		3:
			var was: float = car.global_transform.basis.y.y
			_drive(0.0, 1.0, false, false, 1.0, at < 50)
			turned = minf(turned, car.global_transform.basis.y.y)
			if at == 1:
				_check("the trick key in the air starts a flip", car.tumbling)
			if at == 50:
				_check("it goes right over (lowest up %.2f)" % turned, turned < -0.6)
			if not car.tumbling or at > 900:
				_check("and lands back on its wheels", not car.tumbling and car.global_transform.basis.y.y > 0.7)
				phase = 4
				at = 0
		4:
			# Upside down with no spin: it has to get itself back.
			if at == 1:
				car.global_transform = Transform3D(Basis(Vector3.FORWARD, PI) * start.basis, start.origin + Vector3.UP * 3.0)
				car.velocity = Vector3.ZERO
				car.toss(Vector3.ZERO, 0.0)
			_drive(0.0, 0.0)
			if at > 2 and not car.tumbling:
				_check("from its roof it rights itself in %.1f s" % (at / float(Engine.physics_ticks_per_second)), car.global_transform.basis.y.y > 0.7)
				phase = 5
				at = 0
			elif at > 900:
				_check("from its roof it rights itself", false)
				_finish()
				return true
		5:
			if at == 1:
				car.global_transform = start
				car.velocity = Vector3.ZERO
			_drive(0.0, 1.0)
			if at == 90:
				phase = 6
				at = 0
		6:
			if at <= 100:
				_drive(0.7, 1.0, true)
			else:
				_drive(0.0, 1.0)
			if at == 100:
				_check("a held drift builds a charge (%.2f)" % car.drift_charge, car.drift_charge > 0.6)
				_check("and leaves rubber on the ground (%d marks)" % game.riding.manager.marks_laid, game.riding.manager.marks_laid > 10)
				speed_before = car.velocity.length()
			if at > 100:
				# The push comes once it has straightened, spread over a few ticks rather than as a snap.
				paid = paid or car._surge > 0.0
				worst_gain = maxf(worst_gain, car.velocity.length() - last_speed)
			last_speed = car.velocity.length()
			if at == 130:
				_check("straightening up spends it as a push (%.0f to %.0f m/s, %.1f in a tick)" % [speed_before, car.velocity.length(), worst_gain],
					paid and car.drift_charge == 0.0 and car.velocity.length() > speed_before + 4.0 and worst_gain < 1.5)
				_finish()
				return true
	return false
