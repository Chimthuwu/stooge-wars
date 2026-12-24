extends SceneTree
# The ground and walls (surface/): every profiled arena dresses its own surfaces with the texture sets,
# a bounded number of shared materials, every one with its textures bound; adds no collision; lays its
# decals on real ground; Deck 16 (Epic's textures) is left alone. The modes' variants reach every
# surface material and the city shader, fade back out, and are gone after leaving: the next build starts
# clean. The decal atlas and every set named by a profile exist. Strict: exits 1 on any failure.
#   godot --headless --path . --script res://tools/surface_check.gd [-- map map ...]
# Headless: says nothing about how it looks (tools/surface_shot.gd takes the pictures).

const Profiles := preload("res://surface/profiles.gd")
const Sets := preload("res://surface/sets.gd")
const Decals := preload("res://surface/decals.gd")
const ArenaArt := preload("res://arena_art.gd")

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

func _shapes(node: Node) -> int:
	return node.find_children("*", "CollisionShape3D", true, false).size() if is_instance_valid(node) else 0

func run() -> void:
	while g.warming:
		await process_frame
	if OS.get_environment("FORCE_FAIL") == "1":
		check(false, "FORCE_FAIL")
	# Every set a profile or the city shader names is a set that ships, with all three maps.
	var named := {}
	for m in Profiles.MAPS:
		var p: Dictionary = Profiles.MAPS[m]
		for group in [p.get("families", {}), p.get("files", {})]:
			for k in group:
				for slot in ["floor", "wall"]:
					if group[k].has(slot):
						named[group[k][slot]] = true
	for mode in ArenaArt.SETS:
		for theme in ArenaArt.SETS[mode]:
			for n in ArenaArt.SETS[mode][theme]:
				named[n] = true
	var missing: Array = []
	for n in named:
		if not Sets.SETS.has(n):
			missing.append(n)
		for part in ["a", "n", "r"]:
			if not ResourceLoader.exists("res://art/surface/%s_%s.jpg" % [n, part]):
				missing.append("%s_%s" % [n, part])
	check(missing.is_empty(), "every named set ships with colour, normal and roughness %s" % [missing])
	check(ResourceLoader.exists("res://art/surface/decals.png"), "the decal atlas ships")

	var maps: Array = []
	for a in OS.get_cmdline_user_args():
		maps.append(int(a))
	if maps.is_empty():
		maps = Profiles.MAPS.keys()
		maps.append(MapCatalog.DECK16)
	var city_mats: Array = []
	for choice in maps:
		g.arena_choice = choice
		g.mp.bot_count = 0
		g._build_arena()
		var s: Node = null
		for i in 8:
			await process_frame
			s = g.arena_root.get_node_or_null("Surfaces") if is_instance_valid(g.arena_root) else null
		var name: String = MapCatalog.NAMES[choice]
		if not Profiles.MAPS.has(choice):
			check(s == null, "%s: no surface pass (no profile)" % name)
			continue
		check(s != null, "%s: the surface pass is attached" % name)
		if s == null:
			continue
		print("  %s: meshes %d, dressed %d, materials %d, skipped %s" % [name, s.stats.meshes, s.stats.dressed, s.mats.size(), s.stats.skipped])
		check(s.stats.dressed > 0, "%s: surfaces dressed (%d)" % [name, s.stats.dressed])
		check(s.mats.size() > 0 and s.mats.size() <= 400, "%s: shared materials, bounded (%d)" % [name, s.mats.size()])
		var bound := true
		for m: ShaderMaterial in s.mats:
			for slot in ["floor_a", "floor_n", "floor_r", "wall_a", "wall_n", "wall_r"]:
				if m.get_shader_parameter(slot) == null:
					bound = false
		check(bound, "%s: every material has its sets bound" % name)
		var bodies: int = s.find_children("*", "CollisionObject3D", true, false).size() + _shapes(s)
		check(bodies == 0, "%s: no collision in anything the pass made (%d)" % [name, bodies])
		if Decals.STYLE.has(choice):
			var d: Node = s.get("decals")
			check(d != null and int(d.get_meta("count", 0)) > 0, "%s: decals laid (%d)" % [name, int(d.get_meta("count", 0)) if d else 0])
			if d:
				var floating := 0
				var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
				var mi: MeshInstance3D = d.get_node_or_null("Decals_base")
				if mi:
					var faces: PackedVector3Array = mi.mesh.get_faces()
					var k := 0
					while k < faces.size():
						var p := faces[k]
						var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, p + Vector3.DOWN * 0.3, 1))
						var side := false
						for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
							if not space.intersect_ray(PhysicsRayQueryParameters3D.create(p + dir * 0.3, p - dir * 0.3, 1)).is_empty():
								side = true
						if hit.is_empty() and not side:
							floating += 1
						k += 7
				check(floating == 0, "%s: no decal corner in the air (%d)" % [name, floating])
		# The weather still wets what the pass dressed (it gathers its surfaces after the pass has run).
		var weather: Node = g.arena_root.find_child("DistrictWeather", true, false)
		if weather:
			for i in 900:
				if weather.ready_to_rain:
					break
				await process_frame
			var big := 0
			var wetted := 0
			for node: Node in g.arena_root.find_children("*", "MeshInstance3D", true, false):
				var mi: MeshInstance3D = node
				if mi.mesh == null or mi.get_surface_override_material_count() == 0:
					continue
				var ours := false
				for k in mi.get_surface_override_material_count():
					var om := mi.get_surface_override_material(k) as ShaderMaterial
					if om and om in s.mats:
						ours = true
				var size: Vector3 = mi.global_transform.basis.get_scale() * mi.mesh.get_aabb().size
				if not ours or maxf(size.x * size.z, maxf(size.x, size.z) * size.y) < 4.0:
					continue
				big += 1
				if mi in weather.wet_meshes:
					wetted += 1
			check(weather.ready_to_rain and wetted == big, "%s: the rain still wets the dressed surfaces (%d of %d)" % [name, wetted, big])
		# The modes: decay and alien reach every material and the city shader, then fade back out.
		s.forced = Vector2(1, 1)
		for i in 300:
			await process_frame
			if s.decay >= 1.0:
				break
		var reached: bool = s.mats.all(func(m): return float(m.get_shader_parameter("decay")) > 0.99 and float(m.get_shader_parameter("alien")) > 0.99)
		reached = reached and s.shared.all(func(m): return float(m.get_shader_parameter("decay")) > 0.99)
		check(reached, "%s: the modes' variants reach every surface (%d + %d city)" % [name, s.mats.size(), s.shared.size()])
		city_mats.append_array(s.shared)
		var zombie_layer: Node = s.decals.get_node_or_null("Decals_zombie") if s.decals else null
		if zombie_layer:
			check(zombie_layer.visible, "%s: the zombie marks show while it runs" % name)
	# Leaving: the next map starts clean, and the shared city shader is back to normal.
	g.arena_choice = MapCatalog.BRIDGEWORKS
	g._build_arena()
	for i in 8:
		await process_frame
	var clean: bool = city_mats.all(func(m): return is_zero_approx(float(m.get_shader_parameter("decay"))) and is_zero_approx(float(m.get_shader_parameter("alien"))))
	check(clean, "after leaving, the shared city shader has no variant left (%d)" % city_mats.size())
	var s2: Node = g.arena_root.get_node_or_null("Surfaces")
	check(s2 != null and s2.mats.all(func(m): return is_zero_approx(float(m.get_shader_parameter("decay")))), "a new build starts without the variants")
	print("RESULT surface_check passed=%d failed=%d" % [passed, failures])
	quit(1 if failures > 0 or passed == 0 else 0)
