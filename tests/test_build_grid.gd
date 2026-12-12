extends TestCase

func _flat(_x: float, _z: float) -> float:
	return 10.0

func test_floor_snaps_to_cell_center_on_the_ground() -> void:
	var s := BuildGrid.snap(&"floor", Vector3(4.2, 10, 1.1), Vector3.UP, [], _flat, 0)
	assert_true(s["pos"].is_equal_approx(Vector3(4.5, 10.0 + BuildGrid.FLOOR_LIFT, 1.5)), str(s["pos"]))

func test_new_floor_matches_a_neighbor_floor_height() -> void:
	var pieces := [{"type": &"floor", "pos": Vector3(1.5, 11.0, 1.5), "rot": 0}]
	var s := BuildGrid.snap(&"floor", Vector3(4.2, 10, 1.1), Vector3.UP, pieces, _flat, 0)
	assert_near(s["pos"].y, 11.0, 0.001)

func test_wall_goes_on_the_nearest_cell_edge() -> void:
	var s := BuildGrid.snap(&"wall", Vector3(4.4, 10, 0.2), Vector3.UP, [], _flat, 0)
	assert_true(s["pos"].is_equal_approx(Vector3(4.5, s["pos"].y, 0.0)), "north edge of cell (1,0)")
	assert_eq(s["rot"], 0)
	var e := BuildGrid.snap(&"wall", Vector3(5.8, 10, 1.4), Vector3.UP, [], _flat, 0)
	assert_true(e["pos"].is_equal_approx(Vector3(6.0, e["pos"].y, 1.5)), "east edge")
	assert_eq(e["rot"], 1)

func test_wall_stands_on_the_floor_of_its_cell() -> void:
	var pieces := [{"type": &"floor", "pos": Vector3(4.5, 12.0, 1.5), "rot": 0}]
	var s := BuildGrid.snap(&"wall", Vector3(4.4, 12, 0.2), Vector3.UP, pieces, _flat, 0)
	assert_near(s["pos"].y, 12.0, 0.001)

func test_roof_sits_on_top_of_walls() -> void:
	var pieces := [{"type": &"floor", "pos": Vector3(4.5, 12.0, 1.5), "rot": 0}]
	var s := BuildGrid.snap(&"roof", Vector3(4.4, 12, 1.2), Vector3.UP, pieces, _flat, 2)
	assert_near(s["pos"].y, 12.0 + BuildGrid.CELL, 0.001)
	assert_eq(s["rot"], 2)

func test_aiming_at_the_top_of_a_wall_builds_the_next_storey() -> void:
	var pieces := [{"type": &"wall", "pos": Vector3(4.5, 12.0, 0.0), "rot": 0}]
	var s := BuildGrid.snap(&"floor", Vector3(4.5, 15.0, 0.05), Vector3.UP, pieces, _flat, 0)
	assert_near(s["pos"].y, 15.0, 0.001)

func test_cannot_place_two_pieces_in_the_same_slot() -> void:
	var pieces := [{"type": &"wall", "pos": Vector3(4.5, 12.0, 0.0), "rot": 0}]
	assert_true(BuildGrid.occupied(&"door_wall", Vector3(4.5, 12.0, 0.0), 0, pieces))
	assert_true(not BuildGrid.occupied(&"floor", Vector3(4.5, 12.0, 1.5), 0, pieces), "floor and wall share fine")

func test_objects_keep_a_little_distance() -> void:
	var pieces := [{"type": &"chest", "pos": Vector3(4, 10, 4), "rot": 0}]
	assert_true(BuildGrid.occupied(&"bed", Vector3(4.3, 10, 4.2), 0, pieces))
	assert_true(not BuildGrid.occupied(&"bed", Vector3(6.5, 10, 4), 0, pieces))

func test_costs_are_paid_and_refunded() -> void:
	var inv := Inventory.new()
	inv.add(&"wood", 10)
	assert_true(BuildCatalog.can_afford(inv, &"floor"))
	BuildCatalog.pay(inv, &"floor")
	assert_eq(inv.count(&"wood"), 10 - BuildCatalog.cost(&"floor")[&"wood"])
	BuildCatalog.refund(inv, &"floor")
	assert_eq(inv.count(&"wood"), 10)
	assert_true(not BuildCatalog.can_afford(Inventory.new(), &"campfire"))

func test_every_piece_has_a_name_and_cost() -> void:
	for t in BuildCatalog.ORDER:
		assert_true(BuildCatalog.name_of(t) != "", String(t))
		assert_true(not BuildCatalog.cost(t).is_empty(), String(t))
		for id in BuildCatalog.cost(t):
			assert_true(ItemDB.has(id), "%s cost item %s" % [t, id])

func test_pieces_round_trip_and_bad_entries_dropped() -> void:
	var pieces := [{"type": &"floor", "pos": Vector3(1.5, 2, 3.5), "rot": 1}]
	var data := BuildGrid.to_data(pieces)
	data.append({"t": "nope", "p": [0, 0, 0], "r": 0})
	data.append({"t": "wall", "p": "bad", "r": 0})
	var back := BuildGrid.from_data(data)
	assert_eq(back.size(), 1)
	assert_eq(back[0]["type"], &"floor")
	assert_true(back[0]["pos"].is_equal_approx(Vector3(1.5, 2, 3.5)))
	assert_eq(back[0]["rot"], 1)
