class_name RealmCraft
extends RefCounted
## The smithy's 「素材で作る」 (9-2): gear made from realm materials and coins, at the village's
## weapon and armour stalls. Shown once the realm has been entered.

## id -> {kind (realm), cost {material: n}, coins, shop}
const RECIPES := {
	&"galefeather_blade": {"kind": &"sky", "cost": {&"gale_feather": 6, &"sky_crystal": 3}, "coins": 350, "shop": &"weapons"},
	&"cloudcotton_cloak": {"kind": &"sky", "cost": {&"cloud_cotton": 10, &"gale_feather": 4}, "coins": 300, "shop": &"armor"},
	&"tidebone_sword": {"kind": &"deep", "cost": {&"thin_fin": 8, &"whorl_shell": 4}, "coins": 500, "shop": &"weapons"},
	&"abyssscale_mail": {"kind": &"deep", "cost": {&"whorl_shell": 6, &"lure_pearl": 3, &"thin_fin": 4}, "coins": 450, "shop": &"armor"},
	&"weaver_needle": {"kind": &"city", "cost": {&"lore_thread": 8, &"old_gear": 5}, "coins": 700, "shop": &"weapons"},
	&"mended_mail": {"kind": &"city", "cost": {&"lore_thread": 8, &"old_gear": 6}, "coins": 650, "shop": &"armor"},
}
const ORDER := [&"galefeather_blade", &"cloudcotton_cloak", &"tidebone_sword", &"abyssscale_mail", &"weaver_needle", &"mended_mail"]
const TECH_XP := 20.0

static func for_shop(shop: StringName) -> Array:
	return ORDER.filter(func(id): return RECIPES[id]["shop"] == shop)

## Why it cannot be made ("" when it can).
static func why_not(id: StringName, inv: Inventory) -> String:
	var r: Dictionary = RECIPES.get(id, {})
	if r.is_empty():
		return "作れない"
	var short: Array[String] = []
	for m in r["cost"]:
		var lack: int = r["cost"][m] - inv.count(m)
		if lack > 0:
			short.append("%s あと%d" % [ItemDB.get_item(m).name, lack])
	if not short.is_empty():
		return "素材が足りない（%s）" % "、".join(short)
	if inv.coins < r["coins"]:
		return "晶貨が足りない"
	return ""

## Uses the materials and coins, puts the gear in the bag. `studies`: tech +20 the first time.
static func make(id: StringName, inv: Inventory, studies: Studies = null) -> bool:
	if why_not(id, inv) != "":
		return false
	var r: Dictionary = RECIPES[id]
	for m in r["cost"]:
		inv.remove(m, r["cost"][m])
	inv.coins -= r["coins"]
	inv.add(id)
	if studies and not id in studies.crafted:
		studies.crafted.append(id)
		studies.add_xp(&"tech", TECH_XP)
	inv.changed.emit()
	return true

static func cost_text(id: StringName) -> String:
	var r: Dictionary = RECIPES[id]
	var parts: Array[String] = []
	for m in r["cost"]:
		parts.append("%s %d" % [ItemDB.get_item(m).name, r["cost"][m]])
	return "、".join(parts) + "・%d 晶貨" % r["coins"]
