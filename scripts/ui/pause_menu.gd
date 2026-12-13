extends CanvasLayer
## Esc menu: resume / graphics quality / save and return to title. Pauses the world.

signal quality_changed(level: Quality.Level)
signal save_requested
signal title_requested

var _box: VBoxContainer
var _quality_btn: Button

func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_box.offset_left = -200
	_box.offset_right = 200
	_box.offset_top = -160
	_box.offset_bottom = 160
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 12)
	add_child(_box)
	var t := Label.new()
	t.text = "メニュー"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 32)
	_box.add_child(t)
	_box.add_child(MenuStyle.button("再開", close))
	_quality_btn = MenuStyle.button(MenuStyle.quality_label(Quality.current), _toggle_quality)
	_box.add_child(_quality_btn)
	_box.add_child(MenuStyle.button("保存してタイトルへ", _to_title))

## Adds a button to the menu at `index` (0 = title).
func add_button(b: Button, index: int) -> void:
	_box.add_child(b)
	_box.move_child(b, index)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		if visible:
			close()
		elif not UiState.any_open():
			open()

func open() -> void:
	visible = true
	get_tree().paused = true
	UiState.set_overlay(self, true)
	_quality_btn.text = MenuStyle.quality_label(Quality.current)
	_box.get_child(1).grab_focus()
	save_requested.emit()

func close() -> void:
	visible = false
	get_tree().paused = false
	UiState.set_overlay(self, false)

func _toggle_quality() -> void:
	var next := Quality.Level.HIGH if Quality.current == Quality.Level.LOW else Quality.Level.LOW
	Settings.save_quality(Settings.PATH, next)
	quality_changed.emit(next)
	_quality_btn.text = MenuStyle.quality_label(next)

func _to_title() -> void:
	save_requested.emit()
	get_tree().paused = false
	UiState.set_overlay(self, false)
	visible = false
	title_requested.emit()
