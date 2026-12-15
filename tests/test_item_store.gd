extends TestCase

func test_store_add_take_and_round_trip() -> void:
	var s := ItemStore.new()
	s.add(&"wood", 5)
	assert_eq(s.take(&"wood", 3), 3)
	assert_eq(s.take(&"wood", 9), 2, "takes only what is there")
	assert_true(not s.items.has(&"wood"))
	s.add(&"stone", 4)
	var t := ItemStore.new()
	t.from_dict(s.to_dict())
	assert_eq(t.count(&"stone"), 4)
	t.from_dict({"bogus": 3, "stone": "x"})
	assert_true(t.items.is_empty())

# --- 4-3: the chests hold up to 999 of a kind (no limit on kinds) -----------------------

func test_store_caps_each_kind_at_999() -> void:
	var s := ItemStore.new()
	assert_eq(s.add(&"wood", 990), 990)
	assert_eq(s.add(&"wood", 20), 9, "only what fits")
	assert_eq(s.count(&"wood"), ItemStore.MAX_STACK)
	assert_eq(s.add(&"wood", 1), 0)
	assert_eq(s.room(&"wood"), 0)
	for id in ItemDB.ids():
		s.add(id, 1)
	assert_eq(s.items.size(), ItemDB.ids().size(), "every kind fits")

func test_store_loads_over_the_cap() -> void:
	var s := ItemStore.new()
	s.from_dict({"stone": 1500})
	assert_eq(s.count(&"stone"), 1500, "an old save keeps everything")
	assert_eq(s.add(&"stone", 5), 0)
	assert_eq(s.take(&"stone", 600), 600)

func test_store_lists_by_filter_and_order() -> void:
	var s := ItemStore.new()
	s.add(&"wood", 5)
	s.add(&"heal_herb", 2)
	s.add(&"iron_sword", 1)
	s.add(&"thorn", 9)
	assert_eq(ItemStore.list(s.items, &"material", &"kind"), [&"thorn", &"wood"])
	assert_eq(ItemStore.list(s.items, &"consumable", &"kind"), [&"heal_herb"])
	assert_eq(ItemStore.list(s.items, &"gear", &"kind"), [&"iron_sword"])
	assert_eq(ItemStore.list(s.items, &"all", &"count")[0], &"thorn", "most first")
	assert_eq(ItemStore.list(s.items, &"all", &"kind").size(), 4)

func test_move_amounts() -> void:
	assert_eq(ItemStore.move_amount(37, 0), 1)
	assert_eq(ItemStore.move_amount(37, 1), 10)
	assert_eq(ItemStore.move_amount(7, 1), 7)
	assert_eq(ItemStore.move_amount(37, 2), 37)

func test_put_away_materials_keeps_wood_and_stone() -> void:
	var inv := Inventory.new()
	inv.add(&"wood", 10)
	inv.add(&"stone", 4)
	inv.add(&"thorn", 3)
	inv.add(&"glow_spore", 2)
	var s := ItemStore.new()
	assert_eq(ItemStore.put_away_materials(inv, s), 5)
	assert_eq(inv.count(&"wood"), 10)
	assert_eq(inv.count(&"stone"), 4)
	assert_eq(inv.count(&"thorn"), 0)
	assert_eq(s.count(&"glow_spore"), 2)
	assert_eq(inv.count(&"heal_herb"), 3, "medicine stays")

func test_materials_from_the_chest() -> void:
	var inv := Inventory.new()
	inv.add(&"wood", 3)
	var s := ItemStore.new()
	s.add(&"wood", 10)
	assert_true(not BuildCatalog.can_afford(inv, &"chest"), "the bag alone is not enough")
	assert_true(BuildCatalog.can_afford(inv, &"chest", null, s))
	BuildCatalog.pay(inv, &"chest", null, s)
	assert_eq(inv.count(&"wood"), 0, "the bag first")
	assert_eq(s.count(&"wood"), 7)
	assert_eq(BuildCatalog.missing(inv, {&"wood": 4, &"stone": 2}, s), {&"stone": 2})
