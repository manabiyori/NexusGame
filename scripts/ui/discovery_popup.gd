extends CanvasLayer
## "新発見！" card: category, name and description, fades out after a few seconds.

const SHOW_TIME := 4.0
const CATEGORY_NAMES := {&"plant": "植物", &"terrain": "地形", &"ruin": "遺跡"}
const CATEGORY_COLORS := {&"plant": Color(0.55, 0.95, 0.6), &"terrain": Color(0.6, 0.8, 1.0), &"ruin": Color(1.0, 0.8, 0.5)}

var _panel: PanelContainer
var _tag: Label
var _name: Label
var _desc: Label
var _count: Label
var _tween: Tween

func _ready() -> void:
	layer = 10
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.07, 0.82)
	sb.border_color = Color(0.9, 0.85, 0.55, 0.9)
	sb.border_width_top = 2
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.custom_minimum_size = Vector2(620, 0)
	_panel.offset_left = -310
	_panel.offset_right = 310
	_panel.offset_top = -230
	_panel.offset_bottom = -60
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	var hl := Label.new()
	hl.text = "新発見！"
	hl.add_theme_font_size_override("font_size", 18)
	hl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	head.add_child(hl)
	_tag = Label.new()
	_tag.add_theme_font_size_override("font_size", 16)
	head.add_child(_tag)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 16)
	_count.add_theme_color_override("font_color", Color(0.8, 0.85, 0.85))
	head.add_child(_count)
	v.add_child(head)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 34)
	v.add_child(_name)
	_desc = Label.new()
	_desc.add_theme_font_size_override("font_size", 18)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_color_override("font_color", Color(0.88, 0.9, 0.88))
	v.add_child(_desc)
	add_child(_panel)
	visible = false

func show_discovery(def: DiscoveryDef, count: int, total: int) -> void:
	_tag.text = "　" + CATEGORY_NAMES.get(def.category, "")
	_tag.add_theme_color_override("font_color", CATEGORY_COLORS.get(def.category, Color.WHITE))
	_name.text = def.display_name
	_desc.text = def.description
	_count.text = "図鑑 %d / %d" % [count, total]
	visible = true
	_panel.modulate.a = 0.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.35)
	_tween.tween_interval(SHOW_TIME)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.8)
	_tween.tween_callback(func(): visible = false)
