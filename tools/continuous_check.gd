extends "res://tools/hell_play.gd"
# Start at each junction. From there movement is driven by the normal input actions.
var wait_frames := 0
var test := 0
var deadline := 0
var lifts

func _physics_process(_dt: float) -> bool:
	if game.warming or done:
		return false
	if not w:
		game.arena_choice = game.JOURNEY
		game._build_arena()
		game._start_match()
		game.game_state = "playing"
		w = game.sky_world
		campaign = w.campaign
		level = w.level
		lifts = level.alternatives
		_check(not lifts.opened and w.districts.street.is_empty(), "guardian seals both alternatives and city stairs")
		for e in campaign.encounters:
			e.done = true
		campaign._guardian_falls()
		for i in range(1,21):
			campaign._raise_stage(i)
		_check(lifts.opened and lifts.lifts.size()==6 and lifts.sliders.size()==7, "both paths open with the guardian")
		wait_frames = 150
		return false
	game.health=100
	if wait_frames>0:
		wait_frames-=1
		if wait_frames==0:
			_release()
			_p().velocity=Vector3.ZERO
			if test==0:
				_p().position=w.depths.zero+Vector3.UP*0.2
			elif test==1:
				_p().position=lifts.spires[0]+Vector3.UP*0.2
				_go(lifts.hops[0].duplicate(),"course")
			else:
				var l:Dictionary=lifts.lifts[0]
				_p().position=Vector3(l.x,l.lo+0.2,l.z)
			deadline=Engine.get_physics_frames()+2200
		return false
	if Engine.get_physics_frames()>deadline:
		_check(false,"timeout %d at %s leg %s"%[test,_p().position,leg])
		_finish()
		return true
	if test==0:
		if not campaign.arrived:
			return false
		if route.is_empty():
			_check(game.grapple_unlocked and w.districts.sites.size()==9 and w.districts.launches.size()==4,"Platform 0 opens city in same scene")
			_go(w.districts.street.duplicate(),"course")
		if _walk():
			_check(_p().is_on_floor(),"jumped street route from Platform 0 to transfer")
			test+=1
			wait_frames=3
	elif test==1:
		if _launched():
			_check(true,"traversed first spire including its moving stone")
			test+=1
			wait_frames=3
		elif not _wait_for_slider():
			_walk()
	else:
		if _p().position.y>=lifts.lifts[0].hi-0.2:
			_check(lifts.on_lift(0,_p().position),"passage lift carries the controller 365 metres")
			_finish()
			return true
	return false

# The walker aims at where the sliding stone will be a moment from now, as a player leads a moving
# target, and from the stone before it only jumps while the stone is near an end of its travel (slow).
var slider_waypoints := {}
func _wait_for_slider() -> bool:
	if leg >= route.size():
		return false
	for s in lifts.sliders:
		var key: int = leg
		if not slider_waypoints.has(key) and route[leg].distance_to(s.origin) < 0.5:
			slider_waypoints[key] = s
		if slider_waypoints.get(key) != s:
			continue
		var t: float = lifts.clock + 0.4
		route[leg] = s.origin + s.axis * s.reach * sin(t * TAU / s.period)
		var now: float = sin(lifts.clock * TAU / s.period)
		if _p().is_on_floor() and _p().global_position.distance_to(route[leg]) > 3.0 and absf(now) < 0.85:
			_release()
			_p().velocity.x = 0.0
			_p().velocity.z = 0.0
			return true
	return false
