class_name LoadingScreen
extends CanvasLayer
## 世界をつくるあいだの画面: 「世界をつくっています…」と進み具合（％と段階名）。
## 起動の絵と同じ暗い色で、止まって見えないようにする。

const BG := Color(0.0157, 0.0314, 0.0392)
const INK := Color(0.93, 0.95, 0.92)
const GOLD := Color(0.93, 0.82, 0.52)

var _label: Label
var _step: Label
var _bar: ColorRect
var _bar_bg: ColorRect
var fraction := 0.0

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	col.custom_minimum_size = Vector2(420, 0)
	col.position -= Vector2(210, 40)
	add_child(col)
	_label = _make(22, INK)
	col.add_child(_label)
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(INK, 0.15)
	_bar_bg.custom_minimum_size = Vector2(420, 4)
	col.add_child(_bar_bg)
	_bar = ColorRect.new()
	_bar.color = GOLD
	_bar.size = Vector2(0, 4)
	_bar_bg.add_child(_bar)
	_step = _make(15, Color(INK, 0.6))
	col.add_child(_step)
	show_progress(0.0, "")

func _make(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## f: 0..1（戻らない）、step: 今の段階の名前
func show_progress(f: float, step: String) -> void:
	fraction = clampf(maxf(f, fraction), 0.0, 1.0)
	if _label == null:
		return
	_label.text = text_for(fraction)
	_step.text = step
	_bar.size = Vector2(420.0 * fraction, 4)

static func text_for(f: float) -> String:
	return "世界をつくっています…　%d%%" % int(round(clampf(f, 0.0, 1.0) * 100.0))
