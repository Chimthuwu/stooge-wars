extends SceneTree
# The garage on the race setup page, against the real game and menu:
#   godot --headless --path . --script res://tools/livery_menu_check.gd
# Proves: the page shows the vehicle's livery rows and a turning vehicle with the drag/zoom hint; the arrows
# change and save the livery per vehicle; the paint shop opens with finish and four colour rows; RESET and
# SURPRISE ME work; a vehicle's look is kept when you change vehicle and come back; the wheel zooms inside
# its limits and is not passed to the page behind (the page does not scroll); a drag turns the vehicle and
# the turn survives reopening the page. It saves and restores the player's livery file and settings.

const Livery := preload("res://livery/livery.gd")
const Garage := preload("res://livery/garage.gd")

var game: Node
var passed := 0
var failed := 0
var frame := 0
var started := false
var saved_settings := PackedByteArray()
var had_settings := false
var saved_liveries := PackedByteArray()
var had_liveries := false

func _check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", name])

func _finish() -> void:
	for pair in [["user://settings.cfg", had_settings, saved_settings], [Livery.SAVE, had_liveries, saved_liveries]]:
		if pair[1]:
			var out := FileAccess.open(pair[0], FileAccess.WRITE)
			out.store_buffer(pair[2])
			out.close()
		elif FileAccess.file_exists(pair[0]):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(pair[0]))
	Livery.reload()
	if OS.get_environment("FORCE_FAIL") == "1":
		_check("FORCE_FAIL deliberate failure", false)
	print("RESULT livery_menu_check passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

func _initialize() -> void:
	had_settings = FileAccess.file_exists("user://settings.cfg")
	if had_settings:
		saved_settings = FileAccess.get_file_as_bytes("user://settings.cfg")
	had_liveries = FileAccess.file_exists(Livery.SAVE)
	if had_liveries:
		saved_liveries = FileAccess.get_file_as_bytes(Livery.SAVE)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _find(node: Node, wanted: String) -> Node:
	for child in node.get_children():
		if child.name == wanted:
			return child
		var deeper := _find(child, wanted)
		if deeper != null:
			return deeper
	return null

func _button(menu: Node, wanted: String) -> Button:
	return _find(menu, wanted) as Button

func _process(_delta: float) -> bool:
	frame += 1
	if frame > 60 * 90:
		_check("finished in time", false)
		_finish()
		return true
	if started or game.warming or game.game_state != "title" or frame < 5:
		return false
	started = true
	_run()
	return false

func _wait(n := 3) -> void:
	for i in n:
		await process_frame

func _press(menu: Node, wanted: String) -> void:
	var b := _button(menu, wanted)
	_check("%s is on the page" % wanted, b != null and not b.disabled)
	if b != null:
		b.pressed.emit()
	await _wait()

func _run() -> void:
	var menu = game.screen
	Livery.choose("car", Livery.default_look())
	Livery.choose("bike", Livery.default_look())
	game.race.kind = "car"
	menu.open("racing")
	await _wait()
	_check("the race page shows the livery row", _button(menu, "race_livery_forward") != null and _button(menu, "race_livery_back") != null)
	_check("a turning vehicle sits beside it", _find(menu, "garage_view") != null and _find(menu, "turntable") != null)
	var hint := false
	var view := _find(menu, "garage_view")
	for c in view.get_children():
		hint = hint or (c is Label and c.text.contains("DRAG TO TURN") and c.text.contains("WHEEL TO ZOOM"))
	_check("it carries the DRAG TO TURN / WHEEL TO ZOOM hint", hint)
	var before: String = Livery.chosen("car")[0]
	await _press(menu, "race_livery_forward")
	var after: String = Livery.chosen("car")[0]
	_check("the arrow changes the livery and saves it (%s to %s)" % [before, after], before != after)
	Livery.reload()
	_check("and it is read back from the file", Livery.chosen("car")[0] == after)
	await _press(menu, "paint_shop")
	_check("the paint shop opens with a finish and four colours", _button(menu, "race_finish_forward") != null and _button(menu, "race_paint_2_forward") != null
		and _button(menu, "race_paint_3_forward") != null and _button(menu, "race_paint_4_forward") != null and _button(menu, "race_paint_5_forward") != null)
	await _press(menu, "race_finish_forward")
	_check("the finish arrow sets a finish of its own", int(Livery.chosen("car")[1]) == 0)
	await _press(menu, "race_paint_2_forward")
	_check("a colour arrow sets a colour of its own", int(Livery.chosen("car")[2]) == 0)
	await _press(menu, "race_paint_5_back")
	_check("and the arrows wrap back to the livery's own", int(Livery.chosen("car")[5]) == Livery.PALETTE.size() - 1)
	await _press(menu, "livery_surprise")
	var rolled: Array = Livery.chosen("car")
	_check("SURPRISE ME makes a valid look", Livery.clean("car", rolled) == rolled)
	# The other vehicle keeps its own look.
	Livery.choose("bike", ["peta", -1, -1, -1, -1, -1])
	await _press(menu, "race_car_forward")
	_check("changing vehicle shows that vehicle's livery", game.race.kind == "bike" and Livery.chosen("bike")[0] == "peta")
	_check("and the car's choice is still the car's", Livery.chosen("car") == rolled)
	await _press(menu, "race_car_forward")
	await _press(menu, "livery_reset")
	_check("RESET puts the livery back to the factory finish", Livery.chosen("car") == Livery.default_look())
	# The mouse: the wheel zooms the vehicle, inside its limits, and the page behind stays put.
	view = _find(menu, "garage_view")
	var scroller: ScrollContainer = menu.scroller
	var scroll_before := scroller.scroll_vertical
	Garage.zoom = 1.0
	for i in 40:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		view.gui_input.emit(wheel)
	_check("the wheel zooms out to a limit (%.2f)" % Garage.zoom, is_equal_approx(Garage.zoom, Garage.ZOOM_MAX))
	for i in 40:
		var wheel_up := InputEventMouseButton.new()
		wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel_up.pressed = true
		view.gui_input.emit(wheel_up)
	_check("and in to a limit (%.2f)" % Garage.zoom, is_equal_approx(Garage.zoom, Garage.ZOOM_MIN))
	_check("the wheel over the vehicle does not scroll the page", scroller.scroll_vertical == scroll_before and view.mouse_filter == Control.MOUSE_FILTER_STOP)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	view.gui_input.emit(press)
	var yaw_before := Garage.yaw
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(60, 0)
	view.gui_input.emit(motion)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	view.gui_input.emit(release)
	var turned: float = Garage.yaw
	_check("a left-button drag turns the vehicle", not is_equal_approx(turned, yaw_before))
	var after_release := InputEventMouseMotion.new()
	after_release.relative = Vector2(60, 0)
	view.gui_input.emit(after_release)
	_check("and a mouse move without the button does not", is_equal_approx(Garage.yaw, turned))
	menu.open("racing")
	await _wait()
	_check("the turn and the zoom are kept when the page is opened again", is_equal_approx(Garage.yaw, turned) and is_equal_approx(Garage.zoom, Garage.ZOOM_MIN)
		and is_equal_approx(_find(menu, "turntable").rotation.y, turned))
	game.race.kind = "car"
	_finish()
