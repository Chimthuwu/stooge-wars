extends SceneTree
# Halfmoon can be walked: over the bridges, up the moon's stair to its star, up on the crescents' roof and
# all the way round it, out of the water, out along every street, and in at every door.
#   godot --headless --path . --script res://tools/halfmoon_check.gd
const Half := preload("res://metro/halfmoon.gd")
var space: PhysicsDirectSpaceState3D
var q := PhysicsShapeQueryParameters3D.new()
var passed := 0
var failed := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(80.0).timeout.connect(func():
		print("RESULT halfmoon_check TIMED OUT")
		quit(1))

func check(ok: bool, what: String, more := "") -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what, "" if ok else "   " + more)
	if ok: passed += 1
	else: failed += 1

func _run() -> void:
	# The solid tiles alone: everything a walker can touch, without the rest of the game.
	var ground := StaticBody3D.new()
	root.add_child(ground)
	for id in ["halfmoon", "streets"]:
		var facts: Dictionary = load("res://metro/%s_facts.res" % id).get_meta("facts")
		for row: Array in facts.tiles:
			if not row[1] or not Half.AREA.grow(80.0).has_point(Vector2(row[0]) * 64.0): continue
			var shape := CollisionShape3D.new()
			shape.shape = load("res://metro/tiles/%s/solid_%d_%d.res" % [id, row[0].x, row[0].y])
			ground.add_child(shape)
	for i in 4: await physics_frame
	space = root.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.34
	body.height = 1.5
	q.shape = body
	q.collision_mask = 1
	for a in [-90.0, 90.0, 180.0]:
		var b := deg_to_rad(a)
		_walk("bridge at %d" % a, [Half.at3(60, b), Half.at3(34.4, b, 2.6), Half.at3(12.5, b)], 2.0)
	# Up the moon.
	var mast: Vector2 = Half.C + Half._side() * 8.2
	var start := Half._foot()
	var star: Vector2 = Half.C + Half._along() * 3.6
	var up: Array = []
	for i in 61:
		var a := start + TAU * i / 12.0
		up.append(Vector3(mast.x + cos(a) * 2.2, 0.03 + 21.57 * i / 60.0, mast.y + sin(a) * 2.2))
	var over := Vector2(cos(start), sin(start)).orthogonal() * -1.0
	for off in [[2.2, 1.25], [4.6, 1.25]]:
		var p: Vector2 = mast + Vector2(cos(start), sin(start)) * off[0] + over * off[1]
		up.append(Vector3(p.x, 21.6, p.y))
	up.append(Vector3(star.x, 21.6, star.y))
	_walk("the moon's stair and its star", up, 0.7)
	# The roof.
	for s: Array in Half.STAIRS:
		var a := deg_to_rad(s[0])
		var o := func(x: float, z: float, y: float) -> Vector3: return Half.at3(z, a, y) + Vector3(-sin(a), 0, cos(a)) * -s[1] * x
		_walk("stair to the roof at %d" % s[0], [o.call(4.6, 92.0, 0.0), o.call(4.6, 94.4, 0.03), o.call(4.6, 109.0, 7.5), o.call(4.6, 110.4, 7.5), o.call(1.6, 110.4, 7.5), o.call(1.6, 109.0, 7.5), o.call(1.6, 94.4, 15.0), o.call(1.6, 91.5, 15.0), o.call(-3.0, 90.6, 15.0)], 0.7)
	var round_: Array = []
	for c: Array in [[-83.0, -11.5], [11.5, 83.0], [101.0, 178.3], [193.3, 259.0]]:      # straight over the gates between them
		for i in 31: round_.append(Half.at3(Half.WALK_R, deg_to_rad(lerpf(c[0], c[1], i / 30.0)), 15.0))
	round_.append(round_[0])
	_walk("all the way round the roof", round_, 1.0)
	for a in [30.0, 140.0, 250.0]: _walk("out of the water at %d" % a, [Half.at3(33.0, deg_to_rad(a), -4.2), Half.at3(40.0, deg_to_rad(a), -2.8), Half.at3(54.0, deg_to_rad(a), 0.0), Half.at3(56.0, deg_to_rad(a), 0.0)], 1.2)
	for ray: Array in Half.RAYS:
		var from: Vector2 = ray[1][0]
		var to: Vector2 = ray[1][1]
		var d := (to - from).normalized()
		_walk(ray[0], [Vector3(from.x, 0, from.y), Vector3(to.x, 0, to.y) + Vector3(d.x, 0, d.y) * (6.0 if absf(d.x) < 0.6 or to.x < -1000.0 else -2.0)], 1.2)
	var arcade: Array = []
	for i in 36: arcade.append(Half.at3(89.0, deg_to_rad(-83.0 + 71.0 * i / 35.0), 0.0))
	_walk("under the arcade", arcade, 1.0)
	var doors := 0
	var shut: Array = []
	for line in FileAccess.get_file_as_string("res://metro/tiles/halfmoon_doors.txt").split("\n", false):
		var v := line.split_floats(" ")
		doors += 1
		q.transform.origin = Vector3(v[0], 1.3, v[1])
		if not space.intersect_shape(q, 1).is_empty(): shut.append(line)
	check(doors > 25 and shut.is_empty(), "%d doors have room before them" % doors, str(shut))
	var info: Dictionary = Half.info()
	var lost: Array = []
	for p: Dictionary in info.pickups:
		q.transform.origin = p.pos + Vector3.UP * 0.55
		if not space.intersect_shape(q, 1).is_empty() or space.intersect_ray(PhysicsRayQueryParameters3D.create(p.pos, p.pos + Vector3.DOWN * 1.6)).is_empty(): lost.append(p.pos.round())
	check(lost.is_empty(), "everything lying about can be picked up", str(lost))
	print("RESULT halfmoon_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func _walk(what: String, way: Array, step: float) -> void:
	var trouble: Array = []
	var was := NAN
	for i in way.size() - 1:
		var n := maxi(1, ceili(way[i].distance_to(way[i + 1]) / step))
		for j in n:
			var p: Vector3 = way[i].lerp(way[i + 1], float(j) / n)
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.3, p - Vector3.UP * 1.6, 1))
			if down.is_empty():
				trouble.append("no floor at %s" % p.snapped(Vector3.ONE * 0.1))
				continue
			q.transform.origin = down.position + Vector3.UP * 1.28
			if not space.intersect_shape(q, 1).is_empty(): trouble.append("blocked at %s" % p.snapped(Vector3.ONE * 0.1))
			elif not is_nan(was) and absf(down.position.y - was) > step * 0.75 + 0.1: trouble.append("a step of %.1f at %s" % [down.position.y - was, p.snapped(Vector3.ONE * 0.1)])
			was = down.position.y
	check(trouble.is_empty(), what, "%d: %s" % [trouble.size(), str(trouble.slice(0, 6))])
