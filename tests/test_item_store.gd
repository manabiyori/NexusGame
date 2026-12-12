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
