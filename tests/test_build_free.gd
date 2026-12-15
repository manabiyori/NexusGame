extends TestCase
## 4-3 自分だけの拠点：部品の分類・建物セット・自由置き・大きな設備の場所・部品の上限・保存の "a"。

func _flat(_x: float, _z: float) -> float:
	return 10.0

func _slope(x: float, _z: float) -> float:
	return 10.0 + x * 0.5 # 0.5 m per m: 3 m across = 1.5 m

# --- catalog ----------------------------------------------------------------------

func test_categories_cover_every_piece_once() -> void:
	var seen := []
	for c in BuildCatalog.CATEGORIES:
		assert_true(String(c["name"]) != "")
		for t in c["types"]:
			assert_true(BuildCatalog.DATA.has(t), String(t))
			assert_true(not t in seen, "twice: %s" % t)
			seen.append(t)
	assert_eq(seen, BuildCatalog.ORDER, "ORDER is the categories in a row")
	for old in [&"campfire", &"floor", &"wall", &"door_wall", &"window_wall", &"stone_wall", &"roof", &"stairs", &"fence", &"chest", &"bed", &"torch"]:
		assert_true(old in seen, "old piece kept: %s" % old)
	assert_eq(BuildCatalog.CATEGORIES.size(), 4)
	assert_eq(BuildCatalog.category_of(&"pen_hut"), 1)
	assert_eq(BuildCatalog.category_of(&"set_hall"), 3)

func test_new_pieces_need_their_study() -> void:
	var s := Studies.new()
	assert_eq(BuildCatalog.locked_reason(&"pen_hut", s), "飼育の心得の知識が必要（生物学 Lv5）")
	assert_eq(BuildCatalog.locked_reason(&"chest", s), "")
	s.set_level(&"biology", 5)
	assert_eq(BuildCatalog.locked_reason(&"pen_hut", s), "")
	assert_true(BuildCatalog.locked_reason(&"obs_tower", s).contains("探索 Lv5"))
	assert_true(BuildCatalog.locked_reason(&"transfer_stone", s).contains("探索 Lv6"))
	assert_true(BuildCatalog.locked_reason(&"marker_stone", s).contains("探索 Lv6"))
	assert_true(BuildCatalog.locked_reason(&"study_desk", s).contains("技術 Lv6"))

func test_limits_follow_the_studies() -> void:
	var s := Studies.new()
	assert_eq(BuildCatalog.limit(&"pen_hut", s), 3)
	assert_eq(BuildCatalog.limit(&"obs_tower", s), 2)
	assert_eq(BuildCatalog.limit(&"marker_stone", s), 2)
	assert_eq(BuildCatalog.limit(&"transfer_stone", s), 1)
	assert_eq(BuildCatalog.limit(&"study_desk", s), 1)
	assert_eq(BuildCatalog.limit(&"chest", s), -1, "no limit")
	s.set_level(&"tech", 10)
	assert_eq(BuildCatalog.limit(&"obs_tower", s), 3)
	assert_eq(BuildCatalog.limit(&"marker_stone", s), 3)

# --- building sets ------------------------------------------------------------------

func test_hut_set_is_six_pieces_costing_twenty() -> void:
	var parts := BuildGrid.set_parts(&"set_hut", Vector3(4.5, 10.1, 1.5), 0)
	assert_eq(parts.size(), 6)
	var n := {}
	for p in parts:
		n[p["type"]] = n.get(p["type"], 0) + 1
	assert_eq(n, {&"floor": 1, &"wall": 3, &"door_wall": 1, &"roof": 1})
	assert_eq(BuildCatalog.cost(&"set_hut"), {&"wood": 20})
	var door: Dictionary = parts.filter(func(p): return p["type"] == &"door_wall")[0]
	assert_true(door["pos"].is_equal_approx(Vector3(4.5, 10.1, 0.0)), "door at the front (-Z) edge: %s" % door["pos"])
	var roof: Dictionary = parts.filter(func(p): return p["type"] == &"roof")[0]
	assert_near(roof["pos"].y, 10.1 + BuildGrid.CELL)

func test_hall_set_is_sixteen_pieces() -> void:
	var parts := BuildGrid.set_parts(&"set_hall", Vector3(4.5, 10.1, 1.5), 1)
	assert_eq(parts.size(), 16)
	assert_eq(BuildCatalog.cost(&"set_hall"), {&"wood": 53})
	var walls := parts.filter(func(p): return BuildCatalog.kind_of(p["type"]) == &"wall")
	assert_eq(walls.size(), 8)
	var keys := {}
	for w in walls:
		keys["%.1f,%.1f" % [w["pos"].x, w["pos"].z]] = true
	assert_eq(keys.size(), 8, "eight different edges")

func test_set_cost_uses_the_thrift_cut_per_piece() -> void:
	var s := Studies.new()
	s.set_level(&"build", 5)
	# floor 4->3, door 4->3, walls 3, roof 3
	assert_eq(BuildCatalog.cost(&"set_hut", s), {&"wood": 3 + 9 + 3 + 3})

func test_set_is_blocked_if_any_part_is_taken() -> void:
	var c := Vector3(4.5, 10.1, 1.5)
	var parts := BuildGrid.set_parts(&"set_hut", c, 0)
	assert_true(BuildGrid.set_blocked(parts, []) == "")
	var one_wall := [{"type": &"wall", "pos": parts.filter(func(p): return p["type"] == &"wall")[0]["pos"], "rot": 0, "a": 0}]
	assert_eq(BuildGrid.set_blocked(parts, one_wall), "もう置いてある")

# --- free placement -----------------------------------------------------------------

func test_free_snaps_objects_to_quarter_metres() -> void:
	var s := BuildGrid.snap(&"chest", Vector3(1.13, 10, 2.37), Vector3.UP, [], _flat, 0, {"free": true, "a": 5, "lift": 0.5})
	assert_true(s["pos"].is_equal_approx(Vector3(1.25, 10.5, 2.25)), str(s["pos"]))
	assert_eq(s["a"], 5)
	assert_eq(s["rot"], 0, "rot is a / 6")
	var g := BuildGrid.snap(&"chest", Vector3(1.13, 10, 2.37), Vector3.UP, [], _flat, 1)
	assert_true(g["pos"].is_equal_approx(Vector3(1.0, 10.0, 2.5)), "grid: half metres %s" % g["pos"])
	assert_eq(g["a"], 6)

func test_angles_go_round_in_24_steps() -> void:
	var a := 0
	for i in 24:
		a = BuildGrid.next_angle(a, true)
	assert_eq(a, 0)
	assert_eq(BuildGrid.next_angle(3, false), 6, "grid mode turns to the next 90°")
	assert_eq(BuildGrid.next_angle(18, false), 0)

func test_lift_stays_in_range() -> void:
	var h := 0.0
	for i in 30:
		h = BuildGrid.step_lift(h, 1)
	assert_near(h, BuildGrid.LIFT_MAX)
	for i in 30:
		h = BuildGrid.step_lift(h, -1)
	assert_near(h, BuildGrid.LIFT_MIN)
	assert_near(BuildGrid.LIFT_MIN, -0.5)
	assert_near(BuildGrid.LIFT_MAX, 3.0)

func test_free_overlap_is_tighter() -> void:
	var pieces := [{"type": &"chest", "pos": Vector3(4, 10, 4), "rot": 0, "a": 0}]
	assert_true(BuildGrid.occupied(&"chest", Vector3(4.4, 10.4, 4), 0, pieces, true), "0.4 m away, 0.4 m up")
	assert_true(not BuildGrid.occupied(&"chest", Vector3(4.4, 10.6, 4), 0, pieces, true), "stacked 0.6 m up")
	assert_true(BuildGrid.occupied(&"chest", Vector3(4.4, 10.6, 4), 0, pieces, false), "grid mode as before")

func test_floors_walls_roofs_ignore_free_mode() -> void:
	var a := BuildGrid.snap(&"wall", Vector3(4.4, 10, 0.2), Vector3.UP, [], _flat, 0)
	var b := BuildGrid.snap(&"wall", Vector3(4.4, 10, 0.2), Vector3.UP, [], _flat, 0, {"free": true, "a": 5, "lift": 1.0})
	assert_true(a["pos"].is_equal_approx(b["pos"]))
	assert_eq(b["a"], 0)
	var f := BuildGrid.snap(&"floor", Vector3(4.2, 10, 1.1), Vector3.UP, [], _flat, 0, {"free": true, "a": 7, "lift": 2.0})
	assert_true(f["pos"].is_equal_approx(Vector3(4.5, 10.0 + BuildGrid.FLOOR_LIFT, 1.5)))

# --- big devices ------------------------------------------------------------------

func test_pen_hut_keeps_its_ground() -> void:
	var pieces := [{"type": &"pen_hut", "pos": Vector3(0, 10, 0), "rot": 0, "a": 0}]
	assert_true(BuildGrid.occupied(&"chest", Vector3(3.0, 10, 0), 0, pieces), "inside the pen")
	assert_true(not BuildGrid.occupied(&"chest", Vector3(4.5, 10, 0), 0, pieces), "4.5 m outside")
	assert_true(BuildGrid.occupied(&"obs_tower", Vector3(5.0, 10, 0), 0, pieces), "two big things")

func test_small_things_may_stand_on_a_floor() -> void:
	var pieces := [{"type": &"floor", "pos": Vector3(1.5, 10.1, 1.5), "rot": 0, "a": 0}]
	assert_true(not BuildGrid.occupied(&"chest", Vector3(1.5, 10.1, 1.5), 0, pieces))
	assert_true(BuildGrid.occupied(&"pen_hut", Vector3(3.0, 10.1, 1.5), 0, pieces), "a pen hut does not go over a floor")

func test_slope_limit_for_pen_and_tower() -> void:
	assert_true(BuildGrid.slope_ok(&"pen_hut", Vector3(0, 10, 0), _flat))
	assert_true(not BuildGrid.slope_ok(&"pen_hut", Vector3(0, 10, 0), _slope), "6 m across = 3 m drop")
	assert_true(not BuildGrid.slope_ok(&"obs_tower", Vector3(0, 10, 0), _slope), "3 m across = 1.5 m drop")
	assert_true(BuildGrid.slope_ok(&"chest", Vector3(0, 10, 0), _slope), "small things do not care")

# --- saving and the piece limit -----------------------------------------------------

func test_old_pieces_without_angle_load() -> void:
	var back := BuildGrid.from_data([{"t": "bed", "p": [1, 2, 3], "r": 3}])
	assert_eq(back[0]["rot"], 3)
	assert_eq(back[0]["a"], 18)
	var again := BuildGrid.from_data(BuildGrid.to_data(back))
	assert_eq(again[0]["rot"], 3)
	assert_eq(again[0]["a"], 18)

func test_angle_round_trips_and_bad_ones_dropped() -> void:
	var back := BuildGrid.from_data(BuildGrid.to_data([{"type": &"chest", "pos": Vector3(1, 2, 3), "rot": 1, "a": 7}]))
	assert_eq(back[0]["a"], 7)
	assert_eq(back[0]["rot"], 1)
	for bad in [-1, 24, "x"]:
		var b := BuildGrid.from_data([{"t": "chest", "p": [1, 2, 3], "r": 2, "a": bad}])
		assert_eq(b.size(), 1, "the piece stays (%s)" % str(bad))
		assert_eq(b[0]["a"], 12, "a bad angle falls back to rot (%s)" % str(bad))

func test_sets_are_never_loaded_as_pieces() -> void:
	assert_eq(BuildGrid.from_data([{"t": "set_hut", "p": [1, 2, 3], "r": 0}]).size(), 0)

func test_piece_limit() -> void:
	assert_eq(BuildSystem.MAX_PIECES, 400)
	assert_eq(BuildSystem.over_limit(399, 1), false)
	assert_eq(BuildSystem.over_limit(400, 1), true)
	assert_eq(BuildSystem.over_limit(395, 6), true, "a whole set must fit")
	var many := []
	for i in 410:
		many.append({"t": "torch", "p": [i * 2.0, 0, 0], "r": 0})
	assert_eq(BuildGrid.from_data(many).size(), 410, "an old save over the limit still loads")

func test_build_keys_are_n_v_z_c() -> void:
	assert_eq(InputSetup.ACTIONS["build_category"][0], KEY_N)
	assert_eq(InputSetup.ACTIONS["build_free"][0], KEY_V)
	assert_eq(InputSetup.ACTIONS["build_down"][0], KEY_Z)
	assert_eq(InputSetup.ACTIONS["build_up"][0], KEY_C)
