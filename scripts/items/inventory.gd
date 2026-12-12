class_name Inventory
extends RefCounted
## Coins, carried items and the two equipment slots.

signal changed

const START_COINS := 30

var coins := START_COINS
var items := {} ## StringName -> int
var weapon: StringName = &"branch_blade"
var armor: StringName = &"traveler_coat"

func _init() -> void:
	items[&"heal_herb"] = 3

func count(id: StringName) -> int:
	return items.get(id, 0)

func add(id: StringName, n := 1) -> void:
	if n <= 0 or not ItemDB.has(id):
		return
	items[id] = count(id) + n
	changed.emit()

func remove(id: StringName, n := 1) -> bool:
	if count(id) < n:
		return false
	items[id] = count(id) - n
	if items[id] <= 0:
		items.erase(id)
	changed.emit()
	return true

## Moves an item from the bag into its slot; the old one goes back into the bag.
func equip(id: StringName) -> bool:
	var it := ItemDB.get_item(id)
	if it == null or count(id) <= 0 or not (it.kind in [&"weapon", &"armor"]):
		return false
	remove(id)
	if it.kind == &"weapon":
		add(weapon)
		weapon = id
	else:
		add(armor)
		armor = id
	changed.emit()
	return true

func attack_bonus() -> int:
	return ItemDB.get_item(weapon).attack

func defense_bonus() -> int:
	return ItemDB.get_item(armor).defense

func to_dict() -> Dictionary:
	var out := {}
	for id in items:
		out[String(id)] = items[id]
	return {"coins": coins, "items": out, "weapon": String(weapon), "armor": String(armor)}

func from_dict(d: Dictionary) -> void:
	var c = d.get("coins")
	if (c is int or c is float) and c >= 0:
		coins = int(c)
	var its = d.get("items")
	if its is Dictionary:
		items = {}
		for k in its:
			var n = its[k]
			if ItemDB.has(StringName(k)) and (n is int or n is float) and n > 0:
				items[StringName(k)] = int(n)
	var w = d.get("weapon")
	if w is String and ItemDB.has(StringName(w)) and ItemDB.get_item(StringName(w)).kind == &"weapon":
		weapon = StringName(w)
	var a = d.get("armor")
	if a is String and ItemDB.has(StringName(a)) and ItemDB.get_item(StringName(a)).kind == &"armor":
		armor = StringName(a)
	changed.emit()
