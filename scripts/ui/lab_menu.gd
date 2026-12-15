class_name LabMenu
extends GameMenu
## 研究台 (4-3): 調合 (three recipes from materials) and 解析 (monster drops into 技術 experience,
## 30 a day). Separate from the world-history lab: it never touches research slots or times.

var combat: PlayerCombat
var state: BaseState
## The chests' contents when 整った収納 lends them (else null).
var store_fn: Callable
var tab := 0
var _tabs: HBoxContainer
var _info: Label
var _list: VBoxContainer
var _note: Label

func _build() -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(heading("研究台"))
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	_tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_tabs)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_info = label("", 16, DIM_INK)
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_info)
	body.add_child(top)
	body.add_child(rule())
	var sl := scroll_list()
	body.add_child(sl[0])
	_list = sl[1]
	_list.add_theme_constant_override("separation", 8)
	body.add_child(rule())
	_note = label("", 15, DIM_INK)
	body.add_child(_note)

func _store() -> ItemStore:
	return store_fn.call() if store_fn.is_valid() else null

func _have(id: StringName) -> int:
	var s := _store()
	return combat.inv.count(id) + (s.count(id) if s else 0)

func _refresh() -> void:
	clear(_tabs)
	_tabs.add_child(StorageMenu.chip("調合", tab == 0, func(): tab = 0; _refresh()))
	_tabs.add_child(StorageMenu.chip("解析", tab == 1, func(): tab = 1; _refresh()))
	var lab := state.lab_info()
	clear(_list)
	var first: Button = null
	if tab == 0:
		_info.text = "今日の調合の経験 %d / %d" % [lab["crafts"], BaseData.CRAFTS_PER_DAY]
		for i in BaseData.RECIPES.size():
			var r: Dictionary = BaseData.RECIPES[i]
			var ins := []
			for id in r["in"]:
				ins.append("%s %d（%d）" % [ItemDB.get_item(id).name, r["in"][id], _have(id)])
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			var ok := BuildCatalog.has_all(combat.inv, r["in"], _store())
			var nl := label("%s ×%d" % [ItemDB.get_item(r["out"]).name, r["n"]], 19, GOLD if ok else DIM_INK)
			nl.custom_minimum_size = Vector2(190, 0)
			line.add_child(nl)
			var il := label("← " + "＋".join(ins), 16, INK if ok else DIM_INK)
			il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(il)
			var b1 := StorageMenu.chip("1回", false, _craft.bind(i, 1))
			line.add_child(b1)
			line.add_child(StorageMenu.chip("5回", false, _craft.bind(i, 5)))
			_list.add_child(line)
			if first == null:
				first = b1
		_list.add_child(label("（ ）は手持ち%s。作ると技術の経験 +1（1日 %d 回まで）。" % ["と箱の中" if _store() else "", BaseData.CRAFTS_PER_DAY], 14, DIM_INK))
	else:
		_info.text = "今日の解析 %s / %d" % [_num(lab["xp"]), int(BaseData.ANALYZE_PER_DAY)]
		var any := false
		for id in BaseData.ANALYZE_ITEMS:
			var n := combat.inv.count(id)
			if n <= 0:
				continue
			any = true
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			var nl := label("%s ×%d" % [ItemDB.get_item(id).name, n], 19)
			nl.custom_minimum_size = Vector2(240, 0)
			line.add_child(nl)
			var il := label("1個で技術 +%s" % _num(BaseState.analyze_xp(id)), 16, DIM_INK)
			il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(il)
			var b1 := StorageMenu.chip("1個", false, _analyze.bind(id, 1))
			line.add_child(b1)
			line.add_child(StorageMenu.chip("5個", false, _analyze.bind(id, 5)))
			_list.add_child(line)
			if first == null:
				first = b1
		if not any:
			_list.add_child(label("解析できる落とし物を持っていない（魔物の落とし物6種）。", 17, DIM_INK))
		_list.add_child(label("落とし物を調べて、技術の経験にする（売値の4分の1。1日 %d まで）。" % int(BaseData.ANALYZE_PER_DAY), 14, DIM_INK))
	if first:
		first.grab_focus()

static func _num(v: float) -> String:
	return str(snappedf(v, 0.01)).trim_suffix(".0")

func _craft(i: int, times: int) -> void:
	var r: Dictionary = BaseData.RECIPES[i]
	var done := state.craft(i, times, combat.inv, _store())
	_note.text = "%sを %d 個作った" % [ItemDB.get_item(r["out"]).name, done * r["n"]] if done > 0 else "材料が足りない"
	_refresh()

func _analyze(id: StringName, n: int) -> void:
	var g := state.analyze(id, n, combat.inv)
	_note.text = "%sを調べた（技術 +%s）" % [ItemDB.get_item(id).name, _num(g)] if g > 0.0 else "今日はもう十分に調べた（明日また）"
	_refresh()
