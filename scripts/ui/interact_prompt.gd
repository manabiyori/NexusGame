extends CanvasLayer
## "E：調べる" prompt near the bottom of the screen.

var _label: Label

func _ready() -> void:
	layer = 5
	_label = Label.new()
	_label.text = "［E］ 調べる"
	_label.add_theme_font_size_override("font_size", 24)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 6)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_label.offset_top = -170
	_label.offset_bottom = -130
	_label.offset_left = -200
	_label.offset_right = 200
	add_child(_label)
	visible = false

## Any action, e.g. "話す".
func show_text(action: String) -> void:
	_label.text = "［E］ " + action
	visible = true

func show_prompt(is_landmark: bool) -> void:
	_label.text = "［E］ 調べる" + ("（大きな何かがある）" if is_landmark else "")
	visible = true
