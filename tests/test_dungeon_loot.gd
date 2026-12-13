extends TestCase

func _site(tier: int, big := false) -> Dictionary:
	return {"id": &"t", "tier": tier, "big": big, "seed": 5}

func test_deterministic_and_valid() -> void:
	var a := DungeonLoot.roll(_site(3), true, 77)
	var b := DungeonLoot.roll(_site(3), true, 77)
	assert_eq(str(a), str(b))
	for id in a["items"]:
		assert_true(ItemDB.has(id), String(id))

func test_goal_chest_beats_side_chest_and_scales_with_tier() -> void:
	var side := DungeonLoot.roll(_site(2), false, 1)
	var goal := DungeonLoot.roll(_site(2), true, 1)
	assert_true(goal["coins"] > side["coins"])
	assert_true(DungeonLoot.roll(_site(5), true, 1)["coins"] > goal["coins"])
	assert_true(goal["items"].size() >= 1, "a goal chest always holds something")

func test_powers_round_trip() -> void:
	var p := Powers.new()
	assert_true(not p.has(&"wind_ride"))
	p.grant(&"wind_ride")
	p.grant(&"nonsense")
	var q := Powers.new()
	q.from_dict(p.to_dict())
	assert_true(q.has(&"wind_ride"))
	assert_true(not q.has(&"nonsense"))
	assert_eq(q.count(), 1)
