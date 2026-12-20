extends RefCounted
## Shared loading and measurement for the Invasion asset tools. Diagnostic only:
## nothing in the game loads this. See docs/invasion/ANIMATION_AUDIT.md.

const MANIFEST := "res://tools/invasion_manifest.json"
const ORIGINALS := "Z:/GITHUB/_ASSETS/invasion_originals"
const SAMPLES := 9
const ROLES := ["idle", "walk", "run", "attack", "death", "hit"]
# Matched against the lower-cased clip name, first pattern that hits wins.
const ROLE_PATTERNS := {
	"idle": ["^idle$", "(^|[_| /])idle$", "flying_idle", "idle_neutral", "idle"],
	"walk": ["^walk$", "(^|[_| /])walk$", "walk_fwd", "walk_loop", "walk", "shamble", "crawl", "slither"],
	"run": ["^run$", "(^|[_| /])run$", "jog_fwd", "run_fwd", "sprint", "fast_flying", "run", "gallop", "fly"],
	"attack": ["^attack$", "bite_front", "attack", "punch", "bite", "sting", "slash", "headbutt", "shoot", "melee", "swing"],
	"death": ["^death$", "death", "die", "dying", "dead", "defeat"],
	"hit": ["hitreact", "hit_react", "hitrecieve", "hit_recieve", "hit", "damage", "react", "hurt"],
}


class Capture extends Logger:
	var lines: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array) -> void:
		_lock.lock()
		var text := rationale if rationale != "" else code
		var kind := "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
		lines.append("%s: %s" % [kind, text])
		_lock.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array:
		_lock.lock()
		var out: Array = []
		for line: String in lines:
			if not out.has(line):
				out.append(line)
		lines.clear()
		_lock.unlock()
		return out


static func originals_root() -> String:
	var env := OS.get_environment("INVASION_ASSETS")
	return env if env != "" else ORIGINALS


static func read_manifest() -> Array:
	var text := FileAccess.get_file_as_string(MANIFEST)
	var data = JSON.parse_string(text) if text != "" else null
	return data.get("creatures", []) if data is Dictionary else []


## "res://..." stays as it is, anything relative is taken from the originals folder.
static func resolve(path: String) -> String:
	if path.begins_with("res://") or path.is_absolute_path():
		return path
	return originals_root().path_join(path)


## Loads glb, gltf or fbx straight from disk (or res://) with Godot's own importer code.
static func load_model(path: String) -> Node3D:
	var full := resolve(path)
	if not FileAccess.file_exists(full):
		push_error("missing file: " + full)
		return null
	var doc: GLTFDocument
	var state: GLTFState
	if full.get_extension().to_lower() == "fbx":
		doc = FBXDocument.new()
		state = FBXState.new()
	else:
		doc = GLTFDocument.new()
		state = GLTFState.new()
	var err := doc.append_from_file(full, state)
	if err != OK:
		push_error("load failed (%s): %s" % [error_string(err), full])
		return null
	var scene := doc.generate_scene(state)
	return scene as Node3D


## A manifest entry's model, with any clips it borrows from other files grafted on.
## "graft": [{"from": file, "clips": {"new name": "source clip"}, "all_positions": bool}]
static func load_entry(entry: Dictionary) -> Node3D:
	var model := load_model(entry.path)
	if model != null:
		for g: Dictionary in entry.get("graft", []):
			_graft(model, g)
	return model


## Copies bone tracks by bone name. Only the hips keep their position track (scaled to
## the new body) unless the two rigs are identical; other rigs' bone lengths would stretch it.
static func _graft(model: Node3D, g: Dictionary) -> void:
	var source := load_model(g.from)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if source == null or skeletons.is_empty():
		return
	var skeleton: Skeleton3D = skeletons[0]
	var from_player := player_of(source)
	var from_skeletons := source.find_children("*", "Skeleton3D", true, false)
	if from_player == null or from_skeletons.is_empty():
		source.free()
		return
	var from_skeleton: Skeleton3D = from_skeletons[0]
	var player := player_of(model)
	if player == null:
		player = AnimationPlayer.new()
		model.add_child(player)
	var base: Node = model if player.get_parent() == model and player.root_node == NodePath("..") else player.get_node_or_null(player.root_node)
	if base == null:
		base = model
	var to_path := str(base.get_path_to(skeleton)) if base.is_inside_tree() else str(_relative(base, skeleton))
	var library := AnimationLibrary.new()
	for new_name: String in g.clips:
		var source_name: String = g.clips[new_name]
		if not from_player.has_animation(source_name):
			push_warning("graft: no clip '%s' in %s" % [source_name, g.from])
			continue
		var anim: Animation = from_player.get_animation(source_name).duplicate(true)
		for t in range(anim.get_track_count() - 1, -1, -1):
			var path := anim.track_get_path(t)
			var bone_name := str(path.get_subname(0)) if path.get_subname_count() > 0 else ""
			var bone := skeleton.find_bone(bone_name) if bone_name != "" else -1
			var from_bone := from_skeleton.find_bone(bone_name) if bone_name != "" else -1
			if bone < 0 or from_bone < 0:
				anim.remove_track(t)
				continue
			if anim.track_get_type(t) == Animation.TYPE_POSITION_3D and not g.get("all_positions", false):
				var hips := bone_name.to_lower().contains("hips") or bone_name.to_lower().contains("pelvis")
				if not hips:
					anim.remove_track(t)
					continue
				var k := skeleton.get_bone_rest(bone).origin.length() / maxf(from_skeleton.get_bone_rest(from_bone).origin.length(), 0.0001)
				for key in anim.track_get_key_count(t):
					anim.track_set_key_value(t, key, (anim.track_get_key_value(t, key) as Vector3) * k)
			anim.track_set_path(t, NodePath(to_path + ":" + bone_name))
		library.add_animation(new_name, anim)
	player.add_animation_library("g%d" % player.get_animation_library_list().size(), library)
	source.free()


static func _relative(from: Node, to: Node) -> NodePath:
	var up: Array[String] = []
	var n := to
	while n != null and n != from:
		up.push_front(str(n.name))
		n = n.get_parent()
	return NodePath("/".join(up))


static func player_of(model: Node) -> AnimationPlayer:
	var found := model.find_children("*", "AnimationPlayer", true, false)
	# The one with the most clips: some files carry an empty extra player.
	var best: AnimationPlayer = null
	for p: AnimationPlayer in found:
		if best == null or p.get_animation_list().size() > best.get_animation_list().size():
			best = p
	return best


static func clips_of(player: AnimationPlayer) -> PackedStringArray:
	var out := PackedStringArray()
	if player == null:
		return out
	for n in player.get_animation_list():
		if n != "RESET":
			out.append(n)
	return out


## role -> clip name ("" when nothing matches). `overrides` wins.
static func map_roles(clips: PackedStringArray, overrides: Dictionary = {}) -> Dictionary:
	var out := {}
	for role: String in ROLES:
		var picked := ""
		if overrides.has(role):
			picked = overrides[role]
		else:
			for pattern: String in ROLE_PATTERNS[role]:
				var re := RegEx.create_from_string(pattern)
				for clip in clips:
					if re.search(clip.get_file().to_lower()) != null:
						picked = clip
						break
				if picked != "":
					break
		out[role] = picked if clips.has(picked) else ""
	return out


## Every mesh with what is needed to pose its vertices on the CPU.
static func gather_meshes(model: Node3D, budget := 700) -> Array:
	var out: Array = []
	var total := 0
	var instances := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		instances.append(model)
	for mi: MeshInstance3D in instances:
		if mi.mesh == null or not mi.visible:
			continue
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			total += verts.size()
			var entry := {"mi": mi, "surface": s, "verts": verts,
				"bones": arrays[Mesh.ARRAY_BONES], "weights": arrays[Mesh.ARRAY_WEIGHTS],
				"index": arrays[Mesh.ARRAY_INDEX], "skeleton": null, "binds": [], "bind_bone": PackedInt32Array()}
			var skeleton := mi.get_node_or_null(mi.skeleton) as Skeleton3D
			if skeleton != null and entry.bones != null and mi.skin != null:
				entry.skeleton = skeleton
				for i in mi.skin.get_bind_count():
					var bone := mi.skin.get_bind_bone(i)
					if bone < 0:
						bone = skeleton.find_bone(mi.skin.get_bind_name(i))
					entry.bind_bone.append(bone)
					entry.binds.append(mi.skin.get_bind_pose(i))
			out.append(entry)
	var stride := maxi(1, total / maxi(1, budget))
	for entry in out:
		var picks := PackedInt32Array()
		var i := 0
		while i < entry.verts.size():
			picks.append(i)
			i += stride
		entry.picks = picks
	return out


## World positions of the sampled vertices in the current pose.
static func pose_points(meshes: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for entry in meshes:
		var verts: PackedVector3Array = entry.verts
		var mi: MeshInstance3D = entry.mi
		if entry.skeleton == null:
			var xf := mi.global_transform
			for i: int in entry.picks:
				out.append(xf * verts[i])
			continue
		var skeleton: Skeleton3D = entry.skeleton
		var matrices: Array[Transform3D] = []
		for b in entry.binds.size():
			var bone: int = entry.bind_bone[b]
			var pose := skeleton.get_bone_global_pose(bone) if bone >= 0 else Transform3D.IDENTITY
			matrices.append(skeleton.global_transform * pose * (entry.binds[b] as Transform3D))
		var bones: PackedInt32Array = entry.bones
		var weights: PackedFloat32Array = entry.weights
		var per := bones.size() / verts.size()
		for i: int in entry.picks:
			var p := Vector3.ZERO
			var sum := 0.0
			for k in per:
				var w := weights[i * per + k]
				if w <= 0.0:
					continue
				p += (matrices[bones[i * per + k]] * verts[i]) * w
				sum += w
			out.append(p / sum if sum > 0.0 else skeleton.global_transform * verts[i])
	return out


static func bounds_of(points: PackedVector3Array) -> AABB:
	if points.is_empty():
		return AABB()
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	return box


static func rest_skeletons(model: Node) -> void:
	for s: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		s.reset_bone_poses()


static func pose_at(model: Node, player: AnimationPlayer, clip: String, time: float) -> void:
	rest_skeletons(model)
	if player == null or clip == "":
		return
	player.play(clip)
	player.seek(time, true)
	player.pause()


## Scales to the manifest height, turns it to face +Z and stands it on the floor.
## `holder` must already be in the tree and own `model`.
static func stand(holder: Node3D, entry: Dictionary, model: Node3D) -> void:
	var meshes := gather_meshes(model, 600)
	var player := player_of(model)
	var roles := map_roles(clips_of(player), entry.get("clips", {}))
	pose_at(model, player, roles.idle, 0.0)
	var box := bounds_of(pose_points(meshes))
	var native := maxf(box.size.y, 0.001)
	var want := float(entry.get("height", 0.0))
	var k := want / native if want > 0.0 else 1.0
	holder.scale = Vector3.ONE * k
	holder.rotation.y = deg_to_rad(float(entry.get("yaw", 0.0)))
	holder.position.y = -box.position.y * k if not entry.get("flies", false) else float(entry.get("hover", 0.9))


## Pairs of sampled vertices whose distance only changes if the mesh itself bends.
static func vertex_pairs(count: int, pairs := 600) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7123
	var out: Array = []
	if count < 2:
		return out
	for i in pairs:
		var a := rng.randi_range(0, count - 1)
		var b := rng.randi_range(0, count - 1)
		if a != b:
			out.append(Vector2i(a, b))
	return out


static func static_stats(model: Node3D, r: Dictionary) -> void:
	var meshes := gather_meshes(model)
	var vertices := 0
	var triangles := 0
	var unweighted := 0
	var skinned := 0
	var influences := 0
	var materials := {}
	var textures := {}
	var untextured: Array = []
	var instances := {}
	for m in meshes:
		instances[m.mi] = true
		var n: int = m.verts.size()
		vertices += n
		triangles += (m.index.size() if m.index != null and not m.index.is_empty() else n) / 3
		if m.skeleton != null:
			skinned += 1
			var per: int = m.bones.size() / n
			for i in n:
				var used := 0
				for k in per:
					if m.weights[i * per + k] > 0.0:
						used += 1
				influences = maxi(influences, used)
				if used == 0:
					unweighted += 1
		var mat: Material = m.mi.get_active_material(m.surface)
		var key := mat.resource_name if mat != null and mat.resource_name != "" else str(mat)
		materials[key] = true
		if mat is BaseMaterial3D:
			var found := false
			for slot: int in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL,
					BaseMaterial3D.TEXTURE_ROUGHNESS, BaseMaterial3D.TEXTURE_METALLIC, BaseMaterial3D.TEXTURE_EMISSION]:
				var tex: Texture2D = mat.get_texture(slot)
				if tex != null:
					textures[tex.get_rid()] = "%dx%d" % [tex.get_width(), tex.get_height()]
					found = true
			if not found:
				untextured.append(key)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	var bones := 0
	var hierarchy: Array = []
	for s: Skeleton3D in skeletons:
		bones += s.get_bone_count()
		for b in s.get_bone_count():
			var depth := 0
			var p := s.get_bone_parent(b)
			while p >= 0:
				depth += 1
				p = s.get_bone_parent(p)
			hierarchy.append("  ".repeat(depth) + s.get_bone_name(b))
	var binds := 0
	var unbound := 0
	for m in meshes:
		if m.skeleton != null:
			binds = maxi(binds, m.binds.size())
			for b: int in m.bind_bone:
				if b < 0:
					unbound += 1
	rest_skeletons(model)
	var box := bounds_of(pose_points(meshes))
	var sizes := {}
	for v: String in textures.values():
		sizes[v] = sizes.get(v, 0) + 1
	r.merge({"mesh_instances": instances.size(), "surfaces": meshes.size(), "vertices": vertices,
		"triangles": triangles, "skeletons": skeletons.size(), "bones": bones, "hierarchy": hierarchy,
		"skinned_surfaces": skinned, "skin_binds": binds, "unresolved_binds": unbound,
		"unweighted_vertices": unweighted, "max_influences": influences, "materials": materials.size(),
		"textures": sizes, "untextured_materials": untextured,
		"size": [snappedf(box.size.x, 0.001), snappedf(box.size.y, 0.001), snappedf(box.size.z, 0.001)],
		"floor_offset": snappedf(box.position.y, 0.001)}, true)


static func motion_stats(model: Node3D, entry: Dictionary, r: Dictionary) -> void:
	var player := player_of(model)
	var clips := clips_of(player)
	r.clip_count = clips.size()
	r.roles = map_roles(clips, entry.get("clips", {}))
	r.clips = []
	r.best_deform = 0.0
	if clips.is_empty():
		return
	var meshes := gather_meshes(model, 500)
	rest_skeletons(model)
	var rest := pose_points(meshes)
	var height := maxf(bounds_of(rest).size.length(), 0.001)
	var pairs := vertex_pairs(rest.size())
	var rest_len := PackedFloat32Array()
	for p: Vector2i in pairs:
		rest_len.append(rest[p.x].distance_to(rest[p.y]))
	var wanted: Array = []
	for role: String in ROLES:
		if r.roles[role] != "" and not wanted.has(r.roles[role]):
			wanted.append(r.roles[role])
	# Unnamed clips (mixamo_com, ArmatureAction.003): sample them all rather than none.
	if wanted.is_empty():
		wanted = Array(clips)
	var base := player.get_node(player.root_node)
	for clip in clips:
		var anim := player.get_animation(clip)
		var info := {"name": clip, "length": snappedf(anim.length, 0.001), "tracks": anim.get_track_count(),
			"bone_tracks": 0, "node_tracks": 0, "moving_bones": 0, "dead_tracks": 0, "looped": anim.loop_mode != 0}
		var moving := {}
		var root_travel := 0.0
		for t in anim.get_track_count():
			var tp := anim.track_get_path(t)
			var type := anim.track_get_type(t)
			var node := base.get_node_or_null(NodePath(tp.get_concatenated_names()))
			if node == null:
				info.dead_tracks += 1
				continue
			if type != Animation.TYPE_POSITION_3D and type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_SCALE_3D:
				continue
			var is_bone := node is Skeleton3D and tp.get_subname_count() > 0
			var bone := -1
			if is_bone:
				bone = (node as Skeleton3D).find_bone(tp.get_subname(0))
				if bone < 0:
					info.dead_tracks += 1
					continue
				info.bone_tracks += 1
			else:
				info.node_tracks += 1
			if anim.track_get_key_count(t) < 2:
				continue
			var first = anim.track_get_key_value(t, 0)
			var changed := false
			for k in range(1, anim.track_get_key_count(t)):
				var v = anim.track_get_key_value(t, k)
				if v is Quaternion:
					changed = changed or (first as Quaternion).angle_to(v) > 0.01
				else:
					changed = changed or (first as Vector3).distance_to(v) > 0.002
			if changed:
				moving[str(tp.get_concatenated_names()) + ":" + str(tp.get_concatenated_subnames())] = true
			# Root motion: horizontal travel of a root bone or a whole node, in world units.
			if type == Animation.TYPE_POSITION_3D and (not is_bone or (node as Skeleton3D).get_bone_parent(bone) <= 0):
				var a: Vector3 = anim.track_get_key_value(t, 0)
				var b: Vector3 = anim.track_get_key_value(t, anim.track_get_key_count(t) - 1)
				var basis_w: Basis = (node as Node3D).global_transform.basis if is_bone else (node.get_parent() as Node3D).global_transform.basis
				if is_bone:
					var parent := (node as Skeleton3D).get_bone_parent(bone)
					if parent >= 0:
						basis_w = basis_w * (node as Skeleton3D).get_bone_global_rest(parent).basis
				var d := basis_w * (b - a)
				root_travel = maxf(root_travel, Vector2(d.x, d.z).length())
		info.moving_bones = moving.size()
		info.root_travel = snappedf(root_travel, 0.001)
		if wanted.has(clip) or entry.get("sample_all", false):
			_sample_clip(model, player, clip, anim.length, meshes, pairs, rest_len, height, info)
			r.best_deform = maxf(r.best_deform, info.deform)
		r.clips.append(info)


static func _sample_clip(model: Node3D, player: AnimationPlayer, clip: String, length: float, meshes: Array,
		pairs: Array, rest_len: PackedFloat32Array, height: float, info: Dictionary) -> void:
	var first := PackedVector3Array()
	var previous := PackedVector3Array()
	var last := PackedVector3Array()
	var deform := 0.0
	var motion := 0.0
	var low := INF
	var low_max := -INF
	var smallest := INF
	var largest := 0.0
	var step_max := 0.0
	var step_sum := 0.0
	var peak := 0.0
	var first_len := PackedFloat32Array()
	for i in SAMPLES:
		var t := length * i / float(SAMPLES - 1)
		pose_at(model, player, clip, minf(t, length - 0.0005))
		var points := pose_points(meshes)
		var box := bounds_of(points)
		smallest = minf(smallest, box.size.length())
		largest = maxf(largest, box.size.length())
		low = minf(low, box.position.y)
		low_max = maxf(low_max, box.position.y)
		var lens := PackedFloat32Array()
		var changes: Array = []
		for k in pairs.size():
			var d := points[pairs[k].x].distance_to(points[pairs[k].y])
			lens.append(d)
			changes.append(absf(d - rest_len[k]))
		if i == 0:
			first = points
			first_len = lens
		else:
			# 90th percentile of how far pair distances moved away from the first frame.
			var moved: Array = []
			for k in lens.size():
				moved.append(absf(lens[k] - first_len[k]))
			moved.sort()
			motion = maxf(motion, moved[int(moved.size() * 0.9)] / height)
			var step := 0.0
			for k in points.size():
				step += points[k].distance_to(previous[k])
			step /= maxi(1, points.size())
			step_sum += step
			if step > step_max:
				step_max = step
				peak = t
		changes.sort()
		deform = maxf(deform, changes[int(changes.size() * 0.9)] / height)
		previous = points
		last = points
	var seam := 0.0
	for k in first.size():
		seam += first[k].distance_to(last[k])
	seam /= maxi(1, first.size())
	info.merge({"deform": snappedf(motion, 0.0001), "from_rest": snappedf(deform, 0.0001),
		"seam": snappedf(seam / maxf(step_sum / (SAMPLES - 1), 0.000001), 0.01),
		"seam_abs": snappedf(seam / height, 0.0001), "floor_min": snappedf(low, 0.001), "floor_max": snappedf(low_max, 0.001),
		"size_min": snappedf(smallest / height, 0.01), "size_max": snappedf(largest / height, 0.01),
		"peak_time": snappedf(peak, 0.001)}, true)
	rest_skeletons(model)


## A: skinned, limbs move, idle + locomotion + attack + death. B: rigged, clips missing.
## C: rigged, nothing that moves it. D: no rig. E: will not load or nothing to draw.
## "R": articulated by moving rigid parts, no skin — usable, but not skeletal deformation.
static func grade(r: Dictionary) -> String:
	if r.get("vertices", 0) == 0:
		return "E"
	var skinned: bool = r.bones > 0 and r.skinned_surfaces > 0
	var moves: bool = r.best_deform > 0.01
	if not skinned:
		return "R" if moves else "D"
	if not moves:
		return "C"
	var roles: Dictionary = r.roles
	var complete: bool = roles.idle != "" and (roles.walk != "" or roles.run != "") and roles.attack != "" and roles.death != ""
	return "A" if complete else "B"
