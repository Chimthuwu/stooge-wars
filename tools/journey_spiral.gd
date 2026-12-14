extends "res://tools/hell_play.gd"
# Start on the domain floor and play every outer step. Sample the gate with
# physics rays throughout the run, including full cycles before the first jump.
var solid_seen := false
var clear_seen := false
var restored := false
var moving_seen := false

func _physics_process(_delta: float) -> bool:
	if game.warming or done:
		return false
	frame += 1
	if w == null:
		game.arena_choice = 11
		game._build_arena()
		game._start_match()
		game.game_state = "playing"
		w = game.sky_world
		level = w.level
		campaign = w.campaign
		campaign._guardian_falls()
		for e in campaign.encounters:
			e.done = true
		return false
	if frame < 500:
		return false
	var gate: Dictionary = level.ascent[5]
	var hit := _surface(gate)
	if gate.node.position.y < -6.9 and hit.is_empty():
		clear_seen = true
	if gate.node.position.y > -0.05 and not hit.is_empty() and hit.collider == gate.node:
		solid_seen = true
		restored = restored or clear_seen
	var shuttle: Dictionary = level.ascent[6]
	if shuttle.node.position.length()>1.5:
		var drift := _surface(shuttle)
		moving_seen = moving_seen or (not drift.is_empty() and drift.collider == shuttle.node)
	if frame == 1000:
		_check(solid_seen and clear_seen and restored, "gate ray hits before the drop, passes through and hits the restored slab")
		_check(moving_seen,"drifting collision follows the drawn slab")
		_p().global_position = level.ascent[0].top - Vector3.UP*2.0 + Vector3.LEFT*6
		_p().velocity = Vector3.ZERO
		var points: Array = []
		for step in level.ascent.slice(0,40):
			points.append(step.top)
		_go(points,"climb")
	if frame >= 1000:
		if frame % 600 == 0:
			print("SPIRAL step ",leg," height ",_p().global_position.y-level.start.y)
		if _walk():
			_check(_p().is_on_floor() and leg == 40,"all forty outer stones reached by controller")
			_finish()
			return true
		if frame > 60*210:
			_check(false,"spiral timed out at step %d" % leg)
			_finish()
			return true
	return false

func _surface(step: Dictionary) -> Dictionary:
	var centre: Vector3 = step.top + step.node.position
	var query := PhysicsRayQueryParameters3D.create(centre+Vector3.UP, centre-Vector3.UP)
	query.exclude = [_p().get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(query)
