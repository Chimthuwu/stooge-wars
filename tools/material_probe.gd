extends SceneTree
# Diagnostic (no pass/fail): which materials cover each arena, and how much. For every map given, builds
# it headless and tallies every drawn surface by its material's identity (shader path or the textures it
# carries), with the area it covers (from triangle areas, in m2), the number of instances, and whether
# the surface is mostly floor (normal up) or wall. Prints the top entries per map.
#   godot --headless --path . --script res://tools/material_probe.gd -- <map,map,...> [top]

var g
var maps := []
var top := 14

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		for part in args[0].split(","):
			maps.append(int(part))
	if args.size() > 1:
		top = int(args[1])
	g = load("res://Main.tscn").instantiate()
	g.menu_city = false
	root.add_child(g)
	run.call_deferred()

static func identity(m: Material) -> String:
	if m == null:
		return "<none>"
	if m is ShaderMaterial:
		var path: String = m.shader.resource_path if m.shader else ""
		if path == "" and m.shader:
			var first: String = m.shader.code.substr(0, 400).replace("\n", " ")
			path = "inline:" + str(m.shader.code.hash() % 100000) + " " + first.substr(0, 60)
		var tex := []
		for p in m.shader.get_shader_uniform_list() if m.shader else []:
			var v = m.get_shader_parameter(p.name)
			if v is Texture2D and v.resource_path != "":
				tex.append(v.resource_path.get_file())
		var mode = m.get_shader_parameter("mode")
		return "shader %s%s%s" % [path, (" mode=%s" % mode) if mode != null else "", (" " + ",".join(tex.slice(0, 3))) if not tex.is_empty() else ""]
	if m is StandardMaterial3D:
		var t: Texture2D = m.albedo_texture
		var name: String = "tex=" + (t.resource_path.get_file() if t and t.resource_path != "" else ("generated" if t else "none"))
		return "standard %s%s" % [name, " vcol" if m.vertex_color_use_as_albedo else ""]
	return m.get_class()

func _area(mesh: Mesh, s: int, xf: Transform3D) -> Vector2:
	var arrays := mesh.surface_get_arrays(s)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx = arrays[Mesh.ARRAY_INDEX]
	var up := 0.0
	var all := 0.0
	var count: int = idx.size() if idx != null and idx.size() > 0 else v.size()
	for i in range(0, count - 2, 3):
		var a: Vector3 = xf * v[idx[i] if idx != null and idx.size() > 0 else i]
		var b: Vector3 = xf * v[idx[i + 1] if idx != null and idx.size() > 0 else i + 1]
		var c: Vector3 = xf * v[idx[i + 2] if idx != null and idx.size() > 0 else i + 2]
		var n := (b - a).cross(c - a)
		var area := n.length() * 0.5
		all += area
		if n.length() > 0.0 and absf(n.normalized().y) > 0.7:
			up += area
	return Vector2(all, up)

func run() -> void:
	await process_frame
	for choice in maps:
		g.arena_choice = choice
		g.mp.bot_count = 0
		g._build_arena()
		for i in 6:
			await process_frame
		var tally := {}
		for mi: MeshInstance3D in g.arena_root.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree() or not (mi.mesh is ArrayMesh or mi.mesh is PrimitiveMesh):
				continue
			if str(mi.get_path()).contains("Horizon"):
				continue
			for s in mi.mesh.get_surface_count():
				var m: Material = mi.material_override
				if m == null: m = mi.get_surface_override_material(s)
				if m == null: m = mi.mesh.surface_get_material(s)
				var key := identity(m)
				var a := Vector2.ZERO
				if mi.mesh is ArrayMesh:
					a = _area(mi.mesh, s, mi.global_transform)
				else:
					var box: AABB = mi.global_transform * mi.get_aabb()
					a = Vector2(2.0 * (box.size.x * box.size.y + box.size.y * box.size.z + box.size.x * box.size.z), box.size.x * box.size.z * 2.0)
				if not tally.has(key):
					tally[key] = [0.0, 0.0, 0]
				tally[key][0] += a.x
				tally[key][1] += a.y
				tally[key][2] += 1
		var keys := tally.keys()
		keys.sort_custom(func(x, y): return tally[x][0] > tally[y][0])
		var total := 0.0
		for k in keys: total += tally[k][0]
		print("MAP %d %s  materials=%d  area=%.0f m2" % [choice, MapCatalog.NAMES[choice], keys.size(), total])
		for k in keys.slice(0, top):
			print("  %6.1f%%  floor %3.0f%%  x%-4d %s" % [100.0 * tally[k][0] / maxf(total, 1.0), 100.0 * tally[k][1] / maxf(tally[k][0], 0.001), tally[k][2], k.substr(0, 150)])
	quit(0)
