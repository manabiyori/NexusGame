class_name ItemStore
extends RefCounted
## A plain stack of items (the shared contents of every storage chest). 4-3: up to MAX_STACK of
## each kind (any number of kinds). An old save over the cap keeps everything; only adding stops.

signal changed

const MAX_STACK := 999
## Storage screen filters: id -> item kinds.
const FILTERS := {&"all": [], &"material": [&"material"], &"consumable": [&"consumable"], &"gear": [&"weapon", &"armor"]}
const KIND_ORDER := [&"weapon", &"armor", &"consumable", &"material"]
## Kept in the bag by 「素材をしまう」 (used for building).
const KEEP_IN_BAG := [&"wood", &"stone"]

var items := {} ## StringName -> int

func count(id: StringName) -> int:
	return items.get(id, 0)

## How many more of `id` fit.
func room(id: StringName) -> int:
	return maxi(MAX_STACK - count(id), 0)

## Adds as many as fit; returns how many went in.
func add(id: StringName, n := 1) -> int:
	if n <= 0 or not ItemDB.has(id):
		return 0
	var got := mini(n, room(id))
	if got <= 0:
		return 0
	items[id] = count(id) + got
	changed.emit()
	return got

func take(id: StringName, n: int) -> int:
	var got := mini(n, count(id))
	if got <= 0:
		return 0
	items[id] = count(id) - got
	if items[id] <= 0:
		items.erase(id)
	changed.emit()
	return got

func to_dict() -> Dictionary:
	var out := {}
	for id in items:
		out[String(id)] = items[id]
	return out

func from_dict(d: Variant) -> void:
	items = {}
	if d is Dictionary:
		for k in d:
			var n = d[k]
			if ItemDB.has(StringName(k)) and (n is int or n is float) and n > 0:
				items[StringName(k)] = int(n)
	changed.emit()

## The ids of `stock` (id -> n) passing `filter` (FILTERS key), ordered by `order`:
## &"kind" (weapons, armour, medicine, materials, as in the item list), &"name" or &"count".
static func list(stock: Dictionary, filter: StringName, order: StringName) -> Array:
	var kinds: Array = FILTERS.get(filter, [])
	var all := ItemDB.ids()
	var out := stock.keys().filter(func(id): return stock[id] > 0 and (kinds.is_empty() or ItemDB.get_item(id).kind in kinds))
	match order:
		&"name":
			out.sort_custom(func(a, b): return ItemDB.get_item(a).name < ItemDB.get_item(b).name)
		&"count":
			out.sort_custom(func(a, b): return stock[a] > stock[b] or (stock[a] == stock[b] and all.find(a) < all.find(b)))
		_:
			out.sort_custom(func(a, b):
				var ka := KIND_ORDER.find(ItemDB.get_item(a).kind)
				var kb := KIND_ORDER.find(ItemDB.get_item(b).kind)
				return ka < kb or (ka == kb and all.find(a) < all.find(b)))
	return out

## How many one press moves: mode 0 = 1, 1 = 10, 2 = all (never more than there is).
static func move_amount(have: int, mode: int) -> int:
	match mode:
		0:
			return mini(1, have)
		1:
			return mini(10, have)
	return have

## 「素材をしまう」: every material but wood and stone from the bag into the chests. Returns how many moved.
static func put_away_materials(inv: Inventory, store: ItemStore) -> int:
	var moved := 0
	for id in inv.items.keys():
		if ItemDB.get_item(id).kind != &"material" or id in KEEP_IN_BAG:
			continue
		var n := store.add(id, inv.count(id))
		if n > 0:
			inv.remove(id, n)
			moved += n
	return moved
