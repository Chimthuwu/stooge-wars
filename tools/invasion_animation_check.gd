extends SceneTree
## Checks that the shortlisted creatures really move, and pictures them doing it.
##
## Strict check (headless), one CHECK line per creature and clip:
##   godot_console --headless --path . --script res://tools/invasion_animation_check.gd
## Contact sheets and frame sequences (needs a real window):
##   godot_console --path . --script res://tools/invasion_animation_check.gd -- --capture=Z:/path [--only=id,id] [--video]
##
## FORCE_FAIL=1 adds a deliberate failure to prove the exit code.

const Lib := preload("res://tools/invasion_lib.gd")
const Fighter := preload("res://fighter.gd")
const TILE := 300
const FRAMES := 6
# A clip has to bend the mesh by this share of the model's size, not just carry it about.
const MIN_DEFORM := 0.01

var _passed := 0
var _failed := 0
var _view: SubViewport
var _camera: Camera3D
var _label: Label
var _all_clips := false


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var capture := ""
	var only: PackedStringArray = []
	var video := false
	var lineup := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture = arg.substr(10)
		elif arg.begins_with("--only="):
			only = arg.substr(7).split(",")
		elif arg == "--video":
			video = true
		elif arg == "--all-clips":
			_all_clips = true
		elif arg == "--lineup":
			lineup = true
	var list := Lib.read_manifest()
	if not only.is_empty():
		list = list.filter(func(e): return only.has(e.id))
	if list.is_empty():
		print("CHECK FAIL manifest has no creatures to check")
		print("RESULT invasion_animation_check passed=0 failed=1")
		quit(1)
		return
	if capture != "":
		DirAccess.make_dir_recursive_absolute(capture)
		_build_stage()
	if capture != "" and lineup:
		await _lineup(list, capture)
		quit(0)
		return
	for entry: Dictionary in list:
		if capture != "":
			await _capture(entry, capture, video)
		else:
			await _check(entry)
	if capture != "":
		print("captured ", list.size(), " creatures to ", capture)
		quit(0)
		return
	if OS.get_environment("FORCE_FAIL") == "1":
		_say(false, "forced failure")
	print("RESULT invasion_animation_check passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 or _passed == 0 else 0)


func _say(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("CHECK PASS ", what)
	else:
		_failed += 1
		print("CHECK FAIL ", what)


## Only creatures the manifest calls ready (grade A or B) are held to this.
func _check(entry: Dictionary) -> void:
	if not entry.get("grade", "") in ["A", "B"]:
		return
	var model := Lib.load_entry(entry)
	if model == null:
		_say(false, "%s loads" % entry.id)
		return
	root.add_child(model)
	await process_frame
	var r := {}
	Lib.static_stats(model, r)
	Lib.motion_stats(model, entry, r)
	# A handful of stray unweighted vertices is tolerated (0.1%) and printed.
	_say(r.bones > 0 and r.skinned_surfaces > 0 and r.unresolved_binds == 0 and r.unweighted_vertices <= r.vertices / 1000,
		"%s skin is bound (bones=%d, unbound=%d, unweighted=%d of %d)" % [entry.id, r.bones, r.unresolved_binds, r.unweighted_vertices, r.vertices])
	# Hold the manifest to its claim: grade A means all four essentials exist, and
	# every clip either grade relies on has to bend the mesh.
	var roles: Dictionary = r.roles
	if entry.grade == "A":
		var missing: Array = []
		if roles.idle == "":
			missing.append("idle")
		if roles.walk == "" and roles.run == "":
			missing.append("walk/run")
		for role: String in ["attack", "death"]:
			if roles[role] == "":
				missing.append(role)
		_say(missing.is_empty(), "%s has every essential state%s" % [entry.id, "" if missing.is_empty() else ", missing " + ", ".join(missing)])
	var done: Array = []
	for role: String in ["idle", "walk", "run", "attack", "death"]:
		var clip: String = roles[role]
		if clip == "" or done.has(clip):
			continue
		done.append(clip)
		for info: Dictionary in r.clips:
			if info.name == clip:
				# A resting idle may be subtle; anything that moves bones counts.
				var floor_value := MIN_DEFORM if role != "idle" else 0.001
				_say(info.deform >= floor_value and info.dead_tracks == 0 and info.moving_bones > 0,
					"%s %s '%s' bends the mesh (deform=%.3f, bones=%d, dead tracks=%d)" % [
						entry.id, role, clip, info.deform, info.moving_bones, info.dead_tracks])
	model.queue_free()
	await process_frame


func _build_stage() -> void:
	_view = SubViewport.new()
	_view.size = Vector2i(TILE, TILE)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.own_world_3d = true
	root.add_child(_view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.24, 0.26, 0.29)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	env.environment.ambient_light_energy = 0.7
	_view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	_view.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var floor_paint := StandardMaterial3D.new()
	floor_paint.albedo_color = Color(0.36, 0.37, 0.38)
	floor_mesh.material_override = floor_paint
	_view.add_child(floor_mesh)
	# Half-metre grid: feet sliding or sinking show against it.
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(-16, 17):
		for p in [Vector3(i * 0.5, 0.002, -8), Vector3(i * 0.5, 0.002, 8), Vector3(-8, 0.002, i * 0.5), Vector3(8, 0.002, i * 0.5)]:
			lines.surface_add_vertex(p)
	lines.surface_end()
	var grid := MeshInstance3D.new()
	grid.mesh = lines
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color(0.22, 0.23, 0.25)
	grid.material_override = ink
	_view.add_child(grid)
	_camera = Camera3D.new()
	_camera.fov = 35.0
	_view.add_child(_camera)
	_label = Label.new()
	_label.position = Vector2(6, 4)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_view.add_child(_label)


func _stand(entry: Dictionary, model: Node3D) -> Node3D:
	var holder := Node3D.new()
	_view.add_child(holder)
	holder.add_child(model)
	Lib.stand(holder, entry, model)
	return holder


func _human(height: float) -> Node3D:
	var rig := Node3D.new()
	_view.add_child(rig)
	Fighter.build(rig, Fighter.default_look(), null)
	rig.rotation.y = PI  # the player body faces -Z; turn it to the camera
	rig.position = Vector3(-height * 0.9 - 0.7, 0, -0.2)
	return rig


func _capture(entry: Dictionary, dir: String, video: bool) -> void:
	var model := Lib.load_entry(entry)
	if model == null:
		print("skip ", entry.id)
		return
	var holder := _stand(entry, model)
	var player := Lib.player_of(model)
	var roles := Lib.map_roles(Lib.clips_of(player), entry.get("clips", {}))
	var rows: Array = []
	for role: String in Lib.ROLES:
		if roles[role] != "":
			rows.append([role, roles[role]])
	if _all_clips or rows.is_empty():
		rows = []
		for clip in Lib.clips_of(player):
			rows.append(["clip", clip])
	if rows.is_empty():
		rows.append(["rest", ""])
	# Frame the whole travel of every clip with one camera, so rows compare.
	var meshes := Lib.gather_meshes(model, 500)
	var box := AABB()
	var first := true
	for row in rows:
		var length := player.get_animation(row[1]).length if row[1] != "" else 0.0
		for i in 4:
			Lib.pose_at(model, player, row[1], length * i / 3.5)
			var b := Lib.bounds_of(Lib.pose_points(meshes))
			box = b if first else box.merge(b)
			first = false
	var human := _human(box.size.x * 0.5)
	human.position.x = box.position.x - 0.55
	var frame := box.merge(AABB(human.position + Vector3(-0.35, 0, 0), Vector3(0.7, 1.85, 0.3)))
	var centre := frame.get_center()
	var radius := maxf(frame.size.length() * 0.5, 0.9)
	var distance := radius / tan(deg_to_rad(_camera.fov * 0.5)) * 1.0
	var aim := Vector3(0.62, 0.3, 0.72).normalized()
	_camera.position = centre + aim * distance
	_camera.look_at(centre)
	_camera.far = distance * 4.0 + 40.0
	var sheet := Image.create(TILE * FRAMES, TILE * rows.size(), false, Image.FORMAT_RGB8)
	for r in rows.size():
		var role: String = rows[r][0]
		var clip: String = rows[r][1]
		var length := player.get_animation(clip).length if clip != "" else 0.0
		for i in FRAMES:
			var t := length * i / float(FRAMES - 1)
			Lib.pose_at(model, player, clip, minf(t, maxf(length - 0.0005, 0.0)))
			_label.text = "%s\n%s: %s  t=%.2f/%.2fs" % [entry.id, role, clip, t, length] if i == 0 else "t=%.2f" % t
			var img := await _grab()
			sheet.blit_rect(img, Rect2i(0, 0, TILE, TILE), Vector2i(i * TILE, r * TILE))
	sheet.save_png(dir.path_join(entry.id + ".png"))
	if video:
		var frames_dir := dir.path_join("frames_" + entry.id)
		DirAccess.make_dir_recursive_absolute(frames_dir)
		var n := 0
		for row in rows:
			var clip: String = row[1]
			if clip == "":
				continue
			var length := player.get_animation(clip).length
			# Loops play twice (or for about two seconds) so a seam would show.
			var span: float = maxf(length * 2.0, 1.6) if row[0] in ["idle", "walk", "run"] else length + 0.4
			span = minf(span, 4.0)
			var step := 0
			while step / 20.0 < span:
				var t := step / 20.0
				var at: float = fmod(t, length) if row[0] in ["idle", "walk", "run"] else minf(t, length - 0.0005)
				Lib.pose_at(model, player, clip, at)
				_label.text = "%s  %s: %s" % [entry.id, row[0], clip]
				var img := await _grab()
				img.save_png(frames_dir.path_join("f%04d.png" % n))
				n += 1
				step += 1
	print("sheet ", entry.id, " rows=", rows.size())
	holder.queue_free()
	human.queue_free()
	await process_frame


func _grab() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := _view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## One front-on tile per creature, camera on +Z: anything showing its back needs a yaw.
func _lineup(list: Array, dir: String) -> void:
	const COLUMNS := 7
	var sheet := Image.create(TILE * COLUMNS, TILE * ceili(list.size() / float(COLUMNS)), false, Image.FORMAT_RGB8)
	for n in list.size():
		var entry: Dictionary = list[n]
		var model := Lib.load_entry(entry)
		if model == null:
			continue
		var holder := _stand(entry, model)
		var player := Lib.player_of(model)
		var roles := Lib.map_roles(Lib.clips_of(player), entry.get("clips", {}))
		Lib.pose_at(model, player, roles.idle, 0.0)
		var box := Lib.bounds_of(Lib.pose_points(Lib.gather_meshes(model, 500)))
		var radius := maxf(box.size.length() * 0.5, 0.3)
		var distance := radius / tan(deg_to_rad(_camera.fov * 0.5)) * 1.05
		_camera.position = box.get_center() + Vector3(0, 0.22, 1).normalized() * distance
		_camera.look_at(box.get_center())
		_camera.far = distance * 4.0 + 40.0
		_label.text = "%s  [%s]\n%.1f m" % [entry.id, entry.get("grade", "?"), float(entry.get("height", 0.0))]
		var img := await _grab()
		sheet.blit_rect(img, Rect2i(0, 0, TILE, TILE), Vector2i((n % COLUMNS) * TILE, (n / COLUMNS) * TILE))
		holder.queue_free()
		await process_frame
	sheet.save_png(dir.path_join("lineup.png"))
	print("lineup of ", list.size(), " written")
