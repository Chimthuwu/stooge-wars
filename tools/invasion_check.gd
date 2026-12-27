extends SceneTree
# ALIEN INVASION, first slice, end to end on the Dustbowl Divide with the real game (no rendering needed):
#   godot --headless --path . --script res://tools/invasion_check.gd
# Starts it as the menu does, lets the swarm come, checks that aliens walk the nav graph to the player,
# bite, are shot with the real rifle and a rocket, that a death keeps the player down for the count and
# not a frame less, that waves grow, and that nothing ends the match.

var game: Node
var frame := 0
var step := 0
var wait := 0
var passed := 0
var failed := 0
var first_distance := 0.0
var bitten_health := 100
var killed_before := 0
var wave_one_size := 0

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT invasion_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _alien_ahead(kind: String, metres: float) -> InvasionAlien:
	var alien := InvasionAlien.new()
	game.arena_root.add_child(alien)
	alien.setup(InvasionDirector.KINDS[kind], game.invasion, Vector3.ZERO, 1.0, 1.0)
	game.invasion.aliens.append(alien)
	var forward: Vector3 = -game.camera.global_transform.basis.z
	forward = Vector3(forward.x, 0, forward.z).normalized()
	alien.global_position = game.player.global_position + forward * metres
	alien.mode = "chase"
	alien.cooldown = 99.0   # stands still, does not bite
	return alien

func _process(_delta: float) -> bool:
	if frame == 0 and (game.warming or game.game_state != "title"):
		return false
	frame += 1
	var inv: InvasionDirector = game.invasion
	if frame > 12000:
		_check("finished within 12000 frames (stuck at step %d)" % step, false)
		_finish()
		return true
	match step:
		0:
			if frame == 2:
				game._set_arena(MapCatalog.DUSTBOWL)
				game.mp.bot_count = 3     # bots already standing in the built arena must not join the swarm
				game.mp.refresh()
				inv.armed = true
				game._start_match()
				step = 1
		1:
			if game.game_state == "playing" and inv.active:
				_check("armed start runs the Invasion on Dustbowl", game.arena_choice == MapCatalog.DUSTBOWL and not inv.armed)
				_check("no bots", game.mp.bots.is_empty())
				_check("the nav graph was read", inv.nodes.size() > 20 and not inv.adjacent.is_empty())
				game.health = 100
				inv.phase_left = 0.2
				step = 2
				wait = frame
		2:
			game.health = 100   # the bite test comes later
			if inv.wave == 1 and inv.alive_count() >= 3:
				_check("wave 1 spawns aliens", true)
				wave_one_size = inv.to_spawn + inv.alive_count()
				var far := 0
				for a in inv.aliens:
					if is_instance_valid(a) and a.global_position.distance_to(game.player.global_position) >= 20.0:
						far += 1
				_check("they spawn away from the player", far >= inv.alive_count() - 1)
				first_distance = _nearest()
				step = 3
				wait = frame
			elif frame - wait > 900:
				_check("wave 1 spawned within 900 frames", false)
				step = 99
		3:
			game.health = 100
			if frame - wait == 300:
				var now := _nearest()
				_check("aliens close in along the graph (nearest %.0f m -> %.0f m)" % [first_distance, now], now < first_distance - 3.0)
			if frame - wait > 330:
				for a in inv.aliens:
					if is_instance_valid(a):
						a.queue_free()
				inv.aliens.clear()
				inv.to_spawn = 99
				inv.spawn_left = 999.0   # nothing more arrives while the rest is tested
				step = 4
				wait = frame
		4:
			# A bite: an alien next to the player with its cooldown ready.
			if frame - wait == 2:
				game.health = 100
				var a := _alien_ahead("drone", 1.2)
				a.cooldown = 0.0
			if frame - wait > 2 and game.health < 100:
				_check("an alien bites (health 100 -> %d)" % game.health, true)
				step = 5
				wait = frame
			elif frame - wait > 400:
				_check("an alien bit within 400 frames", false)
				step = 5
				wait = frame
		5:
			if frame - wait == 1:
				# Out in the open at a map spawn, facing the middle: the shot is not at the mercy of the random start.
				var open_at: Vector3 = game.arena_info.spawn_points[1]
				game.player.global_position = open_at
				game.player.velocity = Vector3.ZERO
				game.player.rotation.y = atan2(open_at.x, open_at.z)
				game.camera.rotation = Vector3.ZERO
				for a in inv.aliens:
					if is_instance_valid(a):
						a.queue_free()
				inv.aliens.clear()
			if frame - wait == 3:
				game.health = 100
				game.selected_weapon = 0
				game.target_weapon = 0
				game.switch_state = game.SwitchState.NONE
				game.fire_wait = 0.0
				var cam: Camera3D = game.camera
				var forward := -cam.global_transform.basis.z
				forward = Vector3(forward.x, 0, forward.z).normalized()
				cam.global_transform = cam.global_transform.looking_at(cam.global_position + forward, Vector3.UP)
				var a := _alien_ahead("drone", 6.0)
				a.global_position.y = game.player.global_position.y
				a.health = 1000.0
				a.set_meta("t", true)
				killed_before = 0
			if frame - wait == 12:
				var target: InvasionAlien = null
				for a in inv.aliens:
					if is_instance_valid(a):
						target = a
				# The spawn is raised. By the time we shoot the drone has
				# dropped to the road, below a level ray from the player's eye.
				if is_instance_valid(target):
					game.camera.look_at(target.hull.global_position)
				game.fire_wait = 0.0
				game._fire_selected()
				wait = frame - 100
				step = 6
		6:
			if frame - wait == 130:
				var hurt := false
				for a in inv.aliens:
					if is_instance_valid(a) and a.health < 1000.0:
						hurt = true
				_check("the real rifle hurts an alien (any hitscan gun does: same hook as the map's people)", hurt)
				# a rocket: 85 damage in a blast
				var a := _alien_ahead("drone", 5.0)
				a.health = 60.0
				var before: float = a.health
				game._resolve_rocket_impact(a.global_position + Vector3.UP * 0.5, {}, null)
				_check("a rocket blast hurts or kills an alien", a.health < before)
				_check("the alien dies when its health runs out", not a.alive)
				_check("a kill is counted", inv.kills >= 1)
				step = 7
				wait = frame
		7:
			# Down: no instant respawn, respawn exactly after the count.
			if frame - wait == 2:
				game.health = 5
				game._player_damage(50, Vector3.ZERO, false, 0, false)
				_check("lethal damage puts the player down, not back at the spawn", inv.down and game.game_state == "playing")
				_check("the count is 30 s", inv.down_left > 29.0 and inv.down_left <= 30.0)
				var before_health: int = game.health
				game._player_damage(10, Vector3.ZERO, false, 0, false)
				_check("a down player takes no further damage", game.health == before_health)
				game.fire_wait = 0.0
				game._fire_selected()
				_check("a down player cannot fire", game.fire_wait == 0.0)
			if frame - wait == 20:
				_check("still down 18 frames later", inv.down)
				_check("the match did not end", not game.mp.match_over)
				game._check_end(true)
				_check("an Invasion cannot be ended by the arena rules", not game.mp.match_over)
				inv.down_left = 0.05
			if frame - wait > 24 and not inv.down:
				_check("respawned when the count ran out, at full health", game.health == 100)
				step = 8
				wait = frame
		8:
			# Waves grow: clear this one and the next is bigger.
			if frame - wait == 2:
				for a in inv.aliens:
					if is_instance_valid(a):
						a.civilian_hurt(99999.0, Vector3.ZERO, false)
				inv.to_spawn = 0
			if frame - wait > 5 and inv.phase == "break":
				_check("clearing the wave starts the break", true)
				inv.phase_left = 0.1
				step = 9
				wait = frame
			elif frame - wait > 600:
				_check("the wave cleared into a break", false)
				step = 99
		9:
			if inv.phase == "fight" and inv.wave == 2:
				var size: int = inv.to_spawn
				_check("wave 2 is bigger than wave 1 (%d > %d)" % [size, wave_one_size], size > wave_one_size)
				step = 10
				wait = frame
			elif frame - wait > 600:
				_check("wave 2 started", false)
				step = 99
		10:
			game._go_to_menu()
			_check("back to the menu stops it and frees the aliens", not inv.active and inv.aliens.is_empty())
			step = 99
		99:
			_finish()
			return true
	return false

func _nearest() -> float:
	var best := INF
	for a in game.invasion.aliens:
		if is_instance_valid(a):
			best = minf(best, a.global_position.distance_to(game.player.global_position))
	return best
