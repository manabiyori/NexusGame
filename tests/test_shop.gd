extends TestCase

func test_each_shop_sells_its_own_kind() -> void:
	for id in Shop.stock(&"weapons"):
		assert_eq(ItemDB.get_item(id).kind, &"weapon")
	for id in Shop.stock(&"armor"):
		assert_eq(ItemDB.get_item(id).kind, &"armor")
	for id in Shop.stock(&"goods"):
		assert_eq(ItemDB.get_item(id).kind, &"consumable")
	assert_true(Shop.stock(&"weapons").size() >= 3)

func test_buying_takes_coins_and_gives_the_item() -> void:
	var inv := Inventory.new()
	inv.coins = 200
	assert_eq(Shop.buy(inv, &"iron_sword"), Shop.OK)
	assert_eq(inv.coins, 200 - ItemDB.get_item(&"iron_sword").price)
	assert_eq(inv.count(&"iron_sword"), 1)

func test_cannot_buy_without_enough_coins() -> void:
	var inv := Inventory.new()
	inv.coins = 5
	assert_eq(Shop.buy(inv, &"iron_sword"), Shop.NO_MONEY)
	assert_eq(inv.coins, 5)
	assert_eq(inv.count(&"iron_sword"), 0)

func test_cannot_buy_what_is_not_for_sale() -> void:
	var inv := Inventory.new()
	inv.coins = 9999
	assert_eq(Shop.buy(inv, &"thorn"), Shop.NOT_SOLD)

func test_selling_pays_the_sell_price() -> void:
	var inv := Inventory.new()
	inv.add(&"thorn", 2)
	var before := inv.coins
	assert_eq(Shop.sell(inv, &"thorn"), Shop.OK)
	assert_eq(inv.coins, before + ItemDB.get_item(&"thorn").sell)
	assert_eq(inv.count(&"thorn"), 1)

func test_cannot_sell_what_you_lack() -> void:
	var inv := Inventory.new()
	assert_eq(Shop.sell(inv, &"thorn"), Shop.NONE)

func test_equipped_gear_is_not_in_the_bag_so_cannot_be_sold() -> void:
	var inv := Inventory.new()
	assert_eq(Shop.sell(inv, inv.weapon), Shop.NONE)

func test_inn_heals_for_a_price() -> void:
	var inv := Inventory.new()
	var st := PlayerStats.new()
	st.take(40)
	inv.coins = 100
	assert_eq(Shop.rest(inv, st), Shop.OK)
	assert_eq(st.hp, st.max_hp())
	assert_eq(inv.coins, 100 - Shop.inn_price(st))

func test_inn_price_grows_with_level_and_needs_money() -> void:
	var st := PlayerStats.new()
	var p1 := Shop.inn_price(st)
	st.gain_exp(500)
	assert_true(Shop.inn_price(st) > p1)
	var inv := Inventory.new()
	inv.coins = 0
	st.take(10)
	assert_eq(Shop.rest(inv, st), Shop.NO_MONEY)

func test_discount_lowers_the_price() -> void:
	assert_eq(Shop.price(&"iron_sword", 0.0), 90)
	assert_eq(Shop.price(&"iron_sword", 0.2), 72)
	var inv := Inventory.new()
	inv.coins = 72
	assert_eq(Shop.buy(inv, &"iron_sword", 0.2), Shop.OK)
	assert_eq(inv.coins, 0)

func test_respec_costs_coins() -> void:
	var inv := Inventory.new()
	var st := PlayerStats.new()
	st.level = 10
	var t := SkillTree.new()
	t.learn(&"sw_edge", 10)
	inv.coins = Shop.respec_price(st) - 1
	assert_eq(Shop.respec(inv, st, t), Shop.NO_MONEY)
	inv.coins += 1
	assert_eq(Shop.respec(inv, st, t), Shop.OK)
	assert_eq(inv.coins, 0)
	assert_eq(t.points_available(10), 9)
