extends SceneTree
# Diagnostic (no pass/fail): the RMB flight -> Space drift -> release -> landing sequence on Neon
# Shores' waterfront straight (the drift swings out over the open beach), driven with the real controls and chase camera. Always on the right monitor:
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/handling_shot.gd -- <folder>
# KIND=bike flies the bike instead.

var game
var folder := ""
var saved := ""

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	if FileAccess.file_exists("user://settings.cfg"):
		saved = FileAccess.get_file_as_string("user://settings.cfg")
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()

func seconds(s: float) -> void:
	for i in int(s * 60.0):
		await physics_frame

func shot(vehicle, label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var nose: Vector3 = -vehicle.global_transform.basis.z
	var slip := rad_to_deg(Vector2(vehicle.velocity.x, vehicle.velocity.z).angle_to(Vector2(nose.x, nose.z)))
	print("SHOT %s speed=%.0f slip=%.0f height=%.1f drifting=%s flying=%s tumbling=%s upright=%.2f recoveries=%d" % [label, Vector2(vehicle.velocity.x, vehicle.velocity.z).length(), slip, vehicle.global_position.y, vehicle.drifting, vehicle.flying, vehicle.tumbling, vehicle.global_transform.basis.y.y, vehicle.recoveries])
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, label])

func press(action: String, on := true) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	var kind := OS.get_environment("KIND") if OS.get_environment("KIND") != "" else "car"
	game.arena_choice = MapCatalog.NEON_SHORES
	game.mp.configure(false, 0, 1, false)
	game.mp.vehicles_on = true
	game._build_arena()
	game._start_match()
	await seconds(1.0)
	var vehicle = game.riding.manager.all().filter(func(v): return v.kind == kind)[0]
	vehicle.revive(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-205, 1.2, 104)))
	game.riding.manager.occupy(vehicle.vid, 0, game.mp.me())
	game.riding._board(vehicle, 0)
	await seconds(0.5)
	press("move_forward")
	await seconds(2.2)
	await shot(vehicle, "1_driving")
	press("alt_fire")      # right click lifts off and climbs by itself
	await seconds(0.45)
	await seconds(0.5)
	await shot(vehicle, "2_flying")
	press("jump")
	press("move_right")
	await seconds(0.45)
	await shot(vehicle, "3_drift_entry")
	await seconds(0.55)
	await shot(vehicle, "4_drift_held")
	press("move_right", false)
	await seconds(0.5)
	await shot(vehicle, "5_drift_centred")
	press("move_left")
	await seconds(0.9)
	await shot(vehicle, "6_countersteer")
	press("move_left", false)
	press("jump", false)
	await seconds(0.9)
	await shot(vehicle, "7_released")
	press("alt_fire", false)
	await seconds(1.6)
	await shot(vehicle, "8_landed")
	await seconds(0.8)
	await shot(vehicle, "9_driving_on")
	press("move_forward", false)
	if saved != "":
		var file := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
		file.store_string(saved)
	quit()
