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

func show_bar(name_shown: String, share: float, boss: bool, threat: bool = true) -> void:
	if not back:
		return
	var wide := WIDE if boss else WIDE * 0.5
	var screen := get_viewport().get_visible_rect().size
	var left := (screen.x - wide) * 0.5
	back.position = Vector2(left, 142)
	back.size = Vector2(wide, 16 if boss else 10)
	fill.size = Vector2((wide - 4.0) * clampf(share, 0.0, 1.0), back.size.y - 4.0)
	fill.color = Color(0.85, 0.06, 0.03) if threat else Color(0.62, 0.66, 0.6)
	title.text = ""  # no words: the bar alone, red for danger
	title.visible = not name_shown.is_empty() and false
	title.position = Vector2(left, 116)
	title.size = Vector2(wide, 24)
	title.add_theme_font_size_override("font_size", 20 if boss else 15)
	visible = true

func hide_bar() -> void:
	visible = false
