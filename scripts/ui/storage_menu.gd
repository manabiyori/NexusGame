class_name StorageMenu
extends GameMenu
## The storage chest: move whole stacks between the bag and the (shared) chest.

var combat: PlayerCombat
var store: ItemStore
var _bag: VBoxContainer
var _chest: VBoxContainer

func _build() -> void:
	body.add_child(heading("収納箱"))
	body.add_child(label("左の持ち物を選ぶと箱へ、右の箱の中身を選ぶと持ち物へ移す（ひと山ずつ）。装備中の物は移せない。", 16, DIM_INK))
	body.add_child(rule())
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	for side in 2:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(v)
		v.add_child(label("持ち物" if side == 0 else "箱の中", 18, GOLD))
		var sl := scroll_list()
		v.add_child(sl[0])
		if side == 0:
			_bag = sl[1]
		else:
			_chest = sl[1]
	body.add_child(label("Esc：閉じる", 14, DIM_INK))

func _refresh() -> void:
	clear(_bag)
	clear(_chest)
	var first: Button = null
	for id in combat.inv.items:
		var b := row(ItemDB.get_item(id).name, "× %d" % combat.inv.count(id), _deposit.bind(id))
		_bag.add_child(b)
		if first == null:
			first = b
	for id in store.items:
		var b := row(ItemDB.get_item(id).name, "× %d" % store.count(id), _withdraw.bind(id))
		_chest.add_child(b)
		if first == null:
			first = b
	if combat.inv.items.is_empty():
		_bag.add_child(label("（なし）", 16, DIM_INK))
	if store.items.is_empty():
		_chest.add_child(label("（空っぽ）", 16, DIM_INK))
	if first:
		first.grab_focus()

func _deposit(id: StringName) -> void:
	var n := combat.inv.count(id)
	if combat.inv.remove(id, n):
		store.add(id, n)
	_refresh()

func _withdraw(id: StringName) -> void:
	combat.inv.add(id, store.take(id, store.count(id)))
	_refresh()
