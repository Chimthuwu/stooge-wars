extends "res://tools/hell_play.gd"
# Journey's built exterior (sky/hell_expanse.gd) and the parts of it that rearrange (sky/hell_reality.gd).
# Strict: exits 1 on a failed check, a stuck walker or a timeout.
#   godot --headless --path . --script res://tools/journey_world_check.gd
#
# 1. Structure: every place in the topology has collision where it is drawn; every waypoint of every
#    exterior route has a floor under it within half a metre; every authored layout of every sector keeps
#    the guardian reachable from every place; there is more than one way to her.
# 2. Change: a transformation asked for while the player stands where a span will turn is queued, not made;
#    it is made the moment they step clear; the span's collision is then where its stone is drawn (it
#    meets the other landing and the first is open air); repeated changes never go back to the layout
#    they just left; starting a new Journey puts every sector back.
# 3. Walking, with the real controller (move, sprint, jump), from the start of each route to its end:
#    the processional (Ossuary gate to the Chain Court), the cloister and the chain bridge, the causeway and
#    the gatehouse to the domain, the silk bridge and the hung line down to the Drowned Chamber, the
#    stepping stones, the Watching Spire's stones to its lookout, the Turning Choir in two arrangements,
#    and the hung line hauled up to the Brood Crown.
# HONEST LIMITS: the player is put at the start of each route (never moved during one), every encounter
# is marked done so that no fight is part of the walk, and the Ossuary gate is opened by the campaign's
# own reveal. Headless: it says nothing about how any of it looks.

var phase := "boot"
var walks: Array = []
var walk_name := ""
var wait := 0
var reality

func _physics_process(_delta: float) -> bool:
	if done:
		return false
	if game.warming:
		return false
	if w == null:
		if game.game_state != "title":
			return false
		game.arena_choice = game.JOURNEY
		game.mp.bot_count = 0
		game._build_arena()
		game._start_match()
		game.game_state = "playing"
		w = game.sky_world
		level = w.level
		campaign = w.campaign
		reality = level.reality
		wait = 60
		return false
	game.game_state = "playing"
	game.health = 100
	if Engine.get_physics_frames() > 900 * Engine.physics_ticks_per_second:
		_check(false, "finished in time (at %s)" % phase)
		_finish()
		return true
	if wait > 0:
		wait -= 1
		return false
	match phase:
		"boot":
			_structure()
			for e in campaign.encounters:
				e.done = true
			# Open the way out by the campaign's own reveal, as crossing the Ossuary's transept does.
			campaign.state = campaign.State.THRESHOLD
			campaign.reveal_hell()
			phase = "queue"
			wait = 120
		"queue":
			_queue_test()
		"queue2":
			_queue_after()
		"walks":
			_next_walk()
		"walking":
			if _walk():
				var far: Vector3 = route[-1]
				_check(_p().is_on_floor() and _p().global_position.distance_to(far) < 2.5, "walked %s to its end (at %s, end %s)" % [walk_name, _p().global_position - level.start, far - level.start])
				phase = "walks"
				wait = 10
	return false

# ---------------------------------------------------------------- structure

func _floor_at(p: Vector3, reach := 3.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * reach, p - Vector3.UP * reach, 1)
	q.exclude = [_p().get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)

func _structure() -> void:
	var g: Dictionary = level.graph
	_check(g.nodes.size() >= 15 and g.edges.size() >= 20, "the topology has places and ways (%d places, %d ways)" % [g.nodes.size(), g.edges.size()])
	for name in g.nodes:
		var at: Vector3 = g.nodes[name].at
		var hit := _floor_at(at, 1.5)
		_check(not hit.is_empty() and absf(hit.position.y - at.y) < 0.6, "the place %s is solid where it is drawn" % name)
	for key in ["viaduct", "east", "west", "south", "brood_stones", "spire_climb", "east_to_domain"]:
		var bad: Array = []
		for p in level.routes[key]:
			var hit := _floor_at(p, 1.2)
			if hit.is_empty() or absf(hit.position.y - p.y) > 0.6:
				bad.append(p - level.start)
		_check(bad.is_empty(), "every waypoint of %s has a floor under it %s" % [key, str(bad)])
	for id in reality.sectors:
		var s: Dictionary = reality.sectors[id]
		for n in s.layouts.size():
			_check(reality.valid(id, n), "%s layout %d keeps the guardian reachable from everywhere" % [id, n])
	# More than one way to the domain: cut the causeway and it is still reachable (through the choir).
	var cut: Array = level.graph.edges.filter(func(e): return e.a == "causeway" and e.b == "domain")
	level.graph.edges.erase(cut[0])
	var choir_ok := false
	for n in reality.sectors.choir.layouts.size():
		if reality.reaches("crypt", ["domain"], {"choir": n}):
			choir_ok = true
	level.graph.edges.append(cut[0])
	_check(choir_ok, "with the causeway gone, some arrangement of the choir still reaches the domain")
	_check(reality.layout_of("choir") == 0 and reality.layout_of("brood") == 0, "every sector starts in layout 0")

# ---------------------------------------------------------------- change

var asked := -1
var span_was := 0.0

func _queue_test() -> void:
	# Stand on the north span, about halfway out, and ask the choir to change.
	var s: Dictionary = reality.sectors.choir
	var span: Dictionary = s.elements[0]
	var heading: float = span.angle
	var on: Vector3 = span.at + Vector3(sin(heading), 0, cos(heading)) * 11.0
	_p().global_position = on + Vector3.UP * 0.3
	_p().velocity = Vector3.ZERO
	span_was = span.angle
	asked = reality.request_transform("choir")
	if OS.get_environment("DBG") != "":
		print("DBG on ", on - span.at, " heading ", heading, " endangers ", reality._endangers(span, float(span.states[1]), _p().global_position), " safe ", reality.safe_now(s, asked), " ppos ", _p().global_position - span.at)
	_check(asked > 0 and asked != 0, "the choir has a next layout to change to (%d)" % asked)
	phase = "queue2"
	wait = 90

var stepped := false
var settled_frames := 0

func _queue_after() -> void:
	var s: Dictionary = reality.sectors.choir
	var span: Dictionary = s.elements[0]
	if not stepped:
		_check(is_equal_approx(span.angle, span_was) and s.queued == asked, "standing on the span, the change waits (angle %.2f, queued %d)" % [span.angle, s.queued])
		_check(_p().global_position.y > span.at.y - 1.0, "and the player is still on it")
		# Step clear: onto the middle of the hub.
		_p().global_position = level.expanse.choir_center + Vector3(4, 0.3, 4)
		_p().velocity = Vector3.ZERO
		stepped = true
		wait = 10
		return
	if s.queued >= 0 or reality.moving:
		settled_frames += 1
		if settled_frames > 60 * 30:
			_check(false, "the change was made once the player was clear")
			_finish()
		return
	_check(reality.layout_of("choir") == asked, "once clear, the choir changed to layout %d" % asked)
	# Where the span now points, there is collision under the far end; where it pointed, there is none.
	var now: float = span.angle
	var tip_now: Vector3 = span.at + Vector3(sin(now), 0, cos(now)) * (span.length - 2.0)
	var tip_was: Vector3 = span.at + Vector3(sin(span_was), 0, cos(span_was)) * (span.length - 2.0)
	var hit_now := _floor_at(tip_now, 1.0)
	var hit_was := _floor_at(tip_was, 1.0)
	if OS.get_environment("DBG") != "":
		print("DBG tip ", tip_now - span.at, " hit ", hit_now, " body ", span.body, " rot ", span.body.rotation.y, " angle ", now)
	var changed := not is_equal_approx(now, span_was)
	_check(not changed or (not hit_now.is_empty() and hit_now.collider == span.body), "the span's collision is where its stone now is")
	_check(not changed or hit_was.is_empty(), "and where it was is open air")
	var before: int = reality.layout_of("choir")
	var again: int = reality.request_transform("choir")
	_check(again != before and again >= 0, "a second change chooses a different layout (%d -> %d)" % [before, again])
	# Leave the choir as layout 0 for the walks, by the same path the game uses on a new run.
	reality.reset()
	_check(reality.layout_of("choir") == 0 and reality.sectors.choir.queued == -1 and is_equal_approx(span.angle, float(span.states[0])), "reset puts the choir back to layout 0")
	_plan_walks()
	phase = "walks"
	wait = 20

# ---------------------------------------------------------------- walks

func P(x: float, y: float, z: float) -> Vector3:
	return level.at(x, y, z)

func _plan_walks() -> void:
	var hub: Vector3 = level.expanse.choir_center
	var span_mid := func(index: int, state: int) -> Vector3:
		var e: Dictionary = reality.sectors.choir.elements[index]
		var h: float = e.states[state]
		return e.at + Vector3(sin(h), 0, cos(h)) * 11.0
	walks = [
		["processional", P(18, 0, -136), level.routes.viaduct, "walk", ""],
		["east causeway and chain bridge", P(0, 0, 0), level.routes.east, "walk", ""],
		["south causeway to the domain", P(0, 0, 0), level.routes.south, "walk", ""],
		["silk bridge and hung line", P(0, 0, 0), level.routes.west, "course", ""],
		["brood stepping stones", P(-72, 0, 10), level.routes.brood_stones, "course", ""],
		["the Watching Spire", P(68, 0, -66), level.routes.spire_climb, "course", ""],
		["choir, layout 0: cloister to the domain", P(80, 0, 10), [P(80, 0, 16), level.routes.choir_n, span_mid.call(0, 0), hub, span_mid.call(1, 0), level.routes.choir_sw, P(22, 0, 133), P(10, 0, 150)], "walk", ""],
		["choir, layout 1: chain court to the gatehouse", P(146, 9, 10), [P(146, 9, 16), level.routes.choir_ne, span_mid.call(0, 1), hub, span_mid.call(1, 1), level.routes.choir_w, P(12, 0, 72), P(0, 0, 72)], "walk", "choir:1"],
		["hung line hauled up to the Brood Crown", P(-80, 0, 0), level.routes.brood_crown, "course", "brood:1"],
	]

func _next_walk() -> void:
	if OS.get_environment("ONLY") != "":
		walks = walks.filter(func(x): return (x[0] as String).begins_with(OS.get_environment("ONLY")))
	if walks.is_empty():
		_finish()
		return
	var spec: Array = walks.pop_front()
	walk_name = spec[0]
	if spec[4] != "":
		var parts: PackedStringArray = (spec[4] as String).split(":")
		var s: Dictionary = reality.sectors[parts[0]]
		reality._apply_now(s, int(parts[1]))
	_p().global_position = (spec[1] as Vector3) + Vector3.UP * 0.4
	_p().velocity = Vector3.ZERO
	_go((spec[2] as Array).duplicate(), spec[3])
	phase = "walking"
