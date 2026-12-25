extends SceneTree
# Breakable props on a flat test floor, driven into with the real vehicle controller (drive()), then
# shot, blown up, restored, and played through the room messages with a stand-in room.
# Says nothing about how any of it looks. `REDLINE=0` skips the real-arena part.

const Vehicles := preload("res://arena_vehicles.gd")
const Builder := preload("res://arena_builder.gd")
const Props := preload("res://destruction/props.gd")
const Destruction := preload("res://destruction/destruction.gd")
const Yard := preload("res://yard_kit.gd")

var passed := 0
var failed := 0
var world: Node3D
var cars
var breaker
var spots := {}        # name -> prop id

# A room, as far as destruction.gd looks at one.
class Room extends RefCounted:
	var host := true
	var match_id := 3
	var host_id := 1
	var peers := {2: true}
	var sent: Array = []
	func connected() -> bool: return true
	func authority() -> bool: return host
	func send(m: Dictionary) -> void: sent.append(m)

class Stand extends RefCounted:
	var mp := Room.new()
	var arena_choice := 16
	var race = null
	var riding = null

func check(ok: bool, what: String) -> void:
	print(("CHECK PASS " if ok else "CHECK FAIL ") + what)
	if ok: passed += 1
	else: failed += 1

func _initialize() -> void:
	_run.call_deferred()

func _prop(kind: String, at: Vector3, size: Vector3, ghost := false) -> void:
	var mark := Props.begin(world)
	var mat := Builder.create_material(Color.GRAY, 0.1, 0.8)
	if ghost:
		Builder.add_detail(world, "Ghost", at + Vector3.UP * size.y * 0.5, size, mat)
	else:
		Builder.add_box(world, "Post", at + Vector3.UP * size.y * 0.5, size, mat)
	Props.end(mark, kind, [], ghost)

# Every prop stands alone in its own lane, 40 m apart along x.
const LANES := {"lamp": 0, "cone": 1, "tree": 2, "tree_big": 3, "wall": 4, "ghost": 5, "kit": 6, "shoot": 7, "blast": 8, "room": 9}
func lane(name: String) -> float:
	return LANES[name] * 40.0

func _build() -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(900, 1, 900)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(200, -0.5, 0)
	root.add_child(floor_body)
	_prop("lamp", Vector3(lane("lamp"), 0, 0), Vector3(0.3, 6, 0.3))
	for i in 6:
		_prop("cone", Vector3(lane("cone"), 0, -i * 3.0), Vector3(0.4, 0.8, 0.4))
	_prop("tree", Vector3(lane("tree"), 0, 0), Vector3(0.4, 4, 0.4))
	_prop("tree_big", Vector3(lane("tree_big"), 0, 0), Vector3(0.9, 7, 0.9))
	Builder.add_box(world, "Wall", Vector3(lane("wall"), 2, 0), Vector3(8, 4, 1), Builder.create_material(Color.GRAY, 0, 1))
	_prop("sign_board", Vector3(lane("ghost"), 0, 0), Vector3(1.2, 1.4, 0.2), true)
	var kit := Yard.new(world, 5)
	kit.drums(Vector3(lane("kit"), 0, 0), 5)
	kit.commit()
	_prop("lamp", Vector3(lane("shoot"), 0, 0), Vector3(0.3, 6, 0.3))
	for i in 5:
		_prop("crate", Vector3(lane("blast") + (i - 2) * 1.5, 0, 0), Vector3(1, 1, 1))
	_prop("crate", Vector3(lane("blast"), 0, 20), Vector3(1, 1, 1))
	_prop("lamp", Vector3(lane("room"), 0, 0), Vector3(0.3, 6, 0.3))
	_prop("lamp", Vector3(lane("room"), 0, -30), Vector3(0.3, 6, 0.3))

func ids(name: String) -> Array:
	return breaker.records.filter(func(r): return absf(r.center.x - lane(name)) < 12.0).map(func(r): return r.id)

func standing(name: String) -> int:
	return ids(name).filter(func(i): return breaker.records[i].alive).size()

func ray(name: String, mask := 0xFFFFFFFF, z := 0.0, high := 0.6) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(lane(name), high, z + 8), Vector3(lane(name), high, z - 1.0), mask)
	return world.get_world_3d().direct_space_state.intersect_ray(q)

# Drives vehicle `vid` down a lane at `speed` from 12 m short of the prop. Returns what happened.
func drive(vid: int, name: String, speed: float, seconds := 1.0, x_off := 0.0) -> Dictionary:
	var v = cars.by_id(vid)
	v.revive(Transform3D(Basis.IDENTITY, Vector3(lane(name) + x_off, v.spec.ride, 12.0)))
	v.health = v.spec.health
	v.velocity = Vector3(0, 0, -speed)
	var dt := 1.0 / Engine.physics_ticks_per_second
	var least := speed
	for i in int(seconds / dt):
		# Held at the entry speed until it is nearly there.
		if v.global_position.z > 5.0:
			v.velocity = Vector3(0, v.velocity.y, -speed)
		v.drive(dt, Vector2.ZERO, false, false)
		await physics_frame
		if v.global_position.z < 8.0:
			least = minf(least, -v.velocity.z)
	var out := {"z": v.global_position.z, "least": least, "speed": -v.velocity.z, "health": v.health, "spec": v.spec.health}
	v.velocity = Vector3.ZERO
	v.revive(Transform3D(Basis.IDENTITY, Vector3(-200 - vid * 8, v.spec.ride, 100)))
	return out

func mend() -> void:
	breaker.restore()
	await physics_frame
	await physics_frame

func _run() -> void:
	_build()
	breaker = Destruction.new()
	world.add_child(breaker)
	breaker.adopt(null, world)
	cars = Vehicles.new()
	root.add_child(cars)
	cars.setup(null, {"vehicle_spawns": [{"kind": "car", "pos": Vector3(-200, 0, 100)}, {"kind": "bike", "pos": Vector3(-208, 0, 100)}]})
	cars.breaker = breaker
	for i in 20: await physics_frame

	check(breaker.records.size() == 24, "24 props registered (%d), the wall is not one" % breaker.records.size())
	check(ids("kit").size() == 5 and breaker.records[ids("kit")[0]].spans.size() > 0, "a yard kit's drums are five props with their own geometry")

	# ---- streetlight
	var free: Dictionary = await drive(0, "lamp", 30.0, 1.0, 20.0)
	var roll: Dictionary = await drive(0, "cone", 20.0, 2.0, 20.0)
	var r: Dictionary = await drive(0, "lamp", 7.0, 2.0)
	check(standing("lamp") == 1, "a car nudging a streetlight leaves it standing")
	check(r.z > 0.5, "and is held off it (z %.1f)" % r.z)
	r = await drive(0, "lamp", 30.0)
	check(standing("lamp") == 0, "a car at speed takes a streetlight down")
	check(r.z < -6.0 and r.speed > free.speed * 0.7, "ploughs through without bouncing (z %.1f, %.1f m/s against %.1f free)" % [r.z, r.speed, free.speed])
	check(r.speed < free.speed - 1.5, "but loses some speed to it (%.1f m/s less)" % (free.speed - r.speed))
	check(r.health < r.spec, "and takes some damage (%.0f of %.0f)" % [r.health, r.spec])
	check(ray("lamp").is_empty(), "nothing is left where it stood")
	r = await drive(0, "lamp", 30.0)
	check(absf(r.speed - free.speed) < 0.5 and absf(r.z - free.z) < 0.5, "driving the same line again meets nothing (%.1f m/s)" % r.speed)
	await mend()
	check(standing("lamp") == 1 and not ray("lamp").is_empty(), "a new match stands it up again")
	r = await drive(1, "lamp", 20.0, 1.5)
	check(standing("lamp") == 1, "a bike is too light to take it at 20 m/s")
	r = await drive(1, "lamp", 36.0)
	check(standing("lamp") == 0, "and takes it at 36")
	await mend()

	# ---- light furniture
	r = await drive(0, "cone", 20.0, 2.0)
	check(standing("cone") == 0, "a row of cones is scattered (%d left)" % standing("cone"))
	check(r.least > roll.least - 2.0, "with hardly any loss of speed (lowest %.1f m/s against %.1f free)" % [r.least, roll.least])
	check(r.health >= r.spec, "and no damage")

	# ---- trees and walls
	await drive(0, "tree", 25.0)
	check(standing("tree") == 0, "a young tree goes over at 25 m/s")
	r = await drive(0, "tree_big", 30.0, 1.5)
	check(standing("tree_big") == 1 and r.z > 0.5, "a big tree stops a car at 30 m/s (z %.1f)" % r.z)
	r = await drive(0, "tree_big", 55.0)
	check(standing("tree_big") == 0, "and gives way to one flat out on boost")
	r = await drive(0, "wall", 45.0, 1.5)
	check(r.z > 1.0, "a concrete wall stops a car at 45 m/s and is not breakable (z %.1f)" % r.z)

	# ---- drawn-only furniture
	check(ray("ghost", 1).is_empty(), "a drawn-only sign is not in anybody's way on foot")
	check(not ray("ghost").is_empty(), "but shots find it")
	await drive(0, "ghost", 20.0)
	check(standing("ghost") == 0, "and a car knocks it flying")

	# ---- weapons
	var hit := ray("shoot")
	check(not hit.is_empty() and hit.collider.has_method("civilian_hurt") and hit.collider.alive, "a shot's ray finds a streetlight it can hurt")
	var shots := 0
	while standing("shoot") == 1 and shots < 100:
		hit.collider.civilian_hurt(14, Vector3(lane("shoot"), 1, 8))
		shots += 1
	check(shots >= 5 and shots <= 12, "rifle fire brings it down in %d rounds" % shots)
	await physics_frame
	check(ray("shoot").is_empty(), "and then shots go through")
	breaker.splash(Vector3(lane("blast"), 0.5, 1.0), 7.0, 100.0)
	check(standing("blast") == 1, "one rocket clears the five crates by it and not the one 20 m off (%d left)" % standing("blast"))
	await mend()
	var all := true
	for rec: Dictionary in breaker.records:
		all = all and rec.alive and rec.body.collision_layer == rec.layer and rec.shapes.all(func(s): return not s.disabled)
	check(all and breaker.broken == 0, "restore puts every prop and shape back")
	for cycle in 3:
		for rec: Dictionary in breaker.records:
			breaker.destroy(rec.id, Vector3.FORWARD, 20.0)
		await mend()
	check(breaker.records.size() == 24 and breaker.broken == 0 and breaker.debris.live.is_empty(), "three rounds of wrecking everything leave nothing behind")

	# ---- rooms
	var stand := Stand.new()
	breaker.game = stand
	var far: int = ids("room")[0]
	var near: int = ids("room")[1]
	var ask := {"t": "ih", "dx": far, "d": [0, 0, -1], "p": 30.0, "v": 0, "h": 6.0, "mid": 3, "a": 16}
	breaker.receive(ask, 2)
	breaker.receive(ask, 2)
	var told: Array = stand.mp.sent.filter(func(m): return m.t == "ia")
	check(not breaker.records[far].alive and told.size() == 1, "the host breaks a client's prop once and says so once")
	breaker.receive({"t": "ih", "dx": near, "d": [0, 0, -1], "p": 30.0, "mid": 2, "a": 16}, 2)
	breaker.receive({"t": "ih", "dx": near, "d": [0, 0, -1], "p": 30.0, "mid": 3, "a": 13}, 2)
	breaker.receive({"t": "ih", "dx": near, "d": [0, 0, -1], "p": 30.0, "mid": 3, "a": 16}, 9)
	check(breaker.records[near].alive, "messages from another match, another map or a stranger are ignored")
	stand.mp.sent.clear()
	breaker.share(2)
	check(stand.mp.sent.size() == 1 and stand.mp.sent[0].l == [far] and stand.mp.sent[0].to == 2, "a newcomer is told what lies broken")
	await mend()
	stand.mp.host = false
	stand.mp.sent.clear()
	breaker.hit(near, 500.0, Vector3.ZERO)
	check(breaker.records[near].alive and stand.mp.sent.size() == 1 and stand.mp.sent[0].t == "ih", "a client's gunfire is sent to the host, not applied")
	breaker.receive({"t": "ia", "dx": near, "d": [0, 0, -1], "p": 20.0, "mid": 3, "a": 16}, 1)
	check(not breaker.records[near].alive, "and the host's word breaks it")
	await mend()
	stand.mp.sent.clear()
	await drive(0, "room", 30.0)
	check(not breaker.records[near].alive or not breaker.records[far].alive, "a client's own car breaks what it hits at once")
	check(stand.mp.sent.any(func(m): return m.t == "ih" and m.has("d")) and not stand.mp.sent.any(func(m): return m.t == "ia"), "and tells the host")
	breaker.game = null

	if OS.get_environment("REDLINE") != "0":
		await _arena()
	print("RESULT destruction_check passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 and OS.get_environment("FORCE_FAIL") != "1" else 1)

# A real district through the real game.
func _arena() -> void:
	cars.queue_free()
	world.queue_free()
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	while game.warming or game.game_state != "title":
		await process_frame
	game.arena_choice = 16
	game.mp.vehicles_on = true
	game.mp.configure(false, 0, 0, false)
	game._build_arena()
	game._start_match()
	for i in 20: await physics_frame
	game.health = 100000
	var d = game.destruction
	var kinds := {}
	for rec: Dictionary in d.records:
		kinds[rec.kind] = int(kinds.get(rec.kind, 0)) + 1
	check(d.records.size() > 1000 and kinds.get("lamp", 0) > 100 and kinds.get("tree", 0) > 100 and kinds.get("fence", 0) > 100,
		"Redline City: %d breakable things, %d lamps, %d trees" % [d.records.size(), kinds.get("lamp", 0), kinds.get("tree", 0)])
	var drawn := 0
	for rec: Dictionary in d.records:
		if not rec.spans.is_empty() or not rec.pieces.is_empty():
			drawn += 1
	check(drawn == d.records.size(), "every one of them knows what it is drawn with")
	# The player's car at a lamp by the road, from whichever side is clear.
	var space: PhysicsDirectSpaceState3D = d.get_world_3d().direct_space_state
	var car = null
	for vehicle in game.riding.manager.all():
		if vehicle.kind == "car":
			car = vehicle
			break
	var taken := false
	for rec: Dictionary in d.records:
		if rec.kind != "lamp" or taken:
			continue
		for way: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
			var from: Vector3 = rec.base - way * 14.0 + Vector3.UP * 0.9
			var shape := BoxShape3D.new()
			shape.size = Vector3(3.0, 1.0, 3.0)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = shape
			q.transform.origin = from
			q.collision_mask = 1
			q.motion = way * 11.0
			if not space.intersect_shape(q, 1).is_empty() or space.cast_motion(q)[0] < 1.0:
				continue
			car.revive(Transform3D(Basis.looking_at(way), from - Vector3.UP * (0.9 - car.spec.ride)))
			car.velocity = way * 32.0
			var dt := 1.0 / Engine.physics_ticks_per_second
			for i in 45:
				car.drive(dt, Vector2(0, -1), false, false)
				await physics_frame
				if not rec.alive:
					break
			check(not rec.alive, "a car at speed takes down a Redline streetlight")
			check(Vector2(car.velocity.x, car.velocity.z).length() > 18.0, "and carries on (%.1f m/s)" % Vector2(car.velocity.x, car.velocity.z).length())
			taken = true
			break
	check(taken, "a streetlight with a clear run at it was found")
	var before: int = d.broken
	var crowded: Dictionary = d.records[0]
	for rec: Dictionary in d.records:
		if d.ids_near(rec.center, 6.0).size() > d.ids_near(crowded.center, 6.0).size():
			crowded = rec
	game.riding.splash(crowded.center, 7.0, 150.0, 0)
	check(d.broken - before >= 3, "an explosion among furniture breaks several (%d)" % (d.broken - before))
	game._reset_vehicles()
	await physics_frame
	check(d.broken == 0, "a new match puts Redline back together")
