extends SceneTree
# The world beyond the arenas (horizon/): every profiled map builds its far world once, with geometry,
# within a time budget, adds no collision and nothing a bot or a shot can touch, reaches the camera out
# to it, and gives the sky the place's own clouds; a map without a profile (Helix, underground) gets
# none, and its sky, fog and camera are the same whether it is built first or straight after a map that
# had one. Jurassic Island keeps its sky clear of the watching eye.
#   godot --headless --path . --script res://tools/horizon_check.gd [-- map map ...]
# Headless: says nothing about how it looks (tools/horizon_shot.gd takes the pictures).

const Profiles := preload("res://horizon/profiles.gd")
const SKY_SHADER := preload("res://horizon/sky.gdshader")

var g
var failures := 0
var passed := 0

func check(value, label) -> void:
	print("CHECK ", "PASS " if value else "FAIL ", label)
	if value: passed += 1
	else: failures += 1

func _initialize() -> void:
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

func _build(choice: int) -> Node:
	g.arena_choice = choice
	g.mp.bot_count = 0
	g._build_arena()
	for i in 4:
		await process_frame
	return g.arena_root.get_node_or_null("Horizon") if is_instance_valid(g.arena_root) else null

func _air() -> Dictionary:
	var env: Environment = g.world_environment.environment
	return {"sky": env.sky.sky_material, "fog": env.fog_density, "fog_colour": env.fog_light_color, "fog_sky": env.fog_sky_affect,
		"mode": env.sky.process_mode, "size": env.sky.radiance_size, "far": g.camera.far}

func run() -> void:
	await process_frame
	await process_frame
	var only := OS.get_cmdline_user_args()
	var maps: Array = Profiles.MAPS.keys()
	maps.sort()
	for choice in maps:
		if not only.is_empty() and not str(choice) in only: continue
		var started := Time.get_ticks_msec()
		var horizon = await _build(choice)
		print("built ", choice, " in ", Time.get_ticks_msec() - started, " ms")
		var name: String = MapCatalog.NAMES[choice] if choice < MapCatalog.NAMES.size() else str(choice)
		check(horizon != null, "%s: the far world is built" % name)
		if horizon == null: continue
		var verts := 0
		for mi: MeshInstance3D in horizon.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh is ArrayMesh:
				for s in mi.mesh.get_surface_count():
					verts += mi.mesh.surface_get_array_len(s)
		check(verts > 1000, "%s: it has geometry (%d vertices)" % [name, verts])
		check(float(horizon.stats.get("build_ms", 0.0)) < 1500.0, "%s: built in %.0f ms" % [name, horizon.stats.get("build_ms", 0.0)])
		var solid := horizon.find_children("*", "CollisionObject3D", true, false).size() + horizon.find_children("*", "CollisionShape3D", true, false).size()
		check(solid == 0, "%s: nothing in it is solid" % name)
		var nav := horizon.find_children("*", "NavigationRegion3D", true, false).size()
		check(nav == 0, "%s: nothing in it is walkable" % name)
		check(g.camera.far >= float(Profiles.of(choice).get("far", 4000.0)) - 1.0, "%s: the camera reaches it (%.0f m)" % [name, g.camera.far])
		var sky = g.world_environment.environment.sky.sky_material
		check(sky is ShaderMaterial and sky.shader == SKY_SHADER, "%s: the sky is the horizon sky" % name)
		if sky is ShaderMaterial:
			check(sky.has_meta("horizon_place"), "%s: the sky carries the place's clouds" % name)
		# Built again on the same root, nothing doubles.
		const Horizon := preload("res://horizon/horizon.gd")
		check(Horizon.attach(g, g.arena_root, choice) == null, "%s: a second attach does nothing" % name)
		if choice == MapCatalog.JURASSIC:
			var eyes := 0
			for node in g.arena_root.get_children():
				if node.get("no_sky") != null and not node.no_sky:
					eyes += 1
			check(eyes == 0, "Jurassic Island: no great eye in its sky")
		# The wall eyes: on Jurassic Island they are the park's security cameras, everywhere else eyes.
		var watcher: Node = g.arena_root.get_node_or_null("Watchers")
		if watcher:
			for i in 90:
				await process_frame
			var odd := 0
			var cams := 0
			for child in watcher.get_children():
				if child == watcher.sky:
					continue
				if child.name.begins_with("SecurityCamera"):
					cams += 1
				else:
					odd += 1
			if choice == MapCatalog.JURASSIC:
				check(watcher.grounded and odd == 0, "Jurassic Island: no supernatural eye on its walls (%d cameras)" % cams)
			else:
				check(not watcher.grounded and cams == 0, "%s: the wall eyes are eyes" % name)
		# Lakes and harbours of the map's own give back its sky.
		var lakes: Array = horizon.get("lakes")
		if lakes and not lakes.is_empty():
			check(lakes.all(func(m): return float(m.get_shader_parameter("sky_amount")) > 0.1), "%s: its own water reflects the sky (%d)" % [name, lakes.size()])
	# A map with no far world: the same air built fresh and straight after one that had one.
	if only.is_empty():
		var plain = await _build(MapCatalog.HELIX)
		check(plain == null, "Helix Station: no far world underground")
		var fresh := _air()
		await _build(MapCatalog.JURASSIC)
		await _build(MapCatalog.FOGBOUND)
		await _build(MapCatalog.HELIX)
		var after := _air()
		for key in fresh:
			check(fresh[key] == after[key] if not (fresh[key] is float) else absf(fresh[key] - after[key]) < 0.0001,
				"Helix Station: %s comes back after Jurassic and Fogbound (%s / %s)" % [key, fresh[key], after[key]])
	if OS.get_environment("FORCE_FAIL") != "":
		check(false, "forced failure")
	print("RESULT horizon_check passed=%d failed=%d" % [passed, failures])
	quit(1 if failures > 0 or passed == 0 else 0)
