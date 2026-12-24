extends RefCounted
## Retarget a clip from one humanoid rig to another by matching bone names (Mixamo style, with or
## without the "mixamorig" prefix). The copy is made in model space: each bone turns away from its
## own rest pose by the same rotation the source bone turns away from *its* rest, so two rigs whose
## bones have different rolls or rest axes still move alike. Only the hips keep a translation, scaled
## by hip height, and its forward drift is taken out so every locomotion clip plays in place.
## Used by tools/bake_zombies.gd only; nothing in the game loads this.

const FPS := 30.0


static func plain(bone: String) -> String:
	var n := bone.to_lower()
	for prefix in ["mixamorig:", "mixamorig_", "mixamorig"]:
		if n.begins_with(prefix):
			return n.substr(prefix.length())
	return n


static func skeleton_of(model: Node) -> Skeleton3D:
	var found := model.find_children("*", "Skeleton3D", true, false)
	return found[0] if not found.is_empty() else null


## The skeleton node's transform relative to `root`, through every parent (the model is not in a tree).
static func to_root(node: Node3D, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func _names(s: Skeleton3D) -> Dictionary:
	var out := {}
	for i in s.get_bone_count():
		out[plain(s.get_bone_name(i))] = i
	return out


static func _order(s: Skeleton3D) -> Array:
	# Parents before children, whatever order the file used.
	var out := []
	var seen := {}
	var pending := range(s.get_bone_count())
	while not pending.is_empty():
		var next := []
		for i in pending:
			var p := s.get_bone_parent(i)
			if p < 0 or seen.has(p):
				out.append(i)
				seen[i] = true
			else:
				next.append(i)
		if next.size() == pending.size():
			out.append_array(next)
			break
		pending = next
	return out


## `src_model`/`src_player` play `clip`; the result is an Animation whose tracks address `dst_skeleton`
## by `track_base` (the NodePath from the destination AnimationPlayer's root to the skeleton).
static func retarget(src_model: Node3D, src_player: AnimationPlayer, clip: String, dst_model: Node3D,
		track_base: String, keep_drift := false) -> Animation:
	var ss := skeleton_of(src_model)
	var ds := skeleton_of(dst_model)
	if ss == null or ds == null or not src_player.has_animation(clip):
		return null
	var src_anim: Animation = src_player.get_animation(clip)
	var length := src_anim.length
	var ms := to_root(ss, src_model)
	var md := to_root(ds, dst_model)
	var ms_b := ms.basis.orthonormalized()
	var md_b := md.basis.orthonormalized()
	var src_names := _names(ss)
	var map := {}         # destination bone -> source bone
	for j in ds.get_bone_count():
		var key := plain(ds.get_bone_name(j))
		if src_names.has(key):
			map[j] = src_names[key]
	var order := _order(ds)
	# Rests in model space (rotation only).
	ss.reset_bone_poses()
	ds.reset_bone_poses()
	var src_rest := []
	for i in ss.get_bone_count():
		src_rest.append(ms_b * ss.get_bone_global_rest(i).basis.orthonormalized())
	var dst_rest := []
	for j in ds.get_bone_count():
		dst_rest.append(md_b * ds.get_bone_global_rest(j).basis.orthonormalized())
	# Hips: the root bone of the destination that has a source match.
	var hips := -1
	for j in order:
		if map.has(j) and plain(ds.get_bone_name(j)).contains("hips"):
			hips = j
			break
	var src_hips: int = map.get(hips, -1)
	var src_hip_rest: Vector3 = ms * ss.get_bone_global_rest(src_hips).origin if src_hips >= 0 else Vector3.ZERO
	var dst_hip_rest: Vector3 = md * ds.get_bone_global_rest(hips).origin if hips >= 0 else Vector3.ZERO
	var hip_k := dst_hip_rest.y / src_hip_rest.y if absf(src_hip_rest.y) > 0.001 else 1.0
	var out := Animation.new()
	out.length = length
	var rot_tracks := {}
	for j in ds.get_bone_count():
		var t := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(t, NodePath(track_base + ":" + ds.get_bone_name(j)))
		rot_tracks[j] = t
	var pos_track := -1
	if hips >= 0:
		pos_track = out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(pos_track, NodePath(track_base + ":" + ds.get_bone_name(hips)))
	var samples := maxi(2, ceili(length * FPS) + 1)
	var hip_keys := []
	for k in samples:
		var time := minf(length, k / FPS)
		src_player.play(clip)
		src_player.seek(time, true)
		src_player.pause()
		var delta := {}
		for i in ss.get_bone_count():
			var pose: Basis = ms_b * ss.get_bone_global_pose(i).basis.orthonormalized()
			delta[i] = pose * (src_rest[i] as Basis).inverse()
		var dst_global := {}
		for j in order:
			var parent := ds.get_bone_parent(j)
			var turn: Basis
			if map.has(j):
				turn = delta[map[j]]
			elif parent >= 0 and dst_global.has(parent):
				turn = (dst_global[parent] as Basis) * (dst_rest[parent] as Basis).inverse()
			else:
				turn = Basis.IDENTITY
			dst_global[j] = turn * (dst_rest[j] as Basis)
		for j in order:
			var parent := ds.get_bone_parent(j)
			var skel_space: Basis = md_b.inverse() * (dst_global[j] as Basis)
			var local: Basis
			if parent >= 0:
				local = (md_b.inverse() * (dst_global[parent] as Basis)).inverse() * skel_space
			else:
				local = skel_space
			out.rotation_track_insert_key(rot_tracks[j], time, local.orthonormalized().get_rotation_quaternion())
		if pos_track >= 0 and src_hips >= 0:
			var now: Vector3 = ms * ss.get_bone_global_pose(src_hips).origin
			hip_keys.append([time, (now - src_hip_rest) * hip_k])
	if pos_track >= 0 and not hip_keys.is_empty():
		# Take out the drift along the ground so the clip runs on the spot; keep the bob and sway.
		var first: Vector3 = hip_keys[0][1]
		var last: Vector3 = hip_keys[hip_keys.size() - 1][1]
		var dst_parent_rest := ds.get_bone_rest(hips).origin
		for row in hip_keys:
			var offset: Vector3 = row[1]
			if not keep_drift:
				var u: float = row[0] / maxf(length, 0.001)
				var drift := (last - first) * u
				offset.x -= drift.x
				offset.z -= drift.z
			# Model space offset into skeleton space; the hips have no parent bone.
			var skel_offset := md.basis.inverse() * offset
			out.position_track_insert_key(pos_track, row[0], dst_parent_rest + skel_offset)
	ss.reset_bone_poses()
	ds.reset_bone_poses()
	return out


## The ground speed a locomotion clip was animated for, in metres per second in `holder` space:
## whichever contact point (feet, and hands for a crawl) is lowest is planted, and the speed at which
## it slides backwards under the body is the speed the body must move for it not to skate.
static func natural_speed(holder: Node3D, model: Node3D, player: AnimationPlayer, clip: String, hands := false) -> float:
	var s := skeleton_of(model)
	if s == null or not player.has_animation(clip):
		return 0.0
	var contacts := []
	for want in ["leftfoot", "rightfoot", "lefttoebase", "righttoebase"] + (["lefthand", "righthand"] if hands else []):
		for i in s.get_bone_count():
			if plain(s.get_bone_name(i)) == want:
				contacts.append(i)
	if contacts.is_empty():
		return 0.0
	var to_holder := holder.transform * to_root(s, holder)
	var length: float = player.get_animation(clip).length
	var steps := 90
	var prev := {}
	var speeds := []
	for k in steps + 1:
		var time := length * k / steps
		player.play(clip)
		player.seek(time, true)
		player.pause()
		var low := -1
		var low_y := INF
		var pts := {}
		for i in contacts:
			var p: Vector3 = to_holder * s.get_bone_global_pose(i).origin
			pts[i] = p
			if p.y < low_y:
				low_y = p.y
				low = i
		if not prev.is_empty() and prev.has(low):
			var dz: float = (pts[low] as Vector3).z - (prev[low] as Vector3).z
			var dt := length / steps
			# The body faces -Z, so a planted foot slides toward +Z.
			if dz > 0.0:
				speeds.append(dz / dt)
		prev = pts
	s.reset_bone_poses()
	if speeds.is_empty():
		return 0.0
	speeds.sort()
	return speeds[speeds.size() / 2]
