class_name StudyMenu
extends GameMenu
## "学問帳" (L): the five studies on the left; on the right the chosen study's level, the next
## unlock, every unlock, and a part of its own (species, tools to make, inscription fragments...).

signal crafted(tool: StringName)

const LEFT_W := 290.0
const UNLOCK_W := 380.0

var studies: Studies
var forms_of: Callable ## 4-4: species -> forms seen (▼▲♥★ beside the stars)
var combat: PlayerCombat
## -> {"at_safe": bool, "in_dungeon": bool}: where the hero stands (tools are made in safe places).
var craft_context: Callable
## -> {"explore_pct", "found", "total", "dungeons_found", "dungeons_total", "has_base"}
var stats: Callable
var selected := 0
var _rows: Array[Button] = []
var _bars: Array[ColorRect] = []
var _right: VBoxContainer
var _title: Label
var _lv: Label
var _next: Label
var _unlocks: VBoxContainer
var _section: VBoxContainer
var _frag_text: Label
var _flash: Label
var _focus_key := "" ## a right-side button to give focus back after a rebuild

func _build() -> void:
	close_action = "studies"
	panel.offset_left = -600
	panel.offset_right = 600
	panel.offset_top = -335
	panel.offset_bottom = 335
	var top := HBoxContainer.new()
	body.add_child(top)
	var h := heading("学問帳")
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(h)
	top.add_child(label("やったことで上がる5つの学問", 17, DIM_INK))
	body.add_child(rule())
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 22)
	body.add_child(main)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(LEFT_W, 0)
	left.add_theme_constant_override("separation", 6)
	main.add_child(left)
	for i in StudyData.STUDIES.size():
		var b := row("", "", _pick.bind(i))
		b.custom_minimum_size = Vector2(0, 54)
		b.focus_entered.connect(_pick.bind(i))
		b.add_theme_font_size_override("font_size", 20)
		var bg := ColorRect.new()
		bg.color = Color(0, 0, 0, 0.45)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bg.offset_left = 14
		bg.offset_right = -14
		bg.offset_top = -10
		bg.offset_bottom = -5
		b.add_child(bg)
		var fill := ColorRect.new()
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.color = StudyData.STUDIES[i][3]
		fill.size = Vector2(0, 5)
		bg.add_child(fill)
		left.add_child(b)
		_rows.append(b)
		_bars.append(fill)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(spacer)
	var keys := label("経験は、歩く・狩る・集める・建てる・遺跡を調べる\nことで貯まる。レベルは下がらない。\n［T］道具を切り替え　［G］道具を使う", 14, DIM_INK)
	left.add_child(keys)
	var sep := ColorRect.new()
	sep.color = Color(GOLD, 0.25)
	sep.custom_minimum_size = Vector2(1, 0)
	main.add_child(sep)
	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.add_theme_constant_override("separation", 8)
	main.add_child(_right)
	var head := HBoxContainer.new()
	_right.add_child(head)
	_title = label("", 26, GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_lv = label("", 19, INK)
	head.add_child(_lv)
	_next = label("", 21, GOLD)
	_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right.add_child(_next)
	_right.add_child(rule())
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 20)
	_right.add_child(cols)
	_unlocks = VBoxContainer.new()
	_unlocks.custom_minimum_size = Vector2(UNLOCK_W, 0)
	_unlocks.add_theme_constant_override("separation", 3)
	cols.add_child(_unlocks)
	_section = VBoxContainer.new()
	_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_section.add_theme_constant_override("separation", 6)
	cols.add_child(_section)

func _process(delta: float) -> void:
	super(delta)
	if not visible and combat and Input.is_action_just_pressed("studies") and not UiState.any_open() \
			and combat.player.input_enabled and not combat.stats.is_dead():
		open()

func open_on(id: StringName) -> void:
	selected = maxi(StudyData.ids().find(id), 0)
	open()

func _refresh() -> void:
	_refresh_rows()
	_rows[selected].grab_focus.call_deferred()
	_show_right()

func _row_right(i: int) -> Label:
	var b := _rows[i]
	for c in b.get_children():
		if c is Label:
			return c
	var r := label("", 17, GOLD)
	r.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	r.offset_left = -150
	r.offset_right = -14
	r.offset_bottom = -8
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(r)
	return r

func _pick(i: int) -> void:
	if i == selected:
		return
	selected = i
	_focus_key = ""
	for j in _rows.size():
		_rows[j].add_theme_color_override("font_color", GOLD if j == selected else INK)
	_show_right()

func _show_right() -> void:
	var row: Array = StudyData.STUDIES[selected]
	var id: StringName = row[0]
	var lv := studies.level(id)
	_title.text = "%s　%s" % [row[1], row[2]]
	_title.add_theme_color_override("font_color", row[3])
	_lv.text = "Lv%d　%s" % [lv, "最高" if lv >= StudyData.MAX_LEVEL else "次のLvまで %d" % ceili(studies.xp_to_next(id))]
	var nxt := _next_unlock(id, lv)
	_next.text = "すべて解放した" if nxt.is_empty() else "次の解放：Lv%d %s（あと %d）" % [nxt[0], nxt[2], ceili(StudyData.total_for(nxt[0]) - studies.xp[id])]
	clear(_unlocks)
	for u in StudyData.UNLOCKS[id]:
		var got: bool = lv >= u[0]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var mark := label("✓" if got else "・", 16, GOLD if got else DIM_INK)
		mark.custom_minimum_size = Vector2(16, 0)
		h.add_child(mark)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(label("Lv%d　%s" % [u[0], u[2]], 16, GOLD if got else Color(DIM_INK, 0.85)))
		var e := label(u[3] + ("（先の更新で使える）" if u[4] else ""), 13, INK if got else Color(DIM_INK, 0.6))
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(e)
		_unlocks.add_child(h)
	clear(_section)
	_frag_text = null
	_flash = null
	match id:
		&"explore": _explore_part()
		&"biology": _biology_part()
		&"tech": _tech_part()
		&"build": _build_part()
		&"archaeo": _archaeo_part()

func _next_unlock(id: StringName, lv: int) -> Array:
	for u in StudyData.UNLOCKS[id]:
		if u[0] > lv:
			return u
	return []

func _stats() -> Dictionary:
	return stats.call() if stats.is_valid() else {}

func _line(a: String, b: String) -> void:
	var h := HBoxContainer.new()
	var l := label(a, 17, DIM_INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(label(b, 17, INK))
	_section.add_child(h)

func _explore_part() -> void:
	var s := _stats()
	_section.add_child(label("旅の記録", 19, GOLD))
	_line("探索率", "%d%%" % s.get("explore_pct", 0))
	_line("発見", "%d / %d" % [s.get("found", 0), s.get("total", 30)])
	_line("ダンジョン発見", "%d / %d" % [s.get("dungeons_found", 0), s.get("dungeons_total", 11)])
	_line("いちばん遠い圏", "第%d圏" % studies.max_ring)

func _biology_part() -> void:
	_section.add_child(label("生き物の解明", 19, GOLD))
	for sp in StudyData.SPECIES:
		var n: int = studies.kills.get(sp, 0)
		var stars := studies.species_stars(sp)
		var h := HBoxContainer.new()
		var nm := label(MonsterDB.BASE[sp]["name"] if n > 0 else "？？？", 17, INK if n > 0 else DIM_INK)
		nm.custom_minimum_size = Vector2(110, 0)
		h.add_child(nm)
		var st := label("★".repeat(stars) + "☆".repeat(3 - stars), 17, GOLD)
		st.custom_minimum_size = Vector2(70, 0)
		h.add_child(st)
		var fm := ""
		if forms_of.is_valid() and n > 0:
			for f in forms_of.call(sp):
				fm += EcoData.FORM_MARKS.get(f, "") if f != &"base" else ""
		var fl := label(fm, 15, GOLD)
		fl.custom_minimum_size = Vector2(60, 0)
		h.add_child(fl)
		var info := "倒した数 %d" % n
		if n > 0:
			info = "体力 %d　" % MonsterDB.BASE[sp]["hp"] + info
		var l := label(info, 15, DIM_INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)
		_section.add_child(h)
	var note := label("★1 姿が載る　★2（10体）与ダメージ+10%\n★3（30体）落とし物+15%　▼小型 ▲大型 ♥人慣れ ★主＝見た姿", 13, DIM_INK)
	_section.add_child(note)

func _tech_part() -> void:
	_section.add_child(label("道具（一度作れば持ちつづける）", 19, GOLD))
	var ctx: Dictionary = craft_context.call() if craft_context.is_valid() else {"at_safe": true, "in_dungeon": false}
	for t in StudyData.TOOL_ORDER:
		var d: Dictionary = StudyData.TOOLS[t]
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		var h := HBoxContainer.new()
		var nm := label(d["name"], 18, GOLD if studies.has_tool(t) else INK)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var why := studies.can_make(t, combat.inv, ctx["at_safe"], ctx["in_dungeon"])
		if studies.has_tool(t):
			h.add_child(label("持っている", 15, GOLD))
		else:
			var b := Button.new()
			b.text = "作る"
			b.custom_minimum_size = Vector2(76, 28)
			b.add_theme_font_size_override("font_size", 15)
			b.disabled = why != ""
			b.pressed.connect(_make.bind(t))
			b.focus_entered.connect(func(): _focus_key = "make_" + String(t))
			b.set_meta("key", "make_" + String(t))
			h.add_child(b)
		box.add_child(h)
		var desc := label(d["desc"], 13, DIM_INK)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(desc)
		if not studies.has_tool(t):
			var mats := HBoxContainer.new()
			mats.add_theme_constant_override("separation", 10)
			for m in d["cost"]:
				var have := combat.inv.count(m)
				mats.add_child(label("%s %d/%d" % [ItemDB.get_item(m).name, mini(have, d["cost"][m]), d["cost"][m]], 14, INK if have >= d["cost"][m] else Color(1.0, 0.45, 0.4)))
			box.add_child(mats)
			if why != "":
				box.add_child(label(why, 13, Color(1.0, 0.7, 0.5)))
		_section.add_child(box)
	_flash = label("", 20, GOLD)
	_section.add_child(_flash)
	_refocus()

func _make(t: StringName) -> void:
	var ctx: Dictionary = craft_context.call() if craft_context.is_valid() else {"at_safe": true, "in_dungeon": false}
	if studies.can_make(t, combat.inv, ctx["at_safe"], ctx["in_dungeon"]) != "":
		return
	if studies.make_tool(t, combat.inv):
		_show_right()
		_refresh_rows()
		if _flash:
			_flash.text = "作った！　%s" % StudyData.TOOLS[t]["name"]
		crafted.emit(t)

func _refresh_rows() -> void:
	for i in _rows.size():
		var id: StringName = StudyData.STUDIES[i][0]
		var lv := studies.level(id)
		_rows[i].text = "  %s　Lv%d" % [StudyData.STUDIES[i][1], lv]
		_row_right(i).text = "最高" if lv >= StudyData.MAX_LEVEL else "%d / %d" % [floori(studies.xp_in_level(id)), StudyData.NEED[lv - 1]]
		var k: float = 1.0 if lv >= StudyData.MAX_LEVEL else studies.xp_in_level(id) / StudyData.NEED[lv - 1]
		_bars[i].size.x = (LEFT_W - 28.0) * clampf(k, 0.0, 1.0)
		_rows[i].add_theme_color_override("font_color", GOLD if i == selected else INK)

func _build_part() -> void:
	var s := _stats()
	_section.add_child(label("拠点の記録", 19, GOLD))
	_line("部品の最高記録", "%d / %d" % [studies.build_high, Studies.BUILD_CAP])
	_line("置いた種類", "%d / %d" % [studies.build_types.size(), BuildCatalog.ORDER.size()])
	_line("拠点の魔物よけ", ("%dm" % roundi(studies.base_safe_radius())) if s.get("has_base", false) else "（拠点の焚き火がない）")
	var note := label("部品は、置いた数の最高記録を超えたときだけ経験になる（200個まで）。木や岩を叩いて集めても少し貯まる。", 13, DIM_INK)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_section.add_child(note)

func _archaeo_part() -> void:
	_section.add_child(label("碑文の断片 %d / %d" % [studies.frags.size(), StudyData.FRAGMENTS.size()], 19, GOLD))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	_section.add_child(list)
	for f in StudyData.FRAGMENTS:
		var found: bool = f["id"] in studies.frags
		var txt := ""
		var dim := true
		if not found:
			txt = "第%d片　？？？　ヒント：%s" % [f["no"], StudyData.SOURCE_HINTS[f["source"]["type"]]]
		elif studies.readable(f["id"]):
			txt = "第%d片　%s" % [f["no"], f["title"]]
			dim = false
		else:
			txt = "第%d片　読めない古い文字（考古学 Lv%d で読める）" % [f["no"], f["need_lv"]]
		var b := Button.new()
		b.text = txt
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		b.custom_minimum_size = Vector2(0, 26)
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", DIM_INK if dim else INK)
		b.add_theme_color_override("font_focus_color", GOLD)
		b.add_theme_color_override("font_hover_color", GOLD)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.clip_text = true
		var fid: StringName = f["id"]
		b.focus_entered.connect(func(): _focus_key = "frag_" + String(fid); _read(fid))
		b.mouse_entered.connect(_read.bind(fid))
		b.pressed.connect(_read.bind(fid))
		b.set_meta("key", "frag_" + String(fid))
		list.add_child(b)
	_frag_text = label("読める断片を選ぶと、ここに本文が出る。", 15, DIM_INK)
	_frag_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frag_text.custom_minimum_size = Vector2(0, 92)
	_section.add_child(_frag_text)
	_refocus()

func _read(id: StringName) -> void:
	if _frag_text == null:
		return
	var f := StudyData.fragment(id)
	if id in studies.frags and studies.readable(id):
		_frag_text.text = "「%s」\n%s" % [f["title"], f["text"]]
		_frag_text.add_theme_color_override("font_color", INK)
	elif id in studies.frags:
		_frag_text.text = "読めない古い文字。考古学 Lv%d で読める。" % f["need_lv"]
		_frag_text.add_theme_color_override("font_color", DIM_INK)
	else:
		_frag_text.text = "まだ見つけていない。"
		_frag_text.add_theme_color_override("font_color", DIM_INK)

func _refocus() -> void:
	if _focus_key == "":
		return
	for n in _section.find_children("*", "Button", true, false):
		if n.get_meta("key", "") == _focus_key and not n.disabled:
			n.grab_focus.call_deferred()
			return
