class_name BuildBar
extends CanvasLayer
## Build-mode overlay: crosshair, the four group tabs and the pieces of the current group with
## their costs (locked ones dim, with the study that opens them), what is under the aim, what the
## piece needs (missing materials in red), 自由置き status, and the keys.

const SIDE_W := 284.0 ## the side panel never grows past this (long lines wrap instead)
const TAB_SHORT := ["骨組み", "暮らし", "設備", "セット"]

var build: BuildSystem
var _info: Label
var _mats: RichTextLabel
var _free: Label
var _tabs: Array[Label] = []
var _list: VBoxContainer
var _shown_cat := -1
var _cells: Array = [] ## [PanelContainer, type]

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
	side.offset_left = -16 - SIDE_W
	side.offset_right = -16
	side.offset_top = -300
	side.offset_bottom = 160
	side.add_theme_constant_override("separation", 3)
	add_child(side)
	var title := GameMenu.label("建築", 24, GameMenu.GOLD)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 5)
	side.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	side.add_child(tabs)
	for i in BuildCatalog.CATEGORIES.size():
		var l := GameMenu.label(TAB_SHORT[i], 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(0, 26)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tabs.add_child(l)
		_tabs.append(l)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 3)
	side.add_child(_list)
	var keys := GameMenu.label("［N］分類　［Q］向き　［X］片付ける", 13, GameMenu.DIM_INK)
	keys.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	keys.add_theme_constant_override("outline_size", 4)
	side.add_child(keys)
	_free = GameMenu.label("", 15, Color(0.7, 0.95, 1.0))
	_free.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_free.custom_minimum_size = Vector2(SIDE_W, 0)
	_free.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_free.add_theme_constant_override("outline_size", 5)
	side.add_child(_free)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	# Kept clear of the HP / 晶貨 panel on the left (ends at x 288) and the minimap on the right.
	box.offset_left = -330
	box.offset_right = 330
	box.offset_top = -170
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
	_mats = RichTextLabel.new()
	_mats.bbcode_enabled = true
	_mats.fit_content = true
	_mats.scroll_active = false
	_mats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mats.add_theme_font_size_override("normal_font_size", 16)
	_mats.add_theme_color_override("default_color", GameMenu.GOLD)
	_mats.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_mats.add_theme_constant_override("outline_size", 5)
	box.add_child(_mats)
	var help := GameMenu.label("クリック：置く　ホイール・R：全部から選ぶ　数字：分類の中から選ぶ　B：やめる", 14, GameMenu.DIM_INK)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	help.add_theme_constant_override("outline_size", 5)
	box.add_child(help)

func setup(b: BuildSystem) -> void:
	build = b
	b.mode_changed.connect(func(on): visible = on)

static func _short(s: String) -> String:
	return s.replace("苔のかたまり", "苔").replace("光る胞子", "胞子").replace("鬼火の残り火", "残り火")

func _fill(cat: int) -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_cells.clear()
	var types: Array = BuildCatalog.CATEGORIES[cat]["types"]
	var st := build.studies()
	for i in types.size():
		var t: StringName = types[i]
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(284, 30)
		var h := HBoxContainer.new()
		cell.add_child(h)
		var n := GameMenu.label("%d  %s" % [(i + 1) % 10, BuildCatalog.name_of(t)], 15)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		var lock := BuildCatalog.locked_reason(t, st)
		var right := StudyData.need_text(BuildCatalog.DATA[t]["needs"]) if lock != "" else _short(BuildCatalog.cost_text(t, st))
		h.add_child(GameMenu.label(right, 12, Color(1.0, 0.75, 0.5) if lock != "" else GameMenu.DIM_INK))
		_list.add_child(cell)
		_cells.append([cell, t])
	_shown_cat = cat

func _process(_delta: float) -> void:
	if not visible or build == null:
		return
	var cat := build.category()
	if cat != _shown_cat or Engine.get_process_frames() % 30 == 0:
		_fill(cat)
	for i in _tabs.size():
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(GameMenu.GOLD, 0.85) if i == cat else Color(0.03, 0.05, 0.06, 0.78)
		sb.set_corner_radius_all(4)
		_tabs[i].add_theme_stylebox_override("normal", sb)
		_tabs[i].add_theme_color_override("font_color", Color(0.1, 0.08, 0.05) if i == cat else GameMenu.INK)
	var st := build.studies()
	var inv := build.player.combat.inv
	var store := build.material_store()
	for c in _cells:
		var t: StringName = c[1]
		var sel: bool = t == build.selected_type()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(GameMenu.GOLD, 0.22) if sel else Color(0.03, 0.05, 0.06, 0.78)
		sb.border_color = GameMenu.GOLD if sel else Color(1, 1, 1, 0.12)
		sb.set_border_width_all(2 if sel else 1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		c[0].add_theme_stylebox_override("panel", sb)
		var usable := BuildCatalog.locked_reason(t, st) == "" and BuildCatalog.can_afford(inv, t, st, store)
		c[0].modulate.a = 1.0 if usable else 0.55
	var t := build.selected_type()
	var aim := build.aim_info()
	var line := "%s：%s" % [BuildCatalog.name_of(t), BuildCatalog.desc_of(t)]
	if aim.get("reason", "") != "":
		line += "\n" + aim["reason"]
	elif aim.get("target") != null:
		line += "\n（X で「%s」を片付ける）" % BuildCatalog.name_of(aim["target"]["type"])
	_info.text = line
	_mats.text = "[center]%s[/center]" % _needs(t, inv, st, store)
	var fi := build.free_info()
	if fi["on"]:
		_free.text = "自由置き ON　高さ %+.2fm　向き %d°\n［Z］下げる　［C］上げる\n［V］マス合わせに戻す" % [fi["lift"], fi["deg"]]
	else:
		_free.text = "［V］自由置き" if st.unlocked(&"free_place") else ""

## 「必要：木材 4・石 3」 with what is missing in red, then what is carried.
func _needs(t: StringName, inv: Inventory, st: Studies, store: ItemStore) -> String:
	var c := BuildCatalog.cost(t, st)
	var miss := BuildCatalog.missing(inv, c, store)
	var need := []
	for id in c:
		var s := "%s %d" % [ItemDB.get_item(id).name, c[id]]
		need.append("[color=#ff7a6a]%s[/color]" % s if miss.has(id) else s)
	var out := "必要：" + "・".join(need)
	if not miss.is_empty():
		var m := []
		for id in miss:
			m.append("%s %d" % [ItemDB.get_item(id).name, miss[id]])
		out += "　[color=#ff7a6a]足りない：%s[/color]" % "・".join(m)
	out += "　　持ち物　木材 %d　石 %d" % [inv.count(&"wood"), inv.count(&"stone")]
	if store:
		out += "　（箱の中の材料も使える）"
	return out
