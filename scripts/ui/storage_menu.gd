class_name StorageMenu
extends GameMenu
## The storage chest (4-3): pick a group, how many to move (1 / 10 / all) and the order, then
## click an item on the left to put it in the chests or on the right to take it out.
## 「素材をしまう」 puts every material but wood and stone away. Equipped gear never shows here.

const FILTER_NAMES := [[&"all", "すべて"], [&"material", "素材"], [&"consumable", "薬・消耗品"], [&"gear", "装備"]]
const ORDER_NAMES := [[&"kind", "種類順"], [&"name", "名前順"], [&"count", "多い順"]]
const AMOUNT_NAMES := ["1個", "10個", "すべて"]

var combat: PlayerCombat
var store: ItemStore
var filter: StringName = &"all"
var order: StringName = &"kind"
var amount := 2 ## 0 = 1, 1 = 10, 2 = all (back to all when closed)
var _bag: VBoxContainer
var _chest: VBoxContainer
var _filters: HBoxContainer
var _orders: HBoxContainer
var _amounts: HBoxContainer
var _cap: Label
var _note: Label
var _focus_id: StringName = &""
var _focus_side := 0

func _build() -> void:
	var top := HBoxContainer.new()
	top.add_child(heading("収納箱"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_cap = label("", 16, DIM_INK)
	_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_cap)
	body.add_child(top)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	_filters = HBoxContainer.new()
	_filters.add_theme_constant_override("separation", 6)
	r1.add_child(_filters)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(sp2)
	r1.add_child(label("並び", 15, DIM_INK))
	_orders = HBoxContainer.new()
	_orders.add_theme_constant_override("separation", 6)
	r1.add_child(_orders)
	body.add_child(r1)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	r2.add_child(label("移す数", 15, DIM_INK))
	_amounts = HBoxContainer.new()
	_amounts.add_theme_constant_override("separation", 6)
	r2.add_child(_amounts)
	var sp3 := Control.new()
	sp3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(sp3)
	r2.add_child(chip("素材をしまう（木材・石は残す）", false, _put_away))
	body.add_child(r2)
	body.add_child(rule())
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	for side in 2:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(v)
		v.add_child(label("持ち物 → 箱へ" if side == 0 else "箱の中 → 持ち物へ", 18, GOLD))
		var sl := scroll_list()
		v.add_child(sl[0])
		if side == 0:
			_bag = sl[1]
		else:
			_chest = sl[1]
	_note = label("", 15, DIM_INK)
	body.add_child(_note)

## A small toggle button (gold when on).
static func chip(text: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.1, 0.08, 0.05) if on else INK)
	b.add_theme_color_override("font_hover_color", Color(0.1, 0.08, 0.05) if on else GOLD)
	b.add_theme_color_override("font_focus_color", Color(0.1, 0.08, 0.05) if on else GOLD)
	var n := StyleBoxFlat.new()
	n.bg_color = GOLD if on else Color(1, 1, 1, 0.05)
	n.border_color = Color(GOLD, 0.6)
	n.set_border_width_all(1)
	n.set_corner_radius_all(4)
	n.content_margin_left = 10
	n.content_margin_right = 10
	n.content_margin_top = 3
	n.content_margin_bottom = 3
	var f := n.duplicate() as StyleBoxFlat
	f.border_color = GOLD
	f.set_border_width_all(2)
	for st in ["normal", "pressed"]:
		b.add_theme_stylebox_override(st, n)
	for st in ["hover", "focus"]:
		b.add_theme_stylebox_override(st, f)
	b.pressed.connect(cb)
	return b

func close() -> void:
	amount = 2
	_note.text = ""
	super()

func _refresh() -> void:
	clear(_filters)
	for f in FILTER_NAMES:
		_filters.add_child(chip(f[1], filter == f[0], _set_filter.bind(f[0])))
	clear(_orders)
	for o in ORDER_NAMES:
		_orders.add_child(chip(o[1], order == o[0], _set_order.bind(o[0])))
	clear(_amounts)
	for i in AMOUNT_NAMES.size():
		_amounts.add_child(chip(AMOUNT_NAMES[i], amount == i, _set_amount.bind(i)))
	_cap.text = "しまっている種類 %d　（1種類 %d個まで）" % [store.items.size(), ItemStore.MAX_STACK]
	clear(_bag)
	clear(_chest)
	var first: Button = null
	var want: Button = null
	for side in 2:
		var stock: Dictionary = combat.inv.items if side == 0 else store.items
		var list := _bag if side == 0 else _chest
		var ids := ItemStore.list(stock, filter, order)
		for id in ids:
			var full := side == 0 and store.room(id) <= 0
			var b := row(ItemDB.get_item(id).name, ("× %d" % stock[id]) + ("（箱がいっぱい）" if full else ""),
				(_deposit if side == 0 else _withdraw).bind(id), full)
			list.add_child(b)
			if first == null:
				first = b
			if id == _focus_id and side == _focus_side:
				want = b
		if ids.is_empty():
			list.add_child(label("（なし）" if side == 0 else "（空っぽ）", 16, DIM_INK))
	if want:
		want.grab_focus()
	elif first:
		first.grab_focus()

func _set_filter(f: StringName) -> void:
	filter = f
	_refresh()

func _set_order(o: StringName) -> void:
	order = o
	_refresh()

func _set_amount(i: int) -> void:
	amount = i
	_refresh()

func _deposit(id: StringName) -> void:
	var n := ItemStore.move_amount(combat.inv.count(id), amount)
	var got := store.add(id, n)
	if got > 0:
		combat.inv.remove(id, got)
		_note.text = "%s を %d 個しまった" % [ItemDB.get_item(id).name, got]
	else:
		_note.text = "%sはもう入らない（1種類 %d個まで）" % [ItemDB.get_item(id).name, ItemStore.MAX_STACK]
	_focus_id = id
	_focus_side = 0
	_refresh()

func _withdraw(id: StringName) -> void:
	var n := store.take(id, ItemStore.move_amount(store.count(id), amount))
	combat.inv.add(id, n)
	_note.text = "%s を %d 個取り出した" % [ItemDB.get_item(id).name, n]
	_focus_id = id
	_focus_side = 1
	_refresh()

func _put_away() -> void:
	var n := ItemStore.put_away_materials(combat.inv, store)
	_note.text = "素材を %d 個しまった（木材・石は手元に残した）" % n if n > 0 else "しまう素材がない"
	_refresh()
