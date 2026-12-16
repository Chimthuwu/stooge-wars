extends SceneTree
# Native Godot scene importer for converted UT99 maps.
# Usage:
#   godot_console.exe --headless --path . --script res://tools/ut99_import.gd
# Reads ut99_imported/<slug>/godot_level.json and builds a native Godot scene
# (deck16.scn) with separate WorldGeometry, Collision, Lighting, SpawnLocations,
# Pickups, and SpecialFeatures groups, plus snapped deck16_arena.json metadata.

const SLUG := "dm_deck16"
const CHUNK_SIZE := 16.0

func _initialize() -> void:
	var base_dir := "res://ut99_imported/%s" % SLUG
	var json_path := "%s/godot_level.json" % base_dir
	if not FileAccess.file_exists(json_path):
		push_error("Missing intermediate file: %s. Run tools/ut99_convert.py first." % json_path)
		quit(1)
		return

	var text := FileAccess.get_file_as_string(json_path)
	var data = JSON.parse_string(text)
	if not (data is Dictionary):
		push_error("Invalid JSON in %s" % json_path)
		quit(1)
		return

	var root_node := Node3D.new()
	root_node.name = "Deck16"

	# 1. Load PNG textures & build StandardMaterial3D per (texture, flags)
	var tex_cache := {}
	var tex_dir := "%s/raw/textures" % base_dir
	var mat_cache := {}
	for surf in data.get("surfaces", []):
		var tex_name: String = surf.get("texture", "untextured")
		var flags: int = int(surf.get("flags", 0))
		var mat_key := "%s:%d" % [tex_name, flags]
		if mat_cache.has(mat_key):
			continue
		var mat := _make_material(tex_dir, tex_name, surf, tex_cache)
		mat_cache[mat_key] = mat

	# 2. WorldGeometry (spatially chunked solid meshes + non-solid visual mesh)
	var world_geo := Node3D.new()
	world_geo.name = "WorldGeometry"
	root_node.add_child(world_geo)
	world_geo.owner = root_node

	var solid_chunks_parent := Node3D.new()
	solid_chunks_parent.name = "SolidChunks"
	world_geo.add_child(solid_chunks_parent)
	solid_chunks_parent.owner = root_node

	# Group solid triangles into 16m^3 chunks so GLES3 Compatibility lights every room cleanly
	var chunk_buckets := {}  # Vector3i -> { mat_key: Array[tri] }
	var nonsolid_buckets := {}  # mat_key -> Array[tri]
	for surf in data.get("surfaces", []):
		var tex_name: String = surf.get("texture", "untextured")
		var flags: int = int(surf.get("flags", 0))
		var mat_key := "%s:%d" % [tex_name, flags]
		var is_solid: bool = bool(surf.get("solid", true))
		for tri in surf.get("triangles", []):
			if is_solid:
				var va: Array = tri["v"][0]
				var vb: Array = tri["v"][1]
				var vc: Array = tri["v"][2]
				var cx := (float(va[0]) + float(vb[0]) + float(vc[0])) / 3.0
				var cy := (float(va[1]) + float(vb[1]) + float(vc[1])) / 3.0
				var cz := (float(va[2]) + float(vb[2]) + float(vc[2])) / 3.0
				var cell := Vector3i(floori(cx / CHUNK_SIZE), floori(cy / CHUNK_SIZE), floori(cz / CHUNK_SIZE))
				if not chunk_buckets.has(cell):
					chunk_buckets[cell] = {}
				if not chunk_buckets[cell].has(mat_key):
					chunk_buckets[cell][mat_key] = []
				chunk_buckets[cell][mat_key].append(tri)
			else:
				if not nonsolid_buckets.has(mat_key):
					nonsolid_buckets[mat_key] = []
				nonsolid_buckets[mat_key].append(tri)

	var chunk_count := 0
	for cell in chunk_buckets:
		var mesh := _build_mesh_from_buckets(chunk_buckets[cell], mat_cache)
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Chunk_%d_%d_%d" % [cell.x, cell.y, cell.z]
		mi.mesh = mesh
		solid_chunks_parent.add_child(mi)
		mi.owner = root_node
		chunk_count += 1

	if not nonsolid_buckets.is_empty():
		var ns_mesh := _build_mesh_from_buckets(nonsolid_buckets, mat_cache)
		if ns_mesh.get_surface_count() > 0:
			var ns_mi := MeshInstance3D.new()
			ns_mi.name = "NonSolidGeometry"
			ns_mi.mesh = ns_mesh
			ns_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world_geo.add_child(ns_mi)
			ns_mi.owner = root_node

	# 3. Static Collision
	var collision_body := StaticBody3D.new()
	collision_body.name = "Collision"
	root_node.add_child(collision_body)
	collision_body.owner = root_node

	var flat_tris: Array = data.get("solid_collision_tris", [])
	var faces := PackedVector3Array()
	faces.resize(flat_tris.size() / 3)
	for i in range(0, flat_tris.size(), 3):
		faces[i / 3] = Vector3(float(flat_tris[i]), float(flat_tris[i + 1]), float(flat_tris[i + 2]))
	var col_shape := CollisionShape3D.new()
	col_shape.name = "WorldCollision"
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	col_shape.shape = concave
	collision_body.add_child(col_shape)
	col_shape.owner = root_node

	# 4. Lighting
	var lighting := Node3D.new()
	lighting.name = "Lighting"
	root_node.add_child(lighting)
	lighting.owner = root_node
	var light_idx := 0
	for lt in data.get("lights", []):
		var p: Array = lt["pos"]
		var c: Array = lt["color"]
		var omni := OmniLight3D.new()
		omni.name = "Light_%d" % light_idx
		omni.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		omni.light_color = Color(float(c[0]), float(c[1]), float(c[2])).lerp(Color.WHITE, 0.12)
		omni.light_energy = clampf(float(lt.get("intensity", 1.0)) * 0.55, 0.25, 1.6)
		omni.omni_range = clampf(float(lt.get("range", 8.0)) * 1.7, 5.0, 18.0)
		omni.omni_attenuation = 1.2
		omni.shadow_enabled = false
		lighting.add_child(omni)
		omni.owner = root_node
		light_idx += 1

	# 5. SpecialFeatures (Movers, Teleporters, SlimeZones) — added before snapping spawns/pickups
	var special := Node3D.new()
	special.name = "SpecialFeatures"
	root_node.add_child(special)
	special.owner = root_node

	var movers_group := Node3D.new()
	movers_group.name = "Movers"
	special.add_child(movers_group)
	movers_group.owner = root_node
	var mover_infos: Array = []
	for mv in data.get("movers", []):
		var mover_body := AnimatableBody3D.new()
		mover_body.name = str(mv["name"])
		mover_body.sync_to_physics = false
		var mp: Array = mv["pos"]
		var base_pos := Vector3(float(mp[0]), float(mp[1]), float(mp[2]))
		mover_body.position = base_pos
		movers_group.add_child(mover_body)
		mover_body.owner = root_node

		var obj_path := "%s/%s" % [base_dir, str(mv["mesh_obj"])]
		var obj_res := _load_obj_mesh_and_faces(obj_path, tex_dir, tex_cache, mat_cache)
		var mover_mi := MeshInstance3D.new()
		mover_mi.name = "Mesh"
		mover_mi.mesh = obj_res.mesh
		mover_body.add_child(mover_mi)
		mover_mi.owner = root_node

		var mcol := CollisionShape3D.new()
		mcol.name = "Collision"
		var mshape := ConcavePolygonShape3D.new()
		mshape.set_faces(obj_res.faces)
		mcol.shape = mshape
		mover_body.add_child(mcol)
		mcol.owner = root_node

		mover_body.set_meta("base_pos", base_pos)
		mover_body.set_meta("keys", mv.get("keys", []))
		mover_body.set_meta("move_time", float(mv.get("move_time", 1.75)))
		mover_body.set_meta("stay_open_time", float(mv.get("stay_open_time", 4.0)))
		mover_body.set_meta("tag", str(mv.get("tag", "")))
		var half_xz := _mesh_half_xz(obj_res.faces)
		mover_body.set_meta("half_xz", half_xz)
		mover_infos.append({
			"name": str(mv["name"]),
			"pos": mp,
			"keys": mv.get("keys", []),
			"half_xz": [half_xz.x, half_xz.y],
			"top_local_y": _mesh_max_y(obj_res.faces),
		})

	var tp_group := Node3D.new()
	tp_group.name = "Teleporters"
	special.add_child(tp_group)
	tp_group.owner = root_node
	for i in data.get("teleporters", []).size():
		var tp: Dictionary = data["teleporters"][i]
		var p: Array = tp["pos"]
		var marker := Marker3D.new()
		marker.name = "Teleporter_%d" % i
		marker.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		marker.set_meta("tag", str(tp.get("tag", "")))
		marker.set_meta("url", str(tp.get("url", "")))
		if tp.has("target"):
			var t: Array = tp["target"]
			marker.set_meta("target", Vector3(float(t[0]), float(t[1]), float(t[2])))
		tp_group.add_child(marker)
		marker.owner = root_node

	var slime_group := Node3D.new()
	slime_group.name = "SlimeZones"
	special.add_child(slime_group)
	slime_group.owner = root_node
	for z in data.get("zones", []):
		var zn := Node3D.new()
		zn.name = str(z.get("actor", "SlimeZone"))
		zn.set_meta("damage_per_sec", float(z.get("damage_per_sec", 35.0)))
		zn.set_meta("boxes", z.get("boxes", []))
		slime_group.add_child(zn)
		zn.owner = root_node

	# Add tree briefly to snap spawns, pickups, teleporters & nav_nodes against real physics collision
	root.add_child(root_node)
	await physics_frame
	await physics_frame
	var space := root_node.get_world_3d().direct_space_state

	# 6. SpawnLocations (snapped cleanly to floor below)
	var spawns_group := Node3D.new()
	spawns_group.name = "SpawnLocations"
	root_node.add_child(spawns_group)
	spawns_group.owner = root_node
	var snapped_spawns: Array = []
	for i in data.get("spawns", []).size():
		var sp: Dictionary = data["spawns"][i]
		var p := Vector3(float(sp["pos"][0]), float(sp["pos"][1]), float(sp["pos"][2]))
		var hit := _snap_floor(space, p, 3.0)
		if hit == Vector3.INF:
			# Some UT99 starts sit over a mover shaft (Deck16's twin-lift landing): the floor
			# beside the authored point is the surface that start belongs to.
			hit = _snap_floor_area(space, p, 3.0)
		if hit != Vector3.INF:
			p = hit + Vector3.UP * 0.15
		var marker := Marker3D.new()
		marker.name = "PlayerStart_%d" % i
		marker.position = p
		marker.rotation.y = float(sp.get("yaw", 0.0))
		spawns_group.add_child(marker)
		marker.owner = root_node
		snapped_spawns.append([roundf(p.x * 1000.0) / 1000.0, roundf(p.y * 1000.0) / 1000.0, roundf(p.z * 1000.0) / 1000.0])

	# 7. Pickups (snapped cleanly to floor + 0.65m)
	var pickups_group := Node3D.new()
	pickups_group.name = "Pickups"
	root_node.add_child(pickups_group)
	pickups_group.owner = root_node
	var snapped_pickups: Array = []
	for i in data.get("pickups", []).size():
		var pk: Dictionary = data["pickups"][i]
		var p := Vector3(float(pk["pos"][0]), float(pk["pos"][1]), float(pk["pos"][2]))
		var hit := _snap_floor(space, p, 4.0)
		if hit != Vector3.INF:
			p = hit + Vector3.UP * 0.65
		var marker := Marker3D.new()
		marker.name = "Pickup_%d_%s" % [i, str(pk["kind"])]
		marker.position = p
		marker.set_meta("ut99_class", str(pk.get("ut99_class", "")))
		marker.set_meta("stooge_kind", str(pk.get("kind", "")))
		pickups_group.add_child(marker)
		marker.owner = root_node
		snapped_pickups.append({
			"pos": [roundf(p.x * 1000.0) / 1000.0, roundf(p.y * 1000.0) / 1000.0, roundf(p.z * 1000.0) / 1000.0],
			"kind": str(pk["kind"]),
			"ut99_class": str(pk.get("ut99_class", "")),
			"fixed": true,
		})

	# Snap teleporter pads & nav nodes to floor
	var snapped_tps: Array = []
	for i in data.get("teleporters", []).size():
		var tp: Dictionary = data["teleporters"][i]
		var p := Vector3(float(tp["pos"][0]), float(tp["pos"][1]), float(tp["pos"][2]))
		var hit := _snap_floor(space, p, 3.0)
		if hit != Vector3.INF:
			p = hit + Vector3.UP * 0.1
		var entry := {
			"pos": [p.x, p.y, p.z],
			"tag": str(tp.get("tag", "")),
			"url": str(tp.get("url", "")),
		}
		if tp.has("target"):
			var t := Vector3(float(tp["target"][0]), float(tp["target"][1]), float(tp["target"][2]))
			var thit := _snap_floor(space, t, 3.0)
			if thit != Vector3.INF:
				t = thit + Vector3.UP * 0.1
			entry["target"] = [t.x, t.y, t.z]
			tp_group.get_child(i).set_meta("target", t)
		tp_group.get_child(i).position = p
		snapped_tps.append(entry)

	var nav_raw: Dictionary = data.get("navigation", {})
	var raw_nodes: Dictionary = nav_raw.get("nodes", {})
	var nav_classes: Dictionary = nav_raw.get("classes", {})
	var snapped_nav_nodes := {}
	for nid in raw_nodes:
		var arr: Array = raw_nodes[nid]
		var p := Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		if str(nav_classes.get(nid, "")) != "LiftCenter":
			var hit := _snap_floor(space, p, 2.5)
			if hit == Vector3.INF:
				hit = _snap_floor_area(space, p, 2.5)
			if hit != Vector3.INF:
				p = hit + Vector3.UP * 0.25
		snapped_nav_nodes[nid] = [roundf(p.x * 1000.0) / 1000.0, roundf(p.y * 1000.0) / 1000.0, roundf(p.z * 1000.0) / 1000.0]

	root.remove_child(root_node)

	# Save packed native Godot scene (.scn)
	var packed := PackedScene.new()
	var err := packed.pack(root_node)
	if err != OK:
		push_error("Failed to pack Deck16 scene: %d" % err)
		quit(1)
		return
	var scene_out := "%s/deck16.scn" % base_dir
	err = ResourceSaver.save(packed, scene_out)
	if err != OK:
		push_error("Failed to save %s: %d" % [scene_out, err])
		quit(1)
		return

	# Save lightweight arena runtime metadata JSON
	var arena_meta := {
		"meta": data["meta"],
		"spawns": snapped_spawns,
		"pickups": snapped_pickups,
		"teleporters": snapped_tps,
		"movers": mover_infos,
		"zones": data.get("zones", []),
		"nav_nodes": snapped_nav_nodes,
		"nav_classes": nav_classes,
		"directed_edges": nav_raw.get("directed_edges", []),
	}
	var mf := FileAccess.open("%s/deck16_arena.json" % base_dir, FileAccess.WRITE)
	mf.store_string(JSON.stringify(arena_meta))
	mf.close()

	print("IMPORTED %s -> %s (chunks=%d, collision_tris=%d, lights=%d, spawns=%d, pickups=%d)" % [
		SLUG, scene_out, chunk_count, faces.size() / 3, light_idx, snapped_spawns.size(), snapped_pickups.size()
	])
	root_node.free()
	quit(0)


func _snap_floor(space: PhysicsDirectSpaceState3D, p: Vector3, max_drop: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p - Vector3.UP * max_drop)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return Vector3.INF
	return hit.position

# Nearest floor within a few metres horizontally, at no more than max_drop below the point.
# For lift-exit nodes and starts authored over a mover shaft, where straight-down finds air.
func _snap_floor_area(space: PhysicsDirectSpaceState3D, p: Vector3, max_drop: float) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	for radius in [1.0, 2.0, 3.0, 4.0, 5.0]:
		for step in 16:
			var a := TAU * float(step) / 16.0
			var probe := p + Vector3(cos(a) * radius, 0, sin(a) * radius)
			var hit := _snap_floor(space, probe, max_drop)
			if hit == Vector3.INF:
				continue
			var d := hit.distance_to(p)
			if d < best_d:
				best_d = d
				best = hit
		if best != Vector3.INF:
			break
	return best


func _make_material(tex_dir: String, tex_name: String, surf: Dictionary, tex_cache: Dictionary) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.85
	mat.metallic = 0.05
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex: Texture2D = null
	if tex_name != "untextured":
		if not tex_cache.has(tex_name):
			var png_path := "%s/%s.png" % [tex_dir, tex_name]
			if FileAccess.file_exists(png_path):
				var img := Image.load_from_file(ProjectSettings.globalize_path(png_path))
				if img:
					img.generate_mipmaps()
					tex_cache[tex_name] = ImageTexture.create_from_image(img)
		tex = tex_cache.get(tex_name, null)
	if tex:
		mat.albedo_texture = tex
	else:
		mat.albedo_color = Color(0.35, 0.35, 0.38)

	if bool(surf.get("two_sided", false)):
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if bool(surf.get("masked", false)):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
	elif bool(surf.get("translucent", false)):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.55, 1.0, 0.45, 0.78) if tex_name == "Goop3" else Color(1, 1, 1, 0.65)
		mat.emission_enabled = true
		mat.emission = Color(0.18, 0.75, 0.12)
		mat.emission_texture = tex
		mat.emission_energy_multiplier = 0.85
	elif bool(surf.get("modulated", false)):
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	if bool(surf.get("unlit", false)):
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _build_mesh_from_buckets(buckets: Dictionary, mat_cache: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat_key in buckets:
		var tris: Array = buckets[mat_key]
		if tris.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for tri in tris:
			var n_arr: Array = tri["n"]
			var normal := Vector3(float(n_arr[0]), float(n_arr[1]), float(n_arr[2]))
			for k in 3:
				var va: Array = tri["v"][k]
				var ua: Array = tri["uv"][k]
				st.set_normal(normal)
				st.set_uv(Vector2(float(ua[0]), float(ua[1])))
				st.add_vertex(Vector3(float(va[0]), float(va[1]), float(va[2])))
		st.set_material(mat_cache[mat_key])
		st.commit(mesh)
	return mesh


func _load_obj_mesh_and_faces(obj_path: String, tex_dir: String, tex_cache: Dictionary, mat_cache: Dictionary) -> Dictionary:
	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	var norms: Array[Vector3] = []
	var by_mat := {}
	var cur_mat := "Dark1"
	var faces := PackedVector3Array()

	var txt := FileAccess.get_file_as_string(obj_path)
	for raw_line in txt.split("\n"):
		var line := raw_line.strip_edges()
		if line.begins_with("v "):
			var p := line.split(" ", false)
			verts.append(Vector3(float(p[1]), float(p[2]), float(p[3])))
		elif line.begins_with("vt "):
			var p := line.split(" ", false)
			# emit.py negated V for OBJ; Godot native UV uses +V downward
			uvs.append(Vector2(float(p[1]), -float(p[2])))
		elif line.begins_with("vn "):
			var p := line.split(" ", false)
			norms.append(Vector3(float(p[1]), float(p[2]), float(p[3])))
		elif line.begins_with("usemtl "):
			cur_mat = line.substr(7).strip_edges()
		elif line.begins_with("f "):
			var toks := line.split(" ", false)
			if toks.size() < 4:
				continue
			var idx_v: Array[int] = []
			var idx_t: Array[int] = []
			var idx_n: Array[int] = []
			for ti in range(1, 4):
				var parts := toks[ti].split("/")
				idx_v.append(int(parts[0]) - 1)
				idx_t.append(int(parts[1]) - 1 if parts.size() > 1 and not parts[1].is_empty() else -1)
				idx_n.append(int(parts[2]) - 1 if parts.size() > 2 and not parts[2].is_empty() else -1)
			var a := verts[idx_v[0]]
			var b := verts[idx_v[1]]
			var c := verts[idx_v[2]]
			var n := norms[idx_n[0]] if idx_n[0] >= 0 else (c - a).cross(b - a).normalized()
			# Ensure CW Godot winding matching normal
			if (b - a).cross(c - a).dot(n) > 0.0:
				var tv: int = idx_v[1]; idx_v[1] = idx_v[2]; idx_v[2] = tv
				var tt: int = idx_t[1]; idx_t[1] = idx_t[2]; idx_t[2] = tt
				b = verts[idx_v[1]]
				c = verts[idx_v[2]]
			if not by_mat.has(cur_mat):
				by_mat[cur_mat] = []
			by_mat[cur_mat].append({
				"v": [[a.x, a.y, a.z], [b.x, b.y, b.z], [c.x, c.y, c.z]],
				"uv": [
					[uvs[idx_t[0]].x, uvs[idx_t[0]].y] if idx_t[0] >= 0 else [0.0, 0.0],
					[uvs[idx_t[1]].x, uvs[idx_t[1]].y] if idx_t[1] >= 0 else [0.0, 0.0],
					[uvs[idx_t[2]].x, uvs[idx_t[2]].y] if idx_t[2] >= 0 else [0.0, 0.0],
				],
				"n": [n.x, n.y, n.z],
			})
			faces.append(a); faces.append(b); faces.append(c)

	var local_mats := {}
	for mname in by_mat:
		var flags := 258 if mname == "dmesh1am" else 0
		var surf_info := {"texture": mname, "flags": flags, "masked": mname == "dmesh1am", "two_sided": mname == "dmesh1am"}
		local_mats[mname] = _make_material(tex_dir, mname, surf_info, tex_cache)
	return {"mesh": _build_mesh_from_buckets(by_mat, local_mats), "faces": faces}


func _mesh_half_xz(faces: PackedVector3Array) -> Vector2:
	var mx := 0.0
	var mz := 0.0
	for v in faces:
		mx = maxf(mx, absf(v.x))
		mz = maxf(mz, absf(v.z))
	return Vector2(mx, mz)


func _mesh_max_y(faces: PackedVector3Array) -> float:
	var my := -INF
	for v in faces:
		my = maxf(my, v.y)
	return my if my > -INF else 0.0
