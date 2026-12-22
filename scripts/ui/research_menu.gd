class_name ResearchMenu
extends GameMenu
## 研究 (opened at the village record office, at a found subject's "解明を始める", or at the lab):
## subjects found but not yet understood on the left, what one needs on the right, the seats below.

signal started(subject: StringName)
signal chronicle_requested

const RED := Color(1.0, 0.5, 0.45)

var combat: PlayerCombat
var context: Callable ## -> {levels, items, in_dungeon}
var toast: Callable
var _where: StringName = &"office"
var _near: StringName = &""
var _sel: StringName = &""
var _list: VBoxContainer
var _right: VBoxContainer
var _seats: Label
var _place: Label

func _build() -> void:
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -310
	panel.offset_bottom = 310
	var top := HBoxContainer.new()
	body.add_child(top)
	var h := heading("研究")
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(h)
	_place = label("", 18, DIM_INK)
	top.add_child(_place)
	var chron := Button.new()
	chron.text = "　世界年代記　"
	chron.add_theme_font_size_override("font_size", 16)
	chron.focus_mode = Control.FOCUS_NONE
	chron.pressed.connect(func(): chronicle_requested.emit())
	top.add_child(chron)
	body.add_child(rule())
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	var sl := scroll_list()
	sl[0].custom_minimum_size = Vector2(380, 0)
	cols.add_child(sl[0])
	_list = sl[1]
	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.add_theme_constant_override("separation", 8)
	cols.add_child(_right)
	body.add_child(rule())
	_seats = label("", 18, INK)
	_seats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_seats)
	body.add_child(label("［Esc］ 閉じる", 15, DIM_INK))

## Opens at a place: &"office" (village), &"lab", or &"site" with the subject there.
func open_at(where: StringName, near: StringName = &"") -> void:
	_where = where
	_near = near
	_sel = near
	open()

func _ctx() -> Dictionary:
	var c: Dictionary = context.call() if context.is_valid() else {}
	c["where"] = _where
	c["near"] = _near
	return c

func _subjects() -> Array:
	var out := []
	for s in HistoryData.SUBJECTS:
		var st := History.stage_of(s["id"])
		if st >= 1 and st < 3:
			out.append(s["id"])
	return out

func _refresh() -> void:
	match _where:
		&"lab":
			_place.text = "天指しの研究所"
		&"site":
			_place.text = "現地：%s" % HistoryData.name_of(_near)
		_:
			_place.text = "里の記録所"
	clear(_list)
	var ids := _subjects()
	if not _sel in ids:
		_sel = ids[0] if not ids.is_empty() else &""
	var focus: Button = null
	var ctx := _ctx()
	for id in ids:
		var info := History.subject_info(id)
		var right := ""
		if info["studying"] != null:
			right = "研究中" if HistoryText.is_me(info["studying"]["actor"]) else "%sが研究中" % HistoryText.who(info["studying"]["actor"])
		var ok: bool = HistoryRules.can_start(History, id, ctx)["ok"]
		var b := row(HistoryData.name_of(id), right, func(): _pick(id), not ok and info["studying"] == null)
		b.focus_entered.connect(func(): _pick(id, false))
		_list.add_child(b)
		if id == _sel:
			focus = b
	if ids.is_empty():
		_list.add_child(label("研究できるものはまだない。\n遺跡や草花・地形を見つけたり、\n魔物を倒して観察したりしよう。", 17, DIM_INK))
	_show_right()
	_show_seats()
	if focus:
		focus.grab_focus.call_deferred()

func _pick(id: StringName, from_press := true) -> void:
	if _sel == id and from_press:
		_start()
		return
	_sel = id
	_show_right()

func _show_right() -> void:
	clear(_right)
	if _sel == &"":
		return
	var s := HistoryData.subject(_sel)
	var ctx := _ctx()
	_right.add_child(label(HistoryData.name_of(_sel), 24, GOLD))
	var kinds := {&"ruin": "遺跡", &"terrain": "地形", &"plant": "植物", &"creature": "生き物"}
	_right.add_child(label("%s　／　%s Lv%d　（いま Lv%d）" % [kinds[s["kind"]], StudyData.name_of(s["study"]), s["lv"], ctx.get("levels", {}).get(s["study"], 1)],
		17, INK if ctx.get("levels", {}).get(s["study"], 1) >= s["lv"] else RED))
	_right.add_child(label("材料", 18, GOLD))
	var items: Dictionary = ctx.get("items", {})
	for id in s["cost"]:
		var have := int(items.get(id, 0))
		_right.add_child(label("　%s　%d / %d" % [ItemDB.get_item(id).name, have, s["cost"][id]], 17, INK if have >= s["cost"][id] else RED))
	_right.add_child(label("時間　%s　（始めたら、どこにいてもよい）" % HistoryData.mmss(HistoryData.duration(_sel, false, History.lab_built())), 17, INK))
	_right.add_child(label("始める場所　%s" % ("現地" if s["where"] == &"site" else "里の記録所／研究所"), 17, DIM_INK))
	var can := HistoryRules.can_start(History, _sel, ctx)
	var b := Button.new()
	b.text = "　はじめる　"
	b.add_theme_font_size_override("font_size", 20)
	b.disabled = not can["ok"]
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(_start)
	_right.add_child(b)
	if can["reason"] != "":
		var why := label(can["reason"], 17, GOLD if can["ok"] else RED)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_right.add_child(why)

func _show_seats() -> void:
	var mine := []
	var others := []
	for r in History.studies_running():
		var left := HistoryData.mmss(r["ready_t"] - History.now())
		if HistoryText.is_me(r["actor"]):
			mine.append("%s あと %s" % [HistoryData.name_of(r["subject"]), left])
		else:
			others.append("%s：%s（あと %s）" % [HistoryText.who(r["actor"]), HistoryData.name_of(r["subject"]), HistoryData.about_min(r["ready_t"] - History.now())])
	var used := mine.size()
	var text := "研究席 %d/%d　%s" % [used, History.slots(), "　".join(mine) if not mine.is_empty() else "（空き）"]
	if not others.is_empty():
		text += "\n" + "　".join(others)
	_seats.text = text

func _start() -> void:
	if _sel == &"":
		return
	var ctx := _ctx()
	var can := HistoryRules.can_start(History, _sel, ctx)
	if not can["ok"]:
		return
	var s := HistoryData.subject(_sel)
	var inv := combat.inv
	for id in s["cost"]:
		if inv.count(id) < s["cost"][id]:
			return
	var r := History.start_study(_sel)
	if not r["ok"]:
		return
	for id in s["cost"]:
		inv.remove(id, s["cost"][id])
	inv.changed.emit()
	if toast.is_valid():
		toast.call("%sの解明に取りかかった（あと %s）" % [HistoryData.name_of(_sel), HistoryData.mmss(r["rec"]["data"]["ready_t"] - History.now())])
	started.emit(_sel)
	_refresh()
