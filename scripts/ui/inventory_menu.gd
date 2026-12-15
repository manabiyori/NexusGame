class_name InventoryMenu
extends GameMenu
## "持ち物" (I): status, equipment, and every carried item. Use healing items, equip gear.

const KIND_ORDER := [&"weapon", &"armor", &"consumable", &"material"]
const KIND_NAME := {&"weapon": "武器", &"armor": "防具", &"consumable": "道具", &"material": "素材"}

var combat: PlayerCombat
## The chests (整った収納, 建築 Lv2: a read-only 「箱の中」 tab, from anywhere).
var store: ItemStore
var _view := 0 ## 0 = the bag, 1 = in the chests
var _tabs: HBoxContainer
var _status: Label
var _equip: Label
var _list: VBoxContainer
var _desc: Label
var _selected: StringName = &""

func _build() -> void:
	close_action = "inventory"
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(heading("持ち物"))
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	_tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_tabs)
	body.add_child(top)
	body.add_child(rule())
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 28)
	body.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 10)
	cols.add_child(left)
	_status = label("", 19)
	left.add_child(_status)
	left.add_child(rule())
	_equip = label("", 18)
	left.add_child(_equip)
	var sl := scroll_list()
	sl[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(sl[0])
	_list = sl[1]
	body.add_child(rule())
	_desc = label("", 17, DIM_INK)
	_desc.custom_minimum_size = Vector2(0, 52)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_desc)
	body.add_child(label("Enter / クリック：使う・装備する　　I / Esc：閉じる", 14, DIM_INK))

func _process(delta: float) -> void:
	super(delta)
	if not visible and combat and Input.is_action_just_pressed("inventory") and not UiState.any_open() \
			and combat.player.input_enabled and not combat.stats.is_dead():
		open()

func _refresh() -> void:
	var s := combat.stats
	var inv := combat.inv
	_status.text = "Lv %d\nHP　%d / %d\n攻撃力　%d\n守備力　%d\n次のレベルまで　%d\n晶貨　%d" % [
		s.level, s.hp, s.max_hp(), combat.attack_power(), combat.defense(),
		PlayerStats.exp_to_next(s.level) - s.xp, inv.coins]
	_equip.text = "装備\n　武器　%s\n　防具　%s" % [ItemDB.get_item(inv.weapon).name, ItemDB.get_item(inv.armor).name]
	clear(_list)
	clear(_tabs)
	var can_see := store != null and combat.studies.unlocked(&"storage_list")
	if not can_see:
		_view = 0
	else:
		_tabs.add_child(StorageMenu.chip("持ち物", _view == 0, func(): _view = 0; _refresh()))
		_tabs.add_child(StorageMenu.chip("箱の中（見るだけ）", _view == 1, func(): _view = 1; _refresh()))
	if _view == 1:
		_chest_list()
		return
	var first: Button = null
	for kind in KIND_ORDER:
		var ids := inv.items.keys().filter(func(i): return ItemDB.get_item(i).kind == kind)
		if ids.is_empty():
			continue
		_list.add_child(label(KIND_NAME[kind], 15, GOLD))
		for id in ids:
			var it := ItemDB.get_item(id)
			var b := row(it.name, "× %d" % inv.count(id), _use.bind(id))
			b.focus_entered.connect(_describe.bind(id))
			b.mouse_entered.connect(_describe.bind(id))
			_list.add_child(b)
			if first == null or id == _selected:
				first = b
	if first:
		first.grab_focus()
	else:
		_desc.text = "何も持っていない。"

## 「箱の中」: what the chests hold, to look at only.
func _chest_list() -> void:
	var first: Button = null
	for kind in KIND_ORDER:
		var ids := store.items.keys().filter(func(i): return ItemDB.get_item(i).kind == kind)
		if ids.is_empty():
			continue
		_list.add_child(label(KIND_NAME[kind], 15, GOLD))
		for id in ids:
			var b := row(ItemDB.get_item(id).name, "× %d" % store.count(id), func(): pass)
			b.focus_entered.connect(func(): _desc.text = ItemDB.get_item(id).desc + "　（箱の中。取り出すのは収納箱で）")
			_list.add_child(b)
			if first == null:
				first = b
	if first:
		first.grab_focus()
	else:
		_desc.text = "箱の中は空っぽ。"

func _describe(id: StringName) -> void:
	_selected = id
	var it := ItemDB.get_item(id)
	var extra := ""
	match it.kind:
		&"weapon":
			extra = "　攻撃力 %d（いまの武器 %d）　→ 装備する" % [it.attack, combat.inv.attack_bonus()]
		&"armor":
			extra = "　守備力 %d（いまの防具 %d）　→ 装備する" % [it.defense, combat.inv.defense_bonus()]
		&"consumable":
			extra = "　→ 使う"
		&"material":
			extra = "　店で売れる（%d 晶貨）。建築にも使う。" % it.sell if it.id in [&"wood", &"stone"] else "　店で売れる（%d 晶貨）。" % it.sell
	_desc.text = it.desc + extra

func _use(id: StringName) -> void:
	var it := ItemDB.get_item(id)
	match it.kind:
		&"weapon", &"armor":
			combat.inv.equip(id)
		&"consumable":
			if it.effect == &"return":
				close()
				combat.use_item(id)
				return
			if not combat.use_item(id):
				_desc.text = "いまは使う必要がない。"
				return
		_:
			return
	_refresh()
