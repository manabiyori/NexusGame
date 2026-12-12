class_name Shop
extends RefCounted
## Buying, selling and resting at the inn. Pure rules; the UI lives in ShopMenu.

enum { OK, NO_MONEY, NOT_SOLD, NONE }

const STOCK := {
	&"weapons": [&"iron_sword", &"heartwood_sword", &"storm_crystal_blade"],
	&"armor": [&"leather_vest", &"scale_mail", &"barkplate"],
	&"goods": [&"heal_herb", &"forest_elixir", &"return_feather"],
}

static func stock(shop: StringName) -> Array:
	return STOCK.get(shop, [])

static func buy(inv: Inventory, id: StringName) -> int:
	var it := ItemDB.get_item(id)
	if it == null or it.price <= 0 or not STOCK.values().any(func(l): return id in l):
		return NOT_SOLD
	if inv.coins < it.price:
		return NO_MONEY
	inv.coins -= it.price
	inv.add(id)
	return OK

static func sell(inv: Inventory, id: StringName) -> int:
	if inv.count(id) <= 0:
		return NONE
	inv.remove(id)
	inv.coins += ItemDB.get_item(id).sell
	inv.changed.emit()
	return OK

static func inn_price(st: PlayerStats) -> int:
	return 5 + 3 * (st.level - 1)

static func rest(inv: Inventory, st: PlayerStats) -> int:
	var price := inn_price(st)
	if inv.coins < price:
		return NO_MONEY
	inv.coins -= price
	st.heal(st.max_hp())
	inv.changed.emit()
	return OK
