class_name GameMenu
extends CanvasLayer
## Base for full-screen game menus (inventory, shops, building list): dim backdrop, framed panel,
## pauses the world while open, closes with Esc / the open key / B.

signal closed

const GOLD := Color(0.93, 0.82, 0.52)
const INK := Color(0.93, 0.95, 0.92)
const DIM_INK := Color(0.7, 0.74, 0.72)

var panel: PanelContainer
var body: VBoxContainer
var close_action := "" ## the action that also closes this menu (e.g. "inventory")
var _opened_frame := -1

func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.03, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -470
	panel.offset_right = 470
	panel.offset_top = -290
	panel.offset_bottom = 290
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.08, 0.94)
	sb.border_color = Color(GOLD, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	_build()

## Subclasses fill `body` here.
func _build() -> void:
	pass

func open() -> void:
	if visible:
		return
	visible = true
	_opened_frame = Engine.get_process_frames()
	get_tree().paused = true
	UiState.set_overlay(self, true)
	_refresh()

func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	UiState.set_overlay(self, false)
	closed.emit()

## Subclasses redraw their contents here.
func _refresh() -> void:
	pass

func _process(_delta: float) -> void:
	if not visible or Engine.get_process_frames() == _opened_frame:
		return
	if Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("ui_cancel") \
			or (close_action != "" and Input.is_action_just_pressed(close_action)):
		close()

static func label(text: String, size := 18, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func heading(text: String) -> Label:
	var l := label(text, 30, GOLD)
	return l

static func rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(GOLD, 0.35)
	r.custom_minimum_size = Vector2(0, 1)
	return r

## A flat list row: name on the left, `right` (price / count) on the right. Gold bar on focus.
static func row(text: String, right: String, cb: Callable, dim := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 40)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "  " + text
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", DIM_INK if dim else INK)
	b.add_theme_color_override("font_focus_color", GOLD)
	b.add_theme_color_override("font_hover_color", GOLD)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.03)
	normal.set_corner_radius_all(3)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = Color(GOLD, 0.12)
	focus.border_color = GOLD
	focus.border_width_left = 3
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("pressed", focus)
	if right != "":
		var r := label(right, 17, GOLD if not dim else DIM_INK)
		r.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		r.offset_left = -220
		r.offset_right = -12
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(r)
	b.pressed.connect(cb)
	return b

static func scroll_list() -> Array:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	sc.add_child(list)
	return [sc, list]

static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
