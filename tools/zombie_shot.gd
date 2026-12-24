extends SceneTree
# Before and after: one arena in ordinary Arena light and then in the Zombie Apocalypse, from the same
# cameras, plus each kind of zombie in motion as a strip of frames (the gait at its real speed).
#   godot --path . --screen 1 --resolution 1280x720 --script res://tools/zombie_shot.gd -- <out dir> [map id] [gait]
# map id is a zombie_maps id (vice_district, lowline, neon_shores, ...). "gait" adds the strips.
# Diagnostic, not a test. Always run it on the right-hand screen.

const Maps := preload("res://zombie_maps.gd")
const Kinds := preload("res://zombie/kinds.gd")

var game
var path := "user://zombie_shots"
var map_id := "vice_district"
var gaits := false
var poses := []
var frame := 0
var step := 0
var wait := 0
var phase := "build"
var actors := []
var strip_frames := []
var strip_kind := 0
var walk_dir := Vector3.RIGHT
var held := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: path = args[0]
	if args.size() > 1: map_id = args[1]
	gaits = args.has("gait")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	game = load("res://Main.tscn").instantiate()
	game.menu_city = false
	root.add_child(game)

func _hide_ui() -> void:
	for node in game.find_children("*", "CanvasLayer", true, false):
		node.visible = false
	game.viewmodel_container.visible = false
	game.camera.cull_mask &= ~game.VIEWMODEL_LAYER
	if is_instance_valid(game.screen):
		game.screen.visible = false

func _build() -> void:
	var provider = Maps.provider_for(map_id)
	game.arena_choice = provider.catalog_index
	game.mp.bot_count = 0
	game.mp.vehicles_on = false
	game.game_state = "title"
	game._build_arena()
	game.game_state = "playing"
	_hide_ui()

func _plan() -> void:
	# The same cameras before and after: the outbreak's own rally point, two spawns, the map from above
	# and the first covered place on the walking graph.
	var info: Dictionary = game.arena_info
	var nodes: Dictionary = info.get("nav_nodes", {})
	var centre := Vector3.ZERO
	for id in nodes: centre += nodes[id]
	if not nodes.is_empty(): centre /= nodes.size()
	var spawns: Array = info.get("spawn_points", [])
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	# Down the three longest open runs of the walking graph (streets, as a rule), well apart.
	var runs := []
	for e in info.get("nav_edges", []):
		if nodes.has(e[0]) and nodes.has(e[1]):
			var a: Vector3 = nodes[e[0]]
			var b: Vector3 = nodes[e[1]]
			if absf(a.y - b.y) < 1.0: runs.append([a.distance_to(b), a, b])
	runs.sort_custom(func(x, y): return x[0] > y[0])
	var picked := []
	for r in runs:
		if picked.size() >= 3: break
		if picked.any(func(q): return q[1].distance_to(r[1]) < 40.0): continue
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(r[1] + Vector3.UP * 1.7, r[2] + Vector3.UP * 1.7, 1))
		if not hit.is_empty(): continue
		picked.append(r)
	for i in picked.size():
		var r: Array = picked[i]
		var from: Vector3 = r[1] + Vector3.UP * 1.7
		poses.append(["street%d" % i, from, r[2] + Vector3.UP * 1.0])
	if picked.is_empty():
		for i in mini(3, spawns.size()):
			var at: Vector3 = spawns[(i * 5) % spawns.size()] + Vector3.UP * 1.7
			poses.append(["street%d" % i, at, centre + Vector3.UP * 1.4])
	poses.append(["above", centre + Vector3(-40, 45, -40), centre])
	for id in nodes:
		var p: Vector3 = nodes[id]
		var up: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.UP * 8.0, 1))
		if not up.is_empty():
			var ahead: Vector3 = p + Vector3(6, 0, 3)
			poses.append(["interior", p + Vector3.UP * 1.6, ahead + Vector3.UP * 1.2])
			break

func _process(_d: float) -> bool:
	if game.warming: return false
	frame += 1
	if wait > 0:
		wait -= 1
		return false
	match phase:
		"build":
			_build()
			wait = 40
			phase = "plan"
		"plan":
			_plan()
			phase = "before"
			step = 0
		"before", "after":
			if step >= poses.size():
				if phase == "before":
					game.mp.zombie = true
					game.mp.zombie_id = map_id
					game.zombie.begin()
					_hide_ui()
					var dressed = game.zombie.scene.find_child("Dressing", true, false)
					print("DRESSING ", dressed.stats if dressed else "none")
					phase = "after"
					step = 0
					wait = 50
				else:
					phase = "gait" if gaits else "done"
					step = 0
				return false
			var pose: Array = poses[step]
			game.player.global_position = pose[1] - Vector3.UP * 1.6
			game.player.velocity = Vector3.ZERO
			game.camera.global_position = pose[1]
			game.camera.look_at(pose[2], Vector3.UP)
			game.health = 100
			game.zombie.lives_total = 999
			game.viewmodel_container.visible = false
			held += 1
			if held >= 6:
				_save("%s_%s_%s" % [map_id, phase, pose[0]])
				step += 1
				held = 0
		"gait":
			_gait()
		"done":
			quit(0)
			return true
	return false

func _save(slug: String) -> void:
	var image: Image = root.get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [path, slug])
	print("SHOT ", slug)

# Each kind walks past a fixed camera at its own pace; six frames a quarter-cycle apart are joined into
# one strip, so a gait can be read without a video player.
func _gait() -> void:
	var kinds: Array = Kinds.KINDS.keys()
	if strip_kind >= kinds.size():
		phase = "done"
		return
	var z = game.zombie
	if actors.is_empty():
		for a in z.actors.values(): a.queue_free()
		z.actors.clear()
		var base: Vector3 = z.rally
		# The longest clear run on foot from the rally point, so the walker never meets a wall.
		var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
		var reach := 0.0
		for k in 24:
			var way := Vector3(1, 0, 0).rotated(Vector3.UP, k * TAU / 24.0)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(base + Vector3.UP * 0.6, base + Vector3.UP * 0.6 + way * 60.0, 1))
			var d: float = 60.0 if hit.is_empty() else base.distance_to(hit.position)
			if d > reach:
				reach = d
				walk_dir = way
		var a = z.create(9000 + strip_kind, base + Vector3.UP * 0.1, kinds[strip_kind], "ambient")
		a.state = "CHASE"
		a.goal = base + walk_dir * 60.0
		a.next = a.goal
		a.memory = 99.0
		a.think = 99.0
		actors.append(a)
		strip_frames.clear()
		step = 0
	var a = actors[0]
	z.lives_total = 999
	game.viewmodel_container.visible = false
	if step % 30 == 0:
		print("gait ", kinds[strip_kind], " alive=", a.alive, " state=", a.state, " over=", game.mp.match_over, " active=", z.active, " pos=", a.global_position, " gs=", game.game_state, " warm=", game.warming, " vel=", a.velocity, " next=", a.next, " cruise=", a.cruise)
	a.think = 99.0
	a.next = a.goal
	game.health = 100
	game.player.global_position = z.rally - walk_dir * 14.0
	var side := walk_dir.cross(Vector3.UP)
	game.camera.global_position = a.global_position + side * 4.6 + walk_dir * 0.6 + Vector3.UP * 1.1
	game.camera.look_at(a.global_position + Vector3.UP * (0.5 if a.kind.get("low", false) else 0.95), Vector3.UP)
	step += 1
	if step > 40 and step % 5 == 0 and strip_frames.size() < 6:
		var img: Image = root.get_viewport().get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		strip_frames.append(img.get_region(Rect2i(w / 2 - h / 4, 0, h / 2, h)))
	if strip_frames.size() >= 6:
		var tile: Image = strip_frames[0]
		var sheet := Image.create(tile.get_width() * 6, tile.get_height(), false, tile.get_format())
		for i in 6:
			sheet.blit_rect(strip_frames[i], Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i(i * tile.get_width(), 0))
		sheet.save_png("%s/%s_gait_%s.png" % [path, map_id, kinds[strip_kind]])
		print("GAIT %s speed %.2f m/s clip %s rate %.2f" % [kinds[strip_kind], a.seen_speed, a.clip, a.anim.speed_scale if a.anim else 0.0])
		a.queue_free()
		z.actors.erase(a.number)
		actors.clear()
		strip_kind += 1
