extends SceneTree

const Crowd = preload("res://civilians.gd")
const Fighter = preload("res://fighter.gd")

func _initialize() -> void:
	call_deferred("check")

func check() -> void:
	var a = Crowd.new()
	var b = Crowd.new()
	root.add_child(a)
	root.add_child(b)
	var look = Fighter.clean([])
	for crowd in [a, b]:
		crowd.add("work", look, Vector3.ZERO, 0.0)
		crowd.sit(look, Vector3(2, 0.5, 0), 0.0, true)
	assert(a.people[0].number == b.people[0].number)
	assert(a.people[1].number == b.people[1].number)
	b.kill(a.people[1].number)
	assert(b.dead_numbers() == [1])
	b.kill(-1)
	b.kill(2)
	assert(b.dead_numbers() == [1])
	a.alarm(Vector3.ZERO, 5.0)
	assert(a.people[1].flee > 0.0)
	a._physics_process(0.1)
	assert(a.people[1].seated < 1.0)
	assert(a.people[1].strayed.length() <= 14.0)
	for i in 30:
		a._physics_process(0.1)
	# Stood up after the fright: on the floor under the 0.5 m seat's stool, not on top of it.
	assert(absf(a.people[1].position.y - (0.5 - 0.55)) < 0.01)
	a.reset()
	assert(a.people[1].seated == 1.0 and a.people[1].alive)
	# A stroll in any direction swings the legs fore and aft.
	for way in [Vector3.FORWARD, Vector3.RIGHT]:
		var walker = a.add("idle", look, Vector3(5, 0, 5), atan2(-way.x, -way.z))
		var most := 0.0
		for i in 90:
			Fighter.animate(walker.parts, walker.state, way * 1.4, 1.0 / 60.0, 0.0)
			most = maxf(most, absf(walker.parts.l_hip.rotation.x))
		assert(most > 0.25)
	print("civilian routines and stable IDs: OK")
	quit()
