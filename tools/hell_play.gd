extends SceneTree
# Crawling Out of Hell, played with the real controller: the player is only ever put on the throne
# platform by starting the match; everything after that is walking (move_forward, sprint, jump taps),
# aiming and firing. Strict: exits 1 on a failed check, a timeout, a stuck walker or when nothing ran.
#   godot --headless --path . --script res://tools/hell_play.gd
#
# What a run does, in order:
#   1. north: walks the Meat Tunnel (two dolls wake and are shot), into the Ossuary (two stalkers and
#      a bomber), climbs the west ledge by its three hops and takes the shotgun and the health there;
#   2. back down and out, east: crosses the Chainworks chain to the island, beats the elite (the Tall
#      One) and its lancers, takes the launcher;
#   3. back, south: crosses the approach to the guardian's domain, fights the Archfiend;
#   4. its death raises the ascent: checks the new platforms are solid by climbing all forty-one;
#   5. the grapple is still locked at the top.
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
var done := false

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
	print("RESULT hell_play passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _release() -> void:
	for action in ["move_forward", "sprint", "jump"]:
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
	var ahead := p.global_position + (-p.global_transform.basis.z) * distance
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.5, ahead - Vector3.UP * 2.2)
	query.exclude = [p.get_rid()]
	return not game.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

# One physics frame of walking toward the current waypoint. Returns true when the route is done.
func _walk() -> bool:
	var p := _p()
	var target: Vector3 = route[leg]
	var d := target - p.global_position
	var flat := Vector2(d.x, d.z).length()
	if flat < (0.9 if leg == route.size() - 1 else 1.6) and absf(d.y) < 3.0:
		leg += 1
		last_progress = 0.0
		stuck_since = Engine.get_physics_frames()
		if leg >= route.size():
			_release()
			return true
		return false
	p.rotation.y = atan2(-d.x, -d.z)
	game.camera.rotation.x = 0.0
	Input.action_press("move_forward")
	Input.action_press("sprint")
	# Jumping: a tap when the ground ends ahead or the next step is higher; a second tap in the air if
	# still falling short. A tap is two frames (press, then release) so the game sees a fresh press.
	var wants := false
	if p.is_on_floor():
		wants = (not _ground_ahead(2.2)) or d.y > 0.6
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
	elif float(Engine.get_physics_frames() - stuck_since) / Engine.physics_ticks_per_second > 12.0:
		_check(false, "walker stuck at waypoint %d of %s (at %s, wants %s, floor %s, vel %s, ground ahead %s)" % [leg, stage, _p().global_position, target, _p().is_on_floor(), _p().velocity, _ground_ahead(1.6)])
		_finish()
		return true
	return false

# ---------------------------------------------------------------- fighting

func _nearest_creature(reach: float) -> Dictionary:
	var best: Dictionary = {}
	var near := reach
	for entry in w.critters.alive:
		if not is_instance_valid(entry.node):
			continue
		var distance: float = entry.node.global_position.distance_to(_p().global_position)
		if distance < near:
			near = distance
			best = entry
	return best

# Face the nearest creature and fire at it. Returns true while there is one to fight.
func _fight(reach: float) -> bool:
	var target := _nearest_creature(reach)
	if target.is_empty():
		return false
	_release()
	var p := _p()
	var aim: Vector3 = target.node.global_position + Vector3.UP * 0.1
	var d: Vector3 = aim - game.camera.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	game.camera.rotation.x = asin(clampf(d.y / d.length(), -1.0, 1.0))
	fire_gap += 1
	if fire_gap >= 6:
		fire_gap = 0
		game._fire_selected()
	return true

func _keep_alive() -> void:
	picks_max = maxi(picks_max, _picked())
	if game.health < min_health:
		min_health = game.health
	if game.health < 100:
		damage_seen += 100 - game.health
		game.health = 100

# ---------------------------------------------------------------- the run

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		game.arena_choice = 11
		game.mp.bot_count = 0
		game._build_arena()
		game.mp.refresh()
		game._start_match()
		return false
	if frame < 40:
		return false
	return false

func _physics_process(_delta: float) -> bool:
	if done:
		return false
	if frame < 40:
		return false
	if w == null:
		w = game.sky_world
		game.game_state = "playing"
		level = w.level
		campaign = w.campaign
		stage = "settle"
		began = Engine.get_physics_frames()
		return false
	game.game_state = "playing"
	_keep_alive()
	if OS.get_environment("TRACE") != "" and Engine.get_physics_frames() % 120 == 0:
		print("T ", stage, " t=", snappedf(_elapsed(), 0.1), " pos ", _p().global_position - level.start, " alive ", w.critters.alive.map(func(e): return [e.name, snapped(e.hp, 0.1), e.node.global_position - level.start]))
	if _elapsed() > 900.0:
		_check(false, "the whole run finished in 15 minutes of game time (stage %s)" % stage)
		_finish()
		return true
	match stage:
		"settle":
			if _elapsed() > 1.0:
				_check(_p().is_on_floor(), "the match starts with the player standing on the throne platform")
				var s: Vector3 = _p().global_position
				_check(absf(s.y - level.start.y) < 0.5, "at the start location (platform -1000)")
				_check(not game.grapple_unlocked, "the grapple is locked")
				picks_before = _picked()
				_go([level.at(0, 0, -30), level.at(0, 0, -60), level.at(0, 0, -100), level.at(0, 0, -125)], "tunnel")
		"tunnel":
			if _fight(28.0):
				fought = "tunnel"
				return false
			if _walk():
				var tunnel: Dictionary = campaign.encounter("tunnel")
				var killed: int = tunnel.defs.filter(func(d): return d.dead).size()
				_check(killed == 2, "the two dolls of the Meat Tunnel woke, came, and were killed (%d)" % killed)
				_go([level.at(0, 0, -140)], "ossuary")
		"ossuary":
			if _fight(28.0):
				fought = "ossuary"
				return false
			if _walk():
				var enc: Dictionary = campaign.encounter("ossuary")
				var killed: int = enc.defs.filter(func(d): return d.dead).size()
				_check(enc.done, "the Ossuary's two stalkers and its bomber were killed (%d of %d; entries %s)" % [killed, enc.defs.size(), enc.defs.map(func(d): return str(d.entry != null))])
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
				_go([level.at(-17, 3.6, -126), level.at(-17, 1.8, -118), level.at(0, 0, -120), level.at(0, 0, -100), level.at(0, 0, -60), level.at(0, 0, 0)], "back1")
		"back1":
			if _fight(30.0):
				return false
			if _walk():
				_go(level.routes["east"], "east")
		"east":
			if _fight(28.0):
				return false
			if _walk():
				var enc: Dictionary = campaign.encounter("chainworks")
				var killed: int = enc.defs.filter(func(d): return d.dead).size()
				_check(enc.done, "the elite (Tall One) and its lancers on the Chainworks island were killed (%d of %d)" % [killed, enc.defs.size()])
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
			if campaign.rises >= level.ascent.size() and _elapsed() > 2.0:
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
				var points: Array = []
				for step in level.ascent:
					points.append(step.top)
				_go(points, "climb")
		"climb":
			best_ascent = maxi(best_ascent, leg)
			if _walk():
				var top: float = level.ascent[-1].top.y
				_check(_p().global_position.y > top - 2.0 and _p().is_on_floor(), "the player climbed the whole ascent and stands on its summit (y %.1f of %.1f)" % [_p().global_position.y, top])
				_check(not game.grapple_unlocked, "the grapple is still locked at the top")
				print("INFO damage taken along the way: %d (health was topped up; timing-dependent, not a check)" % damage_seen)
				_check(picks_max > picks_before, "rewards were collected on the way (%d pickups used at once at most)" % picks_max)
				_finish()
				return true
	return false

func _reverse(list: Array) -> Array:
	var out: Array = list.duplicate()
	out.reverse()
	return out

# How many pickups have been used up (waiting to return).
func _picked() -> int:
	return game.pickups.filter(func(p): return p.timer > 0.0).size()
