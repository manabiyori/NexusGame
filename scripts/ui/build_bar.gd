class_name BuildBar
extends CanvasLayer
## Build-mode overlay: crosshair, the row of pieces with costs, what is under the aim, controls.

var build: BuildSystem
var _info: Label
var _mats: Label
var _cells: Array[PanelContainer] = []

func _ready() -> void:
	layer = 6
	visible = false
	var cross := ColorRect.new()
	cross.color = Color(1, 1, 1, 0.8)
	cross.size = Vector2(6, 6)
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.offset_left = -3
	cross.offset_top = -3
	cross.offset_right = 3
	cross.offset_bottom = 3
	add_child(cross)
	var side := VBoxContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	side.offset_left = -250
	side.offset_right = -20
	side.offset_top = -300
	side.offset_bottom = 110
	side.add_theme_constant_override("separation", 3)
	add_child(side)
	var title := GameMenu.label("建築", 24, GameMenu.GOLD)
	side.add_child(title)
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
	for i in BuildCatalog.ORDER.size():
		var t: StringName = BuildCatalog.ORDER[i]
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(230, 30)
		var h := HBoxContainer.new()
		cell.add_child(h)
		var n := GameMenu.label("%s  %s" % [keys[i], BuildCatalog.name_of(t)], 15)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(GameMenu.label(BuildCatalog.cost_text(t).replace("苔のかたまり", "苔"), 12, GameMenu.DIM_INK))
		side.add_child(cell)
		_cells.append(cell)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -370
	box.offset_right = 370
	box.offset_top = -150
	box.offset_bottom = -20
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	_info = GameMenu.label("", 18)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_info.add_theme_constant_override("outline_size", 6)
	box.add_child(_info)
	_mats = GameMenu.label("", 16, GameMenu.GOLD)
	_mats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mats.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_mats.add_theme_constant_override("outline_size", 5)
	box.add_child(_mats)
	var help := GameMenu.label("クリック：置く　Q：回す　X：片付ける　ホイール／数字：選ぶ　B：やめる", 14, GameMenu.DIM_INK)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	help.add_theme_constant_override("outline_size", 5)
	box.add_child(help)

func setup(b: BuildSystem) -> void:
	build = b
	b.mode_changed.connect(func(on): visible = on)

func _process(_delta: float) -> void:
	if not visible or build == null:
		return
	for i in _cells.size():
		var sb := StyleBoxFlat.new()
		var sel := i == build.selected
		sb.bg_color = Color(GameMenu.GOLD, 0.22) if sel else Color(0.03, 0.05, 0.06, 0.78)
		sb.border_color = GameMenu.GOLD if sel else Color(1, 1, 1, 0.12)
		sb.set_border_width_all(2 if sel else 1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		_cells[i].add_theme_stylebox_override("panel", sb)
		_cells[i].modulate.a = 1.0 if BuildCatalog.can_afford(build.player.combat.inv, BuildCatalog.ORDER[i], build.player.combat.studies) else 0.55
	var t := build.selected_type()
	var aim := build.aim_info()
	var line := "%s：%s" % [BuildCatalog.name_of(t), BuildCatalog.desc_of(t)]
	if aim.get("reason", "") != "":
		line += "\n" + aim["reason"]
	elif aim.get("target") != null:
		line += "\n（X で「%s」を片付ける）" % BuildCatalog.name_of(aim["target"]["type"])
	_info.text = line
	var inv := build.player.combat.inv
	_mats.text = "材料　木材 %d　石 %d　苔のかたまり %d" % [inv.count(&"wood"), inv.count(&"stone"), inv.count(&"moss_tuft")]
