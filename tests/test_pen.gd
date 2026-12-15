extends TestCase
## 4-3 生物の飼育：なだめる条件と成功率、なつき度、えさ、恵み、小屋、経験、保存。

var _rolls: Array = []

func _state(pens := 1) -> BaseState:
	var s := BaseState.new()
	s.studies = Studies.new()
	s.rand = func(): return _rolls.pop_front() if not _rolls.is_empty() else 0.99
	var huts := []
	for i in pens:
		huts.append(Vector3(i * 10.0, 0, 0))
	s.sync_pens(huts)
	return s

func _inv(moss := 0) -> Inventory:
	var inv := Inventory.new()
	if moss > 0:
		inv.add(&"moss_tuft", moss)
	return inv

# --- taming ----------------------------------------------------------------------------

func test_tame_block_reasons() -> void:
	var ok := {"boss": false, "hp_ratio": 0.4, "have": 2, "free": 1, "sp": &"mossling"}
	assert_eq(BaseData.tame_block(ok), "")
	assert_eq(BaseData.tame_block(ok.merged({"hp_ratio": 0.41}, true)), "もう少し弱らせよう")
	assert_eq(BaseData.tame_block(ok.merged({"have": 1}, true)), "好物が足りない（苔のかたまり×2）")
	assert_eq(BaseData.tame_block(ok.merged({"free": 0}, true)), "飼育小屋に空きがない")
	assert_eq(BaseData.tame_block(ok.merged({"boss": true}, true)), "主はなだめられない")
	assert_eq(BaseData.favorite(&"wisp"), &"wisp_ember")

func test_tame_chance_formula() -> void:
	assert_near(BaseData.tame_chance(0, 1, 0.4), 0.5)
	assert_near(BaseData.tame_chance(1, 1, 0.4), 0.5, 0.001, "★1 adds nothing")
	assert_near(BaseData.tame_chance(2, 1, 0.4), 0.6)
	assert_near(BaseData.tame_chance(3, 1, 0.4), 0.7)
	assert_near(BaseData.tame_chance(0, 3, 0.4), 0.3)
	assert_near(BaseData.tame_chance(0, 1, 0.2), 0.7, 0.001, "HP 20% or less")
	assert_near(BaseData.tame_chance(0, 4, 0.4), 0.2, 0.001, "floor")
	assert_near(BaseData.tame_chance(3, 1, 0.1), 0.9, 0.001, "ceiling")

func test_tame_uses_food_both_ways() -> void:
	var s := _state()
	var inv := _inv(5)
	_rolls = [0.9] # fails (0.9 >= 0.5)
	assert_true(s.try_tame(&"mossling", 1, 0, 0.3, inv).is_empty())
	assert_eq(inv.count(&"moss_tuft"), 3)
	_rolls = [0.1, 0.5] # works, not rare
	var rec := s.try_tame(&"mossling", 2, 0, 0.3, inv)
	assert_eq(inv.count(&"moss_tuft"), 1)
	assert_eq(rec["sp"], &"mossling")
	assert_eq(rec["tier"], 2)
	assert_near(rec["bond"], 10.0)
	assert_eq(rec["rare"], false)
	assert_eq(rec["traits"], {})
	assert_eq(s.pens[0]["creatures"].size(), 1)

func test_rare_roll() -> void:
	var s := _state()
	_rolls = [0.0, 0.05]
	assert_true(s.try_tame(&"mossling", 1, 0, 0.3, _inv(2))["rare"])

func test_first_tame_xp_once_per_species() -> void:
	var s := _state(2)
	s.add_creature(&"mossling", 1)
	assert_near(s.studies.xp[&"biology"], 15.0)
	s.add_creature(&"mossling", 1)
	assert_near(s.studies.xp[&"biology"], 15.0, 0.001, "once")
	s.add_creature(&"thornback", 1)
	assert_near(s.studies.xp[&"biology"], 30.0)
	assert_eq(s.studies.kills, {}, "taming is not a kill (no stars)")

# --- bond, food, pats -----------------------------------------------------------------

func test_first_meal_and_hunger() -> void:
	var s := _state()
	var c := s.add_creature(&"mossling", 1)
	s.add_feed(0, _inv(1), 1)
	s.advance(BaseData.FIRST_MEAL + 1.0)
	assert_near(c["bond"], 20.0, 0.001, "first meal +10")
	assert_eq(s.pens[0]["feed"], 0)
	s.advance(BaseData.MEAL_EVERY)
	assert_near(c["bond"], 12.0, 0.001, "nothing to eat: -8")
	assert_true(not c["fed"])
	s.advance(BaseData.MEAL_RETRY * 3)
	assert_near(c["bond"], 12.0, 0.001, "only once while hungry")

func test_grace_after_taming_with_an_empty_box() -> void:
	# 捕まえた直後にえさ箱が空でも、最初の判定ではなつき度は下がらない。次の 60 秒周期から。
	var s := _state()
	var c := s.add_creature(&"mossling", 1)
	s.advance(BaseData.FIRST_MEAL + 1.0)
	assert_near(c["bond"], BaseData.BOND_START, 0.001, "grace: no drop on the first check")
	s.advance(BaseData.MEAL_RETRY - 5.0)
	assert_near(c["bond"], BaseData.BOND_START, 0.001, "still waiting")
	s.add_feed(0, _inv(1), 1)
	s.advance(10.0)
	assert_near(c["bond"], BaseData.BOND_START + BaseData.BOND_MEAL, 0.001, "eats on the next check")

func test_hungry_after_the_grace() -> void:
	var s := _state()
	var c := s.add_creature(&"mossling", 1)
	s.advance(BaseData.FIRST_MEAL + BaseData.MEAL_RETRY + 1.0)
	assert_near(c["bond"], BaseData.BOND_START + BaseData.BOND_HUNGRY, 0.001, "then hunger counts")

func test_bond_never_below_zero() -> void:
	var s := _state()
	var c := s.add_creature(&"mossling", 1)
	c["bond"] = 3.0
	s.advance(BaseData.FIRST_MEAL + BaseData.MEAL_RETRY + 1.0)
	assert_near(c["bond"], 0.0)

func test_pats() -> void:
	var s := _state()
	var c := s.add_creature(&"mossling", 1)
	assert_near(s.pet(c["id"]), 3.0)
	assert_near(s.pet(c["id"]), -1.0, 0.001, "again too soon")
	for i in 6:
		s.clock += BaseData.PET_GAP
		s.pet(c["id"])
	assert_near(c["bond"], 10.0 + 15.0, 0.001, "+15 a day at most")
	s.clock += BaseData.PET_GAP
	assert_near(s.pet(c["id"]), 0.0, 0.001, "reacts, but no more today")
	s.clock = BaseData.DAY * 2.0
	assert_near(s.pet(c["id"]), 3.0, 0.001, "a new day")

func test_stage_edges() -> void:
	assert_eq(BaseData.stage(29.9), 0)
	assert_eq(BaseData.stage(30.0), 1)
	assert_eq(BaseData.stage(69.9), 1)
	assert_eq(BaseData.stage(70.0), 2)

# --- gifts ------------------------------------------------------------------------------

func _fed_creature(s: BaseState, bond: float, rare := false) -> Dictionary:
	var c := s.add_creature(&"mossling", 1, rare)
	c["bond"] = bond
	c["meal_t"] = 1.0e9 # not hungry during the test
	c["make_t"] = s.clock + (BaseData.MAKE_RARE if rare else BaseData.MAKE_EVERY)
	return c

func test_no_gifts_while_wary() -> void:
	var s := _state()
	_fed_creature(s, 29.0)
	s.advance(BaseData.MAKE_EVERY + 5.0)
	assert_eq(BaseState.stock_total(s.pens[0]), 0)

func test_gift_every_600_s_once_used() -> void:
	var s := _state()
	_fed_creature(s, 30.0)
	s.advance(BaseData.MAKE_EVERY - 5.0)
	assert_eq(BaseState.stock_total(s.pens[0]), 0)
	s.advance(10.0)
	assert_eq(s.pens[0]["stock"], {&"moss_tuft": 1})

func test_rare_makes_faster() -> void:
	var s := _state()
	_fed_creature(s, 30.0, true)
	s.advance(BaseData.MAKE_RARE + 2.0)
	assert_eq(BaseState.stock_total(s.pens[0]), 1)

func test_hunger_stops_gifts_until_fed() -> void:
	var s := _state()
	var c := _fed_creature(s, 40.0)
	c["meal_t"] = s.clock + 1.0
	s.advance(BaseData.MAKE_EVERY + 10.0)
	assert_true(not c["fed"])
	assert_eq(BaseState.stock_total(s.pens[0]), 0, "hungry: nothing")
	s.add_feed(0, _inv(3), 3)
	s.advance(BaseData.MEAL_RETRY)
	assert_true(c["fed"], "eats again within 60 s")
	s.advance(BaseData.MAKE_EVERY)
	assert_eq(BaseState.stock_total(s.pens[0]), 1, "gifts again")

func test_stock_stops_at_ten() -> void:
	var s := _state()
	_fed_creature(s, 50.0)
	s.advance(BaseData.MAKE_EVERY * 14 + 5.0)
	assert_eq(BaseState.stock_total(s.pens[0]), BaseData.STOCK_MAX)

func test_best_friends_may_give_two() -> void:
	var s := _state()
	_fed_creature(s, 80.0)
	_rolls = [0.29]
	s.advance(BaseData.MAKE_EVERY + 1.0)
	assert_eq(BaseState.stock_total(s.pens[0]), 2)
	_rolls = [0.31]
	s.advance(BaseData.MAKE_EVERY)
	assert_eq(BaseState.stock_total(s.pens[0]), 3, "0.31 misses the 30%")

func test_collect_gives_the_gifts() -> void:
	var s := _state()
	s.pens[0]["stock"] = {&"moss_tuft": 4}
	var got: Array = []
	s.harvested.connect(func(sp, n): got.append([sp, n]))
	var inv := _inv()
	assert_eq(s.collect(0, inv), {&"moss_tuft": 4})
	assert_eq(inv.count(&"moss_tuft"), 4)
	assert_eq(got, [[&"mossling", 4]])
	assert_eq(BaseState.stock_total(s.pens[0]), 0)

func test_feed_box_holds_twelve() -> void:
	var s := _state()
	var inv := _inv(20)
	assert_eq(s.add_feed(0, inv, 10), 10)
	assert_eq(s.add_feed(0, inv, 10), 2)
	assert_eq(inv.count(&"moss_tuft"), 8)

func test_first_best_friend_xp() -> void:
	var s := _state()
	var c := s.add_creature(&"mossling", 1)
	var before: float = s.studies.xp[&"biology"]
	c["bond"] = 67.0
	s.pet(c["id"])
	assert_near(s.studies.xp[&"biology"] - before, 25.0)

# --- pens -------------------------------------------------------------------------------

func test_pen_capacity() -> void:
	var s := _state()
	for i in 3:
		assert_true(not s.add_creature(&"mossling", 1).is_empty())
	assert_true(s.add_creature(&"mossling", 1).is_empty(), "full")
	assert_eq(s.free_slots(), 0)
	s.cap_per_pen = 4
	assert_true(not s.add_creature(&"mossling", 1).is_empty(), "大きな設備: 4")

func test_removing_a_pen_moves_its_creatures() -> void:
	var s := _state(2)
	for i in 3:
		s.add_creature(&"mossling", 1)
	assert_eq(s.remove_block(Vector3.ZERO), "", "the other pen has room for 3")
	s.add_creature(&"thornback", 1)
	assert_eq(s.remove_block(Vector3.ZERO), "中の生き物を逃がすか、ほかの小屋に空きを作ろう")
	s.release(s.pens[1]["creatures"][0]["id"])
	s.pens[0]["feed"] = 4
	s.pens[0]["stock"] = {&"moss_tuft": 2}
	var inv := _inv()
	s.remove_pen(Vector3.ZERO, inv)
	assert_eq(s.pens.size(), 1)
	assert_eq(s.pens[0]["creatures"].size(), 3)
	assert_eq(inv.count(&"moss_tuft"), 6, "food and gifts come back")

func test_lost_hut_keeps_creatures_as_strays() -> void:
	var s := _state()
	s.add_creature(&"mossling", 1)
	s.sync_pens([])
	assert_eq(s.strays.size(), 1, "not thrown away")
	s.sync_pens([Vector3(5, 0, 5)])
	assert_eq(s.strays.size(), 0)
	assert_eq(s.pens[0]["creatures"].size(), 1, "moved into the new hut")

func test_observation_xp_capped_per_species() -> void:
	var s := _state()
	var c := s.add_creature(&"mossling", 1)
	var base: float = s.studies.xp[&"biology"]
	assert_near(s.observe(c["id"]), 1.0)
	assert_near(s.observe(c["id"]), 0.0, 0.001, "once a day")
	for d in 40:
		s.clock += BaseData.DAY
		s.observe(c["id"])
	assert_near(s.studies.xp[&"biology"] - base, BaseData.OBSERVE_CAP)

func test_release_is_recorded() -> void:
	var s := _state()
	var c := s.add_creature(&"mossling", 1)
	assert_true(s.release(c["id"]))
	assert_eq(s.all_creatures().size(), 0)
	assert_eq(s.released_log.size(), 1)
	assert_true(not s.release(c["id"]))

# --- the service and saving -------------------------------------------------------------------

func test_pen_service() -> void:
	var s := _state(2)
	var p := PenService.new(s)
	var heard := []
	p.tamed.connect(func(r): heard.append(r["sp"]))
	assert_true(p.add_creature({"sp": "mossling", "tier": 2}))
	s.add_creature(&"mossling", 1)["bond"] = 30.0
	assert_eq(p.count(&"mossling"), 2)
	assert_near(p.avg_bond(&"mossling"), 20.0)
	assert_eq(p.capacity(), 6)
	assert_eq(heard, [&"mossling", &"mossling"])
	assert_true(not p.add_creature({"sp": "nope"}))

func test_round_trip() -> void:
	var s := _state()
	var c := s.add_creature(&"sporelamp", 3, true)
	s.pens[0]["feed"] = 5
	s.advance(10.0)
	c["bond"] = 42.5
	c["traits"] = {"x": "y"}
	s.pens[0]["stock"] = {&"glow_spore": 3}
	s.towers.append("1.0,2.0,3.0")
	var t := BaseState.new()
	t.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_near(t.clock, s.clock)
	assert_eq(t.pens.size(), 1)
	var c2: Dictionary = t.pens[0]["creatures"][0]
	assert_eq(c2["id"], c["id"])
	assert_near(c2["bond"], 42.5)
	assert_eq(c2["sp"], &"sporelamp")
	assert_eq(c2["rare"], true)
	assert_eq(c2["traits"], {"x": "y"})
	assert_eq(t.pens[0]["stock"], {&"glow_spore": 3})
	assert_eq(t.pens[0]["feed"], 4, "one eaten in the 10 s")
	assert_eq(t.next_id, s.next_id)
	assert_eq(t.towers, ["1.0,2.0,3.0"])
	assert_true((t.pens[0]["at"] as Vector3).is_equal_approx(Vector3.ZERO))

func test_broken_values_fixed_or_dropped() -> void:
	var t := BaseState.new()
	t.from_dict({"clock": -5, "pens": [{"at": [0, 0, 0], "feed": 99, "stock": {"moss_tuft": 50, "nope": 2},
		"creatures": [{"id": 1, "sp": "mossling", "bond": 500}, {"id": 2, "sp": "dragon"}, {"id": 1, "sp": "wisp"}, "bad"]},
		{"at": "where", "creatures": [{"id": 7, "sp": "wisp"}]}], "next_id": 0})
	assert_near(t.clock, 0.0)
	assert_eq(t.pens.size(), 1)
	assert_eq(t.pens[0]["feed"], BaseData.FEED_MAX)
	assert_eq(t.pens[0]["stock"], {&"moss_tuft": BaseData.STOCK_MAX})
	assert_eq(t.pens[0]["creatures"].size(), 1, "unknown species and repeated id dropped")
	assert_near(t.pens[0]["creatures"][0]["bond"], 100.0)
	assert_eq(t.strays.size(), 1, "a pen without a place keeps its creature as a stray")
	assert_eq(t.next_id, 8)
	t.from_dict("nonsense")
	assert_eq(t.pens.size(), 0)

# --- 4-4: wild looks and habits come along ----------------------------------------------------

func test_traits_come_into_the_pen() -> void:
	var s := _state()
	var t := {"v": 0.8, "m": 0.6, "reg": 12, "form": "big", "nushi": false, "scale": 1.2}
	var c := s.add_creature(&"mossling", 2, false, t)
	assert_eq(c["traits"]["reg"], 12)
	assert_near(c["bond"], BaseData.BOND_TAME_START, 0.001, "used to people: starts at 25")
	var c2 := s.add_creature(&"mossling", 2, false, {})
	assert_near(c2["bond"], BaseData.BOND_START, 0.001, "old / plain: 10")
	var c3 := s.add_creature(&"thornback", 3, false, {"v": 1.0, "m": 0.0, "reg": 3, "form": "nushi", "nushi": true})
	assert_true(c3["rare"], "a 主 is always a rare one")

func test_big_best_friend_gives_more() -> void:
	var s := _state()
	var c := s.add_creature(&"mossling", 1, false, {"v": 0.8, "m": 0.0, "reg": 12, "form": "big", "nushi": false})
	assert_near(BaseState.extra_chance(c), 0.45, 0.001)
	var c2 := s.add_creature(&"mossling", 1)
	assert_near(BaseState.extra_chance(c2), 0.30, 0.001)

func test_tame_bonus() -> void:
	var s := _state()
	_rolls = [0.55, 0.99]
	var rec := s.try_tame(&"mossling", 1, 0, 0.4, _inv(4), {}, 0.1)
	assert_true(not rec.is_empty(), "0.5 + 0.1 beats a roll of 0.55")
	_rolls = [0.15, 0.99]
	assert_true(not s.try_tame(&"mossling", 4, 0, 0.4, _inv(4), {}, -0.5).is_empty(), "never below 0.2")
