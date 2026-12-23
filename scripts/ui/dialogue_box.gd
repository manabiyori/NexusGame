class_name DialogueBox
extends CanvasLayer
## Lines of speech at the bottom of the screen (the elder, the opening narration).
## [E] / click / Enter shows the next line; the world keeps running but the hero waits.

signal finished

const TYPE_SPEED := 40.0 ## characters per second

var player: Player
var _panel: PanelContainer
var _name: Label
var _text: Label
var _more: Label
var _lines: Array = []
var _i := 0
var _shown := 0.0
var _done: Callable
var _opened_frame := -1

func _ready() -> void:
	layer = 20
	visible = false
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.offset_left = -470
	_panel.offset_right = 470
	_panel.offset_top = -255
	_panel.offset_bottom = -110
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.06, 0.88)
	sb.border_color = Color(GameMenu.GOLD, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_panel.add_child(v)
	_name = GameMenu.label("", 20, GameMenu.GOLD)
	v.add_child(_name)
	_text = GameMenu.label("", 21, GameMenu.INK)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(880, 58)
	v.add_child(_text)
	_more = GameMenu.label("▼［E］", 15, GameMenu.DIM_INK)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_more)

func is_open() -> bool:
	return visible

## Shows `lines` one at a time under `speaker` ("" for narration), then calls `done`.
func say(speaker: String, lines: Array, done := Callable()) -> void:
	_name.text = speaker
	_name.visible = speaker != ""
	_lines = lines
	_i = 0
	_done = done
	_opened_frame = Engine.get_process_frames()
	visible = true
	UiState.set_overlay(self, true)
	if player:
		player.input_enabled = false
	_show_line()

func _show_line() -> void:
	_text.text = _lines[_i]
	_shown = 0.0
	_text.visible_characters = 0

func _process(delta: float) -> void:
	if not visible:
		return
	var n := _text.text.length()
	_shown += delta * TYPE_SPEED
	_text.visible_characters = mini(int(_shown), n)
	_more.modulate.a = (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)) if _shown >= n else 0.0
	if Engine.get_process_frames() == _opened_frame:
		return
	var tapped := _tapped
	_tapped = false
	if tapped or Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("ui_accept"):
		if _shown < n:
			_shown = n # first press finishes the line
		elif _i + 1 < _lines.size():
			_i += 1
			_show_line()
		else:
			_close()

var _tapped := false ## スマホ: 画面のどこかを指で押すと次へ

func _input(event: InputEvent) -> void:
	if visible and event is InputEventScreenTouch and event.pressed and Mobile.active():
		_tapped = true

func _close() -> void:
	visible = false
	await get_tree().process_frame # the closing key press must not also swing or talk again
	await get_tree().process_frame
	UiState.set_overlay(self, false)
	if player:
		player.input_enabled = true
	finished.emit()
	if _done.is_valid():
		_done.call()
