extends SceneTree
# The percussion monkey (sky/hell_percussion.gd) and the world it rearranges (sky/hell_reality.gd).
# Strict: exits 1 on a failed check or a timeout.
#   godot --headless --path . --script res://tools/percussion_check.gd
#
#  1. The first one comes by itself in the Turning Choir, where it can be seen and shot from where you
#     stand (a clear line from your eye to its chest, on a floor, 8-24 m away).
#  2. Left alone it claps exactly five times (one event each), then the choir changes to another valid
#     layout: the span's collision is where its stone now is, and the player was never moved.
#  3. Shot with the rifle (the game's own fire, aimed by turning the player) before the fifth, it is
#     cancelled: fewer than five claps, the layout is untouched, and nothing changes afterwards either.
#  4. Finished while the player stands on a span that would turn: the change waits, the player stays on
#     their feet on the same stone, and it is made once they are off it.
#  5. Several in a row never return to the layout just left, and every one keeps the guardian reachable.
#  6. A new Journey starts with every sector in layout 0 and the monkey idle.
# HONEST LIMITS: the player is put where each case needs it; encounters are marked done so nothing else
# is alive; the cooldown is cut short between cases. Headless: nothing about how it looks or sounds.

var game: Node
var w
var level
var reality
var perc
var passed := 0
var failed := 0
var done := false
var phase := "boot"
var wait := 0
var claps_seen := 0
var frames := 0
var layout_before := 0
var fire_gap := 0
var span_at := Vector3.ZERO
var runs := 0
var checked_four := false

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
	if OS.get_environment("FORCE_FAIL") == "1":
		_check(false, "FORCE_FAIL=1: a deliberate failure, to prove the exit code")
	print("RESULT percussion_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _p() -> CharacterBody3D:
	return game.player

func _build() -> void:
	game.arena_choice = game.JOURNEY
	game.mp.bot_count = 0
	game._build_arena()
	game._start_match()
	game.game_state = "playing"
	w = game.sky_world
	level = w.level
	reality = level.reality
	perc = w.percussion
	perc.clapped.connect(func(_n): claps_seen += 1)

func _put(at: Vector3, face: Vector3 = Vector3.ZERO) -> void:
	_p().global_position = at + Vector3.UP * 0.3
	_p().velocity = Vector3.ZERO
	if face != Vector3.ZERO:
		var d := face - at
		_p().rotation.y = atan2(-d.x, -d.z)
		game.camera.rotation.x = 0.0

func _floor_body(at: Vector3) -> Object:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at - Vector3.UP, 1)
	q.exclude = [_p().get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	return null if hit.is_empty() else hit.collider

func _aim_and_fire() -> void:
	if not is_instance_valid(perc.monkey):
		return
	var target: Vector3 = perc.monkey.global_position + Vector3.UP * 0.65 * perc.SIZE
	var d: Vector3 = target - game.camera.global_position
	_p().rotation.y = atan2(-d.x, -d.z)
	game.camera.rotation.x = asin(clampf(d.y / d.length(), -1.0, 1.0))
	game.selected_weapon = 0
	fire_gap += 1
	if fire_gap >= 8:
		fire_gap = 0
		game._fire_selected()

func _restart_monkey() -> void:
	perc.state = perc.State.IDLE
	perc.timer = 0.0
	perc.cool = 0.0
	claps_seen = 0
	frames = 0

func _physics_process(_delta: float) -> bool:
	if done or game.warming:
		return false
	if w == null:
		if game.game_state != "title":
			return false
		_build()
		wait = 60
		return false
	game.game_state = "playing"
	game.health = 100
	frames += 1
	if Engine.get_physics_frames() > 600 * Engine.physics_ticks_per_second:
		_check(false, "finished in time (at %s, monkey %s)" % [phase, perc.state_name()])
		_finish()
		return true
	if wait > 0:
		wait -= 1
		return false
	var hub: Vector3 = level.expanse.choir_center
	match phase:
		"boot":
			for e in w.campaign.encounters:
				e.done = true
			w.campaign.state = w.campaign.State.THRESHOLD
			w.campaign.reveal_hell()
			_check(perc.state == perc.State.IDLE and not perc.first_done, "the monkey starts idle")
			# Walk-in point: the hub's south-west, facing its middle.
			_put(hub + Vector3(-6, 0, 8), hub)
			frames = 0
			phase = "first"
		"first":
			if perc.state == perc.State.TELEGRAPH:
				_check(perc.sector_id == "choir", "the first one came by itself, in the Turning Choir")
				var at: Vector3 = perc.monkey.global_position
				var d: float = at.distance_to(_p().global_position)
				_check(d >= perc.NEAREST - 0.5 and d <= perc.FURTHEST + 0.5, "it stands at a fair distance (%.1f m)" % d)
				_check(perc._clear(game.camera.global_position, at + Vector3.UP * 0.9 * perc.SIZE), "nothing stands between your eye and it")
				_check(perc._floor(at) != Vector3.INF, "it is on a floor")
				layout_before = reality.layout_of("choir")
				claps_seen = 0
				phase = "complete"
			elif frames > 60 * 20:
				_check(false, "the first monkey came within 20 s of standing in the choir (state %s, director says %s)" % [perc.state_name(), w.director.reason("fit")])
				_finish()
		"complete":
			if perc.state == perc.State.COUNTDOWN and perc.count == 4 and not checked_four:
				checked_four = true
				_check(reality.layout_of("choir") == layout_before and not reality.moving, "nothing has changed at the fourth clap")
			if perc.state == perc.State.COOLDOWN:
				_check(claps_seen == 5 and perc.count == 5, "left alone, it clapped exactly five times (%d)" % claps_seen)
				var now: int = reality.layout_of("choir")
				_check(now != layout_before, "the fifth clap changed the choir (layout %d -> %d)" % [layout_before, now])
				_check(reality.valid("choir", now), "to a layout that keeps the guardian reachable")
				var span: Dictionary = reality.sectors.choir.elements[0]
				var tip: Vector3 = span.at + Vector3(sin(span.angle), 0, cos(span.angle)) * (span.length - 2.0)
				_check(_floor_body(tip) == span.body or is_equal_approx(span.angle, float(span.states[reality.sectors.choir.layouts[layout_before][0]])), "the span's collision is where its stone now is")
				_check(_p().is_on_floor() and _p().global_position.distance_to(hub + Vector3(-6, 0.3, 8)) < 1.5, "the player was not moved by it")
				_check(perc.cool >= perc.COOL_FIRST, "and then it waits a long time before another (%.0f s)" % perc.cool)
				_restart_monkey()
				layout_before = reality.layout_of("choir")
				_put(hub + Vector3(-6, 0, 8), hub)
				var spot: Vector3 = perc.stage_for(reality.sectors.choir)
				_check(spot != Vector3.INF, "there is a place for the next one in view")
				perc.start("choir", spot)
				phase = "shoot"
			elif frames > 60 * 30:
				_check(false, "the encounter finished (state %s, claps %d)" % [perc.state_name(), claps_seen])
				_finish()
		"shoot":
			if perc.state == perc.State.COUNTDOWN and perc.count >= 2:
				_aim_and_fire()
			if perc.state == perc.State.CANCELLED or perc.state == perc.State.COOLDOWN:
				_check(perc.count < 5 and claps_seen < 5, "shot with the rifle before the fifth (at clap %d)" % perc.count)
				_check(perc.history[-1].outcome == "cancelled", "the encounter was cancelled")
				_check(reality.layout_of("choir") == layout_before and reality.sectors.choir.queued < 0, "the layout is untouched")
				phase = "after_shot"
				frames = 0
			elif perc.state == perc.State.TRANSFORMING or frames > 60 * 25:
				_check(false, "the rifle killed it in time (state %s, claps %d)" % [perc.state_name(), perc.count])
				_finish()
		"after_shot":
			if frames > 60 * 10:
				_check(reality.layout_of("choir") == layout_before and not reality.moving and claps_seen < 5, "ten seconds later still nothing has changed")
				# Now stand on the north span and let one finish.
				_restart_monkey()
				var span: Dictionary = reality.sectors.choir.elements[0]
				span_at = span.at + Vector3(sin(span.angle), 0, cos(span.angle)) * 12.0
				_put(span_at, hub)
				wait = 30
				phase = "on_span_start"
		"on_span_start":
			layout_before = reality.layout_of("choir")
			var spot: Vector3 = perc.stage_for(reality.sectors.choir)
			if spot == Vector3.INF:
				spot = level.routes.choir_n
			perc.start("choir", spot)
			frames = 0
			phase = "on_span"
		"on_span":
			if perc.state == perc.State.TRANSFORMING and frames > 60 * 2 + 60 * 9:
				var s: Dictionary = reality.sectors.choir
				_check(s.queued >= 0 and not reality._moving_in(s), "standing on the span when it finished, the change waits")
				_check(_p().is_on_floor() and _floor_body(_p().global_position) == s.elements[0].body, "and the player is still standing on the same stone")
				_put(hub + Vector3(4, 0, 4))
				phase = "stepped_off"
				frames = 0
			elif frames > 60 * 30:
				_check(false, "the on-span encounter reached its fifth clap (state %s)" % perc.state_name())
				_finish()
		"stepped_off":
			if perc.state == perc.State.COOLDOWN:
				_check(reality.layout_of("choir") != layout_before and reality.sectors.choir.queued < 0, "off the span, the change was made (%d -> %d)" % [layout_before, reality.layout_of("choir")])
				phase = "repeat"
				runs = 0
				_restart_monkey()
			elif frames > 60 * 20:
				_check(false, "the waiting change was made after stepping off")
				_finish()
		"repeat":
			if perc.state == perc.State.IDLE:
				layout_before = reality.layout_of("choir")
				_put(hub + Vector3(-6, 0, 8), hub)
				var spot: Vector3 = perc.stage_for(reality.sectors.choir)
				perc.start("choir", spot if spot != Vector3.INF else hub + Vector3(6, 0, -5))
			elif perc.state == perc.State.COOLDOWN:
				var now: int = reality.layout_of("choir")
				_check(now != layout_before and reality.valid("choir", now), "repeat %d: a different valid layout (%d -> %d)" % [runs + 1, layout_before, now])
				runs += 1
				_restart_monkey()
				if runs >= 3:
					phase = "rebuild"
		"rebuild":
			_build()
			wait = 30
			phase = "fresh"
		"fresh":
			_check(reality.layout_of("choir") == 0 and reality.layout_of("brood") == 0, "a new Journey starts with every sector in layout 0")
			_check(perc.state == perc.State.IDLE and perc.encounters == 0 and not perc.first_done, "and the monkey idle, with none met")
			_finish()
	return false
