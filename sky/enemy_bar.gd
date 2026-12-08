extends CanvasLayer
# The health bar of a boss, or of the elite you last hit.

const WIDE := 520.0

var title: Label
var back: ColorRect
var fill: ColorRect

func _ready() -> void:
	layer = 5
	back = ColorRect.new()
	back.color = Color(0.04, 0.0, 0.05, 0.8)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	fill = ColorRect.new()
	fill.position = Vector2(2, 2)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	visible = false

func show_bar(name_shown: String, share: float, boss: bool) -> void:
	if not back:
		return
	var wide := WIDE if boss else WIDE * 0.5
	var screen := get_viewport().get_visible_rect().size
	var left := (screen.x - wide) * 0.5
	back.position = Vector2(left, 142)
	back.size = Vector2(wide, 16 if boss else 10)
	fill.size = Vector2((wide - 4.0) * clampf(share, 0.0, 1.0), back.size.y - 4.0)
	fill.color = Color(1.0, 0.1, 0.55) if boss else Color(0.55, 1.0, 0.1)
	title.text = name_shown
	title.position = Vector2(left, 116)
	title.size = Vector2(wide, 24)
	title.add_theme_font_size_override("font_size", 20 if boss else 15)
	visible = true

func hide_bar() -> void:
	visible = false
