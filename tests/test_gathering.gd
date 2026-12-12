extends TestCase

func _g() -> Gathering:
	var g := Gathering.new()
	g.setup(PackedVector3Array([Vector3(10, 0, 0), Vector3(-30, 0, 0)]), PackedVector3Array([Vector3(0, 0, 20)]))
	return g

func test_hitting_a_tree_in_front_gives_wood() -> void:
	var g := _g()
	var r := g.hit(Vector3(8, 0, 0), Vector3(1, 0, 0), 0.0)
	assert_eq(r["item"], &"wood")
	assert_true(r["count"] >= 1)

func test_nothing_when_out_of_reach_or_behind() -> void:
	var g := _g()
	assert_true(g.hit(Vector3(0, 0, 0), Vector3(1, 0, 0), 0.0).is_empty(), "too far")
	assert_true(g.hit(Vector3(12, 0, 0), Vector3(1, 0, 0), 0.0).is_empty(), "tree is behind")

func test_rocks_give_stone() -> void:
	var g := _g()
	assert_eq(g.hit(Vector3(0, 0, 18), Vector3(0, 0, 1), 0.0)["item"], &"stone")

func test_a_node_runs_out_then_grows_back() -> void:
	var g := _g()
	for i in Gathering.YIELDS:
		assert_true(not g.hit(Vector3(8, 0, 0), Vector3(1, 0, 0), 1.0).is_empty())
	var empty := g.hit(Vector3(8, 0, 0), Vector3(1, 0, 0), 2.0)
	assert_eq(empty.get("depleted"), true, "depleted")
	assert_true(not g.hit(Vector3(8, 0, 0), Vector3(1, 0, 0), 2.0 + Gathering.REGROW_SEC).has("depleted"), "grown back")

