extends CanvasLayer
## 図鑑 (Tab): entries by category; undiscovered entries show as ？？？.

const TABS := [[&"plant", "植物"], [&"terrain", "地形"], [&"ruin", "遺跡"]]

var player: Player
var _tabs: TabContainer
var _summary: Label

func _ready() -> void:
	layer = 21
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 160
	box.offset_right = -160
	box.offset_top = 40
	box.offset_bottom = -40
	add_child(box)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = "探索者の図鑑"
	title.add_theme_font_size_override("font_size", 30)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", 18)
	head.add_child(_summary)
	box.add_child(head)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_tabs)
	var hint := Label.new()
	hint.text = "［Tab］ 閉じる　　［Q / E］ 分類を切り替え"
	hint.add_theme_font_size_override("font_size", 15)
	box.add_child(hint)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_journal"):
		toggle()
	elif visible and Input.is_action_just_pressed("interact"):
		_tabs.current_tab = posmod(_tabs.current_tab + 1, TABS.size())

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q:
		_tabs.current_tab = posmod(_tabs.current_tab - 1, TABS.size())

func toggle() -> void:
	visible = not visible
	if player:
		player.input_enabled = not visible
	UiState.set_overlay(self, visible)
	if visible:
		_rebuild()

func _rebuild() -> void:
	var keep := _tabs.current_tab
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for t in TABS:
		var scroll := ScrollContainer.new()
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 10)
		scroll.add_child(list)
		var found := 0
		var total := 0
		for d in Discovery.all_defs():
			if d.category != t[0]:
				continue
			total += 1
			var known := Discovery.is_discovered(d.id)
			if known:
				found += 1
			list.add_child(_entry(d, known))
		_tabs.add_child(scroll)
		_tabs.set_tab_title(_tabs.get_tab_count() - 1, "%s（%d/%d）" % [t[1], found, total])
	_tabs.current_tab = clampi(keep, 0, TABS.size() - 1)
	_summary.text = "発見 %d / %d" % [Discovery.count(), Discovery.total()]

func _entry(d: DiscoveryDef, known: bool) -> Control:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.12, 0.9) if known else Color(0.05, 0.06, 0.07, 0.8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var n := Label.new()
	n.text = d.display_name if known else "？？？"
	n.add_theme_font_size_override("font_size", 22)
	n.add_theme_color_override("font_color", Color(1, 0.95, 0.85) if known else Color(0.5, 0.55, 0.55))
	v.add_child(n)
	var desc := Label.new()
	desc.text = d.description if known else "まだ見つけていない。"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", Color(0.85, 0.88, 0.86) if known else Color(0.45, 0.48, 0.48))
	v.add_child(desc)
	return panel
