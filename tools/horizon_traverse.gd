extends SceneTree
# Diagnostic (no pass/fail): the horizon at speed. For each map the camera crosses the arena at 70 m/s from
# one side to beyond the far edge, rising and falling between eye height and 60 m (grapple and rooftop
# heights), with spells of fast turning (200 degrees a second). Prints frame times (mean, 95th, worst),
# the camera's far plane against the profile, and saves frames along the run.
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/horizon_traverse.gd -- <out dir> [maps]
# The camera is moved directly: this looks at the far world, not at vehicle or grapple physics.
const Profiles := preload("res://horizon/profiles.gd")
var g
var out := ""
var maps: Array = [0, 8, 10, 12, 13, 15, 16, 17]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://traverse"
	if args.size() > 1:
		maps = []
		for m in args[1].split(","):
			maps.append(int(m))
	DirAccess.make_dir_recursive_absolute(out)
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func run() -> void:
	while g.warming:
		await process_frame
	for m in maps:
		g.arena_choice = m
		g.mp.bot_count = 0
		g.game_state = "title"
		g._build_arena()
		g.game_state = "playing"
		if is_instance_valid(g.screen):
			g.screen.visible = false
		g.viewmodel_container.visible = false
		for i in 60:
			await process_frame
		var horizon: Node = g.arena_root.get_node_or_null("Horizon")
		var ctx: Dictionary = horizon.ctx if horizon else {"centre": Vector3.ZERO, "half": Vector2(150, 150), "ground": 0.0}
		var half: Vector2 = ctx.half
		var start: Vector3 = ctx.centre + Vector3(-half.x * 0.9, 0, -half.y * 0.6)
		var end: Vector3 = ctx.centre + Vector3(half.x * 1.25, 0, half.y * 0.9)
		var length := start.distance_to(end)
		var times: Array = []
		var last := Time.get_ticks_usec()
		var t := 0.0
		var shot := 0
		var yaw := atan2(-(end - start).x, -(end - start).z)
		var skip := 0
		var spikes: Array = []
		while t * 70.0 < length:
			await process_frame
			var now := Time.get_ticks_usec()
			var dt := (now - last) / 1000.0
			last = now
			if t > 0.2 and skip <= 0:
				times.append(dt)
				if dt > 80.0:
					spikes.append("%.0fms@t%.1f" % [dt, t])
			skip -= 1
			var step := 1.0 / 60.0
			t += step
			var at := start.lerp(end, t * 70.0 / length)
			at.y = ctx.ground + 1.7 + 30.0 * (1.0 - cos(t * 0.9)) * 0.97
			# Fast turning for a second in every four, otherwise looking along the run.
			if fmod(t, 4.0) < 1.0:
				yaw += deg_to_rad(200.0) * step
			g.player.global_position = at + Vector3.DOWN * 1.6
			g.player.velocity = Vector3.ZERO
			g.health = 100
			g.camera.global_position = at
			g.camera.global_rotation = Vector3(-0.12 + 0.1 * sin(t * 1.3), yaw, 0)
			if int(t * 2.0) > shot:
				shot = int(t * 2.0)
				if shot % 2 == 0:
					root.get_viewport().get_texture().get_image().save_png("%s/t%02d_%02d.png" % [ProjectSettings.globalize_path(out), m, shot / 2])
					skip = 2      # the saving frame and the one after it are the tool's own cost
		times.sort()
		var mean := 0.0
		for x in times:
			mean += x
		mean /= maxf(times.size(), 1)
		var far_need: float = Profiles.of(m).get("far", 4000.0)
		print("TRAVERSE map=%d frames=%d mean=%.1fms p95=%.1fms worst=%.1fms far=%.0f need=%.0f spikes=%s" % [m, times.size(), mean, times[int(times.size() * 0.95)], times[-1], g.camera.far, far_need, spikes])
	quit()
