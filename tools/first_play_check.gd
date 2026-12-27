extends SceneTree
# godot --headless --path . --script res://tools/first_play_check.gd
var game
var passed := 0
var failed := 0

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()
	create_timer(90.0).timeout.connect(_timeout)

func _timeout() -> void:
	push_error("first_play_check timed out")
	quit(1)

func _check(ok: bool, label: String) -> void:
	print("CHECK ", "PASS " if ok else "FAIL ", label)
	if ok:
		passed += 1
	else:
		failed += 1

func _run() -> void:
	while game.warming:
		await process_frame
	game.mp.bot_count = 0
	game.arena_choice = MapCatalog.BRIDGEWORKS
	game._build_arena()
	await game._start_match()
	_check(game.game_state == "playing", "title to arena")
	game.owned[1] = true
	game._request_weapon_switch(1)
	game._update_weapon_switching(game.SWITCH_DROP_TIME + 0.045)
	_check(game.selected_weapon == 1 and is_equal_approx(game.switch_timer, game.SWITCH_RISE_TIME - 0.045), "draw keeps fractional frame")
	game._request_weapon_switch(1)
	game._update_weapon_switching(game.SWITCH_RISE_TIME - 0.044)
	_check(game.switch_state == game.SwitchState.NONE, "same weapon finishes drawing on time")
	await _cover()
	var hud = game.hud_ui
	_check(hud.confirm_hit() and not hud.confirm_hit(), "single cue for simultaneous hits")
	hud.confirm_kill(true)
	_check(not hud.confirm_hit() and hud.lethal and hud.headshot, "pellet cannot erase the scoring hit")
	hud.announce("LAST ROUND")
	game.end_match_now()
	_check(game.game_state == "finished", "arena result")
	game._play_again()
	while game.loading_match:
		await process_frame
	_check(game.game_state == "playing" and game.health == 100 and game.selected_weapon == 0, "play again restores player")
	_check(hud.announce_left <= 0 and hud.pulse_left <= 0 and hud.shock == 0 and hud.kills.is_empty(), "no stale combat display")
	game._go_to_menu()
	game.arena_choice = game.CITY
	game._build_arena()
	await game._start_match()
	game.jumps_used = 2
	game.player.velocity.y = 2
	Input.action_press("jump")
	game._update_glide(false, 30, 0.2)
	_check(not game.gliding and game.glide_used == 0, "held rise spends no glide")
	game.player.velocity.y = -1
	game._update_glide(false, 30, 0.016)
	_check(game.gliding and is_equal_approx(game.glide_used, 0.016), "glide on first descending frame")
	Input.action_release("jump")
	game._update_glide(false, 30, 0.016)
	_check(not game.gliding, "release cancels glide")
	game.glide_used = game.arena_info.glide_seconds
	game._restore_player_spawn()
	_check(game.glide_used == 0.0, "respawn restores glide")
	var fleet = game.sky_world.vehicles
	var car = fleet.drivable[0]
	game.player.global_position = car.global_position + Vector3(0, 1, 3)
	fleet._hint(1.0)
	_check(fleet.hint.contains(game.settings.key_name("use")) and fleet.hint.contains("DRIVE"), "parked vehicle shows bound use key")
	game.rifle_burst_left = 2
	game._toggle_vehicle()
	game._update_viewmodel_motion(0.016)
	_check(car.driver and game.rifle_burst_left == 0 and not game.viewmodel_container.visible, "entering car stops weapon actions")
	car.velocity = -car.global_basis.z * (game.CITY_EXIT_SPEED + 1.0)
	game._toggle_vehicle()
	_check(game.driving == car, "normal exit refuses speed")
	game._play_again()
	while game.loading_match:
		await process_frame
	_check(game.driving == null and (not is_instance_valid(car) or not car.driver), "restart releases the driver")
	_check(game.player.collision_layer == 1 and game.player.collision_mask == 1, "restart restores collision")
	await process_frame
	await process_frame
	game.queue_free()
	await process_frame
	await process_frame
	print("RESULT first_play_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func _cover() -> void:
	# Isolate one Journey orb and a thin wall above the arena.
	var critters = preload("res://sky/critters.gd").new()
	critters.game = game
	critters.net = {"target": 0}
	game.add_child(critters)
	critters.set_physics_process(false)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.1, 4, 4)
	wall.add_child(shape)
	critters.add_child(wall)
	wall.position = Vector3(0, 250, 0)
	await physics_frame
	await physics_frame
	var hp: int = game.health
	var space := wall.get_world_3d().direct_space_state
	var test := PhysicsRayQueryParameters3D.create(wall.position + Vector3.LEFT, wall.position + Vector3.RIGHT)
	_check(space.intersect_ray(test).get("collider") == wall, "thin cover is solid")
	for x in [0.2, -0.2]:
		var orb := MeshInstance3D.new()
		critters.add_child(orb)
		orb.position = wall.position + Vector3.LEFT
		critters.orbs.append({"node": orb, "reach": 0.6, "velocity": Vector3.RIGHT * 20, "life": 1.0, "hurt": 5})
		critters._update_orbs(0.1, wall.position + Vector3.RIGHT * x)
		_check(game.health == (hp if x > 0 else hp - 5), "orb blocked by cover" if x > 0 else "orb hits before wall")
	critters.queue_free()
