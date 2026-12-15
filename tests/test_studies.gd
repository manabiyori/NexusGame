extends TestCase
## The five studies (4-1): experience, levels, unlocks, the actions that give experience, saving.

var _ups: Array = []

func _s() -> Studies:
	var s := Studies.new()
	_ups = []
	s.leveled_up.connect(func(id, a, b): _ups.append([id, a, b]))
	return s

## Gives exactly the experience for `lv` (no banner checks needed).
func _at(id: StringName, lv: int) -> Studies:
	var s := _s()
	s.set_level(id, lv)
	return s

func after_each() -> void:
	Studies.XP_SCALE = 1.0

# --- levels -------------------------------------------------------------------

func test_starts_at_level_one() -> void:
	var s := _s()
	for id in StudyData.ids():
		assert_eq(s.level(id), 1, String(id))
		assert_near(s.xp_in_level(id), 0.0)
		assert_near(s.xp_to_next(id), 30.0)

func test_level_thresholds() -> void:
	var s := _s()
	s.add_xp(&"explore", 29.9)
	assert_eq(s.level(&"explore"), 1)
	s.add_xp(&"explore", 0.1)
	assert_eq(s.level(&"explore"), 2)
	assert_near(StudyData.total_for(10), 3300.0)
	s.add_xp(&"tech", 3300.0)
	assert_eq(s.level(&"tech"), 10)
	s.add_xp(&"tech", 500.0)
	assert_near(s.xp[&"tech"], 3300.0, 0.001, "capped")
	assert_near(s.xp_to_next(&"tech"), 0.0)

func test_level_table() -> void:
	var s := _s()
	var totals := [0, 30, 90, 200, 370, 620, 980, 1500, 2250, 3300]
	for i in totals.size():
		assert_near(StudyData.total_for(i + 1), float(totals[i]))
	s.add_xp(&"build", 199.0)
	assert_eq(s.level(&"build"), 3)
	assert_near(s.xp_in_level(&"build"), 109.0)
	assert_near(s.xp_to_next(&"build"), 1.0)

func test_bad_amounts_ignored() -> void:
	var s := _s()
	s.add_xp(&"explore", -50.0)
	s.add_xp(&"explore", 0.0)
	s.add_xp(&"explore", NAN)
	s.add_xp(&"explore", INF)
	s.add_xp(&"nope", 100.0)
	assert_near(s.xp[&"explore"], 0.0)
	assert_true(_ups.is_empty())

func test_xp_scale() -> void:
	Studies.XP_SCALE = 2.0
	var s := _s()
	s.add_xp(&"biology", 10.0)
	assert_near(s.xp[&"biology"], 20.0)

func test_level_up_signal_merges_jumps() -> void:
	var s := _s()
	s.add_xp(&"explore", 100.0)
	assert_eq(_ups.size(), 1)
	assert_eq(_ups[0], [&"explore", 1, 3])
	s.add_xp(&"explore", 5.0)
	assert_eq(_ups.size(), 1, "no level, no signal")
	s.add_xp(&"explore", 100.0)
	assert_eq(_ups[1], [&"explore", 3, 4])

func test_set_level_is_silent() -> void:
	var s := _s()
	s.set_level(&"tech", 5)
	assert_eq(s.level(&"tech"), 5)
	assert_true(_ups.is_empty())

# --- unlock thresholds ----------------------------------------------------------

func test_explore_effects() -> void:
	assert_near(_at(&"explore", 1).reveal_radius(), 40.0)
	assert_near(_at(&"explore", 2).reveal_radius(), 48.0)
	assert_near(_at(&"explore", 7).reveal_radius(), 48.0)
	assert_near(_at(&"explore", 8).reveal_radius(), 56.0)
	assert_near(_at(&"explore", 2).compass_far(&"plant"), 200.0)
	assert_near(_at(&"explore", 3).compass_far(&"plant"), 260.0)
	assert_near(_at(&"explore", 3).dungeon_found_radius(), 35.0)
	assert_near(_at(&"explore", 4).dungeon_found_radius(), 60.0)
	assert_near(_at(&"explore", 8).reach_radius(), 3.0)
	assert_near(_at(&"explore", 9).reach_radius(), 4.5)
	assert_true(not _at(&"explore", 6).show_unknown_marks())
	assert_true(_at(&"explore", 7).show_unknown_marks())

func test_ruin_compass_with_archaeology() -> void:
	var s := _s()
	assert_near(s.compass_far(&"ruin"), 200.0)
	s.set_level(&"archaeo", 2)
	assert_near(s.compass_far(&"ruin"), 280.0)
	assert_near(s.compass_far(&"plant"), 200.0, 0.001, "only ruins")
	s.set_level(&"explore", 3)
	assert_near(s.compass_far(&"ruin"), 364.0, 0.01, "260 x 1.4")

func test_biology_effects() -> void:
	assert_near(_at(&"biology", 1).heal_mult(), 1.0)
	assert_near(_at(&"biology", 2).heal_mult(), 1.15)
	assert_near(_at(&"biology", 5).heal_mult(), 1.15)
	assert_near(_at(&"biology", 6).heal_mult(), 1.30)
	assert_near(_at(&"biology", 2).notice_mult(), 1.0)
	assert_near(_at(&"biology", 3).notice_mult(), 0.9)
	assert_near(_at(&"biology", 6).notice_mult(), 0.9)
	assert_near(_at(&"biology", 7).notice_mult(), 0.8)
	assert_near(_at(&"biology", 3).extra_drop_chance(), 0.0)
	assert_near(_at(&"biology", 4).extra_drop_chance(), 0.10)
	assert_near(_at(&"biology", 7).extra_drop_chance(), 0.10)
	assert_near(_at(&"biology", 8).extra_drop_chance(), 0.20)

func test_build_effects() -> void:
	# 4-3: storage_list Lv2, free_place Lv3 came forward; the rest moved back one or two levels.
	assert_eq(_at(&"build", 3).gather_bonus(&"wood"), 0)
	assert_eq(_at(&"build", 4).gather_bonus(&"wood"), 1)
	assert_eq(_at(&"build", 6).gather_bonus(&"stone"), 0)
	assert_eq(_at(&"build", 7).gather_bonus(&"stone"), 1)
	assert_near(_at(&"build", 5).base_safe_radius(), 32.0)
	assert_near(_at(&"build", 6).base_safe_radius(), 40.0)
	assert_near(_at(&"build", 7).base_safe_radius(), 40.0)
	assert_near(_at(&"build", 8).base_safe_radius(), 48.0)
	assert_eq(_at(&"build", 4).cost_cut(4), 4)
	assert_eq(_at(&"build", 5).cost_cut(4), 3)
	assert_eq(_at(&"build", 5).cost_cut(3), 3)
	assert_eq(_at(&"build", 5).cost_cut(6), 5)
	assert_near(_at(&"build", 8).death_loss_mult(true), 1.0)
	assert_near(_at(&"build", 9).death_loss_mult(true), 0.5)
	assert_near(_at(&"build", 9).death_loss_mult(false), 1.0)

func test_base_readers() -> void:
	assert_eq(_at(&"build", 9).pen_capacity_per_hut(), 3)
	assert_eq(_at(&"build", 10).pen_capacity_per_hut(), 4)
	assert_near(_at(&"build", 9).tower_range(), 160.0)
	assert_near(_at(&"build", 10).tower_range(), 220.0)
	assert_eq(_at(&"tech", 9).tower_max(), 2)
	assert_eq(_at(&"tech", 10).tower_max(), 3)
	assert_eq(_at(&"tech", 9).marker_max(), 2)
	assert_eq(_at(&"tech", 10).marker_max(), 3)

func test_archaeology_effects() -> void:
	assert_near(_at(&"archaeo", 2).chest_coin_mult(), 1.0)
	assert_near(_at(&"archaeo", 3).chest_coin_mult(), 1.25)
	assert_near(_at(&"archaeo", 6).chest_coin_mult(), 1.25)
	assert_near(_at(&"archaeo", 7).chest_coin_mult(), 1.5)
	assert_eq(_at(&"archaeo", 5).ruin_reward(), 0)
	assert_eq(_at(&"archaeo", 6).ruin_reward(), 40)
	assert_near(_at(&"archaeo", 3).damage_mult(&"", true), 1.0)
	assert_near(_at(&"archaeo", 4).damage_mult(&"", true), 1.05)
	assert_near(_at(&"archaeo", 7).damage_mult(&"", true), 1.05)
	assert_near(_at(&"archaeo", 8).damage_mult(&"", true), 1.10)
	assert_near(_at(&"archaeo", 8).damage_mult(&"mossling", false), 1.0, 0.001, "not a boss")

func test_tech_effects() -> void:
	assert_near(_at(&"tech", 4).lamp_range(), 14.0)
	assert_near(_at(&"tech", 5).lamp_range(), 18.0)
	assert_eq(_at(&"tech", 6).scope_dists(), [50.0, 90.0, 130.0])
	assert_near(_at(&"tech", 6).scope_spot_range(), 150.0)
	assert_eq(_at(&"tech", 7).scope_dists(), [70.0, 120.0, 170.0])
	assert_near(_at(&"tech", 7).scope_spot_range(), 220.0)
	assert_near(_at(&"tech", 7).bearing_range(), 350.0)
	assert_near(_at(&"tech", 7).bearing_cooldown(), 45.0)
	assert_near(_at(&"tech", 8).bearing_range(), 500.0)
	assert_near(_at(&"tech", 8).bearing_cooldown(), 30.0)

func test_record_only_unlocks() -> void:
	var want := {&"obs_tower": [&"explore", 5], &"sky_map": [&"explore", 10], &"transfer_stone": [&"explore", 6],
		&"pen_hut": [&"biology", 5], &"ecosystem": [&"biology", 9], &"rare_eye": [&"biology", 10],
		&"study_desk": [&"tech", 6], &"area_tools": [&"tech", 9], &"device_parts": [&"tech", 10],
		&"free_place": [&"build", 3], &"storage_list": [&"build", 2], &"big_devices": [&"build", 10],
		&"forgotten_gate": [&"archaeo", 5], &"ancient_devices": [&"archaeo", 9], &"deep_city": [&"archaeo", 10]}
	assert_eq(want.size(), 15)
	for key in want:
		var id: StringName = want[key][0]
		var lv: int = want[key][1]
		assert_true(not _at(id, lv - 1).unlocked(key), "%s before Lv%d" % [key, lv])
		assert_true(_at(id, lv).unlocked(key), "%s at Lv%d" % [key, lv])
	assert_true(not _s().unlocked(&"no_such_key"))

func test_unlock_table_shape() -> void:
	for id in StudyData.ids():
		var rows: Array = StudyData.UNLOCKS[id]
		assert_eq(rows.size(), 9, String(id))
		for i in rows.size():
			assert_eq(rows[i][0], i + 2, "%s row %d" % [id, i])
			assert_true(String(rows[i][2]) != "" and String(rows[i][3]) != "")

func test_base_unlocks_are_in_use() -> void:
	var used := [&"pen_hut", &"ecosystem", &"rare_eye", &"obs_tower", &"transfer_stone", &"study_desk",
		&"device_parts", &"free_place", &"storage_list", &"big_devices", &"sky_map", &"ancient_devices"] # 4-5 uses the last two
	var still := [&"area_tools", &"forgotten_gate", &"deep_city"]
	for id in StudyData.UNLOCKS:
		for row in StudyData.UNLOCKS[id]:
			if row[1] in used:
				assert_true(not row[4], "%s is used in 4-3" % row[1])
			elif row[1] in still:
				assert_true(row[4], "%s stays record only" % row[1])
	var info := StudyData.unlock_info(&"obs_tower")
	assert_eq(info["study"], &"explore")
	assert_eq(info["lv"], 5)
	assert_eq(StudyData.need_text(&"pen_hut"), "生物学 Lv5 で解放")

# --- actions that give experience -----------------------------------------------

func test_cells_and_rings() -> void:
	var s := _s()
	s.on_cells(25)
	assert_near(s.xp[&"explore"], 1.0)
	s.on_cells(0)
	s.on_cells(-5)
	assert_near(s.xp[&"explore"], 1.0)
	assert_true(not s.on_ring(1))
	assert_true(s.on_ring(2))
	assert_near(s.xp[&"explore"], 21.0)
	assert_true(not s.on_ring(2), "only the first time")
	assert_true(not s.on_ring(1))
	assert_true(s.on_ring(4), "skipping a ring still counts both")
	assert_near(s.xp[&"explore"], 91.0)
	assert_eq(s.max_ring, 4)

func test_discoveries() -> void:
	var s := _s()
	s.on_discovery(&"x", &"terrain", false)
	assert_near(s.xp[&"explore"], 10.0)
	s.on_discovery(&"y", &"terrain", true)
	assert_near(s.xp[&"explore"], 30.0)
	s.on_discovery(&"p", &"plant", false)
	assert_near(s.xp[&"biology"], 6.0)
	var r := s.on_discovery(&"r", &"ruin", false)
	assert_near(s.xp[&"archaeo"], 20.0)
	assert_eq(r["coins"], 0)
	s.set_level(&"archaeo", 6)
	assert_eq(s.on_discovery(&"r2", &"ruin", false)["coins"], 40)
	assert_eq(s.on_discovery(&"p2", &"plant", false)["coins"], 0, "only ruins")

func test_dungeon_found_and_entered() -> void:
	var s := _s()
	s.on_dungeon_found()
	assert_near(s.xp[&"explore"], 10.0)
	assert_true(s.on_dungeon_entered(&"big_forest"))
	assert_true(not s.on_dungeon_entered(&"big_forest"))
	assert_true(s.on_dungeon_entered(&"small_1"))
	assert_near(s.xp[&"archaeo"], 20.0)

func test_kills_and_stars() -> void:
	var s := _s()
	assert_eq(s.species_stars(&"mossling"), 0)
	assert_eq(s.on_kill(&"mossling", false), 1, "first star")
	assert_near(s.xp[&"biology"], 10.5)
	assert_near(s.xp[&"tech"], 0.0)
	assert_eq(s.on_kill(&"mossling", true), 0)
	assert_near(s.xp[&"tech"], 1.5)
	for i in 8:
		s.on_kill(&"mossling", false)
	assert_eq(s.kills[&"mossling"], 10)
	assert_eq(s.species_stars(&"mossling"), 2)
	assert_near(s.xp[&"biology"], 10 * 0.5 + 10 + 15, 0.001)
	for i in 20:
		s.on_kill(&"mossling", false)
	assert_eq(s.species_stars(&"mossling"), 3)
	assert_near(s.xp[&"biology"], 30 * 0.5 + 10 + 15 + 25, 0.001)
	for i in 30:
		s.on_kill(&"mossling", false)
	assert_near(s.xp[&"biology"], 60 * 0.5 + 50, 0.001, "stars give experience once")
	assert_eq(s.species_stars(&"thornback"), 0, "per species")

func test_star_effects() -> void:
	var s := _s()
	for i in 9:
		s.on_kill(&"thornback", false)
	assert_near(s.damage_mult(&"thornback", false), 1.0)
	s.on_kill(&"thornback", false)
	assert_near(s.damage_mult(&"thornback", false), 1.10)
	assert_near(s.damage_mult(&"mossling", false), 1.0, 0.001, "other species unchanged")
	assert_near(s.drop_bonus(&"thornback"), 0.0)
	for i in 20:
		s.on_kill(&"thornback", false)
	assert_near(s.drop_bonus(&"thornback"), 0.15)
	assert_near(s.drop_bonus(&"mossling"), 0.0)

func test_unknown_species_ignored_for_stars() -> void:
	var s := _s()
	assert_eq(s.on_kill(&"no_such", false), 0)
	assert_near(s.xp[&"biology"], 0.5)

func test_boss_first_once() -> void:
	var s := _s()
	assert_true(s.on_boss_first(&"big_forest"))
	assert_near(s.xp[&"biology"], 40.0)
	assert_near(s.xp[&"archaeo"], 40.0)
	assert_true(not s.on_boss_first(&"big_forest"))
	assert_near(s.xp[&"biology"], 40.0)
	assert_near(s.xp[&"archaeo"], 40.0)

func test_chests() -> void:
	var s := _s()
	s.on_chest(false)
	assert_near(s.xp[&"tech"], 8.0)
	s.on_chest(true)
	assert_near(s.xp[&"tech"], 33.0)

func test_building_high_record_only() -> void:
	var s := _s()
	s.on_piece_placed(&"floor", 1)
	assert_near(s.xp[&"build"], 2.0 + 8.0)
	for i in 100: # place, remove, place again: the count never beats the record
		s.on_piece_placed(&"floor", 1)
	assert_near(s.xp[&"build"], 10.0)
	s.on_piece_placed(&"floor", 2)
	assert_near(s.xp[&"build"], 12.0)
	s.on_piece_placed(&"wall", 3)
	assert_near(s.xp[&"build"], 22.0, 0.001, "new kind once")
	s.on_piece_placed(&"campfire", 4)
	assert_near(s.xp[&"build"], 22.0 + 2.0 + 8.0 + 20.0)
	assert_eq(s.build_high, 4)

func test_building_capped_at_200() -> void:
	var s := _s()
	s.on_piece_placed(&"floor", 199)
	var before: float = s.xp[&"build"]
	s.on_piece_placed(&"floor", 200)
	assert_near(s.xp[&"build"] - before, 2.0)
	s.on_piece_placed(&"floor", 260)
	assert_near(s.xp[&"build"] - before, 2.0, 0.001, "no more past 200")

func test_gather() -> void:
	var s := _s()
	s.on_gather()
	assert_near(s.xp[&"build"], Studies.GATHER_BUILD_XP)

# --- tools ----------------------------------------------------------------------

func _inv(items: Dictionary) -> Inventory:
	var inv := Inventory.new()
	for id in items:
		inv.add(id, items[id])
	return inv

func test_make_tool_reasons() -> void:
	var s := _s()
	var rich := _inv({&"wood": 20, &"glow_spore": 20, &"moss_tuft": 20, &"thorn": 20, &"stone": 20, &"dusk_feather": 20})
	assert_eq(s.can_make(&"lamp", rich, true, false), "技術 Lv2 で作れる")
	s.set_level(&"tech", 2)
	assert_eq(s.can_make(&"lamp", rich, false, false), "里か拠点の焚き火の近くで作れる")
	assert_eq(s.can_make(&"lamp", rich, true, true), "ダンジョンの中では作れない")
	var poor := _inv({&"wood": 3, &"glow_spore": 2, &"moss_tuft": 2})
	assert_eq(s.can_make(&"lamp", poor, true, false), "素材が足りない（光る胞子 あと2）")
	assert_eq(s.can_make(&"lamp", rich, true, false), "")
	assert_eq(s.can_make(&"scope", rich, true, false), "技術 Lv3 で作れる")

func test_make_tool_pays_once() -> void:
	var s := _s()
	s.set_level(&"tech", 2)
	var inv := _inv({&"wood": 5, &"glow_spore": 4, &"moss_tuft": 2})
	var before: float = s.xp[&"tech"]
	assert_true(s.make_tool(&"lamp", inv))
	assert_eq(inv.count(&"wood"), 2)
	assert_eq(inv.count(&"glow_spore"), 0)
	assert_eq(inv.count(&"moss_tuft"), 0)
	assert_near(s.xp[&"tech"] - before, 50.0)
	assert_true(s.has_tool(&"lamp"))
	assert_eq(s.tool_sel, &"lamp", "first tool is selected")
	inv.add(&"glow_spore", 10)
	inv.add(&"moss_tuft", 10)
	assert_eq(s.can_make(&"lamp", inv, true, false), "もう持っている")
	assert_true(not s.make_tool(&"lamp", inv))

func test_tool_cycle() -> void:
	var s := _s()
	s.tools = [&"lamp", &"bearing"]
	s.tool_sel = &"lamp"
	s.next_tool()
	assert_eq(s.tool_sel, &"bearing")
	s.next_tool()
	assert_eq(s.tool_sel, &"lamp")

func test_scoped_once() -> void:
	var s := _s()
	assert_true(s.on_scoped(&"big_river"))
	assert_true(not s.on_scoped(&"big_river"))
	assert_near(s.xp[&"tech"], 10.0)

# --- fragments ------------------------------------------------------------------

func test_fragment_data() -> void:
	assert_eq(StudyData.FRAGMENTS.size(), 16) # 4-5: 第11〜16片 (the far realms)
	var ids := {}
	var sources := {}
	for i in StudyData.FRAGMENTS.size():
		var f: Dictionary = StudyData.FRAGMENTS[i]
		assert_eq(f["no"], i + 1)
		assert_true(not ids.has(f["id"]), "dup id")
		ids[f["id"]] = true
		assert_true(String(f["text"]).strip_edges() != "")
		assert_true(String(f["title"]) != "")
		assert_true(f["need_lv"] >= 1 and f["need_lv"] <= 10)
		var key := str(f["source"])
		assert_true(not sources.has(key), "dup source " + key)
		sources[key] = true

func test_fragment_sources_exist() -> void:
	var svc := LocalDiscoveryService.new("user://unused.json")
	var big_ids := DungeonSites.BIG.map(func(b): return b[1])
	var gated := DungeonSites.GATED.map(func(g): return g[0])
	for f in StudyData.FRAGMENTS:
		var src: Dictionary = f["source"]
		match src["type"]:
			&"discovery":
				assert_true(svc.get_def(src["id"]) != null, String(src["id"]))
				assert_eq(Studies.fragment_for_discovery(src["id"]), f["id"])
			&"big":
				assert_true(src["id"] in big_ids, String(src["id"]))
				assert_eq(Studies.fragment_for_chest({"big": true, "id": src["id"], "needs": &""}), f["id"])
			&"gated":
				assert_true(src["needs"] in gated, String(src["needs"]))
				assert_eq(Studies.fragment_for_chest({"big": false, "id": &"small_9", "needs": src["needs"]}), f["id"])
			&"realm":
				assert_true(src["id"] in [&"sky_ring_dais", &"deep_waterclock", &"realm_sky", &"realm_deep", &"city_archive", &"P2"], String(src["id"]))
				assert_eq(Studies.fragment_for_realm(src["id"]), f["id"])
			_:
				assert_true(false, "unknown source type %s" % src["type"])
	assert_eq(Studies.fragment_for_chest({"big": false, "id": &"small_1", "needs": &""}), &"")
	assert_eq(Studies.fragment_for_discovery(&"giant_tree"), &"")
	svc.free()

func test_find_fragment_once() -> void:
	var s := _s()
	assert_true(s.find_fragment(&"frag_03"))
	assert_near(s.xp[&"archaeo"], 40.0)
	assert_true(not s.find_fragment(&"frag_03"))
	assert_near(s.xp[&"archaeo"], 40.0)
	assert_true(not s.find_fragment(&"frag_99"))

func test_fragment_readable_by_level() -> void:
	var s := _s()
	s.find_fragment(&"frag_10")
	assert_true(s.readable(&"frag_01"))
	assert_true(not s.readable(&"frag_10"))
	s.set_level(&"archaeo", 6)
	assert_true(s.readable(&"frag_10"))

func test_newly_readable_list() -> void:
	var s := _s()
	s.frags = [&"frag_03", &"frag_05", &"frag_09"]
	assert_eq(s.newly_readable(1, 3), [3, 5])
	assert_eq(s.newly_readable(3, 4), [])

func test_banner_text() -> void:
	var s := _s()
	var b := s.banner_for(&"explore", 2, 3)
	assert_eq(b["title"], "探索 Lv3")
	assert_true(b["sub"].contains("気配の目"))
	assert_true(b["sub"].contains("［L］学問帳で確かめる"))
	var b2 := s.banner_for(&"explore", 3, 5)
	assert_eq(b2["title"], "探索 Lv3 → 5")
	assert_true(b2["sub"].contains("足跡の勘") and b2["sub"].contains("観測塔が作れるようになった"))
	assert_true(not s.banner_for(&"explore", 9, 10)["sub"].contains("（まだ作れない）"), "sky_map is used in 4-5")
	assert_true(s.banner_for(&"tech", 8, 9)["sub"].contains("（まだ作れない）"), "area_tools is still record only")
	s.frags = [&"frag_03"]
	assert_true(s.banner_for(&"archaeo", 1, 2)["sub"].contains("碑文 第3片が読めるようになった"))

# --- saving ---------------------------------------------------------------------

func test_roundtrip() -> void:
	var s := _s()
	s.add_xp(&"explore", 123.5)
	s.add_xp(&"archaeo", 700.0)
	s.max_ring = 3
	for i in 12:
		s.on_kill(&"wisp", true)
	s.on_boss_first(&"big_forest")
	s.on_dungeon_entered(&"small_2")
	s.find_fragment(&"frag_02")
	s.tools = [&"lamp", &"scope"]
	s.tool_sel = &"scope"
	s.on_scoped(&"giant_tree")
	s.on_piece_placed(&"floor", 7)
	var d = JSON.parse_string(JSON.stringify(s.to_dict()))
	var t := Studies.new()
	t.from_dict(d)
	assert_eq(int(d["v"]), 1)
	for id in StudyData.ids():
		assert_eq(t.level(id), s.level(id), String(id))
		assert_near(t.xp[id], s.xp[id])
	assert_eq(t.max_ring, 3)
	assert_eq(t.species_stars(&"wisp"), 2)
	assert_eq(t.kills[&"wisp"], 12)
	assert_eq(t.boss_first, [&"big_forest"])
	assert_eq(t.entered, [&"small_2"])
	assert_eq(t.frags, [&"frag_02"])
	assert_eq(t.tools, [&"lamp", &"scope"])
	assert_eq(t.tool_sel, &"scope")
	assert_eq(t.scoped, [&"giant_tree"])
	assert_eq(t.build_high, 7)
	assert_eq(t.build_types, [&"floor"])

func test_from_bad_dict() -> void:
	var t := Studies.new()
	t.from_dict({"v": "x", "xp": {"explore": -5, "biology": "lots", "tech": 99999.0, "zzz": 10, "build": NAN},
		"max_ring": "far", "kills": {"mossling": -3, "nope": 4, "wisp": "x", "thornback": 12.0},
		"boss_first": "big_forest", "entered": [1, "small_1", null], "frags": ["frag_01", "frag_77", 5],
		"tools": ["lamp", "laser"], "tool_sel": "laser", "scoped": {}, "build_high": -9, "build_types": ["floor", "rocket"]})
	assert_near(t.xp[&"explore"], 0.0)
	assert_near(t.xp[&"biology"], 0.0)
	assert_near(t.xp[&"tech"], 3300.0)
	assert_near(t.xp[&"build"], 0.0)
	assert_eq(t.max_ring, 1)
	assert_eq(t.kills.get(&"mossling", 0), 0)
	assert_true(not t.kills.has(&"nope"))
	assert_eq(t.kills.get(&"thornback", 0), 12)
	assert_eq(t.boss_first, [])
	assert_eq(t.entered, [&"small_1"])
	assert_eq(t.frags, [&"frag_01"])
	assert_eq(t.tools, [&"lamp"])
	assert_eq(t.tool_sel, &"lamp")
	assert_eq(t.scoped, [])
	assert_eq(t.build_high, 0)
	assert_eq(t.build_types, [&"floor"])

func test_from_empty_dict() -> void:
	var t := Studies.new()
	t.from_dict({})
	for id in StudyData.ids():
		assert_eq(t.level(id), 1)
	assert_eq(t.tool_sel, &"")

func test_migrate_from_old_save() -> void:
	var t := _s()
	t.migrate({"cells": 400, "landmarks": 2, "others": 5, "plants": 3, "ruins": 2, "dungeons_found": 3,
		"bosses": [&"big_forest"], "pieces": 20, "types": [&"floor", &"wall", &"campfire"], "campfire": true})
	assert_near(t.xp[&"explore"], 400 * Studies.CELL_XP + 2 * 20 + 5 * 10 + 3 * 10)
	assert_near(t.xp[&"biology"], 3 * 6 + 40)
	assert_near(t.xp[&"build"], 20 * 2 + 3 * 8 + 20)
	assert_near(t.xp[&"archaeo"], 2 * 20 + 40)
	assert_near(t.xp[&"tech"], 0.0)
	assert_eq(t.boss_first, [&"big_forest"])
	assert_eq(t.build_high, 20)
	assert_true(_ups.is_empty(), "no level-up banners for the correction")
	# once the correction is saved, a second load keeps the same numbers
	var d = JSON.parse_string(JSON.stringify(t.to_dict()))
	var u := Studies.new()
	u.from_dict(d)
	assert_near(u.xp[&"explore"], t.xp[&"explore"])
	assert_near(u.xp[&"build"], t.xp[&"build"])

func test_migrate_caps_pieces() -> void:
	var t := Studies.new()
	t.migrate({"pieces": 500})
	assert_near(t.xp[&"build"], 400.0)
	assert_eq(t.build_high, 200)
