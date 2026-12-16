extends SceneTree
# Crawling Out of Hell, played with the real controller: the player is only ever put on the throne
# platform by starting the match; everything after that is walking (move_forward, sprint, jump taps),
# aiming and firing. Strict: exits 1 on a failed check, a timeout, a stuck walker or when nothing ran.
#   godot --headless --path . --script res://tools/hell_play.gd
#
# Walks the Undercrypt, fights through the Ossuary and crosses the threshold,
# takes the viaduct to the elite, kills the Archfiend and climbs to platform zero.
# HONEST LIMITS: health is topped up every frame so the fights can be finished (damage taken is
# counted first), shots are fired with the game's own fire function rather than a mouse click, and the
# walker follows the level's own waypoints. The player is never teleported. Headless: it says
# nothing about how any of it looks or feels.

var game: Node
var w
var level
var campaign
var frame := 0
var passed := 0
var failed := 0
var stage := "start"
var route: Array = []
var leg := 0
var began := 0
var stuck_since := 0
var last_progress := 0.0
var jump_phase := 0
var damage_seen := 0
var min_health := 100
var picks_before := 0
var fire_gap := 0
var fought := ""
var killed_names: Array = []
var best_ascent := 0
var checks_done := {}
var picks_max := 0
var p00 := 0
var done := false
var k := 0
var summit_checked := false
var locked_throughout := true
var stage_cleared := 0

func _initialize() -> void:
	game = (load("res://Main.tscn") as PackedScene).instantiate()
	root.add_child(game)

func _check(ok: bool, what: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", what)
	if ok:
		passed += 1
	else:
		failed += 1

func _finish() -> void:
	if done:
		return
	done = true
	_release()
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
	print("RESULT %s passed=%d failed=%d" % [get_script().resource_path.get_file().get_basename(), passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

# The Depths turns the controls round between platforms -400 and -600 (depths.reverses): there the
# walker turns its back on where it wants to go, as a player would have to learn to.
func _flip() -> float:
	return PI if w.depths.reverses(_p().global_position) else 0.0

func _release() -> void:
	for action in ["move_forward", "move_back", "sprint", "jump"]:
		Input.action_release(action)

func _elapsed() -> float:
	return float(Engine.get_physics_frames() - began) / Engine.physics_ticks_per_second

func _p() -> CharacterBody3D:
	return game.player

# ---------------------------------------------------------------- walking

func _go(points: Array, next_stage: String) -> void:
	route = points
	leg = 0
	stage = next_stage
	began = Engine.get_physics_frames()
	last_progress = 0.0
	stuck_since = Engine.get_physics_frames()

# Floor under a point a little ahead of the feet?
func _ground_ahead(distance: float) -> bool:
	var p := _p()
	var ahead := p.global_position + (-p.global_transform.basis.z).rotated(Vector3.UP,_flip()) * distance
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.5, ahead - Vector3.UP * 2.2)
	query.exclude = [p.get_rid()]
	return not game.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

# One physics frame of walking toward the current waypoint. Returns true when the route is done.
var rejoins := 0
func _march_points() -> Array:
	var points: Array = []
	for step in level.ascent:
		points.append(step.top)
	points.insert(points.size() - 1, level.ascent[-1].top + Vector3(-5.0, 0, 0))
	return points

func _walk() -> bool:
	var p := _p()
	# A melee hit can throw the walker behind a previously rounded corner.
	# Recover the route when the current waypoint is no longer in sight.
	if stage == "tunnel" and leg > 1 and Engine.get_physics_frames() - stuck_since > 120:
		var query := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP, route[leg] + Vector3.UP)
		query.exclude = [p.get_rid()]
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider is StaticBody3D:
			var best: float = p.global_position.distance_to(route[leg])
			var previous_leg := leg
			for i in range(leg):
				var distance: float = p.global_position.distance_to(route[i])
				if distance + 2 < best:
					best = distance
					leg = i
			if previous_leg != leg:
				last_progress = 0
				stuck_since = Engine.get_physics_frames()
	# On the march, always head for the next stone above the feet: a fall is then walked again from
	# whatever it landed on, and a step that has let go is waited out from the step below it (never from
	# underneath it, where waiting would only keep the walker on the floor forever).
	var target: Vector3 = route[leg]
	if stage == "climb" and leg < level.ascent.size()-1:
		var step: Dictionary = level.ascent[leg]
		target += step.node.position
		if p.is_on_floor() and target.y - p.global_position.y > 4.2:
			# A missed jump can land several turns down. Read the solid ledge
			# beneath the feet before choosing the next jump.
			var nearest := 0
			var distance := INF
			for j in range(leg):
				var lower: Dictionary = level.ascent[j]
				var offset: Vector3 = lower.top + lower.node.position - p.global_position
				if absf(offset.y) < 1.8 and offset.length() < distance:
					distance = offset.length()
					nearest = j + 1
			leg = nearest
			return false
	# On the march: a stone that is dipping cannot be waited out from underneath it, so a walker that
	# and a walker that has ended up directly under the waypoint (the step let go while it stood there)
	# goes back one waypoint and climbs again rather than standing under it forever.
	if stage == "climb" and p.is_on_floor():
		var d_here := target - p.global_position
		if Vector2(d_here.x, d_here.z).length() < 2.0 and d_here.y > 3.0 and leg > 0:
			leg -= 1
			jump_phase = 0
			return false
		if _gate_shut(route[leg]):
			_release()
			jump_phase = 0
			return false
	var d := target - p.global_position
	var flat := Vector2(d.x, d.z).length()
	var careful := stage in ["course", "climb","pad","take"]
	if flat < (0.9 if leg == route.size() - 1 else 1.6) and absf(d.y) < 3.0 and (not careful or p.is_on_floor()):
		leg += 1
		last_progress = 0.0
		stuck_since = Engine.get_physics_frames()
		if leg >= route.size():
			_release()
			return true
		return false
	p.rotation.y = atan2(-d.x, -d.z) + _flip()
	game.camera.rotation.x = 0.0
	Input.action_press("move_forward")
	if careful:
		Input.action_release("sprint")
		Input.action_release("move_back")
		if not p.is_on_floor():
			# Come down on it rather than over it.
			var closing := Vector2(p.velocity.x, p.velocity.z).dot(Vector2(d.x, d.z).normalized())
			if flat < closing * 0.3:
				Input.action_release("move_forward")
				if flat < closing * 0.15:
					Input.action_press("move_back")
	else:
		Input.action_press("sprint")
	# Jumping: a tap when the ground ends ahead or the next step is higher; a second tap in the air if
	# still falling short. A tap is two frames (press, then release) so the game sees a fresh press.
	var wants := false
	if p.is_on_floor():
		# (On a level stretch, run to the edge first, as a player would.)
		wants = (not _ground_ahead(1.0) or (d.y > 0.6 and flat < (8.5 if stage == "climb" else 6.0))) if careful else ((not _ground_ahead(2.2)) or d.y > 0.6)
		jump_phase = 0
	else:
		wants = p.velocity.y < 0.5 and flat > 2.5 and (d.y > -1.0 or not _ground_ahead(1.2))
	if OS.get_environment("TRACE") != "" and stage == OS.get_environment("TRACE") and Engine.get_physics_frames() % 4 == 0:
		print("TRACE leg ", leg, " pos ", p.global_position - level.start, " vel ", p.velocity, " floor ", p.is_on_floor(), " wants ", wants, " phase ", jump_phase)
	if wants and jump_phase == 0:
		Input.action_press("jump")
		jump_phase = 1
	elif jump_phase == 1:
		Input.action_release("jump")
		jump_phase = 2 if not p.is_on_floor() else 0
	elif jump_phase == 2 and p.is_on_floor():
		jump_phase = 0
	# Progress watchdog: coming nearer the waypoint, or any climb, within 10 s of game time.
	var score := -flat + maxf(0.0, p.global_position.y - (target.y - 3.0)) * 0.0
	if score > last_progress + 0.5 or last_progress == 0.0:
		last_progress = score
		stuck_since = Engine.get_physics_frames()
	elif float(Engine.get_physics_frames() - stuck_since) / Engine.physics_ticks_per_second > (20.0 if stage == "climb" else 12.0):
		_check(false, "walker stuck at waypoint %d of %s (at %s, wants %s, floor %s, vel %s, ground ahead %s)" % [leg, stage, _p().global_position, target, _p().is_on_floor(), _p().velocity, _ground_ahead(1.6)])
		_finish()
		return false
	return false

# ---------------------------------------------------------------- fighting

func _nearest_creature(reach: float) -> Dictionary:
	var best: Dictionary = {}
	var near := reach
	# The landings' hell monkeys are solid and shove: the player shoots them like anything else.
	var pool: Array = w.critters.alive.duplicate()
	for ape in get_nodes_in_group("sky_creatures"):
		if is_instance_valid(ape) and ape.hp > 0.0 and not ape.is_queued_for_deletion():
			pool.append({"node": ape})
	for entry in pool:
		if not is_instance_valid(entry.node):
			continue
		var distance: float = entry.node.global_position.distance_to(_p().global_position)
		if distance < near:
			var sight := PhysicsRayQueryParameters3D.create(game.camera.global_position,entry.node.global_position + Vector3.UP * 0.1)
			sight.exclude = [_p().get_rid()]
			var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(sight)
			if not hit.is_empty() and hit.collider is StaticBody3D:
				continue
			near = distance
			best = entry
	return best

# Face the nearest creature and fire at it. Returns true while there is one to fight.
func _fight(reach: float) -> bool:
	var target := _nearest_creature(reach)
	if target.is_empty():
		return false
	# The walking watchdog measures walking: a fight (and a shove in it) starts its clock again.
	stuck_since = Engine.get_physics_frames()
	last_progress = 0.0
	_release()
	var p := _p()
	var aim: Vector3 = target.node.global_position + Vector3.UP * (1.2 if target.node.is_in_group("sky_creatures") else 0.1)
	var d: Vector3 = aim - game.camera.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	game.camera.rotation.x = asin(clampf(d.y / d.length(), -1.0, 1.0))
	# On the climb, back to the rifle: the portal gun found on the way hurts nothing.
	if stage in ["sfight","course","pad"]:
		game.selected_weapon = 0
	fire_gap += 1
	if fire_gap >= 6:
		fire_gap = 0
		game._fire_selected()
	return true

# A shove is a traversal event. Countersteer on takeoff, then use the
# physical lift beneath the nearer rim if the deck has already been lost.
var recovery_lift := Vector3.INF
var recovery_ascending := false
var recovery_ticks := 0

func _steer(at: Vector3) -> void:
	var player := _p()
	var d := at-player.global_position
	_release()
	if Vector2(d.x,d.z).length() > 1.0:
		player.rotation.y = atan2(-d.x,-d.z)+_flip()
		Input.action_press("move_forward")

func _recover_deck() -> bool:
	if k < 1 or stage not in ["sfight","course","pad","take"]:
		return false
	var player := _p()
	var deck: Vector3 = level.stages[k-1].top
	var height := player.global_position.y-deck.y
	# A miss through the launch opening can carry the player all the
	# way to the preceding deck. Resume its pad/course with real input.
	if height < -112 and campaign.current_landing > 0 and campaign.current_landing < k and player.is_on_floor():
		k = campaign.current_landing
		recovery_lift = Vector3.INF
		recovery_ascending = false
		recovery_ticks = 0
		stage = "sfight"
		began = Engine.get_physics_frames()
		_release()
		return true
	if recovery_lift == Vector3.INF and height >= -3.0:
		if stage == "sfight" and not player.is_on_floor() and player.velocity.y > 0:
			_steer(deck)
			return true
		return false
	recovery_ticks += 1
	# Shoved off a rim: fall without steering until something catches you, as a player would. Steering
	# across under the deck for a gallery lift on its far side only carried the walker past the landing
	# below.
	if stage == "sfight" and not player.is_on_floor() and not recovery_ascending and player.velocity.y < 0.0 and recovery_lift == Vector3.INF:
		_release()
		return true
	if recovery_ticks > 3600:
		_check(false,"could not regain landing %d from %s" % [k,player.global_position-deck])
		_finish()
		return true
	var tier := 1 if height < -49.0 else 0
	var gallery: Dictionary = level.recovery[k-1][tier]
	if recovery_lift == Vector3.INF or (not recovery_ascending and recovery_lift.y > player.global_position.y+3):
		recovery_lift = gallery.lift
		for candidate: Vector3 in gallery.lifts:
			if candidate.distance_squared_to(player.global_position)<recovery_lift.distance_squared_to(player.global_position):
				recovery_lift = candidate
	if player.velocity.y > 30:
		recovery_ascending = true
	if recovery_ascending:
		var upper: Vector3 = level.recovery[k-1][0].lift
		var goal := upper if recovery_lift.y < upper.y-5 else deck
		_steer(goal if player.global_position.y > goal.y+1 or player.velocity.y < 0 else recovery_lift)
		if player.is_on_floor():
			recovery_ascending = false
			recovery_lift = Vector3.INF
			if height > -2:
				recovery_ticks = 0
				stage = "sfight"
				began = Engine.get_physics_frames()
	else:
		_steer(recovery_lift)
	return true

func _keep_alive() -> void:
	if OS.get_environment("TRACE1") != "" and Engine.get_physics_frames() % 120 == 0:
		var line := "TRACE1 %s pos %s" % [stage, str(_p().global_position - level.start)]
		for e in w.critters.alive:
			if is_instance_valid(e.node):
				line += " | %s hp %s %s d%.0f" % [e.get("kind", "?"), str(e.get("hp", "?")), str(e.get("state", "")), e.node.global_position.distance_to(_p().global_position)]
		print(line)
	picks_max = maxi(picks_max, _picked())
	if game.health < min_health:
		min_health = game.health
	if game.health < 100:
		damage_seen += 100 - game.health
		game.health = 100

# ---------------------------------------------------------------- the run

# A windowed natural-input run can save first-person evidence. The camera and
# character keep following the very same inputs used by the strict run.
var pad_misses := 0
var touched := -1              # physics frame the flight first touched down, for the campaign's tick
var capture_dir := OS.get_environment("HELL_CAPTURE")
var captured := {}
var crossed_sealed := false
var reveal_flash := false
var reveal_thunder := false

func _record(label: String) -> void:
	if capture_dir.is_empty() or captured.has(label): return
	captured[label] = true
	DirAccess.make_dir_recursive_absolute(capture_dir)
	RenderingServer.force_draw(false)
	var photo := root.get_texture().get_image()
	_check(photo != null and photo.save_png(capture_dir.path_join(label+".png")) == OK,"saved player-camera frame "+label)

func _observe() -> void:
	if capture_dir.is_empty(): return
	var rel: Vector3 = _p().global_position-level.start
	if stage=="settle": _record("01-awakening")
	if stage=="tunnel":
		if rel.z < -18: _record("02-passage")
		if w.psychosis.active=="watcher" and w.psychosis.remaining<1.4: _record("03-watcher")
		if w.psychosis.active=="ceiling" and w.psychosis.remaining<1.35: _record("04-ceiling")
		if fought=="tunnel" and fire_gap>1: _record("05-encounter")
	if campaign.state == campaign.State.THRESHOLD: _record("06-sealed-gate")
	if w.weather.profile==w.weather.Profile.HELL_REVEAL and w.weather.flash>0.22: _record("07-reveal-strike")
	if stage=="east" and rel.x>38 and w.weather.flash<0.025: _record("08-overlook")
	if campaign.arrived: _record("09-arrival")

var hop := 0
var hooked := false
var courses_walked := {}
var started := false

func _physics_process(_delta: float) -> bool:
	if done:
		return false
	if not started:
		# As hell_check does: build and start once the game has finished warming up.
		if game.warming or game.game_state != "title":
			return false
		started = true
		game.arena_choice = game.JOURNEY
		game.mp.bot_count = 0
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		game.game_state = "playing"
		frame = 0
		return false
	frame += 1
	if OS.get_environment("TRACE0") != "" and frame < 30:
		print("P00 ", frame, " ", game.player.global_position, " floor ", game.player.is_on_floor())
	if frame < 40:
		return false
	if w == null:
		w = game.sky_world
		game.game_state = "playing"
		level = w.level
		print("MOON ", w.moon, " home ", w.home, " zero ", w.depths.zero, " stage19 ", level.stages[18].top)
		campaign = w.campaign
		stage = "settle"
		began = Engine.get_physics_frames()
		return false
	game.game_state = "playing"
	if OS.get_environment("TRACE0") != "" and Engine.get_physics_frames() < 140:
		print("P0 ", Engine.get_physics_frames(), " ", _p().global_position, " floor ", _p().is_on_floor(), " vel ", _p().velocity)
	_keep_alive()
	_observe()
	if campaign.state == campaign.State.THRESHOLD:
		crossed_sealed = not w.horizon.visible and not w.weather.rain.emitting
	if w.weather.profile == w.weather.Profile.HELL_REVEAL:
		reveal_flash = reveal_flash or (w.weather.flash > 0.1 and w.weather.last_strike_kind == "rare")
		reveal_thunder = reveal_thunder or w.weather.last_sound.begins_with("thunder")

	if OS.get_environment("TRACE") != "" and Engine.get_physics_frames() % 120 == 0:
		print("T ", stage, " t=", snappedf(_elapsed(), 0.1), " pos ", _p().global_position - level.start, " alive ", w.critters.alive.map(func(e): return [e.name, snapped(e.hp, 0.1), e.node.global_position - level.start]))
	if Engine.get_physics_frames() > 3000 * Engine.physics_ticks_per_second:
		_check(false, "the whole run finished in time (stage %s)" % stage)
		_finish()
		return true
	if _recover_deck():
		return done
	match stage:
		"settle":
			if _elapsed() > 1.0:
				_check(_p().is_on_floor(), "the match starts with the player standing on the throne platform")
				var s: Vector3 = _p().global_position
				_check(absf(s.y - level.start.y) < 0.5, "at the start location (platform -1000)")
				_check(not game.grapple_unlocked, "the grapple is locked")
				_check(campaign.state == campaign.State.UNDERCRYPT and not w.horizon.visible and not w.weather.rain.emitting, "sealed Undercrypt at spawn")
				picks_before = _picked()
				if OS.get_environment("SKIP") != "":
					# DEBUG ONLY (never in the suite): raise the ascent and stand on the summit.
					campaign._guardian_falls()
					stage = "skipwait"
					began = Engine.get_physics_frames()
					return false
				var path: Array = level.routes.north.duplicate()
				if "--sluice" in OS.get_cmdline_user_args():
					path = path.slice(0,3) + [level.at(2,0,-50),level.at(14,0,-50),level.at(16,0,-72),level.at(24,0,-72),level.at(34,-3,-72),level.at(29,-2,-72),level.at(25,-0.6,-72),level.at(18,0,-72),level.at(15,0,-81),level.at(4,0,-81)] + path.slice(5)
				_go(path, "tunnel")
		"skipwait":
			if _elapsed() > 8.0:
				_p().global_position = level.ascent[-1].top + Vector3(-6, 0.15, 0)
				_p().velocity = Vector3.ZERO
				stage = "skipwait2"
				began = Engine.get_physics_frames()
		"skipwait2":
			if OS.get_environment("SKIPK") != "" and _elapsed() > 0.8:
				# DEBUG ONLY: start on landing K, with the landings below raised.
				var kk := int(OS.get_environment("SKIPK"))
				for i in range(1, kk + 2):
					if i < 20:
						campaign._raise_stage(i)
				campaign.reached = kk
				_p().global_position = level.stages[kk - 1].top + Vector3(0, 0.3, 0)
				_p().velocity = Vector3.ZERO
				k = kk
				stage = "sfight"
				began = Engine.get_physics_frames() - 60 * 40
				return false
			if _elapsed() > 0.8:
				_go([level.ascent[-1].top + Vector3(-5, 0, 0), level.ascent[-1].top], "climb")
		"tunnel":
			if _fight(28.0):
				fought = "tunnel"
				return false
			if _walk():
				var tunnel: Dictionary = campaign.encounter("tunnel")
				var killed: int = tunnel.defs.filter(func(d): return d.dead).size()
				_check(tunnel.done and killed == tunnel.defs.size(), "the skitters and crawler of the Meat Tunnel woke, came, and were killed (%d of %d)" % [killed, tunnel.defs.size()])
				_go([level.at(0, 0, -140),level.at(0,0,-152),level.at(-8,0,-151),level.at(-5,0,-137)], "ossuary")
		"ossuary":
			if _fight(28.0):
				fought = "ossuary"
				return false
			if _walk():
				var enc: Dictionary = campaign.encounter("ossuary")
				var killed: int = enc.defs.filter(func(d): return d.dead).size()
				_check(enc.done, "the Ossuary encounter was cleared (%d of %d; entries %s)" % [killed, enc.defs.size(), enc.defs.map(func(d): return str(d.entry != null))])
				_go(level.routes["ossuary_west_ledge"], "ledge")
		"ledge":
			if _fight(30.0):
				return false
			if _walk():
				stage = "ledge_wait"
				began = Engine.get_physics_frames()
		"ledge_wait":
			if _elapsed() > 1.5:
				_check(game.owned[2], "the shotgun on the upper ledge was taken (the way up was by hops) at %s, pickups near: %s" % [_p().global_position - level.start, game.pickups.filter(func(q): return q.node.global_position.distance_to(_p().global_position) < 12.0).map(func(q): return [q.kind, q.timer])])
				var crossing: Array = level.routes.viaduct.duplicate()
				if "--sluice" in OS.get_cmdline_user_args():
					crossing = crossing.slice(0,2) + [level.at(9,0,-136)] + crossing
				_go([level.at(-17,3.6,-126),level.at(0,0,-120),level.at(0,0,-136)] + crossing,"east")
		"east":
			if _fight(28.0):
				return false
			if _walk():
				_check(campaign.revelations == 1 and campaign.state == campaign.State.REVEALED and w.horizon.visible, "walking through the transept revealed the horizon once")
				_check(w.weather.profile == w.weather.Profile.OPEN_HELL and w.weather.strikes > 0 and campaign.head_shown, "the reveal storm settled and the separate head reveal fired")
				_check(crossed_sealed and reveal_flash and reveal_thunder,"gate approach, reveal lightning and spatial thunder observed in order")
				_check(w.psychosis.seen.has("watcher") and w.psychosis.seen.has("bier"),"authored apparitions encountered on the route")
				if "--threshold-only" in OS.get_cmdline_user_args():
					_finish()
					return true
				var enc: Dictionary = campaign.encounter("chainworks")
				var killed: int = enc.defs.filter(func(d): return d.dead).size()
				_check(enc.done, "the elite (abomination) and its imps on the Chainworks island were killed (%d of %d)" % [killed, enc.defs.size()])
				_check(enc.elite, "that encounter is the elite one")
				_go([level.at(150, 9, 0), level.at(150, 9, -8)], "island")
		"island":
			if _fight(40.0):
				return false
			if _walk():
				_check(game.owned[1], "the launcher on the island was taken")
				_go(level.routes["east"].slice(0, 7).duplicate() if false else _reverse(level.routes["east"]) + [level.at(0, 0, 0)], "back2")
		"back2":
			if _fight(40.0):
				return false
			if _walk():
				_go(level.routes["south"], "south")
		"south":
			if _fight(40.0):
				fought = "guardian"
				return false
			if _walk():
				var enc: Dictionary = campaign.encounter("guardian")
				_check(enc.done and campaign.guardian_down, "the Archfiend, the guardian, was reached and killed")
				_check(campaign.stage == "ascent", "its death switched the campaign to the ascent")
				stage = "raising"
				began = Engine.get_physics_frames()
		"raising":
			# Wait for the platforms to rise.
			if campaign.rises >= level.ascent.size() and _gates_back() and _elapsed() > 2.0:
				_check(level.ascent_root.visible, "the ascent platforms appeared")
				var solid := 0
				for step in level.ascent:
					var any := false
					for shape in step.node.find_children("*", "CollisionShape3D", true, false):
						if not shape.disabled:
							any = true
					if any:
						solid += 1
				_check(solid == level.ascent.size(), "every ascent platform has working collision (%d of %d)" % [solid, level.ascent.size()])
				_go(_march_points(), "climb")
		"rejoin":
			if _fight(40.0):
				return false
			if _walk():
				_go(_march_points(), "climb")
		"climb":
			# A fall off the first stones ends in the lake and puts you back at the last checkpoint, the
			# way out of the crypt: walk the causeway back to the march, as a player would.
			if _p().is_on_floor() and leg < 3 and _p().global_position.distance_to(level.ascent[0].top) > 60.0 and rejoins < 3:
				rejoins += 1
				print("INFO fell off the march; walking the causeway back (%d)" % rejoins)
				var back: Array = level.routes["south"].duplicate()
				var nearest := 0
				for i in back.size():
					if _p().global_position.distance_to(back[i]) < _p().global_position.distance_to(back[nearest]):
						nearest = i
				_go(back.slice(nearest), "rejoin")
				return false
			best_ascent = maxi(best_ascent, leg)
			if OS.get_environment("TRACE") != "" and Engine.get_physics_frames() % 15 == 0:
				print("C leg ", leg, " rel summit ", _p().global_position - level.ascent[-1].top, " vel ", _p().velocity, " floor ", _p().is_on_floor())
			if _launched():
				_begin_flight(1)
				return false
			if not summit_checked and campaign.reached >= 0 and _p().is_on_floor() and _p().global_position.distance_to(level.ascent[-1].top) < 7.0:
				summit_checked = true
				var top: float = level.ascent[-1].top.y
				_check(_p().global_position.y > top - 2.0 and _p().is_on_floor(), "the player walked the whole march and stands on its summit (y %.1f of %.1f)" % [_p().global_position.y, top])
				_check(not game.grapple_unlocked, "the grapple is still locked at the top of the march")
				print("INFO damage so far: %d" % damage_seen)
				_check(picks_max > picks_before, "rewards were collected on the way (%d pickups used at once at most)" % picks_max)
			if _walk():
				_check(false, "the pad on the summit did not throw the player")
				_finish()
				return true
		"flight":
			if game.grapple_unlocked and k <= level.HOOK_STAGE:
				locked_throughout = false
			var target: Vector3 = level.stages[k - 1].top
			var p := _p()
			if OS.get_environment("TRACE") != "" and (OS.get_environment("TRACEK") == "" or int(OS.get_environment("TRACEK")) == k) and Engine.get_physics_frames() % 6 == 0 and p.global_position.y > target.y - 30.0:
				print("F k=", k, " pad ", game.jump_pads.size(), " in ", Input.get_vector("move_left", "move_right", "move_forward", "move_back"), " rel ", p.global_position - target, " vel ", p.velocity, " floor ", p.is_on_floor(), " raised ", campaign.raised_stage, " fwd ", Input.is_action_pressed("move_forward"), " rot ", snappedf(p.rotation.y, 0.01), " exh ", game.exhausted)
			var d := target - p.global_position
			if false:
				var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP, p.global_position + Vector3.UP + d.normalized() * 4.0)
				q.exclude = [p.get_rid()]
				var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					print("HIT ", hit.collider.get_path(), " at ", hit.position - target, " body at ", hit.collider.global_position, " shape idx ", hit.shape, " box ", (hit.collider.shape_owner_get_shape(hit.collider.shape_find_owner(hit.shape), 0) as BoxShape3D).size if hit.collider.shape_owner_get_shape(hit.collider.shape_find_owner(hit.shape), 0) is BoxShape3D else "n/a", " axis ", w.depths.hell_axis, " target ", target)
			if OS.get_environment("TRACE") != "" and p.velocity.y > 0.0 and Engine.get_physics_frames() % 6 == 0:
				var up := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP, p.global_position + Vector3.UP * 12.0)
				up.exclude = [p.get_rid()]
				var found: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(up)
				if not found.is_empty():
					var owner_id: int = found.collider.shape_find_owner(found.shape)
					var cs: CollisionShape3D = found.collider.shape_owner_get_owner(owner_id)
					print("CEIL at ", found.position - target, " absolute ", found.position, " parent ", found.collider.get_parent().get_script().resource_path if found.collider.get_parent().get_script() else found.collider.get_parent().name, " shape ", cs.global_position, " ", cs.shape, " size ", (cs.shape as BoxShape3D).size if cs.shape is BoxShape3D else "-", " children ", found.collider.get_child_count(), " parent ", found.collider.get_parent().name, " meta ", found.collider.get_meta_list())
			game.camera.rotation.x = 0.0
			var flat_speed := Vector2(p.velocity.x, p.velocity.z).length()
			if p.global_position.y < target.y + 1.5:
				# Still rising beside the landing: kill the run-up's sideways speed (face along it, pull back).
				_release()
				if flat_speed > 2.0:
					p.rotation.y = atan2(-p.velocity.x, -p.velocity.z) + _flip()
					Input.action_press("move_back")
			else:
				Input.action_release("move_back")
				p.rotation.y = atan2(-d.x, -d.z) + _flip()
				var near := Vector2(d.x, d.z).length()
				if near < 14.0 and flat_speed > 5.0:
					# Coming in fast: pull back against the run so it comes down on the middle.
					_release()
					p.rotation.y = atan2(-p.velocity.x, -p.velocity.z) + _flip()
					Input.action_press("move_back")
				elif near > 3.0:
					Input.action_press("move_forward")
					Input.action_press("sprint")
				else:
					_release()
			if p.is_on_floor():
				_release()
				if touched < 0:
					touched = Engine.get_physics_frames()
				var landed: bool = campaign.current_landing == k and absf(p.global_position.y-target.y) < 1.6
				# The campaign runs after this script, so a landing is counted on the next tick: give it a
				# beat before calling a throw that came down on its deck a miss.
				if not landed and float(Engine.get_physics_frames() - touched) / Engine.physics_ticks_per_second < 0.5:
					return false
				if landed or _elapsed() > 4.0:
					_check(landed, "the throw %d landed on the %s (reached %d, at %s)" % [k, "platform 0" if k == 20 else "next landing", campaign.reached, p.global_position - target])
					if landed:
						_check(campaign.checkpoint.is_equal_approx(target+Vector3.UP*1.4) and campaign.current_landing == k,"landing %d became the recovery point" % k)
					if not landed or k == 20:
						_finish_climb(landed)
						return true
					stage = "sfight"
					began = Engine.get_physics_frames()
			elif _elapsed() > 25.0:
				_check(false, "flight %d did not come down on a landing in 25 s (at %s)" % [k, p.global_position - target])
				_finish()
				return true
		"sfight":
			var e: Dictionary = campaign.encounter("stage %d" % k)
			if _elapsed() < 100.0 and (not e.done or not _nearest_creature(24.0).is_empty()):
				if not _fight(40.0):
					_release()
				return false
			if e.done:
				stage_cleared += 1
			var pad: Vector3 = level.pads[k].pos
			pad_misses = 0
			# Step over to the damage upgrade first, where this landing has one.
			var detour: Array = []
			for spec in level.pickups:
				if spec.kind == "sigil" and spec.pos.distance_to(level.stages[k - 1].top + Vector3(0, 0.7, -12)) < 0.5:
					detour.append(level.stages[k - 1].top + Vector3(0, 0, -12))
			if not level.routes.has("course %d" % k):
				_go(detour + [pad], "pad")
			elif k == level.HOOK_STAGE:
				hop = 0
				hooked = false
				stage = "take"
				_go([level.stages[k - 1].top + Vector3(-5, 0, -5), level.stages[k - 1].top + Vector3(5, 0, -5), level.stages[k - 1].top + Vector3(-7, 0, 0)], "take")
			else:
				_go(detour + level.routes["course %d" % k], "course")
		"course":
			if _fight(14.0):
				return false
			if _walk():
				courses_walked[k] = true
				_go([level.pads[k].pos], "pad")
		"take":
			# Pick up the hook and the portal gun on the way to the edge.
			if _walk():
				_check(game.grapple_unlocked, "the hook was lying on landing %d and is yours" % k)
				_check(game.has_portal, "and the portal gun with it")
				stage = "hook"
				began = Engine.get_physics_frames()
		"hook":
			var routes: Array = level.routes["course %d" % k]
			if hop >= routes.size():
				_check(true, "the hook carried you across the gaps")
				courses_walked[k] = true
				_go([level.pads[k].pos], "pad")
				return false
			var leg_to: Dictionary = routes[hop]
			var p := _p()
			var along: float = (p.global_position - leg_to.deck).dot(leg_to.ahead)
			if not hooked:
				if not p.is_on_floor() or _elapsed() < 0.6:
					return false
				_release()
				var d: Vector3 = leg_to.hook - game.camera.global_position
				p.rotation.y = atan2(-d.x, -d.z)
				game.camera.rotation.x = asin(clampf(d.y / d.length(), -1.0, 1.0))
				game.grapple_cooldown_left = 0.0
				Input.action_press("grapple")
				game._toggle_grapple()
				hooked = game.grapple_attached
				began = Engine.get_physics_frames()
				if not hooked and _elapsed() > 2.0:
					_check(false, "the hook had something to catch on leg %d" % hop)
					_finish()
					return true
			else:
				if along > -17.0 and Input.is_action_pressed("grapple"):
					Input.action_release("grapple")
				if not Input.is_action_pressed("grapple"):
					p.rotation.y = atan2(-leg_to.ahead.x, -leg_to.ahead.z) + _flip()
					game.camera.rotation.x = 0.0
					Input.action_release("move_forward")
					Input.action_release("move_back")
					if along > -5.0 and p.velocity.dot(leg_to.ahead) > 4.0:
						Input.action_press("move_back")
					elif along < -5.0 and p.velocity.dot(leg_to.ahead) < 8.0:
						Input.action_press("move_forward")
				if not Input.is_action_pressed("grapple") and p.is_on_floor():
					_release()
					var on: bool = absf(along) < 9.0 and absf(p.global_position.y - leg_to.deck.y) < 2.0
					if OS.get_environment("TRACE") != "":
						print("HOOK ", hop, " along ", along, " y ", p.global_position.y - leg_to.deck.y, " on ", on)
					if on:
						hop += 1
					hooked = false
					began = Engine.get_physics_frames()
				elif _elapsed() > 12.0 or p.global_position.y < leg_to.deck.y - 60.0:
					Input.action_release("grapple")
					_check(false, "hook leg %d came down on its deck (along %.1f, y %.1f)" % [hop, along, p.global_position.y - leg_to.deck.y])
					_finish()
					return true
		"pad":
			if _launched():
				_begin_flight(k + 1)
				return false
			if _fight(14.0):
				return false
			if _walk():
				# The walker counts as there up to 3 m over the pad, and the pad takes you at 1.4 m: a shove can
				# carry it across in the air. It may come down and try again, but the pad has to throw in the end.
				pad_misses += 1
				print("INFO landing %d: over the pad but not thrown, %s from it, velocity %s" % [k, p_off(level.pads[k].pos), _p().velocity])
				if pad_misses >= 6:
					_check(false, "the pad on landing %d did not throw the player in %d tries" % [k, pad_misses])
					_finish()
					return true
				_go([level.pads[k].pos], "pad")
	return false

func p_off(from: Vector3) -> Vector3:
	return _p().global_position - from

# A step that has let go of the world is not solid by design (sky/hell_ascent.gd is the wave): a step
# that has lost its collision cannot be counted as solid, so the check below waits until the whole march
# is solid again (nothing switches collision off any more, so this is a guard, not an expectation).
func _gates_back() -> bool:
	for step in level.ascent:
		if not step.node.get_meta("open", true):
			return false
	return true

# Is the waypoint ahead a step that is currently gone?
func _gate_shut(target: Vector3) -> bool:
	for step in level.ascent:
		if step.top.distance_to(target) < 0.5:
			return not step.node.get_meta("open", true)
	return false

func _launched() -> bool:
	return _p().velocity.y > 25.0 and not _p().is_on_floor()

func _begin_flight(next: int) -> void:
	k = next
	stage = "flight"
	began = Engine.get_physics_frames()
	touched = -1
	jump_phase = 0
	Input.action_release("jump")

func _finish_climb(landed: bool) -> void:
	if landed:
		_check(game.grapple_unlocked and campaign.stage == "zero", "platform 0 is reached with the grapple")
		_check(locked_throughout, "the grapple stayed locked until the hook was found on landing %d" % level.HOOK_STAGE)
		_check(courses_walked.size() == level.COURSES.size(), "every level stretch was crossed (%d of %d)" % [courses_walked.size(), level.COURSES.size()])
		_check(game.weapon_power > 1.5, "eyes found along the way raised your damage (x%.2f)" % game.weapon_power)
		_check(_p().global_position.y > -3.0 and Vector2(_p().global_position.x - w.depths.zero.x, _p().global_position.z - w.depths.zero.z).length() < 40.0, "the player is standing at platform 0 (y %.1f)" % _p().global_position.y)
	_finish()

func _reverse(list: Array) -> Array:
	var out: Array = list.duplicate()
	out.reverse()
	return out

# How many pickups have been used up (waiting to return).
func _picked() -> int:
	return game.pickups.filter(func(p): return p.timer > 0.0).size()
