extends RefCounted
## The garage: the part of the race setup page that chooses a livery, and the turning vehicle beside it.
##
## It adds to the page that already picks the vehicle; it is not a second menu. The page passes itself in and
## this file builds onto its column with its own buttons and styles, so nothing here restyles the front end.
## Only cosmetics are touched (livery/livery.gd): the look is saved per vehicle and used for the next race.

const Livery := preload("res://livery/livery.gd")
const Vehicles := preload("res://arena_vehicles.gd")

const ZOOM_MIN := 0.6
const ZOOM_MAX := 1.6

# Kept between visits, so the vehicle is the way you left it when the page opens again.
static var yaw := PI - 0.62
static var zoom := 1.0
static var paint_open := false

# --------------------------------------------------------------- the controls on the left

# One row of choices for the vehicle `kind`. `again` reopens the page after any change.
static func rows(menu, kind: String, again: Callable) -> void:
	var look: Array = Livery.chosen(kind)
	var r: Dictionary = Livery.resolve(kind, look)
	var accent: Color = menu.ARENA
	var change := func(next: Array):
		Livery.choose(kind, next)
		again.call()
	menu._choice("race_livery", "LIVERY", r.name, func(step):
		var next := look.duplicate()
		next[0] = Livery.step_id(kind, look, step)
		change.call(next), true, accent)
	menu._label(menu.column, "%s   •   %s" % [r.group, Livery.FINISHES[int(r.finish)]], 13, menu.DIM, true)
	var toggle: Button = menu._button(menu.column, "PAINT SHOP  –" if paint_open else "PAINT SHOP  +", func():
		paint_open = not paint_open
		again.call(), 34, 16)
	toggle.name = "paint_shop"
	if paint_open:
		menu._choice("race_finish", "FINISH", ("" if int(look[1]) < 0 else "") + Livery.FINISHES[int(r.finish)] + ("" if int(look[1]) < 0 else "  •  CUSTOM"), func(step):
			var next := look.duplicate()
			var at: int = int(look[1])
			# -1 (the livery's own) is one step of the ring, between the last finish and the first.
			var n: int = Livery.FINISHES.size() + 1
			next[1] = posmod(at + 1 + step, n) - 1
			change.call(next))
		for slot in [[2, "PRIMARY", "p"], [3, "SECONDARY", "s"], [4, "ACCENT", "a"], [5, "UNDERGLOW", "under"]]:
			var i: int = slot[0]
			var shown: Color = r[slot[2]] if Color(r[slot[2]]).r >= 0.0 else Color(0.35, 0.9, 1.0)
			var name: String = "LIVERY" if int(look[i]) < 0 else String(Livery.PALETTE[int(look[i])][0])
			menu._choice("race_paint_%d" % i, slot[1], name, func(step):
				var next := look.duplicate()
				var n: int = Livery.PALETTE.size() + 1
				next[i] = posmod(int(look[i]) + 1 + step, n) - 1
				change.call(next), true, Color.from_hsv(shown.h, minf(shown.s, 0.8), maxf(shown.v, 0.7)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	menu.column.add_child(row)
	var reset: Button = menu._button(row, "RESET", func():
		Livery.reset(kind)
		again.call(), 34, 16)
	reset.name = "livery_reset"
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var surprise: Button = menu._button(row, "SURPRISE ME", func():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		Livery.choose(kind, Livery.random_look(rng, kind))
		again.call(), 34, 16)
	surprise.name = "livery_surprise"
	surprise.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surprise.alignment = HORIZONTAL_ALIGNMENT_CENTER

# --------------------------------------------------------------- the turning vehicle on the right

# The right-hand column: the vehicle on a turntable. The same showroom as the fighter's panel (drag to turn,
# wheel to zoom, the same hint line, the same studio backdrop), without the fighter's own buttons.
static func panel(menu, kind: String) -> Control:
	var accent: Color = menu.ARENA
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	fade.colors = PackedColorArray([Color(menu.INK, 0.62), Color(menu.INK, 0.42), Color(menu.INK, 0.0)])
	var shade := GradientTexture2D.new()
	shade.gradient = fade
	shade.fill_from = Vector2(0, 0)
	shade.fill_to = Vector2(0, 1)
	var plate := TextureRect.new()
	plate.texture = shade
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.offset_left = menu._left_width() + 2.0
	plate.offset_right = -8.0
	menu.add_child(plate)
	var box := VBoxContainer.new()
	box.name = "garage_panel"
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = menu._left_width() + 10.0
	box.offset_right = -20.0
	box.offset_top = 26.0
	box.offset_bottom = -22.0
	box.add_theme_constant_override("separation", 6)
	menu.add_child(box)
	var heading: Label = menu._label(box, "YOUR VEHICLE", 22, menu.BONE)
	heading.add_theme_font_override("font", menu.slanted)
	heading.add_theme_color_override("font_shadow_color", Color(accent, 0.7))
	heading.add_theme_constant_override("shadow_offset_x", 2)
	heading.add_theme_constant_override("shadow_offset_y", 2)
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(120, 2)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(bar)
	var look: Array = Livery.chosen(kind)
	var r: Dictionary = Livery.resolve(kind, look)
	menu._label(box, "%s  •  %s" % [String(Vehicles.SPECS[kind].name), r.name], 14, menu.DIM.lightened(0.2), true)
	var holder := Control.new()
	holder.name = "garage_view"
	holder.clip_contents = true
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size = Vector2(0, 280)
	box.add_child(holder)
	mount(menu, holder, kind, look)
	menu._label(box, "Paint is only paint. It never changes how a vehicle drives.", 12, menu.DIM)
	return box

# Builds the turntable into `holder` and wires its mouse. Returns the turning node for tests.
static func mount(menu, holder: Control, kind: String, look: Array) -> Node3D:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	holder.add_child(view)
	var screen := TextureRect.new()
	screen.name = "garage_screen"
	screen.texture = view.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(screen)
	var camera := Camera3D.new()
	camera.fov = 34.0
	view.add_child(camera)
	var place := func() -> void:
		var want := Vector2i(maxi(2, int(holder.size.x)), maxi(2, int(holder.size.y)))
		if view.size != want:
			view.size = want
		var fit := 7.0 if kind == "car" else 5.0
		camera.position = Vector3(0, 1.5 + (0.3 if kind == "car" else 0.0), fit * zoom)
		camera.look_at(Vector3(0, 0.95, 0), Vector3.UP)
	place.call()
	holder.resized.connect(place)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.52, 0.52, 0.56)
	environment.ambient_light_energy = 0.95
	var world := WorldEnvironment.new()
	world.environment = environment
	view.add_child(world)
	# The same studio backdrop and lights as the fighter's preview.
	var back_mesh := QuadMesh.new()
	back_mesh.size = Vector2(30.0, 30.0)
	var back_material := StandardMaterial3D.new()
	back_material.albedo_color = Color(0.115, 0.12, 0.145)
	back_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var backdrop := MeshInstance3D.new()
	backdrop.mesh = back_mesh
	backdrop.material_override = back_material
	backdrop.position = Vector3(0, 1.15, -6.0)
	view.add_child(backdrop)
	for spec in [[Vector3(-0.7, 0.6, 0), 1.3, Color(1.0, 0.95, 0.88)], [Vector3(-1.1, -2.4, 0), 1.0, Color(0.8, 0.82, 0.95)],
			[Vector3(-0.4, 3.6, 0), 0.8, Color(1.0, 0.4, 0.62)]]:
		var light := DirectionalLight3D.new()
		light.rotation = spec[0]
		light.light_energy = spec[1]
		light.light_color = spec[2]
		view.add_child(light)
	var turntable := Node3D.new()
	turntable.name = "turntable"
	view.add_child(turntable)
	turntable.rotation.y = yaw
	show_vehicle(turntable, kind, look)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	var drag := {"on": false}
	holder.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				drag.on = event.pressed
				holder.accept_event()
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
				zoom = clampf(zoom - 0.1, ZOOM_MIN, ZOOM_MAX)
				place.call()
				holder.accept_event()
			elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				zoom = clampf(zoom + 0.1, ZOOM_MIN, ZOOM_MAX)
				place.call()
				holder.accept_event()
		elif event is InputEventMouseMotion and drag.on:
			yaw = fposmod(yaw + event.relative.x * 0.011, TAU)
			turntable.rotation.y = yaw
			holder.accept_event())
	var hint: Label = menu._label(holder, "DRAG TO TURN   •   WHEEL TO ZOOM", 11, Color(menu.BONE, 0.72), true)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.offset_top = 6
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return turntable

# The painted hull itself, from the same mesh the game uses.
static func show_vehicle(parent: Node3D, kind: String, look: Array) -> MeshInstance3D:
	var made: Array = Vehicles.Looks.mesh_of(kind)
	var skin := MeshInstance3D.new()
	skin.name = "Body"
	skin.mesh = made[0]
	skin.position = Vector3(0, 0.45, 0)
	var surfaces: Dictionary = made[1]
	skin.set_surface_override_material(surfaces["body"], Livery.material(kind, look))
	var spec: Dictionary = Vehicles.SPECS[kind]
	var under: Color = Livery.under_colour(kind, look, spec["pad"])
	var pad := (Vehicles.Looks.material("pad") as StandardMaterial3D).duplicate()
	var face: Color = Vehicles.Looks.CYAN if kind == "car" else Vehicles.Looks.VIOLET
	if not under.is_equal_approx(spec["pad"]):
		pad.albedo_color = Color(under.r / face.r * 1.2, under.g / face.g * 1.2, under.b / face.b * 1.2)
	skin.set_surface_override_material(surfaces["pad"], pad)
	parent.add_child(skin)
	var glow := OmniLight3D.new()
	glow.light_color = under
	glow.omni_range = 3.2
	glow.light_energy = 0.9
	glow.position = Vector3(0, 0.3, 0)
	parent.add_child(glow)
	return skin
