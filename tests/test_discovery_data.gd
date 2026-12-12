extends TestCase

func test_data_complete() -> void:
	var svc := LocalDiscoveryService.new("user://unused.json")
	var defs := svc.all_defs()
	assert_eq(defs.size(), 30)
	var ids := {}
	var cats := {}
	for d in defs:
		assert_true(not ids.has(d.id), "duplicate id %s" % d.id)
		ids[d.id] = true
		cats[d.category] = cats.get(d.category, 0) + 1
		assert_true(d.display_name.strip_edges() != "", "name empty %s" % d.id)
		assert_true(d.description.strip_edges() != "", "desc empty %s" % d.id)
		assert_true(d.placement != &"", "placement empty %s" % d.id)
	for c in [&"plant", &"terrain", &"ruin"]:
		assert_true(cats.has(c), "missing category %s" % c)
	svc.free()
