extends SceneTree
# Pictures of HOGPOCALYPSE's enemies, made by the game's own spawn code and lit by the bayou.
#   godot_console --path . --screen 1 --resolution 1280x720 --script res://tools/hog_art_shot.gd -- <folder> <tag> [part]
# part: faces, sheet, range, fog, menu or all.

var g
var inv
var out := ""
var tag := ""
var cam: Camera3D
var fill: OmniLight3D
var home := Vector3.ZERO
var ahead := Vector3.FORWARD
var side := Vector3.RIGHT
var live: Array = []

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in n:
		if g.game_state == "paused":
			g._overlay_primary()
		g.health = 100
		for a in live:
			if is_instance_valid(a) and a.alive and a.mounted:
				a._ride(1.0 / 60.0)
		await physics_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])

# `at` is metres ahead of the stage and to its side; `turn` swings the enemy off facing the camera.
func make(kind_name: String, away: float, across: float, turn := 0.0, look := 0) -> Array:
	var made := []
	var kind: Dictionary = inv.kind_of(kind_name)
	var at := home + ahead * away + side * across
	var mount_name: String = kind.get("rides", "")
	seed(1000 + look * 77 + kind_name.hash() % 1000)
	if mount_name != "":
		var steed = inv._add(inv.kind_of(mount_name), at, 1.0, 1.0, 0)
		made.append(steed)
	kind["look"] = look
	var alien = inv._add(kind, at, 1.0, 1.0, 0)
	made.append(alien)
	for a in made:
		a.rotation.y = atan2(ahead.x, ahead.z) + turn
	if mount_name != "":
		made[1].ride(made[0])
	live.append_array(made)
	return made

func clear() -> void:
	for a in live:
		if is_instance_valid(a):
			a.free()
	live.clear()
	inv.aliens.clear()

func view(from: Vector3, to: Vector3, fov: float, lit: float) -> void:
	cam.position = from
	cam.look_at(to)
	cam.fov = fov
	fill.position = from + Vector3.UP * 0.6 + side * 0.8
	fill.light_energy = lit

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	tag = args[1]
	var part: String = args[2] if args.size() > 2 else "all"
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	current_scene = g
	while g.warming or g.game_state != "title":
		await process_frame
	inv = g.invasion
	g.screen._start_invasion(MapCatalog.BAYOU)
	while g.loading_match or g.game_state == "title" or not inv.active:
		await process_frame
	await frames(90)
	inv.active = false          # nobody moves while the picture is taken
	g.hud_ui.visible = false
	for child in g.get_children():
		if child is CanvasLayer:
			child.visible = false
	home = Vector3(0, 0.0, 20.0)
	ahead = Vector3(0, 0, -1)
	side = Vector3(1, 0, 0)
	g.player.global_position = home - ahead * 40.0 + Vector3.UP * 0.2
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	fill = OmniLight3D.new()
	fill.omni_range = 14.0
	fill.light_color = Color(1.0, 0.93, 0.82)
	root.add_child(fill)
	if part == "menu":
		# Leave the left half of the frame for the game controls.
		var rim := OmniLight3D.new()
		rim.light_color = Color("ff3216")
		rim.omni_range = 5.5
		rim.light_energy = 6.8
		rim.position = home + Vector3(1.8, 1.75, -1.55)
		root.add_child(rim)
		fill.light_color = Color("8dcfd0")
		make("hog_butcher", 3.2, -0.95, -0.6, 2)
		make("hog_walker", 2.85, 1.35, -0.16, 4)
		make("hog_feral", 0.0, 0, -0.28, 0)
		await frames(35)
		view(home + Vector3(-1.1, 0.62, 3.5), home + Vector3(-1.2, 0.98, 0), 44, 1.8)
		await frames(5)
		await shot("menu")
		view(home + Vector3(-0.91, 1.04, 2.5), home + Vector3(-0.97, 0.99, 0), 46, 2.5)
		await frames(5)
		await shot("close")
	if part in ["all", "faces"]:
		for entry in [["hog_walker", 1.75], ["hog_squealer", 1.4], ["hog_butcher", 2.0], ["hog_feral", 0.9], ["hog_tusker", 1.6], ["hog_raider", 2.0], ["hog_lantern", 2.0], ["hog_boss_rider", 2.2]]:
			var name: String = entry[0]
			var high: float = entry[1]
			var riding: bool = inv.kind_of(name).has("rides")
			var walker := name in ["hog_walker", "hog_squealer", "hog_butcher"]
			make(name, 0.0, 0.0, 0.0 if walker else -1.4 if riding else -0.65, 2 if name == "hog_butcher" else 3)
			await frames(40)
			var back := 2.6 if walker else 4.6 if riding else 3.6 if name == "hog_tusker" else 2.5
			view(home - ahead * back + Vector3.UP * high * (1.15 if riding else 0.82), home + Vector3.UP * high * 0.55, 52.0, 1.4)
			await frames(3)
			await shot("face_" + name)
			if walker:
				var head: Vector3 = home + Vector3.UP * (high * 0.9 if name != "hog_walker" else 1.05)
				view(head - ahead * 0.95 + Vector3.UP * 0.05, head, 45.0, 0.9)
				await frames(3)
				await shot("head_" + name)
			clear()
			await frames(2)
	if part in ["all", "sheet"]:
		for look in 8:
			make("hog_walker" if look < 6 else "hog_squealer" if look == 6 else "hog_butcher", float(look % 2) * 1.6, (look - 3.5) * 1.1, 0.0, look)
		await frames(40)
		view(home - ahead * 4.4 + Vector3.UP * 2.0, home + ahead * 0.6 + Vector3.UP * 0.9, 68.0, 1.6)
		await frames(3)
		await shot("family")
		clear()
		await frames(2)
		for look in 8:
			make("hog_feral" if look < 6 else "hog_tusker", float(look % 2) * 2.8, (look - 3.5) * 1.5, -1.0, look)
		await frames(40)
		view(home - ahead * 6.0 + Vector3.UP * 2.6, home + ahead * 1.0 + Vector3.UP * 0.6, 68.0, 1.8)
		await frames(3)
		await shot("hogs")
		clear()
		await frames(2)
	if part in ["all", "range", "fog"]:
		var mix := ["hog_walker", "hog_feral", "hog_raider", "hog_walker", "hog_squealer", "hog_tusker", "hog_butcher", "hog_feral", "hog_lantern", "hog_walker", "hog_boss_rider", "hog_feral", "hog_walker", "hog_squealer"]
		for i in mix.size():
			make(mix[i], 2.0 + (i % 4) * 3.4, ((i * 5) % mix.size() - mix.size() / 2) * 1.1, 0.25 * (i % 3 - 1), i)
		await frames(50)
		view(home - ahead * 4.0 + Vector3.UP * 1.7, home + ahead * 6.0 + Vector3.UP * 0.9, 70.0, 0.0)
		if part != "fog":
			await frames(3)
			await shot("swarm_mid")
			view(home - ahead * 18.0 + Vector3.UP * 3.0, home + ahead * 5.0 + Vector3.UP * 0.8, 60.0, 0.0)
			await frames(3)
			await shot("swarm_far")
		if part in ["all", "fog"]:
			g.mp.env_weather = load("res://weather/forecast.gd").SHADOW
			view(home - ahead * 3.0 + Vector3.UP * 1.7, home + ahead * 6.0 + Vector3.UP * 0.9, 70.0, 0.0)
			await frames(30)
			await shot("swarm_fog")
	print("DONE")
	quit()
