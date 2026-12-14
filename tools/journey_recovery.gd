extends SceneTree
# Fixture starts on landing 2. From the first grounded frame every move,
# including the fall, pad takeoff and return, is controller input.
var game
var camp
var player: CharacterBody3D
var landing: Vector3
var lift: Vector3
var side: Vector3
var low: Vector3
var along: Vector3
var drawn_frames: Array[float] = []
var phase := 0
var ticks := 0
var previous := Vector3.INF

func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func finish(ok: bool, reason: String) -> bool:
	Input.action_release("move_forward")
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", reason])
	if not drawn_frames.is_empty():
		drawn_frames.sort()
		print("RENDER %d frames, median %.1f ms, p95 %.1f ms" % [drawn_frames.size(),1000*drawn_frames[drawn_frames.size()/2],1000*drawn_frames[int(drawn_frames.size()*0.95)]])
	print("RESULT journey_recovery passed=%d failed=%d" % [int(ok), int(not ok)])
	quit(0 if ok else 1)
	return true

func _process(delta: float) -> bool:
	if phase >= 2 and DisplayServer.get_name() != "headless":
		drawn_frames.append(delta)
	return false

func _physics_process(_delta: float) -> bool:
	if game.warming:
		return false
	ticks += 1
	if ticks > 2400:
		return finish(false,"phase %d, relative position %s" % [phase,player.global_position-landing])
	if phase == 0:
		game.arena_choice = game.JOURNEY
		game._build_arena()
		game._start_match()
		game.game_state = "playing"
		var level = game.sky_world.level
		camp = game.sky_world.campaign
		camp.stage = "ascent"
		camp.state = camp.State.ASCENT
		camp.guardian_down = true
		camp._raise_stage(2)
		landing = level.stages[1].top
		lift = level.recovery[1][0].lift
		low = level.recovery[1][1].lift
		side = Vector3(lift.x-landing.x,0,lift.z-landing.z).normalized()
		along = level.COURSES[2]
		player = game.player
		phase = 1
	if phase == 1:
		if ticks < 120:
			return false
		player.global_position = landing + along * 8 + Vector3.UP * 0.3
		player.velocity = Vector3.ZERO
		phase = 2
		return false
	var at := player.global_position
	if previous != Vector3.INF and at.distance_to(previous) > 6:
		return finish(false,"discontinuous fall or return")
	previous = at
	var target := lift + along * 8
	if phase == 2 and player.is_on_floor() and absf(at.y-lift.y) < 0.2:
		print("CHECK PASS landed on physical gallery")
		phase = 3
	if phase == 3:
		target = low + along*8
		if player.is_on_floor() and absf(at.y-low.y)<0.2:
			print("CHECK PASS continued below the old 90 m boundary")
			phase = 4
	if phase == 4:
		target = low
		if player.velocity.y > 30:
			phase = 5
	if phase == 5:
		target = lift + along*8 if at.y > lift.y + 1 or player.velocity.y < 0 else low
		if player.is_on_floor() and absf(at.y-lift.y)<0.2:
			phase = 6
	if phase == 6:
		target = lift
		if player.velocity.y > 30:
			phase = 7
	if phase == 7:
		target = landing + along * 8
		if at.y < landing.y + 1 and player.velocity.y > 0:
			target = lift
		if player.is_on_floor() and absf(at.y-landing.y)<0.2:
			return finish(OS.get_environment("FORCE_FAIL") != "1" and camp.reached == 2,"recovered from both galleries to landing 2")
	var d := target-at
	if Vector2(d.x,d.z).length() > 0.8:
		player.rotation.y = atan2(-d.x,-d.z)
		Input.action_press("move_forward")
	else:
		Input.action_release("move_forward")
	return false
