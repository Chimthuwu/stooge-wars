extends SceneTree
# Pictures of an outbreak, in a real window: the circles, the marks, the posts, a horde coming, every
# kind side by side, damaged bodies, the HUD and the survival map.
#   ID=lowline godot_console --path . --screen 1 --resolution 1280x720 --script res://tools/zombie_shot.gd -- <folder>
#   WAVE=6  ONLY=ritual,marks,post,horde,kinds,wounds,map,errand,rally
var g
var z
var folder := ""
var id := ""
var held := Transform3D()

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	id = OS.get_environment("ID") if OS.get_environment("ID") != "" else "lowline"
	DirAccess.make_dir_recursive_absolute(folder)
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func want(what: String) -> bool:
	var only := OS.get_environment("ONLY")
	return only == "" or what in only.split(",")

func wait(n: int) -> void:
	for i in n:
		g.health = 100
		if g.game_state != "playing": g.game_state = "playing"
		await process_frame

func stand(at: Vector3, look: Vector3) -> void:
	g.player.global_position = at
	g.player.velocity = Vector3.ZERO
	var to := look - (at + Vector3.UP * 0.65)
	g.player.rotation = Vector3(0, atan2(-to.x, -to.z), 0)
	g.camera.rotation = Vector3(atan2(to.y, Vector2(to.x, to.z).length()), 0, 0)

func shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [folder, id, name])
	print("SHOT ", name)

# Somewhere to stand `far` from `at` with a clear view of it.
func view_of(at: Vector3, far: float) -> Vector3:
	for reach in [far, far * 0.75, far * 0.5]:
		for k in 12:
			var p: Vector3 = at + Vector3(reach, 0, 0).rotated(Vector3.UP, TAU * k / 12.0)
			if z.clear_walk(at + Vector3.UP * 0.1, p + Vector3.UP * 0.1): return p + Vector3.UP * 0.95
	return at + Vector3(far, 1.5, 0)

func clear() -> void:
	for a in z.actors.values(): a.queue_free()
	z.actors.clear()

func open_ground() -> Array:
	var best := [z.rally, Vector3.FORWARD]
	var most := 0.0
	for e in z.entries:
		if e.zone != "street" and z.entries.any(func(v): return v.zone == "street"): continue
		for k in 8:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8.0)
			for d in [26.0, 18.0, 12.0]:
				if d > most and z.clear_walk(e.position + Vector3.UP * 0.1, e.position + way * d + Vector3.UP * 0.1):
					most = d
					best = [e.position, way]
	return best

func run() -> void:
	while g.warming: await process_frame
	for i in 5: await process_frame
	z = g.zombie
	await z.start(id)
	while g.loading_match: await process_frame
	await wait(30)
	z.wave = int(OS.get_environment("WAVE")) if OS.get_environment("WAVE") != "" else 6
	if want("rally"):
		z.set_physics_process(false)
		await wait(150)
		shot("rally")
		z.set_physics_process(true)
	z.phase = "prep"
	z.phase_left = 999.0
	var dress = z.provider.dressing
	print("STATS ", dress.stats, " ", dress.occult.stats)
	clear()
	if want("ritual"):
		var k := 0
		for s in dress.occult.sites.slice(0, 2):
			stand(view_of(s.at, 5.0), s.at + Vector3.UP * 0.2)
			await wait(50)
			shot("ritual%d" % k)
			k += 1
	if want("marks"):
		var k := 0
		for key in ["hand", "drip", "scrawl", "smear"]:
			var rows: Array = dress.occult._marks.get(key, [])
			if rows.is_empty(): continue
			var t: Transform3D = rows[rows.size() / 2]
			var n := t.basis.z.normalized()
			stand(t.origin + (n if absf(n.y) < 0.5 else Vector3(0.6, 0.35, 0.6)) * 3.6 + (Vector3.ZERO if absf(n.y) < 0.5 else Vector3.UP), t.origin)
			g.player.set_physics_process(false)
			await wait(12)
			shot("mark_" + key)
	if want("post"):
		for node in dress.occult.get_children():
			if node.name.begins_with("EvacuationPost"):
				stand(view_of(node.global_position, 6.0), node.global_position + Vector3.UP * 0.5)
				await wait(40)
				shot("post")
				break
	var ground := open_ground()
	var here: Vector3 = ground[0]
	var ahead: Vector3 = ground[1]
	var side := ahead.cross(Vector3.UP)
	if want("kinds"):
		z.set_physics_process(false)
		stand(here + Vector3.UP * 0.95, here + ahead * 6.0 + Vector3.UP * 0.9)
		var i := 0
		for kind in z.Kinds.KINDS:
			var a = z.create(80000 + i, here + ahead * 6.0 + side * (i - 3.5) * 1.35, kind, "ambient")
			a.rotation.y = atan2(ahead.x, ahead.z)
			a.state = "WANDER"
			i += 1
		for k in 60:
			for a in z.actors.values(): a.animate(1.0 / 60.0)
			await wait(1)
		shot("kinds")
		clear()
	if want("wounds"):
		z.set_physics_process(false)
		stand(here + Vector3.UP * 0.95, here + ahead * 4.5 + Vector3.UP * 0.8)
		var i := 0
		for cut in [["larm"], ["rarm", "larm"], ["head"], ["lleg"], ["lleg", "rleg"]]:
			var a = z.create(81000 + i, here + ahead * 4.5 + side * (i - 2.0) * 1.4, "shambler", "ambient")
			a.rotation.y = atan2(ahead.x, ahead.z)
			for zone in cut: a.body.sever(zone, Vector3.UP * 2.0 + side)
			a.body.bloody(0.8)
			if "lleg" in cut: a._drop_to_crawl()
			i += 1
		for k in 80:
			z._tumble(1.0 / 60.0)
			for a in z.actors.values(): a.animate(1.0 / 60.0)
			await wait(1)
		shot("wounds")
		clear()
	z.set_physics_process(true)
	if want("bodies"):
		stand(here + Vector3.UP * 0.95, here + ahead * 3.4)
		z.phase = "prep"
		z.phase_left = 999.0
		var pile := []
		for i in 9:
			pile.append(z.create(84000 + i, here + ahead * (2.6 + (i / 3) * 1.3) + side * ((i % 3) - 1) * 1.3 + Vector3.UP * 0.1, z.Kinds.KINDS.keys()[[0, 1, 5, 0, 7, 1, 2, 0, 5][i]], "ambient"))
		await wait(12)
		for a in pile:
			for k in 40:
				if a.alive: a.take(14.0, g.player.global_position, ["lleg", "torso", "rleg", "larm", "torso"][k % 5])
		await wait(260)
		shot("bodies")
		clear()
	if want("horde"):
		stand(here + Vector3.UP * 0.95, here + ahead * 12.0 + Vector3.UP * 0.6)
		z.phase = "wave"
		z.wave_total = 60
		z.wave_spawned = 40
		z.mood = "horde"
		await wait(200)
		for i in 34:
			var at: Vector3 = here + ahead * (9.0 + (i / 6) * 2.4) + side * ((i % 6) - 2.5) * 1.5
			var a = z.create(82000 + i, at + Vector3.UP * 0.1, z.Kinds.pick(8, z.rng.randf(), ""), "wave")
			a.state = "CHASE"
			a.goal = here
			a.memory = 9.0
		await wait(45)
		shot("horde")
		await wait(60)
		shot("horde_close")
		clear()
	if want("errand"):
		z.phase = "wave"
		z.wave_total = 40
		z.wave_spawned = 40
		z.wave_killed = 12
		z.mood = ""
		for wave in [2, 3, 4, 5, 6, 7]:
			z.task.open(wave)
			if z.task.state != 1 or FileAccess.file_exists("%s/%s_errand_%s.png" % [folder, id, z.task.kind]): continue
			stand(view_of(z.task.at, 5.0), z.task.at + Vector3.UP * 0.7)
			z.task.progress = 0.4
			await wait(30)
			shot("errand_" + z.task.kind)
	if want("map"):
		z.task.open(3)
		z.phase = "wave"
		for i in 26: z.create(83000 + i, z.entries[(i * 7) % z.entries.size()].position + Vector3.UP * 0.1, "shambler", "wave")
		for c in z.caches: z.chart.known[c.get_instance_id()] = true
		while not z.chart.ready_at: await wait(1)
		stand(z.rally + Vector3.UP * 0.95, z.rally + ahead * 10.0)
		z.chart.open = true
		await wait(110)
		shot("map")
		z.chart.open = false
	quit()
