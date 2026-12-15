extends TestCase
## 4-3 探索設備：解放、置ける場所、観測塔、転送、研究台。

func _flat(_x: float, _z: float) -> float:
	return 10.0

func _ctx(extra := {}) -> Dictionary:
	return {"base": Vector3(0, 10, 0), "base_r": 32.0, "pieces": [], "player_y": 10.0, "height_fn": _flat}.merged(extra, true)

# --- where devices may stand --------------------------------------------------------------

func test_pen_hut_inside_the_ward() -> void:
	assert_eq(BuildSystem.device_reason(&"pen_hut", Vector3(27, 10, 0), _ctx()), "")
	assert_eq(BuildSystem.device_reason(&"pen_hut", Vector3(29, 10, 0), _ctx()), "拠点の魔物よけの内側（端から 4m 以上中）に置く")
	assert_eq(BuildSystem.device_reason(&"pen_hut", Vector3(5, 10, 0), _ctx({"base": Vector3.INF})), "先に拠点の焚き火を置く")
	assert_eq(BuildSystem.device_reason(&"study_desk", Vector3(31, 10, 0), _ctx()), "")
	assert_eq(BuildSystem.device_reason(&"transfer_stone", Vector3(33, 10, 0), _ctx()), "拠点の魔物よけの内側に置く")

func test_tower_and_marker_anywhere_but_water() -> void:
	assert_eq(BuildSystem.device_reason(&"obs_tower", Vector3(300, 10, 0), _ctx({"base": Vector3.INF})), "")
	assert_eq(BuildSystem.device_reason(&"obs_tower", Vector3(300, TerrainGen.WATER_LEVEL - 1.0, 0), _ctx({"player_y": TerrainGen.WATER_LEVEL - 1.0})), "水の中には置けない")

func test_marker_needs_distance_and_no_climb() -> void:
	var stone := [{"type": &"transfer_stone", "pos": Vector3(0, 10, 0), "rot": 0, "a": 0}]
	assert_eq(BuildSystem.device_reason(&"marker_stone", Vector3(59, 10, 0), _ctx({"pieces": stone})), "転送石から 60m 以上離す")
	assert_eq(BuildSystem.device_reason(&"marker_stone", Vector3(61, 10, 0), _ctx({"pieces": stone})), "")
	assert_eq(BuildSystem.device_reason(&"marker_stone", Vector3(61, 12.6, 0), _ctx({"pieces": stone})), "足元との高さの差が大きすぎる")

func test_steep_ground() -> void:
	var steep := func(x: float, _z: float) -> float: return 10.0 + x
	assert_eq(BuildSystem.device_reason(&"obs_tower", Vector3(300, 10, 0), _ctx({"height_fn": steep})), "傾きが大きすぎる")

func test_marker_letters() -> void:
	assert_eq(BaseData.marker_letter([]), "A")
	assert_eq(BaseData.marker_letter(["A", "C"]), "B")
	assert_eq(BaseData.marker_letter(["A", "B", "C"]), "")

# --- the observation tower -------------------------------------------------------------------

func test_first_climb_once_per_tower() -> void:
	var s := BaseState.new()
	assert_true(s.first_climb(Vector3(1, 2, 3)))
	assert_true(not s.first_climb(Vector3(1, 2, 3)))
	assert_true(s.first_climb(Vector3(50, 2, 3)), "another tower")

func test_tower_marks_while_it_stands() -> void:
	var targets := [{"pos": Vector3(100, 0, 0)}, {"pos": Vector3(170, 0, 0)}, {"pos": Vector3(0, 0, 210)}]
	var towers := [Vector3.ZERO]
	assert_eq(BaseDevices.in_tower_range(targets, towers, 160.0).size(), 1)
	assert_eq(BaseDevices.in_tower_range(targets, towers, 220.0).size(), 3, "大きな設備: 220 m")
	assert_eq(BaseDevices.in_tower_range(targets, [], 220.0).size(), 0, "no tower, no marks")

# --- transfer ---------------------------------------------------------------------------

func test_transfer_blocks() -> void:
	var ok := {"in_dungeon": false, "monster_near": false, "cool": 0.0, "busy": false}
	assert_eq(BaseData.transfer_block(ok), "")
	assert_eq(BaseData.transfer_block(ok.merged({"monster_near": true}, true)), "魔物が近い。離れてから")
	assert_eq(BaseData.transfer_block(ok.merged({"in_dungeon": true}, true)), "ダンジョンの中では使えない")
	assert_eq(BaseData.transfer_block(ok.merged({"cool": 12.2}, true)), "まだ使えない（あと 13 秒）")

func test_transfer_cooldown_runs_down() -> void:
	var s := BaseState.new()
	s.xfer_cool = BaseData.XFER_COOL
	s.advance(19.0)
	assert_near(s.xfer_cool, 1.0)
	s.advance(5.0)
	assert_near(s.xfer_cool, 0.0)

func test_monster_near() -> void:
	assert_true(BaseDevices.monster_near(Vector3.ZERO, [Vector3(11, 0, 0)]))
	assert_true(not BaseDevices.monster_near(Vector3.ZERO, [Vector3(13, 0, 0)]))

func test_marker_without_stone_cannot_return() -> void:
	assert_eq(BaseDevices.return_block(false), "戻る先の転送石がない")
	assert_eq(BaseDevices.return_block(true), "")

# --- the research desk ---------------------------------------------------------------------

func test_craft_uses_materials_and_gives_xp() -> void:
	var s := BaseState.new()
	s.studies = Studies.new()
	var inv := Inventory.new()
	inv.items = {}
	inv.add(&"moss_tuft", 7)
	assert_eq(s.craft(0, 5, inv), 2, "only twice with 7 moss")
	assert_eq(inv.count(&"heal_herb"), 4)
	assert_eq(inv.count(&"moss_tuft"), 1)
	assert_near(s.studies.xp[&"tech"], 2.0)

func test_craft_xp_ten_a_day() -> void:
	var s := BaseState.new()
	s.studies = Studies.new()
	var inv := Inventory.new()
	inv.add(&"moss_tuft", 60)
	s.craft(0, 5, inv)
	s.craft(0, 5, inv)
	s.craft(0, 5, inv)
	assert_eq(inv.count(&"heal_herb"), 3 + 30)
	assert_near(s.studies.xp[&"tech"], 10.0, 0.001, "experience for 10 a day")

func test_craft_takes_from_the_chest_too() -> void:
	var s := BaseState.new()
	var inv := Inventory.new()
	inv.add(&"dusk_feather", 2)
	var store := ItemStore.new()
	store.add(&"moss_tuft", 2)
	assert_eq(s.craft(2, 1, inv, store), 1)
	assert_eq(inv.count(&"return_feather"), 1)
	assert_eq(store.count(&"moss_tuft"), 0)

func test_analyze_xp_and_daily_cap() -> void:
	assert_near(BaseState.analyze_xp(&"moss_tuft"), 0.75)
	assert_near(BaseState.analyze_xp(&"wisp_ember"), 4.5)
	var s := BaseState.new()
	s.studies = Studies.new()
	var inv := Inventory.new()
	inv.add(&"wisp_ember", 20)
	assert_near(s.analyze(&"wisp_ember", 20, inv), 30.0, 0.001, "30 a day")
	assert_eq(inv.count(&"wisp_ember"), 13, "7 used (6×4.5 = 27, the 7th gives the last 3)")
	assert_near(s.analyze(&"wisp_ember", 1, inv), 0.0)
	assert_near(s.analyze(&"wood", 1, inv), 0.0, 0.001, "only monster drops")
	s.advance(BaseData.DAY)
	assert_near(s.analyze(&"wisp_ember", 1, inv), 4.5, 0.001, "a new day")

func test_desk_does_not_touch_history() -> void:
	var h := LocalHistoryService.new()
	var before := h.slots()
	var s := BaseState.new()
	var inv := Inventory.new()
	inv.add(&"moss_tuft", 6)
	s.craft(0, 2, inv)
	s.analyze(&"moss_tuft", 0, inv)
	assert_eq(h.slots(), before)

func test_near_chest_lends_materials() -> void:
	assert_true(BaseDevices.chest_in_reach(Vector3.ZERO, [Vector3(19, 0, 0)]))
	assert_true(not BaseDevices.chest_in_reach(Vector3.ZERO, [Vector3(21, 0, 0)]))

func test_transfer_lands_within_reach_of_the_stone() -> void:
	# 着いてすぐ E で「戻る」「転送石を使う」が出る距離（少し余裕を持って）に降りる。
	var off := Vector2(BaseData.XFER_OFFSET.x, BaseData.XFER_OFFSET.z).length()
	assert_true(off <= BuildSystem.USE_REACH - 0.3, "landing %.2fm vs reach %.2fm" % [off, BuildSystem.USE_REACH])
	assert_true(off >= 1.2, "not inside the stone")
