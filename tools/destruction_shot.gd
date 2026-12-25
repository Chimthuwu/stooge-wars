extends SceneTree
# Props before, during and after being broken, and put back, in a real window. Diagnostic.
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/destruction_shot.gd -- <folder>
# MAPS=16,10 chooses the arenas; SPOTS=3 how many places in each.

var game: Node
var path := "res://.godot/destruction_shots"
var camera: Camera3D

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		path = args[0]
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [path, name])
	print("SHOT ", name)

# A clear place to look at `rec` from, or INF.
func _seat(rec: Dictionary) -> Vector3:
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var target: Vector3 = rec.base + Vector3.UP * 1.2
	for turn in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 16.0)
		var from: Vector3 = rec.base + way * 11.0 + Vector3.UP * 3.6
		var ray := PhysicsRayQueryParameters3D.create(from, target, 1)
		var found := space.intersect_ray(ray)
		if found.is_empty() or (found.collider.has_meta("prop") and (found.position as Vector3).distance_to(target) < 4.0):
			return from
	return Vector3.INF

func _run() -> void:
	while game.warming or game.game_state != "title":
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var maps := OS.get_environment("MAPS").split(",", false)
	if maps.is_empty():
		maps = PackedStringArray(["16", "10", "7"])
	var spots := int(OS.get_environment("SPOTS")) if OS.get_environment("SPOTS") != "" else 2
	camera = Camera3D.new()
	camera.fov = 70
	root.add_child(camera)
	for map in maps:
		game.arena_choice = int(map)
		game.mp.vehicles_on = true
		game.mp.configure(false, 0, 0, false)
		game.mp.env_time = 2
		game.mp.env_weather = 1
		game._build_arena()
		game._start_match()
		game.screen.visible = false
		game.hud.visible = false
		game.health = 100000
		await _wait(1.0)
		var d = game.destruction
		# The busiest few places, far from each other.
		var scored: Array = []
		for rec: Dictionary in d.records:
			var kinds := {}
			for id: int in d.ids_near(rec.center, 6.0):
				kinds[d.records[id].kind] = true
			scored.append([kinds.size() * 10 + d.ids_near(rec.center, 6.0).size(), rec])
		scored.sort_custom(func(a, b): return a[0] > b[0])
		var done: Array = []
		for entry: Array in scored:
			if done.size() >= spots:
				break
			var rec: Dictionary = entry[1]
			if done.any(func(p): return p.distance_to(rec.base) < 60.0):
				continue
			camera.global_position = rec.base + Vector3(8, 4, 8)
			game.player.global_position = rec.base + Vector3(0, 40, 0)
			await _wait(0.2)
			var from := _seat(rec)
			if not from.is_finite():
				continue
			done.append(rec.base)
			camera.look_at_from_position(from, rec.base + Vector3.UP * 1.4, Vector3.UP)
			camera.make_current()
			for i in 30:
				game.player.global_position = rec.base + Vector3(0, 60, 0)
				game.player.velocity = Vector3.ZERO
				await process_frame
			var name := "m%s_%d" % [map, done.size()]
			await _save(name + "_a_before")
			var push: Vector3 = camera.global_transform.basis.x
			var broke: Array = []
			for id: int in d.ids_near(rec.center, 9.0):
				broke.append(d.records[id].kind)
				d.destroy(id, push, 20.0)
			print("broke ", broke)
			await _wait(0.3)
			await _save(name + "_b_breaking")
			await _wait(2.5)
			await _save(name + "_c_after")
			d.restore()
			await _wait(0.3)
			await _save(name + "_d_restored")
	quit()
