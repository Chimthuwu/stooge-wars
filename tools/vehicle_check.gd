extends SceneTree
# The arena hover vehicles, driven directly on the fixed physics step:
#   godot --headless --path . --script res://tools/vehicle_check.gd
#
# Builds the Stone Quarry (extra_levels.build_quarry: a 120 m floor, a 4 m plateau with 12.5 degree
# ramps) plus a 20 degree test ramp onto a 5.5 m deck, and an arena_vehicles manager with two cars and
# two bikes from a hand-made info dictionary. A Driver node calls drive() every physics tick, as the
# game will, ahead of the vehicles' own step. Nothing is driven from _process.
#
# Proves: ride height, no flight over a ramp and off the plateau's edge, climbing the plateau and a
# 20 degree ramp without bottoming, top speed, braking and reversing, the bike out-turning the car,
# square and glancing wall hits, the same run at 60 and 120 ticks a second, the seat table,
# nearest_seat, damage to a wreck and a respawn, recovery when overturned and when stuck, safe_exit,
# a remote copy following net_state snapshots, and that freeing the manager leaves no nodes behind.
# Headless: says nothing about how they look (tools/vehicle_shot.gd does).

const Vehicles := preload("res://arena_vehicles.gd")
const Levels := preload("res://extra_levels.gd")
const Builder := preload("res://arena_builder.gd")

const LIMIT_MS := 420000
const CAR_RIDE := 0.7
const BIKE_RIDE := 0.55

class Driver extends Node:
	var target = null
	var input := Vector2.ZERO
	var boost := false
	var brake := false
	var lift := false
	var altitude := 1.0

	func _ready() -> void:
		process_physics_priority = -10

	func _physics_process(delta: float) -> void:
		if target != null and is_instance_valid(target) and target.alive:
			target.drive(delta, input, boost, brake, lift, altitude)

var world: Node3D
var manager
var driver: Driver
var passed := 0
var failed := 0
var started := 0
var finished := false
var destroyed_log: Array = []
var respawned_log: Array = []

func _initialize() -> void:
	started = Time.get_ticks_msec()
	world = Node3D.new()
	world.name = "VehicleWorld"
	root.add_child(world)
	Levels.build_quarry(world)
	var stone := Builder.quake_material("stone")
	# A 20 degree ramp (the steepest a vehicle lane may be) onto a 5.46 m deck, east of the plateau.
	Builder.add_ramp_x(world, "TestRamp20", Vector3(25, 0, 45), Vector3(40, 5.46, 45), 8.0, stone)
	Builder.add_box(world, "TestDeck", Vector3(47.5, 2.48, 45), Vector3(15, 5.96, 10), stone)
	driver = Driver.new()
	world.add_child(driver)
	_run()

func _process(_delta: float) -> bool:
	if not finished and Time.get_ticks_msec() - started > LIMIT_MS:
		_check(false, "finished inside %d s" % (LIMIT_MS / 1000))
		_finish()
	return false

func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("CHECK PASS ", what)
	else:
		failed += 1
		print("CHECK FAIL ", what)

func _finish() -> void:
	if finished:
		return
	finished = true
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL deliberate failure")
	print("RESULT vehicle_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _hz() -> float:
	return float(Engine.physics_ticks_per_second)

func _seconds(s: float) -> int:
	return int(round(s * _hz()))

func _place(v, pos: Vector3, yaw: float, speed := 0.0) -> void:
	var ride: float = Vehicles.SPECS[v.kind]["ride"]
	v.revive(Transform3D(Basis(Vector3.UP, yaw), pos + Vector3.UP * ride))
	v.velocity = Vector3(-sin(yaw), 0, -cos(yaw)) * speed

func _drive(v, input: Vector2, boost := false, brake := false) -> void:
	driver.target = v
	driver.input = input
	driver.boost = boost
	driver.brake = brake

func _release() -> void:
	driver.target = null
	driver.input = Vector2.ZERO
	driver.boost = false
	driver.brake = false
	driver.lift = false
	driver.altitude = 1.0

# Height of a point above whatever is under it, or INF when there is nothing within 30 m.
func _above_ground(at: Vector3, skip: Array) -> float:
	var space := world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.05, at + Vector3.DOWN * 30.0, 1, skip)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return INF
	return at.y - (hit.position as Vector3).y

func _rids(list: Array) -> Array[RID]:
	var out: Array[RID] = []
	for v in list:
		out.append(v.get_rid())
	return out

func _steer_toward(v, direction: Vector3) -> float:
	var fwd: Vector3 = -v.global_transform.basis.z
	fwd.y = 0.0
	var err := fwd.normalized().signed_angle_to(direction.normalized(), Vector3.UP)
	return clampf(-err * 2.5, -1.0, 1.0)

func _run() -> void:
	await physics_frame
	var nodes_before := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	manager = Vehicles.new()
	manager.name = "Vehicles"
	world.add_child(manager)
	manager.destroyed.connect(func(vid: int, by: int, held: Array) -> void: destroyed_log.append([vid, by, held.duplicate()]))
	manager.respawned.connect(func(vid: int) -> void: respawned_log.append(vid))
	manager.setup(null, {
		"vehicle_spawns": [
			{"kind": "car", "pos": Vector3(-30, 0, -36), "yaw": -PI * 0.5},
			{"kind": "bike", "pos": Vector3(-30, 0, -30), "yaw": -PI * 0.5},
			{"kind": "car", "pos": Vector3(30, 0, 30), "yaw": 0.0},
			{"kind": "bike", "pos": Vector3(-40, 0, -10), "yaw": 0.0},
		],
		"vehicle_respawn": 6.0, "void_y": -5.0})
	var car = manager.by_id(0)
	var bike = manager.by_id(1)
	var car2 = manager.by_id(2)
	_check(manager.all().size() == 4 and car.kind == "car" and bike.kind == "bike" and manager.by_id(4) == null and manager.by_id(-1) == null,
		"setup makes one vehicle per spawn, by_id by index")
	_check(car.max_health == 450.0 and bike.max_health == 200.0 and car.seats.size() == 3 and bike.seats.size() == 1
		and car.seats[0]["driver"] and not car.seats[1]["driver"], "car 450 hp with 3 seats (0 drives), bike 200 hp with 1")
	_check(car.is_in_group("arena_vehicle") and car.collision_layer == 1 and car.collision_mask == 1
		and car.motion_mode == CharacterBody3D.MOTION_MODE_FLOATING, "group, layer 1, mask 1, floating motion")
	_check(car.spawn.origin.is_equal_approx(Vector3(-30, CAR_RIDE, -36)), "spawn transform kept on the vehicle")
	for v in [car, bike]:
		var surfaces := 0
		for node in v.find_children("*", "MeshInstance3D", true, false):
			if node.visible:
				surfaces += (node as MeshInstance3D).mesh.get_surface_count()
		_check(surfaces <= 6, "%s draws %d surfaces (at most 6)" % [v.name, surfaces])

	# ---- ride height on flat ground
	await _ticks(_seconds(2.5))
	for v in [car, bike]:
		var ride: float = Vehicles.SPECS[v.kind]["ride"]
		var h := _above_ground(v.global_position, _rids([v]))
		_check(absf(h - ride) <= 0.15 and v.grounded, "%s hovers at %.2f m (ride %.2f +-0.15)" % [v.name, h, ride])
	_check(bike.global_transform.basis.y.dot(Vector3.UP) > 0.99, "a parked bike stands upright")

	# ---- top speed, braking, reverse (along the north lane, z = -52)
	for v in [car, bike]:
		var top: float = Vehicles.SPECS[v.kind]["top"]
		_place(v, Vector3(-52, 0, -52), -PI * 0.5)
		await _ticks(_seconds(0.5))
		_drive(v, Vector2(0, -1))
		var best := 0.0
		var t := 0
		while t < _seconds(8.0) and v.global_position.x < 46.0:
			await physics_frame
			t += 1
			best = maxf(best, v.speed())
			if best >= top * 0.9:
				break
		_check(best >= top * 0.9, "%s reaches %.1f m/s of %.0f (>= 90%%) in %.1f s" % [v.name, best, top, t / _hz()])
		_drive(v, Vector2(0, 1))
		t = 0
		while t < _seconds(4.0) and v.speed() > 0.05:
			await physics_frame
			t += 1
		_check(v.speed() <= 0.05, "%s brakes to a stop in %.1f s" % [v.name, t / _hz()])
		var low := 0.0
		t = 0
		while t < _seconds(4.0):
			await physics_frame
			t += 1
			low = minf(low, v.speed())
		var rev: float = Vehicles.SPECS[v.kind]["reverse"]
		_check(low <= -rev * 0.7 and low >= -rev - 0.5, "%s reverses (%.1f m/s, limit %.0f)" % [v.name, low, rev])
		_release()
		v.revive(v.spawn)

	# ---- turning at the same speed: the bike turns tighter
	var rates := {}
	for v in [car, bike]:
		var top: float = Vehicles.SPECS[v.kind]["top"]
		_place(v, Vector3(-40, 0, 40), -PI * 0.5, 15.0)
		await _ticks(1)
		_drive(v, Vector2(1, -15.0 / top))
		await _ticks(_seconds(0.25))
		var turned := 0.0
		var fwd: Vector3 = -v.global_transform.basis.z
		var sampled := 0.0
		for i in _seconds(0.4):
			await physics_frame
			var now: Vector3 = -v.global_transform.basis.z
			turned += fwd.signed_angle_to(now, Vector3.UP)
			fwd = now
			sampled += v.speed()
		rates[v.kind] = absf(turned) / 0.4
		print("TURN %s: %.2f rad/s at %.1f m/s" % [v.kind, rates[v.kind], sampled / _seconds(0.4)])
		_release()
		v.revive(v.spawn)
	_check(rates["car"] > 0.8, "the car turns (%.2f rad/s at 15 m/s)" % rates["car"])
	_check(rates["bike"] > rates["car"] * 1.25, "the bike turns tighter than the car (%.2f vs %.2f rad/s)" % [rates["bike"], rates["car"]])

	# ---- up the north ramp onto the plateau, across it and off its edge: never flies
	_place(car, Vector3(0, 0, -57), PI)
	await _ticks(_seconds(0.5))
	var peak_above := 0.0
	var grounds: Array = []
	var rise_air := -INF
	var peak_y := -INF
	var lowest := INF
	var left_plateau := false
	var aired := false
	var squash := INF
	var t2 := 0
	var landed_at := -1
	while t2 < _seconds(12.0):
		var p: Vector3 = car.global_position
		var steer := 0.0
		if p.z > -19.0 and not left_plateau:
			steer = _steer_toward(car, Vector3(1, 0, 1))
		if left_plateau and landed_at < 0 and car.grounded and p.y < 1.2:
			landed_at = t2
		if landed_at >= 0:
			_drive(car, Vector2(0, 1))
		else:
			_drive(car, Vector2(steer, -1))
		await physics_frame
		t2 += 1
		p = car.global_position
		var above := _above_ground(p, _rids([car]))
		if above < INF:
			lowest = minf(lowest, above)
			# Over a drop the ground under it falls away at once; what counts is how high it gets
			# over the highest ground it has been over in the last second.
			grounds.append(p.y - above)
			if grounds.size() > int(_hz()):
				grounds.pop_front()
			peak_above = maxf(peak_above, p.y - (grounds.max() as float))
		if left_plateau and not car.grounded:
			rise_air = maxf(rise_air, car.velocity.y)
		peak_y = maxf(peak_y, p.y)
		if p.y > 3.0 and (absf(p.x) > 22.5 or absf(p.z) > 22.5) and p.z > -10.0:
			left_plateau = true
		if left_plateau and not car.grounded:
			aired = true
		if aired and car.grounded:
			squash = minf(squash, car.ground_distance)
		if landed_at >= 0 and t2 - landed_at > _seconds(2.0):
			break
	_release()
	_check(peak_y >= 4.0 + CAR_RIDE - 0.2, "the car climbs the 12.5 degree ramp onto the 4 m plateau (top %.2f m)" % peak_y)
	_check(left_plateau and aired and landed_at >= 0, "it drives off the plateau's edge, falls and lands")
	_check(peak_above <= 3.0, "never more than 3 m over the ground it is running on (most %.2f m)" % peak_above)
	_check(rise_air <= 2.0, "no lift in the air off the edge (most upward %.2f m/s)" % rise_air)
	_check(lowest > 0.05, "the hull floor never goes into the ground (lowest %.2f m)" % lowest)
	_check(squash < CAR_RIDE - 0.1, "the cushion compresses on landing (%.2f m at ride %.2f)" % [squash, CAR_RIDE])
	await _ticks(_seconds(1.5))
	var settled := _above_ground(car.global_position, _rids([car]))
	_check(absf(settled - CAR_RIDE) < 0.2, "settles at ride height after the drop (%.2f m)" % settled)

	# ---- a 20 degree ramp at speed, without the hull touching it
	for v in [car, bike]:
		_place(v, Vector3(-50, 0, 45), -PI * 0.5)
		await _ticks(_seconds(0.5))
		v.scrapes = 0
		var at_foot := 0.0
		var on_deck := false
		var t3 := 0
		var lowest3 := INF
		while t3 < _seconds(9.0):
			var x: float = v.global_position.x
			_drive(v, Vector2(0, 1) if on_deck else Vector2(0, -1))
			await physics_frame
			t3 += 1
			x = v.global_position.x
			if x < 25.0:
				at_foot = v.speed()
			elif x < 40.0:
				lowest3 = minf(lowest3, _above_ground(v.global_position, _rids([v])))
			if x > 41.5 and v.global_position.y > 5.46 and not on_deck:
				on_deck = true
				t3 = maxi(t3, _seconds(9.0) - _seconds(1.5))
		_release()
		_check(on_deck, "%s climbs the 20 degree ramp onto the 5.5 m deck (from %.1f m/s)" % [v.name, at_foot])
		_check(v.scrapes == 0 and lowest3 > 0.15, "%s does not bottom out on it (%d scrapes, lowest %.2f m)" % [v.name, v.scrapes, lowest3])
		v.revive(v.spawn)

	# ---- wall hits on the east fence: square, then glancing
	car.last_hit = {}
	_place(car, Vector3(45, 0, -12), -PI * 0.5, 25.0)
	_drive(car, Vector2(0, -1))
	var t4 := 0
	while t4 < _seconds(2.0) and car.last_hit.is_empty():
		await physics_frame
		t4 += 1
	_release()
	var hit: Dictionary = car.last_hit
	_check(not hit.is_empty() and hit["after"] <= hit["before"] * 0.4,
		"a square hit loses at least 60%% (%s)" % str(hit))
	await _ticks(10)
	_check(car.global_position.x < 59.5 - 0.95, "and leaves it outside the wall (x %.2f)" % car.global_position.x)
	car.last_hit = {}
	_place(car, Vector3(52, 0, 16), -0.349, 25.0)
	_drive(car, Vector2(0, -1))
	t4 = 0
	while t4 < _seconds(2.0) and car.last_hit.is_empty():
		await physics_frame
		t4 += 1
	_release()
	hit = car.last_hit
	_check(not hit.is_empty() and hit["square"] < 0.6 and hit["after"] >= hit["before"] * 0.4,
		"a glancing hit keeps at least 40%% (%s)" % str(hit))
	await _ticks(10)
	var along: Vector3 = -car.global_transform.basis.z
	_check(absf(along.x) < 0.3, "and turns it along the wall (heading %s)" % str(along.snappedf(0.01)))
	car.revive(car.spawn)

	# ---- frame-rate independence: the same 4 s script at 60 and 120 ticks a second
	var ends := []
	for rate in [60, 120]:
		Engine.physics_ticks_per_second = rate
		Engine.max_physics_steps_per_frame = 16
		await physics_frame
		_place(car, Vector3(-50, 0, -52), -PI * 0.5)
		await _ticks(rate)
		for i in rate * 4:
			var t := float(i) / float(rate)
			if t < 2.0:
				_drive(car, Vector2(0, -1))
			elif t < 3.0:
				_drive(car, Vector2(0.6, -1))
			else:
				_drive(car, Vector2(0, 1))
			await physics_frame
		_release()
		ends.append(car.global_position)
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	await physics_frame
	var drift: float = (ends[0] as Vector3).distance_to(ends[1])
	_check(drift < 0.5 and (ends[0] as Vector3).distance_to(Vector3(-50, CAR_RIDE, -52)) > 20.0,
		"the same run ends %.3f m apart at 60 and 120 Hz (%s, %s)" % [drift, str(ends[0].snappedf(0.01)), str(ends[1].snappedf(0.01))])
	car.revive(car.spawn)

	# ---- the seat table
	manager.clear()
	_check(manager.occupy(0, 0, 11) and manager.occupy(0, 1, 12) and manager.occupy(0, 2, 13), "three fighters fill the car's seats 0, 1, 2")
	_check(not manager.occupy(0, 0, 14) and not manager.occupy(0, 1, 14) and not manager.occupy(0, 2, 14) and not manager.occupy(0, 3, 14),
		"a fourth is refused")
	_check(manager.occupy(1, 0, 21) and not manager.occupy(1, 0, 22) and not manager.occupy(1, 1, 22), "the bike takes exactly one")
	_check(manager.seat_of(12) == [0, 1] and manager.seat_of(14) == [], "seat_of finds a fighter's seat")
	manager.vacate(12)
	_check(manager.seat_of(12) == [] and int(car.seats[1]["occupant"]) == Vehicles.EMPTY and manager.occupy(0, 1, 22) == true, "vacate frees the seat for someone else")
	var table: Array = manager.occupancy()
	_check(table.size() == 4, "occupancy() lists every taken seat (%s)" % str(table))
	manager.set_occupancy([])
	_check(manager.occupancy().is_empty(), "set_occupancy([]) empties it")
	manager.set_occupancy(table)
	var again: Array = manager.occupancy()
	table.sort()
	again.sort()
	_check(again == table, "occupancy() / set_occupancy() round-trip")

	# ---- nearest_seat skips full and wrecked vehicles
	_place(car, Vector3(-40, 0, 30), 0.0)
	_place(bike, Vector3(-34, 0, 30), 0.0)
	await _ticks(_seconds(0.8))
	var beside: Vector3 = car.global_position + Vector3(-1.9, -CAR_RIDE, 0)
	manager.vacate(21)
	var pick: Dictionary = manager.nearest_seat(beside, 10.0)
	_check(not pick.is_empty() and pick["vehicle"] == bike, "nearest_seat skips the full car for the free bike")
	var held_before := destroyed_log.size()
	manager.occupy(1, 0, 21)
	manager.vacate(21)
	bike.wreck(5)
	pick = manager.nearest_seat(beside, 10.0)
	_check(pick.is_empty(), "and skips a wrecked one (%s)" % str(pick))
	manager.vacate(22)
	pick = manager.nearest_seat(beside, 10.0)
	_check(not pick.is_empty() and pick["vehicle"] == car and pick["seat"] == 1, "a freed seat in the car is found again")
	_check(destroyed_log.size() == held_before + 1 and destroyed_log[-1][0] == 1 and destroyed_log[-1][1] == 5, "wreck() emits destroyed")
	manager.respawn(1)
	_check(bike.alive and respawned_log.has(1) and bike.health == bike.max_health, "respawn() brings it back whole")
	manager.clear()
	_check(manager.occupancy().is_empty(), "clear() empties every seat")
	car.revive(car.spawn)
	bike.revive(bike.spawn)

	# ---- damage, wreck, the wreck burning out, the respawn
	_place(car2, Vector3(36, 0, 10), 0.0)
	await _ticks(_seconds(0.5))
	manager.occupy(2, 0, 31)
	manager.occupy(2, 2, 33)
	car2.damage(100.0, 7, car2.global_position)
	await _ticks(2)
	_check(car2.alive and car2.health == 350.0 and (car2._smoke == null or not car2._smoke.emitting), "100 damage: 350 left, no smoke yet")
	car2.damage(150.0, 7, car2.global_position)
	await _ticks(2)
	_check(car2._smoke != null and car2._smoke.emitting and (car2._fire == null or not car2._fire.emitting), "under half: smoke")
	car2.health = 80.0   # the lead sets a client's health directly
	await _ticks(2)
	_check(car2._fire != null and car2._fire.emitting, "under a quarter (set directly): fire")
	var log_size := destroyed_log.size()
	car2.damage(100.0, 7, car2.global_position)
	await _ticks(1)
	_check(not car2.alive and car2.health == 0.0 and destroyed_log.size() == log_size + 1, "damage to 0 wrecks it")
	if destroyed_log.size() == log_size + 1:
		var entry: Array = destroyed_log[-1]
		var who: Array = entry[2]
		who.sort()
		_check(entry[0] == 2 and entry[1] == 7 and who == [31, 33], "destroyed(vid, by, occupants) = %s" % str(entry))
	_check(manager.seat_of(31) == [] and manager.seat_of(33) == [], "its seats are emptied")
	_check(not manager.occupy(2, 1, 40), "a wreck cannot be boarded")
	await _ticks(_seconds(4.4))
	_check(not car2.visible and car2.shape_node.disabled, "the wreck burns out: hidden, no collision")
	var respawn_before := respawned_log.size()
	var t5 := 0
	while t5 < _seconds(3.0) and respawned_log.size() == respawn_before:
		await physics_frame
		t5 += 1
	var waited := 4.4 + 3.0 / 60.0 + t5 / _hz()
	_check(respawned_log.size() == respawn_before + 1 and respawned_log[-1] == 2, "respawned after %.1f s (vehicle_respawn 6)" % waited)
	_check(car2.alive and car2.visible and car2.health == car2.max_health
		and Vector2(car2.global_position.x - 30, car2.global_position.z - 30).length() < 0.5,
		"back at its spawn at full health (%s)" % str(car2.global_position.snappedf(0.01)))
	await _ticks(2)
	_check(not car2.shape_node.disabled, "with collision again")

	# ---- overturned: rights itself; stuck against a wall: recovers
	var rec: int = car2.recoveries
	car2.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), Vector3(36, 2.5, 10))
	car2.velocity = Vector3.ZERO
	await _ticks(_seconds(3.0))
	_check(car2.recoveries == rec + 1, "upside down for 2 s, it recovers")
	await _ticks(_seconds(2.0))
	var upright: float = car2.global_transform.basis.y.dot(Vector3.UP)
	var h2 := _above_ground(car2.global_position, _rids([car2]))
	_check(upright > 0.98 and absf(h2 - CAR_RIDE) < 0.2, "upright (%.3f) and hovering at %.2f m" % [upright, h2])
	rec = car2.recoveries
	_place(car2, Vector3(57.0, 0, -12), -PI * 0.5)
	_drive(car2, Vector2(0, -1))
	await _ticks(_seconds(3.6))
	_release()
	_check(car2.recoveries == rec + 1, "throttle held against a wall for 3 s: recovered")

	# ---- safe_exit: open ground, then boxed in
	_place(car2, Vector3(36, 0, 10), 0.0)
	await _ticks(_seconds(0.6))
	var out: Vector3 = car2.safe_exit(0)
	_check(out.is_finite() and absf(out.y) < 0.3 and Vector2(out.x - car2.global_position.x, out.z - car2.global_position.z).length() > 1.4,
		"safe_exit on open ground: %s" % str(out.snappedf(0.01)))
	var out_b: Vector3 = bike.safe_exit(0)
	_check(out_b.is_finite(), "the bike has an exit too: %s" % str(out_b.snappedf(0.01)))
	var walls: Array = []
	var stone := Builder.quake_material("stone")
	for spec in [[Vector3(-42.1, 1.5, 30), Vector3(1.2, 3, 8.6)], [Vector3(-37.9, 1.5, 30), Vector3(1.2, 3, 8.6)],
			[Vector3(-40, 1.5, 26.8), Vector3(6, 3, 1.2)], [Vector3(-40, 1.5, 33.2), Vector3(6, 3, 1.2)]]:
		walls.append(Builder.add_box(world, "ExitWall", spec[0], spec[1], stone))
	_place(car2, Vector3(-40, 0, 30), 0.0)
	await _ticks(_seconds(0.5))
	_check(car2.safe_exit(0) == Vector3.INF and car2.safe_exit(1) == Vector3.INF and car2.safe_exit(2) == Vector3.INF,
		"safe_exit is INF when boxed in")
	for w in walls:
		w.queue_free()
	car2.revive(car2.spawn)
	await _ticks(2)

	# ---- a remote copy follows net_state snapshots, 100 ms behind, never simulating
	var copy = car2
	copy.local_control = false
	car.add_collision_exception_with(copy)
	copy.add_collision_exception_with(car)
	var stepped_before: int = copy._step_frame
	_place(car, Vector3(-52, 0, -52), -PI * 0.5)
	await _ticks(_seconds(0.5))
	var history: Array = []
	var clock := 0.0
	var worst := 0.0
	var dt := 1.0 / _hz()
	for i in _seconds(5.0):
		var t := float(i) / _hz()
		if t < 1.5:
			_drive(car, Vector2(0, -1))
		elif t < 2.5:
			_drive(car, Vector2(0.4, -1))
		elif t < 3.5:
			_drive(car, Vector2(0, 1))
		else:
			_release()
		history.append([clock, car.global_position])
		if i % 3 == 0:
			copy.apply_net_state(car.net_state(), clock)
		await physics_frame
		clock += dt
		if t > 0.5 and copy._has_offset:
			var rt: float = copy._clock - copy._offset - Vehicles.INTERP_DELAY
			var want := _history_at(history, rt)
			worst = maxf(worst, (copy.global_position as Vector3).distance_to(want))
	_release()
	_check(worst < 0.3, "the copy tracks the driven source's path within 0.3 m (worst %.3f m)" % worst)
	await _ticks(_seconds(0.3))
	_check((copy.global_position as Vector3).distance_to(car.global_position) < 0.3,
		"and converges on it once the source stops (%.3f m)" % (copy.global_position as Vector3).distance_to(car.global_position))
	_check(copy._step_frame == stepped_before, "the copy never simulated")
	copy.local_control = true
	car.remove_collision_exception_with(copy)
	copy.remove_collision_exception_with(car)
	car.revive(car.spawn)
	car2.revive(car2.spawn)

	# ---- reset_all on a restart: all whole, all at their spawns, no signals
	car.wreck(3)
	manager.occupy(2, 0, 50)
	_check(destroyed_log[-1][0] == 0 and destroyed_log[-1][1] == 3, "wreck(by) at full health emits destroyed")
	var signals := destroyed_log.size() + respawned_log.size()
	manager.reset_all()
	var home := true
	for v in manager.all():
		home = home and v.alive and v.health == v.max_health and (v.global_position as Vector3).distance_to(v.spawn.origin) < 0.01
	_check(home and manager.occupancy().is_empty() and manager._timers.is_empty(), "reset_all: every vehicle whole at its spawn, seats empty, no timers")
	_check(destroyed_log.size() + respawned_log.size() == signals, "reset_all emits nothing (%s %s)" % [str(destroyed_log), str(respawned_log)])

	# ---- freeing the manager leaves nothing behind
	_release()
	# Flight, glide and rolling on without a driver.
	_release()
	_place(car, Vector3(-52, 0, 52), 0.0)
	await _ticks(_seconds(1.5))
	var floor_y: float = car.global_position.y
	_drive(car, Vector2.ZERO)
	driver.lift = true
	await _ticks(_seconds(1.6))
	var up_y: float = car.global_position.y
	_check(up_y - floor_y > 6.0, "the car flies while jump is held (+%.1f m)" % (up_y - floor_y))
	await _ticks(_seconds(maxf(1.2, car.fly_max - 1.0)))
	_check(car.fly_meter <= 0.0, "the flight runs out")
	await _ticks(_seconds(0.8))
	_check(car.velocity.y < 0.0 and car.velocity.y > -Vehicles.GLIDE_FALL - 0.5, "then it glides down slowly (%.1f m/s)" % car.velocity.y)
	_release()
	_place(bike, Vector3(-52, 0, 52), 0.0)
	await _ticks(_seconds(1.5))
	var bike_floor: float = bike.global_position.y
	_drive(bike, Vector2(0, -1))
	driver.lift = true
	await _ticks(_seconds(1.5))
	_check(bike.flying and bike.global_position.y - bike_floor > 5.0, "the bike takes off under power (rise %.2f, flying %s, meter %.2f, pos %s)" % [bike.global_position.y - bike_floor, bike.flying, bike.fly_meter, bike.global_position])
	driver.altitude = -1.0
	await _ticks(_seconds(0.5))
	_check(bike.velocity.y < -1.0, "the bike descends when commanded")
	driver.altitude = 0.0
	driver.brake = true
	driver.input = Vector2(1, -1)
	await _ticks(_seconds(0.5))
	_check(bike.drifting and bike.flying, "the bike drifts while flying")
	_release()
	_place(car, Vector3(0, 0, 52), PI * 0.5, 30.0)
	await _ticks(_seconds(1.5))
	_check(Vector2(car.velocity.x, car.velocity.z).length() > 20.0, "with nobody driving it keeps rolling (%.1f m/s after 1.5 s)" % Vector2(car.velocity.x, car.velocity.z).length())
	manager.queue_free()
	manager = null
	await _ticks(3)
	var nodes_after := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_check(nodes_after == nodes_before and orphans_after <= orphans_before,
		"freeing the manager leaves no nodes (%d -> %d, orphans %d -> %d)" % [nodes_before, nodes_after, orphans_before, orphans_after])
	_finish()

func _history_at(history: Array, t: float) -> Vector3:
	if history.is_empty():
		return Vector3.ZERO
	if t <= float(history[0][0]):
		return history[0][1]
	for i in range(1, history.size()):
		var t1: float = history[i][0]
		if t1 >= t:
			var t0: float = history[i - 1][0]
			var w := (t - t0) / maxf(t1 - t0, 0.0001)
			return (history[i - 1][1] as Vector3).lerp(history[i][1], w)
	return history[-1][1]
