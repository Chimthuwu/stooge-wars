extends SceneTree
## Creature lab for the Invasion candidates. Not part of the game or its menu.
##
##   godot_console --path . --resolution 1280x720 --script res://tools/invasion_asset_gallery.gd
##   ... -- --selftest=Z:/path    drives every control, saves pictures, prints CHECK lines
##
## Drag to orbit, wheel to zoom, Up/Down creature, Left/Right animation, Space pause.

const Lib := preload("res://tools/invasion_lib.gd")
const Fighter := preload("res://fighter.gd")
const PANEL := 260.0

var _list: Array = []
var _entry: Dictionary = {}
var _holder: Node3D
var _model: Node3D
var _player: AnimationPlayer
var _clip := ""
var _time := 0.0
var _length := 0.0
var _playing := true

var _camera: Camera3D
var _env: Environment
var _sun: DirectionalLight3D
var _rim: OmniLight3D
var _human: Node3D
var _bones: MeshInstance3D
var _orbit := Vector2(0.6, 0.25)  # yaw, pitch
var _distance := 5.0
var _target := Vector3(0, 1, 0)

var _creatures: OptionButton
var _clips: ItemList
var _play: Button
var _speed: HSlider
var _speed_label: Label
var _loop: CheckBox
var _skeleton_box: CheckBox
var _human_box: CheckBox
var _dark_box: CheckBox
var _scrub: HSlider
var _now: Label
var _stats: Label
var _pad: Control

var _passed := 0
var _failed := 0


func _init() -> void:
	_start.call_deferred()


func _start() -> void:
	_list = Lib.read_manifest()
	if _list.is_empty():
		push_error("no creatures in " + Lib.MANIFEST)
		quit(1)
		return
	_build_world()
	_build_ui()
	var selftest := ""
	var first := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--selftest="):
			selftest = arg.substr(11)
		elif arg.begins_with("--creature="):
			first = maxi(0, _index_of(arg.substr(11)))
	_creatures.select(first)
	_show(first)
	if selftest != "":
		await _selftest(selftest)


# ---- world ------------------------------------------------------------------

func _build_world() -> void:
	var world := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment = _env
	root.add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42, 30, 0)
	_sun.shadow_enabled = true
	root.add_child(_sun)
	_rim = OmniLight3D.new()
	_rim.light_color = Color(0.45, 1.0, 0.75)
	_rim.omni_range = 14.0
	root.add_child(_rim)

	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.36, 0.37, 0.38)
	floor_mesh.material_override = paint
	root.add_child(floor_mesh)

	# Half-metre grid: sliding or sinking feet show against it.
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(-16, 17):
		for p in [Vector3(i * 0.5, 0.002, -8), Vector3(i * 0.5, 0.002, 8), Vector3(-8, 0.002, i * 0.5), Vector3(8, 0.002, i * 0.5)]:
			lines.surface_add_vertex(p)
	lines.surface_end()
	var grid := MeshInstance3D.new()
	grid.mesh = lines
	grid.material_override = _flat(Color(0.2, 0.21, 0.23))
	root.add_child(grid)

	_bones = MeshInstance3D.new()
	_bones.mesh = ImmediateMesh.new()
	var ink := _flat(Color(1.0, 0.85, 0.1))
	ink.no_depth_test = true
	_bones.material_override = ink
	_bones.visible = false
	root.add_child(_bones)

	_human = Node3D.new()
	root.add_child(_human)
	Fighter.build(_human, Fighter.default_look(), null)
	_human.rotation.y = PI  # the player body faces -Z

	_camera = Camera3D.new()
	_camera.fov = 45.0
	_camera.far = 400.0
	root.add_child(_camera)
	_camera.make_current()
	_light(false)


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


## Neutral for judging the model, dark for judging it as the game would show it.
func _light(dark: bool) -> void:
	_env.background_color = Color(0.015, 0.012, 0.025) if dark else Color(0.24, 0.26, 0.29)
	_env.ambient_light_color = Color(0.3, 0.3, 0.45) if dark else Color(0.75, 0.78, 0.85)
	_env.ambient_light_energy = 0.5 if dark else 0.7
	_env.fog_enabled = dark
	_env.fog_light_color = Color(0.06, 0.04, 0.1)
	_env.fog_density = 0.035
	_sun.light_energy = 0.35 if dark else 1.2
	_sun.light_color = Color(0.6, 0.65, 1.0) if dark else Color.WHITE
	_rim.visible = dark
	_rim.light_energy = 2.5


# ---- interface --------------------------------------------------------------

func _build_ui() -> void:
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ui)

	# Catches drags and the wheel everywhere the panels do not cover.
	_pad = Control.new()
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.gui_input.connect(_on_pad_input)
	ui.add_child(_pad)

	var left := _panel(ui, false)
	_creatures = OptionButton.new()
	_creatures.focus_mode = Control.FOCUS_NONE
	_creatures.fit_to_longest_item = false
	for e: Dictionary in _list:
		_creatures.add_item("%s  [%s]  %s" % [e.id, e.get("grade", "?"), e.get("status", "")])
	_creatures.get_popup().max_size = Vector2i(420, 640)
	_creatures.item_selected.connect(_show)
	left.add_child(_creatures)
	left.add_child(_heading("ANIMATIONS"))
	_clips = ItemList.new()
	_clips.focus_mode = Control.FOCUS_NONE
	_clips.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_clips.item_selected.connect(_pick_clip)
	left.add_child(_clips)
	_play = Button.new()
	_play.focus_mode = Control.FOCUS_NONE
	_play.pressed.connect(_toggle_play)
	left.add_child(_play)
	_speed_label = _heading("SPEED 1.00x")
	left.add_child(_speed_label)
	_speed = _slider(0.1, 2.5, 0.05, 1.0)
	_speed.value_changed.connect(func(v: float): _speed_label.text = "SPEED %.2fx" % v)
	left.add_child(_speed)
	_loop = _check(left, "Loop", true, func(_on: bool): pass)
	_skeleton_box = _check(left, "Show skeleton", false, func(on: bool):
		_bones.visible = on
		_draw_bones())
	_human_box = _check(left, "Player for scale", true, func(on: bool): _human.visible = on)
	_dark_box = _check(left, "Dark atmosphere", false, _light)
	var reset := Button.new()
	reset.text = "Reset camera"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(_frame_camera)
	left.add_child(reset)

	var right := _panel(ui, true)
	_stats = Label.new()
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats.add_theme_font_size_override("font_size", 13)
	right.add_child(_stats)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = PANEL + 16
	bottom.offset_right = -PANEL - 16
	bottom.offset_top = -64
	bottom.offset_bottom = -8
	ui.add_child(bottom)
	_now = Label.new()
	_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_now.add_theme_color_override("font_outline_color", Color.BLACK)
	_now.add_theme_constant_override("outline_size", 5)
	bottom.add_child(_now)
	_scrub = _slider(0.0, 1.0, 0.001, 0.0)
	_scrub.value_changed.connect(func(v: float):
		_playing = false
		_time = v * _length
		_pose())
	bottom.add_child(_scrub)


func _panel(ui: Control, right: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE if right else Control.PRESET_LEFT_WIDE)
	if right:
		panel.offset_left = -PANEL
	else:
		panel.offset_right = PANEL
	ui.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = PANEL - 10
	panel.add_child(box)
	return box


func _heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	return l


func _slider(low: float, high: float, step: float, value: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	return s


func _check(parent: Control, text: String, on: bool, action: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(action)
	parent.add_child(c)
	return c


func _on_pad_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_orbit.x -= event.relative.x * 0.008
		_orbit.y = clampf(_orbit.y + event.relative.y * 0.006, -0.15, 1.45)
		_place_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(0.6, _distance * 0.9)
			_place_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(60.0, _distance * 1.1)
			_place_camera()


# ---- behaviour --------------------------------------------------------------

func _index_of(id: String) -> int:
	for i in _list.size():
		if _list[i].id == id:
			return i
	return -1


func _show(index: int) -> void:
	_entry = _list[index]
	if _holder != null:
		_holder.free()
		_holder = null
	_model = Lib.load_entry(_entry)
	_player = null
	_clips.clear()
	_clip = ""
	_length = 0.0
	_time = 0.0
	if _model == null:
		_stats.text = "%s\n\nCOULD NOT LOAD\n%s" % [_entry.id, Lib.resolve(_entry.path)]
		return
	_holder = Node3D.new()
	root.add_child(_holder)
	_holder.add_child(_model)
	Lib.stand(_holder, _entry, _model)
	_player = Lib.player_of(_model)
	var clips := Lib.clips_of(_player)
	var roles := Lib.map_roles(clips, _entry.get("clips", {}))
	for clip in clips:
		var tags: Array = []
		for role: String in Lib.ROLES:
			if roles[role] == clip:
				tags.append(role.to_upper())
		var i := _clips.add_item(("%s  " % "/".join(tags) if not tags.is_empty() else "") + clip.replace("CharacterArmature|", ""))
		_clips.set_item_metadata(i, clip)
	var start: String = roles.idle if roles.idle != "" else (clips[0] if not clips.is_empty() else "")
	for i in _clips.item_count:
		if _clips.get_item_metadata(i) == start:
			_clips.select(i)
			_pick_clip(i)
	_playing = true
	_write_stats()
	_frame_camera()


func _pick_clip(index: int) -> void:
	_clip = _clips.get_item_metadata(index)
	_length = _player.get_animation(_clip).length
	_time = 0.0
	_playing = true
	_pose()


func _write_stats() -> void:
	var r := {}
	Lib.static_stats(_model, r)
	var textures: Array = []
	for size: String in r.textures:
		textures.append("%d x %s" % [r.textures[size], size])
	_stats.text = "\n".join([
		str(_entry.get("name", _entry.id)),
		"grade %s, %s" % [_entry.get("grade", "?"), _entry.get("status", "")],
		"role: %s" % _entry.get("role", ""),
		"",
		"meshes %d, surfaces %d" % [r.mesh_instances, r.surfaces],
		"vertices %d" % r.vertices,
		"triangles %d" % r.triangles,
		"bones %d, max influences %d" % [r.bones, r.max_influences],
		"unweighted vertices %d" % r.unweighted_vertices,
		"animations %d" % _clips.item_count,
		"textures: %s" % (", ".join(textures) if not textures.is_empty() else "none (flat colour)"),
		"shown %.1f m tall" % float(_entry.get("height", 0.0)),
		"",
		"author: %s" % _entry.get("author", "?"),
		"licence: %s" % _entry.get("licence", "?"),
		"may be committed: %s" % ("yes" if _entry.get("commit", false) else "NO"),
		"",
		str(_entry.get("note", "")),
	])


func _frame_camera() -> void:
	if _model == null:
		return
	var box := Lib.bounds_of(Lib.pose_points(Lib.gather_meshes(_model, 500)))
	_human.position = Vector3(box.position.x - 0.7, 0, 0)
	_target = box.get_center()
	var radius := maxf(box.size.length() * 0.5, 1.0)
	_distance = radius / tan(deg_to_rad(_camera.fov * 0.5)) * 1.35
	_orbit = Vector2(0.6, 0.25)
	_rim.position = box.get_center() + Vector3(-radius, radius, -radius)
	_place_camera()


func _place_camera() -> void:
	var aim := Vector3(sin(_orbit.x) * cos(_orbit.y), sin(_orbit.y), cos(_orbit.x) * cos(_orbit.y))
	_camera.position = _target + aim * _distance
	_camera.look_at(_target)


func _toggle_play() -> void:
	_playing = not _playing
	if _playing and _time >= _length:
		_time = 0.0


func _advance(delta: float) -> void:
	if _playing and _length > 0.0:
		_time += delta * _speed.value
		if _time >= _length:
			if _loop.button_pressed:
				_time = fmod(_time, _length)
			else:
				_time = _length
				_playing = false
		_pose()
	_play.text = "Pause" if _playing else "Play"
	_scrub.set_value_no_signal(_time / _length if _length > 0.0 else 0.0)
	_now.text = "%s  %.2f / %.2f s" % [_clip, _time, _length] if _clip != "" else "no animations"


func _pose() -> void:
	if _model != null:
		Lib.pose_at(_model, _player, _clip, clampf(_time, 0.0, maxf(_length - 0.0005, 0.0)))
		_draw_bones()


func _draw_bones() -> void:
	var mesh := _bones.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if not _bones.visible or _model == null:
		return
	var points := PackedVector3Array()
	for s: Skeleton3D in _model.find_children("*", "Skeleton3D", true, false):
		for b in s.get_bone_count():
			var parent := s.get_bone_parent(b)
			if parent >= 0:
				points.append(s.global_transform * s.get_bone_global_pose(parent).origin)
				points.append(s.global_transform * s.get_bone_global_pose(b).origin)
	if points.is_empty():
		return
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for p in points:
		mesh.surface_add_vertex(p)
	mesh.surface_end()


func _process(delta: float) -> bool:
	if _play != null:
		_advance(delta)
	return false


func _input_key(key: Key) -> void:
	if key == KEY_SPACE:
		_toggle_play()
	elif key == KEY_UP or key == KEY_DOWN:
		var i := posmod(_creatures.selected + (1 if key == KEY_DOWN else -1), _list.size())
		_creatures.select(i)
		_show(i)
	elif (key == KEY_LEFT or key == KEY_RIGHT) and _clips.item_count > 0:
		var now := _clips.get_selected_items()
		var i := posmod((now[0] if not now.is_empty() else 0) + (1 if key == KEY_RIGHT else -1), _clips.item_count)
		_clips.select(i)
		_pick_clip(i)


func _initialize() -> void:
	root.window_input.connect(func(event: InputEvent):
		if event is InputEventKey and event.pressed:
			_input_key(event.keycode))


# ---- self-test --------------------------------------------------------------

func _say(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("CHECK PASS ", what)
	else:
		_failed += 1
		print("CHECK FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(path: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _choose(id: String, role: String) -> void:
	var index := _index_of(id)
	_creatures.select(index)
	_creatures.item_selected.emit(index)
	for i in _clips.item_count:
		if _clips.get_item_text(i).contains(role):
			_clips.select(i)
			_clips.item_selected.emit(i)
			return


func _selftest(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_say(_creatures.item_count == _list.size(), "selector lists every manifest creature (%d)" % _list.size())
	_choose("psx_drone", "WALK")
	_say(_entry.id == "psx_drone" and _clip.to_lower().contains("walk"), "selecting a creature and an animation loads them (%s)" % _clip)
	_say(_stats.text.contains("bones 18"), "statistics show the bone count")
	_time = 0.0
	_advance(0.1)
	var t1 := _time
	_say(t1 > 0.0, "playback advances")
	_play.pressed.emit()
	_advance(0.1)
	_say(is_equal_approx(_time, t1) and not _playing, "pause holds the pose")
	_play.pressed.emit()
	_speed.value = 2.0
	_time = 0.0
	_advance(0.1)
	_say(is_equal_approx(_time, 0.2), "speed 2x advances twice as fast (%.2f s)" % _time)
	_speed.value = 1.0
	_loop.button_pressed = false
	_advance(_length + 1.0)
	_say(is_equal_approx(_time, _length) and not _playing, "with loop off it stops at the end")
	_loop.button_pressed = true
	_playing = true
	_time = _length - 0.05
	_advance(0.1)
	_say(_time < 0.2 and _playing, "with loop on it wraps")
	_skeleton_box.button_pressed = true
	_say(_bones.visible and (_bones.mesh as ImmediateMesh).get_surface_count() == 1, "skeleton overlay draws bones")
	var before := _orbit
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(60, 20)
	_on_pad_input(drag)
	_say(before != _orbit, "dragging orbits the camera")
	var near := _distance
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	_on_pad_input(wheel)
	_say(_distance < near, "the wheel zooms")
	_frame_camera()
	_playing = false
	_time = _length * 0.3
	_pose()
	await _shot(dir.path_join("gallery_skeleton.png"))
	_skeleton_box.button_pressed = false
	_human_box.button_pressed = false
	_say(not _human.visible, "the human reference can be hidden")
	_human_box.button_pressed = true
	_dark_box.button_pressed = true
	_say(_env.fog_enabled and _rim.visible, "dark lighting turns on")
	_choose("psx_drone", "ATTACK")
	_playing = false
	_time = _length * 0.6
	_pose()
	await _shot(dir.path_join("gallery_dark.png"))
	_dark_box.button_pressed = false
	_input_key(KEY_DOWN)
	_say(_entry.id == _list[1].id, "the down key steps to the next creature")
	var loaded := 0
	var posed := 0
	for i in _list.size():
		_creatures.select(i)
		_show(i)
		if _model != null:
			loaded += 1
			for c in _clips.item_count:
				_clips.select(c)
				_pick_clip(c)
				_advance(0.05)
				posed += 1
		await process_frame
	_say(loaded == _list.size(), "every creature loads in the gallery (%d/%d, %d animations posed)" % [loaded, _list.size(), posed])
	print("RESULT invasion_asset_gallery passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
