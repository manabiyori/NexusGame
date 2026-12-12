extends TestCase

func test_starts_with_starter_gear() -> void:
	var inv := Inventory.new()
	assert_eq(inv.weapon, &"branch_blade")
	assert_eq(inv.armor, &"traveler_coat")
	assert_eq(inv.coins, 30)
	assert_eq(inv.count(&"heal_herb"), 3)

func test_add_and_remove_items() -> void:
	var inv := Inventory.new()
	inv.add(&"wood", 5)
	assert_eq(inv.count(&"wood"), 5)
	assert_true(inv.remove(&"wood", 3))
	assert_eq(inv.count(&"wood"), 2)
	assert_true(not inv.remove(&"wood", 3), "cannot remove more than held")
	assert_eq(inv.count(&"wood"), 2)
	assert_true(inv.remove(&"wood", 2))
	assert_true(not inv.items.has(&"wood"), "empty stacks disappear")

func test_equipping_swaps_with_the_bag() -> void:
	var inv := Inventory.new()
	inv.add(&"iron_sword")
	assert_true(inv.equip(&"iron_sword"))
	assert_eq(inv.weapon, &"iron_sword")
	assert_eq(inv.count(&"iron_sword"), 0)
	assert_eq(inv.count(&"branch_blade"), 1, "old weapon goes into the bag")
	assert_true(not inv.equip(&"scale_mail"), "cannot equip what you do not have")

func test_equipment_bonuses() -> void:
	var inv := Inventory.new()
	assert_eq(inv.attack_bonus(), ItemDB.get_item(&"branch_blade").attack)
	assert_eq(inv.defense_bonus(), ItemDB.get_item(&"traveler_coat").defense)

func test_inventory_round_trip_and_bad_ids_dropped() -> void:
	var inv := Inventory.new()
	inv.add(&"stone", 7)
	inv.coins = 123
	var d := inv.to_dict()
	d["items"]["no_such_item"] = 4
	var other := Inventory.new()
	other.from_dict(d)
	assert_eq(other.coins, 123)
	assert_eq(other.count(&"stone"), 7)
	assert_true(not other.items.has(&"no_such_item"))

func test_every_item_has_a_name_and_kind() -> void:
	for id in ItemDB.ids():
		var it := ItemDB.get_item(id)
		assert_true(it.name != "", "%s name" % id)
		assert_true(it.kind in [&"weapon", &"armor", &"consumable", &"material"], "%s kind" % id)
