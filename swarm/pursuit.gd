extends RefCounted
# Aiming point for pursuit only. Bites and charges still use the actual victim.
static func intercept(at: Vector3, target: Vector3, motion: Vector3, lane: int) -> Vector3:
	var to := target - at
	to.y = 0.0
	var gap := to.length()
	if lane == 0 or gap < 4.0 or gap > 35.0: return target
	motion.y = 0.0
	var along := motion.normalized() if motion.length_squared() > 2.25 else to / gap
	var lead := motion.limit_length(9.0) * (0.75 if absi(lane) == 2 else 0.38)
	var side := along.cross(Vector3.UP) * lane * minf(2.35, gap * 0.18)
	return target + (side + lead) * smoothstep(4.0, 10.0, gap)

# Only commit to a ledge with a reachable landing on solid ground. A
# parapet may be hopped, but never a full-height wall or a bottomless pit.
static func drop_point(actor: CharacterBody3D, target: Vector3, floor_limit: float) -> Vector3:
	var foot := actor.global_position
	var way := target - foot
	if way.y > -2.4 or way.y < -17.0 or not actor.is_on_floor(): return Vector3.INF
	way.y = 0.0
	var gap := way.length()
	if gap < 0.75 or gap > 26.0: return Vector3.INF
	var end := foot + way.normalized() * minf(gap, 5.5)
	var space := actor.get_world_3d().direct_space_state
	var high := Vector3.UP * 1.48
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + high, end + high, 1)).is_empty():
		return Vector3.INF
	var land := space.intersect_ray(PhysicsRayQueryParameters3D.create(end + high, end + Vector3.DOWN * 17.0, 1))
	if land.is_empty() or land.normal.y < 0.72: return Vector3.INF
	var point: Vector3 = land.position
	if point.y <= floor_limit or foot.y - point.y < 2.0 or absf(point.y - target.y) > 2.0: return Vector3.INF
	if actor.velocity.y <= 0.0:
		var shin := foot + Vector3.UP * 0.42
		var rail := space.intersect_ray(PhysicsRayQueryParameters3D.create(shin, shin + way.normalized() * 1.35, 1))
		if not rail.is_empty(): actor.velocity.y = 8.4
	return point
