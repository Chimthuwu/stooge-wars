extends "res://tools/hell_play.gd"
# Each fixture starts at a fork. No repositioning between the split and its far deck.
var cases := [[4,"shaft"],[10,"shaft"],[16,"shaft"],[5,"lower"],[8,"lower"],[14,"lower"],[8,"course"],[14,"course"],[11,"course"],[2,"course"],[5,"course"],[9,"rib"],[19,"rib"],[29,"rib"]]
var case_index := 0
var settling := 0

func _physics_process(_delta: float) -> bool:
	if game.warming or done:
		return false
	if w == null:
		game.arena_choice = 11
		game._build_arena()
		game._start_match()
		game.game_state = "playing"
		w = game.sky_world
		campaign = w.campaign
		level = w.level
		campaign.raise_ascent()
		campaign.stage = "ascent"
		campaign.state = campaign.State.ASCENT
		for i in range(1,17):
			campaign._raise_stage(i)
		for e in campaign.encounters:
			e.done = true
		settling = 450
	if settling > 0:
		settling -= 1
		if settling == 0:
			var branch: Array = cases[case_index]
			k = branch[0]
			var points: Array = level.routes["%s %d" % [branch[1],k]].duplicate()
			var start: Vector3 = level.stages[k-1].top if branch[1] != "rib" else level.ascent[k].top
			if branch[1] == "shaft":
				start = level.stages[k-2].top
			if branch[1] == "rib":
				# The third rib sits directly inside the third outer step: straight out and two metres
				# down, where four steps on was eleven metres of open air.
				points.append(level.ascent[k+3].top)
			_p().global_position = start + Vector3.UP*0.2
			_p().velocity = Vector3.ZERO
			_go(points, "course")
		return false
	game.health = 100
	if _walk():
		var far: Vector3 = route[-1]
		_check(_p().is_on_floor() and _p().global_position.distance_to(far)<2 and not game.grapple_unlocked, "fork %d %s reaches its exit on foot" % [k,cases[case_index][1]])
		case_index += 1
		if case_index == cases.size():
			_finish()
			return true
		settling = 2
	return false
