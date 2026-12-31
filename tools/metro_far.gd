extends SceneTree
# The city seen from afar, in blocks of four tiles by four: one mesh in place of up to forty. Run it after
# any tools/metro_bake.gd.
#   godot --headless --path . --script res://tools/metro_far.gd
const Plan := preload("res://metro/plan.gd")
const OUT := "res://metro/tiles/blocks/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for old in DirAccess.get_files_at(OUT): DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + old))
	var blocks := {}
	for id: String in Plan.ALL:
		var facts: Dictionary = load("res://metro/%s_facts.res" % id).get_meta("facts")
		for row: Array in facts.tiles:
			if not row[2]: continue
			var key: Vector2i = row[0]
			var home := Vector2i(floori(key.x / float(Plan.BLOCK)), floori(key.y / float(Plan.BLOCK)))
			if not blocks.has(home): blocks[home] = []
			blocks[home].append([load("res://metro/tiles/%s/far_%d_%d.res" % [id, key.x, key.y]), facts.at])
	var triangles := 0
	for home: Vector2i in blocks:
		var into := {}
		for part: Array in blocks[home]:
			var mesh: ArrayMesh = part[0]
			for i in mesh.get_surface_count():
				var material := mesh.surface_get_material(i)
				var a := mesh.surface_get_arrays(i)
				if not into.has(material): into[material] = {}
				var all: Dictionary = into[material]
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				for k in v.size(): v[k] += part[1]
				a[Mesh.ARRAY_VERTEX] = v
				var base: int = all[Mesh.ARRAY_VERTEX].size() if all.has(Mesh.ARRAY_VERTEX) else 0
				var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
				for k in order.size(): order[k] += base
				a[Mesh.ARRAY_INDEX] = order
				for q in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
					if a[q] == null: continue
					if all.has(q): all[q].append_array(a[q])
					else: all[q] = a[q]
		var whole := ArrayMesh.new()
		for material in into:
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			for q in into[material]:
				if q == Mesh.ARRAY_INDEX or into[material][q].size() == into[material][Mesh.ARRAY_VERTEX].size(): arrays[q] = into[material][q]
			whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			whole.surface_set_material(whole.get_surface_count() - 1, material)
			triangles += arrays[Mesh.ARRAY_INDEX].size() / 3
		ResourceSaver.save(whole, OUT + "%d_%d.res" % [home.x, home.y], ResourceSaver.FLAG_COMPRESS)
	print("RESULT metro_far blocks=%d triangles=%d" % [blocks.size(), triangles])
	quit()
